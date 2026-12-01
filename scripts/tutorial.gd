extends RefCounted

# ============================================================
#  教学局剧本（6 幕）
#
#  这一层只做一件事：决定「现在这一步，玩家能按什么」。
#  战斗逻辑一行都不改 —— 押注、骰子、出牌、收手、庄家回合全是真跑，
#  教学只是在外面套一层「先按这个」。
#
#  为什么用真实对局而不是贴图说明书：玩家第一次点「开始游戏」的时候，
#  屏幕上就有 9 张牌、3 个押注档、1 个收手按钮，光靠文字讲不清楚它们的关系。
#  让他自己按一遍，5 分钟就会了。
#
#  动作名：
#    bet1     选「押 1」
#    card     打一张牌
#    cash     收手
# ============================================================

const STEP_COUNT := 6

const TITLES := [
	"① 押注",
	"② 出牌 —— 看骰子",
	"③ 倍率是乘出来的",
	"④ 收手",
	"⑤ 庄家回手",
	"⑥ 交给你了",
]

# 每一幕允许的动作。空数组 = 不限制。
const ALLOW := [
	["bet1"],
	["card"],
	["card"],
	["cash"],
	[],
	[],
]

# 这一步该点亮哪个控件：押注 / 手牌 / 收手按钮
const TARGET := [
	"bet",
	"card",
	"card",
	"cash",
	"",
	"",
]


static func allows(step: int, action: String) -> bool:
	if step < 0 or step >= ALLOW.size():
		return true
	var list: Array = ALLOW[step]
	if list.is_empty():
		return true
	return list.has(action)


static func title(step: int) -> String:
	if step < 0 or step >= TITLES.size():
		return ""
	return TITLES[step]


static func target(step: int) -> String:
	if step < 0 or step >= TARGET.size():
		return ""
	return TARGET[step]


# 台词里的数字全部来自当前战斗状态，保证说出来的和屏幕上的对得上。
# ctx: chance=这一注的爆率, mult=当前倍率, dmg=收手伤害, dealer_dmg=庄家这手伤害,
#      gain=这张牌给的倍率
static func line(step: int, ctx: Dictionary) -> String:
	var rate := int(round((1.0 - float(ctx.get("chance", 0.10))) * 100.0))
	var mult := float(ctx.get("mult", 1.0))
	match step:
		0:
			return "先押 1 个筹码 —— 倍率 +1，骰子有 %d%% 的机会过。押得越多倍率涨得越快，但成功线也越低：押 2 是 %d%%、押 3 是 %d%%。这一局锁在押 1，你先把流程走完。" % [
				rate,
				int(round((1.0 - float(ctx.get("chance2", 0.20))) * 100.0)),
				int(round((1.0 - float(ctx.get("chance3", 0.35))) * 100.0)),
			]
		1:
			return "点手牌里的「压注」：它给 +%d 倍率，没有任何代价 —— 但每次出牌都要掷一次骰子，三张就是三次独立判定。爆在任何一次，这一回合当场结束，桌上的东西一分也拿不到。\n（教学的前两手我按住了骰子，一定过。）" % int(ctx.get("gain", 1))
		2:
			return "现在倍率 ×%d。再打一张「加倍」：它把这一次押注的增益翻倍 —— 押 1 本来给 +%d，加倍就是 +%d，倍率直接到 ×%d。\n还有一件更要紧的事：伤害里倍率是平方的。×%d 是 %d 倍底子，×%d 就是 %d 倍 —— 倍率每涨一点，收手时都按平方放大。" % [
				int(round(mult)), int(ctx.get("gain", 1)), int(ctx.get("double_gain", 2)),
				int(round(mult)) + int(ctx.get("double_gain", 2)),
				int(round(mult)), int(round(mult)) * int(round(mult)),
				int(round(mult)) + int(ctx.get("double_gain", 2)),
				(int(round(mult)) + int(ctx.get("double_gain", 2))) * (int(round(mult)) + int(ctx.get("double_gain", 2))),
			]
		3:
			return "该收手了。收手会把倍率换成伤害：（兑现系数 + 加成）× 倍率²。你现在 ×%d，只能打 %d 点 —— 因为你的兑现系数只有 0.4。倍率不堆大，伤害永远起不来。" % [
				int(round(mult)), int(ctx.get("dmg", 0))]
		4:
			return "庄家还了你 %d 点。同一副牌，他的兑现系数是 0.8，你只有 0.4 —— 同样一个倍率，他打你一倍痛。所以你不能稳着打，只能靠更大的倍率一次性打穿他。" % int(ctx.get("dealer_dmg", 0))
		_:
			return "接下来按你自己的打。打到庄家本金归零这一场就赢 —— 赢了就能去撤离点，拿钱走人，或者继续往深里打。"

# ------------------------------------------------------------
#  第二课：筹码 / 保险 / 天赋与合成
# ------------------------------------------------------------
#  第一课讲「倍率怎么来的」，第二课讲「一回合能打几张」和「血怎么扛」。
#  前两幕各要一次真实操作（打护盘），第三幕是纯讲解 —— 天赋和合成
#  在这一局里本来就不会触发，硬塞进去只会让新手以为马上要用到。
const L2_COUNT := 3

const L2_TITLES := [
	"① 筹码",
	"② 保险",
	"③ 天赋与合成",
]

# 前两幕只放「打牌」；第三幕没有操作，靠横幅上的「明白了」结束。
const L2_ALLOW := [
	["card"],
	["card"],
	[],
]

const L2_TARGET := [
	"card",
	"card",
	"",
]


static func l2_count() -> int:
	return L2_COUNT


static func l2_allows(step: int, action: String) -> bool:
	if step < 0 or step >= L2_ALLOW.size():
		return true
	var list: Array = L2_ALLOW[step]
	if list.is_empty():
		return true
	return list.has(action)


static func l2_title(step: int) -> String:
	if step < 0 or step >= L2_TITLES.size():
		return ""
	return L2_TITLES[step]


static func l2_target(step: int) -> String:
	if step < 0 or step >= L2_TARGET.size():
		return ""
	return L2_TARGET[step]


static func l2_line(step: int, ctx: Dictionary) -> String:
	match step:
		0:
			return "你每回合有 %d 点筹码，打一张牌花 1 点，回合开始回满。\n所以「一回合能打几张」是筹码决定的，不是手牌决定的 —— 手上有 5 张、筹码只有 3 点，这一回合也只能打 3 张。\n点一张「护盘」：它不加倍率，但会给你 %d 点保险。" % [
				int(ctx.get("chips_max", 3)), int(ctx.get("ins", 0))]
		1:
			return "保险是「只挡伤害、不换钱」的护甲。庄家这一手要打你 %d 点，你身上有 %d 点保险 —— 先扣保险，扣完才动本金。\n保险每回合结束清零，攒不到下一回合。它是「这一回合的命」，不是存款 —— 所以护盘要压在你真挨打的那一回合。" % [
				int(ctx.get("dealer_dmg", 0)), int(ctx.get("ins", 0))]
		_:
			return "最后两样是长期的东西，这一局不会用到，但你迟早会撞上：\n\n天赋 —— 每深入一个阶段，系统让你三选一，选完立刻改牌组。有的把「压注」全换成「加倍」，有的直接把整副牌换成另一个流派。\n\n合成 —— 3 张同名同级合成 1 张高一级。9 张 Lv1 能换 1 张 Lv3。等级是实打实的乘区，不合成就永远打不出大数字。\n\n这两样都能在主页的「图鉴」里查。"


# ------------------------------------------------------------
#  第三课：押 2 —— 赌注的份量
# ------------------------------------------------------------
#  第一课讲「倍率怎么来的」，第二课讲「一回合能打几张」「血怎么扛」，
#  第三课讲「押得越大，换到的是什么、赔了什么」。押注锁在押 2：
#  台词里的「+3」「80%」都是按 2 档说的，中途换档就对不上账。
const L3_COUNT := 6

const L3_TITLES := [
	"① 押 2",
	"② 押 2 给的倍率",
	"③ 加倍，再拉一次杠杆",
	"④ 收手",
	"⑤ 庄家回手",
	"⑥ 赌注的份量",
]

# 第一幕只能押 2；押 1 / 押 3 都会被闸门挡住。
const L3_ALLOW := [
	["bet2"],
	["card"],
	["card"],
	["cash"],
	[],
	[],
]

const L3_TARGET := [
	"bet",
	"card",
	"card",
	"cash",
	"",
	"",
]


static func l3_count() -> int:
	return L3_COUNT


static func l3_allows(step: int, action: String) -> bool:
	if step < 0 or step >= L3_ALLOW.size():
		return true
	var list: Array = L3_ALLOW[step]
	if list.is_empty():
		return true
	return list.has(action)


static func l3_title(step: int) -> String:
	if step < 0 or step >= L3_TITLES.size():
		return ""
	return L3_TITLES[step]


static func l3_target(step: int) -> String:
	if step < 0 or step >= L3_TARGET.size():
		return ""
	return L3_TARGET[step]


# 和第一课同一套 ctx 字段：数字全部现算，说 80% 的时候骰子就是 80%。
static func l3_line(step: int, ctx: Dictionary) -> String:
	var rate1 := int(round((1.0 - float(ctx.get("chance", 0.10))) * 100.0))
	var rate2 := int(round((1.0 - float(ctx.get("chance2", 0.20))) * 100.0))
	var rate3 := int(round((1.0 - float(ctx.get("chance3", 0.35))) * 100.0))
	var gain1 := int(ctx.get("gain1", 1))
	var gain2 := int(ctx.get("gain2", 3))
	var gain3 := int(ctx.get("gain3", 6))
	var mult := int(round(float(ctx.get("mult", 1.0))))
	match step:
		0:
			return "这次押 2。骰子 %d%% 过，押 1 是 %d%% —— 少了 %d 个百分点，换来的是一张牌 +%d 倍率（押 1 只有 +%d）。倍率是乘出来的：起步高三倍，后面每一步都跟着高三倍。点「押 2」。" % [rate2, rate1, rate1 - rate2, gain2, gain1]
		1:
			return "倍率现在 ×%d。押 2 的「压注」给 +%d，押 1 只给 +%d —— 同样是打一张牌，2 档把这条曲线整个抬高。再打一张「加倍」。" % [mult, gain2, gain1]
		2:
			var dg := int(ctx.get("double_gain", gain2 * 2))
			var nxt := mult + dg
			return "「加倍」把这一次押注的增益翻一倍：+%d 变成 +%d，倍率到 ×%d。伤害按倍率的平方算 —— ×%d 是 %d 倍底子，×%d 是 %d 倍，一张「加倍」把底子放大了 %.1f 倍。" % [gain2, dg, nxt, mult, mult * mult, nxt, nxt * nxt, float(nxt * nxt) / float(maxi(1, mult * mult))]
		3:
			return "收手：×%d 能打 %d 点。代价也看得见 —— 押 2 每次出牌只有 %d%% 的机会过，连着打三张全过的概率只有 %d%%。倍率抬得越高，活下来的概率掉得越快：先问自己还活着吗，再问能打多少。" % [mult, int(ctx.get("dmg", 0)), rate2, int(round(pow(1.0 - float(ctx.get("chance2", 0.20)), 3.0) * 100.0))]
		4:
			return "庄家还了你 %d 点。押 3 是 %d%% 过、每张 +%d —— 押 1 是磨，押 2 是跑，押 3 是赌。三档没有对错，只有你受不受得了。" % [int(ctx.get("dealer_dmg", 0)), rate3, gain3]
		_:
			return "这一课就到这里。真正的大赌注在撤离点：打赢之后，带着钱走，还是再押一把、往深里打 —— 这个游戏赌的是「什么时候停」。"
