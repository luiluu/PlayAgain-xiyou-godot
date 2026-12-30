#!/usr/bin/env python3
"""启封走线：让虚拟玩家把一条线从新开档走到结局，查走不走得通（T976；T995 补真打云端与真打汇总表）。

  走线.py run famine                      寻常、必胜，走完一整条线，打印汇总表
  走线.py run war --difficulty jiusi --seed 3 --lose opening,10,35
  走线.py run plague --real --minutes 60  真打（不加血不加攻，照虚拟玩家的养成配装）
  走线.py run death --resume <目录>/snap/saves/floor_20_1.json   从某一层的存档接着走，用来复现
  走线.py cloud --name t976 --lines war,death --difficulties xunchang   放云端跑（经 云端量数.py）
  走线.py cloud --name t995-real --real --lines famine --difficulties xunchang  云端真打
  走线.py table <walk.json 或云端 merged.json>…   只出汇总表
  走线.py verify-clean <walk.json>…       拿真输出过一遍 云端量数.clean/collect，核对收数不丢字段

一层走 25 分钟（真打 15 分钟）没过、或画面 1800 帧（战斗 7200 帧）没变化记一次卡，连着三次收工。
结果在 04_验证/本地结果/走线/<线>_<难度>_<种子>/：walk.json（每层一行＋断点）、log.txt、snap/saves/（每层进门前的存档）。
返回码：0 走到结局且没有断点，1 有断点或没走到，2 没跑成。
"""
import argparse
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parent / '01_Godot工程'
OUT = HERE.parent.parent / '04_验证/本地结果/走线'
SCENE = 'tests/xiyou_virtual_player.tscn'
LINES = {'famine': '饥荒', 'war': '战争', 'plague': '瘟疫', 'death': '死亡'}
LEVELS = {'xunchang': '寻常', 'jianxian': '艰险', 'jiusi': '九死', 'lianyu': '炼狱', 'zhengdao': '证道'}
SUPER_CAPS = {'xunchang': 0, 'jianxian': 0, 'jiusi': 1, 'lianyu': 2, 'zhengdao': 2}
KINDS = ['卡死', '卡住', '走不动', '报错', '落点', '走不到', '层数', '剧情', '没给', '重复给', '存档', '存读不一致', '必胜没赢', '必输没输', '加成没减净']
OUTCOME_CN = {'win': '胜', 'blocked': '过不去', 'timeout': '超时', 'abort': '中止', 'reloaded': '读档退回', 'stop': '收工'}
BLOCK_CN = {
    '': '—',
    'guardian_defeat_cap': '过不去（守层者重打达上限）',
    'guardian_not_found': '卡住（找不到守层者）',
    'floor_timeout': '过不去（单层真打超时）',
    'open_timeout': '卡住（开局未进大厅）',
    'watchdog_abort': '卡死（看门狗中止）',
    'msg_loop': '卡住（对话死循环）',
    'time_limit': '总时限用完',
    'door_idle': '塔门无反应',
    'stopped': '收工',
}
REAL_DEFAULT_MINUTES = 90     # 真打默认单局游戏时限（分钟）：本机实测寻常 16 层 25.4 分（约 1.58 分/层），全 36 层云端估 75～90 分
WIN_DEFAULT_MINUTES = 60      # 必胜模式默认单局时限（分钟）
REAL_CLOUD_TIMEOUT_MULT = 2   # 云端单条硬时限按实测／预算时长的两倍留（90 分 → 10800 秒，≤ cloud-bench.yml 350 分上限）


def walk_args(line, level, seed, lose, real=False):
    out = ['--vp-line=' + line, '--vp-difficulty=' + level, '--vp-seed=%s' % seed]
    if real:
        out += ['--vp-real', '--vp-ff']
    # 证道一命通关不故意输；真打默认也不故意输
    return out + (['--vp-lose=' + lose] if lose and level != 'zhengdao' else [])


def load(path):
    d = json.loads(Path(path).read_text())
    if 'rows' in d:
        return [d]
    found = []

    def dig(x):  # 云端 merged.json：每条任务里套着一份 walk.json
        if isinstance(x, dict):
            if 'rows' in x and 'issues' in x:
                found.append(x)
            else:
                for v in x.values():
                    dig(v)
        elif isinstance(x, list):
            for v in x:
                dig(v)
    dig(d)
    return found


def cell(walk, floor):
    rows = [r for r in walk['rows'] if int(r['floor']) == floor]
    bad = [i for i in walk['issues'] if int(i['floor']) == floor]
    if bad:
        return '✗ ' + '、'.join(sorted({KINDS[int(i['code'])] for i in bad}))
    if not rows:
        return '—'
    # 停在这一层没过去的不画勾；旧结果没有 passed 就看 end（云端去掉了中文，两样都没有时只能看断点）
    return '✓' if any(r.get('passed', r.get('end', '过层') in ('过层', '通关')) for r in rows) else '✗ 没过'


def _real_build_str(b):
    if not isinstance(b, dict) or not b:
        return '—'
    return 'Lv%.1f 血%d 攻%d｜技%.1f 修%d 浸%d 符%d 珠%d 印%d 卷%d 秘%d 道%d 渊%d' % (
        float(b.get('lv_avg', 0)), int(b.get('hp_avg', 0)), int(b.get('atk_avg', 0)),
        float(b.get('skill_lv', 0)), int(b.get('train_lv', 0)), int(b.get('jinran_tier', 0)),
        int(b.get('rw_cnt', 0)), int(b.get('orb_cnt', 0)), int(b.get('qiyin_cnt', 0)),
        int(b.get('trumpet_cnt', 0)), int(b.get('secret_cnt', 0)), int(b.get('daofa_cnt', 0)),
        int(b.get('abyss_cnt', 0)),
    )


def _real_reason(r):
    oc = str(r.get('outcome', ''))
    bc = str(r.get('block_code', ''))
    if oc == 'win':
        return '—'
    base = BLOCK_CN.get(bc, bc or '—')
    parts = []
    if int(r.get('last_troop', 0)) > 0:
        parts.append('敌群%d' % int(r['last_troop']))
    if int(r.get('dealt_pct', -1)) >= 0:
        parts.append('回合末净打掉%d%%' % int(r['dealt_pct']))
    if int(r.get('peak_pct', -1)) >= 0:
        parts.append('累计最多%d%%' % int(r['peak_pct']))
    if int(r.get('turn_peak_pct', -1)) >= 0:
        parts.append('单回合最多%d%%' % int(r['turn_peak_pct']))
    return '%s（%s）' % (base, '，'.join(parts)) if parts else base


def table_real(walks):
    for w in walks:
        diff = str(w.get('difficulty', ''))
        cap = SUPER_CAPS.get(diff, 99)
        head = '%s·%s（种子 %s，真打）' % (LINES.get(w.get('line', ''), w.get('line', '')), LEVELS.get(diff, diff), w.get('seed', '?'))
        print('### ' + head)
        print('| 层 | 胜负 | 回合（胜／末） | 重打（真打/缓存｜刷级/副本） | 当时练度 | 卡住／未过原因 |')
        print('| --- | --- | --- | --- | --- | --- |')
        illegal_rows = []
        for r in w.get('rows', []):
            oc = str(r.get('outcome', 'stop'))
            tw, tl = int(r.get('turns_win', 0)), int(r.get('turns_last', 0))
            t_str = '%s／%s' % (str(tw) if tw > 0 else '—', str(tl) if tl > 0 else '—')
            sr, sc = int(r.get('sample_real', 0)), int(r.get('sample_cached', 0))
            retry_str = '%d 次（真%d/缓%d｜刷%d/副%d）' % (int(r.get('retries', 0)), sr, sc, int(r.get('grind', 0)), int(r.get('dungeon', 0)))
            b = r.get('build', {}) or {}
            if int(b.get('supers', 0)) > cap or (diff != 'zhengdao' and int(b.get('helper_super', 0)) > 0):
                illegal_rows.append(int(r.get('floor', 0)))
            print('| %d | %s | %s | %s | %s | %s |' % (
                int(r.get('floor', 0)), OUTCOME_CN.get(oc, oc), t_str, retry_str, _real_build_str(b), _real_reason(r)))
        gs = w.get('growth_stats', {}) or {}
        print('- 到达第 **%d** 层（已通过 **%d** 层），走到结局：%s，收工：%s，耗时：%.1f 秒' % (
            int(w.get('floor', 0)), int(w.get('cleared_floor', 0)),
            '是' if w.get('cleared') else '否',
            BLOCK_CN.get(str(w.get('block_code', '')), str(w.get('stop_code', '')) or '—'),
            float(w.get('sec', 0.0))))
        print('- 试打统计：真打 %d 次，读缓存 %d 次' % (int(w.get('sample_real_runs', 0)), int(w.get('sample_cache_hits', 0))))
        print('- 阵容合法性（本档超强上限 %d）：%s' % (cap, '全部合法' if not illegal_rows else '违规层 %s' % illegal_rows))
        if gs:
            print('- 养成动作：换装%d 强化%d 技%d 修%d 浸%d 符%d 珠%d 印%d 卷%d 秘%d 道%d 渊刷%d/渊抽%d 喂%d 进%d 整%d' % (
                int(gs.get('equip_changes', 0)), int(gs.get('upgrades', 0)), int(gs.get('skill_ups', 0)),
                int(gs.get('trains', 0)), int(gs.get('jinran_ups', 0)), int(gs.get('rw_crafts', 0)),
                int(gs.get('orb_ops', 0)), int(gs.get('qiyin_ops', 0)), int(gs.get('trumpets', 0)),
                int(gs.get('secret_ops', 0)), int(gs.get('daofa_ops', 0)),
                int(gs.get('abyss_runs', 0)), int(gs.get('abyss_ops', 0)),
                int(gs.get('fabao_feeds', 0)), int(gs.get('advances', 0)), int(gs.get('formations', 0))))
        for i in w.get('issues', []):
            print('- 第 %d 层【%s】%s（地图 %s）' % (int(i['floor']), KINDS[int(i['code'])], i.get('what') or i.get('ref'), i.get('map')))


def table(walks):
    real_walks = [w for w in walks if w.get('real')]
    win_walks = [w for w in walks if not w.get('real')]
    if real_walks:
        table_real(real_walks)
    if not win_walks:
        return
    walks = win_walks
    head = ['%s·%s' % (LINES[w['line']], LEVELS.get(w['difficulty'], '接着走')) for w in walks]
    print('| 层 | ' + ' | '.join(head) + ' |\n|' + ' --- |' * (len(walks) + 1))
    for f in range(1, 37):
        print('| %d | ' % f + ' | '.join(cell(w, f) for w in walks) + ' |')
    print('| 走到结局 | ' + ' | '.join('是' if w['cleared'] else '否' for w in walks) + ' |')
    print('| 存读对比／故意输 | ' + ' | '.join('%d 次／%s' % (w['saves'], '、'.join(w['lost']) or '无') for w in walks) + ' |')
    for w, h in zip(walks, head):
        for i in w['issues']:
            print('- %s 第 %d 层【%s】%s（地图 %s）' % (h, i['floor'], KINDS[int(i['code'])], i.get('what') or i.get('ref'), i['map']))


def verify_clean(files):
    """拿真实的 walk.json 过一遍 云端量数.clean() 与 collect()，确保收数后不丢关键汇总字段且 ok=True（防 T984 P1-6/P1-7）。"""
    import importlib.util
    import shutil
    import tempfile
    spec = importlib.util.spec_from_file_location('cloud_bench', HERE / '云端量数.py')
    cb = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(cb)
    req_top = ['line', 'difficulty', 'seed', 'real', 'floor', 'cleared_floor', 'stop_code', 'block_code', 'sec', 'sample_real_runs', 'sample_cache_hits', 'growth_stats', 'rows', 'issues', 'cleared']
    req_row = ['floor', 'end_code', 'outcome', 'block_code', 'turns_win', 'turns_last', 'retries', 'sample_real', 'sample_cached', 'grind', 'dungeon', 'build']
    bad = 0
    for fp in files:
        p = Path(fp)
        raw_obj = json.loads(p.read_text())
        with tempfile.TemporaryDirectory() as tmp:
            dst = Path(tmp) / 's1e0.json'
            shutil.copy2(p, dst)
            col = cb.collect(tmp, 's1e0', 0, 'OK', 10.0)
        if not col['ok']:
            print('FAIL collect ok=False:', fp, col)
            bad += 1
            continue
        cleaned = col['result']['s1e0.json']
        for k in req_top:
            if k not in cleaned:
                print('FAIL 顶层丢字段:', fp, k)
                bad += 1
        if not cleaned.get('rows'):
            print('FAIL rows 为空:', fp)
            bad += 1
        for idx, r in enumerate(cleaned.get('rows', [])):
            for k in req_row:
                if k not in r:
                    print('FAIL rows[%d] 丢字段:' % idx, fp, k)
                    bad += 1
        if bad == 0:
            print('OK verify-clean:', fp, 'rows=%d floor=%s cleared_floor=%s stop=%s' % (
                len(cleaned['rows']), cleaned['floor'], cleaned['cleared_floor'], cleaned['stop_code']))
    return 0 if bad == 0 else 1


def _resolve_lose(a):
    if a.lose is not None:
        return a.lose
    return '' if getattr(a, 'real', False) else 'opening,10,35,36'


def _resolve_minutes(a):
    if a.minutes is not None:
        return a.minutes
    return REAL_DEFAULT_MINUTES if getattr(a, 'real', False) else WIN_DEFAULT_MINUTES


def run(a):
    minutes = _resolve_minutes(a)
    name = '%s_%s_%s%s' % (a.line, a.difficulty, a.seed, '_real' if a.real else '')
    out = OUT / name
    out.mkdir(parents=True, exist_ok=True)
    result = out / 'walk.json'
    result.unlink(missing_ok=True)
    args = walk_args(a.line, a.difficulty, a.seed, _resolve_lose(a), a.real) + [
        '--vp-tag=_walk_' + name, '--vp-out=%s' % out, '--vp-snapshot-dir=%s' % (out / 'snap'),
        '--vp-walk-json=%s' % result, '--vp-verbose', '--vp-minutes=%d' % minutes]
    if a.resume:
        args.append('--vp-resume=%s' % Path(a.resume).resolve())
    cmd = [sys.executable, str(HERE / '占槽.py'), '--label', 'walk_' + name, '--', 'perl', '-e', 'alarm shift; exec @ARGV', str((minutes + 5) * 60),
           str(HERE / 'godot'), '--headless', '--audio-driver', 'Dummy', '--path', str(PROJECT), '-s', 'res://tests/test_main_loop.gd', 'res://' + SCENE, '--'] + args
    with open(out / 'log.txt', 'w') as log:
        rc = subprocess.run(cmd, stdout=log, stderr=subprocess.STDOUT).returncode
    if not result.exists():
        print('没跑成（退出码 %d），看 %s' % (rc, out / 'log.txt'))
        return 2
    walk = load(result)[0]
    table([walk])
    print('日志：%s' % (out / 'log.txt'))
    return 0 if walk['cleared'] and not walk['issues'] else 1


def cloud(a):
    minutes = _resolve_minutes(a)
    args = walk_args('{line}', '{level}', '{SEED}', _resolve_lose(a), a.real) + [
        '--vp-walk-json={OUT}.json', '--vp-minutes=%d' % minutes]
    lines, levels = a.lines.split(','), a.difficulties.split(',')
    timeout = a.timeout if a.timeout > 0 else max((minutes + 10) * 60, minutes * 60 * REAL_CLOUD_TIMEOUT_MULT if a.real else 9000)
    cmd = [sys.executable, str(HERE / '云端量数.py'), 'run', SCENE, '--name', a.name, '--seeds', a.seeds,
           '--shards', str(min(8, len(lines) * len(levels))), '--jobs', '1' if a.real else '2',
           '--timeout', str(timeout), '--no-check', '--wait', str(a.wait),
           '--each', 'line=' + a.lines, '--each', 'level=' + a.difficulties, '--'] + args
    return subprocess.run(cmd).returncode


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest='cmd', required=True)
    q = sub.add_parser('run')
    q.add_argument('line', choices=LINES)
    q.add_argument('--difficulty', choices=LEVELS, default='xunchang')
    q.add_argument('--seed', type=int, default=1)
    q.add_argument('--real', action='store_true', help='真打')
    q.add_argument('--resume')
    q = sub.add_parser('cloud')
    q.add_argument('--name', required=True)
    q.add_argument('--lines', default=','.join(LINES))
    q.add_argument('--difficulties', default='xunchang')
    q.add_argument('--seeds', default='1')
    q.add_argument('--real', action='store_true', help='真打（不加血不加攻，透传 --vp-real --vp-ff）')
    q.add_argument('--timeout', type=int, default=0, help='云端单条硬时限（秒；0＝按实测/预算自动留 2 倍）')
    q.add_argument('--wait', type=int, default=540)
    for c in ('run', 'cloud'):
        sub.choices[c].add_argument('--lose', default=None, help='故意打输一次的地方（必胜默认 opening,10,35,36；真打默认空）')
        sub.choices[c].add_argument('--minutes', type=int, default=None)
    q = sub.add_parser('table')
    q.add_argument('files', nargs='+')
    q = sub.add_parser('verify-clean')
    q.add_argument('files', nargs='+')
    a = p.parse_args()
    if a.cmd == 'table':
        table([w for f in a.files for w in load(f)])
        return 0
    if a.cmd == 'verify-clean':
        return verify_clean(a.files)
    return run(a) if a.cmd == 'run' else cloud(a)


if __name__ == '__main__':
    sys.exit(main())
