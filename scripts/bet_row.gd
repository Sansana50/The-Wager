extends RefCounted

# 实体赌场筹码押注一排（三档圆形筹码）：
#   押 1 = 翡翠绿筹码 / 押 2 = 皇家蓝筹码 / 押 3 = 绯红金筹码
#   保留 cards 数组字典结构（panel/style/gain/rate/cum/hovered），兼容全部测试。

const UiTheme = preload("res://scripts/ui_theme.gd")

var m: Node
var cards: Array = []   # 与 m.bet_cards 是同一份数组


static func chip_color(bet: int) -> Color:
	var idx := clampi(bet, 1, 3)
	return UiTheme.c("chip_%d" % idx, Color("#169254") if idx == 1 else (Color("#1E64B8") if idx == 2 else Color("#C83228")))


# 自定义矢量赌场筹码控件：实体底座阴影 + 主体圆盘 + 顶部柔光 + 12段虚线齿边 + 选中抬升金环
class ChipControl extends PanelContainer:
	var base_col := Color("#169254")
	var border_col := Color(1, 1, 1, 0.72)
	var is_selected := false
	var is_hovered := false
	var is_disabled := false
	var lift_y := 0.0

	func _draw() -> void:
		var shape := str(UiTheme.v("chip_shape", "circle"))
		if shape == "diamond" or shape == "gem":
			_draw_diamond_sigil()
			return
		if shape == "seal":
			_draw_vermilion_seal()
			return
		var r := 29.0
		var c := Vector2(size.x * 0.5, size.y * 0.5 - 2.0 + lift_y)

		# 1) 柔和外投影
		draw_circle(c + Vector2(0.0, 6.0), r + 2.0, Color(0.0, 0.0, 0.0, 0.35), true, -1.0, true)
		# 2) 街机筹码硬底座（类似 CSS 0 6px 0 rgba(0,0,0,0.65)）
		var base_drop := 6.0 if is_selected else (4.5 if is_hovered else 3.5)
		draw_circle(c + Vector2(0.0, base_drop), r, Color(0.02, 0.03, 0.03, 0.72), true, -1.0, true)

		# 3) 选中时的金色外发光环
		if is_selected and not is_disabled:
			for i in 4:
				var gr := r + 3.0 + float(i) * 2.2
				var ga := 0.22 - float(i) * 0.05
				draw_circle(c, gr, Color(0.97, 0.88, 0.64, ga), true, -1.0, true)

		# 4) 筹码主圆盘与高光渐变层
		var disk_col := base_col.darkened(0.58) if is_disabled else (base_col.lightened(0.10) if is_selected else (base_col.lightened(0.04) if is_hovered else base_col))
		draw_circle(c, r, disk_col, true, -1.0, true)
		# 上半区柔和亮面（立体圆润感）
		draw_circle(c + Vector2(0.0, -r * 0.22), r * 0.68, Color(1.0, 1.0, 1.0, 0.06 if is_disabled else 0.11), true, -1.0, true)

		# 5) 内圈细暗线
		draw_arc(c, r - 6.5, 0.0, TAU, 48, Color(0.0, 0.0, 0.0, 0.24), 1.2, true)

		# 6) 12 段经典赌场虚线齿边（对标 CSS 3px dashed）
		var dash_col := Color("#4A5C53") if is_disabled else (Color("#FFF4CC") if is_selected else (Color("#F7E2A4") if is_hovered else Color(1.0, 1.0, 1.0, 0.72)))
		var dash_n := 12
		var step := TAU / float(dash_n)
		for i in dash_n:
			var a0 := float(i) * step + 0.07
			var a1 := float(i) * step + step * 0.56
			draw_arc(c, r - 2.2, a0, a1, 8, dash_col, 2.8, true)

	func _draw_diamond_sigil() -> void:
		var r := 27.0
		var c := Vector2(size.x * 0.5, size.y * 0.5 - 2.0 + lift_y)
		var accent_hi: Color = UiTheme.c("accent_hi", Color("#F7E2A4"))
		var accent: Color = UiTheme.c("accent", Color("#E3C98F"))

		var pts := PackedVector2Array([
			c + Vector2(0.0, -r),
			c + Vector2(r, 0.0),
			c + Vector2(0.0, r),
			c + Vector2(-r, 0.0),
		])
		# 1) 柔和投影
		var sh := PackedVector2Array()
		for p in pts:
			sh.append(p + Vector2(0.0, 4.0))
		draw_colored_polygon(sh, Color(0.0, 0.0, 0.0, 0.42))

		# 2) 选中时紫金外光晕
		if is_selected and not is_disabled:
			for i in 3:
				var gr := r + 3.0 + float(i) * 3.0
				var gpts := PackedVector2Array([
					c + Vector2(0.0, -gr), c + Vector2(gr, 0.0),
					c + Vector2(0.0, gr), c + Vector2(-gr, 0.0),
				])
				draw_colored_polygon(gpts, Color(accent_hi.r, accent_hi.g, accent_hi.b, 0.14 - float(i) * 0.04))

		# 3) 菱形符印主体底色
		var fill := Color(0.08, 0.06, 0.11, 0.88)
		if is_disabled:
			fill = Color(0.06, 0.05, 0.08, 0.55)
		elif is_selected:
			fill = Color(0.69, 0.49, 0.91, 0.34)
		elif is_hovered:
			fill = Color(0.22, 0.16, 0.34, 0.88)
		draw_colored_polygon(pts, fill)

		# 4) 内层菱形细线
		var ir := r * 0.72
		var ipts := PackedVector2Array([
			c + Vector2(0.0, -ir), c + Vector2(ir, 0.0),
			c + Vector2(0.0, ir), c + Vector2(-ir, 0.0), c + Vector2(0.0, -ir),
		])
		draw_polyline(ipts, Color(accent.r, accent.g, accent.b, 0.22 if not is_disabled else 0.10), 1.0, true)

		# 5) 外框鎏金描边
		var rim_col := Color(0.4, 0.38, 0.45, 0.4) if is_disabled else (accent_hi if is_selected else Color(accent.r, accent.g, accent.b, 0.55 if not is_hovered else 0.9))
		var loop := PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]])
		draw_polyline(loop, rim_col, 2.0 if is_selected else 1.5, true)

	func _draw_vermilion_seal() -> void:
		var accent_hi: Color = UiTheme.c("accent_hi", Color("#FFEAC2"))
		var accent: Color = UiTheme.c("accent", Color("#D9A441"))
		var rect := Rect2(2.0, 2.0 + lift_y * 0.5, size.x - 4.0, size.y - 4.0)

		if is_selected and not is_disabled:
			var glow_sb := UiTheme.make_box(Color(0.85, 0.22, 0.16, 0.24), Color(0, 0, 0, 0), 4, 0)
			draw_style_box(glow_sb, rect.grow(3.0))

		var bg_col := Color(0.094, 0.051, 0.043, 0.94)
		var bd_col := Color("#8C241B")
		if is_disabled:
			bg_col = Color(0.07, 0.04, 0.035, 0.55)
			bd_col = Color(0.35, 0.20, 0.16, 0.45)
		elif is_selected:
			bg_col = Color("#9E1C14")
			bd_col = accent_hi
		elif is_hovered:
			bg_col = Color("#4A1410")
			bd_col = accent

		var sb := UiTheme.make_box(bg_col, bd_col, 3, 2)
		sb.shadow_color = Color(0, 0, 0, 0.48)
		sb.shadow_size = 4
		sb.shadow_offset = Vector2(0, 2)
		draw_style_box(sb, rect)

		# 朱印内框细线
		var inner := rect.grow(-4.0)
		var inner_col := Color(accent_hi.r, accent_hi.g, accent_hi.b, 0.22 if is_selected else 0.12)
		draw_rect(inner, inner_col, false, 1.0)


func setup(main_ref: Node) -> void:
	m = main_ref
	cards = m.bet_cards


func make_card(bet: int) -> Control:
	var is_seal := str(UiTheme.v("chip_shape", "circle")) == "seal"
	var panel := ChipControl.new()
	panel.custom_minimum_size = Vector2(128, 46) if is_seal else Vector2(64, 70)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.base_col = chip_color(bet)

	# 用透明 StyleBoxEmpty 承载 PanelContainer 布局，实际圆盘由 ChipControl._draw() 绘制
	var empty_sb := StyleBoxEmpty.new()
	panel.add_theme_stylebox_override("panel", empty_sb)

	var base_col: Color = chip_color(bet)
	var style := StyleBoxFlat.new()
	style.bg_color = base_col
	style.border_color = Color(0.95, 0.92, 0.84, 0.72)

	var center := MarginContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_theme_constant_override("margin_top", 0)
	center.add_theme_constant_override("margin_bottom", 2 if is_seal else 4)
	if is_seal:
		center.add_theme_constant_override("margin_left", 12)
		center.add_theme_constant_override("margin_right", 12)
	panel.add_child(center)

	var vb: BoxContainer
	if is_seal:
		vb = HBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		vb = VBoxContainer.new()
		vb.add_theme_constant_override("separation", -3)
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(vb)

	var seal_names := ["", "壱注", "弐注", "参注"]
	var name_label := Label.new()
	name_label.text = seal_names[clampi(bet, 1, 3)] if is_seal else ("押%d" % bet)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if is_seal else HORIZONTAL_ALIGNMENT_CENTER
	if is_seal:
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.add_theme_color_override("font_color", Color("#FFEAC2") if is_seal else Color("#FFF8EA"))
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(name_label)

	var rate_label := Label.new()
	rate_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if is_seal else HORIZONTAL_ALIGNMENT_CENTER
	rate_label.add_theme_font_size_override("font_size", 13 if is_seal else 14)
	rate_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(rate_label)

	# 兼容保留隐藏字段（圆盘内只留“押X + 胜率”两行，对齐方案 A 样品留白）
	var gain_label := Label.new()
	gain_label.visible = false
	vb.add_child(gain_label)

	var cum_label := Label.new()
	cum_label.visible = false
	vb.add_child(cum_label)

	panel.gui_input.connect(_on_input.bind(bet))
	panel.mouse_entered.connect(func() -> void: set_hover(bet, true))
	panel.mouse_exited.connect(func() -> void: set_hover(bet, false))

	cards.append({
		"panel": panel, "style": style, "center": center,
		"gain": gain_label, "rate": rate_label, "cum": cum_label,
		"hovered": false,
	})
	return panel


func set_hover(bet: int, on: bool) -> void:
	if bet < 1 or bet > cards.size():
		return
	cards[bet - 1]["hovered"] = on
	rebuild()


func _on_input(event: InputEvent, bet: int) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		m.select_bet(bet)


func rebuild() -> void:
	if m.combat == null:
		return
	var hand_n: int = m.combat.player.hand.size()
	var can_act: bool = m.combat.player_turn_active and not m.combat.finished and not m.input_locked
	for idx in cards.size():
		var info: Dictionary = cards[idx]
		var bet := idx + 1
		var gain: int = m.combat.player.bet_gain(bet)
		var rate: float = clampf(1.0 - m.combat.player.next_bust_chance(bet), 0.0, 1.0)
		var hover_card: Dictionary = m._hovered_card()
		if not hover_card.is_empty():
			rate = m.combat.play_success_chance(hover_card, bet)

		info["gain"].text = "+%d" % gain
		info["rate"].text = "%s%d%%" % [rate_icon(rate), int(round(rate * 100.0))]
		info["rate"].add_theme_color_override("font_color", Color("#FFFFFF") if bet == m.selected_bet else rate_color(rate))

		var cum_text := "只剩 1 张牌，没有复合风险"
		if hand_n >= 2:
			cum_text = "连打 %d 张，全中的概率 %d%%" % [
				hand_n, int(round(pow(rate, float(hand_n)) * 100.0))]
		info["cum"].text = cum_text

		var afford: bool = m.combat.player.chips >= bet or m.combat.player.next_free
		var selected: bool = bet == m.selected_bet
		var hovered: bool = bool(info["hovered"])
		var style: StyleBoxFlat = info["style"]
		var base_col: Color = chip_color(bet)
		var panel: ChipControl = info["panel"]
		var center: MarginContainer = info["center"]
		panel.pivot_offset = Vector2(32, 34)
		panel.tooltip_text = "押 %d 筹码：基础倍率 +%d（%d%% 成功率）" % [bet, gain, int(round(rate * 100.0))]

		var disabled := not can_act or not afford
		panel.is_disabled = disabled
		panel.is_selected = selected and not disabled
		panel.is_hovered = hovered and not disabled
		panel.lift_y = -4.0 if panel.is_selected else (-2.0 if panel.is_hovered else 0.0)
		center.add_theme_constant_override("margin_top", int(round(panel.lift_y)))
		center.add_theme_constant_override("margin_bottom", int(round(4.0 - panel.lift_y)))

		if disabled:
			style.bg_color = base_col.darkened(0.58)
			style.border_color = Color("#2C3B34")
			panel.modulate = Color(1, 1, 1, 0.48)
			panel.scale = Vector2.ONE
		elif selected:
			style.bg_color = base_col.lightened(0.14)
			style.border_color = Color("#FFF2C2")
			panel.modulate = Color.WHITE
			panel.scale = Vector2(1.08, 1.08)
		else:
			style.bg_color = base_col.lightened(0.06) if hovered else base_col.darkened(0.12)
			style.border_color = m.C_GOLD if hovered else Color(0.92, 0.88, 0.78, 0.58)
			panel.modulate = Color.WHITE
			panel.scale = Vector2(1.04, 1.04) if hovered else Vector2.ONE
		panel.queue_redraw()


func rate_color(rate: float) -> Color:
	if rate >= 0.85:
		return Color("#8FF5B8")
	if rate >= 0.75:
		return Color("#FFE07D")
	return Color("#FFB0A8")


func rate_icon(rate: float) -> String:
	if not m.Settings.rate_icons:
		return ""
	if rate >= 0.85:
		return "✓"
	if rate >= 0.75:
		return "!"
	return "✗"
