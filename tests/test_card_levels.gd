extends SceneTree

# 卡牌等级自检。
#
# 等级管数值、词条管机制 —— 合成产物没有词条，这条界线是机制自带的。
# 这里验三件事：
#   1. 每张卡都有三级数值和三级文案（没有漏）
#   2. 升级只放大收益，代价一项都不许变大
#   3. 具体数字真的按等级走（不是只改了文案）
#
#   godot --headless --path . --script res://tests/test_card_levels.gd

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


# 单张牌打一次，返回结算后的战斗对象
func _fight(card_id: String, lv: int, bet: int, chips := 9, bankroll := 100) -> Combat:
	var c := Combat.new()
	c.busted.connect(c.continue_after_bust)
	c.setup([GameData.make_card(card_id, lv, "")], 100, GameData.OPPONENTS[0], [])
	c.player.can_bust = false
	c.player.hand = [GameData.make_card(card_id, lv, "")]
	c.player.chips = chips
	c.player.bankroll = bankroll
	c.player.max_bankroll = 100
	c.play_card(0, bet)
	return c


func _init() -> void:
	# 隔离用户真实的 card_overrides.cfg（用户自己改过的文案可能不含高亮词，会污染下面的高亮断言）
	GameData.override_path = "user://test_card_levels_overrides.cfg"
	GameData._overrides_loaded = false
	GameData._overrides.clear()
	print("== 每张卡都有三级数值和文案 ==")
	var missing_lv: Array[String] = []
	var missing_desc: Array[String] = []
	var bad_len: Array[String] = []
	for id in GameData.CARDS:
		if not GameData.CARD_LV.has(id):
			missing_lv.append(str(id))
		if not GameData.CARD_DESC.has(id):
			missing_desc.append(str(id))
		else:
			var arr: Array = GameData.CARD_DESC[id]
			if arr.size() != 3:
				bad_len.append(str(id))
			for s in arr:
				if str(s).strip_edges() == "":
					bad_len.append(str(id))
	check(missing_lv.is_empty(), "36 张卡都有等级数值表（缺 %s）" % str(missing_lv))
	check(missing_desc.is_empty(), "36 张卡都有三级文案（缺 %s）" % str(missing_desc))
	check(bad_len.is_empty(), "每张卡正好 3 条非空文案（异常 %s）" % str(bad_len))

	print("== 三个等级的文案互不相同 ==")
	var same: Array[String] = []
	for id in GameData.CARD_DESC:
		var a: Array = GameData.CARD_DESC[id]
		if str(a[0]) == str(a[1]) or str(a[1]) == str(a[2]):
			same.append(str(id))
	check(same.is_empty(), "没有哪张卡的 Lv1/Lv2/Lv3 文案重复（重复 %s）" % str(same))

	print("== card_desc 真的按等级返回 ==")
	for id in ["press", "guard", "burn"]:
		var d1 := GameData.card_desc(GameData.make_card(id, 1, ""))
		var d3 := GameData.card_desc(GameData.make_card(id, 3, ""))
		check(d1 != d3, "%s 的 Lv1 和 Lv3 文案不同" % id)

	print("== 压注：押 3 的倍率 7 → 8 → 9 ==")
	var want := [7.0, 8.0, 9.0]
	for lv in [1, 2, 3]:
		var c := _fight("press", lv, 3)
		check(is_equal_approx(c.player.multiplier, want[lv - 1]),
			"压注 Lv%d 押 3 → 倍率 ×%.1f（期望 ×%.1f）" % [lv, c.player.multiplier, want[lv - 1]])

	print("== 点数：Lv1 免费 1 张，Lv2 免费 2 张 ==")
	for lv in [1, 2]:
		var c := _fight("point", lv, 1)
		check(c.player.free_charges == lv, "点数 Lv%d 给 %d 次免费（实际 %d）" % [lv, lv, c.player.free_charges])

	print("== 看牌：爆发率递减 ==")
	var base_chance := 0.35
	for lv in [1, 2, 3]:
		var c := Combat.new()
		c.busted.connect(c.continue_after_bust)
		c.setup([GameData.make_card("insight", lv, "")], 100, GameData.OPPONENTS[0], [])
		var ch := c._bust_chance_for(c.player, GameData.make_card("insight", lv, ""), 3)
		check(ch < base_chance, "看牌 Lv%d 押 3 成功率升到 %.0f%%" % [lv, (1.0 - ch) * 100.0])
		if lv == 3:
			check(ch <= 0.001, "看牌 Lv3 押 3 完全不爆（%.3f）" % ch)

	print("== 保险：护盘 Lv1/3 押 3 → 9 / 18 ==")
	for lv in [1, 3]:
		var c := _fight("guard", lv, 3)
		var expect := 9 if lv == 1 else 18
		check(c.player.insurance == expect,
			"护盘 Lv%d 保险 %d（期望 %d）" % [lv, c.player.insurance, expect])

	print("== 破釜：Lv1 烧一半，Lv3 只烧三分之一 ==")
	var c1 := _fight("burn", 1, 1, 9, 99)
	check(c1.player.bankroll == 49, "破釜 Lv1：99 → %d（期望 49）" % c1.player.bankroll)
	var c3 := _fight("burn", 3, 1, 9, 99)
	check(c3.player.bankroll == 66, "破釜 Lv3：99 → %d（期望 66）" % c3.player.bankroll)

	print("== 代价不随等级增加 ==")
	# 血契不管几级都只掉 5
	for lv in [1, 2, 3]:
		var c := _fight("bloodpact", lv, 1, 9, 100)
		check(c.player.bankroll == 95, "血契 Lv%d 都只掉 5 血（实际剩 %d）" % [lv, c.player.bankroll])
	# 削薄不管几级都只掉 3
	for lv in [1, 2, 3]:
		var c := _fight("thin", lv, 1, 9, 100)
		check(c.player.bankroll == 97, "削薄 Lv%d 都只掉 3 血（实际剩 %d）" % [lv, c.player.bankroll])

	print("== 升级要有实际提升 ==")
	for id in ["press", "guard", "bulwark", "greedy", "hedge", "deathbed"]:
		var a := _fight(id, 1, 3)
		var b := _fight(id, 3, 3)
		var better := (b.player.multiplier > a.player.multiplier + 0.001) \
			or (b.player.insurance > a.player.insurance) \
			or (b.player.cash_bonus > a.player.cash_bonus + 0.001) \
			or (b.player.chips > a.player.chips)
		check(better, "%s 的 Lv3 比 Lv1 强" % id)

	print("== 图鉴高亮：标签配对、三级颜色不同、没有嵌套 ==")
	var hl1 := GameData.lv_color(1)
	var hl2 := GameData.lv_color(2)
	var hl3 := GameData.lv_color(3)
	check(hl1 != hl2 and hl2 != hl3 and hl1 != hl3, "三个等级的高亮色互不相同")
	var bad_tags: Array[String] = []
	var no_hl: Array[String] = []
	for id in GameData.CARDS:
		for lv in [1, 2, 3]:
			var t := GameData.highlighted_desc(str(id), lv)
			var opens := t.count("[color=")
			var closes := t.count("[/color]")
			if opens != closes:
				bad_tags.append("%s Lv%d：%d 开 / %d 闭" % [str(id), lv, opens, closes])
			if opens == 0:
				no_hl.append("%s Lv%d" % [str(id), lv])
			if t.contains("[color=#[a-f0-9]*][color="):
				bad_tags.append("%s Lv%d：嵌套标签" % [str(id), lv])
	check(bad_tags.is_empty(), "108 条描述的 BBCode 标签都配对、无嵌套（异常 %s）" % str(bad_tags))
	check(no_hl.is_empty(), "每条描述至少有一个高亮（没高亮的 %s）" % str(no_hl))

	var sample := GameData.highlight_text("筹码 +2，倍率 ×2。", 3)
	check(sample.contains(GameData.lv_color(3).to_html(false)), "高亮用的是第 3 级的颜色")
	check(sample.contains("筹码") and sample.contains("+2"), "术语和数值都被承载")
	check(not sample.contains(" 筹码"), "术语前的空格不进高亮区")

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: ", fails)
	quit(1 if fails > 0 else 0)
