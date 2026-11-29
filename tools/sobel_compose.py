# -*- coding: utf-8 -*-
# Sobel 描边合成：读 _pass_<tag>_color.png + _pass_<tag>_outline.png → 合成描边图
# 用法: python sobel_compose.py [tag] [threshold] [darken]
import sys, os
from PIL import Image, ImageFilter

TAG = sys.argv[1] if len(sys.argv) > 1 else "v"
THRESH = int(sys.argv[2]) if len(sys.argv) > 2 else 40
DARKEN = float(sys.argv[3]) if len(sys.argv) > 3 else 0.92
BASE = r"C:\Users\Administrator\Documents\deepseek-harness\default-workspace\godot-m0\assets\models"

color = Image.open(os.path.join(BASE, f"_pass_{TAG}_color.png")).convert("RGB")
outline = Image.open(os.path.join(BASE, f"_pass_{TAG}_outline.png")).convert("L")
W, H = color.size
outline = outline.resize((W, H))
px = outline.load()
cw, ch = W, H

# Sobel on grayscale outline (black silhouettes on white)
mag = [[0.0] * W for _ in range(H)]
gx = [[-1, 0, 1], [-2, 0, 2], [-1, 0, 1]]
gy = [[-1, -2, -1], [0, 0, 0], [1, 2, 1]]
for y in range(1, H - 1):
    for x in range(1, W - 1):
        sx = sy = 0.0
        for dy in range(3):
            for dx in range(3):
                v = px[x + dx - 1, y + dy - 1]
                sx += gx[dy][dx] * v
                sy += gy[dy][dx] * v
        mag[y][x] = (sx * sx + sy * sy) ** 0.5

mask = Image.new("L", (W, H))
mp = mask.load()
for y in range(H):
    for x in range(W):
        mp[x, y] = 255 if mag[y][x] > THRESH else 0
mask = mask.filter(ImageFilter.MaxFilter(3))  # 膨胀 1px

cp = color.load()
for y in range(H):
    for x in range(W):
        if mp[x, y]:
            r, g, b = cp[x, y]
            cp[x, y] = (int(r * (1 - DARKEN)), int(g * (1 - DARKEN)), int(b * (1 - DARKEN)))

out = os.path.join(BASE, f"_compose_{TAG}.png")
color.save(out)
edge_ratio = sum(1 for y in range(0, H, 2) for x in range(0, W, 2) if mp[x, y]) / ((H // 2) * (W // 2))
print("COMPOSE_DONE", out, "edge_ratio=%.4f" % edge_ratio)
