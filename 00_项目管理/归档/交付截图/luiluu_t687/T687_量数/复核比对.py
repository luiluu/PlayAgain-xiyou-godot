#!/usr/bin/env python3
"""T687：正式码（CAP_NINE 关、SECRET_CAP 开）复跑的 full_uncap 五档，与量数时（整个 CAP_NINE 关、秘籍封顶也一起放开）逐场比。每支队种子 1 的 33 层＋35 层四线（配装定了秘籍就定了，和种子无关）；另比首跑停掉前的日志行。"""
import json, os
H = os.path.dirname(os.path.abspath(__file__))
def cases(f):
    d = json.load(open(f))['results']; o = {}
    for t, v in d.items():
        for fl, fv in v['floors'].items():
            for c in fv['cases']: o[fl, c['team_idx'], c['seed'], c['line']] = c
    return o
def lines(f): return [l.strip() for l in open(f, errors='ignore') if l.startswith('T687_CASE')] if os.path.exists(f) else []
for t in 'XABCD':
    a, b = (os.path.join(H, p, f'full_uncap_{t}') for p in ('五档', '复核_正式码'))
    if os.path.exists(b + '.json'):
        A, B = cases(a + '.json'), cases(b + '.json')
        ks = sorted(k for k in B if k in A); df = [k for k in ks if A.get(k) != B.get(k)]
        print(t, f'同层同队同种子同线 {len(ks)} 场（33 层按场次轮线，线对不上的 {len(B) - len(ks)} 场不比），逐字段不同 {len(df)} 场', df[:5])
        r = [sum(B[k]['dealt'].values()) / max(1, sum(A[k]['dealt'].values())) for k in df if k in A and k in B]
        if r: print('   打掉的血 正式÷量数：', min(r), max(r))
    if True:
        A, B = lines(a + '.log'), lines(os.path.join(H, '复核_正式码/首跑部分', f'full_uncap_{t}.log'))
        print(t, f'  首跑停掉前：已跑 {len(B)} 场，其中和量数时不同 {sum(x not in A for x in B)} 场')
