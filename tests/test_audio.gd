extends SceneTree

# 音频层自检：所有音效都由代码合成，合成坏了不会报错，只会「点了没声音」——
# 那是用耳朵才能发现的问题，所以这里用波形本身当判据。
#   godot --headless --path . --script res://tests/test_audio.gd
#
# headless 下没有音频设备，AudioStreamPlayer.playing 恒为 false，
# 所以这里不测「有没有出声」，只测「合成出来的东西是不是一段有内容的波形」。

const Settings = preload("res://scripts/settings.gd")
const Audio = preload("res://scripts/audio.gd")
const Sfx = preload("res://scripts/sfx.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


# 一段 WAV 到底有没有声音：不能只看长度（全 0 也是一样长）。
# 取 16bit 小端的绝对值最大值，静音流会是 0。
func peak_of(stream: AudioStream) -> int:
	if not (stream is AudioStreamWAV):
		return -1
	var wav := stream as AudioStreamWAV
	var data := wav.data
	if data.size() < 2:
		return -1
	var peak := 0
	# 只看前 4KB 就够：所有配方都在开头就有声音。
	# 长度用 get_length() 单独校验，不用为了测峰值把 1MB 数据全扫一遍。
	var limit := mini(data.size() - 1, 4096)
	var i := 0
	while i < limit:
		var v: int = data.decode_s16(i)
		if v < 0:
			v = -v
		if v > peak:
			peak = v
		i += 2
	return peak


func _init() -> void:
	# 测试不许碰玩家的 settings.cfg
	Settings.lock_disk()

	# 默认值必须在动任何 Settings 之前测 —— 这份测试后面会故意把音量压到 0
	print("== 设置默认值 ==")
	check(Settings.music == true, "音乐默认开")
	check(is_equal_approx(Settings.music_volume, 0.45), "音乐默认音量 0.45（不是 1.0，BGM 是底噪）")
	check(Settings.sfx_volume > 0.0, "音效音量默认 > 0（%.2f）" % Settings.sfx_volume)

	print("== 十三个音效都能合成 ==")
	for key in Sfx.KEYS:
		var s := Sfx.stream_for(key)
		var len_ok := s != null and s.get_length() > 0.02 and s.get_length() < 3.0
		check(len_ok, "%s 时长 %.3fs" % [key, s.get_length() if s != null else 0.0])
		var pk := peak_of(s)
		# 峰值太低 = 合成写空了；太高（>32000）反而可疑，正常配方都会留余量
		check(pk > 200 and pk < 32000, "%s 峰值 %d" % [key, pk])

	print("== 配方不是同一个声音 ==")
	# 九个以上音效如果其实是同一段波形，说明 KEYS 里某个 key 落到了默认分支
	var seen := {}
	for key in Sfx.KEYS:
		var s := Sfx.stream_for(key)
		if s is AudioStreamWAV:
			var wav := s as AudioStreamWAV
			# 用「长度 + 头 64 字节」当指纹，够区分不同配方
			var fp := "%.4f|%s" % [s.get_length(), var_to_str(wav.data.slice(0, 64))]
			seen[fp] = str(seen.get(fp, "")) + key + ","
	var dup := 0
	for fp in seen:
		if str(seen[fp]).split(",", false).size() > 1:
			dup += 1
	check(dup == 0, "13 个音效互相不同（重复指纹 %d 组）" % dup)

	print("== 总线幂等 ==")
	Audio.ensure_buses()
	var before := AudioServer.bus_count
	Audio.ensure_buses()
	Audio.ensure_buses()
	check(AudioServer.bus_count == before, "连调两次 bus 数不变（%d）" % AudioServer.bus_count)
	var idx := AudioServer.get_bus_index(Audio.BUS_SFX)
	var midx := AudioServer.get_bus_index(Audio.BUS_MUSIC)
	check(idx > 0, "Sfx 总线存在（index %d）" % idx)
	check(midx > 0, "Music 总线存在（index %d）" % midx)

	print("== 音量映射：0 不能变成 -inf ==")
	Audio.apply_volumes()
	# 关掉音效，看总线有没有被静音 + 音量有没有被 clamp
	var old_sfx := Settings.sfx
	Settings.sfx = false
	Settings.sfx_volume = 0.0
	Audio.apply_volumes()
	check(AudioServer.is_bus_mute(idx), "音效关闭 → 总线静音")
	var db := AudioServer.get_bus_volume_db(idx)
	check(is_finite(db) and db > -81.0, "音量 0 → %.1f dB（不是 -inf）" % db)
	Settings.sfx = old_sfx

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: ", fails)
	quit(1 if fails > 0 else 0)
