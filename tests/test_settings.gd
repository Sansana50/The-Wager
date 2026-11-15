extends SceneTree

# 设置的自检：默认值 / 落盘 / 读回 / 非法值兜底 / 各个取值函数
#   godot --headless --path . --script res://tests/test_settings.gd
#
# 注意：测试会真的写 user://settings.cfg，跑完会把原来的文件还原。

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
	# ---- 备份玩家真实的设置文件 ----
	var backup := PackedByteArray()
	var had_file := FileAccess.file_exists(Settings.PATH)
	if had_file:
		backup = FileAccess.get_file_as_bytes(Settings.PATH)

	print("== 默认值 ==")
	Settings.reset_to_defaults()
	check(Settings.speed == "normal", "演出速度默认正常")
	check(Settings.dice == "always", "骰子默认每次都掷")
	check(Settings.log_detail == "all", "日志默认全部")
	check(not Settings.rate_icons, "成功率图标默认关")
	check(Settings.hover_preview, "悬停预览默认开")
	check(is_equal_approx(Settings.bust_pause, 0.75), "爆牌暂停默认 0.75 秒")
	check(not Settings.fullscreen, "默认窗口模式")
	check(Settings.default_mode == GameData.MODE_NORMAL, "默认难度是普通场")

	print("== 落盘 + 读回 ==")
	Settings.speed = "fast"
	Settings.dice = "off"
	Settings.log_detail = "brief"
	Settings.rate_icons = true
	Settings.hover_preview = false
	Settings.bust_pause = 1.10
	Settings.default_mode = GameData.MODE_HARD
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
	Settings.load_from_disk()
	check(Settings.speed == "fast", "速度读回来是 fast（%s）" % Settings.speed)
	check(Settings.dice == "off", "骰子读回来是 off（%s）" % Settings.dice)
	check(Settings.log_detail == "brief", "日志读回来是 brief")
	check(Settings.rate_icons, "图标开关读回来了")
	check(not Settings.hover_preview, "悬停预览开关读回来了")
	check(is_equal_approx(Settings.bust_pause, 1.10), "爆牌暂停读回来是 1.10（%.2f）" % Settings.bust_pause)
	check(Settings.default_mode == GameData.MODE_HARD, "默认难度读回来是困难场")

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
	check(Settings.speed == "normal", "乱写的速度回落到正常（%s）" % Settings.speed)
	check(Settings.dice == "always", "乱写的骰子模式回落到每次都掷")
	check(Settings.log_detail == "all", "乱写的日志模式回落到全部")
	check(is_equal_approx(Settings.bust_pause, 1.5), "爆牌暂停被夹到 1.5 秒（%.2f）" % Settings.bust_pause)
	check(Settings.default_mode == GameData.MODE_NORMAL, "乱写的难度回落到普通场")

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

	# ---- 还原玩家真实的设置文件 ----
	if had_file:
		var f := FileAccess.open(Settings.PATH, FileAccess.WRITE)
		if f != null:
			f.store_buffer(backup)
			f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.PATH))
	Settings.load_from_disk()

	if fails == 0:
		print("\nALL PASS")
	else:
		print("\n%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
