#!/usr/bin/env python3
"""T867 云端用。plan <试|全>：打印分片矩阵；run <工程> <条目,条目…>：按 jobs.txt 跑这几条，同时 3 个，结果去掉中文字段写 out/。"""
import json, os, pathlib, re, subprocess, sys, time
H = pathlib.Path(__file__).resolve().parent
R = H.parents[4] / '03_再刷重制_Godot'
P = {'now': R / '01_Godot工程', 'old': pathlib.Path('/tmp/t867/old'), 'act': pathlib.Path('/tmp/t867/act')}
J = {j[0]: j for j in (l.rstrip('\n').split('\t') for t in ('jobs.txt', 'jobs_补.txt', 'jobs_三敌.txt') for l in open(H / t) if l.strip())}
def cost(j):  # 粗估分钟，只用来分片
    if 'boss' not in j[3]: return 8 if j[0].startswith('pk') else 2 if j[0][:2] in ('x_', 'y_') and 'peak' in j[3] else 12
    if j[0].startswith('smoke'): return 1
    a = {x.split('=')[0]: x.split('=')[1] for x in j[4:] if '=' in x}
    n = len(a.get('--actors', a.get('--teams', '')).split(',')) * (int(a['--seeds'][-1]))
    return n * (3.0 if a['--max-turns'] == '25' else 1.6)
def plan(kind):
    if kind == '试':
        g = [('now', ['pk1o0', 'pk1o1']), ('all', ['smoke_act', 'smoke_armor', 'smoke_old'])]
    else:
        left = [j for n, j in J.items() if not n.startswith('smoke') and (n[:2] if n[:2] in ('x_', 'y_') else '') == {'补': 'x_', '三敌': 'y_'}.get(kind, '')]
        g, tot = [], sum(map(cost, left)); per = tot / (12 if kind == '补' else 18 if kind == '三敌' else 20)
        for pr in ('now', 'old', 'act'):
            js = sorted((j for j in left if j[2] == pr), key=cost, reverse=True)
            k = max(1, round(sum(map(cost, js)) / per)); b = [[0, []] for _ in range(k)]
            for j in js:
                m = min(b, key=lambda x: x[0]); m[0] += cost(j); m[1].append(j[0])
            g += [(pr, x[1]) for x in b]
    print(json.dumps({'include': [{'shard': i, 'proj': p, 'jobs': ','.join(x)} for i, (p, x) in enumerate(g)]}))
CJK = re.compile('[\u3000-\u9fff]')
def clean(x):
    if isinstance(x, dict): return {k: clean(v) for k, v in x.items() if not CJK.search(k) and not (isinstance(v, str) and CJK.search(v))}
    if isinstance(x, list): return [clean(v) for v in x if not (isinstance(v, str) and CJK.search(v))]
    return x
def run(names):
    raw, out = pathlib.Path('/tmp/raw'), pathlib.Path('/tmp/out'); raw.mkdir(exist_ok=True); out.mkdir(exist_ok=True)
    todo, live, bad = [J[n] for n in names], {}, 0
    while todo or live:
        for n, (p, j, t) in list(live.items()):
            if p.poll() is None: continue
            del live[n]; log = (raw / (n + '.log')).read_text(errors='ignore'); ok = False
            for f in raw.glob(n + '.json*'):
                try:
                    if f.suffix == '.json': d = json.load(open(f)); ok = bool(d.get('rows') or d.get('seeds')); s = json.dumps(clean(d))
                    else: ok = 'T867_BOSS_DONE' in log; s = '\n'.join(json.dumps(clean(json.loads(l))) for l in open(f) if l.strip()) + '\n'
                    (out / f.name).write_text(s)
                except Exception as e: print(n, type(e).__name__)
            e = [l[:160] for l in log.split('\n') if l.startswith(('SCRIPT ERROR', 'ERROR'))]
            print(n, 'ok' if ok else 'BAD', p.returncode, round(time.time() - t), 'err', len(e), flush=True); bad += not ok
            for l in e[:3]: print('  ', CJK.sub('', l), flush=True)
        while todo and len(live) < 3:
            j = todo.pop(0); n = j[0]
            home = raw / ('h_' + n); home.mkdir(exist_ok=True)
            a = [x.replace('{OUT}', str(raw / n)) for x in j[4:]]
            cmd = [os.environ['GODOT'], '--headless', '--audio-driver', 'Dummy', '--path', str(P[j[2]]), '-s', 'res://tests/test_main_loop.gd', j[3], '--'] + a
            live[n] = (subprocess.Popen(['timeout', '9000'] + cmd, stdout=open(raw / (n + '.log'), 'w'), stderr=subprocess.STDOUT, env=dict(os.environ, HOME=str(home))), j, time.time())
        time.sleep(2)
    sys.exit(bool(bad))
plan(sys.argv[2]) if sys.argv[1] == 'plan' else run(sys.argv[2].split(','))
