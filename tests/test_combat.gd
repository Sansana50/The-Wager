extends SceneTree

# 每个对手的单桌胜率。
#   godot --headless --path . --script res://tests/test_combat.gd

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")


func _initialize() -> void:
	var runs := 25
	for bet in [1, 2, 3]:
		var parts: Array[String] = []
		for i in GameData.OPPONENTS.size():
			var wins := 0
			for r in runs:
				var c := _fight(GameData.PLAYER_STARTING_DECK.duplicate(), GameData.PLAYER_START_BANKROLL, i, bet)
				if c.player_won:
					wins += 1
			parts.append("%s %d%%" % [
				GameData.OPPONENTS[i]["name"], int(round(100.0 * float(wins) / float(runs))),
			])
		print("每张押 %d：%s" % [bet, "　".join(parts)])
	quit(0)


func _fight(deck: Array, bankroll: int, opp_index: int, bet: int) -> Combat:
	var c := Combat.new()
	c.busted.connect(c.continue_after_bust)
	c.setup(deck, bankroll, GameData.OPPONENTS[opp_index])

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
