"""给截图拼对比图用的中文标注字体。

PIL 的 ImageDraw.text() 在不传 font 时用 load_default()——那是一套只有
ASCII 的位图字体，中文一律渲染成方块（□）。所有带中文的标注图都必须
显式指定一个含中文字形的 TrueType 字体，本文件负责挑一个能用的。

用法：
    from label_img import font
    d.text((x, y), "镭射 开 · 缩放 0.85", font=font(22), fill=(235, 205, 145))
"""

import os

from PIL import ImageFont

# 按优先级排：微软雅黑和游戏内 UiTheme.make_font() 用的是同一族，做对比图
# 时字号观感和游戏一致；SimHei 只在雅黑缺失时兜底。
CANDIDATES = (
    "C:/Windows/Fonts/msyh.ttc",
    "C:/Windows/Fonts/msyhbd.ttc",
    "C:/Windows/Fonts/simhei.ttf",
    "C:/Windows/Fonts/Deng.ttf",
)


def font_path() -> str:
    for p in CANDIDATES:
        if os.path.exists(p):
            return p
    raise RuntimeError("找不到任何带中文字形的系统字体，检查 C:/Windows/Fonts")


def font(size: int) -> "ImageFont.FreeTypeFont":
    return ImageFont.truetype(font_path(), size)
