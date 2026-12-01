extends SceneTree

# 教学局端到端：从第 1 幕真打到第 6 幕，再看两种收尾（赢 / 跳过）。
#   godot --headless --path . --script res://tests/test_tutorial_play.gd
#
# 这个测试存在的理由：六幕的闸门表 test_tutorial.gd 测过了，但**幕与幕之间的
# 推进**只有真跑一遍才知道通不通 —— 第 5 幕曾经根本没有入口，是死代码。

const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")
const Settings = preload("res://scripts/settings.gd")
const Tutorial = preload("res://scripts/tutorial.gd")

const TEST_DIR := "user://test_tutplay/"

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


# 递归收集按钮与标签的文字，用来断言覆盖层里到底摆了什么。
func _texts(node: Node) -> Array:
	var out: Array = []
	if node is Button:
		out.append((node as Button).text)
	elif node is Label:
		out.append((node as Label).text)
	for c in node.get_children():
		out.append_array(_texts(c))
	return out


func _initialize() -> void:
	Settings.lock_disk()
	Settings.speed = "fast"
	Profile.persist = true
	Profile.use_save_dir(TEST_DIR)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEST_DIR))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_PATH))
	Profile.reset()
	_run()


func _run() -> void:
	print("== 主页：教学局的二级菜单 ==")
	var mn: Node = (load("res://menu.tscn") as PackedScene).instantiate()
	root.add_child(mn)
	await process_frame
	mn._open_tutorial_menu()
	await process_frame
	var layer = mn.get("_tut_layer")
	check(layer != null, "点「教学局」弹出二级菜单")
	if layer != null:
		var txt := _texts(layer)
		var has1 := false
		var has2 := false
		for t in txt:
			if String(t).begins_with("第 一 课"):
				has1 = true
			if String(t).begins_with("第 二 课"):
				has2 = true
		check(has1, "菜单里有第一课")
		check(has2, "菜单里有第二课")
		check(txt.has("返 回"), "菜单里有返回")
		mn._close_tutorial_menu()
		await process_frame
		check(mn.get("_tut_layer") == null, "关掉之后层被清掉")
	mn.queue_free()
	await process_frame

	Profile.tutorial_request = true
	Profile.seen_tips = {}
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await process_frame
	await process_frame

	print("== 开场 ==")
	check(bool(m.get("tutorial")), "进了教学局")
	check(int(m.get("tut_step")) == 0, "停在第 1 幕：%d" % int(m.get("tut_step")))
	check(m.get("tut_bar") != null, "引导条建出来了")
	check(int(m.get("selected_bet")) == 1, "默认押 1")

	print("== 第 1 幕：点押注 ==")
	m.select_bet(1)
	await process_frame
	check(int(m.get("tut_step")) == 1, "押注之后进第 2 幕：%d" % int(m.get("tut_step")))

	print("== 第 2 幕：打一张压注 ==")
	# 手牌是扇形排的，卡片带着几度倾斜 —— 高亮框必须跟着转，否则会错开一个角。
	var bar = m.get("tut_bar")
	var fr = bar.get("_frame") if bar != null else null
	check(fr != null and absf(fr.rotation) > 0.001,
		"高亮框跟着卡片倾斜：%.3f rad" % (fr.rotation if fr != null else 0.0))
	await m._play_card_at(0)
	await process_frame
	check(int(m.get("tut_step")) == 2, "出牌之后进第 3 幕：%d" % int(m.get("tut_step")))
	var mult_now: float = float(m.get("combat").player.multiplier)
	check(mult_now > 1.0, "倍率真的涨了：%.1f" % mult_now)

	print("== 第 3 幕：再打一张加倍 ==")
	await m._play_card_at(0)
	await process_frame
	check(int(m.get("tut_step")) == 3, "第二张之后进第 4 幕：%d" % int(m.get("tut_step")))
	var mult2: float = float(m.get("combat").player.multiplier)
	check(mult2 > mult_now, "倍率继续涨：%.1f -> %.1f" % [mult_now, mult2])

	print("== 第 4 幕：收手 ==")
	# 收手是协程：先演「倍率换伤害」再报庄家出多少，最后才真的结算。
	# 不等它跑完就读状态，读到的一定是「还没收手」。
	await m._on_end_turn_pressed()
	await process_frame
	check(int(m.get("tut_step")) == 4, "收手之后进第 5 幕：%d" % int(m.get("tut_step")))
	check(int(m.get("_tut_dealer_dmg")) > 0,
		"庄家这一手的真实伤害被记下来了：%d" % int(m.get("_tut_dealer_dmg")))

	print("== 第 5 幕：等它自己讲完 ==")
	await create_timer(4.6).timeout
	check(int(m.get("tut_step")) == 5, "四秒后自动进第 6 幕：%d" % int(m.get("tut_step")))

	print("== 第 6 幕：不锁任何操作 ==")
	check(bool(m.get("tutorial")), "还在教学局里（第 6 幕只是台词）")
	var before_bank: int = Profile.bank
	m._tutorial_finish(true)
	await process_frame
	check(not bool(m.get("tutorial")), "结束后 tutorial 关掉")
	check(m.get("tut_bar") == null, "引导条拆掉了")
	check(Profile.bank == before_bank + 50, "第一次通关给 50 金：%d -> %d" % [
		before_bank, Profile.bank])

	print("== 再打一次不给钱 ==")
	var again: int = Profile.bank
	m._tutorial_finish(true)
	await process_frame
	check(Profile.bank == again, "第二次通关不再给钱：%d" % Profile.bank)

	m.queue_free()
	await process_frame

	print("== 跳过教学 ==")
	Profile.tutorial_request = true
	var m2: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(m2)
	await process_frame
	await process_frame
	check(int(m2.get("tut_step")) == 0, "新的一局又从第 1 幕开始")
	m2._tut_skip()
	await process_frame
	check(not bool(m2.get("tutorial")), "跳过后 tutorial 关掉")
	check(m2.get("tut_bar") == null, "跳过后引导条拆掉")
	m2.queue_free()
	await process_frame

	print("== 第二课：筹码 / 保险 ==")
	Profile.tutorial_lesson = 2
	Profile.tutorial_request = true
	var m3: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(m3)
	await process_frame
	await process_frame
	check(int(m3.get("tut_lesson")) == 2, "第二课认得出来")
	var c3 = m3.get("combat")
	check(c3.player.hand.size() == 3, "手里三张牌：%d" % c3.player.hand.size())
	check(GameData.card_id(c3.player.hand[0]) == "guard", "第一张是护盘")
	check(int(c3.dealer_bet) == 2, "对手押 2（保险才有意义）：%d" % int(c3.dealer_bet))
	check(bool(m3._tut_allows("card")), "第 1 幕只许出牌")
	check(not bool(m3._tut_allows("cash")), "第 1 幕不许收手")

	await m3._play_card_at(0)
	await process_frame
	check(int(m3.get("tut_step")) == 1, "打一张之后进第 2 幕：%d" % int(m3.get("tut_step")))
	check(c3.player.insurance > 0, "护盘给了保险：%d" % int(c3.player.insurance))
	check(c3.player.chips < int(c3.player.chips_per_turn), "打牌花掉了筹码：%d / %d" % [
		c3.player.chips, c3.player.chips_per_turn])

	await m3._play_card_at(0)
	await process_frame
	check(int(m3.get("tut_step")) == 2, "第二张之后进第 3 幕：%d" % int(m3.get("tut_step")))
	check(int(m3.get("tut_step")) == Tutorial.l2_count() - 1, "第 3 幕就是最后一幕")
	var bank3: int = Profile.bank
	m3._tut_skip()   # 最后一幕的按钮是「明白了」，等同读完而不是跳过
	await process_frame
	check(not bool(m3.get("tutorial")), "读完第二课 tutorial 关掉")
	check(Profile.bank == bank3 + 50, "第二课通关也给 50 金：%d -> %d" % [bank3, Profile.bank])
	m3.queue_free()
	await process_frame

	print("== 第三课：押 2 ==")
	Profile.tutorial_lesson = 3
	Profile.tutorial_request = true
	var m4: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(m4)
	await process_frame
	await process_frame
	check(int(m4.get("tut_lesson")) == 3, "第三课认得出来")
	var c4 = m4.get("combat")
	check(c4.player.hand.size() == 3, "手里三张牌：%d" % c4.player.hand.size())
	check(bool(m4._tut_allows("bet2")), "第 1 幕只许押 2")
	check(not bool(m4._tut_allows("bet1")), "第 1 幕不许押 1")
	check(not bool(m4._tut_allows("bet3")), "第 1 幕不许押 3")
	check(not bool(m4._tut_allows("cash")), "第 1 幕不许收手")

	m4.select_bet(2)
	await process_frame
	check(int(m4.get("selected_bet")) == 2, "押 2 生效：%d" % int(m4.get("selected_bet")))
	check(int(m4.get("tut_step")) == 1, "押 2 之后进第 2 幕：%d" % int(m4.get("tut_step")))

	await m4._play_card_at(0)
	await process_frame
	check(int(m4.get("tut_step")) == 2, "第一张之后进第 3 幕：%d" % int(m4.get("tut_step")))
	var mult4: float = float(c4.player.multiplier)
	check(mult4 >= 4.0, "押 2 一张压注就到 ×4：%.1f" % mult4)

	await m4._play_card_at(0)
	await process_frame
	check(int(m4.get("tut_step")) == 3, "加倍之后进第 4 幕：%d" % int(m4.get("tut_step")))
	check(float(c4.player.multiplier) > mult4,
		"加倍又抬了一截：%.1f -> %.1f" % [mult4, float(c4.player.multiplier)])

	await m4._on_end_turn_pressed()
	await process_frame
	check(int(m4.get("tut_step")) == 4, "收手之后进第 5 幕：%d" % int(m4.get("tut_step")))
	check(int(m4.get("_tut_dealer_dmg")) > 0,
		"庄家这一手的真实伤害被记下来了：%d" % int(m4.get("_tut_dealer_dmg")))

	await create_timer(4.6).timeout
	check(int(m4.get("tut_step")) == Tutorial.l3_count() - 1, "四秒后自动进最后一幕：%d" % int(m4.get("tut_step")))
	var bank4: int = Profile.bank
	m4._tut_skip()   # 最后一幕的按钮是「明白了」，等同读完
	await process_frame
	check(not bool(m4.get("tutorial")), "读完第三课 tutorial 关掉")
	check(Profile.bank == bank4 + 50, "第三课通关也给 50 金：%d -> %d" % [bank4, Profile.bank])
	m4.queue_free()
	await process_frame

	Profile.tutorial_lesson = 1

	Profile.disable_persistence()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_BAK))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_TMP))

	if fails == 0:
		print("\nALL PASS")
	else:
		print("\n%d FAILED" % fails)
	quit(0 if fails == 0 else 1)
