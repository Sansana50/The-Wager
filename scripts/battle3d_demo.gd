extends Node3D

## 3D 牌桌 v2 的独立冒烟/截图场景：全部实体摆一遍，-- shot 存 user://shot.png 后退出。
## 与游戏主线无关，纯验证用。

const Battle3DView = preload("res://scripts/battle3d_view.gd")
const GameData = preload("res://scripts/game_data.gd")


func _ready() -> void:
	var view := Battle3DView.new()
	add_child(view)
	view.set_enemy("boss")
	view.sync_player_hp(80, 100)
	view.sync_dealer_hp(60, 100)
	view.sync_insurance(15)
	view.sync_chips(5)
	view.sync_loot(120)
	view.set_multiplier(4.5)
	var hand: Array = []
	for i in 5:
		hand.append(GameData.make_card(["press", "moat", "burn", "chain", "thin"][i], 1 + i % 3, ""))
	await view.set_hand(hand, ["+6 倍率。", "+6 倍率；+15 保险，留到下回合。", "+24 倍率；失去一半本金。", "+6 / +12 / +18。", "+8 倍率；失去 3 本金。"])

	var args := OS.get_cmdline_user_args()
	if args.has("noenemy"):
		view.enemy_board.visible = false
	if args.has("dumpbake"):
		# 诊断：把第一张手牌的烘焙贴图存出来看
		var first: Dictionary = view.hand_cards[0]
		var face: MeshInstance3D = first["root"].get_child(0)
		var m: StandardMaterial3D = face.material_override
		if m != null and m.albedo_texture != null:
			(m.albedo_texture as ImageTexture).get_image().save_png("user://bake.png")
			print("BAKE_SAVED")
		get_tree().quit()
	if args.has("moveboard"):
		view.enemy_board.position = Vector3(1.5, 2.2, -2.5)
	if args.has("onlyboard"):
		for child in view.get_children():
			if child is GeometryInstance3D and child != view.enemy_board:
				child.visible = false
	if args.has("sidecam"):
		var cam := view.get_camera()
		cam.position = Vector3(3.0, 1.5, -0.2)
		cam.rotation_degrees = Vector3(0, -90, 0)
	if args.has("liftboard"):
		view.enemy_board.position.y = 2.5
	if args.has("redboard"):
		# 诊断：立绘板换纯红材质，验证几何与遮挡
		view.enemy_mat.albedo_texture = null
		view.enemy_mat.albedo_color = Color.RED
		if args.has("nosetle"):
			for t in view._tweens:
				(t as Tween).kill()
			view.enemy_board.scale = Vector3.ONE
	if args.has("hidetable"):
		view.table_top.visible = false
	if args.has("hidehand"):
		view.hand.visible = false
	if args.has("dbgpos"):
		# 诊断：把关键实体的世界坐标投影到屏幕，验证构图
		var cam := view.get_camera()
		print("DBGPOS enemy_scale=", view.enemy_board.scale)
		print("DBGPOS enemy_rot=", view.enemy_board.rotation_degrees)
		print("DBGPOS enemy_mesh=", view.enemy_board.mesh.get_class(), " aabb=", view.enemy_board.mesh.get_aabb())
		if view.enemy_board.mesh is PlaneMesh:
			print("DBGPOS plane_size=", (view.enemy_board.mesh as PlaneMesh).size)
		print("DBGPOS tweens=", view._tweens.size())
		# 板四角投影
		var c: Vector3 = view.enemy_board.global_position
		for corner in [Vector3(-0.5, 0.665, 0), Vector3(0.5, 0.665, 0), Vector3(-0.5, -0.665, 0), Vector3(0.5, -0.665, 0)]:
			print("DBGPOS corner ", cam.unproject_position(c + corner))
		for n in [["enemy_board", view.enemy_board], ["bell", view.bell], ["dice_a", view.dice_a], ["plate", view.plate], ["ring", view.ring]]:
			var nd: Node3D = n[1]
			if nd == null:
				print("DBGPOS %s = null" % n[0])
				continue
			var sp: Vector2 = cam.unproject_position(nd.global_position)
			print("DBGPOS %s world=%s screen=%s" % [n[0], nd.global_position, sp])
		var first: Dictionary = view.hand_cards[0] if view.hand_cards.size() > 0 else {}
		if not first.is_empty():
			var root3d: Node3D = first["root"]
			print("DBGPOS hand0 world=%s screen=%s" % [root3d.global_position, cam.unproject_position(root3d.global_position)])
		get_tree().quit()
	if args.has("dbgcoins"):
		var cam := view.get_camera()
		for n in [["coin0", view.coin_stacks[0] if view.coin_stacks.size() > 0 else null], ["dcoin0", view.dealer_coin_stacks[0] if view.dealer_coin_stacks.size() > 0 else null], ["ins0", view.ins_stacks[0] if view.ins_stacks.size() > 0 else null], ["chip0", view.chip_columns[0] if view.chip_columns.size() > 0 else null], ["loot0", view.loot_stack[0] if view.loot_stack.size() > 0 else null]]:
			if n[1] == null:
				print("DBGCOIN %s = null" % n[0])
			else:
				var nd: Node3D = n[1]
				print("DBGCOIN %s world=%s screen=%s" % [n[0], nd.global_position, cam.unproject_position(nd.global_position)])
		get_tree().quit()
	if args.has("shot"):
		await get_tree().create_timer(0.6).timeout
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		print("SHOTSCALE enemy_scale=", view.enemy_board.scale)
		var img := get_viewport().get_texture().get_image()
		img.save_png("user://shot.png")
		print("SHOT_SAVED battle3d_v2")
		get_tree().quit()
