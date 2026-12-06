extends Control

# 卡组编辑器：从收藏里挑 9 张，配下一局要用的牌组。

const UiTheme = preload("res://scripts/ui_theme.gd")
const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")
const CardView = preload("res://scripts/card_view.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Settings = preload("res://scripts/settings.gd")

# 卡组页的卡面尺寸：上方当前卡组按窗口宽度自适应（0.66~0.88），下方收藏用更大更清晰的卡面。
const CARD_SC := 0.85
const DECK_SC_MIN := 0.66
const DECK_SC_MAX := 0.88
const COLL_SC_BASE := 0.85
const COLL_SC_WIDE := 0.90

var cards = null
var grid: GridContainer
var deck_row: HBoxContainer
var deck_label: Label
var hint_label: Label
var cap_label: Label
var bank_label: Label
var overlay: PanelContainer
var overlay_box: VBoxContainer
var _sort_btns: Array = []
var _last_layout_w := 0.0


func _refresh_bank() -> void:
	if bank_label == null:
		return
	bank_label.text = "银行 %d　｜　入场费：新手免费 / 普通 %d / 困难 %d" % [
		Profile.bank,
		GameData.mode_fee(GameData.MODE_NORMAL),
		GameData.mode_fee(GameData.MODE_HARD),
	]
	if cap_label != null:
		cap_label.text = "手牌上限 %d" % GameData.BASE_HAND_CAP

func _ready() -> void:
	# 场景一进来就把焦点交给第一个可交互控件，手柄不用先瞎按一下
	UiTheme.focus_first(self)
	theme = UiTheme.build_theme()
	Sfx.setup(self)
	UiTheme.add_background(self)
	cards = CardView.new(self)
	Profile.ensure_ready()
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("bet="):
			Settings.last_bet = clampi(int(a.substr(4)), 1, 3)
	if "shotdeck" in args or "shotdetail" in args:
		# 开发用：塞一副半满的牌组，看「已放入」的置灰效果
		var starter := GameData.normalize_deck(GameData.STARTER_DECKS[1]["cards"])
		Profile.collection = starter.duplicate()
		Profile.active_deck = starter.slice(0, 4).duplicate()
	_rebuild()
	resized.connect(_on_resized)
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
	UiTheme.style_title(title)
	top.add_child(title)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	bank_label = Label.new()
	bank_label.add_theme_font_size_override("font_size", 16)
	top.add_child(bank_label)

	cap_label = Label.new()
	cap_label.add_theme_font_size_override("font_size", 16)
	cap_label.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	top.add_child(cap_label)
	_refresh_bank()

	# ---- 当前卡组 ----
	deck_label = Label.new()
	deck_label.text = "当前卡组"
	deck_label.add_theme_font_size_override("font_size", 16)
	deck_label.add_theme_color_override("font_color", UiTheme.C_TEXT)
	vb.add_child(deck_label)

	deck_row = HBoxContainer.new()
	deck_row.add_theme_constant_override("separation", _deck_sep())
	deck_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(deck_row)

	hint_label = Label.new()
	hint_label.add_theme_font_size_override("font_size", 14)
	vb.add_child(hint_label)

	# ---- 收藏（带排序）----
	var coll_row := HBoxContainer.new()
	coll_row.add_theme_constant_override("separation", 8)
	vb.add_child(coll_row)

	var coll_label := Label.new()
	if Profile.collection.is_empty():
		coll_label.text = "收藏是空的 —— 回主页开一局，选一套起始卡组"
	else:
		coll_label.text = "收藏（点开看完整卡面）　共 %d 张" % Profile.collection.size()
	coll_label.add_theme_font_size_override("font_size", 16)
	coll_label.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	coll_row.add_child(coll_label)

	var sort_spacer := Control.new()
	sort_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coll_row.add_child(sort_spacer)

	var sort_tip := Label.new()
	sort_tip.text = "排序"
	sort_tip.add_theme_font_size_override("font_size", 14)
	sort_tip.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	coll_row.add_child(sort_tip)

	# 排序只改「收藏」的显示顺序，不动 Profile.collection 本身 ——
	# 详情/加入卡组都是按下标取卡，所以 _refresh 里必须走排序后的索引表。
	_sort_btns = []
	for key in Settings.DECK_SORTS:
		var sk := str(key)
		var b := Button.new()
		b.text = str(Settings.DECK_SORT_NAMES[sk])
		b.custom_minimum_size = Vector2(62, 28)
		b.add_theme_font_size_override("font_size", 14)
		b.toggle_mode = true
		b.button_pressed = (Settings.deck_sort == sk)
		b.pressed.connect(func() -> void:
			Settings.deck_sort = sk
			Settings.save_to_disk()
			_sync_sort_buttons()
			_refresh())
		coll_row.add_child(b)
		_sort_btns.append(b)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)

	grid = GridContainer.new()
	grid.columns = _coll_columns()
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 22)
	# 不 EXPAND_FILL：GridContainer 拉满宽度后是从左边开始铺的，9 列铺不满时
	# 右边会留一条空、左边贴着边 —— 看起来就是「只有右边空了」。
	# 用一层居中的 HBox 包住，让整块网格居中，左右留白对称。
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# 卡面边框往外扩 2px 且圆角，ScrollContainer 会把它裁掉：
	# 第一行看起来「上面被削平」、第一列「左边被切掉」。留 6px 余量。
	var grid_wrap := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		grid_wrap.add_theme_constant_override("margin_" + side, 6)
	grid_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid_wrap)

	var center_row := HBoxContainer.new()
	center_row.alignment = BoxContainer.ALIGNMENT_CENTER
	center_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_wrap.add_child(center_row)
	center_row.add_child(grid)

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

	# 完整卡面（按窗口高度自适应放大，突出展示卡面细节且不顶出屏幕）
	var vh := size.y
	if vh < 100.0:
		vh = get_viewport_rect().size.y
	var detail_sc := clampf((maxf(vh, 720.0) - 320.0) / 280.0, 1.25, 1.65)
	overlay_box.add_child(cards.make_card(card, func() -> void: pass, Callable(), detail_sc,
		GameData.desc_all_bets(card)))

	var info := Label.new()
	info.add_theme_font_size_override("font_size", 16)
	info.add_theme_color_override("font_color", UiTheme.C_GOLD)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.text = "售价 %d 金币　｜　同名 %d 张" % [
		GameData.card_price(card),
		Profile.same_name_count(GameData.card_id(card)),
	]
	overlay_box.add_child(info)

	# ---- 升星台：花金币直接升一级（价格 = 差价，总价和「3 张合成」一样）----
	var up_row := HBoxContainer.new()
	up_row.alignment = BoxContainer.ALIGNMENT_CENTER
	overlay_box.add_child(up_row)

	var up_uid := GameData.card_uid(card)
	var lv_now := GameData.card_lv(card)
	var up_cost := Profile.upgrade_cost(card)
	var up := Button.new()
	up.custom_minimum_size = Vector2(260, 44)
	up.tooltip_text = "价格就是差价：有 3 张同名同级就免费合成，只有 1 张就付差价补上 —— 两边总价一样。"
	if lv_now >= Profile.MAX_CARD_LV:
		up.text = "已经满级（Lv%d）" % lv_now
		up.disabled = true
	elif up_cost <= 0:
		up.text = "无法升星"
		up.disabled = true
	else:
		up.text = "升到 Lv%d（%d 金币）" % [lv_now + 1, up_cost]
		up.disabled = Profile.bank < up_cost
		up.pressed.connect(func() -> void:
			if Profile.upgrade_card(up_uid):
				_close_detail()
				_refresh()
		)
	up_row.add_child(up)

	# ---- 卖卡：收藏减肥（卡组里的牌不能卖）----
	var sell_row := HBoxContainer.new()
	sell_row.alignment = BoxContainer.ALIGNMENT_CENTER
	overlay_box.add_child(sell_row)

	var sell_uid := GameData.card_uid(card)
	var sell := Button.new()
	sell.custom_minimum_size = Vector2(200, 38)
	sell.tooltip_text = "按身价的 30% 卖回给庄家。卡组里的牌不能卖。"
	var sell_gain := Profile.sell_price(card)
	if Profile.in_active_deck(card) or from_deck:
		sell.text = "卡组里的牌不能卖"
		sell.disabled = true
	else:
		sell.text = "卖掉（+%d 金币）" % sell_gain
		sell.pressed.connect(func() -> void:
			if Profile.sell_card(sell_uid):
				_close_detail()
				_refresh()
		)
	sell_row.add_child(sell)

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



func _avail_width() -> float:
	var w := size.x
	if w < 100.0:
		w = get_viewport_rect().size.x
	return maxf(w, 1280.0)


func _deck_sep() -> int:
	return 14 if _avail_width() >= 1600.0 else 10


func _deck_sc() -> float:
	var avail := _avail_width() - 56.0
	var sep := float(_deck_sep())
	var max_w := (avail - 8.0 * sep) / 9.0
	return clampf(max_w / float(CardView.CARD_W), DECK_SC_MIN, DECK_SC_MAX)


func _coll_sc() -> float:
	# 收藏区固定 5 列：按可用宽度把 5 张卡充分放大，留足 24px 间距
	var avail := _avail_width() - 88.0
	var max_w := (avail - 4.0 * 24.0) / 5.0
	return clampf(max_w / float(CardView.CARD_W), 0.96, 1.24)


func _coll_columns() -> int:
	return 5


func _on_resized() -> void:
	var w := _avail_width()
	if absf(w - _last_layout_w) < 24.0:
		return
	_last_layout_w = w
	if deck_row != null:
		deck_row.add_theme_constant_override("separation", _deck_sep())
	if grid != null:
		grid.columns = _coll_columns()
	_refresh()


# ------------------------------------------------------------
#  刷新卡组行 / 提示
# ------------------------------------------------------------
func _refresh() -> void:
	_last_layout_w = _avail_width()
	_refresh_bank()
	for child in deck_row.get_children():
		deck_row.remove_child(child)
		child.queue_free()

	var d_sc := _deck_sc()
	for i in Profile.active_deck.size():
		var card = Profile.active_deck[i]
		deck_row.add_child(cards.make_card(card, _open_detail.bind(card, i, true), Callable(), d_sc,
			GameData.desc_all_bets(card)))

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
	var c_sc := _coll_sc()
	# 按当前排序模式给出「collection 的下标序列」：排序只影响显示顺序，
	# 传入 _open_detail / _add_card 的仍然是真实下标。
	for i in _sorted_indices():
		var card = Profile.collection[i]
		var chip: Control = cards.make_card(card, _open_detail.bind(card, i, false), Callable(), c_sc,
			GameData.desc_all_bets(card))
		var used := Profile.in_active_deck(card)
		var capped := Profile.same_name_count(GameData.card_id(card)) >= Profile.MAX_SAME_CARD
		if used:
			# 已进牌组：压到很深，一眼就能看出「这张已经在上面那排了」
			chip.modulate = Color(0.42, 0.46, 0.42, 0.30)
		elif capped:
			# 加不进去（同名到 3 张）：接近正常亮度，只加一层暖色提示
			chip.modulate = Color(1, 0.88, 0.66, 0.92)
		elif full:
			chip.modulate = Color(1, 1, 1, 0.92)
		else:
			chip.modulate = Color(1, 1, 1, 1.0)            # 可以加进去：满亮
		grid.add_child(chip)


func _sync_sort_buttons() -> void:
	for k in _sort_btns.size():
		var b = _sort_btns[k]
		if b != null and is_instance_valid(b):
			b.button_pressed = (str(Settings.DECK_SORTS[k]) == Settings.deck_sort)


# 流派的固定先后：压 → 守 → 穷 → 快；没有流派标签的排最后。
const TAG_ORDER := {"压": 0, "守": 1, "穷": 2, "快": 3}


func _tag_rank(card) -> int:
	var tags: Array = GameData.card_tags(card)
	if tags.is_empty():
		return 99
	return int(TAG_ORDER.get(str(tags[0]), 99))


func _sorted_indices() -> Array:
	var idx: Array = []
	for i in Profile.collection.size():
		idx.append(i)
	var coll: Array = Profile.collection
	var mode := Settings.deck_sort
	idx.sort_custom(func(a: int, b: int) -> bool:
		var ca = coll[a]
		var cb = coll[b]
		var la := GameData.card_lv(ca)
		var lb := GameData.card_lv(cb)
		var ta := GameData.card_tier(ca)
		var tb := GameData.card_tier(cb)
		match mode:
			"level":
				if la != lb:
					return la > lb
				if ta != tb:
					return ta > tb
				return GameData.card_name(ca) < GameData.card_name(cb)
			"value":
				var va := GameData.card_price(ca)
				var vb := GameData.card_price(cb)
				if va != vb:
					return va > vb
				if la != lb:
					return la > lb
				return GameData.card_name(ca) < GameData.card_name(cb)
			"tier":
				if ta != tb:
					return ta > tb
				if la != lb:
					return la > lb
				return GameData.card_name(ca) < GameData.card_name(cb)
			"archetype":
				var oa := _tag_rank(ca)
				var ob := _tag_rank(cb)
				if oa != ob:
					return oa < ob
				if ta != tb:
					return ta > tb
				return la > lb
			_:
				return GameData.card_name(ca) < GameData.card_name(cb)
	)
	return idx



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
	Profile.save_now()
	_refresh()


func _remove_at(index: int) -> void:
	if index < 0 or index >= Profile.active_deck.size():
		return
	Profile.active_deck.remove_at(index)
	Profile.save_now()
	_refresh()


func _go_back() -> void:
	# 收藏够 9 张、但牌组没配满时先劝住 —— 否则开局会被自动换成「收藏里凑的一套」。
	# 但收藏同名卡过多时（举例：5 张 A + 4 张 B）根本凑不满 9 张合法牌，
	# 这时候拦着就是死锁：本页只有「返回」这一个出口（同名上限在 profile.gd
	# 的 MAX_SAME_CARD = 3）。所以「能不能凑出来」必须问一句再决定拦不拦。
	if Profile.collection.size() >= Profile.MAX_DECK \
			and Profile.active_deck.size() != Profile.MAX_DECK \
			and not Profile.fillable_deck().is_empty():
		hint_label.text = "牌组必须刚好 %d 张才能离开（现在 %d 张）" % [
			Profile.MAX_DECK, Profile.active_deck.size(),
		]
		hint_label.add_theme_color_override("font_color", Color("#C0392B"))
		return
	get_tree().change_scene_to_file("res://menu.tscn")



# Esc：先关卡牌详情，没有详情就走「返回」（里面还有牌组没配满的拦截）
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if overlay != null and overlay.visible:
		_close_detail()
	else:
		_go_back()
