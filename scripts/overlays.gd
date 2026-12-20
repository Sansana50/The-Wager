extends RefCounted

# ============================================================
#  所有遮罩层界面：
#    起始牌组选择 / 天赋三选一 / 撤离点 / 破产 / 离场结算
#
#  只负责画和把按钮接回去。真正的流程判断留在 main.gd。
#  m = main 那个 Control（未标注类型，方便读它的 run 状态）。
# ============================================================

const GameData = preload("res://scripts/game_data.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const Profile = preload("res://scripts/profile.gd")

# 战利品三选一用普通的 2D 卡（镭射已经是 CardView 里的一层）。
const LOOT_CARD_W := 190.0

var m


func _init(main_node) -> void:
	m = main_node


# ------------------------------------------------------------
#  公共
# ------------------------------------------------------------
func clear() -> void:
	for child in m.overlay_box.get_children():
		m.overlay_box.remove_child(child)
		child.queue_free()


func _begin() -> void:
	m.overlay.visible = true
	clear()
	# 内容在 _begin 之后才一条条加进来，所以等这一帧建完再抓焦。
	# 面板一出来就有落点，手柄玩家不用先瞎按一下。
	_focus_first_deferred.call_deferred()


func _focus_first_deferred() -> void:
	if m.overlay == null or not m.overlay.visible:
		return
	var target: Control = UiTheme.find_first_focusable(m.overlay_box)
	if target != null and not target.has_focus():
		target.grab_focus()


func _title(text: String, size: int, color: Color = UiTheme.C_TEXT) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.overlay_box.add_child(label)


func _sub(text: String, size: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.overlay_box.add_child(label)


func _row(separation: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", separation)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	m.overlay_box.add_child(row)
	return row


# 临时提示条（不切界面）：银行不够、牌组不合法这类「点不动」的反馈。
# 2.6 秒后自己消失，不挡按钮。
func notice(text: String) -> void:
	m.overlay.visible = true
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.20, 0.09, 0.08, 0.97)
	style.border_color = Color("#D2685A")
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = 400

	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color("#FFB3A6"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(420, 0)
	panel.add_child(label)

	m.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -230
	panel.offset_right = 230
	panel.offset_top = -108
	panel.offset_bottom = -46

	var tw := panel.create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(panel, "modulate:a", 0.0, 0.35)
	tw.tween_callback(panel.queue_free)


# 新手引导条：只在第一次遇到时弹出来
func _tip(text: String) -> void:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.14, 0.10, 0.92)
	style.border_color = UiTheme.C_GOLD_DIM
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", style)

	var label := Label.new()
	label.text = "▸ " + text
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", UiTheme.C_GOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(600, 0)
	panel.add_child(label)

	m.overlay_box.add_child(panel)


# 主题化难度图标：沙龙=圆形筹码 / 星盘=45°菱形符印 / 和风=朱红方印
class ModeChipIcon extends Control:
	var col := Color("#169254")
	var txt := "1"

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.44
		var shape := str(UiTheme.v("chip_shape", "circle"))
		if shape == "diamond":
			var pts := PackedVector2Array([
				c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0),
			])
			draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.42))
			var loop := PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]])
			draw_polyline(loop, UiTheme.c("accent_hi", Color("#F7E2A4")), 2.0, true)
			var ir := r * 0.56
			var ipts := PackedVector2Array([
				c + Vector2(0, -ir), c + Vector2(ir, 0), c + Vector2(0, ir), c + Vector2(-ir, 0), c + Vector2(0, -ir),
			])
			draw_polyline(ipts, Color(1, 1, 1, 0.35), 1.0, true)
			return
		if shape == "seal":
			var rect := Rect2(c.x - r, c.y - r, r * 2.0, r * 2.0)
			var sb := UiTheme.make_box(Color(col.r, col.g, col.b, 0.85), UiTheme.c("accent_hi", Color("#FFEAC2")), 3, 2)
			draw_style_box(sb, rect)
			draw_rect(rect.grow(-4.0), Color(1.0, 0.92, 0.76, 0.35), false, 1.0)
			return
		draw_circle(c + Vector2(0, 2.0), r, Color(0, 0, 0, 0.55), true, -1.0, true)
		draw_circle(c, r, col, true, -1.0, true)
		draw_circle(c + Vector2(0, -r * 0.22), r * 0.65, Color(1, 1, 1, 0.14), true, -1.0, true)
		for k in 8:
			var a0 := float(k) * (TAU / 8.0) + 0.08
			var a1 := float(k) * (TAU / 8.0) + (TAU / 8.0) * 0.54
			draw_arc(c, r - 2.0, a0, a1, 6, Color(1, 0.96, 0.84, 0.82), 2.0, true)


# ------------------------------------------------------------
#  难度档位选择（开局第一屏）
# ------------------------------------------------------------
func show_mode_select() -> void:
	_begin()
	var ts := str(UiTheme.v("table_style", "salon"))
	var accent := UiTheme.c("accent", UiTheme.C_GOLD)
	var accent_hi := UiTheme.c("accent_hi", UiTheme.C_GOLD_HI)
	var text_dim := UiTheme.c("text_dim", UiTheme.C_TEXT_DIM)

	if ts == "astrolabe":
		m.overlay_box.add_child(_make_pill("✦ 宿 命 牌 席", accent))
		_title("选 择 你 的 星 盘 席 位", 34, accent_hi)
		_sub("三席星象规则相同，越往深处星压越重、回报越丰。每过一阶段恢复全部本金。", 15, text_dim)
	elif ts == "ukiyo":
		m.overlay_box.add_child(_make_pill("✦ 百 鬼 夜 行 · 择 席", UiTheme.c("dealer", Color("#D93829"))))
		_title("今 夜 入 哪 一 席", 34, accent_hi)
		_sub("三席押注规矩相同，越往后鬼神越凶、赏金越厚。破完一幕回满军资金。", 15, text_dim)
	else:
		_title("今 天 坐 哪 一 桌", 34, accent_hi)
		_sub("三张桌子押注规则一样，越坐越难、收益越高。打完一个阶段回满血量。", 15, text_dim)

	var row := _row(22)
	for i in GameData.MODE_ORDER.size():
		row.add_child(_make_mode_widget(str(GameData.MODE_ORDER[i]), i == 0))
	if Profile.first_time("mode"):
		_tip("新手场输了不丢牌组 —— 拿新牌组来这里是安全的。")


func _make_mode_widget(id: String, first := false) -> Control:
	var prof := GameData.mode(id)
	var ts := str(UiTheme.v("table_style", "salon"))
	var is_easy := (id == str(GameData.MODE_ORDER[0]))
	var is_normal := (id == GameData.MODE_NORMAL)
	var tone := Color("#32D486") if is_easy else (Color("#3D94F0") if is_normal else Color("#F04E45"))
	var chip_col := Color("#169254") if is_easy else (Color("#1E64B8") if is_normal else Color("#C83228"))
	if ts == "astrolabe":
		tone = Color("#52D9A2") if is_easy else (Color("#8C6CE8") if is_normal else Color("#E05246"))
		chip_col = UiTheme.c("chip_1" if is_easy else ("chip_2" if is_normal else "chip_3"), tone)
	elif ts == "ukiyo":
		tone = Color("#4E86C8") if is_easy else (Color("#D9A441") if is_normal else Color("#D93829"))
		chip_col = tone

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(316, 368)
	panel.pivot_offset = Vector2(158, 184)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var fee := int(prof["fee"])
	var affordable := Profile.bank >= fee

	var card_r := 4 if ts == "ukiyo" else (18 if ts == "astrolabe" else 16)
	var style := StyleBoxFlat.new()
	style.bg_color = UiTheme.c("panel_card", Color(0.032, 0.068, 0.055, 0.96))
	var base_border := Color(tone.r, tone.g, tone.b, 0.65) if affordable else Color("#5A3630")
	style.border_color = base_border
	style.set_border_width_all(2)
	style.set_corner_radius_all(card_r)
	style.corner_detail = 16
	style.anti_aliasing = true
	style.set_content_margin_all(18)
	style.shadow_color = Color(0, 0, 0, 0.55)
	style.shadow_size = 12
	style.shadow_offset = Vector2(0, 5)
	panel.add_theme_stylebox_override("panel", style)

	if not affordable:
		panel.modulate = Color(1, 1, 1, 0.56)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vb)

	# 顶部：主题徽章 + 桌名 + 入场费胶囊
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(head)

	var icon := ModeChipIcon.new()
	icon.col = chip_col
	icon.custom_minimum_size = Vector2(36, 36)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(icon)

	var mode_title := str(prof["name"])
	if ts == "astrolabe":
		mode_title = "星尘试炼" if is_easy else ("宿命正席" if is_normal else "深渊赌约")
	elif ts == "ukiyo":
		mode_title = "壱番席・初夜" if is_easy else ("弐番席・百鬼" if is_normal else "参番席・修罗")

	var name_label := Label.new()
	name_label.text = mode_title
	name_label.add_theme_font_override("font", UiTheme.make_font(true))
	name_label.add_theme_font_size_override("font_size", 21)
	name_label.add_theme_color_override("font_color", UiTheme.c("text", UiTheme.C_TEXT))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(name_label)

	var fee_pill := PanelContainer.new()
	fee_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fee_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fee_col := UiTheme.c("safe", Color("#56F09D")) if fee == 0 else (UiTheme.c("accent_hi", UiTheme.C_GOLD_HI) if affordable else Color("#FF8A7A"))
	var pill_r := 3 if ts == "ukiyo" else 99
	var fp_sb := UiTheme.make_box(Color(fee_col.r, fee_col.g, fee_col.b, 0.14), Color(fee_col.r, fee_col.g, fee_col.b, 0.45), pill_r, 1)
	fp_sb.content_margin_left = 10.0
	fp_sb.content_margin_right = 10.0
	fp_sb.content_margin_top = 4.0
	fp_sb.content_margin_bottom = 4.0
	fee_pill.add_theme_stylebox_override("panel", fp_sb)
	var fee_label := Label.new()
	fee_label.text = "免费" if fee == 0 else ("%d 金" % fee if affordable else "差 %d 金" % (fee - Profile.bank))
	fee_label.add_theme_font_size_override("font_size", 12)
	fee_label.add_theme_color_override("font_color", fee_col)
	fee_pill.add_child(fee_label)
	head.add_child(fee_pill)

	# 分割细线
	var rule := ColorRect.new()
	rule.color = Color(tone.r, tone.g, tone.b, 0.30)
	rule.custom_minimum_size = Vector2(0, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(rule)

	# 2x2 核心数据仪表格
	var stats := GridContainer.new()
	stats.columns = 2
	stats.add_theme_constant_override("h_separation", 8)
	stats.add_theme_constant_override("v_separation", 8)
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(stats)

	var cell_r := 3 if ts == "ukiyo" else 8
	var cell_bg := UiTheme.c("panel_deep", Color(0.02, 0.04, 0.035, 0.85))
	var cell_bd := UiTheme.c("panel_edge", Color(0.14, 0.25, 0.20, 0.70))
	var cells := [
		["收益倍率", "×%.1f" % float(prof["gold_mult"]), UiTheme.c("accent_hi", UiTheme.C_GOLD_HI)],
		["起始军资金" if ts == "ukiyo" else "起始本金", "%d" % GameData.mode_hp(id), UiTheme.c("text", UiTheme.C_TEXT)],
		["每阶段场次", "%d 场" % GameData.mode_stages(id), UiTheme.c("text", UiTheme.C_TEXT)],
		["开局御守" if ts == "ukiyo" else "开局天赋", "%d 个" % int(prof["augments"]), tone.lightened(0.2)],
	]
	for cell in cells:
		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bsb := UiTheme.make_box(cell_bg, Color(cell_bd.r, cell_bd.g, cell_bd.b, 0.72), cell_r, 1)
		bsb.content_margin_left = 10.0
		bsb.content_margin_right = 10.0
		bsb.content_margin_top = 6.0
		bsb.content_margin_bottom = 6.0
		box.add_theme_stylebox_override("panel", bsb)
		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 1)
		cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(cvb)
		var k := Label.new()
		k.text = str(cell[0])
		k.add_theme_font_size_override("font_size", 11)
		k.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
		cvb.add_child(k)
		var v := Label.new()
		v.text = str(cell[1])
		v.add_theme_font_override("font", UiTheme.make_font(true))
		v.add_theme_font_size_override("font_size", 17)
		v.add_theme_color_override("font_color", cell[2])
		cvb.add_child(v)
		stats.add_child(box)

	# 战败规则条（安全绿 / 警告红）
	var loses_deck := GameData.mode_loses_deck(id)
	var risk_col := Color("#F05248") if loses_deck else Color("#32D486")
	var risk_box := PanelContainer.new()
	risk_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rsb := UiTheme.make_box(Color(risk_col.r, risk_col.g, risk_col.b, 0.10), Color(risk_col.r, risk_col.g, risk_col.b, 0.35), cell_r, 1)
	rsb.content_margin_left = 10.0
	rsb.content_margin_right = 10.0
	rsb.content_margin_top = 6.0
	rsb.content_margin_bottom = 6.0
	risk_box.add_theme_stylebox_override("panel", rsb)
	var risk_lbl := Label.new()
	risk_lbl.text = "⚠ 战败代价：牌组一起没" if loses_deck else "✓ 战败保护：只丢战利品，牌组保留"
	risk_lbl.add_theme_font_size_override("font_size", 12)
	risk_lbl.add_theme_color_override("font_color", risk_col.lightened(0.18))
	risk_box.add_child(risk_lbl)
	vb.add_child(risk_box)

	var desc_label := Label.new()
	desc_label.text = str(prof["desc"])
	desc_label.add_theme_font_size_override("font_size", 12)
	desc_label.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_label.custom_minimum_size = Vector2(276, 0)
	desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(desc_label)

	# 底部入座行动栏（随主题切换圆角/造型）
	var cta := PanelContainer.new()
	cta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cta_r := 4 if ts == "ukiyo" else (999 if ts == "astrolabe" else 8)
	var cta_col := Color(tone.r, tone.g, tone.b, 0.24) if affordable else Color(0.15, 0.12, 0.12, 0.45)
	if ts == "ukiyo" and affordable:
		cta_col = Color(0.72, 0.14, 0.10, 0.82)
	var cta_bd := Color(tone.r, tone.g, tone.b, 0.55) if affordable else Color("#442A26")
	if ts == "ukiyo" and affordable:
		cta_bd = UiTheme.c("accent_hi", Color("#FFEAC2"))
	elif ts == "astrolabe" and affordable:
		cta_bd = UiTheme.c("accent", Color("#E3C98F"))
	var cta_sb := UiTheme.make_box(cta_col, cta_bd, cta_r, 1)
	cta_sb.content_margin_top = 6.0
	cta_sb.content_margin_bottom = 6.0
	cta.add_theme_stylebox_override("panel", cta_sb)
	var cta_lbl := Label.new()
	var cta_txt := "入 席 开 局" if ts == "ukiyo" else ("踏 入 星 盘" if ts == "astrolabe" else "点击入座开局")
	cta_lbl.text = cta_txt if affordable else "军资金不足" if ts == "ukiyo" else "银行金币不足"
	cta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cta_lbl.add_theme_font_size_override("font_size", 13)
	cta_lbl.add_theme_color_override("font_color", UiTheme.c("accent_hi", UiTheme.C_GOLD_HI) if affordable else Color("#D2685A"))
	cta.add_child(cta_lbl)
	vb.add_child(cta)

	panel.mouse_entered.connect(func() -> void:
		style.border_color = UiTheme.C_GOLD_HI if affordable else base_border
		var tw := panel.create_tween()
		tw.tween_property(panel, "scale", Vector2(1.03, 1.03), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT))
	panel.mouse_exited.connect(func() -> void:
		style.border_color = base_border
		var tw := panel.create_tween()
		tw.tween_property(panel, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT))
	panel.gui_input.connect(_on_widget_gui_input.bind(m._on_mode_picked.bind(id)))
	_make_focusable(panel, style, first, base_border)
	return panel


func _make_pill(text: String, col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiTheme.make_box(Color(col.r, col.g, col.b, 0.14), Color(col.r, col.g, col.b, 0.48), 99, 1)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	p.add_theme_stylebox_override("panel", sb)
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", col.lightened(0.20))
	p.add_child(lbl)
	return p


func _make_modal_card(min_w := 560.0, border_col := Color(0.87, 0.71, 0.35, 0.55)) -> Array:
	var panel := PanelContainer.new()
	var sb := UiTheme.make_box(Color(0.030, 0.064, 0.052, 0.96), border_col, 18, 2)
	sb.content_margin_left = 30.0
	sb.content_margin_right = 30.0
	sb.content_margin_top = 24.0
	sb.content_margin_bottom = 24.0
	sb.shadow_color = Color(0, 0, 0, 0.65)
	sb.shadow_size = 24
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(min_w, 0)
	m.overlay_box.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vb)
	return [panel, vb]


func _style_action_btn(b: Button, kind := "gold") -> void:
	b.add_theme_font_override("font", UiTheme.make_font(true))
	if kind == "primary":
		var norm := UiTheme.make_box(Color("#C53429"), Color("#F7E2A4"), 11, 2)
		norm.shadow_color = Color("#52100B")
		norm.shadow_offset = Vector2(0, 4)
		var hov := UiTheme.make_box(Color("#DB4236"), Color("#FFF4CC"), 11, 2)
		hov.shadow_color = Color("#52100B")
		hov.shadow_offset = Vector2(0, 4)
		var prs := UiTheme.make_box(Color("#962219"), Color("#F7E2A4"), 11, 2)
		prs.shadow_color = Color("#52100B")
		prs.shadow_offset = Vector2(0, 2)
		b.add_theme_stylebox_override("normal", norm)
		b.add_theme_stylebox_override("hover", hov)
		b.add_theme_stylebox_override("pressed", prs)
		b.add_theme_color_override("font_color", Color("#FFF8E8"))
	elif kind == "gold":
		var norm := UiTheme.make_box(Color("#3A2B12"), UiTheme.C_GOLD, 11, 2)
		norm.shadow_color = Color("#1F1508")
		norm.shadow_offset = Vector2(0, 3)
		var hov := UiTheme.make_box(Color("#543E19"), UiTheme.C_GOLD_HI, 11, 2)
		hov.shadow_color = Color("#1F1508")
		hov.shadow_offset = Vector2(0, 3)
		b.add_theme_stylebox_override("normal", norm)
		b.add_theme_stylebox_override("hover", hov)
		b.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	else:
		b.add_theme_stylebox_override("normal", UiTheme.make_box(Color(0.05, 0.09, 0.07, 0.90), UiTheme.C_PANEL_EDGE, 10, 1))
		b.add_theme_stylebox_override("hover", UiTheme.make_box(Color(0.09, 0.16, 0.13, 0.95), UiTheme.C_GOLD_DIM, 10, 1))
		b.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)


# ------------------------------------------------------------
#  起始牌组选择
# ------------------------------------------------------------
func show_deck_select() -> void:
	_begin()
	_title("选 择 你 的 牌 组", 32, UiTheme.C_GOLD_HI)
	_sub("第一次进赌场，挑一套趁手的流派。之后可以在主页「卡组」里随时调整。",
		15, UiTheme.C_TEXT_DIM)

	var row := _row(22)
	var pool: Array = GameData.STARTER_DECKS.duplicate()
	pool.shuffle()
	m.starter_choices = pool.slice(0, 3)
	for i in m.starter_choices.size():
		row.add_child(_make_deck_widget(m.starter_choices[i], i))


func deck_summary(cards: Array) -> String:
	var counts := {}
	for c in cards:
		var id := GameData.card_id(c)
		counts[id] = int(counts.get(id, 0)) + 1
	var parts: Array[String] = []
	for id in counts:
		parts.append("%d %s" % [counts[id], GameData.card_name(id)])
	return " · ".join(parts)


func _make_deck_widget(deck: Dictionary, index: int) -> Control:
	var cards_arr: Array = deck.get("cards", [])
	var rep_id := GameData.card_id(cards_arr[0]) if cards_arr.size() > 0 else "press"
	var rep_card := GameData.make_card(rep_id, 1, "")
	var tone := UiTheme.archetype_color(GameData.card_tags(rep_card))

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(304, 348)
	panel.pivot_offset = Vector2(152, 174)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var base_border := Color(tone.r, tone.g, tone.b, 0.58)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.032, 0.068, 0.055, 0.96)
	style.border_color = base_border
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	style.corner_detail = 16
	style.anti_aliasing = true
	style.set_content_margin_all(18)
	style.shadow_color = Color(0, 0, 0, 0.55)
	style.shadow_size = 12
	style.shadow_offset = Vector2(0, 5)
	panel.add_theme_stylebox_override("panel", style)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vb)

	# 顶部：微缩代表卡 + 卡组名与简介
	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 12)
	top_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top_hb)

	var mini_card: Control = m.cards.make_card(rep_card, Callable(), Callable(), 0.42)
	mini_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hb.add_child(mini_card)

	var title_vb := VBoxContainer.new()
	title_vb.add_theme_constant_override("separation", 4)
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hb.add_child(title_vb)

	var name_label := Label.new()
	name_label.text = str(deck["name"])
	name_label.add_theme_font_override("font", UiTheme.make_font(true))
	name_label.add_theme_font_size_override("font_size", 20)
	name_label.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_vb.add_child(name_label)

	var desc_label := Label.new()
	desc_label.text = str(deck["desc"])
	desc_label.add_theme_font_size_override("font_size", 13)
	desc_label.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_vb.add_child(desc_label)

	if deck.has("lesson"):
		var lesson_box := PanelContainer.new()
		lesson_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lb_sb := UiTheme.make_box(Color(tone.r, tone.g, tone.b, 0.12), Color(tone.r, tone.g, tone.b, 0.35), 8, 1)
		lb_sb.content_margin_left = 10.0
		lb_sb.content_margin_right = 10.0
		lb_sb.content_margin_top = 6.0
		lb_sb.content_margin_bottom = 6.0
		lesson_box.add_theme_stylebox_override("panel", lb_sb)
		var lesson := Label.new()
		lesson.text = "✦ 这套教你：" + str(deck["lesson"])
		lesson.add_theme_font_size_override("font_size", 12)
		lesson.add_theme_color_override("font_color", tone.lightened(0.24))
		lesson.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lesson_box.add_child(lesson)
		vb.add_child(lesson_box)

	# 构成清单暗框
	var comp_box := PanelContainer.new()
	comp_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	comp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cb_sb := UiTheme.make_box(Color(0.018, 0.040, 0.032, 0.85), Color(0.14, 0.25, 0.20, 0.70), 10, 1)
	cb_sb.content_margin_left = 10.0
	cb_sb.content_margin_right = 10.0
	cb_sb.content_margin_top = 8.0
	cb_sb.content_margin_bottom = 8.0
	comp_box.add_theme_stylebox_override("panel", cb_sb)
	var cards_label := Label.new()
	cards_label.text = deck_summary(cards_arr)
	cards_label.add_theme_font_size_override("font_size", 13)
	cards_label.add_theme_color_override("font_color", UiTheme.C_TEXT)
	cards_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cards_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	comp_box.add_child(cards_label)
	vb.add_child(comp_box)

	var cta := PanelContainer.new()
	cta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cta_sb := UiTheme.make_box(Color(tone.r, tone.g, tone.b, 0.20), Color(tone.r, tone.g, tone.b, 0.45), 8, 1)
	cta_sb.content_margin_top = 6.0
	cta_sb.content_margin_bottom = 6.0
	cta.add_theme_stylebox_override("panel", cta_sb)
	var cta_lbl := Label.new()
	cta_lbl.text = "点击选用此牌组"
	cta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cta_lbl.add_theme_font_size_override("font_size", 13)
	cta_lbl.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	cta.add_child(cta_lbl)
	vb.add_child(cta)

	panel.mouse_entered.connect(func() -> void:
		style.border_color = UiTheme.C_GOLD_HI
		var tw := panel.create_tween()
		tw.tween_property(panel, "scale", Vector2(1.03, 1.03), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT))
	panel.mouse_exited.connect(func() -> void:
		style.border_color = base_border
		var tw := panel.create_tween()
		tw.tween_property(panel, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT))
	panel.gui_input.connect(_on_widget_gui_input.bind(m._on_deck_selected.bind(index)))
	_make_focusable(panel, style, index == 0, base_border)
	return panel


func _on_deck_hover(style: StyleBoxFlat, hovered: bool) -> void:
	style.border_color = UiTheme.C_GOLD if hovered else UiTheme.C_GOLD_DIM


func _on_widget_gui_input(event: InputEvent, on_click: Callable) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		on_click.call_deferred()
		return
	# 手柄/键盘：卡片拿到焦点时，确认键等价于点它一下。
	# 没有这一条，模式和牌组这些「卡片」就只能用鼠标选，手柄一进面板就卡死。
	if event.is_action_pressed("ui_accept"):
		on_click.call_deferred()


# 让一张卡片进手柄的焦点链。
#   focus_mode = FOCUS_ALL   —— 否则方向键跳过它（Label/PanelContainer 默认 NONE）
#   focus_entered 复用悬停那套金边 —— 玩家得看得见「现在选的是哪一张」
#   first = true 时自动抓焦 —— 面板打开时没有焦点起点，方向键就是「没反应」
func _make_focusable(panel: Control, style: StyleBoxFlat, first := false,
		base_border: Color = Color.TRANSPARENT) -> void:
	var base: Color = base_border if base_border.a > 0.0 else style.border_color
	var base_w := style.border_width_left
	var base_shadow_col := style.shadow_color
	var base_shadow_sz := style.shadow_size
	panel.focus_mode = Control.FOCUS_ALL
	panel.focus_entered.connect(func() -> void:
		style.border_color = Color("#FFE89C")
		style.set_border_width_all(maxi(base_w, 3))
		style.shadow_color = Color(1.0, 0.84, 0.35, 0.60)
		style.shadow_size = maxi(base_shadow_sz, 12)
		panel.pivot_offset = panel.size * 0.5
		panel.scale = Vector2(1.04, 1.04))
	panel.focus_exited.connect(func() -> void:
		style.border_color = base
		style.set_border_width_all(base_w)
		style.shadow_color = base_shadow_col
		style.shadow_size = base_shadow_sz
		panel.scale = Vector2.ONE)
	if first:
		panel.call_deferred("grab_focus")


# ------------------------------------------------------------
#  天赋三选一
# ------------------------------------------------------------
func show_augment_select() -> void:
	var pool: Array = []
	# 把已选列表传进去：同组互斥的天赋（三张押注表）不会再冒出来，
	# 否则玩家拿到第二个时它只会把第一个的整张表盖掉，等于白选。
	for id in GameData.augment_pool(Profile.mode, m.used_augments):
		if not m.used_augments.has(id):
			pool.append(id)

	# 天赋全部拿光了：直接继续，别把玩家卡在一个空列表前
	if pool.is_empty():
		m.overlay.visible = false
		clear()
		m._start_battle()
		return

	_begin()
	var ts_aug := str(UiTheme.v("table_style", "salon"))
	var accent := UiTheme.c("accent", UiTheme.C_GOLD)
	var accent_hi := UiTheme.c("accent_hi", UiTheme.C_GOLD_HI)
	var text_dim := UiTheme.c("text_dim", UiTheme.C_TEXT_DIM)
	var max_aug := GameData.mode_augments(Profile.mode)
	if ts_aug == "astrolabe":
		m.overlay_box.add_child(_make_pill("✦ 星 象 启 示", accent))
		_title("选 择 宿 命 天 赋（%d / %d）" % [m.used_augments.size() + 1, max_aug], 32, accent_hi)
		_sub("改写星盘法则，而非堆叠数值。整局唯有此 %d 次启示。" % max_aug, 15, text_dim)
	elif ts_aug == "ukiyo":
		m.overlay_box.add_child(_make_pill("✦ 百 鬼 御 守", UiTheme.c("dealer", Color("#D93829"))))
		_title("择 一 道 御 守 天 赋（%d / %d）" % [m.used_augments.size() + 1, max_aug], 32, accent_hi)
		_sub("改的是牌桌规矩，不是表面数字。整夜只有这 %d 回机会。" % max_aug, 15, text_dim)
	else:
		_title("选 择 你 的 天 赋（%d / %d）" % [
			m.used_augments.size() + 1, max_aug,
		], 32, accent_hi)
		_sub("改的是规则，不是数值。整局只有这 %d 次机会。" % max_aug, 15, text_dim)

	var row := _row(24)
	# 候选顺序也走局内 RNG：每日挑战里同一天两局，三张卡摆的位置要一样
	m.shuffle_rng(pool)
	for i in pool.slice(0, 3).size():
		var aid := str(pool[i])
		var card: Control = m.cards.make_augment(aid, m._on_augment_clicked.bind(aid))
		row.add_child(card)
		_make_focusable(card, card.get_meta("card_style"), i == 0)


# ------------------------------------------------------------
#  手牌超上限：玩家自己挑要丢的牌
# ------------------------------------------------------------
#  每回合摸牌允许暂时超过 hand_cap，超出的部分由玩家选，不替玩家决定。
func show_hand_discard(hand: Array, over: int, on_confirm: Callable) -> void:
	_begin()
	m.overlay_box.add_child(_make_pill("⚠ 手牌上限调整", Color("#E0B453")))
	_title("手牌超出上限", 30, UiTheme.C_GOLD_HI)
	_sub("这回合多摸了 %d 张。挑 %d 张丢进弃牌堆，剩下的才留在手里。" % [over, over],
		15, UiTheme.C_TEXT_DIM)

	var picked: Array = []
	var row := _row(12)
	var confirm := Button.new()
	for i in hand.size():
		var card: Control = m.cards.make_card(hand[i], Callable(), Callable(), 0.62)
		card.gui_input.connect(_discard_input.bind(i, row, picked, confirm, over))
		row.add_child(card)
		_make_focusable(card, card.get_meta("card_style"), i == 0)

	confirm.text = "丢弃 %d 张" % over
	confirm.disabled = true
	confirm.custom_minimum_size = Vector2(210, 46)
	_style_action_btn(confirm, "primary")
	confirm.pressed.connect(func() -> void: on_confirm.call(picked.duplicate()))
	m.overlay_box.add_child(confirm)


func _discard_input(e: InputEvent, i: int, row: HBoxContainer, picked: Array,
		confirm: Button, over: int) -> void:
	# 鼠标点 / 手柄在焦点卡上按确认 —— 两种都算「选这张」
	var is_click: bool = (e is InputEventMouseButton) \
		and (e as InputEventMouseButton).pressed \
		and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if not (is_click or e.is_action_pressed("ui_accept")):
		return
	if picked.has(i):
		picked.erase(i)
	elif picked.size() < over:
		picked.append(i)
	for j in row.get_child_count():
		var c: Control = row.get_child(j)
		c.modulate = Color(0.55, 0.55, 0.55) if picked.has(j) else Color.WHITE
	confirm.disabled = picked.size() != over
	confirm.text = "丢 弃" if picked.size() == over else "丢弃 %d 张（已选 %d）" % [over, picked.size()]


# ------------------------------------------------------------
#  战利品三选一（Boss 战后）
# ------------------------------------------------------------
func show_loot_select(choices: Array) -> void:
	_begin()
	m.overlay_box.add_child(_make_pill("✦ 战利品 · 凯旋收获", UiTheme.C_GOLD))
	_title("战 利 品", 32, UiTheme.C_GOLD_HI)
	_sub("选一张带进牌组 —— 撤离成功之后，它才真正归你。", 15, UiTheme.C_TEXT_DIM)

	var row := _row(22)
	for i in choices.size():
		var box := Control.new()
		var front: Control = m.cards.make_card(choices[i], m._on_loot_picked.bind(i))
		var back: Control = m.cards.make_card_back()
		box.custom_minimum_size = Vector2(200, 279)
		front.visible = false
		front.scale = Vector2(0.04, 1.0)
		back.pivot_offset = Vector2(100, 139)
		front.pivot_offset = Vector2(100, 139)
		box.add_child(back)
		box.add_child(front)
		row.add_child(box)
		_make_focusable(box, front.get_meta("card_style"), i == 0)
		box.gui_input.connect(_on_widget_gui_input.bind(m._on_loot_picked.bind(i)))

		var tw: Tween = box.create_tween()
		tw.tween_interval(0.16 + 0.13 * float(i))
		tw.tween_property(back, "scale:x", 0.04, 0.08)
		tw.tween_callback(func() -> void:
			back.visible = false
			front.visible = true
		)
		tw.tween_property(front, "scale:x", 1.0, 0.10) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	var skip := Button.new()
	skip.text = "都不要"
	skip.custom_minimum_size = Vector2(150, 42)
	_style_action_btn(skip, "subtle")
	skip.pressed.connect(m._skip_loot)
	m.overlay_box.add_child(skip)


# ------------------------------------------------------------
#  局内插曲
# ------------------------------------------------------------
#  随机奇遇事件：黑金沙龙沉浸式事件卡
# ------------------------------------------------------------
func show_event(ev: Dictionary, loot: Array, on_pick: Callable) -> void:
	_begin()
	var kind := str(ev.get("kind", ""))
	var kind_tag := "✦ 牌桌奇遇 · 交易" if kind == "sell" else (
		"✦ 牌桌奇遇 · 意外之财" if kind == "gold" else (
		"✦ 牌桌奇遇 · 酒馆歇脚" if kind == "heal" else (
		"✦ 牌桌奇遇 · 地下借贷" if kind == "loan" else (
		"✦ 牌桌奇遇 · 筹码补给" if kind == "chips" else (
		"✦ 牌桌奇遇 · 桌下对赌" if kind == "gamble" else (
		"✦ 牌桌奇遇 · 匠人修牌" if kind == "upgrade" else "✦ 牌桌奇遇 · 神秘馈赠"))))))
	var kind_col := Color("#DFB45A") if kind == "sell" or kind == "gold" else (Color("#32D486") if kind == "heal" else Color("#AC66F5"))

	var card_panel := PanelContainer.new()
	var cp_sb := UiTheme.make_box(Color(0.030, 0.064, 0.052, 0.96), Color(0.87, 0.71, 0.35, 0.55), 18, 2)
	cp_sb.content_margin_left = 32.0
	cp_sb.content_margin_right = 32.0
	cp_sb.content_margin_top = 24.0
	cp_sb.content_margin_bottom = 24.0
	cp_sb.shadow_color = Color(0, 0, 0, 0.65)
	cp_sb.shadow_size = 24
	card_panel.add_theme_stylebox_override("panel", cp_sb)
	card_panel.custom_minimum_size = Vector2(580, 0)
	m.overlay_box.add_child(card_panel)

	var ev_vb := VBoxContainer.new()
	ev_vb.add_theme_constant_override("separation", 14)
	ev_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	card_panel.add_child(ev_vb)

	# 顶部奇遇标签胶囊
	var tag_pill := PanelContainer.new()
	tag_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var tp_sb := UiTheme.make_box(Color(kind_col.r, kind_col.g, kind_col.b, 0.14), Color(kind_col.r, kind_col.g, kind_col.b, 0.48), 99, 1)
	tp_sb.content_margin_left = 14.0
	tp_sb.content_margin_right = 14.0
	tp_sb.content_margin_top = 4.0
	tp_sb.content_margin_bottom = 4.0
	tag_pill.add_theme_stylebox_override("panel", tp_sb)
	var tag_lbl := Label.new()
	tag_lbl.text = kind_tag
	tag_lbl.add_theme_font_size_override("font_size", 12)
	tag_lbl.add_theme_color_override("font_color", kind_col.lightened(0.20))
	tag_pill.add_child(tag_lbl)
	ev_vb.add_child(tag_pill)

	# 事件大标题
	var t_lbl := Label.new()
	t_lbl.text = str(ev.get("title", ""))
	t_lbl.add_theme_font_override("font", UiTheme.make_font(true))
	t_lbl.add_theme_font_size_override("font_size", 30)
	t_lbl.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ev_vb.add_child(t_lbl)

	# 引文剧情框
	var quote_box := PanelContainer.new()
	var qb_sb := UiTheme.make_box(Color(0.018, 0.040, 0.032, 0.85), Color(0.14, 0.27, 0.21, 0.70), 12, 1)
	qb_sb.content_margin_left = 20.0
	qb_sb.content_margin_right = 20.0
	qb_sb.content_margin_top = 12.0
	qb_sb.content_margin_bottom = 12.0
	quote_box.add_theme_stylebox_override("panel", qb_sb)
	ev_vb.add_child(quote_box)

	var b_lbl := Label.new()
	b_lbl.text = str(ev.get("body", ""))
	b_lbl.add_theme_font_size_override("font_size", 15)
	b_lbl.add_theme_constant_override("line_spacing", 4)
	b_lbl.add_theme_color_override("font_color", Color(0.88, 0.87, 0.83))
	b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b_lbl.custom_minimum_size = Vector2(480, 0)
	quote_box.add_child(b_lbl)

	# 内容与选项区
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 14)
	act_row.alignment = BoxContainer.ALIGNMENT_CENTER

	match kind:
		"sell":
			var tip_lbl := Label.new()
			tip_lbl.text = "只收你还没带走的那几张　·　牌组里的东西他不碰"
			tip_lbl.add_theme_font_size_override("font_size", 13)
			tip_lbl.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
			tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ev_vb.add_child(tip_lbl)

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 16)
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			ev_vb.add_child(row)

			var sc := 0.84 if loot.size() <= 5 else 0.66
			for i in loot.size():
				var card: Dictionary = loot[i]
				var box := VBoxContainer.new()
				box.add_theme_constant_override("separation", 8)
				box.add_child(m.cards.make_card(card, on_pick.bind("sell", i), Callable(), sc))
				var sell_btn := Button.new()
				sell_btn.text = "卖 %d 金" % GameData.event_sell_price(card)
				sell_btn.custom_minimum_size = Vector2(120, 34)
				sell_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				sell_btn.add_theme_font_override("font", UiTheme.make_font(true))
				sell_btn.add_theme_font_size_override("font_size", 14)
				sell_btn.add_theme_stylebox_override("normal", UiTheme.make_box(Color("#3A2B12"), UiTheme.C_GOLD, 8, 1))
				sell_btn.add_theme_stylebox_override("hover", UiTheme.make_box(Color("#523C18"), UiTheme.C_GOLD_HI, 8, 1))
				sell_btn.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
				sell_btn.pressed.connect(on_pick.bind("sell", i))
				box.add_child(sell_btn)
				row.add_child(box)
		"gold":
			act_row.add_child(_make_event_accept("收下（+%d 金）" % GameData.EVENT_GOLD, on_pick))
		"heal":
			var b := _make_event_accept("喝一杯（-%d 金，回 %d 本金）" % [GameData.EVENT_HEAL_COST, GameData.EVENT_HEAL], on_pick)
			if m.run_loot < GameData.EVENT_HEAL_COST:
				b.disabled = true
				b.text = "喝一杯（要 %d 金，你只有 %d）" % [GameData.EVENT_HEAL_COST, m.run_loot]
			act_row.add_child(b)
		"augment":
			act_row.add_child(_make_event_accept("收下馈赠", on_pick))
		"loan":
			act_row.add_child(_make_event_accept("借下（+120金 / 下场暗注+2筹码）", on_pick))
		"chips":
			act_row.add_child(_make_event_accept("收下（下场开局 +3 筹码）", on_pick))
		"gamble":
			var gb := _make_event_accept("压上 20 本金（+80金，下场暗注）", on_pick)
			if m.run_hp <= 20:
				gb.disabled = true
				gb.text = "本金不足（需 > 20）"
			act_row.add_child(gb)
		"upgrade":
			act_row.add_child(_make_event_accept("修一张牌（随机 1 张 +1 级）", on_pick))

	var no := Button.new()
	no.text = "算了"
	no.custom_minimum_size = Vector2(130, 44)
	no.add_theme_stylebox_override("normal", UiTheme.make_box(Color(0.05, 0.09, 0.07, 0.90), UiTheme.C_PANEL_EDGE, 10, 1))
	no.add_theme_stylebox_override("hover", UiTheme.make_box(Color(0.09, 0.16, 0.13, 0.95), UiTheme.C_GOLD_DIM, 10, 1))
	no.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	no.pressed.connect(on_pick.bind("no", -1))
	act_row.add_child(no)
	ev_vb.add_child(act_row)


func _make_event_accept(text: String, on_pick: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(240, 44)
	b.add_theme_font_override("font", UiTheme.make_font(true))
	b.add_theme_font_size_override("font_size", 15)
	var norm := UiTheme.make_box(Color("#3A2B12"), UiTheme.C_GOLD, 10, 2)
	norm.shadow_color = Color("#1F1508")
	norm.shadow_offset = Vector2(0, 3)
	var hov := UiTheme.make_box(Color("#543E19"), UiTheme.C_GOLD_HI, 10, 2)
	hov.shadow_color = Color("#1F1508")
	hov.shadow_offset = Vector2(0, 3)
	b.add_theme_stylebox_override("normal", norm)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	b.pressed.connect(on_pick.bind("accept", -1))
	return b


# ------------------------------------------------------------
#  破产
# ------------------------------------------------------------
func show_tutorial_done(won: bool, gold: int) -> void:
	_begin()
	var card := _make_modal_card(580.0, Color("#32D486") if won else UiTheme.C_GOLD_DIM)
	var vb: VBoxContainer = card[1]
	vb.add_child(_make_pill("✓ 教学完成" if won else "教学结业", Color("#32D486") if won else UiTheme.C_GOLD))

	var t_lbl := Label.new()
	t_lbl.text = "教 学 结 束"
	t_lbl.add_theme_font_override("font", UiTheme.make_font(true))
	t_lbl.add_theme_font_size_override("font_size", 32)
	t_lbl.add_theme_color_override("font_color", UiTheme.C_GOLD_HI if won else UiTheme.C_TEXT)
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t_lbl)

	var body := ""
	if won:
		body = "你走完了一整个回合：押注 → 出牌 → 骰子 → 倍率 → 收手 → 庄家回手。\n正式局里就是这个循环，只是押注可以换档、牌会越买越多。"
	else:
		body = "你中途退出了。规则不用背 —— 真打的时候，每张卡面写的都是当前押注下的真数字。"
	if gold > 0:
		body += "\n\n第一次通过，送你 %d 金币，已经进银行。" % gold
	else:
		body += "\n\n金币这次没有（教程奖励只能领一次）。"

	var b_lbl := Label.new()
	b_lbl.text = body
	b_lbl.add_theme_font_size_override("font_size", 15)
	b_lbl.add_theme_color_override("font_color", UiTheme.C_TEXT)
	b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(b_lbl)

	var tip_box := PanelContainer.new()
	var tb_sb := UiTheme.make_box(Color(0.87, 0.71, 0.35, 0.10), Color(0.87, 0.71, 0.35, 0.32), 10, 1)
	tb_sb.set_content_margin_all(12)
	tip_box.add_theme_stylebox_override("panel", tb_sb)
	var tip_lbl := Label.new()
	tip_lbl.text = "记住一件事就够了：倍率是乘出来的。\n压注 +1 之后，加倍是把当前的倍率乘 2 —— 1 → 2 → 4，不是加两次。"
	tip_lbl.add_theme_font_size_override("font_size", 14)
	tip_lbl.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_box.add_child(tip_lbl)
	vb.add_child(tip_box)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(row)

	var real := Button.new()
	real.text = "真的打一局"
	real.custom_minimum_size = Vector2(190, 50)
	_style_action_btn(real, "primary")
	real.pressed.connect(m._restart)
	row.add_child(real)
	real.call_deferred("grab_focus")

	var home := Button.new()
	home.text = "回到主页"
	home.custom_minimum_size = Vector2(160, 50)
	_style_action_btn(home, "subtle")
	home.pressed.connect(m._go_home)
	row.add_child(home)


func show_game_over() -> void:
	_begin()
	var card := _make_modal_card(580.0, Color("#D2685A"))
	var vb: VBoxContainer = card[1]
	vb.add_child(_make_pill("⚠ 破产清算", Color("#F05248")))

	var t_lbl := Label.new()
	t_lbl.text = "你 破 产 了"
	t_lbl.add_theme_font_override("font", UiTheme.make_font(true))
	t_lbl.add_theme_font_size_override("font_size", 34)
	t_lbl.add_theme_color_override("font_color", Color("#FF9B93"))
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t_lbl)

	var summary := ""
	if GameData.mode_loses_deck(Profile.mode):
		if m.run_augments.has("policy"):
			summary = "本金 %d、桌面上的 %d 金币和 %d 张战利品，全部输光。\n「保单」生效 —— 带进来的这副牌组还在，也没进当铺。\n银行里的 %d 还在。" % [
				m.run_hp, m.run_loot, m.run_loot_cards.size(), Profile.bank,
			]
		else:
			summary = "本金 %d、桌面上的 %d 金币和 %d 张战利品，全部输光。\n带进来的这副牌组进了当铺 —— 下一局起可以按身价的 60%% 赎回来。\n银行里的 %d 还在。" % [
				m.run_hp, m.run_loot, m.run_loot_cards.size(), Profile.bank,
			]
	else:
		summary = "本金 %d、桌面上的 %d 金币和 %d 张战利品，全部输光。\n但这是新手场 —— 带进来的这副牌组还在。\n银行里的 %d 也还在。" % [
			m.run_hp, m.run_loot, m.run_loot_cards.size(), Profile.bank,
		]

	var info_box := PanelContainer.new()
	var ib_sb := UiTheme.make_box(Color(0.018, 0.040, 0.032, 0.85), Color(0.28, 0.14, 0.14, 0.70), 12, 1)
	ib_sb.set_content_margin_all(14)
	info_box.add_theme_stylebox_override("panel", ib_sb)
	var b_lbl := Label.new()
	b_lbl.text = summary
	b_lbl.add_theme_font_size_override("font_size", 15)
	b_lbl.add_theme_color_override("font_color", UiTheme.C_TEXT)
	b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_box.add_child(b_lbl)
	vb.add_child(info_box)

	m.run_loot = 0
	var score_lbl := Label.new()
	score_lbl.text = "最高分 %d　｜　本局止步于第 %d 阶段" % [Profile.best_score, m.stage_index + 1]
	score_lbl.add_theme_font_size_override("font_size", 17)
	score_lbl.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(score_lbl)

	if Profile.first_time("bankrupt"):
		if GameData.mode_loses_deck(Profile.mode):
			_tip("牌组进了当铺，不是没了 —— 下一局之后可以到主页的「当铺」里赎回来。")
		else:
			_tip("新手场输了不上税：牌组还在，只是这一局的钱和卡白打了。")
	add_end_buttons("重新开始", false, true, vb)


# ------------------------------------------------------------
#  撤离点
# ------------------------------------------------------------
func show_extract() -> void:
	_begin()
	var card := _make_modal_card(580.0, UiTheme.C_GOLD)
	var vb: VBoxContainer = card[1]
	vb.add_child(_make_pill("✦ 阶段凯旋 · 撤离抉择", UiTheme.C_GOLD))

	var starts_new_stage: bool = m.fight_index >= m.stage_fights.size()
	var next_hint := "继续 → 阶段 %d" % (m.stage_index + 2) if starts_new_stage else "继续 → 下一场"
	var kind: String = GameData.boss_kind(Profile.mode, m.stage_index, m.fight_index - 1)
	var beat := "大 Boss" if kind == "bigboss" else ("小 Boss" if kind == "miniboss" else "本阶段全部 %d 场" % m.stage_fights.size())

	var t_lbl := Label.new()
	t_lbl.text = "撤 离 点"
	t_lbl.add_theme_font_override("font", UiTheme.make_font(true))
	t_lbl.add_theme_font_size_override("font_size", 32)
	t_lbl.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "你打过了%s。带着筹码离场，还是再赌下去？" % beat
	sub_lbl.add_theme_font_size_override("font_size", 15)
	sub_lbl.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub_lbl)

	# 战利金大字仪表格
	var loot_box := PanelContainer.new()
	var lb_sb := UiTheme.make_box(Color(0.018, 0.042, 0.034, 0.90), Color(0.87, 0.71, 0.35, 0.36), 12, 1)
	lb_sb.set_content_margin_all(14)
	loot_box.add_theme_stylebox_override("panel", lb_sb)
	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 4)
	loot_box.add_child(lvb)
	var gold_big := Label.new()
	gold_big.text = "桌上战利金 +%d　｜　银行已有 %d" % [m.run_loot, Profile.bank]
	gold_big.add_theme_font_override("font", UiTheme.make_font(true))
	gold_big.add_theme_font_size_override("font_size", 20)
	gold_big.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	gold_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lvb.add_child(gold_big)
	var note_lbl := Label.new()
	note_lbl.text = extract_note()
	note_lbl.add_theme_font_size_override("font_size", 13)
	note_lbl.add_theme_color_override("font_color", Color("#72E8A6"))
	note_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lvb.add_child(note_lbl)
	vb.add_child(loot_box)

	if m.daily:
		var d_lbl := Label.new()
		d_lbl.text = "每日挑战 · %s　同一天所有人、同一副牌序。" % m.daily_day
		d_lbl.add_theme_font_size_override("font_size", 13)
		d_lbl.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
		d_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(d_lbl)

	if Profile.first_time("extract"):
		_tip("离场 = 拿走桌上的钱。继续 = 再赌一个阶段，输了全没。")

	# ---- 局内整备：保险箱 / 战利品上桌 / 地下黑市 ----
	var prep_row := HBoxContainer.new()
	prep_row.add_theme_constant_override("separation", 8)
	prep_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(prep_row)

	var safe_gold := Button.new()
	var half_g: int = m.run_loot / 2
	var half_fee := GameData.safebox_gold_fee(half_g)
	safe_gold.custom_minimum_size = Vector2(150, 36)
	safe_gold.add_theme_font_size_override("font_size", 12)
	if m.safebox_gold_used:
		safe_gold.text = "金币已寄回"
		safe_gold.disabled = true
	elif m.run_loot < 40:
		safe_gold.text = "寄回一半金(需40+)"
		safe_gold.disabled = true
	else:
		safe_gold.text = "寄回%d金(费%d)" % [half_g - half_fee, half_fee]
		safe_gold.pressed.connect(func() -> void:
			if m.safebox_send_half_gold():
				show_extract())
	prep_row.add_child(safe_gold)

	var safe_card := Button.new()
	safe_card.custom_minimum_size = Vector2(130, 36)
	safe_card.add_theme_font_size_override("font_size", 12)
	safe_card.text = "寄回战利品(%d)" % m.run_loot_cards.size()
	safe_card.disabled = m.run_loot_cards.is_empty()
	safe_card.pressed.connect(show_safebox_card_picker)
	prep_row.add_child(safe_card)

	var swap_btn := Button.new()
	swap_btn.custom_minimum_size = Vector2(120, 36)
	swap_btn.add_theme_font_size_override("font_size", 12)
	swap_btn.text = "战利品上桌"
	swap_btn.disabled = m.run_loot_cards.is_empty()
	swap_btn.pressed.connect(show_loot_swap_picker)
	prep_row.add_child(swap_btn)

	var bm_btn := Button.new()
	bm_btn.custom_minimum_size = Vector2(110, 36)
	bm_btn.add_theme_font_size_override("font_size", 12)
	bm_btn.text = "地下黑市"
	bm_btn.pressed.connect(show_blackmarket)
	prep_row.add_child(bm_btn)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(row)

	var leave := Button.new()
	leave.text = "收手离场（带走 %d）" % m.run_loot
	leave.custom_minimum_size = Vector2(210, 52)
	_style_action_btn(leave, "primary")
	leave.pressed.connect(m._do_extract)
	row.add_child(leave)
	leave.call_deferred("grab_focus")

	var push := Button.new()
	push.text = next_hint
	push.custom_minimum_size = Vector2(168, 52)
	_style_action_btn(push, "gold")
	push.pressed.connect(m._continue_run)
	row.add_child(push)

	var dark_btn := Button.new()
	dark_btn.text = "暗注桌(掉×1.6)"
	dark_btn.custom_minimum_size = Vector2(150, 52)
	dark_btn.tooltip_text = "敌人本金 +20%、伤害 +15%；胜利金币 ×1.6 且保底掉 1 张词条卡。"
	_style_action_btn(dark_btn, "danger")
	dark_btn.pressed.connect(m._continue_dark_run)
	row.add_child(dark_btn)


func extract_note() -> String:
	var starts_new_stage: bool = m.fight_index >= m.stage_fights.size()
	var max_aug := GameData.mode_augments(Profile.mode)
	if not starts_new_stage:
		return "继续：同一阶段的下半场，庄家不会变强。"
	if m.used_augments.size() < max_aug:
		return "继续：进入阶段 %d，先选一个天赋（第 %d / %d 个）。" % [
			m.stage_index + 2, m.used_augments.size() + 1, max_aug,
		]
	return "继续：进入阶段 %d —— 天赋已经拿满 %d 个，往后只会越来越难。" % [
		m.stage_index + 2, max_aug,
	]


# ------------------------------------------------------------
#  离场结算
# ------------------------------------------------------------
func show_extract_summary(carried: int, cards_carried: int = 0, forged: Dictionary = {},
		score: int = 0, is_record: bool = false, streak: int = 0) -> void:
	_begin()
	var card := _make_modal_card(580.0, UiTheme.C_GOLD_HI)
	var vb: VBoxContainer = card[1]
	vb.add_child(_make_pill("✦ 撤离成功 · 今日通关" if m.daily else "✦ 撤离成功 · 战果结算", UiTheme.C_GOLD))

	var t_lbl := Label.new()
	t_lbl.text = "你收手了" + (" · 今日通关" if m.daily else "")
	t_lbl.add_theme_font_override("font", UiTheme.make_font(true))
	t_lbl.add_theme_font_size_override("font_size", 30)
	t_lbl.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t_lbl)

	var gold := Label.new()
	gold.text = "+0"
	gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gold.add_theme_font_override("font", UiTheme.make_font(true))
	gold.add_theme_font_size_override("font_size", 56)
	gold.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	gold.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	gold.add_theme_constant_override("shadow_offset_y", 3)
	vb.add_child(gold)
	var tw_gold: Tween = gold.create_tween()
	tw_gold.tween_method(func(v: float) -> void: gold.text = "+%d" % int(round(v)),
		0.0, float(carried), 0.70).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_gold.tween_callback(func() -> void: m.juice.kick(gold, 1.10, 0.18))

	var body := "带出 %d 金币，全部进了银行。" % carried
	if cards_carried > 0:
		body += "\n%d 张战利品卡已加入收藏。" % cards_carried
	if not forged.is_empty():
		body += "\n「锻炉」把「%s」永久升到了 Lv%d。" % [
			GameData.card_name(forged), GameData.card_lv(forged)]
	if m.daily:
		body += "\n每日挑战免入场费　｜　银行现有 %d" % Profile.bank
	else:
		var fee := GameData.mode_fee(Profile.mode)
		if fee > 0:
			body += "\n本次入场费 -%d　｜　银行现有 %d" % [fee, Profile.bank]
		else:
			body += "\n免入场费　｜　银行现有 %d" % Profile.bank

	var info_box := PanelContainer.new()
	var ib_sb := UiTheme.make_box(Color(0.018, 0.040, 0.032, 0.85), Color(0.14, 0.27, 0.21, 0.70), 12, 1)
	ib_sb.set_content_margin_all(12)
	info_box.add_theme_stylebox_override("panel", ib_sb)
	var b_lbl := Label.new()
	b_lbl.text = body
	b_lbl.add_theme_font_size_override("font_size", 15)
	b_lbl.add_theme_color_override("font_color", UiTheme.C_TEXT)
	b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_box.add_child(b_lbl)
	vb.add_child(info_box)

	if Profile.first_time("extract_done"):
		_tip("这 %d 金币进了银行 —— 下次开局前能去「卡店」买卡。" % carried)

	var score_line := "本局得分 %d" % score
	if is_record:
		score_line += "　　★ 新纪录 ★"
	else:
		score_line += "　　最高 %d" % Profile.best_score
	var s_lbl := Label.new()
	s_lbl.text = score_line
	s_lbl.add_theme_font_override("font", UiTheme.make_font(true))
	s_lbl.add_theme_font_size_override("font_size", 24)
	s_lbl.add_theme_color_override("font_color", UiTheme.C_GOLD_HI if is_record else UiTheme.C_GOLD)
	s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(s_lbl)
	if streak >= 2:
		var st_lbl := Label.new()
		st_lbl.text = "连胜 %d 局 —— 连赢下去的局分数更高" % streak
		st_lbl.add_theme_font_size_override("font_size", 14)
		st_lbl.add_theme_color_override("font_color", Color("#72E8A6"))
		st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(st_lbl)

	add_end_buttons("再赌一局", m.run_augments.has("continue_run"), true, vb)


# ------------------------------------------------------------
#  本局牌组 / 还没带出的战利品（战斗里右边那个小按钮）
# ------------------------------------------------------------
const THUMB_SC := 0.40


func show_run_deck(deck: Array, loot: Array, gold: int, hp: int) -> void:
	_begin()
	_title("本 局 战 况", 30, UiTheme.C_GOLD_HI)

	var hand: Array = []
	var draw: Array = []
	var disc: Array = []
	if m.combat != null:
		hand = m.combat.player.hand
		draw = m.combat.player.draw_pile
		disc = m.combat.player.discard_pile

	# 顶部 3 格黑金数据仪表格
	var stat_row := _row(12)
	for pair in [
		["当前本金", "%d" % hp, UiTheme.C_TEXT],
		["桌上战利金", "+%d" % gold, UiTheme.C_GOLD_HI],
		["牌组总数", "%d 张" % deck.size(), Color("#72E8A6")],
	]:
		var box := PanelContainer.new()
		var sb := UiTheme.make_box(Color(0.03, 0.068, 0.055, 0.92), Color(0.14, 0.27, 0.21, 0.85), 10, 1)
		sb.content_margin_left = 18.0
		sb.content_margin_right = 18.0
		sb.content_margin_top = 6.0
		sb.content_margin_bottom = 6.0
		box.add_theme_stylebox_override("panel", sb)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		box.add_child(hb)
		var k := Label.new()
		k.text = str(pair[0])
		k.add_theme_font_size_override("font_size", 13)
		k.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
		hb.add_child(k)
		var v := Label.new()
		v.text = str(pair[1])
		v.add_theme_font_override("font", UiTheme.make_font(true))
		v.add_theme_font_size_override("font_size", 16)
		v.add_theme_color_override("font_color", pair[2])
		hb.add_child(v)
		stat_row.add_child(box)

	_deck_section("手牌（这回合还能打）", hand)
	_deck_section("抽牌堆（还没抽到）", draw)
	_deck_section("弃牌堆（打出去的）", disc)

	var loot_head := Label.new()
	loot_head.text = "战利品 %d 张（撤离成功才带得走）" % loot.size()
	loot_head.add_theme_font_size_override("font_size", 15)
	loot_head.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	loot_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.overlay_box.add_child(loot_head)

	if loot.size() > 0:
		var lrow := _row(10)
		for c in loot:
			lrow.add_child(m.cards.make_card(
				c, m._show_run_card.bind(c), Callable(), THUMB_SC,
				GameData.desc_at_bet(c, m.selected_bet)))
	else:
		_sub("这一局还没拿到战利品。", 13, UiTheme.C_TEXT_DIM)

	var close := Button.new()
	close.text = "关 闭"
	close.custom_minimum_size = Vector2(160, 44)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_style_action_btn(close, "gold")
	close.pressed.connect(m._close_run_deck)
	m.overlay_box.add_child(close)
	close.call_deferred("grab_focus")


# 一块牌堆：标题 + 一排能点开的小牌。牌数多时最多列 9 张，剩下的写个「+N」。
func _deck_section(title: String, cards: Array) -> void:
	var sec := PanelContainer.new()
	sec.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sb := UiTheme.make_box(Color(0.025, 0.055, 0.044, 0.85), Color(0.12, 0.24, 0.19, 0.70), 12, 1)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	sec.add_theme_stylebox_override("panel", sb)
	m.overlay_box.add_child(sec)

	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 6)
	sec.add_child(svb)

	var head := Label.new()
	head.text = "%s　%d 张" % [title, cards.size()]
	head.add_theme_font_size_override("font_size", 13)
	head.add_theme_color_override("font_color", UiTheme.C_GOLD)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	svb.add_child(head)
	if cards.is_empty():
		var emp := Label.new()
		emp.text = "（空）"
		emp.add_theme_font_size_override("font_size", 12)
		emp.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
		emp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		svb.add_child(emp)
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	svb.add_child(row)
	for i in mini(cards.size(), 9):
		row.add_child(m.cards.make_card(
			cards[i], m._show_run_card.bind(cards[i]), Callable(), THUMB_SC,
			GameData.desc_at_bet(cards[i], m.selected_bet)))
	if cards.size() > 9:
		var more := Label.new()
		more.text = "…还有 %d 张" % (cards.size() - 9)
		more.add_theme_font_size_override("font_size", 12)
		more.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
		more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		svb.add_child(more)


# 牌堆里点开一张牌：大卡面 + 当前押注档位下的描述 + 返回。
# 返回走 m._back_to_run_deck（避免被打开牌组时设的 input_locked 拦住）。
func show_run_card(card: Dictionary) -> void:
	clear()
	_title(GameData.card_name(card), 26, UiTheme.C_GOLD_HI)
	var badge := GameData.card_badge(card)
	if badge != "":
		_sub(badge, 14, Color(0.72, 0.70, 0.62))

	var vh: float = float(m.get_viewport_rect().size.y) if m.get_viewport() != null else 720.0
	var detail_sc := clampf((maxf(vh, 720.0) - 320.0) / 280.0, 1.25, 1.65)
	var row := _row(16)
	row.add_child(m.cards.make_card(card, Callable(), Callable(), detail_sc))

	_sub(GameData.desc_at_bet(card, m.selected_bet), 17, UiTheme.C_TEXT)

	var back := Button.new()
	back.text = "返 回"
	back.custom_minimum_size = Vector2(160, 44)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.add_theme_stylebox_override("normal", UiTheme.make_box(Color(0.06, 0.14, 0.11, 0.95), UiTheme.C_GOLD_DIM, 10, 1))
	back.add_theme_stylebox_override("hover", UiTheme.make_box(Color(0.10, 0.22, 0.17, 0.98), UiTheme.C_GOLD_HI, 10, 1))
	back.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	back.pressed.connect(m._back_to_run_deck)
	m.overlay_box.add_child(back)
	back.call_deferred("grab_focus")


# ------------------------------------------------------------
#  两个收尾按钮
# ------------------------------------------------------------
func add_end_buttons(retry_text: String, with_continue := false, same_mode := true,
		parent: Control = null) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	(parent if parent != null else m.overlay_box).add_child(row)

	var retry := Button.new()
	retry.text = retry_text
	retry.custom_minimum_size = Vector2(180, 50)
	_style_action_btn(retry, "primary")
	retry.pressed.connect(m._restart_same_mode if same_mode else m._restart)
	row.add_child(retry)
	retry.call_deferred("grab_focus")

	var home := Button.new()
	home.text = "回到主页"
	home.custom_minimum_size = Vector2(150, 50)
	_style_action_btn(home, "subtle")
	home.pressed.connect(m._go_home)
	row.add_child(home)

	# 续摊：撤离结算后不回家，在同一阶段立刻再开一局
	if with_continue:
		var again := Button.new()
		again.text = "续 摊"
		again.custom_minimum_size = Vector2(130, 50)
		_style_action_btn(again, "gold")
		again.pressed.connect(m._reopen_stage)
		row.add_child(again)


# ------------------------------------------------------------
#  保险箱寄回战利品 / 战利品上桌 / 地下黑市
# ------------------------------------------------------------
func show_safebox_card_picker() -> void:
	_begin()
	var card := _make_modal_card(760.0, UiTheme.C_GOLD)
	var vb: VBoxContainer = card[1]
	vb.add_child(_make_pill("✦ 保险箱寄回（立即入收藏）", UiTheme.C_GOLD))

	var info := Label.new()
	info.text = "桌上战利金：%d　·　寄回每张卡需付其身价 25%% 的手续费" % m.run_loot
	info.add_theme_font_size_override("font_size", 14)
	info.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(info)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(row)

	for i in m.run_loot_cards.size():
		var idx: int = i
		var c: Dictionary = m.run_loot_cards[idx]
		var fee := GameData.safebox_card_fee(c)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_child(m.cards.make_card(c, func() -> void: pass, Callable(), 0.72, GameData.desc_all_bets(c)))
		var b := Button.new()
		b.text = "寄回（费 %d 金）" % fee
		b.custom_minimum_size = Vector2(140, 34)
		b.disabled = m.run_loot < fee
		b.pressed.connect(func() -> void:
			if m.safebox_send_card(idx):
				show_extract())
		col.add_child(b)
		row.add_child(col)

	var back := Button.new()
	back.text = "返回撤离点"
	back.custom_minimum_size = Vector2(150, 42)
	_style_action_btn(back, "subtle")
	back.pressed.connect(show_extract)
	vb.add_child(back)
	back.call_deferred("grab_focus")


func show_loot_swap_picker(picked_loot: int = -1) -> void:
	_begin()
	var card := _make_modal_card(900.0, UiTheme.C_GOLD)
	var vb: VBoxContainer = card[1]
	if picked_loot < 0:
		vb.add_child(_make_pill("✦ 战利品上桌（第 1 步：选战利品）", UiTheme.C_GOLD))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_child(row)
		for i in m.run_loot_cards.size():
			var idx: int = i
			var c: Dictionary = m.run_loot_cards[idx]
			row.add_child(m.cards.make_card(c, func() -> void:
				show_loot_swap_picker(idx), Callable(), 0.78, GameData.desc_all_bets(c)))
	else:
		vb.add_child(_make_pill("✦ 战利品上桌（第 2 步：选要替换的牌组卡）", UiTheme.C_GOLD))
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		vb.add_child(grid)
		for i in m.run_deck.size():
			var didx: int = i
			var dc: Dictionary = m.run_deck[didx]
			grid.add_child(m.cards.make_card(dc, func() -> void:
				if m.swap_loot_into_deck(picked_loot, didx):
					show_extract(), Callable(), 0.66, GameData.desc_all_bets(dc)))

	var back := Button.new()
	back.text = "返回撤离点"
	back.custom_minimum_size = Vector2(150, 42)
	_style_action_btn(back, "subtle")
	back.pressed.connect(show_extract)
	vb.add_child(back)
	back.call_deferred("grab_focus")


func show_blackmarket(deck_action: String = "") -> void:
	_begin()
	var card := _make_modal_card(820.0, Color("#B56CE8"))
	var vb: VBoxContainer = card[1]
	vb.add_child(_make_pill("✦ 地下黑市 · 仅本局生效", Color("#B56CE8")))

	var status := Label.new()
	status.text = "桌上战利金：%d　｜　当前本金：%d / %d　｜　本局牌组：%d 张" % [
		m.run_loot, m.run_hp, m.run_hp_max, m.run_deck.size()]
	status.add_theme_font_size_override("font_size", 15)
	status.add_theme_color_override("font_color", UiTheme.C_TEXT)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(status)

	if deck_action == "upgrade" or deck_action == "burn":
		var tip := Label.new()
		tip.text = "点击要%s的牌：" % ("临时升星 (+1级，180金)" if deck_action == "upgrade" else "销毁 (160金，整局限1次)")
		tip.add_theme_font_size_override("font_size", 14)
		tip.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
		tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(tip)

		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		vb.add_child(grid)
		for i in m.run_deck.size():
			var idx: int = i
			var dc: Dictionary = m.run_deck[idx]
			grid.add_child(m.cards.make_card(dc, func() -> void:
				var ok: bool = m.blackmarket_upgrade(idx) if deck_action == "upgrade" else m.blackmarket_burn(idx)
				if ok:
					show_blackmarket(), Callable(), 0.65, GameData.desc_all_bets(dc)))
	else:
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 12)
		vb.add_child(grid)

		var b1 := Button.new()
		b1.text = "黑市急救：已用" if m.bm_used.has("heal") else "黑市急救：回血 +40（140 金）"
		b1.custom_minimum_size = Vector2(340, 48)
		b1.disabled = m.bm_used.has("heal") or m.run_loot < 140 or m.run_hp >= m.run_hp_max
		b1.pressed.connect(func() -> void:
			if m.blackmarket_heal():
				show_blackmarket())
		grid.add_child(b1)

		var b2 := Button.new()
		b2.text = "暗筹码：已购" if m.bm_used.has("chips") else "暗筹码：下场 +2 筹码（120 金）"
		b2.custom_minimum_size = Vector2(340, 48)
		b2.disabled = m.bm_used.has("chips") or m.run_loot < 120
		b2.pressed.connect(func() -> void:
			if m.blackmarket_chips():
				show_blackmarket())
		grid.add_child(b2)

		var b3 := Button.new()
		b3.text = "临时锻造：已用" if m.bm_used.has("upgrade") else "临时锻造：1 张卡 +1 级（180 金）"
		b3.custom_minimum_size = Vector2(340, 48)
		b3.disabled = m.bm_used.has("upgrade") or m.run_loot < 180
		b3.pressed.connect(func() -> void: show_blackmarket("upgrade"))
		grid.add_child(b3)

		var b4 := Button.new()
		b4.text = "烧牌精简：本局已达上限" if m.bm_burn_count >= 1 else "烧牌精简：销毁 1 张卡（160 金·限1次）"
		b4.custom_minimum_size = Vector2(340, 48)
		b4.disabled = m.bm_burn_count >= 1 or m.run_loot < 160 or m.run_deck.size() <= 7
		b4.pressed.connect(func() -> void: show_blackmarket("burn"))
		grid.add_child(b4)

	var back := Button.new()
	back.text = "返回撤离点" if deck_action == "" else "返回黑市"
	back.custom_minimum_size = Vector2(160, 42)
	_style_action_btn(back, "subtle")
	back.pressed.connect(func() -> void:
		if deck_action == "":
			show_extract()
		else:
			show_blackmarket())
	vb.add_child(back)
	back.call_deferred("grab_focus")
