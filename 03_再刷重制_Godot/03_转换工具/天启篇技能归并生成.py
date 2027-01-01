#!/usr/bin/env python3
"""技能等级重做 S1（T869）：生成「招式归并表」和「招式分类表」。能重跑；人工只改 天启篇技能归并_例外.json。

用法：python3 03_转换工具/天启篇技能归并生成.py [--check]
  不带参数：重写下面两份产物；--check：只比对，产物过期或表有错时退出码 1。
产物：
  01_Godot工程/modes/xiyou/tianqi_data/skill_groups.json   运行时读（XTianqiSkillLevel）
  04_验证/T869_技能归并/分类表.md                         给人看：每招归哪类、名字不同的进阶、拿不准的
读：skill_rework.json（叠完 tune）、generated/db、generated/maps（事件里的「忘旧招、学新招」）、本目录的例外表。

归并规则（一个角色内，从上往下）：
  1. 普攻类和 <Replace Attack> 指到的招全归「普通攻击」（根是技能 1）；甚尔、宿傩除外（例外表「普攻不归并」）。
  2. 名字相同的归一招（去掉 II、·弱化、·再释放、复制版、（…）这类后缀）；「X*甲」和单独的「X」也归一招。
  3. 进阶表和事件里一换一的（忘一招学一招，或两边同类各一招）归一招；名字不同的另列清单。
  4. 追加、变招：归到放出它的那招（follow／variants）；一条追加被几招共用时不并，记 parents，读几招里最高的。
追加招标 sub：学在身上才共用等级，没学的照旧 0 级（稿 2.3）；变招会付费计次，算本招自己。

分类（1223a 按小A 复核改）：治疗只看类别里写没写「治疗」（heal 字段常用来把原版公式清零，不能当依据）；功能招带伤害公式的按常规算；
常规的子类先看生效的对象范围（改写表 scope 盖过原版 Skills.json），再看卡面，书名号里的招名不算。
两条觉醒路互斥的招（例外表「分路」）照样共用一个等级，但类别按每个号自己的算，读类别要走 XTianqiSkillLevel.type_of。
"""
import json
import re
import sys
from collections import Counter, OrderedDict, defaultdict
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
XY = ROOT / '01_Godot工程' / 'modes' / 'xiyou'
DB = XY / 'generated' / 'db'
REWORK = XY / 'tianqi_data' / 'skill_rework.json'
EXCEPT = HERE / '天启篇技能归并_例外.json'
OUT = XY / 'tianqi_data' / 'skill_groups.json'
TABLE = ROOT / '04_验证' / 'T869_技能归并' / '分类表.md'
ATTACK = 1
# 同 XTianqiSkills.data() 的叠加顺序
TUNES = ['D189', 'D200', 'D198', 'D208', 'D209', 'D287', 'T644', 'T643', 'T645', 'T783', 'T771', 'T838A', 'T838B', 'T863', 'T874', 'T865', 'T870', 'T870F', 'T871', 'T899', 'T935']
PASSIVE = {'被动', '光环', '心法', '血脉', '领袖', '领袖说明', '进阶', None}
SUKUNA = XY / 'core' / 'sukuna.gd'
RAVEN_NO_LEVEL = range(10127, 10140)  # 同 XSkillMastery.note_max：渡鸦这一段运行时上限写死 0
SUB_PREFIX = ('追加', '追击', '派生', '支援', '合击')  # 被放出来、不付费的（终式是主动绝招，不是追加）
TYPES = ['普攻', '爆发', '大招', '常规·全体', '常规·多段或随机', '常规·单体', '治疗', '复活', '功能']


def load(path):
    return json.loads(Path(path).read_text(encoding='utf-8'))


def merge(base, patch):
    out = dict(base)
    for k, v in patch.items():
        if k.startswith('_'):
            continue
        out[k] = merge(out[k], v) if isinstance(v, dict) and isinstance(out.get(k), dict) else v
    return out


def rework_skills():
    d = load(REWORK)
    sk = d['skills']
    for t in TUNES:
        for k, v in d.get('tune', {}).get(t, {}).get('skills', {}).items():
            if not k.startswith('_'):
                sk[k] = merge(sk.get(k) or {}, v)
    return {int(k): v for k, v in sk.items() if k.isdigit() and isinstance(v, dict)}


def base_name(n):
    n = re.sub(r'\s*复制版$', '', n)
    n = re.sub(r'(·再[释施]放|再[释施]放|·强化|·弱化|·削弱|·反噬|·第[一二三四五]箭|\*第[一二三四五]式)$', '', n)
    n = re.sub(r'(（[^）]*）|\[[^\]]*\]|\([^)]*\))$', '', n)
    return re.sub(r'(?<=[^A-Za-z])(I{1,3}|IV|V|MAX|2\.0)$', '', n) or n


def is_sub(kind):
    return str(kind).startswith(SUB_PREFIX)


class Union:
    def __init__(self):
        self.p = {}

    def find(self, x):
        self.p.setdefault(x, x)
        while self.p[x] != x:
            x = self.p[x]
        return x

    def join(self, a, b):
        a, b = self.find(a), self.find(b)
        if a != b:
            self.p[max(a, b)] = min(a, b)


def js_list(v):
    v = re.sub(r',\s*\]', ']', str(v or '').strip())
    if not v:
        return []
    d = json.loads('[' + v + ']')
    return d[-1] if isinstance(d[-1], list) else []


def replacements(sk):
    """[(出处, 角色, 忘的主动招, 学的主动招)]：进阶表、地图事件、公共事件里挨在一起的忘和学"""
    act = lambda i: i in sk and sk[i].get('kind') not in PASSIVE
    out = []
    params = load(DB / 'Plugins.json')['Star_ActorAdvanced']
    params = params.get('parameters', params)
    for i in range(1, 1001):
        raw = str(params.get('Advanced %d' % i, '')).strip()
        if raw:
            d = json.loads(raw)
            out.append(('进阶表 %d' % i, int(d['AdvancedActId']), [int(x) for x in js_list(d.get('AdvancedForId')) if act(int(x))],
                        [int(x) for x in js_list(d.get('AdvancedSkiId')) if act(int(x))]))

    def scan(cmds, where):
        run = []
        for c in cmds + [{'code': -1}]:
            if c['code'] == 318 and c['parameters'][0] == 0:
                run.append(c['parameters'])
            elif c['code'] in (0, -1, 101, 102, 108, 111, 121, 122, 355, 401, 402, 411, 412):
                for a in dict.fromkeys(p[1] for p in run):
                    mine = [p for p in run if p[1] == a]
                    out.append((where, a, [p[3] for p in mine if p[2] == 1 and act(p[3])], [p[3] for p in mine if p[2] == 0 and act(p[3])]))
                if c['code'] in (0, -1, 111, 411, 412):
                    run = []

    for f in sorted((XY / 'generated' / 'maps').glob('Map*.json')):
        m = load(f)
        for e in m.get('events', []) if isinstance(m, dict) else []:
            for pg in (e or {}).get('pages', []):
                scan(pg['list'], '%s 事件 %d' % (f.stem, e['id']))
    for c in load(DB / 'CommonEvents.json'):
        if c:
            scan(c['list'], '公共事件 %d' % c['id'])
    seen, uniq = set(), []
    for r in out:
        key = (r[1], tuple(r[2]), tuple(r[3]))
        if r[2] and r[3] and key not in seen:
            seen.add(key)
            uniq.append(r)
    return uniq


def replace_attack_ids():
    ids = set()
    for n in ('Weapons', 'Armors', 'States', 'Skills', 'Actors', 'Classes'):
        for r in load(DB / (n + '.json')):
            for m in re.finditer(r'(?i)<(?:ATTACK REPLACE|REPLACE ATTACK):\s*\D*(\d+)', (r or {}).get('note', '') or ''):
                ids.add(int(m[1]))
    return ids


def forced_only(sk_learn):
    """只会被备注脚本强制放出来、谁也学不到的招（爱莉「万古青天一株莲」：倒下时由状态 1301 放）。

    玩家点不到它，技能等级词条掷中等于白给，抽池要跳过。学法只看职业、特性和改写表的 learn：
    被强制放、又靠别的路子（进阶、事件）学到的招会被误认，所以认出来的要和例外表「只强制放出」对上才放行。"""
    hit = set()
    for n in ('Weapons', 'Armors', 'States', 'Skills', 'Actors', 'Classes'):
        for r in load(DB / (n + '.json')):
            sk_learn |= {t['dataId'] for t in (r or {}).get('traits') or [] if t['code'] == 43}
            for m in re.finditer(r'queueForceAction\(\s*\w+\s*,\s*(\d+)', (r or {}).get('note', '') or ''):
                hit.add(int(m[1]))
    learn = {l['skillId'] for c in load(DB / 'Classes.json') if c for l in c['learnings']} | sk_learn
    return hit - learn


def casts(row):
    """这一行会放出来的 [(技能号, 是不是变招)]"""
    out = []

    def walk(v, variant):
        if isinstance(v, dict):
            if 'cast' in v:
                out.append((int(v['cast']), variant))
                out.extend((int(c), variant) for c in v.get('chain') or [])  # 同一次追加接着放的（非天三尊封神剑）
            for x in v.values():
                walk(x, variant)
        elif isinstance(v, list):
            for x in v:
                walk(x, variant)
    walk(row.get('follow'), False)
    walk(row.get('prep'), False)  # 准备招：不算本招的一次使用
    walk(row.get('variants'), True)
    return out


def borrowed():
    """宿傩：等级读别招的招 {招: 来源招}，照 XSukuna.MASTERY_SOURCE"""
    m = re.search(r'const MASTERY_SOURCE := \{([^}]*)\}', SUKUNA.read_text(encoding='utf-8'))
    return {int(x): int(y) for x, y in re.findall(r'(\d+): (\d+)', m[1])}


def type_of(row):
    k = str(row.get('kind'))
    desc = re.sub(r'「[^」]*」|『[^』]*』', '', ' '.join(map(str, row.get('desc') or [])))
    scope = row.get('scope', row.get('db_scope'))
    if k == '普攻':
        return '普攻'
    if k.startswith('复活'):
        return '复活'
    if '治疗' in k:
        return '治疗'
    if k.startswith('爆发'):
        return '爆发'
    if k.startswith('大招') or k.startswith('终式') or ((row.get('cooldown') or 0) >= 99 and row.get('damage')):
        return '大招'
    if k.startswith('常规') or (k in ('招牌', '变招', '功能') or is_sub(k)) and row.get('damage'):
        if '全体' in k or (not k.startswith('常规') and re.search('全体|每个敌人', desc)):
            return '常规·全体'
        if '随机' in k or scope in (3, 4, 5, 6) or re.search(r'随机|每段|[二三四五六七八九十两\d]\s*段|连击', desc):
            return '常规·多段或随机'
        return '常规·单体'
    return '功能'


def build():
    sk = rework_skills()
    ex = load(EXCEPT)
    db = {s['id']: s for s in load(DB / 'Skills.json') if s}
    actors = {a['id']: a['name'] for a in load(DB / 'Actors.json') if a}
    actors.update({int(k): v for k, v in ex.get('角色名', {}).items()})
    apart = set(ex['普攻不归并'])
    for k, v in ex.get('补招', {}).items():
        sk[int(k)] = v
    for i, r in sk.items():
        r['db_scope'] = db.get(i, {}).get('scope')
    maxed0 = {i for i, s in db.items() if re.search(r'(?i)<MAX MASTERY LEVEL: 0>', s.get('note') or '')} | set(RAVEN_NO_LEVEL)
    source = borrowed()
    forks = set(ex['分路'])
    forced = forced_only({int(i) for v in load(REWORK).get('learn', {}).values() for _lv, i in v})
    for i, kind in ex.get('改类', {}).items():
        sk[int(i)] = dict(sk[int(i)], kind=kind)
    err = []
    by_actor = defaultdict(list)
    zero = []
    for i, r in sorted(sk.items()):
        if r.get('actor') is None or r.get('kind') in PASSIVE or r.get('actor_only') or r['actor'] in ex['停用先不收']:
            continue
        if i in maxed0:
            zero.append(i)
            continue
        by_actor[int(r['actor'])].append(i)
    split = {tuple(sorted(p)) for p in ex['不归并']}
    ra = replace_attack_ids()
    owned = {i for v in by_actor.values() for i in v}
    # 全员可用的普攻替换号；本人主动招里又被装备指成普攻的不进（列清单）
    shared_attack = sorted({i for i, r in sk.items() if r.get('kind') == '普攻' and r.get('actor') is None}
                           | {i for i in ra if i not in owned and i in db and i not in maxed0} | {ATTACK})
    dual = sorted(i for i in ra if i in owned and sk[i]['kind'] != '普攻')
    reps = defaultdict(list)
    for w, a, f, l in replacements(sk):
        reps[a].append((w, f, l))
    out, renamed, loose, toggles, multi = OrderedDict(), [], [], [], []
    for a in sorted(by_actor):
        ids = by_actor[a]
        attack = [i for i in ids if sk[i]['kind'] == '普攻'] if a not in apart else []
        rest = [i for i in ids if i not in attack]
        u = Union()
        for i in rest:
            u.find(i)

        def join(x, y):
            if tuple(sorted((x, y))) not in split:
                u.join(x, y)
        main = [i for i in rest if not is_sub(sk[i]['kind'])]
        subs = [i for i in rest if is_sub(sk[i]['kind'])]
        for pool in (main, main + subs):  # 先并本招，再把同名追加挂上去
            first = {}
            for i in pool:
                n = base_name(sk[i]['name'])
                first.setdefault(n, i)
                if first[n] != i:
                    join(first[n], i)
        names = {base_name(sk[i]['name']): i for i in reversed(main)}
        for i in main:
            n = base_name(sk[i]['name'])
            parts = n.split('*')
            for cand in {'*'.join(parts[:k]) for k in range(1, len(parts))} | {'*'.join(parts[k:]) for k in range(1, len(parts))}:
                if cand in names:
                    join(names[cand], i)
        for w, f, l in reps[a]:
            f, l = [i for i in f if i in main], [i for i in l if i in main]
            nf, nl = [i for i in f if i not in l], [i for i in l if i not in f]
            pairs = [(nf[0], nl[0])] if len(nf) == 1 and len(nl) == 1 else []
            if not pairs:
                cf, cl = Counter(sk[i]['kind'] for i in nf), Counter(sk[i]['kind'] for i in nl)
                pairs = [(x, y) for x in nf for y in nl if sk[x]['kind'] == sk[y]['kind'] and cf[sk[x]['kind']] == 1 and cl[sk[y]['kind']] == 1]
            for x, y in pairs:
                if tuple(sorted((x, y))) in split:
                    if (a, x, y) not in [t[:3] for t in toggles]:
                        toggles.append((a, x, y, w))
                    continue
                if u.find(x) != u.find(y):
                    renamed.append((a, x, y, w))
                join(x, y)
        for grp in ex['归并']:
            if grp['actor'] == a:
                for y in grp['ids'][1:]:
                    if grp['ids'][0] not in rest or y not in rest:
                        err.append('例外「归并」里的号不在角色 %d 的主动招里：%s' % (a, grp['ids']))
                        break
                    if u.find(grp['ids'][0]) != u.find(y) and base_name(sk[y]['name']) != base_name(sk[grp['ids'][0]]['name']) \
                            and not is_sub(sk[y]['kind']) and not is_sub(sk[grp['ids'][0]]['kind']):
                        renamed.append((a, grp['ids'][0], y, '例外表：' + grp['why']))
                    u.join(grp['ids'][0], y)
        # 追加、变招挂到放出它的招
        parents = defaultdict(set)
        for i in ids:
            for c, _v in casts(sk[i]):
                if c in rest and c != i:
                    parents[c].add(ATTACK if i in attack else i)
        variants = {c for i in ids for c, v in casts(sk[i]) if v and c in rest} | {i for i in rest if sk[i]['kind'] == '变招'}
        shared = {}
        main_roots = {u.find(i) for i in main if i not in variants}
        for c in sorted(set(subs) | variants):
            if u.find(c) in main_roots:
                continue
            mates = [m for m in rest if u.find(m) == u.find(c)]
            ps = {ATTACK if p == ATTACK else u.find(p) for m in mates for p in parents[m]} - {u.find(c)}
            hop = 0
            while hop < 3 and ps and any(p != ATTACK and p not in main_roots for p in ps):  # 追加接追加：找到最外面的本招
                ps = {q for p in ps for q in ([p] if p == ATTACK or p in main_roots else
                                              [ATTACK if x == ATTACK else u.find(x) for m in rest if u.find(m) == p for x in parents[m]])}
                hop += 1
            ps = {p for p in ps if p == ATTACK or p in main_roots}
            if len(ps) == 1 and ATTACK not in ps:
                u.join(c, next(iter(ps)))
            elif ps:
                shared[c] = sorted(ps)
            else:
                loose.append((a, c))
        groups = defaultdict(list)
        for i in rest:
            groups[u.find(i)].append(i)
        rows = []
        for r in sorted(groups):
            g = sorted(groups[r])
            sub = [i for i in g if is_sub(sk[i]['kind'])]
            core = [i for i in g if i not in sub and i not in variants] or [i for i in g if i not in sub] or g
            root = min(core)
            row = OrderedDict(root=root, name=base_name(sk[root]['name']), type=type_of(sk[root if root in forks else max(core)]), ids=g)
            row['type'] = ex['改型'].get(str(root), row['type'])
            mixed = {str(i): type_of(sk[i]) for i in core if type_of(sk[i]) != row['type']}
            if str(root) in ex['改型']:
                mixed = {str(i): ex['按号改型'][str(i)] for i in core if str(i) in ex['按号改型']}
            if mixed:
                row['types'] = mixed
            if root in forks:
                row['fork'] = True
            if root in source:
                row['source'] = source[root]
            if all(i in forced for i in g):
                row['forced'] = True
            if sub:
                row['sub'] = sub
            ps = sorted({p for i in g for p in shared.get(i, [])})
            if ps:
                row['parents'] = ps
                multi.append((a, root, ps))
            if core == g and all(i in sub for i in g) or not [i for i in g if i not in sub and i not in variants]:
                row['only_sub'] = True
            rows.append(row)
        remap = {i: row['root'] for row in rows for i in row['ids']}
        for row in rows:
            if 'parents' in row:
                row['parents'] = sorted({p if p == ATTACK else remap[p] for p in row['parents']})
        out[str(a)] = OrderedDict(name=actors.get(a, ''), attack=attack, groups=rows)
        seen = [i for row in rows for i in row['ids']] + attack
        if sorted(seen) != sorted(ids):
            err.append('角色 %d 有招没归属或重复' % a)
    marked = sorted(i for i in forced if i in owned)
    if marked != sorted(ex['只强制放出']):
        err.append('只会被强制放出的招和例外表「只强制放出」对不上：认出 %s，表里 %s' % (marked, ex['只强制放出']))
    data = OrderedDict([
        ('_说明', '03_转换工具/天启篇技能归并生成.py 生成，别手改；要改例外改 天启篇技能归并_例外.json 再重跑。ids＝归一招的全部技能号；sub＝追加招（学在身上才共用等级）；parents＝几招共用的追加，读这些招里最高的等级；only_sub＝没有本招的追加，不算一招；types＝和 type 不同类的那几个号；fork＝两条觉醒路互斥，type 只是觉醒前的，类别按号读；source＝等级从来源招读，不单独掷词条；forced＝学不到、只会被强制放出，不掷词条；uses_by_level＝[从升到第几级起, 每级用几次]；start_below＝新人、新招起步比当前上限低几级'),
        ('cap_by_floor', ex['上限表']), ('uses_by_level', ex['次数表']), ('start_below', ex['起步低几级']), ('attack_shared', shared_attack), ('attack_apart', sorted(apart)), ('actors', out)])
    info = dict(sk=sk, renamed=renamed, loose=loose, toggles=toggles, multi=multi, dual=dual, zero=zero, actors=actors, ex=ex)
    return data, info, err


def dump(data):
    """一招一行，好看差异"""
    j = lambda v: json.dumps(v, ensure_ascii=False)
    lines = ['{'] + ['  %s: %s,' % (j(k), j(v)) for k, v in data.items() if k != 'actors'] + ['  "actors": {']
    n = len(data['actors'])
    for x, (a, v) in enumerate(data['actors'].items()):
        lines.append('    %s: {"name": %s, "attack": %s, "groups": [' % (j(a), j(v['name']), j(v['attack'])))
        lines += ['      ' + j(g) + (',' if i + 1 < len(v['groups']) else '') for i, g in enumerate(v['groups'])]
        lines.append('    ]}' + (',' if x + 1 < n else ''))
    return '\n'.join(lines + ['  }', '}', ''])


def table(data, info):
    sk, names = info['sk'], info['actors']
    nm = lambda i: '普通攻击' if i == ATTACK else '%s（%d，%s）' % (sk[i]['name'], i, sk[i]['kind'])
    real = [(a, v, g) for a, v in data['actors'].items() for g in v['groups'] if not g.get('only_sub') and 'source' not in g]
    cnt = Counter(g['type'] for _, _, g in real)
    L = ['# T869 招式归并与分类表', '', '`03_转换工具/天启篇技能归并生成.py` 生成，别手改；改例外表再重跑。', '',
         '- 角色 %d 人，%d 招（不含归进「普通攻击」的；甚尔三把咒具的普攻各算一招），平均每人 %.1f 招；一招有几个技能号的 %d 招。' % (
             len({a for a, _, _ in real}), len(real), len(real) / len({a for a, _, _ in real}),
             sum(1 for _, _, g in real if len([i for i in g['ids'] if i not in g.get('sub', [])]) > 1)),
         '- 技能号：主动招 %d 个都有归属；另有上限为 0 不涨级的 %d 个不进表。' % (
             sum(len(g['ids']) for v in data['actors'].values() for g in v['groups']) + sum(len(v['attack']) for v in data['actors'].values()), len(info['zero'])),
         '- 等级从来源招读的（宿傩，不算一招、不单独掷词条）：' + '、'.join('%s→%s' % (nm(g['root']), nm(g['source'])) for v in data['actors'].values() for g in v['groups'] if 'source' in g) + '。',
         '- 各类招数：' + '，'.join('%s %d' % (t, cnt[t]) for t in TYPES if cnt[t]) + '。', '',
         '## 一、名字不同的进阶（请小A 过）', '', '| 角色 | 旧招 | 新招 | 出处 |', '|---|---|---|---|']
    L += ['| %s | %s | %s | %s |' % (names.get(a, a), nm(x), nm(y), w) for a, x, y, w in info['renamed']]
    L += ['', '## 二、换来换去、判为两招的', '', '| 角色 | 一招 | 另一招 | 出处 |', '|---|---|---|---|']
    L += ['| %s | %s | %s | %s |' % (names.get(a, a), nm(x), nm(y), w) for a, x, y, w in info['toggles']]
    L += ['', '## 三、几招共用的追加（读几招里最高的等级）', '', '| 角色 | 追加 | 本招 |', '|---|---|---|']
    for a, r, ps in info['multi']:
        row = next(g for g in data['actors'][str(a)]['groups'] if r == g['root'])
        L.append('| %s | %s | %s |' % (names.get(a, a), nm(r), '、'.join(nm(p) for p in row['parents'])))
    L += ['', '## 四、找不到本招的追加（各算各的，不算一招）', '', '| 角色 | 追加 |', '|---|---|']
    L += ['| %s | %s |' % (names.get(a, a), nm(c)) for a, c in info['loose']]
    L += ['', '## 五、又是主动招、又被装备或状态换成普攻的（按主动招算）', '', '、'.join(nm(i) for i in info['dual']) or '无', '',
          '## 六、一招里几个号类型不同的（按最后一阶归类；芙空两条觉醒路互斥，按觉醒前归类、用的时候按号读）', '', '| 角色 | 招 | 归类 | 不同的号 |', '|---|---|---|---|']
    L += ['| %s | %s | %s | %s |' % (v['name'], g['name'], g['type'], '、'.join('%s %s' % (nm(int(i)), t) for i, t in g['types'].items())) for a, v, g in real if 'types' in g]
    L += ['', '## 七、名字相近但没归在一起的（没找到换招的记录，请小A 看有没有漏）', '', '| 角色 | 一招 | 另一招 |', '|---|---|---|']
    for a, v in data['actors'].items():
        gs = [g for g in v['groups'] if not g.get('only_sub')]
        grams = [{g['name'][i:i + 3] for i in range(len(g['name']) - 2)} for g in gs]
        common = Counter(t for t3 in grams for t in t3)  # 一个人三招以上都有的字样是命名习惯（日之呼吸、武魂技……），不算相近
        L += ['| %s | %s | %s |' % (v['name'], nm(x['root']), nm(y['root'])) for k, x in enumerate(gs) for m, y in enumerate(gs) if m > k
              and any(common[t] == 2 for t in grams[k] & grams[m])]
    L += ['', '## 八、全表', '', '| 角色 | 招 | 归类 | 表里的类别 | 技能号 | 追加 |', '|---|---|---|---|---|---|']
    for a, v, g in real:
        sub = g.get('sub', [])
        L.append('| %s %s | %s | %s | %s | %s | %s |' % (a, v['name'], g['name'], g['type'],
                 '、'.join(dict.fromkeys(str(sk[i]['kind']) for i in g['ids'] if i not in sub)),
                 '、'.join(str(i) for i in g['ids'] if i not in sub), '、'.join(map(str, sub)) or '—'))
    return '\n'.join(L) + '\n'


def main():
    data, info, err = build()
    texts = {OUT: dump(data), TABLE: table(data, info)}
    for e in err:
        print('错：' + e)
    if '--check' in sys.argv:
        stale = [p.name for p, t in texts.items() if not p.exists() or p.read_text(encoding='utf-8') != t]
        for n in stale:
            print('过期，要重跑：' + n)
        return 1 if err or stale else 0
    for p, t in texts.items():
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(t, encoding='utf-8')
    print('\n'.join(texts[TABLE].split('\n')[4:7]))
    return 1 if err else 0


if __name__ == '__main__':
    sys.exit(main())
