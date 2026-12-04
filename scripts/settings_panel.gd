extends Control

# 设置面板：既可以作为独立场景（主页入口），也可以作为局内覆盖层（战斗中入口）。
# 两种入口的区别只有两个回调：
#   on_close 空  → 不显示「关闭」，这是独立场景
#   on_home       → 「返回主页」要做什么（局内 = 先确认放弃本局）
# 所有改动立刻落盘（user://settings.cfg）。

const UiTheme = preload("res://scripts/ui_theme.gd")
const Settings = preload("res://scripts/settings.gd")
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


func _build() -> void:
	# 自带压暗底：局内打开时要盖住牌桌
	var bg := PanelContainer.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.02, 0.05, 0.04, 0.985)
	bg.add_theme_stylebox_override("panel", st)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	margin.add_child(vb)

	# ---- 顶栏 ----
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	vb.add_child(top)

	var title := Label.new()
	title.text = "设 置"
	UiTheme.style_title(title)
	top.add_child(title)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	if on_close.is_valid():
		var close := Button.new()
		close.text = "关 闭"
		close.custom_minimum_size = Vector2(120, 40)
		close.pressed.connect(func() -> void: on_close.call())
		top.add_child(close)

	var home := Button.new()
	home.text = "返回主页"
	home.custom_minimum_size = Vector2(130, 40)
	home.add_theme_stylebox_override("normal", UiTheme.make_box(Color("#3A1E18"), Color("#8C3A2A"), 10, 2))
	home.pressed.connect(func() -> void:
		if on_home.is_valid():
			on_home.call())
	top.add_child(home)

	var reset := Button.new()
	reset.text = "恢复默认"
	reset.custom_minimum_size = Vector2(110, 40)
	reset.pressed.connect(_on_reset)
	top.add_child(reset)

	var hint := Label.new()
	hint.text = "改动立刻生效、并且会记住（存在 user://settings.cfg）。"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
	vb.add_child(hint)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)
	_scroll = scroll

	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	_section("手柄")
	_segment("手柄布局", "按手柄上的 A（右边那颗）能不能当确认。选错了 A / B 会对调，看起来就像「A 键没反应」。",
		Settings.PAD_LAYOUTS, Settings.PAD_LAYOUT_NAMES, Settings.pad_layout,
		func(v: String) -> void:
			Settings.pad_layout = v
			Settings.save_to_disk()
			Pad.register())
	_row("确认键", "A 键按下去完全没反应的手柄用这里：点一下，再按手柄上任意一个键，把它设成确认。",
		func() -> Control:
			var b := Button.new()
			b.text = _accept_text()
			b.custom_minimum_size = Vector2(280, 40)
			b.pressed.connect(func() -> void:
				_capturing_accept = true
				b.text = "请按手柄上的任意键…")
			_accept_btn = b
			return b)

	_section("操作手感")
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

	_section("画面")
	_segment("界面缩放", "窗口变大时引擎已经按分辨率等比放大整体界面（任意比例都铺满，不留黑边）；这里只叠个人偏好。",
		Settings.UI_SCALES.keys(), Settings.UI_NAMES, Settings.ui_scale,
		func(v: String) -> void:
			Settings.ui_scale = v
			Settings.save_to_disk()
			Settings.apply_display())
	_segment("窗口大小", "只决定窗口的像素尺寸，界面是矢量的，开大不会糊、只会更清楚。全屏时这一项不起作用。",
		Settings.WINDOW_SIZES.keys(), Settings.WINDOW_SIZE_NAMES, Settings.window_size,
		func(v: String) -> void:
			Settings.window_size = v
			Settings.save_to_disk()
			Settings.apply_display())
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
	_section("声音")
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
	_section("开局")
	_segment("默认难度", "开局选桌时默认高亮这一档；你每次选完也会自动记住。",
		GameData.MODE_ORDER, _mode_names(), Settings.default_mode,
		func(v: String) -> void:
			Settings.default_mode = v
			Profile.mode = v
			Settings.save_to_disk())

	_section("其它")
	_row("新手提示", "所有弹过就不再弹的提示。", func() -> Control:
		var b := Button.new()
		b.text = "重看一遍"
		b.custom_minimum_size = Vector2(140, 36)
		b.pressed.connect(_on_reset_tips)
		return b)

	note = Label.new()
	note.add_theme_font_size_override("font_size", 14)
	note.add_theme_color_override("font_color", Color("#8FE3B0"))
	vb.add_child(note)


func _mode_names() -> Dictionary:
	var out := {}
	for id in GameData.MODE_ORDER:
		out[id] = "%s（%s）" % [
			GameData.mode_name(str(id)),
			"免费" if GameData.mode_fee(str(id)) == 0 else "%d 金" % GameData.mode_fee(str(id))]
	return out


# ------------------------------------------------------------
#  行控件
# ------------------------------------------------------------
func _section(text: String) -> void:
	var label := Label.new()
	label.text = "—— " + text + " ——"
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", UiTheme.C_GOLD_DIM)
	list.add_child(label)


func _row(title: String, desc: String, make_control: Callable) -> void:
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#101A16")
	st.border_color = Color("#2C4438")
	st.set_border_width_all(1)
	st.set_corner_radius_all(10)
	st.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", st)
	list.add_child(panel)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	panel.add_child(rows)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	rows.add_child(head)

	var name_label := Label.new()
	name_label.text = title
	name_label.custom_minimum_size = Vector2(200, 0)
	name_label.add_theme_font_size_override("font_size", 16)
	name_label.add_theme_color_override("font_color", UiTheme.C_TEXT)
	head.add_child(name_label)

	# 标题在左、控件推到右半区：整行 1200 多像素宽，控件要是紧跟标题，
	# 右边会空出一大片，看着像"挤在左边"。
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
		desc_label.add_theme_font_size_override("font_size", 14)
		desc_label.add_theme_color_override("font_color", UiTheme.C_TEXT_DIM)
		desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rows.add_child(desc_label)


func _segment(title: String, desc: String, options: Array, names: Dictionary,
		current: String, on_pick: Callable) -> void:
	_row(title, desc, func() -> Control:
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 12)
		var group := ButtonGroup.new()
		# 按文字宽度定按钮宽：主题给的左右内边距是 14+14，光靠固定最小宽 92
		# 会让「每次都用」这种四字按钮刚好卡满、文字贴到边框上。
		var font := UiTheme.make_font()
		for opt in options:
			var b := Button.new()
			b.text = str(names.get(str(opt), str(opt)))
			b.toggle_mode = true
			b.button_group = group
			var tw := font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			b.custom_minimum_size = Vector2(maxf(96.0, ceilf(tw) + 44.0), 34)
			b.add_theme_font_size_override("font_size", 16)
			b.button_pressed = str(opt) == current
			b.pressed.connect(func() -> void: on_pick.call(str(opt)))
			box.add_child(b)
		return box)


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


func _on_reset_tips() -> void:
	Profile.seen_tips.clear()
	note.text = "新手提示已经重置 —— 下次遇到会重新弹。"


# Esc = 关闭。局内打开时走 on_close（回到牌桌），独立打开时回主页。
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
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
