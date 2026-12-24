#!/usr/bin/env python3
"""T878 选招扫描汇总：读 云端量数.py 的 merged.json（可多份），按角色×权重出表。
用法：汇总.py <merged.json>… [--list]（--list 只列关开关时有毛病的人）"""
import json, sys, collections
G = '03_再刷重制_Godot/01_Godot工程/modes/xiyou/generated/db/'
SECT = ['', '佛门', '蜀山', '绿帽', '唐门', '斧头', '玄心', '混元', '圣光', '龙虎']
A = json.load(open(G + 'Actors.json')); A = A if isinstance(A, list) else list(A.values())
NAME = {a['id']: a['name'] for a in A if a}
rows = []
for p in [x for x in sys.argv[1:] if not x.startswith('--')]:
    for j in json.load(open(p))['jobs'].values():
        for f in (j.get('result') or {}).values():
            rows += f['rows']

def name(i): return '小明·' + SECT[i - 99000] if i > 99000 else NAME.get(i, str(i))

def stat(r):
    """一场：大招能放的回合数、放了几次、放增益／治疗而没放、放弱招没放；连续不出伤最长几次"""
    big = took = by_buff = by_heal = by_weak = 0
    run = best = 0
    for _, turn, sid, cat, tp, b, ratio, hp in r['picks']:
        run = run + 1 if cat in ('buff', 'heal') else 0
        best = max(best, run)
        if b:
            big += 1
            if cat == 'hit' and ratio >= 0.8: took += 1
            elif cat == 'hit': by_weak += 1
            elif cat == 'buff': by_buff += 1
            elif cat == 'heal': by_heal += 1
    return dict(big=big, took=took, buff=by_buff, heal=by_heal, weak=by_weak, run=best)

T = collections.defaultdict(lambda: collections.defaultdict(list))
for r in rows:
    T[(r['actor'], r['tpl'], r['floor'])][r['ai']].append((r, stat(r)))

def agg(l):
    s = lambda k: sum(x[1][k] for x in l)
    m = lambda k: sum(float(x[0][k]) for x in l) / len(l)
    return dict(n=len(l), win=sum(x[0]['won'] for x in l), turns=m('turns'), own=m('own'), team=m('team'), falls=m('falls'),
                big=s('big'), took=s('took'), buff=s('buff'), heal=s('heal'), weak=s('weak'), run=max(x[1]['run'] for x in l))

if __name__ == '__main__':
    only = '--list' in sys.argv
    vs = [v for v in dict.fromkeys(r['ai'] for r in rows)]
    tot = {v: collections.Counter() for v in vs}
    for k in sorted(T):
        off = agg(T[k]['off'])
        bad = (off['big'] >= 2 and off['took'] == 0) or off['run'] > 3
        for v in vs:
            if v not in T[k]: continue
            g = agg(T[k][v])
            c = tot[v]
            c['n'] += g['n']; c['win'] += g['win']; c['turns'] += g['turns'] * g['n']; c['big'] += g['big']; c['took'] += g['took']
            c['buff'] += g['buff']; c['heal'] += g['heal']; c['never'] += g['big'] >= 2 and g['took'] == 0; c['loop'] += g['run'] > 3; c['falls'] += g['falls'] * g['n']
            c['worse'] += g['own'] < off['own'] * 0.95; c['better'] += g['own'] > off['own'] * 1.05
            if not only or bad:
                print('%s\t%s\t%s\t胜%d/%d\t回合%.1f\t本人%.0f万\t全队%.0f万\t倒%.1f\t大招能放%d 放%d 被增益挤%d 被治疗挤%d 被弱招挤%d\t连续不出伤%d' % (k[0], name(k[0]), v, g['win'], g['n'], g['turns'], g['own'] / 1e4, g['team'] / 1e4, g['falls'], g['big'], g['took'], g['buff'], g['heal'], g['weak'], g['run']))
    print('== 合计')
    for v, c in tot.items():
        print(v, dict((k, round(x, 1)) for k, x in c.items()))
