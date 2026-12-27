#!/usr/bin/env python3
"""首领判定扫描.py 的离线回归（T945）：小 .gd 夹具，不跑 Godot。"""
import importlib.util
from pathlib import Path
import sys
import tempfile
import unittest

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location('scan', HERE / '首领判定扫描.py')
scan = importlib.util.module_from_spec(spec)
spec.loader.exec_module(scan)


def rules(code, name='modes/a.gd'):
    with tempfile.TemporaryDirectory() as d:
        p = Path(d) / name
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(code, encoding='utf-8')
        return [(h['line'], h['rule']) for h in scan.scan(Path(d))[0]]


class ScanTests(unittest.TestCase):
    def test_bad_forms(self):
        for code, rule in [
            ('meta.has("boss") or x', 'meta.boss'), ("e.data().get('meta', {}).has('Boss')", 'meta.boss'), ('"boss" in e.meta', 'meta.boss'),
            ('XZhenqi.is_boss_enemy(e)', 'is_boss_enemy'), ('XBossStatus.is_boss(e)', 'XBossStatus.is_boss'),
            ('e.boss_difficulty_boss', 'boss_difficulty_boss'), ('XEnemy.boss_id(e.enemy_id)', 'boss_id'),
            ('bar.is_meter(e)', '血条表'), ('XGarou.boss_meter(1)', '血条表'), ('nm.contains("【首领】")', '名字前缀'),
            ('RegEx.create_from_string("【(" + x + ")】")', '名字前缀')]:
            self.assertEqual(rules(f'func f(e):\n\tif {code}:\n\t\tpass\n'), [(2, rule)], code)

    def test_ok_forms(self):
        for code in ['return XTianqiCombat.boss_or(e, meta.has("boss") or XEnemy.boss_id(int(e.enemy_id)))',
                     'return XTianqiCombat.boss_or(e, f(")") or\n\t\tXBossStatus.is_boss(e))', 'return XTianqiCombat.is_boss(e)',
                     'return XTianqiElements.is_boss_enemy(e)', 'e.boss_difficulty_boss = true', 'return e.boss_difficulty_boss and e.boss_hyper_armor',
                     'return spec.has("boss")', 'pass  # XBossStatus.is_boss 不行', 'print("对【首领】无效")']:
            self.assertEqual(rules(f'func f(e):\n\t{code}\n'), [], code)

    def test_var_right_side(self):
        """字段声明和赋值左边放过，等号右边照查（T945 复核 P2-2）"""
        for code in ['var is_leader := e.boss_difficulty_boss', 'var x: bool = e.boss_difficulty_boss', 'e.boss_difficulty_boss = o.boss_difficulty_boss']:
            self.assertEqual(rules(f'func f(e):\n\t{code}\n\treturn is_leader\n'), [(2, 'boss_difficulty_boss')], code)
        self.assertEqual(rules('var boss_difficulty_boss := false\nvar a := 1\n'), [])

    def test_after_boss_or_still_seen(self):
        self.assertEqual(rules('func f(e):\n\treturn XTianqiCombat.boss_or(\n\t\te, false) or XBossStatus.is_boss(e)\n'), [(3, 'XBossStatus.is_boss')])

    def test_skips_tests_dir(self):
        self.assertEqual(rules('func f(e):\n\treturn XBossStatus.is_boss(e)\n', 'tests/a.gd'), [])

    def test_whitelist(self):
        hits = [{'key': 'a::f::boss_id'}] * 2
        ok = {'a::f::boss_id': {'count': 2, 'why': '理由'}}
        self.assertEqual(scan.judge(hits, {}, ok, {}), ([], []))
        self.assertEqual(len(scan.judge(hits, {}, {}, {})[0]), 2)
        for w in [{'a::f::boss_id': {'count': 1, 'why': '理由'}}, {'a::f::boss_id': {'count': 2, 'why': ' '}}, {**ok, 'b::f::boss_id': {'count': 1, 'why': 'x'}}]:
            self.assertEqual(len(scan.judge(hits, {}, w, {})[1]), 1, w)

    def test_wrapper_must_ask(self):
        w = {'X.is_boss': ('a.gd', 'is_boss')}
        self.assertEqual(scan.judge([], {('a.gd', 'is_boss'): ['return BOSS_OK']}, {}, w)[1], [])
        self.assertEqual(len(scan.judge([], {('a.gd', 'is_boss'): ['return false']}, {}, w)[1]), 1)


if __name__ == '__main__':
    unittest.main()
