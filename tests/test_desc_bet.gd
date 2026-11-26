extends SceneTree

# 动态卡面文案与战斗结算一致性：
#   36 张卡 × 3 级 × 3 档押注，desc_at_bet 里第一个「+N 倍率」数字
#   必须等于 combat._apply_card_effects 真实结算出的倍率增量。
#   这样「卡面写多少、结算就加多少」，数值永远不会漂移。
#   godot --headless --path . --script res://tests/test_desc_bet.gd

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")

var _fails := 0
var _count := 0


func _initialize() -> void:
	# 隔离用户的卡牌文本覆盖（用户改过 24 张卡的描述，会盖掉 CARD_DESC）
	GameData.override_path = "user://test_desc_bet_overrides.cfg"
	GameData._overrides_loaded = false
	GameData._overrides.clear()
	_check_all()
	if _fails > 0:
		printerr("  FAIL %d / %d" % [_fails, _count])
		quit(1)
		return
	print("ALL PASS (%d 项)" % _count)
	quit(0)


func _check_all() -> void:
	for id in GameData.CARDS.keys():
		for lv in range(1, GameData.MAX_LV + 1):
			var card: Dictionary = GameData.make_card(id, lv, "")
			for bet in range(1, GameData.MAX_BET + 1):
				_count += 1
				var text := GameData.desc_at_bet(card, bet)
				var shown := _first_number(text)
				var actual := _settled_gain(card, bet)
				if shown != actual:
					_fails += 1
					printerr("  FAIL %s Lv%d 押%d：卡面 +%d vs 结算 +%d「%s」" % [id, lv, bet, shown, actual, text])
	# 隐藏卡底牌（不在 CARDS 里）
	var ace: Dictionary = GameData.make_card("ace", 3, "")
	_count += 1
	var ace_shown := _first_number(GameData.desc_at_bet(ace, 3))
	if ace_shown != 6:
		_fails += 1
		printerr("  FAIL ace：卡面 +%d 不是 +6" % ace_shown)


# 卡面第一个数字（「+N 倍率」里的 N）
func _first_number(text: String) -> int:
	var re := RegEx.new()
	re.compile("\\+(\\d+)")
	var m := re.search(text)
	if m == null:
		return -999
	return int(m.get_string(1))


# 用 combat 真实结算这张卡带来的倍率增量
func _settled_gain(card: Dictionary, bet: int) -> int:
	var c := Combat.new()
	c.setup(GameData.PLAYER_STARTING_DECK.duplicate(), GameData.PLAYER_START_BANKROLL,
		GameData.OPPONENTS[0])
	# 空手牌 + 空牌堆：挤压/头奖这类「按抽到几张」的浮动项归零，
	# 结算出的就是卡面第一个数字（无条件的那部分涨幅）。
	c.player.draw_pile.clear()
	c.player.discard_pile.clear()
	c.player.hand.clear()
	c.player.chips = 0
	c.player.bets_this_turn = 1   # 连环卡面的第一档对应「本回合第 1 张」
	var before: float = c.player.multiplier
	c._apply_card_effects(c.player, card, bet)
	return int(round(c.player.multiplier - before))
