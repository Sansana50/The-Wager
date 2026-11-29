extends Node3D
## 3D 牌桌演出层（正式版 v2，从零写，不复用旧 3D 遗产）。
## 只负责"把数值演成桌上的东西"：金币堆=本金、蓝白堆=保险、筹码柱=筹码、
## 桌中金堆=本局收益、双 d10=判定、铜铃=收手、对面立绘板=敌人。
## Combat 逻辑完全不碰；main.gd 通过公开方法驱动本层。
class_name Battle3DView

const CARD_W := 0.34          # 世界单位：手牌宽（手持感：离镜头近所以小尺寸也有大投影）
const CARD_RATIO := 734.0 / 1024.0
const COIN_R := 0.075         # 金币半径（本金堆是核心视觉，必须醒目）
const COIN_H := 0.028         # 金币厚
const CHIP_R := 0.085
const CHIP_H := 0.026
const COINS_PER_HP := 5       # 1 枚金币 = 5 点本金
const MAX_STACK := 20         # 一堆最多摆这么多枚，超出换"大堆"缩放

var cam: Camera3D
var table_top: MeshInstance3D
var enemy_board: MeshInstance3D       # 敌人立绘板
var enemy_mat: StandardMaterial3D
var bell: MeshInstance3D              # 收手铜铃
var bell_base_y := 0.0
var dice_a: MeshInstance3D            # 十位
var dice_b: MeshInstance3D            # 个位
var dice_lab_a: Label3D
var dice_lab_b: Label3D
var plate: MeshInstance3D             # 倍率铜牌
var plate_lab: Label3D
var ring: MeshInstance3D               # 下注圈

var coin_stacks: Array = []           # 玩家本金金币节点
var dealer_coin_stacks: Array = []    # 敌人本金金币节点
var ins_stacks: Array = []            # 保险蓝白币
var chip_columns: Array = []          # 筹码柱（每根 = Array of MeshInstance3D）
var loot_stack: Array = []            # 桌中收益金堆
var bet_chips: Array = []             # 下注圈里的筹码
var played_quads: Array = []          # 打出的牌（玩家）
var dealer_quads: Array = []          # 庄家牌
var hand_nodes: Array = []            # 手牌quad

var _coin_pool: Array = []
var _tweens: Array = []
var _shown_player_hp := -1
var _shown_dealer_hp := -1
var _shown_ins := -1
var _shown_chips := -1
var _shown_loot := -1
var _rng := RandomNumberGenerator.new()

signal bell_pressed
signal die_clicked


func _ready() -> void:
	_rng.randomize()
	_build_world()


# ---------------------------------------------------------------- 搭建
func _build_world() -> void:
	# 环境：暗赌场
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#060E0B")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#2E4438")
	env.ambient_light_energy = 1.1
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var spot := SpotLight3D.new()
	spot.light_color = Color("#FFD9A0")
	spot.light_energy = 3.4
	spot.spot_angle = deg_to_rad(52.0)
	spot.shadow_enabled = true
	spot.position = Vector3(0, 3.1, 0.2)
	spot.rotation_degrees = Vector3(-78, 0, 0)
	add_child(spot)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color("#7FA08C")
	fill.light_energy = 0.35
	fill.rotation_degrees = Vector3(-50, 20, 0)
	fill.shadow_enabled = false
	add_child(fill)

	cam = Camera3D.new()
	cam.position = Vector3(0, 1.9, 2.4)
	cam.rotation_degrees = Vector3(-22, 0, 0)
	cam.fov = 75.0
	cam.current = true
	add_child(cam)

	# 地板（暗）
	var floor_m := MeshInstance3D.new()
	var fm := PlaneMesh.new()
	fm.size = Vector2(14, 14)
	floor_m.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color("#0A1410")
	fmat.roughness = 0.95
	floor_m.material_override = fmat
	floor_m.position = Vector3(0, 0, 0)
	add_child(floor_m)

	# 赌桌：圆角用 Cylinder 近似（16 边），桌面绿呢 + 木边
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 1.35
	bm.bottom_radius = 1.2
	bm.height = 0.78
	bm.radial_segments = 24
	bm.rings = 1
	base.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("#241408")
	bmat.roughness = 0.7
	base.material_override = bmat
	base.position = Vector3(0, 0.39, 0)
	add_child(base)

	table_top = MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 1.42
	tm.bottom_radius = 1.42
	tm.height = 0.05
	tm.radial_segments = 24
	table_top.mesh = tm
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color("#12362A")
	tmat.roughness = 0.92
	table_top.material_override = tmat
	table_top.position = Vector3(0, 0.80, 0)
	add_child(table_top)

	# 下注圈（金环）：TorusMesh
	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.42
	rm.outer_radius = 0.46
	rm.rings = 48
	ring.mesh = rm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color("#8C6A2A")
	rmat.metallic = 0.8
	rmat.roughness = 0.35
	rmat.emission_enabled = true
	rmat.emission = Color(0.16, 0.10, 0.02)  # 下注圈暗环境里带一点金晕
	rmat.emission_energy_multiplier = 1.3
	ring.material_override = rmat
	ring.position = Vector3(0, 0.83, -0.05)
	add_child(ring)
	self.ring = ring

	# 敌人立绘板（桌对面竖直卡纸板）
	enemy_board = MeshInstance3D.new()
	var qm := PlaneMesh.new()
	qm.size = Vector2(1.00, 1.33)
	qm.orientation = PlaneMesh.FACE_Z  # 关键：默认 FACE_Y（躺平），必须显式竖直，否则只剩一条横带
	enemy_board.mesh = qm
	enemy_mat = StandardMaterial3D.new()
	enemy_mat.albedo_color = Color.WHITE
	enemy_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED  # 立绘照片不受赌场灯光压暗
	enemy_mat.albedo_texture_force_srgb = true  # 关键：不显式设会整板偏青（unshaded 路径不自动 sRGB 解码）
	enemy_mat.emission_enabled = true
	enemy_mat.emission = Color(0.18, 0.16, 0.10)  # unshaded 下 emission 直接叠加，提亮立绘照片
	enemy_mat.emission_energy_multiplier = 1.0
	enemy_mat.roughness = 0.85
	enemy_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	enemy_board.material_override = enemy_mat
	enemy_board.position = Vector3(0, 1.50, -1.00)
	add_child(enemy_board)
	# 立绘支架（细木条）
	var post := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.05, 0.9, 0.05)
	post.mesh = pm
	post.material_override = bmat
	post.position = Vector3(0, 0.9, -1.66)
	add_child(post)

	# 铜铃（收手）：Sphere 半球 + 底座，放在玩家右手前方
	bell = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.20
	sm.radial_segments = 20
	sm.rings = 10
	bell.mesh = sm
	var bellmat := StandardMaterial3D.new()
	bellmat.albedo_color = Color("#B08030")
	bellmat.metallic = 0.9
	bellmat.roughness = 0.3
	bellmat.emission_enabled = true
	bellmat.emission = Color(0.20, 0.13, 0.04)  # 暗场景里金属铜铃自发光才有质感
	bellmat.emission_energy_multiplier = 1.5
	bell.material_override = bellmat
	bell.position = Vector3(0.30, 0.90, 0.85)
	bell_base_y = 0.90
	var bell_area := Area3D.new()
	bell_area.input_ray_pickable = true
	var bcol := CollisionShape3D.new()
	var bs := SphereShape3D.new()
	bs.radius = 0.20
	bcol.shape = bs
	bell_area.add_child(bcol)
	bell.add_child(bell_area)
	bell_area.input_event.connect(_on_bell_input)
	add_child(bell)
	var bell_base := MeshInstance3D.new()
	var bbm := CylinderMesh.new()
	bbm.top_radius = 0.16
	bbm.bottom_radius = 0.19
	bbm.height = 0.04
	bell_base.mesh = bbm
	bell_base.material_override = bellmat
	bell_base.position = Vector3(0.30, 0.855, 0.85)
	add_child(bell_base)

	# 双 d10（下注圈右侧）：两个低模骰子 + Label3D 显示数字
	dice_a = _make_die(Vector3(0.42, 0.89, -0.04))
	dice_b = _make_die(Vector3(0.68, 0.89, 0.04))
	dice_lab_a = _make_die_label()
	dice_lab_b = _make_die_label()
	dice_lab_a.position = Vector3(0.42, 1.02, -0.04)
	dice_lab_b.position = Vector3(0.68, 1.02, 0.04)
	add_child(dice_lab_a)
	add_child(dice_lab_b)
	var da := Area3D.new()
	var dc := CollisionShape3D.new()
	var ds := SphereShape3D.new()
	ds.radius = 0.10
	dc.shape = ds
	da.add_child(dc)
	dice_a.add_child(da)
	da.input_event.connect(_on_die_input)

	# 倍率铜牌（下注圈左前方立着）
	plate = MeshInstance3D.new()
	var plm := BoxMesh.new()
	plm.size = Vector3(0.44, 0.26, 0.03)
	plate.mesh = plm
	var plmat := StandardMaterial3D.new()
	plmat.albedo_color = Color("#6E4A1E")
	plmat.metallic = 0.85
	plmat.roughness = 0.4
	plmat.emission_enabled = true
	plmat.emission = Color(0.22, 0.14, 0.04)
	plmat.emission_energy_multiplier = 1.5
	plate.material_override = plmat
	plate.position = Vector3(-0.72, 0.98, 0.44)
	plate.rotation_degrees = Vector3(-18, 18, 0)
	add_child(plate)
	plate_lab = Label3D.new()
	plate_lab.text = "×1.0"
	plate_lab.font_size = 88
	plate_lab.modulate = Color("#FFE9AE")
	plate_lab.no_depth_test = false
	plate_lab.position = Vector3(-0.72, 1.005, 0.435)
	plate_lab.rotation_degrees = Vector3(-18, 18, 0)
	plate_lab.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	plate_lab.pixel_size = 0.0016
	add_child(plate_lab)


func _make_die(pos: Vector3) -> MeshInstance3D:
	var d := MeshInstance3D.new()
	var m := BoxMesh.new()   # 低模骰子：立方体 + 大倒角感靠材质
	m.size = Vector3(0.15, 0.15, 0.15)
	d.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#EDE4CF")
	mat.roughness = 0.4
	mat.emission_enabled = true
	mat.emission = Color(0.12, 0.11, 0.09)  # 象牙白骰子在暗桌上保持可见
	mat.emission_energy_multiplier = 1.3
	d.material_override = mat
	d.position = pos
	add_child(d)
	return d


func _make_die_label() -> Label3D:
	var l := Label3D.new()
	l.text = "-"
	l.font_size = 72
	l.modulate = Color("#FFE9AE")
	l.pixel_size = 0.004
	return l


# ---------------------------------------------------------------- 驱动接口
func get_camera() -> Camera3D:
	return cam


func set_enemy(id: String) -> void:
	var tex: Texture2D = null
	var path := "res://assets/enemies/%s.png" % id
	if ResourceLoader.exists(path):
		tex = ResourceLoader.load(path) as Texture2D
	if tex != null:
		enemy_mat.albedo_texture = tex
		enemy_mat.albedo_color = Color.WHITE
	else:
		enemy_mat.albedo_texture = null
		enemy_mat.albedo_color = Color("#1A2A22")
	# 站起过渡
	enemy_board.scale = Vector3(1, 0.05, 1)
	var tw := create_tween()
	tw.tween_property(enemy_board, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tweens.append(tw)


func sync_player_hp(hp: int, maxhp: int) -> void:
	if hp == _shown_player_hp:
		return
	var want := clampi(ceili(float(hp) / COINS_PER_HP), 0, MAX_STACK)
	var have := coin_stacks.size()
	if want > have:
		for i in range(want - have):
			_drop_coin(Vector3(-0.85, 0.844 + coin_stacks.size() * COIN_H, 0.55), false)
	elif want < have:
		for i in range(have - want):
			var c: MeshInstance3D = coin_stacks.pop_back()
			_fly_coin_away(c)
	_shown_player_hp = hp


func sync_dealer_hp(hp: int, maxhp: int) -> void:
	if hp == _shown_dealer_hp:
		return
	var want := clampi(ceili(float(hp) / COINS_PER_HP), 0, MAX_STACK)
	var have := dealer_coin_stacks.size()
	if want > have:
		for i in range(want - have):
			_drop_coin(Vector3(0.85, 0.844 + dealer_coin_stacks.size() * COIN_H, -0.95), true)
	elif want < have:
		for i in range(have - want):
			var c: MeshInstance3D = dealer_coin_stacks.pop_back()
			_fly_coin_away(c)
	_shown_dealer_hp = hp


func sync_insurance(v: int) -> void:
	if v == _shown_ins:
		return
	var want := clampi(ceili(float(v) / COINS_PER_HP), 0, MAX_STACK)
	var have := ins_stacks.size()
	if want > have:
		for i in range(want - have):
			_drop_coin(Vector3(-0.62, 0.844 + ins_stacks.size() * COIN_H, 0.62), false, true)
	elif want < have:
		for i in range(have - want):
			var c: MeshInstance3D = ins_stacks.pop_back()
			_fly_coin_away(c)
	_shown_ins = v


func sync_chips(v: int) -> void:
	if v == _shown_chips:
		return
	# 右手边一根柱，最多 9 片
	var want := clampi(v, 0, 9)
	var have := chip_columns.size()
	if want > have:
		for i in range(want - have):
			var ch := MeshInstance3D.new()
			var m := CylinderMesh.new()
			m.top_radius = CHIP_R
			m.bottom_radius = CHIP_R
			m.height = CHIP_H
			ch.mesh = m
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("#C94A38") if chip_columns.size() % 2 == 0 else Color("#2E6DA4")
			mat.emission_enabled = true
			mat.emission = Color(0.30, 0.10, 0.06)
			mat.emission_energy_multiplier = 1.4
			mat.roughness = 0.5
			ch.material_override = mat
			ch.position = Vector3(0.95, 0.843 + chip_columns.size() * CHIP_H, 0.35)
			add_child(ch)
			var tw := create_tween()
			var from := ch.position + Vector3(0, 0.5, 0)
			ch.position = from
			tw.tween_property(ch, "position", Vector3(0.95, 0.843 + (chip_columns.size()) * CHIP_H, 0.35), 0.28).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			chip_columns.append(ch)
	elif want < have:
		for i in range(have - want):
			var c: MeshInstance3D = chip_columns.pop_back()
			var tw := create_tween()
			tw.tween_property(c, "position", c.position + Vector3(0, 0.6, -0.4), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(c.queue_free)
	_shown_chips = v


func sync_loot(v: int) -> void:
	if v == _shown_loot:
		return
	# 桌中下注圈旁的小金堆：每 50 金一枚
	var want := clampi(v / 50, 0, 12)
	var have := loot_stack.size()
	if want > have:
		for i in range(want - have):
			_drop_coin(Vector3(-0.42 + randf() * 0.08, 0.844 + loot_stack.size() * COIN_H, -0.55 + randf() * 0.08), false)
			# 注意：_drop_coin 默认进 coin_stacks，这里手工改挂到 loot_stack
			var c: MeshInstance3D = coin_stacks.pop_back()
			loot_stack.append(c)
	elif want < have:
		for i in range(have - want):
			var c: MeshInstance3D = loot_stack.pop_back()
			_fly_coin_away(c)
	_shown_loot = v


func set_multiplier(m: float) -> void:
	plate_lab.text = "×%.1f" % m
	# 铜牌翻面跳数字
	var tw := create_tween()
	tw.tween_property(plate, "rotation_degrees", Vector3(-18, 198, 0), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(plate, "rotation_degrees", Vector3(-18, 378, 0), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: plate.rotation_degrees = Vector3(-18, 18, 0))


func roll_dice(value: int, success: bool) -> void:
	# value 0..99：十位/个位
	var tens := value / 10
	var ones := value % 10
	for d in [dice_a, dice_b]:
		var tw := create_tween()
		tw.tween_property(d, "position", d.position + Vector3(0, 0.35, 0), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(d, "rotation_degrees", Vector3(360 + randf() * 360, 360 + randf() * 360, 0), 0.7).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(d, "position", d.position - Vector3(0, 0.35, 0), 0.16).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	dice_lab_a.text = str(tens)
	dice_lab_b.text = str(ones)
	var col := Color("#FFD970") if success else Color("#FF5544")
	dice_lab_a.modulate = col
	dice_lab_b.modulate = col
	var mat_a: StandardMaterial3D = dice_a.material_override
	var mat_b: StandardMaterial3D = dice_b.material_override
	mat_a.emission_enabled = true
	mat_b.emission_enabled = true
	mat_a.emission = col * 0.6
	mat_b.emission = col * 0.6
	var tw2 := create_tween()
	tw2.tween_interval(1.1)
	tw2.tween_callback(func() -> void:
		mat_a.emission_enabled = false
		mat_b.emission_enabled = false
		dice_lab_a.modulate = Color("#12362A")
		dice_lab_b.modulate = Color("#12362A"))


func ring_bell() -> void:
	var tw := create_tween()
	tw.tween_property(bell, "position:y", bell_base_y + 0.05, 0.07)
	tw.tween_property(bell, "position:y", bell_base_y, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- 内部
func _drop_coin(pos: Vector3, dealer_side: bool, blue := false) -> void:
	var c := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = COIN_R
	m.bottom_radius = COIN_R
	m.height = COIN_H
	m.radial_segments = 12
	c.mesh = m
	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true
	if blue:
		mat.albedo_color = Color("#BBD4EE")
		mat.metallic = 0.4
		mat.emission = Color(0.10, 0.13, 0.20)
	else:
		mat.albedo_color = Color("#F2C878")
		mat.metallic = 0.4  # 金属性太高会在无环境反射的场景里变黑铜色
		mat.emission = Color(0.35, 0.26, 0.10)
	mat.emission_energy_multiplier = 1.6
	mat.roughness = 0.3
	c.material_override = mat
	c.position = pos + Vector3(randf() * 0.02 - 0.01, 0.6, randf() * 0.02 - 0.01)
	add_child(c)
	var tw := create_tween()
	tw.tween_property(c, "position", pos, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	if blue:
		ins_stacks.append(c)
	elif dealer_side:
		dealer_coin_stacks.append(c)
	else:
		coin_stacks.append(c)


func _fly_coin_away(c: MeshInstance3D) -> void:
	var tw := create_tween()
	tw.tween_property(c, "position", c.position + Vector3(randf() - 0.5, 0.5, 0.8), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(c, "rotation_degrees", Vector3(300, 120, 0), 0.35)
	tw.tween_callback(c.queue_free)


func _on_bell_input(_cn: Node, event: InputEvent, _p: Vector3, _n: Vector3, _si: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		bell_pressed.emit()


func _on_die_input(_cn: Node, event: InputEvent, _p: Vector3, _n: Vector3, _si: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		die_clicked.emit()


# ---------------------------------------------------------------- 手牌（全 3D）
const CardView = preload("res://scripts/card_view.gd")
const GameData = preload("res://scripts/game_data.gd")

const BAKE_PX := 512                 # 卡面烘焙分辨率（世界内一张牌，512 足够锐）
const HAND_SPACING := 0.44           # 相邻卡水平间距 = 卡宽的 62%（右压左）
const HAND_FAN_DEG := 6.0            # 最外侧面内 roll 角
const HAND_ARC := 0.06               # 中间比两边高
const HAND_Z_STAGGER := 0.018        # 每张比左边更靠前（右压左）
const HAND_LIFT := 0.10              # 悬停抬起高度
const HAND_LIFT_SCALE := 1.05
const HAND_SPREAD := 0.07            # 悬停时邻牌让位
const HAND_PIVOT := Vector2(0.5, 1.0)  # 底边中点

signal card_clicked(index: int)

var hand: Node3D                     # 手牌挂点（世界内）
var hand_cards: Array[Dictionary] = []   # [{root, base_pos, base_rot, index}]
var hand_hover := -1
var _hand_gen := 0                   # 异步烘焙代号：过期批次丢弃
var _hand_tweens: Dictionary = {}


## 设置手牌。cards 是 {id,lv,affix,uid} 字典数组；desc 与 2D 手牌同源的动态文案。
func set_hand(cards: Array, descs: Array = []) -> void:
	_hand_gen += 1
	var my_gen := _hand_gen
	if hand == null:
		hand = Node3D.new()
		hand.position = Vector3(0.0, 1.25, 1.35)
		hand.rotation_degrees = Vector3(-8.0, 0.0, 0.0)
		add_child(hand)
	for c in hand_cards:
		(c["root"] as Node3D).queue_free()
	hand_cards.clear()
	hand_hover = -1
	var n := cards.size()
	for i in n:
		var desc: String = descs[i] if i < descs.size() else ""
		var made: Dictionary = await _make_hand_card(cards[i], i, desc)
		if my_gen != _hand_gen:
			(made["root"] as Node3D).queue_free()
			return
		hand_cards.append(made)
	_layout_hand()


# 卡面/庄家牌的共用材质：opaque + unshaded + 双面。
# 圆角由 _rounded_face_mesh 的几何承担，不走 TRANSPARENCY_ALPHA：
# SubViewport 里透明队列不写深度、叠放顺序会错（实战踩坑）。
func _card_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED  # 烘焙贴图即最终色
	m.albedo_texture_force_srgb = true
	return m

func _make_hand_card(card: Dictionary, index: int, desc: String) -> Dictionary:
	var root := Node3D.new()
	root.position = Vector3.ZERO
	hand.add_child(root)

	# 卡面：圆角三角扇 + 烘焙贴图（镭射/等级色 baked-in，绕开 3D 镭射的楔形 NaN 问题）
	var face := MeshInstance3D.new()
	face.mesh = _rounded_face_mesh()
	var mat := _card_material()
	mat.roughness = 0.85
	face.material_override = mat
	root.add_child(face)

	# 点击区
	var area := Area3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(CARD_W, CARD_W / CARD_RATIO, 0.05)
	col.shape = box
	area.add_child(col)
	area.input_event.connect(_on_hand_input.bind(index))
	root.add_child(area)

	var tex := await _bake_face(card, desc)
	if tex != null:
		mat.albedo_texture = tex

	return {
		"root": root,
		"index": index,
		"base_pos": Vector3.ZERO,
		"base_rot": Vector3.ZERO,
		"lifted": false,
	}


## 把 CardView 的 2D 卡面烘成 ImageTexture（含镭射与动态文案），临时视口用完即删。
func _bake_face(card: Dictionary, desc: String) -> ImageTexture:
	var prev_square: bool = CardView.square_corners
	CardView.square_corners = true
	var view := CardView.new(null)
	var ctrl: Control = view.make_card(card, Callable(), Callable(), 1.0, desc)
	CardView.square_corners = prev_square

	var k := float(BAKE_PX) / CardView.CARD_W
	var bv := SubViewport.new()
	bv.size = Vector2i(BAKE_PX, int(round(CardView.CARD_H * k)))
	bv.transparent_bg = true
	bv.disable_3d = true
	bv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(bv)
	ctrl.size = Vector2(CardView.CARD_W, CardView.CARD_H)
	ctrl.scale = Vector2(k, k)
	ctrl.position = Vector2.ZERO
	bv.add_child(ctrl)

	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := bv.get_texture().get_image()
	bv.queue_free()
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


## 圆角矩形轮廓（面内 XY，每角 10 段）
func _rounded_outline() -> Array[Vector2]:
	var half_w := CARD_W * 0.5
	var half_h := (CARD_W / CARD_RATIO) * 0.5
	var r := CARD_W * 0.08
	var seg := 10
	var pts: Array[Vector2] = []
	var centers := [
		Vector2(half_w - r, half_h - r),
		Vector2(-half_w + r, half_h - r),
		Vector2(-half_w + r, -half_h + r),
		Vector2(half_w - r, -half_h + r),
	]
	var angle_from := [0.0, PI * 0.5, PI, PI * 1.5]
	for ci in 4:
		var c: Vector2 = centers[ci]
		var a0: float = angle_from[ci]
		for k in seg + 1:
			var a := a0 + (PI * 0.5) * (float(k) / float(seg))
			pts.append(Vector2(c.x + cos(a) * r, c.y + sin(a) * r))
	return pts


func _rounded_face_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline := _rounded_outline()
	var full_h := CARD_W / CARD_RATIO
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		for v in [Vector2.ZERO, a, b]:
			st.set_normal(Vector3(0, 0, 1))
			st.set_uv(Vector2(v.x / CARD_W + 0.5, 1.0 - (v.y / full_h + 0.5)))
			st.add_vertex(Vector3(v.x, v.y, 0.0))
	return st.commit()


func _layout_hand() -> void:
	var n := hand_cards.size()
	if n == 0:
		return
	for k in _hand_tweens.keys():
		var t := _hand_tweens[k] as Tween
		if t != null and t.is_valid():
			t.kill()
	_hand_tweens.clear()
	for i in n:
		var t := 0.0 if n == 1 else (float(i) / float(n - 1)) * 2.0 - 1.0
		var c: Dictionary = hand_cards[i]
		var root := c["root"] as Node3D
		var z := float(i) * HAND_Z_STAGGER
		var base := Vector3(t * HAND_SPACING * CARD_W * (n - 1) * 0.5, HAND_ARC * (1.0 - t * t), z)
		var rot := Vector3(0.0, -t * 2.0, -t * HAND_FAN_DEG)   # 面内 roll 绕 Z（右压左的关键）
		c["base_pos"] = base
		c["base_rot"] = rot
		root.position = base
		root.rotation_degrees = rot
		root.scale = Vector3.ONE
		# 注：Node3D 没有 pivot_offset（那是 Control 的），扇形旋转直接绕卡面中心
		pass


func _process(_delta: float) -> void:
	# 悬停检测：把每张卡 unproject 到屏幕，找最近且在命中半径内的
	if hand_cards.is_empty() or cam == null:
		return
	var mouse := get_viewport().get_mouse_position()
	var best := -1
	var best_d := 1e9
	for i in hand_cards.size():
		var root := hand_cards[i]["root"] as Node3D
		var scr := cam.unproject_position(root.global_position)
		var d := scr.distance_to(mouse)
		var limit := 110.0
		if d < limit and d < best_d:
			best_d = d
			best = i
	_set_hand_hover(best)


func _set_hand_hover(index: int) -> void:
	if index >= hand_cards.size():
		index = -1
	if index == hand_hover:
		return
	hand_hover = index
	for i in hand_cards.size():
		_animate_hand_card(i, i == index)


func _animate_hand_card(i: int, lifted: bool) -> void:
	var c: Dictionary = hand_cards[i]
	if not c.has("base_pos"):
		return
	var root := c["root"] as Node3D
	var base: Vector3 = c["base_pos"]
	var rot: Vector3 = c["base_rot"]
	var shift := 0.0
	if hand_hover >= 0 and i != hand_hover:
		var d := i - hand_hover
		if absi(d) == 1:
			shift = signf(float(d)) * HAND_SPREAD
		elif absi(d) == 2:
			shift = signf(float(d)) * HAND_SPREAD * 0.5
	c["lifted"] = lifted
	if _hand_tweens.has(i) and (_hand_tweens[i] as Tween).is_valid():
		(_hand_tweens[i] as Tween).kill()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var target := base + Vector3(shift, HAND_LIFT if lifted else 0.0, 0.02 if lifted else 0.0)
	tw.tween_property(root, "position", target, 0.12)
	tw.tween_property(root, "scale", Vector3.ONE * (HAND_LIFT_SCALE if lifted else 1.0), 0.12)
	_hand_tweens[i] = tw


func _on_hand_input(_cn: Node, event: InputEvent, _p: Vector3, _n: Vector3, _si: int, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		card_clicked.emit(index)


## 出牌飞行：手牌第 index 张飞到下注圈落定（玩家牌）。返回飞的节点。
func fly_card_from_hand(index: int) -> void:
	if index < 0 or index >= hand_cards.size():
		return
	var c: Dictionary = hand_cards[index]
	var root := c["root"] as Node3D
	hand_cards.remove_at(index)
	if _hand_tweens.has(index) and (_hand_tweens[index] as Tween).is_valid():
		(_hand_tweens[index] as Tween).kill()
	_hand_tweens.erase(index)
	# 重新排位（剩余牌）
	_layout_hand()
	if hand_hover >= hand_cards.size():
		hand_hover = -1
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(root, "global_position", Vector3(-0.05 + played_quads.size() * 0.16, 0.88, -0.05), 0.4)
	tw.parallel().tween_property(root, "rotation_degrees", Vector3(-86, 0, 0), 0.4)
	tw.tween_callback(func() -> void:
		played_quads.append(root)
		# 落桌后牌面朝上摊在桌面
		var t2 := create_tween()
		t2.tween_property(root, "rotation_degrees", Vector3(-82, 0, 0), 0.15))


## 庄家打出的牌：从对面飞过来扣下再翻开（只用一张牌背/牌面简化）
func fly_dealer_card(card: Dictionary, desc: String) -> void:
	var root := Node3D.new()
	var face := MeshInstance3D.new()
	face.mesh = _rounded_face_mesh()
	var mat := _card_material()
	mat.roughness = 0.85
	face.material_override = mat
	root.add_child(face)
	root.position = Vector3(0.0, 1.2, -1.5)
	add_child(root)
	var tex := await _bake_face(card, desc)
	if tex != null:
		mat.albedo_texture = tex
	dealer_quads.append(root)
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(root, "position", Vector3(0.35 - dealer_quads.size() * 0.16, 0.88, -0.3), 0.45)
	tw.parallel().tween_property(root, "rotation_degrees", Vector3(-86, 0, 0), 0.45)

## 庄家当前手牌静态同步：清掉旧牌按当前手牌重摆（新回合抽牌后调用）
func set_dealer_hand(cards: Array) -> void:
	for q in dealer_quads:
		if is_instance_valid(q):
			q.queue_free()
	dealer_quads.clear()
	for i in cards.size():
		var card: Dictionary = cards[i]
		var root := Node3D.new()
		var face := MeshInstance3D.new()
		face.mesh = _rounded_face_mesh()
		var mat := _card_material()
		mat.roughness = 0.85
		face.material_override = mat
		root.add_child(face)
		root.position = Vector3(0.35 - i * 0.16, 0.88, -0.3)
		root.rotation_degrees = Vector3(-86, 0, 0)
		add_child(root)
		dealer_quads.append(root)
		var idx := i
		var tex := await _bake_face(card, "")
		if tex != null and is_instance_valid(mat):
			mat.albedo_texture = tex

