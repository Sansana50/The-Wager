extends RefCounted

const GameData = preload("res://scripts/game_data.gd")

# ============================================================
#  一个"赌徒"：牌组、筹码、本金、倍率。
#  玩家和庄家用的是同一套东西 —— 规则对等，只是策略不同。
# ============================================================

# 押 1/2/3 个筹码分别给多少倍率（非线性：押大划算得多）
const BASE_BET_GAIN := [1, 3, 6]

const BUST_PER_PLAY := 0.0
const BUST_MAX := 0.85

# 手牌上限。抽牌卡能一直抽，没有上限会把牌堆抽干、手牌区也塞不下。
# 6 张 = 一屏放得下的极限（卡宽 200×0.85，露出 62%，6 张约 900px）。
const MAX_HAND := 6

# 以下都做成实例变量，因为海克斯会改它们
var hand_size := 3
var chips_per_turn := 3
var chip_cap := 9
var bet_bust: Array = [0.10, 0.20, 0.35]
var bet_gain_table: Array = [1, 3, 6]
var start_multiplier := 1.0

# 海克斯开关
var keep_insurance_always := false  # 硬抗：保险永不清零
var backwater := false              # 背水：低血时兑现系数 +0.20
var chip_gain_mult := 1             # 金库：给筹码的卡效果翻倍
var bust_easy_bets := 0             # 金库：每回合前 N 次押注成功率加成
var bust_easy_discount := 0.0       #        减免多少
var free_first_card := false        # 抽水机：每回合第一张牌不花筹码
var damage_mult := 1.0              # 深口袋：按阶段给的伤害乘区

var display_name := ""
var bankroll := 0
var max_bankroll := 0
var insurance := 0
var chips := 0
var multiplier := 1.0
var bets_this_turn := 0

# 本回合打过哪些牌（按 id）——「共鸣」要看这个
var played_this_turn: Array = []
# 下一次押注的成功率加成（一次性）——「铺路」写在这里
var next_bust_reduction := 0.0

# 本回合的兑现系数加成（"守"和"穷"流派靠它把保险 / 低本金转成伤害）
var cash_bonus := 0.0

# 牌堆出来的临时状态
var next_free := false       # 点数：下一张牌不花筹码
var free_charges := 0        # 还剩几张免费（点数 Lv2/Lv3 给多张）
var bust_immune := 0         # 绝境：还能免疫几次爆掉
var insurance_keep := false  # 护城河：保险留到下回合

# 庄家永不爆 —— 这是"庄家优势"，也是他能稳定输出的原因
var can_bust := true

var draw_pile: Array = []
var hand: Array = []
var discard_pile: Array = []


func setup(cards: Array, hp: int) -> void:
	bankroll = hp
	max_bankroll = hp
	insurance = 0
	chips = 0
	multiplier = 1.0
	bets_this_turn = 0
	draw_pile = GameData.normalize_deck(cards)
	draw_pile.shuffle()
	hand.clear()
	discard_pile.clear()


func start_turn() -> void:
	if keep_insurance_always:
		pass
	elif insurance_keep:
		insurance_keep = false
	else:
		insurance = 0
	multiplier = start_multiplier
	bets_this_turn = 0
	played_this_turn.clear()
	next_bust_reduction = 0.0
	cash_bonus = 0.0
	next_free = false
	free_charges = 1 if free_first_card else 0
	next_free = free_charges > 0
	bust_immune = 0
	chips = mini(chips + chips_per_turn, chip_cap)
	draw(hand_size)


func draw(count: int) -> void:
	for i in count:
		# 手牌上限：抽牌卡（抽码/头彩/连环…）能一直抽，不设上限的话
		# 一手 10 张牌会把牌堆抽干、手牌区也塞不下。
		if hand.size() >= MAX_HAND:
			return
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				return
			draw_pile = discard_pile.duplicate()
			discard_pile.clear()
			draw_pile.shuffle()
		hand.append(draw_pile.pop_back())


func discard_hand() -> void:
	for c in hand:
		discard_pile.append(c)
	hand.clear()


func next_bust_chance(bet: int) -> float:
	var idx := clampi(bet, 1, bet_bust.size()) - 1
	var c := float(bet_bust[idx]) + BUST_PER_PLAY * float(bets_this_turn)
	# 金库：每回合前几次押注打折。
	# 注意 BUST_PER_PLAY 目前是 0 —— 爆率不随次数累加（对外统一说「成功率」），真正的风险是
	# 「一回合打 N 张 = N 次独立 35%」，所以减免必须按「第几次」给。
	if bets_this_turn < bust_easy_bets:
		c -= bust_easy_discount
	c -= next_bust_reduction
	return clampf(c, 0.0, BUST_MAX)


# 押 bet 个筹码能涨多少倍率
func bet_gain(bet: int) -> int:
	var idx := clampi(bet, 1, bet_gain_table.size()) - 1
	return int(bet_gain_table[idx])


# 本回合的兑现系数加成（含背水）
func effective_cash_bonus() -> float:
	var bonus := cash_bonus
	if backwater and bankroll <= 30:
		bonus += 0.20
	return bonus


# 现在收手能打出多少伤害（给 UI 显示用）
func expected_cash(cash_factor: float) -> int:
	var base := (cash_factor + effective_cash_bonus()) * multiplier * multiplier
	return int(round(base * damage_mult))
