#!/usr/bin/env python3
"""T536 抗性矩阵汇总（只读 run.sh 产出的 JSON）。

用法：
  抗性矩阵汇总.py 份额 <基线目录>                       层段 × 十系承伤份额＋纸面有效生命门槛（预算稿配套第四节算式）
  抗性矩阵汇总.py 实打 <系号> <r0f0> <r1f0> <r0f1> <r1f1>  同种子四态逐场比实承（随机词条一路、固定词条一路，另一路空／满）

格子＝层段：31、32、33、34（鸿钧）；35、36 按线分（影子／骑士，线不同敌人不同）。
份额用 taken_raw（每笔实承 ÷ 命中那一系的抗性有效度 ≈ 没有抗性时这一系该吃多少），每场先归一再等权平均（不让 A 档长局压过别的档）。
剔除：事件中止场（aborted）。三态：胜／负／超时。
"""
import json, sys, glob, os, statistics as st
from collections import defaultdict

BASE = [2, 3, 4, 5, 6, 7, 8, 9, 14, 15]
NAME = {'0': '无属性', '2': '火', '3': '冰', '4': '地', '5': '雷', '6': '自然', '7': '奥术', '8': '神圣', '9': '黑暗', '14': '水', '15': '风',
        '11': '虚空', '12': '混沌', '13': '空间', 'na': '未取到'}
RAND_KEYS = {2, 3, 4, 5, 6, 7, 8, 9}  # 随机词条 element_resist 只有物理＋八系（affix_table.elements），水、风没有


def cases(d):
    for p in sorted(glob.glob(os.path.join(d, '*.json'))):
        j = json.load(open(p))
        for tpl, to in j['templates'].items():
            for f, fo in to['floors'].items():
                if 'cases' in fo:
                    for c in fo['cases']:
                        yield tpl, int(f), f, c
                for ln, lo in fo.get('by_line', {}).items():
                    for c in lo['cases']:
                        yield tpl, int(f), f'{f}-{ln}', c


def state(c):
    return '中止' if c.get('aborted') else ('胜' if c['won'] else ('负' if c.get('lost') else '超时'))


def gain(s, x, o):
    """有效生命倍率：没有被测线 1 − s·o；有了 1 − s·(1 −(1−o)(1−x))"""
    return (1 - s * o) / (1 - s * (1 - (1 - o) * (1 - x)))


def shares(d):
    cell = defaultdict(list)
    for tpl, f, key, c in cases(d):
        if c.get('aborted'):
            continue
        raw = dict(c.get('taken_raw', {}))
        if 'h0' in raw:  # 骑士式无属性（XTianqiHorsemen._strike）并进无属性
            raw['0'] = raw.get('0', 0.0) + raw.pop('h0')
        tot = sum(raw.values())
        if tot <= 0:
            continue
        cell[key].append({k: v / tot for k, v in raw.items()})
    out = {}
    for key, lst in cell.items():
        els = sorted({k for x in lst for k in x}, key=lambda k: (k == 'na', int(k) if k.isdigit() else 99))
        out[key] = ({k: sum(x.get(k, 0.0) for x in lst) / len(lst) for k in els}, len(lst))
    return out


def order(k):
    f, _, ln = k.partition('-')
    return (int(f), ln)


def do_shares(d):
    sh = shares(d)
    print('## 层段 × 系承伤份额（taken_raw，每场归一后等权平均；剔事件中止场）\n')
    print('| 格子 | 场数 | ' + ' | '.join(NAME[str(e)] for e in [0] + BASE) + ' | 其余 |')
    print('|---' * (len(BASE) + 4) + '|')
    for key in sorted(sh, key=order):
        s, n = sh[key]
        rest = sum(v for k, v in s.items() if k not in [str(e) for e in [0] + BASE])
        print(f'| {key} | {n} | ' + ' | '.join(f'{s.get(str(e), 0) * 100:.1f}%' for e in [0] + BASE) + f' | {rest * 100:.1f}% |')
    print('\n## 每格最对口的一系与纸面有效生命（≥1.08 算过线；随机词条 x=0.40、固定词条 x=0.30，另一路 o 空／满）\n')
    print('| 格子 | 最对口 | 份额 s | 随机·另一路空 | 随机·另一路满 | 固定·另一路空 | 固定·另一路满 | 纸面判 |')
    print('|---|---|---|---|---|---|---|---|')
    best = {}
    for key in sorted(sh, key=order):
        s, _ = sh[key]
        e = max(BASE, key=lambda e: s.get(str(e), 0.0))
        v = s.get(str(e), 0.0)
        best[key] = e
        r0, r1 = gain(v, 0.40, 0.0), gain(v, 0.40, 0.30)
        f0, f1 = gain(v, 0.30, 0.0), gain(v, 0.30, 0.40)
        rr = (f'{r0:.3f}', f'{r1:.3f}') if e in RAND_KEYS else ('无此词条', '无此词条')
        ok = [g >= 1.08 for g in ([r0, r1] if e in RAND_KEYS else []) + [f0, f1]]
        verdict = '全过' if ok and all(ok) else ('部分过' if any(ok) else '不过')
        print(f'| {key} | {NAME[str(e)]}({e}) | {v * 100:.1f}% | {rr[0]} | {rr[1]} | {f0:.3f} | {f1:.3f} | {verdict} |')
    print('\n## 每一系在哪些格份额最高、最好的一格纸面过不过（没有一格过线的系单列）\n')
    print('| 系 | 份额最高的格 | 份额 | 随机·空 | 固定·空 | 有没有一格过线 |')
    print('|---|---|---|---|---|---|')
    for e in BASE:
        key = max(sh, key=lambda k: sh[k][0].get(str(e), 0.0))
        v = sh[key][0].get(str(e), 0.0)
        r0 = gain(v, 0.40, 0.0) if e in RAND_KEYS else None
        f0 = gain(v, 0.30, 0.0)
        passed = (r0 is not None and r0 >= 1.08) or f0 >= 1.08
        print(f'| {NAME[str(e)]}({e}) | {key} | {v * 100:.1f}% | {"%.3f" % r0 if r0 else "无此词条"} | {f0:.3f} | {"有" if passed else "**没有（单列）**"} |')
    print('\nBEST_JSON ' + json.dumps({k: v for k, v in best.items()}, ensure_ascii=False))


def pair_index(d):
    out = {}
    for tpl, f, key, c in cases(d):
        out[(tpl, key, c.get('team_idx'), c['seed'], c.get('line'))] = (key, c)
    return out


def do_real(e, dirs):
    labels = ['r0f0', 'r1f0', 'r0f1', 'r1f1']
    idx = [pair_index(d) for d in dirs]
    keys = sorted(set(idx[0]).intersection(*idx[1:]), key=lambda k: (order(k[1]), k[0], k[2], k[3]))
    cells = defaultdict(list)
    for k in keys:
        cells[k[1]].append(k)
    print(f'## 系 {NAME[str(e)]}({e})：四态同种子逐场（实承＝本场敌人打我方 HP 伤害合计；每回合实承＝实承 ÷ 回合）\n')
    print('| 格子 | 模板 | 队 | 种子 | 线 | ' + ' | '.join(f'{l} 三态/回合/实承' for l in labels) + ' |')
    print('|---' * (5 + len(labels)) + '|')
    summ = {}
    for cell in sorted(cells, key=order):
        per = {l: {'tot': [], 'pt': [], 'own': [], 'lost': [], 'win': 0, 'n': 0, 'turns': [], 'ab': 0} for l in labels}
        for k in cells[cell]:
            cs = [ix[k][1] for ix in idx]
            row = []
            if any(c.get('aborted') for c in cs):
                for l in labels:
                    per[l]['ab'] += 1
                row = ['中止（整对剔除）'] * len(labels)
            else:
                for l, c in zip(labels, cs):
                    tot = sum(c.get('taken', {}).values())
                    own = c.get('taken', {}).get(str(e), 0.0)
                    p = per[l]
                    p['n'] += 1
                    p['win'] += 1 if c['won'] else 0
                    p['turns'].append(c['turns'])
                    p['tot'].append(tot)
                    p['pt'].append(tot / max(1, c['turns']))
                    p['own'].append(own)
                    p['lost'].append(float(c.get('hp_lost', 0.0)))
                    row.append(f"{state(c)}/{c['turns']}/{tot:,.0f}")
            print(f'| {cell} | {k[0]} | {k[2]} | {k[3]} | {k[4]} | ' + ' | '.join(row) + ' |')
        summ[cell] = per
    print('\n## 每格判（实承比＝没它 ÷ 有它，按每回合实承的合计算；≥1.08 过线）\n')
    print('| 格子 | 场数 | 胜率 r0f0/r1f0/r0f1/r1f1 | 回合中位 | 随机·另一路空 | 随机·另一路满 | 固定·另一路空 | 固定·另一路满 | 本系实承占比(r0f0)：÷公式实承／÷全部掉血 |')
    print('|---|---|---|---|---|---|---|---|---|')
    for cell in sorted(summ, key=order):
        per = summ[cell]
        n = per['r0f0']['n']
        if n == 0:
            print(f'| {cell} | 0 | 全中止 | | | | | | |')
            continue
        pt = {l: sum(per[l]['pt']) for l in labels}
        def r(a, b):
            return pt[a] / pt[b] if pt[b] > 0 else float('nan')
        def mark(v):
            return f'{v:.3f}' + (' ✓' if v >= 1.08 else ' ✗')
        own = sum(per['r0f0']['own']) / max(1e-9, sum(per['r0f0']['tot']))
        own_l = sum(per['r0f0']['own']) / max(1e-9, sum(per['r0f0']['lost']))
        rand_ok = e in RAND_KEYS
        print(f"| {cell} | {n} | " + '/'.join(f"{per[l]['win']}" for l in labels) + f'（共 {n}） | '
              + '/'.join(f"{st.median(per[l]['turns']):g}" for l in labels) + ' | '
              + (f"{mark(r('r0f0', 'r1f0'))} | {mark(r('r0f1', 'r1f1'))}" if rand_ok else '无此词条 | 无此词条') + ' | '
              + f"{mark(r('r0f0', 'r0f1'))} | {mark(r('r1f0', 'r1f1')) if rand_ok else '无此词条'} | {own * 100:.1f}%／{own_l * 100:.1f}% |")


if __name__ == '__main__':
    if sys.argv[1] == '份额':
        do_shares(sys.argv[2])
    else:
        do_real(int(sys.argv[2]), sys.argv[3:7])
