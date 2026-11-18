extends Node3D

# 3D 牌桌可行性试验（P0）
#
# 目的只有一个：证明「多张 3D 卡可以同时存在」。
# 做法：卡面不再用「每张卡一个常驻 SubViewport」去显示，而是照旧把 CardView 烘成
# ImageTexture（烘完就把临时视口删掉），再把这张贴图贴到真正的 3D 卡面上。
# 这样同一屏放几张卡都无所谓 —— 没有常驻视口，就没有 ViewportTexture 串纹理的问题。
#
# 跑法：godot --path godot-m0 table3d.tscn -- shot3d

const CardView = preload("res://scripts/card_view.gd")
const GameData = preload("res://scripts/game_data.gd")
const FOIL_3D = preload("res://shaders/card_foil_3d.gdshader")
const SIDE_3D = preload("res://shaders/card_side_3d.gdshader")

const CARD_W := 0.715909
const CARD_H := 1.0
const THICK := 0.018
const BAKE_PX := 640

var cam: Camera3D
var key_light: DirectionalLight3D
var cards: Array[Node3D] = []
var face_mats: Array[ShaderMaterial] = []


func _ready() -> void:
	_build_world()
	var ids := ["press", "guard", "double"]
	for i in 3:
		var t := (float(i) - 1.0)
		var card := await _make_card(GameData.make_card(ids[i], 1 + i % 2, ""),
			Vector3(t * 0.86, 0.5, -absf(t) * 0.10), t * 0.22)
		cards.append(card)
	_apply_light_uniforms()
	if "shot3d" in OS.get_cmdline_user_args():
		await _shot()


func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.05, 0.045)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.52, 0.66)
	env.ambient_light_energy = 0.9
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	for lv in [1, 2, 3, 4, 5]:
		env.set_glow_level(lv, 0.7)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	cam = Camera3D.new()
	cam.fov = 42.0
	cam.position = Vector3(0.0, 0.95, 2.05)
	add_child(cam)
	cam.look_at(Vector3(0.0, 0.52, 0.0))

	key_light = DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-38.0, 26.0, 0.0)
	key_light.light_energy = 1.0
	add_child(key_light)

	# 桌面：一张深色布，只是为了给卡一个落影/参照
	var table := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(6.0, 4.0)
	table.mesh = pm
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.03, 0.06, 0.05)
	tm.roughness = 0.95
	table.material_override = tm
	table.position = Vector3(0.0, 0.0, -0.35)
	add_child(table)


func _make_card(card: Dictionary, pos: Vector3, rot_y: float) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees = Vector3(-9.0, rad_to_deg(rot_y), 0.0)
	add_child(root)

	# 卡身：只画侧墙的外观用盒子（厚一点才看得出厚度）
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(CARD_W, CARD_H, THICK)
	body.mesh = box
	var side := ShaderMaterial.new()
	side.shader = SIDE_3D
	side.set_shader_parameter("tint_edge", GameData.lv_color(1))
	body.material_override = side
	root.add_child(body)

	# 卡面：一块 quad + 烘好的贴图，走同一份箔面 shader
	var face := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(CARD_W, CARD_H)
	face.mesh = quad
	face.position = Vector3(0.0, 0.0, THICK * 0.5 + 0.0015)
	var mat := ShaderMaterial.new()
	mat.shader = FOIL_3D
	mat.set_shader_parameter("art_rect", Vector4(0.0, 0.0, 1.0, 1.0))
	mat.set_shader_parameter("scope", 0.0)
	# 诊断：-- dbg=1 看两组光栅与 gate，dbg=2 看 spectral，dbg=3 看 foil
	var dbg := 0
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("dbg="):
			dbg = int(str(a).substr(4))
	mat.set_shader_parameter("dbg", dbg)
	face.material_override = mat
	root.add_child(face)
	face_mats.append(mat)

	var tex := await _bake_card(card)
	if tex != null:
		mat.set_shader_parameter("card_tex", tex)
	return root


## 把 CardView 烘成一张 ImageTexture，临时视口用完立刻删掉（不常驻）
func _bake_card(card: Dictionary) -> ImageTexture:
	var bv := SubViewport.new()
	bv.size = Vector2i(BAKE_PX, int(round(BAKE_PX * 279.0 / 200.0)))
	bv.transparent_bg = true
	bv.disable_3d = true
	bv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(bv)

	var view := CardView.new(null)
	var ctrl := view.make_card(card, Callable(), Callable(), 1.0)
	ctrl.size = Vector2(CardView.CARD_W, CardView.CARD_H)
	# ???????? x/y ???????????????
	var k := bv.size.x / float(CardView.CARD_W)
	ctrl.scale = Vector2(k, k)
	ctrl.position = Vector2.ZERO
	bv.add_child(ctrl)

	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := bv.get_texture().get_image()
	bv.queue_free()
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


func _apply_light_uniforms() -> void:
	for mat in face_mats:
		mat.set_shader_parameter("uTime", Time.get_ticks_msec() / 1000.0)
		mat.set_shader_parameter("cam_pos", cam.global_position)
		mat.set_shader_parameter("light_pos", Vector3(-0.6, 1.4, 2.2))


func _shot() -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	await get_tree().create_timer(0.15).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://shot.png")
	print("SHOT_SAVED cards=%d" % cards.size())
	get_tree().quit()
