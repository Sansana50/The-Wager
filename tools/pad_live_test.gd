extends SceneTree

# 手柄自检：双击 `手柄自检.bat` 打开，按手柄上的任何键，屏幕上直接显示
# 「Godot 收到了什么 / 它被映射成哪个动作 / 下一步会发生什么」。
#
#   godot --path . --script res://tools/pad_live_test.gd
#
# 只在带窗口的模式下有意义（headless 枚举不到手柄：实测同一台机器
# 窗口模式 3 个设备、headless 0 个，所以别用 --headless 跑这个）。

const Pad = preload("res://scripts/pad.gd")
const Settings = preload("res://scripts/settings.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")

var info_label: Label
var key_label: Label
var act_label: Label
var hist_label: Label
var accept_label: Label
var history: Array[String] = []
var seen_accept := false
var last_button := -1


# SceneTree 脚本自己收不到 _input，挂一个 Node 拿
class Watcher extends Node:
	var cb: Callable

	func _input(event: InputEvent) -> void:
		cb.call(event)


func _initialize() -> void:
	Pad.register()
	_build()
	var w := Watcher.new()
	w.cb = _on_event
	root.add_child(w)
	_poll()


func _build() -> void:
	var bg := Control.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	UiTheme.add_background(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	bg.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	margin.add_child(vb)

	var title := Label.new()
	title.text = "手 柄 自 检"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", UiTheme.C_GOLD)
	vb.add_child(title)

	var hint := Label.new()
	hint.text = "按手柄上的任意键。下面会显示 Godot 收到了什么、映射成哪个动作。"
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	vb.add_child(hint)

	info_label = _line(vb, 18, UiTheme.C_TEXT)
	key_label = _line(vb, 26, UiTheme.C_GOLD_HI)
	act_label = _line(vb, 22, Color(0.55, 0.9, 0.65))

	accept_label = _line(vb, 18, Color(0.85, 0.55, 0.45))
	accept_label.text = "确认键（A / button 0 / START）：还没收到 —— 请专门按一下"

	var sep := Label.new()
	sep.text = "———— 最近 10 个事件 ————"
	sep.add_theme_font_size_override("font_size", 15)
	sep.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	vb.add_child(sep)
	hist_label = _line(vb, 15, Color(0.75, 0.75, 0.78))

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	vb.add_child(gap)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	vb.add_child(row)
	for i in 3:
		var b := Button.new()
		b.text = "按钮 %d" % (i + 1)
		b.custom_minimum_size = Vector2(150, 46)
		b.pressed.connect(func() -> void:
			_push("【按到了按钮 %d】← 确认键 + 焦点导航是通的" % (i + 1)))
		row.add_child(b)
		if i == 0:
			b.call_deferred("grab_focus")

	# 布局切换：设备名常常是 "XInput Controller"，看不出是 Xbox 还是 Switch 手柄。
	# A / B 对调时，玩家按 A 会变成「取消」——看起来就是「A 键没反应、选不了牌」。
	var lay_row := HBoxContainer.new()
	lay_row.add_theme_constant_override("separation", 14)
	vb.add_child(lay_row)
	var lay_tip := Label.new()
	lay_tip.text = "布局："
	lay_tip.add_theme_font_size_override("font_size", 16)
	lay_tip.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	lay_row.add_child(lay_tip)
	for pair in [["Xbox（A 在下）", "standard"], ["Switch（A 在右）", "nintendo"]]:
		var lb := Button.new()
		lb.text = str(pair[0])
		lb.custom_minimum_size = Vector2(190, 40)
		lb.pressed.connect(func() -> void:
			Settings.pad_layout = str(pair[1])
			Settings.save_to_disk()
			Pad.register(str(pair[1]))
			seen_accept = false
			accept_label.add_theme_color_override("font_color", Color(0.85, 0.55, 0.45))
			accept_label.text = "已切到「%s」—— 现在按一下手柄上标 A 的那颗（%s）" % [
				str(pair[0]),
				"右边" if str(pair[1]) == "nintendo" else "下边"])
		lay_row.add_child(lb)

	var use_btn := Button.new()
	use_btn.text = "把上一个键设为确认"
	use_btn.custom_minimum_size = Vector2(210, 40)
	use_btn.pressed.connect(func() -> void:
		if last_button < 0:
			accept_label.add_theme_color_override("font_color", Color(0.85, 0.55, 0.45))
			accept_label.text = "先按一个手柄键（哪个都行），再点这里"
			return
		Settings.pad_accept_button = last_button
		Settings.save_to_disk()
		Pad.register()
		accept_label.add_theme_color_override("font_color", Color(0.5, 0.9, 0.6))
		accept_label.text = "已把 button %d 设为确认 —— 现在按它应该能选牌" % last_button)
	vb.add_child(use_btn)

	var foot := Label.new()
	foot.text = "方向键/左摇杆应该能在这三个按钮之间移动；确认键触发按钮；ESC 退出。\n如果按 A 没反应，先试上面两个布局按钮 —— 通常就是布局选错了。"
	foot.add_theme_font_size_override("font_size", 14)
	foot.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	vb.add_child(foot)


func _line(parent: Node, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


func _push(s: String) -> void:
	history.push_front("%s  %s" % [Time.get_time_string_from_system(), s])
	if history.size() > 10:
		history.resize(10)
	hist_label.text = "\n".join(history)


func _poll() -> void:
	while true:
		await process_frame
		var pads := Input.get_connected_joypads()
		var names: Array[String] = []
		for id in pads:
			names.append("#%d %s" % [int(id), Input.get_joy_name(int(id))])
		info_label.text = "检测到手柄 %d 个：%s\n当前布局：%s%s" % [
			pads.size(),
			"、".join(names) if names.size() > 0 else "（没有 —— 手柄没被系统认出来）",
			Pad.layout(),
			"（按设备名自动识别）" if pads.size() > 0 else "",
		]


func _on_event(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		var b := event as InputEventJoypadButton
		if not b.pressed:
			return
		key_label.text = "按键：button_index = %d   device = %d" % [b.button_index, b.device]
		last_button = b.button_index
		if b.button_index == JOY_BUTTON_A:
			seen_accept = true
			accept_label.add_theme_color_override("font_color", Color(0.5, 0.9, 0.6))
			accept_label.text = "确认键（A / button 0）：收到了 ✓ —— 按下去应该能选牌"
		elif b.button_index == JOY_BUTTON_START:
			accept_label.add_theme_color_override("font_color", Color(0.5, 0.9, 0.6))
			accept_label.text = "START 收到了 ✓ —— 它现在也能当确认键用"
		var a := Pad.handle_event(event)
		act_label.text = "映射动作：%s" % (str(a) if a != &"" else "（未映射 —— 这个键没有功能）")
		_push("按钮 %d → %s" % [b.button_index, str(a) if a != &"" else "无"])
		return
	if event is InputEventJoypadMotion:
		var m := event as InputEventJoypadMotion
		if absf(m.axis_value) < 0.35:
			return   # 摇杆回弹不刷屏
		key_label.text = "轴：axis = %d   value = %.2f   device = %d" % [
			m.axis, m.axis_value, m.device]
		var a2 := Pad.handle_event(event)
		act_label.text = "映射动作：%s" % (str(a2) if a2 != &"" else "（摇杆没越过节流/死区）")
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed:
			return
		if k.keycode == KEY_ESCAPE:
			quit(0)
		key_label.text = "键盘：%s" % OS.get_keycode_string(k.keycode)
		act_label.text = "映射动作：—（这是键盘事件）"
