extends RefCounted

# ============================================================
#  所有遮罩层界面：
#    起始牌组选择 / 海克斯三选一 / 撤离点 / 破产 / 离场结算
#
#  只负责画和把按钮接回去。真正的流程判断留在 main.gd。
#  m = main 那个 Control（未标注类型，方便读它的 run 状态）。
# ============================================================

const GameData = preload("res://scripts/game_data.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const Profile = preload("res://scripts/profile.gd")
const HoloCardScene = preload("res://holo_card.tscn")

# 战利品三选一是唯一用 3D 卡的地方（手牌、图鉴仍然是 2D 烘贴图）。
# 3D 卡会自己建 CardView 并烘纹理，所以这里拿到的仍然是一张"真卡"。
# 出问题就把这个开关改 false，一行退回旧的表现。
# 暂时关掉：同一父节点下多个 SubViewport 的 ViewportTexture 会解析到同一个
# 视口（三张卡显示成同一张）。单卡的图鉴详情 / holo_proto 是好的。
# （节点没有 owner，ViewportTexture 的 viewport_path 全是空的）。
# 单卡的 holo_proto 是好的；要真正接进来，得把 HoloCard3D 做成 .tscn
# 让节点有 owner。这里留一行开关，改回 true 就能再试。
var loot_3d := false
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
	label.add_theme_font_size_override("font_size", 15)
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
	_sub("三张桌子的规则一样，赌注不一样。入场费是成本，本金永远是 %d。" % GameData.RUN_HP,
		15, Color(0.75, 0.75, 0.8))

	var row := _row(18)
	for id in GameData.MODE_ORDER:
		row.add_child(_make_mode_widget(str(id)))

	if Profile.first_time("mode"):
		_tip("新手场输了不丢牌组 —— 拿新牌组来这里是安全的。")


func _make_mode_widget(id: String) -> Control:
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
	name_label.add_theme_font_size_override("font_size", 23)
	name_label.add_theme_color_override("font_color", UiTheme.C_GOLD)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(name_label)

	var fee := int(prof["fee"])
	var fee_label := Label.new()
	fee_label.text = "入场费 免费" if fee == 0 else "入场费 %d 金币" % fee
	fee_label.add_theme_font_size_override("font_size", 17)
	fee_label.add_theme_color_override(
		"font_color", Color("#8FE3B0") if fee == 0 else Color("#E0B453"))
	fee_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(fee_label)

	# 四条硬指标 —— 三档的差别全在这里，玩家不用猜
	var tiers: Array = GameData.mode_tiers(id)
	var facts: Array[String] = [
		"输了：%s" % ("只丢战利品，牌组还在" if not GameData.mode_loses_deck(id) else "牌组一起没"),
		"6 场：%d 小 / %d 中 / %d 大" % [
			tiers.count(1), tiers.count(2), tiers.count(3)],
		"金币：×%.1f" % float(prof["gold_mult"]),
		"海克斯：%d 个" % int(prof["augments"]),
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
	desc_label.add_theme_font_size_override("font_size", 13)
	desc_label.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.custom_minimum_size = Vector2(272, 0)
	desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(desc_label)

	panel.mouse_entered.connect(_on_deck_hover.bind(style, true))
	panel.mouse_exited.connect(_on_deck_hover.bind(style, false))
	panel.gui_input.connect(_on_widget_gui_input.bind(m._on_mode_picked.bind(id)))
	return panel


# ------------------------------------------------------------
#  起始牌组选择
# ------------------------------------------------------------
func show_deck_select() -> void:
	_begin()
	_title("选择你的牌组", 28)
	var hint := Label.new()
	hint.text = "第一次进赌场，挑一套。之后可以在主页的「卡组」里改。"
	hint.add_theme_font_size_override("font_size", 15)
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
	name_label.add_theme_font_size_override("font_size", 23)
	name_label.add_theme_color_override("font_color", UiTheme.C_GOLD)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(name_label)

	var desc_label := Label.new()
	desc_label.text = str(deck["desc"])
	desc_label.add_theme_font_size_override("font_size", 13)
	desc_label.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.custom_minimum_size = Vector2(254, 0)
	desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(desc_label)

	if deck.has("lesson"):
		var lesson := Label.new()
		lesson.text = "这套教你：" + str(deck["lesson"])
		lesson.add_theme_font_size_override("font_size", 13)
		lesson.add_theme_color_override("font_color", UiTheme.C_GOLD)
		lesson.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(lesson)

	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(fill)

	var cards_label := Label.new()
	cards_label.text = deck_summary(deck["cards"])
	cards_label.add_theme_font_size_override("font_size", 13)
	cards_label.add_theme_color_override("font_color", UiTheme.C_TEXT)
	cards_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cards_label.custom_minimum_size = Vector2(254, 0)
	cards_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(cards_label)

	panel.mouse_entered.connect(_on_deck_hover.bind(style, true))
	panel.mouse_exited.connect(_on_deck_hover.bind(style, false))
	panel.gui_input.connect(_on_widget_gui_input.bind(m._on_deck_selected.bind(index)))
	return panel


func _on_deck_hover(style: StyleBoxFlat, hovered: bool) -> void:
	style.border_color = UiTheme.C_GOLD if hovered else UiTheme.C_GOLD_DIM


func _on_widget_gui_input(event: InputEvent, on_click: Callable) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		on_click.call_deferred()


# ------------------------------------------------------------
#  海克斯三选一
# ------------------------------------------------------------
func show_augment_select() -> void:
	var pool: Array = []
	for id in GameData.augment_pool(Profile.mode):
		if not m.used_augments.has(id):
			pool.append(id)

	# 海克斯全部拿光了：直接继续，别把玩家卡在一个空列表前
	if pool.is_empty():
		m.overlay.visible = false
		clear()
		m._start_battle()
		return

	_begin()
	var max_aug := GameData.mode_augments(Profile.mode)
	_title("选择你的海克斯（%d / %d）" % [
		m.used_augments.size() + 1, max_aug,
	], 28)
	_sub("改的是规则，不是数值。整局只有这 %d 次机会。" % max_aug,
		15, Color(0.75, 0.75, 0.8))

	var row := _row(18)
	pool.shuffle()
	for id in pool.slice(0, 3):
		row.add_child(m.cards.make_augment(str(id), m._on_augment_clicked.bind(str(id))))


# ------------------------------------------------------------
#  战利品三选一（Boss 战后）
# ------------------------------------------------------------
func show_loot_select(choices: Array) -> void:
	_begin()
	_title("战 利 品", 30, UiTheme.C_GOLD)
	_sub("选一张带进牌组 —— 撤离成功之后，它才真正归你。", 15, Color(0.78, 0.78, 0.82))

	var row := _row(18)
	for i in choices.size():
		if loot_3d:
			# 用 .tscn 实例化：节点在场景里、有 owner，多张卡的视口纹理才不会串
			var holo = HoloCardScene.instantiate()
			row.add_child(holo)
			holo.fit_width(LOOT_CARD_W)
			holo.set_card(choices[i])
			holo.clicked.connect(m._on_loot_picked.bind(i))
		else:
			row.add_child(m.cards.make_card(choices[i], m._on_loot_picked.bind(i)))

	var skip := Button.new()
	skip.text = "都不要"
	skip.custom_minimum_size = Vector2(140, 40)
	skip.pressed.connect(m._skip_loot)
	m.overlay_box.add_child(skip)


# ------------------------------------------------------------
#  破产
# ------------------------------------------------------------
func show_game_over() -> void:
	_begin()
	_title("你破产了", 34)
	if GameData.mode_loses_deck(Profile.mode):
		if m.run_augments.has("policy"):
			_sub("本金 %d、桌面上的 %d 金币和 %d 张战利品，全部输光。\n「保单」生效 —— 带进来的这副牌组还在，也没进当铺。\n银行里的 %d 还在。" % [
				m.entry_stake, m.run_loot, m.run_loot_cards.size(), Profile.bank,
			], 16, Color(0.75, 0.75, 0.8))
		else:
			_sub("本金 %d、桌面上的 %d 金币和 %d 张战利品，全部输光。\n带进来的这副牌组进了当铺 —— 下一局起可以按身价的 60%% 赎回来。\n银行里的 %d 还在。" % [
				m.entry_stake, m.run_loot, m.run_loot_cards.size(), Profile.bank,
			], 16, Color(0.75, 0.75, 0.8))
	else:
		_sub("本金 %d、桌面上的 %d 金币和 %d 张战利品，全部输光。\n但这是新手场 —— 带进来的这副牌组还在。\n银行里的 %d 也还在。" % [
			m.entry_stake, m.run_loot, m.run_loot_cards.size(), Profile.bank,
		], 16, Color(0.75, 0.75, 0.8))

	m.run_loot = 0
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
	var next_hint := "继续 → 阶段 %d" % (m.stage_index + 2) if starts_new_stage else "继续 → 下一场"

	_title("撤 离 点", 32, UiTheme.C_GOLD)
	_sub("你打过了%s。\n现在桌上有 %d 金币（银行已有 %d）—— 带着它走，还是继续押下去？" % [
		"小 Boss" if GameData.slot_kind(m.fight_index - 1) == "miniboss" else "大 Boss",
		m.run_loot,
		Profile.bank,
	], 17, Color(0.78, 0.78, 0.82))

	_sub(extract_note(), 15, Color(0.62, 0.66, 0.60))

	if Profile.first_time("extract"):
		_tip("离场 = 拿走桌上的钱。继续 = 再赌一个阶段，输了全没。")

	var row := _row(16)

	var leave := Button.new()
	leave.text = "收手离场（带走 %d）" % m.run_loot
	leave.custom_minimum_size = Vector2(230, 54)
	leave.pressed.connect(m._do_extract)
	row.add_child(leave)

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
		return "继续：进入阶段 %d，先选一个海克斯（第 %d / %d 个）。" % [
			m.stage_index + 2, m.used_augments.size() + 1, max_aug,
		]
	return "继续：进入阶段 %d —— 海克斯已经拿满 %d 个，往后只会越来越难。" % [
		m.stage_index + 2, max_aug,
	]


# ------------------------------------------------------------
#  离场结算
# ------------------------------------------------------------
func show_extract_summary(carried: int, cards_carried: int = 0, forged: Dictionary = {}) -> void:
	_begin()
	_title("你收手了", 32, UiTheme.C_GOLD)
	var body := "带出 %d 金币，全部进了银行。" % carried
	if cards_carried > 0:
		body += "\n%d 张战利品卡已加入收藏。" % cards_carried
	if not forged.is_empty():
		body += "\n「锻炉」把「%s」永久升到了 Lv%d。" % [
			GameData.card_name(forged), GameData.card_lv(forged)]
	body += "\n本次入场费 -%d　｜　银行现有 %d" % [GameData.mode_fee(Profile.mode), Profile.bank]
	_sub(body, 16, Color(0.78, 0.78, 0.82))

	if Profile.first_time("extract_done"):
		_tip("这 %d 金币进了银行 —— 下次开局前能去「卡店」买卡。" % carried)

	add_end_buttons("再进一次赌场")


# ------------------------------------------------------------
#  两个收尾按钮
# ------------------------------------------------------------
func add_end_buttons(retry_text: String) -> void:
	var row := _row(16)

	var retry := Button.new()
	retry.text = retry_text
	retry.custom_minimum_size = Vector2(190, 52)
	retry.pressed.connect(m._restart)
	row.add_child(retry)

	var home := Button.new()
	home.text = "回到主页"
	home.custom_minimum_size = Vector2(190, 52)
	home.pressed.connect(m._go_home)
	row.add_child(home)
