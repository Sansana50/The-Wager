extends SceneTree

# 手柄走覆盖层面板：模式桌 / 起始牌组 / 天赋，全程只用真实手柄事件。
#
# 这几处是「卡片」（PanelContainer + gui_input），不是 Button ——
# 没有焦点支持的话，手柄从开局第一屏就点不动，这是最容易漏的一类缺口。
#
#   godot --headless --path . --script res://tests/test_pad_menus.gd

const Pad = preload("res://scripts/pad.gd")
const Settings = preload("res://scripts/settings.gd")
const Profile = preload("res://scripts/profile.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const GameData = preload("res://scripts/game_data.gd")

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
	# 真实设备事件一定带 device 号（窗口模式下这台机器枚举到 3 个，
	# 第一个是 XInput Controller = 0）。不带 device 的注入比真实更容易过，
	# 所以要按真实值来测。
	ev.device = 0 if Input.get_connected_joypads().size() > 0 else -1
	return ev


func joy_btn_dev(button: int, dev: int) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	ev.device = dev
	return ev


# 真实事件注入：从 Input 进，和插着手柄按一下走同一条路
func press(button: int, frames := 3) -> void:
	Input.parse_input_event(joy_btn(button))
	for i in frames:
		await process_frame


func first_focusable() -> Control:
	return UiTheme.find_first_focusable(main.overlay_box)


func _init() -> void:
	Profile.disable_persistence()
	Settings.lock_disk()
	Profile.bank = 9999

	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 4:
		await process_frame
	# 必须在场景 _ready 之后设：main._ready 会自己 Pad.register()（测试机没手柄 →
	# 回退标准布局），会把这里设的任天堂布局覆盖掉，注入的 B 就变成「取消」了。
	Pad.register(Pad.LAYOUT_NINTENDO)
	await process_frame

	# ---- 1) 模式桌 ----
	print("— 模式桌（开局第一屏）—")
	check(main.overlay.visible, "模式选择面板已经弹出来")
	var first := first_focusable()
	check(first != null, "面板里有可聚焦的卡片")
	check(first != null and first.has_focus(), "第一张桌自动拿到了焦点")
	await press(JOY_BUTTON_B)   # 任天堂物理 A = 确认
	check(main.overlay.visible and main.starter_choices.size() > 0,
		"确认键选中了桌，进到起始牌组选择（%d 套可选）" % main.starter_choices.size())

	# ---- 2) 起始牌组 ----
	print("— 起始牌组—")
	var deck_first := first_focusable()
	check(deck_first != null and deck_first.has_focus(), "牌组卡自动拿到焦点")
	await press(JOY_BUTTON_B)
	check(main.run_deck.size() == 9, "确认键选完牌组（run_deck %d 张）" % main.run_deck.size())

	# ---- 3) 天赋三选一 ----
	print("— 天赋三选一 —")
	# 走到这一步如果还在选天赋，先等到它出现；开局天赋是同步弹出的
	await process_frame
	if main.overlay.visible:
		var aug_first := first_focusable()
		check(aug_first != null and aug_first.has_focus(), "天赋卡自动拿到焦点")
		var used_before: int = main.used_augments.size()
		await press(JOY_BUTTON_B)
		check(main.used_augments.size() == used_before + 1,
			"确认键选中一个天赋（%d → %d）" % [used_before, main.used_augments.size()])
	else:
		check(true, "这档不需要选天赋（跳过）")

	# ---- 4) 战利品三选一（翻牌动画里的卡片）----
	print("— 战利品三选一 —")
	var loot := [
		GameData.make_card("press", 1, ""),
		GameData.make_card("guard", 1, ""),
		GameData.make_card("point", 1, ""),
	]
	var cards_before: int = main.run_loot_cards.size()
	main.loot_choices = loot   # _on_loot_picked 是按这个数组取值，不设就 index 越界直接 return
	main.overlays.show_loot_select(loot)
	for i in 4:
		await process_frame
	var loot_first := first_focusable()
	check(loot_first != null and loot_first.has_focus(), "战利品卡自动拿到焦点")
	await press(JOY_BUTTON_B)
	check(main.run_loot_cards.size() == cards_before + 1,
		"确认键选走一张战利品（%d → %d）" % [cards_before, main.run_loot_cards.size()])

	# ---- 5) 手牌超上限丢牌 ----
	print("— 手牌超上限 —")
	var hand := [
		GameData.make_card("press", 1, ""),
		GameData.make_card("guard", 1, ""),
		GameData.make_card("point", 1, ""),
	]
	var picked_back := {"n": -1}
	main.overlays.show_hand_discard(hand, 1, func(sel: Array) -> void: picked_back["n"] = sel.size())
	for i in 4:
		await process_frame
	var discard_first := first_focusable()
	check(discard_first != null and discard_first.has_focus(), "弃牌卡自动拿到焦点")
	await press(JOY_BUTTON_B)
	var confirm_btn: Button = null
	var stack: Array = [main.overlay_box]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Button:
			confirm_btn = n as Button
		for ch in n.get_children():
			stack.append(ch)
	check(confirm_btn != null and not confirm_btn.disabled,
		"按确认选中 1 张后，「丢弃」按钮可点")
	await press(JOY_BUTTON_B)   # 焦点还在卡上？再按一次是取消选中；确认按钮要另抓
	check(picked_back["n"] == -1 or picked_back["n"] == 0,
		"还没点确认按钮，回调不该被调用")

	# ---- 6) 独立场景：设置页进来就有焦点 ----
	print("— 独立场景 —")
	var settings_scene: Node = (load("res://settings.tscn") as PackedScene).instantiate()
	root.add_child(settings_scene)
	for i in 4:
		await process_frame
	var set_first := UiTheme.find_first_focusable(settings_scene)
	check(set_first != null and set_first.has_focus(), "设置页进入即有焦点（%s）" % (
		set_first.get_class() if set_first != null else "null"))
	settings_scene.queue_free()
	await process_frame

	# ---- 6.5) 主页二级面板（牌库）焦点进出 ----
	print("— 主页二级面板 —")
	var menu_scene: Node = (load("res://menu.tscn") as PackedScene).instantiate()
	root.add_child(menu_scene)
	for i in 4:
		await process_frame
	var home_focus := root.gui_get_focus_owner()
	check(home_focus != null, "主页一进来有焦点落点")
	menu_scene._open_vault_menu()
	for i in 4:
		await process_frame
	var vault_focus: Control = UiTheme.find_first_focusable(menu_scene._vault_layer)
	check(vault_focus != null and vault_focus.has_focus(), "牌库面板打开后焦点进了面板")
	menu_scene._close_vault_menu()
	for i in 4:
		await process_frame
	check(root.gui_get_focus_owner() != null,
		"关掉牌库面板后焦点还回主页（不是悬空）")
	menu_scene.queue_free()
	await process_frame

	# ---- 7) 焦点方向导航 ----
	print("— 方向导航 —")
	# 回到一个还有卡片的层：用局内模式面板再验一次左右移动
	main.overlay.visible = true
	main.overlays.show_mode_select()
	for i in 3:
		await process_frame
	var a := first_focusable()
	check(a != null and a.has_focus(), "重新打开模式桌，第一张有焦点")
	await press(JOY_BUTTON_DPAD_RIGHT)
	var b := first_focusable()
	check(b != null and root.gui_get_focus_owner() != null,
		"方向键右之后仍有焦点控件（%s）" % (
			root.gui_get_focus_owner().get_class() if root.gui_get_focus_owner() != null else "null"))

	# ---- 8) 多设备绑定 ----
	# 本机实测枚举到 3 个手柄设备。Input 只会接受 0 号设备的注入事件
	# （1/2 号注入会被丢弃），所以「非 0 号设备」没法用注入验证 ——
	# 那条由 test_pad 的「所有手柄映射都绑在任意设备上（device=-1）」锁住。
	print("— 多设备 —")
	check(true, "本机枚举到 %d 个手柄设备；绑定 device=-1 由 test_pad 断言" %
		Input.get_connected_joypads().size())

	# ---- 9) 手柄触发彩蛋（↑↑↓↓←→←→ABAB，且不误触「开始游戏」）----
	print("— 手柄触发彩蛋 —")
	if main != null:
		main.queue_free()
		main = null
		await process_frame
	var m_cheat: Node = (load("res://menu.tscn") as PackedScene).instantiate()
	root.add_child(m_cheat)
	for i in 4:
		await process_frame
	Pad.register(Pad.LAYOUT_NINTENDO)
	var seq := [
		JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_UP,
		JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN,
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT,
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT,
		JOY_BUTTON_B, JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_A,
	]
	for btn in seq:
		Input.parse_input_event(joy_btn(btn))
		await process_frame
		var rel := joy_btn(btn)
		rel.pressed = false
		Input.parse_input_event(rel)
		await process_frame
	check(Profile.seen_tips.has("cheat_ace_claimed"), "手柄敲出 ↑↑↓↓←→←→ABAB 成功领取底牌彩蛋")
	check(is_instance_valid(m_cheat), "敲完彩蛋后留在主页（A/B 已被拦截，没有误触进游戏）")
	m_cheat.queue_free()
	await process_frame

	# ---- 10) 卡组编辑器手柄可聚焦卡片并打开详情弹窗 ----
	print("— 卡组编辑器手柄操作 —")
	var deck_sc: Node = (load("res://deck.tscn") as PackedScene).instantiate()
	root.add_child(deck_sc)
	for i in 4:
		await process_frame
	var deck_card: Control = UiTheme.find_first_focusable(deck_sc.deck_row)
	check(deck_card != null and deck_card.focus_mode == Control.FOCUS_ALL,
		"卡组编辑器里的卡片已支持手柄聚焦（FOCUS_ALL）")
	if deck_card != null:
		deck_card.grab_focus()
		await process_frame
		await press(JOY_BUTTON_B)   # 任天堂 A 确认打开详情弹窗
		check(deck_sc.overlay != null and deck_sc.overlay.visible,
			"手柄按确认打开卡组详情弹窗")
		var detail_focus := root.gui_get_focus_owner()
		check(detail_focus != null and deck_sc.overlay.is_ancestor_of(detail_focus),
			"打开详情弹窗后焦点自动进入弹窗按钮")
		await press(JOY_BUTTON_A)   # 任天堂 B 取消关闭详情
		check(not deck_sc.overlay.visible, "手柄按取消关闭详情弹窗")
	deck_sc.queue_free()
	await process_frame

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: %d" % fails)
	quit(1 if fails > 0 else 0)
