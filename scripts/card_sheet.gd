extends Control
# 出卡牌图册用的高清图（不是游戏内截图，是排版好的卡面阵列）。
# 跑法：godot --path godot-m0 sheet.tscn -- <kind> <out_name>
#   kind ∈ tier1 / tier2 / tier3 / affix / levels / levels_moat
# 输出：godot-m0/docs/img/<out_name>.png
#
# 用 SubViewport 渲染，尺寸不受窗口大小限制（窗口只有 1280x720）。

const GameData = preload("res://scripts/game_data.gd")
const CardView = preload("res://scripts/card_view.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const Settings = preload("res://scripts/settings.gd")

const GAP := 16
const PAD := 26
const SC := 1.0
const CELL_W := 206
const CELL_H := 285


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var kind := "tier1"
	var out_name := "sheet"
	# 说明书里的卡面图要「能读字」，所以关掉镭射：
	# 镭射跟着鼠标/时间走，同一张卡每次生成都不一样，文档图会不稳定。
	Settings.holo = "off"
	if args.size() > 0:
		kind = args[0]
	if args.size() > 1:
		out_name = args[1]

	var cards: Array = []
	var cols := 6
	match kind:
		"tier1", "tier2", "tier3":
			var want := int(kind.substr(4)) - 1
			for id in GameData.CARDS.keys():
				if int(GameData.CARDS[id].get("tier", 0)) == want:
					cards.append(GameData.make_card(id, 1, ""))
		"affix":
			var ids: Array = GameData.CARDS.keys()
			var keys: Array = GameData.AFFIXES.keys()
			for i in range(keys.size()):
				cards.append(GameData.make_card(ids[i], 1, keys[i]))
		"levels":
			cols = 3
			for lv in [1, 2, 3]:
				cards.append(GameData.make_card("burn", lv, ""))
		"levels_moat":
			cols = 3
			for lv in [1, 2, 3]:
				cards.append(GameData.make_card("moat", lv, ""))
		"archetype":
			# 四个流派各挑一张中注牌，用来看边框颜色
			cols = 4
			for pair in [["insight", 1], ["bulwark", 1], ["bloodpact", 1], ["mint", 1]]:
				cards.append(GameData.make_card(pair[0], pair[1], ""))
		_:
			push_error("unknown sheet kind: " + kind)
			get_tree().quit()
			return

	var rows := int(ceil(float(cards.size()) / float(cols)))
	var vw := cols * CELL_W + (cols - 1) * GAP + 2 * PAD
	var vh := rows * CELL_H + (rows - 1) * GAP + 2 * PAD

	var vp := SubViewport.new()
	vp.size = Vector2i(vw, vh)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	add_child(vp)

	var page := Control.new()
	page.size = Vector2(vw, vh)
	vp.add_child(page)
	UiTheme.add_background(page)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", PAD)
	margin.add_theme_constant_override("margin_right", PAD)
	margin.add_theme_constant_override("margin_top", PAD)
	margin.add_theme_constant_override("margin_bottom", PAD)
	page.add_child(margin)

	var grid := GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	margin.add_child(grid)

	var view := CardView.new(page)
	for c in cards:
		var node: Control = view.make_card(c, Callable(), Callable(), SC)
		grid.add_child(node)

	for i in range(4):
		await get_tree().process_frame
	await get_tree().create_timer(0.20).timeout

	var img := vp.get_texture().get_image()
	var dir := "res://docs/img"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var path := "%s/%s.png" % [dir, out_name]
	var err := img.save_png(path)
	print("SHEET_SAVED:", ProjectSettings.globalize_path(path), " err=", err,
		" size=", img.get_width(), "x", img.get_height(), " count=", cards.size())
	get_tree().quit()
