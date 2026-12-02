extends SceneTree

# 敌人出牌 AI 的回归测试（2026-12）。
#
# 锁三件事：
#   1. combat.gd 的 DEALER_AI 表与 OPPONENTS 的 id 对齐（拼错 id 会悄悄退回旧行为）
#   2. 教学局三个副本不接 AI（rule = tutorial）—— 台词里的「13 点」必须还对得上
#   3. B 档强度的下限（伤害已减半）：押 1 的敌人 ≥8/回合，押 2 ≥13，押 3 ≥18
#      （精确区间在 test_enemy_strength.gd 里锁，这里只防「AI 根本没生效」）
#
#   godot --headless --path . --script res://tests/test_enemy_ai.gd

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")

const DUMMY := ["press", "press", "press", "probe", "point", "point",
	"insight", "guard", "double"]

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _measure(opp: Dictionary, battles := 10, rounds := 20) -> float:
	var total := 0.0
	var n := 0
	for _b in battles:
		var c := Combat.new()
		c.setup(DUMMY, 100000, opp.duplicate(true), [], 0, 100000, 424242)
		c.player.max_bankroll = 100000
		c.dealer.bankroll = 100000
		c.dealer.max_bankroll = 100000
		for _r in rounds:
			var before: int = c.player.bankroll
			c._dealer_act()
			total += float(before - c.player.bankroll)
			n += 1
	return total / float(n)


func _init() -> void:
	print("== AI 表与敌人名单对齐 ==")
	var ids := {}
	for o in GameData.OPPONENTS:
		ids[str(o["id"])] = true
	var bad: Array = []
	for key in Combat.DEALER_AI.keys():
		var k := str(key)
		if not ids.has(k):
			bad.append(k + "(名单里没有)")
			continue
		var plan: Dictionary = Combat.DEALER_AI[key]
		if int(plan.get("cards", 0)) < 1:
			bad.append(k + "(cards 缺省)")
		var bets: Array = plan.get("bets", [])
		if bets.is_empty() or int(bets[0]) < 1 or int(bets[0]) > 3:
			bad.append(k + "(bets 非法)")
	check(bad.is_empty(), "DEALER_AI 的 id 都能在 OPPONENTS 找到、cards/bets 合法（异常 %s）" % str(bad))
	check(Combat.DEALER_AI.size() >= 12,
		"至少 12 个敌人有专属打法（实际 %d）" % Combat.DEALER_AI.size())
	check(Combat.DEALER_AI.has("boss") and int(Combat.DEALER_AI["boss"]["cards"]) == 1,
		"本尊只打一张（押 3 一张 39）")

	print("== 教学局不接 AI（台词里的数字必须还在）==")
	for tut in [GameData.TUTORIAL_OPPONENT, GameData.TUTORIAL_OPPONENT2, GameData.TUTORIAL_OPPONENT3]:
		check(str(tut.get("rule", "")) == "tutorial",
			"%s 标了 tutorial" % str(tut["name"]))
		var avg := _measure(tut, 6, 10)
		check(avg <= 15.0,
			"%s 仍是旧节奏（%.1f／回合，AI 敌人至少 19）" % [str(tut["name"]), avg])

	print("== 庄家随阶段变强（方案 A）==")
	var boss: Dictionary = {}
	for o in GameData.OPPONENTS:
		if str(o["id"]) == "boss":
			boss = o
			break
	check(not boss.is_empty(), "找到 boss 用于阶段成长测试")
	var s0 := Combat.new()
	s0.setup(DUMMY, 999999, boss.duplicate(true), [], 0, 999999, 7)
	var s3 := Combat.new()
	s3.setup(DUMMY, 999999, boss.duplicate(true), [], 3, 999999, 7)
	check(is_equal_approx(s0.dealer.damage_mult, 1.0), "阶段 0 庄家伤害倍率 1.0")
	check(is_equal_approx(s3.dealer.damage_mult, 1.18), "阶段 3 庄家伤害倍率 1.18")
	s0.dealer.multiplier = 7.0
	s3.dealer.multiplier = 7.0
	check(s0.dealer.expected_cash(s0.dealer_cash) == 20, "阶段 0 倍率 7 → 20 伤")
	check(s3.dealer.expected_cash(s3.dealer_cash) == 23, "阶段 3 同倍率 → 23 伤（×1.18）")
	var t0 := Combat.new()
	t0.setup(DUMMY, 999999, GameData.TUTORIAL_OPPONENT.duplicate(true), [], 0, 999999, 7)
	check(is_equal_approx(t0.dealer.damage_mult, 1.0), "教学局庄家伤害倍率保持 1.0")

	print("== B 档强度下限 ==")
	for o in GameData.OPPONENTS:
		var id := str(o["id"])
		if not Combat.DEALER_AI.has(id):
			continue
		var plan: Dictionary = Combat.DEALER_AI[id]
		var bet := int(plan["bets"][0])
		var avg := _measure(o)
		var low := 8.0
		if bet == 2:
			low = 13.0
		elif bet == 3:
			low = 18.0
		if id == "duo":
			low = 18.0
		if id == "mirror":
			low = 12.0
		check(avg >= low,
			"%s（押 %d）实测 %.1f／回合（下限 %.0f）" % [str(o["name"]), bet, avg, low])

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: ", fails)
	quit(1 if fails > 0 else 0)
