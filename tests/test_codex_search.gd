extends SceneTree

# 图鉴搜索：五个页签共用一个输入框，按关键字的子串过滤。
#   godot --headless --path . --script res://tests/test_codex_search.gd

const GameData = preload("res://scripts/game_data.gd")
const Settings = preload("res://scripts/settings.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _initialize() -> void:
	Settings.lock_disk()
	_run()


# 网格里真正「有内容」的子项数 —— 空态提示是个 Label，不能算进去
func _items(grid: Node) -> int:
	var n := 0
	for ch in grid.get_children():
		if not (ch is Label):
			n += 1
	return n


func _run() -> void:
	var c: Node = (load("res://codex.tscn") as PackedScene).instantiate()
	root.add_child(c)
	await process_frame
	await process_frame

	var grid: Node = c.get("grid")
	var edit: Node = c.get("search_edit")
	var count: Node = c.get("count_label")

	print("== 控件在位 ==")
	check(edit != null, "有搜索框")
	check(count != null, "有计数标签")
	check(str(edit.placeholder_text).contains("卡名"), "占位提示按页签走：%s" % edit.placeholder_text)

	print("== 默认全量 ==")
	var total: int = GameData.CARDS.size()
	check(grid.get_child_count() == total, "卡牌页 36 张：%d" % grid.get_child_count())
	check(str(count.text) == "%d / %d" % [total, total], "计数：%s" % count.text)

	print("== 搜「倍率」 ==")
	c._on_search_changed("倍率")
	await process_frame
	var hit: int = _items(grid)
	check(hit > 3, "有命中：%d 张" % hit)
	check(hit < total, "少于全量：%d < %d" % [hit, total])
	check(str(count.text) == "%d / %d" % [hit, total], "计数跟着变：%s" % count.text)
	# 每张卡名的可搜文本里都必须真有这个字
	var ids: Array = []
	for t in 3:
		for id in GameData.CARDS:
			if int(GameData.CARDS[id].get("tier", 0)) == t:
				ids.append(str(id))
	var matched := 0
	for id in ids:
		if c._card_hay(id).contains("倍率"):
			matched += 1
	check(matched == hit, "命中数与 _card_hay 一致：%d vs %d" % [matched, hit])
	# 命中必须来自「名字 / 标签 / 三级描述」之一，不能是别的什么碰巧
	var unexplained := 0
	for id in ids:
		if not c._card_hay(id).contains("倍率"):
			continue
		var d: Dictionary = GameData.CARDS[id]
		var src := str(d.get("name", "")) + " ".join(PackedStringArray(d.get("tags", [])))
		for t in GameData.CARD_DESC.get(id, []):
			src += " " + str(t)
		if not src.contains("倍率"):
			unexplained += 1
	check(unexplained == 0, "每张命中卡都能在上屏文案里找到这个字：%d 张解释不了" % unexplained)

	print("== 搜不存在的字 ==")
	c._on_search_changed("zzzz不存在zzzz")
	await process_frame
	check(_items(grid) == 0, "一张都不剩：%d" % _items(grid))
	check(grid.get_child_count() == 1, "只剩一条空态提示：%d" % grid.get_child_count())
	check(grid.get_child(0) is Label, "那一项是标签（空态提示）")
	check(str(count.text) == "0 / %d" % total, "计数显示 0：%s" % count.text)

	print("== 清空恢复 ==")
	c._on_search_changed("")
	await process_frame
	check(grid.get_child_count() == total, "恢复全量：%d" % grid.get_child_count())
	check(str(count.text) == "%d / %d" % [total, total], "计数恢复：%s" % count.text)

	print("== 切页签 ==")
	c._render("enemies")
	await process_frame
	check(grid.columns == 3, "敌人页 3 列")
	check(str(edit.placeholder_text).contains("敌人"), "占位提示换了：%s" % edit.placeholder_text)
	var enemies: int = GameData.OPPONENTS.size()
	check(grid.get_child_count() == enemies, "敌人全量：%d" % grid.get_child_count())

	c._on_search_changed("庄家")
	await process_frame
	var ehit: int = _items(grid)
	check(ehit > 0 and ehit < enemies, "敌人页搜「庄家」有命中且不溢出：%d / %d" % [ehit, enemies])

	print("== 搜到一半换页签，搜索词保留 ==")
	c._render("affixes")
	await process_frame
	check(str(c.get("search_text")) == "庄家", "搜索词还在：%s" % c.get("search_text"))
	check(grid.get_child_count() <= 1, "词条页基本搜不到「庄家」（只剩空态或极少数）：%d" % grid.get_child_count())

	c.queue_free()
	await process_frame

	if fails == 0:
		print("\nALL PASS")
	else:
		print("\n%d FAILED" % fails)
	quit(0 if fails == 0 else 1)
