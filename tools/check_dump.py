import io, json, sys

d = json.load(io.open('docs/content.json', encoding='utf-8'))
out = []
def w(s):
    out.append(str(s))

w('cards %d affixes %d augments %d opponents %d glossary %d' % (
    len(d['cards']), len(d['affixes']), len(d['augments']), len(d['opponents']), len(d['glossary'])))
for c in d['cards']:
    w('T%d %-10s %-6s %-4s %s | %s | %s' % (
        c['tier'], c['id'], c['name'], ''.join(c['tags']), c['prices'],
        c['descs'][0], (c['strategy'] or '').replace('\n', ' ')[:60]))
w('--- affixes')
for a in d['affixes']:
    w('%-10s %-4s %s' % (a['id'], a['name'], a['desc']))
w('--- augments')
for a in d['augments']:
    w('%-14s %-5s %-3s %s' % (a['id'], a['name'], a['kind'], a['desc']))
w('--- opponents')
for o in d['opponents']:
    w('T%d %-8s hp%-4d bet%d cash%.2f bust%s chips+%d deck%d %s' % (
        o['tier'], o['name'], o['bankroll'], o['bet'], o['cash'],
        'Y' if o['can_bust'] else 'N', o['extra_chips'], o['deck_len'], o['desc']))
w('--- modes')
for m in d['modes']:
    w('%s fee%s gold%.1f bankroll%.2f tiers%s aug%d lose_deck%s loot_lv2%.2f affix%.2f' % (
        m['name'], m['fee'], m['gold'], m['bankroll_mult'], m['tiers'], m['augments'],
        m['loses_deck'], m['loot_lv2'], m['loot_affix']))
w('--- consts')
w(json.dumps(d['consts'], ensure_ascii=False))
w('--- glossary')
for g in d['glossary']:
    w('%s: %s' % (g['term'], g['text'][:50]))

io.open('docs/_dump_report.txt', 'w', encoding='utf-8').write('\n'.join(out))
print('ok', len(out))
