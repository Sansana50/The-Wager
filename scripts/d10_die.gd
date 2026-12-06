extends Control
## 3D 投影十面骰（五角偏方面体 / Pentagonal Trapezohedron）绘制控件。
##
## 用纯 2D `_draw()` 实现真 3D 顶点旋转、背面剔除、画家排序、面法线光照、
## 鎏金棱线高光与随面透视旋转的刻字，无需额外 SubViewport 或外部 3D 模型。
## 供判定骰子演出与骰子工坊共用。

const UiTheme = preload("res://scripts/ui_theme.gd")

const RADIUS := 1.0
const APEX_H := 1.12
# 五角偏方面体四点共面条件：y_ring / h = (1 - cos 36°) / (1 + cos 36°) = tan²(18°)
const RING_Y := APEX_H * 0.1055728

# 光源方向（屏幕左上方偏前）
const LIGHT_DIR := Vector3(-0.42, -0.58, 0.70)

# 10 个面对应的数字（0..9），对立面相加为 9
const FACE_DIGITS: Array[int] = [0, 2, 4, 6, 8, 9, 7, 5, 3, 1]
const KANJI_DIGITS: Array[String] = ["零", "壱", "弐", "参", "肆", "伍", "陸", "漆", "捌", "玖"]

## 骰子角色："tens"（十位，黑金玛瑙）或 "units"（个位，墨翠黑金）
var role: String = "tens"
## 当前朝向正面的数字（0..9）
var digit: int = 0
## 兼容旧 Label.text 读取（如 test_ui._dice_value()）
var text: String:
	get:
		return str(digit)
## 当前 3D 旋转矩阵
var rot: Basis = Basis.IDENTITY
## 悬浮高度（0 = 落桌，1 = 抛起在空中；控制阴影偏移与缩放）
var air_height: float = 0.0
## 落定冲击波进度（0..1，<=0 表示无波纹）
var ring_progress: float = -1.0
## 状态色覆盖："" 默认，"ok" 翡翠绿，"bad" 绯红，"gold" 亮金
var state_tone: String = ""
## 整体缩放（用于落定弹性 kick）
var die_scale: float = 1.0
## 额外高光闪烁（0..1）
var flash_amount: float = 0.0

var _verts: Array[Vector3] = []
var _faces: Array[Array] = []       # 每项为 [i0, i1, i2, i3]
var _face_normals: Array[Vector3] = []
var _face_ups: Array[Vector3] = []  # 每个风筝面「数字正上方」的局部方向
var _digit_to_face: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(116, 124)
	_build_geometry()
	snap_to_digit(0)


func _build_geometry() -> void:
	_verts.clear()
	_faces.clear()
	_face_normals.clear()
	_face_ups.clear()
	_digit_to_face.clear()

	# 0: 顶锥点 (-Y 在屏幕空间为上方), 1: 底锥点 (+Y)
	_verts.append(Vector3(0.0, -APEX_H, 0.0))
	_verts.append(Vector3(0.0, APEX_H, 0.0))

	# 2..6: 上环 5 点
	for k in range(5):
		var a := float(k) * TAU / 5.0
		_verts.append(Vector3(RADIUS * cos(a), -RING_Y, RADIUS * sin(a)))

	# 7..11: 下环 5 点（错开 36°）
	for k in range(5):
		var a := (float(k) + 0.5) * TAU / 5.0
		_verts.append(Vector3(RADIUS * cos(a), RING_Y, RADIUS * sin(a)))

	# 0..4: 上半部 5 个风筝面 [Top, U[k], L[k], U[k+1]]
	for k in range(5):
		var u0 := 2 + k
		var u1 := 2 + ((k + 1) % 5)
		var l0 := 7 + k
		_add_face([0, u1, l0, u0], _verts[0] - _verts[l0])

	# 5..9: 下半部 5 个风筝面 [Bottom, L[k], U[k+1], L[k+1]]
	for k in range(5):
		var l0 := 7 + k
		var l1 := 7 + ((k + 1) % 5)
		var u1 := 2 + ((k + 1) % 5)
		_add_face([1, l0, u1, l1], _verts[u1] - _verts[1])

	for f_idx in range(FACE_DIGITS.size()):
		_digit_to_face[FACE_DIGITS[f_idx]] = f_idx


func _add_face(idx: Array, up_hint: Vector3) -> void:
	var c := (_verts[idx[0]] + _verts[idx[1]] + _verts[idx[2]] + _verts[idx[3]]) * 0.25
	var n := (_verts[idx[1]] - _verts[idx[0]]).cross(_verts[idx[2]] - _verts[idx[0]]).normalized()
	if n.dot(c) < 0.0:
		n = -n
	_faces.append(idx)
	_face_normals.append(n)
	_face_ups.append(up_hint.normalized())


## 计算让指定数字面朝正前方的理想 3D 旋转矩阵（带微倾宝石视角，能看到邻面棱角）
func target_basis_for_digit(d: int) -> Basis:
	var f_idx: int = int(_digit_to_face.get(clampi(d, 0, 9), 0))
	var n_local: Vector3 = _face_normals[f_idx]
	var down_local: Vector3 = -_face_ups[f_idx]
	var x_local := down_local.cross(n_local).normalized()
	var y_local := n_local.cross(x_local).normalized()
	# 转置后将局部 (x_local, y_local, n_local) 对齐到屏幕 (+X, +Y, +Z)
	var align := Basis(x_local, y_local, n_local).transposed()
	# 轻微 3/4 宝石倾角：十位微向左仰，个位微向右仰，成对摆放更立体
	var yaw := -0.14 if role == "tens" else 0.14
	var tilt := Basis(Vector3.RIGHT, 0.18) * Basis(Vector3.UP, yaw)
	return (tilt * align).orthonormalized()


func snap_to_digit(d: int) -> void:
	digit = clampi(d, 0, 9)
	rot = target_basis_for_digit(digit)
	queue_redraw()


func _palette() -> Dictionary:
	var accent_hi := UiTheme.c("accent_hi", Color("#F7E2A4"))
	var accent := UiTheme.c("accent", Color("#DFB45A"))
	var accent_lo := UiTheme.c("accent_lo", Color("#8A6529"))
	var ok_col := UiTheme.c("safe", Color("#32D486"))
	var bad_col := UiTheme.c("danger", Color("#E03A2E"))

	var base_dark := UiTheme.c("dice_tens_dark", Color("#0F1714")) if role == "tens" else UiTheme.c("dice_units_dark", Color("#0C2019"))
	var base_lit := UiTheme.c("dice_tens_lit", Color("#1E2C25")) if role == "tens" else UiTheme.c("dice_units_lit", Color("#18382C"))
	var rim := accent
	var num_col := accent_hi

	if state_tone == "ok":
		rim = ok_col.lerp(accent_hi, 0.25)
		num_col = UiTheme.c("dice_ok_num", Color("#A8F5C8"))
		base_lit = base_lit.lerp(ok_col, 0.18)
	elif state_tone == "bad":
		rim = bad_col.lerp(accent, 0.15)
		num_col = UiTheme.c("dice_bad_num", Color("#FFABA3"))
		base_lit = base_lit.lerp(bad_col, 0.22)
	elif state_tone == "gold":
		rim = accent_hi
		num_col = accent_hi
		base_lit = base_lit.lerp(accent, 0.14)

	return {
		"dark": base_dark,
		"lit": base_lit,
		"rim": rim,
		"rim_lo": accent_lo,
		"num": num_col,
	}


func _draw() -> void:
	var pal := _palette()
	var center := size * 0.5
	var base_r := minf(size.x, size.y) * 0.40 * die_scale * (1.0 + air_height * 0.16)
	var light := LIGHT_DIR.normalized()

	# 1. 落桌投影（空中时偏移更大、更淡）
	var sh_offset := Vector2(3.0 + air_height * 10.0, 8.0 + air_height * 16.0)
	var sh_alpha := lerpf(0.50, 0.22, clampf(air_height, 0.0, 1.0))
	var sh_pts := PackedVector2Array()
	var sh_rx := base_r * (0.94 - air_height * 0.12)
	var sh_ry := base_r * (0.76 - air_height * 0.10)
	for i in range(18):
		var a := float(i) * TAU / 18.0
		sh_pts.append(center + sh_offset + Vector2(cos(a) * sh_rx, sin(a) * sh_ry))
	draw_colored_polygon(sh_pts, Color(0.0, 0.0, 0.0, sh_alpha))

	# 2. 落定冲击波纹
	if ring_progress >= 0.0 and ring_progress < 1.0:
		var rp := ring_progress
		var ring_r := base_r * lerpf(0.85, 1.55, 1.0 - pow(1.0 - rp, 2.0))
		var ring_a := (1.0 - rp) * 0.75
		var ring_c: Color = pal["rim"]
		ring_c.a = ring_a
		draw_arc(center, ring_r, 0.0, TAU, 36, ring_c, lerpf(3.0, 1.0, rp), true)

	# 3. 3D 变换所有顶点并做简单透视投影
	var lift_y := -air_height * 18.0
	var proj := PackedVector2Array()
	var z_vals: Array[float] = []
	proj.resize(_verts.size())
	z_vals.resize(_verts.size())
	var fov := 4.4
	for i in range(_verts.size()):
		var v := rot * _verts[i]
		var persp := fov / (fov - v.z)
		proj[i] = center + Vector2(v.x * base_r * persp, v.y * base_r * persp + lift_y)
		z_vals[i] = v.z

	# 4. 收集可见面（背面剔除 + 深度排序）
	var visible: Array[Dictionary] = []
	for f_idx in range(_faces.size()):
		var n := (rot * _face_normals[f_idx]).normalized()
		if n.z <= -0.05:
			continue
		var idx: Array = _faces[f_idx]
		var avg_z := (z_vals[idx[0]] + z_vals[idx[1]] + z_vals[idx[2]] + z_vals[idx[3]]) * 0.25
		visible.append({"f": f_idx, "n": n, "z": avg_z})

	visible.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["z"] < b["z"])

	var is_ukiyo := str(UiTheme.v("table_style", "salon")) == "ukiyo"
	var font := get_theme_default_font() if is_ukiyo else ThemeDB.fallback_font
	if font == null:
		font = ThemeDB.fallback_font
	var font_size := int(round(base_r * (0.56 if is_ukiyo else 0.66)))

	# 5. 按由远及近顺序绘制风筝面、鎏金棱线与面内数字
	for item in visible:
		var f_idx: int = item["f"]
		var n: Vector3 = item["n"]
		var idx: Array = _faces[f_idx]
		var poly := PackedVector2Array([
			proj[idx[0]],
			proj[idx[1]],
			proj[idx[2]],
			proj[idx[3]],
		])

		# 漫反射 + 镜面高光
		var ndotl := clampf(n.dot(light), 0.0, 1.0)
		var half_vec := (light + Vector3(0.0, 0.0, 1.0)).normalized()
		var spec := pow(clampf(n.dot(half_vec), 0.0, 1.0), 16.0) * 0.42
		var facet_col: Color = pal["dark"].lerp(pal["lit"], 0.22 + ndotl * 0.78)
		facet_col = facet_col.lerp(pal["rim"], clampf(spec + flash_amount * 0.45, 0.0, 0.85))
		facet_col.a = 0.98
		draw_colored_polygon(poly, facet_col)

		# 棱线（暗金底边 + 亮金高光）
		var edge_w := lerpf(1.2, 2.4, clampf(n.z, 0.0, 1.0))
		var edge_col: Color = pal["rim_lo"].lerp(pal["rim"], 0.35 + ndotl * 0.65)
		var loop := PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]])
		draw_polyline(loop, edge_col, edge_w, true)

		# 正面偏正的面绘制刻字（带 3D 倾斜与透视压扁）
		if n.z > 0.36 and font != null:
			var f_center := (poly[0] + poly[1] + poly[2] + poly[3]) * 0.25
			var up_world := rot * _face_ups[f_idx]
			var up_2d := Vector2(up_world.x, up_world.y)
			var angle := 0.0
			if up_2d.length_squared() > 0.001:
				angle = up_2d.angle() + PI * 0.5
			var sx := clampf(0.55 + n.z * 0.45, 0.45, 1.0)
			var sy := clampf(n.z, 0.35, 1.0)
			var txt_alpha := smoothstep(0.36, 0.66, n.z)
			var d_val := FACE_DIGITS[f_idx]
			var txt := KANJI_DIGITS[d_val] if is_ukiyo else str(d_val)
			var txt_col: Color = pal["num"]
			txt_col.a = txt_alpha
			var sh_txt := Color(0.0, 0.0, 0.0, 0.70 * txt_alpha)

			draw_set_transform(f_center, angle, Vector2(sx, sy))
			var t_size := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
			var t_pos := Vector2(-t_size.x * 0.5, font.get_ascent(font_size) * 0.42)
			draw_string(font, t_pos + Vector2(0.0, 1.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, sh_txt)
			draw_string(font, t_pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, txt_col)
			# 6 和 9 加底部识别点，防止旋转时混淆
			if txt == "6" or txt == "9":
				var dot_y := t_pos.y + 4.5
				draw_line(Vector2(-5.0, dot_y), Vector2(5.0, dot_y), txt_col, 1.6, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
