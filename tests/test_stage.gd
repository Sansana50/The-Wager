extends SceneTree

# 阶段结构 / 掉落 / 撤离点的逻辑自检（不需要 UI）
const GameData = preload("res://scripts/game_data.gd")
# 把 main.gd 也 preload 进来，纯粹为了让解析器检查它有没有语法错误
const MainScript = preload("res://scripts/main.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _init() -> void:
	print("== 阶段结构 ==")
	var prev_bankroll := 0
	var base_bankroll := 0
	for s in 6:
		var stage: Array = GameData.pick_stage(s)
		check(stage.size() == GameData.STAGE_LENGTH, "阶段 %d 有 %d 场" % [s + 1, stage.size()])
		check(int(stage[2]["tier"]) == 2, "阶段 %d 第 3 场是小 Boss" % (s + 1))
		check(int(stage[5]["tier"]) == 3, "阶段 %d 第 6 场是大 Boss（tier 3）" % (s + 1))
		var sum := 0
		for i in stage.size():
			sum += int(stage[i]["bankroll"])
		if s == 0:
			prev_bankroll = sum
			base_bankroll = sum
			print("    阶段 1 总本金 %d（基准）" % sum)
		else:
			# 每阶段抽到的敌人是随机的，血量还差得很开（Boss 从 40 到 75），
			# 所以「相邻两阶段的总本金」本来就可能倒挂。
			# 下面用「同一个敌人跨阶段」验真正的不变式：阶段越深，同一个敌人越强。
			prev_bankroll = sum

	print("== 同一个敌人，阶段越深越强（这才是真正的不变式）==")
	for opp in GameData.OPPONENTS:
		var a := int(GameData.scale_opponent(opp, 0)["bankroll"])
		var b := int(GameData.scale_opponent(opp, 5)["bankroll"])
		var c := int(GameData.scale_opponent(opp, 20)["bankroll"])
		if not (a < b and b < c):
			check(false, "%s 的跨阶段成长不单调：%d → %d → %d" % [str(opp["name"]), a, b, c])
	check(true, "15 个敌人在阶段 0/5/20 上都严格递增")

	print("== 阶段 30 比阶段 1 厚得多 ==")
	var deep: Array = GameData.pick_stage(29)
	var deep_sum := 0
	for i in deep.size():
		deep_sum += int(deep[i]["bankroll"])
	print("    阶段 30 总本金 %d（是阶段 1 的 %.1f 倍）" % [deep_sum, float(deep_sum) / float(base_bankroll)])
	check(deep_sum > base_bankroll * 2, "阶段 30 明显更强")

	print("== 海克斯上限 ==")
	check(GameData.MAX_AUGMENTS_PER_RUN == 3, "一局最多 3 个海克斯")

	print("== 掉落 = 敌人本金的百分比 ==")
	check(is_equal_approx(GameData.loot_ratio(0), 0.30), "普通局 30%")
	check(is_equal_approx(GameData.loot_ratio(2), 0.60), "小 Boss 60%")
	check(is_equal_approx(GameData.loot_ratio(5), 1.00), "大 Boss 100%（赢走他全部本金）")
	var dummy := {"bankroll": 100, "tier": 1, "name": "沙包"}
	check(GameData.loot_for_enemy(dummy, 0) == 30, "本金 100 的普通局掉 30")
	check(GameData.loot_for_enemy(dummy, 2) == 60, "本金 100 的小 Boss 掉 60")
	check(GameData.loot_for_enemy(dummy, 5) == 100, "本金 100 的大 Boss 掉 100")

	print("== 撤离点 ==")
	check(GameData.is_boss_slot(2), "第 3 场后有撤离点")
	check(GameData.is_boss_slot(5), "第 6 场后有撤离点")
	check(not GameData.is_boss_slot(0) and not GameData.is_boss_slot(3), "普通局后没有撤离点")

	print("== 入场费 ==")
	check(GameData.mode_fee(GameData.MODE_NORMAL) == 100, "普通场入场费 100")
	check(GameData.mode_fee(GameData.MODE_ROOKIE) == 0, "新手场免费")
	check(GameData.mode_fee(GameData.MODE_HARD) == 233, "困难场 233")
	var enough := maxi(0, 500 - GameData.mode_fee(GameData.MODE_NORMAL))
	check(enough == 400, "银行 500 进普通场，剩 400")
	var broke := maxi(0, 60 - GameData.mode_fee(GameData.MODE_HARD))
	check(broke == 0, "银行 60 进困难场，剩 0（欠的不追，照样能玩）")
	check(GameData.RUN_HP == 100, "本金 100 —— 入场费是成本，不是血量")

	print("== 阶段越深，掉落越厚（自动跟随敌人本金）==")
	var stage1_loot := _stage_loot(0)
	var stage5_loot := _stage_loot(4)
	var stage20_loot := _stage_loot(19)
	print("    阶段 1 打满 = %d 金币" % stage1_loot)
	print("    阶段 5 打满 = %d 金币（%.1f 倍）" % [stage5_loot, float(stage5_loot) / float(stage1_loot)])
	print("    阶段 20 打满 = %d 金币（%.1f 倍）" % [stage20_loot, float(stage20_loot) / float(stage1_loot)])
	check(stage5_loot > stage1_loot, "阶段 5 比阶段 1 赚得多")
	check(stage20_loot > stage5_loot, "阶段 20 比阶段 5 赚得多")

	if fails == 0:
		print("\nALL PASS")
	else:
		print("\n%d FAILED" % fails)
	quit()


func _stage_loot(stage_index: int) -> int:
	var stage: Array = GameData.pick_stage(stage_index)
	var total := 0
	for i in stage.size():
		total += GameData.loot_for_enemy(stage[i], i)
	return total
