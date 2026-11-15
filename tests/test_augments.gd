extends SceneTree

# 海克斯影响测试：每个海克斯单独带一个，打第 2 桌，看胜率。
#   godot --headless --path . --script res://tests/test_augments.gd

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")


func _initialize() -> void:
	var runs := 60
	print("基准（无海克斯）：%d / %d" % [_wins(1, [], runs), runs])

	for id in GameData.AUGMENTS:
		var w := _wins(1, [id], runs)
		print("%s（%s）：%d / %d" % [GameData.AUGMENTS[id]["name"], id, w, runs])

	quit(0)


func _wins(opp_index: int, augments: Array, runs: int) -> int:
	var wins := 0
	for r in runs:
		var c := _fight(opp_index, augments)
		if c.player_won:
			wins += 1
	return wins


func _fight(opp_index: int, augments: Array) -> Combat:
	var deck: Array = GameData.PLAYER_STARTING_DECK.duplicate()
	for id in augments:
		deck = GameData.transform_deck(deck, id)

	var c := Combat.new()
	c.busted.connect(c.continue_after_bust)
	c.setup(deck, GameData.PLAYER_START_BANKROLL, GameData.OPPONENTS[opp_index], augments)
	var guard := 0
	while not c.finished and guard < 1000:
		guard += 1
		if c.player_turn_active:
			var b := mini(3, c.player.chips)
			if c.player.hand.size() > 0 and b >= 1:
				c.play_card(0, b)
			else:
				c.end_player_turn()
	if not c.finished:
		printerr("战斗没有在合理回合内结束")
	return c
