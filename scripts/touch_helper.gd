extends RefCounted

# 触屏与安卓移动端适配辅助：
# 1. 触屏模式判定（真机触屏、运行期触控事件、或 --touch / touch=on 调试参数）
# 2. 全面屏安全区（刘海/挖孔/底部手势条）计算与应用
# 3. 触控热区放大（小按钮 >= 44px）
# 4. 安卓系统返回键（NOTIFICATION_WM_GO_BACK_REQUEST）与前后台切换保护

const Settings = preload("res://scripts/settings.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const SwitchCompat = preload("res://scripts/switch_compat.gd")

const TAP_SLOP_PX := 14.0
const MIN_TOUCH_HEIGHT := 44.0

static var _seen_touch := false
static var _forced_touch := false
static var _force_set := false


static func set_force_touch(v: bool) -> void:
	_force_set = true
	_forced_touch = v


static func clear_force_touch() -> void:
	_force_set = false
	_forced_touch = false


static func is_touch_active() -> bool:
	if _force_set:
		return _forced_touch
	if _seen_touch:
		return true
	if DisplayServer.is_touchscreen_available():
		return true
	var args := OS.get_cmdline_user_args()
	if "--touch" in args or "touch=on" in args:
		return true
	return false


static func observe_event(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_seen_touch = true


# 把物理屏幕安全区换算为当前 Viewport 逻辑像素内边距。
static func safe_margins(viewport: Viewport, safe_rect := Rect2i(), win_size := Vector2i()) -> Dictionary:
	var sr := safe_rect if safe_rect.size.x > 0 else DisplayServer.get_display_safe_area()
	var ws := win_size if win_size.x > 0 else DisplayServer.window_get_size()
	if sr.size.x <= 0 or sr.size.y <= 0 or ws.x <= 0 or ws.y <= 0:
		return {"left": 0, "right": 0, "top": 0, "bottom": 0}
	var vis := viewport.get_visible_rect().size if viewport != null else Vector2(ws)
	var sx := vis.x / float(ws.x)
	var sy := vis.y / float(ws.y)
	return {
		"left": maxi(0, int(ceil(float(sr.position.x) * sx))),
		"top": maxi(0, int(ceil(float(sr.position.y) * sy))),
		"right": maxi(0, int(ceil(float(ws.x - (sr.position.x + sr.size.x)) * sx))),
		"bottom": maxi(0, int(ceil(float(ws.y - (sr.position.y + sr.size.y)) * sy))),
	}


static func apply_safe_area(margin: MarginContainer, base := {}) -> void:
	if margin == null or not is_instance_valid(margin):
		return
	var vp := margin.get_viewport()
	var sm := safe_margins(vp)
	for side in ["left", "right", "top", "bottom"]:
		var cur := int(base.get(side, margin.get_theme_constant("margin_" + side)))
		margin.add_theme_constant_override("margin_" + side, cur + int(sm.get(side, 0)))


# 触屏模式下把过小的交互按钮高度放大到 >= MIN_TOUCH_HEIGHT，方便手指点击。
static func enlarge_touch_targets(node: Node, min_h := MIN_TOUCH_HEIGHT) -> void:
	if not is_touch_active() or node == null or not is_instance_valid(node):
		return
	if node is BaseButton:
		var b := node as BaseButton
		if b.custom_minimum_size.y > 0.0 and b.custom_minimum_size.y < min_h:
			b.custom_minimum_size.y = min_h
	for ch in node.get_children():
		enlarge_touch_targets(ch, min_h)


# 挂载到场景：处理安卓系统返回键、前后台切出保护，以及运行期触摸事件感知。
class MobileWatcher extends Node:
	var on_back: Callable = Callable()
	var _music_was_paused := false

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _input(event: InputEvent) -> void:
		if event is InputEventScreenTouch or event is InputEventScreenDrag:
			(load("res://scripts/touch_helper.gd") as GDScript).call("observe_event", event)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_WM_GO_BACK_REQUEST:
			if on_back.is_valid():
				on_back.call()
			else:
				var ev := InputEventAction.new()
				ev.action = &"ui_cancel"
				ev.pressed = true
				Input.parse_input_event(ev)
		elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
			if OS.has_feature("android") or OS.has_feature("mobile"):
				Settings.save_to_disk()
				var bus := AudioServer.get_bus_index("Master")
				if bus >= 0 and not AudioServer.is_bus_mute(bus):
					_music_was_paused = true
					AudioServer.set_bus_mute(bus, true)
		elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
			if _music_was_paused:
				_music_was_paused = false
				var bus := AudioServer.get_bus_index("Master")
				if bus >= 0:
					AudioServer.set_bus_mute(bus, false)


static func attach(scene: Node, on_back := Callable()) -> MobileWatcher:
	var w := MobileWatcher.new()
	w.on_back = on_back
	scene.add_child(w)
	SwitchCompat.attach(scene)
	if is_touch_active():
		enlarge_touch_targets.call_deferred(scene)
	return w


# 主页按安卓系统返回键时的退出确认弹窗
static func show_exit_confirm(parent: Control) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	if parent.get_node_or_null("ExitConfirmLayer") != null:
		return
	var layer := ColorRect.new()
	layer.name = "ExitConfirmLayer"
	layer.color = Color(0.0, 0.0, 0.0, 0.65)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.z_index = 400
	parent.add_child(layer)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(cc)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(360, 0)
	card.add_theme_stylebox_override("panel",
		UiTheme.make_box(Color(0.04, 0.08, 0.065, 0.98), UiTheme.C_GOLD, 14, 2))
	cc.add_child(card)

	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + s, 24)
	card.add_child(pad)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	pad.add_child(vb)

	var title := Label.new()
	title.text = "要退出游戏吗？"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	vb.add_child(title)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	vb.add_child(row)

	var stay := Button.new()
	stay.text = "继 续"
	stay.custom_minimum_size = Vector2(130, 48)
	stay.pressed.connect(func() -> void: layer.queue_free())
	row.add_child(stay)
	stay.call_deferred("grab_focus")

	var quit_btn := Button.new()
	quit_btn.text = "退 出"
	quit_btn.custom_minimum_size = Vector2(130, 48)
	quit_btn.pressed.connect(func() -> void:
		Settings.save_to_disk()
		parent.get_tree().quit())
	row.add_child(quit_btn)
