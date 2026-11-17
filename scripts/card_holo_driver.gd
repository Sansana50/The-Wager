extends Node
## 每张卡自己的「光照员」。
##
## 为什么不是每帧在场景里统一刷：卡会出现在手牌、图鉴、卡组、商店、当铺、合成六个地方，
## 各自刷新时机不同。把光算在卡自己身上，谁画出这张卡谁就负责照亮它，不用改六个场景。
##
## 开销控制：鼠标没动就什么都不做（静态缓存），所以 100 张图鉴卡也不是每帧 100 次计算。

const Settings = preload("res://scripts/settings.gd")

static var _last_mouse := Vector2(-99999.0, -99999.0)
static var _last_amount := -1.0
static var _last_force := Vector2(-2.0, -2.0)

# 截图/测试用：钉死光在卡面的某个位置（0..1），不用管鼠标在哪。
# 值在 (0..1) 之外表示「没钉住」。
static var force_light := Vector2(-1.0, -1.0)

var mat: ShaderMaterial
var _owner: Control
var _dirty := true
var _last_size := Vector2.ZERO


func _ready() -> void:
	_owner = get_parent() as Control
	name = "HoloDriver"


func _process(_dt: float) -> void:
	if mat == null or _owner == null or not _owner.is_inside_tree():
		return

	var amount := Settings.holo_amount()
	var mouse := _owner.get_global_mouse_position()
	var r := _owner.get_global_rect()
	# 尺寸还是 0 说明布局没跑完：这时候算出来的光向是垃圾值，宁可这一帧不画
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return

	# 尺寸变了（第一次布局、或者悬停放大）也要重算，
	# 否则一张卡可能永远停在「布局前算出来的那个光向」上。
	var resized := not _last_size.is_equal_approx(r.size)
	# force_light 也要进缓存 key：它变了必须重算，否则测试/截图会拿到上一轮的光向
	var force_changed := not force_light.is_equal_approx(_last_force)
	if not resized and not force_changed and not _dirty \
			and mouse == _last_mouse and is_equal_approx(amount, _last_amount):
		return
	_dirty = false
	_last_size = r.size
	# 鼠标/强度是全场共享的「有没有变」，尺寸是每张卡自己的
	_last_mouse = mouse
	_last_amount = amount
	_last_force = force_light

	var uv := Vector2.ZERO
	if force_light.x >= 0.0:
		uv = force_light
	else:
		uv = Vector2(
			(mouse.x - r.position.x) / r.size.x,
			(mouse.y - r.position.y) / r.size.y)
		# 不夹太死：远处的卡光带早就滑出去了，本来就该是平的；
		# 夹在 0..1 会让全场所有卡都顶着一个一模一样的光斑。
		uv = uv.clamp(Vector2(-1.6, -1.6), Vector2(2.6, 2.6))

	mat.set_shader_parameter("light", uv)
	mat.set_shader_parameter("holo", amount)
