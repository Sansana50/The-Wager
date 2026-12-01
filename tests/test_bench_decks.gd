extends SceneTree

# 三套难度测试基准牌组（低 / 中 / 高）的结构自检。
#   godot --headless --path . --script res://tests/test_bench_decks.gd
#
# 只锁结构：张数、同名上限、等级与档位构成、三套之间的强度梯度。
# 通过率不在这里测 —— 那是平衡探针（跑 Combat）的事。

const GameData = preload("res://scripts/game_data.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _init() -> void:
	print("== 三套都登记了 ==")
	var keys: Array = GameData.bench_keys()
	check(keys.size() == 3, "正好三套（实际 %d）" % keys.size())
	for key in ["low", "mid", "high"]:
		check(keys.has(key), "登记了 %s" % key)

	var stats := {}
	for key in ["low", "mid", "high"]:
		print("== %s ==" % key)
		var deck: Array = GameData.bench_deck(key)
		check(deck.size() == 9, "%s 是 9 张" % key)

		var names := {}
		var tiers: Array[int] = []
		var lvs: Array[int] = []
		for c in deck:
			check(GameData.CARDS.has(str(c.get("id", ""))), "%s 的 %s 在卡表里" % [key, c.get("id", "?")])
			var id := str(c.get("id", ""))
			names[id] = int(names.get(id, 0)) + 1
			tiers.append(GameData.card_tier(c))
			lvs.append(int(c.get("lv", 1)))
		for id in names:
			check(int(names[id]) <= 3, "%s 的 %s 不超过 3 张（实际 %d）" % [key, id, int(names[id])])

		var tier_max := 0
		var lv_max := 1
		var lv2 := 0
		var lv3 := 0
		var tier2 := 0
		for i in deck.size():
			tier_max = maxi(tier_max, tiers[i])
			lv_max = maxi(lv_max, lvs[i])
			if lvs[i] == 2:
				lv2 += 1
			elif lvs[i] == 3:
				lv3 += 1
			if tiers[i] == 2:
				tier2 += 1

		var tier_sum := 0
		var lv_sum := 0
		for i in deck.size():
			tier_sum += tiers[i]
			lv_sum += lvs[i]
		stats[key] = {"tier": float(tier_sum) / 9.0, "lv": float(lv_sum) / 9.0, "tier2": tier2, "lv3": lv3}

		if key == "low":
			check(tier_max <= 1, "低档没有重注（tier 最大 %d）" % tier_max)
			check(lv_max == 1, "低档全是 Lv1（最高 Lv%d）" % lv_max)
		elif key == "mid":
			check(lv2 >= 2, "中档至少 2 张 Lv2（实际 %d）" % lv2)
			check(tier2 == 0, "中档没有重注（tier2 张数 %d）" % tier2)
		else:
			check(tier2 >= 2, "高档至少 2 张重注（实际 %d）" % tier2)
			check(lv3 >= 1, "高档至少 1 张 Lv3（实际 %d）" % lv3)

	print("== 三套的强度梯度 ==")
	check(stats["low"]["tier"] < stats["mid"]["tier"], "平均档位 低 < 中（%.2f < %.2f）" % [stats["low"]["tier"], stats["mid"]["tier"]])
	check(stats["mid"]["tier"] < stats["high"]["tier"], "平均档位 中 < 高（%.2f < %.2f）" % [stats["mid"]["tier"], stats["high"]["tier"]])
	check(stats["low"]["lv"] < stats["mid"]["lv"], "平均等级 低 < 中（%.2f < %.2f）" % [stats["low"]["lv"], stats["mid"]["lv"]])
	check(stats["mid"]["lv"] < stats["high"]["lv"], "平均等级 中 < 高（%.2f < %.2f）" % [stats["mid"]["lv"], stats["high"]["lv"]])

	print("== 返回的是实例、不是常量 ==")
	var a: Array = GameData.bench_deck("low")
	var b: Array = GameData.bench_deck("low")
	check(a[0]["uid"] != b[0]["uid"], "两次取到的是不同实例（uid 不同）")

	if fails == 0:
		print("\nALL PASS")
	else:
		print("\n%d FAILED" % fails)
	quit()
