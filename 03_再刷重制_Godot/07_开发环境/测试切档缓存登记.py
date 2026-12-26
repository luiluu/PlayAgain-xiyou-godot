#!/usr/bin/env python3
"""切档缓存登记.py 的离线回归（T948 P3-1）：不跑 Godot，用临时夹具验防呆与不误伤常量表。"""
import importlib.util
import json
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location('cache_reg', HERE / '切档缓存登记.py')
reg = importlib.util.module_from_spec(spec)
spec.loader.exec_module(reg)

BASE_XSTATE = '''class_name XState
static var _managed := []
static func reset_save_caches() -> void:
\t_managed.clear()
\tXFoo.clear_cache()
\tXBar._direct.clear()
'''

BASE_FOO = '''class_name XFoo
static var _known := {}
static func clear_cache() -> void:
\t_known.clear()
static func use_it() -> void:
\t_known["a"] = 1
'''

BASE_BAR = '''class_name XBar
static var _direct := {}
static var CONST_MAP := {"a": 1, "b": 2}
static var RE := RegEx.create_from_string("[0-9]+")
static var ENABLED := true
static func use_it(k: String) -> int:
\t_direct[k] = 1
\treturn int(CONST_MAP.get(k, 0))
'''


class CacheRegistryTests(unittest.TestCase):
    def _run(self, extra_files=None, exempt=None, xstate=BASE_XSTATE):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            core = root / 'modes/xiyou/core'
            core.mkdir(parents=True)
            (core / 'xstate.gd').write_text(xstate, encoding='utf-8')
            (core / 'foo.gd').write_text(BASE_FOO, encoding='utf-8')
            (core / 'bar.gd').write_text(BASE_BAR, encoding='utf-8')
            for rel, code in (extra_files or {}).items():
                p = root / rel
                p.parent.mkdir(parents=True, exist_ok=True)
                p.write_text(code, encoding='utf-8')
            ep = root / 'exempt.json'
            ep.write_text(json.dumps({'exempt': exempt or {}}, ensure_ascii=False), encoding='utf-8')
            return reg.check(root, ep)

    def test_clean_and_readonly_const_table_not_flagged(self):
        bad, cleared, _ = self._run()
        self.assertEqual(bad, [], bad)
        self.assertIn('XFoo._known', cleared)
        self.assertIn('XBar._direct', cleared)

    def test_unregistered_cache_fails(self):
        bad, _, _ = self._run({
            'modes/xiyou/core/baz.gd': (
                'class_name XBaz\n'
                'static var _registry := {}\n'
                'static func fill() -> void:\n'
                '\t_registry[1] = "x"\n'
            )
        })
        self.assertEqual(len(bad), 1, bad)
        self.assertIn('XBaz._registry', bad[0])

    def test_same_class_with_clear_cache_still_catches_missed_var(self):
        bad, _, _ = self._run({
            'modes/xiyou/core/foo.gd': BASE_FOO + 'static var _missed := {}\nstatic func f2():\n\t_missed[1] = 2\n'
        })
        self.assertEqual(len(bad), 1, bad)
        self.assertIn('XFoo._missed', bad[0])

    def test_lazy_null_dict_cache_caught(self):
        bad, _, _ = self._run({
            'modes/xiyou/core/lazy.gd': (
                'class_name XLazy\n'
                'static var _tbl = null\n'
                'static func get_tbl():\n'
                '\tif _tbl == null:\n'
                '\t\t_tbl = {}\n'
                '\treturn _tbl\n'
            )
        })
        self.assertEqual(len(bad), 1, bad)
        self.assertIn('XLazy._tbl', bad[0])

    def test_exempt_with_reason_passes_and_empty_reason_fails(self):
        extra = {
            'modes/xiyou/core/ui_tex.gd': (
                'class_name XUiTex\n'
                'static var _tex := {}\n'
                'static func put(k, v):\n'
                '\t_tex[k] = v\n'
            )
        }
        bad_ok, _, _ = self._run(extra, exempt={'XUiTex._tex': '纯纹理缓存，与存档无关'})
        self.assertEqual(bad_ok, [], bad_ok)
        bad_empty, _, _ = self._run(extra, exempt={'XUiTex._tex': '   '})
        self.assertEqual(len(bad_empty), 1, bad_empty)
        self.assertIn('理由为空', bad_empty[0])

    def test_stale_and_already_cleared_exempt_rejected(self):
        bad, _, _ = self._run(exempt={'XFoo._known': '已清仍留着', 'XGhost._gone': '已删'})
        self.assertEqual(len(bad), 2, bad)
        joined = '\n'.join(bad)
        self.assertIn('XFoo._known', joined)
        self.assertIn('XGhost._gone', joined)

    def test_real_project_clean(self):
        bad, cleared, exempt = reg.check()
        self.assertEqual(bad, [], bad[:10])
        self.assertIn('XCostumes._registry', cleared)
        self.assertIn('XSkillMastery._cache', cleared)
        self.assertGreater(len(cleared), 100)
        self.assertGreater(len(exempt), 100)


if __name__ == '__main__':
    unittest.main()
