extends Control

# 设置面板：既可以作为独立场景（主页入口），也可以作为局内覆盖层（战斗中入口）。
# 两种入口的区别只有两个回调：
#   on_close 空  → 不显示「关闭」，这是独立场景
#   on_home       → 「返回主页」要做什么（局内 = 先确认放弃本局）
# 所有改动立刻落盘（user://settings.cfg）。

const UiTheme = preload("res://scripts/ui_theme.gd")
const Settings = preload("res://scripts/settings.gd")
const SwitchCompat = preload("res://scripts/switch_compat.gd")
const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")
const Audio = preload("res://scripts/audio.gd")
const Pad = preload("res://scripts/pad.gd")
const ToggleSwitch = preload("res://scripts/toggle_switch.gd")

var on_close := Callable()
var on_home := Callable()

var list: VBoxContainer
var note: Label
var _scroll: ScrollContainer
var _capturing_accept := false
var _accept_btn: Button = null
var _built := false
var _current_cat := "all"
var _cat_btns: Dictionary = {}
var _cat_nodes: Dictionary = {}
var _active_cat_key := "all"

static var _pending_cat := ""
static var _pending_scroll := -1


func setup(close_cb: Callable, home_cb: Callable) -> void:
	on_close = close_cb
	on_home = home_cb
	_safe_build()


func _ready() -> void:
	if not _built:
		_safe_build()


func _safe_build() -> void:
	if _built:
		return
	_built = true
	Settings.ensure_loaded()
	_build()
	if _pending_cat != "" or _pending_scroll >= 0:
		var restore_cat := _pending_cat
		var restore_scroll := _pending_scroll
		_pending_cat = ""
		_pending_scroll = -1
		if restore_cat != "" and restore_cat != "all":
			_select_category(restore_cat)
		if restore_scroll >= 0 and _scroll != null:
			var apply_scroll := func() -> void:
				if is_instance_valid(_scroll):
					_scroll.scroll_vertical = restore_scroll
			apply_scroll.call_deferred()


func _build() -> void:
	_cat_btns.clear()
	_cat_nodes.clear()
	_active_cat_key = "all"

	# 自带压暗底：局内打开时要盖住牌桌
	var bg := PanelContainer.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var st := StyleBoxFlat.new()
	st.bg_color = UiTheme.c("panel_deep", Color(0.02, 0.05, 0.04, 0.97))
	bg.add_theme_stylebox_override("panel", st)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	# 居中限定最大宽度（大屏不再拉成通天横条）
	var center_wrap := CenterContainer.new()
	center_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(center_wrap)

	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 16)
	shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_wrap.add_child(shell)

	var sync_shell := func() -> void:
		var avail_w := maxf(680.0, margin.size.x - 72.0)
		var avail_h := maxf(480.0, margin.size.y - 50.0)
		shell.custom_minimum_size = Vector2(minf(avail_w, 1140.0), avail_h)
	margin.resized.connect(sync_shell)
	sync_shell.call_deferred()

	# ---- 顶栏 ----
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	shell.add_child(top)

	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 2)
	top.add_child(title_box)

	var title := Label.new()
	title.text = "设 置"
	title.add_theme_font_override("font", UiTheme.make_font(true))
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	title_box.add_child(title)

	var hint := Label.new()
	hint.text = "改动即时生效并自动保存（user://settings.cfg）"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	title_box.add_child(hint)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	if on_close.is_valid():
		var close := Button.new()
		close.text = "关 闭"
		close.custom_minimum_size = Vector2(116, 42)
		close.add_theme_stylebox_override("normal", UiTheme.make_box(Color(0.06, 0.14, 0.11, 0.95), UiTheme.C_GOLD_DIM, 11, 1))
		close.add_theme_stylebox_override("hover", UiTheme.make_box(Color(0.10, 0.22, 0.17, 0.98), UiTheme.C_GOLD_HI, 11, 1))
		close.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
		close.pressed.connect(func() -> void: on_close.call())
		top.add_child(close)

	var home := Button.new()
	home.text = "返回主页"
	home.custom_minimum_size = Vector2(124, 42)
	var home_r := int(UiTheme.v("btn_radius", 11))
	var home_norm := UiTheme.make_box(UiTheme.c("cta_bg", Color("#7D1F19")), UiTheme.c("cta_border", Color("#DFB45A")), home_r, 1)
	home_norm.shadow_color = UiTheme.c("cta_shadow", Color("#3D0C09"))
	home_norm.shadow_offset = Vector2(0, 3)
	var home_hov := UiTheme.make_box(UiTheme.c("cta_hover", Color("#A82720")), UiTheme.c("accent_hi", Color("#F7E2A4")), home_r, 1)
	home_hov.shadow_color = UiTheme.c("cta_shadow", Color("#3D0C09"))
	home_hov.shadow_offset = Vector2(0, 3)
	home.add_theme_stylebox_override("normal", home_norm)
	home.add_theme_stylebox_override("hover", home_hov)
	home.add_theme_color_override("font_color", Color("#FFF4E0"))
	home.pressed.connect(func() -> void:
		if on_home.is_valid():
			on_home.call())
	top.add_child(home)

	var reset := Button.new()
	reset.text = "恢复默认"
	reset.custom_minimum_size = Vector2(112, 42)
	reset.add_theme_stylebox_override("normal", UiTheme.make_box(Color(0.05, 0.09, 0.07, 0.92), UiTheme.C_PANEL_EDGE, 11, 1))
	reset.add_theme_stylebox_override("hover", UiTheme.make_box(Color(0.09, 0.16, 0.13, 0.96), UiTheme.C_GOLD_DIM, 11, 1))
	reset.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	reset.pressed.connect(_on_reset)
	top.add_child(reset)

	# ---- 主体双栏（左分类导航 + 右分组列表）----
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 20)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_child(body)

	var nav_panel := PanelContainer.new()
	nav_panel.custom_minimum_size = Vector2(196, 0)
	nav_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var nav_sb := UiTheme.make_box(Color(0.028, 0.062, 0.050, 0.92), Color(0.12, 0.24, 0.19, 0.85), 14, 1)
	nav_sb.set_content_margin_all(12)
	nav_panel.add_theme_stylebox_override("panel", nav_sb)
	body.add_child(nav_panel)

	var nav_vb := VBoxContainer.new()
	nav_vb.add_theme_constant_override("separation", 6)
	nav_panel.add_child(nav_vb)

	var nav_hdr := Label.new()
	nav_hdr.text = "分类导航"
	nav_hdr.add_theme_font_size_override("font_size", 12)
	nav_hdr.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	nav_vb.add_child(nav_hdr)

	var cats := [
		["all", "✦  全部设置"],
		["feel", "⚡  操作手感"],
		["display", "🖥  画面显示"],
		["audio", "🔊  声音音效"],
		["pad", "🎮  手柄控制"],
		["other", "🎲  开局与其它"],
	]
	for item in cats:
		var ck: String = item[0]
		var b := Button.new()
		b.text = item[1]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 40)
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect(func() -> void: _select_category(ck))
		nav_vb.add_child(b)
		_cat_btns[ck] = b

	var nav_sp := Control.new()
	nav_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav_vb.add_child(nav_sp)

	note = Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 13)
	note.add_theme_color_override("font_color", Color("#8FE3B0"))
	nav_vb.add_child(note)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	_scroll = scroll

	var list_pad := MarginContainer.new()
	list_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_pad.add_theme_constant_override("margin_right", 8)
	scroll.add_child(list_pad)

	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_pad.add_child(list)

	_section("手柄", "pad")
	_segment("按键图标", "提示条显示的按键符号风格（自动识别会按手柄厂商区分 Xbox / PlayStation / Switch）。",
		Settings.PAD_GLYPHS, Settings.PAD_GLYPH_NAMES, Settings.pad_glyph,
		func(v: String) -> void:
			Settings.pad_glyph = v
			Settings.save_to_disk()
			Pad.register())
	_segment("确认 / 取消", "默认：Xbox / PS 用下键（A/×）确认，Switch 用右键（A）确认；习惯 PS 日版 ○ 确认可选右键。",
		Settings.PAD_LAYOUTS, Settings.PAD_LAYOUT_NAMES, Settings.pad_layout,
		func(v: String) -> void:
			Settings.pad_layout = v
			Settings.save_to_disk()
			Pad.register())
	_segment("手柄震动", "出牌、爆牌与战斗结算时的轻度震动反馈。",
		["on", "off"], {"on": "开", "off": "关"}, "on" if Settings.pad_vibration else "off",
		func(v: String) -> void:
			Settings.pad_vibration = (v == "on")
			Settings.save_to_disk()
			if Settings.pad_vibration:
				Pad.vibrate(0.25, 0.15, 0.08))
	_row("确认键", "仅当默认确认键完全没反应时使用：点一下，再按手柄上任意一个键设为确认。",
		func() -> Control:
			var b := Button.new()
			b.text = _accept_text()
			b.custom_minimum_size = Vector2(260, 38)
			b.pressed.connect(func() -> void:
				_capturing_accept = true
				b.text = "请按手柄上的任意键…")
			_accept_btn = b
			return b)

	_section("操作手感", "feel")
	_segment("演出速度", "骰子、飞卡、飘字、落位这些重复演出的快慢。（收手结算和撤离点不受影响）",
		Settings.SPEEDS.keys(), Settings.SPEED_NAMES, Settings.speed,
		func(v: String) -> void:
			Settings.speed = v
			Settings.save_to_disk())
	_segment("骰子动画", "押 1 是 90%，没什么悬念。",
		Settings.DICE_MODES, Settings.DICE_NAMES, Settings.dice,
		func(v: String) -> void:
			Settings.dice = v
			Settings.save_to_disk())
	_slider("爆牌暂停", "爆掉之后停多久再继续。", 0.2, 1.5, 0.05, Settings.bust_pause,
		func(v: float) -> void:
			Settings.bust_pause = v
			Settings.save_to_disk())
	_toggle("悬停预览", "鼠标停在手牌上时，底部显示「打之前 → 打之后」。",
		Settings.hover_preview,
		func(v: bool) -> void:
			Settings.hover_preview = v
			Settings.save_to_disk())
	_toggle("成功率图标", "在成功率旁边加 ✓ / ! / ✗ —— 只靠颜色区分对色弱玩家不友好。",
		Settings.rate_icons,
		func(v: bool) -> void:
			Settings.rate_icons = v
			Settings.save_to_disk())
	_segment("战斗日志", "打久了每张牌一行会淹没重要信息。",
		Settings.LOG_MODES, Settings.LOG_NAMES, Settings.log_detail,
		func(v: String) -> void:
			Settings.log_detail = v
			Settings.save_to_disk())

	_section("画面显示", "display")
	_segment("界面主题", "切换整体配色与牌桌风格（黑金沙龙 / 哥特星盘）。",
		Settings.THEME_MODES, Settings.THEME_NAMES, Settings.theme,
		func(v: String) -> void:
			Settings.theme = v
			Settings.apply_theme()
			Settings.save_to_disk()
			_on_theme_changed())
	_segment("界面缩放", "窗口变大时引擎已经按分辨率等比放大整体界面（任意比例都铺满，不留黑边）；这里只叠个人偏好。",
		Settings.UI_SCALES.keys(), Settings.UI_NAMES, Settings.ui_scale,
		func(v: String) -> void:
			Settings.ui_scale = v
			Settings.save_to_disk()
			Settings.apply_scale())
	if not SwitchCompat.is_switch_mode():
		_segment("窗口大小", "只决定窗口的像素尺寸，界面是矢量的，开大不会糊、只会更清楚。全屏时这一项不起作用。",
			Settings.WINDOW_SIZES.keys(), Settings.WINDOW_SIZE_NAMES, Settings.window_size,
			func(v: String) -> void:
				Settings.window_size = v
				Settings.save_to_disk()
				Settings.apply_display(true))
		# 「设计基准」= 界面按多大的画布排版。窗口 / 基准 = 最终缩放比例：
		# 窗口 1920 + 基准 1280 → 1.5 倍（元素变大）；窗口 1920 + 基准 1920 → 1.0 倍（尺寸不变、一屏更多）。
		# 两个方向都合法，所以给玩家选，而不是替他想。
		_segment("设计基准", "界面按多大的画布排版：基准比窗口小，界面就整体放大；基准和窗口一样大，元素保持原尺寸、一屏装下更多。「自动」= 窗口到 2560×1440 才换 1080p 基准。",
			Settings.BASE_SIZES.keys(), Settings.BASE_NAMES, Settings.ui_base,
			func(v: String) -> void:
				Settings.ui_base = v
				Settings.save_to_disk()
				Settings.apply_scale())
		_toggle("全屏", "按桌面分辨率铺满；远程桌面/虚拟机里如果切了没画面，关掉即可回到窗口。",
			Settings.fullscreen,
			func(v: bool) -> void:
				Settings.fullscreen = v
				Settings.save_to_disk()
				Settings.apply_display())
	# 卡面镭射：学 Balatro 的 2D 加色层。正式版统一平滑箔面，只给一个总开关
	_toggle("卡面镭射", "所有卡面叠一层缓慢扫过的平滑全息箔（加色，不影响文字）。强度、光带密度和流速在镭射工坊里调。",
		Settings.foil == "on",
		func(v: bool) -> void:
			Settings.foil = "on" if v else "off"
			Settings.save_to_disk())
	_section("声音音效", "audio")
	_toggle("音效", "掷骰、出牌、收手、爆牌、抽牌、下注、受伤这些短音效。全部是代码合成的，不是素材文件。",
		Settings.sfx,
		func(v: bool) -> void:
			Settings.sfx = v
			Audio.apply_volumes()
			Settings.save_to_disk())
	_slider_pct("音效音量", "所有音效统一音量，改完立刻生效。", 0.0, 1.0, 0.05, Settings.sfx_volume,
		func(v: float) -> void:
			Settings.sfx_volume = v
			Audio.apply_volumes()
			Settings.save_to_disk())
	_toggle("音乐", "背景音乐，整首循环。菜单、战斗、卡店之间切换不会中断。",
		Settings.music,
		func(v: bool) -> void:
			Settings.music = v
			Settings.save_to_disk()
			_music_sync())
	_slider_pct("音乐音量", "背景音乐独立音量。默认比音效轻，免得盖住反馈音。",
		0.0, 1.0, 0.05, Settings.music_volume,
		func(v: float) -> void:
			Settings.music_volume = v
			Audio.apply_volumes()
			Settings.save_to_disk())
	_section("开局与其它", "other")
	_segment("默认难度", "开局选桌时默认高亮这一档；你每次选完也会自动记住。",
		GameData.MODE_ORDER, _mode_names(), Settings.default_mode,
		func(v: String) -> void:
			Settings.default_mode = v
			Profile.mode = v
			Settings.save_to_disk())

	_row("新手提示", "所有弹过就不再弹的提示。", func() -> Control:
		var b := Button.new()
		b.text = "重看一遍"
		b.custom_minimum_size = Vector2(130, 36)
		b.pressed.connect(_on_reset_tips)
		return b)

	_select_category("all")


func _mode_names() -> Dictionary:
	var out := {}
	for id in GameData.MODE_ORDER:
		out[id] = "%s（%s）" % [
			GameData.mode_name(str(id)),
			"免费" if GameData.mode_fee(str(id)) == 0 else "%d 金" % GameData.mode_fee(str(id))]
	return out


func _select_category(cat: String) -> void:
	_current_cat = cat
	for ck in _cat_btns:
		var b: Button = _cat_btns[ck]
		var active: bool = str(ck) == cat
		if active:
			var sb := UiTheme.make_box(Color("#2B2310"), UiTheme.C_GOLD, 10, 1)
			sb.border_width_left = 3
			sb.content_margin_left = 12.0
			b.add_theme_stylebox_override("normal", sb)
			b.add_theme_stylebox_override("hover", sb)
			b.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
		else:
			var sb := UiTheme.make_box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 10, 0)
			sb.content_margin_left = 12.0
			var hsb := UiTheme.make_box(Color(0.08, 0.16, 0.13, 0.7), Color(0.87, 0.71, 0.35, 0.25), 10, 1)
			hsb.content_margin_left = 12.0
			b.add_theme_stylebox_override("normal", sb)
			b.add_theme_stylebox_override("hover", hsb)
			b.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)

	for ck in _cat_nodes:
		var vis: bool = (cat == "all") or (str(ck) == cat)
		for n in _cat_nodes[ck]:
			(n as Control).visible = vis
	if _scroll != null:
		_scroll.scroll_vertical = 0


# ------------------------------------------------------------
#  行控件（黑金沙龙卡片 + 连体胶囊分段器 + 读数徽章）
# ------------------------------------------------------------
func _register_cat_node(node: Control) -> void:
	if not _cat_nodes.has(_active_cat_key):
		_cat_nodes[_active_cat_key] = []
	_cat_nodes[_active_cat_key].append(node)


func _section(text: String, cat_key := "other") -> void:
	_active_cat_key = cat_key
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	list.add_child(row)
	_register_cat_node(row)

	var bar := ColorRect.new()
	bar.color = UiTheme.C_GOLD
	bar.custom_minimum_size = Vector2(4, 18)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)

	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UiTheme.make_font(true))
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	row.add_child(label)

	var line := ColorRect.new()
	line.color = Color(0.87, 0.71, 0.35, 0.20)
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(line)


func _row(title: String, desc: String, make_control: Callable) -> void:
	var panel := PanelContainer.new()
	var st := UiTheme.make_box(Color(0.038, 0.078, 0.064, 0.94), Color(0.14, 0.27, 0.21, 0.90), 12, 1)
	st.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", st)
	list.add_child(panel)
	_register_cat_node(panel)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	panel.add_child(rows)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	rows.add_child(head)

	var name_label := Label.new()
	name_label.text = title
	name_label.custom_minimum_size = Vector2(140, 0)
	name_label.add_theme_font_override("font", UiTheme.make_font(true))
	name_label.add_theme_font_size_override("font_size", 15)
	name_label.add_theme_color_override("font_color", UiTheme.C_TEXT)
	head.add_child(name_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(spacer)

	var control: Control = make_control.call()
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(control)

	if desc != "":
		var desc_label := Label.new()
		desc_label.text = desc
		desc_label.add_theme_font_size_override("font_size", 13)
		desc_label.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
		desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rows.add_child(desc_label)


func _segment(title: String, desc: String, options: Array, names: Dictionary,
		current: String, on_pick: Callable) -> void:
	_row(title, desc, func() -> Control:
		# 连体黑金胶囊底座
		var tray := PanelContainer.new()
		var tray_sb := UiTheme.make_box(UiTheme.c("panel_deep", Color("#060E0B")), UiTheme.c("panel_edge", Color("#1F3D30")), int(UiTheme.v("panel_radius", 10)), 1)
		tray_sb.set_content_margin_all(3)
		tray.add_theme_stylebox_override("panel", tray_sb)

		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		tray.add_child(box)

		var group := ButtonGroup.new()
		var font := UiTheme.make_font()
		var btn_norm := UiTheme.make_box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 8, 0)
		var btn_hov := UiTheme.make_box(Color(0.10, 0.20, 0.16, 0.8), Color(0.87, 0.71, 0.35, 0.35), 8, 1)
		var btn_on := UiTheme.make_box(Color("#2D2410"), UiTheme.C_GOLD, 8, 1)

		for opt in options:
			var b := Button.new()
			b.text = str(names.get(str(opt), str(opt)))
			b.toggle_mode = true
			b.button_group = group
			var tw := font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			b.custom_minimum_size = Vector2(maxf(74.0, ceilf(tw) + 28.0), 32)
			b.add_theme_font_size_override("font_size", 14)
			b.add_theme_stylebox_override("normal", btn_norm)
			b.add_theme_stylebox_override("hover", btn_hov)
			b.add_theme_stylebox_override("pressed", btn_on)
			b.add_theme_stylebox_override("hover_pressed", btn_on)
			b.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
			b.add_theme_color_override("font_hover_color", UiTheme.C_TEXT)
			b.add_theme_color_override("font_pressed_color", UiTheme.C_GOLD_HI)
			b.button_pressed = str(opt) == current
			b.pressed.connect(func() -> void: on_pick.call(str(opt)))
			box.add_child(b)
		return tray)


func _toggle(title: String, desc: String, value: bool, on_change: Callable) -> void:
	_row(title, desc, func() -> Control:
		var sw := ToggleSwitch.new()
		sw.on = value
		sw.toggled.connect(func(v: bool) -> void: on_change.call(v))
		return sw)


func _slider(title: String, desc: String, lo: float, hi: float, step: float,
		value: float, on_change: Callable) -> void:
	_row(title, desc, func() -> Control:
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 10)
		var s := HSlider.new()
		s.min_value = lo
		s.max_value = hi
		s.step = step
		s.value = value
		s.custom_minimum_size = Vector2(240, 32)
		var val := Label.new()
		val.text = "%.2f 秒" % value
		val.custom_minimum_size = Vector2(80, 0)
		val.add_theme_font_size_override("font_size", 16)
		val.add_theme_color_override("font_color", UiTheme.C_GOLD)
		s.value_changed.connect(func(v: float) -> void:
			val.text = "%.2f 秒" % v
			on_change.call(v))
		box.add_child(s)
		box.add_child(val)
		return box)


func _slider_pct(title: String, desc: String, lo: float, hi: float, step: float,
		value: float, on_change: Callable) -> void:
	_row(title, desc, func() -> Control:
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 10)
		var s := HSlider.new()
		s.min_value = lo
		s.max_value = hi
		s.step = step
		s.value = value
		s.custom_minimum_size = Vector2(240, 32)
		var val := Label.new()
		val.text = "%d%%" % int(round(value * 100.0))
		val.custom_minimum_size = Vector2(60, 0)
		val.add_theme_font_size_override("font_size", 16)
		val.add_theme_color_override("font_color", UiTheme.C_GOLD)
		s.value_changed.connect(func(v: float) -> void:
			val.text = "%d%%" % int(round(v * 100.0))
			on_change.call(v))
		box.add_child(s)
		box.add_child(val)
		return box)


# 音乐的开关不只是音量：关掉时要把播放器停掉（省一条解码流），
# 打开时要重新 play。音乐是 autoload，测试里可能不存在，所以走 get_node_or_null。
func _music_sync() -> void:
	Audio.apply_volumes()
	var m := get_node_or_null("/root/Music")
	if m != null:
		m.apply_settings()


func _on_reset() -> void:
	Settings.reset_to_defaults()
	Settings.apply_display()
	for child in get_children():
		child.queue_free()
	_built = false
	_safe_build()
	note.text = "已经恢复默认。"


func _on_theme_changed() -> void:
	_pending_cat = _current_cat
	_pending_scroll = _scroll.scroll_vertical if _scroll != null else 0
	var tree := get_tree()
	if tree == null:
		return
	var cur := tree.current_scene
	if cur != null and cur.scene_file_path.ends_with("settings.tscn"):
		tree.reload_current_scene()
		return
	for child in get_children():
		child.queue_free()
	_built = false
	_safe_build()
	if cur != null:
		var felt: Variant = cur.get("table_felt")
		if felt is Control and is_instance_valid(felt):
			(felt as Control).queue_redraw()


func _on_reset_tips() -> void:
	Profile.seen_tips.clear()
	note.text = "新手提示已经重置 —— 下次遇到会重新弹。"


# Esc / B·○ / START = 关闭。局内打开时走 on_close（回到牌桌），独立打开时回主页。
func _unhandled_input(event: InputEvent) -> void:
	if not (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pad_menu")):
		return
	get_viewport().set_input_as_handled()
	if on_close.is_valid():
		on_close.call()
	elif on_home.is_valid():
		on_home.call()


# ------------------------------------------------------------
#  手柄确认键捕获
# ------------------------------------------------------------
# 有些手柄的 A 键根本不产生手柄事件（自检里其它键全有、唯独 button 0 没有），
# 那种手柄按什么都没法确认。这里让玩家按一个「实测有反应」的键存下来。
func _accept_text() -> String:
	if Settings.pad_accept_button < 0:
		return "跟随布局（点这里按一个键）"
	return "button %d（点这里重设）" % Settings.pad_accept_button


func _input(event: InputEvent) -> void:
	if not _capturing_accept:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		_capturing_accept = false
		if _accept_btn != null and is_instance_valid(_accept_btn):
			_accept_btn.text = _accept_text()
		get_viewport().set_input_as_handled()
		return
	var jb := event as InputEventJoypadButton
	if jb == null or not jb.pressed:
		return
	Settings.pad_accept_button = jb.button_index
	Settings.save_to_disk()
	Pad.register()
	_capturing_accept = false
	if _accept_btn != null and is_instance_valid(_accept_btn):
		_accept_btn.text = _accept_text()
	get_viewport().set_input_as_handled()
