extends Control

# ============================================================
#  牌桌（纯装饰）
#
#  手牌原来是浮在空里的。这一层只做一件事：卡背后一团很淡的绿，
#  像有灯打在桌布上 —— 卡片因此不再像贴在纯黑背景上。
#
#  试过再删掉的做法（别再折腾）：
#   · 桌沿弧线：alpha 压到 0.3 还是看不见，等于白做
#   · 左下角筹码 / 右下角牌背：能看出是桌子，但太抢，用户要求删
#
#  全部 draw_ 现画，零图片资源。
# ============================================================

const C_FELT := Color(0.20, 0.42, 0.32)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 200.0 or h < 120.0:
		return

	# ---- 1) 台面柔光 ----
	# 用 12 圈很淡的同心圆叠出渐变：圈数少了会看到一圈圈硬边
	draw_set_transform(Vector2(w * 0.5, h * 0.64), 0.0, Vector2(1.0, 0.38))
	var rr := w * 0.54
	for i in 12:
		var t := float(i) / 11.0
		draw_circle(Vector2.ZERO, rr * lerpf(1.0, 0.22, t), Color(C_FELT.r, C_FELT.g, C_FELT.b, 0.016))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
