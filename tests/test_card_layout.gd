extends SceneTree

# 卡面排版自检。
#
# 卡面是固定尺寸的，文字一旦超行就会顶掉名字的对齐、甚至溢出边框。
# 这里用真实字体（Microsoft YaHei）把每条文案排一遍，数行数。
#
#   godot --headless --path . --script res://tests/test_card_layout.gd

const GameData = preload("res://scripts/game_data.gd")
const CardView = preload("res://scripts/card_view.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1




var _pending: Array = []


# 把一棵控件树里的 Label 文本都收出来（卡面文字都是 Label）
func _collect_labels(node: Node, out: Array) -> void:
	if node is Label:
		out.append((node as Label).text)
	for kid in node.get_children():
		_collect_labels(kid, out)


func _queue(text: String, font_size: int, width: float, limit: int, what: String,
		expect_overflow := false) -> void:
	var label := Label.new()
	label.add_theme_font_override("font", UiTheme.make_font())
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = text
	label.custom_minimum_size = Vector2(width, 0)
	label.size = Vector2(width, 400)
	root.add_child(label)
	_pending.append({
		"label": label, "limit": limit, "what": what, "text": text,
		"expect_overflow": expect_overflow,
	})


func _init() -> void:
	print("== 比例 ==")
	var want := 734.0 / 1024.0
	var got := float(CardView.CARD_W) / float(CardView.CARD_H)
	check(absf(got - want) < 0.005, "卡面比例接近 734:1024（%.4f vs %.4f）" % [got, want])
	check(CardView.CARD_RATIO == want, "CARD_RATIO 就是 734/1024")

	print("== 实际控件尺寸 ==")
	var host := Control.new()
	root.add_child(host)
	var cv = CardView.new(host)
	for sc in [1.0, 0.62]:
		var c: Control = cv.make_card(GameData.make_card("moat", 3, "relay"),
			func() -> void: pass, Callable(), sc)
		host.add_child(c)
		await self.process_frame
		await self.process_frame
		var w := int(round(CardView.CARD_W * sc))
		var h := int(round(float(w) / CardView.CARD_RATIO))
		check(int(c.size.x) == w and int(c.size.y) == h,
			"sc=%.2f 的卡正好是 %d×%d（实际 %d×%d）" % [sc, w, h, int(c.size.x), int(c.size.y)])
		# 放进一个更宽的 VBox 里，卡面不能被拉宽（之前卡组详情就是这么变方的）
		var wide := VBoxContainer.new()
		wide.custom_minimum_size = Vector2(360, 0)
		host.add_child(wide)
		var probe: Control = cv.make_card(GameData.make_card("guard", 1, ""),
			func() -> void: pass, Callable(), sc)
		wide.add_child(probe)
		await self.process_frame
		await self.process_frame
		check(int(probe.size.x) == w, "VBox 里也不会被拉宽（容器 360 宽，卡牌 %d）" % int(probe.size.x))
		wide.queue_free()
		check(absf(float(c.size.y) / float(c.size.x) - 1024.0 / 734.0) < 0.01,
			"sc=%.2f 的比例也对（%.4f）" % [sc, float(c.size.y) / float(c.size.x)])
		c.queue_free()

	print("== 罗马数字等级 ==")
	check(GameData.roman_level(1) == "I", "Lv1 → I")
	check(GameData.roman_level(2) == "II", "Lv2 → II")
	check(GameData.roman_level(3) == "III", "Lv3 → III")

	var inner_w: float = float(CardView.CARD_W - CardView.CARD_PAD * 2)
	print("== 内容宽度 %.0f px ==" % inner_w)

	print("== 卡片描述 ≤ 3 行（%d px）==" % CardView.DESC_H)
	# 三个等级的文案都要排一遍 —— Lv3 的文案不能比 Lv1 长到装不下
	for id in GameData.CARDS:
		for lv in [1, 2, 3]:
			_queue(GameData.card_desc(GameData.make_card(id, lv, "")), 13, inner_w, 3,
				"desc:%s:Lv%d" % [str(id), lv])

	print("== 卡片名 ≤ 1 行（不能换行）==")
	for id in GameData.CARDS:
		_queue(GameData.card_name(id), 20, inner_w, 1, "name:" + str(id))

	print("== 词条短说明 ≤ 2 行（%d px）==" % CardView.AFFIX_H)
	for id in GameData.AFFIXES:
		_queue("词条 · " + str(GameData.AFFIXES[id]["name"]), 12, inner_w, 1, "affix_title:" + str(id))
		_queue(GameData.affix_short(id), 12, inner_w, 2, "affix:" + str(id))

	# 探针：故意塞一条超长文案，验证「数行数」这件事本身是可靠的
	_queue("这是一条故意写得非常长的测试文案用来确认行数统计没有失效而且确实会超出行数上限。",
		13, inner_w, 3, "SELFTEST", true)

	# 等排版完成
	await self.process_frame
	await self.process_frame

	var bad := 0
	var probe_ok := false
	for item in _pending:
		var label: Label = item["label"]
		var n: int = label.get_line_count()
		if item["expect_overflow"]:
			probe_ok = n > int(item["limit"])
			label.queue_free()
			continue
		if n > int(item["limit"]):
			check(false, "%s 排了 %d 行，超过 %d 行：%s" % [
				item["what"], n, item["limit"], str(item["text"])])
			bad += 1
		label.queue_free()

	check(probe_ok, "行数统计本身有效（超长文案确实被判为超行）")
	check(bad == 0, "%d 条文案全部在限行内" % (_pending.size() - 1))

	print("== 每个词条都有短说明 ==")
	var missing: Array[String] = []
	for id in GameData.AFFIXES:
		if GameData.affix_short(id) == "":
			missing.append(str(id))
	check(missing.is_empty(), "12 个词条都有 short 字段（缺 %s）" % str(missing))

	print("== 卡面描述不带句尾句号 ==")
	# 中文没有标点禁则：末字的「。」常被自动换行单独甩到第二行，变成一个墨点。
	# 抽几张已知会这样的卡，按当铺尺寸（0.45，最窄）真实建一遍卡面再查。
	var dot_bad: Array[String] = []
	for probe in [["double", 1], ["brace", 1], ["ironwall", 3], ["chain", 2]]:
		var card := GameData.make_card(str(probe[0]), int(probe[1]), "")
		var view: Control = cv.make_card(card, func() -> void: pass, Callable(), 0.45)
		host.add_child(view)
		await self.process_frame
		var texts: Array = []
		_collect_labels(view, texts)
		for t in texts:
			if str(t).ends_with("。"):
				dot_bad.append("%s: %s" % [GameData.card_name(card), str(t)])
		view.queue_free()
	check(dot_bad.is_empty(), "抽样 4 张卡面没有句尾句号（%s）" % str(dot_bad))

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: ", fails)
	quit(1 if fails > 0 else 0)
