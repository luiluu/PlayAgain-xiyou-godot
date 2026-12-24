#!/usr/bin/env python3
"""启封数值对账.py「改写表漏项」一节的回归：武器、防具、状态各查各的表，未豁免数和扫描器的 status 对得上。不读 generated、不起 Godot。"""
import importlib.util
import inspect
import sys
import types
import unittest
from pathlib import Path
from unittest import mock

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / '03_转换工具'))
spec = importlib.util.spec_from_file_location('num_audit', HERE / '启封数值对账.py')
A = importlib.util.module_from_spec(spec)
spec.loader.exec_module(A)
import 天启篇漏项扫描 as LS  # noqa: E402

BIG = '<passiveHarmRi:999%>'


def table(notes):
    return [None] + [{'id': i, 'name': f'n{i}', 'note': n} for i, n in enumerate(notes, 1)]


class LeakSection(unittest.TestCase):
    def run_leaks(self, W, A_, ST, gear, states, ea=None):
        D = types.SimpleNamespace(S=[None], W=table(W), A=table(A_), ST=table(ST), I=[None], CE=[None], T=[None], gbk={}, sbk={'sb': 1}, ea=ea or {})
        with mock.patch.object(LS, 'load_effective_skill_rework', return_value={'skills': {}, 'gear': gear, 'states': states}), \
                mock.patch.object(LS, 'load_maps', return_value={}), mock.patch.object(LS, 'load_table', side_effect=lambda n: {n: 1}), \
                mock.patch.object(LS, 'scan_class_b', autospec=True, return_value={'group_count': 3}) as scan_b:
            out = A.sec_leak_scan(D)
        self.b_args = inspect.signature(LS.scan_class_b).bind(*scan_b.call_args.args, **scan_b.call_args.kwargs).arguments
        self.assertTrue(out['ok'], out)
        return out

    def hits(self, out):
        return {(r['section'], r['id']) for r in out['A_未豁免前10']}

    def test_each_section_reads_its_own_table(self):
        cards = ({'weapon:1': {}, 'armor:1': {}}, {'1': {}})
        for args, want in ((([BIG], [''], ['']), ('gear', 'weapon:1')), ((['', ''], [BIG], ['']), ('gear', 'armor:1')), (([''], [''], [BIG]), ('states', '1'))):
            out = self.run_leaks(*args, *cards)
            self.assertEqual(self.hits(out), {want})
            self.assertEqual((out['A_总残留'], out['A_未豁免']), (1, 1))

    def test_elem_amp_owned_is_not_a_leak(self):
        note = ['<Element Amplify 2: +100%>']
        self.assertEqual(self.run_leaks(note, [''], [''], {'weapon:1': {}}, {})['A_未豁免'], 1)
        self.assertEqual(self.run_leaks(note, [''], [''], {'weapon:1': {}}, {}, {'weapons': {'1': {'amp': {'2': 18}}}})['A_未豁免'], 0)

    def test_class_b_gets_the_right_tables(self):
        out = self.run_leaks(['w'], ['a'], ['s'], {}, {})
        got = self.b_args
        self.assertEqual(out['B_可达未改写组'], 3)
        self.assertEqual((got['sb'], got['actors'], got['classes']), ({'sb': 1}, {'Actors': 1}, {'Classes': 1}))
        self.assertEqual([got['states'][1]['note'], got['note_tables']['weapon'][1]['note'], got['note_tables']['armor'][1]['note']], ['s', 'w', 'a'])
        self.assertTrue(got['trumpet'])


if __name__ == '__main__':
    unittest.main()
