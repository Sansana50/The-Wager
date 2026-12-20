extends RefCounted

# ============================================================
#  全局视觉：配色、主题、背景、流派颜色。
#  menu / codex / game 三个场景共用。
#
#  质感原则（2026-11 用户拍板：暗金哑光）：
#  - 金色三档：C_GOLD_HI 高光 / C_GOLD 主金 / C_GOLD_LO 暗部
#    （哑光 = 低对比、低饱和，不刺眼）
#  - 所有面板带投影 + 顶部内高光（RaisedBox），不再平贴
#  - 按钮三态：hover 金色外发光、pressed 下压
#  - 背景渐变去 banding + 绒面噪点
#  - 字号层级：Title 26 / SubTitle 19 / Body 15 / Dim 13
# ============================================================

const Presets = preload("res://scripts/theme_presets.gd")

static var active_theme_id: String = Presets.DEFAULT_ID
static var _theme_cache: Dictionary = {}
static var _gold_fill_cache: Dictionary = {}


static func _is_low_gpu() -> bool:
	if OS.has_feature("switch") or OS.has_feature("mobile") or OS.has_feature("android") or OS.get_name().to_lower() == "switch":
		return true
	var args := OS.get_cmdline_user_args()
	return "--switch" in args or "switch=on" in args


static func set_theme(id: String) -> void:
	active_theme_id = id if Presets.THEMES.has(id) else Presets.DEFAULT_ID


static func current() -> Dictionary:
	return Presets.get_preset(active_theme_id)


static func c(key: String, fallback: Color = Color.WHITE) -> Color:
	var cur := current()
	return cur.get(key, fallback) as Color


static func v(key: String, fallback = null):
	return current().get(key, fallback)


const C_BG_TOP := Color("#134B38")
const C_BG_MID := Color("#09261D")
const C_BG_BOTTOM := Color("#040D0A")
const C_PANEL := Color("#0A1A14")
const C_PANEL_EDGE := Color("#1F3D30")
const C_GOLD_HI := Color("#F7E2A4")
const C_GOLD := Color("#DFB45A")
const C_GOLD_LO := Color("#8A6529")
const C_GOLD_DIM := C_GOLD_LO
const C_TEXT := Color("#F7F2E6")
const C_TEXT_DIM := Color("#96ACA2")
const C_DEALER := Color("#F05248")
const C_DANGER := Color("#E03A2E")

const KIND_COLORS := {
	"rule": Color("#3D94F0"),
	"deck": Color("#AC66F5"),
	"num": Color("#DFB45A"),
	"meta": Color("#32D486"),
}

const KIND_NAMES := {"rule": "规则", "deck": "牌组", "num": "数值", "meta": "收益"}


# ------------------------------------------------------------
#  浮雕面板：投影 + 外暗边 + 顶部内高光，一次绘制完成。
#  用 draw_style_box 委托三个 StyleBoxFlat 叠加。
# ------------------------------------------------------------
class RaisedBox extends StyleBox:
	var inner_box: StyleBoxFlat = null
	var shadow_color := Color(0.0, 0.0, 0.0, 0.45)
	var shadow_size := 8
	var shadow_offset := Vector2(0, 4)
	var hi_color := Color(0.0, 0.0, 0.0, 0.0)   # 顶部内高光，a > 0 才画
	var hi_height := 2
	var _shadow_box: StyleBoxFlat = null

	func rebuild() -> void:
		_shadow_box = StyleBoxFlat.new()
		_shadow_box.bg_color = Color(0, 0, 0, 0)
		_shadow_box.shadow_color = shadow_color
		_shadow_box.shadow_size = shadow_size
		_shadow_box.shadow_offset = shadow_offset
		if inner_box != null:
			_shadow_box.set_corner_radius_all(inner_box.corner_radius_top_left)

	func _draw(rid: RID, rect: Rect2) -> void:
		if _shadow_box == null:
			rebuild()
		var low := OS.has_feature("switch") or OS.has_feature("mobile") or OS.has_feature("android") or OS.get_name().to_lower() == "switch" or ("--switch" in OS.get_cmdline_user_args())
		if not low:
			_shadow_box.draw(rid, rect)
		if inner_box != null:
			inner_box.draw(rid, rect)
		if hi_color.a > 0.0:
			var r := Rect2(
				rect.position + Vector2(1, 1),
				Vector2(maxf(rect.size.x - 2.0, 0.0), float(hi_height))
			)
			RenderingServer.canvas_item_add_rect(rid, r, hi_color)

	func get_style_margin(side: Side) -> float:
		return inner_box.get_style_margin(side) if inner_box != null else 0.0


const ZH_FONT_PATH := "res://assets/fonts/NotoSansSC.ttf"
static var _font_regular: Font = null
static var _font_bold: Font = null


static func make_font(bold := false) -> Font:
	if bold and _font_bold != null:
		return _font_bold
	if not bold and _font_regular != null:
		return _font_regular

	if ResourceLoader.exists(ZH_FONT_PATH):
		var base := load(ZH_FONT_PATH) as Font
		if base != null:
			_font_regular = base
			var v := FontVariation.new()
			v.base_font = base
			v.variation_embolden = 0.45
			_font_bold = v
			return _font_bold if bold else _font_regular

	var font := SystemFont.new()
	if bold:
		font.font_names = PackedStringArray([
			"Microsoft YaHei Bold", "Microsoft YaHei UI Bold", "Microsoft YaHei",
			"SimHei", "PingFang SC", "Noto Sans CJK SC", "Source Han Sans SC", "sans-serif",
		])
		font.font_weight = 700
	else:
		font.font_names = PackedStringArray([
			"Microsoft YaHei", "Microsoft YaHei UI", "SimHei",
			"PingFang SC", "Noto Sans CJK SC", "Source Han Sans SC", "sans-serif",
		])
	return font


static func _adapt_color(col: Color, is_border: bool) -> Color:
	if active_theme_id == Presets.DEFAULT_ID or col.a <= 0.001:
		return col
	# 自动将沙龙模板遗留的暗绿底色/边框映射到当前主题（如哥特星盘的深紫黑曜）
	if col.g > col.r * 1.15 and col.g > col.b * 1.05 and col.g < (0.36 if is_border else 0.25):
		var target := c("panel_edge", C_PANEL_EDGE) if is_border else (c("panel_deep", C_PANEL) if col.g < 0.075 else c("panel_card", C_PANEL))
		return Color(target.r, target.g, target.b, col.a)
	return col


# 纯色盒（卡面边框等不需要投影的地方）
static func make_box(bg: Color, border: Color, radius: int, border_w: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = _adapt_color(bg, false)
	box.border_color = _adapt_color(border, true)
	box.set_border_width_all(border_w)
	box.set_corner_radius_all(radius)
	box.corner_detail = clampi(radius, 12, 24)
	box.anti_aliasing = true
	box.anti_aliasing_size = 1.2
	box.content_margin_left = 16.0
	box.content_margin_right = 16.0
	box.content_margin_top = 8.0
	box.content_margin_bottom = 8.0
	return box


# 浮雕面板：投影 + 外暗边 + 顶部金色高光
static func make_panel(
	bg: Color = C_PANEL,
	border: Color = C_PANEL_EDGE,
	radius: int = 12,
	border_w: int = 1,
	hi: Color = Color(C_GOLD_HI, 0.28),
	shadow_size := 8
) -> RaisedBox:
	var rb := RaisedBox.new()
	var inner := StyleBoxFlat.new()
	inner.bg_color = c("panel_bg", C_PANEL) if bg == C_PANEL else _adapt_color(bg, false)
	inner.border_color = c("panel_edge", C_PANEL_EDGE) if border == C_PANEL_EDGE else _adapt_color(border, true)
	inner.set_border_width_all(border_w)
	inner.set_corner_radius_all(radius)
	inner.content_margin_left = 16.0
	inner.content_margin_right = 16.0
	inner.content_margin_top = 10.0
	inner.content_margin_bottom = 10.0
	rb.inner_box = inner
	rb.hi_color = hi
	rb.shadow_size = shadow_size
	rb.rebuild()
	return rb


# 按钮盒：无大投影（避免按钮群投影脏），hover 用金色外发光替代
static func make_btn_box(
	bg: Color,
	border: Color,
	radius: int,
	border_w: int,
	glow: Color = Color(0, 0, 0, 0),
	shadow_size := 3
) -> RaisedBox:
	var rb := RaisedBox.new()
	var inner := StyleBoxFlat.new()
	inner.bg_color = c("panel_bg", C_PANEL) if bg == C_PANEL else _adapt_color(bg, false)
	inner.border_color = c("panel_edge", C_PANEL_EDGE) if border == C_PANEL_EDGE else _adapt_color(border, true)
	inner.set_border_width_all(border_w)
	inner.set_corner_radius_all(radius)
	inner.content_margin_left = 14.0
	inner.content_margin_right = 14.0
	inner.content_margin_top = 6.0
	inner.content_margin_bottom = 6.0
	rb.inner_box = inner
	rb.shadow_color = Color(0, 0, 0, 0.35)
	rb.shadow_size = shadow_size
	rb.shadow_offset = Vector2(0, 2)
	rb.hi_color = Color(C_GOLD_HI, 0.10)
	rb.hi_height = 1
	rb.rebuild()
	if glow.a > 0.0:
		rb.shadow_color = glow
		rb.shadow_size = 7
		rb.shadow_offset = Vector2.ZERO
		rb.rebuild()
	return rb


# 金色三段渐变（哑光）：用于进度条 fill（StyleBoxTexture 无圆角属性，
# 直接程序生成带圆角 alpha 的渐变图）
static func gold_fill() -> StyleBoxTexture:
	if _gold_fill_cache.has(active_theme_id):
		return _gold_fill_cache[active_theme_id] as StyleBoxTexture
	var w := 48
	var h := 12
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var grad := Gradient.new()
	grad.set_color(0, c("accent_lo", C_GOLD_LO))
	grad.set_color(0.55, c("accent", C_GOLD))
	grad.set_color(1, c("accent_hi", C_GOLD_HI))
	var r := 4
	var r2 := r * r
	for y in h:
		for x in w:
			var c := grad.sample(x / float(w - 1))
			var in_corner := false
			var cx: float
			var cy: float
			if x < r and y < r:
				cx = x; cy = y; in_corner = true
			elif x > w - 1 - r and y < r:
				cx = w - 1 - x; cy = y; in_corner = true
			elif x < r and y > h - 1 - r:
				cx = x; cy = h - 1 - y; in_corner = true
			elif x > w - 1 - r and y > h - 1 - r:
				cx = w - 1 - x; cy = h - 1 - y; in_corner = true
			if in_corner and (r - cx) * (r - cx) + (r - cy) * (r - cy) > r2:
				c.a = 0.0
			img.set_pixel(x, y, c)
	var sb := StyleBoxTexture.new()
	sb.texture = ImageTexture.create_from_image(img)
	_gold_fill_cache[active_theme_id] = sb
	return sb


static func build_theme() -> Theme:
	var cache_key := active_theme_id + ("_low" if _is_low_gpu() else "")
	if _theme_cache.has(cache_key):
		return _theme_cache[cache_key] as Theme
	var t := Theme.new()
	t.default_font = make_font()
	t.default_font_size = 16

	var btn_bg := c("panel_card", Color("#1B2823")).lightened(0.05)
	var btn_hov := btn_bg.lightened(0.08)
	var btn_prs := btn_bg.lightened(0.03)
	var btn_dis := c("panel_deep", Color("#121A16"))
	var ac_lo := c("accent_lo", C_GOLD_LO)
	var ac := c("accent", C_GOLD)
	var ac_hi := c("accent_hi", C_GOLD_HI)
	var p_edge := c("panel_edge", C_PANEL_EDGE)
	var btn_r := int(v("btn_radius", 10))

	t.set_stylebox("normal", "Button", make_btn_box(btn_bg, ac_lo, btn_r, 1))
	t.set_stylebox("hover", "Button", make_btn_box(btn_hov, ac, btn_r, 1, Color(ac, 0.45)))
	t.set_stylebox("pressed", "Button", make_btn_box(btn_prs, ac_hi, btn_r, 1, Color(0, 0, 0, 0), 0))
	t.set_stylebox("disabled", "Button", make_btn_box(btn_dis, p_edge, btn_r, 1, Color(0, 0, 0, 0), 0))
	var btn_focus := StyleBoxFlat.new()
	btn_focus.draw_center = false
	btn_focus.border_color = Color("#FFE27A")
	btn_focus.set_border_width_all(3)
	btn_focus.set_corner_radius_all(btn_r + 2)
	btn_focus.set_expand_margin_all(3.0)
	btn_focus.shadow_color = Color(1.0, 0.85, 0.30, 0.55)
	btn_focus.shadow_size = 8
	t.set_stylebox("focus", "Button", btn_focus)
	t.set_color("font_color", "Button", c("text", C_TEXT))
	t.set_color("font_hover_color", "Button", Color("#FFF4D6"))
	t.set_color("font_focus_color", "Button", Color("#FFF7DC"))
	t.set_color("font_pressed_color", "Button", ac_hi)
	t.set_color("font_disabled_color", "Button", Color("#59615A"))

	t.set_stylebox("background", "ProgressBar", make_box(c("panel_deep", Color("#0A1310")), p_edge, 8, 1))
	t.set_stylebox("fill", "ProgressBar", gold_fill())

	t.set_color("font_color", "Label", C_TEXT)
	t.set_color("default_color", "RichTextLabel", Color("#C8D2C6"))

	# ---- 字号层级（theme type variation：set_type_variation(变体名, 基础类型)） ----
	# Title：页面标题 26 粗金 + 投影
	t.set_type_variation("Title", "Label")
	t.set_font("font", "Title", make_font(true))
	t.set_font_size("font_size", "Title", 26)
	t.set_color("font_color", "Title", C_GOLD_HI)
	t.set_color("font_shadow_color", "Title", Color(0, 0, 0, 0.55))
	t.set_constant("shadow_offset_x", "Title", 0)
	t.set_constant("shadow_offset_y", "Title", 2)
	t.set_constant("shadow_outline_size", "Title", 4)
	# SubTitle：区块标题 19 粗金
	t.set_type_variation("SubTitle", "Label")
	t.set_font("font", "SubTitle", make_font(true))
	t.set_font_size("font_size", "SubTitle", 19)
	t.set_color("font_color", "SubTitle", C_GOLD)
	t.set_color("font_shadow_color", "SubTitle", Color(0, 0, 0, 0.45))
	t.set_constant("shadow_offset_x", "SubTitle", 0)
	t.set_constant("shadow_offset_y", "SubTitle", 1)
	t.set_constant("shadow_outline_size", "SubTitle", 3)
	# Body：正文 15
	t.set_type_variation("Body", "Label")
	t.set_font_size("font_size", "Body", 15)
	# Dim：辅助说明 13 灰
	t.set_type_variation("Dim", "Label")
	t.set_font_size("font_size", "Dim", 13)
	t.set_color("font_color", "Dim", C_TEXT_DIM)
	_theme_cache[cache_key] = t
	return t


static func add_background(parent: Control) -> void:
	# 1) 干净深邃的皇家祖母绿径向舞台光（去掉原先发灰发脏的白色噪点层与死黑暗角）
	var bg := TextureRect.new()
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.52, 1.0])
	grad.colors = PackedColorArray([
		c("bg_top", C_BG_TOP),
		c("bg_mid", C_BG_MID),
		c("bg_bottom", C_BG_BOTTOM),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.34)
	tex.fill_to = Vector2(1.05, 0.95)
	tex.width = 512
	tex.height = 512
	bg.texture = tex
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 2) 柔和干净的边缘聚拢暗角（不压灰中心区域）
	var vig := TextureRect.new()
	var vg := Gradient.new()
	vg.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
	vg.colors = PackedColorArray([Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.08), Color(0, 0, 0, 0.45)])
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
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(vig)
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# ------------------------------------------------------------
#  字体层级辅助：直接打节点 override，比 theme variation 可靠
#  （4.7 下 get_theme_* 单参查找不解析变体，variation 仅作兜底）
# ------------------------------------------------------------
static func style_title(l: Label, size := 26) -> void:
	l.add_theme_font_override("font", make_font(true))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c("accent_hi", C_GOLD_HI))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 4)


static func style_subtitle(l: Label, size := 19) -> void:
	l.add_theme_font_override("font", make_font(true))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c("accent", C_GOLD))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_constant_override("shadow_outline_size", 3)


static func style_dim(l: Label, size := 13) -> void:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c("text_dim", C_TEXT_DIM))


# 押注档位切换器：卡店 / 卡组页用来决定卡面描述按哪一档算真数字。
# 当前档高亮成金；点别的档会回调 on_pick(bet)，调用方通常重绘整页。
static func make_bet_picker(current: int, on_pick: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_END

	var cap := Label.new()
	cap.text = "描述按"
	cap.add_theme_font_size_override("font_size", 13)
	cap.add_theme_color_override("font_color", C_TEXT_DIM)
	row.add_child(cap)

	for b in [1, 2, 3]:
		var on: bool = int(current) == int(b)
		var btn := Button.new()
		btn.text = "押 %d" % int(b)
		btn.custom_minimum_size = Vector2(66, 32)
		btn.add_theme_font_size_override("font_size", 14)
		btn.add_theme_color_override("font_color", Color("#FFE9AE") if on else C_TEXT_DIM)
		btn.add_theme_color_override("font_hover_color", Color("#FFE9AE"))
		btn.add_theme_color_override("font_pressed_color", Color("#FFE9AE"))
		btn.add_theme_stylebox_override("normal", make_box(
			Color("#4A3A18") if on else Color(0.055, 0.095, 0.075),
			C_GOLD if on else C_PANEL_EDGE, 8, 2 if on else 1))
		btn.add_theme_stylebox_override("hover", make_box(Color("#58451D"), C_GOLD, 8, 2))
		btn.add_theme_stylebox_override("pressed", make_box(Color("#6B5520"), C_GOLD, 8, 2))
		btn.tooltip_text = "卡面描述里随押注变化的数字，按押 %d 算" % int(b)
		btn.pressed.connect(on_pick.bind(int(b)))
		row.add_child(btn)

	return row


static func archetype_color(tags: Array) -> Color:
	if tags.has("压"):
		return c("tag_press", Color("#F04E45"))
	if tags.has("守"):
		return c("tag_guard", Color("#3D94F0"))
	if tags.has("穷"):
		return c("tag_poor", Color("#AC66F5"))
	if tags.has("快"):
		return c("tag_tempo", Color("#32D486"))
	return c("accent", C_GOLD)


static func kind_color(kind: String) -> Color:
	return KIND_COLORS.get(kind, C_GOLD)


# ------------------------------------------------------------
#  手柄 / 键盘：进入场景或弹出面板时，把焦点交给第一个可交互控件
# ------------------------------------------------------------
# 没有这条的话，手柄在「没有任何控件聚焦」的界面上按方向键什么都不做 ——
# 玩家的感受是「这个界面手柄没反应」，而不是「需要先按一下某个键」。
static func find_first_focusable(node: Node) -> Control:
	if node == null or not is_instance_valid(node):
		return null
	if node is Control:
		var c := node as Control
		var usable := c.focus_mode != Control.FOCUS_NONE and c.is_visible_in_tree()
		if c is BaseButton:
			usable = usable and not (c as BaseButton).disabled
		if usable:
			return c
	for kid in node.get_children():
		var found := find_first_focusable(kid)
		if found != null:
			return found
	return null


# 延迟到这一帧末再找：场景 _ready 里一行调完就行，那时 UI 还没建完也没关系。
static func focus_first(node: Node) -> void:
	( func() -> void:
		if node == null or not is_instance_valid(node):
			return
		var target := find_first_focusable(node)
		if target != null:
			target.grab_focus()
	).call_deferred()
