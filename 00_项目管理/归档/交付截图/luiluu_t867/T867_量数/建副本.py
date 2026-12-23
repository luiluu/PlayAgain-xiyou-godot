#!/usr/bin/env python3
"""T867：在 /private/tmp/t867 建两份工程副本（APFS 克隆，不占多少盘），只用来量数。
old＝T826 前 aa4bc9a87 的工程；act＝现行 main 把 T826（合并 479022378）整单退掉：代码三方合并自动退，
skill_rework.json 按行换回旧值（105 行加 tune 里 T826 动过的行，先核过现行值就是 T826 写的值）。t867_* 探针两份都带现行版。"""
import copy, json, shutil, subprocess, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[5]
REL = '03_再刷重制_Godot/01_Godot工程'
SR = REL + '/modes/xiyou/tianqi_data/skill_rework.json'
OUT = Path(sys.argv[1] if len(sys.argv) > 1 else '/private/tmp/t867')
M, T826, T826P = 'eaa824b42d6af4aec36a9d1a61de2256e951ab6b', '479022378998e2a1bc9f89889d80d9d8641f5011', '53ac265d1f0926d46fa2a592611d875fefb26176'
git = lambda *a, ok=(0,): (lambda p: p.stdout if p.returncode in ok else (_ for _ in ()).throw(RuntimeError(p.stderr)))(subprocess.run(['git', '-C', str(ROOT), '-c', 'core.quotepath=false', *a], capture_output=True))
def sync(dest, tree):
    for p in filter(None, git('diff', '--name-only', '-z', tree, M, '--', REL).decode().split('\0')):
        out = dest / Path(p).relative_to(REL)
        r = subprocess.run(['git', '-C', str(ROOT), 'show', f'{tree}:{p}'], capture_output=True)
        if r.returncode == 0:
            out.parent.mkdir(parents=True, exist_ok=True); out.write_bytes(r.stdout)
        elif out.exists():
            out.unlink()
def main():
    OUT.mkdir(exist_ok=True)
    m = M
    tree = git('merge-tree', '--write-tree', '--merge-base=' + T826, m, T826P, ok=(0, 1)).decode().split('\n')[0]
    for name, t in (('old', 'aa4bc9a87be95476b6e2cb4eeb7b7d3f52075ce4'), ('act', tree)):
        d = OUT / name
        if d.exists(): shutil.rmtree(d)
        subprocess.run((['cp', '-cR'] if sys.platform == 'darwin' else ['cp', '-a']) + [str(ROOT / REL), str(d)], check=True)
        sync(d, t)
    g = lambda r: json.loads(git('show', f'{r}:{SR}'))
    x, y, h = g(T826P), g(T826), g(m)
    n = 0
    def back(a, b, c):
        nonlocal n
        for k in set(a) | set(b):
            if a.get(k) != b.get(k):
                assert c.get(k) == b.get(k), k
                n += 1
                if k in a: c[k] = copy.deepcopy(a[k])
                else: c.pop(k, None)
    for sec in ('actors', 'skills', 'states', 'gear'): back(x[sec], y[sec], h[sec])
    for t in y['tune']:
        for sec in y['tune'][t]:
            if isinstance(y['tune'][t][sec], dict): back(x['tune'][t].get(sec, {}), y['tune'][t][sec], h['tune'][t][sec])
    (OUT / 'act/modes/xiyou/tianqi_data/skill_rework.json').write_text(json.dumps(h, ensure_ascii=False, indent=1))
    print('换回', n, '行')
main()
