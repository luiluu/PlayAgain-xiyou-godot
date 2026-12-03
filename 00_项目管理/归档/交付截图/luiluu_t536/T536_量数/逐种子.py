#!/usr/bin/env python3
"""T536 逐种子：每格 × 四态 × 种子 1～3 的胜／场、回合中位、每回合实承合计、随机·固定两路实承比（没它÷有它）"""
import sys, statistics as st, importlib.util
spec = importlib.util.spec_from_file_location('h', __file__.replace('逐种子.py', '抗性矩阵汇总.py')); h = importlib.util.module_from_spec(spec); spec.loader.exec_module(h)
e = sys.argv[1]; dirs = sys.argv[2:6]; L = ['r0f0', 'r1f0', 'r0f1', 'r1f1']
agg = {}
for l, d in zip(L, dirs):
    for tpl, f, key, c in h.cases(d):
        if c.get('aborted'):
            continue
        a = agg.setdefault((key, c['seed'], l), {'w': 0, 'n': 0, 't': [], 'pt': 0.0})
        a['n'] += 1; a['w'] += 1 if c['won'] else 0; a['t'].append(c['turns'])
        a['pt'] += sum(c.get('taken', {}).values()) / max(1, c['turns'])
print(f'| 格子 | 种子 | ' + ' | '.join(f'{l} 胜/场·回合中位' for l in L) + ' | 随机·空 | 随机·满 | 固定·空 | 固定·满 |')
print('|---' * 10 + '|')
for key, sd in sorted({(k, s) for k, s, _ in agg}, key=lambda x: (h.order(x[0]), x[1])):
    g = {l: agg.get((key, sd, l)) for l in L}
    if any(v is None for v in g.values()):
        continue
    r = lambda a, b: f"{g[a]['pt'] / g[b]['pt']:.3f}" if g[b]['pt'] > 0 else '—'
    print(f'| {key} | {sd} | ' + ' | '.join(f"{g[l]['w']}/{g[l]['n']}·{st.median(g[l]['t']):g}" for l in L)
          + f" | {r('r0f0','r1f0')} | {r('r0f1','r1f1')} | {r('r0f0','r0f1')} | {r('r1f0','r1f1')} |")
