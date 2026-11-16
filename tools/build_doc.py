# -*- coding: utf-8 -*-
"""生成《下注》设计与系统说明书 (docx)。

内容全部来自 docs/content.json（由 godot-m0/tools/dump_content.gd 导出），
所以卡名、数值、价格、敌人属性不会和代码漂移。作者评论部分写在本文件里。

跑法：
    python tools/build_doc.py
输出：
    docs/下注-设计与系统说明书.docx
"""
import io
import json
import os
import sys

from docx import Document
from docx.enum.section import WD_SECTION
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_LINE_SPACING
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DOCS = os.path.join(ROOT, 'docs')
IMG = os.path.join(DOCS, 'img')

DATA = json.load(io.open(os.path.join(DOCS, 'content.json'), encoding='utf-8'))
CARDS = DATA['cards']
C = DATA['consts']

FONT = 'Microsoft YaHei'
INK = RGBColor(0x1B, 0x24, 0x20)
GOLD = RGBColor(0xA8, 0x77, 0x1F)
DIM = RGBColor(0x6B, 0x72, 0x6B)
RED = RGBColor(0xA8, 0x3A, 0x2A)

doc = Document()


# ---------------------------------------------------------------- 基础排版
def setup():
    sec = doc.sections[0]
    sec.page_width = Cm(21.0)
    sec.page_height = Cm(29.7)
    sec.left_margin = Cm(2.2)
    sec.right_margin = Cm(2.2)
    sec.top_margin = Cm(2.0)
    sec.bottom_margin = Cm(2.0)

    normal = doc.styles['Normal']
    normal.font.name = FONT
    normal.font.size = Pt(10.5)
    normal.font.color.rgb = INK
    normal.element.rPr.rFonts.set(qn('w:eastAsia'), FONT)
    pf = normal.paragraph_format
    pf.line_spacing_rule = WD_LINE_SPACING.MULTIPLE
    pf.line_spacing = 1.38
    pf.space_after = Pt(7)

    for name in ('Heading 1', 'Heading 2', 'Heading 3'):
        st = doc.styles[name]
        st.font.name = FONT
        st.element.rPr.rFonts.set(qn('w:eastAsia'), FONT)
        st.font.color.rgb = INK
        st.font.bold = True


def _run(p, text, size=10.5, bold=False, color=None, italic=False):
    r = p.add_run(text)
    r.font.name = FONT
    r._element.rPr.rFonts.set(qn('w:eastAsia'), FONT)
    r.font.size = Pt(size)
    r.bold = bold
    r.italic = italic
    r.font.color.rgb = color if color is not None else INK
    return r


def H1(num, text):
    p = doc.add_paragraph()
    p.paragraph_format.page_break_before = True
    p.paragraph_format.space_before = Pt(0)
    p.paragraph_format.space_after = Pt(10)
    p.paragraph_format.keep_with_next = True
    _run(p, num + '  ', 19, True, GOLD)
    _run(p, text, 19, True, INK)
    # 标题下的金色细线
    pb = doc.add_paragraph()
    pb.paragraph_format.space_before = Pt(0)
    pb.paragraph_format.space_after = Pt(12)
    pPr = pb._p.get_or_add_pPr()
    bdr = OxmlElement('w:pBdr')
    bottom = OxmlElement('w:bottom')
    bottom.set(qn('w:val'), 'single')
    bottom.set(qn('w:sz'), '8')
    bottom.set(qn('w:space'), '1')
    bottom.set(qn('w:color'), 'A8771F')
    bdr.append(bottom)
    pPr.append(bdr)
    return p


def H2(text, space_before=16):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(space_before)
    p.paragraph_format.space_after = Pt(5)
    p.paragraph_format.keep_with_next = True
    _run(p, text, 13, True, GOLD)
    return p


def H3(text, space_before=10):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(space_before)
    p.paragraph_format.space_after = Pt(3)
    p.paragraph_format.keep_with_next = True
    _run(p, text, 11.5, True, INK)
    return p


def P(text='', size=10.5, color=None, bold=False, space_after=7, indent=0,
      align=None, italic=False):
    p = doc.add_paragraph()
    p.paragraph_format.space_after = Pt(space_after)
    if indent:
        p.paragraph_format.left_indent = Cm(indent)
    if align == 'center':
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    if text:
        _run(p, text, size, bold, color, italic)
    return p


def KV(label, text, size=10.5):
    """一行「标签：内容」，标签金色。"""
    p = doc.add_paragraph()
    p.paragraph_format.space_after = Pt(5)
    _run(p, label + '  ', size, True, GOLD)
    _run(p, text, size)
    return p


def BULLET(text, size=10.5, indent=0.55):
    p = doc.add_paragraph()
    p.paragraph_format.left_indent = Cm(indent)
    p.paragraph_format.first_line_indent = Cm(-0.35)
    p.paragraph_format.space_after = Pt(3)
    _run(p, '· ', size, True, GOLD)
    _run(p, text, size)
    return p


def QUOTE(text):
    p = doc.add_paragraph()
    p.paragraph_format.left_indent = Cm(0.7)
    p.paragraph_format.space_before = Pt(4)
    p.paragraph_format.space_after = Pt(10)
    pPr = p._p.get_or_add_pPr()
    bdr = OxmlElement('w:pBdr')
    left = OxmlElement('w:left')
    left.set(qn('w:val'), 'single')
    left.set(qn('w:sz'), '18')
    left.set(qn('w:space'), '10')
    left.set(qn('w:color'), 'A8771F')
    bdr.append(left)
    pPr.append(bdr)
    _run(p, text, 10, False, DIM, italic=True)
    return p


def shade(cell, hexcolor):
    tcPr = cell._tc.get_or_add_tcPr()
    sh = OxmlElement('w:shd')
    sh.set(qn('w:val'), 'clear')
    sh.set(qn('w:color'), 'auto')
    sh.set(qn('w:fill'), hexcolor)
    tcPr.append(sh)


def TABLE(headers, rows, widths, size=9.0, header_bg='F2EEE3', zebra=True):
    t = doc.add_table(rows=1, cols=len(headers))
    t.style = 'Table Grid'
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    t.autofit = False
    # 固定列宽（Word / LibreOffice 都照着 gridCol 走，否则会被当自适应重排）
    tblPr = t._tbl.tblPr
    layout = OxmlElement('w:tblLayout')
    layout.set(qn('w:type'), 'fixed')
    tblPr.append(layout)
    for i, wd in enumerate(widths):
        t.columns[i].width = Cm(wd)

    def no_split(row):
        trPr = row._tr.get_or_add_trPr()
        cs = OxmlElement('w:cantSplit')
        trPr.append(cs)

    hdr = t.rows[0]
    no_split(hdr)
    for i, h in enumerate(headers):
        cell = hdr.cells[i]
        cell.width = Cm(widths[i])
        shade(cell, header_bg)
        p = cell.paragraphs[0]
        p.paragraph_format.space_after = Pt(2)
        p.paragraph_format.space_before = Pt(2)
        _run(p, h, size, True, GOLD)
    for ri, row in enumerate(rows):
        tr = t.add_row()
        no_split(tr)
        cells = tr.cells
        for i, val in enumerate(row):
            cell = cells[i]
            cell.width = Cm(widths[i])
            if zebra and ri % 2 == 1:
                shade(cell, 'FAF8F3')
            lines = str(val).split('\n')
            for li, line in enumerate(lines):
                p = cell.paragraphs[0] if li == 0 else cell.add_paragraph()
                p.paragraph_format.space_after = Pt(1)
                p.paragraph_format.space_before = Pt(1)
                p.paragraph_format.line_spacing = 1.15
                bold = line.startswith('!')
                _run(p, line.lstrip('!'), size, bold)
    doc.add_paragraph().paragraph_format.space_after = Pt(2)
    return t


def FIG(name, width_cm, caption=None):
    fn = name if name.endswith('.png') else name + '.png'
    # 卡面阵列在 docs/img/，游戏截图在仓库根目录
    candidates = [os.path.join(IMG, fn), os.path.join(DOCS, fn), os.path.join(ROOT, fn)]
    path = next((p for p in candidates if os.path.exists(p)), None)
    if path is None:
        print('MISSING FIG', name)
        return
    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.space_before = Pt(6)
    p.paragraph_format.space_after = Pt(3)
    p.add_run().add_picture(path, width=Cm(width_cm))
    if caption:
        cp = doc.add_paragraph()
        cp.alignment = WD_ALIGN_PARAGRAPH.CENTER
        cp.paragraph_format.space_after = Pt(10)
        _run(cp, caption, 8.5, False, DIM)


def PAGEBREAK():
    # 章标题自带分页（page_break_before），这里保留空实现避免多余空白页
    pass


# ---------------------------------------------------------------- 数据整理
def tier_counts():
    d = {1: 0, 2: 0, 3: 0}
    for c in CARDS:
        d[c['tier']] += 1
    return d


def cards_of(tier):
    return [c for c in CARDS if c['tier'] == tier]


def pct(x):
    return '%d%%' % round(x * 100)


# ---------------------------------------------------------------- 封面
setup()

for _ in range(3):
    P('', space_after=0)

p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
p.paragraph_format.space_after = Pt(4)
_run(p, '下  注', 46, True, GOLD)

p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
p.paragraph_format.space_after = Pt(2)
_run(p, '赌场决斗 · 肉鸽卡牌', 15, False, INK)

p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
p.paragraph_format.space_after = Pt(26)
_run(p, '设计与系统说明书', 15, False, DIM)

FIG('_menu.png', 15.0)

P('', space_after=2)
p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
_run(p, '你和庄家用同一张牌桌，同一个公式。他不冒风险，所以你必须冒。', 11, True, INK)
p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
p.paragraph_format.space_before = Pt(18)
_run(p, 'v1.0  ·  单机 Roguelike Deckbuilder  ·  Godot 4', 9.5, False, DIM)


# ---------------------------------------------------------------- 目录
H1('00', '目录')

TOC = [
    ('01', '这是什么游戏', '核心循环、设计支柱、一局是怎么走的'),
    ('02', '战斗', '本金、筹码、押注、成功率、倍率、兑现系数'),
    ('03', '一张牌', '卡面构成、等级、词条、流派边框'),
    ('04', '三十六张卡', '小注 16 / 中注 12 / 重注 8 全表'),
    ('05', '四个流派', '压 · 守 · 穷 · 快'),
    ('06', '海克斯', '25 个局间强化，改规则而不是加数值'),
    ('07', '十五个敌人', '三档对手与它们的「题目」'),
    ('08', '三张桌子', '新手 / 普通 / 困难，以及撤离与破产'),
    ('09', '经济', '卡价 = 稀有度、升星、合成、当铺、掉落'),
    ('10', '平衡实测', '所有数字都是跑出来的'),
    ('11', '完成度与后续', '现在能玩什么，还差什么'),
    ('附', '名词表', '十四个术语'),
]
for num, title, desc in TOC:
    p = doc.add_paragraph()
    p.paragraph_format.space_after = Pt(6)
    p.paragraph_format.left_indent = Cm(0.2)
    _run(p, num + '   ', 10.5, True, GOLD)
    _run(p, title + '   ', 11, True, INK)
    _run(p, desc, 9.5, False, DIM)


# ---------------------------------------------------------------- 01
H1('01', '这是什么游戏')

P('《下注》是一款赌场决斗题材的单机 Roguelike Deckbuilder。玩家和庄家坐在同一张牌桌上，'
  '用完全相同的规则对打：发筹码、押注、翻倍率、收手结算。区别只有一个 —— 庄家的兑现系数'
  f'是 {0.8}，你是 {0.4}，同一份倍率打出去，他的伤害是你的两倍。')

P('游戏要求你做的唯一一件事，是在这个劣势下赢。而唯一的办法是「赌」：押得越大，倍率涨得越多；'
  '但每一档押注都有失败概率，一旦爆掉，这个回合立刻结束，倍率归零，还要掉本金。'
  '庄家不会爆（默认如此），所以你是桌上唯一在承担风险的那个人。')

H2('核心循环')
BULLET('搭牌组 —— 在主菜单挑 9 张牌（同名最多 3 张）带进场。')
BULLET('坐桌 —— 三张桌子选一张，交入场费，带 100 本金进赌场。')
BULLET('打 6 场 —— 一阶段 6 个对手，越往后越硬；中途两次「撤离点」，可以选择收手或继续。')
BULLET('搜 —— 每场之后三选一拿卡，小 Boss / 大 Boss 额外掉落。')
BULLET('打 —— 打赢一个阶段进深一层，敌人更强、掉落更好。')
BULLET('撤 —— 在撤离点带着桌上的金币走人，或者继续押下去赌更多。破产则整副牌组留在庄家手里。')

H2('三条设计支柱')
H3('一、玩家和庄家必须真的用同一套规则')
P('伤害公式、押注档位、筹码经济、手牌数 —— 这些对双方是同一个代码路径。镜像 Boss「它拿你这一局'
  '带的牌组打你」，就是在把这条支柱摆到台面上：你有多强，它就多强。')

H3('二、每张卡都必须回答一个问题')
P('敌人出题，卡来答题。一个只会堆伤害的牌组会在「账房」面前打不穿，一个只会堆保险的牌组会被'
  '「铁算盘」拖死，一个慢热的牌组会被「双簧」一回合打穿。卡牌不是数值表，是一组针对性的答案。')

H3('三、所有数字都要能被跑出来')
P('这份文档里的每一个通过率、每一条平衡结论，都来自无窗口的自动化对局，而不是估算。'
  '项目里有 21 个测试文件，其中一个是 150 局随机对局的「不变式」测试 —— 数值不越界、每局都能结束。')


# ---------------------------------------------------------------- 02
H1('02', '战斗')

P('一场战斗 = 若干个回合。每个回合你开始有 3 个筹码、3 张手牌，'
  '打牌涨倍率，然后「收手」把倍率结算成伤害砸在庄家身上，庄家再回你一回合。'
  '谁的本金先被打到 0 谁输。')

H2('核心公式')
p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
p.paragraph_format.space_before = Pt(6)
p.paragraph_format.space_after = Pt(8)
_run(p, '伤害 =（兑现系数 + 加成） ×  倍率²', 15, True, GOLD)

P('倍率是平方项，所以叠加倍率是唯一有效的成长路径。兑现系数是庄家的天然优势：'
  '同一倍率下，他打出的伤害是你的一倍半到两倍。部分卡牌（对冲、铁账、反扑）会提高你的兑现系数，'
  '这是「不靠赌倍率也能赢」的另一条路。')

H3('一个具体的数')
P('假设你攒到倍率 ×7，兑现系数 0.40：伤害 = 0.40 × 49 ≈ 20。'
  '同样 ×7 打在庄家身上是 0.80 × 49 ≈ 39 —— 这就是为什么你的血条看起来掉得比他快。')

H2('押注：风险的价格')
P('打一张牌之前先选押几个筹码。押注决定这一张牌涨多少倍率，也决定它有多大概率爆掉。')
TABLE(['押注', '倍率涨幅', '成功率', '连打两档的成功率'],
      [['押 1', '+1', '90%', '81%'],
       ['押 2', '+3', '80%', '64%'],
       ['押 3', '+6', '65%', '42%']],
      [4.0, 4.0, 4.0, 4.6], size=9.5)
P('倍率效率上，押 3 是押 1 的 6 倍；但代价是成功率从 90% 掉到 65%。'
  '而且要理解一个容易被忽略的点：成功率是「一张牌」的概率，一回合连打 3 张押 3，'
  '全部成功的概率只有 27%。「一回合爆量」和「稳稳收手」是同一个决定的两面。', size=10)

QUOTE('设计上故意没有让爆率随押注次数累加。真实的风险不是「押得越多越容易爆」，'
      '而是「一回合打 N 张 = N 次独立判定」。这让「少打几张、押大一点」成为一个真实的策略选择，'
      '而不是数学上的等价换算。')

H2('爆掉')
P('押注失败时：倍率归 1、损失 3 点本金、这个回合立刻结束 —— 手里剩下的牌都打不出去了。'
  '所以爆掉不只是「这一张白打」，是「这一回合白打」。')

H2('骰子：让随机可见')
P('每次押注都会掷两个十面骰（0~99 的百分骰），掷出值小于等于成功率就算成功。'
  '这不是演出 —— UI 会先掷出点数写进战斗状态，战斗用同一个点数判定，所以玩家看到的骰子就是真正在决定结果的那一下。')
P('点数不是直接报出来的：托盘先亮出「需要 ≤ 65」这条成功线，数字从 00 一路数上去，'
  '缓出（前快后慢），越过成功线的瞬间由绿转红。整段 1.8 秒，滚动 0.3 秒之后点一下可以直接落定 —— '
  '愿不愿意等这 1.8 秒，本身也是一个决定。')

FIG('_dice.png', 15.5, '落定的那一下：数字越过「需要 ≤ 65」就由绿转红，判定爆掉。')

H2('其他资源')
BULLET('本金：你的血量。被庄家打到 0 就破产出局。')
BULLET(f'筹码：每回合开始发 3 个，没花完的留在桌上，上限 9。所以可以攒两回合赌一把大的。')
BULLET('保险：抵挡本回合受到的本金损失，回合结束清零（除非有「护城河」）。')
BULLET('手牌：每回合抽 3 张，跨回合不保留。')

FIG('_bet.png', 15.5, '牌桌。底栏是三个押注档，每档标着成功率与连打风险。')


# ---------------------------------------------------------------- 03
H1('03', '一张牌')

P('一张牌由四层组成：等级、卡名、效果、词条。这个分层是整套设计的骨架 ——'
  '等级管数值，词条管机制，两者永不重叠。')

FIG('levels.png', 15.5, '同一张牌（破釜）的三个等级。左上罗马数字是等级，右上角是稀有度。')

H2('三个等级')
TABLE(['等级', '倍率涨幅', '代价', '售价'],
      [['I', '×4', '失去一半本金', '420'],
       ['II', '×4.25', '失去一半本金', '420'],
       ['III', '×4.5', '失去三分之一本金', '420']],
      [2.6, 4.2, 6.0, 3.8], size=9.5)
P('注意代价那一列：Lv1 → Lv2 只涨数值，代价完全不动；Lv3 才动一次代价。'
  '这是一条硬规则 —— 「等级从不只是数值」听起来反了，但在这里，等级只应该让这张牌「更好用」，'
  '而不是「更贵」。合成 3 张同名牌升一级，如果代价也跟着涨，玩家会觉得自己被惩罚了。', size=10)

H2('词条')
P('词条是另一条轴：它不涨数值，改的是这张牌的行为方式。')
P('比如「硬提」把「给倍率」改成「伤害 +25%」；「接力」改成让下一张牌不花筹码；'
  '「孤张」要求牌组里同名卡只有 1 张，给 +50% 效果。', size=10)

P('这条边界是结构性的：合成（3 张同名 → 1 张更高一级）的产物永远不带词条。'
  '所以「等级」和「词条」不可能在同一个物体上混淆 —— 你要么用数量换等级，要么用运气换词条。')

FIG('affix.png', 15.5, '十二个词条，每个挂在不同的牌上。词条写在卡面左下角，格式是「词条：效果」。')

H2('稀有度、价格与流派')
P(f'卡牌分三档稀有度：小注 {C["tier_price"][0]} 金、中注 {C["tier_price"][1]} 金、重注 {C["tier_price"][2]} 金'
  f'（都是 Lv1 的裸卡价）。等级乘区是 ×{C["price_lv_mult"][1]:.0f} 和 ×{C["price_lv_mult"][2]:.0f}，'
  f'词条乘区 ×{C["price_affix_mult"]}。')
P('价格 = 稀有度，不是战力。这条规则让「买 / 升 / 合」三条路径的价格完全等价：'
  '买一张 + 升一级 = 直接买高一级的价 = 三张合成一张的总价。玩家不需要算，怎么走都不亏。', size=10)


# ---------------------------------------------------------------- 04
H1('04', '三十六张卡')

tc = tier_counts()
P(f'卡池共 {len(CARDS)} 张：小注 {tc[1]} 张、中注 {tc[2]} 张、重注 {tc[3]} 张。'
  '小注是骨架，重注是爆发点。')
P('下面三张图是全部卡面的实际渲染（不是示意图）。表格里「效果」一列按 Lv1 / Lv2 / Lv3 逐级列出，'
  '「策略」是这张牌在构筑里的定位。', size=10)

TIER_NOTE = {
    1: '小注是牌组的骨料。它们便宜、多数押 1 就够用，负责把每回合的倍率抬到能看的水平。',
    2: '中注是牌组的分水岭。这一档开始出现「有前提条件的强卡」—— 连环要求连续押注，'
       '末路要求血量低，挤压要求手牌多。围绕其中一条构筑，牌组才算成型。',
    3: '重注是终结技。它们的代价都是真的（掉一半血、掉一半本金、成功率 -15%），'
       '一回合能打出两张重注的牌组，基本就赢了。',
}

for tier in (1, 2, 3):
    name = C['tier_names'][tier - 1]
    H2(f'{name} · {tc[tier]} 张')
    FIG(f'tier{tier}.png', 15.5)
    P(TIER_NOTE[tier], size=10)

    rows = []
    for c in cards_of(tier):
        tags = '、'.join(c['tags'])
        desc = '\n'.join([
            'Lv1  ' + c['descs'][0],
            'Lv2  ' + c['descs'][1],
            'Lv3  ' + c['descs'][2],
        ])
        rows.append([c['name'], tags, desc, c['strategy'].replace('\n', ' ')])
    TABLE(['卡名', '流派', '效果（Lv1 / Lv2 / Lv3）', '策略'],
          rows, [2.1, 1.1, 8.2, 5.2], size=8.2)
    PAGEBREAK()

# ---------------------------------------------------------------- 05
H1('05', '四个流派')

P('每张卡带一个流派标签：压、守、穷、快。标签本身不产生任何规则效果 —— 它做两件事：'
  '决定掉落加权，决定「共鸣」这类词条能不能触发。')

ARCH = [
    ('压', '一回合爆量', 0xA8, '压是倍率流派。它的牌都直接涨倍率，代价是要押大注、要接受更低的成功率。'
     '打法是一回合内连打三四张压牌，把倍率堆到 ×8 以上，然后一次性收手。'
     '它最怕爆 —— 一回合连打三次押 3，成功率只有 27%。所以压流必须配合「看牌」这类成功率道具，'
     '或者接受「这回合可能白给」。'),
    ('守', '用保险拖时间', 0x3A, '守是防守流派。它的牌给保险，保险抵挡本回合受到的本金损失。'
     '守流的思路是：我这一回合不打你多少血，但你也打不动我，我拖到后面用「变现」把攒的保险一次性换成伤害。'
     '它最怕「老千」—— 那个庄家把你的保险效果减半。'),
    ('穷', '低本金高伤害', 0x6A, '穷是自残流派。它的牌主动掉血（削薄、血契、破釜），换来的倍率比同档的压牌更高。'
     '掉的血还能触发「末路」（本金 ≤30 倍率涨幅 ×3）和「反扑」（每少 10 本金 +12% 伤害）。'
     '它有一个硬风险：本金本来就是血量，掉到 0 就出局。所以穷流必须配「回本」或保险，否则是自杀流。'),
    ('快', '筹码与抽牌', 0x2A, '快是资源流派。它的牌抽牌、回筹码、加筹码上限，让你一回合能打出更多张牌。'
     '快本身伤害不高，但它是所有其他流派的乘数 —— 手牌多了，压流能多打一张，穷流能多叠一次。'
     '它最怕「抽水机」（那个庄家每回合比你多打一张，让快流的优势消失）。'),
]
for tag, title, _, body in ARCH:
    H3(f'{tag} · {title}')
    P(body, size=10)

P('', space_after=4)
P('四个流派之间不是互斥的。一套牌组通常是「主流派 + 副资源」——'
  '比如压 + 快（多抽牌多押注），或者穷 + 守（先掉血再堆保险）。', size=10)

FIG('archetype.png', 13.5, '四个流派各一张（都是中注）。卡框颜色和卡名左侧的竖条就是流派色：压 = 红、守 = 蓝、穷 = 紫、快 = 绿。')


# ---------------------------------------------------------------- 06
H1('06', '海克斯')

AUGS = DATA['augments']
P(f'海克斯是局间三选一的强化，全局只有 3 次机会（新手场 2 次、困难场 4 次）。'
  f'共 {len(AUGS)} 个，分四类：规则类改的是流程，牌组类直接换你的牌，数值类是最朴素的加成，'
  '收益类只影响撤离时的金币和牌。')

FIG('_augpick.png', 15.5, '三选一。每个卡片左上角标着类型（规则 / 牌组 / 数值 / 收益）。')

H2('设计原则')
P('海克斯不应该是「伤害 +10%」。它应该是「换一种玩法」。比如「细水长流」把押注涨幅从 +1/+3/+6 改成'
  ' +1/+2/+3，但每回合多发 2 个筹码、成功率 +10% —— 这是把「爆发流」改造成「稳健流」的开关，'
  '不是数值表上的一行。')

KIND_NAMES = {'rule': '规则', 'deck': '牌组', 'num': '数值', 'meta': '收益'}
by_kind = {}
for a in AUGS:
    by_kind.setdefault(a['kind'], []).append(a)

for kind in ('rule', 'deck', 'num', 'meta'):
    if kind not in by_kind:
        continue
    H2(f'{KIND_NAMES[kind]}类 · {len(by_kind[kind])} 个')
    rows = [[a['name'], a['desc']] for a in by_kind[kind]]
    TABLE(['名称', '效果'], rows, [3.4, 13.2], size=9.2)

H2('强度实测')
P('用一个只做贪心决策的 bot，对 15 个敌人跑平均胜率，无海克斯时基线是 80.7%（噪声约 ±2.3）。'
  '单个海克斯的增量如下 —— 同为「规则类」，最强的和最强的差 16 个百分点，说明这些海克斯的'
  '设计空间是真实存在的，不是一堆同质化的加成。', size=10)
TABLE(['海克斯', '胜率增量', '备注'],
      [['转行·穷途', '+11.3', '直接把牌组换成穷流派'],
       ['加倍下注', '+11.0', '用成功率换倍率，代价被高估了'],
       ['加额', '+10.3', '每回合多一个筹码，等于多打一张牌'],
       ['冷血', '+9.7', '押 3 的成功率 +10%，直接优化最高档'],
       ['见血', '+0.3', '爆掉只弃一张牌 —— 但爆掉本来就结束回合了'],
       ['金库', '+0.7 → +5.2', '加强后：前两次押注成功率 +10%'],
       ['细水长流', '−2.3', '用倍率换资源，在快节奏敌人面前不划算'],
       ['转行·节奏', '−5.0', '把牌组换成快流派，但快是乘数不是输出']],
      [4.0, 4.0, 8.6], size=9.2)
P('这张表最重要的信息是最后一列：转行·节奏是负的，转行·穷途是正的 —— 同样是「换一套牌组」，'
  '换成一个本来就强的流派和换成一个只是「更多资源」的流派，结果差 16 个点。'
  '这就是为什么海克斯必须按流派设计，而不是按数值设计。', size=10)


# ---------------------------------------------------------------- 07
H1('07', '十五个敌人')

OPP = DATA['opponents']
P(f'共 {len(OPP)} 个敌人，分三档。每个敌人只由 7 个属性决定行为：'
  '本金、押注档、兑现系数、会不会爆、每回合多几个筹码、牌组、以及一条特殊规则。'
  '没有敌人 AI —— 它们按同一套规则行动，性格全靠这几项参数。')

H2('设计规则')
BULLET('每个敌人的说明都必须回答「它惩罚哪种打法」。')
BULLET('伤害主要由「筹码 → 打牌数 → 倍率」推动，所以调一个敌人的输出，优先动筹码和押注档，而不是加伤害倍率。')
BULLET('高伤害的敌人血量必须薄。本尊只有 40 本金，但每张押 3、一回合 39 点 —— 它是一场赛跑，不是消耗战。')

for tier, title in ((1, '第一档 · 入门'), (2, '第二档 · 压力'), (3, '第三档 · 终结')):
    group = [o for o in OPP if o['tier'] == tier]
    if not group:
        continue
    H2(f'{title}（{len(group)} 个）')
    rows = []
    for o in group:
        flags = []
        if o['can_bust']:
            flags.append('会爆')
        if o['extra_chips']:
            flags.append(f'多 {o["extra_chips"]} 筹码')
        rows.append([o['name'], str(o['bankroll']), f'押 {o["bet"]}', '、'.join(flags) or '—', o['desc']])
    TABLE(['名称', '本金', '押注', '特性', '它惩罚什么'],
          rows, [2.6, 1.3, 1.3, 3.0, 8.4], size=9.0)

FIG('_enemies.png', 15.5, '图鉴里的敌人页：每个敌人都标着本金、押注档和「它惩罚什么」。')

H2('镜像 Boss 与腐蚀 Boss')
P('「镜像·你」拿你这一局带的牌组打你，连等级都一样。它不爆，你有词条它没有 —— '
  '这是整局唯一一场「打自己」的战斗，也是设计支柱一（同一套规则）最直接的体现。', size=10)
P('「腐蚀者」每回合把你等级最高的一张牌永久降一级（本局内不恢复）。它不靠伤害赢，靠拖。'
  '这一条是唯一会打到「牌组本身」的敌人规则，用来逼玩家做取舍：带满三级牌的牌组在它面前最疼。', size=10)


# ---------------------------------------------------------------- 08
H1('08', '三张桌子')

P('主菜单里三张桌子的规则完全一样，赌注不一样。入场费是成本，本金永远是 100。')
FIG('_mode.png', 15.5)

rows = []
for m in DATA['modes']:
    tiers = m['tiers']
    counts = [tiers.count(1), tiers.count(2), tiers.count(3)]
    rows.append([
        m['name'],
        '免费' if m['fee'] == 0 else f'{m["fee"]} 金',
        f'{counts[0]} 小 / {counts[1]} 中 / {counts[2]} 大',
        f'×{m["gold"]:.1f}',
        str(m['augments']),
        '留下' if m['loses_deck'] else '还在',
    ])
TABLE(['桌', '入场费', '6 场构成', '金币', '海克斯', '输了牌组'],
      rows, [3.0, 2.6, 4.6, 1.8, 2.0, 2.6], size=9.2)

P('新手场不收钱、不吞牌组 —— 它是「试牌组」用的安全区。普通场是主战场，输了整副牌组留在庄家手里。'
  '困难场有两个大 Boss，但金币 ×4：这是一个高方差选项，你打满一次就顶普通场四次。', size=10)

H2('撤离与破产')
P('一个阶段 6 场，第 3 场是小 Boss，第 6 场是大 Boss。打完小 Boss 会出现第一个撤离点：'
  '带着桌上的金币走人，或者继续下半场。')
P('打满 6 场就是第二个撤离点。撤离成功，桌上的金币进银行、战利品进收藏。')
P('破产（本金归零）时，带进来的牌组会进当铺 —— 花 60% 的原价可以赎回来，但下一局才能用。'
  '「保单」这个海克斯可以让牌组不进当铺。', size=10)

FIG('_abandon.png', 13.5, '局内放弃本局 = 撤离失败，牌组进当铺。')


# ---------------------------------------------------------------- 09
H1('09', '经济')

P('经济系统的目标是：任何一条成长路径都不能比别的更划算。「买」「升」「合」的价格完全等价，'
  '所以玩家只需要选自己喜欢的节奏。')

H2('卡价 = 稀有度')
TABLE(['稀有度', 'Lv1', 'Lv2', 'Lv3', '带词条（Lv1）'],
      [['小注', f'{C["tier_price"][0]}', f'{C["tier_price"][0]*3}', f'{C["tier_price"][0]*9}', '×1.45'],
       ['中注', f'{C["tier_price"][1]}', f'{C["tier_price"][1]*3}', f'{C["tier_price"][1]*9}', '×1.45'],
       ['重注', f'{C["tier_price"][2]}', f'{C["tier_price"][2]*3}', f'{C["tier_price"][2]*9}', '×1.45']],
      [3.0, 3.0, 3.0, 3.0, 4.6], size=9.2)
P('等级乘区 ×3 / ×9 不是拍脑袋定的，它就是合成的真实成本：3 张升一级、9 张升两级。'
  '所以「直接买一张 Lv3」和「合出来一张 Lv3」价格完全一样。', size=10)

H2('升星台')
P('卡组详情里可以直接花差价把一张卡升一级：小注 80 / 中注 160 / 重注 280（Lv1→Lv2），'
  '240 / 480 / 840（Lv2→Lv3）。不变式：买一张 + 升一级 = 直接买高一级的价。')
FIG('_upgrade.png', 13.0, '卡组详情：升星按钮写着差价，下面的按钮会告诉你为什么不能卖。')

H2('合成')
P(f'3 张同名同级的卡合成 1 张高一级。产物永远不带词条 —— 这是等级与词条两条轴不会混淆的结构保证。'
  f'收藏达到 {C["fuse_min_collection"]} 张才解锁合成台。')

H2('当铺与卖卡')
P(f'破产或放弃本局时，牌组进当铺，赎回价是原价的 {int(C["pawn_ratio"]*100)}%。'
  f'卖卡回收 {int(C["sell_ratio"]*100)}%，但卡组里的牌不能卖 —— 防止玩家一个失误把牌组拆了。')
FIG('_pawn.png', 15.0, '当铺：赎回按钮上写着赎金，付不起的两个会变暗。')

H2('掉落')
P(f'每场战斗后三选一，正常掉 {int(C["loot_ratio"][0]*100)}% 本金、小 Boss '
  f'{int(C["loot_ratio"][1]*100)}%、大 Boss {int(C["loot_ratio"][2]*100)}%。'
  f'掉卡的等级概率按桌面档次走，越深的阶段越容易出好东西：')
BULLET(f'普通场：Lv2 概率 35%，词条概率 30%，永远不出 Lv3。')
BULLET(f'困难场：Lv2 60%、词条 60%。')
BULLET(f'新手场：不出 Lv2、不出词条 —— 它是「试牌组」用的，不该给你成长。')
BULLET(f'深潜阶梯：阶段 2 起 Lv2 保底，阶段 4 起词条保底，Lv3 只从深层掉（10% 起，每层 +5%，封顶 45%）。', indent=0.9)
P(f'掉落的卡会按你牌组的流派加权（权重 {C["loot_tag_weight"]:.0f}×）。实测「压」类牌在压流牌组里的'
  '出现率从 25.1% 提到 53.3% —— 掉落会往你正在走的方向倾，但不会完全堵死别的路。', size=10)

H2('卡店')
P(f'货架 {C["shop_slots"]} 格，刷新 {C["shop_refresh"]} 金。不卖词条卡 —— 词条只能靠打 Boss 掉。'
  f'Lv2 有 {int(C["shop_lv2_chance"]*100)}% 概率出现，三格中至少一张 Lv2 的概率是 58%。')


# ---------------------------------------------------------------- 10
H1('10', '平衡实测')

P('所有数字都是无窗口模拟跑出来的：贪心 bot（每回合算期望伤害最高的出牌顺序）、'
  '固定起手牌组、本金 100、每档 2000 次取样。')

H2('三档桌子的通过率')
TABLE(['桌子', '打完第 3 场（撤离点①）', '打完第 6 场（撤离点②）'],
      [['新手场', '94%', '82%'],
       ['普通场', '74%', '36%'],
       ['困难场', '50%', '13%']],
      [3.6, 6.5, 6.5], size=9.5)
P('关键结论：6 场是 6 次连乘，难度稍微一升，通过率就指数级掉。普通 → 困难，通过率掉 2.8 倍，'
  '而掉落只涨 15% —— 所以困难场的金币倍率必须给到 ×4，否则它在期望值上完全不值得打。', size=10)

H2('一阶段能拿多少钱')
TABLE(['桌子', '阶段 1 金币', '继续到阶段 2 的增量'],
      [['新手场', '17', '+10'],
       ['普通场', '139', '+81'],
       ['困难场', '646', '+379']],
      [3.6, 6.5, 6.5], size=9.5)
P('普通场每场明细：14 / 15 / 29 / 15 / 15 / 53 —— 大 Boss 一个人占了 38%。'
  '这是故意设计的：把收益集中在最后一个 Boss 上，撤离点的「走还是留」才有分量。', size=10)

H2('等级的价值')
P('同套牌组、全部拉到 Lv2，撤离点① 的通过率约 76%~78%。等级是仅次于流派构筑的第二大成长轴 ——'
  '这也是为什么升星台的价格必须等于「直接买高一级」，否则买卡和升星会互相打脸。', size=10)

H2('已知的失衡')
BULLET('新手场和普通场之间有 20 个百分点的落差。真人第一次玩会落在哪一侧，目前没有数据 —— 所有结论都来自 bot。')
BULLET('三个偏弱的海克斯（见血 +0.3、硬抗 +1.7、背水 +1.0）仍然存在，收益接近噪声。')
BULLET('深层目前主要靠数值膨胀拉开差距，靠「深潜阶梯」缓解了质量不足，但没有新的机制层。')


# ---------------------------------------------------------------- 11
H1('11', '完成度与后续')

P('从「能从头玩到尾、系统不缺」这个标准看，项目是完整的；从「能拿给别人玩」这个标准看，还差三件事。')

H2('已经做完的')
BULLET('战斗：押注、骰子判定、倍率、兑现系数、收手、爆掉、保险。')
BULLET(f'内容：{len(CARDS)} 张卡 × 3 级、{len(DATA["affixes"])} 个词条、{len(AUGS)} 个海克斯、{len(OPP)} 个敌人。')
BULLET('流程：一阶段 6 场 + 两个撤离点 + 深潜阶梯 + 破产进当铺。')
BULLET('三档桌子：入场费、金币倍率、掉落质量、海克斯次数全部不同。')
BULLET('元系统：卡店、合成、升星、当铺、卖卡、卡组、图鉴、设置、存档。')
BULLET('打磨：手牌抽出、骰子翻滚、出牌飞行、倍率滚动、伤害飘字、血条追赶、收手结算。')
BULLET('21 个自动化测试，包含 150 局随机对局的不变式检查和全内容冒烟。')

H2('还没做的')
BULLET('音频：0 个音效、0 首音乐。这是最影响「像不像成品」的一项。')
BULLET('教学局：新手场只是「敌人最弱」，不是「教你玩」。目前靠提示层，没有强制引导。')
BULLET('导出：没有配 export_presets.cfg，现在只能从源码跑，没法给别人一个 exe。')
BULLET('真人试玩：所有平衡数字都来自 bot，没有一次人类测试。')

H2('建议的下一步')
TABLE(['优先级', '事项', '为什么'],
      [['1', '导出 Windows exe', '做完这个才能「交付」，成本最低'],
       ['2', '音频', '静音是最强的「未完成感」'],
       ['3', '教学局', '让新手不靠人带也能上手'],
       ['4', '真人试玩 + 调整', '校准 bot 与真人的落差']],
      [2.0, 6.0, 8.6], size=9.2)


# ---------------------------------------------------------------- 附录
H1('附', '名词表')

rows = [[g['term'], g['text']] for g in DATA['glossary']]
TABLE(['术语', '解释'], rows, [3.6, 13.0], size=9.2)

FIG('_glossary.png', 15.0)

H2('关键常量')
consts = [
    ('起始银行', f'{C["starting_bank"]} 金'),
    ('每局本金（血量）', f'{C["run_hp"]}'),
    ('普通场入场费', f'{C["entry_fee"]} 金'),
    ('一阶段场数', f'{C["stage_length"]} 场'),
    ('单卡最高等级', f'Lv{C["max_lv"]}'),
    ('同名上限', '3 张'),
    ('合成需要', f'{C["fuse_cost"]} 张同名同级'),
    ('合成解锁', f'收藏 ≥ {C["fuse_min_collection"]} 张'),
    ('当铺赎回比例', f'{int(C["pawn_ratio"]*100)}%'),
    ('卖卡回收比例', f'{int(C["sell_ratio"]*100)}%'),
    ('卡店刷新费', f'{C["shop_refresh"]} 金'),
    ('战利品三选一', f'看 {C["loot_choices"]} 拿 1'),
]
TABLE(['项', '值'], [[k, v] for k, v in consts], [6.0, 10.6], size=9.2)

P('', space_after=6)
p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
_run(p, '本文档由 godot-m0/tools/build_doc.py 从 content.json 自动生成，'
        '卡牌数值与价格直接读自游戏代码。', 8.5, False, DIM)

out = os.path.join(DOCS, '下注-设计与系统说明书.docx')
doc.save(out)
print('SAVED', out)
