extends RefCounted

# 手柄适配：支持 Xbox / PlayStation / Nintendo Switch 御三家识别、键位映射、
# 输入模式感知、轻度震动反馈与按键图标描述。
#
# Godot 的 JOY_BUTTON_* 按 Xbox 物理位置命名：
#   A = 下、B = 右、X = 左、Y = 上
#
# 御三家物理按键对应：
#   Xbox        : A(下) B(右) X(左) Y(上) | LB/RB | View/Menu
#   PlayStation : ×(下) ○(右) □(左) △(上) | L1/R1 | Create/Options
#   Switch      : B(下) A(右) Y(左) X(上) | L/R   | -/+
#
# 默认确认/取消：
#   Xbox / PS（现代标准）：下键确认（A/×），右键取消（B/○）
#   Switch（任天堂布局）：右键确认（A），下键取消（B）
#   PS 若习惯日版「○确认」，可在设置中将「确认/取消键位」切为「右键确认」。

const Settings = preload("res://scripts/settings.gd")
const SwitchCompat = preload("res://scripts/switch_compat.gd")

const BRAND_XBOX := "xbox"
const BRAND_PS := "ps"
const BRAND_NINTENDO := "nintendo"

const LAYOUT_NINTENDO := "nintendo"
const LAYOUT_STANDARD := "standard"

# 摇杆推住时的重复节流（毫秒）
const AXIS_REPEAT_MS := 180
const AXIS_DEADZONE := 0.5

# USB Vendor ID（十六进制）：用于仅从设备名难以区分时的精准识别
const VID_MICROSOFT := 0x045e
const VID_SONY := 0x054c
const VID_NINTENDO := 0x057e

const NINTENDO_NAMES := ["nintendo", "switch", "joy-con", "joycon", "pro controller", "wii u"]
const PS_NAMES := ["playstation", "dualshock", "dualsense", "ps5", "ps4", "ps3", "sony"]
const XBOX_NAMES := ["xbox", "x-box", "xinput", "microsoft", "360", "series"]

static var _registered := false
static var _brand := BRAND_XBOX
static var _layout := LAYOUT_STANDARD
static var _forced_brand := ""
static var _forced_layout := ""
static var _pad_mode := false
static var _active_device := -1
static var _last_axis_ms: Dictionary = {}
static var _listeners: Array[Callable] = []
static var _last_vibrate: Dictionary = {}


static func is_registered() -> bool:
	return _registered


static func brand() -> String:
	return _brand


static func layout() -> String:
	return _layout


static func set_layout(v: String) -> void:
	_layout = v


static func is_pad_mode() -> bool:
	return _pad_mode


static func set_pad_mode(v: bool) -> void:
	if _pad_mode == v:
		return
	_pad_mode = v
	_notify_listeners()


static func active_device() -> int:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return -1
	if _active_device >= 0 and pads.has(_active_device):
		return _active_device
	return int(pads[0])


static func subscribe(cb: Callable) -> void:
	if not cb.is_valid():
		return
	if not _listeners.has(cb):
		_listeners.append(cb)


static func unsubscribe(cb: Callable) -> void:
	_listeners.erase(cb)


static func _notify_listeners() -> void:
	var alive: Array[Callable] = []
	for cb in _listeners:
		if cb.is_valid():
			alive.append(cb)
	_listeners = alive
	for cb in alive:
		cb.call()


# 根据设备名称、USB VID 和 SDL GUID 识别御三家品牌。
static func identify_brand_from(joy_name: String, vendor_id: int = 0, guid: String = "") -> String:
	if vendor_id == VID_SONY:
		return BRAND_PS
	if vendor_id == VID_NINTENDO:
		return BRAND_NINTENDO
	if vendor_id == VID_MICROSOFT:
		return BRAND_XBOX

	var g := guid.to_lower()
	# SDL2 GUID 中常见的 VID 小端/大端片段
	if g.contains("4c05") or g.contains("054c"):
		return BRAND_PS
	if g.contains("7e05") or g.contains("057e"):
		return BRAND_NINTENDO
	if g.contains("5e04") or g.contains("045e"):
		return BRAND_XBOX

	var low := joy_name.to_lower()
	for key in NINTENDO_NAMES:
		if low.contains(str(key)):
			return BRAND_NINTENDO
	for key in PS_NAMES:
		if low.contains(str(key)):
			return BRAND_PS
	for key in XBOX_NAMES:
		if low.contains(str(key)):
			return BRAND_XBOX
	# Sony 无线手柄在部分驱动下仅上报 "Wireless Controller"
	if low.contains("wireless controller"):
		return BRAND_PS
	return BRAND_XBOX


# 按当前活跃手柄识别品牌；Switch 模式下默认任天堂，否则默认 Xbox。
static func detect_brand(device_id := -1) -> String:
	if SwitchCompat.is_switch_mode() and device_id < 0 and active_device() < 0:
		return BRAND_NINTENDO
	var dev := device_id if device_id >= 0 else active_device()
	if dev < 0:
		return BRAND_NINTENDO if SwitchCompat.is_switch_mode() else BRAND_XBOX
	var info := Input.get_joy_info(dev)
	var vid := int(info.get("vendor_id", 0))
	var joy_name := Input.get_joy_name(dev)
	var guid := Input.get_joy_guid(dev)
	return identify_brand_from(joy_name, vid, guid)


# 按当前品牌判断默认确认/取消布局：Switch 默认右键确认，Xbox/PS 默认下键确认。
static func detect_layout(device_id := -1) -> String:
	return LAYOUT_NINTENDO if detect_brand(device_id) == BRAND_NINTENDO else LAYOUT_STANDARD


# force_layout / force_brand 传空串 = 自动或读取 Settings；测试里可以显式指定。
static func register(force_layout := "", force_brand := "") -> void:
	_forced_brand = str(force_brand)
	_forced_layout = str(force_layout)
	if _forced_brand != "":
		_brand = _forced_brand
	elif Settings.pad_glyph != "auto":
		_brand = Settings.pad_glyph
	else:
		_brand = detect_brand()

	if _forced_layout != "":
		_layout = _forced_layout
	elif Settings.pad_layout != "auto":
		_layout = Settings.pad_layout
	else:
		_layout = LAYOUT_NINTENDO if _brand == BRAND_NINTENDO else LAYOUT_STANDARD

	_registered = true
	# 自定义动作（不覆盖内置 ui_*）
	for a in [&"pad_hold", &"pad_dealer", &"pad_prev_bet", &"pad_next_bet", &"pad_deck", &"pad_menu"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a)

	# 重绑前先清掉旧的 joypad 事件：手柄插拔/换布局时不能越绑越多
	for a in [&"ui_accept", &"ui_cancel", &"ui_left", &"ui_right", &"ui_up", &"ui_down",
			&"pad_hold", &"pad_dealer", &"pad_prev_bet", &"pad_next_bet", &"pad_deck", &"pad_menu"]:
		for ev in InputMap.action_get_events(a):
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				InputMap.action_erase_event(a, ev)

	var accept := JOY_BUTTON_A
	var cancel := JOY_BUTTON_B
	if _layout == LAYOUT_NINTENDO:
		accept = JOY_BUTTON_B   # 物理右（Switch A / PS ○）
		cancel = JOY_BUTTON_A   # 物理下（Switch B / PS ×）
	_bind(&"ui_accept", accept)
	# 玩家自己实测有反应的那个键（设置里「按一个手柄键设为确认」）。
	# 这是 A 键完全不报告事件时的唯一兜底出路。
	if Settings.pad_accept_button >= 0:
		_bind(&"ui_accept", Settings.pad_accept_button)
	_bind(&"ui_cancel", cancel)

	# 方向：十字键 + 左摇杆（轴 0/1）
	_bind(&"ui_left", JOY_BUTTON_DPAD_LEFT)
	_bind(&"ui_right", JOY_BUTTON_DPAD_RIGHT)
	_bind(&"ui_up", JOY_BUTTON_DPAD_UP)
	_bind(&"ui_down", JOY_BUTTON_DPAD_DOWN)
	_bind_axis(&"ui_left", JOY_AXIS_LEFT_X, -1.0)
	_bind_axis(&"ui_right", JOY_AXIS_LEFT_X, 1.0)
	_bind_axis(&"ui_up", JOY_AXIS_LEFT_Y, -1.0)
	_bind_axis(&"ui_down", JOY_AXIS_LEFT_Y, 1.0)

	# 战斗：收手 = 物理左（Xbox X / PS □ / Switch Y）或 物理上？
	# 约定：下/右负责确认取消；左负责翻看庄家/收手（保持与已有逻辑一致）：
	#   standard: 左(X)=翻看庄家，上(Y)=收手
	#   nintendo: 左(Y)=翻看庄家？注意原实现：
	#     standard: hold=Y(上), dealer=X(左)
	#     nintendo: hold=X(左)? 不，Godot JOY_BUTTON_X 是物理左，JOY_BUTTON_Y 是物理上！
	#   原代码保持向后兼容：
	#     standard: hold = JOY_BUTTON_Y(上), dealer = JOY_BUTTON_X(左)
	#     nintendo: hold = JOY_BUTTON_X(左), dealer = JOY_BUTTON_Y(上)
	var hold := JOY_BUTTON_X if _layout == LAYOUT_NINTENDO else JOY_BUTTON_Y
	var dealer := JOY_BUTTON_Y if _layout == LAYOUT_NINTENDO else JOY_BUTTON_X
	_bind(&"pad_hold", hold)
	_bind(&"pad_dealer", dealer)

	# 肩键切押注档位
	_bind(&"pad_prev_bet", JOY_BUTTON_LEFT_SHOULDER)
	_bind(&"pad_next_bet", JOY_BUTTON_RIGHT_SHOULDER)
	# 战况面板与系统菜单
	_bind(&"pad_deck", JOY_BUTTON_BACK)
	_bind(&"pad_menu", JOY_BUTTON_START)
	_notify_listeners()


static func _bind(action: StringName, button: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	# device 必须显式设 -1（= 任意设备），防止多虚拟设备环境下默认 0 号匹配不到。
	ev.device = -1
	if not InputMap.action_has_event(action, ev):
		InputMap.action_add_event(action, ev)


static func _bind_axis(action: StringName, axis: int, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	ev.device = -1
	if not InputMap.action_has_event(action, ev):
		InputMap.action_add_event(action, ev)


# 观察任意输入事件，自动切换「手柄模式 / 鼠键模式」与活跃手柄品牌。
static func observe_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if not jb.pressed:
			return
		var changed_dev := jb.device >= 0 and jb.device != _active_device
		if jb.device >= 0:
			_active_device = jb.device
		if not _pad_mode:
			_pad_mode = true
			if changed_dev and _forced_layout == "" and _forced_brand == "" and (Settings.pad_glyph == "auto" or Settings.pad_layout == "auto"):
				register()
			else:
				_notify_listeners()
		elif changed_dev and _forced_layout == "" and _forced_brand == "" and (Settings.pad_glyph == "auto" or Settings.pad_layout == "auto"):
			register()
		return

	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if absf(jm.axis_value) < AXIS_DEADZONE:
			return
		var changed_dev := jm.device >= 0 and jm.device != _active_device
		if jm.device >= 0:
			_active_device = jm.device
		if not _pad_mode:
			_pad_mode = true
			if changed_dev and _forced_layout == "" and _forced_brand == "" and (Settings.pad_glyph == "auto" or Settings.pad_layout == "auto"):
				register()
			else:
				_notify_listeners()
		elif changed_dev and _forced_layout == "" and _forced_brand == "" and (Settings.pad_glyph == "auto" or Settings.pad_layout == "auto"):
			register()
		return

	if event is InputEventMouseButton:
		if (event as InputEventMouseButton).pressed:
			set_pad_mode(false)
		return
	if event is InputEventMouseMotion:
		if (event as InputEventMouseMotion).relative.length() >= 8.0:
			set_pad_mode(false)
		return
	if event is InputEventKey:
		if (event as InputEventKey).pressed:
			set_pad_mode(false)


# 把一个未消费的手柄事件翻成动作名；不认识或在节流期内返回 &""。
static func handle_event(event: InputEvent) -> StringName:
	if event is InputEventJoypadButton:
		var b := event as InputEventJoypadButton
		if not b.pressed:
			return &""
		return _action_for_button(b.button_index)
	if event is InputEventJoypadMotion:
		var m := event as InputEventJoypadMotion
		if m.axis != JOY_AXIS_LEFT_X and m.axis != JOY_AXIS_LEFT_Y:
			return &""
		if absf(m.axis_value) < AXIS_DEADZONE:
			return &""
		var dir_key := "%d:%d" % [m.axis, 1 if m.axis_value > 0.0 else -1]
		var now := Time.get_ticks_msec()
		var prev := int(_last_axis_ms.get(dir_key, 0))
		if now - prev < AXIS_REPEAT_MS:
			return &""
		_last_axis_ms[dir_key] = now
		if m.axis == JOY_AXIS_LEFT_X:
			return &"ui_left" if m.axis_value < 0.0 else &"ui_right"
		if m.axis == JOY_AXIS_LEFT_Y:
			return &"ui_up" if m.axis_value < 0.0 else &"ui_down"
	return &""


# 判断战斗中是否应消费该手柄轴/按键事件，避免节流期摇杆事件漏入 GUI 焦点导航。
static func should_consume_in_combat(event: InputEvent) -> bool:
	if event is InputEventJoypadButton:
		return true
	if event is InputEventJoypadMotion:
		var m := event as InputEventJoypadMotion
		return m.axis == JOY_AXIS_LEFT_X or m.axis == JOY_AXIS_LEFT_Y
	return false


static func _action_for_button(button: int) -> StringName:
	if Settings.pad_accept_button >= 0 and button == Settings.pad_accept_button:
		return &"ui_accept"
	var accept := JOY_BUTTON_A
	var cancel := JOY_BUTTON_B
	var hold := JOY_BUTTON_Y
	var dealer := JOY_BUTTON_X
	if _layout == LAYOUT_NINTENDO:
		accept = JOY_BUTTON_B
		cancel = JOY_BUTTON_A
		hold = JOY_BUTTON_X
		dealer = JOY_BUTTON_Y
	if button == accept:
		return &"ui_accept"
	if button == cancel:
		return &"ui_cancel"
	if button == hold:
		return &"pad_hold"
	if button == dealer:
		return &"pad_dealer"
	if button == JOY_BUTTON_LEFT_SHOULDER:
		return &"pad_prev_bet"
	if button == JOY_BUTTON_RIGHT_SHOULDER:
		return &"pad_next_bet"
	if button == JOY_BUTTON_BACK:
		return &"pad_deck"
	if button == JOY_BUTTON_START:
		return &"pad_menu"
	match button:
		JOY_BUTTON_DPAD_LEFT:
			return &"ui_left"
		JOY_BUTTON_DPAD_RIGHT:
			return &"ui_right"
		JOY_BUTTON_DPAD_UP:
			return &"ui_up"
		JOY_BUTTON_DPAD_DOWN:
			return &"ui_down"
	return &""


# 轻度震动反馈（受 Settings.pad_vibration 开关控制；无手柄时移动端走手机马达）。
static func vibrate(weak := 0.25, strong := 0.0, duration := 0.08) -> void:
	if not Settings.pad_vibration:
		return
	var dev := active_device()
	_last_vibrate = {
		"device": dev,
		"weak": clampf(weak, 0.0, 1.0),
		"strong": clampf(strong, 0.0, 1.0),
		"duration": maxf(duration, 0.01),
	}
	if dev >= 0:
		Input.start_joy_vibration(dev, _last_vibrate["weak"], _last_vibrate["strong"], _last_vibrate["duration"])
	elif OS.has_feature("android") or OS.has_feature("mobile"):
		Input.vibrate_handheld(maxi(10, int(round(float(_last_vibrate["duration"]) * 1000.0))))


static func last_vibrate() -> Dictionary:
	return _last_vibrate


static func clear_last_vibrate() -> void:
	_last_vibrate = {}


# 返回物理按键在指定（或当前）御三家品牌下的显示文本与配色。
static func button_glyph(button: int, target_brand := "") -> Dictionary:
	var b := target_brand if target_brand != "" else _brand
	match button:
		JOY_BUTTON_A: # 物理下
			if b == BRAND_PS:
				return {"label": "×", "shape": "circle", "color": Color("#6CA8FF"), "brand": b}
			if b == BRAND_NINTENDO:
				return {"label": "B", "shape": "circle", "color": Color("#E8EDF2"), "brand": b}
			return {"label": "A", "shape": "circle", "color": Color("#4CD964"), "brand": b}
		JOY_BUTTON_B: # 物理右
			if b == BRAND_PS:
				return {"label": "○", "shape": "circle", "color": Color("#FF6B6B"), "brand": b}
			if b == BRAND_NINTENDO:
				return {"label": "A", "shape": "circle", "color": Color("#E8EDF2"), "brand": b}
			return {"label": "B", "shape": "circle", "color": Color("#FF5252"), "brand": b}
		JOY_BUTTON_X: # 物理左
			if b == BRAND_PS:
				return {"label": "□", "shape": "circle", "color": Color("#E07BE0"), "brand": b}
			if b == BRAND_NINTENDO:
				return {"label": "Y", "shape": "circle", "color": Color("#E8EDF2"), "brand": b}
			return {"label": "X", "shape": "circle", "color": Color("#4DA6FF"), "brand": b}
		JOY_BUTTON_Y: # 物理上
			if b == BRAND_PS:
				return {"label": "△", "shape": "circle", "color": Color("#4CE0B3"), "brand": b}
			if b == BRAND_NINTENDO:
				return {"label": "X", "shape": "circle", "color": Color("#E8EDF2"), "brand": b}
			return {"label": "Y", "shape": "circle", "color": Color("#FFD147"), "brand": b}
		JOY_BUTTON_LEFT_SHOULDER:
			var l1 := "L1" if b == BRAND_PS else ("L" if b == BRAND_NINTENDO else "LB")
			return {"label": l1, "shape": "pill", "color": Color("#C9D1D9"), "brand": b}
		JOY_BUTTON_RIGHT_SHOULDER:
			var r1 := "R1" if b == BRAND_PS else ("R" if b == BRAND_NINTENDO else "RB")
			return {"label": r1, "shape": "pill", "color": Color("#C9D1D9"), "brand": b}
		JOY_BUTTON_BACK:
			var bk := "Share" if b == BRAND_PS else ("-" if b == BRAND_NINTENDO else "View")
			return {"label": bk, "shape": "pill", "color": Color("#C9D1D9"), "brand": b}
		JOY_BUTTON_START:
			var st := "Opt" if b == BRAND_PS else ("+" if b == BRAND_NINTENDO else "Menu")
			return {"label": st, "shape": "pill", "color": Color("#C9D1D9"), "brand": b}
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
			return {"label": "十字键", "shape": "pill", "color": Color("#D9C59B"), "brand": b}
	return {"label": "Btn%d" % button, "shape": "pill", "color": Color("#C9D1D9"), "brand": b}


# 返回某个游戏动作当前对应的按钮枚举（用于动态提示条）。
static func button_for_action(action: StringName) -> int:
	match action:
		&"ui_accept":
			if Settings.pad_accept_button >= 0:
				return Settings.pad_accept_button
			return JOY_BUTTON_B if _layout == LAYOUT_NINTENDO else JOY_BUTTON_A
		&"ui_cancel":
			return JOY_BUTTON_A if _layout == LAYOUT_NINTENDO else JOY_BUTTON_B
		&"pad_hold":
			return JOY_BUTTON_X if _layout == LAYOUT_NINTENDO else JOY_BUTTON_Y
		&"pad_dealer":
			return JOY_BUTTON_Y if _layout == LAYOUT_NINTENDO else JOY_BUTTON_X
		&"pad_prev_bet":
			return JOY_BUTTON_LEFT_SHOULDER
		&"pad_next_bet":
			return JOY_BUTTON_RIGHT_SHOULDER
		&"pad_deck":
			return JOY_BUTTON_BACK
		&"pad_menu":
			return JOY_BUTTON_START
	return -1


# 插拔手柄后重新检测布局并重绑。
static func watch_connection() -> void:
	if not Input.joy_connection_changed.is_connected(_on_joy_changed):
		Input.joy_connection_changed.connect(_on_joy_changed)


static func _on_joy_changed(_device: int, _connected: bool) -> void:
	register()
