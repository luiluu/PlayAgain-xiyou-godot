#!/usr/bin/env python3
"""T984 四组台子写出的每一行：有哪些字段、什么类型、什么范围、谁和谁要对得上。重量汇总.py 按这张表逐行核，测试重量汇总.py 按这张表自动造坏值。

台子多写一个字段、改一个字段，都要先改这里：表里没写的字段会被点名。

写法：类型＋范围＋记号
  类型  int 整数｜num 数｜str 字｜bool 真假｜dict 表｜list 列（数一律要有限；真假不算数；列和表里也不许有 NaN、无穷大）
        dict>=0、list>=0：里面每一个数都不能是负的（次数、回合、治疗量一类的账）
  范围  >0｜>=0｜1..36（含两头）｜=甲|乙（只能是这几个）
  记号  开头 ~ ＝可以没有这个字段；结尾 ? ＝可以是 null；结尾 ! ＝只有走通预览（--allow-pre-merge-preview）才可以是 null
"""
import collections
import json
import math
import re
import statistics
from pathlib import Path

CAP_EPS = 0.0005  # 倍率留三位：正好压在线上（1.150）不因浮点尾差算超线，和 t984_group_d_gear.gd 的 _row 同一个数
PREFLIGHT_KEYS = ('t977_speed', 't978_echo', 't978_lifesteal', 't718_hubris')  # 门禁明细必须有的几项，同 t984_preflight.gd

ROW = {'seed': 'int>0', 'aborted': 'str', 'err': 'str', '~stand': 'dict', '~stands': 'list'}  # stand＝实际站的层、图、货（real_floor.gd，T1017）；T1017 之前量的行没有，只能用 --old-stand 单独收；stands＝同一行里别的几场（戴和不戴、一敌和三敌）站位不一样的
TIER = 'str=super|strong|weak'

PANEL = {'atk': 'num>=0', 'mat': 'num>=0'}  # 量的时候本人的物攻、魔攻（171 甚尔魔攻就是 0）：重量汇总.py 拿峰值跟它比，认单位写没写错

A_ROSTER = {
    **ROW, 'actor': 'int>0', 'tier': TIER, 'peak': 'num>0?', 'skill': 'int>0?', 'input_skill': 'int>0?',
    'attack_skill': 'int>0', 'attack_peak': 'num>0', 'attack_segs': 'int>0', 'attack_speed_pct': 'num>0!', 'echo_phys_pct': 'num>=0!', 'echo_magic_pct': 'num>=0!', 'peak_with_echo': 'num>0?', **PANEL,
    # 下面是父类台子带出来的，汇总不拿来算；没有伤害改写招的人（93、117）走另一条路，可能缺几个
    'lower_bound': 'bool',   # 只照固定次序试过几招的人（台子的 FORMS）：基线是「至少这么多」，汇总不据此判低
    'base_from': 'str=natural|form|none', 'cap_peak': 'num>0', 'cap_skill': 'int>0', 'cap_learned': 'bool',   # peak＝基线（学会了、自己放得出来的招：natural 开场就放得出，form 自己一招招走到形态再放）；none＝一招都放不出，基线几栏全空；cap_*＝不管学没学、放不放得出硬量的理论上限，不进判线
    # 整次：一次出手连同自动追加的招。选定 whole_skill 这一招，whole_by 存各招每次采样的数，均值、最高都从选定那招的样本来
    'whole_skill': 'int>0?', '~whole_name': 'str', 'whole_avg': 'num>0?', 'whole_max': 'num>0?', 'whole_by': 'dict>=0', 'whole_wins': 'dict>=0',
    '~peak_base': 'num>=0', '~peak_single': 'num>0', '~segments': 'list', '~segs_base': 'int>=0', '~mhp': 'num>0', '~brand_mult': 'num>0', '~cond_fac': 'num>0',
    '~variance': 'num>=0', '~lottery_count': 'int>=0', '~ledger_violations': 'int>=0', '~forced': 'bool', '~raw_fallback': 'bool', '~build': 'dict', '~lianyu': 'dict',
    '~name': 'str', '~skill_name': 'str', '~input_name': 'str', '~battle_tier': 'str',
    # 176 屠苏、177 璇走编组量法，181 芙空、182 咩咩子走处决配对，多带这些
    '~bind_mode': 'str', '~bind_probe': 'dict', '~weapon_phase': 'str', '~shadows': 'int>=0', '~tail': 'list', '~tail_dropped': 'list', '~tail_suspect': 'list',
    '~cri': 'num>=0', '~form': 'str', '~forms': 'dict', '~main_segments': 'list>=0', '~finish_segments': 'list>=0', '~peak_execute_only': 'num>=0',
    '~walk': 'list',   # 摆形态的人：量之前真的一招一招放了哪几招
}
A_WEAR = {**ROW, 'actor': 'int>0', 'peak': 'num>0', 'skill': 'int>0', 'attack_peak': 'num>0', 'attack_speed_pct': 'num>0!', **PANEL}
GROW = {'grow_mp': 'int>0', 'grow_hp': 'int>0', 'phoenix_pct': 'int=5|10'}
B_ROW = {
    **ROW, 'suite': 'str=rep|grad|t945|shield|nanoha2x2|rune', 'case': 'str', 'focus': 'int>=0', 'diff': 'str=jiusi|lianyu', 'floor': 'int1..36', 'line': 'str=war|famine|death|plague',
    'won': 'bool', 'lost': 'bool', 'turns': 'int>0', 'hp0': 'num>0', 'left': 'num>=0', 'deaths': 'int>=0', 'focus_dpt': 'num>=0', 'team_dpt': 'num>0', 'heal_per_turn': 'num>=0',
    'lifesteal_per_turn': 'num>=0!', 'lifesteal_raw_per_turn': 'num>=0', 'max_shield': 'num>=0', 'max_total_shield': 'num>=0', 'shield_turns': 'int>=0', 'self_team_shield_turns': 'int>=0',
    'total_shield_turns': 'int>=0', 'native_shield_turns': 'int>=0', 'shield_sources': 'dict>=0', 'back': 'num>=0', '~sealed': 'int>=0', 'acts': 'dict>=0', 'casts': 'dict>=0', 'ms': 'num>=0',
    'split': 'dict',   # 分账（split_ledger.gd，T1017 返修 1 起有）：掉血分三种、谁带走的、首领自己出手几次、事件强制它放几次、减益那几次里有几次在身上、本人被封几回合
}
C_ROW = {**ROW, 'case': 'str', 'ratio': 'num>0'}
C_ALLY = {**C_ROW, 'suite': 'str=ally', 'on_others_dpt': 'num>0', 'off_others_dpt': 'num>0', 'on_team_dpt': 'num>0', 'off_team_dpt': 'num>0', 'max_acts': 'int>0'}
D_ROW = {
    **ROW, 'key': 'str', 'denom_mode': 'str', 'on_val': 'num>0', 'off_val': 'num>0', 'ratio': 'num>0', 'cap_line': 'num>0', 'over_line': 'bool', 'suggest_mult': 'num>0',
    'plain_on': 'num>0', 'plain_off': 'num>0', 'plain_ratio': 'num>0',
}
# 没有同类（no_peer）时分母、倍率是 null。peer_vals＝{同类件: 每回合伤害}，main＝主攻哪种：T890 返修 1 之前量的行没有这两栏，汇总按「旧分母，待重算」处理，不判超线
D_PEER = {**D_ROW, 'denom_mode': 'str=peer_median|no_peer', 'off_val': 'num>0?', 'ratio': 'num>0?', 'lv': 'int>0', 'peers': 'int>=0', '~peer_vals': 'dict>=0', '~main': 'str=atk|mat|both|none'}
D_BOOK = {**D_ROW, 'denom_mode': 'str=vs_best_dpt', 'skill': 'int>0', 'actor': 'int>0', 'foes': 'int=1|3', 'best_skills': 'dict>=0', 'book_skills': 'dict>=0'}
D_SPECIAL = {**D_ROW, 'suite': 'str=special'}


# ---------- 谁和谁要对得上：(说法, 判断, 怎么弄成矛盾)。最后一项给盲测用 ----------

def near(ratio, on, off, step=0.001):
    """on、off 写出时四舍五入成整数，ratio 用原数算、留三位：在取整能差出的范围里就算对得上。"""
    lo, hi = max(0.0, on - 0.5) / max(1.0, off + 0.5), (on + 0.5) / max(1.0, off - 0.5)
    return lo - step <= ratio <= hi + step


def divides(ratio, on, off):
    return ('%s＝%s÷%s' % (ratio, on, off), lambda r: near(r[ratio], r[on], r[off]), lambda r: {ratio: r[ratio] * 9})


def same_text(field, build):
    return ('%s 和行里别的字段说的是同一件事' % field, lambda r: r[field] == build(r), lambda r: {field: r[field] + 'x'})


A_NEW = ('lower_bound', 'base_from', 'cap_peak', 'cap_skill', 'cap_learned', 'whole_skill', 'whole_name', 'whole_avg', 'whole_max', 'whole_by', 'whole_wins')   # T1017 返修 1 起有；旧行只能单独收
A_OLD = ('whole_avg', 'whole_max', 'whole_avg_skill', 'whole_max_skill')   # T1017 第一版的写法


def old_a(r):
    return 'whole_by' not in r


def no_base(r):
    return r.get('base_from') == 'none'


def _with_base(link):   # 没有基线的行没有这些数
    text, ok, breaker = link
    return text, lambda r: no_base(r) or ok(r), breaker


BASE_COLS = ('peak', 'skill', 'input_skill', 'whole_skill', 'whole_avg', 'whole_max')


A_LINKS = [_with_base(x) for x in [
    ('带回响的峰值＝峰值 ×（1＋战技或魔法回响）', lambda r: r['peak_with_echo'] is None or r['echo_phys_pct'] is None or r['echo_magic_pct'] is None or any(
        abs(r['peak_with_echo'] - r['peak'] * (1 + r[k] / 100)) <= 1 + r['peak'] * 1e-4 for k in ('echo_phys_pct', 'echo_magic_pct')), lambda r: {'peak_with_echo': r['peak'] * 3}),
    ('整次均值＝选定那招全部样本的平均', lambda r: old_a(r) or abs(r['whole_avg'] - statistics.mean(r['whole_by'][str(r['whole_skill'])])) <= 1, lambda r: {'whole_avg': r['whole_avg'] * 1.5}),
    ('整次最高＝选定那招样本里最高的', lambda r: old_a(r) or r['whole_max'] == max(r['whole_by'][str(r['whole_skill'])]), lambda r: {'whole_max': r['whole_max'] * 2}),
    ('整次选的是平均最高的那招', lambda r: old_a(r) or all(not v or statistics.mean(v) <= r['whole_avg'] + 1 for v in r['whole_by'].values()), lambda r: {'whole_by': {**r['whole_by'], '999999': [r['whole_avg'] * 3]}}),
    ('整次各招赢的次数加起来＝采样次数', lambda r: old_a(r) or set(r['whole_wins']) <= set(r['whole_by']) and sum(r['whole_wins'].values()) == max(map(len, r['whole_by'].values())), lambda r: {'whole_wins': {str(r['whole_skill']): 999}}),
    ('理论上限不低于基线', lambda r: old_a(r) or r['cap_peak'] >= r['peak'] - 1, lambda r: {'cap_peak': r['peak'] / 2}),
    ('峰值＝各段之和', lambda r: 'segments' not in r or abs(r['peak'] - sum(r['segments'])) <= 1 + len(r['segments']), lambda r: {'segments': [r['peak'] / 10]}),
    ('单段不高于整招', lambda r: 'peak_single' not in r or r['peak_single'] <= r['peak'] + 1, lambda r: {'peak_single': r['peak'] * 2}),
]] + [
    ('没有基线就几栏全空，有基线就一栏不缺', lambda r: 'base_from' not in r or all((r[k] is None) == no_base(r) for k in BASE_COLS), lambda r: {'base_from': 'natural' if no_base(r) else 'none'}),
    ('基线不许是硬放出来的，自然、形态都一样', lambda r: r.get('base_from') not in ('natural', 'form') or not r.get('forced'), lambda r: {'base_from': 'form', 'forced': True, 'walk': [1]}),
    ('走到形态才放的要写明先放了哪几招，别的不写', lambda r: 'base_from' not in r or (r['base_from'] == 'form') == bool(r.get('walk')), lambda r: {'base_from': 'natural'} if r['base_from'] == 'form' else {'walk': [1]}),
    ('走到形态才放的只能当下界', lambda r: r.get('base_from') != 'form' or r.get('lower_bound') is True, lambda r: {'base_from': 'form', 'walk': [1], 'lower_bound': False}),
]


def _case_focus(r):
    m = re.fullmatch(r'(?:a|sh|n)(\d+)(?:_.*)?', r['case'])
    return r['focus'] == (int(m.group(1)) if m else 0)


LOSS = ('n', 'i', 'e', 's', 'o', 'g')
PUT = ('add', 'again', 'immune', 'miss', 'gone', 'out', 'dead')


def split_problem(sp):
    """一场的分账自己对不对得上（B 组和调怪验场共用）。空＝没问题"""
    try:
        for side in ('foe', 'ours'):
            x = sp[side]
            if not all(is_num(x[k]) and x[k] >= 0 for k in LOSS + ('q',)):
                return '%s 掉血有负数或缺栏' % side
            if abs(x['bal']) > 8 + max(x[k] for k in LOSS) * 1e-9:
                return '%s 掉血加起来差 %s' % (side, x['bal'])
        for k in sp['kills']:
            if len(k) != 6 or k[5] not in ('n', 'i', 'e', 's', 'o', 'q') or not k[2]:
                return '倒下那行写坏了：%s' % k
        if not sp['boss']:
            return '没有敌人的行动账'
        if sp['mob_only'] is not (not any(b['main'] is True for b in sp['boss'].values())):
            return '有没有首领和 mob_only 对不上'
        lost = [k[4] for k in sp['kills'] if ':' in str(k[4]) and k[4] not in sp['boss']]
        if lost:
            return '敌人 %s 倒下了，行动账里没有它' % lost[0]
        for k, b in sp['boss'].items():
            if b['forced'] < 0 or not 0 <= b['act'] + b['lost'] <= b['can'] or any(not 0 < n <= b['can'] for n in b['on'].values()):
                return '敌人 %s：出手、被控、在身上的次数超过该行动的次数' % k
            if not isinstance(b['main'], bool) or min(b['fail'], b['took']) < 0 or b['took'] > b['forced'] + b['fail'] or any(not 0 < n <= b['forced'] for n in b['fon'].values()):
                return '敌人 %s：事件强制的次数对不上' % k
        for k, x in sp['put'].items():
            if set(x) != set(PUT) or any(n < 0 for n in x.values()):
                return '减益 %s 的账写坏了' % k
        for k, x in sp['seal'].items():
            if x['stuck'] + x['down'] + x['cut'] > x['turns'] or x['self'] > x['stuck'] or x['mute'] > x['turns']:
                return '角色 %s：没出手、被封的回合比活着的还多' % k
    except (KeyError, TypeError, AttributeError) as e:
        return '缺 %s' % e
    return ''


def pool_split(rs, focus=0):
    """几场的分账合起来：次数相加再除，不拿每场的比例平均。首领那几栏只算首领自己（main），召唤出来、陪打的不混进来；写明 mob_only（从头到尾没有首领的纯杂兵场）的才全算，那几场数进 mob_only。
    减益覆盖的分母是首领本该行动的次数（被控得没轮到也算），命中次数只在 put 里。suspect＝疑似即死占敌人掉血的比例：已经算在普通、回合末里，只提示，不许拿它去扣"""
    rs = [r['split'] for r in rs if r.get('split')]
    if not rs:
        return None
    foe = {k: sum(x['foe'][k] for x in rs) for k in ('n', 'i', 'e', 's', 'o')}
    ours = {k: sum(x['ours'][k] for x in rs) for k in ('n', 'i', 'e', 's', 'o')}
    mains = [{k: b for k, b in x['boss'].items() if b['main'] or x['mob_only']} for x in rs]
    col = lambda k: sum(b[k] for x in mains for b in x.values())
    can, forced = col('can'), col('forced')
    on, fon, put = collections.Counter(), collections.Counter(), collections.defaultdict(collections.Counter)
    for x, m in zip(rs, mains):
        for b in m.values():
            on.update(b['on'])
            fon.update(b['fon'])
        for k, v in x['put'].items():
            put[k].update(v)
    seal = collections.Counter()
    for x in rs:
        seal.update(x['seal'].get(str(focus), {}))
    share = lambda d: {k: round(v / max(1, sum(d.values())), 4) for k, v in d.items()}
    dead = lambda ok: dict(collections.Counter(f"{k[2]}/{k[3]}/{k[5]}" for x, m in zip(rs, mains) for k in x['kills'] if ok(str(k[4]), m)).most_common())
    return {'n': len(rs), 'mob_only': sum(x['mob_only'] for x in rs), 'foe_loss': share(foe), 'our_loss': share(ours), 'suspect': round(sum(x['foe']['q'] for x in rs) / max(1, sum(foe.values())), 4),
            'kills': dead(lambda who, m: who in m), 'add_kills': dead(lambda who, m: ':' in who and who not in m), 'our_falls': dead(lambda who, m: ':' not in who),
            'boss_can': can, 'boss_act': col('act'), 'boss_lost': col('lost'), 'boss_forced': forced, 'boss_forced_fail': col('fail'), 'boss_forced_took': col('took'),
            'cover': {k: round(v / can, 4) for k, v in on.most_common()} if can else {}, 'forced_cover': {k: round(v / forced, 4) for k, v in fon.most_common()} if forced else {},
            'put': {k: dict(v) for k, v in sorted(put.items())}, 'seal': dict(seal)}


B_LINKS = [
    ('分账自己对得上', lambda r: 'split' not in r or not split_problem(r['split']), lambda r: {'split': {**r['split'], 'foe': {**r['split']['foe'], 'bal': 10 ** 15}}}),
    ('首领实战的分账里得有首领', lambda r: 'split' not in r or not r['split']['mob_only'], lambda r: {'split': {**r['split'], 'mob_only': True, 'boss': {k: {**b, 'main': False} for k, b in r['split']['boss'].items()}}}),
    ('赢了就有敌人倒下的账', lambda r: 'split' not in r or not r['won'] or any(':' in str(k[4]) for k in r['split']['kills']), lambda r: {'won': True, 'lost': False, 'left': 0, 'split': {**r['split'], 'kills': []}}),
    ('不会又赢又输', lambda r: not (r['won'] and r['lost']), lambda r: {'won': True, 'lost': True}),
    ('赢了首领就没剩血', lambda r: not r['won'] or r['left'] == 0, lambda r: {'won': True, 'lost': False, 'left': 0.8}),
    # 不和 max_total_shield 比：那是本人身上的，max_shield 连给队友套的也算，辅助可以更高
    # 装备盾（来源以 abyss. 开头）不算自己的盾，同台子的 _is_self_skill_shield
    ('自己的盾不高于各来源最大盾之和', lambda r: r['max_shield'] <= sum(x['max'] for k, x in r['shield_sources'].items() if not k.startswith('abyss.')) + 1 + len(r['shield_sources']), lambda r: {'max_shield': r['max_shield'] + 3100}),
    ('本人伤害不超过全队', lambda r: r['focus_dpt'] <= r['team_dpt'] + 1, lambda r: {'focus_dpt': r['team_dpt'] * 2}),
    ('条目名和本人对得上', _case_focus, lambda r: {'focus': r['focus'] + 1}),
    ('两种写法的吸血一样', lambda r: r['lifesteal_per_turn'] in (None, r['lifesteal_raw_per_turn']), lambda r: {'lifesteal_raw_per_turn': r['lifesteal_raw_per_turn'] + 7}),
    ('本人有自己盾的回合 ≤ 全队有的回合 ≤ 总回合', lambda r: r['shield_turns'] <= r['self_team_shield_turns'] <= r['turns'] + 1, lambda r: {'shield_turns': r['turns'] + 5}),
    ('有自己盾的回合才有盾量，有盾量就有回合', lambda r: (r['shield_turns'] > 0 or r['self_team_shield_turns'] > 0) == (r['max_shield'] > 0), lambda r: {'shield_turns': 1, 'self_team_shield_turns': 1, 'max_shield': 0}),
]
NANOHA_LINKS = B_LINKS + [
    ('条目名和成长、凤霞对得上', lambda r: r['case'] == 'n108_g%d_%d_p%d' % (r['grow_mp'], r['grow_hp'], r['phoenix_pct']), lambda r: {'grow_hp': r['grow_hp'] + 1}),
    ('凤霞姿态整场都在', lambda r: r['phoenix_turns'] >= r['turns'], lambda r: {'phoenix_turns': r['turns'] - 1}),
]
RUNE_LINKS = B_LINKS + [
    ('开的那场真生效、关的那场身上没有', lambda r: r['rune_active'] == (r['rune'] if r['rune_on'] else 0), lambda r: {'rune_active': 0 if r['rune_on'] else r['rune']}),
    ('条目名和符文之语、开关对得上', lambda r: r['case'] == 'a%d_rw%d_%s' % (r['focus'], r['rune'], 'on' if r['rune_on'] else 'off'), lambda r: {'rune': r['rune'] + 1000}),
]
B3B_LINKS = [
    ('只有虎姐看治疗，别人看伤害', lambda r: (r['actor'] == 89) == (r['metric'] == 'heal'), lambda r: {'metric': 'dpt' if r['metric'] == 'heal' else 'heal', 'ratio': round(
        r['on_dpt' if r['metric'] == 'heal' else 'on_heal'] / r['off_dpt' if r['metric'] == 'heal' else 'off_heal'], 3)}),
    ('本人伤害不超过全队', lambda r: r['on_dpt'] <= r['on_team_dpt'] + 1 and r['off_dpt'] <= r['off_team_dpt'] + 1, lambda r: {'on_dpt': r['on_team_dpt'] * 2}),
    ('倍率＝戴÷不戴（看伤害还是治疗按 metric）', lambda r: near(r['ratio'], r['on_' + r['metric']], r['off_' + r['metric']]), lambda r: {'ratio': r['ratio'] * 9}),
    divides('team_ratio', 'on_team_dpt', 'off_team_dpt'), divides('taken_ratio', 'on_taken', 'off_taken'),
    same_text('case', lambda r: 'b3b_%d_%s' % (r['actor'], r['pol'])),
    ('只有沙和尚不放护体那格是对照', lambda r: r['control_policy'] == (r['case'] == 'b3b_39_none'), lambda r: {'control_policy': not r['control_policy']}),
    ('不是对照就要触发过', lambda r: r['control_policy'] or r['trigger_count'] > 0, lambda r: {'trigger_count': 0, 'control_policy': False}),
]
D_LINKS = [
    divides('ratio', 'on_val', 'off_val'), divides('plain_ratio', 'plain_on', 'plain_off'),
    ('超没超线照倍率和线算', lambda r: r['over_line'] == (r['ratio'] > r['cap_line'] + CAP_EPS), lambda r: {'over_line': not r['over_line']}),
    ('建议压回＝线÷倍率，没超线是 1', lambda r: abs(r['suggest_mult'] - (r['cap_line'] / r['ratio'] if r['over_line'] else 1.0)) <= 0.0011, lambda r: {'suggest_mult': r['suggest_mult'] + 0.3}),
]


def _with_peer(link):  # 没有同类的行没有倍率，这几条不适用
    text, ok, breaker = link
    return text, lambda r: r['denom_mode'] == 'no_peer' or ok(r), breaker


PEER_LINKS = [_with_peer(x) for x in D_LINKS[:1] + D_LINKS[2:]] + D_LINKS[1:2] + [
    ('分母是同类中位就要有同类，没有同类就标 no_peer', lambda r: (r['denom_mode'] == 'peer_median') == (r['peers'] > 0), lambda r: {'peers': 0 if r['peers'] else 3}),
    ('没有同类就没有分母、倍率，也不判超线', lambda r: (r['ratio'] is None and r['off_val'] is None and not r['over_line'] and r['suggest_mult'] == 1) if r['denom_mode'] == 'no_peer' else (is_num(r['ratio']) and is_num(r['off_val'])),
     lambda r: {'ratio': None} if r['denom_mode'] == 'peer_median' else {'ratio': 1.0}),
    ('分母＝每件同类的中位（双数取中间两件平均）', lambda r: ('main' not in r and 'peer_vals' not in r) or ('main' in r and len(r['peer_vals']) == r['peers'] and all(is_num(v) and v > 0 for v in r['peer_vals'].values()) and (
        not r['peers'] or abs(statistics.median(r['peer_vals'].values()) - r['off_val']) <= 0.01)), lambda r: {'peer_vals': {**r.get('peer_vals', {}), 'weapon:999999': 999999999}}),
]
REALM_LINKS = [divides('ratio', 'on_peak', 'off_peak')]
SIX_LINKS = [divides('ratio', 'six_best', 'own_best'), divides('plain_ratio', 'six_plain', 'own_best'), same_text('case', lambda r: 'a%d_f%d_s%d' % (r['actor'], r['floor'], r['six_skill']))]
AOE_LINKS = [divides('ratio', 'dpt_3', 'dpt_1'), divides('aoe_ratio', 'dpt_3', 'dpt_1'), same_text('case', lambda r: 'aoe3_%d' % r['actor'])]
ALLY_LINKS = [divides('ratio', 'on_others_dpt', 'off_others_dpt'),
              ('三个队友的伤害不超过全队', lambda r: r['on_others_dpt'] <= r['on_team_dpt'] + 1 and r['off_others_dpt'] <= r['off_team_dpt'] + 1, lambda r: {'on_team_dpt': r['on_others_dpt'] / 2})]
# 深渊最坏三组合：台子判上限的那几条在这里再核一遍，超了又没写 err 就点名
AEGIS_LINKS = D_LINKS + [
    ('苍穹全队最多救 2 次、每人 1 次', lambda r: r['aegis_saves'] <= 2 and r['max_per_actor'] <= 1, lambda r: {'aegis_saves': 5, 'max_per_actor': 3, 'saves_by_actor': {'1': 3, '2': 2}}),
    ('救的次数和逐人那份账一样', lambda r: r['aegis_saves'] == sum(r['saves_by_actor'].values()) and r['max_per_actor'] == max(r['saves_by_actor'].values(), default=0), lambda r: {'saves_by_actor': {}}),
    ('倍率用的就是救的次数', lambda r: r['on_val'] == r['aegis_saves'], lambda r: {'on_val': r['aegis_saves'] - 1, 'ratio': round((r['aegis_saves'] - 1) / r['off_val'], 3)}),
]
MOFENG_LINKS = D_LINKS + [('默风每 3 回合最多触发 1 次', lambda r: max(r['triggers'], r['triggers_extra3']) <= r['turns'] // 3, lambda r: {'triggers_extra3': r['turns']})]
DRAGON_LINKS = D_LINKS + [('每回合龙咬不超过本人那回合伤害两成（交锋加伤不许再乘一次，T1005）', lambda r: r['bite_worst'] <= 0.2005, lambda r: {'bite_worst': 0.26})]

# (哪张表, 哪一种行) → (字段, 要对得上的)。哪一种行由 kind_of 按 suite、case、key 认
SCHEMA = {
    ('A', ''): (A_ROSTER, A_LINKS),
    ('A_tanjiro', ''): ({**A_WEAR, 'branch': 'str=sun|water'}, []),
    ('A_fukong', ''): ({**A_WEAR, 'form': 'str', 'arm': 'str=relic|plain|generic|none'}, []),
    ('A_nanoha', ''): ({**ROW, **GROW, 'actor': 'int>0', 'peak': 'num>0', 'skill': 'int>0', 'mmp': 'num>0', **PANEL}, []),
    ('A_t898', ''): ({**ROW, 'actor': 'int>0', 'skill': 'int>0', 'peak': 'num>0', **PANEL}, []),
    ('A_5777', ''): ({**ROW, 'actor': 'int>0', 'tier': TIER, 'has_5777_natural': 'bool', 'off_peak': 'num>0', 'on_peak': 'num>0', 'ratio': 'num>0', 'off_skill': 'int>0', 'on_skill': 'int>0',
                      'off_attack_peak': 'num>0', 'on_attack_peak': 'num>0', **PANEL}, REALM_LINKS),
    ('B', ''): (B_ROW, B_LINKS),
    ('B', 'nanoha2x2'): ({**B_ROW, **GROW, 'phoenix_turns': 'int>=0'}, NANOHA_LINKS),
    ('B', 'rune'): ({**B_ROW, 'rune': 'int>0', 'rune_on': 'bool', 'rune_active': 'int>=0', 'rune_casts': 'int>=0', 'rune_fired': 'dict>=0'}, RUNE_LINKS),
    ('C', 'nanoha_aura'): ({**C_ALLY, 'team_ratio': 'num>0'}, ALLY_LINKS + [divides('team_ratio', 'on_team_dpt', 'off_team_dpt')]),
    ('C', 'qilin_aura'): ({**C_ALLY, 'others_mhp_ratio': 'num>0', 'ally_has_4892': 'bool'}, ALLY_LINKS + [('队友真的拿到光环', lambda r: r['ally_has_4892'], lambda r: {'ally_has_4892': False})]),
    ('C', 'b3b'): ({**C_ROW, 'suite': 'str=b3b', 'actor': 'int>0', 'pol': 'str', 'floor': 'int1..36', 'metric': 'str=dpt|heal', 'on_dpt': 'num>=0', 'off_dpt': 'num>=0', 'on_team_dpt': 'num>0', 'off_team_dpt': 'num>0',
                    'on_heal': 'num>=0', 'off_heal': 'num>=0', 'on_taken': 'num>=0', 'off_taken': 'num>=0', 'on_casts': 'dict>=0', 'off_casts': 'dict>=0', 'control_policy': 'bool', 'struck': 'int>0',
                    'controls': 'list>=0', 'lifted': 'list>=0', 'foe_idle': 'int>=0', 'extra_turns': 'int>=0', 'trigger_count': 'int>=0', 'fired': 'dict>=0', 'team_ratio': 'num>0', 'taken_ratio': 'num>0', 'ms': 'num>=0'}, B3B_LINKS),
    ('C', 'abyss6'): ({**C_ROW, 'suite': 'str=abyss6', 'actor': 'int>0', 'floor': 'int1..36', 'own_best': 'num>0', 'own_skill': 'int>0', 'six_plain': 'num>0', 'six_best': 'num>0', 'six_skill': 'int>0', 'plain_ratio': 'num>0'}, SIX_LINKS),
    ('C', 'aoe3'): ({**C_ROW, 'suite': 'str=aoe3', 'actor': 'int>0', 'dpt_1': 'num>0', 'dpt_3': 'num>0', 'aoe_ratio': 'num>0'}, AOE_LINKS),
    ('D', 'abyss28'): ({**{k: v for k, v in D_PEER.items() if k != 'lv'}, 'suite': 'str=abyss28', 'weapon_id': 'int>0', 'mat_mode': 'bool'}, PEER_LINKS),
    ('D', 'peer'): ({**D_PEER, 'suite': 'str=t928|t941|t946'}, PEER_LINKS),
    ('D', 't943'): ({**D_ROW, 'suite': 'str=t943', 'denom_mode': 'str=t943_switch', 'element': 'int>0'}, D_LINKS),
    ('D', 'book'): ({**D_BOOK, 'suite': 'str=t960|t962'}, D_LINKS),
    ('D', 'pill'): ({**D_SPECIAL, 'denom_mode': 'str=pill_on_vs_off', 'skill': 'int>0'}, D_LINKS),
    ('D', 'skill'): ({**D_SPECIAL, 'denom_mode': 'str=vs_best_dpt', 'skill': 'int>0'}, D_LINKS),
    ('D', 'w21_yufeng'): ({**D_SPECIAL, 'actor': 'int>0', 'affix': 'str', 'skill': 'int>0', 'agi': 'num>0', 'mat': 'num>0'}, D_LINKS),
    ('D', 'w48_ranxue'): ({**D_SPECIAL, 'actor': 'int>0', 'affix': 'str', 'detonated': 'int>0'}, D_LINKS),
    ('D', 'abyss_w3_mofeng'): ({**D_SPECIAL, 'weapon_id': 'int>0', 'actor': 'int>0', 'skills': 'list', 'triggers': 'int>0', 'triggers_extra3': 'int>0', 'turns': 'int>0'}, MOFENG_LINKS),
    ('D', 'abyss_w3_dragon_bite'): ({**D_SPECIAL, 'weapon_id': 'int>0', 'bite_to_self_ratio': 'num>0', 'bite_of_cap_base': 'num>0', 'bite_worst': 'num>0', 'clash_max': 'num>0', 'bite_off': 'num>=0',
                                      'mates_to_self_ratio': 'num>=0', 'field': 'list>=0'}, DRAGON_LINKS),
    ('D', 'abyss_w3_aegis'): ({**D_SPECIAL, 'weapon_id': 'int>0', 'aegis_saves': 'int>0', 'max_per_actor': 'int>0', 'saves_by_actor': 'dict>=0'}, AEGIS_LINKS),
    ('D', 'calamity'): ({**D_SPECIAL, 'skill': 'int>0', 'foes': 'int=1|3', 'eff_raw': 'num>0', 'cap_lim': 'num>=0', 'after_mult': 'num>0', 'before_mult': 'num>0', 'cap_diff_pct': 'num'}, D_LINKS),
    ('D', 'xiaoqing'): ({**D_BOOK, 'suite': 'str=special', 'passive': 'int>0'}, D_LINKS),
}
# 同一行的几个种子之间不该变的字段
SAME = {'A': ('tier',), 'A_5777': ('tier', 'has_5777_natural'), 'B': ('focus',), 'C': ('metric', 'actor'), 'D': ('cap_line', 'denom_mode')}


def kind_of(table, row):
    suite, name = str(row.get('suite', '')), str(row.get('case') or row.get('key') or '')
    if table == 'B':
        return suite if suite in ('nanoha2x2', 'rune') else ''
    if table == 'C':
        return name if suite == 'ally' else suite
    if table == 'D':
        if suite != 'special':
            return {'t928': 'peer', 't941': 'peer', 't946': 'peer', 't960': 'book', 't962': 'book'}.get(suite, suite)
        head = name.split('_')[0]
        return head if head in ('pill', 'skill', 'calamity', 'xiaoqing') else name
    return ''


def fields_of(schema):
    """{字段: (类型, 范围, 可以没有, 记号)}"""
    out = {}
    for name, text in schema.items():
        m = re.fullmatch(r'(int|num|str|bool|dict|list)(>=0|>0|\d+\.\.\d+|=[^?!]+)?([?!]?)', text)
        out[name.lstrip('~')] = (m.group(1), m.group(2) or '', name.startswith('~'), m.group(3))
    return out


def is_num(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v)


def finite(v):
    """列和表里也不许藏 NaN、无穷大。"""
    if isinstance(v, dict):
        return all(finite(x) for x in v.values())
    if isinstance(v, list):
        return all(finite(x) for x in v)
    return not isinstance(v, float) or math.isfinite(v)


def no_negative(v):
    """列和表里每一个数都是数、都不小于 0。"""
    if isinstance(v, (dict, list)):
        return all(no_negative(x) for x in (v.values() if isinstance(v, dict) else v))
    return is_num(v) and v >= 0


def value_ok(v, kind, rng, mark, preview=False):
    if v is None:
        return mark == '?' or (mark == '!' and preview)
    if kind in ('int', 'num'):
        if not is_num(v) or (kind == 'int' and not isinstance(v, int)):
            return False
        if '..' in rng:
            lo, hi = rng.split('..')
            return int(lo) <= v <= int(hi)
        return {'>0': v > 0, '>=0': v >= 0, '': True}.get(rng, str(v) in rng[1:].split('|'))
    if not isinstance(v, {'str': str, 'bool': bool, 'dict': dict, 'list': list}[kind]) or not finite(v):
        return False
    if kind in ('dict', 'list'):
        return not rng or no_negative(v)
    return not rng or v in rng[1:].split('|')


# 每层守层者那场在哪张图。和台子的 real_floor.gd 各写一份，互相对得上才算数
STAND_MAP = {1: 5, 2: 3, 3: 6, 4: 7, 5: 10, 6: 13, 7: 61, 8: 12, 9: 15, 10: 17, 11: 20, 12: 65, 13: 64, 14: 30, 15: 32, 16: 33, 17: 45, 18: 46, 19: 47, 20: 116, 21: 117, 22: 119,
             23: 118, 24: 120, 25: 147, 26: 155, 27: 182, 28: 145, 29: 144, 30: 146, 31: 148, 32: 156, 33: 157, 34: 158, 35: 157, 36: 158}
HALL = 4
LEVEL_FLOOR = json.loads((Path(__file__).resolve().parents[1] / '01_Godot工程/modes/xiyou/tianqi_data/enemy_line.json').read_text(encoding='utf-8'))['floor_by']['level_floor']
GEAR_FLOOR = json.loads((Path(__file__).resolve().parents[1] / '01_Godot工程/modes/xiyou/tianqi_data/drop_table.json').read_text(encoding='utf-8'))['generic']['level_by_floor']


def level_cap(f):
    """打第 f 层时的等级上限"""
    return max([lv for at, lv in LEVEL_FLOOR if f >= at], default=0)


def gear_cap(f):
    """打第 f 层时能穿的装备等级上限：30 层以下还要看这一层掉多少级的（按层插值），同 ladder_build.gd 的 gear_level"""
    if f > 30:
        return level_cap(f)
    prev = GEAR_FLOOR[0]
    for at, lv in GEAR_FLOOR:
        if f <= at:
            t = (f - prev[0]) / (at - prev[0]) if at > prev[0] else 0
            return min(int(prev[1] + (lv - prev[1]) * t + 0.5), level_cap(f))
        prev = (at, lv)
    return min(prev[1], level_cap(f))


STAND_COLS = ('line', 'troop', 'who', 'place', 'resist', 'alien', 'grow', 'given', 'goods', 'lv', 'gear_lv', 'lv_cap', 'gear_cap', 'prog', 'squad', 'supply', 'lead')
SQUADS = {'first': '首次到层', 'grad': '毕业队', 'heart': '打心魔的队', 'fixed': '装备对照的固定队', 'field': '分栏里进度另定的场'}


def stand_problem(row, goods, given=False, hall=False, squad='first', boss=False):
    """站位那一栏对不对：层、线、图、抗性按哪层算、货、领袖技、队型和队型允许的上限，一项都不能缺、都要对得上。goods：'off'＝人和人比（重量台子）一律不算货，'on'＝定怪的数照真实算（那张图买不了的写 none）。
    given＝这种行可以自己点名图（深渊、七印），别的行必须站守层者那张；hall＝心魔，站大厅；squad＝作业要的队型（SQUADS）；boss＝打的是守层者或骑士，异化、成长照那一层该有的核。空＝没问题"""
    st = row.get('stand')
    if not isinstance(st, dict) or not is_num(st.get('f')) or not st.get('map'):
        return '没写站在哪层哪张图'
    f = st['f']
    gone = [k for k in STAND_COLS if k not in st]
    if gone:
        return '站位缺了 %s' % '、'.join(gone)
    if hall:
        if st['map'] != HALL:
            return '心魔该在大厅打，实际在 %s 号图' % st['map']
    elif st['given'] is True:
        if not given:
            return '这种行不该自己点名图（%s 号图）' % st['map']
    elif st['map'] != STAND_MAP.get(f):
        return '%s 层该站 %s 号图，实际 %s 号' % (f, STAND_MAP.get(f), st['map'])
    if st['given'] is not True and (st['place'] != f or st['resist'] != f):
        return '要的是 %s 层，图按 %s 层算、抗性按 %s 层算' % (f, st['place'], st['resist'])
    if not isinstance(st['alien'], list) or not isinstance(st['grow'], bool):
        return '异化、成长那两栏写坏了'
    if boss and (not st['grow'] or bool(st['alien']) != (6 <= f <= 33)):
        return '%s 层的首领：成长 %s、异化 %s，和这一层该有的不一样' % (f, st['grow'], st['alien'])
    if 'floor' in row and row['floor'] != f:
        return '行里写 %s 层，实际站在 %s 层' % (row['floor'], f)
    if 'line' in row and row['line'] != st['line']:
        return '行里写 %s 线，实际是 %s 线' % (row['line'], st['line'] or '没选')
    who = row.get('focus') or row.get('actor')
    if who and squad != 'fixed' and who not in st['who']:
        return '写的是 %s 号的数，那一场上的是 %s' % (who, st['who'])
    prog, lv, gear = st['prog'], st['lv'], st['gear_lv']
    if st['squad'] != squad or not {'first': prog == f, 'grad': prog == 36, 'heart': prog == f + 1}.get(squad, True):
        return '队型不对：该是%s，写的是%s，打 %s 层、进度 %s 层' % (SQUADS[squad], SQUADS.get(st['squad'], st['squad']), f, prog)
    if squad != 'fixed':
        at = 36 if squad == 'grad' else prog
        if (st['lv_cap'], st['gear_cap']) != (level_cap(at), gear_cap(at)):
            return '台子认的上限是 %s 级、装备 %s 级，%s进度 %s 层该是 %s、%s' % (st['lv_cap'], st['gear_cap'], SQUADS[squad], at, level_cap(at), gear_cap(at))
        if not 0 < lv <= st['lv_cap'] or not 0 <= gear <= st['gear_cap']:
            return '等级 %s、装备 %s 超过%s的上限 %s、%s' % (lv, gear, SQUADS[squad], st['lv_cap'], st['gear_cap'])
    if st['goods'] not in {'off': ('off',), 'on': ('on', 'none')}[goods]:
        return '天平货口径是 %s，这份汇总要 %s，不能混' % (st['goods'], goods)
    if st['supply'] != 'none':
        return '消耗品口径是「无限补给」，那一栏单独看，不和基线混收'
    if st['lead'] not in ('on', 'none', 'off'):  # 领袖技：单人台 off，组队台照第一位
        return '领袖技口径写的是 %s' % st['lead']
    return ''


def immune_zero(row, facts):
    """批 3B 戴和不戴都是 0，两边都真出过招（次数是正整数）、没有中止，而且这个种子的首领确实免疫本人这场放出来的每一招伤害：返回免疫的属性；别的一律返回空，照旧报坏值。
    facts＝t984_b3b_immune.json（t984_immune_export.gd 从游戏代码重新算的，不是从这一行推的）；表里查不到的招、没有属性的招都不放行。"""
    try:
        if row['suite'] != 'b3b' or row['metric'] != 'dpt' or row['err'] or row['aborted'] or row['floor'] != facts['floor']:
            return []
        if any(is_num(row[k]) is False or row[k] != 0 for k in ('on_dpt', 'off_dpt', 'ratio')):
            return []
        if any(not isinstance(row[k], dict) or not row[k] or not all(value_ok(n, 'int', '>0', '') for n in row[k].values()) for k in ('on_casts', 'off_casts')):
            return []
        immune, by_skill = facts['immune'][str(row['seed'])], facts['elements'][str(row['actor'])]
        hits = [by_skill[k] for k in set(row['on_casts']) | set(row['off_casts'])]
    except (KeyError, TypeError):
        return []
    return list(immune) if immune and hits and all(es and set(es) <= set(immune) for es in hits) else []


B_LINES = ('war', 'famine', 'death', 'plague')   # B 组战线按种子轮，和 t984_group_b_boss.gd 一致


def stand_check(table, row):
    """这一行要的层、线、队型从表名和行号来，跟台子写的站位逐项比；一行里打了几场的（stands）每场都比"""
    suite = row.get('suite')
    if table == 'B' and row.get('line') != B_LINES[(row.get('seed') - 1) % 4 if isinstance(row.get('seed'), int) else 0]:
        return '种子 %s 该是 %s 线，写的是 %s' % (row.get('seed'), B_LINES[(row['seed'] - 1) % 4 if isinstance(row.get('seed'), int) else 0], row.get('line'))
    want = {'A': 36, 'ally': 31, 'aoe3': 31}.get(table if table[0] == 'A' else suite if table == 'C' else '', 36 if table[0] == 'A' else None)   # 行里没有 floor 这一栏的，该站哪层是定死的
    more = row.get('stands', [])
    for one in [row] + [{**row, 'stand': x} for x in (more if isinstance(more, list) else [None])]:
        why = stand_problem(one, 'off', table == 'D' or suite == 'abyss6', squad='grad' if suite == 'grad' else 'fixed' if table == 'D' else 'first', boss=table == 'B')
        if not why and want and 'floor' not in row and one['stand']['f'] != want:
            why = '该站 %s 层，实际站在 %s 层' % (want, one['stand']['f'])
        if not why and table[0] == 'A' and one['stand']['lead'] not in (('off',) if one['stand']['who'] == [row.get('actor')] else ('on', 'none')):
            why = 'A 组是单人台，领袖技没关（写的是 %s）' % one['stand']['lead']
        if why:
            return why
    return ''


def check_row(table, row, preview=False, old=False):
    """返回 [(字段, 值或哪里不对)]，空＝没问题。"""
    if (table, kind_of(table, row)) not in SCHEMA:
        return [('suite', '字段表里没有这种行：%s' % (kind_of(table, row) or row.get('suite')))]
    schema, links = SCHEMA[(table, kind_of(table, row))]
    fields = fields_of(schema)
    legacy_a = old and table == 'A'
    legacy = A_NEW if legacy_a else ('split',) if old and table == 'B' else ()
    bad = [(k, '没有这个字段') for k, spec in fields.items() if k not in row and not spec[2] and k not in legacy]
    bad += [(k, '字段表里没有这一项') for k in row if k not in fields and not k.startswith('_') and not (legacy_a and k in A_OLD)]
    bad += [(k, repr(row[k])[:80]) for k, (kind, rng, _, mark) in fields.items() if k in row and not value_ok(row[k], kind, rng, mark, preview)]
    if old and 'stand' in row:
        bad.append(('stand', '新站法的行混进了旧表'))
    if not old and (not isinstance(row.get('stand'), dict) or finite(row['stand'])):
        why = '' if row.get('err') and 'stand' not in row else stand_check(table, row)
        bad += [('stand', why)] if why else []
    if not bad and not row['err']:  # 台子自己报了错的行，倍率本来就不全
        for text, ok, _ in links:
            try:
                fine = ok(row)
            except (KeyError, TypeError, ValueError, AttributeError):  # 表里再往里一层的样子不对，也算对不上，不许崩
                fine = False
            if not fine:
                bad.append(('对不上', text))
    return bad
