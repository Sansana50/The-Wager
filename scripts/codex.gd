extends Control

const UiTheme = preload("res://scripts/ui_theme.gd")
const GameData = preload("res://scripts/game_data.gd")
const CardView = preload("res://scripts/card_view.gd")
# 图鉴的大卡详情用 3D 卡（同一时刻只显示一张，不存在多视口串纹理的问题）。
# 改 false 就退回 2D 烘贴图。
const CODEX_3D := true
const HOLO_CARD_SCENE = preload("res://holo_card.tscn")

# 网格里卡面的缩放：一屏 6 列 × 3 行，36 张卡两屏看完
const GRID_SC := 0.72
# 放大视图里卡面的缩放
const BIG_SC := 1.15

var grid: GridContainer
var cards = null
var tab_buttons := {}

var overlay: PanelContainer
var detail_box: VBoxContainer
var _detail_id := ""
var _detail_lv := 1


func _ready() -> void:
	theme = UiTheme.build_theme()
	UiTheme.add_background(self)
	cards = CardView.new(self)
	_build()
	if _wants_shot():
		_capture()


func _wants_shot() -> bool:
	var args := OS.get_cmdline_user_args()
	for flag in ["shot", "shotglossary", "shotaugments", "shotaffixes", "shotenemies", "shotcard", "shotcard3"]:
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
	back.pressed.connect(_back)
	top.add_child(back)

	var title := Label.new()
	title.text = "图 鉴"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", UiTheme.C_GOLD)
	top.add_child(title)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	root.add_child(tabs)

	var group := ButtonGroup.new()
	var defs := [["cards", "卡牌"], ["augments", "海克斯"], ["affixes", "词条"], ["enemies", "敌人"], ["glossary", "名词"]]
	for i in defs.size():
		var b := Button.new()
		b.text = defs[i][1]
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(110, 40)
		b.pressed.connect(_render.bind(defs[i][0]))
		tabs.add_child(b)
		tab_buttons[defs[i][0]] = b
		if i == 0:
			b.button_pressed = true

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
	center.add_child(grid)

	_build_overlay()

	_render("cards")

	var args := OS.get_cmdline_user_args()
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
	st.bg_color = Color(0.02, 0.05, 0.04, 0.975)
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
	_fill_detail()
	overlay.visible = true


func _fill_detail() -> void:
	for child in detail_box.get_children():
		detail_box.remove_child(child)
		child.queue_free()
	if _detail_id == "":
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

	# 大卡用 3D 版（图鉴里永远只有这一张，不存在"多张视口串纹理"的问题）。
	# 关掉的话就退回烘贴图的 2D 卡，一行开关。
	if CODEX_3D:
		var holo = HOLO_CARD_SCENE.instantiate()
		body.add_child(holo)
		holo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		holo.fit_width(CardView.CARD_W * BIG_SC)
		holo.set_card(card)
		holo.snap_tilt(Vector2(0.06, -0.04))
	else:
		body.add_child(cards.make_card(card, func() -> void: pass, Callable(), BIG_SC))

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.custom_minimum_size = Vector2(440, 0)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(right)

	var name_label := Label.new()
	name_label.text = GameData.card_name(card)
	name_label.add_theme_font_size_override("font_size", 32)
	name_label.add_theme_color_override("font_color", UiTheme.C_TEXT)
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
	strat.add_theme_font_size_override("font_size", 15)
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
func _render(kind: String) -> void:
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()

	match kind:
		"cards":
			# 每张卡只出现一次，显示最低等级的卡面；点开才看三级详情
			grid.columns = 6
			var ordered: Array = []
			for t in 3:
				for id in GameData.CARDS:
					if int(GameData.CARDS[id].get("tier", 0)) == t:
						ordered.append(id)
			for id in ordered:
				var card: Dictionary = GameData.make_card(str(id), 1, "")
				grid.add_child(cards.make_card(
					card, _open_card.bind(str(id), 1), Callable(), GRID_SC))
		"augments":
			grid.columns = 3
			for id in GameData.AUGMENTS:
				var aug: Dictionary = GameData.AUGMENTS[id]
				grid.add_child(_make_entry(
					str(aug["name"]),
					str(UiTheme.KIND_NAMES.get(aug["kind"], "")),
					str(aug["desc"]),
					UiTheme.kind_color(str(aug["kind"])),
				))
		"affixes":
			grid.columns = 3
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
				grid.add_child(_make_entry(
					str(affix["name"]),
					sub,
					str(affix["desc"]),
					tint,
				))
		"enemies":
			grid.columns = 3
			for opp in GameData.OPPONENTS:
				var sub := "本金 %d　每张押 %d" % [opp["bankroll"], opp["bet"]]
				if opp["can_bust"]:
					sub += "　会爆"
				grid.add_child(_make_entry(
					str(opp["name"]),
					sub,
					str(opp["desc"]),
					UiTheme.C_DEALER,
				))
		"glossary":
			# 注意：每个分支都必须自己设 columns —— 它会被上一个页签的值带走，
			# 之前 enemies / glossary 没设，从「卡牌」（6 列）切过来就会撑出屏幕右边。
			grid.columns = 3
			for entry in GameData.GLOSSARY:
				grid.add_child(_make_entry(
					str(entry["term"]),
					"",
					str(entry["desc"]),
					UiTheme.C_GOLD,
				))


func _make_entry(title: String, sub: String, desc: String, tint: Color) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(380, 150)

	var style := StyleBoxFlat.new()
	style.bg_color = Color("#131C18")
	style.border_color = tint.darkened(0.25)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", style)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var name_label := Label.new()
	name_label.text = title
	name_label.add_theme_font_size_override("font_size", 20)
	name_label.add_theme_color_override("font_color", UiTheme.C_TEXT)
	vb.add_child(name_label)

	var sub_label := Label.new()
	sub_label.text = sub
	sub_label.add_theme_font_size_override("font_size", 13)
	sub_label.add_theme_color_override("font_color", tint)
	sub_label.visible = sub != ""
	vb.add_child(sub_label)

	var desc_label := Label.new()
	desc_label.text = desc
	desc_label.add_theme_font_size_override("font_size", 14)
	desc_label.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.custom_minimum_size = Vector2(348, 0)
	vb.add_child(desc_label)

	return panel


func _back() -> void:
	get_tree().change_scene_to_file("res://menu.tscn")
