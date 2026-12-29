#!/usr/bin/env python3
"""T984 盲验汇总脚本（重量汇总.py）：故意喂入缺种子、带中止场、带报错、带前置缺字段的假数据，
断言它必须逐一点名报出来并返回非零退出码，绝不能默默剔掉；同时验证完整正常数据的汇总计算与 T594/T608 输出字段。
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


def test_blind_defects():
    with tempfile.TemporaryDirectory() as tmp:
        td = Path(tmp)
        # 1) 组 A：角色 168 故意缺种子 3；角色 171 种子 2 故意带 aborted="turn_cap"；角色 180 故意整人缺失；且带前置缺失
        a_doc = {
            'group': 'A',
            'pre_merge_missing': ['t977_attack_speed_missing', 't978_echo_split_missing'],
            'rows': [
                {'actor': 168, 'tier': 'super', 'seed': 1, 'peak': 3000000, 'input_skill': 10150, 'attack_peak': 800000, 'attack_speed_pct': None, 'echo_phys_pct': None, 'echo_magic_pct': None, 'aborted': '', 'err': ''},
                {'actor': 168, 'tier': 'super', 'seed': 2, 'peak': 3100000, 'input_skill': 10150, 'attack_peak': 810000, 'attack_speed_pct': None, 'echo_phys_pct': None, 'echo_magic_pct': None, 'aborted': '', 'err': ''},
                # 168 故意缺少 seed 3
                {'actor': 171, 'tier': 'super', 'seed': 1, 'peak': 2800000, 'input_skill': 10218, 'attack_peak': 1200000, 'attack_speed_pct': None, 'echo_phys_pct': None, 'echo_magic_pct': None, 'aborted': '', 'err': ''},
                {'actor': 171, 'tier': 'super', 'seed': 2, 'peak': 50000, 'input_skill': 10218, 'attack_peak': 1200000, 'attack_speed_pct': None, 'echo_phys_pct': None, 'echo_magic_pct': None, 'aborted': 'loop_guard', 'err': ''},
                {'actor': 171, 'tier': 'super', 'seed': 3, 'peak': 2900000, 'input_skill': 10218, 'attack_peak': 1200000, 'attack_speed_pct': None, 'echo_phys_pct': None, 'echo_magic_pct': None, 'aborted': '', 'err': ''},
            ],
        }
        # 2) 组 B（云端 merged.json 格式）：job s2 故意 ok=False errors=2；s1 的 a168@f36 故意 aborted="turn_cap"
        b_merged = {
            'name': 'fake-b',
            'jobs': {
                's1': {
                    'ok': True, 'rc': 0, 'errors': 0, 'seed': 1,
                    'result': {
                        's1.json': {
                            'group': 'B', 'suite': 'rep',
                            'rows': [
                                {'suite': 'rep', 'case': 'a168', 'focus': 168, 'floor': 36, 'seed': 1, 'won': False, 'turns': 25, 'focus_dpt': 900000, 'team_dpt': 2200000, 'deaths': 1, 'heal_per_turn': 50000, 'lifesteal_per_turn': None, 'max_shield': 0, 'aborted': 'turn_cap', 'err': ''},
                            ],
                        },
                    },
                },
                's2': {
                    'ok': False, 'rc': 1, 'errors': 2, 'seed': 2,
                    'result': {},
                },
            },
        }
        # 3) 组 D：w1024 故意缺 seed 2 且带脚本报错 err="script_error"
        d_doc = {
            'group': 'D',
            'rows': [
                {'suite': 't960', 'key': 'w1024_s794_1foe', 'seed': 1, 'on_val': 350000, 'off_val': 100000, 'ratio': 3.5, 'cap_line': 1.15, 'over_line': True, 'aborted': '', 'err': 'script_error'},
            ],
        }
        fa, fb, fd = td / 'a.json', td / 'b.json', td / 'd.json'
        out_md, out_js = td / 'out.md', td / 'out.json'
        fa.write_text(json.dumps(a_doc), encoding='utf-8')
        fb.write_text(json.dumps(b_merged), encoding='utf-8')
        fd.write_text(json.dumps(d_doc), encoding='utf-8')

        p = run_tool([
            '--expect-a-seeds', '1-3',
            '--expect-b-seeds', '1-2',
            '--expect-d-seeds', '1-2',
            '--expect-actors', '168,171,180',
            '--out-md', str(out_md), '--out-json', str(out_js),
            str(fa), str(fb), str(fd),
        ])
        assert p.returncode == 1, f'预期返回码 1，实际 {p.returncode}\nstdout={p.stdout}\nstderr={p.stderr}'
        res = json.loads(out_js.read_text(encoding='utf-8'))
        md = out_md.read_text(encoding='utf-8')
        assert res['ok'] is False
        # 断言全部缺陷逐一点名
        miss_seed_ids = {(x['group'], x['id']): x['missing'] for x in res['anomalies']['missing_seeds']}
        assert miss_seed_ids.get(('A', 'actor:168')) == [3], f'未点名 168 缺种子 3: {miss_seed_ids}'
        assert miss_seed_ids.get(('B', 'a168@f36')) == [2], f'未点名 B a168@f36 缺种子 2: {miss_seed_ids}'
        assert miss_seed_ids.get(('D', 't960:w1024_s794_1foe')) == [2], f'未点名 D 缺种子 2: {miss_seed_ids}'
        assert any(x['actor'] == 180 for x in res['anomalies']['missing_actors']), '未点名缺角色 180'
        assert any(x['id'] == 'actor:171' and x['seed'] == 2 and x['aborted'] == 'loop_guard' for x in res['anomalies']['aborted_rows']), '未点名 171 中止场'
        assert any(x['id'] == 'a168@f36' and x['seed'] == 1 and x['aborted'] == 'turn_cap' for x in res['anomalies']['aborted_rows']), '未点名 B a168@f36 中止场'
        assert any(x['kind'] == 'failed_job' and 's2' in x['source'] for x in res['anomalies']['failed_jobs']), '未点名云端失败作业 s2'
        assert any(x['id'] == 't960:w1024_s794_1foe' and x['err'] == 'script_error' for x in res['anomalies']['error_rows']), '未点名 D 脚本报错'
        assert res['has_preflight_missing'] is True
        # 断言没有默默剔掉 171（保留在 for_t594 且标 contaminated=True，且缺字段保持 None 而非 0）
        assert '171' in res['for_t594_six_dim'], '带中止场的 171 被默默剔除了！'
        assert res['for_t594_six_dim']['171']['contaminated'] is True
        assert res['for_t594_six_dim']['168']['attack_speed_pct'] is None, '缺失攻速被悄悄按 0 算了！'
        assert res['for_t594_six_dim']['168']['echo_phys_pct'] is None, '缺失回响被悄悄按 0 算了！'
        # 断言 MD 报告点名
        for needle in ('actor:168', 'loop_guard', 'turn_cap', 'script_error', '180', 't977_attack_speed_missing'):
            assert needle in md, f'MD 报告未点名 {needle}'
    print('PASS test_blind_defects')


def test_clean_full_summary():
    with tempfile.TemporaryDirectory() as tmp:
        td = Path(tmp)
        a_doc = {
            'group': 'A',
            'pre_merge_missing': [],
            'rows': [
                {'actor': 168, 'tier': 'super', 'seed': 1, 'peak': 3000000, 'input_skill': 10150, 'attack_peak': 900000, 'attack_speed_pct': 200.0, 'echo_phys_pct': 15.0, 'echo_magic_pct': 0.0, 'peak_with_echo': 3450000, 'aborted': '', 'err': ''},
                {'actor': 168, 'tier': 'super', 'seed': 2, 'peak': 3200000, 'input_skill': 10150, 'attack_peak': 920000, 'attack_speed_pct': 200.0, 'echo_phys_pct': 15.0, 'echo_magic_pct': 0.0, 'peak_with_echo': 3680000, 'aborted': '', 'err': ''},
                {'actor': 171, 'tier': 'super', 'seed': 1, 'peak': 6000000, 'input_skill': 10218, 'attack_peak': 2000000, 'attack_speed_pct': 110.0, 'echo_phys_pct': 10.0, 'echo_magic_pct': 0.0, 'peak_with_echo': 6600000, 'aborted': '', 'err': ''},
                {'actor': 171, 'tier': 'super', 'seed': 2, 'peak': 6200000, 'input_skill': 10218, 'attack_peak': 2100000, 'attack_speed_pct': 110.0, 'echo_phys_pct': 10.0, 'echo_magic_pct': 0.0, 'peak_with_echo': 6820000, 'aborted': '', 'err': ''},
                {'actor': 1, 'tier': 'strong', 'seed': 1, 'peak': 2000000, 'input_skill': 100, 'attack_peak': 700000, 'attack_speed_pct': 150.0, 'echo_phys_pct': 10.0, 'echo_magic_pct': 0.0, 'peak_with_echo': 2200000, 'aborted': '', 'err': ''},
                {'actor': 1, 'tier': 'strong', 'seed': 2, 'peak': 2200000, 'input_skill': 100, 'attack_peak': 720000, 'attack_speed_pct': 150.0, 'echo_phys_pct': 10.0, 'echo_magic_pct': 0.0, 'peak_with_echo': 2420000, 'aborted': '', 'err': ''},
                {'actor': 9, 'tier': 'weak', 'seed': 1, 'peak': 1500000, 'input_skill': 200, 'attack_peak': 500000, 'attack_speed_pct': 150.0, 'echo_phys_pct': 5.0, 'echo_magic_pct': 5.0, 'peak_with_echo': 1575000, 'aborted': '', 'err': ''},
                {'actor': 9, 'tier': 'weak', 'seed': 2, 'peak': 1500000, 'input_skill': 200, 'attack_peak': 520000, 'attack_speed_pct': 150.0, 'echo_phys_pct': 5.0, 'echo_magic_pct': 5.0, 'peak_with_echo': 1575000, 'aborted': '', 'err': ''},
            ],
        }
        b_doc = {
            'group': 'B', 'suite': 'rep', 'pre_merge_missing': [],
            'rows': [
                {'suite': 'rep', 'case': 'a168', 'focus': 168, 'floor': 28, 'seed': 1, 'won': True, 'turns': 5, 'focus_dpt': 1200000, 'team_dpt': 2500000, 'deaths': 0, 'heal_per_turn': 80000, 'lifesteal_per_turn': 30000, 'max_shield': 20000, 'aborted': '', 'err': ''},
                {'suite': 'rep', 'case': 'a168', 'focus': 168, 'floor': 28, 'seed': 2, 'won': True, 'turns': 7, 'focus_dpt': 1400000, 'team_dpt': 2700000, 'deaths': 0, 'heal_per_turn': 90000, 'lifesteal_per_turn': 40000, 'max_shield': 25000, 'aborted': '', 'err': ''},
            ],
        }
        d_doc = {
            'group': 'D', 'pre_merge_missing': [],
            'rows': [
                {'suite': 't962', 'key': 'a506_s459_1foe', 'seed': 1, 'on_val': 500000, 'off_val': 100000, 'ratio': 5.0, 'cap_line': 1.15, 'over_line': True, 'aborted': '', 'err': ''},
                {'suite': 't962', 'key': 'a506_s459_1foe', 'seed': 2, 'on_val': 480000, 'off_val': 100000, 'ratio': 4.8, 'cap_line': 1.15, 'over_line': True, 'aborted': '', 'err': ''},
            ],
        }
        fa, fb, fd = td / 'a.json', td / 'b.json', td / 'd.json'
        out_md, out_js = td / 'out.md', td / 'out.json'
        fa.write_text(json.dumps(a_doc), encoding='utf-8')
        fb.write_text(json.dumps(b_doc), encoding='utf-8')
        fd.write_text(json.dumps(d_doc), encoding='utf-8')

        p = run_tool([
            '--expect-seeds', '1-2', '--expect-actors', '1,9,168,171',
            '--out-md', str(out_md), '--out-json', str(out_js),
            str(fa), str(fb), str(fd),
        ])
        assert p.returncode == 0, f'完整数据预期 0，实际 {p.returncode}\nstderr={p.stderr}'
        res = json.loads(out_js.read_text(encoding='utf-8'))
        assert res['ok'] is True
        assert res['tier_medians']['weak']['peak_median'] == 1500000.0
        assert res['tier_medians']['strong']['peak_median'] == 2100000.0
        assert res['tier_medians']['super']['peak_median'] == 4600000.0
        assert res['super_to_weak_ratio'] == round(4600000.0 / 1500000.0, 3)
        assert res['over_line_ledger'][0]['over_line'] is True
        assert res['over_line_ledger'][0]['ratio_median'] == 4.9
        # T594 / T608 消费字段
        assert res['for_t594_six_dim']['168']['boss_dpt_median'] == 1300000.0
        assert res['for_t594_six_dim']['168']['lifesteal_per_turn_median'] == 35000.0
        assert res['for_t594_six_dim']['168']['attack_speed_pct'] == 200.0
        assert res['for_t608_foe_tune']['boss_by_floor']['28']['win_rate'] == 1.0
        assert res['for_t608_foe_tune']['boss_by_floor']['28']['turns_median'] == 6.0
    print('PASS test_clean_full_summary')


if __name__ == '__main__':
    test_blind_defects()
    test_clean_full_summary()
    print('ALL_BLIND_TESTS_PASSED')
