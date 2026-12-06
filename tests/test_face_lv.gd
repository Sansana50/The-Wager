extends SceneTree
# 卡面等级色 + 罗马数字/档位正文色 + 海克斯竖卡与「会给这些牌」
#   godot --headless --path . --script res://tests/test_face_lv.gd

const GameData = preload("res://scripts/game_data.gd")
const CardView = preload("res://scripts/card_view.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")

var fails := 0
var total := 0
var host: Control = null
var cv: CardView = null


func _initialize() -> void:
	_run()


func _check(cond: bool, msg: String) -> void:
	total += 1
	if not cond:
		fails += 1
		printerr("  FAIL %s" % msg)


func _find_label(node: Node, text: String) -> Label:
	if node is Label and node.text == text:
		return node
	for child in node.get_children():
		var hit: Label = _find_label(child, text)
		if hit != null:
			return hit
	return null


func _find_label_contains(node: Node, text: String) -> Label:
	if node is Label and node.text.contains(text):
		return node
	for child in node.get_children():
		var hit: Label = _find_label_contains(child, text)
		if hit != null:
			return hit
	return null


func _run() -> void:
	# 隔离用户自己的卡名/描述覆盖，避免断言被真实配置污染
	GameData.override_path = "user://test_face_lv_overrides.cfg"
	GameData._overrides.clear()
	GameData._overrides_loaded = true

	host = Control.new()
	root.add_child(host)
	cv = CardView.new(host)

	# ---- 1. 等级色板：绿 / 蓝 / 紫，且三色互异 ----
	var g1: Color = GameData.lv_face_color(1)
	var b2: Color = GameData.lv_face_color(2)
	var p3: Color = GameData.lv_face_color(3)
	_check(not g1.is_equal_approx(b2) and not b2.is_equal_approx(p3) and not g1.is_equal_approx(p3),
		"LV_FACE 三色互异")
	_check(g1.g > g1.r and g1.g > g1.b, "Lv1 是绿色（g 最大）")
	_check(b2.b > b2.g and b2.g > b2.r, "Lv2 是蓝色（b 最大且 g>r）")
	_check(p3.b > p3.r and p3.r > p3.g, "Lv3 是紫色（b 最大且 r>g）")

	# ---- 2. 卡面：底色 = 鲜艳流派色，罗马数字 = 等级高光色，档位 = 流派亮色 ----
	var press_col: Color = UiTheme.archetype_color(GameData.card_tags(GameData.make_card("press", 1, "")))
	for lv in [1, 2, 3]:
		var card: Dictionary = GameData.make_card("press", lv, "")
		var panel: Control = cv.make_card(card, Callable())
		root.add_child(panel)
		var style: StyleBoxFlat = panel.get_meta("card_style")
		_check(style.border_color.is_equal_approx(press_col),
			"Lv%d 边框 = 鲜艳流派色" % lv)
		var art := panel.get_child(0).get_child(0) as TextureRect
		var img: Image = art.texture.get_image()
		var px := img.get_pixelv(Vector2i(img.get_width() / 2, int(img.get_height() * 0.34)))
		_check(px.r > px.g * 1.6 and px.r > px.b * 1.6, "Lv%d 压系卡图中心保持鲜艳宝石红主色（r=%.2f,g=%.2f,b=%.2f）" % [lv, px.r, px.g, px.b])
		var numeral: Label = _find_label(panel, GameData.roman_level(lv))
		var expect_lv_col := UiTheme.C_TEXT if lv <= 1 else (Color("#89C4F4") if lv == 2 else UiTheme.C_GOLD_HI)
		_check(numeral != null and numeral.get_theme_color("font_color").is_equal_approx(expect_lv_col),
			"Lv%d 罗马数字 = 等级高光色" % lv)
		var tier_l: Label = _find_label(panel, GameData.TIER_NAMES[GameData.card_tier(card)])
		_check(tier_l != null and tier_l.get_theme_color("font_color").is_equal_approx(press_col.lightened(0.28)),
			"Lv%d 档位文字 = 流派亮色" % lv)
		panel.queue_free()

	# 底牌不受等级色影响，还是金
	var ace: Dictionary = GameData.make_card("ace", 3, "")
	var ace_panel: Control = cv.make_card(ace, Callable())
	root.add_child(ace_panel)
	var ace_style: StyleBoxFlat = ace_panel.get_meta("card_style")
	_check(ace_style.border_color == UiTheme.C_GOLD, "底牌边框保持金色")
	ace_panel.queue_free()

	# ---- 3. 海克斯竖卡 + 「会给这些牌」 ----
	var ap: Control = cv.make_augment("to_poor", Callable())
	root.add_child(ap)
	var ms: Vector2 = ap.custom_minimum_size
	_check(absf(ms.y - ms.x / CardView.CARD_RATIO) < 1.0, "海克斯卡比例 = 卡牌比例")
	_check(ms.x >= 230.0 and ms.y >= 300.0, "海克斯卡是竖卡（%dx%d）" % [int(ms.x), int(ms.y)])
	for granted in ["血契", "末路", "反扑"]:
		_check(_find_label_contains(ap, granted) != null, "转行·穷途列出「%s」" % granted)
	_check(_find_label(ap, "会给这些牌：") != null, "转行·穷途有「会给这些牌：」标题")
	ap.queue_free()

	var plain: Control = cv.make_augment("iron_grip", Callable())
	root.add_child(plain)
	_check(_find_label(plain, "会给这些牌：") == null, "普通海克斯不列卡")
	plain.queue_free()

	# ---- 4. grants 映射与 id 查询 ----
	_check(GameData.augment_grants("to_poor").size() == 3, "to_poor 三组卡")
	_check(GameData.augment_grants("iron_grip").is_empty(), "iron_grip 无 grants")
	var g0: Array = GameData.augment_grants("to_poor")[0]
	_check(str(g0[0]) == "bloodpact" and int(g0[1]) == 4, "to_poor 第一组 = 血契×4")
	_check(GameData.card_name_by_id("bloodpact") == "血契", "id → 卡名")
	_check(GameData.card_desc_by_id("bloodpact", 1) != "", "id → Lv1 描述")
	_check(GameData.card_name_by_id("no_such") == "no_such", "坏 id 回退 id 本身")

	if fails == 0:
		print("ALL PASS (%d)" % total)
		quit(0)
	else:
		printerr("  FAIL %d/%d" % [fails, total])
		quit(1)
		return
