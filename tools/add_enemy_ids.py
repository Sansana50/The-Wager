# -*- coding: utf-8 -*-
# 一次性脚本：给 game_data.gd 的 OPPONENTS 每个条目加 "id" 字段（ASCII 文件名用）。
# 已经跑完、id 已进 game_data.gd —— 本脚本只留作记录，重复运行是幂等无害的
# （替换目标行里已经有 id 就跳过）。
import io

PATH = "scripts/game_data.gd"
IDS = [
    ("新手庄家", "novice"),
    ("庄家·小鬼", "imp"),
    ("老千", "cheater"),
    ("铁算盘", "abacus"),
    ("收税人", "taxman"),
    ("抽水机", "rake"),
    ("双薪", "doubleshift"),
    ("霉运", "jinx"),
    ("账房", "bookkeeper"),
    ("疯子", "madman"),
    ("荷官", "croupier"),
    ("镜像·你", "mirror"),
    ("双簧", "duo"),
    ("庄家·本尊", "boss"),
    ("腐蚀者", "corroder"),
]

with io.open(PATH, "r", encoding="utf-8", newline="\n") as f:
    text = f.read()

for name, eid in IDS:
    anchor = '\t\t"name": "%s",\n' % name
    insert = anchor + '\t\t"id": "%s",\n' % eid
    n = text.count(anchor)
    assert n == 1, "anchor count %d for %s" % (n, name)
    if '"id": "%s"' % eid not in text:
        text = text.replace(anchor, insert, 1)

with io.open(PATH, "w", encoding="utf-8", newline="\n") as f:
    f.write(text)

print("OK: 15 ids added")
