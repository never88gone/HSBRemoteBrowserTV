#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
生成符合 Mac App Store (APP_DESKTOP) 标准的 2560x1600 (16:10, RGB, 无 Alpha 通道) 中英文官方展示截图。
"""

import os
from PIL import Image, ImageDraw, ImageFont, ImageFilter

W, H = 2560, 1600
SCRATCH = "/Users/never88gone/.gemini/antigravity/brain/d0037077-1c78-4260-bb96-f65ef8e7ffd3/scratch"
STEPS_DIR = "/Users/never88gone/.gemini/antigravity/brain/d0037077-1c78-4260-bb96-f65ef8e7ffd3/.system_generated/steps"
OUT_ROOT = "/Volumes/MacintoshData/Work/MY/Project/Product/HSBRemoteBrowserTV/HSBWatchApp/fastlane/screenshots_mac"

MAC_RAW = os.path.join(SCRATCH, "mac_raw.png")
IOS_TRACKPAD = os.path.join(STEPS_DIR, "11588", "media_0.jpg")
IOS_REMOTE = os.path.join(STEPS_DIR, "11609", "media_0.jpg")
IOS_PANEL = os.path.join(STEPS_DIR, "11614", "media_0.jpg")
IOS_MONITOR = os.path.join(STEPS_DIR, "11621", "media_0.jpg")

ZH_FONT_BOLD = "/System/Library/Fonts/Hiragino Sans GB.ttc"
ZH_FONT_REG = "/System/Library/Fonts/Hiragino Sans GB.ttc"
EN_FONT_BOLD = "/System/Library/Fonts/SFNS.ttf"
EN_FONT_REG = "/System/Library/Fonts/SFNS.ttf"


def load_font(path: str, size: int, fallback: str = "/System/Library/Fonts/SFNS.ttf"):
    try:
        return ImageFont.truetype(path, size=size)
    except Exception:
        return ImageFont.truetype(fallback, size=size)


def make_background() -> Image.Image:
    # 深炭黑背景搭配微弱朱砂红顶部光晕，对齐 DuoDesignSystem
    bg = Image.new("RGBA", (W, H), (14, 15, 19, 255))
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(glow)
    d.ellipse([580, -320, 1980, 560], fill=(229, 57, 53, 42))
    d.ellipse([-260, 920, 980, 1860], fill=(42, 125, 255, 24))
    glow = glow.filter(ImageFilter.GaussianBlur(140))
    bg = Image.alpha_composite(bg, glow)
    return bg


def add_rounded_frame(img: Image.Image, target_w: int, radius: int, border_color=(255, 255, 255, 34), border_w: int = 3) -> Image.Image:
    ratio = target_w / img.width
    target_h = int(round(img.height * ratio))
    resized = img.convert("RGBA").resize((target_w, target_h), Image.Resampling.LANCZOS)

    mask = Image.new("L", (target_w, target_h), 0)
    md = ImageDraw.Draw(mask)
    md.rounded_rectangle([0, 0, target_w - 1, target_h - 1], radius=radius, fill=255)
    resized.putalpha(mask)

    # 柔和阴影画布
    pad = 48
    cw, ch = target_w + pad * 2, target_h + pad * 2
    canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    shadow = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle([pad, pad + 12, pad + target_w, pad + target_h + 12], radius=radius, fill=(0, 0, 0, 150))
    shadow = shadow.filter(ImageFilter.GaussianBlur(24))
    canvas = Image.alpha_composite(canvas, shadow)
    canvas.alpha_composite(resized, (pad, pad))

    bd = ImageDraw.Draw(canvas)
    bd.rounded_rectangle([pad, pad, pad + target_w - 1, pad + target_h - 1], radius=radius, outline=border_color, width=border_w)
    return canvas


def draw_header(canvas: Image.Image, title: str, subtitle: str, is_zh: bool):
    d = ImageDraw.Draw(canvas)
    f_title = load_font(ZH_FONT_BOLD if is_zh else EN_FONT_BOLD, 74)
    f_sub = load_font(ZH_FONT_REG if is_zh else EN_FONT_REG, 36)

    tb = d.textbbox((0, 0), title, font=f_title)
    tw = tb[2] - tb[0]
    d.text(((W - tw) // 2, 72), title, font=f_title, fill=(246, 247, 250, 255))

    sb = d.textbbox((0, 0), subtitle, font=f_sub)
    sw = sb[2] - sb[0]
    d.text(((W - sw) // 2, 168), subtitle, font=f_sub, fill=(176, 182, 196, 255))


def render_single_desktop(mac_img: Image.Image, title: str, subtitle: str, is_zh: bool, out_path: str):
    canvas = make_background()
    draw_header(canvas, title, subtitle, is_zh)
    framed = add_rounded_frame(mac_img, target_w=1920, radius=24)
    x = (W - framed.width) // 2
    y = 262
    canvas.alpha_composite(framed, (x, y))
    canvas.convert("RGB").save(out_path, "JPEG", quality=94, optimize=True)


def render_duo_mac_phones(mac_img: Image.Image, phones: list, title: str, subtitle: str, is_zh: bool, out_path: str):
    canvas = make_background()
    draw_header(canvas, title, subtitle, is_zh)

    if len(phones) == 2:
        mac_framed = add_rounded_frame(mac_img, target_w=1480, radius=22)
        canvas.alpha_composite(mac_framed, (64, 340))

        p1 = add_rounded_frame(phones[0], target_w=430, radius=48, border_color=(229, 57, 53, 120), border_w=4)
        p2 = add_rounded_frame(phones[1], target_w=430, radius=48, border_color=(255, 255, 255, 65), border_w=3)
        canvas.alpha_composite(p1, (1560, 285))
        canvas.alpha_composite(p2, (2010, 405))
    else:
        mac_framed = add_rounded_frame(mac_img, target_w=1660, radius=22)
        canvas.alpha_composite(mac_framed, (88, 305))

        p1 = add_rounded_frame(phones[0], target_w=510, radius=56, border_color=(229, 57, 53, 130), border_w=4)
        canvas.alpha_composite(p1, (1865, 252))

    canvas.convert("RGB").save(out_path, "JPEG", quality=94, optimize=True)


def main():
    mac_img = Image.open(MAC_RAW)
    trackpad_img = Image.open(IOS_TRACKPAD)
    remote_img = Image.open(IOS_REMOTE)
    panel_img = Image.open(IOS_PANEL)
    monitor_img = Image.open(IOS_MONITOR)

    specs = {
        "zh-Hans": [
            (
                "01_desktop_host_center_2560x1600.jpg",
                "single",
                [],
                "跨端桌面控制中心 · 一扫即连",
                "自签 TLS 证书指纹核验 · 6 位动态配对码 · 一键隐私暂停",
            ),
            (
                "02_trackpad_and_remote_2560x1600.jpg",
                "duo",
                [trackpad_img, remote_img],
                "高精度无线触控板与电脑遥控器",
                "单指流畅指针 · 双指无级滚动 · 媒体播放与演示翻页直控",
            ),
            (
                "03_telemetry_and_security_2560x1600.jpg",
                "duo",
                [panel_img],
                "1Hz 实时硬件遥测与安全权限边界",
                "实时观测 CPU 内存网络状态 · 电源及系统权限桌面端显式可控",
            ),
            (
                "04_live_screen_monitor_2560x1600.jpg",
                "duo",
                [monitor_img],
                "按需实时桌面监控与防误触模式",
                "多显示器自由切换 · 省流高清画质自选 · 一键拍照保存快照",
            ),
        ],
        "en-US": [
            (
                "01_desktop_host_center_2560x1600.jpg",
                "single",
                [],
                "Secure Desktop Host · Instant Local Pairing",
                "TLS Fingerprint Pinning · 6-Digit Dynamic PIN · One-Tap Privacy Pause",
            ),
            (
                "02_trackpad_and_remote_2560x1600.jpg",
                "duo",
                [trackpad_img, remote_img],
                "Precision Wireless Trackpad & Computer Remote",
                "Smooth Cursor Gliding · Two-Finger Scroll · Media & Presentation Shortcuts",
            ),
            (
                "03_telemetry_and_security_2560x1600.jpg",
                "duo",
                [panel_img],
                "1Hz Live Hardware Telemetry & Safety Controls",
                "Real-Time CPU, Memory & Network · Desktop Toggles for Power & Touch",
            ),
            (
                "04_live_screen_monitor_2560x1600.jpg",
                "duo",
                [monitor_img],
                "On-Demand Live Screen Monitor & View Guard",
                "Multi-Display Switch · Adaptive Quality Presets · Instant Snapshots",
            ),
        ],
    }

    for locale, items in specs.items():
        loc_dir = os.path.join(OUT_ROOT, locale)
        os.makedirs(loc_dir, exist_ok=True)
        is_zh = (locale == "zh-Hans")
        for filename, mode, phones, title, subtitle in items:
            out_path = os.path.join(loc_dir, filename)
            if mode == "single":
                render_single_desktop(mac_img, title, subtitle, is_zh, out_path)
            else:
                render_duo_mac_phones(mac_img, phones, title, subtitle, is_zh, out_path)
            print(f"Generated [{locale}] -> {out_path}")


if __name__ == "__main__":
    main()
