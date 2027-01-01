"""启封量基准：云端跑标准靶（baseline_dps --base），再把逐种子结果合成 调怪表.py --base 吃的基准线。

  python3 量基准.py run --name base-try --floors 22 --diffs jianxian --seeds 1-2 --shards 2
  python3 量基准.py merge 04_验证/本地结果/云端量数/base-try/merged.json --out /tmp/基准线.json

run 只是替你拼 云端量数.py 的命令，缺省就是设计稿 5.2 的 18 层 × 五档 × 3 种子（270 条）；返回码照它。
merge 会拦：冻结点（K、代码、数据、开关、建档来源）不一致、有报错的格、直伤拆不开的格。没凑齐 18 层 × 五档 × 3 种子的，
kind 写成「试跑」，出的表文件名和表头都带着，不能拿去定数。"""
import argparse
import json
import statistics as stat
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / '07_开发环境'))
import 重量字段表 as SPEC

DIFF = ['xunchang', 'jianxian', 'jiusi', 'lianyu', 'zhengdao']
SEGS = [(1, 5), (6, 11), (12, 18), (19, 25), (26, 30), (31, 36)]
ANCHORS = [1, 5, 6, 11, 12, 18, 19, 22, 25, 26, 29, 30, 31, 32, 33, 34, 35, 36]
SEEDS = 3
BIAS = 10  # 段比和本层直接量的比差超过 10 个百分点就单列


KITS = ('snapshot', 'ladder_v0.3')  # 能拿去定数的建档：虚拟玩家存档、进度标尺正式建档器（ladder_build.gd 的 KIT）


def geo(a, b, t):
    """两锚点之间每层乘同一个比例；有一头不是正数就改线性。返回 (值, 是否改了线性)"""
    if a > 0 and b > 0:
        return a * (b / a) ** t, False
    return a + (b - a) * t, True


def blend(x, y, t):
    lin = False

    def g(a, b):
        nonlocal lin
        v, l = geo(float(a), float(b), t)
        lin = lin or l
        return round(v)
    out = {'H': g(x['H'], y['H']), 'E': g(x['E'], y['E']), 'S': g(x['S'], y['S']), 'L': g(x['L'], y['L']),
           'G': {n: g(x['G'][n], y['G'][n]) for n in x['G']}, 'A': {k: g(x['A'][k], y['A'][k]) for k in ('atk', 'mat')},
           'team': x['team'] if t < 0.5 else y['team']}  # 逐人参照不插值，用近的那个锚点整队
    return out, lin


def cell(rows):
    """一层一档的几个种子 → 一份：各项取中位，参考队用合计生命居中的那支"""
    rows = sorted(rows, key=lambda r: (r['E'], r['seed']))
    mid = lambda f: round(stat.median(f(r) for r in rows))
    return {'H': mid(lambda r: r['H']), 'E': mid(lambda r: r['E']), 'S': mid(lambda r: r['S']), 'L': mid(lambda r: r['L']),
            'G': {n: mid(lambda r: r['G'][n]) for n in rows[0]['G']}, 'A': {k: mid(lambda r: r['A'][k]) for k in ('atk', 'mat')},
            'team': rows[(len(rows) - 1) // 2]['team']}


def merge(docs):
    freeze, cells, raw, notes = None, {}, [], []
    for name, d in docs:
        if d.get('errors'):
            raise SystemExit('%s 量的时候报错：%s' % (name, d['errors'][:3]))
        if freeze is None:
            freeze = d['freeze']
        elif d['freeze'] != freeze:
            raise SystemExit('%s 的冻结点和前面不一样，不能混：%s' % (name, [k for k in freeze if freeze[k] != d['freeze'].get(k)]))
        for r in d['rows']:
            why = SPEC.stand_problem(r, 'on')
            if why:
                raise SystemExit('%s：%d 层 %s 种子 %d：%s' % (name, r['floor'], r['diff'], r['seed'], why))
            if not r['split_ok']:
                raise SystemExit('%s：%d 层 %s 种子 %d 的直伤拆不开（两遍行动对不上），先查' % (name, r['floor'], r['diff'], r['seed']))
            if r['H'] <= 0 or sorted(r['G']) != ['2', '3', '4', '5']:
                raise SystemExit('%s：%d 层 %s 种子 %d 没量全 1～5 只靶' % (name, r['floor'], r['diff'], r['seed']))
            cells.setdefault((r['floor'], r['diff']), []).append(r)
            raw.append({k: r[k] for k in ('floor', 'diff', 'seed', 'team_idx', 'H', 'E', 'G', 'A', 'S', 'L', 'a_fill')} | {'read_hp': round(r['per_foes']['1']['read_hp']), 'dot': round(r['per_foes']['1']['dot'])})
            if r['a_fill']:
                notes.append('%d 层 %s 种子 %d：没有%s输出位，借了另一侧' % (r['floor'], r['diff'], r['seed'], {'atk': '物理', 'mat': '魔法', 'both': '任何'}[r['a_fill']]))
    if not cells:
        raise SystemExit('一格都没有')
    full = all(len({r['seed'] for r in cells.get((f, d), [])}) >= SEEDS for f in ANCHORS for d in DIFF)
    at = {k: cell(v) for k, v in cells.items()}
    base = {}
    for d in DIFF:
        fl = sorted(f for f, x in at if x == d)
        for a, b in SEGS:
            seg = [f for f in fl if a <= f <= b]  # 只在段内插，不跨段
            for f in range(a, b + 1):
                if not seg:
                    continue
                lo, hi = max((x for x in seg if x <= f), default=seg[0]), min((x for x in seg if x >= f), default=seg[-1])
                if lo >= hi:
                    v, lin = at[lo, d], False
                else:
                    v, lin = blend(at[lo, d], at[hi, d], (f - lo) / (hi - lo))
                if lin:
                    notes.append('%d 层 %s：有一侧是 0，改了线性插值' % (f, d))
                if f not in (lo, hi) and lo == hi:
                    notes.append('%d 层 %s：段内只有一个锚点，直接沿用 %d 层' % (f, d, lo))
                base.setdefault(str(f), {})[d] = v
    diff, bias = {'Q': {}, 'R': {}}, []
    for col, key in (('Q', 'H'), ('R', 'E')):
        for d in DIFF:
            row = []
            for a, b in SEGS:
                rs = {f: at[f, d][key] / at[f, 'jianxian'][key] * 100 for f in range(a, b + 1) if (f, d) in at and (f, 'jianxian') in at}
                q = round(stat.median(rs.values())) if rs else -1
                row.append(q)
                bias += [{'floor': f, 'diff': d, 'col': col, 'seg': q, 'here': round(v)} for f, v in rs.items() if abs(v - q) > BIAS]
            diff[col][d] = row
    freeze = {**freeze, 'kind': '实量' if full and freeze['kit'] in KITS else '试跑'}
    note = '量基准 %s：%d 格，建档 %s%s' % (freeze['kind'], len(cells), freeze['kit'], '' if freeze['kind'] == '实量' else '（没量全或建档是近似，不能拿去定数）')
    return {'_note': note, 'freeze': freeze, 'base': base, 'difficulty': diff, 'seg_bias': bias, 'notes': notes, 'raw': raw}


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest='cmd', required=True)
    r = sub.add_parser('run')
    r.add_argument('--name', required=True)
    r.add_argument('--floors', default=','.join(map(str, ANCHORS)))
    r.add_argument('--diffs', default=','.join(DIFF))
    r.add_argument('--seeds', default='1-3')
    r.add_argument('--shards', default='12')
    r.add_argument('--wait', default='540')
    m = sub.add_parser('merge')
    m.add_argument('files', nargs='+', help='云端 merged.json，或本机单条 json')
    m.add_argument('--out', required=True)
    a = ap.parse_args(argv)
    if a.cmd == 'run':
        cmd = [sys.executable, str(ROOT / '07_开发环境/云端量数.py'), 'run', 'tests/virtual_player/baseline_dps.tscn', '--name', a.name, '--seeds', a.seeds, '--shards', a.shards,
               '--each', 'floor=' + a.floors, '--each', 'diff=' + a.diffs, '--wait', a.wait, '--', '--base', '--floors={floor}', '--difficulty={diff}']
        return subprocess.call(cmd)
    docs = []
    for p in a.files:
        d = json.loads(Path(p).read_text(encoding='utf-8'))
        if 'jobs' in d:
            bad = [k for k, v in d['jobs'].items() if not v.get('ok')]
            if bad:
                raise SystemExit('还有 %d 条没出结果，先补跑：%s' % (len(bad), ' '.join(bad[:8])))
            docs += [(k + '/' + f, r) for k, v in d['jobs'].items() for f, r in v['result'].items()]  # result 是 {输出文件名: 内容}
        else:
            docs.append((p, d))
    out = merge(docs)
    Path(a.out).write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding='utf-8')
    print(out['_note'])
    print('写好', a.out)
    return 0


if __name__ == '__main__':
    sys.exit(main())
