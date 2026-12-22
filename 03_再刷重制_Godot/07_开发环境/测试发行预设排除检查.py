#!/usr/bin/env python3
"""发行预设排除检查.py（T458）：通配命中、目录命中、不命中、资源（png）命中不报；空壳／KEEP／class_name／被引用都算要进包；
dev.887 的坏预设报出 tianqi_hall_intro.gd。不跑 Godot，几秒。"""
import importlib.util
import os
import tempfile
import types
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location('发行预设排除检查', HERE / '发行预设排除检查.py')
M = importlib.util.module_from_spec(spec)
spec.loader.exec_module(M)


def presets(rule: str) -> str:
    base = 'builds/*, tests/*, *test_mode_unlock*'
    out = []
    for i, n in enumerate(('macOS 验收', 'macOS 发行', 'Windows 发行', '安卓 发行')):
        filt = base if '验收' in n else f'{base}, {rule}'
        out += [f'[preset.{i}]', '', f'name="{n}"', 'export_filter="all_resources"', f'exclude_filter="{filt}"', '',
                f'[preset.{i}.options]', '', 'exclude_filter="bogus/*"', '']
    return '\n'.join(out)


class FakeStub:
    KEEP = {'XTianqiTitle'}

    def __init__(self, tg):
        self.tg = tg

    def targets(self, root):
        return {c: Path(p) for c, p in self.tg.items()}


class Tree:
    def __init__(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.put('project.godot', 'run/main_scene="res://scenes/entry.tscn"\n[autoload]\nGameApp="*res://core/game_app.gd"\n')  # 门禁豁免：只写假 project.godot 文本，不起 Godot
        self.put('scenes/entry.tscn', '[ext_resource type="Script" path="res://scenes/entry.gd" id="1"]\n')
        self.put('scenes/entry.gd', 'extends Node\nconst P := preload("res://modes/xiyou/ui/helper.gd")\n')
        self.put('core/game_app.gd', 'extends Node\n')
        self.put('modes/xiyou/ui/helper.gd', 'extends RefCounted\n')
        self.put('modes/xiyou/ui/tianqi/tianqi_hall_intro.gd', 'class_name XTianqiHallIntro\nextends Control\n')
        self.put('modes/xiyou/ui/tianqi/01_badge.png', 'png')
        self.put('modes/xiyou/ui/tianqi_title.gd', 'class_name XTianqiTitle\nextends Control\n')
        self.put('modes/xiyou/core/plain.gd', 'class_name XPlain\nextends RefCounted\n')
        self.put('modes/xiyou/core/loose.gd', 'extends RefCounted\n')  # 没 class_name、没人引用：照样要进包（T457 同口径）
        self.put('content/tianqi/fx.tscn', '[gd_scene format=3]\n')     # 没人引用的场景：不要求进包
        self.put('tests/xiyou_foo.gd', 'class_name XFooTest\nextends Node\nconst T := preload("res://modes/xiyou/core/loose.gd")\n')
        self.stub = FakeStub({'XTianqiHallIntro': 'modes/xiyou/ui/tianqi/tianqi_hall_intro.gd'})

    def put(self, rel, text):
        p = self.root / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(text, encoding='utf-8')

    def check(self, rule):
        return M.check(presets(rule), self.root, self.stub)


class MatchTests(unittest.TestCase):
    def test_glob_rules(self):
        self.assertEqual(M.matching_rule('modes/a/b.gd', ['x/*', 'modes/*']), 'modes/*')         # 目录
        self.assertEqual(M.matching_rule('core/test_mode_unlock.gd', ['*test_mode_unlock*']), '*test_mode_unlock*')  # 通配跨目录
        self.assertEqual(M.matching_rule('core/a.gd', ['res://core/?.gd']), 'res://core/?.gd')  # 带 res://、? 一个字符
        self.assertEqual(M.matching_rule('Core/A.GD', ['core/a.gd']), 'core/a.gd')               # 不分大小写
        self.assertIsNone(M.matching_rule('core/a.gd', ['core/a.gdx', 'cor/*', 'core/?.json']))
        self.assertIsNone(M.matching_rule('core/a.gd', ['core/[a].gd']))                         # 方括号照字面

    def test_parse_presets_skips_options(self):
        p = M.parse_presets(presets('content/tianqi/*'))
        self.assertEqual(set(p), {'macOS 验收', 'macOS 发行', 'Windows 发行', '安卓 发行'})
        self.assertIn('content/tianqi/*', p['安卓 发行'])
        self.assertNotIn('bogus/*', p['macOS 发行'])


class CheckTests(unittest.TestCase):
    def setUp(self):
        self.t = Tree()

    def tearDown(self):
        self.t.tmp.cleanup()

    def files(self, probs):
        return sorted({p.split('｜')[0] for p in probs})

    def test_dir_rule_hits_stub(self):
        probs, n = self.t.check('modes/xiyou/ui/tianqi/*')
        self.assertEqual(self.files(probs), ['modes/xiyou/ui/tianqi/tianqi_hall_intro.gd'])
        self.assertEqual(len(probs), 3)  # 三个发行预设各一条，验收预设不算
        self.assertTrue(all('空壳 XTianqiHallIntro' in p and '命中 modes/xiyou/ui/tianqi/*' in p for p in probs))

    def test_wildcard_hits_keep_and_class_name(self):
        probs, _ = self.t.check('*tianqi_title*, *plain*')
        self.assertEqual(self.files(probs), ['modes/xiyou/core/plain.gd', 'modes/xiyou/ui/tianqi_title.gd'])
        self.assertTrue(any('KEEP XTianqiTitle' in p for p in probs))
        self.assertTrue(any('class_name XPlain' in p for p in probs))

    def test_referenced_scripts_and_autoload(self):
        probs, _ = self.t.check('*helper.gd, core/*, scenes/entry.tscn')
        got = {p.split('｜')[0]: p.rsplit('｜', 1)[1] for p in probs}
        self.assertEqual(got['modes/xiyou/ui/helper.gd'], '被引用：scenes/entry.gd')
        self.assertTrue(got['core/game_app.gd'].startswith('project.godot'))
        self.assertIn('scenes/entry.tscn', got)

    def test_no_hit(self):
        probs, n = self.t.check('content/tianqi/*, modes/xiyou/tianqi_data/*')
        self.assertEqual(probs, [])
        self.assertGreaterEqual(n, 6)

    def test_png_and_unreferenced_scene_and_tests_not_reported(self):
        probs, _ = self.t.check('*.png, content/tianqi/*, tests/*')
        self.assertEqual(probs, [])  # 徽章 png、没人引用的天启篇场景被排除是对的；tests/ 本来就不进包
        need = M.must_ship(self.t.root, self.t.stub)
        self.assertNotIn('tests/xiyou_foo.gd', need)
        self.assertNotIn('modes/xiyou/ui/tianqi/01_badge.png', need)
        self.assertEqual(need['modes/xiyou/core/loose.gd'], '脚本')

    def test_unreferenced_scenes_referencing_each_other_not_reported(self):
        """T458 核 P3-1：被排除目录里两个没人用的场景互相引用，不算要进包；被要进包的脚本引用到才算。"""
        self.t.put('content/tianqi/a.tscn', '[ext_resource type="PackedScene" path="res://content/tianqi/b.tscn" id="1"]\n')
        self.t.put('content/tianqi/b.tscn', '[gd_scene format=3]\n')
        self.assertEqual(self.t.check('content/tianqi/*')[0], [])
        self.t.put('core/game_app.gd', 'extends Node\nconst S := preload("res://content/tianqi/a.tscn")\n')
        probs, _ = self.t.check('content/tianqi/*')
        self.assertEqual(sorted({p.split('｜')[0] for p in probs}), ['content/tianqi/a.tscn', 'content/tianqi/b.tscn'])

    def test_plain_script_hit(self):
        probs, _ = self.t.check('modes/xiyou/core/loose.gd')
        self.assertEqual(sorted({p.split('｜')[0] for p in probs}), ['modes/xiyou/core/loose.gd'])

    def test_missing_release_preset(self):
        with self.assertRaises(ValueError):
            M.check('[preset.0]\nname="macOS 发行"\nexclude_filter=""\n', self.t.root, self.t.stub)


class RealProjectTests(unittest.TestCase):
    def test_dev887_presets_report_hall_intro(self):
        """dev.887（ad238e50e）的坏预设：必须报出 tianqi_hall_intro.gd；该提交不在本地（浅克隆）就跳过。"""
        import subprocess
        if subprocess.run(['git', 'cat-file', '-e', 'ad238e50e^{commit}'], cwd=HERE, capture_output=True).returncode:
            self.skipTest('本地没有 ad238e50e')
        with tempfile.TemporaryDirectory() as tmp:
            # T458 核 P2-1：git 默认 core.quotepath=true 时中文路径会被转义，extract_rev 要照样找得到预设
            env = {'GIT_CONFIG_COUNT': '1', 'GIT_CONFIG_KEY_0': 'core.quotepath', 'GIT_CONFIG_VALUE_0': 'true'}
            old = {k: os.environ.get(k) for k in env}
            os.environ.update(env)
            try:
                root = M.extract_rev('ad238e50e', Path(tmp))
            finally:
                for k, v in old.items():
                    os.environ.pop(k) if v is None else os.environ.__setitem__(k, v)
            probs, _ = M.check((root / 'export_presets.cfg').read_text(encoding='utf-8'), root)
        self.assertEqual(sorted({p.split('｜')[0] for p in probs}), ['modes/xiyou/ui/tianqi/tianqi_hall_intro.gd'])

    def test_cli_exit_codes(self):
        with tempfile.TemporaryDirectory() as tmp:
            t = Tree()
            try:
                (t.root / 'export_presets.cfg').write_text(presets('modes/xiyou/ui/tianqi/*'), encoding='utf-8')
                orig = M._stub_mod
                M._stub_mod = lambda: t.stub
                try:
                    self.assertEqual(M.main(['--root', str(t.root)]), 1)
                    (t.root / 'export_presets.cfg').write_text(presets('*.png'), encoding='utf-8')
                    self.assertEqual(M.main(['--root', str(t.root)]), 0)
                    self.assertEqual(M.main(['--presets', str(Path(tmp) / 'nope.cfg')]), 2)
                finally:
                    M._stub_mod = orig
            finally:
                t.tmp.cleanup()


_spec2 = importlib.util.spec_from_file_location('发行出包', HERE / '发行出包.py')
P = importlib.util.module_from_spec(_spec2)
_spec2.loader.exec_module(P)
MAP = P.RUN_MAP
TITLE = 'res://modes/xiyou/entry.tscn'


def run_out(scenes, done=MAP, extra=''):
    return extra + ''.join(f'SMOKE_KEY=accept scene={x}\n' for x in scenes) + (f'SMOKE_DONE scene={done}\n' if done else '')


class ReleaseGateTests(unittest.TestCase):
    """发行出包.py 的 T458 门禁：实跑判定、--skip-run 要理由、排除检查拦在导出前。"""

    def test_judge_ok(self):
        ok, note = P.judge_run('新开局', 0, run_out([MAP, MAP]))
        self.assertTrue(ok, note)

    def test_judge_script_error_fails_even_with_rc0_and_map(self):
        for line in ('SCRIPT ERROR: Parse Error: Identifier "XTianqiHallIntro" not declared\n',
                     'ERROR: Failed to load script "res://a.gd" with error "File not found".\n',
                     'Parse Error: x\n',
                     'ERROR: Failed loading resource: res://content/tianqi/a.png.\n',   # T457 核 P3-1：拼路径 load 被排除的资源
                     'ERROR: Cannot open file \'res://content/tianqi/b.json\'.\n'):
            ok, note = P.judge_run('新开局', 0, run_out([MAP], extra=line))
            self.assertFalse(ok, line)
            self.assertIn('脚本错误', note)

    def test_judge_not_map_or_no_done_or_rc(self):
        self.assertFalse(P.judge_run('x', 0, run_out([TITLE], done=TITLE))[0])
        self.assertFalse(P.judge_run('x', 0, run_out([TITLE], done=None))[0])
        self.assertFalse(P.judge_run('x', 139, run_out([MAP]))[0])

    def test_judge_t846_stub_compile_failure(self):
        """T846 实录：空壳编译不过的包，按完键一直停在标题、退出码 0。有错误行要拦；就算一行错误都没打，没进地图也要拦。"""
        stuck = run_out([TITLE] * 6, done=TITLE)
        for extra in ('SCRIPT ERROR: Parse Error: Cannot get index "0" from "[]".\n', ''):
            for load in (False, True):
                ok, note = P.judge_run('x', 0, extra + stuck, first_not_map=load)
                self.assertFalse(ok)
                self.assertIn('没进地图', note)

    def test_judge_load_must_not_start_new_game(self):
        ok, note = P.judge_run('读旧档', 0, run_out([MAP, MAP]), first_not_map=True)
        self.assertFalse(ok)
        self.assertIn('没读档', note)
        self.assertTrue(P.judge_run('读旧档', 0, run_out([TITLE, TITLE, MAP]), first_not_map=True)[0])

    def test_judge_load_real_sequence_with_leading_wait(self):
        """T458 核 P1-1：照 RUN_LOAD_KEYS 的真实输出（XKeySmoke 对 wait 也打 SMOKE_KEY），旧档没认出、第一下确认开了新局要判红。"""
        seq = P.RUN_LOAD_KEYS.split(',')
        self.assertTrue(seq[0].startswith('wait:'))

        def real(first_key_scene):
            lines, pressed = [], 0
            for step in seq:
                if step.startswith('wait:'):
                    sc = TITLE if pressed == 0 else (first_key_scene if pressed == 1 else MAP)
                else:
                    pressed += 1
                    sc = first_key_scene if pressed == 1 else MAP
                lines.append(f'SMOKE_KEY={step} scene={sc}\n')
            return ''.join(lines) + f'SMOKE_DONE scene={MAP}\n'

        bad = real(MAP)            # 读档页没出来：第一下确认直接开新局进地图
        self.assertTrue(bad.startswith(f'SMOKE_KEY=wait:200 scene={TITLE}'))
        ok, note = P.judge_run('读旧档', 0, bad, first_not_map=True)
        self.assertFalse(ok)
        self.assertIn('没读档', note)
        ok, note = P.judge_run('读旧档', 0, real(TITLE), first_not_map=True)   # 正常读档：第一下停在读档页
        self.assertTrue(ok, note)
        only_wait = f'SMOKE_KEY=wait:200 scene={TITLE}\nSMOKE_DONE scene={MAP}\n'
        self.assertFalse(P.judge_run('读旧档', 0, only_wait, first_not_map=True)[0])

    def test_release_user_dir_from_project(self):
        self.assertEqual(P.release_user_dir(), 'KYO/再刷重制')

    def test_skip_run_needs_reason(self):
        self.assertEqual(P.main(['--skip-run', '  ']), 1)

    def test_old_save_script_writes_plain_json(self):
        self.assertIn('XSaveSeal.ENABLED = false', P.OLD_SAVE_GD)
        self.assertIn('XSave.save(1)', P.OLD_SAVE_GD)

    def test_preset_problem_blocks_export(self):
        with tempfile.TemporaryDirectory() as tmp:
            t = Tree()
            try:
                (t.root / 'export_presets.cfg').write_text(presets('modes/xiyou/ui/tianqi/*'), encoding='utf-8')
                (t.root / 'modes/xiyou/ui/tianqi/tianqi_hall_intro.gd').write_text('class_name XHall\nextends Node\n', encoding='utf-8')
                saved = (P.stub_tree, P._export_all, P.prepare_encryption, P.inject_save_key, P.stub_smoke)
                called = []
                P.stub_tree = lambda out: t.root
                P._export_all = lambda *a: called.append(1) or []
                P.prepare_encryption = lambda src: ({}, '')
                P.inject_save_key = lambda src: ''
                P.stub_smoke = lambda tree, logs: []
                try:
                    probs = P.export_all(Path(tmp) / 'out', Path(tmp))
                finally:
                    P.stub_tree, P._export_all, P.prepare_encryption, P.inject_save_key, P.stub_smoke = saved
                self.assertEqual(called, [])
                self.assertEqual(len(probs), 1)
                self.assertIn('tianqi_hall_intro.gd', probs[0])
            finally:
                t.tmp.cleanup()

    def test_real_run_not_mac(self):
        orig = P.sys.platform
        P.sys.platform = 'linux'
        try:
            rows = P.real_run(Path('/nonexistent'), Path('/nonexistent'))
        finally:
            P.sys.platform = orig
        self.assertEqual(len(rows), 1)
        self.assertFalse(rows[0][1])
        self.assertIn('--skip-run', rows[0][2])


if __name__ == '__main__':
    unittest.main()
