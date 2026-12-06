extends RefCounted
## 截图模式（`-- shotxxx`）的唯一实现：把游戏摆成某种状态、等 N 秒、存 `user://shot.png` 再退出。
##
## 从 `main.gd` 搬出来的 —— 这块 250 行只被 `_ready` 调一次，却跟战斗状态机挤在一个文件里。
## 约定：所有 main 的成员与方法一律走 `m.xxx`，本文件不持有任何状态。

const GameData = preload("res://scripts/game_data.gd")
const Profile = preload("res://scripts/profile.gd")
const Settings = preload("res://scripts/settings.gd")


static func run(m) -> void:
	await _capture(m)


static func _capture(m) -> void:
	await m.get_tree().process_frame
	# 鼠标默认停在窗口正中，换分辨率后会正好压在中间那张手牌上，截图就带上悬停效果了。
	# 截图统一把鼠标挪到左上角，保证每次抓到的都是「静止状态」。
	Input.warp_mouse(Vector2(2, 2))
	var args := OS.get_cmdline_user_args()
	# 教学局的截图不走「替玩家选档」这一步：_ready 已经在教学局里了，
	# 再调 _on_mode_picked 会把教学局清掉、改成普通场（新手档甚至直接落到选牌组）。
	var tut_shot := false
	for a in args:
		var s := str(a)
		if s.begins_with("shottutorial") or s == "shotarmor":
			tut_shot = true
	# 开局第一屏现在是难度档位：纯 shot 就截这一屏，
	# 其它截图场景都是「已经在打普通场」，所以先替玩家把档选掉。
	# 只有「纯 -- shot」（不带具体场景名）才截难度选择那一屏；
	# 其余场景都要先把档选掉，否则 starter_choices / run_deck 都是空的。
	if not (args.size() > 0 and str(args[0]) == "shot") and not tut_shot:
		m._on_mode_picked(Profile.mode)
	# 老玩家已有牌组时 _on_mode_picked 会跳过牌组三选一，这里补一个兜底，
	# 让所有「要进战斗」的截图都不至于拿着空牌组去开打。
	if m.run_deck.is_empty():
		m.run_deck = GameData.normalize_deck(GameData.STARTER_DECKS[0]["cards"])
	# 动画类截图必须先让界面真的渲染出来，否则抓到的是空白帧
	if ("shotplay" in args or "shotcash" in args or "shotdmg" in args
			or "shotdesc" in args or "shotdesc3" in args
			or "shotdealhover" in args or "shotbattle" in args or "shotwin" in args):
		await m.get_tree().create_timer(0.4).timeout
	# 动态卡面文案：同一手牌分别在押 1 / 押 3 两个档位下截图对比
	if "shotdesc" in args or "shotdesc3" in args:
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		m.combat.player.hand = [
			GameData.make_card("press", 2, ""),
			GameData.make_card("moat", 2, ""),
			GameData.make_card("burn", 1, ""),
			GameData.make_card("chain", 1, ""),
			GameData.make_card("thin", 3, ""),
		]
		m.selected_bet = 3 if "shotdesc3" in args else 1
		m._refresh_hand()
		m._shot_delay = 0.25
	elif "shotaug" in args:
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
	elif "shotaug2" in args:
		# 天赋竖卡验证：先把池子里除两张转行外全部标记为已用，
		# 再选牌组 —— show_augment_select 在 m._on_deck_selected 里同步弹出，
		# 顺序反了就来不及过滤，三选一里必然只剩 转行·穷途 / 转行·节奏
		m.used_augments = []
		for aid in GameData.augment_pool(Profile.mode):
			if aid != "to_poor" and aid != "to_tempo":
				m.used_augments.append(aid)
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
	elif "shotbattle" in args:
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
	elif "shotarmor" in args:
		# 三色条：金=本金 62、蓝=保险 18、红=庄家下一手；庄家条上的红=你这手的 6 倍率伤害
		m.combat.player.bankroll = 62
		m.combat.player.insurance = 18
		m.combat.dealer.insurance = 9
		m.combat.player.multiplier = 6.0
		m._refresh_ui()
		m._shot_delay = 0.65
	elif "shottutorial" in args:
		# _ready 已经进了教学局第 0 幕，等呼吸动画起势再拍
		m._shot_delay = 0.65
	elif "shottutorial3" in args:
		# 第三课：押 2 → 压注 → 加倍 → 收手，应停在「庄家回手」那一幕
		m.select_bet(2)
		await m.get_tree().create_timer(0.15).timeout
		await m._play_card_at(0)
		await m._play_card_at(0)
		await m.get_tree().create_timer(0.3).timeout
		m._on_end_turn_pressed()
		m._shot_delay = 0.6
	elif "shottutorialend" in args:
		# 验证结算页：教学局打赢之后弹「教学完成」
		m._tutorial_finish(true)
		m._shot_delay = 0.6
	elif "shotevent" in args:
		# 局内插曲覆盖层：塞三张战利品卡，直接摆「牌桌边的陌生人」（换钱那个）
		m.run_loot_cards = [
			GameData.make_card("press", 2, "lone"),
			GameData.make_card("guard", 1, ""),
			GameData.make_card("burn", 1, "risky"),
		]
		m.overlays.show_event(GameData.EVENTS[0], m.run_loot_cards, m._on_event_pick)
		m._shot_delay = 0.5
	elif "shotinfo" in args:
		# 排查画面清晰度：把真实的窗口 / 内容缩放参数打出来
		var _w: Window = m.get_window()
		print("WINDOW size=", _w.size,
			" content_scale_size=", _w.content_scale_size,
			" factor=", _w.content_scale_factor,
			" mode=", _w.content_scale_mode,
			" ui_scale=", Settings.ui_scale,
			" ui_base=", Settings.ui_base,
			" base=", Settings.base_for(_w.size.x, _w.size.y),
			" ui_factor=", Settings.ui_factor(),
			" screen=", DisplayServer.screen_get_size(),
			" screen_scale=", DisplayServer.screen_get_scale(),
			" final_transform=", _w.get_final_transform().get_scale())
		m._shot_delay = 0.3
	elif "shotpreview" in args:
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		m.selected_bet = 3
		m._refresh_bar()
		# 悬停第一张牌显示「打出去之后」的数值（梭哈这类随机天赋除外，见 main._show_preview）
		m._preview_forced = true
		m._update_preview_at(
			(m.hand_slots[0]["slot"] as Control).get_global_rect().get_center())
	elif "shotmany" in args:
		# 手牌很多时扇形要自动压紧，不能撑出屏幕
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		var ids: Array = GameData.CARDS.keys()
		var made: Array = []
		for k in 9:
			made.append(GameData.make_card(ids[k % ids.size()]))
		m.combat.player.hand = made
		m._preview_forced = true
		m._refresh_hand()
	elif "shothover" in args:
		# 手牌抬起：手动把第 2 张抽出来，鼠标位置取它的左上象限（能看到跟手倾斜）
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		await m.get_tree().create_timer(0.25).timeout
		m._preview_forced = true
		if m.hand_slots.size() > 1:
			var r: Rect2 = (m.hand_slots[1]["slot"] as Control).get_global_rect()
			m._set_hand_lift(1, r.position + Vector2(r.size.x * 0.22, r.size.y * 0.35))
			await m.get_tree().create_timer(0.45).timeout
	elif "shotloot" in args:
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		m._show_loot_select(true)
	elif "shotinst" in args:
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		# 手动塞几张带等级 / 词条的卡，看卡面上的 badge
		m.combat.player.hand = [
			GameData.make_card("double", 2, ""),
			GameData.make_card("press", 1, "lone"),
			GameData.make_card("moat", 3, "relay"),
		]
		m._refresh_ui()
	elif "shotover" in args:
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		m.run_loot = 88
		m.overlays.show_game_over()
	elif "shotextract" in args:
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		m.run_loot = 145
		Profile.bank = 180
		m.fight_index = 3
		m.overlays.show_extract()
	elif "shotcontinue" in args:
		# 撤离点按「继续 → 下一场」之后应该看到战斗，而不是还停在撤离点
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		m.run_loot = 73
		m.fight_index = 3
		m.overlays.show_extract()
		m._continue_run()
		m._shot_delay = 0.35
	elif "shotabandon" in args:
		# 局内齿轮 → 设置 → 返回主页 → 确认框
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		m.run_loot = 145
		m._open_settings_overlay()
		m._ask_abandon()
	elif "shotsettings" in args:
		# 局内设置覆盖层本身
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		m._open_settings_overlay()
	elif "shotdice" in args:
		# 骰子落定那一刻
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		m.selected_bet = 3
		m._refresh_bar()
		m._play_card_at(0)
		m._shot_delay = 1.62
	elif "shotastrolabe" in args or "shotukiyo" in args:
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		m._refresh_bar()
		m._shot_delay = 0.65
	elif "shotportraittip" in args:
		# 悬停敌人头像 → 显示这个人的底细
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		m._refresh_bar()
		m._on_portrait_hover(true)
		m._shot_delay = 0.40
	elif "shotrundeck" in args:
		# 「牌组」按钮打开的当局卡组覆盖层
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		m.run_loot = 47
		m.run_loot_cards = [GameData.make_card("press", 2, "")]
		m._refresh_bar()
		m._open_run_deck()
		m._shot_delay = 0.45
	elif "shotdealhover" in args:
		# 庄家手牌：牌背朝上，鼠标压在第 2 张上就翻过来
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		await m.get_tree().create_timer(0.55).timeout
		if m.dealer_slots.size() > 1:
			var slot: Control = m.dealer_slots[1]["slot"]
			Input.warp_mouse(slot.get_global_rect().get_center())
			# 无焦点窗口里 warp_mouse 不会产生鼠标事件，截图上就永远看不到翻面；
			# 这里直接把悬停状态推到位，等于替玩家把鼠标压上去。
			m._dealer_hover = 1
			m._flip_dealer(1, true)
		m._shot_delay = 0.55
	elif "shotwin" in args:
		# 打赢那一刻：把庄家血压到 1，押 3 打一张牌，抓「胜」字出现时的画面
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		await m.get_tree().create_timer(0.35).timeout
		m.combat.dealer.bankroll = 1
		m.combat.dealer.max_bankroll = 1
		m.select_bet(3)
		await m._play_card_at(0)
		# 倍率只是攒着，伤害要「收手」才真的打出去
		m._on_end_turn_pressed()
		m._shot_delay = 2.40
	elif "shotplay" in args:
		# 出牌飞行：抓到卡片飞在半路的画面
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		m.selected_bet = 3
		m._refresh_bar()
		m._play_card_at(0)
		m._shot_delay = 0.13
	elif "shotcash" in args:
		# 收手结算：倍率已经换算成伤害的那一下
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		_big_hand(m)
		m.selected_bet = 3
		m._play_card_at(0)
		await m.get_tree().create_timer(0.5).timeout
		m._on_end_turn_pressed()
		m._shot_delay = 0.30
	elif "shotwindup" in args:
		# 庄家回合前摇：收手演出刚结束、血还没掉的那 0.35 秒
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		m._on_end_turn_pressed()
		m._shot_delay = 0.95
	elif "shotdmg" in args:
		# 伤害落地：飘字 + 血条追赶
		if m.starter_choices.size() > 0:
			m._on_deck_selected(0)
		m._on_augment_clicked("iron_grip")
		_big_hand(m)
		m.selected_bet = 3
		m._play_card_at(0)
		await m.get_tree().create_timer(0.5).timeout
		m._on_end_turn_pressed()
		m._shot_delay = 0.80
	await m.get_tree().create_timer(m._shot_delay).timeout
	var img: Image = m.get_viewport().get_texture().get_image()
	img.save_png("user://shot.png")
	print("SHOT_SAVED:", ProjectSettings.globalize_path("user://shot.png"))
	m.get_tree().quit()


# 截图用：塞一手确定的牌，让收手演出的数字够大够好看
static func _big_hand(m) -> void:
	if m.combat == null:
		return
	m.combat.player.hand = [
		GameData.make_card("press"),
		GameData.make_card("press"),
		GameData.make_card("press"),
	]
	m.combat.player.chips = 3
	# 截图要的是确定性：押 3 有 35% 概率爆，抓十次有三次抓不到想看的画面
	m.combat.player.can_bust = false
	m._refresh_ui()


