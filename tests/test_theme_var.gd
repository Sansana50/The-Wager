extends SceneTree

# 验证 style_title 等字体层级辅助函数
func _init() -> void:
	var ui = load("res://scripts/ui_theme.gd")
	var label := Label.new()
	ui.style_title(label)
	var fs: int = label.get_theme_font_size("font_size")
	var col: Color = label.get_theme_color("font_color")
	assert(fs == 26, "Title 字号应为 26，实际 %d" % fs)
	assert(col.is_equal_approx(ui.C_GOLD_HI) and col.r > col.g and col.g > col.b, "Title 应为高光金 C_GOLD_HI，实际 %s" % str(col))
	print("PASS style_title fs=%d col=%s" % [fs, col])

	var sub := Label.new()
	ui.style_subtitle(sub)
	assert(sub.get_theme_font_size("font_size") == 19, "SubTitle 字号应为 19")
	assert(sub.get_theme_color("font_color").is_equal_approx(ui.C_GOLD), "SubTitle 应为主金 C_GOLD")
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

	# 主题模板完整性与切换（黑金沙龙 vs 哥特星盘 vs 和风花札）
	var presets = load("res://scripts/theme_presets.gd")
	assert(presets.THEMES.has("salon") and presets.THEMES.has("astrolabe") and presets.THEMES.has("ukiyo") and presets.THEMES.has("genshin"), "应同时注册 salon、astrolabe、ukiyo 与 genshin 主题")
	for k in presets.SALON.keys():
		assert(presets.ASTROLABE.has(k), "ASTROLABE 缺少主题键: %s" % str(k))
		assert(presets.UKIYO.has(k), "UKIYO 缺少主题键: %s" % str(k))
		assert(presets.GENSHIN.has(k), "GENSHIN 缺少主题键: %s" % str(k))
	ui.set_theme("astrolabe")
	assert(ui.c("panel_bg") == presets.ASTROLABE["panel_bg"], "切换到哥特星盘后 panel_bg 应更新")
	assert(str(ui.v("table_style")) == "astrolabe", "哥特星盘桌面风格应为 astrolabe")
	ui.set_theme("ukiyo")
	assert(ui.c("panel_bg") == presets.UKIYO["panel_bg"], "切换到和风花札后 panel_bg 应更新")
	assert(str(ui.v("table_style")) == "ukiyo", "和风花札桌面风格应为 ukiyo")
	assert(str(ui.v("card_style")) == "ukiyo", "和风花札卡面风格应为 ukiyo")
	assert(str(ui.v("chip_shape")) == "seal", "和风花札押注形状应为 seal")
	ui.set_theme("salon")
	assert(str(ui.v("table_style")) == "salon", "切回黑金沙龙后桌面风格应为 salon")
	ui.set_theme("genshin")
	assert(ui.c("panel_bg") == presets.GENSHIN["panel_bg"], "切换到七圣提瓦特后 panel_bg 应更新")
	assert(str(ui.v("table_style")) == "genshin", "七圣提瓦特桌面风格应为 genshin")
	assert(str(ui.v("card_style")) == "genshin", "七圣提瓦特卡面风格应为 genshin")
	assert(str(ui.v("chip_shape")) == "gem", "七圣提瓦特押注形状应为 gem")
	var settings := load("res://scripts/settings.gd")
	settings.lock_disk()
	settings.theme = "genshin"
	var m_sc: Node = (load("res://menu.tscn") as PackedScene).instantiate()
	root.add_child(m_sc)
	await process_frame
	assert(m_sc.get_child_count() > 5, "genshin 主页应成功构建")
	m_sc.queue_free()
	var g_sc: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(g_sc)
	await process_frame
	assert(g_sc.get_child_count() > 5, "genshin 战斗界面应成功构建")
	g_sc.queue_free()
	settings.theme = "salon"
	ui.set_theme("salon")
	print("PASS theme_presets astrolabe, ukiyo & genshin")
	quit(0)
