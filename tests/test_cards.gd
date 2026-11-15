extends SceneTree

# 卡的实例模型自检：等级 / 词条能不能从头跟到尾。
#   godot --headless --path . --script res://tests/test_cards.gd

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")
const Profile = preload("res://scripts/profile.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _init() -> void:
	print("== 卡池完整性 ==")
	for id in GameData.CARDS:
		var c: Dictionary = GameData.CARDS[id]
		var ok := c.has("name") and c.has("desc") and c.has("tier") and c.has("tags")
		if not ok:
			check(false, "%s 字段不全" % id)
		# 长说明不再放在卡数据里：三级数值由 CARD_DESC 生成，玩法说明在 CARD_STRATEGY
		if not GameData.CARD_DESC.has(id):
			check(false, "%s 缺三级文案" % id)
		if GameData.card_strategy(str(id)) == "":
			check(false, "%s 缺玩法说明" % id)
		var body := GameData.codex_body(str(id))
		if not ("Lv1" in body and "Lv3" in body):
			check(false, "%s 的图鉴正文没有三级对比" % id)
	check(GameData.CARDS.size() == 36, "共 36 张卡（实际 %d）" % GameData.CARDS.size())

	print("== 实例化 ==")
	var a := GameData.make_card("press", 2, "lone")
	check(a["id"] == "press" and a["lv"] == 2 and a["affix"] == "lone", "make_card 保持等级和词条")
	var mixed := GameData.normalize_deck(["double", GameData.make_card("moat", 3, "relay")])
	check(mixed.size() == 2, "混合数组能正常化")
	check(GameData.card_id(mixed[0]) == "double", "字符串被包成实例")
	check(int(mixed[1]["lv"]) == 3 and str(mixed[1]["affix"]) == "relay", "实例原样保留")
	check(GameData.card_name("press") == GameData.card_name(a), "字符串和实例读到同一个名字")
	check(GameData.card_badge(a) == "Lv2　孤张", "badge 拼装（%s）" % GameData.card_badge(a))

	print("== 改牌组的海克斯保留等级/词条 ==")
	var deck := [GameData.make_card("press", 2, "lone"), "press", "guard"]
	var swapped := GameData.transform_deck(deck, "swap_strike")
	check(GameData.card_id(swapped[0]) == "double", "压注被换成加倍")
	check(int(swapped[0]["lv"]) == 2 and str(swapped[0]["affix"]) == "lone",
		"换卡后等级和词条没丢")

	print("== 实例能走完一场战斗 ==")
	var c := Combat.new()
	c.busted.connect(c.continue_after_bust)
	c.setup(deck, GameData.PLAYER_START_BANKROLL, GameData.OPPONENTS[0], [])
	var saw_instance := false
	var guard := 0
	while not c.finished and guard < 500:
		guard += 1
		if c.player_turn_active:
			if c.player.hand.size() > 0 and c.player.chips >= 1:
				var card = c.player.hand[0]
				if card is Dictionary and card.has("id"):
					saw_instance = true
				c.play_card(0, 1)
			else:
				c.end_player_turn()
	check(saw_instance, "手里的牌是实例（有 id 字段）")
	check(c.finished, "战斗正常结束")
	check(c.player_won or c.player.bankroll <= 0, "有明确的胜负结果")

	print("== 词条真的生效 ==")
	# 硬提：不给倍率，改兑现系数 +0.10
	var h := _solo_fight(GameData.make_card("press", 1, "harden"))
	check(is_equal_approx(h.player.multiplier, 1.0), "硬提：倍率没涨（%.2f）" % h.player.multiplier)
	check(h.player.cash_bonus >= 0.10 - 0.001, "硬提：兑现系数 +0.10（%.2f）" % h.player.cash_bonus)

	# 接力：下一张牌不花筹码
	var r := _solo_fight(GameData.make_card("press", 1, "relay"))
	check(r.player.next_free, "接力：下一张牌免费")

	# 变币：涨幅减半，但拿回 3 筹码（起手 3，打出花 1，拿回 3 → 5）
	var c_affix := _solo_fight(GameData.make_card("press", 1, "convert_chip"))
	check(c_affix.player.chips == 5, "变币：筹码 3→5（实际 %d）" % c_affix.player.chips)

	print("== 每张卡都是唯一实例 ==")
	var u1 := GameData.make_card("press")
	var u2 := GameData.make_card("press")
	check(GameData.card_uid(u1) != GameData.card_uid(u2), "同名的两张卡 uid 不同")
	check(GameData.card_uid(GameData.normalize("press")) > 0, "字符串正常化后有 uid")

	print("== 卡价 ==")
	# 定价 = 稀有度：档位 40/80/140，等级 ×1/×3/×9，词条 ×1.45
	check(GameData.card_price(GameData.make_card("press")) == 40, "小注 40")
	check(GameData.card_price(GameData.make_card("hedge")) == 80, "中注 80")
	check(GameData.card_price(GameData.make_card("double")) == 140, "重注 140")
	check(GameData.card_price(GameData.make_card("press", 2)) == 120, "Lv2 = 3 张的价（120）")
	check(GameData.card_price(GameData.make_card("press", 3)) == 360, "Lv3 = 9 张的价（360）")
	check(GameData.card_price(GameData.make_card("press", 1, "lone")) == 58, "带词条 ×1.45（58）")
	check(GameData.card_price(GameData.make_card("double", 1, "lone")) == 203, "重注带词条 203")
	# 词条在三个档位上的相对加价必须一致
	var r1 := float(GameData.card_price(GameData.make_card("press", 1, "lone"))) / 40.0
	var r2 := float(GameData.card_price(GameData.make_card("hedge", 1, "lone"))) / 80.0
	var r3 := float(GameData.card_price(GameData.make_card("double", 1, "lone"))) / 140.0
	check(absf(r1 - r2) < 0.05 and absf(r2 - r3) < 0.05,
		"词条加价在三个档位上一致（%.2f / %.2f / %.2f）" % [r1, r2, r3])

	print("== 卡店货架：只卖裸卡 ==")
	# 词条只能靠打 Boss 掉落，卡店买不到
	var shelves := 800
	var samples := 0
	var with_affix := 0
	var lv2 := 0
	var bad_size := 0
	for s in shelves:
		var stock := GameData.roll_shop_stock(GameData.SHOP_SLOTS)
		if stock.size() != GameData.SHOP_SLOTS:
			bad_size += 1
		for card in stock:
			samples += 1
			if GameData.card_affix(card) != "":
				with_affix += 1
			if GameData.card_lv(card) == 2:
				lv2 += 1
	check(with_affix == 0, "%d 张货架卡里没有一张带词条（实际 %d）" % [samples, with_affix])
	check(bad_size == 0, "货架永远是 %d 格（异常 %d 次）" % [GameData.SHOP_SLOTS, bad_size])
	var rate := float(lv2) / float(samples)
	check(absf(rate - GameData.SHOP_LV2_CHANCE) < 0.04,
		"Lv2 出现率 %.1f%%（设定 %.0f%%）" % [rate * 100.0, GameData.SHOP_LV2_CHANCE * 100.0])

	# 战利品是另一个方向：还会出词条，Lv2 也比卡店大方
	var loot_affix := 0
	var loot_lv2 := 0
	for i in 2000:
		var card := GameData.roll_loot_card()
		if GameData.card_affix(card) != "":
			loot_affix += 1
		if GameData.card_lv(card) == 2:
			loot_lv2 += 1
	check(loot_affix > 400, "战利品仍然出词条（2000 张里 %d 张）" % loot_affix)
	check(loot_lv2 > 500, "战利品仍然出 Lv2（2000 张里 %d 张）" % loot_lv2)
	check(GameData.SHOP_LV2_CHANCE < GameData.LOOT_LV2_CHANCE,
		"卡店比战利品更抠（%.0f%% < %.0f%%）" % [
			GameData.SHOP_LV2_CHANCE * 100.0, GameData.LOOT_LV2_CHANCE * 100.0])

	print("== 收藏 / 牌组规则 ==")
	Profile.reset()
	check(Profile.collection.is_empty(), "收藏初始为空")
	var starter := GameData.normalize_deck(GameData.STARTER_DECKS[0]["cards"])
	Profile.active_deck = starter.duplicate()
	Profile.add_to_collection(starter)
	check(Profile.collection.size() == 9, "起始 9 张进收藏")
	check(Profile.in_active_deck(starter[0]), "同 uid 的卡能被认出来")
	check(Profile.same_name_count("press") == 3, "加注牌组里有 3 张压注")
	check(Profile.deck_ready(), "牌组凑满 9 张")

	Profile.lose_active_deck()
	check(Profile.collection.is_empty(), "破产后收藏清空")
	check(Profile.active_deck.is_empty(), "破产后牌组清空")

	print("== 预览 == 真实结算 ==")
	var cases := [
		["press", ""], ["squeeze", ""], ["guard", ""], ["greedy", ""],
		["press", "harden"], ["press", "convert_chip"], ["double", ""],
	]
	for pair in cases:
		var cid: String = pair[0]
		var card := GameData.make_card(cid, 1, str(pair[1]))
		var cb := _prepare(card)
		var before_mult: float = cb.player.multiplier
		var before_chips: int = cb.player.chips
		var p := cb.preview_play(0, 1)
		check(not p.is_empty(), cid + " 有预览结果")
		check(is_equal_approx(cb.player.multiplier, before_mult) and cb.player.chips == before_chips,
			cid + " 预览没有改动状态")
		cb.play_card(0, 1)
		check(is_equal_approx(cb.player.multiplier, float(p["after"]["multiplier"])),
			cid + " 倍率和预览一致（%.2f vs %.2f）" % [cb.player.multiplier, p["after"]["multiplier"]])
		check(cb.player.chips == int(p["after"]["chips"]),
			cid + " 筹码和预览一致（%d vs %d）" % [cb.player.chips, p["after"]["chips"]])
		check(cb.player.insurance == int(p["after"]["insurance"]), cid + " 保险和预览一致")

	print("== 点数：0 筹码也能打出押 3 ==")
	var pf := _prepare(GameData.make_card("press"))
	pf.player.chips = 0
	pf.player.next_free = true
	check(pf.play_card(0, 3), "0 筹码 + 点数：牌能打出去")
	check(is_equal_approx(pf.player.multiplier, 7.0), "吃到押 3 的 +6（%.1f）" % pf.player.multiplier)
	check(pf.player.chips == 0, "筹码没被扣")

	if fails == 0:
		print("\nALL PASS")
	else:
		print("\n%d FAILED" % fails)
	quit()


# 摆好一局但先不出牌（can_bust=false 让断言稳定，否则 10% 爆率会让效果不生效）
func _prepare(card: Dictionary) -> Combat:
	var c := Combat.new()
	c.busted.connect(c.continue_after_bust)
	c.setup([card], GameData.PLAYER_START_BANKROLL, GameData.OPPONENTS[0], [])
	c.player.can_bust = false
	c.player.discard_pile.clear()
	c.player.draw_pile = [card]
	c.player.hand = [card]
	c.player.chips = 3   # 留出空间，别被筹码上限截断
	return c


func _solo_fight(card: Dictionary) -> Combat:
	var c := _prepare(card)
	c.play_card(0, 1)
	return c
