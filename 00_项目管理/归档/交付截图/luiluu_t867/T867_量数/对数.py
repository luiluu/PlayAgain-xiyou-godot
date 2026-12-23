#!/usr/bin/env python3
"""T867：云端附件和本机同名批逐位比（中文字段去掉、耗时不比）。用法：对数.py <附件目录>"""
import glob, json, os, re, sys
H = os.path.dirname(os.path.abspath(__file__)); C = re.compile('[\u3000-\u9fff]')
def cl(x):
    if isinstance(x, dict): return {k: cl(v) for k, v in x.items() if k != 'ms' and not C.search(k) and not (isinstance(v, str) and C.search(v))}
    if isinstance(x, list): return [cl(v) for v in x if not (isinstance(v, str) and C.search(v))]
    return x
def diff(a, b, p, o):
    if isinstance(a, dict) and isinstance(b, dict):
        for k in set(a) | set(b): diff(a.get(k), b.get(k), p + '.' + k, o)
    elif isinstance(a, list) and isinstance(b, list) and len(a) == len(b):
        for i, (x, y) in enumerate(zip(a, b)): diff(x, y, p + f'[{i}]', o)
    elif a != b: o.append((p, a, b))
def count(x): return sum(map(count, x.values())) if isinstance(x, dict) else sum(map(count, x)) if isinstance(x, list) else 1
jobs = {l.split('\t')[0]: l.split('\t')[1] for l in open(H + '/jobs.txt')}
rd = lambda f: [json.loads(l) for l in open(f)] if f.endswith('l') else json.load(open(f))
for f in sorted(glob.glob(sys.argv[1] + '/**/*.json*', recursive=True)):
    n, e = os.path.basename(f).split('.'); l = f'{H}/{jobs[n]}.{e}'
    if not os.path.exists(l): continue
    a, b = cl(rd(l)), cl(rd(f))
    if e == 'jsonl':
        ks = {r['key'] for r in a} & {r['key'] for r in b}
        a, b = [sorted((r for r in x if r['key'] in ks), key=lambda r: r['key']) for x in (a, b)]
    o = []; diff(a, b, '', o)
    print(n, '比了', count(a), '个值，不同', len(o), o[:4])
