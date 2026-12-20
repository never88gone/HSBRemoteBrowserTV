#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
生成符合 App Store 官方最新规格的中英文 iOS (1290x2796, APP_IPHONE_67) 与 iPhone Duo (1398x2034 / 2007x2853) 宣传截图。
全部基于 2026-12-19 真联动端到端测试最新 UI 原图合成，纯 RGB 无 Alpha 通道。
"""

import os
from PIL import Image, ImageDraw, ImageFont, ImageFilter

E2E_DIR = "/Users/never88gone/.gemini/antigravity/brain/d0037077-1c78-4260-bb96-f65ef8e7ffd3/scratch/redacted"
OUT_ROOT = "/Volumes/MacintoshData/Work/MY/Project/Product/HSBRemoteBrowserTV/HSBWatchApp/fastlane/screenshots"

FONT_ZH = "/System/Library/Fonts/Hiragino Sans GB.ttc"
FONT_EN = "/System/Library/Fonts/SFNS.ttf"

SRC_HOME = os.path.join(E2E_DIR, "desktop_e2e_01_home.png")
SRC_TRACKPAD = os.path.join(E2E_DIR, "desktop_e2e_02_trackpad.png")
SRC_REMOTE = os.path.join(E2E_DIR, "desktop_e2e_03_remote.png")
SRC_PANEL = os.path.join(E2E_DIR, "desktop_e2e_04_control_center.png")
SRC_MONITOR = os.path.join(E2E_DIR, "desktop_e2e_05_monitor.png")
SRC_AI = os.path.join(E2E_DIR, "desktop_e2e_06_ai_control.png")
SRC_WATCH = os.path.join(E2E_DIR, "desktop_e2e_07_watch_subpage.png")


def load_fit_font(path: str, text: str, max_w: int, start_size: int, min_size: int = 24) -> ImageFont.FreeTypeFont:
    tmp = Image.new("RGBA", (10, 10))
    d = ImageDraw.Draw(tmp)
    for size in range(start_size, min_size - 1, -2):
        try:
            f = ImageFont.truetype(path, size=size)
        except Exception:
            f = ImageFont.truetype("/System/Library/Fonts/HelveticaNeue.ttc", size=size)
        tb = d.textbbox((0, 0), text, font=f)
        if (tb[2] - tb[0]) <= max_w:
            return f
    return ImageFont.truetype(path, size=min_size)


def create_background(w: int, h: int, accent_rgb: tuple) -> Image.Image:
    base = Image.new("RGBA", (w, h), (14, 15, 20, 255))
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(glow)
    d.ellipse([-int(w * 0.15), -int(h * 0.12), int(w * 0.95), int(h * 0.34)], fill=(*accent_rgb, 56))
    d.ellipse([int(w * 0.15), int(h * 0.38), int(w * 1.15), int(h * 0.92)], fill=(42, 118, 232, 34))
    glow = glow.filter(ImageFilter.GaussianBlur(int(w * 0.11)))
    return Image.alpha_composite(base, glow)


def make_device_frame(inner_img: Image.Image, target_w: int, corner_radius: int = 56, border_w: int = 4) -> Image.Image:
    aspect = inner_img.height / float(inner_img.width)
    target_h = int(round(target_w * aspect))
    resized = inner_img.convert("RGBA").resize((target_w, target_h), Image.Resampling.LANCZOS)

    mask = Image.new("L", (target_w, target_h), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, target_w - 1, target_h - 1], radius=corner_radius, fill=255)
    resized.putalpha(mask)

    bezel = max(10, int(target_w * 0.015))
    fw, fh = target_w + bezel * 2, target_h + bezel * 2
    frame = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
    ImageDraw.Draw(frame).rounded_rectangle(
        [0, 0, fw - 1, fh - 1],
        radius=corner_radius + bezel,
        fill=(26, 27, 32, 255),
        outline=(92, 95, 108, 255),
        width=border_w,
    )
    frame.paste(resized, (bezel, bezel), mask)

    pad = max(36, int(target_w * 0.055))
    tw, th = fw + pad * 2, fh + pad * 2
    shadow = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        [pad + 6, pad + 20, pad + fw - 6, pad + fh + 14],
        radius=corner_radius + bezel + 4,
        fill=(0, 0, 0, 175),
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(max(18, int(target_w * 0.03))))
    shadow.alpha_composite(frame, (pad, pad))
    return shadow


def render_poster(w: int, h: int, title: str, subtitle: str, src_path: str, out_path: str, is_en: bool, accent_rgb=(229, 57, 53)):
    canvas = create_background(w, h, accent_rgb)
    draw = ImageDraw.Draw(canvas)

    font_path = FONT_EN if is_en else FONT_ZH
    max_text_w = int(w * 0.88)
    title_start = int(w * 0.058)
    sub_start = int(w * 0.030)

    f_title = load_fit_font(font_path, title, max_text_w, title_start, min_size=28)
    f_sub = load_fit_font(font_path, subtitle, max_text_w, sub_start, min_size=20)

    tb = draw.textbbox((0, 0), title, font=f_title)
    tw = tb[2] - tb[0]
    th = tb[3] - tb[1]
    top_margin = int(h * 0.062)
    draw.text(((w - tw) // 2, top_margin), title, font=f_title, fill=(248, 249, 252, 255))

    sb = draw.textbbox((0, 0), subtitle, font=f_sub)
    sw = sb[2] - sb[0]
    sub_y = top_margin + th + int(h * 0.020)
    draw.text(((w - sw) // 2, sub_y), subtitle, font=f_sub, fill=(185, 191, 206, 255))

    raw = Image.open(src_path)
    # 自适应保证手机展示框在各种画布比例 (6.7" 1290x2796, Duo Cover 1398x2034, Duo Inner 2007x2853) 下完全不裁切底部关键区或合理微溢
    header_bottom = sub_y + (sb[3] - sb[1]) + int(h * 0.028)
    avail_h = h - header_bottom - int(h * 0.025)
    aspect = raw.height / float(raw.width)
    max_device_w_by_h = int(avail_h / aspect * 0.94)
    target_device_w = min(int(w * 0.80), max_device_w_by_h)
    corner_r = max(34, int(target_device_w * 0.056))

    widget = make_device_frame(raw, target_w=target_device_w, corner_radius=corner_r)
    px = (w - widget.width) // 2
    py = header_bottom + max(0, (avail_h - widget.height) // 2)
    canvas.alpha_composite(widget, (px, py))

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    canvas.convert("RGB").save(out_path, "PNG", optimize=True)


def main():
    items = {
        "zh-Hans": [
            (
                "1_home_hub.png",
                "极简跨端控制中枢",
                "桌面宿主、Apple TV 与客厅大屏一触即连",
                SRC_HOME,
                (229, 57, 53),
            ),
            (
                "2_desktop_trackpad.png",
                "电脑无线高精度触控板",
                "单指流畅指针 · 快捷快捷键 · 双指无级滚轮滚动",
                SRC_TRACKPAD,
                (229, 57, 53),
            ),
            (
                "3_ai_voice_control.png",
                "AI 数字人实时语音控电脑",
                "对话查硬件状态调音量 · 桌面端大模型一键同步",
                SRC_AI,
                (148, 86, 255),
            ),
            (
                "4_control_center.png",
                "1Hz 实时硬件遥测面板",
                "CPU 内存网络全观测 · 音量亮度与双向剪贴板同步",
                SRC_PANEL,
                (52, 168, 83),
            ),
            (
                "5_live_monitor.png",
                "15FPS 按需实时桌面监控",
                "720p/15fps 流畅画质 · 防误触护盾与即时快照",
                SRC_MONITOR,
                (42, 125, 255),
            ),
            (
                "6_desktop_remote.png",
                "电脑多媒体与演讲遥控器",
                "播放暂停 · 方向导航 · Keynote / PPT 演示翻页直控",
                SRC_REMOTE,
                (229, 57, 53),
            ),
            (
                "7_watch_hardware_hub.png",
                "穿戴联动与大屏硬件枢纽",
                "Apple Watch 表冠平滑滚动 · mDNS 零配置雷达发现",
                SRC_WATCH,
                (42, 125, 255),
            ),
        ],
        "en-US": [
            (
                "1_home_hub.png",
                "Minimalist Multi-Device Hub",
                "One-Tap Connection to Desktop Hosts, Apple TV & TVs",
                SRC_HOME,
                (229, 57, 53),
            ),
            (
                "2_desktop_trackpad.png",
                "Wireless Precision Trackpad",
                "Smooth Cursor Glide · Quick Keys · Two-Finger Scroll",
                SRC_TRACKPAD,
                (229, 57, 53),
            ),
            (
                "3_ai_voice_control.png",
                "AI Avatar Voice Desktop Control",
                "Speak to Adjust Volume & Telemetry · Desktop LLM Sync",
                SRC_AI,
                (148, 86, 255),
            ),
            (
                "4_control_center.png",
                "1Hz Hardware Telemetry Center",
                "Live CPU, RAM & Network · Audio, Display & Clipboard Sync",
                SRC_PANEL,
                (52, 168, 83),
            ),
            (
                "5_live_monitor.png",
                "15FPS On-Demand Screen Monitor",
                "Adaptive Quality Presets · View Guard & Instant Snapshot",
                SRC_MONITOR,
                (42, 125, 255),
            ),
            (
                "6_desktop_remote.png",
                "Desktop Media & Slide Remote",
                "Playback Control · D-Pad · Keynote / PPT Presentation",
                SRC_REMOTE,
                (229, 57, 53),
            ),
            (
                "7_watch_hardware_hub.png",
                "Watch & Smart Display Synergy",
                "Digital Crown Smooth Scroll · Zero-Config mDNS Discovery",
                SRC_WATCH,
                (42, 125, 255),
            ),
        ],
    }

    # APP_IPHONE_DUO 最多允许 10 张 (取前 5 个核心场景各 1 张 Cover + 1 张 Inner = 10 张)
    duo_slugs = [
        "duo_01_home_hub",
        "duo_02_desktop_trackpad",
        "duo_03_ai_voice_control",
        "duo_04_control_center",
        "duo_05_live_monitor",
    ]

    for locale, entries in items.items():
        loc_dir = os.path.join(OUT_ROOT, locale)
        is_en = (locale == "en-US")

        # 先清理旧的 1..7.*.png 和 duo_*.png，避免残留旧版图
        for f in os.listdir(loc_dir):
            if (f[:2] in ("1_", "2_", "3_", "4_", "5_", "6_", "7_") or f.startswith("duo_")) and f.endswith(".png"):
                os.remove(os.path.join(loc_dir, f))

        # 1. 生成 1290x2796 (iPhone 6.7"/6.9") 7 张主宣传图
        for fname, title, sub, src, accent in entries:
            out = os.path.join(loc_dir, fname)
            render_poster(1290, 2796, title, sub, src, out, is_en=is_en, accent_rgb=accent)
            print(f"[{locale}] 6.7 -> {fname}")

        # 2. 生成 APP_IPHONE_DUO 5 组 10 张 (1398x2034 Cover + 2007x2853 Inner)
        for idx, slug in enumerate(duo_slugs):
            _, title, sub, src, accent = entries[idx]
            cov_out = os.path.join(loc_dir, f"{slug}_cover_1398x2034.png")
            inn_out = os.path.join(loc_dir, f"{slug}_inner_2007x2853.png")
            render_poster(1398, 2034, title, sub, src, cov_out, is_en=is_en, accent_rgb=accent)
            render_poster(2007, 2853, title, sub, src, inn_out, is_en=is_en, accent_rgb=accent)
            print(f"[{locale}] Duo -> {slug} (cover + inner)")


if __name__ == "__main__":
    main()
