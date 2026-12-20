#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
将宣传图原始截图中所有出现的真实设备名称与内网 IP 精确替换为不可逆像素格马赛克，保护用户设备隐私。
"""

import os
import random
from PIL import Image, ImageDraw

SCRATCH = "/Users/never88gone/.gemini/antigravity/brain/d0037077-1c78-4260-bb96-f65ef8e7ffd3/scratch"
E2E_DIR = "/Users/never88gone/.gemini/antigravity/brain/d0037077-1c78-4260-bb96-f65ef8e7ffd3/macos_ios_linkage_e2e"
REDACTED_DIR = os.path.join(SCRATCH, "redacted")
os.makedirs(REDACTED_DIR, exist_ok=True)


def apply_pixel_mosaic(img: Image.Image, box: tuple, block: int = 10, radius: int = 6):
    """在指定矩形盒内生成清晰美观的灰阶像素方格马赛克，确保原文字完全不可辨认且融于深色界面。"""
    x1, y1, x2, y2 = box
    x1, y1 = max(0, x1), max(0, y1)
    x2, y2 = min(img.width, x2), min(img.height, y2)
    bw, bh = x2 - x1, y2 - y1
    if bw <= 0 or bh <= 0:
        return

    rng = random.Random(f"{x1}-{y1}-{x2}-{y2}")
    crop = img.crop((x1, y1, x2, y2)).convert("RGBA")
    px = crop.load()

    mosaic = Image.new("RGBA", (bw, bh), (0, 0, 0, 0))
    md = ImageDraw.Draw(mosaic)

    # 先采样边缘平均底色作为基色
    edge_samples = [px[0, 0], px[bw - 1, 0], px[0, bh - 1], px[bw - 1, bh - 1]]
    bg_r = sum(c[0] for c in edge_samples) // 4
    bg_g = sum(c[1] for c in edge_samples) // 4
    bg_b = sum(c[2] for c in edge_samples) // 4

    for gy in range(0, bh, block):
        for gx in range(0, bw, block):
            ex = min(bw, gx + block)
            ey = min(bh, gy + block)
            # 计算块内最大亮度（检测该格附近是否有字体笔画，仅提取大粒度位置信息后再做强随机混淆）
            max_luma = 0
            sum_luma = 0
            cnt = 0
            for yy in range(gy, ey):
                for xx in range(gx, ex):
                    r, g, b, _ = px[xx, yy]
                    luma = int(0.299 * r + 0.587 * g + 0.114 * b)
                    if luma > max_luma:
                        max_luma = luma
                    sum_luma += luma
                    cnt += 1
            avg_luma = sum_luma // max(1, cnt)
            has_glyph = (max_luma - avg_luma) > 25

            # 在标准马赛克区块生成错落的灰白方块，既看得出有文字被规范打码，又完全抹去字形特征
            if has_glyph:
                tone = rng.randint(58, 128)
            else:
                tone = rng.randint(36, 76)
            cr = min(255, int(bg_r * 0.45 + tone * 0.55 + rng.randint(-6, 6)))
            cg = min(255, int(bg_g * 0.45 + tone * 0.55 + rng.randint(-6, 6)))
            cb = min(255, int(bg_b * 0.45 + tone * 0.55 + rng.randint(-4, 8)))
            md.rectangle([gx, gy, ex - 1, ey - 1], fill=(cr, cg, cb, 255))

    mask = Image.new("L", (bw, bh), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, bw - 1, bh - 1], radius=radius, fill=255)
    img.paste(mosaic, (x1, y1), mask)


MAC_BOXES = {
    "macos_page_01_overview.png": [
        ((136, 145, 468, 182), 9, 6),    # 顶部设备名 never88gone的Mac Studio
        ((482, 149, 666, 178), 8, 5),    # 顶部内网 IP 192.168.1.108
        ((928, 588, 1158, 626), 9, 5),   # 配对提示中的 never88gone的Mac
        ((756, 624, 846, 660), 9, 5),    # 第二行 Studio
    ],
    "macos_page_02_ai_llm.png": [
        ((136, 145, 468, 182), 9, 6),
        ((482, 149, 666, 178), 8, 5),
    ],
    "macos_page_03_security.png": [
        ((136, 145, 468, 182), 9, 6),
        ((482, 149, 666, 178), 8, 5),
    ],
    "macos_page_04_logs.png": [
        ((136, 145, 468, 182), 9, 6),
        ((482, 149, 666, 178), 8, 5),
        ((502, 374, 712, 408), 8, 5),    # 已授权设备名称 iPhone 18 Pro
    ],
}

IOS_BOXES = {
    "desktop_e2e_01_home.png": [
        ((282, 1445, 488, 1496), 12, 8), # 真实 Apple TV 名称 HSBTV7
        ((276, 1644, 912, 1712), 12, 8), # 真实 Mac 名称 never88gone 的 Mac Studio
    ],
    "desktop_e2e_02_trackpad.png": [
        ((304, 244, 862, 304), 12, 8),   # 顶部胶囊设备名称
    ],
    "desktop_e2e_03_remote.png": [
        ((304, 244, 862, 304), 12, 8),
    ],
    "desktop_e2e_04_control_center.png": [
        ((304, 244, 862, 304), 12, 8),
    ],
    "desktop_e2e_05_monitor.png": [
        ((304, 244, 862, 304), 12, 8),
        ((348, 1260, 532, 1276), 5, 3),  # 监控缩略图顶栏中的设备名与 IP
        ((528, 1388, 656, 1412), 5, 3),  # 监控缩略图配对文案里的设备名
    ],
    "desktop_e2e_06_ai_control.png": [
        ((304, 244, 862, 304), 12, 8),
        ((180, 1356, 594, 1400), 10, 6), # 动作回执副标题设备名
        ((460, 1908, 854, 1968), 11, 6), # 对话气泡中的 never88gone 的 Mac
        ((100, 1966, 238, 2028), 11, 6), # 第二行 Studio
    ],
    "desktop_e2e_07_watch_subpage.png": [
        ((420, 798, 862, 858), 12, 8),   # 已连接桌面端后的设备名
        ((80, 848, 242, 906), 12, 8),    # 第二行 Studio
    ],
}


def process_group(src_dir: str, mapping: dict):
    for fname, rects in mapping.items():
        src = os.path.join(src_dir, fname)
        dst = os.path.join(REDACTED_DIR, fname)
        im = Image.open(src).convert("RGBA")
        for box, block, radius in rects:
            apply_pixel_mosaic(im, box, block=block, radius=radius)
        im.save(dst, "PNG")
        print(f"Redacted -> {dst} ({len(rects)} boxes)")


def main():
    process_group(SCRATCH, MAC_BOXES)
    process_group(E2E_DIR, IOS_BOXES)
    print("✅ All raw screenshots redacted with pixel mosaic!")


if __name__ == "__main__":
    main()
