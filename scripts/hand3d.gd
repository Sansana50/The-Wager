extends Control

# Hand3D：一整块 3D 视口里的手牌。
#
# 这是"全 3D"路线的第一块：**一个视口装全部手牌**，而不是每张卡一个小视口。
# 每张卡是场景里的节点，卡面用 CardView 烘成 ImageTexture 贴上去（烘完即删临时视口）。
# 于是：多张 3D 卡可以并存、倾斜不会被隐形框切、也没有 N 个常驻视口拖性能。

signal card_clicked(index: int)
signal card_hover(index: int)

const CardView = preload("res://scripts/card_view.gd")
const GameData = preload("res://scripts/game_data.gd")
const FOIL_3D = preload("res://shaders/card_foil_3d.gdshader")
const SIDE_3D = preload("res://shaders/card_side_3d.gdshader")
const Settings = preload("res://scripts/settings.gd")

const CARD_W := 0.715909
const CARD_H := 1.0
const THICK := 0.018
const RADIUS_RATIO := 0.08
const BAKE_PX := 512

const SPACING := 0.44         # ≈ 卡宽的 62%，和 2D 手牌露出比例对齐          # 相邻卡的水平间距（小于卡宽 = 叠放）
const FAN_DEG := 7.0           # 最外侧的偏转角
const ARC := 0.05              # 中间比两边高
const Z_STAGGER := 0.05         # 每张比左边那张更靠前，保证「右压左」

const LIFT := 0.13             # 悬停抬起（世界单位，约卡高的 13%）
const LIFT_SCALE := 1.06
const LIFT_TWEEN := 0.10
const SPREAD := 0.09           # 悬停时邻牌往外让多少（第一圈）
const HOVER_TILT := 6.0        # 悬停时朝鼠标方向再转几度

var cam: Camera3D
var view_vp: SubViewport
var world: Node3D
var cards: Array[Dictionary] = []   # [{root, mat, base_pos, base_rot, lifted}]
var hover_index := -1
var _gen := 0            # 异步烘焙的代号：过期的 set_cards 直接丢弃
var follow_mouse := true
var full_frame := false     # true = 铺满整个战斗界面（卡放在下半屏，底下带桌面）

var _tweens: Dictionary = {}


func _ready() -> void:
	# 控件尺寸变化时必须重排：第一次布局时 size 还是满屏，算出来的间距会一直错
	resized.connect(_layout_cards)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	_build_world()
	resized.connect(_layout_cards)


func _build_world() -> void:
	var vp := SubViewport.new()
	view_vp = vp
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(maxi(2, int(size.x)), maxi(2, int(size.y)))

	# 先挂到容器里再挂容器：SubViewport 只能有一个父节点
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(vp)
	add_child(holder)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.75)
	env.ambient_light_energy = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)

	world = Node3D.new()
	vp.add_child(world)

	cam = Camera3D.new()
	cam.fov = 38.0
	if full_frame:
		# 铺满整屏时卡片只占屏幕下半部：相机拉远，卡放低
		cam.fov = 38.0
		cam.position = Vector3(0.0, 0.55, 3.55)
		cam.look_at(Vector3(0.0, -0.55, 0.0))
	else:
		cam.position = Vector3(0.0, 0.24, 1.58)
	world.add_child(cam)

	if full_frame:
		# 一张暗色桌面：3D 手牌悬空会显得没有落点
		var table := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(14.0, 3.2)
		table.mesh = pm
		var tm := StandardMaterial3D.new()
		tm.albedo_color = Color(0.03, 0.06, 0.05)
		tm.roughness = 0.9
		table.material_override = tm
		table.position = Vector3(0.0, -0.5, -0.6)
		world.add_child(table)
	cam.look_at(Vector3(0.0, -0.16, 0.0))

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-34.0, 22.0, 0.0)
	key.light_energy = 1.0
	world.add_child(key)

	set_process(true)


func set_cards(list: Array) -> void:
	# 烘焙是异步的（每张卡要等一帧）。两次 set_cards 交错会让 cards 里混进两批节点，
	# 新卡全叠在同一个位置 —— 所以每次进来记一个代号，过期的这批直接丢弃。
	_gen += 1
	var my_gen := _gen
	for c in cards:
		(c["root"] as Node).queue_free()
	cards.clear()
	hover_index = -1
	for i in list.size():
		var made: Dictionary = await _make_card(list[i], i)
		if my_gen != _gen:
			(made["root"] as Node).queue_free()
			return
		cards.append(made)
	_layout_cards()


func _make_card(data: Dictionary, index: int) -> Dictionary:
	var root := Node3D.new()
	root.position = Vector3(0.0, 0.0, 0.0)
	world.add_child(root)

	var mat := ShaderMaterial.new()
	mat.shader = FOIL_3D
	mat.set_shader_parameter("art_rect", Vector4(0.0, 0.0, 1.0, 1.0))
	mat.set_shader_parameter("scope", 0.0)
	# 手牌是用来读的：不要格纹。
	# 箔面由两部分组成 —— 光栅驱动的光谱带（就是那层彩虹格）和 smooth foil 的柔光。
	# 手牌上把光栅间距拉到最大（频率趋近 0，格纹消失成一片均匀场）、关掉第二层光栅、
	# 星点也收掉，只留柔光 + 卡缘反光。
	mat.set_shader_parameter("intensity", 0.30)
	mat.set_shader_parameter("exposure", 0.92)
	mat.set_shader_parameter("spacing1", 0.99)
	mat.set_shader_parameter("spacing2", 0.99)
	mat.set_shader_parameter("grating2", 0.0)
	mat.set_shader_parameter("grating_k", 4.0)
	mat.set_shader_parameter("star_intensity", 0.18)
	mat.set_shader_parameter("glitter_density", 0.0)
	mat.set_shader_parameter("cam_pos", cam.global_position)

	var face := MeshInstance3D.new()
	face.mesh = _rounded_face_mesh()
	face.material_override = mat
	root.add_child(face)

	var wall := MeshInstance3D.new()
	wall.mesh = _side_wall_mesh()
	var side := ShaderMaterial.new()
	side.shader = SIDE_3D
	side.set_shader_parameter("tint_edge", GameData.lv_color(int(data.get("lv", 1))))
	wall.material_override = side
	root.add_child(wall)

	var tex := await _bake(data)
	if tex != null:
		mat.set_shader_parameter("card_tex", tex)

	return {
		"root": root,
		"mat": mat,
		"index": index,
		"base_pos": Vector3.ZERO,
		"base_rot": Vector3.ZERO,
		"lifted": false,
	}


## 圆角矩形轮廓（与侧墙共用）
func _rounded_outline() -> Array[Vector2]:
	var half_w := CARD_W * 0.5
	var half_h := CARD_H * 0.5
	var r := CARD_W * RADIUS_RATIO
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


func _rounded_face_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline := _rounded_outline()
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		for v in [Vector2.ZERO, a, b]:
			st.set_normal(Vector3(0.0, 0.0, 1.0))
			st.set_uv(Vector2(v.x / CARD_W + 0.5, 1.0 - (v.y / CARD_H + 0.5)))
			st.add_vertex(Vector3(v.x, v.y, 0.0))
	return st.commit()


func _side_wall_mesh() -> ArrayMesh:
	var half_t := THICK * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline := _rounded_outline()
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var mid := (a + b) * 0.5
		var n := Vector3(mid.x, mid.y, 0.0).normalized()
		var quad := [
			Vector3(a.x, a.y, half_t), Vector3(b.x, b.y, half_t),
			Vector3(b.x, b.y, -half_t), Vector3(a.x, a.y, -half_t),
		]
		for k in [0, 1, 3, 1, 2, 3]:
			st.set_normal(n)
			st.set_uv(Vector2(0.5, 0.5))
			st.add_vertex(quad[k])
	return st.commit()


func _bake(data: Dictionary) -> ImageTexture:
	var prev_square: bool = CardView.square_corners
	var prev_foil: bool = CardView.use_foil
	CardView.square_corners = true
	CardView.use_foil = false

	var view := CardView.new(null)
	var ctrl := view.make_card(data, Callable(), Callable(), 1.0)
	CardView.square_corners = prev_square
	CardView.use_foil = prev_foil

	var k := float(BAKE_PX) / CardView.CARD_W
	var bv := SubViewport.new()
	bv.size = Vector2i(BAKE_PX, int(round(CardView.CARD_H * k)))
	bv.transparent_bg = true
	bv.disable_3d = true
	bv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(bv)

	ctrl.size = Vector2(CardView.CARD_W, CardView.CARD_H)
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


func _layout_cards() -> void:
	var n := cards.size()
	if n == 0:
		return
	# 重新排位时必须先掐掉所有在飞的 tween：否则它们会把节点拖回旧目标，
	# 表现是"悬停一次之后整排牌挤成一堆"。
	for k in _tweens.keys():
		var t := _tweens[k] as Tween
		if t != null and t.is_valid():
			t.kill()
	_tweens.clear()
	var aspect := 1017.0 / 720.0
	if size.y > 1.0:
		aspect = size.x / size.y
	# 视口尺寸跟着控件走（第一次布局时 size 还是 0，必须在这里同步）
	if view_vp != null and size.x >= 2.0 and size.y >= 2.0:
		view_vp.size = Vector2i(int(size.x), int(size.y))

	# 间距自适应：牌多的时候自动压紧，别让两头的牌跑出视口宽度
	var spacing := SPACING
	if cam != null and n > 1:
		var vis_h := 2.0 * cam.position.z * tan(deg_to_rad(cam.fov) * 0.5)
		var vis_w := vis_h * aspect
		spacing = clampf((vis_w * 0.94 - CARD_W) / float(n - 1), 0.30, SPACING)

	for i in n:
		var t := 0.0 if n == 1 else (float(i) / float(n - 1)) * 2.0 - 1.0
		var c: Dictionary = cards[i]
		var root := c["root"] as Node3D
		# z 随序号单调递增：右边的牌压住左边那张（和 2D 手牌一致）。
		# 加个极小的量避免同 z 抖动。
		var z := float(i) * Z_STAGGER
		var base := Vector3(t * spacing * (n - 1) * 0.5, ARC * (1.0 - t * t) - 0.17, z)
		# 和 2D 手牌一致：扇形靠「面内旋转」（绕 Z），不是绕 Y 转开。
		# 绕 Y 转会让每张牌斜着切邻居，看着像一排站牌，不是捏在手里。
		# 只留 2° 的 yaw 给一点点立体感。
		var rot := Vector3(0.0, -t * 2.0, -t * FAN_DEG)
		c["base_pos"] = base
		c["base_rot"] = rot
		root.position = base
		root.rotation_degrees = rot
		root.scale = Vector3.ONE
	if cam != null:
		cam.look_at(Vector3(0.0, -0.55, 0.0) if full_frame else Vector3(0.0, -0.10, -0.02))
	if OS.get_cmdline_user_args().has("dbgcards"):
		for i in n:
			var r := cards[i]["root"] as Node3D
			print("DBGCARD ", i, " pos=", r.position)
	# 重新排位会把悬停状态也抹掉（上面刚把所有节点按 base 摆好），
	# 所以排完立刻按当前 hover 重新算一遍让位/抬起。
	if hover_index >= 0 and hover_index < n:
		_relayout_with_spread()


func _process(delta: float) -> void:
	if cam == null:
		return
	for c in cards:
		var mat := c["mat"] as ShaderMaterial
		mat.set_shader_parameter("uTime", Time.get_ticks_msec() / 1000.0)
		mat.set_shader_parameter("cam_pos", cam.global_position)
		var root := c["root"] as Node3D
		mat.set_shader_parameter("light_pos", root.global_position + Vector3(0.0, 0.6, 1.2))
	if follow_mouse:
		_set_hover(_index_at(get_local_mouse_position()))


func _index_at(local_pos: Vector2) -> int:
	if cam == null or cards.is_empty():
		return -1
	var best := -1
	var best_d := 1e9
	for i in cards.size():
		var root := cards[i]["root"] as Node3D
		var scr := cam.unproject_position(root.global_position)
		# 卡在世界里约 1.0 高，估一个屏幕上的半宽做命中半径
		var d := scr.distance_to(local_pos)
		var limit := maxf(46.0, size.y * 0.30)
		if d < limit and d < best_d:
			best_d = d
			best = i
	return best


func _set_hover(index: int) -> void:
	if index >= cards.size():
		return
	if index == hover_index:
		if index >= 0:
			_apply_hover_tilt(index, get_local_mouse_position())
		return
	var prev := hover_index
	hover_index = index
	# 悬停时整排重新排一次：被指的那张抬起，左右两边往外让位
	_relayout_with_spread()
	if index >= 0:
		_apply_hover_tilt(index, get_local_mouse_position())
		card_hover.emit(index)


# 邻牌让位：悬停那张左右最近的牌各往外挪一格，第二圈只挪一半。
# 2D 手牌（main.gd 的 _layout_hand 时代）就是这么做的，这里用同一套手感。
func _relayout_with_spread() -> void:
	var n := cards.size()
	for i in n:
		var c: Dictionary = cards[i]
		var base: Vector3 = c["base_pos"]
		var shift := 0.0
		if hover_index >= 0 and i != hover_index:
			var d := i - hover_index
			var ring := absi(d)
			var dir := signf(float(d))
			if ring == 1:
				shift = dir * SPREAD
			elif ring == 2:
				shift = dir * SPREAD * 0.5
		_animate_card(i, i == hover_index, shift)


func _animate_card(i: int, lifted: bool, shift: float = 0.0) -> void:
	var c: Dictionary = cards[i]
	if not c.has("base_pos"):
		return
	var root := c["root"] as Node3D
	var base: Vector3 = c["base_pos"]
	var rot: Vector3 = c["base_rot"]
	c["lifted"] = lifted
	if _tweens.has(i) and (_tweens[i] as Tween).is_valid():
		(_tweens[i] as Tween).kill()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var dur := maxf(0.02, Settings.t(LIFT_TWEEN))
	var target := base + Vector3(shift, LIFT if lifted else 0.0, 0.02 if lifted else 0.0)
	tw.tween_property(root, "position", target, dur)
	tw.tween_property(root, "scale", Vector3.ONE * (LIFT_SCALE if lifted else 1.0), dur)
	var tilt := rot + Vector3(0.0, 0.0, shift * 12.0)
	tw.tween_property(root, "rotation_degrees", tilt, dur)
	_tweens[i] = tw


func _apply_hover_tilt(i: int, local_pos: Vector2) -> void:
	if cam == null:
		return
	if i < 0 or i >= cards.size():
		return
	var root := cards[i]["root"] as Node3D
	var scr := cam.unproject_position(root.global_position)
	var rel := (local_pos - scr) / maxf(1.0, size.y) * 2.0
	rel = rel.clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0))
	var rot: Vector3 = cards[i]["base_rot"]
	root.rotation_degrees = rot + Vector3(-rel.y * HOVER_TILT, rel.x * HOVER_TILT, 0.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var e := event as InputEventMouseButton
		if e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			var i := _index_at(get_local_mouse_position())
			if i >= 0:
				card_clicked.emit(i)
				accept_event()
