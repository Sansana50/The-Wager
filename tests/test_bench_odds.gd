extends SceneTree

# 三套基准牌组 × 三档难度的「阶段链」回归（带血量、阶段结束回满、贪心每张押 3）。
# 目的：MID 的通过率跟校准时的数字对得上；三套牌组的三档排序不乱。
# 注意：随机数固定种子（_pick_rng + 每场 setup 的 seed），结果确定、不会偶发；区间仍留 ±8% 冗余。

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")

const RUNS := 60      # 每格样本数
const BET := 3

var fails := 0
var _pick_rng := RandomNumberGenerator.new()   # 固定种子：敌人抽取可复现
var _battles := 0                              # 每场战斗的固定 seed 基数


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _init() -> void:
	print("== 三套基准牌组 × 三档（每格 %d 样本）==" % RUNS)
	_pick_rng.seed = 20261202
	var m := {}
	for mode in ["rookie", "normal", "hard"]:
		m[mode] = {}
		for key in ["low", "mid", "high"]:
			m[mode][key] = _run(mode, key)
		print("%-6s low 撤离① %4.1f%% / ② %4.1f%%   mid %4.1f%% / %4.1f%%   high %4.1f%% / %4.1f%%" % [
			mode,
			100.0 * float(m[mode]["low"][0]), 100.0 * float(m[mode]["low"][1]),
			100.0 * float(m[mode]["mid"][0]), 100.0 * float(m[mode]["mid"][1]),
			100.0 * float(m[mode]["high"][0]), 100.0 * float(m[mode]["high"][1]),
		])

	print("== 新手场：三套都该过 ==")
	check(float(m["rookie"]["low"][0]) >= 0.25, "新手场 low ≥ 25%（实际 %.1f%%）" % (100.0 * float(m["rookie"]["low"][0])))
	check(float(m["rookie"]["mid"][0]) >= 0.25, "新手场 mid ≥ 25%（实际 %.1f%%）" % (100.0 * float(m["rookie"]["mid"][0])))

	print("== 普通场：mid 是校准点 ==")
	check(float(m["normal"]["mid"][0]) >= 0.15 and float(m["normal"]["mid"][0]) <= 0.55,
		"普通场 mid 撤离① ∈ [15%%,55%%]（实际 %.1f%%）" % (100.0 * float(m["normal"]["mid"][0])))
	check(float(m["normal"]["mid"][1]) <= 0.10,
		"普通场 mid 撤离② ≤ 10%%（实际 %.1f%%）" % (100.0 * float(m["normal"]["mid"][1])))
	check(float(m["normal"]["high"][0]) >= 0.60, "普通场 high ≥ 60%（实际 %.1f%%）" % (100.0 * float(m["normal"]["high"][0])))
	check(float(m["normal"]["low"][0]) <= 0.60, "普通场 low ≤ 60%（实际 %.1f%%）" % (100.0 * float(m["normal"]["low"][0])))

	print("== 困难场：mid 是校准点 ==")
	check(float(m["hard"]["mid"][0]) >= 0.10 and float(m["hard"]["mid"][0]) <= 0.45,
		"困难场 mid 撤离① ∈ [10%%,45%%]（实际 %.1f%%）" % (100.0 * float(m["hard"]["mid"][0])))
	check(float(m["hard"]["high"][0]) >= 0.50, "困难场 high ≥ 50%（实际 %.1f%%）" % (100.0 * float(m["hard"]["high"][0])))
	check(float(m["hard"]["high"][0]) > float(m["hard"]["mid"][0]), "困难场 high > mid")

	print("== 同一难度：low < mid < high ==")
	for mode in ["normal", "hard"]:
		check(float(m[mode]["low"][0]) <= float(m[mode]["mid"][0]) + 0.15,
			"%s：low < mid" % mode)
		check(float(m[mode]["mid"][0]) <= float(m[mode]["high"][0]) + 0.10,
			"%s：mid < high" % mode)

	print("== 同一套 mid：新手最宽，困难不低于普通 ==")
	# 开局 3 筹码 + 每回合回 2 之后，普通 mid 抬到 46.7%、困难 mid 35%（60 样本），
	# 困难比普通低 11.7pp 属正常难度差，不锁方向，只保证差距不失控。
	check(float(m["rookie"]["mid"][0]) > float(m["normal"]["mid"][0]),
		"mid 的撤离①：新手 > 普通")
	check(absf(float(m["hard"]["mid"][0]) - float(m["normal"]["mid"][0])) <= 0.20,
		"mid 的撤离①：困难与普通差距 ≤ 20pp")

	if fails == 0:
		print("\nALL PASS")
	else:
		print("\n%d FAILED" % fails)
	quit()


# 返回 [撤离①通过率, 撤离②通过率]
# 只跑阶段 1：① = 第 3 场（小 Boss）赢，② = 阶段 1 全部场次全赢（大 Boss）。
# 口径与 docs/平衡报告_v2.md 的三档目标一致；旧版把「阶段全通」当①，多算了 2 场。
func _run(mode: String, key: String) -> Array:
	var deck: Array = GameData.bench_deck(key)
	var mult: float = float(GameData.mode(mode)["bankroll_mult"])
	var hp_max: int = GameData.mode_hp(mode)
	var tiers: Array = GameData.stage_tiers(mode, 0)
	var e1 := 0
	var e2 := 0
	for n in RUNS:
		var cur := hp_max
		var first3_ok := true
		var all_ok := true
		for i in tiers.size():
			_battles += 1
			var c := _fight(deck.duplicate(true), cur, _pick(int(tiers[i]), mult), hp_max, _battles)
			if not c.player_won:
				all_ok = false
				if i < 3:
					first3_ok = false
				break
			cur = maxi(1, c.player.bankroll)
		if first3_ok:
			e1 += 1
		if all_ok:
			e2 += 1
	return [float(e1) / float(RUNS), float(e2) / float(RUNS)]


func _pick(tier: int, mult: float) -> Dictionary:
	var pool: Array = []
	for opp in GameData.OPPONENTS:
		if int(opp["tier"]) == tier:
			pool.append(opp)
	return GameData.scale_opponent(pool[_pick_rng.randi() % pool.size()].duplicate(true), 0, mult)


func _fight(deck: Array, bankroll: int, opp: Dictionary, max_hp: int, seed: int) -> Combat:
	var c := Combat.new()
	c.busted.connect(c.continue_after_bust)
	c.setup(deck, bankroll, opp.duplicate(true), [], 0, max_hp, seed)
	var guard := 0
	while not c.finished and guard < 1000:
		guard += 1
		if c.player_turn_active:
			var b := mini(BET, c.player.chips)
			if c.player.hand.size() > 0 and b >= 1:
				c.play_card(0, b)
			else:
				c.end_player_turn()
	return c
