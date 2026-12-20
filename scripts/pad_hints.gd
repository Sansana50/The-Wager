extends CanvasLayer

# 御三家手柄底部提示条（纯代码绘制徽章）。
#
# 职责：
# 1. 挂载到场景后自动监听输入事件（Pad.observe_input），感知手柄/鼠键切换；
# 2. 仅在手柄模式（Pad.is_pad_mode()）下显示底部提示条，鼠键操作时自动隐藏；
# 3. 按当前品牌（Xbox / PlayStation / Switch）矢量绘制按钮徽章。

const Pad = preload("res://scripts/pad.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")

var _items: Array = []
var _bar: PanelContainer = null
var _row: HBoxContainer = null
var _on_refresh: Callable = Callable(self, "_refresh")


# 纯代码矢量绘制单颗手柄按键徽章（支持 Xbox 字母、PS 几何符号、Switch 字母、肩键/功能键胶囊）
class GlyphBadge extends Control:
	var button_index := -1
	var glyph_brand := ""
	var glyph_data: Dictionary = {}

	func setup(btn: int, brand_override := "") -> void:
		button_index = btn
		glyph_brand = brand_override
		glyph_data = Pad.button_glyph(btn, brand_override)
		var is_pill := str(glyph_data.get("shape", "circle")) == "pill"
		var lbl := str(glyph_data.get("label", ""))
		var w := 24.0
		if is_pill:
			w = maxf(28.0, float(lbl.length()) * 9.0 + 14.0)
		custom_minimum_size = Vector2(w, 24.0)
		queue_redraw()

	func _draw() -> void:
		if glyph_data.is_empty():
			return
		var shape := str(glyph_data.get("shape", "circle"))
		var col: Color = glyph_data.get("color", Color.WHITE)
		var lbl := str(glyph_data.get("label", ""))
		var b := str(glyph_data.get("brand", Pad.BRAND_XBOX))
		var center := size * 0.5
		var r := minf(size.x, size.y) * 0.44

		if shape == "circle":
			var bg_col := Color(0.10, 0.12, 0.15, 0.96)
			if b == Pad.BRAND_NINTENDO:
				bg_col = Color(0.14, 0.15, 0.17, 0.96)
			draw_circle(center, r, bg_col)
			draw_arc(center, r, 0.0, TAU, 24, col, 1.8, true)

			if b == Pad.BRAND_PS:
				_draw_ps_symbol(center, r * 0.48, button_index, col)
			else:
				var font := UiTheme.make_font(true)
				var fsize := 13
				var tsize := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
				var pos := Vector2(center.x - tsize.x * 0.5, center.y + fsize * 0.36)
				draw_string(font, pos, lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)
		else:
			var rect := Rect2(Vector2(1.0, 2.0), size - Vector2(2.0, 4.0))
			draw_rect(rect, Color(0.13, 0.16, 0.19, 0.96), true)
			draw_rect(rect, Color(col.r, col.g, col.b, 0.65), false, 1.3)
			var font := UiTheme.make_font()
			var fsize := 11
			var tsize := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
			var pos := Vector2(center.x - tsize.x * 0.5, center.y + fsize * 0.36)
			draw_string(font, pos, lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)

	func _draw_ps_symbol(c: Vector2, s: float, btn: int, col: Color) -> void:
		var lw := 1.9
		match btn:
			JOY_BUTTON_A: # ×
				draw_line(c + Vector2(-s, -s), c + Vector2(s, s), col, lw, true)
				draw_line(c + Vector2(s, -s), c + Vector2(-s, s), col, lw, true)
			JOY_BUTTON_B: # ○
				draw_arc(c, s, 0.0, TAU, 20, col, lw, true)
			JOY_BUTTON_X: # □
				var r := Rect2(c - Vector2(s, s), Vector2(s * 2.0, s * 2.0))
				draw_rect(r, col, false, lw)
			JOY_BUTTON_Y: # △
				var p1 := c + Vector2(0.0, -s * 1.05)
				var p2 := c + Vector2(s * 1.0, s * 0.85)
				var p3 := c + Vector2(-s * 1.0, s * 0.85)
				draw_polyline(PackedVector2Array([p1, p2, p3, p1]), col, lw, true)


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Pad.is_registered():
		Pad.register()
	Pad.watch_connection()
	_build_ui()
	Pad.subscribe(_on_refresh)
	_refresh()


func _exit_tree() -> void:
	Pad.unsubscribe(_on_refresh)


func _input(event: InputEvent) -> void:
	Pad.observe_input(event)
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if event is InputEventJoypadButton and not (event as InputEventJoypadButton).pressed:
			return
		var vp := get_viewport()
		if vp == null:
			return
		var foc := vp.gui_get_focus_owner()
		if foc == null or not foc.is_visible_in_tree():
			var host := get_parent()
			if host != null:
				# 战斗进行中且无覆盖层弹窗时，手柄由 main._input 直接控制手牌，不抢焦点
				var ov: Variant = host.get("overlay")
				var has_ov := (ov is Control and (ov as Control).visible)
				var combat_obj: Variant = host.get("combat")
				var in_battle := (combat_obj != null and not bool(combat_obj.get("finished")) and not has_ov)
				if not in_battle:
					var root_target: Node = (ov as Node) if has_ov else host
					var sp: Variant = host.get("settings_panel")
					if sp is Control and is_instance_valid(sp) and (sp as Control).visible:
						root_target = sp
					UiTheme.focus_first(root_target)


func set_hints(items: Array) -> void:
	_items = items.duplicate(true)
	_refresh()


func _build_ui() -> void:
	var root_box := MarginContainer.new()
	root_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	root_box.offset_top = -46.0
	root_box.offset_bottom = -8.0
	root_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_box)

	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_box.add_child(cc)

	_bar = PanelContainer.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.06, 0.05, 0.84)
	sb.border_color = Color(0.84, 0.70, 0.38, 0.40)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 5.0
	sb.content_margin_bottom = 5.0
	_bar.add_theme_stylebox_override("panel", sb)
	cc.add_child(_bar)

	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 14)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(_row)


func _refresh() -> void:
	if _bar == null or not is_instance_valid(_bar):
		return
	var show_bar := Pad.is_pad_mode() and not _items.is_empty()
	_bar.visible = show_bar
	if not show_bar:
		return

	for ch in _row.get_children():
		ch.queue_free()

	for entry in _items:
		if not (entry is Array) or entry.size() < 2:
			continue
		var action := StringName(entry[0])
		var desc := str(entry[1])
		var btn := Pad.button_for_action(action)
		if btn < 0 and action == &"pad_nav":
			btn = JOY_BUTTON_DPAD_LEFT
		if btn < 0:
			continue

		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 6)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_row.add_child(item)

		var badge := GlyphBadge.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.setup(btn)
		item.add_child(badge)

		var lbl := Label.new()
		lbl.text = desc
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_override("font", UiTheme.make_font())
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", UiTheme.C_TEXT)
		item.add_child(lbl)


static func attach(parent: Node, items: Array) -> CanvasLayer:
	var script := load("res://scripts/pad_hints.gd") as GDScript
	var hints := script.new() as CanvasLayer
	hints.call("set_hints", items)
	parent.add_child(hints)
	return hints
