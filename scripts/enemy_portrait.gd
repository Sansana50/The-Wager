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


static func load_texture(id: String) -> ImageTexture:
	if id == "":
		return null
	var path := art_path(id)
	if not FileAccess.file_exists(path):
		return null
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
