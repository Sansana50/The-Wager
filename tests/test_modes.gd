extends SceneTree

# 三档（新手 / 普通 / 困难）的结构自检。
#   godot --headless --path . --script res://tests/test_modes.gd
#
# 这里只锁「档位之间的相对关系」：谁贵、谁难、谁掉得多、谁输了不丢牌组。
# 绝对数值（通过率）不在这里测 —— 那是 test_stage_odds 的事，而且它慢。

const GameData = preload("res://scripts/game_data.gd")
const Profile = preload("res://scripts/profile.gd")

const ROOKIE := GameData.MODE_ROOKIE
const NORMAL := GameData.MODE_NORMAL
const HARD := GameData.MODE_HARD

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _init() -> void:
	print("== 三档都在 ==")
	check(GameData.MODE_ORDER.size() == 3, "三个档位（实际 %d）" % GameData.MODE_ORDER.size())
	check(GameData.MODES.size() == 3, "MODES 里正好三档")
	for id in GameData.MODE_ORDER:
		var p: Dictionary = GameData.mode(str(id))
		var missing: Array[String] = []
		for key in ["name", "fee", "lose_deck", "bankroll_mult", "gold_mult",
				"loot_lv2", "loot_affix", "augments", "hp", "heal", "stages", "desc"]:
			if not p.has(key):
				missing.append(str(key))
		check(missing.is_empty(), "%s 字段齐全（缺 %s）" % [str(p.get("name", id)), str(missing)])
		check(str(p["desc"]).strip_edges() != "", "%s 有说明" % str(p["name"]))

	print("== 入场费逐级递增 ==")
	var f_r := GameData.mode_fee(ROOKIE)
	var f_n := GameData.mode_fee(NORMAL)
	var f_h := GameData.mode_fee(HARD)
	check(f_r == 0, "新手场免费（%d）" % f_r)
	check(f_r < f_n and f_n < f_h, "入场费递增：%d < %d < %d" % [f_r, f_n, f_h])
	check(f_n == GameData.ENTRY_FEE, "ENTRY_FEE 就是普通场的价")

	print("== 只有新手场输了不丢牌组 ==")
	check(not GameData.mode_loses_deck(ROOKIE), "新手场：输了只丢战利品")
	check(GameData.mode_loses_deck(NORMAL), "普通场：输了丢牌组")
	check(GameData.mode_loses_deck(HARD), "困难场：输了丢牌组")

	print("== 敌人逐级变硬 ==")
	var b_r := float(GameData.mode(ROOKIE)["bankroll_mult"])
	var b_n := float(GameData.mode(NORMAL)["bankroll_mult"])
	var b_h := float(GameData.mode(HARD)["bankroll_mult"])
	check(b_r < b_n and b_n < b_h, "敌人本金倍率：%.2f < %.2f < %.2f" % [b_r, b_n, b_h])

	var dummy := {"name": "沙包", "tier": 2, "bankroll": 100, "deck": GameData.STANDARD_DECK}
	var hp_r := int(GameData.scale_opponent(dummy, 0, b_r)["bankroll"])
	var hp_n := int(GameData.scale_opponent(dummy, 0, b_n)["bankroll"])
	var hp_h := int(GameData.scale_opponent(dummy, 0, b_h)["bankroll"])
	check(hp_r < hp_n and hp_n < hp_h,
		"同一个敌人三档血量：%d / %d / %d" % [hp_r, hp_n, hp_h])
	# 倍率必须和「阶段成长」叠得上，不能一个覆盖掉另一个
	var deep := int(GameData.scale_opponent(dummy, 5, b_h)["bankroll"])
	check(deep > hp_h, "困难场第 6 阶段还是比第 1 阶段厚（%d > %d）" % [deep, hp_h])

	print("== 收益逐级递增 ==")
	var g_r := float(GameData.mode(ROOKIE)["gold_mult"])
	var g_n := float(GameData.mode(NORMAL)["gold_mult"])
	var g_h := float(GameData.mode(HARD)["gold_mult"])
	check(g_r < g_n and g_n < g_h, "金币倍率：%.2f < %.2f < %.2f" % [g_r, g_n, g_h])
	var l_r := GameData.loot_for_enemy(dummy, "bigboss", g_r)
	var l_n := GameData.loot_for_enemy(dummy, "bigboss", g_n)
	var l_h := GameData.loot_for_enemy(dummy, "bigboss", g_h)
	check(l_r < l_n and l_n < l_h, "大 Boss 掉落：%d / %d / %d" % [l_r, l_n, l_h])
	# 困难场的掉落必须显著高，否则「通过率掉 2.8 倍」会让它变成纯惩罚
	check(g_h >= 3.0, "困难场金币倍率 ≥ ×3（实际 ×%.1f）" % g_h)

	var a_r := GameData.mode_augments(ROOKIE)
	var a_n := GameData.mode_augments(NORMAL)
	var a_h := GameData.mode_augments(HARD)
	check(a_r <= a_n and a_n < a_h, "海克斯：%d / %d / %d" % [a_r, a_n, a_h])

	print("== 三档的耐久与收益 ==")
	check(GameData.mode_hp(ROOKIE) == 100 and GameData.mode_hp(NORMAL) == 200
		and GameData.mode_hp(HARD) == 340, "血量 100 / 200 / 340")
	check(is_equal_approx(GameData.mode_heal(ROOKIE), 0.0)
		and is_equal_approx(GameData.mode_heal(NORMAL), 0.0)
		and is_equal_approx(GameData.mode_heal(HARD), 0.0), "没有战后回血（阶段结束才回满）")
	check(GameData.mode_stages(ROOKIE) == 3 and GameData.mode_stages(NORMAL) == 5
		and GameData.mode_stages(HARD) == 7, "每阶段 3 / 5 / 7 场")

	print("== 一个阶段的敌人组成 ==")
	for id in GameData.MODE_ORDER:
		var tiers: Array = GameData.mode_tiers(str(id))
		var name := GameData.mode_name(str(id))
		check(tiers.size() == GameData.mode_stages(str(id)),
			"%s 的组成是 %d 场" % [name, tiers.size()])
		# 池子必须够：一阶段里不能重复出场同一批敌人
		for t in [1, 2, 3]:
			var need: int = tiers.count(t)
			if need == 0:
				continue
			var have := 0
			for opp in GameData.OPPONENTS:
				if int(opp["tier"]) == t:
					have += 1
			check(have >= need, "%s 用 %d 个 tier%d，池子里有 %d 个" % [name, need, t, have])
		# 抽出来的实际组成必须和表一致
		var counts := {1: 0, 2: 0, 3: 0}
		for round_i in 20:
			var stage: Array = GameData.pick_stage(0, str(id))
			var seen := {1: 0, 2: 0, 3: 0}
			for opp in stage:
				seen[int(opp["tier"])] = int(seen[int(opp["tier"])]) + 1
			for t in [1, 2, 3]:
				if int(seen[t]) != tiers.count(t):
					counts[t] = -999
		check(int(counts[1]) != -999 and int(counts[2]) != -999 and int(counts[3]) != -999,
			"%s 抽 20 次，组成都和表一致" % name)

	check(GameData.boss_kind(ROOKIE, 2, 2) == "miniboss", "新手场只有最后一个阶段末是小 Boss")
	check(GameData.boss_kind(NORMAL, 2, 4) == "bigboss", "普通场第 3 阶段末是大 Boss")
	check(GameData.boss_kind(HARD, 0, 2) == "miniboss", "困难场每阶段第 3 场是小 Boss")
	check(GameData.boss_kind(HARD, 2, 6) == "bigboss", "困难场第 3 阶段末是大 Boss")

	print("== 战利品质量按档位走 ==")
	for id in GameData.MODE_ORDER:
		var p: Dictionary = GameData.mode(str(id))
		var lv2 := 0
		var affix := 0
		for i in 600:
			var card := GameData.roll_loot_card(false, str(id))
			if GameData.card_lv(card) == 2:
				lv2 += 1
			if GameData.card_affix(card) != "":
				affix += 1
		var rate_lv2 := float(lv2) / 600.0
		var rate_affix := float(affix) / 600.0
		check(absf(rate_lv2 - float(p["loot_lv2"])) < 0.08,
			"%s Lv2 实测 %.1f%%（设定 %.0f%%）" % [
				str(p["name"]), rate_lv2 * 100.0, float(p["loot_lv2"]) * 100.0])
		check(absf(rate_affix - float(p["loot_affix"])) < 0.08,
			"%s 词条实测 %.1f%%（设定 %.0f%%）" % [
				str(p["name"]), rate_affix * 100.0, float(p["loot_affix"]) * 100.0])

	# 新手场只给裸卡：这是它不能当提款机的另一半
	var plain := 0
	for i in 400:
		var c := GameData.roll_loot_card(true, ROOKIE)   # 连大 Boss 的保底也压不住
		if GameData.card_lv(c) == 1 and GameData.card_affix(c) == "":
			plain += 1
	check(plain == 400, "新手场的战利品永远是裸 Lv1（400/400）")

	print("== 默认档位 ==")
	Profile.reset()
	check(Profile.mode == NORMAL, "默认进普通场（%s）" % Profile.mode)

	if fails == 0:
		print("\nALL PASS")
	else:
		print("\n%d FAILED" % fails)
	quit()
