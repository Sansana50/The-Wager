extends Control

const GameData = preload("res://scripts/game_data.gd")
const Combat = preload("res://scripts/combat.gd")
const Gambler = preload("res://scripts/gambler.gd")
const Profile = preload("res://scripts/profile.gd")
const CardView = preload("res://scripts/card_view.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const Overlays = preload("res://scripts/overlays.gd")
const Juice = preload("res://scripts/juice.gd")
const Settings = preload("res://scripts/settings.gd")
const SettingsPanel = preload("res://scripts/settings_panel.gd")
const TableFelt = preload("res://scripts/table_felt.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Tutorial = preload("res://scripts/tutorial.gd")
const TutorialBar = preload("res://scripts/tutorial_bar.gd")
const EnemyPortrait = preload("res://scripts/enemy_portrait.gd")
const Battle3DView = preload("res://scripts/battle3d_view.gd")

# ---------------- 配色 ----------------
const C_BG_TOP := Color("#12362A")
const C_BG_BOTTOM := Color("#060E0B")

# ---- 绘制层级 ----
# Godot 的 z_index 先按父链累加，再全局比较 —— 树里的先后顺序只在同 z 时才生效。
# 所以手牌 slot 的「右边压住左边」会让 slot 的 z 高过后面加的覆盖层，
# 出现「设置开着、手牌还浮在上面」的残留。凡是覆盖在牌桌之上的，都得显式给 z。
const Z_CARD_LIFTED := 100   # 抬起来的那张牌
const Z_TOOLTIP := 200       # 卡牌说明气泡
const Z_OVERLAY := 300       # 设置 / 撤离 / 战利品 / 选牌等整屏覆盖层
const C_PANEL := Color("#0E1A15")
const C_PANEL_EDGE := Color("#2C4438")
const C_GOLD := Color("#E0B453")
const C_GOLD_DIM := Color("#8C6A2A")
const C_TEXT := Color("#EDE4CF")
const C_TEXT_DIM := Color("#8F968C")
const C_DEALER := Color("#D2685A")
const C_DANGER := Color("#C0392B")
const C_OK := Color("#7ED8A0")     # 成功线以内（和押注卡片上的 90% 同一个绿）
const C_BAD := Color("#D2685A")    # 越过成功线

# ---- 骰子：01 → 结果，缓出计数（彩票摇奖那种，越来越慢）----
# 合计 1.8 秒。逐帧算「已经过了多久」而不是攒计时器，掉帧也不会把动画拖长。
const DICE_FADE_IN := 0.10
const DICE_ROLL := 1.20
const DICE_HOLD := 0.35
const DICE_FADE_OUT := 0.15
const DICE_SKIP_AFTER := 0.30      # 滚动这么久之后，点一下就直接落定

# ============================================================
#  v5：牌桌对决 + 天赋
#
#  流程：开局选 1 个天赋 → 打 3 桌 → 赢 2 场后再选 1 个
#  术语：chips=筹码、bankroll=本金（归零即破产）、insurance=保险
# ============================================================

var run_deck: Array = []
var run_hp := GameData.RUN_HP   # 本局当前血量（= 本金）。跨场保留，只有进新阶段才回满
var run_loot := 0            # 本局赢到的钱：离场才入袋，破产就没了
var run_loot_cards: Array = []  # 本局拿到的战利品卡：撤离才进收藏
var loot_choices: Array = []
var busts_this_fight := 0     # 本场战斗爆过几次牌（彩蛋「底牌」的条件）
var ace_taken := false        # 本局是否已经拿到过「底牌」（一局一次）
var stage_index := 0
var stage_fights: Array = []
var fight_index := 0
var run_augments: Array = []
var used_augments: Array = []
var _continues := 0          # 本局按过几次「继续」（加码用）
var _log_hold := false       # 演出期间先把日志攒起来
var _log_buffer: Array[String] = []
var _dice_rolling := false   # 骰子正在滚动（这期间点击 = 直接落定）
var _dice_skip := false
var _dice_start_ms := 0
var starter_choices: Array = []
var combat: Combat = null
var _loot_shown := 0
# 左侧「本局收益」浮条 + 右侧「牌组」小按钮（v6：让玩家随时知道这局挣了多少、手上有什么）
var loot_panel: VBoxContainer
var loot_value_label: Label
var loot_cards_label: Label
var deck_btn: Button
var _loot_display := 0.0
var _loot_tween: Tween

var selected_bet := 1
var input_locked := false

# ---- 教学局（只打一场，锁输入，6 幕）----
var tutorial := false
var tut_step := 0
var tut_bar = null
var _tut_dealer_dmg := 0   # 庄家刚才这一手实际打掉多少血（幕 5 的台词要用）
var ui_margin: MarginContainer
var cards: CardView = null
var juice = null
var _pulse_tweens: Array = []
var _preview_index := -1
var _preview_blocked := -1       # 打不了的牌：记住它，别每帧重试
var _preview_forced := false   # 截图用：跳过轮询，手动锁住预览
var overlays = null

# ---------- 手牌抬起（悬停时把卡从手牌里"抽"出来） ----------
# HBoxContainer 会覆写子节点的 position，所以每张卡外面套一层固定尺寸的 slot：
# 容器管 slot，卡片在 slot 里自由位移/缩放/倾斜，互不干扰。
const HAND_LIFT := 24.0        # 抬起多少像素
const HAND_CARD_SC := 0.85     # 手牌卡面缩放（1.0 = 200×279；0.85 ≈ 170×237）
const HAND_LIFT_SC := 1.25     # 放大到多少
const HAND_REVEAL := 0.62      # 叠放时每张牌露出多少（占卡宽）
const HAND_REVEAL_MIN := 0.30  # 牌多到放不下时，最多压到只露这么多
const HAND_FAN_DEG := 9.0      # 最边上那张的旋转角（°）
const HAND_ARC := 14.0         # 弧线高度：中间比两边高多少
const HAND_GAP := 6.0          # 牌堆底边离手牌区底部留多少
const HAND_SPREAD := 24.0      # 悬停时左右两边的牌各让开多少
const HAND_TILT_DEG := 4.0     # 跟手倾斜的最大角度
const HAND_TWEEN := 0.12       # 缓动时长（秒，会乘设置里的演出速度）
const HAND_SHADOW_ON := 20.0   # 抬起时的阴影大小
const HAND_SHADOW_OFF := 6.0   # 平时的阴影大小
var hand_slots: Array = []     # [{slot, card, style}]
var table_felt: Control = null  # 牌桌装饰层（手牌区的第一层，_refresh_hand 不能删它）
var view3d = null               # 3D 牌桌视图（Settings.battle3d 开 + 非 headless 时才创建）
var _battle3d_on := false       # 本局是否跑在 3D 牌桌模式
var _vpc3d: SubViewportContainer = null   # 3D 视口容器（2D HUD 全浮在它上面）
var _2d_dealer_panel: PanelContainer = null  # 3D 模式下隐藏的 2D 控件
var _2d_info_row: HBoxContainer = null
var _2d_mult_box: VBoxContainer = null
var _expand3d: Control = null  # 3D 模式下代替手牌区的占位（把押注行挤回屏幕底部）
var _hand_hover := -1
var _hand_tweens: Array = []

# ---------- 手感层用的「上一帧看得见的值」 ----------
# 战斗层是同步算完的，界面靠对比这些值才知道"刚刚发生了什么"
var _shown_mult := 1.0
var _display_mult := 1.0
var _mult_roll: Tween = null
var _shown_dealer_bank := -1
var _shown_dealer_max := -1
var _shown_player_bank := -1
var _shown_player_max := -1
var _shown_hand_size := -1
var _shown_dealer_hand := -1  # 3D 庄家牌区同步节流
var _ui_base := Vector2.INF
var _shake_tween: Tween = null
var _shot_delay := 0.8

# ---------- UI 引用 ----------
var header_label: Label
var loot_label: Label
var augment_label: Label
var dealer_name_label: Label
var dealer_bar: ProgressBar
var dealer_bar_text: Label
var dealer_bankroll_label: Label
var dealer_info_label: Label
var dealer_hand_row: HBoxContainer
var dealer_portrait_box: Control  # 敌人立绘（占位符 PNG / fallback），换对手时重建
var _shown_opp_id := ""
var current_opponent: Dictionary = {}   # combat 不存对手字典，UI 自己留一份（立绘/彩蛋判定用）
var log_box: RichTextLabel
var log_line: Label
var hand_row: Control   # 扇形手牌：位置由 _layout_hand() 算，不是容器布局
var bankroll_label: Label
var bankroll_bar: ProgressBar
var bankroll_bar_text: Label
var chips_label: Label
var multiplier_label: Label
var insurance_label: Label
var bet_hint_label: Label
var bet_cards: Array = []       # 三档押注的小卡片 [{panel, style, gain, rate, cum, hovered}]
var dice_box: VBoxContainer
var settings_panel: Control = null   # 局内打开的设置覆盖层
# 骰子动画期间冻结面板刷新。
# combat.play_card() 内部是同步 emit state_changed 的，等我们 await 骰子动画回来，
# 数值早就变了；不 freeze 的话「骰子还在滚」和「倍率已经涨上去」会同时出现 ——
# 等于把这一手的结果提前写在脸上。
var _ui_frozen := false
var dice_tray: PanelContainer
var dice_tens: Label
var dice_units: Label
var dice_result: Label
var end_turn_button: Button
var overlay: PanelContainer
var overlay_box: VBoxContainer


func _ready() -> void:
	Settings.ensure_loaded()
	Profile.enable_persistence()
	# 截图/调试：-- foil=off|on 覆盖卡面镭射开关（settings.cfg 里也有这一项）
	for _a in OS.get_cmdline_user_args():
		if str(_a).begins_with("foil="):
			var _lv := str(_a).substr(5)
			if Settings.FOIL_MODES.has(_lv):
				Settings.foil = _lv
	# 截图/调试：-- uiscale=small|normal|large 覆盖界面缩放（排查「画面糊」用）
	for _a in OS.get_cmdline_user_args():
		if str(_a).begins_with("uiscale="):
			var _uv := str(_a).substr(8)
			if Settings.UI_SCALES.has(_uv):
				Settings.ui_scale = _uv
	# apply_display 而不是 apply_scale：后者只管缩放，不会设窗口尺寸。
	# 从菜单进来时 menu._ready 已经调过 apply_display，这里是给「直接开 main.tscn」
	# 和截图脚本补上 —— 否则窗口大小预设只在走菜单时生效。
	if DisplayServer.get_name() != "headless":
		Settings.apply_display()
	# 截图/调试：-- battle3d=on 强制开 3D 牌桌（已退役，仅开发自拍用；正式版恒 2D）
	for _a in OS.get_cmdline_user_args():
		if str(_a) == "battle3d=on":
			Settings.battle3d = true
	# 窗口大小变了要重新套界面缩放（全屏 / 拖窗口 / 换显示器都走这里）
	if not get_tree().root.size_changed.is_connected(Settings.apply_scale):
		get_tree().root.size_changed.connect(Settings.apply_scale)
	cards = CardView.new(self)
	overlays = Overlays.new(self)
	juice = Juice.new()
	juice.name = "Juice"
	add_child(juice)
	_apply_theme()
	_build_ui()
	# 教学局：菜单点了「教学模式」就直接进剧本，跳过难度选择和配牌组
	var cli_args := OS.get_cmdline_user_args()
	if Profile.tutorial_request or _is_tutorial_shot(cli_args):
		Profile.tutorial_request = false
		_start_tutorial()
	else:
		_start_run()
	if _is_shot(cli_args):
		_capture_and_quit()
	elif cli_args.is_empty():
		_fade_in()


# 进入战斗的黑幕淡入（配合 menu._go 的淡出）
func _fade_in() -> void:
	var fade := ColorRect.new()
	fade.color = Color(0.015, 0.04, 0.03)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	var tw := fade.create_tween()
	tw.tween_property(fade, "modulate:a", 0.0, 0.25)
	tw.tween_callback(fade.queue_free)


# 开发用：截一张图然后退出（godot --path . -- shot）
## 任何 shot* 参数都是「截一张图就退出」的调试通道。
## 以前每个参数都要手写进一个超长 if，加一个漏一个，现在按前缀认。
func _is_shot(args: PackedStringArray) -> bool:
	for a in args:
		if str(a).begins_with("shot"):
			return true
	return false


## 教学局的三个截图参数：起始幕、推进到第 4 幕、结算页。
## 抽成一个函数是因为 _ready 的 shot-gate、模式选择、_capture_and_quit 三处都要判。
func _is_tutorial_shot(args: PackedStringArray) -> bool:
	return "shottutorial" in args or "shottutorial3" in args or "shottutorialend" in args


func _capture_and_quit() -> void:
	await get_tree().process_frame
	# 鼠标默认停在窗口正中，换分辨率后会正好压在中间那张手牌上，截图就带上悬停效果了。
	# 截图统一把鼠标挪到左上角，保证每次抓到的都是「静止状态」。
	Input.warp_mouse(Vector2(2, 2))
	var args := OS.get_cmdline_user_args()
	# 开局第一屏现在是难度档位：纯 shot 就截这一屏，
	# 其它截图场景都是「已经在打普通场」，所以先替玩家把档选掉。
	if not _is_shot(args):
		_on_mode_picked(Profile.mode)
	# 动画类截图必须先让界面真的渲染出来，否则抓到的是空白帧
	if "shotplay" in args or "shot3d" in args or "shotcash" in args or "shotdmg" in args or "shotdesc" in args or "shotdesc3" in args:
		await get_tree().create_timer(0.4).timeout
	# 动态卡面文案：同一手牌分别在押 1 / 押 3 两个档位下截图对比
	if "shotdesc" in args or "shotdesc3" in args:
		if starter_choices.size() > 0:
			_on_deck_selected(0)
		_on_augment_clicked("iron_grip")
		combat.player.hand = [
			GameData.make_card("press", 2, ""),
			GameData.make_card("moat", 2, ""),
			GameData.make_card("burn", 1, ""),
			GameData.make_card("chain", 1, ""),
			GameData.make_card("thin", 3, ""),
		]
		selected_bet = 3 if "shotdesc3" in args else 1
		_refresh_hand()
		_shot_delay = 0.25
	elif "shotaug" in args:
		if starter_choices.size() > 0:
			_on_deck_selected(0)
	elif "shotaug2" in args:
		# 天赋竖卡验证：先把池子里除两张转行外全部标记为已用，
		# 再选牌组 —— show_augment_select 在 _on_deck_selected 里同步弹出，
		# 顺序反了就来不及过滤，三选一里必然只剩 转行·穷途 / 转行·节奏
		used_augments = []
		for aid in GameData.augment_pool(Profile.mode):
			if aid != "to_poor" and aid != "to_tempo":
				used_augments.append(aid)
		if starter_choices.size() > 0:
			_on_deck_selected(0)
	elif "shotbattle" in args:
		if starter_choices.size() > 0:
			_on_deck_selected(0)
		_on_augment_clicked("iron_grip")
	elif "shottutorial" in args:
		# _ready 已经进了教学局第 0 幕，等呼吸动画起势再拍
		_shot_delay = 0.65
	elif "shottutorial3" in args:
		# 验证幕与幕的推进：押 1 → 打「压注」→ 打「加倍」，应停在第 4 幕（收手）
		select_bet(1)
		await get_tree().create_timer(0.15).timeout
		await _play_card_at(0)
		await _play_card_at(0)
		_shot_delay = 0.6
	elif "shottutorialend" in args:
		# 验证结算页：教学局打赢之后弹「教学完成」
		_tutorial_finish(true)
		_shot_delay = 0.6
	elif "shotinfo" in args:
		# 排查画面清晰度：把真实的窗口 / 内容缩放参数打出来
		var _w := get_window()
		print("WINDOW size=", _w.size,
			" content_scale_size=", _w.content_scale_size,
			" factor=", _w.content_scale_factor,
			" mode=", _w.content_scale_mode,
			" ui_scale=", Settings.ui_scale,
			" ui_base=", Settings.ui_base,
			" base=", Settings.base_for(_w.size.x, _w.size.y),
			" ui_factor=", Settings.ui_factor(),
			" screen=", DisplayServer.screen_get_size(),
			" screen_scale=", DisplayServer.screen_get_scale(),
			" final_transform=", _w.get_final_transform().get_scale())
		_shot_delay = 0.3
	elif "shotpreview" in args:
		if starter_choices.size() > 0:
			_on_deck_selected(0)
		_on_augment_clicked("iron_grip")
		selected_bet = 3
		_refresh_bar()
		_preview_forced = true
		_show_preview(0)
	elif "shotmany" in args:
		# 手牌很多时扇形要自动压紧，不能撑出屏幕
		if starter_choices.size() > 0:
			_on_deck_selected(0)
		_on_augment_clicked("iron_grip")
		var ids: Array = GameData.CARDS.keys()
		var made: Array = []
		for k in 9:
			made.append(GameData.make_card(ids[k % ids.size()]))
		combat.player.hand = made
		_preview_forced = true
		_refresh_hand()
	elif "shothover" in args:
		# 手牌抬起：手动把第 2 张抽出来，鼠标位置取它的左上象限（能看到跟手倾斜）
		if starter_choices.size() > 0:
			_on_deck_selected(0)
		_on_augment_clicked("iron_grip")
		await get_tree().create_timer(0.25).timeout
		_preview_forced = true
		if hand_slots.size() > 1:
			var r: Rect2 = (hand_slots[1]["slot"] as Control).get_global_rect()
			_set_hand_lift(1, r.position + Vector2(r.size.x * 0.22, r.size.y * 0.35))
			await get_tree().create_timer(0.45).timeout
	elif "shotloot" in args:
		if starter_choices.size() > 0:
			_on_deck_selected(0)
		_on_augment_clicked("iron_grip")
		_show_loot_select(true)
	elif "shotinst" in args:
		if starter_choices.size() > 0:
			_on_deck_selected(0)
		_on_augment_clicked("iron_grip")
		# 手动塞几张带等级 / 词条的卡，看卡面上的 badge
		combat.player.hand = [
			GameData.make_card("double", 2, ""),
			GameData.make_card("press", 1, "lone"),
			GameData.make_card("moat", 3, "relay"),
		]
		_refresh_ui()
	elif "shotover" in args:
		if starter_choices.size() > 0:
			_on_deck_selected(0)
		_on_augment_clicked("iron_grip")
		run_loot = 88
		overlays.show_game_over()
	elif "shotextract" in args:
		if starter_choices.size() > 0:
			_on_deck_selected(0)
		_on_augment_clicked("iron_grip")
		run_loot = 145
		Profile.bank = 180
		fight_index = 3
		overlays.show_extract()
	elif "shotcontinue" in args:
		# 撤离点按「继续 → 下一场」之后应该看到战斗，而不是还停在撤离点
		if starter_choices.size() > 0:
			_on_deck_selected(0)
		_on_augment_clicked("iron_grip")
		run_loot = 73
		fight_index = 3
		overlays.show_extract()
		_continue_run()
		_shot_delay = 0.35
	elif "shotabandon" in args:
		# 局内齿轮 → 设置 → 返回主页 → 确认框
		if starter_choices.size() > 0:
			_on_deck_selected(0)
		_on_augment_clicked("iron_grip")
		run_loot = 145
		_open_settings_overlay()
		_ask_abandon()
	elif "shotsettings" in args:
		# 局内设置覆盖层本身
		if starter_choices.size() > 0:
			_on_deck_selected(0)
		_on_augment_clicked("iron_grip")
		_open_settings_overlay()
	elif "shotdice" in args:
		# 骰子落定那一刻
		if starter_choices.size() > 0:
			_on_deck_selected(0)
		_on_augment_clicked("iron_grip")
		selected_bet = 3
		_refresh_bar()
		_play_card_at(0)
		_shot_delay = 1.62
	elif "shotportraittip" in args:
		# 悬停敌人头像 → 显示这个人的底细
		if starter_choices.size() > 0:
			_on_deck_selected(0)
		_on_augment_clicked("iron_grip")
		_refresh_bar()
		_on_portrait_hover(true)
		_shot_delay = 0.40
	elif "shotrundeck" in args:
		# 「牌组」按钮打开的当局卡组覆盖层
		if starter_choices.size() > 0:
			_on_deck_selected(0)
		_on_augment_clicked("iron_grip")
		run_loot = 47
		run_loot_cards = [GameData.make_card("press", 2, "")]
		_refresh_bar()
		_open_run_deck()
		_shot_delay = 0.45
	elif "shot3d" in args:
		# 3D 牌桌静止全景：等手牌烘焙完成再截
		if starter_choices.size() > 0:
			_on_deck_selected(0)
		_on_augment_clicked("iron_grip")
		selected_bet = 3
		_refresh_bar()
		_shot_delay = 1.2
	elif "shotplay" in args:
		# 出牌飞行：抓到卡片飞在半路的画面
		if starter_choices.size() > 0:
			_on_deck_selected(0)
		_on_augment_clicked("iron_grip")
		selected_bet = 3
		_refresh_bar()
		_play_card_at(0)
		_shot_delay = 0.13
	elif "shotcash" in args:
		# 收手结算：倍率已经换算成伤害的那一下
		if starter_choices.size() > 0:
			_on_deck_selected(0)
		_on_augment_clicked("iron_grip")
		_force_big_hand()
		selected_bet = 3
		_play_card_at(0)
		await get_tree().create_timer(0.5).timeout
		_on_end_turn_pressed()
		_shot_delay = 0.30
	elif "shotwindup" in args:
		# 庄家回合前摇：收手演出刚结束、血还没掉的那 0.35 秒
		if starter_choices.size() > 0:
			_on_deck_selected(0)
		_on_augment_clicked("iron_grip")
		_on_end_turn_pressed()
		_shot_delay = 0.95
	elif "shotdmg" in args:
		# 伤害落地：飘字 + 血条追赶
		if starter_choices.size() > 0:
			_on_deck_selected(0)
		_on_augment_clicked("iron_grip")
		_force_big_hand()
		selected_bet = 3
		_play_card_at(0)
		await get_tree().create_timer(0.5).timeout
		_on_end_turn_pressed()
		_shot_delay = 0.80
	await get_tree().create_timer(_shot_delay).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://shot.png")
	print("SHOT_SAVED:", ProjectSettings.globalize_path("user://shot.png"))
	get_tree().quit()


# 截图用：塞一手确定的牌，让收手演出的数字够大够好看
func _force_big_hand() -> void:
	if combat == null:
		return
	combat.player.hand = [
		GameData.make_card("press"),
		GameData.make_card("press"),
		GameData.make_card("press"),
	]
	combat.player.chips = 3
	# 截图要的是确定性：押 3 有 35% 概率爆，抓十次有三次抓不到想看的画面
	combat.player.can_bust = false
	_refresh_ui()


func _apply_theme() -> void:
	theme = UiTheme.build_theme()


# 这两个留在 main 里是因为它们带 main 的颜色语义；实现都转发给 ui_theme
func _make_box(bg: Color, border: Color, radius: int, border_w: int) -> StyleBoxFlat:
	return UiTheme.make_box(bg, border, radius, border_w)


# 一颗骰子（十面骰只显示一位数字）
func _make_die(parent: Control) -> Label:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(62, 62)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := _make_box(Color("#12201A"), C_GOLD_DIM, 12, 2)
	st.set_content_margin_all(4)
	panel.add_theme_stylebox_override("panel", st)
	parent.add_child(panel)

	var lbl := Label.new()
	lbl.text = "0"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 34)
	lbl.add_theme_color_override("font_color", C_GOLD)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(lbl)
	return lbl


# 血条：胶囊形状 + 条上叠一层数字。
# 圆角取条高的一半才是胶囊；固定 8px 在 22-24px 高的条上看起来是「切角方块」。
# 数字用「米白 + 黑描边」：条被填满时压在金色上、被打空时压在暗背景上，两种都要能读。
func _style_bar(bar: ProgressBar, fill_color: Color) -> Label:
	var r := int(round(maxf(bar.custom_minimum_size.y, 18.0) * 0.5))
	bar.add_theme_stylebox_override("fill", UiTheme.make_box(fill_color, Color(0, 0, 0, 0), r, 0))
	bar.add_theme_stylebox_override("background",
		UiTheme.make_box(Color(0, 0, 0, 0.5), Color(1, 1, 1, 0.06), r, 1))

	var l := Label.new()
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color(0.97, 0.95, 0.90))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 4)

	# 掉血时的「白色损失段」：盖在条上、数字下面，平时隐藏。
	# 失去的那一截先亮白，再随条一起缩短 —— 一眼看清这次掉了多少。
	var ghost := ColorRect.new()
	ghost.color = Color(1.0, 1.0, 1.0, 0.92)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.visible = false
	bar.add_child(ghost)
	bar.set_meta("ghost", ghost)

	bar.add_child(l)   # 数字最后加 = 画在 ghost 之上
	return l


# ------------------------------------------------------------
#  搭建界面
# ------------------------------------------------------------
func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiTheme.add_background(self)

	# ---- 3D 牌桌视图（正式版默认开；headless/测试与设置关闭时走 2D 经典界面）----
	# SubViewport 垫在最底，2D HUD（顶栏/日志/押注行/覆盖层）全浮在它上面。
	_battle3d_on = Settings.battle3d and DisplayServer.get_name() != "headless"
	if _battle3d_on:
		_vpc3d = SubViewportContainer.new()
		_vpc3d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_vpc3d.stretch = true
		add_child(_vpc3d)
		var vp := SubViewport.new()
		vp.size = Vector2i(1280, 720)
		vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		_vpc3d.add_child(vp)
		view3d = Battle3DView.new()
		vp.add_child(view3d)
		view3d.bell_pressed.connect(_on_end_turn_pressed)
		view3d.card_clicked.connect(_play_card_at)
		view3d.die_clicked.connect(_on_3d_die_clicked)

	var margin := MarginContainer.new()
	add_child(margin)
	ui_margin = margin
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 18)
	root.add_child(top_row)

	# 顶栏只是「你在第几局」的坐标，不是标题：15px 暗字，别抢倍率的戏。
	header_label = Label.new()
	header_label.add_theme_font_size_override("font_size", 16)
	header_label.add_theme_color_override("font_color", C_TEXT_DIM)
	top_row.add_child(header_label)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(top_spacer)

	# 天赋压成 12px 小标签，内容走 tooltip。
	augment_label = Label.new()
	augment_label.add_theme_font_size_override("font_size", 12)
	augment_label.add_theme_color_override("font_color", Color(0.66, 0.58, 0.86))
	augment_label.mouse_filter = Control.MOUSE_FILTER_STOP
	top_row.add_child(augment_label)

	# 「本局已获 / 银行」整个退出战斗界面：这两个数字在战斗中不改变任何决策，
	# 只有撤离、结算、当铺里才有意义。留一个不显示的实例，_refresh_bar 还在写它。
	loot_label = Label.new()
	loot_label.visible = false

	# 局内也能进设置（全局入口）。离开本局是设置里的另一个按钮，会先弹确认。
	var gear := Button.new()
	gear.text = "⚙"
	gear.tooltip_text = "设置"
	gear.custom_minimum_size = Vector2(44, 34)
	gear.add_theme_font_size_override("font_size", 20)
	gear.pressed.connect(_open_settings_overlay)
	top_row.add_child(gear)

	# ---- 庄家区 ----
	_2d_dealer_panel = PanelContainer.new()
	var dealer_style := StyleBoxFlat.new()
	dealer_style.bg_color = Color("#131A16")
	dealer_style.border_color = Color("#5A3630")
	dealer_style.set_border_width_all(2)
	dealer_style.set_corner_radius_all(14)
	dealer_style.set_content_margin_all(10)
	dealer_style.shadow_color = Color(0, 0, 0, 0.4)
	dealer_style.shadow_size = 8
	_2d_dealer_panel.add_theme_stylebox_override("panel", dealer_style)
	root.add_child(_2d_dealer_panel)

	# 立绘在左、信息在右：给每个敌人一张脸，玩家记得住对手
	var dealer_row := HBoxContainer.new()
	dealer_row.add_theme_constant_override("separation", 12)
	_2d_dealer_panel.add_child(dealer_row)

	dealer_portrait_box = Control.new()
	dealer_portrait_box.custom_minimum_size = Vector2(86, 114)   # 3:4 竖版
	dealer_row.add_child(dealer_portrait_box)

	var dealer_vb := VBoxContainer.new()
	dealer_vb.add_theme_constant_override("separation", 4)
	dealer_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dealer_row.add_child(dealer_vb)

	var dealer_top := HBoxContainer.new()
	dealer_top.add_theme_constant_override("separation", 12)
	dealer_vb.add_child(dealer_top)

	dealer_name_label = Label.new()
	dealer_name_label.add_theme_font_size_override("font_size", 18)
	dealer_name_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.62))
	dealer_top.add_child(dealer_name_label)

	dealer_bar = ProgressBar.new()
	dealer_bar.custom_minimum_size = Vector2(0, 22)
	dealer_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dealer_bar.show_percentage = false
	dealer_bar_text = _style_bar(dealer_bar, C_DEALER)
	dealer_top.add_child(dealer_bar)

	# 「筹码 / 下一手伤害」并进这一行：下一手能打多少是这张屏幕上第二重要的数字，
	# 不该和「筹码」一起缩在下面一行灰字里。名字+条+数字+信息 全在一行。
	dealer_info_label = Label.new()
	dealer_info_label.add_theme_font_size_override("font_size", 14)
	dealer_info_label.add_theme_color_override("font_color", Color(0.92, 0.78, 0.70))
	dealer_top.add_child(dealer_info_label)

	dealer_bankroll_label = Label.new()
	dealer_top.add_child(dealer_bankroll_label)

	dealer_hand_row = HBoxContainer.new()
	dealer_hand_row.add_theme_constant_override("separation", 8)
	dealer_vb.add_child(dealer_hand_row)

	# ---- 日志：单行 ticker ----
	# 原来是一个 90px 高的带框面板 + 滚动条，两行还在说同一件事
	# （「庄家收手 13 点伤害」/「你受到 13 点伤害」）。战斗里要看的只有「刚才发生了什么」，
	# 所以只留最新一行；完整记录在 log_box 里（不显示，给结算页和测试用）。
	log_box = RichTextLabel.new()
	log_box.bbcode_enabled = false
	log_box.visible = false
	add_child(log_box)
	log_box.custom_minimum_size = Vector2.ZERO

	log_line = Label.new()
	log_line.add_theme_font_size_override("font_size", 16)
	log_line.add_theme_color_override("font_color", C_TEXT_DIM)
	log_line.custom_minimum_size = Vector2(0, 20)
	log_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(log_line)

	# ---- 手牌（扇形：位置自己算，不用 HBoxContainer）----
	# 并排平铺看不出「捏在手里」的感觉，所以改成沿弧线叠放：
	# 容器只提供一块可用区域，每张牌的位置/旋转由 _layout_hand() 算。
	hand_row = Control.new()
	hand_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hand_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_row.resized.connect(_layout_hand)
	root.add_child(hand_row)
	# 牌桌（只是氛围）：垫在手牌区最底下，第一张牌叠上去之前就在
	table_felt = TableFelt.new()
	table_felt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_row.add_child(table_felt)
	table_felt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# ---- 3D 牌桌 / 手牌 ----
	# 铺满整个战斗界面、垫在所有 HUD 底下：桌面 + 手牌都在 3D 里，
	# 2D 的顶栏/对手面板/底栏照常盖在上面。

	# ---- 底部区 ----
	var bottom := PanelContainer.new()
	var bottom_style := StyleBoxFlat.new()
	bottom_style.bg_color = Color(0.04, 0.07, 0.06, 0.85)
	bottom_style.border_color = Color("#2A3D33")
	bottom_style.set_border_width_all(1)
	bottom_style.set_corner_radius_all(12)
	bottom_style.set_content_margin_all(10)
	bottom.add_theme_stylebox_override("panel", bottom_style)
	# 3D 模式的手牌区占位：手牌区隐藏后 VBox 没有 expand 控件，
	# 押注行会贴到顶栏下面去。这个透明 spacer 顶替手牌区的位置。
	_expand3d = Control.new()
	_expand3d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_expand3d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_expand3d.visible = false
	root.add_child(_expand3d)

	root.add_child(bottom)

	var bottom_vb := VBoxContainer.new()
	bottom_vb.add_theme_constant_override("separation", 8)
	bottom.add_child(bottom_vb)

	# ---- 信息区 ----
	_2d_info_row = HBoxContainer.new()
	var info_row: HBoxContainer = _2d_info_row
	info_row.add_theme_constant_override("separation", 16)
	bottom_vb.add_child(info_row)

	bankroll_label = Label.new()
	bankroll_label.add_theme_color_override("font_color", C_TEXT)
	info_row.add_child(bankroll_label)

	bankroll_bar = ProgressBar.new()
	bankroll_bar.custom_minimum_size = Vector2(260, 24)
	# 血条撑满中间，把 筹码 / 保险 推到右边 —— 底栏左半边不再是「一坨数字挤在左边」
	bankroll_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bankroll_bar.show_percentage = false
	bankroll_bar_text = _style_bar(bankroll_bar, C_GOLD)
	info_row.add_child(bankroll_bar)


	# ---- 操作区 ----
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	bottom_vb.add_child(action_row)

	# 「押注 / 成功率」两个说明标签已删：卡上就写着押几、成功率多少，
	# 标签每回合都占一行宽，删掉后三张卡能往左挪、每张更宽
	for i in range(1, GameData.MAX_BET + 1):
		action_row.add_child(_make_bet_card(i))

	bet_hint_label = Label.new()
	bet_hint_label.add_theme_font_size_override("font_size", 16)
	bet_hint_label.add_theme_color_override("font_color", Color(0.88, 0.82, 0.70))
	action_row.add_child(bet_hint_label)

	# 筹码 / 保险 跟着押注走：它们三个是同一个决定（押几、手里几张码），
	# 放到本金条那头会隔着大半个屏幕。上面那行只剩「本金」一根条，也不再挤。
	var info_gap := Control.new()
	info_gap.custom_minimum_size = Vector2(18, 0)
	action_row.add_child(info_gap)

	chips_label = Label.new()
	chips_label.add_theme_color_override("font_color", Color("#8FE0B0"))
	chips_label.add_theme_font_size_override("font_size", 18)
	chips_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	action_row.add_child(chips_label)

	insurance_label = Label.new()
	insurance_label.add_theme_color_override("font_color", Color("#88B4E8"))
	insurance_label.add_theme_font_size_override("font_size", 16)
	insurance_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	action_row.add_child(insurance_label)

	var action_spacer := Control.new()
	action_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_row.add_child(action_spacer)

	# ---- 焦点：倍率 ----
	# 屏幕上只有一个大数字，就是这个。伤害不写在它旁边，而是写在「收手」按钮上
	# —— 原来「倍率 ×N　兑现系数 0.x → 收手 N 伤害」挤在一行里，没有任何一个是重点。
	_2d_mult_box = VBoxContainer.new()
	var mult_box: VBoxContainer = _2d_mult_box
	mult_box.add_theme_constant_override("separation", -4)
	mult_box.alignment = BoxContainer.ALIGNMENT_CENTER
	action_row.add_child(mult_box)

	var mult_caption := Label.new()
	mult_caption.text = "倍率"
	mult_caption.add_theme_font_size_override("font_size", 12)
	mult_caption.add_theme_color_override("font_color", C_TEXT_DIM)
	mult_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mult_box.add_child(mult_caption)

	multiplier_label = Label.new()
	multiplier_label.text = "×1.0"
	multiplier_label.add_theme_color_override("font_color", C_GOLD)
	multiplier_label.add_theme_font_size_override("font_size", 46)
	multiplier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mult_box.add_child(multiplier_label)

	end_turn_button = Button.new()
	end_turn_button.text = "收手"
	end_turn_button.custom_minimum_size = Vector2(190, 56)
	end_turn_button.tooltip_text = "结束你的回合并把倍率结算成伤害。括号里是这一下会打出多少。"
	end_turn_button.add_theme_font_size_override("font_size", 20)
	end_turn_button.add_theme_stylebox_override("normal", _make_box(Color("#3A2F14"), C_GOLD_DIM, 10, 2))
	end_turn_button.add_theme_stylebox_override("hover", _make_box(Color("#54431A"), C_GOLD, 10, 2))
	end_turn_button.add_theme_stylebox_override("pressed", _make_box(Color("#6B5520"), C_GOLD, 10, 2))
	end_turn_button.add_theme_color_override("font_color", Color("#FFE9AE"))
	end_turn_button.add_theme_color_override("font_hover_color", Color("#FFF6D8"))
	end_turn_button.pressed.connect(_on_end_turn_pressed)
	action_row.add_child(end_turn_button)

	# ---- 本局收益（左侧浮条）----
	# 战斗中「这局挣了多少」只有在撤离时才结算，但那正是玩家最想知道的数字之一。
	# 放在手牌区左侧空白里，不占布局；数字变动滚动着走。
	loot_panel = VBoxContainer.new()
	loot_panel.add_theme_constant_override("separation", 0)
	loot_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(loot_panel)
	loot_panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	loot_panel.offset_left = 22
	loot_panel.offset_right = 186
	loot_panel.offset_top = -46
	loot_panel.offset_bottom = 46

	var loot_caption := Label.new()
	loot_caption.text = "本局收益"
	loot_caption.add_theme_font_size_override("font_size", 12)
	loot_caption.add_theme_color_override("font_color", C_TEXT_DIM)
	loot_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loot_panel.add_child(loot_caption)

	loot_value_label = Label.new()
	loot_value_label.text = "+0"
	loot_value_label.add_theme_font_size_override("font_size", 28)
	loot_value_label.add_theme_color_override("font_color", C_GOLD)
	loot_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loot_panel.add_child(loot_value_label)

	loot_cards_label = Label.new()
	loot_cards_label.text = "战利品 0 张"
	loot_cards_label.add_theme_font_size_override("font_size", 12)
	loot_cards_label.add_theme_color_override("font_color", Color("#8FE0B0"))
	loot_cards_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loot_panel.add_child(loot_cards_label)

	# ---- 牌组按钮（右侧浮钮）：随时看本局牌组 + 还没带出的战利品 ----
	deck_btn = Button.new()
	deck_btn.text = "牌组"
	deck_btn.tooltip_text = "本局牌组与战利品"
	deck_btn.custom_minimum_size = Vector2(78, 34)
	deck_btn.add_theme_font_size_override("font_size", 14)
	deck_btn.pressed.connect(_open_run_deck)
	add_child(deck_btn)
	deck_btn.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	deck_btn.offset_left = -100
	deck_btn.offset_right = -22
	deck_btn.offset_top = -17
	deck_btn.offset_bottom = 17

	# ---- 特效层（在手牌之上、遮罩层之下）----
	juice.setup(self)

	# ---- 音效（代码合成，播放池挂在本场景根上）----
	Sfx.setup(self)

	# ---- 骰子判定层（每次押注都掷一次，两个十位骰）----
	var dice_layer := CenterContainer.new()
	dice_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dice_layer.offset_top = -40.0      # 稍微上移，落在牌桌上
	dice_layer.offset_bottom = -40.0
	dice_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 手牌 slot 的 z 是 0..n（抬起来是 100），骰子托盘要压在手牌上面
	dice_layer.z_index = Z_TOOLTIP
	add_child(dice_layer)

	# 垫一块暗底，别让骰子糊在日志和手牌上
	dice_tray = PanelContainer.new()
	dice_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tray_style := _make_box(Color(0.03, 0.06, 0.05, 0.96), C_GOLD_DIM, 18, 2)
	tray_style.set_content_margin_all(14)
	dice_tray.add_theme_stylebox_override("panel", tray_style)
	dice_tray.visible = false
	dice_layer.add_child(dice_tray)

	dice_box = VBoxContainer.new()
	dice_box.add_theme_constant_override("separation", 6)
	dice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dice_tray.add_child(dice_box)

	var dice_row := HBoxContainer.new()
	dice_row.add_theme_constant_override("separation", 12)
	dice_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dice_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dice_box.add_child(dice_row)
	dice_tens = _make_die(dice_row)
	dice_units = _make_die(dice_row)

	dice_result = Label.new()
	dice_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dice_result.add_theme_font_size_override("font_size", 16)
	dice_result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dice_box.add_child(dice_result)

	# ---- 覆盖层 ----
	overlay = PanelContainer.new()
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ov_style := StyleBoxFlat.new()
	ov_style.bg_color = Color(0.02, 0.05, 0.04, 0.975)
	overlay.add_theme_stylebox_override("panel", ov_style)
	overlay.z_index = Z_OVERLAY          # 压过手牌（slot 的 z 有 0..n，抬起是 100）
	overlay.visible = false

	var center := CenterContainer.new()
	overlay.add_child(center)

	overlay_box = VBoxContainer.new()
	overlay_box.add_theme_constant_override("separation", 16)
	overlay_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(overlay_box)

	cards.build_tooltip()
	cards.tooltip.z_index = Z_TOOLTIP

	_apply_battle3d_mode()


# ---- 3D 牌桌模式开关：把 2D 战斗控件收起来，让 3D 视口接管 ----
# 保留：顶栏（阶段坐标+设置齿轮）、单行日志、押注卡三张+倍率提示+收手钮、
#       骰子托盘（判定演示）、覆盖层（战利品/结算）。
# 隐藏：庄家面板（立绘板代替）、手牌区（3D 手牌代替）、本金/筹码/保险行
#       （实体金币堆/筹码柱/保险堆代替）、倍率大数字（铜牌代替）、
#       左侧收益浮条（桌中战利品堆代替）、右侧牌组按钮（用户说 3D 模式不要）。
func _apply_battle3d_mode() -> void:
	if not _battle3d_on:
		return
	_2d_dealer_panel.visible = false
	if hand_row != null:
		hand_row.visible = false
	if _expand3d != null:
		_expand3d.visible = true   # 顶替手牌区的位置，押注行才能贴回屏幕底部
	_2d_info_row.visible = false
	_2d_mult_box.visible = false
	loot_panel.visible = false
	deck_btn.visible = false


# ---- 3D 骰子被点击：重演最近一次判定（没有押注过就不动）----
func _on_3d_die_clicked() -> void:
	if combat == null or combat.last_bet_chance < 0.0 or input_locked:
		return
	_dice_check(selected_bet)


# ------------------------------------------------------------
#  一局流程
# ------------------------------------------------------------
# ============================================================
#  教学局：六幕，每幕只放行一种操作
#
#  剧本在 tutorial.gd（纯数据 + 判定）。这里只做三件事：
#    1. 开一局特制的战斗：固定牌组、固定对手、第一手牌固定
#    2. 在每个操作入口放一道闸门 —— 这一步不该按的，按了只抖一下，不给过
#    3. 操作真的完成了才推进到下一幕
#  战斗逻辑一行没改：押注、骰子、出牌、收手、庄家回手全是真跑。
# ============================================================
func _start_tutorial() -> void:
	tutorial = true
	tut_step = 0
	_tut_dealer_dmg = 0
	ace_taken = true            # 教学局不给彩蛋，别让新手第一局就撞上金卡
	run_loot = 0
	run_loot_cards = []
	_loot_shown = 0
	stage_index = 0
	fight_index = 0
	stage_fights = []
	run_augments = []
	used_augments = []
	starter_choices = []
	_continues = 0
	run_hp = GameData.RUN_HP
	run_deck = GameData.normalize_deck(GameData.TUTORIAL_DECK)
	stage_fights = [GameData.TUTORIAL_OPPONENT.duplicate(true)]
	# 教学局不赌难度：进场不扣钱、输了不丢牌组
	Profile.mode = GameData.MODE_NORMAL
	_start_battle()
	_tut_deal()
	_tut_begin()


# 第一手牌固定成「压注 / 加倍 / 护盘」，之后抽牌堆全是压注。
# 这样第 2 幕说的「+1」和第 3 幕说的「×2」永远是真的。
func _tut_deal() -> void:
	if combat == null:
		return
	var p = combat.player
	p.hand.clear()
	p.hand.append(GameData.make_card("press", 1, ""))
	p.hand.append(GameData.make_card("double", 1, ""))
	p.hand.append(GameData.make_card("guard", 1, ""))
	p.draw_pile.clear()
	for i in 6:
		p.draw_pile.append(GameData.make_card("press", 1, ""))
	_refresh_hand()


func _tut_begin() -> void:
	if tut_bar != null:
		return
	tut_bar = TutorialBar.new()
	add_child(tut_bar)
	tut_bar.skipped.connect(_tut_skip)
	_tut_enter(0)


func _tut_enter(step: int) -> void:
	tut_step = step
	if tut_bar == null or combat == null:
		return
	tut_bar.show_step(step, Tutorial.line(step, _tut_ctx()), _tut_target(step))


# 台词里的数字全部现算 —— 说「×4」的时候战斗里的倍率就是 4
func _tut_ctx() -> Dictionary:
	var d := {
		"chance": 0.10, "chance2": 0.20, "chance3": 0.35,
		"mult": 1.0, "dmg": 0, "dealer_dmg": _tut_dealer_dmg,
	}
	if combat == null:
		return d
	var p = combat.player
	if p.bet_bust.size() >= 3:
		d["chance"] = p.bet_bust[0]
		d["chance2"] = p.bet_bust[1]
		d["chance3"] = p.bet_bust[2]
	d["mult"] = p.multiplier
	# 押注这一次给多少倍率（押 1/2/3 = +1/+3/+6），加倍就是把它的 2 倍
	var g: int = p.bet_gain(selected_bet)
	d["gain"] = g
	d["double_gain"] = int(round(float(g) * 2.0))
	d["dmg"] = combat.player_expected_cash()
	if _tut_dealer_dmg <= 0:
		d["dealer_dmg"] = combat.dealer_expected_cash()
	return d


# 这一幕该点亮哪个控件
func _tut_target(step: int) -> Control:
	if combat == null:
		return null
	match Tutorial.target(step):
		"bet":
			if bet_cards.size() > 0:
				return bet_cards[0]["panel"]
		"card":
			if hand_slots.size() > 0:
				return hand_slots[0]["slot"]
		"cash":
			return end_turn_button
	return null


# 手牌重建之后，高亮框要跟着挪到新手牌上
func _tut_retarget() -> void:
	if not tutorial or tut_bar == null:
		return
	tut_bar.set_target(_tut_target(tut_step))


func _tut_deny(msg: String) -> void:
	Sfx.play("deny")
	if juice != null:
		juice.pop_text(msg, get_viewport_rect().size * Vector2(0.5, 0.60), C_BAD, 20)


func _tut_skip() -> void:
	_tutorial_finish(false)


func _tutorial_finish(won: bool) -> void:
	tutorial = false
	input_locked = true
	if tut_bar != null:
		tut_bar.queue_free()
		tut_bar = null
	# 第一次打完才给钱：这是「读完教程的奖励」，不是刷钱的口子
	var gold := 0
	if won and Profile.first_time("tutorial_done"):
		gold = 50
		Profile.bank += gold
		Profile.save_now()
	overlays.show_tutorial_done(won, gold)


func _start_run() -> void:
	Profile.ensure_ready()
	Profile.unlock_pawn()   # 上一局掉进当铺的牌，从这一局开始可以赎回
	run_loot = 0
	run_loot_cards = []
	_loot_shown = 0
	stage_index = 0
	fight_index = 0
	stage_fights = []
	run_hp = GameData.RUN_HP
	run_augments = []
	used_augments = []
	starter_choices = []
	_continues = 0

	# 先选难度档位 —— 入场费、敌人强度和 6 场的组成都由它决定，
	# 所以扣钱和抽敌人要放到「选完之后」。
	_set_overlay_solid(true)   # 这时后面还没有战场，别透出那套空 UI
	overlays.show_mode_select()


func _on_mode_picked(id: String) -> void:
	# 钱不够就不许上桌 —— 以前是「把剩下的花光也算你入场」，等于破产了还能随便进
	if not _can_afford_mode(id):
		overlays.notice("银行不够：%s 要 %d 金，你现在只有 %d。" % [
			str(GameData.mode(id)["name"]), GameData.mode_fee(id), Profile.bank])
		return
	Profile.mode = id
	ace_taken = false   # 新的一局，彩蛋重新开放
	# 记住这张桌子，下次开局默认还站这儿
	if Settings.default_mode != id:
		Settings.default_mode = id
		Settings.save_to_disk()
	_pay_entry_fee()
	run_hp = GameData.RUN_HP
	stage_fights = GameData.pick_stage(0, Profile.mode)

	# 还没配过卡组 → 让新手先三选一；配过就直接用
	if Profile.ensure_deck_ready():
		run_deck = GameData.normalize_deck(Profile.active_deck)
		overlays.show_augment_select()
	else:
		overlays.show_deck_select()


# 入场费按档位扣（新手 0 / 普通 100 / 困难 233）。
# 入场费是成本，不是血量 —— 否则「困难入场费更贵」就等于「困难开局血更厚」。
# 银行不够 = 上不了这张桌子（新手场永远免费，所以永远还有地方可去）。
func _can_afford_mode(id: String) -> bool:
	return Profile.bank >= GameData.mode_fee(id)


func _pay_entry_fee() -> void:
	Profile.bank = maxi(0, Profile.bank - GameData.mode_fee(Profile.mode))
	Profile.save_now()


# 开局选档时后面还没有战场，把遮罩做成完全不透明，
# 免得透出底下那套还没开始战斗的空 UI。
func _set_overlay_solid(solid: bool) -> void:
	var st := overlay.get_theme_stylebox("panel") as StyleBoxFlat
	if st != null:
		st.bg_color.a = 1.0 if solid else 0.975


func _start_battle() -> void:
	# 开打之前一定没有遮罩 —— 撤离点/天赋/破产那一层必须收掉。
	# 之前漏了这一步：同一阶段里按「继续 → 下一场」时，战斗其实已经开始了，
	# 但撤离点还盖在上面，看起来就像按钮点了没反应。
	overlay.visible = false
	overlays.clear()
	_set_overlay_solid(false)

	# 牌组必须满 9 张才开打：强杀进程、中途改牌组都可能留下半副牌。
	# 这里再兜一次底 —— 宁可把玩家送回选牌组，也不让他拿 5 张牌进场。
	if run_deck.size() != Profile.MAX_DECK:
		if Profile.ensure_deck_ready():
			run_deck = GameData.normalize_deck(Profile.active_deck)
		if run_deck.size() != Profile.MAX_DECK:
			overlays.show_deck_select()
			return

	busts_this_fight = 0

	# 打完大 Boss 选"继续" → 自动进入下一阶段
	var new_stage := false
	while fight_index >= stage_fights.size():
		stage_index += 1
		stage_fights = GameData.pick_stage(stage_index, Profile.mode)
		fight_index = 0
		new_stage = true
	if new_stage:
		# 血量只在新阶段回满：同一阶段里连打 6 场，血是攒着用的
		run_hp = GameData.RUN_HP

	combat = Combat.new()
	combat.state_changed.connect(_refresh_ui)
	combat.message.connect(_on_combat_message)
	# 爆牌的演出和 continue_after_bust 现在由 _play_card_at 在骰子之后驱动，
	# 不再接 busted 信号 —— 否则闪屏会盖在还没落定的骰子上。
	combat.won.connect(_on_combat_won)
	combat.lost.connect(_on_combat_lost)
	combat.card_degraded.connect(_on_card_degraded)
	combat.busted.connect(_on_combat_busted)

	# 新的一场：手感层的「上一帧值」全部作废，否则会把满血当成本回合的加血
	_shown_mult = 1.0
	_display_mult = 1.0
	_shown_dealer_bank = -1
	_shown_dealer_max = -1
	_shown_player_bank = -1
	_shown_player_max = -1
	_shown_hand_size = -1
	_shown_dealer_hand = -1

	log_box.clear()
	_log_hold = false
	_log_buffer.clear()
	combat.setup(run_deck, run_hp, stage_fights[fight_index], run_augments, stage_index, GameData.RUN_HP)
	current_opponent = stage_fights[fight_index]   # combat 不存对手字典，UI 自己留一份

	# 3D 牌桌：换对手就换立绘板，并把数值全部同步给实体
	if view3d != null:
		view3d.set_enemy(GameData.opponent_id(current_opponent))
		view3d.sync_player_hp(combat.player.bankroll, combat.player.max_bankroll)
		view3d.sync_dealer_hp(combat.dealer.bankroll, combat.dealer.max_bankroll)
		view3d.sync_insurance(0)
		view3d.sync_chips(0)
		view3d.sync_loot(run_loot)
		view3d.set_multiplier(1.0)

	_refresh_ui()


# ------------------------------------------------------------
#  局内设置（覆盖层，不切场景 —— 切了这场就没了）
# ------------------------------------------------------------
func _open_settings_overlay() -> void:
	if input_locked or settings_panel != null:
		return
	input_locked = true
	_set_hand_lift(-1, Vector2.ZERO)      # 收手牌：不然鼠标停在牌上点齿轮，那张牌会一直抬着
	settings_panel = SettingsPanel.new()
	# 先 setup 再入树：_ready 会用空回调把界面建好，那样「关闭」按钮就不会出现
	settings_panel.setup(_close_settings, func() -> void: _ask_abandon())
	settings_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_panel.z_index = Z_OVERLAY
	add_child(settings_panel)


func _close_settings() -> void:
	if settings_panel != null:
		settings_panel.queue_free()
		settings_panel = null
	input_locked = false
	_refresh_ui()


func _ask_abandon() -> void:
	if settings_panel != null:
		settings_panel.visible = false
	_confirm_abandon()


# ------------------------------------------------------------
#  放弃本局（从设置里点「返回主页」）
# ------------------------------------------------------------
func _confirm_abandon() -> void:
	if overlay == null or overlays == null:
		return
	input_locked = true
	overlay.visible = true
	_set_overlay_solid(true)
	overlays.clear()
	var box := overlay_box

	var title := Label.new()
	title.text = "离 开 本 局？"
	UiTheme.style_title(title)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var body := Label.new()
	body.text = "这等于撤离失败：桌子上的 %d 金币和 %d 张战利品全部作废。\n%s" % [
		run_loot, run_loot_cards.size(),
		"通关记录和牌组都不受影响 —— 新手场不丢牌组。"
			if not GameData.mode_loses_deck(Profile.mode) or run_augments.has("policy")
			else "带进来的这副牌组会进当铺，下一局起可以赎回来。",
	]
	body.add_theme_font_size_override("font_size", 16)
	body.add_theme_color_override("font_color", Color(0.78, 0.78, 0.82))
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(body)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)

	var stay := Button.new()
	stay.text = "继续赌"
	stay.custom_minimum_size = Vector2(170, 50)
	stay.pressed.connect(_cancel_abandon)
	row.add_child(stay)

	var leave := Button.new()
	leave.text = "离开本局"
	leave.custom_minimum_size = Vector2(170, 50)
	leave.add_theme_stylebox_override("normal", _make_box(Color("#3A1E18"), Color("#8C3A2A"), 10, 2))
	leave.pressed.connect(_do_abandon)
	row.add_child(leave)


func _cancel_abandon() -> void:
	overlay.visible = false
	_set_overlay_solid(false)
	overlays.clear()
	if settings_panel != null:
		# 从设置里点出来的确认框：取消就回到设置，别把玩家踢回牌桌
		settings_panel.visible = true
	else:
		input_locked = false


func _do_abandon() -> void:
	_settle_abandon()
	get_tree().change_scene_to_file("res://menu.tscn")


# 只做结算、不切场景 —— 方便测
func _settle_abandon() -> void:
	# 撤离失败：桌上的钱和战利品作废，牌组按档位规则处理（保单可以豁免）
	run_loot = 0
	run_loot_cards = []
	run_deck = []
	if GameData.mode_loses_deck(Profile.mode) and not run_augments.has("policy"):
		Profile.pawn_active_deck()
	Profile.save_now()


# 这个位置打赢能拿多少金币（含难度档位的金币倍率 + 加码的复利）
func _loot_of_slot(i: int) -> int:
	if i < 0 or i >= stage_fights.size():
		return 0
	var mult := float(GameData.mode(Profile.mode)["gold_mult"])
	if run_augments.has("raise"):
		# 每继续一次 ×1.25（复利）：越往下走，每一场都更值钱
		mult *= pow(1.25, float(_continues))
	return GameData.loot_for_enemy(stage_fights[i], i, mult)


func _on_combat_won() -> void:
	# 教学局赢了就结束：不进撤离点、不算战利品、不发彩蛋
	if tutorial:
		_tutorial_finish(true)
		return
	# 把这一场剩下的血带到下一场（没进新阶段就不回满）
	run_hp = maxi(1, combat.player.bankroll)
	run_loot += _loot_of_slot(fight_index)
	var was_boss := GameData.is_boss_slot(fight_index)
	var kind := GameData.slot_kind(fight_index)
	fight_index += 1
	# 彩蛋「底牌」：零爆牌击败 庄家·本尊。
	# 用对手 id 判，而不是「本阶段最后一场」——大 Boss 位不一定随机到本尊。
	if GameData.ace_condition(GameData.opponent_id(current_opponent), busts_this_fight) \
			and not ace_taken:
		_grant_ace()
	if was_boss:
		# 只有 Boss 掉卡：先挑战利品，再去撤离点
		_show_loot_select(kind == "bigboss")
	else:
		_start_battle()


func _on_combat_busted() -> void:
	busts_this_fight += 1


# 彩蛋「底牌」：庄家把底牌留在了桌上
func _grant_ace() -> void:
	ace_taken = true
	var ace := GameData.make_card("ace", 3, "")
	run_loot_cards.append(ace)   # 也是战利品：撤离成功才进收藏
	combat.message.emit("庄家把底牌留在了桌上 —— 你得到了「底牌」。")
	Sfx.play("cash")
	juice.pop_text("庄家把底牌留在了桌上", get_viewport_rect().size * Vector2(0.5, 0.42),
		juice.C_GOLD, 34)


# ------------------------------------------------------------
#  战利品：Boss 战后三选一
# ------------------------------------------------------------
func _show_loot_select(big_boss: bool) -> void:
	loot_choices = []
	if "shotloot" in OS.get_cmdline_user_args():
		# 截图用：固定三张不同稀有度/流派的卡，方便一次看清 3D 卡在三种底色下的表现
		loot_choices = [
			GameData.make_card("press", 1, ""),
			GameData.make_card("guard", 1, "tight"),
			GameData.make_card("double", 2, ""),
		]
		overlays.show_loot_select(loot_choices)
		return
	for i in GameData.LOOT_CHOICES:
		# 大 Boss 保底至少一张带词条；卡名按这一局牌组的流派加权；阶段越深质量越好
		loot_choices.append(GameData.roll_loot_card(
			big_boss and i == 0, Profile.mode, run_deck, stage_index))
	overlays.show_loot_select(loot_choices)


func _on_loot_picked(index: int) -> void:
	if index < 0 or index >= loot_choices.size():
		return
	var card: Dictionary = loot_choices[index]
	run_loot_cards.append(card)
	# 战利品只在撤离成功那一刻才真正归你（_do_extract 里进收藏）。
	# 以前这里顺手塞进 run_deck，等于战利品当场就能用 —— 那是白送的。
	overlays.show_extract()


func _skip_loot() -> void:
	overlays.show_extract()


func _on_combat_lost() -> void:
	Sfx.play("lose")
	# 教学局输了也不结算 —— 新手不该在学规则的时候掉钱
	if tutorial:
		_tutorial_finish(false)
		return
	# 战利品三档都留不住：它本来就只在「撤离成功」那一刻才真正归你
	run_loot_cards = []
	# 新手场是唯一的例外：输了只是这一局白打，牌组还在。
	# 这是它存在的全部理由 —— 让你能拿新牌组去试，而不用赌上它。
	if GameData.mode_loses_deck(Profile.mode):
		if run_augments.has("policy"):
			# 保单：这一局输了也不丢牌组（战利品照样丢）
			pass
		else:
			# 不是删除：牌组进当铺，下一局起可以按身价的 60% 赎回来
			Profile.pawn_active_deck()
	Profile.save_now()
	overlays.show_game_over()


# 日志可以和演出错开：骰子还在翻滚时先把话憋住，
# 否则「你押 3 → 爆了」会先于骰子落定出现在日志里，等于剧透。
func _on_combat_message(text: String) -> void:
	if not Settings.log_allows(text):
		return
	if _log_hold:
		_log_buffer.append(text)
		return
	if log_box != null:
		log_box.append_text(text + "\n")
	_show_log_line(text)


func _flush_log() -> void:
	if log_box == null:
		_log_buffer.clear()
		return
	var last := ""
	for line in _log_buffer:
		log_box.append_text(str(line) + "\n")
		last = str(line)
	_log_buffer.clear()
	if last != "":
		_show_log_line(last)


# 单行 ticker：只显示最新一条。关键事件（爆牌 / 收手 / 腐蚀 / 破产）换成醒目色，
# 平铺直叙的小事保持暗灰 —— 不然每一行都在喊，等于没人喊。
func _show_log_line(text: String) -> void:
	if log_line == null:
		return
	# 「—— 第 N 回合 ——」这种分隔行只在完整日志里有意义，ticker 上留给事件
	if text.begins_with("——"):
		return
	log_line.text = text
	var col := C_TEXT_DIM
	for key in ["爆", "收手", "腐蚀", "破产", "赢下", "撤离"]:
		if text.contains(key):
			col = Color(0.92, 0.80, 0.56) if key != "爆" else Color(0.92, 0.48, 0.42)
			break
	log_line.add_theme_color_override("font_color", col)


# 腐蚀者降了某张牌的等级 —— 本局牌组跟着改，这场之后也不会恢复。
# 收藏里那张牌不受影响：撤离之后牌组复原。
func _on_card_degraded(uid: int, new_lv: int) -> void:
	for c in run_deck:
		if GameData.card_uid(c) == uid:
			c["lv"] = new_lv


# ------------------------------------------------------------
#  爆牌反馈：让玩家看见发生了什么
# ------------------------------------------------------------

func _flash(color: Color) -> void:
	var rect := ColorRect.new()
	rect.color = Color(color.r, color.g, color.b, 0.0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tw := create_tween()
	tw.tween_property(rect, "color:a", 0.45, 0.06)
	tw.tween_property(rect, "color:a", 0.0, 0.5)
	tw.tween_callback(rect.queue_free)


func _big_text(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 76)
	label.add_theme_color_override("font_color", Color("#FF6B5A"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	label.pivot_offset = Vector2(120, 50)
	label.modulate.a = 0.0
	label.scale = Vector2(0.6, 0.6)

	var tw := create_tween()
	tw.tween_property(label, "modulate:a", 1.0, 0.1)
	tw.parallel().tween_property(label, "scale", Vector2.ONE, 0.28)
	tw.tween_interval(0.3)
	tw.tween_property(label, "modulate:a", 0.0, 0.3)
	tw.tween_callback(label.queue_free)


# 金币增加时闪一下，让玩家注意到右上角的数字在涨
func _pop_loot() -> void:
	if loot_label == null:
		return
	loot_label.modulate = Color(1.8, 1.8, 1.8)
	var tw := create_tween()
	tw.tween_property(loot_label, "modulate", Color.WHITE, 0.45)


# 左侧「本局收益」：数字从旧值滚到新值（0.55 秒），再弹一下。
# 直接改字会像「跳变」——从 +88 跳到 +145 玩家根本看不见中间过程。
func _refresh_loot_panel() -> void:
	if loot_value_label == null:
		return
	var target := float(run_loot)
	if absf(target - _loot_display) > 0.01:
		if _loot_tween != null and _loot_tween.is_valid():
			_loot_tween.kill()
		_loot_tween = create_tween()
		_loot_tween.tween_method(_set_loot_display, _loot_display, target, 0.55) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		juice.punch(loot_value_label, 1.22, 0.3)
		_loot_display = target
	loot_cards_label.text = "战利品 %d 张" % run_loot_cards.size()
	if view3d != null:
		view3d.sync_loot(run_loot)


func _set_loot_display(v: float) -> void:
	if loot_value_label != null:
		loot_value_label.text = "+%d" % int(round(v))


func _open_run_deck() -> void:
	if overlays == null or input_locked:
		return
	input_locked = true
	_set_hand_lift(-1, Vector2.ZERO)
	overlays.show_run_deck(run_deck, run_loot_cards, run_loot, run_hp)


func _show_run_card(card: Dictionary) -> void:
	if overlays == null:
		return
	overlays.show_run_card(card)


func _close_run_deck() -> void:
	overlays.clear()
	overlay.visible = false
	input_locked = false
	_refresh_ui()


func _shake(amount := 10.0) -> void:
	if ui_margin == null:
		return
	# 只记一次基准位置：连续震两次时如果各自捕获当前偏移，界面会越震越歪
	if _ui_base == Vector2.INF:
		_ui_base = ui_margin.position
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	ui_margin.position = _ui_base

	var a := amount
	var base := _ui_base
	var tw := create_tween()
	tw.tween_property(ui_margin, "position", base + Vector2(a, 0), 0.04)
	tw.tween_property(ui_margin, "position", base + Vector2(-a * 0.9, a * 0.3), 0.04)
	tw.tween_property(ui_margin, "position", base + Vector2(a * 0.7, -a * 0.3), 0.04)
	tw.tween_property(ui_margin, "position", base + Vector2(-a * 0.5, a * 0.2), 0.04)
	tw.tween_property(ui_margin, "position", base, 0.05)
	_shake_tween = tw


# ------------------------------------------------------------
#  刷新界面
# ------------------------------------------------------------
func _refresh_ui() -> void:
	if _ui_frozen:
		# 骰子还在滚：这一帧不刷，等 _play_card_at 演完再一次性刷出来
		return
	_refresh_bar()
	if combat == null:
		return
	_refresh_hand()


# 只刷数值条，不碰手牌 —— 悬停预览用它，否则拆手牌会让鼠标底下的卡被销毁
func _refresh_bar() -> void:
	if combat == null:
		return
	_cancel_pulse()

	var kind := GameData.slot_kind(fight_index)
	var kind_name := "普通局"
	if kind == "miniboss":
		kind_name = "小 Boss"
	elif kind == "bigboss":
		kind_name = "大 Boss"
	if tutorial:
		header_label.text = "教学局 · 回合 %d" % combat.round_index
	else:
		header_label.text = "第 %d 阶段 · %d/%d 场（%s） · 回合 %d" % [
			stage_index + 1, fight_index + 1, stage_fights.size(), kind_name, combat.round_index,
		]

	var names: Array[String] = []
	for id in run_augments:
		names.append(str(GameData.AUGMENTS[id]["name"]))
	augment_label.text = "天赋 %d" % names.size()
	augment_label.tooltip_text = "、".join(names) if names.size() > 0 else "本局还没有天赋"

	loot_label.text = "本局已获 +%d　｜　银行 %d" % [run_loot, Profile.bank]
	if run_loot != _loot_shown:
		_loot_shown = run_loot
		_pop_loot()
	_refresh_loot_panel()

	dealer_name_label.text = combat.dealer.display_name
	_update_dealer_portrait()
	_refresh_dealer_hp()
	dealer_bankroll_label.text = "本金 %d/%d" % [combat.dealer.bankroll, combat.dealer.max_bankroll]
	if dealer_bar_text != null:
		dealer_bar_text.text = "%d / %d" % [combat.dealer.bankroll, combat.dealer.max_bankroll]

	# 庄家这一行只留「他手上有多少筹码」和「下一手能打多少」。
	# 下一手能打多少是这张屏幕上第二重要的数字（决定这一回合敢不敢押），
	# 所以它跟名字、血条排在同一行，不缩到下面。
	var di := "筹码 %d · 下一手 %d" % [
		combat.dealer.chips, combat.dealer_expected_cash(),
	]
	if combat.dealer.insurance > 0:
		di += " · 保险 %d" % combat.dealer.insurance
	dealer_info_label.text = di

	for child in dealer_hand_row.get_children():
		dealer_hand_row.remove_child(child)
		child.queue_free()
	cards.hide_tooltip()
	for card in combat.dealer.hand:
		dealer_hand_row.add_child(cards.make_mini(card))
	if view3d != null and combat.dealer.hand.size() != _shown_dealer_hand:
		_shown_dealer_hand = combat.dealer.hand.size()
		view3d.set_dealer_hand(combat.dealer.hand)

	bankroll_label.text = "本金 %d/%d" % [combat.player.bankroll, combat.player.max_bankroll]
	if bankroll_bar_text != null:
		bankroll_bar_text.text = "%d / %d" % [combat.player.bankroll, combat.player.max_bankroll]
	_refresh_player_hp()
	chips_label.text = "筹码 %d / %d" % [combat.player.chips, combat.player.chip_cap]
	insurance_label.text = "保险 %d" % combat.player.insurance

	# 3D 牌桌：把 2D 数字同步给实体堆
	if view3d != null:
		view3d.sync_player_hp(combat.player.bankroll, combat.player.max_bankroll)
		view3d.sync_dealer_hp(combat.dealer.bankroll, combat.dealer.max_bankroll)
		view3d.sync_insurance(combat.player.insurance)
		view3d.sync_chips(combat.player.chips)

	_refresh_multiplier_display()
	bet_hint_label.text = ""

	end_turn_button.disabled = combat.finished or not combat.player_turn_active or input_locked
	_refresh_bet_cards()


# ------------------------------------------------------------
#  手感：战斗层是同步算完的，靠对比「上一帧看得见的值」才知道刚发生了什么
# ------------------------------------------------------------
func _bar_center(c: Control) -> Vector2:
	if c == null or not is_instance_valid(c):
		return Vector2.ZERO
	return c.global_position + c.size * 0.5


# 庄家掉血：先弹数字，血条延迟 0.14 秒再追上来 —— 有延迟才疼
func _update_dealer_portrait() -> void:
	# 敌人立绘：assets/enemies/<id>.png（占位符）；没有图就画简易占位。
	# 只在「换了对手」时重建一次，回合刷新不会闪。
	if combat == null or dealer_portrait_box == null:
		return
	var id := GameData.opponent_id(current_opponent)
	if id == _shown_opp_id:
		return
	_shown_opp_id = id
	for child in dealer_portrait_box.get_children():
		dealer_portrait_box.remove_child(child)
		child.queue_free()
	# 立绘统一走 make_portrait：有图带圆角蒙版，没图回退到色框占位
	var face: Control = EnemyPortrait.make_portrait(current_opponent, 86.0, 114.0, 10.0)
	if face is TextureRect:
		(face as TextureRect).size_flags_vertical = Control.SIZE_EXPAND_FILL
	dealer_portrait_box.add_child(face)
	# 鼠标停在脸上能读这个人是谁：名字 + 一句话 + 硬指标（会爆 / 押几 / 本金）
	dealer_portrait_box.mouse_filter = Control.MOUSE_FILTER_STOP
	if not dealer_portrait_box.mouse_entered.is_connected(_on_portrait_hover):
		dealer_portrait_box.mouse_entered.connect(_on_portrait_hover.bind(true))
		dealer_portrait_box.mouse_exited.connect(_on_portrait_hover.bind(false))


func _on_portrait_hover(on: bool) -> void:
	if cards == null:
		return
	if not on:
		cards.hide_tooltip()
		return
	cards.show_tooltip(EnemyPortrait.describe(current_opponent))


# 掉血演出：把「刚失去的那一截」铺成白色，再跟着条一起缩短到 0。
# from / to 都是 0..1 的比例。白色段固定在 [to, from]，右边界随条退，
# 看起来就是「金色的条把白色吃掉」。
func _hp_ghost(bar: ProgressBar, from_ratio: float, to_ratio: float) -> void:
	if bar == null or not is_instance_valid(bar):
		return
	var ghost := bar.get_meta("ghost", null) as ColorRect
	if ghost == null or bar.size.x <= 1.0:
		return
	var lost := maxf(from_ratio - to_ratio, 0.0)
	if lost <= 0.001:
		return
	var w := bar.size.x
	ghost.visible = true
	ghost.position = Vector2(w * to_ratio, 0.0)
	ghost.size = Vector2(w * lost, bar.size.y)
	var tw := create_tween()
	tw.tween_property(ghost, "size:x", 0.0, Settings.t(0.30)) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: ghost.visible = false)


func _ghost_dealer() -> void:
	var mx := maxf(float(dealer_bar.max_value), 1.0)
	_hp_ghost(dealer_bar, float(_shown_dealer_bank) / mx, float(combat.dealer.bankroll) / mx)


func _ghost_player() -> void:
	var mx := maxf(float(bankroll_bar.max_value), 1.0)
	_hp_ghost(bankroll_bar, float(_shown_player_bank) / mx, float(combat.player.bankroll) / mx)


func _refresh_dealer_hp() -> void:
	var hp: int = combat.dealer.bankroll
	var maxhp: int = combat.dealer.max_bankroll
	dealer_bar.max_value = maxhp
	# 换了敌人 / 回满 / 第一帧：直接对齐，不做动画
	if maxhp != _shown_dealer_max or _shown_dealer_bank < 0 or hp > _shown_dealer_bank:
		juice.stop_bar_tween(dealer_bar)   # 杀掉上一场残留的「掉到 0」补间
		dealer_bar.value = hp
		_shown_dealer_bank = hp
		_shown_dealer_max = maxhp
		return
	if hp < _shown_dealer_bank:
		var lost: int = _shown_dealer_bank - hp
		dealer_bar.value = _shown_dealer_bank
		_ghost_dealer()
		juice.pop_text("-%d" % lost, _bar_center(dealer_bar), juice.C_DMG, 30)
		juice.catch_up_bar(dealer_bar, float(hp))
		_shake(6.0)
	_shown_dealer_bank = hp
	_shown_dealer_max = maxhp


func _refresh_player_hp() -> void:
	var hp: int = combat.player.bankroll
	var maxhp: int = combat.player.max_bankroll
	bankroll_bar.max_value = maxhp
	if maxhp != _shown_player_max or _shown_player_bank < 0 or hp > _shown_player_bank:
		juice.stop_bar_tween(bankroll_bar)
		bankroll_bar.value = hp
		_shown_player_bank = hp
		_shown_player_max = maxhp
		return
	if hp < _shown_player_bank:
		var lost: int = _shown_player_bank - hp
		bankroll_bar.value = _shown_player_bank
		_ghost_player()
		Sfx.play("hit")
		juice.pop_text("-%d" % lost, _bar_center(bankroll_bar), juice.C_DMG, 30)
		juice.catch_up_bar(bankroll_bar, float(hp))
	_shown_player_bank = hp
	_shown_player_max = maxhp


# 焦点只有一个：这一回合攒起来的倍率。
# 伤害不再写成「→ 收手 N 伤害」挤在倍率后面，而是挂到「收手」按钮上（括号里）。
func _apply_mult_text(m: float) -> void:
	if combat == null:
		return
	multiplier_label.text = "×%.1f" % m
	multiplier_label.add_theme_color_override("font_color", juice.mult_color(m))
	if view3d != null:
		view3d.set_multiplier(m)
	if end_turn_button != null:
		# 倍率还是 1.0 的时候括号里是 0，反而像个错字 —— 没伤害就只写「收手」
		var dmg := _damage_at(m)
		end_turn_button.text = "收手（%d）" % dmg if dmg > 0 else "收手"


# 这一下能打出多少伤害。传 -1 就用当前倍率。
# 深口袋会额外乘一个伤害乘区，必须一起算，否则界面和真实伤害对不上。
func _damage_at(m: float) -> int:
	if combat == null:
		return 0
	var mm: float = combat.player.multiplier if m < 0.0 else m
	return int(round(combat.player_cash_factor() * mm * mm * combat.player.damage_mult))


func _kill_mult_roll() -> void:
	if _mult_roll != null and _mult_roll.is_valid():
		_mult_roll.kill()
	_mult_roll = null


func _refresh_multiplier_display() -> void:
	var m: float = combat.player.multiplier

	# 模型值没变：补写文本。但如果滚动还在跑就别打断它，否则会闪一下
	if absf(m - _shown_mult) < 0.001:
		if _mult_roll != null and _mult_roll.is_valid() and _mult_roll.is_running():
			return
		_display_mult = m
		_apply_mult_text(m)
		return

	var gained := m > _shown_mult
	_shown_mult = m
	_kill_mult_roll()

	# 倍率回落（爆牌归 1）：爆牌有自己的演出，这里直接对齐，别抢戏
	if not gained:
		_display_mult = m
		_apply_mult_text(m)
		return

	# 倍率上涨：数字滚上去 + 飘一个 +X + 颜色变热，让玩家看见压力在涨
	var from := _display_mult
	# 从大号倍率左侧起飘：正上方是本金条，会糊在血条上
	var anchor := _bar_center(multiplier_label) + Vector2(-64, -6)
	juice.pop_text("+%.1f" % (m - from), anchor, juice.C_GAIN, 24, -30.0)
	juice.kick(multiplier_label, 1.08)

	var tw := create_tween()
	_mult_roll = tw
	tw.tween_method(func(v: float) -> void:
		_display_mult = v
		_apply_mult_text(v)
	, from, m, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_display_mult = m
		_apply_mult_text(m)
		_mult_roll = null
		# 数字落到终点的那一下「顶」一下 —— 匀速滚动看不出「涨了」，回弹才看得出
		juice.punch(multiplier_label, 1.16)
	)


func _refresh_hand() -> void:
	_preview_index = -1
	_preview_blocked = -1
	_cancel_hand_lift()
	hand_slots.clear()
	for child in hand_row.get_children():
		if child == table_felt:
			continue      # 牌桌是背景，不是手牌
		hand_row.remove_child(child)
		child.queue_free()
	var can_act: bool = combat.player_turn_active and not combat.finished and not input_locked
	for i in combat.player.hand.size():
		var card: Dictionary = combat.player.hand[i]
		# 预览不靠鼠标信号驱动（enter/exit 的到达顺序不可靠），改成每帧轮询，见 _process
		# 战斗手牌传动态文案：按当前押注档位把公式换成数字（desc_at_bet）
		# 战斗手牌传动态文案：按当前押注档位把公式换成数字（desc_at_bet）
		var widget := cards.make_card(card, _play_card_at.bind(i), Callable(), HAND_CARD_SC, GameData.desc_at_bet(card, selected_bet))
		widget.position = Vector2.ZERO
		widget.size = widget.custom_minimum_size

		# slot：扇形布局的落位框。卡片在 slot 里自由位移/缩放/倾斜，
		# 摆位（叠放、弧度、旋转）由 _layout_hand() 统一算。
		var slot := Control.new()
		slot.custom_minimum_size = widget.custom_minimum_size
		slot.size = widget.custom_minimum_size
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(widget)
		if not can_act or (combat.player.chips < 1 and not combat.player.next_free):
			# 灰掉画在 slot 上：juice.settle 会按 modulate.a 跳过灰牌，画的层级要统一
			slot.modulate = Color(1, 1, 1, 0.45)
		hand_row.add_child(slot)
		hand_slots.append({
			"slot": slot,
			"card": widget,
			"style": widget.get_meta("card_style", null),
		})

	_layout_hand()

	# 3D 牌桌：同一份手牌 + 动态文案交给 3D 层（烘焙是异步的，内部有代号防交错）
	if view3d != null:
		var cards3d: Array = []
		var descs3d: Array = []
		for i in combat.player.hand.size():
			cards3d.append(combat.player.hand[i])
			descs3d.append(GameData.desc_at_bet(combat.player.hand[i], selected_bet))
		view3d.set_hand(cards3d, descs3d)

	# 手牌张数变了才做落位淡入：否则每次刷新整排手牌都在闪
	if combat.player.hand.size() != _shown_hand_size:
		# 变多 = 新回合抽牌；变少 = 刚打出去一张（出牌音在 _play_card_at 里放过了）
		if combat.player.hand.size() > _shown_hand_size:
			Sfx.play("draw")
		_shown_hand_size = combat.player.hand.size()
		var slots := []
		for s in hand_slots:
			slots.append(s["slot"])
		juice.settle(slots)

	# 教学：手牌重建后高亮框要指向新的第一张
	_tut_retarget()


# ------------------------------------------------------------
#  扇形手牌：把 slots 摆成一手扑克牌
#
#  叠放（每张只露一截）+ 弧度（中间高两边低）+ 旋转（越靠边越斜）。
#  牌多到放不下时自动压紧，最紧到只露 HAND_REVEAL_MIN。
# ------------------------------------------------------------
func _layout_hand() -> void:
	if hand_row == null or hand_slots.is_empty():
		return
	var n := hand_slots.size()
	var first := hand_slots[0]["card"] as Control
	if first == null:
		return
	var cw := first.custom_minimum_size.x
	var ch := first.custom_minimum_size.y
	var avail := maxf(hand_row.size.x, cw + 1.0)

	# 叠放间距：默认露出 62%，放不下就压紧
	var step := cw * HAND_REVEAL
	if n > 1:
		var fit := (avail - cw - 16.0) / float(n - 1)
		step = clampf(minf(step, fit), cw * HAND_REVEAL_MIN, cw * HAND_REVEAL)

	var total := cw + step * float(n - 1)
	var start_x := (avail - total) * 0.5
	# 底边贴着牌堆底部（而不是垂直居中）：手牌是「捏在手里」的，
	# 底边该落在手的位置，中间的牌再靠弧度往上升。
	var base_y := hand_row.size.y - ch - HAND_GAP

	# 每张之间的旋转步长：让最边上那张落在 ±HAND_FAN_DEG
	var per := 0.0
	if n > 1:
		per = HAND_FAN_DEG / maxf(float(n - 1) * 0.5, 1.0)

	for i in n:
		var s: Dictionary = hand_slots[i]
		var slot := s["slot"] as Control
		var card := s["card"] as Control
		if slot == null or card == null:
			continue
		var t := 0.0 if n == 1 else float(i) / float(n - 1)
		# 弧线：中间高、两边低（t=0.5 时最高）
		var dy := -HAND_ARC * (1.0 - pow(2.0 * t - 1.0, 2.0))
		slot.position = Vector2(start_x + step * float(i), base_y + dy)
		slot.set_meta("base", slot.position)
		slot.z_index = i                      # 右边的牌压住左边的，和真手牌一样
		card.size = Vector2(cw, ch)
		card.pivot_offset = Vector2(cw * 0.5, ch)   # 以底边中点为轴：像捏在手里转
		var rot := deg_to_rad(per * (float(i) - float(n - 1) * 0.5))
		card.rotation = rot
		slot.set_meta("rot", rot)


# ------------------------------------------------------------
#  手牌抬起：鼠标压在哪张，哪张就抽出来放大、往前倾
#
#  驱动只有一个：_process 每帧算一次「鼠标现在压着谁」，
#  和悬停预览共用同一个数据源，所以不会出现两张牌同时抬着。
# ------------------------------------------------------------
func _cancel_hand_lift() -> void:
	for tw in _hand_tweens:
		if tw != null and tw is Tween and tw.is_valid():
			tw.kill()
	_hand_tweens.clear()
	_hand_hover = -1


func _set_hand_lift(index: int, mouse: Vector2) -> void:
	if index == _hand_hover:
		if index >= 0:
			_apply_hand_tilt(index, mouse)   # 同一张牌：只更新倾斜角
		return
	_hand_hover = index
	for i in hand_slots.size():
		_animate_hand_slot(i, i == index)
	if index >= 0:
		_apply_hand_tilt(index, mouse)


func _animate_hand_slot(i: int, lifted: bool) -> void:
	if i < 0 or i >= hand_slots.size():
		return
	var s: Dictionary = hand_slots[i]
	var card := s["card"] as Control
	var slot := s["slot"] as Control
	if card == null or slot == null:
		return

	# 悬停时整排散开：被抬起那张左边的往左滑、右边的往右滑，给抽出来的牌腾位置
	var base: Vector2 = slot.get_meta("base", slot.position)
	var spread := 0.0
	if not lifted and _hand_hover >= 0:
		spread = HAND_SPREAD * signf(float(i) - float(_hand_hover))
	var target_slot_pos := Vector2(base.x + spread, base.y)

	var target_scale := HAND_LIFT_SC if lifted else 1.0
	var target_pos := Vector2(0.0, -HAND_LIFT if lifted else 0.0)
	var dur := Settings.t(HAND_TWEEN)
	slot.z_index = Z_CARD_LIFTED if lifted else i   # 抬起来的那张画在整排前面

	if i < _hand_tweens.size() and _hand_tweens[i] != null and _hand_tweens[i] is Tween and _hand_tweens[i].is_valid():
		_hand_tweens[i].kill()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(slot, "position", target_slot_pos, dur) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "scale", Vector2.ONE * target_scale, dur) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "position", target_pos, dur) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	var style := s["style"] as StyleBoxFlat
	if style != null:
		tw.tween_property(style, "shadow_size", HAND_SHADOW_ON if lifted else HAND_SHADOW_OFF, dur)
		tw.tween_property(style, "shadow_offset", Vector2(0, 9) if lifted else Vector2(0, 3), dur)

	while _hand_tweens.size() <= i:
		_hand_tweens.append(null)
	_hand_tweens[i] = tw


# 跟手倾斜：鼠标停在卡的左半边就左边往下压，右半边就右边压
func _apply_hand_tilt(index: int, mouse: Vector2) -> void:
	if index < 0 or index >= hand_slots.size():
		return
	var s: Dictionary = hand_slots[index]
	var card := s["card"] as Control
	var slot := s["slot"] as Control
	if card == null or slot == null:
		return
	# 用 slot 的矩形算相对位置 —— 卡片自己抬起来后 rect 会变大，用它算会抖
	var r := slot.get_global_rect()
	var t := clampf((mouse.x - r.position.x) / maxf(r.size.x, 1.0), 0.0, 1.0)
	# 扇形本来就带一个底角，跟手倾斜叠在它上面
	var base_rot: float = slot.get_meta("rot", 0.0)
	card.rotation = base_rot + deg_to_rad(HAND_TILT_DEG) * (t - 0.5) * 2.0


# ------------------------------------------------------------
#  悬停预览：把「打出去之后会变成什么」直接写在对应位置上
#
#  只由 _process 每帧轮询驱动，不接 mouse_entered / mouse_exited。
#  原因：这两个信号的到达顺序不可靠 —— 上一张卡的 mouse_exited 迟到时，
#  会把下一张卡刚亮起来的预览清掉，表现为「悬停某张牌完全没反应」。
#  轮询只有一个数据源：鼠标现在在哪张卡上，就显示哪张。
# ------------------------------------------------------------
func _show_preview(index: int) -> void:
	if combat == null:
		return
	var p := combat.preview_play(index, selected_bet)
	if p.is_empty():
		# 这张牌现在打不了（筹码不够 / 回合结束 / 索引已失效）—— 把数值条还原
		_preview_index = -1
		_preview_blocked = index
		_refresh_bar()
		return

	_preview_blocked = -1
	_reset_preview_labels()   # 先把上一张牌的增量擦掉，再写这一张的
	var b: Dictionary = p["before"]
	var a: Dictionary = p["after"]

	multiplier_label.text = "×%.1f → ×%.1f" % [b["multiplier"], a["multiplier"]]
	_pulse(multiplier_label)
	end_turn_button.text = "收手 %d → %d" % [p["damage_before"], p["damage_after"]]

	if int(a["chips"]) != int(b["chips"]):
		chips_label.text = "筹码 %d → %d" % [b["chips"], a["chips"]]
		_pulse(chips_label)

	if int(a["insurance"]) != int(b["insurance"]):
		insurance_label.text = "保险 %d → %d" % [b["insurance"], a["insurance"]]
		_pulse(insurance_label)

	if int(a["bankroll"]) != int(b["bankroll"]):
		bankroll_label.text = "本金 %d → %d" % [b["bankroll"], a["bankroll"]]
		_pulse(bankroll_label)


func _end_preview() -> void:
	_preview_index = -1
	_preview_blocked = -1
	_set_hand_lift(-1, Vector2.ZERO)
	_refresh_bar()


func _pulse(label: Label) -> void:
	if label == null:
		return
	var tw := create_tween()
	tw.set_loops()   # 一直闪到鼠标移开
	tw.tween_property(label, "modulate", Color(2.0, 1.85, 1.15), 0.28)
	tw.tween_property(label, "modulate", Color.WHITE, 0.38)
	_pulse_tweens.append(tw)


func _cancel_pulse() -> void:
	for tw in _pulse_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_pulse_tweens.clear()
	for l in [multiplier_label, chips_label, insurance_label, bankroll_label, bet_hint_label]:
		if l != null:
			l.modulate = Color.WHITE


# 悬停预览的唯一数据源：每帧看鼠标压在哪张手牌上。
# 只有一个判断点，所以不存在「谁先把谁清掉」的问题。
func _process(_delta: float) -> void:
	if _preview_forced or combat == null or hand_row == null:
		return
	# 回合结束 / 战斗结束 / 动画锁输入时，预览没有意义
	if not combat.player_turn_active or combat.finished or input_locked:
		if _preview_index >= 0:
			_end_preview()
		_set_hand_lift(-1, Vector2.ZERO)
		return

	var mouse := get_global_mouse_position()
	# 设置里可以关掉悬停预览（有人不适应整排数字一直闪）——
	# 但「把卡抽出来」这层手感不吃这个开关，它不闪数字，只是卡在动。
	if not Settings.hover_preview:
		if _preview_index >= 0:
			_end_preview()
		_set_hand_lift(_preview_hit(mouse), mouse)
		return

	_update_preview_at(mouse)


# 把预览会改写的那几行还原成「当前真实值」。
# 预览只写「有变化的那几格」，所以换一张牌之前必须先还原 ——
# 否则上一张牌的增量会留在屏幕上（从「护盘」移到「压注」时保险还显示 0 → 9）。
func _reset_preview_labels() -> void:
	if combat == null:
		return
	_cancel_pulse()
	bankroll_label.text = "本金 %d/%d" % [combat.player.bankroll, combat.player.max_bankroll]
	if bankroll_bar_text != null:
		bankroll_bar_text.text = "%d / %d" % [combat.player.bankroll, combat.player.max_bankroll]
	chips_label.text = "筹码 %d / %d" % [combat.player.chips, combat.player.chip_cap]
	insurance_label.text = "保险 %d" % combat.player.insurance
	_refresh_multiplier_display()
	bet_hint_label.text = ""
	_refresh_bet_cards()


# ------------------------------------------------------------
#  押注卡片：一档一张，自己写清「倍率 +N / 成功率 / 连打风险」
# ------------------------------------------------------------
func _make_bet_card(bet: int) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(124, 50)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var style := _make_box(Color("#0C1712"), C_PANEL_EDGE, 10, 2)
	style.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", style)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vb)

	# 两行两块字：上面「押 N」+ 右侧倍率角标，下面一个大号成功率。
	# 「连打 N 张 xx%」原来挪进 hover 提示，后来用户要求连提示一起删（m07552）：
	# 复合概率现在只存在于图鉴的「成功率」名词条里。
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top)

	var name_label := Label.new()
	name_label.text = "押 %d" % bet
	name_label.add_theme_font_size_override("font_size", 16)
	name_label.add_theme_color_override("font_color", C_TEXT)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(name_label)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(top_spacer)

	var gain_label := Label.new()
	gain_label.add_theme_font_size_override("font_size", 12)
	# 用亮金：押 1 是选中态，底色是暖金，C_GOLD_DIM 在上面几乎看不清（「+1」的 1 会糊掉）
	gain_label.add_theme_color_override("font_color", C_GOLD)
	gain_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(gain_label)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 6)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(bottom)

	var rate_label := Label.new()
	rate_label.add_theme_font_size_override("font_size", 22)
	rate_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(rate_label)

	# cum 现在彻底不显示（复合风险数字已从界面移除），留着只为不打破 bet_cards 的结构
	var cum_label := Label.new()
	cum_label.visible = false
	bottom.add_child(cum_label)

	panel.gui_input.connect(_on_bet_card_input.bind(bet))
	panel.mouse_entered.connect(func() -> void: _set_bet_hover(bet, true))
	panel.mouse_exited.connect(func() -> void: _set_bet_hover(bet, false))

	bet_cards.append({
		"panel": panel, "style": style,
		"gain": gain_label, "rate": rate_label, "cum": cum_label,
		"hovered": false,
	})
	return panel


func _set_bet_hover(bet: int, on: bool) -> void:
	if bet < 1 or bet > bet_cards.size():
		return
	bet_cards[bet - 1]["hovered"] = on
	_refresh_bet_cards()


func _on_bet_card_input(event: InputEvent, bet: int) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		select_bet(bet)


func select_bet(bet: int) -> void:
	if combat == null or combat.finished or input_locked or not combat.player_turn_active:
		return
	if tutorial:
		# 教学局锁死押 1：台词里的「+1」「成功率 90%」都是按押 1 说的，
		# 允许换档就会对不上账。押 2/押 3 的差别在第 1 幕的台词里讲。
		if bet != 1:
			_tut_deny("这一局锁在押 1 —— 押得越大倍率涨得越快，但骰子越难过。先看完流程")
			return
		if not Tutorial.allows(tut_step, "bet1"):
			_tut_deny("押注已经定了，往下走：%s" % Tutorial.title(tut_step))
			return
	var b := clampi(bet, 1, GameData.MAX_BET)
	# 只有真的换档才响。点同一个档位也响一次，就成了「点了没反应但声音乱叫」
	if b != selected_bet:
		Sfx.play("chip")
	selected_bet = b
	_refresh_ui()
	if tutorial and tut_step == 0:
		_tut_enter(1)


# 成功率越高越绿，越低越红 —— 颜色跟风险走，不跟数值大小走
func _rate_color(rate: float) -> Color:
	if rate >= 0.85:
		return Color("#7ED8A0")
	if rate >= 0.75:
		return Color("#E0C060")
	return Color("#D2685A")


# 色弱辅助：在百分比前加一个形状符号（设置里可关）
func _rate_icon(rate: float) -> String:
	if not Settings.rate_icons:
		return ""
	if rate >= 0.85:
		return "✓ "
	if rate >= 0.75:
		return "! "
	return "✗ "


func _refresh_bet_cards() -> void:
	if combat == null:
		return
	var hand_n := combat.player.hand.size()
	var can_act: bool = combat.player_turn_active and not combat.finished and not input_locked
	for idx in bet_cards.size():
		var info: Dictionary = bet_cards[idx]
		var bet := idx + 1
		var gain: int = combat.player.bet_gain(bet)
		var rate := clampf(1.0 - combat.player.next_bust_chance(bet), 0.0, 1.0)

		info["gain"].text = "+%d" % gain
		info["rate"].text = "%s%d%%" % [_rate_icon(rate), int(round(rate * 100.0))]
		info["rate"].add_theme_color_override("font_color", _rate_color(rate))
		# 「连打」= 把这一回合剩下的手牌都按这个押注打出去，全部成功的概率。
		# 界面上不再显示（连 hover 提示也删了，m07552），
		# 只写进隐藏标签，留着给测试和以后的结算页用。
		var cum_text := "只剩 1 张牌，没有复合风险"
		if hand_n >= 2:
			cum_text = "连打 %d 张，全中的概率 %d%%" % [
				hand_n, int(round(pow(rate, float(hand_n)) * 100.0))]
		info["cum"].text = cum_text

		var afford: bool = combat.player.chips >= bet or combat.player.next_free
		var selected := bet == selected_bet
		var style: StyleBoxFlat = info["style"]
		if not can_act or not afford:
			style.bg_color = Color("#0A120E")
			style.border_color = Color("#233029")
			info["panel"].modulate = Color(1, 1, 1, 0.45)
		elif selected:
			style.bg_color = Color("#3A2F14")
			style.border_color = C_GOLD
			info["panel"].modulate = Color.WHITE
		else:
			style.bg_color = Color("#0C1712")
			style.border_color = C_GOLD if bool(info["hovered"]) else C_PANEL_EDGE
			info["panel"].modulate = Color.WHITE
		style.set_border_width_all(3 if selected else 2)


# 命中检测 + 状态切换。抽出来是为了能脱离鼠标事件直接测。
func _preview_hit(mouse: Vector2) -> int:
	if hand_row == null:
		return -1
	# 已经抬起的那张优先：它放大后盖住了右边的邻居，如果不优先，
	# 判定会跳到邻居身上，两张牌来回抢（表现为一上一下地抖）。
	if _hand_hover >= 0 and _hand_hover < hand_slots.size():
		if _hand_hit_at(_hand_hover, mouse):
			return _hand_hover
	# 倒序 = 从画在最上面的那张开始找，和视觉层叠顺序一致
	for i in range(hand_slots.size() - 1, -1, -1):
		if i == _hand_hover:
			continue
		if _hand_hit_at(i, mouse):
			return i
	return -1


# 一张牌的命中范围 = 静止落位框（左右各放 8px）∪ 卡片抬起后的真实形状。
#
# 以前这里并的是「旋转后的轴对齐包围盒」。问题在于：手牌是扇形排布的，
# 边上那几张带着 9° 倾斜、抬起后还放大到 1.25 倍，它们的 AABB 比真实形状
# 大出 10~15%，相邻两张的 AABB 在底部交界处互相覆盖。鼠标停在那条缝里，
# 两张牌就来回抢 hover —— 玩家报的「从牌上移到这个位置卡牌会抖动」就是它。
# 改成四角多边形判定之后，AABB 的虚胖部分不再参与，交界处不抢了。
func _hand_hit_at(i: int, mouse: Vector2) -> bool:
	if hand_row == null or i < 0 or i >= hand_slots.size():
		return false
	var c := hand_slots[i]["slot"] as Control
	if c == null:
		return false
	# 左右各放 8px：盖住卡与卡之间的缝，横着划过去时预览不会一闪一灭
	if c.get_global_rect().grow_individual(8.0, 0.0, 8.0, 0.0).has_point(mouse):
		return true
	if c.get_child_count() > 0:
		var card := c.get_child(0) as Control
		if card != null:
			return _rotated_poly_hit(card, mouse)
	return false


# 点在「旋转 + 缩放过的矩形」里面吗：把四角变换到屏幕空间，逐个叉积看是否同号
func _rotated_poly_hit(c: Control, mouse: Vector2) -> bool:
	var xf := c.get_global_transform()
	var r := Rect2(Vector2.ZERO, c.size)
	var pts: Array[Vector2] = [
		xf * r.position,
		xf * Vector2(r.end.x, r.position.y),
		xf * r.end,
		xf * Vector2(r.position.x, r.end.y),
	]
	var side := 0.0
	for i in 4:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % 4]
		var cross := (b - a).cross(mouse - a)
		if absf(cross) < 0.001:
			continue
		if side == 0.0:
			side = signf(cross)
		elif signf(cross) != side:
			return false
	return true


# 旋转过的 Control 的轴对齐包围盒（get_global_rect() 不含旋转）
func _rotated_aabb(c: Control) -> Rect2:
	var xf := c.get_global_transform()
	var r := Rect2(Vector2.ZERO, c.size)
	var p0: Vector2 = xf * r.position
	var p1: Vector2 = xf * Vector2(r.end.x, r.position.y)
	var p2: Vector2 = xf * r.end
	var p3: Vector2 = xf * Vector2(r.position.x, r.end.y)
	var mn := Vector2(minf(minf(p0.x, p1.x), minf(p2.x, p3.x)), minf(minf(p0.y, p1.y), minf(p2.y, p3.y)))
	var mx := Vector2(maxf(maxf(p0.x, p1.x), maxf(p2.x, p3.x)), maxf(maxf(p0.y, p1.y), maxf(p2.y, p3.y)))
	return Rect2(mn, mx - mn)


func _update_preview_at(mouse: Vector2) -> void:
	if combat == null or hand_row == null:
		return
	var hit := _preview_hit(mouse)
	_set_hand_lift(hit, mouse)
	if hit == _preview_index:
		return
	if hit < 0:
		_end_preview()
		return
	# 这张牌打不了 —— 已经试过了，鼠标不动就别每帧重试（否则会每帧刷一遍数值条）
	if hit == _preview_blocked:
		return
	_preview_index = hit
	_show_preview(hit)


# ------------------------------------------------------------
#  输入
# ------------------------------------------------------------
func _play_card_at(index: int) -> void:
	if combat == null or combat.finished or not combat.player_turn_active or input_locked:
		return
	if tutorial and not Tutorial.allows(tut_step, "card"):
		_tut_deny("先做这一步：%s" % Tutorial.title(tut_step))
		return
	# 「点数」让下一张不花筹码 —— 这时候不该被筹码数卡住，想押多大就押多大
	var bet := selected_bet
	if not combat.player.next_free:
		bet = mini(bet, combat.player.chips)
	if bet < 1:
		# 筹码见底：不是「没反应」，是打不出去
		Sfx.play("deny")
		return
	# 出牌：先把这张卡「抄」出来飞出去，再让战斗结算。
	# 反过来的话手牌已经被重建了，那张卡早就不在了，飞不出来。
	_spawn_play_fx(index)
	if view3d != null:
		view3d.fly_card_from_hand(index)
	Sfx.play("card")
	# 骰子判定：先掷出这一手的值，战斗用它来判 —— 所以屏幕上的点数和结果一定一致。
	# 判定概率含卡牌修正（例如「加倍」会额外降成功率），所以骰子读的是 combat 的实算值。
	if tutorial and tut_step <= 2:
		# 教学前两手强制成功。剧本要求「压注 → 加倍」都过，
		# 让新手看到倍率真的从 1 涨到 3，而不是第一次点牌就黑屏结束。
		# 判定方向是 roll < chance 算爆，所以「必过」要掷最大值而不是 0。
		combat.forced_bet_roll = 0.999
	else:
		combat.forced_bet_roll = randf()
	input_locked = true
	_log_hold = true
	# 从这里到骰子落定，面板一律不刷（见 _ui_frozen 的注释）
	_ui_frozen = true
	combat.play_card(index, bet)
	if combat == null:
		_ui_frozen = false
		input_locked = false
		_log_hold = false
		return
	await _dice_check(bet)
	_ui_frozen = false
	# 骰子落定之后再放日志 —— 顺序反了就是剧透
	_log_hold = false
	_flush_log()
	if combat != null and combat.last_bet_busted:
		await _play_bust_fx()
	input_locked = false
	if combat != null:
		_refresh_ui()
	# 教学：骰子落定、倍率加上去了，才该讲「现在是 ×N」。
	# 爆了就不推进 —— 不过教学局前两手强制成功，走不到这里。
	if tutorial and (tut_step == 1 or tut_step == 2) and combat != null and not combat.last_bet_busted:
		_tut_enter(tut_step + 1)


# 两个十位骰：十位 + 个位 = 0..99。掷出值 ≤ 成功率就是成功。
#
# 演出顺序：
#   1. 托盘淡入，「需要 ≤ 65」先亮出来 —— 目标必须在数字之前，玩家才有得猜
#   2. 数字从 00 一路数到结果，缓出（前快后慢），途中越过 65 的瞬间变红
#   3. 落定：数字踢一下、补上结果文字、停 0.35 秒
#   4. 淡出
# 判定本身在 play_card 里早就结算完了，这里纯粹是「把已经发生的事演清楚」。
func _dice_check(bet: int = 1) -> void:
	if dice_tray == null or combat == null:
		return
	if not Settings.dice_enabled(bet):
		# 关掉动画时判定照常发生，只是不演（3D 骰子也直接摆结果）
		if view3d != null:
			view3d.roll_dice(GameData.dice_point(combat.last_bet_roll), not combat.last_bet_busted)
		return
	var chance: float = combat.last_bet_chance
	var roll: float = combat.last_bet_roll
	var busted: bool = combat.last_bet_busted
	var rate := clampf(1.0 - chance, 0.0, 1.0)
	var target := int(round(rate * 100.0))
	# roll ∈ [0,1) 是爆率，翻成「掷出值」：越小越成功，正好和成功率对齐
	var value := GameData.dice_point(roll)
	if view3d != null:
		view3d.roll_dice(value, not busted)

	dice_tray.visible = true
	dice_tray.modulate = Color(1, 1, 1, 0)
	Sfx.play("dice")
	var fade := create_tween()
	fade.tween_property(dice_tray, "modulate:a", 1.0, Settings.t(DICE_FADE_IN))

	# 目标先上屏
	dice_result.text = "需要 ≤ %d" % target
	dice_result.add_theme_color_override("font_color", C_GOLD)
	_dice_paint(0, target)

	# 逐帧缓出计数
	_dice_rolling = true
	_dice_skip = false
	_dice_start_ms = Time.get_ticks_msec()
	var dur := maxf(Settings.t(DICE_ROLL) * 1000.0, 1.0)
	var shown := 0
	while true:
		var p := clampf(float(Time.get_ticks_msec() - _dice_start_ms) / dur, 0.0, 1.0)
		# 三次缓出：开头就窜，尾巴一格一格挪
		var eased := 1.0 - pow(1.0 - p, 2.6)
		var now := int(round(float(value) * eased))
		if now != shown:
			shown = now
			_dice_paint(now, target)
		if p >= 1.0 or _dice_skip:
			break
		await get_tree().process_frame
	_dice_rolling = false
	_dice_skip = false

	# 落定：摆正数字、踢一下、写结果
	_dice_paint(value, target)
	juice.kick(dice_tens, 1.18)
	juice.kick(dice_units, 1.18)
	# 「落桌」的那一下：只抖 2 像素。出牌是每局几十次的动作，
	# 抖大了会晕；2px + 骰子踢一下，就够让手觉得「打出去了」。
	if not busted:
		_shake(2.0)
	dice_result.text = "掷出 %d ／ 需要 ≤ %d　%s" % [value, target, "爆 了" if busted else "成 功"]
	dice_result.add_theme_color_override("font_color", C_BAD if busted else C_OK)
	await get_tree().create_timer(Settings.t(DICE_HOLD)).timeout
	var out := create_tween()
	out.tween_property(dice_tray, "modulate:a", 0.0, Settings.t(DICE_FADE_OUT))
	await out.finished
	dice_tray.visible = false


# 把当前数画到两个骰面上，并按「有没有越过成功线」上色
func _dice_paint(now: int, target: int) -> void:
	dice_tens.text = str(now / 10)
	dice_units.text = str(now % 10)
	var c := C_BAD if now > target else C_OK
	dice_tens.add_theme_color_override("font_color", c)
	dice_units.add_theme_color_override("font_color", c)


# 滚动中途点击 / 空格 = 直接落定（不点就看完整 1.8 秒）
func _input(event: InputEvent) -> void:
	if not _dice_rolling:
		return
	var clicked: bool = event is InputEventMouseButton and event.pressed \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	var keyed: bool = event is InputEventKey and event.pressed \
		and not (event as InputEventKey).echo \
		and ((event as InputEventKey).keycode == KEY_SPACE or (event as InputEventKey).keycode == KEY_ENTER)
	if not (clicked or keyed):
		return
	# 吞掉这一下，别让同一个点击再去打牌
	get_viewport().set_input_as_handled()
	if Time.get_ticks_msec() - _dice_start_ms >= int(Settings.t(DICE_SKIP_AFTER) * 1000.0):
		_dice_skip = true


# 爆牌反馈：让玩家看见发生了什么
func _play_bust_fx() -> void:
	Sfx.play("bust")
	_flash(Color("#C0392B"))
	_shake()
	_big_text("爆 了")
	await get_tree().create_timer(Settings.t(Settings.bust_pause)).timeout
	if combat == null or combat.finished:
		return
	# 爆牌也要有庄家出手的那一拍。
	# 少了它，玩家看到的顺序是「爆 了」四个字 → 自己的本金莫名少一截，
	# 中间没有任何东西告诉他这是庄家打的（收手路径本来就有这一拍，两条路要对齐）。
	await _dealer_windup()
	if combat == null or combat.finished:
		return
	combat.continue_after_bust()
	Sfx.play("card")


# 卡片从手牌位置飞向牌桌
func _spawn_play_fx(index: int) -> void:
	if juice == null or hand_row == null or combat == null:
		return
	if index < 0 or index >= hand_row.get_child_count():
		return
	if index >= combat.player.hand.size():
		return
	# 手牌外面套了一层 slot，真正的卡在 slot 里面
	var slot := hand_row.get_child(index) as Control
	if slot == null:
		return
	var widget := slot
	if slot.get_child_count() > 0:
		var inner := slot.get_child(0) as Control
		if inner != null:
			widget = inner
	var from := widget.global_position + widget.size * 0.5
	# 几乎不位移：手牌上下都是别的界面，往上抬就会压住日志或庄家。
	# 改成就地朝观众放大一下再化掉 —— 一样是「打出去了」，但不挡任何东西。
	var to := from + Vector2(0, -16)
	var flying_card: Dictionary = combat.player.hand[index]
	# 幽灵卡必须和手牌显示同一份文案，否则牌一飞出去文字就变回公式
	juice.fly_card(flying_card, cards, from, to, GameData.desc_at_bet(flying_card, selected_bet))


func _on_end_turn_pressed() -> void:
	if combat == null or combat.finished or not combat.player_turn_active or input_locked:
		return
	if tutorial and not Tutorial.allows(tut_step, "cash"):
		_tut_deny("这一手还没打完：%s" % Tutorial.title(tut_step))
		return
	# 核心公式的演出：先让玩家看见「倍率 ×4.5」变成「42 伤害」，再真正结算。
	# 顺序很重要 —— 先演后算，玩家才会觉得那个伤害是自己攒出来的。
	input_locked = true
	_refresh_ui()
	await _cash_out_fx()
	if combat == null or combat.finished or not combat.player_turn_active:
		input_locked = false
		return
	# 庄家回合前摇：先报「他这一手大概出多少」，停一下，血才掉。
	# 没有这一拍的话，收手演出刚结束、自己的本金就已经被打掉了 —— 玩家不知道是谁打的。
	await _dealer_windup()
	input_locked = false
	if combat != null and not combat.finished and combat.player_turn_active:
		# 庄家这一手实际打掉多少血：end_player_turn 是同步结算的，前后一比就是真数
		var before_hp: int = combat.player.bankroll
		combat.end_player_turn()
		# 庄家这手已经打出来了（血条在结算后更新），补一声落桌
		Sfx.play("card")
		if tutorial and tut_step == 3:
			_tut_dealer_dmg = maxi(0, before_hp - combat.player.bankroll)
			_tut_enter(4)


# 庄家要出多少，先写在玩家血条上面，停一下再真的掉血。
# 文案放在操作行里（不是飘字层）：飘字会被手牌盖住，而且这个位置眼睛本来就在看。
func _dealer_windup() -> void:
	if combat == null:
		return
	var incoming: int = combat.dealer_expected_cash()
	if incoming <= 0:
		return
	bet_hint_label.text = "庄家要出 %d" % incoming
	bet_hint_label.add_theme_color_override("font_color", Color(0.92, 0.48, 0.42))
	_pulse(bet_hint_label)
	_pulse(bankroll_label)
	await get_tree().create_timer(Settings.t(0.35)).timeout
	_cancel_pulse()
	bet_hint_label.text = ""


# 把这回合攒的倍率演成一次打击
func _cash_out_fx() -> void:
	if combat == null or juice == null:
		return
	Sfx.play("cash")
	var mult: float = combat.player.multiplier
	var dmg: int = combat.player_expected_cash()
	# 抬到牌桌位置：正中会压在手牌上
	var center := get_viewport_rect().size * 0.5 - Vector2(0, 70)
	var target := _bar_center(dealer_bar)
	await juice.cash_out(mult, dmg, center, target)
	_shake(5.0)






func _on_deck_selected(index: int) -> void:
	if index < 0 or index >= starter_choices.size():
		return
	run_deck = GameData.normalize_deck(starter_choices[index]["cards"])
	Profile.active_deck = run_deck.duplicate()
	# 选中的这套就是你的起始资产（走到这里说明你的收藏不够 9 张）
	Profile.add_to_collection(run_deck)
	overlay.visible = false
	overlays.clear()
	overlays.show_augment_select()




func _on_augment_clicked(id: String) -> void:
	Sfx.play("augment")
	run_augments.append(id)
	used_augments.append(id)
	run_deck = GameData.transform_deck(run_deck, id)
	overlay.visible = false
	overlays.clear()
	_start_battle()






func _continue_run() -> void:
	_continues += 1
	# 天赋只在「新阶段开始」时给，整局数量由难度档位定
	var starts_new_stage := fight_index >= stage_fights.size()
	if starts_new_stage and used_augments.size() < GameData.mode_augments(Profile.mode):
		overlays.show_augment_select()
	else:
		_start_battle()


func _do_extract() -> void:
	Sfx.play("win")
	var earned := run_loot
	# 返水：撤离成功时本局金币 +50%
	if run_augments.has("cashback"):
		earned = int(round(float(earned) * 1.5))
	Profile.bank += earned
	# 撤离成功：战利品才真正进收藏
	Profile.add_to_collection(run_loot_cards)
	# 锻炉：撤离成功时，牌组里随机一张卡永久 +1 级
	var forged := {}
	if run_augments.has("forge"):
		forged = Profile.free_upgrade_random(Profile.active_deck)
	var cards_carried := run_loot_cards.size()
	run_loot = 0
	run_loot_cards = []
	Profile.save_now()
	overlays.show_extract_summary(earned, cards_carried, forged)




func _go_home() -> void:
	get_tree().change_scene_to_file("res://menu.tscn")


func _restart() -> void:
	overlay.visible = false
	overlays.clear()
	_start_run()


# Esc：只关自己打开的面板，绝不「返回主页」。
# 战斗里按一下 Esc 就把进行中的一局连牌组一起丢掉，是比「没反应」坏得多的体验。
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if settings_panel != null and is_instance_valid(settings_panel):
		get_viewport().set_input_as_handled()
		_close_settings()
