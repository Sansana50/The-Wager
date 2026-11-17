extends Control

# ============================================================
#  镭射卡面「原型卡」—— 只用来判断观感，不进游戏主线
#
#  跑法：
#    godot --path godot-m0 holo_proto.tscn                      # 手动玩：鼠标扫，光跟着走
#    godot --path godot-m0 holo_proto.tscn -- shotproto          # 截图（默认 4° 倾斜）
#    godot --path godot-m0 holo_proto.tscn -- shotproto tilt=12  # 截图（12° 倾斜，看"更立体"是什么样）
#    godot --path godot-m0 holo_proto.tscn -- shotproto light=0.25,0.30
#
#  这个场景是**唯一**会打开 CardView.use_foil 的地方；游戏其余部分仍然走
#  烘贴图那条路，原型不认可就直接删这个场景。
# ============================================================

const GameData = preload("res://scripts/game_data.gd")
const CardView = preload("res://scripts/card_view.gd")
const FoilDriver = preload("res://scripts/card_foil_driver.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")

const CARD_ID := "guard"     # 护盘：有词条、蓝框，最容易看出镭射是不是盖住了流派色
const SC := 1.8

var card_control: Control
var style: StyleBoxFlat
var tilt_deg := 4.0
var forced_light := Vector2(-1.0, -1.0)
var captured := false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var want_shot := false
	for a in args:
		var s := str(a)
		if s == "shotproto":
			want_shot = true
		elif s.begins_with("tilt="):
			tilt_deg = float(s.substr(5))
		elif s.begins_with("light="):
			var parts := s.substr(6).split(",")
			if parts.size() == 2:
				forced_light = Vector2(float(parts[0]), float(parts[1]))

	_build_backdrop()
	_add_glow()
	_build_card()
	_build_hint()

	if want_shot:
		_shot.call_deferred()


func _build_backdrop() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#06100C")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# 2D 的 glow：WorldEnvironment + Environment(BG_CANVAS) + hdr_2d。
# 没有这一步，shader 里那些 >1.0 的高光只是被削平成一坨白。
func _add_glow() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_intensity = 0.95
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 0.93
	env.glow_hdr_scale = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	for lv in [2, 3, 4, 5]:
		env.set_glow_level(lv, 0.8)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_card() -> void:
	CardView.use_foil = true
	var view := CardView.new(self)
	var card := GameData.make_card(CARD_ID, 1, "")
	card["affix"] = "tight"          # 给个词条，看词条区的排版会不会被高光影响
	card_control = view.make_card(card, Callable(), Callable(), SC)
	add_child(card_control)
	card_control.pivot_offset = card_control.size * 0.5
	style = card_control.get_meta("card_style", null)
	_center_card()


func _build_hint() -> void:
	var l := Label.new()
	l.text = "原型卡：镭射 + 真光晕（Forward+ / hdr_2d）+ 倾斜 %s°" % str(int(tilt_deg))
	l.add_theme_font_override("font", UiTheme.make_font())
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color("#8FA79B"))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	l.position = Vector2(24, 20)


func _center_card() -> void:
	if card_control == null:
		return
	card_control.position = (size - card_control.size) * 0.5


func _process(_delta: float) -> void:
	if card_control == null:
		return
	if forced_light.x >= 0.0:
		# 截图时钉死光向，别让鼠标位置（截图那一下在窗口角落）决定结果
		if not captured:
			_center_card()
			_apply_tilt(1.0)
		return

	var c := card_control.get_global_rect().get_center()
	var mouse := get_global_mouse_position()
	var span := maxf(1.0, card_control.size.x * 0.5)
	var nx := clampf((mouse.x - c.x) / span, -1.0, 1.0)
	var ny := clampf((mouse.y - c.y) / maxf(1.0, card_control.size.y * 0.5), -1.0, 1.0)
	_apply_tilt(nx)
	# 阴影往反方向偏，卡片才像"从桌面上抬起来"而不是一张平面图
	if style != null:
		style.shadow_offset = Vector2(-nx * 6.0, 3.0 - ny * 3.0)
		style.shadow_size = int(round(10 * SC + absf(nx) * 6.0))


# 2D 里没有真透视：±4° 的真实缩短只有 0.24%（cos 4°），肉眼看不到。
# 所以这里用「面内小旋转 + 横向压缩」做近似 —— 角度越大人越能看出"歪了"。
func _apply_tilt(nx: float) -> void:
	card_control.rotation = deg_to_rad(tilt_deg * 0.35) * nx
	card_control.scale = Vector2(1.0 - absf(nx) * 0.035 * (tilt_deg / 4.0), 1.0)


func _shot() -> void:
	if forced_light.x < 0.0:
		forced_light = Vector2(0.30, 0.34)
	FoilDriver.force_light = forced_light
	_center_card()
	_apply_tilt(1.0)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.06).timeout
	var img := get_viewport().get_texture().get_image()
	var path := "user://shot.png"
	var err := img.save_png(path)
	print("SHOT_SAVED err=", err)
	captured = true
	get_tree().quit()
