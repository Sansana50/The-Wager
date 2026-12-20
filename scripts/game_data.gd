extends RefCounted

const FoilStyles = preload("res://scripts/foil_styles.gd")
const ThemeFlavor = preload("res://scripts/theme_flavor.gd")

# ============================================================
#  所有数值都在这里改。
#
#  v7：
#   - 6 个敌人，按 tier 分三档，每局每档随机抽一个
#   - 20 张卡，4 个流派 + 混搭
# ============================================================

# ---------------- 卡的分级：小注 / 中注 / 重注 ----------------
# 分级 = 下注的大小，不是"好卡/废卡"。
#   小注：无副作用、上限低，负责稳定铺路
#   中注：标准强度
#   重注：上限高，但带明确代价（成功率、本金、保险）
const TIER_NAMES := ["小注", "中注", "重注"]
const TIER_COLORS := [
	Color("#7FA08C"),
	Color("#5B9BD5"),
	Color("#E08A3C"),
]

const CARDS := {
	# ================= 压：一回合爆量 =================
	"press": {"name": "压注", "tier": 0, "tags": ["压"],
		"desc": "倍率 +1 / +3 / +6（按押注）。"},
	"point": {"name": "点数", "tier": 0, "tags": ["压"],
		"desc": "倍率按押注涨；下一张牌不花筹码。"},
	"probe": {"name": "试探", "tier": 0, "tags": ["压"],
		"desc": "倍率 +2，跟押注无关。"},
	"bluff": {"name": "虚张", "tier": 0, "tags": ["压"],
		"desc": "倍率按押注涨；首押额外 +1 筹码。"},
	"insight": {"name": "看牌", "tier": 1, "tags": ["压"],
		"desc": "倍率按押注涨；本次成功率 +20%。"},
	"chain": {"name": "连环", "tier": 1, "tags": ["压"],
		"desc": "第 1 张 ×1、第 2 张 ×2、第 3 张 ×3。"},
	"squeeze": {"name": "挤压", "tier": 1, "tags": ["压"],
		"desc": "倍率按押注涨 + 剩余手牌数。"},
	"double": {"name": "加倍", "tier": 2, "tags": ["压"],
		"desc": "倍率涨幅 ×2，本次成功率 -15%。"},
	"allin": {"name": "孤注", "tier": 2, "tags": ["压", "穷"],
		"desc": "倍率涨幅 ×2，失去押注数本金。"},

	# ================= 守：扛住再变现 =================
	"guard": {"name": "护盘", "tier": 0, "tags": ["守"],
		"desc": "倍率按押注涨；保险 +押注×3。"},
	"buffer": {"name": "缓冲", "tier": 0, "tags": ["守"],
		"desc": "倍率 +1；保险 +押注×4。"},
	"brace": {"name": "撑住", "tier": 0, "tags": ["守"],
		"desc": "倍率按押注涨；拿回 1 个筹码。"},
	"watch": {"name": "观望", "tier": 0, "tags": ["守"],
		"desc": "倍率按押注涨；抽 1 张牌。"},
	"bulwark": {"name": "铁壁", "tier": 1, "tags": ["守"],
		"desc": "倍率按押注涨；保险 +押注×6。"},
	"hedge": {"name": "对冲", "tier": 1, "tags": ["守"],
		"desc": "倍率按押注涨；伤害 +30%。"},
	"ledger": {"name": "铁账", "tier": 1, "tags": ["守"],
		"desc": "倍率按押注涨；同时给保险和伤害。"},
	"moat": {"name": "护城河", "tier": 2, "tags": ["守"],
		"desc": "倍率按押注涨；保险 +押注×5，留到下回合。"},
	"convert": {"name": "变现", "tier": 2, "tags": ["守"],
		"desc": "保险全换成伤害：每 10 点 +15%。"},

	# ================= 穷：本金越低越狠 =================
	"scrape": {"name": "刮底", "tier": 0, "tags": ["穷"],
		"desc": "倍率按押注涨；本金 ≤50 再 +1 筹码。"},
	"grit": {"name": "咬牙", "tier": 0, "tags": ["穷"],
		"desc": "倍率按押注涨，再 +1。"},
	"thin": {"name": "削薄", "tier": 0, "tags": ["穷"],
		"desc": "失去 3 本金；倍率按押注涨 +2。"},
	"riposte": {"name": "反扑", "tier": 0, "tags": ["穷"],
		"desc": "倍率按押注涨；每少 10 点本金，伤害 +12%。"},
	"laststand": {"name": "末路", "tier": 1, "tags": ["穷"],
		"desc": "本金 ≤30 时，倍率涨幅 ×3。"},
	"bloodpact": {"name": "血契", "tier": 1, "tags": ["穷"],
		"desc": "失去 5 本金；倍率涨幅 ×2。"},
	"lastgasp": {"name": "绝境", "tier": 1, "tags": ["穷"],
		"desc": "倍率按押注涨；本回合免一次爆。"},
	"burn": {"name": "破釜", "tier": 2, "tags": ["穷"],
		"desc": "失去一半本金；倍率涨幅 ×4。"},
	"deathbed": {"name": "濒死", "tier": 2, "tags": ["穷"],
		"desc": "伤害 +75%；本金 ≤20 时 +125%。"},

	# ================= 快：筹码与抽牌 =================
	"greedy": {"name": "贪手", "tier": 0, "tags": ["快"],
		"desc": "倍率按押注涨；+2 筹码。"},
	"tally": {"name": "记账", "tier": 0, "tags": ["快"],
		"desc": "抽 1 张牌，并 +1 筹码。"},
	"coin": {"name": "零钱", "tier": 0, "tags": ["快"],
		"desc": "倍率按押注涨；剩余筹码 ≥5 再 +2。"},
	"skim": {"name": "抽水", "tier": 0, "tags": ["快"],
		"desc": "倍率按押注涨；抽等于押注的牌。"},
	"mint": {"name": "印钞", "tier": 1, "tags": ["快"],
		"desc": "倍率按押注涨；筹码 += 剩余手牌数。"},
	"interest": {"name": "利息", "tier": 1, "tags": ["快"],
		"desc": "倍率按押注涨；筹码 += 已押次数×2。"},
	"reshuffle": {"name": "洗牌", "tier": 1, "tags": ["快"],
		"desc": "弃手重抽等量；倍率按押注涨。"},
	"jackpot": {"name": "头奖", "tier": 2, "tags": ["快"],
		"desc": "抽 3 张；每抽到 1 张，倍率 +1。"},
	"overdraft": {"name": "透支", "tier": 2, "tags": ["快"],
		"desc": "立即 +5 筹码（可超上限）。"},
}


# ============================================================
#  隐藏卡：不进图鉴、不进卡店、不掉落、不合成
#
#  唯一入口是彩蛋事件「零爆牌击败 庄家·本尊」。
#  定义放在 CARDS 外面，是为了让所有遍历 CARDS 的地方
#  （图鉴 / 卡店 / 掉落池 / 合成组）天然看不到它。
# ============================================================
const HIDDEN_CARDS := {
	"ace": {"name": "底牌", "tier": 2, "tags": ["压"],
		"desc": "庄家藏起来的那张牌。"},
}


# ============================================================
#  卡实例：{id, lv, affix, uid}
#
#  同一张「压注」可以有多份实例（不同等级 / 不同词条 / 不同 uid）。
#  uid 才是身份：卡组按 uid 认牌，所以合成、买卖产物都要拿新 uid。
# ============================================================
const MAX_LV := 3

static var _uid_seq := 0


static func next_uid() -> int:
	_uid_seq += 1
	return _uid_seq


# 存档用：当前发到几号了 / 读档后把计数抬到安全线以上，避免 uid 撞车
static func peek_uid() -> int:
	return _uid_seq


static func raise_uid(floor_uid: int) -> void:
	_uid_seq = maxi(_uid_seq, floor_uid)


static func make_card(id: String, lv: int = 1, affix: String = "",
		foil: int = 0, foil_seed: int = 0) -> Dictionary:
	return {
		"id": id,
		"lv": clampi(lv, 1, MAX_LV),
		"affix": affix,
		"uid": next_uid(),
		# 镭射是「这一份」卡自己的属性，不是模板的（见 FoilStyles 的注释）。
		# foil = 0 表示没有；1-15 是样式索引；foil_seed 派生每种样式的随机参数，
		# 让同一款样式在两张卡上也长得不一样。
		"foil": clampi(foil, 0, 99),
		"foil_seed": foil_seed,
	}


# 字符串 / 半成品字典 → 完整实例。已经有 uid 的保留原来的。
static func normalize(card) -> Dictionary:
	if card is String or card is StringName:
		return make_card(str(card))
	var uid := int(card.get("uid", 0))
	if uid <= 0:
		uid = next_uid()
	return {
		"id": str(card.get("id", "")),
		"lv": clampi(int(card.get("lv", 1)), 1, MAX_LV),
		"affix": str(card.get("affix", "")),
		"uid": uid,
		"foil": clampi(int(card.get("foil", 0)), 0, 99),
		"foil_seed": int(card.get("foil_seed", 0)),
	}


# 镭射字段的安全读取（老存档里的卡没有这两个键）
static func card_foil(card) -> int:
	if card is String or card is StringName or typeof(card) != TYPE_DICTIONARY:
		return 0
	return clampi(int(card.get("foil", 0)), 0, 99)


static func card_foil_seed(card) -> int:
	if card is String or card is StringName or typeof(card) != TYPE_DICTIONARY:
		return 0
	return int(card.get("foil_seed", 0))


static func normalize_deck(cards) -> Array:
	var out: Array = []
	for c in cards:
		out.append(normalize(c))
	return out


static func card_uid(card) -> int:
	if card is String or card is StringName:
		return 0
	return int(card.get("uid", 0))


static func card_id(card) -> String:
	if card is String or card is StringName:
		return str(card)
	return str(card.get("id", ""))


static func card_def(card) -> Dictionary:
	var id := card_id(card)
	var def: Dictionary = CARDS.get(id, {})
	if def.is_empty():
		# 隐藏卡（底牌）不进 CARDS：图鉴/卡店/掉落池遍历不到它
		def = HIDDEN_CARDS.get(id, {})
	return def


static func opponent_id(opp) -> String:
	return str(opp.get("id", ""))


# 彩蛋「底牌」的解锁条件：这场是 庄家·本尊，且整场零爆牌。
static func ace_condition(opp_id: String, busts: int) -> bool:
	return opp_id == "boss" and busts <= 0


# ============================================================
#  卡牌编辑器覆盖层（user://card_overrides.cfg）
#
#  卡面文字用 CARD_DESC，战斗中再按押注档位换成真数字（见 desc_at_bet）
#  描述，改动存在 user://card_overrides.cfg 里；card_name() /
#  card_desc() 优先读它，删掉文件或点「全部还原」即恢复原版数据。
#  覆盖只改显示文本，不碰任何数值（伤害/倍率/价格都不变）。
# ============================================================
const CARD_OVERRIDE_PATH := "user://card_overrides.cfg"

# 测试可以用临时路径替换（与 Settings.PATH 同一套隔离思路）；
# 换路径时顺便把已加载的缓存作废。
static var override_path := CARD_OVERRIDE_PATH
static var _overrides: Dictionary = {}
static var _overrides_loaded := false


static func load_overrides() -> void:
	if _overrides_loaded:
		return
	_overrides_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(override_path) != OK:
		return
	for id in cfg.get_sections():
		var d := {}
		if cfg.has_section_key(id, "name"):
			d["name"] = str(cfg.get_value(id, "name"))
		for i in 3:
			var key := "desc%d" % i
			if cfg.has_section_key(id, key):
				d[key] = str(cfg.get_value(id, key))
		if not d.is_empty():
			_overrides[id] = d


static func override_get(id: String) -> Dictionary:
	load_overrides()
	return _overrides.get(id, {})


# 只改内存，不写盘；编辑器点「保存」时才会 override_save()。
static func override_set(id: String, new_name: String, desc0: String, desc1: String, desc2: String) -> void:
	load_overrides()
	_overrides[id] = {"name": new_name, "desc0": desc0, "desc1": desc1, "desc2": desc2}


static func override_clear(id: String) -> void:
	load_overrides()
	_overrides.erase(id)


static func override_clear_all() -> void:
	load_overrides()
	_overrides.clear()


static func override_save() -> void:
	var cfg := ConfigFile.new()
	for id in _overrides.keys():
		var d: Dictionary = _overrides[id]
		for key in d.keys():
			cfg.set_value(str(id), str(key), str(d[key]))
	cfg.save(override_path)


static func _override_text(id: String, key: String) -> String:
	var ov := override_get(id)
	if ov.has(key):
		var text := str(ov[key]).strip_edges()
		if text != "":
			return text
	return ""


static func card_name(card) -> String:
	var id := card_id(card)
	var over := _override_text(id, "name")
	var base := over if over != "" else str(card_def(card).get("name", "?"))
	return ThemeFlavor.card_name(id, base)


static func card_desc(card) -> String:
	var id := card_id(card)
	var lv := card_lv(card)
	var over := _override_text(id, "desc%d" % (lv - 1))
	if over != "":
		return over
	if CARD_DESC.has(id):
		var arr: Array = CARD_DESC[id]
		return str(arr[clampi(lv, 1, arr.size()) - 1])
	return str(card_def(card).get("desc", ""))


# ============================================================
#  战斗手牌卡面的动态文案（「数字放前面」）
#
#  战斗里选中押注档位后，手牌上的「按押注涨」「涨幅 ×N」全部换算成
#  当前档位的数字（押 1/2/3 基础涨幅 +1/+3/+6），数字放前面。
#  只用于战斗手牌（main._refresh_hand 传入），图鉴 / 卡店 / 编辑器 /
#  悬停预览一律走 card_desc 原版。
#
#  数字必须和 combat._apply_card_effects 的结算完全一致，所以这里
#  复用 CARD_LV 并硬写同一套公式（tests/test_desc_bet.gd 逐卡对照）。
#  百分比按「相对兑现系数 0.4」换算：+0.12 兑现 = 伤害 +30%。
# ============================================================
static func desc_at_bet(card, bet: int) -> String:
	var id := card_id(card)
	var lv := clampi(card_lv(card), 1, MAX_LV)
	var b := clampi(bet, 1, MAX_BET)
	var g: int = [0, 1, 3, 6][b]          # 押 1/2/3 的基础倍率涨幅
	match id:
		"press":
			return "+%d 倍率。" % (g + lv_int(card, "gain", 0))
		"point":
			var free_txt := "下一张牌不花筹码" if lv == 1 else "下两张牌不花筹码"
			return "+%d 倍率；%s。" % [g + lv_int(card, "gain", 0), free_txt]
		"bluff":
			return "+%d 倍率；首押回 %d 筹码。" % [g, lv_int(card, "chips", 1)]
		"insight":
			return "+%d 倍率；本回合成功率 +%d%%。" % [g, int(lv_val(card, "cut", 0.20) * 100.0)]
		"squeeze":
			if lv == 1:
				return "+%d 倍率；再加剩余手牌数。" % g
			return "+%d 倍率；再加手牌数 ×%d。" % [g, lv_int(card, "hand_mul", 1)]
		"double":
			return "+%d 倍率；本回合成功率降低 15%%。" % int(round(float(g) * lv_val(card, "gain_mul", 2.0)))
		"allin":
			return "+%d 倍率；失去 %d 本金。" % [int(round(float(g) * lv_val(card, "gain_mul", 2.0))), b]
		"probe":
			return "+%d 倍率，跟押注无关。" % lv_int(card, "probe", 2)
		"chain":
			var add := lv_int(card, "add", 0)
			return "+%d / +%d / +%d。" % [g + add, g * 2 + add, g * 3 + add]
		"guard":
			return "+%d 倍率；+%d 保险。" % [g, b * lv_int(card, "ins", 3)]
		"buffer":
			return "+%d 倍率；+%d 保险。" % [1 + lv_int(card, "gain", 0), b * lv_int(card, "ins", 4)]
		"brace":
			return "+%d 倍率；拿回 %d 筹码。" % [g, lv_int(card, "chips", 1)]
		"watch":
			return "+%d 倍率；抽 %d 张牌。" % [g + lv_int(card, "gain", 0), lv_int(card, "draw", 1)]
		"bulwark":
			return "+%d 倍率；+%d 保险。" % [g, b * lv_int(card, "ins", 6)]
		"hedge":
			return "+%d 倍率；本回合伤害 +%d%%。" % [g, int(round(lv_val(card, "cash", 0.12) * 250.0))]
		"ledger":
			return "+%d 倍率；+%d 保险，伤害 +%d%%。" % [g, b * lv_int(card, "ins", 4), int(round(lv_val(card, "cash_per_bet", 0.04) * 250.0 * float(b)))]
		"moat":
			return "+%d 倍率；+%d 保险，留到下回合。" % [g, b * lv_int(card, "ins", 5)]
		"convert":
			var per := int(round(lv_val(card, "convert", 0.15) * 100.0))
			if lv >= 3:
				return "+%d 倍率；每 10 点保险，伤害 +%d%%，保留一半保险。" % [g, per]
			return "+%d 倍率；每 10 点保险，伤害 +%d%%。" % [g, per]
		"scrape":
			return "+%d 倍率；本金 ≤%d 时 +%d 筹码。" % [g, lv_int(card, "line", 50), lv_int(card, "chips", 1)]
		"grit":
			return "+%d 倍率。" % (g + lv_int(card, "gain", 1))
		"thin":
			return "+%d 倍率；失去 3 本金。" % (g + lv_int(card, "gain", 2))
		"riposte":
			return "+%d 倍率；每少 10 本金，伤害 +%d%%。" % [g, int(lv_val(card, "cash_per_lost", 0.05) / 0.4 * 100.0)]
		"laststand":
			return "+%d 倍率；本金 ≤%d 时 +%d。" % [g, lv_int(card, "line", 30), int(round(float(g) * lv_val(card, "mul", 3.0)))]
		"bloodpact":
			return "+%d 倍率；失去 5 本金。" % int(round(float(g) * lv_val(card, "gain_mul", 2.0)))
		"lastgasp":
			return "+%d 倍率；本回合免%s爆牌。" % [g, ["一次", "两次", "三次"][lv - 1]]
		"burn":
			var keep_txt := "一半" if lv_val(card, "keep", 0.5) < 0.6 else "三分之一"
			return "+%d 倍率；失去%s本金。" % [int(round(float(g) * lv_val(card, "gain_mul", 4.0))), keep_txt]
		"deathbed":
			return "+%d 倍率；伤害 +%d%%；本金 ≤%d 时 +%d%%。" % [g, int(round(lv_val(card, "dmg", 0.75) * 100.0)), lv_int(card, "line", 20), int(round(lv_val(card, "dmg_low", 1.25) * 100.0))]
		"greedy":
			return "+%d 倍率；+%d 筹码。" % [g, lv_int(card, "chips", 2)]
		"tally":
			return "+%d 倍率；抽 %d 张牌，+%d 筹码。" % [g, lv_int(card, "draw", 1), lv_int(card, "chips", 1)]
		"coin":
			return "+%d 倍率；剩余筹码 ≥%d 时再 +%d。" % [g, lv_int(card, "line", 5), lv_int(card, "gain", 2)]
		"skim":
			return "+%d 倍率；抽 %d 张牌。" % [g, b + lv_int(card, "draw_bonus", 0)]
		"mint":
			return "+%d 倍率；每张剩余手牌 +%d 筹码。" % [g, lv_int(card, "hand_mul", 1)]
		"interest":
			return "+%d 倍率；本回合每打过 1 张牌 +%d 筹码。" % [g, lv_int(card, "bet_mul", 2)]
		"reshuffle":
			if lv == 1:
				return "+%d 倍率；弃手重抽等量。" % g
			return "+%d 倍率；弃手重抽多 %d 张。" % [g + lv_int(card, "gain", 0), lv_int(card, "draw_bonus", 0)]
		"jackpot":
			return "+%d 倍率；抽 %d 张，每抽到 1 张 +%d。" % [g, lv_int(card, "draw", 3), lv_int(card, "per_draw", 1)]
		"overdraft":
			return "+%d 倍率；+%d 筹码（可超上限）。" % [g, lv_int(card, "chips", 5)]
		"ace":
			return "+6 倍率；兑现系数 0.8。"
	return card_desc(card)


# 卡店 / 卡组页面用：三档押注的数值一次全列出来，会随押注变的数字写成
# 「+1/+3/+6」（押 1/2/3），不随押注变的部分照旧。这样两个页面不需要
# 「描述按 押 1/押 2/押 3」切换器，一眼看全三档。
# 与 desc_at_bet 的公式必须一致（tests/test_desc_bet.gd 逐卡对照）。
static func desc_all_bets(card) -> String:
	var id := card_id(card)
	var lv := clampi(card_lv(card), 1, MAX_LV)
	var a := lv_int(card, "gain", 0)
	var g1 := 1 + a
	var g2 := 3 + a
	var g3 := 6 + a
	match id:
		"press":
			return "+%d/+%d/+%d 倍率。" % [g1, g2, g3]
		"point":
			var free_txt := "下一张牌不花筹码" if lv == 1 else "下两张牌不花筹码"
			return "+%d/+%d/+%d 倍率；%s。" % [g1, g2, g3, free_txt]
		"bluff":
			return "+%d/+%d/+%d 倍率；首押回 %d 筹码。" % [g1, g2, g3, lv_int(card, "chips", 1)]
		"insight":
			return "+%d/+%d/+%d 倍率；本回合成功率 +%d%%。" % [g1, g2, g3, int(lv_val(card, "cut", 0.20) * 100.0)]
		"squeeze":
			if lv == 1:
				return "+%d/+%d/+%d 倍率；再加剩余手牌数。" % [g1, g2, g3]
			return "+%d/+%d/+%d 倍率；再加手牌数 ×%d。" % [g1, g2, g3, lv_int(card, "hand_mul", 1)]
		"double":
			var m1 := lv_val(card, "gain_mul", 2.0)
			return "+%d/+%d/+%d 倍率；本回合成功率降低 15%%。" % [int(round(1.0 * m1)), int(round(3.0 * m1)), int(round(6.0 * m1))]
		"allin":
			var m2 := lv_val(card, "gain_mul", 2.0)
			return "+%d/+%d/+%d 倍率；失去 1/2/3 本金。" % [int(round(1.0 * m2)), int(round(3.0 * m2)), int(round(6.0 * m2))]
		"probe":
			return "+%d 倍率，跟押注无关。" % lv_int(card, "probe", 2)
		"chain":
			var cadd := lv_int(card, "add", 0)
			return "+%d/+%d/+%d 倍率（第 N 张 ×N，再 +%d）。" % [1 + cadd, 3 + cadd, 6 + cadd, cadd]
		"guard":
			var i1 := lv_int(card, "ins", 3)
			return "+%d/+%d/+%d 倍率；+%d/+%d/+%d 保险。" % [g1, g2, g3, i1, i1 * 2, i1 * 3]
		"buffer":
			var i2 := lv_int(card, "ins", 4)
			return "+%d 倍率；+%d/+%d/+%d 保险。" % [1 + lv_int(card, "gain", 0), i2, i2 * 2, i2 * 3]
		"brace":
			return "+%d/+%d/+%d 倍率；拿回 %d 筹码。" % [g1, g2, g3, lv_int(card, "chips", 1)]
		"watch":
			return "+%d/+%d/+%d 倍率；抽 %d 张牌。" % [g1, g2, g3, lv_int(card, "draw", 1)]
		"bulwark":
			var i3 := lv_int(card, "ins", 6)
			return "+%d/+%d/+%d 倍率；+%d/+%d/+%d 保险。" % [g1, g2, g3, i3, i3 * 2, i3 * 3]
		"hedge":
			return "+%d/+%d/+%d 倍率；本回合伤害 +%d%%。" % [g1, g2, g3, int(round(lv_val(card, "cash", 0.12) * 250.0))]
		"ledger":
			var i4 := lv_int(card, "ins", 4)
			var per := int(round(lv_val(card, "cash_per_bet", 0.04) * 250.0))
			return "+%d/+%d/+%d 倍率；+%d/+%d/+%d 保险，伤害 +%d/%d/%d%%。" % [g1, g2, g3, i4, i4 * 2, i4 * 3, per, per * 2, per * 3]
		"moat":
			var i5 := lv_int(card, "ins", 5)
			return "+%d/+%d/+%d 倍率；+%d/+%d/+%d 保险，留到下回合。" % [g1, g2, g3, i5, i5 * 2, i5 * 3]
		"convert":
			var per2 := int(round(lv_val(card, "convert", 0.15) * 100.0))
			if lv >= 3:
				return "+%d/+%d/+%d 倍率；每 10 点保险，伤害 +%d%%，保留一半保险。" % [g1, g2, g3, per2]
			return "+%d/+%d/+%d 倍率；每 10 点保险，伤害 +%d%%。" % [g1, g2, g3, per2]
		"scrape":
			return "+%d/+%d/+%d 倍率；本金 ≤%d 时 +%d 筹码。" % [g1, g2, g3, lv_int(card, "line", 50), lv_int(card, "chips", 1)]
		"grit":
			var a2 := lv_int(card, "gain", 1)
			return "+%d/+%d/+%d 倍率。" % [1 + a2, 3 + a2, 6 + a2]
		"thin":
			var a3 := lv_int(card, "gain", 2)
			return "+%d/+%d/+%d 倍率；失去 3 本金。" % [1 + a3, 3 + a3, 6 + a3]
		"riposte":
			return "+%d/+%d/+%d 倍率；每少 10 本金，伤害 +%d%%。" % [g1, g2, g3, int(lv_val(card, "cash_per_lost", 0.05) / 0.4 * 100.0)]
		"laststand":
			var mm := lv_val(card, "mul", 3.0)
			return "+%d/+%d/+%d 倍率；本金 ≤%d 时 +%d/+%d/+%d。" % [g1, g2, g3, lv_int(card, "line", 30), int(round(1.0 * mm)), int(round(3.0 * mm)), int(round(6.0 * mm))]
		"bloodpact":
			var mb := lv_val(card, "gain_mul", 2.0)
			return "+%d/+%d/+%d 倍率；失去 5 本金。" % [int(round(1.0 * mb)), int(round(3.0 * mb)), int(round(6.0 * mb))]
		"lastgasp":
			return "+%d/+%d/+%d 倍率；本回合免%s爆牌。" % [g1, g2, g3, ["一次", "两次", "三次"][lv - 1]]
		"burn":
			var keep_txt := "一半" if lv_val(card, "keep", 0.5) < 0.6 else "三分之一"
			var mbr := lv_val(card, "gain_mul", 4.0)
			return "+%d/+%d/+%d 倍率；失去%s本金。" % [int(round(1.0 * mbr)), int(round(3.0 * mbr)), int(round(6.0 * mbr)), keep_txt]
		"deathbed":
			return "+%d/+%d/+%d 倍率；伤害 +%d%%；本金 ≤%d 时 +%d%%。" % [g1, g2, g3, int(round(lv_val(card, "dmg", 0.75) * 100.0)), lv_int(card, "line", 20), int(round(lv_val(card, "dmg_low", 1.25) * 100.0))]
		"greedy":
			return "+%d/+%d/+%d 倍率；+%d 筹码。" % [g1, g2, g3, lv_int(card, "chips", 2)]
		"tally":
			return "+%d/+%d/+%d 倍率；抽 %d 张牌，+%d 筹码。" % [g1, g2, g3, lv_int(card, "draw", 1), lv_int(card, "chips", 1)]
		"coin":
			# coin 的 gain 是「条件满足时再 +N」，不进基础倍率（与 desc_at_bet 一致）
			return "+1/+3/+6 倍率；剩余筹码 ≥%d 时再 +%d。" % [lv_int(card, "line", 5), lv_int(card, "gain", 2)]
		"skim":
			var db := lv_int(card, "draw_bonus", 0)
			return "+%d/+%d/+%d 倍率；抽 %d/%d/%d 张牌。" % [g1, g2, g3, 1 + db, 2 + db, 3 + db]
		"mint":
			return "+%d/+%d/+%d 倍率；每张剩余手牌 +%d 筹码。" % [g1, g2, g3, lv_int(card, "hand_mul", 1)]
		"interest":
			return "+%d/+%d/+%d 倍率；本回合每打过 1 张牌 +%d 筹码。" % [g1, g2, g3, lv_int(card, "bet_mul", 2)]
		"reshuffle":
			if lv == 1:
				return "+%d/+%d/+%d 倍率；弃手重抽等量。" % [g1, g2, g3]
			return "+%d/+%d/+%d 倍率；弃手重抽多 %d 张。" % [g1, g2, g3, lv_int(card, "draw_bonus", 0)]
		"jackpot":
			return "+%d/+%d/+%d 倍率；抽 %d 张，每抽到 1 张 +%d。" % [g1, g2, g3, lv_int(card, "draw", 3), lv_int(card, "per_draw", 1)]
		"overdraft":
			return "+%d/+%d/+%d 倍率；+%d 筹码（可超上限）。" % [g1, g2, g3, lv_int(card, "chips", 5)]
		"ace":
			return "+6 倍率；兑现系数 0.8。"
	return card_desc(card)


static func card_tier(card) -> int:
	return clampi(int(card_def(card).get("tier", 0)), 0, TIER_NAMES.size() - 1)


static func card_tags(card) -> Array:
	return card_def(card).get("tags", [])


static func card_lv(card) -> int:
	if card is String or card is StringName:
		return 1
	return maxi(1, int(card.get("lv", 1)))


static func card_affix(card) -> String:
	if card is String or card is StringName:
		return ""
	return str(card.get("affix", ""))


# 卡面上要额外显示的东西（等级 / 词条），没有就返回空串
static func card_badge(card) -> String:
	if card is String or card is StringName:
		return ""
	var parts: Array[String] = []
	var lv := int(card.get("lv", 1))
	if lv > 1:
		parts.append("Lv%d" % lv)
	var affix := str(card.get("affix", ""))
	if affix != "":
		parts.append(affix_name(affix))
	return "　".join(parts)


# 罗马数字等级：卡面左上角用
const ROMAN := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]


static func roman_level(lv: int) -> String:
	if lv >= 1 and lv < ROMAN.size():
		return ROMAN[lv]
	return str(lv)


# 词条的一行版说明（卡面写不下完整 desc，图鉴里才有全文）
static func affix_short(id: String) -> String:
	return str(AFFIXES.get(id, {}).get("short", ""))


# ============================================================
#  卡牌等级（Lv1 / Lv2 / Lv3）
#
#  规则只有一条：**等级管数值，词条管机制**。
#  合成产物没有词条，所以这条界线是机制自带的，不靠玩家自觉。
#
#  CARD_LV 只写「会随等级变化的那一项」，三项依次是 Lv1/Lv2/Lv3。
#  没写进来的项，所有等级都一样 —— 尤其是「代价」：
#  加倍永远 -15% 成功率，血契永远掉 5 血，削薄永远掉 3 血。
#  升级只放大收益，绝不放大风险。
# ============================================================
const CARD_LV := {
	# ---- 压 ----
	"press":       {"gain": [0, 1, 2]},
	"point":       {"free": [1, 2, 2], "gain": [0, 0, 2]},
	"probe":       {"probe": [2, 3, 4]},
	"bluff":       {"chips": [1, 2, 3]},
	"insight":     {"cut": [0.20, 0.30, 0.45]},
	"chain":       {"add": [0, 3, 6]},
	"squeeze":     {"hand_mul": [1, 2, 3]},
	"double":      {"gain_mul": [2.0, 2.25, 2.5]},
	"allin":       {"gain_mul": [2.0, 2.25, 2.5]},
	# ---- 守 ----
	"guard":       {"ins": [3, 4, 6]},
	"buffer":      {"ins": [4, 6, 8], "gain": [0, 0, 1]},
	"brace":       {"chips": [1, 2, 3]},
	"watch":       {"draw": [1, 2, 2], "gain": [0, 0, 1]},
	"bulwark":     {"ins": [6, 8, 11]},
	"hedge":       {"cash": [0.12, 0.18, 0.26]},
	"ledger":      {"ins": [4, 5, 7], "cash_per_bet": [0.04, 0.06, 0.08]},
	"moat":        {"ins": [5, 7, 9]},
	"convert":     {"convert": [0.15, 0.22, 0.30], "keep": [0.0, 0.0, 0.5]},
	# ---- 穷 ----
	"scrape":      {"chips": [1, 2, 2], "line": [50, 50, 70]},
	"grit":        {"gain": [1, 2, 3]},
	"thin":        {"gain": [2, 3, 5]},
	"riposte":     {"cash_per_lost": [0.05, 0.064, 0.088]},
	"laststand":   {"line": [30, 40, 50], "mul": [3.0, 3.0, 3.5]},
	"bloodpact":   {"gain_mul": [2.0, 2.25, 2.5]},
	"lastgasp":    {"immune": [1, 2, 3]},
	"burn":        {"gain_mul": [4.0, 4.25, 4.5], "keep": [0.5, 0.5, 0.6667]},
	"deathbed":    {"dmg": [0.75, 1.0, 1.3], "line": [20, 30, 40], "dmg_low": [1.25, 1.6, 2.0]},
	# ---- 快 ----
	"greedy":      {"chips": [2, 3, 4]},
	"tally":       {"chips": [1, 2, 2], "draw": [1, 1, 2]},
	"coin":        {"line": [5, 4, 3], "gain": [2, 2, 3]},
	"skim":        {"draw_bonus": [0, 1, 2]},
	"mint":        {"hand_mul": [1, 2, 3]},
	"interest":    {"bet_mul": [2, 3, 4]},
	"reshuffle":   {"draw_bonus": [0, 1, 2], "gain": [0, 0, 1]},
	"jackpot":     {"draw": [3, 3, 4], "per_draw": [1, 2, 2]},
	"overdraft":   {"chips": [5, 7, 10]},
	"ace":         {"gain": [6, 6, 6]},
}


# 卡面描述：三个等级各一份。写死了才不会出现「卡面写着 Lv1 的数字」。
const CARD_DESC := {
	"press": ["倍率 +1 / +3 / +6（按押注）。", "倍率 +2 / +4 / +7（按押注）。", "倍率 +3 / +5 / +8（按押注）。"],
	"point": ["倍率按押注涨；下一张牌不花筹码。", "倍率按押注涨；下两张牌不花筹码。", "倍率按押注涨；下两张不花筹码，再 +2。"],
	"probe": ["倍率 +2，跟押注无关。", "倍率 +3，跟押注无关。", "倍率 +4，跟押注无关。"],
	"bluff": ["倍率按押注涨；首押回 1 筹码。", "倍率按押注涨；首押回 2 筹码。", "倍率按押注涨；首押回 3 筹码。"],
	"insight": ["倍率按押注涨；本次成功率 +20%。", "倍率按押注涨；本次成功率 +30%。", "倍率按押注涨；本次成功率 +45%。"],
	"chain": ["第 1 张 ×1、第 2 张 ×2、第 3 张 ×3。", "倍率 ×押注次数，再 +3。", "倍率 ×押注次数，再 +6。"],
	"squeeze": ["倍率按押注涨 + 剩余手牌数。", "倍率按押注涨 + 手牌数 ×2。", "倍率按押注涨 + 手牌数 ×3。"],
	"double": ["倍率涨幅 ×2，本次成功率 -15%。", "倍率涨幅 ×2.25，本次成功率 -15%。", "倍率涨幅 ×2.5，本次成功率 -15%。"],
	"allin": ["倍率涨幅 ×2，失去押注数本金。", "倍率涨幅 ×2.25，失去押注数本金。", "倍率涨幅 ×2.5，失去押注数本金。"],
	"guard": ["倍率按押注涨；保险 +押注×3。", "倍率按押注涨；保险 +押注×4。", "倍率按押注涨；保险 +押注×6。"],
	"buffer": ["倍率 +1；保险 +押注×4。", "倍率 +1；保险 +押注×6。", "倍率 +2；保险 +押注×8。"],
	"brace": ["倍率按押注涨；拿回 1 个筹码。", "倍率按押注涨；拿回 2 个筹码。", "倍率按押注涨；拿回 3 个筹码。"],
	"watch": ["倍率按押注涨；抽 1 张牌。", "倍率按押注涨；抽 2 张牌。", "倍率按押注涨；抽 2 张，再 +1 倍率。"],
	"bulwark": ["倍率按押注涨；保险 +押注×6。", "倍率按押注涨；保险 +押注×8。", "倍率按押注涨；保险 +押注×11。"],
	"hedge": ["倍率按押注涨；本回合伤害 +30%。", "倍率按押注涨；本回合伤害 +45%。", "倍率按押注涨；本回合伤害 +65%。"],
	"ledger": ["倍率按押注涨；保险 ×4、伤害 ×10%。", "倍率按押注涨；保险 ×5、伤害 ×15%。", "倍率按押注涨；保险 ×7、伤害 ×20%。"],
	"moat": ["倍率按押注涨；保险 ×5，留到下回合。", "倍率按押注涨；保险 ×7，留到下回合。", "倍率按押注涨；保险 ×9，留到下回合。"],
	"convert": ["保险全换成伤害：每 10 点 +15%。", "保险全换成伤害：每 10 点 +22%。", "每 10 点 +30%，并保留一半保险。"],
	"scrape": ["倍率按押注涨；本金 ≤50 再 +1 筹码。", "倍率按押注涨；本金 ≤50 再 +2 筹码。", "倍率按押注涨；本金 ≤70 再 +2 筹码。"],
	"grit": ["倍率按押注涨，再 +1。", "倍率按押注涨，再 +2。", "倍率按押注涨，再 +3。"],
	"thin": ["失去 3 本金；倍率按押注涨 +2。", "失去 3 本金；倍率按押注涨 +3。", "失去 3 本金；倍率按押注涨 +5。"],
	"riposte": ["倍率按押注涨；每少 10 本金 +12% 伤害。", "倍率按押注涨；每少 10 本金 +16% 伤害。", "倍率按押注涨；每少 10 本金 +22% 伤害。"],
	"laststand": ["本金 ≤30 时，倍率涨幅 ×3。", "本金 ≤40 时，倍率涨幅 ×3。", "本金 ≤50 时，倍率涨幅 ×3.5。"],
	"bloodpact": ["失去 5 本金；倍率涨幅 ×2。", "失去 5 本金；倍率涨幅 ×2.25。", "失去 5 本金；倍率涨幅 ×2.5。"],
	"lastgasp": ["倍率按押注涨；本回合免一次爆。", "倍率按押注涨；本回合免两次爆。", "倍率按押注涨；本回合免三次爆。"],
	"burn": ["失去一半本金；倍率涨幅 ×4。", "失去一半本金；倍率涨幅 ×4.25。", "失去三分之一本金；倍率涨幅 ×4.5。"],
	"deathbed": ["伤害 +75%；本金 ≤20 时 +125%。", "伤害 +100%；本金 ≤30 时 +160%。", "伤害 +130%；本金 ≤40 时 +200%。"],
	"greedy": ["倍率按押注涨；+2 筹码。", "倍率按押注涨；+3 筹码。", "倍率按押注涨；+4 筹码。"],
	"tally": ["抽 1 张牌，并 +1 筹码。", "抽 1 张牌，并 +2 筹码。", "抽 2 张牌，并 +2 筹码。"],
	"coin": ["倍率按押注涨；剩余筹码 ≥5 再 +2。", "倍率按押注涨；剩余筹码 ≥4 再 +2。", "倍率按押注涨；剩余筹码 ≥3 再 +3。"],
	"skim": ["倍率按押注涨；抽等于押注的牌。", "倍率按押注涨；抽 押注+1 张。", "倍率按押注涨；抽 押注+2 张。"],
	"mint": ["倍率按押注涨；筹码 += 剩余手牌数。", "倍率按押注涨；筹码 += 手牌数 ×2。", "倍率按押注涨；筹码 += 手牌数 ×3。"],
	"interest": ["倍率按押注涨；筹码 += 已押×2。", "倍率按押注涨；筹码 += 已押×3。", "倍率按押注涨；筹码 += 已押×4。"],
	"reshuffle": ["弃手重抽等量；倍率按押注涨。", "弃手重抽多 1 张；倍率按押注涨。", "弃手重抽多 2 张，再 +1 倍率。"],
	"jackpot": ["抽 3 张；每抽到 1 张，倍率 +1。", "抽 3 张；每抽到 1 张，倍率 +2。", "抽 4 张；每抽到 1 张，倍率 +2。"],
	"overdraft": ["立即 +5 筹码（可超上限）。", "立即 +7 筹码（可超上限）。", "立即 +10 筹码（可超上限）。"],
	"ace": ["兑现系数 0.8；倍率 +6，跟押注无关。", "兑现系数按庄家算（0.8）；倍率 +6。", "兑现系数 0.8；倍率固定 +6。"],
}


# 读某张卡在当前等级的某个数值。没写的项返回 fallback。
static func lv_val(card, key: String, fallback = 0) -> float:
	var row: Dictionary = CARD_LV.get(card_id(card), {})
	if not row.has(key):
		return float(fallback)
	var arr: Array = row[key]
	var idx := clampi(card_lv(card), 1, arr.size()) - 1
	return float(arr[idx])


static func lv_int(card, key: String, fallback := 0) -> int:
	return int(round(lv_val(card, key, fallback)))

# 图鉴里的玩法说明：**不写具体数字**。
#
# 数字只有一个来源（CARD_LV / CARD_DESC），图鉴里的三级对比是代码生成的。
# 如果把数字也抄进这段文字里，同一个数就存在三份，改平衡时必然对不上。
# 所以这里只回答一个问题：这张牌什么时候该用。
const CARD_STRATEGY := {
	"press": "所有流派的起手牌。押得越大倍率涨得越多，成功率也越低。\n它不提供任何附赠，所以它老实、可靠、也最容易被替换。",
	"point": "先打点数，再接一张贵的牌 —— 等于白嫖一次押注。\n适合在筹码见底时强行续一口气。",
	"probe": "不管押几个筹码，它给的都是同一个数。\n押 1 时它比压注强，押 3 时它更弱 —— 用小注刷倍率，把筹码省给后面的大牌。",
	"bluff": "开局第一张打它，涨倍率又回本，这一手几乎不要钱。\n回合越早用越值。",
	"insight": "最便宜的「安全押大注」手段。\n成功率加成和押注档位无关，所以押得越大越划算。",
	"chain": "奖励一回合内连续押注，越到后面越爆炸。\n它乘在涨幅上，所以押得越大收益越高。",
	"squeeze": "牌越多越猛，和抽水、头奖是绝配。\n注意它数的是「打完这张之后」还剩的手牌。",
	"double": "重注里的核心输出，只在你能接受风险时用。\n代价是固定的成功率惩罚，和押注档位无关。",
	"allin": "和加倍一样强，但代价是掉血而不是赌概率。\n本金多、又不想赌的时候用它。",
	"guard": "保险只在本回合有效，用来挡庄家这一轮的伤害。",
	"buffer": "这一回合你不打算打输出、只想活着的时候用。",
	"brace": "这一手实际只花「押注 - 1」个筹码，押 1 时几乎是免费的。",
	"watch": "手牌不够用时的补牌，而且不亏倍率。",
	"bulwark": "保险流主力。攒够之后足够挡下庄家一回合的大部分伤害。",
	"hedge": "不用堆倍率就能提输出，和加倍、末路这类叠倍率的牌各有分工。适合打持久战。",
	"ledger": "攻守一体的中坚牌：既能扛，又能打。",
	"moat": "和其他护盾牌不同：没用完的保险会保留到下一回合。\n作用：滚雪球，攒得越久越难被打穿。",
	"convert": "把攒下来的保险一次性兑现成输出。代价：保险清零，这一回合你没有护盾。\n先用铁壁攒，再打变现 —— 这就是守流的爆发点。",
	"scrape": "穷途流的起手 —— 越穷越顺。",
	"grit": "小注时性价比最高，适合省筹码。",
	"thin": "主动把自己打薄，好让末路、反扑生效。\n它不是输出牌，它是给自己放血的开关。",
	"riposte": "越挨打越猛，穷途流的续航牌。",
	"laststand": "平时它只是一张普通的压注。\n血量低不是坏事，是弹药 —— 穷途流的总攻牌。",
	"bloodpact": "用血换倍率，而且掉的血同时喂饱末路和反扑。",
	"lastgasp": "一张「押大注也不会死」的免死金牌。\n那一次爆掉会被吃掉：倍率不归 1、不掉本金。",
	"burn": "真正的拼命牌，血量剩一半时打它。\n它和末路、濒死是同一套逻辑：把自己逼到绝境，再一次性还清。",
	"deathbed": "不碰倍率，直接放大最终伤害，和堆倍率的牌叠加。",
	"greedy": "净赚筹码，押 1 时等于白赚。",
	"tally": "手牌或筹码见底时的急救牌。押 1 打它，净消耗 0 筹码。",
	"coin": "奖励「攒着不花」，适合先囤筹码再一口气打的玩法。",
	"skim": "一次把手牌补满，适合接挤压、头奖。",
	"mint": "先抽牌再印钞，能把筹码一口气拉满。",
	"interest": "越到回合后段越强，适合长回合。",
	"reshuffle": "手牌全是不想打的牌时的重来键。",
	"jackpot": "手牌瞬间变多，配合挤压能一次打出巨量。",
	"overdraft": "救火加爆发。筹码快见底时打它，等于续了一条命。\n它给的筹码可以超过上限，所以能让这回合打出远超平时的牌数。",
	"ace": "庄家藏起来的那张牌：兑现系数 0.8、倍率固定 +6，押 1 个筹码就是满额伤害。",
}


static func card_strategy(id: String) -> String:
	return str(CARD_STRATEGY.get(id, ""))


# 等级主色：图鉴高亮用它，让「颜色 = 等级」在全游戏统一。
# 卡面底色另用 LV_FACE（同色系深色版），罗马数字与档位文字改用正文色。
const LV_HIGHLIGHT := ["#8FE3B0", "#7FB2E5", "#C9A6F0"]

# 卡面底色按等级：Lv1 绿 / Lv2 蓝 / Lv3 紫（等级色全由卡面承担）
const LV_FACE := ["#4FAE7C", "#4E86C7", "#9A6BD4"]

# 图鉴大视图里要上色的术语。数值由正则自动识别，不用写进来。
const HIGHLIGHT_TERMS := ["筹码", "本金", "保险", "倍率", "兑现系数", "押注", "伤害", "成功率", "抽牌", "当前倍率"]


static func lv_color(lv: int) -> Color:
	return Color(LV_HIGHLIGHT[clampi(lv, 1, LV_HIGHLIGHT.size()) - 1])


static func lv_face_color(lv: int) -> Color:
	return Color(LV_FACE[clampi(lv, 1, LV_FACE.size()) - 1])


# 把一段描述变成 BBCode：数值和术语按等级上色。
# 一次扫描解决，不分两轮 —— 否则先上色的标签里面的数字会被重复匹配。
static func highlight_text(text: String, lv: int) -> String:
	var hex := lv_color(lv).to_html(false)
	var re := RegEx.new()
	var alt := "|".join(PackedStringArray(HIGHLIGHT_TERMS))
	# 数字：带符号的允许符号后跟空格（+6 / – 3），不带符号的不吃前面的空格
	# 注意破折号要用真字符，PCRE 不认 \u2013 这种写法
	var pattern := "(" + alt + ")|([+\\-–×]\\s?\\d+(?:\\.\\d+)?%?|\\d+(?:\\.\\d+)?%?)"
	re.compile(pattern)
	var out := ""
	var last := 0
	for m in re.search_all(text):
		out += text.substr(last, m.get_start() - last)
		out += "[color=#%s]%s[/color]" % [hex, m.get_string()]
		last = m.get_end()
	out += text.substr(last)
	return out


# 某张卡在某个等级下、已经上色的描述
static func highlighted_desc(id: String, lv: int) -> String:
	return highlight_text(card_desc(make_card(id, lv, "")), lv)


# 图鉴用：一张卡的三级数值对比 + 玩法说明
static func codex_body(id: String) -> String:
	var lines: Array[String] = []
	for lv in [1, 2, 3]:
		lines.append("Lv%d　%s" % [lv, card_desc(make_card(id, lv, ""))])
	var body := "\n".join(lines)
	var strat := card_strategy(id)
	if strat != "":
		body += "\n\n" + strat
	return body

# ============================================================
#  词条（Affix）
#
#  词条长在「卡实例」上，每张卡最多 1 个。
#  它改的是这张牌「怎么用」，不是「有多强」——等级管数值，词条管机制。
# ============================================================
const AFFIXES := {
	# ---- 条件型：奖励特定构筑 ----
	"lone": {"name": "孤张", "desc": "牌组里同名卡只有 1 张时，这张牌效果 +50%。",
		"short": "同名仅 1 张时 +50%"},
	"resonance": {"name": "共鸣", "desc": "本回合已打出过同流派标签的牌时，倍率 +2。",
		"short": "出过同流派时 倍率 +2"},
	"last_hand": {"name": "末手", "desc": "这是本回合最后一张手牌时，效果翻倍。",
		"short": "本回合最后一张时翻倍"},
	# ---- 转化型：改变这张牌的产出 ----
	"harden": {"name": "硬提", "desc": "这张牌不给倍率，改为伤害 +25%。",
		"short": "不给倍率，伤害 +25%"},
	"recover": {"name": "回本", "desc": "这张牌不给倍率，改为恢复 5 点本金。",
		"short": "不给倍率，回 5 本金"},
	"share": {"name": "折算", "desc": "这张牌不给倍率，改为获得 已押次数×2 个筹码。",
		"short": "不给倍率，得 已押×2 筹码"},
	# ---- 连锁型：奖励操作顺序 ----
	"relay": {"name": "接力", "desc": "打出后，本回合下一张牌不花筹码。",
		"short": "下一张牌不花筹码"},
	"pave": {"name": "铺路", "desc": "打出后，本回合下一次押注的成功率 +15%。",
		"short": "下次押注成功率 +15%"},
	# ---- 风险型 ----
	"risky": {"name": "险注", "desc": "倍率涨幅 ×1.5，但这一次的成功率 -10%。",
		"short": "涨幅 ×1.5，成功率 -10%"},
	"poor": {"name": "赤贫", "desc": "本金 ≤ 30 时，这张牌效果 ×2。",
		"short": "本金 ≤30 时效果 ×2"},
	"firesale": {"name": "贱卖", "desc": "失去 2 点本金，获得 2 个筹码。",
		"short": "-2 本金，+2 筹码"},
	"convert_chip": {"name": "变币", "desc": "倍率涨幅减半，但获得 3 个筹码。",
		"short": "涨幅减半，+3 筹码"},
}

# 词条偏向哪个流派：空的表示通用，一直会出现在抽奖池里
const AFFIX_TAGS := {
	"lone": [], "resonance": [], "last_hand": ["压"], "risky": ["压"],
	"harden": ["守"], "recover": ["守"], "pave": ["守"],
	"poor": ["穷"], "firesale": ["穷"],
	"relay": ["快"], "convert_chip": ["快"], "share": ["快"],
}

# 词条分类（图鉴里显示）
const AFFIX_KIND := {
	"lone": "条件", "resonance": "条件", "last_hand": "条件",
	"harden": "转化", "recover": "转化", "share": "转化",
	"relay": "连锁", "pave": "连锁",
	"risky": "风险", "poor": "风险", "firesale": "风险", "convert_chip": "风险",
}

# 战利品：Boss 战后三选一
const LOOT_CHOICES := 3
const LOOT_AFFIX_CHANCE := 0.30
const LOOT_LV2_CHANCE := 0.35


static func affix_name(affix: String) -> String:
	if not AFFIXES.has(affix):
		return ""
	return str(AFFIXES[affix]["name"])


static func affix_desc(affix: String) -> String:
	if not AFFIXES.has(affix):
		return ""
	return str(AFFIXES[affix]["desc"])


# ------------------------------------------------------------
#  随机源注入
# ------------------------------------------------------------
#  普通模式：调用方不传 rng，这里现造一个 randomize 过的 —— 跟原来的 randi()/randf() 等价。
#  每日挑战：调用方传一个按日期播种的 RNG，同一天所有人、整局的每一次抽选都一模一样。
static func _rand(rng: RandomNumberGenerator) -> RandomNumberGenerator:
	if rng != null:
		return rng
	var r := RandomNumberGenerator.new()
	r.randomize()
	return r


# 自写 Fisher-Yates：Array.shuffle() 不吃外部 RNG（README「试过但无效」）
static func _shuffle(arr: Array, r: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


# 按这张卡的流派加权抽一个词条
static func roll_affix(card_id: String, rng: RandomNumberGenerator = null) -> String:
	var r := _rand(rng)
	var tags: Array = card_tags(card_id)
	var pool: Array = []
	for k in AFFIXES:
		var want: Array = AFFIX_TAGS.get(k, [])
		if want.is_empty():
			pool.append(k)
			continue
		for t in want:
			if tags.has(t):
				pool.append(k)
				break
	if pool.is_empty():
		return ""
	return str(pool[r.randi() % pool.size()])


static func _roll_card_id(rng: RandomNumberGenerator = null) -> String:
	var r := _rand(rng)
	var ids: Array = CARDS.keys()
	return str(ids[r.randi() % ids.size()])


# ---------------- 战利品：按你的牌组加权 ----------------
#
#  问题：36 张卡等概率抽，你流派的只占 25%，三选一里平均只有 0.75 张契合，
#        42% 的三选一三张全废 —— 构筑退化成「凑合」。
#  做法：按这一局牌组的流派构成给权重。你 6 压 3 守，「压」类卡的权重就是 4 倍。
#
#  曾经在这里写过一条「同名已满 3 张的卡不进池」，是错的，已经删掉：
#    3 张是「卡组里最多放几张」，不是「这个名字没用了」。
#    同名卡恰恰是合成素材（3 张同名同级 → 1 张高一级），
#    而已经满 3 张的通常正是你最核心的那张牌 —— 剔掉它等于屏蔽玩家最想要的素材，
#    还会把加权池里的主流派削薄。卡组 9 格放不下，不代表收藏里用不上。
const LOOT_TAG_WEIGHT := 3.0


static func _deck_tag_counts(deck: Array) -> Dictionary:
	var counts := {}
	for c in deck:
		for t in card_tags(card_id(c)):
			counts[t] = int(counts.get(t, 0)) + 1
	return counts


# 按牌组流派加权抽一个卡名
static func _roll_loot_id(deck: Array, rng: RandomNumberGenerator = null) -> String:
	var r := _rand(rng)
	if deck.is_empty():
		return _roll_card_id(r)
	var tags := _deck_tag_counts(deck)
	var total := maxf(1.0, float(deck.size()))

	var pool: Array = []
	var weights: Array = []
	for raw in CARDS.keys():
		var id := str(raw)
		var best := 0.0
		for t in card_tags(id):
			best = maxf(best, float(tags.get(t, 0)) / total)
		pool.append(id)
		weights.append(1.0 + LOOT_TAG_WEIGHT * best)

	if pool.is_empty():
		return _roll_card_id(r)
	var sum := 0.0
	for w in weights:
		sum += float(w)
	var x := r.randf() * sum
	for i in pool.size():
		x -= float(weights[i])
		if x <= 0.0:
			return str(pool[i])
	return str(pool[pool.size() - 1])


# ---------------- 深潜质量阶梯 ----------------
#
#  金币可以随阶段线性涨，但「卡的质量」必须跳变 —— 否则深层奖励全是没出口的废纸：
#  金币能买到的东西有上限（裸 Lv2），打再深也只是同一把骰子。
#  阶段 2–3：Lv2 保底　阶段 4+：词条保底 + 有概率 Lv3（Lv3 只从这里出）
const DEEP_LV2_STAGE := 1     # 阶段 2 起
const DEEP_AFFIX_STAGE := 3   # 阶段 4 起
const DEEP_LV3_START := 0.10
const DEEP_LV3_STEP := 0.05


# 这一档、这个阶段的战利品参数
static func loot_profile(mode_id: String = MODE_NORMAL, stage_index: int = 0) -> Dictionary:
	var prof := mode(mode_id)
	var lv2 := float(prof["loot_lv2"])
	var affix := float(prof["loot_affix"])
	var lv3 := 0.0
	# 新手场是素材农场：深层也只给裸 Lv1
	if lv2 <= 0.0:
		return {"lv2": 0.0, "affix": 0.0, "lv3": 0.0}
	# 深潜保底：阶段 2 起 Lv2 必出、词条概率抬升；阶段 4 起词条必出
	if stage_index >= DEEP_LV2_STAGE:
		lv2 = 1.0
		affix = minf(1.0, affix + 0.15)
	if stage_index >= DEEP_AFFIX_STAGE:
		affix = 1.0
	# Lv3 的起点/步进/封顶由难度档位给。
	# 2026-12-05 阶段改成无尽之后重新标定 —— 以前「一局 3 阶段」时这些曲线
	# 永远走不到头，现在能一直往下打，所以必须按「能打多久」排：
	#   普通场 第 5 阶段起 8%，每阶段 +4%，封顶 40%（第 13 阶段到顶）
	#   困难场 第 2 阶段起 15%，每阶段 +6%，封顶 55%（第 9 阶段到顶）
	#   新手场 loot_lv3 = 0 且 stage=99：素材农场，深层也只给裸 Lv1
	var lv3_start := float(prof.get("loot_lv3", 0.0))
	if lv3_start > 0.0:
		var lv3_stage := int(prof.get("loot_lv3_stage", DEEP_AFFIX_STAGE))
		if stage_index >= lv3_stage:
			lv3 = clampf(lv3_start + float(prof.get("loot_lv3_step", 0.0))
				* float(stage_index - lv3_stage),
				lv3_start, float(prof.get("loot_lv3_max", lv3_start)))
	return {"lv2": lv2, "affix": affix, "lv3": lv3}


# 抽一张战利品卡。
#   force_affix = true 时一定带词条（大 Boss 用）
#   deck = 这一局的牌组（用来加权），stage_index = 阶段深度（质量阶梯）
# 给一张刚「收获」的卡判定有没有镭射（kind 见 FoilStyles.DROP_RATES）。
# 只写在卡实例上，不改模板 —— 同一张卡这一次抽到闪、下一次可能不闪。
static func apply_foil(card: Dictionary, kind: String) -> Dictionary:
	var f := FoilStyles.roll(kind)
	card["foil"] = int(f["foil"])
	card["foil_seed"] = int(f["foil_seed"])
	return card


static func roll_loot_card(force_affix: bool = false, mode_id: String = MODE_NORMAL,
		deck: Array = [], stage_index: int = 0,
		rng: RandomNumberGenerator = null) -> Dictionary:
	var r := _rand(rng)
	var prof := loot_profile(mode_id, stage_index)
	var id := _roll_loot_id(deck, r)
	var lv := 1
	if float(prof["lv3"]) > 0.0 and r.randf() < float(prof["lv3"]):
		lv = 3
	elif r.randf() < float(prof["lv2"]):
		lv = 2
	var chance := float(prof["affix"])
	var affix := ""
	if chance > 0.0 and (force_affix or r.randf() < chance):
		affix = roll_affix(id, r)
	return make_card(id, lv, affix)


# ---------------- 卡价（卡店用） ----------------
#
# 定价原则：**价格 = 稀有度**，不是战力。
#   - 档位压平到 1 : 2 : 3.5。重注只比小注贵 3.5 倍，不再让它像陷阱，
#     玩家的选择应该是「效果 vs 代价」，不是「挑便宜的」。
#   - 等级乘区就是合成的真实成本：3 张合 1 张 = ×3，9 张 = ×9。
#     这样「买」和「合」是同一套价格，玩家不会觉得哪条路被坑。
#   - 词条按比例加价（+45%），不用固定值。固定 +80 会让小注词条卖到 3 倍卡价，
#     而重注词条只贵三分之一 —— 同一个词条，相对价格差了 5 倍。
const TIER_PRICE := [40, 80, 140]
const PRICE_LV_MULT := [1.0, 3.0, 9.0]
const PRICE_AFFIX_MULT := 1.45
const SHOP_SLOTS := 5
const SHOP_REFRESH_COST := 30

# 卡店只卖「裸卡」：词条必须靠打 Boss 的战利品拿，不能花钱买。
# 词条是构筑里的惊喜，一旦能直接买，它就变成商品，
# 还要靠一个 ×1.45 的系数去解释它为什么贵 —— 玩家没法用它做决策。
#
# 货架 5 格、Lv2 刷出率 15%（战利品是 35%）：
#   5 × 0.15 = 0.75 张 Lv2/货架，和原来的 3 × 0.25 完全等价 —— 格子多了一倍，
#   但大件出现的期望没变，货架仍然是「一张大的 + 几张小的」。
#   至少一张 Lv2 = 56%，两张以上 = 16%，五张全 Lv2 = 0.01%。
#   若沿用 25%：至少一张 76%，小卡彻底变成陪衬，而五格全大卡又买不起。
# 依据：同一套起手牌组全拉成 Lv2，撤离点①胜率 36% → 57%（全 Lv3 70%），
#   所以 Lv2 是这个货架上唯一「大件」，它的出现率就是这个货架的节奏。
const SHOP_LV2_CHANCE := 0.15


static func card_price(card) -> int:
	var base := float(TIER_PRICE[card_tier(card)])
	var lv := 1
	var has_affix := false
	if card is Dictionary:
		lv = int(card.get("lv", 1))
		has_affix = str(card.get("affix", "")) != ""
	base *= float(PRICE_LV_MULT[clampi(lv - 1, 0, 2)])
	if has_affix:
		base *= PRICE_AFFIX_MULT
	return int(round(base))


# ------------------------------------------------------------
#  局内插曲
# ------------------------------------------------------------
#  搜打撤里「搜」这一半现在只有战利品三选一。再加地图、再加一层房间，
#  会把六场战斗的节奏拉长成十分钟；所以做「一页纸」的事件：
#  一个阶段最多一次，打赢一场之后、下一场之前，两三句话、一个选择、一个结果。
#
#  刻意不做的两件事：
#   1. 不换牌组里的卡 —— 牌组是这一局的命，动了它玩家会觉得自己被打劫。
#      卖卡事件只收 run_loot_cards（还没带出去的），本来就只在撤离成功后才归你。
#   2. 不做纯亏的选项 —— 事件的乐趣是「贪一点还是稳一点」，不是赌命。
const EVENT_GOLD := 150           # 「耳语」白给多少金
const EVENT_SELL_RATIO := 0.6     # 卖战利品卡按卡价回收多少
const EVENT_HEAL_COST := 120      # 「一杯酒」的价钱
const EVENT_HEAL := 25            # 「一杯酒」回多少本金
const EVENT_NONE_CHANCE := 0.35   # 一个阶段完全没有插曲的概率

const EVENTS := [
	{
		"id": "stranger",
		"kind": "sell",
		"title": "牌桌边的陌生人",
		"body": "他没看你的牌，只看着你的手。\n「你那几张还没带走的东西 —— 我出价。六成，现结。」",
		"need": "loot_card",
	},
	{
		"id": "whisper",
		"kind": "gold",
		"title": "耳　语",
		"body": "有人在你耳边说了句什么，把一卷钱塞进你口袋就走了。\n「别回头。」",
	},
	{
		"id": "drink",
		"kind": "heal",
		"title": "一 杯 酒",
		"body": "调酒师推过来一杯，价签压在杯底，一个字没说。\n「喝完再打，手会稳一点。」",
	},
	{
		"id": "tip",
		"kind": "augment",
		"title": "洗手间的老头",
		"body": "「小子，你这套打法我看了一晚上。」\n他递过来一样东西，「别问哪来的。」",
	},
	{
		"id": "loan",
		"kind": "loan",
		"title": "地下放贷人",
		"body": "桌角戴墨镜的男人把一叠筹码推过来：\n「先拿去用，利息算在下一桌庄家头上。」",
	},
	{
		"id": "chip_boost",
		"kind": "chips",
		"title": "私藏筹码",
		"body": "发牌员趁人不注意，往你手心多塞了几枚筹码。\n「手气好就多押两把。」",
	},
	{
		"id": "blood_gamble",
		"kind": "gamble",
		"title": "桌下加码",
		"body": "对面敲了敲桌面：「敢不敢拿 20 点本金赌下一桌的暗注？」",
	},
	{
		"id": "tune_deck",
		"kind": "upgrade",
		"title": "老匠人修牌",
		"body": "角落里的老匠人接过你的牌摩挲片刻：\n「边角有点毛了，我免费帮你修一张。」",
	},
]


## 这一阶段在第几场之后出插曲：1 .. STAGE_LENGTH-1（第 N 场赢了之后），-1 = 没有。
## 进阶段时一次掷定，而不是每场都掷 —— 每场都掷会让插曲变成流程的一部分，
## 而一次掷定能让玩家感觉到「这阶段还没出事」。
static func roll_event_slot(rng: RandomNumberGenerator = null,
		slots: int = STAGE_LENGTH) -> int:
	var r := _rand(rng)
	if r.randf() < EVENT_NONE_CHANCE:
		return -1
	return r.randi_range(1, maxi(1, slots - 1))


## 抽一个当前条件下能出的事件。战利品为空时「陌生人」不会出现。
static func pick_event(loot: Array, rng: RandomNumberGenerator = null) -> Dictionary:
	var r := _rand(rng)
	var pool: Array = []
	for ev in EVENTS:
		if str(ev.get("need", "")) == "loot_card" and loot.is_empty():
			continue
		pool.append(ev)
	if pool.is_empty():
		return {}
	return pool[r.randi() % pool.size()].duplicate(true)


static func event_sell_price(card) -> int:
	return int(round(float(card_price(card)) * EVENT_SELL_RATIO))


# 货架上的一张：只出 Lv1 / Lv2，永远不带词条
static func roll_shop_card(rng: RandomNumberGenerator = null) -> Dictionary:
	var r := _rand(rng)
	var lv := 2 if r.randf() < SHOP_LV2_CHANCE else 1
	return make_card(_roll_card_id(r), lv, "")


static func roll_shop_stock(count: int = SHOP_SLOTS, rng: RandomNumberGenerator = null) -> Array:
	var r := _rand(rng)
	var out: Array = []
	for i in count:
		# 进货时就判定镭射：货架上能直接看出「这张是闪的」，
		# 玩家才有为了那一张去攒钱的动机（买了才闪等于把惊喜藏起来）。
		out.append(apply_foil(roll_shop_card(r), "shop"))
	return out


# ---------------- 天赋 ----------------
const AUGMENTS := {
	# ---- 规则 ----
	"iron_grip": {"name": "铁腕", "kind": "rule", "desc": "爆掉只损失 1 点本金。"},
	"table": {"name": "牌桌", "kind": "rule", "desc": "手牌上限 +2。"},
	"extra_chip": {"name": "加额", "kind": "rule", "desc": "每回合多拿 1 个筹码。"},
	"cold_blood": {"name": "冷血", "kind": "rule", "desc": "押 3 的成功率 +10%。"},
	"vault": {"name": "金库", "kind": "rule", "desc": "筹码上限 +3；给筹码的卡效果翻倍；每回合前 2 次押注成功率 +10%。"},
	"double_down": {"name": "加倍下注", "kind": "rule", "desc": "押注涨幅变为 +2 / +5 / +9，但每档成功率 -10%。"},
	"slow_play": {"name": "细水长流", "kind": "rule", "desc": "押注涨幅变为 +1 / +2 / +3，但每回合多拿 2 个筹码、每档成功率 +10%。"},
	"blood_sport": {"name": "见血", "kind": "rule", "desc": "爆掉不再结束回合，改为弃掉 1 张随机手牌。"},
	"stubborn": {"name": "硬抗", "kind": "rule", "desc": "你的保险在回合结束时不清零。"},
	"backwater": {"name": "背水", "kind": "rule", "desc": "本金 ≤ 30 时，伤害 +50%。"},
	"blitz": {"name": "速攻", "kind": "rule", "desc": "每场战斗的第 1 回合，倍率涨幅 ×2。"},
	"tax_free": {"name": "免税", "kind": "rule", "desc": "每回合多拿 1 个筹码，且筹码上限 +2。"},
	# ---- 牌组 ----
	"swap_strike": {"name": "血洗", "kind": "deck", "desc": "牌组里所有「压注」换成「加倍」。"},
	"swap_guard": {"name": "重甲", "kind": "deck", "desc": "牌组里所有「护盘」换成「铁壁」。"},
	"add_allin": {"name": "赌徒", "kind": "deck", "desc": "随机弃掉 2 张牌，获得 2 张「孤注」。"},
	"to_poor": {"name": "转行·穷途", "kind": "deck", "desc": "牌组变为 4 血契 + 3 末路 + 2 反扑。"},
	"to_tempo": {"name": "转行·节奏", "kind": "deck", "desc": "牌组变为 4 贪手 + 3 抽水 + 2 洗牌。"},
	# ---- 数值 ----
	"loan": {"name": "高利贷", "kind": "num", "desc": "伤害 +38%，但最大本金 -10。"},
	"ante": {"name": "底注", "kind": "num", "desc": "每个回合都从 ×1.5 起步，而不是 ×1。"},
	"pump": {"name": "抽水机", "kind": "num", "desc": "每回合多抽 1 张牌，且每回合第一张牌不花筹码。"},
	"high_odds": {"name": "高赔率", "kind": "num", "desc": "伤害 +30%，但庄家每回合伤害 +2。"},
	# ---- 深潜 ----
	"deep_pocket": {"name": "深口袋", "kind": "rule", "desc": "每进入一个新阶段，本场伤害 +10%（最多 +40%）。"},
	# ---- 收益（不碰战斗，只在撤离 / 破产时结算）----
	"cashback": {"name": "返水", "kind": "meta", "desc": "撤离成功时，本局金币 +50%。"},
	"raise": {"name": "加码", "kind": "meta", "desc": "每继续一次，本局金币额外 +25%（复利）。"},
	"policy": {"name": "保单", "kind": "meta", "desc": "本局撤离失败，牌组不进当铺（战利品照样丢）。"},
	"forge": {"name": "锻炉", "kind": "meta", "desc": "撤离成功时，牌组里随机一张卡永久 +1 级。"},
	"combo": {"name": "连击", "kind": "rule", "desc": "同一回合每连续成功 3 次押注，下一张牌额外 +2 倍率。"},
	"savings": {"name": "生息", "kind": "num", "desc": "回合开始时若还剩 6 个以上筹码，本回合多拿 1 个筹码。"},
	"second_chance": {"name": "绝处逢生", "kind": "rule", "desc": "爆掉时有 25% 概率不结束回合（每场最多 1 次）。"},
	"pawn": {"name": "典当", "kind": "rule", "desc": "回合开始时若手牌 ≥4 张，当掉最不值钱的一张换 3 个筹码（每场最多 2 次）。"},
	"continue_run": {"name": "续摊", "kind": "meta", "desc": "撤离结算时可以「续摊」：在同一阶段立刻再开一局，战利品从零开始。"},
	"all_in": {"name": "全押", "kind": "rule", "desc": "手牌上限 -1，但所有押注的倍率涨幅 +1（押 1 +2 / 押 2 +4 / 押 3 +7），每张牌爆率 +5%。"},
	"buy_life": {"name": "买命", "kind": "rule", "desc": "本局血量上限 +25%。"},
	"insurance_box": {"name": "保险箱", "kind": "rule", "desc": "保险每回合保留，但最多存 6 点。"},
	"deterrence": {"name": "威慑", "kind": "rule", "desc": "庄家每次收手的伤害 -1。"},
	"all_or_nothing": {"name": "梭哈", "kind": "rule", "desc": "每张牌有 70% 概率让本次倍率涨幅 ×2。"},
	"mind_reading": {"name": "读心", "kind": "rule", "desc": "每场战斗的第一张牌必定不爆，且额外 +2 倍率。"},
	"card_reading": {"name": "知牌", "kind": "rule", "desc": "开局多 1 点保险；首回合多抽 1 张牌。"},
}

# 天赋的效果标记：一个字 + 一族颜色。
# kind 只有 rule / deck / num / meta 四种，说不出「这张卡是防守还是赌命」。
# mark 写在卡面顶部当徽记，tone 决定徽记和边框的颜色。
const AUGMENT_MARK := {
	"iron_grip": ["护", "defend"],
	"table": ["桌", "resource"],
	"extra_chip": ["筹", "resource"],
	"cold_blood": ["准", "chance"],
	"vault": ["库", "resource"],
	"double_down": ["猛", "attack"],
	"slow_play": ["稳", "chance"],
	"blood_sport": ["血", "defend"],
	"stubborn": ["抗", "defend"],
	"backwater": ["险", "attack"],
	"blitz": ["速", "attack"],
	"tax_free": ["免", "resource"],
	"swap_strike": ["换", "deck"],
	"swap_guard": ["甲", "deck"],
	"add_allin": ["赌", "deck"],
	"to_poor": ["转", "deck"],
	"to_tempo": ["转", "deck"],
	"loan": ["债", "attack"],
	"ante": ["底", "attack"],
	"pump": ["抽", "resource"],
	"high_odds": ["赔", "attack"],
	"deep_pocket": ["深", "profit"],
	"cashback": ["返", "profit"],
	"raise": ["码", "profit"],
	"policy": ["单", "profit"],
	"forge": ["锻", "profit"],
	"combo": ["连", "attack"],
	"savings": ["息", "resource"],
	"second_chance": ["绝", "defend"],
	"pawn": ["当", "resource"],
	"continue_run": ["续", "profit"],
	"all_in": ["押", "attack"],
	"buy_life": ["命", "defend"],
	"insurance_box": ["箱", "defend"],
	"deterrence": ["威", "profit"],
	"all_or_nothing": ["梭", "chance"],
	"mind_reading": ["读", "chance"],
	"card_reading": ["知", "resource"],
}

const AUGMENT_TONES := {
	"defend": Color("#3FD0C9"),     # 防守：少掉本金、保险、免死
	"resource": Color("#E0B453"),   # 资源：筹码、抽牌、上限
	"chance": Color("#7FB3E8"),     # 概率：成功率、稳定性
	"attack": Color("#E8735A"),     # 进攻：倍率、伤害、赌命
	"deck": Color("#B08BDE"),       # 牌组：换牌、改造构筑
	"profit": Color("#A9D95E"),     # 收益：金币、撤离、成长
}


static func augment_mark(aug_id: String) -> String:
	var m: Array = AUGMENT_MARK.get(aug_id, [])
	var base := str(m[0]) if m.size() > 0 else "?"
	return ThemeFlavor.augment_mark(aug_id, base)


static func augment_name(aug_id: String) -> String:
	var base := str(AUGMENTS.get(aug_id, {}).get("name", aug_id))
	return ThemeFlavor.augment_name(aug_id, base)


static func augment_desc(aug_id: String) -> String:
	var base := str(AUGMENTS.get(aug_id, {}).get("desc", ""))
	return ThemeFlavor.augment_desc(aug_id, base)


static func opponent_name(opp: Dictionary) -> String:
	var id := str(opp.get("id", ""))
	var base := str(opp.get("name", "?"))
	return ThemeFlavor.enemy_name(id, base)


static func augment_tone(aug_id: String) -> Color:
	var m: Array = AUGMENT_MARK.get(aug_id, [])
	var key := str(m[1]) if m.size() > 1 else "rule"
	return AUGMENT_TONES.get(key, Color("#8F968C"))


# 牌组类天赋会给这些卡：id -> [[card_id, 数量], ...]。
# 数量为 0 表示「整组替换」，不写 ×N；天赋卡面上要展示这些卡的描述。
const AUGMENT_GRANTS := {
	"swap_strike": [["double", 0]],
	"swap_guard": [["bulwark", 0]],
	"add_allin": [["allin", 2]],
	"to_poor": [["bloodpact", 4], ["laststand", 3], ["riposte", 2]],
	"to_tempo": [["greedy", 4], ["skim", 3], ["reshuffle", 2]],
}


static func augment_grants(id: String) -> Array:
	return AUGMENT_GRANTS.get(id, [])


# 天赋卡面用：按 id 取卡名 / 某级卡面描述（不建实例、不吃覆盖层之外的逻辑）
static func card_name_by_id(id: String) -> String:
	return ThemeFlavor.card_name(id, str(card_def(make_card(id, 1, "")).get("name", id)))


static func card_desc_by_id(id: String, lv: int) -> String:
	return card_desc(make_card(id, clampi(lv, 1, MAX_LV), ""))


# 这一档能抽到的天赋。
# 「保单」在新手场是空槽（那里本来就不丢牌组），所以直接不进池。
# 同一组天赋互斥。它们改的是同一张表（bet_gain_table），同时拿到只会让
# 后应用的把先应用的整张盖掉 —— 玩家花掉一次天赋机会，实际什么都没多得到。
# 三张「押注表」天赋是最典型的：三选一，不是叠加。
const AUG_EXCLUSIVE := [
	["double_down", "slow_play", "all_in"],
]


static func augment_pool(mode_id: String = MODE_NORMAL, used: Array = []) -> Array:
	# 已经拿了某一组里的任意一个，同组其它就不该再出现在候选里
	var blocked := {}
	for group in AUG_EXCLUSIVE:
		for id in group:
			if used.has(id):
				for other in group:
					if other != id:
						blocked[other] = true
	var out: Array = []
	for id in AUGMENTS:
		if str(id) == "policy" and not mode_loses_deck(mode_id):
			continue
		if blocked.has(str(id)):
			continue
		out.append(str(id))
	return out

# ---------------- 起始牌组（新手三选一） ----------------
# 入门卡组的原则：一套只教一个概念、基础牌重复、每套只放 1 张重注。
const STARTER_DECKS := [
	{
		"name": "加注",
		"desc": "一路加注。倍率涨得最快，但每一手都在刀尖上。",
		"lesson": "倍率就是伤害",
		"cards": [
			"press", "press", "press",
			"point", "point",
			"probe",
			"insight",
			"guard",
			"double",
		],
	},
	{
		"name": "跟注",
		"desc": "先跟住庄家的节奏，把保险堆起来再反打。",
		"lesson": "保险只保这一回合",
		"cards": [
			"guard", "guard",
			"buffer", "buffer",
			"press", "press", "press",
			"hedge",
			"moat",
		],
	},
	{
		"name": "洗码",
		"desc": "筹码反复周转，手牌越洗越多，最后一把押大的。",
		"lesson": "筹码是资源，不用花光",
		"cards": [
			"greedy", "greedy", "greedy",
			"skim", "skim",
			"press", "press",
			"mint",
			"overdraft",
		],
	},
]

# 基准牌组（测试和「标准一副牌」用）。必须遵守「同名最多 3 张」——
# 原来这里是 4 张压注，游戏自己的牌组违反自己的规则，规则就不算规则。
const PLAYER_STARTING_DECK := [
	"press", "press", "press",
	"guard", "guard", "guard",
	"skim", "skim", "skim",
]

# ---------------- 难度测试基准牌组（2026-12-02） ----------------
#
#  三套基准，分别对应三档难度的「典型玩家水平」，既不太强也不太弱：
#    低（新手场）：全 Lv1 基础牌，无重注。
#    中（普通场）：关键牌升到 Lv2，带一张成功率牌。
#    高（困难场）：压注 Lv3 + 重注混编，靠倍率滚雪球。
#  用途：平衡探针与 test_stage_odds 用同一套基准跑三档难度，
#  比较「套牌强度」与「难度」这两个变量对通过率的影响。
#  三套都遵守「同名最多 3 张」与 9 张上限。
const BENCH_DECKS := {
	"low": [
		"press", "press", "press",
		"guard", "guard", "guard",
		"point", "point",
		"probe",
	],
	"mid": [
		"press", "press", "press",
		{"id": "skim", "lv": 2},
		{"id": "skim", "lv": 2},
		{"id": "guard", "lv": 2},
		{"id": "guard", "lv": 2},
		"hedge",
		"insight",
	],
	"high": [
		{"id": "press", "lv": 3},
		{"id": "press", "lv": 2},
		"double",
		"allin",
		{"id": "guard", "lv": 2},
		{"id": "guard", "lv": 2},
		"convert",
		"hedge",
		"probe",
	],
}


static func bench_deck(key: String) -> Array:
	return normalize_deck(BENCH_DECKS.get(key, []))


static func bench_keys() -> Array:
	return BENCH_DECKS.keys()

# ---------------- 教学局 ----------------
#
#  教学局的牌组是单独一副：**只有加倍率的牌**（压注 + 加倍 + 护盘）。
#  正常起始牌组里的「洗码」会抽牌、「点数」会翻倍押注 —— 那些机制留到玩家
#  自己玩的时候再发现。教学只讲一件事：倍率是乘出来的。
#
#  第一回合的手牌由 main.gd 的 _tut_deal() 固定为「压注 / 加倍 / 护盘」，
#  之后抽牌堆全是压注 —— 所以台词里说的「+1」「×2」永远对得上。
const TUTORIAL_DECK := [
	"press", "press", "press",
	"double", "double",
	"guard", "guard", "guard",
	"point",
]

# 教学对手：就是新手庄家，但本金砍到 30 —— 三到四个回合能打完。
# 教学局不该让人输，也不该拖成十分钟。
const TUTORIAL_OPPONENT := {
	"name": "新手庄家",
	"id": "novice",
	"tier": 1,
	"bankroll": 30,
	"deck": STANDARD_DECK,
	"can_bust": false,
	"bet": 1,
	"rule": "tutorial",
	"cash": 0.8,
	"desc": "教学局。它一招都不藏，正好让你看清这套规则。",
}

# 第二课：筹码 / 保险。对手押 2（每注给 +3 倍率），收手一次就能打出两位数，保险才有意义。
const TUTORIAL_DECK2 := ["guard","guard","guard","press","press","press","double","double","point"]
const TUTORIAL_OPPONENT2 := {
	"name": "账　房",
	"id": "bookkeeper",
	"tier": 2,
	"bankroll": 50,
	"deck": STANDARD_DECK,
	"can_bust": false,
	"bet": 2,
	"rule": "tutorial",
	"cash": 0.8,
	"desc": "教学局第二课。它每一手都比你看得准。",
}

# 第三课：赌注的份量。对手一直押 1，玩家先押 2 —— 同一张牌，档位把倍率
# 曲线整个抬高，代价是骰子成功线掉下来。手牌与第一课相同（_tut_deal 复用）。
const TUTORIAL_DECK3 := ["press","press","press","double","double","guard","guard","guard","point"]
const TUTORIAL_OPPONENT3 := {
	"name": "学　徒",
	"id": "apprentice",
	"tier": 2,
	"bankroll": 200,
	"deck": STANDARD_DECK,
	"can_bust": false,
	"bet": 1,
	"rule": "tutorial",
	"cash": 0.8,
	"desc": "教学局第三课。它只押 1，你押 2 —— 先看清倍数差在哪儿。血量给厚，"
		+ "是为了让押 2 打两张之后庄家还能回手（不然幕 4 直接打赢，教不了回手那一拍）。",
}

# ---------------- 敌人 ----------------
#
#  敌人档位（tier）决定它出现在一个阶段的哪个位置，和「阶段」不是一回事：
#    tier1 → 第 1、2 场         tier2 → 第 3–6 场（含第 3 场小 Boss）
#    tier3 → 最后一场（大 Boss；普通场只在阶段 3，困难场每个阶段末尾都有）
#  组成由难度档位的 tiers 表给（新手 3 场、普通 5 场、困难 7 场），池子必须够大。
#
#  庄家有 DEALER_AI：按敌人 id 查打法表（打几张 / 押几档 / 先打护甲 / 何时加倍）；
#  不在表里的敌人（含教学局 rule=tutorial）保持旧行为：从左到右打光、每张押固定档。
#  庄家强度来源：bankroll（血量，同时决定掉落）／bet／extra_chips／cash／can_bust／rule。
const STANDARD_DECK := [
	"press", "press", "press", "press", "press", "press",
	"guard", "guard", "guard",
]
# 只有压注、没有护盘 —— 身上没有保险护体
const ALL_PRESS_DECK := [
	"press", "press", "press", "press", "press",
	"press", "press", "press", "press",
]
# 半数加倍 —— 输出高，但真的会爆
const GAMBLER_DECK := [
	"press", "press", "press", "press", "press",
	"double", "double", "guard", "guard",
]
# 攒保险：打不穿的类型
const TANKY_DECK := [
	"guard", "guard", "guard", "moat", "moat",
	"press", "press", "press", "press",
]

const OPPONENTS := [
	# ================= tier 1：开胃菜，伤害统一 13 =================
	{
		"name": "新手庄家",
		"id": "novice",
		"tier": 1,
		"bankroll": 40,
		"deck": STANDARD_DECK,
		"can_bust": false,
		"bet": 1,
		"rule": "",
		"desc": "最软的庄家。什么都不做，就是来让你赢第一把的。",
	},
	{
		"name": "庄家·小鬼",
		"id": "imp",
		"tier": 1,
		"bankroll": 50,
		"deck": STANDARD_DECK,
		"can_bust": false,
		"bet": 1,
		"rule": "",
		"desc": "标准庄家。稳定、保守、从不出错。现在每回合固定打 4 张，稳得像台机器。",
	},
	{
		"name": "老千",
		"id": "cheater",
		"tier": 1,
		"bankroll": 58,
		"deck": STANDARD_DECK,
		"can_bust": false,
		"bet": 1,
		"rule": "half_insurance",
		"desc": "你的保险效果减半。它自己每回合打 4 张，靠堆护甲拖时间的那套会很难受。",
	},
	{
		"name": "铁算盘",
		"id": "abacus",
		"tier": 1,
		"bankroll": 46,
		"deck": ALL_PRESS_DECK,
		"can_bust": false,
		"bet": 1,
		"rule": "",
		"desc": "牌组里全是压注，一张护盘都没有 —— 它身上没有保险护体。每回合打 4 张，打它要快。",
	},

	# ================= tier 2：开始有针对性 =================
	{
		"name": "收税人",
		"id": "taxman",
		"tier": 2,
		"bankroll": 52,
		"deck": STANDARD_DECK,
		"can_bust": false,
		"bet": 1,
		"rule": "tax",
		"desc": "每两回合从你桌上拿走 1 个筹码，自己每回合打 4 张。攒筹码赌一把的打法会被它一直打断。",
	},
	{
		"name": "抽水机",
		"id": "rake",
		"tier": 2,
		"bankroll": 50,
		"deck": STANDARD_DECK,
		"can_bust": false,
		"bet": 1,
		"rule": "rich",
		"desc": "每回合能打 4 张牌，比你多一张。越拖越疼。",
	},
	{
		"name": "双薪",
		"id": "doubleshift",
		"tier": 2,
		"bankroll": 46,
		"deck": STANDARD_DECK,
		"can_bust": false,
		"bet": 1,
		"extra_chips": 1,
		"rule": "",
		"desc": "每回合打 4 张牌。没有花招，纯粹比你快 —— 慢热的牌组会被它压死。",
	},
	{
		"name": "霉运",
		"id": "jinx",
		"tier": 2,
		"bankroll": 44,
		"deck": GAMBLER_DECK,
		"can_bust": true,
		"bet": 2,
		"rule": "",
		"desc": "每回合押 2 打 2 张（约 39 点），而且真的会爆。输出最高，但也可能整回合白给。",
	},
	{
		"name": "账房",
		"id": "bookkeeper",
		"tier": 2,
		"bankroll": 50,
		"deck": TANKY_DECK,
		"can_bust": false,
		"bet": 2,
		"rule": "",
		"desc": "本金最厚，每回合先给自铺一层护甲，再押 2 打 2 张。没有爆发就打不穿它。",
	},

	# ================= tier 3：Boss =================
	{
		"name": "疯子",
		"id": "madman",
		"tier": 3,
		"bankroll": 52,
		"deck": GAMBLER_DECK,
		"can_bust": true,
		"bet": 2,
		"rule": "",
		"desc": "每回合押 2 打 2 张，倍率够了还会加倍。输出最高，但也可能整回合白给。",
	},
	{
		"name": "荷官",
		"id": "croupier",
		"tier": 3,
		"bankroll": 44,
		"deck": STANDARD_DECK,
		"can_bust": false,
		"bet": 2,
		"rule": "",
		"cash": 0.45,
		"desc": "本金薄，但兑现系数比你高得多，每回合押 2 打 2 张。两回合就能把你打残。",
	},
	{
		"name": "镜像·你",
		"id": "mirror",
		"tier": 3,
		"bankroll": 58,
		"deck": STANDARD_DECK,
		"can_bust": false,
		"bet": 1,
		"extra_chips": 1,
		"rule": "mirror",
		"desc": "它拿你这一局带的牌组打你，连等级都一样，每回合打 4 张。你的收藏再强也压不过它。",
	},
	{
		"name": "双簧",
		"id": "duo",
		"tier": 3,
		"bankroll": 46,
		"deck": STANDARD_DECK,
		"can_bust": false,
		"bet": 1,
		"extra_chips": 2,
		"rule": "",
		"desc": "每回合打 6 张牌 —— 是你的一倍。倍率攒不够的牌组，会被它一回合打穿。",
	},
	{
		"name": "庄家·本尊",
		"id": "boss",
		"tier": 3,
		"bankroll": 40,
		"deck": STANDARD_DECK,
		"can_bust": false,
		"bet": 3,
		"rule": "",
		"desc": "每张押 3。一回合只打一张牌，但那一张就是 39 点伤害。你必须比它先死。",
	},
	{
		"name": "腐蚀者",
		"id": "corroder",
		"tier": 3,
		"bankroll": 75,
		"deck": STANDARD_DECK,
		"can_bust": false,
		"bet": 1,
		"rule": "corrode",
		"desc": "每回合把你等级最高的一张牌永久降一级，自己打 4 张。它不靠伤害赢，靠拖。",
	},
]

const PLAYER_START_BANKROLL := 70
const BATTLE_HEAL := 70
const MAX_BET := 3
# 天赋不再按"赢了几场"发，而是每次从撤离点选择"继续"时发一个
const AUGMENT_AFTER_WINS := []

# ---------------- 搜打撤：一次赌局 ----------------
const STAGE_LENGTH := 6     # 一个阶段几场
# ---------------- 掉落 = 敌人本金的百分之几 ----------------
# 打败谁，就拿走他本金的一部分。大 Boss 是 100% —— 你赢走了他的全部。
# 因为敌人本金随阶段线性变厚，掉落也自动跟着变厚，不需要另外调。
const LOOT_RATIO_NORMAL := 0.30
const LOOT_RATIO_MINIBOSS := 0.60
const LOOT_RATIO_BIGBOSS := 1.00

# ---------------- 无尽阶段 ----------------
# 每个阶段开始时选一个天赋。普通场一局 3 个，各档可以不同。
const MAX_AUGMENTS_PER_RUN := 3
# 阶段越深，庄家本金越高：阶段 1 不变，往后每阶段 +28%
const STAGE_BANKROLL_GROWTH := 0.28
# 每过几个阶段，庄家每回合多拿 1 个筹码
const STAGE_CHIP_EVERY := 3

# ---------------- 难度档位：新手场 / 普通场 / 困难场 ----------------
#
#  三档只改四件事：入场费、敌人强度（本金）、敌人组成（tier 表）、收益。
#  真正的分界是「输了会不会丢牌组」：
#    新手场 = 唯一的「白打一场」，用来试牌组，所以它的收益必须压到很低，
#             否则它就是个零风险的提款机（82% 通过率 + 4 倍收益 = 无限钱）；
#    普通 / 困难 = 输了连牌组一起没，赌注就是这副牌。
#
#  一个阶段的 tier 表（第 3 场 = 小 Boss，最后一场 = 大 Boss；Boss 战之后是撤离点）：
#    新手（3 场）阶段 1–2 全 t1；阶段 3 = 2×t1 + 1×t2（小 Boss，没有大 Boss）
#    普通（5 场）阶段 1–2 = 2×t1 + 3×t2；阶段 3 = 4×t2 + 1×t3（小 Boss + 大 Boss）
#    困难（7 场）= 1×t1 + 5×t2 + 1×t3（每阶段第 3 场小 Boss、末尾第 7 场大 Boss）
#
#  2026-12-02 三维难度（血量 100/200/280、阶段间回满、阶段 3/5/7 场）之后，
#  旧的「本金 100」实测数字已作废；当前通过率见 docs/平衡报告_v2.md。
const ENTRY_FEE := 100      # 普通场入场费（新手 0 / 困难 233）
const RUN_HP := 100         # 默认血量（教学局与兜底用）；三档实际血量见 MODES 的 hp 字段
const BASE_HAND_CAP := 6    # 基础手牌上限；天赋「牌桌」+2

const MODE_ROOKIE := "rookie"
const MODE_NORMAL := "normal"
const MODE_HARD := "hard"
const MODE_ORDER := ["rookie", "normal", "hard"]

const MODES := {
	"rookie": {
		"name": "新手场",
		"fee": 0,
		"lose_deck": false,
		"bankroll_mult": 0.6,
		"gold_mult": 0.2,
		"loot_lv2": 0.0,
		"loot_affix": 0.0,
		"loot_lv3": 0.0,
		"loot_lv3_stage": 99,
		"loot_lv3_step": 0.0,
		"loot_lv3_max": 0.0,
		"augments": 2,
		"hp": 100,
		"heal": 0.0,
		"stages": 3,
		"desc": "输了只是这一局白打，牌组还在。\n3 场一个阶段，阶段无尽；前两个阶段没有 Boss，从第 3 阶段起才有小 Boss。\n没有战后回血 —— 一个阶段打完才回满。",
	},
	"normal": {
		"name": "普通场",
		"fee": ENTRY_FEE,
		"lose_deck": true,
		"bankroll_mult": 1.0,
		"gold_mult": 1.0,
		"loot_lv2": LOOT_LV2_CHANCE,
		"loot_affix": LOOT_AFFIX_CHANCE,
		"loot_lv3": 0.08,
		"loot_lv3_stage": 4,
		"loot_lv3_step": 0.04,
		"loot_lv3_max": 0.40,
		"augments": MAX_AUGMENTS_PER_RUN,
		"hp": 200,
		"heal": 0.0,
		"stages": 5,
		"desc": "主战场。输了，带进来的这副牌组就留在庄家手里。\n5 场一个阶段，阶段无尽；每阶段第 3 场小 Boss，每 3 个阶段末尾来一次大 Boss。\n打完一个阶段才回满血。",
	},
	"hard": {
		"name": "困难场",
		"fee": 233,
		"lose_deck": true,
		"bankroll_mult": 1.15,
		"gold_mult": 4.0,
		"loot_lv2": 0.80,
		"loot_affix": 0.75,
		"loot_lv3": 0.15,
		"loot_lv3_stage": 1,
		"loot_lv3_step": 0.06,
		"loot_lv3_max": 0.55,
		"augments": 4,
		"hp": 280,
		"heal": 0.0,
		"stages": 7,
		"desc": "7 场一个阶段，阶段无尽；每阶段第 3 场小 Boss，每阶段末尾第 7 场大 Boss。\n打完一个阶段才回满血。",
	},
}


static func mode(id: String = MODE_NORMAL) -> Dictionary:
	if not MODES.has(id):
		return MODES[MODE_NORMAL]
	return MODES[id]


static func mode_name(id: String = MODE_NORMAL) -> String:
	return str(mode(id)["name"])


static func mode_fee(id: String = MODE_NORMAL) -> int:
	return int(mode(id)["fee"])


static func mode_augments(id: String = MODE_NORMAL) -> int:
	return int(mode(id)["augments"])


static func mode_loses_deck(id: String = MODE_NORMAL) -> bool:
	return bool(mode(id)["lose_deck"])


# 这一档的血量上限 / 阶段间回血比例（当前三档都是 0.0，即打完一个阶段直接回满）/ 一个阶段的场数
static func mode_hp(id: String = MODE_NORMAL) -> int:
	return int(mode(id)["hp"])


static func mode_heal(id: String = MODE_NORMAL) -> float:
	return float(mode(id)["heal"])


static func mode_stages(id: String = MODE_NORMAL) -> int:
	return int(mode(id)["stages"])


# 这一档第 stage_index 个阶段的 tier 表（末尾那场是 Boss）
static func stage_tiers(mode_id: String = MODE_NORMAL, stage_index: int = 0) -> Array:
	var out: Array = []
	match mode_id:
		MODE_ROOKIE:
			out = [1, 1, 2] if stage_index >= 2 else [1, 1, 1]
		MODE_NORMAL:
			out = [2, 2, 2, 2, 3] if stage_index >= 2 else [1, 1, 2, 2, 2]
		_:
			out = [1, 2, 2, 2, 2, 2, 3]
	return out.slice(0, mode_stages(mode_id))


# 第一个阶段的表（UI 用）；开局请用 stage_tiers(mode, 0)
static func mode_tiers(id: String = MODE_NORMAL) -> Array:
	return stage_tiers(id, 0)


# 骰子：把 0..1 的掷出值翻成 1..99 的「掷出点数」。
# 翻法是取反 —— 这样「点数 ≤ 成功率」就是成功，和押注卡片上写的百分比同向。
# 两个十位骰显示它的十位和个位（例如 27 → 骰面 2 和 7）。
static func dice_point(roll: float) -> int:
	return clampi(int(ceil((1.0 - roll) * 100.0)), 1, 99)


# ---------------- 名词解释（图鉴用） ----------------
const GLOSSARY := [
	{
		"term": "本金",
		"desc": "你的血量。被庄家打到 0 就破产出局，整局清零。",
	},
	{
		"term": "筹码",
		"desc": "下注用的资源。每回合开始发 3 个，没花完的会留在桌上（上限 9）。所以你可以攒两回合，赌一把大的。",
	},
	{
		"term": "押注 1 / 2 / 3",
		"desc": "打出一张牌之前，先选押几个筹码。押得越大，倍率涨得越多，但成功率也越低。押 1 / 2 / 3 的成功率分别是 90% / 80% / 65%。",
	},
	{
		"term": "成功率",
		"desc": "这一次押注不爆的概率。成功率 = 1 − 爆率。注意它是「一张牌」的概率：一回合打 3 张，全部成功的概率是成功率的 3 次方；押 3 连打 3 张只有 27%。",
	},
	{
		"term": "押注涨幅",
		"desc": "押 1 涨 +1 倍率，押 2 涨 +3，押 3 涨 +6。注意这不是线性的——押 3 的倍率效率是押 1 的三倍，代价是成功率从 90% 降到 65%。押注卡片上的「倍率 +1 / +3 / +6」就是它。",
	},
	{
		"term": "倍率",
		"desc": "伤害的放大器。每押一次注，倍率就往上走。回合结束时重置为 ×1。",
	},
	{
		"term": "收手",
		"desc": "结束你的回合。系统会立刻把当前倍率换成伤害，打在庄家身上，然后庄家行动。",
	},
	{
		"term": "爆掉",
		"desc": "押注失败：倍率归 1、损失 3 本金，而且这个回合立刻结束——剩下的牌都不能打了。",
	},
	{
		"term": "兑现系数 ★",
		"desc": "倍率换伤害的「汇率」。结算公式是：【伤害 =（兑现系数 + 加成）× 倍率²】。你的基础是 0.4，庄家是 0.8。所以同样的倍率，他打出的伤害是你的两倍——这就是庄家优势。有些卡（对冲、铁账、反扑）会提高它。卡面上写「伤害 +30%」，意思就是兑现系数从 0.40 涨到 0.52。",
	},
	{
		"term": "兑现系数 举例",
		"desc": "倍率 ×4 时：你（0.4）× 16 = 6 点伤害；庄家（0.8）× 16 = 13 点伤害。差一倍。",
	},
	{
		"term": "保险",
		"desc": "抵挡本回合受到的本金损失。每回合开始时清零（除非有「护城河」）。",
	},
	{
		"term": "下注次数",
		"desc": "本回合你已经押了几次注。像「利息」这种卡按它给筹码。",
	},
	{
		"term": "天赋",
		"desc": "局间三选一的强化。改的是规则，不是简单加数值。",
	},
	{
		"term": "流派标签",
		"desc": "压 = 倍率、守 = 保险、穷 = 低本金、快 = 筹码与抽牌。只是分类，不影响规则。",
	},
]


# ---------------- 阶段结构 ----------------
# 阶段**无尽**：每阶段末尾（打完最后一场）都是撤离点，玩家想走就走、想继续就继续。
# 敌人按阶段加厚（见 scale_opponent / dealer.damage_mult），没有天花板。
#
# RUN_STAGES 现在只剩两个用途，**不再是「一局几个阶段」**：
#   1. 大 Boss 的编排周期（普通场每 3 个阶段来一次，见 boss_kind）
#   2. 新手场「前两个阶段没有 Boss」的那个门槛
# 每阶段几场由难度决定：新手 3 / 普通 5 / 困难 7。
const RUN_STAGES := 3


static func boss_kind(mode_id: String, stage_index: int, fight_index: int) -> String:
	var n := mode_stages(mode_id)
	if fight_index < 0 or fight_index >= n:
		return ""
	match mode_id:
		MODE_ROOKIE:
			# 新手场：前两个阶段没有 Boss，从第 3 阶段起每阶段第 3 场一个小 Boss
			return "miniboss" if stage_index >= 2 and fight_index == 2 else ""
		MODE_NORMAL:
			# 普通场：每阶段第 3 场小 Boss；大 Boss 每 RUN_STAGES 个阶段来一次
			# （阶段 3、6、9…）。阶段是无尽的，所以大 Boss 也是个周期，不是终点。
			if fight_index == 2:
				return "miniboss"
			return "bigboss" if (stage_index + 1) % RUN_STAGES == 0 and fight_index == n - 1 else ""
		_:
			# 困难场：每阶段第 3 场小 Boss，每阶段末尾（第 7 场）都是大 Boss
			if fight_index == 2:
				return "miniboss"
			return "bigboss" if fight_index == n - 1 else ""


static func loot_ratio(kind: String) -> float:
	match kind:
		"bigboss":
			return LOOT_RATIO_BIGBOSS
		"miniboss":
			return LOOT_RATIO_MINIBOSS
	return LOOT_RATIO_NORMAL


# 打赢这个敌人能拿走多少金币（kind 由 boss_kind 决定，gold_mult 来自难度档位）
static func loot_for_enemy(opp: Dictionary, kind: String, gold_mult: float = 1.0) -> int:
	return maxi(1, int(round(float(opp["bankroll"]) * loot_ratio(kind) * gold_mult)))


# 无尽阶段：同一个敌人，阶段越深越强
# bankroll_mult 是难度档位的敌人强度（新手 ×0.6 / 普通 ×1.0 / 困难 ×1.15）
static func scale_opponent(opp: Dictionary, stage_index: int, bankroll_mult: float = 1.0) -> Dictionary:
	var out := opp.duplicate(true)
	if not is_equal_approx(bankroll_mult, 1.0):
		out["bankroll"] = int(round(float(out["bankroll"]) * bankroll_mult))
	if stage_index <= 0:
		return out
	out["bankroll"] = int(round(float(opp["bankroll"]) * bankroll_mult * (1.0 + STAGE_BANKROLL_GROWTH * float(stage_index))))
	var extra := stage_index / STAGE_CHIP_EVERY
	if extra > 0:
		out["extra_chips"] = extra
	return out


# 一个阶段 = 普通, 普通, 小Boss, 普通, 普通, 大Boss
# tier 表由难度档位给；深度靠 scale_opponent 按阶段叠，无尽也不会有天花板。
static func pick_stage(stage_index: int = 0, mode_id: String = MODE_NORMAL,
		rng: RandomNumberGenerator = null) -> Array:
	var r := _rand(rng)
	var pools := {1: [], 2: [], 3: []}
	for opp in OPPONENTS:
		var t := int(opp["tier"])
		if pools.has(t):
			pools[t].append(opp)
	for t in pools:
		_shuffle(pools[t], r)

	var mult := float(mode(mode_id)["bankroll_mult"])
	var cursor := {1: 0, 2: 0, 3: 0}
	var out: Array = []
	for raw_tier in stage_tiers(mode_id, stage_index):
		var tier: int = int(raw_tier)
		if not pools.has(tier) or pools[tier].is_empty():
			continue
		var pool: Array = pools[tier]
		if cursor[tier] >= pool.size():
			_shuffle(pool, r)
			cursor[tier] = 0
		out.append(scale_opponent(pool[cursor[tier]], stage_index, mult))
		cursor[tier] = int(cursor[tier]) + 1
	return out


# 处理"改牌组"的天赋。main 和测试都走这里。
# 输入输出都是「卡实例」数组（字符串会被自动包成实例）。
static func transform_deck(deck: Array, aug_id: String,
		rng: RandomNumberGenerator = null) -> Array:
	var r := _rand(rng)
	var out := normalize_deck(deck)
	# 转行类会整体换牌。换出来的牌沿用原牌组的**平均等级** ——
	# 等级系统是后加的，这三件曾经静悄悄把一副 Lv3 牌组打回 Lv1。
	var avg := deck_avg_level(out)
	match aug_id:
		"swap_strike":
			for i in out.size():
				if card_id(out[i]) == "press":
					out[i] = make_card("double", int(out[i]["lv"]), str(out[i]["affix"]))
		"swap_guard":
			for i in out.size():
				if card_id(out[i]) == "guard":
					out[i] = make_card("bulwark", int(out[i]["lv"]), str(out[i]["affix"]))
		"add_allin":
			for n in 2:
				if out.size() > 0:
					out.remove_at(r.randi() % out.size())
					out.append(make_card("allin", avg, ""))
		"to_poor":
			out = _deck_at_level([
				"bloodpact", "bloodpact", "bloodpact", "bloodpact",
				"laststand", "laststand", "laststand",
				"riposte", "riposte",
			], avg)
		"to_tempo":
			out = _deck_at_level([
				"greedy", "greedy", "greedy", "greedy",
				"skim", "skim", "skim",
				"reshuffle", "reshuffle",
			], avg)
	return out


# 一副牌组的平均等级（四舍五入，夹在 1..MAX_LV）
static func deck_avg_level(deck: Array) -> int:
	if deck.is_empty():
		return 1
	var total := 0
	for c in deck:
		total += card_lv(c)
	return clampi(int(round(float(total) / float(deck.size()))), 1, MAX_LV)


static func _deck_at_level(ids: Array, lv: int) -> Array:
	var out: Array = []
	for id in ids:
		out.append(make_card(str(id), lv, ""))
	return out


# ------------------------------------------------------------
#  街机得分（撤离成功时结算）
# ------------------------------------------------------------
#  为什么要有单独的「分」：金币是经济，会被花掉、会被入场费吃掉，比不了；
#  分数是「这一局打得多好」的单一数字，能刷、能破纪录 —— 这是街机让人
#  再投一枚币的原始动力。
#
#  构成：撤离金币 × 阶段深度倍率 + 连胜加成
#    · 阶段越深，倍率越高（0/1/2 → 1.0/1.5/2.0）：鼓励往深里打，而不是
#      在第一个撤离点就跑
#    · 连胜 +(500 × 已有连胜)：连赢的人下一把更值钱，输了归零
const SCORE_STREAK_BONUS := 500


static func run_score(carried: int, stage_index: int, streak: int) -> int:
	var depth_mult := 1.0 + 0.5 * float(maxi(stage_index, 0))
	var base := int(round(float(maxi(carried, 0)) * depth_mult))
	return base + maxi(streak, 0) * SCORE_STREAK_BONUS


# ------------------------------------------------------------
#  每日挑战（同一天、所有人、同一副牌序）
# ------------------------------------------------------------
#  种子只跟本地日期走，不跟账号走 —— 「今天的局长什么样」可以互相说。
const DAILY_BONUS := 200


static func daily_date() -> String:
	return Time.get_date_string_from_system()  # 本地日期，形如 2026-12-01


# 日期 → 种子。自己写 FNV-1a 而不用 String.hash()：免得换引擎版本就换一副牌。
static func daily_seed_for(date: String) -> int:
	var h := 2166136261
	for i in date.length():
		h = (h ^ date.unicode_at(i)) * 16777619
		h = h & 0x7fffffff
	return h


# ------------------------------------------------------------
#  词条加工（局外重铸 / 转移）
# ------------------------------------------------------------
const TRANSFER_AFFIX_COST := 100


static func reforge_cost(card) -> int:
	var tier := card_tier(card_id(card))
	var idx := clampi(tier - 1, 0, TIER_PRICE.size() - 1)
	return int(TIER_PRICE[idx])


static func roll_affix_excluding(exclude: String, rng: RandomNumberGenerator = null) -> String:
	var r := _rand(rng)
	var keys := AFFIXES.keys()
	var pool: Array = []
	for k in keys:
		if str(k) != exclude:
			pool.append(str(k))
	if pool.is_empty():
		return ""
	return str(pool[r.randi() % pool.size()])


# ------------------------------------------------------------
#  撤离点保险箱（提前寄回银行）
# ------------------------------------------------------------
const SAFEBOX_FEE_RATIO := 0.25


static func safebox_gold_fee(amount: int) -> int:
	if amount <= 0:
		return 0
	return maxi(10, int(round(float(amount) * SAFEBOX_FEE_RATIO)))


static func safebox_card_fee(card) -> int:
	return maxi(15, int(round(float(card_price(card)) * SAFEBOX_FEE_RATIO)))


# ------------------------------------------------------------
#  挑战里程碑与专属卡背
# ------------------------------------------------------------
const CARD_BACKS := {
	"": {"name": "主题默认", "bg": Color(0, 0, 0, 0), "edge": Color(0, 0, 0, 0)},
	"obsidian_gold": {"name": "金边黑曜", "bg": Color("#14151A"), "edge": Color("#E5B85C")},
	"crimson_velvet": {"name": "绯红丝绒", "bg": Color("#5C1216"), "edge": Color("#F0C26E")},
	"jade_dragon": {"name": "皇家翡翠", "bg": Color("#0C3D2C"), "edge": Color("#7BE0AD")},
	"abyss_violet": {"name": "深渊紫金", "bg": Color("#24123D"), "edge": Color("#C98BFF")},
	"star_compass": {"name": "星辰罗盘", "bg": Color("#132742"), "edge": Color("#99D1FF")},
}

const ACHIEVEMENTS := [
	{"id": "first_extract", "name": "初尝甜头", "desc": "成功撤离 1 次", "reward_back": ""},
	{"id": "streak_3", "name": "连战连捷", "desc": "连续撤离 3 局", "reward_back": "obsidian_gold"},
	{"id": "streak_5", "name": "赌场常客", "desc": "连续撤离 5 局", "reward_back": "crimson_velvet"},
	{"id": "deep_3", "name": "深潜者", "desc": "到达第 3 阶段并撤离", "reward_back": ""},
	{"id": "deep_5", "name": "无尽深渊", "desc": "到达第 5 阶段并撤离", "reward_back": "abyss_violet"},
	{"id": "mult_20", "name": "倍率狂人", "desc": "单场倍率达到 ×20.0 以上", "reward_back": ""},
	{"id": "rich_5000", "name": "金库大亨", "desc": "银行存款达到 5000 金", "reward_back": "jade_dragon"},
	{"id": "daily_3", "name": "每日打卡", "desc": "累计通关 3 次每日挑战", "reward_back": "star_compass"},
	{"id": "boss_10", "name": "庄家克星", "desc": "累计击败 10 名对手", "reward_back": ""},
]


static func achievement_by_id(id: String) -> Dictionary:
	for a in ACHIEVEMENTS:
		if str(a.get("id", "")) == id:
			return a
	return {}
