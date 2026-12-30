#!/usr/bin/env python3
"""T984 盲验 重量汇总.py：一份齐全的小数据，一次只弄坏一处，看有没有点名并退出 1。

数据先过一遍真的云端收数（云端量数.collect：删中文、空 rows 判失败），再包成 merged.json 喂进去，跟正式收回来的一个样。
"""
import copy
import importlib.util
import json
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


CLOUD, BENCH = load('云端量数'), load('重量台子')
PF = {'ok': True, 'allow_pre_merge': False, 'missing': []}
TIERS = {1: 'strong', 9: 'weak', 30: 'weak', 104: 'strong', 106: 'strong', 117: 'strong', 168: 'super', 171: 'super', 176: 'super'}
WEAK_WAN = {9: 97, 30: 123}  # 30 贴着弱者上沿，两个种子判不准


def bundle():
    """{组: {种子: 文档}}，两个种子，各表都有。"""
    out = {g: {} for g in 'ABCD'}
    for sd in (1, 2):
        k = 1 + 0.01 * sd
        peak = lambda a: {'super': 300 if a != 171 else 500, 'strong': 180, 'weak': WEAK_WAN.get(a, 100)}[TIERS[a]] * 4000 * k
        atk = {'attack_peak': 90000 * k, 'attack_speed_pct': 100.0, 'echo_phys_pct': 0.0, 'echo_magic_pct': 5.0, 'aborted': '', 'err': ''}
        head = {'seed': sd, 'preflight': PF, 'pre_merge_missing': []}
        out['A'][sd] = {'group': 'A', **head, 'tiers': {'弱者': 1},
                        'rows': [{'actor': a, 'tier': TIERS[a], 'name': '某人', 'seed': sd, 'peak': peak(a), 'input_skill': 1, **atk} for a in TIERS],
                        'tanjiro_forms': [{'actor': 93, 'branch': 'sun', 'seed': sd, 'peak': 5e5 * k, **atk}],
                        'fukong_t924': [{'actor': 181, 'form': 'fukong_base', 'arm': 'relic', 'seed': sd, 'peak': 5e5 * k, **atk}],
                        'nanoha_2x2': [{'actor': 108, 'grow_mp': 1400, 'grow_hp': 500, 'phoenix_pct': 10, 'seed': sd, 'peak': 5e5 * k, 'aborted': '', 'err': ''}],
                        't898_mul_skills': [{'actor': 1, 'skill': 3684, 'seed': sd, 'peak': 5e5 * k, 'aborted': '', 'err': ''}],
                        'realm_5777': [{'actor': 117, 'seed': sd, 'off_peak': 5e5, 'on_peak': 5e5 * k, 'ratio': k, 'aborted': '', 'err': ''}]}
        b = lambda suite, diff, case, focus, floor, dpt, **kw: {'suite': suite, 'diff': diff, 'case': case, 'focus': focus, 'floor': floor, 'seed': sd, 'won': diff == 'lianyu', 'turns': 10 + sd,
                                                               'deaths': 0, 'focus_dpt': dpt * k, 'team_dpt': 200000 * k, 'lifesteal_per_turn': 0, 'shield_turns': 3, 'self_team_shield_turns': 4,
                                                               'max_shield': 900, 'shield_sources': {'tusu.body': {'turns': 3, 'max': 900}}, 'aborted': '', 'err': '', **kw}
        out['B'][sd] = {'group': 'B', **head, 'rows': [
            b('rep', 'lianyu', 'a168', 168, 28, 120000), b('rep', 'lianyu', 'a171', 171, 28, 90000 if sd == 1 else 150000), b('t945', 'jiusi', 't945_j_t0', 0, 28, 0), b('shield', 'lianyu', 'sh176', 176, 28, 50000)]
            + [b('nanoha2x2', 'lianyu', 'n108_g1400_500_p%d' % ph, 108, 28, 110000 + ph, grow_mp=1400, grow_hp=500, phoenix_pct=ph) for ph in (10, 5)]}
        c = lambda suite, case, ratio, **kw: {'suite': suite, 'case': case, 'seed': sd, 'ratio': ratio, 'aborted': '', 'err': '', **kw}
        out['C'][sd] = {'group': 'C', **head, 'rows': [c('ally', 'qilin_aura', 1.05 * k), c('b3b', 'b3b_54_std', 0.9 if sd == 1 else 1.3, actor=54, metric='dpt', team_ratio=1.0, taken_ratio=0.98, trigger_count=6),
                                                       c('b3b', 'b3b_89_std', 1.4 * k, actor=89, metric='heal', team_ratio=1.0, taken_ratio=1.0, trigger_count=9)]}
        d = lambda suite, key, ratio: {'suite': suite, 'key': key, 'seed': sd, 'denom_mode': 'vs_best_dpt', 'on_val': 10000 * ratio, 'off_val': 10000, 'ratio': ratio, 'plain_ratio': 2.0, 'cap_line': 1.15, 'aborted': '', 'err': ''}
        out['D'][sd] = {'group': 'D', **head, 'rows': [d('t962', 'a506_s459_1foe', 5.0 * k), d('t941', 'weapon:1539', 1.14 if sd == 1 else 1.22)]}
    return out


def manifest(k=0.5):
    """这份小数据该有哪些行：行号照汇总自己的写法另手写一遍，不从数据里反推。"""
    ids = {'A': ['actor:%d' % a for a in TIERS], 'A_tanjiro': ['tanjiro:sun'], 'A_fukong': ['actor:181:fukong_base:relic'], 'A_nanoha': ['nanoha:1400/500:ph10'],
           'A_t898': ['t898:1:3684'], 'A_5777': ['realm5777:117'],
           'B': ['rep|lianyu|a168@f28', 'rep|lianyu|a171@f28', 't945|jiusi|t945_j_t0@f28', 'shield|lianyu|sh176@f28', 'nanoha2x2|lianyu|n108_g1400_500_p10@f28', 'nanoha2x2|lianyu|n108_g1400_500_p5@f28'],
           'C': ['ally:qilin_aura', 'b3b:b3b_54_std', 'b3b:b3b_89_std'], 'D': ['t962:a506_s459_1foe', 't941:weapon:1539']}
    return {'rows': {t: {i: '1-2' for i in v} for t, v in ids.items()}, 'tiers': TIERS, 'base_damage': k}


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


def times(field, x):
    return lambda row: {**row, field: row[field] * x}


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
    ('A 回响是 null', 'bad_values', 'echo_phys_pct', lambda d: each(d, 'A', 'rows', actor(9), put(echo_phys_pct=None))),
    ('A 单行写成等效万', 'unit_suspect_rows', 'actor:168', lambda d: each(d, 'A', 'rows', actor(168), put(peak=300), (1,))),
    ('A 一人小 10 倍', 'unit_suspect_rows', 'actor:9', lambda d: each(d, 'A', 'rows', actor(9), times('peak', 0.1))),
    ('A 整组小 10 倍', 'unit_suspect_rows', 'tier:super', lambda d: each(d, 'A', 'rows', any_row, times('peak', 0.1))),
    ('A 整组大 4 倍', 'unit_suspect_rows', 'tier:super', lambda d: each(d, 'A', 'rows', any_row, times('peak', 4))),
    ('A 档位是中文，收数后没了', 'tier_problems', '168', lambda d: each(d, 'A', 'rows', actor(168), put(tier='超强者'))),
    ('A 两个种子档位不同', 'tier_problems', '168', lambda d: each(d, 'A', 'rows', actor(168), put(tier='weak'), (2,))),
    ('A 不在名单里的人', 'unknown_rows', 'actor:999', lambda d: d['A'][1]['rows'].append(dict(d['A'][1]['rows'][0], actor=999))),
    ('B 某代表人整条没有', 'missing_rows', 'rep|lianyu|a171@f28', lambda d: each(d, 'B', 'rows', case('a171'), gone)),
    ('B 九死整格没有', 'missing_rows', 't945|jiusi', lambda d: each(d, 'B', 'rows', case('t945_j_t0'), gone)),
    ('B 中止', 'aborted_rows', 'a168', lambda d: each(d, 'B', 'rows', case('a168'), put(aborted='turn_cap'), (1,))),
    ('B 某人伤害全 0', 'bad_values', 'a168', lambda d: each(d, 'B', 'rows', case('a168'), put(focus_dpt=0))),
    ('B 全队伤害是 0', 'bad_values', 't945_j_t0', lambda d: each(d, 'B', 'rows', case('t945_j_t0'), put(team_dpt=0), (1,))),
    ('B 护盾专项全队没伤害', 'bad_values', 'sh176', lambda d: each(d, 'B', 'rows', case('sh176'), put(team_dpt=0))),
    ('B 奈叶凤霞两格一样', 'nanoha_identical', '1400', lambda d: each(d, 'B', 'rows', lambda r: r['suite'] == 'nanoha2x2', put(focus_dpt=1.0, team_dpt=2.0))),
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
    ('前置字段缺失', 'preflight_missing', 't978_echo_split_missing', lambda d: d['A'][1].update(pre_merge_missing=['t978_echo_split_missing'])),
]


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
    each(double, 'A', 'rows', any_row, lambda row: {**row, 'peak': row['peak'] * 2, 'attack_peak': row['attack_peak'] * 2})
    rc, res, md = run(double, k=1.0)
    assert rc == 0 and [x['actor'] for x in res['outliers_band']] == [171] and '超强者 504～696万' in md
    _, res, _ = run(double)
    assert len(res['outliers_band']) > 5
    print('PASS 系数改了区间跟着走')


def test_split():
    """拆片：43 人判不准的补种子不会挤进一条，时限不少于本机两倍。"""
    ids = list(BENCH.actor_tiers())
    for n in (1, 12, 43, len(ids)):
        parts, longest, total = BENCH.split_plan('A', ['roster'], ids[:n])
        assert longest <= BENCH.JOB_LIMIT and total == n * BENCH.COST[('A', 'roster')] and BENCH.auto_timeout(longest) >= 2 * longest
    for r in BENCH.plan_rows(BENCH.PLAN):
        assert r['longest_min'] * 60 <= BENCH.JOB_LIMIT and r['timeout'] >= 2 * r['longest_min'] * 60, r['name']
    man = BENCH.build_manifest()
    assert len(man['rows']['A']) == len(ids) == 156 and man['rows']['A']['actor:1'] == '1-10'
    assert sum(k.startswith('rep|') for k in man['rows']['B']) == 36 * 3 and sum(k.startswith('t945|') for k in man['rows']['B']) == 12
    assert sum(k.startswith('abyss28:') for k in man['rows']['D']) == 28 and all(man['rows'].values())
    assert len([k for k in man['rows']['C'] if k.startswith('abyss6:')]) == 16 and 'b3b:b3b_89_guard' in man['rows']['C'] and man['base_damage'] > 0
    print('PASS 拆片、时限、全量清单')


if __name__ == '__main__':
    test_clean()
    test_bad_data()
    test_jobs()
    test_table_scale()
    test_split()
    print('ALL_BLIND_TESTS_PASSED（坏数据 %d 种）' % len(BAD))
