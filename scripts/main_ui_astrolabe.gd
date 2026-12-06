extends RefCounted

## 哥特鎏金 · 极简无框星盘风（方案 C）战斗主界面布局。
##
## 与「黑金沙龙」赌场布局完全独立：
##   - 取消左侧重型赌场仪表柱与红木桌沿，全屏即深紫黑曜星盘舞台；
##   - 顶部中央：无框「庄家 · 名称」+ 细长赤金血条 + 庄家手牌；右上角轻透胶囊按钮；
##   - 中央区：左浮「本金 / 筹码 / 收益」无框文字组 + 中央自转星盘与塔罗手牌 + 右浮「星盘倍率」；
##   - 底部栏：左下三枚 45° 旋转菱形符印押注，右下椭圆鎏金环「收 手 兑 现」按钮。

const UiTheme = preload("res://scripts/ui_theme.gd")
const TableFelt = preload("res://scripts/table_felt.gd")
const GameData = preload("res://scripts/game_data.gd")
const Sfx = preload("res://scripts/sfx.gd")


static func build(m) -> void:
	# ---- 全屏背景与自转星盘舞台 ----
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
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 22)
	m.add_child(margin)
	m.ui_margin = margin

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	# ============================================================
	#  1. 顶部：左上阶段天赋 + 中央无框庄家 + 右上胶囊工具钮
	# ============================================================
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	root.add_child(top_bar)

	# 左上：极简阶段坐标 + 天赋胶囊（无边框）
	var top_left := VBoxContainer.new()
	top_left.custom_minimum_size = Vector2(220, 0)
	top_left.add_theme_constant_override("separation", 6)
	top_bar.add_child(top_left)

	m.header_label = Label.new()
	m.header_label.add_theme_font_override("font", UiTheme.make_font(true))
	m.header_label.add_theme_font_size_override("font_size", 12)
	m.header_label.add_theme_color_override("font_color", UiTheme.c("text_dim", Color("#A89BB8")))
	m.header_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top_left.add_child(m.header_label)

	var aug_pill := PanelContainer.new()
	aug_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var aug_sb := UiTheme.make_box(Color(0.69, 0.49, 0.91, 0.14), Color(0.69, 0.49, 0.91, 0.45), 99, 1)
	aug_sb.content_margin_left = 10.0
	aug_sb.content_margin_right = 10.0
	aug_sb.content_margin_top = 2.0
	aug_sb.content_margin_bottom = 2.0
	aug_pill.add_theme_stylebox_override("panel", aug_sb)
	top_left.add_child(aug_pill)

	m.augment_label = Label.new()
	m.augment_label.add_theme_font_size_override("font_size", 11)
	m.augment_label.add_theme_color_override("font_color", Color("#D8B8FF"))
	m.augment_label.mouse_filter = Control.MOUSE_FILTER_STOP
	aug_pill.add_child(m.augment_label)

	m.loot_label = Label.new()
	m.loot_label.visible = false

	# 顶部中央：无框庄家席位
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
	m.dealer_name_label.add_theme_color_override("font_color", UiTheme.c("accent", Color("#E3C98F")))
	name_row.add_child(m.dealer_name_label)

	m.dealer_info_label = Label.new()
	m.dealer_info_label.add_theme_font_size_override("font_size", 13)
	m.dealer_info_label.add_theme_color_override("font_color", UiTheme.c("text_dim", Color("#A89BB8")))
	name_row.add_child(m.dealer_info_label)

	var dealer_armor := _armor_bar(m, Vector2(340, 14))
	m.dealer_bar = dealer_armor["bar"]
	m.dealer_ins_bar = dealer_armor["ins"]
	m.dealer_bar_text = m._style_bar(m.dealer_bar, UiTheme.c("dealer", Color("#E05246")))
	dealer_stat.add_child(dealer_armor["wrap"])

	m.dealer_hand_row = Control.new()
	m.dealer_hand_row.custom_minimum_size = Vector2(0, 96)
	m.dealer_hand_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.dealer_hand_row.resized.connect(m._layout_dealer_hand)
	dealer_center.add_child(m.dealer_hand_row)

	# 右上角：轻透鎏金胶囊按钮
	var tools_wrap := VBoxContainer.new()
	tools_wrap.custom_minimum_size = Vector2(220, 0)
	tools_wrap.alignment = BoxContainer.ALIGNMENT_BEGIN
	top_bar.add_child(tools_wrap)

	var tools_row := HBoxContainer.new()
	tools_row.alignment = BoxContainer.ALIGNMENT_END
	tools_row.add_theme_constant_override("separation", 8)
	tools_wrap.add_child(tools_row)

	var tool_sb := UiTheme.make_box(Color(0.08, 0.06, 0.12, 0.55), Color(0.89, 0.79, 0.56, 0.38), 99, 1)
	tool_sb.content_margin_left = 12.0
	tool_sb.content_margin_right = 12.0

	m.deck_btn = Button.new()
	m.deck_btn.text = "牌组"
	m.deck_btn.tooltip_text = "本局牌组与战利品"
	m.deck_btn.custom_minimum_size = Vector2(72, 34)
	m.deck_btn.add_theme_font_size_override("font_size", 13)
	m.deck_btn.add_theme_stylebox_override("normal", tool_sb)
	m.deck_btn.add_theme_color_override("font_color", UiTheme.c("accent_hi", Color("#F7E2A4")))
	m.deck_btn.pressed.connect(m._open_run_deck)
	tools_row.add_child(m.deck_btn)

	var gear := Button.new()
	gear.text = "⚙"
	gear.tooltip_text = "设置"
	gear.custom_minimum_size = Vector2(36, 34)
	gear.add_theme_font_size_override("font_size", 17)
	gear.add_theme_stylebox_override("normal", tool_sb)
	gear.add_theme_color_override("font_color", UiTheme.c("accent_hi", Color("#F7E2A4")))
	gear.pressed.connect(m._open_settings_overlay)
	tools_row.add_child(gear)

	# ---- 日志：单行轻飘提示 ----
	m.log_box = RichTextLabel.new()
	m.log_box.bbcode_enabled = false
	m.log_box.visible = false
	m.add_child(m.log_box)
	m.log_box.custom_minimum_size = Vector2.ZERO

	m.log_line = Label.new()
	m.log_line.add_theme_font_size_override("font_size", 14)
	m.log_line.add_theme_color_override("font_color", Color(0.88, 0.84, 0.94, 0.72))
	m.log_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.log_line.custom_minimum_size = Vector2(0, 20)
	m.log_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(m.log_line)

	# ============================================================
	#  2. 中央区：左浮本金筹码 + 中央手牌 + 右浮星盘倍率（完全无框）
	# ============================================================
	var mid_row := HBoxContainer.new()
	mid_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_row.add_theme_constant_override("separation", 18)
	root.add_child(mid_row)

	# 左侧无框状态列
	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(184, 0)
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 10)
	mid_row.add_child(left_col)

	var hp_cap := Label.new()
	hp_cap.text = "本 金"
	hp_cap.add_theme_font_size_override("font_size", 12)
	hp_cap.add_theme_color_override("font_color", UiTheme.c("text_dim", Color("#A89BB8")))
	left_col.add_child(hp_cap)

	var armor := _armor_bar(m, Vector2(176, 18))
	m.bankroll_bar = armor["bar"]
	m.bankroll_ins_bar = armor["ins"]
	m.bankroll_bar_text = m._style_bar(m.bankroll_bar, UiTheme.c("accent", Color("#E3C98F")))
	left_col.add_child(armor["wrap"])

	var chips_hdr := HBoxContainer.new()
	chips_hdr.add_theme_constant_override("separation", 6)
	left_col.add_child(chips_hdr)

	var chips_cap := Label.new()
	chips_cap.text = "筹 码"
	chips_cap.add_theme_font_size_override("font_size", 12)
	chips_cap.add_theme_color_override("font_color", UiTheme.c("text_dim", Color("#A89BB8")))
	chips_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chips_hdr.add_child(chips_cap)

	m.chips_label = Label.new()
	m.chips_label.add_theme_font_size_override("font_size", 14)
	m.chips_label.add_theme_color_override("font_color", Color("#C9A2FF"))
	chips_hdr.add_child(m.chips_label)

	var dots_row := HBoxContainer.new()
	dots_row.add_theme_constant_override("separation", 5)
	dots_row.custom_minimum_size = Vector2(0, 16)
	left_col.add_child(dots_row)
	m.chips_dots_row = dots_row

	m.loot_panel = VBoxContainer.new()
	m.loot_panel.add_theme_constant_override("separation", 2)
	m.loot_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_child(m.loot_panel)

	var loot_cap := Label.new()
	loot_cap.text = "本局收益"
	loot_cap.add_theme_font_size_override("font_size", 12)
	loot_cap.add_theme_color_override("font_color", UiTheme.c("text_dim", Color("#A89BB8")))
	m.loot_panel.add_child(loot_cap)

	m.loot_value_label = Label.new()
	m.loot_value_label.text = "+0"
	m.loot_value_label.add_theme_font_size_override("font_size", 22)
	m.loot_value_label.add_theme_color_override("font_color", UiTheme.c("accent_hi", Color("#F7E2A4")))
	m.loot_panel.add_child(m.loot_value_label)

	m.loot_cards_label = Label.new()
	m.loot_cards_label.text = "战利品 0 张"
	m.loot_cards_label.add_theme_font_size_override("font_size", 11)
	m.loot_cards_label.add_theme_color_override("font_color", UiTheme.c("safe", Color("#52D9A2")))
	m.loot_panel.add_child(m.loot_cards_label)

	# 中央手牌区（在旋转星盘上方）
	m.hand_row = Control.new()
	m.hand_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.hand_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.hand_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.hand_row.resized.connect(m._layout_hand)
	mid_row.add_child(m.hand_row)

	# 右侧无框星盘倍率列
	var right_col := VBoxContainer.new()
	right_col.custom_minimum_size = Vector2(184, 0)
	right_col.alignment = BoxContainer.ALIGNMENT_CENTER
	right_col.add_theme_constant_override("separation", 4)
	mid_row.add_child(right_col)

	var mult_cap := Label.new()
	mult_cap.text = "星盘倍率"
	mult_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mult_cap.add_theme_font_size_override("font_size", 12)
	mult_cap.add_theme_color_override("font_color", UiTheme.c("text_dim", Color("#A89BB8")))
	right_col.add_child(mult_cap)

	m.multiplier_label = Label.new()
	m.multiplier_label.text = "×1.0"
	m.multiplier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	m.multiplier_label.add_theme_font_size_override("font_size", 50)
	m.multiplier_label.add_theme_color_override("font_color", UiTheme.c("accent_hi", Color("#F7E2A4")))
	right_col.add_child(m.multiplier_label)

	m.bet_hint_label = Label.new()
	m.bet_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	m.bet_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.bet_hint_label.add_theme_font_size_override("font_size", 12)
	m.bet_hint_label.add_theme_color_override("font_color", Color("#E6C88A"))
	right_col.add_child(m.bet_hint_label)

	# ============================================================
	#  3. 底部栏：左下菱形符印押注 + 右下椭圆鎏金环收手
	# ============================================================
	var bot_bar := HBoxContainer.new()
	bot_bar.add_theme_constant_override("separation", 16)
	bot_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(bot_bar)

	var chips_row := HBoxContainer.new()
	chips_row.add_theme_constant_override("separation", 18)
	chips_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	bot_bar.add_child(chips_row)
	for i in range(1, GameData.MAX_BET + 1):
		chips_row.add_child(m.bet_ui.make_card(i))

	var bot_sp := Control.new()
	bot_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_bar.add_child(bot_sp)

	m.end_turn_button = Button.new()
	m.end_turn_button.text = "收 手 兑 现"
	m.end_turn_button.custom_minimum_size = Vector2(228, 52)
	m.end_turn_button.tooltip_text = "结束你的回合并把倍率结算成伤害。"
	m.end_turn_button.add_theme_font_size_override("font_size", 17)
	var cta_bd := UiTheme.c("cta_border", Color("#F7E2A4"))
	var cta_sh := UiTheme.c("cta_shadow", Color(0.87, 0.71, 0.35, 0.28))
	var btn_norm := UiTheme.make_box(UiTheme.c("cta_bg", Color(0.32, 0.24, 0.11, 0.58)), cta_bd, 999, 2)
	btn_norm.shadow_color = cta_sh
	btn_norm.shadow_size = 14
	var btn_hov := UiTheme.make_box(UiTheme.c("cta_hover", Color(0.48, 0.36, 0.16, 0.78)), Color("#FFF4CC"), 999, 2)
	btn_hov.shadow_color = Color(0.97, 0.88, 0.64, 0.45)
	btn_hov.shadow_size = 18
	var btn_prs := UiTheme.make_box(UiTheme.c("cta_pressed", Color(0.22, 0.16, 0.08, 0.78)), cta_bd, 999, 2)
	btn_prs.shadow_color = cta_sh
	btn_prs.shadow_size = 8
	m.end_turn_button.add_theme_stylebox_override("normal", btn_norm)
	m.end_turn_button.add_theme_stylebox_override("hover", btn_hov)
	m.end_turn_button.add_theme_stylebox_override("pressed", btn_prs)
	m.end_turn_button.add_theme_color_override("font_color", Color("#FFF4D2"))
	m.end_turn_button.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	m.end_turn_button.pressed.connect(m._on_end_turn_pressed)
	bot_bar.add_child(m.end_turn_button)

	# ---- 特效层 ----
	m.juice.setup(m)

	# ---- 音效 ----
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
		UiTheme.c("dice_tray_bg", Color(0.055, 0.042, 0.082, 0.96)),
		UiTheme.c("dice_tray_border", Color("#E3C98F")),
		20,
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
	ov_style.bg_color = Color(0.03, 0.02, 0.05, 0.96)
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

	var r := int(round(maxf(min_size.y, 14.0) * 0.5))

	var bg := Panel.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_theme_stylebox_override("panel",
		UiTheme.make_box(Color(1, 1, 1, 0.08), Color(0.89, 0.79, 0.56, 0.22), r, 1))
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
		UiTheme.make_box(Color(0.69, 0.49, 0.91, 0.85), Color(0, 0, 0, 0), r, 0))
	ins.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	wrap.add_child(ins)

	return {"wrap": wrap, "bar": bar, "ins": ins}
