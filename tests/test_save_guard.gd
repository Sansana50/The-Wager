extends SceneTree
# 存档保护 + 卡组可凑性判定
#
#  这里测三件容易悄悄坏掉的事：
#  1) 坏档/未来版本档不能再被当成「正常存档」读进来（否则会拿默认值覆盖玩家进度）
#  2) fillable_deck() 是「只算不改」的问句 —— 卡组页拿它决定要不要拦住玩家
#  3) reset_to_defaults() 设的镭射档位必须真的存在于 FOIL_MODES 里

const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")
const Settings = preload("res://scripts/settings.gd")

var _err := 0
var _tmp_paths: Array = []


func _init() -> void:
	# 测试全程不碰玩家真实存档
	Profile.disable_persistence()
	Settings.lock_disk()

	_test_read_save()
	_test_fillable_deck()
	_test_foil_reset()

	_cleanup()
	if _err == 0:
		print("RESULT ALL PASS")
	else:
		print("RESULT %d FAIL" % _err)
	quit(0 if _err == 0 else 1)


func _check(ok: bool, what: String) -> void:
	if ok:
		print("ok   %s" % what)
	else:
		print("  FAIL %s" % what)
		_err += 1


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	_tmp_paths.append(path)


func _cleanup() -> void:
	var dir := DirAccess.open("user://")
	for p in _tmp_paths:
		if dir != null:
			dir.remove(p)
	# 坏档留证测试可能真的改名出一个 profile.corrupt-*.json —— 别真删玩家的东西，
	# 这一步只在临时文件名下工作，所以什么都不做。


# ---------------- 1. 读档校验 ----------------
func _test_read_save() -> void:
	var ok_path := "user://__t_good.json"
	_write(ok_path, '{"v":1,"bank":777}')
	_check(Profile._read_save(ok_path).get("bank", 0) == 777, "正常存档读得出 bank")

	var half := "user://__t_half.json"
	_write(half, '{"v":1,"bank":68')
	_check(Profile._read_save(half).is_empty(), "半截 JSON 当成坏档（回空）")

	var notobj := "user://__t_arr.json"
	_write(notobj, '[1,2,3]')
	_check(Profile._read_save(notobj).is_empty(), "JSON 数组不当存档")

	var blank := "user://__t_blank.json"
	_write(blank, '   ')
	_check(Profile._read_save(blank).is_empty(), "空白文件当成坏档")

	var future := "user://__t_future.json"
	_write(future, '{"v":2,"bank":1}')
	_check(Profile._read_save(future).is_empty(), "版本比我们新的档不读（也不覆盖）")

	var missing := "user://__t_missing.json"
	_check(Profile._read_save(missing).is_empty(), "不存在的档回空、不报错")


# ---------------- 2. fillable_deck ----------------
func _test_fillable_deck() -> void:
	# 同名超上限：5 张 press + 4 张 guard —— 只能凑 3+3=6 张，必须判定为「凑不出来」
	Profile.collection = []
	for i in range(5):
		Profile.collection.append(GameData.make_card("press", 1, ""))
	for i in range(4):
		Profile.collection.append(GameData.make_card("guard", 1, ""))
	_check(Profile.fillable_deck().is_empty(),
		"同名超上限（5+4）判定为凑不出合法牌组（卡组页据此放行）")

	# 九种不同的卡：应该恰好凑出 9 张
	Profile.collection = []
	var ids := ["press", "guard", "point", "bluff", "insight", "squeeze",
		"double", "probe", "chain"]
	for id in ids:
		Profile.collection.append(GameData.make_card(id, 1, ""))
	var deck := Profile.fillable_deck()
	_check(deck.size() == 9, "九种不同的卡能凑出 9 张（实际 %d）" % deck.size())

	# 凑不出来时 ensure_deck_ready 不能悄悄塞一副违规牌
	Profile.collection = []
	for i in range(5):
		Profile.collection.append(GameData.make_card("press", 1, ""))
	Profile.active_deck = []
	_check(not Profile.ensure_deck_ready(), "凑不满时不硬拼（ensure_deck_ready 返回 false）")
	_check(Profile.active_deck.is_empty(), "ensure_deck_ready 失败时不改写 active_deck")


# ---------------- 3. 镭射默认档位 ----------------
func _test_foil_reset() -> void:
	Settings.reset_to_defaults()
	_check(Settings.FOIL_MODES.has(Settings.foil),
		"重置后的镭射档位「%s」必须存在于 FOIL_MODES 里" % Settings.foil)
	_check(Settings.foil_amount() > 0.0, "镭射档位换算出的强度大于 0")
