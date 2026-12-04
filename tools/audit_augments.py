# -*- coding: utf-8 -*-
"""Static audit: every AUGMENTS / CARDS id must be *consumed* somewhere.

"Consumed" means referenced by logic -- but references inside the AUGMENTS /
CARDS definition block itself (name / kind / desc) do NOT count, otherwise a
purely descriptive talent would look alive.

Run:  python tools/audit_augments.py
"""
import glob
import io
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def read(rel):
    return io.open(os.path.join(ROOT, rel), encoding="utf-8").read()


def find_block(src, marker):
    i = src.find(marker)
    if i < 0:
        return (0, 0, "")
    start = src.find("{", i)
    depth = 0
    for j in range(start, len(src)):
        if src[j] == "{":
            depth += 1
        elif src[j] == "}":
            depth -= 1
            if depth == 0:
                return (start, j + 1, src[start:j + 1])
    return (0, 0, "")


gd = read("scripts/game_data.gd")
a0, a1, aug_txt = find_block(gd, "const AUGMENTS := {")
c0, c1, card_txt = find_block(gd, "const CARDS := {")
# 去掉定义块之后剩下的 game_data（真正会执行逻辑的部分）
gd_logic = gd[:a0] + gd[a1:c0] + gd[c1:]

aug_ids = re.findall(r'^\t"([a-z_0-9]+)":', aug_txt, re.M)
card_ids = re.findall(r'^\t"([a-z_0-9]+)":', card_txt, re.M)

others = {}
for p in glob.glob(os.path.join(ROOT, "scripts", "*.gd")):
    if p.endswith("game_data.gd"):
        continue
    others[os.path.basename(p)] = read(os.path.relpath(p, ROOT))
others["game_data.gd(logic)"] = gd_logic


def who_refs(ident):
    pat = re.compile(r'"%s"' % re.escape(ident))
    return [n for n, t in others.items() if pat.search(t)]


print("AUGMENTS: %d   CARDS: %d\n" % (len(aug_ids), len(card_ids)))

print("== talents with NO logic consumer ==")
dead_aug = [a for a in aug_ids if not who_refs(a)]
for a in dead_aug:
    print("  DEAD  %s" % a)
if not dead_aug:
    print("  (none)")

print("\n== cards with NO logic consumer ==")
dead_card = [c for c in card_ids if not who_refs(c)]
for c in dead_card:
    print("  DEAD  %s" % c)
if not dead_card:
    print("  (none)")

print("\n== talents referenced in exactly one place (eyeball these) ==")
for a in sorted(aug_ids):
    hits = who_refs(a)
    if len(hits) == 1:
        print("  %-16s %s" % (a, hits[0]))

print("\n== cards referenced in exactly one place (eyeball these) ==")
for c in sorted(card_ids):
    hits = who_refs(c)
    if len(hits) == 1:
        print("  %-16s %s" % (c, hits[0]))
