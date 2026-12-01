extends Control

const UiTheme = preload("res://scripts/ui_theme.gd")
const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")
const Settings = preload("res://scripts/settings.gd")
const Sfx = preload("res://scripts/sfx.gd")

var _title: Label


func _ready() -> void:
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
	if "shot" in OS.get_cmdline_user_args() or "shotresume" in OS.get_cmdline_user_args():
		_capture()
	else:
		_polish_title()
		_fade_in()


func _capture() -> void:
	await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_png("user://shot.png")
	print("SHOT_SAVED")
	get_tree().quit()


func _build() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 这层只是排版用的，不该吃掉鼠标事件 —— 否则盖在上面的小齿轮就点不动了
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(vb)

	var title := Label.new()
	title.text = "下 注"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	vb.add_child(title)
	_title = title

	var sub := Label.new()
	sub.text = "你和庄家的同一张牌桌。他不冒风险，所以你必须冒。"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	vb.add_child(sub)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 26)
	vb.add_child(gap)

	var bank_label := Label.new()
	bank_label.text = "银行 %d　｜　入场费：新手免费 / 普通 %d / 困难 %d" % [
		Profile.bank,
		GameData.mode_fee(GameData.MODE_NORMAL),
		GameData.mode_fee(GameData.MODE_HARD),
	]
	bank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bank_label.add_theme_font_size_override("font_size", 16)
	bank_label.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	vb.add_child(bank_label)

	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 8)
	vb.add_child(gap2)

	var start_btn := _make_button("开 始 游 戏", 280, 56)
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
		var resume_btn := _make_button("继 续 上 一 局", 280, 44)
		resume_btn.add_theme_color_override("font_color", Color("#FFE9AE"))
		resume_btn.tooltip_text = "第 %d 阶段 · 第 %d 场 · 本金 %d" % [
			int(rs.get("stage", 1)) + 1,
			int(rs.get("fight", 0)) + 1,
			int(rs.get("hp", 0)),
		]
		resume_btn.pressed.connect(_resume_game)
		vb.add_child(resume_btn)

	# 教学局：不进正式进度，不赌存档，只把规则走一遍
	# 两课并排：第一课讲押注/出牌/倍率/收手，第二课讲筹码/保险/天赋与合成。
	var tut_row := HBoxContainer.new()
	tut_row.add_theme_constant_override("separation", 8)
	tut_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(tut_row)

	var tut_btn := _make_button("教 学 局", 196, 44)
	tut_btn.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	tut_btn.tooltip_text = "五分钟，只打一场。不用担心输 —— 教学局不扣钱也不丢牌组"
	tut_btn.pressed.connect(_start_tutorial)
	tut_row.add_child(tut_btn)

	var tut2_btn := _make_button("进 阶", 76, 44)
	tut2_btn.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	tut2_btn.tooltip_text = "第二课：筹码、保险、天赋与合成。同样只打一场，不扣钱"
	tut2_btn.pressed.connect(_start_tutorial.bind(2))
	tut_row.add_child(tut2_btn)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(row)

	var deck_btn := _make_button("卡 组", 133, 46)
	deck_btn.pressed.connect(_open_deck)
	row.add_child(deck_btn)

	var shop_btn := _make_button("卡 店", 133, 46)
	shop_btn.pressed.connect(_open_shop)
	row.add_child(shop_btn)

	var fuse_btn := _make_button("合 成", 133, 46)
	fuse_btn.pressed.connect(_open_fuse)
	row.add_child(fuse_btn)

	var pawn_btn := _make_button("当 铺", 133, 46)
	pawn_btn.pressed.connect(_open_pawn)
	row.add_child(pawn_btn)

	var codex_btn := _make_button("图 鉴", 280, 46)
	codex_btn.pressed.connect(_open_codex)
	vb.add_child(codex_btn)

	var quit_btn := _make_button("退 出", 280, 44)
	quit_btn.pressed.connect(_quit_game)
	vb.add_child(quit_btn)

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


func _make_button(text: String, w: int, h: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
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
	_go("res://main.tscn")


func _resume_game() -> void:
	Profile.tutorial_request = false
	Profile.resume_request = true
	_go("res://main.tscn")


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


func _quit_game() -> void:
	get_tree().quit()
