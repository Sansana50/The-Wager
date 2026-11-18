extends Node3D

# P2 试验场：整屏 3D 牌桌。
#
# 和上一版（把 3D 塞进 2D 的手牌区里）不一样，这里根节点就是 Node3D：
# 桌面、手牌、庄家牌位全在一个 3D 场景里，HUD 用 CanvasLayer 叠在上面。
# 跑法：godot --path godot-m0 battle3d.tscn -- shot3d
#
# 卡面仍旧由 CardView 烘成 ImageTexture（不保留任何常驻视口），贴到圆角 mesh 上。

const CardView = preload("res://scripts/card_view.gd")
const GameData = preload("res://scripts/game_data.gd")
const FOIL_3D = preload("res://shaders/card_foil_3d.gdshader")
const SIDE_3D = preload("res://shaders/card_side_3d.gdshader")

const CARD_W := 0.715909
const CARD_H := 1.0
const THICK := 0.02
const RADIUS_RATIO := 0.08
const BAKE_PX := 520

var cam: Camera3D
var hud: CanvasLayer
var hand_root: Node3D
var dealer_root: Node3D
var _t := 0.0


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.015, 0.03, 0.028))
	_build_env()
	_build_table()
	_build_hud()
	hand_root = Node3D.new()
	hand_root.name = "Hand"
	add_child(hand_root)
	dealer_root = Node3D.new()
	dealer_root.name = "Dealer"
	add_child(dealer_root)
	await _deal()
	_shot()


func _build_env() -> void:
	cam = Camera3D.new()
	cam.fov = 42.0
	cam.position = Vector3(0.0, 1.62, 3.15)
	add_child(cam)
	cam.look_at(Vector3(0.0, 0.30, -0.35))

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.03, 0.028)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.52, 0.58)
	env.ambient_light_energy = 0.55
	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	# 雾：让桌面在远处淡进背景色，不然远处那条边会变成一条地平线
	env.fog_enabled = true
	env.fog_light_color = Color(0.02, 0.035, 0.032)
	env.fog_density = 0.05
	for i in range(1, 6):
		env.set_glow_level(i, 0.7)
	we.environment = env
	add_child(we)

	var key := DirectionalLight3D.new()
	key.light_energy = 0.9
	key.rotation_degrees = Vector3(-48.0, 28.0, 0.0)
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.35
	fill.light_color = Color(0.62, 0.75, 0.95)
	fill.rotation_degrees = Vector3(-12.0, -140.0, 0.0)
	add_child(fill)


func _build_table() -> void:
	var table := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30.0, 30.0)
	table.mesh = pm
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.055, 0.10, 0.085)
	tm.roughness = 0.92
	table.material_override = tm
	table.position = Vector3(0.0, 0.0, -1.0)
	add_child(table)

	# 桌沿：一条压暗的边，给桌面一个边界
	var rim := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(9.0, 0.06, 0.10)
	rim.mesh = bm
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.10, 0.22, 0.17)
	rim.material_override = rm
	rim.position = Vector3(0.0, 0.03, 1.9)
	add_child(rim)


func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(layer)

	var top := Label.new()
	top.text = "阶段 1   |   第 1/6 场   |   回合 1"
	top.add_theme_font_size_override("font_size", 24)
	top.add_theme_color_override("font_color", Color("#E8D9A8"))
	top.position = Vector2(28, 18)
	layer.add_child(top)

	var hand_label := Label.new()
	hand_label.text = "手牌（3）"
	hand_label.add_theme_font_size_override("font_size", 15)
	hand_label.add_theme_color_override("font_color", Color("#7FA08F"))
	hand_label.position = Vector2(28, 560)
	layer.add_child(hand_label)


func _deal() -> void:
	var hand_ids := ["press", "guard", "buffer"]
	for i in hand_ids.size():
		var card := GameData.make_card(hand_ids[i], 1, "")
		var node := await _make_card(card)
		var t := 0.0 if hand_ids.size() == 1 else (float(i) / float(hand_ids.size() - 1)) * 2.0 - 1.0
		node.position = Vector3(t * 0.80, 0.44, 0.85 - absf(t) * 0.08)
		node.rotation_degrees = Vector3(-16.0, -t * 3.0, -t * 7.0)
		hand_root.add_child(node)

	var dealer_ids := ["press", "probe"]
	for i in dealer_ids.size():
		var card := GameData.make_card(dealer_ids[i], 1, "")
		var node := await _make_card(card)
		var t := 0.0 if dealer_ids.size() == 1 else (float(i) / float(dealer_ids.size() - 1)) * 2.0 - 1.0
		node.position = Vector3(t * 0.62, 0.86, -1.35)
		node.rotation_degrees = Vector3(-30.0, -t * 3.0, -t * 5.0)
		dealer_root.add_child(node)


func _make_card(data: Dictionary) -> Node3D:
	var root := Node3D.new()

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(CARD_W, CARD_H, THICK)
	body.mesh = bm
	body.material_override = await _side_mat(data)
	root.add_child(body)

	var face := MeshInstance3D.new()
	face.mesh = _rounded_face_mesh()
	face.material_override = await _foil_mat(data)
	face.position = Vector3(0.0, 0.0, THICK * 0.5 + 0.0015)
	root.add_child(face)
	return root


func _outline() -> Array[Vector2]:
	var r := CARD_W * RADIUS_RATIO
	var hw := CARD_W * 0.5
	var hh := CARD_H * 0.5
	var pts: Array[Vector2] = []
	var corners := [
		Vector2(hw - r, hh - r), Vector2(-hw + r, hh - r),
		Vector2(-hw + r, -hh + r), Vector2(hw - r, -hh + r),
	]
	var start := [0.0, PI * 0.5, PI, PI * 1.5]
	for c in 4:
		var center: Vector2 = corners[c]
		for s in 11:
			var a: float = start[c] + (PI * 0.5) * (float(s) / 10.0)
			pts.append(center + Vector2(cos(a), sin(a)) * r)
	return pts


func _rounded_face_mesh() -> ArrayMesh:
	var pts := _outline()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		st.set_normal(Vector3(0, 0, 1))
		st.set_uv(Vector2(a.x / CARD_W + 0.5, 1.0 - (a.y / CARD_H + 0.5)))
		st.add_vertex(Vector3(a.x, a.y, 0.0))
		st.set_normal(Vector3(0, 0, 1))
		st.set_uv(Vector2(b.x / CARD_W + 0.5, 1.0 - (b.y / CARD_H + 0.5)))
		st.add_vertex(Vector3(b.x, b.y, 0.0))
		st.set_normal(Vector3(0, 0, 1))
		st.set_uv(Vector2(0.5, 0.5))
		st.add_vertex(Vector3(0, 0, 0))
	return st.commit()


func _foil_mat(data: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FOIL_3D
	mat.set_shader_parameter("art_rect", Vector4(0, 0, 1, 1))
	mat.set_shader_parameter("scope", 0.0)
	mat.set_shader_parameter("card_tex", await _bake(data))
	mat.set_shader_parameter("intensity", 0.30)
	mat.set_shader_parameter("exposure", 0.92)
	mat.set_shader_parameter("spacing1", 0.99)
	mat.set_shader_parameter("spacing2", 0.99)
	mat.set_shader_parameter("grating2", 0.0)
	mat.set_shader_parameter("star_intensity", 0.18)
	mat.set_shader_parameter("glitter_density", 0.0)
	return mat


func _side_mat(data: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SIDE_3D
	return mat


func _bake(data: Dictionary) -> ImageTexture:
	var bv := SubViewport.new()
	bv.size = Vector2i(BAKE_PX, int(round(BAKE_PX * float(CardView.CARD_H) / float(CardView.CARD_W))))
	bv.transparent_bg = true
	bv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	bv.disable_3d = true
	add_child(bv)

	var view := CardView.new(null)
	var ctrl: Control = view.make_card(data, Callable(), Callable(), 1.0)
	var was_square: bool = CardView.square_corners
	CardView.square_corners = true
	ctrl.size = Vector2(CardView.CARD_W, CardView.CARD_H)
	var k := bv.size.x / float(CardView.CARD_W)
	ctrl.scale = Vector2(k, k)
	ctrl.position = Vector2.ZERO
	bv.add_child(ctrl)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := bv.get_texture().get_image()
	CardView.square_corners = was_square
	bv.queue_free()
	return ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	_t += delta
	# 卡面每帧把相机/光的位置推给 shader（箔面靠它算反射）
	for root in [hand_root, dealer_root]:
		for child in root.get_children():
			for sub in child.get_children():
				if sub is MeshInstance3D and sub.material_override is ShaderMaterial:
					var m := sub.material_override as ShaderMaterial
					if m.shader == FOIL_3D:
						m.set_shader_parameter("cam_pos", cam.global_position)
						m.set_shader_parameter("light_pos",
							child.global_position + Vector3(0.0, 0.7, 1.1))
						m.set_shader_parameter("uTime", _t)


func _shot() -> void:
	if not ("shot3d" in OS.get_cmdline_user_args()):
		return
	await get_tree().create_timer(0.45).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://shot.png")
	print("SHOT_SAVED hand=%d" % hand_root.get_child_count())
	get_tree().quit()
