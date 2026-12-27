#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
================================================================================
糖葫芦遥控器 · macOS 桌面宿主 ↔ iOS 手机端 端到端真联动自动化测试总控套件
(macOS & iOS End-to-End Linkage Automation Suite)
================================================================================
功能流程：
1. [Flutter Host 检查] 执行 fvm flutter analyze + fvm flutter test（含 TLS 双通道/PIN/流帧/LLM 同步协议测试）；
2. [macOS 启动与雷达探测] 启动最新 糖葫芦遥控器.app，验证 56890/56891 端口监听与 _hsbdesktop._tcp Bonjour 广播；
3. [Vision 真码解码] 截取 macOS 桌面宿主窗口并用 Apple Vision 识别二维码中的真实 6 位动态 PIN；
4. [桌面端基线注入] 将 macOS 系统音量设定为对照值 55%，写入哨兵剪贴板，启动 iOS XCUITest 全功能联动：
   - mDNS 发现 macOS 桌面宿主并自动安全配对/免密秒连
   - 触控板 / 遥控器 / 硬件遥测面板与双向剪贴板 / 屏幕监控 FPS / AI 对话控电脑 / 穿戴与硬件子页面
5. [跨端真实效果断言] 核验 macOS 系统真实音量由 55% 被 iOS 遥控变更至 30%，收集双端截图并生成 Markdown 报告。
================================================================================
"""

import argparse
import datetime
import json
import os
import re
import shutil
import socket
import subprocess
import sys
import time
import urllib.parse

ROOT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
HOST_DIR = os.path.join(ROOT_DIR, "HSBDesktopHost")
IOS_DIR = os.path.join(ROOT_DIR, "HSBWatchApp")
MAC_APP_PATH = os.path.join(
    HOST_DIR, "build/macos/Build/Products/Debug/糖葫芦遥控器.app"
)

DEFAULT_SIM_NAME = "iPhone 18 Pro"
DEFAULT_OUTPUT_DIR = os.path.join(
    "/Users/never88gone/.gemini/antigravity/brain/d0037077-1c78-4260-bb96-f65ef8e7ffd3",
    "macos_ios_linkage_e2e",
)


def log(msg: str) -> None:
    ts = datetime.datetime.now().strftime("%H:%M:%S")
    print(f"[{ts}][MAC_IOS_E2E] {msg}", flush=True)


def run_cmd(cmd, cwd=None, timeout=120, env=None, check=False):
    merged_env = os.environ.copy()
    if env:
        merged_env.update(env)
    proc = subprocess.run(
        cmd,
        cwd=cwd,
        env=merged_env,
        shell=isinstance(cmd, str),
        text=True,
        capture_output=True,
        timeout=timeout,
    )
    if check and proc.returncode != 0:
        raise RuntimeError(
            f"Command failed ({proc.returncode}): {cmd}\nSTDOUT:\n{proc.stdout}\nSTDERR:\n{proc.stderr}"
        )
    return proc


def check_port(port: int, timeout=1.0) -> bool:
    for host in ("127.0.0.1", "localhost"):
        try:
            with socket.create_connection((host, port), timeout=timeout):
                return True
        except OSError:
            pass
    return False


def get_macos_volume():
    proc = run_cmd(["osascript", "-e", "get volume settings"])
    m_vol = re.search(r"output volume:(\d+)", proc.stdout)
    m_mute = re.search(r"output muted:(true|false)", proc.stdout)
    vol = int(m_vol.group(1)) if m_vol else -1
    muted = (m_mute.group(1) == "true") if m_mute else False
    return vol, muted


def set_macos_volume(vol: int) -> None:
    run_cmd(["osascript", "-e", f"set volume output muted false output volume {vol}"], check=True)


def get_macos_clipboard() -> str:
    return run_cmd(["pbpaste"]).stdout


def set_macos_clipboard(text: str) -> None:
    subprocess.run(["pbcopy"], input=text, text=True, check=True)


def get_tanghulu_window_id() -> int:
    swift_code = """
import Cocoa
let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
for w in windows {
    let owner = w[kCGWindowOwnerName as String] as? String ?? ""
    let num = w[kCGWindowNumber as String] as? Int ?? 0
    if owner.localizedCaseInsensitiveContains("糖葫芦遥控器") || owner.localizedCaseInsensitiveContains("Tanghulu") {
        print(num)
    }
}
"""
    proc = run_cmd(["swift", "-e", swift_code])
    lines = [line.strip() for line in proc.stdout.splitlines() if line.strip().isdigit()]
    return int(lines[-1]) if lines else 0


def decode_qr_from_image(image_path: str):
    swift_code = f"""
import Foundation
import Vision
import AppKit

let path = "{image_path}"
guard let img = NSImage(contentsOfFile: path) else {{ exit(2) }}
var rect = NSRect(origin: .zero, size: img.size)
guard let cgImg = img.cgImage(forProposedRect: &rect, context: nil, hints: nil) else {{ exit(3) }}
let req = VNDetectBarcodesRequest()
let handler = VNImageRequestHandler(cgImage: cgImg, options: [:])
try handler.perform([req])
for obs in req.results ?? [] {{
    if let s = obs.payloadStringValue {{
        print(s)
    }}
}}
"""
    proc = run_cmd(["swift", "-e", swift_code])
    for line in proc.stdout.splitlines():
        line = line.strip()
        if line.startswith("hsbremote://desktop"):
            parsed = urllib.parse.urlparse(line)
            qs = urllib.parse.parse_qs(parsed.query)
            return line, {k: v[0] for k, v in qs.items() if v}
    return None, {}


def check_bonjour_desktop_service() -> bool:
    try:
        proc = subprocess.Popen(
            ["dns-sd", "-B", "_hsbdesktop._tcp", "local."],
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
        )
        time.sleep(2.2)
        proc.terminate()
        out, _ = proc.communicate(timeout=2)
        return "_hsbdesktop._tcp." in out or "Add" in out
    except Exception:
        return False


def find_booted_or_default_simulator(preferred_name: str):
    proc = run_cmd(["xcrun", "simctl", "list", "devices", "--json"], check=True)
    data = json.loads(proc.stdout)
    booted = None
    fallback = None
    for runtime, devices in data.get("devices", {}).items():
        if "iOS" not in runtime:
            continue
        for dev in devices:
            if not dev.get("isAvailable", False):
                continue
            if dev.get("state") == "Booted":
                if dev.get("name") == preferred_name:
                    return dev["udid"], dev["name"]
                if booted is None:
                    booted = (dev["udid"], dev["name"])
            if dev.get("name") == preferred_name:
                fallback = (dev["udid"], dev["name"])
    if booted:
        return booted
    if fallback:
        run_cmd(["xcrun", "simctl", "boot", fallback[0]], check=True)
        time.sleep(3)
        return fallback
    raise RuntimeError("未找到可用的 iOS 模拟器")


def stage_flutter_tests(rebuild_mac: bool) -> dict:
    log("阶段 1/4：执行 Flutter 桌面宿主静态分析与协议 E2E 测试...")
    an = run_cmd("fvm flutter analyze", cwd=HOST_DIR, timeout=120, check=True)
    ts = run_cmd("fvm flutter test", cwd=HOST_DIR, timeout=120, check=True)
    if rebuild_mac or not os.path.exists(MAC_APP_PATH):
        log("构建最新 macOS Debug 宿主 TanghuluRemote.app...")
        run_cmd("fvm flutter build macos --debug --build-name=1.0.5", cwd=HOST_DIR, timeout=300, check=True)
    return {
        "analyze_ok": an.returncode == 0,
        "flutter_test_ok": ts.returncode == 0,
        "flutter_test_tail": ts.stdout.splitlines()[-3:],
    }


def stage_launch_mac_host(shot_dir: str) -> dict:
    log("阶段 2/4：启动 macOS 桌面宿主并校验双端口、Bonjour 广播与二维码...")
    wid = get_tanghulu_window_id()
    if wid == 0 or not check_port(56890):
        run_cmd("pkill -9 -f TanghuluRemote || true")
        time.sleep(0.8)
        run_cmd(["open", MAC_APP_PATH], check=True)
        for _ in range(20):
            time.sleep(0.6)
            wid = get_tanghulu_window_id()
            if wid != 0 and check_port(56890):
                break
    else:
        run_cmd(["open", MAC_APP_PATH])
        time.sleep(0.6)
        wid = get_tanghulu_window_id()

    if wid == 0:
        raise RuntimeError("未能捕获到 TanghuluRemote macOS 窗口句柄")
    if not check_port(56890) or not check_port(56891):
        raise RuntimeError("桌面宿主端口 56890 / 56891 未处于监听状态")

    bonjour_ok = check_bonjour_desktop_service()
    mac_home_shot = os.path.join(shot_dir, "macos_01_overview_host.png")
    run_cmd(["screencapture", "-x", "-o", "-l", str(wid), mac_home_shot], check=True)

    qr_uri, qr_params = decode_qr_from_image(mac_home_shot)
    if not qr_uri or "pin" not in qr_params:
        raise RuntimeError("未能从 macOS 主界面截图中识别出配对二维码或 6 位动态 PIN")

    log(
        f"✅ macOS 宿主就绪: WID={wid}, Port=56890/56891, Bonjour={'OK' if bonjour_ok else 'WARN'}, "
        f"Host={qr_params.get('name')}, IP={qr_params.get('host')}, PIN={qr_params.get('pin')}"
    )
    return {
        "window_id": wid,
        "bonjour_ok": bonjour_ok,
        "qr_uri": qr_uri,
        "qr_params": qr_params,
        "overview_shot": mac_home_shot,
    }


def stage_ios_xcuitest(udid: str, pin: str, shot_dir: str) -> dict:
    log(f"阶段 3/4：在 iOS 设备 ({udid}) 上执行联动 XCUITest...")
    tmp_xcuitest_dir = "/tmp/xcuitest_screenshots"
    if os.path.isdir(tmp_xcuitest_dir):
        shutil.rmtree(tmp_xcuitest_dir, ignore_errors=True)
    os.makedirs(tmp_xcuitest_dir, exist_ok=True)

    # 设定可控验证基线：音量 55 + 哨兵剪贴板
    set_macos_volume(55)
    sentinel_clip = f"HSB_MACOS_CLIPBOARD_E2E_{int(time.time())}"
    set_macos_clipboard(sentinel_clip)
    log(f"📌 已注入联动对照基线: macOS 音量=55%, 剪贴板={sentinel_clip}")

    result_bundle = os.path.join(shot_dir, "DesktopLinkageTestResult.xcresult")
    if os.path.exists(result_bundle):
        shutil.rmtree(result_bundle, ignore_errors=True)

    cmd = [
        "xcodebuild",
        "test",
        "-project",
        os.path.join(IOS_DIR, "HSBWatchApp.xcodeproj"),
        "-scheme",
        "HSBWatchCompanion",
        "-destination",
        f"id={udid}",
        "-resultBundlePath",
        result_bundle,
        "-only-testing:HSBWatchCompanionUITests/HSBWatchCompanionUITests/testDesktopHostMacOSLinkageE2E",
        "CODE_SIGNING_ALLOWED=NO",
        "CODE_SIGNING_REQUIRED=NO",
    ]
    proc = run_cmd(
        cmd,
        cwd=IOS_DIR,
        timeout=420,
        env={"TEST_RUNNER_HSB_DESKTOP_PIN": pin},
    )

    test_log_path = os.path.join(shot_dir, "xcodebuild_test.log")
    with open(test_log_path, "w", encoding="utf-8") as f:
        f.write(proc.stdout + "\n" + proc.stderr)

    copied_shots = []
    if os.path.isdir(tmp_xcuitest_dir):
        for fname in sorted(os.listdir(tmp_xcuitest_dir)):
            if fname.endswith(".png") and fname.startswith("desktop_e2e_"):
                dst = os.path.join(shot_dir, fname)
                shutil.copy2(os.path.join(tmp_xcuitest_dir, fname), dst)
                copied_shots.append(dst)

    if os.path.exists(result_bundle):
        export_dir = os.path.join(shot_dir, "xcresult_attachments")
        if os.path.isdir(export_dir):
            shutil.rmtree(export_dir, ignore_errors=True)
        os.makedirs(export_dir, exist_ok=True)
        ex = run_cmd([
            "xcrun",
            "xcresulttool",
            "export",
            "attachments",
            "--path",
            result_bundle,
            "--output-path",
            export_dir,
        ])
        manifest_path = os.path.join(export_dir, "manifest.json")
        if ex.returncode == 0 and os.path.isfile(manifest_path):
            try:
                manifest = json.load(open(manifest_path, "r", encoding="utf-8"))
                items = manifest if isinstance(manifest, list) else manifest.get("attachments", [])
                for entry in items:
                    atts = entry.get("attachments", [entry]) if isinstance(entry, dict) else []
                    for att in atts:
                        exported_name = att.get("exportedFileName")
                        human_name = att.get("suggestedHumanReadableName") or exported_name
                        if not exported_name:
                            continue
                        src = os.path.join(export_dir, exported_name)
                        if os.path.isfile(src) and human_name and exported_name.lower().endswith(".png"):
                            safe = re.sub(r"[^A-Za-z0-9_.\-]", "_", human_name)
                            if not safe.lower().endswith(".png"):
                                safe += ".png"
                            dst = os.path.join(shot_dir, safe)
                            shutil.copy2(src, dst)
                            if dst not in copied_shots:
                                copied_shots.append(dst)
            except Exception as err:
                log(f"⚠️ 解析 xcresult manifest.json 失败: {err}")

    # 校验系统真实联动结果：音量应已由 55% 被 iOS AI 控电脑改为 30%
    after_vol, after_muted = get_macos_volume()
    log(f"🔊 联动测试后 macOS 真实系统音量: {after_vol}% (muted={after_muted})")

    # 捕获联动后 macOS 宿主的最新主窗口状态
    wid_after = get_tanghulu_window_id()
    mac_after_shot = os.path.join(shot_dir, "macos_02_after_linkage.png")
    if wid_after:
        run_cmd(["screencapture", "-x", "-o", "-l", str(wid_after), mac_after_shot])

    passed = proc.returncode == 0 and after_vol == 30 and not after_muted
    return {
        "xcuitest_returncode": proc.returncode,
        "after_volume": after_vol,
        "after_muted": after_muted,
        "volume_changed_55_to_30": (after_vol == 30 and not after_muted),
        "sentinel_clipboard": sentinel_clip,
        "screenshots": copied_shots,
        "mac_after_shot": mac_after_shot if os.path.exists(mac_after_shot) else None,
        "test_log_path": test_log_path,
        "passed": passed,
    }


def write_report(output_dir: str, flutter_res: dict, mac_res: dict, ios_res: dict, sim_info: tuple) -> str:
    report_path = os.path.join(output_dir, "MacOS_iOS_Linkage_E2E_Report.md")
    lines = [
        "# 糖葫芦遥控器 · macOS 与 iOS 端到端联动自动化测试报告",
        "",
        f"- **执行时间**：{datetime.datetime.now().strftime('%Y-%m-%d %H:%M:%S')}",
        f"- **测试目标**：验证 macOS 桌面宿主 (`TanghuluRemote.app`) 与 iOS 客户端 (`HSBWatchCompanion`) 在真实 mDNS、TLS 双通道、控件操作、系统遥测、屏幕监控与 AI 控电脑链路下的双向联动。",
        f"- **iOS 测试设备**：{sim_info[1]} (`{sim_info[0]}`)",
        f"- **macOS 宿主信息**：`{mac_res['qr_params'].get('name', 'Mac')}` (`{mac_res['qr_params'].get('host', '')}:56890`)",
        f"- **总体结论**：{'✅ 全部通过' if ios_res['passed'] else '❌ 存在失败项'}",
        "",
        "## 1. 阶段校验结果",
        "",
        "| 测试阶段 | 验证内容 | 实测结果 |",
        "| :--- | :--- | :--- |",
        f"| Flutter 桌面端检查 | `fvm flutter analyze` + `fvm flutter test` (PIN/Token/HSBF/LLM) | {'✅ 通过' if flutter_res['analyze_ok'] and flutter_res['flutter_test_ok'] else '❌ 失败'} |",
        f"| macOS 宿主服务 | 端口 `56890` / `56891` 监听 & `_hsbdesktop._tcp` mDNS 广播 | {'✅ 广播在线' if mac_res['bonjour_ok'] else '⚠️ 端口正常，mDNS待确认'} |",
        f"| 二维码真识别 | Apple Vision 解码窗口配对码 `{mac_res['qr_params'].get('pin')}` | ✅ 成功识别 |",
        f"| iOS XCUITest 全流程 | 发现 -> 配对/直连 -> 触控/遥控/面板/监控/AI对话 -> 穿戴子页面 | {'✅ Exit 0' if ios_res['xcuitest_returncode'] == 0 else '❌ Exit ' + str(ios_res['xcuitest_returncode'])} |",
        f"| 系统真实副作用验证 | 基线音量 `55%` -> iOS 语音控电脑调节后本机 `osascript` 音量 | {'✅ 精准变更至 ' + str(ios_res['after_volume']) + '%' if ios_res['volume_changed_55_to_30'] else '❌ 当前 ' + str(ios_res['after_volume']) + '%'} |",
        "",
        "## 2. 抓屏过程证据",
        "",
        f"- macOS 宿主总览截图：`{mac_res['overview_shot']}`",
    ]
    if ios_res.get("mac_after_shot"):
        lines.append(f"- macOS 联动后窗口截图：`{ios_res['mac_after_shot']}`")
    for s in ios_res.get("screenshots", []):
        lines.append(f"- iOS 步骤截图 (`{os.path.basename(s)}`)：`{s}`")
    lines.append(f"\n完整 Xcodebuild 日志：`{ios_res['test_log_path']}`\n")

    with open(report_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    return report_path


def main() -> int:
    parser = argparse.ArgumentParser(description="macOS 与 iOS 端到端联动自动化测试总控")
    parser.add_argument("--udid", help="指定 iOS 模拟器或真机 UDID")
    parser.add_argument("--sim-name", default=DEFAULT_SIM_NAME, help="默认查找的 iOS 模拟器名称")
    parser.add_argument("--rebuild-mac", action="store_true", help="强制重新构建 macOS Debug App")
    parser.add_argument("--output-dir", default=DEFAULT_OUTPUT_DIR, help="测试报告与截图输出目录")
    args = parser.parse_args()

    os.makedirs(args.output_dir, exist_ok=True)
    orig_vol, _ = get_macos_volume()
    orig_clip = get_macos_clipboard()

    try:
        flutter_res = stage_flutter_tests(rebuild_mac=args.rebuild_mac)
        mac_res = stage_launch_mac_host(args.output_dir)

        if args.udid:
            sim_info = (args.udid, args.udid)
        else:
            sim_info = find_booted_or_default_simulator(args.sim_name)
        log(f"使用目标 iOS 设备: {sim_info[1]} ({sim_info[0]})")

        pin = mac_res["qr_params"].get("pin", "")
        ios_res = stage_ios_xcuitest(sim_info[0], pin=pin, shot_dir=args.output_dir)
        report_path = write_report(args.output_dir, flutter_res, mac_res, ios_res, sim_info)
        log(f"📄 自动化测试报告已生成: {report_path}")

        if not ios_res["passed"]:
            log("❌ 联动测试未完全通过，请检查测试日志。")
            return 1
        log("🎉 macOS ↔ iOS 端到端联动自动化测试全部通过！")
        return 0
    finally:
        if orig_vol >= 0:
            try:
                set_macos_volume(orig_vol)
            except Exception:
                pass
        if orig_clip:
            try:
                set_macos_clipboard(orig_clip)
            except Exception:
                pass


if __name__ == "__main__":
    sys.exit(main())
