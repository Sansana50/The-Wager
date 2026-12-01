extends SceneTree

# 奖励系统自检：升星台 / 加权掉落 / 深潜阶梯 / 当铺
#   godot --headless --path . --script res://tests/test_rewards.gd

const GameData = preload("res://scripts/game_data.gd")
const Profile = preload("res://scripts/profile.gd")
const Combat = preload("res://scripts/combat.gd")

const NORMAL := GameData.MODE_NORMAL
const ROOKIE := GameData.MODE_ROOKIE
const HARD := GameData.MODE_HARD

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _init() -> void:
	_test_upgrade()
	_test_weighted_loot()
	_test_deep_ladder()
	_test_sell()
	_test_deck_fill()
	_test_new_augments()
	_test_pawn()

	if fails == 0:
		print("\nALL PASS")
	else:
		print("\n%d FAILED" % fails)
	quit()


# ------------------------------------------------------------
#  升星台：价格 = 差价
# ------------------------------------------------------------
func _test_upgrade() -> void:
	print("== 升星台：价格 = 差价 ==")
	check(Profile.upgrade_cost(GameData.make_card("press", 1)) == 80, "小注 Lv1→Lv2 要 80")
	check(Profile.upgrade_cost(GameData.make_card("hedge", 1)) == 160, "中注 Lv1→Lv2 要 160")
	check(Profile.upgrade_cost(GameData.make_card("double", 1)) == 280, "重注 Lv1→Lv2 要 280")
	check(Profile.upgrade_cost(GameData.make_card("press", 2)) == 240, "小注 Lv2→Lv3 要 240")
	check(Profile.upgrade_cost(GameData.make_card("hedge", 2)) == 480, "中注 Lv2→Lv3 要 480")
	check(Profile.upgrade_cost(GameData.make_card("double", 2)) == 840, "重注 Lv2→Lv3 要 840")
	check(Profile.upgrade_cost(GameData.make_card("press", 3)) == 0, "Lv3 已经满级")

	# 不变式：买一张 + 升一级 = 直接买高一级的价。这就是「金币替代运气」
	for id in ["press", "hedge", "double"]:
		for affix in ["", "lone"]:
			var c1 := GameData.make_card(str(id), 1, str(affix))
			var c2 := GameData.make_card(str(id), 2, str(affix))
			var c3 := GameData.make_card(str(id), 3, str(affix))
			check(GameData.card_price(c1) + Profile.upgrade_cost(c1) == GameData.card_price(c2),
				"%s%s：买 Lv1 + 升 Lv2 = Lv2 的价" % [str(id), "带词条" if str(affix) != "" else ""])
			check(GameData.card_price(c2) + Profile.upgrade_cost(c2) == GameData.card_price(c3),
				"%s%s：买 Lv2 + 升 Lv3 = Lv3 的价" % [str(id), "带词条" if str(affix) != "" else ""])

	print("== 升星真的花掉钱 ==")
	Profile.reset()
	var card := GameData.make_card("press", 1, "")
	Profile.collection = [card]
	Profile.active_deck = [GameData.normalize(card)]
	var bank0: int = Profile.bank
	check(Profile.upgrade_card(GameData.card_uid(card)), "升星成功")
	check(Profile.bank == bank0 - 80, "扣了 80（%d → %d）" % [bank0, Profile.bank])
	check(GameData.card_lv(Profile.collection[0]) == 2, "收藏里那张升到 Lv2")
	check(GameData.card_lv(Profile.active_deck[0]) == 2, "卡组里同一张也跟着升到 Lv2")

	print("== 钱不够就升不了 ==")
	Profile.reset()
	Profile.collection = [GameData.make_card("double", 1, "")]
	Profile.bank = 100
	var lv_before := GameData.card_lv(Profile.collection[0])
	check(not Profile.upgrade_card(GameData.card_uid(Profile.collection[0])), "100 金升不了 280 的重注")
	check(Profile.bank == 100 and GameData.card_lv(Profile.collection[0]) == lv_before,
		"失败时钱和等级都没动")


# ------------------------------------------------------------
#  加权掉落：契合你的流派
# ------------------------------------------------------------
func _test_weighted_loot() -> void:
	print("== 掉落按牌组流派加权 ==")
	# 「压」类 9 张的牌组
	var press_deck: Array = []
	for i in 9:
		press_deck.append(GameData.make_card("press", 1, ""))

	var hit_empty := 0
	var hit_press := 0
	var n := 800
	for i in n:
		if _is_press(GameData.roll_loot_card(false, NORMAL, [], 0)):
			hit_empty += 1
		if _is_press(GameData.roll_loot_card(false, NORMAL, press_deck, 0)):
			hit_press += 1
	var r_empty := float(hit_empty) / float(n)
	var r_press := float(hit_press) / float(n)
	print("    无牌组 %.1f%%　压类牌组 %.1f%%" % [r_empty * 100.0, r_press * 100.0])
	check(r_press > r_empty + 0.15,
		"压类牌组更容易抽到压类卡（%.1f%% → %.1f%%）" % [r_empty * 100.0, r_press * 100.0])
	check(r_press > 0.40, "加权后压类出现率超过 40%%（实际 %.1f%%）" % (r_press * 100.0))

	print("== 同名已满 3 张的卡照样进池（它是合成素材）==")
	# 曾经的错误实现把这种卡剔出池子。3 张只是「卡组里最多放几张」，
	# 同名卡恰恰是合成素材，而且通常正是你最核心的那张牌。
	var three: Array = []
	for i in 3:
		three.append(GameData.make_card("press", 1, ""))
	for i in 6:
		three.append(GameData.make_card("guard", 1, ""))
	var got_press := 0
	var got_any_press_tag := 0
	for i in 600:
		var card := GameData.roll_loot_card(false, NORMAL, three, 0)
		if GameData.card_id(card) == "press":
			got_press += 1
		if GameData.card_tags(card).has("压"):
			got_any_press_tag += 1
	print("    压注（已满 3 张）出现 %d/600，压类合计 %d/600" % [got_press, got_any_press_tag])
	check(got_press > 5, "press 已经 3 张，仍然抽得到（%d/600）" % got_press)
	check(got_any_press_tag > 60, "压类没有被剔薄（%d/600）" % got_any_press_tag)


func _is_press(card) -> bool:
	return GameData.card_tags(card).has("压")


# ------------------------------------------------------------
#  深潜质量阶梯
# ------------------------------------------------------------
func _test_deep_ladder() -> void:
	print("== 深潜阶梯 ==")
	var p0 := GameData.loot_profile(NORMAL, 0)
	check(is_equal_approx(float(p0["lv2"]), 0.35) and is_equal_approx(float(p0["affix"]), 0.30)
		and is_equal_approx(float(p0["lv3"]), 0.0), "阶段 1：Lv2 35% / 词条 30% / 无 Lv3")
	var p1 := GameData.loot_profile(NORMAL, 1)
	check(is_equal_approx(float(p1["lv2"]), 1.0), "阶段 2：Lv2 保底")
	check(is_equal_approx(float(p1["affix"]), 0.45), "阶段 2：词条 45%")
	var p3 := GameData.loot_profile(NORMAL, 3)
	check(is_equal_approx(float(p3["affix"]), 1.0), "阶段 4：词条保底")
	check(float(p3["lv3"]) > 0.0, "阶段 4：有 Lv3 概率（%.0f%%）" % (float(p3["lv3"]) * 100.0))
	var p10 := GameData.loot_profile(NORMAL, 10)
	check(is_equal_approx(float(p10["lv3"]), GameData.DEEP_LV3_MAX),
		"很深的时候 Lv3 封顶在 %.0f%%" % (GameData.DEEP_LV3_MAX * 100.0))

	var pr := GameData.loot_profile(ROOKIE, 9)
	check(is_equal_approx(float(pr["lv2"]), 0.0) and is_equal_approx(float(pr["affix"]), 0.0)
		and is_equal_approx(float(pr["lv3"]), 0.0), "新手场深层也只给裸 Lv1")

	print("== 深层真的掉好东西 ==")
	var deep_ok := 0
	var deep_affix := 0
	var deep_lv3 := 0
	for i in 400:
		var c := GameData.roll_loot_card(false, NORMAL, [], 3)
		if GameData.card_lv(c) >= 2:
			deep_ok += 1
		if GameData.card_affix(c) != "":
			deep_affix += 1
		if GameData.card_lv(c) == 3:
			deep_lv3 += 1
	check(deep_ok == 400, "阶段 4 抽 400 次全部 ≥Lv2（%d）" % deep_ok)
	check(deep_affix == 400, "阶段 4 抽 400 次全部带词条（%d）" % deep_affix)
	check(deep_lv3 > 10 and deep_lv3 < 80, "阶段 4 的 Lv3 概率落在 10%%~45%% 区间（%d/400）" % deep_lv3)

	var rookie_plain := 0
	for i in 200:
		var c := GameData.roll_loot_card(true, ROOKIE, [], 9)
		if GameData.card_lv(c) == 1 and GameData.card_affix(c) == "":
			rookie_plain += 1
	check(rookie_plain == 200, "新手场就算在阶段 10 也只出裸 Lv1（%d/200）" % rookie_plain)

	print("== 困难场更深 ==")
	var ph := GameData.loot_profile(HARD, 0)
	check(is_equal_approx(float(ph["lv2"]), 0.80), "困难场阶段 1 就是 Lv2 80%")
	check(is_equal_approx(float(GameData.loot_profile(HARD, 1)["lv3"]), 0.15),
		"困难场阶段 2 起 Lv3 15%")
	check(float(GameData.loot_profile(HARD, 3)["lv3"]) >= 0.31 - 0.001,
		"困难场阶段 4 Lv3 已到 31%")
	check(is_equal_approx(float(GameData.loot_profile(HARD, 3)["affix"]), 1.0),
		"困难场阶段 4 起词条必出")


# ------------------------------------------------------------
#  卖卡：收藏减肥
# ------------------------------------------------------------
func _test_sell() -> void:
	print("== 卖卡：收藏减肥 ==")
	Profile.reset()
	var keep := GameData.make_card("press", 1, "")
	var dump := GameData.make_card("double", 1, "")
	Profile.collection = [keep, dump]
	Profile.active_deck = [GameData.normalize(keep)]
	var bank_before: int = Profile.bank
	check(Profile.sell_price(dump) == 42, "重注卖 42（140 的 30%）")
	check(not Profile.can_sell(GameData.card_uid(keep)), "卡组里的牌不能卖")
	check(Profile.can_sell(GameData.card_uid(dump)), "收藏里的牌可以卖")
	check(Profile.sell_card(GameData.card_uid(dump)), "卖掉了")
	check(Profile.collection.size() == 1, "收藏少了一张")
	check(Profile.bank == bank_before + 42, "钱进账 42（%d → %d）" % [bank_before, Profile.bank])
	check(not Profile.sell_card(GameData.card_uid(keep)), "卡组里的牌卖不掉")


# ------------------------------------------------------------
#  自动补牌组：同名上限
# ------------------------------------------------------------
func _test_deck_fill() -> void:
	print("== 同名上限是全局规则：起始牌组也守 ==")
	for d in GameData.STARTER_DECKS:
		check(Profile.deck_is_legal(GameData.normalize_deck(d["cards"])),
			"起始牌组「%s」合法" % str(d["name"]))
	check(Profile.deck_is_legal(GameData.normalize_deck(GameData.PLAYER_STARTING_DECK)),
		"基准牌组合法")

	print("== 自动补牌组不会拼出违规牌组 ==")
	Profile.reset()
	# 四张压注 + 三种别的卡：凑得出合法 9 张（3 压 + 3 护 + 3 洗码）
	var many: Array = []
	for i in 4:
		many.append(GameData.make_card("press", 1, ""))
	for i in 3:
		many.append(GameData.make_card("guard", 1, ""))
	for i in 3:
		many.append(GameData.make_card("skim", 1, ""))
	for i in 2:
		many.append(GameData.make_card("point", 1, ""))
	Profile.collection = many
	Profile.active_deck = []
	check(Profile.ensure_deck_ready(), "12 张收藏能自动凑出牌组")
	var press_n := 0
	for c in Profile.active_deck:
		if GameData.card_id(c) == "press":
			press_n += 1
	check(Profile.deck_is_legal(Profile.active_deck), "自动拼出来的是合法牌组")
	check(press_n == Profile.MAX_SAME_CARD,
		"第 4 张压注被挡住了（实际 %d 张）" % press_n)

	print("== 已经违规的牌组会被重拼 ==")
	Profile.collection = many
	Profile.active_deck = GameData.normalize_deck([
		"press", "press", "press", "press", "guard", "guard", "guard", "skim", "skim"])
	check(not Profile.deck_is_legal(Profile.active_deck), "（构造出的 4 压注牌组确实违规）")
	check(Profile.ensure_deck_ready(), "重拼成功")
	check(Profile.deck_is_legal(Profile.active_deck), "重拼之后合法")

	print("== 凑不出合法牌组时不硬拼 ==")
	Profile.reset()
	var two: Array = []
	for i in 5:
		two.append(GameData.make_card("press", 1, ""))
	for i in 4:
		two.append(GameData.make_card("guard", 1, ""))
	Profile.collection = two
	Profile.active_deck = []
	check(not Profile.ensure_deck_ready(),
		"只有两种卡（每种最多 3 张）→ 返回 false，交给玩家选起始牌组")


# ------------------------------------------------------------
#  新海克斯：深口袋 / 金库 / 抽水机 / 转行不降级 / 池子过滤 / 锻炉
# ------------------------------------------------------------
func _test_new_augments() -> void:
	print("== 转行不降级 ==")
	var lv3: Array = []
	for id in GameData.PLAYER_STARTING_DECK:
		lv3.append(GameData.make_card(str(id), 3, ""))
	check(GameData.deck_avg_level(lv3) == 3, "Lv3 牌组的平均等级是 3")
	for id in ["to_poor", "to_tempo"]:
		var out := GameData.transform_deck(lv3, str(id))
		var all3 := out.size() == 9
		for c in out:
			if GameData.card_lv(c) != 3:
				all3 = false
		check(all3, "%s 换出来的 9 张牌都维持在 Lv3" % str(GameData.AUGMENTS[id]["name"]))
	var allin_out := GameData.transform_deck(lv3, "add_allin")
	var lvs: Array = []
	for c in allin_out:
		lvs.append(GameData.card_lv(c))
	check(not lvs.has(1), "赌徒不会再塞 Lv1 的孤注（%s）" % str(lvs))

	print("== 深口袋：按阶段加伤害 ==")
	var plain := _fight_with(GameData.PLAYER_STARTING_DECK, [], 0)
	var deep := _fight_with(GameData.PLAYER_STARTING_DECK, ["deep_pocket"], 4)
	check(is_equal_approx(plain.player.damage_mult, 1.0), "没海克斯时伤害乘区是 1.0")
	check(is_equal_approx(deep.player.damage_mult, 1.4),
		"阶段 5 时乘区 1.4（%.2f）" % deep.player.damage_mult)
	check(deep.player_expected_cash() > plain.player_expected_cash(),
		"伤害真的变高了（%d > %d）" % [deep.player_expected_cash(), plain.player_expected_cash()])
	var deep9 := _fight_with(GameData.PLAYER_STARTING_DECK, ["deep_pocket"], 9)
	check(is_equal_approx(deep9.player.damage_mult, 1.4), "再深也封顶在 1.4")

	print("== 金库：每回合前 2 次押注成功率 +10% ==")
	var vault := _fight_with(GameData.PLAYER_STARTING_DECK, ["vault"], 0)
	var plain_bust := _fight_with(GameData.PLAYER_STARTING_DECK, [], 0)
	plain_bust.player.bets_this_turn = 0
	check(absf(plain_bust.player.next_bust_chance(3) - 0.35) < 0.0001,
		"没海克斯时押 3 是 35%")
	vault.player.bets_this_turn = 0
	check(absf(vault.player.next_bust_chance(3) - 0.25) < 0.0001, "第 1 次押 3 只要 25%")
	vault.player.bets_this_turn = 1
	check(absf(vault.player.next_bust_chance(3) - 0.25) < 0.0001, "第 2 次也是 25%")
	vault.player.bets_this_turn = 2
	check(absf(vault.player.next_bust_chance(3) - 0.35) < 0.0001, "第 3 次回到 35%")
	check(vault.player.chip_gain_mult == 2, "给筹码的卡仍然翻倍")

	print("== 抽水机：每回合第一张牌免费 ==")
	var pumped := _fight_with(GameData.PLAYER_STARTING_DECK, ["pump"], 0)
	check(pumped.player.hand_size == 4, "手牌 4 张（%d）" % pumped.player.hand_size)
	check(pumped.player.free_charges >= 1 and pumped.player.next_free,
		"第一张牌有免费额度（%d）" % pumped.player.free_charges)

	print("== 海克斯池按档位过滤 ==")
	var normal_pool := GameData.augment_pool(GameData.MODE_NORMAL)
	var rookie_pool := GameData.augment_pool(GameData.MODE_ROOKIE)
	check(normal_pool.has("policy"), "普通场能抽到保单")
	check(not rookie_pool.has("policy"), "新手场抽不到保单（那里本来就不丢牌组）")
	check(rookie_pool.size() == normal_pool.size() - 1,
		"新手场少一个（%d vs %d）" % [rookie_pool.size(), normal_pool.size()])

	print("== 锻炉：撤离时免费升一张 ==")
	Profile.reset()
	var deck := GameData.normalize_deck(GameData.PLAYER_STARTING_DECK)
	Profile.collection = deck.duplicate()
	Profile.active_deck = deck.duplicate()
	var before := 0
	for c in Profile.collection:
		before += GameData.card_lv(c)
	var forged := Profile.free_upgrade_random(Profile.active_deck)
	var after := 0
	for c in Profile.collection:
		after += GameData.card_lv(c)
	check(not forged.is_empty(), "随机升了一张（%s）" % GameData.card_name(forged))
	check(after == before + 1, "总等级 +1（%d → %d）" % [before, after])

	# 全部满级时不该崩
	Profile.reset()
	var maxed: Array = []
	for id in GameData.PLAYER_STARTING_DECK:
		maxed.append(GameData.make_card(str(id), 3, ""))
	Profile.collection = maxed.duplicate()
	Profile.active_deck = maxed.duplicate()
	check(Profile.free_upgrade_random(Profile.active_deck).is_empty(), "全满级时返回空，不报错")


func _fight_with(deck: Array, augments: Array, depth: int) -> Combat:
	var c := Combat.new()
	c.busted.connect(c.continue_after_bust)
	c.setup(GameData.normalize_deck(deck), 100, GameData.OPPONENTS[0], augments, depth)
	return c


# ------------------------------------------------------------
#  当铺
# ------------------------------------------------------------
func _test_pawn() -> void:
	print("== 当铺：破产不是清档 ==")
	Profile.reset()
	var deck := GameData.normalize_deck(GameData.PLAYER_STARTING_DECK)
	Profile.collection = deck.duplicate()
	Profile.active_deck = deck.duplicate()
	Profile.bank = 1000

	Profile.pawn_active_deck()
	check(Profile.pawn.size() == 9, "9 张进了当铺（%d）" % Profile.pawn.size())
	check(Profile.collection.is_empty(), "收藏里拿走了")
	check(Profile.active_deck.is_empty(), "卡组清空")
	check(Profile.pawn_locked, "刚押上的先锁住（下一局才能赎）")
	check(not Profile.can_redeem(0), "锁着的时候赎不了")

	Profile.unlock_pawn()
	var price := Profile.pawn_price(Profile.pawn[0])
	check(price >= 1, "赎回价 %d" % price)
	var expect := int(round(float(GameData.card_price(Profile.pawn[0])) * 0.6))
	check(price == expect, "赎回价 = 卡价 60%%（%d）" % price)

	var bank0: int = Profile.bank
	var size0: int = Profile.pawn.size()
	check(Profile.redeem_from_pawn(0), "解锁之后能赎")
	check(Profile.pawn.size() == size0 - 1, "当铺少了一张")
	check(Profile.collection.size() == 1, "回到收藏里了")
	check(Profile.bank == bank0 - price, "扣了 %d（%d → %d）" % [price, bank0, Profile.bank])

	print("== 骰子判定：骰面点数决定结果，不是装饰 ==")
	check(GameData.dice_point(0.999) == 1, "掷出接近 1.0 → 骰面 01")
	check(GameData.dice_point(0.0) == 99, "掷出 0.0 → 骰面 99")
	check(GameData.dice_point(0.35) == 65, "掷出 0.35 → 骰面 65")
	# 三档：骰面 ≤ 成功率 就是成功，和押注卡片上的百分比同向
	for bet in [1, 2, 3]:
		var rate := 1.0 - float(Combat.BASE_BET_BUST[bet - 1])
		check(GameData.dice_point(rate) <= int(round(rate * 100.0)),
			"押 %d：骰面 %d ≤ %d%% → 成功" % [bet, GameData.dice_point(rate), int(round(rate * 100.0))])

	var d1 := Combat.new()
	d1.setup(GameData.normalize_deck(GameData.PLAYER_STARTING_DECK), 100, GameData.OPPONENTS[0], [])
	d1.player.can_bust = true
	d1.player.chips = 9
	d1.player.hand = [GameData.make_card("press", 1, "")]
	d1.forced_bet_roll = 0.999
	d1.play_card(0, 3)
	check(not d1.last_bet_busted, "掷出 0.999 → 没爆")
	check(absf(d1.last_bet_roll - 0.999) < 0.0001, "战斗记录的掷出值和骰子一致")
	check(d1.last_bet_chance > 0.0, "记录了这一手的爆率（%.2f）" % d1.last_bet_chance)

	var d2 := Combat.new()
	d2.setup(GameData.normalize_deck(GameData.PLAYER_STARTING_DECK), 100, GameData.OPPONENTS[0], [])
	d2.player.can_bust = true
	d2.player.chips = 9
	d2.player.hand = [GameData.make_card("press", 1, "")]
	d2.forced_bet_roll = 0.0
	d2.play_card(0, 3)
	check(d2.last_bet_busted, "掷出 0.0 → 必爆")
	check(absf(d2.last_bet_roll) < 0.0001, "记录的掷出值是 0.0")
	check(d2.forced_bet_roll < 0.0, "用掉之后就把强制值清掉了")

	print("== 钱不够赎不回来 ==")
	Profile.bank = 0
	check(not Profile.can_redeem(0), "0 金赎不了")
	check(not Profile.redeem_from_pawn(0), "赎回失败")
	check(Profile.pawn.size() == size0 - 1, "当铺的东西还在（不会消失）")
