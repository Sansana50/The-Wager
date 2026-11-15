extends Control

# 卡组编辑器：从收藏里挑 9 张，配下一局要用的牌组。

const UiTheme = preload("res://scripts/ui_theme.gd")
const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")
const CardView = preload("res://scripts/card_view.gd")

# 卡组页的卡面尺寸（和战斗里同一套版式，只是整体缩小）
const CARD_SC := 0.62

var cards = null
var grid: GridContainer
var deck_row: HBoxContainer
var deck_label: Label
var hint_label: Label
var overlay: PanelContainer
var overlay_box: VBoxContainer

# 缩略图尺寸：卡组最多 9 张，要能一行排下
const THUMB_W := 128
const THUMB_H := 54


func _ready() -> void:
	theme = UiTheme.build_theme()
	UiTheme.add_background(self)
	cards = CardView.new(self)
	Profile.ensure_ready()
	var args := OS.get_cmdline_user_args()
	if "shotdeck" in args or "shotdetail" in args:
		# 开发用：塞一副半满的牌组，看「已放入」的置灰效果
		var starter := GameData.normalize_deck(GameData.STARTER_DECKS[1]["cards"])
		Profile.collection = starter.duplicate()
		Profile.active_deck = starter.slice(0, 4).duplicate()
	_rebuild()
	if "shotdetail" in args and Profile.collection.size() > 0:
		_open_detail(Profile.collection[0], 0, false)
	if "shot" in args or "shotdeck" in args or "shotdetail" in args:
		_capture()


func _capture() -> void:
	await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_png("user://shot.png")
	print("SHOT_SAVED")
	get_tree().quit()


# ------------------------------------------------------------
#  重建整个界面（改了卡组就整体重画，省掉同步状态的心智负担）
# ------------------------------------------------------------
func _rebuild() -> void:
	for child in get_children():
		if child is MarginContainer:
			child.queue_free()

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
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
	title.text = "卡 组"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", UiTheme.C_GOLD)
	top.add_child(title)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	var bank_label := Label.new()
	bank_label.text = "银行 %d　｜　入场费 %d" % [Profile.bank, GameData.ENTRY_FEE]
	bank_label.add_theme_font_size_override("font_size", 17)
	top.add_child(bank_label)

	# ---- 当前卡组 ----
	deck_label = Label.new()
	deck_label.text = "当前卡组"
	deck_label.add_theme_font_size_override("font_size", 17)
	deck_label.add_theme_color_override("font_color", UiTheme.C_TEXT)
	vb.add_child(deck_label)

	deck_row = HBoxContainer.new()
	deck_row.add_theme_constant_override("separation", 6)
	vb.add_child(deck_row)

	hint_label = Label.new()
	hint_label.add_theme_font_size_override("font_size", 14)
	vb.add_child(hint_label)

	# ---- 收藏 ----
	var coll_label := Label.new()
	if Profile.collection.is_empty():
		coll_label.text = "收藏是空的 —— 回主页开一局，选一套起始卡组"
	else:
		coll_label.text = "收藏（点开看完整卡面）　共 %d 张" % Profile.collection.size()
	coll_label.add_theme_font_size_override("font_size", 15)
	coll_label.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	vb.add_child(coll_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)

	grid = GridContainer.new()
	grid.columns = 9
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)

	_refresh()
	if overlay != null:
		move_child(overlay, -1)   # 遮罩永远画在最上面


# ------------------------------------------------------------
#  卡片详情：缩略图只给名字和等级，点开才看完整卡面
# ------------------------------------------------------------
func _ensure_overlay() -> void:
	if overlay != null:
		move_child(overlay, -1)
		return
	overlay = PanelContainer.new()
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.02, 0.05, 0.04, 0.97)
	overlay.add_theme_stylebox_override("panel", st)
	overlay.visible = false

	var center := CenterContainer.new()
	overlay.add_child(center)

	overlay_box = VBoxContainer.new()
	overlay_box.add_theme_constant_override("separation", 14)
	overlay_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(overlay_box)


func _close_detail() -> void:
	if overlay != null:
		overlay.visible = false


func _open_detail(card, index: int, from_deck: bool) -> void:
	_ensure_overlay()
	for child in overlay_box.get_children():
		overlay_box.remove_child(child)
		child.queue_free()

	var title := Label.new()
	title.text = "卡组里" if from_deck else "收藏里"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_box.add_child(title)

	# 完整卡面
	overlay_box.add_child(cards.make_card(card, func() -> void: pass, Callable(), 1.0))

	var info := Label.new()
	info.add_theme_font_size_override("font_size", 15)
	info.add_theme_color_override("font_color", UiTheme.C_GOLD)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.text = "售价 %d 金币　｜　同名 %d 张" % [
		GameData.card_price(card),
		Profile.same_name_count(GameData.card_id(card)),
	]
	overlay_box.add_child(info)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	overlay_box.add_child(row)

	if from_deck:
		var take := Button.new()
		take.text = "移出卡组"
		take.custom_minimum_size = Vector2(160, 44)
		take.pressed.connect(func() -> void:
			_close_detail()
			_remove_at(index)
		)
		row.add_child(take)
	else:
		var add := Button.new()
		add.custom_minimum_size = Vector2(160, 44)
		var used := Profile.in_active_deck(card)
		var capped := Profile.same_name_count(GameData.card_id(card)) >= Profile.MAX_SAME_CARD
		var full := Profile.active_deck.size() >= Profile.MAX_DECK
		if used:
			add.text = "已经在卡组里"
			add.disabled = true
		elif capped:
			add.text = "同名已 %d 张" % Profile.MAX_SAME_CARD
			add.disabled = true
		elif full:
			add.text = "卡组已满"
			add.disabled = true
		else:
			add.text = "加入卡组"
			add.pressed.connect(func() -> void:
				_close_detail()
				_add_card(index)
			)
		row.add_child(add)

	var close := Button.new()
	close.text = "关闭"
	close.custom_minimum_size = Vector2(120, 44)
	close.pressed.connect(_close_detail)
	row.add_child(close)

	overlay.visible = true



# ------------------------------------------------------------
#  刷新卡组行 / 提示
# ------------------------------------------------------------
func _refresh() -> void:
	for child in deck_row.get_children():
		deck_row.remove_child(child)
		child.queue_free()

	for i in Profile.active_deck.size():
		var card = Profile.active_deck[i]
		deck_row.add_child(_thumb(card, _open_detail.bind(card, i, true)))

	var n := Profile.active_deck.size()
	deck_label.text = "当前卡组　%d / %d" % [n, Profile.MAX_DECK]
	if n == Profile.MAX_DECK:
		hint_label.text = "满了。点开上面的卡可以移出。"
		hint_label.add_theme_color_override("font_color", Color(0.55, 0.85, 0.62))
	else:
		hint_label.text = "还差 %d 张。点开下面的卡，选「加入卡组」。" % (Profile.MAX_DECK - n)
		hint_label.add_theme_color_override("font_color", Color(0.9, 0.75, 0.45))

	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	var full := Profile.active_deck.size() >= Profile.MAX_DECK
	for i in Profile.collection.size():
		var card = Profile.collection[i]
		var chip: Control = _thumb(card, _open_detail.bind(card, i, false))
		var used := Profile.in_active_deck(card)
		var capped := Profile.same_name_count(GameData.card_id(card)) >= Profile.MAX_SAME_CARD
		if used:
			chip.modulate = Color(0.55, 0.6, 0.55, 0.55)   # 已经放进牌组了
		elif capped:
			chip.modulate = Color(1, 0.85, 0.6, 0.45)      # 同名到 3 张，加不进去
		elif full:
			chip.modulate = Color(1, 1, 1, 0.45)           # 牌组满了
		grid.add_child(chip)


# ------------------------------------------------------------
#  缩略图：只给等级和名字，点开看完整卡面
# ------------------------------------------------------------
func _thumb(card, on_open: Callable) -> Control:
	var tint := UiTheme.archetype_color(GameData.card_tags(card))

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(THUMB_W, THUMB_H)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var style := StyleBoxFlat.new()
	style.bg_color = Color("#16211D")
	style.border_color = tint.darkened(0.1)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", style)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(hb)

	var lv := Label.new()
	lv.text = GameData.roman_level(GameData.card_lv(card))
	lv.add_theme_font_size_override("font_size", 18)
	lv.add_theme_color_override("font_color", UiTheme.C_GOLD)
	lv.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(lv)

	var name_label := Label.new()
	name_label.text = GameData.card_name(card)
	name_label.add_theme_font_size_override("font_size", 16)
	name_label.add_theme_color_override("font_color", UiTheme.C_TEXT)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(name_label)

	# 有词条就给个记号，配牌组的时候一眼能看出哪几张是带词条的
	if GameData.card_affix(card) != "":
		var dot := Label.new()
		dot.text = "◆"
		dot.add_theme_font_size_override("font_size", 11)
		dot.add_theme_color_override("font_color", UiTheme.C_GOLD_DIM)
		dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(dot)

	panel.mouse_entered.connect(_on_thumb_hover.bind(style, tint, true))
	panel.mouse_exited.connect(_on_thumb_hover.bind(style, tint, false))
	panel.gui_input.connect(_on_thumb_input.bind(on_open))
	return panel


func _on_thumb_hover(style: StyleBoxFlat, tint: Color, hovered: bool) -> void:
	style.border_color = UiTheme.C_GOLD if hovered else tint.darkened(0.1)


func _on_thumb_input(event: InputEvent, on_open: Callable) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		on_open.call_deferred()


func _add_card(index: int) -> void:
	if index < 0 or index >= Profile.collection.size():
		return
	if Profile.active_deck.size() >= Profile.MAX_DECK:
		return

	var card = Profile.collection[index]
	# 同一张卡（同一个 uid）只能放一次
	if Profile.in_active_deck(card):
		return
	# 同名卡最多 3 张
	if Profile.same_name_count(GameData.card_id(card)) >= Profile.MAX_SAME_CARD:
		return

	Profile.active_deck.append(GameData.normalize(card))
	_refresh()


func _remove_at(index: int) -> void:
	if index < 0 or index >= Profile.active_deck.size():
		return
	Profile.active_deck.remove_at(index)
	_refresh()


func _go_back() -> void:
	# 收藏够 9 张、但牌组没配满时不许走 —— 否则开局会被自动换成「收藏前 9 张」
	if Profile.collection.size() >= Profile.MAX_DECK \
			and Profile.active_deck.size() != Profile.MAX_DECK:
		hint_label.text = "牌组必须刚好 %d 张才能离开（现在 %d 张）" % [
			Profile.MAX_DECK, Profile.active_deck.size(),
		]
		hint_label.add_theme_color_override("font_color", Color("#C0392B"))
		return
	get_tree().change_scene_to_file("res://menu.tscn")
