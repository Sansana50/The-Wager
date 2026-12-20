extends Control

# 卡店：用银行的钱买卡，买到的直接进收藏。
# 货架每次进店时生成一次；花 30 金币可以刷新。

const UiTheme = preload("res://scripts/ui_theme.gd")
const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")
const CardView = preload("res://scripts/card_view.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Settings = preload("res://scripts/settings.gd")
const PadHints = preload("res://scripts/pad_hints.gd")
const TouchHelper = preload("res://scripts/touch_helper.gd")

var cards = null
var bank_label: Label
var message_label: Label


func _ready() -> void:
	# 场景一进来就把焦点交给第一个可交互控件，手柄不用先瞎按一下
	Settings.ensure_loaded()
	Settings.apply_theme()
	UiTheme.focus_first(self)
	PadHints.attach(self, [["pad_nav", "移动"], ["ui_accept", "确认"], ["ui_cancel", "返回"]])
	TouchHelper.attach(self)
	theme = UiTheme.build_theme()
	Sfx.setup(self)
	UiTheme.add_background(self)
	cards = CardView.new(self)
	Profile.ensure_shop()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("bet="):
			Settings.last_bet = clampi(int(a.substr(4)), 1, 3)
		if a == "fixstock":
			# 开发用：货架钉死三张，好拍押 1 / 押 3 的对照图
			Profile.shop_stock = [
				GameData.make_card("moat", 2, ""),
				GameData.make_card("press", 1, ""),
				GameData.make_card("burn", 1, "poor"),
			]
	_rebuild()
	if "shot" in OS.get_cmdline_user_args():
		_capture()


func _capture() -> void:
	await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_png("user://shot.png")
	print("SHOT_SAVED")
	get_tree().quit()


func _rebuild() -> void:
	for child in get_children():
		if child is MarginContainer:
			child.queue_free()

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
	title.text = "卡 店"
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

	var bp_hb := HBoxContainer.new()
	bp_hb.add_theme_constant_override("separation", 8)
	bank_pill.add_child(bp_hb)

	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(9, 9)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var d_sb := StyleBoxFlat.new()
	d_sb.bg_color = UiTheme.C_GOLD
	d_sb.set_corner_radius_all(5)
	dot.add_theme_stylebox_override("panel", d_sb)
	bp_hb.add_child(dot)

	bank_label = Label.new()
	bank_label.text = "银行 %d" % Profile.bank
	bank_label.add_theme_font_override("font", UiTheme.make_font(true))
	bank_label.add_theme_font_size_override("font_size", 17)
	bank_label.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	bp_hb.add_child(bank_label)

	var sub_box := PanelContainer.new()
	var sb_sb := UiTheme.make_box(Color(0.025, 0.055, 0.044, 0.85), Color(0.14, 0.27, 0.21, 0.70), 10, 1)
	sb_sb.content_margin_left = 14.0
	sb_sb.content_margin_right = 14.0
	sb_sb.content_margin_top = 8.0
	sb_sb.content_margin_bottom = 8.0
	sub_box.add_theme_stylebox_override("panel", sb_sb)
	vb.add_child(sub_box)

	var sub := Label.new()
	sub.text = "买到的卡直接进收藏。货架不卖词条卡 —— 词条只能靠打 Boss 掉。卖完的格子会空出来，刷新要 %d 金币。" % GameData.SHOP_REFRESH_COST
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	sub_box.add_child(sub)

	# ---- 黑金展示柜台（货架）----
	var shelf := PanelContainer.new()
	shelf.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sh_sb := UiTheme.make_box(Color(0.022, 0.048, 0.038, 0.90), Color(0.54, 0.40, 0.16, 0.75), 16, 2)
	sh_sb.set_content_margin_all(22)
	sh_sb.shadow_color = Color(0, 0, 0, 0.55)
	sh_sb.shadow_size = 18
	shelf.add_theme_stylebox_override("panel", sh_sb)
	vb.add_child(shelf)

	var center := CenterContainer.new()
	shelf.add_child(center)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(row)

	if Profile.shop_stock.is_empty():
		var empty := Label.new()
		empty.text = "货架空了。刷新一下，或者明天再来。"
		empty.add_theme_font_size_override("font_size", 17)
		empty.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
		row.add_child(empty)
	else:
		for i in Profile.shop_stock.size():
			row.add_child(_slot(Profile.shop_stock[i], i))

	# ---- 刷新 ----
	var refresh_row := HBoxContainer.new()
	refresh_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(refresh_row)

	var refresh := Button.new()
	refresh.text = "刷新货架（%d 金币）" % GameData.SHOP_REFRESH_COST
	refresh.custom_minimum_size = Vector2(248, 46)
	refresh.add_theme_font_override("font", UiTheme.make_font(true))
	refresh.add_theme_font_size_override("font_size", 15)
	var r_norm := UiTheme.make_box(Color("#3A2B12"), UiTheme.C_GOLD, 11, 2)
	r_norm.shadow_color = Color("#1F1508")
	r_norm.shadow_offset = Vector2(0, 3)
	var r_hov := UiTheme.make_box(Color("#543E19"), UiTheme.C_GOLD_HI, 11, 2)
	r_hov.shadow_color = Color("#1F1508")
	r_hov.shadow_offset = Vector2(0, 3)
	refresh.add_theme_stylebox_override("normal", r_norm)
	refresh.add_theme_stylebox_override("hover", r_hov)
	refresh.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	refresh.disabled = Profile.bank < GameData.SHOP_REFRESH_COST
	refresh.pressed.connect(_refresh_stock)
	refresh_row.add_child(refresh)

	message_label = Label.new()
	message_label.add_theme_font_size_override("font_size", 16)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_color_override("font_color", Color(0.9, 0.75, 0.45))
	vb.add_child(message_label)


# ------------------------------------------------------------
#  一张货 = 和手牌完全一样的卡面 + 价格 + 买下
#  （以前这里自己画了一套居中的版式，和战斗里的卡长得不一样）
# ------------------------------------------------------------
func _slot(card, index: int) -> Control:
	var price := GameData.card_price(card)
	var afford := Profile.bank >= price

	var slot_card := PanelContainer.new()
	var sc_sb := UiTheme.make_box(Color(0.016, 0.036, 0.028, 0.88), Color(0.14, 0.27, 0.21, 0.80), 14, 1)
	sc_sb.set_content_margin_all(12)
	slot_card.add_theme_stylebox_override("panel", sc_sb)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	slot_card.add_child(box)

	box.add_child(cards.make_card(card, func() -> void: pass, Callable(), 1.0,
		GameData.desc_all_bets(card)))

	var price_pill := PanelContainer.new()
	price_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var p_col := Color("#72E8A6") if afford else Color("#F05248")
	var pp_sb := UiTheme.make_box(Color(p_col.r, p_col.g, p_col.b, 0.12), Color(p_col.r, p_col.g, p_col.b, 0.42), 99, 1)
	pp_sb.content_margin_left = 14.0
	pp_sb.content_margin_right = 14.0
	pp_sb.content_margin_top = 3.0
	pp_sb.content_margin_bottom = 3.0
	price_pill.add_theme_stylebox_override("panel", pp_sb)
	var price_label := Label.new()
	price_label.text = "%d 金币" % price
	price_label.add_theme_font_override("font", UiTheme.make_font(true))
	price_label.add_theme_font_size_override("font_size", 16)
	price_label.add_theme_color_override("font_color", p_col.lightened(0.15))
	price_pill.add_child(price_label)
	box.add_child(price_pill)

	var buy := Button.new()
	buy.text = "买 下"
	buy.custom_minimum_size = Vector2(0, 40)
	buy.add_theme_font_override("font", UiTheme.make_font(true))
	buy.add_theme_font_size_override("font_size", 15)
	if afford:
		buy.add_theme_stylebox_override("normal", UiTheme.make_box(Color("#1A5A3E"), Color("#72E8A6"), 10, 1))
		buy.add_theme_stylebox_override("hover", UiTheme.make_box(Color("#237852"), UiTheme.C_GOLD_HI, 10, 1))
		buy.add_theme_color_override("font_color", Color("#F4FFF8"))
	buy.disabled = not afford
	buy.pressed.connect(_buy.bind(index))
	box.add_child(buy)

	return slot_card


func _buy(index: int) -> void:
	if Profile.buy_from_shop(index):
		_rebuild()
		message_label.text = "买下了，已经进收藏。"
	else:
		message_label.text = "钱不够。"


func _refresh_stock() -> void:
	if Profile.bank < GameData.SHOP_REFRESH_COST:
		message_label.text = "钱不够刷新。"
		return
	Profile.bank -= GameData.SHOP_REFRESH_COST
	Profile.refresh_shop()
	_rebuild()


func _go_back() -> void:
	get_tree().change_scene_to_file("res://menu.tscn")


# Esc = 返回（和左上角那个按钮等价）
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	_go_back()
