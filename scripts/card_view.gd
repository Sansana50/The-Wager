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

## 原型开关：true 时卡面改成镭射 shader（不再烘贴图）。
## 默认 false —— 没验证好之前，游戏里走的一直是烘贴图那条路。
# 3D 卡用：烘图时不要圆角。3D 卡的轮廓由几何体（圆角矩形网格）给出，
# 贴图再带一圈圆角就会和几何边缘差 1–2px，角上叠出亮边。
static var square_corners := false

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

## 卡面装饰（稀有度色带 / 流派纹样 / 等级水印）。
## 0 = 关（老样子），按 CardArt 的位标志组合：1 色带、3 色带+纹样、7 全开。
static var art_style := 0

const CARD_W := 200                      # 基准宽度，其余尺寸都由它推出来
const CARD_RATIO := 734.0 / 1024.0       # TCG 标准竖版比例
const CARD_H := 279                      # = round(200 / 0.7168)
const CARD_PAD := 10
const DESC_H := 58                       # 13px × 3 行
const AFFIX_H := 54                      # 标题 1 行 + 效果 2 行

# 每个流派的卡图占位渐变按需生成一次就够了（手牌会频繁重建）
var _art_cache := {}


# 卡图占位：圆角矩形 + 上下渐变，整张卡就是一张「图」。
#
# 为什么是逐像素生成而不是用 GradientTexture2D：
# 渐变纹理是方的，贴上去四个角会露在圆角边框外面 —— 就是「边框是圆的、卡是方的」。
# 这里把圆角的 alpha 直接烘进图片，卡面本身就是圆的。
func _corner_px(sc: float) -> int:
	return 0 if square_corners else int(round(16 * sc))


func _art_texture(tint: Color, w: int, h: int, radius: int) -> ImageTexture:
	var key := "%s|%d|%d|%d" % [tint.to_html(), w, h, radius]
	if _art_cache.has(key):
		return _art_cache[key]

	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([
		Color(tint.r * 0.50 + 0.04, tint.g * 0.50 + 0.06, tint.b * 0.50 + 0.05, 1.0),
		Color(tint.r * 0.26 + 0.03, tint.g * 0.26 + 0.04, tint.b * 0.26 + 0.03, 1.0),
		Color(tint.r * 0.13 + 0.02, tint.g * 0.13 + 0.025, tint.b * 0.13 + 0.02, 1.0),
	])

	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var row := g.sample(float(y) / float(maxi(1, h - 1)))
		img.fill_rect(Rect2i(0, y, w, 1), row)

	# 只处理四个角，其余像素不动
	var r := mini(radius, mini(w, h) / 2)
	var corners := [
		Vector2i(0, 0), Vector2i(w - r, 0),
		Vector2i(0, h - r), Vector2i(w - r, h - r),
	]
	var centers := [
		Vector2(r - 0.5, r - 0.5), Vector2(w - r - 0.5, r - 0.5),
		Vector2(r - 0.5, h - r - 0.5), Vector2(w - r - 0.5, h - r - 0.5),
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


# 压在卡图上的字：加一圈黑影，否则遇到亮色卡图就看不清了
func _stack_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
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
	# 卡面底色按等级：Lv1 绿 / Lv2 蓝 / Lv3 紫（等级色全由卡面承担，
	# 罗马数字与档位文字都改成和卡名一样的正文色）
	var tint := GameData.lv_face_color(lv)
	# 彩蛋「底牌」：金卡 + 金框 + 永远带猫眼镭射
	var is_ace := GameData.card_id(card) == "ace"
	if is_ace:
		tint = UiTheme.C_GOLD
	var affix_id := GameData.card_affix(card)

	var w := int(round(CARD_W * sc))
	var h := int(round(float(w) / CARD_RATIO))
	var pad := maxi(4, int(round(CARD_PAD * sc)))
	var inner_w := w - pad * 2
	var f_lv := maxi(11, int(round(22 * sc)))
	var f_tier := maxi(8, int(round(12 * sc)))
	var f_name := maxi(10, int(round(20 * sc)))
	var f_desc := maxi(7, int(round(13 * sc)))
	var f_affix := maxi(7, int(round(12 * sc)))

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(w, h)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# 水平方向也必须锁住：默认 FILL 会让卡片被同一个 VBox 里更宽的兄弟
	# （比如按钮行）横向拉长，比例就毁了，变成了方卡。
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0B1411")
	style.border_color = UiTheme.C_GOLD if is_ace else tint.darkened(0.1)
	style.set_border_width_all(3 if is_ace else 2)
	style.set_corner_radius_all(_corner_px(sc))
	style.set_content_margin_all(0)      # 内容铺满整张卡，不留在边框里
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = int(round(6 * sc))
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

	# ---- 层 1.5：镭射（加色，压在卡图上、文字下）----
	# 强度：工坊参数（正式版默认 0.8 强度最大）；旧存档里 <0 表示跟全局开关
	var inst_foil := GameData.card_foil(card)
	var inst_seed := GameData.card_foil_seed(card)
	var amt := foil_amount if foil_amount >= 0.0 else FoilStyles.param("strength", 0.8)
	if amt < 0.0:
		amt = Settings.foil_amount()
	# 参数默认走工坊的全局值；实例自带镭射时换成这一份自己的随机参数
	var foil_freq := FoilStyles.param("band_freq", 1.0)
	var foil_speed := FoilStyles.param("band_speed", 0.18)
	if inst_foil > 0:
		var d := FoilStyles.derive(inst_seed, inst_foil)
		amt = float(d["strength"])
		foil_freq = float(d["freq"])
		foil_speed = float(d["speed"])
	if is_ace:
		amt = maxf(amt, 0.38)   # 底牌永远带着镭射，全局关掉也不暗
		# 彩蛋固定熔岩裂缝 + 固定参数：它是唯一的那张，不该每次长得不一样
		foil_freq = 1.0
		foil_speed = 0.18
	elif Settings.foil_amount() <= 0.001:
		amt = 0.0               # 设置里关了镭射 → 普通卡全灭（彩蛋除外）
	# 默认的「平滑箔面」不再画：普通卡就该是干净的卡面。
	# 现在只有四种情况有镭射层 —— 彩蛋 / 这张卡自己掉了镭射 /
	# 工坊给这一类卡显式设了非 0 样式 / 调用方用 force_style 指定（工坊预览）。
	if not (is_ace or inst_foil > 0 or force_style >= 0
			or FoilStyles.style_for(GameData.card_id(card)) > 0):
		amt = 0.0
	if amt > 0.001:
		var foil := ColorRect.new()
		foil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fm := ShaderMaterial.new()
		fm.shader = FOIL_2D
		fm.set_shader_parameter("card_size", Vector2(w, h))
		fm.set_shader_parameter("corner", float(radius))
		fm.set_shader_parameter("strength", amt)
		# 每张卡把色相错开一点，一排卡不会闪成同一色
		fm.set_shader_parameter("hue_seed", float(GameData.card_uid(card) % 97) / 97.0)
		# 样式优先级：彩蛋(熔岩裂缝) > 本实例掉落的 > 显式指定 > 工坊给这类卡设的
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

	# ---- 层 1.8：卡面装饰（色带 / 纹样 / 水印，压在文字下面）----
	if art_style > 0:
		var deco := CardArt.new()
		deco.setup(card, sc, radius, art_style)
		body.add_child(deco)
		deco.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# ---- 层 2：文字 ----
	var layer := MarginContainer.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		layer.add_theme_constant_override("margin_" + side, pad)
	body.add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", maxi(1, int(round(4 * sc))))
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(vb)

	# 顶部：左罗马等级，右档位
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top)

	# 罗马数字与档位都跟卡名同色：等级色全部由卡面底色承担
	var lv_label := _stack_label(GameData.roman_level(lv), f_lv, UiTheme.C_TEXT)
	top.add_child(lv_label)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(top_spacer)

	# 档位文字和罗马数字、卡名同一个颜色（等级色由卡面承担）
	var tier_label := _stack_label(GameData.TIER_NAMES[tier], f_tier, UiTheme.C_TEXT)
	tier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(tier_label)

	# 中间留空 —— 卡图在这一段是露出来的
	var art_gap := Control.new()
	art_gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(art_gap)

	# 卡名（中下偏左）
	var name_label := _stack_label(GameData.card_name(card), f_name, UiTheme.C_TEXT)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.custom_minimum_size = Vector2(inner_w, int(round(26 * sc)))
	vb.add_child(name_label)

	if art_style > 0:
		# 名字下面一条细线：把卡名和效果分开，也补一点「排版」的感觉
		var rule := ColorRect.new()
		rule.color = Color(tint.r, tint.g, tint.b, 0.28)
		rule.custom_minimum_size = Vector2(inner_w, maxf(1.0, roundf(sc)))
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(rule)

	# 效果描述（战斗手牌传 desc_override 动态文案，其余用原版）
	var desc_text := face_desc(desc_override if desc_override != "" else GameData.card_desc(card))
	# 覆盖文本可能比原版长得多（「失去 3 本金，压注：再 +2。」），desc 区只有三行高，
	# 字号不退就会把字顶到卡面外。先按「能塞下的最大字号」退，再开裁剪兜住最后一两笔。
	var f_desc_fit := _fit_font_size(desc_text, f_desc, float(inner_w), float(DESC_H * sc))
	var desc_label := _stack_label(desc_text, f_desc_fit, Color(0.86, 0.85, 0.80))
	# AUTOWRAP_ARBITRARY 而不是 WORD_SMART：中文句子没有空格，
	# WORD_SMART 会把整句当成一个「词」，最小宽度就成了整句宽 —— 结果是不换行、
	# 文字直接画到卡面外面（「+2 倍率；本回合成功率降低 15%。」就是这么溢出的）。
	desc_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	desc_label.clip_text = true
	desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	desc_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	desc_label.custom_minimum_size = Vector2(inner_w, int(round(DESC_H * sc)))
	vb.add_child(desc_label)

	# 最下面：词条
	var affix_box := VBoxContainer.new()
	affix_box.add_theme_constant_override("separation", 1)
	affix_box.custom_minimum_size = Vector2(inner_w, int(round(AFFIX_H * sc)))
	affix_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(affix_box)

	# 未知词条 id（旧存档、手写测试数据）时 affix_name 是空串 —— 那就当没词条，
	# 不然卡面会留一个「词条 · 」的空标题，看着像渲染坏了。
	if affix_id != "" and GameData.affix_name(affix_id) != "":
		var affix_title := _stack_label("词条 · " + GameData.affix_name(affix_id), f_affix, UiTheme.C_GOLD)
		affix_box.add_child(affix_title)

		var affix_desc := _stack_label(GameData.affix_short(affix_id), f_affix, Color(0.72, 0.68, 0.54))
		affix_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		affix_desc.custom_minimum_size = Vector2(inner_w, 0)
		affix_box.add_child(affix_desc)

	# ---- 层 3：边框（最上面）----
	# PanelContainer 会把子节点内缩一个边框宽度，卡图正好盖住底边那一条，
	# 所以下边框会消失。这里单独铺一层只画边框，并把四边各外扩 2px 贴回卡边。
	var border := StyleBoxFlat.new()
	border.bg_color = Color(0, 0, 0, 0)
	border.border_color = UiTheme.C_GOLD if is_ace else tint.darkened(0.1)
	border.set_border_width_all(3 if is_ace else 2)
	border.set_corner_radius_all(_corner_px(sc))
	border.draw_center = false

	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", border)
	body.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = -2.0
	frame.offset_top = -2.0
	frame.offset_right = 2.0
	frame.offset_bottom = 2.0

	panel.mouse_entered.connect(_on_card_hover.bind(border, UiTheme.C_GOLD if is_ace else tint.darkened(0.1), true))
	panel.mouse_exited.connect(_on_card_hover.bind(border, UiTheme.C_GOLD if is_ace else tint.darkened(0.1), false))
	panel.gui_input.connect(_on_widget_gui_input.bind(on_click))
	if on_hover.is_valid():
		panel.mouse_entered.connect(on_hover.bind(true))
		panel.mouse_exited.connect(on_hover.bind(false))
	return panel


func make_augment(aug_id: String, on_click: Callable, sc := 1.0) -> Control:
	var aug: Dictionary = GameData.AUGMENTS[aug_id]
	# 缩放：游戏里选天赋用 1.0；图鉴 4 列用 0.84 —— 卡面、字号、间距一起缩，
	# 只缩外框的话字会溢出，只缩字的话卡会太挤。
	var s := clampf(sc, 0.55, 1.4)
	# 颜色按「效果族」而不是 kind：kind 只有规则/牌组/数值/收益四种，
	# 说不出这张卡是防守（护）还是赌命（险）
	var tint := GameData.augment_tone(aug_id)

	# 和卡牌一样的比例（734:1024）竖卡，玩家扫一眼就知道是「卡」
	# 300x418 在 720p 下会贴到底边，压到 285x397 留一口气
	var w := int(round(285.0 * s))
	var h := int(round(float(w) / CARD_RATIO))

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(w, h)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var style := StyleBoxFlat.new()
	style.bg_color = Color("#141B24")
	style.border_color = tint
	style.set_border_width_all(2)
	style.set_corner_radius_all(maxi(8, int(round(14.0 * s))))
	style.set_content_margin_all(maxi(8, int(round(14.0 * s))))
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = maxi(4, int(round(10.0 * s)))
	style.shadow_offset = Vector2(0, 4.0 * s)
	panel.add_theme_stylebox_override("panel", style)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", maxi(3, int(round(5.0 * s))))
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vb)

	# 顶部徽记：一个汉字（护/筹/险/转/返…）配一族颜色。
	# 原来只有「规则 / 牌组 / 数值 / 收益」四五个词，扫一排卡看不出区别。
	var mark_row := HBoxContainer.new()
	mark_row.add_theme_constant_override("separation", maxi(4, int(round(9.0 * s))))
	mark_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(mark_row)

	var mark_box := PanelContainer.new()
	var mk := maxi(28, int(round(44.0 * s)))
	mark_box.custom_minimum_size = Vector2(mk, mk)
	mark_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mark_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mb := StyleBoxFlat.new()
	mb.bg_color = Color(tint.r, tint.g, tint.b, 0.16)
	mb.border_color = tint
	mb.set_border_width_all(1)
	mb.set_corner_radius_all(maxi(6, int(round(9.0 * s))))
	mark_box.add_theme_stylebox_override("panel", mb)
	mark_row.add_child(mark_box)

	var mark_label := _stack_label(GameData.augment_mark(aug_id), maxi(14, int(round(24.0 * s))), tint)
	mark_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mark_box.add_child(mark_label)

	var kind_label := _stack_label(str(UiTheme.KIND_NAMES.get(aug["kind"], "")), maxi(10, int(round(14.0 * s))), tint)
	kind_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark_row.add_child(kind_label)

	var name_label := _stack_label(str(aug["name"]), maxi(15, int(round(26.0 * s))), UiTheme.C_TEXT)
	vb.add_child(name_label)

	var desc_label := _stack_label(str(aug["desc"]), maxi(11, int(round(15.0 * s))), UiTheme.C_TEXT_DIM)
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(desc_label)

	# 牌组类天赋：把会给的卡和它们的描述直接写在卡面上，
	# 不然玩家不知道「血契」是什么牌（用户要求）
	var grants: Array = GameData.augment_grants(aug_id)
	if grants.size() > 0:
		# 固定间距而不是 EXPAND_FILL：一开始用撑满会把「会给这些牌」推到底部，
		# 结果只给 1 张牌的卡（如血洗）中间空一大块，和给 3 张的卡看起来不是一套。
		# 三张卡统一顶部对齐，空白留在底部，才像同一摞牌。
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 12.0 * s)
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(gap)

		var title := _stack_label("会给这些牌：", maxi(10, int(round(13.0 * s))), UiTheme.C_GOLD)
		vb.add_child(title)

		for g in grants:
			var cid := str(g[0])
			var cnt := int(g[1])
			var line := "「%s」×%d" % [GameData.card_name_by_id(cid), cnt] if cnt > 0 \
				else "「%s」" % GameData.card_name_by_id(cid)
			var grant_name := _stack_label(line, maxi(10, int(round(13.0 * s))), UiTheme.C_TEXT_DIM)
			vb.add_child(grant_name)
			var grant_desc := _stack_label(GameData.card_desc_by_id(cid, 1), maxi(10, int(round(13.0 * s))), Color(0.66, 0.64, 0.56))
			grant_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(grant_desc)

	panel.mouse_entered.connect(_on_aug_hover.bind(style, tint, true))
	panel.mouse_exited.connect(_on_aug_hover.bind(style, tint, false))
	panel.gui_input.connect(_on_widget_gui_input.bind(on_click))
	panel.set_meta("card_style", style)   # 外部（overlays）做焦点高亮时要用
	return panel


# ------------------------------------------------------------
#  内部回调
# ------------------------------------------------------------
func _on_card_hover(style: StyleBoxFlat, base: Color, hovered: bool) -> void:
	style.border_color = Color("#FFE59A") if hovered else base


func _on_aug_hover(style: StyleBoxFlat, tint: Color, hovered: bool) -> void:
	style.border_color = Color("#FFE59A") if hovered else tint


func _on_widget_gui_input(event: InputEvent, on_click: Callable) -> void:
	# 有些卡只是「展示用」（比如牌堆详情里的大卡面），传进来的是空 Callable
	if not on_click.is_valid():
		return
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

	var bg := TextureRect.new()
	bg.texture = _art_texture(Color("#3A2820"), w, h, int(round(16.0 * sc)))
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)

	var frame := Panel.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 投影：牌背是纯深色，叠在一起时只看金边分不出前后，加一层影子才有「叠放」的层次
	var frame_style := UiTheme.make_box(Color(0, 0, 0, 0), Color(0.87, 0.72, 0.45, 0.85),
		int(round(16.0 * sc)), 2)
	frame_style.shadow_size = int(round(9.0 * sc))
	frame_style.shadow_color = Color(0, 0, 0, 0.5)
	frame_style.shadow_offset = Vector2(0.0, round(3.0 * sc))
	frame.add_theme_stylebox_override("panel", frame_style)
	root.add_child(frame)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", int(round(4.0 * sc)))
	center.add_child(vb)

	var crest := _stack_label("\u25c6", int(round(54.0 * sc)), Color("#C9A25B"))
	crest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(crest)

	var brand := _stack_label("下　注", int(round(18.0 * sc)), Color(0.80, 0.66, 0.42, 0.92))
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(brand)

	return root
