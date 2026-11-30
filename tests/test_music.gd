extends SceneTree

# 背景音乐自检：mp3 不走 Godot 的导入管线（这个引擎构建里 .mp3 没有 loader），
# 是直接读字节塞进 AudioStreamMP3.data 的 —— 这条路一旦坏了只会静音，不会报错。
#   godot --headless --path . --script res://tests/test_music.gd
#
# headless 没有声卡，playing 恒为 false，所以判据是「流真的解出来了、长度对、循环开着」。

const Music = preload("res://scripts/music.gd")
const Settings = preload("res://scripts/settings.gd")
const Audio = preload("res://scripts/audio.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _init() -> void:
	Settings.lock_disk()

	print("== 素材在位 ==")
	check(FileAccess.file_exists(Music.TRACK), "找到 " + Music.TRACK)
	var bytes := FileAccess.get_file_as_bytes(Music.TRACK)
	check(bytes.size() > 1000000, "音频文件 %d 字节（六兆左右）" % bytes.size())

	print("== 惰性加载：不 play 就不 load ==")
	var m := Music.new()
	root.add_child(m)
	check(not m.has_player(), "刚建好没有播放器（6MB 不该在没人听的时候加载）")
	check(m.track_length() == 0.0, "没加载时长度是 0")

	print("== 加载之后流真的解出来了 ==")
	Settings.music = true
	# 用 prepare() 而不是 play()：--script 的 _init() 阶段 root 还没进树，
	# play() 会报 "Playback can only happen when a node is inside the scene tree"，
	# 而且 headless 本来就没有声卡，出声这一步只能靠真机听。
	check(m.prepare(), "加载成功")
	# 153.692 秒：这个数是从 mp3 帧头算出来的，能对上说明 data 被正确解析
	var dur := m.track_length()
	check(dur > 150.0 and dur < 160.0, "长度为 %.3f 秒（预期 153.692）" % dur)
	var p := m.get_node_or_null("BgmPlayer") as AudioStreamPlayer
	check(p != null, "BgmPlayer 挂在 Music 下面")
	print("        （调试）BUS_MUSIC=%s  p.bus=%s  bus_count=%d" % [
		Audio.BUS_MUSIC, p.bus if p != null else "<null>", AudioServer.bus_count,
	])
	check(p != null and p.bus == Audio.BUS_MUSIC, "走 Music 总线（不是 Master）")
	check(p != null and p.stream is AudioStreamMP3, "是 AudioStreamMP3")
	check(p != null and (p.stream as AudioStreamMP3).loop, "循环开着（不然放完一遍就哑了）")

	print("== 关掉音乐：play 不再建播放器 ==")
	var m2 := Music.new()
	root.add_child(m2)
	Settings.music = false
	m2.play()
	check(not m2.has_player(), "音乐关闭时 play 是 no-op（不白读六兆）")
	Settings.music = true

	print("== stop 不炸 ==")
	m.stop()
	check(true, "stop 正常返回")

	# 清干净，免得影响同进程后续测试
	Settings.music = true
	Audio.apply_volumes()
	m.queue_free()
	m2.queue_free()

	print("")
	if fails == 0:
		print("ALL PASS")
	else:
		print("FAILED: ", fails)
	quit(1 if fails > 0 else 0)
