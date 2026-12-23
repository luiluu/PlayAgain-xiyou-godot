#!/usr/bin/env python3
"""T867 汇总：峰值/*.json、峰值93/*.json、首领/*.jsonl → 汇总_输出.md、峰值_逐人.json、首领_逐例.json。用法：先 tar xJf 原始数据.tar.xz，再 python3 汇总.py"""
import glob, json, os, statistics as st
from collections import defaultdict
H = os.path.dirname(os.path.abspath(__file__)); R = os.path.abspath(H + '/../../../../..')
X = R + '/03_再刷重制_Godot/01_Godot工程/modes/xiyou'
BL = json.load(open(X + '/tianqi_data/base_line.json'))['actors']
NAME = {x['id']: x['name'] for x in json.load(open(X + '/generated/db/Actors.json')) if x}
NAME.update({180: '五条悟', 181: '芙空', 182: '咩咩子', 93: '炭治郎'})
SRW = json.load(open(X + '/tianqi_data/skill_rework.json')); TT = {a: t for t in ('超强者', '强者') for a in SRW['tiers'][t]}; TT.update({181: '超强者', 182: '超强者'})  # 两个新角色按 T687 口径算超强者
OLD = {r['a']: r for r in json.load(open(H + '/../../luiluu_t687/T687_量数/峰值_逐人.json'))}
RG = {'超强者': (252, 348), '强者': (149, 225), '弱者': (75, 125)}
SUP = {107, 175, 176, 177}
O = []; p = lambda *a: O.append(' '.join(map(str, a))); med = st.median
nm = lambda a: f'{a} {NAME.get(a, "")}'.replace('|', '')
def role(a): return str(BL.get(str(a), {}).get('role', '输出' if a in (181, 182) else '?'))
cls = lambda a: '输出' if role(a) in ('输出', '均衡') else '辅助'
# ---- 峰值 ----
val = defaultdict(dict); info = {}
for f in sorted(glob.glob(H + '/峰值/s*.json')):
    s = int(os.path.basename(f)[1:].split('_')[0])
    for r in json.load(open(f))['rows']:
        a = r['actor']; val[a][s] = (r['peak_base'] if a == 179 else r['peak']) / 4000
        info.setdefault(a, dict(tier=TT.get(a, '弱者'), sk=[]))['sk'].append(r.get('skill'))
for b in ('sun', 'water'):
    f = f'{H}/峰值93/{b}.json'
    if os.path.exists(f):
        k = 93 if b == 'sun' else 93.5
        for i, r in enumerate(json.load(open(f))['seeds'], 1): val[k][i] = r['eq_wan']
        info[k] = dict(tier='强者', sk=[])
NAME[93] = '炭治郎·日呼'; NAME[93.5] = '炭治郎·水呼'
P = []
for a, v in val.items():
    xs = list(v.values()); lo, hi = RG[info[a]['tier']]; m = med(xs); o = OLD.get(a)
    P.append(dict(a=a, name=NAME.get(int(a) if a != 93.5 else a, ''), tier=info[a]['tier'], cls=cls(int(a)), n=len(xs), m=round(m, 1), lo=round(min(xs), 1), hi=round(max(xs), 1),
        gap=round(m - lo, 1) if m < lo else round(m - hi, 1) if m > hi else 0, t687=round(o['m0'] / 4000, 1) if o and o.get('m0') else None, sk=st.mode(info[a]['sk']) if info[a]['sk'] else None))
P.sort(key=lambda r: (list(RG).index(r['tier']), -r['m'])); json.dump(P, open(H + '/峰值_逐人.json', 'w'), ensure_ascii=False, indent=0)
p('# T867 汇总（脚本输出）\n\n## A 单招峰值，等效万\n'); p('种子数', sorted({r['n'] for r in P}), '人数', len(P))
p('\n| 档 | 口径 | 人数 | 最低 | 中位 | 最高 | 区间内 | 低于下沿 | 高于上沿 |\n|---|---|---|---|---|---|---|---|---|')
MD = {}
for t in RG:
    for lab, fn in (('全部', lambda r: 1), ('输出', lambda r: r['cls'] == '输出'), ('辅助', lambda r: r['cls'] == '辅助'), ('去四名辅助', lambda r: r['a'] not in SUP)):
        xs = [r for r in P if r['tier'] == t and fn(r) and r['a'] != 146]
        if lab == '去四名辅助' and t != '超强者' or not xs: continue
        ms = [r['m'] for r in xs]; MD[t, lab] = (med(ms), max(ms), min(ms))
        p(f'| {t} | {lab} | {len(xs)} | {min(ms):.0f} | {med(ms):.0f} | {max(ms):.0f} | {sum(r["gap"] == 0 for r in xs)} | {sum(r["gap"] < 0 for r in xs)} | {sum(r["gap"] > 0 for r in xs)} |')
wk = MD['弱者', '全部']
for l in ('全部', '去四名辅助'):
    s = MD['超强者', l]; p(f'\n超÷弱（{l}）：中位÷中位 {s[0]/wk[0]:.2f}；最高÷最高 {s[1]/wk[1]:.2f}')
p('\n### 逐人\n\n| 档 | 角色 | 定位 | 中位 | 范围 | 离边 | T687 时 | 倍数 |\n|---|---|---|---|---|---|---|---|')
for r in P:
    p(f"| {r['tier']} | {r['a']} {r['name']} | {role(int(r['a']))} | {r['m']} | {r['lo']}～{r['hi']} | {r['gap'] or ''} | {r['t687'] or ''} | {round(r['m']/r['t687'],2) if r['t687'] else ''} |")
# ---- 首领 ----
B = defaultdict(dict); bad = 0
for f in glob.glob(H + '/首领/*.jsonl'):
    for l in open(f):
        r = json.loads(l)
        if r['aborted'] or r['err']: bad += 1; continue
        B[r['mode']][r['case'], r['floor'], r['seed']] = r
p('\n## B 首领实战\n\n中止或报错', bad, '场；各批场数', {k: len(v) for k, v in B.items()})
def dpt(r, i, n): t = r['trace'][:n]; return t[-1][i] / len(t) if t else 0
def ratio(x, y, c, i, fl=None, n=8):  # 同层同种子，两边都取前 min(回合) 回合
    q = []
    for k, a in x.items():
        b = y.get(k)
        if k[0] != c or not b or fl and k[1] != fl: continue
        m = min(n, len(a['trace']), len(b['trace'])); u, v = dpt(a, i, m), dpt(b, i, m)
        if u > 0 and v > 0: q.append(u / v)
    return q
N, Q = B['now'], B['old']; cases = sorted({k[0] for k in N}, key=lambda c: (c[0], int(c[1:])))
tier = {int(r['a']): r['tier'] for r in P}; J = []
f2 = lambda q: f'{med(q):.2f}' if q else '—'
p('\n### B1 逐层：现在（旧）\n\n| 谁 | 层 | 胜 | 旧胜 | 回合中位 | 旧 | 主核每回合（万） | 旧 | 全队每回合（万） | 旧 | 剩血 |\n|---|---|---|---|---|---|---|---|---|---|---|')
for c in cases:
    lab = nm(int(c[1:])) if c[0] == 'a' else '队' + c[1:]
    for fl in (28, 31, 36):
        a, b = [[r for k, r in z.items() if k[0] == c and k[1] == fl] for z in (N, Q)]
        if not a or not b: continue
        g = lambda z, k: med([r[k] for r in z])
        d = lambda z: med([sum(r['dmg'].values()) / max(1, r['turns']) for r in z])
        fc = lambda z: f"{g(z,'focus_dpt')/4000:.0f}" if c[0] == 'a' else ''
        p(f"| {lab} | {fl} | {sum(r['won'] for r in a)}/{len(a)} | {sum(r['won'] for r in b)}/{len(b)} | {g(a,'turns'):.0f} | {g(b,'turns'):.0f} | {fc(a)} | {fc(b)} | {g(a,'team_dpt')/4000:.0f} | {g(b,'team_dpt')/4000:.0f} | {g(a,'left'):.0%} |")
p('\n### B2 拆账：每回合伤害「现在 ÷ 没有这项改动」，前 8 回合同种子配对中位（单人看主核，队伍看全队）\n\n| 谁 | 档 | 对旧版 | 四分位 | 配对 | 去再动换伤 | 防具元素 | 收武器 | 调系数 | 拆旧顶 | 浸染 | 单止戈 | 单斩风 | 单其它 | 连乘 | 28 层 | 31 层 | 36 层 |\n' + '|---' * 18 + '|')
for c in cases:
    i = 0 if c[0] == 'a' else 1; w = ratio(N, Q, c, i); qs = st.quantiles(w, n=4) if len(w) > 3 else [0, 0, 0]
    parts = {m: ratio(N, B[m], c, i) for m in ('act', 'armor', 'weapon', 'tune', 'cap', 'jinran', 'w_zhige', 'w_zhanfeng', 'w_other')}; pr = 1
    for m, q in parts.items(): pr *= med(q) if q and not m.startswith('w_') else 1
    t = tier.get(int(c[1:]), '') if c[0] == 'a' else ''; lab = nm(int(c[1:])) if c[0] == 'a' else '队' + c[1:]
    J.append(dict(c=c, tier=t, total=med(w) if w else None, **{m: med(q) if q else None for m, q in parts.items()}))
    p(f"| {lab} | {t} | {f2(w)} | {qs[0]:.2f}～{qs[2]:.2f} | {len(w)} | " + ' | '.join(f2(q) for q in parts.values()) + f' | {pr:.2f} | ' + ' | '.join(f2(ratio(N, Q, c, i, fl)) for fl in (28, 31, 36)) + ' |')
p('\n### B4 试补法（内存里改，首领台）\n\n| 补法 | 谁 | 补后÷现在 | 28 | 31 | 36 | 补后主核 28／31／36（万） |\n|---|---|---|---|---|---|---|')
for m in ('fix', 'best'):
    for c in sorted({k[0] for k in B[m]}):
        e = '／'.join(f"{med([r['focus_dpt'] for k, r in B[m].items() if k[0] == c and k[1] == fl])/4000:.0f}" for fl in (28, 31, 36))
        p(f"| {m} | {nm(int(c[1:]))} | {f2(ratio(B[m], N, c, 0, None, 25))} | " + ' | '.join(f2(ratio(B[m], N, c, 0, fl, 25)) for fl in (28, 31, 36)) + f' | {e} |')
for pre in ('s', 'best_s'):
    fx = defaultdict(list)
    for f in glob.glob(H + f'/峰值补/{pre}[0-9]*.json'):
        for r in json.load(open(f))['rows']: fx[r['actor']].append(r['peak'] / 4000)
    p(f"\n试补法峰值（{'fix' if pre == 's' else 'best'}）：", '；'.join(f'{nm(a)} {med(v):.1f}（{min(v):.0f}～{max(v):.0f}，{len(v)} 种子）' for a, v in fx.items()))
FO = {}; FX = []
for f in glob.glob(H + '/三敌/*.json'):
    for r in json.load(open(f))['rows']:
        if r.get('skip'): FX.append(('没装备可配', r['actor'])); continue
        v = (med(r['f1']) / 4000, med(r['f3']) / 4000 if 'f3' in r else 0)
        if r['fix']: FX.append((r['fix'], nm(r['actor']), round(v[0]), round(v[1]), round(v[1] / v[0], 2)))
        else: FO[r['actor']] = v
p('\n## C 一敌和三敌木桩：12 回合每回合伤害（万，三敌是三只合计）\n\n| 档 | 定位 | 人数 | 一敌中位 | 三敌中位 | 三敌÷一敌中位 |\n|---|---|---|---|---|---|')
FM = {}
for t in RG:
    for cl in ('输出', '辅助'):
        q = [FO[a] for a in FO if tier.get(a) == t and cls(a) == cl]; FM[t, cl] = [med([x[i] for x in q]) for i in (0, 1)]
        p(f"| {t} | {cl} | {len(q)} | {FM[t, cl][0]:.0f} | {FM[t, cl][1]:.0f} | {med([x[1] / max(.01, x[0]) for x in q]):.2f} |")
p('\n补法：', FX, '\n\n| 档 | 角色 | 定位 | 一敌 | 三敌 | 三敌÷一敌 | 一敌占本档同定位中位 | 三敌占 |\n|---|---|---|---|---|---|---|---|')
for a in sorted(FO, key=lambda a: (list(RG).index(tier[a]), -FO[a][1])):
    v, m = FO[a], FM[tier[a], cls(a)]; p(f"| {tier[a]} | {nm(a)} | {role(a)} | {v[0]:.0f} | {v[1]:.0f} | {v[1]/max(.01,v[0]):.2f} | {v[0]/m[0]:.0%} | {v[1]/m[1]:.0%} |")
p('\n### B3 按档：主核每回合伤害（万）中位\n\n| 档 | 28 | 31 | 36 | 对旧版中位 | 胜 | 旧胜 |\n|---|---|---|---|---|---|---|')
for t in RG:
    cs = [c for c in cases if c[0] == 'a' and tier.get(int(c[1:])) == t]
    if not cs: continue
    e = [f"{med([med([r['focus_dpt'] for k, r in N.items() if k[0]==c and k[1]==fl])/4000 for c in cs]):.0f}" for fl in (28, 31, 36)]
    win = lambda z: f"{sum(r['won'] for k, r in z.items() if k[0] in cs)}/{sum(k[0] in cs for k in z)}"
    p(f"| {t} | " + ' | '.join(e) + f" | {med([j['total'] for j in J if j['c'] in cs]):.2f} | {win(N)} | {win(Q)} |")
json.dump(J, open(H + '/首领_逐例.json', 'w'), ensure_ascii=False, indent=0)
open(H + '/汇总_输出.md', 'w').write('\n'.join(O) + '\n'); print('写好', len(O), '行')
