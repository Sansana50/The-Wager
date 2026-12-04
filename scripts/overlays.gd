extends RefCounted

# ============================================================
#  所有遮罩层界面：
#    起始牌组选择 / 天赋三选一 / 撤离点 / 破产 / 离场结算
#
#  只负责画和把按钮接回去。真正的流程判断留在 main.gd。
#  m = main 那个 Control（未标注类型，方便读它的 run 状态）。
# ============================================================

const GameData = preload("res://scripts/game_data.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const Profile = preload("res://scripts/profile.gd")

# 战利品三选一用普通的 2D 卡（镭射已经是 CardView 里的一层）。
const LOOT_CARD_W := 190.0

var m


func _init(main_node) -> void:
	m = main_node


# ------------------------------------------------------------
#  公共
# ------------------------------------------------------------
func clear() -> void:
	for child in m.overlay_box.get_children():
		m.overlay_box.remove_child(child)
		child.queue_free()


func _begin() -> void:
	m.overlay.visible = true
	clear()
	# 内容在 _begin 之后才一条条加进来，所以等这一帧建完再抓焦。
	# 面板一出来就有落点，手柄玩家不用先瞎按一下。
	_focus_first_deferred.call_deferred()


func _focus_first_deferred() -> void:
	if m.overlay == null or not m.overlay.visible:
		return
	var target: Control = UiTheme.find_first_focusable(m.overlay_box)
	if target != null and not target.has_focus():
		target.grab_focus()


func _title(text: String, size: int, color: Color = UiTheme.C_TEXT) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.overlay_box.add_child(label)


func _sub(text: String, size: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.overlay_box.add_child(label)


func _row(separation: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", separation)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	m.overlay_box.add_child(row)
	return row


# 临时提示条（不切界面）：银行不够、牌组不合法这类「点不动」的反馈。
# 2.6 秒后自己消失，不挡按钮。
func notice(text: String) -> void:
	m.overlay.visible = true
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.20, 0.09, 0.08, 0.97)
	style.border_color = Color("#D2685A")
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = 400

	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color("#FFB3A6"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(420, 0)
	panel.add_child(label)

	m.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -230
	panel.offset_right = 230
	panel.offset_top = -108
	panel.offset_bottom = -46

	var tw := panel.create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(panel, "modulate:a", 0.0, 0.35)
	tw.tween_callback(panel.queue_free)


# 新手引导条：只在第一次遇到时弹出来
func _tip(text: String) -> void:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.14, 0.10, 0.92)
	style.border_color = UiTheme.C_GOLD_DIM
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", style)

	var label := Label.new()
	label.text = "▸ " + text
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", UiTheme.C_GOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(600, 0)
	panel.add_child(label)

	m.overlay_box.add_child(panel)


# ------------------------------------------------------------
#  难度档位选择（开局第一屏）
# ------------------------------------------------------------
func show_mode_select() -> void:
	_begin()
	_title("今 天 坐 哪 一 桌", 30, UiTheme.C_GOLD)
	_sub("三张桌子押注规则一样，越坐越难、收益越高。血量 100 / 200 / 280，打完一个阶段才回满。",
		15, Color(0.75, 0.75, 0.8))

	var row := _row(18)
	for i in GameData.MODE_ORDER.size():
		row.add_child(_make_mode_widget(str(GameData.MODE_ORDER[i]), i == 0))
	if Profile.first_time("mode"):
		_tip("新手场输了不丢牌组 —— 拿新牌组来这里是安全的。")


func _make_mode_widget(id: String, first := false) -> Control:
	var prof := GameData.mode(id)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(304, 300)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var style := StyleBoxFlat.new()
	style.bg_color = Color("#16211D")
	style.border_color = UiTheme.C_GOLD_DIM
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(16)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 8
	panel.add_theme_stylebox_override("panel", style)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vb)

	var name_label := Label.new()
	name_label.text = str(prof["name"])
	UiTheme.style_subtitle(name_label)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(name_label)

	var fee := int(prof["fee"])
	var affordable := Profile.bank >= fee
	var fee_label := Label.new()
	if fee == 0:
		fee_label.text = "入场费 免费"
	elif affordable:
		fee_label.text = "入场费 %d 金币" % fee
	else:
		fee_label.text = "入场费 %d —— 银行只有 %d" % [fee, Profile.bank]
	fee_label.add_theme_font_size_override("font_size", 16)
	var fee_col := Color("#8FE3B0") if fee == 0 else (Color("#E0B453") if affordable else Color("#D2685A"))
	fee_label.add_theme_color_override("font_color", fee_col)
	fee_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(fee_label)
	# 上不了这张桌子：整张卡压暗，点它只会在底部弹一句「银行不够」
	if not affordable:
		style.border_color = Color("#5A3630")
		panel.modulate = Color(1, 1, 1, 0.55)

	# 四条硬指标 —— 三档的差别全在这里，玩家不用猜
	var facts: Array[String] = [
		"输了：%s" % ("只丢战利品，牌组还在" if not GameData.mode_loses_deck(id) else "牌组一起没"),
		"每阶段 %d 场 · 一局 %d 阶段 · 血量 %d" % [
			GameData.mode_stages(id), GameData.RUN_STAGES, GameData.mode_hp(id)],
		"金币：×%.1f" % float(prof["gold_mult"]),
		"天赋：%d 个" % int(prof["augments"]),
	]
	var facts_label := Label.new()
	facts_label.text = "\n".join(facts)
	facts_label.add_theme_font_size_override("font_size", 14)
	facts_label.add_theme_color_override("font_color", UiTheme.C_TEXT)
	facts_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(facts_label)

	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(fill)

	var desc_label := Label.new()
	desc_label.text = str(prof["desc"])
	desc_label.add_theme_font_size_override("font_size", 14)
	desc_label.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.custom_minimum_size = Vector2(272, 0)
	desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(desc_label)

	panel.mouse_entered.connect(_on_deck_hover.bind(style, true))
	panel.mouse_exited.connect(_on_deck_hover.bind(style, false))
	panel.gui_input.connect(_on_widget_gui_input.bind(m._on_mode_picked.bind(id)))
	# 手柄：这张桌进焦点链；银行不够时边框是红褐，失焦要还原成它
	_make_focusable(panel, style, first, style.border_color)
	return panel


# ------------------------------------------------------------
#  起始牌组选择
# ------------------------------------------------------------
func show_deck_select() -> void:
	_begin()
	_title("选择你的牌组", 28)
	var hint := Label.new()
	hint.text = "第一次进赌场，挑一套。之后可以在主页的「卡组」里改。"
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.overlay_box.add_child(hint)

	var row := _row(18)
	var pool: Array = GameData.STARTER_DECKS.duplicate()
	pool.shuffle()
	m.starter_choices = pool.slice(0, 3)
	for i in m.starter_choices.size():
		row.add_child(_make_deck_widget(m.starter_choices[i], i))


func deck_summary(cards: Array) -> String:
	var counts := {}
	for c in cards:
		var id := GameData.card_id(c)
		counts[id] = int(counts.get(id, 0)) + 1
	var parts: Array[String] = []
	for id in counts:
		parts.append("%d %s" % [counts[id], GameData.card_name(id)])
	return " · ".join(parts)


func _make_deck_widget(deck: Dictionary, index: int) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(286, 268)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var style := StyleBoxFlat.new()
	style.bg_color = Color("#16211D")
	style.border_color = UiTheme.C_GOLD_DIM
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(16)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 8
	panel.add_theme_stylebox_override("panel", style)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vb)

	var name_label := Label.new()
	name_label.text = str(deck["name"])
	UiTheme.style_subtitle(name_label)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(name_label)

	var desc_label := Label.new()
	desc_label.text = str(deck["desc"])
	desc_label.add_theme_font_size_override("font_size", 14)
	desc_label.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.custom_minimum_size = Vector2(254, 0)
	desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(desc_label)

	if deck.has("lesson"):
		var lesson := Label.new()
		lesson.text = "这套教你：" + str(deck["lesson"])
		lesson.add_theme_font_size_override("font_size", 14)
		lesson.add_theme_color_override("font_color", UiTheme.C_GOLD)
		lesson.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(lesson)

	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(fill)

	var cards_label := Label.new()
	cards_label.text = deck_summary(deck["cards"])
	cards_label.add_theme_font_size_override("font_size", 14)
	cards_label.add_theme_color_override("font_color", UiTheme.C_TEXT)
	cards_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cards_label.custom_minimum_size = Vector2(254, 0)
	cards_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(cards_label)

	panel.mouse_entered.connect(_on_deck_hover.bind(style, true))
	panel.mouse_exited.connect(_on_deck_hover.bind(style, false))
	panel.gui_input.connect(_on_widget_gui_input.bind(m._on_deck_selected.bind(index)))
	_make_focusable(panel, style, index == 0, style.border_color)
	return panel


func _on_deck_hover(style: StyleBoxFlat, hovered: bool) -> void:
	style.border_color = UiTheme.C_GOLD if hovered else UiTheme.C_GOLD_DIM


func _on_widget_gui_input(event: InputEvent, on_click: Callable) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		on_click.call_deferred()
		return
	# 手柄/键盘：卡片拿到焦点时，确认键等价于点它一下。
	# 没有这一条，模式和牌组这些「卡片」就只能用鼠标选，手柄一进面板就卡死。
	if event.is_action_pressed("ui_accept"):
		on_click.call_deferred()


# 让一张卡片进手柄的焦点链。
#   focus_mode = FOCUS_ALL   —— 否则方向键跳过它（Label/PanelContainer 默认 NONE）
#   focus_entered 复用悬停那套金边 —— 玩家得看得见「现在选的是哪一张」
#   first = true 时自动抓焦 —— 面板打开时没有焦点起点，方向键就是「没反应」
func _make_focusable(panel: Control, style: StyleBoxFlat, first := false,
		base_border: Color = Color.TRANSPARENT) -> void:
	var base: Color = base_border if base_border.a > 0.0 else style.border_color
	panel.focus_mode = Control.FOCUS_ALL
	panel.focus_entered.connect(func() -> void: style.border_color = UiTheme.C_GOLD)
	panel.focus_exited.connect(func() -> void: style.border_color = base)
	if first:
		panel.call_deferred("grab_focus")


# ------------------------------------------------------------
#  天赋三选一
# ------------------------------------------------------------
func show_augment_select() -> void:
	var pool: Array = []
	# 把已选列表传进去：同组互斥的天赋（三张押注表）不会再冒出来，
	# 否则玩家拿到第二个时它只会把第一个的整张表盖掉，等于白选。
	for id in GameData.augment_pool(Profile.mode, m.used_augments):
		if not m.used_augments.has(id):
			pool.append(id)

	# 天赋全部拿光了：直接继续，别把玩家卡在一个空列表前
	if pool.is_empty():
		m.overlay.visible = false
		clear()
		m._start_battle()
		return

	_begin()
	var max_aug := GameData.mode_augments(Profile.mode)
	_title("选择你的天赋（%d / %d）" % [
		m.used_augments.size() + 1, max_aug,
	], 28)
	_sub("改的是规则，不是数值。整局只有这 %d 次机会。" % max_aug,
		15, Color(0.75, 0.75, 0.8))

	var row := _row(18)
	# 候选顺序也走局内 RNG：每日挑战里同一天两局，三张卡摆的位置要一样
	m.shuffle_rng(pool)
	for i in pool.slice(0, 3).size():
		var aid := str(pool[i])
		var card: Control = m.cards.make_augment(aid, m._on_augment_clicked.bind(aid))
		row.add_child(card)
		_make_focusable(card, card.get_meta("card_style"), i == 0)


# ------------------------------------------------------------
#  手牌超上限：玩家自己挑要丢的牌
# ------------------------------------------------------------
#  每回合摸牌允许暂时超过 hand_cap，超出的部分由玩家选，不替玩家决定。
func show_hand_discard(hand: Array, over: int, on_confirm: Callable) -> void:
	_begin()
	_title("手牌超出上限", 28, UiTheme.C_GOLD)
	_sub("这回合多摸了 %d 张。挑 %d 张丢进弃牌堆，剩下的才留在手里。" % [over, over],
		15, Color(0.78, 0.78, 0.82))

	var picked: Array = []
	var row := _row(8)
	var confirm := Button.new()
	for i in hand.size():
		var card: Control = m.cards.make_card(hand[i], Callable(), Callable(), 0.58)
		card.gui_input.connect(_discard_input.bind(i, row, picked, confirm, over))
		row.add_child(card)
		_make_focusable(card, card.get_meta("card_style"), i == 0)

	confirm.text = "丢弃 %d 张" % over
	confirm.disabled = true
	confirm.custom_minimum_size = Vector2(200, 44)
	confirm.pressed.connect(func() -> void: on_confirm.call(picked.duplicate()))
	m.overlay_box.add_child(confirm)


func _discard_input(e: InputEvent, i: int, row: HBoxContainer, picked: Array,
		confirm: Button, over: int) -> void:
	# 鼠标点 / 手柄在焦点卡上按确认 —— 两种都算「选这张」
	var is_click: bool = (e is InputEventMouseButton) \
		and (e as InputEventMouseButton).pressed \
		and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if not (is_click or e.is_action_pressed("ui_accept")):
		return
	if picked.has(i):
		picked.erase(i)
	elif picked.size() < over:
		picked.append(i)
	for j in row.get_child_count():
		var c: Control = row.get_child(j)
		c.modulate = Color(0.55, 0.55, 0.55) if picked.has(j) else Color.WHITE
	confirm.disabled = picked.size() != over
	confirm.text = "丢 弃" if picked.size() == over else "丢弃 %d 张（已选 %d）" % [over, picked.size()]


# ------------------------------------------------------------
#  战利品三选一（Boss 战后）
# ------------------------------------------------------------
func show_loot_select(choices: Array) -> void:
	_begin()
	_title("战 利 品", 30, UiTheme.C_GOLD)
	_sub("选一张带进牌组 —— 撤离成功之后，它才真正归你。", 15, Color(0.78, 0.78, 0.82))

	var row := _row(18)
	for i in choices.size():
		# 战利品用普通 2D 卡（镭射已经是 CardView 里的一层，三张会自动一致）
		# 卡背朝上摆出来，再一张张翻开 —— 直接摊三张卡面，等于把「抽到东西」这件事
		# 跳过了，玩家看到的是「又一个选卡列表」。
		var box := Control.new()
		var front: Control = m.cards.make_card(choices[i], m._on_loot_picked.bind(i))
		var back: Control = m.cards.make_card_back()
		box.custom_minimum_size = Vector2(200, 279)
		front.visible = false
		front.scale = Vector2(0.04, 1.0)
		back.pivot_offset = Vector2(100, 139)
		front.pivot_offset = Vector2(100, 139)
		box.add_child(back)
		box.add_child(front)
		row.add_child(box)
		# front 开局 visible=false（要播翻牌），抓不了焦点；焦点挂在 box 上，
		# 高亮转发给 front 的边框，确认键等价于点这张牌。
		_make_focusable(box, front.get_meta("card_style"), i == 0)
		box.gui_input.connect(_on_widget_gui_input.bind(m._on_loot_picked.bind(i)))

		# Tween 必须绑在 box 上（box.create_tween），不能用 m.create_tween()：
		# 玩家在翻牌动画还没播完时点掉面板，panel 被 free，SceneTree 的 tween 仍会
		# 跑完回调，于是 back / front 变成已释放对象 —— 控制台刷
		# 「Lambda capture at index 0 was freed」+ visible 赋值到 Nil。
		# 绑节点之后节点一释放 tween 自动失效，回调不会执行。
		var tw: Tween = box.create_tween()
		tw.tween_interval(0.16 + 0.13 * float(i))
		tw.tween_property(back, "scale:x", 0.04, 0.08)
		tw.tween_callback(func() -> void:
			back.visible = false
			front.visible = true
		)
		tw.tween_property(front, "scale:x", 1.0, 0.10) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	var skip := Button.new()
	skip.text = "都不要"
	skip.custom_minimum_size = Vector2(140, 40)
	skip.pressed.connect(m._skip_loot)
	m.overlay_box.add_child(skip)


# ------------------------------------------------------------
#  局内插曲
# ------------------------------------------------------------
#  一页纸：标题、正文、一个「收下」和一个「算了」。
#  卖卡事件把战利品直接摊在台上，点哪张卖哪张 —— 比「先选事件、再弹一层选卡」少一层。
func show_event(ev: Dictionary, loot: Array, on_pick: Callable) -> void:
	_begin()
	_title(str(ev.get("title", "")), 30, UiTheme.C_GOLD)
	_sub(str(ev.get("body", "")), 16, Color(0.80, 0.80, 0.84))

	match str(ev.get("kind", "")):
		"sell":
			_sub("只收你还没带走的那几张　·　牌组里的东西他不碰", 13, Color(0.58, 0.58, 0.62))
			var row := _row(16)
			# 战利品可能攒了好几张：多了就缩一档，别把一行撑出屏幕
			var sc := 0.8 if loot.size() <= 5 else 0.62
			for i in loot.size():
				var card: Dictionary = loot[i]
				var box := VBoxContainer.new()
				box.add_theme_constant_override("separation", 6)
				box.add_child(m.cards.make_card(card, on_pick.bind("sell", i), Callable(), sc))
				var tag := Label.new()
				tag.text = "卖 %d 金" % GameData.event_sell_price(card)
				tag.add_theme_font_size_override("font_size", 15)
				tag.add_theme_color_override("font_color", UiTheme.C_GOLD)
				tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				box.add_child(tag)
				row.add_child(box)
		"gold":
			_accept_button("收下（+%d 金）" % GameData.EVENT_GOLD, on_pick)
		"heal":
			var b := _accept_button("喝一杯（-%d 金，回 %d 本金）" % [GameData.EVENT_HEAL_COST, GameData.EVENT_HEAL], on_pick)
			# 钱不够就直接说清楚还差多少，不给一个点了没反应的按钮
			if m.run_loot < GameData.EVENT_HEAL_COST:
				b.disabled = true
				b.text = "喝一杯（要 %d 金，你只有 %d）" % [GameData.EVENT_HEAL_COST, m.run_loot]
		"augment":
			_accept_button("收下", on_pick)

	var no := Button.new()
	no.text = "算了"
	no.custom_minimum_size = Vector2(140, 40)
	no.pressed.connect(on_pick.bind("no", -1))
	m.overlay_box.add_child(no)


func _accept_button(text: String, on_pick: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260, 44)
	b.pressed.connect(on_pick.bind("accept", -1))
	m.overlay_box.add_child(b)
	return b


# ------------------------------------------------------------
#  破产
# ------------------------------------------------------------
func show_tutorial_done(won: bool, gold: int) -> void:
	_begin()
	_title("教 学 结 束", 34, UiTheme.C_GOLD if won else UiTheme.C_TEXT_DIM)
	var body := ""
	if won:
		body = "你走完了一整个回合：押注 → 出牌 → 骰子 → 倍率 → 收手 → 庄家回手。\n正式局里就是这个循环，只是押注可以换档、牌会越买越多。"
	else:
		body = "你中途退出了。规则不用背 —— 真打的时候，每张卡面写的都是当前押注下的真数字。"
	if gold > 0:
		body += "\n\n第一次通过，送你 %d 金币，已经进银行。" % gold
	else:
		body += "\n\n金币这次没有（教程奖励只能领一次）。"
	_sub(body, 17, Color(0.78, 0.78, 0.82))

	_sub("记住一件事就够了：倍率是乘出来的。\n压注 +1 之后，加倍是把当前的倍率乘 2 —— 1 → 2 → 4，不是加两次。", 16, UiTheme.C_GOLD_DIM)

	var row := _row(16)
	var real := Button.new()
	real.text = "真的打一局"
	real.custom_minimum_size = Vector2(190, 52)
	real.pressed.connect(m._restart)
	row.add_child(real)

	var home := Button.new()
	home.text = "回到主页"
	home.custom_minimum_size = Vector2(190, 52)
	home.pressed.connect(m._go_home)
	row.add_child(home)


func show_game_over() -> void:
	_begin()
	_title("你破产了", 34)
	if GameData.mode_loses_deck(Profile.mode):
		if m.run_augments.has("policy"):
			_sub("本金 %d、桌面上的 %d 金币和 %d 张战利品，全部输光。\n「保单」生效 —— 带进来的这副牌组还在，也没进当铺。\n银行里的 %d 还在。" % [
				m.run_hp, m.run_loot, m.run_loot_cards.size(), Profile.bank,
			], 16, Color(0.75, 0.75, 0.8))
		else:
			_sub("本金 %d、桌面上的 %d 金币和 %d 张战利品，全部输光。\n带进来的这副牌组进了当铺 —— 下一局起可以按身价的 60%% 赎回来。\n银行里的 %d 还在。" % [
				m.run_hp, m.run_loot, m.run_loot_cards.size(), Profile.bank,
			], 16, Color(0.75, 0.75, 0.8))
	else:
		_sub("本金 %d、桌面上的 %d 金币和 %d 张战利品，全部输光。\n但这是新手场 —— 带进来的这副牌组还在。\n银行里的 %d 也还在。" % [
			m.run_hp, m.run_loot, m.run_loot_cards.size(), Profile.bank,
		], 16, Color(0.75, 0.75, 0.8))

	m.run_loot = 0
	# 街机式的「差一点」：把这一局打到哪说清楚，再给最高分当靶子。
	# 输了的人最想知道的是「我离目标多远」，不是一句「你破产了」。
	_sub("最高分 %d　｜　这一局打到第 %d 阶段" % [
		Profile.best_score, m.stage_index + 1,
	], 18, UiTheme.C_GOLD_DIM)
	if Profile.first_time("bankrupt"):
		if GameData.mode_loses_deck(Profile.mode):
			_tip("牌组进了当铺，不是没了 —— 下一局之后可以到主页的「当铺」里赎回来。")
		else:
			_tip("新手场输了不上税：牌组还在，只是这一局的钱和卡白打了。")
	add_end_buttons("重新开始")


# ------------------------------------------------------------
#  撤离点
# ------------------------------------------------------------
func show_extract() -> void:
	_begin()

	var starts_new_stage: bool = m.fight_index >= m.stage_fights.size()
	var last_stage: bool = starts_new_stage and m.stage_index + 1 >= GameData.RUN_STAGES
	var next_hint := "继续 → 阶段 %d" % (m.stage_index + 2) if starts_new_stage else "继续 → 下一场"
	var kind: String = GameData.boss_kind(Profile.mode, m.stage_index, m.fight_index - 1)
	# 每阶段结束都能进撤离点：前两个阶段没有 Boss，文案就写「打完了本阶段全部场」。
	var beat := "大 Boss" if kind == "bigboss" else ("小 Boss" if kind == "miniboss" else "本阶段全部 %d 场" % m.stage_fights.size())

	_title("撤 离 点", 32, UiTheme.C_GOLD)
	_sub("你打过了%s。\n现在桌上有 %d 金币（银行已有 %d）—— 带着它走，还是继续押下去？" % [
		beat,
		m.run_loot,
		Profile.bank,
	], 17, Color(0.78, 0.78, 0.82))

	_sub(extract_note(), 15, Color(0.62, 0.66, 0.60))

	if m.daily:
		_sub("每日挑战 · %s　同一天所有人、同一副牌序。" % m.daily_day,
			14, Color(0.55, 0.60, 0.55))

	if Profile.first_time("extract"):
		_tip("离场 = 拿走桌上的钱。继续 = 再赌一个阶段，输了全没。")

	var row := _row(16)

	var leave := Button.new()
	leave.text = "收手离场（带走 %d）" % m.run_loot
	leave.custom_minimum_size = Vector2(230, 54)
	leave.pressed.connect(m._do_extract)
	row.add_child(leave)
	# 手柄/键盘：撤离面板默认焦点在「收手离场」，方向键可切到「继续」
	leave.grab_focus()

	if not last_stage:
		var push := Button.new()
		push.text = next_hint
		push.custom_minimum_size = Vector2(190, 54)
		push.pressed.connect(m._continue_run)
		row.add_child(push)


func extract_note() -> String:
	var starts_new_stage: bool = m.fight_index >= m.stage_fights.size()
	var max_aug := GameData.mode_augments(Profile.mode)
	if not starts_new_stage:
		return "继续：同一阶段的下半场，庄家不会变强。"
	if m.used_augments.size() < max_aug:
		return "继续：进入阶段 %d，先选一个天赋（第 %d / %d 个）。" % [
			m.stage_index + 2, m.used_augments.size() + 1, max_aug,
		]
	return "继续：进入阶段 %d —— 天赋已经拿满 %d 个，往后只会越来越难。" % [
		m.stage_index + 2, max_aug,
	]


# ------------------------------------------------------------
#  离场结算
# ------------------------------------------------------------
func show_extract_summary(carried: int, cards_carried: int = 0, forged: Dictionary = {},
		score: int = 0, is_record: bool = false, streak: int = 0) -> void:
	_begin()
	_title("你收手了" + (" · 今日通关" if m.daily else ""), 32, UiTheme.C_GOLD)
	# 钱要「数」出来，不是一句话告诉你带出了多少。
	# 这一局所有的小心翼翼都兑现在这个数字上，它值得多停 0.7 秒。
	var gold := Label.new()
	gold.text = "+0"
	gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gold.add_theme_font_size_override("font_size", 58)
	gold.add_theme_color_override("font_color", UiTheme.C_GOLD)
	gold.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	gold.add_theme_constant_override("shadow_offset_y", 3)
	m.overlay_box.add_child(gold)
	# 同样绑在 gold 上：0.7 秒的滚动里玩家点「再进一次赌场」，面板一清
	# 回调里的 gold 就是已释放对象（见 show_loot_select 里的同一处坑）。
	var tw_gold: Tween = gold.create_tween()
	tw_gold.tween_method(func(v: float) -> void: gold.text = "+%d" % int(round(v)),
		0.0, float(carried), 0.70).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_gold.tween_callback(func() -> void: m.juice.kick(gold, 1.10, 0.18))
	var body := "带出 %d 金币，全部进了银行。" % carried
	if cards_carried > 0:
		body += "\n%d 张战利品卡已加入收藏。" % cards_carried
	if not forged.is_empty():
		body += "\n「锻炉」把「%s」永久升到了 Lv%d。" % [
			GameData.card_name(forged), GameData.card_lv(forged)]
	if m.daily:
		body += "\n每日挑战免入场费　｜　银行现有 %d" % Profile.bank
	else:
		var fee := GameData.mode_fee(Profile.mode)
		if fee > 0:
			body += "\n本次入场费 -%d　｜　银行现有 %d" % [fee, Profile.bank]
		else:
			body += "\n免入场费　｜　银行现有 %d" % Profile.bank
	_sub(body, 16, Color(0.78, 0.78, 0.82))

	if Profile.first_time("extract_done"):
		_tip("这 %d 金币进了银行 —— 下次开局前能去「卡店」买卡。" % carried)

	# 街机式得分：金币是经济（会被花掉），分数才是「这一局打得多好」的单一数字。
	# 破纪录要大声说出来 —— 那是玩家下一把的直接动机。
	var score_line := "本局得分 %d" % score
	if is_record:
		score_line += "　　★ 新纪录 ★"
	else:
		score_line += "　　最高 %d" % Profile.best_score
	_sub(score_line, 26, UiTheme.C_GOLD_HI if is_record else UiTheme.C_GOLD_DIM)
	if streak >= 2:
		_sub("连胜 %d 局 —— 连赢下去的局分数更高" % streak, 16, Color(0.95, 0.78, 0.45))

	add_end_buttons("再赌一局", m.run_augments.has("continue_run"))


# ------------------------------------------------------------
#  本局牌组 / 还没带出的战利品（战斗里右边那个小按钮）
# ------------------------------------------------------------
# 战况里小卡的缩放：0.40 × (200×279) = 80×112，一排 9 张还留得住间距
const THUMB_SC := 0.40


func show_run_deck(deck: Array, loot: Array, gold: int, hp: int) -> void:
	_begin()
	_title("本 局 战 况", 28, UiTheme.C_GOLD)

	# 手牌 / 抽牌堆 / 弃牌堆 分三块。
	# 原来只有一行「Lv1 压注 ×3」的文字列表：玩家打出一张牌，它既不在手上了、
	# 也不在「牌组」那行里，就以为牌丢了。三堆分开摆，牌在哪一目了然。
	var hand: Array = []
	var draw: Array = []
	var disc: Array = []
	if m.combat != null:
		hand = m.combat.player.hand
		draw = m.combat.player.draw_pile
		disc = m.combat.player.discard_pile
	_sub("本金 %d　｜　桌上金币 +%d　｜　牌组共 %d 张" % [hp, gold, deck.size()],
		15, Color(0.78, 0.78, 0.82))

	_deck_section("手牌（这回合还能打）", hand)
	_deck_section("抽牌堆（还没抽到）", draw)
	_deck_section("弃牌堆（打出去的）", disc)

	# 战利品：撤离成功才进收藏 —— 这句话必须出现在界面上，不然玩家以为是白给的
	var loot_head := Label.new()
	loot_head.text = "战利品 %d 张（撤离成功才带得走）" % loot.size()
	loot_head.add_theme_font_size_override("font_size", 16)
	loot_head.add_theme_color_override("font_color", Color("#E0B453"))
	loot_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.overlay_box.add_child(loot_head)

	if loot.size() > 0:
		var lrow := _row(10)
		for c in loot:
			lrow.add_child(m.cards.make_card(
				c, m._show_run_card.bind(c), Callable(), THUMB_SC,
				GameData.desc_at_bet(c, m.selected_bet)))
	else:
		_sub("这一局还没拿到战利品。", 14, UiTheme.C_TEXT_DIM)

	var close := Button.new()
	close.text = "关 闭"
	close.custom_minimum_size = Vector2(160, 44)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(m._close_run_deck)
	m.overlay_box.add_child(close)


# 一块牌堆：标题 + 一排能点开的小牌。牌数多时最多列 9 张，剩下的写个「+N」。
func _deck_section(title: String, cards: Array) -> void:
	var head := Label.new()
	head.text = "%s　%d 张" % [title, cards.size()]
	head.add_theme_font_size_override("font_size", 14)
	head.add_theme_color_override("font_color", UiTheme.C_GOLD_DIM)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.overlay_box.add_child(head)
	if cards.is_empty():
		_sub("（空）", 13, UiTheme.C_TEXT_DIM)
		return
	var row := _row(6)
	for i in mini(cards.size(), 9):
		row.add_child(m.cards.make_card(
			cards[i], m._show_run_card.bind(cards[i]), Callable(), THUMB_SC,
			GameData.desc_at_bet(cards[i], m.selected_bet)))
	if cards.size() > 9:
		_sub("…还有 %d 张" % (cards.size() - 9), 13, UiTheme.C_TEXT_DIM)


# 牌堆里点开一张牌：大卡面 + 当前押注档位下的描述 + 返回。
# 「返回」重新走 _open_run_deck，所以返回后三块牌堆还是最新的状态。
func show_run_card(card: Dictionary) -> void:
	clear()
	_title(GameData.card_name(card), 26, UiTheme.C_GOLD)
	var badge := GameData.card_badge(card)
	if badge != "":
		_sub(badge, 14, Color(0.72, 0.70, 0.62))

	var row := _row(16)
	row.add_child(m.cards.make_card(card, Callable(), Callable(), 1.0))

	_sub(GameData.desc_at_bet(card, m.selected_bet), 17, UiTheme.C_TEXT)

	var back := Button.new()
	back.text = "返 回"
	back.custom_minimum_size = Vector2(160, 44)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(m._open_run_deck)
	m.overlay_box.add_child(back)


# ------------------------------------------------------------
#  两个收尾按钮
# ------------------------------------------------------------
func add_end_buttons(retry_text: String, with_continue := false, same_mode := true) -> void:
	var row := _row(16)

	var retry := Button.new()
	retry.text = retry_text
	retry.custom_minimum_size = Vector2(190, 52)
	# 街机式的「再来一局」：同档位直接开打，不再让人重选一次桌。
	# 撤离/破产之后玩家的念头只有一个 —— 再来一把，别让他多点三次。
	retry.pressed.connect(m._restart_same_mode if same_mode else m._restart)
	row.add_child(retry)
	retry.grab_focus()

	var home := Button.new()
	home.text = "回到主页"
	home.custom_minimum_size = Vector2(190, 52)
	home.pressed.connect(m._go_home)
	row.add_child(home)

	# 续摊：撤离结算后不回家，在同一阶段立刻再开一局
	if with_continue:
		var again := Button.new()
		again.text = "续 摊"
		again.custom_minimum_size = Vector2(150, 52)
		again.pressed.connect(m._reopen_stage)
		row.add_child(again)
