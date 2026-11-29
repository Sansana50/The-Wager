# -*- coding: utf-8 -*-
# 夜景后期：bloom（亮部光晕）+ 暗角 + 微提饱和
# 用法: python night_post.py [tag] [bloom_thresh] [bloom_strength]
import sys, os
from PIL import Image, ImageFilter, ImageEnhance, ImageChops

TAG = sys.argv[1] if len(sys.argv) > 1 else "n1"
THRESH = int(sys.argv[2]) if len(sys.argv) > 2 else 190
BLOOM = float(sys.argv[3]) if len(sys.argv) > 3 else 0.85
BASE = r"C:\Users\Administrator\Documents\deepseek-harness\default-workspace\godot-m0\assets\models"
src = os.path.join(BASE, f"_compose_{TAG}.png")
im = Image.open(src).convert("RGB")
W, H = im.size

# 1. bloom: 亮部提取 -> 高斯模糊(半径按图宽 2.5%) -> screen 叠加
lum = im.convert("L")
bright_mask = lum.point(lambda v: 255 if v > THRESH else 0)
blur_r = max(2, int(W * 0.02))
glow = im.filter(ImageFilter.GaussianBlur(blur_r))
glow = Image.composite(Image.new("RGB", im.size, (0, 0, 0)), glow, bright_mask)
glow = glow.filter(ImageFilter.GaussianBlur(blur_r))
im = ImageChops.screen(im, ImageEnhance.Brightness(glow).enhance(BLOOM))

# 2. 暗角：四角压暗（中心 100% -> 角 78%）
vig = Image.new("L", (W, H), 0)
vp = vig.load()
for y in range(H):
    for x in range(W):
        nx = abs(x / (W / 2) - 1.0)
        ny = abs(y / (H / 2) - 1.0)
        d = (nx * nx + ny * ny) ** 0.5
        vp[x, y] = int(max(0.0, min(1.0, d)) * 56)
ip = im.load()
for y in range(H):
    for x in range(W):
        f = 1.0 - vp[x, y] / 255.0
        r, g, b = ip[x, y]
        ip[x, y] = (int(r * f), int(g * f), int(b * f))

# 3. 微提饱和（1.15x）
im = ImageEnhance.Color(im).enhance(1.15)

# 4. 天空渐变：顶部深蓝 -> 橙色带 -> 蓝（只叠暗区，保护建筑亮部）
def lerp3(c1, c2, t):
    return tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3))

DEEP = (16, 24, 55)
ORANGE = (215, 105, 45)
BLUE = (30, 38, 72)
sky_h = int(H * 0.16)
grad = Image.new("RGB", (W, H), (0, 0, 0))
mask = Image.new("L", (W, H), 0)
gp, mp = grad.load(), mask.load()
ip = im.load()
for y in range(sky_h):
    t = y / max(1, sky_h)
    if t < 0.55:
        c = lerp3(DEEP, DEEP, t)
        a = 0.95
    elif t < 0.82:
        c = lerp3(DEEP, ORANGE, (t - 0.55) / 0.27)
        a = 0.85
    else:
        c = lerp3(ORANGE, BLUE, (t - 0.82) / 0.18)
        a = 0.55
    for x in range(W):
        r, g, b = ip[x, y]
        if max(r, g, b) < 120:
            gp[x, y] = c
            mp[x, y] = int(a * 255)
im = Image.composite(grad, im, mask)

out = os.path.join(BASE, f"_final_{TAG}.png")
im.save(out)
print("NIGHT_POST_DONE", out, im.size)
