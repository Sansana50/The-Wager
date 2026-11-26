extends Control

const UiTheme = preload("res://scripts/ui_theme.gd")
const GameData = preload("res://scripts/game_data.gd")
const CardView = preload("res://scripts/card_view.gd")
const EnemyPortrait = preload("res://scripts/enemy_portrait.gd")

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
	elif OS.get_cmdline_user_args().is_empty():
		_fade_in()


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
	back.add_theme_stylebox_override("normal", UiTheme.make_box(Color("#131C18"), Color("#2C4438"), 10, 1))
	back.add_theme_stylebox_override("hover", UiTheme.make_box(Color("#1A2A22"), UiTheme.C_GOLD_DIM, 10, 1))
	back.add_theme_stylebox_override("pressed", UiTheme.make_box(Color("#1E332A"), UiTheme.C_GOLD, 10, 1))
	back.pressed.connect(_back)
	top.add_child(back)

	var title := Label.new()
	title.text = "图 鉴"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", UiTheme.C_GOLD)
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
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
		b.add_theme_stylebox_override("normal", UiTheme.make_box(Color("#101A16"), Color("#22352C"), 10, 1))
		b.add_theme_stylebox_override("hover", UiTheme.make_box(Color("#16241E"), UiTheme.C_GOLD_DIM, 10, 1))
		b.add_theme_stylebox_override("pressed", UiTheme.make_box(Color("#1E2E26"), UiTheme.C_GOLD, 10, 1))
		b.add_theme_stylebox_override("hover_pressed", UiTheme.make_box(Color("#1E2E26"), UiTheme.C_GOLD, 10, 1))
		b.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
		b.add_theme_color_override("font_hover_color", UiTheme.C_TEXT)
		b.add_theme_color_override("font_pressed_color", UiTheme.C_GOLD)
		b.add_theme_color_override("font_hover_pressed_color", UiTheme.C_GOLD)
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
				grid.add_child(_make_enemy_entry(opp))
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
	style.bg_color = Color("#131C18")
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


# 敌人条目：左立绘（占位 PNG，缺失时回退色框首字）+ 右文字。
func _make_enemy_entry(opp: Dictionary) -> Control:
	var tier := clampi(int(opp.get("tier", 1)), 1, 3)
	var tint: Color = GameData.TIER_COLORS[tier - 1]

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#131C18")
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

	var tex: Texture2D = EnemyPortrait.load_texture(GameData.opponent_id(opp))
	if tex != null:
		var portrait := TextureRect.new()
		portrait.texture = tex
		portrait.custom_minimum_size = Vector2(120, 160)
		# 关键：默认 SIZE_FILL 会吃掉 HBox 的全部剩余宽度，把立绘撑到整列宽
		# （300px 原图尺寸），3 列直接溢出屏幕。必须收住。
		portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		# 关键2：TextureRect 的 expand_mode 默认 KEEP_SIZE，纹理尺寸会参与最小
		# 尺寸计算 → custom_minimum_size(120,160) 被 300×400 顶掉。必须
		# EXPAND_IGNORE_SIZE 让纹理不影响布局，再由 stretch_mode 负责缩放。
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(portrait)
	else:
		var fb: Control = EnemyPortrait.make_fallback(opp, 120.0, 160.0)
		fb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		row.add_child(fb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	row.add_child(vb)

	var name_label := Label.new()
	name_label.text = str(opp["name"])
	name_label.add_theme_font_size_override("font_size", 20)
	name_label.add_theme_color_override("font_color", UiTheme.C_TEXT)
	vb.add_child(name_label)

	var sub := "本金 %d　每张押 %d" % [opp["bankroll"], opp["bet"]]
	if opp["can_bust"]:
		sub += "　会爆"
	var sub_label := Label.new()
	sub_label.text = sub
	sub_label.add_theme_font_size_override("font_size", 13)
	sub_label.add_theme_color_override("font_color", tint)
	vb.add_child(sub_label)

	var desc_label := Label.new()
	desc_label.text = str(opp["desc"])
	desc_label.add_theme_font_size_override("font_size", 14)
	desc_label.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.custom_minimum_size = Vector2(216, 0)
	desc_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vb.add_child(desc_label)

	return panel


func _back() -> void:
	# 返回主页：先黑幕淡出再切场景（见 menu.gd 的 _go）
	var fade := ColorRect.new()
	fade.color = Color(0.015, 0.04, 0.03)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fade)
	fade.modulate = Color(1, 1, 1, 0)
	var tw := fade.create_tween()
	tw.tween_property(fade, "modulate:a", 1.0, 0.22)
	tw.tween_callback(func(): get_tree().change_scene_to_file("res://menu.tscn"))


func _fade_in() -> void:
	var fade := ColorRect.new()
	fade.color = Color(0.015, 0.04, 0.03)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	var tw := fade.create_tween()
	tw.tween_property(fade, "modulate:a", 0.0, 0.25)
	tw.tween_callback(fade.queue_free)
