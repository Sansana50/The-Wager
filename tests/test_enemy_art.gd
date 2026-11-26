extends SceneTree
# 敌人占位立绘：id 字段 / PNG 存在且尺寸对 / 运行时加载 / 回退占位 / 图鉴布局。
# 判据：退出码 + "^  FAIL" 行。

const GameData = preload("res://scripts/game_data.gd")
const EnemyPortrait = preload("res://scripts/enemy_portrait.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok  " + msg)
	else:
		fails += 1
		print("  FAIL " + msg)


# SceneTree 脚本要用 _initialize（在 _init 里 root 还没就绪，
# add_child 进去的节点 _ready 会被推迟，导致同步读 grid 是 null）。
func _initialize() -> void:
	_run()


func _run() -> void:
	check(GameData.OPPONENTS.size() == 15,
		"共 15 个敌人（实际 %d）" % GameData.OPPONENTS.size())

	print("== id 非空且唯一 ==")
	var seen := {}
	for opp in GameData.OPPONENTS:
		var id: String = GameData.opponent_id(opp)
		check(id != "", "有 id（%s）" % str(opp["name"]))
		check(not seen.has(id), "id 唯一：" + id)
		seen[id] = true

	print("== PNG 存在、可解码、尺寸 300x400 ==")
	for opp in GameData.OPPONENTS:
		var id: String = GameData.opponent_id(opp)
		var path := EnemyPortrait.art_path(id)
		check(FileAccess.file_exists(path), "图存在：" + path)
		var img := Image.load_from_file(path)
		check(img != null and not img.is_empty(), "图可解码：" + path)
		if img != null and not img.is_empty():
			check(img.get_size() == Vector2i(300, 400),
				"尺寸 300x400：" + path)

	print("== 运行时加载 ==")
	for opp in GameData.OPPONENTS:
		var id: String = GameData.opponent_id(opp)
		check(EnemyPortrait.load_texture(id) != null, "load_texture 非空：" + id)
	check(EnemyPortrait.load_texture("no_such_enemy") == null,
		"不存在的 id 返回 null")
	check(EnemyPortrait.load_texture("") == null, "空 id 返回 null")

	print("== 回退占位 ==")
	var fb: Control = EnemyPortrait.make_fallback(GameData.OPPONENTS[0], 120.0, 160.0)
	check(fb != null, "fallback 非空")
	if fb != null:
		check(fb.get_combined_minimum_size().x >= 120.0,
			"fallback 宽度 >= 120（实际 %.1f）" % fb.get_combined_minimum_size().x)

	print("== 图鉴敌人页布局（代替像素猜谜）==")
	var codex: Control = load("res://codex.tscn").instantiate()
	root.add_child(codex)
	await process_frame
	await process_frame
	codex._render("enemies")
	await process_frame
	await process_frame
	await process_frame
	var grid: GridContainer = codex.grid
	check(grid != null, "codex.grid 非空")
	if grid != null:
		check(grid.columns == 3, "grid.columns == 3（实际 %d）" % grid.columns)
		check(grid.get_child_count() == 15,
			"grid 有 15 个敌人条目（实际 %d）" % grid.get_child_count())
		var with_tex := 0
		for i in mini(grid.get_child_count(), 15):
			var panel: Control = grid.get_child(i)
			check(panel is PanelContainer, "第 %d 项是 PanelContainer" % i)
			if panel.get_child_count() > 0 and panel.get_child(0) is HBoxContainer:
				var row: HBoxContainer = panel.get_child(0)
				check(row.get_child_count() >= 2, "第 %d 项 HBox 有 >=2 孩子" % i)
				var first: Node = row.get_child(0)
				check(first is TextureRect or first is PanelContainer,
					"第 %d 项第一个孩子是立绘或回退占位（实际 %s）" % [i, first.get_class()])
				if first is TextureRect and first.texture != null:
					with_tex += 1
				# 回归守卫：立绘默认 SIZE_FILL 会撑到整列宽（300px 原图尺寸），
				# 3 列直接溢出屏幕 —— 必须收成 SHRINK_CENTER。
				check(first.size_flags_horizontal == Control.SIZE_SHRINK_CENTER,
					"第 %d 项立绘不扩张（SHRINK_CENTER）" % i)
				check(first.size.x <= 125.0,
					"第 %d 项立绘实际布局宽 ≤125（实际 %.0f）" % [i, first.size.x])
			else:
				check(false, "第 %d 项 HBox 结构异常" % i)
		check(with_tex == 15, "15 项全部命中 PNG 立绘（实际 %d）" % with_tex)
	codex.queue_free()
	await process_frame

	if fails == 0:
		print("ALL PASS")
	else:
		print("  FAIL x%d" % fails)
	quit(0 if fails == 0 else 1)
