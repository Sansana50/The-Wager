extends SceneTree

# 用户 2026-11-27 报的四个 bug 的回归测试。
#   godot --headless --path . --script res://tests/test_bugfix.gd
#
# bug1 秒杀敌人后，下一个敌人的血条被上一场残留的「掉到 0」补间拉走
#      → 根因是直接对齐时没杀旧补间，测 juice.stop_bar_tween
# bug2 护城河的保险留不到下回合（感知问题）
#      → 测「保险真的保留」+「保留/吸收都有播报」
# bug3 切场景爆闪白 → project.godot 的 default_clear_color（配置项，测不到渲染，见 README）
# bug4 GPU 占用高 → project.godot 的 max_fps/vsync（同上）

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")
const Juice = preload("res://scripts/juice.gd")
const Profile = preload("res://scripts/profile.gd")

var fails := 0
var _msgs: Array = []


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _initialize() -> void:
	_test_stop_bar_tween()
	_test_moat_keeps_insurance()
	_test_damage_message()
	_test_fly_card_desc()
	await _test_run_rules()
	print("")
	if fails == 0:
		print("ALL PASS")
		quit(0)
	else:
		print("FAILS: ", fails)
		quit(1)


# ------------------------------------------------------------
#  bug1：血条补间能被打断
# ------------------------------------------------------------
func _test_stop_bar_tween() -> void:
	print("== bug1 血条补间 ==")
	var host := Control.new()
	root.add_child(host)
	var ju: Node = Juice.new()
	host.add_child(ju)
	ju.setup(host)

	var bar := ProgressBar.new()
	bar.max_value = 100
	bar.value = 100
	host.add_child(bar)

	ju.catch_up_bar(bar, 0.0, 0.0, 5.0)
	var key: int = bar.get_instance_id()
	check(ju._bar_tweens.has(key), "追赶补间已登记")

	var tw: Tween = ju._bar_tweens[key]
	ju.stop_bar_tween(bar)
	check(not tw.is_valid(), "旧补间被掐断（不会再把血条拉走）")
	check(not ju._bar_tweens.has(key), "登记被清掉")

	# 直接对齐之后再设值，值不会被旧补间改回去
	bar.value = 26.0
	check(is_equal_approx(bar.value, 26.0), "对齐赋值生效")


# ------------------------------------------------------------
#  bug2：护城河的保险留到下回合
# ------------------------------------------------------------
func _test_moat_keeps_insurance() -> void:
	print("== bug2 护城河留保险 ==")
	var c: RefCounted = Combat.new()
	c.setup(GameData.PLAYER_STARTING_DECK.duplicate(), GameData.PLAYER_START_BANKROLL,
		GameData.OPPONENTS[0], [])
	_msgs = []
	c.message.connect(func(t: String): _msgs.append(t))

	# 让庄家这一回合打不出伤害，才能精确验证「整笔保险都留下」
	c.dealer.hand.clear()
	c.dealer.draw_pile.clear()
	c.dealer.chips = 0

	var moat: Dictionary = GameData.make_card("moat", 1, "")
	c._apply_card_effects(c.player, moat, 3)
	check(c.player.insurance == 15, "押 3 打护城河 Lv1 → 15 点保险（实际 %d）" % c.player.insurance)
	check(c.player.insurance_keep, "置上「留到下回合」的标记")

	c.end_player_turn()
	# 庄家这一回合顶多打到 1 点（他用剩下的筹码收手），保险基本整笔留下
	var kept: int = c.player.insurance
	check(kept >= 14, "保险几乎整笔留到下一回合（剩 %d 点）" % kept)
	check(not c.player.insurance_keep, "标记已被消费（只留一回合）")
	check(_has_msg("护城河：%d 点保险留到了这一回合" % kept),
		"播报的数字和实际剩余一致（%d）" % kept)

	# 再走一回合：这次没有护城河，保险该清零
	c.end_player_turn()
	check(c.player.insurance == 0, "下一个回合保险正常清零（实际 %d）" % c.player.insurance)


# ------------------------------------------------------------
#  bug2 续：保险吸收多少必须说清楚
# ------------------------------------------------------------
func _test_damage_message() -> void:
	print("== bug2 伤害播报 ==")
	var c: RefCounted = Combat.new()
	c.setup(GameData.PLAYER_STARTING_DECK.duplicate(), GameData.PLAYER_START_BANKROLL,
		GameData.OPPONENTS[0], [])
	_msgs = []
	c.message.connect(func(t: String): _msgs.append(t))

	c.player.insurance = 20
	c._deal_damage(c.player, 13)
	check(_has_msg("保险挡下了全部 13 点伤害"), "全挡住时说清楚了（%s）" % _last_msg())

	c.player.insurance = 5
	c._deal_damage(c.player, 13)
	check(_has_msg("保险挡下 5 点，实际受到 8 点伤害"), "挡一部分时说清楚了（%s）" % _last_msg())

	c.player.insurance = 0
	c._deal_damage(c.player, 13)
	check(_has_msg("受到 13 点伤害"), "没保险时是老文案（%s）" % _last_msg())


func _has_msg(part: String) -> bool:
	for m in _msgs:
		if part in str(m):
			return true
	return false


func _last_msg() -> String:
	if _msgs.is_empty():
		return "（无）"
	return str(_msgs[_msgs.size() - 1])

# 追加：出牌瞬间飞出去的幽灵卡，描述必须和手牌一致（否则牌一飞文字就变回公式）
func _test_fly_card_desc() -> void:
	var CardViewScript = load("res://scripts/card_view.gd")
	var host := Control.new()
	root.add_child(host)
	var juice := Juice.new()
	juice.setup(host)
	var cv = CardViewScript.new(host)
	var card: Dictionary = GameData.make_card("press", 1, "")
	var dynamic_text: String = GameData.desc_at_bet(card, 3)
	juice.fly_card(card, cv, Vector2(200, 200), Vector2(200, 200), dynamic_text)
	var ghost: Control = null
	for kid in juice.layer.get_children():
		if kid is Control:
			ghost = kid
	check(ghost != null, "fly_card 生成了幽灵卡")
	if ghost != null:
		var texts: Array = []
		_collect_labels(ghost, texts)
		var joined := " ".join(texts)
		# 卡面统一不带句尾「。」（card_view 里剥掉的，避免句号被换行单独甩到下一行），
		# 这里比对也要跟着剥，否则锁的是标点而不是「用的哪套文案」。
		var expect: String = dynamic_text.replace("\n", " ")
		if expect.ends_with("。"):
			expect = expect.substr(0, expect.length() - 1)
		check(joined.find(expect) >= 0,
			"幽灵卡用的是动态文案（%s）" % expect)
		check(joined.find("倍率按押注涨") < 0, "幽灵卡没有退回公式文案")
	host.queue_free()


func _collect_labels(n: Node, out: Array) -> void:
	if n is Label and n.text.strip_edges() != "":
		out.append(n.text.replace("\n", " "))
	for c in n.get_children():
		_collect_labels(c, out)


# ------------------------------------------------------------
#  用户 2026-11-27 第二批：入场费 / 血量跨场 / 战利品 / 牌组校验
# ------------------------------------------------------------
func _test_run_rules() -> void:
	print("== 第二批：上桌规则 ==")
	Profile.disable_persistence()
	Profile.bank = 500
	Profile.mode = GameData.MODE_NORMAL
	Profile.collection = []
	Profile.active_deck = []

	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await self.process_frame
	await self.process_frame

	# 入场费：钱不够就上不了这张桌子（以前是「把剩下的花光也算你入场」）
	check(main._can_afford_mode("normal"), "银行 500 → 普通场进得去")
	Profile.bank = 50
	check(not main._can_afford_mode("normal"), "银行 50 → 普通场进不去")
	check(not main._can_afford_mode("hard"), "银行 50 → 困难场进不去")
	check(main._can_afford_mode("rookie"), "新手场永远免费（永远还有地方可去）")

	# 扣费是真的扣
	Profile.bank = 500
	Profile.mode = GameData.MODE_NORMAL
	main._pay_entry_fee()
	check(Profile.bank == 400, "普通场入场费 100 真扣了（500 → %d）" % Profile.bank)

	# 血量跨场保留：赢一场按档位回血，只有进新阶段才回满
	main.run_deck = GameData.normalize_deck(GameData.STARTER_DECKS[0]["cards"])
	main.stage_index = 0
	main.fight_index = 0
	main.stage_fights = GameData.pick_stage(0, Profile.mode)
	main.run_hp_max = GameData.mode_hp(Profile.mode)
	main.run_hp = main.run_hp_max
	main._start_battle()
	check(main.run_hp == GameData.mode_hp(Profile.mode),
		"新的一局第一场满血（%d）" % main.run_hp)
	check(main.combat.player.bankroll == GameData.mode_hp(Profile.mode), "第一场开局本金 = 满血")

	main.combat.player.bankroll = 63
	main._on_combat_won()
	check(main.run_hp == 63, "没有战后回血（63 → %d）" % main.run_hp)
	check(main.combat.player.bankroll == 63, "下一场开局本金 = 63（await 之前看到的是旧值）")

	# 同阶段再开一场：当前血量带着走，但**血量上限必须还是该难度的上限**（曾经把上限也跟着设成当前血量）
	main.fight_index = 1
	main.run_hp = 87
	main._start_battle()
	check(main.combat.player.bankroll == 87, "同阶段下一场：当前本金仍是 87")
	check(main.combat.player.max_bankroll == GameData.mode_hp(Profile.mode),
			"同阶段下一场：血量上限还是 %d（不是 %d）" % [GameData.mode_hp(Profile.mode), main.combat.player.max_bankroll])

	main.fight_index = main.stage_fights.size()   # 这一段打完了 → 下一场就是新阶段
	main.run_hp = 41
	main._start_battle()
	check(main.run_hp == GameData.mode_hp(Profile.mode), "进新阶段才回满（41 → %d）" % main.run_hp)

	# 战利品：选进 run_loot_cards，但不进战斗中的牌组（撤离成功才带出）
	main.run_deck = GameData.normalize_deck(GameData.STARTER_DECKS[0]["cards"])
	var deck_before: int = main.run_deck.size()
	main.run_loot_cards = []
	main.loot_choices = [GameData.make_card("press", 1, "")]
	main._on_loot_picked(0)
	check(main.run_loot_cards.size() == 1, "战利品记在 run_loot_cards")
	check(main.run_deck.size() == deck_before, "战利品不进战斗中的牌组（%d 张不变）" % deck_before)

	# 牌组不满 9 张不许开打：收藏又凑不出一副 → 弹选牌组，而不是带半副牌进场
	main.run_deck = main.run_deck.slice(0, 3)
	Profile.active_deck = []
	Profile.collection = []
	main._start_battle()
	check(main.overlay.visible, "牌组只有 3 张且收藏不够 → 不能开打（弹选牌组）")
