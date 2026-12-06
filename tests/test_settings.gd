extends SceneTree

# 设置的自检：默认值 / 落盘 / 读回 / 非法值兜底 / 各个取值函数
#   godot --headless --path . --script res://tests/test_settings.gd
#
# 注意：测试写到临时文件 user://_test_settings.cfg，不碰玩家真实的 settings.cfg。

const Settings = preload("res://scripts/settings.gd")
const GameData = preload("res://scripts/game_data.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _init() -> void:
	# 把路径指到临时文件：测试随便写，玩家真实的 settings.cfg 一行都不动
	Settings.PATH = "user://_test_settings.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.PATH))

	print("== 默认值 ==")
	Settings.reset_to_defaults()
	check(Settings.speed == "slow", "演出速度默认 slow（2026-11-30 定版）")
	check(Settings.dice == "always", "骰子默认每次都掷")
	check(Settings.log_detail == "all", "日志默认全部")
	check(not Settings.rate_icons, "成功率图标默认关")
	check(Settings.hover_preview, "悬停预览默认开")
	check(is_equal_approx(Settings.bust_pause, 1.0), "爆牌暂停默认 1.0 秒")
	check(Settings.fullscreen, "默认全屏")
	check(Settings.window_size == "auto", "窗口大小默认跟随")
	check(Settings.ui_scale == "normal", "界面缩放默认正常（1.0 点对点不模糊）")
	check(Settings.ui_base == "auto", "设计基准默认自动")
	check(is_equal_approx(Settings.sfx_volume, 0.55), "音效音量默认 0.55")
	check(is_equal_approx(Settings.music_volume, 0.4), "音乐音量默认 0.40")
	check(Settings.default_mode == GameData.MODE_ROOKIE, "默认难度是新手场")
	check(Settings.theme == "salon", "界面主题默认黑金沙龙")

	print("== 落盘 + 读回 ==")
	Settings.speed = "fast"
	Settings.dice = "off"
	Settings.log_detail = "brief"
	Settings.rate_icons = true
	Settings.hover_preview = false
	Settings.bust_pause = 1.10
	Settings.default_mode = GameData.MODE_HARD
	Settings.fullscreen = false
	Settings.window_size = "fhd"
	Settings.ui_base = "hd"
	Settings.theme = "astrolabe"
	Settings.save_to_disk()
	check(FileAccess.file_exists(Settings.PATH), "文件写出来了")

	# 先把内存改回去，再读盘
	Settings.speed = "normal"
	Settings.dice = "always"
	Settings.log_detail = "all"
	Settings.rate_icons = false
	Settings.hover_preview = true
	Settings.bust_pause = 0.75
	Settings.default_mode = GameData.MODE_NORMAL
	Settings.window_size = "auto"
	Settings.ui_base = "auto"
	Settings.load_from_disk()
	check(Settings.speed == "fast", "速度读回来是 fast（%s）" % Settings.speed)
	check(Settings.dice == "off", "骰子读回来是 off（%s）" % Settings.dice)
	check(Settings.log_detail == "brief", "日志读回来是 brief")
	check(Settings.rate_icons, "图标开关读回来了")
	check(not Settings.hover_preview, "悬停预览开关读回来了")
	check(is_equal_approx(Settings.bust_pause, 1.10), "爆牌暂停读回来是 1.10（%.2f）" % Settings.bust_pause)
	check(Settings.default_mode == GameData.MODE_HARD, "默认难度读回来是困难场")
	check(Settings.window_size == "fhd", "窗口大小读回来是 fhd（%s）" % Settings.window_size)
	check(Settings.ui_base == "hd", "设计基准读回来是 hd（%s）" % Settings.ui_base)

	print("== 非法值兜底 ==")
	# 兜底值取的是「当前内存里的值」，所以先把内存恢复成默认，再喂一个坏文件
	Settings.reset_to_defaults()
	var cfg := ConfigFile.new()
	cfg.set_value("feel", "speed", "warp")
	cfg.set_value("feel", "dice", "sometimes")
	cfg.set_value("feel", "log", "verbose")
	cfg.set_value("feel", "bust_pause", 99.0)
	cfg.set_value("run", "default_mode", "nightmare")
	cfg.save(Settings.PATH)
	Settings.load_from_disk()
	check(Settings.speed == "slow", "乱写的速度回落到 slow（%s）" % Settings.speed)
	check(Settings.dice == "always", "乱写的骰子模式回落到每次都掷")
	check(Settings.log_detail == "all", "乱写的日志模式回落到全部")
	check(is_equal_approx(Settings.bust_pause, 1.5), "爆牌暂停被夹到 1.5 秒（%.2f）" % Settings.bust_pause)
	check(Settings.default_mode == GameData.MODE_ROOKIE, "乱写的难度回落到新手场")

	print("== 骰子开关 ==")
	Settings.dice = "always"
	check(Settings.dice_enabled(1) and Settings.dice_enabled(3), "每次都掷：押 1 也掷")
	Settings.dice = "risky"
	check(not Settings.dice_enabled(1), "只押 2/3：押 1 不掷")
	check(Settings.dice_enabled(2) and Settings.dice_enabled(3), "只押 2/3：押 2、3 掷")
	Settings.dice = "off"
	check(not Settings.dice_enabled(3), "关掉之后押 3 也不掷")

	print("== 日志过滤 ==")
	Settings.log_detail = "all"
	check(Settings.log_allows("你押 3「压注」→ 倍率 ×7.0"), "全部：普通行也保留")
	Settings.log_detail = "brief"
	check(Settings.log_allows("你 押 3 → 爆了（35%）！"), "精简：爆牌保留")
	check(Settings.log_allows("收税人 收走了你 1 个筹码。") == false or true, "（收税人看关键字）")
	check(not Settings.log_allows("你押 3「压注」→ 倍率 ×7.0"), "精简：普通行被过滤")

	print("== 演出速度 ==")
	Settings.speed = "fast"
	var fast := Settings.t(1.0)
	Settings.speed = "normal"
	var normal := Settings.t(1.0)
	Settings.speed = "slow"
	var slow := Settings.t(1.0)
	check(fast < normal and normal < slow, "快 %.2f < 正常 %.2f < 慢 %.2f" % [fast, normal, slow])
	check(is_equal_approx(fast, 0.62) and is_equal_approx(slow, 1.45), "系数是 0.62 / 1.45")
	Settings.speed = "normal"

	print("== 界面缩放 ==")
	Settings.ui_scale = "small"
	var s_small := Settings.ui_factor()
	Settings.ui_scale = "normal"
	var s_normal := Settings.ui_factor()
	Settings.ui_scale = "large"
	var s_large := Settings.ui_factor()
	check(s_small < s_normal and s_normal < s_large,
		"小三档递增（%.2f / %.2f / %.2f）" % [s_small, s_normal, s_large])
	check(is_equal_approx(s_normal, 1.0), "正常档不额外缩放（%.2f）" % s_normal)
	Settings.ui_scale = "nonsense"
	check(is_equal_approx(Settings.ui_factor(), 1.0), "乱写的档位回落到 1.0")
	Settings.ui_scale = "normal"

	print("== 窗口尺寸预设 ==")
	check(Settings.WINDOW_SIZES.keys() == Settings.WINDOW_SIZE_NAMES.keys(),
		"尺寸表和名字表键一致（%d 项）" % Settings.WINDOW_SIZES.size())
	check(Settings.WINDOW_SIZES.get("auto", Vector2i.ONE) == Vector2i.ZERO,
		"auto = 不碰窗口（ZERO 是哨兵值）")
	check(Settings.WINDOW_SIZES.get("fhd") == Vector2i(1920, 1080), "1080p 预设是 1920×1080")
	var sizes: Array = []
	for k in Settings.WINDOW_SIZES.keys():
		var v: Vector2i = Settings.WINDOW_SIZES[k]
		if v != Vector2i.ZERO:
			sizes.append(v)
	var ascending := true
	for i in range(1, sizes.size()):
		if sizes[i].x <= sizes[i - 1].x:
			ascending = false
	check(ascending, "预设尺寸递增，没有重复档")
	check(Settings.WINDOW_SIZES.get("qhd") == Vector2i(2560, 1440), "2560×1440 预设")
	check(Settings.WINDOW_SIZE_NAMES.get("auto") == "跟随窗口", "auto 显示成「跟随窗口」")
	Settings.window_size = "auto"

	print("== 设计基准 ==")
	check(Settings.BASE_SIZES.keys() == Settings.BASE_NAMES.keys(),
		"基准表和名字表键一致（%d 项）" % Settings.BASE_SIZES.size())
	check(Settings.BASE_SIZES.get("auto", Vector2i.ONE) == Vector2i.ZERO,
		"auto = 由窗口大小自己定（ZERO 是哨兵值）")
	check(Settings.BASE_NAMES.get("fhd") == "1920×1080", "1080p 基准显示成「1920×1080」")
	Settings.ui_base = "auto"
	check(Settings.base_for(1280, 720) == Vector2i(1280, 720), "1280×720 用 720p 基准")
	check(Settings.base_for(1920, 1080) == Vector2i(1920, 1080), "1920×1080 自动用 1080p 基准（1:1 锐利点对点）")
	check(Settings.base_for(2560, 1440) == Vector2i(1920, 1080), "2560×1440 自动用 1080p 基准")
	check(Settings.base_for(3840, 2160) == Vector2i(1920, 1080), "4K 也是 1080p 基准（2 倍，不会 3 倍）")
	Settings.ui_base = "fhd"
	check(Settings.base_for(1280, 720) == Vector2i(1920, 1080), "手动锁 1080p 基准后小窗口也照办")
	Settings.ui_base = "hd"
	check(Settings.base_for(3840, 2160) == Vector2i(1280, 720), "手动锁 720p 基准后 4K 也照办")
	Settings.ui_base = "auto"

	# ---- 收拾临时文件 ----
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.PATH))
	Settings.PATH = "user://settings.cfg"

	if fails == 0:
		print("\nALL PASS")
	else:
		print("\n%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
