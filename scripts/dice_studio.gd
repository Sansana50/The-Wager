extends Control
## 判定骰子样品工坊（双十面骰 2d10 结算动画原型）。
##
## 用途：在正式接入战斗前，先独立预览黑金沙龙风格的「十位 + 个位」十面骰
## 3D 翻滚、十位先落定制造悬念、个位落定结算的完整演出效果。
## 支持命令行截图参数：-- shot_rolling / shot_tens / shot_ok / shot_bust

const UiTheme = preload("res://scripts/ui_theme.gd")
const D10Die = preload("res://scripts/d10_die.gd")

const TENS_LOCK_T := 0.56
const UNITS_LOCK_T := 0.92
const TOTAL_ROLL_T := 1.05

var _tens_die: D10Die
var _units_die: D10Die
var _tray: PanelContainer
var _result_lbl: Label
var _sub_lbl: Label
var _speed_scale: float = 1.0
var _speed_btns: Dictionary = {}

var _playing := false
var _elapsed := 0.0
var _target := 65
var _value := 47
var _tens_locked := false
var _units_locked := false
var _rng := RandomNumberGenerator.new()

var _tens_start_rot := Basis.IDENTITY
var _units_start_rot := Basis.IDENTITY
var _tens_axis := Vector3(1.2, 1.9, 0.7).normalized()
var _units_axis := Vector3(-0.9, 2.2, -1.1).normalized()


func _ready() -> void:
	_rng.randomize()
	UiTheme.add_background(self)
	_build_ui()

	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_handle_shot_args(args)
	else:
		# 打开工坊时自动演示一次压线成功
		_start_roll(64, 65)


func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 18)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(root)

	# 标题
	var title := Label.new()
	title.text = "十面骰判定动画样品（2d10 黑金沙龙版）"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", UiTheme.c("accent_hi"))
	root.add_child(title)

	var desc := Label.new()
	desc.text = "左：十位骰（先落定，制造悬念）　　右：个位骰（后落定，揭晓胜负）"
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.add_theme_font_size_override("font_size", 14)
	desc.add_theme_color_override("font_color", UiTheme.c("text_dim"))
	root.add_child(desc)

	# 赌桌骰盘托盘
	var center := CenterContainer.new()
	center.custom_minimum_size = Vector2(0, 280)
	root.add_child(center)

	_tray = PanelContainer.new()
	_tray.custom_minimum_size = Vector2(360, 232)
	var tray_box := UiTheme.make_box(
		UiTheme.c("panel_card", Color(0.03, 0.064, 0.052, 0.96)),
		UiTheme.c("accent"),
		18,
		2
	)
	tray_box.set_content_margin_all(20)
	_tray.add_theme_stylebox_override("panel", tray_box)
	center.add_child(_tray)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 8)
	_tray.add_child(vb)

	var dice_row := HBoxContainer.new()
	dice_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dice_row.add_theme_constant_override("separation", 28)
	vb.add_child(dice_row)

	# 十位骰 + 标签
	var tens_col := VBoxContainer.new()
	tens_col.alignment = BoxContainer.ALIGNMENT_CENTER
	tens_col.add_theme_constant_override("separation", 2)
	dice_row.add_child(tens_col)

	_tens_die = D10Die.new()
	_tens_die.role = "tens"
	_tens_die.custom_minimum_size = Vector2(124, 130)
	tens_col.add_child(_tens_die)

	var tens_tag := Label.new()
	tens_tag.text = "十位 (×10)"
	tens_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tens_tag.add_theme_font_size_override("font_size", 12)
	tens_tag.add_theme_color_override("font_color", UiTheme.c("text_dim"))
	tens_col.add_child(tens_tag)

	# 个位骰 + 标签
	var units_col := VBoxContainer.new()
	units_col.alignment = BoxContainer.ALIGNMENT_CENTER
	units_col.add_theme_constant_override("separation", 2)
	dice_row.add_child(units_col)

	_units_die = D10Die.new()
	_units_die.role = "units"
	_units_die.custom_minimum_size = Vector2(124, 130)
	units_col.add_child(_units_die)

	var units_tag := Label.new()
	units_tag.text = "个位 (×1)"
	units_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	units_tag.add_theme_font_size_override("font_size", 12)
	units_tag.add_theme_color_override("font_color", UiTheme.c("text_dim"))
	units_col.add_child(units_tag)

	_result_lbl = Label.new()
	_result_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_lbl.add_theme_font_size_override("font_size", 18)
	_result_lbl.add_theme_color_override("font_color", UiTheme.c("accent_hi"))
	vb.add_child(_result_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.add_theme_font_size_override("font_size", 12)
	_sub_lbl.add_theme_color_override("font_color", UiTheme.c("text_dim"))
	_sub_lbl.text = "点击下方按钮重播不同判定结果"
	vb.add_child(_sub_lbl)

	# 控制栏
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	root.add_child(btn_row)

	btn_row.add_child(_make_btn("压线成功 (64 / ≤65)", func() -> void: _start_roll(64, 65)))
	btn_row.add_child(_make_btn("稳妥过关 (23 / ≤80)", func() -> void: _start_roll(23, 80)))
	btn_row.add_child(_make_btn("惊险爆骰 (68 / ≤65)", func() -> void: _start_roll(68, 65)))
	btn_row.add_child(_make_btn("随机掷骰", func() -> void:
		var t := _rng.randi_range(35, 85)
		var v := _rng.randi_range(1, 99)
		_start_roll(v, t)
	))

	# 倍速栏
	var spd_row := HBoxContainer.new()
	spd_row.alignment = BoxContainer.ALIGNMENT_CENTER
	spd_row.add_theme_constant_override("separation", 8)
	root.add_child(spd_row)

	var spd_lbl := Label.new()
	spd_lbl.text = "播放倍速："
	spd_lbl.add_theme_font_size_override("font_size", 13)
	spd_lbl.add_theme_color_override("font_color", UiTheme.c("text_dim"))
	spd_row.add_child(spd_lbl)

	for s in [0.4, 0.75, 1.0, 1.5]:
		var b := _make_btn("%sx" % str(s), func() -> void: _set_speed(s))
		b.custom_minimum_size = Vector2(64, 32)
		_speed_btns[s] = b
		spd_row.add_child(b)
	_set_speed(1.0)


func _make_btn(label: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.custom_minimum_size = Vector2(150, 38)
	btn.add_theme_font_size_override("font_size", 14)
	var normal := UiTheme.make_box(Color("#12241D"), UiTheme.c("accent_lo"), 8, 1)
	var hover := UiTheme.make_box(Color("#1B362C"), UiTheme.c("accent"), 8, 2)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_color_override("font_color", UiTheme.c("text"))
	btn.pressed.connect(cb)
	return btn


func _set_speed(s: float) -> void:
	_speed_scale = s
	for k in _speed_btns.keys():
		var b: Button = _speed_btns[k]
		b.modulate = UiTheme.c("accent_hi") if is_equal_approx(float(k), s) else Color(0.78, 0.82, 0.80)


func _start_roll(value: int, target: int) -> void:
	_value = clampi(value, 1, 99)
	_target = clampi(target, 1, 99)
	_elapsed = 0.0
	_playing = true
	_tens_locked = false
	_units_locked = false

	_tens_die.state_tone = ""
	_units_die.state_tone = ""
	_tens_die.ring_progress = -1.0
	_units_die.ring_progress = -1.0
	_tens_die.flash_amount = 0.0
	_units_die.flash_amount = 0.0
	_tens_die.die_scale = 1.0
	_units_die.die_scale = 1.0

	_tens_start_rot = Basis(Vector3.RIGHT, _rng.randf_range(0.0, TAU)) * Basis(Vector3.UP, _rng.randf_range(0.0, TAU))
	_units_start_rot = Basis(Vector3.RIGHT, _rng.randf_range(0.0, TAU)) * Basis(Vector3.UP, _rng.randf_range(0.0, TAU))
	_tens_axis = Vector3(_rng.randf_range(0.7, 1.3), _rng.randf_range(1.4, 2.1), _rng.randf_range(-0.9, 0.9)).normalized()
	_units_axis = Vector3(_rng.randf_range(-1.3, -0.7), _rng.randf_range(1.6, 2.3), _rng.randf_range(-0.9, 0.9)).normalized()

	_result_lbl.text = "需要 ≤ %d" % _target
	_result_lbl.add_theme_color_override("font_color", UiTheme.c("accent"))
	_sub_lbl.text = "掷骰中..."


func _process(delta: float) -> void:
	if not _playing:
		return
	_elapsed += delta * _speed_scale
	_apply_animation_at(_elapsed)


func _apply_animation_at(t: float) -> void:
	var tens_digit := _value / 10
	var units_digit := _value % 10
	var busted := _value > _target

	# ---- 十位骰 ----
	if t < TENS_LOCK_T:
		var p := clampf(t / TENS_LOCK_T, 0.0, 1.0)
		var spin_ang := (1.0 - pow(1.0 - p, 2.2)) * 13.5
		var spin_rot := Basis(_tens_axis, spin_ang) * _tens_start_rot
		var target_rot := _tens_die.target_basis_for_digit(tens_digit)
		var blend := smoothstep(0.55, 1.0, p)
		_tens_die.rot = _slerp_basis(spin_rot, target_rot, blend)
		_tens_die.air_height = sin(p * PI) * 0.95
		_tens_die.queue_redraw()
	else:
		if not _tens_locked:
			_tens_locked = true
			_tens_die.snap_to_digit(tens_digit)
			_tens_die.air_height = 0.0
			_tens_die.state_tone = "gold"
			_sub_lbl.text = "十位落定：%d_　（个位仍在滚...）" % tens_digit
		var dt_lock := t - TENS_LOCK_T
		_tens_die.ring_progress = clampf(dt_lock / 0.36, 0.0, 1.0) if dt_lock < 0.36 else -1.0
		_tens_die.flash_amount = maxf(0.0, 1.0 - dt_lock / 0.22) * 0.75
		_tens_die.die_scale = 1.0 + sin(clampf(dt_lock / 0.22, 0.0, 1.0) * PI) * 0.16
		_tens_die.queue_redraw()

	# ---- 个位骰 ----
	if t < UNITS_LOCK_T:
		var p := clampf(t / UNITS_LOCK_T, 0.0, 1.0)
		var spin_ang := (1.0 - pow(1.0 - p, 2.0)) * 19.5
		var spin_rot := Basis(_units_axis, spin_ang) * _units_start_rot
		var target_rot := _units_die.target_basis_for_digit(units_digit)
		var blend := smoothstep(0.66, 1.0, p)
		_units_die.rot = _slerp_basis(spin_rot, target_rot, blend)
		_units_die.air_height = sin(p * PI) * 1.0
		_units_die.queue_redraw()
	else:
		if not _units_locked:
			_units_locked = true
			_units_die.snap_to_digit(units_digit)
			_units_die.air_height = 0.0
			var tone := "bad" if busted else "ok"
			_tens_die.state_tone = tone
			_units_die.state_tone = tone
			_result_lbl.text = "掷出 %02d ／ 需要 ≤ %d　%s" % [_value, _target, "爆 了" if busted else "成 功"]
			_result_lbl.add_theme_color_override("font_color", UiTheme.c("danger") if busted else UiTheme.c("safe"))
			_sub_lbl.text = "十位 %d ＋ 个位 %d" % [tens_digit, units_digit]
		var dt_u := t - UNITS_LOCK_T
		_units_die.ring_progress = clampf(dt_u / 0.38, 0.0, 1.0) if dt_u < 0.38 else -1.0
		_units_die.flash_amount = maxf(0.0, 1.0 - dt_u / 0.24) * 0.85
		_units_die.die_scale = 1.0 + sin(clampf(dt_u / 0.24, 0.0, 1.0) * PI) * 0.18
		_tens_die.queue_redraw()
		_units_die.queue_redraw()

	if t >= UNITS_LOCK_T + 0.45:
		_playing = false
		_tens_die.ring_progress = -1.0
		_units_die.ring_progress = -1.0
		_tens_die.flash_amount = 0.0
		_units_die.flash_amount = 0.0
		_tens_die.die_scale = 1.0
		_units_die.die_scale = 1.0
		_tens_die.queue_redraw()
		_units_die.queue_redraw()


static func _slerp_basis(a: Basis, b: Basis, weight: float) -> Basis:
	var qa := Quaternion(a).normalized()
	var qb := Quaternion(b).normalized()
	return Basis(qa.slerp(qb, clampf(weight, 0.0, 1.0))).orthonormalized()


func _handle_shot_args(args: PackedStringArray) -> void:
	_playing = false
	if "shot_rolling" in args:
		_start_roll(64, 65)
		_playing = false
		_apply_animation_at(0.30)
	elif "shot_tens" in args:
		_start_roll(64, 65)
		_playing = false
		_apply_animation_at(0.62)
	elif "shot_ok" in args:
		_start_roll(64, 65)
		_playing = false
		_apply_animation_at(0.98)
	elif "shot_bust" in args:
		_start_roll(68, 65)
		_playing = false
		_apply_animation_at(0.98)
	else:
		return

	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://shot.png")
	get_tree().quit()
