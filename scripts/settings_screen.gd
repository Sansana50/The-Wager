extends Control

# 独立场景版的设置（主页入口）。
# 真正的界面在 settings_panel.gd —— 局内也从那边开，只是回调不同。

const UiTheme = preload("res://scripts/ui_theme.gd")
const Settings = preload("res://scripts/settings.gd")
const SettingsPanel = preload("res://scripts/settings_panel.gd")
const PadHints = preload("res://scripts/pad_hints.gd")
const TouchHelper = preload("res://scripts/touch_helper.gd")


func _ready() -> void:
	# 场景一进来就把焦点交给第一个可交互控件，手柄不用先瞎按一下
	Settings.ensure_loaded()
	Settings.apply_theme()
	UiTheme.focus_first(self)
	PadHints.attach(self, [["pad_nav", "移动"], ["ui_accept", "确认"], ["ui_cancel", "返回"]])
	TouchHelper.attach(self)
	theme = UiTheme.build_theme()
	UiTheme.add_background(self)

	var panel := SettingsPanel.new()
	# 主页入口：没有「关闭」，返回主页就是直接回去（这里没有本局可丢）
	panel.setup(Callable(), func() -> void:
		get_tree().change_scene_to_file("res://menu.tscn"))
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)

	var args := OS.get_cmdline_user_args()
	if "shot" in args or "shotsettings" in args or "shotsound" in args:
		_capture(panel, args)


func _capture(panel: Control, args: PackedStringArray) -> void:
	await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	# shotsound：滚到底，拍「声音」那一段（截图 720p 只放得下半个设置页）
	if "shotsound" in args and panel.get("_scroll") != null:
		(panel.get("_scroll") as ScrollContainer).scroll_vertical = 99999
		await get_tree().create_timer(0.3).timeout
	get_viewport().get_texture().get_image().save_png("user://shot.png")
	print("SHOT_SAVED")
	get_tree().quit()
