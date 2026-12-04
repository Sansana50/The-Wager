extends SceneTree

# 手机分辨率模拟：按真机的 stretch 规则算出逻辑视口，再用 SubViewport 渲染截图。
#
#   godot --path . --script res://tools/shot_device.gd -- 2340 1080 main.tscn user://p.png
#
# 为什么不是直接截图：project.godot 是 1280x720 + aspect=expand，真机上逻辑高度
# 固定 720、宽度按屏幕比例外扩（20:9 → 逻辑 1600x720）。SubViewport 不支持
# content_scale_*（那是 Window 的属性），所以这里直接把视口设成那个逻辑尺寸，
# 让 Control 按手机上的实际可用宽度排版。
#
# 必须带窗口跑：headless 用 dummy renderer，SubViewport 渲染不出东西。

const LOGICAL_H := 720
const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var sw := int(str(args[0])) if args.size() > 0 else 2340
	var sh := int(str(args[1])) if args.size() > 1 else 1080
	var scene_path := str(args[2]) if args.size() > 2 else "res://main.tscn"
	var out := str(args[3]) if args.size() > 3 else "user://shot_device.png"

	# expand：逻辑高度不变，宽度跟着屏幕比例走
	var lw := int(round(float(LOGICAL_H) * float(sw) / float(maxi(sh, 1))))
	print("screen %dx%d  ->  logical %dx%d" % [sw, sh, lw, LOGICAL_H])

	var vp := SubViewport.new()
	vp.size = Vector2i(lw, LOGICAL_H)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	var ps := load(scene_path) as PackedScene
	if ps == null:
		print("SHOT_FAIL: ", scene_path)
		quit(1)
		return
	var n: Node = ps.instantiate()
	vp.add_child(n)
	for i in 6:
		await process_frame

	# --battle：直接进战斗，量真正要操作的界面
	var argv := OS.get_cmdline_user_args()
	if "battle" in argv and n.has_method("_on_mode_picked"):
		Profile.enable_persistence()
		n._on_mode_picked("normal")
		await process_frame
		if n.get("starter_choices") != null and n.starter_choices.size() > 0:
			n._on_deck_selected(0)
			await process_frame
		if n.used_augments != null and n.used_augments.is_empty():
			n._on_augment_clicked("iron_grip")
			await process_frame
		# --many：塞满 9 张手牌，量手机上扇形压紧后的实际排布
		if "many" in argv and n.combat != null:
			var ids: Array = GameData.CARDS.keys()
			var made: Array = []
			for k in 9:
				made.append(GameData.make_card(str(ids[k % ids.size()])))
			n.combat.player.hand = made
			n._preview_forced = true
			n._refresh_hand()
			await process_frame
	for i in 6:
		await process_frame
	await create_timer(0.8).timeout
	await RenderingServer.frame_post_draw

	var img := vp.get_texture().get_image()
	img.save_png(out)
	print("SHOT_SAVED:%s  %dx%d" % [ProjectSettings.globalize_path(out),
		img.get_width(), img.get_height()])
	quit(0)
