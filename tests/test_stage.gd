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
	print("== 阶段结构（无尽，每阶段 3/5/7 场）==")
	# RUN_STAGES 现在只是「大 Boss 的编排周期 + 新手场 Boss 门槛」，不再是总阶段数
	check(GameData.RUN_STAGES == 3, "基础周期是 3（大 Boss 每 3 阶段一次）")
	for entry in [["rookie", 3], ["normal", 5], ["hard", 7]]:
		var mid := str(entry[0])
		check(GameData.mode_stages(mid) == int(entry[1]),
			"%s 每阶段 %d 场" % [mid, GameData.mode_stages(mid)])
		for s in GameData.RUN_STAGES:
			var stage: Array = GameData.pick_stage(s, mid)
			var tiers: Array = GameData.stage_tiers(mid, s)
			check(stage.size() == tiers.size(), "%s 阶段 %d 有 %d 场" % [mid, s + 1, stage.size()])
			var ok := true
			for i in stage.size():
				if int(stage[i]["tier"]) != int(tiers[i]):
					ok = false
			check(ok, "%s 阶段 %d 的敌人档位与 tier 表一致" % [mid, s + 1])

	print("== 同一个敌人，阶段越深越强 ==")
	for opp in GameData.OPPONENTS:
		var a := int(GameData.scale_opponent(opp, 0)["bankroll"])
		var b := int(GameData.scale_opponent(opp, 1)["bankroll"])
		var c := int(GameData.scale_opponent(opp, 2)["bankroll"])
		if not (a < b and b < c):
			check(false, "%s 的跨阶段成长不单调：%d → %d → %d" % [str(opp["name"]), a, b, c])
	check(true, "15 个敌人在阶段 0/1/2 上都严格递增")

	print("== 阶段 3 比阶段 1 厚 ==")
	var first_sum := 0
	var deep_sum := 0
	for i in GameData.pick_stage(0, "normal").size():
		first_sum += int(GameData.pick_stage(0, "normal")[i]["bankroll"])
	for i in GameData.pick_stage(2, "normal").size():
		deep_sum += int(GameData.pick_stage(2, "normal")[i]["bankroll"])
	print("    阶段 1 总本金 %d / 阶段 3 总本金 %d" % [first_sum, deep_sum])
	check(deep_sum > first_sum, "阶段 3 比阶段 1 强")

	print("== 海克斯上限 ==")
	check(GameData.MAX_AUGMENTS_PER_RUN == 3, "一局最多 3 个海克斯")

	print("== 掉落 = 敌人本金的百分比（按 Boss 类型）==")
	check(is_equal_approx(GameData.loot_ratio(""), 0.30), "普通局 30%")
	check(is_equal_approx(GameData.loot_ratio("miniboss"), 0.60), "小 Boss 60%")
	check(is_equal_approx(GameData.loot_ratio("bigboss"), 1.00), "大 Boss 100%（赢走他全部本金）")
	var dummy := {"bankroll": 100, "tier": 1, "name": "沙包"}
	check(GameData.loot_for_enemy(dummy, "") == 30, "本金 100 的普通局掉 30")
	check(GameData.loot_for_enemy(dummy, "miniboss") == 60, "本金 100 的小 Boss 掉 60")
	check(GameData.loot_for_enemy(dummy, "bigboss") == 100, "本金 100 的大 Boss 掉 100")

	print("== 撤离点 ==")
	check(GameData.boss_kind("normal", 0, 2) == "miniboss", "普通场第 1 阶段第 3 场是小 Boss（撤离点）")
	check(GameData.boss_kind("normal", 2, 4) == "bigboss", "普通场第 3 阶段第 5 场是大 Boss（撤离点）")
	check(GameData.boss_kind("normal", 0, 0) == "", "普通场第 1 阶段第 1 场不是 Boss")
	check(GameData.boss_kind("hard", 0, 2) == "miniboss", "困难场每阶段第 3 场都是小 Boss")

	print("== 入场费 ==")
	check(GameData.mode_fee(GameData.MODE_NORMAL) == 100, "普通场入场费 100")
	check(GameData.mode_fee(GameData.MODE_ROOKIE) == 0, "新手场免费")
	check(GameData.mode_fee(GameData.MODE_HARD) == 233, "困难场 233")
	var enough := maxi(0, 500 - GameData.mode_fee(GameData.MODE_NORMAL))
	check(enough == 400, "银行 500 进普通场，剩 400")
	var broke := maxi(0, 60 - GameData.mode_fee(GameData.MODE_HARD))
	check(broke == 0, "银行 60 进困难场，剩 0（欠的不追，照样能玩）")

	print("== 三档血量 ==")
	check(GameData.mode_hp(GameData.MODE_ROOKIE) == 100, "新手场 100 血")
	check(GameData.mode_hp(GameData.MODE_NORMAL) == 200, "普通场 200 血")
	check(GameData.mode_hp(GameData.MODE_HARD) == 280, "困难场 280 血")

	print("== 阶段越深，掉落越厚（自动跟随敌人本金）==")
	var stage1_loot := _stage_loot(0)
	var stage2_loot := _stage_loot(1)
	var stage3_loot := _stage_loot(2)
	print("    阶段 1 打满 = %d 金币" % stage1_loot)
	print("    阶段 2 打满 = %d 金币（%.1f 倍）" % [stage2_loot, float(stage2_loot) / float(stage1_loot)])
	print("    阶段 3 打满 = %d 金币（%.1f 倍）" % [stage3_loot, float(stage3_loot) / float(stage1_loot)])
	check(stage2_loot > stage1_loot, "阶段 2 比阶段 1 赚得多")
	check(stage3_loot > stage2_loot, "阶段 3 比阶段 2 赚得多")

	print("== 三档掉落曲线 ==")
	# 新手场是素材农场：任何深度都不掉 Lv2 / 词条 / Lv3
	for deep in [0, 3, 10, 20]:
		var pr: Dictionary = GameData.loot_profile("rookie", deep)
		check(float(pr["lv2"]) == 0.0 and float(pr["affix"]) == 0.0 and float(pr["lv3"]) == 0.0,
			"新手场阶段 %d：不掉 Lv2 / 词条 / Lv3" % (deep + 1))
	# 普通场：第 4 阶段还不掉，第 5 阶段 8%，第 13 阶段封顶 40%
	check(float(GameData.loot_profile("normal", 3)["lv3"]) == 0.0,
		"普通场第 4 阶段仍然不掉 Lv3")
	check(is_equal_approx(float(GameData.loot_profile("normal", 4)["lv3"]), 0.08),
		"普通场第 5 阶段 Lv3 = 8%")
	check(is_equal_approx(float(GameData.loot_profile("normal", 12)["lv3"]), 0.40),
		"普通场第 13 阶段封顶 40%")
	check(is_equal_approx(float(GameData.loot_profile("normal", 30)["lv3"]), 0.40),
		"普通场再深也不会超过 40%")
	# 困难场：第 2 阶段 15%，第 9 阶段封顶 55%
	check(is_equal_approx(float(GameData.loot_profile("hard", 1)["lv3"]), 0.15),
		"困难场第 2 阶段 Lv3 = 15%")
	check(is_equal_approx(float(GameData.loot_profile("hard", 8)["lv3"]), 0.55),
		"困难场第 9 阶段封顶 55%")
	# 单调不减
	for mode in ["normal", "hard"]:
		var prev := -1.0
		var mono := true
		for st in 30:
			var v := float(GameData.loot_profile(str(mode), st)["lv3"])
			if v < prev - 0.0001:
				mono = false
			prev = v
		check(mono, "%s 的 Lv3 概率随阶段单调不减" % str(mode))

	print("== 阶段真无尽：深阶段照样能编排 ==")
	for deep in [5, 8, 12]:
		var st: Array = GameData.pick_stage(deep, "normal")
		var tiers: Array = GameData.stage_tiers("normal", deep)
		var n_mid := GameData.mode_stages("normal")
		check(st.size() == n_mid and tiers.size() == n_mid,
			"阶段 %d 仍是 %d 场" % [deep + 1, st.size()])
		var deep_loot := _stage_loot(deep)
		check(deep_loot > stage3_loot,
			"阶段 %d 的收入高于阶段 3（%d > %d）" % [deep + 1, deep_loot, stage3_loot])
	# 敌人本体也一直变厚，没有封顶
	var opp0 := GameData.OPPONENTS[0]
	var b5 := int(GameData.scale_opponent(opp0, 5)["bankroll"])
	var b6 := int(GameData.scale_opponent(opp0, 6)["bankroll"])
	check(b6 > b5, "阶段 7 的敌人比阶段 6 更厚（%d > %d）" % [b6, b5])

	print("== 大 Boss 是周期，不是终点 ==")
	var n2 := GameData.mode_stages("normal")
	for st2 in [2, 5, 8]:
		check(GameData.boss_kind("normal", st2, n2 - 1) == "bigboss",
			"阶段 %d 末尾是大 Boss" % (st2 + 1))
	for st3 in [3, 4, 6, 7]:
		check(GameData.boss_kind("normal", st3, n2 - 1) != "bigboss",
			"阶段 %d 末尾不是大 Boss" % (st3 + 1))

	if fails == 0:
		print("\nALL PASS")
	else:
		print("\n%d FAILED" % fails)
	quit()


func _stage_loot(stage_index: int) -> int:
	var stage: Array = GameData.pick_stage(stage_index, "normal")
	var total := 0
	for i in stage.size():
		total += GameData.loot_for_enemy(stage[i], GameData.boss_kind("normal", stage_index, i))
	return total
