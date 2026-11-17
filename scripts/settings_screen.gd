extends Control

# 独立场景版的设置（主页入口）。
# 真正的界面在 settings_panel.gd —— 局内也从那边开，只是回调不同。

const UiTheme = preload("res://scripts/ui_theme.gd")
const Settings = preload("res://scripts/settings.gd")
const SettingsPanel = preload("res://scripts/settings_panel.gd")


func _ready() -> void:
	theme = UiTheme.build_theme()
	UiTheme.add_background(self)
	Settings.ensure_loaded()

	var panel := SettingsPanel.new()
	# 主页入口：没有「关闭」，返回主页就是直接回去（这里没有本局可丢）
	panel.setup(Callable(), func() -> void:
		get_tree().change_scene_to_file("res://menu.tscn"))
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)

	var args := OS.get_cmdline_user_args()
	if "shot" in args or "shotsettings" in args or "shotsettingslow" in args:
		_capture("shotsettingslow" in args)


func _capture(scroll_to_bottom: bool) -> void:
	await get_tree().process_frame
	if scroll_to_bottom:
		# 「画面」段在折叠线以下，截全要先把滚动条拉到底
		for n in _scrolls(self):
			n.scroll_vertical = 100000
	await get_tree().create_timer(0.5).timeout
	get_viewport().get_texture().get_image().save_png("user://shot.png")
	print("SHOT_SAVED")
	get_tree().quit()


func _scrolls(node: Node) -> Array:
	var out: Array = []
	for c in node.get_children():
		if c is ScrollContainer:
			out.append(c)
		out.append_array(_scrolls(c))
	return out
