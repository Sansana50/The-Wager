extends Node

# ============================================================
#  背景音乐：唯一一条 track，循环播放。
#
#  为什么是 autoload 而不是「每个场景自己 setup」：
#  菜单 → 战斗 → 卡店 → 合成 是四个独立场景，各自 setup 的话
#  每切一次音乐就从第 0 秒重来一遍，听感上像坏掉了。
#
#  惰性加载：mp3 有 6MB。--script 跑测试时每个进程都会建这个节点，
#  不调 play() 就永远不 load，31 个测试不用陪着加载六兆音频。
#
#  音量不在这里算 —— 交给 Music 总线（audio.gd），
#  这样设置面板拖滑块时只是改一个 dB 值，不用碰播放器。
# ============================================================

const Settings = preload("res://scripts/settings.gd")
const Audio = preload("res://scripts/audio.gd")

const TRACK := "res://assets/audio/SecondDealing.mp3"
const FADE_IN := 1.2
const FADE_OUT := 0.6

var _player: AudioStreamPlayer = null
var _tween: Tween = null
var _want_play := false


func _ready() -> void:
	# 暂停菜单 / 爆牌停顿的时候音乐不该跟着停
	process_mode = Node.PROCESS_MODE_ALWAYS
	Audio.ensure_buses()
	Audio.apply_volumes()


# 每个场景 _ready 里在 Settings.ensure_loaded() 之后调一次：
# 首帧到这里时 Settings 已经从磁盘读过了，不会拿默认值覆盖玩家的关闭状态。
func apply_settings() -> void:
	if Settings.music:
		if _player == null:
			call_deferred("play")
		else:
			play()
	else:
		stop()


# 只把流加载好、播放器建好，不出声。
# 给测试用（headless 里 play() 会因为「节点还没进树」报错，而且也没声卡），
# 正式流程不需要单独调 —— play() 内部会做同一件事。
func prepare() -> bool:
	return _ensure_player()


func play() -> void:
	_want_play = true
	if not Settings.music:
		return
	if not _ensure_player():
		return
	if _player.playing:
		return
	_player.volume_db = -30.0
	_player.play()
	_fade_to(0.0, FADE_IN)


func stop() -> void:
	_want_play = false
	if _player == null or not is_instance_valid(_player):
		return
	if not _player.playing:
		return
	_kill_tween()
	_tween = create_tween()
	_tween.tween_property(_player, "volume_db", -40.0, FADE_OUT)
	_tween.tween_callback(_on_faded_out)




# 下面两个只给测试和调试用：播放器是惰性建的，没 play 过就都没有。
# 之所以要暴露出来，是因为 headless 没有声卡，playing 永远是 false，
# 「音乐到底接上没有」只能靠「流长度对不对」来判断。
func has_player() -> bool:
	return _player != null and is_instance_valid(_player)


func track_length() -> float:
	if _player != null and is_instance_valid(_player) and _player.stream != null:
		return _player.stream.get_length()
	return 0.0


func _on_faded_out() -> void:
	if _want_play:
		return
	if _player != null and is_instance_valid(_player):
		_player.stop()


func _ensure_player() -> bool:
	if _player != null and is_instance_valid(_player):
		return true
	var s := _load_track()
	if s == null:
		return false
	# 总线必须先存在：给一个不存在的总线名赋值不会报错，只会静默落到 Master，
	# 症状是「音乐音量滑块拖了没反应」。_ready 里虽然也调过一次，但
	# --script 的 _init() 阶段 root 还没进树、_ready 根本没跑（test_music 抓到的）。
	Audio.ensure_buses()
	_player = AudioStreamPlayer.new()
	_player.name = "BgmPlayer"
	_player.bus = Audio.BUS_MUSIC
	_player.stream = s
	_player.volume_db = 0.0
	add_child(_player)
	return true


# 优先走 ResourceLoader（落到导入产物 .mp3str）：
# 导出后的包里只打导入产物、不打源 mp3，FileAccess.file_exists(TRACK) 会 false，
# 所以不能只靠读源文件。编辑器里导入产物由 .import 生成，两条路都能走。
# 关于本引擎构建的旧坑（写在 .import 生成之前的结论）：
# 当时没有 ResourceFormatLoader、--import 也不落盘，只能用 FileAccess 读源字节；
# 现在 .import 有了，ResourceLoader.load 实测返回带完整 data 的 AudioStreamMP3。
func _load_track() -> AudioStreamMP3:
	var s: AudioStreamMP3 = null
	if ResourceLoader.exists(TRACK):
		var res := ResourceLoader.load(TRACK)
		if res is AudioStreamMP3:
			s = res
	if s == null:
		if not FileAccess.file_exists(TRACK):
			push_warning("music: 找不到 " + TRACK)
			return null
		var bytes := FileAccess.get_file_as_bytes(TRACK)
		if bytes.is_empty():
			push_warning("music: 读不出 " + TRACK)
			return null
		s = AudioStreamMP3.new()
		s.data = bytes
	# 整首循环。mp3 编码器在头尾各留了一点 padding，接缝处可能有一丝空气声；
	# 这首开头是淡入的钢琴，实测听不出来。
	s.loop = true
	if s.get_length() <= 0.0:
		push_warning("music: %s 解码出来是 0 秒" % TRACK)
		return null
	return s


func _fade_to(db: float, dur: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_kill_tween()
	_tween = create_tween()
	_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(_player, "volume_db", db, dur)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
