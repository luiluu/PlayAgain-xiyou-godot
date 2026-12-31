#!/usr/bin/env python3
"""T984 全员重量统一入口：A 峰值、B 首领实战、C 队伍与专属、D 装备特效，每组走云端或本机跑一小份。

  重量台子.py plan [--out-json 清单]            六条云端命令、作业数、时限，和给 重量汇总.py --plan 用的核对清单
  重量台子.py plan --smoke                     走通用的小份：六条命令各挑最短的几条、1 个种子
  重量台子.py names                            让 A 组台子重新导出全员名单和档位（角色开放、档位改了才要跑，占 1 个 Godot 槽）
  重量台子.py A --cloud --name <名> --sub roster --seeds 1-10
  重量台子.py B --local --seeds 1 --suite rep --actors 168 --floors 28

拆片和单条时限按 COST 里的本机实测秒数自动算。云端返回 124＝还没跑完，用 云端量数.py wait <名> 接着收；返回 1＝有作业没出结果，用 rerun <名> 补。
"""
import argparse
import ast
import json
import math
import os
import re
import signal
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
PROJECT = ROOT / '03_再刷重制_Godot/01_Godot工程'
GODOT = HERE / 'godot'
SLOT = HERE / '占槽.py'
CLOUD = HERE / '云端量数.py'
OUT_ROOT = ROOT / '04_验证/本地结果/t984'

SCENES = {
    'A': 'tests/virtual_player/t984_group_a_probe.tscn',
    'B': 'tests/virtual_player/t984_group_b_boss.tscn',
    'C': 'tests/virtual_player/t984_group_c_team.tscn',
    'D': 'tests/virtual_player/t984_group_d_gear.tscn',
    'AUDIT': 'tests/virtual_player/t984_auto_cast_audit.tscn',
}

VP = PROJECT / 'tests/virtual_player'
ROSTER = VP / 't984_roster.json'  # A 组台子导出的 {角色号: 档位}，全员名单只有这一个来源
A_SUBS = ['tanjiro', 'fukong', 'nanoha2x2', 't898', 'realm5777']
B_EXTRA = ['t945', 'shield', 'nanoha2x2']
C_SUITES = ['ally', 'b3b', 'abyss6', 'aoe3']
D_SUITES = ['abyss28', 't928', 't941', 't943', 't946', 't960', 't962', 'special']

# 本机墙钟秒数（2026-12-30，种子 1；含启动，当时机器上还有别的车道在跑，偏保守）。roster、rep 是每个人的，其余是整个子集一条。
# 拆片和时限都从这里算：单条本机不超过 JOB_LIMIT，时限留本机的 TIMEOUT_X 倍。改了台子的回合数、人数要重量一次。
COST = {
    ('A', 'roster'): 65, ('A', 'tanjiro'): 217, ('A', 'fukong'): 136, ('A', 'nanoha2x2'): 347, ('A', 't898'): 196, ('A', 'realm5777'): 159,
    ('B', 'rep'): 214, ('B', 'grad'): 214, ('B', 't945'): 880, ('B', 'shield'): 957, ('B', 'nanoha2x2'): 859, ('B', 'rune'): 116,
    ('C', 'ally'): 172, ('C', 'b3b'): 696, ('C', 'abyss6'): 201, ('C', 'aoe3'): 278,
    ('D', 'abyss28'): 272, ('D', 't928'): 191, ('D', 't941'): 107, ('D', 't943'): 150, ('D', 't946'): 75, ('D', 't960'): 128, ('D', 't962'): 142, ('D', 'special'): 302,
}
JOB_LIMIT = 1000
TIMEOUT_X = 4
TIMEOUT_MIN = 1200
TIMEOUT_MAX = 20000  # 云端单片最长 350 分钟

# 「一趟量完」九条：每条一个云端量数名。首领实战（B 组）给 12 个种子：单种子能差一半，至少要 10 个；战线按种子轮，12 个正好四条线各 3 个。A 组量的是单招峰值、D 组是定靶循环，不受整场胜负拖累，种子少些够用。C 组 20 个种子：虎姐「返场」逐种子离散约 19%，按 6 个种子的实测要 14 个才分得清 10%，别的几格 2 个就够
PLAN = [
    {'group': 'A', 'name': 't1017-a-roster', 'subs': ['roster'], 'seeds': '1-10', 'desc': '全员单招峰值、主动普攻整套、战技／魔法回响'},
    {'group': 'A', 'name': 't1017-a-special', 'subs': A_SUBS, 'seeds': '1-10', 'desc': '炭治郎双呼、芙空咩咩子 T924、奈叶 2×2 峰值、T898 属性乘属性、5777 装／不装'},
    {'group': 'B', 'name': 't1017-b-rep', 'subs': ['rep'], 'seeds': '1-12', 'desc': '44 名代表人（36 名直伤＋8 名纯奶纯辅）× 28／31／36 层首领实战、吸血、分源护盾'},
    {'group': 'B', 'name': 't1017-b-extra', 'subs': B_EXTRA, 'seeds': '1-12', 'desc': 'T945 九死 20／28＋炼狱 26／36 三队、屠苏璇 13 级护盾、奈叶 2×2 首领实战'},
    {'group': 'C', 'name': 't1017-c', 'subs': C_SUITES, 'seeds': '1-20', 'desc': '队友增益、批 3B 六人、深渊六式 5 人、三敌代表 8 人'},
    {'group': 'D', 'name': 't1017-d', 'subs': D_SUITES, 'seeds': '1-3', 'desc': '深渊武器 28 把、最坏三组合、T928～T962 特效、灾厄上限前后、小青双持、药丸、御风术、燃血'},
    {'group': 'B', 'name': 't1017-rune', 'subs': ['rune'], 'seeds': '1-12', 'desc': '36 条符文之语逐条开关配对，28 层首领实战'},
    {'group': 'A', 'name': 't1017-a8', 'subs': ['roster'], 'actors': [175, 95, 92, 67, 83, 5, 156, 49], 'seeds': '11-30', 'desc': '贴着线、10 个种子分不清的 8 人加量，接全员那条的种子'},
    {'group': 'B', 'name': 't1017-stun', 'subs': ['rep'], 'actors': [6, 64, 122, 123, 153], 'floors': [28, 36], 'seeds': '1-12', 'desc': '会自晕的 5 人首领实战，看分账里没出手的回合'},
]
# 两路错峰：(第几批, 第几路, 命令名, 片数)。同一批两路片数相加不超过 云端量数.py 的 12 片；同一路里按写的先后接着跑
LANES = [(1, 1, 't1017-a-roster', 8), (1, 2, 't1017-d', 4), (1, 2, 't1017-a-special', 4),
         (2, 1, 't1017-b-rep', 7), (2, 2, 't1017-c', 5),
         (3, 1, 't1017-b-extra', 12),
         (4, 1, 't1017-rune', 12),
         (5, 1, 't1017-a8', 8), (5, 2, 't1017-stun', 4)]
# 短彩排：六条命令一条不少，名单和行号照真实清单（全员那片含 152 徐凤年），各挑最短的几条、1 个种子
SMOKE = [
    {'group': 'A', 'name': 't984-re-a-roster', 'subs': ['roster'], 'part': '11-39', 'seeds': '1'},
    {'group': 'A', 'name': 't984-re-a-special', 'subs': ['fukong', 'realm5777', 't898'], 'seeds': '1'},
    {'group': 'B', 'name': 't984-re-b-rep', 'subs': ['rep'], 'part': '17-36', 'floors': [28], 'seeds': '1'},
    {'group': 'B', 'name': 't984-re-b-extra', 'subs': ['nanoha2x2'], 'seeds': '1'},
    {'group': 'C', 'name': 't984-re-c', 'subs': ['ally', 'abyss6'], 'seeds': '1'},
    {'group': 'D', 'name': 't984-re-d', 'subs': ['t941', 't943', 't946'], 'seeds': '1'},
]
TOOL_REL = '03_再刷重制_Godot/07_开发环境/重量台子.py'
SUM_REL = '03_再刷重制_Godot/07_开发环境/重量汇总.py'
B_FLOORS = {'rep': [28, 31, 36], 'grad': [28, 31], 'shield': [28, 31, 36], 'nanoha2x2': [28, 31], 'rune': [28]}
RUNE_HOLDER, RUNE_HOLDER_BY_ID = 'RUNE_HOLDER', 'RUNE_HOLDER_BY_ID'   # 台子里的两张表：每类招谁来拿
SPECIAL_KEYS = ['pill_wandao_iv', 'pill_yaoyao_iv', 'skill_3684_dot', 'skill_1888_dot', 'w21_yufeng', 'w48_ranxue',
                'abyss_w3_mofeng', 'abyss_w3_dragon_bite', 'abyss_w3_aegis', 'calamity_cap_1foe', 'calamity_cap_3foe',
                'xiaoqing_6126_1foe', 'xiaoqing_6126_3foe']

def gd_const(script, name):
    """读台子脚本里的 const 数组／字典：清单跟台子永远同一份，不另抄。"""
    text = (VP / script).read_text(encoding='utf-8')
    at = re.search(r'^const %s := ' % name, text, re.M).end()
    lines, depth = [], 0
    for line in text[at:].splitlines():
        line = re.sub(r'\s+#.*$', '', line)
        lines.append(line)
        depth += sum(line.count(c) for c in '[{') - sum(line.count(c) for c in ']}')
        if depth == 0:
            break
    body = '\n'.join(lines)
    return ast.literal_eval(re.sub(r'\btrue\b', 'True', re.sub(r'\bfalse\b', 'False', body)))


def data_json(name):
    return json.loads((PROJECT / 'modes/xiyou/tianqi_data' / name).read_text(encoding='utf-8'))


def actor_tiers():
    """全员名单和档位：{角色号: super／strong／weak}。只读 A 组台子导出的那一份，这里不另写过滤规则；过没过期由台子开跑前自己核。"""
    return {int(k): v for k, v in sorted(json.loads(ROSTER.read_text(encoding='utf-8')).items(), key=lambda x: int(x[0]))}


def actor_roles():
    """{角色号: 定位}，读 base_line.json（正式名册＋占位段）。辅助、坦克判「偏低」只跟同档同职责比。"""
    d = data_json('base_line.json')
    rows = {**{k: v for k, v in d['placeholders'].items() if isinstance(v, dict)}, **d['actors']}
    return {aid: rows[str(aid)]['role'] for aid in actor_tiers()}


def support_actors():
    """纯奶、纯辅：职业表里没有直伤技，本人改写表里治疗招也不比伤害招少。单招峰值说明不了他们强不强，汇总里单列、不参与直伤档位判线。
    只看职业表不够：炭治郎、诛仙、孔明等 11 人职业表也是空的，直伤招全在改写表里，照样是输出。"""
    db = lambda name: json.loads((PROJECT / 'modes/xiyou/generated/db' / (name + '.json')).read_text(encoding='utf-8'))
    actors, classes, skills = db('Actors'), db('Classes'), db('Skills')
    own = [v for v in data_json('skill_rework.json')['skills'].values() if isinstance(v, dict)]
    row = lambda table, i: table.get(str(i)) if isinstance(table, dict) else table[i] if i < len(table) else None
    hits = lambda sk: sk is not None and sk['scope'] in range(1, 7) and sk['damage']['type'] in (1, 5)
    out = []
    for aid in actor_tiers():
        rec = row(actors, aid)
        if not rec or any(hits(row(skills, x['skillId'])) for x in row(classes, rec['classId'])['learnings']):  # 180～183 是新角色，不在原版表里，都是输出
            continue
        mine = [v for v in own if v.get('actor') == aid]
        if sum('heal' in v for v in mine) >= sum(('damage' in v or 'variants' in v) and 'heal' not in v for v in mine):
            out.append(aid)
    return out


def adopt_names(fresh):
    """新导出的名单先验再换上：空的、档位不认识的不要（刚合并完第一次起 Godot，脚本缓存没建好时会导出 0 人）。换上时报谁进谁出。"""
    try:
        new = json.loads(Path(fresh).read_text(encoding='utf-8'))
    except (OSError, ValueError):
        new = None
    if not isinstance(new, dict) or not new or not all(k.isdigit() and v in ('super', 'strong', 'weak') for k, v in new.items()):
        print('[重量台子] 导出的名单是空的或档位不对，没有换掉原来的。刚合并过的话再跑一次 names', flush=True)
        return 1
    old = json.loads(ROSTER.read_text(encoding='utf-8')) if ROSTER.is_file() else {}
    diff = sorted((k for k in old.keys() | new.keys() if old.get(k) != new.get(k)), key=int)
    ROSTER.write_bytes(Path(fresh).read_bytes())
    print('[重量台子] 全员 %d 人 -> %s；和原来%s' % (len(new), ROSTER.name, '一样' if not diff else '不同：' + '，'.join('%s %s→%s' % (k, old.get(k, '无'), new.get(k, '无')) for k in diff)), flush=True)
    return 0


def abyss6_cases():
    """深渊六式：每人固定吃哪种攻击写在 C 组台子的 ABYSS6_MAIN，招和楼层读数据表。"""
    skills = data_json('general_books.json')['skills']
    return ['a%d_f%d_s%d' % (aid, art['floor'], art['book'][1]) for aid, main in gd_const('t984_group_c_team.gd', 'ABYSS6_MAIN').items()
            for art in data_json('abyss_six.json')['arts'] if main in skills[str(art['book'][1])]['damage']['stats']]


def run_actors(run):
    ids = list(run.get('actors') or (actor_tiers() if run['subs'] == ['roster'] else gd_const('t984_group_b_boss.gd', 'REP_ACTORS') if run['subs'] in (['rep'], ['grad']) else [r['id'] for r in data_json('runewords.json')['recipes']] if run['subs'] == ['rune'] else []))
    k, n = (int(x) for x in run.get('part', '0-1').split('-'))
    return ids[k::n]  # 同台子的分法：排第 i 个的归 i % n 那一片


def expected_rows(run):
    """这一条命令每个种子该出哪些行：{表名: [行号]}。行号写法与 重量汇总.py 的 TABLES 一致。"""
    out = {}
    add = lambda table, ids: out.setdefault(table, []).extend(ids)
    g, ids = run['group'], run_actors(run)
    for sub in run['subs']:
        if (g, sub) == ('A', 'roster'):
            add('A', ['actor:%d' % i for i in run_actors({'subs': ['roster'], 'actors': ids})])
        elif sub == 'tanjiro':
            add('A_tanjiro', ['tanjiro:sun', 'tanjiro:water'])
        elif sub == 'fukong':
            for aid, forms in gd_const('t918_wear.gd', 'FORMS').items():
                add('A_fukong', ['actor:%d:%s:%s' % (aid, f, arm) for f in forms for arm in ('relic', 'plain', 'generic', 'none')])
        elif (g, sub) == ('A', 'nanoha2x2'):
            add('A_nanoha', ['nanoha:%s:ph%d' % (grow, ph) for grow in ('1400/500', '900/300') for ph in (10, 5)])
        elif sub == 't898':
            add('A_t898', ['t898:%d:%d' % (a, s) for s, a in gd_const('t984_group_a_probe.gd', 'T898_PLAYABLE_MUL')])
        elif sub == 'realm5777':
            add('A_5777', ['realm5777:%d' % a for a in gd_const('t984_group_a_probe.gd', 'REALM_5777_ACTORS')])
        elif sub == 't945':
            add('B', ['t945|%s|t945_%s_t%d@f%d' % (diff, diff[0], t, f) for t in range(3) for diff, fs in (('jiusi', (20, 28)), ('lianyu', (26, 36))) for f in fs])
        elif g == 'B':
            floors = run.get('floors') or B_FLOORS[sub]
            holder = gd_const('t984_group_b_boss.gd', RUNE_HOLDER), gd_const('t984_group_b_boss.gd', RUNE_HOLDER_BY_ID)
            cases = {'rune': ['a%d_rw%d_%s' % (holder[1].get(r['id'], holder[0][r['stat_kind']]), r['id'], w) for r in data_json('runewords.json')['recipes'] if r['id'] in ids for w in ('on', 'off')] if sub == 'rune' else [],
                     'rep': ['a%d' % a for a in run_actors({'subs': ['rep'], 'actors': ids})], 'grad': ['a%d_grad' % a for a in run_actors({'subs': ['rep'], 'actors': ids})], 'shield': ['sh%d' % a for a in ids or (176, 177)],
                     'nanoha2x2': ['n108_g%s_p%d' % (grow, ph) for grow in ('1400_500', '900_300') for ph in (10, 5)]}[sub]
            add('B', ['%s|lianyu|%s@f%d' % (sub, c, f) for c in cases for f in floors])
        elif sub == 'ally':
            add('C', ['ally:nanoha_aura', 'ally:qilin_aura'])
        elif sub == 'b3b':
            kits = {9: ['std'], 27: ['std', 'hold'], 35: ['std'], 39: ['std', 'none'], 54: ['std'], 89: ['std', 'guard']}
            add('C', ['b3b:b3b_%d_%s' % (a, p) for a in ids or kits for p in kits[a]])
        elif sub == 'abyss6':
            add('C', ['abyss6:' + c for c in abyss6_cases()])
        elif sub == 'aoe3':
            add('C', ['aoe3:aoe3_%d' % a for a in ids or gd_const('t984_group_c_team.gd', 'AOE3_REPS')])
        else:
            keys = {'abyss28': lambda: ['weapon:%d' % w['id'] for w in data_json('abyss_weapons.json')['weapons']],
                    't943': lambda: [x[0] for x in gd_const('t984_group_d_gear.gd', 'T943_LIST')],
                    'special': lambda: SPECIAL_KEYS}.get(sub)
            if keys:
                keys = keys()
            elif sub in ('t960', 't962'):
                keys = ['%s_%s' % (x[0], n) for x in gd_const('t984_group_d_gear.gd', sub.upper() + '_LIST') for n in ('1foe', '3foe')]
            else:
                keys = gd_const('t984_group_d_gear.gd', sub.upper() + '_LIST')
            add('D', ['%s:%s' % (sub, k) for k in keys])
    return out


def build_manifest(runs=None):
    """核对清单：每张表、每一行该有哪些种子，加全员档位。"""
    rows = {}
    for run in runs or PLAN:
        for table, ids in expected_rows(run).items():
            for i in ids:
                at = rows.setdefault(table, {})
                at[i] = at[i] + ',' + run['seeds'] if i in at else run['seeds']   # 加量那几条接着同一行的种子往后排
    rules = data_json('balance_table.json')['combat_rules']
    return {'rows': rows, 'tiers': actor_tiers(), 'support': support_actors(), 'roles': actor_roles(), 'base_damage': float(rules['base_damage'])}


# ---------- 拆片和时限 ----------

def split_plan(group, subs, actors):
    """返回 (片数, 最长一条本机秒数, 一个种子的本机总秒数)。按人量的子集超过 JOB_LIMIT 就按人拆，别的一个子集一条。"""
    costs = [COST[(group, s)] for s in subs]
    if subs in (['roster'], ['rep'], ['grad'], ['rune']):
        n = len(actors)
        parts = max(1, math.ceil(n / (JOB_LIMIT // costs[0])))
        return parts, math.ceil(n / parts) * costs[0], n * costs[0]
    if subs[0] in ('roster', 'rep', 'grad', 'rune'):
        costs[0] *= max(1, len(actors))
    return 1, max(costs), sum(costs)


def auto_timeout(longest):
    return min(TIMEOUT_MAX, max(TIMEOUT_MIN, TIMEOUT_X * longest))


def seed_count(text):
    return sum(int(p.partition('-')[2] or p.partition('-')[0]) - int(p.partition('-')[0]) + 1 for p in str(text).split(','))


def shards_of(name):
    return next((n for _, _, x, n in LANES if x == name), 12)


def cloud_command(run, extra=''):
    flag = '--sub' if run['group'] == 'A' else '--suite'
    cmd = 'python3 %s %s --cloud --name %s %s %s --seeds %s' % (TOOL_REL, run['group'], run['name'], flag, ','.join(run['subs']), run['seeds'])
    if run.get('actors'):
        cmd += ' --actors ' + ','.join(str(a) for a in run['actors'])
    if run.get('part'):
        cmd += ' --part ' + run['part']
    if run.get('floors'):
        cmd += ' --floors ' + ','.join(str(f) for f in run['floors'])
    if shards_of(run['name']) != 12:
        cmd += ' --shards %d' % shards_of(run['name'])
    return cmd + extra


def plan_rows(runs):
    out = []
    for r in runs:
        parts, longest, total = split_plan(r['group'], r['subs'], run_actors(r))
        seeds = seed_count(r['seeds'])
        jobs = seeds * (parts if parts > 1 else len(r['subs']))
        machine = total * seeds / 60
        # 云端：每片同时 3 条；CLOUD_X＝云端单条是本机的几倍（实测）。最长的一条是下限；另加头两条在云端和本机各跑一遍的对照
        check = (CLOUD_X + 2) * longest / 60 + 10
        wall = max(machine * CLOUD_X / min(3 * shards_of(r['name']), jobs), longest * CLOUD_X / 60) + check
        out.append({**r, 'jobs': jobs, 'longest_min': longest / 60, 'machine_min': machine, 'wall_min': wall, 'check_min': check, 'timeout': auto_timeout(longest)})
    return out


CLOUD_X = 1.3


def render_plan_md(runs, plan_json='04_验证/本地结果/t984/plan.json', extra=''):
    rows = plan_rows(runs)
    lines = ['| 组 | 量什么 | 种子 | 作业 | 本机最长一条 | 单条时限 | 本机总机时 | 云端墙钟（估） |', '|---|---|---|---:|---:|---:|---:|---:|']
    for r in rows:
        lines.append('| %s `%s` | %s | %s | %d | %.0f 分 | %.0f 分 | %.1f 小时 | 约 %.0f 分 |' % (
            r['group'], r['name'], r.get('desc', '、'.join(r['subs'])), r['seeds'], r['jobs'], r['longest_min'], r['timeout'] / 60, r['machine_min'] / 60, r['wall_min']))
    lines.append('| 合计 | | | %d | | | %.1f 小时 | %s |' % (sum(r['jobs'] for r in rows), sum(r['machine_min'] for r in rows) / 60, '见下' if runs is PLAN else ''))
    by = {r['name']: r for r in rows}
    if runs is PLAN:
        lines += ['', '**以 T1016、T1017、T1018、T1020、T1021、T1023、T1025 都进主线后的提交为准。** 先把工作树更新到那个提交再跑；更早的提交上量的数作废，不和之后的混着汇总。',
                  '', '两路错峰（同一批两路一起跑，片数相加不超过 12；一批两路都收完再开下一批）：', '']
        total = 0
        for batch in sorted({x[0] for x in LANES}):
            lanes = {}
            for b, lane, name, _ in LANES:
                if b == batch:
                    lanes.setdefault(lane, []).append(name)
            mins = max(sum(by[n]['wall_min'] for n in names) + (by[lanes[1][0]]['check_min'] if lane > 1 else 0) for lane, names in lanes.items())  # 第 2 路等第 1 路本机对照完才发
            total += mins
            lines += ['第 %d 批，约 %.0f 分钟：' % (batch, mins), '']
            for lane, names in sorted(lanes.items()):
                lines += ['第 %d 路：' % lane, '', '```sh'] + [cloud_command(by[n], ' --wait 20000' + extra) for n in names] + ['```', '']
        lines += ['合计约 %.1f 小时。' % (total / 60), '', '收完汇总：', '', '```sh']
    else:
        lines += ['', '```sh'] + [cloud_command(r, extra) for r in rows]
    lines += ['python3 %s plan%s --out-json %s' % (TOOL_REL, ' --smoke' if runs is SMOKE else '', plan_json),
              'python3 %s --plan %s --out-md 04_验证/本地结果/t984/汇总.md --out-json 04_验证/本地结果/t984/汇总.json %s' % (
                  SUM_REL, plan_json, ' '.join('04_验证/本地结果/云端量数/%s/merged.json' % r['name'] for r in rows)), '```']
    return '\n'.join(lines) + '\n'


def build_probe_args(group, a, out_placeholder, seed_placeholder):
    args = []
    if group == 'A':
        args += ['--tier=all', '--book-build=lianyu', '--noisy', '--force-all-tiers', '--raw-fallback']
        if a.sub:
            args.append('--sub={sub}' if (',' in a.sub and a.cloud) else '--sub=' + a.sub)
        if a.actors:
            args.append('--actors=' + a.actors)
        if a.hits > 0:
            args.append('--hits=' + str(a.hits))
        if a.part:
            args.append('--part=' + a.part)
        elif a.parts > 1 and a.cloud:
            args.append('--part={part}')
        args.append('--seed=' + seed_placeholder)
        args.append('--out=' + out_placeholder)
    elif group == 'B':
        if a.suite:
            args.append('--suite={suite}' if (',' in a.suite and a.cloud) else '--suite=' + a.suite)
        if a.actors:
            args.append('--actors=' + a.actors)
        if a.floors:
            args.append('--floors=' + a.floors)
        if a.part:
            args.append('--part=' + a.part)
        elif a.parts > 1 and a.cloud:
            args.append('--part={part}')
        args.append('--max-turns=' + str(a.max_turns))
        args.append('--seed=' + seed_placeholder)
        args.append('--out=' + out_placeholder)
    elif group == 'C':
        if a.suite:
            args.append('--suite={suite}' if (',' in a.suite and a.cloud) else '--suite=' + a.suite)
        if a.actors:
            args.append('--actors=' + a.actors)
        args.append('--turns=' + str(a.turns))
        args.append('--seed=' + seed_placeholder)
        args.append('--out=' + out_placeholder)
    elif group == 'D':
        if a.suite:
            args.append('--suite={suite}' if (',' in a.suite and a.cloud) else '--suite=' + a.suite)
        if a.limit > 0:
            args.append('--limit=' + str(a.limit))
        if a.only:
            args.append('--only=' + a.only)
        args.append('--rounds=' + str(a.rounds))
        args.append('--seed=' + seed_placeholder)
        args.append('--out=' + out_placeholder)
    elif group == 'AUDIT':
        if a.actors:
            args.append('--actors=' + a.actors)
        if a.part:
            args.append('--part=' + a.part)
        elif a.parts > 1 and a.cloud:
            args.append('--part={part}')
        args.append('--foes=' + a.foes)
        args.append('--turns=' + str(a.turns))
        args.append('--seed=' + seed_placeholder)
        args.append('--out=' + out_placeholder)
    if a.allow_pre_merge and group != 'AUDIT':
        args.append('--allow-pre-merge')
    return args


def run_watched(cmd):
    """边跑边转输出；台子脚本编译不过时 Godot 不会自己退，会空占着槽到时限，见到就收掉自己起的这一组进程，返回 3。"""
    p = subprocess.Popen(cmd, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors='replace', start_new_session=True)
    broken = False
    try:
        for line in p.stdout:
            print(line, end='', flush=True)
            if not broken and re.search(r'Failed to load script "res://tests/virtual_player/t984_', line):
                broken = True
                print('[重量台子] 台子脚本编译不过，停下', flush=True)
                os.killpg(p.pid, signal.SIGTERM)
    except BaseException:
        os.killpg(p.pid, signal.SIGTERM)
        raise
    rc = p.wait()
    return 3 if broken else rc


def godot_command(group, timeout):
    return [sys.executable, str(SLOT), '--label', f'T984_{group}', '--', 'perl', '-e', f'alarm {timeout}; exec @ARGV', '--',
            str(GODOT), '--headless', '--audio-driver', 'Dummy', '--path', str(PROJECT), '-s', 'res://tests/test_main_loop.gd', 'res://' + SCENES[group], '--']


def run_local(group, a):
    OUT_ROOT.mkdir(parents=True, exist_ok=True)
    seed_val = str(a.seeds).split(',')[0].split('-')[0]
    out_file = Path(a.out).resolve() if a.out else (OUT_ROOT / f'local_{group.lower()}_s{seed_val}.json').resolve()
    probe_args = build_probe_args(group, a, str(out_file), seed_val)
    cmd = godot_command(group, a.timeout or TIMEOUT_MAX) + probe_args
    print('[重量台子] local:', ' '.join(cmd), flush=True)
    rc = run_watched(cmd)
    if rc == 0:
        print(f'[重量台子] 完成 -> {out_file}', flush=True)
    return rc


def run_cloud(group, a):
    if not a.name:
        raise SystemExit('--cloud 必须提供 --name（只用小写字母、数字、横线）')
    key = 'sub' if group == 'A' else 'suite'
    subs = [x for x in getattr(a, key).split(',') if x]
    if group != 'AUDIT':
        if not subs or any((group, s) not in COST for s in subs):
            raise SystemExit('组 %s 的子集写错或没写：%s（可用：%s）' % (group, ','.join(subs), ' '.join(s for g, s in COST if g == group)))
        ids = [int(x) for x in a.actors.split(',') if x]
        parts, longest, total = split_plan(group, subs, run_actors({'group': group, 'subs': subs, 'actors': ids, **({'part': a.part} if a.part else {})}))
        if a.part:
            longest = total  # 点了片就是一条跑完，时限按整条给
        a.parts = 1 if a.part else a.parts or parts  # 自己点了哪一片就只跑那一片；再拆会出几条一模一样的作业
        a.timeout = a.timeout or auto_timeout(longest)
    a.parts = a.parts or 1
    a.timeout = a.timeout or TIMEOUT_MIN
    probe_args = build_probe_args(group, a, '{OUT}.json', '{SEED}')
    cmd = [
        sys.executable, str(CLOUD), 'run', SCENES[group],
        '--name', a.name, '--seeds', a.seeds, '--shards', str(a.shards),
        '--wait', str(a.wait), '--timeout', str(a.timeout),
        '--ignore', 'ms,seconds,build_ms',
    ]
    if a.no_check:
        cmd.append('--no-check')
    if a.parts > 1:
        parts_val = ','.join(f'{i}-{a.parts}' for i in range(a.parts))
        cmd += ['--each', f'part={parts_val}']
    if len(subs) > 1:
        cmd += ['--each', '%s=%s' % (key, ','.join(subs))]
    for add_p in a.add:
        cmd += ['--add', add_p]
    cmd += ['--'] + probe_args
    print('[重量台子] cloud:', ' '.join(cmd), flush=True)
    rc = subprocess.call(cmd, cwd=ROOT)
    tip = {124: '还没跑完，接着收：python3 %s wait %s', 1: '有作业没出结果，只补那几条：python3 %s rerun %s', 2: '看上面的报错；连不上 GitHub、没推上去的，用：python3 %s rerun %s', 3: '云端和本机逐位对不上，先查原因：python3 %s wait %s'}.get(rc)
    if tip:
        print('[重量台子] ' + tip % (CLOUD.relative_to(ROOT), a.name), flush=True)
    return rc


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest='cmd', required=True)
    pl = sub.add_parser('plan', help='打印或导出「一趟量完」作业清单、分片表与预期核对清单')
    pl.add_argument('--out-md', default='')
    pl.add_argument('--out-json', default='')
    pl.add_argument('--smoke', action='store_true', help='只列走通用的小份（每组最短一条、1 个种子）')
    pl.add_argument('--allow-pre-merge', action='store_true', help='命令里带上放行参数（只用来走通）')
    sub.add_parser('names', help='让 A 组台子重新导出全员名单和档位')

    for g in ('A', 'B', 'C', 'D', 'AUDIT'):
        p = sub.add_parser(g, help=f'运行组 {g} 台子')
        mode = p.add_mutually_exclusive_group(required=True)
        mode.add_argument('--local', action='store_true', help='本机跑一小份验通（占 1 个 Godot 槽）')
        mode.add_argument('--cloud', action='store_true', help='云端分片跑全量（调 云端量数.py）')
        p.add_argument('--name', default='', help='云端任务名（仅 --cloud）')
        p.add_argument('--seeds', default='1', help='种子范围，如 1 或 1-10')
        p.add_argument('--shards', type=int, default=12, help='云端分片数（≤12）')
        p.add_argument('--parts', type=int, default=0, help='按人拆成几片（默认按本机实测时长自动拆，单条约不超过 17 分钟）')
        p.add_argument('--part', default='', help='只跑其中一片，如 0-11（彩排和单独补一片用）')
        p.add_argument('--actors', default='', help='逗号分隔角色 ID')
        p.add_argument('--sub', default='roster' if g == 'A' else '', help='组 A 子项：roster,tanjiro,fukong,nanoha2x2,t898,realm5777')
        p.add_argument('--suite', default='', help='组 B/C/D 子集')
        p.add_argument('--floors', default='', help='组 B 楼层（默认各子集自己的：代表人、护盾 28,31,36，奈叶 28,31）')
        p.add_argument('--foes', default='1,3', help='AUDIT 敌人数')
        p.add_argument('--max-turns', type=int, default=25, help='组 B 最大回合数')
        p.add_argument('--turns', type=int, default=8, help='组 C / AUDIT 回合数')
        p.add_argument('--rounds', type=int, default=6, help='组 D 采样回合数')
        p.add_argument('--limit', type=int, default=0, help='组 D 每子集条数上限（0=全量）')
        p.add_argument('--only', default='', help='组 D 仅测匹配关键字（逗号分隔，供边界补种子用）')
        p.add_argument('--hits', type=int, default=0, help='组 A 单招采样次数（0=默认20）')
        p.add_argument('--timeout', type=int, default=0, help='单条时限秒数（默认按本机实测时长的 4 倍，不少于 20 分钟）')
        p.add_argument('--wait', type=int, default=540, help='云端前台等待秒数')
        p.add_argument('--no-check', action='store_true', help='云端跳过本机逐位比')
        p.add_argument('--add', action='append', default=[], help='云端附加未提交文件')
        p.add_argument('--allow-pre-merge', action='store_true', help='允许在 T977/T978/T718 合入前验通（缺字段标 null）')
        p.add_argument('--out', default='', help='本机输出路径')

    a = ap.parse_args(argv)
    if a.cmd == 'plan':
        runs = SMOKE if a.smoke else PLAN
        md = render_plan_md(runs, a.out_json or '04_验证/本地结果/t984/plan.json', ' --allow-pre-merge' if a.allow_pre_merge else '')
        for path, text in ((a.out_md, md), (a.out_json, json.dumps(build_manifest(runs), ensure_ascii=False, indent=1))):
            if path:
                Path(path).parent.mkdir(parents=True, exist_ok=True)
                Path(path).write_text(text, encoding='utf-8')
        print(md)
        return 0
    if a.cmd == 'names':
        OUT_ROOT.mkdir(parents=True, exist_ok=True)
        fresh = OUT_ROOT / 'names_new.json'
        fresh.unlink(missing_ok=True)
        rc = run_watched(godot_command('A', TIMEOUT_MIN) + ['--names-out=' + str(fresh)])
        return rc or adopt_names(fresh)
    return run_local(a.cmd, a) if a.local else run_cloud(a.cmd, a)


if __name__ == '__main__':
    sys.exit(main())
