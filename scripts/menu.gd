extends Control

const UiTheme = preload("res://scripts/ui_theme.gd")
const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")
const Settings = preload("res://scripts/settings.gd")
const Pad = preload("res://scripts/pad.gd")
const Sfx = preload("res://scripts/sfx.gd")

var _title: Label


var _tut_layer: Control = null   # 教学局的二级菜单，同一时刻只允许一个
var _vault_layer: Control = null # 牌库的二级菜单
var _focus_back: Control = null  # 打开二级面板前的焦点，关掉时还给它（手柄要有落点）

# 秘籍 1：↑↑↓↓←→←→ABAB —— 在主页敲出来直接送一张彩蛋「底牌」。
# 这是刻意的「作弊」，所以不做任何持久化校验，敲一次给一张。
const CHEAT_ACE_SEQ := [
	KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN,
	KEY_LEFT, KEY_RIGHT, KEY_LEFT, KEY_RIGHT,
	KEY_A, KEY_B, KEY_A, KEY_B,
]
var _cheat_pos := 0


func _ready() -> void:
	# 手柄：主页也要能用（方向键/A/B）。布局按设备名自动判断。
	Pad.register()
	Pad.watch_connection()
	theme = UiTheme.build_theme()
	Sfx.setup(self)
	UiTheme.add_background(self)
	Settings.ensure_loaded()
	Settings.apply_display()
	if not get_tree().root.size_changed.is_connected(Settings.apply_scale):
		get_tree().root.size_changed.connect(Settings.apply_scale)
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
	if "shot" in _args or "shotresume" in _args or "shottutmenu" in _args or "shotvault" in _args:
		_capture()
	else:
		_polish_title()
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
	await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_png("user://shot.png")
	print("SHOT_SAVED")
	get_tree().quit()


func _build() -> void:
	# 左对齐版式：标题压左上、菜单竖排靠左、状态压在菜单上方。
	# 居中是「一个弹窗」的排法，街机主界面更像「一块招牌 + 一列投币口」——
	# 视线从上往下走，不用在屏幕中间来回找。
	var outer := MarginContainer.new()
	add_child(outer)
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 这层只是排版用的，不该吃掉鼠标事件 —— 否则盖在上面的小齿轮就点不动了
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_theme_constant_override("margin_left", 112)
	outer.add_theme_constant_override("margin_right", 60)
	outer.add_theme_constant_override("margin_top", 66)
	outer.add_theme_constant_override("margin_bottom", 56)

	# 宽屏补救：左对齐在 20:9（横屏手机）或超宽显示器上会让整列挤在左上角，
	# 右边空出一大片。1280（设计基准）以内不动；更宽的屏把多出来的宽度
	# 左右均分 —— 内容块保持左对齐的骨架，但不再是「贴死左边」。
	# 左边仍比右边宽 52：那是刻意留的视觉重心偏移。
	var apply_outer_margins := func() -> void:
		var extra := maxf(0.0, (outer.size.x - 1280.0) * 0.5)
		outer.add_theme_constant_override("margin_left", int(112.0 + extra))
		outer.add_theme_constant_override("margin_right", int(60.0 + extra))
	outer.resized.connect(apply_outer_margins)
	apply_outer_margins.call_deferred()

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	vb.alignment = BoxContainer.ALIGNMENT_BEGIN
	outer.add_child(vb)

	var title := Label.new()
	title.text = "下 注"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_font_size_override("font_size", 72)
	title.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	vb.add_child(title)
	_title = title

	var sub := Label.new()
	sub.text = "你和庄家的同一张牌桌。他不冒风险，所以你必须冒。"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	vb.add_child(sub)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 76)
	vb.add_child(gap)

	var start_btn := _make_button("开 始 游 戏", 300, 58, Control.SIZE_SHRINK_BEGIN)
	start_btn.add_theme_font_size_override("font_size", 22)
	start_btn.add_theme_stylebox_override("normal", UiTheme.make_box(Color("#3A2F14"), UiTheme.C_GOLD_DIM, 12, 2))
	start_btn.add_theme_stylebox_override("hover", UiTheme.make_box(Color("#54431A"), UiTheme.C_GOLD, 12, 2))
	start_btn.add_theme_stylebox_override("pressed", UiTheme.make_box(Color("#6B5520"), UiTheme.C_GOLD, 12, 2))
	start_btn.add_theme_color_override("font_color", Color("#FFE9AE"))
	start_btn.pressed.connect(_start_game)
	vb.add_child(start_btn)

	# 续跑：存档点每场战斗前写一次，所以这里恢复的是「下一场还没开打」的状态。
	# 只有真的有一局在跑时才出现 —— 没局可续还摆个灰按钮只会骗人去点。
	if Profile.has_run():
		var rs: Dictionary = Profile.run
		var resume_btn := _make_button("继 续 上 一 局", 300, 46, Control.SIZE_SHRINK_BEGIN)
		resume_btn.add_theme_color_override("font_color", Color("#FFE9AE"))
		resume_btn.tooltip_text = "第 %d 阶段 · 第 %d 场 · 本金 %d" % [
			int(rs.get("stage", 1)) + 1,
			int(rs.get("fight", 0)) + 1,
			int(rs.get("hp", 0)),
		]
		resume_btn.pressed.connect(_resume_game)
		vb.add_child(resume_btn)

	# 每日挑战：同一天所有人同一副牌序。当天打过还能再打，只是不再重复给奖励。
	var daily_btn := _make_button(_daily_button_text(), 300, 50, Control.SIZE_SHRINK_BEGIN)
	daily_btn.add_theme_font_size_override("font_size", 18)
	daily_btn.add_theme_color_override("font_color", Color("#FFE9AE"))
	daily_btn.add_theme_color_override("font_hover_color", Color("#FFF4CC"))
	daily_btn.add_theme_stylebox_override("normal", UiTheme.make_box(Color("#2A2412"), UiTheme.C_GOLD_DIM, 10, 2))
	daily_btn.add_theme_stylebox_override("hover", UiTheme.make_box(Color("#3A3018"), UiTheme.C_GOLD, 10, 2))
	daily_btn.add_theme_stylebox_override("pressed", UiTheme.make_box(Color("#4A3C1E"), UiTheme.C_GOLD, 10, 2))
	daily_btn.tooltip_text = "同一天所有人同一副牌序。今天首次撤离通关额外 +%d 金，免入场费。" % GameData.DAILY_BONUS
	daily_btn.pressed.connect(_start_daily)
	vb.add_child(daily_btn)

	# 教学局：不进正式进度，不赌存档，只把规则走一遍。
	# 两节课收在二级菜单里 —— 主页要的是「开始 / 续跑 / 教学 / 库房」四级跳，
	# 并排摆两个教学按钮会让主按钮和进阶按钮争同一层注意力。
	var tut_btn := _make_button("教 学 局", 300, 46, Control.SIZE_SHRINK_BEGIN)
	tut_btn.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	tut_btn.tooltip_text = "两节短课，每节只打一场。不用担心输 —— 教学局不扣钱也不丢牌组"
	tut_btn.pressed.connect(_open_tutorial_menu)
	vb.add_child(tut_btn)

	# 次要入口收成一行：牌库（卡组/卡店/合成/当铺 的二级页）、图鉴、退出。
	# 主页只留「一局游戏怎么开始」的主干；四个资产按钮摊在主页会和主按钮抢
	# 同一层注意力（2026-12-02 用户反馈「按钮太多了」）。
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	vb.add_child(row)

	var vault_btn := _make_button("牌 库", 140, 46, Control.SIZE_SHRINK_BEGIN)
	vault_btn.tooltip_text = "卡组 · 卡店 · 合成 · 当铺"
	vault_btn.pressed.connect(_open_vault_menu)
	row.add_child(vault_btn)

	var codex_btn := _make_button("图 鉴", 140, 46, Control.SIZE_SHRINK_BEGIN)
	codex_btn.pressed.connect(_open_codex)
	row.add_child(codex_btn)

	# 退出按钮已移除（2026-12-04 用户要求）：关窗口就是退出，
	# 主页这一行只留「牌库 / 图鉴」两个去处。

	# ---- 底部状态栏：银行 + 街机成绩单 ----
	# 用一段可伸展的空行把状态压到左下角。左对齐的版式如果没有这个，
	# 1080p 下整屏会有八成是空的，重心全堆在左上。
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(spacer)

	var status := HBoxContainer.new()
	status.add_theme_constant_override("separation", 30)
	status.alignment = BoxContainer.ALIGNMENT_BEGIN
	vb.add_child(status)

	var bank_label := Label.new()
	bank_label.text = "银行 %d　｜　入场费：新手免费 / 普通 %d / 困难 %d" % [
		Profile.bank,
		GameData.mode_fee(GameData.MODE_NORMAL),
		GameData.mode_fee(GameData.MODE_HARD),
	]
	bank_label.add_theme_font_size_override("font_size", 16)
	bank_label.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	status.add_child(bank_label)

	# 街机式的「成绩单」：最高分是靶子，连胜是悬着的那口气。
	# 没有玩家会为了刷一个看不见的分数再来一局。
	if Profile.best_score > 0 or Profile.streak > 0:
		var parts: Array[String] = []
		if Profile.best_score > 0:
			parts.append("最高分 %d" % Profile.best_score)
		if Profile.streak > 0:
			parts.append("连胜 %d" % Profile.streak)
		var score_label := Label.new()
		score_label.text = "　·　".join(parts)
		score_label.add_theme_font_size_override("font_size", 18)
		score_label.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
		status.add_child(score_label)

	# ---- 右上角的小齿轮（最后加，保证在最上层）----
	var gear := Button.new()
	gear.text = "⚙"
	gear.tooltip_text = "设置"
	gear.add_theme_font_size_override("font_size", 22)
	gear.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	gear.offset_left = -70.0
	gear.offset_top = 18.0
	gear.offset_right = -18.0
	gear.offset_bottom = 62.0
	gear.pressed.connect(_open_settings)
	add_child(gear)

	# 手柄/键盘：进主页直接落在主按钮上，方向键即可上下选择
	start_btn.grab_focus()


func _make_button(text: String, w: int, h: int,
		align := Control.SIZE_SHRINK_CENTER) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	b.size_flags_horizontal = align
	b.add_theme_stylebox_override("normal", UiTheme.make_box(Color("#131C18"), Color("#2C4438"), 10, 1))
	b.add_theme_stylebox_override("hover", UiTheme.make_box(Color("#1A2A22"), UiTheme.C_GOLD_DIM, 10, 1))
	b.add_theme_stylebox_override("pressed", UiTheme.make_box(Color("#1E332A"), UiTheme.C_GOLD, 10, 1))
	b.add_theme_color_override("font_color", UiTheme.C_TEXT)
	b.add_theme_color_override("font_hover_color", Color("#FFE9AE"))
	b.add_theme_color_override("font_pressed_color", UiTheme.C_GOLD)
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
	dim.color = Color(0.02, 0.035, 0.028, 0.94)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(cc)

	# 卡片底板：没有它，半透明遮罩下的主页标题会和「牌库」叠成一团
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",
		UiTheme.make_box(Color(0.04, 0.055, 0.045, 1.0), UiTheme.C_GOLD_DIM, 16, 1))
	cc.add_child(card)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 30)
	pad.add_theme_constant_override("margin_right", 30)
	pad.add_theme_constant_override("margin_top", 24)
	pad.add_theme_constant_override("margin_bottom", 24)
	card.add_child(pad)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	pad.add_child(box)

	var title := Label.new()
	title.text = "牌 库"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	box.add_child(title)

	var sub := Label.new()
	sub.text = "你攒下的东西都在这。去卡店买、去合成台升级、去当铺换钱。"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	box.add_child(sub)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	box.add_child(gap)

	box.add_child(_vault_entry("卡 组", "看看这副牌，换几张", _open_deck))
	box.add_child(_vault_entry("卡 店", "用金币买牌，刷新库存", _open_shop))
	box.add_child(_vault_entry("合 成", "把重复的牌合上去", _open_fuse))
	box.add_child(_vault_entry("当 铺", "把不用的牌换钱", _open_pawn))

	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 6)
	box.add_child(gap2)

	var back := _make_button("返 回", 420, 40)
	back.pressed.connect(_close_vault_menu)
	box.add_child(back)
	_lend_focus(layer)


func _vault_entry(text: String, tip: String, open: Callable) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	var b := _make_button(text, 420, 48)
	b.pressed.connect(func() -> void:
		_close_vault_menu()
		open.call())
	col.add_child(b)
	var d := Label.new()
	d.text = tip
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.add_theme_font_size_override("font_size", 13)
	d.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	col.add_child(d)
	return col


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
	dim.color = Color(0.02, 0.035, 0.028, 0.94)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(cc)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",
		UiTheme.make_box(Color(0.04, 0.055, 0.045, 1.0), UiTheme.C_GOLD_DIM, 16, 1))
	cc.add_child(card)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 30)
	pad.add_theme_constant_override("margin_right", 30)
	pad.add_theme_constant_override("margin_top", 24)
	pad.add_theme_constant_override("margin_bottom", 24)
	card.add_child(pad)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	pad.add_child(box)

	var title := Label.new()
	title.text = "教 学 局"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", UiTheme.C_GOLD)
	box.add_child(title)

	var sub := Label.new()
	sub.text = "每节只打一场，不扣钱、不丢牌组。"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	box.add_child(sub)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	box.add_child(gap)

	box.add_child(_tut_lesson_entry("第 一 课　押注 · 出牌 · 倍率 · 收手",
		"六幕。从押注一路讲到撤离，先学这节", 1, layer))
	box.add_child(_tut_lesson_entry("第 二 课　筹码 · 保险 · 天赋",
		"三幕。讲清楚一回合到底能出几张牌", 2, layer))
	box.add_child(_tut_lesson_entry("第 三 课　押 2 与押 3",
		"六幕。赌注的份量与爆率，这一课押 2", 3, layer))
	_lend_focus(layer)

	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 6)
	box.add_child(gap2)

	var back := _make_button("返 回", 420, 40)
	back.pressed.connect(_close_tutorial_menu)
	box.add_child(back)


# 一课一颗按钮 + 一行副标题：玩家选的是「哪一课」，标题要一眼能读完，
# 解释放下面小字，别把两句不同长度的话挤进同一个按钮里。
func _tut_lesson_entry(text: String, tip: String, lesson: int, layer: Control) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	var b := _make_button(text, 420, 48)
	b.add_theme_color_override("font_color", Color("#FFE9AE"))
	b.pressed.connect(func() -> void:
		layer.queue_free()
		_tut_layer = null
		_start_tutorial(lesson))
	col.add_child(b)
	var d := Label.new()
	d.text = tip
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.add_theme_font_size_override("font_size", 13)
	d.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	col.add_child(d)
	return col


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


# 秘籍 1：↑↑↓↓←→←→ABAB
# 只记录按键、不消费事件 —— 方向键同时还要用来在菜单按钮间移动焦点。
func _input(event: InputEvent) -> void:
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


func _grant_cheat_ace() -> void:
	var card := GameData.make_card("ace", 3, "")
	Profile.collection.append(card)
	Profile.save_now()
	Sfx.play("cash")

	var lab := Label.new()
	lab.text = "秘籍 1：获得「底牌」"
	lab.add_theme_font_size_override("font_size", 36)
	lab.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	lab.add_theme_constant_override("outline_size", 10)
	lab.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	lab.offset_top = 150.0
	lab.offset_left = -400.0
	lab.offset_right = 400.0
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lab)
	var tw := lab.create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(lab, "modulate:a", 0.0, 0.6)
	tw.tween_callback(lab.queue_free)
