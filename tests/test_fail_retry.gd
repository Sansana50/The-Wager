extends SceneTree

# 交替克制：输一场不终结整局，重打这一场并换更强的对手；三败才淘汰。
# 直接构造战斗状态，不走选桌/选牌组 UI，避免 headless 下遮罩循环。
#
#   godot --headless --path . --script res://tests/test_fail_retry.gd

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

	Profile.mode = "normal"
	Profile.bank = 500
	main.daily = false
	main.tutorial = false
	main.run_deck = GameData.normalize_deck(GameData.STANDARD_DECK)
	main.run_hp_max = GameData.mode_hp("normal")
	main.run_hp = main.run_hp_max
	main.stage_index = 0
	main.fight_index = 0
	main.stage_fights = [GameData.pick_opponent_of_tier(1, main._rng)]
	main._run_fails = 0
	main._fail_boost = {}
	main._start_battle()
	await self.process_frame
	await self.process_frame
	check(main.combat != null, "构造出战斗")

	var tier_before := int(main.stage_fights[0]["tier"])

	# —— 第 1 败 ——
	main.combat.player.bankroll = 0
	main._on_combat_lost()
	await self.process_frame
	await self.process_frame
	check(main._run_fails == 1, "输一场记一次失败（%d）" % main._run_fails)
	check(main.fight_index == 0, "场次还是同一场（%d）" % main.fight_index)
	check(main.combat != null and not main.combat.finished, "失败后直接重打这一场")
	var tier_after := int(main.stage_fights[0]["tier"])
	check(tier_after == clampi(tier_before + 2, 1, 9),
		"重打的对手 tier 提升（%d → %d）" % [tier_before, tier_after])
	check(int(main._fail_boost.get(main._fail_key(0, 0), 0)) == 2,
		"失败一次叠 2 档（%s）" % str(main._fail_boost))
	check(main.run_loot_cards.is_empty(), "输一场战利品清空")
	check(int(Profile.run.get("fails", -1)) == 1, "存档记下失败次数")
	check(int(Profile.run.get("fail_boost", {}).get(main._fail_key(0, 0), 0)) == 2,
		"存档记下 tier 提升")

	# —— 第 2 败 ——
	main.combat.player.bankroll = 0
	main._on_combat_lost()
	await self.process_frame
	await self.process_frame
	check(main._run_fails == 2, "第二败计数（%d）" % main._run_fails)
	check(int(main._fail_boost[main._fail_key(0, 0)]) == 4,
		"第二次失败再叠 2 档（%s）" % str(main._fail_boost))

	# —— 第 3 败：淘汰 ——
	main.combat.player.bankroll = 0
	main._on_combat_lost()
	await self.process_frame
	await self.process_frame
	check(main._run_fails == 3, "第三败计数（%d）" % main._run_fails)
	check(Profile.run.is_empty(), "三败后存档点作废")
	check(main.overlay != null and main.overlay.visible, "三败后弹出结算")

	finish()


func finish() -> void:
	print("\n" + ("ALL PASS" if fails == 0 else "FAILED: %d" % fails))
	quit(1 if fails > 0 else 0)
