#!/usr/bin/env python3
"""选测.py 与 检查.sh --affected 的回归：所有 Git 写入都在一次性临时资料库里。

检查.sh 用真实脚本，被它调用的 Godot、各工具回归与守卫都换成只记一行名字的替身，核对选了什么、跑了什么；
不加 --affected 时全部照跑（默认行为不变）。"""
import importlib.util
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from unittest import mock
from pathlib import Path

# 合并工具 --cloud 收尾不需重传产物时给 检查.sh 设 CHECK_CLOUD_NO_UPLOAD=1，会漏进这里的子进程与 cloud_env，用例按默认环境跑

os.environ.pop('CHECK_CLOUD_NO_UPLOAD', None)
HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location('selector', HERE / '选测.py')
sel = importlib.util.module_from_spec(spec)
spec.loader.exec_module(sel)

SUB = Path('03_再刷重制_Godot')
PROJECT = SUB / '01_Godot工程'
TESTS = PROJECT / 'tests'
ENV = SUB / '07_开发环境'
TOOLS = SUB / '03_转换工具'
CORE = PROJECT / 'modes/xiyou/core'
UI = PROJECT / 'modes/xiyou/ui'


def robust_rmtree(root, tries=8, pause=0.25):
    """偶发 OSError 66「Directory not empty: …/.git」：git 的后台子进程（如 gc --auto）还在写 .git 时删目录会撞上。
    先 ignore_errors 删，没删净就短暂重试，最后一次不再吞错（tools-flake1）。"""
    for i in range(tries):
        shutil.rmtree(root, ignore_errors=True)
        if not Path(root).exists():
            return
        time.sleep(pause * (i + 1))
    shutil.rmtree(root)


class Fixture(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix='xiyou_select_fixture_')
        self.root = Path(self.tmp.name).resolve()
        self.env = {**os.environ, 'GIT_AUTHOR_NAME': 'fixture', 'GIT_AUTHOR_EMAIL': 'f@example.invalid',
                    'GIT_COMMITTER_NAME': 'fixture', 'GIT_COMMITTER_EMAIL': 'f@example.invalid'}
        self.g('init', '-b', 'main')
        self.put(CORE / 'orbs.gd', 'class_name XOrbs\n')
        self.put(CORE / 'battler.gd', 'class_name XBattler\n')
        self.put(CORE / 'lonely.gd', 'class_name XLonely\n')
        self.put(UI / 'shop.gd', 'class_name XShopScene\n')
        self.put(UI / 'nobody.gd', 'class_name XNobody\n')
        self.put(PROJECT / 'modes/xiyou/map/interp.gd', 'class_name XInterp\n')
        self.put(PROJECT / 'project.godot', 'config/name="x"\nconfig/version="dev.001"\n')
        self.put(PROJECT / 'content/build_info.json', '{\n  "developmentVersion": "dev.001",\n  "kind": "slice"\n}\n')
        self.put(TOOLS / 'mv_oracle/orb_probe.cjs', '// probe\n')
        self.put(TOOLS / 'xiyou_slice.json', '{}\n')
        for name, body in {'xiyou_orbs': 'XOrbs.new() # orb_probe.cjs', 'xiyou_shop': 'XShopScene.new()',
                           'xiyou_event_compare': 'compare', 'ui_smoke': 'smoke', 'xiyou_floor_a': 'XInterp',
                           'xiyou_battle': 'XBattler.new()\nconst F = "res://tests/fixtures/battle_oracle.json"',
                           'xiyou_rules': 'XBattler'}.items():
            self.scene(name, body)
        self.put(TESTS / 'xiyou_event_compare_b.tscn', '[ext_resource path="res://tests/xiyou_event_compare.gd" id="1"]\n')  # 分段场景（tools-compare-split）
        for part in ['d1b', 'd2']:
            self.put(TESTS / ('xiyou_rules_%s.tscn' % part), '[ext_resource path="res://tests/xiyou_rules.gd" id="1"]\n')
        self.put(TESTS / 'helper.gd', 'class_name THelper\n')
        self.put(TESTS / 'xiyou_shop.gd', 'const H = preload("res://tests/helper.gd")\nXShopScene.new()\n')
        self.put(TESTS / 'fixtures/battle_oracle.json', '{}\n')
        self.put(Path('00_项目管理/交接板.md'), '# board\n')
        self.commit('base')
        self.base = self.g('rev-parse', 'HEAD')

    def tearDown(self):
        robust_rmtree(Path(self.tmp.name))
        self.tmp._finalizer.detach()  # 目录已删：不让 TemporaryDirectory 析构时再删一次

    def g(self, *args):
        return subprocess.run(['git', '-C', str(self.root), *args], capture_output=True, text=True, check=True,
                              env=self.env).stdout.strip()

    def put(self, rel, text):
        p = self.root / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(text)

    def scene(self, name, body):
        self.put(TESTS / (name + '.gd'), 'extends Node\n' + body + '\n')
        self.put(TESTS / (name + '.tscn'), '[ext_resource path="res://tests/%s.gd" id="1"]\n' % name)

    def commit(self, msg):
        self.g('add', '-A'); self.g('commit', '-q', '-m', msg)

    def pick(self, head=None):
        return sel.select(self.root, self.base, head=head)


class SelectTests(Fixture):
    def test_list_prints_scene_names_one_per_line(self):
        """tools35：--list 供车道手写选测前对照：标准输出只有场景名（不带 .tscn），理由走标准错误。"""
        import contextlib, io
        self.put(CORE / 'battler.gd', 'class_name XBattler\n# changed\n')
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            rc = sel.main([self.base, '--root', str(self.root), '--list'])
        self.assertEqual(rc, 0)
        names = out.getvalue().split()
        self.assertIn('xiyou_battle', names)
        self.assertTrue(all(not n.endswith('.tscn') for n in names))
        self.assertIn('== 选测', err.getvalue())

    def test_report_points_to_tool_gate_unless_docs_only(self):
        """tools65：改到检查.sh／选测对照.json 等工具（或任何非文档改动）时，选测报告提示车道必跑 工具回归.py；只改文档不提。"""
        import io
        for rel, body, expect in [(ENV / '检查.sh', '#!/bin/zsh\n', True), (ENV / '选测对照.json', '{}\n', True),
                                  (CORE / 'battler.gd', 'class_name XBattler\n# changed\n', True), (Path('00_项目管理/交接板.md'), '# b\n', False)]:
            with self.subTest(rel=str(rel)):
                self.put(rel, body)
                out = io.StringIO()
                sel.report(self.pick(), out)
                self.assertEqual('工具回归.py' in out.getvalue(), expect, out.getvalue())
                self.g('checkout', '--', '.')
                self.g('clean', '-fdq')

    def test_docs_only(self):
        self.put(Path('00_项目管理/交接板.md'), '# board 2\n')
        self.put(SUB / '00_设计/新文档.md', 'new\n')  # 未跟踪也算改动
        s = self.pick()
        self.assertFalse(s['full'])
        self.assertEqual((s['scenes'], s['checks']), ([], []))
        self.assertEqual(len(s['files']), 2)

    def test_ui_uses_class_refs_and_event_compare(self):
        self.put(UI / 'shop.gd', 'class_name XShopScene\n# changed\n')
        self.put(UI / 'shop.gd.uid', 'uid://x\n')
        s = self.pick()
        self.assertEqual(s['scenes'], ['xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn', 'xiyou_shop.tscn'])
        self.assertEqual(s['checks'], ['guards'])
        self.assertEqual(len(s['reasons']), 1)  # .uid 跟源文件同组，不重复列

    def test_ui_without_refs_falls_back_to_smoke(self):
        self.put(UI / 'nobody.gd', 'class_name XNobody\n# changed\n')
        self.assertEqual(self.pick()['scenes'], ['ui_smoke.tscn', 'xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn'])

    def test_battle_core_runs_all_rules_parts(self):
        self.put(CORE / 'battler.gd', 'class_name XBattler\n# changed\n')
        s = self.pick()
        self.assertEqual(s['scenes'], ['xiyou_battle.tscn', 'xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn', 'xiyou_rules.tscn',
                                       'xiyou_rules_d1b.tscn', 'xiyou_rules_d2.tscn'])
        self.assertEqual(s['checks'], ['content', 'guards', 'same_source'])

    def test_probe_and_slice_add_tools_and_probe_users(self):
        self.put(TOOLS / 'mv_oracle/orb_probe.cjs', '// probe 2\n')
        s = self.pick()
        self.assertIn('xiyou_orbs.tscn', s['scenes'])
        self.assertIn('xiyou_rules_d2.tscn', s['scenes'])
        self.assertEqual(s['checks'], ['content', 'guards', 'same_source', 'tools'])

    def test_map_runs_floors(self):
        self.put(PROJECT / 'modes/xiyou/map/interp.gd', 'class_name XInterp\n# 2\n')
        self.assertEqual(self.pick()['scenes'], ['xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn', 'xiyou_floor_a.tscn'])

    def test_other_core_module_runs_users(self):
        self.put(CORE / 'orbs.gd', 'class_name XOrbs\n# 2\n')
        self.assertEqual(self.pick()['scenes'], ['xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn', 'xiyou_orbs.tscn'])

    def test_changed_test_runs_itself_and_helper_runs_its_users(self):
        self.put(TESTS / 'xiyou_orbs.gd', 'extends Node\nXOrbs # 2\n')
        self.assertEqual(self.pick()['scenes'], ['xiyou_orbs.tscn'])
        self.g('checkout', '--', '.')
        self.put(TESTS / 'helper.gd', 'class_name THelper\n# 2\n')
        self.assertEqual(self.pick()['scenes'], ['xiyou_shop.tscn'])
        self.g('checkout', '--', '.')
        self.put(TESTS / 'xiyou_rules.gd', 'extends Node\nXBattler # 2\n')
        self.assertEqual(self.pick()['scenes'], ['xiyou_rules.tscn', 'xiyou_rules_d1b.tscn', 'xiyou_rules_d2.tscn'])

    def test_fixture_runs_its_users_and_orphan_fixture_is_full(self):
        self.put(TESTS / 'fixtures/battle_oracle.json', '{"a": 1}\n')
        self.assertEqual(self.pick()['scenes'], ['xiyou_battle.tscn'])
        self.put(TESTS / 'fixtures/orphan.json', '{}\n')
        self.assertTrue(self.pick()['full'])

    def test_fixture_only_used_by_tool_runs_tools_not_full(self):
        # 2026-10-26 本批：tests/fixtures/state_js_translation.json 只被 07_开发环境/测试状态js翻译.py 读，原来整轮
        self.put(ENV / '测试工具夹具.py', "F = 'tests/fixtures/tool_only.json'\n")
        self.put(TESTS / 'fixtures/tool_only.json', '{}\n')
        self.commit('tool fixture')
        self.base = self.g('rev-parse', 'HEAD')
        self.put(TESTS / 'fixtures/tool_only.json', '{"a": 1}\n')
        s = self.pick()
        self.assertFalse(s['full'])
        self.assertEqual((s['scenes'], s['checks']), ([], ['guards', 'tools']))
        self.put(TESTS / 'fixtures/orphan.json', '{}\n')  # 谁也不用：仍整轮
        self.assertTrue(self.pick()['full'])

    def test_deleted_test_and_fixture_need_nothing(self):
        for rel in ['xiyou_orbs.gd', 'xiyou_orbs.tscn']:
            (self.root / TESTS / rel).unlink()
        s = self.pick()
        self.assertFalse(s['full'])
        self.assertEqual(s['scenes'], [])
        (self.root / TESTS / 'fixtures/battle_oracle.json').unlink()
        self.assertEqual(self.pick()['scenes'], ['xiyou_battle.tscn'])  # 还有测试引用它：照跑（会暴露缺夹具）

    def test_version_bump_is_registry_but_other_project_edit_is_full(self):
        self.put(PROJECT / 'project.godot', 'config/name="x"\nconfig/version="dev.002"\n')
        self.put(PROJECT / 'content/build_info.json', '{\n  "developmentVersion": "dev.002",\n  "kind": "slice"\n}\n')
        s = self.pick()
        self.assertFalse(s['full'])
        self.assertEqual(s['scenes'], [])
        self.put(PROJECT / 'project.godot', 'config/name="y"\nconfig/version="dev.002"\n')
        self.assertTrue(self.pick()['full'])

    def test_xstate_field_and_save_key_only_runs_save_tests(self):
        # 人人引用 XState：只加字段＋存读档键时只跑存档类专项＋事件对照，改别的行照旧按引用（game 组）
        body = ('class_name XState\nvar gold := 0\n\nfunc to_dict() -> Dictionary:\n\treturn {"gold": gold,\n'
                '\t\t"items": 1}\n\nstatic func from_dict(d: Dictionary) -> XState:\n\tvar s := XState.new()\n'
                '\ts.gold = int(d.gold)\n\treturn s\n')
        self.put(CORE / 'xstate.gd', body)
        self.scene('xiyou_save_page', 'XState.new()')
        self.scene('xiyou_difficulty_inherit_load', 'load')
        self.scene('xiyou_flow', 'XState.new()')
        self.commit('xstate')
        self.base = self.g('rev-parse', 'HEAD')
        self.put(CORE / 'xstate.gd', body.replace('var gold := 0\n', 'var gold := 0\n## 新字段\nvar pets := {}\n')
                 .replace('\t\t"items": 1}', '\t\t"items": 1, "pets": pets}')
                 .replace('\ts.gold = int(d.gold)\n', '\ts.gold = int(d.gold)\n\ts.pets = d.get("pets", {})\n'))
        s = self.pick()
        self.assertEqual(s['scenes'], ['xiyou_difficulty_inherit_load.tscn', 'xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn', 'xiyou_save_page.tscn'])
        self.assertFalse(s['full'])
        self.put(CORE / 'xstate.gd', body.replace('\treturn s\n', '\ts.gold += 1\n\treturn s\n'))
        s = self.pick()
        self.assertIn('xiyou_flow.tscn', s['scenes'])
        self.assertIn('按 game', s['reasons'][0][1])

    def test_xstate_actor_row_save_lines_stay_in_save_tests(self):
        # 角色行里加存档键（a[str(id)]["k"] = …）、XFoo.to_save／from_save 一行也算存读档写法（哪吒_41，来自 bajie-ui-gaps1 的可优化）
        body = ('class_name XState\nfunc to_dict() -> Dictionary:\n\tfor id in actors:\n\t\tvar x2 = actors[id]\n\t\ta[str(id)] = {}\n'
                '\treturn a\n\nstatic func from_dict(d: Dictionary) -> XState:\n\tvar s := XState.new()\n\tfor row in d.actors:\n\t\tvar x2 = XActor.new()\n'
                '\treturn s\n')
        self.put(CORE / 'xstate.gd', body)
        self.scene('xiyou_save_page', 'XState.new()')
        self.scene('xiyou_flow', 'XState.new()')
        self.commit('xstate')
        self.base = self.g('rev-parse', 'HEAD')
        new_body = (body.replace('\t\ta[str(id)] = {}\n', '\t\ta[str(id)] = {}\n\t\t# 技能熟练度\n'
                                 '\t\tif not x2.mastery_levels.is_empty() or not x2.mastery_uses.is_empty():\n'
                                 '\t\t\tvar m := XSkillMastery.to_save(x2)\n\t\t\ta[str(id)]["masteryLevels"] = m[0]\n')
                    .replace('\t\tvar x2 = XActor.new()\n', '\t\tvar x2 = XActor.new()\n\t\tXSkillMastery.from_save(x2, row.get("masteryLevels", {}), row.get("masteryUses", {}))\n'))
        self.put(CORE / 'xstate.gd', new_body)
        s = self.pick()
        self.assertFalse(s['full'])
        self.assertNotIn('xiyou_flow.tscn', s['scenes'])
        self.assertIn('xiyou_save_page.tscn', s['scenes'])
        # 同一位置塞进别的逻辑（赋值之外的 if／调用）仍退回 game 组
        self.put(CORE / 'xstate.gd', body.replace('\t\ta[str(id)] = {}\n', '\t\ta[str(id)] = {}\n\t\tif x2.hp > 0:\n\t\t\tx2.hp = 0\n'))
        self.assertIn('xiyou_flow.tscn', self.pick()['scenes'])

    def test_selecting_every_scene_becomes_full(self):
        self.put(PROJECT / 'modes/xiyou/core/xstate.gd', 'class_name XState\n')
        self.commit('xstate')
        self.base = self.g('rev-parse', 'HEAD')
        for name in sel.Tests(self.root).scenes:
            p = self.root / TESTS / name.replace('.tscn', '.gd')
            if p.exists():
                p.write_text(p.read_text() + 'XState\n')
        self.commit('everyone uses XState')
        self.base = self.g('rev-parse', 'HEAD')
        # 改函数体（不是只加字段／注释，否则走 xstate_fields 细分）
        self.put(PROJECT / 'modes/xiyou/core/xstate.gd', 'class_name XState\nfunc f():\n\tpass\n')
        self.assertTrue(self.pick()['full'])

    def test_unknown_path_is_full(self):
        self.put(PROJECT / 'icon.svg', '<svg/>\n')
        self.assertTrue(self.pick()['full'])

    def test_mode_data_runs_tests_and_loader_users(self):
        self.put(PROJECT / 'modes/xiyou/alienation.json', '{}\n')
        self.put(PROJECT / 'modes/xiyou/recipes.json', '{}\n')
        self.put(PROJECT / 'modes/xiyou/lonely.json', '{}\n')
        self.put(CORE / 'crafting.gd', 'class_name XCrafting\nvar d = XDB.load_json("recipes.json")\n')
        self.put(PROJECT / 'modes/xiyou/generated/stale.gd', 'class_name XStale\nvar d = "lonely.json"\n')
        self.scene('xiyou_alien_config', 'const F := "alienation.json"')
        self.scene('xiyou_craft', 'XCrafting.new()')
        self.scene('xiyou_stale', 'XStale.new()')
        self.commit('mode data')
        self.base = self.g('rev-parse', 'HEAD')
        self.put(PROJECT / 'modes/xiyou/alienation.json', '{"a": 1}\n')
        s = self.pick()
        self.assertEqual((s['full'], s['scenes'], s['checks']),
                         (False, ['xiyou_alien_config.tscn', 'xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn'], ['guards']))
        self.g('checkout', '--', '.')
        self.put(PROJECT / 'modes/xiyou/recipes.json', '{"a": 1}\n')  # 测试只引用加载它的 XCrafting
        self.assertEqual(self.pick()['scenes'], ['xiyou_craft.tscn', 'xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn'])
        self.g('checkout', '--', '.')
        self.put(PROJECT / 'modes/xiyou/lonely.json', '{"a": 1}\n')  # 只有 generated 下的脚本提到它：不算引用；T132 起不整轮，改跑数据校验场景
        s = self.pick()
        self.assertFalse(s['full'])
        self.assertNotIn('xiyou_stale.tscn', s['scenes'])
        self.g('checkout', '--', '.')
        self.commit('noop') if self.g('status', '--porcelain') else None
        self.put(PROJECT / 'modes/xiyou/recipes.json', '{"b": 1}\n')
        self.commit('recipes')
        self.assertEqual(self.pick(head=self.g('rev-parse', 'HEAD'))['scenes'], ['xiyou_craft.tscn', 'xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn'])

    def test_tianqi_data_orphan_table_runs_validation_scenes_not_full(self):
        """T131：没有代码读的 tianqi_data 表（如 brand.json）只跑数据校验场景，不落整轮；有测试引用时再加引用它的测试。"""
        data = PROJECT / 'modes/xiyou/tianqi_data'
        self.put(data / 'brand.json', '{}\n')
        self.put(data / 'money.json', '{}\n')
        for name in ('xiyou_json_cache', 'xiyou_text_batch23', 'xiyou_tianqi_balance'):
            self.scene(name, 'pass')
        self.scene('xiyou_tianqi_money', 'const F := "tianqi_data/money.json"')
        self.commit('tianqi data')
        self.base = self.g('rev-parse', 'HEAD')
        validation = ['xiyou_json_cache.tscn', 'xiyou_text_batch23.tscn', 'xiyou_tianqi_balance.tscn']
        self.put(data / 'brand.json', '{"a": 1}\n')
        s = self.pick()
        self.assertFalse(s['full'])
        self.assertEqual(s['scenes'], validation)
        self.g('checkout', '--', '.')
        self.put(data / 'money.json', '{"a": 1}\n')
        s = self.pick()
        self.assertFalse(s['full'])
        self.assertEqual(s['scenes'], sorted(validation + ['xiyou_tianqi_money.tscn']))
        self.g('checkout', '--', '.')
        self.put(data / 'brand_new.json', '{}\n')  # 新加且没登记的表：自动归 tianqi_data 组，同样不整轮
        s = self.pick()
        self.assertFalse(s['full'])
        self.assertEqual(s['scenes'], validation)

    def test_real_tianqi_data_tables_all_classified_not_full(self):
        """T131：真实对照表里，tianqi_data 下每张表（含将来新加的）都归 tianqi_data 组、不落整轮，且该组的场景都真实存在。
        新增表被更早的规则抢走或组里的场景改名删除，这里会红。"""
        repo = HERE.parents[1]
        data = repo / PROJECT / 'modes/xiyou/tianqi_data'
        groups, rules = sel.load_table()
        tables = sorted(data.glob('*'))
        self.assertTrue(tables, 'tianqi_data 下没有文件？路径变了？')
        for t in tables:
            rel = str(t.relative_to(repo))
            with self.subTest(table=rel):
                self.assertEqual(sel.classify(rel, rules), 'tianqi_data', '%s 没归 tianqi_data 组（会静默判整轮或漏选）' % rel)
        for scene in groups['tianqi_data']['scenes']:
            self.assertTrue((repo / TESTS / scene).exists(), '数据校验场景不存在：' + scene)

    def test_mode_data_orphan_json_runs_validation_scenes_not_full(self):
        """T132：modes/xiyou/*.json 里没有任何测试引用的表（代码读它、测试不提）只跑数据校验场景，不落整轮；有测试引用时照旧选引用它的测试；新加未登记的表同样不整轮。"""
        data = PROJECT / 'modes/xiyou'
        self.put(data / 'orphan.json', '{}\n')
        self.put(data / 'used.json', '{}\n')
        for name in ('xiyou_json_cache', 'xiyou_text_batch23', 'xiyou_tianqi_balance'):
            self.scene(name, 'pass')
        self.scene('xiyou_used', 'const F := "used.json"')
        self.commit('mode data')
        self.base = self.g('rev-parse', 'HEAD')
        validation = ['xiyou_json_cache.tscn', 'xiyou_text_batch23.tscn', 'xiyou_tianqi_balance.tscn']
        self.put(data / 'orphan.json', '{"a": 1}\n')
        s = self.pick()
        self.assertFalse(s['full'])
        self.assertTrue(set(validation) <= set(s['scenes']))
        self.g('checkout', '--', '.')
        self.put(data / 'used.json', '{"a": 1}\n')
        s = self.pick()
        self.assertFalse(s['full'])
        self.assertIn('xiyou_used.tscn', s['scenes'])
        self.g('checkout', '--', '.')
        self.put(data / 'brand_new.json', '{}\n')
        s = self.pick()
        self.assertFalse(s['full'])
        self.assertTrue(set(validation) <= set(s['scenes']))

    def test_real_mode_data_tables_classified_and_never_full(self):
        """T132：真实对照表里 modes/xiyou/*.json 每张（含将来新加的）都归 mode_data 组，该组 fallback 不是整轮且场景都真实存在。
        新表被更早的规则抢走、fallback 改回 FULL 或场景改名删除，这里会红。"""
        repo = HERE.parents[1]
        data = repo / PROJECT / 'modes/xiyou'
        groups, rules = sel.load_table()
        tables = sorted(data.glob('*.json'))
        self.assertTrue(tables, 'modes/xiyou 下没有 json？路径变了？')
        for t in tables:
            rel = str(t.relative_to(repo))
            with self.subTest(table=rel):
                self.assertEqual(sel.classify(rel, rules), 'mode_data', '%s 没归 mode_data 组（会静默判整轮或漏选）' % rel)
        fb = groups['mode_data'].get('fallback', [])
        self.assertTrue(fb and 'FULL' not in fb, 'mode_data 的 fallback 不能是整轮')
        for scene in fb:
            self.assertTrue((repo / TESTS / scene).exists(), '数据校验场景不存在：' + scene)

    def test_real_dynamic_loaded_json_reach_their_scenes(self):
        """T132 复查：按常量路径／拼路径读、没有测试按文件名提的 json，改动必须选中真正读它的场景（不能只剩 3 个数据校验场景）。
        text_fix/*.json 归 text_fix 组并带 xiyou_text_fix；每张 *_line.json 都有测试引用（XTianqiLine 拼 key＋_line.json 读）。"""
        repo = HERE.parents[1]
        data = repo / PROJECT / 'modes/xiyou'
        groups, rules = sel.load_table()
        for t in sorted((data / 'text_fix').glob('*.json')):
            rel = str(t.relative_to(repo))
            self.assertEqual(sel.classify(rel, rules), 'text_fix', rel)
        self.assertIn('xiyou_text_fix.tscn', groups['text_fix']['scenes'])
        self.assertTrue((repo / TESTS / 'xiyou_text_fix.tscn').exists())
        tests_text = ' '.join(p.read_text(encoding='utf-8', errors='ignore') for p in (repo / TESTS).glob('*.gd'))
        for t in sorted((data / 'tianqi_data').glob('*_line.json')):
            self.assertIn(t.name, tests_text, '%s 没有测试按文件名引用（XTianqiLine 动态拼名读它，会只剩数据校验场景）' % t.name)

    def test_deleted_module_reads_class_name_from_base(self):
        (self.root / CORE / 'orbs.gd').unlink()
        self.assertIn('xiyou_orbs.tscn', self.pick()['scenes'])

    def test_head_option_ignores_worktree(self):
        self.put(CORE / 'orbs.gd', 'class_name XOrbs\n# 2\n')
        self.commit('orbs')
        head = self.g('rev-parse', 'HEAD')
        self.put(CORE / 'battler.gd', 'class_name XBattler\n# uncommitted\n')
        s = self.pick(head=head)
        self.assertEqual(s['files'], [str(CORE / 'orbs.gd')])

    def test_head_option_reads_tests_at_head(self):
        # 回放：head 里新增的测试场景要能找到（工作区还没有它），不能因为找不到用它的测试判整轮
        self.scene('xiyou_new', 'XLonely.new()')
        self.commit('new test')
        head = self.g('rev-parse', 'HEAD')
        self.g('checkout', '-q', self.base)
        s = self.pick(head=head)
        self.assertFalse(s['full'])
        self.assertEqual(s['scenes'], ['xiyou_new.tscn'])

    def test_bad_base_and_bad_table(self):
        with self.assertRaises(RuntimeError):
            sel.select(self.root, 'no-such-commit')
        bad = self.root / 'bad.json'
        bad.write_text(json.dumps({'groups': {'docs': {}}, 'rules': [{'match': '*.md', 'group': 'docs'}]}))
        with self.assertRaises(ValueError):
            sel.select(self.root, self.base, table=bad)
        bad.write_text(json.dumps({'groups': {'x': {'checks': ['nope']}}, 'rules': [{'match': '*', 'group': 'x'}]}))
        with self.assertRaises(ValueError):
            sel.select(self.root, self.base, table=bad)

    def test_real_table_is_valid(self):
        groups, rules = sel.load_table()
        self.assertEqual(rules[-1]['group'], 'full')
        self.assertEqual(sel.classify('03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/damage.gd', rules), 'battle')
        self.assertEqual(sel.classify('03_再刷重制_Godot/04_验证/测量接受/x.json', rules), 'converter')
        self.assertEqual(sel.classify('02_内容与素材/x.png', rules), 'full')
        sections, merge_base = sel.load_options()
        self.assertTrue(sections['enabled'] and merge_base)
        self.assertEqual(sections['file'], str(TOOLS / 'xiyou_slice.json'))


class EventCompareShardTests(unittest.TestCase):
    """tools-compare-split：xiyou_event_compare 按用例序号取余分段，真实 tests/ 里的分段场景必须凑成完整一圈
    （同一个 shards、shard 恰好 0..shards-1 各一份、基础场景是第 0 段），选测映射用 xiyou_event_compare*.tscn 一次选全。"""
    def test_segments_form_complete_ring(self):
        tests = HERE.parent / '01_Godot工程/tests'
        scenes = sorted(tests.glob('xiyou_event_compare*.tscn'))
        got = {}
        for sc in scenes:
            text = sc.read_text()
            self.assertIn('res://tests/xiyou_event_compare.gd', text, sc.name)
            n = re.search(r'^shards = (\d+)$', text, re.M)
            k = re.search(r'^shard = (\d+)$', text, re.M)
            got[sc.name] = (int(n.group(1)) if n else 1, int(k.group(1)) if k else 0)
        self.assertEqual(got['xiyou_event_compare.tscn'][1], 0)
        total = got['xiyou_event_compare.tscn'][0]
        self.assertEqual({v[0] for v in got.values()}, {total}, got)
        self.assertEqual(sorted(v[1] for v in got.values()), list(range(total)), got)

    def test_selection_table_uses_glob_not_bare_scene(self):
        text = (HERE / '选测对照.json').read_text()
        self.assertNotIn('"xiyou_event_compare.tscn"', text)
        self.assertIn('xiyou_event_compare*.tscn', text)


class TroopProbeGroupTests(unittest.TestCase):
    """tools-merge-args3（八戒 11-07）：改 troop_event_probe.cjs 原来归整组 converter，漏掉直接比它产物的 xiyou_troop_events*。"""
    def test_troop_probe_selects_troop_event_scenes(self):
        groups, rules = sel.load_table()
        probe = '03_再刷重制_Godot/03_转换工具/mv_oracle/troop_event_probe.cjs'
        self.assertEqual(sel.classify(probe, rules), 'troop_probe')
        self.assertEqual(sel.classify('03_再刷重制_Godot/03_转换工具/mv_oracle/troop_condition_probe.cjs', rules), 'converter')
        scenes = groups['troop_probe']['scenes']
        self.assertIn('xiyou_troop_events*.tscn', scenes)
        self.assertTrue(set(groups['converter']['scenes']) <= set(scenes))      # 不比 converter 少
        tests = HERE.parent / '01_Godot工程/tests'
        if tests.is_dir():
            self.assertTrue(list(tests.glob('xiyou_troop_events*.tscn')))


class EntryGroupTests(Fixture):
    """tools83：modes/xiyou/entry.gd 原来没有规则，改它被判成整轮；现在归 entry 组，只跑入口、标题、发行版冒烟那一组。"""
    ENTRY = PROJECT / 'modes/xiyou/entry.gd'
    SCENES = ['xiyou_entry_release', 'xiyou_key_smoke', 'xiyou_reincarnation_entry', 'xiyou_save_page', 'xiyou_platform', 'xiyou_input_handled', 'xiyou_flow']

    def setUp(self):
        super().setUp()
        self.put(self.ENTRY, 'extends Control\n')
        self.put(PROJECT / 'modes/xiyou/entry.tscn', '[gd_scene]\n')
        for name in self.SCENES:
            self.scene(name, 'pass')
        self.scene('xiyou_title_extra', 'const E = "res://modes/xiyou/entry.gd"')     # 只靠引用选进来
        self.commit('entry')
        self.base = self.g('rev-parse', 'HEAD')

    def test_real_table_classifies_entry_files(self):
        groups, rules = sel.load_table()
        self.assertEqual(sel.classify(str(self.ENTRY), rules), 'entry')
        self.assertEqual(sel.classify(str(PROJECT / 'modes/xiyou/entry.tscn'), rules), 'entry')
        self.assertEqual(sel.classify(str(PROJECT / 'modes/xiyou/entry.gd.uid')[:-4], rules), 'entry')
        self.assertEqual(sel.classify(str(PROJECT / 'modes/xiyou/other.gd'), rules), 'full')     # 只管 entry，不顺带放宽别的

    def test_entry_change_selects_entry_scenes_not_full(self):
        self.put(self.ENTRY, 'extends Control\n# changed\n')
        s = self.pick()
        self.assertFalse(s.get('full'), s)
        names = {x[:-5] for x in s['scenes']}
        for must in ['xiyou_entry_release', 'xiyou_key_smoke', 'xiyou_reincarnation_entry', 'xiyou_platform', 'xiyou_title_extra', 'ui_smoke', 'xiyou_event_compare']:
            self.assertIn(must, names, must)
        self.assertNotIn('xiyou_rules', names)
        self.assertNotIn('xiyou_battle', names)

    def test_entry_scene_file_change_also_narrow(self):
        self.put(PROJECT / 'modes/xiyou/entry.tscn', '[gd_scene]\n# changed\n')
        s = self.pick()
        self.assertFalse(s.get('full'), s)
        self.assertIn('xiyou_entry_release', {x[:-5] for x in s['scenes']})

    def test_real_entry_scenes_exist(self):
        tests = HERE.parent / '01_Godot工程/tests'
        if not tests.is_dir():
            self.skipTest('没有工程目录')
        for pat in json.loads((HERE / '选测对照.json').read_text())['groups']['entry']['scenes']:
            self.assertTrue(list(tests.glob(pat)), '入口组的场景没有对应测试：' + pat)


SLICE = TOOLS / 'xiyou_slice.json'
RULES = ['xiyou_rules.tscn', 'xiyou_rules_d1b.tscn', 'xiyou_rules_d2.tscn']


class SliceFixture(Fixture):
    def setUp(self):
        super().setUp()
        self.slice = {'说明': 'x', 'maps': [1, 2], 'keepEvents': {'1': '*'}, 'troops': [5], 'actors': [1], 'extraImages': ['system/a']}
        self.put(SLICE, json.dumps(self.slice, indent=2) + '\n')
        self.scene('xiyou_lobby_shops', 'var k = XMapScene.slice().get("keepEvents", {})')
        self.scene('xiyou_panels', 'panels')
        self.commit('slice')
        self.base = self.g('rev-parse', 'HEAD')

    def edit(self, **changes):
        self.put(SLICE, json.dumps({**self.slice, **changes}, indent=2) + '\n')


class SliceSectionTests(SliceFixture):
    """xiyou_slice.json 按顶层键细分（用户 2026-10-26）。"""

    def test_maps_only_runs_event_compare_and_floors(self):
        self.edit(maps=[1, 2, 69], keepEvents={'1': '*', '69': '*'})
        s = self.pick()
        self.assertFalse(s['full'])
        self.assertEqual(s['scenes'], ['xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn', 'xiyou_floor_a.tscn', 'xiyou_lobby_shops.tscn'])
        self.assertEqual(s['checks'], ['content', 'guards', 'tools'])
        self.assertIn('keepEvents、maps', s['reasons'][0][1])

    def test_troops_only_runs_rules(self):
        self.edit(troops=[5, 6])
        s = self.pick()
        self.assertEqual(s['scenes'], ['xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn'] + RULES)
        self.assertEqual(s['checks'], ['content', 'guards', 'same_source', 'tools'])

    def test_maps_and_troops_take_the_union(self):
        self.edit(maps=[1, 2, 69], troops=[5, 6])
        s = self.pick()
        self.assertEqual(s['scenes'], ['xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn', 'xiyou_floor_a.tscn'] + RULES)
        self.assertEqual(s['checks'], ['content', 'guards', 'same_source', 'tools'])
        self.assertEqual(len(s['reasons']), 2)

    def test_images_only_runs_ui(self):
        self.edit(extraImages=['system/a', 'system/b'])
        s = self.pick()
        self.assertEqual(s['scenes'], ['ui_smoke.tscn', 'xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn', 'xiyou_panels.tscn'])
        self.assertEqual(s['checks'], ['guards', 'tools'])

    def test_sv_folders_is_asset_key_not_converter(self):
        """tools37：extraSvFolders（导出时拷的 SV 战斗图文件夹）原来不在键表里，一改就退回整组 converter（rules 全部段）；现归图像组。"""
        self.edit(extraSvFolders=['UserSV_A'])
        s = self.pick()
        self.assertEqual(s['scenes'], ['ui_smoke.tscn', 'xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn', 'xiyou_panels.tscn'])
        self.assertFalse(set(RULES) & set(s['scenes']))

    def test_bad_json_and_unknown_key_fall_back_to_converter(self):
        self.put(SLICE, '{"maps": [1, 2, 69],\n')
        s = self.pick()
        self.assertTrue(set(RULES) <= set(s['scenes']))
        self.assertIn('新版 JSON 解析失败', s['reasons'][0][1])
        self.edit(newKey=1)
        s = self.pick()
        self.assertTrue(set(RULES) <= set(s['scenes']))
        self.assertIn('未知键 newKey', s['reasons'][0][1])
        (self.root / SLICE).unlink()
        self.assertIn('切片文件被删除', self.pick()['reasons'][0][1])

    def test_format_only_selects_nothing(self):
        self.put(SLICE, json.dumps(self.slice) + '\n')
        s = self.pick()
        self.assertEqual((s['full'], s['scenes'], s['checks']), (False, [], []))

    def test_switch_off_restores_whole_converter(self):
        table = json.loads((HERE / '选测对照.json').read_text())
        table['sliceSections']['enabled'] = False
        off = self.root / 'off.json'
        off.write_text(json.dumps(table))
        self.edit(maps=[1, 2, 69])
        s = sel.select(self.root, self.base, table=off)
        self.assertTrue(set(RULES) <= set(s['scenes']))
        self.assertEqual(s['reasons'][0][1], 'converter')

    def test_head_replay(self):
        self.edit(maps=[1, 2, 69])
        self.commit('maps')
        s = self.pick(head=self.g('rev-parse', 'HEAD'))
        self.assertEqual(s['scenes'], ['xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn', 'xiyou_floor_a.tscn'])


class FloorNarrowTests(SliceFixture):
    """切片 maps／keepEvents 改动时楼层专项按图号收窄（哪吒_3，2026-10-26）。"""
    def setUp(self):
        super().setUp()
        self.scene('xiyou_floor_reach069', '## 通天之上（Map069）\nconst MAP := 69\n')
        self.scene('xiyou_floor_gate', 'func t():\n\tvar s := _start(4, 1, 1)\n\tawait _wait_map(88)\n')
        self.scene('xiyou_floor_goto', '_goto(31, 9, 9, 2, 18, Vector2i(9, 12))')
        self.scene('xiyou_floor_run', '## 楼层表从内容数据推出（Map004 大厅）')
        self.scene('xiyou_map186', '## Map186\n')
        self.scene('xiyou_flow', 'flow')
        self.commit('floors')
        self.base = self.g('rev-parse', 'HEAD')

    def test_added_map_picks_only_its_floor(self):
        self.edit(maps=[1, 2, 69])
        self.assertEqual(self.pick()['scenes'], ['xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn', 'xiyou_floor_a.tscn', 'xiyou_floor_reach069.tscn',
                                                 'xiyou_floor_run.tscn', 'xiyou_flow.tscn'])

    def test_code_refs_and_keep_events_edit(self):
        self.edit(keepEvents={'1': '*', '88': [3]})
        self.assertIn('xiyou_floor_gate.tscn', self.pick()['scenes'])
        self.edit(maps=[1, 2, 18])
        s = self.pick()['scenes']
        self.assertIn('xiyou_floor_goto.tscn', s)
        self.assertNotIn('xiyou_floor_gate.tscn', s)

    def test_map_without_floor_test_picks_no_specific_floor(self):
        self.edit(maps=[1, 2, 300])
        s = self.pick()
        self.assertEqual(s['scenes'], ['xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn', 'xiyou_floor_a.tscn', 'xiyou_floor_run.tscn', 'xiyou_flow.tscn'])
        self.assertIn('按图号 300 收窄', s['reasons'][0][1])

    def test_removed_map_counts(self):
        self.put(SLICE, json.dumps({**self.slice, 'maps': [1, 2, 186]}, indent=2) + '\n')
        self.commit('add 186')
        self.base = self.g('rev-parse', 'HEAD')
        self.edit(maps=[1, 2])
        self.assertIn('xiyou_map186.tscn', self.pick()['scenes'])

    def test_unparsed_structure_does_not_narrow(self):
        self.edit(maps=[1, 2, 'x'])
        self.assertIn('xiyou_map186.tscn', self.pick()['scenes'])

    def test_switch_off_restores_all_floors(self):
        table = json.loads((HERE / '选测对照.json').read_text())
        table['sliceSections']['narrowFloorsByMap']['enabled'] = False
        off = self.root / 'off.json'
        off.write_text(json.dumps(table))
        self.edit(maps=[1, 2, 69])
        s = sel.select(self.root, self.base, table=off)
        self.assertTrue({'xiyou_floor_gate.tscn', 'xiyou_floor_goto.tscn', 'xiyou_map186.tscn'} <= set(s['scenes']))
        self.assertNotIn('收窄', s['reasons'][0][1])

    def test_floor_with_unrecognized_map_refs_is_kept(self):
        """沙僧第八期 F1／P2：认出一张图就当集合完整、按交集删场景，漏了 MAPS 表里的出口图（unknown160 漏 32）、
        HUB 常量（floor30_seeker 漏 4）。脚本里出现改动图号的整数字面量就保留；preload 的 tests/ 脚本一并看（tools24）。"""
        self.scene('xiyou_floor_unknown160', '## 未知之地（Map160）\nconst MAPS := {"exits": [[1, 32], [2, 33]]}\n'
                   'func t(dest):\n\tawait _wait_map(dest[1])\n')
        self.scene('xiyou_floor30_seeker', 'const HUB := 4\nfunc t():\n\t_start(55, 1, 1)\n\tawait _wait_map(HUB)\n')
        self.scene('xiyou_floor_helped', 'const R := preload("res://tests/xiyou_helper_x.gd")\nfunc t():\n\t_start(56, 1, 1)\n')
        self.put(TESTS / 'xiyou_helper_x.gd', 'extends Node\nfunc go():\n\tawait _wait_map(77)\n')
        self.commit('f1 fixtures')
        self.base = self.g('rev-parse', 'HEAD')
        for maps, scene in [([1, 2, 32], 'xiyou_floor_unknown160.tscn'), ([1, 2, 4], 'xiyou_floor30_seeker.tscn'),
                            ([1, 2, 77], 'xiyou_floor_helped.tscn')]:
            self.edit(maps=maps)
            s = self.pick()['scenes']
            self.assertIn(scene, s, maps)
            self.assertNotIn('xiyou_floor_reach069.tscn', s)                       # 仍能收窄：69 号没改
        self.edit(maps=[1, 2, 160])
        self.assertNotIn('xiyou_floor30_seeker.tscn', self.pick()['scenes'])

    def test_literal_guard_switch_off_restores_old_rule(self):
        self.scene('xiyou_floor30_seeker', 'const HUB := 4\nfunc t():\n\t_start(55, 1, 1)\n\tawait _wait_map(HUB)\n')
        self.commit('seeker')
        self.base = self.g('rev-parse', 'HEAD')
        table = json.loads((HERE / '选测对照.json').read_text())
        table['sliceSections']['narrowFloorsByMap']['anyLiteral'] = False
        off = self.root / 'off.json'
        off.write_text(json.dumps(table))
        self.edit(maps=[1, 2, 4])
        self.assertNotIn('xiyou_floor30_seeker.tscn', sel.select(self.root, self.base, table=off)['scenes'])
        self.assertIn('xiyou_floor30_seeker.tscn', self.pick()['scenes'])

    def test_real_f1_counterexamples_are_kept(self):
        tests = sel.Tests(HERE.parent.parent)
        self.assertTrue(tests.mentions('xiyou_floor_unknown160.tscn', {32}))
        self.assertTrue(tests.mentions('xiyou_floor30_seeker.tscn', {4}))

    def test_real_tests_reference_their_maps(self):
        tests = sel.Tests(HERE.parent.parent)
        self.assertEqual(tests.map_ids('xiyou_floor_reach069.tscn') >= {69, 71, 88, 89, 91, 112}, True)
        self.assertEqual(tests.map_ids('xiyou_map186_b.tscn') >= {186}, True)


class MergeBaseTests(Fixture):
    """车道 --affected main 而 main 已前进：只算本分支自己的改动。"""
    def test_lane_ignores_main_progress_unless_switched_off(self):
        self.g('switch', '-q', '-c', 'lane')
        self.put(Path('00_项目管理/交接板.md'), '# lane\n')
        self.commit('lane docs')
        self.g('switch', '-q', 'main')
        self.put(CORE / 'battler.gd', 'class_name XBattler\n# main moved\n')
        self.commit('main battle')
        self.g('switch', '-q', 'lane')
        s = sel.select(self.root, 'main')
        self.assertEqual(s['files'], ['00_项目管理/交接板.md'])
        self.assertIn('分叉点', s['base'])
        table = json.loads((HERE / '选测对照.json').read_text())
        table['mergeBase'] = False
        off = self.root / 'off.json'
        off.write_text(json.dumps(table))
        s = sel.select(self.root, 'main', table=off)
        self.assertIn(str(CORE / 'battler.gd'), s['files'])
        self.assertEqual(sel.select(self.root, self.base)['base'], self.base)  # 基准是祖先：照旧

    def test_stale_lane_gets_merge_main_notice_only_when_main_moved_gd(self):
        """tools53：分叉点之后 main 改过 .gd 才提示先合 main；只改文档或基准是祖先时不提示。"""
        self.g('switch', '-q', '-c', 'lane')
        self.put(Path('00_项目管理/交接板.md'), '# lane\n')
        self.commit('lane docs')
        self.g('switch', '-q', 'main')
        self.put(Path('00_项目管理/变更记录.md'), '# log\n')
        self.commit('main docs')
        self.g('switch', '-q', 'lane')
        self.assertEqual(sel.select(self.root, 'main')['notice'], '')
        self.g('switch', '-q', 'main')
        self.put(CORE / 'battler.gd', 'class_name XBattler\n# main moved\n')
        self.commit('main battle')
        self.g('switch', '-q', 'lane')
        s = sel.select(self.root, 'main')
        self.assertIn('git merge main', s['notice'])
        out = io.StringIO()
        sel.report(s, out)
        self.assertIn('先 git merge main 再选测', out.getvalue())
        self.g('merge', '-q', 'main', '-m', 'merge main')
        self.assertEqual(sel.select(self.root, 'main')['notice'], '')


class ProbeNarrowTests(Fixture):
    """tools62：只改单个 mv_oracle 探针时，只选引用探针名／产物名的场景；公共部分、找不到引用、转换器读产物、开关关掉都退回整组 converter。"""

    def setUp(self):
        super().setUp()
        self.put(TOOLS / '同步正式西游.py', "PROBES = [\n    (['orb_probe.cjs'], ['orbs.json']),\n    (['multi_probe.cjs'], ['a.json', 'b.json']),\n]\n")
        self.put(TOOLS / 'mv_oracle/multi_probe.cjs', '// m\n')
        self.put(TOOLS / 'mv_oracle/foo_probe.cjs', '// foo\n')
        self.put(TOOLS / 'mv_oracle/lonely_probe.cjs', '// lonely\n')
        self.put(TOOLS / 'mv_oracle/shared/util.cjs', '// shared\n')
        self.put(TOOLS / 'mv_oracle/host.cjs', '// host\n')
        self.put(TESTS / 'fixtures/foo_oracle.json', '{}\n')
        self.put(TESTS / 'fixtures/lonely_oracle.json', '{}\n')
        self.scene('xiyou_foo', 'const F = "res://tests/fixtures/foo_oracle.json"')
        self.scene('xiyou_multi', 'const F = "res://modes/xiyou/generated/oracle/b.json"')
        self.commit('probe fixture')
        self.base = self.g('rev-parse', 'HEAD')

    def scenes(self, narrow='1', rel=None, text='// edit\n'):
        self.put(TOOLS / (rel or 'mv_oracle/orb_probe.cjs'), text)
        with mock.patch.dict(os.environ, {'XIYOU_PROBE_NARROW': narrow}):
            return {x[:-5] for x in self.pick()['scenes']}

    def test_registered_probe_selects_only_its_product_users(self):
        new, old = self.scenes('1'), self.scenes('0')
        self.assertEqual(new, {'xiyou_orbs'})
        self.assertIn('xiyou_rules_d2', old)
        self.assertEqual(self.pick()['checks'], ['content', 'guards', 'same_source', 'tools'])
        self.assertIn('单个探针 orb_probe.cjs，产物 orbs.json', ' '.join(r[1] for r in self.pick()['reasons']))

    def test_fixture_probe_selects_fixture_users(self):
        self.assertEqual(self.scenes('1', 'mv_oracle/foo_probe.cjs'), {'xiyou_foo'})
        self.assertIn('xiyou_rules_d2', self.scenes('0', 'mv_oracle/foo_probe.cjs'))

    def test_second_output_of_multi_output_probe_counts(self):
        self.assertEqual(self.scenes('1', 'mv_oracle/multi_probe.cjs'), {'xiyou_multi'})

    def test_shared_and_host_stay_converter(self):
        for rel in ('mv_oracle/shared/util.cjs', 'mv_oracle/host.cjs'):
            self.assertIn('xiyou_rules_d2', self.scenes('1', rel), rel)

    def test_no_reference_falls_back_to_converter(self):
        self.assertEqual(sel.probe_outputs(self.root, self.base, 'lonely_probe.cjs', sel.load_probe_narrow()), ['lonely_oracle.json'])
        self.assertIn('xiyou_rules_d2', self.scenes('1', 'mv_oracle/lonely_probe.cjs'))

    def test_converter_script_reading_product_falls_back(self):
        self.put(TOOLS / 'xiyou_convert.py', "x = 'orbs.json'\n")
        self.commit('converter reads product')
        self.base = self.g('rev-parse', 'HEAD')
        self.assertIn('xiyou_rules_d2', self.scenes('1'))

    def test_read_only_checkers_do_not_block_narrowing(self):
        self.put(TOOLS / 'oracle_additions.py', "x = 'orbs.json'\n")
        self.commit('checker reads product')
        self.base = self.g('rev-parse', 'HEAD')
        self.assertEqual(self.scenes('1'), {'xiyou_orbs'})

    def test_excluded_probe_stays_converter(self):
        self.put(TOOLS / 'mv_oracle/slice_probe.cjs', '// s\n')
        self.commit('slice probe')
        self.base = self.g('rev-parse', 'HEAD')
        self.assertIn('xiyou_rules_d2', self.scenes('1', 'mv_oracle/slice_probe.cjs'))

    def test_env_switch_off_restores_converter(self):
        """tools62 回退开关之一：环境变量 XIYOU_PROBE_NARROW=0（回退开关覆盖.py 认字面量写法）。"""
        with mock.patch.dict(os.environ, {'XIYOU_PROBE_NARROW': '0'}):
            self.put(TOOLS / 'mv_oracle/orb_probe.cjs', '// edit\n')
            self.assertIn('xiyou_rules_d2', {x[:-5] for x in self.pick()['scenes']})

    def test_table_switch_off_restores_converter(self):
        """tools62 回退开关之二：对照表 probeNarrow.enabled = false。"""
        table = json.loads((HERE / '选测对照.json').read_text())
        table['probeNarrow']['enabled'] = False
        off = self.root / 'off.json'
        off.write_text(json.dumps(table))
        self.put(TOOLS / 'mv_oracle/orb_probe.cjs', '// edit\n')
        self.assertIn('xiyou_rules_d2', {x[:-5] for x in sel.select(self.root, self.base, table=off)['scenes']})

    def test_real_table_probes_mostly_narrow(self):
        """真实资料库：152 个探针里除公共名单外，只有无产物、无引用的少数退回整组。"""
        root = HERE.parent.parent
        cfg = sel.load_probe_narrow()
        tests = sel.Tests(root)
        fell = []
        for p in sorted((root / TOOLS / 'mv_oracle').glob('*_probe.cjs')):
            if p.name in cfg['excludeProbes']:
                continue
            outs = sel.probe_outputs(root, 'HEAD', p.name, cfg)
            if not outs or not tests.refs([p.name] + outs):
                fell.append(p.name)
        self.assertLess(len(fell), 15, fell)


class ToolNarrowTests(Fixture):
    """fix6：03_转换工具 下只被工具读、入口链（同步、导出、新建工作树）不引用的文件，只跑工具回归＋引用它的测试；
    入口链引用（注释里提到不算）、开关关掉都回到整组 converter。"""

    def setUp(self):
        super().setUp()
        self.put(TOOLS / '同步正式西游.py', "import incremental_sync\nPROBES = [(['orb_probe.cjs'], ['orbs.json'])]\n# 见 只读工具.py\n")
        self.put(TOOLS / 'xiyou_export.py', "rows = open('presets.json')\n")
        self.put(TOOLS / 'incremental_sync.py', "x = 1\n")
        self.put(TOOLS / 'presets.json', '{}\n')
        self.put(TOOLS / '只读工具.py', "data = open('只读基线.json')\n")
        self.put(TOOLS / '只读基线.json', '{}\n')
        self.put(TOOLS / 'mv_oracle/orb_probe.cjs', '// 见 另一只读.py\n')
        self.put(TOOLS / '另一只读.py', 'y = 2\n')
        self.put(Path('03_再刷重制_Godot/07_开发环境/新建工作树.sh'), 'echo\n')
        self.scene('xiyou_chain', '# 只读工具.py 的用例')
        self.commit('tool fixture')
        self.base = self.g('rev-parse', 'HEAD')

    def scenes(self, rel, narrow='1'):
        self.put(TOOLS / rel, '# edit\n')
        with mock.patch.dict(os.environ, {'XIYOU_TOOL_NARROW': narrow}):
            picked = self.pick()
        return {x[:-5] for x in picked['scenes']}, picked

    def test_read_only_tool_runs_tools_and_its_tests(self):
        got, picked = self.scenes('只读工具.py')
        self.assertEqual(got, {'xiyou_chain'})
        self.assertEqual(picked['checks'], ['guards', 'tools'])
        self.assertIn('只读工具', ' '.join(r[1] for r in picked['reasons']))
        self.assertIn('xiyou_rules_d2', self.scenes('只读工具.py', '0')[0])

    def test_content_check_tools_keep_content(self):
        """fix7（审查 48 P2）：检查.sh 里挂在 content 下的空绿扫描、基线、补预设批量，收窄后仍带 content，不选整组 converter。"""
        for rel in ('事件空绿扫描.py', '事件空绿基线.json', '补预设批量.py'):
            got, picked = self.scenes(rel)
            self.assertEqual(sorted(picked['checks']), ['content', 'guards', 'tools'], rel)
            self.assertNotIn('xiyou_rules_d2', got, rel)

    def test_read_only_data_and_comment_mentions(self):
        self.assertNotIn('xiyou_rules_d2', self.scenes('只读基线.json')[0])   # 只被只读工具读
        self.assertNotIn('xiyou_rules_d2', self.scenes('另一只读.py')[0])     # 只在探针注释里提到

    def test_pipeline_files_stay_converter(self):
        for rel in ('incremental_sync.py', 'presets.json', 'xiyou_export.py'):
            self.assertIn('xiyou_rules_d2', self.scenes(rel)[0], rel)

    def test_table_switch_off_restores_converter(self):
        """fix6 回退开关：对照表 toolNarrow.enabled = false。"""
        table = json.loads((HERE / '选测对照.json').read_text())
        table['toolNarrow']['enabled'] = False
        off = self.root / 'off.json'
        off.write_text(json.dumps(table))
        self.put(TOOLS / '只读工具.py', '# edit\n')
        self.assertIn('xiyou_rules_d2', {x[:-5] for x in sel.select(self.root, self.base, table=off)['scenes']})

    def test_short_ascii_stem_needs_whole_word(self):
        """seg-a5 合并：子目录里 nb.py、sim.py 这类短模块名不能被 simple、unbind 子串拖进入口链；开关关掉回到子串。"""
        self.assertFalse(sel._mentions('x = simple(1); unbind()', 'sim'))
        self.assertFalse(sel._mentions('unbind()', 'nb'))
        self.assertTrue(sel._mentions('import sim\nsim.run()', 'sim'))
        self.assertTrue(sel._mentions('用 事件写法覆盖.py 出门', '事件写法覆盖.py'))
        self.assertTrue(sel._mentions('读事件空绿扫描的结果', '事件空绿扫描'))
        os.environ['XIYOU_TOOL_NARROW_WORD'] = '0'
        try:
            self.assertTrue(sel._mentions('x = simple(1)', 'sim'))
        finally:
            del os.environ['XIYOU_TOOL_NARROW_WORD']

    def test_real_repo_read_only_set(self):
        """真实资料库：入口链碰不到的顶层文件里有悟空提的两个只读工具，转换器与同步本身不在里面。"""
        root = HERE.parent.parent
        cfg = sel.load_tool_narrow()
        pipe = sel.pipeline_files(root, 'HEAD', cfg)
        name = lambda n: str(TOOLS / n)
        for n in ('解锁链表.py', '补预设批量.py', '事件空绿基线.json'):
            self.assertNotIn(name(n), pipe, n)
        for n in ('xiyou_export.py', '同步正式西游.py', 'incremental_sync.py', 'event_presets.json', 'xiyou_slice.json'):
            self.assertIn(name(n), pipe, n)


class HookLineTests(Fixture):
    """tools54：核心文件里只加「调用专属模块」的钩子行时，只选冒烟场景＋引用这些模块的测试；改了别的逻辑、开关关掉、认不出就退回按文件整组。"""

    def setUp(self):
        super().setUp()
        self.put(CORE / 'hooked.gd', 'class_name XToji\n')
        self.scene('xiyou_hooked', 'XToji.go()')
        self.scene('xiyou_big', 'XBattler.new()')
        self.scene('xiyou_determinism', 'XBattler.new()')
        self.put(CORE / 'battler.gd', 'class_name XBattler\nfunc f(d):\n\tvar a = 1\n\treturn a\n')
        self.commit('hook fixture')
        self.base = self.g('rev-parse', 'HEAD')

    def edit(self, extra):
        self.put(CORE / 'battler.gd', 'class_name XBattler\nfunc f(d):\n\tvar a = 1\n' + extra + '\treturn a\n')
        self.commit('lane')

    def scenes(self, hooks='1'):
        with mock.patch.dict(os.environ, {'XIYOU_HOOKS': hooks}):
            return {x[:-5] for x in self.pick()['scenes']}

    def test_hook_only_narrows_to_smoke_and_module_users(self):
        self.edit('\tXToji.go()  # 钩子\n')
        new, old = self.scenes('1'), self.scenes('0')
        self.assertIn('xiyou_big', old)
        self.assertNotIn('xiyou_big', new)
        self.assertTrue({'xiyou_hooked', 'xiyou_determinism', 'xiyou_battle', 'xiyou_event_compare'} <= new)
        reasons = ' '.join(r[1] for r in self.pick()['reasons'])
        self.assertIn('只加钩子调用：XToji', reasons)

    def test_glue_lines_allowed_next_to_a_hook_call(self):
        self.edit('\tif XToji.has(d):\n\t\treturn {}\n')
        self.assertNotIn('xiyou_big', self.scenes('1'))

    def test_real_logic_change_falls_back(self):
        self.edit('\tXToji.go()\n\tvar hp = 1 + 2\n')
        self.assertIn('xiyou_big', self.scenes('1'))

    def test_hook_free_hunk_falls_back(self):
        self.edit('\tXToji.go()\n')
        self.put(CORE / 'battler.gd', 'class_name XBattler\nfunc f(d):\n\tvar a = 1\n\tXToji.go()\n\treturn a\nfunc g():\n\tvar hp = 3\n')
        self.commit('lane2')
        self.assertIn('xiyou_big', self.scenes('1'))

    def test_core_infrastructure_module_is_not_a_hook(self):
        self.edit('\tXDB.table("Skills")\n')
        self.assertIn('xiyou_big', self.scenes('1'))

    def edit_nar(self, extra):
        """加 extra 后，xiyou_big 还在不在（在＝没收窄）。"""
        self.edit(extra)
        return 'xiyou_big' in self.scenes('1')

    def test_p2_1_only_standalone_calls_narrow(self):
        """审查 35 P2-1：同一行有运算／赋值／分号、无条件 return 的都退回整组。"""
        for bad in ('\tvar k = XToji.f(1) * 2 + a.atk\n', '\ta = XToji.f(a) - 100\n', '\tXToji.go(); d.hp = 0\n',
                    '\tXToji.go() + 1\n', '\tXToji.go()\n\treturn a\n', '\tXToji.go()\n\treturn false\n',
                    '\tvar x := XToji.f()\n\treturn x\n', '\tvar x := XToji.f()\n\tif not x.is_empty():\n\t\treturn x + 1\n',
                    '\tvar x := XToji.f()\n\t\tif not x.is_empty():\n\t\t\treturn x\n', '\tif XToji.has(d):\n\t\ta = 3\n',
                    '\tif XToji.has(d) and a:\n\t\treturn\n', '\tif a:\n\t\tXToji.go()\n'):
            with self.subTest(bad=bad):
                self.assertTrue(self.edit_nar(bad), bad)
        for good in ('\tXToji.go(d, XDB.x(1) * 2)\n', '\tvar x := XToji.f(d)\n\tif not x.is_empty():\n\t\treturn x\n',
                     '\tif XToji.has(d):\n\t\treturn XToji.val(d)\n', '\tif XToji.has(d):\n\t\treturn false\n', '\tXToji.go()  # a; b\n'):
            with self.subTest(good=good):
                self.assertFalse(self.edit_nar(good), good)

    def test_p2_1_deleted_or_changed_lines_fall_back(self):
        self.put(CORE / 'battler.gd', 'class_name XBattler\nfunc f(d):\n\tvar a = 1\n\tXToji.old()\n\treturn a\n')
        self.commit('has hook')
        self.base = self.g('rev-parse', 'HEAD')
        self.put(CORE / 'battler.gd', 'class_name XBattler\nfunc f(d):\n\tvar a = 1\n\treturn a\n')   # 纯删钩子行
        self.commit('delete')
        self.assertIn('xiyou_big', self.scenes('1'))
        self.put(CORE / 'battler.gd', 'class_name XBattler\nfunc f(d):\n\tvar a = 1\n\tXToji.new_name()\n\treturn a\n')  # 改钩子行
        self.commit('change')
        self.assertIn('xiyou_big', self.scenes('1'))

    def test_p2_2_only_role_modules_are_hooks(self):
        """审查 35 P2-2：白名单外的（核心设施、新模块）一律不是钩子。"""
        for mod in ('XBattleRandom', 'XFormulaExecution', 'XFormulaContext', 'XFormulaProgram', 'XGlobalVars', 'XPower', 'XGear', 'XConfig',
                    'XActionSequence', 'XBattleCommonEvent', 'XBattleEventRunner', 'XShieldLedger', 'XEquipSuits', 'XActorModules',
                    'XModuleRegistry', 'XParamPlus', 'XImportedBalance', 'XBrandNewThing', 'XBinding', 'XBlackFlash'):
            with self.subTest(mod=mod):
                self.assertTrue(self.edit_nar('\t%s.go(d)\n' % mod), mod)

    def test_real_role_whitelist_matches_code(self):
        """白名单里每个模块在 core/ 下真有对应类，且头注释写着角色（编号或名字）。"""
        cfg = json.loads((HERE / '选测对照.json').read_text())['hookLines']
        core = HERE.parent / '01_Godot工程/modes/xiyou/core'
        if not core.is_dir():
            self.skipTest('没有工程目录')
        for mod in cfg['roleModules']:
            files = [f for f in core.glob('*.gd') if re.search(r'^class_name %s\b' % mod, f.read_text(), re.M)]
            self.assertEqual(len(files), 1, mod)
            head = '\n'.join(files[0].read_text().splitlines()[:8])
            self.assertTrue(re.search(r'\b1[0-9]{2}\b|璇|琦玉|奈叶|云裳|cat-sword', head), (mod, head))

    def escape_table(self, escapes):
        table = json.loads((HERE / '选测对照.json').read_text())
        table['escapes'] = escapes
        path = self.root / 'esc.json'
        path.write_text(json.dumps(table))
        return path

    def test_escapes_add_scenes_for_indirect_dependencies(self):
        """tools59：静态引用看不到的间接依赖（改 lonely.gd 会坏 xiyou_shop）记进 escapes，改到该文件就带上，抽样不砍。"""
        self.put(CORE / 'lonely.gd', 'class_name XLonely\n# changed\n')
        plain = sel.select(self.root, self.base, table=self.escape_table([]))
        self.assertNotIn('xiyou_shop.tscn', plain['scenes'])
        table = self.escape_table([{'files': [str(CORE / 'lonely.gd')], 'scenes': ['xiyou_shop.tscn'], '说明': '例'}])
        s = sel.select(self.root, self.base, table=table)
        self.assertIn('xiyou_shop.tscn', s['scenes'])
        self.assertTrue(any(r[1].startswith('escapes') for r in s['reasons']))
        self.put(CORE / 'lonely.gd', 'class_name XLonely\n')                                    # 没改它就不带
        self.put(CORE / 'orbs.gd', 'class_name XOrbs\n# changed\n')
        self.assertNotIn('xiyou_shop.tscn', sel.select(self.root, self.base, table=table)['scenes'])

    def test_escapes_table_validated_and_real_scenes_exist(self):
        for bad in ([{'files': [], 'scenes': ['a']}], [{'files': ['x'], 'scenes': []}], [{'files': ['x']}]):
            with self.assertRaises(ValueError):
                sel.load_table(self.escape_table(bad))
        real = json.loads((HERE / '选测对照.json').read_text()).get('escapes') or []
        tests = HERE.parent / '01_Godot工程/tests'
        if not tests.is_dir():
            self.skipTest('没有工程目录')
        for esc in real:
            for pat in esc['scenes']:
                self.assertTrue(list(tests.glob(pat)), '漏网回归集的场景没有对应测试：' + pat)

    def test_content_escapes_trigger_on_added_lines_any_dir(self):
        """T301：新增行含 set_input_as_handled／XKeyMap.handled 的 .gd，不论目录都带上 xiyou_input_handled（T288 skin_card 漏网例）。"""
        table = json.loads((HERE / '选测对照.json').read_text())
        ce = table['contentEscapes']
        self.assertTrue(any('xiyou_input_handled.tscn' in c['scenes'] for c in ce))
        table['contentEscapes'] = [dict(ce[0], scenes=['xiyou_shop.tscn'])]
        path = self.root / 'ce.json'
        path.write_text(json.dumps(table))
        self.put(CORE / 'lonely.gd', 'class_name XLonely\n# 无关改动\n')
        self.assertNotIn('xiyou_shop.tscn', sel.select(self.root, self.base, table=path)['scenes'])
        self.put(CORE / 'lonely.gd', 'class_name XLonely\nfunc f():\n\tget_viewport().set_input_as_handled()\n')
        s = sel.select(self.root, self.base, table=path)
        self.assertIn('xiyou_shop.tscn', s['scenes'])
        self.assertTrue(any(r[1].startswith('contentEscapes') for r in s['reasons']))
        self.put(CORE / 'lonely.gd', 'class_name XLonely\nfunc f():\n\tXKeyMap.handled(self)\n')
        self.assertIn('xiyou_shop.tscn', sel.select(self.root, self.base, table=path)['scenes'])
        self.put(CORE / 'lonely.gd', 'class_name XLonely\n')
        self.put(CORE / 'newpage.gd', 'extends Node\nfunc f():\n\tXKeyMap.handled(self)\n')  # 新文件（未跟踪）也算
        self.assertIn('xiyou_shop.tscn', sel.select(self.root, self.base, table=path)['scenes'])

    def test_content_escapes_table_validated(self):
        table = json.loads((HERE / '选测对照.json').read_text())
        for bad in ([{'pattern': '', 'scenes': ['a']}], [{'pattern': 'x', 'scenes': []}], [{'pattern': '(', 'scenes': ['a']}]):
            table['contentEscapes'] = bad
            path = self.root / 'ceb.json'
            path.write_text(json.dumps(table))
            with self.assertRaises((ValueError, re.error)):
                sel.load_table(path)

    def test_real_escape_state_effects_selects_status_power_panel(self):
        """rules4 漏网例：改 state_effects.gd 或其探针，必带 xiyou_status_power_panel（按文件，不靠 battle 组点名）。"""
        esc = json.loads((HERE / '选测对照.json').read_text())['escapes']
        self.assertTrue(any('xiyou_status_power_panel.tscn' in e['scenes'] and any(f.endswith('core/state_effects.gd') for f in e['files'])
                            for e in esc))

    def test_switch_off_restores_file_level_selection(self):
        self.edit('\tXToji.go()\n')
        self.assertIn('xiyou_big', self.scenes('0'))
        self.assertNotIn('xiyou_hooked', self.scenes('0'))

    def test_env_switch_literal_off(self):
        """O-153 回退开关之一：环境变量 XIYOU_HOOKS=0（回退开关覆盖.py 认字面量写法，tools56）。"""
        self.edit('\tXToji.go()\n')
        with mock.patch.dict(os.environ, {'XIYOU_HOOKS': '0'}):
            self.assertIn('xiyou_big', {x[:-5] for x in self.pick()['scenes']})

    def test_table_switch_off_restores_file_level_selection(self):
        """O-153 回退开关之二：对照表 hookLines.enabled = false。"""
        table = json.loads((HERE / '选测对照.json').read_text())
        table['hookLines']['enabled'] = False
        off = self.root / 'off.json'
        off.write_text(json.dumps(table))
        self.edit('\tXToji.go()\n')
        s = sel.select(self.root, self.base, table=off)
        self.assertIn('xiyou_big', {x[:-5] for x in s['scenes']})


class HookHistoryTests(unittest.TestCase):
    """tools54 回归例：用主线真实合并算新旧两种选法（不抽样）。新 ⊆ 旧 ∪ 冒烟场景；该合并专属的专项（各车道交付单里跑的）必须在新选法里；
    真改了核心逻辑的合并（296a571a honghuang2）新旧一样。tools57 收紧后只有 effc9fa4 还收窄，其余批次（含审查 35 点名的 5bbccdcc、f803fc1f）都退回整组。提交不在（浅克隆）就跳过。"""
    ROOT = HERE.parent.parent
    CASES = [  # (合并, 必选的专项, 是否应变窄)
        ('5bbccdcc', [], False),  # 闪避公式：改了核心行（有删改行、赋值），审查 35 P2 点名不该收窄
        ('f803fc1f', [], False),  # 护盾账本：核心设施 XShieldLedger 不是钩子，且改了 absorb_shield 行
        ('b5f3a0ce', ['xiyou_xuan_battle', 'xiyou_xuan_chart', 'xiyou_xuan_bind', 'xiyou_binding'], False),  # 收紧后退回整组（里面有赋值式钩子）
        ('c7b7f237', ['xiyou_heartsteel', 'xiyou_growth_forge', 'xiyou_growth_help'], False),  # XHeartsteel／XHubris 不是角色专属模块
        ('effc9fa4', ['xiyou_xuan_battle', 'xiyou_xuan_chart'], True),  # 仍是纯新增独立调用，窄一点点
        ('296a571a', [], False),
    ]

    def both(self, merge):
        try:
            base = subprocess.run(['git', '-C', str(self.ROOT), 'rev-parse', '--verify', '-q', merge + '^1'],
                                  capture_output=True, text=True, check=True).stdout.strip()
        except subprocess.CalledProcessError:
            self.skipTest('提交 %s 不在本克隆里' % merge)
        out = {}
        for flag in ('0', '1'):
            with mock.patch.dict(os.environ, {'XIYOU_HOOKS': flag}):
                out[flag] = sel.select(self.ROOT, base, head=merge, sample=False)
        return out['0'], out['1']

    def test_history_cases(self):
        for merge, must, narrower in self.CASES:
            old, new = self.both(merge)
            with self.subTest(merge=merge):
                tests = sel.Tests(self.ROOT, merge)
                groups, _ = sel.load_table()
                smoke = {x for pat in groups['battle_hooks']['scenes'] for x in tests.glob(pat)}
                self.assertEqual(sorted(set(new['scenes']) - set(old['scenes']) - smoke), [])  # 新选法只会多出冒烟场景
                missing = [m for m in must if m + '.tscn' not in new['scenes']]
                self.assertEqual(missing, [])
                if narrower:
                    self.assertLess(len(new['scenes']), len(old['scenes']))
                else:
                    self.assertEqual(new['scenes'], old['scenes'])


class SampleTests(Fixture):
    """tools43①：rules／smart_ai 每 4 段留 1 段，按提交号轮换；改了测试本身的段照跑；开关关掉回到全跑。"""
    def setUp(self):
        super().setUp()
        for part in ['d1c', 'd1d', 'd2b', 'd2c', 'd2d']:
            self.put(TESTS / ('xiyou_rules_%s.tscn' % part), '[ext_resource path="res://tests/xiyou_rules.gd" id="1"]\n')
        self.scene('xiyou_smart_ai', 'XBattler')
        for part in 'bcd':
            self.put(TESTS / ('xiyou_smart_ai_%s.tscn' % part), '[ext_resource path="res://tests/xiyou_smart_ai.gd" id="1"]\n')
        self.commit('eight rules parts, four smart_ai parts')
        self.base = self.g('rev-parse', 'HEAD')
        self.rules = ['xiyou_rules.tscn'] + ['xiyou_rules_%s.tscn' % p for p in ['d1b', 'd1c', 'd1d', 'd2', 'd2b', 'd2c', 'd2d']]
        self.ai = ['xiyou_smart_ai.tscn'] + ['xiyou_smart_ai_%s.tscn' % p for p in 'bcd']

    def test_battle_change_keeps_one_part_per_group(self):
        self.put(CORE / 'battler.gd', 'class_name XBattler\n# changed\n')
        s = self.pick()
        self.assertFalse(s['full'])
        kept = [x for x in s['scenes'] if x in self.rules]
        self.assertEqual(len(kept), 2)
        self.assertEqual(sorted(self.rules.index(x) // 4 for x in kept), [0, 1])  # 每个难度一段
        self.assertEqual(len([x for x in s['scenes'] if x in self.ai]), 1)
        self.assertEqual(sum(len(d) for *_, d in s['sampled']), 9)
        self.assertIn('xiyou_battle.tscn', s['scenes'])                     # 不在族里的照选
        import contextlib, io
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            sel.report(s, sys.stdout)
        self.assertIn('抽样', out.getvalue())
        self.assertIn('省 6 个', out.getvalue())

    def test_rotation_is_by_commit_and_covers_every_part(self):
        sample = sel.load_sample()
        seen = set()
        for seed in range(4):
            keep, _ = sel.apply_sample(self.rules, set(), self.rules, sample, seed)
            self.assertEqual(len(keep), 2)
            self.assertEqual(keep, sel.apply_sample(self.rules, set(), self.rules, sample, seed)[0])  # 同提交同结果
            seen.update(keep)
        self.assertEqual(seen, set(self.rules))
        self.put(CORE / 'battler.gd', 'class_name XBattler\n# changed\n')
        self.assertEqual(self.pick()['scenes'], self.pick()['scenes'])

    def test_four_consecutive_merges_cover_each_group(self):
        """审查 27 P3-1：主线一次合并占「合并＋收尾」两个第一父提交，被测提交常差 2（数全部提交一组只轮两段）；
        种子只数合并提交，连续 4 次合并（测的是收尾提交）正好轮完每组 4 段。"""
        self.put(CORE / 'battler.gd', 'class_name XBattler\n# changed\n')
        main_branch = self.g('rev-parse', '--abbrev-ref', 'HEAD')
        seen, seeds = set(), []
        for i in range(4):
            self.g('checkout', '-q', '-b', 'lane%d' % i)
            self.put(UI / 'nobody.gd', 'class_name XNobody\n# %d\n' % i)
            self.commit('lane %d' % i)
            self.g('checkout', '-q', main_branch)
            self.g('merge', '-q', '--no-ff', '-m', 'merge lane%d' % i, 'lane%d' % i)
            self.put(UI / 'nobody2.gd', 'class_name XNobody2\n# %d\n' % i)
            self.commit('closing %d' % i)                                   # 收尾提交：第一父上再多一个
            seeds.append(sel.sample_seed(self.root))
            seen.update(x for x in self.pick()['scenes'] if x in self.rules)
        self.assertEqual(seeds, list(range(seeds[0], seeds[0] + 4)))
        self.assertEqual(seen, set(self.rules))

    def test_changed_part_runs_and_represents_its_group(self):
        self.put(CORE / 'battler.gd', 'class_name XBattler\n# changed\n')
        self.put(TESTS / 'xiyou_rules_d2c.tscn', '[ext_resource path="res://tests/xiyou_rules.gd" id="1"]\n# edited\n')
        kept = [x for x in self.pick()['scenes'] if x in self.rules]
        self.assertIn('xiyou_rules_d2c.tscn', kept)
        self.assertEqual(len(kept), 2)
        self.put(TESTS / 'xiyou_rules.gd', 'extends Node\nXBattler\n# helper edited\n')
        self.assertEqual([x for x in self.pick()['scenes'] if x in self.rules], self.rules)  # 改了共用脚本：全跑

    def test_switches_and_uneven_family(self):
        self.put(CORE / 'battler.gd', 'class_name XBattler\n# changed\n')
        os.environ['XIYOU_SAMPLE'] = '0'
        try:
            self.assertEqual([x for x in self.pick()['scenes'] if x in self.rules], self.rules)
        finally:
            del os.environ['XIYOU_SAMPLE']
        table = json.loads((HERE / '选测对照.json').read_text())
        table['sample']['enabled'] = False
        off = self.root / 'off.json'
        off.write_text(json.dumps(table))
        self.assertEqual([x for x in sel.select(self.root, self.base, off)['scenes'] if x in self.rules], self.rules)
        self.assertEqual([x for x in sel.select(self.root, self.base, sample=False)['scenes'] if x in self.rules], self.rules)
        (self.root / TESTS / 'xiyou_smart_ai_d.tscn').unlink()             # 3 段不是 4 的整数倍：这一族不抽
        self.assertEqual([x for x in self.pick()['scenes'] if x.startswith('xiyou_smart_ai')], self.ai[:3])

    def test_full_selection_is_not_sampled(self):
        self.put(PROJECT / 'mystery.txt', 'x\n')
        s = self.pick()
        self.assertTrue(s['full'])
        self.assertEqual(s['sampled'], [])


reuse_spec = importlib.util.spec_from_file_location('reuse', HERE / '沿用车道.py')
reuse = importlib.util.module_from_spec(reuse_spec)
reuse_spec.loader.exec_module(reuse)


class ReuseTests(SampleTests):
    """tools43②：车道测过的提交 → 现在工作区的差异没波及的场景沿用；差异整轮、改了产物来源时一个都不沿用。"""
    def lane(self):
        self.put(UI / 'nobody.gd', 'class_name XNobody\n# lane\n')
        self.commit('lane work')
        return self.g('rev-parse', 'HEAD')

    def test_untouched_scenes_reuse_lane_result(self):
        c = self.lane()
        self.put(UI / 'shop.gd', 'class_name XShopScene\n# main moved\n')  # 合并后主线带来的改动波及 shop
        want = ['xiyou_shop.tscn', 'xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn', 'xiyou_battle.tscn']
        keep, used, notes = reuse.plan(self.root, self.base, want, {c: ('本机', {'xiyou_shop.tscn', 'xiyou_battle.tscn'}, set())}, sel)
        self.assertEqual(keep, ['xiyou_shop.tscn', 'xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn'])  # shop 被波及，event_compare 车道没测
        self.assertEqual(used, {'xiyou_battle.tscn': (c, '本机', 'xiyou_battle.tscn')})
        self.assertIn('沿用 %s（本机）1 个：xiyou_battle' % c[:9], reuse.summarize(used))

    def test_generated_inputs_or_full_diff_reuse_nothing(self):
        c = self.lane()
        self.put(TOOLS / 'xiyou_slice.json', '{"troops": [1]}\n')
        keep, used, notes = reuse.plan(self.root, self.base, ['xiyou_battle.tscn'], {c: ('本机', {'xiyou_battle.tscn'}, set())}, sel)
        self.assertEqual((keep, used), (['xiyou_battle.tscn'], {}))
        self.assertIn('产物来源', notes[0])
        self.g('checkout', '--', str(TOOLS / 'xiyou_slice.json'))
        self.put(PROJECT / 'mystery.txt', 'x\n')
        keep, used, notes = reuse.plan(self.root, self.base, ['xiyou_battle.tscn'], {c: ('本机', {'xiyou_battle.tscn'}, set())}, sel)
        self.assertEqual(used, {})
        self.assertIn('整轮', notes[0])

    def test_sampled_part_reuses_other_part_of_same_group(self):
        c = self.lane()
        keep, used, _ = reuse.plan(self.root, self.base, ['xiyou_rules_d1c.tscn', 'xiyou_rules_d2.tscn'],
                                   {c: ('本机', {'xiyou_rules_d1b.tscn'}, set())}, sel)
        self.assertEqual(keep, ['xiyou_rules_d2.tscn'])                    # 第二组车道一段也没测
        self.assertEqual(used['xiyou_rules_d1c.tscn'][2], 'xiyou_rules_d1b.tscn')

    def test_touched_part_is_not_replaced_by_group_mate(self):
        """审查 26 P2-1：差异只改了 d1c 这一段的 .tscn，C 时 d1b、d1c 都通过；d1c 被波及，不能拿 d1b 的旧结果顶掉。"""
        c = self.lane()
        self.put(TESTS / 'xiyou_rules_d1c.tscn', '[ext_resource path="res://tests/xiyou_rules.gd" id="1"]\n# edited\n')
        keep, used, _ = reuse.plan(self.root, self.base, ['xiyou_rules_d1c.tscn'],
                                   {c: ('本机', {'xiyou_rules_d1b.tscn', 'xiyou_rules_d1c.tscn'}, set())}, sel)
        self.assertEqual((keep, used), (['xiyou_rules_d1c.tscn'], {}))
        old = self.g('rev-parse', 'HEAD~1')                                 # 更早的 C 也一样：被波及就不替补
        keep, used, _ = reuse.plan(self.root, self.base, ['xiyou_rules_d1c.tscn'],
                                   {c: ('本机', {'xiyou_rules_d1c.tscn'}, set()), old: ('本机', {'xiyou_rules_d1b.tscn'}, set())}, sel)
        self.assertEqual(keep, ['xiyou_rules_d1c.tscn'])

    def test_failed_part_is_not_replaced_by_group_mate(self):
        """审查 27 P2-1 复现一：C 上 d1b 通过、d1c 跑了但失败，之后没改 d1c：d1c 要照跑，不能拿 d1b 的通过顶。"""
        c = self.lane()
        keep, used, _ = reuse.plan(self.root, self.base, ['xiyou_rules_d1c.tscn'],
                                   {c: ('本机', {'xiyou_rules_d1b.tscn'}, {'xiyou_rules_d1c.tscn'})}, sel)
        self.assertEqual((keep, used), (['xiyou_rules_d1c.tscn'], {}))

    def test_newer_failure_beats_older_pass(self):
        """审查 27 P2-1 复现二：旧提交通过、新提交失败，中间只改了无关文件：以新提交的失败为准，照跑。"""
        old = self.lane()
        self.put(UI / 'nobody.gd', 'class_name XNobody\n# second\n')
        self.commit('second')
        new = self.g('rev-parse', 'HEAD')
        recs = {new: ('本机', set(), {'xiyou_battle.tscn'}), old: ('本机', {'xiyou_battle.tscn'}, set())}
        keep, used, _ = reuse.plan(self.root, self.base, ['xiyou_battle.tscn'], recs, sel)
        self.assertEqual((keep, used), (['xiyou_battle.tscn'], {}))
        recs = {new: ('本机', {'xiyou_battle.tscn'}, set()), old: ('本机', set(), {'xiyou_battle.tscn'})}  # 反过来：新的通过就沿用
        keep, used, _ = reuse.plan(self.root, self.base, ['xiyou_battle.tscn'], recs, sel)
        self.assertEqual((keep, used), ([], {'xiyou_battle.tscn': (new, '本机', 'xiyou_battle.tscn')}))

    def test_cloud_failure_beats_older_pass(self):
        """审查 29 P3-4：云端没通过的运行也进失败集（failed 名单；没有就整份 sceneNames），新失败压过旧通过。"""
        self.assertEqual(reuse.cloud_sets({'passed': True, 'sceneNames': ['a.tscn', 'b.tscn']}), ({'a.tscn', 'b.tscn'}, set()))
        self.assertEqual(reuse.cloud_sets({'passed': False, 'sceneNames': ['a.tscn', 'b.tscn'], 'failed': ['b.tscn']}), (set(), {'b.tscn'}))
        self.assertEqual(reuse.cloud_sets({'passed': False, 'sceneNames': ['a.tscn', 'b.tscn'], 'failed': []}), (set(), {'a.tscn', 'b.tscn'}))
        self.assertEqual(reuse.cloud_sets({'passed': False, 'sceneNames': ['a.tscn']}), (set(), {'a.tscn'}))
        self.assertIsNone(reuse.cloud_sets({'passed': False}))
        old = self.lane()
        self.put(UI / 'nobody.gd', 'class_name XNobody\n# second\n')
        self.commit('second')
        new = self.g('rev-parse', 'HEAD')
        s = reuse.cloud_sets({'passed': False, 'sceneNames': ['xiyou_battle.tscn'], 'failed': ['xiyou_battle.tscn']})
        recs = {new: ('云端', s[0], s[1]), old: ('云端', {'xiyou_battle.tscn'}, set())}
        keep, used, _ = reuse.plan(self.root, self.base, ['xiyou_battle.tscn'], recs, sel)
        self.assertEqual((keep, used), (['xiyou_battle.tscn'], {}))

    def test_local_records_need_same_environment(self):
        sdir = self.root / 'state'
        (sdir / 'commit_results').mkdir(parents=True)
        now = {'godot': '4.5', 'generated': 'g1', 'timeout': 600}
        rec = dict(now, scenes={'a.tscn': True, 'b.tscn': False}, time='t')
        (sdir / 'commit_results/c1.json').write_text(json.dumps(rec))
        (sdir / 'commit_results/c2.json').write_text(json.dumps(dict(rec, generated='g2')))
        (sdir / 'commit_results/c3.json').write_text('not json')
        got = reuse.local_records(sdir, ['c1', 'c2', 'c3', 'c4'], now)
        self.assertEqual(list(got), ['c1'])
        self.assertEqual((got['c1'][1], got['c1'][2]), ({'a.tscn'}, {'b.tscn'}))  # 失败的也带出（审查 27 P2-1）

    def test_cli_disabled_and_note_file(self):
        import contextlib, io
        c = self.lane()
        note = self.root / '.git' / reuse.NOTE
        note.write_text('stale\n')
        out = io.StringIO()
        os.environ['XIYOU_REUSE_LANE'] = '0'
        try:
            with contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()):
                rc = reuse.main([self.base, '--root', str(self.root), '--godot', 'none', '--project', str(self.root / PROJECT),
                                 '--shell', 'xiyou_battle'])
        finally:
            del os.environ['XIYOU_REUSE_LANE']
        self.assertEqual(rc, 0)
        self.assertIn('REUSE_KEEP=(xiyou_battle.tscn)', out.getvalue())
        self.assertIn('REUSE_COUNT=0', out.getvalue())
        self.assertFalse(note.exists())                                      # 旧说明不留给收尾尾注


class CloudSkipTests(unittest.TestCase):
    """tools43②：云端计划读 Mac 推来的 refs/ci/skip/<提交>；没有、读坏都当空集合（照跑）。"""
    def test_skip_list(self):
        spec = importlib.util.spec_from_file_location('cloud', HERE / '云端选测.py')
        cloud = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(cloud)
        blobs = {}
        cloud.ls_remote = lambda remote, *refs, git_dir=None: {r: 'x' for r in refs if r in blobs}
        cloud.git = lambda *a, **k: blobs.get(cloud.SKIP_PREFIX + 'abc', '') if a[0] == 'cat-file' else ''
        self.assertEqual(cloud.skip_list('abc'), set())
        blobs[cloud.SKIP_PREFIX + 'abc'] = '["a.tscn", "b.tscn", 3]'
        self.assertEqual(cloud.skip_list('abc'), {'a.tscn', 'b.tscn'})
        blobs[cloud.SKIP_PREFIX + 'abc'] = 'oops'
        self.assertEqual(cloud.skip_list('abc'), set())


runner_spec = importlib.util.spec_from_file_location('runner', HERE / '并行测试.py')
runner = importlib.util.module_from_spec(runner_spec)
runner_spec.loader.exec_module(runner)


class CommitRecordTests(Fixture):
    """tools43②：并行测试.py 只在工程目录干净时按提交记账，环境变了不混旧行。"""
    def test_records_only_clean_commits(self):
        godot = self.root / 'fake_godot'
        godot.write_text('#!/bin/sh\necho 4.5.fake\n'); godot.chmod(0o755)
        (self.root / '.gitignore').write_text('fake_godot\nstate/\n' + str(PROJECT / 'modes/xiyou/generated') + '/\n')
        gen = self.root / PROJECT / 'modes/xiyou/generated'
        gen.mkdir(parents=True)
        (gen / 'a.json').write_text('{}')
        self.commit('ignore')
        sdir = self.root / 'state'
        sdir.mkdir()
        project = str(self.root / PROJECT)
        sha = runner.record_commit_results(project, sdir, str(godot), {'x.tscn': True})
        self.assertEqual(sha, self.g('rev-parse', 'HEAD'))
        rec = json.loads((sdir / 'commit_results' / (sha + '.json')).read_text())
        self.assertEqual((rec['godot'], rec['scenes']), ('4.5.fake', {'x.tscn': True}))
        runner.record_commit_results(project, sdir, str(godot), {'y.tscn': False})
        self.assertEqual(json.loads((sdir / 'commit_results' / (sha + '.json')).read_text())['scenes'], {'x.tscn': True, 'y.tscn': False})
        (gen / 'a.json').write_text('{"changed": 1}')                     # 产物变了：旧行作废
        runner.record_commit_results(project, sdir, str(godot), {'z.tscn': True})
        self.assertEqual(json.loads((sdir / 'commit_results' / (sha + '.json')).read_text())['scenes'], {'z.tscn': True})
        self.put(UI / 'shop.gd', 'dirty\n')                                # 有未提交改动：不记
        self.assertEqual(runner.record_commit_results(project, sdir, str(godot), {'x.tscn': True}), '')
        self.g('checkout', '--', str(UI / 'shop.gd'))
        self.put(TESTS / 'new.gd', 'x\n')                                  # 未跟踪的新文件也算不干净
        self.assertEqual(runner.record_commit_results(project, sdir, str(godot), {'x.tscn': True}), '')


# 替身名单不手维护（tools65）：从 检查.sh 解析它调用的脚本，除了下面「真身／专用替身」其余一律自动换成只记名字的替身。
# 车道给 检查.sh 加新检查（tools63、events2、fix4 三次）时不用再来改这里，否则 CheckerTests 要到总装合并才挂。
CHECK_SH = HERE / '检查.sh'
# 真身（原样复制）或本测试里专门写了行为的替身：不走通用替身
REAL_OR_CUSTOM = {'检查.sh', '选测.py', '长任务.py', '云端选测.py', '沿用车道.py', '占槽.py', 'guard_check.cjs', 'boot_check.cjs'}


def scripts_called_by_checker(text=None):
    """解析 检查.sh：返回 (07_开发环境 下被调用的脚本名, 03_转换工具 下被调用的脚本相对路径)，都不含 REAL_OR_CUSTOM。
    认两种写法：带 $ENV_DIR／$ROOT/03_转换工具 前缀的路径；内嵌 python 里 tools / '名字.py' 这类只剩文件名的，按名字在 07_开发环境 里找得到就算。"""
    text = CHECK_SH.read_text() if text is None else text
    ext = r'[\w.\u4e00-\u9fff/-]+\.(?:py|sh|cjs)'
    env = set(re.findall(r'\$\{?ENV_DIR\}?/(' + ext + ')', text))
    tools = set(re.findall(r'\$\{?ROOT\}?/03_再刷重制_Godot/03_转换工具/(' + ext + ')', text))
    code = re.sub(r'(?m)^\s*#.*$', '', text)                              # 整行注释里提到的脚本名不算调用
    for bare in re.findall(r"""['"]([\w\u4e00-\u9fff]+\.py)['"]""", code):
        if (HERE / bare).is_file():
            env.add(bare)
    return (sorted(n for n in env if n not in REAL_OR_CUSTOM), sorted(n for n in tools if Path(n).name not in REAL_OR_CUSTOM))


STUB_ENV, STUB_TOOLS = scripts_called_by_checker()
STUB_CHECKS = [n for n in STUB_ENV if n != '并行测试.py']   # 兼容旧名：07_开发环境 下的检查脚本替身（并行测试.py 另算）


class CheckerStubParseTests(unittest.TestCase):
    """替身名单自动解析（tools65）：检查.sh 新增一条检查，替身自动跟上；认不出的写法明确报错，不等总装合并才挂。"""
    def test_parse_finds_known_and_new_calls(self):
        env, tools = scripts_called_by_checker()
        self.assertGreaterEqual(len(env), 20)
        for known in ['测试插件备注覆盖.py', '补跑事件状态探针.py', '并行测试.py', '语法检查.py']:
            self.assertIn(known, env)
        self.assertIn('事件空绿扫描.py', tools)
        self.assertIn('ui_reference/guard_check.py', tools)
        for custom in REAL_OR_CUSTOM:
            self.assertNotIn(custom, env)
        # 模拟车道往 检查.sh 里加新检查：一个 07_开发环境 脚本、一个 03_转换工具 脚本
        patched = CHECK_SH.read_text() + (
            '\nwant tools && python3 "$ENV_DIR/测试全新检查.py" >/dev/null\n'
            'python3 "$ROOT/03_再刷重制_Godot/03_转换工具/新扫描/全新扫描.py" --check\n')
        env2, tools2 = scripts_called_by_checker(patched)
        self.assertEqual(sorted(set(env2) - set(env)), ['测试全新检查.py'])
        self.assertEqual(sorted(set(tools2) - set(tools)), ['新扫描/全新扫描.py'])

    def test_every_script_token_in_checker_is_covered(self):
        """检查.sh 里出现的每个 .py／.cjs 文件名都要在替身、真身或专用替身里；认不出的调用写法（变量拼路径等）在这里明确报出来。"""
        env, tools = scripts_called_by_checker()
        covered = set(env) | {Path(n).name for n in tools} | REAL_OR_CUSTOM | {'检查.sh'}
        text = re.sub(r'(?m)^\s*#.*$', '', CHECK_SH.read_text())           # 整行注释里提到的脚本名不算调用
        tokens = {Path(t).name for t in re.findall(r'[\w.\u4e00-\u9fff/-]+\.(?:py|cjs)\b', text)}
        tokens -= {'xiyou_check.py'}
        missing = sorted(tokens - covered)
        self.assertEqual(missing, [], '检查.sh 调用了替身解析认不出的脚本 %s：把调用写成 "$ENV_DIR/名字" 或 "$ROOT/03_再刷重制_Godot/03_转换工具/路径" 的形式，'
                                     '或在 测试选测.py 的 scripts_called_by_checker／REAL_OR_CUSTOM 里补上' % missing)


class CheckerTests(Fixture):
    """真实 检查.sh＋替身：每个被调用的脚本往 calls 里记一行名字。"""
    def setUp(self):
        super().setUp()
        self.calls = self.root / 'calls'
        env = self.root / ENV
        env.mkdir(parents=True, exist_ok=True)
        for name in ['检查.sh', '选测.py', '选测对照.json']:
            shutil.copy2(HERE / name, env / name)
        record = 'import sys, pathlib\nwith open(%r, "a") as f: f.write(pathlib.Path(sys.argv[0]).name + " " + " ".join(sys.argv[1:]) + "\\n")\n' % str(self.calls)
        for name in STUB_ENV:
            self.put(ENV / name, record)
        # 沿用车道.py 替身（tools43）：记一行；FAKE_REUSE_DROP 里的场景当作沿用（不再跑），其余原样交回
        self.put(ENV / '沿用车道.py', record + 'import os\nnames = sys.argv[sys.argv.index("--shell") + 1:]\n'
                 'drop = set(os.environ.get("FAKE_REUSE_DROP", "").split())\n'
                 'print("REUSE_KEEP=(%s)" % " ".join(n for n in names if n not in drop))\n'
                 'print("REUSE_COUNT=%d" % len([n for n in names if n in drop]))\n')
        # 占槽.py 替身：直接跑 -- 后面的命令（真的占槽要用真的 并行测试.py）
        self.put(ENV / '占槽.py', 'import subprocess, sys\nsys.exit(subprocess.run(sys.argv[sys.argv.index("--") + 1:]).returncode)\n')
        for rel in STUB_TOOLS:
            self.put(TOOLS / rel, record)
        self.put(TOOLS / 'mv_oracle/guard_check.cjs', 'require("fs").appendFileSync(%r, "guard_check.cjs\\n")\n' % str(self.calls))
        self.put(TOOLS / 'mv_oracle/boot_check.cjs', 'require("fs").appendFileSync(%r, "boot_check.cjs\\n");'
                 'console.log(JSON.stringify({db: true, modulesFailed: [], errors: []}))\n' % str(self.calls))
        (self.root / TOOLS / 'mv_oracle/node_modules').mkdir()
        godot = self.root / 'fake_godot'
        godot.write_text('#!/bin/zsh\necho godot >> %s\n' % self.calls); godot.chmod(0o755)
        self.godot = godot
        self.put(SUB / '开发编号.json', json.dumps({'current': 'dev.001'}))
        self.put(Path('00_项目管理/当前状态.json'), json.dumps({'godot': {'developmentVersion': 'dev.001'}}))
        self.put(Path('00_项目管理/来源登记.json'), json.dumps({'sources': [{'id': 'new_godot_remake', 'developmentVersion': 'dev.001'}]}))
        self.commit('checker fixture')
        self.base = self.g('rev-parse', 'HEAD')

    def check(self, *args, env=None):
        env = dict(self.env, XIYOU_LONG_TASK_MANAGED='1', GODOT=str(self.godot), **(env or {}))
        p = subprocess.run(['zsh', str(self.root / ENV / '检查.sh'), *args], capture_output=True, text=True, env=env)
        ran = self.calls.read_text().splitlines() if self.calls.exists() else []
        self.calls.unlink(missing_ok=True)
        return p.returncode, p.stdout + p.stderr, ran

    def names(self, ran):
        return sorted({line.split()[0] for line in ran})

    def cloud_check(self, run_rc=0, wait_rc=0, *args, no_upload=False):
        """XIYOU_CLOUD_SCRIPT 桩：记下参数；run／wait 的退出码由参数定，wait 退出前打印一行汇总。"""
        stub = self.root / 'cloud_stub.py'
        stub.write_text('import sys\nopen(%r, "a").write("cloud " + " ".join(sys.argv[1:]) + "\\n")\n'
                        'rc = {"run": %d, "wait": %d}[sys.argv[1]]\n'
                        'if sys.argv[1] == "wait": print("云端汇总：" + ("通过" if rc == 0 else "失败 xiyou_shop.tscn" if rc == 1 else "超时"))\n'
                        'sys.exit(rc)\n' % (str(self.calls), run_rc, wait_rc))
        self.put(UI / 'shop.gd', 'class_name XShopScene\n# cloud\n')
        self.g('add', '-N', str(UI / 'shop.gd'))       # 新文件要先 add -N 才进快照提交（未跟踪文件不进，见 test_cloud_snapshot_skips_untracked）
        self.env = dict(self.env, XIYOU_CLOUD_SCRIPT=str(stub), **({'CHECK_CLOUD_NO_UPLOAD': '1'} if no_upload else {}))
        return self.check('--affected', self.base, '--cloud', *args)

    def test_cloud_passes_and_skips_local_godot(self):
        rc, out, ran = self.cloud_check(no_upload=True)
        self.assertEqual(rc, 0, out)
        self.assertIn('云端选测通过', out)
        self.assertNotIn('godot', self.names(ran))
        self.assertNotIn('并行测试.py', self.names(ran))
        self.assertIn('guard_check.cjs', self.names(ran))                   # 非 Godot 检查仍在本机
        cloud = [l for l in ran if l.startswith('cloud')]
        # 夹具里 cloud_check 写了未提交的 shop.gd：做成临时快照提交推云端，wait 读它的结果（BK）
        self.assertRegex(cloud[0], r'^cloud run --no-upload --commit [0-9a-f]{40}$')
        snap = cloud[0].split()[-1]
        self.assertNotEqual(snap, self.g('rev-parse', 'HEAD'))
        self.assertEqual(self.g('rev-parse', snap + '^'), self.g('rev-parse', 'HEAD'))   # 父是 HEAD，分支不动
        self.assertEqual(self.g('show', snap + ':' + str(UI / 'shop.gd')), 'class_name XShopScene\n# cloud')
        self.assertEqual(cloud[1], 'cloud wait %s --mode affected --timeout 2700' % snap)
        self.assertTrue(self.g('status', '--porcelain', '--untracked-files=no').startswith('M'))   # 工作区原样：不暂存、不提交

    def test_cloud_snapshot_skips_untracked(self):
        # 总装补：快照提交只收已跟踪（含 add -N）的改动，不带未跟踪的临时文件；快照提交的提交号也写进 .git 下的便条给合并工具过户用
        self.put(Path('notes_untracked.txt'), 'scratch\n')
        rc, out, ran = self.cloud_check(no_upload=True)
        self.assertEqual(rc, 0, out)
        snap = [l for l in ran if l.startswith('cloud run')][0].split()[-1]
        self.assertEqual(self.g('ls-tree', '--name-only', snap, 'notes_untracked.txt'), '')
        self.assertEqual(self.g('show', '%s:%s' % (snap, UI / 'shop.gd')).strip(), 'class_name XShopScene\n# cloud')
        self.assertEqual((self.root / '.git/xiyou_cloud_snapshot').read_text().strip(), snap)

    def test_cloud_upload_mark_forces_upload(self):
        # BK2：补跑事件状态探针留的标记让 --cloud 不沿用 CHECK_CLOUD_NO_UPLOAD；云端通过后删标记
        mark = self.root / '.git/xiyou_cloud_upload_needed'
        mark.write_text('x\n')
        rc, out, ran = self.cloud_check(no_upload=True)
        self.assertEqual(rc, 0, out)
        self.assertIn('重传产物', out)
        self.assertNotIn('--no-upload', [l for l in ran if l.startswith('cloud run')][0])
        self.assertFalse(mark.exists())

    def test_cloud_uploads_unless_told_not_to(self):
        rc, out, ran = self.cloud_check()
        self.assertEqual(rc, 0, out)
        self.assertRegex([l for l in ran if l.startswith('cloud run')][0], r'^cloud run --commit [0-9a-f]{40}$')

    def test_cloud_clean_tree_tests_head_itself(self):
        # 工作区干净（没有手改）时不做快照，行为和以前一样：测 HEAD
        self.put(UI / 'shop.gd', 'class_name XShopScene\n# cloud\n')
        self.commit('shop')
        stub = self.root / 'cloud_stub.py'
        stub.write_text('import sys\nopen(%r, "a").write("cloud " + " ".join(sys.argv[1:]) + "\\n")\n' % str(self.calls))
        with open(self.root / '.git/info/exclude', 'a') as f:                # 桩文件不算改动
            f.write('cloud_stub.py\ncalls\n')
        self.env = dict(self.env, XIYOU_CLOUD_SCRIPT=str(stub))
        rc, out, ran = self.check('--affected', self.base, '--cloud')
        self.assertEqual(rc, 0, out)
        cloud = [l for l in ran if l.startswith('cloud')]
        self.assertEqual(cloud[0], 'cloud run')
        self.assertEqual(cloud[1].split()[2], self.g('rev-parse', 'HEAD'))

    def test_cloud_failure_lists_failure(self):
        rc, out, _ = self.cloud_check(wait_rc=1)
        self.assertEqual(rc, 1, out)
        self.assertIn('失败 xiyou_shop.tscn', out)
        self.assertIn('云端选测未通过', out)

    def test_cloud_timeout_is_an_error_not_a_local_fallback(self):
        rc, out, ran = self.cloud_check(wait_rc=124)
        self.assertEqual(rc, 1, out)
        self.assertIn('云端选测超时', out)
        self.assertIn('改用本机', out)
        self.assertNotIn('godot', self.names(ran))
        self.assertNotIn('并行测试.py', self.names(ran))

    def test_cloud_run_finished_without_result_is_an_error(self):
        rc, out, ran = self.cloud_check(wait_rc=3)
        self.assertEqual(rc, 1, out)
        self.assertIn('云端运行已结束但没有结果', out)
        self.assertNotIn('godot', self.names(ran))

    def test_cloud_quota_exhausted_falls_back_to_local(self):
        # tools29：云端一个任务都没启动（额度用完）不是代码问题，同一批场景改在本机跑，CHECK_JOBS 默认 3
        self.env.pop('CHECK_JOBS', None)
        rc, out, ran = self.cloud_check(wait_rc=4)
        self.assertEqual(rc, 0, out)
        self.assertIn('额度用完', out)
        self.assertIn('改用本机跑', out)
        self.assertIn('CHECK_JOBS=3', out)
        self.assertIn('并行测试.py', self.names(ran))                          # 云端要跑的那批（这里选测扩成整轮）改在本机跑

    def test_cloud_billing_block_falls_back_and_says_not_code(self):
        rc, out, ran = self.cloud_check(wait_rc=5)
        self.assertEqual(rc, 0, out)
        self.assertIn('账单问题', out)
        self.assertIn('不是代码问题', out)
        self.assertIn('并行测试.py', self.names(ran))
        self.assertIn('godot', self.names(ran))                               # 本机照常先导入

    def test_cloud_fallback_switch_off_restores_error(self):
        self.env = dict(self.env, CHECK_CLOUD_FALLBACK='0')
        for code, words in [(4, '额度用完'), (5, '账单问题')]:
            rc, out, ran = self.cloud_check(wait_rc=code)
            self.assertEqual(rc, 1, out)
            self.assertIn(words, out)
            self.assertIn('去掉 --cloud', out)
            self.assertNotIn('并行测试.py', self.names(ran))

    def test_cloud_fallback_keeps_given_jobs(self):
        self.env = dict(self.env, CHECK_JOBS='2')
        rc, out, _ = self.cloud_check(wait_rc=5)
        self.assertEqual(rc, 0, out)
        self.assertIn('CHECK_JOBS=2', out)

    def test_cloud_unavailable_is_an_error_not_a_local_fallback(self):
        rc, out, ran = self.cloud_check(run_rc=1)
        self.assertEqual(rc, 1, out)
        self.assertIn('云端选测触发失败', out)
        self.assertNotIn('cloud wait', '\n'.join(ran))
        self.assertNotIn('并行测试.py', self.names(ran))

    def test_cloud_full_without_affected_runs_whole_suite_in_cloud(self):
        # tools73：--cloud 不带 --affected＝整轮交给云端（run --full，wait --mode full），本机不跑 Godot
        stub = self.root / 'cloud_stub.py'
        stub.write_text('import sys\nopen(%r, "a").write("cloud " + " ".join(sys.argv[1:]) + "\\n")\n' % str(self.calls))
        with open(self.root / '.git/info/exclude', 'a') as f:
            f.write('cloud_stub.py\ncalls\n')
        self.env = dict(self.env, XIYOU_CLOUD_SCRIPT=str(stub), CHECK_CLOUD_NO_UPLOAD='1')
        rc, out, ran = self.check('--cloud')
        self.assertEqual(rc, 0, out)
        self.assertIn('云端选测通过', out)
        cloud = [l for l in ran if l.startswith('cloud')]
        self.assertEqual(cloud[0], 'cloud run --full --no-upload')
        self.assertRegex(cloud[1], r'^cloud wait [0-9a-f]{40} --mode full --timeout 2700$')
        self.assertNotIn('godot', self.names(ran))
        self.assertNotIn('并行测试.py', self.names(ran))

    def test_cloud_skips_when_no_scenes(self):
        self.put(Path('00_项目管理/交接板.md'), '# board 2\n')
        self.env = dict(self.env, XIYOU_CLOUD_SCRIPT=str(self.root / 'nope.py'))
        rc, out, ran = self.check('--affected', self.base, '--cloud')
        self.assertEqual(rc, 0, out)                                         # 没有 Godot 场景：不碰云端
        self.assertIn('跳过导入与测试', out)

    def test_default_runs_everything(self):
        rc, out, ran = self.check('--oracle', '--release-keys', '--xiyou-gates')  # 发行包按键冒烟、原版参照与西游空壳门槛默认改手动，这里打开让每个检查脚本都被调用到
        self.assertEqual(rc, 0, out)
        self.assertIn('全部通过', out)
        # 期望名单也从 检查.sh 解析（tools65）：新加的检查脚本不用改这里
        expected = set(STUB_ENV) | {Path(n).name for n in STUB_TOOLS} | {'godot', 'guard_check.cjs', 'boot_check.cjs'}
        self.assertEqual(self.names(ran), sorted(expected))
        self.assertEqual(next(l for l in ran if l.startswith('并行测试.py')).split()[1:], [str(self.godot), str(self.root / PROJECT)])

    def test_default_skips_manual_xiyou_and_oracle_gates(self):
        """T1000（D572 + P2-1 + P3-4）：默认 检查.sh 跳过发行空壳与原版 MV 探针启动/同源门槛，启封、事件对照空绿、补跑状态探针与共性参照验收照跑。"""
        rc, out, ran = self.check()
        self.assertEqual(rc, 0, out)
        names = set(self.names(ran))
        for skipped in ('发行空壳.py', '探针登记检查.py', '验证西游来源.py', 'boot_check.cjs'):
            self.assertNotIn(skipped, names)
        for kept in ('天启篇存档登记.py', '随机守卫.py', '切档缓存登记.py', '测试导出过滤.py', '测试发行预设排除检查.py',
                     '内容覆盖检查.py', '补跑事件状态探针.py', '共性参照验收.py', '事件空绿扫描.py', '并行测试.py'):
            self.assertIn(kept, names)

    def test_affected_with_xiyou_flags_warns_noop(self):
        """T1000 P3-1：--affected 配合 --xiyou-only / --include-xiyou 时打印点名名单不起作用提示。"""
        self.put(UI / 'shop.gd', 'class_name XShopScene\n# p3-1\n')
        rc, out, _ = self.check('--affected', self.base, '--xiyou-only')
        self.assertEqual(rc, 0, out)
        self.assertIn('对点名名单不起作用', out)

    def test_xiyou_test_flags_forwarded_to_runner_and_cloud(self):
        """T1000：--include-xiyou / --xiyou-only 透传给 并行测试.py 与 云端选测.py。"""
        rc, out, ran = self.check('--include-xiyou')
        self.assertEqual(rc, 0, out)
        self.assertIn('--include-xiyou', next(l for l in ran if l.startswith('并行测试.py')).split())
        rc, out, ran = self.check('--xiyou-only')
        self.assertEqual(rc, 0, out)
        self.assertIn('--xiyou-only', next(l for l in ran if l.startswith('并行测试.py')).split())
        stub = self.root / 'cloud_stub.py'
        stub.write_text('import sys\nopen(%r, "a").write("cloud " + " ".join(sys.argv[1:]) + "\\n")\n' % str(self.calls))
        with open(self.root / '.git/info/exclude', 'a') as f:
            f.write('cloud_stub.py\ncalls\n')
        self.env = dict(self.env, XIYOU_CLOUD_SCRIPT=str(stub), CHECK_CLOUD_NO_UPLOAD='1')
        rc, out, ran = self.check('--cloud', '--include-xiyou')
        self.assertEqual(rc, 0, out)
        cloud = [l for l in ran if l.startswith('cloud')]
        self.assertEqual(cloud[0], 'cloud run --full --include-xiyou --no-upload')
        self.assertRegex(cloud[1], r'^cloud wait [0-9a-f]{40} --mode all --timeout 2700$')
        rc, out, ran = self.check('--cloud', '--xiyou-only')
        self.assertEqual(rc, 0, out)
        cloud = [l for l in ran if l.startswith('cloud')]
        self.assertEqual(cloud[0], 'cloud run --xiyou-only --no-upload')
        self.assertRegex(cloud[1], r'^cloud wait [0-9a-f]{40} --mode xiyou_only --timeout 2700$')

    def test_new_check_added_to_checker_is_auto_stubbed(self):
        """车道往 检查.sh 里加一条新检查（tools65 起不用改替身名单）：按改后的 检查.sh 重新解析替身，整条检查仍然通过且新脚本被调用到。"""
        sh = self.root / ENV / '检查.sh'
        text = sh.read_text().replace('if (( ${#FAIL_ITEMS} )); then',
                                      'want tools && { if python3 "$ENV_DIR/测试全新检查.py" >/dev/null; then ok "全新检查"; else bad "全新检查"; fi; }\n'
                                      'if (( ${#FAIL_ITEMS} )); then', 1)
        self.assertIn('测试全新检查.py', text)
        sh.write_text(text)
        record = 'import sys, pathlib\nwith open(%r, "a") as f: f.write(pathlib.Path(sys.argv[0]).name + " " + " ".join(sys.argv[1:]) + "\\n")\n' % str(self.calls)
        env_new, _ = scripts_called_by_checker(text)
        added = sorted(set(env_new) - set(STUB_ENV))
        self.assertEqual(added, ['测试全新检查.py'])
        for name in added:
            self.put(ENV / name, record)
        rc, out, ran = self.check('--oracle')
        self.assertEqual(rc, 0, out)
        self.assertIn('测试全新检查.py', self.names(ran))

    def test_docs_only_skips_godot_and_tools(self):
        self.put(Path('00_项目管理/交接板.md'), '# board 2\n')
        rc, out, ran = self.check('--oracle', '--affected', self.base)
        self.assertEqual(rc, 0, out)
        self.assertIn('== 选测', out)
        self.assertIn('跳过导入与测试', out)
        self.assertIn('选测全部通过', out)
        # 补跑事件状态探针（缺文件才补量）每次跑；回退开关覆盖属文档与登记（读优化登记），只改文档也跑（tools26，不到 1 秒、只警告）；探针登记检查同样每次跑（tools31 守卫，不到 1 秒）
        self.assertEqual(self.names(ran), ['boot_check.cjs', '变更记录分卷.py', '回退开关覆盖.py', '天启篇存档登记.py', '待核查.py', '探针登记检查.py', '补跑事件状态探针.py', '随机守卫.py'])

    def test_ui_change_runs_selected_scenes_only(self):
        self.put(UI / 'shop.gd', 'class_name XShopScene\n# 2\n')
        rc, out, ran = self.check('--affected', self.base)
        self.assertEqual(rc, 0, out)
        runner = next(l for l in ran if l.startswith('并行测试.py')).split()
        self.assertEqual(runner[3:], ['--reuse', 'xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn', 'xiyou_shop.tscn'])  # 选测按指纹沿用
        self.assertIn('guard_check.cjs', self.names(ran))
        self.assertNotIn('测试合并工具.py', self.names(ran))

    def test_lane_reuse_drops_scenes_and_switch_off(self):
        """tools43②：沿用车道.py 说沿用的场景不交给 并行测试.py；XIYOU_REUSE_LANE=0 不调它、照跑。"""
        self.put(UI / 'shop.gd', 'class_name XShopScene\n# 2\n')
        rc, out, ran = self.check('--affected', self.base, env={'FAKE_REUSE_DROP': 'xiyou_shop.tscn'})
        self.assertEqual(rc, 0, out)
        self.assertIn('沿用车道.py', self.names(ran))
        runner = next(l for l in ran if l.startswith('并行测试.py')).split()
        self.assertEqual(runner[3:], ['--reuse', 'xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn'])
        rc, out, ran = self.check('--affected', self.base, env={'FAKE_REUSE_DROP': 'xiyou_shop.tscn xiyou_event_compare.tscn xiyou_event_compare_b.tscn'})
        self.assertEqual(rc, 0, out)
        self.assertNotIn('并行测试.py', self.names(ran))                    # 全沿用：不导入、不跑
        self.assertIn('跳过导入与测试', out)
        rc, out, ran = self.check('--affected', self.base, env={'FAKE_REUSE_DROP': 'xiyou_shop.tscn', 'XIYOU_REUSE_LANE': '0'})
        self.assertNotIn('沿用车道.py', self.names(ran))
        runner = next(l for l in ran if l.startswith('并行测试.py')).split()
        self.assertEqual(runner[3:], ['--reuse', 'xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn', 'xiyou_shop.tscn'])
        rc, out, ran = self.check('--oracle')                               # 全量不调
        self.assertNotIn('沿用车道.py', self.names(ran))

    def test_lane_reuse_failure_runs_everything(self):
        self.put(ENV / '沿用车道.py', 'import sys\nsys.exit(3)\n')
        self.put(UI / 'shop.gd', 'class_name XShopScene\n# 2\n')
        rc, out, ran = self.check('--affected', self.base)
        self.assertEqual(rc, 0, out)
        self.assertIn('沿用车道结果判断失败', out)
        runner = next(l for l in ran if l.startswith('并行测试.py')).split()
        self.assertEqual(runner[3:], ['--reuse', 'xiyou_event_compare.tscn', 'xiyou_event_compare_b.tscn', 'xiyou_shop.tscn'])

    def test_cloud_gets_reused_scenes_as_skip(self):
        self.env = dict(self.env, FAKE_REUSE_DROP='xiyou_shop.tscn')
        with open(self.root / '.git/info/exclude', 'a') as f:                # 桩文件不算改动，免得选测整轮
            f.write('cloud_stub.py\ncalls\n')
        rc, out, ran = self.cloud_check(no_upload=True)
        self.assertIn('沿用车道.py', self.names(ran))
        self.assertEqual(rc, 0, out)
        self.assertRegex([l for l in ran if l.startswith('cloud run')][0], r'^cloud run --no-upload --commit [0-9a-f]{40} --skip xiyou_shop\.tscn$')

    def test_static_failure_stops_before_godot(self):
        # 文档与登记检查失败：默认在 Godot 测试前就退出；--keep-going 照旧全跑
        self.put(Path('00_项目管理/坏链接.md'), '[x](不存在.md)\n')
        rc, out, ran = self.check()
        self.assertEqual(rc, 1, out)
        self.assertIn('失效链接', out)
        self.assertIn('未运行 Godot 测试', out)
        self.assertNotIn('并行测试.py', self.names(ran))
        self.assertNotIn('godot', self.names(ran))
        rc, out, ran = self.check('--keep-going')
        self.assertEqual(rc, 1, out)
        self.assertIn('并行测试.py', self.names(ran))
        self.assertIn('有失败项', out)

    def test_failure_summary_lists_scenes_with_logs(self):
        # 哪吒_7 t4 第 1 项：长任务日志里失败项夹在几百行中间，收尾单列每个失败项，Godot 场景带日志路径
        self.put(ENV / '并行测试.py', 'import os, pathlib, sys\npathlib.Path(os.environ["CHECK_FAILED_FILE"]).write_text('
                 '"a.tscn\\t/logs/a.rerun1.log\\nb.tscn\\t/logs/b.log\\n")\nsys.exit(1)\n')
        self.put(ENV / '测试公式程序.py', 'import sys\nsys.exit(1)\n')
        rc, out, _ = self.check()
        self.assertEqual(rc, 1, out)
        summary = out[out.index('== 失败项汇总'):out.index('== Git')].splitlines()
        self.assertEqual(summary, ['== 失败项汇总（3 项）', '  ✗ Godot 场景 a.tscn  日志 /logs/a.rerun1.log',
                                   '  ✗ Godot 场景 b.tscn  日志 /logs/b.log', '  ✗ 公式编译边界失败'])
        self.put(ENV / '并行测试.py', 'import sys\nsys.exit(1)\n')  # 没写出场景（如导入就崩）：仍列一项
        rc, out, _ = self.check()
        self.assertIn('✗ Godot 测试（未写出失败场景', out)
        self.put(ENV / '并行测试.py', 'pass\n')
        self.put(ENV / '测试公式程序.py', 'pass\n')
        rc, out, _ = self.check()
        self.assertEqual(rc, 0, out)
        self.assertNotIn('失败项汇总', out)

    def test_syntax_error_skips_godot_tests(self):
        # tools28：Godot 段先跑 语法检查.py，有 Parse Error 就不排测试队列；CHECK_SYNTAX=0 回到直接跑测试
        self.put(ENV / '语法检查.py', 'import sys\nprint("  ✗ res://x.gd：Parse Error")\nsys.exit(1)\n')
        rc, out, ran = self.check()
        self.assertEqual(rc, 1, out)
        self.assertIn('语法检查不通过', out)
        self.assertIn('res://x.gd：Parse Error', out)
        self.assertNotIn('并行测试.py', self.names(ran))
        rc, out, ran = self.check(env={'CHECK_SYNTAX': '0'})
        self.assertNotIn('语法检查.py', self.names(ran))
        self.assertIn('并行测试.py', self.names(ran))

    def test_prose_brackets_are_not_links_but_real_breaks_are(self):
        # 唐僧_13 2026-10-26：表格正文「变身[萧萧](a)」被当成失效链接卡住合并；只放过 1～2 个字符、不含 / 与 . 的目标
        self.put(Path('00_项目管理/表格.md'), '| 变身[萧萧](a) | [甲](Ab) |\n')
        rc, out, _ = self.check('--affected', self.base)
        self.assertEqual(rc, 0, out)
        for bad in ['不存在', 'abc', 'a.md', './a', 'x/y']:
            self.put(Path('00_项目管理/表格.md'), '[甲](%s)\n' % bad)
            rc, out, _ = self.check('--affected', self.base)
            self.assertEqual(rc, 1, bad)
            self.assertIn('失效链接 00_项目管理/表格.md -> ' + bad, out)

    def test_battle_without_oracle_warns_same_source(self):
        self.put(CORE / 'battler.gd', 'class_name XBattler\n# 2\n')
        # 天启篇默认（11-14）：选中同源检查但没加 --oracle 不再提示；XIYOU_LEGACY_SYNC=1 回到重制期提醒
        rc, out, ran = self.check('--affected', self.base, env={'XIYOU_LEGACY_SYNC': '0'})
        self.assertEqual(rc, 0, out)
        self.assertNotIn('没加 --oracle', out)
        self.assertIn('内容覆盖检查.py', self.names(ran))
        self.assertNotIn('验证西游来源.py', self.names(ran))
        rc, out, ran = self.check('--affected', self.base, env={'XIYOU_LEGACY_SYNC': '1'})
        self.assertEqual(rc, 0, out)
        self.assertIn('没加 --oracle', out)
        self.assertNotIn('验证西游来源.py', self.names(ran))
        rc, out, ran = self.check('--oracle', '--affected', self.base)
        self.assertIn('验证西游来源.py', self.names(ran))

    def test_unknown_change_is_full(self):
        # 判整轮的改动（generated 导出数据；T132 起没人读的手写数据不再整轮）：整轮，且它带出的事件对照不能把整轮缩成只跑选中的场景
        self.put(PROJECT / 'modes/xiyou/generated/x.json', '{}\n')
        rc, out, ran = self.check('--affected', self.base)
        self.assertEqual(rc, 0, out)
        self.assertIn('整轮', out)
        self.assertIn('测试合并工具.py', self.names(ran))
        self.assertEqual(len(next(l for l in ran if l.startswith('并行测试.py')).split()), 3)
        self.assertIn('全部通过', out)

    def test_rules_filter_env_is_refused(self):
        self.env['RULES_ONLY_TROOPS'] = '833'
        rc, out, ran = self.check()
        self.assertEqual(rc, 2)
        self.assertEqual(ran, [])

    def test_bad_arguments(self):
        self.assertEqual(self.check('--affected')[0], 2)
        rc, out, ran = self.check('--affected', 'no-such-commit')
        self.assertEqual(rc, 2)
        self.assertEqual(ran, [])



class LegacyXiyouManifestTests(Fixture):
    def test_real_manifest_integrity(self):
        """真实仓 西游专用测试.json 校验：全存在、零天启场、暂留/恢复集与移出集不相交。"""
        manifest = json.loads((HERE / '西游专用测试.json').read_text(encoding='utf-8'))
        real_tests = {p.name for p in (HERE.parent / '01_Godot工程/tests').glob('*.tscn')}
        moved = manifest['scenes']
        self.assertGreater(len(moved), 0)
        for name, info in moved.items():
            self.assertIn(name, real_tests, f'清单里不存在的场景：{name}')
            self.assertNotIn('tianqi', name, f'启封场景不得进西游专用清单：{name}')
            self.assertTrue(info.get('category') and info.get('reason'), name)
        for section in ('borderlineKept', 'auditRestored'):
            for name in manifest.get(section, {}):
                self.assertIn(name, real_tests, f'{section} 里不存在的场景：{name}')
                self.assertNotIn(name, moved, f'{section} 与 scenes 重叠：{name}')
        for must_keep in (
            'xiyou_t786_redeem_code.tscn', 'xiyou_rules_d3.tscn', 'xiyou_event_compare.tscn',
            'xiyou_troop_events.tscn', 'xiyou_zhenqi.tscn', 'xiyou_zhenqi_break.tscn',
            'xiyou_zhenqi_daofa.tscn', 'xiyou_floor_inherit.tscn', 'xiyou_difficulty_troop.tscn',
            'xiyou_super_acquire.tscn', 'xiyou_super_deploy.tscn', 'xiyou_dual_exclusive.tscn',
            'xiyou_character_gear_help.tscn', 'xiyou_tianqi_xiyou_isolation.tscn',
        ):
            self.assertIn(must_keep, real_tests)
            self.assertNotIn(must_keep, moved)

    def test_batch_1230c_new_scenes_in_default_full(self):
        """合批 1230c 交叉断言（T1000 × T1003/T998/T1004）：新增与本批重点测试场都在默认整套里，未被西游移出名单误伤。"""
        real_tests = sorted(p.name for p in (HERE.parent / '01_Godot工程/tests').glob('*.tscn'))
        sp_par = importlib.util.spec_from_file_location('par_mod_1230c', HERE / '并行测试.py')
        par_mod = importlib.util.module_from_spec(sp_par)
        sp_par.loader.exec_module(par_mod)
        sp_cld = importlib.util.spec_from_file_location('cld_mod_1230c', HERE / '云端选测.py')
        cld_mod = importlib.util.module_from_spec(sp_cld)
        sp_cld.loader.exec_module(cld_mod)
        with mock.patch.dict(os.environ, {'XIYOU_INCLUDE_LEGACY_TESTS': ''}):
            par_legacy = par_mod.legacy_xiyou_scenes()
            cld_legacy = cld_mod.legacy_xiyou_scenes()
        self.assertEqual(par_legacy, cld_legacy)
        par_default = [s for s in real_tests if s not in par_legacy]
        cld_default = [s for s in real_tests if s not in cld_legacy]
        self.assertEqual(par_default, cld_default)
        must_in_default = (
            'xiyou_t1003_self_stun_and_cache.tscn',
            'xiyou_t998_smart_ai_fix.tscn',
            'xiyou_tianqi_horsemen_art.tscn',
            'xiyou_t997_horsemen_layout.tscn',
            'xiyou_tianqi_xiyou_isolation.tscn',
        )
        for name in must_in_default:
            self.assertIn(name, real_tests, f'缺少测试场景：{name}')
            self.assertNotIn(name, par_legacy, f'误入西游专用移出清单：{name}')
            self.assertIn(name, par_default, f'不在本机默认整套：{name}')
            self.assertIn(name, cld_default, f'不在云端默认整套：{name}')

    def test_selector_filters_legacy_unless_edited_or_env(self):
        """选测.py 默认跳过 西游专用测试.json，但直接改动该测试或设 XIYOU_INCLUDE_LEGACY_TESTS=1 时保留。"""
        legacy_doc = {'scenes': {
            'xiyou_rules.tscn': {'category': '原版批量对照', 'reason': '测试'},
            'xiyou_rules_d1b.tscn': {'category': '原版批量对照', 'reason': '测试'},
            'xiyou_rules_d2.tscn': {'category': '原版批量对照', 'reason': '测试'},
        }}
        self.put(ENV / '西游专用测试.json', json.dumps(legacy_doc, ensure_ascii=False) + '\n')
        self.commit('add legacy list')
        base = self.g('rev-parse', 'HEAD')
        self.put(CORE / 'battler.gd', 'class_name XBattler\n# touch\n')
        with mock.patch.dict(os.environ, {'XIYOU_INCLUDE_LEGACY_TESTS': ''}):
            plan = sel.select(self.root, base)
        self.assertIn('xiyou_battle.tscn', plan['scenes'])
        self.assertNotIn('xiyou_rules.tscn', plan['scenes'])
        self.assertNotIn('xiyou_rules_d1b.tscn', plan['scenes'])
        with mock.patch.dict(os.environ, {'XIYOU_INCLUDE_LEGACY_TESTS': '1'}):
            plan_inc = sel.select(self.root, base)
        self.assertIn('xiyou_rules.tscn', plan_inc['scenes'])
        # 直接改西游专用测试文件本身时保留
        self.put(TESTS / 'xiyou_rules.gd', 'XBattler\n# edit\n')
        with mock.patch.dict(os.environ, {'XIYOU_INCLUDE_LEGACY_TESTS': ''}):
            plan_edit = sel.select(self.root, base)
        self.assertIn('xiyou_rules.tscn', plan_edit['scenes'])

    def test_parallel_and_cloud_legacy_helpers(self):
        manifest = json.loads((HERE / '西游专用测试.json').read_text(encoding='utf-8'))
        expected = set(manifest['scenes'].keys())
        sp_par = importlib.util.spec_from_file_location('par_mod', HERE / '并行测试.py')
        par_mod = importlib.util.module_from_spec(sp_par)
        sp_par.loader.exec_module(par_mod)
        self.assertEqual(par_mod.legacy_xiyou_scenes(), expected)
        sp_cld = importlib.util.spec_from_file_location('cld_mod', HERE / '云端选测.py')
        cld_mod = importlib.util.module_from_spec(sp_cld)
        sp_cld.loader.exec_module(cld_mod)
        with mock.patch.dict(os.environ, {'XIYOU_INCLUDE_LEGACY_TESTS': ''}):
            self.assertEqual(cld_mod.legacy_xiyou_scenes(), expected)
        with mock.patch.dict(os.environ, {'XIYOU_INCLUDE_LEGACY_TESTS': '1'}):
            self.assertEqual(cld_mod.legacy_xiyou_scenes(), set())
            self.assertEqual(cld_mod.legacy_xiyou_scenes(respect_env=False), expected)
        # T1000 P3-2：清单里写错名字时 并行测试.py 与 云端选测.py 直接报错
        with self.assertRaises(ValueError) as cm1:
            par_mod.validate_legacy_xiyou_scenes({'nonexistent_scene.tscn'}, ['xiyou_shop.tscn'])
        self.assertIn('nonexistent_scene.tscn', str(cm1.exception))
        with self.assertRaises(SystemExit) as cm2:
            cld_mod.validate_legacy_xiyou_scenes({'nonexistent_scene.tscn'}, ['xiyou_shop.tscn'])
        self.assertIn('nonexistent_scene.tscn', str(cm2.exception))


class RobustRmtreeTests(unittest.TestCase):
    def test_retries_when_a_background_writer_races_the_removal(self):
        """删到一半有进程又往目录里写：第一遍删不净也要重试到干净（tools-flake1，对应 .git Directory not empty）。"""
        root = Path(tempfile.mkdtemp(prefix='xiyou_rmtree_test_'))
        (root / '.git').mkdir()
        (root / '.git' / 'a').write_text('x')
        real = shutil.rmtree
        calls = []

        def racing(path, ignore_errors=False, **kw):
            calls.append(1)
            real(path, ignore_errors=ignore_errors, **kw)
            if len(calls) < 3:  # 前两遍删完后又冒出新文件，模拟后台 git 在写
                Path(path).mkdir(exist_ok=True)
                (Path(path) / 'late').write_text('y')
        with mock.patch.object(shutil, 'rmtree', racing):
            robust_rmtree(root, tries=6, pause=0.01)
        self.assertFalse(root.exists())
        self.assertGreaterEqual(len(calls), 3)

    def test_raises_when_it_really_cannot_remove(self):
        root = Path(tempfile.mkdtemp(prefix='xiyou_rmtree_test_'))
        try:
            with mock.patch.object(shutil, 'rmtree', side_effect=OSError(66, 'Directory not empty')):
                with self.assertRaises(OSError):
                    robust_rmtree(root, tries=2, pause=0.01)
        finally:
            shutil.rmtree(root, ignore_errors=True)

if __name__ == '__main__':
    # 带参数时只跑点名的类／用例（tools65：python3 测试选测.py CheckerTests CheckerStubParseTests）；不带参数跑整份
    loader = unittest.defaultTestLoader
    names = sys.argv[1:]
    suite = loader.loadTestsFromNames(names, sys.modules[__name__]) if names else loader.loadTestsFromModule(sys.modules[__name__])
    result = unittest.TextTestRunner().run(suite)
    passed = result.testsRun - len(result.failures) - len(result.errors)
    # 满载时偶发 1 项失败、单跑复现不了（哪吒_10）：失败时把用例名和末行原因单独打出，检查.sh 留日志当证据（tools22）
    for case, trace in result.failures + result.errors:
        lines = [x for x in trace.strip().splitlines() if x.strip()]
        print('FAILED_CASE=%s\t%s' % (case.id().rsplit('.', 2)[-2] + '.' + case.id().rsplit('.', 1)[-1], lines[-1][:240] if lines else ''))
    print('TEST_RESULT=' + json.dumps({'passed': passed, 'total': result.testsRun}))
    raise SystemExit(0 if result.wasSuccessful() else 1)
