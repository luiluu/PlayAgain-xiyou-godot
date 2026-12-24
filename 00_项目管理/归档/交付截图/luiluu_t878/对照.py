#!/usr/bin/env python3
"""T878 改前改后对照：同角色同层同种子配对，比每回合出伤（几何均）。用法：对照.py <merged.json>… [--seeds 逐种子]"""
import collections, json, math, os, statistics as st, sys
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '汇总.py')).read().split('def stat')[0])
D = collections.defaultdict(dict)
for r in rows: D[(r['actor'], r['floor'], r['seed'])][r['ai']] = r
V = [v for v in dict.fromkeys(r['ai'] for r in rows) if v != 'off']
sup = lambda r: sum(p[3] in ('buff', 'heal') for p in r['picks']) / max(1, len(r['picks']))
rate = lambda r, k: max(1, r[k]) / r['turns']
geo = lambda l: math.exp(st.mean(l))
se = lambda l: st.stdev(l) / len(l) ** .5 if len(l) > 1 else 0
for v in V:
    print('==', v); allv = []
    for a in dict.fromkeys(k[0] for k in D):
        P = [(k, d['off'], d[v]) for k, d in sorted(D.items()) if k[0] == a and 'off' in d and v in d]
        t = [math.log(rate(n, 'team') / rate(o, 'team')) for _, o, n in P]; w = [math.log(rate(n, 'own') / rate(o, 'own')) for _, o, n in P]
        allv += t
        print('%d\t%s\t场%d\t胜%d→%d\t回合%.1f→%.1f\t全队%.2f（±%.0f%%）\t本人%.2f\t辅助回合%.0f%%→%.0f%%\t倒%d→%d' % (a, name(a), len(P), sum(o['won'] for _, o, _ in P), sum(n['won'] for _, _, n in P),
            st.mean(o['turns'] for _, o, _ in P), st.mean(n['turns'] for _, _, n in P), geo(t), 100 * se(t), geo(w), 100 * st.mean(sup(o) for _, o, _ in P), 100 * st.mean(sup(n) for _, _, n in P), sum(o['falls'] for _, o, _ in P), sum(n['falls'] for _, _, n in P)))
        if '--seeds' in sys.argv:
            print('\t逐种子（层/种子 全队倍数）', ' '.join('%d/%d %.2f' % (k[1], k[2], math.exp(x)) for (k, _, _), x in zip(P, t)))
    print('合计 全队%.3f ±%.1f%%（%d 场）' % (geo(allv), 100 * se(allv), len(allv)))
