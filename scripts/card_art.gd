extends Control

# ============================================================
#  卡面皇家黑金装帧 + 256×256 塔罗级立体纹章插画
#
#  设计目标：干净、鲜艳、厚重、高辨识度，零泥灰感：
#    ① FRAME：双层鎏金内嵌细框 + 下半区纯净黑曜石文字铭牌舱 + 菱形星芒分割饰线
#    ② EMBLEM：256×256 超清多层 SVG 塔罗纹章（实心暗色盾盘 + 黄金太阳环 + 立体金属/宝石主视觉）
# ============================================================

const GameData = preload("res://scripts/game_data.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")

const BAND := 1
const MOTIF := 2
const MARK := 4
const FRAME := 8
const EMBLEM := 16
const ALL := BAND | MOTIF | MARK | FRAME | EMBLEM

static var _glyph_font: Font
static var _emblem_cache := {}

const BAND_RATIO := 0.165

var card_id := ""
var tint := UiTheme.C_GOLD
var tier := 0
var lv := 1
var glyph := ""
var sc := 1.0
var radius := 16
var flags := FRAME | EMBLEM


func setup(card, scale := 1.0, corner := 16, style_flags := FRAME | EMBLEM) -> void:
	card_id = GameData.card_id(card)
	tint = UiTheme.archetype_color(GameData.card_tags(card))
	if card_id == "ace":
		tint = UiTheme.C_GOLD
	tier = GameData.card_tier(card)
	lv = GameData.card_lv(card)
	glyph = "ace" if card_id == "ace" else ""
	if glyph == "":
		for t in ["压", "守", "穷", "快"]:
			if GameData.card_tags(card).has(t):
				glyph = t
				break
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
	if (flags & EMBLEM) != 0:
		_draw_emblem(w, h)
	if (flags & FRAME) != 0:
		_draw_frame(w, h)
	if (flags & BAND) != 0:
		_draw_band(w, h, bh)
	if (flags & MOTIF) != 0:
		_draw_motif(w, bh)
	if (flags & MARK) != 0:
		_draw_mark(w, h, bh)


# ------------------------------------------------------------
#  ① 黑曜石文字舱 + 皇家双层鎏金内框
# ------------------------------------------------------------
func _draw_frame(w: float, h: float) -> void:
	var pad := maxf(4.0, 5.5 * sc)
	var inner_r := maxi(4, radius - int(round(pad * 0.55)))

	# 下半区黑曜石阅读底舱（干净深冷黑，彻底保护白色效果与词条文字）
	var text_top := h * 0.56
	var text_box := StyleBoxFlat.new()
	text_box.bg_color = Color(0.025, 0.032, 0.04, 0.90)
	text_box.corner_radius_top_left = 0
	text_box.corner_radius_top_right = 0
	text_box.corner_radius_bottom_left = inner_r
	text_box.corner_radius_bottom_right = inner_r
	text_box.corner_detail = 16
	text_box.anti_aliasing = true
	draw_style_box(text_box, Rect2(pad, text_top, w - pad * 2.0, h - pad - text_top))

	# 黄金横线上方（卡名区）的柔和过渡暗影羽毛边，衬托横线上的卡名（24 步丝滑无条纹）
	var feather := 28.0 * sc
	var steps := 24
	var step_h := feather / float(steps)
	for i in steps:
		var t := float(i + 1) / float(steps)
		var fy := text_top - feather * (1.0 - float(i) / float(steps))
		draw_rect(Rect2(pad, fy, w - pad * 2.0, step_h + 0.6), Color(0.025, 0.032, 0.04, t * t * 0.78))

	# 黄金分割饰线 + 中心菱形星扣
	var gold_hi := UiTheme.C_GOLD_HI
	var line_a := 0.50 if lv <= 1 else (0.72 if lv == 2 else 0.92)
	var lw := maxf(1.0, 1.2 * sc)
	draw_line(
		Vector2(pad + 6.0 * sc, text_top),
		Vector2(w - pad - 6.0 * sc, text_top),
		Color(gold_hi.r, gold_hi.g, gold_hi.b, line_a * 0.65),
		lw
	)
	var d_sz := 3.6 * sc
	var cx := w * 0.5
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx, text_top - d_sz),
		Vector2(cx + d_sz * 1.3, text_top),
		Vector2(cx, text_top + d_sz),
		Vector2(cx - d_sz * 1.3, text_top),
	]), Color(gold_hi.r, gold_hi.g, gold_hi.b, line_a))

	# 鎏金内嵌外框
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0)
	box.border_color = Color(gold_hi.r, gold_hi.g, gold_hi.b, 0.36 if lv <= 1 else (0.58 if lv == 2 else 0.85))
	box.set_border_width_all(maxi(1, int(round(sc))))
	box.set_corner_radius_all(inner_r)
	draw_style_box(box, Rect2(pad, pad, w - pad * 2.0, h - pad * 2.0))


# ------------------------------------------------------------
#  ② 256×256 超清塔罗纹章插画（实心宝石盾盘 + 立体金属主视觉）
# ------------------------------------------------------------
func _emblem_svg(key: String) -> String:
	var defs := """<defs>
    <linearGradient id="goldM" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#FFF2C2"/>
      <stop offset="45%" stop-color="#E5BA62"/>
      <stop offset="100%" stop-color="#7D561E"/>
    </linearGradient>
    <linearGradient id="goldV" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#FFF5CF"/>
      <stop offset="55%" stop-color="#D9A84E"/>
      <stop offset="100%" stop-color="#6E4916"/>
    </linearGradient>
    <linearGradient id="crimsonG" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#FF6259"/>
      <stop offset="55%" stop-color="#C92228"/>
      <stop offset="100%" stop-color="#52080E"/>
    </linearGradient>
    <linearGradient id="cobaltG" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#70B8FF"/>
      <stop offset="55%" stop-color="#1E66B8"/>
      <stop offset="100%" stop-color="#092042"/>
    </linearGradient>
    <linearGradient id="violetG" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#D18CFF"/>
      <stop offset="55%" stop-color="#7528B8"/>
      <stop offset="100%" stop-color="#280947"/>
    </linearGradient>
    <linearGradient id="emeraldG" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#5CF2A8"/>
      <stop offset="55%" stop-color="#14965C"/>
      <stop offset="100%" stop-color="#063620"/>
    </linearGradient>
    <radialGradient id="medallionBg" cx="50%" cy="42%" r="55%">
      <stop offset="0%" stop-color="#1A242E" stop-opacity="0.92"/>
      <stop offset="100%" stop-color="#07090D" stop-opacity="0.96"/>
    </radialGradient>
  </defs>"""
	var inner := ""
	if key == "压":
		inner = """
  <polygon points="128,12 146,52 188,36 176,78 220,88 188,120 220,154 176,164 188,206 146,190 128,230 110,190 68,206 80,164 36,154 68,120 36,88 80,78 68,36 110,52" fill="url(#goldM)" opacity="0.24"/>
  <circle cx="128" cy="122" r="82" fill="url(#medallionBg)" stroke="url(#goldM)" stroke-width="3.2"/>
  <circle cx="128" cy="122" r="73" fill="none" stroke="#FF5E54" stroke-opacity="0.55" stroke-width="1.6" stroke-dasharray="6 5"/>
  <!-- 三层皇家红金立体筹码 -->
  <ellipse cx="128" cy="166" rx="54" ry="20" fill="#4A0A10" stroke="url(#goldM)" stroke-width="3"/>
  <ellipse cx="128" cy="150" rx="54" ry="20" fill="#7D141C" stroke="url(#goldM)" stroke-width="3"/>
  <ellipse cx="128" cy="134" rx="54" ry="20" fill="url(#crimsonG)" stroke="url(#goldM)" stroke-width="3.2"/>
  <ellipse cx="128" cy="134" rx="38" ry="12.5" fill="none" stroke="#FFF2C2" stroke-opacity="0.65" stroke-width="1.6" stroke-dasharray="8 6"/>
  <!-- 悬浮立体亮白骨骰 -->
  <g transform="translate(128, 86) rotate(-14)">
    <rect x="-28" y="-28" width="56" height="56" rx="11" fill="#FAF5E8" stroke="url(#goldM)" stroke-width="3.4"/>
    <rect x="-22" y="-22" width="44" height="44" rx="7" fill="none" stroke="#E5BA62" stroke-opacity="0.45" stroke-width="1.4"/>
    <circle cx="-12" cy="-12" r="5.2" fill="#C91E24"/>
    <circle cx="0" cy="0" r="5.8" fill="#C91E24"/>
    <circle cx="12" cy="12" r="5.2" fill="#C91E24"/>
  </g>"""
	elif key == "守":
		inner = """
  <circle cx="128" cy="122" r="84" fill="url(#medallionBg)" stroke="url(#goldM)" stroke-width="3.2"/>
  <circle cx="128" cy="122" r="74" fill="none" stroke="#5CAEFF" stroke-opacity="0.55" stroke-width="1.8"/>
  <!-- 皇家立体鸢盾 -->
  <path d="M68,54 L188,54 L188,120 Q188,176 128,202 Q68,176 68,120 Z" fill="url(#cobaltG)" stroke="url(#goldM)" stroke-width="4"/>
  <path d="M82,68 L174,68 L174,118 Q174,162 128,184 Q82,162 82,118 Z" fill="#0B2240" fill-opacity="0.55" stroke="#9ED0FF" stroke-opacity="0.7" stroke-width="2"/>
  <!-- 黄金十字与中心切割蓝宝石 -->
  <rect x="122" y="68" width="12" height="114" rx="3" fill="url(#goldV)"/>
  <rect x="82" y="112" width="92" height="12" rx="3" fill="url(#goldM)"/>
  <polygon points="128,96 146,118 128,140 110,118" fill="#70C4FF" stroke="#FFF4CC" stroke-width="2.4"/>"""
	elif key == "穷":
		inner = """
  <circle cx="128" cy="122" r="84" fill="url(#medallionBg)" stroke="url(#goldM)" stroke-width="3.2"/>
  <circle cx="128" cy="122" r="73" fill="none" stroke="#C47DFF" stroke-opacity="0.5" stroke-width="1.6" stroke-dasharray="6 5"/>
  <!-- 黄金契约天平 -->
  <polygon points="116,188 140,188 132,54 124,54" fill="url(#goldV)"/>
  <rect x="98" y="184" width="60" height="10" rx="4" fill="url(#goldM)"/>
  <line x1="58" y1="88" x2="198" y2="72" stroke="url(#goldM)" stroke-width="5" stroke-linecap="round"/>
  <line x1="62" y1="88" x2="48" y2="136" stroke="#D18CFF" stroke-width="2.2"/>
  <line x1="62" y1="88" x2="76" y2="136" stroke="#D18CFF" stroke-width="2.2"/>
  <line x1="194" y1="72" x2="180" y2="120" stroke="#D18CFF" stroke-width="2.2"/>
  <line x1="194" y1="72" x2="208" y2="120" stroke="#D18CFF" stroke-width="2.2"/>
  <!-- 鲜红切割血钻 vs 黄金砝码 -->
  <polygon points="62,116 80,140 62,166 44,140" fill="url(#crimsonG)" stroke="#FFF2C2" stroke-width="2.4"/>
  <circle cx="194" cy="128" r="16" fill="url(#goldM)" stroke="#FFF5CF" stroke-width="2"/>"""
	elif key == "快":
		inner = """
  <circle cx="128" cy="122" r="84" fill="url(#medallionBg)" stroke="url(#goldM)" stroke-width="3.2"/>
  <circle cx="128" cy="122" r="72" fill="none" stroke="#3CE695" stroke-opacity="0.55" stroke-width="2" stroke-dasharray="10 6"/>
  <!-- 翡翠罗盘底心 -->
  <circle cx="128" cy="122" r="52" fill="url(#emeraldG)" opacity="0.85" stroke="url(#goldM)" stroke-width="2.4"/>
  <!-- 三重鎏金疾风闪电翼 -->
  <polygon points="74,84 106,122 74,160 90,160 122,122 90,84" fill="url(#goldV)"/>
  <polygon points="108,76 144,122 108,168 126,168 162,122 126,76" fill="url(#goldM)"/>
  <polygon points="146,84 178,122 146,160 162,160 194,122 162,84" fill="#FFF4C8"/>"""
	else:
		inner = """
  <polygon points="128,10 148,62 202,38 178,92 230,112 178,132 202,186 148,162 128,214 108,162 54,186 78,132 26,112 78,92 54,38 108,62" fill="url(#goldM)" opacity="0.4"/>
  <circle cx="128" cy="122" r="82" fill="url(#medallionBg)" stroke="url(#goldM)" stroke-width="3.6"/>
  <polygon points="128,54 174,122 128,190 82,122" fill="url(#goldV)" stroke="#FFF6D6" stroke-width="2.8"/>
  <polygon points="128,78 154,122 128,166 102,122" fill="#141008"/>"""
	return '<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">' + defs + inner + '</svg>'


func _emblem_texture(key: String) -> ImageTexture:
	if _emblem_cache.has(key):
		return _emblem_cache[key]
	var img := Image.new()
	if img.load_svg_from_string(_emblem_svg(key), 1.5) != OK:
		return null
	var tex := ImageTexture.create_from_image(img)
	_emblem_cache[key] = tex
	return tex


func _draw_emblem(w: float, h: float) -> void:
	var tex := _emblem_texture(glyph)
	if tex == null:
		return
	var dim := minf(w, h) * 0.50
	if dim < 16.0:
		return
	var cx := w * 0.5
	var cy := h * 0.275
	draw_texture_rect(tex, Rect2(cx - dim * 0.5, cy - dim * 0.5, dim, dim), false, Color.WHITE)


# ---- 保留旧标志位兼容 ----
func _draw_band(w: float, _h: float, bh: float) -> void:
	var col: Color = GameData.TIER_COLORS[tier]
	var box := StyleBoxFlat.new()
	box.bg_color = Color(col.r, col.g, col.b, 0.38)
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	draw_style_box(box, Rect2(0.0, 0.0, w, bh))


func _draw_motif(_w: float, _bh: float) -> void:
	pass


func _draw_mark(_w: float, _h: float, _bh: float) -> void:
	pass
