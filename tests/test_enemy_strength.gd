extends SceneTree

# 敌人强度回归测试。
#
# 用真实 Combat 跑每个敌人，量它每回合能对玩家造成多少伤害。
# 这个游戏里庄家没有 AI，它的强度完全由
# bankroll / bet / extra_chips / cash / can_bust / rule 决定，
# 所以只要这些字段一变，伤害就会变 —— 这里把每个敌人的伤害锁进区间里。
#
#   godot --headless --path . --script res://tests/test_enemy_strength.gd

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")

# 陪练牌组：一条能打的中庸牌组，用来量敌人输出
const DUMMY := ["press", "press", "press", "probe", "point", "point",
	"insight", "guard", "double"]

# 12 回合 × 会爆的敌人（霉运 35% 白给）方差太大，±15% 的容差会偶发失败；
# 采样翻到 40 回合、容差放到 -18%~+20%，仍然是「量级对了」而不是精确值。
const ROUNDS := 40
const BATTLES := 30

# 期望的每回合伤害区间（容差 -18%~+20%）
# 2026-12 给庄家加了按敌人机制出牌的 AI（combat.gd 的 DEALER_AI）：
#   押 1 的敌人每回合打 4 张（mult 5 → 10），押 2 的每回合打 2 张（mult 7 → 20），
#   押 3 的本尊一张 20，双簧 6 张 20。2026-12-02 敌人伤害减半（BASE_DEALER_CASH 0.4）。
#   新手庄家与教学局副本不接 AI，仍是旧行为。
# 数值是 40 回合 × 30 场的实测值，改 AI 表或押注档位必须重跑本测试。
const EXPECT := {
	"新手庄家":    [13, 4, 2.1],
	"庄家·小鬼":   [50, 4, 9.9],
	"老千":       [58, 4, 9.9],
	"铁算盘":      [46, 4, 9.9],
	"收税人":      [52, 5, 9.9],
	"抽水机":      [68, 5, 10.0],
	"双薪":       [60, 5, 10.0],
	"霉运":       [54, 5, 14.4],
	"账房":       [80, 5, 20.0],
	"疯子":       [52, 6, 18.1],
	"荷官":       [44, 6, 22.0],
	"镜像·你":     [70, 6, 13.8],
	"双簧":       [46, 6, 19.9],
	"庄家·本尊":   [60, 6, 20.0],
	"腐蚀者":      [75, 6, 9.9],
}

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _measure(opp: Dictionary, extra_chips: int = 0) -> Dictionary:
	var total := 0.0
	var zero := 0
	var rounds := 0
	for _b in BATTLES:
		var o := opp.duplicate(true)
		if extra_chips > 0:
			o["extra_chips"] = extra_chips
		var c := Combat.new()
		c.setup(DUMMY, 100000, o, [])
		c.player.max_bankroll = 100000
		c.dealer.bankroll = 100000
		c.dealer.max_bankroll = 100000
		for _r in ROUNDS:
			var before: int = c.player.bankroll
			c._dealer_act()
			var dealt: int = before - c.player.bankroll
			total += float(dealt)
			if dealt == 0:
				zero += 1
			rounds += 1
	return {"avg": total / float(rounds), "zero": float(zero) / float(rounds)}


func _init() -> void:
	print("== 敌人名单 ==")
	check(GameData.OPPONENTS.size() == 15,
		"共 15 个敌人（实际 %d）" % GameData.OPPONENTS.size())

	print("== 每个档位至少 3 个（否则一阶段内会重复出场）==")
	var counts := {1: 0, 2: 0, 3: 0}
	for o in GameData.OPPONENTS:
		var t := int(o["tier"])
		counts[t] = counts.get(t, 0) + 1
	check(int(counts[1]) >= 3, "tier1 有 %d 个（需要 ≥3）" % int(counts[1]))
	check(int(counts[2]) >= 3, "tier2 有 %d 个（需要 ≥3）" % int(counts[2]))
	check(int(counts[3]) >= 3, "tier3 有 %d 个（需要 ≥3）" % int(counts[3]))

	print("== 字段完整 ==")
	var bad: Array[String] = []
	for o in GameData.OPPONENTS:
		if str(o.get("desc", "")).strip_edges() == "":
			bad.append(str(o["name"]) + "(没有 desc)")
		if int(o.get("bankroll", 0)) < 40 or int(o.get("bankroll", 0)) > 80:
			bad.append(str(o["name"]) + "(本金越界)")
	check(bad.is_empty(), "每个敌人都有 desc、本金在 40~80 之间（异常 %s）" % str(bad))

	print("== 额外筹码真的变成了「多打几张牌」==")
	var base := {"name": "测", "bankroll": 60, "deck": GameData.STANDARD_DECK,
		"can_bust": false, "bet": 1, "rule": ""}
	var plain := _measure(base, 0)
	var four := _measure(base, 1)
	check(float(four["avg"]) > float(plain["avg"]) * 1.3,
		"多 1 个额外筹码 → 伤害 %.1f → %.1f（必须显著变高）" % [float(plain["avg"]), float(four["avg"])])

	print("== 每个敌人的实测伤害 ==")
	for o in GameData.OPPONENTS:
		var name := str(o["name"])
		if not EXPECT.has(name):
			check(false, "%s 没有登记期望值" % name)
			continue
		var m := _measure(o)
		var avg: float = float(m["avg"])
		var want: float = float(EXPECT[name][2])
		var lo: float = want * 0.82
		var hi: float = want * 1.20 + 0.6
		check(avg >= lo and avg <= hi,
			"%s　实测 %.1f／回合（期望 %.1f，允许 %.1f~%.1f）白给率 %.0f%%"
				% [name, avg, want, lo, hi, float(m["zero"]) * 100.0])

	print("== 镜像用的是玩家的牌组 ==")
	var mirror: Dictionary = {}
	for o in GameData.OPPONENTS:
		if str(o.get("rule", "")) == "mirror":
			mirror = o
	check(not mirror.is_empty(), "找得到镜像敌人")
	if not mirror.is_empty():
		var c := Combat.new()
		c.setup(["moat", "moat", "shed"], 100, mirror, [])
		# 陪练牌组里没有 moat，如果庄家牌库里出现了，说明真的抄了玩家的牌
		var has_moat := false
		for zone in [c.dealer.hand, c.dealer.draw_pile, c.dealer.discard_pile]:
			for card in zone:
				if GameData.card_id(card) == "moat":
					has_moat = true
		check(has_moat, "镜像的牌库来自玩家的牌组")

	print("== 腐蚀者真的会降级 ==")
	var corr: Dictionary = {}
	for o in GameData.OPPONENTS:
		if str(o.get("rule", "")) == "corrode":
			corr = o
	check(not corr.is_empty(), "找得到腐蚀者")
	if not corr.is_empty():
		var c2 := Combat.new()
		c2.setup([GameData.make_card("press", 3, "")], 200, corr, [])
		# 第 1 回合就会腐蚀一次，所以 setup 返回时已经降过了
		check(GameData.card_lv(c2.player.hand[0]) == 2,
			"第 1 回合就被腐蚀：Lv3 → Lv%d" % GameData.card_lv(c2.player.hand[0]))
		c2._corrode_player()
		check(GameData.card_lv(c2.player.hand[0]) == 1, "再腐蚀一次 → Lv1")
		c2._corrode_player()
		check(GameData.card_lv(c2.player.hand[0]) == 1, "Lv1 是下限，不会再往下掉")

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: ", fails)
	quit(1 if fails > 0 else 0)
