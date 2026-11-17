extends Control

# ============================================================
#  3D 卡（SubViewport + 透视相机 + 有厚度的卡）
#
#  为什么是 3D：2D 的 gl_compatibility/forward_plus + hdr_2d=false
#  会把 >1.0 的高光裁平，glow 吃不到东西；3D 走自己的管线，
#  SubViewport 里挂 WorldEnvironment 就能出真 HDR 高光。
#
#  文字不进 shader：调用方把 CardView 摊好的整张卡面烘成纹理，
#  这里只把它贴到卡片正面上。中文永远是 2D 渲染的，清晰。
#
#  用法：
#    var c := HoloCard3D.new()
#    c.bake(card_control, 2.0)     # 2 倍分辨率烘纹理
#    add_child(c)
#    c.set_rect(...)               # 自己定位；控件尺寸随容器
# ============================================================

const FOIL_3D = preload("res://shaders/card_foil_3d.gdshader")
const SIDE_3D = preload("res://shaders/card_side_3d.gdshader")

const CARD_W := 0.715909        # 和 200:279 一致（高 = 1）
const CARD_H := 1.0
const THICK := 0.045            # 卡片厚度（占卡高比例）—— 有侧边才像实物
const MAX_TILT_DEG := 12.0      # 鼠标推到边上时的倾角
const TILT_LERP := 9.0          # 越大越跟手

const VIEW_PX := Vector2i(760, 1060)   # SubViewport 分辨率（3D 渲染）
const BAKE_PX := 560                   # 卡面纹理宽度（2 倍放大以上才不糊）

var viewport: SubViewport
var holder: SubViewportContainer
var world: Node3D
var card_root: Node3D
var face_mat: ShaderMaterial
var side_mat: ShaderMaterial
var cam: Camera3D
var key_light: DirectionalLight3D

var tilt_target := Vector2.ZERO
var tilt_now := Vector2.ZERO
var light_uv := Vector2(0.5, 0.5)
var follow_mouse := true
var _bake_viewport: SubViewport


func _init() -> void:
	name = "HoloCard3D"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	_build_viewport()
	_build_world()
	_build_card()


func _build_viewport() -> void:
	viewport = SubViewport.new()
	viewport.size = VIEW_PX
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.positional_shadow_atlas_size = 0

	holder = SubViewportContainer.new()
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(viewport)
	add_child(holder)


func _build_world() -> void:
	world = Node3D.new()
	world.name = "World"
	viewport.add_child(world)

	cam = Camera3D.new()
	cam.fov = 26.0
	cam.position = Vector3(0.0, 0.0, 3.05)
	cam.near = 0.05
	cam.far = 20.0
	world.add_child(cam)

	# 3D 的 glow：只有 3D 管线能吃到 >1.0 的高光，
	# 2D 那边（战斗界面）继续 hdr_2d=false，互不干扰。
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.52, 0.66)
	env.ambient_light_energy = 0.95
	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 0.80
	env.glow_hdr_scale = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	for lv in [1, 2, 3, 4, 5]:
		env.set_glow_level(lv, 0.75)
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)

	key_light = DirectionalLight3D.new()
	key_light.light_energy = 0.85
	key_light.light_color = Color(1.0, 0.97, 0.92)
	key_light.rotation_degrees = Vector3(-28.0, 34.0, 0.0)
	world.add_child(key_light)

	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.35
	fill.light_color = Color(0.62, 0.78, 1.0)
	fill.rotation_degrees = Vector3(18.0, -52.0, 0.0)
	world.add_child(fill)


func _build_card() -> void:
	card_root = Node3D.new()
	card_root.name = "CardRoot"
	world.add_child(card_root)

	# 侧边：有厚度的盒子。3D 感一半来自这圈银色卡缘。
	var box := BoxMesh.new()
	box.size = Vector3(CARD_W, CARD_H, THICK)
	side_mat = ShaderMaterial.new()
	side_mat.shader = SIDE_3D
	var side := MeshInstance3D.new()
	side.mesh = box
	side.material_override = side_mat
	card_root.add_child(side)

	# 正面：独立 quad 贴在盒子前面一点，避免和盒子的前后两片打架
	var quad := QuadMesh.new()
	quad.size = Vector2(CARD_W, CARD_H)
	face_mat = ShaderMaterial.new()
	face_mat.shader = FOIL_3D
	face_mat.set_shader_parameter("light_uv", Vector2(0.5, 0.5))
	face_mat.set_shader_parameter("tilt", Vector2.ZERO)
	var face := MeshInstance3D.new()
	face.mesh = quad
	face.material_override = face_mat
	face.position = Vector3(0.0, 0.0, THICK * 0.5 + 0.0012)
	card_root.add_child(face)

	# 背面：同样的尺寸，转 180°，用侧边材质（深一档），翻转时不像纸片
	var back := MeshInstance3D.new()
	back.mesh = quad
	back.material_override = side_mat
	back.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	back.position = Vector3(0.0, 0.0, -THICK * 0.5 - 0.0012)
	card_root.add_child(back)


## 把 CardView 摊好的整张卡面烘成纹理，贴到正面。
## src_size 必须由调用方给（卡的摆放尺寸）—— Control 刚建出来还没布局，
## 这时候读 size 会是 0，算出来的视口高度也是 0，贴图就成了一张白板。
func bake(card_control: Control, src_size: Vector2, tex_w: int = BAKE_PX) -> void:
	var k := float(tex_w) / maxf(1.0, src_size.x)
	var bake_w := int(round(src_size.x * k))
	var bake_h := int(round(src_size.y * k))

	var bv := SubViewport.new()
	bv.size = Vector2i(bake_w, bake_h)
	bv.transparent_bg = true
	bv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	bv.disable_3d = true
	add_child(bv)

	card_control.size = src_size
	card_control.scale = Vector2(k, k)
	card_control.position = Vector2.ZERO
	bv.add_child(card_control)
	_bake_viewport = bv

	face_mat.set_shader_parameter("card_tex", bv.get_texture())


func set_tilt(v: Vector2) -> void:
	tilt_target = v


func set_light_uv(v: Vector2) -> void:
	light_uv = v
	face_mat.set_shader_parameter("light_uv", v)
	# 主光跟着光向转一点，卡面上的高光才会往鼠标那边走
	key_light.rotation_degrees = Vector3(-28.0 + (v.y - 0.5) * 26.0, 34.0 - (v.x - 0.5) * 34.0, 0.0)


func _process(delta: float) -> void:
	if follow_mouse and is_inside_tree():
		var r := get_global_rect()
		if r.size.x > 1.0 and r.size.y > 1.0:
			var m := get_global_mouse_position()
			var n := Vector2(
				clampf((m.x - r.position.x) / r.size.x, 0.0, 1.0),
				clampf((m.y - r.position.y) / r.size.y, 0.0, 1.0)
			)
			set_light_uv(n)
			set_tilt(Vector2((n.x - 0.5) * 2.0, (n.y - 0.5) * 2.0))

	var k := clampf(delta * TILT_LERP, 0.0, 1.0)
	tilt_now = tilt_now.lerp(tilt_target, k)
	card_root.rotation_degrees = Vector3(-tilt_now.y * MAX_TILT_DEG, tilt_now.x * MAX_TILT_DEG, 0.0)
	face_mat.set_shader_parameter("tilt", tilt_now)
