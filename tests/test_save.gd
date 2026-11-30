extends SceneTree

# 无痕存档的自检：写盘 → 清内存 → 读回，银行 / 收藏 / 卡组 / 当铺 / 提示都要原样回来。
#   godot --headless --path . --script res://tests/test_save.gd
#
# 会真的写 user://profile.json，跑完把玩家原来那份还原。

const Profile = preload("res://scripts/profile.gd")
const GameData = preload("res://scripts/game_data.gd")

var fails := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok    ", msg)
	else:
		print("  FAIL  ", msg)
		fails += 1


func _write_raw(text: String) -> void:
	# 写坏档之前先把 .bak/.tmp 也清掉。
	# 生产逻辑是「主档读不出来就回退 .bak」，而这里的 .bak 是上一段测试自己
	# save_now() 出来的旧档，留着它，「坏档不该冲掉进度」这条断言就会读到旧数据。
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_BAK))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_TMP))
	var f := FileAccess.open(Profile.SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()


func _init() -> void:
	Profile.persist = true   # 这个测试就是要读写盘

	var backup := PackedByteArray()
	var had_file := FileAccess.file_exists(Profile.SAVE_PATH)
	if had_file:
		backup = FileAccess.get_file_as_bytes(Profile.SAVE_PATH)
	# .bak 是玩家的上一份存档，测试不能把它顺手抹掉
	var bak_backup := PackedByteArray()
	var had_bak := FileAccess.file_exists(Profile.SAVE_BAK)
	if had_bak:
		bak_backup = FileAccess.get_file_as_bytes(Profile.SAVE_BAK)

	print("== 没有存档时不炸 ==")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_PATH))
	# .bak 也要删：load_now() 在主档读不到时会拿 .bak 兜底 ——
	# 玩家上一份存档里 bank 是多少，这条「没存档就保持默认值」的断言就被污染成多少。
	# 末尾会把 .bak 原样还回去，不会毁玩家存档。
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_BAK))
	Profile.reset()
	Profile.load_now()
	check(Profile.bank == Profile.STARTING_BANK, "读一个不存在的存档：保持默认银行 %d" % Profile.bank)

	print("== 写盘 → 清内存 → 读回 ==")
	Profile.reset()
	Profile.bank = 1234
	var a := GameData.make_card("press", 2, "lone")
	var b := GameData.make_card("guard", 3, "")
	var c := GameData.make_card("skim", 1, "relay")
	Profile.collection = [a, b, c]
	Profile.active_deck = [GameData.normalize(a), GameData.normalize(b)]
	Profile.pawn = [GameData.make_card("moat", 1, "harden")]
	Profile.pawn_locked = true
	Profile.seen_tips = {"bankrupt": true, "extract": true}
	var uid_a := GameData.card_uid(a)
	var uid_pawn := GameData.card_uid(Profile.pawn[0])
	Profile.save_now()
	check(FileAccess.file_exists(Profile.SAVE_PATH), "文件写出来了")

	# 清空内存，模拟「关掉游戏再打开」
	Profile.bank = 0
	Profile.collection = []
	Profile.active_deck = []
	Profile.pawn = []
	Profile.pawn_locked = false
	Profile.seen_tips = {}

	Profile.load_now()
	check(Profile.bank == 1234, "银行读回来 %d" % Profile.bank)
	check(Profile.collection.size() == 3, "收藏 3 张（%d）" % Profile.collection.size())
	check(Profile.active_deck.size() == 2, "卡组 2 张（%d）" % Profile.active_deck.size())
	check(Profile.pawn.size() == 1 and Profile.pawn_locked, "当铺 1 张，且仍是锁着的")
	check(Profile.seen_tips.has("bankrupt") and Profile.seen_tips.has("extract"), "看过的提示记着")
	check(GameData.card_uid(Profile.collection[0]) == uid_a, "卡的 uid 原样保留")
	check(GameData.card_lv(Profile.collection[0]) == 2, "等级保留（Lv%d）" % GameData.card_lv(Profile.collection[0]))
	check(GameData.card_affix(Profile.collection[0]) == "lone", "词条保留（%s）" % GameData.card_affix(Profile.collection[0]))
	check(GameData.card_id(Profile.collection[1]) == "guard" and GameData.card_lv(Profile.collection[1]) == 3,
		"第二张是 guard Lv3")
	check(GameData.card_uid(Profile.pawn[0]) == uid_pawn, "当铺里的 uid 也保留")

	print("== uid 不会和读回来的撞车 ==")
	var fresh := GameData.make_card("press", 1, "")
	check(GameData.card_uid(fresh) > uid_a, "新卡的 uid 比存档里的大（%d > %d）" % [
		GameData.card_uid(fresh), uid_a])

	print("== 任何一次改动都会立刻落盘 ==")
	Profile.reset()
	Profile.bank = 500
	Profile.save_now()
	Profile.add_to_collection([GameData.make_card("press", 1, "")])
	var f := FileAccess.open(Profile.SAVE_PATH, FileAccess.READ)
	var raw := f.get_as_text()
	f.close()
	check("\"collection\"" in raw and "press" in raw, "add_to_collection 立刻写进了文件")

	print("== 存档损坏也不该把进度冲掉 ==")
	Profile.reset()
	Profile.bank = 777
	for bad in ["这不是 json{{{", "[1,2,3]", "null", ""]:
		_write_raw(str(bad))
		Profile.load_now()
		check(Profile.bank == 777, "「%s」→ 银行保持不变（%d）" % [str(bad).substr(0, 12), Profile.bank])

	_write_raw("{\"bank\":\"abc\",\"collection\":\"nope\",\"pawn\":42,\"seen_tips\":[]}")
	Profile.load_now()
	check(Profile.bank == 777, "bank 不是数字 → 保持不变（%d）" % Profile.bank)
	check(Profile.collection.is_empty() and Profile.pawn.is_empty(), "类型不对的收藏/当铺被忽略")
	check(Profile.seen_tips.is_empty(), "类型不对的 seen_tips 被忽略")

	_write_raw("{\"v\":99,\"bank\":1}")
	Profile.load_now()
	check(Profile.bank == 777, "版本号比我认识的新 → 不读（%d）" % Profile.bank)

	_write_raw("{\"bank\":10,\"collection\":[{\"id\":\"no_such_card\",\"lv\":2,\"uid\":7}]}")
	Profile.load_now()
	check(Profile.bank == 10, "正常字段照读（%d）" % Profile.bank)
	check(Profile.collection.size() == 1 and GameData.card_id(Profile.collection[0]) == "no_such_card",
		"未知卡 id 也能读进来，不崩")

	# ---- 还原玩家真实的存档 ----
	if had_file:
		var out := FileAccess.open(Profile.SAVE_PATH, FileAccess.WRITE)
		if out != null:
			out.store_buffer(backup)
			out.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_PATH))
	if had_bak:
		var outb := FileAccess.open(Profile.SAVE_BAK, FileAccess.WRITE)
		if outb != null:
			outb.store_buffer(bak_backup)
			outb.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_BAK))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.SAVE_TMP))

	if fails == 0:
		print("\nALL PASS")
	else:
		print("\n%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
