extends RefCounted

# 任天堂 Switch 规范适配模块：
#   1. 平台判定：真机 Switch（OS.has_feature("switch") / OS.get_name() == "Switch"）
#      或桌面调试参数（--switch / switch=on）
#   2. 手柄断连保护（Switch 模式下，手柄全部断开且未切为纯触屏时弹出提示遮罩，重连自动关闭）
#   3. 提供原子写盘辅助（写临时文件后 rename，避免主机断电/强退损坏存档）

const UiTheme = preload("res://scripts/ui_theme.gd")

static var _force_set := false
static var _forced_switch := false


static func set_force_switch(v: bool) -> void:
	_force_set = true
	_forced_switch = v


static func clear_force_switch() -> void:
	_force_set = false
	_forced_switch = false


static func is_switch_mode() -> bool:
	if _force_set:
		return _forced_switch
	if OS.has_feature("switch") or OS.get_name().to_lower() == "switch":
		return true
	var args := OS.get_cmdline_user_args()
	return "--switch" in args or "switch=on" in args


# Switch / 移动端低 GPU 填充率模式：关闭 2D MSAA、封顶 60fps、简化大阴影与全屏重绘
static func is_low_gpu() -> bool:
	return is_switch_mode() or OS.has_feature("mobile") or OS.has_feature("android")


static func apply_runtime_perf(vp: Viewport) -> void:
	if not is_low_gpu():
		return
	Engine.max_fps = 60
	if vp != null and is_instance_valid(vp):
		vp.msaa_2d = Viewport.MSAA_DISABLED


# 原子写盘：先写 .tmp 再替换目标文件，防止主机断电或强退损坏存档。
static func write_text_atomic(path: String, text: String) -> Error:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(text)
	f.flush()
	f.close()
	var abs_tmp := ProjectSettings.globalize_path(tmp)
	var abs_dst := ProjectSettings.globalize_path(path)
	var err := DirAccess.rename_absolute(abs_tmp, abs_dst)
	if err != OK:
		# 部分平台目标已存在时 rename 可能失败，先删旧再改名
		DirAccess.remove_absolute(abs_dst)
		err = DirAccess.rename_absolute(abs_tmp, abs_dst)
	return err


# Switch 手柄断连监测器（挂在场景上，断连时提示重连或触屏继续）
class ControllerGuard extends CanvasLayer:
	var _panel: ColorRect = null
	var _touch_dismissed := false

	func _ready() -> void:
		layer = 120
		process_mode = Node.PROCESS_MODE_ALWAYS
		if not Input.joy_connection_changed.is_connected(_on_joy_changed):
			Input.joy_connection_changed.connect(_on_joy_changed)
		_check_state()

	func _exit_tree() -> void:
		if Input.joy_connection_changed.is_connected(_on_joy_changed):
			Input.joy_connection_changed.disconnect(_on_joy_changed)

	func _on_joy_changed(_dev: int, connected: bool) -> void:
		if connected:
			_touch_dismissed = false
		_check_state()

	func check_now() -> void:
		_check_state()

	func _check_state() -> void:
		if not (load("res://scripts/switch_compat.gd") as GDScript).call("is_switch_mode"):
			_hide_prompt()
			return
		var pads := Input.get_connected_joypads()
		if pads.is_empty() and not _touch_dismissed:
			_show_prompt()
		else:
			_hide_prompt()

	func _show_prompt() -> void:
		if _panel != null and is_instance_valid(_panel):
			_panel.visible = true
			return
		_panel = ColorRect.new()
		_panel.name = "SwitchControllerGuard"
		_panel.color = Color(0.0, 0.0, 0.0, 0.72)
		_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_panel)

		var cc := CenterContainer.new()
		cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_panel.add_child(cc)

		var box := PanelContainer.new()
		box.custom_minimum_size = Vector2(460, 0)
		box.add_theme_stylebox_override("panel",
			UiTheme.make_box(Color(0.04, 0.08, 0.065, 0.98), UiTheme.C_GOLD, 16, 2))
		cc.add_child(box)

		var pad := MarginContainer.new()
		for s in ["left", "right", "top", "bottom"]:
			pad.add_theme_constant_override("margin_" + s, 26)
		box.add_child(pad)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 14)
		pad.add_child(vb)

		var title := Label.new()
		title.text = "未检测到手柄"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 24)
		title.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
		vb.add_child(title)

		var sub := Label.new()
		sub.text = "请连接 Joy-Con / Pro 手柄以继续操作，\n或在掌机模式下点击下方按钮使用触屏游玩。"
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.add_theme_font_size_override("font_size", 15)
		sub.add_theme_color_override("font_color", UiTheme.C_TEXT)
		vb.add_child(sub)

		var btn := Button.new()
		btn.text = "使用触屏继续"
		btn.custom_minimum_size = Vector2(200, 46)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn.pressed.connect(func() -> void:
			_touch_dismissed = true
			_hide_prompt())
		vb.add_child(btn)
		(func() -> void:
			if _panel != null and is_instance_valid(_panel) and _panel.visible:
				btn.grab_focus()).call_deferred()

	func _hide_prompt() -> void:
		if _panel != null and is_instance_valid(_panel) and _panel.visible:
			_panel.visible = false
			var cur := get_tree().current_scene if get_tree() != null else null
			if cur != null:
				UiTheme.focus_first(cur)


static func attach(scene: Node) -> ControllerGuard:
	var g := ControllerGuard.new()
	scene.add_child(g)
	return g
