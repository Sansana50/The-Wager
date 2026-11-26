# -*- coding: utf-8 -*-
"""生成《下注》卡牌效果详解 (docx)。

卡面文字全部来自 docs/cards_dump.json（由 godot-m0/tools/dump_cards.gd 导出），
所以「押 1 / 押 2 / 押 3 各是多少」永远和游戏里一致，不会漂移。
大白话解释和注意事项写在本文件里。

跑法：
    python tools/build_cards_doc.py
输出：
    docs/下注-卡牌效果详解.docx
"""
import io
import json
import os

from docx import Document
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_LINE_SPACING
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DOCS = os.path.join(ROOT, 'docs')

DATA = json.load(io.open(os.path.join(DOCS, 'cards_dump.json'), encoding='utf-8'))
CARDS = DATA['cards']
TIER_NAMES = DATA['tier_names']

FONT = 'Microsoft YaHei'
INK = RGBColor(0x1B, 0x24, 0x20)
GOLD = RGBColor(0xA8, 0x77, 0x1F)
DIM = RGBColor(0x6B, 0x72, 0x6B)
RED = RGBColor(0xA8, 0x3A, 0x2A)
GREEN = RGBColor(0x2E, 0x6E, 0x4F)

ARCH = {
    '压': ('压制流', '靠押注把倍率堆起来，再用倍率平方去打人'),
    '守': ('防守流', '用保险吃掉对方的伤害，攒够了再一次性兑现'),
    '穷': ('穷途流', '本金越低越猛，专门在残血时翻盘'),
    '快': ('快攻流', '用筹码和抽牌打出更多张牌，靠数量堆倍率'),
}

# 每张卡的「注意」——只写那些容易看错的地方
NOTES = {
    'press': '它是所有流派的起手牌，也是用来对照的基准：押 1 只给 +1，押 3 给 +6。'
             '因为伤害里倍率是平方，押注从 1 提到 3，伤害差不多是 36 倍——这就是这游戏的核心。',
    'point': '「下一张牌不花筹码」指的是不用从筹码池扣，但那张牌照样按你选的押注结算。'
             '所以正确用法是：先打点数，紧接着打一张大牌。',
    'probe': '全场唯一完全不看押注的牌。押 1 和押 3 打出去的倍率一样，'
             '好处是零风险，坏处是你押注带来的收益它一分都不吃。适合在筹码不够、或者不敢赌的时候垫一刀。',
    'bluff': '「首押回 1 筹码」= 本回合第一张牌是它的时候，返还 1 个筹码，等于只花 2 个就吃了 3 个的倍率。'
             '它自己不给额外倍率，纯粹是省钱的。',
    'insight': '成功率是「这一手会不会爆」。它抬的是本回合所有牌的爆牌判定，'
               '所以先打洞察、再打高风险牌，是稳妥顺序。反过来先打高风险牌再补洞察没用。',
    'chain': '它按「本回合第几张牌」涨：第一张只吃基础值，第二张翻倍，第三张三倍。'
             '所以连环是收尾牌，不是起手牌——把它留到第三张再打，押 3 的 Lv1 就是 +18。',
    'squeeze': '加的是「剩余手牌数」，不是手牌上限。手牌打完就没了，所以这也是收尾牌。',
    'double': '成功率降低是立刻生效的，别在已经快爆的时候打它。',
    'allin': '失去的「押注」本金是按你选的押注档位算的：押 3 就打掉 3 点本金。'
             '它和加倍的区别只是代价形式——一个掉成功率，一个掉本金。',
    'guard': '保险是「这一回合内抵挡本金损失」的护盾，回合结束没用完就清零——除非你打了护城河。',
    'buffer': '它给的倍率很少（+1），但保险很厚。这是给防守流垫护盾用的，不要指望它打伤害。',
    'brace': '拿回的筹码是白赚的，等于这张牌的实际成本比看起来低。筹码紧的时候优先打它。',
    'bulwark': '它是护盾牌的顶配：押 3 的 Lv3 一次给 33 点保险，基本能把一个中注敌人的一轮伤害全吃掉。',
    'hedge': '「伤害 +30%」加的是兑现系数，不是倍率。兑现系数是乘在倍率平方外面的那个 0.4，'
             '所以它是把 0.4 抬到 0.52，收益比看起来小，但很稳。',
    'ledger': '前半段给保险，后半段给兑现系数，两件事互不影响。它是防守流里少见的能自己打输出的牌。',
    'moat': '重点：保险会先挡「本回合庄家的攻击」，挡完剩下的才留到下一回合。'
            '押 1 只给 5 点保险，通常还不够挡一次攻击，所以看起来像没生效；'
            '押 2、押 3 才明显。回合开始时战斗日志会写「护城河：N 点保险留到了这一回合」。',
    'convert': '它会把保险全部烧掉换伤害（Lv3 保留一半）。所以「先攒保险、再打变现」是防守流的爆发节奏，'
               '顺序反了就白给。',
    'scrape': '只有当本金掉到阈值以下才给筹码：Lv1/Lv2 是 50，Lv3 放宽到 70。'
              '本金满的时候打它，就只有倍率，没有筹码。',
    'grit': '固定给一点额外倍率，不看押注也不看条件。适合小注时省筹码用。',
    'thin': '它是用本金换倍率。「失去 3 本金」是实打实的血量，而且不吃保险——保险只挡庄家的伤害。',
    'riposte': '按「少了多少本金」算：每少 10 点加一档。本金 100 满的时候打它，一点加成都没有。',
    'laststand': '条件是「本金 ≤ 阈值」，越残血加成越大，押 3 的 Lv3 能到 +21。它是穷途流的翻盘牌。',
    'bloodpact': '失去 5 本金，换约 1.25 倍于加倍的倍率。本金紧张时别碰。',
    'lastgasp': '「免一次爆牌」是本回合一次，不会留到下回合。它救的是那种「赌一把大的」的时刻。',
    'burn': '失去一半本金（Lv3 是三分之一）。这是全场倍率最高的牌，也是最容易把自己打死的牌。',
    'deathbed': '基础给兑现系数 +75%，本金 ≤20 时变成 +125%。它不是靠倍率，是靠系数——'
                '所以配高倍率的牌（押 3）收益最大。',
    'greedy': '给筹码，不给倍率。筹码是这个游戏里唯一能变成「更多牌」的东西，'
              '而更多牌就是更多倍率——所以贪手是快攻流的发动机。',
    'tally': '抽 1 张 + 1 筹码，两头都赚一点。它是快攻流最稳的过牌。',
    'coin': '只有当「剩余筹码 ≥ 阈值」才给额外倍率：Lv1 要 ≥5，越高级门槛越低（Lv3 是 ≥3）。'
            '筹码少于门槛时，它只是一张普通的 +倍率牌。',
    'skim': '抽牌数 = 押注 + 等级加成。押 3 的 Lv3 一次抽 5 张。注意抽上来的牌还要花筹码才能打出去。',
    'mint': '每张剩余手牌给筹码。所以它应该是你手里最后打的几张之一——先抽满手牌，再打印钞。',
    'interest': '按「本回合已经打过几张牌」结算。第一张打它收益是 0，所以它是中段牌。',
    'reshuffle': '把手牌弃掉重抽同样数量（Lv2/Lv3 会多抽）。用来把手里的废牌换成能打的牌。',
    'jackpot': '抽 3 张，每抽到 1 张就 +1 倍率（Lv3 是 +2）。抽牌本身也是资源，所以这张牌是双收益。',
    'overdraft': '它是唯一能突破筹码上限的牌。押注大、手里又有透支的时候，是全场最顺的开局。',
    'watch': '抽牌 + 一点点倍率。它是快攻流里最便宜的补牌手段。',
    'ace': '彩蛋卡。它不在图鉴里，卡店不卖，也不会随机掉落——'
           '只有在击败「庄家·本尊」且整场战斗一次都没爆牌时，庄家会把这张牌留在桌上。'
           '兑现系数按庄家算（0.8），倍率固定 +6，跟押注无关。一局只能拿一次。',
}

FAQ = [
    ('为什么我打不出牌了？',
     '两个原因：①筹码不够——牌要花等于押注数的筹码，筹码是 0 的时候选押 1 也打不出去；'
     '②正在结算动画里——出牌、骰子、收手结算期间输入是锁住的，等一下就好。'),
    ('为什么这张牌看起来没效果？',
     '大部分「有条件」的牌在条件没满足时只有基础的 +倍率：反扑要你掉了本金、末路要本金够低、'
     '拾荒要本金够低、硬币要剩余筹码够多、利息要本回合已经打过牌。'
     '看卡面下半句的「时」字——那是触发条件，不是必然效果。'),
    ('护城河的保险为什么看起来没生效？',
     '保险会在回合结束时先挡庄家的攻击，挡完剩下的才留到下一回合。'
     '押 1 打护城河只有 5 点保险，通常被一次攻击吃光，所以你看到保险是 0。'
     '押 2、押 3 才有剩余；而且现在回合开始时会明确播报「护城河：N 点保险留到了这一回合」。'),
    ('为什么倍率突然变回 1 了？',
     '你爆了。爆牌会：倍率归 1、扣掉押注数的本金、本回合直接结束。成功率低于某个值的时候，'
     '押 3 连打两三张基本必爆。'),
    ('为什么庄家打我那么疼？',
     '庄家的兑现系数是 0.8，你是 0.4——同样的倍率，他的伤害是你的两倍。'
     '这是设计好的：庄家不冒爆牌风险，所以他的钱更值钱。'),
    ('押 1 稳还是押 3 猛？',
     '伤害是「（兑现系数 + 加成）× 倍率²」，倍率是平方。押 1 只给 +1 倍率，押 3 给 +6。'
     '以压注 Lv1 为例：押 1 大约 1 点伤害，押 3 大约 19 点——差 19 倍。所以能承受风险时，押 3 永远是对的。'),
    ('保险和本金有什么区别？',
     '本金是你的血，掉光就输。保险是这一回合的临时护盾，先替你挨打，回合结束清零（护城河例外）。'
     '保险不能超过你需要的量——攒太多也是浪费。'),
    ('卡牌上的 Lv1/Lv2/Lv3 有什么区别？',
     '只影响数值，不影响机制。合成规则是 3 张同名同级的牌 → 1 张高一级的牌。'
     '词条（比如「孤张」）是另一套系统，跟等级不冲突。'),
]

doc = Document()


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
    pf.line_spacing = 1.36
    pf.space_after = Pt(6)

    for name in ('Heading 1', 'Heading 2', 'Heading 3'):
        st = doc.styles[name]
        st.font.name = FONT
        st.element.rPr.rFonts.set(qn('w:eastAsia'), FONT)
        st.font.color.rgb = INK
        st.font.bold = True


def run(p, text, size=10.5, bold=False, color=None, italic=False):
    r = p.add_run(text)
    r.font.name = FONT
    r.font.size = Pt(size)
    r.bold = bold
    r.italic = italic
    r.font.color.rgb = color if color is not None else INK
    r.element.rPr.rFonts.set(qn('w:eastAsia'), FONT)
    return r


def para(text='', size=10.5, bold=False, color=None, align=None,
         before=0, after=6, indent=0.0):
    p = doc.add_paragraph()
    pf = p.paragraph_format
    pf.space_before = Pt(before)
    pf.space_after = Pt(after)
    if indent:
        pf.left_indent = Cm(indent)
    if align is not None:
        p.alignment = align
    if text:
        run(p, text, size=size, bold=bold, color=color)
    return p


def rich(parts, size=10.5, after=6, indent=0.0, before=0):
    """parts = [(text, bold, color), ...]"""
    p = doc.add_paragraph()
    pf = p.paragraph_format
    pf.space_before = Pt(before)
    pf.space_after = Pt(after)
    if indent:
        pf.left_indent = Cm(indent)
    for text, bold, color in parts:
        run(p, text, size=size, bold=bold, color=color)
    return p


def h1(text, page_break=False):
    h = doc.add_heading(level=1)
    if page_break:
        h.paragraph_format.page_break_before = True
    h.paragraph_format.space_before = Pt(10)
    h.paragraph_format.space_after = Pt(10)
    run(h, text, size=19, bold=True, color=INK)
    return h


def h2(text, before=12):
    h = doc.add_heading(level=2)
    h.paragraph_format.space_before = Pt(before)
    h.paragraph_format.space_after = Pt(4)
    run(h, text, size=13.5, bold=True, color=INK)
    return h


def set_cell_bg(cell, hex_color):
    tcPr = cell._tc.get_or_add_tcPr()
    shd = OxmlElement('w:shd')
    shd.set(qn('w:val'), 'clear')
    shd.set(qn('w:color'), 'auto')
    shd.set(qn('w:fill'), hex_color)
    tcPr.append(shd)


def cell_text(cell, text, size=9.5, bold=False, color=None):
    cell.text = ''
    p = cell.paragraphs[0]
    p.paragraph_format.space_before = Pt(2)
    p.paragraph_format.space_after = Pt(2)
    p.paragraph_format.line_spacing = 1.15
    run(p, text, size=size, bold=bold, color=color)


def fixed_layout(table, widths):
    tbl = table._tbl
    tblPr = tbl.tblPr
    layout = OxmlElement('w:tblLayout')
    layout.set(qn('w:type'), 'fixed')
    tblPr.append(layout)
    for row in table.rows:
        trPr = row._tr.get_or_add_trPr()
        cant = OxmlElement('w:cantSplit')
        trPr.append(cant)
    for i, w in enumerate(widths):
        for row in table.rows:
            row.cells[i].width = Cm(w)


def keep_together(table):
    """让表格的行尽量留在同一页：除最后一行外，每行段落都 keep_with_next。"""
    rows = table.rows
    for row in rows[:-1]:
        for cell in row.cells:
            for p in cell.paragraphs:
                p.paragraph_format.keep_with_next = True


def keep_with_next(*items):
    """把若干段落/表格捆在一起（标题别单独留在页脚、表格别断页）。"""
    for item in items:
        if item is None:
            continue
        if hasattr(item, 'rows'):
            keep_together(item)
        else:
            item.paragraph_format.keep_with_next = True


def fmt(text):
    """把卡面文字里的换行统一成空格，表格里更好看"""
    return str(text).replace('\n', ' ').replace('  ', ' ').strip()


def card_table(card):
    rows = [
        ('Lv1', fmt(card['bet1'][0]), fmt(card['bet1'][1]), fmt(card['bet1'][2])),
        ('Lv2', fmt(card['bet2'][0]), fmt(card['bet2'][1]), fmt(card['bet2'][2])),
        ('Lv3', fmt(card['bet3'][0]), fmt(card['bet3'][1]), fmt(card['bet3'][2])),
    ]
    t = doc.add_table(rows=4, cols=4)
    t.style = 'Table Grid'
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    head = ('等级', '押 1 个筹码', '押 2 个筹码', '押 3 个筹码')
    for i, h in enumerate(head):
        cell_text(t.rows[0].cells[i], h, size=9.5, bold=True, color=GOLD)
        set_cell_bg(t.rows[0].cells[i], 'F3F0E6')
    for r, row in enumerate(rows, start=1):
        for c, val in enumerate(row):
            cell_text(t.rows[r].cells[c], val, size=9.5,
                      bold=(c == 0), color=(GOLD if c == 0 else INK))
            if c == 0:
                set_cell_bg(t.rows[r].cells[c], 'FAF8F2')
    fixed_layout(t, [1.9, 5.1, 5.1, 5.1])
    return t


def build():
    setup()

    # ---------------- 封面 ----------------
    para(before=90)
    p = para('', align=WD_ALIGN_PARAGRAPH.CENTER, after=2)
    run(p, '下　注', size=44, bold=True, color=GOLD)
    p = para('', align=WD_ALIGN_PARAGRAPH.CENTER, after=16)
    run(p, '卡牌效果详解', size=26, bold=True, color=INK)
    p = para('', align=WD_ALIGN_PARAGRAPH.CENTER, after=6)
    run(p, '37 张牌 · 每张写清 Lv1/Lv2/Lv3 与押 1/2/3 的实际数字', size=11.5, color=DIM)
    para(before=140)
    para('本文档里的卡面文字全部由游戏代码直接导出，和你在游戏里看到的完全一致。',
         size=9.5, color=DIM, align=WD_ALIGN_PARAGRAPH.CENTER)
    para('生成脚本：godot-m0/tools/build_cards_doc.py',
         size=9, color=DIM, align=WD_ALIGN_PARAGRAPH.CENTER)

    # ---------------- 怎么读 ----------------
    h1('怎么读这份文档', page_break=True)
    para('每一张牌占一个小节，里面有三块：')
    rich([('① 一张表', True, GOLD),
          ('　三行是三个等级（Lv1/Lv2/Lv3），三列是你选的押注档位（1/2/3 个筹码）。'
           '表格里的文字就是战斗中卡面上显示的那一行——你在游戏里看到的数字，和这里一模一样。', False, INK)],
         indent=0.4)
    rich([('② 怎么理解', True, GOLD),
          ('　这张牌在机制里到底动了哪个数，什么时候该拿它。', False, INK)], indent=0.4)
    rich([('③ 注意', True, GOLD),
          ('　只看文字最容易看错的地方。带这一段的牌，基本就是「玩家看不懂」排行榜的前几名。', False, INK)],
         indent=0.4)

    # ---------------- 术语 ----------------
    h1('先把这几个词弄明白')
    terms = [
        ('筹码', '你每一回合能「打牌」的次数。打一张牌要花掉等于押注数的筹码。'
                 '每回合开始恢复固定数量（通常是 3 个），上限也是 3。'),
        ('押注', '打这张牌你压几个筹码。它同时决定三件事：倍率涨多少、失败率多高、花掉多少筹码。'
                 '押 1 最稳、押 3 最猛，中间的 2 是折中。'),
        ('倍率', '伤害的放大器，而且是平方放大。战斗界面右下角那个「×1.0」就是它。'
                 '每打一张牌它都会涨，涨多少看牌和押注。'),
        ('兑现系数', '把倍率换成实际伤害的折扣。你是 0.4，庄家是 0.8——所以庄家同倍率下伤害是你的两倍。'
                     '有些牌（对冲、账本、临终）会临时提高这个系数。'),
        ('伤害', '（兑现系数 + 加成）× 倍率²。倍率 7、系数 0.4 时是 0.4×49 ≈ 19 点。'
                 '倍率越高，加成和押注的收益就越夸张。'),
        ('本金', '你的血。掉光就输。庄家也有本金，打光他就输。'),
        ('保险', '这一回合的临时护盾，先替你挨打，回合结束通常清零。'
                 '护城河是个例外：没用完的会留到下一回合。'),
        ('成功率', '这一手不会爆牌的概率。押得越大越低，连打越多张越低（每一张都单独判定）。'),
        ('爆牌', '判定失败。后果：倍率归 1、扣掉押注数的本金、本回合立刻结束。它不扣保险。'),
        ('词条', '卡名后面那个小标签（比如「孤张」）。它是额外的机制改造，和等级是两套系统。'),
    ]
    t = doc.add_table(rows=len(terms) + 1, cols=2)
    t.style = 'Table Grid'
    cell_text(t.rows[0].cells[0], '名词', size=9.5, bold=True, color=GOLD)
    cell_text(t.rows[0].cells[1], '一句话解释', size=9.5, bold=True, color=GOLD)
    set_cell_bg(t.rows[0].cells[0], 'F3F0E6')
    set_cell_bg(t.rows[0].cells[1], 'F3F0E6')
    for i, (k, v) in enumerate(terms, start=1):
        cell_text(t.rows[i].cells[0], k, size=9.5, bold=True, color=INK)
        cell_text(t.rows[i].cells[1], v, size=9.5)
        set_cell_bg(t.rows[i].cells[0], 'FAF8F2')
    fixed_layout(t, [2.6, 14.0])
    keep_together(t)

    # ---------------- 伤害算例 ----------------
    h1('为什么大家都说「押 3」')
    para('伤害公式：（兑现系数 + 加成）× 倍率²。你是 0.4。')
    para('拿最基础的「压注」Lv1 举例，押 1 / 2 / 3 时倍率分别是 2 / 4 / 7：')
    ex = [('押 1', '倍率 2', '0.4 × 4', '约 1 点'),
          ('押 2', '倍率 4', '0.4 × 16', '约 6 点'),
          ('押 3', '倍率 7', '0.4 × 49', '约 19 点')]
    t = doc.add_table(rows=4, cols=4)
    t.style = 'Table Grid'
    for i, h in enumerate(('押注', '打完这张的倍率', '伤害算式', '实际伤害')):
        cell_text(t.rows[0].cells[i], h, size=9.5, bold=True, color=GOLD)
        set_cell_bg(t.rows[0].cells[i], 'F3F0E6')
    for r, row in enumerate(ex, start=1):
        for c, v in enumerate(row):
            cell_text(t.rows[r].cells[c], v, size=9.5, bold=(c == 0))
    fixed_layout(t, [2.4, 4.2, 5.0, 4.0])
    keep_together(t)
    para('押 1 和押 3 的差距不是 3 倍，是 19 倍——因为倍率是平方，而基础倍率从 1 起步。'
         '这就是为什么这游戏「不敢赌就赢不了」，也是为什么成功率那么重要。', before=6)

    # ---------------- 四流派 ----------------
    h1('四个流派')
    for tag, (name, one) in ARCH.items():
        cnt = len([c for c in CARDS if tag in c['tags']])
        rich([(name + '　', True, GOLD), (one + '。', False, INK),
              ('（本流派 %d 张牌）' % cnt, False, DIM)], indent=0.3)
    para('流派不是限制——一套牌里混两个流派很常见。但同一场战斗里，'
         '最好只走一条主线的赢法：守流靠保险滚雪球、穷流靠残血翻盘、快流靠抽牌数量、'
         '压制流靠押注堆倍率。混着用的时候，注意别把资源分散了。', before=4)

    # ---------------- 卡牌详解 ----------------
    h1('卡牌详解', page_break=True)
    for tag, (arch_name, arch_one) in ARCH.items():
        # 双流派卡（孤注 = 压 + 穷）只在自己的主流派下面出现一次，避免重复小节
        group = [c for c in CARDS
                 if c['id'] != 'ace' and c['tags'] and c['tags'][0] == tag]
        if not group:
            continue
        h2(arch_name + '　·　' + arch_one, before=14)
        for card in group:
            extra = ''
            if len(card['tags']) > 1:
                others = [ARCH[t][0] for t in card['tags'][1:] if t in ARCH]
                if others:
                    extra = '（也是' + '、'.join(others) + '）'
            head = h2('%s　·　%s / %s%s' % (card['name'], arch_name,
                                           card['tier_name'], extra))
            short_p = para(fmt(card['short']), size=9.5, color=DIM, after=4)
            tbl = card_table(card)
            understand = rich([('怎么理解　', True, GOLD),
                               (card['strategy'].replace('\n', ' '), False, INK)],
                              size=10, before=6, indent=0.2)
            keep_with_next(head, short_p, tbl, understand)
            note = NOTES.get(card['id'])
            if note:
                rich([('注意　', True, RED), (note, False, INK)], size=10, indent=0.2)

    # ---------------- 彩蛋卡 ----------------
    ace = [c for c in CARDS if c['id'] == 'ace']
    if ace:
        card = ace[0]
        h1('隐藏卡：底牌', page_break=True)
        para('这张牌不在图鉴里、卡店不卖、不会随机掉落，也合成不出来。'
             '它只有一个入口：击败「庄家·本尊」，并且整场战斗一次都没爆牌。', after=8)
        ace_tbl = card_table(card)
        ace_understand = rich([('怎么理解　', True, GOLD),
                               (card['strategy'].replace('\n', ' '), False, INK)],
                              size=10, before=6, indent=0.2)
        keep_with_next(ace_tbl, ace_understand)
        rich([('注意　', True, RED), (NOTES['ace'], False, INK)], size=10, indent=0.2)
        para('拿到之后它是全场唯一一张金框 + 猫眼镭射的卡，卡面也和普通牌不一样。', size=9.5, color=DIM)

    # ---------------- FAQ ----------------
    h1('常见问题', page_break=True)
    for q, a in FAQ:
        h2(q)
        para(a, size=10, indent=0.2)

    # ---------------- 结尾 ----------------
    h1('最后一页')
    para('如果你只记三件事：')
    para('① 伤害是倍率的平方——押注是最强的放大器，但每次都在赌。', indent=0.4)
    para('② 有「时」字的牌要先满足条件，否则它只是一张普通的 +倍率牌。', indent=0.4)
    para('③ 保险只挡这一回合的伤害，护城河是唯一能把保险留到下回合的牌。', indent=0.4)
    para('剩下的，在牌桌上试出来最快。', color=DIM, before=10)

    out = os.path.join(DOCS, '下注-卡牌效果详解.docx')
    doc.save(out)
    print('SAVED', out)


build()
