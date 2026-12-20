extends RefCounted

# ============================================================
#  卡牌 / 天赋 / 小牌 的控件工厂 + 自定义 tooltip
#
#  从 main.gd 抽出来的纯展示层：不知道 run 状态，只画东西。
#  main 传进来一个 host（用来挂 tooltip），再把点击回调交进来。
# ============================================================

const GameData = preload("res://scripts/game_data.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const FoilDriver = preload("res://scripts/card_foil_driver.gd")
const Profile = preload("res://scripts/profile.gd")
const TouchHelper = preload("res://scripts/touch_helper.gd")
const SwitchCompat = preload("res://scripts/switch_compat.gd")

## 原型开关：true 时卡面改成镭射 shader（不再烘贴图）。
## 默认 false —— 没验证好之前，游戏里走的一直是烘贴图那条路。
# 3D 卡用：烘图时不要圆角。3D 卡的轮廓由几何体（圆角矩形网格）给出，
# 贴图再带一圈圆角就会和几何边缘差 1–2px，角上叠出亮边。
static var square_corners := false
# 只读 StyleBoxFlat 静态缓存：避免每张卡/每次刷新重复 new()，仅缓存创建后不再修改的样式
static var _card_border_cache: Dictionary = {}
static var _aug_cabin_cache: Dictionary = {}
static var _aug_badge_cache: Dictionary = {}
static var _card_back_inner_cache: Dictionary = {}
static var _card_back_frame_cache: Dictionary = {}

var host: Control
var tooltip: PanelContainer
var tooltip_label: Label


func _init(host_control: Control) -> void:
	host = host_control


# ------------------------------------------------------------
#  tooltip（不用 Godot 内置的，因为内置的会缺中文字体）
# ------------------------------------------------------------
func build_tooltip() -> void:
	tooltip = PanelContainer.new()
	tooltip.visible = false
	tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip.z_index = 50

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.06, 0.05, 0.97)
	style.border_color = UiTheme.C_GOLD_DIM
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(10)
	tooltip.add_theme_stylebox_override("panel", style)
	host.add_child(tooltip)

	tooltip_label = Label.new()
	tooltip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tooltip_label.custom_minimum_size = Vector2(210, 0)
	tooltip_label.add_theme_font_size_override("font_size", 14)
	tooltip_label.add_theme_color_override("font_color", UiTheme.C_TEXT)
	tooltip.add_child(tooltip_label)


func show_tooltip(text: String) -> void:
	if tooltip == null:
		return
	tooltip_label.text = text
	tooltip.visible = true
	tooltip.reset_size()
	var pos := host.get_global_mouse_position() + Vector2(18, 14)
	var sz := tooltip.size
	pos.x = clampf(pos.x, 8.0, host.size.x - sz.x - 8.0)
	pos.y = clampf(pos.y, 8.0, host.size.y - sz.y - 8.0)
	tooltip.global_position = pos


func hide_tooltip() -> void:
	if tooltip != null:
		tooltip.visible = false


# ------------------------------------------------------------
#  大卡（手牌 / 卡店 / 战利品 / 卡组 都用这一个）
#
#  卡图铺满整张卡，文字叠在上面 —— 和宝可梦那类 TCG 一个思路：
#  下面这层东西只是「内容」，卡图可以是任意画面，不受框的限制。
#
#    左上角   罗马数字等级          右上角  档位（小注/中注/重注）
#         （整张卡面 = 卡图，文字压在卡图上）
#    中下偏左 卡名
#    换行     效果描述
#    最下面   词条 · 名字 + 一行效果
#
#  名字/描述/词条三条给固定高度，所以一整排手牌的名字排在同一条线上。
# ------------------------------------------------------------
const FOIL_2D = preload("res://shaders/card_foil_2d.gdshader")
const FoilStyles = preload("res://scripts/foil_styles.gd")
const CardArt = preload("res://scripts/card_art.gd")
const Settings = preload("res://scripts/settings.gd")
# 卡面镭射强度（设置里的 关/低/中/高 会写这里：0 / 0.30 / 0.55 / 0.85）
static var foil_amount := -1.0            # <0 = 跟随 FoilStyles 的 strength / Settings 开关
static var force_style := -1              # >=0 时所有卡强制该样式（工坊预览）；<0 时按卡自己的属性

## 卡面装饰（暗金内框 + 中心高精度 SVG 蚀刻纹章）。
static var art_style := CardArt.FRAME | CardArt.EMBLEM

const CARD_W := 200                      # 基准宽度，其余尺寸都由它推出来
const CARD_RATIO := 734.0 / 1024.0       # TCG 标准竖版比例
const CARD_H := 279                      # = round(200 / 0.7168)
const CARD_PAD := 10
const DESC_H := 58                       # 13px × 3 行
const AFFIX_H := 54                      # 标题 1 行 + 效果 2 行

# 每个流派的卡图占位渐变按需生成一次并跨场景全局缓存。
static var _art_cache: Dictionary = {}


# 卡图占位：圆角矩形 + 上下渐变，整张卡就是一张「图」。
#
# 为什么是逐像素生成而不是用 GradientTexture2D：
# 渐变纹理是方的，贴上去四个角会露在圆角边框外面 —— 就是「边框是圆的、卡是方的」。
# 这里把圆角的 alpha 直接烘进图片，卡面本身就是圆的。
func _corner_px(sc: float) -> int:
	if square_corners:
		return 0
	var cs := str(UiTheme.v("card_style", "salon"))
	if cs == "ukiyo":
		return maxi(3, int(round(6 * sc)))
	if cs == "genshin":
		return maxi(2, int(round(3 * sc)))
	return int(round(16 * sc))


func _art_texture(tint: Color, w: int, h: int, radius: int) -> ImageTexture:
	# 渐变底图按低分辨率生成再双线性拉伸，像素数降为 ~1/12，大幅加速建卡与切场
	var tw := mini(w, 64)
	var th := mini(h, 90)
	var tr := maxi(1, int(round(float(radius) * float(tw) / maxf(float(w), 1.0))))
	var key := "%s|%d|%d|%d" % [tint.to_html(), tw, th, tr]
	if _art_cache.has(key):
		return _art_cache[key]

	# 高纯度宝石渐变（避免简单乘小数变泥灰：顶部鲜亮饱和、中段色相深邃、底部沉入冷黑曜石）
	var top_c := Color(
		clampf(pow(tint.r, 0.85) * 0.68, 0.0, 1.0),
		clampf(pow(tint.g, 0.92) * 0.64, 0.0, 1.0),
		clampf(pow(tint.b, 0.88) * 0.68, 0.0, 1.0),
		1.0
	)
	var mid_c := Color(
		clampf(pow(tint.r, 1.05) * 0.34, 0.0, 1.0),
		clampf(pow(tint.g, 1.12) * 0.30, 0.0, 1.0),
		clampf(pow(tint.b, 1.02) * 0.36 + 0.015, 0.0, 1.0),
		1.0
	)
	var bot_c := Color(0.028, 0.035, 0.042, 1.0)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	g.colors = PackedColorArray([top_c, mid_c, bot_c])

	var img := Image.create(tw, th, false, Image.FORMAT_RGBA8)
	var spot_c := Vector2(tw * 0.5, th * 0.34)
	var spot_r := float(min(tw, th)) * 0.58
	for y in th:
		var base_row := g.sample(float(y) / float(maxi(1, th - 1)))
		for x in tw:
			var d := spot_c.distance_to(Vector2(x, y)) / maxf(spot_r, 1.0)
			var glow := clampf(1.0 - d * d, 0.0, 1.0) * 0.22
			var px := Color(
				clampf(base_row.r + tint.r * glow, 0.0, 1.0),
				clampf(base_row.g + tint.g * glow, 0.0, 1.0),
				clampf(base_row.b + tint.b * glow, 0.0, 1.0),
				1.0
			)
			img.set_pixel(x, y, px)

	# 只处理四个角，其余像素不动
	var r := mini(tr, mini(tw, th) / 2)
	var corners := [
		Vector2i(0, 0), Vector2i(tw - r, 0),
		Vector2i(0, th - r), Vector2i(tw - r, th - r),
	]
	var centers := [
		Vector2(r - 0.5, r - 0.5), Vector2(tw - r - 0.5, r - 0.5),
		Vector2(r - 0.5, th - r - 0.5), Vector2(tw - r - 0.5, th - r - 0.5),
	]
	for ci in corners.size():
		var origin: Vector2i = corners[ci]
		var center: Vector2 = centers[ci]
		for dy in r:
			for dx in r:
				var px := Vector2(origin.x + dx + 0.5, origin.y + dy + 0.5)
				var d := center.distance_to(px) - float(r)
				if d <= -1.0:
					continue
				var a := clampf(0.5 - d, 0.0, 1.0)   # 1px 抗锯齿
				var c := img.get_pixel(origin.x + dx, origin.y + dy)
				c.a = a
				img.set_pixel(origin.x + dx, origin.y + dy, c)

	var tex := ImageTexture.create_from_image(img)
	_art_cache[key] = tex
	return tex


var _measure_cache: Dictionary = {}
var _measure_font_cache: Font = null


# 卡面描述不带句尾「。」：中文没有标点禁则，Label 换行时经常把句号单独甩到
# 下一行，变成一个悬空的墨点（当铺尺寸 11/108 张、卡店与手牌各 9/108 张会这样）。
# 卡牌游戏本来也不在描述末尾加点；GameData 里的原文不动（图鉴/日志照旧带句号）。
static func face_desc(text: String) -> String:
	if text.ends_with("。"):
		return text.substr(0, text.length() - 1)
	return text


# desc 区能塞下的最大字号。短文本直接返回原字号（大多数卡走这条快路）。
func _fit_font_size(text: String, size: int, width: float, height: float) -> int:
	if text.length() <= 22 or width <= 4.0:
		return size
	var key := "%d|%.0f|%.0f|%s" % [size, width, height, text]
	if _measure_cache.has(key):
		return int(_measure_cache[key])
	var f := _measure_font()
	var line_h := float(size) * 1.4
	var room := maxi(1, int(floor(height / line_h)))
	var s := size
	while s > 7:
		var rows := 1
		var w := 0.0
		for ch in text:
			if ch == "\n":
				rows += 1
				w = 0.0
				continue
			var cw := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
			if w + cw > width and w > 0.0:
				rows += 1
				w = cw
			else:
				w += cw
		if rows <= room:
			_measure_cache[key] = s
			return s
		s -= 1
	_measure_cache[key] = 7
	return 7


func _measure_font() -> Font:
	if _measure_font_cache == null:
		_measure_font_cache = UiTheme.make_font()
	return _measure_font_cache


static var _font_reg: Font
static var _font_bold: Font


static func _get_font(bold: bool) -> Font:
	if bold:
		if _font_bold == null:
			_font_bold = UiTheme.make_font(true)
		return _font_bold
	if _font_reg == null:
		_font_reg = UiTheme.make_font(false)
	return _font_reg


# 压在卡图上的字：加一圈黑影，否则遇到亮色卡图就看不清了
func _stack_label(text: String, font_size: int, color: Color, bold := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _get_font(bold))
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


# 镭射卡面：ColorRect + 每张卡一份 ShaderMaterial（共享一份的话，
# 光向是全卡统一的，看起来像贴纸而不是「各自反光」）。
#
# 材质不能共享还有第二个原因：驱动会往材质里写 light / strength，
# 共享就是后建的卡把前面的覆盖掉。
func make_card(card, on_click: Callable, on_hover: Callable = Callable(), sc := 1.0, desc_override := "") -> Control:
	var tier := GameData.card_tier(card)
	var lv := GameData.card_lv(card)
	# 卡面底色按流派鲜艳色（压红 / 守蓝 / 穷紫 / 快绿），高饱和宝石渐变；
	# 等级由左上角罗马数字高光色与暗金内框区分。
	var accent_hi := UiTheme.c("accent_hi", UiTheme.C_GOLD_HI)
	var accent := UiTheme.c("accent", UiTheme.C_GOLD)
	var tint := UiTheme.archetype_color(GameData.card_tags(card))
	# 彩蛋「底牌」：金卡 + 金框 + 永远带猫眼镭射
	var is_ace := GameData.card_id(card) == "ace"
	if is_ace:
		tint = accent
	var affix_id := GameData.card_affix(card)

	var w := int(round(CARD_W * sc))
	var h := int(round(float(w) / CARD_RATIO))
	# 亚线性字号曲线：小卡保底不挤，大卡（如 1.4~1.65）字号克制精炼，突出卡面面积感与留白质感
	var f_sc := sc if sc < 0.72 else pow(sc, 0.62)
	var pad := maxi(4, int(round(float(CARD_PAD) * pow(sc, 0.78))))
	var inner_w := w - pad * 2
	var f_lv := maxi(10, int(round(20.0 * f_sc)))
	var f_tier := maxi(8, int(round(11.0 * f_sc)))
	var f_name := maxi(10, int(round(19.0 * f_sc)))
	var f_desc := maxi(7, int(round(13.0 * f_sc)))
	var f_affix := maxi(7, int(round(12.0 * f_sc)))

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(w, h)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# 水平方向也必须锁住：默认 FILL 会让卡片被同一个 VBox 里更宽的兄弟
	# （比如按钮行）横向拉长，比例就毁了，变成了方卡。
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_PASS if TouchHelper.is_touch_active() else Control.MOUSE_FILTER_STOP

	var c_style := str(UiTheme.v("card_style", "salon"))
	var is_tarot := c_style == "astrolabe"
	var is_ukiyo := c_style == "ukiyo"
	var is_genshin := c_style == "genshin"
	var style := StyleBoxFlat.new()
	style.bg_color = UiTheme.c("card_bg", Color("#0B1411"))
	if is_ukiyo:
		style.border_color = Color("#140B09")
		style.set_border_width_all(maxi(3, int(round(4 * sc))))
	elif is_genshin:
		style.border_color = Color("#FFF0BD") if is_ace else Color("#E0B85C")
		style.set_border_width_all(maxi(2, int(round(3 * sc))))
	else:
		style.border_color = accent if is_ace else tint
		style.set_border_width_all(3 if is_ace else 2)
	var low_gpu := SwitchCompat.is_low_gpu()
	style.set_corner_radius_all(_corner_px(sc))
	style.corner_detail = 4 if low_gpu else 16
	style.anti_aliasing = not low_gpu
	style.anti_aliasing_size = 1.2
	style.set_content_margin_all(0)      # 内容铺满整张卡，不留在边框里
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 0 if low_gpu else int(round(6 * sc))
	style.shadow_offset = Vector2(0, 3)
	panel.add_theme_stylebox_override("panel", style)
	# 手牌抬起时要加深阴影，得能拿到这个 stylebox（它每张卡各自一份，可以安全改）
	panel.set_meta("card_style", style)

	# 唯一子节点：PanelContainer 会把它撑成整张卡的大小
	var body := Control.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(body)

	# ---- 层 1：卡图（铺满整张卡，四角已经烘成圆的）----
	var radius := _corner_px(sc)
	var tex := TextureRect.new()
	tex.texture = _art_texture(tint, w, h, radius)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_SCALE
	var art: Control = tex
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# PanelContainer 会把子节点内缩一个边框宽度，这里扩回去让卡图贴到卡片边缘
	art.offset_left = -2.0
	art.offset_top = -2.0
	art.offset_right = 2.0
	art.offset_bottom = 2.0

	# ---- 镭射参数计算（统一最高强度 0.8、最高光带密度 6.0、速度 0.3；图层在最顶层添加）----
	var inst_foil := GameData.card_foil(card)
	var inst_seed := GameData.card_foil_seed(card)
	var amt := foil_amount if foil_amount >= 0.0 else FoilStyles.param("strength", FoilStyles.MAX_STRENGTH)
	if amt < 0.0:
		amt = Settings.foil_amount()
	var foil_freq := FoilStyles.param("band_freq", FoilStyles.MAX_FREQ)
	var foil_speed := FoilStyles.param("band_speed", FoilStyles.FIXED_SPEED)
	if inst_foil > 0:
		var d := FoilStyles.derive(inst_seed, inst_foil)
		amt = float(d["strength"])
		foil_freq = float(d["freq"])
		foil_speed = float(d["speed"])
	if is_ace:
		amt = maxf(amt, FoilStyles.MAX_STRENGTH)   # 底牌默认带着最高强度镭射
		foil_freq = FoilStyles.MAX_FREQ
		foil_speed = FoilStyles.FIXED_SPEED
	if not (is_ace or inst_foil > 0 or force_style >= 0
			or FoilStyles.style_for(GameData.card_id(card)) > 0):
		amt = 0.0
	# 全局镭射总开关：关闭时所有卡面（含彩蛋与掉落闪卡）统一不显示镭射；
	# 工坊/截图显式传入 foil_amount >= 0 时除外。
	if (foil_amount < 0.0 and Settings.foil_amount() <= 0.001) or low_gpu:
		amt = 0.0

	# ---- 层 1.8：卡面装饰（星盘主题走塔罗勋章；和风主题走花札漆框纹样；沙龙主题走 CardArt）----
	if is_ukiyo:
		var hana := _HanafudaMedallion.new()
		hana.tint = accent if is_ace else tint
		hana.accent = accent
		hana.accent_hi = accent_hi
		hana.tags = GameData.card_tags(card)
		hana.is_ace = is_ace
		hana.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(hana)
		hana.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	elif is_genshin:
		var gmed := _GenshinMedallion.new()
		gmed.tint = tint
		gmed.accent = accent
		gmed.accent_hi = accent_hi
		gmed.tags = GameData.card_tags(card)
		gmed.is_ace = is_ace
		gmed.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(gmed)
		gmed.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	elif is_tarot:
		var med := _TarotMedallion.new()
		med.tint = tint
		med.accent = accent
		med.accent_hi = accent_hi
		med.tags = GameData.card_tags(card)
		med.is_ace = is_ace
		med.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(med)
		med.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	elif art_style > 0:
		var deco := CardArt.new()
		deco.setup(card, sc, radius, art_style)
		body.add_child(deco)
		deco.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# ---- 层 2：文字（严格对齐 0.56h 黄金分割线：线上卡名 / 线下效果 / 下细线下面「词条名」词条效果）----
	var split_y := roundf(float(h) * 0.56)

	# 2A) 上半区（0 ~ 0.56h）：顶部罗马等级 + 档位，底部紧贴黄金横线放居中加粗卡名
	var top_box := Control.new()
	top_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_box.position = Vector2(float(pad), float(pad))
	top_box.size = Vector2(float(inner_w), maxf(24.0, split_y - float(pad) - 5.0 * f_sc))
	body.add_child(top_box)

	var top_vb := VBoxContainer.new()
	top_vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top_vb.add_theme_constant_override("separation", 0)
	top_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_box.add_child(top_vb)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_vb.add_child(top)

	# 罗马数字按等级高光：Lv1 象牙白 / Lv2 冰蓝 / Lv3 亮金
	var lv_col := UiTheme.C_TEXT if lv <= 1 else (Color("#89C4F4") if lv == 2 else UiTheme.C_GOLD_HI)
	var lv_label := _stack_label(GameData.roman_level(lv), f_lv, lv_col, true)
	top.add_child(lv_label)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(top_spacer)

	# 档位文字用流派亮色，跟卡面配色呼应（和风花札右上角改为方印徽章）
	if is_ukiyo:
		var seal_box := PanelContainer.new()
		seal_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var s_sb := UiTheme.make_box(Color(tint.r, tint.g, tint.b, 0.22), tint, 2, 1)
		s_sb.content_margin_left = 4.0 * f_sc
		s_sb.content_margin_right = 4.0 * f_sc
		s_sb.content_margin_top = 1.0 * f_sc
		s_sb.content_margin_bottom = 1.0 * f_sc
		seal_box.add_theme_stylebox_override("panel", s_sb)
		var seal_lbl := _stack_label(GameData.TIER_NAMES[tier], f_tier, accent_hi)
		seal_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		seal_box.add_child(seal_lbl)
		top.add_child(seal_box)
	elif is_genshin:
		var gem_box := PanelContainer.new()
		gem_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var g_sb := UiTheme.make_box(Color("#122242"), Color("#E0B85C"), 6, 1)
		g_sb.content_margin_left = 5.0 * f_sc
		g_sb.content_margin_right = 5.0 * f_sc
		g_sb.content_margin_top = 1.0 * f_sc
		g_sb.content_margin_bottom = 1.0 * f_sc
		gem_box.add_theme_stylebox_override("panel", g_sb)
		var gem_lbl := _stack_label(GameData.TIER_NAMES[tier], f_tier, Color("#FFF0BD"))
		gem_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gem_box.add_child(gem_lbl)
		top.add_child(gem_box)
	else:
		var tier_label := _stack_label(GameData.TIER_NAMES[tier], f_tier, accent_hi if is_tarot else tint.lightened(0.28))
		tier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		top.add_child(tier_label)

	if not is_tarot and not is_ukiyo and not is_genshin:
		var art_gap := Control.new()
		art_gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		art_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_vb.add_child(art_gap)

		# 卡名：加粗居中，落于中间黄金横线上方
		var name_label := _stack_label(GameData.card_name(card), f_name, UiTheme.C_TEXT, true)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		name_label.custom_minimum_size = Vector2(float(inner_w), float(f_name + 4))
		top_vb.add_child(name_label)

	# 2B) 下半区（0.56h ~ 1.0h）：星盘/花札版先画细线 + 左对齐卡名 + 效果；沙龙版直接放效果
	var has_top_rule := is_tarot or is_ukiyo or is_genshin
	var bot_top := split_y + (4.0 if has_top_rule else 7.0) * f_sc
	var bot_h := maxf(24.0, float(h - pad) - bot_top)
	var bot_vb := VBoxContainer.new()
	bot_vb.position = Vector2(float(pad), bot_top)
	bot_vb.size = Vector2(float(inner_w), bot_h)
	bot_vb.add_theme_constant_override("separation", maxi(2, int(round((3.0 if has_top_rule else 5.0) * f_sc))))
	bot_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(bot_vb)

	if has_top_rule:
		var t_rule := ColorRect.new()
		t_rule.color = Color(tint.r, tint.g, tint.b, 0.55) if is_ukiyo else Color(accent.r, accent.g, accent.b, 0.55)
		t_rule.custom_minimum_size = Vector2(float(inner_w), maxf(1.0, roundf(sc * 0.9)))
		t_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bot_vb.add_child(t_rule)

		var t_name := _stack_label(GameData.card_name(card), maxi(10, f_name - 2), accent_hi if is_ukiyo else UiTheme.C_TEXT, true)
		t_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		t_name.clip_text = true
		bot_vb.add_child(t_name)

	var has_affix := affix_id != "" and GameData.affix_name(affix_id) != ""
	var desc_area_h := bot_h * (0.44 if (has_affix and has_top_rule) else (0.52 if has_affix else (0.72 if has_top_rule else 1.0)))
	var desc_text := face_desc(desc_override if desc_override != "" else GameData.card_desc(card))
	var f_desc_fit := _fit_font_size(desc_text, f_desc, float(inner_w), desc_area_h)
	var desc_label := _stack_label(desc_text, f_desc_fit, UiTheme.c("card_desc_text", Color(0.88, 0.87, 0.82)))
	desc_label.add_theme_constant_override("line_spacing", maxi(1, int(round(3.0 * f_sc))))
	desc_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	desc_label.clip_text = true
	desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	desc_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	desc_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_label.custom_minimum_size = Vector2(float(inner_w), 0)
	bot_vb.add_child(desc_label)

	if has_affix:
		var rule := ColorRect.new()
		rule.color = Color(accent.r, accent.g, accent.b, 0.35)
		rule.custom_minimum_size = Vector2(float(inner_w), maxf(1.0, roundf(sc * 0.85)))
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bot_vb.add_child(rule)

		var affix_rt := RichTextLabel.new()
		affix_rt.bbcode_enabled = true
		affix_rt.fit_content = true
		affix_rt.scroll_active = false
		affix_rt.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		affix_rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		affix_rt.custom_minimum_size = Vector2(float(inner_w), 0)
		affix_rt.add_theme_font_override("normal_font", _get_font(false))
		affix_rt.add_theme_font_size_override("normal_font_size", f_affix)
		affix_rt.add_theme_constant_override("line_separation", maxi(1, int(round(2.0 * f_sc))))
		affix_rt.text = "[color=#%s]「%s」[/color][color=#%s]%s[/color]" % [
			accent_hi.to_html(false),
			GameData.affix_name(affix_id),
			UiTheme.c("card_affix_text", Color("#DFDAD0")).to_html(false),
			face_desc(GameData.affix_short(affix_id)),
		]
		bot_vb.add_child(affix_rt)

	# ---- 层 3：边框（最上面）----
	# PanelContainer 会把子节点内缩一个边框宽度，卡图正好盖住底边那一条，
	# 所以下边框会消失。这里单独铺一层只画边框，并把四边各外扩 2px 贴回卡边。
	var border_col := accent if is_ace else tint
	var border_w := 3 if is_ace else 2
	var border_r := _corner_px(sc)
	var border_key := "%d|%d|%d" % [border_col.to_rgba32(), border_w, border_r]
	var border_tpl: StyleBoxFlat = _card_border_cache.get(border_key)
	if border_tpl == null:
		border_tpl = StyleBoxFlat.new()
		border_tpl.bg_color = Color(0, 0, 0, 0)
		border_tpl.border_color = border_col
		border_tpl.set_border_width_all(border_w)
		border_tpl.set_corner_radius_all(border_r)
		border_tpl.draw_center = false
		_card_border_cache[border_key] = border_tpl
	# 每张卡必须持有独立的 border 实例，否则 _on_card_hover 改 border_color 时所有同色卡会一起亮金框
	var border: StyleBoxFlat = border_tpl.duplicate()

	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", border)
	body.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = -2.0
	frame.offset_top = -2.0
	frame.offset_right = 2.0
	frame.offset_bottom = 2.0

	# ---- 顶层：全息镭射覆盖在卡面最上方（含卡图、文字与边框之上）----
	if amt > 0.001:
		var foil := ColorRect.new()
		foil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fm := ShaderMaterial.new()
		fm.shader = FOIL_2D
		fm.set_shader_parameter("card_size", Vector2(w, h))
		fm.set_shader_parameter("corner", float(radius))
		fm.set_shader_parameter("strength", amt)
		fm.set_shader_parameter("hue_seed", float(GameData.card_uid(card) % 97) / 97.0)
		var style_val: float
		if is_ace:
			style_val = float(FoilStyles.EGG_STYLE)
		elif inst_foil > 0:
			style_val = float(inst_foil)
		elif force_style >= 0:
			style_val = float(force_style)
		else:
			style_val = float(FoilStyles.style_for(GameData.card_id(card)))
		fm.set_shader_parameter("style", style_val)
		fm.set_shader_parameter("band_freq", foil_freq)
		fm.set_shader_parameter("band_speed", foil_speed)
		foil.material = fm
		body.add_child(foil)
		foil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		foil.offset_left = -2.0
		foil.offset_top = -2.0
		foil.offset_right = 2.0
		foil.offset_bottom = 2.0

	panel.mouse_entered.connect(_on_card_hover.bind(border, border_col, true))
	panel.mouse_exited.connect(_on_card_hover.bind(border, border_col, false))
	panel.gui_input.connect(_on_widget_gui_input.bind(panel, on_click))
	if on_click.is_valid():
		panel.focus_mode = Control.FOCUS_ALL
		var base_bw := border.border_width_left
		panel.focus_entered.connect(func() -> void:
			border.border_color = Color("#FFE89C")
			border.set_border_width_all(maxi(base_bw, 3))
			panel.pivot_offset = panel.size * 0.5
			panel.scale = Vector2(1.04, 1.04))
		panel.focus_exited.connect(func() -> void:
			border.border_color = border_col
			border.set_border_width_all(base_bw)
			panel.scale = Vector2.ONE)
	if on_hover.is_valid():
		panel.mouse_entered.connect(on_hover.bind(true))
		panel.mouse_exited.connect(on_hover.bind(false))
	return panel


func make_augment(aug_id: String, on_click: Callable, sc := 1.0) -> Control:
	var aug: Dictionary = GameData.AUGMENTS[aug_id]
	var s := clampf(sc, 0.55, 1.4)
	var f_sc := s if s < 0.75 else pow(s, 0.68)
	var accent_hi := UiTheme.c("accent_hi", UiTheme.C_GOLD_HI)
	var accent := UiTheme.c("accent", UiTheme.C_GOLD)
	var tint := UiTheme.c("aug_" + str(aug.get("kind", "rule")), GameData.augment_tone(aug_id))

	var c_style := str(UiTheme.v("card_style", "salon"))
	var is_ukiyo := c_style == "ukiyo"
	var is_tarot := c_style == "astrolabe"
	var w := int(round(290.0 * s))
	var h := int(round(float(w) / CARD_RATIO))
	var radius := maxi(3, int(round(6.0 * s))) if is_ukiyo else (maxi(8, int(round(18.0 * s))) if is_tarot else maxi(8, int(round(16.0 * s))))
	var pad := maxi(10, int(round(16.0 * f_sc)))

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(w, h)
	panel.pivot_offset = Vector2(float(w) * 0.5, float(h) * 0.5)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_PASS if TouchHelper.is_touch_active() else Control.MOUSE_FILTER_STOP

	var style := StyleBoxFlat.new()
	style.bg_color = UiTheme.c("aug_bg", Color("#0B1411"))
	style.border_color = tint
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.corner_detail = 16
	style.anti_aliasing = true
	style.anti_aliasing_size = 1.2
	style.set_content_margin_all(0)
	style.shadow_color = Color(0, 0, 0, 0.58)
	style.shadow_size = maxi(6, int(round(14.0 * s)))
	style.shadow_offset = Vector2(0, 5.0 * s)
	panel.add_theme_stylebox_override("panel", style)

	var body := Control.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(body)

	# 1) 宝石渐变底纹（复用塔罗级高饱和聚光贴图）
	var bg_tex := TextureRect.new()
	bg_tex.texture = _art_texture(tint, w, h, radius)
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_SCALE
	bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(bg_tex)
	bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 2) 下半区黑曜石阅读舱（从 0.22h 向下覆盖，把天赋名/分割线/描述/赠卡完整包进阅读舱，避免横腰切断文字）
	var dark_top := roundf(float(h) * 0.185)
	var dark_box := Panel.new()
	dark_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cabin_bg := UiTheme.c("aug_cabin_bg", Color(0.022, 0.030, 0.040, 0.88))
	var top_r := maxi(2, int(round(4.0 * s))) if is_ukiyo else maxi(6, int(round(12.0 * s)))
	var cabin_key := "%d|%d|%d|%d" % [cabin_bg.to_rgba32(), accent_hi.to_rgba32(), top_r, radius]
	var d_sb: StyleBoxFlat = _aug_cabin_cache.get(cabin_key)
	if d_sb == null:
		d_sb = StyleBoxFlat.new()
		d_sb.bg_color = cabin_bg
		d_sb.corner_radius_top_left = top_r
		d_sb.corner_radius_top_right = top_r
		d_sb.corner_radius_bottom_left = radius
		d_sb.corner_radius_bottom_right = radius
		d_sb.corner_detail = 16
		d_sb.anti_aliasing = true
		d_sb.border_color = Color(accent_hi.r, accent_hi.g, accent_hi.b, 0.32)
		d_sb.border_width_top = 1
		_aug_cabin_cache[cabin_key] = d_sb
	dark_box.add_theme_stylebox_override("panel", d_sb)
	dark_box.position = Vector2(4.0, dark_top)
	dark_box.size = Vector2(float(w) - 8.0, float(h) - dark_top - 4.0)
	body.add_child(dark_box)

	# 3) 内容排布层
	var layer := MarginContainer.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		layer.add_theme_constant_override("margin_" + side, pad)
	body.add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", maxi(4, int(round(8.0 * f_sc))))
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(vb)

	# 顶部：圆形鎏金太阳徽章 + 右上角流派胶囊
	var mark_row := HBoxContainer.new()
	mark_row.add_theme_constant_override("separation", maxi(6, int(round(10.0 * f_sc))))
	mark_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(mark_row)

	var mk := maxi(30, int(round(46.0 * f_sc)))
	var mark_box := PanelContainer.new()
	mark_box.custom_minimum_size = Vector2(mk, mk)
	mark_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mark_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mb_bg := Color("#8C1E16") if is_ukiyo else UiTheme.c("aug_badge_bg", Color(0.04, 0.06, 0.08, 0.92))
	var mb_r := 3 if is_ukiyo else (8 if is_tarot else mk / 2)
	var mb_key := "%d|%d|%d|%d" % [mb_bg.to_rgba32(), accent_hi.to_rgba32(), tint.to_rgba32(), mb_r]
	var mb: StyleBoxFlat = _aug_badge_cache.get(mb_key)
	if mb == null:
		mb = StyleBoxFlat.new()
		mb.bg_color = mb_bg
		mb.border_color = accent_hi
		mb.set_border_width_all(2)
		mb.set_corner_radius_all(mb_r)
		mb.corner_detail = 16
		mb.anti_aliasing = true
		mb.shadow_color = Color(tint.r, tint.g, tint.b, 0.40)
		mb.shadow_size = 8
		_aug_badge_cache[mb_key] = mb
	mark_box.add_theme_stylebox_override("panel", mb)
	mark_row.add_child(mark_box)

	var mark_label := _stack_label(GameData.augment_mark(aug_id), maxi(14, int(round(22.0 * f_sc))), tint.lightened(0.24), true)
	mark_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mark_box.add_child(mark_label)

	var top_sp := Control.new()
	top_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark_row.add_child(top_sp)

	var kind_pill := PanelContainer.new()
	kind_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kind_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var kp_r := 2 if is_ukiyo else 99
	var kp_sb := UiTheme.make_box(Color(tint.r, tint.g, tint.b, 0.16), Color(tint.r, tint.g, tint.b, 0.50), kp_r, 1)
	kp_sb.content_margin_left = 10.0 * f_sc
	kp_sb.content_margin_right = 10.0 * f_sc
	kp_sb.content_margin_top = 3.0 * f_sc
	kp_sb.content_margin_bottom = 3.0 * f_sc
	kind_pill.add_theme_stylebox_override("panel", kp_sb)
	var kind_label := _stack_label(str(UiTheme.KIND_NAMES.get(aug["kind"], "")), maxi(10, int(round(12.0 * f_sc))), tint.lightened(0.26))
	kind_pill.add_child(kind_label)
	mark_row.add_child(kind_pill)

	# 天赋名称（加粗烫金暖白）+ 金色细分割线
	var name_label := _stack_label(GameData.augment_name(aug_id), maxi(15, int(round(24.0 * f_sc))), accent_hi, true)
	vb.add_child(name_label)

	var rule := ColorRect.new()
	rule.color = Color(accent.r, accent.g, accent.b, 0.35)
	rule.custom_minimum_size = Vector2(0, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(rule)

	var desc_label := _stack_label(GameData.augment_desc(aug_id), maxi(11, int(round(14.5 * f_sc))), UiTheme.c("aug_desc_text", Color(0.90, 0.89, 0.84)))
	desc_label.add_theme_constant_override("line_spacing", maxi(2, int(round(3.0 * f_sc))))
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(desc_label)

	# 牌组类天赋：收进暗金微框列表，规整美观
	var grants: Array = GameData.augment_grants(aug_id)
	if grants.size() > 0:
		var grants_hdr := _stack_label("会给这些牌：", maxi(10, int(round(12.5 * f_sc))), accent)
		vb.add_child(grants_hdr)

		for g in grants:
			var cid := str(g[0])
			var cnt := int(g[1])
			var g_box := PanelContainer.new()
			g_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var g_sb := UiTheme.make_box(UiTheme.c("aug_grant_bg", Color(0.03, 0.05, 0.06, 0.72)), Color(accent.r, accent.g, accent.b, 0.24), 8, 1)
			g_sb.content_margin_left = 8.0 * f_sc
			g_sb.content_margin_right = 8.0 * f_sc
			g_sb.content_margin_top = 4.0 * f_sc
			g_sb.content_margin_bottom = 4.0 * f_sc
			g_box.add_theme_stylebox_override("panel", g_sb)
			vb.add_child(g_box)

			var gvb := VBoxContainer.new()
			gvb.add_theme_constant_override("separation", 1)
			gvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			g_box.add_child(gvb)

			var line := "「%s」×%d" % [GameData.card_name_by_id(cid), cnt] if cnt > 0 \
				else "「%s」" % GameData.card_name_by_id(cid)
			var grant_name := _stack_label(line, maxi(10, int(round(12.5 * f_sc))), accent_hi, true)
			gvb.add_child(grant_name)
			var grant_desc := _stack_label(GameData.card_desc_by_id(cid, 1), maxi(9, int(round(11.5 * f_sc))), UiTheme.C_TEXT_DIM)
			grant_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			gvb.add_child(grant_desc)
	else:
		# 非赠卡类天赋：底部居中小水印 + 提示条，让短文案卡片也饱满均衡
		var fill_sp := Control.new()
		fill_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		fill_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(fill_sp)

		var wm := _stack_label(GameData.augment_mark(aug_id), maxi(36, int(round(56.0 * f_sc))), Color(tint.r, tint.g, tint.b, 0.14), true)
		wm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(wm)

		var fill_sp2 := Control.new()
		fill_sp2.size_flags_vertical = Control.SIZE_EXPAND_FILL
		fill_sp2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(fill_sp2)

	if on_click.is_valid():
		var tip_str := "✦ 缔结此星象" if is_tarot else ("揭印择取此御守" if is_ukiyo else "点击选择此天赋")
		var pick_tip := _stack_label(tip_str, maxi(10, int(round(12.0 * f_sc))), Color(accent.r, accent.g, accent.b, 0.75))
		pick_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(pick_tip)

	# 4) 顶层亮金外框（保证边框不被贴图遮盖）
	var border := StyleBoxFlat.new()
	border.bg_color = Color(0, 0, 0, 0)
	border.border_color = tint
	border.set_border_width_all(2)
	border.set_corner_radius_all(radius)
	border.corner_detail = 16
	border.anti_aliasing = true
	border.draw_center = false
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", border)
	body.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	panel.mouse_entered.connect(func() -> void:
		border.border_color = Color("#FFE59A")
		style.border_color = Color("#FFE59A")
		var tw := panel.create_tween()
		tw.tween_property(panel, "scale", Vector2(1.04, 1.04), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT))
	panel.mouse_exited.connect(func() -> void:
		border.border_color = tint
		style.border_color = tint
		var tw := panel.create_tween()
		tw.tween_property(panel, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT))
	panel.gui_input.connect(_on_widget_gui_input.bind(panel, on_click))
	if on_click.is_valid():
		panel.focus_mode = Control.FOCUS_ALL
		panel.focus_entered.connect(func() -> void:
			border.border_color = Color("#FFE59A")
			style.border_color = Color("#FFE59A")
			panel.pivot_offset = panel.size * 0.5
			panel.scale = Vector2(1.04, 1.04))
		panel.focus_exited.connect(func() -> void:
			border.border_color = tint
			style.border_color = tint
			panel.scale = Vector2.ONE)
	panel.set_meta("card_style", border)
	return panel


# ------------------------------------------------------------
#  内部回调
# ------------------------------------------------------------
func _on_card_hover(style: StyleBoxFlat, base: Color, hovered: bool) -> void:
	style.border_color = Color("#FFE59A") if hovered else base


func _on_aug_hover(style: StyleBoxFlat, tint: Color, hovered: bool) -> void:
	style.border_color = Color("#FFE59A") if hovered else tint


func _on_widget_gui_input(event: InputEvent, panel: Control, on_click: Callable) -> void:
	# 有些卡只是「展示用」（比如牌堆详情里的大卡面），传进来的是空 Callable
	if not on_click.is_valid():
		return
	TouchHelper.observe_event(event)
	if TouchHelper.is_touch_active():
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					panel.set_meta("_tap_pos", mb.global_position)
					panel.set_meta("_tap_dragged", false)
				elif panel.has_meta("_tap_pos"):
					var start: Vector2 = panel.get_meta("_tap_pos", Vector2.ZERO)
					var dragged := bool(panel.get_meta("_tap_dragged", false))
					panel.remove_meta("_tap_pos")
					panel.remove_meta("_tap_dragged")
					if not dragged and start.distance_to(mb.global_position) <= TouchHelper.TAP_SLOP_PX:
						on_click.call_deferred()
				return
		elif event is InputEventMouseMotion and panel.has_meta("_tap_pos"):
			var mm := event as InputEventMouseMotion
			var start: Vector2 = panel.get_meta("_tap_pos", Vector2.ZERO)
			if start.distance_to(mm.global_position) > TouchHelper.TAP_SLOP_PX:
				panel.set_meta("_tap_dragged", true)
			return
		elif event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			if st.pressed:
				panel.set_meta("_tap_pos", st.position)
				panel.set_meta("_tap_dragged", false)
			elif panel.has_meta("_tap_pos"):
				var start: Vector2 = panel.get_meta("_tap_pos", Vector2.ZERO)
				var dragged := bool(panel.get_meta("_tap_dragged", false))
				panel.remove_meta("_tap_pos")
				panel.remove_meta("_tap_dragged")
				if not dragged and start.distance_to(st.position) <= TouchHelper.TAP_SLOP_PX:
					on_click.call_deferred()
			return
		elif event is InputEventScreenDrag and panel.has_meta("_tap_pos"):
			var sd := event as InputEventScreenDrag
			var start: Vector2 = panel.get_meta("_tap_pos", Vector2.ZERO)
			if start.distance_to(sd.position) > TouchHelper.TAP_SLOP_PX:
				panel.set_meta("_tap_dragged", true)
			return
	else:
		var mb := event as InputEventMouseButton
		if mb and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			on_click.call_deferred()
			return
	# 手柄/键盘：卡面进焦点链之后，确认键等价于点它
	if event.is_action_pressed("ui_accept"):
		on_click.call_deferred()

# 牌背：庄家手牌朝下时的样子。深色渐变 + 两层金边 + 中央纹章。
# 尺寸和 make_card 用同一套（CARD_W / CARD_H / 734:1024），翻面时卡不会跳。
func make_card_back(sc := 1.0) -> Control:
	var w := int(round(CARD_W * sc))
	var h := int(round(CARD_H * sc))
	var root := Control.new()
	root.custom_minimum_size = Vector2(w, h)
	root.size = Vector2(w, h)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var c_back := str(UiTheme.v("card_style", "salon"))
	var eq_back := Profile.equipped_back
	var is_ukiyo_back := c_back == "ukiyo"
	var is_astro_back := c_back == "astrolabe"
	var is_genshin_back := UiTheme.active_theme_id == "genshin" or c_back == "genshin"
	var back_r := maxi(2, int(round(3.0 * sc))) if is_genshin_back else (maxi(3, int(round(6.0 * sc))) if is_ukiyo_back else int(round(16.0 * sc)))
	var bg_tint := Color("#6E1812") if is_ukiyo_back else (Color("#18305E") if is_genshin_back else (Color("#301E4D") if is_astro_back else Color("#6E481A")))
	var custom_edge := Color(0, 0, 0, 0)
	if eq_back != "" and GameData.CARD_BACKS.has(eq_back):
		var cb: Dictionary = GameData.CARD_BACKS[eq_back]
		bg_tint = cb["bg"]
		custom_edge = cb["edge"]
		c_back = eq_back
	var bg := TextureRect.new()
	bg.texture = _art_texture(bg_tint, w, h, back_r)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)

	# 内嵌金丝框
	var inner := Panel.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad := maxf(4.0, 5.5 * sc)
	inner.position = Vector2(pad, pad)
	inner.size = Vector2(w - pad * 2.0, h - pad * 2.0)
	var inner_bw := maxi(1, int(round(sc)))
	var inner_r := maxi(2, int(round(2.0 * sc))) if is_genshin_back else (maxi(2, int(round(4.0 * sc))) if is_ukiyo_back else maxi(4, int(round(12.0 * sc))))
	var inner_key := "%s|%d|%d" % [c_back, inner_bw, inner_r]
	var inner_sb: StyleBoxFlat = _card_back_inner_cache.get(inner_key)
	if inner_sb == null:
		inner_sb = StyleBoxFlat.new()
		inner_sb.bg_color = Color(0.06, 0.025, 0.02, 0.55) if is_ukiyo_back else (Color(0.04, 0.025, 0.07, 0.55) if is_astro_back else Color(0.03, 0.04, 0.05, 0.45))
		inner_sb.border_color = Color(custom_edge.r, custom_edge.g, custom_edge.b, 0.72) if custom_edge.a > 0.0 else (Color(0.85, 0.22, 0.16, 0.72) if is_ukiyo_back else (Color(0.69, 0.49, 0.91, 0.65) if is_astro_back else Color(UiTheme.C_GOLD_HI.r, UiTheme.C_GOLD_HI.g, UiTheme.C_GOLD_HI.b, 0.48)))
		inner_sb.set_border_width_all(inner_bw)
		inner_sb.set_corner_radius_all(inner_r)
		_card_back_inner_cache[inner_key] = inner_sb
	inner.add_theme_stylebox_override("panel", inner_sb)
	root.add_child(inner)

	var frame := Panel.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame_sh_sz := int(round(10.0 * sc))
	var frame_sh_y := roundf(3.0 * sc)
	var frame_key := "%s|%d|%d" % [c_back, back_r, frame_sh_sz]
	var frame_style: StyleBoxFlat = _card_back_frame_cache.get(frame_key)
	if frame_style == null:
		var frame_col := custom_edge if custom_edge.a > 0.0 else (Color("#D9A441") if is_ukiyo_back else (Color("#E3C98F") if is_astro_back else Color(0.92, 0.76, 0.44, 0.95)))
		frame_style = UiTheme.make_box(Color(0, 0, 0, 0), frame_col, back_r, 2)
		frame_style.shadow_size = frame_sh_sz
		frame_style.shadow_color = Color(0, 0, 0, 0.55)
		frame_style.shadow_offset = Vector2(0.0, frame_sh_y)
		_card_back_frame_cache[frame_key] = frame_style
	frame.add_theme_stylebox_override("panel", frame_style)
	root.add_child(frame)

	if is_ukiyo_back:
		var u_crest := _HanafudaBackCrest.new()
		u_crest.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		u_crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(u_crest)
		return root
	if is_astro_back:
		var a_crest := _AstrolabeBackCrest.new()
		a_crest.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		a_crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(a_crest)
		return root
	if is_genshin_back or c_back == "genshin":
		var g_crest := _GenshinBackCrest.new()
		g_crest.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		g_crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(g_crest)
		return root

	# 皇家黑金太阳纹章牌背
	var deco := CardArt.new()
	var crest_tex := deco._emblem_texture("ace")
	deco.free()
	if crest_tex != null:
		var crest_rect := TextureRect.new()
		crest_rect.texture = crest_tex
		crest_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crest_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		crest_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var csz := minf(w, h) * 0.64
		crest_rect.size = Vector2(csz, csz)
		crest_rect.position = Vector2((w - csz) * 0.5, (h - csz) * 0.5)
		root.add_child(crest_rect)

	return root


## 哥特星盘主题专属：中央圆形鎏金塔罗徽章与流派矢量印记
class _TarotMedallion extends Control:
	var tint := Color.WHITE
	var accent := Color("#E3C98F")
	var accent_hi := Color("#F7E2A4")
	var tags: Array = []
	var is_ace := false

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 40.0 or h < 40.0:
			return
		var c := Vector2(w * 0.5, h * 0.34)
		var r := minf(w, h) * 0.19

		# 1) 轻微 8 向星芒底纹
		for i in 8:
			var a := float(i) * TAU / 8.0
			var len_r := r * (1.52 if i % 2 == 0 else 1.26)
			draw_line(c + Vector2(cos(a), sin(a)) * (r * 0.95),
				c + Vector2(cos(a), sin(a)) * len_r,
				Color(accent.r, accent.g, accent.b, 0.25), 1.0, true)

		# 2) 暗黑圆盘 + 鎏金圆环
		draw_circle(c, r, Color(0.03, 0.02, 0.05, 0.62), true, -1.0, true)
		draw_arc(c, r, 0.0, TAU, 48, accent, 1.6, true)
		draw_arc(c, r * 0.82, 0.0, TAU, 36, Color(accent_hi.r, accent_hi.g, accent_hi.b, 0.25), 1.0, true)

		# 3) 按流派绘制塔罗矢量印记
		var sig := accent_hi
		var sr := r * 0.48
		var tag := str(tags[0]) if tags.size() > 0 else "press"
		if is_ace:
			# 底牌：八芒星日轮
			var pts := PackedVector2Array()
			for i in 8:
				var ang := float(i) * TAU / 8.0 - PI * 0.5
				var rad := sr * (1.15 if i % 2 == 0 else 0.45)
				pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
			draw_colored_polygon(pts, sig)
		elif tag == "guard":
			# 守：哥特盾徽
			var shield := PackedVector2Array([
				c + Vector2(-sr * 0.78, -sr * 0.72),
				c + Vector2(sr * 0.78, -sr * 0.72),
				c + Vector2(sr * 0.72, sr * 0.12),
				c + Vector2(0.0, sr * 0.95),
				c + Vector2(-sr * 0.72, sr * 0.12),
			])
			draw_colored_polygon(shield, Color(tint.r, tint.g, tint.b, 0.35))
			var loop := PackedVector2Array([shield[0], shield[1], shield[2], shield[3], shield[4], shield[0]])
			draw_polyline(loop, sig, 1.8, true)
		elif tag == "poor":
			# 穷：天平与新月
			draw_line(c + Vector2(-sr * 0.85, -sr * 0.25), c + Vector2(sr * 0.85, -sr * 0.25), sig, 1.6, true)
			draw_line(c + Vector2(0.0, -sr * 0.75), c + Vector2(0.0, sr * 0.75), sig, 1.6, true)
			draw_arc(c + Vector2(-sr * 0.65, sr * 0.25), sr * 0.32, 0.0, PI, 12, sig, 1.5, true)
			draw_arc(c + Vector2(sr * 0.65, sr * 0.25), sr * 0.32, 0.0, PI, 12, sig, 1.5, true)
		elif tag == "tempo":
			# 快：沙漏星芒
			var top_t := PackedVector2Array([
				c + Vector2(-sr * 0.68, -sr * 0.78),
				c + Vector2(sr * 0.68, -sr * 0.78),
				c,
			])
			var bot_t := PackedVector2Array([
				c,
				c + Vector2(sr * 0.68, sr * 0.78),
				c + Vector2(-sr * 0.68, sr * 0.78),
			])
			draw_colored_polygon(top_t, Color(sig.r, sig.g, sig.b, 0.40))
			draw_colored_polygon(bot_t, Color(sig.r, sig.g, sig.b, 0.75))
		else:
			# 压：棱面菱骰印记
			var dia := PackedVector2Array([
				c + Vector2(0.0, -sr), c + Vector2(sr * 0.82, 0.0),
				c + Vector2(0.0, sr), c + Vector2(-sr * 0.82, 0.0),
			])
			draw_colored_polygon(dia, Color(tint.r, tint.g, tint.b, 0.42))
			var dloop := PackedVector2Array([dia[0], dia[1], dia[2], dia[3], dia[0]])
			draw_polyline(dloop, sig, 1.8, true)
			draw_circle(c, sr * 0.20, sig, true, -1.0, true)


## 和风花札主题专属：黑漆内框流派细线 + 中央望月/鬼火/青海波/紫藤意象纹样
class _HanafudaMedallion extends Control:
	var tint := Color("#D93829")
	var accent := Color("#D9A441")
	var accent_hi := Color("#FFEAC2")
	var tags: Array = []
	var is_ace := false

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 40.0 or h < 40.0:
			return
		# 1) 花札内缘流派细线框
		draw_rect(Rect2(2.0, 2.0, w - 4.0, h - 4.0), Color(tint.r, tint.g, tint.b, 0.85), false, 1.5)

		# 2) 中央和风家纹 / 意象
		var c := Vector2(w * 0.5, h * 0.34)
		var r := minf(w, h) * 0.19
		var tag := str(tags[0]) if tags.size() > 0 else "press"

		# 望月背景圆轮
		draw_circle(c, r * 1.06, Color(tint.r, tint.g, tint.b, 0.16), true, -1.0, true)
		draw_arc(c, r, 0.0, TAU, 48, Color(accent.r, accent.g, accent.b, 0.70), 1.4, true)

		if is_ace:
			# 满月与金箔日轮
			draw_circle(c, r * 0.62, accent_hi, true, -1.0, true)
			draw_arc(c, r * 0.82, 0.0, TAU, 36, accent, 1.2, true)
		elif tag == "guard":
			# 青波：三层同心波纹弧
			for k in 3:
				var wr := r * (0.40 + float(k) * 0.22)
				draw_arc(c + Vector2(0.0, r * 0.28), wr, PI * 1.12, PI * 1.88, 24, tint.lightened(0.25), 1.8, true)
		elif tag == "poor":
			# 紫藤/弦月：新月与星点
			draw_circle(c, r * 0.52, tint.lightened(0.22), true, -1.0, true)
			draw_circle(c + Vector2(r * 0.22, -r * 0.12), r * 0.42, Color(0.08, 0.04, 0.04, 0.92), true, -1.0, true)
		elif tag == "tempo":
			# 望月：满月 + 雁阵折线
			draw_circle(c, r * 0.54, Color(accent_hi.r, accent_hi.g, accent_hi.b, 0.88), true, -1.0, true)
			draw_polyline(PackedVector2Array([
				c + Vector2(-r * 0.45, -r * 0.10),
				c + Vector2(-r * 0.18, -r * 0.26),
				c + Vector2(0.0, -r * 0.08),
			]), Color("#140B09"), 1.6, true)
		else:
			# 赤短・鬼火：红短册条 + 朱印鬼火
			var tanzaku := Rect2(c.x - r * 0.24, c.y - r * 0.85, r * 0.48, r * 1.65)
			draw_rect(tanzaku, Color(tint.r, tint.g, tint.b, 0.58))
			draw_rect(tanzaku, accent, false, 1.2)
			var flame := PackedVector2Array([
				c + Vector2(0.0, -r * 0.55),
				c + Vector2(r * 0.40, 0.0),
				c + Vector2(0.0, r * 0.50),
				c + Vector2(-r * 0.40, 0.0),
			])
			draw_colored_polygon(flame, Color(tint.r, tint.g, tint.b, 0.92))
			draw_circle(c + Vector2(0.0, r * 0.05), r * 0.16, accent_hi, true, -1.0, true)


## 和风花札牌背：朱红血月与八瓣樱家纹
class _HanafudaBackCrest extends Control:
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.24
		if r < 6.0:
			return
		draw_circle(c, r, Color(0.85, 0.22, 0.16, 0.28), true, -1.0, true)
		draw_arc(c, r, 0.0, TAU, 36, Color("#D9A441"), 1.6, true)
		draw_arc(c, r * 0.65, 0.0, TAU, 24, Color("#FFEAC2", 0.55), 1.0, true)
		for i in 6:
			var a := float(i) * TAU / 6.0
			var p := c + Vector2(cos(a), sin(a)) * (r * 0.52)
			draw_circle(p, r * 0.20, Color("#D93829", 0.85), true, -1.0, true)
		draw_circle(c, r * 0.16, Color("#FFEAC2"), true, -1.0, true)


## 哥特星盘牌背：深紫星环与八芒塔罗星阵
class _AstrolabeBackCrest extends Control:
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.25
		if r < 6.0:
			return
		draw_circle(c, r, Color(0.69, 0.49, 0.91, 0.16), true, -1.0, true)
		draw_arc(c, r, 0.0, TAU, 48, Color("#E3C98F"), 1.5, true)
		draw_arc(c, r * 0.74, 0.0, TAU, 36, Color(0.69, 0.49, 0.91, 0.65), 1.0, true)
		var pts := PackedVector2Array()
		for i in 8:
			var ang := float(i) * TAU / 8.0 - PI * 0.5
			var rad := r * (0.95 if i % 2 == 0 else 0.36)
			pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
		draw_colored_polygon(pts, Color("#F7E2A4", 0.25))
		var loop := PackedVector2Array(pts)
		loop.append(pts[0])
		draw_polyline(loop, Color("#F7E2A4"), 1.4, true)
		draw_circle(c, r * 0.14, Color("#F7E2A4"), true, -1.0, true)


## 七圣提瓦特专属卡面：八角切角金框 + 顶部拱窗圣徽 + 四角棱星装饰
class _GenshinMedallion extends Control:
	var tint := Color("#F06043")
	var accent := Color("#E0B85C")
	var accent_hi := Color("#FFF0BD")
	var tags: Array = []
	var is_ace := false

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 24.0 or h < 24.0:
			return
		# 1) 八角切角内框（Chamfered Octagon），彻底区别于常规圆角矩形
		var m := clampf(w * 0.045, 5.0, 8.0)
		var ch := clampf(w * 0.075, 8.0, 14.0)
		var oct := PackedVector2Array([
			Vector2(m + ch, m), Vector2(w - m - ch, m),
			Vector2(w - m, m + ch), Vector2(w - m, h - m - ch),
			Vector2(w - m - ch, h - m), Vector2(m + ch, h - m),
			Vector2(m, h - m - ch), Vector2(m, m + ch),
			Vector2(m + ch, m),
		])
		draw_polyline(oct, Color(accent.r, accent.g, accent.b, 0.72), 1.3, true)

		# 2) 四角棱星金属角花
		var sr := 4.5
		for corner in [
			Vector2(m + ch * 0.45, m + ch * 0.45),
			Vector2(w - m - ch * 0.45, m + ch * 0.45),
			Vector2(w - m - ch * 0.45, h - m - ch * 0.45),
			Vector2(m + ch * 0.45, h - m - ch * 0.45),
		]:
			var dia := PackedVector2Array([
				corner + Vector2(0, -sr), corner + Vector2(sr, 0),
				corner + Vector2(0, sr), corner + Vector2(-sr, 0),
			])
			draw_colored_polygon(dia, accent_hi)

		# 3) 上半区半圆拱窗 + 八芒星元素神之眼核心
		var c := Vector2(w * 0.5, h * 0.34)
		var r := minf(w, h) * 0.24
		draw_arc(c, r * 1.12, PI, TAU, 32, Color(accent.r, accent.g, accent.b, 0.48), 1.2, true)
		draw_circle(c, r, Color(tint.r, tint.g, tint.b, 0.20), true, -1.0, true)
		draw_arc(c, r, 0.0, TAU, 40, Color(accent.r, accent.g, accent.b, 0.72), 1.4, true)
		var star := PackedVector2Array()
		for i in 8:
			var ang := float(i) * TAU / 8.0 - PI * 0.5
			var rad := r * (0.94 if i % 2 == 0 else 0.38)
			star.append(c + Vector2(cos(ang), sin(ang)) * rad)
		draw_colored_polygon(star, Color(accent_hi.r, accent_hi.g, accent_hi.b, 0.26))
		var sloop := PackedVector2Array(star)
		sloop.append(star[0])
		draw_polyline(sloop, accent_hi, 1.3, true)
		draw_circle(c, r * 0.24, tint, true, -1.0, true)
		draw_circle(c, r * 0.12, accent_hi, true, -1.0, true)


## 七圣提瓦特专属牌背：深海蓝金八芒星罗盘与七元素点阵环
class _GenshinBackCrest extends Control:
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.27
		if r < 6.0:
			return
		draw_circle(c, r, Color(0.28, 0.52, 0.92, 0.22), true, -1.0, true)
		draw_arc(c, r, 0.0, TAU, 48, Color("#E0B85C"), 1.6, true)
		draw_arc(c, r * 0.72, 0.0, TAU, 36, Color("#FFF0BD", 0.55), 1.0, true)
		# 七元素星点环
		var elem_cols := [
			Color("#4CD9A4"), Color("#49A8E8"), Color("#F06043"),
			Color("#B072F5"), Color("#99D94C"), Color("#9BE0FF"), Color("#E0B85C")
		]
		for i in 7:
			var a := float(i) * TAU / 7.0 - PI * 0.5
			var p := c + Vector2(cos(a), sin(a)) * (r * 0.86)
			draw_circle(p, maxf(2.0, r * 0.08), elem_cols[i], true, -1.0, true)
		# 中央四芒星徽
		var pts := PackedVector2Array()
		for i in 8:
			var ang := float(i) * TAU / 8.0 - PI * 0.5
			var rad := r * (0.64 if i % 2 == 0 else 0.24)
			pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
		draw_colored_polygon(pts, Color("#FFF0BD", 0.36))
		var loop := PackedVector2Array(pts)
		loop.append(pts[0])
		draw_polyline(loop, Color("#FFF0BD"), 1.4, true)
		draw_circle(c, r * 0.12, Color("#FFF0BD"), true, -1.0, true)
