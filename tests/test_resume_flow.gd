extends SceneTree

# 续跑接线：菜单该出现的按钮出现了，main 的启动分支真的走了恢复而不是开新局。
#   godot --headless --path . --script res://tests/test_resume_flow.gd
#
# 写入沙箱 user://test_resume_flow/，玩家真实存档不碰。

const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")
const Settings = preload("res://scripts/settings.gd")

const TEST_DIR := "user://test_resume_flow/"

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _find_button(node: Node, text: String) -> Button:
	if node is Button and str((node as Button).text) == text:
		return node as Button
	for child in node.get_children():
		var got := _find_button(child, text)
		if got != null:
			return got
	return null


func _sample_run() -> Dictionary:
	var deck: Array = []
	for i in 3:
		deck.append(GameData.make_card("press", 1, ""))
		deck.append(GameData.make_card("guard", 1, ""))
		deck.append(GameData.make_card("point", 1, ""))
	var fights: Array = []
	for name in ["新手庄家", "小鬼", "老千", "铁算盘", "收税人", "抽水机"]:
		fights.append({
			"name": name, "tier": 1, "bankroll": 55,
			"deck": GameData.STANDARD_DECK, "can_bust": false,
			"bet": 1, "rule": "", "desc": "测试用",
		})
	return {
		"mode": GameData.MODE_NORMAL,
		"deck": deck, "hp": 66, "loot": 123, "loot_cards": [],
		"augments": [], "stage": 1, "fights": fights, "fight": 2,
		"ace": false, "continues": 0,
	}


func _initialize() -> void:
	Settings.lock_disk()
	Profile.persist = true
	Profile.use_save_dir(TEST_DIR)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEST_DIR))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_PATH))
	_run()


func _run() -> void:
	print("== 没有存档点：主页不该出现「继续上一局」 ==")
	Profile.run = {}
	Profile.save_now()
	var menu1: Node = (load("res://menu.tscn") as PackedScene).instantiate()
	root.add_child(menu1)
	await process_frame
	await process_frame
	check(_find_button(menu1, "继 续 上 一 局") == null, "空档时没有继续按钮")
	check(_find_button(menu1, "开 始 游 戏") != null, "开始游戏按钮还在")
	menu1.queue_free()
	await process_frame

	print("== 有存档点：主页出现「继续上一局」，提示里有进度 ==")
	Profile.run = _sample_run()
	Profile.save_now()
	var menu2: Node = (load("res://menu.tscn") as PackedScene).instantiate()
	root.add_child(menu2)
	await process_frame
	await process_frame
	var btn := _find_button(menu2, "继 续 上 一 局")
	check(btn != null, "有存档点时出现继续按钮")
	if btn != null:
		var tip := str(btn.tooltip_text)
		check("第 2 阶段" in tip, "提示里的阶段是 第 2 阶段（stage 1 + 1）：%s" % tip)
		check("第 3 场" in tip, "提示里的场次是 第 3 场（fight 2 + 1）：%s" % tip)
		check("本金 66" in tip, "提示里的本金是 66：%s" % tip)
	menu2.queue_free()
	await process_frame

	print("== main 的启动分支：resume_request 时恢复存档而不是开新局 ==")
	Profile.run = _sample_run()
	Profile.save_now()
	Profile.resume_request = true
	Profile.tutorial_request = false
	var main1: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main1)
	await process_frame
	await process_frame
	check(Profile.resume_request == false, "resume_request 用掉了（不会二次触发）")
	check(int(main1.get("fight_index")) == 2, "场次回到 2：%d" % int(main1.get("fight_index")))
	check(int(main1.get("run_hp")) == 66, "本金回到 66：%d" % int(main1.get("run_hp")))
	check(int(main1.get("run_loot")) == 123, "桌上金币回到 123：%d" % int(main1.get("run_loot")))
	check(int(main1.get("stage_index")) == 1, "阶段回到 1：%d" % int(main1.get("stage_index")))
	var fights: Array = main1.get("stage_fights")
	check(fights.size() == 6, "对手名单从存档来（6 个）：%d" % fights.size())
	if fights.size() == 6:
		check(str(fights[0].get("name", "")) == "新手庄家", "名单第一个还是存档里的新手庄家（没重抽）")
	check(int(main1.get("run_deck").size()) == 9, "牌组 9 张都在")
	check(main1.get("combat") != null, "已经进入战斗")
	main1.queue_free()
	await process_frame

	print("== 没有 resume_request：走开新局，旧存档点被作废 ==")
	Profile.run = _sample_run()
	Profile.save_now()
	Profile.resume_request = false
	Profile.tutorial_request = false
	var main2: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main2)
	await process_frame
	await process_frame
	check(int(main2.get("stage_index")) == 0, "新局从第 0 阶段开始：%d" % int(main2.get("stage_index")))
	check(int(main2.get("fight_index")) == 0, "新局从第 0 场开始：%d" % int(main2.get("fight_index")))
	check(not Profile.has_run(), "开新局后旧存档点作废（还没选难度，战斗未开始）")
	main2.queue_free()
	await process_frame

	Profile.disable_persistence()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_BAK))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_TMP))

	if fails == 0:
		print("\nALL PASS")
	else:
		print("\n%d FAILED" % fails)
	quit(0 if fails == 0 else 1)
