extends Control

# ============================================================
#  牌桌（纯装饰）
#
#  手牌原来是浮在空里的。这一层给「牌摆在一张桌上」补三样东西：
#    1) 台面柔光：卡背后一团很淡的绿，像有灯打在桌布上
#    2) 左边一摞筹码（三片椭圆）
#    3) 右边一副牌（三张错开的牌背）
#
#  摆件只放在左右下角 —— 手牌永远在中间，不会挡；而且静态道具
#  比「画一条桌沿线」更容易看出来这是一张桌子。
#  全部 draw_ 现画，零图片资源。
# ============================================================

const C_FELT := Color(0.20, 0.42, 0.32)
const C_CHIP_A := Color(0.62, 0.50, 0.30)
const C_CHIP_B := Color(0.34, 0.44, 0.40)
const C_BACK := Color(0.16, 0.22, 0.30)
const C_BACK_EDGE := Color(0.42, 0.55, 0.45)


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

	var base_y := h - 26.0

	# ---- 2) 筹码：三片椭圆叠起来 ----
	var cx := 96.0
	for i in 3:
		var y := base_y - i * 7.0
		var col := C_CHIP_A if i % 2 == 0 else C_CHIP_B
		draw_set_transform(Vector2(cx, y), 0.0, Vector2(1.0, 0.34))
		draw_circle(Vector2.ZERO, 27.0, Color(0.05, 0.08, 0.06, 0.50))
		draw_circle(Vector2.ZERO, 25.0, Color(col.r, col.g, col.b, 0.60))
		draw_circle(Vector2.ZERO, 15.0, Color(0.10, 0.14, 0.11, 0.45))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# ---- 3) 牌背：三张错开的圆角牌 ----
	var dx := w - 96.0
	for i in 3:
		var off := Vector2(i * 6.0, -i * 5.0)
		var rect := Rect2(Vector2(dx, base_y - 34.0) + off, Vector2(42, 58))
		var box := StyleBoxFlat.new()
		box.bg_color = Color(C_BACK.r, C_BACK.g, C_BACK.b, 0.75)
		box.border_color = Color(C_BACK_EDGE.r, C_BACK_EDGE.g, C_BACK_EDGE.b, 0.35)
		box.set_border_width_all(1)
		box.set_corner_radius_all(5)
		draw_style_box(box, rect)
