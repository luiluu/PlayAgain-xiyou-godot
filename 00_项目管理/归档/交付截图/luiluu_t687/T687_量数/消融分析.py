#!/usr/bin/env python3
"""T687 消融补充口径：同队同层同种子配对，比「全队每回合打掉的敌人血」（打掉＝逐人出手期间净下降之和 ÷ 回合）。
只看真带了那条线的队；一两回合就打完的场被敌人总血夹住、看不出差别，另列 ≥4 回合的场。输出 消融分析_输出.md。"""
import json, glob, os, statistics as st
from collections import defaultdict
H = os.path.dirname(os.path.abspath(__file__))
def load(sub):
    o = defaultdict(dict)
    for f in glob.glob(os.path.join(H, sub, '*.json')):
        d = json.load(open(f))
        for t, tr in d['results'].items():
            for fl, fd in tr['floors'].items():
                for c in fd['cases']:
                    o[d['meta']['mode']][(t, int(fl), c['team_idx'], c['seed'], c['line'])] = c
    return o
M = load('五档'); A = load('消融'); J = load('五档_浸染'); ref = M['full_uncap']; OUT = []
def p(s): OUT.append(s)
def dpt(c): return sum(c['dealt'].values()) / max(1, c['turns'])
def has(c, key):
    for r in c['prep'].get('build_3c', []):
        if key in (r.get('daofas') or []) or key in (r.get('branches') or {}).values(): return True
    return False
def q(xs, f): xs = sorted(xs); return xs[min(len(xs) - 1, int(f * len(xs)))]
def row(name, num, den, flt=lambda c: True):
    """num、den：{键: 场}；值＝num÷den"""
    ks = [k for k in num if k in den and flt(den[k]) or (k in num and k in den and flt(num[k]))]
    ks = [k for k in ks if 'aborted' not in (num[k]['state'], den[k]['state'])]
    same = sum(num[k]['state'] == den[k]['state'] and num[k]['turns'] == den[k]['turns'] and num[k]['dealt'] == den[k]['dealt'] for k in ks)
    for lab, kk in (('全部', ks), ('≥4 回合', [k for k in ks if min(num[k]['turns'], den[k]['turns']) >= 4])):
        r = [dpt(num[k]) / dpt(den[k]) for k in kk if dpt(den[k]) > 0]
        if not r: continue
        w1 = sum(num[k]['state'] == 'won' for k in kk); w0 = sum(den[k]['state'] == 'won' for k in kk)
        bys = [st.median([dpt(num[k]) / dpt(den[k]) for k in kk if k[3] == s and dpt(den[k]) > 0]) for s in (1, 2, 3) if any(k[3] == s for k in kk)]
        both = [k for k in kk if num[k]['state'] == den[k]['state'] == 'won']
        dt = [num[k]['turns'] - den[k]['turns'] for k in both]
        p(f"| {name} | {lab} | {len(kk)} | {same if lab == '全部' else '—'} | {st.median(r):.3f} | {q(r, .1):.2f}～{q(r, .9):.2f} | {'／'.join('%.3f' % x for x in bys)} | {w1}／{w0} | {(st.mean(dt) if dt else 0):+.2f} |")
p('# T687 消融补充口径（脚本输出）\n')
p('比值＝有这条线 ÷ 没有（每回合全队打掉的血，配对比的中位）；胜场＝有／没有；回合差＝两边都赢的场里有−没有的均值。\n')
p('| 比什么 | 场 | 配对场 | 逐场全同 | 比值中位 | 一成～九成 | 种子 1／2／3 | 胜场 | 回合差 |')
p('|---|---|---|---|---|---|---|---|---|')
row('养成叠满（拆顶后）÷ 原配装（旧顶）', ref, M['bare_cap'])
row('拆顶 ÷ 旧顶（养成叠满）', ref, A['full_cap'])
row('拆顶 ÷ 旧顶（原配装）', M['bare_uncap'], M['bare_cap'])
row('道法连击 有 ÷ 没有（只算带连击的队）', ref, A['no_lianji'], lambda c: has(c, 'lianji'))
row('映元 有 ÷ 没有（只算带映元的队）', ref, A['no_yingyuan'], lambda c: has(c, 'yingyuan'))
row('映元 限次 ÷ 不限', ref, A['yingyuan_multi'], lambda c: has(c, 'yingyuan'))
row('法宝浸染稳档 开 ÷ 关', A['jinran'], ref)
row('事项 94 防具元素 现行 5～20% ÷ 终态 1～3%', ref, A['armor_final'])
if J.get('jinran'):
    row('主网格：浸染开 ÷ 关（叠满拆顶，252 场）', J['jinran'], ref)
    row('主网格：浸染开叠满 ÷ 原配装旧顶', J['jinran'], M['bare_cap'])
p('\n## 养成叠满 ÷ 原配装，按档\n')
p('| 档 | 场 | 配对场 | 逐场全同 | 比值中位 | 一成～九成 | 种子 1／2／3 | 胜场 | 回合差 |')
p('|---|---|---|---|---|---|---|---|---|')
for t in 'XABCD':
    row(t, {k: v for k, v in ref.items() if k[0] == t}, M['bare_cap'])
if J.get('jinran'):
    p('\n## 浸染开 ÷ 关（主网格），按档\n')
    p('| 档 | 场 | 配对场 | 逐场全同 | 比值中位 | 一成～九成 | 种子 1／2／3 | 胜场 | 回合差 |')
    p('|---|---|---|---|---|---|---|---|---|')
    for t in 'XABCD':
        row(t, {k: v for k, v in J['jinran'].items() if k[0] == t}, ref)
p('\n## 打不赢的场卡在哪（养成叠满、拆顶后）\n')
p('| 档 | 层 | 没赢场 | 超时 | 敌人剩血 ÷ 开场总血 %（逐场；超过 100 是会回血或换阶段补血） |')
p('|---|---|---|---|---|')
g = defaultdict(list)
for k, c in ref.items():
    if c['state'] != 'won': g[(k[0], k[1])].append(c)
for (t, f), cs in sorted(g.items(), key=lambda x: ('XABCD'.find(x[0][0]), x[0][1])):
    p(f"| {t} | {f} | {len(cs)} | {sum(c['state'] == 'timeout' for c in cs)} | {'／'.join('%.0f' % (100 * c['enemy_hp_left_pct']) for c in cs)} |")
open(os.path.join(H, '消融分析_输出.md'), 'w').write('\n'.join(OUT) + '\n'); print('\n'.join(OUT))
