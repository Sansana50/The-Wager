extends SceneTree

# 音效：五个音效全部是代码合成的 16bit / 22050Hz 单声道 WAV，
# 非空、非静音、时长在预期区间；Settings.sfx 关掉后 play() 是 no-op；
# 播放池数量正确、音量 0 也不报错。

const Sfx = preload("res://scripts/sfx.gd")
const Settings = preload("res://scripts/settings.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _max_amp(w: AudioStreamWAV) -> float:
	var b: PackedByteArray = w.data
	var peak := 0.0
	var i := 0
	while i + 1 < b.size():
		peak = maxf(peak, absf(float(b.decode_s16(i))) / 32767.0)
		i += 2
	return peak


func _initialize() -> void:
	_run()


func _run() -> void:
	print("== 五个音效都是可播放的 WAV ==")
	check(Settings.sfx, "音效默认开")
	check(is_equal_approx(Settings.sfx_volume, 0.55), "音量默认 0.55")
	var expected := {
		"dice": [0.24, 0.30], "card": [0.09, 0.14], "cash": [0.30, 0.38],
		"bust": [0.40, 0.48], "draw": [0.12, 0.18],
		"chip": [0.10, 0.18], "hit": [0.28, 0.36], "win": [0.58, 0.70],
		"lose": [0.84, 0.96], "augment": [0.32, 0.40], "click": [0.04, 0.08],
		"fuse": [0.52, 0.60], "deny": [0.15, 0.21],
		"boss": [0.40, 0.50], "unlock": [0.38, 0.46],
	}
	for key in Sfx.KEYS:
		var w: AudioStreamWAV = Sfx.stream_for(key)
		check(w != null and w.format == AudioStreamWAV.FORMAT_16_BITS, "%s 是 16bit WAV" % key)
		check(w.mix_rate == 22050, "%s 采样率 22050" % key)
		check(not w.stereo, "%s 是单声道" % key)
		check(w.data.size() > 0, "%s 有数据（%d 字节）" % [key, w.data.size()])
		var dur := float(w.data.size()) / 2.0 / float(w.mix_rate)
		var rng: Array = expected[key]
		check(dur >= rng[0] and dur <= rng[1], "%s 时长 %.2fs 在区间里" % [key, dur])
		var peak := _max_amp(w)
		check(peak > 0.05, "%s 不是静音（峰值 %.3f）" % [key, peak])

	print("== 播放池 ==")
	var host := Node.new()
	root.add_child(host)
	Sfx.setup(host)
	check(host.get_child_count() == Sfx.KEYS.size() * Sfx.POOL_SIZE,
		"播放池数量对（%d 个播放器）" % host.get_child_count())
	Settings.sfx = false
	Sfx.play("dice")
	var played := false
	for c in host.get_children():
		if c is AudioStreamPlayer and (c as AudioStreamPlayer).playing:
			played = true
	check(not played, "关掉音效后 play 是 no-op")
	Settings.sfx = true
	Sfx.play("dice")
	check(true, "打开后 play 不报错")
	Settings.sfx_volume = 0.0
	Sfx.play("dice")
	check(true, "音量 0 也不报错")
	Settings.sfx_volume = 0.7
	host.queue_free()
	await process_frame

	if fails == 0:
		print("\nALL PASS")
	else:
		print("\n%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
