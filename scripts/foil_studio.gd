extends Control

## 全息镭射工坊（支持 黑金沙龙 / 哥特星盘 / 和风花札 三主题实时同步预览）
##
## 左侧：当前主题舞台展示台（卡店 0.65× / 手牌 1.00× / 图鉴 1.15× 三种真实尺寸对比）
## 右侧：12 款高定珍藏卡箔面工艺 + 质感预设 + 实时亮度/流速微调 + 同流派批量套用

const UiTheme = preload("res://scripts/ui_theme.gd")
const Settings = preload("res://scripts/settings.gd")
const GameData = preload("res://scripts/game_data.gd")
const CardView = preload("res://scripts/card_view.gd")
const FoilStyles = preload("res://scripts/foil_styles.gd")
const TableFelt = preload("res://scripts/table_felt.gd")

const PREVIEW_SCALES := [
	{"label": "卡店 · 0.65×", "sc": 0.65},
	{"label": "手牌 · 1.00×", "sc": 1.0},
	{"label": "图鉴 · 1.15×", "sc": 1.15},
]

const TONE_PRESETS := [
	{"label": "清透微光", "strength": 0.45, "speed": 0.22},
	{"label": "典藏标准", "strength": 0.72, "speed": 0.30},
	{"label": "华丽炫彩", "strength": 0.95, "speed": 0.40},
]

var _cards: Array = []
var _card_index := 0
var _preview_lv := 2
var _preview_affix := ""
var _style := 0
var _preview_root: Control
var _title: Label
var _sub_title: Label
var _style_buttons: Array[Button] = []
var _lv_buttons: Array[Button] = []
var _theme_buttons: Dictionary = {}
var _affix_btn: Button
var _slider_strength: HSlider
var _slider_speed: HSlider
var _hint: Label


func _ready() -> void:
	Settings.ensure_loaded()
	_cards = GameData.CARDS.keys()
	var forced := -1
	var shooting := "shotstudio" in OS.get_cmdline_user_args()
	if shooting:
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
		elif arg.begins_with("theme="):
			Settings.theme = arg.substr(6)
			Settings.apply_theme()
	FoilStyles.ensure_loaded()
	if forced >= 0:
		FoilStyles.set_style(_current_id(), forced)
	elif _style == 0:
		_style = FoilStyles.style_for(_current_id())
	CardView.force_style = -1
	_rebuild_all()
	if shooting:
		_capture()


func _rebuild_all() -> void:
	for ch in get_children():
		ch.queue_free()
	_style_buttons.clear()
	_lv_buttons.clear()
	_theme_buttons.clear()
	_build()
	_refresh()


func _current_id() -> String:
	return str(_cards[_card_index])


func _current_card() -> Dictionary:
	return GameData.make_card(_current_id(), _preview_lv, _preview_affix)


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.build_theme()
	UiTheme.add_background(self)

	var accent := UiTheme.c("accent", UiTheme.C_GOLD)
	var accent_hi := UiTheme.c("accent_hi", UiTheme.C_GOLD_HI)
	var accent_lo := UiTheme.c("accent_lo", UiTheme.C_GOLD_DIM)
	var text_dim := UiTheme.c("text_dim", UiTheme.C_TEXT_DIM)
	var p_card := UiTheme.c("panel_card", Color("#0D1C16"))
	var p_deep := UiTheme.c("panel_deep", Color("#081410"))
	var p_edge := UiTheme.c("panel_edge", Color("#1F3D30"))
	var p_r := int(UiTheme.v("panel_radius", 12))
	var btn_r := int(UiTheme.v("btn_radius", 10))

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	margin.add_child(row)

	# ---- 左侧：当前主题舞台展示台 ----
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel",
		UiTheme.make_panel(p_card, Color(accent_lo, 0.72), p_r, 1, Color(accent_hi, 0.22), 10))
	row.add_child(left_panel)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left_panel.add_child(left)

	# 顶部：卡名标题 + 主题预览切换 + 等级/词条切换
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 10)
	left.add_child(head_row)

	var head_vb := VBoxContainer.new()
	head_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_vb.add_theme_constant_override("separation", 2)
	head_row.add_child(head_vb)

	_title = Label.new()
	_title.add_theme_font_override("font", UiTheme.make_font(true))
	_title.add_theme_font_size_override("font_size", 22)
	_title.add_theme_color_override("font_color", accent_hi)
	head_vb.add_child(_title)

	_sub_title = Label.new()
	_sub_title.add_theme_font_size_override("font_size", 13)
	_sub_title.add_theme_color_override("font_color", text_dim)
	head_vb.add_child(_sub_title)

	# 一键切换主题预览
	var theme_row := HBoxContainer.new()
	theme_row.add_theme_constant_override("separation", 5)
	head_row.add_child(theme_row)
	for tid in Settings.THEME_MODES:
		var tname: String = str(Settings.THEME_NAMES.get(tid, tid))
		var tb := _button(tname, func() -> void:
			Settings.theme = tid
			Settings.apply_theme()
			_rebuild_all())
		tb.custom_minimum_size = Vector2(76, 32)
		tb.add_theme_font_size_override("font_size", 12)
		theme_row.add_child(tb)
		_theme_buttons[tid] = tb

	# 等级与词条预览
	var preview_ctrl := HBoxContainer.new()
	preview_ctrl.add_theme_constant_override("separation", 5)
	head_row.add_child(preview_ctrl)

	for lv in [1, 2, 3]:
		var lb := _button(GameData.roman_level(lv), func() -> void:
			_preview_lv = lv
			_refresh())
		lb.custom_minimum_size = Vector2(34, 32)
		preview_ctrl.add_child(lb)
		_lv_buttons.append(lb)

	_affix_btn = _button("加词条", func() -> void:
		_preview_affix = "" if _preview_affix != "" else "relay"
		_refresh())
	_affix_btn.custom_minimum_size = Vector2(68, 32)
	preview_ctrl.add_child(_affix_btn)

	# 主题舞台展台
	var stage := PanelContainer.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var stage_sb := StyleBoxFlat.new()
	stage_sb.bg_color = p_deep
	stage_sb.border_color = Color(accent_lo, 0.42)
	stage_sb.set_border_width_all(1)
	stage_sb.set_corner_radius_all(p_r)
	stage_sb.set_content_margin_all(12)
	stage.add_theme_stylebox_override("panel", stage_sb)
	left.add_child(stage)

	var stage_wrap := Control.new()
	stage_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(stage_wrap)

	var felt := TableFelt.new()
	felt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_wrap.add_child(felt)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_wrap.add_child(center)

	_preview_root = HBoxContainer.new()
	(_preview_root as HBoxContainer).add_theme_constant_override("separation", 22)
	center.add_child(_preview_root)

	# 底部切卡栏
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 10)
	left.add_child(nav)
	var prev_btn := _button("← 上一张", func() -> void: _shift_card(-1))
	prev_btn.custom_minimum_size = Vector2(114, 36)
	nav.add_child(prev_btn)
	var next_btn := _button("下一张 →", func() -> void: _shift_card(1))
	next_btn.custom_minimum_size = Vector2(114, 36)
	nav.add_child(next_btn)
	var rand_btn := _button("✦ 随机试一款", _random_style)
	rand_btn.custom_minimum_size = Vector2(132, 36)
	nav.add_child(rand_btn)
	var nav_sp := Control.new()
	nav_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav.add_child(nav_sp)
	var back := _button("返回主页", func() -> void:
		CardView.foil_amount = -1.0
		get_tree().change_scene_to_file("res://menu.tscn"))
	back.custom_minimum_size = Vector2(112, 36)
	nav.add_child(back)

	# ---- 右侧：高定箔面工作台 ----
	var right := PanelContainer.new()
	right.custom_minimum_size = Vector2(436, 0)
	right.add_theme_stylebox_override("panel",
		UiTheme.make_panel(p_card, Color(accent_lo, 0.78), p_r, 1, Color(accent_hi, 0.24), 10))
	row.add_child(right)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	right.add_child(col)

	var sec1 := _label("典藏箔面工艺（%d 款）" % FoilStyles.STYLES.size(), 16, true)
	sec1.add_theme_color_override("font_color", accent_hi)
	col.add_child(sec1)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 7)
	col.add_child(grid)

	for i in FoilStyles.STYLES.size():
		var b := Button.new()
		var tag: String = str(FoilStyles.STYLE_TAGS[i]) if i < FoilStyles.STYLE_TAGS.size() else ""
		b.text = "%02d  %s · %s" % [i, FoilStyles.STYLES[i], tag]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(194, 36)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(_on_style.bind(i))
		grid.add_child(b)
		_style_buttons.append(b)

	var div := ColorRect.new()
	div.color = Color(p_edge.r, p_edge.g, p_edge.b, 0.7)
	div.custom_minimum_size = Vector2(0, 1)
	col.add_child(div)

	var sec2 := _label("质感预设与光效微调", 16, true)
	sec2.add_theme_color_override("font_color", accent_hi)
	col.add_child(sec2)

	var tone_row := HBoxContainer.new()
	tone_row.add_theme_constant_override("separation", 8)
	col.add_child(tone_row)
	for preset in TONE_PRESETS:
		var pb := _button(str(preset["label"]), func() -> void:
			var st_v := float(preset["strength"])
			var sp_v := float(preset["speed"])
			FoilStyles.set_param("strength", st_v)
			FoilStyles.set_param("band_speed", sp_v)
			_slider_strength.value = st_v
			_slider_speed.value = sp_v
			_refresh_previews())
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.add_theme_stylebox_override("normal", UiTheme.make_box(p_deep, Color(accent.r, accent.g, accent.b, 0.38), btn_r, 1))
		tone_row.add_child(pb)

	_slider_strength = _slider(col, "箔面亮度", 0.20, 1.00, FoilStyles.param("strength", FoilStyles.MAX_STRENGTH),
		func(v: float) -> void: FoilStyles.set_param("strength", v))
	_slider_speed = _slider(col, "流动速度", 0.0, 0.60, FoilStyles.param("band_speed", FoilStyles.FIXED_SPEED),
		func(v: float) -> void: FoilStyles.set_param("band_speed", v))

	var sp_fill := Control.new()
	sp_fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sp_fill)

	var sec3 := _label("批量套用", 16, true)
	sec3.add_theme_color_override("font_color", accent_hi)
	col.add_child(sec3)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	col.add_child(row2)
	var b_one := _button("只给这张", _apply_one)
	b_one.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_arch := _button("同流派全部", _apply_archetype)
	b_arch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_all := _button("全部卡牌", _apply_all)
	b_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(b_one)
	row2.add_child(b_arch)
	row2.add_child(b_all)

	var row3 := HBoxContainer.new()
	row3.add_theme_constant_override("separation", 8)
	col.add_child(row3)
	var b_clr := _button("清除这张", _clear_one)
	b_clr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_rst := _button("全部重置", _reset_all)
	b_rst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row3.add_child(b_clr)
	row3.add_child(b_rst)

	_hint = _label("调整后自动保存，战斗中下一次刷新即生效。", 12)
	_hint.add_theme_color_override("font_color", text_dim)
	col.add_child(_hint)


func _label(text: String, size: int, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiTheme.make_font(bold))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", UiTheme.c("text", UiTheme.C_TEXT))
	return l


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 34)
	b.add_theme_font_override("font", UiTheme.make_font())
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(cb)
	return b


func _slider(parent: VBoxContainer, text: String, lo: float, hi: float, value: float, cb: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var l := _label(text, 13)
	l.custom_minimum_size = Vector2(72, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.01
	s.value = clampf(value, lo, hi)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(180, 22)
	row.add_child(s)
	var val_lbl := _label("%.2f" % s.value, 13)
	val_lbl.custom_minimum_size = Vector2(44, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_color_override("font_color", UiTheme.c("accent_hi", UiTheme.C_GOLD_HI))
	row.add_child(val_lbl)
	s.value_changed.connect(func(v: float) -> void:
		val_lbl.text = "%.2f" % v
		cb.call(v)
		_refresh_previews())
	return s


func _on_style(i: int) -> void:
	_style = i
	FoilStyles.set_style(_current_id(), i)
	_hint.text = "已应用：「%s」→ %s" % [GameData.card_name(_current_card()), FoilStyles.STYLES[i]]
	_refresh()


func _random_style() -> void:
	var next := randi_range(0, FoilStyles.STYLES.size() - 1)
	if FoilStyles.STYLES.size() > 1 and next == _style:
		next = (next + 1) % FoilStyles.STYLES.size()
	_on_style(next)


func _apply_one() -> void:
	FoilStyles.set_style(_current_id(), _style)
	_hint.text = "已套用：%s → 「%s」" % [GameData.card_name(_current_card()), FoilStyles.STYLES[_style]]
	_refresh()


func _apply_archetype() -> void:
	var tags: Array = GameData.card_tags(_current_card())
	var arch := str(tags[0]) if not tags.is_empty() else ""
	var count := 0
	for id in _cards:
		var cid := str(id)
		var c := GameData.make_card(cid, 1, "")
		if arch == "" or GameData.card_tags(c).has(arch):
			FoilStyles.set_style(cid, _style)
			count += 1
	_hint.text = "已给「%s」流派共 %d 张卡套用「%s」" % [arch, count, FoilStyles.STYLES[_style]]
	_refresh()


func _apply_all() -> void:
	for id in _cards:
		FoilStyles.set_style(str(id), _style)
	_hint.text = "已给全部 %d 张卡套用「%s」" % [_cards.size(), FoilStyles.STYLES[_style]]
	_refresh()


func _clear_one() -> void:
	FoilStyles.clear_style(_current_id())
	_style = FoilStyles.style_for(_current_id())
	_hint.text = "%s 已恢复默认" % GameData.card_name(_current_card())
	_refresh()


func _reset_all() -> void:
	FoilStyles.reset_all()
	_style = FoilStyles.style_for(_current_id())
	_slider_strength.value = FoilStyles.MAX_STRENGTH
	_slider_speed.value = FoilStyles.FIXED_SPEED
	_hint.text = "全部卡牌与参数已恢复默认"
	_refresh()


func _shift_card(delta: int) -> void:
	_card_index = wrapi(_card_index + delta, 0, _cards.size())
	_style = FoilStyles.style_for(_current_id())
	_refresh()


func _refresh() -> void:
	var c := _current_card()
	var tags: Array = GameData.card_tags(c)
	var accent := UiTheme.c("accent", UiTheme.C_GOLD)
	var accent_hi := UiTheme.c("accent_hi", UiTheme.C_GOLD_HI)
	var active_bg := UiTheme.c("panel_deep", Color("#254237")).lightened(0.14)
	var btn_r := int(UiTheme.v("btn_radius", 8))

	_title.text = "%s  ·  %s" % [GameData.card_name(c), FoilStyles.STYLES[_style]]
	_sub_title.text = "第 %d / %d 张   |   流派：%s   |   档位：%s" % [
		_card_index + 1, _cards.size(), " / ".join(tags), GameData.TIER_NAMES[GameData.card_tier(c)],
	]
	for tid in _theme_buttons.keys():
		var tb: Button = _theme_buttons[tid]
		if tid == UiTheme.active_theme_id:
			tb.add_theme_stylebox_override("normal", UiTheme.make_btn_box(active_bg, accent_hi, btn_r, 1, Color(accent, 0.35)))
			tb.add_theme_color_override("font_color", accent_hi)
		else:
			tb.remove_theme_stylebox_override("normal")
			tb.remove_theme_color_override("font_color")

	for i in _style_buttons.size():
		var b := _style_buttons[i]
		var active := i == _style
		var tag: String = str(FoilStyles.STYLE_TAGS[i]) if i < FoilStyles.STYLE_TAGS.size() else ""
		b.text = ("✦ %02d  %s · %s" if active else "%02d  %s · %s") % [i, FoilStyles.STYLES[i], tag]
		if active:
			b.add_theme_stylebox_override("normal",
				UiTheme.make_btn_box(active_bg, accent_hi, btn_r, 1, Color(accent, 0.35)))
			b.add_theme_color_override("font_color", accent_hi)
		else:
			b.remove_theme_stylebox_override("normal")
			b.remove_theme_color_override("font_color")
	for i in _lv_buttons.size():
		var lb := _lv_buttons[i]
		var on := (i + 1) == _preview_lv
		if on:
			lb.add_theme_stylebox_override("normal", UiTheme.make_btn_box(active_bg, accent, btn_r, 1))
		else:
			lb.remove_theme_stylebox_override("normal")
	if _affix_btn != null:
		_affix_btn.text = "✓ 词条" if _preview_affix != "" else "加词条"
	_refresh_previews()


func _refresh_previews() -> void:
	CardView.foil_amount = FoilStyles.param("strength", FoilStyles.MAX_STRENGTH)
	for child in _preview_root.get_children():
		child.queue_free()
	var accent := UiTheme.c("accent", UiTheme.C_GOLD)
	for entry in PREVIEW_SCALES:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 10)
		col.alignment = BoxContainer.ALIGNMENT_END
		_preview_root.add_child(col)
		var l := _label(str(entry["label"]), 13)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_color", accent)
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
	CardView.foil_amount = -1.0
	get_tree().change_scene_to_file("res://menu.tscn")
