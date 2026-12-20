extends RefCounted

# ============================================================
#  局外数据：银行 / 收藏 / 当前卡组
#
#  现在只活在这个进程里 —— 关掉游戏就重置。
#  存档做出来之后，只要改这里的读写，所有界面都不用动。
# ============================================================

const GameData = preload("res://scripts/game_data.gd")

const STARTING_BANK := 500
const MAX_DECK := 9
const MAX_SAME_CARD := 3   # 一副牌组里，同名卡最多 3 张

# ---------------- 合成 ----------------
const FUSE_COST := 3            # 3 张同名同级 → 1 张高一级
const MAX_CARD_LV := 3
# 收藏少于这个数就不许合成：合成会掉牌，别把仅够一套卡组的牌烧掉
const FUSE_MIN_COLLECTION := 11

static var bank: int = STARTING_BANK
# 街机式记录：最高分是「还想再来一把」的锚点；连胜是连续撤离成功的次数
# （撤离 +1、破产归零），既是展示也是下一局的加成来源。
static var best_score := 0
static var streak := 0
static var collection: Array = []   # 拥有的卡实例（每张有唯一 uid）
static var active_deck: Array = []  # 下一局要用的 9 张
static var shop_stock: Array = []   # 卡店货架
static var shop_ready := false      # 只在第一次进店时进货，买完不会自动补
static var seen_tips: Dictionary = {}  # 新手提示，只弹一次
# 当前难度档位。每次开局都可以重选；不存在存档里，重启回默认「普通场」。
static var mode: String = GameData.MODE_NORMAL

# 菜单点「教学模式」时置 true，main.tscn 起来后读一次并清掉。
# 不落盘：这是「这一次要干什么」的临时状态，不是玩家的资产。
static var tutorial_request := false
static var tutorial_lesson := 1     # 1 = 基础课，2 = 进阶课，3 = 赌注课（押 2 / 押 3）

# 进行中的一局：每场战斗开始前写一次存档点，撤离成功 / 全灭时清空。
# 只记「这一场开始时是什么样」，读回来就从这一场重打 —— 不做任何防作弊
# （单机游戏，加密/校验/次数限制都比作弊本身更难看）。存的是完整状态：
# 牌组、本金、金币、战利品、阶段与场次、已经配好的天赋、难度档位。
static var run: Dictionary = {}

# 菜单点「继续上一局」时置 true，main.tscn 起来后读一次并清掉（同 tutorial_request）。
static var resume_request := false

# 菜单点「每日挑战」时置 true，main.tscn 起来后读一次并清掉（同 tutorial_request）。
static var daily_request := false

# 最近一次通关每日挑战的日期（yyyy-mm-dd）。同一天只奖励一次，跨天自动失效。
static var daily_date := ""

# ---------------- 预设卡组槽位（3 套）----------------
const DECK_SLOT_COUNT := 3
static var deck_slots: Array = []   # [{"name": "卡组 1", "uids": [int, ...]}]
static var active_slot := 0

# ---------------- 生涯战绩 / 成就 / 每日打卡 ----------------
static var stats: Dictionary = {}
static var achievements: Dictionary = {}   # {ach_id: true}
static var equipped_back := ""
static var daily_history: Dictionary = {}  # {date: {"won": bool, "stage": int, "gold": int}}


# 有没有可以续跑的存档点
static func has_run() -> bool:
	return not run.is_empty()


static func clear_run() -> void:
	if run.is_empty():
		return
	run = {}
	save_now()


# 第一次遇到某个提示时返回 true（并记为已看过）
static func first_time(key: String) -> bool:
	if seen_tips.has(key):
		return false
	seen_tips[key] = true
	return true


# 这一天（yyyy-mm-dd）是否已经通关过每日挑战
static func daily_done_on(date: String) -> bool:
	return date != "" and daily_date == date


# 记下「今天通关了」。跨天不用清 —— 比的是日期串，不是布尔值。
static func mark_daily_done(date: String) -> void:
	if date == "" or daily_date == date:
		return
	daily_date = date
	save_now()


static func reset() -> void:
	bank = STARTING_BANK
	collection = []
	active_deck = []
	shop_stock = []
	shop_ready = false
	pawn = []
	pawn_locked = false
	seen_tips = {}
	daily_date = ""
	deck_slots = []
	active_slot = 0
	stats = default_stats()
	achievements = {}
	equipped_back = ""
	daily_history = {}
	ensure_deck_slots()
	ensure_ready()


# 收藏一开始是空的 —— 你在开局选的那套起始牌组，才是你的第一笔资产。
static func ensure_ready() -> void:
	pass


# ---------------- 牌组合法性 ----------------
#
#  「同名最多 3 张」是**全局唯一规则**，三个地方都守：
#    卡组编辑器（加不进去）/ 自动补牌组（不拼出违规的）/ 起始牌组（本身就合规）。
#  以前这三处标准不一样：编辑器拦、自动补牌组无视、起始牌组自己就放 4 张同名。

static func deck_is_legal(deck: Array) -> bool:
	if deck.size() != MAX_DECK:
		return false
	var same := {}
	for c in deck:
		var cid := GameData.card_id(c)
		same[cid] = int(same.get(cid, 0)) + 1
		if int(same[cid]) > MAX_SAME_CARD:
			return false
	return true


# 从收藏里能凑出的合法牌组（只算不改）；凑不满 9 张合法牌时返回空数组。
# 抽出来单独一个函数，是因为「能不能凑出来」这个判断在两个地方都要用：
# 一处是开局的自动配牌，另一处是卡组页「还不许走」的拦截 —— 后者必须是
# 无副作用的问句，不能借 ensure_deck_ready()（它会真的改写 active_deck）。
static func fillable_deck() -> Array:
	var same := {}
	var out: Array = []
	for c in collection:
		var cid := GameData.card_id(c)
		if int(same.get(cid, 0)) >= MAX_SAME_CARD:
			continue
		same[cid] = int(same.get(cid, 0)) + 1
		out.append(c)
		if out.size() == MAX_DECK:
			break
	if out.size() < MAX_DECK:
		return []
	return out


# 牌组够不够 9 张；不够就从收藏里凑（凑得出一副合法的就返回 true）
static func ensure_deck_ready() -> bool:
	if active_deck.size() == MAX_DECK and deck_is_legal(active_deck):
		return true
	if collection.size() < MAX_DECK:
		return false

	# 凑不满 9 张合法牌组（比如收藏只有两种卡）→ 不硬拼，
	# 让玩家去选一套起始牌组，而不是悄悄给他一副违规的牌。
	var out := fillable_deck()
	if out.is_empty():
		return false

	active_deck = out
	return true


static func deck_ready() -> bool:
	return active_deck.size() == MAX_DECK


# 收藏里加一批卡（撤离成功后 / 选起始牌组时调用）
static func add_to_collection(cards: Array) -> void:
	for c in cards:
		collection.append(GameData.normalize(c))
	save_now()


static func in_active_deck(card) -> bool:
	var uid := GameData.card_uid(card)
	for c in active_deck:
		if GameData.card_uid(c) == uid:
			return true
	return false


# 牌组里已有一张同名卡
static func same_name_count(card_id: String) -> int:
	var n := 0
	for c in active_deck:
		if GameData.card_id(c) == card_id:
			n += 1
	return n


# 破产：把带进去的 9 张从收藏里抹掉
static func lose_active_deck() -> void:
	var lost := {}
	for c in active_deck:
		lost[int(GameData.card_uid(c))] = true
	var kept: Array = []
	for c in collection:
		if not lost.has(int(GameData.card_uid(c))):
			kept.append(c)
	collection = kept
	active_deck = []
	shop_stock = []
	shop_ready = false


# ---------------- 卡店 ----------------
static func ensure_shop() -> void:
	if shop_ready:
		return
	shop_ready = true
	shop_stock = GameData.roll_shop_stock(GameData.SHOP_SLOTS)


static func refresh_shop() -> void:
	shop_stock = GameData.roll_shop_stock(GameData.SHOP_SLOTS)


# 买下货架第 index 张；返回是否成功
static func buy_from_shop(index: int) -> bool:
	if index < 0 or index >= shop_stock.size():
		return false
	var card: Dictionary = shop_stock[index]
	var price := GameData.card_price(card)
	if bank < price:
		return false
	bank -= price
	collection.append(card)
	shop_stock.remove_at(index)
	save_now()
	return true


# ---------------- 升星台（花金币升等级） ----------------
#
#  价格 = 差价。因为卡价是「等级 ×1 / ×3 / ×9」，Lv2 价正好是 3 张 Lv1 的价，
#  所以：
#      有 3 张 → 免费合成（等价 3x）
#      只有 1 张 → 付差价 2x，总投入同样是 3x
#  两条路的总价完全一样 —— 金币在这里是「替代运气」的资源，不是第二套定价。
#  和合成不同，升星是 1 对 1 的定向改动，所以不禁止卡组里的牌。

static func upgrade_cost(card) -> int:
	var lv := GameData.card_lv(card)
	if lv >= MAX_CARD_LV:
		return 0
	var now := GameData.card_price(card)
	var next := GameData.make_card(GameData.card_id(card), lv + 1, GameData.card_affix(card))
	return maxi(1, GameData.card_price(next) - now)


# 给指定的卡（按 uid）升一级。卡组里同一张也跟着升。
static func upgrade_card(uid: int) -> bool:
	var target := -1
	for i in collection.size():
		if GameData.card_uid(collection[i]) == uid:
			target = i
			break
	if target < 0:
		return false
	var cost := upgrade_cost(collection[target])
	if cost <= 0 or bank < cost:
		return false
	bank -= cost
	var new_lv := GameData.card_lv(collection[target]) + 1
	collection[target]["lv"] = new_lv
	for c in active_deck:
		if GameData.card_uid(c) == uid:
			c["lv"] = new_lv
	save_now()
	return true


# ---------------- 卖卡（收藏减肥） ----------------
#
#  收藏会一直变大，但牌组只有 9 格。用不上的卡可以按身价的 30% 卖回。
#  卡组里的牌不能卖 —— 那会把配好的牌组卖穿。
const SELL_RATIO := 0.3


static func sell_price(card) -> int:
	return maxi(1, int(round(float(GameData.card_price(card)) * SELL_RATIO)))


static func can_sell(uid: int) -> bool:
	for c in collection:
		if GameData.card_uid(c) == uid:
			return not in_active_deck(c)
	return false


static func sell_card(uid: int) -> bool:
	for i in collection.size():
		var c: Dictionary = collection[i]
		if GameData.card_uid(c) != uid:
			continue
		if in_active_deck(c):
			return false
		bank += sell_price(c)
		collection.remove_at(i)
		save_now()
		return true
	return false


# ---------------- 锻炉（天赋：撤离时免费升一张） ----------------

# 给牌组里随机一张卡永久 +1 级（进收藏）。已满级的不参与。
# 返回被升级的那张卡；没有可升的就返回空字典。
static func free_upgrade_random(deck: Array) -> Dictionary:
	var pool: Array = []
	for c in deck:
		var uid := GameData.card_uid(c)
		for owned in collection:
			if GameData.card_uid(owned) != uid:
				continue
			if GameData.card_lv(owned) < MAX_CARD_LV:
				pool.append(owned)
			break
	if pool.is_empty():
		return {}
	var target: Dictionary = pool[randi() % pool.size()]
	var new_lv := GameData.card_lv(target) + 1
	target["lv"] = new_lv
	for c in active_deck:
		if GameData.card_uid(c) == GameData.card_uid(target):
			c["lv"] = new_lv
	return target


# ---------------- 无痕存档 ----------------
#
#  没有「保存」按钮，也没有存档栏位：任何一次钱的变动、卡的变动都会立刻落盘。
#  存在 user://profile.json（和设置分开，设置那份是 user://settings.cfg）。
#  只存「局外数据」：银行 / 收藏 / 卡组 / 当铺 / 看过的提示。
#  难度档位不在这里 —— 它归设置（Settings.default_mode），只留一处真相。

const SAVE_DIR := "user://"
const SAVE_NAME := "profile.json"
# 这四个是 static var 而不是 const，只为一件事：测试能把整套存档搬进临时目录。
# 之前是 const，test_save 只能拿玩家真实存档当靶子 —— 每次跑测试都在
# app_userdata 里留一个 profile.corrupt-*.json；测试被中途 kill 时，
# 玩家的 profile.json 就真被测试数据覆盖了（2026-11-30 抓到过一次）。
static var SAVE_PATH := SAVE_DIR + SAVE_NAME
# 写盘先落 .tmp 再换名：直接覆盖 SAVE_PATH 时，写到一半被 kill（或断电、或引擎崩）
# 会留下一个半截 JSON，下次启动读到它就等于玩家进度归零。
static var SAVE_TMP := SAVE_DIR + SAVE_NAME + ".tmp"
# 上一次的存档。换名换到一半出事时还能从这份捞回来。
static var SAVE_BAK := SAVE_DIR + SAVE_NAME + ".bak"
static var SAVE_CORRUPT_PREFIX := SAVE_DIR + "profile.corrupt-"


# 把存档搬进 dir（以 / 结尾）。测试专用：玩家存档一个字都不该被测试碰到。
static func use_save_dir(dir: String) -> void:
	SAVE_PATH = dir + SAVE_NAME
	SAVE_TMP = SAVE_PATH + ".tmp"
	SAVE_BAK = SAVE_PATH + ".bak"
	SAVE_CORRUPT_PREFIX = dir + "profile.corrupt-"

static var _loaded := false
# 默认**不**读写磁盘：只有游戏入口（主页 / 战斗）会把它打开。
# 这样测试和单独打开的界面（截图用）不会污染玩家真实存档。
static var persist := false
# 一旦被测试锁死，场景里的 enable_persistence() 就不再生效
static var _persist_locked := false


static func disable_persistence() -> void:
	persist = false
	_loaded = true
	_persist_locked = true


static func enable_persistence() -> void:
	if _persist_locked:
		return
	# 截图 / 开发用：带上任何一个 shot* 参数就不读写盘，免得污染真实存档
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("shot"):
			return
	persist = true
	ensure_loaded()


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	load_now()


static func save_now() -> void:
	if not persist:
		return
	sync_active_slot()
	var data := {
		"v": 1,
		"bank": bank,
		"best_score": best_score,
		"streak": streak,
		"collection": collection,
		"active_deck": active_deck,
		"pawn": pawn,
		"pawn_locked": pawn_locked,
		"seen_tips": seen_tips,
		"uid": GameData.peek_uid(),
		"run": run,
		"daily_date": daily_date,
		"deck_slots": deck_slots,
		"active_slot": active_slot,
		"stats": stats,
		"achievements": achievements,
		"equipped_back": equipped_back,
		"daily_history": daily_history,
	}
	var f := FileAccess.open(SAVE_TMP, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	# 旧的 .bak 让位（rename 不会覆盖已有文件，不先删就永远换不动第二份）
	if FileAccess.file_exists(SAVE_BAK):
		dir.remove(SAVE_BAK)
	if FileAccess.file_exists(SAVE_PATH):
		dir.rename(SAVE_PATH, SAVE_BAK)
	# 走到这里主档已被挪走；换名失败就只剩 .bak，下次启动还能用
	if dir.rename(SAVE_TMP, SAVE_PATH) != Error.OK:
		return


# 读一份存档；读不出来（不存在 / 半截 JSON / 版本比我们新）一律回空字典。
# 版本比我们新时也回空 —— 让上面把它当「坏档」挪走，别用旧版逻辑覆盖新档。
static func _read_save(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var raw := f.get_as_text()
	f.close()
	# 先粗筛一遍：不是对象就别喂给 JSON 解析器（它会往控制台喷 ERROR）
	var trimmed := raw.strip_edges()
	if trimmed.is_empty() or not trimmed.begins_with("{"):
		return {}
	var parsed: Variant = JSON.parse_string(trimmed)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = parsed
	if int(d.get("v", 1)) > 1:
		return {}
	return d


static func load_now() -> void:
	if not persist:
		return
	var d := _read_save(SAVE_PATH)
	if d.is_empty():
		# 主档读不出来 —— 先看看有没有上次的备份（正常换名留下的）
		d = _read_save(SAVE_BAK)
		if d.is_empty():
			# 全新玩家：没有主档，什么也不用做
			if not FileAccess.file_exists(SAVE_PATH):
				return
			# 坏档：改名留证，然后照常开新档。之所以不「锁死写盘」，是因为
			# 锁死会让玩家整局都存不了进度，而留证 + 从 .bak 恢复已经保住了数据。
			var dir := DirAccess.open("user://")
			if dir != null:
				var stamp := Time.get_datetime_string_from_system().replace(":", "-")
				dir.rename(SAVE_PATH, SAVE_CORRUPT_PREFIX + stamp + ".json")
				push_warning("存档损坏，已改名留证：%s" % stamp)
			return
	# 逐字段校验类型 —— 存档损坏时宁可保留内存里的值，也别把银行冲成 0
	var bank_v: Variant = d.get("bank", bank)
	if typeof(bank_v) == TYPE_INT or typeof(bank_v) == TYPE_FLOAT:
		bank = maxi(0, int(bank_v))
	var best_v: Variant = d.get("best_score", best_score)
	if typeof(best_v) == TYPE_INT or typeof(best_v) == TYPE_FLOAT:
		best_score = maxi(0, int(best_v))
	var streak_v: Variant = d.get("streak", streak)
	if typeof(streak_v) == TYPE_INT or typeof(streak_v) == TYPE_FLOAT:
		streak = maxi(0, int(streak_v))
	collection = _cards_from(d.get("collection", []))
	active_deck = _cards_from(d.get("active_deck", []))
	pawn = _cards_from(d.get("pawn", []))
	var locked_v: Variant = d.get("pawn_locked", pawn_locked)
	if typeof(locked_v) == TYPE_BOOL:
		pawn_locked = locked_v
	var tips: Variant = d.get("seen_tips", {})
	seen_tips = tips if typeof(tips) == TYPE_DICTIONARY else {}
	var run_v: Variant = d.get("run", {})
	run = run_v if typeof(run_v) == TYPE_DICTIONARY else {}
	var dd_v: Variant = d.get("daily_date", "")
	if typeof(dd_v) == TYPE_STRING:
		daily_date = str(dd_v)
	var slots_v: Variant = d.get("deck_slots", [])
	deck_slots = slots_v if typeof(slots_v) == TYPE_ARRAY else []
	active_slot = clampi(int(d.get("active_slot", 0)), 0, DECK_SLOT_COUNT - 1)
	var st_v: Variant = d.get("stats", {})
	stats = _merge_stats(st_v if typeof(st_v) == TYPE_DICTIONARY else {})
	var ach_v: Variant = d.get("achievements", {})
	achievements = ach_v if typeof(ach_v) == TYPE_DICTIONARY else {}
	var eb_v: Variant = d.get("equipped_back", "")
	if typeof(eb_v) == TYPE_STRING:
		equipped_back = str(eb_v)
	var dh_v: Variant = d.get("daily_history", {})
	daily_history = dh_v if typeof(dh_v) == TYPE_DICTIONARY else {}
	ensure_deck_slots()
	if active_deck.size() > 0 and deck_slots[active_slot]["uids"].is_empty():
		sync_active_slot()
	GameData.raise_uid(int(d.get("uid", 0)))


# JSON 里是普通字典；uid 要原样保留（卡组和收藏靠它对应）
static func _cards_from(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for item in raw:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = item
		var card := GameData.make_card(
			str(d.get("id", "")), int(d.get("lv", 1)), str(d.get("affix", "")),
			int(d.get("foil", 0)), int(d.get("foil_seed", 0)))
		var uid := int(d.get("uid", 0))
		if uid > 0:
			card["uid"] = uid
			GameData.raise_uid(uid)
		out.append(card)
	return out


# ---------------- 当铺 ----------------
#
#  破产时带进来的牌组进当铺，不是删除。赎回价 = 卡价的 60%
#  （卡价本身就是「养成投入」的等价物，Lv3 的价就是 9 张的价）。
#  刚掉进去的牌「下一局起」才能赎 —— 否则破产就变成了免费换牌。
const PAWN_REDEEM_RATIO := 0.6

static var pawn: Array = []
static var pawn_locked := false


static func pawn_price(card) -> int:
	return maxi(1, int(round(float(GameData.card_price(card)) * PAWN_REDEEM_RATIO)))


# 破产：带进去的牌组进当铺，并从收藏里拿走
static func pawn_active_deck() -> void:
	var lost := {}
	for c in active_deck:
		lost[int(GameData.card_uid(c))] = true
		pawn.append(GameData.normalize(c))
	pawn_locked = true
	var kept: Array = []
	for c in collection:
		if not lost.has(int(GameData.card_uid(c))):
			kept.append(c)
	collection = kept
	active_deck = []
	shop_stock = []
	shop_ready = false
	save_now()


# 开新一局时解锁：上一局掉的牌可以赎了
static func unlock_pawn() -> void:
	pawn_locked = false


static func can_redeem(index: int) -> bool:
	if pawn_locked:
		return false
	if index < 0 or index >= pawn.size():
		return false
	return bank >= pawn_price(pawn[index])


static func redeem_from_pawn(index: int) -> bool:
	if not can_redeem(index):
		return false
	var card: Dictionary = pawn[index]
	bank -= pawn_price(card)
	collection.append(card)
	pawn.remove_at(index)
	save_now()
	return true


# ---------------- 合成 ----------------
#
#  规则：3 张「同名 + 同级」→ 1 张高一级，新卡没有词条。
#  卡组里的牌不参与合成（避免悄悄改动玩家配好的 9 张），
#  想合成就把它们先从卡组里移出来。

# 收藏总数够不够开合成
static func fusion_unlocked() -> bool:
	return collection.size() >= FUSE_MIN_COLLECTION


# 某张卡是否在卡组里（按 uid）
static func _in_deck(card) -> bool:
	return in_active_deck(card)


# 可参与合成的素材：同名同级、且不在卡组里
static func _fuse_materials(id: String, lv: int) -> Array:
	var out: Array = []
	for c in collection:
		if GameData.card_id(c) != id:
			continue
		if GameData.card_lv(c) != lv:
			continue
		if _in_deck(c):
			continue
		out.append(c)
	return out


# 所有「凑得齐 3 张」的合成组，按卡名排序
# 返回 [{id, lv, have, cards}]，lv 是素材等级，产物是 lv+1
static func fuse_groups() -> Array:
	if not fusion_unlocked():
		return []
	var buckets := {}
	for c in collection:
		if _in_deck(c):
			continue
		var id := GameData.card_id(c)
		var lv := GameData.card_lv(c)
		if lv >= MAX_CARD_LV:
			continue
		var key := "%s|%d" % [id, lv]
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(c)

	var out: Array = []
	for key in buckets:
		var cards: Array = buckets[key]
		if cards.size() < FUSE_COST:
			continue
		var parts := str(key).split("|")
		out.append({
			"id": parts[0],
			"lv": int(parts[1]),
			"have": cards.size(),
			"cards": cards,
		})
	out.sort_custom(func(a, b) -> bool:
		if a["lv"] != b["lv"]:
			return a["lv"] < b["lv"]
		return GameData.card_name(a["id"]) < GameData.card_name(b["id"])
	)
	return out


# 这一组里有几张带词条（会被吃掉，UI 要二次确认）
static func fuse_affix_count(id: String, lv: int) -> int:
	var n := 0
	for c in _fuse_materials(id, lv):
		if GameData.card_affix(c) != "":
			n += 1
	return n


# 真正合成。返回新卡；失败返回空字典。
static func fuse(id: String, lv: int) -> Dictionary:
	if not fusion_unlocked():
		return {}
	if lv < 1 or lv >= MAX_CARD_LV:
		return {}
	var mats := _fuse_materials(id, lv)
	if mats.size() < FUSE_COST:
		return {}

	# 先固定下要消耗的三张（uid），再从收藏里删
	var used := {}
	for i in FUSE_COST:
		used[int(GameData.card_uid(mats[i]))] = true

	var kept: Array = []
	for c in collection:
		if not used.has(int(GameData.card_uid(c))):
			kept.append(c)
	collection = kept

	# 产物：高一级，没有词条，全新 uid。三换一值得一次镭射判定。
	var fused := GameData.make_card(id, lv + 1, "")
	GameData.apply_foil(fused, "fuse")
	collection.append(fused)
	save_now()
	return fused


# ============================================================
#  预设卡组槽位（3 套）
# ============================================================
static func ensure_deck_slots() -> void:
	while deck_slots.size() < DECK_SLOT_COUNT:
		var idx := deck_slots.size() + 1
		deck_slots.append({"name": "卡组 %d" % idx, "uids": []})
	if deck_slots.size() > DECK_SLOT_COUNT:
		deck_slots = deck_slots.slice(0, DECK_SLOT_COUNT)
	active_slot = clampi(active_slot, 0, DECK_SLOT_COUNT - 1)


static func sync_active_slot() -> void:
	ensure_deck_slots()
	var uids: Array = []
	for c in active_deck:
		uids.append(GameData.card_uid(c))
	deck_slots[active_slot]["uids"] = uids


static func switch_deck_slot(index: int) -> bool:
	ensure_deck_slots()
	if index < 0 or index >= DECK_SLOT_COUNT:
		return false
	sync_active_slot()
	active_slot = index
	var uid_map := {}
	for c in collection:
		uid_map[GameData.card_uid(c)] = c
	var next_deck: Array = []
	for u in deck_slots[active_slot].get("uids", []):
		var uid := int(u)
		if uid_map.has(uid):
			next_deck.append(uid_map[uid])
	active_deck = next_deck
	sync_active_slot()
	save_now()
	return true


static func rename_deck_slot(index: int, title: String) -> void:
	ensure_deck_slots()
	if index < 0 or index >= DECK_SLOT_COUNT:
		return
	var clean := title.strip_edges()
	if clean.is_empty():
		return
	deck_slots[index]["name"] = clean.substr(0, 12)
	save_now()


# ============================================================
#  词条加工：重铸与转移
# ============================================================
static func _find_collection_index(uid: int) -> int:
	for i in collection.size():
		if GameData.card_uid(collection[i]) == uid:
			return i
	return -1


static func reforge_card_affix(uid: int, rng: RandomNumberGenerator = null) -> Dictionary:
	var idx := _find_collection_index(uid)
	if idx < 0:
		return {}
	var card: Dictionary = collection[idx]
	var cost := GameData.reforge_cost(card)
	if bank < cost:
		return {}
	var old_affix := GameData.card_affix(card)
	var new_affix := GameData.roll_affix_excluding(old_affix, rng)
	if new_affix.is_empty():
		return {}
	bank -= cost
	card["affix"] = new_affix
	# 如果该卡也在 active_deck 中，同步引用
	for i in active_deck.size():
		if GameData.card_uid(active_deck[i]) == uid:
			active_deck[i]["affix"] = new_affix
	save_now()
	return card


static func transfer_card_affix(from_uid: int, to_uid: int) -> bool:
	if from_uid == to_uid:
		return false
	var fi := _find_collection_index(from_uid)
	var ti := _find_collection_index(to_uid)
	if fi < 0 or ti < 0:
		return false
	var src: Dictionary = collection[fi]
	var dst: Dictionary = collection[ti]
	var aff := GameData.card_affix(src)
	if aff.is_empty():
		return false
	if bank < GameData.TRANSFER_AFFIX_COST:
		return false
	bank -= GameData.TRANSFER_AFFIX_COST
	src["affix"] = ""
	dst["affix"] = aff
	for i in active_deck.size():
		var u := GameData.card_uid(active_deck[i])
		if u == from_uid:
			active_deck[i]["affix"] = ""
		elif u == to_uid:
			active_deck[i]["affix"] = aff
	save_now()
	return true


# ============================================================
#  生涯战绩 / 成就 / 每日打卡
# ============================================================
static func default_stats() -> Dictionary:
	return {
		"runs_total": 0,
		"extracts": 0,
		"bankrupts": 0,
		"max_stage": 0,
		"total_gold_earned": 0,
		"max_mult": 1.0,
		"total_busts": 0,
		"total_cards_played": 0,
		"enemy_kills": {},
		"card_plays": {},
	}


static func _merge_stats(raw: Dictionary) -> Dictionary:
	var out := default_stats()
	for k in out:
		if not raw.has(k):
			continue
		var v: Variant = raw[k]
		if typeof(out[k]) == TYPE_DICTIONARY:
			if typeof(v) == TYPE_DICTIONARY:
				out[k] = v.duplicate(true)
		elif typeof(out[k]) == TYPE_FLOAT:
			if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
				out[k] = float(v)
		else:
			if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
				out[k] = int(v)
	return out


static func _ensure_stats() -> void:
	if stats.is_empty():
		stats = default_stats()


static func record_fight_win(opp_id: String, mult: float) -> void:
	_ensure_stats()
	if opp_id != "":
		var kills: Dictionary = stats["enemy_kills"]
		kills[opp_id] = int(kills.get(opp_id, 0)) + 1
	if mult > float(stats["max_mult"]):
		stats["max_mult"] = mult
	evaluate_achievements()
	save_now()


static func record_bust() -> void:
	_ensure_stats()
	stats["total_busts"] = int(stats["total_busts"]) + 1


static func record_card_play(cid: String) -> void:
	_ensure_stats()
	stats["total_cards_played"] = int(stats["total_cards_played"]) + 1
	if cid != "":
		var plays: Dictionary = stats["card_plays"]
		plays[cid] = int(plays.get(cid, 0)) + 1


static func record_run_end(extracted: bool, stage_idx: int, carried_gold: int) -> Array:
	_ensure_stats()
	stats["runs_total"] = int(stats["runs_total"]) + 1
	if extracted:
		stats["extracts"] = int(stats["extracts"]) + 1
		stats["total_gold_earned"] = int(stats["total_gold_earned"]) + maxi(0, carried_gold)
		if stage_idx + 1 > int(stats["max_stage"]):
			stats["max_stage"] = stage_idx + 1
	else:
		stats["bankrupts"] = int(stats["bankrupts"]) + 1
		if stage_idx > int(stats["max_stage"]):
			stats["max_stage"] = stage_idx
	var unlocked := evaluate_achievements()
	save_now()
	return unlocked


static func record_daily(date: String, won: bool, stage_idx: int, gold: int) -> void:
	if date == "":
		return
	var prev: Dictionary = daily_history.get(date, {})
	var best_won := bool(prev.get("won", false)) or won
	var best_stage := maxi(int(prev.get("stage", 0)), stage_idx + (1 if won else 0))
	var best_gold := maxi(int(prev.get("gold", 0)), gold)
	daily_history[date] = {"won": best_won, "stage": best_stage, "gold": best_gold}
	evaluate_achievements()
	save_now()


static func _total_enemy_kills() -> int:
	_ensure_stats()
	var n := 0
	for k in stats["enemy_kills"]:
		n += int(stats["enemy_kills"][k])
	return n


static func _daily_win_count() -> int:
	var n := 0
	for d in daily_history:
		if bool(daily_history[d].get("won", false)):
			n += 1
	return n


static func evaluate_achievements() -> Array:
	_ensure_stats()
	var newly: Array = []
	var conds := {
		"first_extract": int(stats["extracts"]) >= 1,
		"streak_3": streak >= 3,
		"streak_5": streak >= 5,
		"deep_3": int(stats["max_stage"]) >= 3,
		"deep_5": int(stats["max_stage"]) >= 5,
		"mult_20": float(stats["max_mult"]) >= 20.0,
		"rich_5000": bank >= 5000,
		"daily_3": _daily_win_count() >= 3,
		"boss_10": _total_enemy_kills() >= 10,
	}
	for a in GameData.ACHIEVEMENTS:
		var aid := str(a["id"])
		if achievements.has(aid):
			continue
		if bool(conds.get(aid, false)):
			achievements[aid] = true
			newly.append(a)
	return newly


static func unlocked_backs() -> Array:
	var out: Array = [""]
	for a in GameData.ACHIEVEMENTS:
		var aid := str(a["id"])
		var back := str(a.get("reward_back", ""))
		if back != "" and achievements.has(aid):
			out.append(back)
	return out


static func equip_back(back_id: String) -> bool:
	if not (back_id in unlocked_backs()):
		return false
	equipped_back = back_id
	save_now()
	return true

