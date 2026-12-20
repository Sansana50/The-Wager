extends SceneTree

# 端到端手柄实机模拟测试：全程只用真实手柄输入事件，完整打完一整把。
# 过程轮流切换 PlayStation / Nintendo Switch / Xbox 御三家布局：
#   1) PlayStation (×下确认 / ○右取消)：选模式桌 → 选起始牌组 → 选天赋 → 第1场战斗打牌/押注/收手
#   2) Nintendo Switch (A右确认 / B下取消)：战利品三选一 + 后续战斗
#   3) Xbox (A下确认 / B右取消)：最终战斗 + 撤离点「收手离场」完成整把结算
#
#   godot --headless --path . --script res://tests/test_pad_full_run.gd

const Pad = preload("res://scripts/pad.gd")
const Settings = preload("res://scripts/settings.gd")
const Profile = preload("res://scripts/profile.gd")

var fails := 0
var main = null
var _bank_before := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func joy_btn(button: int, is_pressed := true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = is_pressed
	ev.device = 0 if Input.get_connected_joypads().size() > 0 else -1
	return ev


func joy_axis(axis: int, v: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = v
	ev.device = 0 if Input.get_connected_joypads().size() > 0 else -1
	return ev


func press(button: int, frames := 3) -> void:
	Input.parse_input_event(joy_btn(button, true))
	await process_frame
	Input.parse_input_event(joy_btn(button, false))
	for i in frames:
		await process_frame


func push_axis(axis: int, v: float, frames := 3) -> void:
	Input.parse_input_event(joy_axis(axis, v))
	await process_frame
	Input.parse_input_event(joy_axis(axis, 0.0))
	for i in frames:
		await process_frame


func accept_btn() -> int:
	return Pad.button_for_action(&"ui_accept")


func cancel_btn() -> int:
	return Pad.button_for_action(&"ui_cancel")


func hold_btn() -> int:
	return Pad.button_for_action(&"pad_hold")


func dealer_btn() -> int:
	return Pad.button_for_action(&"pad_dealer")


func wait_until_idle(max_frames := 180) -> void:
	for i in max_frames:
		await process_frame
		if main == null or not is_instance_valid(main):
			return
		if main.overlay != null and main.overlay.visible:
			return
		if main.combat != null and not main.combat.finished \
				and main.combat.player_turn_active and not main.input_locked:
			return


func play_current_battle(tag: String) -> void:
	# 模拟打完一整场战斗：利用手柄选牌、切押注、翻庄家、出牌、收手
	main.combat.player.bust_immune = 99
	var safety_turns := 0
	var tested_extra := false
	while main.combat != null and not main.combat.finished and not main.overlay.visible and safety_turns < 18:
		await wait_until_idle()
		if main.combat == null or main.combat.finished or main.overlay.visible:
			break
		safety_turns += 1

		if not tested_extra:
			tested_extra = true
			# 翻看庄家牌 & 切押注档位 & 开关战况面板
			await press(dealer_btn(), 2)
			await press(JOY_BUTTON_RIGHT_SHOULDER, 2)
			await press(JOY_BUTTON_LEFT_SHOULDER, 2)
			await press(JOY_BUTTON_BACK, 3)
			if main.overlay.visible:
				# 战况面板里按确认关闭（按钮焦点在关闭上）
				await press(accept_btn(), 3)

		# 玩家回合：打出手牌（每次用十字键/左摇杆选中第1张，两次确认打出），筹码不够或没牌就收手
		var card_safety := 0
		while main.combat != null and not main.combat.finished \
				and main.combat.player_turn_active and not main.overlay.visible \
				and main.combat.player.hand.size() > 0 and card_safety < 8:
			await wait_until_idle()
			if main.combat == null or main.combat.finished or not main.combat.player_turn_active or main.overlay.visible:
				break
			if main.combat.player.chips < 1 and not main.combat.player.next_free:
				break
			card_safety += 1
			# 第一下：推左摇杆选牌，若还没选中则确认选中预览，再确认打出
			await push_axis(JOY_AXIS_LEFT_X, 1.0, 2)
			await press(accept_btn(), 2)
			if main._pad_pending >= 0:
				await press(accept_btn(), 4)
			await wait_until_idle(120)

		if main.combat != null and not main.combat.finished \
				and main.combat.player_turn_active and not main.overlay.visible:
			# 收手攻击庄家
			await press(hold_btn(), 4)
			await wait_until_idle(150)

	# 战斗刚结束时可能有短暂胜利/败北结算演出，等覆盖层弹出
	for i in 120:
		if main.overlay != null and main.overlay.visible:
			break
		await process_frame

	print("    [%s] 战斗结束（回合数=%d, overlay=%s）" % [
		tag, safety_turns, str(main.overlay.visible)])


func _init() -> void:
	Profile.disable_persistence()
	Settings.lock_disk()
	Settings.speed = "fast"
	Settings.dice = "off"
	Settings.bust_pause = 0.2
	Profile.bank = 1000
	_bank_before = Profile.bank

	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 4:
		await process_frame

	# ---- 阶段 A：PlayStation 手柄开局 ----
	print("— 1. PlayStation 手柄开局（×确认 / ○取消）—")
	Pad.register("", Pad.BRAND_PS)
	check(Pad.brand() == Pad.BRAND_PS and Pad.layout() == Pad.LAYOUT_STANDARD,
		"PS 品牌与现代布局就绪（确认=×）")

	# 模式选择：按 × 选中第 1 张（新手场）
	await press(accept_btn(), 4)
	check(main.starter_choices.size() > 0, "PS × 选中模式桌，进入起始牌组")

	# 起始牌组：右移一下再按 × 选中
	await press(JOY_BUTTON_DPAD_RIGHT, 2)
	await press(accept_btn(), 4)
	check(main.run_deck.size() == 9, "PS × 选中起始牌组（%d 张）" % main.run_deck.size())

	# 天赋三选一（如有）
	await process_frame
	if main.overlay.visible and main.combat == null:
		await press(accept_btn(), 4)
	await wait_until_idle()
	check(main.combat != null, "进入第 1 场战斗")

	# ---- 阶段 B：用 PS 手柄打第 1 场 ----
	print("— 2. 用 PlayStation 手柄打第 1 场战斗 —")
	await play_current_battle("PS-Fight1")
	check(main.overlay.visible or main.fight_index > 0 or (main.combat != null and main.combat.finished),
		"第 1 场战斗成功打完并推进")

	# ---- 阶段 C：热切换到 Nintendo Switch 手柄继续打 ----
	print("— 3. 热切换到 Nintendo Switch 手柄（A右确认 / B下取消）—")
	Pad.register("", Pad.BRAND_NINTENDO)
	check(Pad.brand() == Pad.BRAND_NINTENDO and Pad.layout() == Pad.LAYOUT_NINTENDO,
		"切换为 Switch 布局（确认=右侧 A / JOY_BUTTON_B）")

	var battles := 1
	var extracted := false
	var step_guard := 0
	var idle_frames := 0
	while not extracted and step_guard < 40 and idle_frames < 600:
		if main.overlay != null and main.overlay.visible:
			idle_frames = 0
			step_guard += 1
			# 检查当前面板里是否有「收手离场」按钮（即到了撤离点）
			var found_extract := false
			var found_summary := false
			var stack: Array = [main.overlay_box]
			while not stack.is_empty():
				var n: Node = stack.pop_back()
				if n is Button:
					var bt := (n as Button).text
					if bt.contains("收手离场"):
						found_extract = true
					elif bt.contains("回到主页") or bt.contains("再来一局"):
						found_summary = true
				for ch in n.get_children():
					stack.append(ch)

			if found_summary:
				extracted = true
				break
			if found_extract:
				# 阶段 D：切到 Xbox 手柄在撤离点按下确认完成撤离！
				print("— 4. 到达撤离点，切 Xbox 手柄按 A 撤离 —")
				Pad.register("", Pad.BRAND_XBOX)
				check(Pad.brand() == Pad.BRAND_XBOX and Pad.layout() == Pad.LAYOUT_STANDARD,
					"切换为 Xbox 布局（确认=A / JOY_BUTTON_A）")
				await press(accept_btn(), 5)
				extracted = true
				break
			else:
				# 战利品三选一 / 事件卡 / 天赋 / 超手牌上限：按当前手柄确认键推进
				await press(accept_btn(), 6)
		elif main.combat != null and not main.combat.finished:
			idle_frames = 0
			step_guard += 1
			battles += 1
			await play_current_battle("Switch-Fight%d" % battles)
		else:
			idle_frames += 1
			await process_frame

	for i in 4:
		await process_frame
	check(extracted, "全程纯手柄事件打完一整把并完成撤离（共打 %d 场战斗）" % battles)
	check(Profile.bank >= _bank_before, "银行金币已结算（%d → %d）" % [_bank_before, Profile.bank])
	check(Pad.is_pad_mode(), "全程保持手柄输入模式（底部提示条激活）")

	if main != null:
		main.queue_free()
	await process_frame

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: %d" % fails)
	quit(1 if fails > 0 else 0)
