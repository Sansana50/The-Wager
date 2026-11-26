# -*- coding: utf-8 -*-
# 生成 15 个敌人占位立绘（300x400 PNG，3:4 竖版）到 assets/enemies/。
# name/id/tier 直接从 game_data.gd 的 OPPONENTS 解析，保证不漂移。
# 以后有真美术：直接用同名文件覆盖 assets/enemies/<id>.png 即可。
import io, os, re

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, "scripts", "game_data.gd")
OUT = os.path.join(ROOT, "assets", "enemies")

W, H = 300, 400
BG_TOP = (0x12, 0x36, 0x2A)
BG_BOT = (0x06, 0x0E, 0x0B)
GOLD = (0xE0, 0xB4, 0x53)
DARK = (0x0E, 0x1A, 0x15)
TIER_COLORS = [(0x7F, 0xA0, 0x8C), (0x5B, 0x9B, 0xD5), (0xE0, 0x8A, 0x3C)]

with io.open(DATA, "r", encoding="utf-8", newline="\n") as f:
    text = f.read()

# 只取 OPPONENTS 数组体
body = text.split("const OPPONENTS :=", 1)[1].split("]\n", 1)[0]
pattern = re.compile(
    r'"name":\s*"([^"]+)"\s*,\s*"id":\s*"([^"]+)"\s*,\s*"tier":\s*(\d)'
)
roster = [(m.group(1), m.group(2), int(m.group(3))) for m in pattern.finditer(body)]
assert len(roster) == 15, "expect 15 enemies, got %d" % len(roster)

font_bold = os.path.join(os.environ.get("WINDIR", "C:/Windows"), "Fonts", "msyhbd.ttc")
font_reg = os.path.join(os.environ.get("WINDIR", "C:/Windows"), "Fonts", "msyh.ttc")

os.makedirs(OUT, exist_ok=True)


def make(name, eid, tier):
    img = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(img)
    # 垂直渐变背景
    for y in range(H):
        t = y / float(H - 1)
        row = tuple(int(BG_TOP[i] + (BG_BOT[i] - BG_TOP[i]) * t) for i in range(3))
        d.line([(0, y), (W, y)], fill=row)
    tcol = TIER_COLORS[tier - 1]
    # 圆角边框（档位色）
    d.rounded_rectangle([3, 3, W - 4, H - 5], radius=20, outline=tcol, width=3)
    # 居中大字：名字首字
    f_big = ImageFont.truetype(font_bold, 120)
    d.text((W / 2, 172), name[0], font=f_big, fill=GOLD, anchor="mm")
    # 底部档位色带 + 名字
    d.rounded_rectangle([6, H - 66, W - 6, H - 6], radius=18, fill=tcol)
    size = 30
    f_name = ImageFont.truetype(font_reg, size)
    while d.textlength(name, font=f_name) > (W - 12) - 20 and size > 18:
        size -= 2
        f_name = ImageFont.truetype(font_reg, size)
    d.text((W / 2, H - 36), name, font=f_name, fill=DARK, anchor="mm")
    img.save(os.path.join(OUT, "%s.png" % eid))
    return img


images = []
for name, eid, tier in roster:
    images.append((name, eid, tier, make(name, eid, tier)))
    print("  %-8s %-14s tier%d" % (eid, name, tier))

# 拼一张 5x3 总览图（给人看的）
COLS, GAP, PAD = 5, 16, 24
ROWS = (len(images) + COLS - 1) // COLS
sheet = Image.new("RGB", (
    COLS * W + (COLS - 1) * GAP + 2 * PAD,
    ROWS * H + (ROWS - 1) * GAP + 2 * PAD), (8, 12, 10))
for i, (name, eid, tier, im) in enumerate(images):
    x = PAD + (i % COLS) * (W + GAP)
    y = PAD + (i // COLS) * (H + GAP)
    sheet.paste(im, (x, y))
sheet.save(os.path.join(ROOT, "_enemies_placeholders.png"))
print("OK: 15 png + _enemies_placeholders.png")
