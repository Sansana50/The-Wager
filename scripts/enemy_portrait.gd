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
	var ts := str(UiTheme.v("table_style", "salon"))
	if ts == "genshin":
		return _make_genshin_portrait(opp, w, h)
	if ts == "ukiyo":
		return _make_ukiyo_portrait(opp, w, h)
	if ts == "astrolabe":
		return _make_astrolabe_portrait(opp, w, h)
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
	var head := "%s　·　%s\n" % [GameData.opponent_name(opp), GameData.TIER_NAMES[tier - 1]]
	return head + str(opp.get("desc", "")) + "\n" + "　".join(facts)


static func _make_ukiyo_portrait(opp: Dictionary, w: float, h: float) -> Control:
	var id := GameData.opponent_id(opp)
	var tier := clampi(int(opp.get("tier", 1)), 1, 3)
	var accent := UiTheme.c("accent", Color("#D9A441"))
	var accent_hi := UiTheme.c("accent_hi", Color("#FFEAC2"))
	var ring_col := "#D93829" if tier == 3 else ("#4E86C8" if tier == 2 else "#D9A441")

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(w, h)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiTheme.make_box(Color("#1A0B09"), accent, 6, 2)
	sb.set_content_margin_all(2)
	panel.add_theme_stylebox_override("panel", sb)

	# 按对手 ID 挑选妖面造型（狐面 / 般若 / 提灯 / 狂骨）
	var face_svg := ""
	if id in ["cheater", "jinx", "mirror", "duo"]:
		# 狐面（白狐金纹 + 朱红眼角）
		face_svg = """<path d="M24,22 L34,42 L62,42 L72,22 L76,56 Q48,88 20,56 Z" fill="#F2E4C8" stroke="%s" stroke-width="2.2"/>
  <path d="M26,48 L42,54 L30,58 Z" fill="#D93829"/>
  <path d="M70,48 L54,54 L66,58 Z" fill="#D93829"/>
  <path d="M40,66 L48,74 L56,66" fill="none" stroke="#D93829" stroke-width="2.5"/>""" % ring_col
	elif id in ["boss", "madman", "corroder", "rake"]:
		# 般若鬼面（双角 + 獠牙）
		face_svg = """<path d="M26,34 L18,12 L38,26 Z" fill="#D93829" stroke="#FFEAC2" stroke-width="1.8"/>
  <path d="M70,34 L78,12 L58,26 Z" fill="#D93829" stroke="#FFEAC2" stroke-width="1.8"/>
  <path d="M24,38 Q48,22 72,38 L68,74 Q48,88 28,74 Z" fill="#3D120F" stroke="%s" stroke-width="2.4"/>
  <path d="M31,46 L44,52 L34,56 Z" fill="#FFEAC2"/>
  <path d="M65,46 L52,52 L62,56 Z" fill="#FFEAC2"/>
  <path d="M35,68 Q48,60 61,68" fill="none" stroke="#FFEAC2" stroke-width="2.4"/>""" % ring_col
	else:
		# 提灯小鬼 / 鬼簿书生（和风斗笠鬼面）
		face_svg = """<path d="M14,36 Q48,14 82,36 Z" fill="#2A1812" stroke="%s" stroke-width="2.2"/>
  <circle cx="48" cy="58" r="22" fill="#24100E" stroke="#D9A441" stroke-width="2"/>
  <circle cx="40" cy="54" r="3.5" fill="#FFEAC2"/>
  <circle cx="56" cy="54" r="3.5" fill="#FFEAC2"/>
  <path d="M38,67 Q48,73 58,67" fill="none" stroke="#D93829" stroke-width="2.4"/>""" % ring_col

	var tier_txt: String = GameData.TIER_NAMES[tier - 1]
	var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="96" height="112" viewBox="0 0 96 112">
  <rect x="2" y="2" width="92" height="108" rx="4" fill="#140A08"/>
  <circle cx="48" cy="48" r="32" fill="%s" fill-opacity="0.16" stroke="%s" stroke-width="1.2" stroke-opacity="0.55"/>
  %s
  <rect x="10" y="90" width="76" height="16" rx="2" fill="#2B0E0B" stroke="#D9A441" stroke-width="1"/>
  <text x="48" y="102" text-anchor="middle" font-size="10" font-weight="bold" fill="#FFEAC2" font-family="Microsoft YaHei, sans-serif">%s</text>
</svg>""" % [ring_col, ring_col, face_svg, tier_txt]

	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var img := Image.new()
	if img.load_svg_from_string(svg, 1.0) == OK:
		tr.texture = ImageTexture.create_from_image(img)
	panel.add_child(tr)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return panel


static func _make_astrolabe_portrait(opp: Dictionary, w: float, h: float) -> Control:
	var id := GameData.opponent_id(opp)
	var tier := clampi(int(opp.get("tier", 1)), 1, 3)
	var accent := UiTheme.c("accent", Color("#E3C98F"))
	var ring_col := "#B07CE8" if tier == 3 else ("#5BAEFF" if tier == 2 else "#E3C98F")

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(w, h)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiTheme.make_box(Color("#120E1A"), accent, 12, 2)
	sb.set_content_margin_all(2)
	panel.add_theme_stylebox_override("panel", sb)

	var motif_svg := ""
	if id in ["boss", "madman", "corroder", "rake"]:
		# 星冠大祭司（八芒星冠 + 兜帽）
		motif_svg = """<polygon points="48,12 54,28 70,22 60,36 74,46 56,50 48,68 40,50 22,46 36,36 26,22 42,28" fill="%s" fill-opacity="0.24" stroke="#F7E2A4" stroke-width="1.8"/>
  <path d="M26,78 Q48,46 70,78 Z" fill="#1F1630" stroke="#E3C98F" stroke-width="1.8"/>
  <circle cx="48" cy="48" r="7" fill="#F7E2A4"/>""" % ring_col
	elif id in ["cheater", "jinx", "mirror", "duo"]:
		# 双子星灵 / 塔罗面具
		motif_svg = """<path d="M28,28 Q48,18 68,28 L64,66 Q48,80 32,66 Z" fill="#1E1630" stroke="%s" stroke-width="2.0"/>
  <line x1="48" y1="22" x2="48" y2="74" stroke="#E3C98F" stroke-width="1.4" stroke-opacity="0.7"/>
  <polygon points="38,44 42,48 38,52 34,48" fill="#F7E2A4"/>
  <polygon points="58,44 62,48 58,52 54,48" fill="#B07CE8"/>""" % ring_col
	else:
		# 兜帽星象师（新月 + 圣环）
		motif_svg = """<path d="M24,78 Q28,28 48,22 Q68,28 72,78 Z" fill="#1B142B" stroke="%s" stroke-width="2.0"/>
  <circle cx="48" cy="48" r="14" fill="#0E0A16" stroke="#E3C98F" stroke-width="1.6"/>
  <path d="M44,40 A9,9 0 1,0 56,52 A7,7 0 1,1 44,40 Z" fill="#F7E2A4"/>""" % ring_col

	var tier_txt: String = GameData.TIER_NAMES[tier - 1]
	var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="96" height="112" viewBox="0 0 96 112">
  <rect x="2" y="2" width="92" height="108" rx="10" fill="#0F0B18"/>
  <circle cx="48" cy="48" r="34" fill="%s" fill-opacity="0.12" stroke="%s" stroke-width="1.2" stroke-dasharray="4 3"/>
  %s
  <rect x="12" y="90" width="72" height="16" rx="8" fill="#1C142B" stroke="#E3C98F" stroke-width="1"/>
  <text x="48" y="102" text-anchor="middle" font-size="10" font-weight="bold" fill="#F7E2A4" font-family="Microsoft YaHei, sans-serif">%s</text>
</svg>""" % [ring_col, ring_col, motif_svg, tier_txt]

	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var img := Image.new()
	if img.load_svg_from_string(svg, 1.0) == OK:
		tr.texture = ImageTexture.create_from_image(img)
	panel.add_child(tr)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return panel


static func _make_genshin_portrait(opp: Dictionary, w: float, h: float) -> Control:
	var tier := clampi(int(opp.get("tier", 1)), 1, 3)
	var accent := UiTheme.c("accent", Color("#E0B85C"))
	var ring_col := "#F06043" if tier == 3 else ("#49A8E8" if tier == 2 else "#4CD9A4")

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(w, h)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiTheme.make_box(Color("#0D1830"), accent, 12, 2)
	sb.set_content_margin_all(2)
	panel.add_theme_stylebox_override("panel", sb)

	var tier_txt: String = GameData.TIER_NAMES[tier - 1]
	var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="96" height="112" viewBox="0 0 96 112">
  <rect x="2" y="2" width="92" height="108" rx="10" fill="#0B1324"/>
  <circle cx="48" cy="46" r="32" fill="%s" fill-opacity="0.16" stroke="%s" stroke-width="1.6"/>
  <polygon points="48,14 55,39 80,46 55,53 48,78 41,53 16,46 41,39" fill="#FFF0BD" fill-opacity="0.22" stroke="#FFF0BD" stroke-width="1.6"/>
  <circle cx="48" cy="46" r="9" fill="%s" stroke="#FFF0BD" stroke-width="1.5"/>
  <rect x="12" y="90" width="72" height="16" rx="8" fill="#122242" stroke="#E0B85C" stroke-width="1"/>
  <text x="48" y="102" text-anchor="middle" font-size="10" font-weight="bold" fill="#FFF0BD" font-family="Microsoft YaHei, sans-serif">%s</text>
</svg>""" % [ring_col, ring_col, ring_col, tier_txt]

	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var img := Image.new()
	if img.load_svg_from_string(svg, 1.0) == OK:
		tr.texture = ImageTexture.create_from_image(img)
	panel.add_child(tr)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return panel
