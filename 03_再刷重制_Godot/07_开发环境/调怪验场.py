#!/usr/bin/env python3
"""调怪验场（T992）：一条命令按进度标尺五档验怪，云端分片打、收数、判线、报警、出表。只管启封。

  调怪验场.py run pilot  --name e5-pilot          22、29 层全套（上沿、下沿、四弱者、分栏）
  调怪验场.py run matrix --name e6-a --floors 1-12  代表层矩阵（不含 22、29；30 层的队打 31 层自动带上）
  调怪验场.py run knights --name t014-a           35、36 层四骑士（上沿、下沿、全弱者证道、狂暴）
  调怪验场.py run xinmo  --name t334-a            心魔 6 段三列
  调怪验场.py wait <名>   接着等；没出齐的用 云端量数.py rerun <名> 补，再 wait
  调怪验场.py elastic <名>  出过表以后，掉血还「待判」的格补量血量弹性（血量弹性.py）：每格 6 个种子，区间跨着 0.5 再加到 12、18；没跑完就重跑同一条
  调怪验场.py plan <模式> …   只列场次，不跑
  调怪验场.py local <模式> --name x …   本机一条一条跑（冒烟用，超过十场请上云端）
  调怪验场.py report <名>   只重出表

缩小范围：--floors 22,31-33  --diffs xunchang,jianxian  --kinds up,lo,w4,ca,co,en  --seeds 1-3  --n 每条场数  --parts 证道下沿分片数
过线标准照 核查报告/T991_调怪前清账.md 第四节。返回码：0 出齐且全过线，1 出齐但有不过线或报警，2 缺数或坏数（不出结论），124 还在跑，
4 加了 --allow-bleed 的对照报告（只标「对照」，不判过没过线）。云端量数.py 自己的返回码照原样带出，其中 3 是本机和云端对不上。
"""
import argparse
import csv
import importlib.util
import json
import math
import statistics as stat
import sys
from collections import defaultdict
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent


def load_mod(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


cloud = load_mod('cloud_bench', HERE / '云端量数.py')
ela = load_mod('elastic', HERE / '血量弹性.py')
SPEC = load_mod('spec', HERE / '重量字段表.py')

DIFF = ['xunchang', 'jianxian', 'jiusi', 'lianyu', 'zhengdao']
CN = dict(zip(DIFF, ['寻常', '艰险', '九死', '炼狱', '证道']))
LINES = ['war', 'famine', 'plague', 'death']
KIND = {'up': '上沿', 'lo': '下沿', 'w4': '四弱者', 'ca': '30 层队打 31 层', 'co': '分栏', 'en': '狂暴'}
WIN = dict(zip(DIFF, [95, 90, 85, 80, 70]))      # 上沿胜率 %
TURN = dict(zip(DIFF, [6, 8, 10, 12, 15]))       # 目标回合
MATRIX = [1, 5, 6, 11, 12, 18, 19, 25, 26, 30, 31, 32, 33, 34]  # 量基准的锚点层去掉 22、29（归 pilot）和 35、36（归 knights）
XINMO = [5, 10, 15, 20, 25, 30]
LOW_FROM = 12                                    # 1～11 层的下沿只观测
MIN_N = {'up': 30, 'lo': 30, 'w4': 30, 'ca': 30, 'co': 30, 'en': 1}
MIN_LOW_ZD = 300
TIERS = {'杂兵': 2, '罕见': 3, '稀有': (1, 3), '精英': (2, 4), '首领': (2, 4), '前所未见': (3, 5), '深渊': (4, 6), '天外首领': None}  # 单个数＝最多几回合清完（九成场次）；两个数＝胜场中位的范围；天外首领只观测
TIER_ORDER = list(TIERS)
TRIAL_TIERS = TIER_ORDER[TIER_ORDER.index('首领'):]  # 掉血拆不清时补三档血试测的分栏档位；杂兵到精英直接量血量弹性
SCENE = 'tests/virtual_player/tune_field.tscn'
XSCENE = 'tests/virtual_player/xinmo_probe.tscn'


# ---------- 场次 ----------

def floors_of(text):
    return sorted(cloud.parse_seeds(text))


def columns(floor):
    """这一层每一档挑一场：同档里一场总血居中的那场。返回 [(档位, 敌群.地图.进度[...], 键)]"""
    entry = load_mod('entry', ROOT / '03_转换工具/启封调怪/战斗入口.py').Entry()
    jobs = {j['key']: j for j in entry.jobs()}
    fights = {}
    with open(ROOT / '00_设计/启封调怪/战斗清单_现值.csv', encoding='utf-8-sig') as f:
        for r in csv.DictReader(f):
            j = jobs.get(r['战斗'])
            sp = (j or {}).get('special', {}).get('kind')
            if not j or int(r['层']) != floor or r['档位'] not in TIERS or r['类别'] in ('木桩', '大厅', '守层者') or sp not in (None, 'qiyin', 'dragon'):
                continue
            old = fights.get(r['战斗'])
            tier = r['档位'] if old is None or TIER_ORDER.index(r['档位']) > TIER_ORDER.index(old[0]) else old[0]  # 一场混几档按最高那档
            fights[r['战斗']] = (tier, float(r['一场总血·艰险（含援军、变身、回满）'] or 0))
    by = defaultdict(list)
    for key, (tier, hp) in fights.items():
        by[tier].append((hp, key))
    out = []
    for tier in TIER_ORDER:
        if tier in by:
            key = sorted(by[tier])[(len(by[tier]) - 1) // 2][1]
            j = jobs[key]
            sp = j.get('special', {})
            arg = '%d.%d.%d' % (j['troop'], j['map'], max(j['prog'], floor))  # 没层号的图入口写的进度偏低，按真打到这层的人算
            if sp.get('kind') == 'qiyin':
                arg += '.%s.%d' % (sp['seal'], sp['boss'])
            elif sp.get('kind') == 'dragon':
                arg += '.dragon'
            out.append((tier, arg, key))
    return out


def plan(mode, floors=None, diffs=None, kinds=None, parts=10):
    """[{cell, kind, f, diff, line, tier?, key?}]；同一格的几个分片除 cell 外都一样"""
    diffs, out = diffs or DIFF, []
    want = lambda k: not kinds or k in kinds

    def add(kind, f, d, line='-', part=1, **kw):
        if want(kind) and d in diffs:
            out.extend(dict(cell='_'.join([kind, str(f), d, line, str(p)]), kind=kind, f=f, diff=d, line=line, **kw) for p in range(part))
    if mode == 'knights':
        for f in floors or [35, 36]:
            for line in LINES:
                for d in DIFF:
                    add('up', f, d, line)
                if f == 36:
                    for d in DIFF[2:]:
                        add('lo', f, d, line, parts if d == 'zhengdao' else 1)
                    add('w4', f, 'zhengdao', line)
                    add('en', f, 'zhengdao', line)
        return out
    for f in floors or {'pilot': [22, 29], 'matrix': MATRIX}[mode]:
        for d in DIFF:
            add('up', f, d)
            add('w4', f, d)
            if f == 31:
                add('ca', f, d)
        for d in DIFF[2:]:
            add('lo', f, d, part=parts if d == 'zhengdao' and f >= LOW_FROM else 1)
        if want('co'):
            for tier, arg, key in columns(f):
                for d in DIFF:
                    add('co', f, d, arg, tier=tier, key=key)
    return out


# ---------- 统计 ----------

def upper95(wins, n):
    """Clopper-Pearson 单侧 95% 置信上界（%）"""
    if n == 0 or wins >= n:
        return 100.0
    lo, hi = wins / n, 1.0
    for _ in range(60):
        p = (lo + hi) / 2
        cdf = sum(math.exp(math.lgamma(n + 1) - math.lgamma(k + 1) - math.lgamma(n - k + 1) + k * math.log(p) + (n - k) * math.log1p(-p)) for k in range(wins + 1))
        lo, hi = (p, hi) if cdf > 0.05 else (lo, p)
    return hi * 100


def summary(rows):
    """只剔事件中止场；超时算负、单列；回合取胜场中位数；3 回合内就全灭的单列不剔"""
    live = [r for r in rows if not r['aborted']]
    won = [r['turns'] for r in live if r['won']]
    n = len(live)
    return {'n': n, 'wins': len(won), 'win': 100 * len(won) / n if n else 0.0, 'turns': stat.median(won) if won else None,
            'all_turns': won, 'aborted': len(rows) - n, 'timeout': sum(r['timeout'] for r in live),
            'instant': sum(not r['won'] and r['turns'] <= 3 for r in live), 'half': sum(r['half'] == 1 for r in live), 'pending': sum(r['half'] == 2 for r in live),
            'trial': [(r['trial'], r['trial_phi']) for r in live if r.get('trial')],
            'why': [w for r in live if r.get('trial') == 2 for w in r.get('trial_why', [])],
            'pend': max((sum(x for _, x in r.get('pend', []) if x > 0) for r in live if r['half'] == 2), default=0)}


def turn_range(diff, f):
    if diff == 'xunchang':
        return 0, 8
    if diff == 'zhengdao' and f >= 36:
        return 10, 15
    return TURN[diff] - 2, TURN[diff] + 2


def line_fails(c, s, whole=True):
    """这一格（或它的一个种子）哪几条没过线。whole=False 是单看一个种子：下沿用点估计，场数不够算上界"""
    kind, d, f, bad = c['kind'], c['diff'], c['f'], []
    if kind in ('up', 'ca'):
        need = WIN[d] / 2 if kind == 'ca' else WIN[d]
        lo, hi = (0, TURN[d] + 4) if kind == 'ca' else turn_range(d, f)
        if s['win'] < need:
            bad.append('胜率 %.0f%%，要 ≥%g%%' % (s['win'], need))
        if s['turns'] is not None and not lo <= s['turns'] <= hi:
            bad.append('胜场中位 %g 回合，要 %d～%d' % (s['turns'], lo, hi))
    elif kind == 'lo' and f >= LOW_FROM:
        if d == 'zhengdao':
            v = upper95(s['wins'], s['n']) if whole else s['win']
            if v > 30:
                bad.append('低一档胜率%s %.1f%%，要 ≤30%%' % (' 95% 上界' if whole else '', v))
        elif s['win'] > 50:
            bad.append('低一档胜率 %.0f%%，要 ≤50%%' % s['win'])
    elif kind == 'co':
        top = TIERS[c['tier']]
        if isinstance(top, int):
            pct = 100 * sum(t <= top for t in s['all_turns']) / s['n'] if s['n'] else 0
            if pct < 90:
                bad.append('%d 回合内清完只有 %.0f%%，要 ≥90%%' % (top, pct))
        elif top and s['turns'] is None:
            bad.append('一场没赢')
        elif top and not top[0] <= s['turns'] <= top[1]:
            bad.append('胜场中位 %g 回合，要 %d～%d' % (s['turns'], *top))
    if kind in ('up', 'ca', 'co') and c.get('tier') != '天外首领' and s['instant']:
        bad.append('3 回合内全灭 %d 场，要 0 场' % s['instant'])
    if hp_state(s) == 1:
        bad.append('跟着血量走的掉血超过一半')
    return bad


def hp_state(s):
    """掉血过半这条线：0 没过半，1 过半，2 待判。单场就能定的照单场；待判的先看三档试测，试测拆不开再看血量弹性，都没有就还是待判"""
    got = [v for v, _ in s['trial']]
    if s['half'] or 1 in got:
        return 1
    if not s['pending'] or got and 2 not in got:
        return 0
    return {1: 1, 3: 0}.get((s.get('elastic') or {}).get('verdict'), 2)


def el_text(e):
    num = '' if e['eps'] is None else '血 ×%.3g 打 %g 回合，弹性 %.2f（%s）' % (e['scale'], e['turns'], e['eps'], '种子太少，没有区间' if math.isinf(e['lo']) else '%.2f～%.2f' % (e['lo'], e['hi']))
    return num + ('，' if num and e['why'] else '') + ela.WHY.get(e['why'], '') + ('，跟同类格合并看' if e.get('pooled') else '') + '，%d 个种子' % e['n']


def hp_text(s):
    phi = [p for v, p in s['trial'] if v in (1, 3)]
    if phi:
        return '试测 %.0f%%' % (100 * max(phi))
    if s['pending'] and s.get('elastic'):
        return ['没过半', '过半', '待判'][hp_state(s)] + '：' + el_text(s['elastic'])
    return ['没过半', '过半', '待判'][hp_state(s)]


def cell_key(c):
    return '%s_%d_%s_%s' % (c['kind'], c['f'], c['diff'], c['line'])


RETRY = ('straddle', 'seeds', 'short', 'shorter')


def tier_top(c):
    """分栏格这一档最多该打几回合；守层者照难度的目标回合（None）"""
    t = TIERS.get(c.get('tier'))
    return t[1] if isinstance(t, tuple) else t


def judge_elastic(cells, raw):
    """raw：{格: [tune_field --elastic 的行]}。同一批场里三档试测拆得开的种子顺便对一下说法；杂兵到精英自己定不下来的，跟同层同档的五个难度合起来看"""
    out, pool = {}, defaultdict(list)
    for k, c in cells.items():
        rs = raw.get(cell_key(c))
        if rs:
            out[k] = ela.judge(rs, tier_top(c))
            if c.get('tier') in TIER_ORDER and c['tier'] not in TRIAL_TIERS:
                pool[c['f'], c['tier']] += [(k, rs)]
    for group in pool.values():
        if len(group) > 1 and any(out[k]['why'] in RETRY for k, _ in group):
            e = ela.judge([r for _, rs in group for r in rs], tier_top(cells[group[0][0]]))
            for k, _ in group:
                if out[k]['why'] in RETRY and e['verdict'] != 2:
                    out[k] = {**e, 'pooled': True}
    for k in out:
        said = {r.get('t538', 2) for r in raw[cell_key(cells[k])]} - {2}
        out[k]['conflict'] = out[k]['verdict'] != 2 and bool(said - {out[k]['verdict']})
    return out


def judge(cells):
    """cells：[{kind,f,diff,line,tier?,key?, seeds:{种子:[行]}}] → (每格结论, 报警)。报警 [{code, where, text}]"""
    out, alarms = [], []
    for c in cells:
        rows = [r for s in sorted(c['seeds']) for r in c['seeds'][s]]
        s = {**summary(rows), 'elastic': c.get('elastic')}
        per = {k: summary(v) for k, v in sorted(c['seeds'].items())}
        where = '%d 层 %s %s%s%s' % (c['f'], CN[c['diff']], KIND[c['kind']], ' ' + c['tier'] if c.get('tier') else '', ' ' + c['line'] if c['line'] in LINES else '')
        say = lambda code, text: alarms.append({'code': code, 'where': where, 'text': text})
        bad = line_fails(c, s)
        split = {k: v for k, v in ((k, line_fails(c, x, False)) for k, x in per.items()) if v}
        if split and not bad:
            say('seed_split', '合起来达标，种子 %s 单独不过：%s' % ('、'.join(map(str, split)), '；'.join(split[min(split)])))
        need = MIN_LOW_ZD if c['kind'] == 'lo' and c['diff'] == 'zhengdao' and c['f'] >= LOW_FROM else MIN_N[c['kind']]
        short = s['n'] < need or len(per) < 3
        hp = hp_state(s)
        if hp == 1:
            say('hp_half', '%d/%d 场里跟着血量走的掉血超过一半%s' % (s['half'], s['n'], ''.join('，试测拆出 %.0f%%' % (100 * p) for v, p in s['trial'] if v == 1) + ('，' + el_text(s['elastic']) if s['elastic'] else '')))
        if hp == 2:
            say('hp_pending', '%d/%d 场的掉血拆不清，50%% 待判（%s）' % (s['pending'], s['n'], ('补过试测，还是拆不开：' + '、'.join(s['why'][:3]) if s['trial'] else '没补试测') + ('；' + el_text(s['elastic']) if s['elastic'] else '；还没量血量弹性') + '；拆不清的入口实扣最多占开场血 %.0f%%，只供参考' % (100 * s['pend'])))
        if s['elastic'] and s['elastic'].get('conflict'):
            say('elastic_conflict', '血量弹性和三档试测说法相反：%s' % el_text(s['elastic']))
        if s['instant'] and c['kind'] in ('up', 'ca', 'co') and c.get('tier') != '天外首领':
            say('instant_kill', '%d 场 3 回合内全灭' % s['instant'])
        if s['aborted']:
            say('aborted', '%d 场被事件中止，已剔掉' % s['aborted'])
        if c['kind'] == 'w4' and c['diff'] in ('xunchang', 'jianxian') and c['f'] < 35 and s['win'] < 50:
            say('weak4_low', '四弱者胜率 %.0f%%，低于 50%%' % s['win'])
        if c['kind'] == 'en':
            for r in rows:
                if not r['lost'] or r['turns'] > r['enrage'] + 10:
                    say('enrage', '第 %d 回合狂暴，打到 %d 回合%s' % (r['enrage'], r['turns'], '才全灭' if r['lost'] else '还没全灭'))
                    break
        observe = c['kind'] in ('w4', 'en') or c['kind'] == 'lo' and c['f'] < LOW_FROM or c.get('tier') == '天外首领'
        verdict = {1: '不过线', 2: '待判'}.get(hp, '观测') if observe else '场数不够' if short else '不过线' if bad else '待判' if hp == 2 else '种子分歧' if split else '过线'
        out.append({**{k: v for k, v in c.items() if k not in ('seeds', 'elastic')}, 'where': where, 'sum': s, 'per': per, 'bad': bad, 'split': split, 'ledger': SPEC.pool_split(rows), 'verdict': verdict})
    at = {(c['kind'], c['f'], c['diff'], c['line']): c for c in out if c['kind'] != 'co'}
    for (kind, f, d, line), c in at.items():
        up = at.get(('up', f, d, line))
        if kind == 'w4' and up and c['sum']['win'] > up['sum']['win']:
            alarms.append({'code': 'weak4_beats', 'where': c['where'], 'text': '四弱者 %.0f%% 反超同档模板 %.0f%%' % (c['sum']['win'], up['sum']['win'])})
    for d in DIFF:
        for line in ['-'] + LINES:
            fs = sorted(f for k, f, dd, ln in at if k == 'up' and dd == d and ln == line)
            for a, b in zip(fs, fs[1:]):
                x, y = at['up', a, d, line]['sum']['win'], at['up', b, d, line]['sum']['win']
                if abs(x - y) > 10:
                    alarms.append({'code': 'cliff', 'where': '%s %d→%d 层' % (CN[d], a, b), 'text': '上沿胜率 %.0f%%→%.0f%%，差超过 10 点' % (x, y)})
    return out, alarms


def judge_xinmo(rows):
    """心魔 6 段三列：胜率差（心魔 − 同层守层者）、输率、超时率。D245：越往后越难，胜率差该一段比一段低"""
    out, alarms, last = [], [], None
    for c in sorted({r['passed'] for r in rows}):
        rs = [r for r in rows if r['passed'] == c]
        pct = lambda f: 100 * sum(map(f, rs)) / len(rs)
        x = {'passed': c, 'n': len(rs), 'win': pct(lambda r: r['xinmo']['won']), 'guard': pct(lambda r: r['guardian']['won']),
             'lost': pct(lambda r: r['xinmo']['lost']), 'timeout': pct(lambda r: r['xinmo']['to'])}
        x['gap'] = x['win'] - x['guard']
        if last and x['gap'] > last['gap']:
            alarms.append({'code': 'xinmo_order', 'where': '心魔 %d→%d 层' % (last['passed'], c), 'text': '胜率差 %+.0f→%+.0f，后段反而更轻' % (last['gap'], x['gap'])})
        out.append(x)
        last = x
    return out, alarms


# ---------- 收数 ----------

CONTROL = 4   # 对照报告的返回码；0～3、124 都有别的意思


def bleed_error(freeze, rows, allow=False):
    """--bleed 是对照用的假掉血：freeze 和每一行都得写着数字 0 才算正式的数。allow＝对照用途，只放行不为 0 的；没写的、不是有限数字的一律当坏数"""
    got = [x.get('bleed') if isinstance(x, dict) else None for x in [freeze, *rows]]
    if any(type(b) not in (int, float) or not abs(b) < math.inf for b in got):
        return 'bleed 没写或不是正常数字，分不清是不是对照数，要重量'
    on = sorted({b for b in got if b != 0})
    return '' if allow or not on else '带着 --bleed=%s，是对照数，不能进正式汇总（对照用途加 --allow-bleed）' % '、'.join(map(str, on))


def stand_error(rows, floor, **kw):
    """每场实际站的层、天平货口径（real_floor.gd 写在行里）：层要是这一格的，货要照真实生效。返回第一条毛病"""
    for r in rows:
        why = SPEC.stand_problem(r, 'on', **kw)
        if not why and r['stand']['f'] != floor:
            why = '这一格是 %s 层，实际站在 %s 层' % (floor, r['stand']['f'])
        if why:
            return why
    return ''


def xinmo_error(rows, c, seed, spec):
    """心魔逐行跟作业核对：通关层、层、种子、难度、第几支队不重不缺，两场都是「过了这一层的队」。返回第一条毛病"""
    want = {'passed': c, 'floor': c, 'seed': seed, 'diff': spec['diff']}
    for r in rows:
        off = ['%s 写的是 %s，作业要 %s' % (k, r.get(k), v) for k, v in want.items() if r.get(k) != v or type(r.get(k)) is not type(v)]
        if off:
            return '行里' + '；'.join(off)
        for part, hall in (('xinmo', True), ('guardian', False)):
            why = stand_error([{'stand': (r.get(part) or {}).get('real')}], c, hall=hall, squad='heart', boss=not hall)
            if why:
                return ('心魔那场：' if hall else '守层者那场：') + why
    idx = [r.get('team_idx') for r in rows]
    return '' if sorted(idx, key=str) == list(range(spec['teams'])) else '队号是 %s，该是 0～%d 各一支' % (idx, spec['teams'] - 1)


def same_freeze(a, b, allow=False):
    cut = lambda f: {k: v for k, v in f.items() if not (allow and k == 'bleed')}
    return cut(a) == cut(b)


def gather(merged, spec, allow_bleed=False):
    """按场次表逐条核对收回来的数；缺条、坏条、场数不对、混版本都记进 errors，有 errors 就不出结论"""
    errors, freeze, got = [], None, {}
    by_job = {(v['seed'], v['each']['cell' if spec['mode'] != 'xinmo' else 'passed']): v for v in merged['jobs'].values()}
    cells = spec['cells'] if spec['mode'] != 'xinmo' else [{'cell': str(c)} for c in spec['passed']]
    for c in cells:
        for sd in spec['seeds']:
            tag = '种子 %d %s' % (sd, c['cell'])
            v = by_job.get((sd, c['cell']))
            docs = list(v['result'].values()) if v and v.get('ok') else []
            if len(docs) != 1:
                errors.append(tag + '：没出结果')
                continue
            d = docs[0]
            want = spec['n'].get(c.get('kind'), 0) if spec['mode'] != 'xinmo' else spec['teams']
            if len(d.get('rows', [])) != want:
                errors.append(tag + '：%d 场，应有 %d 场' % (len(d.get('rows', [])), want))
                continue
            if d.get('errors') or d.get('missing'):
                errors.append(tag + '：量的时候报错 %s' % (d.get('errors') or d['missing'])[:2])
                continue
            if spec['mode'] != 'xinmo':
                if d.get('cell') != c['cell'] or d.get('seed') != sd:
                    errors.append(tag + '：结果里写的是 %s 种子 %s' % (d.get('cell'), d.get('seed')))
                    continue
                bad = bleed_error(d.get('freeze'), d['rows'], allow_bleed)
                if bad:
                    errors.append(tag + '：' + bad)
                    continue
                if freeze is not None and not same_freeze(freeze, d['freeze'], allow_bleed):
                    errors.append(tag + '：代码或数据版本跟别的条不一样')
                    continue
                freeze = d['freeze']
                co = c.get('kind') == 'co'   # 分栏有自己点名的图、进度另定；别的格都是首次到这一层的队打守层者或骑士
                off = stand_error(d['rows'], c['f'], given=co, squad='field' if co else 'first', boss=not co) or next(('分账' + w for w in (SPEC.split_problem(r.get('split')) or ('里没有首领' if not co and r['split']['mob_only'] else '') for r in d['rows']) if w), '')
                if off:
                    errors.append(tag + '：' + off)
                    continue
            else:   # 通过 c 层之后打的心魔照第 c 层算，在大厅打；陪练的守层者站第 c 层那张图。两场同一层，和 xinmo_probe.gd 一致
                off = xinmo_error(d['rows'], int(c['cell']), sd, spec)
                if off:
                    errors.append(tag + '：' + off)
                    continue
            got[sd, c['cell']] = d['rows']
    return got, freeze, errors


def report(spec, merged, elastic=None, allow_bleed=False):
    got, freeze, errors = gather(merged, spec, allow_bleed)
    for k, rs in (elastic or {}).items():
        bad = bleed_error({'bleed': 0}, rs, allow_bleed)   # 弹性那份只存了行，freeze 的数存的时候已经并进行里
        if bad:
            errors.append('血量弹性 %s：%s' % (k, bad))
    out = ['# 调怪验场 %s（%s）' % (spec['name'], spec['mode']), '']
    if errors:
        out += ['**缺数或坏数 %d 条，不出结论。**' % len(errors), ''] + ['- ' + e for e in errors[:40]]
        return '\n'.join(out) + '\n', {'errors': errors, 'bleed': allow_bleed}, 2
    if allow_bleed:
        out += ['**对照用（--allow-bleed）：场次可能带假掉血，结论不作验收。**', '']
    if spec['mode'] == 'xinmo':
        rows, alarms = judge_xinmo([r for v in got.values() for r in v])
        out += ['| 通关层 | 场数 | 心魔胜率 | 守层者胜率 | 胜率差 | 输率 | 超时率 |', '|---:|---:|---:|---:|---:|---:|---:|']
        out += ['| %d | %d | %.0f%% | %.0f%% | %+.0f | %.0f%% | %.0f%% |' % (r['passed'], r['n'], r['win'], r['guard'], r['gap'], r['lost'], r['timeout']) for r in rows]
        failed = []
    else:
        cells = {}
        for c in spec['cells']:
            k = (c['kind'], c['f'], c['diff'], c['line'])
            x = cells.setdefault(k, {**{a: b for a, b in c.items() if a != 'cell'}, 'seeds': defaultdict(list)})
            for sd in spec['seeds']:
                x['seeds'][sd] += got[sd, c['cell']]
        for k, e in judge_elastic(cells, elastic or {}).items():
            cells[k]['elastic'] = e
        rows, alarms = judge(list(cells.values()))
        if allow_bleed:
            for r in rows:
                r['verdict'] = '对照'
        failed = [r for r in rows if r['verdict'] not in ('过线', '观测')]
        wait = sum(r['verdict'] == '待判' for r in rows)
        out += ['版本：建档 %s，我方伤害系数 %s，敌人生命系数 %s，代码 %s，数据 %s' % (freeze['kit'], freeze['K'], freeze['enemy_hp_pct'], freeze['code_md5'][:8], freeze['data_md5'][:8]),
                '共 %d 格，全部标「对照」，不判线；报警 %d 条。' % (len(rows), len(alarms)) if allow_bleed else
                '共 %d 格：过线 %d，没过 %d，待判 %d，只观测 %d；报警 %d 条。' % (len(rows), sum(r['verdict'] == '过线' for r in rows), len(failed) - wait, wait, sum(r['verdict'] == '观测' for r in rows), len(alarms)), '',
                '| 格 | 场数 | 胜率 | 胜场中位回合 | 逐种子（胜率/回合） | 超时 | 3 回合内全灭 | 跟血走的掉血 | 结论 | 哪里没过 |', '|---|---:|---:|---:|---|---:|---:|---|---|---|']
        for r in rows:
            s, t = r['sum'], lambda v: '—' if v is None else '%g' % v
            ub = '（95%% 上界 %.1f%%）' % upper95(s['wins'], s['n']) if r['kind'] == 'lo' and r['diff'] == 'zhengdao' else ''
            out.append('| %s | %d | %.0f%%%s | %s | %s | %d | %d | %s | %s | %s |' % (r['where'] + (' `%s`' % r['key'] if r.get('key') else ''), s['n'], s['win'], ub, t(s['turns']),
                       '、'.join('%s: %.0f%%/%s' % (k, v['win'], t(v['turns'])) for k, v in r['per'].items()), s['timeout'], s['instant'], hp_text(s), r['verdict'], '；'.join(r['bad'])))
    led = [c for c in rows if c.get('ledger')]
    if led:
        pct = lambda v: '%.0f%%' % (v * 100)
        out += ['', '## 分账', '', '首领出手＝自己真出手÷本该行动（被控得没轮到也算本该行动），场上事件强制它放的招单列；减益在场的分母也是它。逐招逐状态看 json 里的 ledger。', '',
                '| 格 | 敌人掉血 普通／即死／回合末 | 我方掉血 普通／即死／回合末 | 首领出手 | 事件强制 | 在场最久的减益 |', '|---|---|---|---:|---:|---|']
        out += ['| %s | %s | %s | %d/%d | %d | %s |' % (c['where'], '／'.join(pct(c['ledger']['foe_loss'][k]) for k in 'nie'), '／'.join(pct(c['ledger']['our_loss'][k]) for k in 'nie'),
                c['ledger']['boss_act'], c['ledger']['boss_can'], c['ledger']['boss_forced'], '、'.join('%s %s' % (k, pct(v)) for k, v in list(c['ledger']['cover'].items())[:4])) for c in led]
    out += ['', '## 报警', ''] + (['- **%s**：%s（%s）' % (a['where'], a['text'], a['code']) for a in alarms] or ['无'])
    return '\n'.join(out) + '\n', {'rows': rows, 'alarms': alarms, 'freeze': freeze, 'errors': [], 'bleed': allow_bleed}, CONTROL if allow_bleed else 1 if failed or alarms else 0


def finish(name, allow_bleed=False):
    d = cloud.state_dir(name)
    raw = json.loads((d / 'elastic.json').read_text()) if (d / 'elastic.json').exists() else {}
    text, data, rc = report(json.loads((d / 'plan.json').read_text()), json.loads((d / 'merged.json').read_text()), raw, allow_bleed)
    (d / 'report.md').write_text(text)
    (d / 'report.json').write_text(json.dumps(data, ensure_ascii=False, indent=1))
    print(text)
    print('写好 %s（.md、.json）' % (d / 'report'))
    return rc


# ---------- 血量弹性 ----------

PARTS = 2   # 每批每个验场种子量 2 个；一条作业只量 1 个，31 层实测最长 4159 秒，两个就过云端时限的一半（4500 秒）


def elastic(a):
    """一批一批补：每批给还没定论的格加 6 个种子（验场种子头三个 × 2），第几个写在格名最后一段，借的就是分片那套编号"""
    d = cloud.state_dir(a.name)
    spec, freeze = json.loads((d / 'plan.json').read_text()), None
    raw = {}
    for look in range(len(ela.LOOKS)):
        text, data, rc = report(spec, json.loads((d / 'merged.json').read_text()), raw, a.allow_bleed)
        if rc == 2:
            print(text)
            return 2
        freeze = data['freeze']
        todo = [r for r in data['rows'] if hp_state(r['sum']) == 2 and (not r['sum']['elastic'] or r['sum']['elastic']['more'])]
        if not todo:
            break
        name, seeds = '%s-el%d' % (a.name, look + 1), spec['seeds'][:3]
        jobs = cloud.make_jobs(seeds, ['cell=' + ','.join('%s_%d' % (cell_key(r), look * PARTS + i) for r in todo for i in range(PARTS))], ['--cell={cell}', '--n=1', '--elastic'])
        e = cloud.state_dir(name)
        print('第 %d 批：%d 格，%d 条任务' % (look + 1, len(todo), len(jobs)))
        if not (e / 'merged.json').exists():
            if a.local:
                run_local(jobs, SCENE, name)
            else:
                rc = cloud.main(['wait', name, '--wait', str(a.wait)]) if (e / 'state.json').exists() else run_cloud(jobs, SCENE, name, seeds, a)
                if rc != 0:
                    return rc
        for v in json.loads((e / 'merged.json').read_text())['jobs'].values():
            doc = next(iter(v['result'].values()), None) if v.get('ok') else None
            if not doc or doc['errors'] or len(doc['rows']) != 1:
                bad = '坏数'
            else:
                bad = bleed_error(doc.get('freeze'), doc['rows'], a.allow_bleed) or ('' if same_freeze(doc['freeze'], freeze, a.allow_bleed) else '混版本') or stand_error(doc['rows'], int(doc['cell'].split('_')[1]), boss=True)
            if bad:
                print('%s：种子 %d %s' % (bad, v['seed'], v['each']['cell']))
                return 2
            raw.setdefault(doc['cell'].rsplit('_', 1)[0], []).extend(dict(r, bleed=r['bleed'] or doc['freeze']['bleed']) for r in doc['rows'])
        (d / 'elastic.json').write_text(json.dumps(raw))
    return finish(a.name, a.allow_bleed)


# ---------- 命令 ----------

def run_local(jobs, scene, name):
    d = cloud.state_dir(name)
    d.mkdir(parents=True, exist_ok=True)
    wrap = lambda cmd: [sys.executable, str(HERE / '占槽.py'), '--label', name, '--'] + cmd
    done = cloud.run_jobs(jobs, 'res://' + scene, str(HERE / 'godot'), d / 'local', 1, 9000, wrap)  # 门禁豁免：run_jobs 里已带 --audio-driver Dummy
    (d / 'merged.json').write_text(json.dumps({'jobs': {j['id']: {'seed': j['seed'], 'each': j['each'], **done[j['id']]} for j in jobs}}, ensure_ascii=False))


def run_cloud(jobs, scene, name, seeds, a):
    # 任务表自己排，其余全走 云端量数.py：推分支、先跑两条跟本机逐位对、收数、删分支和附件
    make = cloud.make_jobs
    cloud.make_jobs = lambda *_: jobs
    try:
        return cloud.main(['run', scene, '--name', name, '--seeds', ','.join(map(str, seeds)), '--shards', str(a.shards), '--wait', str(a.wait)] + (['--no-check'] if a.no_check else []))
    finally:
        cloud.make_jobs = make


def make_spec(a):
    spec = {'mode': a.mode, 'name': getattr(a, 'name', '-'), 'seeds': cloud.parse_seeds(a.seeds)}
    if a.mode == 'xinmo':
        spec.update(passed=floors_of(a.floors) if a.floors else XINMO, teams=a.n or 4, diff=(a.diffs or 'jianxian'))
        jobs = cloud.make_jobs(spec['seeds'], ['passed=' + ','.join(map(str, spec['passed']))],
                               ['--passed={passed}', '--difficulty=' + spec['diff'], '--teams=%d' % spec['teams']])
        return spec, XSCENE, jobs, len(jobs) * spec['teams'] * 2
    cells = plan(a.mode, floors_of(a.floors) if a.floors else None, a.diffs.split(',') if a.diffs else None, a.kinds.split(',') if a.kinds else None, a.parts)
    if not cells:
        raise SystemExit('这个范围里一格都没有')
    spec.update(cells=cells, n={k: a.n or (3 if k == 'en' else 10) for k in KIND})
    jobs = []
    for kind_n in sorted(set(spec['n'].values())):   # 场数写在参数里，按场数分两批排任务
        cs = [c['cell'] for c in cells if spec['n'][c['kind']] == kind_n]
        if cs:
            jobs += [dict(j, id=j['id'] + 'n%d' % kind_n) for j in cloud.make_jobs(spec['seeds'], ['cell=' + ','.join(cs)], ['--cell={cell}', '--n=%d' % kind_n])]
    boss = {c['cell'] for c in cells if c['cell'].endswith('_0') and (c['kind'] in ('up', 'lo', 'w4', 'ca') or c.get('tier') in TRIAL_TIERS)}
    for j in jobs:   # 每格只在头一个种子的头一片里补一场试测，多打 2～3 场
        if j['seed'] == spec['seeds'][0] and j['each']['cell'] in boss:
            j['args'].append('--trial')
    return spec, SCENE, jobs, sum(spec['n'][c['kind']] for c in cells) * len(spec['seeds'])


BLEED_HELP = '对照用：放行带 --bleed 假掉血的数，报告只标「对照」，返回码 4'


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest='cmd', required=True)
    for cmd in ('run', 'local', 'plan'):
        p = sub.add_parser(cmd)
        p.add_argument('mode', choices=['pilot', 'matrix', 'knights', 'xinmo'])
        if cmd != 'plan':
            p.add_argument('--name', required=True)
        p.add_argument('--floors', help='22,31-33；xinmo 模式是已通关层')
        p.add_argument('--diffs')
        p.add_argument('--kinds')
        p.add_argument('--seeds', default='1-3')
        p.add_argument('--n', type=int, help='每条几场（默认 10，狂暴 3；xinmo 是几支队，默认 4）')
        p.add_argument('--parts', type=int, default=10, help='证道下沿每个种子分几条')
        p.add_argument('--shards', type=int, default=12)
        p.add_argument('--wait', type=int, default=540)
        p.add_argument('--no-check', action='store_true', help='跳过本机对照（同一版本刚对过时）')
    for cmd in ('wait', 'report'):
        p = sub.add_parser(cmd)
        p.add_argument('name')
        p.add_argument('--wait', type=int, default=540)
        p.add_argument('--allow-bleed', action='store_true', help=BLEED_HELP)
    p = sub.add_parser('elastic')
    p.add_argument('name')
    p.add_argument('--shards', type=int, default=12)
    p.add_argument('--wait', type=int, default=540)
    p.add_argument('--no-check', action='store_true')
    p.add_argument('--local', action='store_true', help='本机一条一条跑')
    p.add_argument('--allow-bleed', action='store_true', help=BLEED_HELP)
    a = ap.parse_args(argv)
    if a.cmd == 'elastic':
        return elastic(a)
    if a.cmd == 'report':
        return finish(a.name, a.allow_bleed)
    if a.cmd == 'wait':
        rc = cloud.main(['wait', a.name, '--wait', str(a.wait)])
        return finish(a.name, a.allow_bleed) if rc in (0, 1) else rc
    spec, scene, jobs, fights = make_spec(a)
    print('%s：%d 条任务，%d 场' % (a.mode, len(jobs), fights))
    if a.cmd == 'plan':
        for c in spec.get('cells', [{'cell': 'xinmo_%d' % c} for c in spec.get('passed', [])]):
            print(' ', c['cell'], c.get('tier', ''), c.get('key', ''))
        return 0
    d = cloud.state_dir(a.name)
    if any((d / x).exists() for x in ('state.json', 'merged.json', 'local')):
        raise SystemExit('%s 已经有了：接着等用 wait，重新量换个 --name' % a.name)
    if a.cmd == 'local':
        d.mkdir(parents=True)
        (d / 'plan.json').write_text(json.dumps(spec, ensure_ascii=False))
        run_local(jobs, scene, a.name)
        return finish(a.name)
    d.mkdir(parents=True, exist_ok=True)
    (d / 'plan.json').write_text(json.dumps(spec, ensure_ascii=False))   # 发出去之前就写好：发完本机断了，也能照它收表
    try:
        rc = run_cloud(jobs, scene, a.name, spec['seeds'], a)
    finally:
        if not (d / 'state.json').exists():   # 没发出去（工作树不干净、撞名）：撤掉，同一个名字还能再开
            (d / 'plan.json').unlink()
    return finish(a.name) if rc in (0, 1) else rc


if __name__ == '__main__':
    sys.exit(main())
