"""启封量基准：云端跑标准靶（baseline_dps --base），再把逐种子结果合成基准线并一条命令串出每场现值／目标值对照表。

  python3 量基准.py run --name base-try --floors 22 --diffs jianxian --seeds 1-2 --shards 2
  python3 量基准.py merge 04_验证/本地结果/云端量数/base-try/merged.json --out /tmp/基准线.json
  python3 量基准.py pipeline 04_验证/本地结果/云端量数/base-try/merged.json --out-base /tmp/基准线.json --out-dir /tmp/调怪输出

run 只是替你拼 云端量数.py 的命令，缺省就是设计稿 5.2 的 18 层 × 五档 × 3 种子（270 条）；返回码照它。
merge / pipeline 严格执行三道门禁（命中任一项立即点名停下、退出码 2、不手修）：
  1. 缺数：作业未完成、报错、站位异常、直伤拆不开、或 18 锚点层 × 五档 × 3 种子任一格缺样本；
  2. 元素系数低于 1：opening 或报错里出现任何 element* < 1.0；
  3. 不单调：同档内 H、E、A.atk、A.mat 在锚点层或插值后 1～36 层出现倒挂（含 31 层 < 30 层）。
另附标准靶异化检查（stand.alien 非空点名警告，严格模式同拦）。
旧批不齐只为走通流程时可显式加 --allow-trial：仍完整点名所有违规项、不手修任何数，强制标「试算」后继续出表。"""
import argparse
import json
import re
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
BIAS = 10  # 段比和本层直接量的比差超过 10 个百分点就写进 floor_overrides 并单列

KITS = ('snapshot', 'ladder_v0.3')  # 能拿去定数的建档：虚拟玩家存档、进度标尺正式建档器（ladder_build.gd 的 KIT）
ELEM_ERR_RE = re.compile(r'element(\d+)(?:_base)?=([+-]?\d+(?:\.\d+)?)')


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


def _elem_lt1_in_row(name, r):
    """检查一行里是否有元素系数 < 1（per_foes[*].opening 中的 element*）"""
    bad = []
    for fn, pf in (r.get('per_foes') or {}).items():
        op = pf.get('opening')
        if not op:
            continue
        sides = op if isinstance(op, list) else [op]
        for s_idx, side in enumerate(sides):
            if not isinstance(side, dict):
                continue
            for tid, eff in side.items():
                if not isinstance(eff, dict):
                    continue
                for k, v in eff.items():
                    if k.startswith('element') and isinstance(v, (int, float)) and not isinstance(v, bool) and v < 1.0 - 1e-9:
                        bad.append({
                            'source': name, 'floor': r.get('floor'), 'diff': r.get('diff'), 'seed': r.get('seed'),
                            'foes': fn, 'side': s_idx, 'target': tid, 'key': k, 'rate': v, 'states': eff.get('states', []),
                        })
    return bad


def _elem_lt1_in_errors(name, errs, meta=None):
    bad = []
    for e in errs or []:
        for m in ELEM_ERR_RE.finditer(str(e)):
            val = float(m.group(2))
            if val < 1.0 - 1e-9:
                bad.append({
                    'source': name, 'floor': (meta or {}).get('floor'), 'diff': (meta or {}).get('diff'),
                    'seed': (meta or {}).get('seed'), 'key': 'element' + m.group(1), 'rate': val, 'error': str(e),
                })
    return bad


def load_inputs(files):
    """读取一个或多个 merged.json／单条 json，返回 (docs, failed_jobs)。"""
    docs, failed = [], []
    for p in files:
        d = json.loads(Path(p).read_text(encoding='utf-8'))
        if 'jobs' in d:
            for k, v in d['jobs'].items():
                each = v.get('each') or {}
                meta = {'job': k, 'floor': int(each['floor']) if 'floor' in each else None, 'diff': each.get('diff'), 'seed': v.get('seed')}
                if not v.get('ok'):
                    res_errs = [e for r in (v.get('result') or {}).values() if isinstance(r, dict) for e in (r.get('errors') or [])]
                    failed.append({**meta, 'rc': v.get('rc'), 'errors': list(v.get('errors') or []) + res_errs})
                    continue
                for fname, r in (v.get('result') or {}).items():
                    docs.append((f'{k}/{fname}', r, meta))
        else:
            docs.append((str(p), d, {}))
    return docs, failed


def check_monotonic(at):
    """设计稿 5.3 第 4 步：同档内 H、E、A.atk、A.mat 逐层不降（含 31 层 ≥ 30 层）。不手修，全部点名返回。"""
    issues = []
    metrics = [('H', lambda x: x['H']), ('E', lambda x: x['E']), ('A.atk', lambda x: x['A']['atk']), ('A.mat', lambda x: x['A']['mat'])]
    for d in DIFF:
        fl = sorted(f for f, x in at if x == d)
        for mname, fn in metrics:
            for i in range(1, len(fl)):
                f0, f1 = fl[i - 1], fl[i]
                v0, v1 = fn(at[f0, d]), fn(at[f1, d])
                if v1 < v0:
                    issues.append({
                        'diff': d, 'prev_floor': f0, 'floor': f1, 'metric': mname,
                        'prev': v0, 'cur': v1, 'delta_pct': round((v1 / v0 - 1.0) * 100.0, 2) if v0 > 0 else None,
                        'd291': (f0 == 30 and f1 == 31),
                    })
    return issues


def format_gate_report(gates):
    lines = []
    if gates['missing_jobs']:
        lines.append(f"【门禁·缺数】作业失败／未完成 {len(gates['missing_jobs'])} 条（前 10 条）：")
        for x in gates['missing_jobs'][:10]:
            lines.append(f"  - {x['job']} F{x['floor']} {x['diff']} s{x['seed']} rc={x['rc']} err={x['errors'][:2]}")
    if gates['bad_rows']:
        lines.append(f"【门禁·缺数】无效／拆分失败行 {len(gates['bad_rows'])} 条：")
        for x in gates['bad_rows'][:15]:
            lines.append(f"  - {x['source']} F{x['floor']} {x['diff']} s{x['seed']}：{x['reason']}")
    if gates['missing_cells']:
        lines.append(f"【门禁·缺数】18 层 × 五档 × 3 种子缺格 {len(gates['missing_cells'])} 格（共缺 {sum(SEEDS - x['have'] for x in gates['missing_cells'])} 条）：")
        for x in gates['missing_cells'][:20]:
            lines.append(f"  - F{x['floor']} {x['diff']}：实有 {x['have']}/{SEEDS} 种子（已有 {x['seeds']}）")
        if len(gates['missing_cells']) > 20:
            lines.append(f"  … 其余 {len(gates['missing_cells']) - 20} 格略")
    if gates['elem_lt1']:
        lines.append(f"【门禁·元素系数<1】命中 {len(gates['elem_lt1'])} 处：")
        for x in gates['elem_lt1'][:20]:
            lines.append(f"  - {x['source']} F{x['floor']} {x['diff']} s{x['seed']} {x.get('key')}={x.get('rate')} states={x.get('states', [])}")
    if gates['non_monotone']:
        lines.append(f"【门禁·不单调】同档内 H／E／A 倒挂 {len(gates['non_monotone'])} 处（不手修）：")
        for x in gates['non_monotone'][:25]:
            tag = '【D291 30→31】' if x.get('d291') else ''
            lines.append(f"  - {tag}{x['diff']} F{x['prev_floor']}→F{x['floor']} {x['metric']}: {x['prev']:,} → {x['cur']:,} ({x['delta_pct']}%)")
        if len(gates['non_monotone']) > 25:
            lines.append(f"  … 其余 {len(gates['non_monotone']) - 25} 处略")
    if gates['dummy_alien']:
        lines.append(f"【门禁·标准靶异化污染】stand.alien 非空 {len(gates['dummy_alien'])} 条（标准靶被挂上异化，结果失真）：")
        for x in gates['dummy_alien'][:15]:
            lines.append(f"  - {x['source']} F{x['floor']} {x['diff']} s{x['seed']} alien={x['alien']}")
    return '\n'.join(lines)


def merge(docs, failed_jobs=None, allow_trial=False):
    failed_jobs = list(failed_jobs or [])
    freeze, cells, raw, notes = None, {}, [], []
    bad_rows, elem_lt1, dummy_alien = [], [], []

    for x in failed_jobs:
        elem_lt1 += _elem_lt1_in_errors(x.get('job', ''), x.get('errors', []), x)

    for item in docs:
        name, d, meta = item if len(item) == 3 else (item[0], item[1], {})
        if d.get('errors'):
            elem_lt1 += _elem_lt1_in_errors(name, d['errors'], meta)
            bad_rows.append({'source': name, 'floor': meta.get('floor'), 'diff': meta.get('diff'), 'seed': meta.get('seed'), 'reason': '量数报错：%s' % (d['errors'][:3],)})
            continue
        if freeze is None:
            freeze = d['freeze']
        elif d['freeze'] != freeze:
            diff_k = [k for k in freeze if freeze[k] != d['freeze'].get(k)]
            raise SystemExit('%s 的冻结点和前面不一样，不能混：%s' % (name, diff_k))
        for r in d.get('rows', []):
            elem_lt1 += _elem_lt1_in_row(name, r)
            why = SPEC.stand_problem(r, 'on')
            if why:
                bad_rows.append({'source': name, 'floor': r.get('floor'), 'diff': r.get('diff'), 'seed': r.get('seed'), 'reason': why})
                continue
            if not r.get('split_ok'):
                bad_rows.append({'source': name, 'floor': r.get('floor'), 'diff': r.get('diff'), 'seed': r.get('seed'), 'reason': '直伤拆不开（split_ok=false）'})
                continue
            if r.get('H', 0) <= 0 or sorted(r.get('G', {})) != ['2', '3', '4', '5']:
                bad_rows.append({'source': name, 'floor': r.get('floor'), 'diff': r.get('diff'), 'seed': r.get('seed'), 'reason': '没量全 1～5 只靶或 H<=0'})
                continue
            if (r.get('stand') or {}).get('alien'):
                dummy_alien.append({'source': name, 'floor': r['floor'], 'diff': r['diff'], 'seed': r['seed'], 'alien': r['stand']['alien']})
            cells.setdefault((r['floor'], r['diff']), []).append(r)
            raw.append({k: r[k] for k in ('floor', 'diff', 'seed', 'team_idx', 'H', 'E', 'G', 'A', 'S', 'L', 'a_fill')}
                       | {'read_hp': round(r['per_foes']['1']['read_hp']), 'dot': round(r['per_foes']['1']['dot'])})
            if r.get('a_fill'):
                notes.append('%d 层 %s 种子 %d：没有%s输出位，借了另一侧' % (r['floor'], r['diff'], r['seed'], {'atk': '物理', 'mat': '魔法', 'both': '任何'}[r['a_fill']]))

    if not cells:
        raise SystemExit('一格有效数据都没有')

    missing_cells = []
    for f in ANCHORS:
        for d in DIFF:
            sds = sorted({r['seed'] for r in cells.get((f, d), [])})
            if len(sds) < SEEDS:
                missing_cells.append({'floor': f, 'diff': d, 'have': len(sds), 'seeds': sds})

    at = {k: cell(v) for k, v in cells.items()}
    base = {}
    for d in DIFF:
        fl = sorted(f for f, x in at if x == d)
        for a, b in SEGS:
            seg = [f for f in fl if a <= f <= b]  # 只在段内插，不跨段
            for f in range(a, b + 1):
                if not seg:
                    continue
                lo = max((x for x in seg if x <= f), default=seg[0])
                hi = min((x for x in seg if x >= f), default=seg[-1])
                if lo >= hi:
                    v, lin = at[lo, d], False
                else:
                    v, lin = blend(at[lo, d], at[hi, d], (f - lo) / (hi - lo))
                if lin:
                    notes.append('%d 层 %s：有一侧是 0，改了线性插值' % (f, d))
                if f not in (lo, hi) and lo == hi:
                    notes.append('%d 层 %s：段内只有一个锚点，直接沿用 %d 层' % (f, d, lo))
                base.setdefault(str(f), {})[d] = v

    # 若某一层某档在段内完全缺失，检查缺层（不跨段偷补，如实记在 notes）
    for f in range(1, 37):
        for d in DIFF:
            if d not in base.get(str(f), {}):
                notes.append('%d 层 %s：所在段无任何可用锚点，缺数' % (f, d))

    diff, bias = {'Q': {}, 'R': {}, 'floor_overrides': {}}, []
    for col, key in (('Q', 'H'), ('R', 'E')):
        for d in DIFF:
            row = []
            for a, b in SEGS:
                rs = {f: at[f, d][key] / at[f, 'jianxian'][key] * 100 for f in range(a, b + 1) if (f, d) in at and (f, 'jianxian') in at and at[f, 'jianxian'][key] > 0}
                q = round(stat.median(rs.values())) if rs else -1
                row.append(q)
                for f, v in sorted(rs.items()):
                    if abs(v - q) > BIAS:
                        bias.append({'floor': f, 'diff': d, 'col': col, 'seg': q, 'here': round(v)})
                        diff['floor_overrides'].setdefault(str(f), {}).setdefault(d, {})[col] = round(v)
            diff[col][d] = row

    non_monotone = check_monotonic(at)
    gates = {
        'missing_jobs': failed_jobs,
        'bad_rows': bad_rows,
        'missing_cells': missing_cells,
        'elem_lt1': elem_lt1,
        'non_monotone': non_monotone,
        'dummy_alien': dummy_alien,
    }
    has_gate_fail = any(gates[k] for k in ('missing_jobs', 'bad_rows', 'missing_cells', 'elem_lt1', 'non_monotone', 'dummy_alien'))
    if has_gate_fail:
        report = format_gate_report(gates)
        print(report, file=sys.stderr)
        if not allow_trial:
            raise SystemExit(2)
        print('【--allow-trial】已点名全部门禁问题，不手修数值，仅继续输出试算基准线与试算表。', file=sys.stderr)

    full = (not has_gate_fail) and all(len({r['seed'] for r in cells.get((f, d), [])}) >= SEEDS for f in ANCHORS for d in DIFF)
    kind = '实量' if full and freeze['kit'] in KITS else '试算'
    freeze = {**freeze, 'kind': kind}
    note = '量基准 %s：%d 格 %d 条，建档 %s%s' % (
        kind, len(cells), len(raw), freeze['kit'],
        '' if kind == '实量' else '（试算：存在缺数／不单调／污染或近似建档，不能拿去定数）')
    return {'_note': note, 'freeze': freeze, 'base': base, 'difficulty': diff, 'seg_bias': bias, 'gate_issues': gates, 'notes': notes, 'raw': raw}


def run_pipeline(args):
    docs, failed = load_inputs(args.files)
    out = merge(docs, failed_jobs=failed, allow_trial=args.allow_trial)
    out_base = Path(args.out_base)
    out_base.parent.mkdir(parents=True, exist_ok=True)
    out_base.write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding='utf-8')
    print(out['_note'])
    print('写好基准线', out_base)
    if args.dry_run:
        return 0
    cmd = [sys.executable, str(HERE / '调怪表.py'), '--base', str(out_base), '--out', str(args.out_dir), '--save-raw', str(args.save_raw)]
    if args.k:
        for k in args.k:
            cmd += ['--k', str(k)]
    else:
        cmd += ['--k', str(out['freeze']['K'])]
    if args.raw:
        cmd += ['--raw', str(args.raw)]
        if args.fill:
            cmd.append('--fill')
    print('执行：', ' '.join(cmd), flush=True)
    return subprocess.call(cmd)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest='cmd', required=True)

    r = sub.add_parser('run', help='拼 云端量数.py 命令跑 18 层×五档×3 种子')
    r.add_argument('--name', required=True)
    r.add_argument('--floors', default=','.join(map(str, ANCHORS)))
    r.add_argument('--diffs', default=','.join(DIFF))
    r.add_argument('--seeds', default='1-3')
    r.add_argument('--shards', default='12')
    r.add_argument('--wait', default='540')
    r.add_argument('--runeword', choices=['ladder', 'off', 'full'], default='ladder', help='符文之语对照模式（默认 ladder）')

    m = sub.add_parser('merge', help='合并基准结果→门禁→段内插值→五档难度系数，输出基准线 JSON')
    m.add_argument('files', nargs='+', help='云端 merged.json，或本机单条 json')
    m.add_argument('--out', required=True)
    m.add_argument('--allow-trial', action='store_true', help='仅用于旧批试算走通：点名违规后不手修、标「试算」继续输出')

    p = sub.add_parser('pipeline', help='一条命令：基准结果→门禁→段内插值→五档难度系数→每场现值和目标值对照表')
    p.add_argument('files', nargs='+', help='云端 merged.json，或本机单条 json')
    p.add_argument('--out-base', required=True, help='输出基准线 JSON 路径')
    p.add_argument('--out-dir', required=True, help='调怪表.py 输出目录（现值清单、异常名单、目标值对照表）')
    p.add_argument('--k', action='append', type=float, default=[], help='覆盖 K（省略则读 freeze.K，D569 主线为 1.0）')
    p.add_argument('--raw', help='复用已有取数.json（不起 Godot 重取现值；配合 --fill 只补缺项）')
    p.add_argument('--fill', action='store_true', help='配 --raw 补缺项')
    p.add_argument('--save-raw', default='/tmp/t608_取数.json', help='保存取数.json 路径')
    p.add_argument('--allow-trial', action='store_true', help='仅用于旧批试算走通：点名违规后不手修、标「试算」继续出表')
    p.add_argument('--dry-run', action='store_true', help='只跑门禁与基准线生成，不起 调怪表.py')

    a = ap.parse_args(argv)
    if a.cmd == 'run':
        cmd = [sys.executable, str(ROOT / '07_开发环境/云端量数.py'), 'run', 'tests/virtual_player/baseline_dps.tscn', '--name', a.name, '--seeds', a.seeds, '--shards', a.shards,
               '--each', 'floor=' + a.floors, '--each', 'diff=' + a.diffs, '--wait', a.wait, '--', '--base', '--floors={floor}', '--difficulty={diff}']
        if a.runeword != 'ladder':
            cmd.append('--runeword=' + a.runeword)
        return subprocess.call(cmd)
    if a.cmd == 'pipeline':
        return run_pipeline(a)
    docs, failed = load_inputs(a.files)
    out = merge(docs, failed_jobs=failed, allow_trial=a.allow_trial)
    Path(a.out).parent.mkdir(parents=True, exist_ok=True)
    Path(a.out).write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding='utf-8')
    print(out['_note'])
    print('写好', a.out)
    return 0


if __name__ == '__main__':
    sys.exit(main())
