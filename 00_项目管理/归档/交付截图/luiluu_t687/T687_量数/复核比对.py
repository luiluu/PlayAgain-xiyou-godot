#!/usr/bin/env python3
"""T687：正式码（CAP_NINE 关、SECRET_CAP 开）复跑的 full_uncap 五档，与量数时（整个 CAP_NINE 关、秘籍封顶也一起放开）逐场比。没跑完的档从日志的 T687_CASE 行比。"""
import json, os
H = os.path.dirname(os.path.abspath(__file__))
def cases(f):
    d = json.load(open(f))['results']; o = {}
    for t, v in d.items():
        for fl, fv in v['floors'].items():
            for i, c in enumerate(fv['cases']): o[t, fl, i] = c
    return o
def lines(f): return [l.strip() for l in open(f, errors='ignore') if l.startswith('T687_CASE')] if os.path.exists(f) else []
for t in 'XABCD':
    a, b = (os.path.join(H, p, f'full_uncap_{t}') for p in ('五档', '复核_正式码'))
    if os.path.exists(b + '.json'):
        A, B = cases(a + '.json'), cases(b + '.json')
        ks = sorted(set(A) | set(B)); df = [k for k in ks if A.get(k) != B.get(k)]
        st = [k for k in ks if (A[k]['lost'], A[k]['turns']) != (B[k]['lost'], B[k]['turns'])] if not set(A) ^ set(B) and 'turns' in next(iter(A.values())) else '—'
        print(t, f'{len(ks)} 场，逐字段不同 {len(df)} 场，胜负或回合不同', st if isinstance(st, str) else len(st), df[:5])
        r = [sum(B[k]['dealt'].values()) / max(1, sum(A[k]['dealt'].values())) for k in df if k in A and k in B]
        if r: print('   打掉的血 正式÷量数：', min(r), max(r))
    else:
        A, B = lines(a + '.log'), lines(b + '.log')
        print(t, f'没跑完：已跑 {len(B)} 场，其中和量数时不同 {sum(x not in A for x in B)} 场')
