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
	m.dealer_area = dealer_panel   # 打赢演出要整块淡出

	# 立绘在左、信息在右：给每个敌人一张脸，玩家记得住对手
	var dealer_row := HBoxContainer.new()
	dealer_panel.add_child(dealer_row)
	dealer_row.add_theme_constant_override("separation", 12)

	m.dealer_portrait_box = Control.new()
	m.dealer_portrait_box.custom_minimum_size = Vector2(86, 114)   # 3:4 竖版
	dealer_row.add_child(m.dealer_portrait_box)

	var dealer_vb := VBoxContainer.new()
	dealer_vb.add_theme_constant_override("separation", 14)
	dealer_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dealer_row.add_child(dealer_vb)

	var dealer_top := HBoxContainer.new()
	dealer_top.add_theme_constant_override("separation", 12)
	dealer_vb.add_child(dealer_top)

	m.dealer_name_label = Label.new()
	m.dealer_name_label.add_theme_font_size_override("font_size", 18)
	m.dealer_name_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.62))
	dealer_top.add_child(m.dealer_name_label)

	var dealer_armor := _armor_bar(m, Vector2(0, 22))
	m.dealer_bar = dealer_armor["bar"]
	m.dealer_ins_bar = dealer_armor["ins"]
	m.dealer_bar_text = m._style_bar(m.dealer_bar, m.C_DEALER)
	dealer_top.add_child(dealer_armor["wrap"])

	# 「筹码 / 下一手伤害」并进这一行：下一手能打多少是这张屏幕上第二重要的数字，
	# 不该和「筹码」一起缩在下面一行灰字里。名字+条+数字+信息 全在一行。
	m.dealer_info_label = Label.new()
	m.dealer_info_label.add_theme_font_size_override("font_size", 14)
	m.dealer_info_label.add_theme_color_override("font_color", Color(0.92, 0.78, 0.70))
	dealer_top.add_child(m.dealer_info_label)

	# 庄家手牌要摆成扇形（绝对定位），不能用 HBoxContainer —— 容器会覆写子节点的 position。
	m.dealer_hand_row = Control.new()
	m.dealer_hand_row.custom_minimum_size = Vector2(0, 176)
	m.dealer_hand_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.dealer_hand_row.resized.connect(m._layout_dealer_hand)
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
	# 桌面占大头：手牌区撑满剩余空间，押注区压在屏幕最底下（「桌面往下压」）
	m.hand_row.size_flags_stretch_ratio = 2.6
	m.hand_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.hand_row.resized.connect(m._layout_hand)
	root.add_child(m.hand_row)
	# 牌桌（只是氛围）：垫在手牌区最底下，第一张牌叠上去之前就在
	m.table_felt = TableFelt.new()
	m.table_felt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.hand_row.add_child(m.table_felt)
	m.table_felt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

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

	root.add_child(bottom)

	var bottom_vb := VBoxContainer.new()
	bottom_vb.add_theme_constant_override("separation", 8)
	bottom.add_child(bottom_vb)

	# ---- 信息区 ----
	var info_row := HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 16)
	bottom_vb.add_child(info_row)


	# 血条撑满中间；保险是它上面那条蓝段，不再是旁边的「保险 15」
	var armor := _armor_bar(m, Vector2(260, 24))
	m.bankroll_bar = armor["bar"]
	m.bankroll_ins_bar = armor["ins"]
	m.bankroll_bar_text = m._style_bar(m.bankroll_bar, m.C_GOLD)
	info_row.add_child(armor["wrap"])


	# ---- 操作区 ----
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	bottom_vb.add_child(action_row)

	# 「押注 / 成功率」两个说明标签已删：卡上就写着押几、成功率多少，
	# 标签每回合都占一行宽，删掉后三张卡能往左挪、每张更宽
	for i in range(1, GameData.MAX_BET + 1):
		action_row.add_child(m.bet_ui.make_card(i))

	m.bet_hint_label = Label.new()
	m.bet_hint_label.add_theme_font_size_override("font_size", 16)
	m.bet_hint_label.add_theme_color_override("font_color", Color(0.88, 0.82, 0.70))
	action_row.add_child(m.bet_hint_label)

	# 筹码 / 保险 跟着押注走：它们三个是同一个决定（押几、手里几张码），
	# 放到本金条那头会隔着大半个屏幕。上面那行只剩「本金」一根条，也不再挤。
	var info_gap := Control.new()
	info_gap.custom_minimum_size = Vector2(18, 0)
	action_row.add_child(info_gap)

	m.chips_label = Label.new()
	m.chips_label.add_theme_color_override("font_color", Color("#8FE0B0"))
	m.chips_label.add_theme_font_size_override("font_size", 18)
	m.chips_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	action_row.add_child(m.chips_label)


	var action_spacer := Control.new()
	action_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_row.add_child(action_spacer)

	# ---- 焦点：倍率 ----
	# 屏幕上只有一个大数字，就是这个。伤害不写在它旁边，而是写在「收手」按钮上
	# —— 原来「倍率 ×N　兑现系数 0.x → 收手 N 伤害」挤在一行里，没有任何一个是重点。
	var mult_box := VBoxContainer.new()
	mult_box.add_theme_constant_override("separation", -4)
	mult_box.alignment = BoxContainer.ALIGNMENT_CENTER
	action_row.add_child(mult_box)

	var mult_caption := Label.new()
	mult_caption.text = "倍率"
	mult_caption.add_theme_font_size_override("font_size", 12)
	mult_caption.add_theme_color_override("font_color", m.C_TEXT_DIM)
	mult_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mult_box.add_child(mult_caption)

	m.multiplier_label = Label.new()
	m.multiplier_label.text = "×1.0"
	m.multiplier_label.add_theme_color_override("font_color", m.C_GOLD)
	m.multiplier_label.add_theme_font_size_override("font_size", 46)
	m.multiplier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mult_box.add_child(m.multiplier_label)

	# 收手单独一行、靠右：窄屏时押注行（三张卡 + 筹码 + 倍率）不会把它挤出屏幕
	var end_row := HBoxContainer.new()
	end_row.add_theme_constant_override("separation", 10)
	end_row.alignment = BoxContainer.ALIGNMENT_END
	bottom_vb.add_child(end_row)

	m.end_turn_button = Button.new()
	m.end_turn_button.text = "收手"
	m.end_turn_button.custom_minimum_size = Vector2(190, 52)
	m.end_turn_button.tooltip_text = "结束你的回合并把倍率结算成伤害。括号里是这一下会打出多少。"
	m.end_turn_button.add_theme_font_size_override("font_size", 20)
	m.end_turn_button.add_theme_stylebox_override("normal", m._make_box(Color("#3A2F14"), m.C_GOLD_DIM, 10, 2))
	m.end_turn_button.add_theme_stylebox_override("hover", m._make_box(Color("#54431A"), m.C_GOLD, 10, 2))
	m.end_turn_button.add_theme_stylebox_override("pressed", m._make_box(Color("#6B5520"), m.C_GOLD, 10, 2))
	m.end_turn_button.add_theme_color_override("font_color", Color("#FFE9AE"))
	m.end_turn_button.add_theme_color_override("font_hover_color", Color("#FFF6D8"))
	m.end_turn_button.pressed.connect(m._on_end_turn_pressed)
	end_row.add_child(m.end_turn_button)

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


# 本金条 = 三层：黑胶囊底 → 蓝色（保险）→ 金色（本金）。
#
# 条的宽度是固定的（EXPAND_FILL 撑满可用宽度），填充比例按 max_bankroll 算 ——
# 所以以后加血量上限，条也不会变长，只是每一格变短。
# 蓝段只画保险的量，并且从**最左端**起画、盖在本金那段头上：金条那条 fill 把
# 0..本金 铺满，蓝段再压住它的左端 0..保险。所以金条的 background 必须留空
# （见 main.gd 的 _style_bar），否则那块黑底会把下面的蓝段整块遮掉。
static func _armor_bar(m, min_size: Vector2) -> Dictionary:
	var wrap := Control.new()
	wrap.custom_minimum_size = min_size
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var r := int(round(maxf(min_size.y, 18.0) * 0.5))

	var bg := Panel.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_theme_stylebox_override("panel",
		UiTheme.make_box(Color(0, 0, 0, 0.5), Color(1, 1, 1, 0.06), r, 1))
	wrap.add_child(bg)

	var bar := ProgressBar.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.custom_minimum_size = min_size
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(bar)

	# 蓝段必须画在金条**上面**：它只画保险那一点量，从最左端起，盖住金条的头。
	# 反过来（蓝在下、金在上）的话，金条那 0..本金 的填充会把蓝段整段压掉，
	# 屏幕上就只剩一条金条 —— 这是第一次做完「左叠」后看不见蓝色的原因。
	var ins := ProgressBar.new()
	ins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ins.custom_minimum_size = min_size
	ins.show_percentage = false
	# 默认 value 会被夹在 max_value 以内，那样「本金 + 保险 > 上限」就画不满整条；
	# 允许超出之后，超过上限的部分自然停在同一位置（满条），正是想要的封顶效果。
	ins.allow_greater = true
	ins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 半透明（0.55）：蓝段压住金条左端时不是「换掉」那段颜色，而是和金叠成青色 ——
	# 这样「金条有多长 = 本金有多少」这个直觉还在，不会被蓝段吃掉 18%。
	ins.add_theme_stylebox_override("fill",
		UiTheme.make_box(Color(0.37, 0.56, 0.77, 0.55), Color(0, 0, 0, 0), r, 0))
	ins.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	wrap.add_child(ins)

	return {"wrap": wrap, "bar": bar, "ins": ins}
