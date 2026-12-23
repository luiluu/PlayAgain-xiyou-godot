#!/usr/bin/env python3
"""T867 跑批器：queue.py jobs.txt [同时几个=2] [每条时限秒=5400]。每行 名字\t输出前缀\t工程(now|old|act)\t场景\t参数…
全部走 占槽.py。跑成（首领台日志有 T867_BOSS_DONE；峰值 json 能读且有行）才写 .done；没跑成的末尾再试一次。断了重跑同一条命令接着来。"""
import json, os, pathlib, signal, subprocess, sys, tempfile, time
H = pathlib.Path(__file__).resolve().parent
R = H.parents[4] / '03_再刷重制_Godot'
P = {'now': R / '01_Godot工程', 'old': pathlib.Path('/private/tmp/t867/old'), 'act': pathlib.Path('/private/tmp/t867/act')}
jobs = [l.rstrip('\n').split('\t') for l in open(H / sys.argv[1]) if l.strip() and l[0] != '#']
N = int(sys.argv[2]) if len(sys.argv) > 2 else 2
LIM = int(sys.argv[3]) if len(sys.argv) > 3 else 5400
NEED = ['--tier=all', '--book-build=lianyu', '--noisy', '--force-all-tiers', '--cap-nine=0']
for j in jobs:
    if 'peak_probe' in j[3]: assert all(c in j for c in NEED), j[0]
def good(j):
    pre = H / j[1]
    if 'boss' in j[3]: return 'T867_BOSS_DONE' in pre.with_name(pre.name + '.log').read_text(errors='ignore')
    try: return bool(json.load(open(str(pre) + '.json')).get('rows') or json.load(open(str(pre) + '.json')).get('seeds'))
    except Exception: return False
run, tries = {}, {}
def stop(*_):
    for p, _ in run.values(): os.killpg(p.pid, signal.SIGTERM)
    sys.exit(143)
signal.signal(signal.SIGTERM, stop)
todo = [j for j in jobs if not (H / (j[1] + '.done')).exists()]
say = lambda *a: print(time.strftime('%m-%d %H:%M:%S'), *a, flush=True)
while todo or run:
    for n, (p, j) in list(run.items()):
        if p.poll() is None: continue
        del run[n]
        ok = good(j)
        if ok: (H / (j[1] + '.done')).write_text(str(p.returncode))
        elif tries[n] < 2: todo.append(j)
        say('DONE' if ok else 'BAD', n, 'exit', p.returncode, '剩', len(todo))
    while todo and len(run) < N:
        j = todo.pop(0); n, pre, proj, scene, *a = j
        (H / pre).parent.mkdir(parents=True, exist_ok=True)
        a = [x.replace('{OUT}', str(H / pre)) for x in a]
        cmd = [sys.executable, str(R / '07_开发环境/占槽.py'), '--label', 'T867 ' + n, '--', '/usr/bin/perl', '-e', 'alarm shift; exec @ARGV or die', str(LIM),
               str(R / '07_开发环境/godot'), '--headless', '--audio-driver', 'Dummy', '--path', str(P[proj]), '-s', 'res://tests/test_main_loop.gd', scene, '--'] + a
        tries[n] = tries.get(n, 0) + 1
        run[n] = (subprocess.Popen(cmd, stdout=open(H / (pre + '.log'), 'w'), stderr=subprocess.STDOUT, start_new_session=True, env=dict(os.environ, HOME=tempfile.mkdtemp(prefix='t867h_'))), j)
        say('START', n)
    time.sleep(5)
say('ALL_DONE')
