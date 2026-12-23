#!/usr/bin/env python3
"""T870 云端用（改自 T867 同名脚本，只留现行工程和峰值）。plan <试|全>：打印分片矩阵；run <工程> <条目,条目…>：按 jobs.txt 跑这几条，同时 3 个，结果去掉中文字段写 out/。"""
import json, os, pathlib, re, subprocess, sys, time
H = pathlib.Path(__file__).resolve().parent
R = H.parents[4] / '03_再刷重制_Godot'
P = {'now': R / '01_Godot工程'}
J = {j[0]: j for j in (l.rstrip('\n').split('\t') for l in open(H / 'jobs.txt') if l.strip())}
def plan(kind):
    if kind == '试': g = [['pk1o0', 'pk1o1'], ['pk1o2', 'pk1m0']]
    elif kind == '补': g = [x for x in ([n for n in J if n.startswith(('ev1', 'fx'))][i::12] for i in range(12)) if x]
    elif kind == '收': g = [x for x in ([n for n in J if n.startswith('cu')][i::10] for i in range(10)) if x]
    elif kind == '疾': g = [x for x in ([n for n in J if n.startswith('cu49s')][i::5] for i in range(5)) if x]
    elif kind == '人': g = [x for x in ([n for n in J if n.startswith('eq')][i::16] for i in range(16)) if x]
    else:
        js = [n for n in J if n.startswith('tj_')] + [n for n in J if n.startswith('pk')]; g = [js[i::20] for i in range(20)]
    print(json.dumps({'include': [{'shard': i, 'jobs': ','.join(x)} for i, x in enumerate(g)]}))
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
                    else: continue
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
