#!/usr/bin/env python3
"""T984 全员重量统一入口（A/B/C/D 四组每组一条命令，支持本机小份验通与云端全量分片）。

用法：
  # 查看或导出「一趟量完」作业清单、分片表与预期检查清单（供 重量汇总.py --plan 逐格核对）
  python3 03_再刷重制_Godot/07_开发环境/重量台子.py plan [--out-md 路径] [--out-json 路径]

  # 本机跑一小份验通（自动走 占槽.py + alarm + --audio-driver Dummy）
  python3 03_再刷重制_Godot/07_开发环境/重量台子.py A --local --seeds 1 --actors 1,168 --allow-pre-merge
  python3 03_再刷重制_Godot/07_开发环境/重量台子.py B --local --seeds 1 --actors 168 --floors 28 --allow-pre-merge
  python3 03_再刷重制_Godot/07_开发环境/重量台子.py C --local --seeds 1 --suite ally,aoe3 --actors 168 --allow-pre-merge
  python3 03_再刷重制_Godot/07_开发环境/重量台子.py D --local --seeds 1 --suite abyss28,t960 --limit 2 --allow-pre-merge

  # 云端跑全量（自动调 云端量数.py，收完删 ci-bench 分支和附件，日志只写编号和数字）
  python3 03_再刷重制_Godot/07_开发环境/重量台子.py A --cloud --name t890-a-roster --sub roster --seeds 1-10 --parts 13 --shards 12
"""
import argparse
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
PROJECT = ROOT / '03_再刷重制_Godot/01_Godot工程'
GODOT = HERE / 'godot'
SLOT = HERE / '占槽.py'
CLOUD = HERE / '云端量数.py'
OUT_ROOT = ROOT / '04_验证/本地结果/t984'

SCENES = {
    'A': 'tests/virtual_player/t984_group_a_probe.tscn',
    'B': 'tests/virtual_player/t984_group_b_boss.tscn',
    'C': 'tests/virtual_player/t984_group_c_team.tscn',
    'D': 'tests/virtual_player/t984_group_d_gear.tscn',
    'AUDIT': 'tests/virtual_player/t984_auto_cast_audit.tscn',
}

# 「一趟量完」作业清单与分片规划（返修 1：去掉重复的 t878，补齐 realm5777、奈叶 2x2 实战对照、深渊最坏三组合、灾厄上限前后、小青 6126+6132）
FULL_PLAN = [
    {
        'group': 'A',
        'sub': 'roster',
        'desc': '全员单招峰值＋主动普攻整套＋战技/魔法回响（10种子×13片）',
        'scene': SCENES['A'],
        'seeds': '1-10',
        'shards': 12,
        'jobs': 130,
        'est_machine_min': 1040,
        'est_wall_min_12shards': 45,
        'output': '04_验证/本地结果/云端量数/t890-a-roster/merged.json',
        'cmd_cloud': 'python3 03_再刷重制_Godot/07_开发环境/重量台子.py A --cloud --name t890-a-roster --sub roster --seeds 1-10 --parts 13 --shards 12',
    },
    {
        'group': 'A',
        'sub': 'special_a',
        'desc': '炭治郎双呼＋芙空/咩咩子T924＋奈叶2×2峰值＋T898属性乘属性(归主)＋半步圣人5777装/不装（10种子）',
        'scene': SCENES['A'],
        'seeds': '1-10',
        'shards': 10,
        'jobs': 10,
        'est_machine_min': 100,
        'est_wall_min_12shards': 11,
        'output': '04_验证/本地结果/云端量数/t890-a-special/merged.json',
        'cmd_cloud': 'python3 03_再刷重制_Godot/07_开发环境/重量台子.py A --cloud --name t890-a-special --sub tanjiro,fukong,nanoha2x2,t898,realm5777 --seeds 1-10 --shards 10',
    },
    {
        'group': 'B',
        'sub': 'rep',
        'desc': '36代表人(含酒剑仙/金狐)×28/31/36层首领实战(25回合)＋吸血＋分源护盾（5种子×6片）',
        'scene': SCENES['B'],
        'seeds': '1-5',
        'shards': 12,
        'jobs': 30,
        'est_machine_min': 540,
        'est_wall_min_12shards': 25,
        'output': '04_验证/本地结果/云端量数/t890-b-rep/merged.json',
        'cmd_cloud': 'python3 03_再刷重制_Godot/07_开发环境/重量台子.py B --cloud --name t890-b-rep --suite rep --seeds 1-5 --parts 6 --shards 12',
    },
    {
        'group': 'B',
        'sub': 't945_shield_nanoha',
        'desc': 'T945九死20/28＋26层银角＋36层四骑士＋屠苏璇13级护盾＋奈叶2×2首领实战对照（5种子×3子集）',
        'scene': SCENES['B'],
        'seeds': '1-5',
        'shards': 12,
        'jobs': 15,
        'est_machine_min': 240,
        'est_wall_min_12shards': 15,
        'output': '04_验证/本地结果/云端量数/t890-b-extra/merged.json',
        'cmd_cloud': 'python3 03_再刷重制_Godot/07_开发环境/重量台子.py B --cloud --name t890-b-extra --suite t945,shield,nanoha2x2 --seeds 1-5 --shards 12',
    },
    {
        'group': 'C',
        'sub': 'all',
        'desc': '白色恶魔/御天光环(仅比另三人)＋批3B六人(接T911首领台与触发断言)＋深渊六式5人(T949口径)＋三敌代表（5种子×4子集）',
        'scene': SCENES['C'],
        'seeds': '1-5',
        'shards': 12,
        'jobs': 20,
        'est_machine_min': 220,
        'est_wall_min_12shards': 12,
        'output': '04_验证/本地结果/云端量数/t890-c/merged.json',
        'cmd_cloud': 'python3 03_再刷重制_Godot/07_开发环境/重量台子.py C --cloud --name t890-c --suite ally,b3b,abyss6,aoe3 --seeds 1-5 --shards 12',
    },
    {
        'group': 'D',
        'sub': 'all',
        'desc': '深渊武器28把＋最坏三组合＋T928/941/943/946/960/962(双分母旧口径判线)＋灾厄上限前后＋小青6126/6132＋御风术/燃血/药丸（3种子×8子集）',
        'scene': SCENES['D'],
        'seeds': '1-3',
        'shards': 12,
        'jobs': 24,
        'est_machine_min': 200,
        'est_wall_min_12shards': 11,
        'output': '04_验证/本地结果/云端量数/t890-d/merged.json',
        'cmd_cloud': 'python3 03_再刷重制_Godot/07_开发环境/重量台子.py D --cloud --name t890-d --suite abyss28,t928,t941,t943,t946,t960,t962,special --seeds 1-3 --shards 12',
    },
]

EXPECTED_B_CELLS = [
    'rep|lianyu|28', 'rep|lianyu|31', 'rep|lianyu|36',
    't945|jiusi|20', 't945|jiusi|28', 't945|lianyu|26', 't945|lianyu|36',
    'shield|lianyu|28', 'shield|lianyu|31', 'shield|lianyu|36',
    'nanoha2x2|lianyu|28', 'nanoha2x2|lianyu|31',
]
EXPECTED_C_SUITES = ['ally', 'b3b', 'abyss6', 'aoe3']
EXPECTED_D_SUITES = ['abyss28', 't928', 't941', 't943', 't946', 't960', 't962', 'special']


def default_expected_actors():
    """读取游戏库 Actors.json 与 skill_rework.json，生成与 t984_group_a_probe._roster_all() 一致的全员名单。"""
    actors_p = PROJECT / 'modes/xiyou/generated/db/Actors.json'
    sr_p = PROJECT / 'modes/xiyou/tianqi_data/skill_rework.json'
    if not actors_p.is_file() or not sr_p.is_file():
        return []
    actors = json.loads(actors_p.read_text(encoding='utf-8'))
    sr = json.loads(sr_p.read_text(encoding='utf-8'))
    disabled = set(int(x) for x in sr.get('tiers', {}).get('不开放', []))
    out = set()
    for a in actors:
        if not isinstance(a, dict) or not str(a.get('name', '')).strip():
            continue
        aid = int(a.get('id', 0))
        note = str(a.get('note', ''))
        if '<CodexDisabledActor>' in note or aid in disabled:
            continue
        out.add(aid)
    for extra in (180, 181, 182, 183):
        if extra not in disabled:
            out.add(extra)
    return sorted(out)


def build_manifest():
    actors = default_expected_actors()
    return {
        'plan': FULL_PLAN,
        'expected_groups': ['A', 'B', 'C', 'D'],
        'expected_seeds': {'A': '1-10', 'B': '1-5', 'C': '1-5', 'D': '1-3'},
        'expected_actors': actors,
        'expected_a_subs': ['tanjiro_forms', 'fukong_t924', 'nanoha_2x2', 't898_mul_skills', 'realm_5777'],
        'expected_b_cells': EXPECTED_B_CELLS,
        'expected_c_suites': EXPECTED_C_SUITES,
        'expected_d_suites': EXPECTED_D_SUITES,
    }


def render_plan_md():
    total_jobs = sum(r['jobs'] for r in FULL_PLAN)
    total_machine = sum(r['est_machine_min'] for r in FULL_PLAN)
    total_wall = sum(r['est_wall_min_12shards'] for r in FULL_PLAN)
    actors = default_expected_actors()
    lines = [
        '# T984 / T890 全员重量「一趟量完」作业清单与分片表',
        '',
        '| 组 | 子项 | 覆盖内容 | 种子 | 作业条数 | 分片数 | 预计机时(分) | 预计墙钟(分,12片) | 输出文件 |',
        '|---|---|---|---|---:|---:|---:|---:|---|',
    ]
    for r in FULL_PLAN:
        lines.append(f"| {r['group']} | `{r['sub']}` | {r['desc']} | `{r['seeds']}` | {r['jobs']} | {r['shards']} | {r['est_machine_min']} | {r['est_wall_min_12shards']} | `{r['output']}` |")
    lines.append(f'| **合计** | — | **全 4 组完整覆盖精简 8 条验收（全员 {len(actors)} 人）** | — | **{total_jobs}** | **≤12** | **{total_machine}** | **约 {total_wall} 分（~{total_wall/60:.1f} 小时）** | 汇总输入目录 |')
    lines.append('')
    lines.append('## 每组一键云端全量命令（合入 T977/T978/T718 后直接跑，无需 --allow-pre-merge）')
    lines.append('')
    for r in FULL_PLAN:
        lines.append(f"- **组 {r['group']} (`{r['sub']}`)**: `{r['cmd_cloud']}`")
    lines.append('')
    lines.append('## 汇总命令（默认带全员名单与作业清单逐格核对）')
    lines.append('')
    lines.append('- 先导出清单：`python3 03_再刷重制_Godot/07_开发环境/重量台子.py plan --out-json 04_验证/本地结果/t984/plan.json`')
    lines.append('- 再运行汇总：`python3 03_再刷重制_Godot/07_开发环境/重量汇总.py --plan 04_验证/本地结果/t984/plan.json --out-md 04_验证/本地结果/t984/汇总.md --out-json 04_验证/本地结果/t984/汇总.json 04_验证/本地结果/云端量数/t890-*/merged.json`')
    lines.append('- 注：不传 `--plan` 时 `重量汇总.py` 也会自动加载内置全员名单与四组预期格；正式跑完后若报告列出边界模糊名单，直接执行报告末尾生成的补种子命令即可。')
    return '\n'.join(lines) + '\n'


def build_probe_args(group, a, out_placeholder, seed_placeholder):
    args = []
    if group == 'A':
        args += ['--tier=all', '--book-build=lianyu', '--noisy', '--force-all-tiers', '--raw-fallback']
        if a.sub:
            args.append('--sub=' + a.sub)
        if a.actors:
            args.append('--actors=' + a.actors)
        if a.hits > 0:
            args.append('--hits=' + str(a.hits))
        if a.parts > 1 and a.cloud:
            args.append('--part={part}')
        args.append('--seed=' + seed_placeholder)
        args.append('--out=' + out_placeholder)
    elif group == 'B':
        if a.suite:
            args.append('--suite={suite}' if (',' in a.suite and a.cloud) else '--suite=' + a.suite)
        if a.actors:
            args.append('--actors=' + a.actors)
        if a.floors:
            args.append('--floors=' + a.floors)
        if a.parts > 1 and a.cloud:
            args.append('--part={part}')
        args.append('--max-turns=' + str(a.max_turns))
        args.append('--seed=' + seed_placeholder)
        args.append('--out=' + out_placeholder)
    elif group == 'C':
        if a.suite:
            args.append('--suite={suite}' if (',' in a.suite and a.cloud) else '--suite=' + a.suite)
        if a.actors:
            args.append('--actors=' + a.actors)
        args.append('--turns=' + str(a.turns))
        args.append('--seed=' + seed_placeholder)
        args.append('--out=' + out_placeholder)
    elif group == 'D':
        if a.suite:
            args.append('--suite={suite}' if (',' in a.suite and a.cloud) else '--suite=' + a.suite)
        if a.limit > 0:
            args.append('--limit=' + str(a.limit))
        if a.only:
            args.append('--only=' + a.only)
        args.append('--rounds=' + str(a.rounds))
        args.append('--seed=' + seed_placeholder)
        args.append('--out=' + out_placeholder)
    elif group == 'AUDIT':
        if a.actors:
            args.append('--actors=' + a.actors)
        if a.parts > 1 and a.cloud:
            args.append('--part={part}')
        args.append('--foes=' + a.foes)
        args.append('--turns=' + str(a.turns))
        args.append('--seed=' + seed_placeholder)
        args.append('--out=' + out_placeholder)
    if a.allow_pre_merge and group != 'AUDIT':
        args.append('--allow-pre-merge')
    return args


def run_local(group, a):
    OUT_ROOT.mkdir(parents=True, exist_ok=True)
    seed_val = str(a.seeds).split(',')[0].split('-')[0]
    out_file = Path(a.out).resolve() if a.out else (OUT_ROOT / f'local_{group.lower()}_s{seed_val}.json').resolve()
    probe_args = build_probe_args(group, a, str(out_file), seed_val)
    cmd = [
        sys.executable, str(SLOT), '--label', f'T984_{group}', '--',
        'perl', '-e', f'alarm {a.timeout}; exec @ARGV', '--',
        str(GODOT), '--headless', '--audio-driver', 'Dummy',
        '--path', str(PROJECT), '-s', 'res://tests/test_main_loop.gd',
        'res://' + SCENES[group], '--',
    ] + probe_args
    print('[重量台子] local:', ' '.join(cmd), flush=True)
    rc = subprocess.call(cmd, cwd=ROOT)
    if rc == 0:
        print(f'[重量台子] 完成 -> {out_file}', flush=True)
    return rc


def run_cloud(group, a):
    if not a.name:
        raise SystemExit('--cloud 必须提供 --name（只用小写字母、数字、横线）')
    probe_args = build_probe_args(group, a, '{OUT}.json', '{SEED}')
    cmd = [
        sys.executable, str(CLOUD), 'run', SCENES[group],
        '--name', a.name, '--seeds', a.seeds, '--shards', str(a.shards),
        '--wait', str(a.wait), '--timeout', str(a.timeout),
        '--ignore', 'ms,seconds,build_ms',
    ]
    if a.no_check:
        cmd.append('--no-check')
    if a.parts > 1:
        parts_val = ','.join(f'{i}-{a.parts}' for i in range(a.parts))
        cmd += ['--each', f'part={parts_val}']
    if group in ('B', 'C', 'D') and a.suite and ',' in a.suite:
        cmd += ['--each', f'suite={a.suite}']
    for add_p in a.add:
        cmd += ['--add', add_p]
    cmd += ['--'] + probe_args
    print('[重量台子] cloud:', ' '.join(cmd), flush=True)
    return subprocess.call(cmd, cwd=ROOT)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest='cmd', required=True)
    pl = sub.add_parser('plan', help='打印或导出「一趟量完」作业清单、分片表与预期核对清单')
    pl.add_argument('--out-md', default='')
    pl.add_argument('--out-json', default='')

    for g in ('A', 'B', 'C', 'D', 'AUDIT'):
        p = sub.add_parser(g, help=f'运行组 {g} 台子')
        mode = p.add_mutually_exclusive_group(required=True)
        mode.add_argument('--local', action='store_true', help='本机跑一小份验通（占 1 个 Godot 槽）')
        mode.add_argument('--cloud', action='store_true', help='云端分片跑全量（调 云端量数.py）')
        p.add_argument('--name', default='', help='云端任务名（仅 --cloud）')
        p.add_argument('--seeds', default='1', help='种子范围，如 1 或 1-10')
        p.add_argument('--shards', type=int, default=12, help='云端分片数（≤12）')
        p.add_argument('--parts', type=int, default=1, help='角色分片数（>1 时自动生成 --each part=0-N,...）')
        p.add_argument('--actors', default='', help='逗号分隔角色 ID')
        p.add_argument('--sub', default='roster' if g == 'A' else '', help='组 A 子项：roster,tanjiro,fukong,nanoha2x2,t898,realm5777')
        p.add_argument('--suite', default='', help='组 B/C/D 子集')
        p.add_argument('--floors', default='28,31,36', help='组 B 楼层')
        p.add_argument('--foes', default='1,3', help='AUDIT 敌人数')
        p.add_argument('--max-turns', type=int, default=25, help='组 B 最大回合数')
        p.add_argument('--turns', type=int, default=8, help='组 C / AUDIT 回合数')
        p.add_argument('--rounds', type=int, default=6, help='组 D 采样回合数')
        p.add_argument('--limit', type=int, default=0, help='组 D 每子集条数上限（0=全量）')
        p.add_argument('--only', default='', help='组 D 仅测匹配关键字（逗号分隔，供边界补种子用）')
        p.add_argument('--hits', type=int, default=0, help='组 A 单招采样次数（0=默认20）')
        p.add_argument('--timeout', type=int, default=900, help='单条超时秒数')
        p.add_argument('--wait', type=int, default=540, help='云端前台等待秒数')
        p.add_argument('--no-check', action='store_true', help='云端跳过本机逐位比')
        p.add_argument('--add', action='append', default=[], help='云端附加未提交文件')
        p.add_argument('--allow-pre-merge', action='store_true', help='允许在 T977/T978/T718 合入前验通（缺字段标 null）')
        p.add_argument('--out', default='', help='本机输出路径')

    a = ap.parse_args(argv)
    if a.cmd == 'plan':
        md = render_plan_md()
        if a.out_md:
            Path(a.out_md).parent.mkdir(parents=True, exist_ok=True)
            Path(a.out_md).write_text(md, encoding='utf-8')
        if a.out_json:
            Path(a.out_json).parent.mkdir(parents=True, exist_ok=True)
            Path(a.out_json).write_text(json.dumps(build_manifest(), ensure_ascii=False, indent=2), encoding='utf-8')
        print(md)
        return 0
    return run_local(a.cmd, a) if a.local else run_cloud(a.cmd, a)


if __name__ == '__main__':
    sys.exit(main())
