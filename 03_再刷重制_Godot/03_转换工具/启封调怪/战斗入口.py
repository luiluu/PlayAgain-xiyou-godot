#!/usr/bin/env python3
"""T612 前置：启封能遇到的每一场战斗 → 取数任务单。

入口闭包用 T609 的《启封敌人招式清单.json》troop_paths／map_paths（从启封新开局大厅起走可达地图、事件、公共事件、随机遇敌、代码入口，
已剔掉只在西游档出现的），这里补四件事：定每场在哪一层、补 T609 漏的角色突破战和包庚放开的传承者、去掉启封拿不到入口道具的、
把代码入口的特殊战按游戏真正的开法列出来。

  python3 战斗入口.py --check     # 漏项自检：把可达地图的事件、技能、物品能走到的开战指令逐个比清单，漏一个没写原因的就退出 1
"""
import json
import re
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROJ = ROOT / '01_Godot工程'
X = PROJ / 'modes/xiyou'
DB = X / 'generated/db'
TQ = X / 'tianqi_data'
CN = '零一二三四五六七八九十'
HALL = 4
DOOR = 36  # 大厅通往各层的门：按变量 20 送人
# 守层者那场（XGuardianRework.TROOPS，取数时会再和游戏里的 troop_floor 对一遍）
GUARD = {1: 4, 2: 5, 3: 8, 4: 22, 5: 28, 6: 39, 7: 52, 8: 53, 9: 67, 10: 69, 11: 109, 12: 110, 13: 111, 14: 118, 15: 138, 16: 172, 17: 173,
         18: 174, 19: 333, 20: 456, 21: 457, 22: 458, 23: 459, 24: 460, 25: 461, 26: 462, 27: 463, 28: 464, 29: 465, 30: 466, 31: 467, 32: 468, 33: 469}
LEVEL_CAP = json.loads((TQ / 'enemy_line.json').read_text(encoding='utf-8'))['floor_by']['level_floor']  # 和生成器同一份；75 级往上照 tianqi_data/summit.json：打完 33 层开 80、打完 35 层开 81
# T609 漏的：角色自己的突破招 → 公共事件 → 开战。学会等级读 Classes.json（自检里核），层＝等级上限第一次够得着的那层
BREAK = [(823, '小明', 45, 1554), (824, '小明', 60, 1555), (824, '小明', 75, 1556), (825, '小明', 80, 1561), (902, '张无忌', 45, 1597), (901, '张三丰', 45, 1600), (2028, '夏娜', 50, 1706)]
BREAK_SKILL = {1554: (99, 8064), 1555: (99, 8065), 1556: (99, 8066), 1597: (87, 5844), 1600: (86, 5856), 1706: (154, 10017), 1561: (99, 8070)}  # 8070 不是升级学的：30 层弥罗宫（M146/E6）小明 80 级时教
# 包庚（tianqi_sect.gd 的 page_override）绕过教派开关放开的传承者；T609 按开关关着判成进不去，漏了。同类绕过的只有这一处
PASS = [(32, 8), (116, 7), (147, 5)]
# 死神觉醒线后半段要「强者的证明」（物品 1982）：只在蜜雪冰城（M225）和终末之间（M55）给，这两张图启封都进不去，代码、数据表里也没有别的来源 → 启封打不到。
# 2010（凤凰殿）、2013（灵王宫）同条件，图本来就进不去，T609 没收
NO_ITEM = {2011: '完现术（M235），进图要物品 1982', 2012: '麒麟殿（M236），进图要物品 1982', 2018: '29 层 M144/E15，要物品 1982', 2019: '31 层 M148/E39，要物品 1982'}
# 有开战指令、启封打不到的（自检用）：敌群 → 原因
OUT_OF = {**{t: '求道者，要教派开关，启封不开（包庚只放开传承者）' for t in [*range(748, 766), *range(798, 815)]},
          **{t: '守护者，要教派开关，启封不开' for t in [767, *range(791, 798)]},
          **{t: '洪荒宝宝，入口 M4/E66 在启封裁掉（XTianqiTrim.HONGHUANG_EVENTS）' for t in range(848, 858)},
          420: '物品 781 召唤，启封拿不到这件物品', **NO_ITEM}


def load(p):
    return json.loads(Path(p).read_text(encoding='utf-8'))


def parse_floor(t):
    m = re.search(r'(\d+)\s*层', t)
    if m:
        return int(m[1])
    m = re.search(r'([一二三四五六七八九十]+)层', t)
    if not m:
        return 0
    s = m[1]
    if '十' not in s:
        return CN.index(s)
    a, b = s.split('十', 1)
    return (CN.index(a) if a else 1) * 10 + (CN.index(b) if b else 0)


def level_floor(lv):
    return next(f for f, cap in LEVEL_CAP if cap >= lv)


class Entry:
    def __init__(self):
        self.infos = load(DB / 'MapInfos.json')
        self.troops = load(DB / 'Troops.json')
        self.enemies = load(DB / 'Enemies.json')
        src = load(ROOT / '00_设计/启封敌人招式清单.json')
        self.troop_paths = {int(t): p for t, p in src['troop_paths'] if int(t) not in NO_ITEM}
        self.map_paths = {int(m): p for m, p in src['map_paths']}
        self.floor_by = load(TQ / 'enemy_line.json')['floor_by']
        for m, ev in PASS:
            for t in self.event_fights(m, ev):
                self.troop_paths.setdefault(t, []).append('M%d/E%d' % (m, ev))
        self._door()
        self._entry_floor()

    def map_floor(self, m):
        """和 XDungeon.map_floor 一样：沿地图树往上找名字里的「N层」"""
        n = 0
        while m and n < 20 and m < len(self.infos) and self.infos[m]:
            f = parse_floor(self.infos[m]['name'])
            if f > 0:
                return f
            m, n = self.infos[m]['parentId'], n + 1
        return 0

    def event_fights(self, m, ev):
        e = next(e for e in load(X / ('generated/maps/Map%03d.json' % m))['events'] if e and e['id'] == ev)
        return sorted({int(c['parameters'][1]) for pg in e['pages'] for c in pg['list'] if c['code'] == 301 and c['parameters'][0] == 0})

    def map_name(self, m):
        if m >= len(self.infos) or not self.infos[m]:
            return '?'
        return self.infos[m]['name']

    def _door(self):
        """大厅的门：变量 20＝几层送到哪张图（29 层「住轮天外」这类名字里没层号的也在里面）"""
        self.door = {}
        ev = next(e for e in load(X / 'generated/maps/Map004.json')['events'] if e and e['id'] == DOOR)
        for pg in ev['pages']:
            st = {}
            for c in pg['list']:
                st = {k: v for k, v in st.items() if k < c['indent']}
                p = c['parameters']
                if c['code'] == 111 and p[0] == 1 and p[1] == 20 and p[2] == 0 and p[4] == 0:
                    st[c['indent']] = int(p[3])
                elif c['code'] == 201 and p[0] == 0 and st:
                    self.door.setdefault(int(p[1]), max(st.values()))

    def _entry_floor(self):
        """每张图最早从第几层进得去（沿 T609 的地图入口链取最小；大厅的门按层号，大厅里别的传送算 1 层就能去）"""
        e = {m: self.map_floor(m) for m in self.map_paths if self.map_floor(m)}
        e.update({m: f for m, f in self.door.items()})
        fixed = set(e)
        for _ in range(60):
            moved = False
            for m, ps in self.map_paths.items():
                if m in fixed:
                    continue
                for p in ps:
                    g = re.match(r'M(\d+)/E(\d+)', p)
                    if not g:
                        continue
                    a, ev = int(g[1]), int(g[2])
                    v = 1 if a == HALL and ev != DOOR else e.get(a)
                    if v and v < e.get(m, 99):
                        e[m], moved = v, True
            if not moved:
                break
        self.entry = e

    def names(self, troop):
        t = self.troops[troop] if troop < len(self.troops) else None
        return '＋'.join(self.enemies[int(m['enemyId'])]['name'] for m in (t or {}).get('members', []))

    def calc(self, j):
        """按哪一层、哪一档算（D505、D506、D509）：规则在 enemy_line.json 的 floor_by，和生成器 floor_info 同一份、同一先后；取数时逐场互对"""
        fb, t, sp = self.floor_by, str(j['troop']), j.get('special', {})
        j['calc_floor'], j['floor_src'] = j['floor'], '地图写着层号' if j.get('scaled') else '玩法规定'
        if j['troop'] in fb['excluded']['troops']:
            j['excluded'] = '%s：%s' % (fb['excluded']['ref'], fb['excluded']['reason'])
        if j['guard'] or j['kind'] in ('木桩', '七印', '心魔', '天启骑士', '七首之龙', '五条悟试炼', '大厅'):
            return
        if t in fb['troops']:
            r = fb['troops'][t]
            j.update(calc_floor=r['floor'], floor_src='表里按敌群写死（%s）' % r['ref'], tier={'*': r['tier']})
        elif t in fb['breaks']:
            lv = j.get('level', fb['breaks'][t]['levels'][0])
            j.update(calc_floor=level_floor(lv), floor_src='按角色等级（%d 级）' % lv, tier={'*': fb['breaks'][t]['tier']})
        elif j['troop'] in fb['trial_troops']['troops']:
            j.update(floor_src='跟修行进度，和本层守层者一比一', tier={'*': fb['trial_troops']['tier']})
        elif sp.get('kind') == 'preset' and sp['key'] in fb['presets'].get(sp['line'], {}):
            j.update(calc_floor=fb['presets'][sp['line']][sp['key']]['floor'], floor_src='剧情战单独写层')
        elif str(j['map']) in fb['maps']:
            j.update(calc_floor=fb['maps'][str(j['map'])]['floor'], floor_src='表里按地图写死（D509）')

    def jobs(self):
        out = self._jobs()
        for j in out:
            self.calc(j)
        return out

    def _jobs(self):
        out = []

        def add(key, troop, mp, floor, prog, how, kind, **kw):
            out.append(dict(key=key, troop=troop, map=mp, floor=floor, prog=prog, how=how, kind=kind, **kw))

        # 一、地图上的战斗（遇敌、事件）：同一个敌群在同一层只列一次，入口合并
        guard = {t: f for f, t in GUARD.items()}
        for troop, paths in sorted(self.troop_paths.items()):
            by = defaultdict(list)
            for p in paths:
                g = re.match(r'M(\d+)/(遇敌|E(\d+))', p)
                if g:
                    by[int(g[1])].append(g[2])
            grp = defaultdict(list)
            for m, evs in by.items():
                scale = self.map_floor(m)
                fl = scale or self.door.get(m) or self.entry.get(m, 0)
                # 没层号的图各写各的层：同一个敌群在写着不同层的图里要分开算（主席这类按敌群写死的不用分）
                own = 0 if str(troop) in self.floor_by['troops'] else self.floor_by['maps'].get(str(m), {}).get('floor', 0)
                grp[(scale, fl, own)].append((m, sorted(set(evs))))
            used = set()
            for (scale, fl, own), ms in sorted(grp.items()):
                enc = any('遇敌' in evs for _, evs in ms)
                name = self.map_name(ms[0][0])
                abyss = all('深渊' in self.map_name(m) for m, _ in ms)
                kind = '守层者' if troop in guard and guard[troop] == fl else '深渊' if abyss else '随机遇敌' if enc else '事件战'
                if ms[0][0] == HALL:
                    kind = '大厅'
                if '木桩' in self.names(troop):
                    kind = '木桩'  # 练手靶子，不算怪：清单里照列，不判异常、不出目标值
                where = '；'.join('%s（%s）' % (self.map_name(m), '随机遇敌' if evs == ['遇敌'] else '碰事件' if '遇敌' not in evs else '随机遇敌、碰事件') for m, evs in ms[:3]) + (' 等 %d 张图' % len(ms) if len(ms) > 3 else '')
                key = 'T%d@%d' % (troop, scale if scale else -fl)
                key = key + '/M%d' % ms[0][0] if key in used else key
                used.add(key)
                add(key, troop, ms[0][0], fl, max(1, fl) + (1 if not scale else 0), where, kind,
                    guard=kind == '守层者', scaled=scale > 0, paths=len(paths))
        # 29 层守层者在「住轮天外」，地图名没有层号，上面已按大厅的门归到 29 层
        # 二、角色突破战
        for troop, who, lv, ce in BREAK:
            f = level_floor(lv)
            add('B%d@%d' % (troop, lv), troop, HALL, f, f + 1, '%s %d 级撕开基因锁／突破时开战（在大厅用）' % (who, lv), '角色突破', guard=False, scaled=False, tier={'*': 'boss'}, level=lv)
        # 小明那几场在楼层地图里点开，会跟着那张图的层缩：拿 1 层林地和本等级附近的层各记一遍
        for troop, lv, at in ((823, 45, (32, '十五层黑暗废墟')), (824, 60, (118, '23 层娑罗天')), (825, 80, (146, '30 层弥罗宫'))):
            for mp, nm in ((5, '一层林地'), at):
                f = level_floor(lv)
                add('B%d@%d/M%d' % (troop, lv, mp), troop, mp, f, f + 1, '小明 %d 级撕开基因锁（在%s里点）' % (lv, nm), '角色突破', guard=False, scaled=True, tier={'*': 'boss'}, level=lv, variant=True)
        # 三、代码入口的特殊战
        add('T469@34', 469, 158, 34, 34, '34 层太清天，大厅的门直接送到', '守层者', guard=True, scaled=True, tier={'0': 'guardian'}, special={'kind': 'hongjun'})
        for line, nm in (('war', '战争'), ('famine', '饥荒'), ('plague', '瘟疫'), ('death', '死亡')):
            for mode, f, w in (('survival', 6, '%s线剧情最后一节「天外裂」生存战（撑回合，输赢都往下走）'), ('shadow', 35, '35 层玉清天，%s线的影子'), ('body', 36, '36 层天外天，%s线骑士本体')):
                add('K%s-%s@%d' % (line, mode, f), 30, 158, f, f, w % nm, '天启骑士', guard=False, scaled=False, tier={'*': 'horseman'}, special={'kind': 'horsemen', 'line': line, 'mode': mode})
            d = load(TQ / ('%s_line.json' % line))['presets']
            for k, v in d.items():
                if not isinstance(v, dict) or 'troop' not in v:
                    continue
                home = {30: 13, 35: 13, 11: 6, 430: 126, 247: 61, 248: 61, 291: 82, 294: 84}.get(int(v['troop']))
                f = int(v.get('floor', 0)) or self.map_floor(home) or self.entry.get(home, 1)
                mp = home or next(int(re.match(r'M(\d+)', p)[1]) for p in self.troop_paths[int(v['troop'])] if p.startswith('M'))
                add('P%s-%s' % (line, k), int(v['troop']), mp, f, f, '%s线剧情战（%s）' % (nm, k), '剧情异化', guard=int(v['troop']) in guard, scaled=True, special={'kind': 'preset', 'line': line, 'key': k})
        q = load(TQ / 'qiyin_altar.json')['seals']
        for s, v in q.items():
            if not isinstance(v, dict):
                continue
            for i, t in enumerate(v['troops']):
                boss = i == len(v['troops']) - 1
                n = len(self.troops[int(t)]['members'])
                bi = next((k for k, m in enumerate(self.troops[int(t)]['members']) if int(m['enemyId']) == int(v['boss']['enemy'])), 0) if boss else -1
                add('Q%s-%d' % (s, i + 1), int(t), int(v['map']), self.floor_by['seals'][s], 37, '七印祭坛·%s 第 %d 场%s' % (v['seal'], i + 1, '（首领）' if boss else ''), '七印', guard=False, scaled=False,
                    tier={str(k): 'outer' if k == bi else 'elite' for k in range(n)}, special={'kind': 'qiyin', 'seal': s, 'boss': boss})
        add('D221', 221, 54, 36, 37, '里副本首领打赢后出的龙隙', '七首之龙', guard=False, scaled=False, tier={'*': 'outer'}, special={'kind': 'dragon'})
        for t, lv, nm in ((1, 25, '怀玉'), (2, 55, '新宿')):
            f = level_floor(lv)
            add('G%d' % t, 30, HALL, f, f + 1, '五条悟 %d 级进阶试炼「%s」' % (lv, nm), '五条悟试炼', guard=False, scaled=False, tier={'*': 'horseman'}, level=lv, special={'kind': 'gojo', 'tier': t})
        add('C1999', 1999, HALL, level_floor(35), level_floor(35) + 1, '小猫 35 级专属试炼（一个人打）', '小猫试炼', guard=False, scaled=False, tier={'*': 'boss'}, level=35, special={'kind': 'cat'})
        for f in (30, 31, 32, 33):  # 大厅不写层号，但守层者认敌群号，数应当和本层一样：各记一遍好核对
            add('T%d@%d/M%d' % (GUARD[f], f, HALL), GUARD[f], HALL, f, f + 1, '大厅牢妲「挑战%d层守层者」' % f, '守层者', guard=True, scaled=True, variant=True)
        for f in range(1, 34):
            add('X%d' % f, 901, HALL, f, f + 1, '闭关打心魔（修行进度 %d 层）' % f, '心魔', guard=False, scaled=False, tier={'*': 'guardian'}, special={'kind': 'xinmo', 'target': 1})
        for t in (903, 904, 905, 906, 907, 908, 909, 2005, 2006, 2007, 2008, 2009):
            for f in (10, 20, 30):
                add('S%d@%d' % (t, f), t, HALL, f, f + 1, '神兵试炼（修行进度 %d 层时打）' % f, '神兵试炼', guard=False, scaled=False, tier={'*': 'boss'}, special={'kind': 'shenbing'})
        return out

    # ---- 漏项自检 ----
    def check(self):
        ce = load(DB / 'CommonEvents.json')

        def fights(lst, seen=()):
            for c in lst:
                p = c['parameters']
                if c['code'] == 301 and p[0] == 0:
                    yield int(p[1])
                elif c['code'] == 117 and int(p[0]) not in seen and int(p[0]) < len(ce) and ce[int(p[0])]:
                    yield from fights(ce[int(p[0])]['list'], (*seen, int(p[0])))
        have = {j['troop'] for j in self.jobs()}
        found = defaultdict(set)
        for m in self.map_paths:
            for ev in load(X / ('generated/maps/Map%03d.json' % m))['events']:
                for pg in (ev or {}).get('pages', []):
                    for t in fights(pg['list']):
                        found[t].add('M%d/E%d' % (m, ev['id']))
        for kind, f in (('技能', 'Skills'), ('物品', 'Items')):
            for r in load(DB / (f + '.json')):
                for ef in (r or {}).get('effects', []):
                    if ef['code'] == 44:
                        for t in fights(ce[int(ef['dataId'])]['list'], (int(ef['dataId']),)):
                            found[t].add('%s %d' % (kind, r['id']))
        lost = {t: sorted(w) for t, w in found.items() if t not in have}
        bad = {t: w for t, w in lost.items() if t not in OUT_OF}
        print('可达地图、技能、物品里能走到的开战指令涉及 %d 个敌群；不在清单的 %d 个，都写了原因的 %d 个，没写原因的 %d 个' % (len(found), len(lost), len(lost) - len(bad), len(bad)))
        for t, w in sorted(bad.items()):
            print('  漏', t, self.names(t)[:24], w[:4])
        return not bad


if __name__ == '__main__':
    e = Entry()
    if '--check' in sys.argv:
        sys.exit(0 if e.check() else 1)
    js = e.jobs()
    from collections import Counter
    print(len(js), Counter(j['kind'] for j in js))
    for m in (69, 75, 114, 139, 140, 179, 186, 189, 149, 196, 198, 67, 138, 213, 109, 106):
        print(m, e.map_name(m), 'map_floor', e.map_floor(m), 'entry', e.entry.get(m))
    print('没有地图入口的敌群', [t for t, p in e.troop_paths.items() if not any(q.startswith('M') for q in p)][:60])
    print('没定出层的', [(j['key'], j['how']) for j in js if j['floor'] < 1][:20])
