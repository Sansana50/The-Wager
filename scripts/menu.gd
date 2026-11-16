extends Control

const UiTheme = preload("res://scripts/ui_theme.gd")
const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")
const Settings = preload("res://scripts/settings.gd")


func _ready() -> void:
	theme = UiTheme.build_theme()
	UiTheme.add_background(self)
	Settings.ensure_loaded()
	Settings.apply_display()
	if not get_tree().root.size_changed.is_connected(Settings.apply_display):
		get_tree().root.size_changed.connect(Settings.apply_display)
	Profile.enable_persistence()
	Profile.mode = Settings.default_mode
	_build()
	if "shot" in OS.get_cmdline_user_args():
		_capture()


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
	title.add_theme_color_override("font_color", UiTheme.C_GOLD)
	vb.add_child(title)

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
	return b


func _start_game() -> void:
	get_tree().change_scene_to_file("res://main.tscn")


func _open_codex() -> void:
	get_tree().change_scene_to_file("res://codex.tscn")


func _open_deck() -> void:
	get_tree().change_scene_to_file("res://deck.tscn")


func _open_shop() -> void:
	get_tree().change_scene_to_file("res://shop.tscn")


func _open_fuse() -> void:
	get_tree().change_scene_to_file("res://fuse.tscn")


func _open_pawn() -> void:
	get_tree().change_scene_to_file("res://pawn.tscn")


func _open_settings() -> void:
	get_tree().change_scene_to_file("res://settings.tscn")


func _quit_game() -> void:
	get_tree().quit()
