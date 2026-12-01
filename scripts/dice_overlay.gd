extends Node
## 骰子演出：两个十位骰从 00 数到结果（缓出），滚动中途点击 / 空格直接落定。
##
## 判定本身在 Combat.play_card 里早就结算完了，这里只负责「把已经发生的事演清楚」——
## 数字必须和结果一致，所以它只读 combat.last_bet_chance / last_bet_roll / last_bet_busted。
##
## 2026-12-01 从 main.gd 抽出来（main 原来 2628 行）。依赖全部由 setup() 注入，
## 自己不碰 main 的成员：节点、juice、震屏回调、三个颜色。

const C_GOLD := Color("#E0B453")
const C_OK := Color("#7ED8A0")
const C_BAD := Color("#D2685A")

const FADE_IN := 0.10
const ROLL := 1.20
const HOLD := 0.35
const FADE_OUT := 0.15
const SKIP_AFTER := 0.30   # 滚动这么久之后，点一下就直接落定

var tray: PanelContainer
var tens_label: Label
var units_label: Label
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


func setup(tray_: PanelContainer, tens: Label, units: Label, result: Label,
		juice_: Node, shake_: Callable, settings_: Object, game_data_: Object, sfx_: Object) -> void:
	tray = tray_
	tens_label = tens
	units_label = units
	result_label = result
	juice = juice_
	shake = shake_
	settings = settings_
	game_data = game_data_
	sfx = sfx_


# 掷出值 ≤ 成功率就是成功。演出顺序：
#   1. 托盘淡入，「需要 ≤ 65」先亮出来 —— 目标必须在数字之前，玩家才有得猜
#   2. 数字从 00 一路数到结果，缓出（前快后慢），途中越过 65 的瞬间变红
#   3. 落定：数字踢一下、补上结果文字、停 0.35 秒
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

	tray.visible = true
	tray.modulate = Color(1, 1, 1, 0)
	sfx.play("dice")
	var fade := create_tween()
	fade.tween_property(tray, "modulate:a", 1.0, float(settings.t(FADE_IN)))

	# 目标先上屏
	result_label.text = "需要 ≤ %d" % target
	result_label.add_theme_color_override("font_color", C_GOLD)
	_paint(0, target)

	# 逐帧缓出计数
	rolling = true
	skip = false
	start_ms = Time.get_ticks_msec()
	var dur := maxf(float(settings.t(ROLL)) * 1000.0, 1.0)
	var shown := 0
	while true:
		var p := clampf(float(Time.get_ticks_msec() - start_ms) / dur, 0.0, 1.0)
		# 三次缓出：开头就窜，尾巴一格一格挪
		var eased := 1.0 - pow(1.0 - p, 2.6)
		var now := int(round(float(value) * eased))
		if now != shown:
			shown = now
			_paint(now, target)
		if p >= 1.0 or skip:
			break
		await get_tree().process_frame
	rolling = false
	skip = false

	# 落定：摆正数字、踢一下、写结果
	_paint(value, target)
	juice.kick(tens_label, 1.18)
	juice.kick(units_label, 1.18)
	# 「落桌」的那一下：只抖 2 像素。出牌是每局几十次的动作，
	# 抖大了会晕；2px + 骰子踢一下，就够让手觉得「打出去了」。
	if not busted:
		shake.call(2.0)
	result_label.text = "掷出 %d ／ 需要 ≤ %d　%s" % [value, target, "爆 了" if busted else "成 功"]
	result_label.add_theme_color_override("font_color", C_BAD if busted else C_OK)
	await get_tree().create_timer(float(settings.t(HOLD))).timeout
	var out := create_tween()
	out.tween_property(tray, "modulate:a", 0.0, float(settings.t(FADE_OUT)))
	await out.finished
	tray.visible = false


# 把当前数画到两个骰面上，并按「有没有越过成功线」上色
func _paint(now: int, target: int) -> void:
	tens_label.text = str(now / 10)
	units_label.text = str(now % 10)
	var c := C_BAD if now > target else C_OK
	tens_label.add_theme_color_override("font_color", c)
	units_label.add_theme_color_override("font_color", c)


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
