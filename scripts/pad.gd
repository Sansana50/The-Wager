extends RefCounted

# 手柄适配：默认任天堂布局，可切标准布局。
#
# Godot 的 JOY_BUTTON_* 是按 Xbox 物理位置命名的：
#   A = 下、B = 右、X = 左、Y = 上
# 任天堂手柄的物理位置：
#   A = 右、B = 下、X = 上、Y = 左
# 所以「任天堂布局」下：
#   确认 = JOY_BUTTON_B（右）、取消 = JOY_BUTTON_A（下）、
#   翻看庄家 = JOY_BUTTON_Y（上）、收手 = JOY_BUTTON_X（左）。
#
# 映射进内置 ui_* 之后，所有 Button 的焦点导航自动可用（菜单/卡店/设置/面板），
# 战斗里没有焦点控件时由 main.gd 的 _unhandled_input 处理。

const Settings = preload("res://scripts/settings.gd")

const LAYOUT_NINTENDO := "nintendo"
const LAYOUT_STANDARD := "standard"

# 摇杆推住时的重复节流（毫秒）
const AXIS_REPEAT_MS := 180

# 设备名里带这些词的，按任天堂布局（A=右/B=下/X=上/Y=左）；
# 其余（Xbox 360/Xbox One/DualShock 等）按标准布局（A=下/B=右/X=左/Y=上）。
const NINTENDO_NAMES := ["nintendo", "switch", "joy-con", "joycon", "pro controller"]

static var _registered := false
static var _layout := LAYOUT_STANDARD
static var _last_axis_ms := 0


static func layout() -> String:
	return _layout


static func set_layout(v: String) -> void:
	_layout = v


# 按当前连接的手柄名字判断布局；没有手柄时用标准布局（Xbox 系最常见）。
static func detect_layout() -> String:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return LAYOUT_STANDARD
	var name := Input.get_joy_name(int(pads[0])).to_lower()
	for key in NINTENDO_NAMES:
		if name.contains(str(key)):
			return LAYOUT_NINTENDO
	return LAYOUT_STANDARD


# force_layout 传空串 = 自动检测；测试里可以显式指定。
static func register(force_layout := "") -> void:
	# 优先级：显式指定 > 玩家在设置里手选 > 按设备名自动猜。
	# 设备名常常是 "XInput Controller" 这种，看不出 Xbox 还是 Switch，
	# 猜错时 A/B 会对调 —— 玩家会以为「A 键没反应」。
	if str(force_layout) != "":
		_layout = str(force_layout)
	elif Settings.pad_layout != "auto":
		_layout = Settings.pad_layout
	else:
		_layout = detect_layout()
	_registered = true
	# 自定义动作（不覆盖内置 ui_*）
	for a in [&"pad_hold", &"pad_dealer", &"pad_prev_bet", &"pad_next_bet", &"pad_deck"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a)

	# 重绑前先清掉旧的 joypad 事件：手柄插拔/换布局时不能越绑越多
	for a in [&"ui_accept", &"ui_cancel", &"ui_left", &"ui_right", &"ui_up", &"ui_down",
			&"pad_hold", &"pad_dealer", &"pad_prev_bet", &"pad_next_bet", &"pad_deck"]:
		for ev in InputMap.action_get_events(a):
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				InputMap.action_erase_event(a, ev)

	var accept := JOY_BUTTON_A
	var cancel := JOY_BUTTON_B
	if _layout == LAYOUT_NINTENDO:
		accept = JOY_BUTTON_B   # 物理 A（右）
		cancel = JOY_BUTTON_A   # 物理 B（下）
	_bind(&"ui_accept", accept)
	# START（三横线 / Menu）也当确认：有些手柄的 A 键在特定驱动下不产生
	# 手柄事件（自检里能看到其它键都有、唯独 button 0 没有），留个备用键，
	# 否则那种手柄根本选不了牌。
	_bind(&"ui_accept", JOY_BUTTON_START)
	# 玩家自己实测有反应的那个键（设置里「按一个手柄键设为确认」）。
	# 这是 A 键完全不报告事件时的唯一出路。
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
	# 战斗：收手 = 物理 Y（左）；翻看庄家 = 物理 X（上）
	var hold := JOY_BUTTON_X if _layout == LAYOUT_NINTENDO else JOY_BUTTON_Y
	var dealer := JOY_BUTTON_Y if _layout == LAYOUT_NINTENDO else JOY_BUTTON_X
	_bind(&"pad_hold", hold)
	_bind(&"pad_dealer", dealer)
	# 肩键切押注档位
	_bind(&"pad_prev_bet", JOY_BUTTON_LEFT_SHOULDER)
	_bind(&"pad_next_bet", JOY_BUTTON_RIGHT_SHOULDER)
	# 战况面板：战斗中手柄由 main._input 独占，右上那个「牌组」按钮点不到，
	# 所以给 BACK（View/Select）一个直接入口；面板里的关闭按钮走焦点导航。
	_bind(&"pad_deck", JOY_BUTTON_BACK)


static func _bind(action: StringName, button: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	# device 必须显式设 -1（= 任意设备）。InputEventJoypadButton 新建时 device 是 0，
	# 不设的话这个动作只认「0 号手柄」—— 而一台机器上常有多个手柄设备
	# （本机实测 3 个：XInput Controller + 两个 XBOX 360 兼容层），
	# 玩家的物理手柄一旦落在 1/2 号，所有按键就都匹配不上，表现就是「手柄没反应」。
	ev.device = -1
	if not InputMap.action_has_event(action, ev):
		InputMap.action_add_event(action, ev)


static func _bind_axis(action: StringName, axis: int, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	ev.device = -1   # 同上：摇杆也要对任意设备生效
	if not InputMap.action_has_event(action, ev):
		InputMap.action_add_event(action, ev)


# 把一个未消费的手柄事件翻成动作名；不认识的返回 &""。
# 摇杆用时间戳节流，推住不会一帧一格乱飞。
static func handle_event(event: InputEvent) -> StringName:
	if event is InputEventJoypadButton:
		var b := event as InputEventJoypadButton
		if not b.pressed:
			return &""
		return _action_for_button(b.button_index)
	if event is InputEventJoypadMotion:
		var m := event as InputEventJoypadMotion
		if absf(m.axis_value) < 0.5:
			return &""
		var now := Time.get_ticks_msec()
		if now - _last_axis_ms < AXIS_REPEAT_MS:
			return &""
		_last_axis_ms = now
		if m.axis == JOY_AXIS_LEFT_X:
			return &"ui_left" if m.axis_value < 0.0 else &"ui_right"
		if m.axis == JOY_AXIS_LEFT_Y:
			return &"ui_up" if m.axis_value < 0.0 else &"ui_down"
	return &""


static func _action_for_button(button: int) -> StringName:
	# 玩家自定义的确认键最优先。有些手柄的 button 0（A）根本不产生事件，
	# 玩家只能挑一个实测有反应的键当确认 —— 那个键可能正好也是取消键，
	# 不在这里抢先判定的话，按下去还是会被当成「取消」。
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


# 插拔手柄后重新检测布局并重绑（菜单/战斗场景各连一次即可）。
static func watch_connection() -> void:
	if not Input.joy_connection_changed.is_connected(_on_joy_changed):
		Input.joy_connection_changed.connect(_on_joy_changed)


static func _on_joy_changed(_device: int, _connected: bool) -> void:
	register()
