extends Node
## 手感层（Juice）：只负责「看得见」。
##
## 这一层不读 combat、不改任何游戏状态 —— 所有数值都由 main.gd 传进来。
## 好处是它可以整个删掉而不影响规则，也可以单独调慢调快。
##
## 风格约定：克制但有重量。短、快、带加速度；不弹跳回弹，不用彩虹色。

const C_DMG := Color("#FF6B5A")      # 掉血
const C_GAIN := Color("#FFD98A")     # 增益
const C_GOLD := Color("#E0B453")     # 招牌金
const C_ORANGE := Color("#FFA554")   # 倍率变热
const C_HEAT := Color("#FF7A5F")     # 倍率烫手

const Settings = preload("res://scripts/settings.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")

## 所有飘字都挂在这个全屏层上。它在游戏 UI 之上、遮罩层之下。
var layer: Control = null

## 让同一帧里爆发的多个飘字依次出现，而不是叠在一起。
var _next_pop_ms := 0
## 每个血条自己那条追赶动画，新事件来了要掐掉旧的，否则会跳。
var _bar_tweens := {}


func setup(host: Control) -> void:
	layer = Control.new()
	layer.name = "FxLayer"
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 手牌 slot 的 z 是 0..n（抬起来是 100）。飘字如果在 z=0，
	# 会被 z=1、2 的邻牌盖住 —— 所以压在手牌上面，但留在骰子托盘（200）之下。
	layer.z_index = 150


## 重复性演出统一吃「演出速度」设置：快 = 0.62x，慢 = 1.45x。
## 收手结算（cash_out）不吃 —— 那是一次性的节奏点，加速就没意义了。
func _t(base: float) -> float:
	return Settings.t(base)


## 全局坐标 → 特效层坐标
func _local(global_pos: Vector2) -> Vector2:
	if layer == null:
		return global_pos
	return layer.get_global_transform().affine_inverse() * global_pos


# ------------------------------------------------------------
#  倍率温度：玩家不用读数字就知道自己玩多大了
# ------------------------------------------------------------
func mult_color(m: float) -> Color:
	if m >= 5.0:
		return C_HEAT
	if m >= 3.5:
		return C_ORANGE
	if m >= 2.0:
		return Color("#F0C060")
	return C_GOLD


# ------------------------------------------------------------
#  ① 出牌：卡片从手牌飞上牌桌
# ------------------------------------------------------------
func fly_card(card: Dictionary, cards_ref, from_global: Vector2, to_global: Vector2, desc := "") -> void:
	if layer == null:
		return
	# 波纹垫在幽灵卡下层（也保证幽灵卡仍是 layer 的最后一个 Control）
	ring_ripple(to_global, C_GOLD, 54.0, _t(0.28))
	# 手牌马上会被重建，所以这里先抄一张「幽灵卡」出来飞
	var ghost: Control = cards_ref.make_card(card, func() -> void: pass, Callable(), 1.0, desc)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ghost)

	var sz := ghost.get_combined_minimum_size()
	if sz.x <= 1.0:
		sz = ghost.custom_minimum_size
	ghost.size = sz
	ghost.pivot_offset = sz * 0.5
	ghost.position = _local(from_global) - sz * 0.5
	ghost.modulate = Color(1, 1, 1, 0.0)

	var to := _local(to_global) - sz * 0.5
	if str(UiTheme.v("table_style", "salon")) == "genshin":
		ring_ripple(from_global, Color("#49A8E8"), 68.0, _t(0.28))
		burst_sparks(from_global, 6)
		var peak := _local(from_global) - sz * 0.5 + Vector2(0.0, -48.0)
		ghost.rotation = deg_to_rad(-8.0)
		var gtw := create_tween()
		gtw.tween_property(ghost, "modulate:a", 1.0, _t(0.04))
		gtw.parallel().tween_property(ghost, "position", peak, _t(0.11)) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		gtw.parallel().tween_property(ghost, "scale", Vector2(1.18, 1.18), _t(0.11)) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		gtw.parallel().tween_property(ghost, "rotation", 0.0, _t(0.11))
		gtw.tween_property(ghost, "position", to, _t(0.18)) \
			.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		gtw.parallel().tween_property(ghost, "scale", Vector2(0.45, 0.45), _t(0.18))
		gtw.parallel().tween_property(ghost, "modulate:a", 0.0, _t(0.16)).set_delay(_t(0.02))
		gtw.chain().tween_callback(ghost.queue_free)
		return
	ghost.rotation = randf_range(-0.06, 0.06)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(ghost, "modulate:a", 0.95, _t(0.05))
	tw.tween_property(ghost, "position", to, _t(0.22)) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ghost, "rotation", 0.0, _t(0.22)) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ghost, "scale", Vector2(1.12, 1.12), _t(0.22)) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# 抬起来的同时化掉，飞到倍率区时缩小汇聚
	tw.tween_property(ghost, "scale", Vector2(0.55, 0.55), _t(0.16)).set_delay(_t(0.08))
	tw.tween_property(ghost, "modulate:a", 0.0, _t(0.14)).set_delay(_t(0.09))
	tw.chain().tween_callback(ghost.queue_free)


# ------------------------------------------------------------
#  ② 飘字：+0.8 / -12 之类
# ------------------------------------------------------------
func pop_text(text: String, at_global: Vector2, color: Color, font_size := 28,
		rise := -46.0, dur := 0.7) -> void:
	if layer == null:
		return

	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# 用固定尺寸而不是 min size：Label 的最小尺寸是延迟更新的，飞行中不能等
	label.size = Vector2(font_size * 7.0, font_size * 1.7)
	label.pivot_offset = label.size * 0.5
	var start := _local(at_global) - label.size * 0.5
	label.position = start
	label.modulate = Color(1, 1, 1, 0.0)
	label.scale = Vector2(0.76, 0.76)
	layer.add_child(label)

	var tw := create_tween()
	var delay := _pop_delay()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_property(label, "modulate:a", 1.0, _t(0.08))
	tw.parallel().tween_property(label, "scale", Vector2.ONE, _t(0.16)) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(label, "position", start + Vector2(0, rise), _t(dur)) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "modulate:a", 0.0, _t(0.24))
	tw.tween_callback(label.queue_free)


## 同一瞬间爆发的多个飘字依次出场；孤立事件不受影响（时间戳已过去就立即播）
func _pop_delay() -> float:
	var now := Time.get_ticks_msec()
	var at := maxi(now, _next_pop_ms)
	_next_pop_ms = at + 110
	return float(at - now) / 1000.0


# ------------------------------------------------------------
#  ③ 血条延迟追赶：先看到数字，再看到血条掉下来
# ------------------------------------------------------------
## 打断某根血条上还在跑的补间。
## 换敌人 / 回满血这种「直接对齐」的情况必须先调它 ——
## 否则上一个敌人死亡时启动的「掉到 0」补间会继续跑，把新血条再拉一次。
func stop_bar_tween(bar: ProgressBar) -> void:
	if bar == null:
		return
	var key := bar.get_instance_id()
	if _bar_tweens.has(key):
		var prev = _bar_tweens[key]
		if prev != null and prev.is_valid():
			prev.kill()
		_bar_tweens.erase(key)


func catch_up_bar(bar: ProgressBar, to: float, delay := 0.14, dur := 0.22) -> void:
	if bar == null or not is_instance_valid(bar):
		return
	var key := bar.get_instance_id()
	if _bar_tweens.has(key):
		var prev = _bar_tweens[key]
		if prev != null and prev.is_valid():
			prev.kill()
	var tw := create_tween()
	_bar_tweens[key] = tw
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_property(bar, "value", to, _t(dur)) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# ------------------------------------------------------------
#  ④ 手牌落位：掩盖 HBoxContainer 的瞬间重排
# ------------------------------------------------------------
func settle(widgets: Array, dur := 0.14) -> void:
	for w in widgets:
		if not is_instance_valid(w):
			continue
		var c := w as Control
		if c == null:
			continue
		# 灰掉的牌（不能出）保持原样，别把它点亮
		if c.modulate.a < 0.99:
			continue
		c.modulate.a = 0.6
		var tw := create_tween()
		tw.tween_property(c, "modulate:a", 1.0, _t(dur))


## 数值变大时轻轻顶一下（不改字号，避免 HBoxContainer 重排）
func kick(c: Control, amount := 1.09, dur := 0.16) -> void:
	if c == null or not is_instance_valid(c):
		return
	if c.size.x > 1.0:
		c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE
	var tw := create_tween()
	tw.tween_property(c, "scale", Vector2(amount, amount), _t(dur) * 0.35) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, _t(dur) * 0.65) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


## 「顶」一下：先弹大、再回弹到 1.0。比 kick() 幅度更大、带回弹，
## 专门用来标记「这个数刚刚变了」—— 主要给那个大号倍率用。
## 只改 scale，不改字号：Label 一改字号整个 HBox/VBox 就要重排，会抖。
func punch(c: Control, amount := 1.16, dur := 0.34) -> void:
	if c == null or not is_instance_valid(c):
		return
	# 文本刚改过，尺寸可能变了，pivot 每次都要重取，否则会绕左上角放大
	if c.size.x > 1.0:
		c.pivot_offset = c.size * 0.5
	var tw := create_tween()
	tw.tween_property(c, "scale", Vector2(amount, amount), _t(dur) * 0.28) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, _t(dur) * 0.72) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


# ------------------------------------------------------------
#  ⑤ 收手结算：这个游戏的核心公式，唯一值得慢下来的地方
#     把「倍率 ×4.5」演成「42 伤害」砸到庄家身上
# ------------------------------------------------------------
const CASH_OUT_SECONDS := 0.68


func cash_out(mult: float, dmg: int, center_global: Vector2, target_global: Vector2) -> void:
	if layer == null:
		return

	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size = Vector2(460, 110)
	label.pivot_offset = label.size * 0.5
	label.position = _local(center_global) - label.size * 0.5
	label.text = "×1.0"
	label.add_theme_font_size_override("font_size", 60)
	label.add_theme_color_override("font_color", C_GOLD)
	label.modulate = Color(1, 1, 1, 0.0)
	label.scale = Vector2(0.74, 0.74)
	layer.add_child(label)

	var tw := create_tween()
	# 倍率出现（这一段属于收手结算，一次性演出，不吃演出速度）
	tw.tween_property(label, "modulate:a", 1.0, 0.10)
	tw.parallel().tween_property(label, "scale", Vector2.ONE, 0.16) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# 倍率不是「跳」出来的，是滚上去的：×1.0 → ×4.5。
	# 直接显示终值的话，中间那段「这一手攒了多少」的过程就没了。
	tw.tween_method(func(v: float) -> void: label.text = "×%.1f" % v,
		1.0, mult, _t(0.22)) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.10)
	var is_genshin := str(UiTheme.v("table_style", "salon")) == "genshin"
	# 换算成伤害：这里只有一瞬间的停顿，然后是重量
	tw.tween_callback(func() -> void:
		label.text = "%d" % dmg
		label.add_theme_font_size_override("font_size", 78 if is_genshin else 74)
		label.add_theme_color_override("font_color", Color("#FFF0BD") if is_genshin else C_DMG)
		label.scale = Vector2(1.34, 1.34) if is_genshin else Vector2(1.18, 1.18)
		if is_genshin:
			ring_ripple(center_global, Color("#49A8E8"), 96.0, 0.34)
			ring_ripple(center_global, C_GOLD, 64.0, 0.28)
			burst_sparks(center_global, 12)
	)
	tw.tween_property(label, "scale", Vector2.ONE, 0.12) \
		.set_trans(Tween.TRANS_BACK if is_genshin else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# 顿帧：数字定住 3 帧不动，眼睛才来得及读这个数。这就是「打击感」的来源，
	# 不是更响的音效、也不是更大的抖动。
	tw.tween_interval(0.06)
	# 砸向庄家
	var to := _local(target_global) - label.size * 0.5
	tw.tween_property(label, "position", to, 0.24) \
		.set_trans(Tween.TRANS_EXPO if is_genshin else Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(label, "scale", Vector2(0.45, 0.45), 0.24)
	tw.parallel().tween_property(label, "modulate:a", 0.0, 0.24)
	tw.tween_callback(label.queue_free)
	await tw.finished


# ------------------------------------------------------------
#  ⑥ 命中反馈：暗金扩散波纹 / 碎金粒子 / 庄家受击闪亮
# ------------------------------------------------------------
class _RingRipple extends Control:
	var color := Color.WHITE
	var max_radius := 64.0
	var progress := 0.0

	func _draw() -> void:
		var r := lerpf(10.0, max_radius, progress)
		var alpha := (1.0 - progress) * 0.72
		var lw := maxf(1.0, (1.0 - progress) * 2.6)
		draw_arc(size * 0.5, r, 0.0, TAU, 36, Color(color.r, color.g, color.b, alpha), lw, true)


class _SparkBurst extends Control:
	var sparks := []   # [{pos, vel, size, col}]
	var life := 0.0
	var max_life := 0.42

	func _process(delta: float) -> void:
		life += delta
		if life >= max_life:
			queue_free()
			return
		for s in sparks:
			s["vel"].y += 520.0 * delta
			s["pos"] += s["vel"] * delta
		queue_redraw()

	func _draw() -> void:
		var t := clampf(life / max_life, 0.0, 1.0)
		var a := 1.0 - t * t
		for s in sparks:
			var col: Color = s["col"]
			draw_circle(s["pos"], float(s["size"]) * (1.0 - t * 0.5), Color(col.r, col.g, col.b, a))


func ring_ripple(at_global: Vector2, color: Color = C_GOLD, max_radius := 64.0, dur := 0.30) -> void:
	if layer == null:
		return
	var ring := _RingRipple.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.color = color
	ring.max_radius = max_radius
	var sz := Vector2(max_radius * 2.2, max_radius * 2.2)
	ring.size = sz
	ring.position = _local(at_global) - sz * 0.5
	layer.add_child(ring)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void:
		if is_instance_valid(ring):
			ring.progress = v
			ring.queue_redraw()
	, 0.0, 1.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(ring.queue_free)


func burst_sparks(at_global: Vector2, count := 14) -> void:
	if layer == null:
		return
	var burst := _SparkBurst.new()
	burst.mouse_filter = Control.MOUSE_FILTER_IGNORE
	burst.position = _local(at_global)
	for i in count:
		var ang := randf_range(0.0, TAU)
		var spd := randf_range(95.0, 260.0)
		burst.sparks.append({
			"pos": Vector2.ZERO,
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd - 60.0),
			"size": randf_range(2.0, 4.2),
			"col": C_GOLD if i % 2 == 0 else C_DMG,
		})
	layer.add_child(burst)


func hit_dealer(dealer_area: Control, at_global: Vector2) -> void:
	ring_ripple(at_global, C_DMG, 108.0, 0.36)
	burst_sparks(at_global, 22)
	if dealer_area == null or not is_instance_valid(dealer_area):
		return
	dealer_area.pivot_offset = dealer_area.size * 0.5
	var tw := create_tween()
	tw.tween_property(dealer_area, "modulate", Color(1.45, 1.28, 1.22, 1.0), 0.04)
	tw.parallel().tween_property(dealer_area, "scale", Vector2(0.985, 0.985), 0.04)
	tw.tween_property(dealer_area, "modulate", Color.WHITE, 0.14) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(dealer_area, "scale", Vector2.ONE, 0.14) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# ------------------------------------------------------------
#  ⑦ 超量击破：金色冲击波 + 飞向「本局已获」的金币粒子 + 击破横幅
# ------------------------------------------------------------
func overkill_break(from_global: Vector2, to_global: Vector2, gold: int, pct: int,
		banner_global: Vector2 = Vector2.INF) -> void:
	if layer == null:
		return

	# 双重金色冲击波 + 碎金火花
	ring_ripple(from_global, Color("#F7E2A4"), 135.0, 0.42)
	ring_ripple(from_global, C_DMG, 92.0, 0.30)
	burst_sparks(from_global, 28)

	# 飞向金币栏的金币颗粒（最多 10 枚，先散开再弧线飞入）
	var coin_count := clampi(5 + gold / 6, 6, 10)
	var start_local := _local(from_global)
	var end_local := _local(to_global)
	var coin_style := StyleBoxFlat.new()
	coin_style.bg_color = Color("#F7E2A4")
	coin_style.border_color = Color("#8A6529")
	coin_style.set_border_width_all(2)
	coin_style.set_corner_radius_all(8)
	coin_style.shadow_color = Color(0.95, 0.78, 0.30, 0.55)
	coin_style.shadow_size = 5

	for i in coin_count:
		var coin := Panel.new()
		coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coin.size = Vector2(14, 14)
		coin.pivot_offset = coin.size * 0.5
		coin.add_theme_stylebox_override("panel", coin_style)
		coin.position = start_local - coin.size * 0.5
		layer.add_child(coin)

		var scatter := Vector2(randf_range(-72.0, 72.0), randf_range(-28.0, 44.0))
		var delay := float(i) * 0.03
		var tw_c := create_tween()
		tw_c.tween_interval(delay)
		tw_c.tween_property(coin, "position", start_local + scatter - coin.size * 0.5, 0.16) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_c.tween_property(coin, "position", end_local - coin.size * 0.5, 0.34) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw_c.parallel().tween_property(coin, "scale", Vector2(0.55, 0.55), 0.34)
		tw_c.parallel().tween_property(coin, "modulate:a", 0.0, 0.34)
		tw_c.tween_callback(coin.queue_free)

	# 醒目「超量击破」横幅（默认在右侧战斗场正中）
	var banner_pos := _local(banner_global) if banner_global != Vector2.INF else start_local + Vector2(0.0, 59.0)
	var banner := VBoxContainer.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.alignment = BoxContainer.ALIGNMENT_CENTER
	banner.size = Vector2(400, 96)
	banner.pivot_offset = banner.size * 0.5
	banner.position = banner_pos - banner.size * 0.5
	banner.modulate = Color(1, 1, 1, 0)
	banner.scale = Vector2(0.65, 0.65)
	layer.add_child(banner)

	var main_lbl := Label.new()
	main_lbl.text = "超量击破！ +%d 金币" % gold
	main_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_lbl.add_theme_font_size_override("font_size", 26)
	main_lbl.add_theme_color_override("font_color", Color("#F7E2A4"))
	main_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.01, 0.92))
	main_lbl.add_theme_constant_override("outline_size", 5)
	banner.add_child(main_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "伤害溢出 %d%%" % pct
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 14)
	sub_lbl.add_theme_color_override("font_color", Color("#FFAB85"))
	sub_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.01, 0.90))
	sub_lbl.add_theme_constant_override("outline_size", 3)
	banner.add_child(sub_lbl)

	var tw := create_tween()
	tw.tween_property(banner, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(banner, "scale", Vector2(1.08, 1.08), 0.16) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(banner, "scale", Vector2.ONE, 0.10)
	tw.tween_interval(_t(0.50))
	tw.tween_property(banner, "position:y", banner.position.y - 22.0, 0.22)
	tw.parallel().tween_property(banner, "modulate:a", 0.0, 0.22)
	tw.tween_callback(banner.queue_free)
	await tw.finished
