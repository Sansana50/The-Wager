extends SceneTree
## 巡检用自动对局 bot：驱动 main 打完几整局，只找「崩溃 / 卡死 / 状态不一致」。
##
##   godot --headless --path . --script res://tools/inspect_bot.gd
##   godot --headless --path . --script res://tools/inspect_bot.gd -- --runs 10 --mode normal --bet 3
##
## 这不是平衡测试，也不会判断打得好不好：它只负责把流程推到各种状态，
## 让脚本错误、空引用、死循环自己暴露出来。覆盖层一律点第一个按钮（够走通即可）。

const Profile = preload("res://scripts/profile.gd")
const Settings = preload("res://scripts/settings.gd")
const GameData = preload("res://scripts/game_data.gd")

var main = null
var issues: Array[String] = []
var runs := 0
var fights := 0
var steps := 0
var want_runs := 6
var mode := "normal"
var bet := 3


func _initialize() -> void:
	Profile.disable_persistence()
	Settings.lock_disk()
	Settings.speed = "fast"
	for a in OS.get_cmdline_user_args():
		var s := str(a)
		if s.begins_with("--runs="):
			want_runs = int(s.substr(7))
		elif s == "--runs" and a != s:
			pass
		elif s.begins_with("--mode="):
			mode = s.substr(7)
		elif s.begins_with("--bet="):
			bet = int(s.substr(6))
	# 也支持 "--runs 5" 这种拆开写的
	var argv := OS.get_cmdline_user_args()
	for i in argv.size():
		if str(argv[i]) == "--runs" and i + 1 < argv.size():
			want_runs = int(str(argv[i + 1]))
	_run()


func _run() -> void:
	for i in want_runs:
		await _one_run(i)
	print("=== 巡检结束：%d 局 / %d 场 / %d 步 ===" % [runs, fights, steps])
	for s in issues:
		print("ISSUE: ", s)
	quit(0 if issues.is_empty() else 1)


func _bad(msg: String) -> void:
	if issues.size() < 40:
		issues.append(msg)


# 点覆盖层里的第一个可交互控件。
# 优先级：能点的卡片（天赋/战利品/事件都是卡片）> 普通按钮。
# 撤离点/破产这种只有按钮的面板走第二条。
func _click_first_button() -> bool:
	if main == null or main.overlay == null:
		return false
	var all: Array = []
	var stack: Array = [main.overlay_box]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Control and (n as Control).visible:
			all.append(n)
		for ch in n.get_children():
			stack.append(ch)
	# 卡片：gui_input 上有连接的就是能点的
	for c in all:
		var ctl := c as Control
		if ctl is Button:
			continue
		if ctl.gui_input.get_connections().size() > 0:
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = true
			ev.position = ctl.size * 0.5
			ctl.gui_input.emit(ev)
			return true
	for c in all:
		if c is Button and not (c as Button).disabled:
			(c as Button).pressed.emit()
			return true
	return false


func _check_state(tag: String) -> void:
	if main == null:
		return
	var c = main.combat
	if c == null:
		return
	if c.player.bankroll < 0:
		_bad("%s 玩家本金为负：%d" % [tag, c.player.bankroll])
	if c.dealer.bankroll < 0:
		_bad("%s 庄家本金为负：%d" % [tag, c.dealer.bankroll])
	if c.player.chips < 0:
		_bad("%s 玩家筹码为负：%d" % [tag, c.player.chips])
	if c.player.multiplier < 0.0 or is_nan(c.player.multiplier) or is_inf(c.player.multiplier):
		_bad("%s 倍率异常：%s" % [tag, c.player.multiplier])
	if main.run_loot < 0:
		_bad("%s 本局金币为负：%d" % [tag, main.run_loot])
	if main.run_hp < 0:
		_bad("%s 局内血量为负：%d" % [tag, main.run_hp])


func _one_run(n: int) -> void:
	Profile.bank = 99999
	# 用基准 high 牌组：新手牌组在第一场就会被庄家打穿，走不到后面的阶段/撤离/续跑流程
	Profile.active_deck = GameData.normalize_deck(GameData.BENCH_DECKS["high"])
	Profile.collection = Profile.active_deck.duplicate()
	Profile.run = {}
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	main._on_mode_picked(mode)
	await process_frame
	if main.starter_choices.size() > 0:
		main._on_deck_selected(0)
		await process_frame

	# 开局天赋 / 牌组确认这些层，统一点第一个按钮
	var warm := 0
	while warm < 12 and main.overlay != null and main.overlay.visible:
		warm += 1
		if not _click_first_button():
			break
		await process_frame

	if main.combat == null:
		_bad("第 %d 局没能进入战斗（overlay=%s）" % [n + 1, main.overlay != null and main.overlay.visible])
		main.queue_free()
		await process_frame
		runs += 1
		return

	var guard := 0
	var last_combat = main.combat
	while guard < 4000:
		guard += 1
		steps += 1
		if main == null or main.combat == null:
			break
		var c = main.combat
		if c != last_combat:
			last_combat = c
			_check_state("新战斗")
		if c.finished:
			fights += 1
			print("  [第%d局] 第%d场 结束 won=%s 玩家血=%d 庄家血=%d 阶段=%d 场次=%d 步=%d" % [
				n + 1, fights, c.player_won, c.player.bankroll, c.dealer.bankroll,
				main.stage_index, main.fight_index, steps])
			if c.player_won:
				await main._on_combat_won()
			else:
				main._on_combat_lost()
				runs += 1
				break
			await process_frame
			# 胜利后的层：战利品 / 事件 / 撤离 / 下一阶段天赋
			var post := 0
			while post < 10 and main.overlay != null and main.overlay.visible:
				post += 1
				if not _click_first_button():
					break
				await process_frame
			if main.combat == null:
				runs += 1
				break
			_check_state("战后")
			continue
		if c.awaiting_overflow:
			var over: int = c.player.hand.size() - c.player.hand_cap
			var idxs: Array = []
			for k in maxi(over, 0):
				idxs.append(k)
			main._on_hand_overflow_picked(idxs)
			await process_frame
			continue
		if c.player_turn_active:
			if c.player.hand.size() > 0 and (c.player.chips >= 1 or c.player.next_free):
				var b: int = mini(bet, maxi(1, c.player.chips))
				c.play_card(0, b)
				# 只有真爆牌才需要把回合推进（continue_after_bust 内部看 bust_ends_turn）；
				# 没爆就调，会被当成「爆了、本回合没有输出」提前收走回合。
				if c.last_bet_busted and not c.finished:
					c.continue_after_bust()
			else:
				# 筹码见底 / 没手牌：收手。不收就永远停在这里（play_card 会直接 return false）
				c.end_player_turn()
			await process_frame
		else:
			# 回合已经交出去、庄家还没打完：等一帧再看
			await process_frame

	if guard >= 4000:
		_bad("第 %d 局 4000 步没走完，疑似卡死（combat=%s finished=%s）" % [
			n + 1, main.combat != null, main.combat != null and main.combat.finished])
		runs += 1

	if main != null:
		main.queue_free()
	await process_frame
