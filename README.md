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
银行（局外，无痕存档：user://profile.json，新玩家 500）
  │  选桌：新手场 免费 / 普通场 100 / 困难场 233（本金始终 100）
  ▼
阶段 1:  普通 · 普通 · 小Boss ·◆撤离点①  普通 · 普通 · 大Boss ·◆撤离点②
													   │
			 ┌─────────────────────────────────────────┘
			 ├─ 收手离场：本局金币全部进银行，回主页
			 └─ 继续：进入下一阶段（庄家加厚、钱更多），阶段开头给一个海克斯
```

### 三张桌子（难度档位）

| | 新手场 | 普通场 | 困难场 |
|---|---|---|---|
| 入场费 | 免费 | 100 | 233 |
| 本金（血量） | 100 | 100 | 100 |
| 输了 | **只丢战利品，牌组还在** | 牌组一起没 | 牌组一起没 |
| 6 场组成 | 3 小 / 3 中 / 0 大 | 2 小 / 3 中 / 1 大 | 1 小 / 3 中 / **2 大** |
| 敌人本金 | ×0.6 | ×1.0 | ×1.15 |
| 金币掉落 | ×0.2 | ×1.0 | **×4.0** |
| 战利品 | **永远裸 Lv1** | Lv2 35% · 词条 30% | Lv2 60% · 词条 60% |
| 海克斯 | 2 个 | 3 个 | 4 个 |
| 起手牌组 撤离点① / ② | 94% / 82% | 74% / 36% | 50% / 13% |

- **入场费是成本，不是血量**：三档本金都是 100。否则「困难入场费更贵」就等于「困难开局血更厚」。
- **银行不够也照样能进**（扣到 0，欠的不追），所以永远能再开一局。
- **困难场的金币 ×4 不是装饰**：从上到下的通过率掉 2.8 倍，掉落只涨 15% 的话
  期望收益只有普通的 42%。×4 之后它才对「一套真牌组」成立（通过率 40% 时 +25 金／局），
  对起手牌组仍然是 −116。
- **新手场是唯一不丢牌组的场子**，所以它的产出必须几乎是零：免费 + 安全 + 高收益 = 零风险提款机。
  它掉的是裸 Lv1（连大 Boss 的词条保底也不给），等效于「白送一张 40 金的卡」。
- **阶段无上限**。每深入一阶，庄家本金 ×(1 + 0.28 × 阶段数)，每 3 阶段再 +1 筹码。
  阶段 30 的敌人总本金约是阶段 1 的 8.9 倍。
- **海克斯只在"新阶段开始"时给**，数量按档位（2 / 3 / 4）。拿满之后成长就到头了 —— 庄家没有。
- **破产**：本金、本局金币、本局战利品全部消失；**新手场例外**，牌组还在。
  普通 / 困难场丢掉的牌组**进当铺**（不是删除），下一局之后可以按身价 60% 赎回。
- **血量恒定 100**：每场战斗回满，赢钱不会让你更抗打。
- **掉落 = 敌人本金的百分比**：普通局 30% · 小 Boss 60% · 大 Boss **100%**（赢走他全部本金）。
  所以阶段越深，掉落自动越厚：阶段 1 打满约 150，阶段 5 约 330（2.2×），阶段 20 约 940（6.1×）。
- **战斗界面右上角实时显示「本局已获 +N ｜ 银行 N」**，庄家信息里还会写「赢下可获 +N 金币（他的本金 30%）」。

**每阶段从 15 个敌人里按 tier 随机抽**。每个 tier 的池子都有 ≥3 个，所以一阶段内不会重复出场。

> **存档是无痕的**：没有「保存」按钮、没有存档栏位。银行、收藏、卡组、当铺
> 任何一次变动都会立刻写进 `user://profile.json`；设置写进 `user://settings.cfg`。
> 关掉游戏再打开，接着上次继续。

---

## 十五个敌人

| Tier | 敌人 | 本金 | 每一手 |
|---|---|---|---|
| 1 | 新手庄家 | 40 | 什么都不做，来让你赢第一把 |
| 1 | 庄家·小鬼 | 50 | 标准牌组，稳定、保守、不出错 |
| 1 | 老千 | 58 | 你的**保险效果减半** |
| 1 | 铁算盘 | 46 | 全是压注，**身上没有保险护体** |
| 2 | 收税人 | 52 | 每两回合**抽你 1 个筹码** |
| 2 | 抽水机 | 50 | 每回合打 4 张牌（多你一张） |
| 2 | 双薪 | 46 | 每回合多打一张，纯粹比你快 |
| 2 | 霉运 | 44 | 每张**押 2**，而且真的**会爆** |
| 2 | 账房 | 50 | 保险堆满，**没有爆发就打不穿** |
| 3 | 疯子 | 52 | 押 2 + 会爆，输出最高 |
| 3 | 荷官 | 44 | 本金薄，但**兑现系数 0.9**、每张押 2 |
| 3 | 镜像·你 | 58 | **拿你这一局带的牌组打你**，连等级都一样 |
| 3 | 双簧 | 46 | 每回合打 **6 张牌** —— 是你的一倍 |
| 3 | 庄家·本尊 | 40 | 每张押 3，一手就是 **39 点**伤害 |
| 3 | 腐蚀者 | 75 | 每回合**把你等级最高的一张牌永久降一级**（这一局内） |

---

## 已实现的内容

- **36 张卡**，4 个流派（压 / 守 / 穷 / 快），每流派 9 张、**9 张全不同**
- **卡实例化**：每张卡是 `{id, lv, affix}`，同一张卡可以带不同的等级和词条
- **12 个词条**：条件型（孤张/共鸣/末手）、转化型（硬提/回本/折算）、连锁型（接力/铺路）、风险型（险注/赤贫/贱卖/变币）
- **战利品**：只有 Boss 掉卡，三选一，**撤离成功才进收藏**
  - 抽卡按**你这一局牌组的流派加权**（`LOOT_TAG_WEIGHT = 3`）：9 张「压」的牌组抽到「压」类卡从 25% → **53%**
  - **同名已满 3 张的卡照样在池子里**：3 张只是「卡组里最多放几张」，同名卡恰恰是合成素材
    （曾经错误地把它剔出池子，等于屏蔽玩家最想要的素材，还会把加权池里的主流派削薄）
  - **深潜质量阶梯**：阶段 2 起 Lv2 保底，阶段 4 起词条保底 + **Lv3 概率**（10% 起，每阶段 +5%，封顶 45%）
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
  - 名字 / 描述 / 词条三块给固定高度（58 / 54），一整排手牌的名字排在同一条水平线上
  - 文字带黑影、下半有渐变压暗，所以卡图换成任何画面字都还压得住
  - `make_card(card, on_click, on_hover, scale)` —— **手牌 / 卡店 / 战利品 / 卡组页全用这一个**，只改 scale
- **卡分三档**：小注 / 中注 / 重注 —— 分级不是"好卡/废卡"，是**下注的大小**
  - 小注：无副作用、上限低，负责铺路（每流派 4 张）
  - 中注：标准强度（每流派 3 张）
  - 重注：上限高但带明确代价——成功率、本金、保险（每流派 2 张）
- **4 套起始牌组**，开局三选一
- **15 个敌人**（tier1 ×4 / tier2 ×5 / tier3 ×6），随阶段无限加强
  - 档位决定出场位置：tier1 → 第 1–2 场、tier2 → 第 3–5 场、tier3 → 第 6 场
  - **每个档位池子必须 ≥ 3**，否则一个阶段内会重复出场
  - 机制型：盗筹码 / 保险减半 / 多打一张 / 会爆 / 镜像（抄玩家牌组）/ 腐蚀（每回合降等级）
- **25 个海克斯**，每个阶段开头三选一，一局 2 / 3 / 4 个（按档位）
  - 四种类型：规则（改牌桌）/ 牌组（换牌）/ 数值（改数）/ **收益（只管撤离和破产，不碰战斗）**
  - 收益类是新的一层：**返水**（撤离金币 +50%）、**加码**（每继续一次金币 ×1.25 复利）、
    **保单**（撤离失败不丢牌组）、**锻炉**（撤离时随机一张卡永久 +1 级）
  - **深口袋**：每进入一个新阶段，本场伤害 +10%（最多 +40%）—— 给「继续」一个理由
  - 海克斯池按档位过滤：「保单」在新手场是空槽（那里本来就不丢牌组），不进池
  - 加强过的三个：**金库**（多给「前 2 次押注成功率 +10%」，否则在筹码流牌组上是负收益）、
    **抽水机**（多给「第一张牌不花筹码」，因为瓶颈是筹码不是手牌）、
    **转行类**（产物沿用牌组平均等级 —— 以前会把 Lv3 牌组静默打回 Lv1）
- **搜打撤循环**：无尽阶段 + 撤离点（离场 / 继续）+ 银行存款（无痕存档，新手 500）
- **无痕存档**：银行 / 收藏 / 卡组 / 当铺 / 看过的提示，任何一次变动立刻落盘
  - 没有保存按钮、没有栏位；存 `user://profile.json`（设置单独存 `user://settings.cfg`）
  - 卡的 `uid` 一起存，所以「哪张卡在卡组里」不会丢
  - **局内右上角也有齿轮**：从局内进设置 = 放弃本局（会先弹确认），按撤离失败结算
- **卡组编辑 + 卡店**：都能用了
- **图鉴**：查卡牌、海克斯、**词条**、敌人、**名词解释**（5 个页签）
  - 卡牌页：每张卡只出现一次，显示 **Lv1 卡面**；点开看放大卡面
  - 放大视图右上角切 I / II / III，下方小字灰显另外两级（保留升级对比）
  - 描述里的**数值和术语高亮**，且**每级颜色不同**：Lv1 青绿 / Lv2 金 / Lv3 暖橙红
  - 卡面左上的罗马数字也用同一套颜色 ——「颜色 = 等级」在全游戏统一
- **押注行**：三档各是一张卡片，直接写「倍率 +N / 成功率 / 连打 N 张的概率」
  - 成功率按风险上色（90% 绿 / 80% 黄 / 65% 红）；底栏的箭头**只表示「打出这张牌之后」**
- **骰子判定**：每次押注都掷两个十面骰（十位 + 个位），`掷出值 ≤ 成功率` 就是成功
  - 骰子**不是演出**：UI 先掷出一个 0..1 的值写进 `forced_bet_roll`，战斗用这个值判定 —— 屏幕上的点数和结果是同一个数
  - 判定概率含卡牌修正（「加倍」会额外 -15% 成功率），所以骰子显示的目标值可能和押注卡片上的数字不同
  - **缓出计数**（`_dice_check()`）：先亮 `需要 ≤ N`，数字从 00 数到结果，`1 - pow(1-p, 2.6)` 前快后慢；越过成功线的那一帧由绿（`#7ED8A0`）转红（`#D2685A`）
  - 时间线 `0.10 淡入 + 1.20 计数 + 0.35 停留 + 0.15 淡出 = 1.8 秒`（吃「演出速度」系数：快 0.84 秒）
  - 滚动满 0.3 秒后，点击 / 空格 / 回车 = 直接落定（`_input` 里吃掉这一下，不会顺手打出牌）
  - 托盘 `z_index = Z_TOOLTIP`：手牌 slot 的 z 是 `0..n`，不给它压不住
  - 术语统一成**成功率**：卡面 / 词条 / 海克斯 / 名词解释里不再出现「爆率」
- **设置**（主页右上角的小齿轮；**局内右上角也有**）：目前唯一写进磁盘的设置项（`user://settings.cfg`）
  - 局内打开是**覆盖层**（`settings_panel.gd`），不切场景 —— 切了这场就没了
  - 面板上有「关闭」（回牌桌）和「返回主页」；在局内点后者才会弹确认框，确认后按**撤离失败**结算
  - 演出速度（慢 / 正常 / 快，系数 1.45 / 1.0 / 0.62）—— 只作用于**重复性**演出：骰子、飞卡、飘字、落位、爆牌暂停
  - 骰子动画（每次都掷 / 只押 2·3 / 不播）；爆牌暂停 0.2–1.5 秒
  - 悬停预览开关、成功率图标（✓/!/✗，色弱友好）
  - 战斗日志（全部 / 只显示关键：爆牌、撤离、破产、海克斯、腐蚀…）
  - 界面缩放（小 / 正常 / 大，系数 0.85 / 1.0 / 1.2）；窗口尺寸变化会自动重新套用
  - 全屏、默认难度档位（每次选桌也会自动记住）
  - 「设计基准」**不在面板上**：大屏自动换（见下），摆成三选一只是让玩家去猜「选错会不会糊」
  - **全屏的唯一正确入口是 `Settings.apply_display()`**：`window_set_mode` 会触发 `root.size_changed`，所以 resize 回调只接 `apply_scale()`（只改缩放）。接成 `apply_display` 就是「切模式 → resize → 再切模式」的自套死循环，现场表现是画面没了、进程还在跑、满屏 `Index p_screen = 0 is out of bounds`。`apply_display()` 本身也有重入锁，且模式没变就不调
  - 「重看新手提示」按钮
  - 一次性的节奏点（收手结算 / 撤离点 / 破产）**不吃速度设置** —— 加速就没意义了
- **分辨率自适应**：项目以 1280×720 为基准设计，`stretch/mode = canvas_items` + `aspect = expand`
  - 任意窗口尺寸都**等比铺满、不留黑边**：1920×1080 时整体 1.5 倍，1440×900（16:10）时多出来的高度直接给画面用，2560×1440 换 1080p 基准后是 1.33 倍
  - 截图统一先把鼠标挪到左上角，否则窗口正中的默认鼠标位置会压在中间那张手牌上，抓出来带悬停效果
  - 界面缩放只是在这之上叠一层个人偏好（`content_scale_factor`），不改设计基准
- **绘制层级**：`z_index` 会先按父链累加再全局比较，**同级先后顺序只在同 z 时才生效**
  - 手牌 slot 的 z 是 `0..n`（右边的压住左边的），抬起来那张是 100 —— 所以整屏覆盖层必须显式给 `Z_OVERLAY = 300`、卡片气泡给 `Z_TOOLTIP = 200`
  - 打开设置时先 `_set_hand_lift(-1)` 把牌收回去，否则鼠标停在牌上点齿轮会留下抬在半空的牌
- **爆牌反馈**：红闪 + 震屏 + 大字「爆了」，暂停时长可在设置里调（默认 0.75 秒）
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
- **悬停预览**：鼠标停在**自己的手牌**上，底部数值直接显示「打之前的数 → 打之后的数」（筹码 / 保险 / 本金 / 倍率 / 收手伤害），变化的那一项会一直闪到你移开
  - 由 `_process` 每帧轮询驱动，**不接 `mouse_entered` / `mouse_exited`**：那两个信号的到达顺序不可靠，上一张卡的 `mouse_exited` 迟到会把下一张刚亮起来的预览清掉
- **悬停查看**：鼠标停在对手手牌上，显示详细描述
- 主页 → 游戏 / 卡组 / 卡店 / 图鉴 → 主页，场景互跳

---

## 文件结构

```
godot-m0/
├── project.godot
├── menu.tscn / codex.tscn / main.tscn / deck.tscn / shop.tscn / fuse.tscn / pawn.tscn / settings.tscn
├── scripts/
│   ├── game_data.gd        # ★ 卡牌、海克斯、起始牌组、敌人、难度档位、阶段与奖励
│   ├── gambler.gd          # ★ 一个赌徒 + 押注涨幅/成功率表
│   ├── combat.gd           # ★ 牌桌流程 + 兑现系数
│   ├── ui_theme.gd         # ★ 配色 / 主题 / 背景（所有场景共用）
│   ├── card_view.gd        # ★ 卡牌 / 小牌 / 海克斯 控件 + 自定义 tooltip
│   ├── overlays.gd         # ★ 遮罩层：选档 / 牌组选择 / 海克斯 / 撤离点 / 破产 / 结算
│   ├── juice.gd            # ★ 手感层：飞卡 / 飘字 / 血条追赶 / 收手结算演出
│   ├── profile.gd          # ★ 局外数据（银行 / 收藏 / 卡组 / 当铺），现在只是 static var
│   ├── menu.gd             # 主页
│   ├── codex.gd            # 图鉴
│   ├── collection_screen.gd # 卡组编辑器（详情里带升星台）
│   ├── shop_screen.gd      # 卡店
│   ├── fuse_screen.gd      # 合成（3 同名同级 → 1 高一级）
│   ├── pawn_screen.gd      # 当铺（赎回破产丢掉的牌组）
│   ├── settings.gd         # ★ 设置：写进磁盘（user://settings.cfg）
│   ├── settings_panel.gd   # 设置界面本体（独立场景和局内覆盖层共用）
│   ├── settings_screen.gd  # 独立场景版（主页入口）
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
│   ├── test_modes.gd       # 三档难度：入场费/强度/收益递增
│   ├── test_rewards.gd     # 升星台 / 加权掉落 / 深潜阶梯 / 当铺
│   ├── test_scenes.gd      # 8 个场景全部加载 + 实例化（防「启动灰屏」）
│   ├── test_settings.gd    # 设置：默认值 / 落盘 / 读回 / 非法值兜底
│   ├── test_save.gd        # 无痕存档：写盘 → 清内存 → 读回，uid 不撞车
│   ├── test_invariants.gd  # 随机对局：数值不越界、每局都能结束
│   ├── test_content.gd     # 全内容冒烟：每张卡 / 词条 / 海克斯都真的打一次
│   ├── test_ui.gd          # 界面契约：卡片上的数字必须等于战斗层的数字
│   └── test_enemy_strength.gd # 敌人强度回归
├── docs/                   # 设计文档（比代码更难重建的那一部分）
│   ├── 下注-设计与系统说明书.pdf  # ★ 32 页图文说明书（卡牌全表 / 海克斯 / 敌人 / 平衡数据）
│   ├── 下注-设计与系统说明书.docx # 同一份的 docx 源
│   ├── content.json        # 游戏内容导出（说明书的数据源，由 tools/dump_content.gd 生成）
│   ├── img/                # 卡面阵列图（由 card_sheet.gd 渲染）
│   ├── 赌场搜打撤_v1.md
│   ├── 赌博流派设计_v1.md
│   ├── 肉鸽卡牌设计文档_v1.md
│   └── 界面美化指南.md
├── tools/                  # 文档生成流水线（不参与游戏运行）
│   ├── dump_content.gd     # Godot：把 GameData 导成 docs/content.json
│   └── build_doc.py        # Python：content.json + 截图 → docx（再转 pdf）
├── sheet.tscn / scripts/card_sheet.gd  # 渲染卡面阵列图用
└── README.md
```

### 重新生成说明书

文档里的卡名、数值、价格、敌人数值全部读自游戏代码，改完卡不会和文档脱节：

```
godot --headless --path godot-m0 --script res://tools/dump_content.gd
godot --path godot-m0 sheet.tscn -- tier1 tier1     # 卡面阵列图（tier1/2/3、affix、levels、archetype）
python tools/build_doc.py                          # → docs/下注-设计与系统说明书.docx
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

**押注涨幅和成功率** → `scripts/gambler.gd` 顶部：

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

## 二十一个测试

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
godot --headless --path . --script res://tests/test_modes.gd        # 三档：入场费/强度/收益递增，只有新手不丢牌组
godot --headless --path . --script res://tests/test_rewards.gd      # 升星台 / 加权掉落 / 深潜阶梯 / 当铺
godot --headless --path . --script res://tests/test_scenes.gd       # 8 个场景全部实例化一遍（防「灰屏启动」）
godot --headless --path . --script res://tests/test_settings.gd     # 设置落盘 / 读回 / 非法值兜底
godot --headless --path . --script res://tests/test_save.gd         # 无痕存档：写盘 → 清内存 → 读回
godot --headless --path . --script res://tests/test_invariants.gd   # 随机对局不变式（数值不越界 / 不卡死）
godot --headless --path . --script res://tests/test_content.gd      # 36 卡 ×3 级 ×12 词条 ×25 海克斯 全打一遍
godot --headless --path . --script res://tests/test_ui.gd           # 界面契约：卡片数字 = 战斗层数字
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
godot --path . res://main.tscn     -- shotaug       # 海克斯三选一
godot --path . res://main.tscn     -- shotbattle    # 战斗界面
godot --path . res://main.tscn     -- shotextract   # 撤离点
godot --path . res://main.tscn     -- shotcontinue  # 撤离点按「继续」之后（应该是战斗）
godot --path . res://main.tscn     -- shotover      # 破产结算
godot --path . res://main.tscn     -- shotinst      # 带等级/词条的卡面
godot --path . res://main.tscn     -- shotloot      # 战利品三选一
godot --path . res://main.tscn     -- shotdice      # 骰子判定（两个十面骰落定）
godot --path . res://main.tscn     -- shotsettings   # 局内设置覆盖层
godot --path . res://main.tscn     -- shotabandon   # 设置里点「返回主页」后的确认框
godot --path . res://main.tscn     -- shotpreview   # 悬停预览
godot --path . res://main.tscn     -- shothover     # 扇形手牌 + 悬停抽出一张
godot --path . res://main.tscn     -- shotmany      # 9 张手牌：扇形自动压紧
godot --path . res://main.tscn     -- shotplay      # 出牌飞行（半路）
godot --path . res://main.tscn     -- shotcash      # 收手结算（倍率→伤害）
godot --path . res://main.tscn     -- shotdmg       # 伤害飘字 + 血条追赶
```

> `shotplay` / `shotcash` / `shotdmg` 抓的是动画中间帧，会先等 0.4 秒让界面渲染出来。
> 它们还会**关掉爆牌**（`can_bust = false`），否则押 3 有三成概率抓到爆掉的那一次。

---

## 镭射卡面原型（3D，未进游戏）

`holo_proto.tscn` 是一张独立的 3D 卡：有厚度、银色侧边、鼠标驱动的倾斜。
卡面文字仍由 `CardView` 渲染后烘成纹理贴上去 —— 文字永远不进 shader。

```bash
godot --path godot-m0 holo_proto.tscn                            # 鼠标扫过看反光
godot --path godot-m0 holo_proto.tscn -- shotproto tilt=12 light=0.25,0.30
```

- `shaders/card_foil_3d.gdshader` —— `spatial` 版箔面：双层交叉光栅 + 光谱 + 四芒星。
  8 种效果各一个 uniform（`fx_smooth/brush/cylinder/cross/ice/glitter/water/cateye`），第 1 阶段只开 `fx_smooth`。
- `shaders/card_side_3d.gdshader` —— 卡缘银色。
- `scripts/holo_card3d.gd` —— SubViewport + 透视相机 + WorldEnvironment（3D 自己的 glow）。
  `hdr_2d=false` 下这是唯一能出真 HDR 高光的路径；战斗界面不用改。
- 战斗手牌照旧是 2D 的 `shaders/card_foil.gdshader`，`CardView.use_foil` 默认 `false`。

## 3D 牌桌（P2 试验，独立场景）

`godot-m0/battle3d.tscn` + `scripts/battle3d.gd`：**根节点就是 Node3D**，
桌面、庄家牌位、手牌全在一个 3D 场景里，HUD 用 `CanvasLayer` 叠在上面。
这是 P2 的结构验证 —— 之前把 3D 塞进 2D 的手牌容器里怎么都出不了图，
换成整屏 Node3D 之后一次就通了。

- 跑法：`godot --path godot-m0 battle3d.tscn`；截图 `-- shot3d`。
- 桌面：`PlaneMesh 30×30` + `Environment.fog`（`fog_density 0.05`）—— 靠雾把远处淡进背景，
  否则桌面远边会变成一条硬地平线。
- 卡：`BoxMesh`(厚 0.02) + 圆角正面 mesh（`_rounded_face_mesh()`，UV 与 `CardView` 对齐），
  卡面由 `CardView` 烘成 `ImageTexture` 贴上去（`square_corners = true`），不保留任何常驻视口。
- 手牌箔面参数与 P1 一致（无格纹、只柔光）；每帧把相机/光的位置推给 shader。
- 已接 `Combat`：`setup(PLAYER_STARTING_DECK, PLAYER_START_BANKROLL, OPPONENTS[0])`，手牌/庄家牌由
  `player.hand` / `dealer.hand` 生成，HUD 显示本金/筹码/倍率/庄家本金。
- 交互：悬停抬起 + 邻牌让位（`_index_at()` 投影命中），点击 = `play_card(i, bet)` 后整场刷新；
  收手按钮 = `end_player_turn()`。烘焙用 `_gen` 代号防止两次刷新交错。
- 验证：`-- shot3d`（静止）、`-- shot3d hover=1`（悬停）、`-- shot3d play=1`（出一张牌）。
- 押注 1/2/3 三档按钮（显示倍率涨幅与成功率，取自 `player.next_bust_chance`）；
  骰子托盘：UI 先掷点数写进 `forced_bet_roll`，再用 `1-pow(1-p,2.6)` 缓出；
  左侧战斗日志（接 `combat.message`，走 `Settings.log_allows`）。
- 出牌动画：被出的那张先 `remove_child` 摘出手牌（不摘会被 `_refresh` 一起释放），
  再飞向桌心、压平、缩小后消散。接触阴影是**挂在根节点**上的平面（卡绕 X 立着，
  挂成子节点阴影会跟着立起来）。
- 庄家牌位：正上方一块 2D 牌位（名字 + 本金条），3D 里的庄家牌推到 `z = -1.70`、
  缩到 0.70、绕 X 压到 -40° —— 读起来是"桌子对面"，不是"第二排手牌"。
- 桌面 60×60 + 雾（`fog_density 0.035`，雾色 = 背景色），远处自然淡进黑暗，
  不会有硬地平线。
- 还没做：出牌/收手的音效、P3 的九个界面。

## 3D 手牌（P1 试验，未接进战斗）

`godot-m0/hand3d.tscn` + `scripts/hand3d.gd`：**一个 3D 视口装全部手牌**，
不是每张卡一个小视口。卡是场景里的节点，卡面仍旧用 `CardView` 烘成 `ImageTexture`。

- 跑法：`godot --path godot-m0 hand3d.tscn`；截图 `-- shot3d`；指定悬停 `-- shot3d hover=2`。
- 结构：`Hand3D`（Control）→ SubViewportContainer → SubViewport → `Node3D`（相机/灯光/环境/卡）。
- 交互：`_index_at()` 把每张卡的世界坐标投影到屏幕做命中判定，悬停抬起 + 朝鼠标微转，
  `card_clicked(index)` / `card_hover(index)` 信号接出去。
- 手牌上的箔面**没有格纹**：`spacing1/spacing2 = 0.99`（频率趋近 0）、`grating2 = 0`、
  `star_intensity 0.18`、`glitter_density 0`、`intensity 0.30` —— 手掌尺寸下只留柔光和边缘反光，
  格纹留给图鉴大卡。
- 悬停时邻牌让位：第一圈往外让 `SPREAD 0.09`、第二圈一半，被指的抬起 + 放大 1.06。
- 间距自适应：按相机可见宽度算 `spacing = clamp((vis_w*0.86 - CARD_W)/(n-1), 0.14, 0.34)`，
  七张牌也不会跑出视口。
- 开关在**设置 → 画面 → 手牌样式（2D / 3D）**，存进 `settings.cfg`，下一场战斗生效；
  命令行 `-- hand3d` 只是强制打开的快捷方式。3D 分支下
  `_refresh_hand` 只把手牌交给 `Hand3D`，`_preview_hit` 返回 -1（改由 `card_hover` 信号驱动预览），
  `_spawn_play_fx` 直接返回（没有 2D 卡可飞）。
## 镭射卡面（3D，已进图鉴详情）

图鉴点开一张卡时，左边那张大卡是**真 3D** 的：有厚度、有银色卡缘、鼠标扫过会倾斜，
箔面跟着光源走。手牌与列表里的卡仍然是 2D 烘贴图（一屏十几张，没必要每张挂一个 3D 视口）。

- 入口：`godot-m0/holo_card.tscn`（`scripts/holo_card3d.gd`）。**必须用场景实例化**，
  `HoloCard3D.new()` 也能用，但同一时刻只能存在一个（见下）。
- 单独看原型卡：双击 `看原型卡.bat`，或 `godot --path godot-m0 holo_proto.tscn`；
  截图 `holo_proto.tscn -- shotproto [tilt=N] [light=x,y] [back]`。
- 三张 shader：`card_foil_3d.gdshader`（箔面）、`card_side_3d.gdshader`（卡缘）、
  `card_back_3d.gdshader`（卡背）。
- 已知限制：同一父节点下**不能同时**放多个 3D 卡。`ViewportTexture` 按节点路径解析，
  两个实例会指到同一个 `SubViewport`（表现：三张卡显示成同一张）。
  所以战利品三选一仍是 2D（`overlays.gd` 的 `loot_3d = false`）。
- 相机 z = 2.2：fov 26° 时这个距离正好让卡高 1.0 填满视口，改 fov 记得同步改它。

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
