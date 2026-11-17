extends Control

# ============================================================
#  镭射卡「原型卡」—— 只用来判断观感，不进游戏主线
#
#  现在是 3D 版：一张真的、有厚度的卡（银色侧边），
#  卡面文字仍由 CardView 渲染后烘成纹理贴上去，所以中文永远清晰。
#
#  跑法：
#    godot --path godot-m0 holo_proto.tscn                        # 手动玩：鼠标扫，卡跟着倾、光跟着走
#    godot --path godot-m0 holo_proto.tscn -- shotproto           # 截图（默认 12° 倾斜）
#    godot --path godot-m0 holo_proto.tscn -- shotproto tilt=4    # 截图（4° 倾斜）
#    godot --path godot-m0 holo_proto.tscn -- shotproto light=0.25,0.30
#
#  这个场景是**唯一**会打开 CardView.use_foil / 3D 卡的地方；游戏其余部分
#  仍然走烘贴图那条路，原型不认可就直接删这两个文件。
# ============================================================

const GameData = preload("res://scripts/game_data.gd")
const CardView = preload("res://scripts/card_view.gd")
const HoloCard3D = preload("res://scripts/holo_card3d.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")

const CARD_ID := "guard"     # 护盘：有词条、蓝框，最容易看出镭射是不是盖住了流派色
const SC := 1.0              # 卡面纹理按 1 倍布局烘，3D 里由相机放大

var card_control: Control
var card3d: Control
var forced_light := Vector2(-1.0, -1.0)
var forced_tilt := -1.0
var captured := false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var want_shot := false
	for a in args:
		var s := str(a)
		if s == "shotproto":
			want_shot = true
		elif s.begins_with("tilt="):
			forced_tilt = float(s.substr(5))
		elif s.begins_with("light="):
			var parts := s.substr(6).split(",")
			if parts.size() == 2:
				forced_light = Vector2(float(parts[0]), float(parts[1]))

	_build_backdrop()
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


func _build_card() -> void:
	CardView.use_foil = false      # 2D 箔面不进这条管线；这里只看 3D 材质
	var view := CardView.new(self)
	var card := GameData.make_card(CARD_ID, 1, "")
	card["affix"] = "tight"        # 给个词条，看词条区在高光下还读不读得清
	card_control = view.make_card(card, Callable(), Callable(), SC)

	card3d = HoloCard3D.new()
	add_child(card3d)
	card3d.bake(card_control, Vector2(CardView.CARD_W, CardView.CARD_H) * SC, 560)
	_center_card()


func _build_hint() -> void:
	var l := Label.new()
	l.text = "原型卡（3D）：箔面 + 双层交叉光栅 + 四芒星 · 鼠标扫过观察反光与倾斜"
	l.add_theme_font_override("font", UiTheme.make_font())
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color("#8FA79B"))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	l.position = Vector2(24, 20)


func _center_card() -> void:
	if card3d == null:
		return
	var w := 430.0
	var h := w / (200.0 / 279.0)
	card3d.size = Vector2(w, h)
	card3d.position = (size - card3d.size) * 0.5


func _process(_delta: float) -> void:
	if card3d == null:
		return
	if forced_light.x >= 0.0:
		card3d.follow_mouse = false
		card3d.set_light_uv(forced_light)
		var t := forced_tilt if forced_tilt >= 0.0 else 12.0
		card3d.set_tilt(Vector2(t / card3d.MAX_TILT_DEG, 0.0))
		_center_card()


func _shot() -> void:
	if forced_light.x < 0.0:
		forced_light = Vector2(0.25, 0.30)
	if forced_tilt < 0.0:
		forced_tilt = 12.0
	_center_card()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.10).timeout
	# 3D 是异步画的：不等到本帧画完，抓到的还是上一帧
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "user://shot.png"
	var err := img.save_png(path)
	print("SHOT_SAVED err=", err, " tilt=", forced_tilt, " light=", forced_light)
	captured = true
	get_tree().quit()
