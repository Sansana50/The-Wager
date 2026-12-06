extends RefCounted

## 和风花札 · 百鬼夜行（方案 B / 方案 2）战斗主界面布局。
##
## 与「黑金沙龙」「哥特星盘」完全独立，贴合 theme_samples.html 方案 2：
##   - 全屏血月鸟居 + 飘落樱瓣金箔 + 黑漆鎏金外框舞台；
##   - 顶部中央：无框「庄家」名牌 + 细长朱金「命魂」血条 + 庄家手牌；
##   - 左侧竖栏：上方「军资金 / 木札 / 本局收益」漆金框，下方三枚朱红方印押注；
##   - 中央区：玩家花札手牌 + 底部「—— 百 鬼 夜 行 · 押 注 绘 卷 ——」；
##   - 右侧竖栏：上方「役・倍率」朱红漆金框，右下正方形朱印印章「一决 / 胜负」收手按钮。

const UiTheme = preload("res://scripts/ui_theme.gd")
const TableFelt = preload("res://scripts/table_felt.gd")
const GameData = preload("res://scripts/game_data.gd")
const Sfx = preload("res://scripts/sfx.gd")


static func build(m) -> void:
	# ---- 全屏血月鸟居绘卷舞台 ----
	var stage := Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(stage)

	m.table_felt = TableFelt.new()
	m.table_felt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.table_felt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(m.table_felt)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 22)
	m.add_child(margin)
	m.ui_margin = margin

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	var accent := UiTheme.c("accent", Color("#D9A441"))
	var accent_hi := UiTheme.c("accent_hi", Color("#FFEAC2"))
	var text_dim := UiTheme.c("text_dim", Color("#D4BE98"))
	var dealer_col := UiTheme.c("dealer", Color("#D93829"))

	# ============================================================
	#  1. 顶部：左上阶段天赋 + 中央无框庄家 + 右上漆金工具钮
	# ============================================================
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	root.add_child(top_bar)

	var top_left := VBoxContainer.new()
	top_left.custom_minimum_size = Vector2(210, 0)
	top_left.add_theme_constant_override("separation", 6)
	top_bar.add_child(top_left)

	m.header_label = Label.new()
	m.header_label.add_theme_font_override("font", UiTheme.make_font(true))
	m.header_label.add_theme_font_size_override("font_size", 12)
	m.header_label.add_theme_color_override("font_color", text_dim)
	m.header_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top_left.add_child(m.header_label)

	var aug_pill := PanelContainer.new()
	aug_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var aug_sb := UiTheme.make_box(Color(0.85, 0.22, 0.16, 0.20), Color(accent.r, accent.g, accent.b, 0.55), 3, 1)
	aug_sb.content_margin_left = 10.0
	aug_sb.content_margin_right = 10.0
	aug_sb.content_margin_top = 2.0
	aug_sb.content_margin_bottom = 2.0
	aug_pill.add_theme_stylebox_override("panel", aug_sb)
	top_left.add_child(aug_pill)

	m.augment_label = Label.new()
	m.augment_label.add_theme_font_size_override("font_size", 11)
	m.augment_label.add_theme_color_override("font_color", accent_hi)
	m.augment_label.mouse_filter = Control.MOUSE_FILTER_STOP
	aug_pill.add_child(m.augment_label)

	m.loot_label = Label.new()
	m.loot_label.visible = false

	# 顶部中央：庄家牌匾与命魂血条
	m.dealer_area = Control.new()
	m.dealer_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.dealer_area.custom_minimum_size = Vector2(0, 174)
	top_bar.add_child(m.dealer_area)

	var dealer_center := VBoxContainer.new()
	dealer_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dealer_center.alignment = BoxContainer.ALIGNMENT_BEGIN
	dealer_center.add_theme_constant_override("separation", 6)
	m.dealer_area.add_child(dealer_center)

	var dealer_hdr := HBoxContainer.new()
	dealer_hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	dealer_hdr.add_theme_constant_override("separation", 14)
	dealer_center.add_child(dealer_hdr)

	m.dealer_portrait_box = Control.new()
	m.dealer_portrait_box.custom_minimum_size = Vector2(68, 86)
	m.dealer_portrait_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dealer_hdr.add_child(m.dealer_portrait_box)

	var dealer_stat := VBoxContainer.new()
	dealer_stat.alignment = BoxContainer.ALIGNMENT_CENTER
	dealer_stat.add_theme_constant_override("separation", 5)
	dealer_stat.custom_minimum_size = Vector2(340, 0)
	dealer_hdr.add_child(dealer_stat)

	var name_row := HBoxContainer.new()
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	name_row.add_theme_constant_override("separation", 10)
	dealer_stat.add_child(name_row)

	m.dealer_name_label = Label.new()
	m.dealer_name_label.add_theme_font_size_override("font_size", 18)
	m.dealer_name_label.add_theme_color_override("font_color", accent_hi)
	name_row.add_child(m.dealer_name_label)

	m.dealer_info_label = Label.new()
	m.dealer_info_label.add_theme_font_size_override("font_size", 13)
	m.dealer_info_label.add_theme_color_override("font_color", text_dim)
	name_row.add_child(m.dealer_info_label)

	var dealer_armor := _lacquer_bar(Vector2(340, 14), accent)
	m.dealer_bar = dealer_armor["bar"]
	m.dealer_ins_bar = dealer_armor["ins"]
	m.dealer_bar_text = m._style_bar(m.dealer_bar, dealer_col)
	dealer_stat.add_child(dealer_armor["wrap"])

	m.dealer_hand_row = Control.new()
	m.dealer_hand_row.custom_minimum_size = Vector2(0, 96)
	m.dealer_hand_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.dealer_hand_row.resized.connect(m._layout_dealer_hand)
	dealer_center.add_child(m.dealer_hand_row)

	# 右上角：漆金方角工具按钮
	var tools_wrap := VBoxContainer.new()
	tools_wrap.custom_minimum_size = Vector2(210, 0)
	tools_wrap.alignment = BoxContainer.ALIGNMENT_BEGIN
	top_bar.add_child(tools_wrap)

	var tools_row := HBoxContainer.new()
	tools_row.alignment = BoxContainer.ALIGNMENT_END
	tools_row.add_theme_constant_override("separation", 8)
	tools_wrap.add_child(tools_row)

	var tool_sb := UiTheme.make_box(Color(0.08, 0.04, 0.035, 0.86), Color(accent.r, accent.g, accent.b, 0.55), 4, 1)
	tool_sb.content_margin_left = 12.0
	tool_sb.content_margin_right = 12.0

	m.deck_btn = Button.new()
	m.deck_btn.text = "牌组"
	m.deck_btn.tooltip_text = "本局牌组与战利品"
	m.deck_btn.custom_minimum_size = Vector2(72, 34)
	m.deck_btn.add_theme_font_size_override("font_size", 13)
	m.deck_btn.add_theme_stylebox_override("normal", tool_sb)
	m.deck_btn.add_theme_color_override("font_color", accent_hi)
	m.deck_btn.pressed.connect(m._open_run_deck)
	tools_row.add_child(m.deck_btn)

	var gear := Button.new()
	gear.text = "⚙"
	gear.tooltip_text = "设置"
	gear.custom_minimum_size = Vector2(36, 34)
	gear.add_theme_font_size_override("font_size", 17)
	gear.add_theme_stylebox_override("normal", tool_sb)
	gear.add_theme_color_override("font_color", accent_hi)
	gear.pressed.connect(m._open_settings_overlay)
	tools_row.add_child(gear)

	# ---- 日志（保留 RichTextLabel 接口 + 单行轻飘提示） ----
	m.log_box = RichTextLabel.new()
	m.log_box.bbcode_enabled = false
	m.log_box.visible = false
	m.add_child(m.log_box)
	m.log_box.custom_minimum_size = Vector2.ZERO

	# ============================================================
	#  2. 主体三栏绘卷：左（军资金+三注方印）| 中（花札手牌）| 右（役倍率+朱印决算）
	# ============================================================
	var body_row := HBoxContainer.new()
	body_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_row.add_theme_constant_override("separation", 16)
	root.add_child(body_row)

	# ---- 左侧竖栏 ----
	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(156, 0)
	left_col.add_theme_constant_override("separation", 10)
	body_row.add_child(left_col)

	var funds_box := PanelContainer.new()
	var funds_sb := UiTheme.make_box(Color(0.078, 0.043, 0.035, 0.88), Color(accent.r, accent.g, accent.b, 0.55), 3, 1)
	funds_sb.set_content_margin_all(12)
	funds_box.add_theme_stylebox_override("panel", funds_sb)
	left_col.add_child(funds_box)

	var funds_vb := VBoxContainer.new()
	funds_vb.add_theme_constant_override("separation", 7)
	funds_box.add_child(funds_vb)

	var hp_cap := Label.new()
	hp_cap.text = "軍 資 金"
	hp_cap.add_theme_font_size_override("font_size", 11)
	hp_cap.add_theme_color_override("font_color", accent)
	funds_vb.add_child(hp_cap)

	var armor := _lacquer_bar(Vector2(130, 16), accent)
	m.bankroll_bar = armor["bar"]
	m.bankroll_ins_bar = armor["ins"]
	m.bankroll_bar_text = m._style_bar(m.bankroll_bar, accent)
	funds_vb.add_child(armor["wrap"])

	var chips_hdr := HBoxContainer.new()
	chips_hdr.add_theme_constant_override("separation", 6)
	funds_vb.add_child(chips_hdr)

	var chips_cap := Label.new()
	chips_cap.text = "木 札"
	chips_cap.add_theme_font_size_override("font_size", 11)
	chips_cap.add_theme_color_override("font_color", accent)
	chips_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chips_hdr.add_child(chips_cap)

	m.chips_label = Label.new()
	m.chips_label.add_theme_font_size_override("font_size", 13)
	m.chips_label.add_theme_color_override("font_color", dealer_col.lightened(0.2))
	chips_hdr.add_child(m.chips_label)

	var dots_row := HBoxContainer.new()
	dots_row.add_theme_constant_override("separation", 4)
	dots_row.custom_minimum_size = Vector2(0, 14)
	funds_vb.add_child(dots_row)
	m.chips_dots_row = dots_row

	m.loot_panel = VBoxContainer.new()
	m.loot_panel.add_theme_constant_override("separation", 2)
	m.loot_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	funds_vb.add_child(m.loot_panel)

	var loot_cap := Label.new()
	loot_cap.text = "本局收益"
	loot_cap.add_theme_font_size_override("font_size", 11)
	loot_cap.add_theme_color_override("font_color", text_dim)
	m.loot_panel.add_child(loot_cap)

	m.loot_value_label = Label.new()
	m.loot_value_label.text = "+0"
	m.loot_value_label.add_theme_font_size_override("font_size", 20)
	m.loot_value_label.add_theme_color_override("font_color", accent_hi)
	m.loot_panel.add_child(m.loot_value_label)

	m.loot_cards_label = Label.new()
	m.loot_cards_label.text = "战利品 0 张"
	m.loot_cards_label.add_theme_font_size_override("font_size", 11)
	m.loot_cards_label.add_theme_color_override("font_color", UiTheme.c("safe", Color("#4E86C8")))
	m.loot_panel.add_child(m.loot_cards_label)

	var left_sp := Control.new()
	left_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(left_sp)

	# 左下：三枚朱红方印押注（壱注 / 弐注 / 参注）
	var chips_col := VBoxContainer.new()
	chips_col.add_theme_constant_override("separation", 10)
	left_col.add_child(chips_col)
	for i in range(1, GameData.MAX_BET + 1):
		chips_col.add_child(m.bet_ui.make_card(i))

	# ---- 中央花札手牌区 ----
	var center_col := VBoxContainer.new()
	center_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_col.add_theme_constant_override("separation", 6)
	body_row.add_child(center_col)

	m.log_line = Label.new()
	m.log_line.add_theme_font_size_override("font_size", 14)
	m.log_line.add_theme_color_override("font_color", Color(accent_hi.r, accent_hi.g, accent_hi.b, 0.82))
	m.log_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.log_line.custom_minimum_size = Vector2(0, 20)
	m.log_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_col.add_child(m.log_line)

	m.hand_row = Control.new()
	m.hand_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.hand_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.hand_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.hand_row.resized.connect(m._layout_hand)
	center_col.add_child(m.hand_row)

	var scroll_foot := Label.new()
	scroll_foot.text = "—— 百 鬼 夜 行 · 押 注 绘 卷 ——"
	scroll_foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scroll_foot.add_theme_font_size_override("font_size", 12)
	scroll_foot.add_theme_color_override("font_color", Color(accent.r, accent.g, accent.b, 0.65))
	scroll_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_col.add_child(scroll_foot)

	# ---- 右侧竖栏：役・倍率框 + 正方形朱印印章收手钮 ----
	var right_col := VBoxContainer.new()
	right_col.custom_minimum_size = Vector2(146, 0)
	right_col.alignment = BoxContainer.ALIGNMENT_END
	right_col.add_theme_constant_override("separation", 12)
	body_row.add_child(right_col)

	var mult_box := PanelContainer.new()
	var mult_sb := UiTheme.make_box(Color(0.078, 0.043, 0.035, 0.90), dealer_col, 3, 2)
	mult_sb.set_content_margin_all(12)
	mult_box.add_theme_stylebox_override("panel", mult_sb)
	right_col.add_child(mult_box)

	var mult_vb := VBoxContainer.new()
	mult_vb.add_theme_constant_override("separation", 4)
	mult_box.add_child(mult_vb)

	var mult_cap := Label.new()
	mult_cap.text = "役 ・ 倍 率"
	mult_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mult_cap.add_theme_font_size_override("font_size", 12)
	mult_cap.add_theme_color_override("font_color", accent)
	mult_vb.add_child(mult_cap)

	m.multiplier_label = Label.new()
	m.multiplier_label.text = "×1.0"
	m.multiplier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.multiplier_label.add_theme_font_size_override("font_size", 38)
	m.multiplier_label.add_theme_color_override("font_color", accent_hi)
	mult_vb.add_child(m.multiplier_label)

	m.bet_hint_label = Label.new()
	m.bet_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.bet_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.bet_hint_label.add_theme_font_size_override("font_size", 11)
	m.bet_hint_label.add_theme_color_override("font_color", text_dim)
	mult_vb.add_child(m.bet_hint_label)

	var right_sp := Control.new()
	right_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_child(right_sp)

	var cta_wrap := HBoxContainer.new()
	cta_wrap.alignment = BoxContainer.ALIGNMENT_END
	right_col.add_child(cta_wrap)

	m.end_turn_button = Button.new()
	m.end_turn_button.text = "一 决\n胜 负"
	m.end_turn_button.custom_minimum_size = Vector2(118, 118)
	m.end_turn_button.tooltip_text = "结束你的回合并把倍率结算成伤害。"
	m.end_turn_button.add_theme_font_override("font", UiTheme.make_font(true))
	m.end_turn_button.add_theme_font_size_override("font_size", 20)
	var cta_bd := UiTheme.c("cta_border", accent_hi)
	var cta_sh := UiTheme.c("cta_shadow", Color(0.85, 0.22, 0.16, 0.48))
	var btn_norm := UiTheme.make_box(UiTheme.c("cta_bg", Color("#B8241A")), cta_bd, 6, 2)
	btn_norm.shadow_color = cta_sh
	btn_norm.shadow_size = 14
	var btn_hov := UiTheme.make_box(UiTheme.c("cta_hover", Color("#D93829")), Color("#FFF5E0"), 6, 2)
	btn_hov.shadow_color = Color(0.85, 0.22, 0.16, 0.65)
	btn_hov.shadow_size = 18
	var btn_prs := UiTheme.make_box(UiTheme.c("cta_pressed", Color("#7A130D")), cta_bd, 6, 2)
	btn_prs.shadow_color = cta_sh
	btn_prs.shadow_size = 8
	m.end_turn_button.add_theme_stylebox_override("normal", btn_norm)
	m.end_turn_button.add_theme_stylebox_override("hover", btn_hov)
	m.end_turn_button.add_theme_stylebox_override("pressed", btn_prs)
	m.end_turn_button.add_theme_color_override("font_color", Color("#FFF5E0"))
	m.end_turn_button.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	m.end_turn_button.pressed.connect(m._on_end_turn_pressed)
	cta_wrap.add_child(m.end_turn_button)

	# ---- 特效层与音效 ----
	m.juice.setup(m)
	Sfx.setup(m)

	# ---- 骰子判定层 ----
	var dice_layer := CenterContainer.new()
	dice_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dice_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dice_layer.z_index = m.Z_TOOLTIP
	m.add_child(dice_layer)

	m.dice_tray = PanelContainer.new()
	m.dice_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tray_style: StyleBoxFlat = m._make_box(
		UiTheme.c("dice_tray_bg", Color(0.086, 0.047, 0.039, 0.96)),
		UiTheme.c("dice_tray_border", accent),
		6,
		2
	)
	tray_style.set_content_margin_all(16)
	m.dice_tray.add_theme_stylebox_override("panel", tray_style)
	m.dice_tray.visible = false
	dice_layer.add_child(m.dice_tray)

	m.dice_box = VBoxContainer.new()
	m.dice_box.add_theme_constant_override("separation", 6)
	m.dice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.dice_tray.add_child(m.dice_box)

	var dice_row := HBoxContainer.new()
	dice_row.add_theme_constant_override("separation", 18)
	dice_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dice_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.dice_box.add_child(dice_row)
	m.dice_tens = m._make_die(dice_row, "tens")
	m.dice_units = m._make_die(dice_row, "units")

	m.dice_result = Label.new()
	m.dice_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.dice_result.add_theme_font_size_override("font_size", 16)
	m.dice_result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.dice_box.add_child(m.dice_result)

	# ---- 覆盖层 ----
	m.overlay = PanelContainer.new()
	m.add_child(m.overlay)
	m.overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ov_style := StyleBoxFlat.new()
	ov_style.bg_color = UiTheme.c("panel_deep", Color(0.055, 0.032, 0.028, 0.96))
	m.overlay.add_theme_stylebox_override("panel", ov_style)
	m.overlay.z_index = m.Z_OVERLAY
	m.overlay.visible = false

	var center := CenterContainer.new()
	m.overlay.add_child(center)

	m.overlay_box = VBoxContainer.new()
	m.overlay_box.add_theme_constant_override("separation", 16)
	m.overlay_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(m.overlay_box)

	m.cards.build_tooltip()
	m.cards.tooltip.z_index = m.Z_TOOLTIP


static func _lacquer_bar(min_size: Vector2, accent: Color) -> Dictionary:
	var wrap := Control.new()
	wrap.custom_minimum_size = min_size
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var bg := Panel.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_theme_stylebox_override("panel",
		UiTheme.make_box(Color(0.047, 0.027, 0.024, 0.95), Color(accent.r, accent.g, accent.b, 0.72), 2, 1))
	wrap.add_child(bg)

	var bar := ProgressBar.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.custom_minimum_size = min_size
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(bar)

	var ins := ProgressBar.new()
	ins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ins.custom_minimum_size = min_size
	ins.show_percentage = false
	ins.allow_greater = true
	ins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ins.add_theme_stylebox_override("fill",
		UiTheme.make_box(Color(0.91, 0.72, 0.33, 0.85), Color(0, 0, 0, 0), 2, 0))
	ins.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	wrap.add_child(ins)

	return {"wrap": wrap, "bar": bar, "ins": ins}
