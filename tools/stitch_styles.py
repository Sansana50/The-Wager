# -*- coding: utf-8 -*-
"""Crop the 8 foil studio shots to the big card, print stats, stitch a 4x2 grid."""
import os
from PIL import Image, ImageDraw, ImageFont

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BOX = (390, 80, 630, 420)  # 1.15x card region in the studio shot
LABELS = [
    "0 smooth foil",
    "1 prism bands",
    "2 spectrum sweep",
    "3 rain",
    "4 glitter",
    "5 nebula",
    "6 droplet ripple",
    "7 cat-eye",
]

def stats(img, name):
    px = img.convert("RGB")
    small = px.resize((60, 80))
    data = list(small.getdata())
    n = len(data)
    r = sum(p[0] for p in data) / n
    g = sum(p[1] for p in data) / n
    b = sum(p[2] for p in data) / n
    # per-pixel saturation as a crude "is there color" measure
    sat = sum(max(p) - min(p) for p in data) / n
    # spread of pixels: how many distinct colors roughly
    uniq = len(set(data))
    print("%-16s mean RGB (%5.1f, %5.1f, %5.1f)  meanSat %4.1f  uniq %4d" % (
        name, r, g, b, sat, uniq))

tiles = []
for i in range(14):
    path = os.path.join(REPO, "_style%d.png" % i)
    img = Image.open(path).convert("RGB").crop(BOX)
    stats(img, "style %d" % i)
    tiles.append(img)

w, h = tiles[0].size
pad, top = 12, 26
grid_w, grid_h = 4 * w + 5 * pad, 2 * h + 3 * pad + top
canvas = Image.new("RGB", (grid_w, grid_h), (16, 18, 22))
draw = ImageDraw.Draw(canvas)
font = ImageFont.load_default()
for i, t in enumerate(tiles):
    x = pad + (i % 4) * (w + pad)
    y = top + (i // 4) * (h + pad)
    canvas.paste(t, (x, y))
    draw.text((x, y - 18), LABELS[i], fill=(220, 220, 200), font=font)
out = os.path.join(REPO, "_styles8.png")
canvas.save(out)
print("saved", out, canvas.size)
