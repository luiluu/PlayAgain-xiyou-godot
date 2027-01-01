#!/usr/bin/env python3
"""T984 盲验 重量汇总.py：一份齐全的小数据（字段表里每一种行都有），一次只弄坏一处，看有没有点名并退出 1。

两部分：手写的坏法（BAD），和照 重量字段表.py 逐字段自动造的坏值（test_every_field）：缺字段、多字段、错类型、负数、零、空、NaN、无穷大、互相矛盾。

数据先过一遍真的云端收数（云端量数.collect：删中文、空 rows 判失败），再包成 merged.json 喂进去，跟正式收回来的一个样。
"""
import contextlib
import copy
import importlib.util
import io
import json
import shlex
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))


def load(name):
    spec = importlib.util.spec_from_file_location(name, HERE / (name + '.py'))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


CLOUD, BENCH, SUM = load('云端量数'), load('重量台子'), load('重量汇总')
SPEC = SUM.SPEC
PF = {'ok': True, 'allow_pre_merge': False, 'missing': [], 'details': {k: True for k in ('t977_speed', 't978_echo', 't978_lifesteal', 't718_hubris')}}
TIERS = {1: 'strong', 9: 'weak', 30: 'weak', 104: 'strong', 106: 'strong', 117: 'strong', 168: 'super', 171: 'super', 176: 'super'}
WEAK_WAN = {9: 97, 30: 123}  # 30 贴着弱者上沿，两个种子判不准


def whole(pk, avg=1.0, high=1.0, sid=1):
    """整次两栏和理论上限：选定的那招采两次，均值、最高、赢家次数都从这两次来"""
    top, low = pk * high, pk * (2 * avg - high)
    return {'lower_bound': False, 'base_from': 'natural', 'cap_peak': pk, 'cap_skill': 1, 'cap_learned': True, 'whole_skill': sid, 'whole_name': '某招', 'whole_avg': (top + low) / 2, 'whole_max': top,
            'whole_by': {str(sid): [low, top]}, 'whole_wins': {str(sid): 2}}


def split(won=True, can=10, on=6):
    side = lambda n, i, e: {'n': n, 'i': i, 'e': e, 's': 0, 'o': 0, 'g': 0, 'q': 0, 'bal': 0}
    return {'foe': side(6000000, 0, 1344000), 'ours': side(300000, 100000, 0), 'kills': [[9, 80, '168', 3333, '0:532', 'n']] if won else [], 'acts': 80,
            'boss': {'0:532': {'can': can, 'act': can - 1, 'lost': 1, 'forced': 4, 'fail': 1, 'took': 1, 'main': True, 'on': {'22': on, 'b3': 2}, 'fon': {'22': 1}}}, 'mob_only': False, 'put': {'22': {'add': 2, 'again': 3, 'immune': 1, 'miss': 0, 'gone': 1, 'out': 1, 'dead': 0}},
            'seal': {'168': {'turns': 9, 'stuck': 2, 'down': 0, 'cut': 0, 'mute': 1, 'self': 0}}}


def bundle():
    """{组: {种子: 文档}}，两个种子，字段表里每一种行都有，字段一个不缺。"""
    out = {g: {} for g in 'ABCD'}
    for sd in (1, 2):
        k = 1 + 0.01 * sd
        n = lambda v: round(v * k)
        div = lambda a, b: round(a / b, 3)
        peak = lambda a: n({'super': 300 if a != 171 else 500, 'strong': 180, 'weak': WEAK_WAN.get(a, 100)}[TIERS[a]] * 4000)
        base = {'seed': sd, 'aborted': '', 'err': ''}
        panel = {'atk': 9000.0, 'mat': 3000.0}
        atk = {'attack_peak': n(90000), 'attack_speed_pct': 100.0, **panel, **base}
        head = {'seed': sd, 'preflight': PF, 'pre_merge_missing': []}
        out['A'][sd] = {'group': 'A', **head, 'tiers': {'弱者': 1}, 'roster': {str(a): t for a, t in TIERS.items()},
                        'rows': [{'actor': a, 'tier': TIERS[a], 'name': '某人', 'peak': peak(a), 'peak_single': peak(a), 'skill': 1, 'input_skill': 1, 'attack_skill': 1, 'attack_segs': 2, 'echo_phys_pct': 0.0,
                                  'echo_magic_pct': 5.0, 'peak_with_echo': None if a == 9 else round(peak(a) * 1.05), 'segments': [peak(a)], 'segs_base': 1, 'peak_base': peak(a), 'mhp': 9e5,
                                  'brand_mult': 1.375, 'cond_fac': 1.0, 'variance': 0, 'lottery_count': 0, 'ledger_violations': 0, 'forced': False, 'build': {'secrets': [488]}, 'lianyu': {'cast_peaks': []}, **whole(peak(a)), **atk} for a in TIERS],
                        'tanjiro_forms': [{'actor': 93, 'branch': 'sun', 'peak': n(5e5), 'skill': 7110, **atk}],
                        'fukong_t924': [{'actor': 181, 'form': 'fukong_base', 'arm': 'relic', 'peak': n(5e5), 'skill': 11502, **atk}],
                        'nanoha_2x2': [{'actor': 108, 'grow_mp': 1400, 'grow_hp': 500, 'phoenix_pct': 10, 'peak': n(5e5), 'skill': 5706, 'mmp': 156375, 'atk': 5757.0, 'mat': 14077.0, **base}],
                        't898_mul_skills': [{'actor': 1, 'skill': 3684, 'peak': n(5e5), **panel, **base}],
                        'realm_5777': [{'actor': 117, 'tier': 'strong', 'has_5777_natural': True, 'off_peak': 500000, 'on_peak': n(5e5), 'ratio': div(n(5e5), 500000), 'off_skill': 1, 'on_skill': 1,
                                        'off_attack_peak': 25819, 'on_attack_peak': 34860, **panel, **base}]}
        b = lambda suite, diff, case, focus, floor, dpt, **kw: {
            'suite': suite, 'diff': diff, 'case': case, 'focus': focus, 'floor': floor, 'line': SPEC.B_LINES[sd - 1], 'won': diff == 'lianyu', 'lost': False, 'turns': 10 + sd, 'hp0': 7344000, 'left': 0.0, 'deaths': 0,
            'focus_dpt': n(dpt), 'team_dpt': n(200000), 'heal_per_turn': 100, 'lifesteal_per_turn': 30, 'lifesteal_raw_per_turn': 30, 'shield_turns': 3, 'self_team_shield_turns': 4, 'total_shield_turns': 9,
            'native_shield_turns': 8, 'max_shield': 900, 'max_total_shield': 1900, 'shield_sources': {'tusu.body': {'turns': 3, 'max': 900}}, 'back': 0, 'acts': {str(focus or 1): 9}, 'casts': {'1:1': 9}, 'ms': 900, 'split': split(diff == 'lianyu', 10 * sd, 6 if sd == 1 else 3), **base, **kw}
        out['B'][sd] = {'group': 'B', **head, 'rows': [
            b('rep', 'lianyu', 'a168', 168, 28, 120000), b('rep', 'lianyu', 'a171', 171, 28, 90000 if sd == 1 else 150000), b('t945', 'jiusi', 't945_j_t0', 0, 28, 0), b('shield', 'lianyu', 'sh176', 176, 28, 50000)]
            + [b('nanoha2x2', 'lianyu', 'n108_g1400_500_p%d' % ph, 108, 28, 110000 + ph * 100, grow_mp=1400, grow_hp=500, phoenix_pct=ph, phoenix_turns=10 + sd) for ph in (10, 5)]
            + [b('rune', 'lianyu', 'a168_rw3_%s' % w, 168, 28, 110000 if w == 'on' else 100000, rune=3, rune_on=w == 'on', rune_active=3 if w == 'on' else 0, rune_casts=5, rune_fired={'bite': 4}) for w in ('on', 'off')]}
        ally = lambda case, on, **kw: {'suite': 'ally', 'case': case, 'on_others_dpt': on, 'off_others_dpt': 100000, 'on_team_dpt': n(150000), 'off_team_dpt': 150000, 'ratio': div(on, 100000), 'max_acts': 1, **base, **kw}

        def b3b(aid, pol, metric, on, off, **kw):
            row = {'suite': 'b3b', 'case': 'b3b_%d_%s' % (aid, pol), 'actor': aid, 'pol': pol, 'floor': 28, 'metric': metric, 'on_dpt': 40000, 'off_dpt': 40000, 'on_heal': 9000, 'off_heal': 9000,
                   'on_team_dpt': 90000, 'off_team_dpt': 90000, 'on_taken': 9800, 'off_taken': 10000, 'on_casts': {'1': 9}, 'off_casts': {'1': 9}, 'control_policy': False, 'struck': 31, 'controls': [2, 1], 'lifted': [0, 0],
                   'foe_idle': 0, 'extra_turns': 0, 'trigger_count': 6, 'fired': {'x': 6}, 'team_ratio': 1.0, 'taken_ratio': 0.98, 'ms': 900, 'on_' + metric: on, 'off_' + metric: off, **base, **kw}
            return {**row, 'ratio': div(row['on_' + metric], row['off_' + metric])}
        out['C'][sd] = {'group': 'C', **head, 'rows': [
            ally('nanoha_aura', n(105000), team_ratio=div(n(150000), 150000)), ally('qilin_aura', n(105000), others_mhp_ratio=1.1, ally_has_4892=True),
            b3b(54, 'std', 'dpt', 36000 if sd == 1 else 52000, 40000), b3b(89, 'std', 'heal', n(14000), 10000), b3b(89, 'guard', 'heal', n(16000), 10000, on_dpt=0), b3b(27, 'std', 'dpt', n(44000), 40000),
            b3b(27, 'hold', 'dpt', n(48000), 35000), b3b(39, 'none', 'dpt', 40000, 40000, control_policy=True, trigger_count=0),
            {'suite': 'abyss6', 'case': 'a96_f15_s6187', 'actor': 96, 'floor': 15, 'own_best': 1220, 'own_skill': 8150, 'six_plain': 2370, 'six_best': 4000, 'six_skill': 6187, 'ratio': 3.279, 'plain_ratio': 1.943, **base},
            {'suite': 'aoe3', 'case': 'aoe3_108', 'actor': 108, 'dpt_1': 50000, 'dpt_3': 90000, 'aoe_ratio': 1.8, 'ratio': 1.8, **base}]}

        def d(suite, key, mode, on, off=10000, line=1.15, **kw):
            ratio = div(on, off)
            return {'suite': suite, 'key': key, 'denom_mode': mode, 'on_val': on, 'off_val': off, 'ratio': ratio, 'cap_line': line, 'over_line': ratio > line, 'suggest_mult': div(line, ratio) if ratio > line else 1.0,
                    'plain_on': on, 'plain_off': 5000, 'plain_ratio': div(on, 5000), **base, **kw}
        book = {'best_skills': {}, 'book_skills': {}}
        out['D'][sd] = {'group': 'D', **head, 'plain_check': {'key': 'weapon:1246', 'on': 4565, 'plain': 4565}, 'rows': [
            d('t962', 'a506_s459_1foe', 'vs_best_dpt', n(50000), skill=459, actor=20, foes=1, **book), d('t941', 'weapon:1539', 'peer_median', 11400 if sd == 1 else 12200, lv=45, peers=2, main='atk', peer_vals={'weapon:1': 9000, 'weapon:2': 11000}),
            d('abyss28', 'weapon:1870', 'peer_median', n(9000), 10000, 1.05, weapon_id=1870, mat_mode=False, peers=3, main='atk', peer_vals={'weapon:1': 9000, 'weapon:2': 10000, 'weapon:3': 11000}), d('t943', 'weapon:1708', 't943_switch', n(10100), element=2),
            d('special', 'pill_wandao_iv', 'pill_on_vs_off', n(11000), skill=5094), d('special', 'skill_1888_dot', 'vs_best_dpt', n(9000), skill=1888),
            d('special', 'w21_yufeng', 'weak_affix_skill', n(10000), actor=21, affix='w21', skill=4507, agi=500, mat=700), d('special', 'w48_ranxue', 'weak_affix_cycle', n(10000), actor=48, affix='w48', detonated=2),
            d('special', 'abyss_w3_mofeng', 'same_weapon_no_effect', n(9000), line=1.25, weapon_id=1870, actor=3, skills=[1, 2], triggers=4, triggers_extra3=4, turns=12),
            d('special', 'abyss_w3_dragon_bite', 'same_weapon_no_effect', n(9000), line=1.25, weapon_id=1860, bite_to_self_ratio=0.2, bite_of_cap_base=0.2, bite_worst=0.2, clash_max=1.3, bite_off=0,
              mates_to_self_ratio=3.0, field=[9, 168]),
            d('special', 'abyss_w3_aegis', 'aegis_cap_limit', 2, 2, 1.0, weapon_id=1867, aegis_saves=2, max_per_actor=1, saves_by_actor={'1': 1, '120': 1}, plain_off=2, plain_ratio=1.0),
            d('special', 'calamity_cap_1foe', 'after_vs_before_cap', n(10000), skill=939, foes=1, eff_raw=2.0, cap_lim=3.0, after_mult=1.3, before_mult=1.2, cap_diff_pct=1.0),
            d('special', 'xiaoqing_6126_1foe', 'vs_best_dpt', n(9000), actor=58, skill=6126, foes=1, passive=6132, **book)]}
    return stood(out)


CREW = list(range(1, 200))   # 那一场上的人；要考「人对不对」的用例自己写名单


def stand(f, **kw):
    out = {'f': f, 'place': f, 'map': SPEC.STAND_MAP[f], 'resist': f, 'alien': [[1, 'zhongyan']] if 6 <= f <= 33 else [], 'grow': True, 'goods': 'off', 'given': False, 'lead': 'on', 'lv': SPEC.level_cap(f), 'gear_lv': SPEC.gear_cap(f),
           'prog': f, 'squad': 'first', 'supply': 'none', 'line': 'war', 'troop': 2, 'who': CREW, **kw}
    at = 36 if out['squad'] == 'grad' else out['prog']
    return {'lv_cap': SPEC.level_cap(at), 'gear_cap': SPEC.gear_cap(at), **out}


def stood(docs):
    """每一行补上站位：A 站 36 层单人，光环、三敌站 31 层，D 是装备对照的固定队，其余照行里写的层。"""
    for g, by_seed in docs.items():
        for doc in by_seed.values():
            for v in doc.values():
                for row in v if isinstance(v, list) else []:
                    if isinstance(row, dict) and 'seed' in row:
                        row['stand'] = stand(36, lead='off', who=[row['actor']]) if g == 'A' else stand(row.get('floor') or 31, line=row.get('line', 'war'), squad='fixed' if g == 'D' else 'first')
    return docs


def bare(docs):
    """旧表的样子：没有站位。"""
    for by_seed in docs.values():
        for doc in by_seed.values():
            for v in doc.values():
                for row in v if isinstance(v, list) else []:
                    if isinstance(row, dict):
                        for k in ('stand', 'split', *SPEC.A_NEW):
                            row.pop(k, None)
    return docs


def manifest(k=0.5):
    """这份小数据该有哪些行：行号照汇总自己的写法另手写一遍，不从数据里反推。"""
    ids = {'A': ['actor:%d' % a for a in TIERS], 'A_tanjiro': ['tanjiro:sun'], 'A_fukong': ['actor:181:fukong_base:relic'], 'A_nanoha': ['nanoha:1400/500:ph10'],
           'A_t898': ['t898:1:3684'], 'A_5777': ['realm5777:117'],
           'B': ['rep|lianyu|a168@f28', 'rep|lianyu|a171@f28', 't945|jiusi|t945_j_t0@f28', 'shield|lianyu|sh176@f28', 'nanoha2x2|lianyu|n108_g1400_500_p10@f28', 'nanoha2x2|lianyu|n108_g1400_500_p5@f28', 'rune|lianyu|a168_rw3_on@f28', 'rune|lianyu|a168_rw3_off@f28'],
           'C': ['ally:nanoha_aura', 'ally:qilin_aura', 'b3b:b3b_54_std', 'b3b:b3b_89_std', 'b3b:b3b_89_guard', 'b3b:b3b_27_std', 'b3b:b3b_27_hold', 'b3b:b3b_39_none', 'abyss6:a96_f15_s6187', 'aoe3:aoe3_108'],
           'D': ['t962:a506_s459_1foe', 't941:weapon:1539', 'abyss28:weapon:1870', 't943:weapon:1708'] + ['special:' + x for x in (
               'pill_wandao_iv', 'skill_1888_dot', 'w21_yufeng', 'w48_ranxue', 'abyss_w3_mofeng', 'abyss_w3_dragon_bite', 'abyss_w3_aegis', 'calamity_cap_1foe', 'xiaoqing_6126_1foe')]}
    return {'rows': {t: {i: '1-2' for i in v} for t, v in ids.items()}, 'tiers': TIERS, 'support': [], 'stun': [], 'roles': {a: '输出' for a in TIERS}, 'base_damage': k}


def run(docs, jobs_edit=None, drop=(), extra=(), k=0.5):
    with tempfile.TemporaryDirectory() as tmp:
        td, files = Path(tmp), []
        for g, by_seed in docs.items():
            if g in drop:
                continue
            jobs = {}
            for sd, doc in by_seed.items():
                (td / ('s%d.json' % sd)).write_text(json.dumps(doc, ensure_ascii=False))
                jobs['s%d' % sd] = {'seed': sd, **CLOUD.collect(td, 's%d' % sd, 0, '', 1)}
                (td / ('s%d.json' % sd)).unlink()
            if jobs_edit:
                jobs_edit(g, jobs)
            files.append(td / ('merged_%s.json' % g))
            files[-1].write_text(json.dumps({'name': 't-' + g.lower(), 'jobs': jobs}))
        (td / 'plan.json').write_text(json.dumps(manifest(k)))
        p = subprocess.run([sys.executable, str(HERE / '重量汇总.py'), '--plan', str(td / 'plan.json'), '--out-md', str(td / 'o.md'), '--out-json', str(td / 'o.json'), *extra, *map(str, files)], capture_output=True, text=True)
        assert (td / 'o.json').is_file(), '脚本崩了：' + p.stderr[-600:]
        return p.returncode, json.loads((td / 'o.json').read_text()), (td / 'o.md').read_text()




def each(docs, g, key, want, fn, seeds=(1, 2)):
    """对 g 组 key 表里 want 认的行做 fn（返回 None＝删掉）。"""
    n = 0
    for sd in seeds:
        out = []
        for row in docs[g][sd][key]:
            if want(row):
                n += 1
                row = fn(dict(row))
            if row is not None:
                out.append(row)
        docs[g][sd][key] = out
    assert n, '这条用例没碰到任何行'


def put(**kw):
    return lambda row: {**row, **kw}


PEAKS = ('peak', 'peak_single', 'peak_base', 'peak_with_echo', 'segments')


def scale(x):
    """整行峰值按同一倍数写错单位：行里自己不矛盾，只能靠区间认出来。"""
    more = lambda row: {'cap_peak': row['cap_peak'] * x, 'whole_avg': row['whole_avg'] * x, 'whole_max': row['whole_max'] * x, 'whole_by': {k: [v * x for v in y] for k, y in row['whole_by'].items()}} if 'whole_by' in row else {}
    return lambda row: {**row, **more(row), **{f: None if row[f] is None else [v * x for v in row[f]] if f == 'segments' else row[f] * x for f in PEAKS if f in row}}


gone = lambda row: None
any_row = lambda row: True
actor = lambda a: lambda row: row.get('actor') == a
case = lambda c: lambda row: row.get('case') == c or row.get('key') == c

# (名字, 该点名的那一类, 点名里要出现的字, 怎么弄坏)
BAD = [
    ('A 某人缺一个种子', 'missing_seeds', 'actor:168', lambda d: each(d, 'A', 'rows', actor(168), gone, (2,))),
    ('A 少一个人', 'missing_rows', 'actor:171', lambda d: each(d, 'A', 'rows', actor(171), gone)),
    ('A 全员表是空的', 'missing_rows', 'actor:9', lambda d: each(d, 'A', 'rows', any_row, gone)),
    ('A 炭治郎整条没有', 'missing_rows', 'tanjiro:sun', lambda d: each(d, 'A', 'tanjiro_forms', any_row, gone)),
    ('A 芙空中止', 'aborted_rows', 'fukong_base', lambda d: each(d, 'A', 'fukong_t924', any_row, put(aborted='loop'), (1,))),
    ('A T898 报错', 'error_rows', 't898:1:3684', lambda d: each(d, 'A', 't898_mul_skills', any_row, put(err='no_cast_peak'), (1,))),
    ('A 奈叶峰值缺种子', 'missing_seeds', 'nanoha:1400', lambda d: each(d, 'A', 'nanoha_2x2', any_row, gone, (2,))),
    ('A 5777 少一人', 'missing_rows', 'realm5777:117', lambda d: each(d, 'A', 'realm_5777', any_row, gone)),
    ('A 同一人喂两遍', 'duplicate_rows', 'actor:168', lambda d: d['A'][1]['rows'].append(dict(d['A'][1]['rows'][0], actor=168))),
    ('A 峰值全 0', 'bad_values', 'actor:9', lambda d: each(d, 'A', 'rows', any_row, put(peak=0))),
    ('A 峰值是负数', 'bad_values', 'actor:9', lambda d: each(d, 'A', 'rows', actor(9), put(peak=-5), (1,))),
    ('A 峰值是 NaN', 'bad_values', 'actor:9', lambda d: each(d, 'A', 'rows', actor(9), put(peak=float('nan')), (1,))),
    ('A 峰值是字符串', 'bad_values', 'actor:9', lambda d: each(d, 'A', 'rows', actor(9), put(peak='388000'), (1,))),
    ('A 普攻字段整列没有', 'bad_values', 'attack_peak', lambda d: each(d, 'A', 'rows', any_row, lambda r: {k: v for k, v in r.items() if k != 'attack_peak'})),
    ('B 站错一层', 'bad_values', '实际站在 27 层', lambda d: each(d, 'B', 'rows', case('a168'), put(stand=stand(27)), (1,))),
    ('B 没有地图', 'bad_values', '没写站在哪层', lambda d: each(d, 'B', 'rows', case('a168'), put(stand=stand(28, map=0)), (1,))),
    ('B 天平货口径混了', 'bad_values', '天平货口径是 on', lambda d: each(d, 'B', 'rows', case('a168'), put(stand=stand(28, goods='on')), (1,))),
    ('B 领袖技口径写错', 'bad_values', '领袖技口径写的是', lambda d: each(d, 'B', 'rows', case('a168'), put(stand=stand(28, lead='yes')), (1,))),
    ('A 单人台没关领袖技', 'bad_values', 'A 组是单人台', lambda d: each(d, 'A', 'rows', actor(9), put(stand=stand(36, who=[9])), (1,))),
    ('无限补给混进基线', 'bad_values', '无限补给', lambda d: each(d, 'B', 'rows', case('a168'), lambda r: {**r, 'stand': {**r['stand'], 'supply': 'free'}}, (1,))),
    ('B 没有分账', 'bad_values', 'split', lambda d: each(d, 'B', 'rows', case('a168'), lambda r: {k: v for k, v in r.items() if k != 'split'}, (1,))),
    ('分账掉血加不起来', 'bad_values', '分账自己对得上', lambda d: each(d, 'B', 'rows', case('a168'), lambda r: {**r, 'split': {**r['split'], 'foe': {**r['split']['foe'], 'bal': 5000}}}, (1,))),
    ('减益在场次数超过首领该行动的次数', 'bad_values', '分账自己对得上', lambda d: each(d, 'B', 'rows', case('a168'), lambda r: {**r, 'split': split(True, 5, 6)}, (1,))),
    ('A 删掉站位', 'bad_values', '没写站在哪层', lambda d: each(d, 'A', 'rows', actor(9), lambda r: {k: v for k, v in r.items() if k != 'stand'}, (1,))),
    ('A 图不存在', 'bad_values', '36 层该站 158 号图', lambda d: each(d, 'A', 'rows', actor(9), put(stand=stand(36, map=9999, lead='off', who=[9])), (1,))),
    ('A 站在别的层', 'bad_values', '实际站在 31 层', lambda d: each(d, 'A', 'rows', actor(9), put(stand=stand(31, lead='off', who=[9])), (1,))),
    ('A 抗性按别的层', 'bad_values', '抗性按 30 层算', lambda d: each(d, 'A', 'rows', actor(9), put(stand=stand(36, resist=30, lead='off', who=[9])), (1,))),
    ('B 点名别的图', 'bad_values', '不该自己点名图', lambda d: each(d, 'B', 'rows', case('a168'), put(stand=stand(28, map=9999, given=True)), (1,))),
    ('B 异化没写', 'bad_values', '站位缺了 alien', lambda d: each(d, 'B', 'rows', case('a168'), put(stand={k: v for k, v in stand(28).items() if k != 'alien'}), (1,))),
    ('B 等级越过这层上限', 'bad_values', '超过首次到层的上限 70', lambda d: each(d, 'B', 'rows', case('a168'), put(stand=stand(28, lv=75)), (1,))),
    ('B 毕业队混进首次到层', 'bad_values', '队型不对：该是首次到层，写的是毕业队', lambda d: each(d, 'B', 'rows', case('a168'), put(stand=stand(28, lv=81, prog=36, squad='grad')), (1,))),
    ('C 光环站错层', 'bad_values', '实际站在 28 层', lambda d: each(d, 'C', 'rows', case('nanoha_aura'), put(stand=stand(28)), (1,))),
    ('B 旧站法的对照数', 'bad_values', '没写站在哪层', lambda d: each(d, 'B', 'rows', case('a168'), put(stand={'legacy': True}), (1,))),
    # 小o 返修 1 核查的反例：真结果只改一栏
    ('小o 站位抹掉成长', 'bad_values', '首领：成长 False', lambda d: each(d, 'B', 'rows', case('a168'), put(stand=stand(28, grow=False)), (1,))),
    ('小o 站位抹掉异化', 'bad_values', '异化 []', lambda d: each(d, 'B', 'rows', case('a168'), put(stand=stand(28, alien=[])), (1,))),
    ('小o 站位里的线改掉', 'bad_values', '行里写 war 线，实际是 death 线', lambda d: each(d, 'B', 'rows', case('a168'), put(stand=stand(28, line='death')), (1,))),
    ('小o 行和站位的线一起改掉', 'bad_values', '种子 1 该是 war 线', lambda d: each(d, 'B', 'rows', case('a168'), put(line='death', stand=stand(28, line='death')), (1,))),
    ('小o 站位没有领袖技那栏', 'bad_values', '站位缺了 lead', lambda d: each(d, 'B', 'rows', case('a168'), put(stand={k: v for k, v in stand(28).items() if k != 'lead'}), (1,))),
    ('小o 28 层写成进度 29、等级 75', 'bad_values', '队型不对', lambda d: each(d, 'B', 'rows', case('a168'), put(stand=stand(28, prog=29, lv=75)), (1,))),
    ('小o 装备超过这层', 'bad_values', '超过首次到层的上限', lambda d: each(d, 'B', 'rows', case('a168'), put(stand=stand(28, gear_lv=75)), (1,))),
    ('小o 台子把上限写宽', 'bad_values', '台子认的上限是 81 级', lambda d: each(d, 'B', 'rows', case('a168'), put(stand=stand(28, lv=81, lv_cap=81)), (1,))),
    ('小o 毕业队写成首次到层', 'bad_values', '队型不对', lambda d: each(d, 'B', 'rows', case('a168'), put(floor=35, stand=stand(35, prog=36)), (1,))),
    ('小o 同一份站位写给整批人', 'bad_values', '写的是 9 号的数，那一场上的是 [1]', lambda d: each(d, 'A', 'rows', actor(9), put(stand=stand(36, lead='off', who=[1])), (1,))),
    ('小o 硬放的招当了判线基线', 'bad_values', '对不上', lambda d: each(d, 'A', 'rows', actor(9), put(forced=True), (1,))),
    ('小o 一行里另一场站错层', 'bad_values', '实际站在 31 层', lambda d: each(d, 'A', 'rows', actor(9), put(stands=[stand(31, lead='off', who=[9])]), (1,))),
    ('A 回响是 null', 'bad_values', 'echo_phys_pct', lambda d: each(d, 'A', 'rows', actor(9), put(echo_phys_pct=None))),
    ('A 单行写成等效万', 'unit_suspect_rows', 'actor:168', lambda d: each(d, 'A', 'rows', actor(168), scale(1 / 4000), (1,))),
    ('A 一人两个种子都写成等效万', 'unit_suspect_rows', 'actor:9', lambda d: each(d, 'A', 'rows', actor(9), scale(1 / 4000))),
    ('A 一人一个种子小 10 倍', 'unit_suspect_rows', 'actor:9', lambda d: each(d, 'A', 'rows', actor(9), scale(0.1), (1,))),
    ('A 整组小 10 倍', 'unit_suspect_rows', 'tier:super', lambda d: each(d, 'A', 'rows', any_row, scale(0.1))),
    ('A 整组大 4 倍', 'unit_suspect_rows', 'tier:super', lambda d: each(d, 'A', 'rows', any_row, scale(4))),
    ('A 档位是中文，收数后没了', 'tier_problems', '168', lambda d: each(d, 'A', 'rows', actor(168), put(tier='超强者'))),
    ('A 两个种子档位不同', 'tier_problems', '168', lambda d: each(d, 'A', 'rows', actor(168), put(tier='weak'), (2,))),
    ('A 不在名单里的人', 'unknown_rows', 'actor:999', lambda d: d['A'][1]['rows'].append(dict(d['A'][1]['rows'][0], actor=999))),
    ('B 某代表人整条没有', 'missing_rows', 'rep|lianyu|a171@f28', lambda d: each(d, 'B', 'rows', case('a171'), gone)),
    ('B 九死整格没有', 'missing_rows', 't945|jiusi', lambda d: each(d, 'B', 'rows', case('t945_j_t0'), gone)),
    ('B 中止', 'aborted_rows', 'a168', lambda d: each(d, 'B', 'rows', case('a168'), put(aborted='turn_cap'), (1,))),
    ('B 某人伤害全 0', 'bad_values', 'a168', lambda d: each(d, 'B', 'rows', case('a168'), put(focus_dpt=0))),
    ('B 全队伤害是 0', 'bad_values', 't945_j_t0', lambda d: each(d, 'B', 'rows', case('t945_j_t0'), put(team_dpt=0), (1,))),
    ('B 护盾专项全队没伤害', 'bad_values', 'sh176', lambda d: each(d, 'B', 'rows', case('sh176'), put(team_dpt=0))),
    ('B 奈叶凤霞两格一样', 'nanoha_identical', '1400', lambda d: each(d, 'B', 'rows', lambda r: r['suite'] == 'nanoha2x2', put(focus_dpt=100000))),
    ('C 批 3B 少一人', 'missing_rows', 'b3b_54_std', lambda d: each(d, 'C', 'rows', case('b3b_54_std'), gone)),
    ('C 倍率为空又没写报错', 'bad_values', 'b3b_54_std', lambda d: each(d, 'C', 'rows', case('b3b_54_std'), put(ratio=None))),
    ('C 没触发', 'error_rows', 'no_trigger', lambda d: each(d, 'C', 'rows', case('b3b_54_std'), put(ratio=None, err='b3b_no_trigger:54:std'))),
    ('D 某件整条没有', 'missing_rows', 'weapon:1539', lambda d: each(d, 'D', 'rows', case('weapon:1539'), gone)),
    ('D 没有倍率', 'bad_values', 'a506', lambda d: each(d, 'D', 'rows', case('a506_s459_1foe'), lambda r: {k: v for k, v in r.items() if k != 'ratio'})),
    ('D 倍率全 0', 'bad_values', 'a506', lambda d: each(d, 'D', 'rows', any_row, put(ratio=0))),
    ('D 倍率是负数', 'bad_values', 'a506', lambda d: each(d, 'D', 'rows', any_row, put(ratio=-1.2))),
    ('D 倍率是无穷大', 'bad_values', 'a506', lambda d: each(d, 'D', 'rows', any_row, put(ratio=float('inf')))),
    ('没有门禁记录', 'no_preflight', '"B"', lambda d: d['B'][1].pop('preflight')),
    ('带放行参数', 'pre_merge_allowed', '"A"', lambda d: d['A'][1].update(preflight={**PF, 'allow_pre_merge': True})),
    # 小A 返修 2 核查自造的 10 种（P1-10）
    ('小A1 门禁没过却没写缺什么', 'preflight_failed', '"A"', lambda d: d['A'][1].update(preflight={**PF, 'ok': False})),
    ('小A2 B 单种子本人伤害是负数', 'bad_values', 'focus_dpt', lambda d: each(d, 'B', 'rows', case('a168'), put(focus_dpt=-50000), (1,))),
    ('小A3 B 单种子本人伤害是字符串', 'bad_values', 'focus_dpt', lambda d: each(d, 'B', 'rows', case('a168'), put(focus_dpt='bad'), (1,))),
    ('小A4 A 攻速是 0', 'bad_values', 'attack_speed_pct', lambda d: each(d, 'A', 'rows', actor(168), put(attack_speed_pct=0.0), (1,))),
    ('小A5 A 单行种子是字符串', 'bad_values', 'seed', lambda d: each(d, 'A', 'rows', actor(168), put(seed='1'), (1,))),
    ('小A6 A 峰值是真假', 'bad_values', 'peak', lambda d: each(d, 'A', 'rows', actor(168), put(peak=True), (1,))),
    ('小A7 B 吸血是负数', 'bad_values', 'lifesteal_per_turn', lambda d: each(d, 'B', 'rows', case('a168'), put(lifesteal_per_turn=-10), (1,))),
    ('小A8 D 白板倍率是负数、倍率和两个数对不上', 'bad_values', 'plain_ratio', lambda d: each(d, 'D', 'rows', case('weapon:1539'), put(plain_ratio=-3.0, on_val=90000, off_val=10000, ratio=1.0), (1,))),
    ('小A9 奈叶两格本人一样、只有全队差 1', 'nanoha_identical', '100000', lambda d: each(d, 'B', 'rows', lambda r: r['suite'] == 'nanoha2x2', lambda r: {**r, 'focus_dpt': 100000, 'team_dpt': 200000 + (r['phoenix_pct'] == 5)})),
    ('小A10 C 全队倍率是负数', 'bad_values', 'team_ratio', lambda d: each(d, 'C', 'rows', case('b3b_54_std'), put(team_ratio=-1.5), (1,))),
    ('门禁写着过了、明细里有一项没过', 'preflight_failed', 't978_echo', lambda d: d['C'][1].update(preflight={**PF, 'details': {'t978_echo': False}})),
    ('A 台子的全员名单和清单差一对', 'tier_problems', '141', lambda d: d['A'][1]['roster'].update({'141': d['A'][1]['roster'].pop('9')})),
    ('A 没带全员名单', 'tier_problems', 'roster', lambda d: d['A'][2].pop('roster')),
    ('D 白板自查没过', 'bad_values', 'plain_check', lambda d: d['D'][1].update(plain_check={'on': 4565, 'plain': 3000})),
    ('D 没做白板自查', 'bad_values', 'plain_check', lambda d: d['D'][1].pop('plain_check')),
    ('行的种子和整份的不一样', 'bad_values', 'seed', lambda d: d['C'][1].update(seed=2)),
    ('D 两个种子的线不一样', 'bad_values', 'cap_line', lambda d: each(d, 'D', 'rows', case('w21_yufeng'), put(cap_line=9.0), (2,))),
    ('整张表不是列', 'bad_values', 'rows', lambda d: d['C'][1].update(rows=5)),
    ('表里混进一个不是行的东西', 'bad_values', '不是一行', lambda d: d['C'][1]['rows'].append(7)),
    # 小A 返修 3 核查自造的 9 种（P2-16）
    ('小A11 门禁明细是空的', 'preflight_failed', 't718_hubris', lambda d: d['A'][1].update(preflight={**PF, 'details': {}})),
    ('小A12 5777 档位和名单不一样', 'tier_problems', '117', lambda d: each(d, 'A', 'realm_5777', any_row, put(tier='weak'))),
    ('小A13 赢了首领还剩八成血', 'bad_values', '赢了首领', lambda d: each(d, 'B', 'rows', case('a168'), put(left=0.8), (1,))),
    ('小A14 自己的盾比合计还高', 'bad_values', '自己的盾', lambda d: each(d, 'B', 'rows', case('a168'), put(max_shield=5000), (1,))),
    ('小A20 只有装备盾却算成自己的盾', 'bad_values', '有盾量就有回合', lambda d: each(d, 'B', 'rows', case('a168'), put(shield_sources={'abyss.aegis': {'turns': 9, 'max': 3000}}, shield_turns=0, self_team_shield_turns=0, max_shield=3000), (1,))),
    ('装备盾加进了自己盾的量', 'bad_values', '各来源最大盾', lambda d: each(d, 'B', 'rows', case('a168'), put(shield_sources={'tusu.body': {'turns': 3, 'max': 900}, 'abyss.aegis': {'turns': 9, 'max': 3000}}, max_shield=3900), (1,))),
    ('A 只有总峰值少写一个零', 'bad_values', '各段之和', lambda d: each(d, 'A', 'rows', actor(9), lambda r: {**r, 'peak': r['peak'] / 10, 'peak_single': r['peak'] / 10, 'peak_with_echo': r['peak'] / 10})),
    ('A 单段写成等效万、峰值没动', 'bad_values', '各段之和', lambda d: each(d, 'A', 'rows', actor(9), lambda r: {**r, 'segments': [v / 4000 for v in r['segments']]})),
    ('小A15 三个队友比全队还高', 'bad_values', '三个队友', lambda d: each(d, 'C', 'rows', case('nanoha_aura'), put(on_others_dpt=200000, off_others_dpt=100000, ratio=2.0), (1,))),
    ('小A16 迪昂写成看治疗', 'bad_values', '只有虎姐', lambda d: each(d, 'C', 'rows', case('b3b_54_std'), put(metric='heal', ratio=1.0))),
    ('小A17 炭治郎峰值写成万', 'unit_suspect_rows', 'tanjiro:sun', lambda d: each(d, 'A', 'tanjiro_forms', any_row, put(peak=125))),
    ('小A18 苍穹救了 5 次没报错', 'bad_values', '苍穹', lambda d: each(d, 'D', 'rows', case('abyss_w3_aegis'), put(aegis_saves=5, max_per_actor=3), (1,))),
    ('B 护盾来源表里面不是量', 'bad_values', '自己的盾', lambda d: each(d, 'B', 'rows', case('a168'), put(shield_sources={'x': 3}), (1,))),
    ('小A19 出手次数是负数', 'bad_values', 'acts', lambda d: each(d, 'B', 'rows', case('a168'), put(acts={'1': -5}), (1,))),
    ('前置字段缺失', 'preflight_missing', 't978_echo_split_missing', lambda d: d['A'][1].update(pre_merge_missing=['t978_echo_split_missing'])),
]


def test_immune_zero():
    """两边都是 0：首领真免疫才单列、不进中位；没免疫、招式查不到、只有一边是 0、别的字段坏了，都照旧报。"""
    zero = put(on_dpt=0, off_dpt=0, ratio=0.0, on_casts={'7001': 4}, off_casts={'7001': 4, '7002': 8})
    facts = {'floor': 28, 'immune': {'1': [8], '2': [5]}, 'elements': {'54': {'7001': [8], '7002': [8], '1': []}}}

    def go(facts, fn=lambda row: row, sd=1):
        docs = bundle()
        each(docs, 'C', 'rows', case('b3b_54_std'), lambda row: fn(zero(row)), (sd,))
        with tempfile.TemporaryDirectory() as tmp:
            (Path(tmp) / 'i.json').write_text(json.dumps(facts))
            return run(docs, extra=('--immune', str(Path(tmp) / 'i.json')))
    rc, res, md = go(facts)
    got = next(r for r in res['group_c_summary'] if r['case'] == 'b3b_54_std')
    assert rc == 0 and [(x['actor'], x['seed'], x['immune']) for x in res['immune_rows']] == [(54, 1, [8])], res['anomalies']['bad_values']
    assert got['n_seeds'] == 1 and got['ratio_seeds'] == [1.3] and '属性全免疫，不可比' in md and '只剩 1 个有效种子' in md
    bad = [
        ('两边都是 0 但没免疫', facts, lambda row: row, 2),
        ('一边 0 一边不是 0', facts, put(on_dpt=300), 1),
        ('另一边 0', facts, put(off_dpt=300), 1),
        ('免疫表没有', {}, lambda row: row, 1),
        ('放过的招查不到属性', facts, put(on_casts={'7003': 4}), 1),
        ('放过没有属性的招', facts, put(on_casts={'1': 4}), 1),
        ('一招都没放', facts, put(on_casts={}, off_casts={}), 1),
        ('楼层对不上', {**facts, 'floor': 31}, lambda row: row, 1),
        ('真免疫但别的字段坏了', facts, put(team_ratio=-1.5), 1),
        ('戴的那侧没有出招记录', facts, put(on_casts={}), 1),
        ('不戴那侧没有出招记录', facts, put(off_casts={}), 1),
        ('次数都是 0', facts, put(on_casts={'7001': 0}, off_casts={'7001': 0}), 1),
        ('只有一招次数是 0', facts, put(off_casts={'7001': 4, '7002': 0}), 1),
        ('次数是半次', facts, put(on_casts={'7001': 0.5}), 1),
        ('次数是真假', facts, put(on_casts={'7001': True}), 1),
        ('次数是负的', facts, put(on_casts={'7001': -1}), 1),
        ('混进一招首领不免疫的', {**facts, 'elements': {'54': {'7001': [8], '7002': [5]}}}, lambda row: row, 1),
        ('一招有两种属性、只免疫一种', {**facts, 'elements': {'54': {'7001': [8], '7002': [8, 5]}}}, lambda row: row, 1),
    ]
    for name, f, fn, sd in bad:
        rc, res, _ = go(f, fn, sd)
        assert rc == 1 and not res['immune_rows'] and 'b3b_54_std' in json.dumps(res['anomalies']['bad_values']), name + '：放行了'
    docs = bundle()  # 中止的场不算免疫。收数那一步会把整条作业判失败，这里直接喂汇总，看汇总自己拦不拦
    each(docs, 'C', 'rows', case('b3b_54_std'), lambda row: {**zero(row), 'aborted': '超时'}, (1,))
    only_c = {**json.loads(json.dumps(manifest())), 'rows': {'C': manifest()['rows']['C']}}
    res = SUM.aggregate([('C:s%d' % sd, doc) for sd, doc in docs['C'].items()], [], only_c, immune_facts=facts)
    assert not res['ok'] and not res['immune_rows'] and res['anomalies']['aborted_rows'] and res['anomalies']['bad_values'], '中止的行当成免疫放行了'
    # 种子全被剔光：一个有效数都没有，不许当成量过
    docs = bundle()
    each(docs, 'C', 'rows', case('b3b_54_std'), zero)
    both = {**facts, 'immune': {'1': [8], '2': [8]}}
    res = SUM.aggregate([('C:s%d' % sd, CLOUD.clean(doc)) for sd, doc in docs['C'].items()], [], only_c, immune_facts=both)
    assert len(res['immune_rows']) == 2 and not res['ok'] and '剔光' in json.dumps(res['anomalies']['bad_values'], ensure_ascii=False)
    print('PASS 属性全免疫单列，%d 种像免疫的坏行照报，全剔光不算量过' % (len(bad) + 1))


def test_peers():
    """比同类：双数取中间两件平均、每件都存；没有同类不可比；老行没存同类的数，标待重算，都不判超线。"""
    ledger = lambda docs: {x['key']: x for x in judge(docs, json.loads(json.dumps(manifest())))['over_line_ledger']}
    x = ledger(bundle())['weapon:1539']
    assert x['peer_basis'] == 'peer' and x['over_line'] and x['over_by'] == round(x['ratio_median'] / 1.15 - 1, 3) and x['peer_vals'][1] == {'weapon:1': 9000, 'weapon:2': 11000}
    docs = bundle()  # 旧台子取靠上那件（11000）当中位：点出来
    each(docs, 'D', 'rows', case('weapon:1539'), lambda r: {**r, 'off_val': 11000, 'ratio': round(r['on_val'] / 11000, 3), 'over_line': False, 'suggest_mult': 1.0})
    assert '分母＝每件同类的中位' in json.dumps(judge(docs, json.loads(json.dumps(manifest())))['anomalies']['bad_values'], ensure_ascii=False)
    none = put(denom_mode='no_peer', peers=0, peer_vals={}, off_val=None, ratio=None, over_line=False, suggest_mult=1.0)
    docs = bundle()
    each(docs, 'D', 'rows', case('weapon:1539'), none)
    res = judge(docs, json.loads(json.dumps(manifest())))
    x = next(r for r in res['over_line_ledger'] if r['key'] == 'weapon:1539')
    assert res['ok'] and x['over_line'] is None and x['peer_basis'] == 'none' and '没有同类，不可比' in SUM.render_md(res)
    for name, fn in (('没同类却写了倍率', put(ratio=1.2)), ('没同类却判了超线', put(over_line=True)), ('没同类却说有 3 件', put(peers=3)), ('没写主攻', lambda r: {k: v for k, v in r.items() if k != 'main'})):
        docs = bundle()
        each(docs, 'D', 'rows', case('weapon:1539'), lambda r: fn(none(r)))
        assert not judge(docs, json.loads(json.dumps(manifest())))['ok'], name
    docs = bundle()
    each(docs, 'D', 'rows', case('weapon:1539'), lambda r: {k: v for k, v in r.items() if k not in ('main', 'peer_vals')})
    res = judge(docs, json.loads(json.dumps(manifest())))
    x = next(r for r in res['over_line_ledger'] if r['key'] == 'weapon:1539')
    assert res['ok'] and x['over_line'] is None and x['peer_basis'] == 'stale' and '旧分母，待重算' in SUM.render_md(res)
    assert not any(b['key'] == 'weapon:1539' for b in res['borderline_need_more_seeds']['group_d'])
    print('PASS 同类中位、没有同类、旧分母')


def test_wrong_scene():
    """T1017 之前站错层的行：不进 T608、T594、辅助表；带 stand 的新行照用。碰线分里外；越线证据稳不稳。"""
    man = json.loads(json.dumps(manifest()))
    docs = bare(bundle())
    res = judge(docs, man, True)
    assert not judge(docs, man)['ok'] and not judge(bundle(), man, True)['ok']   # 新旧表谁也不许混进谁
    t = res['for_t608_foe_tune']
    assert res['ok'] and 'nanoha2x2|lianyu|28' not in t['boss_by_cell'] and res['for_t594_six_dim'].get('108', {}).get('boss_dpt_median') is None
    assert {(x['table'], x['suite'], x['floor'], x['rows']) for x in t['excluded']} == {('B', 'nanoha2x2', 28, 4), ('C', 'ally', 31, 4), ('C', 'aoe3', 31, 2)}
    assert t['boss_by_line'] and sum(x['n'] for k, x in t['boss_by_line'].items() if k.startswith('rep|')) == t['boss_by_cell']['rep|lianyu|28']['n']
    each(docs, 'B', 'rows', case('a168'), put(floor=31))
    man['rows']['B'] = {k.replace('a168@f28', 'a168@f31'): v for k, v in man['rows']['B'].items()}
    res = judge(docs, man, True)
    assert 'rep|lianyu|31' not in res['for_t608_foe_tune']['boss_by_cell'] and res['for_t594_six_dim']['168']['boss_dpt_median'] is None and '站错了层' in SUM.render_md(res)
    row = {'suite': 'rep', 'focus': 168, 'floor': 31}
    assert SUM.wrong_scene('B', row) and not SUM.wrong_scene('B', {**row, 'stand': {'f': 31}}) and not SUM.wrong_scene('B', {**row, 'floor': 28}) and SUM.wrong_scene('B', {**row, 'floor': 28, 'focus': 167})
    assert not SUM.wrong_scene('B', {**row, 'floor': 36, 'focus': 167})
    assert SUM.median_range(range(1, 11)) == (2, 9, 0.9785) and SUM.median_range([1, 2, 3]) is None
    side = {x['actor']: x['side'] for x in judge(bundle(), json.loads(json.dumps(manifest())))['borderline_need_more_seeds']['group_a']}
    assert set(side.values()) <= {'in', 'out'} and side
    print('PASS 站错层的行剔干净、碰线分里外、中位区间')


def test_t1017_counterexamples():
    """小o 返修 1 核查里要在汇总里算对的几处：没有自然候选、分账只算首领、符文关侧打不出伤害、改招表里的招名、自晕的人不进代表人、行数。"""
    man = json.loads(json.dumps(manifest()))
    plain = judge(bundle(), man)
    assert plain['n_rows'][0] == plain['n_rows'][1] and '收到 %d 行，清单要 %d 行\n' % tuple(plain['n_rows']) in SUM.render_md(plain)
    # 一招都放不出的：没有基线，硬放的只进理论上限，不进中位和判线
    docs = bundle()
    each(docs, 'A', 'rows', actor(9), lambda r: {**r, **{k: None for k in SPEC.BASE_COLS}, 'base_from': 'none', 'cap_peak': 9e6, 'cap_skill': 10723, 'cap_learned': True})
    res = judge(docs, man)
    md = SUM.render_md(res)
    assert res['ok'] and [(o['actor'], o['n']) for o in res['no_base']] == [(9, 2)] and '无可用基线' in md and '疯魔剑阵' in md, res['anomalies']['bad_values']
    assert res['tier_medians']['weak']['n'] == plain['tier_medians']['weak']['n'] - 1 and not any(o['actor'] == 9 for k in ('very_low', 'outliers_band', 'outliers_relative', 'cap_rows') for o in res[k])
    # 分账：召来的从敌倒下、被控、出手都不算到首领头上；疑似即死只提示，不从首领掉血里扣
    sp = split()
    sp['boss']['1:900'] = {'can': 90, 'act': 0, 'lost': 90, 'forced': 0, 'fail': 0, 'took': 0, 'main': False, 'on': {'99': 80}, 'fon': {}}
    sp['kills'].append([3, 20, '1', 72, '1:900', 'q'])
    sp['foe'] = {**sp['foe'], 'q': 1344000}
    x = SPEC.pool_split([{'split': sp}], 168)
    y = SPEC.pool_split([{'split': split()}], 168)
    assert not SPEC.split_problem(sp) and x['add_kills'] == {'1/72/q': 1} and x['suspect'] > 0 and all(x[k] == y[k] for k in ('foe_loss', 'kills', 'boss_can', 'boss_act', 'boss_lost', 'cover')), (x, y)
    for edit in (lambda s: s['seal']['168'].update(mute=99), lambda s: s['seal']['168'].update(cut=99), lambda s: s['foe'].pop('q'), lambda s: s['boss']['0:532'].update(took=99), lambda s: s['boss']['0:532'].pop('main')):
        bad = split()
        edit(bad)
        assert SPEC.split_problem(bad), bad
    # 返修3 P2-4：首领一次没动就倒、从敌先动过，首领照样在账上；没有首领又没写明纯杂兵＝坏数，不许拿从敌顶
    idle = {'can': 0, 'act': 0, 'lost': 0, 'forced': 0, 'fail': 0, 'took': 0, 'main': True, 'on': {}, 'fon': {}}
    add = {**idle, 'can': 1, 'act': 1, 'main': False}
    early = {**split(), 'boss': {'0:532': dict(idle), '1:900': dict(add)}}
    x = SPEC.pool_split([{'split': early}], 168)
    assert not SPEC.split_problem(early) and (x['boss_can'], x['boss_act'], x['add_kills'], x['mob_only'], x['cover']) == (0, 0, {}, 0, {}) and x['kills'] == {'168/3333/n': 1}, x
    lone = {**split(), 'boss': {'1:900': dict(add)}}
    assert '对不上' in SPEC.split_problem(lone) and '行动账里没有它' in SPEC.split_problem({**early, 'boss': {'2:533': dict(idle)}})
    mobs = {**split(), 'boss': {'0:532': dict(add)}, 'mob_only': True}
    x = SPEC.pool_split([{'split': mobs}, {'split': early}], 168)
    assert not SPEC.split_problem(mobs) and (x['mob_only'], x['boss_act']) == (1, 1), x
    # 返修3 P2-2：硬放的不管标成自然还是形态都不收；形态要写明先放了哪几招；绑定队只剩上限照收
    ok_form = {**bundle()['A'][1]['rows'][0], 'base_from': 'form', 'lower_bound': True, 'walk': [10333, 10336]}
    why = lambda row: ''.join(str(x[1]) for x in SPEC.check_row('A', row))
    assert why(ok_form) == '' and '硬放' in why({**ok_form, 'forced': True}) and '硬放' in why({**ok_form, 'base_from': 'natural', 'walk': [1], 'forced': True}) and '先放了哪几招' in why({k: v for k, v in ok_form.items() if k != 'walk'})
    # 符文：关着那几场他没打出伤害，除不出倍率，写明有效几对，不许当 0 或崩
    for seeds, n in (((1,), 1), ((1, 2), 0)):
        docs = bundle()
        each(docs, 'B', 'rows', case('a168_rw3_off'), put(focus_dpt=0), seeds)
        res = judge(docs, {**man, 'support': []})
        pair = SUM.aggregate([('B', docs['B'][1]), ('B2', docs['B'][2])], [], man)['rune_pairs'][0] if not res['rune_pairs'] else res['rune_pairs'][0]
        assert (pair['n'], pair['n_ratio']) == (2, n) and (pair['ratio'] is None) == (n == 0), pair
    # 自晕的人另开一格，同档中位和队友中位照旧
    res = judge(bundle(), {**man, 'stun': [171]})
    cells = res['for_t608_foe_tune']['boss_by_cell']
    assert cells['stun|lianyu|28']['n'] == 2 and cells['rep|lianyu|28']['n'] == 2
    # 等级、装备上限跟游戏的表一致
    assert [SPEC.gear_cap(f) for f in (28, 29, 34, 36)] == [70, 75, 80, 81] and [SPEC.level_cap(f) for f in (28, 36)] == [70, 81]
    print('PASS 没有基线、分账归属、符文有效对数、招名、自晕单列、行数')


def test_bad_data():
    for name, key, word, fn in BAD:
        docs = bundle()
        fn(docs)
        rc, res, md = run(docs)
        hits = json.dumps(res['anomalies'][key], ensure_ascii=False)
        assert rc == 1 and not res['ok'], f'{name}：放行了'
        assert word in hits, f'{name}：{key} 里没点到 {word}：{hits[:300]}'
        assert '数据缺陷' in md
        print('PASS', name)


def values_for(kind, rng, mark):
    """照字段表写的规矩挑坏值，这里另写一遍，不调汇总自己的判断。返回 [(叫什么, 坏值)]"""
    wrong = {'int': '7', 'num': '7', 'str': 7, 'bool': 1, 'dict': [], 'list': {}}[kind]
    out = [('错类型', wrong), ('错类型', [1] if kind != 'list' else 'x')]
    if mark != '?':
        out.append(('空', None))
    if kind in ('int', 'num'):
        out += [('真假', True), ('空串', ''), ('NaN', float('nan')), ('无穷大', float('inf')), ('负无穷', float('-inf'))]
        if rng:
            out.append(('负数', -3))
        if rng and rng != '>=0':
            out.append(('零', 0))
        if '..' in rng:
            out.append(('过大', 999))
        if kind == 'int':
            out.append(('小数', 1.5))
    if kind == 'str' and rng:
        out += [('空串', ''), ('没听过的值', 'zzz')]
    if kind in ('dict', 'list'):
        out += [('里面藏着无穷大', {'x': [float('inf')]} if kind == 'dict' else [float('inf')])]
        if rng:
            out += [('里面有负数', {'1': -5} if kind == 'dict' else [-5]), ('里面深处有负数', {'1': 3, 'x': {'max': -1}} if kind == 'dict' else [1, [-1]]), ('里面有字', {'1': '9'} if kind == 'dict' else ['9'])]
    return out


def judge(docs, man, old=False):
    """不另起进程：收数 → 汇总 → 出报告。"""
    flat = []
    for g, by_seed in docs.items():
        for sd, doc in by_seed.items():
            flat.append(('%s:s%d' % (g, sd), CLOUD.clean(json.loads(json.dumps(doc)))))
    res = SUM.aggregate(flat, [], man, old_stand=old)
    SUM.render_md(res)
    return res


def test_every_field():
    """字段表里每一种行、每一个字段逐个弄坏：都要点到这个字段、判不通过、不崩。再把每一条「对得上」弄成矛盾。"""
    man = json.loads(json.dumps(manifest()))
    # 只喂被弄坏的那一组，清单也只留那一组：四组都算一遍要多花三倍时间，查到的一样多
    clean = {g: json.dumps(v) for g, v in bundle().items()}
    mans = {g: {**man, 'rows': {t: ids for t, ids in man['rows'].items() if SUM.TABLES[t][1] == g}} for g in clean}
    assert all(judge({g: v}, mans[g])['ok'] for g, v in bundle().items())
    where = {}  # (表, 哪种行) → 种子 1 里第一行的位置
    for table, (key, group, _) in SUM.TABLES.items():
        for i, row in enumerate(bundle()[group][1][key]):
            where.setdefault((table, SPEC.kind_of(table, row)), (group, key, i))
    assert set(where) == set(SPEC.SCHEMA), '小数据里缺这几种行：%s' % (set(SPEC.SCHEMA) ^ set(where))
    n = 0

    def expect(at, edit, name, words):
        nonlocal n
        group, key, i = where[at]
        docs = {group: {int(sd): doc for sd, doc in json.loads(clean[group]).items()}}
        row = docs[group][1][key][i]
        edit(row)
        try:
            res = judge(docs, mans[group])
        except Exception as e:
            raise AssertionError('%s %s：汇总崩了 %r' % (at, name, e)) from e
        hits = json.dumps(res['anomalies']['bad_values'], ensure_ascii=False)
        assert not res['ok'] and any(w in hits for w in words), '%s %s：没点到，%s' % (at, name, hits[:300])
        n += 1

    for at, (schema, links) in SPEC.SCHEMA.items():
        for field, (kind, rng, optional, mark) in SPEC.fields_of(schema).items():
            for what, value in values_for(kind, rng, mark):
                expect(at, lambda row: row.__setitem__(field, value), '%s %s' % (field, what), ['"field": "%s"' % field] + (['字段表里没有这种行'] if field in ('suite', 'case', 'key') else []))
            if not optional:
                expect(at, lambda row: row.pop(field), field + ' 没有', ['"field": "%s"' % field] + (['字段表里没有这种行'] if field in ('suite', 'case', 'key') else []))
        expect(at, lambda row: row.__setitem__('zzz_new', 1), '多一个字段', ['zzz_new'])
        for text, _, breaker in links:
            expect(at, lambda row: row.update(breaker(row)), text, [text, '对不上'])
    print('PASS 字段表自动造坏值：%d 种行、%d 处坏值，全部点名，没有崩' % (len(SPEC.SCHEMA), n))
    return n


def test_plan_commands():
    """计划里每条命令真会跑的楼层、人数、行数都等于收表要的；故意少传、多传要当场拦住。"""
    for run in BENCH.PLAN + BENCH.SMOKE:
        line, bad = BENCH.check_command(run, BENCH.cloud_command(run))
        assert not bad, (line, bad)
    rune = next(r for r in BENCH.PLAN if r['name'] == 't1017-rune')
    line, _ = BENCH.check_command(rune, BENCH.cloud_command(rune))
    assert '楼层 28，' in line and '共 864／864 行' in line, line
    keep = dict(BENCH.B_FLOORS)
    BENCH.B_FLOORS.pop('rune')   # 命令和台子参数都不带楼层，就是这次漏传的样子：台子按默认三层跑
    try:
        naked = {k: v for k, v in rune.items() if k != 'floors'}
        _, bad = BENCH.check_command(rune, BENCH.cloud_command(naked))
    finally:
        BENCH.B_FLOORS.update(keep)
    assert len(bad) == 1 and 'B 表多跑 144 行' in bad[0], bad   # ×12 种子＝1728
    stun = next(r for r in BENCH.PLAN if r['name'] == 't1017-stun')
    for wrong, why in (({**stun, 'floors': [28]}, '少跑 5 行'), ({**stun, 'actors': stun['actors'][:4]}, '少跑 2 行'), ({**stun, 'seeds': '1-10'}, '种子 1-10')):
        _, bad = BENCH.check_command(stun, BENCH.cloud_command(wrong))
        assert bad and why in ''.join(bad), (why, bad)
        try:
            BENCH.main(BENCH.shlex.split(BENCH.cloud_command(wrong))[2:])
        except SystemExit as e:
            assert '没有开跑' in str(e), e
        else:
            raise AssertionError('对不上还是开跑了：' + why)
    # 返修4：台子外那几条也真拆一遍（心魔发之前先写 plan.json，曾让第一段整份计划出不来）；下界五人第一段就在首领实战里，三层、12 个种子一格不少
    for o in BENCH.OTHERS:
        assert BENCH.check_other(o)[1] == [], o['name']
    boss = BENCH.build_manifest([r for r in BENCH.PLAN if r['stage'] == 1])['rows']['B']
    assert all(boss.get('rep|lianyu|a%d@f%d' % (a, f)) == '1-12' for a in (175, 176, 177, 181, 182) for f in (28, 31, 36)) and len(boss) == 45 * 3, len(boss)
    old_cmd = BENCH.other_command(next(o for o in BENCH.OTHERS if o['name'] == 't1017-rw-core'))   # 删项前存下的命令
    # 返修3 P3-4：第二段只从选单取：删项、换人后命令、分批、清单一起变；没选的开不了跑
    keep = [list(x) for x in (BENCH.PLAN, BENCH.OTHERS, BENCH.LANES)]
    try:
        BENCH.pick_stage2({'t1017-a8': {'actors': [1, 2]}, 't1017-stun': {}})
        runs = [r for r in BENCH.PLAN if r['stage'] == 2]
        md, man = BENCH.render_plan_md(runs, stage=2), BENCH.build_manifest([r for r in BENCH.PLAN if r['name'] in BENCH.WITH[2]] + runs)
        assert [r['name'] for r in runs] == ['t1017-a8', 't1017-stun'] and '--name t1017-a8 --sub roster --seeds 11-30 --actors 1,2' in md and '--name t1017-b-extra' not in md and '--name t1017-rw-core' not in md
        assert man['rows']['A']['actor:1'] == '1-10,11-30' and man['rows']['A']['actor:175'] == '1-10' and set(man['rows']) == {'A', 'B'} and len(man['rows']['B']) == 10, sorted(man['rows'])
        for argv in (['A', '--cloud', '--name', 't1017-a-special', '--sub', 'fukong'], ['A', '--cloud', '--name', 't1017-a8', '--sub', 'roster', '--seeds', '11-30', '--actors', '175']):
            try:
                BENCH.main(argv)
            except SystemExit as e:
                assert '没有开跑' in str(e), e
            else:
                raise AssertionError('没选的开跑了')
        # 返修4 P3-4：rw-core 的命令直调 云端量数.py，拿删项前存下的那条去跑也要拦，补跑也拦；选上了就不拦
        called, was = [], (CLOUD.save, CLOUD.advance, CLOUD.load)
        sys.modules['重量台子'] = BENCH
        try:
            CLOUD.save = CLOUD.advance = CLOUD.load = lambda *x: called.append(x)
            argv = shlex.split(old_cmd)
            assert argv[1].endswith('云端量数.py') and argv[argv.index('--name') + 1] == 't1017-rw-core', old_cmd
            for args in (argv[2:], ['rerun', 't1017-rw-core']):
                err = io.StringIO()
                with contextlib.redirect_stderr(err), contextlib.redirect_stdout(err):
                    rc = CLOUD.main(args)
                assert rc and '没选进第二段' in err.getvalue() and not called, (args, rc, err.getvalue())
            CLOUD.check_picked('t1017-stun')
            CLOUD.check_picked('t875-peak')
        finally:
            CLOUD.save, CLOUD.advance, CLOUD.load = was
            del sys.modules['重量台子']
        BENCH.PLAN[:], BENCH.OTHERS[:], BENCH.LANES[:] = keep
        BENCH.pick_stage2({'t1017-stun': {}, 't1017-rw-core': {}})
        assert '--name t1017-stun' in BENCH.render_plan_md([r for r in BENCH.PLAN if r['stage'] == 2], stage=2)   # 第一路没选，第二路照样排
        for bad in ({}, {'t1017-a9': {}}, {'t1017-stun': {'actors': [1]}}, {'t1017-a8': {'actors': [99999]}}):
            BENCH.PLAN[:], BENCH.OTHERS[:], BENCH.LANES[:] = keep
            try:
                BENCH.pick_stage2(bad)
            except SystemExit:
                continue
            raise AssertionError('选单写错没拦：%s' % bad)
    finally:
        BENCH.PLAN[:], BENCH.OTHERS[:], BENCH.LANES[:] = keep
        BENCH.STAGE2_OFF.clear()
    print('PASS 计划命令对账 %d 条，漏传楼层／少人／少种子都拦住' % len(BENCH.PLAN + BENCH.SMOKE))


def test_doc_level():
    """整份输出那一层、作业那一层弄坏，也不许崩。"""
    man = json.loads(json.dumps(manifest()))
    n = 0
    for g in 'ABCD':
        for field in ('group', 'preflight', 'pre_merge_missing', 'seed', 'rows', 'roster', 'plain_check'):
            for value in (None, 7, -1, 'x', [], [3], {}, {'ok': 1}, {'ok': True, 'details': 5}, True):
                docs = bundle()
                if field not in docs[g][1] or (field in ('pre_merge_missing',) and not value) or (field == 'seed' and value is None):
                    continue
                docs[g][1][field] = value
                assert not judge(docs, man)['ok'], '%s 组 %s=%r 放行了' % (g, field, value)
                n += 1
    for g in 'ABCD':  # 门禁明细：四组各少一项、各有一项没过，都要点到名
        for key in SPEC.PREFLIGHT_KEYS:
            for details in ({k: True for k in SPEC.PREFLIGHT_KEYS if k != key}, {k: k != key for k in SPEC.PREFLIGHT_KEYS}, {k: None if k == key else True for k in SPEC.PREFLIGHT_KEYS}):
                docs = bundle()
                docs[g][1]['preflight'] = {**PF, 'details': details}
                res = judge(docs, man)
                assert not res['ok'] and any(key in x['failed'] for x in res['anomalies']['preflight_failed']), (g, key, details)
                n += 1
    for table in ('A_tanjiro', 'A_fukong', 'A_nanoha', 'A_t898', 'A_5777'):  # 专项峰值：两头各写错一次单位，一个种子和两个种子都要认出来
        for x in (1 / 4000, 4000):
            for seeds in ((1,), (1, 2)):
                docs = bundle()
                each(docs, 'A', SUM.TABLES[table][0], any_row, lambda r: {**r, **{f: r[f] * x for f in ('peak', 'off_peak', 'on_peak') if f in r}}, seeds)
                res = judge(docs, man)
                assert not res['ok'] and any(u.get('table') == table for u in res['anomalies']['unit_suspect_rows']), (table, x, seeds)
                n += 1
    for table in SUM.TABLES:  # 凡是带档位的表都要和名单对
        if any('tier' in SPEC.fields_of(fields) for (t, _), (fields, _) in SPEC.SCHEMA.items() if t == table):
            for wrong in ('super', 'strong', 'weak'):
                docs = bundle()
                row = docs['A'][1][SUM.TABLES[table][0]][0]
                if row['tier'] != wrong:
                    row['tier'] = wrong
                    assert judge(docs, man)['anomalies']['tier_problems'], (table, wrong)
                    n += 1
    for value in (None, 5, 'x', [], {'ok': 'yes', 'result': 3}, {'ok': True, 'rc': '1', 'errors': 'x', 'result': {'a.json': [1]}}, {'ok': True, 'rc': 0, 'errors': 0, 'result': {'a.json': 'x'}}):
        rc, res, _ = run(bundle(), lambda g, jobs: g == 'B' and jobs.update(s2=value))
        assert rc == 1 and res['anomalies']['failed_jobs'], value
        n += 1
    print('PASS 整份和作业那一层弄坏 %d 处' % n)


def test_line_edge():
    """P3-8：正好压在线上带浮点尾差不算超线，台子、字段表、汇总三处同一个容差；过了容差两边都要认。"""
    man = json.loads(json.dumps(manifest()))
    for ratio, over in ((1.15, False), (1.1500000000000001, False), (1.1500000000000004, False), (1.151, True)):
        docs = bundle()
        each(docs, 'D', 'rows', case('weapon:1539'), put(peer_vals={'weapon:1': 90000, 'weapon:2': 110000}, on_val=round(ratio * 100000), off_val=100000, ratio=ratio, over_line=over, suggest_mult=round(1.15 / ratio, 3) if over else 1.0,
                                                       plain_on=round(ratio * 100000), plain_off=50000, plain_ratio=round(ratio * 2, 3)))
        res = judge(docs, man)
        assert res['ok'], (ratio, res['anomalies']['bad_values'])
        assert [x['over_line'] for x in res['over_line_ledger'] if x['key'] == 'weapon:1539'] == [over], ratio
    print('PASS 压线容差两边一样')


def test_split_jobs():
    """P1-13：人多拆片时每条作业各跑各的，合起来正好一人一次；自己点了 --part 就只有一条。看的是真正交给云端量数的命令。"""
    seen = []
    keep, BENCH.subprocess.call = BENCH.subprocess.call, lambda cmd, **kw: seen.append(cmd) or 0
    try:
        for g, flag, sub, ids in (('A', '--sub', 'roster', list(BENCH.actor_tiers())[:43]), ('B', '--suite', 'rep', list(BENCH.gd_const('t984_group_b_boss.gd', 'REP_ACTORS'))[:20])):
            for part in ('', '0-2'):
                seen.clear()
                argv = [g, '--cloud', '--name', 'x', flag, sub, '--actors', ','.join(map(str, ids)), '--seeds', '11-12'] + (['--part', part] if part else [])
                with contextlib.redirect_stdout(io.StringIO()):
                    assert BENCH.main(argv) == 0
                cmd = seen[0]
                each_parts = [x.partition('=')[2].split(',') for x in cmd if x.startswith('part=')]
                probe = [x for x in cmd[cmd.index('--') + 1:] if x.startswith('--part=')]
                assert len(probe) == 1 and any(x.startswith('--actors=') for x in cmd)
                if part:
                    assert not each_parts and probe == ['--part=0-2']
                    continue
                assert probe == ['--part={part}'] and len(each_parts[0]) > 1
                got = [i for p in each_parts[0] for i in BENCH.run_actors({'subs': [sub], 'actors': ids, 'part': p})]
                assert sorted(got) == sorted(ids)
    finally:
        BENCH.subprocess.call = keep
    for script in ('t984_group_a_probe.gd', 't984_group_b_boss.gd'):  # 台子里不许再写成「点了名就不切片」
        text = (BENCH.VP / script).read_text(encoding='utf-8')
        assert 'if only.is_empty():' not in text and '% int(part[1]) == int(part[0])' in text, script
    print('PASS 补种子拆片不重复')


def test_refill_cap():
    """P3-6：补到 30 个种子还判不准，不再出 31-31 这种命令，写明到上限。"""
    man = json.loads(json.dumps(manifest()))
    docs = bundle()
    row = {(r['case']): r for r in docs['C'][1]['rows']}['b3b_54_std']
    for sd in range(3, 31):
        on = 20000 if sd % 2 else 60000
        docs['C'][sd] = {**docs['C'][1], 'seed': sd, 'rows': [{**row, 'seed': sd, 'on_dpt': on, 'ratio': on / 40000}]}
    man['rows']['C']['b3b:b3b_54_std'] = '1-30'
    res = judge(docs, man)
    assert res['ok'] and res['refill_capped'] == ['b3b:b3b_54_std'] and not any(' C ' in c for c in res['refill_commands']), res['refill_commands']
    assert '已达上限' in SUM.render_md(res)
    print('PASS 补种子到上限就停')


def test_roster():
    """P1-9：全员名单只有 A 组台子导出的那一份；解封的 152 在，没开放的 141 不在。"""
    ids = BENCH.actor_tiers()
    assert set(ids.values()) == {'super', 'strong', 'weak'} and ids[152] == 'super' and 141 not in ids
    assert set(BENCH.build_manifest()['rows']['A']) == {'actor:%d' % a for a in ids}
    assert '<CodexDisabledActor>' not in (HERE / '重量台子.py').read_text(encoding='utf-8')
    keep = BENCH.ROSTER
    with tempfile.TemporaryDirectory() as tmp:  # 空名单、坏档位不许盖掉好的；正常的才换上
        BENCH.ROSTER = Path(tmp) / 'roster.json'
        good = keep.read_text(encoding='utf-8')
        BENCH.ROSTER.write_text(good, encoding='utf-8')
        fresh = Path(tmp) / 'new.json'
        try:
            assert BENCH.adopt_names(fresh) == 1  # 没导出来
            for bad in ('{}', '[]', '', '{"1": ""}', '{"1": "weak", "x": "weak"}'):
                fresh.write_text(bad, encoding='utf-8')
                assert BENCH.adopt_names(fresh) == 1 and BENCH.ROSTER.read_text(encoding='utf-8') == good, bad
            fresh.write_text('{"1": "weak"}', encoding='utf-8')
            assert BENCH.adopt_names(fresh) == 0 and BENCH.actor_tiers() == {1: 'weak'}
        finally:
            BENCH.ROSTER = keep
    print('PASS 全员名单单一来源、空名单不盖掉好的')


def test_jobs():
    fail = lambda g, jobs: g == 'B' and jobs['s2'].update(ok=False, rc=142, result={})
    rc, res, _ = run(bundle(), fail)
    assert rc == 1 and any('s2' in x['source'] for x in res['anomalies']['failed_jobs']) and res['anomalies']['missing_seeds']
    rc, res, _ = run(bundle(), drop=('C',))
    assert rc == 1 and any(x['table'] == 'C' for x in res['anomalies']['missing_rows'])
    # 空 rows：收数那一步就判失败
    docs = bundle()
    docs['A'][1] = {'group': 'A', 'rows': []}
    rc, res, _ = run(docs)
    assert rc == 1 and res['anomalies']['failed_jobs']
    # 只跑专项的那条不写 rows：收数要认
    doc = {k: v for k, v in bundle()['A'][1].items() if k != 'rows'}
    with tempfile.TemporaryDirectory() as tmp:
        (Path(tmp) / 's1.json').write_text(json.dumps(doc))
        assert CLOUD.collect(tmp, 's1', 0, '', 1)['ok']
    print('PASS 作业失败／整组没交／空 rows／专项不写 rows')


def test_clean():
    rc, res, md = run(bundle())
    assert rc == 0 and res['ok'], json.dumps({k: v for k, v in res['anomalies'].items() if v}, ensure_ascii=False)[:800]
    assert {t: res['tier_medians'][t]['n'] for t in ('super', 'strong', 'weak')} == {'super': 3, 'strong': 4, 'weak': 2}
    assert res['tier_medians']['super']['peak_wan'] == 304.5  # 300 万 × (1.01、1.02 的中位)
    assert [x['actor'] for x in res['outliers_band']] == [171] and [x['actor'] for x in res['outliers_relative']] == [171]
    cells = res['for_t608_foe_tune']['boss_by_cell']
    assert cells['rep|lianyu|28']['win_rate'] == 1.0 and cells['t945|jiusi|28']['win_rate'] == 0.0
    assert res['for_t594_six_dim']['176']['boss_dpt_median'] is None and res['shield_special'][0]['actor'] == 176  # 护盾专项不混进代表人
    docs = bundle()  # 护盾专项的人整场只上盾：本人伤害 0 不算坏数据
    each(docs, 'B', 'rows', case('sh176'), put(focus_dpt=0))
    assert run(docs)[0] == 0
    # C 组进报告、带误差
    assert '| b3b | `b3b_54_std` | 伤害 | 2 | 1.1× (±' in md and '| b3b | `b3b_89_std` | 治疗 |' in md
    by = {x['case']: x for x in res['group_c_summary']}
    assert [c for c, x in by.items() if not x['net_gain']] == ['b3b_27_hold', 'b3b_89_guard'] and by['b3b_27_hold']['vs_std_median'] == 1.218
    assert md.count('不套 115% 线') == 2 and '治疗上界' in md and '个人输出 0' in md
    # 判不准和补种子：A 的 30、B 的 171、C 的 54、D 的 1539
    bl = res['borderline_need_more_seeds']
    assert 30 in [x['actor'] for x in bl['group_a']] and [x['actor'] for x in bl['group_b']] == [171] and [x['actor'] for x in bl['group_c']] == [54]
    assert [x['key'] for x in bl['group_d']] == ['weapon:1539']
    cmds = res['refill_commands']
    assert len(cmds) == 4 and len({c.split('--name ')[1].split()[0] for c in cmds}) == 4
    assert '--suite rep --actors 171 --floors 28 --seeds 3-30' in cmds[1] and '--suite b3b --actors 54 --seeds 3-26' in cmds[2]
    print('PASS 齐全的数据：退出 0，档位、离群、分格、C 组表、判不准、补种子')


def test_table_scale():
    """表里我方伤害系数翻倍、数也翻倍：区间跟着走，离群名单不变；只翻数不翻表，区间照旧点名。"""
    double = bundle()
    each(double, 'A', 'rows', any_row, scale(2))
    rc, res, md = run(double, k=1.0)
    assert rc == 0 and [x['actor'] for x in res['outliers_band']] == [171] and '超强者 504～696万' in md
    _, res, _ = run(double)
    assert len(res['outliers_band']) > 5
    weak = bundle()  # 真有这么弱的人（44 号实测约 8 万）：不判失败，但离群名单里要看得见
    each(weak, 'A', 'rows', actor(9), scale(8 / 97))
    rc, res, _ = run(weak)
    assert rc == 0 and 9 in [x['actor'] for x in res['outliers_band'] if x['side'] == 'low'] and 9 in [x['actor'] for x in res['outliers_relative']]
    print('PASS 系数改了区间跟着走、真弱的人只进离群名单')


def test_lower_bound():
    """返修4 P2-6：固定次序量出来的人是「至少这么多」：不判低、不进同定位中位，高了照判。三行是台子种子 1 的原数（只去掉配装和逐招明细）。"""
    real = json.loads((HERE / '测试重量汇总_下界三人.json').read_text())
    man = {'rows': {'A': {'actor:%d' % a: '1' for a in (175, 176, 177)}}, 'tiers': BENCH.actor_tiers(), 'support': BENCH.support_actors(), 'stun': [], 'roles': BENCH.actor_roles(), 'base_damage': 0.5}
    doc = lambda rows: {'A': {1: {'group': 'A', 'seed': 1, 'preflight': PF, 'pre_merge_missing': [], 'rows': rows, 'roster': {str(a): x for a, x in man['tiers'].items()}}}}
    go = lambda rows: judge(doc(rows), json.loads(json.dumps({**man, 'rows': {'A': {'actor:%d' % r['actor']: '1' for r in rows}}})))
    lows = lambda res: {o['actor'] for k in ('very_low', 'role_low', 'outliers_band', 'outliers_relative') for o in res[k] if o.get('side', 'low') == 'low'}
    highs = lambda res: {o['actor'] for k in ('outliers_band', 'outliers_relative') for o in res[k] if o['side'] == 'high'}
    sec = lambda md, h: md.split(h)[1].split('\n##')[0]
    # 小o 那三行原样：三人都不判低，点名表没有 low，名字旁写明，原数和上限照列，中位只给参考
    res = go(real)
    md = SUM.render_md(res)
    assert res['ok'] and not lows(res) and res['lower_bound'] == [175, 176, 177] and not res['role_few'], (res['anomalies'], lows(res))
    spot = sec(md, '## 三、重点单列')
    assert '至少这么多' in spot and '| low |' not in spot and 'low' not in {r['t867_band_status'] for r in res['spotlight_actors']}
    assert 'None' not in spot and all(ln.rstrip().endswith('| — |') for ln in spot.splitlines() if any(f'| {a} |' in ln for a in (175, 176, 177))), spot
    assert all('| %d（至少这么多） | 超强者 | %s | %s |' % x in sec(md, '### 4.2.3') for x in ((175, 398.32, 975.79), (176, 86.74, 194.67), (177, 277.22, 277.22))), sec(md, '### 4.2.3')
    assert res['role_ref'] == [{'tier': 'super', 'role': '辅助', 'n': 0, 'median_wan': None, 'n_all': 3, 'median_all_wan': 277.22}] and '连他们一起 3 人，中位 277.22 万' in md
    assert all(res['for_t594_six_dim'][str(a)]['lower_bound'] for a in (175, 176, 177))
    # 造的璇：谷雨两倍、屠苏八倍，璇只有含他们的中位的 0.4 倍
    up = {175: 2, 176: 8, 177: 1}
    res = go([scale(up[r['actor']])(r) for r in real])
    assert res['ok'] and 177 not in lows(res) and res['role_ref'][0]['median_all_wan'] == 693.91, (res['anomalies'], lows(res), res['role_ref'])
    # 同定位够三个普通人：璇照样不进偏低；普通人自己低于一半照样点名，中位只算普通人
    man['tiers'] = {**man['tiers'], **{a: 'super' for a in (901, 902, 903, 904)}}
    man['roles'] = {**man['roles'], **{a: '辅助' for a in (901, 902, 903, 904)}}
    xuan = next(r for r in real if r['actor'] == 177)
    plain = lambda a, x: {**scale(x)({k: v for k, v in xuan.items() if k not in ('walk', 'stands')}), 'actor': a, 'base_from': 'natural', 'lower_bound': False, 'stand': stand(36, lead='off', who=[a])}
    res = go(real + [plain(901, 3), plain(902, 3), plain(903, 3), plain(904, 1)])
    assert res['ok'] and lows(res) == {904} and [(o['actor'], o['n_role'], o['role_median_wan']) for o in res['role_low']] == [(904, 4, 831.65)], (res['anomalies'], lows(res), res['role_low'])
    assert (res['role_ref'][0]['n'], res['role_ref'][0]['n_all']) == (4, 7)
    # 普通人只剩两个：不判；不因为加上他们就凑够三个
    res = go(real + [plain(901, 3), plain(904, 1)])
    assert res['ok'] and not res['role_low'] and {o['actor'] for o in res['role_few']} == {901, 904}
    # 同档主中位不算他们：下界的人从 1 改成 100 万，主中位、普通人的判法不变，参考中位跟着变；给六维的两个数都带
    some = [plain(901, 0.5), plain(902, 0.6), plain(903, 0.7), plain(904, 0.8)]
    a, b = (go([scale(x / r['peak'])(r) for r in real] + some) for x in (1, 1000000))
    ta, tb = (x['tier_medians']['super'] for x in (a, b))
    assert ta['peak_median'] == tb['peak_median'] and abs(ta['peak_median'] - 1108869 * 0.65) < 1 and (ta['n'], ta['n_all']) == (tb['n'], tb['n_all']) == (4, 7), (ta, tb)
    assert abs(ta['peak_median_all'] - 1108869 * 0.5) < 1 and abs(tb['peak_median_all'] - 1108869 * 0.8) < 1 and lows(a) == lows(b), (ta, tb, lows(a), lows(b))
    for x, t in ((a, ta), (b, tb)):
        assert all((i['tier_median'], i['tier_median_all']) == (t['peak_median'], t['peak_median_all']) for i in x['for_t594_six_dim'].values())
    assert '偏弱看首领实战' in SUM.render_md(b) and '7 人，' in sec(SUM.render_md(b), '## 二、三档中位')
    # 输出定位的（芙空、咩咩子）：极低、区间、0.65 线一样不判低；同一份数换成普通人就点名
    man['roles'] = {**man['roles'], 177: '输出', 904: '输出'}
    res = go([scale(0.1)(xuan), plain(904, 0.1)] + [plain(a, 3) for a in (901, 902, 903)])
    assert res['ok'] and lows(res) == {904} and [o['actor'] for o in res['very_low']] == [904], lows(res)
    assert 177 not in {o['actor'] for o in res['borderline_need_more_seeds']['group_a']}
    # 真高照判：同定位一个普通人都没有也判（谷雨 398 万原本就过区间上沿）
    man['roles'] = {**man['roles'], 177: '辅助'}
    res = go([scale(9)(r) if r['actor'] == 177 else r for r in real])
    assert res['ok'] and highs(res) == {175, 177} and '| 177（至少这么多） |' in sec(SUM.render_md(res), '### 4.1') and next(r for r in res['spotlight_actors'] if r['actor'] == 177)['t867_band_status'] == 'high', highs(res)
    # 台子忘了标：走到形态的行没标、整栏没有，都点名不放行
    for bad in ({**xuan, 'lower_bound': False}, {k: v for k, v in xuan.items() if k != 'lower_bound'}):
        assert not go([bad])['ok']
    probe = (HERE.parent / '01_Godot工程/tests/virtual_player/t984_group_a_probe.gd').read_text()
    assert 'row["lower_bound"] = int(a.actor_id) in FORMS' in probe
    print('PASS 至少这么多：不判低、不进同定位中位、高了照判')


def test_low_and_support():
    """返修 5。P1-14：16 号实测 4422（1.11 万）是真弱，不判失败；P2-18：两个种子一起小 10 倍，第四节顶上、报告结尾、终端结尾都点名；纯奶纯辅单列。"""
    word = lambda a: '极低、疑似少写零待核对 1 人：%d（' % a
    for x in (4422 / 4000 / 97, 0.1):  # 9 号原来 97 万
        docs = bundle()
        each(docs, 'A', 'rows', actor(9), scale(x))
        out = io.StringIO()
        with tempfile.TemporaryDirectory() as tmp, contextlib.redirect_stdout(out):
            td = Path(tmp)
            (td / 'plan.json').write_text(json.dumps(manifest()))
            files = []
            for g, by_seed in docs.items():
                files.append(str(td / (g + '.json')))
                Path(files[-1]).write_text(json.dumps({'name': g, 'jobs': {'s%d' % sd: {'seed': sd, 'ok': True, 'rc': 0, 'errors': 0, 'result': {'s%d.json' % sd: CLOUD.clean(doc)}} for sd, doc in by_seed.items()}}))
            rc = SUM.main(['--plan', str(td / 'plan.json'), '--out-md', str(td / 'o.md'), '--out-json', str(td / 'o.json'), *files])
            md, res = (td / 'o.md').read_text(), json.loads((td / 'o.json').read_text())
        assert rc == 0, {k: v for k, v in res['anomalies'].items() if v}
        assert word(9) in md.rstrip().splitlines()[-1] and word(9) in out.getvalue().rstrip().splitlines()[-1], (x, out.getvalue())
        assert md.index('| **9** |') < md.index('### 4.1')
        assert [o['actor'] for o in res['very_low']] == [9]
    # 只补一两个人时，整档中位就是这个人，不许拿来判单位
    man = json.loads(json.dumps(manifest()))
    docs = {'A': {sd: {**doc, 'rows': [r for r in doc['rows'] if r['actor'] == 9]} for sd, doc in bundle()['A'].items()}}
    man['rows'] = {t: ids for t, ids in man['rows'].items() if t.startswith('A')}
    man['rows']['A'] = {'actor:9': '1-2'}
    each(docs, 'A', 'rows', actor(9), scale(0.0114))
    assert judge(docs, man)['ok']
    # 纯奶纯辅：不进中位、判线、离群、极低、判不准，单列；单位真写错照样认得出
    man = json.loads(json.dumps({**manifest(), 'support': [30, 168]}))
    docs = bundle()
    each(docs, 'A', 'rows', lambda r: r['actor'] in (30, 168), scale(0.02))
    res = judge(docs, man)
    md = SUM.render_md(res)
    assert res['ok'] and res['tier_medians']['super']['n'] == 2 and res['tier_medians']['weak']['n'] == 1
    listed = [x['actor'] for k in ('very_low', 'outliers_band', 'outliers_relative') for x in res[k]] + [x['actor'] for x in res['borderline_need_more_seeds']['group_a']]
    assert not {30, 168} & set(listed), listed
    by = {x['actor']: x for x in res['support_actors']}
    assert sorted(by) == [30, 168] and by[30]['b_rows'] == 0 and by[30]['heal_per_turn'] is None and by[168]['max_shield'] == 900 and '| 30 | 弱者 |' in md.split('### 4.3')[1] and '没量' in md
    # 首领实战：纯辅整场 0 伤害不算坏，一次没行动才算；不混进调怪分格；判不准看治疗；增益＝队友伤害÷直伤代表人场次里的队友
    each(docs, 'B', 'rows', case('a168'), lambda r: {**r, 'focus_dpt': 0})
    res = judge(docs, man)
    row = next(x for x in res['support_actors'] if x['actor'] == 168)
    cell = res['for_t608_foe_tune']['boss_by_cell']['rep|lianyu|28']
    assert res['ok'] and row['mates_ratio'] > 1.5 and row['win_rate'] == 1.0 and '队友伤害倍数' in SUM.render_md(res) and cell['n'] == 2 and cell['focus_dpt_median'] > 0
    assert not any(x['actor'] == 168 for x in res['borderline_need_more_seeds']['group_b'])
    docs['B'][1]['rows'][0]['heal_per_turn'] = 900
    assert any(x['actor'] == 168 for x in judge(docs, man)['borderline_need_more_seeds']['group_b'])
    each(docs, 'B', 'rows', case('a168'), lambda r: {**r, 'acts': {'1': 9}})
    assert [x['field'] for x in judge(docs, man)['anomalies']['bad_values']] == ['acts']
    each(docs, 'A', 'rows', actor(30), scale(1 / 4000))
    assert any(x['id'] == 'actor:30' for x in judge(docs, man)['anomalies']['unit_suspect_rows'])
    # T1017：辅助、坦克只跟同档同定位比，低于一半才列；同一份数当成输出就照旧进极低、离群
    man = json.loads(json.dumps({**manifest(), 'roles': {**{a: '输出' for a in TIERS}, 1: '辅助', 104: '辅助', 106: '辅助', 117: '辅助'}}))
    docs = bundle()
    each(docs, 'A', 'rows', actor(1), scale(0.2))
    each(docs, 'A', 'rows', lambda r: r['actor'] in (104, 106, 117), scale(0.35))
    low = lambda x: {o['actor'] for k in ('very_low', 'outliers_band', 'outliers_relative') for o in x[k] if o.get('side', 'low') == 'low'} & {1, 104, 106, 117}
    res = judge(docs, man)
    assert res['ok'] and not low(res) and not res['role_low'] and [o['actor'] for o in res['role_few']] != [1], (low(res), res['role_low'])
    each(docs, 'A', 'rows', actor(1), scale(0.8))
    res = judge(docs, man)
    assert [(o['actor'], o['n_role']) for o in res['role_low']] == [(1, 4)] and not low(res) and '| 1 | 强者 | 辅助 |' in SUM.render_md(res)
    alone = judge(docs, {**man, 'roles': {**man['roles'], 1: '坦克'}})  # 同档只有他一个坦克：没人可比，点名，不当没事
    assert [(o['actor'], o['n_role']) for o in alone['role_few'] if o['role'] == '坦克'] == [(1, 1)] and '不足 3 人' in SUM.render_md(alone)
    pair = judge(docs, {**man, 'roles': {**man['roles'], 1: '坦克', 104: '坦克'}})   # 两个人也不判；三个人判，但标小样本
    assert {o['actor'] for o in pair['role_few'] if o['role'] == '坦克'} == {1, 104} and not pair['role_low']
    trio = judge(docs, {**man, 'roles': {**man['roles'], 117: '输出'}})
    assert [(o['actor'], o['small']) for o in trio['role_low']] == [(1, True)] and '（小样本）' in SUM.render_md(trio)
    man['roles'] = {a: '输出' for a in TIERS}
    res = judge(docs, man)
    assert low(res) == {1, 104, 106, 117} and not res['role_low']
    # T1017：整次期望、最高两栏，不影响判线
    docs = bundle()
    plain = judge(docs, manifest())
    each(docs, 'A', 'rows', actor(9), lambda r: {**r, **whole(r['peak'], 1.2, 2, 7)})
    res = judge(docs, manifest())
    assert res['ok'] and [(o['actor'], o['x_avg'], o['whole_skill'], o['whole_wins']) for o in res['whole_cast']] == [(9, 1.2, 7, {'7': 2})] and not plain['whole_cast']
    assert all(res[k] == plain[k] for k in ('very_low', 'role_low', 'outliers_band', 'outliers_relative', 'tier_medians'))
    # 两个种子各自赢的招不一样：合起来选平均最高的那招，数和招名都出自它；理论上限只另列，不进判线
    each(docs, 'A', 'rows', actor(9), lambda r: {**r, **whole(r['peak'], 1.5, 1.5, 8), 'whole_by': {'7': [r['peak'] * 1.4] * 2, '8': [r['peak'] * 1.5] * 2}, 'whole_wins': {'8': 2}, 'cap_peak': r['peak'] * 9, 'cap_skill': 99, 'cap_learned': False}, (2,))
    mix = judge(docs, manifest())
    assert mix['ok'] and [o['whole_skill'] for o in mix['whole_cast']] == [7] and [(o['actor']) for o in mix['cap_rows']] == [9] and mix['tier_medians'] == plain['tier_medians'], (mix['anomalies']['bad_values'], mix['whole_cast'])
    # 符文之语配对：同种子开÷关；这类招一次没放就标没用上，不拿比值当强弱
    docs = bundle()
    docs['B'][1]['rows'] += [{**docs['B'][1]['rows'][0], 'suite': 'rune', 'case': 'a168_rw17_%s' % w, 'focus_dpt': 90000, 'rune': 17, 'rune_on': w == 'on', 'rune_active': 17 if w == 'on' else 0, 'rune_casts': 0, 'rune_fired': {}} for w in ('on', 'off')]
    man = manifest()
    man['rows']['B'].update({'rune|lianyu|a168_rw%d_%s@f28' % (i, w): '1' for i in (17,) for w in ('on', 'off')})
    res = judge(docs, man)
    assert res['ok'] and [(x['rune'], x['ratio'], x['used']) for x in res['rune_pairs']] == [(3, 1.1, True), (17, 1.0, False)] and '没用上' in SUM.render_md(res), (res['anomalies'], res['rune_pairs'])
    # 分账：几场的次数相加再除，分母是首领本该行动的次数；命中次数不当覆盖
    x = plain['for_t608_foe_tune']['split_by_focus']['rep|lianyu|a168|28|first']
    assert x['boss_can'] == 30 and x['boss_act'] == 28 and x['boss_forced'] == 8 and x['cover'] == {'22': round(9 / 30, 4), 'b3': round(4 / 30, 4)} and x['put']['22']['add'] == 4 and x['seal'] == {'turns': 18, 'stuck': 4, 'down': 0, 'cut': 0, 'mute': 2, 'self': 0} and x['kills'] == {'168/3333/n': 2}
    assert '### 5.0 分账' in SUM.render_md(plain)
    assert BENCH.build_manifest()['support'] == [16, 31, 34, 40, 44, 56, 81, 117]  # 93、162、71 职业表也是空的，但改写表里全是直伤招
    print('PASS 真弱不报错、少写零点名、纯奶纯辅单列')


def test_split():
    """拆片：43 人判不准的补种子不会挤进一条，时限不少于本机两倍。"""
    ids = list(BENCH.actor_tiers())
    for n in (1, 12, 43, len(ids)):
        parts, longest, total = BENCH.split_plan('A', ['roster'], ids[:n])
        assert longest <= BENCH.JOB_LIMIT and total == n * BENCH.COST[('A', 'roster')] and BENCH.auto_timeout(longest) >= 2 * longest
    for r in BENCH.plan_rows(BENCH.PLAN):
        assert r['longest_min'] * 60 <= BENCH.JOB_LIMIT and r['timeout'] >= 2 * r['longest_min'] * 60, r['name']
    lanes = BENCH.LANES
    stage = {x['name']: x['stage'] for x in BENCH.PLAN + BENCH.OTHERS}
    assert sorted((x[3], x[0]) for x in lanes) == sorted(stage.items())  # 十三条命令一条不漏、不重，都排在自己那一段
    for b in {x[:2] for x in lanes}:
        assert sum(max(n for *bb, ln, _, n in lanes if (tuple(bb), ln) == (b, lane)) for lane in {x[2] for x in lanes if x[:2] == b}) <= CLOUD.MAX_SHARDS
    man = BENCH.build_manifest()
    assert len(man['rows']['A']) == len(ids) == 156 and man['rows']['A']['actor:1'] == '1-10'
    assert sum(k.startswith('rep|') for k in man['rows']['B']) == 45 * 3 + 5 * 2 and man['rows']['A']['actor:175'] == '1-10,11-30' and sum(k.startswith('rune|') for k in man['rows']['B']) == 36 * 2 and all('rep|lianyu|a%d@f28' % a in man['rows']['B'] for a in man['support']) and sum(k.startswith('t945|') for k in man['rows']['B']) == 12
    assert sum(k.startswith('abyss28:') for k in man['rows']['D']) == 28 and all(man['rows'].values())
    assert len([k for k in man['rows']['C'] if k.startswith('abyss6:')]) == 18 and 'b3b:b3b_89_guard' in man['rows']['C'] and man['base_damage'] > 0
    print('PASS 拆片、时限、全量清单')


def test_kit_rank():
    """返修3 P3-3：渡鸦四阶带着神话余响要点名（职业表写的 1 级不算数），五阶照收；换掉的招过了那一阶还带着也点名。"""
    kit = load('配装反查')
    said = {}
    with tempfile.TemporaryDirectory() as tmp:
        for who, rank, sid in ((167, 4, 10170), (167, 5, 10170), (167, 3, 10125), (167, 2, 10125)):
            f = Path(tmp) / 'k.jsonl'
            f.write_text(json.dumps({'id': who, 'b': 'B28', 'lv': 70, 'rank': rank, 'skills': [sid], 'shared': []}), encoding='utf-8')
            with contextlib.redirect_stdout(io.StringIO()) as out:
                kit.main([f])
            said[rank, sid] = [ln for ln in out.getvalue().splitlines() if ln.startswith('多给|%d ' % who) and '|%d ' % sid in ln]
    assert said[4, 10170] and '第 5 阶' in said[4, 10170][0] and said[2, 10125] and not said[5, 10170] and not said[3, 10125], said
    print('PASS 反查按进阶门槛点名')


if __name__ == '__main__':
    test_kit_rank()
    test_clean()
    test_t1017_counterexamples()
    test_bad_data()
    test_immune_zero()
    test_peers()
    test_wrong_scene()
    test_jobs()
    test_table_scale()
    test_lower_bound()
    test_low_and_support()
    test_split()
    test_roster()
    test_refill_cap()
    test_line_edge()
    test_split_jobs()
    test_plan_commands()
    test_doc_level()
    auto = test_every_field()
    print('ALL_BLIND_TESTS_PASSED（手写坏法 %d 种，照字段表自动造 %d 处）' % (len(BAD), auto))
