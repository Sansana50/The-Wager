extends SceneTree
# 把游戏内容导成 JSON，给文档生成脚本用。
# 跑法：godot --headless --path godot-m0 --script res://tools/dump_content.gd
# 输出：godot-m0/docs/content.json

const GameData = preload("res://scripts/game_data.gd")
const Profile = preload("res://scripts/profile.gd")


func _init() -> void:
	var out := {}

	var cards: Array = []
	for id in GameData.CARDS.keys():
		var def: Dictionary = GameData.CARDS[id]
		var lv1: Dictionary = GameData.make_card(id, 1, "")
		var lv2: Dictionary = GameData.make_card(id, 2, "")
		var lv3: Dictionary = GameData.make_card(id, 3, "")
		cards.append({
			"id": id,
			"name": def.get("name", id),
			"tier": int(def.get("tier", 0)) + 1,
			"tier_name": GameData.TIER_NAMES[int(def.get("tier", 0))],
			"tags": def.get("tags", []),
			"desc": def.get("desc", ""),
			"descs": [
				GameData.card_desc(lv1),
				GameData.card_desc(lv2),
				GameData.card_desc(lv3),
			],
			"strategy": GameData.card_strategy(id),
			"prices": [
				GameData.card_price(lv1),
				GameData.card_price(lv2),
				GameData.card_price(lv3),
			],
			"price_affix": GameData.card_price(GameData.make_card(id, 1, "spread")),
			"upgrade_cost": [
				GameData.card_price(lv2) - GameData.card_price(lv1),
				GameData.card_price(lv3) - GameData.card_price(lv2),
			],
		})
	out["cards"] = cards

	var affixes: Array = []
	for key in GameData.AFFIXES.keys():
		affixes.append({
			"id": key,
			"name": GameData.affix_name(key),
			"desc": GameData.affix_desc(key),
			"short": GameData.affix_short(key),
		})
	out["affixes"] = affixes

	var augments: Array = []
	for key in GameData.AUGMENTS.keys():
		var a: Dictionary = GameData.AUGMENTS[key]
		augments.append({
			"id": key,
			"name": a.get("name", key),
			"kind": a.get("kind", "rule"),
			"desc": a.get("desc", ""),
		})
	out["augments"] = augments

	var opponents: Array = []
	for opp in GameData.OPPONENTS:
		opponents.append({
			"name": opp.get("name", "?"),
			"tier": int(opp.get("tier", 1)),
			"bankroll": int(opp.get("bankroll", 0)),
			"bet": int(opp.get("bet", 1)),
			"cash": float(opp.get("cash", 0.8)),
			"can_bust": bool(opp.get("can_bust", false)),
			"extra_chips": int(opp.get("extra_chips", 0)),
			"rule": str(opp.get("rule", "")),
			"desc": opp.get("desc", ""),
			"deck_len": (opp.get("deck", []) as Array).size(),
			"deck": opp.get("deck", []),
		})
	out["opponents"] = opponents

	var glossary: Array = []
	for entry in GameData.GLOSSARY:
		glossary.append({"term": entry.get("term", ""), "text": entry.get("desc", "")})
	out["glossary"] = glossary

	var modes: Array = []
	for mid in [GameData.MODE_ROOKIE, GameData.MODE_NORMAL, GameData.MODE_HARD]:
		var m: Dictionary = GameData.mode(mid)
		modes.append({
			"id": mid,
			"name": m.get("name", mid),
			"fee": int(m.get("fee", 0)),
			"gold": float(m.get("gold_mult", 1.0)),
			"bankroll_mult": float(m.get("bankroll_mult", 1.0)),
			"tiers": m.get("tiers", []),
			"augments": int(m.get("augments", 3)),
			"loses_deck": bool(m.get("lose_deck", true)),
			"loot_lv2": float(m.get("loot_lv2", 0.0)),
			"loot_affix": float(m.get("loot_affix", 0.0)),
			"desc": m.get("desc", ""),
		})
	out["modes"] = modes

	out["consts"] = {
		"starting_bank": Profile.STARTING_BANK,
		"battle_bankroll": GameData.PLAYER_START_BANKROLL,
		"entry_fee": GameData.ENTRY_FEE,
		"run_hp": GameData.RUN_HP,
		"stage_length": GameData.STAGE_LENGTH,
		"max_lv": GameData.MAX_LV,
		"tier_price": GameData.TIER_PRICE,
		"price_lv_mult": GameData.PRICE_LV_MULT,
		"price_affix_mult": GameData.PRICE_AFFIX_MULT,
		"shop_slots": GameData.SHOP_SLOTS,
		"shop_refresh": GameData.SHOP_REFRESH_COST,
		"shop_lv2_chance": GameData.SHOP_LV2_CHANCE,
		"loot_choices": GameData.LOOT_CHOICES,
		"loot_affix_chance": GameData.LOOT_AFFIX_CHANCE,
		"loot_tag_weight": GameData.LOOT_TAG_WEIGHT,
		"max_augments": GameData.MAX_AUGMENTS_PER_RUN,
		"fuse_cost": Profile.FUSE_COST,
		"fuse_min_collection": Profile.FUSE_MIN_COLLECTION,
		"pawn_ratio": Profile.PAWN_REDEEM_RATIO,
		"sell_ratio": Profile.SELL_RATIO,
		"tier_names": GameData.TIER_NAMES,
		"loot_ratio": [
			GameData.LOOT_RATIO_NORMAL,
			GameData.LOOT_RATIO_MINIBOSS,
			GameData.LOOT_RATIO_BIGBOSS,
		],
	}

	var f := FileAccess.open("res://docs/content.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "  "))
	f.close()
	print("DUMPED:", ProjectSettings.globalize_path("res://docs/content.json"))
	quit()
