#!/usr/bin/env python3
"""量基准.py 门禁与插值／难度系数单元测试（不依赖 Godot，秒级运行）。"""
import copy
import sys
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import 量基准 as BM  # noqa: E402
import 重量字段表 as SPEC  # noqa: E402


def _make_row(f, diff, sd, scale=1.0, opening=None, alien=None):
    base_d = {'xunchang': 0.7, 'jianxian': 1.0, 'jiusi': 1.5, 'lianyu': 2.0, 'zhengdao': 2.8}[diff]
    h = round((1000 + f * 500) * base_d * scale)
    e = round((5000 + f * 2000) * base_d * scale)
    atk = round((200 + f * 100) * base_d * scale)
    pf = {}
    for n in range(1, 6):
        entry = {'direct': h * (1.0 + 0.25 * (n - 1)), 'read_hp': 0.0, 'dot': 0.0, 'ok': True}
        if opening is not None and n == 1:
            entry['opening'] = opening
        pf[str(n)] = entry
    return {
        'floor': f, 'diff': diff, 'seed': sd, 'team_idx': 0,
        'H': h, 'E': e, 'S': 100 + f * 5, 'L': 100 + f * 5,
        'G': {'2': 125, '3': 150, '4': 175, '5': 200},
        'A': {'atk': atk, 'mat': atk},
        'a_fill': '', 'split_ok': True, 'per_foes': pf,
        'team': [{'id': 1, 'mhp': e // 4, 'def': 100, 'mdf': 100, 'take_phys': 100, 'take_mag': 100, 'take_certain': 100, 'hit': 100, 'eva': 0, 'mev': 0}],
        'stand': {
            'f': f, 'line': 'war', 'troop': 6, 'who': [1], 'place': f, 'map': SPEC.STAND_MAP[f],
            'given': False, 'resist': f, 'alien': list(alien or []), 'grow': True, 'goods': 'on',
            'lead': 'none', 'supply': 'none', 'lv': SPEC.level_cap(f), 'gear_lv': SPEC.gear_cap(f),
            'prog': f, 'squad': 'first', 'lv_cap': SPEC.level_cap(f), 'gear_cap': SPEC.gear_cap(f),
        },
    }


def _full_docs():
    freeze = {'tool': 'base-1', 'K': 1.0, 'enemy_hp_pct': 80.0, 'ladder': 'v0.2', 'kit': 'ladder_v0.3', 'foe_take': 1.0, 'code_md5': 'abc', 'data_md5': 'def', 'switches_off_default': {}, 'rules': 1, 'pool_hp': 1e9, 'goods': 'on'}
    docs = []
    for f in BM.ANCHORS:
        for d in BM.DIFF:
            for sd in range(1, BM.SEEDS + 1):
                docs.append((f'f{f}_{d}_s{sd}', {'freeze': freeze, 'rows': [_make_row(f, d, sd)], 'errors': []}, {'floor': f, 'diff': d, 'seed': sd}))
    return docs


class GateTests(unittest.TestCase):
    def test_full_valid_passes_and_writes_real(self):
        out = BM.merge(_full_docs())
        self.assertEqual(out['freeze']['kind'], '实量')
        self.assertEqual(len(out['base']), 36)
        self.assertEqual(out['difficulty']['Q']['jianxian'], [100] * 6)
        self.assertEqual(out['difficulty']['Q']['zhengdao'], [280] * 6)
        self.assertEqual(out['difficulty']['floor_overrides'], {})

    def test_missing_cell_blocks_strict_and_allows_trial(self):
        docs = [x for x in _full_docs() if not (x[2]['floor'] == 35 and x[2]['diff'] == 'jianxian' and x[2]['seed'] == 3)]
        with self.assertRaises(SystemExit) as cm:
            BM.merge(docs)
        self.assertEqual(cm.exception.code, 2)
        out = BM.merge(docs, allow_trial=True)
        self.assertEqual(out['freeze']['kind'], '试算')
        self.assertEqual(len(out['gate_issues']['missing_cells']), 1)

    def test_non_monotone_blocks_strict_and_never_hand_fixes(self):
        docs = _full_docs()
        for _, d, meta in docs:
            if meta['floor'] == 31 and meta['diff'] == 'jianxian':
                d['rows'][0]['H'] = 100
        with self.assertRaises(SystemExit) as cm:
            BM.merge(docs)
        self.assertEqual(cm.exception.code, 2)
        out = BM.merge(docs, allow_trial=True)
        self.assertEqual(out['base']['31']['jianxian']['H'], 100)  # 不手修
        self.assertTrue(any(x['floor'] == 31 and x['metric'] == 'H' and x['d291'] for x in out['gate_issues']['non_monotone']))

    def test_elem_lt1_blocks_strict_while_gt1_passes(self):
        docs_gt = _full_docs()
        docs_gt[0][1]['rows'][0]['per_foes']['1']['opening'] = [{'1': {'element3': 1.05, 'states': [123]}}, {}]
        out_gt = BM.merge(docs_gt)
        self.assertEqual(out_gt['freeze']['kind'], '实量')
        self.assertEqual(out_gt['gate_issues']['elem_lt1'], [])

        docs_lt = _full_docs()
        docs_lt[0][1]['rows'][0]['per_foes']['1']['opening'] = [{'1': {'element3': 0.85, 'states': [999]}}, {}]
        with self.assertRaises(SystemExit) as cm:
            BM.merge(docs_lt)
        self.assertEqual(cm.exception.code, 2)
        out_lt = BM.merge(docs_lt, allow_trial=True)
        self.assertEqual(len(out_lt['gate_issues']['elem_lt1']), 1)
        self.assertAlmostEqual(out_lt['gate_issues']['elem_lt1'][0]['rate'], 0.85)

    def test_dummy_alien_blocks_strict(self):
        docs = _full_docs()
        for _, d, meta in docs:
            if meta['floor'] == 30 and meta['diff'] == 'jianxian' and meta['seed'] == 1:
                d['rows'][0]['stand']['alien'] = [[465, 'huaxing']]
        with self.assertRaises(SystemExit) as cm:
            BM.merge(docs)
        self.assertEqual(cm.exception.code, 2)
        out = BM.merge(docs, allow_trial=True)
        self.assertEqual(len(out['gate_issues']['dummy_alien']), 1)

    def test_seg_bias_populates_floor_overrides(self):
        docs = _full_docs()
        for _, d, meta in docs:
            if meta['floor'] == 36 and meta['diff'] == 'zhengdao':
                d['rows'][0]['H'] = round(d['rows'][0]['H'] * 1.10)  # +28pp above 280, still monotone
        out = BM.merge(copy.deepcopy(docs))
        self.assertIn('36', out['difficulty']['floor_overrides'])
        self.assertIn('Q', out['difficulty']['floor_overrides']['36']['zhengdao'])


if __name__ == '__main__':
    unittest.main()
