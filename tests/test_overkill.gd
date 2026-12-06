extends SceneTree

# 验证伤害超量击破（伤害 >= 敌人当前血量 150%）判定与金币奖励逻辑。

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok   %s" % msg)
	else:
		print("  FAIL %s" % msg)
		fails += 1


func _initialize() -> void:
	print("== 超量击破判定测试 ==")

	# 1. 刚好未达 150%（20 血打 29 伤 = 145%）：不触发
	var c1 := _make_combat(20, 29)
	c1.end_player_turn()
	check(c1.finished and c1.player_won, "29 伤击破 20 血敌人")
	check(c1.last_overkill_excess == 0, "未达 150% 不触发超量击破（excess=0）")
	check(Combat.overkill_gold(c1.last_overkill_excess) == 0, "未触发时金币奖励为 0")

	# 2. 刚好达到 150%（20 血打 30 伤 = +50%）：触发，溢出 10 点 → +5 金
	var c2 := _make_combat(20, 30)
	c2.end_player_turn()
	check(c2.finished and c2.player_won, "30 伤击破 20 血敌人")
	check(c2.last_overkill_excess == 10, "正好 150% 触发超量击破（excess=10）")
	check(c2.last_overkill_pct == 50, "溢出百分比为 50%%（实际 %d%%）" % c2.last_overkill_pct)
	check(Combat.overkill_gold(c2.last_overkill_excess) == 5, "溢出 10 点奖励 5 金（实际 %d）" % Combat.overkill_gold(c2.last_overkill_excess))

	# 3. 巨额溢出（40 血打 160 伤 = +300%）：触发，溢出 120 点 → 封顶 +50 金
	var c3 := _make_combat(40, 160)
	c3.end_player_turn()
	check(c3.last_overkill_excess == 120, "巨额溢出记录正确（excess=120）")
	check(Combat.overkill_gold(c3.last_overkill_excess) == 50, "单次超量击破金币封顶 50（实际 %d）" % Combat.overkill_gold(c3.last_overkill_excess))

	quit(0 if fails == 0 else 1)


func _make_combat(dealer_hp: int, mult_dmg: int) -> Combat:
	var c := Combat.new()
	var opp := GameData.OPPONENTS[0].duplicate(true)
	opp["bankroll"] = dealer_hp
	c.setup(GameData.PLAYER_STARTING_DECK.duplicate(), 60, opp, [], 0, 60, 42)
	c.player.multiplier = sqrt(float(mult_dmg) / c.player_cash)
	return c
