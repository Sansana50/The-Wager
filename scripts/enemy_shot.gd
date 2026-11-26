extends Control
# 一次性截图页：把 codex.tscn 装进 SubViewport、切到敌人页、存 user://shot.png 后退出。
# 跑法：godot --path godot-m0 enemy_shot.tscn
# （窗口不用大，SubViewport 尺寸与窗口无关）

const VP_W := 1280
const VP_H := 1400


func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(VP_W, VP_H)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	add_child(vp)

	var packed: PackedScene = load("res://codex.tscn")
	var codex: Control = packed.instantiate()
	codex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp.add_child(codex)

	await get_tree().process_frame
	await get_tree().process_frame
	codex._render("enemies")
	if codex.tab_buttons.has("enemies"):
		codex.tab_buttons["enemies"].button_pressed = true
	await get_tree().process_frame
	await get_tree().process_frame

	vp.get_texture().get_image().save_png("user://shot.png")
	print("SHOT_SAVED")
	get_tree().quit()
