extends SceneTree

# 局内插曲（文字事件）
#   godot --headless --path . --script res://tests/test_events.gd
#
# 两层断言：
#   1. 数据层 —— 事件表结构、掷点范围与分布、战利品为空时「陌生人」不出现、卖价公式。
#   2. 集成层 —— 真把 main 开起来，调 _on_event_pick，确认「卖卡只动战利品、不动牌组」。
#      这是用户点名的约束：用钱换卡只能换还没带出去的那几张。

const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")
const Settings = preload("res://scripts/settings.gd")

const TEST_DIR := "user://test_events/"

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _initialize() -> void:
	Settings.lock_disk()
	Settings.speed = "fast"
	Profile.persist = true
	Profile.use_save_dir(TEST_DIR)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEST_DIR))
	Profile.reset()
	_test_data()
	_run()


func _ids(deck: Array) -> String:
	var out: Array = []
	for c in deck:
		out.append("%s%d%s" % [GameData.card_id(c), GameData.card_lv(c), GameData.card_affix(c)])
	out.sort()
	return "|".join(out)


func _test_data() -> void:
	print("== 事件表 ==")
	check(GameData.EVENTS.size() >= 3, "至少有 3 个事件：%d" % GameData.EVENTS.size())

	var ids := {}
	var fields := true
	var kinds := {}
	for ev in GameData.EVENTS:
		ids[str(ev.get("id", ""))] = true
		kinds[str(ev.get("kind", ""))] = true
		for k in ["id", "kind", "title", "body"]:
			if str(ev.get(k, "")) == "":
				fields = false
	check(fields, "每个事件都有 id / kind / title / body")
	check(ids.size() == GameData.EVENTS.size(), "id 不重复")
	check(kinds.has("sell"), "有卖卡事件")
	check(kinds.has("heal") or kinds.has("gold") or kinds.has("augment"), "有别的类型的事件")

	print("== 掷点 ==")
	var none := 0
	var per := {}
	var out_of_range := 0
	var n := 4000
	for i in n:
		var v := GameData.roll_event_slot()
		if v == -1:
			none += 1
		elif v >= 1 and v <= GameData.STAGE_LENGTH - 1:
			per[v] = int(per.get(v, 0)) + 1
		else:
			out_of_range += 1
	check(out_of_range == 0, "只可能掷出 -1 或 1..%d" % (GameData.STAGE_LENGTH - 1))
	var ratio := float(none) / float(n)
	check(absf(ratio - GameData.EVENT_NONE_CHANCE) < 0.03,
		"没插曲的比例 ≈ %.2f：实测 %.3f" % [GameData.EVENT_NONE_CHANCE, ratio])
	check(per.size() == GameData.STAGE_LENGTH - 1, "每一步都掷到过：%d 档" % per.size())

	print("== 抽事件 ==")
	var stranger_seen := false
	for i in 400:
		var ev := GameData.pick_event([])
		if str(ev.get("id", "")) == "stranger":
			stranger_seen = true
	check(not stranger_seen, "战利品为空时不会抽到「陌生人」")
	check(not GameData.pick_event([]).is_empty(), "战利品为空仍能抽到别的事件")

	var with_loot := [GameData.make_card("press", 1, "")]
	var hit := 0
	for i in 400:
		if str(GameData.pick_event(with_loot).get("id", "")) == "stranger":
			hit += 1
	check(hit > 20, "有战利品时会抽到「陌生人」：%d / 400" % hit)

	print("== 卖价 ==")
	var press: Dictionary = GameData.make_card("press", 1, "")
	var dbl2: Dictionary = GameData.make_card("double", 2, "")
	check(GameData.event_sell_price(press) == int(round(GameData.card_price(press) * GameData.EVENT_SELL_RATIO)),
		"卖价 = 卡价 × %.1f：%d 金" % [GameData.EVENT_SELL_RATIO, GameData.event_sell_price(press)])
	check(GameData.event_sell_price(dbl2) > GameData.event_sell_price(press), "等级高的卖得更贵")


func _run() -> void:
	print("== 结算：卖卡只动战利品 ==")
	Profile.tutorial_request = true
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await process_frame
	await process_frame

	var deck_before := _ids(m.get("run_deck") as Array)
	var deck_size: int = (m.get("run_deck") as Array).size()

	var loot: Dictionary = GameData.make_card("press", 2, "")
	m.set("run_loot_cards", [loot])
	m.set("run_loot", 0)
	var price := GameData.event_sell_price(loot)
	m._on_event_pick("sell", 0)
	await process_frame
	check((m.get("run_loot_cards") as Array).is_empty(), "战利品少了一张")
	check(int(m.get("run_loot")) == price, "金币 +%d" % price)
	check((m.get("run_deck") as Array).size() == deck_size, "牌组张数没变")
	check(_ids(m.get("run_deck") as Array) == deck_before, "牌组内容没变 —— 卖的只能是还没带出去的")

	print("== 结算：选了算了 ==")
	m.set("run_loot_cards", [GameData.make_card("guard", 1, "")])
	m.set("run_loot", 100)
	m._on_event_pick("no", -1)
	await process_frame
	check(int(m.get("run_loot")) == 100, "「算了」不改金币")
	check((m.get("run_loot_cards") as Array).size() == 1, "「算了」不损失战利品")

	print("== 结算：钱不够不扣 ==")
	m.set("run_loot", 10)
	var hp_before := int(m.get("run_hp"))
	m._on_event_pick("accept", -1)
	await process_frame
	check(int(m.get("run_loot")) == 10, "钱不够时不会扣成负数")
	check(int(m.get("run_hp")) == hp_before, "钱不够时不回血")

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAIL" % fails)
	quit(0 if fails == 0 else 1)
