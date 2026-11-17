extends SceneTree

# 卡面镭射：材质是否真的挂上了、强度是否跟着设置走、光向在布局前后有没有算错。
#   godot --headless --path . --script res://tests/test_holo.gd
#
# 这套断言来自一次真 bug：驱动在布局之前就跑了一次，`get_global_rect()` 还是 0 尺寸，
# 算出来的光向是天文数字（被 clamp 到 2.6），然后「鼠标没动」的缓存让它再也不重算 ——
# 于是那张卡永远顶着一个错的光斑。所以这里专门盯「尺寸变了要不要重算」。

const GameData = preload("res://scripts/game_data.gd")
const Settings = preload("res://scripts/settings.gd")
const CardView = preload("res://scripts/card_view.gd")
const HOLO_DRIVER = preload("res://scripts/card_holo_driver.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _init() -> void:
	Settings.lock_disk()
	Settings.holo = "mid"
	await _test_material()
	await _test_strength()
	await _test_driver()
	Settings.holo = "mid"

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: %d" % fails)
	quit(1 if fails > 0 else 0)


# 找出卡片里的卡面节点（挂 ShaderMaterial 的那个 ColorRect）
func _face(card: Control) -> ColorRect:
	for n in _walk(card):
		if n is ColorRect and n.material is ShaderMaterial:
			return n
	return null


func _walk(n: Node) -> Array:
	var out: Array = [n]
	for c in n.get_children():
		out.append_array(_walk(c))
	return out


func _driver_of(face: Control) -> Node:
	for c in face.get_children():
		if c.get_script() == HOLO_DRIVER:
			return c
	return null


func _test_material() -> void:
	print("== 卡面：不再是烘出来的贴图，而是一块挂 shader 的面 ==")
	var view := CardView.new(null)
	var card: Control = view.make_card(GameData.make_card("press", 2, "lone"), Callable())
	root.add_child(card)
	await self.process_frame

	var face := _face(card)
	check(face != null, "卡面节点存在（ColorRect + ShaderMaterial）")
	check(face != null and face.material.shader != null, "材质上真的挂了 shader")
	if face != null:
		check(_driver_of(face) != null, "卡面挂了自己的光照驱动")
		# 圆角和尺寸必须传进去，否则圆角是方的、星点密度也不对
		var mat: ShaderMaterial = face.material
		check(is_equal_approx(float(mat.get_shader_parameter("corner")), 12.0),
			"圆角半径传进 shader（sc=1.0 时是 12）")
		var size: Vector2 = mat.get_shader_parameter("card_size")
		check(size.x >= 190.0 and size.y >= 260.0, "卡面像素尺寸传进 shader（%s）" % str(size))
		# 流派色必须真的传进去，否则所有卡一个色
		var tint: Color = mat.get_shader_parameter("tint")
		check(tint.r > 0.2 or tint.g > 0.2 or tint.b > 0.2, "流派色传进 shader（%s）" % tint.to_html(false))

	card.queue_free()
	await self.process_frame


func _test_strength() -> void:
	print("== 强度：设置里切档，卡面材质立刻跟着变 ==")
	check(is_equal_approx(Settings.holo_amount(), 1.0), "默认「中」= 1.0")

	var view := CardView.new(null)
	for mode in Settings.HOLO_ORDER:
		Settings.holo = mode
		var card: Control = view.make_card(GameData.make_card("guard", 1, ""), Callable())
		root.add_child(card)
		await self.process_frame
		var face := _face(card)
		var got := -1.0
		if face != null:
			got = float(face.material.get_shader_parameter("holo"))
		check(is_equal_approx(got, Settings.HOLO_MODES[mode]),
			"%s 档 → 材质 holo=%s（期望 %s）" % [mode, str(got), str(Settings.HOLO_MODES[mode])])
		card.queue_free()
		await self.process_frame

	# 「关」必须是 0，不能是「很小的值」——否则弱机上关了还是有一层雾
	Settings.holo = "off"
	check(is_equal_approx(Settings.holo_amount(), 0.0), "「关」= 0.0，不是小数值")


func _test_driver() -> void:
	print("== 光向：布局完成后才算，尺寸变了要重算 ==")
	Settings.holo = "mid"
	Settings.fullscreen = false

	var view := CardView.new(null)
	var card: Control = view.make_card(GameData.make_card("skim", 1, ""), Callable())
	card.position = Vector2(300, 200)
	root.add_child(card)
	await self.process_frame
	await self.process_frame

	var face := _face(card)
	var drv := _driver_of(face)
	check(drv != null, "驱动节点在")

	# 钉死光向：驱动必须照它写进材质
	HOLO_DRIVER.force_light = Vector2(0.25, 0.75)
	await self.process_frame
	await self.process_frame
	var light: Vector2 = face.material.get_shader_parameter("light")
	check(light.distance_to(Vector2(0.25, 0.75)) < 0.02,
		"force_light 生效（光向 = %s）" % str(light))

	# 缩放 = 「悬停放大 1.25」：尺寸变了必须重算，否则光向停在旧尺寸上
	HOLO_DRIVER.force_light = Vector2(-1.0, -1.0)
	card.scale = Vector2(1.25, 1.25)
	await self.process_frame
	await self.process_frame
	light = face.material.get_shader_parameter("light")
	# 鼠标在无头模式下固定在 (0,0) 附近，放大后这张卡的光向应该还在合理范围里
	check(light.x > -3.0 and light.x < 4.0 and light.y > -3.0 and light.y < 4.0,
		"放大后光向仍是有限值（%s）" % str(light))

	card.queue_free()
	await self.process_frame
