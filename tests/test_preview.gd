extends SceneTree

# 悬停查看回归测试（2026-12-02 起：悬停不再显示「打之后」的数值）。
#
# 悬停现在只做三件事：抬牌、记录命中 _preview_index、打不了的牌记进 _preview_blocked。
# 倍率 / 收手伤害在骰子落定后才跳，悬停不能剧透。
#
#   godot --headless --path . --script res://tests/test_preview.gd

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


func hover(pos: Vector2) -> void:
	main._update_preview_at(pos)


func card_center(i: int) -> Vector2:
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
	await self.process_frame
	await self.process_frame
	main._preview_forced = false
	var n: int = main.combat.player.hand.size()
	var still: String = str(main.multiplier_label.text)
	print("== 手牌 %d 张 ==" % n)
	check(main._preview_index == -1, "静止状态下没有悬停目标")

	print("== 每张都能命中，且不改数值 ==")
	for i in n:
		hover(card_center(i))
		check(main._preview_index == i, "#%d 命中记录" % i)
		check(str(main.multiplier_label.text) == still,
			"#%d 悬停不改倍率：%s" % [i, str(main.multiplier_label.text)])
		check(not ("→" in str(main.end_turn_button.text)),
			"#%d 收手按钮不显示预告：%s" % [i, str(main.end_turn_button.text)])

	print("== 停在原地要一直保持 ==")
	hover(card_center(n - 1))
	for k in 5:
		hover(card_center(n - 1))
	check(main._preview_index == n - 1, "重复 5 次还是同一张")

	print("== 移出卡片要收回 ==")
	hover(Vector2(640.0, 120.0))
	check(main._preview_index == -1, "移到空白处 _preview_index 归 -1")

	print("== 卡片之间的缝不算离开 ==")
	if n >= 2:
		var r0: Rect2 = (main.hand_slots[0]["slot"] as Control).get_global_rect()
		var r1: Rect2 = (main.hand_slots[1]["slot"] as Control).get_global_rect()
		hover(Vector2((r0.end.x + r1.position.x) * 0.5, r0.get_center().y))
		check(main._preview_index >= 0, "缝隙里仍然保持命中")

	print("== 打不了的牌不该硬塞 ==")
	main.combat.player.chips = 0
	main.combat.player.next_free = false
	main.selected_bet = 3
	main._refresh_bar()
	hover(card_center(0))
	check(main._preview_index == -1, "筹码不够时不设命中")
	check(main._preview_blocked == 0, "打不了的牌被记下，不会每帧重试")
	main.combat.player.chips = 3

	if fails == 0:
		print("ALL PASS")
		quit(0)
	else:
		print("FAILED: %d" % fails)
		quit(1)
