extends SceneTree

# 同 seed 同结局：牌序与判定全部来自 Combat.rng，换个 seed 才该变。
# 这是「复现一局」和以后做每日挑战的地基 —— 没有它，玩家说「这局很怪」谁也查不了。
#   godot --headless --path . --script res://tests/test_seed.gd

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")

var _fails := 0
var _count := 0


func _initialize() -> void:
	var a := _trace(20261201)
	var b := _trace(20261201)
	var c := _trace(20261202)

	_count += 1
	if a != b:
		_fails += 1
		printerr("  FAIL 同 seed 跑出两种结局")
		printerr("    A: %s" % a.substr(0, 160))
		printerr("    B: %s" % b.substr(0, 160))

	_count += 1
	if a == c:
		_fails += 1
		printerr("  FAIL 换 seed 结局没变（洗牌没吃到 seed）")

	# 首手牌序也得跟着 seed 走
	_count += 1
	if _opening(7) != _opening(7):
		_fails += 1
		printerr("  FAIL 同 seed 首手牌序不同")
	_count += 1
	if _opening(7) == _opening(8):
		_fails += 1
		printerr("  FAIL 换 seed 首手牌序相同（牌堆没洗）")

	# 「见血」(blood_sport) 爆牌弃牌也必须走 Combat.rng，不受全局 randi() 影响
	seed(111111)
	var bs_a := _blood_sport_trace(20261203)
	seed(999999)
	var bs_b := _blood_sport_trace(20261203)
	_count += 1
	if bs_a == "" or bs_a != bs_b:
		_fails += 1
		printerr("  FAIL 「见血」爆牌弃牌受全局随机数影响或未触发")
		printerr("    A: %s" % bs_a)
		printerr("    B: %s" % bs_b)

	if _fails > 0:
		printerr("  FAIL %d / %d" % [_fails, _count])
		quit(1)
		return
	print("ALL PASS (%d 项)：同 seed 轨迹 %d 步一致" % [_count, a.split(" / ").size()])
	quit(0)


func _opening(seed_value: int) -> String:
	var c := Combat.new()
	c.setup(GameData.normalize_deck(GameData.STARTER_DECKS[0]["cards"]),
		100, GameData.OPPONENTS[0], [], 0, -1, seed_value)
	var s := ""
	for card in c.player.hand:
		s += GameData.card_id(card) + ","
	return s


# 固定策略跑完一整场，把每回合的「手牌首张 / 倍率 / 本金」串成轨迹
func _trace(seed_value: int) -> String:
	var c := Combat.new()
	c.busted.connect(c.continue_after_bust)
	c.setup(GameData.normalize_deck(GameData.STARTER_DECKS[0]["cards"]),
		200, GameData.OPPONENTS[0], [], 0, -1, seed_value)
	var parts: Array[String] = []
	var guard := 0
	while not c.finished and guard < 300:
		guard += 1
		var top := "-"
		if c.player.hand.size() > 0:
			top = GameData.card_id(c.player.hand[0])
		parts.append("%d:%s|%d|%d|%d" % [c.round_index, top,
			int(c.player.multiplier), c.player.bankroll, c.dealer.bankroll])
		if not c.player_turn_active:
			break
		var b := mini(3, c.player.chips)
		if c.player.hand.size() > 0 and b >= 1:
			c.play_card(0, b)
		else:
			c.end_player_turn()
	return " / ".join(parts)


# 带「见血」强化打到至少触发一次爆牌弃牌，返回手牌与弃牌堆序列
func _blood_sport_trace(seed_value: int) -> String:
	var c := Combat.new()
	c.busted.connect(c.continue_after_bust)
	c.setup(GameData.normalize_deck(GameData.STARTER_DECKS[0]["cards"]),
		200, GameData.OPPONENTS[0], ["blood_sport"], 0, -1, seed_value)
	var state := {"saw_bust": false}
	c.busted.connect(func() -> void: state["saw_bust"] = true)
	var guard := 0
	while not c.finished and guard < 200 and not state["saw_bust"]:
		guard += 1
		if not c.player_turn_active:
			break
		var b := mini(3, c.player.chips)
		if c.player.hand.size() > 0 and b >= 1:
			c.play_card(0, b)
		else:
			c.end_player_turn()
	if not state["saw_bust"]:
		return ""
	var hand_ids: Array[String] = []
	for card in c.player.hand:
		hand_ids.append(GameData.card_id(card))
	var disc_ids: Array[String] = []
	for card in c.player.discard_pile:
		disc_ids.append(GameData.card_id(card))
	return ",".join(hand_ids) + "|" + ",".join(disc_ids)
