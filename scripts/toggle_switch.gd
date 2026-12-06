extends Control

# 自绘开关。
#
# 为什么不用 CheckButton：它是「文字 + 引擎自带图标」，图标形状（胶囊画在哪、
# 圆点多大）由引擎固定，主题只能换颜色换不了形状 —— 在这个暗金主题里它看起来
# 像从系统弹窗里抠出来的零件（玩家原话：设置里的按钮都很挤）。生成两张
# checked/unchecked 贴图塞进主题也能做，但那样尺寸、描边、悬停全都不可控。
# 这里 60 行换一个和主题完全同色的开关，点一下 0.12 秒滑过去。

const UiTheme = preload("res://scripts/ui_theme.gd")

signal toggled(on: bool)

const TRACK_OFF := Color("#1B2823")
const TRACK_ON := Color("#2E4A2F")
const EDGE_OFF := Color("#3A5446")
const EDGE_ON := Color("#C9A25B")
const KNOB_OFF := Color("#7C8880")
const KNOB_ON := Color("#E3C98F")
const KNOB_SHADOW := Color(0, 0, 0, 0.45)

var on := false
var _t := 0.0          # 0 = 关，1 = 开；中间值是动画过程
var _box := StyleBoxFlat.new()


func _ready() -> void:
	custom_minimum_size = Vector2(56, 30)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	_t = 1.0 if on else 0.0
	_box.set_border_width_all(1)
	_box.set_corner_radius_all(int(custom_minimum_size.y * 0.5))


func set_on(v: bool, animate := false) -> void:
	on = v
	var target := 1.0 if on else 0.0
	if not animate:
		_t = target
		queue_redraw()
		return
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_method(_set_t, _t, target, 0.12)


func _set_t(v: float) -> void:
	_t = v
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var r := h * 0.5
	var off_bg: Color = UiTheme.c("panel_card", TRACK_OFF).lightened(0.06)
	var on_bg: Color = UiTheme.c("toggle_on_bg", TRACK_ON)
	var off_edge: Color = UiTheme.c("panel_edge", EDGE_OFF)
	var on_edge: Color = UiTheme.c("accent", EDGE_ON)
	var off_knob: Color = UiTheme.c("text_dim", KNOB_OFF)
	var on_knob: Color = UiTheme.c("accent_hi", KNOB_ON)
	_box.bg_color = off_bg.lerp(on_bg, _t)
	_box.border_color = off_edge.lerp(on_edge, _t)
	draw_style_box(_box, Rect2(Vector2.ZERO, size))
	var kr := r - 4.0
	var kx := lerpf(r, w - r, _t)
	draw_circle(Vector2(kx, r + 1.0), kr, KNOB_SHADOW, true, -1.0, true)
	draw_circle(Vector2(kx, r), kr, off_knob.lerp(on_knob, _t), true, -1.0, true)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			on = not on
			set_on(on, true)
			toggled.emit(on)
			accept_event()
