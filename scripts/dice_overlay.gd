extends Node
## 骰子演出：双十面骰（2d10）3D 翻滚、十位先落定制造悬念、个位落定揭晓结果。
##
## 判定本身在 Combat.play_card 里早就结算完了，这里只负责「把已经发生的事演清楚」——
## 数字必须和结果一致，所以它只读 combat.last_bet_chance / last_bet_roll / last_bet_busted。

const UiTheme = preload("res://scripts/ui_theme.gd")

const C_GOLD := Color("#DFB45A")
const C_OK := Color("#32D486")
const C_BAD := Color("#E03A2E")

const FADE_IN := 0.10
const ROLL := 1.20
const HOLD := 0.35
const FADE_OUT := 0.15
const SKIP_AFTER := 0.30   # 滚动这么久之后，点一下就直接落定
const TENS_LOCK_P := 0.56  # 十位骰在总滚动进度的 56% 处先落定，留足个位悬念

var tray: PanelContainer
var tens_die: Control
var units_die: Control
var result_label: Label
var juice: Node
var shake: Callable

# autoload 由 main 注入：--headless --script 这类模式下，运行时 load 的脚本
# 看不到全局 autoload 名，直接写它们的名字会解析失败。
var settings: Object
var game_data: Object
var sfx: Object

var rolling := false
var skip := false
var start_ms := 0

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func setup(tray_: PanelContainer, tens: Control, units: Control, result: Label,
		juice_: Node, shake_: Callable, settings_: Object, game_data_: Object, sfx_: Object) -> void:
	tray = tray_
	tens_die = tens
	units_die = units
	result_label = result
	juice = juice_
	shake = shake_
	settings = settings_
	game_data = game_data_
	sfx = sfx_


# 掷出值 ≤ 成功率就是成功。演出顺序：
#   1. 托盘淡入，「需要 ≤ 65」先亮出来 —— 目标必须在数字之前，玩家才有得猜
#   2. 双十面骰抛起翻滚：十位骰先落定并弹出金圈；个位骰继续旋转制造悬念
#   3. 落定：个位骰扣桌、双骰染色（翡翠绿 / 绯红）、补上结果文字、停 0.35 秒
#   4. 淡出
func play(combat: Object, bet: int = 1) -> void:
	if tray == null or combat == null:
		return
	if not bool(settings.dice_enabled(bet)):
		return
	var chance: float = combat.last_bet_chance
	var roll: float = combat.last_bet_roll
	var busted: bool = combat.last_bet_busted
	var rate := clampf(1.0 - chance, 0.0, 1.0)
	var target := int(round(rate * 100.0))
	# roll ∈ [0,1) 是爆率，翻成「掷出值」：越小越成功，正好和成功率对齐
	var value := int(game_data.dice_point(roll))
	var tens_final := value / 10
	var units_final := value % 10

	tray.visible = true
	tray.modulate = Color(1, 1, 1, 0)
	var tray_sb := UiTheme.make_box(
		UiTheme.c("dice_tray_bg", Color(0.03, 0.06, 0.05, 0.96)),
		UiTheme.c("dice_tray_border", C_GOLD),
		int(UiTheme.v("modal_radius", 18)),
		2
	)
	tray_sb.set_content_margin_all(14)
	tray.add_theme_stylebox_override("panel", tray_sb)
	sfx.play("dice")
	var fade := create_tween()
	fade.tween_property(tray, "modulate:a", 1.0, float(settings.t(FADE_IN)))

	# 目标先上屏，初始化双十面骰姿态与随机旋转轴
	result_label.text = "需要 ≤ %d" % target
	result_label.add_theme_color_override("font_color", UiTheme.c("accent", C_GOLD))
	_reset_die(tens_die)
	_reset_die(units_die)

	var tens_start := _rand_basis()
	var units_start := _rand_basis()
	var tens_axis := Vector3(_rng.randf_range(0.7, 1.3), _rng.randf_range(1.4, 2.1), _rng.randf_range(-0.9, 0.9)).normalized()
	var units_axis := Vector3(_rng.randf_range(-1.3, -0.7), _rng.randf_range(1.6, 2.3), _rng.randf_range(-0.9, 0.9)).normalized()
	var tens_target: Basis = tens_die.target_basis_for_digit(tens_final)
	var units_target: Basis = units_die.target_basis_for_digit(units_final)

	rolling = true
	skip = false
	start_ms = Time.get_ticks_msec()
	var dur := maxf(float(settings.t(ROLL)) * 1000.0, 1.0)
	var tens_locked := false
	var tens_lock_p := TENS_LOCK_P

	while true:
		var p := clampf(float(Time.get_ticks_msec() - start_ms) / dur, 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - p, 2.6)
		var now := int(round(float(value) * eased))

		# 保持 digit 单调递增供逻辑/测试读取，同时驱动 3D 十面骰翻滚
		if p < tens_lock_p:
			var tp := clampf(p / tens_lock_p, 0.0, 1.0)
			var spin_ang := (1.0 - pow(1.0 - tp, 2.2)) * 13.5
			var spin_rot := Basis(tens_axis, spin_ang) * tens_start
			tens_die.rot = _slerp_basis(spin_rot, tens_target, smoothstep(0.55, 1.0, tp))
			tens_die.air_height = sin(tp * PI) * 0.92
			tens_die.digit = now / 10
			tens_die.queue_redraw()
		else:
			if not tens_locked:
				tens_locked = true
				tens_die.snap_to_digit(tens_final)
				tens_die.air_height = 0.0
				tens_die.state_tone = "gold"
			var dt_t := (p - tens_lock_p) / maxf(1.0 - tens_lock_p, 0.01)
			tens_die.ring_progress = clampf(dt_t * 1.4, 0.0, 1.0) if dt_t < 0.72 else -1.0
			tens_die.flash_amount = maxf(0.0, 1.0 - dt_t * 2.0) * 0.70
			tens_die.die_scale = 1.0 + sin(clampf(dt_t * 2.0, 0.0, 1.0) * PI) * 0.16
			tens_die.digit = now / 10
			tens_die.queue_redraw()

		var up := clampf(p / 0.96, 0.0, 1.0)
		var u_ang := (1.0 - pow(1.0 - up, 2.0)) * 19.5
		var u_rot := Basis(units_axis, u_ang) * units_start
		units_die.rot = _slerp_basis(u_rot, units_target, smoothstep(0.64, 1.0, up))
		units_die.air_height = sin(up * PI) * 1.0
		units_die.digit = now % 10
		units_die.queue_redraw()

		if p >= 1.0 or skip:
			break
		await get_tree().process_frame

	rolling = false
	skip = false

	# 落定：摆正双骰、染色（绿/红）、弹出波纹与结果文字
	var tone := "bad" if busted else "ok"
	tens_die.snap_to_digit(tens_final)
	units_die.snap_to_digit(units_final)
	tens_die.air_height = 0.0
	units_die.air_height = 0.0
	tens_die.state_tone = tone
	units_die.state_tone = tone
	tens_die.ring_progress = -1.0
	units_die.ring_progress = 0.0
	units_die.flash_amount = 0.80
	tens_die.die_scale = 1.12
	units_die.die_scale = 1.18
	tens_die.queue_redraw()
	units_die.queue_redraw()

	if not busted:
		shake.call(2.0)
	result_label.text = "掷出 %02d ／ 需要 ≤ %d　%s" % [value, target, "爆 了" if busted else "成 功"]
	result_label.add_theme_color_override("font_color", UiTheme.c("danger", C_BAD) if busted else UiTheme.c("safe", C_OK))

	# 落定冲击波纹与弹性回弹（吃停留时长）
	var hold_s := float(settings.t(HOLD))
	var settle_tw := create_tween()
	settle_tw.tween_method(func(w: float) -> void:
		if not is_instance_valid(units_die):
			return
		units_die.ring_progress = w
		units_die.flash_amount = (1.0 - w) * 0.80
		units_die.die_scale = lerpf(1.18, 1.0, w)
		tens_die.die_scale = lerpf(1.12, 1.0, w)
		tens_die.queue_redraw()
		units_die.queue_redraw()
	, 0.0, 1.0, minf(hold_s, 0.28))
	await get_tree().create_timer(hold_s).timeout

	var out := create_tween()
	out.tween_property(tray, "modulate:a", 0.0, float(settings.t(FADE_OUT)))
	await out.finished
	tray.visible = false


func _reset_die(die: Control) -> void:
	die.state_tone = ""
	die.air_height = 0.0
	die.ring_progress = -1.0
	die.flash_amount = 0.0
	die.die_scale = 1.0
	die.snap_to_digit(0)


func _rand_basis() -> Basis:
	return Basis(Vector3.RIGHT, _rng.randf_range(0.0, TAU)) * Basis(Vector3.UP, _rng.randf_range(0.0, TAU))


static func _slerp_basis(a: Basis, b: Basis, weight: float) -> Basis:
	var qa := Quaternion(a).normalized()
	var qb := Quaternion(b).normalized()
	return Basis(qa.slerp(qb, clampf(weight, 0.0, 1.0))).orthonormalized()


# 滚动中途点击 / 空格 = 直接落定（不点就看完整 1.2 秒）
func _input(event: InputEvent) -> void:
	if not rolling:
		return
	var clicked: bool = event is InputEventMouseButton and event.pressed \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	var keyed: bool = event is InputEventKey and event.pressed \
		and not (event as InputEventKey).echo \
		and ((event as InputEventKey).keycode == KEY_SPACE or (event as InputEventKey).keycode == KEY_ENTER)
	if not (clicked or keyed):
		return
	# 吞掉这一下，别让同一个点击再去打牌
	get_viewport().set_input_as_handled()
	if Time.get_ticks_msec() - start_ms >= int(float(settings.t(SKIP_AFTER)) * 1000.0):
		skip = true
