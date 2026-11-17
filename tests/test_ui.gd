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
const HoloCard3D = preload("res://scripts/holo_card3d.gd")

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
	Settings.lock_disk()
	await _test_battle_ui()
	await _test_dice_roll()
	await _test_settings_panel()
	await _test_loot_3d()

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

	# 全屏死循环的回归护栏：切窗口模式会触发 size_changed，
	# 所以 resize 只能调「缩放」，绝不能调会切模式的 apply_display。
	check(root.size_changed.is_connected(Settings.apply_scale),
		"窗口 resize 接的是 apply_scale")
	check(not root.size_changed.is_connected(Settings.apply_display),
		"窗口 resize 没有接 apply_display（否则全屏会自己套自己）")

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

	print("== 扇形手牌：叠放 / 弧度 / 旋转（像捏着一手扑克牌）==")
	check(main.hand_slots.size() == main.combat.player.hand.size(),
		"每张手牌都有自己的 slot（%d）" % main.hand_slots.size())
	if main.hand_slots.size() >= 3:
		var s0 := main.hand_slots[0]["slot"] as Control
		var s1 := main.hand_slots[1]["slot"] as Control
		var s2 := main.hand_slots[2]["slot"] as Control
		var c0 := main.hand_slots[0]["card"] as Control
		var c1 := main.hand_slots[1]["card"] as Control
		var c2 := main.hand_slots[2]["card"] as Control
		var cw := c0.custom_minimum_size.x
		var ch := c0.custom_minimum_size.y
		var step := s1.position.x - s0.position.x
		check(step < cw - 4.0, "牌是叠着的（间距 %.0f < 卡宽 %.0f）" % [step, cw])
		check(absf((s2.position.x - s1.position.x) - step) < 0.5, "叠放间距均匀")
		check(c0.rotation < -0.01 and c2.rotation > 0.01,
			"最边上两张朝两边斜（%.1f° / %.1f°）" % [rad_to_deg(c0.rotation), rad_to_deg(c2.rotation)])
		check(absf(c1.rotation) < 0.01, "中间那张是正的（%.2f°）" % rad_to_deg(c1.rotation))
		check(s1.position.y < s0.position.y, "中间比两边高，是弧线不是直线（%.0f < %.0f）" % [s1.position.y, s0.position.y])
		check(s0.position.y + ch <= main.hand_row.size.y + 0.5,
			"牌堆底边没超出自己的区域（%.0f ≤ %.0f）" % [s0.position.y + ch, main.hand_row.size.y])
		check(int(s2.z_index) > int(s0.z_index), "右边的牌压住左边的（和真手牌一样）")

	print("== 手牌抬起：抬起来的那张变大、上移、倾斜，整排散开让位 ==")
	if main.hand_slots.size() >= 3:
		var slot := main.hand_slots[1]["slot"] as Control
		var base0: Vector2 = (main.hand_slots[0]["slot"] as Control).get_meta("base")
		var base2: Vector2 = (main.hand_slots[2]["slot"] as Control).get_meta("base")
		var slot_rect: Rect2 = slot.get_global_rect()
		main._set_hand_lift(1, slot_rect.position + slot_rect.size * Vector2(0.25, 0.4))
		await create_timer(0.4).timeout   # 等缓动跑完
		var lifted := main.hand_slots[1]["card"] as Control
		var left := main.hand_slots[0]["card"] as Control
		var left_slot := main.hand_slots[0]["slot"] as Control
		var right_slot := main.hand_slots[2]["slot"] as Control
		check(lifted.scale.x > left.scale.x + 0.2,
			"抬起的卡放大了（%.2f vs %.2f）" % [lifted.scale.x, left.scale.x])
		check(lifted.position.y < -8.0, "抬起的卡往上了（%.1f px）" % lifted.position.y)
		check(absf(lifted.rotation) > 0.005,
			"跟手倾斜非零（%.3f rad）" % lifted.rotation)
		check(left_slot.position.x < base0.x - 10.0,
			"左边的牌散开了（%.0f → %.0f）" % [base0.x, left_slot.position.x])
		check(right_slot.position.x > base2.x + 10.0,
			"右边的牌也散开了（%.0f → %.0f）" % [base2.x, right_slot.position.x])
		check(int(slot.z_index) > int(left_slot.z_index), "抬起的卡画在邻居上面")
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
		check(absf(left_slot.position.x - base0.x) < 0.5, "左边的牌归位（%.2f px）" % (left_slot.position.x - base0.x))
		check(absf(right_slot.position.x - base2.x) < 0.5, "右边的牌归位（%.2f px）" % (right_slot.position.x - base2.x))

	# z_index 会按父链累加再全局比较，手牌 slot 的 0..n 会盖住后加的覆盖层 ——
	# 之前就是这个原因：设置开着，手牌还浮在上面。
	print("== 覆盖层必须压住手牌，不能留残留 ==")
	check(main.overlay.z_index > 100, "整屏覆盖层压过抬起的牌（z=%d）" % main.overlay.z_index)
	check(int(main.cards.tooltip.z_index) > 100 and int(main.cards.tooltip.z_index) < main.overlay.z_index,
		"卡片气泡在牌之上、覆盖层之下（z=%d）" % main.cards.tooltip.z_index)
	main._open_settings_overlay()
	await create_timer(0.05).timeout
	check(main.settings_panel != null, "设置覆盖层打开了")
	if main.settings_panel != null:
		var max_z := 0
		for s in main.hand_slots:
			max_z = maxi(max_z, int((s["slot"] as Control).z_index))
		check(main.settings_panel.z_index > max_z,
			"设置覆盖层压过所有手牌（%d > %d）" % [main.settings_panel.z_index, max_z])
		var any_lifted := false
		for s in main.hand_slots:
			if (s["card"] as Control).position.y < -1.0:
				any_lifted = true
		check(not any_lifted, "打开设置时手牌已经收回去，没有卡在半空")
	main._close_settings()
	await create_timer(0.05).timeout

	main.queue_free()
	await self.process_frame


# ------------------------------------------------------------
#  骰子动画：00 → 结果，前快后慢
# ------------------------------------------------------------
func _test_dice_roll() -> void:
	print("== 骰子：从 00 数到结果，前快后慢 ==")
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
	main.selected_bet = 3
	main._refresh_bar()
	await self.process_frame

	# 直接喂给演出层：不需要真的打一张牌（第一张可能是「点数」这种不押注的牌）
	main.combat.last_bet_chance = 0.35   # 成功率 65% → 需要 ≤ 65
	main.combat.last_bet_roll = 0.35     # dice_point(0.35) = 65，正好落在线上
	main.combat.last_bet_busted = false
	main._dice_check(3)
	var waited := 0.0
	while not main._dice_rolling and waited < 3.0:
		await create_timer(0.02).timeout
		waited += 0.02
	check(main._dice_rolling, "骰子开始滚了（等了 %.2f 秒）" % waited)
	if not main._dice_rolling:
		main.queue_free()
		await self.process_frame
		return

	var t0 := Time.get_ticks_msec()
	var samples: Array[int] = []
	for i in 4:
		await create_timer(0.25).timeout
		samples.append(_dice_value())
	while main._dice_rolling and Time.get_ticks_msec() - t0 < 6000:
		await create_timer(0.02).timeout
	var roll_ms := Time.get_ticks_msec() - t0

	var increasing := true
	for i in range(1, samples.size()):
		if samples[i] < samples[i - 1]:
			increasing = false
	check(increasing, "数字只增不减（%s）" % str(samples))
	check(samples[0] < 65, "0.25 秒时还在半路（%d < 65），不是直接跳结果" % samples[0])
	check(samples[1] - samples[0] >= samples[3] - samples[1],
		"前 0.5 秒走得比后 0.5 秒多（%d vs %d）" % [samples[1] - samples[0], samples[3] - samples[1]])
	check(roll_ms >= 1100, "滚动够长，看得清（%d ms）" % roll_ms)
	check(_dice_value() == 65, "落定在 65（实际 %d）" % _dice_value())
	check(main.dice_tray.visible, "落定后先停一会儿，不急着收")
	await create_timer(0.8).timeout
	check(not main.dice_tray.visible, "停完淡出收起")

	# 滚动满 0.3 秒之后，点一下就直接落定
	print("== 骰子：滚动 0.3 秒后点击立即落定 ==")
	main.combat.last_bet_chance = 0.10   # 需要 ≤ 90，掷 65 必成功
	main.combat.last_bet_roll = 0.35
	main.combat.last_bet_busted = false
	main._dice_check(3)
	var guard := 0.0
	while not main._dice_rolling and guard < 3.0:
		await create_timer(0.02).timeout
		guard += 0.02
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.parse_input_event(click)
	await create_timer(0.05).timeout
	check(main._dice_skip == false and main._dice_rolling, "0.3 秒内的点击不算数（还在滚）")
	await create_timer(0.35).timeout
	Input.parse_input_event(click)
	await create_timer(0.08).timeout
	check(not main._dice_rolling, "0.3 秒后点击立刻落定")
	check(_dice_value() == 65, "落定的还是那个数（%d）" % _dice_value())
	await create_timer(0.8).timeout

	main.queue_free()
	await self.process_frame


# 当前两个骰面拼成的数（00..99）
func _dice_value() -> int:
	if main == null or main.dice_tens == null:
		return -1
	return int(main.dice_tens.text) * 10 + int(main.dice_units.text)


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
	# 「设计基准」是自动的，不该再出现在面板上（玩家没法选错，也少一个概念）
	check(_count_button(overlay_panel, "1280×720") == 0, "面板上没有手动设计基准选项")
	overlay_panel.queue_free()
	await self.process_frame


# ------------------------------------------------------------
#  战利品三选一：用的是 3D 卡，而且点得动
# ------------------------------------------------------------
func _test_loot_3d() -> void:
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
	await self.process_frame

	print("== 战利品三选一用 3D 卡 ==")
	var cards := [
		GameData.make_card("press", 1, ""),
		GameData.make_card("guard", 1, "tight"),
	]
	main.loot_choices = cards
	main.overlays.loot_3d = true   # 默认关着（见 overlays.gd 的注释），这里强制打开来验接线
	main.overlays.show_loot_select(cards)
	await self.process_frame
	await self.process_frame

	var holos: Array = []
	_collect_holo(main.overlay_box, holos)
	check(holos.size() == 2, "两张卡就该有两个 3D 控件（实际 %d）" % holos.size())
	if holos.size() == 2:
		var c: HoloCard3D = holos[0]
		check(c.mouse_filter == Control.MOUSE_FILTER_STOP,
			"3D 卡必须能接鼠标（mouse_filter 不能是 IGNORE）")
		check(c.size.x > 100.0 and absf(c.size.y / c.size.x - 279.0 / 200.0) < 0.02,
			"3D 卡尺寸按 200:279 推（实际 %.1f×%.1f）" % [c.size.x, c.size.y])
		check(c._card_view != null, "3D 卡要自己建 CardView（不靠调用方传控件）")
		# headless 是空渲染器，烘不出图，纹理那条只能在真窗口下验
		if DisplayServer.get_name() != "headless":
			check(c.face_mat != null and c.face_mat.get_shader_parameter("card_tex") != null,
				"3D 卡正面材质要拿到烘好的卡面纹理")
		var before: int = main.run_loot_cards.size()
		c.clicked.emit()
		await self.process_frame
		check(main.run_loot_cards.size() == before + 1,
			"点 3D 卡要算选中（战利品 %d → %d）" % [before, main.run_loot_cards.size()])

	root.remove_child(main)
	main.queue_free()
	await self.process_frame


func _collect_holo(node: Node, out: Array) -> void:
	for ch in node.get_children():
		if ch is HoloCard3D:
			out.append(ch)
		_collect_holo(ch, out)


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
