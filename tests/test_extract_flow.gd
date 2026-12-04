extends SceneTree

# 撤离点「继续」回归测试。
#
# 曾经的 bug：同一阶段内点「继续 → 下一场」看起来没反应。
# 实际上战斗已经开始了，但 _start_battle() 没有收掉遮罩层，
# 撤离点那一层还盖在上面，玩家看到的还是老画面。
#
#   godot --headless --path . --script res://tests/test_extract_flow.gd

var fails := 0
var main = null

const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")
const Settings = preload("res://scripts/settings.gd")


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _init() -> void:
	Profile.disable_persistence()
	Settings.lock_disk()
	var scene: PackedScene = load("res://main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	await self.process_frame
	await self.process_frame

	# 开局的第 1 屏是难度档位；进普通场（= 现状）才和以前的流程一样
	main._on_mode_picked("normal")
	await self.process_frame

	if main.starter_choices.size() > 0:
		main._on_deck_selected(0)
	main._on_augment_clicked("iron_grip")
	await self.process_frame
	await self.process_frame

	if main.combat == null:
		print("FAIL 没能进入战斗")
		quit(1)
		return

	print("== 情形①：同一阶段内「继续 → 下一场」==")
	main.fight_index = 3
	check(not main.overlay.visible, "开打时没有遮罩")
	main.overlays.show_extract()
	check(main.overlay.visible, "撤离点盖了上来")
	check(main.run_loot == 0 or true, "（撤离点上显示的本局金币 %d）" % main.run_loot)
	main._continue_run()
	check(not main.overlay.visible, "点继续之后遮罩收掉了")
	check(main.overlay_box.get_child_count() == 0, "遮罩内容清干净了")
	check(main.combat != null and main.combat.round_index == 1, "新的一场真的开打了")
	check(main.combat.player.bankroll > 0, "新战斗的本金是满的（%d）" % main.combat.player.bankroll)

	print("== 情形②：进新阶段先选海克斯 ==")
	main.fight_index = main.stage_fights.size()
	main.used_augments = []
	main.overlays.show_extract()
	check(main.overlay.visible, "撤离点盖了上来")
	main._continue_run()
	check(main.overlay.visible, "这时遮罩应该还在 —— 要先选海克斯")
	check(main.overlay_box.get_child_count() > 0, "海克斯界面有内容（%d 个控件）" % main.overlay_box.get_child_count())
	main._on_augment_clicked("iron_grip")
	check(not main.overlay.visible, "选完海克斯之后遮罩收掉")
	check(main.stage_index == 1, "阶段推进到第 2 阶段（实际 %d）" % main.stage_index)
	check(main.fight_index == 0, "新阶段从第 1 场开始（实际 %d）" % main.fight_index)
	check(main.combat != null, "新战斗已建立")

	print("== 情形③：撤离（离场）也要正常 ==")
	main.run_loot = 123
	var bank_before: int = Profile.bank
	main.overlays.show_extract()
	main._do_extract()
	check(Profile.bank == bank_before + 123, "离场把钱存进银行（%d → %d）" % [bank_before, Profile.bank])
	check(main.run_loot == 0, "桌上的钱清零")
	check(main.overlay.visible, "离场后显示结算画面")
	check(main.overlay_box.get_child_count() > 0, "结算画面有内容")

	print("== 情形④：新手场输了不丢牌组，普通场会丢 ==")
	# 预先对齐 settings.default_mode，免得这几行去写玩家真实的 settings.cfg
	Settings.default_mode = "rookie"
	var deck := GameData.normalize_deck(GameData.PLAYER_STARTING_DECK)

	Profile.collection = deck.duplicate()
	Profile.active_deck = deck.duplicate()
	main._on_mode_picked("rookie")
	main._on_combat_lost()
	check(Profile.active_deck.size() == 9,
		"新手场破产后牌组还在（%d 张）" % Profile.active_deck.size())
	check(not GameData.mode_loses_deck(Profile.mode), "这时档位确实是新手场")

	Profile.collection = deck.duplicate()
	Profile.active_deck = deck.duplicate()
	Settings.default_mode = "normal"
	main._on_mode_picked("normal")
	main._on_combat_lost()
	check(Profile.active_deck.is_empty(), "普通场破产后牌组没了（这就是赌注）")

	print("== 情形⑤：返水让撤离金币 +50% ==")
	main.run_augments = ["cashback"]
	main.run_loot = 100
	var bank_pre: int = Profile.bank
	main.overlays.show_extract()
	main._do_extract()
	check(Profile.bank == bank_pre + 150, "100 → 150（%d → %d）" % [bank_pre, Profile.bank])

	print("== 情形⑥：保单让破产不丢牌组 ==")
	main.run_augments = ["policy"]
	Profile.collection = deck.duplicate()
	Profile.active_deck = deck.duplicate()
	var pawn_before: int = Profile.pawn.size()
	Settings.default_mode = "normal"
	main._on_mode_picked("normal")
	main._on_combat_lost()
	check(Profile.active_deck.size() == 9,
		"普通场带保单破产，牌组还在（%d 张）" % Profile.active_deck.size())
	check(Profile.pawn.size() == pawn_before,
		"也没进当铺（%d → %d）" % [pawn_before, Profile.pawn.size()])

	main.run_augments = []
	print("== 情形⑦：演出期间日志不能提前出现 ==")
	main.log_box.clear()
	main.log_ui.set_hold(true)
	main.log_ui.message("秘密消息")
	# RichTextLabel 的 text 属性不会跟 append_text 同步，要用 get_parsed_text()
	check(not ("秘密消息" in main.log_box.get_parsed_text()), "骰子还在转的时候日志被压住")
	main.log_ui.set_hold(false)
	main.log_ui.flush()
	check("秘密消息" in main.log_box.get_parsed_text(), "演出结束后才放出来")

	print("== 情形⑧：放弃本局 = 撤离失败 ==")
	Settings.default_mode = "normal"
	main._on_mode_picked("normal")
	Profile.collection = deck.duplicate()
	Profile.active_deck = deck.duplicate()
	Profile.pawn = []
	main.run_augments = []
	main.run_loot = 300
	main.run_loot_cards = [GameData.make_card("press", 1, "")]
	main._settle_abandon()
	check(main.run_loot == 0, "桌上的钱清零")
	check(main.run_loot_cards.is_empty(), "战利品清零")
	check(Profile.pawn.size() == 9, "普通场放弃 → 牌组进当铺（%d 张）" % Profile.pawn.size())

	print("== 情形⑨：带「保单」放弃不丢牌组 ==")
	Profile.collection = deck.duplicate()
	Profile.active_deck = deck.duplicate()
	Profile.pawn = []
	main.run_augments = ["policy"]
	var pawn_n := Profile.pawn.size()
	main._settle_abandon()
	check(Profile.active_deck.size() == 9, "牌组还在（%d 张）" % Profile.active_deck.size())
	check(Profile.pawn.size() == pawn_n, "当铺没有多出东西")

	main.run_augments = []
	print("== 情形⑩：街机得分 ==")
	check(GameData.run_score(100, 0, 0) == 100, "阶段 0 金币 ×1.0")
	check(GameData.run_score(100, 2, 0) == 200, "阶段 2 金币 ×2.0（越深越值钱）")
	check(GameData.run_score(100, 0, 1) == 100 + GameData.SCORE_STREAK_BONUS,
		"连胜 1 加 %d 分" % GameData.SCORE_STREAK_BONUS)
	check(GameData.run_score(0, 2, 3) == 3 * GameData.SCORE_STREAK_BONUS,
		"没带钱撤离也拿连胜分")

	print("== 情形⑪：撤离写最高分、连胜 +1 ==")
	Profile.best_score = 0
	Profile.streak = 0
	Profile.bank = 500
	main.run_augments = []
	main.stage_index = 1
	main.run_loot = 200
	main.overlays.show_extract()
	main._do_extract()
	check(Profile.best_score == GameData.run_score(200, 1, 0),
		"撤离得分写进最高分（%d）" % Profile.best_score)
	check(Profile.streak == 1, "连胜变 1")
	var best_before: int = Profile.best_score
	main.run_augments = []
	main.stage_index = 0
	main.run_loot = 50
	# 先摆一个高得不可能被超过的最高分，验证「低分局不覆盖」
	Profile.best_score = 999999
	main.overlays.show_extract()
	main._do_extract()
	check(Profile.streak == 2, "连胜变 2")
	check(Profile.best_score == 999999, "低分局不覆盖最高分（仍是 %d）" % Profile.best_score)
	Profile.best_score = best_before

	print("== 情形⑫：破产把连胜打回 0 ==")
	main.run_augments = []
	main._on_combat_lost()
	check(Profile.streak == 0, "破产后连胜归零")

	print("== 情形⑬：街机式一键再来 ==")
	Profile.bank = 9999
	Profile.active_deck = deck.duplicate()
	Profile.collection = deck.duplicate()
	Settings.default_mode = "normal"
	main.overlays.show_game_over()
	check(main.overlay.visible, "破产面板在")
	main._restart_same_mode()
	await self.process_frame
	await self.process_frame
	check(main.run_deck.size() == 9, "一键再来直接配好了牌组（跳过选牌组）")
	# 天赋仍是玩家选择的一部分，所以这里应该停在天赋三选一，
	# 但绝不能退回到「今天坐哪一桌」
	check(main.combat != null or main.overlay.visible,
		"没有卡在空白状态（combat 或天赋面板二选一）")
	check(main.stage_index == 0 and main.fight_index == 0, "是全新的一局（阶段 0 场次 0）")

	print("== 情形⑭：阶段无尽 —— 第 3 阶段之后还能「继续」 ==")
	Settings.default_mode = "normal"
	Profile.bank = 9999
	Profile.active_deck = deck.duplicate()
	Profile.collection = deck.duplicate()
	main.run_augments = []
	# 直接把局内状态摆到「阶段 6 打完」：以前这里会被强制结算
	main.stage_index = 5
	main.fight_index = main.stage_fights.size()
	main.used_augments = []
	for id in GameData.AUGMENTS:
		main.used_augments.append(str(id))
	main.overlays.show_extract()
	main._continue_run()
	await self.process_frame
	await self.process_frame
	check(main.stage_index == 6, "第 6 阶段之后的「继续」推进到第 7 阶段（实际第 %d）" %
		(main.stage_index + 1))
	check(main.combat != null, "并且真的开了下一场（不是被踢去结算）")

	main.run_augments = []
	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: ", fails)
	quit(1 if fails > 0 else 0)
