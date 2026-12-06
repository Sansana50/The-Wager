extends RefCounted

## 和风花札 · 百鬼夜行专属风味文案映射（仅替换表现层名称与风味，所有数值与机制 100% 不变）。

const UiTheme = preload("res://scripts/ui_theme.gd")

const CARD_NAMES := {
	"press": "赤短・鬼火",
	"point": "花见酒",
	"probe": "探灯",
	"bluff": "狐疑",
	"insight": "千里眼",
	"chain": "百鬼连行",
	"squeeze": "鬼手",
	"double": "倍役・猪鹿蝶",
	"allin": "孤月・背水",
	"guard": "青波・水神",
	"buffer": "竹上雀",
	"brace": "木栅",
	"watch": "观月",
	"bulwark": "罗生门",
	"hedge": "阴阳平衡",
	"ledger": "鬼簿",
	"moat": "护城樱",
	"convert": "化金",
	"scrape": "刮骨",
	"grit": "忍法・咬牙",
	"thin": "削竹",
	"riposte": "居合反斩",
	"laststand": "末路鬼",
	"bloodpact": "血樱契",
	"lastgasp": "残月",
	"burn": "焚灯",
	"deathbed": "彼岸花",
	"greedy": "贪婪狐",
	"tally": "朱印记",
	"coin": "铜钱草",
	"skim": "柳间蛙",
	"mint": "小判铸造",
	"interest": "生息竹",
	"reshuffle": "换札",
	"jackpot": "五光大役",
	"overdraft": "望月・狐面",
	"ace": "桐上凤凰",
}

const AUGMENT_NAMES := {
	"iron_grip": "铁鬼腕",
	"table": "大花席",
	"extra_chip": "添木札",
	"cold_blood": "冰狐面",
	"vault": "御金藏",
	"double_down": "倍役狂赌",
	"slow_play": "细水枯山",
	"blood_sport": "血樱祭",
	"stubborn": "不动明王",
	"backwater": "背水一斩",
	"blitz": "居合先手",
	"tax_free": "免税御札",
	"swap_strike": "血洗百鬼",
	"swap_guard": "罗生重甲",
	"add_allin": "修罗赌徒",
	"to_poor": "彼岸・修罗",
	"to_tempo": "疾风・百鬼",
	"loan": "高利阎魔",
	"ante": "初注灯",
	"pump": "引水竹筒",
	"high_odds": "高赔鬼注",
	"deep_pocket": "深袖藏金",
	"cashback": "返礼",
	"raise": "加码・重注",
	"policy": "免死御守",
	"forge": "名刀锻造",
	"combo": "三连役",
	"savings": "蓄札生息",
	"second_chance": "九尾替身",
	"pawn": "夜当铺",
	"continue_run": "续夜宴",
	"all_in": "全押乾坤",
	"buy_life": "延命符",
	"insurance_box": "漆金护匣",
	"deterrence": "鬼神威压",
	"all_or_nothing": "一掷乾坤",
	"mind_reading": "心眼通",
	"card_reading": "观札术",
}

const AUGMENT_MARKS := {
	"iron_grip": "鬼",
	"table": "席",
	"extra_chip": "札",
	"cold_blood": "狐",
	"vault": "藏",
	"double_down": "倍",
	"slow_play": "水",
	"blood_sport": "樱",
	"stubborn": "守",
	"backwater": "斩",
	"blitz": "迅",
	"tax_free": "免",
	"swap_strike": "血",
	"swap_guard": "门",
	"add_allin": "孤",
	"to_poor": "岸",
	"to_tempo": "风",
	"loan": "阎",
	"ante": "灯",
	"pump": "筒",
	"high_odds": "赔",
	"deep_pocket": "袖",
	"cashback": "礼",
	"raise": "码",
	"policy": "御",
	"forge": "锻",
	"combo": "连",
	"savings": "息",
	"second_chance": "尾",
	"pawn": "当",
	"continue_run": "宴",
	"all_in": "坤",
	"buy_life": "命",
	"insurance_box": "匣",
	"deterrence": "威",
	"all_or_nothing": "掷",
	"mind_reading": "心",
	"card_reading": "观",
}

const AUGMENT_DESCS := {
	"iron_grip": "爆掉只损失 1 点军资金。",
	"table": "手牌上限 +2。",
	"extra_chip": "每回合多拿 1 枚木札。",
	"cold_blood": "参注的成功率 +10%。",
	"vault": "木札上限 +3；给木札的卡效果翻倍；每回合前 2 次押注成功率 +10%。",
	"double_down": "押注涨幅变为 +2 / +5 / +9，但每档成功率 -10%。",
	"slow_play": "押注涨幅变为 +1 / +2 / +3，但每回合多拿 2 枚木札、每档成功率 +10%。",
	"blood_sport": "爆掉不再结束回合，改为弃掉 1 张随机手牌。",
	"stubborn": "你的护身在回合结束时不清零。",
	"backwater": "军资金 ≤ 30 时，伤害 +50%。",
	"blitz": "每场战斗的第 1 回合，倍率涨幅 ×2。",
	"tax_free": "每回合多拿 1 枚木札，且木札上限 +2。",
	"swap_strike": "牌组里所有「赤短・鬼火」换成「倍役・猪鹿蝶」。",
	"swap_guard": "牌组里所有「青波・水神」换成「罗生门」。",
	"add_allin": "随机弃掉 2 张牌，获得 2 张「孤月・背水」。",
	"to_poor": "牌组变为 4 血樱契 + 3 末路鬼 + 2 居合反斩。",
	"to_tempo": "牌组变为 4 贪婪狐 + 3 柳间蛙 + 2 换札。",
	"loan": "伤害 +38%，但最大军资金 -10。",
	"ante": "每个回合都从 ×1.5 起步，而不是 ×1。",
	"pump": "每回合多抽 1 张牌，且每回合第一张牌不花木札。",
	"high_odds": "伤害 +30%，但庄家每回合伤害 +2。",
	"deep_pocket": "每进入一个新阶段，本场伤害 +10%（最多 +40%）。",
	"cashback": "撤离成功时，本局金币 +50%。",
	"raise": "每继续一次，本局金币额外 +25%（复利）。",
	"policy": "本局撤离失败，牌组不进当铺（战利品照样丢）。",
	"forge": "撤离成功时，牌组里随机一张卡永久 +1 级。",
	"combo": "同一回合每连续成功 3 次押注，下一张牌额外 +2 倍率。",
	"savings": "回合开始时若还剩 6 枚以上木札，本回合多拿 1 枚木札。",
	"second_chance": "爆掉时有 25% 概率不结束回合（每场最多 1 次）。",
	"pawn": "回合开始时若手牌 ≥4 张，当掉最不值钱的一张换 3 枚木札（每场最多 2 次）。",
	"continue_run": "撤离结算时可以「续摊」：在同一阶段立刻再开一局，战利品从零开始。",
	"all_in": "手牌上限 -1，但所有押注的倍率涨幅 +1（壱 +2 / 弐 +4 / 参 +7），每张牌爆率 +5%。",
	"buy_life": "本局命魂上限 +25%。",
	"insurance_box": "护身每回合保留，但最多存 6 点。",
	"deterrence": "庄家每次收手的伤害 -1。",
	"all_or_nothing": "每张牌有 70% 概率让本次倍率涨幅 ×2。",
	"mind_reading": "每场战斗的第一张牌必定不爆，且额外 +2 倍率。",
	"card_reading": "开局多 1 点护身；首回合多抽 1 张牌。",
}

const ENEMY_NAMES := {
	"novice": "提灯小鬼",
	"imp": "河童小鬼",
	"cheater": "狐面千术师",
	"abacus": "算盘妖怪",
	"taxman": "年贡使者",
	"rake": "吞金大蟾",
	"doubleshift": "双面罗刹",
	"jinx": "厄运乌鸦",
	"bookkeeper": "鬼簿书生",
	"apprentice": "见习狸猫",
	"madman": "狂骨武者",
	"croupier": "百鬼荷官",
	"mirror": "水镜幻影",
	"duo": "双生鬼面",
	"boss": "般若大庄家",
	"corroder": "妖蛇姬",
}


static func is_ukiyo() -> bool:
	return UiTheme.active_theme_id == "ukiyo"


static func card_name(id: String, fallback: String) -> String:
	if is_ukiyo() and CARD_NAMES.has(id):
		return str(CARD_NAMES[id])
	return fallback


static func augment_name(id: String, fallback: String) -> String:
	if is_ukiyo() and AUGMENT_NAMES.has(id):
		return str(AUGMENT_NAMES[id])
	return fallback


static func augment_desc(id: String, fallback: String) -> String:
	if is_ukiyo() and AUGMENT_DESCS.has(id):
		return str(AUGMENT_DESCS[id])
	return fallback


static func augment_mark(id: String, fallback: String) -> String:
	if is_ukiyo() and AUGMENT_MARKS.has(id):
		return str(AUGMENT_MARKS[id])
	return fallback


static func enemy_name(id: String, fallback: String) -> String:
	if is_ukiyo() and ENEMY_NAMES.has(id):
		return str(ENEMY_NAMES[id])
	return fallback
