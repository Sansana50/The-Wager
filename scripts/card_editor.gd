extends Control

# 卡牌编辑器（独立场景，不进游戏流程）
#
# 可以改：卡名、三级卡面描述（Lv1/Lv2/Lv3）。
# 改动存在 user://card_overrides.cfg，游戏里 card_name() / card_desc()
# 优先读它，所以卡面 / 图鉴 / 卡店 / 战斗日志 / 悬停提示全部自动生效。
# 只影响显示文本，不碰任何数值；删掉这个文件（或点「全部还原」）即恢复原版。
#
# 用法：godot --path godot-m0 card_editor.tscn
# 截图：-- shoteditor [card=press]

const UiTheme = preload("res://scripts/ui_theme.gd")
const GameData = preload("res://scripts/game_data.gd")
const CardView = preload("res://scripts/card_view.gd")

const EDIT_SC := 0.8

var _cards: Array = []
var _card_index := 0
var _preview_lv := 1
var _edit: Dictionary = {}
var _dirty := false
var _loading := false

var _list: ItemList
var _name_edit: LineEdit
var _desc_edits: Array = []
var _lv_buttons: Array[Button] = []
var _preview_host: VBoxContainer
var _orig_label: Label
var _status: Label


func _ready() -> void:
	_cards = GameData.CARDS.keys()
	for a in OS.get_cmdline_user_args():
		var arg := str(a)
		if arg.begins_with("card="):
			var idx := _cards.find(arg.substr(5))
			if idx >= 0:
				_card_index = idx
	GameData.load_overrides()
	_build()
	_load_current()
	_apply_preview()
	if "shoteditor" in OS.get_cmdline_user_args():
		_capture()


func _current_id() -> String:
	return str(_cards[_card_index])


func _orig_desc(id: String, level_idx: int) -> String:
	var arr: Array = GameData.CARD_DESC.get(id, [])
	if arr.size() > level_idx:
		return str(arr[level_idx])
	return str(GameData.CARDS.get(id, {}).get("desc", ""))


# ---------------- 界面 ----------------

func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiTheme.add_background(self)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	# ---- 标题 ----
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 14)
	col.add_child(title_row)
	var title := _label("卡牌编辑器", 22)
	title.add_theme_color_override("font_color", UiTheme.C_GOLD)
	title_row.add_child(title)
	var note := _label("改的是显示文本（卡名 + 三级卡面描述），不碰数值；存在 user://card_overrides.cfg，删掉即恢复原版", 13)
	note.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	title_row.add_child(note)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(row)

	# ---- 左：卡列表 ----
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(250, 0)
	left.add_theme_constant_override("separation", 8)
	row.add_child(left)
	left.add_child(_label("选卡（%d 张）" % _cards.size(), 15, true))
	_list = ItemList.new()
	_list.add_theme_font_override("font", UiTheme.make_font())
	_list.add_theme_font_size_override("font_size", 15)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(_on_select)
	left.add_child(_list)
	for id in _cards:
		var tier := GameData.card_tier(id)
		_list.add_item("%-4s %s" % [GameData.TIER_NAMES[tier], GameData.CARDS[id].get("name", id)])
		_list.set_item_tooltip(_card_index_of(str(id)), str(id))

	# ---- 中：编辑区 ----
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 8)
	row.add_child(mid)

	mid.add_child(_label("卡名", 14, true))
	_name_edit = LineEdit.new()
	_name_edit.add_theme_font_override("font", UiTheme.make_font())
	_name_edit.add_theme_font_size_override("font_size", 16)
	_name_edit.text_changed.connect(_on_name_changed)
	mid.add_child(_name_edit)

	for i in 3:
		mid.add_child(_label("描述 Lv%d（卡面效果栏）" % (i + 1), 14, true))
		var te := TextEdit.new()
		te.add_theme_font_override("font", UiTheme.make_font())
		te.add_theme_font_size_override("font_size", 14)
		te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		te.custom_minimum_size = Vector2(0, 74)
		te.text_changed.connect(_on_desc_changed.bind(i))
		mid.add_child(te)
		_desc_edits.append(te)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	mid.add_child(btn_row)
	btn_row.add_child(_button("保存全部修改", _on_save))
	btn_row.add_child(_button("还原这张卡", _on_restore_one))
	btn_row.add_child(_button("全部还原", _on_restore_all))

	var nav_row := HBoxContainer.new()
	nav_row.add_theme_constant_override("separation", 8)
	mid.add_child(nav_row)
	nav_row.add_child(_button("上一张", func() -> void: _shift_card(-1)))
	nav_row.add_child(_button("下一张", func() -> void: _shift_card(1)))
	nav_row.add_child(_button("返回主页", func() -> void: get_tree().change_scene_to_file("res://menu.tscn")))

	_status = _label("", 13)
	_status.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	mid.add_child(_status)

	# ---- 右：实时预览 + 原版对比 ----
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(220, 0)
	right.add_theme_constant_override("separation", 8)
	row.add_child(right)

	var lv_row := HBoxContainer.new()
	lv_row.add_theme_constant_override("separation", 6)
	right.add_child(lv_row)
	for i in 3:
		var b := _button("", func() -> void: _set_preview_lv(i + 1))
		b.custom_minimum_size = Vector2(46, 34)
		lv_row.add_child(b)
		_lv_buttons.append(b)

	_preview_host = VBoxContainer.new()
	_preview_host.add_theme_constant_override("separation", 8)
	right.add_child(_preview_host)

	_orig_label = _label("", 13)
	_orig_label.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	_orig_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_orig_label.custom_minimum_size = Vector2(200, 0)
	right.add_child(_orig_label)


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
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(cb)
	return b


func _card_index_of(id: String) -> int:
	return _cards.find(id)


# ---------------- 数据流 ----------------

func _load_current() -> void:
	_loading = true
	var id := _current_id()
	var ov := GameData.override_get(id)
	_edit = {
		"name": ov.get("name", str(GameData.CARDS[id].get("name", "?"))),
		"d0": ov.get("desc0", _orig_desc(id, 0)),
		"d1": ov.get("desc1", _orig_desc(id, 1)),
		"d2": ov.get("desc2", _orig_desc(id, 2)),
	}
	_name_edit.text = str(_edit["name"])
	for i in 3:
		(_desc_edits[i] as TextEdit).text = str(_edit["d%d" % i])
	_list.select(_card_index)
	_loading = false
	_update_status()
	_update_lv_buttons()
	_update_orig_label()


func _push_edit() -> void:
	# 把当前编辑区的值同步进内存覆盖层（不写盘），预览立刻生效
	GameData.override_set(
		_current_id(),
		str(_edit["name"]),
		str(_edit["d0"]), str(_edit["d1"]), str(_edit["d2"]))
	_dirty = true
	_update_status()
	_sync_list_item()


func _on_name_changed(new_text: String) -> void:
	if _loading:
		return
	_edit["name"] = new_text
	_push_edit()
	_apply_preview()


func _on_desc_changed(level_idx: int) -> void:
	if _loading:
		return
	_edit["d%d" % level_idx] = (_desc_edits[level_idx] as TextEdit).text
	_push_edit()
	_apply_preview()


func _on_select(idx: int) -> void:
	if idx < 0 or idx >= _cards.size():
		return
	_card_index = idx
	_load_current()
	_apply_preview()


func _shift_card(delta: int) -> void:
	_card_index = wrapi(_card_index + delta, 0, _cards.size())
	_load_current()
	_apply_preview()


func _set_preview_lv(lv: int) -> void:
	_preview_lv = lv
	_update_lv_buttons()
	_apply_preview()
	_update_orig_label()


func _on_save() -> void:
	GameData.override_save()
	_dirty = false
	_update_status()


func _on_restore_one() -> void:
	GameData.override_clear(_current_id())
	GameData.override_save()
	_dirty = false
	_load_current()
	_apply_preview()


func _on_restore_all() -> void:
	GameData.override_clear_all()
	GameData.override_save()
	_dirty = false
	_load_current()
	_apply_preview()


# ---------------- 显示刷新 ----------------

func _sync_list_item() -> void:
	_list.set_item_text(_card_index, "%s" % str(_edit["name"]))


func _update_status() -> void:
	if _dirty:
		_status.text = "有未保存的修改 —— 点「保存全部修改」写盘（改完即时生效于预览，但游戏要重启/刷新才会重新读盘）"
	else:
		_status.text = "已保存。覆盖对所有模式生效：卡面 / 图鉴 / 卡店 / 战斗日志 / 悬停提示。图鉴会自动给数字和术语上色。"


func _update_lv_buttons() -> void:
	for i in 3:
		var b := _lv_buttons[i]
		b.text = ("▶ " if _preview_lv == i + 1 else "") + GameData.roman_level(i + 1)
		b.disabled = false


func _update_orig_label() -> void:
	var id := _current_id()
	var name := str(GameData.CARDS[id].get("name", "?"))
	var desc := _orig_desc(id, _preview_lv - 1)
	_orig_label.text = "原版（Lv%d）\n%s\n%s" % [_preview_lv, name, desc]


func _apply_preview() -> void:
	for child in _preview_host.get_children():
		child.queue_free()
	var tip := _label("预览 Lv%d（卡面实际效果）" % _preview_lv, 13)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_host.add_child(tip)
	var card := GameData.make_card(_current_id(), _preview_lv, "")
	_preview_host.add_child(CardView.new(self).make_card(card, Callable(), Callable(), EDIT_SC))


# ---------------- 截图 ----------------

func _capture() -> void:
	for i in 4:
		await get_tree().process_frame
	await get_tree().create_timer(0.25).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://shot.png")
	print("SHOT_SAVED card=", _current_id(), " lv=", _preview_lv)
	get_tree().quit()
