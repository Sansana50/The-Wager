extends Control

# ============================================================
#  卡图方案预览页（只在给方案确认时用，不影响正式界面）
#
#  四格并排展示同一组卡在「越来越花」的四种状态：
#    现状 → ①稀有度色带 → ②+流派纹样 → ③+等级水印+名字下细线
#
#  运行：
#    Godot --path godot-m0 card_art_preview.tscn -- shotart
#  会把截图写到 user://shot.png 后退出。
# ============================================================

const GameData = preload("res://scripts/game_data.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const CardView = preload("res://scripts/card_view.gd")

const SC := 0.62

## 每个方案展示的四张牌：小注/压、中注/守、重注/穷(Lv3，用来看水印)、小注/快
const SHOWCASE := [["press", 1], ["bulwark", 1], ["burn", 3], ["greedy", 1]]

const VARIANTS := [
	["现状（无装饰）", 0],
	["① 稀有度色带", 1],
	["② ＋流派纹样", 3],
	["③ ＋流派水印 ＋名字下细线", 7],
]

var cards: CardView
var shooting := "shotart" in OS.get_cmdline_user_args()


func _ready() -> void:
	UiTheme.add_background(self)
	cards = CardView.new(self)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var title := Label.new()
	title.text = "卡图方案预览　·　同一组牌的四档装饰"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UiTheme.C_GOLD)
	root.add_child(title)

	var wrap := CenterContainer.new()
	root.add_child(wrap)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 14)
	wrap.add_child(grid)

	for v in VARIANTS:
		grid.add_child(_build_block(str(v[0]), int(v[1]), SC))

	# 最后一行：手牌里的实际大小（sc = 1.0），确认小尺寸下也读得出来
	var real := _build_block("④ 手牌实际大小（1.0）　色带 + 纹样 + 水印 + 细线", 7, 1.0)
	root.add_child(real)

	if shooting:
		_capture()


func _build_block(caption: String, flags: int, sc: float) -> Control:
	CardView.art_style = flags

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)

	var cap := Label.new()
	cap.text = caption
	cap.add_theme_font_size_override("font_size", 15)
	cap.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	box.add_child(cap)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	# 大尺寸那一行只放两张，免得撑出屏幕
	var list := SHOWCASE
	if sc > 0.9:
		list = [SHOWCASE[0], SHOWCASE[2]]
	for item in list:
		row.add_child(cards.make_card(GameData.make_card(str(item[0]), int(item[1]), ""), Callable(), Callable(), sc))

	return box


func _capture() -> void:
	for i in 4:
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://shot.png")
	print("SHOT_SAVED card_art_preview")
	get_tree().quit()
