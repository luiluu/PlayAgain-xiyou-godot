#!/usr/bin/env python3
"""T612 前置：启封全部战斗的现值清单、异常名单、按候选 K 的「现值→目标值」对照表。影子模式：只出表，不写任何游戏数据。

  python3 调怪表.py --k 0.45 --k 0.40 --k 0.34                # 用试算基准线，几个候选 K 一起出表（真开战取数，约 13 分钟；只要现值加 --no-target，约 2.5 分钟）
  python3 调怪表.py --k 0.40 --base 正式基准线.json            # E2 量完基准后换成正式的
  python3 调怪表.py --raw 上次取数.json                        # 不起游戏，只重排表（取数里带哪几个 K 就出哪几个）
  python3 调怪表.py --raw 上次取数.json --fill --k 0.45 …      # 只补上次没有的场次和缺的折算，补完存回 --save-raw，再重排表
  python3 调怪表.py --make-trial-base                          # 重造试算基准线（起游戏读一支参考队，H 用现行守层者血量倒推）

基准线文件：{"_note", "freeze": {"K": 量的时候的 K, ...}, "base": {层: {难度键: {H, G, E, A, S, L, team}}}, "difficulty": {"Q": {难度键: [6 段]}, "R": ...}}，
base、difficulty 的写法和 tianqi_data/enemy_line.json 一样，定稿后可以直接搬进去。K 只乘在 H（我方每回合伤害）上：H(K) ＝ H × K ÷ freeze.K。
"""
import argparse
import hashlib
import csv
import json
import math
import re
import statistics as stat
import sys
from collections import Counter, defaultdict
from pathlib import Path

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import 起引擎  # noqa: E402
from 战斗入口 import DB, Entry, GUARD, ROOT, TQ, load  # noqa: E402

DIFF = ['xunchang', 'jianxian', 'jiusi', 'lianyu', 'zhengdao']
DCN = ['寻常', '艰险', '九死', '炼狱', '证道']
TURNS = [6, 8, 10, 12, 15]
# 各档基准队带几个超强者（九死 4 强者；炼狱、证道 2 超强 2 强，D271）。首领每遇一个超强者全属性 +20%，规则不动，目标值写进数据前按这个人数除一次
STRONG = {'xunchang': 0, 'jianxian': 0, 'jiusi': 0, 'lianyu': 2, 'zhengdao': 2}
OUT = ROOT / '00_设计/启封调怪'
TRIAL = OUT / '基准线_试算.json'
TIER_CN = {'minion': '杂兵', 'uncommon': '罕见', 'rare': '稀有', 'elite': '精英', 'boss': '首领', 'unseen': '前所未见', 'abyss': '深渊', 'guardian': '守层者', 'outer': '天外首领', 'horseman': '骑士／特殊战'}
BOSSY = {'boss', 'guardian', 'outer', 'abyss', 'unseen', 'horseman'}
KIND_MECH = {'回复': '回血招', '吸血': '吸血招', '巨额常数≥1e6': '巨额常数伤害招', '巨额常数≥1e8': '巨额常数伤害招', '目标生命%': '按目标生命%扣血招',
             '读自身生命/魔法': '伤害读自己血量的招', '直接写HP/MP/TP': '直接改血／蓝的招'}


def n0(v):
    return '' if v is None else f'{round(v):,}'


def times(v):
    if v is None:
        return ''
    if v >= 100:
        return f'{v:,.0f}'
    return f'{v:.1f}' if v >= 1 else f'{v:.3g}'


def monotone(xs):
    """对数空间保序平滑（PAVA）：逐层不降"""
    st = []
    for x in xs:
        st.append([math.log(x), 1])
        while len(st) > 1 and st[-2][0] > st[-1][0]:
            b, a = st.pop(), st.pop()
            st.append([(a[0] * a[1] + b[0] * b[1]) / (a[1] + b[1]), a[1] + b[1]])
    return [math.exp(v) for v, n in st for _ in range(n)]


class Book:
    """一次取数 → 每场一条"""

    def __init__(self, raw, entry):
        self.raw, self.entry = raw, entry
        self.jobs = {j['key']: j for j in raw['jobs']}
        self.rows = defaultdict(dict)
        for r in raw['rows']:
            self.rows[r['key']][r['diff']] = r
        mech = load(ROOT / '00_设计/启封首领机制清单.json')['enemies']
        self.tags = {e['enemy_id']: sorted({KIND_MECH[t] for s in e['skills'] if s['skill_id'] != 8111 for t in s['tags'] if t in KIND_MECH}) for e in mech}
        self.timed = {e['enemy_id'] for e in mech for s in e['skills'] if s['skill_id'] in (983, 8203, 8208)}
        self.heal = {e['enemy_id'] for e in mech for s in e['skills'] if '回复' in s['tags'] and s['skill_id'] not in (8111, 6104, 6106, 6056)}
        self.ref = {f: self.total('T%d@%d' % (t, f)) for f, t in GUARD.items()}
        self.ref[34] = self.total('T469@34')
        for f, m in ((35, 'shadow'), (36, 'body')):
            self.ref[f] = [stat.median(self.total('K%s-%s@%d' % (ln, m, f))[i] for ln in ('war', 'famine', 'plague', 'death')) for i in range(5)]
        self.home = self._homes()
        self.over = {t: [int(pg['conditions']['turnA']) for pg in tr['pages'] if any(c['code'] == 353 for c in pg['list'])] for t, tr in enumerate(entry.troops) if tr}
        self.egg = set(load(TQ / 'enemy_line.json').get('mechanics', {}).get('easter_egg_excluded', {}))

    # ---- 一场的总血：开场＋会出现的援军＋变身／回满多出来的血条 ----
    def total(self, key, notes=None):
        out = []
        pages = self.raw['pages'].get(key, [])
        shown = {int(c[1][0]) for pg in pages for c in pg['cmds'] if c[0] == 335}
        for d in DIFF:
            r = self.rows[key].get(d)
            if r is None:
                out.append(None)
                continue
            es = r['enemies']
            tot, seen = 0.0, []
            for e in es:
                if not e['hidden'] or e['i'] in shown or -1 in shown or r['enemies'][e['i']]['horseman']:
                    tot += e['hp']
            tf = list(r['transforms'])
            for pg in pages:
                cur = {}
                for c in pg['cmds']:
                    if c[0] == 336 and tf:
                        t = tf.pop(0)
                        cur[t['i']] = t
                heals = [int(c[1][0] if c[1] and not isinstance(c[1][0], str) else -1) for c in pg['cmds'] if c[0] == 334]
                hp = pg['hp']
                for i, t in cur.items():
                    if any(h in (-1, i) for h in heals):
                        tot += t['hp'] - es[i]['hp'] * t['at']
                        seen.append('残血 %d%% 变身「%s」并回满' % (round(t['at'] * 100), t['name'].strip()))
                    else:
                        seen.append('残血 %d%% 变身「%s」（血不回）' % (round(t['at'] * 100), t['name'].strip()))
                if heals and not cur:
                    if hp:
                        for e in es:
                            if any(h in (-1, e['i']) for h in heals) and (not e['hidden'] or e['i'] in shown):
                                tot += e['hp'] * (1 - hp[1] / 100)
                        seen.append('残血 %d%% 回满%s' % (hp[1], '一次' if pg['span'] == 0 else '（同一血线可能反复回，血量按回一次算）'))
                    elif pg['turn'] and (pg['turn'][0] > 1 or pg['turn'][1] > 0):
                        seen.append('第 %d%s 回合回满（没算进总血）' % (pg['turn'][0], '＋%d×n' % pg['turn'][1] if pg['turn'][1] else ''))
            out.append(tot)
            if notes is not None and d == 'jianxian':
                notes.extend(dict.fromkeys(seen))
        return out

    # ---- 没写层号的地图：按原版血量折到同量级的层 ----
    def _homes(self):
        en, tr = self.entry.enemies, self.entry.troops

        def raw_hp(t):
            return sum(float(en[int(m['enemyId'])]['params'][0]) for m in tr[t]['members'])
        guard = {f: raw_hp(t) for f, t in GUARD.items()}
        ratio = defaultdict(list)  # 有层号的地图：同类战斗的原版总血 ÷ 本层守层者原版总血
        for j in self.jobs.values():
            if j.get('scaled') and j['kind'] in ('随机遇敌', '事件战', '深渊') and raw_hp(j['troop']) > 0:
                ratio[j['kind']].append(raw_hp(j['troop']) / guard[min(33, j['floor'])])
        mid = {k: stat.median(v) for k, v in ratio.items()}
        by = defaultdict(list)
        for j in self.jobs.values():
            if j['kind'] in ('随机遇敌', '事件战', '深渊') and not j.get('scaled') and raw_hp(j['troop']) > 0:
                by[self.region(j['map'])].append(math.log(raw_hp(j['troop']) / mid[j['kind']]))
        out = {}
        for reg, v in by.items():
            x = stat.median(v)
            out[reg] = (min(guard, key=lambda f: (abs(math.log(guard[f]) - x), f)), len(v))
        return out

    def region(self, m):
        infos, last = self.entry.infos, m
        while infos[m]['parentId']:
            last, m = m, infos[m]['parentId']
        return infos[m]['name'] if infos[m]['name'] not in ('挑战神魔之塔',) else infos[last]['name']

    def floor_of(self, j):
        """这场按哪一层算：战斗入口.calc 按 enemy_line.json 的 floor_by 定好了"""
        return j['calc_floor']

    def battle(self, key):
        j = self.jobs[key]
        f = self.floor_of(j)
        notes = []
        tot = self.total(key, notes)
        ref = self.ref[min(36, max(1, f))]
        ratio = [a / b if a and b else None for a, b in zip(tot, ref)]
        g = self.rows['T%d@%d' % (GUARD[min(f, 33)], min(f, 33))]['jianxian']['enemies'][0]
        r = self.rows[key]['jianxian']
        es = [e for e in r['enemies'] if e['hp'] > 0]
        out = max(max(e['atk'], e['mat']) * e['out'] for e in es) / max(1e-9, max(g['atk'], g['mat']) * g['out'])
        harm = max([max(e['harm'].values(), default=0) for e in es] + [0])
        return dict(key=key, job=j, floor=f, notes=notes, total=tot, ref=ref, ratio=ratio, out=out, harm=harm, turn_dmg=ref[1] / 8, enemies=r['enemies'], tier=self.tier(j, es))

    def tier(self, j, es):
        pri = ['horseman', 'guardian', 'outer', 'abyss', 'unseen', 'boss', 'elite', 'rare', 'uncommon', 'minion']
        return min((self.tier1(j, e) for e in es), key=pri.index)

    def tier1(self, j, e):
        t = j.get('tier') or {}
        return t.get(str(e['i']), t.get('*', e['tier']['tier']))

    def mech(self, e):
        out = list(self.tags.get(e['id'], []))
        if e['id'] in self.timed:
            out.append('到点秒人')
        if e['eva'] >= 0.3 or e['mev'] >= 0.3:
            out.append('闪避 %d%%／魔闪 %d%%' % (round(e['eva'] * 100), round(e['mev'] * 100)))
        if abs(e['hrg']) >= 0.01:
            out.append('每回合%s %.0f%% 血' % ('回' if e['hrg'] > 0 else '自己掉', abs(e['hrg']) * 100))
        if e['harm_pct']:
            out.append('全系减伤 %.0f%%' % (e['harm_pct'] * 100))
        return out


# ---------------- 三张表 ----------------

def write_list(bk, path):
    head = ['战斗', '层', '层怎么来的', '类别', '怎么进', '敌群号', '第几只', '敌人号', '名字', '档位', '什么时候出场'] + ['血量·' + d for d in DCN] + ['物攻·' + d for d in DCN] + \
           ['魔攻·' + d for d in DCN] + ['物防', '魔防', '敏捷', '出伤倍率', '集火招倍率', '固定减伤', '吃超强者人数加成', '特殊机制', '一场总血·艰险（含援军、变身、回满）', '同层守层者一场总血·艰险'] + \
           ['总血是同层守层者几倍·' + d for d in DCN] + ['出伤指数是同层守层者几倍', '这场的血线／变身／援军']
    n = 0
    with open(path, 'w', newline='', encoding='utf-8-sig') as fh:
        w = csv.writer(fh)
        w.writerow(head)
        for key in bk.jobs:
            if len(bk.rows[key]) < 5:
                continue
            b = bk.battle(key)
            j = b['job']
            rs = [bk.rows[key][d] for d in DIFF]
            shown = {int(c[1][0]) for pg in bk.raw['pages'].get(key, []) for c in pg['cmds'] if c[0] == 335}
            forms = [('开场' if not e['hidden'] else '半路出现' if e['i'] in shown or e['horseman'] else '藏着没人叫出来', [r['enemies'][i] for r in rs]) for i, e in enumerate(rs[1]['enemies'])]
            forms += [('残血 %d%% 变身后' % round(t['at'] * 100), [r['transforms'][i] for r in rs]) for i, t in enumerate(rs[1]['transforms'])]
            for when, five in forms:
                e = five[1]
                for k in ('def', 'mdf', 'out', 'harm'):
                    assert all(x[k] == e[k] for x in five), ('五档的 %s 不一样，这一列得拆开' % k, key, e['name'])
                harm = sorted(set(e['harm'].values()))
                fl = j['floor_src']
                mech = bk.mech(e) + ['第 %d 回合直接判输' % t for t in bk.over[j['troop']]]
                w.writerow([key, b['floor'], fl, j['kind'], j['how'], j['troop'], e['i'] + 1, e['id'], e['name'].strip(), TIER_CN[bk.tier1(j, e)], when] +
                           [round(x['hp']) for x in five] + [x['atk'] for x in five] + [x['mat'] for x in five] +
                           [e['def'], e['mdf'], '～'.join(str(v) for v in sorted({min(x['agi'] for x in five), max(x['agi'] for x in five)})), '%.3g' % e['out'], '%.3g' % e['focus'][1] if e['focus'][0] else '', '～'.join(n0(h) for h in ([harm[0], harm[-1]] if len(harm) > 1 else harm)),
                            '是' if e['boss'] else '', '；'.join(mech), round(b['total'][1]), round(b['ref'][1])] + [times(v) for v in b['ratio']] + [times(b['out']), '；'.join(b['notes'])])
                n += 1
    return n


def judge(bk):
    """→ [(严重度, 类, 说明, battle)]，一场可以挂几条，按最重的一条排"""
    res = []
    for key, j in bk.jobs.items():
        if len(bk.rows[key]) < 5 or j['kind'] in ('天启骑士', '木桩') or j.get('variant'):
            continue
        b = bk.battle(key)
        x, hits = b['ratio'][1], []
        egg = any(str(e['id']) in bk.egg for e in b['enemies'])
        if x and x >= 100:
            hits.append((3 + math.log10(x) / 20, '甲·还是原版量级', '总血是同层守层者的 %s 倍' % times(x)))
        elif x and x >= 5 and j['kind'] != '守层者':
            hits.append((2 + math.log10(x) / 20, '乙·同层落差离谱', '总血是同层守层者的 %s 倍' % times(x)))
        elif x and x <= 0.02 and b['tier'] in BOSSY and j['kind'] != '守层者':
            hits.append((1.2 - math.log10(max(x, 1e-9)) / 40, '乙·同层落差离谱', '%s档只有同层守层者 %s%% 的血，一下就倒' % (TIER_CN[b['tier']], times(x * 100))))
        if b['harm'] >= b['turn_dmg'] and b['harm'] > 0:
            hits.append((2.9 + math.log10(b['harm'] / b['turn_dmg']) / 40, '甲·固定减伤打不动', '每一下先减 %s，全队一回合才打 %s' % (n0(b['harm']), n0(b['turn_dmg']))))
        elif b['harm'] >= b['turn_dmg'] / 10 and b['harm'] > 0:
            hits.append((1.8, '丙·机制和数值冲突', '每一下先减 %s，是全队一回合伤害的 %d%%，多段招基本打不动' % (n0(b['harm']), 100 * b['harm'] / b['turn_dmg'])))
        if b['out'] >= 10:
            hits.append((2.5 + math.log10(b['out']) / 20, '乙·同层落差离谱', '攻击×出伤倍率是同层守层者的 %s 倍' % times(b['out'])))
        rep = [t for t in b['notes'] if '反复' in t]
        if rep:
            hits.append((1.7, '丙·机制和数值冲突', rep[0]))
        if j['kind'] == '守层者' and b['notes']:
            hits.append((1.0, '丙·机制和数值冲突', '；'.join(b['notes'])))
        if any(e['id'] in bk.timed for e in b['enemies']) and not egg:
            hits.append((1.5, '丙·机制和数值冲突', '到点秒人（D436 留着），血量要让人来得及打完'))
        if bk.over[j['troop']]:
            hits.append((1.5, '丙·机制和数值冲突', '第 %d 回合直接判输，血量要让人来得及打完' % bk.over[j['troop']][0]))
        if hits:
            hits.sort(reverse=True)
            res.append((hits[0][0], hits, b, egg))
    res.sort(key=lambda t: -t[0])
    return res


def fold(bk, res):
    """同一个敌群在好几层都出现（副本协会主席等）的并成一行"""
    grp = {}
    for sev, hits, b, egg in res:
        k = (b['job']['troop'], b['job']['kind'], hits[0][1])
        grp.setdefault(k, []).append((sev, hits, b, egg))
    return sorted(grp.values(), key=lambda v: -v[0][0])


def write_bad(bk, path):
    res = judge(bk)
    rows = fold(bk, res)
    by = defaultdict(list)
    for v in rows:
        by[v[0][1][0][1]].append(v)
    L = ['# 启封战斗异常名单（按严重程度排）', '',
         '- 取数：真开战读的生效值（K %s、敌人生命统一 ×%s%%），艰险档、弱者队（没有超强者上场，首领还没吃「每个超强者 +20%% 全属性」）。' % (bk.raw['stamp']['base_damage'], round(bk.raw['stamp']['enemy_hp_pct'])),
         '- 「同层守层者」比的是**一场总血**（开场＋半路出现的＋变身、回满多出来的）。全队一回合伤害＝同层守层者艰险总血 ÷ 8（现行表的口径，不是实量）。',
         '- 一场挂几种毛病的只在最重的那类里出现一次，别的毛病写在「还有」。同一个敌群在好几层都碰得到的并成一行。', '',
         '| 类 | 几个敌群 | 几场（敌群×层） |', '|---|--:|--:|']
    order = ['甲·还是原版量级', '甲·固定减伤打不动', '乙·同层落差离谱', '丙·机制和数值冲突']
    for c in order:
        L.append('| %s | %d | %d |' % (c, len(by[c]), sum(len(v) for v in by[c])))
    for c in order:
        L += ['', '## ' + c, '', '| 层 | 战斗 | 类别 | 怎么进 | 艰险总血 | 同层守层者 | 倍数 | 毛病 | 还有 | 敌群 |', '|---|---|---|---|--:|--:|--:|---|---|--:|']
        for v in by[c]:
            _, hits, b, egg = v[0]
            fl = sorted({x[2]['floor'] for x in v})
            fs = str(fl[0]) if len(fl) == 1 else '%d～%d（%d 层）' % (fl[0], fl[-1], len(fl)) if len(fl) > 2 else '、'.join(map(str, fl))
            nm = '＋'.join(dict.fromkeys(e['name'].strip() for e in b['enemies'])).replace('|', '／')[:46]
            L.append('| %s | %s%s | %s | %s | %s | %s | %s | %s | %s | %d |' % (fs, nm, '（彩蛋，D436 不改）' if egg else '', b['job']['kind'], b['job']['how'][:44], n0(b['total'][1]), n0(b['ref'][1]), times(b['ratio'][1]),
                                                                        hits[0][2], '；'.join(h[2] for h in hits[1:]), b['job']['troop']))
    L += thin(bk)
    path.write_text('\n'.join(L) + '\n', encoding='utf-8')
    return Counter({c: len(by[c]) for c in order}), res


def thin(bk):
    """写着层号的地图里，不带首领的普通战斗按层汇总：一场总血是同层守层者的百分之几（一场一场列太多，单独成表）"""
    by = defaultdict(list)
    for key, j in bk.jobs.items():
        if j['kind'] in ('随机遇敌', '事件战') and j.get('scaled') and len(bk.rows[key]) == 5:
            b = bk.battle(key)
            if b['tier'] not in BOSSY and b['ratio'][1]:
                by[j['floor']].append((b['ratio'][1] * 100, b['total'][1], '＋'.join(dict.fromkeys(e['name'].strip() for e in b['enemies']))))
    L = ['', '## 附：有层号的地图，小怪薄成什么样（按层）', '',
         '缩血是按「原版血 ÷ 本层守层者原版血」同比缩的，原版小怪和守层者差几万倍，缩完就只剩几点血。新线的起点是一组杂兵约 1 回合、罕见 1.5 回合清完，折成守层者总血大约是 12%～40%。', '',
         '| 层 | 几场 | 中位（守层者的百分之几） | 不到 1% 的几场 | 最薄的一场（总血） |', '|--:|--:|--:|--:|---|']
    for f, v in sorted(by.items()):
        v.sort()
        L.append('| %d | %d | %s%% | %d | %s（%s） |' % (f, len(v), times(stat.median(x[0] for x in v)), sum(x[0] < 1 for x in v), v[0][2][:30], n0(v[0][1])))
    a = [x[0] for v in by.values() for x in v]
    L.append('| 合计 | %d | %s%% | %d | |' % (len(a), times(stat.median(a)), sum(x < 1 for x in a)))
    return L


def did(x):
    """单次封顶卡住的怪，每回合实际做到该打的百分之几（机制扣血算在内）"""
    s = x['short']
    return 100 * (1 - (s['target'] - s['direct']) / s['out'])


def write_short(bk, k, path):
    """单次封顶优先之后做不满的怪（艰险）：一只一行，只补出手的话要补到几次。攻、招式倍率、打几个人都不动，按现有几招的出手比例一起加"""
    skills = load(DB / 'Skills.json')
    by, n, full = defaultdict(list), 0, 0
    for key, j in bk.jobs.items():
        r = bk.rows[key].get('jianxian')
        if not r or 'target' not in r or j.get('excluded') or j['kind'] == '木桩':
            continue
        for e, x in zip(r['enemies'], r['target'][k]['enemies']):
            if x['tier'] == 'horseman' or str(e['id']) in bk.egg or (x['new'] or {}).get('atk') is None:
                continue
            n += 1
            if not x.get('short'):
                full += 1
                continue
            now = sum(c for c, pw, _ in x['casts'].values() if pw > 0)
            s = x['short']
            by[e['id']].append(dict(f=r['target'][k]['floor'], name=e['name'].strip(), tier=TIER_CN[x['tier']], did=did(x), now=now, need=now * s['target'] / s['direct'] if s['direct'] > 0 else None, sk=s['skills']))
    rg = lambda v, fm: fm % v[0] if fm % v[0] == fm % v[-1] else (fm + '～' + fm) % (v[0], v[-1])
    rows = []
    for i, v in by.items():
        need = sorted(q['need'] for q in v if q['need'])
        rows.append((min(q['did'] for q in v), '| %s（%d） | %s | %s | %d | %s | %s | %s | %s |' % (
            v[0]['name'], i, v[0]['tier'], rg(sorted(q['f'] for q in v), '%d'), len(v), rg(sorted(q['did'] for q in v), '%.0f%%'), rg(sorted(q['now'] for q in v), '%.1f'), rg(need, '%.1f') if need else '补出手没用',
            '、'.join('%s（%s）' % (skills[int(q)]['name'].strip(), q) for q in dict.fromkeys(q for w in v for q in w['sk'])))))
    rows.sort(key=lambda q: q[0])
    al = [q['need'] for v in by.values() for q in v if q['need']]
    lv = [sum(q <= 8 for q in al), sum(8 < q <= 16 for q in al), sum(q > 16 for q in al)]
    path.write_text('\n'.join([
        '# 单次封顶优先之后做不满的怪（艰险，脚本生成，别手改）', '',
        '有攻的 %d 行里，做满 %d 行，做不满 %d 行、%d 只怪。攻已经停在单次封顶以内的最大处；**只补出手**，招的倍率、打几个人都不动。' % (n, full, n - full, len(by)), '',
        '「做到几成」＝每回合实际打掉的 ÷ 该打掉的（机制扣血算在内）。「要补到几次」按现有几招的出手比例一起加、每次伤害不变来算，没开战验。三个 K 只差血量，这张表都一样。', '',
        '艰险守 8 回合，一回合一动就是 8 次。做不满的行里：补到 8 次以内就够的 %d 行；要 8～16 次（一回合最多两动）的 %d 行；要 16 次以上（一回合两动还不够）的 %d 行。' % tuple(lv), '',
        '| 怪（敌人号） | 档 | 层 | 行 | 做到几成 | 8 回合现在出手几次 | 要补到几次 | 单次封顶卡住的招 |', '|---|---|---|--:|--:|--:|--:|---|'] + [q[1] for q in rows]) + '\n', encoding='utf-8')
    return n, full, len(by)


def write_target(bk, k, path, note):
    head = ['战斗', '层', '类别', '怎么进', '敌群号', '第几只', '敌人号', '名字', '档位', '难度', '血量·现值', '血量·目标', '目标÷现值', '目标血池（没折机制）', '物攻·现值', '物攻·目标', '魔攻·现值', '魔攻·目标', '物防·现值', '物防·目标',
            '魔防·现值', '魔防·目标', '敏捷·现值', '敏捷·目标', '固定减伤·现值', '固定减伤·目标', '每回合该打掉我方多少血', '变身后', '血量·目标（吸血按档位上限计）', '单次封顶卡住的招', '每回合只做到该打的几成', '取下限攻单次仍超封顶', '超强者折算', '基准队实际面对的血量', '出不了完整目标值的原因']
    st = Counter()
    with open(path, 'w', newline='', encoding='utf-8-sig') as fh:
        w = csv.writer(fh)
        w.writerow(['【%s】影子模式，没写进游戏。现值、目标都是队里没有超强者时的数；炼狱、证道的首领已按基准队 2 个超强者折过一次' % note])
        w.writerow(head)
        for key, j in bk.jobs.items():
            for d, dn in zip(DIFF, DCN):
                r = bk.rows[key].get(d)
                if not r or 'target' not in r:
                    continue
                t = r['target'][k]
                for e, x in zip(r['enemies'], t['enemies']):
                    new = x['new'] or {}
                    why = '；'.join(q for q in x['flags'] if q.startswith('轨迹空')) if x['new'] else '；'.join(dict.fromkeys(q.replace('待判（暂不出新值）：', '') for q in x['flags'])) or '；'.join(q['what'] for q in t['pending'] if q['idx'] in (-1, e['i']))
                    if j['kind'] == '木桩':
                        continue
                    if str(e['id']) in bk.egg:
                        x = {**x, 'pool': None, 'out': None}
                        new, why = {}, '彩蛋首领，D436 不改'
                    elif j.get('excluded'):
                        x = {**x, 'pool': None, 'out': None}
                        new, why = {}, j['excluded']
                    elif x['tier'] == 'horseman':
                        why = '骑士、五条悟试炼第一轮不进线（骑士只换算不改数，归 T014）'
                    cut = STRONG[d] if e['boss'] and x['tier'] != 'horseman' and str(e['id']) not in bk.egg else 0
                    if cut:
                        assert x.get('strong', {}).get('n') == cut, ('取数里没有这一档的超强者折算，加 --fill 补', key, d)
                        x = {**x, **{q: x['strong'][q] for q in ('new', 'flags', 'phases', 'ls_cap', 'short')}}
                        new = x['new'] or {}
                    hp = new.get('mhp') if new.get('mhp') and new['mhp'] > 0 else x['pool']
                    face = hp
                    if cut:
                        m = 1 + 0.2 * cut
                        hp = hp and round(hp / m)
                        new = {q: v if v is None else round(v / m) for q, v in new.items()}
                        x['phases'] = [{**p, 'mhp': round(p['mhp'] / m)} for p in x['phases']]  # 变身后、吸血参考血量同一口径
                        x['ls_cap'] = x['ls_cap'] and round(x['ls_cap'] / m)
                        st['折过超强者'] += 1
                    st['行'] += 1
                    st['血量出了目标' if hp else '血量没出'] += 1
                    st['攻击出了目标' if new.get('atk') is not None else '攻击没出'] += 1
                    harm = max(e['harm'].values(), default=0)
                    w.writerow([key, t['floor'], j['kind'], j['how'], j['troop'], e['i'] + 1, e['id'], e['name'].strip(), TIER_CN[x['tier']], dn, round(e['hp']), hp, '%.3g' % (hp / e['hp']) if hp and e['hp'] else '', x['pool'],
                                e['atk'], new.get('atk'), e['mat'], new.get('mat'), e['def'], new.get('def'), e['mdf'], new.get('mdf'), e['agi'], new.get('agi'), round(harm), 0 if hp else '', x['out'],
                                '；'.join('第 %d 回合变成敌人 %d，最大生命 %s' % (p['turn'], p['id'], n0(p['mhp'])) for p in x.get('phases', [])[1:]), x.get('ls_cap'),
                                '、'.join(x['short']['skills']) if x.get('short') and x['out'] else '', '%.0f%%' % did(x) if x.get('short') and x['out'] else '', '是' if any('仍超' in q for q in x['flags']) and x['out'] else '',
                                '全属性÷%.1f，出伤再÷%.1f（偶数回合霸体）' % (m, (1 + m) / 2) if cut else '', face, why])
    return st


def trial_base(raw, team, entry):
    """试算基准线：H 从现行守层者血量倒推再抹平，参考队读一支丙档中位装备队，五档 Q／R 先按 100。只为把工具跑通、看个大概，不能拿去定数"""
    bk = Book(raw, entry)
    fl = list(range(1, 35))
    h0 = [bk.rows['T%d@%d' % (GUARD.get(f, 469), f)]['jianxian']['enemies'] for f in fl]
    rawh = [sum(e['hp'] for e in es if not e['hidden']) / 8 for es in h0]
    sm = monotone(rawh)
    H = {f: v for f, v in zip(fl, sm)}
    H[35] = H[36] = H[34]
    av = {}
    for f in sorted({r['floor'] for r in team['rows']}):
        rs = [r['team'] for r in team['rows'] if r['floor'] == f]
        one = rs[0]
        ph = [m['atk'] for t in rs for m in t if m['phys']]
        mg = [m['mat'] for t in rs for m in t if not m['phys']]
        av[f] = {'E': sum(m['mhp'] for m in one), 'A': {'atk': round(stat.median(ph or mg)), 'mat': round(stat.median(mg or ph))}, 'S': round(stat.median(m['agi'] for t in rs for m in t)),
                 'L': round(stat.median(m['luk'] for t in rs for m in t)),
                 'team': [{'mhp': m['mhp'], 'def': m['def'], 'mdf': m['mdf'], 'take_phys': m['taken'], 'take_mag': m['taken'], 'take_certain': m['taken'], 'hit': 100, 'eva': m['eva'], 'mev': m['mev']} for m in one]}
    base = {}
    for f in range(1, 37):
        a = av[max((x for x in av if x <= f), default=min(av))]
        one = {'H': round(H[f]), 'G': {'2': 150, '3': 180, '4': 200, '5': 220}, **a}
        base[str(f)] = {d: one for d in DIFF}
    return {'_note': '【试算，不是实量】H＝现行守层者那场艰险开场血 ÷ 8 回合，再抹成逐层不降；参考队＝艰险丙档中位装备 3 强 1 弱一支队，隔几层读一次、中间沿用低的那层；群效率 G 用设计稿 2.6.7 的示意数；五档 Q、R 都先当 100。E2 量完整份换掉。',
            'freeze': {'K': raw['stamp']['base_damage'], 'enemy_hp_pct': raw['stamp']['enemy_hp_pct'], 'kind': '试算'}, 'raw_H': {str(f): round(v) for f, v in zip(fl, rawh)}, 'base': base,
            'difficulty': {c: {d: [100] * 6 for d in DIFF} for c in 'QR'}}


DIFFS = ['xunchang', 'jianxian', 'jiusi', 'lianyu', 'zhengdao']


def dump_parts(cfg, save):
    """一档难度起一次游戏、出完就落盘；中途断了重跑同一条命令，已出的档直接用。工程、参数有任何改动，指纹就变，不会用旧数。"""
    h = hashlib.md5(json.dumps(cfg, ensure_ascii=False, sort_keys=True).encode())
    proj = 起引擎.PROJ
    for f in sorted([*(proj / 'modes/xiyou').rglob('*.gd'), *(proj / 'modes/xiyou/tianqi_data').rglob('*.json'), *起引擎.HERE.glob('*.gd')]):
        h.update(f.read_bytes())
    raw = None
    for d in DIFFS:
        part = Path('%s.%s.%s.json' % (save, d, h.hexdigest()[:10]))
        one = load(part) if part.exists() else 起引擎.run({**cfg, 'diffs': [d]}, part)
        print('取完', d, len(one['rows']), '行', flush=True)
        if raw is None:
            raw = one
            continue
        if one['stamp'] != raw['stamp']:
            sys.exit('各档取数时的规则不一样，删掉 %s.* 重取' % save)
        raw['rows'] += one['rows']
        raw['errors'] += one['errors']
        raw['cross_n'] = raw.get('cross_n', 0) + one.get('cross_n', 0)
        for k, v in one.get('pages', {}).items():
            raw['pages'].setdefault(k, v)
    return raw


def missing(old, jobs, sent, ks):
    """上次取数里缺哪些（场，难度）：没取过、开法变了、少了某个 K、首领少了超强者折算"""
    was, rows = {j['key']: j for j in old['jobs']}, {(r['key'], r['diff']): r for r in old['rows']}
    same = ('troop', 'map', 'floor', 'prog', 'guard', 'scaled', 'tier', 'special', 'level', 'calc_floor', 'excluded')
    out = []
    for j, s in zip(jobs, sent):
        o, need = was.get(j['key']), []
        for d in DIFF:
            r = rows.get((j['key'], d))
            ok = r and o and all(o.get(c) == j.get(c) for c in same) and all(k in r.get('target', {}) for k in ks)
            if ok and STRONG[d]:
                ok = all(not e['boss'] or r['target'][k]['enemies'][e['i']].get('strong', {}).get('n') == STRONG[d] for k in ks for e in r['enemies'])
            if not ok:
                need.append(d)
        if need:
            out.append({**s, 'diffs': need})
    return out


def merge(old, new, jobs, entry):
    """补取的并进上次的；重取的行现值要和上次一样，不一样就报出来"""
    keys = {j['key']: j for j in jobs}
    rows = {(r['key'], r['diff']): r for r in old['rows'] if r['key'] in keys}
    for r in new['rows']:
        k = (r['key'], r['diff'])
        if k in rows and (rows[k]['enemies'] != r['enemies'] or rows[k]['transforms'] != r['transforms']):
            new['errors'].append(['重取的现值和上次不一样', *k])
        rows[k] = r
    assert old['stamp'] == new['stamp'], ('两次取数的参数不同', old['stamp'], new['stamp'])
    new['rows'] = sorted(rows.values(), key=lambda r: DIFF.index(r['diff']))
    new['pages'] = {k: v for k, v in {**old['pages'], **new.get('pages', {})}.items() if k in keys}
    new['errors'] = old['errors'] + new['errors']
    # 和 E1 互对过的场数按条件数（取数_主体.gd _target 末尾同一个条件）
    new['cross_n'] = sum(not keys[k].get('tier') and int(keys[k]['map']) > 0 and 'excluded' not in keys[k] for k, _ in rows)
    return new


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--k', action='append', type=float, default=[])
    ap.add_argument('--base', default=str(TRIAL))
    ap.add_argument('--raw', help='复用上次取数，不起游戏')
    ap.add_argument('--save-raw', default='/tmp/t612_取数.json')
    ap.add_argument('--out', default=str(OUT))
    ap.add_argument('--make-trial-base', action='store_true')
    ap.add_argument('--team', help='复用上次读的参考队')
    ap.add_argument('--no-target', action='store_true', help='只出现值清单和异常名单')
    ap.add_argument('--fill', action='store_true', help='配 --raw：只补缺的场次和折算')
    a = ap.parse_args()
    entry = Entry()
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    jobs = entry.jobs()
    if a.make_trial_base:
        raw = load(a.raw) if a.raw else sys.exit('先用 --no-target 取一次数，再 --raw 给进来')
        raw.setdefault('jobs', jobs)
        team = load(a.team) if a.team else 起引擎.run({'mode': 'team', 'floors': [1, 5, 11, 18, 25, 30], 'seeds': [11], 'sets': 5}, a.save_raw + '.team.json')
        TRIAL.write_text(json.dumps(trial_base(raw, team, entry), ensure_ascii=False, indent=1), encoding='utf-8')
        print('写好', TRIAL)
        return
    base = None if a.no_target or (a.raw and not a.fill) else load(a.base)
    if a.raw and not a.fill:
        raw = load(a.raw)
    else:
        cfg = {'mode': 'dump', 'jobs': jobs}
        if base:
            if not a.k:
                a.k = [float(base['freeze']['K'])]
            cfg['jobs'] = [{**j, 'floor': j['calc_floor']} for j in jobs]
            k0 = float(base['freeze']['K'])
            cfg['bases'] = {'%g' % k: {f: {d: {**b, 'H': round(b['H'] * k / k0)} for d, b in v.items()} for f, v in base['base'].items()} for k in a.k}
            cfg['difficulty'] = base['difficulty']
            cfg['cross_check'] = True
            cfg['strong'] = STRONG
        note = {'jobs': jobs, 'base_note': base['_note'] if base else '', 'base_kind': base['freeze'].get('kind', '实量') if base else ''}

        def save(r):
            r.update(note)
            Path(a.save_raw).write_text(json.dumps(r, ensure_ascii=False), encoding='utf-8')
            return r
        if a.raw:  # 分批补，每批不超过 10 分钟；断了拿存下的那份接着 --fill
            raw = load(a.raw)
            todo = missing(raw, jobs, cfg['jobs'], ['%g' % k for k in a.k])
            print('补取 %d 场 %d 行' % (len(todo), sum(len(j['diffs']) for j in todo)), flush=True)
            for i in range(0, len(todo), 200):
                raw = save(merge(raw, 起引擎.run({**cfg, 'jobs': todo[i:i + 200]}, a.save_raw + '.批.json', 600), jobs, entry))
                print('  补到', min(i + 200, len(todo)), '对不上', len(raw['errors']), flush=True)
        else:
            raw = save(dump_parts(cfg, a.save_raw))
    raw.setdefault('jobs', jobs)
    if raw['errors']:
        print('取数里有 %d 条对不上，先看：' % len(raw['errors']), raw['errors'][:8])
    bk = Book(raw, entry)
    print('战斗 %d 场，清单 %d 行' % (len(bk.jobs), write_list(bk, out / '战斗清单_现值.csv')))
    c, _ = write_bad(bk, out / '异常名单.md')
    print('异常（按敌群数）', dict(c))
    print('没层号的地方按原版血量折到第几层', {k: v[0] for k, v in bk.home.items()})
    ks = sorted({k for r in raw['rows'] for k in r.get('target', {})}, key=float, reverse=True)
    for k in ks:
        kind = raw.get('base_kind') or '试算'
        is_trial = kind != '实量'
        st = write_target(bk, k, out / ('目标值_%sK%s.csv' % ('试算_' if is_trial else '', k)), '%s：K %s，基准线：%s' % (kind, k, raw.get('base_note', '')))
        print('K', k, dict(st))
    if ks:
        print('艰险有攻 %d 行，做满 %d 行，做不满的怪 %d 只' % write_short(bk, ks[0], out / '做不满_逐只补出手.md'))
    if 'cross_n' in raw:
        print('和 E1 影子报告逐只互对 %d 场' % raw['cross_n'])
    sys.exit(1 if raw['errors'] else 0)


if __name__ == '__main__':
    main()
