extends SceneTree

# 随机事件（阶段内插曲）的审计。
#
#   godot --headless --path . --script res://tests/test_events_audit.gd
#
# 锁四件事：事件池的条件过滤、四个事件各自真的生效、事件送的天赋守互斥、
# 以及「插曲只在非最后一场之后出」这条触发规则。

const GameData = preload("res://scripts/game_data.gd")
const Profile = preload("res://scripts/profile.gd")
const Settings = preload("res://scripts/settings.gd")
const Pad = preload("res://scripts/pad.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _init() -> void:
	Profile.disable_persistence()
	Settings.lock_disk()
	Pad.register()

	print("== 事件池 ==")
	check(GameData.EVENTS.size() == 8, "共 8 个事件（实际 %d）" % GameData.EVENTS.size())
	var kinds := {}
	for ev in GameData.EVENTS:
		kinds[str(ev.get("kind", ""))] = true
	for k in ["sell", "gold", "heal", "augment", "loan", "chips", "gamble", "upgrade"]:
		check(kinds.has(k), "有 kind=%s 的事件" % k)

	print("== 战利品为空时不出「陌生人」 ==")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var saw_sell := false
	for i in 300:
		var ev := GameData.pick_event([], rng)
		if str(ev.get("kind", "")) == "sell":
			saw_sell = true
	check(not saw_sell, "300 次抽取里一次都没出 sell 类事件")
	# 有战利品时应该能抽到
	var saw_sell2 := false
	for i in 300:
		var ev2 := GameData.pick_event([GameData.make_card("press", 1, "")], rng)
		if str(ev2.get("kind", "")) == "sell":
			saw_sell2 = true
	check(saw_sell2, "带着战利品时能抽到 sell 类事件")

	print("== 插曲槽位 ==")
	var slots_bad := 0
	for i in 400:
		var slot := GameData.roll_event_slot(rng, 5)
		if slot != -1 and (slot < 1 or slot > 4):
			slots_bad += 1
	check(slots_bad == 0, "roll_event_slot(5) 只会给 -1 或 1..4（越界 %d 次）" % slots_bad)
	var slot1 := GameData.roll_event_slot(rng, 1)
	check(slot1 == -1 or slot1 == 1, "只有 1 场时不会给出「第 2 场之后」这种槽位（%d）" % slot1)

	print("== 四个事件各自生效 ==")
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 4:
		await process_frame

	# gold：加钱
	main.run_loot = 0
	main.run_loot_cards = []
	main.event_pick = {"id": "whisper", "kind": "gold"}
	main._on_event_pick("accept", -1)
	check(main.run_loot == GameData.EVENT_GOLD,
		"gold 事件：+%d 金（实际 %d）" % [GameData.EVENT_GOLD, main.run_loot])

	# heal：扣钱回血，且不超过上限
	main.run_loot = GameData.EVENT_HEAL_COST
	main.run_hp_max = 100
	main.run_hp = 50
	main.event_pick = {"id": "drink", "kind": "heal"}
	main._on_event_pick("accept", -1)
	check(main.run_hp == 50 + GameData.EVENT_HEAL,
		"heal 事件：回 %d 血（%d → %d）" % [GameData.EVENT_HEAL, 50, main.run_hp])
	check(main.run_loot == 0, "heal 事件：付了 %d 金" % GameData.EVENT_HEAL_COST)
	# 血满了不该超过上限
	main.run_loot = GameData.EVENT_HEAL_COST
	main.run_hp = 100
	main.event_pick = {"id": "drink", "kind": "heal"}
	main._on_event_pick("accept", -1)
	check(main.run_hp == 100, "heal 事件不会超过上限（%d）" % main.run_hp)

	# sell：把战利品换成钱
	main.run_loot = 0
	main.run_loot_cards = [GameData.make_card("press", 1, "")]
	main.event_pick = {"id": "stranger", "kind": "sell"}
	var expect := GameData.event_sell_price(main.run_loot_cards[0])
	main._on_event_pick("sell", 0)
	check(main.run_loot == expect, "sell 事件：按 %d 金卖掉" % expect)
	check(main.run_loot_cards.is_empty(), "sell 事件：战利品被拿走")

	# augment：白送一个天赋
	main.run_loot = 0
	main.run_augments = []
	main.event_pick = {"id": "tip", "kind": "augment"}
	main._on_event_pick("accept", -1)
	check(main.run_augments.size() == 1, "augment 事件：拿到 1 个天赋（实际 %d）" % main.run_augments.size())

	# loan / chips / gamble / upgrade
	main.run_loot = 0
	main.next_bonus_chips = 0
	main.next_dark_table = false
	main.event_pick = {"id": "loan", "kind": "loan"}
	main._on_event_pick("accept", -1)
	check(main.run_loot == 120 and main.next_bonus_chips == 2 and main.next_dark_table,
		"loan 事件：+120金 +2筹码 +暗注")

	main.next_bonus_chips = 0
	main.event_pick = {"id": "chip_boost", "kind": "chips"}
	main._on_event_pick("accept", -1)
	check(main.next_bonus_chips == 3, "chips 事件：下场 +3 筹码")

	main.run_hp = 80
	main.run_loot = 0
	main.next_dark_table = false
	main.event_pick = {"id": "blood_gamble", "kind": "gamble"}
	main._on_event_pick("accept", -1)
	check(main.run_hp == 60 and main.run_loot == 80 and main.next_dark_table,
		"gamble 事件：-20本金 +80金 +暗注")

	main.run_deck = [GameData.make_card("press", 1, "")]
	main.event_pick = {"id": "tune_deck", "kind": "upgrade"}
	main._on_event_pick("accept", -1)
	check(GameData.card_lv(main.run_deck[0]) == 2, "upgrade 事件：随机 1 张卡升到 Lv2")

	print("== 事件送天赋也守互斥 ==")
	# 已经拿了 double_down，事件不能再送同组的 slow_play / all_in
	var leaked := 0
	for trial in 60:
		main.run_augments = ["double_down"]
		main._grant_event_augment()
		if main.run_augments.size() > 1:
			var got := str(main.run_augments[1])
			if got == "slow_play" or got == "all_in":
				leaked += 1
	check(leaked == 0, "60 次事件送天赋，没有一次越过押注表互斥（泄漏 %d）" % leaked)

	main.queue_free()
	await process_frame

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: ", fails)
	quit(1 if fails > 0 else 0)
