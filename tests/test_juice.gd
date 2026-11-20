extends SceneTree

# 手感层自检：界面上的数字必须和战斗层真的算出来的一致。
# 这是手感层唯一有正确性风险的地方 —— 动画可以难看，但「收手 N 伤害」不能骗人。
#   godot --headless --path . --script res://tests/test_juice.gd

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")
const Gambler = preload("res://scripts/gambler.gd")
const Juice = preload("res://scripts/juice.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


# main.gd 里 _damage_at 用的就是这个式子，必须和 combat 的结果完全一致
# （深口袋这类海克斯靠 damage_mult 放大伤害，漏了它界面就会少报）
func display_damage(combat: Combat, m: float) -> int:
	return int(round(combat.player_cash_factor() * m * m * combat.player.damage_mult))


func _init() -> void:
	print("== 界面公式 vs 战斗层 ==")
	var deck := GameData.normalize_deck(GameData.STARTER_DECKS[0]["cards"])
	var c := Combat.new()
	c.busted.connect(c.continue_after_bust)
	c.setup(deck, GameData.PLAYER_START_BANKROLL, GameData.OPPONENTS[0], [])
	# 关掉爆牌：这里只想校验「显示值 == 真实伤害」，
	# 爆牌会让每次跑抽到的状态点数忽多忽少，带来假失败。
	c.player.can_bust = false

	var checked := 0
	var guard := 0
	while not c.finished and guard < 400:
		guard += 1
		if not c.player_turn_active:
			continue
		# 每一步都验：显示值 == 实际将打出的伤害
		var real := c.player_expected_cash()
		var shown := display_damage(c, c.player.multiplier)
		if real != shown:
			check(false, "倍率 ×%.2f：显示 %d 伤害，实际 %d" % [c.player.multiplier, shown, real])
		checked += 1
		if c.player.hand.size() > 0 and c.player.chips >= 1:
			c.play_card(0, mini(2, c.player.chips))
		else:
			c.end_player_turn()
	# 战斗长度是随机的（爆牌会提前结束回合），所以这里只要求"抽样够多"，
	# 不要卡一个精确值，否则偶尔会因为爆得太早而假失败。
	check(checked >= 5, "沿途验了 %d 个状态点" % checked)

	print("== 档位涨幅 ==")
	var g := Gambler.new()
	check(g.bet_gain(1) == 1 and g.bet_gain(2) == 3 and g.bet_gain(3) == 6,
		"押 1/2/3 → +%d/+%d/+%d" % [g.bet_gain(1), g.bet_gain(2), g.bet_gain(3)])
	# 手牌是随机发的，所以这里手动塞一张「压注」—— 第一张不一定是加倍的牌
	var c2 := Combat.new()
	c2.busted.connect(c2.continue_after_bust)
	c2.setup(deck, GameData.PLAYER_START_BANKROLL, GameData.OPPONENTS[0], [])
	c2.player.can_bust = false
	c2.player.hand = [GameData.make_card("press")]
	c2.player.chips = 3
	c2.play_card(0, 3)
	print("    押 3 打出后：倍率 ×%.1f（无上限）" % c2.player.multiplier)
	check(is_equal_approx(c2.player.multiplier, 1.0 + float(g.bet_gain(3))),
		"倍率 = 1 + 涨幅 = %.1f（没有上限截断）" % (1.0 + float(g.bet_gain(3))))

	print("== 兑现系数不影响一致性 ==")
	# 硬提（兑现系数 +0.10）之后，两套算法还得对上
	var c3 := Combat.new()
	c3.busted.connect(c3.continue_after_bust)
	c3.setup(deck, GameData.PLAYER_START_BANKROLL, GameData.OPPONENTS[0], [])
	c3.player.can_bust = false
	c3.player.hand = [GameData.make_card("press", 1, "harden")]
	c3.player.chips = 3
	c3.play_card(0, 2)
	check(c3.player_cash_factor() > 0.4, "兑现系数涨到 %.2f" % c3.player_cash_factor())
	check(is_equal_approx(c3.player.multiplier, 1.0), "硬提不给倍率（×%.2f）" % c3.player.multiplier)
	check(display_damage(c3, c3.player.multiplier) == c3.player_expected_cash(),
		"带词条时显示值仍然等于实际伤害（%d）" % c3.player_expected_cash())

	print("== 倍率温度 ==")
	var j := Juice.new()
	check(j.mult_color(1.0) == Juice.C_GOLD, "×1.0 是金色")
	check(j.mult_color(2.5) != j.mult_color(1.0), "×2.5 换色")
	check(j.mult_color(6.0) == Juice.C_HEAT, "×6.0 烫手")
	j.free()

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: ", fails)
	quit(1 if fails > 0 else 0)
