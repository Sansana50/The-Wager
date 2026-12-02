extends SceneTree

# 内容冒烟测试：36 张卡 × 3 个等级 × 12 个词条 × 25 个海克斯，每一种都真的打一次。
#   godot --headless --path . --script res://tests/test_content.gd
#
# 目的不是测平衡，是测「加了新卡/新词条之后有没有当场炸掉或把数值搞成非法」。
# 新加内容忘了处理某个分支时，这里会立刻红。

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")

var problems: Array[String] = []
var played := 0


func _init() -> void:
	print("== 每张卡 × 每个等级都能打 ==")
	for raw_id in GameData.CARDS.keys():
		var id := str(raw_id)
		for lv in [1, 2, 3]:
			_play_one(GameData.make_card(id, lv, ""), "%s Lv%d" % [id, lv])
	check(problems.is_empty(), "36 张卡 × 3 级共 %d 次出牌都正常" % played)

	print("== 每个词条都能挂上去打 ==")
	var before := played
	for raw_affix in GameData.AFFIXES.keys():
		_play_one(GameData.make_card("press", 1, str(raw_affix)), "压注 + %s" % raw_affix)
	check(problems.is_empty(), "12 个词条都正常（又多打了 %d 次）" % (played - before))

	print("== 爆率对任何卡都不会越界 ==")
	var bad := 0
	for raw_id in GameData.CARDS.keys():
		for lv in [1, 2, 3]:
			var c := _combat_with(GameData.make_card(str(raw_id), lv, ""))
			for bet in [1, 2, 3]:
				var ch := c._bust_chance_for(c.player, c.player.hand[0], bet)
				if ch < 0.0 or ch > 1.0:
					bad += 1
					problems.append("%s Lv%d 押 %d：爆率 %.2f" % [raw_id, lv, bet, ch])
	check(bad == 0, "108 组爆率都在 0~1 之间")

	print("== 每个海克斯都能装上并打几张牌 ==")
	for raw_id in GameData.AUGMENTS.keys():
		var id := str(raw_id)
		var deck: Array = GameData.normalize_deck(GameData.PLAYER_STARTING_DECK)
		deck = GameData.transform_deck(deck, id)
		if deck.size() != 9:
			problems.append("海克斯 %s 把牌组变成了 %d 张" % [id, deck.size()])
		var c := Combat.new()
		c.busted.connect(c.continue_after_bust)
		c.setup(deck, 100, GameData.OPPONENTS[0], [id])
		var guard := 0
		while not c.finished and guard < 40:
			guard += 1
			if not c.player_turn_active:
				break
			if c.player.hand.is_empty():
				c.end_player_turn()
				continue
			if not c.play_card(randi() % c.player.hand.size(), 1 + randi() % 3):
				c.end_player_turn()
		_check(c, "海克斯 %s" % id)
	check(problems.is_empty(), "%d 个海克斯都打完了" % GameData.AUGMENTS.size())

	print("== 透支：可以超上限，但下回合会被拉回上限 ==")
	var over := _combat_with(GameData.make_card("overdraft", 3, ""))
	over.player.chips = over.player.chip_cap
	# 固定「不爆」：透支是 10% 爆率的牌，爆了效果不生效、回合还会被自动结束
	# （busted 信号同步回调 continue_after_bust，新回合把筹码拉回上限），
	# 于是打完变成 9 —— 以前这里偶发失败就是这个，不是跨测试静态泄漏。
	over.forced_bet_roll = 0.99
	var played := over.play_card(0, 1)
	if not played:
		problems.append("Lv3 透支：打不出去（chips %d / cap %d / active %s / finished %s / hand %d）"
			% [over.player.chips, over.player.chip_cap, over.player_turn_active,
				over.finished, over.player.hand.size()])
	var expect := over.player.chip_cap - 1 + 10
	check(over.player.chips == expect,
		"Lv3 透支：上限 %d 时打完是 %d（期望 %d）" % [over.player.chip_cap, over.player.chips, expect])
	over.player.start_turn()
	check(over.player.chips <= over.player.chip_cap,
		"下一回合被拉回上限（%d ≤ %d）" % [over.player.chips, over.player.chip_cap])

	if problems.is_empty():
		print("\nALL PASS")
		quit(0)
	else:
		print("\n== 异常 ==")
		for i in mini(15, problems.size()):
			print("  - " + problems[i])
		print("\nFAILED: %d" % problems.size())
		quit(1)


func _combat_with(card: Dictionary) -> Combat:
	var c := Combat.new()
	c.busted.connect(c.continue_after_bust)
	c.setup([card], 100, GameData.OPPONENTS[0], [])
	c.player.hand = [card]
	c.player.draw_pile = [card]
	c.player.chips = 9
	# setup 内部会走一遍回合初始化，极小概率（随机发牌让庄家一手打光本金）结束时
	# finished 已经是 true —— 这个测试只想验证「卡打完数值对不对」，把它复位。
	c.finished = false
	c.player_turn_active = true
	return c


func _play_one(card: Dictionary, tag: String) -> void:
	for bet in [1, 3]:
		var c := _combat_with(card)
		played += 1
		if not c.play_card(0, bet):
			problems.append("%s：押 %d 打不出去" % [tag, bet])
			continue
		_check(c, "%s（押 %d）" % [tag, bet])


func _check(c: Combat, tag: String) -> void:
	var p = c.player
	if is_nan(float(p.multiplier)) or is_inf(float(p.multiplier)):
		problems.append("%s：倍率非数" % tag)
	if float(p.multiplier) < 0.0:
		problems.append("%s：倍率是负的（%.2f）" % [tag, p.multiplier])
	if p.chips < 0:
		problems.append("%s：筹码是负的（%d）" % [tag, p.chips])
	if p.bankroll < 0 or p.bankroll > p.max_bankroll:
		problems.append("%s：本金越界（%d/%d）" % [tag, p.bankroll, p.max_bankroll])
	if c.player_expected_cash() < 0:
		problems.append("%s：伤害是负的" % tag)


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		problems.append(msg)
