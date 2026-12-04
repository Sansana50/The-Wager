extends RefCounted

# 每张卡的镭射样式（按卡 id 指定，存 user://foil_styles.cfg）
#
# 为什么要按"卡 id"而不是 uid：同一张「压注」不管哪一份实例、合成过几次，
# 在玩家眼里都是同一张卡，给它的镭射效果就该一样。uid 只用来错开色相。

const PATH := "user://foil_styles.cfg"

# 样式表：和 shaders/card_foil_2d.gdshader 的 style 分支一一对应
const STYLES := [
	"平滑箔面", "棱镜条带", "光谱扫", "雨幕", "星屑", "碎冰镭射", "雨滴涟漪", "猫眼",
	"赛博扫描", "熔岩裂缝", "彩虹箔带", "金箔", "光变油墨", "镭射格", "附魔光效",
]

static var _map: Dictionary = {}        # card_id -> int style
static var _params: Dictionary = {      # 全局参数（所有卡共用）
	# 0.30 = 实测的「看得见箔面、又不吃对比度」上限。
	# 加色层是直接乘上去的：0.8 会把卡面平均亮度从 48.7 抬到 90.6（+86%），
	# 深绿底冲成中灰、字与底的层次被打散 —— 玩家看到的「糊」就是它。
	# 0.30 只抬到 64.4（+32%），轮廓和文字仍然压得住。
	"strength": 0.30,
	"band_freq": 1.0,                   # 光带密度低（值越大光带越密）
	"band_speed": 0.18,                 # 流动速度中下
}
static var _loaded := false
static var _disk_locked := false


static func lock_disk() -> void:
	_disk_locked = true


static func style_for(card_id: String) -> int:
	ensure_loaded()
	return int(_map.get(card_id, 0))


static func set_style(card_id: String, style: int) -> void:
	ensure_loaded()
	var s := clampi(style, 0, STYLES.size() - 1)
	if _map.get(card_id, -1) == s:
		return
	_map[card_id] = s
	save_now()


static func clear_style(card_id: String) -> void:
	ensure_loaded()
	if not _map.has(card_id):
		return
	_map.erase(card_id)
	save_now()


static func param(key: String, fallback: float) -> float:
	ensure_loaded()
	return float(_params.get(key, fallback))


# ============================================================
#  掉落镭射（2026-12-04）
# ============================================================
#  上面那套 _map 是「工坊给这一类卡设的默认外观」（card_id → style）。
#  这里管的是另一件事：**收获到的这一份卡自己**有没有镭射、哪一款、什么参数。
#  存在卡字典的 foil / foil_seed 上，跟着卡实例走（合成、进当铺、进收藏都不丢）。
#  彩蛋卡（底牌）不走这里 —— 它固定熔岩裂缝 + 固定参数，是唯一的那张。

# 掉率按「收获来源」分档。不给每张卡都 roll：三次之后就麻木了，
# 闪卡的意义在于「不是每次都闪」。
const DROP_RATES := {
	"loot": 0.12,     # 阶段战利品三选一
	"boss": 0.35,     # 大 Boss 战利品
	"fuse": 0.15,     # 合成产物
	"shop": 0.05,     # 卡店购买（有钱就能刷，必须压低）
	"daily": 1.0,     # 每日挑战首胜保底
}

# 样式池。熔岩裂缝(9) 是彩蛋专属，不进池。
const POOL_COMMON := [0, 1, 2, 3, 4, 6, 8, 10, 13]
const POOL_RARE := [11, 12, 14]      # 金箔 / 光变油墨 / 附魔光效
const RARE_WEIGHT := 0.20            # 稀有档占 20%
const EGG_STYLE := 9                 # 熔岩裂缝：彩蛋卡专用


static func roll(kind: String) -> Dictionary:
	var rate := float(DROP_RATES.get(kind, 0.0))
	var r := RandomNumberGenerator.new()
	r.randomize()
	if r.randf() >= rate:
		return {"foil": 0, "foil_seed": 0}
	var pool: Array = POOL_RARE if r.randf() < RARE_WEIGHT else POOL_COMMON
	return {
		"foil": int(pool[r.randi_range(0, pool.size() - 1)]),
		"foil_seed": r.randi_range(1, 1073741823),
	}


# 不同样式对「强度」的响应差很多，实测（截图对比）：
#   金箔 / 光变油墨是整片着色，0.30 就把深绿底冲成米色、文字对比度掉光；
#   星屑 / 雨幕是点状线状，同样 0.30 在深色底上几乎看不见。
# 所以按样式乘一个校准系数，让 15 款在「看得见但不糊」这个窗口里看起来一样重。
const STYLE_GAIN := {
	0: 1.00,   # 平滑箔面
	1: 1.00,   # 棱镜条带
	2: 1.00,   # 光谱扫
	3: 1.30,   # 雨幕
	4: 1.30,   # 星屑 —— 闪烁型（pow(sin,6)），静态截图多半正好抓在暗的那一瞬
	5: 1.00,   # 碎冰镭射
	6: 1.10,   # 雨滴涟漪
	7: 1.00,   # 猫眼
	8: 1.00,   # 赛博扫描
	9: 1.00,   # 熔岩裂缝
	10: 1.00,  # 彩虹箔带
	11: 0.55,  # 金箔 —— 整片着色，压到一半
	12: 0.60,  # 光变油墨
	13: 1.00,  # 镭射格
	14: 1.20,  # 附魔光效
}


# 强度上限也按样式分：整片着色的（金箔/光变油墨）0.22 就开始吃掉字底对比，
# 而点状线状的（星屑/雨幕）加到 0.5 也只是一层微光，不会糊。
const STYLE_CAP := {
	11: 0.22,  # 金箔
	12: 0.24,  # 光变油墨
}
const DEFAULT_CAP := 0.55


# 从一个种子派生这一份卡自己的镭射参数 —— 同一款样式在两张卡上也不一样。
# 强度上限比全局（0.30）还保守：加色层会把卡面平均亮度整体抬起来，
# 超过这个值深绿底会冲成中灰、文字和底分不开（工坊里 0.30 的来历见 _params 注释）。
static func derive(seed: int, style: int = -1) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var gain := float(STYLE_GAIN.get(style, 1.0))
	var cap := float(STYLE_CAP.get(style, DEFAULT_CAP))
	return {
		"freq": lerpf(0.55, 2.20, r.randf()),
		"speed": lerpf(0.06, 0.42, r.randf()),
		"strength": clampf(lerpf(0.20, 0.32, r.randf()) * gain, 0.12, cap),
	}


static func set_param(key: String, value: float) -> void:
	ensure_loaded()
	_params[key] = value
	save_now()


static func reset_all() -> void:
	_map.clear()
	_params = {"strength": 0.30, "band_freq": 1.0, "band_speed": 0.18}
	save_now()


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	load_now()


static func load_now() -> void:
	_map.clear()
	if _disk_locked:
		return
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	if not cfg.has_section("style"):
		return
	for key in cfg.get_section_keys("style"):
		var v: Variant = cfg.get_value("style", key)
		if typeof(v) == TYPE_INT and int(v) >= 0 and int(v) < STYLES.size():
			_map[key] = int(v)
	if cfg.has_section("params"):
		for key in cfg.get_section_keys("params"):
			var v2: Variant = cfg.get_value("params", key)
			if typeof(v2) == TYPE_FLOAT or typeof(v2) == TYPE_INT:
				_params[key] = float(v2)
	# 迁移：老版本的默认强度写死 0.8，盘上存着的就是它。超过 0.5 的一律
	# 当成那个错误默认值压回来；玩家自己在工坊里调过的低值（<0.5）原样保留。
	if float(_params.get("strength", 0.30)) > 0.5:
		_params["strength"] = 0.30
	# band_freq / band_speed 以前没有钳制，工坊滑到过 6.0 / 0.6 —— 光带密到 6 倍时
	# 平滑箔面会被糊成一层均匀淡色，看上去就是「普通卡没有特效」。
	# 钳回和 derive() 同一区间：超出这个范围的效果没有意义，只会吃掉对比度。
	_params["band_freq"] = clampf(float(_params.get("band_freq", 1.0)), 0.4, 2.4)
	_params["band_speed"] = clampf(float(_params.get("band_speed", 0.18)), 0.05, 0.50)


static func save_now() -> void:
	if _disk_locked:
		return
	var cfg := ConfigFile.new()
	for key in _map.keys():
		cfg.set_value("style", key, int(_map[key]))
	for key in _params.keys():
		cfg.set_value("params", key, float(_params[key]))
	cfg.save(PATH)
