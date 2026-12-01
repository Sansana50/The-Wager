extends SceneTree

# 每日挑战全流程：入口 → 免入场费 → 日期种子 → 撤离通关 → 同一天不重复发奖。
#   godot --headless --path . --script res://tests/test_daily_flow.gd

const GameData = preload("res://scripts/game_data.gd")
const Profile = preload("res://scripts/profile.gd")
const Settings = preload("res://scripts/settings.gd")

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
	Profile.daily_date = ""
	Profile.daily_request = true
	var bank_before: int = Profile.bank

	var scene: PackedScene = load("res://main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	await self.process_frame
	await self.process_frame

	print("== 入口 ==")
	check(main.daily, "每日挑战标志生效")
	check(main.daily_day == GameData.daily_date(), "记下的是今天：%s" % main.daily_day)
	check(Profile.daily_request == false, "request 读一次就清掉")
	check(Profile.bank == bank_before, "免入场费：银行 %d 没变" % Profile.bank)

	print("== 日期种子 ==")
	var r := RandomNumberGenerator.new()
	r.seed = GameData.daily_seed_for(main.daily_day)
	check(main._rng.seed == r.seed, "局内 RNG 按日期播种")
	var expect: Array = GameData.pick_stage(0, GameData.MODE_NORMAL, r)
	check(_sig(main.stage_fights) == _sig(expect), "开局对手与独立复算一致")

	# 走到战斗里（收藏不够 9 张时会先三选一）
	if main.starter_choices.size() > 0:
		main._on_deck_selected(0)
	if main.used_augments.size() == 0 and main.overlay.visible:
		main._on_augment_clicked("iron_grip")
	await self.process_frame
	await self.process_frame
	check(main.combat != null, "能进入战斗")

	print("== 撤离 = 通关 ==")
	main.run_loot = 50
	var bank2: int = Profile.bank
	main._do_extract()
	check(Profile.bank == bank2 + 250, "带出 50 + 每日奖励 200（银行 %d → %d）" % [bank2, Profile.bank])
	check(Profile.daily_done_on(main.daily_day), "记下今日已通关")
	check(not Profile.daily_done_on("2000-01-01"), "别的日期不算通关")
	check(main.daily_day == GameData.daily_date(), "通关记录写在开局那天")

	print("== 同一天再打：不再给奖励 ==")
	main._start_run(true)
	main.run_loot = 10
	var bank3: int = Profile.bank
	main._do_extract()
	check(Profile.bank == bank3 + 10, "只带出 10 金，不重复发每日奖励")

	if fails > 0:
		print("  FAIL %d / 检查项" % fails)
		quit(1)
		return
	print("ALL PASS：每日挑战入口 / 免单 / 种子 / 通关奖励 / 同一天只奖一次")
	quit(0)


func _sig(v: Variant) -> String:
	return JSON.stringify(_clean(v))


func _clean(v: Variant) -> Variant:
	if typeof(v) == TYPE_DICTIONARY:
		var out := {}
		for k in v:
			if str(k) == "uid":
				continue
			out[k] = _clean(v[k])
		return out
	if typeof(v) == TYPE_ARRAY:
		var arr := []
		for item in v:
			arr.append(_clean(item))
		return arr
	return v
