extends SceneTree

# 新系统综合测试：
#   1. 多套预设卡组槽位（3 槽位切换与存档）
#   2. 词条重铸与词条转移
#   3. 生涯战绩 / 成就里程碑 / 卡背解锁与装备 / 每日打卡记录
#   4. 撤离点保险箱（寄回金币与战利品）
#   5. 战利品上桌换牌 & 地下黑市（回血/+筹码/临时升星/烧牌）
#   6. 暗注桌分支（敌人加厚与伤害加成）

const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")
const Settings = preload("res://scripts/settings.gd")
const Pad = preload("res://scripts/pad.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _init() -> void:
	Profile.disable_persistence()
	Settings.lock_disk()
	Pad.register()
	Profile.reset()

	print("== 1. 预设卡组槽位 ==")
	var c1 := GameData.make_card("press", 1, "")
	var c2 := GameData.make_card("guard", 1, "lone")
	Profile.collection = [c1, c2]
	Profile.active_deck = [c1]
	Profile.sync_active_slot()
	check(Profile.switch_deck_slot(1), "切换到槽位 2")
	check(Profile.active_deck.is_empty(), "槽位 2 初始为空")
	Profile.active_deck = [c2]
	Profile.sync_active_slot()
	check(Profile.switch_deck_slot(0), "切回槽位 1")
	check(Profile.active_deck.size() == 1 and GameData.card_uid(Profile.active_deck[0]) == GameData.card_uid(c1),
		"槽位 1 保留了原来的卡")

	print("== 2. 词条重铸与转移 ==")
	Profile.bank = 500
	var cost := GameData.reforge_cost(c2)
	var updated := Profile.reforge_card_affix(GameData.card_uid(c2))
	check(not updated.is_empty() and GameData.card_affix(updated) != "lone" and GameData.card_affix(updated) != "",
		"重铸词条成功且换成了新词条（%s）" % GameData.card_affix(updated))
	check(Profile.bank == 500 - cost, "重铸扣除 %d 金" % cost)
	var aff := GameData.card_affix(updated)
	check(Profile.transfer_card_affix(GameData.card_uid(c2), GameData.card_uid(c1)), "词条转移成功")
	check(GameData.card_affix(c1) == aff and GameData.card_affix(c2) == "", "目标卡获得词条、源卡清空")

	print("== 3. 战绩 / 成就 / 卡背 / 每日打卡 ==")
	Profile.reset()
	Profile.bank = 5200
	Profile.streak = 3
	Profile.record_fight_win("dealer_1", 22.5)
	Profile.record_bust()
	Profile.record_card_play("press")
	Profile.record_daily("2026-12-07", true, 2, 300)
	var new_a := Profile.record_run_end(true, 4, 300)
	check(Profile.achievements.size() >= 5 and new_a.size() >= 1, "累计解锁多个里程碑（共 %d 个）" % Profile.achievements.size())
	check(Profile.achievements.has("streak_3") and Profile.achievements.has("rich_5000") and Profile.achievements.has("mult_20"),
		"streak_3 / rich_5000 / mult_20 均已解锁")
	check(Profile.equip_back("jade_dragon") and Profile.equipped_back == "jade_dragon", "可以装备解锁的皇家翡翠卡背")
	check(not Profile.equip_back("star_compass"), "未解锁的卡背无法装备")
	check(Profile.daily_history.has("2026-12-07") and bool(Profile.daily_history["2026-12-07"]["won"]),
		"每日挑战打卡记录已写入")

	print("== 4~6. 保险箱 / 黑市 / 换牌 / 暗注桌 ==")
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 3:
		await process_frame
	main._on_mode_picked("normal")
	await process_frame
	if main.starter_choices.size() > 0:
		main._on_deck_selected(0)
	main._on_augment_clicked("iron_grip")
	await process_frame

	# 保险箱寄回金币 & 战利品
	Profile.bank = 100
	main.run_loot = 400
	main.safebox_gold_used = false
	var lc := GameData.make_card("double", 2, "lone")
	main.run_loot_cards = [lc]
	check(main.safebox_send_half_gold(), "保险箱寄回一半金币")
	check(main.run_loot == 200 and Profile.bank == 250, "寄回 200 金扣 50 手续费，银行 +150（%d）" % Profile.bank)
	var fee_c := GameData.safebox_card_fee(lc)
	var coll_before := Profile.collection.size()
	check(main.safebox_send_card(0), "保险箱寄回战利品卡")
	check(main.run_loot_cards.is_empty() and Profile.collection.size() == coll_before + 1, "战利品卡直接存入收藏")
	check(main.run_loot == 200 - fee_c, "扣除战利品寄回手续费")

	# 战利品上桌 & 黑市
	main.run_loot = 800
	main.run_hp = 100
	main.run_hp_max = 200
	var lc2 := GameData.make_card("bulwark", 2, "")
	main.run_loot_cards = [lc2]
	check(main.swap_loot_into_deck(0, 0), "战利品替换本局牌组第 1 张")
	check(GameData.card_id(main.run_deck[0]) == "bulwark" and main.run_loot_cards.is_empty(), "本局牌组已替换")

	check(main.blackmarket_heal() and main.run_hp == 140, "黑市回血 +40")
	check(not main.blackmarket_heal(), "同一撤离点黑市急救限购 1 次")
	check(main.blackmarket_chips() and main.next_bonus_chips == 2, "黑市买下场 +2 筹码")
	var lv_before := GameData.card_lv(main.run_deck[1])
	check(main.blackmarket_upgrade(1) and GameData.card_lv(main.run_deck[1]) == lv_before + 1, "黑市临时升星")
	var sz_before: int = main.run_deck.size()
	check(main.blackmarket_burn(2) and main.run_deck.size() == sz_before - 1, "黑市烧牌 -1 张")
	check(not main.blackmarket_burn(2), "整局黑市烧牌限 1 次")

	# 暗注桌
	var base_opp: Dictionary = main.stage_fights[main.fight_index]
	var base_hp := int(base_opp["bankroll"])
	main._continue_dark_run()
	check(main.cur_dark_table, "暗注桌标志生效")
	check(main.combat.dealer.max_bankroll == int(round(float(base_hp) * 1.2)), "暗注桌敌人本金 +20%")

	main.queue_free()
	await process_frame

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: ", fails)
	quit(1 if fails > 0 else 0)
