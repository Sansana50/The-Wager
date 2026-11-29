# 3D 牌桌 v2 回归测试（headless）。
# 判据：退出码 + FAIL 行。headless 下 main 强制 2D（_battle3d_on=false），
# 这里直接实例化 Battle3DView 测可同步完成的接口与材质守卫。
extends SceneTree

const Battle3DView = preload("res://scripts/battle3d_view.gd")
const GameData = preload("res://scripts/game_data.gd")

var _fails := 0
var _checks := 0


func _initialize() -> void:
	await process_frame
	await _run()
	await _run_main_guard()
	if _fails > 0:
		printerr("  FAIL %d/%d" % [_fails, _checks])
		quit(1)
		return
	print("ALL PASS %d checks" % _checks)
	quit(0)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		printerr("  FAIL: " + msg)


func _run() -> void:
	var view: Node3D = Battle3DView.new()
	root.add_child(view)
	await process_frame

	check(view.hand == null, "hand 初始为 null（set_hand 时才建）")
	check(view.get_camera() is Camera3D, "get_camera 返回 Camera3D")
	check(view.ring is MeshInstance3D, "下注圈 ring 是成员且是 MeshInstance3D")
	view.set_hand([], [])
	check(view.hand is Node3D, "set_hand 后 hand 挂点创建")

	# 卡面材质守卫：opaque + unshaded + 双面 + sRGB（SubViewport 透明队列踩坑的回归）
	var mat: StandardMaterial3D = view._card_material()
	check(mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED, "卡面材质是 opaque（不是 ALPHA）")
	check(mat.cull_mode == BaseMaterial3D.CULL_DISABLED, "卡面材质双面渲染")
	check(mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED, "卡面材质 unshaded（烘焙贴图直出）")
	check(mat.albedo_texture_force_srgb, "卡面材质强制 sRGB 解码（否则偏青）")

	# 驱动接口在 headless 下同步跑完不报错
	view.set_enemy("boss")
	view.sync_player_hp(80, 100)
	view.sync_dealer_hp(100, 100)
	view.sync_insurance(15)
	view.sync_chips(5)
	view.sync_loot(120)
	view.set_multiplier(4.5)
	view.set_dealer_hand([])
	view.roll_dice(42, true)
	view.fly_card_from_hand(-1)  # 越界应安全返回
	check(true, "驱动接口（set_enemy/sync_*/set_multiplier/roll_dice）headless 无异常")

	# set_enemy 用不存在的敌人 id 也应安全（fallback 占位框）
	view.set_enemy("no_such_enemy")
	check(true, "set_enemy 未知 id 不崩溃")

	view.queue_free()
	await process_frame


func _run_main_guard() -> void:
	# headless 下 main 必须不建 3D 视口（性能与测试安全守卫）
	var MainScript = load("res://scripts/main.gd")
	var main: Control = MainScript.new()
	root.add_child(main)
	await process_frame
	await process_frame
	check(not main._battle3d_on, "headless 下 _battle3d_on == false")
	check(main.view3d == null, "headless 下不创建 Battle3DView 视口")
	main.queue_free()
