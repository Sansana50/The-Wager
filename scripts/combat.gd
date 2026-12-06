extends RefCounted

const GameData = preload("res://scripts/game_data.gd")
const Gambler = preload("res://scripts/gambler.gd")

# ============================================================
#  牌桌对决：你和庄家规则相同，庄家保守、你本金少。
#
#  基准值放在 BASE_* 里，天赋会在此基础上做修改。
# ============================================================

signal state_changed
signal message(text: String)
signal busted
signal won
signal lost
# 卡牌被永久降级（腐蚀者）。main 用它同步本局牌组。
signal card_degraded(uid: int, new_lv: int)
# 手牌暂时超过上限（每回合多摸的牌）：请 UI 让玩家自己挑要丢的几张。
signal hand_overflow(over: int)

const BASE_CASH := 0.4
const BASE_DEALER_CASH := 0.4   # 常规敌人伤害基数（2026-12-02 减半）；教学副本用 cash 覆盖回 0.8
const BASE_BUST_HP_COST := 3
const BASE_HAND_SIZE := 3
const BASE_CHIPS_PER_TURN := 3
const PLAYER_CHIPS_PER_TURN := 2   # 玩家每回合回 2 筹码（2026-12-02 拍板；庄家仍按各自节奏）
const PLAYER_START_CHIPS := 3      # 开局 3 个筹码（之后每回合只回 2，2026-12-02 拍板）
const PLAYER_DRAW_PER_TURN := 2    # 玩家每回合摸 2 张（2026-12-02 与筹码 2 一起拍板；庄家不变）
const BASE_CHIP_CAP := 9
const BASE_BET_BUST := [0.10, 0.20, 0.35]

var player: Gambler
var dealer: Gambler

# 会被天赋修改的运行期数值
var player_cash := BASE_CASH
var dealer_cash := BASE_DEALER_CASH
var bust_hp_cost := BASE_BUST_HP_COST

var rng := RandomNumberGenerator.new()
var finished := false
var player_won := false
var player_turn_active := true
var round_index := 1
var dealer_bet := 1
var dealer_rule := ""
var dealer_id := ""
var dealer_bonus_damage := 0
var bust_ends_turn := true
var bust_saves_card := false
var aug_ids: Array = []           # 本局天赋（setup 时留档，供内部查询）
var combo_streak := 0             # 连击：同一回合连续成功的押注次数
var second_chance_used := false   # 绝处逢生：本场是否已经触发过
var second_chance_triggered := false
# 手牌超上限的弃牌选择：拦住回合结束，等玩家选完再继续
var awaiting_overflow := false
var _pending_skip_cash := false
var pawn_used := 0                # 典当：本场已经当掉几张
var mind_used := false            # 读心：本场第一张牌已经结算过
# 预览中为 true：_apply_card_effects 被 preview_play 借用算「打完之后」的数，
# 这时候不能产生任何真实副作用 —— 读心不能被消费、梭哈不能掷骰（那会打乱 RNG 序列）。
var _previewing := false
var first_round_double := false
var stage_index := 0        # 这一场属于第几个阶段（0 基），深口袋按它算

# 最近一次「玩家押注」的判定 —— 给骰子演出用。
# 骰子不是装饰：UI 先掷出 forced_bet_roll，战斗就用这个值判定，两边永远一致。
var last_bet_chance := 0.0     # 这一次的爆率（含卡牌修正）
var last_bet_roll := 0.0       # 掷出的 0..1
var last_bet_busted := false
var forced_bet_roll := -1.0    # >= 0 时代替随机（UI 掷出来的就是它）

# 超量击破：收手伤害 >= 敌人当前血量 150% 并击破时记录溢出量与百分比
var last_overkill_excess := 0
var last_overkill_pct := 0


## 根据溢出伤害计算匹配的金币奖励（溢出伤害的 50%，保底 5 金，单次上限 50 金）
static func overkill_gold(excess: int) -> int:
	if excess <= 0:
		return 0
	return clampi(int(round(float(excess) * 0.5)), 5, 50)


func setup(player_deck: Array, player_bankroll: int, opponent: Dictionary,
		augments: Array = [], depth: int = 0, player_max_hp: int = -1,
		seed_value: int = -1) -> void:
	stage_index = depth
	finished = false
	player_won = false
	round_index = 1
	if seed_value >= 0:
		rng.seed = seed_value   # 同 seed 同牌序：测试复现、以后做每日挑战都靠它
	else:
		rng.randomize()   # 每场战斗独立随机，别让所有战斗共用一条随机序列
	player_turn_active = false
	player_cash = BASE_CASH
	dealer_cash = float(opponent.get("cash", BASE_DEALER_CASH))
	bust_hp_cost = BASE_BUST_HP_COST
	dealer_bonus_damage = 0
	bust_ends_turn = true
	bust_saves_card = false
	first_round_double = false
	last_overkill_excess = 0
	last_overkill_pct = 0

	player = Gambler.new()
	player.display_name = "你"
	_setup_gambler(player, player_deck, player_bankroll, player_max_hp)
	player.chips_per_turn = PLAYER_CHIPS_PER_TURN
	player.draw_per_turn = PLAYER_DRAW_PER_TURN
	# 开局 3 个筹码：这里先垫 1 个，首回合 start_turn 再回 2 个 —— 之后每回合都只回 2。
	player.chips = PLAYER_START_CHIPS - PLAYER_CHIPS_PER_TURN

	dealer_bet = int(opponent.get("bet", 1))
	dealer_rule = str(opponent.get("rule", ""))
	dealer_id = str(opponent.get("id", ""))

	# 镜像：直接拿玩家这一局带的牌组打你（等级一起复制，词条不复制）
	var dealer_deck = opponent.get("deck", GameData.STANDARD_DECK)
	if dealer_rule == "mirror":
		dealer_deck = player_deck

	dealer = Gambler.new()
	dealer.display_name = GameData.opponent_name(opponent)
	dealer.can_bust = bool(opponent.get("can_bust", false))
	_setup_gambler(dealer, dealer_deck, opponent["bankroll"])
	# 阶段成长（方案 A）：玩家靠牌组升级、天赋、词条越打越强，庄家也不能一直停在
	# 阶段 1 的身价。每进一个新阶段，最终伤害 +6%；教学局 stage_index == 0 恒 1.0，
	# 所以第三课台词里的「庄家回手 13」不受影响。
	dealer.damage_mult = 1.0 + 0.06 * float(stage_index)

	# 额外筹码必须同时给手牌位。
	# 只给筹码是没用的 —— 庄家手牌上限 3 张，牌打完了筹码再多也照样结束回合。
	var extra := 0
	if dealer_rule == "rich":
		extra += 1
	if opponent.has("extra_chips"):
		extra += int(opponent["extra_chips"])
	if extra > 0:
		dealer.chips_per_turn += extra
		dealer.draw_per_turn += extra
		dealer.hand_size += extra

	aug_ids = augments.duplicate()
	mind_used = false
	_apply_augments(augments)

	# 对手的名字和本金现在就在顶部面板上大字写着，日志不再重复一遍（见 _build_ui）。
	# 这里只报"这场是什么性质"，让日志从第一行就有信息量。
	var opening := "开打：%s" % dealer.display_name
	match str(opponent.get("rule", "")):
		"corrode":
			opening += "——它每回合会腐蚀你一张牌"
		"mirror":
			opening += "——它拿你这一局的牌组打你"
		_:
			if int(opponent.get("tier", 1)) >= 3:
				opening += "——这场是硬仗"
	message.emit(opening)
	_begin_round()


func _setup_gambler(g: Gambler, deck_cards: Array, hp: int, max_hp: int = -1) -> void:
	g.hand_size = BASE_HAND_SIZE
	g.chips_per_turn = BASE_CHIPS_PER_TURN
	g.chip_cap = BASE_CHIP_CAP
	g.bet_bust = BASE_BET_BUST.duplicate()
	g.bet_gain_table = Gambler.BASE_BET_GAIN.duplicate()
	g.start_multiplier = 1.0
	g.keep_insurance_always = false
	g.backwater = false
	g.chip_gain_mult = 1
	g.bust_easy_bets = 0
	g.bust_easy_discount = 0.0
	g.free_first_card = false
	g.damage_mult = 1.0
	g.setup(deck_cards, hp, rng)
	# 血上限与当前血量分开：跨场带过来的血只有当前值变低，上限永远是 100
	if max_hp > 0:
		g.max_bankroll = maxi(max_hp, g.bankroll)


# 只处理"打在战斗数值上"的天赋；改牌组的由 main 负责
func _has_aug(id: String) -> bool:
	return aug_ids.has(id)


# 典当用：挑一张最不值钱的手牌（纯防御牌最先当）
func _pawn_weakest_index() -> int:
	var best := 0
	var best_score := 999
	for i in range(player.hand.size()):
		var cid := GameData.card_id(player.hand[i])
		var score := 8
		if cid == "guard" or cid == "moat" or cid == "bulwark" or cid == "buffer":
			score = 0
		elif cid == "point" or cid == "greedy" or cid == "mint":
			score = 5
		score += GameData.card_lv(player.hand[i])
		if score < best_score:
			best_score = score
			best = i
	return best


func _apply_augments(ids: Array) -> void:
	for id in ids:
		if not GameData.AUGMENTS.has(id):
			continue
		match id:
			"iron_grip":
				bust_hp_cost = 1
			"table":
				player.hand_cap += 2
			"extra_chip":
				player.chips_per_turn += 1
			"vault":
				player.chip_cap += 3
				player.chip_gain_mult = 2
				# 筹码多了就能在一回合里打更多牌 —— 而每张牌都是一次独立的
				# 35% 爆骰，爆了整回合白打。所以前两次押注要打折，
				# 否则「金库」在筹码流牌组上反而是负收益（实测 −9 点）。
				player.bust_easy_bets = 2
				player.bust_easy_discount = 0.10
			"cold_blood":
				player.bet_bust[2] = maxf(float(player.bet_bust[2]) - 0.10, 0.05)
			"double_down":
				player.bet_gain_table = [2, 5, 9]
				for i in 3:
					player.bet_bust[i] = minf(float(player.bet_bust[i]) + 0.10, 1.0)
			"slow_play":
				player.bet_gain_table = [1, 2, 3]
				player.chips_per_turn += 2
				for i in 3:
					player.bet_bust[i] = maxf(float(player.bet_bust[i]) - 0.10, 0.0)
			"blood_sport":
				bust_saves_card = true
			"stubborn":
				player.keep_insurance_always = true
			"backwater":
				player.backwater = true
			"blitz":
				first_round_double = true
			"tax_free":
				player.chips_per_turn += 1
				player.chip_cap += 2
			"high_odds":
				player_cash += 0.12
				dealer_bonus_damage += 2
			"loan":
				player_cash += 0.15
				player.max_bankroll = maxi(player.max_bankroll - 10, 10)
				player.bankroll = mini(player.bankroll, player.max_bankroll)
			"ante":
				player.start_multiplier = 1.5
			"pump":
				player.hand_size += 1
				player.draw_per_turn += 1
				# 抽到的牌得有筹码才打得出去 —— 光多抽一张没什么用。
				player.free_first_card = true
			"all_in":
				player.hand_cap -= 1
				player.bet_gain_table = [2, 4, 7]
				for i in 3:
					player.bet_bust[i] = minf(float(player.bet_bust[i]) + 0.05, 1.0)
			"insurance_box":
				player.keep_insurance_always = true
				player.insurance_hard_cap = 6
			"deep_pocket":
				# 每进入一个新阶段 +10%，最多 +40%（打到阶段 5 封顶）
				player.damage_mult = 1.0 + 0.10 * float(mini(stage_index, 4))


func _begin_round() -> void:
	combo_streak = 0  # 连击只算同一回合内的连续成功
	# 护城河：上一回合剩下的保险会被 start_turn 保留，flag 在那一刻被消费掉。
	# 所以要先把「保留了多少」记下来，回合开始后播报给玩家看。
	var kept_ins := player.insurance if player.insurance_keep else 0
	# 开场那一手抽 3，之后每回合补 2 —— 手牌不清空，攒着等时机
	var first := round_index == 1
	# 生息：上一回合桌上留下的筹码越多，这一回合的利息越厚
	if _has_aug("savings") and player.chips >= 6:
		player.chips = mini(player.chips + 1, player.chip_cap)
		message.emit("生息：桌上留着筹码，这回合多拿 1 个。")
	player.start_turn(first)
	if first and _has_aug("card_reading"):
		player.insurance = mini(player.insurance + 1, player.insurance_hard_cap)
		player.draw(1)
	dealer.start_turn(first)
	# 典当：把手里最不值钱的一张换成筹码（每场最多 2 次）
	if _has_aug("pawn") and pawn_used < 2 and player.hand.size() >= 4:
		var idx := _pawn_weakest_index()
		var sold: Dictionary = player.hand[idx]
		player.hand.remove_at(idx)
		player.discard_pile.append(sold)
		player.chips = mini(player.chips + 3, player.chip_cap)
		pawn_used += 1
		message.emit("典当：把「%s」换成 3 个筹码。" % GameData.card_name(sold))

	# 收税人：每两回合从你桌上拿走 1 个筹码
	if dealer_rule == "tax" and round_index % 2 == 0 and player.chips > 0:
		player.chips -= 1
		message.emit("%s 收走了你 1 个筹码。" % dealer.display_name)

	# 腐蚀者：每回合把你等级最高的一张牌打低一级
	if dealer_rule == "corrode":
		_corrode_player()

	player_turn_active = true
	message.emit("—— 第 %d 回合 ——" % round_index)
	if kept_ins > 0:
		message.emit("护城河：%d 点保险留到了这一回合。" % kept_ins)
	state_changed.emit()


# 腐蚀：手上 / 牌库 / 弃牌堆里等级最高的一张，永久降 1 级（下限 Lv1）。
# 同等级的有多张时随机挑一张。这一局内不会恢复 —— 撤离之后才复原。
func _corrode_player() -> void:
	var best_lv := 1
	for zone in [player.hand, player.draw_pile, player.discard_pile]:
		for card in zone:
			if GameData.card_id(card) == "ace":
				continue   # 底牌永远不会被破坏：腐蚀绕着它走
			best_lv = maxi(best_lv, GameData.card_lv(card))
	if best_lv <= 1:
		message.emit("%s 想腐蚀你的牌，但你的牌已经全是一级。" % dealer.display_name)
		return

	var candidates: Array = []
	for zone in [player.hand, player.draw_pile, player.discard_pile]:
		for card in zone:
			if GameData.card_id(card) == "ace":
				continue
			if GameData.card_lv(card) == best_lv:
				candidates.append(card)
	if candidates.is_empty():
		return

	var target: Dictionary = candidates[rng.randi() % candidates.size()]
	var new_lv := best_lv - 1
	var uid := GameData.card_uid(target)
	target["lv"] = new_lv
	message.emit("腐蚀：你的「%s」从 %s 掉到 %s。"
		% [GameData.card_name(target), GameData.roman_level(best_lv), GameData.roman_level(new_lv)])
	card_degraded.emit(uid, new_lv)


# ---------- 玩家操作 ----------

func play_card(index: int, bet: int = 1) -> bool:
	if finished or not player_turn_active:
		return false
	if index < 0 or index >= player.hand.size():
		return false
	bet = clampi(bet, 1, GameData.MAX_BET)
	if bet > player.chips and not player.next_free:
		message.emit("筹码不够，押不了 %d 个。" % bet)
		return false

	var card: Dictionary = player.hand[index]
	if player.next_free:
		player.free_charges = maxi(player.free_charges - 1, 0)
		player.next_free = player.free_charges > 0
		message.emit("「点数」生效，这张牌不花筹码。")
	else:
		player.chips -= bet
	player.hand.remove_at(index)
	# 先进 limbo：结算期间这张牌不在任何 zone，抽牌效果不会把它洗回牌堆
	player.limbo.append(card)
	var did_bust := _resolve_bet(player, card, bet)
	player.limbo.clear()
	player.discard_pile.append(card)
	state_changed.emit()

	if player.bankroll <= 0:
		_finish(false)
		return true
	if did_bust:
		var keep_going := bust_saves_card
		if second_chance_triggered:
			second_chance_triggered = false
			keep_going = true
		bust_ends_turn = not keep_going
		if bust_saves_card and player.hand.size() > 0:
			var lost_idx := rng.randi() % player.hand.size()
			player.discard_pile.append(player.hand[lost_idx])
			player.hand.remove_at(lost_idx)
			message.emit("「见血」生效：弃掉一张手牌，回合继续。")
		# 交给 UI 播动画，播完再调 continue_after_bust()
		busted.emit()
	return true


# UI 播完爆牌动画后调用
func continue_after_bust() -> void:
	if finished:
		return
	if not bust_ends_turn:
		return
	_finish_player_turn(true)


func end_player_turn() -> void:
	if finished or not player_turn_active:
		return
	_finish_player_turn(false)


# UI 里玩家选好要丢的牌之后调用（indices 是手牌下标），丢掉后继续结束回合。
func resolve_overflow(indices: Array) -> void:
	var sorted := indices.duplicate()
	sorted.sort()
	for i in range(sorted.size() - 1, -1, -1):
		var idx := int(sorted[i])
		if idx >= 0 and idx < player.hand.size():
			player.discard_pile.append(player.hand[idx])
			player.hand.remove_at(idx)
	awaiting_overflow = false
	state_changed.emit()
	_finish_player_turn(_pending_skip_cash)


func _finish_player_turn(skip_cash: bool) -> void:
	# 正在等玩家选丢的牌：任何"结束回合"请求都先搁置，不能绕过选择。
	if awaiting_overflow:
		return
	# 手牌超过上限：先把选择权交给玩家（丢哪几张），选完再走原来的结束流程。
	# player_turn_active 先别置 false —— 弃牌面板要拦得住这一回合。
	if player.hand.size() > player.hand_cap:
		if hand_overflow.get_connections().is_empty():
			# 没有 UI 在听（测试 / 自动对局）：自动丢掉最不值钱的几张，别把回合卡死
			var over_auto := player.hand.size() - player.hand_cap
			for _j in over_auto:
				var auto_idx := _pawn_weakest_index()
				player.discard_pile.append(player.hand[auto_idx])
				player.hand.remove_at(auto_idx)
		else:
			awaiting_overflow = true
			_pending_skip_cash = skip_cash
			hand_overflow.emit(player.hand.size() - player.hand_cap)
			return
	player_turn_active = false

	if skip_cash:
		message.emit("你爆掉了，本回合没有输出。")
	else:
		var dmg := player.expected_cash(player_cash)
		var hp_before := dealer.bankroll
		message.emit("你收手：倍率 ×%.1f → %d 点伤害。" % [player.multiplier, dmg])
		_deal_damage(dealer, dmg)
		if hp_before > 0 and dealer.bankroll <= 0 and dmg * 2 >= hp_before * 3:
			last_overkill_excess = dmg - hp_before
			last_overkill_pct = int(round(float(last_overkill_excess) * 100.0 / float(hp_before)))
			message.emit("【超量击破】伤害溢出 %d%%（+%d 点）！" % [last_overkill_pct, last_overkill_excess])
		state_changed.emit()
		if dealer.bankroll <= 0:
			_finish(true)
			return

	_dealer_act()


# ---------- 庄家 ----------

# 每个敌人怎么出牌。没列出的（新手庄家、教学局）走旧行为：
# 从左到右打光手牌、每张押固定档、不挑牌 —— 教学台词里的数字才对得上。
#
#   cards        每回合最多打几张（手牌不够就打到没牌）
#   bets         每张押几注（取第一个）
#   guard_first  先铺护盘（守型）
#   double_at    倍率到多少后优先打「加倍」
const DEALER_AI := {
	"imp": {"cards": 4, "bets": [1]},
	"cheater": {"cards": 4, "bets": [1]},
	"abacus": {"cards": 4, "bets": [1]},
	"taxman": {"cards": 4, "bets": [1]},
	"rake": {"cards": 4, "bets": [1]},
	"doubleshift": {"cards": 4, "bets": [1]},
	"jinx": {"cards": 2, "bets": [2]},
	"bookkeeper": {"cards": 2, "bets": [2], "guard_first": true},
	"madman": {"cards": 2, "bets": [2], "double_at": 4},
	"croupier": {"cards": 2, "bets": [2]},
	"mirror": {"cards": 4, "bets": [1]},
	"duo": {"cards": 6, "bets": [1]},
	"corroder": {"cards": 4, "bets": [1]},
	"boss": {"cards": 1, "bets": [3]},
}


func _dealer_plan() -> Dictionary:
	if dealer_rule == "tutorial" or not DEALER_AI.has(dealer_id):
		return {}
	return DEALER_AI[dealer_id]


# 按 AI 表预备这一回合的筹码、抽牌数与手牌位。
# 押 2 的敌人要能一次打两张，筹码得按 cards * 押注档 补够。
func _apply_dealer_plan(plan: Dictionary) -> void:
	if plan.is_empty():
		return
	var cards := int(plan.get("cards", 0))
	if cards <= 0:
		return
	var bets: Array = plan.get("bets", [])
	var bet := int(bets[0]) if not bets.is_empty() else dealer_bet
	var need := maxi(cards * bet, cards)
	dealer.chips_per_turn = maxi(dealer.chips_per_turn, need)
	dealer.chip_cap = maxi(dealer.chip_cap, need)
	dealer.draw_per_turn = maxi(dealer.draw_per_turn, cards)
	dealer.hand_size = maxi(dealer.hand_size, cards)
	dealer.chips = maxi(dealer.chips, need)


func _dealer_pick_bet(plan: Dictionary) -> int:
	if plan.is_empty():
		return dealer_bet
	var bets: Array = plan.get("bets", [])
	if bets.is_empty():
		return dealer_bet
	return int(bets[0])


# 挑一张最符合打法的牌：守型先铺护盘，爆发型倍率够了先加倍，否则压注优先。
func _dealer_pick_card(plan: Dictionary) -> int:
	if plan.is_empty():
		return 0
	var guard_i := -1
	var double_i := -1
	var press_i := -1
	for i in dealer.hand.size():
		var cid := GameData.card_id(dealer.hand[i])
		if cid == "press" and press_i < 0:
			press_i = i
		elif (cid == "guard" or cid == "moat" or cid == "bulwark") and guard_i < 0:
			guard_i = i
		elif cid == "double" and double_i < 0:
			double_i = i
	if bool(plan.get("guard_first", false)) and guard_i >= 0 and dealer.insurance < 4:
		return guard_i
	var double_at := int(plan.get("double_at", 0))
	if double_at > 0 and dealer.multiplier >= float(double_at) and double_i >= 0:
		return double_i
	if press_i >= 0:
		return press_i
	if double_i >= 0:
		return double_i
	if guard_i >= 0:
		return guard_i
	return 0


func _dealer_act() -> void:
	message.emit("—— %s 行动 ——" % dealer.display_name)
	var plan := _dealer_plan()
	_apply_dealer_plan(plan)
	var max_cards := int(plan.get("cards", 0))
	if max_cards <= 0:
		max_cards = 99
	var played := 0
	var dealer_busted := false

	while not finished and played < max_cards and dealer.chips >= 1 and not dealer.hand.is_empty():
		var idx := _dealer_pick_card(plan)
		var card: Dictionary = dealer.hand[idx]
		var bet := _dealer_pick_bet(plan)
		bet = mini(bet, dealer.chips)
		dealer.chips -= bet
		dealer.hand.remove_at(idx)
		dealer.limbo.append(card)
		var dealer_busted_now := _resolve_bet(dealer, card, bet)
		dealer.limbo.clear()
		dealer.discard_pile.append(card)
		played += 1
		if dealer_busted_now:
			dealer_busted = true
			state_changed.emit()
			if dealer.bankroll <= 0:
				_finish(true)
				return
			break

	if finished:
		return

	if dealer_busted:
		message.emit("%s 爆了，本回合没有输出。" % dealer.display_name)
	else:
		var dmg := dealer.expected_cash(dealer_cash) + dealer_bonus_damage
		if _has_aug("deterrence"):
			dmg = maxi(0, dmg - 1)
		message.emit("%s 收手：倍率 ×%.1f → %d 点伤害。"
			% [dealer.display_name, dealer.multiplier, dmg])
		_deal_damage(player, dmg)
		if player.bankroll <= 0:
			_finish(false)
			return

	round_index += 1
	_begin_round()


# ---------- 共用结算 ----------

# 返回 true 表示爆掉了
func _resolve_bet(side: Gambler, card: Dictionary, bet: int) -> bool:
	var card_id := GameData.card_id(card)
	var chance := _bust_chance_for(side, card, bet)
	side.next_bust_reduction = 0.0  # 铺路是一次性的，用掉就清
	side.bets_this_turn += 1

	var roll := rng.randf()
	if side == player and forced_bet_roll >= 0.0:
		roll = forced_bet_roll
		forced_bet_roll = -1.0
	var would_bust := side.can_bust and roll < chance
	# 彩蛋「底牌」：**这一张牌**押注 100% 成功。
	# 只对打出底牌那一下生效 —— 不是「牌组里带着它，整局都不爆」。
	if would_bust and side == player and GameData.card_id(card) == "ace":
		would_bust = false
	if would_bust and side == player and _has_aug("mind_reading") and not mind_used:
		would_bust = false
		message.emit("读心：这张牌不会爆。")
	if would_bust and side.bust_immune > 0:
		side.bust_immune -= 1
		message.emit("%s「绝境」生效，这次没有爆。" % side.display_name)
		would_bust = false

	if side == player:
		last_bet_chance = chance
		last_bet_roll = roll
		last_bet_busted = would_bust

	if would_bust:
		side.multiplier = 1.0
		side.bankroll -= bust_hp_cost
		if side.bankroll < 0:
			side.bankroll = 0
		if side == player:
			combo_streak = 0
		message.emit("%s 押 %d → 爆了（%.0f%%）！倍率归 1，损失 %d 本金。"
			% [side.display_name, bet, chance * 100.0, bust_hp_cost])
		# 绝处逢生：25% 概率这次爆了但不结束回合（每场只有一次）
		if side == player and _has_aug("second_chance") and not second_chance_used and rng.randf() < 0.25:
			second_chance_used = true
			second_chance_triggered = true
			message.emit("绝处逢生：这次爆了，但赌局没结束。")
		return true

	_apply_card_effects(side, card, bet)

	# 连击：同一回合连续成功 3 次，这张牌额外 +2 倍率
	if side == player:
		combo_streak += 1
		if _has_aug("combo") and combo_streak % 3 == 0:
			side.multiplier += 2.0
			message.emit("连击：连续成功 %d 次，这张牌额外 +2 倍率。" % combo_streak)

	side.played_this_turn.append(card_id)

	message.emit("%s 押 %d「%s」→ 倍率 ×%.1f。"
		% [side.display_name, bet, GameData.card_name(card), side.multiplier])
	return false


# 这一次押注的成功率（不含随机判定）
func _bust_chance_for(side: Gambler, card: Dictionary, bet: int) -> float:
	var card_id := GameData.card_id(card)
	var affix := _affix_of(side, card)
	var chance := side.next_bust_chance(bet)
	if card_id == "double":
		chance = minf(chance + 0.15, 1.0)
	if card_id == "insight":
		# 成功率加成随等级走：Lv1 +20% / Lv2 +30% / Lv3 +45%
		chance = maxf(chance - GameData.lv_val(card, "cut", 0.20), 0.0)
	if affix == "risky":
		chance = minf(chance + 0.10, 1.0)
	return chance


# 玩家「现在打这张牌」的实际成功率（0~1）：押注卡和悬停预览都读它，
# 这样「加倍 +15% 爆率 / 读心首张必不爆 / 绝处逢生免一次」都会直接反映在界面数字上。
func play_success_chance(card: Dictionary, bet: int) -> float:
	if player.bust_immune > 0:
		return 1.0
	if _has_aug("mind_reading") and not mind_used:
		return 1.0
	return clampf(1.0 - _bust_chance_for(player, card, bet), 0.0, 1.0)


# 这一方的基础兑现系数（庄家 0.8、玩家 0.4）。
# 兑现系数的加成必须按「谁的牌」算，不能写死玩家那一边。
func _base_cash(side: Gambler) -> float:
	return player_cash if side == player else dealer_cash


# 没爆的情况下，这张牌对 side 做的全部改动
#
# 所有数值都从 GameData.lv_val(card, ...) 取，所以 Lv1/Lv2/Lv3 走同一段代码。
# 代价（成功率、掉血、掉本金）写死在这里，不随等级变化 —— 升级只放大收益。
func _apply_card_effects(side: Gambler, card: Dictionary, bet: int) -> void:
	var card_id := GameData.card_id(card)
	var affix := _affix_of(side, card)

	var gain := side.bet_gain(bet)
	match card_id:
		"double", "bloodpact", "allin":
			gain = int(round(float(gain) * GameData.lv_val(card, "gain_mul", 2.0)))
		"burn":
			gain = int(round(float(gain) * GameData.lv_val(card, "gain_mul", 4.0)))
		"laststand":
			if side.bankroll <= GameData.lv_int(card, "line", 30):
				gain = int(round(float(gain) * GameData.lv_val(card, "mul", 3.0)))
		"probe":
			gain = GameData.lv_int(card, "probe", 2)
		"buffer":
			gain = 1 + GameData.lv_int(card, "gain", 0)   # 卡面写「倍率 +1」，跟押注无关
		"grit":
			gain = gain + GameData.lv_int(card, "gain", 1)
		"thin":
			gain = gain + GameData.lv_int(card, "gain", 2)
		"chain":
			# bets_this_turn 已经在调用方 +1 了，所以第一张 ×1、第二张 ×2……
			gain = gain * side.bets_this_turn + GameData.lv_int(card, "add", 0)
		"squeeze":
			gain = gain + side.hand.size() * GameData.lv_int(card, "hand_mul", 1)
		"press", "point", "bluff":
			gain = gain + GameData.lv_int(card, "gain", 0)
		"ace":
			# 彩蛋「底牌」：倍率固定 +6，跟押注无关
			gain = GameData.lv_int(card, "gain", 6)
	if side == player and first_round_double and round_index == 1:
		gain = gain * 2
	if affix != "":
		gain = _apply_affix_gain(side, card, affix, gain)
	# 梭哈是「最终结算」才掷的东西：预览不给结果，也不掷骰
	# （预览里掷会白白吃掉一次 RNG，让实际那手变得不可复现）。
	if side == player and _has_aug("all_or_nothing") and not _previewing and rng.randf() < 0.7:
		gain *= 2
		message.emit("梭哈：这次涨幅 ×2。")
	# 读心是确定的（每场第一张），预览里照算进去；但「已用」这个标记要由
	# preview_play 自己恢复，否则悬停一下就把它消费了 —— 这是「读心不生效」的根因。
	if side == player and _has_aug("mind_reading") and not mind_used:
		gain += 2
		mind_used = true
		if not _previewing:
			message.emit("读心：额外 +2 倍率。")
	side.multiplier += float(gain)

	match card_id:
		"guard":
			side.insurance = mini(side.insurance + _insurance_gain(side, bet * GameData.lv_int(card, "ins", 3)),
				side.insurance_hard_cap)
		"bulwark":
			# 加保险的四张卡都必须钳硬上限，否则「保险箱」（上限 6）形同虚设
			side.insurance = mini(side.insurance + _insurance_gain(side, bet * GameData.lv_int(card, "ins", 6)),
				side.insurance_hard_cap)
		"moat":
			side.insurance = mini(side.insurance + _insurance_gain(side, bet * GameData.lv_int(card, "ins", 5)),
				side.insurance_hard_cap)
			side.insurance_keep = true
		"buffer":
			side.insurance = mini(side.insurance + _insurance_gain(side, bet * GameData.lv_int(card, "ins", 4)),
				side.insurance_hard_cap)
		"ledger":
			side.insurance = mini(side.insurance + _insurance_gain(side, bet * GameData.lv_int(card, "ins", 4)),
				side.insurance_hard_cap)
			side.cash_bonus += float(bet) * GameData.lv_val(card, "cash_per_bet", 0.04)
		"hedge":
			side.cash_bonus += GameData.lv_val(card, "cash", 0.12)
		"ace":
			# 彩蛋「底牌」：兑现系数 +0.4 —— 庄家基础也是 0.4，谁拿到都多四成。
			side.cash_bonus += 0.4
		"riposte":
			var lost := maxi(side.max_bankroll - side.bankroll, 0)
			side.cash_bonus += GameData.lv_val(card, "cash_per_lost", 0.05) * float(lost / 10)
		"deathbed":
			var base_cash := _base_cash(side)
			var full := GameData.lv_val(card, "dmg", 0.75)
			side.cash_bonus += full * base_cash
			if side.bankroll <= GameData.lv_int(card, "line", 20):
				side.cash_bonus += (GameData.lv_val(card, "dmg_low", 1.25) - full) * base_cash
		"skim":
			side.draw(bet + GameData.lv_int(card, "draw_bonus", 0))
		"greedy":
			_give_chips(side, GameData.lv_int(card, "chips", 2))
		"mint":
			_give_chips(side, side.hand.size() * GameData.lv_int(card, "hand_mul", 1))
		"interest":
			_give_chips(side, side.bets_this_turn * GameData.lv_int(card, "bet_mul", 2))
		"point":
			side.free_charges += GameData.lv_int(card, "free", 1)
			side.next_free = true
		"lastgasp":
			side.bust_immune += GameData.lv_int(card, "immune", 1)
		"burn":
			side.bankroll = maxi(int(float(side.bankroll) * GameData.lv_val(card, "keep", 0.5)), 1)
		"reshuffle":
			var n := side.hand.size() + GameData.lv_int(card, "draw_bonus", 0)
			side.discard_hand()
			side.draw(n)
			side.multiplier += float(GameData.lv_int(card, "gain", 0))
		"bloodpact":
			side.bankroll = maxi(side.bankroll - 5, 0)
		"allin":
			side.bankroll = maxi(side.bankroll - bet, 0)
		"bluff":
			if side.bets_this_turn == 1:
				_give_chips(side, GameData.lv_int(card, "chips", 1))
		"brace":
			_give_chips(side, GameData.lv_int(card, "chips", 1))
		"watch":
			side.draw(GameData.lv_int(card, "draw", 1))
			side.multiplier += float(GameData.lv_int(card, "gain", 0))
		"scrape":
			if side.bankroll <= GameData.lv_int(card, "line", 50):
				_give_chips(side, GameData.lv_int(card, "chips", 1))
		"thin":
			side.bankroll = maxi(side.bankroll - 3, 0)
		"tally":
			side.draw(GameData.lv_int(card, "draw", 1))
			_give_chips(side, GameData.lv_int(card, "chips", 1))
		"coin":
			if side.chips >= GameData.lv_int(card, "line", 5):
				side.multiplier += float(GameData.lv_int(card, "gain", 2))
		"convert":
			# 每 10 点保险 → 兑现系数 +lv。Lv3 保留一半保险，所以不再裸奔。
			var per := GameData.lv_val(card, "convert", 0.15)
			var converted := float(side.insurance) / 10.0 * per * _base_cash(side)
			var keep := GameData.lv_val(card, "keep", 0.0)
			side.insurance = int(round(float(side.insurance) * keep))
			side.cash_bonus += converted
		"jackpot":
			var before := side.hand.size()
			side.draw(GameData.lv_int(card, "draw", 3))
			var drawn := side.hand.size() - before
			side.multiplier += float(drawn * GameData.lv_int(card, "per_draw", 1))
		"overdraft":
			side.chips += GameData.lv_int(card, "chips", 5)

	if affix != "":
		_apply_affix_after(side, card, affix)


# ------------------------------------------------------------
#  词条
# ------------------------------------------------------------
func _affix_of(side: Gambler, card: Dictionary) -> String:
	if side != player:
		return ""
	return str(card.get("affix", ""))


# 影响倍率涨幅的部分
func _apply_affix_gain(side: Gambler, card: Dictionary, affix: String, gain: int) -> int:
	match affix:
		"harden":
			side.cash_bonus += 0.10
			return 0
		"recover":
			side.bankroll = mini(side.bankroll + 5, side.max_bankroll)
			return 0
		"share":
			_give_chips(side, side.bets_this_turn * 2)
			return 0
		"convert_chip":
			_give_chips(side, 3)
			return int(float(gain) * 0.5)
		"risky":
			return int(round(float(gain) * 1.5))
		"lone":
			if _deck_count(side, GameData.card_id(card)) <= 1:
				return int(round(float(gain) * 1.5))
		"resonance":
			if _played_same_tag(side, card):
				return gain + 2
		"last_hand":
			if side.hand.size() == 0:
				return gain * 2
		"poor":
			if side.bankroll <= 30:
				return gain * 2
	return gain


# 打完这张之后才生效的部分
func _apply_affix_after(side: Gambler, card: Dictionary, affix: String) -> void:
	match affix:
		"relay":
			side.free_charges += 1
			side.next_free = true
		"pave":
			side.next_bust_reduction = 0.15
		"firesale":
			side.bankroll = maxi(side.bankroll - 2, 0)
			_give_chips(side, 2)


func _deck_count(side: Gambler, id: String) -> int:
	var n := 0
	for c in side.draw_pile:
		if GameData.card_id(c) == id:
			n += 1
	for c in side.hand:
		if GameData.card_id(c) == id:
			n += 1
	for c in side.discard_pile:
		if GameData.card_id(c) == id:
			n += 1
	for c in side.limbo:
		if GameData.card_id(c) == id:
			n += 1
	return n


func _played_same_tag(side: Gambler, card: Dictionary) -> bool:
	var tags: Array = GameData.card_tags(card)
	for id in side.played_this_turn:
		var t: Array = GameData.card_tags(id)
		for x in tags:
			if t.has(x):
				return true
	return false


func _give_chips(side: Gambler, amount: int) -> void:
	side.chips = mini(side.chips + amount * side.chip_gain_mult, side.chip_cap)


func _insurance_gain(side: Gambler, amount: int) -> int:
	# 老千：玩家的保险效果减半
	if side == player and dealer_rule == "half_insurance":
		return int(amount * 0.5)
	return amount


func _deal_damage(target: Gambler, amount: int) -> void:
	var blocked := mini(target.insurance, amount)
	target.insurance -= blocked
	target.bankroll -= (amount - blocked)
	if target.bankroll < 0:
		target.bankroll = 0
	# 保险吃掉的点数必须写出来。全挡的时候原来只会打印「受到 0 点伤害」，
	# 玩家看不到保险干了什么，就会以为「护城河/保险没生效」。
	if blocked >= amount and amount > 0:
		message.emit("%s 的保险挡下了全部 %d 点伤害。" % [target.display_name, amount])
	elif blocked > 0:
		message.emit("%s 的保险挡下 %d 点，实际受到 %d 点伤害。" % [target.display_name, blocked, amount - blocked])
	else:
		message.emit("%s 受到 %d 点伤害。" % [target.display_name, amount])


func _finish(won_by_player: bool) -> void:
	if finished:
		return
	finished = true
	player_won = won_by_player
	if won_by_player:
		message.emit("你赢下了这一桌！")
		won.emit()
	else:
		message.emit("你破产了……")
		lost.emit()
	state_changed.emit()


# ------------------------------------------------------------
#  预览：悬停在手牌上时，算出「打出去会变成什么样」
#
#  做法是照真实出牌的顺序临时改一下玩家状态、跑一遍 _apply_card_effects，
#  记下结果再还原。这样预览和实际结算永远是同一份代码，不会各说各话。
#  （成功率不模拟 —— 它是随机的，单独返回让 UI 显示。）
# ------------------------------------------------------------
func preview_play(index: int, bet: int) -> Dictionary:
	if finished or not player_turn_active:
		return {}
	if index < 0 or index >= player.hand.size():
		return {}
	bet = clampi(bet, 1, GameData.MAX_BET)
	if bet > player.chips and not player.next_free:
		return {}

	var card: Dictionary = player.hand[index]
	var before := _snapshot_player()
	var damage_before := player.expected_cash(player_cash)

	# 按 play_card 的顺序模拟：拿走手牌 → 进 limbo → 处理免费 / 扣筹码 → 结算
	player.hand.remove_at(index)
	player.limbo = [card]   # 孤张要数它；真结算完 play_card 也会落到弃牌堆
	if player.next_free:
		player.free_charges = maxi(player.free_charges - 1, 0)
		player.next_free = player.free_charges > 0
	else:
		player.chips -= bet
	player.bets_this_turn += 1
	# 预览期间禁止副作用：读心不能被消费、梭哈不能掷骰
	var mind_was := mind_used
	_previewing = true
	_apply_card_effects(player, card, bet)
	_previewing = false
	mind_used = mind_was

	var after := _snapshot_player()
	var damage_after := player.expected_cash(player_cash)
	var chance := _bust_chance_for(player, card, bet)
	_restore_player(before)

	return {
		"bet": bet,
		"bust_chance": chance,
		"before": before,
		"after": after,
		"damage_before": damage_before,
		"damage_after": damage_after,
	}


func _snapshot_player() -> Dictionary:
	return {
		"multiplier": player.multiplier,
		"insurance": player.insurance,
		"chips": player.chips,
		"cash_bonus": player.cash_bonus,
		"bankroll": player.bankroll,
		"bets_this_turn": player.bets_this_turn,
		"next_free": player.next_free,
		"free_charges": player.free_charges,
		"bust_immune": player.bust_immune,
		"insurance_keep": player.insurance_keep,
		"next_bust_reduction": player.next_bust_reduction,
		"hand": player.hand.duplicate(),
		"draw_pile": player.draw_pile.duplicate(),
		"discard_pile": player.discard_pile.duplicate(),
		"limbo": player.limbo.duplicate(),
	}


func _restore_player(s: Dictionary) -> void:
	player.multiplier = s["multiplier"]
	player.insurance = s["insurance"]
	player.chips = s["chips"]
	player.cash_bonus = s["cash_bonus"]
	player.bankroll = s["bankroll"]
	player.bets_this_turn = s["bets_this_turn"]
	player.next_free = s["next_free"]
	player.free_charges = int(s["free_charges"])
	player.bust_immune = s["bust_immune"]
	player.insurance_keep = s["insurance_keep"]
	player.next_bust_reduction = s["next_bust_reduction"]
	player.hand = s["hand"]
	player.draw_pile = s["draw_pile"]
	player.discard_pile = s["discard_pile"]
	player.limbo = s["limbo"]


# ---------- 给 UI 的查询 ----------

func player_expected_cash() -> int:
	return player.expected_cash(player_cash)


func player_cash_factor() -> float:
	return player_cash + player.effective_cash_bonus()
