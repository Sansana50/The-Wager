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

	print("== 底牌：押注永远成功 ==")
	# 一副只有底牌 + 普通牌的牌组，迫使第一张打出的是普通牌
	var deck := [GameData.make_card("press", 1, ""), GameData.make_card("ace", 3, "")]
	var c := Combat.new()
	c.setup(deck, 200, GameData.OPPONENTS[0])
	check(c.carries_ace(), "牌组里有底牌时 carries_ace() 为真")
	var guard := 0
	var busted := 0
	while not c.finished and guard < 200:
		guard += 1
		if c.player_turn_active:
			if c.player.hand.size() > 0 and c.player.chips >= 1:
				# 每一手都塞一个「必爆」的骰子
				c.forced_bet_roll = 0.0
				c.play_card(0, 1)
				if c.last_bet_busted:
					busted += 1
				c.continue_after_bust()
			else:
				c.end_player_turn()
		else:
			break
	check(busted == 0, "带底牌时 0 次爆牌（实际 %d 次）" % busted)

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
