# 下注 · 原型 v7

**你和庄家在同一张牌桌上。他不冒风险，所以你必须冒。**

> 已用 **Godot 4.7.2** 验证：项目可编译、三个场景可加载、逻辑测试通过。

---

## 怎么跑

1. 打开 Godot 4.x。
2. 项目管理器 → **导入** → 选中本文件夹里的 `project.godot`。
3. 点右上角 **运行项目**（F5）。

进入**主页**，有「开始游戏」「图鉴」「退出」。

> 小提示：你下载的 Godot 解压后是一个**名字以 `.exe` 结尾的文件夹**，真正的程序在里面。

---

## 一局的结构（搜打撤 v2 · 无尽）

```
银行（局外，仅内存，新玩家 500）
  │  入场费 100：银行 -100，这 100 就是你的本金（= 血量上限）
  ▼
阶段 1:  普通 · 普通 · 小Boss ·◆撤离点①  普通 · 普通 · 大Boss ·◆撤离点②
													   │
			 ┌─────────────────────────────────────────┘
			 ├─ 收手离场：本局金币全部进银行，回主页
			 └─ 继续：进入下一阶段（庄家加厚、钱更多），阶段开头给一个海克斯
```

- **入场费固定 100**。银行不够 100 也照样能进（扣到 0，欠的不追），本金照给 100。
- **阶段无上限**。每深入一阶，庄家本金 ×(1 + 0.28 × 阶段数)，每 3 阶段再 +1 筹码。
  阶段 30 的敌人总本金约是阶段 1 的 8.9 倍。
- **海克斯一局最多 3 个**，只在"新阶段开始"时给。阶段 4 之后没有新强化了 —— 成长有终点，庄家没有。
- **破产**：本金、本局金币、本局战利品全部消失，**带进来的那副牌组也会丢**（银行里的钱还在）。
- **血量恒定 100**：每场战斗回满，赢钱不会让你更抗打。
- **掉落 = 敌人本金的百分比**：普通局 30% · 小 Boss 60% · 大 Boss **100%**（赢走他全部本金）。
  所以阶段越深，掉落自动越厚：阶段 1 打满约 150，阶段 5 约 330（2.2×），阶段 20 约 940（6.1×）。
- **战斗界面右上角实时显示「本局已获 +N ｜ 银行 N」**，庄家信息里还会写「赢下可获 +N 金币（他的本金 30%）」。

**每阶段从 6 个敌人里按 tier 随机抽**，同一阶段内可能遇到同一个对手两次。

> 注意：银行目前只存在内存里（`profile.gd` 的 static var），关掉游戏就没了。
> 收藏和银行只活在内存里，关掉游戏就没了 —— 存档还没做。

---

## 六个敌人

| Tier | 敌人 | 本金 | 性格 |
|---|---|---|---|
| 1 | 庄家·小鬼 | 50 | 标准。认识规则用 |
| 1 | 老千 | 58 | 你的**保险效果减半** |
| 2 | 收税人 | 52 | 每两回合**抽你 1 个筹码** |
| 2 | 抽水机 | 68 | 每回合**多拿 1 个筹码**，能打 4 张牌 |
| 3 | 疯子 | 52 | 每张**押 2**，而且**会爆** |
| 3 | 荷官 | 44 | 本金薄，但**兑现系数 0.9**、每张押 2 |

---

## 已实现的内容

- **36 张卡**，4 个流派（压 / 守 / 穷 / 快），每流派 9 张、**9 张全不同**
- **卡实例化**：每张卡是 `{id, lv, affix}`，同一张卡可以带不同的等级和词条
- **12 个词条**：条件型（孤张/共鸣/末手）、转化型（硬提/回本/折算）、连锁型（接力/铺路）、风险型（险注/赤贫/贱卖/变币）
- **战利品**：只有 Boss 掉卡，三选一，**撤离成功才进收藏**
- **卡牌等级（Lv1/Lv2/Lv3）**：数值写在 CARD_LV，文案写在 CARD_DESC，三个等级走同一段结算代码
  - 铁律：**升级只放大收益，绝不放大代价**——加倍永远 +15% 爆率，血契永远掉 5 血
- **合成**：3 张「同名 + 同级」→ 1 张高一级，产物**没有词条**；收藏不足 11 张不许合成；卡组里的牌不参与合成
- **卡组编辑**：卡组行和收藏区都是**真卡面**（0.65 倍，9 张一行），点开看完整卡面；
  - 为什么不是图鉴的 0.72：9×144 + 间距 = 1360 > 可用 1236，0.65（130 宽）是能一行放下 9 张的最大尺寸每张卡实例唯一（有 uid），同名最多 3 张
- **卡店**：用银行的钱买卡，刷新货架 30
  - 定价原则：**价格 = 稀有度**，不是战力
  - 档位压平到 40 / 80 / 140（1 : 2 : 3.5）—— 重注不再像陷阱
  - 等级乘区 = 合成的真实成本：Lv2 ×3、Lv3 ×9。买和合是同一套价格
  - 词条按比例 ×1.45，不用固定值（固定 +80 会让小注词条卖到 3 倍卡价）
- **卡面（734:1024，TCG 标准竖版）**：卡图**铺满整张卡**，圆角烘进卡图本身，文字压在卡图上
  - 左上角罗马数字等级 / 右上角档位 / 中下偏左卡名 / 换行效果描述 / 最下面「词条 · 名字 + 一行效果」
  - 名字 / 描述 / 词条三块给固定高度（58 / 54），一整排手牌的名字排在同一条水平线上
  - 文字带黑影、下半有渐变压暗，所以卡图换成任何画面字都还压得住
  - `make_card(card, on_click, on_hover, scale)` —— **手牌 / 卡店 / 战利品 / 卡组页全用这一个**，只改 scale
- **卡分三档**：小注 / 中注 / 重注 —— 分级不是"好卡/废卡"，是**下注的大小**
  - 小注：无副作用、上限低，负责铺路（每流派 4 张）
  - 中注：标准强度（每流派 3 张）
  - 重注：上限高但带明确代价——爆率、本金、保险（每流派 2 张）
- **4 套起始牌组**，开局三选一
- **15 个敌人**（tier1 ×4 / tier2 ×5 / tier3 ×6），随阶段无限加强
  - 档位决定出场位置：tier1 → 第 1–2 场、tier2 → 第 3–5 场、tier3 → 第 6 场
  - **每个档位池子必须 ≥ 3**，否则一个阶段内会重复出场
  - 机制型：盗筹码 / 保险减半 / 多打一张 / 会爆 / 镜像（抄玩家牌组）/ 腐蚀（每回合降等级）
- **20 个海克斯**，每阶段开头三选一，一局最多 3 个
- **搜打撤循环**：无尽阶段 + 撤离点（离场 / 继续）+ 银行存款（仅内存，新手 500）
- **卡组编辑 + 卡店**：都能用了
- **图鉴**：查卡牌、海克斯、**词条**、敌人、**名词解释**（5 个页签）
  - 卡牌页：每张卡只出现一次，显示 **Lv1 卡面**；点开看放大卡面
  - 放大视图右上角切 I / II / III，下方小字灰显另外两级（保留升级对比）
  - 描述里的**数值和术语高亮**，且**每级颜色不同**：Lv1 青绿 / Lv2 金 / Lv3 暖橙红
  - 卡面左上的罗马数字也用同一套颜色 ——「颜色 = 等级」在全游戏统一
- **爆牌反馈**：红闪 + 震屏 + 大字「爆了」，暂停约 1 秒再结算
- **手感层**（`juice.gd`，纯表现、不碰规则）：
  - 出牌：卡片从手牌飞上牌桌，手牌张数变化时淡入落位
  - 倍率：数字滚动上升、飘 `+X`、**颜色随倍率变热**（金 → 橙 → 烫红）
  - 伤害：飘 `-N`、血条**延迟 0.14 秒**再追上来
  - 收手：`倍率 ×7.0` 变形成 `20` 砸向庄家（0.68 秒，期间锁输入）
  - 同一帧爆发的多个飘字按 110ms 依次出场，不会叠在一起
- **悬停预览**：鼠标停在**自己的手牌**上，底部数值直接显示「打之前的数 → 打之后的数」（筹码 / 保险 / 本金 / 倍率 / 收手伤害），变化的那一项会一直闪到你移开
  - 由 `_process` 每帧轮询驱动，**不接 `mouse_entered` / `mouse_exited`**：那两个信号的到达顺序不可靠，上一张卡的 `mouse_exited` 迟到会把下一张刚亮起来的预览清掉
- **悬停查看**：鼠标停在对手手牌上，显示详细描述
- 主页 → 游戏 / 卡组 / 卡店 / 图鉴 → 主页，场景互跳

---

## 文件结构

```
godot-m0/
├── project.godot
├── menu.tscn / codex.tscn / main.tscn / deck.tscn / shop.tscn / fuse.tscn
├── scripts/
│   ├── game_data.gd        # ★ 卡牌、海克斯、起始牌组、敌人、阶段与无尽成长
│   ├── gambler.gd          # ★ 一个赌徒 + 押注涨幅/爆率表
│   ├── combat.gd           # ★ 牌桌流程 + 兑现系数
│   ├── ui_theme.gd         # ★ 配色 / 主题 / 背景（所有场景共用）
│   ├── card_view.gd        # ★ 卡牌 / 小牌 / 海克斯 控件 + 自定义 tooltip
│   ├── overlays.gd         # ★ 遮罩层：牌组选择 / 海克斯 / 撤离点 / 破产 / 结算
│   ├── juice.gd            # ★ 手感层：飞卡 / 飘字 / 血条追赶 / 收手结算演出
│   ├── profile.gd          # ★ 局外数据（银行），现在只是 static var
│   ├── menu.gd             # 主页
│   ├── codex.gd            # 图鉴
│   ├── collection_screen.gd # 卡组编辑器
│   ├── shop_screen.gd      # 卡店
│   ├── fuse_screen.gd      # 合成（3 同名同级 → 1 高一级）
│   └── main.gd             # 游戏本体：状态 + 流程 + 战斗 HUD
├── tests/
│   ├── test_combat.gd
│   ├── test_archetypes.gd
│   ├── test_augments.gd
│   ├── test_stage.gd       # 阶段结构 / 掉落 / 撤离点 / 无尽成长
│   ├── test_stage_odds.gd  # 阶段通关率估算
│   ├── test_cards.gd       # 卡实例模型（等级 / 词条）
│   ├── test_juice.gd       # 手感层：界面显示的伤害必须等于真实伤害
│   ├── test_preview.gd     # 悬停预览：每一张手牌都要有，且不会被误清
│   ├── test_extract_flow.gd # 撤离点「继续」之后必须真的开下一场
│   ├── test_fusion.gd      # 合成规则
│   ├── test_card_levels.gd # 卡牌三级数值与文案
│   └── test_enemy_strength.gd # 敌人强度回归
├── docs/                   # 设计文档（比代码更难重建的那一部分）
│   ├── 赌场搜打撤_v1.md
│   ├── 赌博流派设计_v1.md
│   ├── 肉鸽卡牌设计文档_v1.md
│   └── 界面美化指南.md
└── README.md
```

---

## 要改的地方

**卡牌 / 海克斯 / 起始牌组 / 敌人** → `scripts/game_data.gd`

**卡的分级** → `scripts/game_data.gd` 顶部：

```gdscript
const TIER_NAMES := ["小注", "中注", "重注"]
```

每张卡用 `"tier": 0/1/2` 标档位。加新卡时只要写进 `CARDS`，
在图鉴里会自动按 小注 → 中注 → 重注 排序。

**每张卡有两个文案字段**：

- `desc` —— 卡面用，**≤ 30 字**，只写"这张卡干什么"，把数值换成玩家听得懂的收益
- `detail` —— 图鉴用，可以写算式、举例、和什么卡配合

> 写 `desc` 的规矩：不写 `+=` / `×` 这类符号，不解释术语，
> 把"每 1 点保险 +0.006 兑现"改写成"每 10 点保险，伤害 +15%"。

**押注涨幅和爆率** → `scripts/gambler.gd` 顶部：

```gdscript
const BET_GAIN := [1, 3, 6]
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

## 十三个测试

```bash
godot --headless --path . --script res://tests/test_combat.gd
godot --headless --path . --script res://tests/test_archetypes.gd
godot --headless --path . --script res://tests/test_augments.gd
godot --headless --path . --script res://tests/test_stage.gd      # 阶段 / 掉落 / 无尽成长
godot --headless --path . --script res://tests/test_stage_odds.gd # 通关率估算（慢）
godot --headless --path . --script res://tests/test_cards.gd      # 卡实例 / 等级 / 词条
godot --headless --path . --script res://tests/test_juice.gd      # 界面数字 vs 战斗层
godot --headless --path . --script res://tests/test_preview.gd    # 每一张手牌都能预览
godot --headless --path . --script res://tests/test_extract_flow.gd # 撤离点「继续」真的能开下一场
godot --headless --path . --script res://tests/test_card_layout.gd  # 卡面文案不超行、比例 734:1024
godot --headless --path . --script res://tests/test_fusion.gd      # 合成：3 同名同级→1 高一级、无词条
godot --headless --path . --script res://tests/test_card_levels.gd  # 等级数值：代价不随等级变大
godot --headless --path . --script res://tests/test_enemy_strength.gd # 敌人每回合伤害锁在区间里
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
godot --path . res://shop.tscn     -- shot        # 卡店
godot --path . res://fuse.tscn     -- shotfuse    # 合成列表
godot --path . res://fuse.tscn     -- shotconfirm # 词条会被吃掉时的确认
godot --path . res://main.tscn     -- shot          # 起始牌组选择
godot --path . res://main.tscn     -- shotaug       # 海克斯三选一
godot --path . res://main.tscn     -- shotbattle    # 战斗界面
godot --path . res://main.tscn     -- shotextract   # 撤离点
godot --path . res://main.tscn     -- shotcontinue  # 撤离点按「继续」之后（应该是战斗）
godot --path . res://main.tscn     -- shotover      # 破产结算
godot --path . res://main.tscn     -- shotinst      # 带等级/词条的卡面
godot --path . res://main.tscn     -- shotloot      # 战利品三选一
godot --path . res://main.tscn     -- shotpreview   # 悬停预览
godot --path . res://main.tscn     -- shotplay      # 出牌飞行（半路）
godot --path . res://main.tscn     -- shotcash      # 收手结算（倍率→伤害）
godot --path . res://main.tscn     -- shotdmg       # 伤害飘字 + 血条追赶
```

> `shotplay` / `shotcash` / `shotdmg` 抓的是动画中间帧，会先等 0.4 秒让界面渲染出来。
> 它们还会**关掉爆牌**（`can_bust = false`），否则押 3 有三成概率抓到爆掉的那一次。

---

## 数值现状（贪心 AI，每张押 3，25 次）

| 敌人 | 胜率 |
|---|---|
| 庄家·小鬼 | 96% |
| 老千 | 92% |
| 收税人 | 64% |
| 抽水机 | 52% |
| 疯子 | 48% |
| 荷官 | 52% |

Tier 1 是入门（90%+），Tier 2 中等（50–65%），Tier 3 硬（约 50%）。
注意这是不会攒筹码、不会算账的 AI，25 次样本噪声也有 ±10%。

---

## 玩完请回答

1. **六个对手打起来，你能感觉到"性格"吗？** 哪个最明显？
2. **回到主页 / 重新开始，够不够顺手？**
3. **图鉴里 20 张卡，有没有你一次都没用过的？**

第 3 题能告诉我哪些卡是废的。
