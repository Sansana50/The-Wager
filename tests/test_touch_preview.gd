extends SceneTree

# 触屏方案 A：点一下选中预览、再点同一张才打出（桌面鼠标悬停行为不变）。
#   godot --headless --path . --script res://tests/test_touch_preview.gd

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


func has_preview() -> bool:
	return "→ ×" in str(main.multiplier_label.text)


func hand_has(uid: int) -> bool:
	for c in main.combat.player.hand:
		if int(c.get("uid", -1)) == uid:
			return true
	return false


func click_event(pos: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = pos
	e.global_position = pos
	return e


func wait_idle() -> void:
	# 打牌动画（骰子）跑完、input_locked 放开
	for _i in 240:
		await self.process_frame
		if main == null or not main.input_locked:
			break


func _init() -> void:
	Profile.disable_persistence()
	Settings.lock_disk()
	var scene: PackedScene = load("res://main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	await self.process_frame
	await self.process_frame

	main._on_mode_picked("normal")
	await self.process_frame
	if main.starter_choices.size() > 0:
		main._on_deck_selected(0)
	main._on_augment_clicked("iron_grip")
	await self.process_frame
	await self.process_frame

	if main.combat == null or main.combat.player.hand.size() < 2:
		print("FAIL 没能进入战斗")
		quit(1)
		return

	main._touch_mode = true
	main.selected_bet = 1
	main._refresh_ui()
	await self.process_frame
	await self.process_frame
	main._preview_forced = false
	var n: int = main.combat.player.hand.size()
	var chips0: int = main.combat.player.chips
	print("== 触屏手牌 %d 张 ==" % n)

	print("== 第一下：选中 + 预览，不打出去 ==")
	main._play_card_at(0)
	await self.process_frame
	check(main._touch_pending == 0, "第一下点牌记下待确认")
	check(has_preview() and main._preview_index == 0, "第一下显示预览")
	check(main.combat.player.chips == chips0, "第一下没有扣筹码")

	print("== 点另一张：切换选中，而不是打出 ==")
	main._play_card_at(1)
	await self.process_frame
	check(main._touch_pending == 1, "点另一张改为选中它")
	check(main._preview_index == 1, "预览跟着切到第二张")
	check(main.combat.player.chips == chips0, "切换选中也没有打出牌")

	print("== 点空白：取消选中 ==")
	main._unhandled_input(click_event(Vector2(10, 10)))
	await self.process_frame
	check(main._touch_pending == -1, "点空白取消选中")
	check(not has_preview(), "取消后预览收起")

	print("== 第二下同一张：真打出去 ==")
	var uid0: int = int(main.combat.player.hand[0].get("uid", -1))
	main._play_card_at(0)
	await self.process_frame
	check(main._touch_pending == 0, "重新第一下仍是选中")
	check(hand_has(uid0), "选中时那张牌还在手里")
	main._play_card_at(0)
	await self.process_frame
	check(not hand_has(uid0), "第二下同一张才打出（那张牌离开手牌）")
	await wait_idle()

	print("== 桌面模式：一下直接打出，行为不变 ==")
	main._touch_mode = false
	main._touch_pending = -1
	main._end_preview()
	# 上一手可能已经打赢这处并打开撤离面板（UI 锁住），强制开一场新战斗再验证桌面路径
	main._start_battle()
	await self.process_frame
	await self.process_frame
	main.input_locked = false
	var m2: int = main.combat.player.hand.size()
	if m2 > 0:
		var uid2: int = int(main.combat.player.hand[0].get("uid", -1))
		main._play_card_at(0)
		await self.process_frame
		await wait_idle()
		check(not hand_has(uid2), "桌面模式一下直接打出（那张牌离开手牌）")

	if fails == 0:
		print("ALL PASS")
	else:
		print("== %d 项失败 ==" % fails)
	quit(0 if fails == 0 else 1)
