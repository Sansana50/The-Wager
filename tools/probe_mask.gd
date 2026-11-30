extends Control
# 探针：验证 shaders/rounded_mask.gdshader 是否把立绘主体整体压暗。
#
# 旧版探针拿「原图 (150,200)」和「300×400 渲染结果 (150,200)」直接比 —— 两张图
# 尺寸不同，比的根本不是同一块内容，数字没有意义（差出 0.1 / 0.678 都是错位）。
#
# 新做法：同一个纹理、同样尺寸渲两次（左带 shader、右不带），逐像素差分。
# 蒙版正常时，主体应该几乎完全一致，只有边缘 ~2px 的暗边带不同。
# 蒙版写反时，主体整片会被混入 45% 暗色 → 大面积差异。
#
# 跑法（必须带窗口，headless 拿不到像素）：
#   godot --path godot-m0 probe_mask.tscn

const PORTRAIT = preload("res://scripts/enemy_portrait.gd")
const W := 300
const H := 400
const PAD := 24  # 跳过边缘带，只比主体


func _ready() -> void:
	var tex: Texture2D = PORTRAIT.load_texture("boss")
	if tex == null:
		print("PROBE_FAIL: 找不到立绘")
		get_tree().quit(1)
		return

	var vp := SubViewport.new()
	vp.size = Vector2i(W * 2, H)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	add_child(vp)

	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.size = Vector2(W * 2, H)
	vp.add_child(bg)

	# 左：带圆角蒙版
	var masked := TextureRect.new()
	masked.texture = tex
	masked.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	masked.stretch_mode = TextureRect.STRETCH_SCALE
	masked.size = Vector2(W, H)
	masked.position = Vector2.ZERO
	masked.material = PORTRAIT.rounded_material(W, H, 14.0)
	vp.add_child(masked)

	# 右：同一张图，不挂材质（对照组）
	var plain := TextureRect.new()
	plain.texture = tex
	plain.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plain.stretch_mode = TextureRect.STRETCH_SCALE
	plain.size = Vector2(W, H)
	plain.position = Vector2(W, 0)
	vp.add_child(plain)

	for i in range(5):
		await get_tree().process_frame
	await get_tree().create_timer(0.25).timeout

	var out := vp.get_texture().get_image()
	out.save_png("user://probe_mask.png")

	var diff_px := 0
	var total := 0
	var sum_delta := 0.0
	var max_delta := 0.0
	var worst := Vector2i.ZERO
	for y in range(PAD, H - PAD):
		for x in range(PAD, W - PAD):
			var a := out.get_pixel(x, y)
			var b := out.get_pixel(x + W, y)
			var d := maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), absf(a.b - b.b))
			if d > 0.008:
				diff_px += 1
			if d > max_delta:
				max_delta = d
				worst = Vector2i(x, y)
			sum_delta += d
			total += 1

	var pct := 100.0 * float(diff_px) / maxf(float(total), 1.0)
	var mean := sum_delta / maxf(float(total), 1.0)
	print("PROBE body_diff_px=%d / %d (%.2f%%)  mean_delta=%.4f  max_delta=%.4f @%s" % [
		diff_px, total, pct, mean, max_delta, str(worst),
	])
	# 判据：主体差异应该 < 1%（只剩抗锯齿噪声）；写反时会是 100%（整片暗 45%）
	if pct < 1.0:
		print("PROBE PASS: 主体未被泼暗色（差异 %.2f%% 属于噪声）" % pct)
	else:
		print("PROBE FAIL: 主体有 %.2f%% 像素被改动（max_delta=%.3f）" % [pct, max_delta])

	# 附：圆角处应该被切掉（左图角上比右图暗，说明 alpha 生效）
	var c0 := out.get_pixel(1, 1)
	var c1 := out.get_pixel(1 + W, 1)
	print("PROBE corner masked=(%.2f,%.2f,%.2f) plain=(%.2f,%.2f,%.2f)" % [
		c0.r, c0.g, c0.b, c1.r, c1.g, c1.b,
	])
	get_tree().quit(0)
