extends SceneTree
## 巡检用：加载任意场景、等一会儿、把窗口存成 PNG。
##
##   godot --path . --script res://tools/shot_screens.gd -- menu.tscn 0.8 user://shot_menu.png
##
## 与 scripts/shot.gd 的区别：那个只能截战斗界面（要 main 的状态），
## 这个截主页 / 卡组 / 卡店 / 图鉴 / 设置这些独立场景。
## 必须在带窗口的模式下跑（--headless 没有渲染结果）。


const Profile = preload("res://scripts/profile.gd")


func _initialize() -> void:
	# 正常流程是 main.tscn 先跑一遍、由 menu.gd 打开持久化；
	# 单独加载某个二级场景时得自己开，否则看到的是「银行 500、收藏为空」的新号。
	Profile.enable_persistence()
	_go()


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var scene := "res://menu.tscn"
	if args.size() > 0:
		scene = str(args[0])
		if not scene.begins_with("res://"):
			scene = "res://" + scene
	var wait := 0.8
	if args.size() > 1:
		wait = float(str(args[1]))
	var out := "user://shot.png"
	if args.size() > 2:
		out = str(args[2])
	# 第 4 个参数是窗口尺寸（如 2560x1080）—— 命令行 --resolution 在 --script 模式下不生效
	if args.size() > 3:
		var wh := str(args[3]).split("x")
		if wh.size() == 2:
			var want := Vector2i(int(wh[0]), int(wh[1]))
			DisplayServer.window_set_size(want)
			root.size = want
			await process_frame
			await process_frame
			print("WINDOW: want=%s root=%s disp=%s" % [want, root.size, DisplayServer.window_get_size()])

	var ps := load(scene) as PackedScene
	if ps == null:
		print("SHOT_FAIL: 无法加载 ", scene)
		quit(1)
		return
	var n: Node = ps.instantiate()
	root.add_child(n)
	await create_timer(wait).timeout
	await process_frame
	await RenderingServer.frame_post_draw
	var img := Image.new()
	img = root.get_texture().get_image()
	var err := img.save_png(out)
	print("SHOT_SAVED:%s err=%d %dx%d" % [ProjectSettings.globalize_path(out), err, img.get_width(), img.get_height()])
	quit(0)
