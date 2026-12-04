extends SceneTree

# 悬停预览回归测试。
#
# 曾经的 bug：预览同时被 mouse_entered / mouse_exited 和每帧兜底两条路径驱动，
# 上一张卡的 mouse_exited 迟到时会把下一张刚亮起来的预览清掉 ——
# 表现就是「悬停某张牌完全没反应」。现在只有一个数据源：_update_preview_at(mouse)。
#
#   godot --headless --path . --script res://tests/test_preview.gd

const GameData = preload("res://scripts/game_data.gd")
const Settings = preload("res://scripts/settings.gd")
const Profile = preload("res://scripts/profile.gd")

var fails := 0
var main = null


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


# 预览态和静止态的区别：「×1.0 → ×2.0」里箭头后面跟的是倍率。
# 静止文案「0.40 → 收手」箭头后面是「收手」，所以用 "→ ×" 判断。
func has_preview() -> bool:
	return "→ ×" in str(main.multiplier_label.text)


func hover(pos: Vector2) -> void:
	main._update_preview_at(pos)


func card_center(i: int) -> Vector2:
	# 手牌区第 0 个 child 是牌桌背景层，手牌要从 hand_slots 里拿
	var c := main.hand_slots[i]["slot"] as Control
	return c.get_global_rect().get_center()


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

	if main.combat == null or main.combat.player.hand.size() < 2:
		print("FAIL 没能进入战斗")
		quit(1)
		return

	main.selected_bet = 1
	main._refresh_ui()
	# 手牌是刚重建的，要等容器排完版，否则三张卡的矩形完全重合，测不出东西
	await self.process_frame
	await self.process_frame
	main._preview_forced = false
	var n: int = main.combat.player.hand.size()
	print("== 手牌 %d 张 ==" % n)
	check(not has_preview(), "静止状态下没有预览")

	print("== 每一张都要有预览（这是原来坏掉的地方）==")
	for i in n:
		hover(card_center(i))
		check(has_preview() and main._preview_index == i,
			"#%d 有预览：%s" % [i, str(main.multiplier_label.text)])

	print("== 停在原地要一直保持 ==")
	hover(card_center(n - 1))
	var held: String = str(main.multiplier_label.text)
	for k in 5:
		hover(card_center(n - 1))
	check(str(main.multiplier_label.text) == held, "重复 5 次还是同一份预览")

	print("== 来回横跳不会互相清掉 ==")
	hover(card_center(0))
	var t0: String = str(main.multiplier_label.text)
	hover(card_center(n - 1))
	hover(card_center(0))
	check(has_preview() and str(main.multiplier_label.text) == t0,
		"#0 → #%d → #0 之后仍然有预览" % (n - 1))

	print("== 移出卡片要收回 ==")
	hover(Vector2(640.0, 120.0))
	check(not has_preview(), "移到空白处预览消失：%s" % str(main.multiplier_label.text))
	check(main._preview_index == -1, "_preview_index 归 -1")

	print("== 卡片之间的缝不算离开 ==")
	if n >= 2:
		var r0: Rect2 = (main.hand_slots[0]["slot"] as Control).get_global_rect()
		var r1: Rect2 = (main.hand_slots[1]["slot"] as Control).get_global_rect()
		hover(Vector2((r0.end.x + r1.position.x) * 0.5, r0.get_center().y))
		check(has_preview(), "缝隙里仍然保持预览（左右各放宽 8px）")

	print("== 打不了的牌不该硬塞预览 ==")
	main.combat.player.chips = 0
	main.combat.player.next_free = false
	main.selected_bet = 3
	main._refresh_bar()
	hover(card_center(0))
	check(not has_preview(), "筹码不够时不显示预览")
	check(main._preview_blocked == 0, "打不了的牌被记下，不会每帧重试")
	main.combat.player.chips = 3

	print("== 换牌时上一张的增量必须清掉 ==")
	# 曾经的 bug：从有保险的牌移到没保险的牌，保险那格还留着「0 → 9」
	main.combat.player.chips = 9
	main.combat.player.insurance = 0
	main.selected_bet = 1
	main.combat.player.hand = [
		GameData.make_card("guard", 1, ""),
		GameData.make_card("press", 1, ""),
	]
	main._refresh_ui()
	await self.process_frame
	await self.process_frame
	var keep: float = float(main.combat.player.bankroll)
	hover(card_center(0))
	# 蓝段现在只画「保险的量」，从最左端起盖在本金那段头上，所以它不再是
	# 「本金 + 保险」，而是一个独立的 0..保险 的值。
	check(main.bankroll_ins_bar.value > 0.0,
		"护盘把保险预览画成蓝条：%.0f > 0" % main.bankroll_ins_bar.value)
	hover(card_center(1))
	check(is_equal_approx(main.bankroll_ins_bar.value, 0.0),
		"移到压注之后保险预览要消失（条上只剩 %.0f）" % main.bankroll_ins_bar.value)
	hover(Vector2(640.0, 120.0))
	check(is_equal_approx(main.bankroll_ins_bar.value, 0.0),
		"移出之后也保持干净（%.0f）" % main.bankroll_ins_bar.value)

	print("== 梭哈：预览给确定值，梭哈留到结算 ==")
	main._end_preview()
	main.combat.aug_ids = ["all_or_nothing"]
	main.selected_bet = 1
	main.combat.player.chips = 9
	main._refresh_ui()
	await self.process_frame
	await self.process_frame
	hover(card_center(0))
	# 2026-12-04 用户改的要求：梭哈是独立的一次最终结算，不该因为它把预览整块掐掉。
	# 预览里不掷骰（combat._previewing），所以拿到的是「不含梭哈」的确定值。
	check(has_preview(), "梭哈天赋下照常显示「→ ×」：%s" % str(main.multiplier_label.text))
	check(main._preview_index == 0, "梭哈天赋下仍然抬起/记录命中 #0")
	main.combat.aug_ids = []
	main._end_preview()

	print("== 动爆率的卡：押注卡成功率跟着悬停变 ==")
	main._end_preview()
	main.combat.aug_ids = []
	main.selected_bet = 1
	main.combat.player.chips = 9
	main.combat.player.insurance = 0
	main.combat.player.hand = [
		GameData.make_card("guard", 1, ""),
		GameData.make_card("double", 1, ""),
	]
	main._refresh_ui()
	await self.process_frame
	await self.process_frame
	var base_rate: String = str(main.bet_cards[0]["rate"].text)
	hover(card_center(1))
	var dbl_rate: String = str(main.bet_cards[0]["rate"].text)
	check(base_rate != dbl_rate,
		"悬停「加倍」后押注成功率变化：%s → %s" % [base_rate, dbl_rate])
	check(dbl_rate.contains("75%"),
		"加倍卡 +15%% 爆率：押 1 成功率应为 75%%（实际 %s）" % dbl_rate)
	hover(Vector2(640.0, 120.0))
	check(str(main.bet_cards[0]["rate"].text) == base_rate,
		"移开之后成功率回到基础值 %s" % base_rate)

	print("== 梭哈：只关倍率/收手，保险照常 ==")
	main._end_preview()
	main.combat.aug_ids = ["all_or_nothing"]
	main.selected_bet = 1
	main.combat.player.chips = 9
	main.combat.player.insurance = 0
	main.combat.player.hand = [
		GameData.make_card("guard", 1, ""),
		GameData.make_card("press", 1, ""),
	]
	main._refresh_ui()
	await self.process_frame
	await self.process_frame
	hover(card_center(0))
	check("→ ×" in str(main.multiplier_label.text),
		"梭哈下倍率照常写增量：%s" % main.multiplier_label.text)
	check(str(main.end_turn_button.text).contains("→"),
		"梭哈下收手照常写增量：%s" % main.end_turn_button.text)
	check(main.bankroll_ins_bar.value > 0.0,
		"梭哈下保险仍照常预览（蓝段 %.0f）" % main.bankroll_ins_bar.value)
	main.combat.aug_ids = []
	main._end_preview()

	print("== 预览不产生副作用（读心 / 梭哈）==")
	main._end_preview()
	main.combat.aug_ids = ["mind_reading"]
	main.combat.mind_used = false
	main.combat.player.chips = 9
	main.selected_bet = 1
	hover(card_center(0))
	main._end_preview()
	hover(card_center(1))
	# 预览走的是 _apply_card_effects，而读心的「已用」标记就在那条路径上。
	# 不隔离的话悬停一下就把「每场第一张」用掉了 —— 用户报的「读心不生效」就是这个。
	check(not main.combat.mind_used, "悬停两张牌后读心仍未被消费")
	main.combat.aug_ids = []
	main._end_preview()

	# 梭哈在预览里不掷骰，所以同一次悬停重复多少次都该是同一个数
	main.combat.aug_ids = ["all_or_nothing"]
	main.combat.player.chips = 9
	main.selected_bet = 1
	var seen_texts := {}
	for i in 8:
		main._end_preview()
		hover(card_center(0))
		seen_texts[str(main.multiplier_label.text)] = true
	check(seen_texts.size() == 1,
		"梭哈下预览 8 次都是同一个值（%s）" % str(seen_texts.keys()))
	main.combat.aug_ids = []
	main._end_preview()

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: ", fails)
	quit(1 if fails > 0 else 0)
