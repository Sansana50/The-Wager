extends RefCounted
## 战斗界面的骨架：一次性把顶栏 / 庄家区 / 手牌区 / 底部区 / 覆盖层搭起来。
##
## 从 `main.gd` 搬出 —— 380 行纯构建代码，跟战斗状态机没有关系。
## 约定：所有控件句柄都写回 `m` 的字段，常量与颜色也走 `m.`，本文件不持有状态。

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
const Shot = preload("res://scripts/shot.gd")


static func build(m) -> void:

	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiTheme.add_background(m)

	var margin := MarginContainer.new()
	m.add_child(margin)
	m.ui_margin = margin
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
	m.header_label = Label.new()
	m.header_label.add_theme_font_size_override("font_size", 16)
	m.header_label.add_theme_color_override("font_color", m.C_TEXT_DIM)
	top_row.add_child(m.header_label)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(top_spacer)

	# 天赋压成 12px 小标签，内容走 tooltip。
	m.augment_label = Label.new()
	m.augment_label.add_theme_font_size_override("font_size", 12)
	m.augment_label.add_theme_color_override("font_color", Color(0.66, 0.58, 0.86))
	m.augment_label.mouse_filter = Control.MOUSE_FILTER_STOP
	top_row.add_child(m.augment_label)

	# 「本局已获 / 银行」整个退出战斗界面：这两个数字在战斗中不改变任何决策，
	# 只有撤离、结算、当铺里才有意义。留一个不显示的实例，m._refresh_bar 还在写它。
	m.loot_label = Label.new()
	m.loot_label.visible = false

	# 局内也能进设置（全局入口）。离开本局是设置里的另一个按钮，会先弹确认。
	var gear := Button.new()
	gear.text = "⚙"
	gear.tooltip_text = "设置"
	gear.custom_minimum_size = Vector2(44, 34)
	gear.add_theme_font_size_override("font_size", 20)
	gear.pressed.connect(m._open_settings_overlay)
	top_row.add_child(gear)

	# ---- 庄家区 ----
	var dealer_style := StyleBoxFlat.new()
	dealer_style.bg_color = Color("#131A16")
	dealer_style.border_color = Color("#5A3630")
	dealer_style.set_border_width_all(2)
	dealer_style.set_corner_radius_all(14)
	dealer_style.set_content_margin_all(10)
	dealer_style.shadow_color = Color(0, 0, 0, 0.4)
	dealer_style.shadow_size = 8

	var dealer_panel := PanelContainer.new()
	dealer_panel.add_theme_stylebox_override("panel", dealer_style)
	root.add_child(dealer_panel)

	# 立绘在左、信息在右：给每个敌人一张脸，玩家记得住对手
	var dealer_row := HBoxContainer.new()
	dealer_panel.add_child(dealer_row)
	dealer_row.add_theme_constant_override("separation", 12)

	m.dealer_portrait_box = Control.new()
	m.dealer_portrait_box.custom_minimum_size = Vector2(86, 114)   # 3:4 竖版
	dealer_row.add_child(m.dealer_portrait_box)

	var dealer_vb := VBoxContainer.new()
	dealer_vb.add_theme_constant_override("separation", 4)
	dealer_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dealer_row.add_child(dealer_vb)

	var dealer_top := HBoxContainer.new()
	dealer_top.add_theme_constant_override("separation", 12)
	dealer_vb.add_child(dealer_top)

	m.dealer_name_label = Label.new()
	m.dealer_name_label.add_theme_font_size_override("font_size", 18)
	m.dealer_name_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.62))
	dealer_top.add_child(m.dealer_name_label)

	m.dealer_bar = ProgressBar.new()
	m.dealer_bar.custom_minimum_size = Vector2(0, 22)
	m.dealer_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.dealer_bar.show_percentage = false
	m.dealer_bar_text = m._style_bar(m.dealer_bar, m.C_DEALER)
	dealer_top.add_child(m.dealer_bar)

	# 「筹码 / 下一手伤害」并进这一行：下一手能打多少是这张屏幕上第二重要的数字，
	# 不该和「筹码」一起缩在下面一行灰字里。名字+条+数字+信息 全在一行。
	m.dealer_info_label = Label.new()
	m.dealer_info_label.add_theme_font_size_override("font_size", 14)
	m.dealer_info_label.add_theme_color_override("font_color", Color(0.92, 0.78, 0.70))
	dealer_top.add_child(m.dealer_info_label)

	m.dealer_bankroll_label = Label.new()
	dealer_top.add_child(m.dealer_bankroll_label)

	m.dealer_hand_row = HBoxContainer.new()
	m.dealer_hand_row.add_theme_constant_override("separation", 8)
	dealer_vb.add_child(m.dealer_hand_row)

	# ---- 日志：单行 ticker ----
	# 原来是一个 90px 高的带框面板 + 滚动条，两行还在说同一件事
	# （「庄家收手 13 点伤害」/「你受到 13 点伤害」）。战斗里要看的只有「刚才发生了什么」，
	# 所以只留最新一行；完整记录在 m.log_box 里（不显示，给结算页和测试用）。
	m.log_box = RichTextLabel.new()
	m.log_box.bbcode_enabled = false
	m.log_box.visible = false
	m.add_child(m.log_box)
	m.log_box.custom_minimum_size = Vector2.ZERO

	m.log_line = Label.new()
	m.log_line.add_theme_font_size_override("font_size", 16)
	m.log_line.add_theme_color_override("font_color", m.C_TEXT_DIM)
	m.log_line.custom_minimum_size = Vector2(0, 20)
	m.log_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(m.log_line)

	# ---- 手牌（扇形：位置自己算，不用 HBoxContainer）----
	# 并排平铺看不出「捏在手里」的感觉，所以改成沿弧线叠放：
	# 容器只提供一块可用区域，每张牌的位置/旋转由 m._layout_hand() 算。
	m.hand_row = Control.new()
	m.hand_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.hand_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.hand_row.resized.connect(m._layout_hand)
	root.add_child(m.hand_row)
	# 牌桌（只是氛围）：垫在手牌区最底下，第一张牌叠上去之前就在
	m.table_felt = TableFelt.new()
	m.table_felt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.hand_row.add_child(m.table_felt)
	m.table_felt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# ---- 桌面焦点：倍率 ----
	# 整屏只有一个大数字，就是这个。放在桌面上部正中，视线从庄家一路引到手牌。
	# 原来它挤在底栏、和押注卡并排 —— 玩家要横扫整屏才能把「押了几 → 倍率多少」连起来。
	var mult_box := VBoxContainer.new()
	mult_box.add_theme_constant_override("separation", -8)
	mult_box.alignment = BoxContainer.ALIGNMENT_CENTER
	mult_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.hand_row.add_child(mult_box)
	mult_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	mult_box.offset_left = -230
	mult_box.offset_right = 230
	mult_box.offset_top = 10
	mult_box.offset_bottom = 205

	var mult_caption := Label.new()
	mult_caption.text = "倍率"
	mult_caption.add_theme_font_size_override("font_size", 14)
	mult_caption.add_theme_color_override("font_color", m.C_TEXT_DIM)
	mult_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mult_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mult_box.add_child(mult_caption)

	m.multiplier_label = Label.new()
	m.multiplier_label.text = "×1.0"
	m.multiplier_label.add_theme_color_override("font_color", m.C_GOLD)
	m.multiplier_label.add_theme_font_size_override("font_size", 104)
	m.multiplier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.multiplier_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mult_box.add_child(m.multiplier_label)

	# 筹码 / 保险 跟着倍率：它们三个是同一个决定（押几、手上还剩几张码、还有几条命）
	var stat_row := HBoxContainer.new()
	stat_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stat_row.add_theme_constant_override("separation", 24)
	stat_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mult_box.add_child(stat_row)

	m.chips_label = Label.new()
	m.chips_label.add_theme_color_override("font_color", Color("#8FE0B0"))
	m.chips_label.add_theme_font_size_override("font_size", 17)
	m.chips_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stat_row.add_child(m.chips_label)

	m.insurance_label = Label.new()
	m.insurance_label.add_theme_color_override("font_color", Color("#88B4E8"))
	m.insurance_label.add_theme_font_size_override("font_size", 16)
	m.insurance_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stat_row.add_child(m.insurance_label)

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
	bottom_style.set_content_margin_all(8)
	bottom.add_theme_stylebox_override("panel", bottom_style)
	# 3D 模式的手牌区占位：手牌区隐藏后 VBox 没有 expand 控件，
	# 押注行会贴到顶栏下面去。这个透明 spacer 顶替手牌区的位置。

	root.add_child(bottom)

	var bottom_vb := VBoxContainer.new()
	bottom_vb.add_theme_constant_override("separation", 6)
	bottom.add_child(bottom_vb)

	# ---- 信息区 ----
	var info_row := HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 16)
	bottom_vb.add_child(info_row)

	m.bankroll_label = Label.new()
	m.bankroll_label.add_theme_color_override("font_color", m.C_TEXT)
	info_row.add_child(m.bankroll_label)

	m.bankroll_bar = ProgressBar.new()
	m.bankroll_bar.custom_minimum_size = Vector2(260, 24)
	# 血条撑满中间，把 筹码 / 保险 推到右边 —— 底栏左半边不再是「一坨数字挤在左边」
	m.bankroll_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.bankroll_bar.show_percentage = false
	m.bankroll_bar_text = m._style_bar(m.bankroll_bar, m.C_GOLD)
	info_row.add_child(m.bankroll_bar)


	# ---- 操作区 ----
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	bottom_vb.add_child(action_row)

	# 「押注 / 成功率」两个说明标签已删：卡上就写着押几、成功率多少，
	# 标签每回合都占一行宽，删掉后三张卡能往左挪、每张更宽
	for i in range(1, GameData.MAX_BET + 1):
		action_row.add_child(m._make_bet_card(i))

	m.bet_hint_label = Label.new()
	m.bet_hint_label.add_theme_font_size_override("font_size", 16)
	m.bet_hint_label.add_theme_color_override("font_color", Color(0.88, 0.82, 0.70))
	action_row.add_child(m.bet_hint_label)

	var action_spacer := Control.new()
	action_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_row.add_child(action_spacer)

	m.end_turn_button = Button.new()
	m.end_turn_button.text = "收手"
	m.end_turn_button.custom_minimum_size = Vector2(190, 56)
	m.end_turn_button.tooltip_text = "结束你的回合并把倍率结算成伤害。括号里是这一下会打出多少。"
	m.end_turn_button.add_theme_font_size_override("font_size", 20)
	m.end_turn_button.add_theme_stylebox_override("normal", m._make_box(Color("#3A2F14"), m.C_GOLD_DIM, 10, 2))
	m.end_turn_button.add_theme_stylebox_override("hover", m._make_box(Color("#54431A"), m.C_GOLD, 10, 2))
	m.end_turn_button.add_theme_stylebox_override("pressed", m._make_box(Color("#6B5520"), m.C_GOLD, 10, 2))
	m.end_turn_button.add_theme_color_override("font_color", Color("#FFE9AE"))
	m.end_turn_button.add_theme_color_override("font_hover_color", Color("#FFF6D8"))
	m.end_turn_button.pressed.connect(m._on_end_turn_pressed)
	action_row.add_child(m.end_turn_button)

	# ---- 本局收益（左侧浮条）----
	# 战斗中「这局挣了多少」只有在撤离时才结算，但那正是玩家最想知道的数字之一。
	# 放在手牌区左侧空白里，不占布局；数字变动滚动着走。
	m.loot_panel = VBoxContainer.new()
	m.loot_panel.add_theme_constant_override("separation", 0)
	m.loot_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(m.loot_panel)
	m.loot_panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	m.loot_panel.offset_left = 22
	m.loot_panel.offset_right = 186
	m.loot_panel.offset_top = -46
	m.loot_panel.offset_bottom = 46

	var loot_caption := Label.new()
	loot_caption.text = "本局收益"
	loot_caption.add_theme_font_size_override("font_size", 12)
	loot_caption.add_theme_color_override("font_color", m.C_TEXT_DIM)
	loot_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.loot_panel.add_child(loot_caption)

	m.loot_value_label = Label.new()
	m.loot_value_label.text = "+0"
	m.loot_value_label.add_theme_font_size_override("font_size", 28)
	m.loot_value_label.add_theme_color_override("font_color", m.C_GOLD)
	m.loot_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.loot_panel.add_child(m.loot_value_label)

	m.loot_cards_label = Label.new()
	m.loot_cards_label.text = "战利品 0 张"
	m.loot_cards_label.add_theme_font_size_override("font_size", 12)
	m.loot_cards_label.add_theme_color_override("font_color", Color("#8FE0B0"))
	m.loot_cards_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.loot_panel.add_child(m.loot_cards_label)

	# ---- 牌组按钮（右侧浮钮）：随时看本局牌组 + 还没带出的战利品 ----
	m.deck_btn = Button.new()
	m.deck_btn.text = "牌组"
	m.deck_btn.tooltip_text = "本局牌组与战利品"
	m.deck_btn.custom_minimum_size = Vector2(78, 34)
	m.deck_btn.add_theme_font_size_override("font_size", 14)
	m.deck_btn.pressed.connect(m._open_run_deck)
	m.add_child(m.deck_btn)
	m.deck_btn.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	m.deck_btn.offset_left = -100
	m.deck_btn.offset_right = -22
	m.deck_btn.offset_top = -17
	m.deck_btn.offset_bottom = 17

	# ---- 特效层（在手牌之上、遮罩层之下）----
	m.juice.setup(m)

	# ---- 音效（代码合成，播放池挂在本场景根上）----
	Sfx.setup(m)

	# ---- 骰子判定层（每次押注都掷一次，两个十位骰）----
	var dice_layer := CenterContainer.new()
	dice_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dice_layer.offset_top = -40.0      # 稍微上移，落在牌桌上
	dice_layer.offset_bottom = -40.0
	dice_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 手牌 slot 的 z 是 0..n（抬起来是 100），骰子托盘要压在手牌上面
	dice_layer.z_index = m.Z_TOOLTIP
	m.add_child(dice_layer)

	# 垫一块暗底，别让骰子糊在日志和手牌上
	m.dice_tray = PanelContainer.new()
	m.dice_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tray_style: StyleBoxFlat = m._make_box(Color(0.03, 0.06, 0.05, 0.96), m.C_GOLD_DIM, 18, 2)
	tray_style.set_content_margin_all(14)
	m.dice_tray.add_theme_stylebox_override("panel", tray_style)
	m.dice_tray.visible = false
	dice_layer.add_child(m.dice_tray)

	m.dice_box = VBoxContainer.new()
	m.dice_box.add_theme_constant_override("separation", 6)
	m.dice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.dice_tray.add_child(m.dice_box)

	var dice_row := HBoxContainer.new()
	dice_row.add_theme_constant_override("separation", 12)
	dice_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dice_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.dice_box.add_child(dice_row)
	m.dice_tens = m._make_die(dice_row)
	m.dice_units = m._make_die(dice_row)

	m.dice_result = Label.new()
	m.dice_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.dice_result.add_theme_font_size_override("font_size", 16)
	m.dice_result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.dice_box.add_child(m.dice_result)

	# ---- 覆盖层 ----
	m.overlay = PanelContainer.new()
	m.add_child(m.overlay)
	m.overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ov_style := StyleBoxFlat.new()
	ov_style.bg_color = Color(0.02, 0.05, 0.04, 0.975)
	m.overlay.add_theme_stylebox_override("panel", ov_style)
	m.overlay.z_index = m.Z_OVERLAY          # 压过手牌（slot 的 z 有 0..n，抬起是 100）
	m.overlay.visible = false

	var center := CenterContainer.new()
	m.overlay.add_child(center)

	m.overlay_box = VBoxContainer.new()
	m.overlay_box.add_theme_constant_override("separation", 16)
	m.overlay_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(m.overlay_box)

	m.cards.build_tooltip()
	m.cards.tooltip.z_index = m.Z_TOOLTIP



# ------------------------------------------------------------
#  一局流程
# ------------------------------------------------------------
# ============================================================
#  教学局：六幕，每幕只放行一种操作
#
#  剧本在 m.tutorial.gd（纯数据 + 判定）。这里只做三件事：
#    1. 开一局特制的战斗：固定牌组、固定对手、第一手牌固定
#    2. 在每个操作入口放一道闸门 —— 这一步不该按的，按了只抖一下，不给过
#    3. 操作真的完成了才推进到下一幕
#  战斗逻辑一行没改：押注、骰子、出牌、收手、庄家回手全是真跑。
# ============================================================
