#!/usr/bin/env python3
"""启封走线：让虚拟玩家把一条线从新开档走到结局，查走不走得通（T976）。

  走线.py run famine                      寻常、必胜，走完一整条线，打印汇总表
  走线.py run war --difficulty jiusi --seed 3 --lose opening,10,35
  走线.py run plague --real --minutes 60  真打（不加血不加攻，照虚拟玩家的养成配装）
  走线.py run death --resume <目录>/snap/saves/floor_20_1.json   从某一层的存档接着走，用来复现
  走线.py cloud --name t976 --lines war,death --difficulties xunchang   放云端跑（经 云端量数.py）
  走线.py table <walk.json 或云端 merged.json>…   只出汇总表

一层走 25 分钟没过、或画面 1800 帧（战斗 7200 帧）没变化记一次卡，连着三次收工。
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
KINDS = ['卡死', '卡住', '走不动', '报错', '落点', '走不到', '层数', '剧情', '没给', '重复给', '存档', '存读不一致', '必胜没赢', '必输没输', '加成没减净']


def walk_args(line, level, seed, lose):
    out = ['--vp-line=' + line, '--vp-difficulty=' + level, '--vp-seed=%s' % seed]
    # 证道一命通关，输一次档就没了，不故意输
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


def table(walks):
    head = ['%s·%s' % (LINES[w['line']], LEVELS.get(w['difficulty'], '接着走')) for w in walks]
    print('| 层 | ' + ' | '.join(head) + ' |\n|' + ' --- |' * (len(walks) + 1))
    for f in range(1, 37):
        print('| %d | ' % f + ' | '.join(cell(w, f) for w in walks) + ' |')
    print('| 走到结局 | ' + ' | '.join('是' if w['cleared'] else '否' for w in walks) + ' |')
    print('| 存读对比／故意输 | ' + ' | '.join('%d 次／%s' % (w['saves'], '、'.join(w['lost']) or '无') for w in walks) + ' |')
    for w, h in zip(walks, head):
        for i in w['issues']:
            print('- %s 第 %d 层【%s】%s（地图 %s）' % (h, i['floor'], KINDS[int(i['code'])], i.get('what') or i.get('ref'), i['map']))


def run(a):
    name = '%s_%s_%s%s' % (a.line, a.difficulty, a.seed, '_real' if a.real else '')
    out = OUT / name
    out.mkdir(parents=True, exist_ok=True)
    result = out / 'walk.json'
    result.unlink(missing_ok=True)
    args = walk_args(a.line, a.difficulty, a.seed, a.lose) + ['--vp-tag=_walk_' + name, '--vp-out=%s' % out, '--vp-snapshot-dir=%s' % (out / 'snap'),
                                                      '--vp-walk-json=%s' % result, '--vp-verbose', '--vp-minutes=%d' % a.minutes]
    if a.real:
        args += ['--vp-real', '--vp-ff']
    if a.resume:
        args.append('--vp-resume=%s' % Path(a.resume).resolve())
    cmd = [sys.executable, str(HERE / '占槽.py'), '--label', 'walk_' + name, '--', 'perl', '-e', 'alarm shift; exec @ARGV', str((a.minutes + 5) * 60),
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
    args = walk_args('{line}', '{level}', '{SEED}', a.lose) + ['--vp-walk-json={OUT}.json', '--vp-minutes=%d' % a.minutes]
    lines, levels = a.lines.split(','), a.difficulties.split(',')
    cmd = [sys.executable, str(HERE / '云端量数.py'), 'run', SCENE, '--name', a.name, '--seeds', a.seeds, '--shards', str(min(8, len(lines) * len(levels))),
           '--jobs', '2', '--no-check', '--wait', str(a.wait), '--each', 'line=' + a.lines, '--each', 'level=' + a.difficulties, '--'] + args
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
    q.add_argument('--wait', type=int, default=540)
    for c in ('run', 'cloud'):
        sub.choices[c].add_argument('--lose', default='opening,10,35,36', help='故意打输一次的地方：opening 或层号')
        sub.choices[c].add_argument('--minutes', type=int, default=60)
    q = sub.add_parser('table')
    q.add_argument('files', nargs='+')
    a = p.parse_args()
    if a.cmd == 'table':
        table([w for f in a.files for w in load(f)])
        return 0
    return run(a) if a.cmd == 'run' else cloud(a)


if __name__ == '__main__':
    sys.exit(main())
