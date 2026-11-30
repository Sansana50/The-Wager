extends SceneTree

# 续跑存档点的自检：一局进行中的状态能原样存下来、读回来，撤离/全灭后清干净。
#   godot --headless --path . --script res://tests/test_run_save.gd
#
# 会真的写盘，但写在 user://test_runsave/ 里 —— 玩家真实存档一个字都不碰。

const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")

const TEST_DIR := "user://test_runsave/"

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _sample_run() -> Dictionary:
	var deck: Array = []
	for id in ["press", "press", "guard"]:
		deck.append(GameData.make_card(id, 1, ""))
	var loot: Array = [GameData.make_card("double", 2, "tight")]
	var fights: Array = [{
		"name": "新手庄家", "tier": 1, "bankroll": 55,
		"deck": GameData.STANDARD_DECK, "can_bust": false,
		"bet": 1, "rule": "", "desc": "测试用",
	}]
	return {
		"mode": GameData.MODE_ROOKIE,
		"deck": deck,
		"hp": 66,
		"loot": 123,
		"loot_cards": loot,
		"augments": ["iron_grip", "vault"],
		"stage": 2,
		"fights": fights,
		"fight": 3,
		"ace": true,
		"continues": 1,
	}


func _init() -> void:
	Profile.persist = true
	Profile.use_save_dir(TEST_DIR)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEST_DIR))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_BAK))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_TMP))

	print("—— 空档：没有存档点时 has_run() 为 false")
	Profile.run = {}
	check(not Profile.has_run(), "初始没有续跑点")

	print("—— 写点 → 清内存 → 读回")
	var made := _sample_run()
	Profile.run = made
	Profile.save_now()
	check(FileAccess.file_exists(Profile.SAVE_PATH), "存档点写进了 profile.json")

	Profile.run = {}
	Profile.load_now()
	check(Profile.has_run(), "读回后有续跑点")
	var r: Dictionary = Profile.run
	check(str(r.get("mode", "")) == GameData.MODE_ROOKIE, "难度档位回来了")
	check(int(r.get("hp", 0)) == 66, "本金回来了")
	check(int(r.get("loot", 0)) == 123, "桌上金币回来了")
	check(int(r.get("stage", -1)) == 2, "阶段回来了")
	check(int(r.get("fight", -1)) == 3, "场次回来了")
	check(bool(r.get("ace", false)), "彩蛋已拿标记回来了")
	check(int(r.get("continues", 0)) == 1, "续打次数回来了")
	var aug: Array = r.get("augments", [])
	check(aug == ["iron_grip", "vault"], "天赋列表回来了")
	var fights: Array = r.get("fights", [])
	check(fights.size() == 1 and str(fights[0].get("name", "")) == "新手庄家",
		"本阶段的对手名单回来了（不会重抽）")
	var deck: Array = Profile._cards_from(r.get("deck", []))
	check(deck.size() == 3, "牌组 3 张回来了")
	check(str(GameData.card_id(deck[0])) == "press", "牌组第一张是 press")
	check(int(deck[0].get("uid", 0)) > 0, "uid 保留（牌组和收藏能对上）")
	var loot_cards: Array = Profile._cards_from(r.get("loot_cards", []))
	check(loot_cards.size() == 1, "战利品卡回来了")
	check(int(GameData.card_lv(loot_cards[0])) == 2, "战利品卡的等级回来了")
	check(str(GameData.card_affix(loot_cards[0])) == "tight", "战利品卡的词条回来了")

	print("—— clear_run：清点并落盘")
	Profile.clear_run()
	check(not Profile.has_run(), "内存里清空了")
	Profile.run = {}
	Profile.load_now()
	check(not Profile.has_run(), "重新读盘后也没有续跑点（确实写进盘了）")

	print("—— 坏数据：run 不是字典 → 当没有，不炸")
	Profile.run = {}
	Profile.save_now()
	var f := FileAccess.open(Profile.SAVE_PATH, FileAccess.WRITE)
	var raw: String = f.get_as_text()
	f.close()
	var d: Variant = JSON.parse_string(raw)
	if typeof(d) == TYPE_DICTIONARY:
		var dd: Dictionary = d
		dd["run"] = "这不是字典"
		var f2 := FileAccess.open(Profile.SAVE_PATH, FileAccess.WRITE)
		f2.store_string(JSON.stringify(dd))
		f2.close()
	Profile.load_now()
	check(not Profile.has_run(), "run 字段类型不对时当作没有续跑点")

	print("—— 默认值：新玩家没有续跑点")
	check(Profile.run.is_empty(), "run 默认为空字典")

	Profile.disable_persistence()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_BAK))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_TMP))

	if fails == 0:
		print("  ALL PASS  run-save")
	else:
		print("  FAILED %d" % fails)
	quit(0 if fails == 0 else 1)
