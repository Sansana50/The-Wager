extends Control

# 卡组编辑器：从收藏里挑 9 张，配下一局要用的牌组。

const UiTheme = preload("res://scripts/ui_theme.gd")
const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")
const CardView = preload("res://scripts/card_view.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Settings = preload("res://scripts/settings.gd")
const PadHints = preload("res://scripts/pad_hints.gd")
const TouchHelper = preload("res://scripts/touch_helper.gd")
const SwitchCompat = preload("res://scripts/switch_compat.gd")

# 卡组页的卡面尺寸与图鉴保持一致：上方当前卡组按窗口宽度自适应，下方收藏固定 5 列 0.84 缩放。
const CARD_SC := 0.84
const DECK_SC_MIN := 0.66
const DECK_SC_MAX := 0.84
const GRID_SC := 0.84
const BIG_SC := 1.15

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
var _slot_btns: Array = []
var _tag_filter := ""
var _only_affix := false
var _only_foil := false
var _only_lv2 := false
var _last_layout_w := 0.0
var _focus_back: Control = null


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
	PadHints.attach(self, [["pad_nav", "移动"], ["ui_accept", "确认"], ["ui_cancel", "返回"]])
	TouchHelper.attach(self)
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
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	margin.add_child(vb)

	# ---- 顶栏（对齐图鉴）----
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	vb.add_child(top)

	var back := Button.new()
	back.text = "← 返回"
	back.custom_minimum_size = Vector2(110, 40)
	back.add_theme_stylebox_override("normal", UiTheme.make_box(Color("#0D1713"), Color("#2C4438"), 10, 1))
	back.add_theme_stylebox_override("hover", UiTheme.make_box(Color("#162921"), UiTheme.C_GOLD_HI, 10, 1))
	back.add_theme_stylebox_override("pressed", UiTheme.make_box(Color("#1E332A"), UiTheme.C_GOLD, 10, 1))
	back.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	back.pressed.connect(_go_back)
	top.add_child(back)

	var title := Label.new()
	title.text = "卡 组"
	title.add_theme_font_override("font", UiTheme.make_font(true))
	UiTheme.style_title(title)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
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

	# ---- 当前卡组（含 3 套预设槽位切换）----
	var deck_hdr := HBoxContainer.new()
	deck_hdr.add_theme_constant_override("separation", 10)
	vb.add_child(deck_hdr)

	deck_label = Label.new()
	deck_label.text = "当前卡组"
	deck_label.add_theme_font_size_override("font_size", 16)
	deck_label.add_theme_color_override("font_color", UiTheme.C_TEXT)
	deck_hdr.add_child(deck_label)

	_slot_btns = []
	Profile.ensure_deck_slots()
	var slot_tray := PanelContainer.new()
	var slot_tray_sb := UiTheme.make_box(UiTheme.c("panel_deep", Color("#060E0B")), UiTheme.c("panel_edge", Color("#1F3D30")), 12, 1)
	slot_tray_sb.set_content_margin_all(3)
	slot_tray.add_theme_stylebox_override("panel", slot_tray_sb)
	deck_hdr.add_child(slot_tray)
	var slot_hb := HBoxContainer.new()
	slot_hb.add_theme_constant_override("separation", 4)
	slot_tray.add_child(slot_hb)
	for s_idx in Profile.DECK_SLOT_COUNT:
		var idx := s_idx
		var sb_btn := _pill_button(str(Profile.deck_slots[idx].get("name", "卡组 %d" % (idx + 1))), 82, 28, Profile.active_slot == idx)
		sb_btn.pressed.connect(func() -> void:
			Profile.switch_deck_slot(idx)
			Sfx.play("click")
			_sync_slot_buttons()
			_refresh())
		slot_hb.add_child(sb_btn)
		_slot_btns.append(sb_btn)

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

	# 筛选：流派 + 词条 / 镭射 / Lv2+（与图鉴同款胶囊按钮）
	for tf in ["", "压", "守", "穷", "快"]:
		var fkey := str(tf)
		var fb := _pill_button("全部" if fkey == "" else fkey, 44 if fkey != "" else 54, 30, _tag_filter == fkey)
		fb.pressed.connect(func() -> void:
			_tag_filter = fkey
			_rebuild())
		coll_row.add_child(fb)

	for spec in [["词条", "_only_affix"], ["镭射", "_only_foil"], ["Lv2+", "_only_lv2"]]:
		var lbl := str(spec[0])
		var prop := str(spec[1])
		var tb := _pill_button(lbl, 54, 30, bool(get(prop)))
		tb.pressed.connect(func() -> void:
			set(prop, not bool(get(prop)))
			_refresh())
		coll_row.add_child(tb)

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
		var b := _pill_button(str(Settings.DECK_SORT_NAMES[sk]), 62, 30, Settings.deck_sort == sk)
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
	scroll.follow_focus = true
	vb.add_child(scroll)

	grid = GridContainer.new()
	grid.columns = _coll_columns()
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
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
	if _focus_back != null and is_instance_valid(_focus_back) and _focus_back.is_visible_in_tree():
		_focus_back.call_deferred("grab_focus")
		_focus_back = null
	else:
		UiTheme.focus_first(self)


func _open_detail(card, index: int, from_deck: bool) -> void:
	if overlay == null or not overlay.visible:
		_focus_back = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	_ensure_overlay()
	for child in overlay_box.get_children():
		overlay_box.remove_child(child)
		child.queue_free()

	# ---- 与图鉴一致的左大卡（1.15x）+ 右侧信息与操作双栏 ----
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 26)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	overlay_box.add_child(body)

	body.add_child(cards.make_card(card, func() -> void: pass, Callable(), BIG_SC,
		GameData.desc_all_bets(card)))

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.custom_minimum_size = Vector2(440, 0)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(right)

	var title := Label.new()
	title.text = "%s　·　%s" % [GameData.card_name(card), "卡组里" if from_deck else "收藏里"]
	title.add_theme_font_override("font", UiTheme.make_font(true))
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", UiTheme.c("text", UiTheme.C_TEXT))
	right.add_child(title)

	var lv_now := GameData.card_lv(card)
	var tier := GameData.card_tier(card)
	var tags := GameData.card_tags(card)
	var sub := Label.new()
	sub.text = "%s　·　%s　·　%s" % [
		GameData.roman_level(lv_now),
		GameData.TIER_NAMES[tier],
		" · ".join(PackedStringArray(tags)),
	]
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", GameData.lv_color(lv_now))
	right.add_child(sub)

	var info := Label.new()
	info.add_theme_font_size_override("font_size", 15)
	info.add_theme_color_override("font_color", UiTheme.C_GOLD)
	info.text = "售价 %d 金币　｜　同名 %d 张" % [
		GameData.card_price(card),
		Profile.same_name_count(GameData.card_id(card)),
	]
	right.add_child(info)

	# ---- 升星台 ----
	var up_uid := GameData.card_uid(card)
	var up_cost := Profile.upgrade_cost(card)
	var up := Button.new()
	up.custom_minimum_size = Vector2(280, 42)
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
	right.add_child(up)

	# ---- 词条工坊：重铸 / 转移 ----
	var aff_row := HBoxContainer.new()
	aff_row.add_theme_constant_override("separation", 10)
	right.add_child(aff_row)

	var cur_aff := GameData.card_affix(card)
	var rf_cost := GameData.reforge_cost(card)
	var rf_btn := Button.new()
	rf_btn.custom_minimum_size = Vector2(180, 38)
	rf_btn.text = ("洗词条" if cur_aff != "" else "铸词条") + "（%d 金）" % rf_cost
	rf_btn.disabled = Profile.bank < rf_cost
	rf_btn.tooltip_text = "花金币为这张卡随机重铸一条新词条。"
	rf_btn.pressed.connect(func() -> void:
		var updated := Profile.reforge_card_affix(up_uid)
		if not updated.is_empty():
			Sfx.play("fuse")
			_open_detail(updated, index, from_deck)
			_refresh())
	aff_row.add_child(rf_btn)

	if cur_aff != "" and Profile.collection.size() > 1:
		var tr_btn := Button.new()
		tr_btn.custom_minimum_size = Vector2(180, 38)
		tr_btn.text = "转移词条（%d 金）" % GameData.TRANSFER_AFFIX_COST
		tr_btn.disabled = Profile.bank < GameData.TRANSFER_AFFIX_COST
		tr_btn.tooltip_text = "把当前词条转移到收藏里的另一张卡上（原卡词条清空）。"
		tr_btn.pressed.connect(func() -> void:
			_open_transfer_picker(up_uid))
		aff_row.add_child(tr_btn)

	# ---- 卖卡：收藏减肥（卡组里的牌不能卖）----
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
	right.add_child(sell)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	right.add_child(row)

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
	UiTheme.focus_first(overlay_box)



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
	# 与图鉴卡牌页保持一致：固定 5 列、0.84 缩放
	return GRID_SC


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
		grid.add_child(_tint_wrap(chip, UiTheme.archetype_color(GameData.card_tags(card))))


func _sync_sort_buttons() -> void:
	for k in _sort_btns.size():
		var b = _sort_btns[k]
		if b != null and is_instance_valid(b):
			b.button_pressed = (str(Settings.DECK_SORTS[k]) == Settings.deck_sort)


func _sync_slot_buttons() -> void:
	for k in _slot_btns.size():
		var b = _slot_btns[k]
		if b != null and is_instance_valid(b):
			b.button_pressed = (k == Profile.active_slot)


func _open_transfer_picker(from_uid: int) -> void:
	if overlay == null or not overlay.visible:
		_focus_back = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	_ensure_overlay()
	for child in overlay_box.get_children():
		overlay_box.remove_child(child)
		child.queue_free()

	var title := Label.new()
	title.text = "选择接收词条的目标卡（手续费 %d 金）" % GameData.TRANSFER_AFFIX_COST
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_box.add_child(title)

	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(960, 420)
	sc.follow_focus = true
	overlay_box.add_child(sc)

	var pick_grid := GridContainer.new()
	pick_grid.columns = 5
	pick_grid.add_theme_constant_override("h_separation", 14)
	pick_grid.add_theme_constant_override("v_separation", 14)
	sc.add_child(pick_grid)

	for c in Profile.collection:
		var t_uid := GameData.card_uid(c)
		if t_uid == from_uid:
			continue
		pick_grid.add_child(cards.make_card(c, func() -> void:
			if Profile.transfer_card_affix(from_uid, t_uid):
				Sfx.play("fuse")
				_close_detail()
				_refresh()
		, Callable(), 0.72, GameData.desc_all_bets(c)))

	var cancel := Button.new()
	cancel.text = "取消"
	cancel.custom_minimum_size = Vector2(140, 42)
	cancel.pressed.connect(_close_detail)
	overlay_box.add_child(cancel)
	overlay.visible = true
	UiTheme.focus_first(overlay_box)
	UiTheme.focus_first(overlay_box)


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
		var c = Profile.collection[i]
		if _tag_filter != "" and not GameData.card_tags(c).has(_tag_filter):
			continue
		if _only_affix and GameData.card_affix(c) == "":
			continue
		if _only_foil and int(c.get("foil", 0)) <= 0:
			continue
		if _only_lv2 and GameData.card_lv(c) < 2:
			continue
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


func _pill_button(text: String, w: int, h: int, active: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	b.toggle_mode = true
	b.button_pressed = active
	b.add_theme_font_override("font", UiTheme.make_font(true))
	b.add_theme_font_size_override("font_size", 13)
	var t_norm := UiTheme.make_box(Color("#0D1512"), Color("#22352C"), 8, 1)
	var t_hov := UiTheme.make_box(UiTheme.c("panel_card").lightened(0.08), Color(0.87, 0.71, 0.35, 0.45), 8, 1)
	var t_on := UiTheme.make_box(Color("#1E332A"), UiTheme.C_GOLD, 8, 1)
	b.add_theme_stylebox_override("normal", t_norm)
	b.add_theme_stylebox_override("hover", t_hov)
	b.add_theme_stylebox_override("pressed", t_on)
	b.add_theme_stylebox_override("hover_pressed", t_on)
	b.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	b.add_theme_color_override("font_hover_color", UiTheme.C_TEXT)
	b.add_theme_color_override("font_pressed_color", UiTheme.C_GOLD_HI)
	b.add_theme_color_override("font_hover_pressed_color", UiTheme.C_GOLD_HI)
	return b


func _tint_wrap(inner: Control, tint: Color) -> Control:
	var wrap := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0, 0, 0, 0)
	st.border_color = tint
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	st.set_content_margin_all(2)
	st.shadow_color = Color(tint.r, tint.g, tint.b, 0.28)
	st.shadow_size = 0 if SwitchCompat.is_low_gpu() else 7
	wrap.add_theme_stylebox_override("panel", st)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(inner)
	return wrap
