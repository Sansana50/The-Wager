extends Control

# ============================================================
#  主页方案 A：黑金沙龙 · 迎宾赌桌舞台
#  负责绘制右侧聚光背景、红木鎏金赌桌、庄家徽章、右下三枚筹码与飘浮金尘粒子。
# ============================================================

const UiTheme = preload("res://scripts/ui_theme.gd")

const C_FELT := Color("#154E39")
const C_FELT_DARK := Color("#071A13")
const C_MAHOGANY := Color("#3D2114")
const C_GOLD := Color("#DFB45A")
const C_GOLD_HI := Color("#F7E2A4")

var _time := 0.0
var _animate := true
var _dust: Array = []
var _dealer_badge: PanelContainer = null


func setup(animate := true) -> void:
	_animate = animate
	set_process(animate)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_init_dust()
	_build_dealer_badge()
	_position_dealer_badge.call_deferred()


func _init_dust() -> void:
	var pts := [
		[0.20, 0.82, 5.5, 0.0], [0.34, 0.74, 7.2, 1.4], [0.52, 0.86, 6.4, 2.2],
		[0.66, 0.78, 5.8, 0.8], [0.76, 0.88, 7.6, 3.1], [0.86, 0.72, 6.1, 1.9],
		[0.44, 0.90, 6.8, 2.7], [0.60, 0.82, 5.2, 4.0], [0.91, 0.62, 6.6, 1.1],
	]
	for p in pts:
		_dust.append({"x": p[0], "y": p[1], "dur": p[2], "phase": p[3]})


func _build_dealer_badge() -> void:
	_dealer_badge = PanelContainer.new()
	_dealer_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ts := str(UiTheme.v("table_style", "salon"))
	var is_astrolabe := ts == "astrolabe"
	var is_ukiyo := ts == "ukiyo"
	var is_genshin := ts == "genshin"
	var gold: Color = UiTheme.c("accent", C_GOLD)
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.c("panel_card", Color(0.035, 0.082, 0.066, 0.90))
	sb.border_color = Color(gold.r, gold.g, gold.b, 0.50)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(99 if (is_astrolabe or is_genshin) else (4 if is_ukiyo else 14))
	sb.corner_detail = 16
	sb.anti_aliasing = true
	if is_genshin:
		sb.shadow_color = Color(0.29, 0.66, 0.91, 0.35)
	elif is_astrolabe:
		sb.shadow_color = Color(0.69, 0.49, 0.91, 0.25)
	elif is_ukiyo:
		sb.shadow_color = Color(0.85, 0.22, 0.16, 0.28)
	else:
		sb.shadow_color = Color(gold.r, gold.g, gold.b, 0.16)
	sb.shadow_size = 18
	_dealer_badge.add_theme_stylebox_override("panel", sb)
	_dealer_badge.custom_minimum_size = Vector2(62, 62)

	var hat := TextureRect.new()
	hat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hat.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96">
  <defs>
    <linearGradient id="g" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#FFF2C2"/>
      <stop offset="55%" stop-color="#DFB45A"/>
      <stop offset="100%" stop-color="#7D561E"/>
    </linearGradient>
    <linearGradient id="h" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#28363F"/>
      <stop offset="100%" stop-color="#0B1014"/>
    </linearGradient>
  </defs>
  <ellipse cx="48" cy="64" rx="34" ry="8.5" fill="url(#h)" stroke="url(#g)" stroke-width="2.4"/>
  <path d="M27,62 L32,26 Q48,21 64,26 L69,62 Z" fill="url(#h)" stroke="url(#g)" stroke-width="2.4"/>
  <path d="M29,52 Q48,57 67,52 L68,58 Q48,63 28,58 Z" fill="#A82720" stroke="url(#g)" stroke-width="1.5"/>
</svg>"""
	if is_genshin:
		svg = """<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96">
  <circle cx="48" cy="48" r="36" fill="#0F1C38" stroke="#E0B85C" stroke-width="2.4"/>
  <circle cx="48" cy="48" r="27" fill="none" stroke="#49A8E8" stroke-width="1.4" stroke-dasharray="4 3"/>
  <polygon points="48,14 55,40 82,48 55,56 48,82 41,56 14,48 41,40" fill="#FFF0BD" fill-opacity="0.24" stroke="#FFF0BD" stroke-width="1.8"/>
  <circle cx="48" cy="24" r="3" fill="#4CD9A4"/><circle cx="72" cy="48" r="3" fill="#49A8E8"/>
  <circle cx="48" cy="72" r="3" fill="#F06043"/><circle cx="24" cy="48" r="3" fill="#B072F5"/>
  <circle cx="48" cy="48" r="6" fill="#FFF0BD"/>
</svg>"""
	elif is_astrolabe:
		svg = """<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96">
  <circle cx="48" cy="48" r="36" fill="#161024" stroke="#E3C98F" stroke-width="2.2"/>
  <circle cx="48" cy="48" r="24" fill="none" stroke="#B07CE8" stroke-width="1.4" stroke-dasharray="5 4"/>
  <polygon points="48,16 54,40 78,48 54,56 48,80 42,56 18,48 42,40" fill="#E3C98F" fill-opacity="0.22" stroke="#F7E2A4" stroke-width="1.8"/>
  <circle cx="48" cy="48" r="7" fill="#F7E2A4"/>
</svg>"""
	elif is_ukiyo:
		svg = """<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96">
  <circle cx="48" cy="48" r="36" fill="#2A0E0B" stroke="#D9A441" stroke-width="2.4"/>
  <path d="M26,34 L20,16 L36,28 Z" fill="#D93829" stroke="#FFEAC2" stroke-width="1.8"/>
  <path d="M70,34 L76,16 L60,28 Z" fill="#D93829" stroke="#FFEAC2" stroke-width="1.8"/>
  <path d="M24,42 Q48,24 72,42 L66,72 Q48,84 30,72 Z" fill="#180B09" stroke="#D9A441" stroke-width="2.2"/>
  <path d="M32,46 L43,51 L34,55 Z" fill="#FFEAC2"/>
  <path d="M64,46 L53,51 L62,55 Z" fill="#FFEAC2"/>
  <path d="M38,65 Q48,60 58,65" fill="none" stroke="#D93829" stroke-width="2.6"/>
</svg>"""
	var img := Image.new()
	if img.load_svg_from_string(svg, 1.0) == OK:
		hat.texture = ImageTexture.create_from_image(img)
	_dealer_badge.add_child(hat)
	add_child(_dealer_badge)


func _process(delta: float) -> void:
	if not _animate:
		return
	_time += delta
	_position_dealer_badge()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_position_dealer_badge()
		queue_redraw()


func _position_dealer_badge() -> void:
	if _dealer_badge == null:
		return
	var w := size.x
	var h := size.y
	if w < 100.0 or h < 100.0:
		return
	var ts := str(UiTheme.v("table_style", "salon"))
	if ts == "genshin":
		_dealer_badge.position = Vector2(w * 0.30 - 26.0, maxf(40.0, h * 0.08) + sin(_time * 1.4) * 3.0)
		_dealer_badge.size = Vector2(52.0, 52.0)
		return
	if ts == "astrolabe":
		_dealer_badge.position = Vector2(w * 0.50 - 26.0, maxf(18.0, h * 0.035) + sin(_time * 1.4) * 3.0)
		_dealer_badge.size = Vector2(52.0, 52.0)
		return
	if ts == "ukiyo":
		_dealer_badge.position = Vector2(w * 0.66 - 28.0, maxf(24.0, h * 0.065) + sin(_time * 1.4) * 3.5)
		_dealer_badge.size = Vector2(56.0, 56.0)
		return
	var cx := w * 0.68
	var cy := h * 0.16 + sin(_time * 1.4) * 4.5
	_dealer_badge.position = Vector2(cx - 31.0, cy)
	_dealer_badge.size = Vector2(62.0, 62.0)


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 100.0 or h < 100.0:
		return
	_position_dealer_badge()

	var ts := str(UiTheme.v("table_style", "salon"))
	if ts == "genshin":
		_draw_genshin_stage(w, h)
		return
	if ts == "astrolabe":
		_draw_astrolabe_stage(w, h)
		return
	if ts == "ukiyo":
		_draw_ukiyo_stage(w, h)
		return

	# 1) 右侧迎宾祖母绿径向聚光（非均等偏右中心）
	var spot_c := Vector2(w * 0.65, h * 0.48)
	var spot_r := maxf(w, h) * 0.62
	var pulse := 1.0 + sin(_time * 1.2) * 0.04
	for i in 18:
		var t := float(i) / 17.0
		var r := spot_r * lerpf(1.0, 0.12, t) * pulse
		draw_circle(spot_c, r, Color(C_FELT.r, C_FELT.g, C_FELT.b, 0.032), true, -1.0, true)

	# 2) 右侧探出的红木鎏金赌桌（1:1 方案 A 轮廓）
	var table_x := maxf(410.0, w * 0.365)
	var table_y := maxf(28.0, h * 0.055)
	var table_w := w - table_x + 70.0
	var table_h := h - table_y * 2.0
	var outer_r := int(minf(130.0, table_h * 0.24))

	var table_bg := StyleBoxFlat.new()
	table_bg.bg_color = Color(0.03, 0.11, 0.08, 0.72)
	table_bg.border_color = C_MAHOGANY
	table_bg.set_border_width_all(8)
	table_bg.set_corner_radius_all(outer_r)
	table_bg.corner_detail = 24
	table_bg.anti_aliasing = true
	table_bg.anti_aliasing_size = 1.4
	table_bg.shadow_color = Color(0, 0, 0, 0.65)
	table_bg.shadow_size = 22
	draw_style_box(table_bg, Rect2(table_x, table_y, table_w, table_h))

	# 桌内聚光柔光圆
	var felt_c := Vector2(table_x + (w - table_x) * 0.50, h * 0.52)
	for i in 14:
		var t := float(i) / 13.0
		draw_circle(felt_c, (table_h * 0.44) * lerpf(1.0, 0.18, t), Color(0.11, 0.38, 0.28, 0.035), true, -1.0, true)

	# 紧贴红木内缘的鎏金双线
	var gold_box := StyleBoxFlat.new()
	gold_box.bg_color = Color(0, 0, 0, 0)
	gold_box.border_color = Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, 0.52)
	gold_box.set_border_width_all(2)
	gold_box.set_corner_radius_all(maxi(12, outer_r - 8))
	gold_box.corner_detail = 24
	gold_box.anti_aliasing = true
	draw_style_box(gold_box, Rect2(table_x + 8.0, table_y + 8.0, table_w - 16.0, table_h - 16.0))

	var inner_box := StyleBoxFlat.new()
	inner_box.bg_color = Color(0, 0, 0, 0)
	inner_box.border_color = Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, 0.18)
	inner_box.set_border_width_all(1)
	inner_box.set_corner_radius_all(maxi(12, outer_r - 24))
	inner_box.corner_detail = 24
	inner_box.anti_aliasing = true
	draw_style_box(inner_box, Rect2(table_x + 26.0, table_y + 24.0, table_w - 52.0, table_h - 48.0))

	# 3) 漂浮的微金尘粒子
	for d in _dust:
		var t := fmod(_time + float(d["phase"]), float(d["dur"])) / float(d["dur"])
		var px := float(d["x"]) * w + sin(_time * 0.9 + float(d["phase"])) * 10.0
		var py := float(d["y"]) * h - t * 150.0
		var alpha := sin(t * PI) * 0.68
		if alpha > 0.02:
			draw_circle(Vector2(px, py), 3.4, Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, alpha * 0.28), true, -1.0, true)
			draw_circle(Vector2(px, py), 1.8, Color(C_GOLD_HI.r, C_GOLD_HI.g, C_GOLD_HI.b, alpha), true, -1.0, true)

	# 4) 右下角三枚实体赌场筹码点缀（翡翠绿 / 皇家蓝 / 绯红金）
	var chips := [
		{"col": Color("#169254"), "dash": Color(1, 1, 1, 0.78), "dx": -118.0, "dy": 0.0, "glow": false},
		{"col": Color("#1E64B8"), "dash": Color(1, 1, 1, 0.78), "dx": -62.0, "dy": -8.0, "glow": false},
		{"col": Color("#C83228"), "dash": Color("#FFF2C2"), "dx": -6.0, "dy": -16.0, "glow": true},
	]
	var base_chip_pos := Vector2(w - 58.0, h - 68.0 + sin(_time * 1.6) * 5.0)
	for idx in chips.size():
		var ch: Dictionary = chips[idx]
		var cc := base_chip_pos + Vector2(float(ch["dx"]), float(ch["dy"]))
		var r := 22.0
		draw_circle(cc + Vector2(0.0, 5.0), r, Color(0, 0, 0, 0.65), true, -1.0, true)
		if bool(ch["glow"]):
			draw_circle(cc, r + 5.0, Color(C_GOLD_HI.r, C_GOLD_HI.g, C_GOLD_HI.b, 0.25), true, -1.0, true)
		var col: Color = ch["col"]
		draw_circle(cc, r, col, true, -1.0, true)
		draw_circle(cc + Vector2(0, -r * 0.22), r * 0.66, Color(1, 1, 1, 0.12), true, -1.0, true)
		var dash_col: Color = ch["dash"]
		for k in 10:
			var a0 := float(k) * (TAU / 10.0) + 0.08
			var a1 := float(k) * (TAU / 10.0) + (TAU / 10.0) * 0.56
			draw_arc(cc, r - 2.0, a0, a1, 6, dash_col, 2.4, true)


func _draw_astrolabe_stage(w: float, h: float) -> void:
	var gold: Color = UiTheme.c("accent", C_GOLD)
	var gold_hi: Color = UiTheme.c("accent_hi", C_GOLD_HI)
	var felt: Color = UiTheme.c("table_felt", Color(0.24, 0.17, 0.36))

	# 1) 居中对称紫晶黑曜径向聚光
	var spot_c := Vector2(w * 0.50, h * 0.50)
	var spot_r := maxf(w, h) * 0.56
	var pulse := 1.0 + sin(_time * 1.1) * 0.035
	for i in 18:
		var t := float(i) / 17.0
		var r := spot_r * lerpf(1.0, 0.12, t) * pulse
		draw_circle(spot_c, r, Color(felt.r, felt.g, felt.b, 0.040), true, -1.0, true)

	# 2) 中央巨型旋转星盘（对称居中祭坛）
	var ring_r := minf(w * 0.36, h * 0.43)
	var rot_a := _time * (TAU / 45.0)
	draw_circle(spot_c, ring_r * 0.96, Color(0.69, 0.49, 0.91, 0.06), true, -1.0, true)
	draw_arc(spot_c, ring_r, 0.0, TAU, 96, Color(gold.r, gold.g, gold.b, 0.28), 1.5, true)
	var inner_r := ring_r * 0.85
	var segs := 48
	for i in segs:
		if i % 2 == 0:
			var a0 := rot_a + float(i) * TAU / float(segs)
			var a1 := rot_a + float(i + 1) * TAU / float(segs)
			draw_arc(spot_c, inner_r, a0, a1, 4, Color(gold.r, gold.g, gold.b, 0.32), 1.3, true)
	for k in 4:
		var ang := rot_a + float(k) * PI * 0.5
		var dir := Vector2(cos(ang), sin(ang))
		draw_line(spot_c + dir * (inner_r - 10.0), spot_c + dir * (ring_r + 10.0),
			Color(gold_hi.r, gold_hi.g, gold_hi.b, 0.42), 1.6, true)

	# 3) 漂浮紫金星尘
	for d in _dust:
		var t := fmod(_time + float(d["phase"]), float(d["dur"])) / float(d["dur"])
		var px := float(d["x"]) * w + sin(_time * 0.9 + float(d["phase"])) * 10.0
		var py := float(d["y"]) * h - t * 150.0
		var alpha := sin(t * PI) * 0.72
		if alpha > 0.02:
			draw_circle(Vector2(px, py), 3.4, Color(0.69, 0.49, 0.91, alpha * 0.34), true, -1.0, true)
			draw_circle(Vector2(px, py), 1.8, Color(gold_hi.r, gold_hi.g, gold_hi.b, alpha), true, -1.0, true)

	# 4) 右下角三枚 45° 旋转菱形符印 + 左下角对称星芒点缀
	var sigils := [
		{"col": UiTheme.c("chip_1", Color("#4E9E8A")), "dx": -118.0, "dy": 0.0, "glow": false},
		{"col": UiTheme.c("chip_2", Color("#7E58C8")), "dx": -62.0, "dy": -8.0, "glow": false},
		{"col": UiTheme.c("chip_3", Color("#B83B5E")), "dx": -6.0, "dy": -16.0, "glow": true},
	]
	var base_pos := Vector2(w - 58.0, h - 56.0 + sin(_time * 1.6) * 4.0)
	for s in sigils:
		var cc := base_pos + Vector2(float(s["dx"]), float(s["dy"]))
		var r := 21.0
		var pts := PackedVector2Array([
			cc + Vector2(0, -r), cc + Vector2(r, 0), cc + Vector2(0, r), cc + Vector2(-r, 0),
		])
		if bool(s["glow"]):
			var gr := r + 5.0
			draw_colored_polygon(PackedVector2Array([
				cc + Vector2(0, -gr), cc + Vector2(gr, 0), cc + Vector2(0, gr), cc + Vector2(-gr, 0),
			]), Color(gold_hi.r, gold_hi.g, gold_hi.b, 0.24))
		var sc: Color = s["col"]
		draw_colored_polygon(pts, Color(sc.r, sc.g, sc.b, 0.48))
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]),
			gold_hi if bool(s["glow"]) else Color(gold.r, gold.g, gold.b, 0.65), 1.6, true)


func _draw_ukiyo_stage(w: float, h: float) -> void:
	var gold: Color = UiTheme.c("accent", C_GOLD)
	var gold_hi: Color = UiTheme.c("accent_hi", C_GOLD_HI)
	var felt: Color = UiTheme.c("table_felt", Color(0.28, 0.10, 0.09))

	# 1) 右侧迎宾血月聚光（配合左侧绘卷屏风）
	var spot_c := Vector2(w * 0.66, h * 0.45)
	var spot_r := maxf(w, h) * 0.52
	var pulse := 1.0 + sin(_time * 1.0) * 0.03
	for i in 16:
		var t := float(i) / 15.0
		var r := spot_r * lerpf(1.0, 0.14, t) * pulse
		draw_circle(spot_c, r, Color(felt.r, felt.g, felt.b, 0.036), true, -1.0, true)

	# 2) 血月 + 金环 + 鸟居剪影
	var moon_r := minf(w * 0.24, h * 0.28)
	draw_circle(spot_c, moon_r * 1.15, Color(0.85, 0.22, 0.16, 0.09), true, -1.0, true)
	draw_circle(spot_c, moon_r, Color(0.85, 0.22, 0.16, 0.18), true, -1.0, true)
	draw_arc(spot_c, moon_r * 1.08, 0.0, TAU, 96, Color(gold.r, gold.g, gold.b, 0.28), 1.5, true)

	var torii_col := Color(0.05, 0.025, 0.02, 0.55)
	var tw := moon_r * 1.45
	var th := moon_r * 0.85
	var base_y := spot_c.y + moon_r * 0.88
	var top_y := base_y - th
	draw_rect(Rect2(spot_c.x - tw * 0.54, top_y, tw * 1.08, 10.0), torii_col)
	draw_rect(Rect2(spot_c.x - tw * 0.44, top_y + th * 0.24, tw * 0.88, 6.0), torii_col)
	draw_rect(Rect2(spot_c.x - tw * 0.30, top_y + 8.0, 9.0, th - 8.0), torii_col)
	draw_rect(Rect2(spot_c.x + tw * 0.30 - 9.0, top_y + 8.0, 9.0, th - 8.0), torii_col)

	# 3) 飘落樱瓣与金箔
	for i in 18:
		var sx := fmod(float(i) * 0.371 + 0.11, 1.0)
		var sy := fmod(float(i) * 0.619 + 0.09, 1.0)
		var sp := 0.045 + float(i % 4) * 0.018
		var py := fmod(sy + _time * sp, 1.08) * h
		var px := sx * w + sin(_time * 1.3 + float(i)) * 22.0
		var col := Color(gold_hi.r, gold_hi.g, gold_hi.b, 0.58) if i % 3 == 0 else Color(1.0, 0.55, 0.62, 0.48)
		draw_set_transform(Vector2(px, py), _time * 1.1 + float(i), Vector2(1.6, 0.85))
		draw_circle(Vector2.ZERO, 3.0 + float(i % 3), col, true, -1.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 4) 右下角三枚朱红方印（壱・弐・参）
	var seals := [
		{"col": UiTheme.c("chip_1", Color("#D93829")), "dx": -120.0, "dy": 0.0, "glow": false},
		{"col": UiTheme.c("chip_2", Color("#4E86C8")), "dx": -64.0, "dy": -6.0, "glow": false},
		{"col": UiTheme.c("chip_3", Color("#E8B954")), "dx": -8.0, "dy": -12.0, "glow": true},
	]
	var base_pos := Vector2(w - 64.0, h - 54.0 + sin(_time * 1.6) * 3.5)
	for s in seals:
		var cc := base_pos + Vector2(float(s["dx"]), float(s["dy"]))
		var r := Rect2(cc.x - 19.0, cc.y - 19.0, 38.0, 38.0)
		var sc: Color = s["col"]
		var sb := UiTheme.make_box(Color(sc.r, sc.g, sc.b, 0.45), gold_hi if bool(s["glow"]) else Color(gold.r, gold.g, gold.b, 0.65), 3, 2)
		if bool(s["glow"]):
			sb.shadow_color = Color(0.85, 0.22, 0.16, 0.45)
			sb.shadow_size = 10
		draw_style_box(sb, r)

	# 5) 黑漆外框 + 鎏金内线
	var lacquer := StyleBoxFlat.new()
	lacquer.bg_color = Color(0, 0, 0, 0)
	lacquer.border_color = UiTheme.c("table_mahogany", Color("#24130F"))
	lacquer.set_border_width_all(6)
	draw_style_box(lacquer, Rect2(2, 2, w - 4, h - 4))
	var gold_line := StyleBoxFlat.new()
	gold_line.bg_color = Color(0, 0, 0, 0)
	gold_line.border_color = Color(gold.r, gold.g, gold.b, 0.65)
	gold_line.set_border_width_all(2)
	draw_style_box(gold_line, Rect2(8, 8, w - 16, h - 16))


## 七圣提瓦特专属迎宾牌桌（左置八角切角牌桌 + 七元素星盘）
func _draw_genshin_stage(w: float, h: float) -> void:
	var gold: Color = UiTheme.c("accent", Color("#E0B85C"))
	var gold_hi: Color = UiTheme.c("accent_hi", Color("#FFF0BD"))
	var c := Vector2(w * 0.30, h * 0.51)

	# 1) 左侧八角切角牌桌轮廓
	var tw := minf(w * 0.48, 560.0)
	var th := minf(h * 0.78, 540.0)
	var x0 := c.x - tw * 0.5
	var y0 := c.y - th * 0.5
	var x1 := c.x + tw * 0.5
	var y1 := c.y + th * 0.5
	var ch := 34.0
	var oct := PackedVector2Array([
		Vector2(x0 + ch, y0), Vector2(x1 - ch, y0),
		Vector2(x1, y0 + ch), Vector2(x1, y1 - ch),
		Vector2(x1 - ch, y1), Vector2(x0 + ch, y1),
		Vector2(x0, y1 - ch), Vector2(x0, y0 + ch),
		Vector2(x0 + ch, y0),
	])
	draw_colored_polygon(oct, Color(0.055, 0.11, 0.22, 0.86))
	draw_polyline(oct, Color(gold.r, gold.g, gold.b, 0.65), 2.2, true)

	# 2) 中央七圣七元素星盘
	var outer_r := minf(tw, th) * 0.36
	draw_circle(c, outer_r, Color(0.14, 0.32, 0.62, 0.12), true, -1.0, true)
	draw_arc(c, outer_r, 0.0, TAU, 72, Color(gold.r, gold.g, gold.b, 0.40), 1.6, true)
	draw_arc(c, outer_r * 0.80, 0.0, TAU, 64, Color(0.29, 0.66, 0.91, 0.32), 1.2, true)
	var elem_cols := [
		Color("#4CD9A4"), Color("#49A8E8"), Color("#F06043"),
		Color("#B072F5"), Color("#99D94C"), Color("#9BE0FF"), Color("#E0B85C")
	]
	for i in 7:
		var a := _time * 0.14 + float(i) * TAU / 7.0
		var p := c + Vector2(cos(a), sin(a)) * outer_r
		draw_circle(p, 4.5, Color(elem_cols[i].r, elem_cols[i].g, elem_cols[i].b, 0.88), true, -1.0, true)

	# 3) 漂浮的星尘光粒
	for i in 24:
		var sx := fmod(float(i) * 0.413 + 0.07, 1.0)
		var sy := fmod(float(i) * 0.679 + 0.13, 1.0)
		var px := sx * w + sin(_time * 0.9 + float(i)) * 14.0
		var py := fmod(sy - _time * (0.02 + float(i % 3) * 0.01) + 1.0, 1.0) * h
		var alpha := 0.25 + 0.35 * sin(_time * 2.2 + float(i))
		draw_circle(Vector2(px, py), 1.5 + float(i % 2), Color(gold_hi.r, gold_hi.g, gold_hi.b, maxf(0.05, alpha)), true, -1.0, true)
