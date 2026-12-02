extends SceneTree
# 五个新天赋：连击 / 生息 / 绝处逢生 / 典当 / 续摊
# 跑法：godot --headless --path . --script res://tests/test_augments_new.gd

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")
const Profile = preload("res://scripts/profile.gd")

const DECK := ["press", "press", "press", "press", "press", "press", "press", "press", "press"]

var failures := 0


func _initialize() -> void:
	Profile.disable_persistence()
	_test_table()
	_test_combo()
	_test_savings()
	_test_second_chance()
	_test_pawn()
	_test_continue_run()
	print("ALL PASS" if failures == 0 else "FAIL %d" % failures)
	quit(0 if failures == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if not cond:
		failures += 1
		print("  FAIL  " + label)


func _fight(augments: Array) -> Combat:
	var c := Combat.new()
	c.setup(DECK, 100, GameData.OPPONENTS[0].duplicate(true), augments, 0, 100)
	c.forced_bet_roll = 0.99
	return c


func _test_table() -> void:
	print("== 天赋表 ==")
	for id in ["combo", "savings", "second_chance", "pawn", "continue_run"]:
		var a: Dictionary = GameData.AUGMENTS.get(id, {})
		_check(not a.is_empty(), "%s 存在" % id)
		_check(str(a.get("name", "")) != "", "%s 有名字" % id)
		_check(str(a.get("desc", "")) != "", "%s 有描述" % id)
	print("  5 个天赋表条目检查完成")


func _test_combo() -> void:
	print("== 连击 ==")
	var c := _fight(["combo"])
	for i in range(3):
		c.forced_bet_roll = 0.99
		c.play_card(0, 1)
	_check(is_equal_approx(c.player.multiplier, 6.0), "连击 3 次后倍率 6（实际 %.1f）" % c.player.multiplier)
	var plain := _fight([])
	for i in range(3):
		plain.forced_bet_roll = 0.99
		plain.play_card(0, 1)
	_check(is_equal_approx(plain.player.multiplier, 4.0), "无天赋 3 张押 1 倍率 4（实际 %.1f）" % plain.player.multiplier)


func _test_savings() -> void:
	print("== 生息 ==")
	var c := _fight(["savings"])
	c.player.chips = 6
	c.player.chip_cap = 12
	c._begin_round()
	_check(c.player.chips == 10, "生息 6→10（实际 %d）" % c.player.chips)
	var plain := _fight([])
	plain.player.chips = 6
	plain.player.chip_cap = 12
	plain._begin_round()
	_check(plain.player.chips == 9, "无天赋 6→9（实际 %d）" % plain.player.chips)


func _test_second_chance() -> void:
	print("== 绝处逢生 ==")
	var hits := 0
	for i in range(300):
		var c := Combat.new()
		c.setup(DECK, 100, GameData.OPPONENTS[0].duplicate(true), ["second_chance"], 0, 100)
		c.rng.seed = 1000 + i * 977
		c.forced_bet_roll = 0.0
		c.play_card(0, 1)
		if c.second_chance_used:
			hits += 1
	_check(hits >= 40 and hits <= 110, "300 次必爆触发 40~110 次（实际 %d）" % hits)
	var c0 := Combat.new()
	c0.setup(DECK, 100, GameData.OPPONENTS[0].duplicate(true), [], 0, 100)
	c0.forced_bet_roll = 0.0
	c0.play_card(0, 1)
	_check(not c0.second_chance_used, "无天赋不触发")
	print("  触发 %d / 300" % hits)


func _test_pawn() -> void:
	print("== 典当 ==")
	var c := _fight(["pawn"])
	for i in range(2):
		c.player.hand.append(GameData.make_card("press", 1, ""))
	var before: int = c.player.hand.size()
	c._begin_round()
	_check(c.player.hand.size() == before, "典当净手牌不变（抽 1 当 1，%d→%d）" % [before, c.player.hand.size()])
	_check(c.player.chips == 9, "典当后筹码 9（实际 %d）" % c.player.chips)
	_check(c.pawn_used == 1, "典当计数 1（实际 %d）" % c.pawn_used)


func _test_continue_run() -> void:
	print("== 续摊 ==")
	_check(GameData.AUGMENTS.has("continue_run"), "天赋表有续摊")
	var main_src: String = FileAccess.get_file_as_string("res://scripts/main.gd")
	_check(main_src.contains("_reopen_stage"), "main.gd 有 _reopen_stage")
	var ov_src: String = FileAccess.get_file_as_string("res://scripts/overlays.gd")
	_check(ov_src.contains("续 摊"), "overlays.gd 有续摊按钮")
	_check(ov_src.contains("with_continue"), "overlays.gd 有 with_continue 参数")
