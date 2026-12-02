extends SceneTree
# 手牌超上限：每回合多摸的牌先留在手里，回合结束时由玩家自己挑要丢的几张。
# 跑法：godot --headless --path . --script res://tests/test_hand_overflow.gd

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")
const Profile = preload("res://scripts/profile.gd")

const DECK := ["press", "press", "press", "press", "press", "press", "press", "press", "press"]

var failures := 0


func _initialize() -> void:
	Profile.disable_persistence()
	_test_draw_over_cap()
	_test_finish_intercept()
	_test_resolve()
	print("ALL PASS" if failures == 0 else "FAIL %d" % failures)
	quit(0 if failures == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if not cond:
		failures += 1
		print("  FAIL  " + label)


func _total(c: Combat) -> int:
	return c.player.hand.size() + c.player.draw_pile.size() \
		+ c.player.discard_pile.size() + c.player.limbo.size()


func _fight() -> Combat:
	var c := Combat.new()
	c.setup(DECK, 100, GameData.OPPONENTS[0].duplicate(true), [], 0, 100)
	return c


func _test_draw_over_cap() -> void:
	print("== 摸牌超上限：先留在手里 ==")
	var c := _fight()
	var cap: int = c.player.hand_cap
	c.player.draw(cap + 2)
	_check(c.player.hand.size() == 9,
		"超出上限（cap %d）的牌都留在手里（实际 %d 张）" % [cap, c.player.hand.size()])


func _test_finish_intercept() -> void:
	print("== 回合结束被拦下 ==")
	var c := _fight()
	var seen := [0]
	c.hand_overflow.connect(func(over: int) -> void: seen[0] = over)
	c.player.draw(c.player.hand_cap + 1)
	var over: int = c.player.hand.size() - c.player.hand_cap
	c.end_player_turn()
	_check(c.awaiting_overflow, "手牌超上限时回合结束被拦下")
	_check(seen[0] == over, "发出 hand_overflow(%d)（实际 %d）" % [over, seen[0]])
	_check(c.player_turn_active, "拦下时玩家回合还开着，等选择")
	# 选择前再点一次收手：不能绕过选择直接推进
	var hand_before: int = c.player.hand.size()
	c.end_player_turn()
	_check(c.player.hand.size() == hand_before, "没选完之前重复收手不推进（手牌 %d）" % c.player.hand.size())
	_check(c.awaiting_overflow, "重复收手后仍在等选择")


func _test_resolve() -> void:
	print("== 选择丢弃后继续 ==")
	var c := _fight()
	c.player.draw(c.player.hand_cap + 2)
	var cap: int = c.player.hand_cap
	var over: int = c.player.hand.size() - cap
	var total: int = _total(c)
	c.end_player_turn()
	var picked: Array = []
	for i in over:
		picked.append(i)
	c.resolve_overflow(picked)
	_check(not c.awaiting_overflow, "选完后不再等选择")
	_check(_total(c) == total, "总张数守恒（%d → %d）" % [total, _total(c)])
	_check(c.player.hand.size() <= c.player.hand_cap + c.player.draw_per_turn,
		"丢弃后手牌回到上限附近（%d 张）" % c.player.hand.size())

