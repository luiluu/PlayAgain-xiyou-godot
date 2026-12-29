#!/usr/bin/env python3
"""T984 盲验汇总脚本（重量汇总.py）：
把核查报告第四节全部 12 项假数据缺陷＋带 --allow-pre-merge 放行参数共 13 条缺陷逐一做成独立测试，
断言 重量汇总.py 全部逐条点名并返回退出码 1；另测完整干净数据的算法、双口径离群、分格 B 组、单列名单、误差与补种子命令。
"""
import json
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOL = HERE / '重量汇总.py'


def run_tool(args):
    return subprocess.run([sys.executable, str(TOOL)] + args, capture_output=True, text=True)


def make_clean_bundle():
    """构造一份最小完整且合法的 A/B/C/D 四组数据集（2 种子，每组各格齐全，带 T977/T978 真实字段）。"""
    a_doc = {
        'group': 'A',
        'preflight': {'ok': True, 'allow_pre_merge': False, 'missing': []},
        'pre_merge_missing': [],
        'rows': [
            # 超强者 168（等效万 ~300）、171（等效万 ~500，高离群）、30 西凉女帝（边界模糊 ~347 万）
            {'actor': 168, 'tier': 'super', 'seed': 1, 'peak': 1180000, 'input_skill': 10150, 'attack_peak': 300000, 'attack_speed_pct': 200.0, 'echo_phys_pct': 15.0, 'echo_magic_pct': 0.0, 'peak_with_echo': 1357000, 'aborted': '', 'err': ''},
            {'actor': 168, 'tier': 'super', 'seed': 2, 'peak': 1220000, 'input_skill': 10150, 'attack_peak': 310000, 'attack_speed_pct': 200.0, 'echo_phys_pct': 15.0, 'echo_magic_pct': 0.0, 'peak_with_echo': 1403000, 'aborted': '', 'err': ''},
            {'actor': 171, 'tier': 'super', 'seed': 1, 'peak': 1980000, 'input_skill': 10218, 'attack_peak': 500000, 'attack_speed_pct': 120.0, 'echo_phys_pct': 10.0, 'echo_magic_pct': 0.0, 'peak_with_echo': 2178000, 'aborted': '', 'err': ''},
            {'actor': 171, 'tier': 'super', 'seed': 2, 'peak': 2020000, 'input_skill': 10218, 'attack_peak': 510000, 'attack_speed_pct': 120.0, 'echo_phys_pct': 10.0, 'echo_magic_pct': 0.0, 'peak_with_echo': 2222000, 'aborted': '', 'err': ''},
            {'actor': 30, 'tier': 'super', 'seed': 1, 'peak': 1350000, 'input_skill': 1001, 'attack_peak': 250000, 'attack_speed_pct': 110.0, 'echo_phys_pct': 5.0, 'echo_magic_pct': 5.0, 'peak_with_echo': 1417500, 'aborted': '', 'err': ''},
            {'actor': 30, 'tier': 'super', 'seed': 2, 'peak': 1430000, 'input_skill': 1001, 'attack_peak': 260000, 'attack_speed_pct': 110.0, 'echo_phys_pct': 5.0, 'echo_magic_pct': 5.0, 'peak_with_echo': 1501500, 'aborted': '', 'err': ''},
            # 强者 1（等效万 ~187）、106 甘雨（等效万 ~180）
            {'actor': 1, 'tier': 'strong', 'seed': 1, 'peak': 740000, 'input_skill': 100, 'attack_peak': 200000, 'attack_speed_pct': 150.0, 'echo_phys_pct': 10.0, 'echo_magic_pct': 0.0, 'peak_with_echo': 814000, 'aborted': '', 'err': ''},
            {'actor': 1, 'tier': 'strong', 'seed': 2, 'peak': 760000, 'input_skill': 100, 'attack_peak': 210000, 'attack_speed_pct': 150.0, 'echo_phys_pct': 10.0, 'echo_magic_pct': 0.0, 'peak_with_echo': 836000, 'aborted': '', 'err': ''},
            {'actor': 106, 'tier': 'strong', 'seed': 1, 'peak': 710000, 'input_skill': 101, 'attack_peak': 190000, 'attack_speed_pct': 150.0, 'echo_phys_pct': 0.0, 'echo_magic_pct': 10.0, 'peak_with_echo': 781000, 'aborted': '', 'err': ''},
            {'actor': 106, 'tier': 'strong', 'seed': 2, 'peak': 730000, 'input_skill': 101, 'attack_peak': 195000, 'attack_speed_pct': 150.0, 'echo_phys_pct': 0.0, 'echo_magic_pct': 10.0, 'peak_with_echo': 803000, 'aborted': '', 'err': ''},
            # 弱者 9（等效万 ~100）、104 天虎令（等效万 ~95）
            {'actor': 9, 'tier': 'weak', 'seed': 1, 'peak': 390000, 'input_skill': 200, 'attack_peak': 100000, 'attack_speed_pct': 100.0, 'echo_phys_pct': 5.0, 'echo_magic_pct': 5.0, 'peak_with_echo': 409500, 'aborted': '', 'err': ''},
            {'actor': 9, 'tier': 'weak', 'seed': 2, 'peak': 410000, 'input_skill': 200, 'attack_peak': 105000, 'attack_speed_pct': 100.0, 'echo_phys_pct': 5.0, 'echo_magic_pct': 5.0, 'peak_with_echo': 430500, 'aborted': '', 'err': ''},
            {'actor': 104, 'tier': 'weak', 'seed': 1, 'peak': 375000, 'input_skill': 201, 'attack_peak': 95000, 'attack_speed_pct': 100.0, 'echo_phys_pct': 5.0, 'echo_magic_pct': 0.0, 'peak_with_echo': 393750, 'aborted': '', 'err': ''},
            {'actor': 104, 'tier': 'weak', 'seed': 2, 'peak': 385000, 'input_skill': 201, 'attack_peak': 98000, 'attack_speed_pct': 100.0, 'echo_phys_pct': 5.0, 'echo_magic_pct': 0.0, 'peak_with_echo': 404250, 'aborted': '', 'err': ''},
        ],
        'tanjiro_forms': [
            {'actor': 93, 'branch': 'sun', 'seed': 1, 'peak': 900000, 'aborted': '', 'err': ''},
            {'actor': 93, 'branch': 'sun', 'seed': 2, 'peak': 920000, 'aborted': '', 'err': ''},
        ],
        'fukong_t924': [
            {'actor': 181, 'form': 'base', 'arm': 'relic', 'seed': 1, 'peak': 800000, 'aborted': '', 'err': ''},
            {'actor': 181, 'form': 'base', 'arm': 'relic', 'seed': 2, 'peak': 820000, 'aborted': '', 'err': ''},
        ],
        'nanoha_2x2': [
            {'actor': 108, 'grow_mp': 1400, 'grow_hp': 500, 'phoenix_pct': 10, 'seed': 1, 'peak': 3000000, 'aborted': '', 'err': ''},
            {'actor': 108, 'grow_mp': 1400, 'grow_hp': 500, 'phoenix_pct': 10, 'seed': 2, 'peak': 3100000, 'aborted': '', 'err': ''},
        ],
        't898_mul_skills': [
            {'actor': 108, 'skill': 5703, 'seed': 1, 'peak': 650000, 'aborted': '', 'err': ''},
            {'actor': 108, 'skill': 5703, 'seed': 2, 'peak': 660000, 'aborted': '', 'err': ''},
        ],
        'realm_5777': [
            {'actor': 117, 'tier': 'strong', 'seed': 1, 'off_peak': 600000, 'on_peak': 750000, 'ratio': 1.25, 'aborted': '', 'err': ''},
            {'actor': 117, 'tier': 'strong', 'seed': 2, 'off_peak': 610000, 'on_peak': 760000, 'ratio': 1.246, 'aborted': '', 'err': ''},
        ],
    }
    b_doc = {
        'group': 'B',
        'preflight': {'ok': True, 'allow_pre_merge': False, 'missing': []},
        'pre_merge_missing': [],
        'rows': [
            {'suite': 'rep', 'case': 'a168', 'focus': 168, 'diff': 'lianyu', 'floor': 28, 'seed': 1, 'won': True, 'turns': 5, 'focus_dpt': 120000, 'team_dpt': 250000, 'deaths': 0, 'heal_per_turn': 8000, 'lifesteal_per_turn': 3000, 'shield_turns': 0, 'self_team_shield_turns': 0, 'max_shield': 0, 'shield_sources': {}, 'aborted': '', 'err': ''},
            {'suite': 'rep', 'case': 'a168', 'focus': 168, 'diff': 'lianyu', 'floor': 28, 'seed': 2, 'won': True, 'turns': 7, 'focus_dpt': 140000, 'team_dpt': 270000, 'deaths': 0, 'heal_per_turn': 9000, 'lifesteal_per_turn': 4000, 'shield_turns': 0, 'self_team_shield_turns': 0, 'max_shield': 0, 'shield_sources': {}, 'aborted': '', 'err': ''},
            {'suite': 't945', 'case': 't945_j_t0', 'focus': 0, 'diff': 'jiusi', 'floor': 28, 'seed': 1, 'won': False, 'turns': 25, 'focus_dpt': 0, 'team_dpt': 90000, 'deaths': 4, 'heal_per_turn': 4000, 'lifesteal_per_turn': 0, 'shield_turns': 0, 'self_team_shield_turns': 0, 'max_shield': 0, 'shield_sources': {}, 'aborted': '', 'err': ''},
            {'suite': 't945', 'case': 't945_j_t0', 'focus': 0, 'diff': 'jiusi', 'floor': 28, 'seed': 2, 'won': False, 'turns': 25, 'focus_dpt': 0, 'team_dpt': 95000, 'deaths': 4, 'heal_per_turn': 4500, 'lifesteal_per_turn': 0, 'shield_turns': 0, 'self_team_shield_turns': 0, 'max_shield': 0, 'shield_sources': {}, 'aborted': '', 'err': ''},
            {'suite': 'shield', 'case': 'sh176', 'focus': 176, 'diff': 'lianyu', 'floor': 28, 'seed': 1, 'won': True, 'turns': 10, 'focus_dpt': 50000, 'team_dpt': 180000, 'deaths': 0, 'heal_per_turn': 5000, 'lifesteal_per_turn': 1000, 'shield_turns': 8, 'self_team_shield_turns': 9, 'max_shield': 85000, 'shield_sources': {'tusu.body': {'turns': 8, 'max': 85000}}, 'aborted': '', 'err': ''},
            {'suite': 'shield', 'case': 'sh176', 'focus': 176, 'diff': 'lianyu', 'floor': 28, 'seed': 2, 'won': True, 'turns': 12, 'focus_dpt': 55000, 'team_dpt': 185000, 'deaths': 0, 'heal_per_turn': 5200, 'lifesteal_per_turn': 1100, 'shield_turns': 10, 'self_team_shield_turns': 11, 'max_shield': 88000, 'shield_sources': {'tusu.body': {'turns': 10, 'max': 88000}}, 'aborted': '', 'err': ''},
        ],
    }
    c_doc = {
        'group': 'C',
        'preflight': {'ok': True, 'allow_pre_merge': False, 'missing': []},
        'pre_merge_missing': [],
        'rows': [
            {'suite': 'ally', 'case': 'qilin_aura', 'seed': 1, 'ratio': 1.05, 'aborted': '', 'err': ''},
            {'suite': 'ally', 'case': 'qilin_aura', 'seed': 2, 'ratio': 1.048, 'aborted': '', 'err': ''},
            {'suite': 'b3b', 'case': 'b3b_54_std', 'actor': 54, 'seed': 1, 'trigger_count': 3, 'ratio': 1.12, 'aborted': '', 'err': ''},
            {'suite': 'b3b', 'case': 'b3b_54_std', 'actor': 54, 'seed': 2, 'trigger_count': 4, 'ratio': 1.14, 'aborted': '', 'err': ''},
        ],
    }
    d_doc = {
        'group': 'D',
        'preflight': {'ok': True, 'allow_pre_merge': False, 'missing': []},
        'pre_merge_missing': [],
        'rows': [
            {'suite': 't962', 'key': 'a506_s459_1foe', 'denom_mode': 'vs_best_dpt', 'seed': 1, 'on_val': 50000, 'off_val': 10000, 'ratio': 5.0, 'plain_ratio': 7.5, 'cap_line': 1.15, 'over_line': True, 'aborted': '', 'err': ''},
            {'suite': 't962', 'key': 'a506_s459_1foe', 'denom_mode': 'vs_best_dpt', 'seed': 2, 'on_val': 48000, 'off_val': 10000, 'ratio': 4.8, 'plain_ratio': 7.2, 'cap_line': 1.15, 'over_line': True, 'aborted': '', 'err': ''},
            # 边界模糊项（1.14 / 1.22，均值 1.18，误差约 0.08，距 1.15 在误差内）
            {'suite': 't941', 'key': 'weapon:1539', 'denom_mode': 'peer_median', 'seed': 1, 'on_val': 11400, 'off_val': 10000, 'ratio': 1.14, 'plain_ratio': 2.0, 'cap_line': 1.15, 'over_line': False, 'aborted': '', 'err': ''},
            {'suite': 't941', 'key': 'weapon:1539', 'denom_mode': 'peer_median', 'seed': 2, 'on_val': 12200, 'off_val': 10000, 'ratio': 1.22, 'plain_ratio': 2.1, 'cap_line': 1.15, 'over_line': True, 'aborted': '', 'err': ''},
        ],
    }
    return a_doc, b_doc, c_doc, d_doc


def run_bundle(a_doc, b_doc, c_doc, d_doc, extra_args=None, drop_groups=()):
    with tempfile.TemporaryDirectory() as tmp:
        td = Path(tmp)
        files = []
        for name, doc in [('a.json', a_doc), ('b.json', b_doc), ('c.json', c_doc), ('d.json', d_doc)]:
            if name[0].upper() in drop_groups or doc is None:
                continue
            p = td / name
            p.write_text(json.dumps(doc, ensure_ascii=False), encoding='utf-8')
            files.append(str(p))
        out_md, out_js = td / 'out.md', td / 'out.json'
        base_args = [
            '--expect-groups', 'A,B,C,D',
            '--expect-seeds', '1-2',
            '--expect-actors', '1,9,30,104,106,168,171',
            '--expect-a-subs', 'tanjiro_forms,fukong_t924,nanoha_2x2,t898_mul_skills,realm_5777',
            '--expect-b-cells', 'rep|lianyu|28,t945|jiusi|28,shield|lianyu|28',
            '--expect-c-suites', 'ally,b3b',
            '--expect-d-suites', 't962,t941',
            '--out-md', str(out_md), '--out-json', str(out_js),
        ]
        if extra_args:
            base_args = extra_args + ['--out-md', str(out_md), '--out-json', str(out_js)]
        p = run_tool(base_args + files)
        res = json.loads(out_js.read_text(encoding='utf-8')) if out_js.is_file() else {}
        md = out_md.read_text(encoding='utf-8') if out_md.is_file() else ''
        return p.returncode, res, md, p.stderr


def test_01_missing_seed():
    a, b, c, d = make_clean_bundle()
    a['rows'] = [r for r in a['rows'] if not (r['actor'] == 168 and r['seed'] == 2)]
    rc, res, md, _ = run_bundle(a, b, c, d)
    assert rc == 1 and not res['ok']
    assert any(x['group'] == 'A' and x['id'] == 'actor:168' and x['missing'] == [2] for x in res['anomalies']['missing_seeds'])
    print('PASS test_01_missing_seed')


def test_02_aborted_and_err_rows():
    a, b, c, d = make_clean_bundle()
    a['rows'][0]['aborted'] = 'loop_guard'
    b['rows'][0]['aborted'] = 'turn_cap'
    c['rows'][0]['err'] = 'qilin_4892_not_shared'
    d['rows'][0]['err'] = 'script_error'
    rc, res, md, _ = run_bundle(a, b, c, d)
    assert rc == 1 and not res['ok']
    assert len(res['anomalies']['aborted_rows']) == 2
    assert len(res['anomalies']['error_rows']) == 2
    assert res['for_t594_six_dim']['168']['contaminated'] is True
    print('PASS test_02_aborted_and_err_rows')


def test_03_failed_cloud_job():
    a, b, c, d = make_clean_bundle()
    b_merged = {'name': 'fake-b', 'jobs': {
        's1': {'ok': True, 'rc': 0, 'errors': 0, 'seed': 1, 'result': {'b.json': b}},
        's2': {'ok': False, 'rc': 1, 'errors': 2, 'seed': 2, 'result': {}},
    }}
    rc, res, md, _ = run_bundle(a, b_merged, c, d)
    assert rc == 1 and not res['ok']
    assert any(x['kind'] == 'failed_job' and 's2' in x['source'] for x in res['anomalies']['failed_jobs'])
    print('PASS test_03_failed_cloud_job')


def test_04_missing_actor():
    a, b, c, d = make_clean_bundle()
    a['rows'] = [r for r in a['rows'] if r['actor'] != 171]
    rc, res, md, _ = run_bundle(a, b, c, d)
    assert rc == 1 and not res['ok']
    assert any(x['actor'] == 171 for x in res['anomalies']['missing_actors'])
    print('PASS test_04_missing_actor')


def test_05_duplicate_job_and_row():
    a, b, c, d = make_clean_bundle()
    # 同一实体同种子喂两遍，且第二份数值不同
    dup = dict(a['rows'][0], peak=9999999)
    a['rows'].append(dup)
    rc, res, md, _ = run_bundle(a, b, c, d)
    assert rc == 1 and not res['ok']
    assert any(x.get('id') == 'actor:168' and x.get('seed') == 1 for x in res['anomalies']['duplicate_rows']), res['anomalies']['duplicate_rows']
    print('PASS test_05_duplicate_job_and_row')


def test_06_wrong_unit():
    a, b, c, d = make_clean_bundle()
    # 单位写错：把 168 原始数写成等效万 250
    a['rows'][0]['peak'] = 250
    rc, res, md, _ = run_bundle(a, b, c, d)
    assert rc == 1 and not res['ok']
    assert any(x['id'] == 'actor:168' and x['peak'] == 250 for x in res['anomalies']['unit_suspect_rows'])
    print('PASS test_06_wrong_unit')


def test_07_zero_peaks():
    a, b, c, d = make_clean_bundle()
    for r in a['rows']:
        r['peak'] = 0
    rc, res, md, _ = run_bundle(a, b, c, d)
    assert rc == 1 and not res['ok']
    assert len(res['anomalies']['zero_peak_rows']) == len(a['rows'])
    print('PASS test_07_zero_peaks')


def test_08_missing_group_or_empty_a():
    a, b, c, d = make_clean_bundle()
    # 整组 B/C/D 没交
    rc1, res1, _, _ = run_bundle(a, b, c, d, drop_groups=('B', 'C', 'D'))
    assert rc1 == 1 and not res1['ok']
    miss_g = {x['group'] for x in res1['anomalies']['missing_groups']}
    assert miss_g == {'B', 'C', 'D'}, miss_g
    # A 组空表
    a2, b2, c2, d2 = make_clean_bundle()
    a2['rows'] = []
    rc2, res2, _, _ = run_bundle(a2, b2, c2, d2)
    assert rc2 == 1 and not res2['ok']
    assert any(x['group'] == 'A' for x in res2['anomalies']['missing_groups'])
    print('PASS test_08_missing_group_or_empty_a')


def test_09_missing_boss_cell():
    a, b, c, d = make_clean_bundle()
    # 删掉 t945|jiusi|28 整格
    b['rows'] = [r for r in b['rows'] if r['suite'] != 't945']
    rc, res, _, _ = run_bundle(a, b, c, d)
    assert rc == 1 and not res['ok']
    assert any(x['group'] == 'B' and x['cell'] == 't945|jiusi|28' for x in res['anomalies']['missing_cells'])
    print('PASS test_09_missing_boss_cell')


def test_10_empty_cloud_job_zero_rows():
    a, b, c, d = make_clean_bundle()
    b_merged = {'name': 'fake-empty', 'jobs': {
        'j_ok': {'ok': True, 'rc': 0, 'errors': 0, 'seed': 1, 'result': {'b.json': b}},
        'j_zero': {'ok': True, 'rc': 0, 'errors': 0, 'seed': 2, 'result': {'empty.json': {'group': 'B', 'rows': []}}},
    }}
    rc, res, _, _ = run_bundle(a, b_merged, c, d)
    assert rc == 1 and not res['ok']
    assert any('j_zero' in x['source'] for x in res['anomalies']['empty_jobs'])
    print('PASS test_10_empty_cloud_job_zero_rows')


def test_11_a_subtables_defects():
    a, b, c, d = make_clean_bundle()
    # 炭治郎双呼带中止，T898 带报错，奈叶 2x2 缺种子 2
    a['tanjiro_forms'][0]['aborted'] = 'loop'
    a['t898_mul_skills'][0]['err'] = 'no_cast_peak'
    a['nanoha_2x2'] = [a['nanoha_2x2'][0]]
    rc, res, _, _ = run_bundle(a, b, c, d)
    assert rc == 1 and not res['ok']
    assert any(x['group'] == 'A_tanjiro' for x in res['anomalies']['aborted_rows'])
    assert any(x['group'] == 'A_t898' for x in res['anomalies']['error_rows'])
    assert any(x['group'] == 'A_nanoha' and x['missing'] == [2] for x in res['anomalies']['missing_seeds'])
    print('PASS test_11_a_subtables_defects')


def test_12_group_d_missing_ratio():
    a, b, c, d = make_clean_bundle()
    del d['rows'][0]['ratio']
    rc, res, _, _ = run_bundle(a, b, c, d)
    assert rc == 1 and not res['ok']
    assert any(x['id'] == 't962:a506_s459_1foe' for x in res['anomalies']['missing_ratio_rows'])
    print('PASS test_12_group_d_missing_ratio')


def test_13_allow_pre_merge_rejected():
    a, b, c, d = make_clean_bundle()
    a['preflight'] = {'ok': False, 'allow_pre_merge': True, 'missing': ['t978_echo_split_missing']}
    a['pre_merge_missing'] = ['t978_echo_split_missing']
    rc, res, md, _ = run_bundle(a, b, c, d)
    assert rc == 1 and not res['ok']
    assert len(res['anomalies']['pre_merge_allowed']) >= 1
    assert '带放行参数' in md
    print('PASS test_13_allow_pre_merge_rejected')


def test_14_clean_full_summary_and_refill():
    a, b, c, d = make_clean_bundle()
    rc, res, md, err = run_bundle(a, b, c, d)
    assert rc == 0, f'完整数据预期 0，实际 {rc}\nstderr={err}\nanomalies={res.get("anomalies")}'
    assert res['ok'] is True
    # P3-3: 原始数 + 等效万 (÷4000) + T867 区间 + 0.65/1.35 两种离群判法
    assert res['tier_medians']['weak']['peak_median'] == 390000.0
    assert res['tier_medians']['weak']['peak_wan'] == 97.5
    assert res['tier_medians']['super']['t867_band_wan'] == [252.0, 348.0]
    assert any(x['actor'] == 171 and x['side'] == 'high' for x in res['outliers_band'])
    assert any(x['actor'] == 171 and x['side'] == 'high' for x in res['outliers_relative'])
    # P3-1: 单列名单含 30 西凉女帝、104 天虎令、106 甘雨
    sp_ids = {x['actor']: x for x in res['spotlight_actors']}
    for aid in (30, 104, 106):
        assert aid in sp_ids and sp_ids[aid]['present'] is True
    assert '西凉女帝' in md and '天虎令' in md and '甘雨' in md
    # P2-2 & P2-3: 组 B 按 难度+专项+楼层 分格，护盾专项不混入 T594 代表人
    cells = res['for_t608_foe_tune']['boss_by_cell']
    assert cells['rep|lianyu|28']['win_rate'] == 1.0
    assert cells['t945|jiusi|28']['win_rate'] == 0.0
    assert cells['shield|lianyu|28']['win_rate'] == 1.0
    assert '176' not in res['for_t594_six_dim']  # 护盾专项未混进 T594 代表人
    assert res['shield_special'][0]['actor'] == 176 and res['shield_special'][0]['self_shield_turns_median'] == 9.0
    # 派单第 6 条：误差半宽 + 边界模糊名单 + 补种子命令
    assert res['for_t594_six_dim']['30']['peak_wan_err_95'] is not None
    assert any(x['actor'] == 30 for x in res['borderline_need_more_seeds']['group_a'])
    assert any(x['key'] == 'weapon:1539' for x in res['borderline_need_more_seeds']['group_d'])
    assert len(res['refill_commands']) == 2
    assert '--actors 30' in res['refill_commands'][0]
    assert '--only weapon:1539' in res['refill_commands'][1]
    print('PASS test_14_clean_full_summary_and_refill')


if __name__ == '__main__':
    for fn in [
        test_01_missing_seed,
        test_02_aborted_and_err_rows,
        test_03_failed_cloud_job,
        test_04_missing_actor,
        test_05_duplicate_job_and_row,
        test_06_wrong_unit,
        test_07_zero_peaks,
        test_08_missing_group_or_empty_a,
        test_09_missing_boss_cell,
        test_10_empty_cloud_job_zero_rows,
        test_11_a_subtables_defects,
        test_12_group_d_missing_ratio,
        test_13_allow_pre_merge_rejected,
        test_14_clean_full_summary_and_refill,
    ]:
        fn()
    print('ALL_14_BLIND_TESTS_PASSED')
