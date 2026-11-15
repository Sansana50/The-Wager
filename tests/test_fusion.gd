extends SceneTree

# 合成系统自检。
#   3 张同名同级 → 1 张高一级、没有词条
#   收藏不足 11 张不许合成
#   卡组里的牌不参与合成
#   godot --headless --path . --script res://tests/test_fusion.gd

const GameData = preload("res://scripts/game_data.gd")
const Profile = preload("res://scripts/profile.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _init() -> void:
	Profile.reset()
	Profile.collection = []
	Profile.active_deck = []

	print("== 门槛：收藏不足 %d 张不许合成 ==" % Profile.FUSE_MIN_COLLECTION)
	for i in 3:
		Profile.collection.append(GameData.make_card("press", 1, ""))
	check(Profile.collection.size() == 3, "先放 3 张压注")
	check(not Profile.fusion_unlocked(), "3 张时还没解锁")
	check(Profile.fuse_groups().is_empty(), "没解锁时列表是空的")
	check(Profile.fuse("press", 1).is_empty(), "没解锁时合成会失败")
	check(Profile.collection.size() == 3, "失败不该动收藏")

	print("== 补齐到 %d 张 ==" % Profile.FUSE_MIN_COLLECTION)
	while Profile.collection.size() < Profile.FUSE_MIN_COLLECTION:
		Profile.collection.append(GameData.make_card("probe", 1, ""))
	check(Profile.fusion_unlocked(), "现在解锁了（%d 张）" % Profile.collection.size())

	print("== 凑齐 3 张才出现在列表里 ==")
	var groups: Array = Profile.fuse_groups()
	var found := false
	for g in groups:
		if g["id"] == "press" and int(g["lv"]) == 1:
			found = true
			check(int(g["have"]) == 3, "压注 I 有 3 张素材")
			break
	check(found, "压注 I 的合成组出现在列表里")

	print("== 合成 ==")
	var before := Profile.collection.size()
	var fused := Profile.fuse("press", 1)
	check(not fused.is_empty(), "合成成功")
	check(Profile.collection.size() == before - 2, "收藏 3 进 1 出，净 -2（%d → %d）" % [before, Profile.collection.size()])
	check(GameData.card_id(fused) == "press", "产物还是压注")
	check(GameData.card_lv(fused) == 2, "产物是 Lv2（实际 Lv%d）" % GameData.card_lv(fused))
	check(GameData.card_affix(fused) == "", "产物没有词条")
	check(GameData.roman_level(GameData.card_lv(fused)) == "II", "卡面显示 II")

	var leftovers := 0
	for c in Profile.collection:
		if GameData.card_id(c) == "press" and GameData.card_lv(c) == 1:
			leftovers += 1
	check(leftovers == 0, "3 张 Lv1 素材都被消耗掉了（剩 %d）" % leftovers)

	print("== 卡组里的牌不能当素材 ==")
	Profile.collection = []
	Profile.active_deck = []
	for i in 4:
		Profile.collection.append(GameData.make_card("guard", 1, ""))
	for i in 8:
		Profile.collection.append(GameData.make_card("probe", 1, ""))
	# 把 2 张护盘放进卡组 → 只剩 2 张 spare，凑不齐 3 张
	Profile.active_deck = [Profile.collection[0], Profile.collection[1]]
	var guard_group := {}
	for g in Profile.fuse_groups():
		if g["id"] == "guard":
			guard_group = g
	check(guard_group.is_empty(), "只剩 2 张 spare，护盘不出现在列表里")
	check(Profile.fuse("guard", 1).is_empty(), "只有 2 张 spare，合不了")
	check(Profile.active_deck.size() == 2, "失败不影响卡组")

	# 再补一张 spare → 3 张可合，卡组里那 2 张仍然不动
	Profile.collection.append(GameData.make_card("guard", 1, ""))
	var guard_have := 0
	for g in Profile.fuse_groups():
		if g["id"] == "guard":
			guard_have = int(g["have"])
	check(guard_have == 3, "补到 3 张 spare 后可合成（实际 %d）" % guard_have)
	var before_size := Profile.collection.size()
	var f1 := Profile.fuse("guard", 1)
	check(not f1.is_empty(), "这次合成了")
	check(Profile.active_deck.size() == 2, "卡组没被动过（还是 2 张）")
	check(Profile.collection.size() == before_size - 2, "收藏净 -2")

	print("== 带词条会被数出来 ==")
	Profile.collection = []
	Profile.active_deck = []
	Profile.collection.append(GameData.make_card("press", 1, "lone"))
	Profile.collection.append(GameData.make_card("press", 1, "risky"))
	Profile.collection.append(GameData.make_card("press", 1, ""))
	for i in 8:
		Profile.collection.append(GameData.make_card("probe", 1, ""))
	check(Profile.fuse_affix_count("press", 1) == 2, "数出 2 张带词条")
	var f2 := Profile.fuse("press", 1)
	check(GameData.card_affix(f2) == "", "合成确实吃掉了词条")

	print("== Lv3 不能继续合成 ==")
	Profile.collection = []
	Profile.active_deck = []
	for i in 3:
		Profile.collection.append(GameData.make_card("press", 3, ""))
	for i in 12:
		Profile.collection.append(GameData.make_card("probe", 1, ""))
	check(Profile.fuse("press", 3).is_empty(), "Lv%d 已经是上限，合不了" % Profile.MAX_CARD_LV)
	var has_lv3_group := false
	for g in Profile.fuse_groups():
		if g["id"] == "press":
			has_lv3_group = true
	check(not has_lv3_group, "Lv3 不出现在合成列表里")

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: ", fails)
	quit(1 if fails > 0 else 0)
