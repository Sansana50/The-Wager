extends Control

const UiTheme = preload("res://scripts/ui_theme.gd")
const Settings = preload("res://scripts/settings.gd")
const GameData = preload("res://scripts/game_data.gd")
const CardView = preload("res://scripts/card_view.gd")
const EnemyPortrait = preload("res://scripts/enemy_portrait.gd")
const Sfx = preload("res://scripts/sfx.gd")

# 网格里卡面的缩放：一屏 5 列（卡面 + 流派描边），36 张卡两屏看完
const GRID_SC := 0.84
# 天赋卡面的缩放：图鉴 4 列中卡，一屏 12 张
const AUG_SC := 0.84
# 放大视图里卡面的缩放
const BIG_SC := 1.15

# 搜索框的占位提示，按页签换
const SEARCH_HINTS := {
	"cards": "卡名、标签、描述里的字",
	"augments": "天赋名或效果里的字",
	"affixes": "词条名、类别或效果里的字",
	"enemies": "敌人名、规则或描述里的字",
	"glossary": "名词或解释里的字",
}

var grid: GridContainer
var cards = null
var tab_buttons := {}

# 搜索：五个页签共用一个输入框，切换页签时只换占位提示、不清搜索词 ——
# 玩家常常是「在卡牌里搜「赌」，再想去天赋里搜同一个字」。
var search_edit: LineEdit
var count_label: Label
var sort_btn: Button
# 卡牌页的排序：false = 按稀有度（小注→中注→重注），true = 按卡名。
# 卡名排序用的是字符码位序，不是拼音 —— 但它稳定，玩家找一张自己已经认识的卡够用。
var sort_by_name := false
var cur_kind := "cards"
var search_text := ""
# 筛选：卡牌页按流派（压/守/穷/快），天赋页按类别（规则/牌组/数值/收益）。
# 空字符串 = 全部。
var filter_row: HBoxContainer
var card_filter := ""
var aug_filter := ""
var _detail_kind := "card"

var overlay: PanelContainer
var detail_box: VBoxContainer
var _detail_id := ""
var _detail_lv := 1


func _ready() -> void:
	Settings.ensure_loaded()
	# 场景一进来就把焦点交给第一个可交互控件，手柄不用先瞎按一下
	UiTheme.focus_first(self)
	theme = UiTheme.build_theme()
	Sfx.setup(self)
	UiTheme.add_background(self)
	cards = CardView.new(self)
	_build()
	if _wants_shot():
		_capture()
	elif OS.get_cmdline_user_args().is_empty():
		_fade_in()


func _wants_shot() -> bool:
	var args := OS.get_cmdline_user_args()
	for flag in ["shot", "shotglossary", "shotaugments", "shotaffixes", "shotenemies", "shotcard", "shotcard3", "shotaug"]:
		if flag in args:
			return true
	return false


func _capture() -> void:
	await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	if "shotcard" in args:
		_open_card("guard", 1)
	elif "shotcard3" in args:
		_open_card("burn", 3)
	elif "shotaug" in args:
		# 天赋详情层截图（图鉴改造后新增，方便目视核对）
		_render("augments", false)
		_open_augment("iron_grip")
	await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_png("user://shot.png")
	print("SHOT_SAVED")
	get_tree().quit()


func _build() -> void:
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	root.add_child(top)

	var back := Button.new()
	back.text = "← 返回"
	back.custom_minimum_size = Vector2(110, 40)
	back.add_theme_stylebox_override("normal", UiTheme.make_box(Color("#0D1713"), Color("#2C4438"), 10, 1))
	back.add_theme_stylebox_override("hover", UiTheme.make_box(Color("#162921"), UiTheme.C_GOLD_HI, 10, 1))
	back.add_theme_stylebox_override("pressed", UiTheme.make_box(Color("#1E332A"), UiTheme.C_GOLD, 10, 1))
	back.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	back.pressed.connect(_back)
	top.add_child(back)

	var title := Label.new()
	title.text = "图 鉴"
	title.add_theme_font_override("font", UiTheme.make_font(true))
	UiTheme.style_title(title)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	top.add_child(title)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	root.add_child(tabs)

	# 筛选行：卡牌页选流派、天赋页选类别。
	filter_row = HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 8)
	root.add_child(filter_row)

	# 连体黑金胶囊页签底座
	var tab_tray := PanelContainer.new()
	var tray_sb := UiTheme.make_box(UiTheme.c("panel_deep", Color("#060E0B")), UiTheme.c("panel_edge", Color("#1F3D30")), 12, 1)
	tray_sb.set_content_margin_all(4)
	tab_tray.add_theme_stylebox_override("panel", tray_sb)
	tabs.add_child(tab_tray)

	var tab_hb := HBoxContainer.new()
	tab_hb.add_theme_constant_override("separation", 4)
	tab_tray.add_child(tab_hb)

	var group := ButtonGroup.new()
	var defs := [["cards", "卡牌"], ["augments", "天赋"], ["affixes", "词条"], ["enemies", "敌人"], ["glossary", "名词"]]
	var t_norm := UiTheme.make_box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 9, 0)
	var t_hov := UiTheme.make_box(UiTheme.c("panel_card").lightened(0.08), Color(0.87, 0.71, 0.35, 0.35), 9, 1)
	var t_on := UiTheme.make_box(Color(UiTheme.c("accent_lo").r, UiTheme.c("accent_lo").g, UiTheme.c("accent_lo").b, 0.45), UiTheme.c("accent", UiTheme.C_GOLD), 9, 1)
	for i in defs.size():
		var b := Button.new()
		b.text = defs[i][1]
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(96, 34)
		b.add_theme_font_override("font", UiTheme.make_font(true))
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_stylebox_override("normal", t_norm)
		b.add_theme_stylebox_override("hover", t_hov)
		b.add_theme_stylebox_override("pressed", t_on)
		b.add_theme_stylebox_override("hover_pressed", t_on)
		b.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
		b.add_theme_color_override("font_hover_color", UiTheme.C_TEXT)
		b.add_theme_color_override("font_pressed_color", UiTheme.C_GOLD_HI)
		b.add_theme_color_override("font_hover_pressed_color", UiTheme.C_GOLD_HI)
		b.pressed.connect(_render.bind(defs[i][0]))
		tab_hb.add_child(b)
		tab_buttons[defs[i][0]] = b
		if i == 0:
			b.button_pressed = true

	# 搜索框和页签同一行，右端对齐 —— 单独占一行会白掉一整条的高度，
	# 而这一屏最缺的就是纵向空间（网格要放 6 列 × 3 行）。
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(fill)

	sort_btn = Button.new()
	sort_btn.custom_minimum_size = Vector2(96, 38)
	sort_btn.add_theme_font_override("font", UiTheme.make_font())
	sort_btn.add_theme_font_size_override("font_size", 14)
	sort_btn.text = "稀有度"
	sort_btn.tooltip_text = "点一下换成按卡名排"
	sort_btn.pressed.connect(_toggle_sort)
	tabs.add_child(sort_btn)

	search_edit = LineEdit.new()
	search_edit.placeholder_text = "搜卡名、标签、描述里的字"
	search_edit.custom_minimum_size = Vector2(240, 38)
	search_edit.clear_button_enabled = true
	search_edit.add_theme_font_override("font", UiTheme.make_font())
	search_edit.add_theme_font_size_override("font_size", 15)
	search_edit.add_theme_color_override("font_color", UiTheme.C_TEXT)
	search_edit.add_theme_color_override("font_placeholder_color", UiTheme.C_TEXT_DIM)
	search_edit.add_theme_color_override("caret_color", UiTheme.C_GOLD)
	for st in ["normal", "focus"]:
		var edge: Color = UiTheme.C_GOLD if st == "focus" else Color("#22352C")
		var sb := UiTheme.make_box(Color("#0D1512"), edge, 10, 1)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		search_edit.add_theme_stylebox_override(st, sb)
	search_edit.text_changed.connect(_on_search_changed)
	tabs.add_child(search_edit)

	count_label = Label.new()
	count_label.custom_minimum_size = Vector2(72, 0)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_label.add_theme_font_override("font", UiTheme.make_font())
	count_label.add_theme_font_size_override("font_size", 14)
	count_label.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	tabs.add_child(count_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	# 用 CenterContainer 包一层，卡牌网格才会居中（GridContainer 没有 alignment）
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	grid = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	# 卡面边框往外扩 2px，滚动区会把它裁掉（和卡组页同款问题）。
	# 外面包 6px 余量，标题行下面的第一排卡才不会被削平。
	var grid_wrap := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		grid_wrap.add_theme_constant_override("margin_" + side, 6)
	center.add_child(grid_wrap)
	grid_wrap.add_child(grid)

	_build_overlay()

	_render("cards")

	var args := OS.get_cmdline_user_args()
	# 截图用：-- search=赌 直接把搜索词打进去
	for a in args:
		if a.begins_with("search="):
			search_edit.text = a.substr(7)
			search_text = a.substr(7).strip_edges()
			_render(cur_kind, false)
	var shot_tab := ""
	if "shotglossary" in args:
		shot_tab = "glossary"
	elif "shotaugments" in args:
		shot_tab = "augments"
	elif "shotenemies" in args:
		shot_tab = "enemies"
	elif "shotaffixes" in args:
		shot_tab = "affixes"
	if shot_tab != "":
		_render(shot_tab)
		if tab_buttons.has(shot_tab):
			tab_buttons[shot_tab].button_pressed = true


# ------------------------------------------------------------
#  卡牌详情：放大卡面 + 右上角切等级 + 高亮描述
# ------------------------------------------------------------
func _build_overlay() -> void:
	overlay = PanelContainer.new()
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var st := StyleBoxFlat.new()
	var pd: Color = UiTheme.c("panel_deep", Color(0.02, 0.05, 0.04))
	st.bg_color = Color(pd.r, pd.g, pd.b, 0.975)
	overlay.add_theme_stylebox_override("panel", st)
	overlay.visible = false

	var center := CenterContainer.new()
	overlay.add_child(center)

	detail_box = VBoxContainer.new()
	detail_box.add_theme_constant_override("separation", 14)
	detail_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(detail_box)


func _close_card() -> void:
	overlay.visible = false


func _set_card_level(lv: int) -> void:
	_detail_lv = lv
	_fill_detail()


func _open_card(id: String, lv: int = 1) -> void:
	_detail_id = id
	_detail_lv = lv
	_detail_kind = "card"
	_fill_detail()
	overlay.visible = true
	# 弹出动画：背幕淡入 + 内容从 0.94 弹回原大
	overlay.modulate = Color(1, 1, 1, 0)
	detail_box.pivot_offset = detail_box.size * 0.5
	detail_box.scale = Vector2(0.94, 0.94)
	var tw := overlay.create_tween()
	tw.set_parallel(true)
	tw.tween_property(overlay, "modulate:a", 1.0, 0.16)
	tw.tween_property(detail_box, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _fill_detail() -> void:
	for child in detail_box.get_children():
		detail_box.remove_child(child)
		child.queue_free()
	if _detail_id == "":
		return
	if _detail_kind == "aug":
		_fill_aug_detail()
		return

	var card: Dictionary = GameData.make_card(_detail_id, _detail_lv, "")
	var tags: Array = GameData.card_tags(card)
	var tint := UiTheme.archetype_color(tags)
	var tier := GameData.card_tier(card)

	# ---- 顶栏：左边标题，右边 I / II / III ----
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	detail_box.add_child(top)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	var lv_group := ButtonGroup.new()
	for lv in [1, 2, 3]:
		var b := Button.new()
		b.text = GameData.roman_level(lv)
		b.toggle_mode = true
		b.button_group = lv_group
		b.custom_minimum_size = Vector2(58, 42)
		b.add_theme_font_size_override("font_size", 19)
		if lv == _detail_lv:
			b.button_pressed = true
			b.add_theme_color_override("font_color", GameData.lv_color(lv))
		b.pressed.connect(_set_card_level.bind(lv))
		top.add_child(b)

	var close := Button.new()
	close.text = "关闭"
	close.custom_minimum_size = Vector2(90, 42)
	close.pressed.connect(_close_card)
	top.add_child(close)

	# ---- 主体：左大卡，右文字 ----
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 26)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	detail_box.add_child(body)

	# 大卡用 2D 卡面（放大到 BIG_SC）。镭射已经是 CardView 里的一层，
	# 所以图鉴大卡会自动带上和手牌一致的镭射，不需要单独的 3D 版本。
	body.add_child(cards.make_card(card, func() -> void: pass, Callable(), BIG_SC))

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.custom_minimum_size = Vector2(440, 0)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(right)

	var name_label := Label.new()
	name_label.text = GameData.card_name(card)
	name_label.add_theme_font_size_override("font_size", 32)
	name_label.add_theme_color_override("font_color", UiTheme.c("text", UiTheme.C_TEXT))
	right.add_child(name_label)

	var sub := Label.new()
	sub.text = "%s　·　%s　·　%s" % [
		GameData.roman_level(_detail_lv),
		GameData.TIER_NAMES[tier],
		" · ".join(PackedStringArray(tags)),
	]
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", GameData.lv_color(_detail_lv))
	right.add_child(sub)

	# 当前等级的描述：数值和术语按等级上色
	right.add_child(_rich(
		GameData.highlighted_desc(_detail_id, _detail_lv), 20, UiTheme.C_TEXT, 440))

	# 另外两级：小字灰显，保留「升上去值不值」的对比
	for lv in [1, 2, 3]:
		if lv == _detail_lv:
			continue
		var line := _rich(
			"[i]%s 级[/i]　%s" % [GameData.roman_level(lv), GameData.highlighted_desc(_detail_id, lv)],
			14, Color(0.52, 0.55, 0.50), 440)
		line.modulate = Color(1, 1, 1, 0.75)
		right.add_child(line)

	var strat := Label.new()
	strat.text = GameData.card_strategy(_detail_id)
	strat.add_theme_font_size_override("font_size", 16)
	strat.add_theme_color_override("font_color", Color(0.62, 0.66, 0.60))
	strat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	strat.custom_minimum_size = Vector2(440, 0)
	right.add_child(strat)

	var price := Label.new()
	price.text = "原价 %d 金币" % GameData.card_price(card)
	price.add_theme_font_size_override("font_size", 14)
	price.add_theme_color_override("font_color", tint.darkened(0.1))
	right.add_child(price)


func _rich(text: String, size: int, color: Color, min_w: float) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.custom_minimum_size = Vector2(min_w, 0)
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_color_override("default_color", color)
	r.text = text
	return r


# ------------------------------------------------------------
#  列表
# ------------------------------------------------------------
func _toggle_sort() -> void:
	sort_by_name = not sort_by_name
	sort_btn.text = "卡名" if sort_by_name else "稀有度"
	_render(cur_kind, false)


func _on_search_changed(t: String) -> void:
	var v := t.strip_edges()
	if v == search_text:
		return
	search_text = v
	# 搜索时不要淡入 —— 每敲一个字整页闪一下很难受
	_render(cur_kind, false)


func _match(hay: String) -> bool:
	if search_text == "":
		return true
	return hay.to_lower().contains(search_text.to_lower())


# 卡牌的可搜文本：id（英文）、卡名、标签、三级描述全文。
# 三级都收进来，是因为玩家常常记得「某张卡在某个等级会写「本金」」。
func _card_hay(id: String) -> String:
	var d: Dictionary = GameData.CARDS.get(id, {})
	var out := "%s %s %s" % [id, str(d.get("name", "")),
		" ".join(PackedStringArray(d.get("tags", [])))]
	for lv_text in GameData.CARD_DESC.get(id, []):
		out += " " + str(lv_text)
	return out


func _render(kind: String, animate := true) -> void:
	cur_kind = kind
	search_edit.placeholder_text = "搜" + str(SEARCH_HINTS.get(kind, ""))
	sort_btn.visible = kind == "cards"
	_refresh_filters(kind)
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()

	var total := 0
	match kind:
		"cards":
			# 每张卡只出现一次，显示最低等级的卡面；点开才看三级详情
			grid.columns = 5
			var ordered: Array = []
			for t in 3:
				for id in GameData.CARDS:
					if int(GameData.CARDS[id].get("tier", 0)) == t:
						ordered.append(id)
			if sort_by_name:
				ordered.sort_custom(func(a, b) -> bool:
					return str(GameData.CARDS[a].get("name", str(a))) < str(GameData.CARDS[b].get("name", str(b))))
			total = ordered.size()
			for id in ordered:
				if card_filter != "" and not GameData.card_tags(id).has(card_filter):
					continue
				if not _match(_card_hay(str(id))):
					continue
				var card: Dictionary = GameData.make_card(str(id), 1, "")
				# 流派色描边：2px 外圈，不碰卡面内部的镭射层
				grid.add_child(_tint_wrap(
					cards.make_card(card, _open_card.bind(str(id), 1), Callable(), GRID_SC),
					UiTheme.archetype_color(GameData.card_tags(id))))
		"augments":
			# 天赋也做成卡面：4 列中卡，按 kind 分组（规则→牌组→数值→收益），
			# 组顺序固定，找「改规则」的天赋时不用翻完整页。
			grid.columns = 4
			var aug_ids: Array = GameData.AUGMENTS.keys()
			aug_ids.sort_custom(func(a, b) -> bool:
				return _kind_order(str(GameData.AUGMENTS[a].get("kind", ""))) \
					< _kind_order(str(GameData.AUGMENTS[b].get("kind", ""))))
			total = aug_ids.size()
			for aid in aug_ids:
				var aug: Dictionary = GameData.AUGMENTS[aid]
				if aug_filter != "" and str(aug["kind"]) != aug_filter:
					continue
				if not _match("%s %s %s %s" % [aid, GameData.augment_name(str(aid)),
						UiTheme.KIND_NAMES.get(aug["kind"], ""), GameData.augment_desc(str(aid))]):
					continue
				grid.add_child(cards.make_augment(
					str(aid), _open_augment.bind(str(aid)), AUG_SC))
		"affixes":
			grid.columns = 3
			total = GameData.AFFIXES.size()
			for id in GameData.AFFIXES:
				var affix: Dictionary = GameData.AFFIXES[id]
				var want: Array = GameData.AFFIX_TAGS.get(id, [])
				var kind_name := str(GameData.AFFIX_KIND.get(id, ""))
				var sub := kind_name
				var tint := UiTheme.C_GOLD
				if want.is_empty():
					sub += "　·　通用"
				else:
					sub += "　·　偏向 " + "·".join(PackedStringArray(want))
					tint = UiTheme.archetype_color(want)
				if not _match("%s %s %s %s %s" % [id, affix["name"], kind_name,
						" ".join(PackedStringArray(want)), affix["desc"]]):
					continue
				grid.add_child(_make_entry(
					str(affix["name"]),
					sub,
					str(affix["desc"]),
					tint,
				))
		"enemies":
			grid.columns = 3
			total = GameData.OPPONENTS.size()
			for opp in GameData.OPPONENTS:
				if not _match("%s %s %s" % [GameData.opponent_name(opp), opp.get("rule", ""), opp["desc"]]):
					continue
				grid.add_child(_make_enemy_entry(opp))
		"glossary":
			# 注意：每个分支都必须自己设 columns —— 它会被上一个页签的值带走，
			# 之前 enemies / glossary 没设，从「卡牌」（6 列）切过来就会撑出屏幕右边。
			grid.columns = 3
			total = GameData.GLOSSARY.size()
			for entry in GameData.GLOSSARY:
				if not _match("%s %s" % [entry["term"], entry["desc"]]):
					continue
				grid.add_child(_make_entry(
					str(entry["term"]),
					"",
					str(entry["desc"]),
					UiTheme.C_GOLD,
				))

	var shown := grid.get_child_count()
	if count_label != null:
		count_label.text = "%d / %d" % [shown, total]
		count_label.add_theme_color_override("font_color",
			UiTheme.C_TEXT_DIM if shown == total else UiTheme.C_GOLD)

	if shown == 0:
		grid.columns = 1
		var hint := Label.new()
		hint.text = "没有匹配的条目　·　换个字试试，或者清空搜索框"
		hint.add_theme_font_override("font", UiTheme.make_font())
		hint.add_theme_font_size_override("font_size", 16)
		hint.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
		hint.custom_minimum_size = Vector2(520, 120)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		grid.add_child(hint)

	if not animate:
		return

	# 切页签时整页错峰淡入。tween 绑在子项自己身上：
	# 立刻再切页签时旧子项被 queue_free，动画跟着一起消失，不会打到已释放的节点。
	var kids := grid.get_children()
	for i in kids.size():
		var kid: Control = kids[i]
		kid.modulate = Color(1, 1, 1, 0)
		var tw := kid.create_tween()
		tw.tween_interval(i * 0.02)
		tw.tween_property(kid, "modulate:a", 1.0, 0.18)


func _make_entry(title: String, sub: String, desc: String, tint: Color) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(380, 150)

	var style := StyleBoxFlat.new()
	style.bg_color = UiTheme.c("panel_card", Color("#131C18"))
	style.border_color = tint.darkened(0.25)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(14)
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 2)
	panel.add_theme_stylebox_override("panel", style)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var name_label := Label.new()
	name_label.text = title
	name_label.add_theme_font_size_override("font_size", 20)
	name_label.add_theme_color_override("font_color", UiTheme.c("text", UiTheme.C_TEXT))
	vb.add_child(name_label)

	var sub_label := Label.new()
	sub_label.text = sub
	sub_label.add_theme_font_size_override("font_size", 14)
	sub_label.add_theme_color_override("font_color", tint)
	sub_label.visible = sub != ""
	vb.add_child(sub_label)

	var desc_label := Label.new()
	desc_label.text = desc
	desc_label.add_theme_font_size_override("font_size", 14)
	desc_label.add_theme_color_override("font_color", UiTheme.c("text_dim", UiTheme.C_TEXT_DIM))
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.custom_minimum_size = Vector2(348, 0)
	vb.add_child(desc_label)

	return panel


# 敌人条目：左立绘（占位 PNG，缺失时回退色框首字）+ 右文字。
func _make_enemy_entry(opp: Dictionary) -> Control:
	var tier := clampi(int(opp.get("tier", 1)), 1, 3)
	var tint: Color = GameData.TIER_COLORS[tier - 1]

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = UiTheme.c("panel_card", Color("#131C18"))
	style.border_color = tint.darkened(0.25)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(14)
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 2)
	panel.add_theme_stylebox_override("panel", style)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)

	# 立绘统一走 make_portrait：有图带圆角蒙版，没图回退到色框占位。
	# （关键1/2 两条坑现在藏在 EnemyPortrait 里：SHRINK_CENTER 防 HBox 撑满整列、
	#  EXPAND_IGNORE_SIZE 防 300×400 原图尺寸顶掉 custom_minimum_size）
	var portrait: Control = EnemyPortrait.make_portrait(opp, 120.0, 160.0, 14.0)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	portrait.custom_minimum_size = Vector2(120, 160)
	row.add_child(portrait)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	row.add_child(vb)

	var name_label := Label.new()
	name_label.text = GameData.opponent_name(opp)
	name_label.add_theme_font_size_override("font_size", 20)
	name_label.add_theme_color_override("font_color", UiTheme.c("text", UiTheme.C_TEXT))
	vb.add_child(name_label)

	var sub := "本金 %d　每张押 %d" % [opp["bankroll"], opp["bet"]]
	if opp["can_bust"]:
		sub += "　会爆"
	var sub_label := Label.new()
	sub_label.text = sub
	sub_label.add_theme_font_size_override("font_size", 14)
	sub_label.add_theme_color_override("font_color", tint)
	vb.add_child(sub_label)

	var desc_label := Label.new()
	desc_label.text = str(opp["desc"])
	desc_label.add_theme_font_size_override("font_size", 14)
	desc_label.add_theme_color_override("font_color", UiTheme.c("text_dim", UiTheme.C_TEXT_DIM))
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.custom_minimum_size = Vector2(216, 0)
	desc_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vb.add_child(desc_label)

	return panel


func _back() -> void:
	# 返回主页：先黑幕淡出再切场景（见 menu.gd 的 _go）
	var fade := ColorRect.new()
	fade.color = UiTheme.c("clear_color", Color(0.015, 0.04, 0.03))
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fade)
	fade.modulate = Color(1, 1, 1, 0)
	var tw := fade.create_tween()
	tw.tween_property(fade, "modulate:a", 1.0, 0.22)
	tw.tween_callback(func(): get_tree().change_scene_to_file("res://menu.tscn"))


func _fade_in() -> void:
	var fade := ColorRect.new()
	fade.color = UiTheme.c("clear_color", Color(0.015, 0.04, 0.03))
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	var tw := fade.create_tween()
	tw.tween_property(fade, "modulate:a", 0.0, 0.25)
	tw.tween_callback(fade.queue_free)


# Esc：先把卡片详情收起来，没有详情就返回主页
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if overlay != null and overlay.visible:
		_close_card()
	else:
		_back()


# ------------------------------------------------------------
#  图鉴筛选与天赋卡面详情
# ------------------------------------------------------------
func _kind_order(kind: String) -> int:
	match kind:
		"rule":
			return 0
		"deck":
			return 1
		"num":
			return 2
		"meta":
			return 3
	return 9


func _pick_card_filter(key: String) -> void:
	card_filter = key
	_render("cards", false)


func _pick_aug_filter(key: String) -> void:
	aug_filter = key
	_render("augments", false)


func _refresh_filters(kind: String) -> void:
	if filter_row == null:
		return
	for c in filter_row.get_children():
		filter_row.remove_child(c)
		c.queue_free()
	var show := kind == "cards" or kind == "augments"
	filter_row.visible = show
	if not show:
		return
	if kind == "cards":
		_add_filter_chip("全部", card_filter == "", UiTheme.C_GOLD,
			_pick_card_filter.bind(""))
		for tag in ["压", "守", "穷", "快"]:
			var t := str(tag)
			_add_filter_chip(t, card_filter == t, UiTheme.archetype_color([t]),
				_pick_card_filter.bind(t))
	else:
		_add_filter_chip("全部", aug_filter == "", UiTheme.C_GOLD,
			_pick_aug_filter.bind(""))
		for k in ["rule", "deck", "num", "meta"]:
			var kk := str(k)
			_add_filter_chip(str(UiTheme.KIND_NAMES[kk]), aug_filter == kk,
				UiTheme.kind_color(kk), _pick_aug_filter.bind(kk))


func _add_filter_chip(text: String, active: bool, tint: Color, on_pick: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_pressed = active
	b.custom_minimum_size = Vector2(76, 32)
	b.add_theme_font_override("font", UiTheme.make_font())
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", UiTheme.C_TEXT if active else UiTheme.C_TEXT_DIM)
	b.add_theme_color_override("font_hover_color", UiTheme.C_TEXT)
	b.add_theme_stylebox_override("normal",
		UiTheme.make_box(Color("#0D1512"), tint if active else Color("#22352C"), 8, 1))
	b.add_theme_stylebox_override("hover",
		UiTheme.make_box(Color("#13201A"), tint, 8, 1))
	b.add_theme_stylebox_override("pressed",
		UiTheme.make_box(Color("#1A2A22"), tint, 8, 2))
	b.add_theme_stylebox_override("focus",
		UiTheme.make_box(Color("#13201A"), tint, 8, 1))
	b.pressed.connect(on_pick)
	filter_row.add_child(b)


func _tint_wrap(inner: Control, tint: Color) -> Control:
	var wrap := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0, 0, 0, 0)
	st.border_color = tint
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	st.set_content_margin_all(2)
	st.shadow_color = Color(tint.r, tint.g, tint.b, 0.28)
	st.shadow_size = 7
	wrap.add_theme_stylebox_override("panel", st)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(inner)
	return wrap


func _open_augment(id: String) -> void:
	_detail_id = id
	_detail_lv = 1
	_detail_kind = "aug"
	_fill_detail()
	overlay.visible = true
	overlay.modulate = Color(1, 1, 1, 0)
	detail_box.pivot_offset = detail_box.size * 0.5
	detail_box.scale = Vector2(0.94, 0.94)
	var tw := overlay.create_tween()
	tw.set_parallel(true)
	tw.tween_property(overlay, "modulate:a", 1.0, 0.16)
	tw.tween_property(detail_box, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _fill_aug_detail() -> void:
	var aug: Dictionary = GameData.AUGMENTS[_detail_id]
	var tint: Color = UiTheme.kind_color(str(aug["kind"]))

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	detail_box.add_child(top)
	var title := Label.new()
	title.text = "天赋详情"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", UiTheme.C_GOLD)
	top.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var close := Button.new()
	close.text = "关闭"
	close.custom_minimum_size = Vector2(90, 42)
	close.pressed.connect(_close_card)
	top.add_child(close)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 26)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	detail_box.add_child(body)

	body.add_child(cards.make_augment(_detail_id, Callable(), 1.15))

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.custom_minimum_size = Vector2(440, 0)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(right)

	var name_label := Label.new()
	name_label.text = str(aug["name"])
	name_label.add_theme_font_size_override("font_size", 32)
	name_label.add_theme_color_override("font_color", UiTheme.c("text", UiTheme.C_TEXT))
	right.add_child(name_label)

	var kind_label := Label.new()
	kind_label.text = "%s　·　%s" % [str(UiTheme.KIND_NAMES.get(aug["kind"], "")),
		GameData.augment_mark(_detail_id)]
	kind_label.add_theme_font_size_override("font_size", 16)
	kind_label.add_theme_color_override("font_color", tint)
	right.add_child(kind_label)

	var desc := Label.new()
	desc.text = str(aug["desc"])
	desc.add_theme_font_size_override("font_size", 20)
	desc.add_theme_color_override("font_color", UiTheme.C_TEXT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(440, 0)
	right.add_child(desc)

	var grants: Array = GameData.augment_grants(_detail_id)
	if grants.size() > 0:
		var grants_title := Label.new()
		grants_title.text = "会给这些牌："
		grants_title.add_theme_font_size_override("font_size", 16)
		grants_title.add_theme_color_override("font_color", UiTheme.C_GOLD)
		right.add_child(grants_title)
		for g in grants:
			var cid := str(g[0])
			var cnt := int(g[1])
			var line := "「%s」×%d" % [GameData.card_name_by_id(cid), cnt] if cnt > 0 \
				else "「%s」" % GameData.card_name_by_id(cid)
			var gl := Label.new()
			gl.text = line
			gl.add_theme_font_size_override("font_size", 15)
			gl.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
			right.add_child(gl)
			var gd := Label.new()
			gd.text = GameData.card_desc_by_id(cid, 1)
			gd.add_theme_font_size_override("font_size", 14)
			gd.add_theme_color_override("font_color", Color(0.66, 0.64, 0.56))
			gd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			gd.custom_minimum_size = Vector2(440, 0)
			right.add_child(gd)
