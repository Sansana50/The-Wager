extends SceneTree

# 阶段通关率估算：把每个对手的单桌胜率乘起来。
#   godot --headless --path . --script res://tests/test_stage_odds.gd
#
# 不在同一次模拟里连打 6 场，是因为每场之间是满血、牌组也不变，
# 6 场彼此独立 —— 所以逐个测胜率再相乘就够了，而且样本能开得更大。

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")

const RUNS := 40
const BET := 3


func _initialize() -> void:
	for hp in [70, 85, 100]:
		print("\n===== 带入本金 %d（血量上限）／每张押 %d，各 %d 次 =====" % [hp, BET, RUNS])
		var rate := {}
		for i in GameData.OPPONENTS.size():
			var wins := 0
			for r in RUNS:
				var c := _fight(GameData.PLAYER_STARTING_DECK.duplicate(), hp, i)
				if c.player_won:
					wins += 1
			var p := float(wins) / float(RUNS)
			rate[str(GameData.OPPONENTS[i]["name"])] = p
			print("  %-10s %3d%%" % [GameData.OPPONENTS[i]["name"], int(round(p * 100.0))])

		# 撤离点①（前 3 场）和 ②（全 6 场）的平均通过率
		var s1 := 0.0
		var s2 := 0.0
		var samples := 400
		for s in samples:
			var stage: Array = GameData.pick_stage(0)
			var prod := 1.0
			for i in stage.size():
				prod *= float(rate[str(stage[i]["name"])])
				if i == 2:
					s1 += prod
			s2 += prod
		print("  → 撤离点①（打完小 Boss，3 场）约 %d%%" % int(round(s1 / samples * 100.0)))
		print("  → 撤离点②（打完大 Boss，6 场）约 %d%%" % int(round(s2 / samples * 100.0)))

	quit(0)


func _fight(deck: Array, bankroll: int, opp_index: int) -> Combat:
	var c := Combat.new()
	c.busted.connect(c.continue_after_bust)
	c.setup(deck, bankroll, GameData.OPPONENTS[opp_index])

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
