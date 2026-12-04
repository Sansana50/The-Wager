extends SceneTree

# 秘籍 1 + 彩蛋「底牌」的两条特权。
#
#   godot --headless --path . --script res://tests/test_cheat.gd
#
# 锁的是：主页敲 ↑↑↓↓←→←→ABAB 能得到一张底牌；
# 带底牌押注永远不爆；腐蚀绕开底牌（不会把它降级）。

const Pad = preload("res://scripts/pad.gd")
const Profile = preload("res://scripts/profile.gd")
const Settings = preload("res://scripts/settings.gd")
const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func key_event(code: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	return ev


func _init() -> void:
	Profile.disable_persistence()
	Settings.lock_disk()
	Pad.register()

	print("== 秘籍 1：↑↑↓↓←→←→ABAB ==")
	Profile.collection = []
	var menu: Node = (load("res://menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	for i in 4:
		await process_frame

	var seq := [KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN,
		KEY_LEFT, KEY_RIGHT, KEY_LEFT, KEY_RIGHT,
		KEY_A, KEY_B, KEY_A, KEY_B]
	# 先敲一半，确认不会提前触发
	for i in 6:
		Input.parse_input_event(key_event(seq[i]))
		await process_frame
	check(Profile.collection.is_empty(), "敲到一半不触发")
	for i in range(6, 12):
		Input.parse_input_event(key_event(seq[i]))
		await process_frame
	await process_frame
	check(Profile.collection.size() == 1, "完整序列触发，得到 1 张（实际 %d）" % Profile.collection.size())
	check(not Profile.collection.is_empty()
		and GameData.card_id(Profile.collection[0]) == "ace", "拿到的是「底牌」")

	# 敲错要能重新开始
	Profile.collection = []
	for i in 3:
		Input.parse_input_event(key_event(seq[i]))
		await process_frame
	Input.parse_input_event(key_event(KEY_Z))   # 敲错
	await process_frame
	for i in 12:
		Input.parse_input_event(key_event(seq[i]))
		await process_frame
	await process_frame
	check(Profile.collection.size() == 1, "中途敲错后重敲仍能触发")
	menu.queue_free()
	await process_frame

	print("== 底牌：只有它自己那张 100% 成功 ==")
	# 用户要的是「这张牌押注必定成功」，不是「牌组里带着它整局都不爆」
	var c := Combat.new()
	c.setup([GameData.make_card("ace", 3, ""), GameData.make_card("press", 1, "")],
		200, GameData.OPPONENTS[0])
	var ace_idx := -1
	for i in c.player.hand.size():
		if GameData.card_id(c.player.hand[i]) == "ace":
			ace_idx = i
	check(ace_idx >= 0, "手牌里有底牌（第 %d 张）" % ace_idx)
	if ace_idx >= 0:
		c.forced_bet_roll = 0.0   # 必爆的骰子
		c.play_card(ace_idx, 1)
		check(not c.last_bet_busted, "打底牌那张：必爆的骰子也不爆")
	# 再打一张普通牌：该爆还是要爆
	if c.player_turn_active and c.player.hand.size() > 0:
		c.player.chips = 9
		c.forced_bet_roll = 0.0
		c.play_card(0, 1)
		check(c.last_bet_busted, "打普通牌：照常会爆（底牌不护着别的牌）")

	print("== 底牌：不会被腐蚀 ==")
	var c2 := Combat.new()
	var deck2 := [GameData.make_card("press", 3, ""), GameData.make_card("ace", 3, "")]
	c2.setup(deck2, 200, GameData.OPPONENTS[0])
	# 找到牌组里的底牌，记下它的等级
	var ace_ref: Dictionary = {}
	for zone in [c2.player.hand, c2.player.draw_pile, c2.player.discard_pile]:
		for card in zone:
			if GameData.card_id(card) == "ace":
				ace_ref = card
	var ace_lv_before: int = GameData.card_lv(ace_ref)
	# 腐蚀 20 次，底牌等级不能动（另一张 Lv3 会被一路降下来）
	for i in 20:
		c2._corrode_player()
	check(GameData.card_lv(ace_ref) == ace_lv_before,
		"底牌等级不变（%d → %d）" % [ace_lv_before, GameData.card_lv(ace_ref)])

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: ", fails)
	quit(1 if fails > 0 else 0)
