#!/usr/bin/env python3
"""T878 最终对照补算：同阵容去重、去掉一个「层/种子」格子、误差按「层×种子」成组算（同格子里各队共用敌人和随机流，不独立）。
用法：去极端局.py <merged.json> [--drop 31/12]"""
import collections, json, math, os, statistics as st, sys
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '汇总.py')).read().split('def stat')[0].replace("sys.argv[1:]", "sys.argv[1:2]"))
drop = {tuple(map(int, sys.argv[sys.argv.index('--drop') + 1].split('/')))} if '--drop' in sys.argv else set()
rows = [r for r in rows if 152 not in r['field']]  # 徐凤年 9987～9994 本该是被动却能主动放（T895），含徐凤年的场剔除
D = collections.defaultdict(dict); who = collections.defaultdict(list)
for r in rows:
    f = tuple(sorted(r['field'])) + ((r['actor'],) if r['actor'] > 99000 else ())
    if r['actor'] not in who[f]: who[f].append(r['actor'])
    D[(f, r['floor'], r['seed'])][r['ai']] = r
v = next(r['ai'] for r in rows if r['ai'] != 'off')
rate = lambda r: max(1, r['team']) / r['turns']
L = {k: math.log(rate(d[v]) / rate(d['off'])) for k, d in D.items() if k[1:] not in drop}
def show(n, l, g):
    c = collections.defaultdict(list)
    for x, k in zip(l, g): c[k].append(x)
    m = [st.mean(x) for x in c.values()]
    print('%s\t%.3f\t±%.1f%%（%d 场 %d 组）' % (n, math.exp(st.mean(l)), 100 * st.stdev(m) / len(m) ** .5, len(l), len(m)))
show('合计', list(L.values()), [k[1:] for k in L])
for f in sorted({k[1] for k in L}): show('%d层' % f, [x for k, x in L.items() if k[1] == f], [k[1:] for k in L if k[1] == f])
for t, a in who.items(): show('/'.join(name(i) for i in a), [x for k, x in L.items() if k[0] == t], [k[1:] for k in L if k[0] == t])
