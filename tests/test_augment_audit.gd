extends SceneTree

# 天赋 × 卡牌 联动审计：找「不生效 / 互相覆盖 / 数值越界 / 崩溃」。
#
#   godot --headless --path . --script res://tests/test_augment_audit.gd
#
# 两段：
#   ① 每个天赋单独建一场战斗，检查它改出来的字段是否合理（越界、负值、NaN）；
#   ② 已知会写同一字段的天赋组合，检查是否互相覆盖。

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _deck() -> Array:
	var out: Array = []
	for cid in GameData.CARDS:
		out.append(GameData.make_card(str(cid), 3, ""))
	while out.size() < 9:
		out.append(GameData.make_card("press", 1, ""))
	return out.slice(0, 9)


func _new_combat(ids: Array) -> Combat:
	var c := Combat.new()
	c.setup(_deck(), 200, GameData.OPPONENTS[0], ids)
	return c


# 打几张牌，看会不会崩；不会等动画（无 UI）。
func _play_some(c: Combat, n: int) -> void:
	var guard := 0
	var played := 0
	while played < n and guard < 200 and not c.finished:
		guard += 1
		if not c.player_turn_active:
			break
		if c.player.hand.is_empty() or c.player.chips < 1:
			c.end_player_turn()
			continue
		c.forced_bet_roll = 0.5
		c.play_card(0, 1)
		c.continue_after_bust()
		played += 1


func _init() -> void:
	print("== ① 每个天赋单独应用 ==")
	var bad_fields: Array[String] = []
	for id in GameData.AUGMENTS:
		var c := _new_combat([str(id)])
		var p = c.player
		var name := str(GameData.AUGMENTS[id]["name"])
		# 押注表：三档、递增、都是正数
		var tbl: Array = p.bet_gain_table
		if tbl.size() != 3:
			bad_fields.append("%s bet_gain_table 长度 %d" % [name, tbl.size()])
		else:
			for i in 2:
				if float(tbl[i]) <= 0.0:
					bad_fields.append("%s bet_gain_table[%d]=%s 非正" % [name, i, tbl[i]])
				if float(tbl[i + 1]) < float(tbl[i]):
					bad_fields.append("%s bet_gain_table 不递增 %s" % [name, str(tbl)])
		# 爆率三档必须在 0~1
		for i in 3:
			var v := float(p.bet_bust[i])
			if v < 0.0 or v > 1.0:
				bad_fields.append("%s bet_bust[%d]=%.2f 越界" % [name, i, v])
		# 其它会改的字段
		if p.hand_cap < 1:
			bad_fields.append("%s hand_cap=%d" % [name, p.hand_cap])
		if p.chip_cap < 1:
			bad_fields.append("%s chip_cap=%d" % [name, p.chip_cap])
		if p.max_bankroll < 1:
			bad_fields.append("%s max_bankroll=%d" % [name, p.max_bankroll])
		if p.chips_per_turn < 0:
			bad_fields.append("%s chips_per_turn=%d" % [name, p.chips_per_turn])
		# player_cash 是 Combat 的成员，不是 Gambler 的
		if c.player_cash <= 0.0:
			bad_fields.append("%s player_cash=%.2f" % [name, c.player_cash])
		if is_nan(p.damage_mult) or is_inf(p.damage_mult):
			bad_fields.append("%s damage_mult=%s" % [name, p.damage_mult])
		# 真的打几张牌，看会不会崩
		_play_some(c, 3)
		if is_nan(c.player.multiplier) or is_inf(c.player.multiplier):
			bad_fields.append("%s 打牌后倍率 NaN" % name)
		if c.player.bankroll < 0:
			bad_fields.append("%s 打牌后本金为负" % name)
	check(bad_fields.is_empty(), "38 个天赋单独应用后字段都合理（%d 个问题）" % bad_fields.size())
	for s in bad_fields.slice(0, 12):
		print("      · ", s)

	print("== ② 写同一字段的天赋组合 ==")
	# 押注表：三个天赋都直接赋值 bet_gain_table，后应用的会盖掉先应用的
	var table_pair_ok := true
	for pair in [["double_down", "slow_play"], ["slow_play", "all_in"], ["double_down", "all_in"]]:
		var c := _new_combat(pair)
		var tbl: Array = c.player.bet_gain_table
		# 后一个天赋的表
		var want := []
		match str(pair[1]):
			"slow_play": want = [1, 2, 3]
			"all_in": want = [2, 4, 7]
			"double_down": want = [2, 5, 9]
		if str(tbl) != str(want):
			table_pair_ok = false
			print("      · %s 组合后押注表=%s（期望后一个 %s）" % [str(pair), str(tbl), str(want)])
	check(table_pair_ok,
		"押注表天赋是「后者覆盖前者」—— 所以它们必须互斥（见下一条）")
	# 互斥：拿了其中一个，同组其它不再出现在候选池里
	var after_take := GameData.augment_pool(GameData.MODE_NORMAL, ["double_down"])
	var leaked := []
	for other in ["slow_play", "all_in"]:
		if after_take.has(other):
			leaked.append(other)
	check(leaked.is_empty(), "拿了 double_down 后同组不再出现（%s）" % str(leaked))
	check(GameData.augment_pool(GameData.MODE_NORMAL, []).has("slow_play"),
		"没拿任何押注表天赋时，同组成员正常出现")

	# 加法的字段应该能叠加
	var c2 := _new_combat(["table", "all_in"])
	# 基础手牌上限 6（README / 卡组页顶栏都写这个数）
	check(c2.player.hand_cap == 6 + 2 - 1,
		"hand_cap 可叠加（6 +2 -1 → %d）" % c2.player.hand_cap)
	var c3 := _new_combat(["extra_chip", "tax_free", "slow_play"])
	# 基础每回合回 2 筹码
	check(c3.player.chips_per_turn == 2 + 1 + 1 + 2,
		"chips_per_turn 可叠加（2 +1+1+2 → %d）" % c3.player.chips_per_turn)
	var c4 := _new_combat(["high_odds", "loan"])
	check(is_equal_approx(c4.player_cash, 0.4 + 0.12 + 0.15),
		"player_cash 可叠加（%.2f）" % c4.player_cash)
	var c5 := _new_combat(["stubborn", "insurance_box"])
	check(c5.player.keep_insurance_always, "两个「保留保险」天赋重复设置也安全")

	print("== ③ 牌组类天赋真的改了牌组 ==")
	var deck := _deck()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var swapped: Array = GameData.transform_deck(deck, "swap_strike", rng)
	var has_double := false
	var has_press := false
	for cd in swapped:
		if GameData.card_id(cd) == "double":
			has_double = true
		if GameData.card_id(cd) == "press":
			has_press = true
	check(has_double and not has_press, "swap_strike：压注 → 加倍（%s）" % str(
		[has_double, has_press]))
	var poor: Array = GameData.transform_deck(deck, "to_poor", rng)
	check(poor.size() == 9, "to_poor 产出 9 张（实际 %d）" % poor.size())
	var allin_deck: Array = GameData.transform_deck(deck, "add_allin", rng)
	check(allin_deck.size() == 9, "add_allin 仍是 9 张（实际 %d）" % allin_deck.size())

	print("== ④ 天赋 × 每一张卡：逐对冒烟（38×36）==")
	var pair_bad: Array[String] = []
	var pair_count := 0
	for id in GameData.AUGMENTS:
		for cid in GameData.CARDS:
			pair_count += 1
			var pair_deck: Array = [GameData.make_card(str(cid), 3, "")]
			while pair_deck.size() < 9:
				pair_deck.append(GameData.make_card("press", 1, ""))
			var c := Combat.new()
			c.setup(pair_deck, 200, GameData.OPPONENTS[0], [str(id)])
			c.player.chips = 9
			c.forced_bet_roll = 0.99          # 必不爆，专看「这一手的结算」
			var before_mult: float = c.player.multiplier
			var before_ins: int = c.player.insurance
			c.play_card(0, 1)
			var p2 = c.player
			if is_nan(p2.multiplier) or is_inf(p2.multiplier):
				pair_bad.append("%s + %s：倍率 NaN" % [id, cid])
			if p2.multiplier < before_mult:
				pair_bad.append("%s + %s：倍率倒扣 %.2f→%.2f" % [id, cid, before_mult, p2.multiplier])
			if p2.insurance < 0 or p2.insurance > p2.insurance_hard_cap:
				pair_bad.append("%s + %s：保险 %d 越界（硬上限 %d）"
					% [id, cid, p2.insurance, p2.insurance_hard_cap])
			if p2.chips < 0:
				pair_bad.append("%s + %s：筹码为负 %d" % [id, cid, p2.chips])
			if p2.bankroll < 0:
				pair_bad.append("%s + %s：本金为负 %d" % [id, cid, p2.bankroll])
	check(pair_bad.is_empty(), "%d 个「天赋 × 卡」组合全部正常（%d 个问题）"
		% [pair_count, pair_bad.size()])
	for s2 in pair_bad.slice(0, 15):
		print("      · ", s2)

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: ", fails)
	quit(1 if fails > 0 else 0)
