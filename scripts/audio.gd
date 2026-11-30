extends RefCounted

# ============================================================
#  音频总线：两条 bus + 音量映射。
#
#   Master
#    ├─ Music  背景音乐（scripts/music.gd）
#    └─ Sfx    音效（scripts/sfx.gd）
#
#  为什么不用 default_bus_layout.tres：这个项目所有界面都是代码建的，
#  这里也统一用代码建 bus，省一个只能在编辑器里维护的资源。
#  ensure_buses() 是幂等的，重复调用不会加出第二条。
#
#  音量：滑块是线性的 0..1，bus 收的是 dB。0 必须 clamp ——
#  linear_to_db(0.0) 是 -inf，AudioServer 会甩警告并且真的把 bus 打到静音，
#  再往上调一格回来时要重新赋值，容易出「调不回来」的怪状。
#
#  谁调 apply_volumes()：
#    - music.gd 的 _ready（autoload，最早的一处）
#    - sfx.gd 的 setup()
#    - 设置面板改完开关/滑块
# ============================================================

const Settings = preload("res://scripts/settings.gd")

const BUS_MASTER := "Master"
const BUS_MUSIC := "Music"
const BUS_SFX := "Sfx"
const BUS_NAMES := [BUS_MUSIC, BUS_SFX]

# linear_to_db(0.0001) ≈ -80dB：听不见，但不是 -inf，回来时不用特殊处理
const MIN_LINEAR := 0.0001


static func ensure_buses() -> void:
	for bus_name in BUS_NAMES:
		if AudioServer.get_bus_index(bus_name) >= 0:
			continue
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus_name)
		AudioServer.set_bus_send(i, BUS_MASTER)


static func apply_volumes() -> void:
	ensure_buses()
	_apply(BUS_MUSIC, Settings.music, Settings.music_volume)
	_apply(BUS_SFX, Settings.sfx, Settings.sfx_volume)


static func _apply(bus_name: String, on: bool, vol: float) -> void:
	var i := AudioServer.get_bus_index(bus_name)
	if i < 0:
		return
	AudioServer.set_bus_mute(i, not on)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(vol, MIN_LINEAR)))


# 测试用：把两条 bus 都静音，别在跑测试的时候外放
static func mute_all() -> void:
	ensure_buses()
	for bus_name in BUS_NAMES:
		var i := AudioServer.get_bus_index(bus_name)
		if i >= 0:
			AudioServer.set_bus_mute(i, true)
