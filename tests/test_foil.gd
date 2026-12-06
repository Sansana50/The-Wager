extends SceneTree

# 掉落镭射：收获的卡有概率带「这一份自己」的镭射样式与参数。
#
#   godot --headless --path . --script res://tests/test_foil.gd
#
# 锁的是「分配规则」，不是具体随机值 —— 所以用大样本比例和固定 seed 断言。

const GameData = preload("res://scripts/game_data.gd")
const FoilStyles = preload("res://scripts/foil_styles.gd")
const Profile = preload("res://scripts/profile.gd")
const Settings = preload("res://scripts/settings.gd")
const CardView = preload("res://scripts/card_view.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _init() -> void:
	Profile.disable_persistence()
	Settings.lock_disk()
	# 锁盘：不读玩家工坊配置，否则 press 这类被设过样式的卡会影响「普通卡无层」的判定
	FoilStyles.lock_disk()

	print("== 掉率按来源分档 ==")
	# 每档 6000 样本，允许 ±25% 相对误差（随机抽样的正常波动）
	for kind in ["loot", "boss", "fuse", "shop"]:
		var hit := 0
		for i in 6000:
			if int(FoilStyles.roll(kind).get("foil", 0)) > 0:
				hit += 1
		var want := float(FoilStyles.DROP_RATES[kind])
		var got := float(hit) / 6000.0
		check(absf(got - want) <= maxf(0.02, want * 0.25),
			"%s 命中率 %.2f%%（目标 %.0f%%）" % [kind, got * 100.0, want * 100.0])
	check(int(FoilStyles.roll("daily").get("foil", 0)) > 0, "daily 必爆（保底）")

	print("== 样式池 ==")
	var seen := {}
	for i in 4000:
		var st := int(FoilStyles.roll("daily")["foil"])
		seen[st] = true
	check(not seen.has(FoilStyles.EGG_STYLE), "熔岩裂缝不进随机池（彩蛋专属）")
	check(seen.size() >= 10, "池子覆盖多款样式（%d 种）" % seen.size())

	print("== 参数固定为最高强度 / 最高光带密度 / 速度 0.3 ==")
	var a := FoilStyles.derive(4242)
	var b := FoilStyles.derive(777)
	check(is_equal_approx(float(a["strength"]), 0.8) and is_equal_approx(float(b["strength"]), 0.8),
		"所有镭射强度固定为最高 0.8")
	check(is_equal_approx(float(a["freq"]), 6.0) and is_equal_approx(float(b["freq"]), 6.0),
		"所有光带密度固定为最高 6.0")
	check(is_equal_approx(float(a["speed"]), 0.3) and is_equal_approx(float(b["speed"]), 0.3),
		"所有流动速度固定为 0.3")

	print("== 字段跟着卡实例走 ==")
	var card := GameData.make_card("press", 2, "", 11, 424242)
	check(GameData.card_foil(card) == 11, "make_card 写入 foil")
	check(GameData.card_foil_seed(card) == 424242, "make_card 写入 foil_seed")
	var norm := GameData.normalize(card)
	check(GameData.card_foil(norm) == 11 and GameData.card_foil_seed(norm) == 424242,
		"normalize 不丢镭射字段")
	var old := GameData.normalize({"id": "press", "lv": 1, "affix": ""})
	check(GameData.card_foil(old) == 0, "老存档的卡（没有该字段）按「无镭射」处理")

	print("== 各收获入口都会判定 ==")
	var stock := GameData.roll_shop_stock(5)
	var stock_ok := true
	for sc in stock:
		if not (sc as Dictionary).has("foil"):
			stock_ok = false
	check(stock_ok, "卡店货架每张都带 foil 字段（展示时就能看出哪张闪）")

	Profile.collection = []
	for i in 3:
		Profile.collection.append(GameData.make_card("press", 1, ""))
	# 合成要收藏到门槛才解锁；拿别的卡把数量凑够，别影响 press 的合成组
	while Profile.collection.size() < Profile.FUSE_MIN_COLLECTION:
		Profile.collection.append(GameData.make_card("guard", 1, ""))
	var fused := Profile.fuse("press", 1)
	check(not fused.is_empty() and (fused as Dictionary).has("foil"),
		"合成产物带 foil 字段")

	print("== 卡面镭射层：普通卡干净，掉落的才有 ==")
	var host := Control.new()
	root.add_child(host)
	var cv = CardView.new(host)
	var layer_count := func(v: Control) -> int:
		var n := 0
		for ch in v.get_child(0).get_children():
			if ch is ColorRect and ch.material is ShaderMaterial:
				n += 1
		return n
	check(Settings.foil == "off", "设置里的卡面镭射默认关闭")
	var off_ace: Control = cv.make_card(GameData.make_card("ace", 3, ""),
		func() -> void: pass)
	host.add_child(off_ace)
	for i in 2:
		await process_frame
	check(int(layer_count.call(off_ace)) == 0, "全局开关关闭时彩蛋卡也无镭射层")

	Settings.foil = "on"
	var plain_v: Control = cv.make_card(GameData.make_card("press", 1, ""),
		func() -> void: pass)
	host.add_child(plain_v)
	for i in 2:
		await process_frame
	check(int(layer_count.call(plain_v)) == 0,
		"普通卡没有镭射层（出厂那层「平滑箔面」已移除）")
	var shiny_v: Control = cv.make_card(GameData.make_card("press", 1, "", 4, 777),
		func() -> void: pass)
	host.add_child(shiny_v)
	for i in 2:
		await process_frame
	check(int(layer_count.call(shiny_v)) == 1, "掉了镭射的卡有 1 层")
	var top_child: Node = shiny_v.get_child(0).get_child(shiny_v.get_child(0).get_child_count() - 1)
	check(top_child is ColorRect and top_child.material is ShaderMaterial, "镭射层覆盖在卡面最上方")
	var ace_v: Control = cv.make_card(GameData.make_card("ace", 3, ""),
		func() -> void: pass)
	host.add_child(ace_v)
	for i in 2:
		await process_frame
	check(int(layer_count.call(ace_v)) == 1, "彩蛋卡有 1 层")

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: ", fails)
	quit(1 if fails > 0 else 0)
