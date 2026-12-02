extends RefCounted

const GameData = preload("res://scripts/game_data.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Settings = preload("res://scripts/settings.gd")
const EnemyPortrait = preload("res://scripts/enemy_portrait.gd")

# 牌桌 HUD：血条、伤害/倍率显示、立绘与悬停说明。
# 2026-12-02 第三刀从 main.gd 拆出：这些函数只读 combat 状态、只写一组固定控件，
# 不碰手牌/押注行，所以能单独成类。由 main 在 MainUi.build 之后创建并 setup(self)。
# 状态都是「上一帧看得见的值」—— 刷新时对比真实值，才知道刚才发生了什么。

var m: Node
var _shown_mult := 1.0
var _display_mult := 1.0
var _mult_roll: Tween = null
var _shown_dealer_bank := -1
var _shown_dealer_max := -1
var _shown_player_bank := -1
var _shown_player_max := -1
var _shown_opp_id := ""


func setup(main_ref: Node) -> void:
	m = main_ref


# 新的一场：上一帧的值全部作废，否则会把满血当成本回合的加血
func reset() -> void:
	_shown_mult = 1.0
	_display_mult = 1.0
	_shown_dealer_bank = -1
	_shown_dealer_max = -1
	_shown_player_bank = -1
	_shown_player_max = -1


func _bar_center(c: Control) -> Vector2:
	if c == null or not is_instance_valid(c):
		return Vector2.ZERO
	return c.global_position + c.size * 0.5


# 庄家掉血：先弹数字，血条延迟 0.14 秒再追上来 —— 有延迟才疼
func _update_dealer_portrait() -> void:
	# 敌人立绘：assets/enemies/<id>.png（占位符）；没有图就画简易占位。
	# 只在「换了对手」时重建一次，回合刷新不会闪。
	if m.combat == null or m.dealer_portrait_box == null:
		return
	var id := GameData.opponent_id(m.current_opponent)
	if id == _shown_opp_id:
		return
	_shown_opp_id = id
	for child in m.dealer_portrait_box.get_children():
		m.dealer_portrait_box.remove_child(child)
		child.queue_free()
	# 立绘统一走 make_portrait：有图带圆角蒙版，没图回退到色框占位
	var face: Control = EnemyPortrait.make_portrait(m.current_opponent, 86.0, 114.0, 10.0)
	if face is TextureRect:
		(face as TextureRect).size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.dealer_portrait_box.add_child(face)
	# 鼠标停在脸上能读这个人是谁：名字 + 一句话 + 硬指标（会爆 / 押几 / 本金）
	m.dealer_portrait_box.mouse_filter = Control.MOUSE_FILTER_STOP
	if not m.dealer_portrait_box.mouse_entered.is_connected(_on_portrait_hover):
		m.dealer_portrait_box.mouse_entered.connect(_on_portrait_hover.bind(true))
		m.dealer_portrait_box.mouse_exited.connect(_on_portrait_hover.bind(false))


func _on_portrait_hover(on: bool) -> void:
	if m.cards == null:
		return
	if not on:
		m.cards.hide_tooltip()
		return
	m.cards.show_tooltip(EnemyPortrait.describe(m.current_opponent))


# 掉血演出：把「刚失去的那一截」铺成白色，再跟着条一起缩短到 0。
# from / to 都是 0..1 的比例。白色段固定在 [to, from]，右边界随条退，
# 看起来就是「金色的条把白色吃掉」。
func _hp_ghost(bar: ProgressBar, from_ratio: float, to_ratio: float) -> void:
	if bar == null or not is_instance_valid(bar):
		return
	var ghost := bar.get_meta("ghost", null) as ColorRect
	if ghost == null or bar.size.x <= 1.0:
		return
	var lost := maxf(from_ratio - to_ratio, 0.0)
	if lost <= 0.001:
		return
	var w := bar.size.x
	ghost.visible = true
	ghost.position = Vector2(w * to_ratio, 0.0)
	ghost.size = Vector2(w * lost, bar.size.y)
	var tw := m.create_tween()
	tw.tween_property(ghost, "size:x", 0.0, Settings.t(0.30)) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: ghost.visible = false)


func _ghost_dealer() -> void:
	var mx := maxf(float(m.dealer_bar.max_value), 1.0)
	_hp_ghost(m.dealer_bar, float(_shown_dealer_bank) / mx, float(m.combat.dealer.bankroll) / mx)


func _ghost_player() -> void:
	var mx := maxf(float(m.bankroll_bar.max_value), 1.0)
	_hp_ghost(m.bankroll_bar, float(_shown_player_bank) / mx, float(m.combat.player.bankroll) / mx)


func _refresh_dealer_hp() -> void:
	var hp: int = m.combat.dealer.bankroll
	var maxhp: int = m.combat.dealer.max_bankroll
	m.dealer_bar.max_value = maxhp
	# 换了敌人 / 回满 / 第一帧：直接对齐，不做动画
	if maxhp != _shown_dealer_max or _shown_dealer_bank < 0 or hp > _shown_dealer_bank:
		m.juice.stop_bar_tween(m.dealer_bar)   # 杀掉上一场残留的「掉到 0」补间
		m.dealer_bar.value = hp
		_shown_dealer_bank = hp
		_shown_dealer_max = maxhp
		return
	if hp < _shown_dealer_bank:
		var lost: int = _shown_dealer_bank - hp
		m.dealer_bar.value = _shown_dealer_bank
		_ghost_dealer()
		m.juice.pop_text("-%d" % lost, _bar_center(m.dealer_bar), m.juice.C_DMG, 30)
		m.juice.catch_up_bar(m.dealer_bar, float(hp))
		m._shake(6.0)
	_shown_dealer_bank = hp
	_shown_dealer_max = maxhp


func _refresh_player_hp() -> void:
	var hp: int = m.combat.player.bankroll
	var maxhp: int = m.combat.player.max_bankroll
	m.bankroll_bar.max_value = maxhp
	if maxhp != _shown_player_max or _shown_player_bank < 0 or hp > _shown_player_bank:
		m.juice.stop_bar_tween(m.bankroll_bar)
		m.bankroll_bar.value = hp
		_shown_player_bank = hp
		_shown_player_max = maxhp
		return
	if hp < _shown_player_bank:
		var lost: int = _shown_player_bank - hp
		m.bankroll_bar.value = _shown_player_bank
		_ghost_player()
		Sfx.play("hit")
		m.juice.pop_text("-%d" % lost, _bar_center(m.bankroll_bar), m.juice.C_DMG, 30)
		m.juice.catch_up_bar(m.bankroll_bar, float(hp))
	_shown_player_bank = hp
	_shown_player_max = maxhp


# 焦点只有一个：这一回合攒起来的倍率。
# 伤害不再写成「→ 收手 N 伤害」挤在倍率后面，而是挂到「收手」按钮上（括号里）。
func _apply_mult_text(mult: float) -> void:
	if m.combat == null:
		return
	m.multiplier_label.text = "×%.1f" % mult
	m.multiplier_label.add_theme_color_override("font_color", m.juice.mult_color(mult))
	if m.end_turn_button != null:
		# 倍率还是 1.0 的时候括号里是 0，反而像个错字 —— 没伤害就只写「收手」
		var dmg := _damage_at(mult)
		m.end_turn_button.text = "收手（%d）" % dmg if dmg > 0 else "收手"


# 这一下能打出多少伤害。传 -1 就用当前倍率。
# 深口袋会额外乘一个伤害乘区，必须一起算，否则界面和真实伤害对不上。
func _damage_at(mult: float) -> int:
	if m.combat == null:
		return 0
	var mm: float = m.combat.player.multiplier if mult < 0.0 else mult
	return int(round(m.combat.player_cash_factor() * mm * mm * m.combat.player.damage_mult))


func _kill_mult_roll() -> void:
	if _mult_roll != null and _mult_roll.is_valid():
		_mult_roll.kill()
	_mult_roll = null


func _refresh_multiplier_display() -> void:
	var mult: float = m.combat.player.multiplier

	# 模型值没变：补写文本。但如果滚动还在跑就别打断它，否则会闪一下
	if absf(mult - _shown_mult) < 0.001:
		if _mult_roll != null and _mult_roll.is_valid() and _mult_roll.is_running():
			return
		_display_mult = mult
		_apply_mult_text(mult)
		return

	var gained := mult > _shown_mult
	_shown_mult = mult
	_kill_mult_roll()

	# 倍率回落（爆牌归 1）：爆牌有自己的演出，这里直接对齐，别抢戏
	if not gained:
		_display_mult = mult
		_apply_mult_text(mult)
		return

	# 倍率上涨：数字滚上去 + 飘一个 +X + 颜色变热，让玩家看见压力在涨
	var from := _display_mult
	# 从大号倍率左侧起飘：正上方是本金条，会糊在血条上
	var anchor := _bar_center(m.multiplier_label) + Vector2(-64, -6)
	m.juice.pop_text("+%.1f" % (mult - from), anchor, m.juice.C_GAIN, 24, -30.0)
	m.juice.kick(m.multiplier_label, 1.08)

	var tw := m.create_tween()
	_mult_roll = tw
	tw.tween_method(func(v: float) -> void:
		_display_mult = v
		_apply_mult_text(v)
	, from, mult, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_display_mult = mult
		_apply_mult_text(mult)
		_mult_roll = null
		# 数字落到终点的那一下「顶」一下 —— 匀速滚动看不出「涨了」，回弹才看得出
		m.juice.punch(m.multiplier_label, 1.16)
	)
