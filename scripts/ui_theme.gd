extends RefCounted

# ============================================================
#  全局视觉：配色、主题、背景、流派颜色。
#  menu / codex / game 三个场景共用。
# ============================================================

const C_BG_TOP := Color("#12362A")
const C_BG_BOTTOM := Color("#060E0B")
const C_PANEL := Color("#0E1A15")
const C_PANEL_EDGE := Color("#2C4438")
const C_GOLD := Color("#E0B453")
const C_GOLD_DIM := Color("#8C6A2A")
const C_TEXT := Color("#EDE4CF")
const C_TEXT_DIM := Color("#8F968C")
const C_DEALER := Color("#D2685A")
const C_DANGER := Color("#C0392B")

const KIND_COLORS := {
	"rule": Color("#5B9BD5"),
	"deck": Color("#B07CE8"),
	"num": Color("#E0B453"),
	"meta": Color("#5FC08A"),
}

const KIND_NAMES := {"rule": "规则", "deck": "牌组", "num": "数值", "meta": "收益"}


static func make_font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"Microsoft YaHei", "Microsoft YaHei UI", "SimHei",
		"PingFang SC", "Noto Sans CJK SC", "Source Han Sans SC", "sans-serif",
	])
	return font


static func make_box(bg: Color, border: Color, radius: int, border_w: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_w)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 16.0
	box.content_margin_right = 16.0
	box.content_margin_top = 8.0
	box.content_margin_bottom = 8.0
	return box


static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = make_font()
	t.default_font_size = 17

	t.set_stylebox("normal", "Button", make_box(Color("#1B2823"), Color("#3A5245"), 10, 1))
	t.set_stylebox("hover", "Button", make_box(Color("#254237"), C_GOLD, 10, 2))
	t.set_stylebox("pressed", "Button", make_box(Color("#2E4A2F"), C_GOLD, 10, 2))
	t.set_stylebox("disabled", "Button", make_box(Color("#121A16"), Color("#212C26"), 10, 1))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", C_TEXT)
	t.set_color("font_hover_color", "Button", Color("#FFF4D6"))
	t.set_color("font_pressed_color", "Button", C_GOLD)
	t.set_color("font_disabled_color", "Button", Color("#59615A"))

	t.set_stylebox("background", "ProgressBar", make_box(Color("#0A1310"), Color("#24332C"), 8, 1))
	t.set_stylebox("fill", "ProgressBar", make_box(Color("#3E7A5E"), Color(0, 0, 0, 0), 8, 0))

	t.set_color("font_color", "Label", C_TEXT)
	t.set_color("default_color", "RichTextLabel", Color("#C8D2C6"))
	return t


static func add_background(parent: Control) -> void:
	var bg := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, C_BG_TOP)
	grad.set_color(1, C_BG_BOTTOM)
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.0, 0.0)
	tex.fill_to = Vector2(0.0, 1.0)
	tex.width = 8
	tex.height = 256
	bg.texture = tex
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	parent.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vig := TextureRect.new()
	var vg := Gradient.new()
	vg.set_color(0, Color(0, 0, 0, 0.0))
	vg.set_color(1, Color(0, 0, 0, 0.75))
	var vtex := GradientTexture2D.new()
	vtex.gradient = vg
	vtex.fill = GradientTexture2D.FILL_RADIAL
	vtex.fill_from = Vector2(0.5, 0.5)
	vtex.fill_to = Vector2(1.0, 0.5)
	vtex.width = 256
	vtex.height = 256
	vig.texture = vtex
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	parent.add_child(vig)
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func archetype_color(tags: Array) -> Color:
	if tags.has("压"):
		return Color("#D9553F")
	if tags.has("守"):
		return Color("#4E86C7")
	if tags.has("穷"):
		return Color("#9A6BD4")
	if tags.has("快"):
		return Color("#4FAE7C")
	return C_GOLD


static func kind_color(kind: String) -> Color:
	return KIND_COLORS.get(kind, C_GOLD)
