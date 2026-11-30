extends RefCounted

# 每张卡的镭射样式（按卡 id 指定，存 user://foil_styles.cfg）
#
# 为什么要按"卡 id"而不是 uid：同一张「压注」不管哪一份实例、合成过几次，
# 在玩家眼里都是同一张卡，给它的镭射效果就该一样。uid 只用来错开色相。

const PATH := "user://foil_styles.cfg"

# 样式表：和 shaders/card_foil_2d.gdshader 的 style 分支一一对应
const STYLES := [
	"平滑箔面", "棱镜条带", "光谱扫", "雨幕", "星屑", "星云", "雨滴涟漪", "猫眼",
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


static func style_names() -> Array:
	return STYLES


static func style_for(card_id: String) -> int:
	ensure_loaded()
	return int(_map.get(card_id, 0))


static func has_style(card_id: String) -> bool:
	ensure_loaded()
	return _map.has(card_id)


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


static func styled_count() -> int:
	ensure_loaded()
	return _map.size()


static func param(key: String, fallback: float) -> float:
	ensure_loaded()
	return float(_params.get(key, fallback))


static func set_param(key: String, value: float) -> void:
	ensure_loaded()
	_params[key] = value
	save_now()


static func params_snapshot() -> Dictionary:
	ensure_loaded()
	return _params.duplicate()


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


static func save_now() -> void:
	if _disk_locked:
		return
	var cfg := ConfigFile.new()
	for key in _map.keys():
		cfg.set_value("style", key, int(_map[key]))
	for key in _params.keys():
		cfg.set_value("params", key, float(_params[key]))
	cfg.save(PATH)
