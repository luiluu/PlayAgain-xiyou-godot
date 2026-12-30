#!/usr/bin/env python3
"""启封用词扫描.py 的离线回归（T955）：小夹具验证旧词拦得住、元素异常放行、豁免表校验严格，不跑 Godot。"""
import importlib.util
import json
from pathlib import Path
import sys
import tempfile
import unittest

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location('term_scan', HERE / '启封用词扫描.py')
scan = importlib.util.module_from_spec(spec)
spec.loader.exec_module(scan)


def scan_gd(code: str, rel: str = 'modes/xiyou/core/sample.gd') -> list:
    with tempfile.TemporaryDirectory() as d:
        p = Path(d) / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(code, encoding='utf-8')
        return [(h['line'], h['rule']) for h in scan.scan(Path(d))]


def scan_json(obj: dict, name: str = 'sample.json') -> list:
    with tempfile.TemporaryDirectory() as d:
        p = Path(d) / 'modes' / 'xiyou' / 'tianqi_data' / name
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(json.dumps(obj, ensure_ascii=False), encoding='utf-8')
        return [(h['loc'], h['rule']) for h in scan.scan(Path(d))]


class TermScanTests(unittest.TestCase):
    def test_catches_old_terms_in_gd(self):
        cases = [
            ('var s := "目标每有 1 个异常状态 +10%"', '异常状态'),
            ('var s := "异常抵抗 +10%"', '异常抵抗'),
            ('var s := "自身双抗与异常抗性 +10%"', '异常抵抗'),
            ('var s := "每有 1 种异常或减益"', '异常或减益'),
            ('var s := "免疫属性异常"', '属性/诅咒异常'),
            ('var s := "免疫诅咒类异常"', '属性/诅咒异常'),
            ('var s := "无异常"', '无异常'),
            ('var s := "驱散目标 1 个减益"', '驱散减益'),
            ('var s := "清除自身减益"', '清除减益'),
            ('var s := "解除自身 1 个减益"', '解除减益'),
            ('var s := "抵挡下次负面状态"', '负面状态'),
            ('var s := "本场有效，不可驱散"', '不可驱散'),
        ]
        for code, rule in cases:
            got = scan_gd(f'func f():\n\t{code}\n')
            self.assertIn((2, rule), got, code)

    def test_t979_old_terms_only_in_tianqi_files(self):
        for word, rule in [('攻击次数 +1', '攻击次数'), ('技能再次释放 +5%', '再释放'), ('再释放', '再释放'), ('攻速 +10%', '攻速'), ('最大法力 +5%', '最大法力'), ('每多打一套', '多打一套'), ('给技能', '给技能'), ('至多 +5%', '至多'), ('至多 −15%', '至多'), ('立刻再动', '立刻再动'), ('不吃增伤', '不吃增伤'), ('存活至战终', '存活至'), ('对它伤害', '对它'), ('回蓝', '回蓝'), ('被盯上', '盯上')]:
            code = f'func f():\n\tvar s := "{word}"\n'
            self.assertIn((2, rule), scan_gd(code, 'modes/xiyou/core/tianqi_sample.gd'), word)
            self.assertIn((2, rule), scan_gd(code, 'modes/xiyou/ui/skin/sample.gd'), word)
            self.assertEqual([], scan_gd(code), word)  # 两档共用的脚本照原文
            self.assertIn(('skills.1.desc', rule), scan_json({'skills': {'1': {'desc': word}}}), word)
            self.assertEqual([], scan_json({'skills': {'1': {'note_sub': [[word, '']]}}}), word)
        self.assertEqual([], scan_json({'skills': {'1': {'desc': '攻击速度 +100%，战技回响 +5%，再施放一次，行动速度 +3%'}}}))

    def test_allows_element_abnormal_and_clean_terms(self):
        ok_lines = [
            'var s := "免疫元素异常"',
            'var s := "施加元素异常或持续伤害时，目标对应系抗性 −10%"',
            'var s := "每令敌人新受 1 种减益，追加 8% 伤害"',
            'var s := "净化自身减益"',
            'var s := "驱散目标 1 个增益并净化我方 1 个减益"',
            'var s := "减益抵抗 +10%"',
            'var s := "本场有效，不可净化"',
            'var s := "待选装备异常，请保留存档并反馈"',
            'var s := "解除控制"',
            'pass  # 注释里写异常状态、驱散减益不拦',
        ]
        for code in ok_lines:
            self.assertEqual(scan_gd(f'func f():\n\t{code}\n'), [], code)

    def test_json_skips_metadata_and_catches_player_text(self):
        obj = {
            '_note': '注释里写异常状态、清除减益不拦',
            'state_kind': '异常',
            'good': '施加元素异常并净化自身减益',
            'bad1': '目标每有1个异常状态 +10%',
            'bad2': '治疗技能额外驱散目标 1 个可清除减益',
        }
        got = scan_json(obj)
        self.assertIn(('bad1', '异常状态'), got)
        self.assertIn(('bad2', '驱散减益'), got)
        self.assertIn(('bad2', '清除减益'), got)
        self.assertFalse(any(loc in ('_note', 'state_kind', 'good') for loc, _ in got), got)

    def test_allowlist_strict(self):
        hits = [{'key': 'a::f::异常状态'}] * 2
        ok = {'a::f::异常状态': {'count': 2, 'why': '西游档原文'}}
        self.assertEqual(scan.judge(hits, ok), ([], []))
        self.assertEqual(len(scan.judge(hits, {})[0]), 2)
        for bad_allow in [
            {'a::f::异常状态': {'count': 1, 'why': '理由'}},
            {'a::f::异常状态': {'count': 2, 'why': '   '}},
            {**ok, 'b::g::无异常': {'count': 1, 'why': '过期'}},
        ]:
            self.assertEqual(len(scan.judge(hits, bad_allow)[1]), 1, bad_allow)

    def test_real_repo_passes(self):
        hits = scan.scan()
        allow = json.loads(scan.ALLOW.read_text(encoding='utf-8'))
        bad, errs = scan.judge(hits, allow)
        self.assertEqual(bad, [], bad)
        self.assertEqual(errs, [], errs)


if __name__ == '__main__':
    unittest.main()
