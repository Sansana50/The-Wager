extends Node

# ============================================================
#  卡面镭射的「光向」驱动
#
#  每张卡一份材质、一份驱动。光向按鼠标相对这张卡的位置算：
#  鼠标在卡的左上角 = 光从左上打来，扫过整排时卡片依次反光。
#
#  两个坑（上一版踩过，这次先写好）：
#  1. 第一帧跑在布局之前，get_global_rect() 还是 0 尺寸，
#     算出来的 uv 是天文数字 —— 尺寸为 0 必须直接返回，且不写缓存。
#  2. 缓存 key 里少任何一项都会让「改了但没重算」：
#     鼠标、强度、尺寸、force_light 都得进 key。
# ============================================================

# 截图/测试用。两个不同粒度，别混：
#   force_uv    = 卡面局部 uv（同一张卡固定一处反光，原型图用）
#   force_light = 屏幕坐标（整排卡共享同一个光源，游戏截图用 —— 和鼠标一个语义）
static var force_uv := Vector2(-1.0, -1.0)
static var force_light := Vector2(-1.0, -1.0)

var owner_rect: Control
var mat: ShaderMaterial

var _last_mouse := Vector2(-9999.0, -9999.0)
var _last_amount := -1.0
var _last_size := Vector2.ZERO
static var _last_force := Vector2(-2.0, -2.0)


func _process(_delta: float) -> void:
	if owner_rect == null or mat == null or not owner_rect.is_inside_tree():
		return

	var r := owner_rect.get_global_rect()
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return   # 还没布局完，这次不算，也不写缓存

	var amount := 1.0
	var mouse := owner_rect.get_global_mouse_position()
	if force_light.x >= 0.0:
		mouse = force_light
	var uv := Vector2(
		(mouse.x - r.position.x) / r.size.x,
		(mouse.y - r.position.y) / r.size.y
	)
	if force_uv.x >= 0.0:
		uv = force_uv
	# 夹在 0..1 会让全场卡顶同一个光斑；放宽才能表现「光在卡外面」
	uv = uv.clamp(Vector2(-1.6, -1.6), Vector2(2.6, 2.6))

	if _last_mouse.is_equal_approx(uv) and is_equal_approx(_last_amount, amount) \
			and _last_size.is_equal_approx(r.size) and _last_force.is_equal_approx(force_uv):
		return

	_last_mouse = uv
	_last_amount = amount
	_last_size = r.size
	_last_force = force_uv
	mat.set_shader_parameter("light_uv", uv)
	mat.set_shader_parameter("strength", amount)
