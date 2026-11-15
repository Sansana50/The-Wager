extends Control

const UiTheme = preload("res://scripts/ui_theme.gd")
const GameData = preload("res://scripts/game_data.gd")

var grid: GridContainer


func _ready() -> void:
	theme = UiTheme.build_theme()
	UiTheme.add_background(self)
	_build()
	if _wants_shot():
		_capture()


func _wants_shot() -> bool:
	var args := OS.get_cmdline_user_args()
	for flag in ["shot", "shotglossary", "shotaugments", "shotaffixes", "shotenemies"]:
		if flag in args:
			return true
	return false


func _capture() -> void:
	await get_tree().process_frame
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
	var tab_buttons := {}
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

	grid = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)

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


func _render(kind: String) -> void:
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()

	match kind:
		"cards":
			# 按分级排：小注 → 中注 → 重注
			var ordered: Array = []
			for t in 3:
				for id in GameData.CARDS:
					if int(GameData.CARDS[id].get("tier", 0)) == t:
						ordered.append(id)
			for id in ordered:
				var card: Dictionary = GameData.CARDS[id]
				var tags: Array = card["tags"]
				var tier := clampi(int(card.get("tier", 0)), 0, GameData.TIER_NAMES.size() - 1)
				# 图鉴是目录：一张卡只出现一次，所以直接把三级列出来。
				# 数值由 CARD_DESC 生成，玩法说明写在不含数字的 CARD_STRATEGY 里，
				# 同一个数不会同时存在三份。
				var body := GameData.codex_body(str(id))
				grid.add_child(_make_entry(
					str(card["name"]),
					"%s　·　%s" % [GameData.TIER_NAMES[tier], " · ".join(PackedStringArray(tags))],
					body,
					UiTheme.archetype_color(tags),
				))
		"augments":
			for id in GameData.AUGMENTS:
				var aug: Dictionary = GameData.AUGMENTS[id]
				grid.add_child(_make_entry(
					str(aug["name"]),
					str(UiTheme.KIND_NAMES.get(aug["kind"], "")),
					str(aug["desc"]),
					UiTheme.kind_color(str(aug["kind"])),
				))
		"affixes":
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
