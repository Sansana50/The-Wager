extends SceneTree

# 卡组页「收藏」的排序：五种模式各自的顺序，以及下标映射不能错位。
#
#   godot --headless --path . --script res://tests/test_deck_sort.gd
#
# 重点不是「排出来好看」，而是**排序后传进详情的下标仍是 collection 的真实下标** ——
# 详情/加入卡组都按下标取卡，错一位就会「点开 A 却显示 B」。

const Profile = preload("res://scripts/profile.gd")
const Settings = preload("res://scripts/settings.gd")
const GameData = preload("res://scripts/game_data.gd")
const Pad = preload("res://scripts/pad.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func ids_of(scene, order: Array) -> Array:
	var out: Array = []
	for i in order:
		out.append(GameData.card_id(Profile.collection[int(i)]))
	return out


func _init() -> void:
	Profile.disable_persistence()
	Settings.lock_disk()
	Pad.register()

	# 造一副可比较的收藏：等级、档位、价值、流派都不同
	Profile.collection = [
		GameData.make_card("press", 1, ""),      # Lv1 小注(0) 压
		GameData.make_card("guard", 1, ""),      # Lv1 小注(0) 守
		GameData.make_card("double", 2, ""),     # Lv2 重注(2) 压
		GameData.make_card("ledger", 3, ""),     # Lv3 中注(1) 守
		GameData.make_card("greedy", 2, ""),     # Lv2 中注(1) 穷
	]
	Profile.active_deck = []

	var scene: Node = (load("res://deck.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 4:
		await process_frame

	print("== 等级排序 ==")
	Settings.deck_sort = "level"
	var order: Array = scene._sorted_indices()
	check(order.size() == 5, "五种收藏都进了排序表（%d）" % order.size())
	var lvs: Array = []
	for i in order:
		lvs.append(GameData.card_lv(Profile.collection[int(i)]))
	check(lvs[0] >= lvs[1] and lvs[1] >= lvs[2] and lvs[2] >= lvs[3],
		"等级从高到低（%s）" % str(lvs))
	check(GameData.card_id(Profile.collection[int(order[0])]) == "ledger",
		"Lv3 排第一（%s）" % str(GameData.card_id(Profile.collection[int(order[0])])))

	print("== 档位排序 ==")
	Settings.deck_sort = "tier"
	order = scene._sorted_indices()
	var tiers: Array = []
	for i in order:
		tiers.append(GameData.card_tier(Profile.collection[int(i)]))
	check(tiers[0] == 2 and tiers[0] >= tiers[tiers.size() - 1],
		"重注排前面（tier=%s）" % str(tiers))

	print("== 价值排序 ==")
	Settings.deck_sort = "value"
	order = scene._sorted_indices()
	var prices: Array = []
	for i in order:
		prices.append(GameData.card_price(Profile.collection[int(i)]))
	check(prices[0] >= prices[prices.size() - 1],
		"价值从高到低（%s）" % str(prices))

	print("== 总类排序 ==")
	Settings.deck_sort = "archetype"
	order = scene._sorted_indices()
	var first_tags: Array = []
	for i in order:
		var tags: Array = GameData.card_tags(Profile.collection[int(i)])
		first_tags.append(str(tags[0]) if tags.size() > 0 else "")
	# 压(0) → 守(1) → 穷(2)
	var rank := {"压": 0, "守": 1, "穷": 2, "快": 3, "": 99}
	var sorted_ok := true
	for k in first_tags.size() - 1:
		if rank.get(str(first_tags[k]), 99) > rank.get(str(first_tags[k + 1]), 99):
			sorted_ok = false
	check(sorted_ok, "按流派固定先后（%s）" % str(first_tags))

	print("== 名称排序 ==")
	Settings.deck_sort = "name"
	order = scene._sorted_indices()
	var names: Array = []
	for i in order:
		names.append(GameData.card_name(Profile.collection[int(i)]))
	var name_ok := true
	for k in names.size() - 1:
		if str(names[k]) > str(names[k + 1]):
			name_ok = false
	check(name_ok, "名称升序（%s）" % str(names))

	print("== 下标映射：排序不能打乱真实下标 ==")
	# 每种模式下，_sorted_indices 的每个值都必须是 0..size-1 且不重复
	for mode in Settings.DECK_SORTS:
		Settings.deck_sort = str(mode)
		var o: Array = scene._sorted_indices()
		var seen := {}
		var ok := o.size() == Profile.collection.size()
		for v in o:
			var iv := int(v)
			if iv < 0 or iv >= Profile.collection.size() or seen.has(iv):
				ok = false
			seen[iv] = true
		check(ok, "%s 模式下下标是完整且不重复的排列" % str(mode))

	# 逆序检查：排序前后取到的牌名集合必须一样（没漏牌也没多牌）
	Settings.deck_sort = "level"
	var before_names: Array = []
	for c in Profile.collection:
		before_names.append(GameData.card_name(c))
	before_names.sort()
	var after_names: Array = []
	for i in scene._sorted_indices():
		after_names.append(GameData.card_name(Profile.collection[int(i)]))
	after_names.sort()
	check(before_names == after_names, "排序前后卡牌集合完全一致")

	scene.queue_free()
	await process_frame

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: ", fails)
	quit(1 if fails > 0 else 0)
