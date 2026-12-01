extends SceneTree

# 三套基准牌组 × 三档难度的通过率矩阵（撤离点①，带血量链与回血）。
#   godot --headless --path . --script res://tests/test_bench_odds.gd
#
# 这是「基准」的回归测试：牌组一改、难度一调，矩阵落点就应当仍在区间内。
# 区间刻意放宽（±10 个点），避免随机波动挂测试；精确数字看 docs/平衡报告_v2.md。
# 每格 80 样本，整组约 10 秒。

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")

const RUNS := 80
const BET := 3
const KEYS := ["low", "mid", "high"]

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _init() -> void:
	var m := {}
	for mode in GameData.MODE_ORDER:
		for key in KEYS:
			m["%s/%s" % [mode, key]] = _rate(mode, key)

	print("== 矩阵：撤离点① 通过率（每格 %d 样本） ==" % RUNS)
	for mode in GameData.MODE_ORDER:
		print("  %-8s low %3.0f%%   mid %3.0f%%   high %3.0f%%" % [
			mode, 100.0 * m["%s/low" % mode], 100.0 * m["%s/mid" % mode], 100.0 * m["%s/high" % mode]])

	print("== 各区间的落点 ==")
	check(m["rookie/low"] >= 0.60, "新手场 low ≥ 60%%（%.0f%%）" % (100.0 * m["rookie/low"]))
	check(m["rookie/mid"] >= 0.60, "新手场 mid ≥ 60%%（%.0f%%）" % (100.0 * m["rookie/mid"]))
	check(m["rookie/high"] >= 0.60, "新手场 high ≥ 60%%（%.0f%%）" % (100.0 * m["rookie/high"]))

	check(m["normal/mid"] >= 0.18 and m["normal/mid"] <= 0.55,
		"普通场 mid 在 18%%~55%%（%.0f%%）" % (100.0 * m["normal/mid"]))
	check(m["normal/high"] >= 0.35, "普通场 high ≥ 35%%（%.0f%%）" % (100.0 * m["normal/high"]))

	check(m["hard/high"] >= 0.04 and m["hard/high"] <= 0.30,
		"困难场 high 在 4%%~30%%（%.0f%%）" % (100.0 * m["hard/high"]))
	check(m["hard/low"] <= 0.12, "困难场 low ≤ 12%%（%.0f%%）" % (100.0 * m["hard/low"]))
	check(m["hard/mid"] <= 0.15, "困难场 mid ≤ 15%%（%.0f%%）" % (100.0 * m["hard/mid"]))

	print("== 梯度 ==")
	check(m["normal/high"] > m["normal/mid"], "普通场 high > mid（%.0f%% > %.0f%%）" % [100.0 * m["normal/high"], 100.0 * m["normal/mid"]])
	check(m["normal/mid"] > m["normal/low"], "普通场 mid > low（%.0f%% > %.0f%%）" % [100.0 * m["normal/mid"], 100.0 * m["normal/low"]])
	check(m["hard/high"] > m["hard/mid"], "困难场 high > mid（%.0f%% > %.0f%%）" % [100.0 * m["hard/high"], 100.0 * m["hard/mid"]])
	check(m["normal/mid"] > m["hard/mid"], "同一套 mid：普通 > 困难（%.0f%% > %.0f%%）" % [100.0 * m["normal/mid"], 100.0 * m["hard/mid"]])

	if fails == 0:
		print("\nALL PASS")
	else:
		print("\n%d FAILED" % fails)
	quit()


func _rate(mode: String, key: String) -> float:
	var hp_max := GameData.mode_hp(mode)
	var heal := GameData.mode_heal(mode)
	var deck: Array = GameData.bench_deck(key)
	var win := 0
	for r in RUNS:
		var stage: Array = GameData.pick_stage(0, mode)
		var cur := hp_max
		var ok := true
		for i in mini(stage.size(), 3):
			var c := _fight(deck.duplicate(true), cur, stage[i], hp_max)
			if not c.player_won:
				ok = false
				break
			cur = mini(hp_max, maxi(1, c.player.bankroll) + int(round(float(hp_max) * heal)))
		if ok:
			win += 1
	return float(win) / float(RUNS)


func _fight(deck: Array, bankroll: int, opp: Dictionary, max_hp: int) -> Combat:
	var c := Combat.new()
	c.busted.connect(c.continue_after_bust)
	c.setup(deck, bankroll, opp.duplicate(true), [], 0, max_hp)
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
