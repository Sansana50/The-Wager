extends SceneTree

# 把卡牌文案导出成 JSON，给 build_cards_doc.py 做 Word 说明书用。
#   godot --headless --path . --script res://tools/dump_cards.gd
#
# 数字全部从 GameData 现取，不手写 —— 改了 CARD_LV / CARD_DESC 之后重跑即可。

const GameData = preload("res://scripts/game_data.gd")
const Gambler = preload("res://scripts/gambler.gd")


func _initialize() -> void:
	var out: Array = []
	for id in GameData.CARDS:
		out.append(_entry(str(id)))
	# 彩蛋卡不在 CARDS 里，单独补一条
	out.append(_entry("ace"))

	var payload := {
		"tier_names": GameData.TIER_NAMES,
		"bet_gain": Gambler.BASE_BET_GAIN,
		"cards": out,
	}
	var f := FileAccess.open("res://docs/cards_dump.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(payload, "  "))
	f.close()
	print("DUMPED ", out.size(), " cards")
	quit(0)


func _entry(id: String) -> Dictionary:
	var card: Dictionary = GameData.make_card(id, 1, "")
	var def: Dictionary = GameData.card_def(card)
	var descs: Array = []
	var bet1: Array = []
	var bet2: Array = []
	var bet3: Array = []
	for lv in [1, 2, 3]:
		var c: Dictionary = GameData.make_card(id, lv, "")
		descs.append(GameData.card_desc(c))
		bet1.append(GameData.desc_at_bet(c, 1))
		bet2.append(GameData.desc_at_bet(c, 2))
		bet3.append(GameData.desc_at_bet(c, 3))
	return {
		"id": id,
		"name": GameData.card_name(card),
		"tier": int(def.get("tier", 0)),
		"tier_name": GameData.TIER_NAMES[int(def.get("tier", 0))],
		"tags": def.get("tags", []),
		"short": str(def.get("desc", "")),
		"desc": descs,
		"bet1": bet1,
		"bet2": bet2,
		"bet3": bet3,
		"strategy": GameData.card_strategy(id),
		"body": GameData.codex_body(id),
	}
