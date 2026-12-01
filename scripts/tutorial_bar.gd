extends Control

# 教学局的引导条 + 高亮框。
#
# 整层是全屏透明容器（不吃鼠标），里面两样东西：
#   1. 顶部一条横幅：第几步 / 台词 / 跳过
#   2. 一个金色描边框，追着「这一步该按的控件」走，每帧跟一次位置
#
# 台词本身在 tutorial.gd，这里只负责显示，不判断。

signal skipped

const UiTheme = preload("res://scripts/ui_theme.gd")
const Tutorial = preload("res://scripts/tutorial.gd")

const BAR_H := 88.0
const BAR_SIDE := 56.0
# 用比例锚点而不是固定像素：庄家牌位在上 1/4、手牌在中段，
# 0.30 在 720p 是 y=216（正好在「首战：xxx」那行下面）、1080p 是 y=324，
# 两种分辨率都不压到牌。
const BAR_ANCHOR_Y := 0.30

var _panel: PanelContainer
var _step_label: Label
var _text_label: Label
var _frame: Panel
var _skip_btn: Button
var _target: Control = null
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 240

	# ---- 高亮框先建：它要压在横幅下面 ----
	_frame = Panel.new()
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0, 0, 0, 0)
	fs.border_color = UiTheme.C_GOLD_HI
	fs.set_border_width_all(3)
	fs.set_corner_radius_all(14)
	fs.draw_center = false
	_frame.add_theme_stylebox_override("panel", fs)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# z_index 是相对父节点的（240 之上再加），所以这里只写 1/2。
	# 写 241/242 的话全局会变成 481，反而盖住 Z_OVERLAY(300) 的结算弹窗。
	_frame.z_index = 1
	_frame.visible = false
	add_child(_frame)

	# ---- 顶部横幅 ----
	_panel = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.043, 0.078, 0.063, 0.97)
	st.border_color = UiTheme.C_GOLD
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	st.set_content_margin_all(14)
	_panel.add_theme_stylebox_override("panel", st)
	_panel.anchor_left = 0.0
	_panel.anchor_right = 1.0
	_panel.offset_left = BAR_SIDE
	_panel.offset_right = -BAR_SIDE
	_panel.anchor_top = BAR_ANCHOR_Y
	_panel.anchor_bottom = BAR_ANCHOR_Y
	_panel.offset_top = 0.0
	_panel.offset_bottom = BAR_H
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP   # 横幅本身挡住鼠标，别让点击穿到牌桌
	_panel.z_index = 2
	add_child(_panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	_panel.add_child(hb)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 4)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(left)

	_step_label = Label.new()
	_step_label.add_theme_font_size_override("font_size", 18)
	_step_label.add_theme_color_override("font_color", UiTheme.C_GOLD_HI)
	left.add_child(_step_label)

	_text_label = Label.new()
	_text_label.add_theme_font_size_override("font_size", 15)
	_text_label.add_theme_color_override("font_color", Color("#D8E0D4"))
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.custom_minimum_size = Vector2(0, 0)
	left.add_child(_text_label)

	_skip_btn = Button.new()
	_skip_btn.text = "跳过教学"
	_skip_btn.custom_minimum_size = Vector2(108, 34)
	_skip_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_skip_btn.add_theme_font_size_override("font_size", 14)
	_skip_btn.pressed.connect(func() -> void: skipped.emit())
	hb.add_child(_skip_btn)


# 换一幕：更新标题和台词，并把高亮框挪到新目标上
func show_step(step: int, text: String, target: Control, head := "", total := 0, btn := "跳过教学") -> void:
	var n: int = total if total > 0 else Tutorial.STEP_COUNT
	var ttl: String = head if head != "" else Tutorial.title(step)
	_step_label.text = "教学 %d / %d　·　%s" % [step + 1, n, ttl]
	_skip_btn.text = btn
	_text_label.text = text
	_target = target
	_frame.visible = target != null
	if target != null:
		_follow()


# 手牌重建之后，原来那个控件已经被 free 了 —— 换一个新的指过去
func set_target(target: Control) -> void:
	_target = target
	_frame.visible = target != null
	if target != null:
		_follow()


func _follow() -> void:
	if _target == null or not is_instance_valid(_target):
		_frame.visible = false
		return
	var r := _target.get_global_rect()
	# 外扩 9px：3px 的描边要整个落在控件外面。
	# 只外扩 5px 的话描边会压进卡内边缘 —— 押注卡右上角的「+1」正好在那儿，会被吃掉。
	_frame.size = r.size + Vector2(18, 18)
	_frame.pivot_offset = _frame.size * 0.5
	# 手牌是扇形排的，卡片本身带着几度倾斜。get_global_rect() 给的是未旋转的包围盒，
	# 照着它画的框是立正的、跟卡片错开一个角。角度要单独取出来套在框上。
	# 只取角度不取缩放：描边要跟着卡片转，但厚度不能被摊薄或加粗。
	_frame.rotation = _target_angle()
	_frame.position = global_position + r.get_center() - _frame.size * 0.5


# 角度可能挂在任意一层：手牌的倾斜在卡面板上，押注卡和收手按钮自身没有旋转。
# 顺着第一条子链往下加，取累积角度 —— 子链最多几层，直接循环就够。
func _target_angle() -> float:
	var ang := 0.0
	var node: Node = _target
	var depth := 0
	while node != null and depth < 6:
		if node is Control:
			ang += (node as Control).rotation
		if node.get_child_count() == 0:
			break
		node = node.get_child(0)
		depth += 1
	return ang


func _process(delta: float) -> void:
	if not _frame.visible:
		return
	_t += delta
	_follow()
	# 呼吸：不明显地亮一下，提示「就是这个」
	_frame.modulate.a = 0.55 + 0.35 * (0.5 + 0.5 * sin(_t * 3.4))
