extends RefCounted
# ============================================================
#  敌人立绘：占位符版。
#
#  图片本体在 res://assets/enemies/<id>.png（占位符由
#  tools/gen_enemy_art.py 生成）。以后有了真美术，只需要
#  用同名文件覆盖 PNG（建议 3:4 竖版），游戏里自动换成新图，
#  不用改任何代码。文件缺失时回退到 make_fallback() 画的
#  简易占位（色框 + 名字首字 + 档位色带）。
# ============================================================

const GameData = preload("res://scripts/game_data.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")

const ART_DIR := "res://assets/enemies/"


static func art_path(id: String) -> String:
	return ART_DIR + id + ".png"


static func load_texture(id: String) -> Texture2D:
	if id == "":
		return null
	var path := art_path(id)
	# 走资源系统（.png 会被导入成 CompressedTexture2D）。
	# 老写法 Image.load_from_file("res://...") 在导出的 exe/apk 里读不到资源，
	# 会退化成一堆占位框 —— 导出时 Godot 只搬导入后的 .ctex。
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			return res as Texture2D
	if not FileAccess.file_exists(path):
		return null
	# 开发期兜底：编辑器里刚生成、还没来得及导入的图
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


static func make_fallback(opp: Dictionary, w: float, h: float) -> Control:
	var tier := clampi(int(opp.get("tier", 1)), 1, 3)
	var tcol: Color = GameData.TIER_COLORS[tier - 1]

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(w, h)
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#101A16")
	st.border_color = tcol.darkened(0.3)
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	st.content_margin_left = 0.0
	st.content_margin_right = 0.0
	st.content_margin_top = 0.0
	st.content_margin_bottom = 0.0
	panel.add_theme_stylebox_override("panel", st)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	panel.add_child(vb)

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(center)

	var name := str(opp.get("name", "?"))
	var glyph := Label.new()
	glyph.text = name.substr(0, 1)
	glyph.add_theme_font_size_override("font_size", int(h * 0.34))
	glyph.add_theme_color_override("font_color", UiTheme.C_GOLD)
	center.add_child(glyph)

	var band_h := int(h * 0.16)
	var band := Control.new()
	band.custom_minimum_size = Vector2(0, band_h)
	vb.add_child(band)

	var fill := ColorRect.new()
	fill.color = tcol.darkened(0.35)
	fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	band.add_child(fill)

	var tier_label := Label.new()
	tier_label.text = GameData.TIER_NAMES[tier - 1]
	tier_label.add_theme_font_size_override("font_size", int(h * 0.065))
	tier_label.add_theme_color_override("font_color", Color("#EDE4CF"))
	tier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tier_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	band.add_child(tier_label)

	return panel


# ------------------------------------------------------------
#  圆角立绘：图片本体是方的，蒙版在渲染时把四角切圆
#  （以后换真美术也不用先切角，换文件就行）
# ------------------------------------------------------------
const ROUNDED_SHADER = preload("res://shaders/rounded_mask.gdshader")


static func rounded_material(w: float, h: float, radius := 14.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = ROUNDED_SHADER
	mat.set_shader_parameter("box", Vector2(w, h))
	mat.set_shader_parameter("radius", radius)
	return mat


## 有图就用图（带圆角蒙版），没图回退到 make_fallback。
static func make_portrait(opp: Dictionary, w: float, h: float, radius := 14.0) -> Control:
	var id := GameData.opponent_id(opp)
	var tex := load_texture(id)
	var box: Control
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.custom_minimum_size = Vector2(w, h)
		tr.material = rounded_material(w, h, radius)
		box = tr
	else:
		box = make_fallback(opp, w, h)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return box


## 悬停时给玩家看的一句话：这个人是谁、他这张桌子有什么不一样
static func describe(opp: Dictionary) -> String:
	if opp.is_empty():
		return ""
	var tier := clampi(int(opp.get("tier", 1)), 1, 3)
	var facts: Array[String] = []
	facts.append("本金 %d" % int(opp.get("bankroll", 0)))
	facts.append("每张押 %d" % int(opp.get("bet", 1)))
	if bool(opp.get("can_bust", false)):
		facts.append("会爆牌")
	if int(opp.get("extra_chips", 0)) > 0:
		facts.append("多 %d 筹码" % int(opp.get("extra_chips", 0)))
	if float(opp.get("cash", 0.8)) > 0.8001:
		facts.append("兑现 %.2f" % float(opp.get("cash", 0.8)))
	var head := "%s　·　%s\n" % [str(opp.get("name", "?")), GameData.TIER_NAMES[tier - 1]]
	return head + str(opp.get("desc", "")) + "\n" + "　".join(facts)
