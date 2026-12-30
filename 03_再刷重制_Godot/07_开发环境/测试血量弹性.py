#!/usr/bin/env python3
"""血量弹性.py 的回归：拿已知答案的假战斗喂它。不起 Godot。"""
import importlib.util
import math
import random
import unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location('elastic', Path(__file__).resolve().parent / '血量弹性.py')
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)


def fight(k, rng, const, prop=0.0, h=1000.0, noise=0.3, enemies=1, turns=60, heal=None, ids=None, party=4, shield=0.0, current=0.0):
    """const(行动序号) 直伤；prop 每次行动按开场血扣；current 按当前血扣；shield 每次固定免伤；enemies 只怪时前半程打得到更多只"""
    left = total = h * k
    curve, n, i = [], 0, 0
    while left > 0 and i < turns:
        acts, loss, up = 0, 0.0, 0.0
        for _ in range(party):
            acts, n = acts + 1, n + 1
            alive = max(1, -(-left * enemies // total))
            d = max(0.0, (const(n) * alive + prop * total + current * left) * rng.uniform(1 - noise, 1 + noise) - shield)
            d = min(d, left)
            left, loss = left - d, loss + d
            if left <= 0:
                break
        if left > 0 and heal:
            up = min(heal(i, total, rng), total - left)
            left += up
        i += 1
        curve.append([acts, loss - up, up, ids(i, left / total) if ids else [1] * math.ceil(left * enemies / total)])
    return {'k': k, 'h': total, 'won': int(left <= 0), 'turns': i, 'units': [[1, 0]] * enemies, 'curve': curve}


def rows(n, seed=1, enrage=0, aim=None, **kw):
    rng = random.Random(seed)
    out = [{'scale': 1.0, 'enrage': enrage, 'runs': [fight(k, rng, **kw) for k in m.KS]} for _ in range(n)]
    return [dict(r, turns=r['runs'][1]['turns'], aim=aim or r['runs'][1]['turns']) for r in out]


def flat(d):
    return lambda n: d


class ElasticTests(unittest.TestCase):
    def test_direct_only_is_one(self):
        r = m.judge(rows(6, const=flat(30)))
        self.assertEqual(r['verdict'], 3)
        self.assertAlmostEqual(r['eps'], 1.0, delta=0.12)

    def test_elasticity_is_one_minus_share(self):
        for share in (0.3, 0.7):
            r = m.judge(rows(60, const=flat(30 * (1 - share)), prop=0.03 * share))
            self.assertAlmostEqual(r['eps'], 1 - share, delta=0.06, msg=share)
        self.assertEqual(m.judge(rows(18, const=flat(9), prop=0.021))['verdict'], 1)

    def test_near_line_asks_for_more_then_pending(self):
        r = m.judge(rows(6, const=flat(15), prop=0.015))
        self.assertEqual((r['verdict'], r['why'], r['more']), (2, 'straddle', True))

    def test_wrong_side_is_rare(self):
        """真值离线 0.1（份额 40%、60%），看三次，判反的不到 5%"""
        bad = 0
        for i in range(120):
            for share, wrong in ((0.4, 1), (0.6, 3)):
                all_ = rows(18, seed=i * 2 + (share > 0.5), const=flat(30 * (1 - share)), prop=0.03 * share)
                bad += any(m.judge(all_[:n])['verdict'] == wrong for n in m.LOOKS)
        self.assertLessEqual(bad, 12)

    def test_fixed_reduction_counts_as_direct_loss(self):
        """小A P2-23、小o P2-17 的例子：比例招扣固定免伤，按实扣估会漏报；弹性看得出来"""
        r = m.judge(rows(18, const=flat(5), prop=0.045, shield=20))
        self.assertEqual(r['verdict'], 1)

    def test_current_hp_loss(self):
        """按当前血扣（P3-3）：连续算 弹性 ＝ (1 − e^−x) ÷ x，x ＝ 扣率 × 行动数。实扣占到一半（x≈1.256）时原始弹性还在 0.5 以上，靠曲线形状拦住，不许说没过半"""
        def case(x, n):
            q, acts = x / 48, 48
            return m.judge(rows(n, const=flat(1000 * q / (math.exp(q * acts) - 1)), current=q))
        for x in (0.3, 1.256, 2.5):
            self.assertAlmostEqual(case(x, 60)['eps'], (1 - math.exp(-x)) / x, delta=0.06, msg=x)
        self.assertEqual(case(0.3, 18)['verdict'], 3)
        half = case(1.256, 18)
        self.assertGreater(half['eps'], 0.5)
        self.assertNotEqual(half['verdict'], 3)
        self.assertEqual(case(2.5, 18)['verdict'], 1)

    def test_growing_damage_not_called_over_half(self):
        r = m.judge(rows(18, const=lambda n: 0.35 * n ** 1.6))
        self.assertLess(r['eps'], 0.5)          # 全是直伤，原始弹性却低于 0.5
        self.assertEqual((r['verdict'], r['why']), (2, 'shape'))
        self.assertGreater(r['adj'], 0.8)

    def test_burst_does_not_hide_share(self):
        r = m.judge(rows(18, const=lambda n: 80 if n <= 4 else 3, prop=0.02))
        self.assertNotEqual(r['verdict'], 3)

    def test_many_enemies_still_direct(self):
        for d, k in ((14, 3), (10, 5)):
            self.assertEqual(m.judge(rows(12, const=flat(d), enemies=k))['verdict'], 3)
        self.assertNotEqual(m.judge(rows(18, const=flat(4), prop=0.03, enemies=3))['verdict'], 3)

    def test_short_fight_not_judged(self):
        self.assertEqual(m.judge(rows(6, const=flat(150)))['why'], 'short')

    def test_share_does_not_depend_on_thickness(self):
        """份额按目标回合算：血厚十倍、薄十倍，调到同样回合数打，弹性一样"""
        for h in (100.0, 10000.0):
            r = m.judge(rows(40, h=h, const=flat(0.021 * h), prop=0.009))
            self.assertAlmostEqual(r['eps'], 0.7, delta=0.06)

    def test_length_mismatch_is_folded(self):
        few = dict(const=flat(45), prop=0.015)   # 打 4 回合出头，份额两成半；按 12 回合算是七成多
        self.assertEqual(m.judge(rows(18, **few))['verdict'], 3)
        self.assertEqual(m.judge(rows(18, aim=12, **few))['why'], 'shorter')
        long = dict(const=flat(9), prop=0.021)
        self.assertEqual(m.judge(rows(18, **long))['verdict'], 1)
        self.assertEqual(m.judge(rows(18, **long), limit=2)['why'], 'longer')

    def test_heal_counts_against_share(self):
        """按血量比例回的血是负份额，净份额照 T538 相减"""
        r = m.judge(rows(40, const=flat(40), prop=0.02, heal=lambda i, t, g: 0.08 * t))
        self.assertAlmostEqual(r['eps'], 1.0, delta=0.15)

    def test_boss_heals_more_than_it_takes(self):
        self.assertEqual(m.judge(rows(6, const=flat(20), heal=lambda i, t, g: 0.1 * t))['why'], 'stuck')

    def test_phase_and_enrage(self):
        turn9 = lambda i, left: [2] if i >= 9 else [1]
        self.assertEqual(m.judge(rows(6, const=flat(30), ids=turn9))['why'], 'phase')
        half = lambda i, left: [2] if left < 0.5 else [1]   # 按血线转的三档都会转，不算
        self.assertEqual(m.judge(rows(6, const=flat(20), ids=half))['verdict'], 3)
        self.assertEqual(m.judge(rows(6, enrage=9, const=flat(30)))['why'], 'enrage')

    def test_fixed_turn_wall(self):
        """第 8 回合起怪几乎打不动：只有血厚的档撞上，前后两段弹性差很多"""
        r = m.judge(rows(18, const=lambda n: 32 if n <= 32 else 2, noise=0.05))
        self.assertEqual(r['verdict'], 2)

    def test_not_killed_uses_part_of_blood(self):
        r = m.judge(rows(6, const=flat(14), turns=16))
        self.assertEqual((r['verdict'], r['x'] < 1), (3, True))


if __name__ == '__main__':
    unittest.main()
