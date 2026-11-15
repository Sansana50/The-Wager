extends SceneTree

# 不变式测试（随机对局）：不关心胜负，只关心「怎么打都不该出现非法状态」。
#   godot --headless --path . --script res://tests/test_invariants.gd
#
# 这类测试抓的是「某个海克斯 / 某个词条 / 某张卡在本回合叠加之后把数值搞崩」，
# 而不是「为什么这局输了」。抓到之后报告前 10 条。

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")

const BATTLES := 150
const MAX_STEPS := 800

var problems: Array[String] = []


func _init() -> void:
	seed(20260101)   # 固定种子：一样能覆盖随机组合，但结果可复现

	var finished := 0
	for n in BATTLES:
		var deck := _random_deck()
		var opp: Dictionary = GameData.OPPONENTS[randi() % GameData.OPPONENTS.size()].duplicate(true)
		var augs := _random_augments()

		var c := Combat.new()
		c.busted.connect(c.continue_after_bust)
		c.setup(deck, 100, opp, augs)
		c.player.max_bankroll = 100

		var steps := 0
		while not c.finished and steps < MAX_STEPS:
			steps += 1
			if not c.player_turn_active:
				break
			_check(c, "第 %d 局" % n)
			if c.player.hand.is_empty():
				c.end_player_turn()
				continue
			var idx := randi() % c.player.hand.size()
			var bet := 1 + randi() % 3
			if not c.play_card(idx, bet):
				c.end_player_turn()
		if steps >= MAX_STEPS:
			problems.append("第 %d 局：%d 步还没结束（可能死循环）" % [n, MAX_STEPS])
		else:
			finished += 1
		_check(c, "第 %d 局结束" % n)

	print("== 随机对局 ==")
	print("    跑了 %d 局，正常结束 %d 局" % [BATTLES, finished])
	check(finished == BATTLES, "每一局都能在 %d 步内结束（%d/%d）" % [MAX_STEPS, finished, BATTLES])

	_report()


func _check(c: Combat, tag: String) -> void:
	var p = c.player
	var d = c.dealer

	if is_nan(float(p.multiplier)) or is_inf(float(p.multiplier)):
		problems.append("%s：玩家倍率是非数（%s）" % [tag, str(p.multiplier)])
	if float(p.multiplier) < 0.0:
		problems.append("%s：玩家倍率是负的（%.2f）" % [tag, p.multiplier])
	if p.chips < 0:
		problems.append("%s：玩家筹码是负的（%d）" % [tag, p.chips])
	# 筹码**可以**超上限：「透支」卡面写着「可超上限」，一回合能靠它超额打牌。
	# 这里只兜一个防跑飞的界（上限 + 3 张 Lv3 透支）。
	if p.chips > p.chip_cap + 30:
		problems.append("%s：玩家筹码离谱地超上限（%d > %d）" % [tag, p.chips, p.chip_cap])
	if p.bankroll < 0:
		problems.append("%s：玩家本金是负的（%d）" % [tag, p.bankroll])
	if p.bankroll > p.max_bankroll:
		problems.append("%s：玩家本金超过上限（%d > %d）" % [tag, p.bankroll, p.max_bankroll])
	if d.bankroll < 0:
		problems.append("%s：庄家本金是负的（%d）" % [tag, d.bankroll])
	if is_nan(float(d.multiplier)) or float(d.multiplier) < 0.0:
		problems.append("%s：庄家倍率异常（%s）" % [tag, str(d.multiplier)])

	for bet in [1, 2, 3]:
		var ch := p.next_bust_chance(bet)
		if ch < 0.0 or ch > 1.0:
			problems.append("%s：押 %d 的爆率越界（%.2f）" % [tag, bet, ch])

	var dmg := c.player_expected_cash()
	if dmg < 0:
		problems.append("%s：预计收手伤害是负的（%d）" % [tag, dmg])


func _random_deck() -> Array:
	var ids: Array = GameData.CARDS.keys()
	var out: Array = []
	for i in 9:
		var card := GameData.make_card(str(ids[randi() % ids.size()]),
			1 + randi() % GameData.MAX_LV, "")
		# 三成概率挂个词条
		if randf() < 0.3:
			var affixes: Array = GameData.AFFIXES.keys()
			card = GameData.make_card(GameData.card_id(card), GameData.card_lv(card),
				str(affixes[randi() % affixes.size()]))
		out.append(card)
	return out


func _random_augments() -> Array:
	var pool: Array = GameData.augment_pool(GameData.MODE_NORMAL)
	var out: Array = []
	var n := randi() % 3
	for i in n:
		var id := str(pool[randi() % pool.size()])
		if not out.has(id):
			out.append(id)
	return out


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		problems.append(msg)


func _report() -> void:
	if problems.is_empty():
		print("\nALL PASS")
		quit(0)
		return
	print("\n== 发现 %d 个问题（前 10 条）==" % problems.size())
	for i in mini(10, problems.size()):
		print("  - " + problems[i])
	print("\nFAILED: %d" % problems.size())
	quit(1)
