#!/usr/bin/env python3
"""抽 16 场照游戏的路真开（地图场景 → start_battle → 战斗场景），和 调怪表.py 存下的取数逐项对。
  python3 抽对.py 取数.json [结果.md]        # 有一项对不上就退出 1
  python3 抽对.py --补 取数.json [结果.md]   # 只抽后来补的传承者和 825 那 6 场"""
import json
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import 起引擎  # noqa: E402

PICK = [('T458@22', 'jianxian', '守层者'), ('T466@30', 'zhengdao', '守层者'), ('T469@34', 'jiusi', '守层者（鸿钧）'), ('T28@5', 'xunchang', '守层者'), ('T788@15', 'jianxian', '事件首领'),
        ('T2022@22', 'lianyu', '剑道争锋'), ('T2020@13', 'jianxian', '剑道争锋'), ('X10', 'jianxian', '心魔'), ('T470@15', 'jiusi', '深渊'), ('Qhong-3', 'jianxian', '七印首领'),
        ('B823@45', 'jianxian', '823 大厅'), ('B824@60/M118', 'zhengdao', '824 在 23 层'), ('T261@-17', 'jianxian', '没层号的地图'), ('T688@-20', 'jianxian', '没层号的地图'),
        ('T2@1', 'jianxian', '普通遇敌'), ('T488@22', 'jiusi', '普通遇敌')]
MORE = [('T772@15', 'jianxian', '传承者'), ('T776@20', 'lianyu', '传承者'), ('T780@25', 'zhengdao', '传承者'), ('T786@25', 'jiusi', '传承者'),
        ('B825@80', 'jianxian', '825 大厅'), ('B825@80/M146', 'zhengdao', '825 在 30 层')]
COL = [('hp', '血量'), ('atk', '物攻'), ('mat', '魔攻'), ('def', '物防'), ('mdf', '魔防'), ('agi', '敏捷'), ('out', '出伤倍率'), ('harm', '固定减伤')]


def main():
    pick = MORE if '--补' in sys.argv else PICK
    limit = None
    argv = []
    it = iter(sys.argv[1:])
    for tok in it:
        if tok == '--补':
            continue
        if tok == '--limit':
            limit = int(next(it))
            continue
        argv.append(tok)
    if limit is not None:
        pick = pick[:limit]
    raw = json.loads(Path(argv[0]).read_text(encoding='utf-8'))
    jobs = {j['key']: j for j in raw['jobs']}
    rows = {(r['key'], r['diff']): r for r in raw['rows']}
    miss = [k for k, _, _ in pick if k not in jobs]
    if miss:
        cand = {k: [q for q in jobs if q.split('@')[0] == k.split('@')[0]] for k in miss}
        sys.exit('取数里没有这几场：%s' % cand)
    live = 起引擎.run({'jobs': [{**jobs[k], 'diff': d} for k, d, _ in pick]}, Path(argv[0]).with_suffix('.抽对.json'), 900, '抽对.gd')
    L, bad, n = ['| 场 | 类 | 档 | 地图 | 上场人数 | 敌人 | 对了几项 | 不同 |', '|---|---|---|--:|--:|---|--:|---|'], list(live['errors']), 0
    got = {(r['key'], r['diff']): r for r in live['rows']}
    for k, d, nm in pick:
        a, b = rows[k, d], got.get((k, d))
        if b is None:
            bad.append((k, d, '没开起来'))
            continue
        diff, same = [], 0
        if len(a['enemies']) != len(b['enemies']):
            diff.append('只数 %d／%d' % (len(a['enemies']), len(b['enemies'])))
        for x, y in zip(a['enemies'], b['enemies']):
            for c, cn in COL + [('id', '敌人号'), ('hidden', '藏着')]:
                n += 1
                eq = abs(x[c] - y[c]) <= 1e-9 * max(1, abs(x[c])) if isinstance(x[c], (int, float)) else x[c] == y[c]
                if eq:
                    same += 1
                else:
                    diff.append('%s %s：取数 %s，游戏里 %s' % (y['name'], cn, x[c], y[c]))
        bad += [(k, d, t) for t in diff]
        L.append('| %s | %s | %s | %d | %d | %s | %d | %s |' % (k, nm, d, b['map'], b['party'], '、'.join(dict.fromkeys(e['name'].strip() for e in b['enemies'])), same, '；'.join(diff) or '无'))
    print('\n'.join(L))
    print('对了 %d 场 %d 项，不同 %d' % (len(got), n, len(bad)), bad[:10])
    if len(argv) > 1:
        Path(argv[1]).write_text('\n'.join(L) + '\n', encoding='utf-8')
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
