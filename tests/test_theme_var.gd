extends SceneTree

# 验证 style_title 等字体层级辅助函数
func _init() -> void:
	var ui = load("res://scripts/ui_theme.gd")
	var label := Label.new()
	ui.style_title(label)
	var fs: int = label.get_theme_font_size("font_size")
	var col: Color = label.get_theme_color("font_color")
	assert(fs == 26, "Title 字号应为 26，实际 %d" % fs)
	assert(abs(col.r - 227.0 / 255.0) < 0.02 and abs(col.g - 201.0 / 255.0) < 0.02, "Title 应为哑光金高光 E3C98F，实际 %s" % str(col))
	print("PASS style_title fs=%d col=%s" % [fs, col])

	var sub := Label.new()
	ui.style_subtitle(sub)
	assert(sub.get_theme_font_size("font_size") == 19, "SubTitle 字号应为 19")
	assert(abs(sub.get_theme_color("font_color").g - 162.0 / 255.0) < 0.02, "SubTitle 应为哑光金 C9A25B")
	print("PASS style_subtitle")

	var dim := Label.new()
	ui.style_dim(dim)
	assert(dim.get_theme_font_size("font_size") == 13, "Dim 字号应为 13")
	assert(dim.get_theme_color("font_color").r < 0.6, "Dim 应为灰字")
	print("PASS style_dim")

	# 面板盒：投影 + 顶部高光结构
	var rb = ui.make_panel()
	assert(rb.shadow_size == 8 and rb.shadow_color.a > 0.3, "面板应有投影")
	assert(rb.hi_color.a > 0.0, "面板应有顶部高光")
	assert(rb.inner_box.bg_color == ui.C_PANEL, "面板底色")
	print("PASS make_panel shadow=%d hi_a=%.2f" % [rb.shadow_size, rb.hi_color.a])

	# 进度条渐变：程序生成 48x12 圆角渐变图
	var sb: StyleBoxTexture = ui.gold_fill()
	assert(sb.texture.get_width() == 48 and sb.texture.get_height() == 12, "fill 纹理尺寸")
	var img: Image = sb.texture.get_image()
	assert(img.get_pixel(0, 0).a == 0.0, "左上角应透明")
	assert(img.get_pixel(2, 2).a > 0.9, "圆内应不透明")
	assert(img.get_pixel(24, 6).a > 0.9, "中心应不透明")
	print("PASS gold_fill")
	quit(0)
