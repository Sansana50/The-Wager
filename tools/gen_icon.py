# -*- coding: utf-8 -*-
"""生成游戏图标 icon.png（512×512）。

    python tools/gen_icon.py

一张牌桌绿 + 金边 + 「注」字，和游戏里的配色（#12362A / #E0B453）一致。
以后想换图标，直接重跑这个脚本，别手 P。
"""
import math
import os

from PIL import Image, ImageDraw, ImageFont

SIZE = 512
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "icon.png")

FONT_CANDIDATES = [
    r"C:\Windows\Fonts\msyhbd.ttc",
    r"C:\Windows\Fonts\msyh.ttc",
    "/System/Library/Fonts/PingFang.ttc",
]


def load_font(size: int) -> ImageFont.FreeTypeFont:
    for path in FONT_CANDIDATES:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except OSError:
                continue
    raise SystemExit("找不到中文字体，请在 FONT_CANDIDATES 里加一个路径")


def radial(w: int, h: int, inner=(26, 74, 56), outer=(6, 14, 11)) -> Image.Image:
    """中心亮、四周暗的径向渐变 —— 和游戏背景一个味道。"""
    img = Image.new("RGB", (w, h), outer)
    px = img.load()
    cx, cy = w / 2.0, h * 0.42
    maxd = math.hypot(w / 2.0, h / 2.0)
    for y in range(h):
        for x in range(w):
            d = math.hypot(x - cx, y - cy) / maxd
            t = min(1.0, d ** 1.15)
            px[x, y] = (
                int(inner[0] + (outer[0] - inner[0]) * t),
                int(inner[1] + (outer[1] - inner[1]) * t),
                int(inner[2] + (outer[2] - inner[2]) * t),
            )
    return img


def main() -> None:
    img = radial(SIZE, SIZE).convert("RGBA")
    mask = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, SIZE - 1, SIZE - 1], radius=int(SIZE * 0.22), fill=255)
    base = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    base.paste(img, (0, 0), mask)

    draw = ImageDraw.Draw(base)
    # 金色外框（内缩 14px，两圈：外粗内细）
    inset = 14
    draw.rounded_rectangle(
        [inset, inset, SIZE - 1 - inset, SIZE - 1 - inset],
        radius=int(SIZE * 0.19),
        outline=(224, 180, 83, 255),
        width=7,
    )
    draw.rounded_rectangle(
        [inset + 11, inset + 11, SIZE - 1 - inset - 11, SIZE - 1 - inset - 11],
        radius=int(SIZE * 0.16),
        outline=(224, 180, 83, 90),
        width=2,
    )

    # 「注」字：金色，带一点暗投影，位置略偏上（视觉重心）
    font = load_font(int(SIZE * 0.56))
    glyph = "注"
    bbox = draw.textbbox((0, 0), glyph, font=font)
    gw, gh = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = (SIZE - gw) / 2 - bbox[0]
    ty = (SIZE - gh) / 2 - bbox[1] - SIZE * 0.02
    draw.text((tx + 4, ty + 5), glyph, font=font, fill=(0, 0, 0, 120))
    draw.text((tx, ty), glyph, font=font, fill=(224, 180, 83, 255))

    base.save(OUT)
    print("WROTE", OUT, base.size)


if __name__ == "__main__":
    main()
