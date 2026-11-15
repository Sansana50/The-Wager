extends SceneTree

# 流派可用性测试：给每个流派组一副 9 张的牌，看它能不能打。
#   godot --headless --path . --script res://tests/test_archetypes.gd

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")


func _initialize() -> void:
	var runs := 60
	var opp_index := 2  # 收税人
	for deck in GameData.STARTER_DECKS:
		var wins := 0
		var total_rounds := 0
		for r in runs:
			var c := _fight(deck["cards"], opp_index, 3)
			if c.player_won:
				wins += 1
			total_rounds += c.round_index
		# 顺便验一下：每副起始牌组的 9 张卡都是不同的
		var uniq := {}
		for id in deck["cards"]:
			uniq[id] = true
		print("%s：对第 2 桌胜率 %d / %d，平均 %d 回合（%d 张不同）" % [
			deck["name"], wins, runs,
			int(round(float(total_rounds) / float(runs))), uniq.size(),
		])
	quit(0)


func _fight(deck: Array, opp_index: int, bet: int) -> Combat:
	var c := Combat.new()
	c.busted.connect(c.continue_after_bust)
	c.setup(deck, GameData.PLAYER_START_BANKROLL, GameData.OPPONENTS[opp_index])
	var guard := 0
	while not c.finished and guard < 1000:
		guard += 1
		if c.player_turn_active:
			var b := mini(bet, c.player.chips)
			if c.player.hand.size() > 0 and b >= 1:
				c.play_card(0, b)
			else:
				c.end_player_turn()
	if not c.finished:
		printerr("战斗没有在合理回合内结束")
	return c
