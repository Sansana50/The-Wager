extends Control

# 当铺：破产时带进赌场的那副牌组会留在这里。
# 赎回价 = 卡价的 60%（卡价就是养成投入的等价物）。
# 刚掉进去的牌「下一局起」才能赎 —— 否则破产就变成了免费换牌。

const UiTheme = preload("res://scripts/ui_theme.gd")
const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")
const CardView = preload("res://scripts/card_view.gd")
const Sfx = preload("res://scripts/sfx.gd")

const CARD_SC := 0.65

var cards = null
var grid: GridContainer
var bank_label: Label
var message_label: Label


func _ready() -> void:
	# 场景一进来就把焦点交给第一个可交互控件，手柄不用先瞎按一下
	UiTheme.focus_first(self)
	theme = UiTheme.build_theme()
	Sfx.setup(self)
	UiTheme.add_background(self)
	cards = CardView.new(self)
	Profile.ensure_ready()
	var args := OS.get_cmdline_user_args()
	if "shotpawn" in args or "shotlocked" in args:
		# 开发用：塞几张当铺里的卡
		Profile.pawn = GameData.normalize_deck([
			GameData.make_card("double", 2, "lone"),
			GameData.make_card("press", 1, ""),
			GameData.make_card("moat", 3, ""),
			GameData.make_card("hedge", 1, "harden"),
		])
		Profile.pawn_locked = "shotlocked" in args
	_build()
	if "shot" in args or "shotpawn" in args or "shotlocked" in args:
		_capture()


func _capture() -> void:
	await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_png("user://shot.png")
	print("SHOT_SAVED")
	get_tree().quit()


func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	margin.add_child(vb)

	# ---- 顶栏 ----
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	vb.add_child(top)

	var back := Button.new()
	back.text = "← 返回"
	back.custom_minimum_size = Vector2(110, 40)
	back.pressed.connect(_go_back)
	top.add_child(back)

	var title := Label.new()
	title.text = "当 铺"
	UiTheme.style_title(title)
	top.add_child(title)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	bank_label = Label.new()
	bank_label.add_theme_font_size_override("font_size", 19)
	bank_label.add_theme_color_override("font_color", Color("#8FE3B0"))
	top.add_child(bank_label)

	var sub := Label.new()
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	if Profile.pawn_locked:
		sub.text = "破产时带进来的牌组押在这里。刚押上的那批要等你再开一局之后才能赎。"
	else:
		sub.text = "破产时带进来的牌组押在这里。赎回价是它身价的 %d%%，牌不会消失，只会等你。" % [
			int(round(Profile.PAWN_REDEEM_RATIO * 100.0))]
	vb.add_child(sub)

	# ---- 当铺里的卡 ----
	if Profile.pawn.is_empty():
		var empty := Label.new()
		empty.text = "当铺里空着。"
		empty.add_theme_font_size_override("font_size", 16)
		empty.add_theme_color_override("font_color", Color(0.5, 0.55, 0.5))
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(empty)
	else:
		var center := CenterContainer.new()
		vb.add_child(center)
		grid = GridContainer.new()
		grid.columns = 6
		grid.add_theme_constant_override("h_separation", 16)
		grid.add_theme_constant_override("v_separation", 14)
		center.add_child(grid)
		for i in Profile.pawn.size():
			grid.add_child(_slot(Profile.pawn[i], i))

	message_label = Label.new()
	message_label.add_theme_font_size_override("font_size", 16)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_color_override("font_color", Color(0.9, 0.75, 0.45))
	vb.add_child(message_label)

	_refresh_bank()


func _refresh_bank() -> void:
	if bank_label != null:
		bank_label.text = "银行 %d" % Profile.bank


func _slot(card, index: int) -> Control:
	var price := Profile.pawn_price(card)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.alignment = BoxContainer.ALIGNMENT_CENTER

	box.add_child(cards.make_card(card, func() -> void: pass, Callable(), CARD_SC))

	var price_label := Label.new()
	price_label.text = "赎回 %d" % price
	price_label.add_theme_font_size_override("font_size", 16)
	price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price_label.add_theme_color_override("font_color",
		Color("#8FE3B0") if Profile.bank >= price else Color("#C0392B"))
	box.add_child(price_label)

	var take := Button.new()
	take.custom_minimum_size = Vector2(0, 36)
	if Profile.pawn_locked:
		take.text = "下一局起可赎"
		take.disabled = true
	else:
		take.text = "赎 回"
		take.disabled = Profile.bank < price
		take.pressed.connect(_redeem.bind(index))
	box.add_child(take)

	return box


func _redeem(index: int) -> void:
	if Profile.redeem_from_pawn(index):
		message_label.text = "赎回来了，已经放回收藏。"
	else:
		message_label.text = "钱不够。"
	_rebuild()


func _rebuild() -> void:
	for child in get_children():
		if child is MarginContainer:
			child.queue_free()
	_build()


func _go_back() -> void:
	get_tree().change_scene_to_file("res://menu.tscn")


# Esc = 返回（和左上角那个按钮等价）
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	_go_back()
