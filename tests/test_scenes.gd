extends SceneTree

# 所有场景的冒烟测试：每个 .tscn 都真的实例化一遍。
#   godot --headless --path . --script res://tests/test_scenes.gd
# 为什么需要这个：menu.gd 曾经因为「两个同名变量」整个脚本解析失败，
# 但没有任何测试加载过 menu.tscn —— 启动游戏是一片灰屏。
# 一个场景只要没被人实例化过，它就可能一直是坏的。

const GameData = preload("res://scripts/game_data.gd")
const Settings = preload("res://scripts/settings.gd")
const Profile = preload("res://scripts/profile.gd")

const SCENES := [
	"res://menu.tscn",
	"res://main.tscn",
	"res://codex.tscn",
	"res://deck.tscn",
	"res://shop.tscn",
	"res://fuse.tscn",
	"res://pawn.tscn",
	"res://settings.tscn",
]

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _initialize() -> void:
	# 实例化 main/menu 会走 _on_mode_picked → save_to_disk，
	# 不加锁的话跑一次测试就把玩家真实的 settings.cfg 覆盖成测试值。
	Settings.lock_disk()
	_run()


func _run() -> void:
	# 实例化场景会触发 ensure_loaded / save_now —— 关掉持久化，别碰玩家真实存档
	Profile.disable_persistence()
	print("== 每个场景都能加载 + 实例化 ==")
	for path in SCENES:
		var packed: PackedScene = load(path)
		check(packed != null, "%s 能加载" % path)
		if packed == null:
			continue
		var node: Node = packed.instantiate()
		check(node != null, "%s 能实例化" % path)
		if node == null:
			continue
		root.add_child(node)
		# 让 _ready / 容器排版 / 延迟调用都真的跑一遍
		await process_frame
		await process_frame
		check(node.get_child_count() > 0, "%s 建出了界面（%d 个子节点）" % [
			path, node.get_child_count()])
		node.queue_free()
		await process_frame

	print("== 主页右下角的小齿轮能点 ==")
	var menu_node: Node = (load("res://menu.tscn") as PackedScene).instantiate()
	root.add_child(menu_node)
	await process_frame
	await process_frame
	var gear: Button = null
	for child in menu_node.get_children():
		if child is Button and (str(child.text) == "⚙" or str(child.tooltip_text) == "设置"):
			gear = child
	check(gear != null, "主页有设置齿轮")
	if gear != null:
		# 齿轮必须是最后一个子节点（画在最上层），否则会被后面加的全屏容器挡住
		check(menu_node.get_child(menu_node.get_child_count() - 1) == gear,
			"齿轮是最后一个子节点（在最上层）")
		var blocker := false
		for child in menu_node.get_children():
			if child is CenterContainer and child.mouse_filter != Control.MOUSE_FILTER_IGNORE:
				blocker = true
		check(not blocker, "满屏的 CenterContainer 不吃鼠标事件")
	menu_node.queue_free()
	await process_frame

	print("== 场景之间的跳转目标都存在 ==")
	for path in SCENES:
		check(ResourceLoader.exists(path), "%s 在磁盘上" % path)

	if fails == 0:
		print("\nALL PASS")
	else:
		print("\n%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
