extends SceneTree

# 任天堂 Switch 规范测试：
#   1) Switch 模式自动锁定任天堂品牌与 A 右 / B 下布局
#   2) 原子写盘（先写 .tmp 再替换，不留残留）
#   3) Switch 手柄断连提示遮罩与「使用触屏继续」关闭
#   4) 设置面板在 Switch 模式下隐藏 PC 专属选项（窗口大小/设计基准/全屏）
#
#   godot --headless --path . --script res://tests/test_switch_compat.gd

const SwitchCompat = preload("res://scripts/switch_compat.gd")
const Pad = preload("res://scripts/pad.gd")
const Settings = preload("res://scripts/settings.gd")
const SettingsPanel = preload("res://scripts/settings_panel.gd")
const Profile = preload("res://scripts/profile.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _collect_texts(node: Node, out: Array[String]) -> void:
	if node is Label:
		out.append((node as Label).text)
	elif node is Button:
		out.append((node as Button).text)
	for ch in node.get_children():
		_collect_texts(ch, out)


func _init() -> void:
	Profile.disable_persistence()
	Settings.lock_disk()
	SwitchCompat.set_force_switch(true)

	# ---- 1) Switch 默认任天堂布局 ----
	print("— 1. Switch 布局自动锁定 —")
	Settings.pad_glyph = "auto"
	Settings.pad_layout = "auto"
	Pad.register()
	check(Pad.brand() == Pad.BRAND_NINTENDO and Pad.layout() == Pad.LAYOUT_NINTENDO,
		"Switch 模式自动锁定任天堂品牌与右键确认布局")

	# ---- 2) 原子写盘 ----
	print("— 2. 原子写盘 —")
	var test_path := "user://switch_atomic_test.txt"
	var err := SwitchCompat.write_text_atomic(test_path, "save_v1")
	check(err == OK and FileAccess.get_file_as_string(test_path) == "save_v1", "首次原子写入成功")
	err = SwitchCompat.write_text_atomic(test_path, "save_v2")
	check(err == OK and FileAccess.get_file_as_string(test_path) == "save_v2", "覆盖原子写入成功")
	check(not FileAccess.file_exists(test_path + ".tmp"), "不残留 .tmp 临时文件")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))

	# ---- 3) 手柄断连提示遮罩 ----
	print("— 3. 手柄断连提示 —")
	var host := Control.new()
	root.add_child(host)
	var guard := SwitchCompat.attach(host)
	await process_frame
	var panel := guard.get_node_or_null("SwitchControllerGuard") as ColorRect
	check(panel != null and panel.visible, "Switch 模式无手柄时弹出断连提示遮罩")
	if panel != null:
		var btns: Array = []
		var st: Array = [panel]
		while not st.is_empty():
			var n: Node = st.pop_back()
			if n is Button:
				btns.append(n)
			for ch in n.get_children():
				st.append(ch)
		check(btns.size() > 0, "遮罩内提供「使用触屏继续」按钮")
		if btns.size() > 0:
			(btns[0] as Button).pressed.emit()
			await process_frame
			check(not panel.visible, "点击「使用触屏继续」后遮罩收起")
	host.queue_free()
	await process_frame

	# ---- 4) 设置面板隐藏 PC 专属选项 ----
	print("— 4. Switch 设置面板裁剪 —")
	var sp := SettingsPanel.new()
	sp.setup(Callable(), Callable())
	root.add_child(sp)
	await process_frame
	var texts: Array[String] = []
	_collect_texts(sp, texts)
	var joined := "\n".join(texts)
	check(not joined.contains("窗口大小") and not joined.contains("设计基准"),
		"Switch 模式下隐藏了「窗口大小」「设计基准」等 PC 专属设置")
	sp.queue_free()
	await process_frame

	SwitchCompat.clear_force_switch()
	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: %d" % fails)
	quit(1 if fails > 0 else 0)
