extends SceneTree

# 牌只在一个地方：hand / draw_pile / discard_pile / limbo，四者互斥且总数恒定。
# 对应 card-game 验收标准第一条（随机合法回合里，每个卡 id 恰在一个 zone、总数不变）。
#   godot --headless --path . --script res://tests/test_zones.gd

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")

var _fails := 0
var _count := 0


func _initialize() -> void:
	_test_conservation()
	_test_limbo()
	_test_hand_tempo()
	if _fails > 0:
		printerr("  FAIL %d / %d" % [_fails, _count])
		quit(1)
		return
	print("ALL PASS (%d 项)" % _count)
	quit(0)


func _player_uids(c) -> Array:
	var out: Array = []
	for z in [c.player.hand, c.player.draw_pile, c.player.discard_pile, c.player.limbo]:
		for card in z:
			out.append(GameData.card_uid(card))
	out.sort()
	return out


func _check(c, base: Array, tag: String) -> void:
	_count += 1
	var got := _player_uids(c)
	if got != base:
		_fails += 1
		printerr("  FAIL [%s] zone 不守恒：期望 %d 张 %s，实际 %d 张 %s"
			% [tag, base.size(), str(base), got.size(), str(got)])


# 一张牌只能待在一个 zone：重复 uid 说明它被复制或被两个容器同时持有
func _check_unique(c, tag: String) -> void:
	_count += 1
	var all: Array = []
	for z in [c.player.hand, c.player.draw_pile, c.player.discard_pile, c.player.limbo]:
		for card in z:
			all.append(GameData.card_uid(card))
	var dup := {}
	for u in all:
		dup[u] = int(dup.get(u, 0)) + 1
	for u in dup.keys():
		if int(dup[u]) > 1:
			_fails += 1
			printerr("  FAIL [%s] uid %s 同时出现在 %d 个 zone" % [tag, str(u), int(dup[u])])
			return


func _test_conservation() -> void:
	var deck := GameData.normalize_deck(GameData.STARTER_DECKS[0]["cards"])
	var base: Array = []
	for card in deck:
		base.append(GameData.card_uid(card))
	base.sort()

	var runs := 40
	var rounds := 0
	for r in runs:
		var opp: Dictionary = GameData.OPPONENTS[r % GameData.OPPONENTS.size()]
		var c := Combat.new()
		c.setup(deck.duplicate(true), 100, opp, [], 0, -1, 1000 + r)
		var guard := 0
		while not c.finished and guard < 120:
			guard += 1
			_check(c, base, "seed%d" % (1000 + r))
			_check_unique(c, "seed%d" % (1000 + r))
			rounds += 1
			if not c.player_turn_active:
				break
			var b := mini(3, c.player.chips)
			if c.player.hand.size() > 0 and b >= 1:
				c.play_card(0, b)
			else:
				c.end_player_turn()
	print("  守恒检查覆盖 %d 回合（%d 场）" % [rounds, runs])


# 回归：打出「头彩」（抽 3）时牌堆与弃牌堆都空，这张牌不能把自己洗回手上
func _test_limbo() -> void:
	var jp: Dictionary = GameData.make_card("jackpot", 3, "")
	var c := Combat.new()
	c.setup([jp], 100, GameData.OPPONENTS[0], [], 0, -1, 5)
	c.player.hand = [jp]
	c.player.draw_pile = []
	c.player.discard_pile = []
	c.player.limbo.clear()
	c.player.chips = 9
	var uid := GameData.card_uid(jp)
	c.play_card(0, 1)

	_count += 1
	var back := false
	for card in c.player.hand:
		if GameData.card_uid(card) == uid:
			back = true
	if back:
		_fails += 1
		printerr("  FAIL 打出的「头彩」被抽牌效果洗回了手上（同一张卡能打两次）")

	_count += 1
	if not c.player.limbo.is_empty():
		_fails += 1
		printerr("  FAIL 结算后 limbo 没清空：还剩 %d 张" % c.player.limbo.size())

	_count += 1
	var in_discard := false
	for card in c.player.discard_pile:
		if GameData.card_uid(card) == uid:
			in_discard = true
	if not in_discard:
		_fails += 1
		printerr("  FAIL 结算完的牌没有落进弃牌堆")


# 手牌节奏：开场抽 3，之后每回合补 2 且不清空，上限 6
func _test_hand_tempo() -> void:
	var deck := GameData.normalize_deck(GameData.STARTER_DECKS[0]["cards"])
	var c := Combat.new()
	c.setup(deck.duplicate(true), 100, GameData.OPPONENTS[0], [], 0, -1, 77)

	_count += 1
	if c.player.hand.size() != 3:
		_fails += 1
		printerr("  FAIL 开场手牌 %d 张（应为 3）" % c.player.hand.size())
	_count += 1
	if c.player.hand_cap != 6:
		_fails += 1
		printerr("  FAIL 手牌上限 %d（应为 6）" % c.player.hand_cap)

	c.end_player_turn()
	_count += 1
	# 一张没打，第二回合应该是 3 + 2 = 5（2026-12-02 起玩家每回合摸 2 张）
	if c.player.hand.size() != 5:
		_fails += 1
		printerr("  FAIL 第二回合手牌 %d 张（应为 3+2=5）" % c.player.hand.size())
	_count += 1
	if c.player.draw_per_turn != 2:
		_fails += 1
		printerr("  FAIL 每回合抽 %d 张（应为 2）" % c.player.draw_per_turn)

	# 一直不打：每回合多摸的牌先留在手里，超上限时交给玩家选丢（这里自动丢前几张）
	var overflowed := [0]
	c.hand_overflow.connect(func(over: int) -> void:
		overflowed[0] += 1
		c.resolve_overflow(range(over))
	)
	var guard := 0
	while c.player.hand.size() < c.player.hand_cap and not c.finished and guard < 30:
		guard += 1
		c.end_player_turn()
	c.end_player_turn()
	_count += 1
	if c.player.hand.size() > c.player.hand_cap + c.player.draw_per_turn:
		_fails += 1
		printerr("  FAIL 手牌超上限太多：%d > %d（cap %d）"
			% [c.player.hand.size(), c.player.hand_cap + c.player.draw_per_turn, c.player.hand_cap])
	_count += 1
	if overflowed[0] < 1:
		_fails += 1
		printerr("  FAIL 手牌超上限时没有要求玩家选丢")
	_count += 1
	# 超上限的牌先留在手里等玩家选丢，不能凭空消失（总张数必须守恒）
	if c.player.hand.size() + c.player.draw_pile.size() + c.player.discard_pile.size() \
			+ c.player.limbo.size() != deck.size():
		_fails += 1
		printerr("  FAIL 手牌上限生效后总张数变了：%d（原 %d）"
			% [c.player.hand.size() + c.player.draw_pile.size()
				+ c.player.discard_pile.size() + c.player.limbo.size(), deck.size()])
