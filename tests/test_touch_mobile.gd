extends SceneTree

# 触屏与安卓移动端优化测试：
#   1) 安全区换算（刘海/挖孔/手势条）
#   2) 触控热区放大（>= 44px）
#   3) CardView 列表滑动防误触（拖动 > 14px 不触发点击，轻点松开触发）
#   4) 战斗手牌上滑直接出牌（>= 55px 打出，< 55px 取消归位）
#   5) 主页安卓系统返回键（NOTIFICATION_WM_GO_BACK_REQUEST → 退出确认弹窗）
#
#   godot --headless --path . --script res://tests/test_touch_mobile.gd

const TouchHelper = preload("res://scripts/touch_helper.gd")
const CardView = preload("res://scripts/card_view.gd")
const GameData = preload("res://scripts/game_data.gd")
const Settings = preload("res://scripts/settings.gd")
const Profile = preload("res://scripts/profile.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func mb_ev(pos: Vector2, pressed: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	e.global_position = pos
	return e


func mm_ev(pos: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	return e


func _init() -> void:
	Profile.disable_persistence()
	Settings.lock_disk()
	TouchHelper.set_force_touch(true)

	# ---- 1) 安全区计算 ----
	print("— 1. 安全区换算 —")
	var sm := TouchHelper.safe_margins(null, Rect2i(80, 20, 2240, 1020), Vector2i(2400, 1080))
	check(sm["left"] == 80 and sm["right"] == 80 and sm["top"] == 20 and sm["bottom"] == 40,
		"刘海/手势条安全区换算正确（%s）" % str(sm))

	# ---- 2) 热区放大 ----
	print("— 2. 触控热区放大 —")
	var box := VBoxContainer.new()
	var small_btn := Button.new()
	small_btn.custom_minimum_size = Vector2(100, 32)
	box.add_child(small_btn)
	TouchHelper.enlarge_touch_targets(box)
	check(small_btn.custom_minimum_size.y >= TouchHelper.MIN_TOUCH_HEIGHT,
		"过小按钮高度自动放大至 >= 44px（实际 %.0f）" % small_btn.custom_minimum_size.y)
	box.queue_free()

	# ---- 3) 列表滑动防误触 ----
	print("— 3. CardView 列表滑动防误触 —")
	var host := Control.new()
	root.add_child(host)
	var clicks := {"n": 0}
	var cv := CardView.new(host)
	var card_w := cv.make_card(GameData.make_card("press", 1, ""), func() -> void: clicks["n"] += 1)
	host.add_child(card_w)
	await process_frame
	check(card_w.mouse_filter == Control.MOUSE_FILTER_PASS, "触屏模式下卡片 mouse_filter=PASS（不挡 ScrollContainer 滑动）")

	# 模拟手指滑动（移动 40px 后松手）
	card_w.gui_input.emit(mb_ev(Vector2(50, 50), true))
	card_w.gui_input.emit(mm_ev(Vector2(50, 90)))
	card_w.gui_input.emit(mb_ev(Vector2(50, 90), false))
	await process_frame
	check(clicks["n"] == 0, "手指滑动列表（位移 40px）不误触点击")

	# 模拟手指轻点（位移 3px 后松手）
	card_w.gui_input.emit(mb_ev(Vector2(50, 50), true))
	card_w.gui_input.emit(mm_ev(Vector2(52, 52)))
	card_w.gui_input.emit(mb_ev(Vector2(52, 52), false))
	await process_frame
	check(clicks["n"] == 1, "手指原地轻点松开正常触发点击")
	host.queue_free()
	await process_frame

	# ---- 4) 主页安卓返回键确认弹窗 ----
	print("— 4. 安卓返回键退出确认 —")
	var menu := (load("res://menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await process_frame
	await process_frame
	for ch in menu.get_children():
		if ch is TouchHelper.MobileWatcher:
			ch.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			break
	await process_frame
	check(menu.get_node_or_null("ExitConfirmLayer") != null,
		"主页收到系统返回键时弹出退出确认框")
	menu.queue_free()
	await process_frame

	# ---- 5) 战斗手牌上滑出牌手势 ----
	print("— 5. 战斗手牌上滑出牌 —")
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._on_mode_picked("normal")
	await process_frame
	if main.starter_choices.size() > 0:
		main._on_deck_selected(0)
	main._on_augment_clicked("iron_grip")
	await process_frame
	await process_frame
	main.input_locked = false
	main.combat.player.bust_immune = 99
	await process_frame
	await process_frame

	var n_before: int = main.combat.player.hand.size()
	var c_rect: Rect2 = main.hand_ui.hand_slot_rect(0)
	var start_pos := c_rect.get_center()

	# 上滑不够阈值（-25px）：取消归位，不出牌
	main._input(mb_ev(start_pos, true))
	main._input(mm_ev(start_pos + Vector2(0, -25)))
	main._input(mb_ev(start_pos + Vector2(0, -25), false))
	await process_frame
	check(main.combat.player.hand.size() == n_before,
		"上滑距离不够阈值（-25px）时松手取消，不出牌")

	# 上滑超过阈值（-80px）：直接打出该牌
	main._input(mb_ev(start_pos, true))
	main._input(mm_ev(start_pos + Vector2(0, -80)))
	main._input(mb_ev(start_pos + Vector2(0, -80), false))
	await process_frame
	check(main.combat.player.hand.size() == n_before - 1,
		"上滑超过阈值（-80px）松手直接打出该牌（%d → %d）" % [n_before, main.combat.player.hand.size()])

	main.queue_free()
	await process_frame
	TouchHelper.clear_force_touch()

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: %d" % fails)
	quit(1 if fails > 0 else 0)
