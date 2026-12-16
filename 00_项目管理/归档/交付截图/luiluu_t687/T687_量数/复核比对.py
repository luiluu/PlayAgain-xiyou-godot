#!/usr/bin/env python3
"""T687：正式码（CAP_NINE 关、SECRET_CAP 开）复跑的 full_uncap 五档，与量数时（整个 CAP_NINE 关、秘籍封顶也一起放开）逐场比。"""
import json, os
H = os.path.dirname(os.path.abspath(__file__))
def rows(f):
    d = json.load(open(f))
    for k in ('rows', 'runs', 'fights', 'battles'):
        if isinstance(d, dict) and isinstance(d.get(k), list):
            return d[k]
    return d if isinstance(d, list) else []
for t in 'XABCD':
    a, b = (os.path.join(H, p, f'full_uncap_{t}.json') for p in ('五档', '复核_正式码'))
    if not os.path.exists(b):
        print(t, '缺'); continue
    A, B = rows(a), rows(b)
    diff = [(x, y) for x, y in zip(A, B) if x != y]
    print(t, '场', len(A), len(B), '逐场不同', len(diff))
    for x, y in diff[:3]:
        print('   ', {k: (x.get(k), y.get(k)) for k in x if x.get(k) != y.get(k) and not isinstance(x.get(k), (dict, list))})
