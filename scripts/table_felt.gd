extends Control

# ============================================================
#  黑金沙龙 · 绿绒赌桌（红木桌沿 + 双层鎏金椭圆标线 + 中心丝绒聚光）
#  全部 draw_ 现画，零图片资源，随窗口尺寸矢量自适应。
# ============================================================

const UiTheme = preload("res://scripts/ui_theme.gd")
const SwitchCompat = preload("res://scripts/switch_compat.gd")


var _astrolabe_angle := 0.0
var _ukiyo_time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if SwitchCompat.is_low_gpu():
		set_process(false)


func _process(delta: float) -> void:
	var ts := str(UiTheme.v("table_style", "salon"))
	if (ts == "astrolabe" or ts == "genshin") and DisplayServer.get_name() != "headless":
		_astrolabe_angle = fmod(_astrolabe_angle + delta * (TAU / 45.0), TAU)
		queue_redraw()
	elif ts == "ukiyo" and DisplayServer.get_name() != "headless":
		_ukiyo_time += delta
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 180.0 or h < 140.0:
		return
	var c_felt: Color = UiTheme.c("table_felt", Color(0.14, 0.46, 0.34))
	var c_mahogany: Color = UiTheme.c("table_mahogany_battle", Color(0.24, 0.13, 0.08))
	var c_gold: Color = UiTheme.c("accent", Color(0.90, 0.76, 0.46))

	# ---- 1) 牌桌中心祖母绿柔光 ----
	draw_set_transform(Vector2(w * 0.5, h * 0.54), 0.0, Vector2(1.0, 0.62))
	var rr := w * 0.54
	for i in 22:
		var t := float(i) / 21.0
		draw_circle(Vector2.ZERO, rr * lerpf(1.0, 0.14, t), Color(c_felt.r, c_felt.g, c_felt.b, 0.022), true, -1.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# ---- 2) 根据主题桌面结构绘制：无框星盘 vs 红木镶金边 ----
	if str(UiTheme.v("table_style", "salon")) == "genshin":
		var cx := Vector2(w * 0.5, h * 0.52)
		var ring_r := minf(w, h) * 0.39
		draw_circle(cx, ring_r * 0.96, Color(0.20, 0.45, 0.85, 0.08), true, -1.0, true)
		draw_arc(cx, ring_r, 0.0, TAU, 96, Color(c_gold.r, c_gold.g, c_gold.b, 0.30), 1.6, true)
		draw_arc(cx, ring_r * 0.84, 0.0, TAU, 72, Color(0.29, 0.66, 0.91, 0.25), 1.2, true)
		var elem_cols := [
			Color("#4CD9A4"), Color("#49A8E8"), Color("#F06043"),
			Color("#B072F5"), Color("#99D94C"), Color("#9BE0FF"), Color("#E0B85C")
		]
		for i in 7:
			var a := _astrolabe_angle + float(i) * TAU / 7.0
			var p := cx + Vector2(cos(a), sin(a)) * ring_r
			draw_circle(p, 4.0, Color(elem_cols[i].r, elem_cols[i].g, elem_cols[i].b, 0.72), true, -1.0, true)
		return

	if str(UiTheme.v("table_style", "salon")) == "astrolabe":
		var cx := Vector2(w * 0.5, h * 0.52)
		var ring_r := minf(w, h) * 0.39
		# 方案 C 紫晶柔光晕
		draw_circle(cx, ring_r * 0.96, Color(0.69, 0.49, 0.91, 0.05), true, -1.0, true)
		draw_arc(cx, ring_r, 0.0, TAU, 96, Color(c_gold.r, c_gold.g, c_gold.b, 0.24), 1.4, true)
		var inner_r := ring_r * 0.86
		var segs := 48
		for i in segs:
			if i % 2 == 0:
				var a0 := _astrolabe_angle + float(i) * TAU / float(segs)
				var a1 := _astrolabe_angle + float(i + 1) * TAU / float(segs)
				draw_arc(cx, inner_r, a0, a1, 4, Color(c_gold.r, c_gold.g, c_gold.b, 0.28), 1.2, true)
		# 四向星芒刻度（随星盘缓缓旋转）
		for k in 4:
			var ang := _astrolabe_angle + float(k) * PI * 0.5
			var dir := Vector2(cos(ang), sin(ang))
			draw_line(cx + dir * (inner_r - 8.0), cx + dir * (ring_r + 8.0),
				Color(c_gold.r, c_gold.g, c_gold.b, 0.35), 1.5, true)
		return

	if str(UiTheme.v("table_style", "salon")) == "ukiyo":
		_draw_ukiyo_stage(w, h, c_gold)
		return

	# ---- 红木外桌沿 + 鎏金内嵌框（胶囊大圆角赌桌轮廓）----
	var pad_x := 16.0
	var pad_y := 14.0
	var outer_r := int(minf(92.0, minf(w, h) * 0.22))
	var outer_box := StyleBoxFlat.new()
	outer_box.bg_color = Color(0, 0, 0, 0)
	outer_box.border_color = c_mahogany
	outer_box.set_border_width_all(6)
	outer_box.set_corner_radius_all(outer_r)
	outer_box.corner_detail = 24
	outer_box.anti_aliasing = true
	outer_box.anti_aliasing_size = 1.3
	outer_box.shadow_color = Color(0, 0, 0, 0.45)
	outer_box.shadow_size = 12
	draw_style_box(outer_box, Rect2(pad_x, pad_y, w - pad_x * 2.0, h - pad_y * 2.0))

	# 紧贴红木内缘的鎏金细线
	var gold_box := StyleBoxFlat.new()
	gold_box.bg_color = Color(0, 0, 0, 0)
	gold_box.border_color = Color(c_gold.r, c_gold.g, c_gold.b, 0.55)
	gold_box.set_border_width_all(2)
	gold_box.set_corner_radius_all(maxi(12, outer_r - 6))
	gold_box.corner_detail = 24
	gold_box.anti_aliasing = true
	gold_box.anti_aliasing_size = 1.2
	draw_style_box(gold_box, Rect2(pad_x + 6.0, pad_y + 6.0, w - (pad_x + 6.0) * 2.0, h - (pad_y + 6.0) * 2.0))

	# 内圈细线（经典赌场发牌圈）
	var inner_pad_x := pad_x + 24.0
	var inner_pad_y := pad_y + 22.0
	var inner_box := StyleBoxFlat.new()
	inner_box.bg_color = Color(0, 0, 0, 0)
	inner_box.border_color = Color(c_gold.r, c_gold.g, c_gold.b, 0.16)
	inner_box.set_border_width_all(1)
	inner_box.set_corner_radius_all(maxi(12, outer_r - 22))
	inner_box.corner_detail = 24
	inner_box.anti_aliasing = true
	inner_box.anti_aliasing_size = 1.2
	draw_style_box(inner_box, Rect2(inner_pad_x, inner_pad_y, w - inner_pad_x * 2.0, h - inner_pad_y * 2.0))


func _draw_ukiyo_stage(w: float, h: float, c_gold: Color) -> void:
	# 1) 血月光轮（居中偏上）+ 鎏金细环
	var moon_c := Vector2(w * 0.5, h * 0.36)
	var moon_r := minf(w, h) * 0.24
	draw_circle(moon_c, moon_r * 1.18, Color(0.85, 0.22, 0.16, 0.08), true, -1.0, true)
	draw_circle(moon_c, moon_r, Color(0.85, 0.22, 0.16, 0.16), true, -1.0, true)
	draw_arc(moon_c, moon_r * 1.09, 0.0, TAU, 96, Color(c_gold.r, c_gold.g, c_gold.b, 0.24), 1.5, true)

	# 2) 鸟居剪影（坐落于血月下缘）
	var torii_col := Color(0.05, 0.025, 0.02, 0.52)
	var tw := moon_r * 1.45
	var th := moon_r * 0.85
	var base_y := moon_c.y + moon_r * 0.88
	var top_y := base_y - th
	# 笠木（顶梁微翘）
	draw_rect(Rect2(moon_c.x - tw * 0.54, top_y, tw * 1.08, 10.0), torii_col)
	# 贯（横梁）
	draw_rect(Rect2(moon_c.x - tw * 0.44, top_y + th * 0.24, tw * 0.88, 6.0), torii_col)
	# 两根立柱
	draw_rect(Rect2(moon_c.x - tw * 0.30, top_y + 8.0, 9.0, th - 8.0), torii_col)
	draw_rect(Rect2(moon_c.x + tw * 0.30 - 9.0, top_y + 8.0, 9.0, th - 8.0), torii_col)

	# 3) 飘落樱瓣与金箔粒子（20 枚）
	for i in 20:
		var seed_x := fmod(float(i) * 0.371 + 0.13, 1.0)
		var seed_y := fmod(float(i) * 0.619 + 0.07, 1.0)
		var speed := 0.045 + float(i % 4) * 0.018
		var py := fmod(seed_y + _ukiyo_time * speed, 1.08) * h
		var px := seed_x * w + sin(_ukiyo_time * 1.2 + float(i)) * 22.0
		var col := Color(c_gold.r, c_gold.g, c_gold.b, 0.55) if i % 3 == 0 else Color(1.0, 0.55, 0.62, 0.45)
		var rot := _ukiyo_time * 1.1 + float(i)
		draw_set_transform(Vector2(px, py), rot, Vector2(1.6, 0.85))
		draw_circle(Vector2.ZERO, 3.0 + float(i % 3), col, true, -1.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 4) 黑漆外框 + 鎏金内线（贴近方案 2 舞台外框）
	var lacquer := StyleBoxFlat.new()
	lacquer.bg_color = Color(0, 0, 0, 0)
	lacquer.border_color = UiTheme.c("table_mahogany", Color("#24130F"))
	lacquer.set_border_width_all(6)
	lacquer.set_corner_radius_all(8)
	draw_style_box(lacquer, Rect2(4, 4, w - 8, h - 8))

	var gold_line := StyleBoxFlat.new()
	gold_line.bg_color = Color(0, 0, 0, 0)
	gold_line.border_color = Color(c_gold.r, c_gold.g, c_gold.b, 0.72)
	gold_line.set_border_width_all(2)
	gold_line.set_corner_radius_all(6)
	draw_style_box(gold_line, Rect2(10, 10, w - 20, h - 20))
