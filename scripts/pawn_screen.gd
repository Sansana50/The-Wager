extends Control

# 当铺：破产时带进赌场的那副牌组会留在这里。
# 赎回价 = 卡价的 60%（卡价就是养成投入的等价物）。
# 刚掉进去的牌「下一局起」才能赎 —— 否则破产就变成了免费换牌。

const UiTheme = preload("res://scripts/ui_theme.gd")
const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")
const CardView = preload("res://scripts/card_view.gd")
const Sfx = preload("res://scripts/sfx.gd")
const PadHints = preload("res://scripts/pad_hints.gd")
const TouchHelper = preload("res://scripts/touch_helper.gd")

const CARD_SC := 0.78

var cards = null
var grid: GridContainer
var bank_label: Label
var message_label: Label


func _ready() -> void:
	# 场景一进来就把焦点交给第一个可交互控件，手柄不用先瞎按一下
	UiTheme.focus_first(self)
	PadHints.attach(self, [["pad_nav", "移动"], ["ui_accept", "确认"], ["ui_cancel", "返回"]])
	TouchHelper.attach(self)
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
	back.add_theme_stylebox_override("normal", UiTheme.make_box(Color("#0D1713"), Color("#2C4438"), 10, 1))
	back.add_theme_stylebox_override("hover", UiTheme.make_box(Color("#162921"), UiTheme.C_GOLD_HI, 10, 1))
	back.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	back.pressed.connect(_go_back)
	top.add_child(back)

	var title := Label.new()
	title.text = "当 铺"
	title.add_theme_font_override("font", UiTheme.make_font(true))
	UiTheme.style_title(title)
	top.add_child(title)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	var bank_pill := PanelContainer.new()
	var bp_sb := UiTheme.make_box(Color(0.027, 0.071, 0.055, 0.92), UiTheme.C_GOLD_DIM, 99, 1)
	bp_sb.content_margin_left = 14.0
	bp_sb.content_margin_right = 16.0
	bp_sb.content_margin_top = 6.0
	bp_sb.content_margin_bottom = 6.0
	bank_pill.add_theme_stylebox_override("panel", bp_sb)
	top.add_child(bank_pill)

	bank_label = Label.new()
	bank_label.add_theme_font_override("font", UiTheme.make_font(true))
	bank_label.add_theme_font_size_override("font_size", 17)
	bank_label.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	bank_pill.add_child(bank_label)

	var sub_box := PanelContainer.new()
	var s_col := Color("#E0B453") if Profile.pawn_locked else Color("#32D486")
	var sb_sb := UiTheme.make_box(Color(s_col.r, s_col.g, s_col.b, 0.08), Color(s_col.r, s_col.g, s_col.b, 0.35), 10, 1)
	sb_sb.content_margin_left = 14.0
	sb_sb.content_margin_right = 14.0
	sb_sb.content_margin_top = 8.0
	sb_sb.content_margin_bottom = 8.0
	sub_box.add_theme_stylebox_override("panel", sb_sb)
	vb.add_child(sub_box)

	var sub := Label.new()
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", s_col.lightened(0.20))
	if Profile.pawn_locked:
		sub.text = "⏳ 典当锁定期：破产时带进来的牌组押在这里，要等你再开一局之后才能赎回。"
	else:
		sub.text = "✦ 赎回开放中：破产时带进来的牌组押在这里。赎回价是它身价的 %d%%，牌不会消失，只会等你。" % [
			int(round(Profile.PAWN_REDEEM_RATIO * 100.0))]
	sub_box.add_child(sub)

	# ---- 当铺里的卡 ----
	if Profile.pawn.is_empty():
		var emp_box := PanelContainer.new()
		emp_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var eb_sb := UiTheme.make_box(Color(0.022, 0.048, 0.038, 0.85), Color(0.14, 0.27, 0.21, 0.60), 16, 1)
		emp_box.add_theme_stylebox_override("panel", eb_sb)
		vb.add_child(emp_box)
		var empty := Label.new()
		empty.text = "当铺里空着，目前没有被典当的牌。"
		empty.add_theme_font_size_override("font_size", 17)
		empty.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		emp_box.add_child(empty)
	else:
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		vb.add_child(scroll)
		var center := CenterContainer.new()
		center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(center)
		grid = GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 18)
		grid.add_theme_constant_override("v_separation", 18)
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
	var afford := Profile.bank >= price and not Profile.pawn_locked

	var ticket := PanelContainer.new()
	var tk_sb := UiTheme.make_box(Color(0.025, 0.055, 0.044, 0.92), Color(0.54, 0.40, 0.16, 0.65), 14, 1)
	tk_sb.set_content_margin_all(10)
	ticket.add_theme_stylebox_override("panel", tk_sb)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	ticket.add_child(box)

	box.add_child(cards.make_card(card, func() -> void: pass, Callable(), CARD_SC))

	var price_label := Label.new()
	price_label.text = "赎回 %d 金" % price
	price_label.add_theme_font_override("font", UiTheme.make_font(true))
	price_label.add_theme_font_size_override("font_size", 15)
	price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price_label.add_theme_color_override("font_color",
		UiTheme.C_GOLD_HI if Profile.bank >= price else Color("#F05248"))
	box.add_child(price_label)

	var take := Button.new()
	take.custom_minimum_size = Vector2(0, 38)
	take.add_theme_font_override("font", UiTheme.make_font(true))
	take.add_theme_font_size_override("font_size", 14)
	if Profile.pawn_locked:
		take.text = "下一局起可赎"
		take.disabled = true
	else:
		take.text = "赎 回"
		if afford:
			take.add_theme_stylebox_override("normal", UiTheme.make_box(Color("#3A2B12"), UiTheme.C_GOLD, 9, 1))
			take.add_theme_stylebox_override("hover", UiTheme.make_box(Color("#543E19"), UiTheme.C_GOLD_HI, 9, 1))
			take.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
		take.disabled = Profile.bank < price
		take.pressed.connect(_redeem.bind(index))
	box.add_child(take)

	return ticket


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
