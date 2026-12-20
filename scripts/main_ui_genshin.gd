extends RefCounted

## 七圣提瓦特（Genshin Impact · 七圣召唤）专属战斗布局：
##   - 顶部极简横条：左放「阶段/天赋/本局摩拉」，右放「牌库/设置」；
##   - 左纵列（元素骰指挥塔）：生命本金条 + 元素骰点数 + **竖排 3 枚元素押注按钮**；
##   - 中央主牌桌：上为对手七圣立绘/血条/牌背，中为单行战报，下为宽敞的扇形手牌区；
##   - 右纵列（共鸣结算塔）：上方为星金共鸣倍率晶盘，下方为超大「回合结算」沙漏主钮。

const UiTheme = preload("res://scripts/ui_theme.gd")
const TableFelt = preload("res://scripts/table_felt.gd")
const GameData = preload("res://scripts/game_data.gd")
const Sfx = preload("res://scripts/sfx.gd")


static func build(m) -> void:
	var gold := UiTheme.c("accent", Color("#E0B85C"))
	var gold_hi := UiTheme.c("accent_hi", Color("#FFF0BD"))
	var text_dim := UiTheme.c("text_dim", Color("#9EB2D6"))

	# ---- 1. 全屏星海牌桌背景 ----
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
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 16)
	m.add_child(margin)
	m.ui_margin = margin

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	# ============================================================
	#  2. 顶部极简横条：阶段/天赋/收益 + 牌库/设置
	# ============================================================
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	root.add_child(top_bar)

	var top_info := PanelContainer.new()
	top_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ti_sb := UiTheme.make_box(Color(0.045, 0.085, 0.175, 0.85), Color(gold.r, gold.g, gold.b, 0.40), 8, 1)
	ti_sb.content_margin_left = 14.0
	ti_sb.content_margin_right = 14.0
	ti_sb.content_margin_top = 6.0
	ti_sb.content_margin_bottom = 6.0
	top_info.add_theme_stylebox_override("panel", ti_sb)
	top_bar.add_child(top_info)

	var ti_row := HBoxContainer.new()
	ti_row.add_theme_constant_override("separation", 16)
	top_info.add_child(ti_row)

	m.header_label = Label.new()
	m.header_label.add_theme_font_override("font", UiTheme.make_font(true))
	m.header_label.add_theme_font_size_override("font_size", 13)
	m.header_label.add_theme_color_override("font_color", gold_hi)
	ti_row.add_child(m.header_label)

	var aug_pill := PanelContainer.new()
	aug_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var aug_sb := UiTheme.make_box(Color(0.14, 0.28, 0.52, 0.55), Color(0.29, 0.66, 0.91, 0.65), 6, 1)
	aug_sb.content_margin_left = 8.0
	aug_sb.content_margin_right = 8.0
	aug_sb.content_margin_top = 2.0
	aug_sb.content_margin_bottom = 2.0
	aug_pill.add_theme_stylebox_override("panel", aug_sb)
	ti_row.add_child(aug_pill)

	m.augment_label = Label.new()
	m.augment_label.add_theme_font_size_override("font_size", 12)
	m.augment_label.add_theme_color_override("font_color", Color("#BAE3FF"))
	m.augment_label.mouse_filter = Control.MOUSE_FILTER_STOP
	aug_pill.add_child(m.augment_label)

	var ti_sp := Control.new()
	ti_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ti_row.add_child(ti_sp)

	m.loot_panel = VBoxContainer.new()
	m.loot_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var loot_hb := HBoxContainer.new()
	loot_hb.add_theme_constant_override("separation", 10)
	m.loot_panel.add_child(loot_hb)
	ti_row.add_child(m.loot_panel)

	m.loot_value_label = Label.new()
	m.loot_value_label.text = "+0"
	m.loot_value_label.add_theme_font_override("font", UiTheme.make_font(true))
	m.loot_value_label.add_theme_font_size_override("font_size", 16)
	m.loot_value_label.add_theme_color_override("font_color", gold_hi)
	loot_hb.add_child(m.loot_value_label)

	m.loot_cards_label = Label.new()
	m.loot_cards_label.text = "战利品 0 张"
	m.loot_cards_label.add_theme_font_size_override("font_size", 12)
	m.loot_cards_label.add_theme_color_override("font_color", UiTheme.c("safe", Color("#4AD9A0")))
	loot_hb.add_child(m.loot_cards_label)

	m.loot_label = Label.new()
	m.loot_label.visible = false

	var tool_sb := UiTheme.make_box(Color(0.05, 0.095, 0.19, 0.88), Color(gold.r, gold.g, gold.b, 0.45), 8, 1)
	tool_sb.content_margin_left = 12.0
	tool_sb.content_margin_right = 12.0

	m.deck_btn = Button.new()
	m.deck_btn.text = "牌库"
	m.deck_btn.tooltip_text = "本局牌组与战利品"
	m.deck_btn.custom_minimum_size = Vector2(72, 34)
	m.deck_btn.add_theme_font_size_override("font_size", 13)
	m.deck_btn.add_theme_stylebox_override("normal", tool_sb)
	m.deck_btn.add_theme_color_override("font_color", gold_hi)
	m.deck_btn.pressed.connect(m._open_run_deck)
	top_bar.add_child(m.deck_btn)

	var gear := Button.new()
	gear.text = "⚙"
	gear.tooltip_text = "设置"
	gear.custom_minimum_size = Vector2(36, 34)
	gear.add_theme_font_size_override("font_size", 17)
	gear.add_theme_stylebox_override("normal", tool_sb)
	gear.add_theme_color_override("font_color", gold_hi)
	gear.pressed.connect(m._open_settings_overlay)
	top_bar.add_child(gear)

	# ============================================================
	#  3. 主战场三栏：左元素骰竖列 | 中央对决牌桌 | 右共鸣结算塔
	# ============================================================
	var arena := HBoxContainer.new()
	arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arena.add_theme_constant_override("separation", 14)
	root.add_child(arena)

	# ---- 3A. 左列：生命本金 + 元素骰点数 + 竖排三档押注 ----
	var left_rail := PanelContainer.new()
	left_rail.custom_minimum_size = Vector2(198, 0)
	var lr_sb := UiTheme.make_box(Color(0.04, 0.08, 0.17, 0.88), Color(gold.r, gold.g, gold.b, 0.48), 10, 1)
	lr_sb.set_content_margin_all(12)
	left_rail.add_theme_stylebox_override("panel", lr_sb)
	arena.add_child(left_rail)

	var left_vb := VBoxContainer.new()
	left_vb.add_theme_constant_override("separation", 10)
	left_rail.add_child(left_vb)

	var hp_cap := Label.new()
	hp_cap.text = "牌手生命（本金）"
	hp_cap.add_theme_font_size_override("font_size", 12)
	hp_cap.add_theme_color_override("font_color", text_dim)
	left_vb.add_child(hp_cap)

	var armor := _armor_bar(m, Vector2(172, 18))
	m.bankroll_bar = armor["bar"]
	m.bankroll_ins_bar = armor["ins"]
	m.bankroll_bar_text = m._style_bar(m.bankroll_bar, UiTheme.c("accent", gold))
	left_vb.add_child(armor["wrap"])

	var chips_hdr := HBoxContainer.new()
	left_vb.add_child(chips_hdr)
	var chips_cap := Label.new()
	chips_cap.text = "元素骰"
	chips_cap.add_theme_font_size_override("font_size", 12)
	chips_cap.add_theme_color_override("font_color", text_dim)
	chips_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chips_hdr.add_child(chips_cap)

	m.chips_label = Label.new()
	m.chips_label.add_theme_font_size_override("font_size", 14)
	m.chips_label.add_theme_color_override("font_color", Color("#9AD8FF"))
	chips_hdr.add_child(m.chips_label)

	var dots_row := HBoxContainer.new()
	dots_row.add_theme_constant_override("separation", 5)
	dots_row.custom_minimum_size = Vector2(0, 16)
	left_vb.add_child(dots_row)
	m.chips_dots_row = dots_row

	var bet_sep := HSeparator.new()
	left_vb.add_child(bet_sep)

	var bet_cap := Label.new()
	bet_cap.text = "元素押注档位"
	bet_cap.add_theme_font_size_override("font_size", 12)
	bet_cap.add_theme_color_override("font_color", text_dim)
	bet_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_vb.add_child(bet_cap)

	# 竖排三枚元素押注按钮（七圣召唤左侧元素骰纵列）
	var bet_col := VBoxContainer.new()
	bet_col.add_theme_constant_override("separation", 10)
	bet_col.alignment = BoxContainer.ALIGNMENT_CENTER
	bet_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_child(bet_col)
	for i in range(1, GameData.MAX_BET + 1):
		var c: Control = m.bet_ui.make_card(i)
		c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		bet_col.add_child(c)

	# ---- 3B. 中央主牌桌：对手席 + 战报 + 玩家扇形手牌 ----
	var center_col := VBoxContainer.new()
	center_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_col.add_theme_constant_override("separation", 6)
	arena.add_child(center_col)

	m.dealer_area = Control.new()
	m.dealer_area.custom_minimum_size = Vector2(0, 174)
	center_col.add_child(m.dealer_area)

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
	m.dealer_name_label.add_theme_font_override("font", UiTheme.make_font(true))
	m.dealer_name_label.add_theme_font_size_override("font_size", 18)
	m.dealer_name_label.add_theme_color_override("font_color", gold_hi)
	name_row.add_child(m.dealer_name_label)

	m.dealer_info_label = Label.new()
	m.dealer_info_label.add_theme_font_size_override("font_size", 13)
	m.dealer_info_label.add_theme_color_override("font_color", text_dim)
	name_row.add_child(m.dealer_info_label)

	var dealer_armor := _armor_bar(m, Vector2(340, 15))
	m.dealer_bar = dealer_armor["bar"]
	m.dealer_ins_bar = dealer_armor["ins"]
	m.dealer_bar_text = m._style_bar(m.dealer_bar, UiTheme.c("dealer", Color("#F06252")))
	dealer_stat.add_child(dealer_armor["wrap"])

	m.dealer_hand_row = Control.new()
	m.dealer_hand_row.custom_minimum_size = Vector2(0, 96)
	m.dealer_hand_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.dealer_hand_row.resized.connect(m._layout_dealer_hand)
	dealer_center.add_child(m.dealer_hand_row)

	m.log_box = RichTextLabel.new()
	m.log_box.bbcode_enabled = false
	m.log_box.visible = false
	m.add_child(m.log_box)
	m.log_box.custom_minimum_size = Vector2.ZERO

	m.log_line = Label.new()
	m.log_line.add_theme_font_size_override("font_size", 14)
	m.log_line.add_theme_color_override("font_color", Color(0.84, 0.90, 1.0, 0.85))
	m.log_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.log_line.custom_minimum_size = Vector2(0, 22)
	m.log_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_col.add_child(m.log_line)

	m.hand_row = Control.new()
	m.hand_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.hand_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.hand_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.hand_row.resized.connect(m._layout_hand)
	center_col.add_child(m.hand_row)

	# ---- 3C. 右列：共鸣倍率晶盘 + 超大「回合结算」主钮 ----
	var right_rail := PanelContainer.new()
	right_rail.custom_minimum_size = Vector2(204, 0)
	var rr_sb := UiTheme.make_box(Color(0.04, 0.08, 0.17, 0.88), Color(gold.r, gold.g, gold.b, 0.48), 10, 1)
	rr_sb.set_content_margin_all(14)
	right_rail.add_theme_stylebox_override("panel", rr_sb)
	arena.add_child(right_rail)

	var right_vb := VBoxContainer.new()
	right_vb.add_theme_constant_override("separation", 12)
	right_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	right_rail.add_child(right_vb)

	var r_sp1 := Control.new()
	r_sp1.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_child(r_sp1)

	var mult_cap := Label.new()
	mult_cap.text = "共鸣倍率"
	mult_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mult_cap.add_theme_font_size_override("font_size", 13)
	mult_cap.add_theme_color_override("font_color", text_dim)
	right_vb.add_child(mult_cap)

	m.multiplier_label = Label.new()
	m.multiplier_label.text = "×1.0"
	m.multiplier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.multiplier_label.add_theme_font_size_override("font_size", 46)
	m.multiplier_label.add_theme_color_override("font_color", gold_hi)
	right_vb.add_child(m.multiplier_label)

	m.bet_hint_label = Label.new()
	m.bet_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.bet_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.bet_hint_label.add_theme_font_size_override("font_size", 12)
	m.bet_hint_label.add_theme_color_override("font_color", gold)
	right_vb.add_child(m.bet_hint_label)

	var r_sp2 := Control.new()
	r_sp2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_child(r_sp2)

	m.end_turn_button = Button.new()
	m.end_turn_button.text = "回 合 结 算"
	m.end_turn_button.custom_minimum_size = Vector2(176, 86)
	m.end_turn_button.tooltip_text = "结束你的回合并把倍率结算成伤害。"
	m.end_turn_button.add_theme_font_override("font", UiTheme.make_font(true))
	m.end_turn_button.add_theme_font_size_override("font_size", 18)
	var cta_bd := UiTheme.c("cta_border", gold_hi)
	var cta_sh := UiTheme.c("cta_shadow", Color(0.88, 0.72, 0.36, 0.34))
	var btn_norm := UiTheme.make_box(UiTheme.c("cta_bg", Color(0.18, 0.34, 0.58, 0.88)), cta_bd, 12, 2)
	btn_norm.shadow_color = cta_sh
	btn_norm.shadow_size = 14
	var btn_hov := UiTheme.make_box(UiTheme.c("cta_hover", Color(0.24, 0.44, 0.72, 0.96)), Color("#FFFFFF"), 12, 2)
	btn_hov.shadow_color = Color(0.95, 0.85, 0.55, 0.45)
	btn_hov.shadow_size = 18
	var btn_prs := UiTheme.make_box(UiTheme.c("cta_pressed", Color(0.12, 0.24, 0.42, 0.96)), cta_bd, 12, 2)
	btn_prs.shadow_color = cta_sh
	btn_prs.shadow_size = 8
	m.end_turn_button.add_theme_stylebox_override("normal", btn_norm)
	m.end_turn_button.add_theme_stylebox_override("hover", btn_hov)
	m.end_turn_button.add_theme_stylebox_override("pressed", btn_prs)
	m.end_turn_button.add_theme_color_override("font_color", gold_hi)
	m.end_turn_button.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	m.end_turn_button.pressed.connect(m._on_end_turn_pressed)
	right_vb.add_child(m.end_turn_button)

	# ---- 特效 / 音效 / 骰子 / 覆盖层 ----
	m.juice.setup(m)
	Sfx.setup(m)

	var dice_layer := CenterContainer.new()
	dice_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dice_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dice_layer.z_index = m.Z_TOOLTIP
	m.add_child(dice_layer)

	m.dice_tray = PanelContainer.new()
	m.dice_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tray_style: StyleBoxFlat = m._make_box(
		UiTheme.c("dice_tray_bg", Color(0.055, 0.095, 0.185, 0.96)),
		UiTheme.c("dice_tray_border", gold),
		12,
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

	m.overlay = PanelContainer.new()
	m.add_child(m.overlay)
	m.overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ov_style := StyleBoxFlat.new()
	ov_style.bg_color = Color(0.025, 0.045, 0.095, 0.96)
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


static func _armor_bar(m, min_size: Vector2) -> Dictionary:
	var wrap := Control.new()
	wrap.custom_minimum_size = min_size
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var r := 4

	var bg := Panel.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_theme_stylebox_override("panel",
		UiTheme.make_box(Color(1, 1, 1, 0.08), Color(0.88, 0.72, 0.36, 0.28), r, 1))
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
		UiTheme.make_box(Color(0.29, 0.66, 0.91, 0.85), Color(0, 0, 0, 0), r, 0))
	ins.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	wrap.add_child(ins)

	return {"wrap": wrap, "bar": bar, "ins": ins}
