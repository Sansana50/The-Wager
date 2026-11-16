extends SceneTree

# 界面契约测试：界面上写出来的数字/结构，必须和战斗层一致。
#   godot --headless --path . --script res://tests/test_ui.gd
#
# 这里盯的是「界面撒谎」这一类 bug：
#   - 押注卡片写的成功率和 next_bust_chance() 对不上
#   - 底栏的收手伤害和真实伤害对不上（深口袋那个坑）
#   - 局内设置覆盖层少了「关闭」，进得去出不来

const GameData = preload("res://scripts/game_data.gd")
const Profile = preload("res://scripts/profile.gd")
const Settings = preload("res://scripts/settings.gd")
const SettingsPanel = preload("res://scripts/settings_panel.gd")

var fails := 0
var main = null


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _init() -> void:
	Profile.disable_persistence()
	await _test_battle_ui()
	await _test_settings_panel()

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: %d" % fails)
	quit(1 if fails > 0 else 0)


# ------------------------------------------------------------
#  战斗界面
# ------------------------------------------------------------
func _test_battle_ui() -> void:
	var scene: PackedScene = load("res://main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	await self.process_frame
	await self.process_frame

	main._on_mode_picked("normal")
	await self.process_frame
	if main.starter_choices.size() > 0:
		main._on_deck_selected(0)
	main._on_augment_clicked("iron_grip")
	main._preview_forced = true
	await self.process_frame
	await self.process_frame

	print("== 战斗界面的骨架 ==")
	check(main.combat != null, "进入了战斗")
	check(main.bet_cards.size() == 3, "三档押注各有一张卡片（%d）" % main.bet_cards.size())
	check(main.dice_tray != null and not main.dice_tray.visible, "骰子托盘存在且默认隐藏")

	print("== 押注卡片写的成功率 = 战斗层的实际成功率 ==")
	main.selected_bet = 1
	main._refresh_bar()
	for i in 3:
		var bet := i + 1
		var rate := 1.0 - float(main.combat.player.next_bust_chance(bet))
		var want := "%d%%" % int(round(rate * 100.0))
		var got := str(main.bet_cards[i]["rate"].text)
		check(got.ends_with(want), "押 %d：卡片写 %s，实算 %s" % [bet, got, want])

	print("== 底栏的收手伤害 = 真实伤害（含深口袋的乘区）==")
	main.run_augments = ["deep_pocket"]
	main.combat.player.damage_mult = 1.4
	main.combat.player.multiplier = 7.0
	var f: float = main.combat.player_cash_factor()
	var shown := int(round(f * 7.0 * 7.0 * 1.4))
	check(shown == main.combat.player_expected_cash(),
		"按公式算 %d = expected_cash %d" % [shown, main.combat.player_expected_cash()])
	# 关掉乘区之后应该正好少 40%，证明它真的被算进去了
	main.combat.player.damage_mult = 1.0
	var plain: int = main.combat.player_expected_cash()
	check(plain < shown, "去掉深口袋乘区之后伤害变低（%d → %d）" % [shown, plain])
	main.run_augments = []

	print("== 手牌抬起：抬起来的那张变大、上移、倾斜，邻居让位 ==")
	check(main.hand_slots.size() == main.combat.player.hand.size(),
		"每张手牌都有自己的 slot（%d）" % main.hand_slots.size())
	if main.hand_slots.size() >= 2:
		var slot_rect: Rect2 = (main.hand_slots[1]["slot"] as Control).get_global_rect()
		main._set_hand_lift(1, slot_rect.position + slot_rect.size * Vector2(0.25, 0.4))
		await create_timer(0.4).timeout   # 等缓动跑完
		var lifted := main.hand_slots[1]["card"] as Control
		var left := main.hand_slots[0]["card"] as Control
		check(lifted.scale.x > left.scale.x + 0.2,
			"抬起的卡放大了（%.2f vs %.2f）" % [lifted.scale.x, left.scale.x])
		check(lifted.position.y < -8.0, "抬起的卡往上了（%.1f px）" % lifted.position.y)
		check(absf(lifted.rotation) > 0.005,
			"跟手倾斜非零（%.3f rad）" % lifted.rotation)
		check(left.position.x < -1.0, "左边邻居让位了（%.1f px）" % left.position.x)
		check(int((main.hand_slots[1]["slot"] as Control).z_index) > int((main.hand_slots[0]["slot"] as Control).z_index),
			"抬起的卡画在邻居上面")
		# 同一张牌换鼠标位置 = 只改倾斜，不该再重播一次抬起
		var before_scale := lifted.scale.x
		main._set_hand_lift(1, slot_rect.position + slot_rect.size * Vector2(0.85, 0.4))
		await create_timer(0.05).timeout
		check(is_equal_approx(lifted.scale.x, before_scale), "同一张牌只更新倾斜，不重播缩放")
		check(lifted.rotation > 0.005, "鼠标移到右半边，倾斜翻向另一边（%.3f rad）" % lifted.rotation)

		main._set_hand_lift(-1, Vector2.ZERO)
		await create_timer(0.4).timeout
		check(is_equal_approx(lifted.scale.x, 1.0), "移开后回到原尺寸（%.2f）" % lifted.scale.x)
		check(absf(lifted.position.y) < 0.5, "移开后回到底部（%.2f px）" % lifted.position.y)
		check(absf(left.position.x) < 0.5, "邻居归位（%.2f px）" % left.position.x)

	main.queue_free()
	await self.process_frame


# ------------------------------------------------------------
#  设置面板：两种入口的按钮必须不一样
# ------------------------------------------------------------
func _test_settings_panel() -> void:
	print("== 设置面板：场景版没有「关闭」，局内版有 ==")
	var scene_panel := SettingsPanel.new()
	scene_panel.setup(Callable(), Callable())
	scene_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(scene_panel)
	await self.process_frame
	check(_count_button(scene_panel, "关 闭") == 0, "场景版没有关闭按钮")
	check(_count_button(scene_panel, "返回主页") == 1, "场景版有返回主页")
	scene_panel.queue_free()
	await self.process_frame

	var overlay_panel := SettingsPanel.new()
	overlay_panel.setup(func() -> void: pass, func() -> void: pass)
	overlay_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(overlay_panel)
	await self.process_frame
	check(_count_button(overlay_panel, "关 闭") == 1, "局内版有关闭按钮（进得去也出得来）")
	check(_count_button(overlay_panel, "返回主页") == 1, "局内版也有返回主页")

	print("== 设置面板里的控件数量对得上 ==")
	var sliders := _count_type(overlay_panel, "HSlider")
	var toggles := _count_type(overlay_panel, "CheckButton")
	check(sliders == 1, "1 个滑块（爆牌暂停），实际 %d" % sliders)
	check(toggles == 3, "3 个开关（悬停预览 / 成功率图标 / 全屏），实际 %d" % toggles)
	overlay_panel.queue_free()
	await self.process_frame


func _count_button(node: Node, text: String) -> int:
	var n := 0
	for child in node.get_children():
		if child is Button and str(child.text) == text:
			n += 1
		n += _count_button(child, text)
	return n


func _count_type(node: Node, cls: String) -> int:
	var n := 0
	for child in node.get_children():
		if child.get_class() == cls:
			n += 1
		n += _count_type(child, cls)
	return n
