extends SceneTree

# 手柄自检：双击 `手柄自检.bat` 打开，按手柄上的任何键，屏幕上直接显示
# 「Godot 收到了什么 / 御三家识别结果 / 映射动作 / 按键徽章预览 / 震动测试」。
#
#   godot --path . --script res://tools/pad_live_test.gd
#
# 只在带窗口的模式下有意义（headless 枚举不到手柄）。

const Pad = preload("res://scripts/pad.gd")
const PadHints = preload("res://scripts/pad_hints.gd")
const Settings = preload("res://scripts/settings.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")

var info_label: Label
var key_label: Label
var act_label: Label
var hist_label: Label
var accept_label: Label
var badge_row: HBoxContainer
var history: Array[String] = []
var last_button := -1


class Watcher extends Node:
	var cb: Callable

	func _input(event: InputEvent) -> void:
		cb.call(event)


func _initialize() -> void:
	Settings.ensure_loaded()
	Pad.register()
	Pad.watch_connection()
	_build()
	var w := Watcher.new()
	w.cb = _on_event
	root.add_child(w)
	_refresh_badges()
	_poll()


func _build() -> void:
	var bg := Control.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	UiTheme.add_background(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	bg.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	margin.add_child(vb)

	var title := Label.new()
	title.text = "御 三 家 手 柄 自 检"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", UiTheme.C_GOLD)
	vb.add_child(title)

	var hint := Label.new()
	hint.text = "支持 Xbox / PlayStation (DS4/DualSense) / Nintendo Switch。按任意键查看原始事件与当前映射。"
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	vb.add_child(hint)

	info_label = _line(vb, 16, UiTheme.C_TEXT)
	key_label = _line(vb, 24, UiTheme.C_GOLD_HI)
	act_label = _line(vb, 20, Color(0.55, 0.9, 0.65))

	accept_label = _line(vb, 16, Color(0.85, 0.55, 0.45))
	accept_label.text = "确认键：请按一下当前布局对应的确认键（Xbox A / PS × / Switch 右侧 A）"

	badge_row = HBoxContainer.new()
	badge_row.add_theme_constant_override("separation", 12)
	vb.add_child(badge_row)

	var sep := Label.new()
	sep.text = "———— 最近 8 个事件 ————"
	sep.add_theme_font_size_override("font_size", 14)
	sep.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	vb.add_child(sep)
	hist_label = _line(vb, 14, Color(0.75, 0.75, 0.78))

	# 按钮测试行
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	vb.add_child(row)
	for i in 3:
		var b := Button.new()
		b.text = "按钮 %d" % (i + 1)
		b.custom_minimum_size = Vector2(130, 40)
		b.pressed.connect(func() -> void:
			_push("【按到了按钮 %d】← 确认键 + 焦点导航正常" % (i + 1)))
		row.add_child(b)
		if i == 0:
			b.call_deferred("grab_focus")

	var vib_btn := Button.new()
	vib_btn.text = "测试震动"
	vib_btn.custom_minimum_size = Vector2(130, 40)
	vib_btn.pressed.connect(func() -> void:
		Pad.vibrate(0.55, 0.45, 0.25)
		_push("触发手柄震动（weak=0.55, strong=0.45, 0.25s）"))
	row.add_child(vib_btn)

	# 品牌图标切换
	var brand_row := HBoxContainer.new()
	brand_row.add_theme_constant_override("separation", 10)
	vb.add_child(brand_row)
	var b_tip := _line(brand_row, 15, UiTheme.C_TEXT_DIM)
	b_tip.text = "图标风格："
	for k in Settings.PAD_GLYPHS:
		var gb := Button.new()
		gb.text = str(Settings.PAD_GLYPH_NAMES[k])
		gb.custom_minimum_size = Vector2(120, 36)
		gb.pressed.connect(func() -> void:
			Settings.pad_glyph = str(k)
			Settings.save_to_disk()
			Pad.register()
			_refresh_badges())
		brand_row.add_child(gb)

	# 确认/取消布局切换
	var lay_row := HBoxContainer.new()
	lay_row.add_theme_constant_override("separation", 10)
	vb.add_child(lay_row)
	var l_tip := _line(lay_row, 15, UiTheme.C_TEXT_DIM)
	l_tip.text = "确认键位："
	for k in Settings.PAD_LAYOUTS:
		var lb := Button.new()
		lb.text = str(Settings.PAD_LAYOUT_NAMES[k])
		lb.custom_minimum_size = Vector2(150, 36)
		lb.pressed.connect(func() -> void:
			Settings.pad_layout = str(k)
			Settings.save_to_disk()
			Pad.register()
			_refresh_badges())
		lay_row.add_child(lb)

	var use_btn := Button.new()
	use_btn.text = "把上一个按键设为自定义确认键（杂牌手柄兜底）"
	use_btn.custom_minimum_size = Vector2(340, 36)
	use_btn.pressed.connect(func() -> void:
		if last_button < 0:
			accept_label.add_theme_color_override("font_color", Color(0.85, 0.55, 0.45))
			accept_label.text = "请先按一个手柄键，再点这里"
			return
		Settings.pad_accept_button = last_button
		Settings.save_to_disk()
		Pad.register()
		_refresh_badges()
		accept_label.add_theme_color_override("font_color", Color(0.5, 0.9, 0.6))
		accept_label.text = "已把 button %d 设为确认键" % last_button)
	vb.add_child(use_btn)

	var foot := Label.new()
	foot.text = "方向键/左摇杆在按钮间移动；确认键触发按钮；ESC 退出。"
	foot.add_theme_font_size_override("font_size", 13)
	foot.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	vb.add_child(foot)


func _refresh_badges() -> void:
	if badge_row == null:
		return
	for ch in badge_row.get_children():
		ch.queue_free()
	var pairs := [
		[&"ui_accept", "确认"],
		[&"ui_cancel", "取消"],
		[&"pad_dealer", "庄家"],
		[&"pad_hold", "收手"],
		[&"pad_prev_bet", "减档"],
		[&"pad_next_bet", "加档"],
		[&"pad_deck", "牌组"],
		[&"pad_menu", "设置"],
	]
	for p in pairs:
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 5)
		var b := PadHints.GlyphBadge.new()
		b.setup(Pad.button_for_action(p[0]))
		box.add_child(b)
		var l := Label.new()
		l.text = str(p[1])
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", UiTheme.C_TEXT)
		box.add_child(l)
		badge_row.add_child(box)


func _line(parent: Node, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


func _push(s: String) -> void:
	history.push_front("%s  %s" % [Time.get_time_string_from_system(), s])
	if history.size() > 8:
		history.resize(8)
	hist_label.text = "\n".join(history)


func _poll() -> void:
	while true:
		await process_frame
		var pads := Input.get_connected_joypads()
		var names: Array[String] = []
		for id in pads:
			var did := int(id)
			var info := Input.get_joy_info(did)
			var vid := int(info.get("vendor_id", 0))
			var pid := int(info.get("product_id", 0))
			var guess := Pad.detect_brand(did)
			names.append("#%d %s [VID:%04x PID:%04x → %s]" % [
				did, Input.get_joy_name(did), vid, pid, guess])
		info_label.text = "检测到手柄 %d 个：%s\n当前图标风格：%s ｜ 当前键位布局：%s ｜ 输入模式：%s" % [
			pads.size(),
			"、".join(names) if names.size() > 0 else "（未检测到手柄）",
			Pad.brand(),
			Pad.layout(),
			"手柄" if Pad.is_pad_mode() else "鼠键",
		]


func _on_event(event: InputEvent) -> void:
	Pad.observe_input(event)
	if event is InputEventJoypadButton:
		var b := event as InputEventJoypadButton
		if not b.pressed:
			return
		key_label.text = "按键：button_index = %d   device = %d" % [b.button_index, b.device]
		last_button = b.button_index
		var a := Pad.handle_event(event)
		if a == &"ui_accept":
			accept_label.add_theme_color_override("font_color", Color(0.5, 0.9, 0.6))
			accept_label.text = "确认键收到了 ✓（button %d → ui_accept）" % b.button_index
		elif a == &"pad_menu":
			accept_label.add_theme_color_override("font_color", Color(0.5, 0.9, 0.6))
			accept_label.text = "START / Menu / + 收到了 ✓（打开设置面板）"
		act_label.text = "映射动作：%s" % (str(a) if a != &"" else "（未映射）")
		_push("按钮 %d → %s" % [b.button_index, str(a) if a != &"" else "无"])
		_refresh_badges()
		return
	if event is InputEventJoypadMotion:
		var m := event as InputEventJoypadMotion
		if absf(m.axis_value) < 0.35:
			return
		key_label.text = "轴：axis = %d   value = %.2f   device = %d" % [
			m.axis, m.axis_value, m.device]
		var a2 := Pad.handle_event(event)
		act_label.text = "映射动作：%s" % (str(a2) if a2 != &"" else "（摇杆节流/死区内）")
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed:
			return
		if k.keycode == KEY_ESCAPE:
			quit(0)
		key_label.text = "键盘：%s" % OS.get_keycode_string(k.keycode)
		act_label.text = "映射动作：—（键盘）"
