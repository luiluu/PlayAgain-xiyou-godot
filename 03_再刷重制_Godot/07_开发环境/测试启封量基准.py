#!/usr/bin/env python3
"""启封 量基准.py 合成部分的回归：段内插值、难度比、混批和坏格要拦、没量全标试跑。不联网、不起 Godot。"""
import copy
import importlib.util
import unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location('base_line', Path(__file__).resolve().parents[1] / '03_转换工具/启封调怪/量基准.py')
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)


def doc(f, d='jianxian', seed=1, h=100, e=1000, kit='snapshot', **over):
    row = {'floor': f, 'diff': d, 'seed': seed, 'team_idx': 0, 'H': h, 'E': e, 'G': {'2': 150, '3': 180, '4': 200, '5': 220}, 'A': {'atk': 50, 'mat': 60}, 'S': 10, 'L': 5, 'a_fill': '',
           'team': [{'id': seed}], 'split_ok': True, 'stand': {'f': f, 'place': f, 'map': m.SPEC.STAND_MAP[f], 'resist': f, 'alien': [], 'grow': True, 'goods': 'on', 'given': False, 'lv': 10, 'gear_lv': 1, 'prog': f, 'squad': 'first', 'supply': 'none', 'line': 'war', 'troop': 1, 'who': [seed], 'lv_cap': m.SPEC.level_cap(f), 'gear_cap': m.SPEC.gear_cap(f), 'lead': 'none'}, 'per_foes': {'1': {'read_hp': 0, 'dot': 0}}}
    row.update(over)
    return '%d-%s-%d' % (f, d, seed), {'freeze': {'K': 0.5, 'kit': kit}, 'errors': [], 'rows': [row]}


class MergeTests(unittest.TestCase):
    def test_geometric_inside_segment_only(self):
        out = m.merge([doc(1, h=100), doc(5, h=1600), doc(6, h=5000)])
        self.assertEqual([out['base'][str(f)]['jianxian']['H'] for f in range(1, 7)], [100, 200, 400, 800, 1600, 5000])
        self.assertEqual(out['base']['11']['jianxian']['H'], 5000)
        self.assertNotIn('12', out['base'])
        self.assertTrue(any(n.startswith('11 层') for n in out['notes']))

    def test_stand_without_lead(self):
        bad = doc(1)
        del bad[1]['rows'][0]['stand']['lead']
        with self.assertRaises(SystemExit):
            m.merge([bad])

    def test_zero_side_goes_linear(self):
        out = m.merge([doc(1, L=0), doc(5, L=8)])
        self.assertEqual(out['base']['3']['jianxian']['L'], 4)
        self.assertTrue(any('线性' in n for n in out['notes']))

    def test_ratio_and_bias(self):
        out = m.merge([doc(1), doc(5), doc(1, 'jiusi', h=150, e=1100), doc(5, 'jiusi', h=250, e=1100)])
        self.assertEqual(out['difficulty']['Q']['jiusi'][0], 200)
        self.assertEqual(out['difficulty']['R']['jiusi'][0], 110)
        self.assertEqual(out['difficulty']['Q']['jiusi'][1], -1)
        self.assertEqual({(b['floor'], b['here']) for b in out['seg_bias']}, {(1, 150), (5, 250)})

    def test_median_seed(self):
        out = m.merge([doc(1, seed=s, h=h, e=e) for s, h, e in ((1, 90, 900), (2, 100, 1200), (3, 300, 1000))])
        self.assertEqual(out['base']['1']['jianxian']['H'], 100)
        self.assertEqual(out['base']['1']['jianxian']['team'], [{'id': 3}])

    def test_rejects_wrong_stand(self):
        for bad in ({'f': 1, 'map': 9, 'goods': 'off'}, {'f': 2, 'map': 9, 'goods': 'on'}, {'legacy': True}, None):
            with self.assertRaises(SystemExit):
                m.merge([doc(1, stand=bad), doc(5)])

    def test_rejects(self):
        other = copy.deepcopy(doc(5))
        other[1]['freeze']['K'] = 0.4
        broken = doc(5)
        broken[1]['errors'] = ['dummy']
        for bad in (other, broken, doc(5, split_ok=False), doc(5, H=0), doc(5, G={'2': 150})):
            with self.assertRaises(SystemExit):
                m.merge([doc(1), bad])

    def test_kind(self):
        full = [doc(f, d, s) for f in m.ANCHORS for d in m.DIFF for s in (1, 2, 3)]
        self.assertEqual(m.merge(full)['freeze']['kind'], '实量')
        ladder = [doc(f, d, s, kit='ladder_v0.3') for f in m.ANCHORS for d in m.DIFF for s in (1, 2, 3)]
        self.assertEqual(m.merge(ladder)['freeze']['kind'], '实量')
        self.assertIn('const KIT := "%s"' % m.KITS[1], (Path(__file__).resolve().parents[1] / '01_Godot工程/tests/virtual_player/ladder_build.gd').read_text(encoding='utf-8'))
        self.assertEqual(m.merge(full[1:])['freeze']['kind'], '试跑')
        self.assertEqual(m.merge([doc(f, d, s, kit='approx_c_tier') for f in m.ANCHORS for d in m.DIFF for s in (1, 2, 3)])['freeze']['kind'], '试跑')


if __name__ == '__main__':
    unittest.main()
