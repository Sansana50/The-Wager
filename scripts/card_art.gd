extends Control

# ============================================================
#  卡面装饰层（零图片资源，全部 draw_ 现画）
#
#  解决「卡面 60% 是空白、一眼认不出是哪张牌」：
#    ① 顶部稀有度色带   小注/中注/重注 三种色 —— 一眼看出这张牌值多少钱
#    ② 流派纹样        压=骰子点 / 守=盾 / 穷=血滴 / 快=三支箭
#    ③ 等级水印        大号罗马数字，8% 不透明度，把中间那块留白变成「留白」
#
#  这一层压在卡图与镭射之上、文字之下（CardView.make_card 里插在文字层之前），
#  所以文字永远清楚，装饰只做背景。
#
#  三个开关独立：用位标志，方便预览页一格一格加效果。
# ============================================================

const GameData = preload("res://scripts/game_data.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")

const BAND := 1
const MOTIF := 2
const MARK := 4
const ALL := BAND | MOTIF | MARK

## 水印用的字（流派）：只建一次，卡面会频繁重画
static var _glyph_font: Font

## 色带占卡面高度的比例
const BAND_RATIO := 0.165

var tint := UiTheme.C_GOLD
var tier := 0
var lv := 1
var glyph := ""
var sc := 1.0
var radius := 16
var flags := ALL


func setup(card, scale := 1.0, corner := 16, style_flags := ALL) -> void:
	tint = UiTheme.archetype_color(GameData.card_tags(card))
	tier = GameData.card_tier(card)
	lv = GameData.card_lv(card)
	for t in ["压", "守", "穷", "快"]:
		if GameData.card_tags(card).has(t):
			glyph = t
	sc = scale
	radius = corner
	flags = style_flags
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 12.0 or h < 16.0:
		return
	var bh := roundf(h * BAND_RATIO)
	if (flags & BAND) != 0:
		_draw_band(w, h, bh)
	if (flags & MOTIF) != 0:
		_draw_motif(w, bh)
	if (flags & MARK) != 0:
		_draw_mark(w, h, bh)


# ------------------------------------------------------------
#  ① 稀有度色带
# ------------------------------------------------------------
func _draw_band(w: float, h: float, bh: float) -> void:
	var col: Color = GameData.TIER_COLORS[tier]

	# 先压一层暗底：卡图本身自带流派色，不压暗的话档位色会被吃掉
	var dark := StyleBoxFlat.new()
	dark.bg_color = Color(0.02, 0.03, 0.03, 0.34)
	dark.corner_radius_top_left = radius
	dark.corner_radius_top_right = radius
	draw_style_box(dark, Rect2(0.0, 0.0, w, bh))

	var box := StyleBoxFlat.new()
	box.bg_color = Color(col.r, col.g, col.b, 0.55)
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_left = 0
	box.corner_radius_bottom_right = 0
	draw_style_box(box, Rect2(0.0, 0.0, w, bh))

	# 下沿一条亮线：把「带子」和卡面切开，不然色带像渐变的一部分
	var lw := maxf(1.0, sc * 1.3)
	draw_line(
		Vector2(radius * 0.5, bh - lw * 0.5),
		Vector2(w - radius * 0.5, bh - lw * 0.5),
		Color(col.lightened(0.25), 0.75), lw
	)


# ------------------------------------------------------------
#  ② 流派纹样（画在色带中间）
# ------------------------------------------------------------
func _draw_motif(w: float, bh: float) -> void:
	var c := Vector2(w * 0.5, bh * 0.5)
	var col: Color = GameData.TIER_COLORS[tier]
	var mcol := Color(col.lightened(0.42), 0.92)
	var s := bh * 0.30
	if tint == UiTheme.archetype_color(["压"]):
		# 压：三颗骰子点，斜着一排
		for i in 3:
			var p := c + Vector2((i - 1) * s * 1.05, (i - 1) * s * 0.55)
			draw_circle(p, s * 0.34, mcol)
	elif tint == UiTheme.archetype_color(["守"]):
		# 守：盾形（上平下尖）
		var pts := PackedVector2Array([
			c + Vector2(-s, -s * 0.95), c + Vector2(s, -s * 0.95),
			c + Vector2(s, s * 0.10), c + Vector2(0.0, s * 1.05),
			c + Vector2(-s, s * 0.10),
		])
		draw_colored_polygon(pts, mcol)
		pts.append(pts[0])
		draw_polyline(pts, Color(col.lightened(0.75), 0.9), maxf(1.0, sc * 1.2), true)
	elif tint == UiTheme.archetype_color(["穷"]):
		# 穷：血滴（下圆上尖）
		draw_circle(c + Vector2(0.0, s * 0.34), s * 0.62, mcol)
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(0.0, -s * 1.15), c + Vector2(-s * 0.50, s * 0.30),
			c + Vector2(s * 0.50, s * 0.30),
		]), mcol)
	elif tint == UiTheme.archetype_color(["快"]):
		# 快：三支箭头（›››）
		var lw := maxf(1.4, sc * 1.9)
		for i in 3:
			var x := c.x + (i - 1) * s * 1.15
			draw_polyline(PackedVector2Array([
				Vector2(x - s * 0.45, c.y - s * 0.78),
				Vector2(x + s * 0.30, c.y),
				Vector2(x - s * 0.45, c.y + s * 0.78),
			]), mcol, lw, true)


# ------------------------------------------------------------
#  ③ 等级水印（大号罗马数字，很淡）
# ------------------------------------------------------------
func _draw_mark(w: float, h: float, bh: float) -> void:
	# 用流派字（压/守/穷/快）而不是罗马数字：
	# Lv1 的数字只有一个「I」，看起来就是凭空一道竖线；
	# 流派字不管几级都成立，而且顺手再强化一次「这张牌属于哪一路」。
	if glyph == "":
		return
	if _glyph_font == null:
		_glyph_font = UiTheme.make_font()
	var fs := int(round(h * 0.66))
	var tw := _glyph_font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	# 基线落在卡面中段：上面是纹样带，下面是卡名与描述
	var baseline := bh + (h - bh) * 0.66
	draw_string(_glyph_font, Vector2((w - tw) * 0.5, baseline), glyph,
		HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(tint.r, tint.g, tint.b, 0.10))
