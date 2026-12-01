extends SceneTree

# 每日挑战的地基：日期种子稳定、同一天整局抽选一致、Profile 的「今日已通关」逻辑。
#   godot --headless --path . --script res://tests/test_daily.gd

const GameData = preload("res://scripts/game_data.gd")
const Profile = preload("res://scripts/profile.gd")

var _fails := 0
var _count := 0


func _initialize() -> void:
	# ---- 1) 日期与种子本身 ----
	_count += 1
	var day := GameData.daily_date()
	if day.length() != 10 or day.count("-") != 2:
		_fails += 1
		printerr("  FAIL daily_date 不是 yyyy-mm-dd：%s" % day)

	_count += 1
	if GameData.daily_seed_for("2026-12-01") != GameData.daily_seed_for("2026-12-01"):
		_fails += 1
		printerr("  FAIL 同一天算出了两个种子")
	_count += 1
	if GameData.daily_seed_for("2026-12-01") == GameData.daily_seed_for("2026-12-02"):
		_fails += 1
		printerr("  FAIL 相邻两天撞种子")
	_count += 1
	if GameData.daily_seed_for("2026-12-01") != GameData.daily_seed_for("2026-12-01"):
		_fails += 1
		printerr("  FAIL 同日期两次算种子不一致")

	# ---- 2) 同一天整局的开局抽选完全一致，换一天就不同 ----
	_count += 1
	var a := _daily_sig("2026-12-01")
	var b := _daily_sig("2026-12-01")
	if a != b:
		_fails += 1
		printerr("  FAIL 同一天两次开局抽选不同")
		printerr("    A: %s" % a.substr(0, 140))
		printerr("    B: %s" % b.substr(0, 140))
	_count += 1
	if a == _daily_sig("2026-12-02"):
		_fails += 1
		printerr("  FAIL 换一天开局抽选没变（日期没进种子）")

	# ---- 3) 续跑靠 rng.state 接着往下走 ----
	_count += 1
	if not _state_roundtrip():
		_fails += 1
		printerr("  FAIL rng.state 存档往返后序列接不上")

	# ---- 4) 撤离奖励常量 ----
	_count += 1
	if GameData.DAILY_BONUS <= 0:
		_fails += 1
		printerr("  FAIL DAILY_BONUS 不是正数")

	# ---- 5) Profile：同一天只记一次，跨天自动失效 ----
	Profile.persist = false
	Profile.daily_date = ""
	_count += 1
	if Profile.daily_done_on("2026-12-01"):
		_fails += 1
		printerr("  FAIL 空记录却报已通关")
	Profile.mark_daily_done("2026-12-01")
	_count += 1
	if not Profile.daily_done_on("2026-12-01"):
		_fails += 1
		printerr("  FAIL 记了日期却没报已通关")
	_count += 1
	if Profile.daily_done_on("2026-12-02"):
		_fails += 1
		printerr("  FAIL 别的一天也报已通关")
	Profile.mark_daily_done("2026-12-02")
	_count += 1
	if Profile.daily_done_on("2026-12-01") or not Profile.daily_done_on("2026-12-02"):
		_fails += 1
		printerr("  FAIL 跨天没有自动失效")
	Profile.daily_date = ""

	if _fails > 0:
		printerr("  FAIL %d / %d" % [_fails, _count])
		quit(1)
		return
	print("ALL PASS (%d 项)：同一天种子稳定、整局抽选一致" % _count)
	quit(0)


# 模拟一次「每日开场」：抽阶段 → 掷插曲 → 三个战利品 → 抽事件
func _daily_sig(date: String) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = GameData.daily_seed_for(date)
	var parts: Array[String] = []
	parts.append(_sig(GameData.pick_stage(0, GameData.MODE_NORMAL, r)))
	parts.append(str(GameData.roll_event_slot(r)))
	var deck := GameData.normalize_deck(GameData.STARTER_DECKS[0]["cards"])
	for i in 3:
		parts.append(_sig(GameData.roll_loot_card(i == 0, GameData.MODE_NORMAL, deck, 0, r)))
	parts.append(_sig(GameData.pick_event([], r)))
	return " / ".join(parts)


func _sig(v: Variant) -> String:
	return JSON.stringify(_clean(v))


# uid 是「这张卡实例的身份证」，全局单调递增，不属于随机抽选的结果 —— 比较时要剥掉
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


func _state_roundtrip() -> bool:
	var a := RandomNumberGenerator.new()
	a.seed = 20261201
	a.randi()
	var st := a.state
	var seq_a: Array[int] = []
	for i in 5:
		seq_a.append(a.randi())
	var b := RandomNumberGenerator.new()
	b.seed = 20261201
	b.randi()
	b.state = st
	for i in 5:
		if b.randi() != seq_a[i]:
			return false
	return true
