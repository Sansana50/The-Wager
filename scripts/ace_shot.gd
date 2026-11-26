extends Control
# 一次性截图页：画一张「底牌」和一张普通重注卡做对比，存 user://shot.png 后退出。
# 跑法：godot --path godot-m0 ace_shot.tscn
# （窗口不用大，SubViewport 尺寸与窗口无关）

const VP_W := 1280
const VP_H := 1000

const GameData = preload("res://scripts/game_data.gd")
const CardView = preload("res://scripts/card_view.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")


func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(VP_W, VP_H)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	add_child(vp)

	var page := Control.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiTheme.add_background(page)
	vp.add_child(page)

	var title := Label.new()
	title.text = "彩蛋「底牌」（左）　对比　普通重注「压注」（右）"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", UiTheme.C_TEXT)
	title.position = Vector2(260, 60)
	page.add_child(title)

	var cv := CardView.new(page)
	var ace: Control = cv.make_card(GameData.make_card("ace", 3, ""), Callable(), Callable(), 1.15)
	ace.position = Vector2(160, 160)
	page.add_child(ace)
	var plain: Control = cv.make_card(GameData.make_card("press", 3, ""), Callable(), Callable(), 1.15)
	plain.position = Vector2(640, 160)
	page.add_child(plain)

	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	vp.get_texture().get_image().save_png("user://shot.png")
	print("SHOT_SAVED")
	get_tree().quit()
