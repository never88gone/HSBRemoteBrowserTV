#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
生成符合 Mac App Store (APP_DESKTOP) 标准的 2560x1600 (16:10, RGB, 无 Alpha 通道) 中英文官方展示截图。
覆盖 1.0.5 最新四子页面桌面宿主、无线触控/遥控、桌面大模型同步、语音控电脑、硬件遥测与安全审计日志。
"""

import os
from PIL import Image, ImageDraw, ImageFont, ImageFilter

W, H = 2560, 1600
SCRATCH = "/Users/never88gone/.gemini/antigravity/brain/d0037077-1c78-4260-bb96-f65ef8e7ffd3/scratch/redacted"
E2E_DIR = "/Users/never88gone/.gemini/antigravity/brain/d0037077-1c78-4260-bb96-f65ef8e7ffd3/scratch/redacted"
OUT_ROOT = "/Volumes/MacintoshData/Work/MY/Project/Product/HSBRemoteBrowserTV/HSBWatchApp/fastlane/screenshots_mac"

MAC_OVERVIEW = os.path.join(SCRATCH, "macos_page_01_overview.png")
MAC_AI_LLM = os.path.join(SCRATCH, "macos_page_02_ai_llm.png")
MAC_SECURITY = os.path.join(SCRATCH, "macos_page_03_security.png")
MAC_LOGS = os.path.join(SCRATCH, "macos_page_04_logs.png")

IOS_TRACKPAD = os.path.join(E2E_DIR, "desktop_e2e_02_trackpad.png")
IOS_REMOTE = os.path.join(E2E_DIR, "desktop_e2e_03_remote.png")
IOS_PANEL = os.path.join(E2E_DIR, "desktop_e2e_04_control_center.png")
IOS_MONITOR = os.path.join(E2E_DIR, "desktop_e2e_05_monitor.png")
IOS_AI_VOICE = os.path.join(E2E_DIR, "desktop_e2e_06_ai_control.png")

ZH_FONT_BOLD = "/System/Library/Fonts/Hiragino Sans GB.ttc"
ZH_FONT_REG = "/System/Library/Fonts/Hiragino Sans GB.ttc"
EN_FONT_BOLD = "/System/Library/Fonts/SFNS.ttf"
EN_FONT_REG = "/System/Library/Fonts/SFNS.ttf"


def load_fit_font(path: str, text: str, max_w: int, start_size: int, min_size: int = 26) -> ImageFont.FreeTypeFont:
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


def make_background() -> Image.Image:
    # 深炭黑背景搭配柔和朱砂红与静谧蓝光晕，对齐 DuoDesignSystem
    bg = Image.new("RGBA", (W, H), (14, 15, 19, 255))
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(glow)
    d.ellipse([540, -340, 2020, 560], fill=(229, 57, 53, 44))
    d.ellipse([-260, 920, 1020, 1880], fill=(42, 125, 255, 28))
    d.ellipse([1700, 860, 2800, 1840], fill=(138, 79, 255, 22))
    glow = glow.filter(ImageFilter.GaussianBlur(140))
    return Image.alpha_composite(bg, glow)


def add_rounded_frame(img: Image.Image, target_w: int, radius: int, border_color=(255, 255, 255, 36), border_w: int = 3) -> Image.Image:
    ratio = target_w / img.width
    target_h = int(round(img.height * ratio))
    resized = img.convert("RGBA").resize((target_w, target_h), Image.Resampling.LANCZOS)

    mask = Image.new("L", (target_w, target_h), 0)
    md = ImageDraw.Draw(mask)
    md.rounded_rectangle([0, 0, target_w - 1, target_h - 1], radius=radius, fill=255)
    resized.putalpha(mask)

    pad = 48
    cw, ch = target_w + pad * 2, target_h + pad * 2
    canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    shadow = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle([pad, pad + 14, pad + target_w, pad + target_h + 14], radius=radius, fill=(0, 0, 0, 165))
    shadow = shadow.filter(ImageFilter.GaussianBlur(26))
    canvas = Image.alpha_composite(canvas, shadow)
    canvas.alpha_composite(resized, (pad, pad))

    bd = ImageDraw.Draw(canvas)
    bd.rounded_rectangle([pad, pad, pad + target_w - 1, pad + target_h - 1], radius=radius, outline=border_color, width=border_w)
    return canvas


def draw_header(canvas: Image.Image, title: str, subtitle: str, is_zh: bool):
    d = ImageDraw.Draw(canvas)
    max_w = W - 220
    f_title = load_fit_font(ZH_FONT_BOLD if is_zh else EN_FONT_BOLD, title, max_w, 72, 46)
    f_sub = load_fit_font(ZH_FONT_REG if is_zh else EN_FONT_REG, subtitle, max_w, 34, 24)

    tb = d.textbbox((0, 0), title, font=f_title)
    tw = tb[2] - tb[0]
    d.text(((W - tw) // 2, 72), title, font=f_title, fill=(246, 247, 250, 255))

    sb = d.textbbox((0, 0), subtitle, font=f_sub)
    sw = sb[2] - sb[0]
    d.text(((W - sw) // 2, 168), subtitle, font=f_sub, fill=(176, 182, 196, 255))


def render_single_desktop(mac_img: Image.Image, title: str, subtitle: str, is_zh: bool, out_path: str):
    canvas = make_background()
    draw_header(canvas, title, subtitle, is_zh)
    framed = add_rounded_frame(mac_img, target_w=1720, radius=24)
    x = (W - framed.width) // 2
    y = 250
    canvas.alpha_composite(framed, (x, y))
    canvas.convert("RGB").save(out_path, "JPEG", quality=94, optimize=True)


def render_dual_desktop(left_img: Image.Image, right_img: Image.Image, title: str, subtitle: str, is_zh: bool, out_path: str):
    canvas = make_background()
    draw_header(canvas, title, subtitle, is_zh)
    left_framed = add_rounded_frame(left_img, target_w=1340, radius=22, border_color=(255, 255, 255, 42), border_w=3)
    right_framed = add_rounded_frame(right_img, target_w=1340, radius=22, border_color=(229, 57, 53, 120), border_w=4)
    canvas.alpha_composite(left_framed, (52, 260))
    canvas.alpha_composite(right_framed, (1120, 440))
    canvas.convert("RGB").save(out_path, "JPEG", quality=94, optimize=True)


def render_duo_mac_phones(mac_img: Image.Image, phones: list, title: str, subtitle: str, is_zh: bool, out_path: str, accent=(229, 57, 53, 130)):
    canvas = make_background()
    draw_header(canvas, title, subtitle, is_zh)

    if len(phones) == 2:
        mac_framed = add_rounded_frame(mac_img, target_w=1440, radius=22)
        canvas.alpha_composite(mac_framed, (60, 320))

        p1 = add_rounded_frame(phones[0], target_w=440, radius=48, border_color=accent, border_w=4)
        p2 = add_rounded_frame(phones[1], target_w=440, radius=48, border_color=(255, 255, 255, 70), border_w=3)
        canvas.alpha_composite(p1, (1535, 275))
        canvas.alpha_composite(p2, (2015, 395))
    else:
        mac_framed = add_rounded_frame(mac_img, target_w=1600, radius=22)
        canvas.alpha_composite(mac_framed, (90, 295))

        p1 = add_rounded_frame(phones[0], target_w=520, radius=56, border_color=accent, border_w=4)
        canvas.alpha_composite(p1, (1860, 240))

    canvas.convert("RGB").save(out_path, "JPEG", quality=94, optimize=True)


def main():
    mac_overview = Image.open(MAC_OVERVIEW)
    mac_ai = Image.open(MAC_AI_LLM)
    mac_security = Image.open(MAC_SECURITY)
    mac_logs = Image.open(MAC_LOGS)

    trackpad_img = Image.open(IOS_TRACKPAD)
    remote_img = Image.open(IOS_REMOTE)
    panel_img = Image.open(IOS_PANEL)
    monitor_img = Image.open(IOS_MONITOR)
    ai_voice_img = Image.open(IOS_AI_VOICE)

    specs = {
        "zh-Hans": [
            (
                "01_desktop_host_center_2560x1600.jpg",
                "single",
                mac_overview,
                [],
                "跨端桌面控制中心 · 四页精简直达",
                "自签 TLS 证书指纹核验 · 一扫即连 · 完整硬件遥测与状态捷径",
                (229, 57, 53, 130),
            ),
            (
                "02_trackpad_and_remote_2560x1600.jpg",
                "mac_phones",
                mac_overview,
                [trackpad_img, remote_img],
                "高精度无线触控板与电脑遥控器",
                "单指流畅指针 · 双指无级滚动 · 媒体播放与演示翻页直控",
                (229, 57, 53, 130),
            ),
            (
                "03_ai_llm_sync_voice_2560x1600.jpg",
                "mac_phones",
                mac_ai,
                [ai_voice_img],
                "桌面大模型自动同步 · 手机数字人语音控电脑",
                "配置 OpenAI / DeepSeek / Ollama 密钥同步手机 · 语音查询硬件遥测与调音量",
                (148, 86, 255, 160),
            ),
            (
                "04_live_screen_monitor_2560x1600.jpg",
                "mac_phones",
                mac_overview,
                [panel_img, monitor_img],
                "1Hz 实时硬件遥测与 15FPS 按需屏幕监控",
                "双向剪贴板传输 · 720p/15fps 流畅看屏 · 防误触护盾与即时快照",
                (52, 168, 83, 150),
            ),
            (
                "05_security_and_audit_2560x1600.jpg",
                "dual_mac",
                mac_security,
                [mac_logs],
                "零信任安全边界 · 权限体检与连接审计日志",
                "辅助与录屏权限一站式指引 · 电源与监控点击独立开关 · 一键隐私暂停",
                (255, 160, 0, 150),
            ),
        ],
        "en-US": [
            (
                "01_desktop_host_center_2560x1600.jpg",
                "single",
                mac_overview,
                [],
                "Cross-Device Desktop Host · Instant Local Pairing",
                "TLS Fingerprint Pinning · 6-Digit Dynamic PIN & QR · Clear Hardware Telemetry",
                (229, 57, 53, 130),
            ),
            (
                "02_trackpad_and_remote_2560x1600.jpg",
                "mac_phones",
                mac_overview,
                [trackpad_img, remote_img],
                "Precision Wireless Trackpad & Computer Remote",
                "Smooth Cursor Gliding · Two-Finger Scroll · Media & Presentation Shortcuts",
                (229, 57, 53, 130),
            ),
            (
                "03_ai_llm_sync_voice_2560x1600.jpg",
                "mac_phones",
                mac_ai,
                [ai_voice_img],
                "Desktop LLM Sync & Mobile Avatar Voice Control",
                "Sync OpenAI / DeepSeek / Ollama Models · Speak to Check Telemetry & Adjust Volume",
                (148, 86, 255, 160),
            ),
            (
                "04_live_screen_monitor_2560x1600.jpg",
                "mac_phones",
                mac_overview,
                [panel_img, monitor_img],
                "1Hz Live Hardware Telemetry & 15FPS Screen Monitor",
                "Two-Way Clipboard Sync · On-Demand Streaming · View Guard & Snapshots",
                (52, 168, 83, 150),
            ),
            (
                "05_security_and_audit_2560x1600.jpg",
                "dual_mac",
                mac_security,
                [mac_logs],
                "Zero-Trust Safety Boundaries & Audit Logs",
                "Permission Health Check · Explicit Power & Touch Toggles · One-Tap Privacy Pause",
                (255, 160, 0, 150),
            ),
        ],
    }

    for locale, items in specs.items():
        loc_dir = os.path.join(OUT_ROOT, locale)
        os.makedirs(loc_dir, exist_ok=True)
        for old_f in os.listdir(loc_dir):
            if old_f.endswith((".jpg", ".jpeg", ".png")):
                os.remove(os.path.join(loc_dir, old_f))
        is_zh = (locale == "zh-Hans")
        for filename, mode, main_mac, extra, title, subtitle, accent in items:
            out_path = os.path.join(loc_dir, filename)
            if mode == "single":
                render_single_desktop(main_mac, title, subtitle, is_zh, out_path)
            elif mode == "dual_mac":
                render_dual_desktop(main_mac, extra[0], title, subtitle, is_zh, out_path)
            else:
                render_duo_mac_phones(main_mac, extra, title, subtitle, is_zh, out_path, accent=accent)
            print(f"Generated [{locale}] -> {out_path}")


if __name__ == "__main__":
    main()
