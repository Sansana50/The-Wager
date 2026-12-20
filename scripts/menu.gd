extends Control

const UiTheme = preload("res://scripts/ui_theme.gd")
const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")
const Settings = preload("res://scripts/settings.gd")
const Pad = preload("res://scripts/pad.gd")
const PadHints = preload("res://scripts/pad_hints.gd")
const TouchHelper = preload("res://scripts/touch_helper.gd")
const SwitchCompat = preload("res://scripts/switch_compat.gd")
const Sfx = preload("res://scripts/sfx.gd")
const CardView = preload("res://scripts/card_view.gd")
const MenuStage = preload("res://scripts/menu_stage.gd")

var _title: Label
var _stage: MenuStage = null
var _showcase_cards: Array = []
var _dealer_tag: Label = null
var _fee_pill: PanelContainer = null
var _shimmer_rect: ColorRect = null


var _tut_layer: Control = null   # 教学局的二级菜单，同一时刻只允许一个
var _vault_layer: Control = null # 牌库的二级菜单
var _focus_back: Control = null  # 打开二级面板前的焦点，关掉时还给它（手柄要有落点）

# 秘籍 1：↑↑↓↓←→←→ABAB —— 在主页敲出来直接送一张彩蛋「底牌」（限领一张，弹出获得动画）。
const CHEAT_ACE_SEQ := [
	KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN,
	KEY_LEFT, KEY_RIGHT, KEY_LEFT, KEY_RIGHT,
	KEY_A, KEY_B, KEY_A, KEY_B,
]
var _cheat_pos := 0
var _pad_cheat_pos := 0
const PAD_CHEAT_SEQ: Array[StringName] = [
	&"ui_up", &"ui_up", &"ui_down", &"ui_down",
	&"ui_left", &"ui_right", &"ui_left", &"ui_right",
	&"ui_accept", &"ui_cancel", &"ui_accept", &"ui_cancel",
]


# 纯代码矢量绘制精致齿轮（不依赖字体符号 ⚙，全平台绝不乱码）
class GearIcon extends Control:
	var icon_color := Color("#F7E2A4")

	func _draw() -> void:
		var c := size * 0.5
		var r_out := minf(size.x, size.y) * 0.34
		var r_in := r_out * 0.68
		var r_hole := r_out * 0.28
		for i in 8:
			var a := float(i) * TAU / 8.0
			var p1 := c + Vector2(cos(a), sin(a)) * (r_in * 0.92)
			var p2 := c + Vector2(cos(a), sin(a)) * (r_out * 1.15)
			draw_line(p1, p2, icon_color, 3.2, true)
		draw_arc(c, r_in, 0.0, TAU, 24, icon_color, 2.8, true)
		draw_circle(c, r_hole, icon_color)


func _attach_gear_icon(btn: Button, col: Color) -> void:
	btn.text = ""
	var ic := GearIcon.new()
	ic.icon_color = col
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.add_child(ic)


func _ready() -> void:
	# 手柄：主页也要能用（方向键/A/B）。布局按设备名自动判断。
	Pad.register()
	Pad.watch_connection()
	PadHints.attach(self, [
		["pad_nav", "移动"],
		["ui_accept", "确认"],
		["ui_cancel", "返回"],
		["pad_menu", "设置"],
	])
	TouchHelper.attach(self, func() -> void:
		if _vault_layer != null and is_instance_valid(_vault_layer):
			_close_vault_menu()
		elif _tut_layer != null and is_instance_valid(_tut_layer):
			_close_tutorial_menu()
		else:
			TouchHelper.show_exit_confirm(self))
	Settings.ensure_loaded()
	SwitchCompat.apply_runtime_perf(get_viewport())
	if "shotmenu_astrolabe" in OS.get_cmdline_user_args():
		Settings.theme = "astrolabe"
	elif "shotmenu_ukiyo" in OS.get_cmdline_user_args():
		Settings.theme = "ukiyo"
	Settings.apply_theme()
	theme = UiTheme.build_theme()
	Sfx.setup(self)
	UiTheme.add_background(self)
	Settings.apply_display()
	if not get_tree().root.size_changed.is_connected(Settings.apply_scale):
		get_tree().root.size_changed.connect(Settings.apply_scale)
	if "shotcheat" in OS.get_cmdline_user_args():
		Profile.disable_persistence()
	else:
		Profile.enable_persistence()
	Profile.mode = Settings.default_mode
	if "shotresume" in OS.get_cmdline_user_args():
		# 截图专用：造一局进行中的状态，好让「继续上一局」按钮现身（不落盘）
		Profile.run = {
			"mode": Profile.mode, "deck": [], "hp": 72, "loot": 40,
			"loot_cards": [], "augments": [], "stage": 2, "fights": [],
			"fight": 3, "ace": false, "continues": 1,
		}
	_build()
	var _args := OS.get_cmdline_user_args()
	var is_shot := "shot" in _args or "shotresume" in _args or "shottutmenu" in _args or "shotvault" in _args or "shotmenu_astrolabe" in _args or "shotmenu_ukiyo" in _args or "shotcheat" in _args
	var low_gpu := SwitchCompat.is_low_gpu()
	if _stage != null:
		_stage.setup(not is_shot and not low_gpu)
	if is_shot:
		_capture()
	else:
		_polish_title()
		if not low_gpu:
			_start_shimmer()
			_start_showcase_float()
		_fade_in()


func _capture() -> void:
	await get_tree().process_frame
	# `-- shottutmenu`：直接摆开教学局的二级菜单，用来核对两颗课按钮的排布
	if "shottutmenu" in OS.get_cmdline_user_args():
		await get_tree().create_timer(0.2).timeout
		_open_tutorial_menu()
	# `-- shotvault`：摆开「牌库」二级面板，核对四个入口的排布
	if "shotvault" in OS.get_cmdline_user_args():
		await get_tree().process_frame
		_open_vault_menu()
	if "shotcheat" in OS.get_cmdline_user_args():
		await get_tree().process_frame
		_grant_cheat_ace()
		await get_tree().create_timer(0.45).timeout
	await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_png("user://shot.png")
	print("SHOT_SAVED")
	get_tree().quit()


func _build() -> void:
	# 1) 迎宾舞台（沙龙为右侧红木绿绒桌；哥特星盘为居中自转星盘）
	_stage = MenuStage.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_stage)

	var ts := str(UiTheme.v("table_style", "salon"))
	if ts == "genshin":
		_build_genshin()
		return
	if ts == "astrolabe":
		_build_astrolabe(ts)
		return
	if ts == "ukiyo":
		_build_ukiyo()
		return

	# 2) 右侧扇形三张代表塔罗牌 + 顶部入场费胶囊 + THE DEALER 标牌
	_build_showcase()

	# 3) 左侧黑金招牌与街机按钮列
	var outer := MarginContainer.new()
	add_child(outer)
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_theme_constant_override("margin_left", 68)
	outer.add_theme_constant_override("margin_right", 60)
	outer.add_theme_constant_override("margin_top", 48)
	outer.add_theme_constant_override("margin_bottom", 42)

	var apply_outer_margins := func() -> void:
		var ml := clampi(int(round(outer.size.x * 0.055)), 52, 120)
		outer.add_theme_constant_override("margin_left", ml)
	outer.resized.connect(apply_outer_margins)
	apply_outer_margins.call_deferred()

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 11)
	vb.alignment = BoxContainer.ALIGNMENT_BEGIN
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(vb)

	var is_astrolabe := str(UiTheme.v("table_style", "salon")) == "astrolabe"
	var accent := UiTheme.c("accent", UiTheme.C_GOLD)
	var accent_hi := UiTheme.c("accent_hi", UiTheme.C_GOLD_HI)
	var text_dim := UiTheme.c("text_dim", UiTheme.C_TEXT_DIM)

	# 顶部状态小胶囊
	var tag_pill := PanelContainer.new()
	tag_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tag_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag_bg := Color(0.69, 0.49, 0.91, 0.14) if is_astrolabe else Color(accent.r, accent.g, accent.b, 0.13)
	var tag_bd := Color(accent.r, accent.g, accent.b, 0.36)
	var tag_sb := UiTheme.make_box(tag_bg, tag_bd, 99, 1)
	tag_sb.content_margin_left = 12.0
	tag_sb.content_margin_right = 12.0
	tag_sb.content_margin_top = 4.0
	tag_sb.content_margin_bottom = 4.0
	tag_pill.add_theme_stylebox_override("panel", tag_sb)
	vb.add_child(tag_pill)

	var tag_row := HBoxContainer.new()
	tag_row.add_theme_constant_override("separation", 7)
	tag_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_pill.add_child(tag_row)

	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(7, 7)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot_sb := StyleBoxFlat.new()
	dot_sb.bg_color = UiTheme.c("safe", Color("#32D486"))
	dot_sb.set_corner_radius_all(4)
	dot.add_theme_stylebox_override("panel", dot_sb)
	tag_row.add_child(dot)

	var tag_lbl := Label.new()
	var custom_tag := str(UiTheme.v("menu_tagline", ""))
	if custom_tag != "":
		tag_lbl.text = custom_tag.trim_prefix("✦ ")
	else:
		tag_lbl.text = "哥特星盘 · 宿命博弈塔罗" if is_astrolabe else "黑金赌桌 · 风险博弈卡牌"
	tag_lbl.add_theme_font_size_override("font_size", 12)
	tag_lbl.add_theme_color_override("font_color", accent_hi)
	tag_row.add_child(tag_lbl)

	var title := Label.new()
	title.text = "下 注"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_font_override("font", UiTheme.make_font(true))
	title.add_theme_font_size_override("font_size", 68)
	title.add_theme_color_override("font_color", accent_hi)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 5)
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", UiTheme.c("clear_color", Color(0.02, 0.04, 0.03, 0.75)))
	vb.add_child(title)
	_title = title

	var sub := Label.new()
	sub.text = "你和庄家的同一张牌桌。\n他不冒风险，所以你必须冒。"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_constant_override("line_spacing", 4)
	sub.add_theme_color_override("font_color", text_dim)
	vb.add_child(sub)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 18)
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(gap)

	# 按钮列（宽度 316px，对齐方案 A）
	var btn_col := VBoxContainer.new()
	btn_col.add_theme_constant_override("separation", 10)
	btn_col.custom_minimum_size = Vector2(316, 0)
	btn_col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vb.add_child(btn_col)

	# 1) 主按钮：绯红鎏金重型推杆按键（带硬底座阴影 + 扫光）
	var start_btn := Button.new()
	start_btn.text = "开 始 游 戏"
	start_btn.custom_minimum_size = Vector2(316, 56)
	start_btn.add_theme_font_override("font", UiTheme.make_font(true))
	start_btn.add_theme_font_size_override("font_size", 21)
	var cta_r := int(UiTheme.v("cta_radius", 12))
	var cta_sh_sz := int(UiTheme.v("cta_shadow_size", 0))
	var cta_sh_off := Vector2(0, float(UiTheme.v("cta_shadow_offset_y", 5)))
	var cta_sh_col := UiTheme.c("cta_shadow", Color("#52100B"))
	var cta_bd := UiTheme.c("cta_border", Color("#F7E2A4"))
	var sb_norm := UiTheme.make_box(UiTheme.c("cta_bg", Color("#C53429")), cta_bd, cta_r, 2)
	sb_norm.shadow_color = cta_sh_col
	sb_norm.shadow_size = cta_sh_sz
	sb_norm.shadow_offset = cta_sh_off
	var sb_hov := UiTheme.make_box(UiTheme.c("cta_hover", Color("#DB4236")), Color("#FFF4CC"), cta_r, 2)
	sb_hov.shadow_color = cta_sh_col
	sb_hov.shadow_size = cta_sh_sz
	sb_hov.shadow_offset = cta_sh_off
	var sb_prs := UiTheme.make_box(UiTheme.c("cta_pressed", Color("#962219")), cta_bd, cta_r, 2)
	sb_prs.shadow_color = cta_sh_col
	sb_prs.shadow_size = maxi(0, cta_sh_sz / 2)
	sb_prs.shadow_offset = Vector2(0, minf(2.0, cta_sh_off.y))
	start_btn.add_theme_stylebox_override("normal", sb_norm)
	start_btn.add_theme_stylebox_override("hover", sb_hov)
	start_btn.add_theme_stylebox_override("pressed", sb_prs)
	start_btn.add_theme_color_override("font_color", Color("#FFF8E8"))
	start_btn.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	start_btn.pivot_offset = Vector2(158, 28)
	start_btn.mouse_entered.connect(_lift.bind(start_btn, true))
	start_btn.mouse_exited.connect(_lift.bind(start_btn, false))
	start_btn.pressed.connect(_start_game)
	btn_col.add_child(start_btn)

	# 扫光遮罩层（仅在按钮区域内扫过一道斜光）
	var shimmer_clip := Control.new()
	shimmer_clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shimmer_clip.clip_contents = true
	shimmer_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_btn.add_child(shimmer_clip)

	_shimmer_rect = ColorRect.new()
	_shimmer_rect.color = Color(1.0, 0.96, 0.80, 0.22)
	_shimmer_rect.size = Vector2(46, 90)
	_shimmer_rect.position = Vector2(-90, -16)
	_shimmer_rect.rotation = deg_to_rad(20.0)
	_shimmer_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shimmer_clip.add_child(_shimmer_rect)

	# 2) 继续上一局（仅存在进度时显示）
	if Profile.has_run():
		var rs: Dictionary = Profile.run
		var resume_btn := _make_sub_button("继 续 上 一 局", 316, 44,
			"第 %d 阶段 · %d 本金" % [int(rs.get("stage", 1)) + 1, int(rs.get("hp", 0))],
			Color("#FFE9AE"), Color("#72E8A6"))
		resume_btn.tooltip_text = "第 %d 阶段 · 第 %d 场 · 本金 %d" % [
			int(rs.get("stage", 1)) + 1,
			int(rs.get("fight", 0)) + 1,
			int(rs.get("hp", 0)),
		]
		resume_btn.pressed.connect(_resume_game)
		btn_col.add_child(resume_btn)

	# 3) 每日挑战
	var today := GameData.daily_date()
	var daily_done := Profile.daily_done_on(today)
	var daily_title := "每 日 挑 战　%s" % _cn_day(today)
	var daily_badge := "今日已通关" if daily_done else "免入场费"
	var daily_badge_col := Color("#7ED8A0") if daily_done else Color("#FFF2C2")
	var daily_btn := _make_sub_button(daily_title, 316, 46, daily_badge, Color("#F7E2A4"), daily_badge_col, true)
	daily_btn.tooltip_text = "同一天所有人同一副牌序。今天首次撤离通关额外 +%d 金，免入场费。" % GameData.DAILY_BONUS
	daily_btn.pressed.connect(_start_daily)
	btn_col.add_child(daily_btn)

	# 4) 教学局
	var tut_btn := _make_sub_button("教 学 局", 316, 42, "快速上手", Color("#DFDAD0"), UiTheme.C_TEXT_DIM)
	tut_btn.tooltip_text = "两节短课，每节只打一场。不用担心输 —— 教学局不扣钱也不丢牌组"
	tut_btn.pressed.connect(_open_tutorial_menu)
	btn_col.add_child(tut_btn)

	# 5) 牌库 / 图鉴
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.custom_minimum_size = Vector2(316, 42)
	btn_col.add_child(row)

	var vault_btn := _make_button("牌 库", 153, 42, Control.SIZE_EXPAND_FILL)
	vault_btn.tooltip_text = "卡组 · 卡店 · 合成 · 当铺"
	vault_btn.pressed.connect(_open_vault_menu)
	row.add_child(vault_btn)

	var codex_btn := _make_button("图 鉴", 153, 42, Control.SIZE_EXPAND_FILL)
	codex_btn.pressed.connect(_open_codex)
	row.add_child(codex_btn)

	var bottom_gap := Control.new()
	bottom_gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bottom_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(bottom_gap)

	# ---- 左下角战绩徽章条（黑金圆角胶囊框）----
	var badge_panel := PanelContainer.new()
	badge_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_sb := UiTheme.make_box(UiTheme.c("panel_card", Color(0.027, 0.071, 0.055, 0.90)), UiTheme.c("panel_edge", UiTheme.C_PANEL_EDGE), int(UiTheme.v("panel_radius", 12)), 1)
	badge_sb.content_margin_left = 14.0
	badge_sb.content_margin_right = 14.0
	badge_sb.content_margin_top = 8.0
	badge_sb.content_margin_bottom = 8.0
	badge_panel.add_theme_stylebox_override("panel", badge_sb)
	vb.add_child(badge_panel)

	var status := HBoxContainer.new()
	status.add_theme_constant_override("separation", 12)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_panel.add_child(status)

	var gold_dot := Panel.new()
	gold_dot.custom_minimum_size = Vector2(9, 9)
	gold_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var gd_sb := StyleBoxFlat.new()
	gd_sb.bg_color = UiTheme.C_GOLD
	gd_sb.set_corner_radius_all(5)
	gold_dot.add_theme_stylebox_override("panel", gd_sb)
	status.add_child(gold_dot)

	var bank_lbl := Label.new()
	bank_lbl.text = "银行 %d" % Profile.bank
	bank_lbl.add_theme_font_size_override("font_size", 14)
	bank_lbl.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	status.add_child(bank_lbl)

	if Profile.best_score > 0:
		_add_sep(status)
		var best_lbl := Label.new()
		best_lbl.text = "最高 %d" % Profile.best_score
		best_lbl.add_theme_font_size_override("font_size", 14)
		best_lbl.add_theme_color_override("font_color", Color("#FFF2C2"))
		status.add_child(best_lbl)

	if Profile.streak > 0:
		_add_sep(status)
		var stk_lbl := Label.new()
		stk_lbl.text = "连胜 %d" % Profile.streak
		stk_lbl.add_theme_font_size_override("font_size", 14)
		stk_lbl.add_theme_color_override("font_color", Color("#32D486"))
		status.add_child(stk_lbl)

	# ---- 右上角小齿轮（黑金圆角按钮，保持最上层）----
	var gear := Button.new()
	_attach_gear_icon(gear, accent_hi)
	gear.tooltip_text = "设置"
	gear.add_theme_font_size_override("font_size", 20)
	var card_bg := UiTheme.c("panel_card", Color(0.04, 0.10, 0.08, 0.90))
	var card_hov := card_bg.lightened(0.08)
	var card_prs := card_bg.lightened(0.04)
	gear.add_theme_stylebox_override("normal", UiTheme.make_box(card_bg, Color(accent.r, accent.g, accent.b, 0.40), 99 if is_astrolabe else 11, 1))
	gear.add_theme_stylebox_override("hover", UiTheme.make_box(card_hov, accent_hi, 99 if is_astrolabe else 11, 1))
	gear.add_theme_stylebox_override("pressed", UiTheme.make_box(card_prs, accent, 99 if is_astrolabe else 11, 1))
	gear.add_theme_color_override("font_color", accent_hi)
	gear.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	gear.offset_left = -66.0
	gear.offset_top = 22.0
	gear.offset_right = -22.0
	gear.offset_bottom = 66.0
	gear.pressed.connect(_open_settings)
	add_child(gear)

	start_btn.grab_focus()


func _build_genshin() -> void:
	var accent := UiTheme.c("accent", UiTheme.C_GOLD)
	var accent_hi := UiTheme.c("accent_hi", UiTheme.C_GOLD_HI)
	var text_dim := UiTheme.c("text_dim", UiTheme.C_TEXT_DIM)

	# 1) 左半屏八角舞台上的七圣代表卡扇形（0.82x）
	var cv := CardView.new(self)
	var specs := [
		{"card": GameData.make_card("press", 3, ""), "rot": -12.0, "dx": -118.0, "dy": 14.0, "z": 1},
		{"card": GameData.make_card("guard", 2, ""), "rot": 12.0, "dx": 118.0, "dy": 14.0, "z": 2},
		{"card": GameData.make_card("ace", 3, ""), "rot": 0.0, "dx": 0.0, "dy": -12.0, "z": 4},
	]
	_showcase_cards.clear()
	for sp in specs:
		var c: Control = cv.make_card(sp["card"], func() -> void: pass, Callable(), 0.82)
		c.pivot_offset = c.custom_minimum_size * 0.5
		c.rotation_degrees = float(sp["rot"])
		c.z_index = int(sp["z"])
		add_child(c)
		var entry := {
			"node": c, "rot": float(sp["rot"]),
			"dx": float(sp["dx"]), "dy": float(sp["dy"]), "z": int(sp["z"]),
			"hovered": false, "base_pos": Vector2.ZERO,
		}
		c.mouse_entered.connect(func() -> void: _on_showcase_hover(entry, true))
		c.mouse_exited.connect(func() -> void: _on_showcase_hover(entry, false))
		_showcase_cards.append(entry)

	_dealer_tag = Label.new()
	_dealer_tag.text = "提 瓦 特 · 猫 尾 酒 馆"
	_dealer_tag.add_theme_font_size_override("font_size", 11)
	_dealer_tag.add_theme_color_override("font_color", Color(accent.r, accent.g, accent.b, 0.85))
	_dealer_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dealer_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dealer_tag)

	_fee_pill = PanelContainer.new()
	_fee_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fee_sb := UiTheme.make_box(UiTheme.c("panel_card"), Color(accent.r, accent.g, accent.b, 0.40), 4, 1)
	fee_sb.content_margin_left = 14.0
	fee_sb.content_margin_right = 14.0
	fee_sb.content_margin_top = 6.0
	fee_sb.content_margin_bottom = 6.0
	_fee_pill.add_theme_stylebox_override("panel", fee_sb)
	var fee_lbl := Label.new()
	fee_lbl.text = "入场费：新手免费 · 普通 %d · 困难 %d" % [
		GameData.mode_fee(GameData.MODE_NORMAL),
		GameData.mode_fee(GameData.MODE_HARD),
	]
	fee_lbl.add_theme_font_size_override("font_size", 12)
	fee_lbl.add_theme_color_override("font_color", text_dim)
	_fee_pill.add_child(fee_lbl)
	add_child(_fee_pill)

	resized.connect(_layout_showcase)
	_layout_showcase.call_deferred()

	# 2) 右半屏：七圣冒险瓦片矩阵（1 张大主卡 + 2×2 宫格瓦片）
	var outer := MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_theme_constant_override("margin_left", 48)
	outer.add_theme_constant_override("margin_right", 52)
	outer.add_theme_constant_override("margin_top", 40)
	outer.add_theme_constant_override("margin_bottom", 36)
	add_child(outer)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(hbox)

	var left_stage_sp := Control.new()
	left_stage_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_stage_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(left_stage_sp)

	var right_col := VBoxContainer.new()
	right_col.custom_minimum_size = Vector2(510, 0)
	right_col.alignment = BoxContainer.ALIGNMENT_CENTER
	right_col.add_theme_constant_override("separation", 16)
	hbox.add_child(right_col)

	var hdr := VBoxContainer.new()
	hdr.add_theme_constant_override("separation", 4)
	right_col.add_child(hdr)

	_title = Label.new()
	_title.text = "下 注 · 七圣提瓦特"
	_title.add_theme_font_override("font", UiTheme.make_font(true))
	_title.add_theme_font_size_override("font_size", 36)
	_title.add_theme_color_override("font_color", accent_hi)
	hdr.add_child(_title)

	var sub_lbl := Label.new()
	sub_lbl.text = "✦ 七圣召唤 · 元素与风险的牌桌博弈"
	sub_lbl.add_theme_font_size_override("font_size", 13)
	sub_lbl.add_theme_color_override("font_color", text_dim)
	hdr.add_child(sub_lbl)

	# 超大主视觉启动卡
	var start_btn := Button.new()
	start_btn.text = "✦ 开始七圣对局\n进入提瓦特牌桌"
	start_btn.custom_minimum_size = Vector2(510, 96)
	start_btn.add_theme_font_override("font", UiTheme.make_font(true))
	start_btn.add_theme_font_size_override("font_size", 20)
	start_btn.add_theme_stylebox_override("normal", UiTheme.make_box(UiTheme.c("cta_bg"), UiTheme.c("cta_border"), 6, 2))
	start_btn.add_theme_stylebox_override("hover", UiTheme.make_box(UiTheme.c("cta_hover"), Color("#FFFFFF"), 6, 2))
	start_btn.add_theme_stylebox_override("pressed", UiTheme.make_box(UiTheme.c("cta_pressed"), UiTheme.c("cta_border"), 6, 2))
	start_btn.add_theme_color_override("font_color", accent_hi)
	start_btn.pressed.connect(_start_game)
	right_col.add_child(start_btn)

	if Profile.has_run():
		var rb := _make_button("✦ 继续未完对局", 510, 48)
		rb.pressed.connect(_resume_game)
		right_col.add_child(rb)

	# 2×2 冒险瓦片宫格
	var tile_grid := GridContainer.new()
	tile_grid.columns = 2
	tile_grid.add_theme_constant_override("h_separation", 14)
	tile_grid.add_theme_constant_override("v_separation", 14)
	right_col.add_child(tile_grid)

	var today := GameData.daily_date()
	var d_sub := "今日已通关" if Profile.daily_done_on(today) else "免入场费 · +%d金" % GameData.DAILY_BONUS
	var tiles := [
		["每日挑战", d_sub, _start_daily],
		["教学局", "三课快速上手", _open_tutorial_menu],
		["牌 库", "卡组 / 商店 / 当铺", _open_vault_menu],
		["图 鉴", "卡牌 / 账本 / 成就", _open_codex],
	]
	for t in tiles:
		var tb := Button.new()
		tb.text = "%s\n%s" % [t[0], t[1]]
		tb.custom_minimum_size = Vector2(248, 86)
		tb.add_theme_font_override("font", UiTheme.make_font(true))
		tb.add_theme_font_size_override("font_size", 15)
		tb.add_theme_stylebox_override("normal", UiTheme.make_box(Color(0.055, 0.10, 0.20, 0.92), Color(accent.r, accent.g, accent.b, 0.45), 6, 1))
		tb.add_theme_stylebox_override("hover", UiTheme.make_box(Color(0.09, 0.16, 0.30, 0.96), accent_hi, 6, 2))
		tb.add_theme_stylebox_override("pressed", UiTheme.make_box(Color(0.04, 0.08, 0.16, 0.96), accent, 6, 1))
		tb.add_theme_color_override("font_color", accent_hi)
		tb.pressed.connect(t[2])
		tile_grid.add_child(tb)

	# 牌手档案铭牌
	var stat_panel := PanelContainer.new()
	var sp_sb := UiTheme.make_box(Color(0.04, 0.08, 0.16, 0.86), Color(accent.r, accent.g, accent.b, 0.32), 6, 1)
	sp_sb.set_content_margin_all(10)
	stat_panel.add_theme_stylebox_override("panel", sp_sb)
	right_col.add_child(stat_panel)

	var stat_lbl := Label.new()
	stat_lbl.text = "摩拉 %d　｜　最高分 %d　｜　连胜 %d" % [Profile.bank, Profile.best_score, Profile.streak]
	stat_lbl.add_theme_font_size_override("font_size", 14)
	stat_lbl.add_theme_color_override("font_color", text_dim)
	stat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stat_panel.add_child(stat_lbl)

	# 右上角设置齿轮（保持最后一个子节点在最上层）
	var gear := Button.new()
	_attach_gear_icon(gear, accent_hi)
	gear.tooltip_text = "设置"
	gear.add_theme_font_size_override("font_size", 20)
	var g_bg := UiTheme.c("panel_card")
	gear.add_theme_stylebox_override("normal", UiTheme.make_box(g_bg, Color(accent.r, accent.g, accent.b, 0.45), 6, 1))
	gear.add_theme_stylebox_override("hover", UiTheme.make_box(g_bg.lightened(0.08), accent_hi, 6, 1))
	gear.add_theme_stylebox_override("pressed", UiTheme.make_box(g_bg.lightened(0.04), accent, 6, 1))
	gear.add_theme_color_override("font_color", accent_hi)
	gear.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	gear.offset_left = -66.0
	gear.offset_top = 20.0
	gear.offset_right = -22.0
	gear.offset_bottom = 64.0
	gear.pressed.connect(_open_settings)
	add_child(gear)

	start_btn.grab_focus()


func _build_astrolabe(ts := "astrolabe") -> void:
	var is_ukiyo := ts == "ukiyo"
	var accent := UiTheme.c("accent", UiTheme.C_GOLD)
	var accent_hi := UiTheme.c("accent_hi", UiTheme.C_GOLD_HI)
	var text_dim := UiTheme.c("text_dim", UiTheme.C_TEXT_DIM)
	var pill_r := 4 if is_ukiyo else 99
	var btn_r := int(UiTheme.v("btn_radius", 4 if is_ukiyo else 99))
	var cta_r := int(UiTheme.v("cta_radius", 6 if is_ukiyo else 999))

	# 1) 中央扇形塔罗牌展示（缩放 0.78，居中在星盘内部）
	var cv := CardView.new(self)
	var specs := [
		{"card": GameData.make_card("press", 3, ""), "rot": -12.0, "dx": -110.0, "dy": 14.0, "z": 1},
		{"card": GameData.make_card("guard", 2, ""), "rot": 12.0, "dx": 110.0, "dy": 14.0, "z": 2},
		{"card": GameData.make_card("ace", 3, ""), "rot": 0.0, "dx": 0.0, "dy": -12.0, "z": 4},
	]
	_showcase_cards.clear()
	for sp in specs:
		var c: Control = cv.make_card(sp["card"], func() -> void: pass, Callable(), 0.78)
		c.pivot_offset = c.custom_minimum_size * 0.5
		c.rotation_degrees = float(sp["rot"])
		c.z_index = int(sp["z"])
		add_child(c)
		var entry := {
			"node": c, "rot": float(sp["rot"]),
			"dx": float(sp["dx"]), "dy": float(sp["dy"]), "z": int(sp["z"]),
			"hovered": false, "base_pos": Vector2.ZERO,
		}
		c.mouse_entered.connect(func() -> void: _on_showcase_hover(entry, true))
		c.mouse_exited.connect(func() -> void: _on_showcase_hover(entry, false))
		_showcase_cards.append(entry)

	# 顶部入场费胶囊 + 庄家标签
	_fee_pill = PanelContainer.new()
	_fee_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fee_sb := UiTheme.make_box(UiTheme.c("panel_card"), Color(accent.r, accent.g, accent.b, 0.30 if is_ukiyo else 0.25), pill_r, 1)
	fee_sb.content_margin_left = 14.0
	fee_sb.content_margin_right = 14.0
	fee_sb.content_margin_top = 5.0
	fee_sb.content_margin_bottom = 5.0
	_fee_pill.add_theme_stylebox_override("panel", fee_sb)
	var fee_lbl := Label.new()
	fee_lbl.text = "入场费：新手免费 · 普通 %d · 困难 %d" % [
		GameData.mode_fee(GameData.MODE_NORMAL),
		GameData.mode_fee(GameData.MODE_HARD),
	]
	fee_lbl.add_theme_font_size_override("font_size", 12)
	fee_lbl.add_theme_color_override("font_color", text_dim)
	_fee_pill.add_child(fee_lbl)
	add_child(_fee_pill)

	_dealer_tag = Label.new()
	_dealer_tag.text = "宿 命 星 盘 · 庄 家"
	_dealer_tag.add_theme_font_size_override("font_size", 10)
	_dealer_tag.add_theme_color_override("font_color", Color(accent.r, accent.g, accent.b, 0.72))
	_dealer_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dealer_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dealer_tag)

	resized.connect(_layout_showcase)
	_layout_showcase.call_deferred()

	# 2) 居中对称主框架（上：左上胶囊与战绩 / 中：居中标题与塔罗 / 下：居中椭圆金环与横排祭坛按钮）
	var outer := MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_theme_constant_override("margin_left", 32)
	outer.add_theme_constant_override("margin_right", 32)
	outer.add_theme_constant_override("margin_top", 22)
	outer.add_theme_constant_override("margin_bottom", 32)
	add_child(outer)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 8)
	main_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(main_vb)

	# 顶栏左侧：主题标签 + 银行战绩
	var top_left := HBoxContainer.new()
	top_left.add_theme_constant_override("separation", 10)
	top_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vb.add_child(top_left)

	var tag_pill := PanelContainer.new()
	tag_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag_bg := Color(0.85, 0.22, 0.16, 0.22) if is_ukiyo else Color(0.69, 0.49, 0.91, 0.14)
	var tag_sb := UiTheme.make_box(tag_bg, Color(accent.r, accent.g, accent.b, 0.42 if is_ukiyo else 0.36), pill_r, 1)
	tag_sb.content_margin_left = 12.0
	tag_sb.content_margin_right = 12.0
	tag_sb.content_margin_top = 4.0
	tag_sb.content_margin_bottom = 4.0
	tag_pill.add_theme_stylebox_override("panel", tag_sb)
	top_left.add_child(tag_pill)

	var tag_lbl := Label.new()
	tag_lbl.text = str(UiTheme.v("menu_tagline", "✦ 哥特星盘 · 宿命博弈塔罗"))
	tag_lbl.add_theme_font_size_override("font_size", 12)
	tag_lbl.add_theme_color_override("font_color", accent_hi)
	tag_pill.add_child(tag_lbl)

	var bank_pill := PanelContainer.new()
	bank_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b_sb := UiTheme.make_box(UiTheme.c("panel_card"), Color(accent.r, accent.g, accent.b, 0.30 if is_ukiyo else 0.25), pill_r, 1)
	b_sb.content_margin_left = 12.0
	b_sb.content_margin_right = 12.0
	b_sb.content_margin_top = 4.0
	b_sb.content_margin_bottom = 4.0
	bank_pill.add_theme_stylebox_override("panel", b_sb)
	top_left.add_child(bank_pill)

	var status_txt := "银行 %d" % Profile.bank
	if Profile.best_score > 0:
		status_txt += "  |  最高 %d" % Profile.best_score
	if Profile.streak > 0:
		status_txt += "  |  连胜 %d" % Profile.streak
	var bank_lbl := Label.new()
	bank_lbl.text = status_txt
	bank_lbl.add_theme_font_size_override("font_size", 12)
	bank_lbl.add_theme_color_override("font_color", accent_hi)
	bank_pill.add_child(bank_lbl)

	# 顶部留白（让出顶端 THE DEALER 徽章），居中大标题
	var top_sp := Control.new()
	top_sp.custom_minimum_size = Vector2(0, 48)
	top_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vb.add_child(top_sp)

	var title := Label.new()
	title.text = "下  注"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", UiTheme.make_font(true))
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", accent_hi)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.78))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 4)
	title.add_theme_constant_override("outline_size", 8)
	title.add_theme_color_override("font_outline_color", UiTheme.c("clear_color"))
	main_vb.add_child(title)
	_title = title

	var sub := Label.new()
	sub.text = "百鬼花札牌桌 · 他不冒风险，所以你必须冒" if is_ukiyo else "你和庄家的同一张牌桌 · 他不冒风险，所以你必须冒"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", text_dim)
	main_vb.add_child(sub)

	# 中央留白给扇形塔罗牌展示区
	var mid_sp := Control.new()
	mid_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vb.add_child(mid_sp)

	# 底部居中：主椭圆金环按钮 + 横排次级入口
	var start_center := CenterContainer.new()
	start_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vb.add_child(start_center)

	var start_btn := Button.new()
	start_btn.text = "开 始 游 戏"
	start_btn.custom_minimum_size = Vector2(300, 52)
	start_btn.add_theme_font_override("font", UiTheme.make_font(true))
	start_btn.add_theme_font_size_override("font_size", 20)
	var cta_bd := UiTheme.c("cta_border", accent_hi)
	var cta_sh := UiTheme.c("cta_shadow", Color(0.87, 0.71, 0.35, 0.28))
	var sb_norm := UiTheme.make_box(UiTheme.c("cta_bg"), cta_bd, cta_r, 2)
	sb_norm.shadow_color = cta_sh
	sb_norm.shadow_size = 14
	var sb_hov := UiTheme.make_box(UiTheme.c("cta_hover"), Color("#FFF4CC"), cta_r, 2)
	sb_hov.shadow_color = Color(0.97, 0.88, 0.64, 0.45)
	sb_hov.shadow_size = 18
	var sb_prs := UiTheme.make_box(UiTheme.c("cta_pressed"), cta_bd, cta_r, 2)
	sb_prs.shadow_color = cta_sh
	sb_prs.shadow_size = 8
	start_btn.add_theme_stylebox_override("normal", sb_norm)
	start_btn.add_theme_stylebox_override("hover", sb_hov)
	start_btn.add_theme_stylebox_override("pressed", sb_prs)
	start_btn.add_theme_color_override("font_color", Color("#FFF4D2"))
	start_btn.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	start_btn.pivot_offset = Vector2(150, 26)
	start_btn.mouse_entered.connect(_lift.bind(start_btn, true))
	start_btn.mouse_exited.connect(_lift.bind(start_btn, false))
	start_btn.pressed.connect(_start_game)
	start_center.add_child(start_btn)

	var shimmer_clip := Control.new()
	shimmer_clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shimmer_clip.clip_contents = true
	shimmer_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_btn.add_child(shimmer_clip)

	_shimmer_rect = ColorRect.new()
	_shimmer_rect.color = Color(1.0, 0.96, 0.80, 0.22)
	_shimmer_rect.size = Vector2(46, 90)
	_shimmer_rect.position = Vector2(-90, -16)
	_shimmer_rect.rotation = deg_to_rad(20.0)
	_shimmer_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shimmer_clip.add_child(_shimmer_rect)

	var nav_row := HBoxContainer.new()
	nav_row.alignment = BoxContainer.ALIGNMENT_CENTER
	nav_row.add_theme_constant_override("separation", 12)
	main_vb.add_child(nav_row)

	if Profile.has_run():
		var rb := _make_button("继续上一局", 136, 40)
		rb.pressed.connect(_resume_game)
		nav_row.add_child(rb)

	var db := _make_button(_daily_button_text(), 158, 40)
	db.tooltip_text = "同一天所有人同一副牌序。今天首次撤离通关额外 +%d 金，免入场费。" % GameData.DAILY_BONUS
	db.pressed.connect(_start_daily)
	nav_row.add_child(db)

	var tb := _make_button("教 学 局", 124, 40)
	tb.pressed.connect(_open_tutorial_menu)
	nav_row.add_child(tb)

	var vb_btn := _make_button("牌 库", 112, 40)
	vb_btn.pressed.connect(_open_vault_menu)
	nav_row.add_child(vb_btn)

	var cb := _make_button("图 鉴", 112, 40)
	cb.pressed.connect(_open_codex)
	nav_row.add_child(cb)

	# 右上角设置齿轮
	var gear := Button.new()
	_attach_gear_icon(gear, accent_hi)
	gear.tooltip_text = "设置"
	gear.add_theme_font_size_override("font_size", 20)
	var g_bg := UiTheme.c("panel_card")
	gear.add_theme_stylebox_override("normal", UiTheme.make_box(g_bg, Color(accent.r, accent.g, accent.b, 0.40), btn_r, 1))
	gear.add_theme_stylebox_override("hover", UiTheme.make_box(g_bg.lightened(0.08), accent_hi, btn_r, 1))
	gear.add_theme_stylebox_override("pressed", UiTheme.make_box(g_bg.lightened(0.04), accent, btn_r, 1))
	gear.add_theme_color_override("font_color", accent_hi)
	gear.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	gear.offset_left = -66.0
	gear.offset_top = 22.0
	gear.offset_right = -22.0
	gear.offset_bottom = 66.0
	gear.pressed.connect(_open_settings)
	add_child(gear)

	start_btn.grab_focus()


## 方案 B（和风花札 · 百鬼夜行）：左侧黑漆绘卷屏风（竖排标题 + 朱印主钮）+ 右侧血月鸟居折扇展牌
func _build_ukiyo() -> void:
	var accent := UiTheme.c("accent", Color("#D9A441"))
	var accent_hi := UiTheme.c("accent_hi", Color("#FFEAC2"))
	var text_dim := UiTheme.c("text_dim", Color("#D4BE98"))

	# 1) 右侧血月折扇花札展牌（缩放 0.88）
	var cv := CardView.new(self)
	var specs := [
		{"card": GameData.make_card("press", 3, ""), "rot": -10.0, "dx": -118.0, "dy": 22.0, "z": 1},
		{"card": GameData.make_card("guard", 2, ""), "rot": 10.0, "dx": 118.0, "dy": 22.0, "z": 2},
		{"card": GameData.make_card("ace", 3, ""), "rot": 0.0, "dx": 0.0, "dy": -8.0, "z": 4},
	]
	_showcase_cards.clear()
	for sp in specs:
		var c: Control = cv.make_card(sp["card"], func() -> void: pass, Callable(), 0.88)
		c.pivot_offset = c.custom_minimum_size * 0.5
		c.rotation_degrees = float(sp["rot"])
		c.z_index = int(sp["z"])
		add_child(c)
		var entry := {
			"node": c, "rot": float(sp["rot"]),
			"dx": float(sp["dx"]), "dy": float(sp["dy"]), "z": int(sp["z"]),
			"hovered": false, "base_pos": Vector2.ZERO,
		}
		c.mouse_entered.connect(func() -> void: _on_showcase_hover(entry, true))
		c.mouse_exited.connect(func() -> void: _on_showcase_hover(entry, false))
		_showcase_cards.append(entry)

	_fee_pill = PanelContainer.new()
	_fee_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fee_sb := UiTheme.make_box(Color(0.08, 0.04, 0.035, 0.88), Color(accent.r, accent.g, accent.b, 0.45), 4, 1)
	fee_sb.content_margin_left = 14.0
	fee_sb.content_margin_right = 14.0
	fee_sb.content_margin_top = 5.0
	fee_sb.content_margin_bottom = 5.0
	_fee_pill.add_theme_stylebox_override("panel", fee_sb)
	var fee_lbl := Label.new()
	fee_lbl.text = "入场木札：新手免费 · 普通 %d · 困难 %d" % [
		GameData.mode_fee(GameData.MODE_NORMAL),
		GameData.mode_fee(GameData.MODE_HARD),
	]
	fee_lbl.add_theme_font_size_override("font_size", 12)
	fee_lbl.add_theme_color_override("font_color", text_dim)
	_fee_pill.add_child(fee_lbl)
	add_child(_fee_pill)

	_dealer_tag = Label.new()
	_dealer_tag.text = "百 鬼 夜 行 · 庄 家"
	_dealer_tag.add_theme_font_size_override("font_size", 11)
	_dealer_tag.add_theme_color_override("font_color", accent)
	_dealer_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dealer_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dealer_tag)

	resized.connect(_layout_showcase)
	_layout_showcase.call_deferred()

	# 2) 左侧和风绘卷屏风面板
	var outer := MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_theme_constant_override("margin_left", 42)
	outer.add_theme_constant_override("margin_right", 42)
	outer.add_theme_constant_override("margin_top", 32)
	outer.add_theme_constant_override("margin_bottom", 32)
	add_child(outer)

	var scroll_panel := PanelContainer.new()
	scroll_panel.custom_minimum_size = Vector2(360, 0)
	scroll_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	scroll_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sp_sb := UiTheme.make_box(Color(0.068, 0.036, 0.030, 0.88), Color(accent.r, accent.g, accent.b, 0.55), 4, 2)
	sp_sb.set_content_margin_all(24)
	sp_sb.shadow_color = Color(0, 0, 0, 0.55)
	sp_sb.shadow_size = 16
	scroll_panel.add_theme_stylebox_override("panel", sp_sb)
	outer.add_child(scroll_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	scroll_panel.add_child(vb)

	var tag_pill := PanelContainer.new()
	tag_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var tag_sb := UiTheme.make_box(Color(0.85, 0.22, 0.16, 0.22), Color(accent.r, accent.g, accent.b, 0.45), 3, 1)
	tag_sb.content_margin_left = 10.0
	tag_sb.content_margin_right = 10.0
	tag_sb.content_margin_top = 3.0
	tag_sb.content_margin_bottom = 3.0
	tag_pill.add_theme_stylebox_override("panel", tag_sb)
	vb.add_child(tag_pill)

	var tag_lbl := Label.new()
	tag_lbl.text = str(UiTheme.v("menu_tagline", "✦ 百鬼夜行 · 押注绘卷"))
	tag_lbl.add_theme_font_size_override("font_size", 12)
	tag_lbl.add_theme_color_override("font_color", accent_hi)
	tag_pill.add_child(tag_lbl)

	var title := Label.new()
	title.text = "下  注"
	title.add_theme_font_override("font", UiTheme.make_font(true))
	title.add_theme_font_size_override("font_size", 58)
	title.add_theme_color_override("font_color", accent_hi)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.78))
	title.add_theme_constant_override("shadow_offset_y", 4)
	vb.add_child(title)
	_title = title

	var sub := Label.new()
	sub.text = "百鬼花札牌桌 · 风险博弈绘卷\n他不冒风险，所以你必须冒。"
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", text_dim)
	vb.add_child(sub)

	var status_txt := "軍資金 %d" % Profile.bank
	if Profile.best_score > 0:
		status_txt += "  |  最高 %d" % Profile.best_score
	if Profile.streak > 0:
		status_txt += "  |  連勝 %d" % Profile.streak
	var bank_lbl := Label.new()
	bank_lbl.text = status_txt
	bank_lbl.add_theme_font_size_override("font_size", 13)
	bank_lbl.add_theme_color_override("font_color", accent)
	vb.add_child(bank_lbl)

	var rule := ColorRect.new()
	rule.color = Color(accent.r, accent.g, accent.b, 0.30)
	rule.custom_minimum_size = Vector2(0, 1)
	vb.add_child(rule)

	var sp_mid := Control.new()
	sp_mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sp_mid)

	# 主按钮：朱印开始钮
	var start_btn := Button.new()
	start_btn.text = "开 始 游 戏"
	start_btn.custom_minimum_size = Vector2(308, 52)
	start_btn.add_theme_font_override("font", UiTheme.make_font(true))
	start_btn.add_theme_font_size_override("font_size", 20)
	var cta_bd := UiTheme.c("cta_border", accent_hi)
	var cta_sh := UiTheme.c("cta_shadow", Color(0.85, 0.22, 0.16, 0.48))
	var sb_norm := UiTheme.make_box(UiTheme.c("cta_bg"), cta_bd, 6, 2)
	sb_norm.shadow_color = cta_sh
	sb_norm.shadow_size = 12
	var sb_hov := UiTheme.make_box(UiTheme.c("cta_hover"), Color("#FFF5E0"), 6, 2)
	sb_hov.shadow_color = Color(0.85, 0.22, 0.16, 0.65)
	sb_hov.shadow_size = 16
	var sb_prs := UiTheme.make_box(UiTheme.c("cta_pressed"), cta_bd, 6, 2)
	start_btn.add_theme_stylebox_override("normal", sb_norm)
	start_btn.add_theme_stylebox_override("hover", sb_hov)
	start_btn.add_theme_stylebox_override("pressed", sb_prs)
	start_btn.add_theme_color_override("font_color", Color("#FFF5E0"))
	start_btn.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	start_btn.pivot_offset = Vector2(154, 26)
	start_btn.mouse_entered.connect(_lift.bind(start_btn, true))
	start_btn.mouse_exited.connect(_lift.bind(start_btn, false))
	start_btn.pressed.connect(_start_game)
	vb.add_child(start_btn)

	var shimmer_clip := Control.new()
	shimmer_clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shimmer_clip.clip_contents = true
	shimmer_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_btn.add_child(shimmer_clip)

	_shimmer_rect = ColorRect.new()
	_shimmer_rect.color = Color(1.0, 0.96, 0.80, 0.22)
	_shimmer_rect.size = Vector2(46, 90)
	_shimmer_rect.position = Vector2(-90, -16)
	_shimmer_rect.rotation = deg_to_rad(20.0)
	_shimmer_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shimmer_clip.add_child(_shimmer_rect)

	if Profile.has_run():
		var rb := _make_button("继 续 上 一 局", 308, 40)
		rb.pressed.connect(_resume_game)
		vb.add_child(rb)

	var db := _make_button(_daily_button_text(), 308, 40)
	db.tooltip_text = "同一天所有人同一副牌序。今天首次撤离通关额外 +%d 金，免入场费。" % GameData.DAILY_BONUS
	db.pressed.connect(_start_daily)
	vb.add_child(db)

	var nav2 := HBoxContainer.new()
	nav2.add_theme_constant_override("separation", 8)
	vb.add_child(nav2)

	var tb := _make_button("教学局", 97, 40)
	tb.pressed.connect(_open_tutorial_menu)
	nav2.add_child(tb)

	var vb_btn := _make_button("牌 库", 97, 40)
	vb_btn.pressed.connect(_open_vault_menu)
	nav2.add_child(vb_btn)

	var cb := _make_button("图 鉴", 98, 40)
	cb.pressed.connect(_open_codex)
	nav2.add_child(cb)

	# 右上角设置齿轮
	var gear := Button.new()
	_attach_gear_icon(gear, accent_hi)
	gear.tooltip_text = "设置"
	gear.add_theme_font_size_override("font_size", 20)
	var g_bg := UiTheme.c("panel_card")
	gear.add_theme_stylebox_override("normal", UiTheme.make_box(g_bg, Color(accent.r, accent.g, accent.b, 0.45), 4, 1))
	gear.add_theme_stylebox_override("hover", UiTheme.make_box(g_bg.lightened(0.08), accent_hi, 4, 1))
	gear.add_theme_stylebox_override("pressed", UiTheme.make_box(g_bg.lightened(0.04), accent, 4, 1))
	gear.add_theme_color_override("font_color", accent_hi)
	gear.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	gear.offset_left = -68.0
	gear.offset_top = 24.0
	gear.offset_right = -24.0
	gear.offset_bottom = 68.0
	gear.pressed.connect(_open_settings)
	add_child(gear)

	start_btn.grab_focus()


func _add_sep(parent: HBoxContainer) -> void:
	var s := Label.new()
	s.text = "|"
	s.add_theme_font_size_override("font_size", 13)
	s.add_theme_color_override("font_color", UiTheme.C_PANEL_EDGE)
	parent.add_child(s)


func _make_sub_button(title_text: String, w: int, h: int, badge_text: String,
		text_col: Color, badge_col: Color, pill_bg := false) -> Button:
	var b := _make_button(title_text, w, h, Control.SIZE_SHRINK_BEGIN)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var accent := UiTheme.c("accent", UiTheme.C_GOLD)
	var accent_hi := UiTheme.c("accent_hi", UiTheme.C_GOLD_HI)
	var base_bg := UiTheme.c("panel_card", Color(0.04, 0.09, 0.07, 0.88))
	var btn_r := int(UiTheme.v("btn_radius", 11))
	var norm := UiTheme.make_box(base_bg, Color(accent.r, accent.g, accent.b, 0.34), btn_r, 1)
	norm.content_margin_left = 16.0
	norm.content_margin_right = 14.0
	var hov := UiTheme.make_box(base_bg.lightened(0.08), accent_hi, btn_r, 1)
	hov.content_margin_left = 16.0
	hov.content_margin_right = 14.0
	var prs := UiTheme.make_box(base_bg.lightened(0.04), accent, btn_r, 1)
	prs.content_margin_left = 16.0
	prs.content_margin_right = 14.0
	b.add_theme_stylebox_override("normal", norm)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", prs)
	b.add_theme_color_override("font_color", text_col)
	b.add_theme_font_size_override("font_size", 15)

	# 右侧角标文字（在 Button 内部右对齐，不修改 Button.text 以兼容测试）
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.alignment = BoxContainer.ALIGNMENT_END
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mc := MarginContainer.new()
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mc.add_theme_constant_override("margin_right", 14)
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(mc)
	mc.add_child(hb)

	if pill_bg:
		var p := PanelContainer.new()
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var psb := UiTheme.make_box(Color(0.87, 0.71, 0.35, 0.20), Color(0, 0, 0, 0), 6, 0)
		psb.content_margin_left = 8.0
		psb.content_margin_right = 8.0
		psb.content_margin_top = 2.0
		psb.content_margin_bottom = 2.0
		p.add_theme_stylebox_override("panel", psb)
		var lbl := Label.new()
		lbl.text = badge_text
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", badge_col)
		p.add_child(lbl)
		hb.add_child(p)
	else:
		var lbl := Label.new()
		lbl.text = badge_text
		lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", badge_col)
		hb.add_child(lbl)
	return b


func _build_showcase() -> void:
	# 顶部入场费胶囊提示条
	_fee_pill = PanelContainer.new()
	_fee_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fee_bg := UiTheme.c("panel_card", Color(0.025, 0.07, 0.055, 0.84))
	var fee_ac := UiTheme.c("accent", UiTheme.C_GOLD)
	var fee_sb := UiTheme.make_box(fee_bg, Color(fee_ac.r, fee_ac.g, fee_ac.b, 0.25), 99, 1)
	fee_sb.content_margin_left = 14.0
	fee_sb.content_margin_right = 14.0
	fee_sb.content_margin_top = 6.0
	fee_sb.content_margin_bottom = 6.0
	_fee_pill.add_theme_stylebox_override("panel", fee_sb)
	var fee_lbl := Label.new()
	fee_lbl.text = "入场费：新手免费 · 普通 %d · 困难 %d" % [
		GameData.mode_fee(GameData.MODE_NORMAL),
		GameData.mode_fee(GameData.MODE_HARD),
	]
	fee_lbl.add_theme_font_size_override("font_size", 12)
	fee_lbl.add_theme_color_override("font_color", UiTheme.c("text_dim", UiTheme.C_TEXT_DIM))
	_fee_pill.add_child(fee_lbl)
	add_child(_fee_pill)

	# 庄家徽章下方英文标牌
	_dealer_tag = Label.new()
	_dealer_tag.text = "T H E   D E A L E R"
	_dealer_tag.add_theme_font_size_override("font_size", 11)
	_dealer_tag.add_theme_color_override("font_color", Color(0.87, 0.71, 0.35, 0.78))
	_dealer_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dealer_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dealer_tag)

	# 右侧三张扇形代表卡（压注 III / 底牌 III / 护盘 II）
	var cv := CardView.new(self)
	var specs := [
		{"card": GameData.make_card("press", 3, ""), "rot": -11.0, "dx": -118.0, "dy": 14.0, "z": 1},
		{"card": GameData.make_card("guard", 2, ""), "rot": 11.0, "dx": 118.0, "dy": 14.0, "z": 2},
		{"card": GameData.make_card("ace", 3, ""), "rot": 0.0, "dx": 0.0, "dy": -14.0, "z": 4},
	]
	_showcase_cards.clear()
	for sp in specs:
		var c: Control = cv.make_card(sp["card"], func() -> void: pass, Callable(), 0.88)
		c.pivot_offset = c.custom_minimum_size * 0.5
		c.rotation_degrees = float(sp["rot"])
		c.z_index = int(sp["z"])
		add_child(c)
		var entry := {
			"node": c, "rot": float(sp["rot"]),
			"dx": float(sp["dx"]), "dy": float(sp["dy"]), "z": int(sp["z"]),
			"hovered": false, "base_pos": Vector2.ZERO,
		}
		c.mouse_entered.connect(func() -> void: _on_showcase_hover(entry, true))
		c.mouse_exited.connect(func() -> void: _on_showcase_hover(entry, false))
		_showcase_cards.append(entry)

	resized.connect(_layout_showcase)
	_layout_showcase.call_deferred()


func _layout_showcase() -> void:
	var w := size.x
	var h := size.y
	if w < 200.0 or h < 200.0:
		return
	var ts := str(UiTheme.v("table_style", "salon"))
	if ts == "genshin":
		var cx_g := w * 0.30
		if _fee_pill != null:
			_fee_pill.position = Vector2(cx_g - _fee_pill.size.x * 0.5, h * 0.83)
		if _dealer_tag != null:
			_dealer_tag.position = Vector2(cx_g - 90.0, maxf(40.0, h * 0.08) + 56.0)
			_dealer_tag.size = Vector2(180.0, 18.0)
		var cy_g := h * 0.52
		for entry in _showcase_cards:
			var c: Control = entry["node"]
			var sz := c.custom_minimum_size
			var bp := Vector2(cx_g + float(entry["dx"]) - sz.x * 0.5, cy_g + float(entry["dy"]) - sz.y * 0.5)
			entry["base_pos"] = bp
			if not bool(entry["hovered"]):
				c.position = bp
		return
	if ts == "astrolabe":
		var cx := w * 0.50
		if _fee_pill != null:
			_fee_pill.position = Vector2(w - _fee_pill.size.x - 78.0, 24.0)
		if _dealer_tag != null:
			_dealer_tag.position = Vector2(cx - 80.0, maxf(18.0, h * 0.035) + 56.0)
			_dealer_tag.size = Vector2(160.0, 18.0)
		var cy_a := h * 0.52
		for entry in _showcase_cards:
			var c: Control = entry["node"]
			var sz := c.custom_minimum_size
			var bp := Vector2(cx + float(entry["dx"]) - sz.x * 0.5, cy_a + float(entry["dy"]) - sz.y * 0.5)
			entry["base_pos"] = bp
			if not bool(entry["hovered"]):
				c.position = bp
		return
	if ts == "ukiyo":
		var cx_u := w * 0.66
		if _dealer_tag != null:
			_dealer_tag.position = Vector2(cx_u - 80.0, maxf(24.0, h * 0.065) + 62.0)
			_dealer_tag.size = Vector2(160.0, 18.0)
		if _fee_pill != null:
			_fee_pill.position = Vector2(cx_u - _fee_pill.size.x * 0.5, h * 0.78)
		var cy_u := h * 0.46
		for entry in _showcase_cards:
			var c: Control = entry["node"]
			var sz := c.custom_minimum_size
			var bp := Vector2(cx_u + float(entry["dx"]) - sz.x * 0.5, cy_u + float(entry["dy"]) - sz.y * 0.5)
			entry["base_pos"] = bp
			if not bool(entry["hovered"]):
				c.position = bp
		return
	var table_center_x := maxf(410.0, w * 0.365) + (w - maxf(410.0, w * 0.365)) * 0.50
	if _fee_pill != null:
		_fee_pill.position = Vector2(maxf(440.0, w * 0.39), maxf(36.0, h * 0.06))
	if _dealer_tag != null:
		_dealer_tag.position = Vector2(w * 0.68 - 80.0, h * 0.16 + 70.0)
		_dealer_tag.size = Vector2(160.0, 20.0)
	var cy := h * 0.54
	for entry in _showcase_cards:
		var c: Control = entry["node"]
		var sz := c.custom_minimum_size
		var bp := Vector2(table_center_x + float(entry["dx"]) - sz.x * 0.5, cy + float(entry["dy"]) - sz.y * 0.5)
		entry["base_pos"] = bp
		if not bool(entry["hovered"]):
			c.position = bp


func _on_showcase_hover(entry: Dictionary, on: bool) -> void:
	entry["hovered"] = on
	var c: Control = entry["node"]
	c.z_index = 20 if on else int(entry["z"])
	var tw := c.create_tween().set_parallel(true)
	var bp: Vector2 = entry["base_pos"]
	if on:
		tw.tween_property(c, "position", bp + Vector2(0.0, -16.0), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "rotation_degrees", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "scale", Vector2(1.07, 1.07), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		tw.tween_property(c, "position", bp, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "rotation_degrees", float(entry["rot"]), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _start_shimmer() -> void:
	if _shimmer_rect == null:
		return
	var tw := _shimmer_rect.create_tween().set_loops()
	tw.tween_property(_shimmer_rect, "position:x", 360.0, 1.1).from(-90.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(2.6)


func _start_showcase_float() -> void:
	for idx in _showcase_cards.size():
		var entry: Dictionary = _showcase_cards[idx]
		var c: Control = entry["node"]
		var tw := c.create_tween().set_loops()
		tw.tween_interval(float(idx) * 0.45)
		tw.tween_method(func(v: float) -> void:
			if not bool(entry["hovered"]):
				c.position.y = float(entry["base_pos"].y) + v
		, 0.0, -7.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_method(func(v: float) -> void:
			if not bool(entry["hovered"]):
				c.position.y = float(entry["base_pos"].y) + v
		, -7.0, 0.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _make_button(text: String, w: int, h: int,
		align := Control.SIZE_SHRINK_CENTER) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	b.size_flags_horizontal = align
	var base_bg := UiTheme.c("panel_card", Color("#131C18"))
	var ac_lo := UiTheme.c("accent_lo", UiTheme.C_GOLD_DIM)
	var ac := UiTheme.c("accent", UiTheme.C_GOLD)
	var r := int(UiTheme.v("btn_radius", 10))
	b.add_theme_stylebox_override("normal", UiTheme.make_box(base_bg, UiTheme.c("panel_edge", Color("#2C4438")), r, 1))
	b.add_theme_stylebox_override("hover", UiTheme.make_box(base_bg.lightened(0.08), ac_lo, r, 1))
	b.add_theme_stylebox_override("pressed", UiTheme.make_box(base_bg.lightened(0.04), ac, r, 1))
	b.add_theme_color_override("font_color", UiTheme.c("text", UiTheme.C_TEXT))
	b.add_theme_color_override("font_hover_color", UiTheme.c("accent_hi", Color("#FFE9AE")))
	b.add_theme_color_override("font_pressed_color", ac)
	b.pivot_offset = Vector2(w, h) * 0.5
	b.mouse_entered.connect(_lift.bind(b, true))
	b.mouse_exited.connect(_lift.bind(b, false))
	return b


func _lift(b: Button, on: bool) -> void:
	var tw := b.create_tween()
	var target := Vector2(1.04, 1.04) if on else Vector2.ONE
	tw.tween_property(b, "scale", target, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _polish_title() -> void:
	# 标题呼吸金闪：暖金 ↔ 原色的正弦循环
	var tw := _title.create_tween().set_loops()
	tw.tween_property(_title, "modulate", Color(1.18, 1.06, 0.82), 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_title, "modulate", Color.WHITE, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _fade_in() -> void:
	var fade := ColorRect.new()
	fade.color = Color(0.015, 0.04, 0.03)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	# 黑幕要压在背景（子节点 0）之上、齿轮（必须保持最后一个子节点）之下
	move_child(fade, 1)
	var tw := fade.create_tween()
	tw.tween_property(fade, "modulate:a", 0.0, 0.25)
	tw.tween_callback(fade.queue_free)


func _go(scene: String) -> void:
	var fade := ColorRect.new()
	fade.color = Color(0.015, 0.04, 0.03)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fade)
	fade.modulate = Color(1, 1, 1, 0)
	var tw := fade.create_tween()
	tw.tween_property(fade, "modulate:a", 1.0, 0.22)
	tw.tween_callback(func(): get_tree().change_scene_to_file(scene))


func _start_game() -> void:
	Profile.tutorial_request = false
	Profile.resume_request = false
	Profile.daily_request = false
	_go("res://main.tscn")


func _resume_game() -> void:
	Profile.tutorial_request = false
	Profile.resume_request = true
	Profile.daily_request = false
	_go("res://main.tscn")


func _start_daily() -> void:
	Profile.tutorial_request = false
	Profile.resume_request = false
	Profile.daily_request = true
	_go("res://main.tscn")


# 按钮上写日期，玩家一眼知道「今天打没打过」
func _daily_button_text() -> String:
	var day := GameData.daily_date()
	var head := "每 日 挑 战　%s" % _cn_day(day)
	if Profile.daily_done_on(day):
		return head + " · 今日已通关"
	return head


func _cn_day(date: String) -> String:
	var parts := date.split("-")
	if parts.size() != 3:
		return date
	return "%d 月 %d 日" % [int(parts[1]), int(parts[2])]


# 两节课都从主页这一个按钮进去。用覆盖层而不是新场景：切场景要把菜单的淡入、
# 齿轮、设置面板全部重建一遍，还得维护两份长得一样的界面。
# 牌库：卡组 / 卡店 / 合成 / 当铺 收进一个二级面板。
# 和教学局同一套覆盖层做法：不切场景，菜单的淡入/齿轮/设置都不用重建。
func _open_vault_menu() -> void:
	if _vault_layer != null and is_instance_valid(_vault_layer):
		return
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.z_index = 320
	add_child(layer)
	_vault_layer = layer

	var dim := ColorRect.new()
	var cc_col: Color = UiTheme.c("clear_color", Color(0.015, 0.035, 0.028))
	dim.color = Color(cc_col.r, cc_col.g, cc_col.b, 0.94)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(cc)

	var card := PanelContainer.new()
	var card_sb := UiTheme.make_box(Color(0.030, 0.064, 0.052, 0.98), Color(0.87, 0.71, 0.35, 0.55), 18, 2)
	card_sb.shadow_color = Color(0, 0, 0, 0.65)
	card_sb.shadow_size = 24
	card.add_theme_stylebox_override("panel", card_sb)
	cc.add_child(card)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 32)
	pad.add_theme_constant_override("margin_right", 32)
	pad.add_theme_constant_override("margin_top", 26)
	pad.add_theme_constant_override("margin_bottom", 26)
	card.add_child(pad)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	pad.add_child(box)

	var pill := PanelContainer.new()
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var psb := UiTheme.make_box(Color(0.87, 0.71, 0.35, 0.14), Color(0.87, 0.71, 0.35, 0.48), 99, 1)
	psb.content_margin_left = 14.0
	psb.content_margin_right = 14.0
	psb.content_margin_top = 3.0
	psb.content_margin_bottom = 3.0
	pill.add_theme_stylebox_override("panel", psb)
	var plbl := Label.new()
	plbl.text = "✦ 资产与备战"
	plbl.add_theme_font_size_override("font_size", 12)
	plbl.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	pill.add_child(plbl)
	box.add_child(pill)

	var title := Label.new()
	title.text = "牌 库"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", UiTheme.make_font(true))
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	box.add_child(title)

	var sub := Label.new()
	sub.text = "你攒下的东西都在这。去卡店买、去合成台升级、去当铺换钱。"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	box.add_child(sub)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	box.add_child(grid)

	grid.add_child(_vault_entry("卡 组", "看看这副牌，换几张", Color("#3D94F0"), "牌", _open_deck))
	grid.add_child(_vault_entry("卡 店", "用金币买牌，刷新库存", Color("#DFB45A"), "店", _open_shop))
	grid.add_child(_vault_entry("合 成", "把重复的牌合上去", Color("#AC66F5"), "合", _open_fuse))
	grid.add_child(_vault_entry("当 铺", "把不用的牌换钱", Color("#32D486"), "当", _open_pawn))

	var back := _make_button("返 回", 200, 42)
	back.add_theme_stylebox_override("normal", UiTheme.make_box(Color(0.05, 0.09, 0.07, 0.90), UiTheme.C_PANEL_EDGE, 10, 1))
	back.add_theme_stylebox_override("hover", UiTheme.make_box(Color(0.09, 0.16, 0.13, 0.95), UiTheme.C_GOLD_HI, 10, 1))
	back.pressed.connect(_close_vault_menu)
	box.add_child(back)
	_lend_focus(layer)


func _vault_entry(text: String, tip: String, tone: Color, icon_ch: String, open: Callable) -> Control:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(236, 86)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var norm := UiTheme.make_box(Color(0.022, 0.048, 0.038, 0.94), Color(tone.r, tone.g, tone.b, 0.45), 14, 1)
	norm.content_margin_left = 72.0
	norm.content_margin_bottom = 22.0
	var hov := UiTheme.make_box(Color(0.055, 0.115, 0.092, 0.98), UiTheme.C_GOLD_HI, 14, 2)
	hov.content_margin_left = 72.0
	hov.content_margin_bottom = 22.0
	b.add_theme_stylebox_override("normal", norm)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_font_override("font", UiTheme.make_font(true))
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	b.pivot_offset = Vector2(118, 43)
	b.mouse_entered.connect(_lift.bind(b, true))
	b.mouse_exited.connect(_lift.bind(b, false))
	b.pressed.connect(func() -> void:
		_close_vault_menu()
		open.call())

	# 左侧彩色圆徽章
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.position = Vector2(16, 20)
	badge.custom_minimum_size = Vector2(44, 44)
	var bsb := UiTheme.make_box(Color(tone.r, tone.g, tone.b, 0.16), tone, 12, 1)
	badge.add_theme_stylebox_override("panel", bsb)
	var blbl := Label.new()
	blbl.text = icon_ch
	blbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	blbl.add_theme_font_override("font", UiTheme.make_font(true))
	blbl.add_theme_font_size_override("font_size", 20)
	blbl.add_theme_color_override("font_color", tone.lightened(0.24))
	badge.add_child(blbl)
	b.add_child(badge)

	# 副标题小字
	var d := Label.new()
	d.text = tip
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.position = Vector2(72, 48)
	d.add_theme_font_size_override("font_size", 12)
	d.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	b.add_child(d)
	return b


func _close_vault_menu() -> void:
	if _vault_layer != null and is_instance_valid(_vault_layer):
		_vault_layer.queue_free()
	_vault_layer = null
	_return_focus()


func _open_tutorial_menu() -> void:
	if _tut_layer != null and is_instance_valid(_tut_layer):
		return
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.z_index = 320
	add_child(layer)
	_tut_layer = layer

	var dim := ColorRect.new()
	var cc_col: Color = UiTheme.c("clear_color", Color(0.015, 0.035, 0.028))
	dim.color = Color(cc_col.r, cc_col.g, cc_col.b, 0.94)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(cc)

	var card := PanelContainer.new()
	var card_sb := UiTheme.make_box(Color(0.030, 0.064, 0.052, 0.98), Color(0.87, 0.71, 0.35, 0.55), 18, 2)
	card_sb.shadow_color = Color(0, 0, 0, 0.65)
	card_sb.shadow_size = 24
	card.add_theme_stylebox_override("panel", card_sb)
	cc.add_child(card)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 32)
	pad.add_theme_constant_override("margin_right", 32)
	pad.add_theme_constant_override("margin_top", 26)
	pad.add_theme_constant_override("margin_bottom", 26)
	card.add_child(pad)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	pad.add_child(box)

	var pill := PanelContainer.new()
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var ts_tut := str(UiTheme.v("table_style", "salon"))
	var t_ac: Color = UiTheme.c("accent", UiTheme.C_GOLD) if ts_tut != "salon" else Color(0.20, 0.83, 0.53)
	var psb := UiTheme.make_box(Color(t_ac.r, t_ac.g, t_ac.b, 0.14), Color(t_ac.r, t_ac.g, t_ac.b, 0.45), 99, 1)
	psb.content_margin_left = 14.0
	psb.content_margin_right = 14.0
	psb.content_margin_top = 3.0
	psb.content_margin_bottom = 3.0
	pill.add_theme_stylebox_override("panel", psb)
	var plbl := Label.new()
	plbl.text = "✦ 牌桌入门 · 无损练习"
	plbl.add_theme_font_size_override("font_size", 12)
	plbl.add_theme_color_override("font_color", UiTheme.c("accent_hi", UiTheme.C_GOLD_HI) if ts_tut != "salon" else Color("#72E8A6"))
	pill.add_child(plbl)
	box.add_child(pill)

	var title := Label.new()
	title.text = "教 学 局"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", UiTheme.make_font(true))
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	box.add_child(title)

	var sub := Label.new()
	sub.text = "每节只打一场，不扣钱、不丢牌组。"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	box.add_child(sub)

	box.add_child(_tut_lesson_entry("第 一 课　押注 · 出牌 · 倍率 · 收手",
		"六幕。从押注一路讲到撤离，先学这节", 1, layer))
	box.add_child(_tut_lesson_entry("第 二 课　筹码 · 保险 · 天赋",
		"三幕。讲清楚一回合到底能出几张牌", 2, layer))
	box.add_child(_tut_lesson_entry("第 三 课　押 2 与押 3",
		"六幕。赌注的份量与爆率，这一课押 2", 3, layer))
	_lend_focus(layer)

	var back := _make_button("返 回", 200, 42)
	back.add_theme_stylebox_override("normal", UiTheme.make_box(Color(0.05, 0.09, 0.07, 0.90), UiTheme.C_PANEL_EDGE, 10, 1))
	back.add_theme_stylebox_override("hover", UiTheme.make_box(Color(0.09, 0.16, 0.13, 0.95), UiTheme.C_GOLD_HI, 10, 1))
	back.pressed.connect(_close_tutorial_menu)
	box.add_child(back)


func _tut_lesson_entry(text: String, tip: String, lesson: int, layer: Control) -> Control:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(460, 74)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var norm := UiTheme.make_box(Color(0.022, 0.048, 0.038, 0.94), Color(0.87, 0.71, 0.35, 0.35), 14, 1)
	norm.content_margin_left = 68.0
	norm.content_margin_bottom = 22.0
	var hov := UiTheme.make_box(Color(0.055, 0.115, 0.092, 0.98), UiTheme.C_GOLD_HI, 14, 2)
	hov.content_margin_left = 68.0
	hov.content_margin_bottom = 22.0
	b.add_theme_stylebox_override("normal", norm)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_font_override("font", UiTheme.make_font(true))
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", Color("#FFE9AE"))
	b.pivot_offset = Vector2(230, 37)
	b.mouse_entered.connect(_lift.bind(b, true))
	b.mouse_exited.connect(_lift.bind(b, false))
	b.pressed.connect(func() -> void:
		layer.queue_free()
		_tut_layer = null
		_start_tutorial(lesson))

	var num := PanelContainer.new()
	num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	num.position = Vector2(16, 17)
	num.custom_minimum_size = Vector2(40, 40)
	var nsb := UiTheme.make_box(Color(0.87, 0.71, 0.35, 0.14), UiTheme.C_GOLD_DIM, 20, 1)
	num.add_theme_stylebox_override("panel", nsb)
	var nlbl := Label.new()
	nlbl.text = "0%d" % lesson
	nlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nlbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nlbl.add_theme_font_override("font", UiTheme.make_font(true))
	nlbl.add_theme_font_size_override("font_size", 15)
	nlbl.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	num.add_child(nlbl)
	b.add_child(num)

	var d := Label.new()
	d.text = tip
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.position = Vector2(68, 44)
	d.add_theme_font_size_override("font_size", 12)
	d.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	b.add_child(d)
	return b


func _lend_focus(layer: Node) -> void:
	# 二级面板盖上来之后，手柄得有落点，否则方向键在这个新层上什么都不做
	_focus_back = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	UiTheme.focus_first(layer)


func _return_focus() -> void:
	if _focus_back != null and is_instance_valid(_focus_back) and _focus_back.is_visible_in_tree():
		_focus_back.grab_focus()
		_focus_back = null
	else:
		UiTheme.focus_first(self)


func _close_tutorial_menu() -> void:
	if _tut_layer != null and is_instance_valid(_tut_layer):
		_tut_layer.queue_free()
	_tut_layer = null
	_return_focus()


func _start_tutorial(lesson := 1) -> void:
	Profile.resume_request = false
	Profile.tutorial_request = true
	Profile.tutorial_lesson = lesson
	_go("res://main.tscn")


func _open_codex() -> void:
	_go("res://codex.tscn")


func _open_deck() -> void:
	_go("res://deck.tscn")


func _open_shop() -> void:
	_go("res://shop.tscn")


func _open_fuse() -> void:
	_go("res://fuse.tscn")


func _open_pawn() -> void:
	_go("res://pawn.tscn")


func _open_settings() -> void:
	_go("res://settings.tscn")


# 秘籍 1（键盘 + 手柄）：↑↑↓↓←→←→ABAB
# 方向键不消费以维持正常焦点导航；敲完前 8 步后拦截 A/B 防止误触菜单按钮。
func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if event is InputEventJoypadButton and not (event as InputEventJoypadButton).pressed:
			return
		var pad_act := Pad.handle_event(event)
		if pad_act == &"":
			return
		if pad_act == PAD_CHEAT_SEQ[_pad_cheat_pos]:
			var intercept := _pad_cheat_pos >= 8
			_pad_cheat_pos += 1
			if intercept:
				get_viewport().set_input_as_handled()
			if _pad_cheat_pos >= PAD_CHEAT_SEQ.size():
				_pad_cheat_pos = 0
				_grant_cheat_ace()
				get_viewport().set_input_as_handled()
			return
		_pad_cheat_pos = 1 if pad_act == PAD_CHEAT_SEQ[0] else 0
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.keycode == CHEAT_ACE_SEQ[_cheat_pos]:
		_cheat_pos += 1
		if _cheat_pos >= CHEAT_ACE_SEQ.size():
			_cheat_pos = 0
			_grant_cheat_ace()
			get_viewport().set_input_as_handled()
		return
	# 敲错了就从头数；如果是序列的第一个键，也算重新开始
	_cheat_pos = 1 if k.keycode == CHEAT_ACE_SEQ[0] else 0


func _has_cheat_ace() -> bool:
	if Profile.seen_tips.has("cheat_ace_claimed"):
		return true
	for list in [Profile.collection, Profile.active_deck, Profile.pawn]:
		for c in list:
			if GameData.card_id(c) == "ace":
				return true
	return false


func _grant_cheat_ace() -> void:
	var ace_name := GameData.card_name_by_id("ace")
	if _has_cheat_ace():
		Sfx.play("deny")
		var tip := Label.new()
		tip.text = "彩蛋「%s」已获取过（限领一张）" % ace_name
		tip.add_theme_font_override("font", UiTheme.make_font(true))
		tip.add_theme_font_size_override("font_size", 24)
		tip.add_theme_color_override("font_color", UiTheme.c("accent", UiTheme.C_GOLD))
		tip.add_theme_constant_override("outline_size", 8)
		tip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
		tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		tip.offset_top = 130.0
		tip.offset_left = -360.0
		tip.offset_right = 360.0
		tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tip)
		var ttw := tip.create_tween()
		ttw.tween_interval(1.4)
		ttw.tween_property(tip, "modulate:a", 0.0, 0.45)
		ttw.tween_callback(tip.queue_free)
		return

	Profile.first_time("cheat_ace_claimed")
	var card := GameData.make_card("ace", 3, "")
	Profile.collection.append(card)
	Profile.save_now()
	Sfx.play("cash")
	_show_cheat_ace_popup(card, ace_name)


func _show_cheat_ace_popup(card: Dictionary, ace_name: String) -> void:
	var accent := UiTheme.c("accent", UiTheme.C_GOLD)
	var accent_hi := UiTheme.c("accent_hi", UiTheme.C_GOLD_HI)
	var text_dim := UiTheme.c("text_dim", UiTheme.C_TEXT_DIM)

	var layer := ColorRect.new()
	layer.color = Color(0.0, 0.0, 0.0, 0.76)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.z_index = 260
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(layer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 18)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(vb)

	var hdr := Label.new()
	hdr.text = "✦ 秘籍觉醒 · 获得彩蛋卡「%s」 ✦" % ace_name
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_override("font", UiTheme.make_font(true))
	hdr.add_theme_font_size_override("font_size", 28)
	hdr.add_theme_color_override("font_color", accent_hi)
	hdr.add_theme_constant_override("outline_size", 8)
	hdr.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	vb.add_child(hdr)

	var card_holder := CenterContainer.new()
	card_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(card_holder)

	var card_node: Control = CardView.new(self).make_card(card, Callable(), Callable(), 1.32)
	card_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_node.pivot_offset = card_node.custom_minimum_size * 0.5
	card_node.scale = Vector2(0.25, 0.25)
	card_node.rotation_degrees = -10.0
	card_node.modulate.a = 0.0
	card_holder.add_child(card_node)

	var foot := Label.new()
	foot.text = "已存入收藏（全账号限领一张） · 点击任意处关闭"
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_font_size_override("font_size", 14)
	foot.add_theme_color_override("font_color", text_dim)
	vb.add_child(foot)

	layer.modulate.a = 0.0
	var tw := layer.create_tween().set_parallel(true)
	tw.tween_property(layer, "modulate:a", 1.0, 0.22)
	tw.tween_property(card_node, "modulate:a", 1.0, 0.24)
	tw.tween_property(card_node, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card_node, "rotation_degrees", 0.0, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var close_fn := func() -> void:
		if not is_instance_valid(layer):
			return
		var ctw := layer.create_tween()
		ctw.tween_property(layer, "modulate:a", 0.0, 0.18)
		ctw.tween_callback(layer.queue_free)

	layer.gui_input.connect(func(ev: InputEvent) -> void:
		var mb := ev as InputEventMouseButton
		if mb != null and mb.pressed:
			close_fn.call()
		elif ev.is_action_pressed("ui_accept") or ev.is_action_pressed("ui_cancel"):
			close_fn.call())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _vault_layer != null and is_instance_valid(_vault_layer):
			get_viewport().set_input_as_handled()
			_close_vault_menu()
			return
		if _tut_layer != null and is_instance_valid(_tut_layer):
			get_viewport().set_input_as_handled()
			_close_tutorial_menu()
			return
	elif event.is_action_pressed("pad_menu"):
		if (_vault_layer == null or not is_instance_valid(_vault_layer)) \
				and (_tut_layer == null or not is_instance_valid(_tut_layer)):
			get_viewport().set_input_as_handled()
			_open_settings()
