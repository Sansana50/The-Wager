extends SceneTree

# 教学局剧本自检：六幕的闸门表和台词数字。
# 闸门的正确性决定「新手会不会在第 1 幕就去按收手」，
# 台词的正确性决定「屏幕上说 +1 的时候，倍率是不是真的 +1」。
#   godot --headless --path . --script res://tests/test_tutorial.gd

const Tutorial = preload("res://scripts/tutorial.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _init() -> void:
	print("== 幕数与三张表对齐 ==")
	check(Tutorial.STEP_COUNT == 6, "一共 6 幕")
	check(Tutorial.TITLES.size() == Tutorial.STEP_COUNT, "TITLES 长度 = 6")
	check(Tutorial.ALLOW.size() == Tutorial.STEP_COUNT, "ALLOW 长度 = 6")
	check(Tutorial.TARGET.size() == Tutorial.STEP_COUNT, "TARGET 长度 = 6")
	for i in Tutorial.STEP_COUNT:
		check(Tutorial.title(i) != "", "第 %d 幕有标题" % (i + 1))

	print("")
	print("== 闸门：这一步只能按这一个 ==")
	# 第 1 幕：只能选押 1。出牌和收手都不能按。
	check(Tutorial.allows(0, "bet1"), "幕 1 放行押 1")
	check(not Tutorial.allows(0, "card"), "幕 1 挡住出牌")
	check(not Tutorial.allows(0, "cash"), "幕 1 挡住收手")
	# 第 2/3 幕：只能出牌，不能收手（否则玩家跳过倍率直接结算）
	check(Tutorial.allows(1, "card"), "幕 2 放行出牌")
	check(not Tutorial.allows(1, "cash"), "幕 2 挡住收手")
	check(Tutorial.allows(2, "card"), "幕 3 放行出牌")
	check(not Tutorial.allows(2, "cash"), "幕 3 挡住收手")
	# 第 4 幕：只能收手，不能继续出牌（否则台词里的伤害对不上）
	check(Tutorial.allows(3, "cash"), "幕 4 放行收手")
	check(not Tutorial.allows(3, "card"), "幕 4 挡住出牌")
	# 第 5/6 幕：交还给玩家
	for i in [4, 5]:
		check(Tutorial.allows(i, "card") and Tutorial.allows(i, "cash"),
			"幕 %d 两个动作都放行" % (i + 1))
	# 越界当作不限制，免得以后加幕忘了改判定
	check(Tutorial.allows(99, "whatever"), "越界幕号不限制")

	print("")
	print("== 高亮目标 ==")
	check(Tutorial.target(0) == "bet", "幕 1 点亮押注格")
	check(Tutorial.target(1) == "card" and Tutorial.target(2) == "card", "幕 2/3 点亮手牌")
	check(Tutorial.target(3) == "cash", "幕 4 点亮收手按钮")
	check(Tutorial.target(99) == "", "越界幕号没有目标")

	print("")
	print("== 台词里的数字 ==")
	var ctx := {
		"chance": 0.10, "chance2": 0.20, "chance3": 0.35,
		"mult": 4.0, "dmg": 11, "dealer_dmg": 7,
	}
	var l0 := Tutorial.line(0, ctx)
	check(l0.contains("90%"), "幕 1 说押 1 有 90% 机会过")
	check(l0.contains("80%") and l0.contains("65%"), "幕 1 顺带说押 2/押 3 的成功率")
	# 成功率来自状态而不是写死：换一组爆率，台词必须跟着变
	var ctx_slow := ctx.duplicate()
	ctx_slow["chance"] = 0.30
	check(Tutorial.line(0, ctx_slow).contains("70%"), "幕 1 的百分比跟着爆率变")

	var l2 := Tutorial.line(2, ctx)
	check(l2.contains("×4"), "幕 2 报出当前倍率 ×4")
	var ctx2 := ctx.duplicate()
	ctx2["mult"] = 12.0
	check(Tutorial.line(2, ctx2).contains("×12"), "倍率变了，台词跟着变")

	var l3 := Tutorial.line(3, ctx)
	check(l3.contains("11"), "幕 3 报出收手伤害 11")
	check(l3.contains("0.4"), "幕 3 说出玩家兑现系数 0.4")

	var l4 := Tutorial.line(4, ctx)
	check(l4.contains("7"), "幕 4 报出庄家这手打掉 7")
	check(l4.contains("0.8"), "幕 4 说出庄家兑现系数 0.8")

	print("")
	print("== 隐藏数字保护：台词里不能出现写死的倍率 ==")
	# 幕 2 以前，玩家还没打「加倍」，倍率必须是 1
	var ctx1 := {"chance": 0.10, "mult": 1.0, "dmg": 1, "dealer_dmg": 1}
	check(Tutorial.line(2, ctx1).contains("×1"), "倍率还是 1 的时候就说 ×1")

	print("")
	print("== 第三课：押 2 ==")
	check(Tutorial.l3_count() == 6, "第三课一共 6 幕")
	check(Tutorial.L3_TITLES.size() == Tutorial.l3_count(), "L3 标题表齐")
	check(Tutorial.L3_ALLOW.size() == Tutorial.l3_count(), "L3 闸门表齐")
	check(Tutorial.L3_TARGET.size() == Tutorial.l3_count(), "L3 目标表齐")
	check(Tutorial.l3_title(0) != "" and Tutorial.l3_title(Tutorial.l3_count() - 1) != "", "首末幕有标题")
	check(Tutorial.l3_allows(0, "bet2"), "幕 1 放行押 2")
	check(not Tutorial.l3_allows(0, "bet1"), "幕 1 挡住押 1")
	check(not Tutorial.l3_allows(0, "bet3"), "幕 1 挡住押 3")
	check(not Tutorial.l3_allows(0, "card"), "幕 1 挡住出牌")
	check(Tutorial.l3_allows(1, "card") and not Tutorial.l3_allows(1, "cash"), "幕 2 只放行出牌")
	check(Tutorial.l3_allows(2, "card") and not Tutorial.l3_allows(2, "cash"), "幕 3 只放行出牌")
	check(Tutorial.l3_allows(3, "cash") and not Tutorial.l3_allows(3, "card"), "幕 4 只放行收手")
	check(Tutorial.l3_target(0) == "bet", "幕 1 点亮押注格")
	check(Tutorial.l3_target(1) == "card" and Tutorial.l3_target(2) == "card", "幕 2/3 点亮手牌")
	check(Tutorial.l3_target(3) == "cash", "幕 4 点亮收手按钮")
	check(Tutorial.l3_target(99) == "", "越界幕号没有目标")

	var l3ctx := {
		"chance": 0.10, "chance2": 0.20, "chance3": 0.35,
		"gain1": 1, "gain2": 3, "gain3": 6, "gain": 3, "double_gain": 6,
		"mult": 4.0, "dmg": 6, "dealer_dmg": 7,
	}
	var t0 := Tutorial.l3_line(0, l3ctx)
	check(t0.contains("80%") and t0.contains("90%"), "幕 1 报出押 2 = 80%、押 1 = 90%")
	check(t0.contains("+3") and t0.contains("+1"), "幕 1 报出 +3 / +1 的档位差")
	check(Tutorial.l3_line(1, l3ctx).contains("×4"), "幕 2 报出当前倍率 ×4")
	var t2 := Tutorial.l3_line(2, l3ctx)
	check(t2.contains("+6") and t2.contains("×10"), "幕 3 报出加倍 +6 → ×10")
	check(t2.contains("倍底子") and t2.contains("放大了"), "幕 3 讲出平方放大")
	check(Tutorial.l3_line(3, l3ctx).contains("51%"), "幕 4 报出三张全过 51%")
	check(Tutorial.l3_line(4, l3ctx).contains("65%"), "幕 5 报出押 3 = 65%")
	var l3slow := l3ctx.duplicate()
	l3slow["chance2"] = 0.30
	check(Tutorial.l3_line(0, l3slow).contains("70%"), "第三课的百分比跟着爆率变")

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: ", fails)
	quit(1 if fails > 0 else 0)
