extends Control

# ============================================================
#  3D 卡（SubViewport + 透视相机 + 有厚度的卡）
#
#  为什么要 3D：2D 这边 `hdr_2d=false`，`col > 1.0` 的高光会被裁平，
#  glow 吃不到东西；3D 走自己的视口 + WorldEnvironment，能出真 HDR 高光，
#  战斗界面的 2D 一点不受影响。
#
#  文字不进 shader：控件自己创建 CardView、自己烘纹理，调用方只给卡的数据。
#
#  两种用法：
#    a) 用 holo_card.tscn（推荐）：节点在场景里，有 owner，
#       多个实例同时存在也不会串纹理。
#         var c := load("res://holo_card.tscn").instantiate()
#    b) HoloCard3D.new()：节点用代码建，**只能同时存在一个**
#       （没有 owner，ViewportTexture 的路径会撞在一起）。
#
#  接口：
#    fit_width(w)          定宽，高度按 200:279 推
#    set_card(card)        给卡的数据（内部建 CardView + 烘纹理）
#    refresh()             同一张卡内容变了，重烘
#    set_tilt(v) / snap_tilt(v)   倾斜（snap = 跳过缓动，截图用）
#    set_light_uv(v)       光源在卡面上的位置（驱动 tilt 时自动算）
#    signal clicked / hover_changed(hovering)
# ============================================================

signal clicked
signal hover_changed(hovering: bool)

const CardView = preload("res://scripts/card_view.gd")

const FOIL_3D = preload("res://shaders/card_foil_3d.gdshader")
const SIDE_3D = preload("res://shaders/card_side_3d.gdshader")
const BACK_3D = preload("res://shaders/card_back_3d.gdshader")

const CARD_W := 0.715909        # 和 200:279 一致（高 = 1）
const CARD_H := 1.0
const SRC := Vector2(200.0, 279.0)   # CardView 的基准卡面尺寸
const THICK := 0.045            # 卡片厚度（占卡高比例）—— 有侧边才像实物
## 和 2D 卡面一致的圆角：12px @200px 宽 = 6%
const CARD_RADIUS_RATIO := 0.08
const MAX_TILT_DEG := 12.0
const TILT_LERP := 9.0

const BAKE_PX := 768            # 卡面纹理宽度（贴到 3D 面上的那张"印刷稿"）
const HOT_LINGER := 0.45        # 鼠标离开后还保持高质量多久

var viewport: SubViewport
var holder: SubViewportContainer
var world: Node3D
var card_root: Node3D
var face_mat: ShaderMaterial
var side_mat: ShaderMaterial
var back_mat: ShaderMaterial
var cam: Camera3D
var key_light: DirectionalLight3D
var world_env: WorldEnvironment

var tilt_target := Vector2.ZERO
var tilt_now := Vector2.ZERO
var light_uv := Vector2(0.5, 0.5)
var follow_mouse := true
var card: Dictionary = {}
var base_yaw_deg := 0.0   # 想看背面就设 180

var _bake_vp: SubViewport
var _bake_tex: ImageTexture
var _card_view: Control
var _pending_card: Dictionary = {}
var _hovering := false
var _linger := 0.0
var _hot := false
var _settled := false


func _init() -> void:
	name = "HoloCard3D"
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = false
	focus_mode = Control.FOCUS_NONE


func _ready() -> void:
	# 每个实例给唯一节点名：ViewportTexture 是按节点路径解析的，
	# 三张卡都叫 "HoloCard3D" 时路径一样，就会一起采样同一个视口。
	name = "HoloCard3D_%d" % get_instance_id()
	if get_node_or_null("Hold/SubViewport") != null:
		_bind_scene_nodes()
	else:
		_build_nodes()
	_wire_materials()
	if not _pending_card.is_empty():
		var c := _pending_card
		_pending_card = {}
		set_card(c)


# ------------------------------------------------------------
#  尺寸
# ------------------------------------------------------------

## 按宽度定尺寸（高度按卡面比例推）。放进 HBox/VBox 时也靠 custom_minimum_size。
func fit_width(w: float) -> void:
	var h := w * (SRC.y / SRC.x)
	custom_minimum_size = Vector2(w, h)
	size = Vector2(w, h)


# ------------------------------------------------------------
#  卡数据
# ------------------------------------------------------------

func set_card(new_card: Dictionary, tex_w: int = BAKE_PX) -> void:
	card = new_card
	if face_mat == null:
		_pending_card = new_card
		return
	if _card_view != null and is_instance_valid(_card_view):
		_card_view.queue_free()
		_card_view = null

	var view := CardView.new(null)
	var was_foil: bool = CardView.use_foil
	CardView.use_foil = false
	CardView.square_corners = true   # 圆角交给 3D 几何体，贴图不要自带圆角        # 3D 卡面只要"印刷稿"，2D 箔面叠上去会脏
	_card_view = view.make_card(card, Callable(), Callable(), 1.0)
	CardView.use_foil = was_foil
	CardView.square_corners = false

	var k := float(tex_w) / SRC.x
	var bv := SubViewport.new()
	bv.size = Vector2i(int(round(SRC.x * k)), int(round(SRC.y * k)))
	bv.transparent_bg = true
	bv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	bv.disable_3d = true
	add_child(bv)

	_card_view.size = SRC
	_card_view.scale = Vector2(k, k)
	_card_view.position = Vector2.ZERO
	bv.add_child(_card_view)

	# 卡面是静态的（只有倾斜/箔面在动），烘一帧存成 ImageTexture 就够。
	# 直接把 ViewportTexture 塞进材质参数会出事：路径解析不到，
	# 几张卡会一起采样同一个视口（表现：三张卡长得一模一样）。
	_capture_bake.call_deferred(bv)
	_set_hot(true)


func _capture_bake(bv: SubViewport) -> void:
	if bv == null or not is_instance_valid(bv):
		return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if not is_instance_valid(bv):
		return
	var img := bv.get_texture().get_image()
	if img != null and not img.is_empty():
		_bake_tex = ImageTexture.create_from_image(img)
		face_mat.set_shader_parameter("card_tex", _bake_tex)
		# 贴图是异步烘的。降档太早会让视口停在「贴图还没设」的那一帧，
		# 整张卡就是白的。所以烘完之后重新点热几帧。
		_set_hot(true)
		_linger = HOT_LINGER

	bv.queue_free()


func refresh() -> void:
	if not card.is_empty():
		set_card(card)


# ------------------------------------------------------------
#  交互
# ------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var e := event as InputEventMouseButton
		if e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			clicked.emit()
			accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_ENTER:
		_hovering = true
		_linger = HOT_LINGER
		_set_hot(true)
		hover_changed.emit(true)
	elif what == NOTIFICATION_MOUSE_EXIT:
		_hovering = false
		hover_changed.emit(false)


# ------------------------------------------------------------
#  倾斜 / 光照
# ------------------------------------------------------------

func _apply_rotation() -> void:
	card_root.rotation_degrees = Vector3(
		-tilt_now.y * MAX_TILT_DEG,
		base_yaw_deg + tilt_now.x * MAX_TILT_DEG,
		0.0
	)


func set_tilt(v: Vector2) -> void:
	tilt_target = v


## 截图/测试用：跳过缓动，直接把卡摆到位（否则抓到的是"正在转过去"的半路帧）
func snap_tilt(v: Vector2) -> void:
	tilt_target = v
	tilt_now = v
	_apply_rotation()
	face_mat.set_shader_parameter("tilt", v)


func set_light_uv(v: Vector2) -> void:
	light_uv = v
	face_mat.set_shader_parameter("light_uv", v)
	key_light.rotation_degrees = Vector3(-28.0 + (v.y - 0.5) * 26.0, 34.0 - (v.x - 0.5) * 34.0, 0.0)
	_push_light_uniforms()


## 把相机位置、光源位置、时间喂给箔面 shader（它是 unshaded 的，全靠这些算颜色）
func _push_light_uniforms() -> void:
	if face_mat == null or cam == null:
		return
	face_mat.set_shader_parameter("uTime", Time.get_ticks_msec() / 1000.0)
	face_mat.set_shader_parameter("cam_pos", cam.global_position)
	# 光源当成相机前上方的一个点：这样"光扫过卡面"和视角变化都能被 shader 看见
	var c := _card_center_world()
	face_mat.set_shader_parameter("light_pos", c + Vector3(
		(light_uv.x - 0.5) * 2.6,
		(0.5 - light_uv.y) * 2.0 + 0.6,
		2.4
	))


## 卡面在世界坐标里的中心（倾斜后会动）
func _card_center_world() -> Vector3:
	if card_root != null:
		return card_root.global_transform * Vector3(0.0, 0.0, THICK * 0.5)
	return Vector3.ZERO


# ------------------------------------------------------------
#  每帧
# ------------------------------------------------------------

func _process(delta: float) -> void:
	if face_mat == null:
		return
	if _hot and not _hovering and not follow_mouse:
		# 卡片摆稳后就该降档：否则 SubViewport 每帧 UPDATE_ALWAYS + MSAA + glow，
		# 就是"看着看着偶尔卡一下"的来源。
		_linger -= delta
		if _linger <= 0.0:
			_settled = true
			_set_hot(false)
	if _hot or not _settled:
		_tick_pose(delta)
	_push_light_uniforms()


func _tick_pose(delta: float) -> void:
	if follow_mouse and _hovering and is_inside_tree():
		var r := get_global_rect()
		if r.size.x > 1.0 and r.size.y > 1.0:
			var m := get_global_mouse_position()
			var n := Vector2(
				clampf((m.x - r.position.x) / r.size.x, 0.0, 1.0),
				clampf((m.y - r.position.y) / r.size.y, 0.0, 1.0)
			)
			set_light_uv(n)
			tilt_target = Vector2((n.x - 0.5) * 2.0, (n.y - 0.5) * 2.0)

	var k := clampf(delta * TILT_LERP, 0.0, 1.0)
	var before := tilt_now
	tilt_now = tilt_now.lerp(tilt_target, k)
	if tilt_now.distance_to(before) > 0.0002 or not _settled:
		_apply_rotation()
		face_mat.set_shader_parameter("tilt", tilt_now)
	_settled = tilt_now.distance_to(tilt_target) < 0.001


func _set_hot(hot: bool) -> void:
	if hot == _hot:
		return
	_hot = hot
	_settled = false
	_apply_view_quality(hot)


## 静止后关 MSAA 并只画一帧：一排三张卡不该常驻 UPDATE_ALWAYS。
## （分辨率分档做不到：SubViewportContainer 的 stretch 会接管视口尺寸。）
func _apply_view_quality(hot: bool) -> void:
	var environment := world_env.environment if world_env != null else null
	if environment != null:
		environment.glow_enabled = hot
	viewport.msaa_3d = Viewport.MSAA_4X if hot else Viewport.MSAA_DISABLED
	viewport.render_target_update_mode = (
		SubViewport.UPDATE_ALWAYS if hot else SubViewport.UPDATE_ONCE
	)


# ------------------------------------------------------------
#  节点
# ------------------------------------------------------------

## 用 holo_card.tscn 时：节点已经在场景里（有 owner，纹理不会串）
func _bind_scene_nodes() -> void:
	holder = get_node("Hold") as SubViewportContainer
	viewport = get_node("Hold/SubViewport") as SubViewport
	world = get_node("Hold/SubViewport/World") as Node3D
	world_env = get_node_or_null("Hold/SubViewport/World/Env") as WorldEnvironment
	card_root = get_node("Hold/SubViewport/World/CardRoot") as Node3D
	cam = get_node("Hold/SubViewport/World/Camera3D") as Camera3D
	key_light = get_node("Hold/SubViewport/World/Key") as DirectionalLight3D


## 用 HoloCard3D.new() 时：代码搭同样的结构（只能同时存在一个实例）
func _build_nodes() -> void:
	viewport = SubViewport.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.transparent_bg = true
	viewport.positional_shadow_atlas_size = 0

	holder = SubViewportContainer.new()
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(viewport)
	add_child(holder)

	world = Node3D.new()
	world.name = "World"
	viewport.add_child(world)

	cam = Camera3D.new()
	cam.fov = 26.0
	cam.position = Vector3(0.0, 0.0, 2.86)
	cam.near = 0.05
	cam.far = 20.0
	world.add_child(cam)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.52, 0.66)
	env.ambient_light_energy = 0.95
	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_hdr_threshold = 0.80
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	for lv in [1, 2, 3, 4, 5]:
		env.set_glow_level(lv, 0.75)
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)

	key_light = DirectionalLight3D.new()
	key_light.light_energy = 0.85
	key_light.light_color = Color(1.0, 0.97, 0.92)
	world.add_child(key_light)

	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.35
	fill.light_color = Color(0.62, 0.78, 1.0)
	fill.rotation_degrees = Vector3(18.0, -52.0, 0.0)
	world.add_child(fill)

	card_root = Node3D.new()
	card_root.name = "CardRoot"
	world.add_child(card_root)

	for nm in ["Side", "Face", "Back"]:
		var mi := MeshInstance3D.new()
		mi.name = nm
		card_root.add_child(mi)


## 材质、网格、位置：两种建法共用
func _wire_materials() -> void:
	face_mat = ShaderMaterial.new()
	face_mat.shader = FOIL_3D
	face_mat.set_shader_parameter("light_uv", Vector2(0.5, 0.5))
	face_mat.set_shader_parameter("tilt", Vector2.ZERO)

	side_mat = ShaderMaterial.new()
	side_mat.shader = SIDE_3D

	back_mat = ShaderMaterial.new()
	back_mat.shader = BACK_3D

	var side := card_root.get_node_or_null("Side") as MeshInstance3D
	if side != null:
		side.mesh = _side_wall_mesh()
		side.material_override = side_mat

	# 卡面/卡背都用圆角矩形几何体：轮廓由几何给出，贴图不再需要自带圆角
	var rounded := _rounded_face_mesh()

	var face := card_root.get_node_or_null("Face") as MeshInstance3D
	if face != null:
		face.mesh = rounded
		face.material_override = face_mat
		face.position = Vector3(0.0, 0.0, THICK * 0.5 + 0.0012)

	var back := card_root.get_node_or_null("Back") as MeshInstance3D
	if back != null:
		back.mesh = rounded
		back.material_override = back_mat
		back.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		back.position = Vector3(0.0, 0.0, -THICK * 0.5 - 0.0012)

	_apply_rotation()


## 卡的四圈侧墙（不含前后盖面）。
## 用 BoxMesh 的话，卡面圆角被 discard 掉之后会露出方形盖面 —— 看上去"圆角没了"。
## 墙往里缩 2%，让圆角处的直角藏在卡面后面。
## 圆角矩形填充网格：3D 卡的轮廓由几何体给出，不再依赖贴图 alpha。
## UV 线性映射到整张卡（V 轴翻转，贴图第 0 行在上方）。
func _rounded_face_mesh() -> ArrayMesh:
	var outline := _rounded_outline()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Vector2.ZERO
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		for v in [c, a, b]:
			st.set_normal(Vector3(0.0, 0.0, 1.0))
			st.set_uv(_face_uv(v))
			st.add_vertex(Vector3(v.x, v.y, 0.0))
	return st.commit()


func _face_uv(p: Vector2) -> Vector2:
	return Vector2(p.x / CARD_W + 0.5, 1.0 - (p.y / CARD_H + 0.5))


## 圆角矩形轮廓（逆时针），侧墙和卡面共用
func _rounded_outline() -> Array[Vector2]:
	var half_w := CARD_W * 0.5
	var half_h := CARD_H * 0.5
	var r := CARD_W * CARD_RADIUS_RATIO
	var seg := 10
	var pts: Array[Vector2] = []
	var centers := [
		Vector2(half_w - r, half_h - r),
		Vector2(-half_w + r, half_h - r),
		Vector2(-half_w + r, -half_h + r),
		Vector2(half_w - r, -half_h + r),
	]
	var angle_from := [0.0, PI * 0.5, PI, PI * 1.5]
	for ci in 4:
		var c: Vector2 = centers[ci]
		var a0: float = angle_from[ci]
		for k in seg + 1:
			var a := a0 + (PI * 0.5) * (float(k) / float(seg))
			pts.append(Vector2(c.x + cos(a) * r, c.y + sin(a) * r))
	return pts


func _side_wall_mesh() -> ArrayMesh:
	# 沿"圆角矩形"轮廓挤出的侧墙。原来用四个直角的墙，站在侧面看四个角是方的，
	# 卡面的圆角等于白做了（这就是"圆角半径太小"的实际来源）。
	var half_t := THICK * 0.5
	var outline := _rounded_outline()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in outline.size():
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % outline.size()]
		var mid := (a + b) * 0.5
		var n := Vector3(mid.x, mid.y, 0.0).normalized()
		_add_quad(st,
			Vector3(a.x, a.y, half_t), Vector3(b.x, b.y, half_t),
			Vector3(b.x, b.y, -half_t), Vector3(a.x, a.y, -half_t), n)
	return st.commit()


func _add_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3) -> void:
	for v in [p0, p1, p2, p0, p2, p3]:
		st.set_normal(n)
		st.set_uv(Vector2(0.5, 0.5))
		st.add_vertex(v)
