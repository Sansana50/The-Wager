extends Node3D

# P2：整屏 3D 牌桌（3D 场景重建，不是把 3D 视口塞进 2D 布局）。
#
# 根节点是 Node3D：桌面、庄家牌位、手牌都在 3D 里；HUD 用 CanvasLayer 叠在上面。
# 卡面由 CardView 烘成 ImageTexture（不保留任何常驻视口），贴到圆角 mesh 上。
#
# 跑法：godot --path godot-m0 battle3d.tscn
#       截图：  -- shot3d            （默认三张手牌，无悬停）
#               -- shot3d hover=1    （强制悬停第 2 张，看抬起 + 邻牌让位）

const CardView = preload("res://scripts/card_view.gd")
const GameData = preload("res://scripts/game_data.gd")
const Settings = preload("res://scripts/settings.gd")
const Combat = preload("res://scripts/combat.gd")
const FOIL_3D = preload("res://shaders/card_foil_3d.gdshader")
const SIDE_3D = preload("res://shaders/card_side_3d.gdshader")

const CARD_W := 0.715909
const CARD_H := 1.0
const THICK := 0.02
const RADIUS_RATIO := 0.08
const BAKE_PX := 520

const SPACING := 0.78          # 手牌间距（世界单位）
const LIFT := 0.16             # 悬停抬起
const LIFT_SCALE := 1.05
const LIFT_TWEEN := 0.10
const SPREAD := 0.10           # 悬停时邻牌让位
const HOVER_TILT := 5.0

var cam: Camera3D
var hud: CanvasLayer
var hand_root: Node3D
var dealer_root: Node3D

var hand_cards: Array[Dictionary] = []   # [{root, base_pos, base_rot, data}]
var hover := -1
var follow_mouse := true

var _t := 0.0
var _tweens: Dictionary = {}
var combat: Combat
var _gen := 0
var bet := 1
var _rng := RandomNumberGenerator.new()
# 截图模式下把骰子动画压成 0 秒，否则抓图时动画还在跑
var _fast_anim := false
var _dice_rolling := false
var _log_lines: Array[String] = []
var _shadow_tex: ImageTexture


func _ready() -> void:
	_rng.randomize()
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("shot"):
			_fast_anim = true
	RenderingServer.set_default_clear_color(Color(0.015, 0.03, 0.028))
	_build_env()
	_build_table()
	_build_hud()
	hand_root = Node3D.new()
	hand_root.name = "Hand"
	add_child(hand_root)
	dealer_root = Node3D.new()
	dealer_root.name = "Dealer"
	add_child(dealer_root)
	await _deal()

	var forced := -1
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("hover="):
			forced = int(str(a).substr(6))
	if forced >= 0:
		follow_mouse = false
		_set_hover(forced)
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("play="):
			# 自动出一张牌，验证「点击 -> play_card -> 刷新」这条链路
			var idx := int(str(a).substr(5))
			if idx >= 0 and idx < hand_cards.size():
				_on_card_picked(idx)
	_shot()


func _build_env() -> void:
	cam = Camera3D.new()
	cam.fov = 42.0
	cam.position = Vector3(0.0, 1.62, 3.15)
	add_child(cam)
	cam.look_at(Vector3(0.0, 0.40, -0.45))

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.028, 0.045, 0.04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.52, 0.58)
	env.ambient_light_energy = 0.55
	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	for i in range(1, 6):
		env.set_glow_level(i, 0.7)
	# 雾：桌面在远处淡进背景，不然远边会变成一条硬地平线
	env.fog_enabled = true
	env.fog_light_color = Color(0.028, 0.045, 0.04)
	env.fog_density = 0.035
	we.environment = env
	add_child(we)

	var key := DirectionalLight3D.new()
	key.light_energy = 0.9
	key.rotation_degrees = Vector3(-48.0, 28.0, 0.0)
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.35
	fill.light_color = Color(0.62, 0.75, 0.95)
	fill.rotation_degrees = Vector3(-12.0, -140.0, 0.0)
	add_child(fill)


func _build_table() -> void:
	var table := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60.0, 60.0)
	table.mesh = pm
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.055, 0.10, 0.085)
	tm.roughness = 0.92
	table.material_override = tm
	table.position = Vector3(0.0, 0.0, -1.0)
	add_child(table)


func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	var layer := Control.new()
	layer.name = "HUDRoot"
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(layer)

	# 庄家牌位：名字 + 本金条，放在正上方 —— 3D 里的牌在对面，数字也该在对面
	var plate := PanelContainer.new()
	plate.name = "DealerPlate"
	plate.position = Vector2(400, 14)
	plate.custom_minimum_size = Vector2(480, 74)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.05, 0.075, 0.065, 0.92)
	psb.border_color = Color("#3A5F4C")
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(8)
	psb.set_content_margin_all(10)
	plate.add_theme_stylebox_override("panel", psb)
	var pv := VBoxContainer.new()
	pv.name = "VBoxContainer"
	pv.add_theme_constant_override("separation", 6)
	plate.add_child(pv)
	var dname := Label.new()
	dname.name = "DealerName"
	dname.text = "庄家"
	dname.add_theme_font_size_override("font_size", 17)
	dname.add_theme_color_override("font_color", Color("#E8D9A8"))
	pv.add_child(dname)
	var dbar := ProgressBar.new()
	dbar.name = "DealerBank"
	dbar.custom_minimum_size = Vector2(0, 12)
	dbar.show_percentage = false
	dbar.max_value = 100.0
	dbar.value = 100.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#C9635A")
	fill.set_corner_radius_all(6)
	dbar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.10, 0.13, 0.12)
	bg.set_corner_radius_all(6)
	dbar.add_theme_stylebox_override("background", bg)
	pv.add_child(dbar)
	layer.add_child(plate)

	var top := Label.new()
	top.name = "Top"
	top.text = "阶段 1   |   第 1/6 场   |   回合 1"
	top.add_theme_font_size_override("font_size", 24)
	top.add_theme_color_override("font_color", Color("#E8D9A8"))
	top.position = Vector2(28, 18)
	layer.add_child(top)

	var stats := Label.new()
	stats.name = "Stats"
	stats.add_theme_font_size_override("font_size", 16)
	stats.add_theme_color_override("font_color", Color("#B9D6C6"))
	stats.position = Vector2(28, 92)
	layer.add_child(stats)

	var cash := Button.new()
	cash.name = "CashOut"
	cash.text = "收手"
	cash.position = Vector2(1150, 620)
	cash.custom_minimum_size = Vector2(100, 44)
	cash.pressed.connect(func() -> void: _cash_out())
	layer.add_child(cash)

	# 押注档位：1/2/3 各一颗按钮，显示倍率涨幅与成功率
	var bet_row := HBoxContainer.new()
	bet_row.name = "Bets"
	bet_row.position = Vector2(28, 600)
	bet_row.add_theme_constant_override("separation", 10)
	layer.add_child(bet_row)
	for b in [1, 2, 3]:
		var btn := Button.new()
		btn.name = "Bet%d" % b
		btn.custom_minimum_size = Vector2(150, 54)
		btn.pressed.connect(_select_bet.bind(b))
		bet_row.add_child(btn)

	# 骰子托盘（默认隐藏）：需要 ≤ N、十位、个位、结果
	var dice := PanelContainer.new()
	dice.name = "Dice"
	dice.position = Vector2(490, 250)
	dice.custom_minimum_size = Vector2(300, 120)
	dice.visible = false
	dice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.045, 0.07, 0.06, 0.94)
	dsb.border_color = Color("#3A5F4C")
	dsb.set_border_width_all(1)
	dsb.set_corner_radius_all(8)
	dsb.set_content_margin_all(10)
	dice.add_theme_stylebox_override("panel", dsb)
	var dv := VBoxContainer.new()
	dv.name = "VBoxContainer"
	dv.add_theme_constant_override("separation", 2)
	dice.add_child(dv)
	var need := Label.new()
	need.name = "Need"
	need.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	need.add_theme_font_size_override("font_size", 17)
	need.add_theme_color_override("font_color", Color("#B9D6C6"))
	dv.add_child(need)
	var digits := HBoxContainer.new()
	digits.name = "HBoxContainer"
	digits.alignment = BoxContainer.ALIGNMENT_CENTER
	digits.add_theme_constant_override("separation", 8)
	dv.add_child(digits)
	for n in ["Tens", "Units"]:
		var d := Label.new()
		d.name = n
		d.text = "0"
		d.add_theme_font_size_override("font_size", 44)
		digits.add_child(d)
	var verdict := Label.new()
	verdict.name = "Verdict"
	verdict.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	verdict.add_theme_font_size_override("font_size", 17)
	dv.add_child(verdict)
	layer.add_child(dice)

	var log := Label.new()
	log.name = "Log"
	log.position = Vector2(28, 128)
	log.custom_minimum_size = Vector2(520, 190)
	log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log.add_theme_font_size_override("font_size", 14)
	log.add_theme_color_override("font_color", Color("#8FB3A2"))
	layer.add_child(log)

	var hint := Label.new()
	hint.name = "Hint"
	hint.text = "手牌（3）· 鼠标移到牌上会抬起"
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color("#7FA08F"))
	hint.position = Vector2(28, 560)
	layer.add_child(hint)


func _deal() -> void:
	combat = Combat.new()
	combat.setup(GameData.PLAYER_STARTING_DECK.duplicate(true),
		GameData.PLAYER_START_BANKROLL, GameData.OPPONENTS[0])
	combat.state_changed.connect(func() -> void: _refresh.call_deferred())
	combat.message.connect(_on_combat_message)
	await _refresh()


# 从 combat 的手牌重建 3D 卡（异步烘焙，用代号防止两次刷新交错）
func _refresh() -> void:
	_gen += 1
	var my := _gen
	if combat == null:
		return
	# 清场
	for c in hand_cards:
		(c["root"] as Node).queue_free()
	hand_cards.clear()
	hover = -1
	for child in dealer_root.get_children():
		child.queue_free()

	# 手牌
	var hand: Array = combat.player.hand
	for i in hand.size():
		var node := await _make_card(hand[i])
		if my != _gen:
			node.queue_free()
			return
		var t := 0.0 if hand.size() == 1 else (float(i) / float(hand.size() - 1)) * 2.0 - 1.0
		var base := Vector3(t * SPACING, 0.44, 0.85 - absf(t) * 0.05)
		var rot := Vector3(-16.0, -t * 3.0, -t * 7.0)
		node.position = base
		node.rotation_degrees = rot
		hand_root.add_child(node)
		var sh := _add_shadow(hand_root, base.x, base.z)
		hand_cards.append({"root": node, "base_pos": base, "base_rot": rot,
			"data": hand[i], "tex": _last_bake, "shadow": sh})
	if my != _gen:
		return

	# 庄家（明牌位，这里全显示出来）
	var dhand: Array = combat.dealer.hand
	for i in dhand.size():
		var node := await _make_card(dhand[i])
		if my != _gen:
			node.queue_free()
			return
		var t := 0.0 if dhand.size() == 1 else (float(i) / float(dhand.size() - 1)) * 2.0 - 1.0
		node.position = Vector3(t * 0.46, 0.92, -1.70)
		node.scale = Vector3(0.70, 0.70, 0.70)
		node.rotation_degrees = Vector3(-40.0, -t * 4.0, -t * 6.0)
		dealer_root.add_child(node)
		_add_shadow(dealer_root, t * 0.46, -1.70)
	if my != _gen:
		return
	_refresh_hud()


func _refresh_hud() -> void:
	if hud == null or combat == null:
		return
	var layer := hud.get_node_or_null("HUDRoot")
	if layer == null:
		return
	var top := layer.get_node_or_null("Top") as Label
	if top != null:
		top.text = "阶段 1   |   第 %d/6 场   |   回合 %d" % [1, combat.round_index]
	var bets := layer.get_node_or_null("Bets")
	if bets != null:
		for b in [1, 2, 3]:
			var btn := bets.get_node_or_null("Bet%d" % b) as Button
			if btn == null:
				continue
			var gain: int = [1, 3, 6][b - 1]
			btn.text = "押 %d  倍率 +%d  成功率 %d%%%s" % [b, gain, _bet_success(b), "   ◀" if b == bet else ""]
	var plate := layer.get_node_or_null("DealerPlate")
	if plate != null:
		var dn := plate.get_node_or_null("VBoxContainer/DealerName") as Label
		if dn != null:
			dn.text = "%s   本金 %d/%d" % [combat.dealer.display_name,
				combat.dealer.bankroll, combat.dealer.max_bankroll]
		var db := plate.get_node_or_null("VBoxContainer/DealerBank") as ProgressBar
		if db != null:
			db.max_value = maxf(1.0, float(combat.dealer.max_bankroll))
			db.value = float(combat.dealer.bankroll)
	var stats := layer.get_node_or_null("Stats") as Label
	if stats != null:
		stats.text = "本金 %d/%d    筹码 %d    倍率 ×%s    庄家本金 %d    押注 %d" % [
			combat.player.bankroll, combat.player.max_bankroll,
			combat.player.chips,
			str(snapped(combat.player.multiplier, 0.1)),
			combat.dealer.bankroll,
			bet,
		]


func _on_combat_message(text: String) -> void:
	# 和 2D 版共用同一条过滤规则（设置里的「战斗日志：全部 / 只显示关键」）
	if not Settings.log_allows(text):
		return
	_log_lines.append(text)
	while _log_lines.size() > 6:
		_log_lines.pop_front()
	var log := hud.get_node_or_null("HUDRoot/Log") as Label
	if log != null:
		log.text = "\n".join(_log_lines)


func _play(index: int) -> void:
	if combat == null or not combat.player_turn_active or combat.finished:
		return
	if _dice_rolling:
		return
	# 出牌动画：把这张卡从手牌里摘出来，交给 _animate_play 飞出去；
	# 不摘的话 _refresh() 会把它连同整排一起 queue_free
	var flyer: Node3D = null
	var fly_from := Vector3.ZERO
	var fly_rot := Vector3.ZERO
	if index < hand_cards.size():
		var pick: Dictionary = hand_cards[index]
		flyer = pick["root"] as Node3D
		fly_from = pick["base_pos"]
		fly_rot = pick["base_rot"]
		hand_root.remove_child(flyer)
		hand_cards.remove_at(index)

	# UI 先掷骰、把同一个点数交给战斗判定 —— 骰子不是陪演
	var roll := _rng.randf()
	combat.forced_bet_roll = roll
	combat.play_card(index, bet)
	if combat.finished:
		return
	print("BET bet=", bet, " chance=", combat.last_bet_chance,
		" roll=", combat.last_bet_roll, " busted=", combat.last_bet_busted)
	var target := int(round((1.0 - combat.last_bet_chance) * 100.0))
	await _dice_anim(roll, target)
	await _refresh()
	if flyer != null:
		await _animate_play(flyer, fly_from, fly_rot)
		if not "flyhold" in OS.get_cmdline_user_args():
			await _dissolve(flyer)


# 出牌：飞向桌心、压平、缩一档
func _animate_play(node: Node3D, from: Vector3, from_rot: Vector3) -> void:
	hand_root.add_child(node)
	node.position = from
	node.rotation_degrees = from_rot
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(node, "position", Vector3(0.0, 0.60, 0.55), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "rotation_degrees", Vector3(-72.0, 0.0, 0.0), 0.24)
	tw.tween_property(node, "scale", Vector3(0.72, 0.72, 0.72), 0.24)
	await tw.finished


# 消散：缩到 0 再释放（shader 材质不方便直接淡出，用缩放代替）
func _dissolve(node: Node3D) -> void:
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector3(0.02, 0.02, 0.02), 0.12)
	await tw.finished
	node.queue_free()


# 押注档位：切换后刷新按钮文字与底栏提示
func _select_bet(b: int) -> void:
	bet = b
	_refresh_hud()


func _bet_success(b: int) -> int:
	if combat == null:
		return 0
	return int(round((1.0 - combat.player.next_bust_chance(b)) * 100.0))


func _paint_dice(value: int, target: int, busted: bool) -> void:
	var root := hud.get_node_or_null("HUDRoot/Dice") as Control
	if root == null:
		return
	var v := clampi(value, 0, 99)
	(root.get_node("VBoxContainer/HBoxContainer/Tens") as Label).text = str(v / 10)
	(root.get_node("VBoxContainer/HBoxContainer/Units") as Label).text = str(v % 10)
	var col := Color("#D2685A") if v > target else Color("#7ED8A0")
	(root.get_node("VBoxContainer/HBoxContainer/Tens") as Label).add_theme_color_override("font_color", col)
	(root.get_node("VBoxContainer/HBoxContainer/Units") as Label).add_theme_color_override("font_color", col)
	var verdict := root.get_node("VBoxContainer/Verdict") as Label
	if busted:
		verdict.text = "爆了"
		verdict.add_theme_color_override("font_color", Color("#D2685A"))
	else:
		verdict.text = "成功" if value <= target else "???"


# 缓出计数（和 2D 版同一条曲线：1 - pow(1-p, 2.6)）
func _dice_anim(roll: float, target: int) -> void:
	var root := hud.get_node_or_null("HUDRoot/Dice") as Control
	if root == null:
		return
	_dice_rolling = true
	root.visible = true
	(root.get_node("VBoxContainer/Need") as Label).text = "需要 ≤ %d" % target
	(root.get_node("VBoxContainer/Verdict") as Label).text = ""
	var dur := 0.0 if _fast_anim else 1150.0
	var t0 := Time.get_ticks_msec()
	var shown := -1
	while true:
		var p := 1.0 if dur <= 0.0 else clampf(float(Time.get_ticks_msec() - t0) / dur, 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - p, 2.6)
		var now := int(round(roll * 100.0 * eased))
		if now != shown:
			shown = now
			_paint_dice(now, target, false)
		if p >= 1.0:
			break
		await get_tree().process_frame
	_paint_dice(int(round(roll * 100.0)), target, combat.last_bet_busted)
	_dice_rolling = false
	if "dicehold" in OS.get_cmdline_user_args():
		return
	if not _fast_anim:
		await get_tree().create_timer(Settings.t(0.35)).timeout
	root.visible = false


func _cash_out() -> void:
	if combat == null or combat.finished:
		return
	combat.end_player_turn()
	await _refresh()


# ------------------------------------------------------------
#  交互：悬停抬起 + 邻牌让位 + 点击
# ------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	for root in [hand_root, dealer_root]:
		for child in root.get_children():
			for sub in child.get_children():
				if sub is MeshInstance3D and sub.material_override is ShaderMaterial:
					var m := sub.material_override as ShaderMaterial
					if m.shader == FOIL_3D:
						m.set_shader_parameter("cam_pos", cam.global_position)
						m.set_shader_parameter("light_pos",
							child.global_position + Vector3(0.0, 0.7, 1.1))
						m.set_shader_parameter("uTime", _t)
	if follow_mouse:
		_set_hover(_index_at(get_viewport().get_mouse_position()))


func _index_at(screen_pos: Vector2) -> int:
	var best := -1
	var best_d := 1e9
	for i in hand_cards.size():
		var root := hand_cards[i]["root"] as Node3D
		var p := cam.unproject_position(root.global_position)
		# 卡在屏幕上大约 200px 高，用它的 0.42 倍当命中半径
		var limit := 96.0
		var d := p.distance_to(screen_pos)
		if d < limit and d < best_d:
			best_d = d
			best = i
	return best


func _set_hover(index: int) -> void:
	if index >= hand_cards.size():
		return
	if index == hover:
		if index >= 0:
			_apply_tilt(index)
		return
	hover = index
	_relayout()


func _relayout() -> void:
	for i in hand_cards.size():
		var shift := 0.0
		if hover >= 0 and i != hover:
			var d := i - hover
			var ring := absi(d)
			var dir := signf(float(d))
			if ring == 1:
				shift = dir * SPREAD
			elif ring == 2:
				shift = dir * SPREAD * 0.5
		_animate(i, i == hover, shift)


func _animate(i: int, lifted: bool, shift: float) -> void:
	var c: Dictionary = hand_cards[i]
	var root := c["root"] as Node3D
	var base: Vector3 = c["base_pos"]
	var rot: Vector3 = c["base_rot"]
	if _tweens.has(i) and (_tweens[i] as Tween).is_valid():
		(_tweens[i] as Tween).kill()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var dur := maxf(0.02, Settings.t(LIFT_TWEEN))
	var target := base + Vector3(shift, LIFT if lifted else 0.0, 0.05 if lifted else 0.0)
	tw.tween_property(root, "position", target, dur)
	tw.tween_property(root, "scale", Vector3.ONE * (LIFT_SCALE if lifted else 1.0), dur)
	tw.tween_property(root, "rotation_degrees", rot + Vector3(0.0, 0.0, shift * 14.0), dur)
	_tweens[i] = tw


func _apply_tilt(i: int) -> void:
	var root := hand_cards[i]["root"] as Node3D
	var p := cam.unproject_position(root.global_position)
	var rel := (get_viewport().get_mouse_position() - p) / 160.0
	rel = rel.clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0))
	var rot: Vector3 = hand_cards[i]["base_rot"]
	root.rotation_degrees = rot + Vector3(-rel.y * HOVER_TILT, rel.x * HOVER_TILT, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var e := event as InputEventMouseButton
		if e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			var i := _index_at(get_viewport().get_mouse_position())
			if i >= 0:
				_on_card_picked(i)
				get_viewport().set_input_as_handled()


func _on_card_picked(i: int) -> void:
	var data: Dictionary = hand_cards[i]["data"]
	print("PICKED ", i, " ", GameData.card_name(data))
	var hint := hud.get_node("HUDRoot").get_node_or_null("Hint") as Label
	if hint != null:
		hint.text = "出牌：%s" % GameData.card_name(data)
	_play(i)


# ------------------------------------------------------------
#  卡与材质
# ------------------------------------------------------------

var _last_bake: ImageTexture


func _make_card(data: Dictionary) -> Node3D:
	var root := Node3D.new()

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(CARD_W, CARD_H, THICK)
	body.mesh = bm
	var side := ShaderMaterial.new()
	side.shader = SIDE_3D
	body.material_override = side
	root.add_child(body)

	var face := MeshInstance3D.new()
	face.mesh = _rounded_face_mesh()
	face.material_override = await _foil_mat(data)
	face.position = Vector3(0.0, 0.0, THICK * 0.5 + 0.0015)
	root.add_child(face)

	return root


# 桌面上的接触阴影。必须挂在根节点上而不是卡节点上：卡是立着的（绕 X -16°），
# 挂成子节点阴影会跟着立起来，看起来像贴在卡脚上的一团黑。
func _add_shadow(parent: Node3D, x: float, z: float) -> MeshInstance3D:
	var sh := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(CARD_W * 1.15, CARD_H * 0.34)
	sh.mesh = qm
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = _shadow_texture()
	sm.albedo_color = Color(0.0, 0.0, 0.0, 0.5)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	sh.material_override = sm
	sh.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	sh.position = Vector3(x, 0.008, z)
	parent.add_child(sh)
	return sh


# 64×64 径向渐变（中间不透明、边上透明），只生成一次
func _shadow_texture() -> ImageTexture:
	if _shadow_tex != null:
		return _shadow_tex
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var u := (float(x) + 0.5) / float(n) * 2.0 - 1.0
			var v := (float(y) + 0.5) / float(n) * 2.0 - 1.0
			var d := sqrt(u * u + v * v)
			var a := clampf(1.0 - smoothstep(0.25, 1.0, d), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_shadow_tex = ImageTexture.create_from_image(img)
	return _shadow_tex


func _outline() -> Array[Vector2]:
	var r := CARD_W * RADIUS_RATIO
	var hw := CARD_W * 0.5
	var hh := CARD_H * 0.5
	var pts: Array[Vector2] = []
	var corners := [
		Vector2(hw - r, hh - r), Vector2(-hw + r, hh - r),
		Vector2(-hw + r, -hh + r), Vector2(hw - r, -hh + r),
	]
	var start := [0.0, PI * 0.5, PI, PI * 1.5]
	for c in 4:
		var center: Vector2 = corners[c]
		for s in 11:
			var a: float = start[c] + (PI * 0.5) * (float(s) / 10.0)
			pts.append(center + Vector2(cos(a), sin(a)) * r)
	return pts


func _rounded_face_mesh() -> ArrayMesh:
	var pts := _outline()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		for pair in [[a, Vector2(a.x / CARD_W + 0.5, 1.0 - (a.y / CARD_H + 0.5))],
				[b, Vector2(b.x / CARD_W + 0.5, 1.0 - (b.y / CARD_H + 0.5))],
				[Vector2.ZERO, Vector2(0.5, 0.5)]]:
			st.set_normal(Vector3(0, 0, 1))
			st.set_uv(pair[1])
			st.add_vertex(Vector3(pair[0].x, pair[0].y, 0.0))
	return st.commit()


func _foil_mat(data: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FOIL_3D
	mat.set_shader_parameter("art_rect", Vector4(0, 0, 1, 1))
	mat.set_shader_parameter("scope", 0.0)
	mat.set_shader_parameter("card_tex", await _bake(data))
	# 手牌上不要格纹：只留柔光 + 卡缘反光（和图鉴大卡区分）
	mat.set_shader_parameter("intensity", 0.30)
	mat.set_shader_parameter("exposure", 0.92)
	mat.set_shader_parameter("spacing1", 0.99)
	mat.set_shader_parameter("spacing2", 0.99)
	mat.set_shader_parameter("grating2", 0.0)
	mat.set_shader_parameter("star_intensity", 0.18)
	mat.set_shader_parameter("glitter_density", 0.0)
	return mat


func _bake(data: Dictionary) -> ImageTexture:
	var bv := SubViewport.new()
	bv.size = Vector2i(BAKE_PX, int(round(BAKE_PX * float(CardView.CARD_H) / float(CardView.CARD_W))))
	bv.transparent_bg = true
	bv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	bv.disable_3d = true
	add_child(bv)

	var view := CardView.new(null)
	var ctrl: Control = view.make_card(data, Callable(), Callable(), 1.0)
	var was_square: bool = CardView.square_corners
	CardView.square_corners = true
	ctrl.size = Vector2(CardView.CARD_W, CardView.CARD_H)
	var k := bv.size.x / float(CardView.CARD_W)
	ctrl.scale = Vector2(k, k)
	ctrl.position = Vector2.ZERO
	bv.add_child(ctrl)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := bv.get_texture().get_image()
	CardView.square_corners = was_square
	bv.queue_free()
	return ImageTexture.create_from_image(img)


func _shot() -> void:
	if not ("shot3d" in OS.get_cmdline_user_args()):
		return
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://shot.png")
	print("SHOT_SAVED hand=%d hover=%d" % [hand_cards.size(), hover])
	get_tree().quit()
