extends SceneTree

# 彩蛋「底牌」：
#   不进图鉴/卡店/掉落池；零爆牌击败 庄家·本尊 才会给；
#   打出来兑现系数按 0.8 算、倍率固定 +6；卡面金框 + 猫眼镭射。
#   godot --headless --path . --script res://tests/test_hidden_card.gd

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")
const CardView = preload("res://scripts/card_view.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")

var _fails := 0


func _initialize() -> void:
	_check_data()
	_check_combat()
	_check_pools()
	_check_card_view()
	if _fails > 0:
		printerr("  FAIL %d" % _fails)
		quit(1)
		return
	print("ALL PASS")
	quit(0)


func _check(check: bool, what: String) -> void:
	if check:
		print("  ok %s" % what)
	else:
		_fails += 1
		printerr("  FAIL %s" % what)


func _check_data() -> void:
	_check(not GameData.CARDS.has("ace"), "CARDS 不含底牌（图鉴/卡店/掉落遍历不到）")
	_check(GameData.card_name("ace") == "底牌", "card_name(ace) == 底牌")
	_check(GameData.card_tier("ace") == 2, "card_tier(ace) == 2")
	_check(GameData.card_tags("ace").has("压"), "tags 含「压」")
	_check(GameData.lv_int(GameData.make_card("ace", 3, ""), "gain", 0) == 6, "lv_int gain == 6")
	var d := GameData.card_desc(GameData.make_card("ace", 3, ""))
	_check(d.contains("0.8") and d.contains("+6"), "card_desc 含 0.8 与 +6")
	_check(GameData.ace_condition("boss", 0), "ace_condition(boss, 0)")
	_check(not GameData.ace_condition("boss", 1), "!ace_condition(boss, 1)")
	_check(not GameData.ace_condition("mirror", 0), "!ace_condition(mirror, 0)")
	_check(not GameData.ace_condition("", 0), "!ace_condition('', 0)")


func _check_combat() -> void:
	var c := Combat.new()
	c.busted.connect(c.continue_after_bust)
	c.setup(GameData.PLAYER_STARTING_DECK.duplicate(), GameData.PLAYER_START_BANKROLL,
		GameData.OPPONENTS[0])
	var ace := GameData.make_card("ace", 3, "")
	c._apply_card_effects(c.player, ace, 1)
	_check(absf(c.player.cash_bonus - 0.4) < 0.0001, "玩家打底牌：兑现 0.4 → 0.8（+0.4）")
	_check(c.player.multiplier == 7.0, "玩家打底牌：倍率 1.0 + 6 = 7.0（押 1 也是 +6）")
	c._apply_card_effects(c.dealer, ace, 1)
	_check(absf(c.dealer.cash_bonus - 0.4) < 0.0001, "庄家打底牌：兑现 0.4 → 0.8（+0.4）")
	_check(c.dealer.multiplier == 7.0, "庄家打底牌：倍率 1.0 + 6 = 7.0")


func _check_pools() -> void:
	var ok := true
	for i in 300:
		if GameData.card_id(GameData.roll_shop_card()) == "ace":
			ok = false
	for i in 300:
		if GameData.card_id(GameData.roll_loot_card(false, GameData.MODE_NORMAL, [], 0)) == "ace":
			ok = false
	_check(ok, "卡店/掉落 300+300 次不出底牌")


func _check_card_view() -> void:
	var host := Control.new()
	root.add_child(host)
	var cv := CardView.new(host)
	var panel: Control = cv.make_card(GameData.make_card("ace", 3, ""), Callable())
	root.add_child(panel)
	var st: StyleBoxFlat = panel.get_meta("card_style")
	_check(st != null and st.border_color == UiTheme.C_GOLD, "底牌卡面：金色边框")
	# 镭射层：body 下唯一带 ShaderMaterial 的 ColorRect，样式必须锁死熔岩裂缝 9
	# （2026-12-04 用户要求：彩蛋卡是唯一带熔岩裂缝的，猫眼留给随机掉落池）
	var style_val := -1.0
	var body: Control = panel.get_child(0)
	for ch in body.get_children():
		if ch is ColorRect and ch.material is ShaderMaterial:
			style_val = float(ch.material.get_shader_parameter("style"))
	_check(style_val == 9.0, "底牌卡面：镭射样式锁 9（熔岩裂缝）")
	host.queue_free()
