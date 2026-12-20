extends RefCounted

# ============================================================
#  设置：只存「玩起来顺不顺手」，不碰银行 / 收藏 / 卡组。
#
#  这目前是**唯一**会写进磁盘的东西（user://settings.cfg）。
#  它和以后的大存档（银行 / 收藏）互不影响 —— 那边要做的时候另开一份文件即可。
# ============================================================

const GameData = preload("res://scripts/game_data.gd")

# 用 var 而不是 const：测试把它指到临时文件，绝不碰玩家真实的设置
static var PATH := "user://settings.cfg"

# 演出速度：乘在「重复性演出」上（骰子 / 飞卡 / 飘字 / 落位 / 爆牌暂停）。
# 一次性演出（收手结算 / 撤离点 / 破产）不吃这个系数 —— 那是节奏点，加速就没意义了。
const SPEEDS := {"slow": 1.45, "normal": 1.0, "fast": 0.62}

# 手柄图标风格与确认/取消布局。auto = 按设备 VID/PID 与名称自动识别；
# 识别不准或有个人习惯（如 PS 日版 ○ 确认）时可独立覆写。
const PAD_GLYPHS := ["auto", "xbox", "ps", "nintendo"]
const PAD_GLYPH_NAMES := {"auto": "自动识别", "xbox": "Xbox", "ps": "PlayStation", "nintendo": "Switch"}
const PAD_LAYOUTS := ["auto", "standard", "nintendo"]
const PAD_LAYOUT_NAMES := {"auto": "自动识别", "standard": "下键确认 (A/×)", "nintendo": "右键确认 (B/○)"}

# 卡组页「收藏」的排序方式（2026-12-05）。等级是玩家最常找的那一维，做默认。
const DECK_SORTS := ["level", "value", "tier", "archetype", "name"]
const DECK_SORT_NAMES := {
	"level": "等级",
	"value": "价值",
	"tier": "档位",
	"archetype": "总类",
	"name": "名称",
}
const SPEED_NAMES := {"slow": "慢", "normal": "正常", "fast": "快"}

const DICE_MODES := ["always", "risky", "off"]
const DICE_NAMES := {"always": "每次都掷", "risky": "只押 2/3 时", "off": "不播动画"}

# 设计基准：界面按这个尺寸画，然后等比缩放到窗口。
# 1080p 基准 = 同样的窗口下界面画得更小、一屏看得更多（4K 屏上字不会大到发慌）。
const BASE_SIZES := {"auto": Vector2i.ZERO, "hd": Vector2i(1280, 720), "fhd": Vector2i(1920, 1080)}
const BASE_NAMES := {"auto": "自动", "hd": "1280×720", "fhd": "1920×1080"}

# 窗口尺寸预设：只决定窗口有多大（像素），界面本身是矢量的，开大只会更清晰。
# "auto" = 不碰窗口，玩家拖多大就是多大。
# 注意它和 BASE_SIZES 是两件事：那个是「界面按多大画」，这个是「窗口多大」。
const WINDOW_SIZES := {
	"auto": Vector2i.ZERO,
	"hd": Vector2i(1280, 720),
	"hd900": Vector2i(1600, 900),
	"fhd": Vector2i(1920, 1080),
	"qhd": Vector2i(2560, 1440),
}
const WINDOW_SIZE_NAMES := {
	"auto": "跟随窗口",
	"hd": "1280 × 720",
	"hd900": "1600 × 900",
	"fhd": "1920 × 1080",
	"qhd": "2560 × 1440",
}

# 界面缩放：引擎已经会按窗口分辨率等比铺满（16:9 基准），这里只叠个人偏好。
const UI_SCALES := {"small": 0.85, "normal": 1.0, "large": 1.2}
const UI_NAMES := {"small": "小", "normal": "正常", "large": "大"}

const LOG_MODES := ["all", "brief"]
const LOG_NAMES := {"all": "全部", "brief": "只显示关键"}

# 精简日志保留哪些行（按关键字）
const LOG_KEYWORDS := ["爆", "撤离", "破产", "天赋", "腐蚀", "降级", "Boss"]

static var deck_sort := "level"
static var pad_glyph := "auto"
static var pad_layout := "auto"
static var pad_vibration := true
# 自定义确认键（-1 = 跟随布局）。有些手柄的 A 键在特定驱动下根本不产生
# 手柄事件（自检里 B/X/Y/十字键全有、唯独 button 0 没有），那种手柄按什么
# 都没法确认。这里存玩家实测有反应的那个键，绑到 ui_accept 上。
static var pad_accept_button := -1
static var speed := "slow"
static var dice := "always"
static var log_detail := "all"
static var rate_icons := false
static var fullscreen := true
static var window_size := "auto"
static var hover_preview := true
static var bust_pause := 1.0
static var ui_scale := "normal"
static var ui_base := "auto"

# 卡面镭射：2D 加色层（学 Balatro），不是 3D。值直接是 shader 的 strength。
# 正式版统一「开 = 平滑箔面」（强度/密度/流速由 FoilStyles 全局参数管）。
# 强度是直接乘在加色层上的，0.8 会把深绿底冲到中灰（卡面平均亮度 50→92，
# 整张卡糊成一片雾）。Balatro 的箔面本来就只有一两成强度 —— 早先的
# 0.14/0.26/0.44 三档也是这个量级，改成二值开关时手滑写成了 0.8。
const UiTheme = preload("res://scripts/ui_theme.gd")

const THEME_MODES := ["salon", "astrolabe", "ukiyo", "genshin"]
const THEME_NAMES := {"salon": "黑金沙龙", "astrolabe": "哥特星盘", "ukiyo": "和风花札", "genshin": "七圣提瓦特"}
static var theme := "salon"

const FOIL_MODES := {"off": 0.0, "on": 0.30}
const FOIL_NAMES := {"off": "关", "on": "开"}
const FOIL_ORDER := ["off", "on"]
static var foil := "off"
static var sfx := true
static var sfx_volume := 0.55
# 背景音乐默认比音效轻：BGM 是底噪，音效是反馈，不能反客为主
static var music := true
static var music_volume := 0.4
static var default_mode := GameData.MODE_ROOKIE

# 上一次在战斗里选的押注档位。卡店 / 卡组页的卡面按它显示真数字，
# 这样玩家在店里看到的「+12 倍率」和他下一局真会打出来的值一致。
# 只活在这一次运行里，不落盘、也不在设置面板上 —— 它是一次操作的结果，不是偏好。
static var last_bet := 1

const CONFIG_VERSION := 2
static var _loaded := false
# apply_display 的重入锁（见 apply_display 里的说明）
static var _applying := false
# 测试/截图时不碰玩家的真实设置文件（和 Profile 的 _persist_locked 同一个思路）
static var _disk_locked := false


static func lock_disk() -> void:
	_disk_locked = true


# ------------------------------------------------------------
#  读写
# ------------------------------------------------------------
static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	# 截图 / 自动化跑（-- shotxxx）不**写**玩家的真实设置，和 Profile 的截图守卫一致。
	# 但必须**读**：否则截出来的图全是默认值，「玩家现在看到什么」根本没被验证到
	# （曾经因为这里直接 return，-- shotinfo 一直打印 window_size=auto / ui_scale=normal，
	# 我把「改盘上的配置截图不变」误判成了「设置没生效」）。
	for a in OS.get_cmdline_user_args():
		if str(a) == "shotastrolabe":
			_disk_locked = true
			theme = "astrolabe"
			apply_theme()
			return
		if str(a) == "shotukiyo":
			_disk_locked = true
			theme = "ukiyo"
			apply_theme()
			return
		if str(a).begins_with("shot"):
			_disk_locked = true
			load_from_disk(true)
			return
	load_from_disk()


# force = true 时无视 _disk_locked（截图模式要用它读真实配置，但依然不许写回去）
static func load_from_disk(force := false) -> void:
	if _disk_locked and not force:
		return
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	deck_sort = _pick(str(cfg.get_value("feel", "deck_sort", deck_sort)),
		DECK_SORTS, deck_sort)
	pad_glyph = _pick(str(cfg.get_value("feel", "pad_glyph", pad_glyph)),
		PAD_GLYPHS, pad_glyph)
	pad_layout = _pick(str(cfg.get_value("feel", "pad_layout", pad_layout)),
		PAD_LAYOUTS, pad_layout)
	pad_vibration = bool(cfg.get_value("feel", "pad_vibration", pad_vibration))
	pad_accept_button = clampi(int(cfg.get_value("feel", "pad_accept_button",
		pad_accept_button)), -1, 20)
	speed = _pick(str(cfg.get_value("feel", "speed", speed)), SPEEDS.keys(), speed)
	dice = _pick(str(cfg.get_value("feel", "dice", dice)), DICE_MODES, dice)
	log_detail = _pick(str(cfg.get_value("feel", "log", log_detail)), LOG_MODES, log_detail)
	rate_icons = bool(cfg.get_value("feel", "rate_icons", rate_icons))
	hover_preview = bool(cfg.get_value("feel", "hover_preview", hover_preview))
	bust_pause = clampf(float(cfg.get_value("feel", "bust_pause", bust_pause)), 0.2, 1.5)
	fullscreen = bool(cfg.get_value("video", "fullscreen", fullscreen))
	window_size = _pick(str(cfg.get_value("video", "window_size", window_size)),
		WINDOW_SIZES.keys(), window_size)
	ui_scale = _pick(str(cfg.get_value("video", "ui_scale", ui_scale)), UI_SCALES.keys(), ui_scale)
	ui_base = _pick(str(cfg.get_value("video", "ui_base", ui_base)), BASE_SIZES.keys(), ui_base)
	# 迁移旧版默认发糊配置（旧版默认 large + fhd，导致窗口模式下发糊和 UI 重叠）
	if int(cfg.get_value("video", "cfg_version", 1)) < CONFIG_VERSION:
		ui_scale = "normal"
		ui_base = "auto"
		if not _disk_locked:
			cfg.set_value("video", "ui_scale", ui_scale)
			cfg.set_value("video", "ui_base", ui_base)
			cfg.set_value("video", "cfg_version", CONFIG_VERSION)
			cfg.save(PATH)
	foil = _pick(str(cfg.get_value("video", "foil", foil)), FOIL_MODES.keys(), foil)
	theme = _pick(str(cfg.get_value("video", "theme", theme)), THEME_MODES, theme)
	apply_theme()
	sfx = bool(cfg.get_value("audio", "sfx", sfx))
	sfx_volume = clampf(float(cfg.get_value("audio", "volume", sfx_volume)), 0.0, 1.0)
	music = bool(cfg.get_value("audio", "music", music))
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", music_volume)), 0.0, 1.0)
	default_mode = _pick(str(cfg.get_value("run", "default_mode", default_mode)),
		GameData.MODES.keys(), default_mode)


static func save_to_disk() -> void:
	if _disk_locked:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("feel", "deck_sort", deck_sort)
	cfg.set_value("feel", "pad_glyph", pad_glyph)
	cfg.set_value("feel", "pad_layout", pad_layout)
	cfg.set_value("feel", "pad_vibration", pad_vibration)
	cfg.set_value("feel", "pad_accept_button", pad_accept_button)
	cfg.set_value("feel", "speed", speed)
	cfg.set_value("feel", "dice", dice)
	cfg.set_value("feel", "log", log_detail)
	cfg.set_value("feel", "rate_icons", rate_icons)
	cfg.set_value("feel", "hover_preview", hover_preview)
	cfg.set_value("feel", "bust_pause", bust_pause)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "window_size", window_size)
	cfg.set_value("video", "ui_scale", ui_scale)
	cfg.set_value("video", "ui_base", ui_base)
	cfg.set_value("video", "cfg_version", CONFIG_VERSION)
	cfg.set_value("video", "foil", foil)
	cfg.set_value("video", "theme", theme)
	cfg.set_value("audio", "sfx", sfx)
	cfg.set_value("audio", "volume", sfx_volume)
	cfg.set_value("audio", "music", music)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("run", "default_mode", default_mode)
	cfg.save(PATH)


# 卡面镭射强度（0 = 关）。CardView.make_card() 每次建卡时读一次。
static func foil_amount() -> float:
	if OS.has_feature("switch") or OS.has_feature("mobile") or OS.has_feature("android") or OS.get_name().to_lower() == "switch" or ("--switch" in OS.get_cmdline_user_args()):
		return 0.0
	return float(FOIL_MODES.get(foil, 0.0))


# 「恢复默认」回到的是**当前作者机的口味**（2026-11-30 定版）：
# slow 演出 / 全屏 / 大界面 / 1080p 基准 / 音量 0.55+0.4 / 新手场。
# 这些值和上面的 static var 必须一致，否则「第一次开」和「点恢复默认」会得到两套东西。
static func reset_to_defaults() -> void:
	speed = "slow"
	dice = "always"
	log_detail = "all"
	rate_icons = false
	hover_preview = true
	bust_pause = 1.0
	fullscreen = true
	window_size = "auto"
	ui_scale = "normal"
	ui_base = "auto"
	# 键要落在 FOIL_MODES 里（只有 "off"/"on"）；曾经写成 "mid"，
	# 靠 foil_amount() 的默认值兜出 0.40，重启又被校验回落成 "on" —— 表里不存在的键不要设。
	foil = "off"
	theme = "salon"
	apply_theme()
	sfx = true
	sfx_volume = 0.55
	music = true
	music_volume = 0.4
	default_mode = GameData.MODE_ROOKIE
	save_to_disk()


# ------------------------------------------------------------
#  取值
# ------------------------------------------------------------

# 重复性演出的时长（秒）。所有「会反复播」的计时都该走这里。
static func t(base: float) -> float:
	return maxf(0.0, base * speed_mult())


static func speed_mult() -> float:
	return float(SPEEDS.get(speed, 1.0))


static func dice_enabled(bet: int) -> bool:
	if dice == "off":
		return false
	if dice == "risky":
		return bet >= 2
	return true


static func log_allows(text: String) -> bool:
	if log_detail == "all":
		return true
	for k in LOG_KEYWORDS:
		if str(k) in text:
			return true
	return false


static func ui_factor() -> float:
	return float(UI_SCALES.get(ui_scale, 1.0))


# 窗口 ≥ 1920×1080 时自动切到 1080p 基准（1080p 点对点 1:1、4K 整数 2x，杜绝 1.5x 非整数发糊）
static func base_for(w: int, h: int) -> Vector2i:
	if ui_base == "hd":
		return BASE_SIZES["hd"]
	if ui_base == "fhd":
		return BASE_SIZES["fhd"]
	var fhd := w >= 1920 and h >= 1080
	return BASE_SIZES["fhd"] if fhd else BASE_SIZES["hd"]


static func base_size() -> Vector2i:
	var win := DisplayServer.window_get_size()
	if win.x <= 0 or win.y <= 0:
		win = Vector2i(1280, 720)
	return base_for(win.x, win.y)


static func apply_display(force_window_preset := false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	# 互斥：window_set_mode 会触发 root.size_changed，而 main/menu 把 size_changed
	# 连到了 apply_display —— 不挡住就是「切模式 → resize → 再切模式」的死循环
	# （现场表现：画面没了、进程还在跑、满屏 "Index p_screen = 0 is out of bounds"）。
	if _applying:
		return
	_applying = true
	var cur_mode := DisplayServer.window_get_mode() if DisplayServer.get_screen_count() > 0 else DisplayServer.WINDOW_MODE_WINDOWED
	if fullscreen:
		if DisplayServer.get_screen_count() > 0 and cur_mode != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		# 保留 WINDOW_MODE_MAXIMIZED：进游戏/返回主页/调缩放时，绝不把玩家最大化的窗口缩回小窗口；
		# 只有从全屏退出，或玩家主动点了固定窗口尺寸预设时，才切回 WINDOW_MODE_WINDOWED。
		var is_maximized := cur_mode == DisplayServer.WINDOW_MODE_MAXIMIZED
		var want_unmaximize := force_window_preset and window_size != "auto"
		if DisplayServer.get_screen_count() > 0 and (cur_mode == DisplayServer.WINDOW_MODE_FULLSCREEN or (is_maximized and want_unmaximize)):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			cur_mode = DisplayServer.WINDOW_MODE_WINDOWED
	# 窗口尺寸预设：仅在非全屏且非最大化（或主动点预设）时调整窗口尺寸
	var fixed := Vector2i.ZERO
	if not fullscreen and window_size != "auto" and cur_mode != DisplayServer.WINDOW_MODE_MAXIMIZED:
		fixed = WINDOW_SIZES.get(window_size, Vector2i.ZERO)
		if fixed != Vector2i.ZERO and DisplayServer.window_get_size() != fixed:
			fixed = _place_window(fixed)
	# 传进去，否则这里读到的还是设尺寸之前的旧值，基准会算错一档
	apply_scale(fixed)
	_applying = false


# 把窗口摆到屏幕中心，返回实际用上的尺寸。
# 必须先夹住再居中：1080p 屏上选 1080 高，扣掉任务栏和标题栏就不够了，
# 直接用原尺寸居中的话 y 会算成负数，标题栏被推出屏幕外面（实测 win_pos=(0,-29)）。
static func _place_window(size: Vector2i) -> Vector2i:
	if DisplayServer.get_screen_count() <= 0:
		return size
	var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var sz := Vector2i(mini(size.x, usable.size.x), mini(size.y, usable.size.y))
	DisplayServer.window_set_size(sz)
	DisplayServer.window_set_position(usable.position + (usable.size - sz) / 2)
	return sz


# 只改缩放，不碰窗口模式。resize 时调这个（切模式绝不能挂在 resize 上）。
static func apply_scale(known := Vector2i.ZERO) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var tree := Engine.get_main_loop()
	if tree is SceneTree:
		var win: Window = (tree as SceneTree).root
		if win != null:
			var factor := ui_factor()
			var base: Vector2i
			if ui_base == "auto":
				# 自动模式：优先使用窗口实际物理像素（1:1 原生点对点，零模糊），
				# 仅当窗口过小时才维持最小 720p 高度防 UI 重叠。
				var phys := known if known != Vector2i.ZERO else win.size
				if phys.x >= 1280 and phys.y >= 720:
					base = phys
				else:
					base = base_for(phys.x, phys.y)
			else:
				base = base_size() if known == Vector2i.ZERO else base_for(known.x, known.y)
			win.content_scale_size = base
			# 防 UI 重叠硬守卫：有效逻辑高度不得低于 720px
			var max_safe_factor := maxf(0.5, float(base.y) / 720.0)
			win.content_scale_factor = minf(factor, max_safe_factor)


static func apply_theme() -> void:
	UiTheme.set_theme(theme)
	if DisplayServer.get_name() != "headless":
		RenderingServer.set_default_clear_color(UiTheme.c("clear_color", Color(0.024, 0.055, 0.043, 1.0)))


static func _pick(value: String, keys: Array, fallback: String) -> String:
	return value if keys.has(value) else fallback
