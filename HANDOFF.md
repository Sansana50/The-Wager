# 项目状态（交接用）

> 这一节是**技术交接**，比下面那些叙述性章节先读。
> 最后更新：2026-12-04，**<!-- TEST_COUNT -->56<!-- /TEST_COUNT --> 个测试全绿**（敌人 AI、每日挑战、三套难度基准牌组、五个新天赋、手柄全覆盖都已上）。

## 1. 基本盘

| 项 | 值 |
|---|---|
| 项目路径 | `C:\Users\Administrator\Documents\deepseek-harness\default-workspace\godot-m0`（仓库根就是这一层） |
| 引擎 | Godot **4.7.2**，`project.godot` 里 `config/features=PackedStringArray("4.7")` |
| 引擎可执行文件 | `C:\Users\Administrator\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe`（用 console 版才有 stdout） |
| 项目名 | `下注`（`config/name`）→ **用户数据目录是 `C:\Users\Administrator\AppData\Roaming\Godot\app_userdata\下注\`** |
| 入口场景 | `res://menu.tscn`（`run/main_scene`） |
| 渲染器 | `mobile`（`renderer/rendering_method.mobile="mobile"`），不是 forward_plus |
| 窗口 | 基准 1280×720，`stretch/aspect="expand"`，可全屏 |
| 版本控制 | 本地 git，分支 `main`，身份 `dsh-agent / dsh-agent@localhost` |
| 打包 | `export_presets.cfg` 在仓库根；`python tools/build_release.py` 先跑全量测试再导出 Windows / Android。Windows 包已重打（12-03），Android 待装 SDK + JDK 17 |

### 四条常用命令

```bash
GODOT="C:/Users/Administrator/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe"
P="C:/Users/Administrator/Documents/deepseek-harness/default-workspace/godot-m0"

"$GODOT" --path "$P" main.tscn                              # 跑游戏
"$GODOT" --headless --path "$P" --script res://tests/test_combat.gd   # 跑单个测试
"$GODOT" --path "$P" main.tscn -- shotbattle                # 自拍截图（见下）
"$GODOT" --headless --path "$P" --check-only --script res://scripts/xxx.gd  # 单文件语法检查
```

**截图落点固定是 `C:/Users/Administrator/AppData/Roaming/Godot/app_userdata/下注/shot.png`**，跑完会打印一行 `SHOT_SAVED:<路径>`。别去读旧目录 `Roguelike Card M0/shot.png`（那是改名前的残留，会让你以为截图没生成）。

## 2. 目录与文件地图

307 个受版本控制的文件（含 95 个 `.uid`），其中 **40 个脚本**、**<!-- TEST_COUNT -->56<!-- /TEST_COUNT --> 个测试**、**29 个工具**、**2 个 shader**。

| 目录 | 负责什么 |
|---|---|
| `scripts/` | 全部游戏逻辑与界面（没有编辑器里搭的场景，见 3.2） |
| `tests/` | 53 个 `SceneTree` 无头测试，一个文件一件事 |
| `tools/` | 一次性 / 开发期脚本（Python 做图与文档、GDScript 导出内容） |
| `docs/` | 设计文档 + `docs/img/` 里由游戏本体渲染出来的卡面图 |
| `assets/enemies/` | 15 张敌人立绘（占位，`gen_enemy_art.py` 生成） |
| `shaders/` | `card_foil_2d.gdshader`（卡面镭射）、`rounded_mask.gdshader` |
| 根目录 | `menu.tscn` / `main.tscn` / `shop.tscn` / `codex.tscn` / `foil_studio.tscn` 等场景壳，都只挂一个脚本 |

### 关键脚本（按重要度）

| 文件 | 行数量级 | 职责 |
|---|---|---|
| `scripts/game_data.gd` | ~1500 | **唯一数据源**：36 张卡 + 三级数值 + 三级文案 + 27 个天赋 + 15 个敌人 + 三档难度 + 价目表 + 高亮规则 |
| `scripts/combat.gd` | ~700 | 一场战斗的全部规则：押注、结算、爆牌、庄家行动、腐蚀降级、seed |
| `scripts/gambler.gd` | ~150 | 单侧的牌堆状态机：手牌 / 抽牌堆 / 弃牌堆 / **limbo** / 筹码 / 保险 |
| `scripts/main.gd` | ~2185 | 战斗界面与整局流程（历史上最大，已瘦身六轮，仍有 2185 行） |
| `scripts/main_ui.gd` | ~600 | 从 main.gd 拆出来的**界面骨架**（血条、庄家区、桌面、押注行、日志） |
| `scripts/card_view.gd` | ~700 | 卡面渲染：真值卡面 / 牌背 / 小卡 / 天赋竖卡 / 镭射层 |
| `scripts/overlays.gd` | ~700 | 所有覆盖层：奖励三选一、卡店、当铺、事件、结算、撤离 |
| `scripts/dice_overlay.gd` | ~140 | 骰子演出：两个十位骰缓出计数、点击落定；autoload 由 main 注入（无头测试里能跑） |
| `scripts/log_view.gd` | ~90 | 战斗日志：完整记录 + 单行 ticker；演出期间 hold、骰子落定后 flush |
| `scripts/bet_row.gd` | ~150 | 押注卡一排：三档的构建 / 刷新 / 悬停 / 点选转发；select_bet 仍留在 main（要过教学闸门） |
| `scripts/table_hud.gd` | ~220 | 牌桌 HUD：血条、伤害/倍率显示、立绘与悬停说明；main 创建后 `setup(self)`，本文件不持有战斗状态 |
| `scripts/profile.gd` | ~300 | 存档、难度、金币、图鉴进度、存档续跑 |
| `scripts/juice.gd` | ~250 | 手感层：飘字、飞行、血条追赶、收手演出 |
| `scripts/shot.gd` | ~400 | 截图模式的全部 `-- shot*` 分支（**往这里加新图**） |
| `scripts/settings.gd` | ~300 | 9 项设置 + ConfigFile + `lock_disk()` |
| `scripts/ui_theme.gd` | ~200 | 颜色常量、`make_font()`、`make_box()`、按钮/标签工厂 |

### <!-- TEST_COUNT -->56<!-- /TEST_COUNT --> 个测试

`test_archetypes` `test_audio` `test_augments` `test_bugfix` `test_card_layout` `test_card_levels` `test_cards` `test_codex_search` `test_combat` `test_content` `test_desc_bet` `test_enemy_art` `test_enemy_strength` `test_events` `test_extract_flow` `test_face_lv` `test_fusion` `test_hidden_card` `test_invariants` `test_juice` `test_modes` `test_music` `test_preview` `test_resume_flow` `test_rewards` `test_run_save` `test_save` `test_save_guard` `test_scenes` `test_seed` `test_settings` `test_sfx` `test_stage` `test_stage_odds` `test_theme_var` `test_tutorial` `test_tutorial_play` `test_ui` `test_zones` `test_daily` `test_daily_flow` `test_enemy_ai` `test_bench_decks` `test_bench_odds` `test_augments_new` `test_hand_overflow` `test_touch_preview` `test_touch_dealer` `test_pad` `test_pad_menus` `test_foil` `test_cheat` `test_augment_audit` `test_deck_sort` `test_events_audit` `test_touch_dealer` `test_touch_dealer`

## 3. 架构决策（改东西前必须知道）

### 3.1 数据：全是 GDScript 静态常量表，**没有 .tres / .json**

`game_data.gd` 里 `const CARDS := [...]`、`const OPPONENTS := [...]` 就是数据库。理由：改数值不用开编辑器，diff 可读，测试能直接读。

- 卡实例是 `{id, lv, affix, uid}` 字典，**uid 是身份**，`id` 是模板。判「同一张卡」用 uid，判「同名卡」用 id。
- 三级数值在 `CARD_LV`，三级文案在 `CARD_DESC`，策略文案在 `CARD_STRATEGY`（不含数字，防三处漂移）。
- 用户覆盖：`user://card_overrides.cfg` 里 24 张卡的文本会**盖住** `CARD_DESC`，战斗中的动态数字叠在覆盖文本之上。

### 3.2 界面：全部用 GDScript 现搭，**没有编辑器里摆的场景**

`.tscn` 只负责「挂一个脚本」。所有控件在 `_ready()` / 工厂函数里 `new()` 出来。理由：AI 改 UI 不需要开编辑器。

**代价**：布局问题只能靠 `dump_layout.gd` 打坐标，而且 **Label 的 `size.x` 常是 1.0**（受最小尺寸约束），只有设了 `custom_minimum_size` 的控件坐标可信。

### 3.3 通信：**没有事件总线 autoload**

`project.godot` 的 `[autoload]` 只有一个 `Music`（跨场景 BGM）。`McpInteractionServer` 被注释掉了。

- 战斗内用 `Combat` 的 signal：`message` / `state_changed` / `card_degraded` / `busted` / `round_started`。
- 界面层大量**直接调用**（`m._refresh_ui()` 这类），不是解耦架构。改一个函数的签名要 grep 全项目。

### 3.4 输入：**键盘/鼠标 + 触屏 + 手柄**

键盘只有 `ui_cancel`（关覆盖层，8 个界面各自 `_handle_back()`）。桌面鼠标走 `gui_input` + 轮询；触屏与手柄另有两套入口：

- 悬停查看（桌面）：`main._process()` 里 `_update_preview_at(get_global_mouse_position())`（单源轮询，**不要改回 `mouse_entered` 信号**，以前两套驱动打架出过三个 bug）。悬停显示「打之前的数 → 打之后的数」；**唯一例外是梭哈**（70% 概率本次涨幅 ×2）——有它在场只关倍率/收手两项，筹码/保险照常显示。押注卡的成功率也按悬停的那张牌实时算（加倍 +15% 爆率、觉察 −cut、读心首张必不爆都会变数字）。
- 庄家手牌翻面（桌面）：同样在 `_process` 里 `_update_dealer_hover(mouse)`。
- 触屏（`_touch_mode = DisplayServer.is_touchscreen_available()`）：**点一下选中预览、再点同一张才打出**，点空白取消；点庄家牌翻看、再点收起。第一下点击放在教学联锁之前，不会弹「先做这一步」。
- 触屏（2026-12-05 补）：**点庄家牌翻面、再点同一张收起**。原来只有鼠标悬停那条路，
  触屏点开之后就收不回去（README 写了这条行为但代码从没实现，`test_touch_dealer` 现在锁住）。
  另外首次进战斗会飘一行「点一下选中，再点同一张打出」——触屏没有悬停，不说明白就是「点了没反应」。

- 触屏（2026-12-05 补）：**点庄家牌翻面、再点同一张收起**。原来只有鼠标悬停那条路，
  触屏点开之后就收不回去（README 写了这条行为但代码从没实现，`test_touch_dealer` 现在锁住）。
  另外首次进战斗会飘一行「点一下选中，再点同一张打出」——触屏没有悬停，不说明白就是「点了没反应」。

- 手柄（`scripts/pad.gd`，按设备名自动判断布局：Xbox 系=标准布局、Switch/任天堂系=任天堂布局，`InputMap` 动作由 `Pad.register()` 注册；插拔手柄自动重绑）：

| 手柄 | 物理位置（Switch / Xbox 标准布局） | 作用 |
|---|---|---|
| A | 右 | 确认：菜单里按按钮；战斗里两段式（第一下选中预览、第二下打出） |
| B | 下 | 取消：取消选中 / 关闭面板 |
| 十字键 / 左摇杆 | — | 手牌左右移动、押注档位上下切换、菜单焦点导航 |
| Y | 左 | 收手 |
| X | 上 | 翻看庄家牌（循环，到头收起） |
| L / R 肩键 | — | 押注档位上一档 / 下一档 |
| BACK / View | — | 战斗里打开「本局战况」（右上的「牌组」按钮在战斗接管期间点不到，单独留了入口） |

Godot 的 `JOY_BUTTON_*` 按 Xbox 物理位置命名（A=下、B=右、X=左、Y=上），Switch 手柄物理位置相反，所以 `pad.gd` 按设备名（`Input.get_joy_name()` 含 nintendo/switch/joy-con/pro controller → 任天堂布局，其余 → 标准布局）选映射；插拔手柄触发 `Input.joy_connection_changed` 自动重绑。战斗进行中手柄事件走 `main._input()`（优先于焦点导航，避免押注按钮抢键）；菜单/面板走 Godot 内置焦点导航。

**卡片类面板也要能手柄选**（2026-12-04）。模式桌、起始牌组、天赋三选一、战利品、手牌超上限丢牌这五处是 `PanelContainer + gui_input` 的「卡片」，不是 `Button` —— 它们原本只有鼠标能点（`focus_mode` 是默认的 `NONE`，方向键直接跳过），手柄从开局第一屏就卡死。现在每张卡都进焦点链（`_make_focusable()`：`FOCUS_ALL` + 焦点描金边 + 面板弹出自动抓第一张），`gui_input` 里认 `ui_accept` 等价于点击。战利品的卡有翻牌动画（开局 `visible = false`），焦点挂在外面那层 `box` 上。

**绑定必须写 `device = -1`**（2026-12-04 第二个手 bug，比上面那个更致命）。`InputEventJoypadButton.new()` 的 `device` 默认是 **0**，`_bind()` 里不显式覆盖，动作就只认 0 号手柄。一台机器上有多手柄设备很常见（本机实测 3 个：`XInput Controller` + 两个 `Controller (XBOX 360 For Windows)`），玩家的物理手柄一旦落在 1/2 号，**所有按键都匹配不上**——症状和「手柄没插」一模一样。`pad.gd` 的 `_bind()` / `_bind_axis()` 现在都显式写 `device = -1`，`test_pad` 有一条断言锁住它（检查 `ui_*` / `pad_*` 里每个 joypad 事件的 device）。

**A / B 对调是另一类「A 键没反应」**（2026-12-04 第三个坑）。设备名只说明驱动、不说明手柄：一台 Switch 手柄走 XInput 时名字会显示成 `XInput Controller`，`detect_layout()` 认不出来 → 按标准布局处理 → 玩家按物理 A（右）报上来的是 `JOY_BUTTON_B`，被当成「取消」。**症状和「A 键坏了」一模一样**（自检里 B / X / Y / 十字键全有，唯独 button 0 没有）。现在 `Settings.pad_layout` 三档：`auto`（按设备名猜）/ `standard`（Xbox）/ `nintendo`（Switch），设置页「手柄」一节可手选，选完立即重绑；`ui_accept` 另外绑了 START 做备用确认。

**手柄自检**：双击 `手柄自检.bat`（或 `godot --path . --script res://tools/pad_live_test.gd`）打开一个诊断窗口，按手柄上任何键，屏幕上直接显示「Godot 收到哪个 button / 被映射成哪个动作」。**必须带窗口跑**——headless 枚举不到手柄（同一台机器：窗口模式 3 个设备、headless 0 个），所以别用 `--headless` 跑这个，也别用 headless 结果判断「手柄有没有被认出来」。

**二级场景有默认焦点**：卡组 / 卡店 / 合成 / 当铺 / 图鉴 / 设置一进来，`UiTheme.focus_first(self)` 就把焦点交给第一个可点控件；主页的「牌库」「教学局」二级面板打开时抓面板内第一个按钮，关掉时还回打开前那个（不然焦点悬空，方向键又「没反应」）。

### 3.5 存档：5 个 `user://` 文件 + 无痕模式

| 文件 | 谁写 | 内容 |
|---|---|---|
| `profile.json` | `profile.gd` | 金币、图鉴进度、难解锁、**上一局的续跑点**、天赋选择、`seen_tips` |
| `settings.cfg` | `settings.gd`（ConfigFile） | 9 项设置 |
| `card_overrides.cfg` | 编辑器（`codex.gd`） | 用户改过的卡面文本 |
| `foil_styles.cfg` | `foil_styles.gd` | 每张卡的镭射样式 |
| `shot.png` | `shot.gd` | 截图产物 |

**没有单独的 `run_save.json`**，续跑点存在 `profile.json` 里。

- `Profile.save_now()` / `load_now()` 是手写的逐字段校验（`load_now` 遇损坏 JSON 会保留原值而不是清零）。
- `persist` 默认 `false`，只有 `menu._ready` / `main._ready` 打开。
- **任何 `-- shot*` 参数都调 `lock_disk()`**，测试与截图绝不碰玩家存档。新加测试必须自己 `lock_disk()`（`test_save` / `test_settings` 已有范式）。

### 3.6 测试判据：退出码 + `^  FAIL` 行 + `SCRIPT ERROR`

**不能只看 "ALL PASS" 字符串**——早期有 4 个测试本来就不打印这句话。正确判法：

```bash
out=$("$GODOT" --headless --path "$P" --script res://tests/test_xxx.gd 2>&1); rc=$?
echo "$out" | grep -c "^  FAIL"      # 必须为 0
echo "$out" | grep -c "SCRIPT ERROR" # 必须为 0
# rc 必须为 0
```

一次跑全部要用循环 + 上面三条判据，**不要**依赖某一行输出。

### 3.6 镭射：两套语义，别混

同一套 shader，两种完全不同的用途：

- **工坊**（`FoilStyles._map`，键是 `card_id`，存 `user://foil_styles.cfg`）——给「**这一类**卡」设的默认外观。同一张「压注」不管哪一份实例、合成过几次，长出来都一样。
- **掉落**（卡实例上的 `foil` / `foil_seed`）——**收获的卡随机爆镭射**。样式 1-15 随机，参数（光带密度 / 流速 / 强度）也由 `foil_seed` 派生，所以同一款样式在两张卡上也不完全一样。

渲染优先级（`card_view.gd`）：**彩蛋（熔岩裂缝 9 + 固定参数）> 实例自带 > 显式 `force_style` > 工坊默认**。

掉率（`FoilStyles.DROP_RATES`，按收获来源分档，不给每张卡都 roll）：战利品 12% / 大 Boss 35% / 合成 15% / 卡店进货 5% / 每日首胜保底 1 张。**熔岩裂缝不进随机池**，它是彩蛋专属，也是唯一固定参数的一款。

强度必须按样式校准（`STYLE_GAIN` / `STYLE_CAP`）：金箔、光变油墨是整片着色，0.30 就把深绿底冲成米色、文字对比度掉光，压到 0.55 倍且上限 0.22；星屑、雨幕是点状线状，同样数值在深色底上几乎看不见，放大到 1.3 倍。**星屑是闪烁型（`pow(sin,6)`），静态截图多半抓在暗的那一瞬，别用截图判断它亮不亮。**

`band_freq` / `band_speed` 读盘时会被钳到 0.4~2.4 / 0.05~0.50（和 `derive()` 同一区间）。工坊以前没有钳制，盘上存过 `band_freq=6.0`——光带密到 6 倍时平滑箔面会糊成一层均匀淡色，**表现就是「普通卡没有特效」**。

### 3.7 秘籍 1 与彩蛋「底牌」的特权

**秘籍 1**：在主页敲 `↑↑↓↓←→←→ABAB`（键盘方向键 + 字母 A/B），直接得到一张彩蛋「底牌」。`menu.gd` 的 `_input` 里只记录序列、**不消费事件** —— 方向键同时还要负责按钮焦点导航。敲错会从头数，中途敲到序列第一个键也算重新开始。

**底牌的两条特权**（`combat.gd`）：
- **押注永远成功**：四个区（手牌/抽牌堆/弃牌堆/limbo）里只要有底牌，`would_bust` 一律改成 false。安静生效，不发消息——它是稳定状态，不是一次性道具。
- **永远不会被破坏**：腐蚀（`_corrode_player`）算最高等级和挑候选时都跳过底牌。否则它会成为「等级最高」的那张，第一个被降级。

## 4. 已完成模块

| 模块 | 关键文件 | 提交 / 说明 |
|---|---|---|
| 战斗核心（同规则对赌） | `combat.gd` `gambler.gd` | 伤害 =（兑现系数 + 加成）× 倍率²，倍率**无上限** |
| 36 张卡 × 三级 × 词条 | `game_data.gd` `CARD_LV` `CARD_DESC` | 等级管数值、词条管机制，融合产物无词条 |
| 15 个敌人 | `game_data.gd` `OPPONENTS` + `combat.gd` `DEALER_AI` | 打法表按 id 给每个敌人专属节奏（`cards/bets/guard_first/double_at`），教学副本走 `tutorial` 旧行为；`dealer.damage_mult = 1 + 6% × 阶段`（阶段 7 → +42%，教学不变） |
| 三档难度 | `game_data.gd` `MODES` `profile.gd` | 新手（免费入场 / `lose_deck:false` / 金币 ×0.2）、普通（100 金 / ×1.0）、困难（233 金 / ×4.0）；血量 100/200/280、每阶段 3/5/7 场 |
| 搜打撤无尽流程 | `main.gd` `overlays.gd` | **阶段无尽**，每阶段 3/5/7 场（按难度），打完选「收手 / 继续下一阶段」；敌人每阶段更厚 |
| 27 个天赋 | `game_data.gd` `AUGMENTS` | 五类 kind，天赋竖卡渲染 |
| 合成系统 | `fuse_screen.gd` `profile.gd` | 3 同名同级 → +1 级；收集 ≥11 才解锁；带词条素材要二次确认 |
| 卡店 / 当铺 / 卡组 / 图鉴 | `shop_screen.gd` `pawn_screen.gd` `collection_screen.gd` `codex.gd` | 卡价 = 稀有度：`TIER_PRICE [40,80,140]` × `PRICE_LV_MULT [1,3,9]` × 词条 1.45 |
| 教学局三课（6 / 3 / 6 幕） | `tutorial.gd` `tutorial_bar.gd` | 一场真的对局，不是假动画 |
| 存档 + 续跑 | `profile.gd` | `8f2d78c` |
| 9 项设置 | `settings.gd` `settings_panel.gd` | 覆盖层实现（不是独立场景，否则丢本局） |
| 音频 13 音效 + 1 BGM | `audio.gd` `sfx.gd` `music.gd` | 合成音，0 外部素材 |
| 卡面镭射（2D 加色层） | `shaders/card_foil_2d.gdshader` `foil_styles.gd` | 15 种样式，工坊可调，按 `card_id` 存 |
| 卡面等级三色 | `card_view.gd` | Lv1 绿 / Lv2 蓝 / Lv3 紫，罗马数字与档位字同色 |
| 结算演出四处 | `juice.gd` `overlays.gd` `main.gd` | `0331553`（赢的退场 / 战利品翻牌 / 收手滚倍率 / 撤离滚金币） |
| 战斗卡面动态数字 | `game_data.gd` `desc_at_bet()` | 押注档位一变，手牌描述里的公式换成真数字（`ccebfe1`） |
| 手牌节奏 + limbo + seed | `combat.gd` `gambler.gd` | 开场抽 3、之后每回合抽 2、上限 6（超出上限的牌先留在手里，回合结束由玩家挑丢）；开局 3 筹码、每回合回 2；牌堆 limbo 修掉「抽到正在打的牌」；`setup(..., seed)` 可复现 |
| 隐藏卡「底牌」 | `ace_shot.gd` | 零爆牌击败庄家·本尊掉落，图鉴不显示 |
| Word/PDF 说明书 | `tools/build_doc.py` | 32 页，数字全部由 `tools/dump_content.gd` 从代码导出 |
| 一键测试 / 出包 | `tools/run_tests.py` `tools/build_release.py` | `run_tests.py` 循环跑全部测试并按「退出码 / FAIL / SCRIPT ERROR」汇总；`build_release.py` 测试全绿后按预设导出，一条命令替代手敲 |
| 天赋/卡联动审计 | `tools/audit_augments.py` `tests/test_augment_audit.gd` | 静态：每个天赋/卡 id 有没有被逻辑消费（定义了却没人读 = 静默不生效）；行为：38 天赋单独应用 + 38×36 逐对冒烟 |
| 手机分辨率模拟 | `tools/shot_device.gd` | 按真机 stretch 规则（逻辑高度 720、宽度按屏幕比例外扩）渲染任意场景截图，用来核对 20:9 等异形屏下的排布；必须带窗口跑 |
| 手柄自检 | `tools/pad_live_test.gd` + `手柄自检.bat` | 双击打开，按手柄任意键看「收到了什么 / 映射成哪个动作」；必须带窗口（headless 枚举不到手柄） |
| 巡检三件套 | `tools/shot_screens.gd` `tools/inspect_bot.gd` `tools/check_card_wrap.gd` | `shot_screens`：截任意场景（`shot.gd` 只截得到战斗界面，主页/卡店/当铺这些走它）；`inspect_bot`：自动打完几整局，只报崩溃/卡死/数值异常，`-- --runs N --mode X --bet N`；`check_card_wrap`：量每个卡面尺寸下描述文案的折行，找出「末行只剩标点」的卡 |

### 文档

- **`docs/下注-转档_v1.docx` / `.pdf`**（A4，17 页）：完整转档 —— 三样东西、一局怎么走、牌组四层、天赋、十五种对手、骰子、四个流派、五篇关系散文、六个新职业、十张 B/C/D 卡、界面与新人指引。
- **`docs/下注-介绍手册_v1.docx` / `.pdf`**（A4，4 页）：给第一次坐到牌桌上的人，一分钟看懂一局。
- **`docs/平衡报告_v2.md`**：难度、收益、掉落的实测记录与待观察清单。
- 源稿：`docs/转档_下注_v1.md`、`docs/介绍手册_v1.md`（改文字改这两份，再用排版脚本重新导出）。

## 5. 未完成 / 进行中

1. ~~**平衡待定**~~：**2026-12-02 已用「B 档」敌人 AI 解决**。每个敌人按 `DEALER_AI` 专属打法挑牌、会收手 —— 押 1 的敌人改打 4 张（≈20/回合），押 2 的改打 2 张（≈39/回合，荷官 44），押 3 本尊仍 39。新手庄家与三个教学副本（`rule="tutorial"`）保持旧行为，教学台词里的「庄家回手 13」不受影响。实测胜率（玩家押 3）：tier1 ≈ 59-68%、账房 36%、荷官/本尊 ≈ 50-54%。`test_enemy_strength` 已按实测重填，另有 `test_enemy_ai` 锁打法表。**方案 A（2026-12-02）**：庄家最终伤害 `damage_mult = 1 + 6% × 阶段`（阶段 1→1.0、阶段 3→1.12、阶段 7→1.42），补上玩家靠牌组升级/天赋/词条拉开的成长差；教学 stage 0 恒 1.0。`test_enemy_ai` 锁了 1.0/1.18/1.42 三个值。
2. ~~**`build/` 需要重打**~~：**2026-12-03 Windows 包已重打**（`python tools/build_release.py`，46 测试全绿后导出，exe 109 MB + pck 7.8 MB；顺手修了导出后音乐失效）。APK 还是 11-27 的，重导要先装 Android SDK + JDK 17。
3. **敌人立绘是占位**：`assets/enemies/*.png` 由 `tools/gen_enemy_art.py` 程序生成，等真美术。
4. ~~**每日挑战没有入口**~~：**2026-12-01 已做完**。主页「开始游戏」下方是「每日挑战 12 月 1 日」按钮
   （`menu.gd` 的 `_start_daily` → `Profile.daily_request`）。规则：固定普通场、**免入场费**、用你自己的牌组；
   整局所有抽选（对手 / 战利品 / 插曲 / 天赋 / 骰子）都走同一条日期种子（`GameData.daily_date()` →
   `daily_seed_for()`，main 的 `_rng`），**同一天所有人同一副牌序**。首次撤离通关额外 +200 金
   （`GameData.DAILY_BONUS`），`Profile.daily_date` 保证同一天只发一次；中途退出可续跑，`rng_state` 接着走。
   测试：`test_daily` / `test_daily_flow`。
5. ~~**教学局只到第二课**~~：**2026-12-01 已做完**——第三课「押 2 的份量」六幕已上（`tutorial.gd` 的 `L3_*` 表 + `main.gd` 的 `tut_lesson == 3` 分支）。主页「教学局」→「进阶」→「第三课」。闸门锁押 2、给 6 点筹码、对手 200 血，最后两幕讲赌注的份量。测试：`test_tutorial` 的 L3 段 + `test_tutorial_play` 的第三课端到端。

## 6. 已知问题 + 试过但无效的方案

### 6.1 已知问题

| 问题 | 现状 |
|---|---|
| `test_content` 的「Lv3 透支」偶发失败 | **2026-12-02 已修**：根因是测试没固定爆牌判定——透支 10% 爆率，爆牌后 `busted` 信号同步结束回合，新回合把筹码拉回上限，断言自然挂。测试改为 `forced_bet_roll = 0.99` 固定不爆 |
| 爆率上限 | **2026-12-02 已按用户要求取消**：不再有 0.85 / 0.95 封顶，只保留 0~1 概率边界（`gambler.gd` 的 `clampf`）。`bet_row.gd` 里的 0.85 只是「赌命」显示阈值，不是限制 |
| `-- shotbattle` 落点不稳定 | 有时落在「选择你的牌组」；`-- shottutorial` 最稳 |
| 桌面中间空 | 倍率曾搬到正中（`21f5544`），被用户否掉，已 `Revert`（`5ce4d71`） |
| MCP 的 `godot_*` 工具**全坏** | `bridge spawn failed: spawn node ENOENT`。**不要修**，直接用 `ops_bash` 拉 exe（见 1 的命令） |
| `main.gd` 仍 2185 行 | 已瘦身六轮（`ab239f4` `2059b16`，`b1af20e` 骰子 → `scripts/dice_overlay.gd`，日志 → `scripts/log_view.gd`，押注行 → `scripts/bet_row.gd`，牌桌 HUD → `scripts/table_hud.gd`），牌桌/手牌交互仍可拆 |
| 战利品翻牌时快速点掉面板，控制台刷 `Lambda capture ... was freed` | **2026-12-04 已修**：翻牌 tween 建在 `m.create_tween()`（绑 main）上，面板被 `clear()` 之后回调仍会跑到已释放的卡上。改成 `box.create_tween()` / `gold.create_tween()` 绑到会一起消失的节点，节点一释放 tween 自动失效。玩家快速点选就能触发，是真实竞态不是测试噪音 |
| 卡面描述末行的「。」被甩成单独一行 | **2026-12-04 已修**：中文没有标点禁则，Label 换行时会把句号挤到下一行（当铺尺寸 11/108 张、卡店与手牌各 9/108 张）。`card_view.gd` 新增 `face_desc()`，渲染时剥掉句尾「。」；`GameData` 里的原文不动（图鉴/日志照旧带句号） |
| 手柄 A/B 对调，看起来像「A 键没反应」 | **2026-12-04 已修**：设备名（`XInput Controller`）认不出 Switch 手柄，按标准布局处理，A（右）被当成取消。`Settings.pad_layout` 加 auto/standard/nintendo 三档、设置页可手选；`ui_accept` 另绑 START 备用；自检工具能现场切布局 |
| 手柄映射只认 0 号设备 | **2026-12-04 已修**：`InputEventJoypadButton.new()` 的 device 默认 0，`_bind()` 没覆盖 → 动作只绑 0 号手柄。本机枚举到 3 个设备，物理手柄落在 1/2 号时全部按键失效。改成显式 `device = -1`（任意设备），`test_pad` 加断言 |
| headless 下看不到手柄 | **不是 bug，是环境限制**：同一台机器窗口模式枚举到 3 个手柄，`--headless` 下是 0 个。所以手柄相关的手工验证和自检工具都必须带窗口跑；headless 测试里只能验证映射表，验证不了真实设备 |
| 教学横幅（z 240）压住战斗日志行 | **2026-12-04 已修**：第三课庄家区更高，日志行落到横幅的 216~274 区间，左边露出半截「你 押」。教学局直接隐藏 `log_line`（台词都在横幅上） |
| `_process` 里有调试 `print` | **已完成清理**，若再看到 `DBGHIT` 说明有人又加了没删 |

### 6.2 试过但无效（不要重复）

| 试过的 | 为什么不行 |
|---|---|
| **全 3D 牌桌**（`table3d` `hand3d` `battle3d`） | 能做出来，但**楔形 bug 修不了**（8 段 fx 里 `sqrt(edge_dist)` 取负产生 NaN，`NaN*0=NaN` 污染整块，最后靠每段加 `if (fx_x > 0.0001)` 才修掉——那是 2D shader 的修法）；且比 2D 贵得多。**已全部移除**（`147e80c`）；`assets/models/` 也已在 2026-12-02 删除（`67bd75a`） |
| **holo-cards 的 2D 箔面 v1**（照搬参考站思路） | 被判「太差」，整批回滚。真因：参考站靠 WebGL2 + HDR/glow，而项目是 `mobile` 渲染器没有那些 |
| **`viewport/hdr_2d = true`** | 会把整个 2D 画面压暗（hpline 绿从 42 掉到 15），glow 改 LDR 阈值 0.93 |
| **纯色镭射** | 像荧光笔涂抹，改成银白底掺 55% 彩虹 |
| **卡面装饰 / 卡图** | 用户明确否掉，不要再提 |
| **编辑器里改卡数值** | 用户取消了这个需求 |
| **爆率上限统一 0.85** | 用户取消（但代码里的双值还在，见 6.1） |
| **血条红色段（预告即将被打掉的血）** | 用户要求删（`7514a8b`），现在只有金=本金、半透明蓝=保险 |
| **在庄家信息行预告「下一手 N」** | 用户要求删（`ef4ec0e`）。这是主题选择（赌博=不完全信息），**不是疏漏**，不要好心加回来 |
| **牌背内层 1px 细金边** | 缩放 + 旋转后抗锯齿把它啃成虚线，像裁切线。只保留外层一道金边 |
| **倍率上限 10** | 用户要求删，倍率现在无上限，`test_card_levels` 断言了这一点 |
| **PowerShell 重写含中文的文件** | 编码必坏。用 Python `io.open(..., encoding='utf-8', newline='\n')` 或 edit/write 工具 |
| **`Array.shuffle()` 做可复现洗牌** | 它吃全局 RNG，不受 `Combat.rng` 控制。牌堆已改自写 Fisher-Yates |
| **`mouse_entered` 信号驱动悬停** | 会和 `_process` 轮询打架，出过「第一张卡无预览 / 离开卡面预览不消失 / 卡点不动」三个 bug。统一用轮询 |
| **`Label.text` 判断日志内容** | `RichTextLabel.append_text()` 不改 `.text`，断言要读 `get_parsed_text()` |

## 7. 最近一次失败的测试 / 报错原文

### 7.1 `test_enemy_strength`（2026-12-01，`32036bf` 改手牌节奏后整片挂掉，已按新机制重算期望值）

```
FAIL  新手庄家　实测 3.3／回合（期望 13.0，允许 10.7~16.2）白给率 0%
FAIL  小鬼　　　实测 3.3／回合（期望 13.0，允许 10.7~16.2）白给率 0%
FAIL  老千　　　实测 3.3／回合（期望 13.0，允许 10.7~16.2）白给率 0%
FAIL  铁算盘　　实测 3.3／回合（期望 13.0，允许 10.7~16.2）白给率 0%
FAIL  收税人　　实测 3.3／回合（期望 13.0，允许 10.7~16.2）白给率 0%
FAIL  腐蚀者　　实测 3.3／回合（期望 13.0，允许 10.7~16.2）白给率 0%
```

原因：庄家 `_dealer_act` 是「手牌打到空为止」的循环，庄家每回合只补 1 张 → 每回合只出 1 张（2026-12-02 晚玩家改为每回合摸 2 张、筹码回 2，庄家不变）。**这不是 bug，是机制变化**；期望值已按实测重算（押 1≈3.3 / 押 2≈13 / 押 3≈39），但**平衡本身仍是未决定项**（见 5.1）。

### 7.2 环境错误：MCP 的 Godot 桥

```
godot_ping → bridge spawn failed: spawn node ENOENT
```

之后本会话的 `godot_*` 工具全部 `unknown tool`。**不要试图修桥**，用 `ops_bash` + 引擎 exe 直连（第 1 节四命令）。

### 7.3 曾踩过的解析期错误（都修了，留作模式识别）

```
Parse Error: Function "r()" not found in base self.        # 静态函数里调用 var r := func(...)
Parse Error: Unindent doesn't match the previous indentation level   # 多行 lambda
Cannot infer the type with "="                            # create_tween() 要显式标 Tween
Condition "!is_valid()" is true                           # PCRE 不认 \u2013，必须用真的 – 字符
```

---
