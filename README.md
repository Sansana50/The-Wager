# 下注 · 正式版 v1.0

**你和庄家在同一张牌桌上。他不冒风险，所以你必须冒。**

> 已用 **Godot 4.7.2** 验证：55 个测试全部通过。
> `build/` 里的 Windows 包已于 **2026-12-03** 用 `python tools/build_release.py` 重打（先跑 48 个测试再导出）；APK 仍是 11-27 的旧包，重导需先装 Android SDK + JDK 17（见「打包」一节）。

---

# 项目状态（交接用）

> 这一节是**技术交接**，比下面那些叙述性章节先读。
> 最后更新：2026-12-04，**55 个测试全绿**（敌人 AI、每日挑战、三套难度基准牌组、五个新天赋、手柄全覆盖都已上）。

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

307 个受版本控制的文件（含 95 个 `.uid`），其中 **40 个脚本**、**55 个测试**、**29 个工具**、**2 个 shader**。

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

### 55 个测试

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

## 怎么跑

**玩家**：双击 `build/下注_v1.0.exe`（连同旁边的 `下注_v1.0.pck` 放在同一目录）；安卓装 `build/下注_v1.0.apk`。

**开发者**（改代码后验证）：

1. 打开 Godot 4.x。
2. 项目管理器 → **导入** → 选中本文件夹里的 `project.godot`。
3. 点右上角 **运行项目**（F5）。

进入**主页**：主列是「开始游戏」（有存档时多一颗「继续上一局」）、「每日挑战」、「教学局」；
下面一行是「牌库」「图鉴」「退出」——卡组 / 卡店 / 合成 / 当铺 收在「牌库」的二级面板里；
右上角齿轮进设置。

> 小提示：你下载的 Godot 解压后是一个**名字以 `.exe` 结尾的文件夹**，真正的程序在里面。
> 工具场景另有直达入口：双击 `镭射工坊.bat`（卡面镭射样式）。
> 想从头开始：双击 `重置存档.bat`（二次确认后删进度，音量/速度/界面缩放等设置保留）。

---

## 一局的结构（搜打撤 v2 · 无尽）

```
银行（局外，无痕存档：user://profile.json，新玩家 500）
  │  选桌：新手场 免费 / 普通场 100 / 困难场 233（血量 100 / 200 / 280）
  ▼
阶段 1: 普通 ·◆撤离点①（小Boss）   阶段 2: 普通 ·◆撤离点②   阶段 3: 普通 · 大Boss ·◆撤离点③（只能收手）
													   │
			 ┌─────────────────────────────────────────┘
			 ├─ 收手离场：本局金币全部进银行，回主页
			 └─ 继续：进入下一阶段（庄家加厚、钱更多），阶段开头给一个天赋
```

### 三张桌子（难度档位）

| | 新手场 | 普通场 | 困难场 |
|---|---|---|---|
| 入场费 | 免费 | 100 | 233 |
| 血量（没有战后回血） | **100** | 200 | **280** |
| 一个阶段的场数 | **3 场**（全 t1，末阶段才小Boss） | 5 场（t1/t2，末阶段大Boss） | 7 场（t1/t2/t3） |
| 输了 | **只丢战利品，牌组还在** | 牌组一起没 | 牌组一起没 |
| 敌人本金 | ×0.6 | ×1.0 | ×1.15 |
| 金币掉落 | ×0.5 | ×1.0 | **×4.0** |
| 战利品 | **永远裸 Lv1** | Lv2 35% · 词条 30% · Lv3 第 4 阶段起 10% | Lv2 80% · 词条 75% · Lv3 第 2 阶段起 15% |
| 天赋 | 2 个 | 3 个 | 4 个 |
| 基准牌组 撤离点① / ② | low：约 92% / 81% | mid：约 55% / 33% | mid：约 41% / 15% |

- **入场费是成本，不是血量**：血量按档位给 **100 / 200 / 280**，**没有战后回血**，一个阶段打完才回满。
  否则「困难入场费更贵」就等于「困难开局血更厚」。
- **银行不够就直接拒绝入场**：难度卡上会写「入场费 100 —— 银行只有 50」并压暗、右下角弹红字提示。新手场永远免费，所以永远还有地方可去。
- **困难场的金币 ×4 不是装饰**：难度把每一场都拉长——7 场一个阶段、没有回血，280 血要扛完 7 场，把 Lv3 从第 2 阶段
  就开到 15%，金币 ×4 是给「一套真牌组」的回报；起手牌组进去仍然是亏的（见「数值现状」）。
- **新手场是唯一不丢牌组的场子**，所以它的产出压得低：金币 ×0.5、永远裸 Lv1（连词条保底也不给）。
  安全、3 场一阶段、100 血、没有回血 —— 适合练牌组，不适合刷钱。
- **阶段无尽**（2026-12-05 改）。每深入一阶，庄家本金 ×(1 + 0.28 × 阶段数)、伤害 +6%，每 3 阶段再 +1 筹码。`RUN_STAGES = 3` 现在只剩「大 Boss 每 3 阶段来一次」和「新手场前两阶段无 Boss」两个用途，**不再是总阶段数**。
  阶段 3 的敌人总本金约是阶段 1 的 1.56 倍（5 场 → 7 场）。
- **天赋只在"新阶段开始"时给**，数量按档位（2 / 3 / 4）。拿满之后成长就到头了 —— 庄家没有。
- **破产**：本金、本局金币、本局战利品全部消失；**新手场例外**，牌组还在。
  普通 / 困难场丢掉的牌组**进当铺**（不是删除），下一局之后可以按身价 60% 赎回。
- **本金跨场次保留**：一场打完剩多少血，下一场就带多少血进场；**只有推进到新阶段才回满**。赢钱不会让你更抗打。
- **掉落 = 敌人本金的百分比**：普通局 30% · 小 Boss 60% · 大 Boss **100%**（赢走他全部本金）。
  所以阶段越深，掉落自动越厚：阶段 1 打满约 150，阶段 5 约 330（2.2×），阶段 20 约 940（6.1×）。
- **战斗界面左侧实时显示「本局收益 +N｜战利品 N 张」**（数字变动带滚动动画），右侧「牌组」按钮看当局实时牌组与已收战利品（标明「撤离成功才带得走」）；庄家信息里会写「赢下可获 +N 金币」。

**每阶段从 15 个敌人里按 tier 随机抽**。每个 tier 的池子都有 ≥3 个，所以一阶段内不会重复出场。

> **存档是无痕的**：没有「保存」按钮、没有存档栏位。银行、收藏、卡组、当铺
> 任何一次变动都会立刻写进 `user://profile.json`；设置写进 `user://settings.cfg`。
> 关掉游戏再打开，接着上次继续。

---

## 十五个敌人

| Tier | 敌人 | 本金 | 每一手 |
|---|---|---|---|
| 1 | 新手庄家 | 40 | 不接 AI，出标准牌 —— 来让你赢第一把 |
| 1 | 庄家·小鬼 | 50 | 每回合打 4 张牌（≈20 点伤害） |
| 1 | 老千 | 58 | 你的**保险效果减半**；每回合打 4 张 |
| 1 | 铁算盘 | 46 | 全是压注，**身上没有保险护体**；每回合打 4 张 |
| 2 | 收税人 | 52 | 每两回合**抽你 1 个筹码**；每回合打 4 张 |
| 2 | 抽水机 | 50 | 每回合打 4 张（多你一张） |
| 2 | 双薪 | 46 | 每回合打 4 张，纯粹比你快 |
| 2 | 霉运 | 44 | 每回合**押 2 打 2 张（≈39）**，而且真的**会爆** |
| 2 | 账房 | 50 | 先铺护甲再**押 2 打 2 张**，没有爆发就打不穿 |
| 3 | 疯子 | 52 | 押 2 打 2 张，倍率够了还会**加倍**，输出最高 |
| 3 | 荷官 | 44 | 本金薄，但**兑现系数 0.9**、押 2 打 2 张（≈44） |
| 3 | 镜像·你 | 58 | **拿你这一局带的牌组打你**，连等级都一样；每回合 4 张 |
| 3 | 双簧 | 46 | 每回合打 **6 张牌**（≈39） |
| 3 | 庄家·本尊 | 40 | 每张押 3，一手就是 **39 点**伤害 |
| 3 | 腐蚀者 | 75 | 每回合**把你等级最高的一张牌永久降一级**（这一局内）；打 4 张 |

---

## 已实现的内容

- **36 张卡**，4 个流派（压 / 守 / 穷 / 快），每流派 9 张、**9 张全不同**
- **卡实例化**：每张卡是 `{id, lv, affix, uid}`，同一张卡可以带不同的等级和词条，`uid` 让「哪张卡在卡组里」不会丢
- **12 个词条**：条件型（孤张/共鸣/末手）、转化型（硬提/回本/折算）、连锁型（接力/铺路）、风险型（险注/赤贫/贱卖/变币）
- **战利品**：只有 Boss 掉卡，三选一，**撤离成功才进收藏**
  - 抽卡按**你这一局牌组的流派加权**（`LOOT_TAG_WEIGHT = 3`）：9 张「压」的牌组抽到「压」类卡从 25% → **53%**
  - **同名已满 3 张的卡照样在池子里**：3 张只是「卡组里最多放几张」，同名卡恰恰是合成素材
	（曾经错误地把它剔出池子，等于屏蔽玩家最想要的素材，还会把加权池里的主流派削薄）
  - **深潜质量阶梯**：阶段 2 起 Lv2 保底；阶段 4 起词条保底
  - **Lv3 按档位给**（2026-12-05 按「阶段无尽」重新标定）：
    新手场 **永不掉 Lv3**（素材农场，深层也只给裸 Lv1，`loot_lv3 = 0` 且 `stage = 99`）；
    普通场第 5 阶段起 8%、每阶段 +4%、封顶 40%（第 13 阶段到顶）；
    困难场第 2 阶段起 15%、每阶段 +6%、封顶 55%（第 9 阶段到顶）
  - **Lv3 只能从深层掉落拿到** —— 合成要 9 张，实际不可行
  - 新手场不吃阶梯：素材农场，深层也只给裸 Lv1
- **卡牌等级（Lv1/Lv2/Lv3）**：数值写在 CARD_LV，文案写在 CARD_DESC，三个等级走同一段结算代码
  - 铁律：**升级只放大收益，绝不放大代价**——加倍永远 -15% 成功率，血契永远掉 5 血
- **合成**：3 张「同名 + 同级」→ 1 张高一级，产物**没有词条**；收藏不足 11 张不许合成；卡组里的牌不参与合成
- **升星台**：花「差价」直接给一张卡 +1 级（在卡组详情里点）
  - 小注 80 / 中注 160 / 重注 280（Lv1→Lv2）；Lv2→Lv3 是 240 / 480 / 840
  - 不变式：**买一张 + 升一级 = 直接买高一级的价**。有 3 张就免费合成，只有 1 张就付差价，总价一样
  - 所以金币是「替代运气」的资源，不是第二套定价
- **当铺**：破产时带进去的牌组**进当铺，不是删除**；赎回价 = 卡价 60%
  - 刚押上的要开过下一局才能赎（否则破产就成了免费换牌）
  - 新手场不进当铺（那一档输了什么都不丢）
  - 顺带：当铺是第二个金币出口，也是「继续」不再等于清零的原因
- **卖卡**：收藏里的废卡按身价 30% 卖回（卡组里的牌不能卖）—— 金币有了一个来源，收藏也有了减肥的手段
- **卡组编辑**：卡组行和收藏区都是**真卡面**（0.65 倍，9 张一行），点开看完整卡面；
  - 为什么不是图鉴的 0.72：9×144 + 间距 = 1360 > 可用 1236，0.65（130 宽）是能一行放下 9 张的最大尺寸每张卡实例唯一（有 uid），同名最多 3 张
- **「同名最多 3 张」是一条全局规则**，三处都守：卡组编辑器（加不进去）/ 自动补牌组（不拼出违规的）/ 起始牌组（本身合规）
  - 以前三处标准不一样：编辑器拦、自动补牌组无视、`PLAYER_STARTING_DECK` 自己放 4 张压注
  - 收藏凑不出一副合法的 9 张时（比如只有两种卡），**不硬拼**，让玩家去选一套起始牌组
- **卡店**：用银行的钱买卡，刷新货架 30
  - 定价原则：**价格 = 稀有度**，不是战力
  - 档位压平到 40 / 80 / 140（1 : 2 : 3.5）—— 重注不再像陷阱
  - 等级乘区 = 合成的真实成本：Lv2 ×3、Lv3 ×9。买和合是同一套价格
  - 词条按比例 ×1.45，不用固定值（固定 +80 会让小注词条卖到 3 倍卡价）
- **卡面（734:1024，TCG 标准竖版）**：卡图**铺满整张卡**，圆角烘进卡图本身，文字压在卡图上
  - 左上角罗马数字等级 / 右上角档位 / 中下偏左卡名 / 换行效果描述 / 最下面「词条 · 名字 + 一行效果」
  - **卡面底色按等级**：Lv1 绿 / Lv2 蓝 / Lv3 紫（`LV_FACE` + `lv_face_color()`），等级色全部由卡面承担；罗马数字和「小注 / 中注 / 重注」都改成和卡名一样的正文色。彩蛋「底牌」仍是金卡金框
  - 名字 / 描述 / 词条三块给固定高度（58 / 54），一整排手牌的名字排在同一条水平线上
  - 文字带黑影、下半有渐变压暗，所以卡图换成任何画面字都还压得住
  - `make_card(card, on_click, on_hover, scale, desc_override)` —— **手牌 / 卡店 / 战利品 / 卡组页全用这一个**，只改 scale；`desc_override` 是战斗手牌专用的动态文案通道
- **卡分三档**：小注 / 中注 / 重注 —— 分级不是"好卡/废卡"，是**下注的大小**
  - 小注：无副作用、上限低，负责铺路（每流派 4 张）
  - 中注：标准强度（每流派 3 张）
  - 重注：上限高但带明确代价——成功率、本金、保险（每流派 2 张）
- **4 套起始牌组**，开局三选一
- **15 个敌人**（tier1 ×4 / tier2 ×5 / tier3 ×6），随阶段无限加强
  - 出场位置由 `stage_tiers()` 决定：普通 5 场 = `[1,1,2,2,2]`（阶段 3 = `[2,2,2,2,3]`），困难 7 场 = `[1,2,2,2,2,2,3]`，新手 3 场 = `[1,1,1]`（阶段 3 = `[1,1,2]`）
  - **每个档位池子必须 ≥ 3**，否则一个阶段内会重复出场
  - 机制型：盗筹码 / 保险减半 / 多打一张 / 会爆 / 镜像（抄玩家牌组）/ 腐蚀（每回合降等级）
- **38 个天赋**，每个阶段开头三选一，一局 2 / 3 / 4 个（按档位）
  - 四种类型：规则（改牌桌）/ 牌组（换牌）/ 数值（改数）/ **收益（只管撤离和破产，不碰战斗）**
  - 收益类是新的一层：**返水**（撤离金币 +50%）、**加码**（每继续一次金币 ×1.25 复利）、
	**保单**（撤离失败不丢牌组）、**锻炉**（撤离时随机一张卡永久 +1 级）
  - **深口袋**：每进入一个新阶段，本场伤害 +10%（最多 +40%）—— 给「继续」一个理由
  - 天赋池按档位过滤：「保单」在新手场是空槽（那里本来就不丢牌组），不进池
  - **2026-12-02 新增五个**：**连击**（同一回合连续成功 3 次，下一张牌 +2 倍率）、**生息**（回合开始剩 ≥6 筹码则本回合多 1 筹码）、**绝处逢生**（爆掉时 25% 概率不结束回合，每场一次）、**典当**（回合开始手牌 ≥4 时当掉最不值钱的一张换 3 筹码，每场两次）、**续摊**（撤离结算时可以同阶段再开一局，战利品清零）
  - **同日再补七个**：**全押**（手牌上限 -1、押注涨幅 +1、爆率 +5%）、**买命**（血量上限 +25%）、**保险箱**（保险每回合保留、最多 6 点）、**威慑**（庄家收手伤害 -1）、**梭哈**（70% 概率本次涨幅 ×2）、**读心**（每场第一张必不爆且 +2 倍率）、**知牌**（开局 +1 保险、首回合多抽 1 张）
  - 加强过的三个：**金库**（多给「前 2 次押注成功率 +10%」，否则在筹码流牌组上是负收益）、
	**抽水机**（多给「第一张牌不花筹码」，因为瓶颈是筹码不是手牌）、
	**转行类**（产物沿用牌组平均等级 —— 以前会把 Lv3 牌组静默打回 Lv1）
- **搜打撤循环**：阶段无尽 + 每阶段末撤离点（离场 / 继续）+ 银行存款（无痕存档，新手 500）
- **无痕存档**：银行 / 收藏 / 卡组 / 当铺 / 看过的提示，任何一次变动立刻落盘
  - 没有保存按钮、没有栏位；存 `user://profile.json`（设置单独存 `user://settings.cfg`）
  - 卡的 `uid` 一起存，所以「哪张卡在卡组里」不会丢
  - **局内右上角也有齿轮**：从局内进设置 = 放弃本局（会先弹确认），按撤离失败结算
- **卡组编辑 + 卡店**：都能用了
- **图鉴**：查卡牌、天赋、**词条**、敌人、**名词解释**（5 个页签）
  - 卡牌页：5 列卡面（0.84 缩放），顶部可**按流派筛选**（全部 / 压 / 守 / 穷 / 快），卡面外圈带**流派色描边 + 淡光晕**；每张卡只出现一次，显示 **Lv1 卡面**；点开看放大卡面
  - 天赋页：也做成**卡面**（4 列中卡，按 kind 分组：规则→牌组→数值→收益），顶部可**按类别筛选**；点开是天赋详情层（大卡 + 效果 + 会给的牌）
  - 放大视图右上角切 I / II / III，下方小字灰显另外两级（保留升级对比）
  - 描述里的**数值和术语高亮**，且**每级颜色不同**：Lv1 绿 / Lv2 蓝 / Lv3 紫（`LV_HIGHLIGHT`）
  - 卡面的等级三色与图鉴高亮是同一套色板 ——「颜色 = 等级」在全游戏统一
- **押注行**：三档各是一张卡片，直接写「倍率 +N / 成功率 / 连打 N 张的概率」
  - 成功率按风险上色（90% 绿 / 80% 黄 / 65% 红）；底栏的箭头**只表示「打出这张牌之后」**
- **骰子判定**：每次押注都掷两个十面骰（十位 + 个位），`掷出值 ≤ 成功率` 就是成功
  - 骰子**不是演出**：UI 先掷出一个 0..1 的值写进 `forced_bet_roll`，战斗用这个值判定 —— 屏幕上的点数和结果是同一个数
  - 判定概率含卡牌修正（「加倍」会额外 -15% 成功率），所以骰子显示的目标值可能和押注卡片上的数字不同；押注卡本身按悬停牌实时显示这个实际成功率（如押 1 基础 90%，悬停「加倍」变 75%）
  - **缓出计数**（`scripts/dice_overlay.gd` 的 `play()`）：先亮 `需要 ≤ N`，数字从 00 数到结果，`1 - pow(1-p, 2.6)` 前快后慢；越过成功线的那一帧由绿（`#7ED8A0`）转红（`#D2685A`）
  - 时间线 `0.10 淡入 + 1.20 计数 + 0.35 停留 + 0.15 淡出 = 1.8 秒`（吃「演出速度」系数：快 0.84 秒）
  - 滚动满 0.3 秒后，点击 / 空格 / 回车 = 直接落定（`scripts/dice_overlay.gd` 的 `_input` 吃掉这一下，不会顺手打出牌）
  - 托盘 `z_index = Z_TOOLTIP`：手牌 slot 的 z 是 `0..n`，不给它压不住
  - 术语统一成**成功率**：卡面 / 词条 / 天赋 / 名词解释里不再出现「爆率」
- **设置**（主页右上角的小齿轮；**局内右上角也有**）：全部落盘 `user://settings.cfg`
  - 其余落盘文件：`user://profile.json`（银行 / 收藏 / 卡组 / 当铺）、`user://foil_styles.cfg`（镭射工坊）、`user://card_overrides.cfg`（卡名/描述覆盖）
  - 局内打开是**覆盖层**（`settings_panel.gd`），不切场景 —— 切了这场就没了
  - 面板上有「关闭」（回牌桌）和「返回主页」；在局内点后者才会弹确认框，确认后按**撤离失败**结算
  - 演出速度（慢 / 正常 / 快，系数 1.45 / 1.0 / 0.62）—— 只作用于**重复性**演出：骰子、飞卡、飘字、落位、爆牌暂停
  - 骰子动画（每次都掷 / 只押 2·3 / 不播）；爆牌暂停 0.2–1.5 秒
  - 音效开关 + 音量（0–100%，默认开 / 70%），音效全是代码合成的
  - 卡面镭射开关（默认开；单卡样式去镭射工坊调）
  - 悬停预览开关、成功率图标（✓/!/✗，色弱友好）
  - 战斗日志（全部 / 只显示关键：爆牌、撤离、破产、天赋、腐蚀…）
  - 界面缩放（小 / 正常 / 大，系数 0.85 / 1.0 / 1.2）；窗口尺寸变化会自动重新套用
  - **窗口大小**（跟随窗口 / 1280×720 / 1600×900 / 1920×1080 / 2560×1440）：设了就是固定尺寸，
    换档时会居中并夹进屏幕可用区域（1080p 屏上选 1080 高，扣掉任务栏只剩 1022，不夹的话
    y 会算成负数、标题栏被推出屏幕外）。「跟随窗口」= 不碰，玩家拖多大就多大
  - 全屏（**默认开**）、默认难度档位（每次选桌也会自动记住；默认新手场）
  - **默认值 = 作者机口味（2026-11-30 定版）**：演出 slow（×1.45）/ 爆牌暂停 1.0 秒 / 全屏 /
    界面缩放 large（×1.2）/ 设计基准 1080p / 音效 0.55 / 音乐 0.40 / 新手场。
    这些同时写死在 `static var` 和 `reset_to_defaults()` 里 —— 两处必须一致，
    否则「第一次开」和「点恢复默认」会得到两套东西（`test_settings` 的「默认值」段锁这件事）
  - **设计基准**（自动 / 1280×720 / 1920×1080）：「界面按多大的画布排版」。
    最终缩放 = 窗口 ÷ 基准 —— 1600×900 的窗口配 720p 基准是 1.25 倍（元素变大），
    配 1080p 基准是 0.833 倍（元素保持原尺寸、一屏装得更多）。两个方向都合法，所以给玩家选。
    「自动」= 窗口到 2560×1440 才换 1080p 基准（否则小屏上界面会缩成蚂蚁）。
    **窄窗口硬选 1080p 会让整体缩到 2/3，字跟着变小** —— 这是选项的代价，不是 bug
  - **全屏的唯一正确入口是 `Settings.apply_display()`**：`window_set_mode` 会触发 `root.size_changed`，所以 resize 回调只接 `apply_scale()`（只改缩放）。接成 `apply_display` 就是「切模式 → resize → 再切模式」的自套死循环，现场表现是画面没了、进程还在跑、满屏 `Index p_screen = 0 is out of bounds`。`apply_display()` 本身也有重入锁，且模式没变就不调
  - 「重看新手提示」按钮
  - 一次性的节奏点（收手结算 / 撤离点 / 破产）**不吃速度设置** —— 加速就没意义了
- **分辨率自适应**：项目以 1280×720 为基准设计，`stretch/mode = canvas_items` + `aspect = expand`
  - 任意窗口尺寸都**等比铺满、不留黑边**：1920×1080 时整体 1.5 倍，1440×900（16:10）时多出来的高度直接给画面用，2560×1440 换 1080p 基准后是 1.33 倍
  - **截图模式（`-- shotxxx`）不写盘，但要读盘**：`Settings.ensure_loaded()` 里只锁 `save_to_disk`，
    `load_from_disk(true)` 照读。曾经那里直接 `return`，于是所有截图跑的都是**默认设置**，
    `-- shotinfo` 一直打印 `window_size=auto / ui_scale=normal`，把「改了盘上配置截图没变」
    误判成「设置没生效」——查了半天才发现是读取被锁了
  - 截图统一先把鼠标挪到左上角，否则窗口正中的默认鼠标位置会压在中间那张手牌上，抓出来带悬停效果
  - 界面缩放只是在这之上叠一层个人偏好（`content_scale_factor`），不改设计基准
  - **`窗口大小` 和 `设计基准` 是两件事**：前者是「窗口多大」，后者是「界面按多大画」。
    窗口越大界面元素物理尺寸也越大（最终变换 = 窗口 / 基准）；想「窗口大但界面不变、一屏看更多」，
    要动的是设计基准（面板上有），不是窗口尺寸
- **绘制层级**：`z_index` 会先按父链累加再全局比较，**同级先后顺序只在同 z 时才生效**
  - 手牌 slot 的 z 是 `0..n`（右边的压住左边的），抬起来那张是 100 —— 所以整屏覆盖层必须显式给 `Z_OVERLAY = 300`、卡片气泡给 `Z_TOOLTIP = 200`
  - 打开设置时先 `_set_hand_lift(-1)` 把牌收回去，否则鼠标停在牌上点齿轮会留下抬在半空的牌
- **爆牌反馈**：红闪 + 震屏 + 大字「爆了」，暂停时长可在设置里调（默认 1.0 秒）
- **音效**（`sfx.gd`，全部代码合成、零素材文件）：
  - 十三个 WAV：掷骰（滚动静 + 落定咚）、出牌落桌（木头哒）、收手结算（双音硬币）、爆牌（下滑锯齿 + 闷响）、抽牌（唰）、筹码（三下塑料片）、受伤（低频下坠）、撤离成功（四音上行）、破产（一路沉下去）、选天赋（明亮两连音）、按钮、合成（上升扫频）、打不出去（下行方波）
  - 设置里有开关和音量（默认开、70%），改动立刻生效；播放器池挂在本场景根上，每个音效 4 个实例防连击截断
  - 每次 `play()` 都现读开关/音量；关掉 = 直接返回，不攒队列
  - **BGM** 是独立的 autoload（`music.gd`，常驻，长时间循环）；音效与音乐各走一条总线，音量互不影响。详见「声音」一节
- **手感层**（`juice.gd`，纯表现、不碰规则）：
  - 出牌：卡片从手牌飞上牌桌，手牌张数变化时淡入落位
  - 倍率：数字滚动上升、飘 `+X`、**颜色随倍率变热**（金 → 橙 → 烫红）
  - 伤害：飘 `-N`、血条**延迟 0.14 秒**再追上来
  - 收手：`倍率 ×7.0` 变形成 `20` 砸向庄家（0.68 秒，期间锁输入）
  - 同一帧爆发的多个飘字按 110ms 依次出场，不会叠在一起
- **扇形手牌**：手牌像捏着一手扑克牌——底边贴齐手牌区底部、以底边中点为轴左右各转 9°、中间比两边高 14px、相邻两张互相叠住（默认露出 62% 卡宽）
  - 牌一多自动压紧，最少露 30% 卡宽；先压间距，实在放不下才压到 30%
  - 布局集中在 `_layout_hand()`：`step = clampf(minf(cw*0.62, 余宽/(n-1)), cw*0.30, cw*0.62)`、`rot = ±9° × (i - 中心) / 半程`、`dy = -14 × (1 - (2t-1)²)`、`z_index = i`（右边的压住左边的）
- **手牌抽出**：鼠标压在哪张牌上，哪张就抽出来——抬起 24px、放大 1.25 倍、跟手倾斜 ±4°、阴影加深，整排向两边散开 24px，抬起来的那张画在最前面（0.12 秒缓动，吃设置里的演出速度）
  - 每张卡外面套一层固定尺寸的 `slot`：容器只管 slot 的落位，卡片在 slot 里自由位移/缩放/倾斜，互不干扰；「散开」动的是 `slot.position`
  - 判定用「slot 落位框 ∪ 卡面矩形」，且按旋转后的 AABB 算（`get_global_rect()` 不含旋转）；已经抬起的那张优先命中，否则会和放大后的邻居来回抖
  - 和悬停预览共用同一个每帧轮询的数据源，所以同一时刻只会有一张牌抬着
  - 不吃「悬停预览」开关——那个关的是数字闪动，卡在动是另一回事
- **悬停查看**：鼠标停在自己手牌上，牌抬起并高亮，右下角显示打出后的变化（倍率 `×a → ×b`、收手 `a → b`、筹码 `a → b`、保险预览蓝段）
  - **唯一例外：梭哈**（70% 概率本次涨幅 ×2）这类「结果本身带随机」的天赋——有它在场时**只关倍率/收手**两项的增量，筹码/保险照常显示，避免把概率结果提前算出来（2026-12-02 按用户要求：其他可预测，有概率的不预测）
  - 由 `_process` 每帧轮询驱动，**不接 `mouse_entered` / `mouse_exited`**：那两个信号的到达顺序不可靠，上一张卡的 `mouse_exited` 迟到会把下一张刚亮起来的预览清掉
- **悬停查看**：鼠标停在对手手牌上，显示详细描述
- 主页 → 游戏 / 卡组 / 卡店 / 图鉴 → 主页，场景互跳

---

## 文件结构

```
godot-m0/
├── project.godot          # 项目名「下注」、图标、渲染/清晰度、默认清屏色（深绿黑）
├── export_presets.cfg     # Windows Desktop / Android 两个导出预设
├── xiazhu.keystore        # ★ 安卓签名密钥（密码 [REDACTED]，务必备份）
├── icon.png               # 512×512 应用图标（tools/gen_icon.py 生成）
├── 游戏场景：menu.tscn / main.tscn / codex.tscn / deck.tscn / shop.tscn /
│            fuse.tscn / pawn.tscn / settings.tscn
├── 工具/截图场景：foil_studio.tscn（镭射工坊）/ ace_shot.tscn（底牌对比图）/
│            enemy_shot.tscn（图鉴敌人页）/ sheet.tscn（卡面阵列图）
├── *.bat                  # 镭射工坊.bat / 重置存档.bat
├── scripts/
│   ├── game_data.gd        # ★ 卡牌、天赋、起始牌组、敌人、难度档位、阶段与奖励、隐藏卡
│   ├── gambler.gd          # ★ 一个赌徒 + 押注涨幅/成功率表
│   ├── combat.gd           # ★ 牌桌流程 + 兑现系数
│   ├── ui_theme.gd         # ★ 配色 / 主题 / 背景（所有场景共用）
│   ├── card_view.gd        # ★ 卡牌 / 小牌 / 天赋 控件 + 自定义 tooltip
│   ├── overlays.gd         # ★ 遮罩层：选档 / 牌组选择 / 天赋 / 撤离点 / 破产 / 结算
│   ├── juice.gd            # ★ 手感层：飞卡 / 飘字 / 血条追赶 / 收手结算演出
│   ├── sfx.gd              # ★ 音效：代码合成 13 个 WAV，零素材
│   ├── audio.gd            # ★ 音频总线（Music / Sfx）与音量映射
│   ├── music.gd            # ★ BGM autoload：mp3 手写加载 + 循环 + 淡入淡出
│   ├── profile.gd          # ★ 局外数据（银行 / 收藏 / 卡组 / 当铺），无痕存档
│   ├── settings.gd         # ★ 设置：14 项落盘（user://settings.cfg）
│   ├── enemy_portrait.gd   # 敌人立绘：加载 / 圆角蒙版 / 占位回退 / 悬停描述
│   ├── foil_styles.gd      # 镭射样式配置（user://foil_styles.cfg，按 card_id）
│   ├── table_felt.gd       # 战斗牌桌装饰（柔光）
│   ├── tutorial.gd         # ★ 教学局剧本：六幕闸门 / 台词（数字现算）
│   ├── tutorial_bar.gd     # ★ 教学引导条：高亮框 + 顶部横幅
│   ├── toggle_switch.gd    # 自绘胶囊开关（主题改不了 CheckButton 的形状）
│   ├── card_art.gd         # 卡面装饰层（色带/纹样/水印，方案未启用）
│   ├── menu.gd             # 主页
│   ├── codex.gd            # 图鉴
│   ├── collection_screen.gd # 卡组编辑器（详情里带升星台）
│   ├── shop_screen.gd      # 卡店
│   ├── fuse_screen.gd      # 合成（3 同名同级 → 1 高一级）
│   ├── pawn_screen.gd      # 当铺（赎回破产丢掉的牌组）
│   ├── settings_panel.gd   # 设置界面本体（独立场景和局内覆盖层共用）
│   ├── settings_screen.gd  # 独立场景版（主页入口）
│   ├── foil_studio.gd      # 镭射工坊本体
│   ├── ace_shot.gd / enemy_shot.gd / card_sheet.gd  # 截图/预览场景
│   ├── main.gd             # 游戏本体：状态 + 流程 + 主体骨架
│   ├── table_hud.gd        # 牌桌 HUD（血条/倍率/立绘），从 main 拆出
│   └── card_foil_driver.gd # 卡面镭射的着色器参数驱动（2D，不是 3D 遗留）
├── shaders/
│   ├── card_foil_2d.gdshader   # ★ 卡面镭射（2D 加色层，正式方案，15 种样式）
│   └── rounded_mask.gdshader   # 敌人立绘圆角蒙版（SDF）
├── assets/
│   ├── audio/              # BGM（SecondDealing.mp3，不走导入管线，见「声音」一节）
│   └── enemies/            # 15 张敌人占位立绘（<id>.png 300×400，真美术覆盖同名文件）
├── tests/                  # 55 个测试（见「五十五个测试」一节的完整命令清单）
├── docs/                   # 设计文档（比代码更难重建的那一部分）
│   ├── 转档_下注_v1.md / 下注-转档_v1.docx/.pdf    # 29 页 B5 转档（现行）
│   ├── 介绍手册_v1.md / 下注-介绍手册_v1.docx/.pdf # 9 页新手手册（现行）
│   ├── 平衡报告_v2.md（现行）  # 三维难度与基准矩阵的当前口径
│   ├── 教学局思路_v1.md / 界面美化指南.md / 赌博流派设计_v1.md / 赌场搜打撤_v1.md
│   ├── content.json / cards_dump.json  # 游戏内容导出（旧说明书的数据源）
│   ├── img/                # 卡面阵列图（由 card_sheet.gd 渲染）
│   └── archive/            # 过时文档：平衡报告_v1、卡牌全解_v1、卡牌动态文本_敲定稿_v1、
│                           #   卡牌文本修改提案_v1、下注-设计与系统说明书、下注-卡牌效果详解、
│                           #   肉鸽卡牌设计文档_v1、微缩场景_海边黄昏_v1、敌人立绘提示词_v1
├── tools/                  # 文档生成流水线（不参与游戏运行）
│   ├── dump_content.gd     # Godot：把 GameData 导成 docs/content.json
│   ├── build_doc.py        # Python：content.json + 截图 → 系统说明书 docx
│   ├── dump_cards.gd       # Godot：把卡面文案导成 docs/cards_dump.json
│   ├── build_cards_doc.py  # Python：cards_dump.json → 卡牌效果详解 docx
│   ├── gen_enemy_art.py    # PIL：生成 15 张敌人占位立绘
│   ├── add_enemy_ids.py    # 幂等脚本：给 OPPONENTS 补 "id" 字段
│   ├── gen_icon.py         # PIL：生成 icon.png
│   ├── stitch_styles.py    # PIL：拼 15 种镭射样式对比图
│   └── check_dump.py / _chk.py  # 数据核对小工具
├── build/                  # 导出成品（gitignore）：下注_v1.0.exe + .pck + .apk
└── README.md
```

### 重新生成说明书

文档里的卡名、数值、价格、敌人数值全部读自游戏代码，改完卡不会和文档脱节：

```
godot --headless --path godot-m0 --script res://tools/dump_content.gd   # → docs/content.json
godot --path godot-m0 sheet.tscn -- tier1 tier1     # 卡面阵列图（tier1/2/3、affix、levels、archetype）
python tools/build_doc.py                          # → docs/下注-设计与系统说明书.docx
```

卡牌效果详解（给玩家的逐张说明）同理：

```
godot --headless --path godot-m0 --script res://tools/dump_cards.gd    # → docs/cards_dump.json
python tools/build_cards_doc.py                                        # → docs/下注-卡牌效果详解.docx
```

---

## 要改的地方

**卡牌 / 天赋 / 起始牌组 / 敌人** → `scripts/game_data.gd`

**卡的分级** → `scripts/game_data.gd` 顶部：

```gdscript
const TIER_NAMES := ["小注", "中注", "重注"]
```

每张卡用 `"tier": 0/1/2` 标档位。加新卡时只要写进 `CARDS`，
在图鉴里会自动按 小注 → 中注 → 重注 排序。

**每张卡的文案字段**：

- `CARD_DESC[id] = [Lv1, Lv2, Lv3]` —— 卡面三级文案，**每级一条**，把数值写成人话
- `CARD_STRATEGY[id]` —— 图鉴「怎么理解」，**不写数字**（数字进 CARD_LV），防止三处文案各自漂移
- 战斗手牌的动态数字由 `desc_at_bet(card, bet)` 按当前押注档位生成（见「战斗卡面动态数字」）

> 写卡面文案的规矩：不写 `+=` / `×` 这类符号，不解释术语，
> 把"每 1 点保险 +0.006 兑现"改写成"每 10 点保险，伤害 +15%"。

**押注涨幅和成功率** → `scripts/gambler.gd` 顶部：

```gdscript
const BASE_BET_GAIN := [1, 3, 6]
var bet_bust: Array = [0.10, 0.20, 0.35]
```

**兑现系数** → `scripts/combat.gd` 顶部：

```gdscript
const BASE_CASH := 0.4          # 你
const BASE_DEALER_CASH := 0.8   # 庄家默认
```

> 倍率**没有上限**（原来有个 10，已经删掉）。伤害 = 兑现系数 × 倍率²，所以倍率是平方级的——
> 这也是倍率类卡牌的升级幅度被刻意压小的原因。

**配色** → `scripts/ui_theme.gd` 顶部的 `C_*` 常量。

---

## 四十八个测试

```bash
godot --headless --path . --script res://tests/test_combat.gd
godot --headless --path . --script res://tests/test_archetypes.gd
godot --headless --path . --script res://tests/test_augments.gd
godot --headless --path . --script res://tests/test_stage.gd      # 阶段 / 掉落 / 无尽成长
godot --headless --path . --script res://tests/test_stage_odds.gd # 通关率估算（慢）
godot --headless --path . --script res://tests/test_cards.gd      # 卡实例 / 等级 / 词条
godot --headless --path . --script res://tests/test_juice.gd      # 界面数字 vs 战斗层
godot --headless --path . --script res://tests/test_preview.gd    # 悬停预览：倍率/收手/筹码增量；梭哈只关倍率/收手；押注成功率随悬停牌变（加倍 75%）
godot --headless --path . --script res://tests/test_extract_flow.gd # 撤离点「继续」真的能开下一场
godot --headless --path . --script res://tests/test_card_layout.gd  # 卡面文案不超行、比例 734:1024
godot --headless --path . --script res://tests/test_fusion.gd      # 合成：3 同名同级→1 高一级、无词条
godot --headless --path . --script res://tests/test_card_levels.gd  # 等级数值：代价不随等级变大
godot --headless --path . --script res://tests/test_enemy_strength.gd # 敌人每回合伤害锁在区间里（数据来自 DEALER_AI 实测）
godot --headless --path . --script res://tests/test_enemy_art.gd       # 敌人立绘：id/PNG/加载/回退/图鉴 3 列 5 行布局
godot --headless --path . --script res://tests/test_enemy_ai.gd         # DEALER_AI 打法表 + 教学副本不进 AI
godot --headless --path . --script res://tests/test_bench_decks.gd  # 三套基准牌组：张数/同名上限/强度梯度
godot --headless --path . --script res://tests/test_bench_odds.gd   # 基准矩阵：3 套 × 3 档的通过率落点（慢）
godot --headless --path . --script res://tests/test_modes.gd        # 三档：血量/阶段间回满（heal 全 0）/场数 + 入场费/收益/掉落递增，只有新手不丢牌组
godot --headless --path . --script res://tests/test_rewards.gd      # 升星台 / 加权掉落 / 深潜阶梯 / 当铺
godot --headless --path . --script res://tests/test_scenes.gd       # 9 个场景全部实例化一遍（防「灰屏启动」）
godot --headless --path . --script res://tests/test_settings.gd     # 设置落盘 / 读回 / 非法值兜底
godot --headless --path . --script res://tests/test_save.gd         # 无痕存档：写盘 → 清内存 → 读回
godot --headless --path . --script res://tests/test_save_guard.gd   # 坏档/未来版本档不被当成正常存档 + 卡组可凑性判定
godot --headless --path . --script res://tests/test_run_save.gd     # 续跑存档点：一局进行中的状态原样往返
godot --headless --path . --script res://tests/test_resume_flow.gd  # 续跑接线：菜单按钮 + main 的启动分支
godot --headless --path . --script res://tests/test_invariants.gd   # 随机对局不变式（数值不越界 / 不卡死）
godot --headless --path . --script res://tests/test_content.gd      # 36 卡 ×3 级 ×12 词条 ×38 天赋 全打一遍
godot --headless --path . --script res://tests/test_hand_overflow.gd  # 手牌超上限：摸牌先留手里、回合结束拦下、玩家选丢后继续
godot --headless --path . --script res://tests/test_touch_preview.gd # 触屏方案 A：点选预览、再点同一张才打出、点空白取消
godot --headless --path . --script res://tests/test_touch_dealer.gd  # 触屏：点庄家牌翻看 / 点空白收起
godot --headless --path . --script res://tests/test_pad.gd           # 手柄：任天堂布局映射、事件解析、战斗内移动/两段确认/押注
godot --headless --path . --script res://tests/test_ui.gd           # 界面契约：卡片数字 = 战斗层数字
godot --headless --path . --script res://tests/test_sfx.gd          # 十三个音效流：16bit/22050/单声道/时长/非静音、播放池、开关
godot --headless --path . --script res://tests/test_audio.gd        # 音频总线：幂等 / 音量 0 → -80dB / 音效互不相同
godot --headless --path . --script res://tests/test_music.gd        # BGM：mp3 手写加载 / 153.692 秒 / 循环 / Music 总线
godot --headless --path . --script res://tests/test_tutorial.gd     # 教学局：三课闸门表 / 目标控件 / 台词数字
godot --headless --path . --script res://tests/test_tutorial_play.gd # 教学局端到端：第一课六幕 + 第二课三幕 + 第三课六幕
godot --headless --path . --script res://tests/test_events.gd        # 局内插曲：事件表 / 卖卡只动战利品
godot --headless --path . --script res://tests/test_codex_search.gd   # 图鉴搜索：命中数、空态、换页签保留关键字
godot --headless --path . --script res://tests/test_hidden_card.gd  # 彩蛋「底牌」：不进池子/效果/金框猫眼
godot --headless --path . --script res://tests/test_desc_bet.gd     # 战斗卡面动态数字 = 结算增量（36 卡 ×3 级 ×3 档）
godot --headless --path . --script res://tests/test_face_lv.gd      # 卡面等级三色 + 天赋竖卡 + 「会给这些牌」
godot --headless --path . --script res://tests/test_theme_var.gd    # UI 质感：字体层级 / 面板投影高光 / 金色渐变填充
godot --headless --path . --script res://tests/test_bugfix.gd      # 血条补间 / 护城河保留 / 伤害播报 / 幽灵卡文案
godot --headless --path . --script res://tests/test_zones.gd       # 牌只在一个 zone / limbo 不被抽回 / 手牌节奏
godot --headless --path . --script res://tests/test_seed.gd        # 同 seed 同牌序同结局
godot --headless --path . --script res://tests/test_daily.gd       # 每日挑战：日期种子稳定 / 同一天整局一致
godot --headless --path . --script res://tests/test_daily_flow.gd  # 每日挑战：免单 / 首通 +200 / 同日不重复
```

---

## 截图（开发用）

```bash
godot --path . res://menu.tscn     -- shot
godot --path . res://codex.tscn    -- shot
godot --path . res://codex.tscn    -- shotaffixes   # 图鉴·词条页
godot --path . res://codex.tscn    -- shotcard      # 卡片放大视图（Lv1）
godot --path . res://codex.tscn    -- shotcard3     # 卡片放大视图（Lv3）
godot --path . res://deck.tscn     -- shot        # 卡组（空收藏）
godot --path . res://deck.tscn     -- shotdeck    # 卡组（半满，看置灰）
godot --path . res://deck.tscn     -- shotdetail  # 卡牌详情（含升星台按钮）
godot --path . res://shop.tscn     -- shot        # 卡店
godot --path . res://pawn.tscn     -- shotpawn    # 当铺（可赎回）
godot --path . res://pawn.tscn     -- shotlocked  # 当铺（刚押上，锁着）
godot --path . res://settings.tscn -- shot        # 设置页
godot --path . res://fuse.tscn     -- shotfuse    # 合成列表
godot --path . res://fuse.tscn     -- shotconfirm # 词条会被吃掉时的确认
godot --path . res://main.tscn     -- shot          # 难度档位（开局第一屏）
godot --path . res://main.tscn     -- shotaug       # 天赋三选一
godot --path . res://main.tscn     -- shotbattle    # 战斗界面
godot --path . res://main.tscn     -- shotextract   # 撤离点
godot --path . res://main.tscn     -- shotcontinue  # 撤离点按「继续」之后（应该是战斗）
godot --path . res://main.tscn     -- shotover      # 破产结算
godot --path . res://main.tscn     -- shotinst      # 带等级/词条的卡面
godot --path . res://main.tscn     -- shotloot      # 战利品三选一
godot --path . res://main.tscn     -- shotdice      # 骰子判定（两个十面骰落定）
godot --path . res://main.tscn     -- shotsettings   # 局内设置覆盖层
godot --path . res://main.tscn     -- shotabandon   # 设置里点「返回主页」后的确认框
godot --path . res://main.tscn     -- shotpreview   # 悬停预览（锁住第一张手牌；梭哈天赋下不显示倍率/收手增量）
godot --path . res://main.tscn     -- shothover     # 扇形手牌 + 悬停抽出一张
godot --path . res://main.tscn     -- shotmany      # 9 张手牌：扇形自动压紧
godot --path . res://main.tscn     -- shotplay      # 出牌飞行（半路）
godot --path . res://main.tscn     -- shotcash      # 收手结算（倍率→伤害）
godot --path . res://main.tscn     -- shotdmg       # 伤害飘字 + 血条追赶
godot --path . res://main.tscn     -- shotdesc      # 战斗手牌（押 1）动态卡面数字
godot --path . res://main.tscn     -- shotdesc3     # 战斗手牌（押 3）动态卡面数字 + 等级三色
godot --path . res://main.tscn     -- shotaug2      # 天赋三选一（只剩两张转行，看「会给这些牌」）
godot --path . res://main.tscn     -- shotwindup    # 庄家回合前摇（「庄家要出 N」）
godot --path . res://main.tscn     -- shotrundeck   # 局内「牌组」按钮打开的覆盖层
godot --path . res://main.tscn     -- shotportraittip # 悬停敌人头像的描述 tooltip
godot --path . res://foil_studio.tscn -- shotstudio style=N card=guard   # 镭射工坊指定样式
godot --path . res://enemy_shot.tscn  # 图鉴敌人页（3 列 5 行带立绘）
godot --path . res://ace_shot.tscn    # 底牌 vs 普通重注的对比图
```

> `shotplay` / `shotcash` / `shotdmg` 抓的是动画中间帧，会先等 0.4 秒让界面渲染出来。
> 它们还会**关掉爆牌**（`can_bust = false`），否则押 3 有三成概率抓到爆掉的那一次。

---

## 卡面镭射（2D 加色层，正式方案）

卡面上那层缓慢扫过的全息色带**不是 3D**，是照《小丑牌》的做法在卡图上、文字下
多画一层 `blend_add` 的贴图：`shaders/card_foil_2d.gdshader`。

- 文字永远不被压花：镭射层插在 `CardView` 的"卡图"和"文字"之间，两层都是普通 2D 控件。
- 不糊、不掉帧：没有 3D 视口、没有烘焙、没有 `ViewportTexture`；一屏十几张卡也只是多了十几个矩形。
- 每张卡的色相由 `GameData.card_uid(card) % 97` 决定，一排卡片不会闪成同一个颜色。
- **正式版默认态**：全部卡（彩蛋「底牌」除外）都是 0 号「平滑箔面」，强度 0.8、光带密度 1.0、流速 0.18（`FoilStyles._params` 默认值，`reset_all()` 同值）；单张卡的样式仍可在镭射工坊里改。
- 开关是设置项：**设置 → 画面 → 卡面镭射：开 / 关**（`Settings.FOIL_MODES` = 0.8 / 0，默认开），存进 `settings.cfg`。
- 手牌、卡店、图鉴大卡、战利品三选一用的是同一个 `CardView`，所以镭射到处都是一致的
  —— 图鉴那张大卡是静态的，不跟鼠标。

命令行可以临时压过设置：`godot --path godot-m0 main.tscn -- foil=off|on`。

### 重置存档

双击 **`重置存档.bat`**：确认后删除 `profile.json` 与 `profile.json.bak`
（银行、卡牌收藏、卡组、当铺、续跑点全清），`settings.cfg`、`card_overrides.cfg`、
`foil_styles.cfg` 保留。游戏关着时执行；如果提示删除失败，先关掉游戏再试。

### 镭射工坊（给卡挑样式的工具）

双击 **`镭射工坊.bat`**（等价于 `godot --path godot-m0 foil_studio.tscn`）。

左边是同一张卡的三种真实尺寸预览（手牌 1.0 / 卡店 0.65 / 图鉴 1.15），右边是：

- **15 种样式**：0 平滑箔面 / 1 棱镜条带 / 2 光谱扫 / 3 雨幕 / 4 星屑 / 5 碎冰镭射 / 6 雨滴涟漪 / 7 猫眼 /
  8 赛博扫描 / 9 熔岩裂缝 / 10 彩虹箔带 / 11 金箔 / 12 光变油墨 / 13 镭射格 / 14 附魔光效
- 5、10~13 号按真实闪卡工艺做（2026-12-02 重做，替换掉最初像旧安卓特效的星云/极光/星座/数据瀑布/脉冲）：
  碎冰镭射是满卡 7px 碎冰晶面各自反光；彩虹箔带是横向细密镭射条 + 三道宽彩虹反光；金箔是深金→亮金金属渐变 + 砂纹 + 扫光；
  光变油墨是青绿↔紫随位置切变 + 油墨颗粒；镭射格是 11px 菱形网点格随角度反光。
  附魔光效是 Minecraft 附魔那种紫/品红斜向流光 + 细碎星点各自闪烁。
  8 赛博扫描是一道冷色光柱扫过；9 熔岩裂缝是暗底橙红裂纹（边缘淡出，不硬切）。
- **三个全局参数**：强度 0~0.8、光带密度 0.4~6、流动速度 0~0.6（默认 0.8 / 1.0 / 0.18）
- **套用**：只给这张卡 / 所有卡 / 清除这张 / 上一张 下一张 / 全部重置

配置存 `user://foil_styles.cfg`（`card_id → 样式`，不是 uid：同名卡在玩家眼里是同一张牌）。
截图运行会自动 `lock_disk()`，不会写坏玩家配置。

> 样式开关必须包在 `if (style == n)` 里：关掉的分支如果照样参与计算，
> `sqrt`/除法会算出 NaN，而 `NaN * 0` 仍是 NaN —— 上一轮就是整张卡变黑。

## 敌人立绘（占位符，等真美术换图）

图鉴的**敌人页**每个敌人左边有一张 120×160 的立绘，**战斗界面**庄家行左侧也有一张 86×114 的（悬停可看敌人描述）。现在全是**代码生成的占位符**：

- 图在 `assets/enemies/<id>.png`（15 张，300×400），`<id>` 是英文名
  （`novice`/`imp`/`cheater`/`abacus`/`taxman`/`rake`/`doubleshift`/`jinx`/
  `bookkeeper`/`madman`/`croupier`/`mirror`/`duo`/`boss`/`corroder`），
  文件不存在时会退回「首字 + 档位色带」的纯代码占位。
- **换真美术 = 用同名文件覆盖这张 PNG**（建议 3:4 竖版），一行代码都不用改。
- 显示时挂 `shaders/rounded_mask.gdshader` 圆角蒙版（SDF 画圆角，不重做图），所以图鉴里立绘是圆角的。
- 占位符由 `tools/gen_enemy_art.py` 生成（PIL，读 `game_data.gd` 的名字/档位，不漂移）；
  OPPONENTS 里的 `"id"` 字段由 `tools/add_enemy_ids.py` 写入，运行时用 `GameData.opponent_id()` 取。
- 想重新生成：`python tools/gen_enemy_art.py`；总览图 `_enemies_placeholders.png`、图鉴截图 `_enemies.png`。
- 注意：立绘必须走 `ResourceLoader.load()`（导入产物），`Image.load_from_file("res://...")` 在导出后的 exe/apk 里拿不到图。

## 卡面等级三色 + 天赋竖卡

- 卡面底色按等级：Lv1 绿 / Lv2 蓝 / Lv3 紫（`game_data.gd` 的 `LV_FACE` + `lv_face_color()`），等级色全部由卡面承担；罗马数字和「小注 / 中注 / 重注」都改成和卡名一样的正文色。图鉴的高亮色板（`LV_HIGHLIGHT`）同步换成 绿 / 蓝 / 紫，保持「颜色 = 等级」全局一致。彩蛋「底牌」仍是金卡金框，不受影响。
- 天赋三选一的卡改成和卡牌一样的比例（734:1024）竖卡（`card_view.gd make_augment`）。
- 牌组类天赋（血洗 / 重甲 / 赌徒 / 转行·穷途 / 转行·节奏）卡面上直接列出「会给这些牌：」——每张卡名 + 数量 + Lv1 描述，玩家不用背卡名。映射在 `game_data.gd` 的 `AUGMENT_GRANTS`。

## 结算演出：把「这一场结束了」演出来（2026-12-01）

四处原来都是「啪」一下换画面，现在各有一拍：

| 位置 | 原来 | 现在 |
| --- | --- | --- |
| 打赢一场 | 直接 `_start_battle()`，对手瞬间换人 | `_win_fx()`：对手整块淡出下沉 → 桌上牌向两侧飞走（庄家的往左、自己的往右）→ 中央「胜」字 scale 1.45→1.0 停 0.7 秒 → 再进下一场/战利品 |
| 战利品 | 三张卡面直接摊开 | 卡背朝上排一行，每张错开 0.13 秒翻面（`make_card_back` + `scale:x` 两段） |
| 收手结算 | `×4.5` 一闪变成 `42` | 倍率从 `×1.0` **滚**到 `×4.5`（0.22 秒计数），再变成伤害数字砸向庄家血条 |
| 撤离结算 | 一段文字说「带出 417 金币」 | 标题下一个 58px 金色数字从 `+0` 数到 `+417`（0.7 秒），数完顶一下 |

记账必须在演出之前：`_on_combat_won()` 里 `run_hp` / `run_loot` / `fight_index` 全部在 `await _win_fx()` 前面算完，
否则同步调用方（测试）读到的是演出还没开始时的旧值。

## 战斗卡面动态数字（战斗中把公式换成真数字）

- 战斗里手牌卡面的描述按**当前押注档位**动态显示：押 1/2/3 时「倍率随押注涨」直接写成 `+1 / +3 / +6`，`保险 +押注×3` 写成 `+9 保险`——数字放前，符号全用语言（「失去 3 本金」「成功率降低 15%」）。卡店/卡组页则用 `desc_all_bets()` 直接列三档。
- 只在**战斗手牌**生效（图鉴/卡店/编辑器/预览保持公式写法）；押注档位一变，手牌立刻重刷（`main.gd` 的 `selected_bet`）。
- 生成入口：`game_data.gd` 的 `desc_at_bet(card, bet)`（与战斗结算共用同一张数值表，`test_desc_bet.gd` 逐卡 × 三级 × 三档锁「卡面数字 = 结算增量」）；卡面经 `card_view.gd make_card` 的第 5 参 `desc_override` 传入。
- 文案清单（含 5 处「随押注涨但原卡面没写」的漏写修复）：`docs/archive/卡牌动态文本_敲定稿_v1.md`（用户敲定的 v2 稿，已归档）；逐张效果解释见 `docs/archive/卡牌全解_v1.md`（36 张牌时代，已归档）。

## 正式版打磨（UI 美化 + 过渡动画 + 打包）

- **图鉴**：页签金框选中态（选中金字）、切页签子项错峰淡入、卡牌详情覆盖层弹出动画（0.94→1 + 淡入）、标题描边阴影、条目面板投影、返回按钮样式化。
- **主页**：标题「下 注」呼吸金闪（正弦循环）、全部按钮金棕 stylebox + hover 抬升 1.04、进入场景黑幕淡入。
- **过渡**：所有场景跳转走黑幕淡出（menu.gd `_go`），战斗/图鉴进入时淡入；黑幕插在背景之上、齿轮之下（保住「齿轮是最后一个子节点」的不变量，见 `test_scenes`）。
- **截图模式不受影响**：`-- shot*` 参数下跳过所有动画，保证开发截图确定性。
- **打包**：`export_presets.cfg` 两个预设 —— `Windows Desktop`（出 `build/下注_v1.0.exe`）与 `Android`（出 `build/下注_v1.0.apk`，arm64-v8a、横屏 sensor_landscape）。`build/` 在 `.gitignore` 里（成品不进库，需要时再导）。导出需要先装模板（`AppData\Roaming\Godot\export_templates\4.7.2.stable\`）；安卓还需 Android SDK（platform-tools / platforms;android-34 / build-tools;34.0.0）+ JDK 17，路径配在 Godot 编辑器设置 `export/android/android_sdk_path` 与 `export/android/java_sdk_path`；安卓导出若报 apksigner「拒绝访问」，把环境变量 `TMP/TEMP` 指到可写目录即可。**只在用户说「封装」时重新打包**（开发约定）；一次完成用 `python tools/build_release.py`（先跑全部测试再导出，`windows` 参数可只出 Windows 包）。2026-12-03 已按此重打 Windows 包；另外修了导出后音乐失效的坑：`music.gd` 原来只读源 mp3，而导出包里只有导入产物，现改为 `ResourceLoader.load()` 优先、`FileAccess` 兜底。
- **签名密钥**：`xiazhu.keystore`（别名 xiazhu、密码 [REDACTED]）—— 安卓后续升级必须用同一把钥匙，**务必备份**。
- **已出成品**：`build/下注_v1.0.exe` + `下注_v1.0.pck`（两文件放一起运行，**2026-12-03 重打**，含当前 46 测试版本）、`build/下注_v1.0.apk`（11-27 旧包，已签名可直装；新 APK 待 Android 环境）。
- **图标**：`icon.png`（512×512，牌桌绿 + 金边 + 「注」）由 `tools/gen_icon.py` 生成，`project.godot` 的 `config/icon` 指向它；想换图标改脚本重跑，别手 P。
- **存档位置变了**：游戏名改成「下注」后，`user://` 从 `AppData\Roaming\Godot\app_userdata\Roguelike Card M0` 变成 `...\app_userdata\下注`（存档/设置/镭射配置/卡牌覆盖都在里面）。老存档手动拷过去即可继续用。

## UI 质感二轮（暗金哑光，2026-11-30）

用户拍板「A+B+C+D 一起做，暗金哑光」，全部集中在 `scripts/ui_theme.gd`：

- **A 面板投影 + 浮雕边框**：`RaisedBox`（StyleBox 内部类）把阴影盒（黑 0.45 / 8px / 偏移 (0,4)）与面板盒（`inner_box` + 顶部 2px 高光条）画在一起；`make_panel` / `make_btn_box` 产出。按钮四态走 make_btn_box：hover 金边 + 金色发光、pressed 无影下压。
- **B 按钮三态质感**：normal 深棕底 / hover 抬亮 + 哑光金边 / pressed 更亮下压，整体低对比不反光（哑光）。
- **C 背景去 banding + 噪点**：32×512 三段渐变（#143D2E→#0C261E→#060E0B）替代 8×256；叠加 FastNoiseLite 低频布纹（frequency 0.015、alpha 0.045、256² 无缝平铺）+ 径向暗角。
- **D 字体层级**：`style_title(26 粗 哑光金高光 #E3C98F + 投影)` / `style_subtitle(19 粗 #C9A25B)` / `style_body(15)` / `style_dim(13)`。**坑：Godot 4.7 的 `get_theme_font_size("font_size")` 单参查找不解析节点 `theme_type_variation`**（主题侧 `get_font_size("font_size","Title")` 正常、节点侧回落默认）——所以标题统一用节点级 override（style_*），不用 variation。各场景顶栏标题（图鉴/卡组/合成/当铺/设置/卡店/战斗）与覆盖层标题已全部接线。
- 金色三档统一：`C_GOLD_HI #E3C98F / C_GOLD #C9A25B / C_GOLD_LO #7A5A2E`（哑光 = 低对比高光）；进度条填充是程序生成的 48×12 圆角金色渐变纹理（`gold_fill`，圆角 alpha 逐像素裁剪）。
- 测试：`tests/test_theme_var.gd`（style_* 字号/颜色、make_panel 投影高光、gold_fill 纹理与圆角）。

## 顺手一轮：可读性（2026-11-30）

玩家反馈“不知道自己还有多少血、卡太大、天赋看不懂”，集中改了一批。

- **血条写数字**：`main.gd` 的 `_style_bar()` 改成返回一个叠在条上的 Label；条自身改成轮廓圆角 = 高/2 的胶囊，字带 4px 黑描边（在金条与暗底上都能认）。截图：庄家「50 / 50」、玩家「100 / 100」。
- **手牌上限 6 张**：`gambler.gd` 的 `MAX_HAND := 6` + `draw()` 开头拦截。（当时只写了描述、没真落地；2026-12-01 才以 `hand_cap` 实现，见下面「手牌节奏」一节。）每回合仍抽 3 张（`combat.BASE_HAND_SIZE` 未动），抽牌卡可以堆到 6。顺手把手牌缩到 `HAND_CARD_SC = 0.85`（170×237），腾出中间的桌面空间。
- **天赋竖卡 + 字徽记**：`card_view.make_augment` 宽 250→300（比例同卡面）；新增 `GameData.AUGMENT_MARK`（全 38 个天赋各一个汉字 + 族名，如 护/defend、码/resource、转/deck）与 `AUGMENT_TONES`（六族六色）。图标就是汉字：看一眼就知道这张卡干吗。要真图标得另做美术。
- **「本局战况」重做**：右下小按钮不再只列一串字，改成三堆真卡面（手牌 / 抽牌堆 / 弃牌堆，数量相加 = 牌组总数），每张小卡都点得开、弹出 1.0 倍大卡面 + 当前挡位的动态文案。位置在 `overlays.gd` 的 `show_run_deck()` / `show_run_card()`。
- **字号归并**：全局散着 13 / 14 / 15 / 16 / 17 五档字号，差 1px 看不出层级只觉得乱。压成「注释 14 / 正文 16」两档（13→14、15→16、17→16，共 36 处）。18/19/20 是标题级，目视本就接近，不动。`card_view.gd` 刻意不改：卡面是定高排版，字一大就溢出。
- **点击保护**：`make_card` 的展示用卡传空 Callable，原来一点就报 `call_deferred` on Nil。`_on_widget_gui_input` 开头加了 `if not on_click.is_valid(): return`。

## 声音：13 个合成音效 + 一首 BGM（2026-11-30）

之前只有 5 个音效、没有音乐，所有动画都是无声电影。这一轮补上音乐，并把音效扩到 13 个、全部走独立总线。

- **为什么不是 MIDI**：Godot 4 没有内建 MIDI 合成器，`.mid` 也不是 AudioStream 格式，要接 GDExtension 才能用。
- **为什么不是 AudioStreamGenerator**：它是实时推流（每帧 `push_buffer`），音乐这种长时间连续输出极易 underrun 爆音，而且一个 generator 只能出一路声音、不参与常规混音、还占主线程。合成音乐的正确做法是离线生成 PCM 静态资源（AudioStreamWAV）—— 项目本来就在用这条路。
- **BGM**：`assets/audio/SecondDealing.mp3`（153.692 秒，320kbps）。**这个引擎构建里 .mp3 没有 ResourceFormatLoader**：`load()` 报 `No loader found`，`--import` / `--editor --quit` 都不生成 `.import` 或 `.mp3str`，`AudioStreamMP3.load_from_buffer()` 是空实现。唯一可行的路是 `FileAccess.get_file_as_bytes()` 后直接赋 `stream.data`，实测能解出 153.692 秒；`music.gd` 的 `_load_track()` 就是这么做的。
- **autoload 常驻**：`project.godot` 的 `[autoload]` 加了 `Music="*res://scripts/music.gd"`。音乐不能每场景 setup —— 菜单 → 战斗 → 卡店 → 合成 是四个独立场景，各建各的播放器会每切一次就从第 0 秒重来。惰性加载：不调 `play()` 就不读那 6MB，`--script` 跑测试不付代价。
- **两条总线**：`Audio.ensure_buses()` 建 `Music` / `Sfx`，音量用总线 dB 控制（`-inf` 兜底，`linear_to_db(0)` 必须 clamp）。**坑：给不存在的总线名赋值不会报错，只会静默落到 Master** —— 症状是「音乐音量滑块拖了没反应」，所以 `_ensure_player()` 里显式再 ensure 一次（`test_music.gd` 抓到的）。
- **13 个音效**（`sfx.gd`，全部代码合成、16bit/22050/单声道）：dice / card / cash / bust / draw / chip（筹码）/ hit（受伤）/ win / lose / augment（选天赋）/ click / fuse / deny（打不出去）。新增的都在 `main.gd` 接了线：换押注档位 chip、掉血 hit、筹码见底 deny、破产 lose、撤离成功 win、选天赋 augment、合成成功 fuse。
- **设置**：新增「音乐」开关 + 「音乐音量」滑块（默认 0.45，BGM 是底噪）；原「音量」改名为「音效音量」。键名 `audio/music` / `audio/music_volume`。
- 测试：`tests/test_audio.gd`（13 个音效的时长与峰值、配方互不相同、总线幂等、音量 0 → -80dB）、`tests/test_music.gd`（素材在位、惰性加载、153.692 秒、循环开着、走 Music 总线、关音乐时 play 是 no-op）。

## main.gd 瘦身（2026-12-01 起，六轮）

`main.gd` 从 2814 行降到 2185 行，分六轮搬出去：

| 搬走的 | 去哪 | 说明 |
| --- | --- | --- |
| 截图模式（`_capture_and_quit` + `_force_big_hand`） | `scripts/shot.gd` | 253 行 |
| 战斗界面骨架（`_build_ui`） | `scripts/main_ui.gd` | 380 行 |
| 骰子演出（`_dice_check` / `_dice_paint` / `_input`） | `scripts/dice_overlay.gd` | `b1af20e` |
| 战斗日志 + ticker（`_on_combat_message` / `_flush_log` / `_show_log_line`） | `scripts/log_view.gd` | `9313a36` |
| 押注卡一排（`_make_bet_card` / `_refresh_bet_cards` / `_rate_*` / 悬停 / 点选转发） | `scripts/bet_row.gd` | 第三刀；`select_bet` 仍留 main（教学闸门 + Settings.last_bet） |
| 牌桌 HUD（血条 / 伤害与倍率显示 / 立绘悬停） | `scripts/table_hud.gd` | 第四刀；状态「上一帧看得见的值」一起搬走 |

两处都是「只被 `_ready` 调一次」的代码，却跟战斗状态机挤在一个文件里。约定统一：搬出去的函数收一个 `m` 参数，所有主控成员走 `m.xxx`（颜色常量也是 `m.C_GOLD`），本文件不持有状态。

**布局等价性怎么证明的**：`tools/dump_layout.gd` 实例化 `main.tscn`，把 33 个控件的 `get_global_rect()` 打成一行行文本；`git stash` 前后各跑一次做 `diff` —— 逐字节相同。比截图对比可靠：截图受手牌随机和镭射相位影响，同代码两次跑都可能不同。

## 血条两段：金=本金 蓝=保险（2026-12-01）

一条血条上同时说三件事，靠颜色区分，不靠再加一行字：

| 段 | 颜色 | 含义 | 起点 |
| --- | --- | --- | --- |
| 金 | `#E0B453` | 本金（真正的存款） | 0 |
| 蓝 | `#5F8FC4`（55% 透明） | 保险（这一回合的临时护甲，回合结束清零） | 0 |

**蓝段从最左端 0 起画，叠在金条上面**，不是接在金条右边。理由：结算顺序是
「先扣保险、再扣本金」，保险就该在最左端 —— 掉血时先吃掉那一截，吃穿了才轮到金。

蓝段是**半透明**的（alpha 0.55）：它压住金条左端时不是「换掉」那段颜色，而是和金叠成
青色。这样「金条有多长 = 本金有多少」这个直觉还在，不会被蓝段吃掉 18%。

**条宽固定、填充按上限等比例**。`_armor_bar()` 里 `wrap` 是 `EXPAND_FILL`，宽度由布局决定，
和 `max_bankroll` 无关；`ProgressBar.value / max_value` 才是比例。所以以后天赋加上限，
条不会变长，只会每一格变短。

### 层级（`main_ui._armor_bar` + `main._style_bar`）

从下到上依次是：`bg`（黑胶囊）→ `bar`（金）→ `ins`（蓝）→ `ghost`（白色损失段）
→ `center`（条中央的「62 +18 / 100」）。

后两层必须挂到 **`bar.get_parent()`（也就是 wrap）** 上，不能挂进 `bar` 里 —— 蓝段是 `bar`
的兄弟节点且排在它之后，挂在 `bar` 里的东西会被蓝段整块压住。第一版就是因此看不见蓝色。

### 两个坑

1. **`ProgressBar` 会把 `value` 夹在 `max_value` 以内**。保险会把有效血量顶到上限之上
   （62 + 18 = 80 对 100 还不会，但 100 + 18 = 118 就会），被夹之后蓝段画不满。修法：`ins.allow_greater = true`（超出部分停在同一位置 = 满条）。

### 断言

- `tests/test_ui.gd`：蓝段存在、保险 0 时蓝字不显示、有保险时显示、`bankroll_ins_bar.value == 15`
  （蓝段只画保险本身，不是「本金 + 保险」）。
- `tests/test_preview.gd`：悬停护盘时蓝段 `> 0`，移开归 `0`。

> 曾经还有一段红 = 「庄家这一手要打掉多少」。删掉的理由：它把「预估」画成了「已经发生」，
> 而且和「下一手 12」那行小字说的是同一件事。现在伤害预估只留小字，条上只画真实状态。

## 庄家手牌：牌背朝上，悬停翻面（2026-12-01）

庄家原来是一排 `make_mini` 小方块（104×50，牌名 + 等级），和玩家那边的扇形大卡完全不是
一套语言。现在改成同一套牌、但是「镜像」的 —— 双方面对面，庄家手里的牌对玩家来说就是倒的：

| 项 | 玩家 | 庄家 |
| --- | --- | --- |
| 缩放 | `HAND_CARD_SC 0.85`（170×237） | `DEALER_CARD_SC 0.58`（116×162，近大远小） |
| 弧线 | `HAND_ARC 14`，中间**高** | `DEALER_ARC 8`，中间**低**（朝他那边翘） |
| 旋转 | `+per × (i − 中)` | `−per × (i − 中)`（镜像） |
| 叠放 | `z_index = i`，右压左 | `z_index = n − 1 − i`，左压右 |
| 轴向 | `pivot = (cw/2, ch)` 底边中点 | `pivot = (cw/2, 0)` 顶边中点（牌从庄家手里垂下来） |
| 正面 | 直接可见 | 牌背，鼠标压上去才翻 |

### 牌背（`card_view.make_card_back`）

`_art_texture` 的暖深色渐变（`#3A2820` → 近黑）+ 2px 金边 + 中央「◆ / 下　注」纹章。
**投影**（`shadow_size 9`）是必需的：牌背是纯深色，叠在一起只看金边分不出前后。

坑：最初还画了一道 1px 的内层细金边，缩放 + 旋转之后被抗锯齿啃成虚线，像裁切线 —— 删了。

### 翻面（`main._flip_dealer`）

两段 tween：`scale:x` 1 → 0.04（0.09s）→ 换 `visible` → 0.04 → 1（0.11s）。
只动 x 不动 y，所以卡不会跳出牌位，看起来像绕竖轴转了 90°。

### 悬停（`main._update_dealer_hover`）

和玩家手牌抬起**同一套做法**：`_process` 每帧轮询 `slot.get_global_rect().has_point(mouse)`，
不用 `mouse_entered` 信号 —— 卡片被重建、被别的控件压住时信号都会漏，两套驱动一叠就打架。

### 代价

庄家手牌从「一眼看全」变成「要悬停才看得见」，庄家区高度也从 ~114 涨到 ~208。

## 手牌节奏 + 三处审计修复（2026-12-01）

照着 `card-game` 那套验收标准把项目过了一遍，顺手把抽牌节奏也改了。

- **开场各抽 3 张，之后每回合补 1 张，手牌不清空**（`gambler.gd` 的 `hand_size` = 3 / `draw_per_turn` = 1；2026-12-02 晚起玩家改为每回合补 2 张、筹码回 2，庄家仍是 1 张——见 `Combat.PLAYER_DRAW_PER_TURN`）。原来每回合都抽 3、打完清空；现在手牌是库存 —— 攒着能一次打三张，不留就每回合一张。上限 `hand_cap = 6`。（2026-12-02 追加：每回合摸牌允许暂时超过上限，多摸的牌先留在手里，回合结束时由玩家自己挑丢哪几张——`combat.hand_overflow` 信号 + `overlays.show_hand_discard()` 弃牌面板；没有 UI 在听的测试/自动对局会自动丢掉最不值钱的几张，不会把回合卡死。）
  - 庄家同一套规则。它的 `_dealer_act` 是「手牌打空」循环，所以自然变成每回合 1 张 —— 敌人强度基线因此整体下降（押 1 ≈ 3.3/回合，押 2 ≈ 13，押 3 ≈ 39），`test_enemy_strength` 的期望值已按新机制重算。要恢复旧强度只能加押注档位或改庄家抽牌数，那是另一个决定。
- **limbo：出牌不再先丢进弃牌堆**（`combat.gd` 的 `play_card`）。原来顺序是「摘出手牌 → 进弃牌堆 → 结算」，「头彩」这类抽牌效果在牌堆见底时会把弃牌堆整个洗回来 —— 包括这张**正在打的牌**，于是同一张卡能打两次（探针实测 `same_card_back_in_hand=true`）。现在结算期间它待在 `Gambler.limbo`（不算任何 zone），结算完才落进弃牌堆。`_deck_count`（孤张判定）与 `_preview_play` 一并跟上。
- **洗牌走自己的种子**（`gambler.gd` 的 `_shuffle` / `Combat.setup(..., seed_value)`）。`Array.shuffle()` 吃全局 RNG、`rng.randomize()` 每次换种子，同 seed 也复现不了。现在牌堆用 Fisher-Yates 配 `Combat.rng`，`setup` 传 `seed_value >= 0` 时固定。这是以后做每日挑战、复现「这局很怪」的地基。
- 新测试：`test_zones.gd`（40 场 330 回合，每步检查 uid 守恒 + 不重复 + 手牌节奏 + limbo 回归）、`test_seed.gd`（同 seed 轨迹一致、换 seed 必变）。

## 敌人 AI（2026-12-02）

`combat.gd` 顶部新增 `DEALER_AI` 打法表，按敌人 `id` 给每个敌人专属节奏；`_dealer_act` 从「从左到右打空手牌」改成「按表挑牌 + 会收手」：

- **押 1 的敌人打 4 张**（小鬼 / 老千 / 铁算盘 / 收税人 / 抽水机 / 双薪 / 镜像 / 腐蚀者）→ ≈10 点/回合。
- **押 2 的敌人打 2 张**（霉运 / 账房 / 疯子 / 荷官）→ ≈14~22 点/回合（2026-12-02 敌人伤害减半）。
- **押 3 本尊**一张 20；**双簧** 6 张 ≈20；**新手庄家**不接 AI（标准牌）。
- 选牌规则：`guard_first` 的（账房）先铺护甲再押 2；`double_at` 的（疯子）倍率 ≥4 时把最后一张换成加倍；其余 press → double → guard 优先。
- 三个教学副本 `rule="tutorial"` 不进 AI —— 第三课台词「庄家回手 13」按旧节奏写死，不能动。

实测（40 回合 × 30 场，伤害减半后）：押 1 档 9.9~10、押 2 档 14~22、押 3 20。`test_enemy_strength` 按实测重填，新增 `test_enemy_ai.gd` 锁打法表与教学隔离。

## 图鉴搜索（2026-12-01）

五个页签（卡牌 / 天赋 / 词条 / 敌人 / 名词）共用一个搜索框，**切换页签时关键字保留** —— 想「所有提到保险的卡和词条」可以搜一次翻五页。

- 卡牌页搜的是 **id + 卡名 + 标签 + 三级描述全文**。玩家常记得的不是卡名，是「那张在某个等级会写『本金』的卡」，所以三级文案都进了检索范围。
- 搜索框和「命中 / 总数」计数**并入页签那一行**的右侧。这一屏最缺纵向空间，单独占一行就是白掉 40px 给一个空条。
- 敲字时走 `_render(cur_kind, false)` 跳过淡入 —— 每敲一个字整页闪一次很难受；点页签才播淡入。
- 一条都没命中时不显示空网格，改成单列 + 一句「没有匹配的条目　·　换个字试试，或者清空搜索框」。
- 截图用 `-- shot search=倍率`：`codex.gd` 的 `_build()` 末尾解析 `search=` 直接灌进搜索框。

## 局内插曲：一阶段最多一次（2026-12-01）

打赢一场之后，有 65% 的概率在下一场开打前插一段**文字事件**：一张卡面大小的插画区 + 三个选项 + 一段结果。不做房间、不做地图、不改变流程 —— 它只是让「一个阶段连打」中间有一点呼吸。

- **位置随机**：`roll_event_slot()` 按在场数掷 1..(场数-1)（不含最后一格，撤离点不插队），`event_at == fight_index` 时才弹。没触发（35%）本阶段就一次都没有。
- **「牌桌边的陌生人」（换钱事件）只动战利品**：可选对象是 `run_loot_cards`，**绝不碰 `run_deck`**。这是硬约束 —— 已经在牌组里的卡是玩家带到这一局的本钱，一个随机事件不该能拆掉它。`test_events.gd` 里逐张断言牌组张数与内容不变。
- **卖价 = 卡价 × 0.6**（`event_sell_price()`，`EVENT_SELL_RATIO`）。比当铺的 0.6 一致，比卡店的卖价（0.3）高 —— 因为这是「还没带出去的东西」，玩家没有别的价钱可比。
- **天赋事件不进名额**：`_grant_event_augment()` 直接给人，不走 `used_augments`（那是难度档位定的每次三个）。池子空了就折成 150 金。
- **酒杯**：120 金换 25 本金，钱不够时按钮变灰并直接写出「你只有 N」。不做「先扣成负数」这种事。
- 触发链路：`_on_combat_won()` 的 `else` 分支先判 `if event_at == fight_index and fight_index < stage_fights.size(): _show_event(); return`，否则才是 `_start_battle()`。

### 顺带调的两处

- **卡店 3 格 → 5 格**（`SHOP_SLOTS := 5`）。同时把 `SHOP_LV2_CHANCE` 从 0.25 压到 **0.15**：5 × 0.15 = 0.75 张 Lv2/货架，和原来 3 × 0.25 完全等价 —— 格子翻倍但「大件」的期望不变。若沿用 0.25，「至少一张 Lv2」会从 58% 涨到 76%，小卡就变成陪衬了。
- **图鉴排序**：卡牌页多一个「稀有度 / 卡名」切换按钮（`_toggle_sort()`，`ordered.sort_custom`）。只给卡牌页，敌人和天赋一共十几条，排不排都看得完。**不做卡店筛选** —— 一次只卖 5 张，筛了反而多一步。

## 教学局：一场真的对局，六幕手把手（2026-11-30）

主页多了「教 学 局」按钮。它**不是贴图说明书**，是一局真打的战斗：同一个 `Combat`、同一套骰子、同一副牌，只是玩家赢的那 50 金由教学给。

- **六幕各锁一种操作**：① 押注（只放押 1，押 2/押 3 会被 `deny` 播报挡住）→ ② 出「压注」（看骰子）→ ③ 出「加倍」（讲倍率是平方的）→ ④ 收手（讲兑现系数 0.4）→ ⑤ 庄家回手（讲他的 0.8）→ ⑥ 放开。锁的是**动作**不是界面：其他按钮照常亮着，点了会弹出「先做这一步：xxx」。
- **台词里的数字全部现算**：`_tut_ctx()` 从 `combat` 读当前倍率、成功率、收手伤害、庄家这一手打掉多少，`Tutorial.line(step, ctx)` 再拼字符串。所以「你现在 ×4，只能打 6 点」永远和血条上的一致，不会因为改了数值而说谎。`test_tutorial.gd` 里专门断言了「倍率变了台词跟着变」。
- **前两手强制通过**：`_play_card_at()` 里 `if tutorial and tut_step <= 2: combat.forced_bet_roll = 0.999`。判定方向是 `roll < chance` 算爆，所以「必过」要掷最大值 —— 一开始写成 `0.0`，结果第一手必爆、剧本直接崩，`shottutorial3` 的 `STEP_AFTER_2_CARDS=1 mult=1.0` 就是这么暴露出来的。
- **引导条不是覆盖层**：`tutorial_bar.gd` 是一条全屏透明层（`z_index 240`），只在目标控件外画一个 9px 外扩的高亮框（呼吸 0.55~0.90），横幅用**比例锚点**（`anchor_top = 0.30`）而不是像素 —— 720p 在 y=216、1080p 在 y=324，两种分辨率都不压手牌。**坑：子节点的 `z_index` 是相对父节点的**，父 240 加子 241 就是 481，会盖住结算弹窗（`Z_OVERLAY = 300`），所以框和横幅只能写 1 和 2。
- **不能用 `overlays.notice()` 播提示**：它无条件 `m.overlay.visible = true` 并加一个面板到 `m`，2.6 秒后只让面板自己淡出，**overlay 不会关回去** —— 战斗中调用会留一层黑幕。所以挡路提示走 `juice.pop_text()`。
- **牌组**：`TUTORIAL_DECK` = 3 压注 + 2 加倍 + 3 护盘 + 1 点数；手牌固定 press / double / guard（`_tut_deal()`），抽牌堆 6 张压注。对手 `TUTORIAL_OPPONENT` 是 30 本金的「新手庄家」，`can_bust: false`。
- **不给钱的情况**：「跳过教学」直接回主页，一分不给；赢了才 `Profile.first_time("tutorial_done")` 给 50 金，再赢不再给。
- 截图：`-- shottutorial`（第 1 幕）`-- shottutorial3`（自动押 1 打两张，停在第 4 幕）`-- shottutorialend`（结算页）。
- **六幕全走通了才算数**：`test_tutorial_play.gd` 实例化 `main.tscn` 真打一遍 —— `select_bet(1)` → 两次 `_play_card_at(0)` → `_on_end_turn_pressed()` → 等第 5 幕自己讲完 → 第 6 幕。第 6 幕原本是**死代码**（没有任何入口能推进到 `tut_step == 5`），就是这条测试抓出来的；现在 `_tut_enter(4)` 会用 `_schedule_tut_final()` 起一个 4 秒计时器推进。
- **收手是协程**：`_on_end_turn_pressed()` 里有 `await _cash_out_fx()` 和 `await _dealer_windup()`，测试里必须 `await m._on_end_turn_pressed()`。直接调用再 `await process_frame` 读到的是「还没收手」—— 三个断言会全红，而且看起来像功能坏了。

### 第二课：筹码 / 保险 / 天赋与合成（2026-12-01）

主页「教学局」旁边多了「进阶」按钮（`_start_tutorial.bind(2)`）。课程长度不同，所以剧本表按课次分派：`tutorial.gd` 里第一课是 `ALLOW / TARGET / line()`，第二课是 `L2_ALLOW / L2_TARGET / l2_line()`，`main.gd` 用 `_tut_allows(action)` 和 `_tut_target(step)` 两个入口按 `tut_lesson` 分流。

- **三幕**：① 点「护盘」讲筹码（`chips_per_turn` 每回合重置，打一张花 1 点）→ ② 讲保险（只挡伤害不换钱，先扣保险再扣本金，每回合清零）→ ③ 纯讲解天赋与合成（每深入一个阶段三选一；3 张同名同级 → 1 张高一级，9 张 Lv1 = 1 张 Lv3）。
- **对手押 2**（`TUTORIAL_OPPONENT2`，50 本金「账房」）：押 2 每注给 +3 倍率，收手一次就能打出两位数，保险才有可讲的东西。押 1 的伤害太低，讲保险等于讲一个用不上的数。
- **最后一幕的按钮是「明白了」而不是「跳过教学」**：`show_step()` 多收了 `head / total / btn` 三个默认参数。点「明白了」走 `_tut_finish(true)` 给钱 —— 那是读完教程，不是跳过。`_tut_skip()` 里按「第二课且停在最后一幕」判了一次。
- **两课各自记奖励**：`first_time` 的 key 分 `tutorial_done` / `tutorial2_done`，各 50 金，各只给一次。
- **闸门必须按课次分派**：`select_bet` / `_play_card_at` / `_on_end_turn_pressed` 三处原先直接问 `Tutorial.allows(tut_step, ...)`，第二课接上去就会错位（第一课第 1 幕只许押注，第二课第 1 幕只许出牌，同一张表互相打架）。`test_tutorial_play.gd` 的后半段专门断言这份表。

## 教学局第三课：押 2 的份量（2026-12-01）

主页「教学局」→「进阶」二级菜单里的第三项（`_tut_lesson_entry("第 三 课　押 2 与押 3", ..., 3)`）。

- **六幕**：① 押 2（80% 爆率 vs 押 1 的 90%，+3 vs +1）→ ② 押 2 给的倍率（×4，是 mult² 倍底子）→ ③ 加倍再拉一次（+3 变 +6，倍率到 ×10，平方放大 6.2 倍）→ ④ 收手（6 伤、90% 成功率、押 1 只有 +1）→ ⑤ 庄家回手（真实打掉 13 本金，押 1 只丢 7）→ ⑥ 收尾（真正的大赌注在撤离点）。
- **押注锁死在 2 档**：`L3_ALLOW` 前三幕只放行 `bet2`，`select_bet()` 拒绝押 1/押 3 并给台词（「台词里的 +3、80% 都是按 2 档说的」）。押完进第 2 幕，两张牌各推进一幕。
- **筹码要够**：押 2 每张花 2 点，默认 3 点只够一张，第二张会被 `_play_card_at` 自动降回押 1——「+3 变成 +6」就不成立。`_tut_deal()` 给第三课发 6 点筹码，两张都按 2 档打出去。
- **对手血要厚**：`TUTORIAL_OPPONENT3` 本金 200。40 点时押 2 + 加倍打出的 100+ 伤害直接把庄家打死，幕 4 收手后直接赢，庄家回手那一拍（幕 5）永远看不到。
- **三课各自记奖励**：`first_time` 的 key 加 `tutorial3_done`，读完给 50 金，只给一次；「跳过教学」一分不给。
- 测试：`test_tutorial.gd` 的「第三课」段断言闸门表 / 目标控件 / 台词数字（含「换爆率台词跟着变」）；`test_tutorial_play.gd` 真打第三课六幕（押 2 → 两张牌 → 收手 → 4 秒自动进最后一幕 → +50 金）。


## 发布后修掉的四个 bug（2026-11-27）

- **① 秒杀敌人后，下一个敌人的血条被清空** —— 上一场敌人死亡时启动了「血条补间到 0」（`juice.catch_up_bar`，带 0.14s 延迟），秒杀后立刻进下一场，旧补间跑完就把新敌人的血条拉到 0；再打一下才「恢复」，是因为下一次伤害走了另一条分支、而那条分支会先杀旧补间。
  修法：`juice.stop_bar_tween(bar)` 暴露出来，`_refresh_dealer_hp()` / `_refresh_player_hp()` 的「直接对齐」分支先杀旧补间再赋值。回归测试 `test_bugfix.gd`。
- **② 护城河的「保留保险到下回合」看起来没生效** —— 机制本身没坏（`combat.gd` 置 `insurance_keep`，`gambler.start_turn` 保留并消费它），坏的是**可读性**：保险会先挡本回合庄家的攻击，押 1 只给 5 点、通常被一次攻击吃光；而伤害播报只写「受到 0 点伤害」，从不提保险。
  修法：`_deal_damage()` 分三种播报（全挡/挡一部分/无保险），`_begin_round()` 在回合开始时播报「护城河：N 点保险留到了这一回合」。
- **③ 主页跳转「爆闪白」** —— `change_scene_to_file` 之后旧场景（连黑幕）被释放、新场景还没 `_ready`，中间有一帧用默认清屏色渲染，浅灰就是那下白闪。
  修法：`project.godot` 的 `rendering/environment/defaults/default_clear_color` 设成深绿黑 `#060E0B`。
- **④ 显卡占用 50%+** —— 窗口模式下没有 vsync/帧率上限，2D 游戏被跑到上千帧。
  修法：`project.godot` 加 `application/run/max_fps=120` + `display/window/vsync/vsync_mode=1`。
- **顺带修的第五个**：出牌时飞出去的那张「幽灵卡」是 `juice.fly_card` 重新造的，没带战斗手牌的动态文案 —— 牌一飞出去文字就从「+6 倍率」变回公式。现在 `fly_card(..., desc)` 带上同一份文案（`test_bugfix` 里有断言）。

## 上桌规则修正（2026-11-27 第二批）

上架前玩家报的六个漏洞 + 三个界面要求，全部改完并写进 `test_bugfix.gd` 的 `_test_run_rules()`：

- **① 入场费不够也能进** —— 以前 `_pay_entry_fee()` 是「把剩下的花光也算你入场，欠的不追」。现在 `_can_afford_mode(id)` 先判余额：钱不够直接拒绝、右下角弹一条红字 `overlays.notice()`，难度卡上会写「入场费 100 —— 银行只有 50」并压暗；新手场永远免费，所以永远还有地方可去。
- **② 每换一个敌人就回满血** —— 以前 `_start_battle()` 每次都把 `GameData.RUN_HP` 传给 `combat.setup()`。现在有 `var run_hp`：赢下一场时记 `combat.player.bankroll`，**只有推进到新阶段才回满**（血上限按档位 100 / 200 / 280，没有战后回血，跨场只带当前血量）。
- **③ 卡组页 / 图鉴第一排卡面被削平、左边被切** —— 卡面边框往外扩 2px，正好贴住 `ScrollContainer` 的裁剪边界，被 `clip_contents` 削掉。修法：两个页面都在 grid 外面包 6px `MarginContainer`。
- **④ 直接杀进程能带不满 9 张的牌组进游戏** —— `_start_battle()` 入口现在做强校验：不满 `Profile.MAX_DECK` 就先试 `ensure_deck_ready()` 自动补齐，补齐不了直接弹选牌组、不许开打（不管从哪条路进来）。
- **⑤ 图鉴敌人立绘没圆角** —— 新增 `shaders/rounded_mask.gdshader`（SDF 圆角蒙版），`EnemyPortrait.make_portrait()` 给 TextureRect 挂这个材质。**用蒙版而不是把 PNG 切成圆角**，是为了以后换真美术时不用重做图。
- **⑥ 战利品直接进了战斗牌组** —— 删掉 `_on_loot_picked()` 里的 `run_deck.append(card)`（以及底牌的同类一行）。战利品现在只进 `run_loot_cards`，**撤离成功才 `Profile.add_to_collection()`**。
- **⑦ 血量上限跟着当前血量一起变小**（2026-11-28 玩家报）—— `run_hp` 跨场传递时，`Gambler.setup(cards, hp)` 里 `max_bankroll = hp` 把上限也设成了当前血量：100 → 80 之后，下一场变成 80/80。修法：`combat.setup()` 尾部加 `player_max_hp: int = -1`，`_setup_gambler()` 里 `if max_hp > 0: g.max_bankroll = maxi(max_hp, g.bankroll)`；`main.gd` 传 `run_hp_max`，于是界面显示 80/100。`_test_run_rules()` 里锁了这条。
- **界面要求 A：悬停敌人头像看描述** —— `EnemyPortrait.describe(opp)` 拼「名字 · 档位 / 描述 / 本金 · 每张押多少 · 特殊规则」，用自绘 tooltip 显示（内置 tooltip 没中文字体）。
- **界面要求 B：左侧金币收益** —— 战斗左边「本局收益 +N」，数字变化用 `tween_method` 滚动 0.55s（CUBIC/EASE_OUT）+ 数字弹一下，下面一行「战利品 N 张」。
- **界面要求 C：右侧「牌组」按钮** —— 打开本局实时牌组：按 `card_id` 聚合（`Lv2 压注 ×3`）、桌上金币、剩余本金、战利品列表（标明「撤离成功才带得走」）。截图开关 `-- shotrundeck`。

**顺带修掉一个导出隐患**：`EnemyPortrait.load_texture()` 原来用 `Image.load_from_file("res://...")`，导出后 `res://` 里的 PNG 只有导入产物，这条读法在 exe/apk 里拿不到图（编辑器里还会警告 `Loaded resource as image file, this will not work on export`）—— 现在优先 `ResourceLoader.load()`，只有开发期刚生成、还没导入的图才回退到 `Image` 读法。

## 卡牌效果说明书（Word / PDF）

给「看不懂卡面」的玩家写的逐张说明，**卡面文字由代码直接导出**（`tools/dump_cards.gd` → `docs/cards_dump.json`），所以永远和游戏内一致：

```bash
godot --headless --path . --script res://tools/dump_cards.gd   # 导出卡面数据
python tools/build_cards_doc.py                                 # 生成 docx
```

产物：`docs/下注-卡牌效果详解.docx`（22 页，含术语表、押注为什么是平方收益、36 张卡 × 三级 × 三档的表格、每张卡的「怎么理解」和「注意」、8 条 FAQ）。PDF 副本 `docs/下注-卡牌效果详解.pdf` 由 docx 转出。

> 2026-12-02：这两份说明书是 11 月的旧版，已归档到 `docs/archive/`；重新生成会落在 `docs/` 下，不会覆盖归档。

## 彩蛋：隐藏卡「底牌」

- **获取条件**：击败 Boss「庄家·本尊」且**整场战斗一次都没爆牌**（每局只能拿一次）。结算时会跳出特殊战利品「庄家把底牌留在了桌上」。
- **效果**：Lv3 无词条 —— 兑现系数按庄家算（0.8，玩家只有 0.4），倍率固定 +6（跟押注无关，押 1 个筹码就是满额伤害）。
- **它不存在于图鉴**：定义在 `game_data.gd` 的 `HIDDEN_CARDS`（遍历 `CARDS` 的地方天然看不到它）——图鉴不显示、卡店不卖、掉落池不掉、合成不了，唯一入口就是那个事件。
- **外观**：全场唯一**金框 + 金色卡面 + 猫眼镭射**（即使全局关掉镭射也亮），一眼就知道这不是池子里的牌。
- 判定入口：`main.gd` 的 `busts_this_fight` 计数（`combat.busted` 信号）+ `GameData.ace_condition()`；截图页 `ace_shot.tscn`（`--` 直开）出 `_ace.png` 对比图。

## 数值现状

详见 `docs/平衡报告_v2.md`。基线（起手牌组、贪心 bot、每张押 3、每档 300 样本）：

- 中档基准牌组（mid）：撤离点①（第 1 阶段）普通 **55.5%** / 困难 **41.5%**；撤离点②（第 2 阶段结束）普通 **33%** / 困难 **15.5%** —— 目标 60/30、40/20
- 三档耐久：**100 / 200 / 280** 血，**没有战后回血**，一个阶段打完才回满；每阶段 **3 / 5 / 7** 场、**阶段无尽**
- 敌人每回合伤害减半（2026-12-02 与「5/7 场」一起确认），B 档的出牌强度不变
- 撤离点② 的补偿靠**深潜阶梯**（Lv2/词条保底、深层 Lv3；困难更早更高），不靠提高通过率
- 明确不改的四条：伤害公式（兑现 × 倍率²）、押注表 [1,3,6]、每阶段场数构成（3/5/7）、阶段结束才回满

> 旧版 6 敌人的 25 次小样本快照已删（噪声 ±10% 且敌人早扩到 15 个），一切以平衡报告为准。

---

## 卡店 / 卡组页的真数字（2026-12-01）

- 卡店和卡组页**不再有「描述按 押 1 / 押 2 / 押 3」切换器**：卡面直接把三档数值写在一行、用横杠隔开（同一张咬牙 Lv1：「+2/+4/+7 倍率」；只有随押注变的数字才展开，`+7 保险` 这种固定值保持原样）——`GameData.desc_all_bets()`。战斗里手牌上的描述仍按当前押注档位显示。
- 默认档位 = 玩家上一次在战斗里选的押注档（`Settings.last_bet`，`main.gd` 的 `select_bet()` 里写）。它只在这一次运行里有效，不落盘、也不在设置面板上 —— 它是一次操作的结果，不是偏好。
- 描述来自 `GameData.desc_at_bet(card, bet)`，和战斗手牌同一个函数；价格、稀有度、词条折扣都不受档位影响。
- 图鉴（图鉴 → 卡牌）**不跟**：那里已经用 I / II / III 做等级切换，再加一维押注会让它变成二维切换，反而更难查。图鉴保持公式 + 三级对比。
- 顺带修了一个渲染健壮性问题：词条 id 未知时（旧存档、手写测试数据）卡面原本会留一个「词条 · 」的空标题，现在整段词条区不渲染。

---

## 存档续跑（2026-12-01）

- 每场战斗开始前写一个存档点（`Profile.run`），字段：难度 / 牌组（含 uid）/ 本金 / 桌上金币 / 战利品 / 天赋 / 阶段 / 本阶段对手名单 / 场次 / 彩蛋标记 / 续打次数。写进同一个 `profile.json` 的 `run` 键，不另开文件。
- 主页在**确实有一局在跑**时多出一个「继 续 上 一 局」按钮，tooltip 写明「第 N 阶段 · 第 M 场 · 本金 X」。没有局可续就不显示 —— 摆个灰按钮只会骗人去点。
- 恢复的是**下一场还没开打**的状态：对手名单从存档里读，不会重抽。所以读档刷不出新的战利品三选一，只能把同一场再打一次（单机游戏，不防作弊，只防丢进度）。
- 撤离成功、全灭、开新局三条路都会 `Profile.clear_run()`，把点清掉。
- 存档点坏了（牌组不满、对手名单空、场次越界）就静默清点回主页，不弹错。
- 彩蛋「底牌」的标记也进存档 —— 不然读档后 `ace_taken` 回 false，同一局里能再刷一张。

---

## 清理：3D 试验与死代码（2026-12-01）

- **3D 试验全部移除**：10 个脚本（`battle3d_view.gd` / `battle3d.gd` / `holo_card3d.gd` / `hand3d.gd` / `table3d.gd` / `holo_proto.gd` / `hand3d_demo.gd` / `battle3d_demo.gd` / `card_art_preview.gd` / `card_editor.gd`）+ 8 个场景 + 2 个测试 + 4 个 3D shader + 3 个指向它们的 `.bat`。2D 路径一行没动；`card_foil_driver.gd` 保留 —— 它是 2D 镭射的参数驱动，不是 3D 遗留。
- **删 10 个零调用函数**：`audio.mute_all`、`foil_styles` 的 `style_names` / `has_style` / `styled_count` / `params_snapshot`、`game_data.loot_for_slot` / `pick_run_opponents`、`main._rotated_aabb`、`ui_theme.style_body`。
- **所有按钮按下都响 click**：`sfx.gd` 的 `Sfx.setup(host)` 监听 `tree.node_added` 并遍历现有树，给每个 `BaseButton` 挂一次点击音（meta `sfx_click` 防重复连接）。此前 `click` 定义了却 0 调用，菜单/卡店/图鉴/当铺/合成的按钮全是静音的。
- 验证：32/32 测试通过；改动前/后各拍一张同一 `-- shotbattle` 图做像素 diff，差异全部落在镭射与手牌浮动的动画区，且与「同一构建连拍两次」的噪声同量级、bbox 完全一致（412×276 那块），确认没有结构变化。


## 开发约定（给以后的自己和下一个接手的人）

- **只在用户明确说「封装 / 打包」时才重新导出 exe/apk**（用户 2026-11-27 定的规矩）；平时改完代码跑测试 + 提交即可。
- **绝不用 PowerShell 重写含中文的文件**（`Set-Content`/`Out-File` 会把编码弄坏，历史上毁过一次 `main.gd`）；改中文文件用 Python `io.open(..., encoding='utf-8', newline='\n')` 或本会话的编辑工具。
- **`.bat` 文件的注释必须是 ASCII**（cmd 里中文注释会乱码），正文想显示中文就 `chcp 65001`。
- **PCRE 不认 `\u2013` 转义**：正则里要 en-dash 就写真的 `–` 字符。
- **提交前跑全量测试**（下面 30 个，判据=退出码 + 无 `FAIL` 行 + 无 `SCRIPT ERROR`）；加新场景必须把它加进 `test_scenes.gd` 的 SCENES 列表（有过一次主页灰屏就是这么漏的）。
- **删 `if` 分支必须连 `else` 一起删**（漏过一次，`overlays.gd` 解析失败拖挂 3 个测试）；改完立刻跑一遍对应测试而不是只看 diff。
- 截图验证用 PIL 做像素统计（均值/色板普查/连通域），别靠「肉眼看图」。
- 存档四个文件：`profile.json` / `settings.cfg` / `foil_styles.cfg` / `card_overrides.cfg`，都在 `user://`（现在映射到 `%APPDATA%\Godot\app_userdata\下注`）。
- 安卓升级必须沿用 `xiazhu.keystore`（密码 `[REDACTED]`），丢了只能换包名重上架。

## 玩完请回答

1. **六个对手打起来，你能感觉到"性格"吗？** 哪个最明显？
2. **回到主页 / 重新开始，够不够顺手？**
3. **图鉴里 36 张卡，有没有你一次都没用过的？**

第 3 题能告诉我哪些卡是废的。
