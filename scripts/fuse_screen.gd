extends Control

# ============================================================
#  合成：3 张同名同级 → 1 张高一级
#
#  产物没有词条 —— 所以「等级管数值、词条管机制」这条界线
#  是机制自带的，不靠玩家自觉。
#
#  卡组里的牌不参与合成：合成如果悄悄改动玩家配好的 9 张，
#  下次开局会看到一套不认识的牌组。
# ============================================================

const UiTheme = preload("res://scripts/ui_theme.gd")
const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")
const CardView = preload("res://scripts/card_view.gd")
const Sfx = preload("res://scripts/sfx.gd")

# 合成行里那个「产物预览」的缩放
const PREVIEW_SC := 0.46

var cards = null
var list: VBoxContainer
var head_label: Label
var hint_label: Label
var confirm_overlay: PanelContainer
var confirm_box: VBoxContainer
var _pending := {}


func _ready() -> void:
	# 场景一进来就把焦点交给第一个可交互控件，手柄不用先瞎按一下
	UiTheme.focus_first(self)
	theme = UiTheme.build_theme()
	Sfx.setup(self)
	UiTheme.add_background(self)
	cards = CardView.new(self)
	Profile.ensure_ready()
	var args := OS.get_cmdline_user_args()
	if "shotfuse" in args or "shotconfirm" in args:
		# 开发用：塞一堆同名卡，让合成列表有内容
		for i in 4:
			Profile.collection.append(GameData.make_card("press", 1, ""))
			Profile.collection.append(GameData.make_card("double", 1, ""))
		Profile.collection.append(GameData.make_card("press", 1, "lone"))
		Profile.collection.append(GameData.make_card("guard", 1, ""))
		Profile.collection.append(GameData.make_card("guard", 1, ""))
		Profile.collection.append(GameData.make_card("moat", 1, ""))
	_build()
	if "shotconfirm" in args:
		_ask_confirm("press", 1, 1)
	if "shotfuse" in args or "shotconfirm" in args or "shot" in args:
		_capture()


func _capture() -> void:
	await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_png("user://shot.png")
	print("SHOT_SAVED")
	get_tree().quit()


func _build() -> void:
	for child in get_children():
		if child is MarginContainer:
			child.queue_free()

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	margin.add_child(vb)

	# ---- 顶栏 ----
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	vb.add_child(top)

	var back := Button.new()
	back.text = "← 返回"
	back.custom_minimum_size = Vector2(110, 40)
	back.pressed.connect(_go_back)
	top.add_child(back)

	var title := Label.new()
	title.text = "合 成"
	UiTheme.style_title(title)
	top.add_child(title)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	var bank_label := Label.new()
	bank_label.text = "收藏 %d 张" % Profile.collection.size()
	bank_label.add_theme_font_size_override("font_size", 16)
	bank_label.add_theme_color_override("font_color", Color("#8FE3B0"))
	top.add_child(bank_label)

	var rule := Label.new()
	rule.text = "%d 张「同名 + 同级」→ 1 张高一级。\n合成出来的卡没有词条 —— 等级管数值，词条管机制，两者不能混在一起。\n卡组里的牌不参与合成；想拿它们当素材，先去卡组页移出来。" % Profile.FUSE_COST
	rule.add_theme_font_size_override("font_size", 14)
	rule.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	vb.add_child(rule)

	hint_label = Label.new()
	hint_label.add_theme_font_size_override("font_size", 16)
	vb.add_child(hint_label)

	# ---- 列表 ----
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)

	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	_refresh()
	if confirm_overlay != null:
		move_child(confirm_overlay, -1)


# ------------------------------------------------------------
#  列表
# ------------------------------------------------------------
func _refresh() -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()

	head_label = Label.new()
	head_label.add_theme_font_size_override("font_size", 16)
	head_label.add_theme_color_override("font_color", UiTheme.C_TEXT)
	head_label.text = "可以合成　共 %d 组" % Profile.fuse_groups().size()
	list.add_child(head_label)

	if not Profile.fusion_unlocked():
		hint_label.text = "收藏只有 %d 张，不够 %d 张，暂时不能合成 —— 合成会掉牌，得先确保你还凑得出一套 9 张的卡组。" % [
			Profile.collection.size(), Profile.FUSE_MIN_COLLECTION,
		]
		hint_label.add_theme_color_override("font_color", Color(0.9, 0.75, 0.45))
		return

	var groups := Profile.fuse_groups()
	if groups.is_empty():
		hint_label.text = "凑不齐 %d 张同名同级的卡。同名卡在卡组里最多 %d 张，多出来的留着合成。" % [
			Profile.FUSE_COST, Profile.MAX_SAME_CARD,
		]
		hint_label.add_theme_color_override("font_color", Color(0.55, 0.6, 0.55))
		return

	hint_label.text = ""

	for g in groups:
		list.add_child(_row(g))


func _row(g: Dictionary) -> Control:
	var id: String = str(g["id"])
	var lv: int = int(g["lv"])
	var have: int = int(g["have"])

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#101A16")
	style.border_color = Color("#2C4438")
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	panel.add_child(hb)

	# 产物预览：玩家最关心的是「合出来是什么」
	var preview := GameData.make_card(id, lv + 1, "")
	hb.add_child(cards.make_card(preview, func() -> void: pass, Callable(), PREVIEW_SC))

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(info)

	var name_label := Label.new()
	name_label.text = "%s　%s → %s" % [
		GameData.card_name(id),
		GameData.roman_level(lv),
		GameData.roman_level(lv + 1),
	]
	UiTheme.style_subtitle(name_label)
	info.add_child(name_label)

	var count_label := Label.new()
	count_label.add_theme_font_size_override("font_size", 16)
	count_label.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	var spare := have
	count_label.text = "可用的同名同级卡 %d 张（需要 %d 张）" % [spare, Profile.FUSE_COST]
	info.add_child(count_label)

	var affixes: int = Profile.fuse_affix_count(id, lv)
	if affixes > 0:
		var warn := Label.new()
		warn.text = "其中 %d 张带词条 —— 合成会吃掉这些词条" % affixes
		warn.add_theme_font_size_override("font_size", 14)
		warn.add_theme_color_override("font_color", Color(0.95, 0.6, 0.45))
		info.add_child(warn)

	var price := Label.new()
	price.text = "产物的原价 %d 金币" % GameData.card_price(preview)
	price.add_theme_font_size_override("font_size", 14)
	price.add_theme_color_override("font_color", Color(0.6, 0.62, 0.56))
	info.add_child(price)

	var btn := Button.new()
	btn.text = "合 成"
	btn.custom_minimum_size = Vector2(140, 52)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(_try_fuse.bind(id, lv))
	hb.add_child(btn)

	return panel


# ------------------------------------------------------------
#  合成（带词条二次确认）
# ------------------------------------------------------------
func _try_fuse(id: String, lv: int) -> void:
	var affixes := Profile.fuse_affix_count(id, lv)
	if affixes > 0:
		_ask_confirm(id, lv, affixes)
		return
	_do_fuse(id, lv)


func _do_fuse(id: String, lv: int) -> void:
	var fused := Profile.fuse(id, lv)
	_close_confirm()
	_build()
	if fused.is_empty():
		Sfx.play("deny")
	else:
		Sfx.play("fuse")
		hint_label.text = "合成成功：%s %s" % [
			GameData.card_name(fused), GameData.roman_level(GameData.card_lv(fused)),
		]
		hint_label.add_theme_color_override("font_color", Color(0.55, 0.85, 0.62))


func _ensure_confirm() -> void:
	if confirm_overlay != null:
		move_child(confirm_overlay, -1)
		return
	confirm_overlay = PanelContainer.new()
	add_child(confirm_overlay)
	confirm_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.02, 0.05, 0.04, 0.97)
	confirm_overlay.add_theme_stylebox_override("panel", st)
	confirm_overlay.visible = false

	var center := CenterContainer.new()
	confirm_overlay.add_child(center)

	confirm_box = VBoxContainer.new()
	confirm_box.add_theme_constant_override("separation", 14)
	confirm_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(confirm_box)


func _close_confirm() -> void:
	if confirm_overlay != null:
		confirm_overlay.visible = false


func _ask_confirm(id: String, lv: int, affixes: int) -> void:
	_ensure_confirm()
	for child in confirm_box.get_children():
		confirm_box.remove_child(child)
		child.queue_free()

	var title := Label.new()
	title.text = "词条会消失"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("#FF9E6B"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm_box.add_child(title)

	var body := Label.new()
	body.text = "这次合成会消耗 %d 张带词条的同名牌，它们的词条全部消失。\n产出的是 %s %s，没有词条。" % [
		affixes,
		GameData.card_name(id),
		GameData.roman_level(lv + 1),
	]
	body.add_theme_font_size_override("font_size", 16)
	body.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm_box.add_child(body)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	confirm_box.add_child(row)

	var yes := Button.new()
	yes.text = "确认合成"
	yes.custom_minimum_size = Vector2(160, 46)
	yes.pressed.connect(_do_fuse.bind(id, lv))
	row.add_child(yes)

	var no := Button.new()
	no.text = "取消"
	no.custom_minimum_size = Vector2(120, 46)
	no.pressed.connect(_close_confirm)
	row.add_child(no)

	confirm_overlay.visible = true


func _go_back() -> void:
	get_tree().change_scene_to_file("res://menu.tscn")


# Esc：先关「要不要拿带词条的卡当材料」的确认框，没有再返回主页
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if confirm_overlay != null and confirm_overlay.visible:
		_close_confirm()
	else:
		_go_back()
