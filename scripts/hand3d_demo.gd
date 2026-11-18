extends Control

# Hand3D 的演示场景：五张手牌在同一个 3D 视口里扇形排开。
# 跑法：godot --path godot-m0 hand3d.tscn -- shot3d [hover=N]

const Hand3D = preload("res://scripts/hand3d.gd")
const GameData = preload("res://scripts/game_data.gd")

var hand: Control
var _pending_hover := -1


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.02, 0.04, 0.035))
	hand = Hand3D.new()
	hand.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(hand)
	hand.card_clicked.connect(func(i: int) -> void: print("CLICK ", i))

	var ids := ["press", "guard", "probe", "double", "skim"]
	var list: Array = []
	for i in ids.size():
		list.append(GameData.make_card(ids[i], 1 + i % 3, ""))
	hand.set_cards(list)

	# 压力测试：连着换两次手牌（模拟一回合内刷新两次），检查有没有叠在一起
	if "stress" in OS.get_cmdline_user_args():
		var list2: Array = [
			GameData.make_card("guard", 1, ""),
			GameData.make_card("buffer", 1, ""),
			GameData.make_card("press", 2, ""),
		]
		hand.set_cards(list2)

	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("hover="):
			var idx := int(str(a).substr(6))
			hand.follow_mouse = false
			_pending_hover = idx

	if "shot3d" in OS.get_cmdline_user_args():
		_shot()


func _shot() -> void:
	for i in 5:
		await get_tree().process_frame
	# 截图前把「跟鼠标」关掉：否则每帧 _process 会用真实鼠标位置覆盖手动指定的悬停
	hand.follow_mouse = false
	if _pending_hover >= 0:
		hand._set_hover(_pending_hover)
		# 等悬停那 0.10 秒的 tween 走完再抓图，不然截到半路
		await get_tree().create_timer(0.25).timeout
	for i in hand.cards.size():
		var nd = hand.cards[i]["root"]
		print("DBG card ", i, " pos=", nd.position, " base=", hand.cards[i]["base_pos"], " scale=", nd.scale.x)
	await RenderingServer.frame_post_draw
	await get_tree().create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://shot.png")
	print("SHOT_SAVED hand=%d" % hand.cards.size())
	get_tree().quit()
