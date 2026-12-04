extends SceneTree

# 触屏：点庄家牌翻看 / 再点同一张收起。
#
#   godot --headless --path . --script res://tests/test_touch_dealer.gd
#
# README 一直写着这条行为，但代码里从来没有实现过（_update_dealer_hover 只在
# 鼠标位置变化时翻面，触屏点第二次不会收起）。这里把它锁住。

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


func tap(at: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = at
	main._unhandled_input(ev)


func _init() -> void:
	Profile.disable_persistence()
	Settings.lock_disk()
	Settings.hover_preview = true
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 4:
		await process_frame

	main._on_mode_picked("normal")
	await process_frame
	if main.starter_choices.size() > 0:
		main._on_deck_selected(0)
		await process_frame
	if main.combat == null:
		main._on_augment_clicked("iron_grip")
		await process_frame
	check(main.combat != null, "进了战斗")
	main._touch_mode = true
	main.input_locked = false

	check(main.dealer_slots.size() > 0, "庄家手牌有 %d 张" % main.dealer_slots.size())
	if main.dealer_slots.is_empty():
		quit(1)
		return

	var slot: Control = main.dealer_slots[0]["slot"]
	var center := slot.get_global_rect().get_center()
	var back: Control = main.dealer_slots[0]["back"]
	var front: Control = main.dealer_slots[0]["front"]

	check(back.visible and not front.visible, "初始是背面朝上")
	tap(center)
	await create_timer(0.3).timeout
	check(front.visible and not back.visible, "点一下：翻开正面")
	check(main._dealer_hover == 0, "记录着「第 1 张是翻开的」")

	tap(center)
	await create_timer(0.3).timeout
	check(back.visible and not front.visible, "再点同一张：收起")
	check(main._dealer_hover == -1, "收起后没有翻开的牌")

	# 点空白不该翻牌
	tap(Vector2(5, 5))
	await create_timer(0.2).timeout
	check(not front.visible, "点空白不会把牌翻开")

	# 换一张翻：先翻第 1 张，再点第 2 张，第 1 张应该自己收回去
	if main.dealer_slots.size() > 1:
		tap(center)
		await create_timer(0.3).timeout
		var slot2: Control = main.dealer_slots[1]["slot"]
		tap(slot2.get_global_rect().get_center())
		await create_timer(0.3).timeout
		check(not front.visible, "点第 2 张时，第 1 张自动收起")
		var f2: Control = main.dealer_slots[1]["front"]
		check(f2.visible, "第 2 张翻开")
		check(main._dealer_hover == 1, "记录着「第 2 张是翻开的」")

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: ", fails)
	quit(1 if fails > 0 else 0)
