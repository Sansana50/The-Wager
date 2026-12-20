extends RefCounted

# ============================================================
#  全局主题模板库（Theme Presets）
#
#  设计目的：把每套主题的视觉 Token 与结构分发键抽离为独立、可复制的模板字典。
#  做新主题「不只是换色」，完整规范见 docs/主题模板说明.md：
#    1. 在本文件复制 UKIYO/ASTROLABE 字典修改配色/圆角/结构键并注册到 THEMES；
#    2. 在 settings.gd 注册 THEME_MODES / THEME_NAMES；
#    3. 在 theme_flavor.gd 补齐专属卡名、天赋名/印记/描述、敌人称号；
#    4. 在 menu.gd / menu_stage.gd / main_ui.gd / table_felt.gd / bet_row.gd /
#       card_view.gd / enemy_portrait.gd / overlays.gd 接入新布局、卡面、牌背、
#       立绘、难度席位与天赋卡造型。
# ============================================================

const DEFAULT_ID := "salon"

## 模板 1：黑金沙龙（当前默认）
const SALON := {
	"id": "salon",
	"name": "黑金沙龙",
	"desc": "祖母绿绒毡、红木镶金边赌桌、哑光暖金与黑曜石面板。",

	# ---- 全局背景与舞台聚光 ----
	"bg_top": Color("#134B38"),
	"bg_mid": Color("#09261D"),
	"bg_bottom": Color("#040D0A"),
	"clear_color": Color(0.024, 0.055, 0.043, 1.0),

	# ---- 赌桌材质（战斗桌面 + 主页迎宾桌共用）----
	"table_felt": Color(0.14, 0.46, 0.34),
	"table_felt_dark": Color(0.03, 0.11, 0.08, 0.72),
	"table_mahogany": Color("#3D2114"),
	"table_mahogany_battle": Color(0.24, 0.13, 0.08),

	# ---- 面板与边框 ----
	"panel_bg": Color("#0A1A14"),
	"panel_deep": Color(0.025, 0.045, 0.038, 0.96),
	"panel_card": Color(0.030, 0.064, 0.052, 0.96),
	"panel_edge": Color("#1F3D30"),
	"panel_radius": 12,
	"modal_radius": 18,

	# ---- 主题金属色三档（高光 / 主色 / 暗部）----
	"accent_hi": Color("#F7E2A4"),
	"accent": Color("#DFB45A"),
	"accent_lo": Color("#8A6529"),

	# ---- 文本层级 ----
	"text": Color("#F7F2E6"),
	"text_dim": Color("#96ACA2"),

	# ---- 语义与警告色 ----
	"dealer": Color("#F05248"),
	"danger": Color("#E03A2E"),
	"safe": Color("#32D486"),

	# ---- 主行动按钮（推杆红金按键）----
	"cta_bg": Color("#C53429"),
	"cta_hover": Color("#DB4236"),
	"cta_pressed": Color("#962219"),
	"cta_shadow": Color("#52100B"),
	"cta_border": Color("#F7E2A4"),

	# ---- 三档赌场筹码色 ----
	"chip_1": Color("#169254"),   # 押 1：翡翠绿
	"chip_2": Color("#1E64B8"),   # 押 2：皇家蓝
	"chip_3": Color("#C83228"),   # 押 3：绯红金

	# ---- 四大流派主色 ----
	"tag_press": Color("#F04E45"), # 压
	"tag_guard": Color("#3D94F0"), # 守
	"tag_poor": Color("#AC66F5"),  # 穷
	"tag_tempo": Color("#32D486"), # 快

	# ---- 判定骰子（双十面骰 2d10）----
	"dice_tray_bg": Color(0.03, 0.06, 0.05, 0.96),
	"dice_tray_border": Color("#DFB45A"),
	"dice_tens_dark": Color("#0F1714"),   # 十位骰暗面（黑曜玛瑙）
	"dice_tens_lit": Color("#1E2C25"),    # 十位骰亮面
	"dice_units_dark": Color("#0C2019"),  # 个位骰暗面（墨翠黑金）
	"dice_units_lit": Color("#18382C"),   # 个位骰亮面
	"dice_ok_num": Color("#A8F5C8"),      # 成功刻字高光
	"dice_bad_num": Color("#FFABA3"),     # 爆骰刻字高光

	# ---- 卡牌（CardView）----
	"card_bg": Color("#0B1411"),          # 卡盒底色
	"card_desc_text": Color(0.88, 0.87, 0.82),  # 效果正文
	"card_affix_text": Color("#DFDAD0"),  # 词条正文

	# ---- 天赋（Augment）----
	"aug_bg": Color("#0B1411"),           # 天赋卡外框底色
	"aug_cabin_bg": Color(0.022, 0.030, 0.040, 0.88),  # 下半区黑曜石阅读舱
	"aug_badge_bg": Color(0.04, 0.06, 0.08, 0.92),     # 顶部圆形太阳徽章底色
	"aug_grant_bg": Color(0.03, 0.05, 0.06, 0.72),     # 赠卡微框底色
	"aug_desc_text": Color(0.90, 0.89, 0.84),          # 天赋描述正文
	"aug_rule": Color("#3D94F0"),         # 规则类天赋
	"aug_deck": Color("#AC66F5"),         # 牌组类天赋
	"aug_num": Color("#DFB45A"),          # 数值类天赋
	"aug_meta": Color("#32D486"),         # 收益类天赋

	# ---- 桌面结构风格 ----
	"table_style": "salon",
	"card_style": "salon",
	"chip_shape": "circle",
	"cta_radius": 12,
	"cta_shadow_size": 0,
	"cta_shadow_offset_y": 5,
	"rail_bg": Color(0.025, 0.045, 0.038, 0.96),
	"rail_border": Color("#8A6529"),
	"rail_border_w": 2,
	"rail_card_bg": Color("#081410"),
	"rail_card_border": Color("#1F3D30"),
	"rail_card_bw": 1,
	"btn_radius": 11,
	"toggle_on_bg": Color("#2E4A2F"),
	"menu_layout": "salon",
	"menu_tagline": "黑金赌桌 · 风险博弈卡牌",
}

## 模板 2：哥特星盘（源自 ui_proposals.html 方案 C：哥特鎏金 · 极简无框星盘风）
const ASTROLABE := {
	"id": "astrolabe",
	"name": "哥特星盘",
	"desc": "深紫黑曜底、鎏金星盘环线、神秘紫晶与无框轻透面板。",

	# ---- 全局背景与舞台聚光 ----
	"bg_top": Color("#1C1726"),
	"bg_mid": Color("#0D0B12"),
	"bg_bottom": Color("#050407"),
	"clear_color": Color(0.020, 0.016, 0.027, 1.0),

	# ---- 赌桌材质（黑曜紫晶星盘底 + 暗紫桌沿）----
	"table_felt": Color(0.24, 0.17, 0.36),
	"table_felt_dark": Color(0.035, 0.028, 0.055, 0.78),
	"table_mahogany": Color("#231932"),
	"table_mahogany_battle": Color(0.14, 0.10, 0.20),

	# ---- 面板与边框 ----
	"panel_bg": Color("#14101C"),
	"panel_deep": Color(0.035, 0.028, 0.055, 0.96),
	"panel_card": Color(0.055, 0.042, 0.082, 0.96),
	"panel_edge": Color("#3B2D52"),
	"panel_radius": 14,
	"modal_radius": 20,

	# ---- 主题金属色三档（鎏金高光 / 星盘金 / 古铜暗部）----
	"accent_hi": Color("#F7E2A4"),
	"accent": Color("#E3C98F"),
	"accent_lo": Color("#785219"),

	# ---- 文本层级 ----
	"text": Color("#F7F2E6"),
	"text_dim": Color("#A89BB8"),

	# ---- 语义与警告色 ----
	"dealer": Color("#E05246"),
	"danger": Color("#E03A2E"),
	"safe": Color("#52D9A2"),

	# ---- 主行动按钮（鎏金星环胶囊按键，对标方案 C）----
	"cta_bg": Color(0.32, 0.24, 0.11, 0.58),
	"cta_hover": Color(0.48, 0.36, 0.16, 0.78),
	"cta_pressed": Color(0.22, 0.16, 0.08, 0.78),
	"cta_shadow": Color(0.87, 0.71, 0.35, 0.28),
	"cta_border": Color("#F7E2A4"),

	# ---- 三档符印筹码色 ----
	"chip_1": Color("#4E9E8A"),
	"chip_2": Color("#7E58C8"),
	"chip_3": Color("#B83B5E"),

	# ---- 四大流派主色 ----
	"tag_press": Color("#F04E45"),
	"tag_guard": Color("#5BAEFF"),
	"tag_poor": Color("#B07CE8"),
	"tag_tempo": Color("#52D9A2"),

	# ---- 判定骰子（双十面骰 2d10）----
	"dice_tray_bg": Color(0.055, 0.042, 0.082, 0.96),
	"dice_tray_border": Color("#E3C98F"),
	"dice_tens_dark": Color("#120E1A"),
	"dice_tens_lit": Color("#261D36"),
	"dice_units_dark": Color("#171222"),
	"dice_units_lit": Color("#302345"),
	"dice_ok_num": Color("#B8F7DF"),
	"dice_bad_num": Color("#FFABA3"),

	# ---- 卡牌（CardView）----
	"card_bg": Color("#0B0910"),
	"card_desc_text": Color("#DFDAD0"),
	"card_affix_text": Color("#C8C0D4"),

	# ---- 天赋（Augment）----
	"aug_bg": Color("#0B0910"),
	"aug_cabin_bg": Color(0.040, 0.030, 0.065, 0.90),
	"aug_badge_bg": Color(0.070, 0.050, 0.110, 0.94),
	"aug_grant_bg": Color(0.050, 0.040, 0.080, 0.78),
	"aug_desc_text": Color("#E6E0EE"),
	"aug_rule": Color("#5BAEFF"),
	"aug_deck": Color("#B07CE8"),
	"aug_num": Color("#E3C98F"),
	"aug_meta": Color("#52D9A2"),

	# ---- 桌面结构风格（无框星盘 + 菱形符印 + 椭圆金环收手）----
	"table_style": "astrolabe",
	"card_style": "astrolabe",
	"chip_shape": "diamond",
	"cta_radius": 999,
	"cta_shadow_size": 14,
	"cta_shadow_offset_y": 0,
	"rail_bg": Color(0.045, 0.035, 0.068, 0.42),
	"rail_border": Color(0.89, 0.79, 0.56, 0.16),
	"rail_border_w": 1,
	"rail_card_bg": Color(0.05, 0.04, 0.08, 0.28),
	"rail_card_border": Color(0.89, 0.79, 0.56, 0.14),
	"rail_card_bw": 0,
	"btn_radius": 99,
	"toggle_on_bg": Color("#4A3566"),
	"menu_layout": "astrolabe",
	"menu_tagline": "✦ 哥特星盘 · 宿命博弈塔罗",
}

## 模板 3：和风花札（源自 theme_samples.html 方案 2：和风花札 · 百鬼夜行）
const UKIYO := {
	"id": "ukiyo",
	"name": "和风花札",
	"desc": "血月鸟居、黑漆金边绘卷、朱红方印与飘落樱箔。",

	# ---- 全局背景与舞台聚光 ----
	"bg_top": Color("#3D1714"),
	"bg_mid": Color("#1B100E"),
	"bg_bottom": Color("#0B0706"),
	"clear_color": Color(0.043, 0.027, 0.024, 1.0),

	# ---- 赌桌材质（暗朱绯褐绘卷舞台 + 黑漆木框）----
	"table_felt": Color(0.28, 0.10, 0.09),
	"table_felt_dark": Color(0.055, 0.032, 0.028, 0.84),
	"table_mahogany": Color("#24130F"),
	"table_mahogany_battle": Color(0.14, 0.075, 0.06),

	# ---- 面板与边框 ----
	"panel_bg": Color("#180E0C"),
	"panel_deep": Color(0.055, 0.032, 0.028, 0.96),
	"panel_card": Color(0.085, 0.048, 0.042, 0.96),
	"panel_edge": Color("#5A3224"),
	"panel_radius": 4,
	"modal_radius": 6,

	# ---- 主题金属色三档（高光宣纸金 / 漆金 / 暗铜）----
	"accent_hi": Color("#FFEAC2"),
	"accent": Color("#D9A441"),
	"accent_lo": Color("#7A521E"),

	# ---- 文本层级 ----
	"text": Color("#FFEAC2"),
	"text_dim": Color("#D4BE98"),

	# ---- 语义与警告色 ----
	"dealer": Color("#D93829"),
	"danger": Color("#E03A2E"),
	"safe": Color("#4E86C8"),

	# ---- 主行动按钮（朱印印章按键）----
	"cta_bg": Color("#B8241A"),
	"cta_hover": Color("#D93829"),
	"cta_pressed": Color("#7A130D"),
	"cta_shadow": Color(0.85, 0.22, 0.16, 0.48),
	"cta_border": Color("#FFEAC2"),

	# ---- 三档朱红方印押注色 ----
	"chip_1": Color("#D93829"),   # 壱注：朱红
	"chip_2": Color("#4E86C8"),   # 弐注：青波
	"chip_3": Color("#E8B954"),   # 参注：望月金

	# ---- 四大流派主色 ----
	"tag_press": Color("#D93829"), # 压：赤短
	"tag_guard": Color("#4E86C8"), # 守：青波
	"tag_poor": Color("#B06BD4"),  # 穷：紫藤
	"tag_tempo": Color("#E8B954"), # 快：望月

	# ---- 判定骰子（双十面骰 2d10）----
	"dice_tray_bg": Color(0.086, 0.047, 0.039, 0.96),
	"dice_tray_border": Color("#D9A441"),
	"dice_tens_dark": Color("#1A0E0C"),
	"dice_tens_lit": Color("#421B15"),
	"dice_units_dark": Color("#140B09"),
	"dice_units_lit": Color("#361813"),
	"dice_ok_num": Color("#FFEAC2"),
	"dice_bad_num": Color("#FF8A7A"),

	# ---- 卡牌（CardView）----
	"card_bg": Color("#140B09"),
	"card_desc_text": Color("#E6D8BE"),
	"card_affix_text": Color("#D4BE98"),

	# ---- 天赋（Augment）----
	"aug_bg": Color("#140B09"),
	"aug_cabin_bg": Color(0.075, 0.042, 0.036, 0.92),
	"aug_badge_bg": Color(0.12, 0.065, 0.052, 0.95),
	"aug_grant_bg": Color(0.09, 0.05, 0.04, 0.80),
	"aug_desc_text": Color("#EDE0CA"),
	"aug_rule": Color("#4E86C8"),
	"aug_deck": Color("#B06BD4"),
	"aug_num": Color("#E8B954"),
	"aug_meta": Color("#52D9A2"),

	# ---- 桌面结构风格（三栏绘卷 + 花札卡面 + 朱红方印押注）----
	"table_style": "ukiyo",
	"card_style": "ukiyo",
	"chip_shape": "seal",
	"cta_radius": 6,
	"cta_shadow_size": 12,
	"cta_shadow_offset_y": 0,
	"rail_bg": Color(0.078, 0.043, 0.035, 0.86),
	"rail_border": Color(0.91, 0.72, 0.33, 0.55),
	"rail_border_w": 1,
	"rail_card_bg": Color(0.085, 0.048, 0.042, 0.88),
	"rail_card_border": Color(0.85, 0.64, 0.25, 0.36),
	"rail_card_bw": 1,
	"btn_radius": 4,
	"toggle_on_bg": Color("#8C241B"),
	"menu_layout": "ukiyo",
	"menu_tagline": "✦ 百鬼夜行 · 押注绘卷",
}

## 模板 4：七圣提瓦特（Genshin Impact · 七圣召唤星海蓝金风）
const GENSHIN := {
	"id": "genshin",
	"name": "七圣提瓦特",
	"desc": "提瓦特星海深蓝、七圣鎏金边框、象牙羊皮纸字与七元素流派色。",

	# ---- 全局背景与舞台聚光 ----
	"bg_top": Color("#17284A"),
	"bg_mid": Color("#0D1830"),
	"bg_bottom": Color("#060B17"),
	"clear_color": Color(0.024, 0.043, 0.090, 1.0),

	# ---- 赌桌材质（深海绒蓝牌桌 + 星金嵌木桌沿）----
	"table_felt": Color(0.11, 0.24, 0.44),
	"table_felt_dark": Color(0.028, 0.055, 0.11, 0.78),
	"table_mahogany": Color("#2E2318"),
	"table_mahogany_battle": Color(0.16, 0.12, 0.09),

	# ---- 面板与边框 ----
	"panel_bg": Color("#0E182D"),
	"panel_deep": Color(0.035, 0.062, 0.125, 0.96),
	"panel_card": Color(0.055, 0.095, 0.185, 0.96),
	"panel_edge": Color("#385180"),
	"panel_radius": 12,
	"modal_radius": 18,

	# ---- 主题金属色三档（高光星金 / 圣金 / 古铜）----
	"accent_hi": Color("#FFF0BD"),
	"accent": Color("#E0B85C"),
	"accent_lo": Color("#7D5F24"),

	# ---- 文本层级 ----
	"text": Color("#FAF4E6"),
	"text_dim": Color("#9EB2D6"),

	# ---- 语义与警告色 ----
	"dealer": Color("#F06252"),
	"danger": Color("#E8453C"),
	"safe": Color("#4AD9A0"),

	# ---- 主行动按钮（七圣鎏金蓝宝石按键）----
	"cta_bg": Color(0.18, 0.34, 0.58, 0.88),
	"cta_hover": Color(0.24, 0.44, 0.72, 0.96),
	"cta_pressed": Color(0.12, 0.24, 0.42, 0.96),
	"cta_shadow": Color(0.88, 0.72, 0.36, 0.34),
	"cta_border": Color("#FFF0BD"),

	# ---- 三档元素骰押注色（风 / 水 / 火）----
	"chip_1": Color("#4CD9A4"),   # 押 1：风元素
	"chip_2": Color("#49A8E8"),   # 押 2：水元素
	"chip_3": Color("#F06043"),   # 押 3：火元素

	# ---- 四大流派主色（火 / 水 / 雷 / 风）----
	"tag_press": Color("#F06043"), # 压：炽火
	"tag_guard": Color("#49A8E8"), # 守：水岩
	"tag_poor": Color("#B072F5"),  # 穷：紫雷
	"tag_tempo": Color("#4CD9A4"), # 快：翠风

	# ---- 判定骰子（双十面元素骰 2d10）----
	"dice_tray_bg": Color(0.055, 0.095, 0.185, 0.96),
	"dice_tray_border": Color("#E0B85C"),
	"dice_tens_dark": Color("#101D38"),
	"dice_tens_lit": Color("#223B6B"),
	"dice_units_dark": Color("#142240"),
	"dice_units_lit": Color("#2B497D"),
	"dice_ok_num": Color("#C2FFE6"),
	"dice_bad_num": Color("#FFB0A6"),

	# ---- 卡牌（CardView）----
	"card_bg": Color("#0B1324"),
	"card_desc_text": Color("#E8E4D8"),
	"card_affix_text": Color("#BCC9E0"),

	# ---- 天赋（Augment）----
	"aug_bg": Color("#0B1324"),
	"aug_cabin_bg": Color(0.045, 0.080, 0.160, 0.92),
	"aug_badge_bg": Color(0.080, 0.135, 0.255, 0.95),
	"aug_grant_bg": Color(0.060, 0.105, 0.200, 0.80),
	"aug_desc_text": Color("#EEF2FA"),
	"aug_rule": Color("#49A8E8"),
	"aug_deck": Color("#B072F5"),
	"aug_num": Color("#E0B85C"),
	"aug_meta": Color("#4CD9A4"),

	# ---- 桌面结构风格（星盘旋转阵 + 七圣塔罗金框 + 菱形元素印）----
	"table_style": "genshin",
	"card_style": "genshin",
	"chip_shape": "gem",
	"cta_radius": 999,
	"cta_shadow_size": 14,
	"cta_shadow_offset_y": 0,
	"rail_bg": Color(0.045, 0.082, 0.165, 0.52),
	"rail_border": Color(0.88, 0.72, 0.36, 0.28),
	"rail_border_w": 1,
	"rail_card_bg": Color(0.055, 0.095, 0.185, 0.42),
	"rail_card_border": Color(0.88, 0.72, 0.36, 0.22),
	"rail_card_bw": 1,
	"btn_radius": 12,
	"toggle_on_bg": Color("#28518A"),
	"menu_layout": "genshin",
	"menu_tagline": "✦ 七圣召唤 · 提瓦特牌局",
}

## 所有已注册主题（新增主题直接往这里加键值对即可）
const THEMES := {
	"salon": SALON,
	"astrolabe": ASTROLABE,
	"ukiyo": UKIYO,
	"genshin": GENSHIN,
}


static func get_preset(id: String) -> Dictionary:
	if THEMES.has(id):
		return THEMES[id]
	return SALON


static func list_ids() -> Array:
	return THEMES.keys()
