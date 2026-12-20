extends SceneTree

# 手柄适配回归测试（任天堂布局）。
#
# 映射约定：Godot 的 JOY_BUTTON_* 按 Xbox 物理位置命名
#   A=下、B=右、X=左、Y=上
# 任天堂手柄物理 A=右、B=下、X=上、Y=左，所以：
#   确认 = JOY_BUTTON_B（右）、取消 = JOY_BUTTON_A（下）、
#   收手 = JOY_BUTTON_X（左）、翻看庄家 = JOY_BUTTON_Y（上）。
#
#   godot --headless --path . --script res://tests/test_pad.gd

const Pad = preload("res://scripts/pad.gd")
const Settings = preload("res://scripts/settings.gd")
const Profile = preload("res://scripts/profile.gd")

var fails := 0
var main = null


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func joy_btn(button: int) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	return ev


func joy_axis(axis: int, v: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = v
	return ev


func action_has_joy_button(action: StringName, button: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == button:
			return true
	return false


func hand_uids() -> Array:
	var out: Array = []
	for c in main.combat.player.hand:
		out.append(str(c.get("uid", "")))
	return out


# 打牌是异步的（骰子动画期间 input_locked），测试里手动放行
func pad(action: StringName) -> void:
	main.input_locked = false
	main._pad_action(action)


func _init() -> void:
	Profile.disable_persistence()
	Settings.lock_disk()
	var scene: PackedScene = load("res://main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	await self.process_frame
	await self.process_frame

	# 测试环境可能没有手柄（自动检测会回退标准布局），显式按任天堂布局验证
	Pad.register(Pad.LAYOUT_NINTENDO)

	# ---- 1) 映射注册 ----
	print("— 任天堂布局映射 —")
	check(Pad.layout() == Pad.LAYOUT_NINTENDO, "默认布局是任天堂")
	check(action_has_joy_button(&"ui_accept", JOY_BUTTON_B), "确认 = JOY_BUTTON_B（物理 A/右）")
	check(action_has_joy_button(&"ui_cancel", JOY_BUTTON_A), "取消 = JOY_BUTTON_A（物理 B/下）")
	check(action_has_joy_button(&"pad_hold", JOY_BUTTON_X), "收手 = JOY_BUTTON_X（物理 Y/左）")
	check(action_has_joy_button(&"pad_dealer", JOY_BUTTON_Y), "翻看庄家 = JOY_BUTTON_Y（物理 X/上）")
	check(action_has_joy_button(&"ui_left", JOY_BUTTON_DPAD_LEFT), "十字键左 = ui_left")
	check(action_has_joy_button(&"ui_right", JOY_BUTTON_DPAD_RIGHT), "十字键右 = ui_right")
	check(action_has_joy_button(&"pad_next_bet", JOY_BUTTON_RIGHT_SHOULDER), "右肩键 = 下一档押注")

	# 每个手柄事件都必须绑到 device = -1（任意设备）。
	# InputEventJoypadButton.new() 的 device 默认是 0 —— 只绑 0 号的话，
	# 一台机器上有多个手柄设备时（本机实测 3 个：XInput + 两个 XBOX 360 兼容层），
	# 玩家的物理手柄一旦落在 1/2 号，所有按键都匹配不上，症状就是「手柄完全没反应」。
	var bad_dev: Array[String] = []
	for a in [&"ui_accept", &"ui_cancel", &"ui_left", &"ui_right", &"ui_up", &"ui_down",
			&"pad_hold", &"pad_dealer", &"pad_prev_bet", &"pad_next_bet", &"pad_deck", &"pad_menu"]:
		for ev in InputMap.action_get_events(a):
			if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).device != -1:
				bad_dev.append("%s→device %d" % [a, (ev as InputEventJoypadButton).device])
			if ev is InputEventJoypadMotion and (ev as InputEventJoypadMotion).device != -1:
				bad_dev.append("%s→轴 device %d" % [a, (ev as InputEventJoypadMotion).device])
	check(bad_dev.is_empty(), "所有手柄映射都绑在任意设备上（%s）" % str(bad_dev))

	# ---- 2) 事件解析 ----
	print("— 事件解析 —")
	check(Pad.handle_event(joy_btn(JOY_BUTTON_B)) == &"ui_accept", "B 按下 → ui_accept")
	check(Pad.handle_event(joy_btn(JOY_BUTTON_A)) == &"ui_cancel", "A 按下 → ui_cancel")
	check(Pad.handle_event(joy_btn(JOY_BUTTON_X)) == &"pad_hold", "X 按下 → 收手")
	check(Pad.handle_event(joy_btn(JOY_BUTTON_Y)) == &"pad_dealer", "Y 按下 → 翻看庄家")
	check(Pad.handle_event(joy_btn(JOY_BUTTON_DPAD_UP)) == &"ui_up", "十字上 → ui_up")
	check(Pad.handle_event(joy_btn(JOY_BUTTON_LEFT_SHOULDER)) == &"pad_prev_bet", "左肩键 → 上一档")
	check(Pad.handle_event(joy_btn(JOY_BUTTON_BACK)) == &"pad_deck", "BACK（View）→ 战况面板")
	check(Pad.handle_event(joy_btn(JOY_BUTTON_START)) == &"pad_menu", "START（Menu/Options/+）→ 设置面板")
	check(not action_has_joy_button(&"ui_accept", JOY_BUTTON_START), "START 不再误绑到 ui_accept")
	check(Pad.handle_event(joy_btn(JOY_BUTTON_GUIDE)) == &"", "未映射键 → 空")
	var released := joy_btn(JOY_BUTTON_B)
	released.pressed = false
	check(Pad.handle_event(released) == &"", "松开不触发")
	var first_axis := Pad.handle_event(joy_axis(JOY_AXIS_LEFT_X, 1.0))
	check(first_axis == &"ui_right", "左摇杆右推 → ui_right")
	var second_axis := Pad.handle_event(joy_axis(JOY_AXIS_LEFT_X, 1.0))
	check(second_axis == &"", "摇杆节流：连推不重复触发")

	# ---- 3) 战斗内操作 ----
	print("— 战斗内操作 —")
	main._on_mode_picked("normal")
	await self.process_frame
	if main.starter_choices.size() > 0:
		main._on_deck_selected(0)
	main._on_augment_clicked("iron_grip")
	await self.process_frame
	await self.process_frame
	main.input_locked = false
	check(main.combat != null, "进入战斗")
	# 测试里别让骰子爆掉，否则回合结束、后续按键全被战斗状态挡住
	main.combat.player.bust_immune = 99

	main._pad_hand = -1
	pad(&"ui_right")
	check(main._pad_hand == 0, "方向键右：选中第 1 张")
	pad(&"ui_right")
	check(main._pad_hand == 1, "再按右：第 2 张")

	var before_uids := hand_uids()
	var pick_uid: String = str(before_uids[main._pad_hand])
	pad(&"ui_accept")
	check(main._pad_pending == main._pad_hand, "第一次确认：只选中预览，不出牌")
	check(hand_uids().size() == before_uids.size(), "第一次确认手牌不变")
	pad(&"ui_accept")
	check(not hand_uids().has(pick_uid), "第二次确认：打出该牌（uid 离开手牌）")
	await self.create_timer(1.2).timeout
	main._pad_pending = -1

	main.input_locked = false
	main._pad_hand = 0
	main._pad_pending = 0
	var bet_before: int = main.selected_bet
	pad(&"ui_down")
	check(main.selected_bet == mini(3, bet_before + 1), "十字下：押注档位 +1（往下选高筹码）")
	check(main._pad_hand == 0 and main._pad_pending == 0, "换档后保留当前选卡与待出牌状态")
	pad(&"ui_up")
	check(main.selected_bet == bet_before, "十字上：押注档位 -1（往上选低筹码）")
	check(main._pad_hand == 0 and main._pad_pending == 0, "再换档仍保留选卡与待出牌状态")

	main._pad_pending = 2
	pad(&"ui_cancel")
	check(main._pad_pending == -1, "取消键清掉选中")

	if main.combat != null and main.combat.player_turn_active \
			and main.combat.player.hand.size() > 0:
		main._pad_hand = 0
		pad(&"ui_accept")
		var pend: int = main._pad_pending
		pad(&"ui_cancel")
		check(pend == 0 and main._pad_pending == -1, "选中后取消：预览消失、不出牌")

	# ---- 3.5) BACK 键看战况 ----
	print("— 战况面板 —")
	main.input_locked = false
	main._pad_action(&"pad_deck")
	await self.process_frame
	check(main.overlay.visible, "BACK 键打开战况面板（战斗里按钮点不到，得留个入口）")
	main._close_run_deck()
	await self.process_frame
	check(not main.overlay.visible, "关闭后遮罩收起")

	# ---- 4) 真实输入事件路径（_input → Pad.handle_event → _pad_action）----
	print("— 真实事件注入 —")
	main.input_locked = false
	root.gui_release_focus()
	main._pad_hand = -1
	main._pad_pending = -1
	Input.parse_input_event(joy_btn(JOY_BUTTON_DPAD_RIGHT))
	await self.process_frame
	await self.process_frame
	check(main._pad_hand == 0, "真实事件：十字右到达 _input，选中第 1 张")
	main._pad_hand = 0
	main._pad_pending = -1
	Input.parse_input_event(joy_btn(JOY_BUTTON_B))
	await self.process_frame
	await self.process_frame
	check(main._pad_pending == 0, "真实事件：B（任天堂确认）第一下只选中预览")
	main._pad_pending = -1

	# ---- 5) 自定义确认键 ----
	# 有些手柄的 A（button 0）根本不产生事件。玩家可以把实测有反应的键
	# 设成确认 —— 那个键常常正好是取消键，所以判定必须让它优先。
	print("— 自定义确认键 —")
	Settings.pad_accept_button = JOY_BUTTON_B   # 假设玩家只有 B 有反应
	Pad.register(Pad.LAYOUT_STANDARD)            # 标准布局下 B 本来是「取消」
	check(Pad.handle_event(joy_btn(JOY_BUTTON_B)) == &"ui_accept",
		"自定义键优先判为确认（不再是取消）")
	check(action_has_joy_button(&"ui_accept", JOY_BUTTON_B),
		"自定义键也写进了 ui_accept 的 InputMap")
	# 真事件路径：标准布局 + 自定义确认 = B，按 B 应该选中模式桌
	var keep_mode: String = Profile.mode
	Profile.mode = "zzz"
	main.overlays.show_mode_select()
	await self.process_frame
	await self.process_frame
	var ev_b := joy_btn(JOY_BUTTON_B)
	ev_b.device = 0 if Input.get_connected_joypads().size() > 0 else -1
	Input.parse_input_event(ev_b)
	await self.process_frame
	await self.process_frame
	await self.process_frame
	check(Profile.mode != "zzz", "按自定义键真的能选桌（mode=%s）" % Profile.mode)
	# 还原，别影响别的测试
	Settings.pad_accept_button = -1
	Profile.mode = keep_mode
	Pad.register(Pad.LAYOUT_NINTENDO)

	# ---- 6) 御三家识别与键位解耦 ----
	print("— 御三家识别与键位 —")
	check(Pad.identify_brand_from("Xbox Wireless Controller", 0x045e, "") == Pad.BRAND_XBOX,
		"识别 Xbox (VID 045e)")
	check(Pad.identify_brand_from("DualSense Wireless Controller", 0x054c, "") == Pad.BRAND_PS,
		"识别 PlayStation (VID 054c)")
	check(Pad.identify_brand_from("Generic Pad", 0, "030000004c050000c405000000000000") == Pad.BRAND_PS,
		"通过 SDL GUID 识别 PlayStation")
	check(Pad.identify_brand_from("Wireless Controller", 0, "") == Pad.BRAND_PS,
		"通过 Wireless Controller 名称识别 PlayStation")
	check(Pad.identify_brand_from("Pro Controller", 0x057e, "") == Pad.BRAND_NINTENDO,
		"识别 Nintendo Switch (VID 057e)")

	# PS 默认：图标为 PS，布局为标准（× 下确认，○ 右取消）
	Settings.pad_glyph = "auto"
	Settings.pad_layout = "auto"
	Pad.register("", Pad.BRAND_PS)
	check(Pad.brand() == Pad.BRAND_PS and Pad.layout() == Pad.LAYOUT_STANDARD,
		"PS 默认现代标准布局（×下=确认，○右=取消）")
	check(action_has_joy_button(&"ui_accept", JOY_BUTTON_A) and action_has_joy_button(&"ui_cancel", JOY_BUTTON_B),
		"PS 现代标准：ui_accept=A(×), ui_cancel=B(○)")
	check(Pad.button_glyph(JOY_BUTTON_A)["label"] == "×" and Pad.button_glyph(JOY_BUTTON_B)["label"] == "○",
		"PS 徽章符号为 × / ○")

	# PS 日版 ○ 确认：图标仍为 PS，布局切为 nintendo（○ 右确认）
	Settings.pad_layout = Pad.LAYOUT_NINTENDO
	Pad.register("", Pad.BRAND_PS)
	check(Pad.brand() == Pad.BRAND_PS and Pad.layout() == Pad.LAYOUT_NINTENDO,
		"PS 可独立切换为右键（○）确认且保留 PS 图标")
	check(action_has_joy_button(&"ui_accept", JOY_BUTTON_B),
		"PS 日版布局：ui_accept=B(○)")
	Settings.pad_layout = "auto"

	# ---- 7) 输入模式切换与提示条显隐 ----
	print("— 输入模式与提示条 —")
	var key_ev := InputEventKey.new()
	key_ev.keycode = KEY_ESCAPE
	key_ev.pressed = true
	Pad.observe_input(key_ev)
	check(not Pad.is_pad_mode(), "键盘事件切回鼠键模式（提示条隐藏）")
	Pad.observe_input(joy_btn(JOY_BUTTON_A))
	check(Pad.is_pad_mode(), "手柄事件切为手柄模式（提示条显示）")

	# ---- 8) 震动开关 ----
	print("— 手柄震动 —")
	Pad.clear_last_vibrate()
	Settings.pad_vibration = false
	Pad.vibrate(0.5, 0.5, 0.1)
	check(Pad.last_vibrate().is_empty(), "关闭震动开关时不触发震动")
	Settings.pad_vibration = true
	Pad.vibrate(0.4, 0.3, 0.12)
	check(not Pad.last_vibrate().is_empty() and is_equal_approx(float(Pad.last_vibrate()["weak"]), 0.4),
		"开启震动开关时记录震动参数")

	# ---- 9) 战斗内 START 打开/关闭设置面板 ----
	print("— START 键打开设置 —")
	main.overlay.visible = false
	main.input_locked = false
	Input.parse_input_event(joy_btn(JOY_BUTTON_START))
	await self.process_frame
	await self.process_frame
	check(main.settings_panel != null and is_instance_valid(main.settings_panel),
		"战斗中按 START 打开设置面板")
	if main.settings_panel != null and is_instance_valid(main.settings_panel):
		Input.parse_input_event(joy_btn(JOY_BUTTON_START))
		await self.process_frame
		await self.process_frame
		check(main.settings_panel == null or not is_instance_valid(main.settings_panel),
			"再按 START 关闭设置面板")

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: %d" % fails)
	quit(1 if fails > 0 else 0)
