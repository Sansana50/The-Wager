extends RefCounted

const Settings = preload("res://scripts/settings.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const Pad = preload("res://scripts/pad.gd")

# 牌桌手牌交互与预览控制器：
# 从 main.gd 拆出的手牌抬起、倾斜、命中判定、悬停预览、庄家牌翻面与脉冲动效。
# 通过 setup(main_ref) 持有 main 引用，状态字段保留在 main 上以兼容现有测试与外部调用。

var m: Node


func setup(main_ref: Node) -> void:
	m = main_ref


func flip_dealer(index: int, show_front: bool) -> void:
	if index < 0 or index >= m.dealer_slots.size():
		return
	var s: Dictionary = m.dealer_slots[index]
	var back := s["back"] as Control
	var front := s["front"] as Control
	if back == null or front == null:
		return
	if show_front and front.visible:
		return
	if not show_front and not front.visible:
		return
	var slot := s["slot"] as Control
	if slot != null:
		slot.z_index = 100 if show_front else (m.dealer_slots.size() - 1 - index)
	var tw: Tween = m.create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var showing := back if not show_front else front
	tw.tween_property(showing, "scale:x", 0.04, 0.09)
	var wb: WeakRef = weakref(back)
	var wf: WeakRef = weakref(front)
	tw.tween_callback(func() -> void:
		var b_node: Object = wb.get_ref() as Object
		var f_node: Object = wf.get_ref() as Object
		if b_node != null and is_instance_valid(b_node):
			(b_node as Control).visible = not show_front
		if f_node != null and is_instance_valid(f_node):
			(f_node as Control).visible = show_front)
	var target := front if show_front else back
	tw.tween_property(target, "scale:x", 1.0, 0.11)


func dealer_hit_at(mouse: Vector2) -> int:
	for i in m.dealer_slots.size():
		var slot := m.dealer_slots[i]["slot"] as Control
		if slot == null or not is_instance_valid(slot):
			continue
		if slot.get_global_rect().has_point(mouse):
			return i
	return -1


func update_dealer_hover(mouse: Vector2) -> void:
	var hit := dealer_hit_at(mouse)
	if hit == m._dealer_hover:
		return
	if m._dealer_hover >= 0:
		flip_dealer(m._dealer_hover, false)
	m._dealer_hover = hit
	if hit >= 0:
		flip_dealer(hit, true)


func touch_toggle_dealer(at: Vector2) -> bool:
	var hit := dealer_hit_at(at)
	if hit < 0:
		return false
	if m._dealer_hover == hit:
		flip_dealer(hit, false)
		m._dealer_hover = -1
	else:
		if m._dealer_hover >= 0:
			flip_dealer(m._dealer_hover, false)
		m._dealer_hover = hit
		flip_dealer(hit, true)
	return true


func cancel_hand_lift() -> void:
	for tw in m._hand_tweens:
		if tw != null and tw is Tween and tw.is_valid():
			tw.kill()
	m._hand_tweens.clear()
	m._hand_hover = -1


func set_hand_lift(index: int, mouse: Vector2) -> void:
	if index == m._hand_hover:
		if index >= 0:
			apply_hand_tilt(index, mouse)
		return
	m._hand_hover = index
	for i in m.hand_slots.size():
		animate_hand_slot(i, i == index)
	if index >= 0:
		apply_hand_tilt(index, mouse)


func animate_hand_slot(i: int, lifted: bool) -> void:
	if i < 0 or i >= m.hand_slots.size():
		return
	var s: Dictionary = m.hand_slots[i]
	var card := s["card"] as Control
	var slot := s["slot"] as Control
	if card == null or slot == null:
		return

	var base: Vector2 = slot.get_meta("base", slot.position)
	var spread := 0.0
	if not lifted and m._hand_hover >= 0:
		spread = m.HAND_SPREAD * signf(float(i) - float(m._hand_hover))
	var target_slot_pos := Vector2(base.x + spread, base.y)

	var is_genshin := str(UiTheme.v("table_style", "salon")) == "genshin"
	var target_scale: float = m.HAND_LIFT_SC if lifted else 1.0
	var lift_h: float = m.HAND_LIFT * (1.28 if is_genshin else 1.0)
	var target_pos := Vector2(0.0, -lift_h if lifted else 0.0)
	var dur := Settings.t(m.HAND_TWEEN)
	var ease_trans := Tween.TRANS_BACK if (is_genshin and lifted) else Tween.TRANS_CUBIC
	slot.z_index = m.Z_CARD_LIFTED if lifted else i

	if i < m._hand_tweens.size() and m._hand_tweens[i] != null and m._hand_tweens[i] is Tween and m._hand_tweens[i].is_valid():
		m._hand_tweens[i].kill()
	var tw: Tween = m.create_tween().set_parallel(true)
	tw.tween_property(slot, "position", target_slot_pos, dur) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "scale", Vector2.ONE * target_scale, dur) \
		.set_trans(ease_trans).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "position", target_pos, dur) \
		.set_trans(ease_trans).set_ease(Tween.EASE_OUT)

	var style := s["style"] as StyleBoxFlat
	if style != null:
		if not slot.has_meta("base_border_col"):
			slot.set_meta("base_border_col", style.border_color)
			slot.set_meta("base_border_w", style.border_width_left)
			slot.set_meta("base_shadow_col", style.shadow_color)
		if lifted and (m._pad_hand == i or Pad.is_pad_mode()):
			style.border_color = Color("#FFE89C")
			style.set_border_width_all(maxi(int(slot.get_meta("base_border_w", 2)), 3))
			style.shadow_color = Color(1.0, 0.85, 0.30, 0.72)
		else:
			style.border_color = slot.get_meta("base_border_col", style.border_color)
			style.set_border_width_all(int(slot.get_meta("base_border_w", 2)))
			style.shadow_color = slot.get_meta("base_shadow_col", style.shadow_color)
		tw.tween_property(style, "shadow_size", m.HAND_SHADOW_ON if lifted else m.HAND_SHADOW_OFF, dur)
		tw.tween_property(style, "shadow_offset", Vector2(0, 9) if lifted else Vector2(0, 3), dur)

	while m._hand_tweens.size() <= i:
		m._hand_tweens.append(null)
	m._hand_tweens[i] = tw


func apply_hand_tilt(index: int, mouse: Vector2) -> void:
	if index < 0 or index >= m.hand_slots.size():
		return
	var s: Dictionary = m.hand_slots[index]
	var card := s["card"] as Control
	var slot := s["slot"] as Control
	if card == null or slot == null:
		return
	var r := hand_slot_rect(index)
	var t := clampf((mouse.x - r.position.x) / maxf(r.size.x, 1.0), 0.0, 1.0)
	var base_rot: float = slot.get_meta("rot", 0.0)
	card.rotation = base_rot + deg_to_rad(m.HAND_TILT_DEG) * (t - 0.5) * 2.0


func show_preview(index: int) -> void:
	if m.combat == null:
		return
	var p: Dictionary = m.combat.preview_play(index, m.selected_bet)
	if p.is_empty():
		m._preview_index = -1
		m._preview_blocked = index
		m._refresh_bar()
		return
	m._preview_blocked = -1
	reset_preview_labels()
	if m.bet_ui != null:
		m.bet_ui.rebuild()
	var b: Dictionary = p["before"]
	var a: Dictionary = p["after"]
	m.multiplier_label.add_theme_font_size_override("font_size", 24)
	m.multiplier_label.text = "×%.1f → ×%.1f" % [b["multiplier"], a["multiplier"]]
	pulse(m.multiplier_label)
	m.end_turn_button.text = "收手 %d → %d" % [p["damage_before"], p["damage_after"]]

	if int(a["chips"]) != int(b["chips"]):
		m.chips_label.text = "筹码 %d → %d" % [b["chips"], a["chips"]]
		refresh_chip_dots(int(b["chips"]), m.combat.player.chip_cap, int(a["chips"]))
		pulse(m.chips_label)

	if int(a["insurance"]) != int(b["insurance"]):
		m._set_bar_text(m.bankroll_bar_text, int(a["bankroll"]), int(a["insurance"]),
			m.combat.player.max_bankroll, m.bankroll_ins_bar)


func preview_has_random_aug() -> bool:
	if m.combat == null:
		return false
	return m.combat.aug_ids.has("all_or_nothing")


func hovered_card() -> Dictionary:
	if m.combat == null or m._hand_hover < 0 or m._hand_hover >= m.combat.player.hand.size():
		return {}
	return m.combat.player.hand[m._hand_hover]


func reset_preview_labels() -> void:
	if m.combat == null:
		return
	cancel_pulse()
	m._set_bar_text(m.bankroll_bar_text, m.combat.player.bankroll, m.combat.player.insurance,
		m.combat.player.max_bankroll, m.bankroll_ins_bar)
	m.chips_label.text = "筹码 %d / %d" % [m.combat.player.chips, m.combat.player.chip_cap]
	refresh_chip_dots(m.combat.player.chips, m.combat.player.chip_cap, m.combat.player.chips)
	m.multiplier_label.add_theme_font_size_override("font_size", 46)
	m.hud._refresh_multiplier_display()
	m.bet_hint_label.text = ""
	m.bet_ui.rebuild()


func refresh_chip_dots(cur: int, cap: int, after: int) -> void:
	if m.chips_dots_row == null:
		return
	for ch in m.chips_dots_row.get_children():
		m.chips_dots_row.remove_child(ch)
		ch.queue_free()
	var is_ukiyo := str(UiTheme.v("table_style", "salon")) == "ukiyo"
	var total := maxi(cap, cur)
	var dot_sz := 10 if is_ukiyo else 14
	for i in total:
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(dot_sz, dot_sz)
		dot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(2 if is_ukiyo else 7)
		if i < cur:
			var spending := i >= after
			var active_col := UiTheme.c("accent", Color("#D9A441")) if is_ukiyo else UiTheme.c("safe", Color("#3EE68A"))
			sb.bg_color = UiTheme.c("danger", Color("#E8524A")) if spending else active_col
			sb.border_color = Color(1.0, 0.92, 0.80, 0.85)
			sb.set_border_width_all(1)
		else:
			sb.bg_color = UiTheme.c("panel_deep", Color(0.05, 0.10, 0.08, 0.8))
			sb.border_color = UiTheme.c("panel_edge", Color(0.24, 0.42, 0.34, 0.5))
			sb.set_border_width_all(1)
		dot.add_theme_stylebox_override("panel", sb)
		m.chips_dots_row.add_child(dot)


func end_preview() -> void:
	m._preview_index = -1
	m._preview_blocked = -1
	set_hand_lift(-1, Vector2.ZERO)
	m._refresh_bar()
	if m.bet_ui != null:
		m.bet_ui.rebuild()


func pulse(label: Label) -> void:
	if label == null:
		return
	var tw: Tween = m.create_tween()
	tw.set_loops()
	tw.tween_property(label, "modulate", Color(2.0, 1.85, 1.15), 0.28)
	tw.tween_property(label, "modulate", Color.WHITE, 0.38)
	m._pulse_tweens.append(tw)


func cancel_pulse() -> void:
	for tw in m._pulse_tweens:
		if tw != null and tw is Tween and tw.is_valid():
			tw.kill()
	m._pulse_tweens.clear()
	for l in [m.multiplier_label, m.chips_label, m.bet_hint_label]:
		if l != null:
			l.modulate = Color.WHITE


func preview_hit(mouse: Vector2) -> int:
	if m.hand_row == null:
		return -1
	if m._hand_hover >= 0 and m._hand_hover < m.hand_slots.size():
		if hand_hit_at(m._hand_hover, mouse, true):
			return m._hand_hover
		for i in range(m.hand_slots.size() - 1, -1, -1):
			if i != m._hand_hover and hand_hit_at(i, mouse, true):
				return i
		if hand_slot_rect(m._hand_hover).grow(24.0).has_point(mouse):
			return m._hand_hover
		return -1
	for i in range(m.hand_slots.size() - 1, -1, -1):
		if hand_hit_at(i, mouse):
			return i
	return -1


func hand_slot_rect(i: int) -> Rect2:
	if m.hand_row == null or i < 0 or i >= m.hand_slots.size():
		return Rect2()
	var slot := m.hand_slots[i]["slot"] as Control
	if slot == null:
		return Rect2()
	var base: Vector2 = slot.get_meta("base", slot.position)
	var off := slot.position - base
	return Rect2(slot.get_global_rect().position - off, slot.size)


func hand_hit_at(i: int, mouse: Vector2, box_only := false) -> bool:
	var r := hand_slot_rect(i)
	if r.size == Vector2.ZERO:
		return false
	if r.grow_individual(2.0, 0.0, 2.0, 0.0).has_point(mouse):
		return true
	if box_only:
		return false
	var slot := m.hand_slots[i]["slot"] as Control
	if slot != null and slot.get_child_count() > 0:
		var card := slot.get_child(0) as Control
		if card != null:
			return rotated_poly_hit(card, mouse)
	return false


func rotated_poly_hit(c: Control, mouse: Vector2) -> bool:
	var xf := c.get_global_transform()
	var r := Rect2(Vector2.ZERO, c.size)
	var pts: Array[Vector2] = [
		xf * r.position,
		xf * Vector2(r.end.x, r.position.y),
		xf * r.end,
		xf * Vector2(r.position.x, r.end.y),
	]
	var side := 0.0
	for i in 4:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % 4]
		var cross := (b - a).cross(mouse - a)
		if absf(cross) < 0.001:
			continue
		if side == 0.0:
			side = signf(cross)
		elif signf(cross) != side:
			return false
	return true


func update_preview_at(mouse: Vector2) -> void:
	if m.combat == null or m.hand_row == null:
		return
	var hit := preview_hit(mouse)
	set_hand_lift(hit, mouse)
	if hit == m._preview_index:
		return
	if hit < 0:
		end_preview()
		return
	if hit == m._preview_blocked:
		return
	m._preview_index = hit
	show_preview(hit)


func start_touch_preview(index: int) -> void:
	if m.hand_row == null or index < 0 or index >= m.hand_slots.size():
		return
	set_hand_lift(index, hand_slot_rect(index).get_center())
	if m._preview_index == index:
		return
	m._preview_index = index
	show_preview(index)


func process_hover() -> void:
	if m._pad_hand >= 0:
		return
	if m._touch_mode and m._touch_pending >= 0:
		return
	var mouse: Vector2 = m.get_global_mouse_position()
	if not m._touch_mode:
		update_dealer_hover(mouse)
	if m._preview_forced or m.combat == null or m.hand_row == null:
		return
	if not m.combat.player_turn_active or m.combat.finished or m.input_locked:
		if m._preview_index >= 0:
			end_preview()
		set_hand_lift(-1, Vector2.ZERO)
		return
	if not Settings.hover_preview:
		if m._preview_index >= 0:
			end_preview()
		set_hand_lift(preview_hit(mouse), mouse)
		return
	update_preview_at(mouse)
