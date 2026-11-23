extends SceneTree

# 卡牌编辑器覆盖层：
#   - override_set 之后 card_name / card_desc 能读到新文本（三级各自独立）
#   - 空字符串回退原版数据
#   - override_clear_all 之后完全恢复
#   - card_editor.tscn 能加载、实例化、建出界面
# 全部操作只动内存，不写盘（override_save 在本测试里不调用）。

const GameData = preload("res://scripts/game_data.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _initialize() -> void:
	_run()


func _run() -> void:
	# 隔离：不读也不写用户的真实覆盖配置（用户用编辑器存过的文本会污染断言）
	GameData.override_path = "user://test_card_overrides.cfg"
	GameData._overrides_loaded = false
	GameData._overrides.clear()
	print("== 覆盖层：卡名/三级描述 ==")
	var id := "press"
	var orig_name := GameData.card_name(id)
	var orig_d1 := GameData.card_desc(GameData.make_card(id, 1, ""))
	var orig_d3 := GameData.card_desc(GameData.make_card(id, 3, ""))
	check(orig_name != "", "原版卡名可读（%s）" % orig_name)

	GameData.override_set(id, "测试名", "一改", "二改", "三改")
	check(GameData.card_name(id) == "测试名", "覆盖卡名生效")
	check(GameData.card_desc(GameData.make_card(id, 1, "")) == "一改", "覆盖 Lv1 描述生效")
	check(GameData.card_desc(GameData.make_card(id, 2, "")) == "二改", "覆盖 Lv2 描述生效")
	check(GameData.card_desc(GameData.make_card(id, 3, "")) == "三改", "覆盖 Lv3 描述生效")
	check(GameData.card_name("guard") != "测试名", "别的卡不受影响")

	GameData.override_set(id, "", "一改", "", "")
	check(GameData.card_name(id) == orig_name, "空卡名回退原版")
	check(GameData.card_desc(GameData.make_card(id, 1, "")) == "一改", "非空 Lv1 覆盖保留")
	check(GameData.card_desc(GameData.make_card(id, 2, "")) != "二改", "空 Lv2 描述回退原版")

	GameData.override_clear_all()
	check(GameData.card_name(id) == orig_name, "清除后卡名恢复")
	check(GameData.card_desc(GameData.make_card(id, 1, "")) == orig_d1, "清除后 Lv1 描述恢复")
	check(GameData.card_desc(GameData.make_card(id, 3, "")) == orig_d3, "清除后 Lv3 描述恢复")

	print("== card_editor.tscn 能实例化 ==")
	var packed: PackedScene = load("res://card_editor.tscn")
	check(packed != null, "card_editor.tscn 能加载")
	if packed != null:
		var node: Node = packed.instantiate()
		check(node != null, "card_editor.tscn 能实例化")
		if node != null:
			root.add_child(node)
			await process_frame
			await process_frame
			check(node.get_child_count() > 0, "编辑器建出了界面（%d 个子节点）" % node.get_child_count())
			node.queue_free()
			await process_frame

	if FileAccess.file_exists(GameData.override_path):
		DirAccess.remove_absolute(GameData.override_path)

	if fails == 0:
		print("\nALL PASS")
	else:
		print("\n%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
