extends Control

# 全息镭射效果制作工具（独立场景，不进游戏流程）
#
# 左边是三种真实尺寸的卡（手牌 1.0 / 卡店 0.65 / 图鉴 1.15），右边选样式、调参数。
# 改动会即时写进 user://foil_styles.cfg，游戏里下一次建卡就生效
# （手牌每回合重建，所以下一局/下一次刷新就能看到）。
#
# 用法：godot --path godot-m0 foil_studio.tscn
# 截图：-- shotstudio [style=N] [card=press]

const UiTheme = preload("res://scripts/ui_theme.gd")
const GameData = preload("res://scripts/game_data.gd")
const CardView = preload("res://scripts/card_view.gd")
const FoilStyles = preload("res://scripts/foil_styles.gd")

const PREVIEW_SCALES := [
	{"label": "手牌 1.0", "sc": 1.0},
	{"label": "卡店 0.65", "sc": 0.65},
	{"label": "图鉴 1.15", "sc": 1.15},
]

var _cards: Array = []
var _card_index := 0
var _style := 0
var _preview_root: VBoxContainer
var _title: Label
var _style_buttons: Array[Button] = []
var _slider_strength: HSlider
var _slider_freq: HSlider
var _slider_speed: HSlider
var _hint: Label


func _ready() -> void:
	_cards = GameData.CARDS.keys()
	# 截图用：-- shotstudio style=N card=id
	var forced := -1
	var shooting := "shotstudio" in OS.get_cmdline_user_args()
	if shooting:
		# 截图不能写用户配置
		FoilStyles.lock_disk()
	for a in OS.get_cmdline_user_args():
		var arg := str(a)
		if arg.begins_with("style="):
			forced = clampi(int(arg.substr(6)), 0, FoilStyles.STYLES.size() - 1)
			_style = forced
		elif arg.begins_with("card="):
			var id := arg.substr(5)
			var idx := _cards.find(id)
			if idx >= 0:
				_card_index = idx
	FoilStyles.ensure_loaded()
	if forced >= 0:
		# 命令行指定样式时直接套到当前这张卡上（只影响本次运行）
		FoilStyles.set_style(_current_id(), forced)
	elif _style == 0:
		_style = FoilStyles.style_for(_current_id())
	# 工坊预览必须按「每张卡自己指定的样式」显示，不能吃正式版的全局平滑箔面
	CardView.force_style = -1
	_build()
	_refresh()
	if "shotstudio" in OS.get_cmdline_user_args():
		_capture()


func _current_id() -> String:
	return str(_cards[_card_index])


func _current_card() -> Dictionary:
	return GameData.make_card(_current_id(), 2, "")


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiTheme.add_background(self)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	margin.add_child(row)

	# ---- 左：三种尺寸预览 ----
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 10)
	row.add_child(left)

	_title = Label.new()
	_title.add_theme_font_override("font", UiTheme.make_font())
	_title.add_theme_font_size_override("font_size", 20)
	_title.add_theme_color_override("font_color", UiTheme.C_GOLD)
	left.add_child(_title)

	_preview_root = VBoxContainer.new()
	_preview_root.add_theme_constant_override("separation", 12)
	_preview_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(_preview_root)

	# ---- 右：样式与参数 ----
	var right := PanelContainer.new()
	right.custom_minimum_size = Vector2(430, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.045)
	sb.border_color = UiTheme.C_PANEL_EDGE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(16)
	right.add_theme_stylebox_override("panel", sb)
	row.add_child(right)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	right.add_child(col)

	col.add_child(_label("样式（%d 种）" % FoilStyles.STYLES.size(), 16, true))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	col.add_child(grid)

	for i in FoilStyles.STYLES.size():
		var b := Button.new()
		b.text = "%d  %s" % [i, FoilStyles.STYLES[i]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(190, 34)
		b.pressed.connect(_on_style.bind(i))
		grid.add_child(b)
		_style_buttons.append(b)

	col.add_child(_label("参数", 16, true))

	_slider_strength = _slider(col, "强度", 0.0, 0.8, FoilStyles.param("strength", -1.0) if FoilStyles.param("strength", -1.0) >= 0.0 else 0.26,
		func(v: float) -> void: FoilStyles.set_param("strength", v))
	_slider_freq = _slider(col, "光带密度", 0.4, 6.0, FoilStyles.param("band_freq", 1.7),
		func(v: float) -> void: FoilStyles.set_param("band_freq", v))
	_slider_speed = _slider(col, "流动速度", 0.0, 0.6, FoilStyles.param("band_speed", 0.10),
		func(v: float) -> void: FoilStyles.set_param("band_speed", v))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)

	col.add_child(_label("套用范围", 16, true))
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	col.add_child(row2)
	row2.add_child(_button("只给这张卡", _apply_one))
	row2.add_child(_button("所有卡", _apply_all))
	row2.add_child(_button("清除这张", _clear_one))

	var row3 := HBoxContainer.new()
	row3.add_theme_constant_override("separation", 8)
	col.add_child(row3)
	row3.add_child(_button("上一张", func() -> void: _shift_card(-1)))
	row3.add_child(_button("下一张", func() -> void: _shift_card(1)))
	row3.add_child(_button("全部重置", _reset_all))

	_hint = _label("", 13)
	_hint.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	col.add_child(_hint)

	var back := _button("返回主页", func() -> void: get_tree().change_scene_to_file("res://menu.tscn"))
	col.add_child(back)


func _label(text: String, size: int, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiTheme.make_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", UiTheme.C_TEXT)
	return l


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 36)
	b.add_theme_font_override("font", UiTheme.make_font())
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(cb)
	return b


func _slider(parent: VBoxContainer, text: String, lo: float, hi: float, value: float, cb: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var l := _label(text, 14)
	l.custom_minimum_size = Vector2(96, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.01
	s.value = clampf(value, lo, hi)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(220, 22)
	s.value_changed.connect(func(v: float) -> void:
		cb.call(v)
		_refresh_previews())
	row.add_child(s)
	return s


func _on_style(i: int) -> void:
	_style = i
	FoilStyles.set_style(_current_id(), i)
	_hint.text = "「%s」→ %s" % [GameData.card_name(_current_card()), FoilStyles.STYLES[i]]
	_refresh()


func _apply_one() -> void:
	FoilStyles.set_style(_current_id(), _style)
	_hint.text = "%s 用「%s」" % [GameData.card_name(_current_card()), FoilStyles.STYLES[_style]]
	_refresh()


func _apply_all() -> void:
	for id in _cards:
		FoilStyles.set_style(str(id), _style)
	_hint.text = "全部 %d 张卡都用「%s」" % [_cards.size(), FoilStyles.STYLES[_style]]
	_refresh()


func _clear_one() -> void:
	FoilStyles.clear_style(_current_id())
	_hint.text = "%s 恢复默认" % GameData.card_name(_current_card())
	_refresh()


func _reset_all() -> void:
	FoilStyles.reset_all()
	_hint.text = "全部恢复默认"
	_refresh()


func _shift_card(delta: int) -> void:
	_card_index = wrapi(_card_index + delta, 0, _cards.size())
	_style = FoilStyles.style_for(_current_id())
	_refresh()


func _refresh() -> void:
	_title.text = "%s    [%d/%d]    样式：%s" % [
		GameData.card_name(_current_card()), _card_index + 1, _cards.size(),
		FoilStyles.STYLES[_style],
	]
	for i in _style_buttons.size():
		var b := _style_buttons[i]
		b.disabled = false
		b.text = ("▶ %d  %s" if i == _style else "%d  %s") % [i, FoilStyles.STYLES[i]]
	_refresh_previews()


func _refresh_previews() -> void:
	for child in _preview_root.get_children():
		child.queue_free()
	# 三种尺寸横排：竖排会超出 720 高（279+181+321 再加标签）
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	_preview_root.add_child(row)
	for entry in PREVIEW_SCALES:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		col.alignment = BoxContainer.ALIGNMENT_END
		row.add_child(col)
		var l := _label(str(entry["label"]), 13)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
		col.add_child(l)
		col.add_child(CardView.new(self).make_card(_current_card(), Callable(), Callable(), float(entry["sc"])))

	if _slider_strength != null:
		_hint.tooltip_text = "配置写在 %s" % FoilStyles.PATH


func _capture() -> void:
	for i in 4:
		await get_tree().process_frame
	await get_tree().create_timer(0.25).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://shot.png")
	print("SHOT_SAVED style=", _style, " card=", _current_id())
	get_tree().quit()


# Esc = 返回主页
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	get_tree().change_scene_to_file("res://menu.tscn")
