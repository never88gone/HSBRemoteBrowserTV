#!/usr/bin/env ruby
# -*- coding: utf-8 -*-
# 双平台 (iOS + macOS) App Store Connect 元数据、最新截图、Build 绑定与审核提交通用脚本
# 用法:
#   ruby HSBWatchApp/fastlane/sync_and_submit_dual.rb --ios-build <IOS_BUILD> --mac-build <MAC_BUILD> [--sync-only] [--platforms ios,macos]

require "jwt"
require "net/http"
require "json"
require "openssl"
require "digest"
require "socket"
require "optparse"

ROOT = File.expand_path("../..", __dir__)
FASTLANE_DIR = File.expand_path(__dir__)
APP_ID = "6761470963"
TARGET_VERSION = "1.0.5"

options = {
  ios_build: nil,
  mac_build: nil,
  sync_only: false,
  platforms: %w[ios macos]
}

OptionParser.new do |opts|
  opts.on("--ios-build BUILD", "iOS Build version string") { |v| options[:ios_build] = v }
  opts.on("--mac-build BUILD", "macOS Build version string") { |v| options[:mac_build] = v }
  opts.on("--sync-only", "Only sync metadata, screenshots, and builds without submitting for review") { options[:sync_only] = true }
  opts.on("--platforms LIST", "Comma separated: ios,macos") { |v| options[:platforms] = v.split(",").map(&:strip) }
end.parse!

[6152, 7890, 7897, 1087].each do |port|
  begin
    s = TCPSocket.new("127.0.0.1", port)
    s.close
    ENV["http_proxy"] = ENV["https_proxy"] = ENV["ALL_PROXY"] = "http://127.0.0.1:#{port}"
    puts "Using proxy 127.0.0.1:#{port}"
    break
  rescue StandardError
    nil
  end
end

env = {}
File.read(File.join(FASTLANE_DIR, ".env")).lines.each do |l|
  env[$1] = $2 || $3 || $4 if l =~ /^\s*([A-Za-z0-9_]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s#]+))/
end

KEY_ID = env["APP_STORE_CONNECT_API_KEY_KEY_ID"] || env["APP_STORE_CONNECT_KEY_ID"]
ISSUER_ID = env["APP_STORE_CONNECT_API_KEY_ISSUER_ID"] || env["APP_STORE_CONNECT_ISSUER_ID"]
P8_PATH = "/Users/never88gone/.appstoreconnect/private_keys/AuthKey_#{KEY_ID}.p8"
KEY = OpenSSL::PKey::EC.new(File.read(P8_PATH))

def make_token
  JWT.encode(
    { iss: ISSUER_ID, iat: Time.now.to_i - 60, exp: Time.now.to_i + 1200, aud: "appstoreconnect-v1" },
    KEY, "ES256", { kid: KEY_ID, typ: "JWT" }
  )
end

def asc(method, path, body = nil)
  uri = URI("https://api.appstoreconnect.apple.com#{path}")
  req = case method
        when :get then Net::HTTP::Get.new(uri)
        when :post then Net::HTTP::Post.new(uri)
        when :patch then Net::HTTP::Patch.new(uri)
        when :delete then Net::HTTP::Delete.new(uri)
        else raise "Unsupported method #{method}"
        end
  req["Authorization"] = "Bearer #{make_token}"
  req["Content-Type"] = "application/json" if body
  req.body = body.to_json if body
  res = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, read_timeout: 90, open_timeout: 30) { |h| h.request(req) }
  parsed = (res.body && !res.body.empty?) ? (JSON.parse(res.body) rescue res.body) : {}
  [res.code.to_i, parsed]
end

def wait_for_valid_build(build_version, expected_platform_tag = nil, max_attempts: 40)
  return nil if build_version.nil? || build_version.empty?
  max_attempts.times do |i|
    code, resp = asc(:get, "/v1/builds?filter[app]=#{APP_ID}&filter[version]=#{build_version}&limit=5")
    if code < 300
      b = (resp["data"] || []).first
      if b
        st = b.dig("attributes", "processingState")
        puts "Build #{build_version} (#{expected_platform_tag || b['id']}): processingState=#{st} [#{i + 1}/#{max_attempts}]"
        return b["id"] if st == "VALID"
        abort("Build #{build_version} failed processing: #{st}") if %w[FAILED INVALID].include?(st)
      else
        puts "Build #{build_version} not listed yet... [#{i + 1}/#{max_attempts}]"
      end
    else
      puts "Query build HTTP #{code}: #{resp}"
    end
    sleep 15
  end
  abort("Timed out waiting for build #{build_version} to become VALID")
end

def read_meta(dir, locale, file)
  File.read(File.join(dir, locale, file), encoding: "utf-8").strip
end

def ensure_version(platform_enum, version_str)
  _, resp = asc(:get, "/v1/apps/#{APP_ID}/appStoreVersions?filter[platform]=#{platform_enum}&limit=10")
  ver = (resp["data"] || []).find { |v| v.dig("attributes", "versionString") == version_str }
  return ver if ver

  puts "Creating App Store Version #{version_str} [#{platform_enum}]..."
  c, r = asc(:post, "/v1/appStoreVersions", {
    data: {
      type: "appStoreVersions",
      attributes: {
        platform: platform_enum,
        versionString: version_str,
        copyright: "2026 never88gone. All rights reserved.",
        releaseType: "AFTER_APPROVAL"
      },
      relationships: {
        app: { data: { type: "apps", id: APP_ID } }
      }
    }
  })
  abort("Create version failed (#{platform_enum}): HTTP #{c} #{r}") if c >= 300
  r["data"]
end

def sync_localizations(version_id, meta_dir, is_first_release_notes: false)
  _, resp = asc(:get, "/v1/appStoreVersions/#{version_id}/appStoreVersionLocalizations")
  existing = {}
  (resp["data"] || []).each { |it| existing[it.dig("attributes", "locale")] = it["id"] }

  loc_ids = {}
  %w[zh-Hans en-US].each do |loc|
    attrs = {
      description: read_meta(meta_dir, loc, "description.txt"),
      keywords: read_meta(meta_dir, loc, "keywords.txt"),
      promotionalText: read_meta(meta_dir, loc, "promotional_text.txt"),
      supportUrl: "https://github.com/never88gone/HSBRemoteBrowserTV",
      marketingUrl: "https://github.com/never88gone/HSBRemoteBrowserTV"
    }
    attrs[:whatsNew] = read_meta(meta_dir, loc, "release_notes.txt") unless is_first_release_notes

    if existing[loc]
      lid = existing[loc]
      c, r = asc(:patch, "/v1/appStoreVersionLocalizations/#{lid}", {
        data: { type: "appStoreVersionLocalizations", id: lid, attributes: attrs }
      })
      # 若因首次发布版本不允许设置 whatsNew 被 409/422 拒绝，自动去除 whatsNew 重试
      if c >= 300 && attrs.key?(:whatsNew) && r.to_s.include?("whatsNew")
        attrs.delete(:whatsNew)
        c, r = asc(:patch, "/v1/appStoreVersionLocalizations/#{lid}", {
          data: { type: "appStoreVersionLocalizations", id: lid, attributes: attrs }
        })
      end
      abort("Patch localization #{loc} failed: HTTP #{c} #{r}") if c >= 300
      puts "  Updated localization [#{loc}] -> #{lid}"
      loc_ids[loc] = lid
    else
      c, r = asc(:post, "/v1/appStoreVersionLocalizations", {
        data: {
          type: "appStoreVersionLocalizations",
          attributes: attrs.merge(locale: loc),
          relationships: { appStoreVersion: { data: { type: "appStoreVersions", id: version_id } } }
        }
      })
      abort("Create localization #{loc} failed: HTTP #{c} #{r}") if c >= 300
      loc_ids[loc] = r.dig("data", "id")
      puts "  Created localization [#{loc}] -> #{loc_ids[loc]}"
    end
  end
  loc_ids
end

def replace_screenshot_set(loc_id, display_type, files)
  return if files.empty?
  _, sets_resp = asc(:get, "/v1/appStoreVersionLocalizations/#{loc_id}/appScreenshotSets")
  target_set = (sets_resp["data"] || []).find { |s| s.dig("attributes", "screenshotDisplayType") == display_type }
  if target_set
    set_id = target_set["id"]
    _, cur_shots = asc(:get, "/v1/appScreenshotSets/#{set_id}/appScreenshots")
    (cur_shots["data"] || []).each do |sh|
      c_del, _ = asc(:delete, "/v1/appScreenshots/#{sh['id']}")
      puts "    Deleted old screenshot #{sh['id']} (HTTP #{c_del})"
    end
  else
    c, r = asc(:post, "/v1/appScreenshotSets", {
      data: {
        type: "appScreenshotSets",
        attributes: { screenshotDisplayType: display_type },
        relationships: { appStoreVersionLocalization: { data: { type: "appStoreVersionLocalizations", id: loc_id } } }
      }
    })
    abort("Create screenshotSet #{display_type} failed: HTTP #{c} #{r}") if c >= 300
    set_id = r.dig("data", "id")
  end

  files.sort.each do |fpath|
    bytes = File.binread(fpath)
    md5_hex = Digest::MD5.hexdigest(bytes)
    fname = File.basename(fpath)
    c, r = asc(:post, "/v1/appScreenshots", {
      data: {
        type: "appScreenshots",
        attributes: { fileName: fname, fileSize: bytes.bytesize },
        relationships: { appScreenshotSet: { data: { type: "appScreenshotSets", id: set_id } } }
      }
    })
    abort("Reserve screenshot #{fname} failed: HTTP #{c} #{r}") if c >= 300
    shot_id = r.dig("data", "id")
    ops = r.dig("data", "attributes", "uploadOperations") || []
    ops.each do |op|
      up_uri = URI(op["url"])
      up_req = Net::HTTP::Put.new(up_uri)
      (op["requestHeaders"] || []).each { |h| up_req[h["name"]] = h["value"] }
      slice = bytes.byteslice(op["offset"], op["length"])
      up_res = Net::HTTP.start(up_uri.hostname, up_uri.port, use_ssl: true, read_timeout: 90) { |h| h.request(up_req, slice) }
      abort("Chunk upload failed for #{fname}: HTTP #{up_res.code}") if up_res.code.to_i >= 300
    end
    c2, r2 = asc(:patch, "/v1/appScreenshots/#{shot_id}", {
      data: { type: "appScreenshots", id: shot_id, attributes: { uploaded: true, sourceFileChecksum: md5_hex } }
    })
    abort("Commit screenshot #{fname} failed: HTTP #{c2} #{r2}") if c2 >= 300
    puts "    Uploaded #{display_type}: #{fname} -> #{shot_id}"
  end
end

def sync_review_detail(version_id, notes_path = nil)
  rev_dir = File.join(FASTLANE_DIR, "metadata/review_information")
  notes_file = notes_path || File.join(rev_dir, "notes.txt")
  attrs = {
    contactFirstName: File.read(File.join(rev_dir, "first_name.txt"), encoding: "utf-8").strip,
    contactLastName: File.read(File.join(rev_dir, "last_name.txt"), encoding: "utf-8").strip,
    contactPhone: File.read(File.join(rev_dir, "phone_number.txt"), encoding: "utf-8").strip,
    contactEmail: File.read(File.join(rev_dir, "email_address.txt"), encoding: "utf-8").strip,
    demoAccountRequired: false,
    notes: File.read(notes_file, encoding: "utf-8").strip
  }
  _, cur = asc(:get, "/v1/appStoreVersions/#{version_id}/appStoreReviewDetail")
  if cur.dig("data", "id")
    rid = cur["data"]["id"]
    c, r = asc(:patch, "/v1/appStoreReviewDetails/#{rid}", {
      data: { type: "appStoreReviewDetails", id: rid, attributes: attrs }
    })
    abort("Update reviewDetail failed: HTTP #{c} #{r}") if c >= 300
    puts "  Updated appStoreReviewDetail #{rid}"
  else
    c, r = asc(:post, "/v1/appStoreReviewDetails", {
      data: {
        type: "appStoreReviewDetails",
        attributes: attrs,
        relationships: { appStoreVersion: { data: { type: "appStoreVersions", id: version_id } } }
      }
    })
    abort("Create reviewDetail failed: HTTP #{c} #{r}") if c >= 300
    puts "  Created appStoreReviewDetail"
  end
end

def wait_screenshots_complete(version_id, max_attempts: 24)
  max_attempts.times do |i|
    _, lresp = asc(:get, "/v1/appStoreVersions/#{version_id}/appStoreVersionLocalizations")
    pending = 0
    failed = []
    (lresp["data"] || []).each do |loc|
      _, sresp = asc(:get, "/v1/appStoreVersionLocalizations/#{loc['id']}/appScreenshotSets")
      (sresp["data"] || []).each do |set|
        _, shresp = asc(:get, "/v1/appScreenshotSets/#{set['id']}/appScreenshots")
        (shresp["data"] || []).each do |sh|
          st = sh.dig("attributes", "assetDeliveryState", "state")
          if st == "FAILED"
            failed << "#{loc.dig('attributes','locale')}/#{set.dig('attributes','screenshotDisplayType')}/#{sh.dig('attributes','fileName')}: #{sh.dig('attributes','assetDeliveryState','errors')}"
          elsif st != "COMPLETE"
            pending += 1
          end
        end
      end
    end
    abort("Screenshot processing FAILED:\n#{failed.join("\n")}") unless failed.empty?
    if pending == 0
      puts "  ✅ All screenshots COMPLETE for version #{version_id}"
      return
    end
    puts "  ⏳ Waiting for #{pending} screenshots to finish processing [#{i + 1}/#{max_attempts}]..."
    sleep 5
  end
  abort("Timed out waiting for screenshots on version #{version_id}")
end

def ensure_age_rating
  _, infos = asc(:get, "/v1/apps/#{APP_ID}/appInfos")
  (infos["data"] || []).each do |info|
    _, age = asc(:get, "/v1/appInfos/#{info['id']}/ageRatingDeclaration")
    aid = age.dig("data", "id")
    next unless aid
    c, _ = asc(:patch, "/v1/ageRatingDeclarations/#{aid}", {
      data: { type: "ageRatingDeclarations", id: aid, attributes: { socialMedia: false, socialMediaAgeRestricted: false } }
    })
    puts "  AgeRatingDeclaration #{aid} synced (HTTP #{c})" if c < 300
  end
end

def cancel_active_submissions_if_needed(platform_enum, version_id = nil)
  canceled_any = false
  _, subs_resp = asc(:get, "/v1/apps/#{APP_ID}/reviewSubmissions?filter[platform]=#{platform_enum}&limit=10")
  (subs_resp["data"] || []).each do |sub|
    st = sub.dig("attributes", "state")
    sid = sub["id"]
    if %w[WAITING_FOR_REVIEW SUBMITTED UNRESOLVED_ISSUES RESOLVING_ISSUES].include?(st)
      c, r = asc(:patch, "/v1/reviewSubmissions/#{sid}", {
        data: { type: "reviewSubmissions", id: sid, attributes: { canceled: true } }
      })
      puts "  Canceled submission #{sid} [#{platform_enum}] (was #{st}) -> HTTP #{c}"
      abort("Failed to cancel submission #{sid}: #{r}") if c >= 300
      canceled_any = true
    end
  end
  if canceled_any && version_id
    10.times do
      _, vr = asc(:get, "/v1/appStoreVersions/#{version_id}")
      vst = vr.dig("data", "attributes", "appStoreState")
      puts "  Waiting for version unlock: state=#{vst}"
      break unless %w[WAITING_FOR_REVIEW IN_REVIEW].include?(vst)
      sleep 3
    end
  end
end

def bind_build_if_needed(ver_id, build_id, build_version, platform_label)
  c_cur, cur = asc(:get, "/v1/appStoreVersions/#{ver_id}/build")
  if c_cur < 300 && cur.dig("data", "id") == build_id
    puts "  #{platform_label} build #{build_version} (#{build_id}) already bound."
    return
  end
  5.times do |attempt|
    c, r = asc(:patch, "/v1/appStoreVersions/#{ver_id}/relationships/build", {
      data: { type: "builds", id: build_id }
    })
    if c < 300
      puts "  Bound #{platform_label} build #{build_version} (#{build_id})"
      return
    end
    puts "  Bind #{platform_label} build retry #{attempt + 1}/5 (HTTP #{c})..."
    sleep 4
  end
  abort("Bind #{platform_label} build failed after retries")
end

def submit_version_for_review(platform_enum, version_id)
  _, subs_resp = asc(:get, "/v1/apps/#{APP_ID}/reviewSubmissions?filter[platform]=#{platform_enum}&limit=10")
  active_sub = nil
  (subs_resp["data"] || []).each do |sub|
    st = sub.dig("attributes", "state")
    sid = sub["id"]
    puts "  Found submission #{sid} [#{platform_enum}] state=#{st}"
    if %w[UNRESOLVED_ISSUES RESOLVING_ISSUES].include?(st)
      asc(:patch, "/v1/reviewSubmissions/#{sid}", { data: { type: "reviewSubmissions", id: sid, attributes: { canceled: true } } })
      puts "    Canceled stale submission #{sid}"
    elsif st == "READY_FOR_REVIEW"
      active_sub = sid
    elsif %w[WAITING_FOR_REVIEW IN_REVIEW].include?(st)
      puts "    Already in review state #{st}!"
      return
    end
  end

  if active_sub.nil?
    c, r = asc(:post, "/v1/reviewSubmissions", {
      data: {
        type: "reviewSubmissions",
        attributes: { platform: platform_enum },
        relationships: { app: { data: { type: "apps", id: APP_ID } } }
      }
    })
    abort("Create reviewSubmission (#{platform_enum}) failed: HTTP #{c} #{r}") if c >= 300
    active_sub = r.dig("data", "id")
    puts "  Created reviewSubmission [#{platform_enum}]: #{active_sub}"
  end

  _, items_resp = asc(:get, "/v1/reviewSubmissions/#{active_sub}/items")
  has_ver = (items_resp["data"] || []).any? { |it| it.dig("relationships", "appStoreVersion", "data", "id") == version_id }
  unless has_ver
    c, r = asc(:post, "/v1/reviewSubmissionItems", {
      data: {
        type: "reviewSubmissionItems",
        relationships: {
          reviewSubmission: { data: { type: "reviewSubmissions", id: active_sub } },
          appStoreVersion: { data: { type: "appStoreVersions", id: version_id } }
        }
      }
    })
    abort("Add reviewSubmissionItem failed: HTTP #{c} #{r}") if c >= 300
    puts "  Added version #{version_id} to submission #{active_sub}"
  end

  c, r = asc(:patch, "/v1/reviewSubmissions/#{active_sub}", {
    data: { type: "reviewSubmissions", id: active_sub, attributes: { submitted: true } }
  })
  abort("Submit for review (#{platform_enum}) failed: HTTP #{c} #{r}") if c >= 300
  puts "  🚀 Submitted [#{platform_enum}] for App Review! newState=#{r.dig('data', 'attributes', 'state')}"
end

puts "=== 0. 检查并确保 AgeRatingDeclaration 与共享元数据 ==="
ensure_age_rating

if options[:platforms].include?("macos")
  puts "\n=== [MAC_OS] 同步 #{TARGET_VERSION} ==="
  mac_ver = ensure_version("MAC_OS", TARGET_VERSION)
  mac_ver_id = mac_ver["id"]
  cancel_active_submissions_if_needed("MAC_OS", mac_ver_id) unless options[:sync_only]
  if options[:mac_build]
    mac_build_id = wait_for_valid_build(options[:mac_build], "MAC_OS")
    bind_build_if_needed(mac_ver_id, mac_build_id, options[:mac_build], "MAC_OS")
  end
  mac_locs = sync_localizations(mac_ver_id, File.join(FASTLANE_DIR, "metadata_mac"))
  mac_locs.each do |loc, loc_id|
    files = Dir.glob(File.join(FASTLANE_DIR, "screenshots_mac", loc, "*.jpg"))
    replace_screenshot_set(loc_id, "APP_DESKTOP", files)
  end
  sync_review_detail(mac_ver_id, File.join(FASTLANE_DIR, "metadata_mac/review_notes.txt"))
  wait_screenshots_complete(mac_ver_id)
  submit_version_for_review("MAC_OS", mac_ver_id) unless options[:sync_only]
end

if options[:platforms].include?("ios")
  puts "\n=== [IOS] 同步 #{TARGET_VERSION} ==="
  ios_ver = ensure_version("IOS", TARGET_VERSION)
  ios_ver_id = ios_ver["id"]
  cancel_active_submissions_if_needed("IOS", ios_ver_id) unless options[:sync_only]
  if options[:ios_build]
    ios_build_id = wait_for_valid_build(options[:ios_build], "IOS")
    bind_build_if_needed(ios_ver_id, ios_build_id, options[:ios_build], "IOS")
  end
  ios_locs = sync_localizations(ios_ver_id, File.join(FASTLANE_DIR, "metadata"))
  ios_locs.each do |loc, loc_id|
    sdir = File.join(FASTLANE_DIR, "screenshots", loc)
    iphone67 = Dir.glob(File.join(sdir, "[1-7]_*.png"))
    iphone_duo = Dir.glob(File.join(sdir, "duo_*.png"))
    w10 = Dir.glob(File.join(sdir, "watch_*_series10_*.png"))
    w7 = Dir.glob(File.join(sdir, "watch_*_series7_*.png"))
    w4 = Dir.glob(File.join(sdir, "watch_*_series4_*.png"))
    w3 = Dir.glob(File.join(sdir, "watch_*_series3_*.png"))

    replace_screenshot_set(loc_id, "APP_IPHONE_67", iphone67)
    replace_screenshot_set(loc_id, "APP_IPHONE_DUO", iphone_duo)
    replace_screenshot_set(loc_id, "APP_WATCH_SERIES_10", w10)
    replace_screenshot_set(loc_id, "APP_WATCH_SERIES_7", w7)
    replace_screenshot_set(loc_id, "APP_WATCH_SERIES_4", w4)
    replace_screenshot_set(loc_id, "APP_WATCH_SERIES_3", w3)
  end
  sync_review_detail(ios_ver_id)
  wait_screenshots_complete(ios_ver_id)
  submit_version_for_review("IOS", ios_ver_id) unless options[:sync_only]
end

puts "\n🎉 ALL DONE!"
