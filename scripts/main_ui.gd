extends RefCounted
## 战斗界面的骨架（方案 A · 黑金沙龙街机赌桌）：
##   左侧：Balatro 式黑金仪表柱（倍率聚焦 / 本金 / 筹码 / 本局收益 / 圆形赌场筹码 / 重型红金收手钮）
##   右侧：全开放红木镶金边绿绒赌桌（庄家对坐席位 + 单行战报 + 扇形手牌）
## 约定：所有控件句柄都写回 `m` 的字段，保留全部接口以兼容战斗逻辑与 55 项测试。

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")
const Gambler = preload("res://scripts/gambler.gd")
const Profile = preload("res://scripts/profile.gd")
const CardView = preload("res://scripts/card_view.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const Overlays = preload("res://scripts/overlays.gd")
const Juice = preload("res://scripts/juice.gd")
const Settings = preload("res://scripts/settings.gd")
const SettingsPanel = preload("res://scripts/settings_panel.gd")
const TableFelt = preload("res://scripts/table_felt.gd")
const AstrolabeUI = preload("res://scripts/main_ui_astrolabe.gd")
const UkiyoUI = preload("res://scripts/main_ui_ukiyo.gd")
const GenshinUI = preload("res://scripts/main_ui_genshin.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Tutorial = preload("res://scripts/tutorial.gd")
const TutorialBar = preload("res://scripts/tutorial_bar.gd")
const EnemyPortrait = preload("res://scripts/enemy_portrait.gd")
const Shot = preload("res://scripts/shot.gd")


static func build(m) -> void:
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiTheme.add_background(m)
	var ts := str(UiTheme.v("table_style", "salon"))
	if ts == "genshin":
		GenshinUI.build(m)
		return
	if ts == "astrolabe":
		AstrolabeUI.build(m)
		return
	if ts == "ukiyo":
		UkiyoUI.build(m)
		return

	var margin := MarginContainer.new()
	m.add_child(margin)
	m.ui_margin = margin
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 0)

	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	margin.add_child(root)

	# ============================================================
	#  左侧：黑金沙龙仪表柱（248px）
	# ============================================================
	var rail_panel := PanelContainer.new()
	rail_panel.custom_minimum_size = Vector2(248, 0)
	var rail_sb := StyleBoxFlat.new()
	rail_sb.bg_color = UiTheme.c("rail_bg", Color(0.025, 0.045, 0.038, 0.96))
	rail_sb.border_color = UiTheme.c("rail_border", Color("#8A6529"))
	rail_sb.border_width_right = int(UiTheme.v("rail_border_w", 2))
	rail_sb.set_content_margin_all(14)
	rail_sb.shadow_color = Color(0, 0, 0, 0.55)
	rail_sb.shadow_size = 14
	rail_panel.add_theme_stylebox_override("panel", rail_sb)
	root.add_child(rail_panel)

	var rail := VBoxContainer.new()
	rail.add_theme_constant_override("separation", 10)
	rail_panel.add_child(rail)

	# 1) 顶栏坐标铭牌卡 + 紫金天赋胶囊
	var rc_bg: Color = UiTheme.c("rail_card_bg", Color("#081410"))
	var rc_bd: Color = UiTheme.c("rail_card_border", Color("#1F3D30"))
	var rc_bw: int = int(UiTheme.v("rail_card_bw", 1))
	var hdr_card := PanelContainer.new()
	var hdr_sb := UiTheme.make_box(rc_bg, rc_bd, 10, rc_bw)
	hdr_sb.content_margin_left = 10.0
	hdr_sb.content_margin_right = 10.0
	hdr_sb.content_margin_top = 8.0
	hdr_sb.content_margin_bottom = 8.0
	hdr_card.add_theme_stylebox_override("panel", hdr_sb)
	rail.add_child(hdr_card)

	var hdr_vb := VBoxContainer.new()
	hdr_vb.add_theme_constant_override("separation", 6)
	hdr_card.add_child(hdr_vb)

	m.header_label = Label.new()
	m.header_label.add_theme_font_override("font", UiTheme.make_font(true))
	m.header_label.add_theme_font_size_override("font_size", 11)
	m.header_label.add_theme_color_override("font_color", UiTheme.C_TEXT)
	m.header_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hdr_vb.add_child(m.header_label)

	var aug_pill := PanelContainer.new()
	aug_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var aug_sb := UiTheme.make_box(Color(0.67, 0.40, 0.96, 0.14), Color(0.67, 0.40, 0.96, 0.48), 99, 1)
	aug_sb.content_margin_left = 10.0
	aug_sb.content_margin_right = 10.0
	aug_sb.content_margin_top = 2.0
	aug_sb.content_margin_bottom = 2.0
	aug_pill.add_theme_stylebox_override("panel", aug_sb)
	hdr_vb.add_child(aug_pill)

	m.augment_label = Label.new()
	m.augment_label.add_theme_font_size_override("font_size", 11)
	m.augment_label.add_theme_color_override("font_color", Color("#D2AEFF"))
	m.augment_label.mouse_filter = Control.MOUSE_FILTER_STOP
	aug_pill.add_child(m.augment_label)

	m.loot_label = Label.new()
	m.loot_label.visible = false

	# 2) 倍率聚焦核心卡片
	var mult_card := PanelContainer.new()
	var accent_lo: Color = UiTheme.c("accent_lo", Color("#8A6529"))
	var mult_sb := UiTheme.make_box(rc_bg, Color(accent_lo.r, accent_lo.g, accent_lo.b, 0.72), 12, 1)
	mult_sb.set_content_margin_all(10)
	mult_card.add_theme_stylebox_override("panel", mult_sb)
	rail.add_child(mult_card)

	var mult_vb := VBoxContainer.new()
	mult_vb.add_theme_constant_override("separation", 2)
	mult_card.add_child(mult_vb)

	var mult_caption := Label.new()
	mult_caption.text = "当前倍率"
	mult_caption.add_theme_font_size_override("font_size", 12)
	mult_caption.add_theme_color_override("font_color", m.C_TEXT_DIM)
	mult_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mult_vb.add_child(mult_caption)

	m.multiplier_label = Label.new()
	m.multiplier_label.text = "×1.0"
	m.multiplier_label.add_theme_color_override("font_color", m.C_GOLD)
	m.multiplier_label.add_theme_font_size_override("font_size", 46)
	m.multiplier_label.custom_minimum_size = Vector2(196, 56)
	m.multiplier_label.clip_text = true
	m.multiplier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.multiplier_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mult_vb.add_child(m.multiplier_label)

	m.bet_hint_label = Label.new()
	m.bet_hint_label.add_theme_font_size_override("font_size", 12)
	m.bet_hint_label.add_theme_color_override("font_color", Color("#F0D898"))
	m.bet_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.bet_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mult_vb.add_child(m.bet_hint_label)

	# 3) 本金与筹码槽
	var stat_card := PanelContainer.new()
	var stat_sb := UiTheme.make_box(rc_bg, rc_bd, 12, rc_bw)
	stat_sb.set_content_margin_all(10)
	stat_card.add_theme_stylebox_override("panel", stat_sb)
	rail.add_child(stat_card)

	var stat_vb := VBoxContainer.new()
	stat_vb.add_theme_constant_override("separation", 8)
	stat_card.add_child(stat_vb)

	var armor := _armor_bar(m, Vector2(0, 22))
	m.bankroll_bar = armor["bar"]
	m.bankroll_ins_bar = armor["ins"]
	m.bankroll_bar_text = m._style_bar(m.bankroll_bar, m.C_GOLD)
	stat_vb.add_child(armor["wrap"])

	var chips_hdr := HBoxContainer.new()
	chips_hdr.add_theme_constant_override("separation", 6)
	stat_vb.add_child(chips_hdr)

	var chips_title := Label.new()
	chips_title.text = "可用筹码"
	chips_title.add_theme_font_size_override("font_size", 12)
	chips_title.add_theme_color_override("font_color", m.C_TEXT_DIM)
	chips_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chips_hdr.add_child(chips_title)

	m.chips_label = Label.new()
	m.chips_label.add_theme_color_override("font_color", Color("#56F09D"))
	m.chips_label.add_theme_font_size_override("font_size", 12)
	m.chips_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	chips_hdr.add_child(m.chips_label)

	var dots_row := HBoxContainer.new()
	dots_row.add_theme_constant_override("separation", 5)
	dots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dots_row.custom_minimum_size = Vector2(0, 18)
	stat_vb.add_child(dots_row)
	m.chips_dots_row = dots_row

	# 4) 本局收益（收纳在左侧栏）
	var loot_card := PanelContainer.new()
	var loot_sb := UiTheme.make_box(rc_bg, rc_bd, 12, rc_bw)
	loot_sb.set_content_margin_all(8)
	loot_card.add_theme_stylebox_override("panel", loot_sb)
	rail.add_child(loot_card)

	m.loot_panel = VBoxContainer.new()
	m.loot_panel.add_theme_constant_override("separation", 0)
	m.loot_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loot_card.add_child(m.loot_panel)

	var loot_row := HBoxContainer.new()
	loot_row.add_theme_constant_override("separation", 6)
	m.loot_panel.add_child(loot_row)

	var loot_caption := Label.new()
	loot_caption.text = "本局收益"
	loot_caption.add_theme_font_size_override("font_size", 12)
	loot_caption.add_theme_color_override("font_color", m.C_TEXT_DIM)
	loot_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loot_caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	loot_row.add_child(loot_caption)

	m.loot_value_label = Label.new()
	m.loot_value_label.text = "+0"
	m.loot_value_label.add_theme_font_size_override("font_size", 22)
	m.loot_value_label.add_theme_color_override("font_color", m.C_GOLD)
	loot_row.add_child(m.loot_value_label)

	m.loot_cards_label = Label.new()
	m.loot_cards_label.text = "战利品 0 张"
	m.loot_cards_label.add_theme_font_size_override("font_size", 11)
	m.loot_cards_label.add_theme_color_override("font_color", Color("#72E8A6"))
	m.loot_panel.add_child(m.loot_cards_label)

	var rail_sp := Control.new()
	rail_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail.add_child(rail_sp)

	# 5) 实体赌场筹码押注行（3 枚圆形筹码）
	var bet_title := Label.new()
	bet_title.text = "选择押注筹码"
	bet_title.add_theme_font_size_override("font_size", 12)
	bet_title.add_theme_color_override("font_color", m.C_TEXT_DIM)
	bet_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rail.add_child(bet_title)

	var chips_row := HBoxContainer.new()
	chips_row.add_theme_constant_override("separation", 8)
	chips_row.alignment = BoxContainer.ALIGNMENT_CENTER
	rail.add_child(chips_row)
	for i in range(1, GameData.MAX_BET + 1):
		chips_row.add_child(m.bet_ui.make_card(i))

	# 6) 收手行动按钮（跟随主题：黑金沙龙为红金推杆 / 哥特星盘为椭圆鎏金环）
	m.end_turn_button = Button.new()
	m.end_turn_button.text = "收手"
	m.end_turn_button.custom_minimum_size = Vector2(0, 52)
	m.end_turn_button.tooltip_text = "结束你的回合并把倍率结算成伤害。括号里是这一下会打出多少。"
	m.end_turn_button.add_theme_font_size_override("font_size", 19)
	var cta_r := int(UiTheme.v("cta_radius", 12))
	var cta_sh_sz := int(UiTheme.v("cta_shadow_size", 0))
	var cta_sh_off := Vector2(0, float(UiTheme.v("cta_shadow_offset_y", 5)))
	var cta_sh_col := UiTheme.c("cta_shadow", Color("#57110C"))
	var cta_bd := UiTheme.c("cta_border", Color("#F7E2A4"))
	var btn_norm := UiTheme.make_box(UiTheme.c("cta_bg", Color("#C53429")), cta_bd, cta_r, 2)
	btn_norm.shadow_color = cta_sh_col
	btn_norm.shadow_size = cta_sh_sz
	btn_norm.shadow_offset = cta_sh_off
	var btn_hov := UiTheme.make_box(UiTheme.c("cta_hover", Color("#DB4236")), Color("#FFF4CC"), cta_r, 2)
	btn_hov.shadow_color = cta_sh_col
	btn_hov.shadow_size = cta_sh_sz
	btn_hov.shadow_offset = cta_sh_off
	var btn_prs := UiTheme.make_box(UiTheme.c("cta_pressed", Color("#962219")), cta_bd, cta_r, 2)
	btn_prs.shadow_color = cta_sh_col
	btn_prs.shadow_size = maxi(0, cta_sh_sz / 2)
	btn_prs.shadow_offset = Vector2(0, minf(2.0, cta_sh_off.y))
	m.end_turn_button.add_theme_stylebox_override("normal", btn_norm)
	m.end_turn_button.add_theme_stylebox_override("hover", btn_hov)
	m.end_turn_button.add_theme_stylebox_override("pressed", btn_prs)
	m.end_turn_button.add_theme_color_override("font_color", Color("#FFF8E8"))
	m.end_turn_button.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	m.end_turn_button.pressed.connect(m._on_end_turn_pressed)
	rail.add_child(m.end_turn_button)

	# ============================================================
	#  右侧：全开放红木镶金边绿绒赌桌
	# ============================================================
	var table_wrap := Control.new()
	table_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(table_wrap)

	m.table_felt = TableFelt.new()
	m.table_felt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table_wrap.add_child(m.table_felt)
	m.table_felt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var table_margin := MarginContainer.new()
	table_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	table_margin.add_theme_constant_override("margin_left", 36)
	table_margin.add_theme_constant_override("margin_right", 36)
	table_margin.add_theme_constant_override("margin_top", 26)
	table_margin.add_theme_constant_override("margin_bottom", 22)
	table_wrap.add_child(table_margin)

	var table_vb := VBoxContainer.new()
	table_vb.add_theme_constant_override("separation", 6)
	table_margin.add_child(table_vb)

	# ---- 顶部：无框庄家对坐席位 + 右上角紧凑工具钮 ----
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	table_vb.add_child(top_bar)

	m.dealer_area = Control.new()
	m.dealer_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.dealer_area.custom_minimum_size = Vector2(0, 178)
	top_bar.add_child(m.dealer_area)

	var dealer_row := HBoxContainer.new()
	dealer_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dealer_row.add_theme_constant_override("separation", 14)
	m.dealer_area.add_child(dealer_row)

	m.dealer_portrait_box = Control.new()
	m.dealer_portrait_box.custom_minimum_size = Vector2(90, 120)
	m.dealer_portrait_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dealer_row.add_child(m.dealer_portrait_box)

	var dealer_vb := VBoxContainer.new()
	dealer_vb.add_theme_constant_override("separation", 8)
	dealer_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dealer_row.add_child(dealer_vb)

	var dealer_top := HBoxContainer.new()
	dealer_top.add_theme_constant_override("separation", 12)
	dealer_vb.add_child(dealer_top)

	m.dealer_name_label = Label.new()
	m.dealer_name_label.add_theme_font_size_override("font_size", 19)
	m.dealer_name_label.add_theme_color_override("font_color", Color("#FFB5A8"))
	dealer_top.add_child(m.dealer_name_label)

	var dealer_armor := _armor_bar(m, Vector2(0, 22))
	m.dealer_bar = dealer_armor["bar"]
	m.dealer_ins_bar = dealer_armor["ins"]
	m.dealer_bar_text = m._style_bar(m.dealer_bar, m.C_DEALER)
	dealer_top.add_child(dealer_armor["wrap"])

	m.dealer_info_label = Label.new()
	m.dealer_info_label.add_theme_font_size_override("font_size", 14)
	m.dealer_info_label.add_theme_color_override("font_color", Color("#E8CCB8"))
	dealer_top.add_child(m.dealer_info_label)

	m.dealer_hand_row = Control.new()
	m.dealer_hand_row.custom_minimum_size = Vector2(0, 134)
	m.dealer_hand_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.dealer_hand_row.resized.connect(m._layout_dealer_hand)
	dealer_vb.add_child(m.dealer_hand_row)

	# 右上角：牌组 + 设置 紧凑浮钮
	var tools_vb := VBoxContainer.new()
	tools_vb.add_theme_constant_override("separation", 6)
	tools_vb.alignment = BoxContainer.ALIGNMENT_BEGIN
	top_bar.add_child(tools_vb)

	var tools_row := HBoxContainer.new()
	tools_row.add_theme_constant_override("separation", 8)
	tools_vb.add_child(tools_row)

	m.deck_btn = Button.new()
	m.deck_btn.text = "牌组"
	m.deck_btn.tooltip_text = "本局牌组与战利品"
	m.deck_btn.custom_minimum_size = Vector2(68, 34)
	m.deck_btn.add_theme_font_size_override("font_size", 14)
	m.deck_btn.pressed.connect(m._open_run_deck)
	tools_row.add_child(m.deck_btn)

	var gear := Button.new()
	gear.text = "⚙"
	gear.tooltip_text = "设置"
	gear.custom_minimum_size = Vector2(38, 34)
	gear.add_theme_font_size_override("font_size", 18)
	gear.pressed.connect(m._open_settings_overlay)
	tools_row.add_child(gear)

	# ---- 日志：单行轻量 ticker ----
	m.log_box = RichTextLabel.new()
	m.log_box.bbcode_enabled = false
	m.log_box.visible = false
	m.add_child(m.log_box)
	m.log_box.custom_minimum_size = Vector2.ZERO

	m.log_line = Label.new()
	m.log_line.add_theme_font_size_override("font_size", 14)
	m.log_line.add_theme_color_override("font_color", Color(0.84, 0.88, 0.84, 0.72))
	m.log_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.log_line.custom_minimum_size = Vector2(0, 20)
	m.log_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table_vb.add_child(m.log_line)

	# ---- 手牌区（开阔舒展在赌桌中央）----
	m.hand_row = Control.new()
	m.hand_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.hand_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.hand_row.resized.connect(m._layout_hand)
	table_vb.add_child(m.hand_row)

	# ---- 特效层 ----
	m.juice.setup(m)

	# ---- 音效 ----
	Sfx.setup(m)

	# ---- 骰子判定层 ----
	var dice_layer := CenterContainer.new()
	dice_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dice_layer.offset_top = -20.0
	dice_layer.offset_bottom = -20.0
	dice_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dice_layer.z_index = m.Z_TOOLTIP
	m.add_child(dice_layer)

	m.dice_tray = PanelContainer.new()
	m.dice_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tray_style: StyleBoxFlat = m._make_box(
		UiTheme.c("dice_tray_bg", Color(0.03, 0.06, 0.05, 0.96)),
		UiTheme.c("dice_tray_border", m.C_GOLD),
		int(UiTheme.v("modal_radius", 18)),
		2
	)
	tray_style.set_content_margin_all(14)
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
	ov_style.bg_color = Color(0.02, 0.05, 0.04, 0.975)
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

	var r := int(round(maxf(min_size.y, 18.0) * 0.5))

	var bg := Panel.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_theme_stylebox_override("panel",
		UiTheme.make_box(Color(0, 0, 0, 0.55), Color(1, 1, 1, 0.10), r, 1))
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
		UiTheme.make_box(Color(0.37, 0.56, 0.77, 0.55), Color(0, 0, 0, 0), r, 0))
	ins.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	wrap.add_child(ins)

	return {"wrap": wrap, "bar": bar, "ins": ins}
