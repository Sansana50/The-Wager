extends SceneTree
# 布局基线对比用：实例化 main.tscn，把关键控件的 global_rect 打成可 diff 的行。
#   godot --headless --path . --script res://tools/dump_layout.gd

const Profile = preload("res://scripts/profile.gd")

const KEYS := ["ui_margin", "header_label", "augment_label", "dealer_panel",
	"dealer_name_label", "dealer_bar", "dealer_bar_text", "dealer_bankroll_label",
	"dealer_info_label", "dealer_hand_row", "dealer_portrait_box", "log_box", "log_line",
	"hand_row", "table_felt", "bankroll_label", "bankroll_bar", "bankroll_bar_text",
	"chips_label", "multiplier_label", "insurance_label", "bet_hint_label",
	"dice_box", "dice_tray", "dice_tens", "dice_units", "dice_result",
	"end_turn_button", "overlay", "overlay_box", "loot_panel", "loot_value_label",
	"loot_cards_label", "deck_btn"]


func _initialize() -> void:
	# 用真实的逻辑画布尺寸（1920 屏 + large 缩放 = 1600x900），窗口尺寸在这里没意义
	root.size = Vector2i(1600, 900)
	Profile.persist = false
	_go()


func _go() -> void:
	var m: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(m)
	for i in 8:
		await process_frame
	print("=== LAYOUT ===")
	for k in KEYS:
		var c: Variant = m.get(k)
		if c == null:
			print(k, " NULL")
		elif c is Control:
			var r: Rect2 = (c as Control).get_global_rect()
			print("%s %.1f,%.1f %.1fx%.1f v=%s" % [k, r.position.x, r.position.y, r.size.x, r.size.y, c.visible])
		else:
			print(k, " NOT_CONTROL")
	print("hand_slots=", m.hand_slots.size(), " bet_cards=", m.bet_cards.size())
	for i in m.hand_slots.size():
		var s: Variant = m.hand_slots[i]["slot"]
		var r2: Rect2 = (s as Control).get_global_rect()
		print("hand%d %.1f,%.1f %.1fx%.1f" % [i, r2.position.x, r2.position.y, r2.size.x, r2.size.y])
	quit(0)
