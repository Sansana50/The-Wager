extends RefCounted

# ============================================================
#  音效：全部由代码合成，16bit / 22050Hz 单声道 WAV。
#  零素材、零版权、零下载；改味道就改配方再重新合成。
#
#  十三个音效：
#    dice  骰子滚动（几下沙沙 + 落定一声低沉的"咚"）
#    card  出牌落桌（短促的"哒"）
#    cash  收手结算（两连音硬币"叮——"）
#    bust  爆牌（下滑的锯齿嗡 + 闷响）
#    draw  抽牌（"唰"）
#    chip  筹码碰撞（三下塑料片相碰，下注/加减筹码）
#    hit   受伤（低频下坠 + 噪声爆点）
#    win   撤离成功（四音上行琶音）
#    lose  破产（低频锯齿一路沉下去）
#    augment 天赋选卡（明亮的两连音）
#    click 按钮（极短的"嗒"）
#    fuse  合成成功（上升扫频 + 收尾高音）
#    deny  不能出牌（短促下行的方波"不行"）
#
#  用法：Sfx.setup(某个节点) 挂播放池（每个音效 4 个复音，连打不互掐），
#        然后 Sfx.play("dice")。
#  开关 / 音量走 Settings（audio.sfx / audio.volume），映射到 Sfx 总线上。
# ============================================================

const Settings = preload("res://scripts/settings.gd")
const Audio = preload("res://scripts/audio.gd")

const MIX_RATE := 22050
const KEYS := ["dice", "card", "cash", "bust", "draw", "chip", "hit", "win",
	"lose", "augment", "click", "fuse", "deny", "boss", "unlock"]
const POOL_SIZE := 4

static var _host: Node = null
static var _pools: Dictionary = {}
static var _stream_cache: Dictionary = {}
static var _persistent_ready := false
static var _round := 0


# 挂在常驻节点（优先 Music autoload）下面；重复切场景不再重建播放池或重算 WAV。
static func setup(host: Node) -> void:
	_host = host
	Audio.ensure_buses()
	Audio.apply_volumes()
	var tree := host.get_tree()
	var music := tree.root.get_node_or_null("Music") if tree != null else null
	if music != null:
		music.apply_settings()
	var pool_host: Node = music if music != null else host
	var need_build := true
	if music != null and _persistent_ready and is_instance_valid(_pools.get("click", [null])[0]):
		need_build = false
	if need_build:
		_pools = {}
		for key in KEYS:
			var stream := _cached_stream(key)
			var arr: Array = []
			for i in POOL_SIZE:
				var p := AudioStreamPlayer.new()
				p.stream = stream
				p.bus = Audio.BUS_SFX
				pool_host.add_child(p)
				arr.append(p)
			_pools[key] = arr
		if music != null:
			_persistent_ready = true
	if tree != null:
		if not tree.node_added.is_connected(_on_node_added):
			tree.node_added.connect(_on_node_added)
		_wire_buttons(host)


static func _cached_stream(key: String) -> AudioStreamWAV:
	if _stream_cache.has(key):
		return _stream_cache[key] as AudioStreamWAV
	var s := stream_for(key)
	_stream_cache[key] = s
	return s


# 新加到树上的 BaseButton 自动接上点击音。已经接过的用 meta 标记，
# 避免场景切换时重复连接（同一个按钮被 connect 两次会响两下）。
static func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		_hook_button(node as BaseButton)


static func _wire_buttons(root: Node) -> void:
	if root is BaseButton:
		_hook_button(root as BaseButton)
	for child in root.get_children():
		_wire_buttons(child)


static func _hook_button(b: BaseButton) -> void:
	if b.has_meta("sfx_click"):
		return
	b.set_meta("sfx_click", true)
	b.pressed.connect(_on_button_pressed)


static func _on_button_pressed() -> void:
	play("click")


# 关掉音效时直接 no-op（省一次混音）。音量不在这里设 —— 交给 Sfx 总线，
# 见 audio.gd：per-player 的 volume_db 会和总线音量叠乘，调一个另一个还在。
static func play(key: String) -> void:
	if not Settings.sfx:
		return
	var arr: Array = _pools.get(key, [])
	if arr.is_empty():
		return
	_round += 1
	# 切场景的那一瞬间：按钮按下的信号还在派发，但旧场景的播放器已经被释放了。
	# 注意必须先用 Variant 接住再判 —— 直接写 `var p: AudioStreamPlayer = arr[i]`
	# 的话，给类型化变量赋值时就会报 "assign invalid previously freed instance"，
	# 根本走不到 is_instance_valid 那一行。
	var obj: Variant = arr[_round % arr.size()]
	if not is_instance_valid(obj):
		return
	var p := obj as AudioStreamPlayer
	if p == null or not p.is_inside_tree():
		return
	if p.bus == &"":
		p.bus = Audio.BUS_SFX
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
		"chip":
			return _chip()
		"hit":
			return _hit()
		"win":
			return _win()
		"lose":
			return _lose()
		"augment":
			return _augment()
		"click":
			return _click()
		"fuse":
			return _fuse()
		"deny":
			return _deny()
		"boss":
			return _boss()
		"unlock":
			return _unlock()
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


# ------------------------------------------------------------
#  第二批（下注 / 战斗反馈 / 流程节点）
# ------------------------------------------------------------

# 筹码碰撞：三下塑料片相碰 —— 高频噪声点击 + 1400Hz 的短正弦
static func _chip() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4127
	var out := _silence(0.14)
	var t := 0.0
	for i in 3:
		_add_noise(out, t, 0.008, 140.0, 0.26, rng, 0.1)
		_add_sine(out, t, 0.05, 1420.0 + float(i) * 130.0, 55.0, 0.17)
		_add_sine(out, t, 0.035, 2840.0, 70.0, 0.06)
		t += 0.030 + rng.randf() * 0.012
	return _make_wav(out)


# 受伤：低频从 150Hz 沉到 62Hz，前面加一个噪声爆点
static func _hit() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 811
	var dur := 0.30
	var out := _silence(dur + 0.02)
	var n := int(dur * MIX_RATE)
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var freq := lerpf(150.0, 62.0, minf(t / dur * 1.6, 1.0))
		phase += freq * TAU / MIX_RATE
		out[i] += sin(phase) * exp(-t * 7.0) * 0.34
	_add_noise(out, 0.0, 0.06, 55.0, 0.20, rng, 0.05)
	return _make_wav(out)


# 撤离成功：C-E-G-C 四音上行（每音带一个高八度泛音），间隔 85ms
static func _win() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var out := _silence(0.64)
	var notes := [523.25, 659.25, 783.99, 1046.50]
	var t := 0.0
	for i in notes.size():
		var f: float = notes[i]
		_add_sine(out, t, 0.24, f, 7.0, 0.24)
		_add_sine(out, t, 0.18, f * 2.0, 12.0, 0.07)
		t += 0.085
	_add_noise(out, 0.0, 0.02, 260.0, 0.10, rng, 0.2)
	return _make_wav(out)


# 破产：116Hz 一路沉到 44Hz 的锯齿，压一层噪声和 58Hz 正弦
static func _lose() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 666
	var dur := 0.85
	var out := _silence(dur + 0.05)
	var n := int(dur * MIX_RATE)
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var freq := lerpf(116.0, 44.0, t / dur)
		phase += freq * TAU / MIX_RATE
		var saw: float = 2.0 * (phase / TAU - floor(phase / TAU)) - 1.0
		out[i] += saw * exp(-t * 2.6) * 0.22
	_add_noise(out, 0.0, 0.50, 4.0, 0.10, rng, 0.05)
	_add_sine(out, 0.0, 0.50, 58.0, 5.0, 0.16)
	return _make_wav(out)


# 天赋选卡：1046Hz 短音接 1568Hz 长音（纯五度上行）
static func _augment() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var out := _silence(0.36)
	_add_sine(out, 0.0, 0.10, 1046.50, 26.0, 0.22)
	_add_sine(out, 0.055, 0.26, 1567.98, 11.0, 0.20)
	_add_sine(out, 0.055, 0.20, 3135.96, 18.0, 0.05)
	_add_noise(out, 0.0, 0.02, 260.0, 0.12, rng, 0.2)
	return _make_wav(out)


# 按钮：极短的一下，噪声 + 880Hz
static func _click() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var out := _silence(0.055)
	_add_noise(out, 0.0, 0.012, 420.0, 0.16, rng, 0.12)
	_add_sine(out, 0.0, 0.035, 880.0, 90.0, 0.11)
	return _make_wav(out)


# 合成成功：392Hz 扫到 1318Hz，收尾一个 1568Hz 的点
static func _fuse() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var dur := 0.50
	var out := _silence(dur + 0.06)
	var n := int(dur * MIX_RATE)
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var freq := lerpf(392.0, 1318.5, pow(t / dur, 0.65))
		phase += freq * TAU / MIX_RATE
		var env: float = minf(t * 26.0, 1.0) * exp(-t * 3.2)
		out[i] += sin(phase) * env * 0.20
		out[i] += sin(phase * 2.0) * env * 0.06
	_add_sine(out, dur - 0.10, 0.16, 1568.0, 9.0, 0.17)
	_add_noise(out, 0.0, 0.02, 240.0, 0.08, rng, 0.2)
	return _make_wav(out)


# 不能出牌：340Hz 掉到 250Hz 的方波，两个短促音（"不行不行"的一半）
static func _deny() -> AudioStreamWAV:
	var out := _silence(0.18)
	var n := int(0.14 * MIX_RATE)
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var freq := 340.0 if t < 0.065 else 250.0
		phase += freq * TAU / MIX_RATE
		var sq: float = 1.0 if sin(phase) >= 0.0 else -1.0
		out[i] += sq * exp(-t * 15.0) * 0.11
	return _make_wav(out)


# Boss / 暗注出场：低沉铜锣双频震动
static func _boss() -> AudioStreamWAV:
	var out := _silence(0.45)
	_add_sine(out, 0.0, 0.44, 92.0, 4.5, 0.30)
	_add_sine(out, 0.0, 0.40, 138.0, 5.5, 0.18)
	_add_sine(out, 0.02, 0.25, 220.0, 8.0, 0.08)
	return _make_wav(out)


# 里程碑解锁：清脆三连音
static func _unlock() -> AudioStreamWAV:
	var out := _silence(0.42)
	_add_sine(out, 0.00, 0.14, 587.3, 9.0, 0.20)
	_add_sine(out, 0.09, 0.16, 740.0, 8.5, 0.22)
	_add_sine(out, 0.18, 0.24, 880.0, 7.0, 0.26)
	return _make_wav(out)
