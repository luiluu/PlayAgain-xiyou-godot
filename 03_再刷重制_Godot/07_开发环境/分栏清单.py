#!/usr/bin/env python3
"""T1017 返修1：调怪后总验收要跑的深渊、七印、塔外首领全集，展开成云端命令。只出清单和命令，不自己发。

  python3 07_开发环境/分栏清单.py                      各类多少战斗、多少作业、估多久
  python3 07_开发环境/分栏清单.py --cmd seal           打印这一类的命令（一批 60 格），并把「格 → 战斗键、档位、名字」存到 04_验证/本地结果/分栏清单_<类>.json，收数时按它拆表
  python3 07_开发环境/分栏清单.py --cmd deep --try 2   只出头两格、一个种子、一场，本机验通用

战斗从 战斗入口.py（真能碰到的）和 战斗清单_现值.csv（档位、类别）取交集，同一个键只算一次；七印只取末场。
从简：角色突破那几场只按普通开战算，没跑它们自己的准备；要当真入口的结论前，先照 real_entry.gd 的办法补一条。
"""
import argparse
import csv
import json
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import 调怪验场 as TUNE  # noqa: E402

ROOT = HERE.parent
SKIP = ('木桩', '大厅', '守层者', '七印', '心魔', '天启骑士')   # 这几类别的命令量
CN = {'deep': '深渊', 'seal': '七印', 'outer': '塔外首领'}
SHARDS, BATCH, N, SEEDS = 12, 60, 10, '1-3'


def battles():
    """{类: {战斗键: {f, arg, tier, name}}}"""
    entry = TUNE.load_mod('entry', ROOT / '03_转换工具/启封调怪/战斗入口.py').Entry()
    jobs = {j['key']: j for j in entry.jobs()}
    out = {t: {} for t in CN}
    with (ROOT / '00_设计/启封调怪/战斗清单_现值.csv').open(encoding='utf-8-sig') as fh:
        for r in csv.DictReader(fh):
            f, k, kind, tier = int(r['层']), r['战斗'], r['类别'], r['档位']
            if k not in jobs:
                continue
            j, sp = jobs[k], jobs[k].get('special', {})
            if sp.get('kind') == 'qiyin' and sp['boss']:
                tag = 'seal'
            elif kind in SKIP:
                continue
            elif f >= 6 and (tier == '深渊' or kind == '深渊' and tier in ('首领', '前所未见', '天外首领')):
                tag = 'deep'
            elif f >= 21 and tier in ('首领', '前所未见', '天外首领', '稀有'):
                tag = 'outer'
            else:
                continue
            if sp.get('kind') not in (None, 'dragon', 'qiyin'):
                raise SystemExit('%s 要特别准备（%s），分栏台子还不会，先补 tune_field.gd' % (k, sp['kind']))
            arg = '%d.%d.%d' % (j['troop'], j['map'], max(j['prog'], f)) + {'qiyin': '.%s.1' % sp.get('seal'), 'dragon': '.dragon'}.get(sp.get('kind'), '')
            out[tag][k] = {'f': f, 'arg': arg, 'tier': tier, 'kind': kind}
    for k in {**out['deep'], **out['seal']}:
        out['outer'].pop(k, None)
    return out


def cells_of(group):
    return {'co_%d_%s_%s_0' % (x['f'], d, x['arg']): {'key': k, 'diff': d, **x} for k, x in group.items() for d in TUNE.DIFF}


def minutes(jobs, sec):
    """每作业 N 场、每场 sec 秒；12 片、每片并 3、云端单条是本机 1.3 倍，另加本机和云端各两条对照"""
    one = N * sec / 60
    return 10 + (3.3 + 1.3 * math.ceil(jobs / (SHARDS * 3))) * one


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--cmd', choices=list(CN))
    ap.add_argument('--try', dest='few', type=int, default=0)
    a = ap.parse_args(argv)
    groups = battles()
    if not a.cmd:
        for t, g in groups.items():
            jobs = len(cells_of(g)) * 3
            sizes = [min(BATCH, len(cells_of(g)) - i) * 3 for i in range(0, len(cells_of(g)), BATCH)]
            print('%s：%d 场战斗 × %d 档 × 3 种子＝%d 作业（每格 %d 场），分 %d 批，约 %.0f～%.0f 分钟' % (
                CN[t], len(g), len(TUNE.DIFF), jobs, 3 * N, len(sizes), sum(minutes(n, 10) for n in sizes), sum(minutes(n, 53) for n in sizes)))
        return 0
    cells = cells_of(groups[a.cmd])
    names = list(cells)
    if a.few:
        for c in names[:a.few]:
            print('python3 占槽.py --label columns -- ./godot --headless --audio-driver Dummy --path ../01_Godot工程 -s res://tests/test_main_loop.gd res://tests/virtual_player/tune_field.tscn -- --cell=%s --n=1 --seed=1 --out=/tmp/%s.json' % (c, c))
        return 0
    out = ROOT.parent / '04_验证/本地结果' / ('分栏清单_%s.json' % a.cmd)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(cells, ensure_ascii=False, indent=1), encoding='utf-8')
    for i in range(0, len(names), BATCH):
        print('python3 云端量数.py run tests/virtual_player/tune_field.tscn --name col-%s-%d --seeds %s --shards %d --wait 20000 --each cell=%s -- --cell={cell} --n=%d' % (
            a.cmd, i // BATCH, SEEDS, SHARDS, ','.join(names[i:i + BATCH]), N))
    print('# %d 格，对应表：%s' % (len(names), out.relative_to(ROOT.parent)))
    return 0


if __name__ == '__main__':
    sys.exit(main())
