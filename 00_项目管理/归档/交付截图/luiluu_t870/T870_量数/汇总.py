#!/usr/bin/env python3
"""T870 汇总：峰值/*.json、峰值93/*.json 对 T867 的 峰值_逐人.json → 汇总_输出.md、峰值_逐人.json。
用法：先在本目录 tar xJf 原始数据.tar.xz，再 python3 汇总.py。单位万＝显示伤害÷4000；范围 D148。"""
import glob, json, os, statistics as st
from collections import defaultdict
H = os.path.dirname(os.path.abspath(__file__)); T = os.path.abspath(H + '/../../../../..') + '/03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/'
OLD = {r['a']: r for r in json.load(open(H + '/../../luiluu_t867/T867_量数/峰值_逐人.json'))}
RG = {'超强者': (252, 348), '强者': (149, 225), '弱者': (75, 125)}; SUP = {107, 175, 176, 177}
D = json.load(open(T + 'skill_rework.json'))
def merge(a, b):
    o = dict(a)
    for k, v in b.items(): o[k] = merge(o[k], v) if isinstance(v, dict) and isinstance(o.get(k), dict) else v
    return o
USE = defaultdict(set)
for i, s in D['skills'].items():
    for t in D['tune'].values(): s = merge(s, t.get('skills', {}).get(i, {}))
    w = ((s.get('damage') or {}).get('stats') or {}) if isinstance(s, dict) else {}
    if s.get('actor'):
        for k, n in (('agi', '敏捷'), ('luk', '幸运')):
            if w.get(k): USE[int(s['actor'])].add(n)
        if w.get('atk') and w.get('atk') == w.get('mat'): USE[int(s['actor'])].add('双攻')
val, sk = defaultdict(dict), defaultdict(list)
for f in glob.glob(H + '/峰值/s*.json'):
    s = int(os.path.basename(f)[1:].split('_')[0])
    for r in json.load(open(f))['rows']:
        val[r['actor']][s] = (r['peak_base'] if r['actor'] == 179 else r['peak']) / 4000; sk[r['actor']].append(r.get('skill'))
for f in glob.glob(H + '/峰值补/s*.json'):  # 83 荒天弟：全员那趟冲出上沿，5999 由 90% 压到 60% 后本机补量 10 种子，盖掉全员那趟的数
    s = int(os.path.basename(f)[1:].split('_')[0])
    for r in json.load(open(f))['rows']: val[r['actor']][s] = r['peak'] / 4000
for b, k in (('sun', 93), ('water', 93.5)):
    if os.path.exists(f'{H}/峰值93/{b}.json'):
        for i, r in enumerate(json.load(open(f'{H}/峰值93/{b}.json'))['seeds'], 1): val[k][i] = r['eq_wan']
# 事件强制段（协调 12-23）：出招预约的公共事件 → 339 强制行动，和强制行动队列。每种子取「本体＋事件段」最高的一次，再和原峰值取大；
# 改前改后（f0／f1）都重量。93 炭治郎仍用 t760 专用探针的数，这里只列参考。
EV = defaultdict(lambda: ({}, {})); EVT = {}; EVB = defaultdict(lambda: ({}, {}))
for f in glob.glob(H + '/事件10/*.json'):
    a, s, k = os.path.basename(f)[:-5].split('_'); a, s, k = int(a), int(s[1:]), int(k[1:]); d = json.load(open(f))
    pk = d['rows'][0]['peak'] / 4000 if d['rows'] else 0; EVB[a][k][s] = pk; best = (pk, None, 0, 0, [])
    for c in d['event_casts']:
        for b, e, h in zip(c['base'], c['ev'], c['hits']):
            if h and (b + e) / 4000 > best[0]: best = ((b + e) / 4000, c['skill'], b / 4000, e / 4000, list(c['by']))
    EV[a][k][s] = best[0]
    if k == 1: EVT.setdefault(a, []).append((s,) + best)
for a in EV:
    if a != 93 and len(EV[a][1]) == 10: val[a] = dict(EV[a][1])
# 收口（协调 12-23）：祈求者连放牌打折、四人系数改成合规整数以后重量的 10 种子（都带事件段），盖掉前面的改后数；改前数不动
CUT = {}
for f in glob.glob(H + '/收口/*.json'):
    a, s = os.path.basename(f)[:-5].split('_s'); a, s = int(a), int(s); d = json.load(open(f)); best = ('本体', (d['rows'][0]['peak_base'] if a == 179 else d['rows'][0]['peak']) / 4000); by = {}
    for c in d['event_casts']:
        v = max([(b + e) / 4000 for b, e, h in zip(c['base'], c['ev'], c['hits']) if h] or [0]); by[c['skill']] = v
        if v > best[1]: best = (c['skill'], v)
    CUT.setdefault(a, {})[s] = (best[1], best[0], by, d['rows'][0]['peak'] / 4000, d['rows'][0].get('skill'))
for a in CUT:
    val[a] = {s: x[0] for s, x in CUT[a].items()}; sk[a] = [x[4] if x[1] == '本体' else x[1] for x in CUT[a].values()]
    if a in EV:
        EV[a] = (EV[a][0], dict(val[a])); EVB[a] = (EVB[a][0], {s: x[3] for s, x in CUT[a].items()})
SOLO = {45}  # 协调 12-23：木桩上单次打 5220 万的根因小A 在查，先单列，不进中位和最高
P = []
for a, v in val.items():
    o = dict(OLD[a]); m = st.median(v.values())
    if a in EV and a != 93: o['m'] = round(st.median(EV[a][0].values()), 1); q = RG[o['tier']]; o['gap'] = round(min(0, o['m'] - q[0]) or max(0, o['m'] - q[1]), 1)
    lo, hi = RG[o['tier']]
    P.append(dict(a=a, name=o['name'], tier=o['tier'], cls=o['cls'], n=len(v), old=o['m'], m=round(m, 1), lo=round(min(v.values()), 1), hi=round(max(v.values()), 1), gap=round(m - lo, 1) if m < lo else round(m - hi, 1) if m > hi else 0,
        ogap=o['gap'], use='、'.join(sorted(USE[int(a)])), sk=st.mode(sk[a]) if sk[a] else None))
P.sort(key=lambda r: (list(RG).index(r['tier']), -r['m'])); json.dump(P, open(H + '/峰值_逐人.json', 'w'), ensure_ascii=False, indent=0)
O = ['# T870 汇总（脚本输出）', '', f'人数 {len(P)}，种子数 {sorted({r["n"] for r in P})}', '', '| 档 | 口径 | 人数 | 中位 改前→改后 | 最高 改前→改后 | 范围内 改前→改后 | 低于下沿 | 高于上沿 |', '|---|---|---|---|---|---|---|---|']
M = {}
for t in RG:
    for lab, fn in (('输出位', lambda r: r['cls'] == '输出'), ('全部', lambda r: 1), ('去四名辅助', lambda r: r['a'] not in SUP)):
        x = [r for r in P if r['tier'] == t and fn(r) and r['a'] not in (146, 93.5) and r['a'] not in SOLO]
        if lab == '去四名辅助' and t != '超强者': continue
        q = {k: (st.median(r[k] for r in x), max(r[k] for r in x)) for k in ('old', 'm')}; M[t, lab] = q
        c = lambda g, f: sum(f(r[g]) for r in x)
        O.append(f"| {t} | {lab} | {len(x)} | {q['old'][0]:.0f} → **{q['m'][0]:.0f}** | {q['old'][1]:.0f} → {q['m'][1]:.0f} | {c('ogap', lambda g: g == 0)} → {c('gap', lambda g: g == 0)} | {c('ogap', lambda g: g < 0)} → {c('gap', lambda g: g < 0)} | {c('ogap', lambda g: g > 0)} → {c('gap', lambda g: g > 0)} |")
O += ['', '| 超÷弱 | 中位 改前→改后 | 最高 改前→改后 |', '|---|---|---|']
for lab in ('输出位', '全部'):
    s, w = M['超强者', lab], M['弱者', lab]; O.append(f"| {lab} | {s['old'][0]/w['old'][0]:.2f} → {s['m'][0]/w['m'][0]:.2f} | {s['old'][1]/w['old'][1]:.2f} → {s['m'][1]/w['m'][1]:.2f} |")
sq = [r for r in P if r['a'] in SOLO]
O += ['', '单列、不进上面两表：' + '、'.join(f"{r['a']} {r['name']}（{r['tier']}）{r['old']} → {r['m']}" for r in sq)]
ch = [r for r in P if abs(r['m'] / r['old'] - 1) > .005]
O += ['', f'## 变了的 {len(ch)} 人', '', '| 档 | 角色 | 吃什么 | 改前 | 改后 | 范围 | 倍数 | 到下沿的几成 改前→改后 | 离边 | 最高招 |', '|---|---|---|---|---|---|---|---|---|---|']
for r in ch:
    d = RG[r['tier']][0]; O.append(f"| {r['tier']} | {r['a']} {r['name']} | {r['use']} | {r['old']} | **{r['m']}** | {r['lo']}～{r['hi']} | {r['m']/r['old']:.2f} | {r['old']/d*100:.0f}% → {r['m']/d*100:.0f}% | {r['gap'] or '范围内'} | {r['sk']} |")
O += ['', '## 有事件强制段的人（10 种子中位，万）', '', '| 角色 | 档 | 不算事件 改前→改后 | 算上事件 改前→改后 | 改后范围 | 出在哪招 | 上沿 |', '|---|---|---|---|---|---|---|']
for a in sorted(EV):
    md = lambda x: st.median(x.values()); q = [x for x in EVT[a] if x[2]]; sk1 = st.mode(x[2] for x in q) if q else None
    O.append(f"| {a} {OLD[a]['name']} | {OLD[a]['tier']} | {md(EVB[a][0]):.1f} → {md(EVB[a][1]):.1f} | {md(EV[a][0]):.1f} → **{md(EV[a][1]):.1f}** | {min(EV[a][1].values()):.1f}～{max(EV[a][1].values()):.1f} | {f'{sk1} ＋ ' + '、'.join(sorted({z for x in q if x[2] == sk1 for z in x[5]})) if sk1 else '没超过原峰值'} | {RG[OLD[a]['tier']][1]} |")
O += ['', '## 收口后逐种子（万）', '', '| 角色 | ' + ' | '.join(f'种子{s}' for s in range(1, 11)) + ' | 中位 |', '|---' * 12 + '|']
for a in sorted(CUT):
    O.append(f"| {a} {OLD[a]['name']} | " + ' | '.join(f'{CUT[a][s][0]:.0f}' for s in sorted(CUT[a])) + f" | **{st.median(x[0] for x in CUT[a].values()):.1f}** |")
    if a == 149:
        O.append('| 　手动单招最高 | ' + ' | '.join(f'{CUT[a][s][3]:.0f}' for s in sorted(CUT[a])) + f" | {st.median(x[3] for x in CUT[a].values()):.1f} |")
        for k, n in ((9964, '民工三连'), (9965, '吹风磁暴'), (9966, '辅助三连'), (9967, '钢琴卡')):
            O.append(f'| 　{k} {n} | ' + ' | '.join(f'{CUT[a][s][2].get(k, 0):.0f}' for s in sorted(CUT[a])) + f" | {st.median(x[2].get(k, 0) for x in CUT[a].values()):.1f} |")
O += ['', '## 吃副属性但最高招没变的', '', '、'.join(f"{r['a']} {r['name']}" for r in P if r['use'] and r not in ch), '', '## 改后高于上沿的', '', '、'.join(f"{r['a']} {r['name']} {r['old']}→{r['m']}" for r in P if r['gap'] > 0)]
open(H + '/汇总_输出.md', 'w').write('\n'.join(O) + '\n')
