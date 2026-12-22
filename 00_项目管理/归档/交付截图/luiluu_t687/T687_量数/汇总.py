#!/usr/bin/env python3
"""T687 二次复量汇总：峰值（全角色，CAP_NINE 0／1）、五档基准队（各模式）、七印里副本、武器对比 → 汇总_输出.md。
用法：python3 汇总.py（在本目录跑；缺的文件跳过并在输出里记「缺」）。"""
import json, os, glob, statistics, re
from collections import defaultdict
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '../../../../..'))
DB = os.path.join(ROOT, '03_再刷重制_Godot/01_Godot工程/modes/xiyou')
T527 = os.path.join(ROOT, '00_项目管理/归档/交付截图/luiluu_t527/T527_量数/探针')
HP = 0.4
SUP_EXIT = {107, 175, 176, 177}  # D304⑨ 辅助超强者（钟离、谷雨、屠苏、璇）按辅助降档退出单人梯子
D148 = {'超强者': (2520000, 3480000), '强者': (1490000, 2250000), '弱者': (750000, 1250000)}
BL = json.load(open(os.path.join(DB, 'tianqi_data/base_line.json')))['actors']
ACT = {x['id']: x['name'] for x in json.load(open(os.path.join(DB, 'generated/db/Actors.json'))) if x}
OUT = []
def p(*a): OUT.append(' '.join(str(x) for x in a))
def med(xs): return statistics.median(xs) if xs else None
def role(aid): return str(BL.get(str(aid), {}).get('role', '输出' if aid in (181, 182) else '?'))
def cls(aid):
    r = role(aid)
    return '输出' if r in ('输出', '均衡') else '辅助'  # 坦克并进辅助一栏（非输出位）
def nm(aid): return f"{aid} {ACT.get(aid) or {180: '五条悟', 181: '芙空', 182: '咩咩子'}.get(aid, '')}"
def pk(r): return r['peak_base'] if r.get('actor') == 179 else r['peak']

# ---------- A 峰值 ----------
def load_peak(cap, s):
    rows = []
    fs = sorted(glob.glob(os.path.join(HERE, f'峰值/cap{cap}_s{s}_p*.json')))
    xs = sorted(glob.glob(os.path.join(HERE, f'峰值/cap{cap}_s{s}_x.json')))  # 种子 4～10：只补离群／待定的 49 人
    r3 = sorted(glob.glob(os.path.join(HERE, f'峰值/补3人_cap{cap}_s{s}.json')))  # 93／117／146：没有改写伤害招，按实战能放的原招与普攻补量（--raw-fallback）
    r3 += sorted(glob.glob(os.path.join(HERE, f'峰值/补170_cap{cap}_s{s}.json')))  # 镜流贴在上沿，补到 10 种子
    for f in fs + xs + r3:
        rows += json.load(open(f))['rows']
    return rows, len(fs)
peak = defaultdict(lambda: defaultdict(dict))  # peak[cap][actor][seed] = (value, tier, skill)
seeds_have = defaultdict(list)
for cap in (0, 1):
    for s in range(1, 11):
        rows, n = load_peak(cap, s)
        if n == 4:
            seeds_have[cap].append(s)
        for r in rows:
            peak[cap][r['actor']][s] = (pk(r), r['tier'], r.get('skill_name', ''))
p('# T687 二次复量汇总（脚本输出）\n')
p('## A 全角色峰值（T527 炼狱探针口径，显示值；等效＝显示÷0.4）\n')
XSEEDS = sorted(int(re.search(r'_s([0-9]+)_x', os.path.basename(f)).group(1)) for f in glob.glob(os.path.join(HERE, '峰值/cap0_s*_x.json')))
p(f"种子（4 片齐的）：CAP_NINE=0 {seeds_have[0]}；CAP_NINE=1 {seeds_have[1]}；离群补种子（49 人）：{XSEEDS}\n")
actors = sorted(set(peak[0]) | set(peak[1]))
t527 = {}
for s in (1, 2, 3):
    f = os.path.join(T527, f's{s}.json')
    if os.path.exists(f):
        for r in json.load(open(f))['rows']:
            t527.setdefault(r['actor'], {})[s] = pk(r)
rowsA = []
for a in actors:
    v0 = [peak[0][a][s][0] for s in peak[0][a]]
    v1 = [peak[1][a][s][0] for s in peak[1][a]]
    tier = (list(peak[0][a].values()) or list(peak[1][a].values()))[0][1]
    skill = (list(peak[0][a].values()) or list(peak[1][a].values()))[0][2]
    m0, m1 = med(v0), med(v1)
    both = [s_ for s_ in peak[0][a] if s_ in peak[1][a] and peak[1][a][s_][0]]
    r_cap = med([peak[0][a][s_][0] / peak[1][a][s_][0] for s_ in both]) if both else None  # 同种子配对比的中位
    old = med(list(t527.get(a, {}).values())) if a in t527 else None
    rowsA.append(dict(a=a, tier=tier, cls=cls(a), role=role(a), m0=m0, m1=m1, r_cap=r_cap, old=old, v0=v0, skill=skill))
CANG = 146  # 苍龙破晓：五招没改写，统计按不含／含各出一版；离群倍数一律对「不含」的中位
# 档内中位与离群
tier_med = {}
for t in D148:
    for c in ('输出', '辅助'):
        xs = [x['m0'] for x in rowsA if x['tier'] == t and x['cls'] == c and x['m0'] and x['a'] != CANG]
        tier_med[(t, c)] = med(xs)
for VER, LAB in ((0, '不含 146 苍龙破晓'), (1, '含 146 苍龙破晓')):
    ROWS = [x for x in rowsA if VER or x['a'] != CANG]
    p(f'### A1 档 × 定位分布（{LAB}；CAP_NINE=0，全部种子中位，等效万）\n')
    p('| 档 | 定位 | 人数 | 最低 | 中位 | 最高 | 最高的人 | D148 区间 |')
    p('|---|---|---|---|---|---|---|---|')
    for t, (lo, hi) in D148.items():
        for c in ('输出', '辅助'):
            xs = sorted([x for x in ROWS if x['tier'] == t and x['cls'] == c and x['m0']], key=lambda x: x['m0'])
            if not xs: continue
            p(f"| {t} | {c} | {len(xs)} | {xs[0]['m0']/HP/1e4:.0f} | {med([x['m0'] for x in xs])/HP/1e4:.0f} | {xs[-1]['m0']/HP/1e4:.0f} | {nm(xs[-1]['a'])} | {lo/1e4:.0f}～{hi/1e4:.0f} |")
    p(f'\n### A2 超÷弱（{LAB}；各档顶，等效）\n')
    p('| 口径 | 种子 | 超强者顶 | 弱者顶 | 超÷弱 |')
    p('|---|---|---|---|---|')
    for cap in (0, 1):
        for s in seeds_have[cap]:
            for lab, flt in (('全角色', lambda a: True), ('全角色去 D304⑨辅助超强者', lambda a: a not in SUP_EXIT), ('T527 23 人', lambda a: a in t527), ('T527 23 人去 D304⑨', lambda a: a in t527 and a not in SUP_EXIT)):
                sup = [(peak[cap][a][s][0], a) for a in peak[cap] if (VER or a != CANG) and s in peak[cap][a] and peak[cap][a][s][1] == '超强者' and flt(a)]
                wk = [(peak[cap][a][s][0], a) for a in peak[cap] if (VER or a != CANG) and s in peak[cap][a] and peak[cap][a][s][1] == '弱者' and flt(a)]
                if sup and wk:
                    S, W = max(sup), max(wk)
                    p(f"| CAP_NINE={cap} {lab} | {s} | {nm(S[1])} {S[0]/HP/1e4:.0f} 万 | {nm(W[1])} {W[0]/HP/1e4:.0f} 万 | **{S[0]/W[0]:.2f}×** |")
    p('\n全部种子中位口径（每人取全部种子中位后比档顶）：\n')
    _st = max((x['m0'], x['a']) for x in ROWS if x['tier'] == '强者' and x['m0']); _wk = max((x['m0'], x['a']) for x in ROWS if x['tier'] == '弱者' and x['m0']); _su = max((x['m0'], x['a']) for x in ROWS if x['tier'] == '超强者' and x['m0'])
    p(f"强者顶 {nm(_st[1])} {_st[0]/HP/1e4:,.0f} 万；强÷弱 {_st[0]/_wk[0]:,.2f}×；超÷强 {_su[0]/_st[0]:.3g}×\n")
    p('| 口径 | 超强者顶 | 弱者顶 | 超÷弱 |')
    p('|---|---|---|---|')
    for lab, flt in (('全角色', lambda a: True), ('全角色去 D304⑨辅助超强者', lambda a: a not in SUP_EXIT), ('T527 23 人', lambda a: a in t527), ('T527 23 人去 D304⑨', lambda a: a in t527 and a not in SUP_EXIT)):
        sup = [(x['m0'], x['a']) for x in ROWS if x['tier'] == '超强者' and x['m0'] and flt(x['a'])]
        wk = [(x['m0'], x['a']) for x in ROWS if x['tier'] == '弱者' and x['m0'] and flt(x['a'])]
        if sup and wk:
            S, W = max(sup), max(wk)
            p(f"| {lab} | {nm(S[1])} {S[0]/HP/1e4:.0f} 万 | {nm(W[1])} {W[0]/HP/1e4:.0f} 万 | **{S[0]/W[0]:.2f}×** |")
p('\n### A4 常规招总涨幅 r（二次复量 ÷ T527 一轮，同 23 人、各自全部种子中位）\n')
p('| 档 | 定位 | 人数 | r 最低 | r 中位 | r 最高 | 逐人 |')
p('|---|---|---|---|---|---|---|')
for t in D148:
    for c in ('输出', '辅助'):
        xs = sorted([x for x in rowsA if x['tier'] == t and x['cls'] == c and x['m0'] and x['old']], key=lambda x: x['m0'] / x['old'])
        if not xs: continue
        rs = [x['m0'] / x['old'] for x in xs]
        p(f"| {t} | {c} | {len(xs)} | {min(rs):.2f} | {med(rs):.2f} | {max(rs):.2f} | {'、'.join(nm(x['a']) + ' ' + format(x['m0'] / x['old'], '.2f') for x in xs)} |")
p('\n### A3 逐人（CAP_NINE=0 全部种子中位／CAP_NINE=1 种子 1～3 中位、r_cap＝同种子 0÷1 配对比的中位、比 T527、档内倍数）\n')
p('| 角色 | 档 | 定位 | 峰值招 | 拆顶后（等效万） | 旧顶（等效万） | r_cap | 比 T527 | ÷档内中位 | D148 | 逐种子（拆顶后，显示） |')
p('|---|---|---|---|---|---|---|---|---|---|---|')
for x in sorted(rowsA, key=lambda x: ({'超强者': 0, '强者': 1, '弱者': 2}.get(x['tier'], 3), -(x['m0'] or 0))):
    lo, hi = D148.get(x['tier'], (0, 9e18))
    E = (x['m0'] or 0) / HP
    flag = '过' if lo <= E <= hi else ('**高**' if E > hi else '低')
    tm = tier_med.get((x['tier'], x['cls']))
    rel = f"{x['m0']/tm:.2f}" if (tm and x['m0']) else '—'
    p(f"| {nm(x['a'])} | {x['tier']} | {x['role']} | {x['skill']} | {E/1e4:.1f} | {(x['m1'] or 0)/HP/1e4:.1f} | {x['r_cap']:.3f} | {('%.2f' % (x['m0']/x['old'])) if x['old'] else '—'} | {rel} | {flag} | {'/'.join(str(int(v)) for v in x['v0'])} |" if x['r_cap'] else f"| {nm(x['a'])} | {x['tier']} | {x['role']} | {x['skill']} | {E/1e4:.1f} | — | — | — | {rel} | {flag} | |")
rc = [x['r_cap'] for x in rowsA if x['r_cap']]
if rc:
    p(f"\nr_cap 全员：最低 {min(rc):.3f}、中位 {med(rc):.3f}、最高 {max(rc):.3f}；≠1 的 {sum(1 for v in rc if abs(v-1) > 1e-6)} 人。")
json.dump(rowsA, open(os.path.join(HERE, '峰值_逐人.json'), 'w'), ensure_ascii=False, indent=1)

# ---------- B 五档 ----------
def load_modes(sub):
    out = {}
    for f in glob.glob(os.path.join(HERE, sub, '*.json')):
        d = json.load(open(f))
        m = d['meta']['mode']
        for tpl, tr in d['results'].items():
            for fl, fd in tr['floors'].items():
                for c in fd['cases']:
                    key = (tpl, int(fl), c['team_idx'], c['seed'], c['line'], c.get('seal', ''))
                    out.setdefault(m, {})[key] = c
    return out
def table(modes, title, order):
    p(f'\n## {title}\n')
    p('| 模式 | 档 | 层 | 胜/有效场（中止） | 回合中位 | 倒地合计 |')
    p('|---|---|---|---|---|---|')
    for m in order:
        if m not in modes: p(f'| {m} | 缺 | | | | |'); continue
        g = defaultdict(list)
        for k, c in modes[m].items():
            g[(k[0], k[1])].append(c)
        for (tpl, fl) in sorted(g, key=lambda x: ('XABCD'.find(x[0]), x[1])):
            cs = g[(tpl, fl)]
            kept = [c for c in cs if c['state'] != 'aborted']
            w = sum(1 for c in kept if c['state'] == 'won')
            p(f"| {m} | {tpl} | {fl} | {w}/{len(kept)}（{len(cs)-len(kept)}） | {med([c['turns'] for c in kept])} | {sum(c.get('falls_total', 0) for c in kept)} |")
def paired(modes, a, b, label):
    if a not in modes or b not in modes: p(f'\n### {label}：缺 {a if a not in modes else b}\n'); return
    ks = [k for k in modes[a] if k in modes[b]]
    flips = defaultdict(int); dt = []; dpt_r = []
    per = defaultdict(lambda: [0.0, 0, 0.0, 0])
    for k in ks:
        x, y = modes[a][k], modes[b][k]
        if 'aborted' in (x['state'], y['state']): flips['中止'] += 1; continue
        flips[f"{y['state']}→{x['state']}"] += 1
        if x['state'] == y['state'] == 'won': dt.append(x['turns'] - y['turns'])
        for aid, v in x.get('dealt', {}).items():
            per[aid][0] += v; per[aid][1] += x.get('acts', {}).get(aid, 0)
        for aid, v in y.get('dealt', {}).items():
            per[aid][2] += v; per[aid][3] += y.get('acts', {}).get(aid, 0)
    p(f"\n### {label}（{a} 对 {b}，同队同种子配对 {len(ks)} 场）\n")
    p('三态转移：' + '，'.join(f'{k} {v}' for k, v in sorted(flips.items())))
    same = sum(1 for k in ks if modes[a][k]['state'] == modes[b][k]['state'] and modes[a][k]['turns'] == modes[b][k]['turns'] and modes[a][k].get('dealt') == modes[b][k].get('dealt'))
    p(f"\n逐场完全相同（三态、回合、每人打掉的血都一样）：{same}/{len(ks)} 场")
    if dt: p(f"\n两边都赢的 {len(dt)} 场回合差（{a}−{b}）：中位 {med(dt)}，均值 {statistics.mean(dt):.2f}，范围 {min(dt)}～{max(dt)}")
    rows = []
    for aid, (d1, n1, d0, n0) in per.items():
        if n1 and n0 and d0 > 0:
            rows.append((int(aid), d1 / n1, d0 / n0, (d1 / n1) / (d0 / n0)))
    if rows:
        p('\n每人每次出手打掉的敌人血（含追击／连击；被血量夹住的会偏低）：\n')
        p('| 角色 | 档 | 定位 | ' + a + ' | ' + b + ' | 比 |')
        p('|---|---|---|---|---|---|')
        for aid, x1, x0, r in sorted(rows, key=lambda t: -t[3]):
            tier = BL.get(str(aid), {}).get('tier', '') or {x['a']: x['tier'] for x in rowsA}.get(aid, '')
            p(f"| {nm(aid)} | {tier} | {role(aid)} | {x1:,.0f} | {x0:,.0f} | {r:.3f} |")
main = load_modes('五档')
abl = load_modes('消融')
both = dict(abl); both.update({('main_' + k): v for k, v in main.items()})
table(main, 'B1 五档基准队主网格（31～36 层，35／36 四线全打）', ['full_uncap', 'bare_cap'])
paired(main, 'full_uncap', 'bare_cap', 'B2 养成线叠满（拆顶后）对 D271 原配装（现网旧顶）')
if 'bare_uncap' in main:
    table(main, 'B2b D271 原配装旧顶关（bare_uncap）', ['bare_uncap'])
    paired(main, 'bare_uncap', 'bare_cap', 'B2c D271 原配装：拆顶 对 旧顶（同 T675／T692 量数配装）')
jmain = load_modes('五档_浸染')  # 协调 12-16：调怪以浸染开着的主网格为准，关着的 full_uncap 留作对照
if jmain:
    table(jmain, 'B1j 五档基准队主网格·法宝浸染开（稳档器灵，31～36 层，调怪以此为准）', ['jinran'])
    paired({'jinran': jmain['jinran'], 'full_uncap': main.get('full_uncap', {})}, 'jinran', 'full_uncap', 'B2j 主网格浸染开 对 关（都是叠满拆顶）')
    paired({'jinran': jmain['jinran'], 'bare_cap': main.get('bare_cap', {})}, 'jinran', 'bare_cap', 'B2k 主网格浸染开叠满 对 D271 原配装旧顶')
table(abl, 'B3 消融网格（35／36 层轮线）', ['full_cap', 'no_lianji', 'no_yingyuan', 'yingyuan_multi', 'jinran', 'armor_final'])
# 消融对照用主网格 full_uncap 里同键的场（35/36 轮线那一条在主网格里也有）
ref = main.get('full_uncap', {})
for m, lab in [('full_cap', 'B4 拆顶：旧顶开（full_cap）对拆顶（full_uncap）'), ('no_lianji', 'B5 道法连击：去掉 对 有'),
               ('no_yingyuan', 'B6 映元：去掉 对 有'), ('yingyuan_multi', 'B7 映元限次：不限 对 限'), ('jinran', 'B8 法宝浸染器灵稳档：开 对 关'),
               ('armor_final', 'B9 事项 94 防具单件元素伤终态：终态 1～3% 对 现行 5～20%')]:
    if m in abl:
        paired({m: abl[m], 'full_uncap': ref}, m, 'full_uncap', lab)
# 防具元素增幅持有量
am = defaultdict(list)
for k, c in ref.items():
    for row in c.get('prep', {}).get('armor_amp', []):
        tot = max(row['amp'].values()) if row['amp'] else 0
        am[k[0]].append((row['pieces'], tot))
if am:
    p('\n### B10 D271 配装里普通防具本体元素增幅（单系最大合计、未缩，件数）\n')
    for tpl in sorted(am, key='XABCD'.find):
        xs = am[tpl]
        p(f"- {tpl}：人次 {len(xs)}，带表内防具件数中位 {med([x[0] for x in xs])}，单系合计中位 {med([x[1] for x in xs])}%、最高 {max(x[1] for x in xs)}%")

# ---------- C 里副本 ----------
inner = load_modes('里副本')
if inner:
    p('\n## C 七印里副本（33 层配装，三战连打）\n')
    p('| 模式 | 档 | 印 | 规则 | 通关/有效 | 总回合中位 | 首领回合中位 |')
    p('|---|---|---|---|---|---|---|')
    for m in sorted(inner):
        g = defaultdict(list)
        for k, c in inner[m].items():
            g[(k[0], k[5])].append(c)
        for (tpl, seal) in sorted(g, key=lambda x: ('XABCD'.find(x[0]), x[1])):
            cs = g[(tpl, seal)]; kept = [c for c in cs if c['state'] != 'aborted']
            w = [c for c in kept if c['state'] == 'won']
            p(f"| {m} | {tpl} | {seal} | {cs[0].get('rule','')} | {len(w)}/{len(kept)} | {med([c['turns'] for c in kept])} | {med([c['boss_turns'] for c in w])} |")

# ---------- D 武器 ----------
p('\n## D 破印兵器／七印武器单人木桩（T773 口径，同级普通不朽＝1.00）\n')
for f in sorted(glob.glob(os.path.join(HERE, '武器_t773bench/*.log'))):
    for line in open(f, encoding='utf-8', errors='replace'):
        if line.startswith('T773|'):
            p('- `' + line.strip() + '`')
p('\n## D2 武器逐种子（÷ 同级普通不朽，同种子配对；T687W）\n')
KN = {'seal': '破印阶', 'seal_off': '破印阶，关固有', 'qiyin': '七印武器', 'qiyin_same': '七印武器，同词条', }
def kn(k):
    m = re.match(r'qiyin_b(\d+)(?:r(\d+))?(?:h(\d+))?$', k)
    if KN.get(k) or not m: return KN.get(k, k)
    return f"改法：补段 5→{m[1]}，每段 5%→{m[2] or 5}%" + (f"，红印攻次 +1→+{m[3]}" if m[3] is not None else "")

p('| 武器 | 角色 | 规则 | 哪一种 | 中位 | 最低～最高 | 10 个种子 |')
p('|---|---|---|---|---|---|---|')
for k, w in (('zhanfeng', '斩风／止戈'), ('dunfeng', '钝锋／同印太刀'), ('zhihu', '赤铜指虎／同印拳套')):
    lines = [l for f in sorted(glob.glob(os.path.join(HERE, f'武器_逐种子/{k}*.log'))) if '首跑部分' not in f for l in open(f, encoding='utf-8', errors='replace')]
    for line in lines:
        if line.startswith('T687W|'):
            c = line.strip().split('|'); kv = dict(x.split('=', 1) for x in c[5:])
            p(f"| {w} | {nm(int(c[2].split()[0]))} | {dict(hui='灰印', mo='默印').get(c[3], '无')} | {kn(c[4])} | {float(kv['med']):.2f} | {float(kv['min']):.2f}～{float(kv['max']):.2f} | {kv['seeds']} |")
f = os.path.join(HERE, '武器_逐种子/拆顶_普通武器.log')
if os.path.exists(f):
    p('\n普通不朽武器：拆顶 ÷ 旧顶（同种子，无规则）\n')
    for line in open(f, encoding='utf-8', errors='replace'):
        if line.startswith('T687CAP|'):
            c = line.strip().split('|'); v = [float(x) for x in c[4].split('=')[1].split('/')]
            p(f"- {nm(int(c[2].split()[0]))}：中位 {med(v):.3f}（{min(v)}～{max(v)}）；逐种子 {'/'.join(map(str, v))}")
p('\n## E 换伤支全选（T527 同 23 人，--trade=all，等效万）\n')
TR = defaultdict(dict); TT = {}
for s in (1, 2, 3):
    for f in glob.glob(os.path.join(HERE, f'换伤全选/s{s}_p*.json')):
        for r in json.load(open(f))['rows']: TR[s][r['actor']] = pk(r); TT[r['actor']] = r['tier']
p('| 种子 | 超强者顶 | 强者顶 | 弱者顶 | 超÷弱 | 去四名辅助的超强者顶 | 超÷弱 |')
p('|---|---|---|---|---|---|---|')
for s in sorted(TR):
    def top(t, ex=()):
        a = max((x for x in TR[s] if TT[x] == t and x not in ex), key=lambda x: TR[s][x]); return a, TR[s][a]
    a, b, c, e = top('超强者'), top('强者'), top('弱者'), top('超强者', SUP_EXIT)
    g = lambda x: f"{nm(x[0])} {x[1]/4000:.0f}"
    p(f"| {s} | {g(a)} | {g(b)} | {g(c)} | {a[1]/c[1]:.2f}× | {g(e)} | {e[1]/c[1]:.2f}× |")
rt = [TR[s][a] / peak[0][a][s][0] for s in TR for a in TR[s] if s in peak[0].get(a, {})]
if rt: p(f"\n全选 ÷ 不选（同种子配对 {len(rt)} 对）：中位 {med(rt):.3f}，最低 {min(rt):.3f}，最高 {max(rt):.3f}")

# ---------- F 全角色叠满木桩（拆顶 ÷ 旧顶） ----------
FD = []
for f in sorted(glob.glob(os.path.join(HERE, '拆顶木桩/p*.json'))):
    FD += json.load(open(f))
if FD:
    TIER = {x['a']: x['tier'] for x in rowsA}
    p('\n## F 全角色单人木桩·养成叠满（套装＋符文之语＋宝珠＋3C；证道 75 级 31 层 12 回合；同种子只切 CAP_NINE）\n')
    p('每回合平均伤害（显示值，总伤 ÷ 回合数，没除以出手次数；同一人同种子出手次数不变，所以 r 就是单次伤害的增幅）。r ＝ 拆顶 ÷ 旧顶，同种子配对后取中位。\n')
    rows = []
    for d in FD:
        rr = [u / c for u, c in zip(d['uncap'], d['cap']) if c]
        if rr: rows.append(dict(a=d['actor'], r=med(rr), u=med(d['uncap']), c=med(d['cap']), tier=TIER.get(d['actor'], BL.get(str(d['actor']), {}).get('tier', '?')), cls=cls(d['actor']), ov=d.get('overlay', [{}])[0]))
    p('| 档 | 定位 | 人数 | 涨的人数（>0.1%） | r 中位 | r 最高 | 最高的人 |')
    p('|---|---|---|---|---|---|---|')
    for t in D148:
        for c in ('输出', '辅助'):
            xs = sorted([x for x in rows if x['tier'] == t and x['cls'] == c], key=lambda x: x['r'])
            if not xs: continue
            p(f"| {t} | {c} | {len(xs)} | {sum(1 for x in xs if x['r'] > 1.001)} | {med([x['r'] for x in xs]):.3f} | {xs[-1]['r']:.3f} | {nm(xs[-1]['a'])} |")
    allr = [x['r'] for x in rows]
    p(f"\n全员 {len(rows)} 人：涨的 {sum(1 for v in allr if v > 1.001)} 人，r 中位 {med(allr):.3f}，最高 {max(allr):.3f}；降的 {sum(1 for v in allr if v < 0.999)} 人。\n")
    p('| 角色 | 档 | 定位 | 拆顶 | 旧顶 | r | 套装 | 符文之语 | 宝珠 |')
    p('|---|---|---|---|---|---|---|---|---|')
    for x in sorted(rows, key=lambda x: -x['r']):
        ov = x['ov']
        p(f"| {nm(x['a'])} | {x['tier']} | {role(x['a'])} | {x['u']:,.0f} | {x['c']:,.0f} | {x['r']:.3f} | {ov.get('suits','')} | {ov.get('rw','')} | {'、'.join(ov.get('orb_sets', []))} |")

    EQ = {}
    for f in sorted(glob.glob(os.path.join(HERE, '拆顶木桩/装备元素30_p*.json'))):
        for d in json.load(open(f)):
            EQ[d['actor']] = d['eqcap']
    if EQ:
        p('\n### F2 假设给「原版装备」线补元素分线额度 +30%（拆顶后；只在测试进程改内存）\n')
        p('r_eq ＝ 补额度后 ÷ 旧顶；r_un ＝ 不补（现拆顶）÷ 旧顶。同种子配对取中位。\n')
        p('| 档 | 定位 | 人数 | r_un 中位 | r_un 最高 | r_eq 中位 | r_eq 最高 | r_eq 最高的人 | r_eq<0.999 的人 |')
        p('|---|---|---|---|---|---|---|---|---|')
        for x in rows:
            e = EQ.get(x['a'])
            d = next(d for d in FD if d['actor'] == x['a'])
            x['r_eq'] = med([u / c for u, c in zip(e, d['cap']) if c]) if e else None
        for t in D148:
            for c in ('输出', '辅助'):
                xs = [x for x in rows if x['tier'] == t and x['cls'] == c and x.get('r_eq')]
                if not xs: continue
                top = max(xs, key=lambda x: x['r_eq'])
                p(f"| {t} | {c} | {len(xs)} | {med([x['r'] for x in xs]):.3f} | {max(x['r'] for x in xs):.3f} | {med([x['r_eq'] for x in xs]):.3f} | {top['r_eq']:.3f} | {nm(top['a'])} | {sum(1 for x in xs if x['r_eq'] < 0.999)} |")
        ys = [x for x in rows if x.get('r_eq')]
        p(f"\n全员 {len(ys)} 人：r_eq 中位 {med([x['r_eq'] for x in ys]):.3f}、最高 {max(x['r_eq'] for x in ys):.3f}；涨（>0.1%）{sum(1 for x in ys if x['r_eq'] > 1.001)} 人；低于旧顶 {sum(1 for x in ys if x['r_eq'] < 0.999)} 人。\n")
        p('r_un 前 15 名在补额度后：\n')
        p('| 角色 | 档 | r_un | r_eq |')
        p('|---|---|---|---|')
        for x in sorted(ys, key=lambda x: -x['r'])[:15]:
            p(f"| {nm(x['a'])} | {x['tier']} | {x['r']:.3f} | {x['r_eq']:.3f} |")
    json.dump(rows, open(os.path.join(HERE, '拆顶木桩_逐人.json'), 'w'), ensure_ascii=False, indent=1)
open(os.path.join(HERE, '汇总_输出.md'), 'w').write('\n'.join(OUT) + '\n')
print('\n'.join(OUT[:12]))
