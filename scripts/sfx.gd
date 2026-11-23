extends RefCounted

# ============================================================
#  音效：全部由代码合成，16bit / 22050Hz 单声道 WAV。
#  零素材、零版权、零下载；改味道就改配方再重新合成。
#
#  五个音效：
#    dice  骰子滚动（几下沙沙 + 落定一声低沉的"咚"）
#    card  出牌落桌（短促的"哒"）
#    cash  收手结算（两连音硬币"叮——"）
#    bust  爆牌（下滑的锯齿嗡 + 闷响）
#    draw  抽牌（"唰"）
#
#  用法：Sfx.setup(某个节点) 挂播放池（每个音效 4 个复音，连打不互掐），
#        然后 Sfx.play("dice")。
#  开关 / 音量走 Settings（audio.sfx / audio.volume），每次播放时现读。
# ============================================================

const Settings = preload("res://scripts/settings.gd")

const MIX_RATE := 22050
const KEYS := ["dice", "card", "cash", "bust", "draw"]
const POOL_SIZE := 4

static var _host: Node = null
static var _pools: Dictionary = {}
static var _round := 0


# 挂在某个常驻节点下面（一般传场景根）。重复调用会重建播放池。
static func setup(host: Node) -> void:
	_host = host
	_pools = {}
	for key in KEYS:
		var arr: Array = []
		for i in POOL_SIZE:
			var p := AudioStreamPlayer.new()
			p.stream = stream_for(key)
			host.add_child(p)
			arr.append(p)
		_pools[key] = arr


# 关掉音效时直接 no-op；音量滑块改完立刻生效（每次播放现读）。
static func play(key: String) -> void:
	if not Settings.sfx:
		return
	var arr: Array = _pools.get(key, [])
	if arr.is_empty():
		return
	_round += 1
	var p: AudioStreamPlayer = arr[_round % arr.size()]
	var vol := clampf(Settings.sfx_volume, 0.0, 1.0)
	p.volume_db = linear_to_db(vol) if vol > 0.0 else -80.0
	p.play()


static func stream_for(key: String) -> AudioStreamWAV:
	match key:
		"dice":
			return _dice()
		"card":
			return _card()
		"cash":
			return _cash()
		"bust":
			return _bust()
		"draw":
			return _draw()
	return _click()


# ------------------------------------------------------------
#  合成工具
# ------------------------------------------------------------

static func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = MIX_RATE
	w.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := clampi(int(samples[i] * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, v)
	w.data = bytes
	return w


static func _silence(dur: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(dur * MIX_RATE))
	return out


static func _add_sine(out: PackedFloat32Array, start_s: float, dur_s: float,
		freq: float, decay: float, gain: float) -> void:
	var n := int(dur_s * MIX_RATE)
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		phase += freq * TAU / MIX_RATE
		var idx := int(start_s * MIX_RATE) + i
		if idx < out.size():
			out[idx] += sin(phase) * exp(-t * decay) * gain


# 加性的噪声块：attack 是 0..1 的上升段占比，后面指数衰减
static func _add_noise(out: PackedFloat32Array, start_s: float, dur_s: float,
		decay: float, gain: float, rng: RandomNumberGenerator, attack := 0.2) -> void:
	var n := int(dur_s * MIX_RATE)
	var atk := int(n * attack)
	for i in n:
		var t := float(i) / MIX_RATE
		var env: float = (float(i) / maxf(float(atk), 1.0)) if i < atk else exp(-(t - float(atk) / MIX_RATE) * decay)
		var idx := int(start_s * MIX_RATE) + i
		if idx < out.size():
			out[idx] += (rng.randf() * 2.0 - 1.0) * env * gain


# ------------------------------------------------------------
#  五个配方
# ------------------------------------------------------------

# 骰子：5 下短促的"沙沙"（间隔带抖动），最后落定一声低沉的"咚"
static func _dice() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20241121
	var out := _silence(0.26)
	var t := 0.015
	for i in 5:
		_add_noise(out, t, 0.010, 90.0, 0.34, rng, 0.25)
		t += 0.034 + rng.randf() * 0.014
	_add_sine(out, t - 0.01, 0.10, 148.0, 16.0, 0.34)
	_add_noise(out, t - 0.01, 0.04, 120.0, 0.16, rng, 0.15)
	return _make_wav(out)


# 出牌落桌：短"哒"——低通噪声压住高频，加一个 210Hz 的木头感
static func _card() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var out := _silence(0.11)
	_add_noise(out, 0.0, 0.05, 70.0, 0.30, rng, 0.15)
	_add_sine(out, 0.0, 0.08, 205.0, 30.0, 0.26)
	return _make_wav(out)


# 收手结算：硬币两连音（988Hz 短 + 1319Hz 长），带一点泛音
static func _cash() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var out := _silence(0.34)
	_add_noise(out, 0.0, 0.012, 200.0, 0.22, rng, 0.1)
	_add_sine(out, 0.0, 0.07, 988.0, 22.0, 0.30)
	_add_sine(out, 0.0, 0.07, 1976.0, 30.0, 0.09)
	_add_sine(out, 0.075, 0.24, 1319.0, 9.0, 0.26)
	_add_sine(out, 0.075, 0.24, 2638.0, 14.0, 0.07)
	return _make_wav(out)


# 爆牌：锯齿从 220Hz 滑到 70Hz + 噪声底，结尾一声闷响
static func _bust() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 314
	var dur := 0.42
	var out := _silence(dur + 0.02)
	var n := int(dur * MIX_RATE)
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var freq := lerpf(220.0, 70.0, t / dur)
		phase += freq * TAU / MIX_RATE
		var saw: float = 2.0 * (phase / TAU - floor(phase / TAU)) - 1.0
		out[i] += saw * exp(-t * 5.5) * 0.22
		out[i] += (rng.randf() * 2.0 - 1.0) * exp(-t * 9.0) * 0.10
	_add_sine(out, dur - 0.06, 0.08, 88.0, 22.0, 0.30)
	return _make_wav(out)


# 抽牌：高频"唰"——噪声差分（天然高通），先扬后抑
static func _draw() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	var out := _silence(0.15)
	var n := out.size()
	var prev := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var raw := rng.randf() * 2.0 - 1.0
		var hp := raw - prev * 0.85
		prev = raw
		var env: float = minf(t / 0.045, 1.0) * exp(-maxf(t - 0.045, 0.0) * 30.0)
		out[i] += hp * env * 0.30
	return _make_wav(out)


# UI 点击（备用）
static func _click() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var out := _silence(0.06)
	_add_noise(out, 0.0, 0.012, 160.0, 0.18, rng, 0.2)
	_add_sine(out, 0.0, 0.04, 1400.0, 60.0, 0.16)
	return _make_wav(out)
