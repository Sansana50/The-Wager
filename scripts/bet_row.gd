extends RefCounted

# 押注卡片一排（三档）。第三刀从 main.gd 拆出来：
#   这里只管「怎么画、悬停、点选后怎么刷新」；
#   改不改押注档位仍归 main.select_bet（要过教学闸门、记 Settings.last_bet）。

var m: Node
var cards: Array = []   # 与 m.bet_cards 是同一份数组


func setup(main_ref: Node) -> void:
	m = main_ref
	cards = m.bet_cards


func make_card(bet: int) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(124, 50)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var style: StyleBoxFlat = m._make_box(Color("#0C1712"), m.C_PANEL_EDGE, 10, 2)
	style.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", style)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vb)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top)

	var name_label := Label.new()
	name_label.text = "押 %d" % bet
	name_label.add_theme_font_size_override("font_size", 16)
	name_label.add_theme_color_override("font_color", m.C_TEXT)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(name_label)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(top_spacer)

	var gain_label := Label.new()
	gain_label.add_theme_font_size_override("font_size", 12)
	# 用亮金：选中的底色是暖金，C_GOLD_DIM 在上面几乎看不清（「+1」的 1 会糊掉）
	gain_label.add_theme_color_override("font_color", m.C_GOLD)
	gain_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(gain_label)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 6)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(bottom)

	var rate_label := Label.new()
	rate_label.add_theme_font_size_override("font_size", 22)
	rate_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(rate_label)

	# cum 现在彻底不显示（复合风险数字已从界面移除），留着只为不打破 bet_cards 的结构
	var cum_label := Label.new()
	cum_label.visible = false
	bottom.add_child(cum_label)

	panel.gui_input.connect(_on_input.bind(bet))
	panel.mouse_entered.connect(func() -> void: set_hover(bet, true))
	panel.mouse_exited.connect(func() -> void: set_hover(bet, false))

	cards.append({
		"panel": panel, "style": style,
		"gain": gain_label, "rate": rate_label, "cum": cum_label,
		"hovered": false,
	})
	return panel


func set_hover(bet: int, on: bool) -> void:
	if bet < 1 or bet > cards.size():
		return
	cards[bet - 1]["hovered"] = on
	rebuild()


func _on_input(event: InputEvent, bet: int) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		m.select_bet(bet)


func rebuild() -> void:
	if m.combat == null:
		return
	var hand_n: int = m.combat.player.hand.size()
	var can_act: bool = m.combat.player_turn_active and not m.combat.finished and not m.input_locked
	for idx in cards.size():
		var info: Dictionary = cards[idx]
		var bet := idx + 1
		var gain: int = m.combat.player.bet_gain(bet)
		var rate: float = clampf(1.0 - m.combat.player.next_bust_chance(bet), 0.0, 1.0)
		# 悬停某张手牌时按这张牌算：加倍 +15% 爆率、读心首张必不爆都会反映到数字上
		var hover_card: Dictionary = m._hovered_card()
		if not hover_card.is_empty():
			rate = m.combat.play_success_chance(hover_card, bet)

		info["gain"].text = "+%d" % gain
		info["rate"].text = "%s%d%%" % [rate_icon(rate), int(round(rate * 100.0))]
		info["rate"].add_theme_color_override("font_color", rate_color(rate))
		# 「连打」= 把这一回合剩下的手牌都按这个押注打出去，全部成功的概率。
		# 界面上不再显示，只写进隐藏标签，留着给测试和以后的结算页用。
		var cum_text := "只剩 1 张牌，没有复合风险"
		if hand_n >= 2:
			cum_text = "连打 %d 张，全中的概率 %d%%" % [
				hand_n, int(round(pow(rate, float(hand_n)) * 100.0))]
		info["cum"].text = cum_text

		var afford: bool = m.combat.player.chips >= bet or m.combat.player.next_free
		var selected: bool = bet == m.selected_bet
		var style: StyleBoxFlat = info["style"]
		if not can_act or not afford:
			style.bg_color = Color("#0A120E")
			style.border_color = Color("#233029")
			info["panel"].modulate = Color(1, 1, 1, 0.45)
		elif selected:
			style.bg_color = Color("#3A2F14")
			style.border_color = m.C_GOLD
			info["panel"].modulate = Color.WHITE
		else:
			style.bg_color = Color("#0C1712")
			style.border_color = m.C_GOLD if bool(info["hovered"]) else m.C_PANEL_EDGE
			info["panel"].modulate = Color.WHITE
		style.set_border_width_all(3 if selected else 2)


# 成功率越高越绿，越低越红 —— 颜色跟风险走，不跟数值大小走
func rate_color(rate: float) -> Color:
	# 0.85 只是显示阈值（这个成功率基本等于赌命），不是爆率上限
	if rate >= 0.85:
		return Color("#7ED8A0")
	if rate >= 0.75:
		return Color("#E0C060")
	return Color("#D2685A")


# 色弱辅助：在百分比前加一个形状符号（设置里可关）
func rate_icon(rate: float) -> String:
	if not m.Settings.rate_icons:
		return ""
	# 0.85 只是显示阈值（这个成功率基本等于赌命），不是爆率上限
	if rate >= 0.85:
		return "✓ "
	if rate >= 0.75:
		return "! "
	return "✗ "
