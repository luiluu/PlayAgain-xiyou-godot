#!/usr/bin/env python3
"""新增用例/进度/合并工作流回归；Git 操作仅在临时资料库中进行。"""
import contextlib
import copy
import importlib.util
import io
import json
import re
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from unittest import mock

# 合并工具 --cloud 收尾不需重传产物时给 检查.sh 设 CHECK_CLOUD_NO_UPLOAD=1，会漏进这里的子进程与 cloud_env，用例按默认环境跑

os.environ.pop('CHECK_CLOUD_NO_UPLOAD', None)
HERE = Path(__file__).resolve().parent
TOOLS = HERE.parent / '03_转换工具'


def load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


additions = load('oracle_additions', TOOLS / 'oracle_additions.py')
progress = load('progress_tool', HERE / '进度账.py')
merge = load('merge_tool', HERE / '合并车道.py')
sys.path.insert(0, str(TOOLS))
sync = load('sync_tool', TOOLS / '同步正式西游.py')


class AdditionTests(unittest.TestCase):
    def setUp(self):
        self.old = {'sourceIdentity': {'version': 1}, 'cases': [{'id': 'a', 'delta': {'source': 'rule1'}}]}
        self.new = copy.deepcopy(self.old)
        self.new['sourceIdentity'] = {'version': 2}
        self.new['cases'].append({'id': 'b', 'delta': {}})

    def test_additions_by_key(self):
        extra, bad = additions.compare_file('events.json', self.old, self.new)
        self.assertEqual(len(extra), 1); self.assertFalse(bad)

    def test_reordering_is_unchanged(self):
        self.new['cases'].reverse()
        self.assertFalse(additions.compare_file('events.json', self.old, self.new)[1])

    def test_changed_case_is_rejected(self):
        self.new['cases'][0]['delta']['source'] = 'rule2'
        self.assertTrue(additions.compare_file('events.json', self.old, self.new)[1])

    def test_deleted_case_is_rejected(self):
        self.new['cases'].pop(0)
        self.assertTrue(additions.compare_file('events.json', self.old, self.new)[1])

    def test_same_key_changed_or_extra_is_rejected(self):
        self.new['cases'].append({'id': 'a', 'delta': {}})
        self.assertTrue(additions.compare_file('events.json', self.old, self.new)[1])

    def test_duplicate_old_rows_cannot_be_lost(self):
        self.old['cases'].append(copy.deepcopy(self.old['cases'][0]))
        self.assertTrue(additions.compare_file('events.json', self.old, self.new)[1])

    def test_new_errors_are_rejected(self):
        for field, value in [('errors', ['bad']), ('error', 'bad'), ('finished', False)]:
            self.new['cases'][-1] = {'id': 'b', field: value}
            self.assertTrue(additions.compare_file('events.json', self.old, self.new)[1])

    def test_unknown_collection_is_rejected(self):
        old, new = {'rows': self.old['cases']}, {'rows': self.new['cases']}            # 没登记、也不是 cases：整段比
        self.assertTrue(additions.compare_file('unknown.json', old, new)[1])

    def test_unregistered_cases_with_ids_align_by_id(self):
        # 没登记的 cases 每条都有 id 且不重号：按 id 认（tools23）；插中间算新增，重排不算变化，删一条照旧拒收
        self.new['cases'].insert(0, self.new['cases'].pop())
        extra, bad = additions.compare_file('unknown.json', self.old, self.new)
        self.assertEqual((extra, bad), ([{'collection': 'cases', 'key': '[["id","b"]]', 'count': 1}], []))
        self.assertEqual(additions.compare_file('unknown.json', self.new, {'cases': self.new['cases'][::-1]}), ([], []))
        self.assertTrue(additions.compare_file('unknown.json', self.new, self.old)[1])
        self.assertEqual(additions.field_keys('unknown.json', 'cases', [{'key': 1}], [{'key': 2}]), ('key',))
        self.assertIsNone(additions.field_keys('unknown.json', 'cases', [{'id': 1}, {'id': 1}]))

    def test_missing_keys_are_rejected(self):
        self.new['cases'][-1] = {'delta': {}}
        self.assertTrue(additions.compare_file('events.json', self.old, self.new)[1])

    def test_file_removal_is_rejected(self):
        with tempfile.TemporaryDirectory() as folder:
            old, new = Path(folder) / 'old', Path(folder) / 'new'
            old.mkdir(); new.mkdir()
            (old / 'events.json').write_text(json.dumps(self.old))
            self.assertFalse(additions.compare_directories(old, new)['onlyAdditions'])
            self.assertIn('events.json', additions.compare_directories(old, new)['problems'])

    def test_new_reference_from_known_probe(self):
        with tempfile.TemporaryDirectory() as folder:
            old, new = Path(folder) / 'old', Path(folder) / 'new'
            old.mkdir(); new.mkdir()
            (new / 'dungeon.json').write_text(json.dumps({'sourceIdentity': {}, 'cases': [{'id': 1}, {'id': 2}]}))
            result = additions.compare_directories(old, new, {'dungeon.json'})
            self.assertTrue(result['onlyAdditions'])
            self.assertEqual(result['additions']['dungeon.json'][0]['count'], 2)
            # 不在探针产物登记里的新文件、带错误的新参照仍须人工核查
            self.assertFalse(additions.compare_directories(old, new)['onlyAdditions'])
            (new / 'dungeon.json').write_text(json.dumps({'cases': [{'id': 1, 'error': 'boom'}]}))
            self.assertIn('dungeon.json', additions.compare_directories(old, new, {'dungeon.json'})['problems'])

    def test_dungeon_cases_by_id(self):
        old = {'schemaVersion': 1, 'setup': {}, 'cases': [{'id': 'd2.leave', 'steps': [1]}]}
        new = copy.deepcopy(old); new['cases'].append({'id': 'd9.leave', 'steps': [2]})
        self.assertEqual(len(additions.compare_file('dungeon.json', old, new)[0]), 1)
        new['cases'][0]['steps'] = [3]
        self.assertTrue(additions.compare_file('dungeon.json', old, new)[1])

    def test_battle_event_reference_additions_preserve_existing_measurements(self):
        old = {'schemaVersion': 1, 'scan': {'troops': [165, 824]},
               'cases': [{'id': 'transform.pending', 'errors': [],
                          'observed': {'messageBusy': True, 'hp': 123}}]}
        new = copy.deepcopy(old)
        new['cases'].append({'id': 'appear.hidden', 'errors': [], 'observed': {'hidden': False}})
        added, problems = additions.compare_file('battle_events.json', old, new)
        self.assertEqual(len(added), 1)
        self.assertFalse(problems)
        new['cases'][0]['observed']['hp'] = 124
        self.assertTrue(additions.compare_file('battle_events.json', old, new)[1])
        new = copy.deepcopy(old)
        new['cases'].clear()
        self.assertTrue(additions.compare_file('battle_events.json', old, new)[1])

    def test_map_additions_and_changes(self):
        new = {'width': 1, 'height': 1, 'passable': ['f']}
        self.assertFalse(additions.compare_file('maps.json', {'1': {'passable': [1]}}, {'1': {'passable': [1]}, '2': new})[1])
        self.assertTrue(additions.compare_file('maps.json', {'1': {'passable': [1]}}, {'1': {'passable': [0]}, '2': new})[1])
        self.assertTrue(additions.compare_file('maps.json', {}, {'2': {}})[1])

    def test_top_level_note_field_can_be_explicitly_accepted(self):
        """交接板工具坑：探针顶层非用例字段改了，接受单原来放不行（没有可接受的变化候选）。
        纯说明文字（hostScope／scope）已不算改变（见 test_top_level_note_text_is_not_a_measurement），这里用别的标量。"""
        old = {'schemaVersion': 1, 'plainState': 3, 'cases': [{'id': 'a', 'v': 1}]}
        new = dict(old, plainState=4)
        with tempfile.TemporaryDirectory() as folder:
            a, b = Path(folder) / 'old', Path(folder) / 'new'
            a.mkdir(); b.mkdir()
            (a / 'attack_query.json').write_text(json.dumps(old)); (b / 'attack_query.json').write_text(json.dumps(new))
            check = additions.compare_directories(a, b)
            cand = additions.change_candidates(check)
            self.assertEqual([(c['collection'], c['key'], c['fields']) for c in cand], [('顶层', 'plainState', ['*'])])
            entry = dict(cand[0], reason='状态号改了', source='x')
            self.assertFalse(additions.apply_acceptances(check, [entry])['problems'])
            # 列表字段（未登记稳定键的整组用例）平时不放行：候选里有（switchOnly），只有换源时接受单才认
            (b / 'attack_query.json').write_text(json.dumps(dict(old, extra=[1])))
            (a / 'attack_query.json').write_text(json.dumps(dict(old, extra=[2])))
            check = additions.compare_directories(a, b)
            cand = additions.change_candidates(check)
            self.assertEqual([(c['collection'], c['key']) for c in cand], [('顶层', 'extra')])
            entry = dict(cand[0], reason='换源整组对账', source='x')
            self.assertEqual(len(additions.apply_acceptances(check, [entry])['unused']), 1)
            self.assertFalse(additions.apply_acceptances(check, [entry], source_switch=True)['problems'])

    def test_deleted_cases_and_maps_only_accepted_on_source_switch(self):
        """BM 11-06 换源：正式版删掉的用例、地图、角色记成 newDigest「已删除」的候选，只在 --accept-source-switch 时可接受。"""
        old = {'schemaVersion': 1, 'cases': [{'id': 'a', 'v': 1}, {'id': 'b', 'v': 1}]}
        new = {'schemaVersion': 1, 'cases': [{'id': 'a', 'v': 1}]}
        changes = []
        _, bad = additions.compare_file('events.json', old, new, changes)
        self.assertEqual(len(bad), 1)
        self.assertEqual([(c['newDigest'], c.get('switchOnly')) for c in changes], [(additions.DELETED, True)])
        changes = []
        _, bad = additions.compare_file('maps.json', {'4': {'w': 1}, '5': {'w': 1}}, {'4': {'w': 2}}, changes)
        self.assertEqual(sorted((c['key'], c['newDigest'] == additions.DELETED) for c in changes), [('4', False), ('5', True)])
        self.assertTrue(all(c['collection'] == additions.TOP_LEVEL and c['switchOnly'] for c in changes))
        changes = []
        additions.compare_file('slice_d1.json', {'actors': {'1': {'hp': 1}, '2': {'hp': 1}}}, {'actors': {'1': {'hp': 1}}}, changes)
        self.assertEqual([(c['collection'], c['key'], c['newDigest']) for c in changes], [('actors', '2', additions.DELETED)])

    def test_top_level_field_added_or_removed_only_on_source_switch(self):
        """总装三十一 11-07：换源期间探针新量一整个顶层字段（equipment.json affixRevert）或删掉一个，平时拒收，换源时整组可接受。"""
        old = {'schemaVersion': 1, 'gone': [1], 'cases': [{'id': 'a', 'v': 1}]}
        new = {'schemaVersion': 1, 'affixRevert': [{'id': 56}], 'cases': [{'id': 'a', 'v': 1}]}
        with tempfile.TemporaryDirectory() as folder:
            a, b = Path(folder) / 'old', Path(folder) / 'new'
            a.mkdir(); b.mkdir()
            (a / 'equipment.json').write_text(json.dumps(old)); (b / 'equipment.json').write_text(json.dumps(new))
            check = additions.compare_directories(a, b)
            self.assertEqual(sorted(check['problems']['equipment.json']), ['删除顶层字段：gone', '新增顶层字段：affixRevert'])
            grouped = additions.grouped_candidates(additions.change_candidates(check))
            self.assertEqual([(g['collection'], g['count']) for g in grouped], [(additions.TOP_LEVEL, 2)])
            entry = dict({k: grouped[0][k] for k in additions.ACCEPT_FIELDS[:6]}, reason='换源整组', source='x')
            self.assertFalse(additions.apply_acceptances(check, [entry], source_switch=True)['problems'])
            r = additions.apply_acceptances(check, [entry])
            self.assertEqual((len(r['unused']), bool(r['problems'])), (1, True))

    def test_grouped_acceptance_needs_exact_group_and_source_switch(self):
        """换源整组接受（key「*」）：同文件同集合本轮全部改变一条接受；多一条、少一条、值不同或不在换源时都对不上。"""
        old = {'schemaVersion': 1, 'cases': [{'id': i, 'v': 1} for i in range(4)]}
        new = {'schemaVersion': 1, 'cases': [{'id': i, 'v': 2} for i in range(3)]}
        with tempfile.TemporaryDirectory() as folder:
            a, b = Path(folder) / 'old', Path(folder) / 'new'
            a.mkdir(); b.mkdir()
            (a / 'events.json').write_text(json.dumps(old)); (b / 'events.json').write_text(json.dumps(new))
            check = additions.compare_directories(a, b)
            grouped = additions.grouped_candidates(additions.change_candidates(check))
            self.assertEqual([(g['file'], g['collection'], g['key'], g['count']) for g in grouped], [('events.json', 'cases', '*', 4)])
            entry = dict({k: grouped[0][k] for k in additions.ACCEPT_FIELDS[:6]}, reason='换源整组', source='x')
            self.assertFalse(additions.apply_acceptances(check, [entry], source_switch=True)['problems'])
            self.assertEqual(len(additions.apply_acceptances(check, [entry])['unused']), 1)
            # 新参照多改一条：整组摘要对不上
            (b / 'events.json').write_text(json.dumps(dict(new, cases=new['cases'][:2] + [{'id': 2, 'v': 3}])))
            r = additions.apply_acceptances(additions.compare_directories(a, b), [entry], source_switch=True)
            self.assertEqual((len(r['unused']), bool(r['problems'])), (1, True))

    def test_top_level_note_text_is_not_a_measurement(self):
        """10-29 两次：每期加词条 hostScope 说明都改写，同步按既有用例改变拒收、要手写接受单。"""
        old = {'schemaVersion': 1, 'hostScope': '异化词条期一', 'scope': '十个号角', 'cases': [{'id': 'a', 'v': 1}]}
        new = dict(old, hostScope='异化词条期一、期二', scope='十个号角＋木桩')
        self.assertEqual(additions.compare_file('alien_affix.json', old, new), ([], []))
        # 说明字段换了类型、被删掉，或旁边的真实测量变了，仍照常报
        for bad in [dict(new, hostScope={'x': 1}), {k: v for k, v in new.items() if k != 'hostScope'},
                    dict(new, cases=[{'id': 'a', 'v': 2}]), dict(new, schemaVersion=2)]:
            self.assertTrue(additions.compare_file('alien_affix.json', old, bad)[1], bad)

    def test_acceptance_already_in_baseline_is_only_noted(self):
        old = {'schemaVersion': 1, 'cases': [{'id': 'a', 'v': 1}, {'id': 'b', 'v': 1}]}
        new = {'schemaVersion': 1, 'cases': [{'id': 'a', 'v': 2}, {'id': 'b', 'v': 1}]}
        check = {'problems': {}, 'changes': {}}
        entry = {'file': 'events.json', 'collection': 'cases', 'key': '[["id","a"]]', 'fields': ['v'],
                 'oldDigest': additions.digest(old['cases'][0]), 'newDigest': additions.digest(new['cases'][0]), 'reason': '口径修正'}
        key = next(iter(additions.groups(new['cases'], ('id',))))
        entry['key'] = [k for k in additions.groups(new['cases'], ('id',)) if '"a"' in k][0]
        self.assertEqual(additions.current_digest('events.json', new, 'cases', entry['key']), entry['newDigest'])
        cur = lambda e: additions.current_digest('events.json', new, e['collection'], e['key'])
        r = additions.apply_acceptances(check, [entry], cur)
        self.assertEqual((len(r['alreadyInBaseline']), r['unused']), (1, []))
        # 现值对不上（真实不同）、不给 current：仍是 unused
        self.assertEqual(len(additions.apply_acceptances(check, [dict(entry, newDigest='0' * 16)], cur)['unused']), 1)
        self.assertEqual(len(additions.apply_acceptances(check, [entry])['unused']), 1)
        # 顶层与角色键也能取到现值
        self.assertEqual(additions.current_digest('x.json', {'note': 3}, additions.TOP_LEVEL, 'note'), additions.digest(3))
        self.assertEqual(additions.current_digest('slice_d1.json', {'actors': {'1': {'hp': 2}}}, 'actors', '1'),
                         additions.digest({'hp': 2}))

    def test_source_guard(self):
        old = {'releaseVersion': 'v0.28', 'runtimeInputs': {'x': '1'}, 'inputs': {'a': '1'}}
        new = dict(old, inputs={'a': '1', 'b': '2'})
        self.assertTrue(additions.source_preserved(old, new))
        for field, value in [('inputs', {'a': '2'}), ('runtimeInputs', {'x': '2'}), ('releaseVersion', 'v0.29')]:
            self.assertFalse(additions.source_preserved(old, dict(new, **{field: value})))

    def test_mixed_actor_and_enemy_damage(self):
        a = {'damage': [{'troop': 1, 'actor': 1, 'skill': 1, 'value': 10},
                        {'troop': 1, 'enemy': 2, 'target': 9, 'skill': 1, 'value': 2}], 'enemies': {'1': []}}
        b = copy.deepcopy(a)
        b['damage'].append({'troop': 2, 'enemy': 2, 'target': 9, 'skill': 1, 'value': 3})
        self.assertFalse(additions.compare_file('slice_d3.json', a, b)[1])


class DraftTests(unittest.TestCase):
    """交付单的变更记录草稿只取草稿节；交接板等节标题带后缀时也不能贴进变更记录。"""

    def test_suffixed_sections_end_draft_and_later_draft_kept(self):
        sheet = ('# 交付\n- 状态：**可合并**；待核查\n\n## 变更记录草稿\n\n## 2026-10-18 【Codex·沙僧】甲\n\n- a\n\n'
                 '## 2026-10-18 【Codex·沙僧】乙\n\n- b\n\n## 交接板（由唐僧在main并入）\n\n- 板\n\n'
                 '## 用户定案的追加变更记录草稿\n\n## 2026-10-18 【Codex·沙僧】丙\n\n- c\n\n'
                 '## 进度账\n\n- 账\n\n## 本分支提交\n\n- x\n')
        body = merge.draft(sheet)
        self.assertEqual([line for line in body.splitlines() if line.startswith('## ')],
                         ['## 2026-10-18 【Codex·沙僧】甲', '## 2026-10-18 【Codex·沙僧】乙', '## 2026-10-18 【Codex·沙僧】丙'])
        self.assertNotIn('板', body)
        self.assertNotIn('账', body)

    def test_unmarked_or_empty_draft_rejected(self):
        with self.assertRaises(RuntimeError):
            merge.draft('- 状态：进行中\n\n## 变更记录草稿\n\n## 日期 【Claude】x\n')
        with self.assertRaises(RuntimeError):
            merge.draft('- 状态：可合并\n\n## 变更记录草稿\n\n## 交接板\n- y\n')
        body = '\n\n## 待总装并入变更记录的核查条目\n\n## 日期 【Codex·沙僧】x\n\n- y\n'
        self.assertTrue(merge.draft('- 核查／沙僧（Codex）；状态：可合并（问题批保留待核）。' + body))
        for head in ['- 核查／沙僧（Codex）；状态：WIP，勿合并。', '- 上期写过状态：可合并']:
            with self.assertRaises(RuntimeError):
                merge.draft(head + body)


    def test_problem_only_sheet_gets_minimal_entry(self):
        sheet = ('# 交付：codex/review-x\n\n- 核查／沙僧（Codex）；状态：可合并（仅问题交付）。\n\n## 接续前现场记录\n\n- 现场\n\n'
                 '## 本期问题交总装\n\n- P2 撤图误接受，见[报告](../核查报告_x.md)\n\n## 文档选测\n\n- 退出 0\n')
        with contextlib.redirect_stderr(io.StringIO()):
            body = merge.draft(sheet)
        self.assertRegex(body.splitlines()[0], r'^## \d{4}-\d\d-\d\d 【Codex·沙僧】codex/review-x（仅交问题，不销账）$')
        self.assertIn('P2 撤图误接受', body)
        self.assertNotIn('现场', body)
        self.assertNotIn('退出 0', body)
        # 既无草稿也无问题节：报错说清要补哪一节；草稿节在但为空仍拒（不退回问题节）
        with self.assertRaisesRegex(RuntimeError, '变更记录草稿.*问题'):
            merge.draft('# 交付：codex/y\n- 状态：可合并\n\n## 文档选测\n\n- z\n')
        with self.assertRaisesRegex(RuntimeError, '为空'):
            merge.draft('- 状态：可合并\n\n## 变更记录草稿\n\n## 本期问题\n\n- p\n')

    def test_mentions_whole_branch_name_only(self):
        self.assertTrue(merge.mentions('| A | 分支 claude/wukong-x（从 main 切） |', 'claude/wukong-x'))
        self.assertTrue(merge.mentions('停在 `claude/wukong-x`', 'claude/wukong-x'))
        for text in ['分支 claude/wukong-x1（从 x 末端切）', 'claude/wukong-x-2b', 'claude/wukong-x/sub', 'claude/wukong-x.bak']:
            self.assertFalse(merge.mentions(text, 'claude/wukong-x'), text)

    def test_placeholder_only_as_whole_line(self):
        ok = '- 状态：可合并\n\n## 变更记录草稿\n\n## 日期 【Claude】x\n\n- 修了草稿里出现「待写」二字被拒的问题\n'
        self.assertIn('待写', merge.draft(ok))
        self.assertTrue(merge.draft('状态：**可合并**（八戒）\n\n## 变更记录草稿\n\n## 日期 【Claude】x\n\n- y\n'))
        for line in ['待写', '（待写）', '- 待写']:
            with self.assertRaises(RuntimeError):
                merge.draft('- 状态：可合并\n\n## 变更记录草稿\n\n## 日期 【Claude】x\n\n' + line + '\n')

    def test_relink_from_delivery_folder(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / '00_项目管理/规则').mkdir(parents=True)
            (root / '00_项目管理/规则/甲.md').write_text('x')
            (root / 'A.md').write_text('x')
            body = '[甲](../规则/甲.md#节) [乙](规则/甲.md) [根](../../A.md) [外](https://e.x) [缺](../无.md)'
            self.assertEqual(merge.relink(body, root), '[甲](规则/甲.md#节) [乙](规则/甲.md) [根](../A.md) [外](https://e.x) [缺](../无.md)')

    def test_relink_ambiguous_target_follows_delivery_folder(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for rel in ['00_项目管理/交付/README.md', '00_项目管理/README.md', 'README.md',
                        '00_项目管理/交付/附件/甲.md', '00_项目管理/附件/甲.md']:
                (root / rel).parent.mkdir(parents=True, exist_ok=True)
                (root / rel).write_text(rel)
            err = io.StringIO()
            with contextlib.redirect_stderr(err):
                out = merge.relink('[a](../README.md) [b](README.md) [c](附件/甲.md#x) [d](../../README.md)', root)
            # ../README.md 按交付目录是 00_项目管理/README.md；README.md 是交付 README；附件/甲.md 是交付目录下那份
            self.assertEqual(out, '[a](README.md) [b](交付/README.md) [c](交付/附件/甲.md#x) [d](../README.md)')
            self.assertEqual(err.getvalue().count('提示'), 3)
            # 两种口径指同一文件时不提示、结果不变
            err = io.StringIO()
            with contextlib.redirect_stderr(err):
                self.assertEqual(merge.relink('[e](../../00_项目管理/README.md)', root), '[e](README.md)')
            self.assertEqual(err.getvalue(), '')


class ParallelTestRunnerTests(unittest.TestCase):
    """并行测试.py：偶发重跑、首次与重跑分别保留、慢的先跑、共用并发上限、工程未变时沿用上轮结果。"""
    OK, BAD = 'TEST_RESULT={"passed":1,"total":1}', 'TEST_RESULT={"passed":0,"total":1}'

    def setUp(self):
        self.tmpdir = tempfile.TemporaryDirectory()
        self.tmp = Path(self.tmpdir.name)
        (self.tmp / 'proj/tests').mkdir(parents=True)
        for n in 'abc':
            (self.tmp / 'proj/tests' / (n + '.tscn')).touch()
        self.state = self.tmp / 'state'
        # 假 Godot：--version 照常回答；每次运行把场景名记进 runs；b 在 seen 不存在时失败一次；FAIL_C 时 c 失败；
        # BUSY 时用 mkdir 当互斥标记，检测同一时刻是否有两个测试在跑
        self.godot = self.tmp / 'godot'
        self.godot.write_text('#!/bin/zsh\nzmodload zsh/datetime\nn=${@[-1]:t}\n[[ $n == --version ]] && { echo 4.x; exit 0; }\n'
                              'print -r -- $n >> %(t)s/runs\n'
                              'if [[ -n ${SPIN:-} ]]; then i=0; while (( i++ < 400000 )); do :; done; fi\n'
                              'if [[ -n ${BUSY:-} ]]; then mkdir %(t)s/busy 2>/dev/null || touch %(t)s/overlap; sleep 0.3; rmdir %(t)s/busy 2>/dev/null; fi\n'
                              'if [[ $n == b.tscn && -n ${FLAKY_B:-} && ! -e %(t)s/seen ]]; then touch %(t)s/seen; echo \'%(bad)s\'; exit 1; fi\n'
                              'if [[ $n == c.tscn && -n ${PARSE_C:-} ]]; then echo "SCRIPT ERROR: Parse Error: Expected end of statement." >&2; sleep 30; fi\n'
                              'if [[ $n == c.tscn && -n ${FAIL_C:-} ]]; then echo \'%(bad)s\'; exit 1; fi\necho \'%(ok)s\'\n'
                              % {'t': self.tmp, 'bad': self.BAD, 'ok': self.OK})
        self.godot.chmod(0o755)

    def tearDown(self):
        self.tmpdir.cleanup()

    def run_tests(self, *args, jobs=2, **env):
        (self.tmp / 'runs').unlink(missing_ok=True)
        cmd = [sys.executable, str(HERE / '并行测试.py'), '--jobs', str(jobs), str(self.godot), str(self.tmp / 'proj'), *args]
        base = {k: v for k, v in os.environ.items() if k not in ('CHECK_FULL', 'CHECK_JOBS', 'CHECK_LOG_DIR')}
        env = dict(base, XIYOU_TEST_STATE_DIR=str(self.state), **{'CHECK_GLOBAL_JOBS': '4', **env})
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=60, env=env)
        runs = (self.tmp / 'runs').read_text().split() if (self.tmp / 'runs').exists() else []
        return p, runs

    def test_flaky_rerun_and_real_failure(self):
        p, _ = self.run_tests(FLAKY_B='1')
        self.assertEqual(p.returncode, 0, p.stdout)
        self.assertIn('⚠ b.tscn 并行时失败', p.stdout)
        self.assertIn('单独重跑通过', p.stdout)
        p, _ = self.run_tests('--full', FAIL_C='1')
        self.assertEqual(p.returncode, 1, p.stdout)
        self.assertIn('✗ c.tscn', p.stdout)

    def test_parse_error_is_not_rerun_as_flaky(self):
        # 白龙 garou3（tools27）：解析错误是确定的，原来按偶发再单独跑一次，又等一次槽、再报一次
        p, runs = self.run_tests(PARSE_C='1')
        self.assertEqual(p.returncode, 1, p.stdout)
        self.assertEqual(runs.count('c.tscn'), 1, runs)
        self.assertIn('✗ c.tscn (rc=143)', p.stdout)
        self.assertIn('语法检查.py', p.stdout)
        par = load('par_norerun', HERE / '并行测试.py')
        self.assertTrue(par.NO_RERUN_PARSE_ERROR)

    def test_short_prefix_stops_unless_star_or_wide(self):
        """回退开关 XIYOU_BARE_PREFIX=1（旧行为：不带 * 也按前缀）下的 40 个上限（tools27）。"""
        # 白龙_8（tools27）：xiyou_battle、xiyou_rules 这类短名扩成几十个场景，车道照抄就排进 50 多个；超过上限先停下
        for i in range(4):
            (self.tmp / 'proj/tests' / ('x%d.tscn' % i)).touch()
        p, runs = self.run_tests('x', XIYOU_PREFIX_STOP='3', XIYOU_BARE_PREFIX='1')
        self.assertEqual(p.returncode, 2, p.stdout)
        self.assertIn('前缀扩出的场景太多', p.stdout)
        self.assertEqual(runs, [])
        p, runs = self.run_tests('x*', XIYOU_PREFIX_STOP='3', XIYOU_BARE_PREFIX='1')
        self.assertEqual((p.returncode, sorted(runs)), (0, ['x0.tscn', 'x1.tscn', 'x2.tscn', 'x3.tscn']), p.stdout)
        p, runs = self.run_tests('--full', '--wide', 'x', XIYOU_PREFIX_STOP='3', XIYOU_BARE_PREFIX='1')
        self.assertEqual((p.returncode, len(runs)), (0, 4), p.stdout)
        p, runs = self.run_tests('--full', 'x', XIYOU_PREFIX_STOP='0', XIYOU_BARE_PREFIX='1')
        self.assertEqual((p.returncode, len(runs)), (0, 4), p.stdout)
        p, runs = self.run_tests('--full', 'x1', 'x2.tscn', 'a', XIYOU_PREFIX_STOP='3', XIYOU_BARE_PREFIX='1')  # 全名与小前缀不受影响
        self.assertEqual((p.returncode, sorted(runs)), (0, ['a.tscn', 'x1.tscn', 'x2.tscn']), p.stdout)
        par = load('par_stop', HERE / '并行测试.py')
        self.assertEqual(par.PREFIX_STOP, 40)

    def test_bare_name_matches_full_name_only_by_default(self):
        """tools38（白龙_8）：不带 * 的名字只按全名选，要前缀显式写「前缀*」；只有前缀匹配时提示，不再悄悄扩开。"""
        for i in range(4):
            (self.tmp / 'proj/tests' / ('x%d.tscn' % i)).touch()
        (self.tmp / 'proj/tests/x.tscn').touch()
        p, runs = self.run_tests('--full', 'x')
        self.assertEqual((p.returncode, runs), (0, ['x.tscn']), p.stdout)
        self.assertIn('另有 4 个同前缀场景没选', p.stdout)
        p, runs = self.run_tests('--full', 'x*')
        self.assertEqual(len(runs), 5, p.stdout)
        p, runs = self.run_tests('--full', 'x1', 'a')
        self.assertEqual(sorted(runs), ['a.tscn', 'x1.tscn'], p.stdout)
        p, runs = self.run_tests('--full', 'x', 'a', XIYOU_BARE_PREFIX='1')   # 回退：旧行为
        self.assertEqual(len(runs), 6, p.stdout)
        (self.tmp / 'proj/tests/x.tscn').unlink()
        p, runs = self.run_tests('--full', 'x', 'a')                          # 只有前缀可匹配：提示，不扩
        self.assertEqual(runs, ['a.tscn'], p.stdout)
        self.assertIn('x 不是场景全名', p.stdout)

    def test_names_file_and_wide_prefix_hint(self):
        names = self.tmp / 'names.txt'
        names.write_text('# 选测清单\na.tscn\n\nc  # 尾注释\n')
        p, runs = self.run_tests('--names-file', str(names))
        self.assertEqual(p.returncode, 0, p.stdout)
        self.assertEqual(sorted(runs), ['a.tscn', 'c.tscn'])
        self.assertNotIn('前缀', p.stdout)
        p, runs = self.run_tests('*', XIYOU_PREFIX_HINT='2')  # 空前缀（写 *）匹配全部 3 个
        self.assertIn('前缀  匹配 3 个场景', p.stdout)

    def test_new_class_name_triggers_one_import(self):
        # 八戒 10-29：车道新加带 class_name 的脚本后直接跑并行测试，新类名不在导入缓存里、解析不到
        (self.tmp / 'proj/new_thing.gd').write_text('extends Node\nclass_name NewThing\n')
        p, runs = self.run_tests('a')
        self.assertEqual(runs, ['--import', 'a.tscn'], p.stdout)
        self.assertIn('NewThing', p.stdout)
        (self.tmp / 'proj/.godot').mkdir()
        (self.tmp / 'proj/.godot/global_script_class_cache.cfg').write_text('list=[{\n"class": &"NewThing",\n}]\n')
        p, runs = self.run_tests('a')
        self.assertEqual(runs, ['a.tscn'], p.stdout)

    def test_rerun_keeps_first_attempt_and_ledger(self):
        logs = self.tmp / 'logs'
        p, _ = self.run_tests('--log-dir', str(logs), FLAKY_B='1')
        self.assertEqual(p.returncode, 0, p.stdout)
        self.assertIn(self.BAD, (logs / 'b.log').read_text())
        self.assertIn(self.OK, (logs / 'b.rerun1.log').read_text())
        row = next(r for r in json.loads((logs / 'test_timings.json').read_text())['scenes'] if r['name'] == 'b.tscn')
        self.assertEqual([(x['rc'], x['passed']) for x in row['attempts']], [(1, False), (0, True)])
        self.assertTrue(row['passed'])
        ledger = [json.loads(l) for l in (self.state / 'flaky.jsonl').read_text().splitlines()]
        self.assertEqual([(r['scene'], len(r['attempts'])) for r in ledger], [('b.tscn', 2)])
        (self.tmp / 'seen').unlink()
        p, _ = self.run_tests('--full', FLAKY_B='1')
        self.assertIn('b.tscn 累计偶发 2 次', p.stdout)
        self.assertEqual(len((self.state / 'flaky.jsonl').read_text().splitlines()), 2)

    def test_default_log_dir_keeps_failure_detail_and_quiet(self):
        """八戒期二、期三：没给 --log-dir 时失败明细只在屏幕上 8 行，管道给 tail 看不全。"""
        p, _ = self.run_tests('--full', FAIL_C='1')
        self.assertEqual(p.returncode, 1, p.stdout)
        logs = sorted((self.tmp.resolve() / '04_验证/本地结果/并行测试').iterdir())
        self.assertEqual(len(logs), 1)
        self.assertIn('  · 日志：' + str(logs[0]), p.stdout)
        self.assertIn('完整输出：' + str(logs[0] / 'c.rerun1.log'), p.stdout)  # 单独重跑仍失败：指向最后一次
        self.assertIn(self.BAD, (logs[0] / 'c.log').read_text())
        self.assertNotIn('\r', p.stdout)
        p, _ = self.run_tests('--full', '--quiet', FAIL_C='1')
        self.assertNotIn('✓', p.stdout)
        self.assertIn('✗ c.tscn', p.stdout)
        self.assertIn('有失败', p.stdout)
        p, _ = self.run_tests('--full', '--quiet')
        self.assertEqual(p.returncode, 0, p.stdout)
        self.assertIn('3 个场景，全部通过', p.stdout)

    def test_quiet_still_heartbeats_for_long_task_watchdog(self):
        # 八戒 dev.206：长任务里加 --quiet 整段没输出，被一小时无输出看门狗杀掉；--quiet 只省通过行，心跳照打
        p, _ = self.run_tests('--full', '--quiet', jobs=3, BUSY='1', XIYOU_TEST_HEARTBEAT='0.1', CHECK_GLOBAL_JOBS='1')
        self.assertEqual(p.returncode, 0, p.stdout)
        self.assertIn('进行中：完成', p.stdout)
        self.assertNotIn('✓', p.stdout)

    def test_timings_record_child_user_cpu(self):
        # 八戒 dev.206：test_timings.json 只有墙钟，负载高时分不清场景慢还是机器满；每次尝试另记子进程 user／sys CPU
        logs = self.tmp / 'logs'
        p, _ = self.run_tests('--full', '--log-dir', str(logs), FLAKY_B='1', SPIN='1')
        self.assertEqual(p.returncode, 0, p.stdout)
        rows = {r['name']: r for r in json.loads((logs / 'test_timings.json').read_text())['scenes']}
        for r in rows.values():
            self.assertEqual(r['userCpuSeconds'], r['attempts'][0]['userCpuSeconds'])
            for t in r['attempts']:
                # 假 Godot 固定空转 40 万次（约 0.35 秒 CPU）；原按墙钟转 0.3 秒，机器满时分不到 0.1 秒 CPU 而偶发（哪吒_10）
                self.assertGreater(t['userCpuSeconds'], 0.1, r)
                self.assertGreaterEqual(t['sysCpuSeconds'], 0)
        self.assertEqual(len(rows['b.tscn']['attempts']), 2)

    def test_run_with_rusage_timeout_keeps_partial_output(self):
        par = load('par_rusage', HERE / '并行测试.py')
        rc, out, cpu = par.run_with_rusage(['sh', '-c', 'echo early; echo err >&2; sleep 30'], dict(os.environ), 0.5)
        self.assertEqual(rc, 142)
        self.assertIn('early', out)
        self.assertIn('err', out)
        self.assertGreaterEqual(cpu['user'], 0)
        rc, out, _ = par.run_with_rusage(['sh', '-c', 'echo hi; exit 3'], dict(os.environ), 10)
        self.assertEqual((rc, out), (3, 'hi\n'))

    def test_script_parse_error_fails_fast_instead_of_waiting_for_timeout(self):
        """八戒宿傩交付单：脚本解析错误时 Godot 不退出，要等单场景超时（600 秒）才判失败。出现 Godot 的解析错误行就立刻终止；
        测试正文里打印的 "Parse Error"（如 JSON 解析失败的断言信息）不算。"""
        import time as _t
        par = load('par_fatal', HERE / '并行测试.py')
        t0 = _t.monotonic()
        rc, out, _ = par.run_with_rusage(['sh', '-c', 'echo "SCRIPT ERROR: Parse Error: Identifier x not declared in the current scope." >&2; sleep 60'],
                                         dict(os.environ), 60, par.FATAL_LOAD)
        self.assertLess(_t.monotonic() - t0, 20)
        self.assertEqual(rc, 143)
        self.assertIn('提前终止', out)
        self.assertIn('Identifier x', out)
        rc, out, _ = par.run_with_rusage(['sh', '-c', 'echo \'ERROR: Failed to load script "res://a.gd" with error "Parse error".\' >&2; sleep 60'],
                                         dict(os.environ), 60, par.FATAL_LOAD)
        self.assertEqual(rc, 143)
        rc, out, _ = par.run_with_rusage(['sh', '-c', 'echo "assert: JSON Parse Error: bad input"; exit 0'], dict(os.environ), 10, par.FATAL_LOAD)
        self.assertEqual((rc, 'JSON Parse Error' in out), (0, True))

    def test_runtime_script_error_fails_fast(self):
        """T226：运行期 SCRIPT ERROR（不止解析错误）也立即终止、rc 143、保留错误行；正文里非行首的字样和长测试不误杀。"""
        import time as _t
        par = load('par_fatal2', HERE / '并行测试.py')
        t0 = _t.monotonic()
        rc, out, _ = par.run_with_rusage(['sh', '-c', 'echo "SCRIPT ERROR: Invalid call. Nonexistent function foo" >&2; sleep 60'],
                                         dict(os.environ), 60, par.FATAL_ERROR)
        self.assertLess(_t.monotonic() - t0, 20)
        self.assertEqual(rc, 143)
        self.assertIn('Nonexistent function foo', out)
        rc, out, _ = par.run_with_rusage(['sh', '-c', 'echo "note: expect SCRIPT ERROR: x"; sleep 1; echo TEST_RESULT=ok'],
                                         dict(os.environ), 30, par.FATAL_ERROR)
        self.assertEqual(rc, 0)

    def test_failure_summary_is_last_and_written_for_checker(self):
        """哪吒_7 t4 第 1 项：长任务日志里失败明细夹在几百行进度中间，收尾单列失败场景与日志路径，并交给 检查.sh 汇总。"""
        summary = self.tmp / 'failed.tsv'
        p, _ = self.run_tests('--full', FAIL_C='1', CHECK_FAILED_FILE=str(summary))
        self.assertEqual(p.returncode, 1, p.stdout)
        log = sorted((self.tmp.resolve() / '04_验证/本地结果/并行测试').iterdir())[-1] / 'c.rerun1.log'
        tail = p.stdout.rstrip('\n').splitlines()[-2:]
        self.assertEqual(tail, ['  ✗ 失败场景 1 个：', '      c.tscn → ' + str(log)], p.stdout)
        self.assertEqual(summary.read_text(), 'c.tscn\t%s\n' % log)
        self.assertEqual(json.loads((log.parent / 'test_timings.json').read_text())['failed'], ['c.tscn'])
        p, _ = self.run_tests('--full', CHECK_FAILED_FILE=str(summary))
        self.assertEqual(p.returncode, 0, p.stdout)
        self.assertEqual(summary.read_text(), '')  # 通过时清空，免得 检查.sh 读到上一轮的
        self.assertNotIn('失败场景', p.stdout)

    def test_slowest_first(self):
        self.state.mkdir()
        (self.state / 'timings.json').write_text(json.dumps({'a.tscn': 1, 'c.tscn': 100}))
        _, runs = self.run_tests(jobs=1)
        self.assertEqual(runs, ['c.tscn', 'b.tscn', 'a.tscn'])  # 没有记录的排中间（按已知耗时的中位数），哪吒_42

    def test_history_median_orders_queue_and_slowest_ten_printed(self):
        # 最近几次的中位数排队：一次负载尖峰（a 上次 500 秒）不压过常年更慢的 c；收尾打印最慢场景
        self.state.mkdir()
        (self.state / 'timings.json').write_text(json.dumps({'a.tscn': 500, 'b.tscn': 5, 'c.tscn': 5}))
        (self.state / 'timing_history.json').write_text(json.dumps({'a.tscn': [2, 3, 500], 'b.tscn': [5], 'c.tscn': [50, 60, 40]}))
        p, runs = self.run_tests(jobs=1)
        self.assertEqual(runs, ['c.tscn', 'b.tscn', 'a.tscn'])
        self.assertIn('最慢 3 个场景', p.stdout)
        hist = json.loads((self.state / 'timing_history.json').read_text())
        self.assertEqual(len(hist['a.tscn']), 4)  # 追加本次
        for i in range(8):
            self.run_tests('--full', jobs=1)
        self.assertEqual(len(json.loads((self.state / 'timing_history.json').read_text())['a.tscn']), 5)  # 只留最近 5 次

    def test_order_switch_off_runs_by_name(self):
        self.state.mkdir()
        (self.state / 'timings.json').write_text(json.dumps({'a.tscn': 1, 'c.tscn': 100}))
        _, runs = self.run_tests(jobs=1, XIYOU_TEST_ORDER='name')  # 回退：不按耗时排
        self.assertEqual(runs, ['a.tscn', 'b.tscn', 'c.tscn'])

    def test_unchanged_project_reuses_passes_and_reruns_failures(self):
        p, runs = self.run_tests(jobs=1, FAIL_C='1')
        self.assertEqual((p.returncode, sorted(runs)), (1, ['a.tscn', 'b.tscn', 'c.tscn']))
        p, runs = self.run_tests(jobs=1)
        self.assertEqual((p.returncode, runs), (0, ['c.tscn']), p.stdout)
        self.assertIn('✓ a.tscn {"passed":1,"total":1}（沿用）', p.stdout)
        p, runs = self.run_tests(jobs=1)
        self.assertEqual((p.returncode, runs), (0, []), p.stdout)
        for args, env in [(('--full',), {}), ((), {'CHECK_FULL': '1'})]:
            _, runs = self.run_tests(*args, jobs=1, **env)
            self.assertEqual(sorted(runs), ['a.tscn', 'b.tscn', 'c.tscn'])
        _, runs = self.run_tests('a', 'b', jobs=1)  # 只跑指定场景时不沿用
        self.assertEqual(sorted(runs), ['a.tscn', 'b.tscn'])
        (self.tmp / 'proj/data.json').write_text('{}')  # 工程里任何文件变了都整轮
        _, runs = self.run_tests(jobs=1)
        self.assertEqual(sorted(runs), ['a.tscn', 'b.tscn', 'c.tscn'])
        (self.tmp / 'proj/data.json').write_text('{"x":1}')  # 同大小改内容也算变
        _, runs = self.run_tests(jobs=1)
        self.assertEqual(len(runs), 3)
        (self.tmp / 'proj/.godot').mkdir()
        (self.tmp / 'proj/.godot/cache').write_text('x')  # 导入缓存不算工程输入
        _, runs = self.run_tests(jobs=1)
        self.assertEqual(runs, [])
        (self.tmp / 'proj/tests/d.tscn').touch()  # 新场景：整轮
        _, runs = self.run_tests(jobs=1)
        self.assertEqual(len(runs), 4)
        for f in (self.state / 'results').glob('*.json'):
            f.write_text('坏')  # 记录读不了：整轮
        _, runs = self.run_tests(jobs=1)
        self.assertEqual(len(runs), 4)

    def test_selected_scenes_reuse_with_flag_and_merge_into_whole(self):
        # 选测（检查.sh --affected 传 --reuse）：同指纹下沿用上次通过的；选测结果并进同一指纹的记录，之后整轮只补跑没跑过的
        p, runs = self.run_tests('--reuse', 'a', 'c', jobs=1, FAIL_C='1')
        self.assertEqual((p.returncode, sorted(runs)), (1, ['a.tscn', 'c.tscn']), p.stdout)
        p, runs = self.run_tests('--reuse', 'a', 'c', jobs=1)
        self.assertEqual((p.returncode, runs), (0, ['c.tscn']), p.stdout)
        self.assertIn('✓ a.tscn {"passed":1,"total":1}（沿用）', p.stdout)
        p, runs = self.run_tests(jobs=1)  # 整轮：a、c 沿用，只补跑 b
        self.assertEqual((p.returncode, runs), (0, ['b.tscn']), p.stdout)
        p, runs = self.run_tests('--reuse', 'b', jobs=1)
        self.assertEqual(runs, [])
        _, runs = self.run_tests('--reuse', '--full', 'b', jobs=1)
        self.assertEqual(runs, ['b.tscn'])
        (self.tmp / 'proj/data.json').write_text('{}')  # 指纹变了：选测也全跑
        _, runs = self.run_tests('--reuse', 'a', 'b', jobs=1)
        self.assertEqual(sorted(runs), ['a.tscn', 'b.tscn'])

    def test_rules_only_filter_bypasses_reuse_ledger(self):
        # 沙僧第四期 T1：RULES_ONLY_* 过滤时 xiyou_rules 非 part0 只记 1 项成功，指纹又不含过滤值；
        # 过滤运行既不能沿用普通记录，也不能把结果写进去，清掉环境后的普通沿用要整轮重跑
        p, runs = self.run_tests(jobs=1, RULES_ONLY_TROOPS='833')
        self.assertEqual((p.returncode, len(runs)), (0, 3), p.stdout)
        self.assertIn('不读写沿用记录', p.stdout)
        self.assertFalse(list((self.state / 'results').glob('*.json')) if (self.state / 'results').exists() else [])
        p, runs = self.run_tests('--reuse', 'a', jobs=1, RULES_ONLY_ACTORS='5')
        self.assertEqual(runs, ['a.tscn'])
        p, runs = self.run_tests(jobs=1)  # 清环境：没有可沿用的过滤结果，整轮
        self.assertEqual((p.returncode, len(runs)), (0, 3), p.stdout)
        self.assertNotIn('沿用', p.stdout)
        p, runs = self.run_tests(jobs=1, RULES_ONLY_TROOPS='833')  # 有普通记录时过滤运行也不沿用
        self.assertEqual(len(runs), 3)
        p, runs = self.run_tests(jobs=1)  # 普通记录未被过滤运行改写，照常沿用
        self.assertEqual(runs, [])

    def test_whitespace_only_rules_filter_never_writes_reuse_ledger(self):
        # 沙僧第五期 C2：只给空白（制表符等）时原来被 .strip() 当作没过滤，xiyou_rules 却解析成编号 0、非 part0 只报 1 项，
        # 结果写进普通沿用账，清环境后仍沿用。原始值非空一律当过滤：不读不写沿用账
        for key in ('RULES_ONLY_TROOPS', 'RULES_ONLY_ACTORS'):
            for blank in ('\t', ' ', '\n', ' \t\n'):
                shutil.rmtree(self.state, ignore_errors=True)
                p, runs = self.run_tests(jobs=1, **{key: blank})
                self.assertEqual((p.returncode, len(runs)), (0, 3), p.stdout)
                self.assertIn('不读写沿用记录', p.stdout)
                self.assertFalse(list((self.state / 'results').glob('*.json')) if (self.state / 'results').exists() else [], repr(blank))
                p, runs = self.run_tests(jobs=1)  # 清环境：整轮实跑
                self.assertEqual(len(runs), 3, repr(blank))
        p, runs = self.run_tests(jobs=1, RULES_ONLY_TROOPS='')  # 空串＝没设，照常沿用
        self.assertEqual(runs, [])

    def test_corrupt_or_contradictory_cache_is_not_reused(self):
        # 沙僧 2026-10-21 P2 复现（review_phase2_cache_corruption.json）：passed=true 但 line 是失败计数仍被沿用、退出 0；
        # 合法 JSON 但结构是数组时 AttributeError。两种都应当作没有记录、整轮重跑并正常通过。
        p, runs = self.run_tests(jobs=1)
        self.assertEqual((p.returncode, len(runs)), (0, 3), p.stdout)
        [result] = list((self.state / 'results').glob('*.json'))
        data = json.loads(result.read_text())
        data['scenes']['a.tscn']['line'] = '{"passed":0,"total":999}'
        result.write_text(json.dumps(data))
        p, runs = self.run_tests(jobs=1)
        self.assertEqual((p.returncode, sorted(runs)), (0, ['a.tscn', 'b.tscn', 'c.tscn']), p.stdout)
        self.assertNotIn('沿用', p.stdout)
        self.assertNotIn('"total":999', p.stdout)
        for bad in ([], {'fingerprint': data['fingerprint'], 'scenes': []},
                    {'fingerprint': data['fingerprint'], 'scenes': dict(data['scenes'], **{'b.tscn': ['x']})},
                    {'fingerprint': data['fingerprint'], 'scenes': dict(data['scenes'], **{'b.tscn': {'passed': 1, 'line': '{"passed":1,"total":1}'}})}):
            result.write_text(json.dumps(bad))
            p, runs = self.run_tests(jobs=1)
            self.assertEqual((p.returncode, len(runs)), (0, 3), (bad, p.stdout, p.stderr))
            self.assertNotIn('Traceback', p.stderr)

    def test_heartbeat_while_waiting_and_running(self):
        # 排槽（共用上限 1、另一份占着）与长测试期间按间隔打印进度，免得长任务.py 无输出看门狗误判卡住
        p, _ = self.run_tests('--full', jobs=3, BUSY='1', XIYOU_TEST_HEARTBEAT='0.1', CHECK_GLOBAL_JOBS='1')
        self.assertEqual(p.returncode, 0, p.stdout)
        beats = [l for l in p.stdout.splitlines() if '进行中：完成' in l]
        self.assertTrue(beats, p.stdout)
        self.assertTrue(any('等槽' in l and '在跑' in l for l in beats))
        p, _ = self.run_tests('--full', jobs=3, BUSY='1', XIYOU_TEST_HEARTBEAT='0')
        self.assertNotIn('进行中：完成', p.stdout)

    def test_express_lane_skips_full_slots_for_short_single_scene(self):
        """tools30：共用槽全被占着时，一个上次只跑 1 秒的场景走快车道直接跑；快车道也被占或关掉时照常排队。"""
        import fcntl
        self.state.mkdir(parents=True, exist_ok=True)
        (self.state / 'slots').mkdir(exist_ok=True)
        (self.state / 'timings.json').write_text(json.dumps({'a.tscn': 1.0, 'b.tscn': 120.0}))
        hold = open(self.state / 'slots' / '0.lock', 'a')
        fcntl.flock(hold, fcntl.LOCK_EX)
        try:
            t0 = time.monotonic()
            p, runs = self.run_tests('--full', 'a.tscn', CHECK_GLOBAL_JOBS='1')
            self.assertEqual(p.returncode, 0, p.stdout + p.stderr)
            self.assertEqual(runs, ['a.tscn'])
            self.assertIn('快车道', p.stdout)
            self.assertLess(time.monotonic() - t0, 20)
            # 上次实测超过上限的、关掉开关的、快车道正被别人用的：都照常排队（这里共用槽一直占着，排不上，被超时杀掉前没跑）
            for args, env in [(('--full', 'b.tscn'), {}), (('--full', 'a.tscn'), {'XIYOU_SLOT_EXPRESS': '0'})]:
                with self.assertRaises(subprocess.TimeoutExpired):
                    self.run_tests_timeout(args, 4, CHECK_GLOBAL_JOBS='1', **env)
            express = open(self.state / 'slots' / 'express.lock', 'a')
            fcntl.flock(express, fcntl.LOCK_EX)
            try:
                with self.assertRaises(subprocess.TimeoutExpired):
                    self.run_tests_timeout(('--full', 'a.tscn'), 4, CHECK_GLOBAL_JOBS='1')
            finally:
                express.close()
        finally:
            hold.close()

    def run_tests_timeout(self, args, timeout, **env):
        cmd = [sys.executable, str(HERE / '并行测试.py'), '--jobs', '1', str(self.godot), str(self.tmp / 'proj'), *args]
        base = {k: v for k, v in os.environ.items() if k not in ('CHECK_FULL', 'CHECK_JOBS', 'CHECK_LOG_DIR')}
        p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, start_new_session=True,
                             env=dict(base, XIYOU_TEST_STATE_DIR=str(self.state), XIYOU_TEST_HEARTBEAT='0', **env))
        try:
            return p.communicate(timeout=timeout)
        except subprocess.TimeoutExpired:
            os.killpg(p.pid, 9)
            p.communicate()
            raise

    def test_global_slot_limit_across_runners(self):
        cmd = [sys.executable, str(HERE / '并行测试.py'), '--jobs', '3', '--full', str(self.godot), str(self.tmp / 'proj')]
        base = {k: v for k, v in os.environ.items() if k not in ('CHECK_FULL', 'CHECK_JOBS', 'CHECK_LOG_DIR')}
        env = dict(base, XIYOU_TEST_STATE_DIR=str(self.state), CHECK_GLOBAL_JOBS='1', BUSY='1')
        procs = [subprocess.Popen(cmd, stdout=subprocess.PIPE, text=True, env=env) for _ in range(2)]
        outs = [pr.communicate(timeout=60)[0] for pr in procs]
        self.assertEqual([pr.returncode for pr in procs], [0, 0], outs)
        self.assertEqual(len((self.tmp / 'runs').read_text().split()), 6)
        self.assertFalse((self.tmp / 'overlap').exists(), '共用上限 1 时仍有两个测试同时运行')

    def test_sync_probes_share_global_slots(self):
        # 两个假同步（各 3 个线程跑 node 假探针）加一轮假测试同时跑：共用上限 1 时任何时刻只能有一个在跑
        oracle = self.tmp / 'oracle'
        oracle.mkdir()
        (oracle / 'busy.cjs').write_text(
            "const fs = require('fs'), d = process.argv[2];\n"
            "try { fs.mkdirSync(d + '/busy'); } catch (e) { fs.writeFileSync(d + '/overlap', ''); }\n"
            "fs.appendFileSync(d + '/probes', 'p\\n');\n"
            "const t = Date.now(); while (Date.now() - t < 300) {}\n"
            "try { fs.rmdirSync(d + '/busy'); } catch (e) {}\n")
        base = {k: v for k, v in os.environ.items() if k not in ('CHECK_FULL', 'CHECK_JOBS', 'CHECK_LOG_DIR')}
        env = dict(base, XIYOU_TEST_STATE_DIR=str(self.state), CHECK_GLOBAL_JOBS='1', BUSY='1')
        tests = subprocess.Popen([sys.executable, str(HERE / '并行测试.py'), '--jobs', '3', '--full', str(self.godot), str(self.tmp / 'proj')],
                                 stdout=subprocess.PIPE, text=True, env=env)
        import concurrent.futures
        with mock.patch.dict(os.environ, env), mock.patch.object(sync, 'ORACLE_DIR', oracle), \
                concurrent.futures.ThreadPoolExecutor(6) as pool:
            codes = list(pool.map(lambda _: sync.run_node(['busy.cjs', str(self.tmp)], dict(os.environ)).returncode, range(6)))
        out = tests.communicate(timeout=60)[0]
        self.assertEqual((codes, tests.returncode), ([0] * 6, 0), out)
        self.assertEqual(len((self.tmp / 'probes').read_text().split()), 6)
        self.assertEqual(len((self.tmp / 'runs').read_text().split()), 3)
        self.assertFalse((self.tmp / 'overlap').exists(), '共用上限 1 时同步探针与测试仍同时运行')



class SlotWeightTests(unittest.TestCase):
    """共用槽按权重占（吃内存的探针多占几槽）、多槽进程不被单槽进程饿死、排队心跳、同步与占槽.py 都走这个池。"""
    def setUp(self):
        self.tmpdir = tempfile.TemporaryDirectory()
        self.state = Path(self.tmpdir.name)
        self.par = load('par_slots', HERE / '并行测试.py')

    def tearDown(self):
        self.tmpdir.cleanup()

    def hold(self, weight, limit, until, out, name):
        """在子线程里占 weight 槽，记下占到的槽号，直到 until 事件被置位。"""
        import threading
        def body():
            with self.par.global_slot(self.state, limit, weight) as got:
                out[name] = got
                until.wait(10)
        t = threading.Thread(target=body, daemon=True)
        t.start()
        return t

    def live_pid(self):
        """一个确定活着、归本用户的进程号（假等候者用）。原来用 os.getppid()：测试从后台子壳启动、父进程先退出时
        ppid 变成 1（launchd），os.kill(1, 0) 报 PermissionError，earlier_waiter 当它不存在，2 项必挂（tools-slot-flaky）。"""
        child = subprocess.Popen([sys.executable, '-c', 'import time; time.sleep(120)'])
        self.addCleanup(lambda: (child.kill(), child.wait()))
        return child.pid

    def wait_for(self, cond, seconds=5):
        import time
        t0 = time.monotonic()
        while not cond() and time.monotonic() - t0 < seconds:
            time.sleep(0.05)
        return cond()

    HOG = """import importlib.util, sys, threading, time
spec = importlib.util.spec_from_file_location('p', sys.argv[1]); p = importlib.util.module_from_spec(spec); spec.loader.exec_module(p)
state, limit, seconds = __import__('pathlib').Path(sys.argv[2]), int(sys.argv[3]), float(sys.argv[4])
mode = sys.argv[5]
if mode == 'hog':  # 批测：limit 个线程，放掉马上重抢
    end = time.monotonic() + seconds
    stop = state / 'hog_stop'   # 需要时由测试喊停：不靠固定时长，机器忙时进程起得慢也不会提前放槽
    held = threading.Barrier(limit, action=lambda: (state / 'hog_ready').touch())  # 全部槽都占上才放来者
    def worker():
        first = True
        while time.monotonic() < end and not stop.exists():
            with p.global_slot(state, limit):
                if first:
                    held.wait(); first = False
                time.sleep(0.2)
    ts = [threading.Thread(target=worker) for _ in range(limit)]
    [t.start() for t in ts]; [t.join() for t in ts]
    print('HOG_DONE', flush=True)
else:  # 别的工作树来要一个槽
    t0 = time.monotonic()
    with p.global_slot(state, limit):
        print('GOT %.2f' % (time.monotonic() - t0), flush=True)
"""

    def contend(self, queue):
        """主工作区批测占满上限时，另一个进程要一个槽要等多久（秒）。"""
        script = self.state / 'hog.py'
        script.write_text(self.HOG)
        env = dict(os.environ, XIYOU_SLOT_QUEUE='1' if queue else '0')
        args = [sys.executable, str(script), str(HERE / '并行测试.py'), str(self.state), '2']
        (self.state / 'hog_ready').unlink(missing_ok=True)
        hog = subprocess.Popen(args + ['4', 'hog'], env=env, stdout=subprocess.DEVNULL)
        try:
            self.assertTrue(self.wait_for(lambda: (self.state / 'hog_ready').exists(), 30))  # 负载高时 hog 起得慢：等它真占满
            got = subprocess.run(args + ['0', 'one'], env=env, capture_output=True, text=True, timeout=30).stdout
        finally:
            hog.wait(30)
        return float(got.split()[1])

    def test_queue_lets_other_process_in_while_batch_hogs_slots(self):
        """10-28 哪吒、八戒实测：批测把共用上限占满时别的工作树排 1～1.5 小时。旧行为下来者要等批测整个跑完，排队后一轮就拿到。"""
        # 旧行为（不排队）只打印作对照、不断言：放槽与重抢之间谁先到是竞速，负载约 23 时来者 1.5 秒就抢到过（哪吒_7 t4 第 4 项，
        # 哪吒_6 交付时负载约 16 下 171/172 就是这一项）。排队后的上限是确定的：前面没有别的等候者，下一轮放槽就归它
        old = self.contend(queue=False)
        new = self.contend(queue=True)
        print('  不排队 %.2f 秒，排队 %.2f 秒' % (old, new), file=sys.stderr)
        self.assertLess(new, 1.5)
        self.assertFalse(list((self.state / 'slots/queue').iterdir()))  # 排队文件都收走了

    PRIO = """import importlib.util, sys, time
spec = importlib.util.spec_from_file_location('p', sys.argv[1]); p = importlib.util.module_from_spec(spec); spec.loader.exec_module(p)
state, limit, weight, hold = __import__('pathlib').Path(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]), float(sys.argv[5])
(state / ('start_' + sys.argv[6])).touch()
with p.global_slot(state, limit, weight, priority=p.slot_priority('.')):
    print('GOT %f' % time.time(), flush=True)
    time.sleep(hold)
"""

    def test_main_worktree_waiter_goes_before_earlier_lane_waiters(self):
        """10-29～30：总装合并选测「等槽 4，在跑 无」排 40 分钟～1 小时多。车道批测占满上限、另一车道先排着时，
        后来的总装请求（XIYOU_SLOT_PRIORITY=1）先拿到槽；车道批测已在跑的不打断，放槽后不再重抢。"""
        script = self.state / 'hog.py'
        script.write_text(self.HOG)
        prio = self.state / 'prio.py'
        prio.write_text(self.PRIO)
        lane = dict(os.environ, XIYOU_SLOT_PRIORITY='0')
        main = dict(os.environ, XIYOU_SLOT_PRIORITY='1')
        par = str(HERE / '并行测试.py')
        (self.state / 'hog_stop').unlink(missing_ok=True)
        hog = subprocess.Popen([sys.executable, str(script), par, str(self.state), '1', '600', 'hog'], env=lane, stdout=subprocess.DEVNULL)
        try:
            self.assertTrue(self.wait_for(lambda: (self.state / 'hog_ready').exists(), 30))
            other = subprocess.Popen([sys.executable, str(prio), par, str(self.state), '1', '1', '0.5', 'lane'], env=lane,
                                     stdout=subprocess.PIPE, text=True)
            # 等车道等候者真登记进排队目录，再让总装来（不靠固定时间）
            self.assertTrue(self.wait_for(lambda: any((self.state / 'slots/queue').glob('*_%d_*' % other.pid)), 30))
            boss = subprocess.Popen([sys.executable, str(prio), par, str(self.state), '1', '1', '0', 'main'], env=main,
                                    stdout=subprocess.PIPE, text=True)
            # 总装等候者真登记了优先级，批测才放槽（不靠固定时间：机器忙时进程起得慢）
            self.assertTrue(self.wait_for(lambda: boss.poll() is not None or any((self.state / 'slots/priority').glob('*_%d_*' % boss.pid)), 60))  # 空档里直接拿到的不用登记
            t0 = __import__('time').time()
            (self.state / 'hog_stop').touch()
            got_main = float(boss.communicate(timeout=60)[0].split()[1])
            got_lane = float(other.communicate(timeout=60)[0].split()[1])
        finally:
            (self.state / 'hog_stop').touch()
            hog.wait(60)
        self.assertLess(got_main, got_lane, '总装请求应排在先来的车道等候者前面')  # 上限 1：同一时刻只有一个能拿，先后由槽决定，不是两个时间戳的竞速
        self.assertLess(got_main - t0, 10)  # 批测放槽后总装先拿到（上限只防永远等；先后次序由上一条断言保证）
        self.assertFalse(list((self.state / 'slots/priority').iterdir()))

    def test_lane_single_yields_to_live_priority_waiter_even_with_free_slots(self):
        # 不靠竞速：有活着的总装等候者时，车道单槽即使有空槽也让；等候者走了马上能占
        import threading, time as _t
        pdir = self.state / 'slots/priority'
        pdir.mkdir(parents=True)
        boss = pdir / ('%d_%d_1' % (_t.time_ns(), self.live_pid()))
        boss.touch()
        got, release = {}, threading.Event()
        t = self.hold(1, 2, release, got, 'lane')
        self.assertFalse(self.wait_for(lambda: 'lane' in got, 1))
        self.assertFalse(self.locked('0.lock') or self.locked('1.lock'))
        boss.unlink()
        self.assertTrue(self.wait_for(lambda: 'lane' in got, 30))
        release.set(); t.join(30)

    def test_lane_heavy_waits_for_priority_waiter_before_gathering(self):
        # 车道多槽进程攒槽时会挡住全部单槽（含总装），所以有总装在排就先不拿 heavy.lock
        import threading, time as _t
        pdir = self.state / 'slots/priority'
        pdir.mkdir(parents=True)
        boss = pdir / ('%d_%d_1' % (_t.time_ns(), self.live_pid()))  # 活着的进程登记的优先等候者
        boss.touch()
        got, release = {}, threading.Event()
        h = self.hold(2, 2, release, got, 'heavy')
        self.assertFalse(self.wait_for(lambda: 'heavy' in got, 1))
        self.assertFalse(self.locked('heavy.lock'))
        boss.unlink()
        self.assertTrue(self.wait_for(lambda: 'heavy' in got, 30))
        release.set(); h.join(30)

    def test_slot_priority_main_worktree_and_env(self):
        repo = self.state / 'repo'
        subprocess.run(['git', 'init', '-q', str(repo)], check=True)
        subprocess.run(['git', '-C', str(repo), '-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-q', '--allow-empty', '-m', 'x'], check=True)
        subprocess.run(['git', '-C', str(repo), 'worktree', 'add', '-q', str(self.state / 'wt')], check=True)
        with mock.patch.dict(os.environ, {'XIYOU_SLOT_PRIORITY': ''}):
            self.assertTrue(self.par.slot_priority(str(repo)))
            self.assertFalse(self.par.slot_priority(str(self.state / 'wt')))
        with mock.patch.dict(os.environ, {'XIYOU_SLOT_PRIORITY': '0'}):
            self.assertFalse(self.par.slot_priority(str(repo)))
        with mock.patch.dict(os.environ, {'XIYOU_SLOT_PRIORITY': '1'}):
            self.assertTrue(self.par.slot_priority(str(self.state / 'wt')))

    def test_stale_queue_ticket_is_ignored_and_removed(self):
        import time as _t
        q = self.state / 'slots/queue'
        q.mkdir(parents=True)
        dead = q / ('%d_%d_1' % (_t.time_ns() - 10**9, 999999))  # 不存在的 pid
        dead.touch()
        old = q / ('%d_%d_1' % (_t.time_ns() - 10**9, self.live_pid()))  # 活着的 pid，但很久没刷新
        old.touch(); os.utime(old, (_t.time() - 120, _t.time() - 120))
        t0 = _t.monotonic()
        with self.par.global_slot(self.state, 2):
            pass
        self.assertLess(_t.monotonic() - t0, 0.4)
        self.assertFalse(dead.exists() or old.exists())

    def test_weight_takes_several_slots_and_others_queue(self):
        import threading
        got, release_a, release_b = {}, threading.Event(), threading.Event()
        a = self.hold(2, 3, release_a, got, 'a')
        self.assertTrue(self.wait_for(lambda: 'a' in got))
        self.assertEqual(len(got['a']), 2)
        b = self.hold(1, 3, release_b, got, 'b')
        self.assertTrue(self.wait_for(lambda: 'b' in got))  # 第三槽还空着
        c = self.hold(2, 3, threading.Event(), got, 'c')
        self.assertFalse(self.wait_for(lambda: 'c' in got, 1))  # 只剩 0 槽，两槽的要等
        release_a.set(); a.join(5)
        self.assertTrue(self.wait_for(lambda: 'c' in got))
        self.assertEqual(len(set(got['c']) | {got['b']}), 3)
        release_b.set(); b.join(5)

    def locked(self, name):
        """另开一个文件描述去试锁：被别人占着返回 True（flock 按打开的文件描述算，同进程不同线程也互斥）。"""
        import fcntl
        with open(self.state / 'slots' / name, 'a') as f:
            try:
                fcntl.flock(f, fcntl.LOCK_SH | fcntl.LOCK_NB)
            except OSError:
                return True
            fcntl.flock(f, fcntl.LOCK_UN)
            return False

    def test_heavy_waiter_keeps_partial_slots_so_singles_cannot_starve_it(self):
        # 不靠时间：每一步都等到能观察到的锁状态再往下走（负载高时只是等得久，不会判错）
        import threading
        got, ra = {}, threading.Event()
        a = self.hold(1, 2, ra, got, 'a')
        self.assertTrue(self.wait_for(lambda: 'a' in got, 30))
        rh = threading.Event()
        h = self.hold(2, 2, rh, got, 'heavy')
        # 多槽进程攒到了另一槽、独占着 heavy.lock，两个槽都被占
        self.assertTrue(self.wait_for(lambda: self.locked('heavy.lock') and self.locked('0.lock') and self.locked('1.lock'), 30))
        self.assertNotIn('heavy', got)
        rs = threading.Event()
        s = self.hold(1, 2, rs, got, 'single')
        ra.set(); a.join(30)
        # a 放出的槽只能归多槽进程：单槽的在 heavy.lock 独占期间让路
        self.assertTrue(self.wait_for(lambda: 'heavy' in got, 30))
        self.assertEqual(sorted(got['heavy']), [0, 1])
        self.assertNotIn('single', got)  # 两槽都在多槽进程手里，单槽的不可能占到
        rh.set(); h.join(30)
        self.assertTrue(self.wait_for(lambda: 'single' in got, 30))
        rs.set(); s.join(30)

    def test_single_waits_while_heavy_is_gathering(self):
        # 有多槽进程在攒槽（heavy.lock 独占）时，即使有空槽单槽的也让路；独占一放就能占到
        import fcntl, threading
        (self.state / 'slots').mkdir(exist_ok=True)
        gate = open(self.state / 'slots/heavy.lock', 'a')
        fcntl.flock(gate, fcntl.LOCK_EX)
        got, release = {}, threading.Event()
        t = self.hold(1, 2, release, got, 'single')
        self.assertFalse(self.wait_for(lambda: 'single' in got, 1))
        self.assertFalse(self.locked('0.lock') or self.locked('1.lock'))
        fcntl.flock(gate, fcntl.LOCK_UN); gate.close()
        self.assertTrue(self.wait_for(lambda: 'single' in got, 30))
        release.set(); t.join(30)

    def test_weight_above_limit_is_capped_and_waiting_reports_progress(self):
        import threading
        got, release = {}, threading.Event()
        a = self.hold(9, 2, release, got, 'a')
        self.assertTrue(self.wait_for(lambda: 'a' in got))
        self.assertEqual(sorted(got['a']), [0, 1])
        beats = []
        def late():
            with self.par.global_slot(self.state, 2, 1, beats.append, 0.2):
                pass
        t = threading.Thread(target=late, daemon=True); t.start()
        self.assertTrue(self.wait_for(lambda: len(beats) >= 2))
        release.set(); a.join(5); t.join(5)
        self.assertFalse(t.is_alive())

    def test_sync_heavy_probe_weight_and_waiting_heartbeat(self):
        seen = []
        real = sync.runner().global_slot

        def spy(sdir, limit, weight=1, on_wait=None, interval=60.0, priority=False):
            seen.append(weight)
            if on_wait:
                on_wait(61.0)
            return real(self.state, limit, weight)
        out = io.StringIO()
        with mock.patch.object(sync.runner(), 'global_slot', spy), mock.patch.object(sync.subprocess, 'run') as run, \
                contextlib.redirect_stdout(out):
            run.return_value = subprocess.CompletedProcess([], 0, '', '')
            sync.run_node(['event_probe.cjs'], {})
            sync.run_node(['cat_probe.cjs'], {})
            with mock.patch.dict(os.environ, XIYOU_PROBE_WEIGHTS='{"cat_probe.cjs": 2}'):
                sync.run_node(['cat_probe.cjs'], {})
        self.assertEqual(seen, [3, 1, 2])
        self.assertIn('等槽：event_probe.cjs 已等 61 秒（占 3 槽', out.getvalue())

    def test_godot_import_in_sync_takes_a_slot(self):
        labels = []
        @contextlib.contextmanager
        def spy(label, weight=1):
            labels.append(label)
            yield
        with mock.patch.object(sync, 'heavy_slot', spy), mock.patch.object(sync.subprocess, 'run') as run, \
                mock.patch.object(sync, 'GODOT', Path(sys.executable)), mock.patch.object(sync, 'PROJECT', self.state):
            run.return_value = subprocess.CompletedProcess([], 0, '', '')
            sync.godot_import()
        self.assertEqual(labels, ['godot --import'])

    def test_slot_cli_runs_command_and_sends_heartbeat_to_notice_fd(self):
        import threading
        env = dict(os.environ, XIYOU_TEST_STATE_DIR=str(self.state), CHECK_GLOBAL_JOBS='1', XIYOU_SLOT_HEARTBEAT='0.2')
        cli = [sys.executable, str(HERE / '占槽.py')]
        self.assertEqual(subprocess.run(cli + ['--', 'sh', '-c', 'exit 7'], env=env).returncode, 7)
        self.assertEqual(subprocess.run(cli + ['--weight', '2'], env=env, capture_output=True).returncode, 64)
        got, release = {}, threading.Event()
        with mock.patch.dict(os.environ, env):
            a = self.hold(1, 1, release, got, 'a')
            self.assertTrue(self.wait_for(lambda: 'a' in got))
            p = subprocess.Popen(['zsh', '-c', 'out=$("$@" 3>&2 2>&1); print -r -- "OUT:$out"', '_', *cli,
                                  '--label', 'godot --import', '--notice-fd', '3', '--', 'echo', 'done'],
                                 env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
            # 等到真打出等槽心跳再放槽（原来固定等 0.8 秒，负载约 27 时子进程还没起来就放了，6 轮错 2 轮，哪吒_7 t4）
            lines, beat = [], threading.Event()
            def drain():
                for line in p.stderr:
                    lines.append(line)
                    if '等槽' in line:
                        beat.set()
            reader = threading.Thread(target=drain, daemon=True); reader.start()
            beat.wait(30)
            release.set(); a.join(5)
            out = p.stdout.read(); p.wait(10); reader.join(10)
        self.assertEqual(out.strip(), 'OUT:done')  # 心跳不混进捕获的命令输出
        self.assertIn('等槽：godot --import', ''.join(lines))

    def test_slot_cli_isolates_temp_home_by_default_and_supports_real_home(self):
        env = dict(os.environ, XIYOU_TEST_STATE_DIR=str(self.state), CHECK_GLOBAL_JOBS='1')
        env.pop('XIYOU_SLOT_REAL_HOME', None)
        real_home = env.get('HOME', '')
        cli = [sys.executable, str(HERE / '占槽.py')]
        # 1) 默认换临时 HOME 且退出后自动清理
        r_tmp = subprocess.run(cli + ['--', 'sh', '-c', 'printf "%s" "$HOME"'], env=env, capture_output=True, text=True)
        self.assertEqual(r_tmp.returncode, 0)
        self.assertNotEqual(r_tmp.stdout, real_home)
        self.assertIn('xiyou_slot_home_', r_tmp.stdout)
        self.assertFalse(Path(r_tmp.stdout).exists())
        # 2) --real-home 保留真实 HOME
        r_real = subprocess.run(cli + ['--real-home', '--', 'sh', '-c', 'printf "%s" "$HOME"'], env=env, capture_output=True, text=True)
        self.assertEqual(r_real.returncode, 0)
        self.assertEqual(r_real.stdout, real_home)
        # 3) 含 --import 参数默认保真 HOME（兼容 检查.sh / 新建工作树.sh）
        r_imp = subprocess.run(cli + ['--', 'sh', '-c', 'printf "%s" "$HOME"', '--import'], env=env, capture_output=True, text=True)
        self.assertEqual(r_imp.returncode, 0)
        self.assertEqual(r_imp.stdout, real_home)



class AcceptanceDraftTests(unittest.TestCase):
    """生成接受单.py：按同步报告 changeCandidates 生成草稿、追加不重复、理由来源与空理由提示。"""
    def setUp(self):
        self.tmpdir = tempfile.TemporaryDirectory()
        self.tmp = Path(self.tmpdir.name)
        self.gen = load('acceptance_draft', TOOLS / '生成接受单.py')
        row = {'collection': 'damage', 'key': '[["troop",854]]', 'fields': ['value'], 'oldDigest': 'a' * 16, 'newDigest': 'b' * 16}
        self.report = self.tmp / 'r/同步报告.json'
        self.report.parent.mkdir()
        self.report.write_text(json.dumps({'changeCandidates': [dict(row, file='slice_d1.json'), dict(row, file='slice_d2.json')]}))

    def tearDown(self):
        self.tmpdir.cleanup()

    def test_draft_matches_loader_once_reason_filled(self):
        out = self.tmp / 'accept.json'
        r = self.gen.build(self.report, out, '')
        self.assertEqual((r['added'], r['total'], r['needReason']), (2, 2, 2))
        with self.assertRaises(ValueError):
            additions.load_acceptances([out])  # 空理由的草稿不能直接用
        r = self.gen.build(self.report, self.tmp / 'ok.json', '探针修正后取满血目标')
        entries, _ = additions.load_acceptances([self.tmp / 'ok.json'])
        self.assertEqual([e['file'] for e in entries], ['slice_d1.json', 'slice_d2.json'])
        self.assertEqual(r['needReason'], 0)

    def test_grouped_draft_one_entry_per_file_and_collection(self):
        out = self.tmp / 'grouped.json'
        r = self.gen.build(self.report, out, '换源整组理由', grouped=True)
        self.assertEqual((r['added'], r['needReason']), (2, 0))
        entries, _ = additions.load_acceptances([out])
        self.assertEqual([(e['file'], e['key'], e['fields']) for e in entries],
                         [('slice_d1.json', '*', ['*']), ('slice_d2.json', '*', ['*'])])

    def test_append_skips_existing_and_only_filters(self):
        out = self.tmp / 'accept.json'
        self.gen.build(self.report, out, '第一轮理由', {'slice_d1.json'})
        r = self.gen.build(self.report, out, '第二轮理由')
        data = json.loads(out.read_text())
        self.assertEqual((r['added'], r['total']), (1, 2))
        self.assertEqual([e['reason'] for e in data['accept']], ['第一轮理由', '第二轮理由'])
        with self.assertRaises(ValueError):
            self.gen.build(self.report, self.tmp / 'x.json', 'r', {'events.json'})

    def test_reason_from_delivery_sheet_and_latest_report(self):
        sheet = self.tmp / 'sheet.md'
        sheet.write_text('# 交付\n- 状态：可合并\n\n## 变更记录草稿\n\n## 2026 【Claude】标题\n\n- 修正探针取样口径\n\n## 交接板\n- x\n')
        self.assertEqual(self.gen.reason_from_sheet(sheet), '修正探针取样口径')
        sheet.write_text('# 交付\n## 预期测量变化\n\n- 854/947/5557 由 0 变 468\n\n## 交接板\n')
        self.assertEqual(self.gen.reason_from_sheet(sheet), '854/947/5557 由 0 变 468')
        old = self.tmp / 'b/20261001_000000/同步报告.json'
        old.parent.mkdir(parents=True); old.write_text(json.dumps({'changeCandidates': [{'file': 'x'}]}))
        new = self.tmp / 'b/20261002_000000/同步报告.json'
        new.parent.mkdir(parents=True); new.write_text(json.dumps({'changeCandidates': []}))
        self.assertEqual(self.gen.latest_report(self.tmp / 'b'), old)  # 最新一份没有变化就往前找


def ledger():
    return '''## 进度账

| 部分 | 权重 | 完成度 | 计入 | 依据 |
| --- | --- | --- | --- | --- |
| 甲 | 60 | 20% | 12 | fixture |
| 乙 | 40 | 80% | 32 | fixture |
| **合计** | 100 | | **44.0** | fixture |
'''


class ProgressTests(unittest.TestCase):
    def test_round_once(self):
        text = '## 进度账\n| 部分 | 权重 | 完成度 | 计入 |\n| --- | --- | --- | --- |\n'
        values = [(5, 92), (8, 58), (6, 31), (6, 63), (4, 60), (18, 4), (13, 3), (37, 10), (3, 5)]
        for i, (weight, completion) in enumerate(values):
            text += f'| row{i} | {weight} | {completion}% | 0 |\n'
        text += '| **合计** | 100 | | **22.3** |\n'
        result = progress.calculate(text)
        self.assertEqual(str(result['raw']), '22.24')
        self.assertEqual(str(result['rounded']), '22.2')

    def test_out_of_denominator_row(self):
        # Kyo 2026-11-10：标「（出分母）」的行（实机验收）只占权重位，不进合计也不进分母
        text = ('## 进度账\n| 部分 | 权重 | 完成度 | 计入 |\n| --- | --- | --- | --- |\n'
                '| 甲 | 60 | 50% | 0 |\n| 乙 | 37 | 100% | 0 |\n| （出分母）丙 | 3 | 30% | 0.9 |\n| **合计** | 100 | | **0** |\n')
        result = progress.calculate(text)
        self.assertEqual(str(result['rounded']), '69.1')   # (30+37)/97
        self.assertIn('| （出分母）丙 | 3 | 30% | — |', result['text'])
        with self.assertRaises(ValueError):
            progress.calculate(text.replace('| 乙 | 37', '| 乙 | 36'))

    def test_invalid_weights_rejected(self):
        with self.assertRaises(ValueError):
            progress.calculate(ledger().replace('| 乙 | 40', '| 乙 | 39'))

    def test_invalid_completion_rejected(self):
        with self.assertRaises(ValueError):
            progress.calculate(ledger().replace('20%', '120%'))

    def test_write_and_check(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / progress.LEDGER).parent.mkdir()
            (root / progress.LEDGER).write_text(ledger())
            (root / progress.STATE).write_text(json.dumps({'progress': {'percent': 43, 'asOf': 'dev.001'}}))
            with contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(progress.main(['--root', folder, '--check']), 1)
                self.assertEqual(progress.main(['--root', folder, '--write', '--as-of', 'dev.002']), 0)
                self.assertEqual(progress.main(['--root', folder, '--check', '--as-of', 'dev.002']), 0)


class SyncRegistrationTests(unittest.TestCase):
    def simulate(self, accept=False, verify=True, changed_source=False, import_error=None, new_version=None, switch=None):
        with tempfile.TemporaryDirectory(prefix='xiyou_sync_fixture_') as tmp:
            root = Path(tmp); gen = root / 'generated'; app = root / 'app'
            app.mkdir(); (app / 'package.json').write_text(json.dumps({'releaseVersion': new_version or 'v0.28'}))
            for name in ['oracle', 'db', 'maps']:
                (gen / name).mkdir(parents=True, exist_ok=True)
            manifest = {'releaseVersion': 'v0.28', 'inputs': {'data/A.json': 'a'},
                        'runtimeInputs': {'js/a.js': 'x'}, 'toolVersion': 14}
            (gen / 'manifest.json').write_text(json.dumps(manifest)); (gen / 'slice.json').write_text('{}')
            (gen / 'oracle/events.json').write_text(json.dumps({'cases': [{'id': 'a', 'trace': []}]}))
            docs = root / '00_项目管理'; docs.mkdir()
            source = docs / '来源登记.json'; state = docs / '当前状态.json'
            source.write_text(json.dumps({'sources': [{'id': 'legacy_xiyou_mod_kyo'}]}))
            state.write_text(json.dumps({'remakeSource': {}}))
            before = source.read_bytes()

            def export(*args):
                new_manifest = copy.deepcopy(manifest)
                new_manifest['inputs']['data/B.json'] = 'b'
                if changed_source:
                    new_manifest['runtimeInputs']['js/a.js'] = 'changed'
                if new_version:
                    new_manifest['releaseVersion'] = new_version
                    new_manifest['inputs']['data/A.json'] = 'a2'
                (gen / 'manifest.json').write_text(json.dumps(new_manifest))
                (gen / 'oracle/events.json').write_text(json.dumps({'cases': [{'id': 'a', 'trace': []}, {'id': 'b', 'trace': []}]}))

            def external(args, **kwargs):
                if args[0] == 'git':
                    return subprocess.CompletedProcess(args, 0, '/fixture/.git\n/fixture/.git\n', '')
                return subprocess.CompletedProcess(args, 0 if verify else 1, '{"issues":[]}\n', '')

            argv = (['sync', '--app', str(app), '--generated', str(gen)] + (['--accept-additions'] if accept else [])
                    + (['--accept-source-switch', switch] if switch else []))
            with mock.patch.object(sync, 'ROOT', root), mock.patch.object(sync, 'PROBES', []), \
                 mock.patch.object(sync, 'run', export), mock.patch.object(sync.subprocess, 'run', external), \
                 mock.patch.object(sync, 'godot_import', side_effect=import_error), \
                 mock.patch.object(sys, 'argv', argv), mock.patch.dict(os.environ), contextlib.redirect_stdout(io.StringIO()):
                rc = sync.main()
            return rc, before != source.read_bytes(), json.loads(state.read_text())

    def test_flag_required_for_registration(self):
        self.assertEqual(self.simulate()[:2], (2, False))

    def test_accepts_and_updates_counts(self):
        rc, registered, state = self.simulate(accept=True)
        self.assertEqual((rc, registered), (0, True))
        self.assertEqual(state['remakeSource']['fingerprintedFiles'], 2)

    def test_failed_verification_never_registers(self):
        self.assertEqual(self.simulate(accept=True, verify=False)[:2], (2, False))

    def test_changed_runtime_never_auto_accepts(self):
        self.assertEqual(self.simulate(accept=True, changed_source=True)[:2], (2, False))

    def test_source_switch_needs_explicit_matching_version(self):
        """BM 11-06：换正式版本（旧输入也变了）只有 --accept-source-switch 给对版本号时才接受并登记。"""
        self.assertEqual(self.simulate(accept=True, new_version='v0.29')[:2], (2, False))
        self.assertEqual(self.simulate(accept=True, new_version='v0.29', switch='v0.30')[:2], (2, False))
        self.assertEqual(self.simulate(accept=True, new_version='v0.29', switch='v0.29')[:2], (0, True))
        # 版本没变时给了也不生效，照旧按同源规则（改了运行脚本仍拒收）
        self.assertEqual(self.simulate(accept=True, changed_source=True, switch='v0.28')[:2], (2, False))

    def test_import_failure_never_registers(self):
        self.assertEqual(self.simulate(accept=True, import_error=RuntimeError('fixture import error'))[:2], (2, False))

    def test_import_error_with_zero_exit_is_rejected(self):
        with mock.patch.object(sync.subprocess, 'run', return_value=subprocess.CompletedProcess([], 0, 'SCRIPT ERROR: bad script\n', '')):
            with self.assertRaises(RuntimeError):
                sync.godot_import(io.StringIO())

    def test_import_nonzero_exit_is_rejected(self):
        with mock.patch.object(sync.subprocess, 'run', return_value=subprocess.CompletedProcess([], 1, '', 'bad import')):
            with self.assertRaises(RuntimeError):
                sync.godot_import(io.StringIO())


class StatePrevFromLaneTests(unittest.TestCase):
    """tools-merge-probe（11-09 seg-a3）：车道产物整份克隆不成、改跑完整同步时，车道账上认得的事件状态结果并进上次结果。"""
    def setUp(self):
        sys.path.insert(0, str(TOOLS))
        import event_state_shards
        self.ess = event_state_shards
        self.tmp = tempfile.TemporaryDirectory(prefix='xiyou_state_prev_')
        base = Path(self.tmp.name).resolve()
        self.root, self.lane = base / 'main', base / 'lane'
        self.gen_rel = Path('03_再刷重制_Godot/01_Godot工程/modes/xiyou/generated')
        self.keys_rel = Path('03_再刷重制_Godot/03_转换工具/mv_oracle/.sandbox/event_state_keys.json')
        # 车道账按固定的 .sandbox 位置找，不跟着 STATE_KEYS 走（实测脚本把本树的账指到别处时车道账也跟着丢了）
        self.patches = [mock.patch.object(sync, 'ROOT', self.root), mock.patch.object(sync, 'SANDBOX', self.root / self.keys_rel.parent),
                        mock.patch.object(sync, 'STATE_KEYS', self.root / self.keys_rel)]
        for p in self.patches:
            p.start()

    def tearDown(self):
        for p in self.patches:
            p.stop()
        self.tmp.cleanup()

    def result(self, root, ids, setup=None, on_ledger=True):
        f = root / self.gen_rel / 'oracle/event_states.json'
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_text(json.dumps({'sourceIdentity': {'releaseVersion': 'v'}, 'setup': setup or {'party': 1},
                                 'cases': [{'id': i, 'from': root.name} for i in ids]}))
        doc = {'version': 2, 'coreFingerprint': root.name, 'keys': {i: root.name + i for i in ids},
               'maps': {i: [1] for i in ids}, 'fileSha': self.ess.file_sha(f)}
        k = root / 'k.json'
        k.write_text(json.dumps(doc))
        if on_ledger:
            self.assertTrue(self.ess.KeyHistory(root / self.keys_rel).add(k))
        return f, k

    def test_lane_result_first_main_fills_the_rest(self):
        self.result(self.lane, ['x', 'y'])
        main_file, main_keys = self.result(self.root, ['y', 'z'])
        lane = sync.lane_state_prev(self.lane, self.root / self.gen_rel)
        self.assertIsNotNone(lane)
        work = Path(self.tmp.name) / 'work'; work.mkdir()
        out, keys, n_lane, n_main = sync.combine_prev(work, lane, (main_file, main_keys))
        self.assertEqual((n_lane, n_main), (2, 1))
        data, doc = json.loads(out.read_text()), json.loads(keys.read_text())
        self.assertEqual([(c['id'], c['from']) for c in data['cases']], [('x', 'lane'), ('y', 'lane'), ('z', 'main')])
        self.assertEqual(doc['keys'], {'x': 'lanex', 'y': 'laney', 'z': 'mainz'})
        self.assertEqual(doc['fileSha'], self.ess.file_sha(out))   # 探针按 fileSha 认领拼好的那份
        # 开局设定不同的 main 结果不拼
        self.result(self.root, ['z'], setup={'party': 2})
        _, _, n_lane, n_main = sync.combine_prev(work, lane, (self.root / self.gen_rel / 'oracle/event_states.json', self.root / 'k.json'))
        self.assertEqual((n_lane, n_main), (2, 0))

    def conflict(self, lane_core, main_core, lane_keys, main_keys, lane_preset, main_preset, merged_preset):
        """两边都有用例 a、b：车道／main 各自的结果与摘要，再各写一份 event_presets.json（车道树、合并后）。"""
        def res(root, core, keys):
            f = root / self.gen_rel / 'oracle/event_states.json'
            f.parent.mkdir(parents=True, exist_ok=True)
            f.write_text(json.dumps({'setup': {'party': 1}, 'cases': [{'id': i, 'from': root.name} for i in ('a#t', 'b#t')]}))
            k = root / (root.name + '.keys.json')
            k.write_text(json.dumps({'version': 2, 'coreFingerprint': core, 'keys': keys, 'maps': {'a#t': [1], 'b#t': [1]},
                                     'fileSha': self.ess.file_sha(f)}))
            return f, k
        lane = res(self.lane, lane_core, lane_keys)
        self.assertTrue(self.ess.KeyHistory(self.lane / self.keys_rel).add(lane[1]))
        main = res(self.root, main_core, main_keys)
        files = {}
        for root, p in ((self.lane, lane_preset), (self.root, merged_preset)):
            pf = root / 'p.json'
            pf.write_text(json.dumps({'cases': [{'base': k, 'tag': 't', 'preset': p.get(k)} for k in ('a', 'b')]}))
            files[root] = pf
        work = Path(self.tmp.name) / 'work'; work.mkdir(exist_ok=True)
        got = sync.combine_prev(work, sync.lane_state_prev(self.lane, self.root / self.gen_rel), main, files[self.lane], files[self.root])
        return [(c['id'], c['from']) for c in json.loads(got[0].read_text())['cases']], got

    def test_conflict_same_key_takes_main_existing(self):
        # 审查 72 P3-1：摘要相同（结果等价）时用 main 已有的，不再一律取车道的
        order, _ = self.conflict('c', 'c', {'a#t': 'k', 'b#t': 'k'}, {'a#t': 'k', 'b#t': 'k'}, {}, {}, {})
        self.assertEqual(order, [('a#t', 'main'), ('b#t', 'main')])

    def test_conflict_different_core_keeps_lane(self):
        order, _ = self.conflict('lane', 'main', {'a#t': 'L', 'b#t': 'L'}, {'a#t': 'M', 'b#t': 'M'}, {}, {}, {})
        self.assertEqual(order, [('a#t', 'lane'), ('b#t', 'lane')])

    def test_conflict_same_core_main_changed_preset_takes_main(self):
        # 同公共指纹、摘要不同：合并后 a 的预设与车道树不同（合并前 main 又改了它）取 main；b 和车道树一致取车道
        order, got = self.conflict('c', 'c', {'a#t': 'L', 'b#t': 'L'}, {'a#t': 'M', 'b#t': 'M'},
                                   {'a': 'p1', 'b': 'p1'}, {'a': 'p2', 'b': 'p1'}, {'a': 'p2', 'b': 'p1'})
        self.assertEqual(order, [('a#t', 'main'), ('b#t', 'lane')])
        self.assertEqual(json.loads(got[1].read_text())['keys'], {'a#t': 'M', 'b#t': 'L'})
        self.assertEqual(self.ess.file_sha(got[0]), json.loads(got[1].read_text())['fileSha'])

    def test_conflict_same_core_without_preset_files_falls_back_to_lane(self):
        lane = self.result(self.lane, ['a'])
        main = self.result(self.root, ['a'])
        for p in (self.lane, self.root):   # 核心指纹相同、摘要不同、没给预设文件
            doc = json.loads((p / 'k.json').read_text()); doc['coreFingerprint'] = 'c'; (p / 'k.json').write_text(json.dumps(doc))
        work = Path(self.tmp.name) / 'work2'; work.mkdir()
        got = sync.combine_prev(work, (lane[0], json.loads((self.lane / 'k.json').read_text())), main)
        self.assertEqual([c['from'] for c in json.loads(got[0].read_text())['cases']], ['lane'])

    def test_lane_ledger_found_even_if_own_ledger_points_elsewhere(self):
        self.result(self.lane, ['x'])
        with mock.patch.object(sync, 'STATE_KEYS', Path(self.tmp.name) / 'elsewhere/keys.json'):
            self.assertIsNotNone(sync.lane_state_prev(self.lane, self.root / self.gen_rel))

    def test_lane_result_not_on_lane_ledger_is_not_used(self):
        self.result(self.lane, ['x'], on_ledger=False)
        self.assertIsNone(sync.lane_state_prev(self.lane, self.root / self.gen_rel))
        self.assertIsNone(sync.lane_state_prev(self.root, self.root / self.gen_rel))   # 车道就是本工作区：不用

    def test_run_state_sharded_passes_combined_prev_and_switch_turns_it_off(self):
        self.result(self.lane, ['x'])
        self.result(self.root, ['z'])
        seen = []

        def fake_run(env, oracle, work, out, keys, shards, launch, progress=None):
            seen.append((env.get('XIYOU_STATE_PREV'), env.get('XIYOU_STATE_PREV_KEYS')))
            return subprocess.CompletedProcess([], 0, '', '')
        env = {'XIYOU_GENERATED': str(self.root / self.gen_rel)}
        box = Path(self.tmp.name) / 'box'
        with mock.patch.object(self.ess, 'run_sharded', fake_run), mock.patch.object(sync, 'STATE_PREV_FROM', self.lane):
            p = sync.run_state_sharded(['event_state_probe.cjs'], env, box)
            self.assertIn('上次结果并入车道', p.stdout)
            self.assertTrue(seen[-1][0].endswith('prev-combined.json'))
            with mock.patch.dict(os.environ, {'XIYOU_STATE_PREV_FROM': '0'}):
                p = sync.run_state_sharded(['event_state_probe.cjs'], env, box)
            self.assertNotIn('车道', p.stdout)
            self.assertEqual(seen[-1][0], str(self.root / self.gen_rel / 'oracle/event_states.json'))

    def test_merge_passes_lane_tree_to_full_sync_after_exit_3(self):
        src = (HERE / '合并车道.py').read_text()
        self.assertIn("sync = sync + ['--state-prev-from', lane_from]", src)   # lane_from＝worktree 或交付单「车道路径」（tools-probe-deps）
        self.assertIsNotNone(sync.build_parser().parse_args(['--state-prev-from', '/x']).state_prev_from)


class SyncStampTests(unittest.TestCase):
    """提速提案 P3：同步写产物指纹；合并时按指纹直接用车道产物，不满足就退出码 3 且不动 main。"""
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix='xiyou_stamp_fixture_')
        self.root = Path(self.tmp.name).resolve() / 'main'
        self.lane = Path(self.tmp.name).resolve() / 'lane'
        rel = Path('03_再刷重制_Godot/01_Godot工程/modes/xiyou/generated')
        self.gen, self.lane_gen = self.root / rel, self.lane / rel
        for gen, extra in [(self.gen, []), (self.lane_gen, [{'id': 'b', 'trace': []}])]:
            (gen / 'oracle').mkdir(parents=True); (gen / 'db').mkdir(); (gen / 'maps').mkdir()
            (gen / 'manifest.json').write_text(json.dumps({'releaseVersion': 'v0.28', 'inputs': {'a': '1'}, 'runtimeInputs': {'r': '1'}}))
            (gen / 'slice.json').write_text('{}')
            (gen / 'oracle/events.json').write_text(json.dumps({'cases': [{'id': 'a', 'trace': []}] + extra}))
        docs = self.root / '00_项目管理'; docs.mkdir()
        (docs / '来源登记.json').write_text(json.dumps({'sources': [{'id': 'legacy_xiyou_mod_kyo'}]}))
        (docs / '当前状态.json').write_text(json.dumps({'remakeSource': {}}))
        self.app = Path(self.tmp.name) / 'app'; self.app.mkdir()
        (self.app / 'package.json').write_text('{"releaseVersion":"v0.28"}')

    def tearDown(self):
        self.tmp.cleanup()

    def sync_main(self, *extra, tools=lambda root=None: 'same'):
        def external(args, **kwargs):
            if args[0] == 'git':
                return subprocess.CompletedProcess(args, 0, '', '')
            if args[0] == 'cp':
                return subprocess.CompletedProcess(args, 1, '', '')
            return subprocess.CompletedProcess(args, 0, '{"issues":[]}\n', '')
        argv = ['sync', '--app', str(self.app), '--generated', str(self.gen), '--accept-additions', '--no-import', *extra]
        with mock.patch.object(sync, 'ROOT', self.root), mock.patch.object(sync, 'run', lambda *a: None), \
             mock.patch.object(sync, 'PROBES', []), mock.patch.object(sync, 'tools_digest', tools), mock.patch.object(sync.subprocess, 'run', external), \
             mock.patch.object(sys, 'argv', argv), mock.patch.dict(os.environ), contextlib.redirect_stdout(io.StringIO()):
            return sync.main()

    def lane_stamp(self, tools='same', pending=False):
        stamp = {'toolsDigest': tools, 'outputsDigest': sync.outputs_digest(self.lane_gen)}
        if pending:
            stamp['pendingAcceptance'] = True
        (self.lane_gen / sync.STAMP).write_text(json.dumps(stamp))

    def last_report(self):
        backups = sorted((self.root / '03_再刷重制_Godot/04_验证/本地结果/自动同步').iterdir())
        return json.loads((backups[-1] / '同步报告.json').read_text())

    def test_pending_lane_stamp_is_reused_but_main_still_needs_acceptance(self):
        """车道同步只差测量接受（待接受指纹）：main 复用车道产物，但照样按自己的基线比较，没接受单退出 2，带接受单才 0（11-07 换源合并）。"""
        (self.lane_gen / 'oracle/events.json').write_text(json.dumps({'cases': [{'id': 'a', 'trace': ['改了']}]}))
        self.lane_stamp(pending=True)
        self.assertEqual(self.sync_main('--from-worktree', str(self.lane)), 2)
        report = self.last_report()
        self.assertTrue(report.get('fromWorktreePending'), report)
        self.assertNotIn('probes', report)                      # 没重跑转换与探针
        self.assertIn('events.json', report['measurementChanges'])
        self.assertFalse((self.gen / sync.STAMP).exists())        # main 没接受，不留指纹
        state = json.loads((self.root / '00_项目管理/当前状态.json').read_text())
        self.assertNotIn('fingerprint', state['remakeSource'])   # 也没登记
        rows = [dict({k: v for k, v in c.items() if k != 'switchOnly'}, reason='有意修正探针口径') for c in report['changeCandidates']]
        self.assertTrue(rows)
        spec = Path(self.tmp.name) / 'accept.json'
        spec.write_text(json.dumps({'schema': 1, 'accept': rows}, ensure_ascii=False))
        self.assertEqual(self.sync_main('--from-worktree', str(self.lane), '--accept-changes', str(spec)), 0)
        self.assertTrue(self.last_report().get('fromWorktreePending'))
        self.assertEqual(sync.outputs_digest(self.gen), sync.outputs_digest(self.lane_gen))

    def test_pending_lane_stamp_keeps_tool_and_output_checks_and_switch(self):
        before = sync.outputs_digest(self.gen)
        self.lane_stamp(tools='other', pending=True)
        self.assertEqual(self.sync_main('--from-worktree', str(self.lane)), 3)        # 转换工具不同
        self.lane_stamp(pending=True)
        (self.lane_gen / 'slice.json').write_text('{"x":1}')
        self.assertEqual(self.sync_main('--from-worktree', str(self.lane)), 3)        # 同步后产物被改
        self.lane_stamp(pending=True)
        with mock.patch.dict(os.environ, {'XIYOU_REUSE_PENDING_STAMP': '0'}):
            self.assertEqual(self.sync_main('--from-worktree', str(self.lane)), 3)    # 回退开关：不认待接受指纹
        self.assertEqual(sync.outputs_digest(self.gen), before)

    def test_comparison_rules_do_not_change_tools_digest(self):
        """oracle_additions.py 只管接不接受测量变化：改它不让车道同步指纹失效；改转换器照旧失效。"""
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            tools = root / sync.TOOLS_REL
            tools.mkdir(parents=True)
            for name in ['oracle_additions.py', 'xiyou_export.py']:
                (tools / name).write_text('# v1\n')
            subprocess.run(['git', 'init', '-q', str(root)], check=True)
            subprocess.run(['git', '-C', str(root), '-c', 'user.name=f', '-c', 'user.email=f@example.invalid', 'commit', '-q', '--allow-empty', '-m', 'base'], check=True)
            subprocess.run(['git', '-C', str(root), 'add', '.'], check=True)
            before = sync.tools_digest(root)
            (tools / 'oracle_additions.py').write_text('# v2 比较规则改了\n')
            self.assertEqual(sync.tools_digest(root), before)
            (tools / 'xiyou_export.py').write_text('# v2\n')
            self.assertNotEqual(sync.tools_digest(root), before)

    def test_full_sync_writes_stamp(self):
        self.assertEqual(self.sync_main(), 0)
        stamp = json.loads((self.gen / sync.STAMP).read_text())
        self.assertEqual(stamp['outputsDigest'], sync.outputs_digest(self.gen))

    def test_missing_or_mismatched_stamp_leaves_main_untouched(self):
        before = (self.gen / 'oracle/events.json').read_bytes()
        self.assertEqual(self.sync_main('--from-worktree', str(self.lane)), 3)        # 没有指纹
        self.lane_stamp(tools='other')
        self.assertEqual(self.sync_main('--from-worktree', str(self.lane)), 3)        # 转换工具不同
        self.lane_stamp()
        (self.lane_gen / 'slice.json').write_text('{"x":1}')
        self.assertEqual(self.sync_main('--from-worktree', str(self.lane)), 3)        # 同步后产物被改
        self.assertEqual((self.gen / 'oracle/events.json').read_bytes(), before)

    def test_matching_stamp_clones_and_registers(self):
        self.lane_stamp()
        self.assertEqual(self.sync_main('--from-worktree', str(self.lane)), 0)
        self.assertEqual(sync.outputs_digest(self.gen), sync.outputs_digest(self.lane_gen))
        state = json.loads((self.root / '00_项目管理/当前状态.json').read_text())
        self.assertIn('fingerprint', state['remakeSource'])

    def test_self_clone_leaves_all_outputs_untouched(self):
        before = sync.outputs_digest(self.gen)
        self.assertEqual(self.sync_main('--from-worktree', str(self.root)), 3)
        self.assertEqual(sync.outputs_digest(self.gen), before)

    def test_malformed_stamp_falls_back_without_writes(self):
        for text in ['{bad json', 'null', '[]']:
            (self.lane_gen / sync.STAMP).write_text(text)
            before = sync.outputs_digest(self.gen)
            self.assertEqual(self.sync_main('--from-worktree', str(self.lane)), 3)
            self.assertEqual(sync.outputs_digest(self.gen), before)


class MergeTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix='xiyou_merge_fixture_')
        self.root = Path(self.tmp.name) / 'main'
        self.root.mkdir()
        self.old_env = {k: os.environ.get(k) for k in ['GIT_AUTHOR_NAME', 'GIT_AUTHOR_EMAIL', 'GIT_COMMITTER_NAME', 'GIT_COMMITTER_EMAIL',
                                                       'XIYOU_LEGACY_SYNC', 'XIYOU_MERGE_SYNC', 'XIYOU_MERGE_ORACLE']}
        for kind in ['AUTHOR', 'COMMITTER']:
            os.environ['GIT_' + kind + '_NAME'] = 'fixture'
            os.environ['GIT_' + kind + '_EMAIL'] = 'fixture@example.invalid'
        # 天启篇默认合并不自动同步（停下等总装定）；既有同步用例测的是同步那条路径，这里统一点名照旧同步，默认停下另有用例
        os.environ.pop('XIYOU_LEGACY_SYNC', None); os.environ.pop('XIYOU_MERGE_ORACLE', None)
        os.environ['XIYOU_MERGE_SYNC'] = '1'
        self.g('init', '-b', 'main')
        env = self.root / merge.ENV
        env.mkdir(parents=True)
        for name in ['开发编号.py', '进度账.py', '清理工作树.sh']:
            shutil.copy2(HERE / name, env / name)
        checker = env / '检查.sh'
        checker.write_text('#!/bin/zsh\nexit 0\n'); checker.chmod(0o755)
        self.put('00_项目管理/重制步骤清单.md', ledger())
        self.put('00_项目管理/当前状态.json', json.dumps({'godot': {'developmentVersion': 'dev.001'}, 'progress': {'percent': 44, 'asOf': 'dev.001'}}))
        self.put('00_项目管理/来源登记.json', json.dumps({'sources': [{'id': 'new_godot_remake', 'developmentVersion': 'dev.001'}]}))
        self.put(str(merge.SUB / '开发编号.json'), json.dumps({'current': 'dev.001', 'next': 'dev.002', 'sequence': 1, 'nextSequence': 2}))
        self.put(str(merge.PROJECT / 'project.godot'), 'config/version="dev.001"\n')
        self.put(str(merge.PROJECT / 'content/build_info.json'), json.dumps({'developmentVersion': 'dev.001'}))
        self.put(str(merge.BOARD), '# board\n## 正在进行\n| claude/task |\n## 待交叉核查\n\n## end\n')
        self.put(str(merge.LOG), '# log\n')
        self.g('add', '.'); self.g('commit', '-m', 'base')
        self.wt = Path(self.tmp.name) / 'lane'
        self.g('worktree', 'add', '-b', 'claude/task', str(self.wt))
        self.receipt = Path('00_项目管理/交付/claude_task.md')
        (self.wt / self.receipt).parent.mkdir(parents=True)
        (self.wt / self.receipt).write_text('# delivery\n- 状态：可合并\n\n## 变更记录草稿\n\n## 日期 【Claude】功能（' + merge.VERSION_MARKER + '）\n\n- fixture change\n\n## 交接板\n- fixture\n')
        code = self.wt / merge.PROJECT / 'modes/测试.gd'
        code.parent.mkdir(parents=True); code.write_text('# fixture\n')
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'feature', cwd=self.wt)

    def tearDown(self):
        for key, value in self.old_env.items():
            if value is None: os.environ.pop(key, None)
            else: os.environ[key] = value
        self.tmp.cleanup()

    def put(self, path, text):
        p = self.root / path; p.parent.mkdir(parents=True, exist_ok=True); p.write_text(text)

    def g(self, *args, cwd=None):
        return subprocess.run(['git', '-C', str(cwd or self.root), *args], capture_output=True, text=True, check=True).stdout.strip()

    def call(self, *args):
        result = subprocess.run([sys.executable, str(HERE / '合并车道.py'), 'task', '--root', str(self.root), *args],
                                capture_output=True, text=True)
        self.last_output = result.stdout + result.stderr
        return result.returncode

    def register(self):
        # 本批另一条还没合的车道（batch_fixture 的 lane2）仍留在「正在进行」：清理时据此认出它是登记过的车道工作树
        self.put(str(merge.BOARD), '# board\n## 正在进行\n%s\n## 待交叉核查\n| claude/task | Codex |\n## end\n' % getattr(self, 'keep_rows', ''))

    def realistic_checker(self):
        # 模拟检查.sh 的真实入口：从 Git 索引取文件清单，再看工作区内容。
        # 原来的 exit 0 替身看不到“文件删了但索引仍跟踪”的交付单。
        checker = self.root / merge.ENV / '检查.sh'
        checker.write_text('#!' + sys.executable + '''
import subprocess
from pathlib import Path
files = subprocess.check_output(['git', 'ls-files', '-z']).decode().split('\\0')
marker = 'dev.' + '待定'
for name in filter(None, files):
    path = Path(name)
    if name.startswith('00_项目管理/交付/') and path.name != 'README.md':
        raise SystemExit('交付单未并入：' + name)
    if path.suffix == '.md' and path.is_file() and marker in path.read_text():
        raise SystemExit('编号占位未替换：' + name)
''')
        self.g('add', str(merge.ENV / '检查.sh')); self.g('commit', '-m', 'realistic checker')
        self.g('merge', 'main', cwd=self.wt)

    def lane_document(self):
        rel = merge.SUB / '00_设计/界面风格.md'
        p = self.wt / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text('# 界面风格\n' + merge.VERSION_MARKER + '：已完成；参见 ' + merge.VERSION_MARKER + '。\n')
        self.g('add', str(rel), cwd=self.wt); self.g('commit', '-m', 'lane document', cwd=self.wt)
        return rel

    def test_plan_hints_missing_gd_uid(self):
        # 夹具的 modes/测试.gd 没带 .uid：plan() 只提示不拦（收尾 lane_uids 还会带入），补上 .uid 后不再提示
        self.assertEqual(self.call('--dry-run'), 0, self.last_output)
        self.assertIn('没提交同名 .gd.uid', self.last_output)
        self.assertIn('modes/测试.gd', self.last_output)
        (self.wt / merge.PROJECT / 'modes/测试.gd.uid').write_text('uid://fixture\n')
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'uid', cwd=self.wt)
        self.assertEqual(self.call('--dry-run'), 0, self.last_output)
        self.assertNotIn('.gd.uid', self.last_output)

    def test_real_checker_sees_receipt_deletion(self):
        self.realistic_checker()
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)
        self.assertFalse(self.wt.exists())

    def test_version_replacement_in_lane_document(self):
        self.realistic_checker()
        rel = self.lane_document()
        self.assertEqual(self.call(), 0, self.last_output)
        text = (self.root / rel).read_text()
        self.assertNotIn(merge.VERSION_MARKER, text)
        self.assertEqual(text.count('dev.002'), 2)
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)
        self.assertFalse(merge.dirty(self.root))

    def test_review_trailer_is_pending_review_and_none_for_review_thread(self):
        """Kyo 10-30 停用 Codex 核查：Claude 执行默认写 `核查: 待审查`；审查线程自己的分支（claude/review-*，或交付单执行者
        是「Claude（审查）」）写 `核查: 无`，不进待核查清单。"""
        self.assertEqual(self.call(), 0, self.last_output)
        self.assertIn('核查: 待审查', self.g('log', '-1', '--format=%B', 'HEAD'))
        self.assertNotIn('待Codex', self.g('log', '-1', '--format=%B', 'HEAD'))
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)
        self.assertIn('核查: 待审查', self.g('log', '-1', '--format=%B', 'HEAD'))

    def presets_fixture(self, main_rows, lane_rows, baseline=None):
        """main 与车道各一份 event_presets.json（车道先 merge main 再改成 lane_rows）；baseline：main 已发布的 event_states 用例号。"""
        doc = lambda rows: json.dumps({'cases': [{'base': r.split('#')[0], 'tag': r.split('#')[1], 'preset': {}} for r in rows]})
        self.put(str(merge.PRESETS), doc(main_rows))
        self.g('add', '.'); self.g('commit', '-m', 'main presets')
        self.g('merge', 'main', cwd=self.wt)
        (self.wt / merge.PRESETS).write_text(doc(lane_rows))
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'lane presets', cwd=self.wt)
        if baseline is not None:
            p = self.root / merge.STATE_BASELINE
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_text(json.dumps({'cases': [{'id': i} for i in baseline]}))
            (self.root / '.git/info/exclude').write_text(str(merge.PROJECT / 'modes') + '/\n')

    def test_lane_deleting_baseline_presets_stops_before_merge(self):
        """tools-merge-probe（11-09 seg-a3）：车道删了 main 基线里的参照用例，准备阶段就停，不合并、不同步。"""
        self.presets_fixture(['a#1', 'a#2', 'b#1'], ['a#1', 'b#1', 'c#1'])
        head = self.g('rev-parse', 'HEAD')
        self.assertNotEqual(self.call(), 0, self.last_output)
        self.assertIn('车道删了 main 基线里的 1 个事件状态参照用例（a#2）', self.last_output)
        self.assertEqual(self.g('rev-parse', 'HEAD'), head)
        self.assertFalse(merge.dirty(self.root))

    def test_lane_presets_only_additions_or_gone_from_baseline_pass(self):
        """车道只加预设行：照常合并。"""
        self.presets_fixture(['a#1', 'a#2'], ['a#1', 'a#2', 'c#1'])
        fork = self.g('merge-base', 'main', 'claude/task')
        self.assertEqual(merge.deleted_reference_presets(self.root, fork, self.g('rev-parse', 'HEAD'), 'claude/task'), [])
        self.assertEqual(self.call(), 0, self.last_output)

    def test_deleted_presets_three_way_and_baseline_filter(self):
        """只认分叉点与 main 都有、车道没了的行；main 已发布结果在时只留基线里真有的；回退开关与换源合并不查。"""
        self.presets_fixture(['a#1', 'a#2', 'a#3'], ['a#1'], baseline=['a#1', 'a#3'])
        base, fork = self.g('rev-parse', 'HEAD'), self.g('merge-base', 'main', 'claude/task')
        self.assertEqual(merge.deleted_reference_presets(self.root, fork, base, 'claude/task'), ['a#3'])
        # main 后来自己删掉的行不算车道删的
        self.put(str(merge.PRESETS), json.dumps({'cases': [{'base': 'a', 'tag': '1', 'preset': {}}, {'base': 'a', 'tag': '2', 'preset': {}}]}))
        self.g('add', str(merge.PRESETS)); self.g('commit', '-m', 'main drops a#3')
        self.assertEqual(merge.deleted_reference_presets(self.root, fork, self.g('rev-parse', 'HEAD'), 'claude/task'), [])
        os.environ['XIYOU_LANE_DELETE_CHECK'] = '0'
        try:
            self.assertEqual(merge.deleted_reference_presets(self.root, fork, base, 'claude/task'), [])
        finally:
            del os.environ['XIYOU_LANE_DELETE_CHECK']
        os.environ['XIYOU_ACCEPT_SOURCE_SWITCH'] = 'v9'
        try:
            self.assertEqual(merge.deleted_reference_presets(self.root, fork, base, 'claude/task'), [])
        finally:
            del os.environ['XIYOU_ACCEPT_SOURCE_SWITCH']

    def test_review_status_ignores_body_mention_of_reviewer(self):
        """唐僧 10-30：交付单正文里引用「执行者：Claude（审查）」不能让本条变成 核查: 无，只认头部执行者行。"""
        sheet = self.wt / self.receipt
        sheet.write_text(sheet.read_text().replace('# delivery\n', '# delivery\n- 执行者：Claude（哪吒）\n') + '\n- 正文引用：执行者：Claude（审查）\n')
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'body mention', cwd=self.wt)
        state = {'branch': 'claude/task', 'target': 'claude/task', 'delivery': str(self.receipt)}
        self.assertEqual(merge.review_status(self.root, state), '待审查')

    def test_optimization_placeholder_only_in_lane_added_lines_and_never_in_registers(self):
        """唐僧 10-30（白龙期一）：车道分支带着交接板里的占位字样，被整片换成 O-122。换号只认交付单与车道自己新增的行；
        交接板、归档、变更记录永远不扫；车道改过的文档里原有的占位行（main 上的说明）不动。"""
        tok = 'O-' + '待定'
        self.realistic_checker()
        doc = merge.SUB / '00_设计/界面风格.md'
        self.put(str(doc), '# 风格\n说明里提到 %s 这个写法\n' % tok)
        self.put(str(merge.BOARD), '# board\n## 正在进行\n| claude/task | 预分配 %s |\n## 待交叉核查\n\n## end\n' % tok)
        self.g('add', '.'); self.g('commit', '-m', 'main has placeholder words')
        self.g('merge', 'main', cwd=self.wt)
        (self.wt / doc).write_text('# 风格\n说明里提到 %s 这个写法\n车道新增 %s\n' % (tok, tok))
        board = self.wt / merge.BOARD
        board.write_text(board.read_text() + '车道也动了交接板 %s\n' % tok)
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'lane edits', cwd=self.wt)
        self.assertEqual(self.call(), 0, self.last_output)
        # 没有草稿表行的占位不发号（审查第 23 期 P3-1，tools42）：车道新增行也原样留着，只提示
        self.assertEqual((self.root / doc).read_text(), '# 风格\n说明里提到 %s 这个写法\n车道新增 %s\n' % (tok, tok))
        self.assertIn('未换号的优化占位', self.last_output)
        self.assertEqual((self.root / merge.BOARD).read_text().count(tok), 2)       # 交接板两处都原样
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)

    def registry(self, rows):
        head = '# 优化登记\n\n## 登记表\n\n| 编号 | 项目 | 原版问题 | 重制做法 | 理由 | 回退 | 提出 | 状态 |\n| --- | --- | --- | --- | --- | --- | --- | --- |\n'
        self.put(str(merge.OPT_REGISTRY), head + rows + '\n')
        self.g('add', '.'); self.g('commit', '-m', 'registry')
        self.g('merge', 'main', cwd=self.wt)

    def sheet_with(self, extra):
        sheet = self.wt / self.receipt
        sheet.write_text(sheet.read_text() + extra)
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'sheet', cwd=self.wt)

    def test_optimization_draft_rows_are_appended_to_registry_with_new_numbers(self):
        """唐僧总装 五 10-31：本批 O-122／O-123 的草稿表行都是总装手补的。准备阶段把草稿表行（换好号）追加到登记末行之后。"""
        tok = 'O-' + '待定'
        self.realistic_checker()
        self.registry('| O-001 | 旧项 | a | b | c | d | e | f |\n| O-118 | 最后一项 | a | b | c | d | e | f |')
        row = lambda n, name: '| %s | %s | 问题 | 做法 | 理由 | 回退 | 车道 | 待用户决定 |' % (n, name)
        self.sheet_with('\n## 优化登记草稿\n\n| 编号 | 项目 | 原版问题 | 重制做法 | 理由 | 回退 | 提出 | 状态 |\n| --- | --- | --- | --- | --- | --- | --- | --- |\n'
                        + row(tok + '-1', '甲项') + '\n' + row(tok + '-2', '乙项') + '\n\n说明里提到 %s-1\n' % tok)
        self.assertEqual(self.call(), 0, self.last_output)
        reg = (self.root / merge.OPT_REGISTRY).read_text().split('\n')
        i = next(k for k, x in enumerate(reg) if x.startswith('| O-118'))
        self.assertEqual(reg[i + 1], row('O-119', '甲项'))
        self.assertEqual(reg[i + 2], row('O-120', '乙项'))
        self.assertNotIn(tok, '\n'.join(reg))
        self.assertIn('请在交接板「需要用户决定」加一行：- O-119 甲项', self.last_output)
        self.assertIn('O-120 乙项', self.last_output)
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)      # 登记文件的改动随收尾一并提交，不算预期外改动
        self.assertFalse(merge.dirty(self.root))

    HEAD8 = '\n## 优化登记草稿\n\n| 编号 | 位置 | 原版行为 | 优化 | 理由 | 恢复方法 | 执行者 | 状态 |\n| --- | --- | --- | --- | --- | --- | --- | --- |\n'

    def two_item_lane(self, comment):
        """一张交付单两条同写 O-待定 的草稿（stateCopy、千军入袖）；代码里各有一处注释占位。"""
        tok = 'O-' + '待定'
        self.realistic_checker()
        self.registry('| O-118 | 最后一项 | a | b | c | d | e | f |')
        row = lambda name, sw: '| %s | %s | 问题 | 做法 | 理由 | `%s = false` | cc | 待用户决定 |' % (tok, name, sw)
        self.sheet_with(self.HEAD8 + row('状态复制（XFoo）', 'XFoo.STATE_COPY') + '\n' + row('千军入袖', 'XBar.QIANJUN_SLEEVE') + '\n')
        gd = merge.PROJECT / 'modes/注释.gd'
        (self.wt / gd).parent.mkdir(parents=True, exist_ok=True)
        (self.wt / gd).write_text(comment.replace('TOK', tok))
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'code placeholders', cwd=self.wt)
        return tok, gd

    def test_same_placeholder_for_two_drafts_gets_two_numbers(self):
        """审查第 18 期 P2：yunshang8 一张交付单两条 O-待定，整文件替换成同一个 O-135。按草稿行逐条对号，代码注释靠开关名认条。"""
        tok, gd = self.two_item_lane('# TOK：STATE_COPY 回退开关\n# TOK QIANJUN_SLEEVE 的说明\n')
        self.assertEqual(self.call(), 0, self.last_output)
        reg = (self.root / merge.OPT_REGISTRY).read_text().split('\n')
        i = next(k for k, x in enumerate(reg) if x.startswith('| O-118'))
        self.assertIn('状态复制', reg[i + 1]); self.assertTrue(reg[i + 1].startswith('| O-119 |'), reg[i + 1])
        self.assertIn('千军入袖', reg[i + 2]); self.assertTrue(reg[i + 2].startswith('| O-120 |'), reg[i + 2])
        code = (self.root / gd).read_text()
        self.assertEqual(code, '# O-119：STATE_COPY 回退开关\n# O-120 QIANJUN_SLEEVE 的说明\n')
        self.assertNotIn(tok, code + '\n'.join(reg))

    def named_lane(self, cells, comment=''):
        self.realistic_checker()
        self.registry('| O-118 | 最后一项 | a | b | c | d | e | f |')
        row = lambda cell, n: '| %s | 项%d | 问题 | 做法 | 理由 | `X%d.FIX = false` | cc | 待用户确认 |' % (cell, n, n)
        self.sheet_with(self.HEAD8 + '\n'.join(row(c, i) for i, c in enumerate(cells)) + '\n')
        if comment:
            gd = merge.PROJECT / 'modes/具名.gd'
            (self.wt / gd).parent.mkdir(parents=True, exist_ok=True)
            (self.wt / gd).write_text(comment)
        self.g('add', '.', cwd=self.wt); self.g('commit', '--allow-empty', '-m', 'named drafts', cwd=self.wt)

    def test_named_draft_rows_each_get_a_number(self):
        """审查 74 P2-2（tools-optnum）：草稿表首格写「O-待定·名字」「O-待定（名字）」的行原来不发号、不进优化登记。
        三种写法各发一号，名字互为前缀（A、AB）不串，代码注释里的同名占位一起换。"""
        tok = 'O-' + '待定'
        cells = ['%s·参照宿主 中文路径' % tok, '%s（括号名）' % tok, '%s·A' % tok, '%s·AB' % tok, tok]
        self.named_lane(cells, '## %s·AB：开关\nstatic var FIX := true\n## %s·A 说明\n' % (tok, tok))
        self.assertEqual(self.call(), 0, self.last_output)
        reg = (self.root / merge.OPT_REGISTRY).read_text().split('\n')
        i = next(k for k, x in enumerate(reg) if x.startswith('| O-118'))
        for n, name in enumerate(['项0', '项1', '项2', '项3', '项4']):
            self.assertTrue(reg[i + 1 + n].startswith('| O-%d | %s |' % (119 + n, name)), reg[i + 1 + n])
        self.assertNotIn(tok, '\n'.join(reg))
        self.assertEqual((self.root / merge.PROJECT / 'modes/具名.gd').read_text(),
                         '## O-122：开关\nstatic var FIX := true\n## O-121 说明\n')

    def test_unrecognized_draft_first_cell_stops(self):
        tok = 'O-' + '待定'
        self.named_lane(['%s 名字' % tok])
        self.assertNotEqual(self.call(), 0)
        self.assertIn('认不出的首格写法', self.last_output)

    def test_named_draft_rows_switch_off_keeps_old_behaviour(self):
        tok = 'O-' + '待定'
        self.assertEqual(merge.draft_cell('| %s·名 | a |' % tok), '%s·名' % tok)
        with mock.patch.dict(os.environ, {'XIYOU_OPT_NAMED_ROWS': '0'}):
            self.assertIsNone(merge.draft_cell('| %s·名 | a |' % tok))
            self.assertEqual(merge.draft_cell('| %s-1 | a |' % tok), '%s-1' % tok)
        self.assertEqual(merge.tok_pattern('%s·A' % tok) and merge.substitute_opt('%s·AB %s·A' % (tok, tok), {'optNumbers': {'%s·A' % tok: 'O-1', '%s·AB' % tok: 'O-2'}}), 'O-2 O-1')

    def test_extra_sheet_rows_outside_draft_heading_get_own_numbers_and_registered(self):
        """唐僧总装 十一 11-01：raven-ui1 带来的接续交付单 guyu4 把优化表写在「## 发现的原版问题」下（没有「## 优化登记草稿」标题），
        工具读不到表行：两条 O-待定 都换成 O-140、优化登记没登。首格是占位的 8 列表行不在该标题下也认；代码注释的开关名在下一行也认得出。"""
        tok = 'O-' + '待定'
        self.realistic_checker()
        self.registry('| O-118 | 最后一项 | a | b | c | d | e | f |')
        row = lambda name, sw: '| %s | %s | 问题 | 做法 | 理由 | `%s = false` | cc | 待用户确认 |' % (tok, name, sw)
        other = self.wt / '00_项目管理/交付/cc_other.md'
        other.write_text('# 接续\n- 状态：可合并\n\n## 变更记录草稿\n\n## 日期 【cc】接续（' + merge.VERSION_MARKER + '）\n\n- 接续改动\n\n'
                         '## 发现的原版问题\n\n- **%s（窗高）**：说明\n\n优化登记表行（请总装编号）：\n\n' % tok
                         + self.HEAD8.split('\n', 3)[3] + row('XWin（选择窗）', 'XWin.FIT_ROWS') + '\n' + row('XScene._help（说明卡）', 'XScene.HELP_NEAR') + '\n')
        gd = merge.PROJECT / 'modes/注释.gd'
        (self.wt / gd).parent.mkdir(parents=True, exist_ok=True)
        (self.wt / gd).write_text('## 优化 %s：窗高按行数\nstatic var FIT_ROWS := true\n\n## 优化 %s：卡贴在队员左侧\nstatic var HELP_NEAR := true\n' % (tok, tok))
        self.sheet_with('\n优化登记草稿：无\n')
        self.assertEqual(self.call(), 0, self.last_output)
        reg = (self.root / merge.OPT_REGISTRY).read_text().split('\n')
        i = next(k for k, x in enumerate(reg) if x.startswith('| O-118'))
        self.assertTrue(reg[i + 1].startswith('| O-119 | XWin'), reg[i + 1])
        self.assertTrue(reg[i + 2].startswith('| O-120 | XScene'), reg[i + 2])
        code = (self.root / gd).read_text()
        self.assertIn('## 优化 O-119：窗高按行数\nstatic var FIT_ROWS', code)
        self.assertIn('## 优化 O-120：卡贴在队员左侧\nstatic var HELP_NEAR', code)
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)

    def test_extra_sheet_with_list_draft_is_refused(self):
        """接续交付单也照本期交付单查草稿：列表写法、有占位没表都拦下，不静默漏登。"""
        tok = 'O-' + '待定'
        self.realistic_checker()
        other = self.wt / '00_项目管理/交付/cc_other.md'
        other.write_text('# 接续\n- 状态：可合并\n\n## 变更记录草稿\n\n## 日期 【cc】接续\n\n- 新优化 %s（XFoo.fix）\n\n## 交接板\n- x\n' % tok)
        self.sheet_with('\n')
        self.assertEqual(self.call(), 1)
        self.assertIn('cc_other.md', self.last_output)
        self.assertIn('优化登记草稿', self.last_output)

    def test_new_number_skips_numbers_already_used_in_tree(self):
        """exclusive-gaps1 收尾又给云裳 O-140：上一条已把 O-140 写进代码注释、却没登记，起号只看登记文件。起号也算上全树已用的号。"""
        tok = 'O-' + '待定'
        self.realistic_checker()
        self.registry('| O-118 | 最后一项 | a | b | c | d | e | f |')
        self.put(str(merge.PROJECT / 'modes/旧.gd'), '## 优化 O-119：上一条没登记的\n')
        self.g('add', '.'); self.g('commit', '-m', 'unregistered number in code')
        self.g('merge', 'main', cwd=self.wt)
        self.sheet_with(self.HEAD8 + '| %s | 新项 | 问题 | 做法 | 理由 | 回退 | cc | 待用户确认 |\n' % tok)
        self.assertEqual(self.call(), 0, self.last_output)
        self.assertIn('| O-120 | 新项', (self.root / merge.OPT_REGISTRY).read_text())

    def test_placeholder_words_in_sheet_prose_are_kept_and_take_no_number(self):
        """tools40：tools32 交付单讲占位写法（「几条都写 O-待定 时」），并入变更记录被换成 O-139，还占了一个号。
        只给草稿表行和车道代码／文档新增行里的占位发号；正文字样原样进变更记录；变更记录旧行里的占位字样也不动。"""
        tok = 'O-' + '待定'
        self.realistic_checker()
        self.registry('| O-118 | 最后一项 | a | b | c | d | e | f |')
        self.put(str(merge.LOG), '# log\n\n- 旧段落讲 %s 写法\n' % tok)
        self.g('add', '.'); self.g('commit', '-m', 'old log mentions placeholder')
        self.g('merge', 'main', cwd=self.wt)
        sheet = self.wt / self.receipt
        sheet.write_text(sheet.read_text().replace('- fixture change', '- 同一张单几条都写 %s 时逐条对号；%s-1 也照此' % (tok, tok))
                         + '\n优化登记草稿：无\n')
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'prose', cwd=self.wt)
        self.assertEqual(self.call(), 0, self.last_output)
        log = (self.root / merge.LOG).read_text()
        self.assertIn('- 旧段落讲 %s 写法' % tok, log)
        self.assertIn('几条都写 %s 时逐条对号；%s-1 也照此' % (tok, tok), log)
        self.assertNotIn('O-119', log)
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)
        # 正文字样没占号：只有车道代码新增行里的占位、没有草稿表行，也不发号（tools42）
        state = {'delivery': str(self.receipt), 'extraDeliveries': [], 'optAdded': {'x.gd': ['# %s：XFoo.FIX' % tok]}}
        self.assertEqual(merge.assign_opt_numbers(self.root, state), {})

    def test_prose_placeholder_words_stay_when_batch_has_a_real_one(self):
        """审查第 21 期 P3②（哪吒_42）：同一批里有真的草稿表占位时，交付单正文里讲占位写法的字样原来仍被整段换成同一个号。
        正文只换带本批草稿识别键（项目／恢复方法里的标识符）的行；讲写法的行原样留着。"""
        tok = 'O-' + '待定'
        self.realistic_checker()
        self.registry('| O-118 | 最后一项 | a | b | c | d | e | f |')
        sheet = self.wt / self.receipt
        sheet.write_text(sheet.read_text().replace('- fixture change', '- 新优化 %s（XFoo.FIX_ROWS 窗高适配）\n- 同一张单几条都写 %s 时逐条对号' % (tok, tok))
                         + self.HEAD8 + '| %s | XFoo.FIX_ROWS 窗高 | 问题 | 做法 | 理由 | `XFoo.FIX_ROWS = false` | cc | 待用户确认 |\n' % tok)
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'real and prose', cwd=self.wt)
        self.assertEqual(self.call(), 0, self.last_output)
        log = (self.root / merge.LOG).read_text()
        self.assertIn('- 新优化 O-119（XFoo.FIX_ROWS 窗高适配）', log)
        self.assertIn('几条都写 %s 时逐条对号' % tok, log)

    def test_report_prose_placeholder_is_not_numbered_even_with_a_real_draft(self):
        """审查第 23 期 P3-1（tools42）：合 review-21 时报告正文「建议登记一条 O-待定」被换成 O-143，那批没有草稿表行，号空了。
        只有草稿表行的占位发号；同批有真占位时，车道新加的报告（文档）里不带本批草稿识别键的占位字样也原样留着并提示，
        带识别键的文档行和代码注释照换。"""
        tok = 'O-' + '待定'
        self.realistic_checker()
        self.registry('| O-118 | 最后一项 | a | b | c | d | e | f |')
        report = Path('00_项目管理/核查报告_测试.md')
        gd = merge.PROJECT / 'modes/注释.gd'
        (self.wt / gd).parent.mkdir(parents=True, exist_ok=True)
        (self.wt / report).write_text('# 报告\n- 建议登记一条 %s（回退写「无」）\n- XFoo.FIX_ROWS 是新优化 %s\n' % (tok, tok))
        (self.wt / gd).write_text('## 优化 %s：窗高\nstatic var FIX_ROWS := true\n' % tok)
        self.sheet_with(self.HEAD8 + '| %s | XFoo.FIX_ROWS 窗高 | 问题 | 做法 | 理由 | `XFoo.FIX_ROWS = false` | cc | 待用户确认 |\n' % tok)
        self.assertEqual(self.call(), 0, self.last_output)
        text = (self.root / report).read_text()
        self.assertIn('- 建议登记一条 %s（回退写「无」）' % tok, text)
        self.assertIn('- XFoo.FIX_ROWS 是新优化 O-119', text)
        self.assertIn('## 优化 O-119：窗高', (self.root / gd).read_text())
        self.assertIn('未换号的优化占位', self.last_output)
        self.assertIn('核查报告_测试.md:2', self.last_output)
        self.assertNotIn('O-120', text + (self.root / merge.OPT_REGISTRY).read_text())
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)

    def test_report_placeholder_without_any_draft_takes_no_number(self):
        """review-21 原样：车道只加了报告，报告里写占位，交付单没有草稿表行：不发号、优化登记不动，下一条真优化仍从 O-119 起。"""
        tok = 'O-' + '待定'
        self.realistic_checker()
        self.registry('| O-118 | 最后一项 | a | b | c | d | e | f |')
        report = Path('00_项目管理/核查报告_测试.md')
        (self.wt / report).write_text('# 报告\n- 建议登记一条 %s\n' % tok)
        self.sheet_with('\n')
        self.assertEqual(self.call(), 0, self.last_output)
        self.assertEqual((self.root / report).read_text(), '# 报告\n- 建议登记一条 %s\n' % tok)
        self.assertIn('未换号的优化占位', self.last_output)
        state = {'delivery': str(self.receipt), 'extraDeliveries': [], 'optAdded': {str(report): ['- 建议登记一条 %s' % tok]}}
        self.assertEqual(merge.assign_opt_numbers(self.root, state), {})

    def test_unnumbered_suffixed_placeholder_is_not_half_replaced(self):
        tok = 'O-' + '待定'
        state = {'version': 'dev.002', 'optNumbers': {tok: 'O-119'}}
        self.assertEqual(merge.substitute('%s 与 %s-2' % (tok, tok), state), 'O-119 与 %s-2' % tok)

    def audit_tree(self, reg_rows, code):
        self.put(str(merge.OPT_REGISTRY), '# 优化登记\n\n' + reg_rows + '\n')
        self.put(str(merge.PROJECT / 'modes/开关.gd'), code)
        self.put(str(merge.PROJECT / 'tests/测.gd'), '# O-777 测试里随口提到的不查\n')
        return merge.opt_audit(self.root)

    def test_opt_audit(self):
        """tools40 收尾自检：开关注释的 O 号要登记、登记行要写到该开关；同号标两个开关、登记行是别的优化都报。"""
        row = lambda n, sw: '| O-%s | 项 | a | b | c | `%s = false` | cc | 待用户确认 |' % (n, sw)
        good = '## 优化 O-140：窗高\nstatic var FIT_ROWS := true\n\n## O-141 开关（同 O-140 的写法）\n## 第二行\nstatic var HELP_NEAR := false\nstatic var _rows: Array = []\n'
        self.assertEqual(self.audit_tree(row(140, 'XWin.FIT_ROWS') + '\n' + row(141, 'XScene.HELP_NEAR'), good), [])
        bad = good.replace('O-141 开关', 'O-140 开关')
        problems = self.audit_tree(row(140, 'XWin.FIT_ROWS') + '\n' + row(141, 'XScene.HELP_NEAR'), bad)
        self.assertEqual(len(problems), 1, problems)
        self.assertIn('HELP_NEAR 标的是 O-140', problems[0])
        problems = self.audit_tree(row(140, 'XWin.FIT_ROWS'), good)
        self.assertTrue(any('O-141，优化登记没有' in p for p in problems), problems)

    def test_finish_stops_on_opt_audit(self):
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.put(str(merge.PROJECT / 'modes/开关.gd'), '## 优化 O-150：没登记\nstatic var FOO := true\n')
        self.assertEqual(self.call('--finish', '--also', str(merge.PROJECT / 'modes/开关.gd')), 1)
        self.assertIn('优化号自检不通过', self.last_output)
        self.assertIn('O-150', self.last_output)
        self.assertTrue(self.wt.exists())

    def test_also_with_git_rm_sheet_at_finish(self):
        """唐僧总装 十一：分支带了未标可合并的另一张交付单，提示「在 main 删掉、--finish 加 --also」；总装 git rm 后 --finish --also，
        收尾 git add 那份已暂存删除的路径报 pathspec 不存在。已暂存删除的路径不再 git add。"""
        other = '00_项目管理/交付/cc_draft.md'
        (self.wt / other).write_text('# 草稿\n- 状态：进行中\n')
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'unready sheet', cwd=self.wt)
        self.assertEqual(self.call(), 0, self.last_output)
        self.assertIn('--also ' + other, self.last_output)
        self.g('rm', '-q', '--', other)
        self.register()
        self.assertEqual(self.call('--finish', '--also', other), 0, self.last_output)
        self.assertEqual(self.g('ls-files', '--', other), '')
        self.assertFalse(merge.dirty(self.root))

    def test_placeholder_line_matching_no_draft_stops(self):
        tok, gd = self.two_item_lane('# TOK：这一行谁也对不上\n')
        self.assertEqual(self.call(), 1)
        self.assertIn('对不上是哪条', self.last_output)
        self.assertNotIn(tok, '\n'.join(x for x in (self.root / gd).read_text().split('\n') if 'O-119' in x))

    def located_lane(self, rows, files):
        """tools76：草稿首格写 O-待定-N、代码注释写别的占位写法；rows＝[(后缀, 位置, 恢复方法)]，files＝{相对 PROJECT 的路径: 内容（TOK 代占位）}。"""
        tok = 'O-' + '待定'
        self.realistic_checker()
        self.registry('| O-118 | 最后一项 | a | b | c | d | e | f |')
        body = ''.join('| %s%s | %s | 问题 | 做法 | 理由 | %s | cc | 已做 |\n' % (tok, suf, loc, back) for suf, loc, back in rows)
        self.sheet_with(self.HEAD8 + body)
        for rel, text in files.items():
            f = self.wt / merge.PROJECT / rel
            f.parent.mkdir(parents=True, exist_ok=True)
            f.write_text(text.replace('TOK', tok))
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'code placeholders', cwd=self.wt)
        return tok

    def number_of(self, word):
        reg = (self.root / merge.OPT_REGISTRY).read_text()
        return re.search(r'^\| (O-\d{3}) \|[^\n]*' + word, reg, re.M).group(1)

    def test_bare_comment_placeholder_numbered_by_location_column(self):
        """11-06 ui16：草稿 O-待定-1～3 各在一个文件，三处注释都写「（O-待定，回退＝改回 false）」，工具没认出、收尾 opt_audit 才拦。
        现在按草稿行「位置」列的文件认：一个文件一条就换成那条的号。"""
        tok = self.located_lane(
            [('-1', '`battle/boss_hp_bar.gd` `RANGE_V037`', '`XBossHpBar.RANGE_V037 = false`'),
             ('-2', '`battle/boss_status_panel.gd` `TOGGLE`、设置页', '`XBossStatusPanel.TOGGLE = false`'),
             ('-3', '`ui/help_card.gd` `WHITE_STATS_FIRST`', '`XHelpCard.WHITE_STATS_FIRST = false`')],
            {'modes/xiyou/battle/boss_hp_bar.gd': '## 换源后翻成 true（TOK，回退＝改回 false）。\nstatic var RANGE_V037 := false\n',
             'modes/xiyou/battle/boss_status_panel.gd': '## 换源后翻成 true（TOK，回退＝改回 false）。\nstatic var TOGGLE := false\n',
             'modes/xiyou/ui/help_card.gd': '## 换源后翻成 true（TOK，回退＝改回 false）。\nstatic var WHITE_STATS_FIRST := false\n'})
        self.assertEqual(self.call(), 0, self.last_output)
        for rel, word in [('battle/boss_hp_bar.gd', 'RANGE_V037'), ('battle/boss_status_panel.gd', 'TOGGLE'), ('ui/help_card.gd', 'WHITE_STATS_FIRST')]:
            code = (self.root / merge.PROJECT / 'modes/xiyou' / rel).read_text()
            self.assertIn('（%s，回退' % self.number_of(word), code)
            self.assertNotIn(tok, code)
        self.assertEqual(len({self.number_of(w) for w in ('RANGE_V037', 'TOGGLE', 'WHITE_STATS_FIRST')}), 3)
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)     # 收尾 opt_audit 也过

    SAVE_ROWS = [('-2', '`modes/xiyou/core/save_transfer.gd` import_to', '`XSaveTransfer.BACKUP_BEFORE_IMPORT = false`'),
                 ('-3', '`modes/xiyou/core/save_transfer.gd`', '无开关（规矩所定）')]

    def test_same_file_two_drafts_bare_comment_stops_at_plan_and_lists(self):
        """11-06 android4：save_transfer.gd 两条草稿（-2 导入前备份、-3 不带 aux），注释两处都写 O-待定。注在开关上的那处认得出
        （开关名是 -2 独有的键）；aux 那处后面是空行、分不出：准备前就停下列出，要车道写成 O-待定-N，main 不动。"""
        tok = self.located_lane(self.SAVE_ROWS, {'modes/xiyou/core/save_transfer.gd':
            '## 原版还会带 aux，这里没做：只搬存档本身（TOK）。\n\nconst FORMAT := "x"\n## TOK：导入覆盖已有存档前先备份。\nstatic var BACKUP_BEFORE_IMPORT := true\n'})
        head = self.g('rev-parse', 'HEAD')
        self.assertEqual(self.call(), 1)
        self.assertIn('save_transfer.gd:1', self.last_output)
        self.assertIn('分不出是哪条', self.last_output)
        self.assertIn(tok + '-N', self.last_output)
        self.assertNotIn('save_transfer.gd:4', self.last_output)     # 注在开关上的那处认得出，不列
        self.assertEqual(self.g('rev-parse', 'HEAD'), head)
        self.assertFalse(merge.dirty(self.root))

    def test_same_file_two_drafts_numbered_when_lane_writes_suffix(self):
        """同上，车道把 aux 那处写成 O-待定-3：它按首格换号，注在开关上的裸占位按开关名认成 -2。"""
        self.located_lane(self.SAVE_ROWS, {'modes/xiyou/core/save_transfer.gd':
            '## 只搬存档本身（TOK-3）。\n\n## TOK：导入覆盖已有存档前先备份。\nstatic var BACKUP_BEFORE_IMPORT := true\n'})
        self.assertEqual(self.call(), 0, self.last_output)
        code = (self.root / merge.PROJECT / 'modes/xiyou/core/save_transfer.gd').read_text().split('\n')
        self.assertIn('（%s）' % self.number_of('无开关'), code[0])
        self.assertTrue(code[2].startswith('## %s：' % self.number_of('BACKUP_BEFORE_IMPORT')), code[2])
        self.assertNotEqual(self.number_of('无开关'), self.number_of('BACKUP_BEFORE_IMPORT'))

    def test_comment_placeholder_in_file_no_draft_mentions_stops(self):
        self.located_lane(self.SAVE_ROWS[:1], {'modes/xiyou/core/other.gd': '## 另一处（TOK）\nstatic var X := true\n'})
        self.assertEqual(self.call(), 1)
        self.assertIn('都没写这个文件', self.last_output)

    def test_draft_written_as_list_is_refused(self):
        tok = 'O-' + '待定'
        self.realistic_checker()
        self.registry('| O-118 | 最后一项 | a | b | c | d | e | f |')
        self.sheet_with('\n## 优化登记草稿\n\n- %s 甲项（XFoo.A）\n' % tok)
        self.assertEqual(self.call(), 1)
        self.assertIn('是列表不是表格', self.last_output)

    def test_duplicate_numbers_in_one_batch_fail(self):
        """tools36：同一批草稿表行写了同一个 O-NNN（yunshang8 那种两条同号）就直接失败，不再悄悄只登一条。"""
        self.realistic_checker()
        self.registry('| O-118 | 最后一项 | a | b | c | d | e | f |')
        row = lambda name: '| O-125 | %s | 问题 | 做法 | 理由 | 回退 | 车道 | 待用户决定 |' % name
        self.sheet_with(self.HEAD8 + row('甲项') + '\n' + row('乙项') + '\n')
        self.assertEqual(self.call(), 1)
        self.assertIn('重号 O-125', self.last_output)

    def test_optimization_token_without_draft_table_is_refused(self):
        tok = 'O-' + '待定'
        self.realistic_checker()
        self.registry('| O-118 | 最后一项 | a | b | c | d | e | f |')
        self.sheet_with('\n- 新优化 %s（XFoo.fix）\n' % tok)
        self.assertEqual(self.call(), 1)
        self.assertIn('优化登记草稿', self.last_output)
        self.sheet_with('\n优化登记草稿：无\n')                            # 确无新优化：声明后放行
        self.assertEqual(self.call(), 0, self.last_output)
        self.assertNotIn(tok, (self.root / merge.OPT_REGISTRY).read_text())

    def test_optimization_none_under_heading_and_registered_named_tokens_pass(self):
        """tools-merge-args3（11-07 拦了四条）：「## 优化登记草稿」下单写「无」也认；正文的占位都写成「O-待定·名字」、
        优化登记里已有同名行（车道直接写进登记表的）也认；别的照拦。"""
        tok = 'O-' + '待定'
        body = '\n- 开关 %s·角色HP包装（XFoo.fix）\n' % tok
        reg = '| %s·角色HP包装 | 位置 | 问题 | 做法 | 理由 | 回退 | 车道 | 待用户确认 |\n' % tok
        for text in [body + '\n## 优化登记草稿\n\n无\n', body + '\n## 优化登记草稿\n\n- 无（工具改动）\n\n## 下一节\n']:
            merge.check_opt_drafts(text, 'x.md')
        merge.check_opt_drafts(body, 'x.md', reg)
        for text, registry in [(body, ''), (body, reg.replace('角色HP包装', '别的')), (body + '另有 %s 没名字\n' % tok, reg),
                               (body + '\n## 优化登记草稿\n\n无关的说明，不是无\n', '')]:
            with self.assertRaisesRegex(RuntimeError, '优化登记草稿'):
                merge.check_opt_drafts(text, 'x.md', registry)

    def test_registered_named_token_passes_prepare(self):
        tok = 'O-' + '待定'
        self.realistic_checker()
        self.registry('| O-118 | 最后一项 | a | b | c | d | e | f |\n| %s·甲项 | 位置 | a | b | c | d | e | 待用户确认 |' % tok)
        self.sheet_with('\n- 新开关 %s·甲项（XFoo.fix）\n' % tok)
        self.assertEqual(self.call(), 0, self.last_output)

    def test_optimization_placeholder_in_tool_source_is_not_numbered(self):
        """唐僧 10-30：合并车道.py 自己注释里的占位被换成 O-122；工具源码（07_开发环境、03_转换工具）里的不换号，文档照换。"""
        tok = 'O-' + '待定'
        self.realistic_checker()
        self.registry('| O-118 | 最后一项 | a | b | c | d | e | f |')
        tool = merge.ENV / '说明.py'
        doc = merge.SUB / '00_设计/界面风格.md'
        for r, text in [(tool, '# 占位写法 %s-1\n' % tok), (doc, '# 风格\n%s XFoo.STYLE\n' % tok)]:
            (self.wt / r).parent.mkdir(parents=True, exist_ok=True)
            (self.wt / r).write_text(text)
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'placeholders', cwd=self.wt)
        self.sheet_with(self.HEAD8 + '| %s | XFoo.STYLE | 问题 | 做法 | 理由 | `XFoo.STYLE = false` | cc | 待用户确认 |\n' % tok)
        self.assertEqual(self.call(), 0, self.last_output)
        self.assertEqual((self.root / tool).read_text(), '# 占位写法 %s-1\n' % tok)
        self.assertEqual((self.root / doc).read_text(), '# 风格\nO-119 XFoo.STYLE\n')
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)

    def cc_lane(self, task, extra=''):
        wt = Path(self.tmp.name) / ('lane_' + task)
        self.g('worktree', 'add', '-b', 'cc/' + task, str(wt))
        receipt = wt / ('00_项目管理/交付/cc_%s.md' % task)
        receipt.parent.mkdir(parents=True, exist_ok=True)
        receipt.write_text('# delivery\n- 状态：可合并\n' + extra + '\n## 变更记录草稿\n\n## 日期 【cc】新写法（' + merge.VERSION_MARKER + '）\n\n- cc change\n\n## 交接板\n- fixture\n')
        (wt / (task + '.md')).write_text('cc lane\n')
        self.g('add', '.', cwd=wt); self.g('commit', '-m', 'cc feature', cwd=wt)
        return wt

    def test_cc_prefix_lane_merges_with_cc_trailer_and_old_executor_flag(self):
        """Kyo 10-31 把 claude 改叫 cc：cc/<任务> 分支、cc_<任务>.md 交付单、尾注「执行者: cc（唐僧）」；旧的 --executor Claude 等价。"""
        wt = self.cc_lane('ccjob')
        self.put(str(merge.BOARD), '# board\n## 正在进行\n\n## 待交叉核查\n| cc/ccjob |\n## end\n')
        self.g('add', '.'); self.g('commit', '-m', 'board lists cc lane')
        self.assertEqual(self.call_task('ccjob', '--executor', 'Claude'), 0, self.last_output)
        body = self.g('log', '-1', '--format=%B')
        self.assertIn('执行者: cc（唐僧）', body)
        self.assertIn('核查: 待审查', body)
        self.assertTrue(self.g('log', '-1', '--format=%s').startswith('合并 cc/ccjob'))
        self.assertIn('【cc】新写法', (self.root / merge.LOG).read_text())
        self.assertEqual(self.call_task('ccjob', '--finish'), 0, self.last_output)   # 缺省 cc，与上面的 Claude 等价，不报「接续执行者不同」
        self.assertFalse(wt.exists())

    def test_branch_option_merges_lane_built_on_differently_named_branch(self):
        """今天八戒派单是 claude/bajie-sukuna2，app 实际建在 cc/compassionate-gagarin-ec734e 上做，总装手动快进。
        --branch 指定车道分支，任务名仍是交付单名；不给 --branch 时报错并点出交付单名对得上的分支。"""
        wt = Path(self.tmp.name) / 'lane_app'
        self.g('worktree', 'add', '-b', 'cc/compassionate-gagarin-ec734e', str(wt))
        receipt = wt / '00_项目管理/交付/claude_sukuna2.md'
        receipt.parent.mkdir(parents=True, exist_ok=True)
        receipt.write_text('# delivery\n- 状态：可合并\n\n## 变更记录草稿\n\n## 日期 【cc】宿傩（' + merge.VERSION_MARKER + '）\n\n- change\n\n## 交接板\n- x\n')
        (wt / 'sukuna.md').write_text('x\n')
        self.g('add', '.', cwd=wt); self.g('commit', '-m', 'sukuna', cwd=wt)
        self.put(str(merge.BOARD), '# board\n## 正在进行\n\n## 待交叉核查\n| cc/compassionate-gagarin-ec734e |\n## end\n')
        self.g('add', '.'); self.g('commit', '-m', 'board')
        self.assertEqual(self.call_task('sukuna2'), 1)
        self.assertIn('--branch', self.last_output)
        self.assertIn('cc/compassionate-gagarin-ec734e', self.last_output)
        self.assertEqual(self.call_task('sukuna2', '--branch', 'cc/compassionate-gagarin-ec734e'), 0, self.last_output)
        self.assertIn('【cc】宿傩', (self.root / merge.LOG).read_text())
        self.assertEqual(self.call_task('sukuna2', '--branch', 'cc/compassionate-gagarin-ec734e', '--finish'), 0, self.last_output)
        self.assertFalse(wt.exists())

    def test_cc_branch_with_old_claude_sheet_merges_and_two_sheets_refuse(self):
        """10-31 八戒：分支 cc/bajie-blackflash、交付单却叫 claude_bajie-blackflash.md，总装只好建 claude/ 别名分支绕（tools22）。
        cc_／claude_ 两种前缀都找：只有一份就用它；两份都在就报错，不随便挑一份。"""
        wt = self.cc_lane('blackflash')
        sheet = wt / '00_项目管理/交付/cc_blackflash.md'
        old = sheet.with_name('claude_blackflash.md')
        old.write_text(sheet.read_text())
        self.g('add', '.', cwd=wt); self.g('commit', '-m', 'second sheet', cwd=wt)
        self.put(str(merge.BOARD), '# board\n## 正在进行\n\n## 待交叉核查\n| cc/blackflash |\n## end\n')
        self.g('add', '.'); self.g('commit', '-m', 'board')
        self.assertEqual(self.call_task('blackflash'), 1)
        self.assertIn('2 份交付单', self.last_output)
        self.assertIn('claude_blackflash.md', self.last_output)
        self.g('rm', '-q', str(sheet), cwd=wt); self.g('commit', '-m', 'keep claude_ sheet only', cwd=wt)
        self.assertEqual(self.call_task('blackflash'), 0, self.last_output)
        self.assertIn('【cc】新写法', (self.root / merge.LOG).read_text())
        self.assertFalse((self.root / '00_项目管理/交付/claude_blackflash.md').exists())
        self.assertEqual(self.call_task('blackflash', '--finish'), 0, self.last_output)
        self.assertFalse(wt.exists())

    def test_case_alias_of_one_sheet_counts_once(self):
        """T571（11-27）：任务名 T571、分支 cc/t571，候选名 cc_T571.md 在 macOS 不分大小写时读得到 cc_t571.md 本身。
        只认提交树里逐字存在的路径：算一份，变更记录草稿只写一次。"""
        self.cc_lane('t571')
        self.put(str(merge.BOARD), '# board\n## 正在进行\n\n## 待交叉核查\n| cc/t571 |\n## end\n')
        self.g('add', '.'); self.g('commit', '-m', 'board')
        self.assertEqual(self.call_task('T571', '--branch', 'cc/t571'), 0, self.last_output)
        self.assertEqual((self.root / merge.LOG).read_text().count('【cc】新写法'), 1)

    def test_two_sheets_differing_only_in_case_refuse(self):
        """小o 核 25f0e0779 P1：树里真有两份只差大小写、内容不同的交付单，按小写去重会放行其一、prepare 删两条路径。须拦下。"""
        wt = self.cc_lane('dupcase')
        blob = subprocess.run(['git', '-C', str(wt), 'hash-object', '-w', '--stdin'], input='# other\n- 状态：可合并\n',
                              capture_output=True, text=True, check=True).stdout.strip()
        self.g('update-index', '--add', '--cacheinfo', '100644,%s,00_项目管理/交付/cc_Dupcase.md' % blob, cwd=wt)
        self.g('commit', '-m', 'case twin sheet', cwd=wt)
        self.g('worktree', 'remove', '--force', str(wt))
        self.put(str(merge.BOARD), '# board\n## 正在进行\n\n## 待交叉核查\n| cc/dupcase |\n## end\n')
        self.g('add', '.'); self.g('commit', '-m', 'board')
        self.assertEqual(self.call_task('Dupcase', '--branch', 'cc/dupcase'), 1, self.last_output)
        self.assertIn('2 份交付单', self.last_output)
        self.assertTrue((self.root / merge.BOARD).exists())
        # 小o 复核第 2 轮：任务名写小写（带 --branch 与默认分支入口都试），大写那份原被收成附带交付单、退出 0
        for args in (('dupcase', '--branch', 'cc/dupcase'), ('dupcase',)):
            self.assertEqual(self.call_task(*args), 1, self.last_output)
            self.assertIn('大小写重名', self.last_output)
            self.assertIn('cc_Dupcase.md', self.last_output)
            self.assertNotIn('【cc】新写法', (self.root / merge.LOG).read_text() if (self.root / merge.LOG).exists() else '')
            self.assertEqual(self.g('status', '--porcelain'), '')
        self.assertIn('00_项目管理/交付/cc_Dupcase.md', self.g('-c', 'core.quotepath=false', 'ls-tree', '-r', '--name-only', 'cc/dupcase'))
        self.assertIn('00_项目管理/交付/cc_dupcase.md', self.g('-c', 'core.quotepath=false', 'ls-tree', '-r', '--name-only', 'cc/dupcase'))

    def test_both_cc_and_claude_branches_ask_for_branch_option(self):
        wt = self.cc_lane('twin')
        self.g('branch', 'claude/twin', 'cc/twin')                        # 只有 cc/twin 有工作树时照工作树合并，不报错
        self.g('worktree', 'remove', '--force', str(wt))
        self.assertEqual(self.call_task('twin'), 1)
        self.assertIn('须有且只有一个', self.last_output)
        self.assertIn('cc/twin、claude/twin 都在，用 --branch <分支> 指定', self.last_output)
        wt2 = Path(self.tmp.name) / 'lane_twin2'
        self.g('worktree', 'add', str(wt2), 'claude/twin')
        self.g('worktree', 'add', str(wt), 'cc/twin')
        self.assertEqual(self.call_task('twin'), 1)
        self.assertIn('都有工作树，用 --branch <分支> 指定', self.last_output)

    def test_cc_review_branch_and_sheet_executor_write_no_review_needed(self):
        state = {'branch': 'cc/review-3', 'target': 'cc/review-3', 'delivery': 'x.md'}
        self.assertEqual(merge.review_status(self.root, state), '无')
        state = {'branch': 'cc/task', 'target': 'claude/task', 'delivery': str(self.receipt)}
        sheet = self.wt / self.receipt
        sheet.write_text(sheet.read_text().replace('# delivery\n', '# delivery\n- 执行者：cc（审查）\n'))
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'cc review sheet', cwd=self.wt)
        self.assertEqual(merge.review_status(self.root, state), '无')

    def test_review_status_for_review_thread(self):
        state = {'branch': 'claude/review-9', 'target': 'claude/task', 'delivery': str(self.receipt)}
        self.assertEqual(merge.review_status(self.root, state), '无')
        state['branch'] = 'claude/task'
        self.assertEqual(merge.review_status(self.root, state), '待审查')
        sheet = self.wt / self.receipt
        sheet.write_text(sheet.read_text().replace('# delivery\n', '# delivery\n- 执行者：Claude（审查）\n'))
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'review sheet', cwd=self.wt)
        self.assertEqual(merge.review_status(self.root, state), '无')

    def test_optimization_placeholder_gets_next_numbers(self):
        """唐僧 10-30：总装手换 O-119／O-120 漏了一处注释；合并工具按已登记最大 O-NNN 顺延换号，同一占位换同一号，
        代码注释、文档、交付单草稿都换，带 -1／-2 的是不同的号。"""
        tok = 'O-' + '待定'
        self.realistic_checker()
        self.put(str(merge.BOARD), '# board\n## 正在进行\n\n- **O-118 旧项**\n## 待交叉核查\n\n## end\n')
        self.g('add', '.'); self.g('commit', '-m', 'register has O-118')
        self.registry('| O-118 | 旧项 | a | b | c | d | e | f |')
        rel = merge.SUB / '00_设计/界面风格.md'
        gd = merge.PROJECT / 'modes/注释.gd'
        for r, text in [(rel, '# 风格\n%s-1 与 %s-2；再提 %s-1（风格甲项）。\n' % (tok, tok, tok)), (gd, '# %s-2：说明\n# 也见 %s\n' % (tok, tok))]:
            (self.wt / r).parent.mkdir(parents=True, exist_ok=True)
            (self.wt / r).write_text(text)
        sheet = self.wt / self.receipt
        row = lambda t, name: '| %s | %s | 问题 | 做法 | 理由 | 回退 | cc | 待用户确认 |\n' % (t, name)
        sheet.write_text(sheet.read_text().replace('- fixture change', '- fixture change %s-1 风格甲项' % tok) + self.HEAD8
                         + row(tok + '-1', '风格甲项') + row(tok + '-2', '风格乙项') + row(tok, '风格丙项'))
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'lane docs with placeholders', cwd=self.wt)
        self.assertEqual(self.call(), 0, self.last_output)
        doc = (self.root / rel).read_text()
        self.assertEqual(doc, '# 风格\nO-119 与 O-120；再提 O-119（风格甲项）。\n')
        code = (self.root / gd).read_text()
        self.assertIn('# O-120：说明', code)
        self.assertIn('# 也见 O-121', code)       # 不带序号的是第三个不同占位
        self.assertNotIn(tok, doc + code)
        log = (self.root / merge.LOG).read_text()
        self.assertIn('fixture change O-119 风格甲项', log)
        self.assertNotIn(tok, log)

    def test_version_document_extra_edit_is_preserved_and_rejected(self):
        rel = self.lane_document()
        self.assertEqual(self.call(), 0, self.last_output)
        p = self.root / rel
        p.write_text(p.read_text() + 'unrelated edit\n')
        self.register()
        self.assertEqual(self.call('--finish'), 1, self.last_output)
        self.assertTrue(p.read_text().endswith('unrelated edit\n'))
        self.assertNotIn(str(rel), self.g('diff', '--cached', '--name-only').splitlines())
        self.assertTrue(self.wt.exists())

    def test_resume_version_replacement_after_plan_saved(self):
        rel = self.lane_document()
        original = (self.wt / rel).read_bytes()
        self.assertEqual(self.call(), 0, self.last_output)
        path = self.root / '.git/lane-merge/state.json'
        state = json.loads(path.read_text())
        state['phase'] = 'versioned'
        path.write_text(json.dumps(state))
        (self.root / rel).write_bytes(original)
        self.assertEqual(self.call(), 0, self.last_output)
        self.assertEqual((self.root / rel).read_text().count('dev.002'), 2)
        self.assertEqual((self.root / merge.LOG).read_text().count('fixture change'), 1)
        self.assertEqual(json.loads((self.root / merge.SUB / '开发编号.json').read_text())['current'], 'dev.002')
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)

    def test_resume_version_replacement_never_overwrites_extra_edit(self):
        rel = self.lane_document()
        self.assertEqual(self.call(), 0, self.last_output)
        path = self.root / '.git/lane-merge/state.json'
        state = json.loads(path.read_text())
        state['phase'] = 'versioned'
        path.write_text(json.dumps(state))
        p = self.root / rel
        p.write_text(p.read_text() + 'keep this edit\n')
        self.assertEqual(self.call(), 1, self.last_output)
        self.assertTrue(p.read_text().endswith('keep this edit\n'))
        self.assertTrue(self.wt.exists())

    def test_lane_acceptance_sheet_is_passed_to_main_sync(self):
        spec = merge.ACCEPT / 'claude_task.json'
        (self.wt / spec).parent.mkdir(parents=True)
        (self.wt / spec).write_text('{"schema": 1, "accept": []}')
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'acceptance', cwd=self.wt)
        state = merge.plan(self.root, 'task')
        self.assertEqual((state['acceptChanges'], state['refresh']), ([str(spec)], True))
        state.update(phase='merged', head=self.g('rev-parse', 'HEAD'))
        calls, real = [], subprocess.run

        def fake(cmd, **kw):
            if cmd[0] == 'git':
                return real(cmd, **kw)
            calls.append(cmd)
            return subprocess.CompletedProcess(cmd, 0)
        with mock.patch.object(merge.subprocess, 'run', side_effect=fake), \
             mock.patch.object(merge, 'save'), mock.patch.object(merge, 'replace_versions', side_effect=RuntimeError('stop')):
            with self.assertRaisesRegex(RuntimeError, 'stop'):
                merge.prepare(self.root, state, self.root / 'state.json', 'Claude')
        self.assertIn('--accept-changes', calls[0])
        self.assertEqual(calls[0][calls[0].index('--accept-changes') + 1], str(spec))

    def test_stale_fork_does_not_count_main_files(self):
        # 车道只改文档，期间合过 main；main 早先自己加了接受单和游戏代码。交叉合并时 merge-base 取到旧基点也不能算进本期
        old = self.g('rev-parse', 'HEAD')
        self.g('reset', '--hard', old, cwd=self.wt)
        (self.wt / self.receipt).parent.mkdir(parents=True, exist_ok=True)
        (self.wt / self.receipt).write_text('# delivery\n- 状态：可合并\n\n## 变更记录草稿\n\n## 日期 【Claude】文档\n\n- doc only\n')
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'doc', cwd=self.wt)
        spec = merge.ACCEPT / 'claude_other.json'
        self.put(str(spec), '{"schema": 1, "accept": []}')
        self.put(str(merge.PROJECT / 'modes/main.gd'), '# main\n')
        # 10-30 八戒 alien-equip：别的车道的交付单（带编号占位）车道合 main 时带进来，之后 main 归并删掉了
        other = '00_项目管理/交付/claude_other.md'
        self.put(other, '# 交付\n- 状态：可合并\n\n## 变更记录草稿\n\n## 日期 【Claude】x（' + merge.VERSION_MARKER + '）\n\n- y\n')
        self.g('add', '.'); self.g('commit', '-m', 'main moves on')
        self.g('merge', 'main', cwd=self.wt)
        self.g('rm', '-q', other); self.g('commit', '-m', 'other merged')
        real = merge.git

        def stale(root, *args):
            return old if args[0] == 'merge-base' and len(args) == 3 else real(root, *args)
        with mock.patch.object(merge, 'git', side_effect=stale):
            state = merge.plan(self.root, 'task')
        self.assertEqual((state['gameplay'], state['acceptChanges'], state['refresh']), (False, [], False))
        self.assertEqual((state['versionPaths'], state['extraDeliveries']), ([], []))

    def test_dry_run_is_read_only(self):
        head = self.g('rev-parse', 'HEAD')
        self.assertEqual(self.call('--dry-run'), 0)
        self.assertEqual(head, self.g('rev-parse', 'HEAD'))
        self.assertFalse((self.root / '.git/lane-merge').exists())

    def test_success_and_repeat_prepare(self):
        self.assertEqual(self.call(), 0)
        self.assertTrue(self.wt.exists())
        self.assertFalse((self.root / self.receipt).exists())
        self.assertEqual(self.call(), 0)
        self.assertEqual(json.loads((self.root / merge.SUB / '开发编号.json').read_text())['current'], 'dev.002')
        self.assertEqual((self.root / merge.LOG).read_text().count('fixture change'), 1)
        self.register()
        self.assertEqual(self.call('--finish'), 0)
        self.assertFalse(self.wt.exists())
        self.assertFalse(merge.dirty(self.root))

    def test_main_untracked_is_preserved(self):
        self.put('untracked', 'keep')
        self.assertEqual(self.call(), 1)
        self.assertEqual((self.root / 'untracked').read_text(), 'keep')
        self.assertTrue(self.wt.exists())

    def test_resume_after_receipt_removed_before_state_saved(self):
        self.assertEqual(self.call(), 0)
        path = self.root / '.git/lane-merge/state.json'
        state = json.loads(path.read_text())
        state['phase'] = 'versioned'
        path.write_text(json.dumps(state))
        self.assertEqual(self.call(), 0, self.last_output)
        self.assertEqual((self.root / merge.LOG).read_text().count('fixture change'), 1)
        self.assertEqual(json.loads((self.root / merge.SUB / '开发编号.json').read_text())['current'], 'dev.002')
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)

    def test_missing_receipt_without_log_marker_stops(self):
        self.assertEqual(self.call(), 0)
        path = self.root / '.git/lane-merge/state.json'
        state = json.loads(path.read_text())
        state['phase'] = 'versioned'
        path.write_text(json.dumps(state))
        self.put(str(merge.LOG), '# missing draft\n')
        self.assertEqual(self.call(), 1)
        self.assertTrue(self.wt.exists())
        self.assertFalse(self.g('diff', '--cached', '--name-only'))

    def test_lane_dirty_is_preserved(self):
        (self.wt / 'untracked').write_text('keep')
        self.assertEqual(self.call(), 1)
        self.assertTrue((self.wt / 'untracked').exists())

    def test_manual_registration_required(self):
        self.assertEqual(self.call(), 0)
        self.assertEqual(self.call('--finish'), 1)
        self.assertTrue(self.wt.exists())

    def test_failed_check_keeps_worktree(self):
        self.put(str(merge.ENV / '检查.sh'), '#!/bin/zsh\nexit 1\n')
        self.g('add', '.'); self.g('commit', '-m', 'failing checker')
        self.g('merge', 'main', cwd=self.wt)
        self.assertEqual(self.call(), 0)
        self.register()
        self.assertEqual(self.call('--finish'), 1)
        self.assertTrue(self.wt.exists())
        self.assertTrue((self.root / '.git/lane-merge/state.json').exists())

    def test_unexpected_file_not_staged(self):
        self.assertEqual(self.call(), 0)
        self.register(); self.put('unrelated', 'keep')
        self.assertEqual(self.call('--finish'), 1)
        self.assertTrue(self.wt.exists())
        self.assertFalse(self.g('diff', '--cached', '--name-only'))

    def test_accept_doc_edits_only_management_markdown(self):
        # 总装收尾前手修 00_项目管理/ 下的文档：默认拒；--accept-doc-edits 一并暂存；别处文件、交付单、非 .md 仍拒
        self.put('00_项目管理/阶段审查.md', 'old\n')
        self.g('add', '.'); self.g('commit', '-m', 'review doc')
        self.g('merge', 'main', cwd=self.wt)
        self.assertEqual(self.call(), 0)
        self.register(); self.put('00_项目管理/阶段审查.md', 'fixed link\n')
        self.assertEqual(self.call('--finish'), 1)
        self.assertIn('阶段审查.md', self.last_output)
        self.assertIn('--accept-doc-edits', self.last_output)
        for path in ['00_项目管理/x.json', '00_项目管理/交付/claude_other.md', 'README.md']:
            self.put(path, 'x\n')
            self.assertEqual(self.call('--finish', '--accept-doc-edits'), 1, path)
            self.assertIn(path, self.last_output)
            (self.root / path).unlink()
        self.assertFalse(self.g('diff', '--cached', '--name-only'))
        self.assertEqual(self.call('--finish', '--accept-doc-edits'), 0, self.last_output)
        self.assertIn('00_项目管理/阶段审查.md', self.g('-c', 'core.quotePath=false', 'show', '--name-only', '--format=', 'HEAD'))
        self.assertFalse(self.g('status', '--porcelain'))

    def test_lock_is_not_removed_by_second_runner(self):
        lock = self.root / '.git/lane-merge/running.lock'
        lock.parent.mkdir(); lock.write_text('first runner')
        self.assertEqual(self.call(), 1)
        self.assertEqual(lock.read_text(), 'first runner')

    def test_stale_lock_from_dead_runner_is_discarded(self):
        # 哪吒_7 t4 第 2 项：重启打断 --finish（143）留下锁，下一次 [Errno 17] 退出，只能人工删
        lock = self.root / '.git/lane-merge/running.lock'
        lock.parent.mkdir()
        dead = subprocess.Popen(['true']); dead.wait()
        lock.write_text(json.dumps({'pid': dead.pid, 'startedAt': 'Mon Jan  1 00:00:00 2001'}))
        self.assertEqual(self.call('--dry-run'), 0, self.last_output)  # dry-run 不拿锁：先确认夹具
        self.assertEqual(self.call(), 0, self.last_output)
        self.assertIn('作废', self.last_output)
        self.assertFalse(lock.exists())
        # pid 还在但启动时间对不上（pid 被复用）：同样作废
        self.assertEqual(self.call('--abort'), 0, self.last_output)
        lock.write_text(json.dumps({'pid': os.getpid(), 'startedAt': 'Mon Jan  1 00:00:00 2001'}))
        self.assertEqual(self.call(), 0, self.last_output)
        self.assertIn('作废', self.last_output)

    def test_live_lock_still_refuses(self):
        lock = self.root / '.git/lane-merge/running.lock'
        lock.parent.mkdir()
        lock.write_text(json.dumps({'pid': os.getpid(), 'startedAt': merge.process_start(os.getpid())}))
        before = lock.read_text()
        self.assertEqual(self.call(), 1)
        self.assertIn('另一个合并正在运行', self.last_output)
        self.assertIn('pid %d' % os.getpid(), self.last_output)
        self.assertEqual(lock.read_text(), before)

    def test_empty_lock_older_than_boot_is_discarded(self):
        # 10-28 现场是空锁（写 pid 前的旧版）：早于本次开机的作废；开机后留下的认不出持有者，照旧拒绝
        lock = self.root / '.git/lane-merge/running.lock'
        lock.parent.mkdir(); lock.write_text('')
        os.utime(lock, (time.time() - 10 * 86400,) * 2)
        with mock.patch.object(merge, 'boot_time', return_value=time.time() - 3600):
            with contextlib.redirect_stdout(io.StringIO()) as out, contextlib.redirect_stderr(io.StringIO()):
                self.assertEqual(merge.main(['task', '--root', str(self.root)]), 0)
        self.assertIn('作废', out.getvalue())
        lock.write_text('')
        with mock.patch.object(merge, 'boot_time', return_value=time.time() - 3600):
            with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()) as err:
                self.assertEqual(merge.main(['task', '--root', str(self.root)]), 1)
        self.assertIn('认不出持有者', err.getvalue())
        self.assertTrue(lock.exists())

    def test_other_lane_merge_does_not_require_redelivery(self):
        self.put('other_lane.md', 'independent main update')
        self.g('add', '.'); self.g('commit', '-m', 'other lane')
        self.assertTrue(merge.plan(self.root, 'task')['mainAdvancedAfterDelivery'])
        self.assertEqual(self.call(), 0)
        self.register()
        self.assertEqual(self.call('--finish'), 0)

    def github(self, url=None):
        # 临时裸库充当 GitHub；先放入合并前的 main。
        bare = Path(self.tmp.name) / 'github.git'
        if url is None:
            subprocess.run(['git', 'init', '--bare', '-b', 'main', str(bare)], capture_output=True, check=True)
            # push 返回后后台自动维护仍可能写裸库，与临时目录清理竞争；夹具不需要维护。
            self.g('config', 'receive.autoGC', 'false', cwd=bare)
            url = str(bare)
        self.g('remote', 'add', 'github', url)
        if url == str(bare):
            self.g('push', 'github', 'main')
        if 'XIYOU_CLOUD_SCRIPT' not in os.environ:
            self.cloud_stub()  # 推送成功后自动立锚点会调 云端选测.py trust（tools77）：夹具一律换替身，不碰真脚本
        return bare

    def cloud_stub(self, rc=0):
        """云端选测.py 替身：每次调用记一行参数到 self.cloud_calls，按 rc 退出（adopt 照旧读 <calls>.rc，没有就 0）。"""
        self.cloud_calls = Path(self.tmp.name) / 'cloud_calls'
        stub = Path(self.tmp.name) / 'cloud_stub.py'
        stub.write_text('import os, sys\nc = %r\nopen(c, "a").write(" ".join(sys.argv[1:]) + "\\n")\n'
                        'rc = %d\nif sys.argv[1] == "adopt" and os.path.exists(c + ".rc"): rc = int(open(c + ".rc").read())\n'
                        'if rc: print("trust 替身失败", file=sys.stderr)\nsys.exit(rc)\n' % (str(self.cloud_calls), rc))
        os.environ['XIYOU_CLOUD_SCRIPT'] = str(stub)
        self.addCleanup(os.environ.pop, 'XIYOU_CLOUD_SCRIPT', None)
        return self.cloud_calls

    def cloud_lines(self):
        return self.cloud_calls.read_text().splitlines() if self.cloud_calls.exists() else []

    def merge_and_finish(self):
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)
        self.assertFalse(self.wt.exists())
        self.assertFalse((self.root / '.git/lane-merge/state.json').exists())

    def test_finish_pushes_main_to_github(self):
        bare = self.github()
        self.merge_and_finish()
        self.assertIn('已推送 main', self.last_output)
        self.assertEqual(self.g('rev-parse', 'main', cwd=bare), self.g('rev-parse', 'main'))

    def test_finish_push_anchors_verified_closing_commit(self):
        """tools77：推送成功后，带「验证: 全量／选测」尾注的收尾提交自动 云端选测.py trust <收尾提交> --reason 合并推送后自动。"""
        bare = self.github()
        self.merge_and_finish()
        head = self.g('rev-parse', 'main')
        self.assertIn('验证: 全量', self.g('log', '-1', '--format=%B', 'main'))
        self.assertEqual(self.cloud_lines(), ['trust %s --reason 合并推送后自动' % head])
        self.assertIn('已给收尾提交 %s 立云端锚点' % head[:9], self.last_output)
        self.assertEqual(self.g('rev-parse', 'main', cwd=bare), head)

    def test_hand_patched_closing_commit_without_tested_mark_is_not_anchored(self):
        """tools60 规矩：收尾提交手补了代码、没有「手补已验」的不立锚点；推送照常。"""
        bare = self.github()
        self.g('merge', 'main', cwd=self.wt)
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        hand = merge.PROJECT / 'modes/手改测试.gd'
        (self.root / hand).write_text('# 总装收尾手改\n')
        self.g('add', '-N', '--', str(hand))
        self.assertEqual(self.call('--finish', '--also', str(hand)), 0, self.last_output)
        body = self.g('log', '-1', '--format=%B', 'main')
        self.assertIn('手补: ', body); self.assertNotIn('手补已验', body)
        self.assertEqual(self.cloud_lines(), [])
        self.assertIn('未立云端锚点：收尾提交手补了代码、没有「手补已验」', self.last_output)
        self.assertEqual(self.g('rev-parse', 'main', cwd=bare), self.g('rev-parse', 'main'))

    def test_anchor_failure_only_warns(self):
        """立锚点失败（trust 退出非零）只警告：合并、推送照常，退出码 0。"""
        bare = self.github()
        self.cloud_stub(rc=1)
        self.merge_and_finish()
        self.assertEqual(len(self.cloud_lines()), 1)
        self.assertIn('警告：给收尾提交', self.last_output)
        self.assertIn('trust 替身失败', self.last_output)
        self.assertEqual(self.g('rev-parse', 'main', cwd=bare), self.g('rev-parse', 'main'))

    def test_no_anchor_without_successful_push(self):
        """没推出去（无 github 远端；GitHub 有本地没有的提交）就不立锚点。"""
        self.cloud_stub()
        self.merge_and_finish()
        self.assertIn('无 github 远端', self.last_output)
        self.assertEqual(self.cloud_lines(), [])
        self.assertEqual(merge.anchor_target(self.root)[0], self.g('rev-parse', 'main'))  # 尾注本身够格，是没推才没立
        bare = Path(self.tmp.name) / 'ahead.git'
        subprocess.run(['git', 'init', '-q', '--bare', '-b', 'main', str(bare)], check=True)
        self.g('push', '-q', str(bare), 'main')
        other = Path(self.tmp.name) / 'other'
        subprocess.run(['git', 'clone', '-q', str(bare), str(other)], check=True)
        self.g('commit', '-q', '--allow-empty', '-m', 'remote only', cwd=other)
        self.g('push', '-q', 'origin', 'main', cwd=other)
        self.g('remote', 'add', 'github', str(bare))
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            merge.push_github(self.root)
        self.assertIn('未推送', out.getvalue())
        self.assertEqual(self.cloud_lines(), [])

    def batch_fixture(self, check_rc=0):
        """第二条车道 task2，检查.sh 换成每跑一次记一行、按 check_rc 退出的替身。"""
        checks = Path(self.tmp.name) / 'checks'
        checker = self.root / merge.ENV / '检查.sh'
        checker.write_text('#!/bin/zsh\necho run >> %s\nexit ${CHECK_RC:-%d}\n' % (checks, check_rc)); checker.chmod(0o755)
        self.g('add', '.'); self.g('commit', '-m', 'counting checker')
        wt2 = Path(self.tmp.name) / 'lane2'
        self.g('worktree', 'add', '-b', 'claude/task2', str(wt2))
        receipt = wt2 / '00_项目管理/交付/claude_task2.md'
        receipt.parent.mkdir(parents=True, exist_ok=True)
        receipt.write_text('# delivery\n- 状态：可合并\n\n## 变更记录草稿\n\n## 日期 【Claude】第二条（' + merge.VERSION_MARKER + '）\n\n- second change\n\n## 交接板\n- fixture\n')
        (wt2 / 'docs2.md').write_text('second lane\n')
        self.g('add', '.', cwd=wt2); self.g('commit', '-m', 'feature 2', cwd=wt2)
        self.keep_rows = '| D | `lane2` |'
        return wt2, checks

    def call_task(self, task, *args):
        result = subprocess.run([sys.executable, str(HERE / '合并车道.py'), task, '--root', str(self.root), *args],
                                capture_output=True, text=True)
        self.last_output = result.stdout + result.stderr
        return result.returncode

    def register_both(self):
        self.put(str(merge.BOARD), '# board\n## 正在进行\n\n## 待交叉核查\n| claude/task | claude/task2 | Codex |\n## end\n')

    def test_batch_merge_checks_once_then_cleans_and_pushes(self):
        bare = self.github()
        wt2, checks = self.batch_fixture()
        self.assertEqual(self.call('--batch'), 1)  # --batch 只配 --finish
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish', '--batch'), 0, self.last_output)
        self.assertFalse(checks.exists())
        self.assertTrue(self.wt.exists())
        self.assertNotEqual(self.g('rev-parse', 'main', cwd=bare), self.g('rev-parse', 'main'))
        self.assertEqual(self.call('--finish', '--batch'), 1)  # 已收尾，没有准备中的合并
        self.assertEqual(self.call_task('task2'), 0, self.last_output)
        self.assertIn('本批已有 1 条收尾未检查（task）', self.last_output)
        self.register_both()
        self.assertEqual(self.call_task('task2', '--finish'), 0, self.last_output)
        self.assertEqual(checks.read_text().split(), ['run'])
        self.assertFalse(self.wt.exists())
        self.assertFalse(wt2.exists())
        self.assertFalse((self.root / '.git/lane-merge/batch.json').exists())
        self.assertIn('本批共 2 条', self.last_output)
        self.assertEqual(self.g('rev-parse', 'main', cwd=bare), self.g('rev-parse', 'main'))
        log = self.g('log', '--format=%s', '-6')
        self.assertIn('合并 claude/task（dev.002）收尾', log)
        self.assertIn('合并 claude/task2（dev.002）收尾', log)

    def test_batch_final_check_failure_keeps_worktrees_and_does_not_push(self):
        bare = self.github()
        wt2, checks = self.batch_fixture(check_rc=1)
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish', '--batch'), 0, self.last_output)
        self.assertEqual(self.call_task('task2'), 0, self.last_output)
        self.register_both()
        before = self.g('rev-parse', 'main', cwd=bare)
        self.assertEqual(self.call_task('task2', '--finish'), 1, self.last_output)
        self.assertTrue(self.wt.exists() and wt2.exists())
        self.assertEqual(self.g('rev-parse', 'main', cwd=bare), before)
        self.assertTrue((self.root / '.git/lane-merge/batch.json').exists())
        os.environ['CHECK_RC'] = '0'
        try:
            self.assertEqual(self.call_task('task2', '--finish'), 0, self.last_output)  # 修好后重跑同一命令接续
        finally:
            os.environ.pop('CHECK_RC')
        self.assertFalse(self.wt.exists() or wt2.exists())
        self.assertEqual(self.g('rev-parse', 'main', cwd=bare), self.g('rev-parse', 'main'))

    def test_batch_failure_lists_lanes_and_abort_restores_base(self):
        bare = self.github()
        wt2, _ = self.batch_fixture(check_rc=1)
        base, pushed = self.g('rev-parse', 'HEAD'), self.g('rev-parse', 'main', cwd=bare)
        self.assertEqual(self.call_task('x', '--abort-batch'), 1)  # 没有攒着的批
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish', '--batch'), 0, self.last_output)
        self.assertEqual(self.call_task('task2'), 0, self.last_output)
        self.register_both()
        self.assertEqual(self.call_task('task2', '--finish'), 1, self.last_output)
        self.assertIn('本批最后的检查未通过', self.last_output)
        self.assertRegex(self.last_output, r'- task（claude/task）合并提交 \w+，\d+ 个文件：.*测试\.gd')
        self.assertRegex(self.last_output, r'- task2（claude/task2）合并提交 \w+，\d+ 个文件：.*docs2\.md')
        failed_head = self.g('rev-parse', 'HEAD')
        args = [sys.executable, str(HERE / '合并车道.py'), '--root', str(self.root), '--abort-batch']
        result = subprocess.run(args, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(self.g('rev-parse', 'HEAD'), base)
        self.assertFalse(merge.dirty(self.root))
        refs = self.g('for-each-ref', '--format=%(refname) %(objectname)', 'refs/lane-merge/').splitlines()
        self.assertIn(failed_head, [r.split()[1] for r in refs if not r.split()[0].endswith('-wip')])
        self.assertTrue(any(r.split()[0].endswith('-wip') for r in refs))  # 未提交的登记改动也存了
        self.assertTrue(self.wt.exists() and wt2.exists())
        self.assertFalse((self.root / '.git/lane-merge/batch.json').exists())
        self.assertFalse((self.root / '.git/lane-merge/state.json').exists())
        self.assertEqual(self.g('rev-parse', 'main', cwd=bare), pushed)  # GitHub 始终没动
        # 撤出 task2，只把 task 重新合
        (self.root / merge.ENV / '检查.sh').write_text('#!/bin/zsh\nexit 0\n')
        self.g('commit', '-am', 'fixed checker')
        self.g('merge', 'main', cwd=self.wt)
        self.merge_and_finish()
        self.assertTrue(wt2.exists())

    def test_abort_refuses_pushed_batch(self):
        self.github()
        self.batch_fixture()
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish', '--batch'), 0, self.last_output)
        self.g('push', 'github', 'main')
        self.assertEqual(self.call_task('x', '--abort-batch'), 1)
        self.assertIn('已推送到 GitHub', self.last_output)

    def test_unreachable_github_only_warns(self):
        self.github(str(Path(self.tmp.name) / 'missing.git'))
        self.merge_and_finish()
        self.assertIn('警告：推送 github 失败', self.last_output)
        self.assertIn('收尾', self.g('log', '-1', '--format=%s'))

    def test_github_ahead_is_never_overwritten(self):
        bare = self.github()
        other = Path(self.tmp.name) / 'other'
        subprocess.run(['git', 'clone', '-q', str(bare), str(other)], check=True)
        (other / 'web.md').write_text('edited on GitHub\n')
        self.g('add', '.', cwd=other); self.g('commit', '-m', 'remote only change', cwd=other)
        self.g('push', 'origin', 'main', cwd=other)
        remote_head = self.g('rev-parse', 'main', cwd=bare)
        self.merge_and_finish()
        self.assertIn('remote only change', self.last_output)
        self.assertEqual(self.g('rev-parse', 'main', cwd=bare), remote_head)
        self.assertNotIn('remote only change', self.g('log', '--format=%s', 'main'))

    def test_merge_conflict_keeps_both_worktrees(self):
        self.put(str(merge.PROJECT / 'modes/测试.gd'), '# main version\n')
        self.g('add', '.'); self.g('commit', '-m', 'conflicting main update')
        self.assertEqual(self.call(), 1)
        self.assertTrue((self.root / '.git/MERGE_HEAD').exists())
        self.assertTrue(self.wt.exists())
        self.assertIn('<<<<<<<', (self.root / merge.PROJECT / 'modes/测试.gd').read_text())

    def test_conflict_resolved_then_rerun_commits_and_continues(self):
        self.put(str(merge.PROJECT / 'modes/测试.gd'), '# main version\n')
        self.g('add', '.'); self.g('commit', '-m', 'conflicting main update')
        self.assertEqual(self.call(), 1)
        self.assertIn('解决后 git add', self.last_output)
        self.assertEqual(self.call(), 1)
        self.assertIn('冲突尚未解决', self.last_output)
        self.put(str(merge.PROJECT / 'modes/测试.gd'), '# resolved\n')
        self.g('add', str(merge.PROJECT / 'modes/测试.gd'))
        self.assertEqual(self.call(), 0, self.last_output)
        self.assertIn('执行者: cc（唐僧）', self.g('log', '-1', '--skip=0', '--format=%B', 'HEAD^{commit}'))
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)
        self.assertEqual((self.root / merge.PROJECT / 'modes/测试.gd').read_text(), '# resolved\n')

    def test_staged_conflict_markers_block_merge_commit(self):
        gd = merge.PROJECT / 'modes/测试.gd'
        self.put(str(gd), '# main version\n')
        self.g('add', '.'); self.g('commit', '-m', 'conflicting main update')
        self.assertEqual(self.call(), 1)
        self.g('add', str(gd))  # 带着 <<<<<<< 直接暂存（10-28 唐僧踩到的现场）
        base = self.g('rev-parse', 'HEAD')
        self.assertEqual(self.call(), 1)
        self.assertIn('冲突标记', self.last_output)
        self.assertIn(str(gd), self.last_output)
        self.assertEqual(self.g('rev-parse', 'HEAD'), base)  # 没有提交合并
        # 自己 git commit 了带标记的合并：同样拒绝往下走
        self.g('commit', '--no-edit')
        self.assertEqual(self.call(), 1)
        self.assertIn('合并提交里有冲突标记', self.last_output)
        self.put(str(gd), '# resolved\n')
        self.g('commit', '-a', '--amend', '--no-edit')
        self.assertEqual(self.call(), 0, self.last_output)

    def test_auto_merged_duplicate_func_stops_before_sync(self):
        """10-28：lane 与 main 各在 item_marks.gd 不挨着的位置加同名 func，git 自动合并不报冲突，工程整个 Parse Error。"""
        rel = merge.PROJECT / 'modes/marks.gd'
        body = 'extends RefCounted\n\nstatic func a() -> int:\n\treturn 1\n' + ''.join('\n# 段 %d\n' % i for i in range(12)) + '\nstatic func z() -> int:\n\treturn 2\n'
        self.put(str(rel), body); self.g('add', '.'); self.g('commit', '-m', 'marks')
        self.g('merge', 'main', cwd=self.wt)
        dup = '\nstatic func is_super_strong(id: int) -> bool:\n\treturn id > 0\n'
        (self.wt / rel).write_text(body.replace('\n# 段 2\n', '\n# 段 2\n' + dup))
        self.g('commit', '-am', 'lane adds is_super_strong', cwd=self.wt)
        self.put(str(rel), body + dup); self.g('commit', '-am', 'main adds is_super_strong')
        self.assertEqual(self.call(), 1, self.last_output)
        self.assertIn('解析检查不通过', self.last_output)
        self.assertIn(str(rel) + '：func is_super_strong 重复定义', self.last_output)
        self.assertFalse((self.root / '.git/MERGE_HEAD').exists())  # 自动合并已提交，没报冲突
        state = json.loads((self.root / '.git/lane-merge/state.json').read_text())
        self.assertEqual(state['phase'], 'planned')  # 还没同步、没编号
        self.put(str(rel), body.replace('\n# 段 2\n', '\n# 段 2\n' + dup))
        self.g('commit', '-a', '--amend', '--no-edit')
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)

    def test_prepare_fix_folds_into_merge_with_guard(self):
        """tools29：准备阶段停在解析检查时，真实守卫不收手动 amend；改好留成未提交、重跑加 --also，由工具并进合并提交。"""
        hook = self.root / '.git/hooks/pre-commit'
        shutil.copy2(HERE / 'git-hooks/main-guard.sh', hook); hook.chmod(0o755)
        rel = merge.PROJECT / 'modes/marks.gd'
        body = 'extends RefCounted\n\nstatic func a() -> int:\n\treturn 1\n' + ''.join('\n# 段 %d\n' % i for i in range(12)) + '\nstatic func z() -> int:\n\treturn 2\n'
        self.put(str(rel), body); self.g('add', '.')
        subprocess.run(['git', '-C', str(self.root), 'commit', '-m', 'marks'], check=True, capture_output=True,
                       env=dict(os.environ, XIYOU_MAIN_COMMIT='1'))
        self.g('merge', 'main', cwd=self.wt)
        dup = '\nstatic func is_super_strong(id: int) -> bool:\n\treturn id > 0\n'
        (self.wt / rel).write_text(body.replace('\n# 段 2\n', '\n# 段 2\n' + dup))
        self.g('commit', '-am', 'lane adds is_super_strong', cwd=self.wt)
        self.put(str(rel), body + dup); self.g('add', '.')
        subprocess.run(['git', '-C', str(self.root), 'commit', '-m', 'main adds is_super_strong'], check=True, capture_output=True,
                       env=dict(os.environ, XIYOU_MAIN_COMMIT='1'))
        base = self.g('rev-parse', 'HEAD')
        self.assertEqual(self.call(), 1, self.last_output)
        self.assertIn('解析检查不通过', self.last_output)
        self.assertIn('--also', self.last_output)
        self.assertNotIn('git commit --amend', self.last_output)
        merged = self.g('rev-parse', 'HEAD')
        fixed = body.replace('\n# 段 2\n', '\n# 段 2\n' + dup)
        self.put(str(rel), fixed)
        # 提示过去写的「git commit --amend」：合并进行中守卫照拦（XIYOU_MAIN_COMMIT=1 也不放行）
        r = subprocess.run(['git', '-C', str(self.root), 'commit', '-a', '--amend', '--no-edit'], capture_output=True, text=True,
                           env=dict(os.environ, XIYOU_MAIN_COMMIT='1'))
        self.assertNotEqual(r.returncode, 0)
        self.assertIn('--also', r.stderr)
        # 不点名：拒绝并说出路
        self.assertEqual(self.call(), 1, self.last_output)
        self.assertIn(str(rel), self.last_output)
        self.assertIn('--also', self.last_output)
        self.assertEqual(self.g('rev-parse', 'HEAD'), merged)
        # 点了别的文件：照拒
        self.assertEqual(self.call('--also', 'AGENTS.md'), 1, self.last_output)
        self.assertEqual(self.g('rev-parse', 'HEAD'), merged)
        self.assertEqual(self.call('--also', str(rel)), 0, self.last_output)
        self.assertIn('已把修正并进合并提交', self.last_output)
        head = self.g('rev-parse', 'HEAD^{commit}')
        state = json.loads((self.root / '.git/lane-merge/state.json').read_text())
        self.assertEqual(state['mergeCommit'], self.g('rev-list', '-n', '1', '--grep', '^合并 claude/task', 'HEAD'))
        merge_commit = state['mergeCommit']
        self.assertEqual(self.g('rev-list', '--parents', '-n', '1', merge_commit).split()[1:], [base, self.g('rev-parse', 'claude/task')])
        self.assertEqual(self.g('show', merge_commit + ':' + str(rel)), fixed.rstrip('\n'))
        self.assertIn('执行者: cc（唐僧）', self.g('log', '-1', '--format=%B', merge_commit))
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)

    def test_parse_check_reads_godot_log_and_skip_flag(self):
        # 假 godot：--import 不出声；--script 时打一条 autoload 的假错误（不算）和一条真错误
        self.put(str(merge.PROJECT / 'project.godot'), 'config/version="dev.001"\n[autoload]\nGameApp="*res://core/app.gd"\n\n[display]\n')
        godot = self.root / merge.ENV / 'godot'
        godot.write_text('#!/bin/zsh\n[[ "$*" == *--import* ]] && exit 0\n'
                         'print "SCRIPT ERROR: Compile Error: Identifier not found: GameApp"\nprint "          at: GDScript::reload (res://entry.gd:3)"\n'
                         'print "SCRIPT ERROR: Compile Error: Failed to compile depended scripts."\nprint "          at: GDScript::reload (res://x.gd:0)"\n'
                         '[[ -n $BAD ]] && { print "SCRIPT ERROR: Parse Error: Expected end of statement."; print "          at: GDScript::reload (res://modes/broken.gd:7)"; }\n'
                         'print PARSE_CHECK_DONE\n')
        godot.chmod(0o755)
        self.g('add', '.'); self.g('commit', '-m', 'godot fixture'); self.g('merge', 'main', cwd=self.wt)
        os.environ['BAD'] = '1'
        try:
            self.assertEqual(self.call(), 1, self.last_output)
            self.assertIn('res://modes/broken.gd：Parse Error: Expected end of statement.', self.last_output)
            self.assertNotIn('GameApp', self.last_output)
            self.assertNotIn('depended', self.last_output)
            self.assertEqual(self.call('--no-parse-check'), 0, self.last_output)
        finally:
            os.environ.pop('BAD')

    def test_syntax_check_entry(self):
        # tools27（白龙 garou3）：语法检查.py 只载工程、不跑场景，沿用 parse_check；有 Parse Error 退出 1，干净退出 0
        self.put(str(merge.PROJECT / 'project.godot'), 'config/version="dev.001"\n[autoload]\nGameApp="*res://core/app.gd"\n\n[display]\n')
        godot = self.root / merge.ENV / 'godot'
        godot.write_text('#!/bin/zsh\n[[ "$*" == *--import* ]] && exit 0\n'
                         'print "SCRIPT ERROR: Compile Error: Identifier not found: GameApp"\nprint "          at: GDScript::reload (res://entry.gd:3)"\n'
                         '[[ -n $BAD ]] && { print "SCRIPT ERROR: Parse Error: Expected end of statement."; print "          at: GDScript::reload (res://modes/broken.gd:7)"; }\n'
                         'print PARSE_CHECK_DONE\n')
        godot.chmod(0o755)
        run = lambda **env: subprocess.run([sys.executable, str(HERE / '语法检查.py'), '--root', str(self.root)], capture_output=True, text=True,
                                           env=dict(os.environ, **env))
        r = run()
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn('语法检查通过', r.stdout)
        r = run(BAD='1')
        self.assertEqual(r.returncode, 1, r.stdout + r.stderr)
        self.assertIn('res://modes/broken.gd：Parse Error', r.stdout)
        self.assertNotIn('GameApp', r.stdout)
        # 第十五批 FG：await 碰上三元式（11-07 mapev1 主事件文字全被跳过）也在这里报出文件与行号，不用等场景
        self.put(str(merge.PROJECT / 'modes/interp.gd'), 'func _step():\n\tvar ok = await f() if c else null\n'
                 '\tvar response = await (host.a(r) if p else host.b(r))\n')
        r = run()
        self.assertEqual(r.returncode, 1, r.stdout + r.stderr)
        self.assertIn('res://modes/interp.gd:3：await 与三元式', r.stdout)
        self.assertNotIn('interp.gd:2', r.stdout)

    def test_parse_check_flags_import_and_load_process_failures(self):
        # 沙僧第十七期 P3：导入阶段退出码非零并打印 ERROR:、加载阶段正常打印完成标志，原来返回零问题
        self.put(str(merge.PROJECT / 'project.godot'), 'config/version="dev.001"\n[autoload]\nGameApp="*res://core/app.gd"\n\n[display]\n')
        godot = self.root / merge.ENV / 'godot'
        godot.write_text('#!/bin/zsh\n[[ "$*" == *--import* ]] && { [[ -n $IMPORT_FAIL ]] && { print "ERROR: Failed to import res://x.png"; exit 1; }; exit 0; }\n'
                         'print PARSE_CHECK_DONE\n[[ -n $LOAD_RC ]] && exit $LOAD_RC\nexit 0\n')
        godot.chmod(0o755)
        self.g('add', '.'); self.g('commit', '-m', 'godot fixture'); self.g('merge', 'main', cwd=self.wt)
        for env, expect in [({'IMPORT_FAIL': '1'}, 'godot --import 报错'), ({'LOAD_RC': '3'}, '退出码 3')]:
            with self.subTest(env=env):
                os.environ.update(env)
                try:
                    self.assertEqual(self.call(), 1, self.last_output)
                    self.assertIn(expect, self.last_output)
                finally:
                    for k in env:
                        os.environ.pop(k)
        self.assertEqual(self.call(), 0, self.last_output)  # 健康的假 godot 照常通过

    def test_abort_refuses_pushed_merge_after_parse_failure(self):
        # 沙僧第七期 T2／P2：解析检查不过时 state 停在 planned、没记 mergeCommit，--abort 原来不查远端，把已推送的合并退回 base
        bare = self.github()
        godot = self.root / merge.ENV / 'godot'
        godot.write_text('#!/bin/zsh\n[[ "$*" == *--import* ]] && exit 0\n'
                         'print "SCRIPT ERROR: Parse Error: Expected end of statement."\nprint "          at: GDScript::reload (res://modes/broken.gd:7)"\n'
                         'print PARSE_CHECK_DONE\n')
        godot.chmod(0o755)
        self.put(str(merge.PROJECT / 'project.godot'), 'config/version="dev.001"\n')
        self.g('add', '.'); self.g('commit', '-m', 'godot fixture'); self.g('merge', 'main', cwd=self.wt)
        self.g('push', 'github', 'main')
        base = self.g('rev-parse', 'HEAD')
        self.assertEqual(self.call(), 1, self.last_output)
        self.assertIn('解析检查不通过', self.last_output)
        state = json.loads((self.root / '.git/lane-merge/state.json').read_text())
        self.assertNotIn('mergeCommit', state)
        self.g('push', 'github', 'main')  # 有人把带错的合并推了上去
        merged = self.g('rev-parse', 'HEAD')
        self.assertEqual(self.call('--abort'), 1, self.last_output)
        self.assertIn('已推送到 GitHub', self.last_output)
        self.assertEqual(self.g('rev-parse', 'HEAD'), merged)
        # 推上去之后又 amend：当前提交不在远端，但推上去的那版合并在，照样不退
        subprocess.run(['git', '-C', str(self.root), 'commit', '--amend', '-m', 'amended merge'], capture_output=True, check=True,
                       env=dict(os.environ, **merge.MAIN_COMMIT_ENV))
        self.assertNotEqual(self.g('rev-parse', 'HEAD'), merged)
        self.assertEqual(self.call('--abort'), 1, self.last_output)
        self.assertIn('已推送到 GitHub', self.last_output)
        # 没推送的照常能退
        self.g('push', '-f', 'github', base + ':main'); self.g('fetch', 'github')
        self.assertEqual(self.g('rev-parse', 'main', cwd=bare), base)
        self.assertEqual(self.call('--abort'), 0, self.last_output)
        self.assertEqual(self.g('rev-parse', 'HEAD'), base)

    def test_active_cwds_unknown_when_lsof_unavailable_keeps_worktree(self):
        # 沙僧第十六期 P2：lsof 缺失／超时／失败时原来返回空、清理放行；现在无法确认就保守不删
        wt = self.wt
        for how in ['missing', 'timeout', 'failed']:
            with self.subTest(how=how):
                if how == 'missing':
                    side = FileNotFoundError('lsof')
                elif how == 'timeout':
                    side = subprocess.TimeoutExpired('lsof', 60)
                else:
                    side = None
                real = subprocess.run
                def fake(cmd, *a, **k):
                    if cmd[0] == 'lsof':
                        if side is not None:
                            raise side
                        return subprocess.CompletedProcess(cmd, 1, '', 'boom')
                    return real(cmd, *a, **k)
                with mock.patch.object(merge.subprocess, 'run', fake):
                    self.assertIsNone(merge.active_cwds(wt))
                    reason = merge.lane_protected(self.root, {'worktree': str(wt), 'branch': 'claude/task', 'base': 'HEAD'})
                self.assertIn('无法确认有无活动会话', reason)

    def test_app_session_keeps_idle_worktree(self):
        # 总装七 10-31（tools27）：审查会话空闲时没有进程 cwd 在工作树里，lsof 认不出，--finish 清理把它删了。
        # 桌面 app 的会话记录（claude-code-sessions/*/*/local_*.json）里有没归档、用这个工作树的会话就只提示不删
        sessions = Path(self.tmp.name) / 'app_sessions'
        rec = sessions / 'acct' / 'org' / 'local_1.json'
        rec.parent.mkdir(parents=True)
        lane = {'worktree': str(self.wt), 'branch': 'claude/task', 'base': 'HEAD'}
        env = {'XIYOU_APP_SESSIONS': str(sessions)}
        with mock.patch.dict(os.environ, env), mock.patch.object(merge, 'active_cwds', lambda _p: []):
            rec.write_text(json.dumps({'sessionId': 'local_1', 'title': '清理核查积压', 'worktreePath': str(self.wt), 'isArchived': False}))
            self.assertEqual(merge.app_session(self.wt), '清理核查积压')
            self.assertIn('没归档的会话「清理核查积压」', merge.lane_protected(self.root, lane))
            rec.write_text(json.dumps({'sessionId': 'local_1', 'title': 'x', 'cwd': str(self.wt) + '/', 'isArchived': False}))
            self.assertEqual(merge.app_session(self.wt), 'x')  # 只记了 cwd 的也认
            rec.write_text(json.dumps({'sessionId': 'local_1', 'worktreePath': str(self.wt), 'isArchived': True}))
            self.assertIsNone(merge.app_session(self.wt))  # 归档了就不拦
            rec.write_text(json.dumps({'sessionId': 'local_1', 'worktreePath': str(self.wt) + '-other', 'isArchived': False}))
            self.assertIsNone(merge.app_session(self.wt))
            rec.write_text('{broken')
            self.assertIsNone(merge.app_session(self.wt))  # 读不了的跳过
            rec.write_text(json.dumps({'worktreePath': str(self.wt), 'isArchived': False}))
            with mock.patch.dict(os.environ, {'XIYOU_APP_SESSION_GUARD': '0'}):
                self.assertIsNone(merge.app_session(self.wt))  # 回退开关
        # 真走一遍 --finish：会话没归档时工作树留着
        with mock.patch.dict(os.environ, env):
            self.assertEqual(self.call(), 0, self.last_output)
            self.register()
            self.assertEqual(self.call('--finish'), 0, self.last_output)
        self.assertTrue(self.wt.exists())
        self.assertIn('没归档的会话', self.last_output)

    def test_abort_and_lane_redelivery_replans(self):
        self.put(str(merge.PROJECT / 'modes/测试.gd'), '# main version\n')
        self.g('add', '.'); self.g('commit', '-m', 'conflicting main update')
        self.assertEqual(self.call(), 1)
        self.g('merge', '--abort')
        # 车道合 main、自己解冲突后重新交付
        subprocess.run(['git', '-C', str(self.wt), 'merge', 'main'], capture_output=True)
        (self.wt / merge.PROJECT / 'modes/测试.gd').write_text('# lane resolved\n')
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'merge main', cwd=self.wt)
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)
        self.assertEqual((self.root / merge.PROJECT / 'modes/测试.gd').read_text(), '# lane resolved\n')

    def test_second_delivery_sheet_merged_and_removed(self):
        second = Path('00_项目管理/交付/claude_task_接续.md')
        (self.wt / second).write_text('# 接续\n- 状态：可合并\n\n## 变更记录草稿\n\n## 日期 【Claude·八戒】接续验收\n\n'
                                      '- 见[规则](../规则/甲.md)\n')
        (self.wt / '00_项目管理/规则').mkdir()
        (self.wt / '00_项目管理/规则/甲.md').write_text('rule\n')
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'second sheet', cwd=self.wt)
        self.realistic_checker()
        self.merge_and_finish()
        log = (self.root / merge.LOG).read_text()
        self.assertIn('fixture change', log)
        self.assertIn('[规则](规则/甲.md)', log)
        self.assertFalse((self.root / second).exists())

    def branches(self):
        return self.g('branch', '--format=%(refname:short)').split()

    def test_old_sheet_already_merged_is_not_extra_delivery(self):
        # 哪吒_7 t4 第 3 项（八戒 attack-query2）：期二从期一交付点切出、又合过 main，与 main 有两个合并基点（交叉合并），
        # merge-base 取到旧的那个，diff 带出期一交付单；期一已随上一批并入并删除，不该再算附带交付单
        lane2 = Path(self.tmp.name) / 'lane2'
        self.g('worktree', 'add', '-b', 'claude/task2', str(lane2), 'claude/task')
        self.put('other.md', 'main moves\n'); self.g('add', '.'); self.g('commit', '-m', 'main moves')
        self.g('merge', '-m', 'merge main', 'main', cwd=lane2)
        sheet2 = lane2 / '00_项目管理/交付/claude_task2.md'
        sheet2.write_text('# 期二\n- 状态：可合并\n\n## 变更记录草稿\n\n## 日期 【Claude】期二\n\n- phase 2\n')
        self.g('add', '.', cwd=lane2); self.g('commit', '-m', 'phase 2 sheet', cwd=lane2)
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)
        self.assertFalse((self.root / self.receipt).exists())
        bases = self.g('merge-base', '--all', 'main', 'claude/task2').split()
        self.assertEqual(len(bases), 2)  # 夹具确实是交叉合并
        state = merge.plan(self.root, 'task2')
        self.assertEqual(state['delivery'], '00_项目管理/交付/claude_task2.md')
        self.assertEqual(state['extraDeliveries'], [])
        # 车道改过的旧交付单（内容与 main 删前不同）照样不算附带交付单，但要提示
        (lane2 / self.receipt).write_text((lane2 / self.receipt).read_text() + '- 期二补记\n')
        self.g('add', '.', cwd=lane2); self.g('commit', '-m', 'touch old sheet', cwd=lane2)
        with contextlib.redirect_stderr(io.StringIO()) as err:
            state = merge.plan(self.root, 'task2')
        self.assertEqual(state['extraDeliveries'], [])
        self.assertIn(str(self.receipt), err.getvalue())
        self.assertIn('已在 main 删除', err.getvalue())

    def test_lane_edit_of_sheet_deleted_in_main_merges_as_delete(self):
        """tools76（11-06 总装）：shop1 改了 main 已归并删除的 keys3 交付单，准备时 modify/delete 冲突，按删除解决后
        versionPaths 还记着它，报「编号占位文件已改变类型」。现在：plan 不收进 versionPaths，冲突自动按删除处理、提示一句。"""
        lane2 = Path(self.tmp.name) / 'lane2'
        self.g('worktree', 'add', '-b', 'claude/task2', str(lane2), 'claude/task')
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)
        self.assertFalse((self.root / self.receipt).exists())
        # 期二车道没合 main，就改了期一交付单（带开发编号占位）
        (lane2 / self.receipt).write_text((lane2 / self.receipt).read_text() + '- 期二补记\n')
        (lane2 / '00_项目管理/交付/claude_task2.md').write_text(
            '# 期二\n- 状态：可合并\n\n## 变更记录草稿\n\n## 日期 【Claude】期二（' + merge.VERSION_MARKER + '）\n\n- phase 2\n')
        self.g('add', '.', cwd=lane2); self.g('commit', '-m', 'phase 2 touches old sheet', cwd=lane2)
        with contextlib.redirect_stderr(io.StringIO()):
            state = merge.plan(self.root, 'task2')
        self.assertNotIn(str(self.receipt), state['versionPaths'])
        self.assertEqual(state['goneSheets'], [str(self.receipt)])
        result = subprocess.run([sys.executable, str(HERE / '合并车道.py'), 'task2', '--root', str(self.root)], capture_output=True, text=True)
        out = result.stdout + result.stderr
        self.assertEqual(result.returncode, 0, out)
        self.assertIn('modify/delete 冲突），按删除处理', out)   # 真走到了自动解冲突
        self.assertFalse((self.root / self.receipt).exists())
        self.assertIn('phase 2', (self.root / merge.LOG).read_text())

    def test_old_state_with_gone_sheet_in_version_paths_is_dropped(self):
        """tools76：旧状态文件（或总装手解冲突删掉）里 versionPaths 还记着 main 已删的旧交付单：从 versionPaths 去掉、提示，不报改变类型。"""
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)
        state = {'delivery': '00_项目管理/交付/claude_new.md', 'extraDeliveries': [], 'base': self.g('rev-parse', 'HEAD'),
                 'versionPaths': [str(self.receipt)], 'optAdded': {}, 'version': 'dev.002'}
        sf = Path(self.tmp.name) / 'state.json'
        with contextlib.redirect_stdout(io.StringIO()) as out:
            merge.replace_versions(self.root, state, sf)
        self.assertEqual(state['versionPaths'], [])
        self.assertIn('按删除处理', out.getvalue())
        # 本期交付单自己不见了照旧报错（不是旧交付单）
        state = dict(state, delivery=str(self.receipt), versionPaths=[str(self.receipt)])
        state.pop('versionEdits')
        with self.assertRaisesRegex(RuntimeError, '改变类型'):
            merge.replace_versions(self.root, state, sf)

    def test_lane_on_new_branch_skips_worktree_but_deletes_delivery_branch(self):
        # 车道交付后在同一工作树换新分支接着做（会话绑在路径上）：工作树保留，交付分支照删。
        self.assertEqual(self.call(), 0, self.last_output)
        self.g('switch', '-c', 'claude/task-2', cwd=self.wt)
        (self.wt / 'next.md').write_text('phase 2\n')
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'phase 2', cwd=self.wt)
        (self.wt / 'wip.md').write_text('uncommitted\n')
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)
        self.assertIn('跳过清理', self.last_output)
        self.assertTrue((self.wt / 'wip.md').exists())
        self.assertEqual(self.g('branch', '--show-current', cwd=self.wt), 'claude/task-2')
        self.assertNotIn('claude/task', self.branches())
        self.assertIn('claude/task-2', self.branches())
        self.assertFalse((self.root / '.git/lane-merge/state.json').exists())
        self.assertIn('合并 claude/task（dev.002）收尾', self.g('log', '--format=%s', '-1'))

    def test_lane_switched_before_prepare_merges_branch_ref(self):
        # 交付后、总装准备前车道就换了新分支：按交付分支引用合并，不带进新分支的提交
        delivered = self.g('rev-parse', 'HEAD', cwd=self.wt)
        self.g('switch', '-c', 'claude/task-2', cwd=self.wt)
        (self.wt / 'next.md').write_text('phase 2\n')
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'phase 2', cwd=self.wt)
        (self.wt / 'wip.md').write_text('uncommitted\n')
        self.assertEqual(self.call(), 0, self.last_output)
        self.assertIn('按分支引用', self.last_output)
        self.assertEqual(self.g('rev-parse', 'HEAD^2'), delivered)
        self.assertFalse((self.root / 'next.md').exists())
        self.assertIn('fixture change', (self.root / merge.LOG).read_text())
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)
        self.assertTrue((self.wt / 'wip.md').exists())
        self.assertEqual(self.branches(), ['claude/task-2', 'main'])

    def test_branch_ref_lane_with_synced_slice_runs_full_sync(self):
        # 没有工作树可取同步产物指纹：直接跑完整同步，不传 --from-worktree
        slice_ = self.wt / merge.TOOLS / 'xiyou_slice.json'
        slice_.parent.mkdir(parents=True, exist_ok=True); slice_.write_text('{}\n')
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'slice', cwd=self.wt)
        self.g('switch', '-c', 'claude/task-2', cwd=self.wt)
        calls, real = [], subprocess.run

        def fake(cmd, **kw):
            if cmd[0] == 'git':
                return real(cmd, **kw)
            calls.append(list(map(str, cmd)))
            return subprocess.CompletedProcess(cmd, 0)
        state = merge.plan(self.root, 'task')
        self.assertEqual(state['worktree'], '')
        self.assertTrue(state['refresh'])
        state_file = Path(self.tmp.name) / 'state.json'
        with mock.patch.object(merge.subprocess, 'run', side_effect=fake), \
                mock.patch.object(merge, 'replace_versions', side_effect=RuntimeError('stop')):
            with self.assertRaises(RuntimeError):
                merge.prepare(self.root, dict(state, phase='merged', head=self.g('rev-parse', 'HEAD')), state_file, 'Claude')
        self.assertTrue(calls and calls[0][-1] == '--accept-additions', calls)
        self.assertFalse(any('--from-worktree' in c for c in calls))

    def test_clone_lane_path_in_delivery_feeds_from_worktree(self):
        # scratchpad 里 git clone --shared 的车道不在 git worktree list：按交付单「车道路径」取产物（核对分支头、干净）
        slice_ = self.wt / merge.TOOLS / 'xiyou_slice.json'
        slice_.parent.mkdir(parents=True, exist_ok=True); slice_.write_text('{}\n')
        clone = Path(self.tmp.name) / 'clone-lane'
        receipt = self.wt / self.receipt
        receipt.write_text(receipt.read_text().replace('- 状态：可合并\n', '- 状态：可合并\n- 车道路径：`%s`\n' % clone))
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'slice', cwd=self.wt)
        subprocess.run(['git', 'clone', '-q', '--shared', '-b', 'claude/task', str(self.root), str(clone)], check=True)
        self.g('worktree', 'remove', '--force', str(self.wt))
        calls, real = [], subprocess.run

        def fake(cmd, **kw):
            if cmd[0] == 'git':
                return real(cmd, **kw)
            calls.append(list(map(str, cmd)))
            return subprocess.CompletedProcess(cmd, 0)
        state = merge.plan(self.root, 'task')
        self.assertEqual(state['worktree'], '')
        self.assertEqual(state['syncFrom'], str(clone.resolve()))
        # 开关关掉、clone 不干净：都不用（照旧完整同步）
        with mock.patch.dict(os.environ, {'XIYOU_LANE_PATH': '0'}):
            self.assertEqual(merge.plan(self.root, 'task')['syncFrom'], '')
        (clone / 'wip.md').write_text('x\n')
        self.assertEqual(merge.plan(self.root, 'task')['syncFrom'], '')
        (clone / 'wip.md').unlink()
        state_file = Path(self.tmp.name) / 'state.json'
        with mock.patch.object(merge.subprocess, 'run', side_effect=fake), \
                mock.patch.object(merge, 'replace_versions', side_effect=RuntimeError('stop')):
            with self.assertRaises(RuntimeError):
                merge.prepare(self.root, dict(state, phase='merged', head=self.g('rev-parse', 'HEAD')), state_file, 'Claude')
        self.assertEqual(calls[0][-2:], ['--from-worktree', str(clone.resolve())], calls)
        # 分支头对不上也不用
        self.g('commit', '--allow-empty', '-m', 'later', cwd=clone)
        self.assertEqual(merge.lane_path_from_delivery(self.root, '- 车道路径：%s\n' % clone, state['target']), '')

    def test_lane_new_commit_or_dirty_on_same_branch_keeps_both(self):
        for case in ['commit', 'dirty']:
            with self.subTest(case=case):
                self.tearDown(); self.setUp()
                self.assertEqual(self.call(), 0, self.last_output)
                (self.wt / 'later.md').write_text('later\n')
                if case == 'commit':
                    self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'later', cwd=self.wt)
                self.register()
                self.assertEqual(self.call('--finish'), 0, self.last_output)
                self.assertTrue((self.wt / 'later.md').exists())
                self.assertIn('claude/task', self.branches())
                self.assertIn('仍是该工作树的当前分支', self.last_output)

    def test_active_session_or_lock_keeps_clean_delivery_worktree(self):
        # 哪吒 T2：另一账号会话停在干净的交付工作树里（悟空_62 的 wukong-reach109 曾被误清）：有进程以它为当前目录、
        # 或 git worktree lock 锁住时只提示不删
        for case in ['process', 'lock']:
            with self.subTest(case=case):
                self.tearDown(); self.setUp()
                self.assertEqual(self.call(), 0, self.last_output)
                proc = subprocess.Popen(['sleep', '60'], cwd=self.wt) if case == 'process' else None
                if case == 'lock':
                    self.g('worktree', 'lock', '--reason', 'fixture', str(self.wt))
                try:
                    self.register()
                    self.assertEqual(self.call('--finish'), 0, self.last_output)
                finally:
                    if proc:
                        proc.kill(); proc.wait()
                self.assertTrue(self.wt.exists())
                self.assertIn('claude/task', self.branches())
                self.assertIn('活动会话' if case == 'process' else 'worktree lock', self.last_output)
                self.assertIn('只提示不删', self.last_output)

    def test_board_row_marked_keep_is_not_removed_but_missing_row_is(self):
        # 交接板「正在进行」那行写了「不要删」才留；没提到该工作树／分支不再是保留理由（哪吒_10，磁盘告急，合并后随手删）
        for row in ['', '| 核查 | claude/task（清理时不要删此目录） |']:
            with self.subTest(row=row):
                self.tearDown(); self.setUp()
                self.put(str(merge.BOARD), '# board\n## 正在进行\n' + row + '\n## 待交叉核查\n\n## end\n')
                self.g('add', '.'); self.g('commit', '-m', 'board without lane row')
                self.assertEqual(self.call(), 0, self.last_output)
                self.register()
                self.assertEqual(self.call('--finish'), 0, self.last_output)
                self.assertEqual(self.wt.exists(), bool(row), self.last_output)
                if row:
                    self.assertIn('不要删', self.last_output)
                else:
                    self.assertNotIn('claude/task', self.branches())

    def test_untracked_evidence_merges_by_ref_and_keeps_worktree(self):
        # 沙僧 state-effects-2b：只有核查范围／本地结果下的未跟踪证据时按分支引用合并，工作树与证据都留着
        evidence = [self.wt / '00_项目管理/核查范围/原版/证据.json', self.wt / merge.SUB / '04_验证/本地结果/x.log']
        for f in evidence:
            f.parent.mkdir(parents=True, exist_ok=True); f.write_text('keep')
        self.assertEqual(self.call(), 0, self.last_output)
        self.assertIn('未跟踪证据', self.last_output)
        self.assertFalse((self.root / self.receipt).exists())
        self.assertIn('fixture change', (self.root / merge.LOG).read_text())
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)
        self.assertTrue(all(f.read_text() == 'keep' for f in evidence))
        self.assertIn('claude/task', self.branches())
        self.tearDown(); self.setUp()
        for f in evidence + [self.wt / '00_项目管理/别处.md']:   # 证据目录外还有未跟踪文件：照旧拒收
            f.parent.mkdir(parents=True, exist_ok=True); f.write_text('keep')
        self.assertEqual(self.call(), 1)
        self.assertIn('不干净', self.last_output)

    def test_lane_on_new_branch_without_commits_is_not_removed(self):
        # 新分支还没提交（HEAD 仍是交付提交、干净）：也不能删工作树和新分支。
        self.assertEqual(self.call(), 0, self.last_output)
        self.g('switch', '-c', 'claude/task-2', cwd=self.wt)
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)
        self.assertTrue(self.wt.exists())
        self.assertEqual(self.branches(), ['claude/task-2', 'main'])

    def test_batch_cleans_finished_lane_and_skips_continuing_one(self):
        wt2, checks = self.batch_fixture()
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish', '--batch'), 0, self.last_output)
        self.g('switch', '-c', 'claude/task-2', cwd=self.wt)  # 第一条在批中途接着做
        self.assertEqual(self.call_task('task2'), 0, self.last_output)
        self.register_both()
        self.assertEqual(self.call_task('task2', '--finish'), 0, self.last_output)
        self.assertTrue(self.wt.exists())
        self.assertFalse(wt2.exists())
        self.assertEqual(self.branches(), ['claude/task-2', 'main'])
        self.assertFalse((self.root / '.git/lane-merge/batch.json').exists())

    def args_checker(self):
        """检查.sh 替身：把收到的参数记一行。"""
        log = Path(self.tmp.name) / 'check_args'
        checker = self.root / merge.ENV / '检查.sh'
        checker.write_text('#!/bin/zsh\necho "$*" >> %s\n' % log); checker.chmod(0o755)
        self.g('add', '.'); self.g('commit', '-m', 'args checker')
        self.g('merge', 'main', cwd=self.wt)
        return log

    def test_finish_cloud_passes_flag_and_no_upload_when_no_refresh(self):
        """--finish --affected --cloud：检查.sh 多收 --cloud；本批没带切片／参照刷新时 CHECK_CLOUD_NO_UPLOAD=1。--cloud 不配 --affected。"""
        bare = self.github()
        log = Path(self.tmp.name) / 'check_args'
        checker = self.root / merge.ENV / '检查.sh'
        checker.write_text('#!/bin/zsh\necho "$* upload_skip=${CHECK_CLOUD_NO_UPLOAD:-0}" >> %s\n' % log); checker.chmod(0o755)
        self.g('add', '.'); self.g('commit', '-m', 'args checker')
        self.g('merge', 'main', cwd=self.wt)
        base = self.g('rev-parse', 'main')
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish', '--cloud', '--batch'), 1)
        self.assertIn('--cloud 不配 --batch', self.last_output)
        self.assertEqual(self.call('--finish', '--affected', '--cloud'), 0, self.last_output)
        self.assertEqual(log.read_text().split(), ['--affected', base, '--cloud', 'upload_skip=1'])
        self.assertIn('验证: 选测（基准 ' + base[:9], self.g('log', '-1', '--format=%B', 'main'))  # tools43：原来写成「基准 --cloud」
        self.assertFalse(self.wt.exists())
        self.assertEqual(self.g('rev-parse', 'main', cwd=bare), self.g('rev-parse', 'main'))

    def test_finish_cloud_with_also_hand_edit_checker_sees_uncommitted_edit(self):
        """BK：--finish --affected --cloud --also：手改在检查.sh 运行时还是未提交（检查.sh 据此做临时快照提交给云端测，见 测试选测.py），
        通过后手改进收尾提交；不另起提交、不动 main 历史。"""
        self.github()
        log = Path(self.tmp.name) / 'dirty_at_check'
        checker = self.root / merge.ENV / '检查.sh'
        checker.write_text('#!/bin/zsh\ngit -C %s -c core.quotepath=off status --porcelain --untracked-files=no >> %s\n' % (self.root, log)); checker.chmod(0o755)
        self.g('add', '.'); self.g('commit', '-m', 'dirty checker')
        self.g('merge', 'main', cwd=self.wt)
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        hand = merge.PROJECT / 'modes/手改测试.gd'
        (self.root / hand).write_text('# 总装收尾手改\n')
        self.g('add', '-N', '--', str(hand))
        merge_commit = self.g('rev-parse', 'HEAD')
        self.assertEqual(self.call('--finish', '--affected', '--cloud', '--also', str(hand)), 0, self.last_output)
        self.assertIn(str(hand), log.read_text())                             # 检查.sh 运行时手改还没提交
        self.assertEqual(self.g('rev-parse', 'main~1'), merge_commit)          # 收尾提交直接接在合并提交上
        self.assertIn(str(hand), self.g('-c', 'core.quotepath=off', 'show', '--name-only', '--format=', 'main'))

    def test_finish_cloud_adopts_snapshot_result_and_marks_hand_patch(self):
        """BK2：检查.sh --cloud 留了快照提交号时，收尾提交后把云端结果过户给它（云端选测.py adopt <快照> HEAD），
        手补过代码就带「手补已验: 快照 …」尾注；便条用完删掉。过户失败只提示，不挡收尾。"""
        self.github()
        calls = Path(self.tmp.name) / 'adopt_calls'
        stub = Path(self.tmp.name) / 'cloud_stub.py'
        stub.write_text('import sys, subprocess\nopen(%r, "a").write(" ".join(sys.argv[1:]) + "\\n")\nsys.exit(int(open(%r + ".rc").read()) if sys.argv[1] == "adopt" else 0)\n' % (str(calls), str(calls)))
        Path(str(calls) + '.rc').write_text('0')
        os.environ['XIYOU_CLOUD_SCRIPT'] = str(stub)
        self.addCleanup(os.environ.pop, 'XIYOU_CLOUD_SCRIPT', None)
        checker = self.root / merge.ENV / '检查.sh'
        checker.write_text('#!/bin/zsh\necho deadbeefdeadbeefdeadbeefdeadbeefdeadbeef > "$(git rev-parse --path-format=absolute --git-dir)/xiyou_cloud_snapshot"\n'); checker.chmod(0o755)
        self.g('add', '.'); self.g('commit', '-m', 'snapshot checker')
        self.g('merge', 'main', cwd=self.wt)
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        hand = merge.PROJECT / 'modes/手改测试.gd'
        (self.root / hand).write_text('# 总装收尾手改\n')
        self.g('add', '-N', '--', str(hand))
        self.assertEqual(self.call('--finish', '--affected', '--cloud', '--also', str(hand)), 0, self.last_output)
        body = self.g('log', '-1', '--format=%B', 'main')
        self.assertIn('手补已验: 快照 deadbeefd', body)
        # 手补已验的收尾提交推送后照常立锚点（tools77）
        self.assertEqual(calls.read_text().split(), ['adopt', 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeef', 'HEAD',
                                                     'trust', self.g('rev-parse', 'main'), '--reason', '合并推送后自动'])
        self.assertFalse((self.root / '.git/xiyou_cloud_snapshot').exists())

    def test_finish_cloud_without_affected_is_full_run_in_cloud(self):
        """tools73：--finish --cloud 不加 --affected＝整轮在云端（检查.sh --oracle --cloud，不带 --affected），尾注「验证: 全量（云端）」。"""
        self.github()
        log = Path(self.tmp.name) / 'check_args'
        checker = self.root / merge.ENV / '检查.sh'
        checker.write_text('#!/bin/zsh\necho "$*" >> %s\n' % log); checker.chmod(0o755)
        self.g('add', '.'); self.g('commit', '-m', 'args checker')
        self.g('merge', 'main', cwd=self.wt)
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish', '--cloud'), 0, self.last_output)
        self.assertEqual(log.read_text().split(), ['--cloud'])
        self.assertIn('验证: 全量（云端）', self.g('log', '-1', '--format=%B', 'main'))

    def test_finish_cloud_failure_keeps_lane_and_does_not_push(self):
        """云端判失败（检查.sh 非零，覆盖通过以外的失败、超时、不可用）：保留现场，不提交收尾、不清理、不推送。"""
        bare = self.github()
        checker = self.root / merge.ENV / '检查.sh'
        checker.write_text('#!/bin/zsh\nexit 1\n'); checker.chmod(0o755)
        self.g('add', '.'); self.g('commit', '-m', 'failing checker')
        self.g('merge', 'main', cwd=self.wt)
        pushed = self.g('rev-parse', 'main', cwd=bare)
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertNotEqual(self.call('--finish', '--affected', '--cloud'), 0)
        self.assertTrue(self.wt.exists())
        self.assertEqual(self.g('rev-parse', 'main', cwd=bare), pushed)

    def gate_fixture(self, gate_rc):
        """检查.sh 替身记一行；工具回归.py 替身按 gate_rc 退出并留一行，用来看顺序。"""
        order = Path(self.tmp.name) / 'order'
        checker = self.root / merge.ENV / '检查.sh'
        checker.write_text('#!/bin/zsh\necho "check $*" >> %s\n' % order); checker.chmod(0o755)
        (self.root / merge.ENV / '工具回归.py').write_text('open(%r, "a").write("gate\\n")\nraise SystemExit(%d)\n' % (str(order), gate_rc))
        self.g('add', '.'); self.g('commit', '-m', 'gate fixture')
        self.g('merge', 'main', cwd=self.wt)
        return order

    def test_finish_affected_runs_tool_gate_before_checker(self):
        """tools65：--finish --affected（含 --cloud）在开选测前先跑 工具回归.py，过了才跑 检查.sh。"""
        self.github()
        order = self.gate_fixture(0)
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish', '--affected', '--cloud'), 0, self.last_output)
        self.assertEqual([l.split()[0] for l in order.read_text().splitlines()], ['gate', 'check'])

    def test_finish_affected_stops_early_when_tool_gate_fails(self):
        """工具快速回归失败：不开选测（不耗云端额度）、保留现场、不提交收尾、不清理。"""
        bare = self.github()
        order = self.gate_fixture(1)
        pushed = self.g('rev-parse', 'main', cwd=bare)
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertNotEqual(self.call('--finish', '--affected', '--cloud'), 0)
        self.assertEqual(order.read_text().split(), ['gate'])             # 检查.sh 一次都没跑
        self.assertIn('工具快速回归没过', self.last_output)
        self.assertTrue(self.wt.exists())
        self.assertEqual(self.g('rev-parse', 'main', cwd=bare), pushed)

    def test_tool_gate_not_run_for_full_check_and_can_be_switched_off(self):
        """全量（不加 --affected）检查.sh 自己含工具回归，不重复跑；XIYOU_TOOL_GATE=0 可关。"""
        order = self.gate_fixture(1)                                       # 门禁会失败：被跑到就整条失败
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)
        self.assertEqual([l.split()[0] for l in order.read_text().splitlines()], ['check'])

    def test_tool_gate_switch_off(self):
        order = self.gate_fixture(1)
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        with mock.patch.dict(os.environ, {'XIYOU_TOOL_GATE': '0'}):
            self.assertEqual(self.call('--finish', '--affected'), 0, self.last_output)
        self.assertEqual([l.split()[0] for l in order.read_text().splitlines()], ['check'])

    def test_cloud_env_uploads_only_when_a_lane_refreshed_reference_or_slice(self):
        self.assertEqual(merge.cloud_env({'refresh': False}, {})['CHECK_CLOUD_NO_UPLOAD'], '1')
        self.assertNotEqual(merge.cloud_env({'refresh': False}, {'refresh': True}).get('CHECK_CLOUD_NO_UPLOAD'), '1')

    def test_finish_affected_uses_premerge_main_and_marks_commit(self):
        bare = self.github()
        log = self.args_checker()
        base = self.g('rev-parse', 'main')
        self.assertEqual(self.call('--affected'), 1)  # 只配 --finish
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish', '--batch', '--affected'), 1)
        self.assertEqual(self.call('--finish', '--affected'), 0, self.last_output)
        self.assertEqual(log.read_text().split(), ['--affected', base])
        body = self.g('log', '-1', '--format=%B')
        self.assertIn('验证: 选测（基准 ' + base[:9], body)
        self.assertFalse(self.wt.exists())
        self.assertEqual(self.g('rev-parse', 'main', cwd=bare), self.g('rev-parse', 'main'))

    def test_finish_affected_records_reused_lane_results_in_trailer(self):
        """tools43②：检查.sh 里 沿用车道.py 写的说明进收尾尾注「沿用:」；检查前先删旧说明，没写就不带。"""
        log = Path(self.tmp.name) / 'check_args'
        note = Path(self.g('rev-parse', '--path-format=absolute', '--git-dir')) / 'xiyou_reuse_note.txt'
        checker = self.root / merge.ENV / '检查.sh'
        checker.write_text('#!/bin/zsh\necho "$*" >> %s\n[[ -n $FAKE_NOTE ]] && print -r -- "$FAKE_NOTE" > %s\nexit 0\n' % (log, note))
        checker.chmod(0o755)
        self.g('add', '.'); self.g('commit', '-m', 'note checker')
        self.g('merge', 'main', cwd=self.wt)
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        os.environ['FAKE_NOTE'] = '沿用 abc123456（本机）2 个：xiyou_a、xiyou_b'
        try:
            self.assertEqual(self.call('--finish', '--affected'), 0, self.last_output)
        finally:
            del os.environ['FAKE_NOTE']
        self.assertIn('\n沿用: 沿用 abc123456（本机）2 个：xiyou_a、xiyou_b', self.g('log', '-1', '--format=%B'))

    def test_finish_affected_ignores_stale_reuse_note(self):
        log = self.args_checker()
        note = Path(self.g('rev-parse', '--path-format=absolute', '--git-dir')) / 'xiyou_reuse_note.txt'
        note.write_text('沿用 old（本机）1 个：stale\n')
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish', '--affected'), 0, self.last_output)
        self.assertNotIn('沿用:', self.g('log', '-1', '--format=%B'))

    def test_batch_final_affected_covers_whole_batch(self):
        wt2, _ = self.batch_fixture()
        log = Path(self.tmp.name) / 'check_args'
        checker = self.root / merge.ENV / '检查.sh'
        checker.write_text('#!/bin/zsh\necho "$*" >> %s\n' % log); checker.chmod(0o755)
        self.g('add', '.'); self.g('commit', '-m', 'args checker')
        base = self.g('rev-parse', 'main')
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish', '--batch'), 0, self.last_output)
        self.assertEqual(self.call_task('task2'), 0, self.last_output)
        self.register_both()
        self.assertEqual(self.call_task('task2', '--finish', '--affected'), 0, self.last_output)
        self.assertEqual(log.read_text().split(), ['--affected', base])
        self.assertFalse(wt2.exists())
        self.assertFalse(self.wt.exists())

    def test_tianqi_check_cmd_oracle_only_on_legacy_switch_or_refresh(self):
        """天启篇检查模式（11-14）：合并检查默认不带 --oracle；XIYOU_LEGACY_SYNC=1、XIYOU_MERGE_ORACLE=1 或本批有 refresh 车道才带。"""
        plain = [merge.ENV / '检查.sh']
        self.assertEqual(merge.check_cmd({'refresh': False}, {'refresh': False}), plain)
        self.assertEqual(merge.check_cmd(), plain)
        self.assertEqual(merge.check_cmd({'refresh': False}, {'refresh': True}), plain + ['--oracle'])
        for key in ('XIYOU_LEGACY_SYNC', 'XIYOU_MERGE_ORACLE'):
            with mock.patch.dict(os.environ, {key: '1'}):
                self.assertEqual(merge.check_cmd({'refresh': False}), plain + ['--oracle'])

    def test_tianqi_merge_sync_mode_switches(self):
        with mock.patch.dict(os.environ, {'XIYOU_MERGE_SYNC': ''}):
            self.assertEqual(merge.merge_sync_mode(), 'stop')
            with mock.patch.dict(os.environ, {'XIYOU_LEGACY_SYNC': '1'}):
                self.assertEqual(merge.merge_sync_mode(), 'run')
        for value, mode in (('1', 'run'), ('skip', 'skip'), ('0', 'stop'), ('yes', 'stop')):
            with mock.patch.dict(os.environ, {'XIYOU_MERGE_SYNC': value}):
                self.assertEqual(merge.merge_sync_mode(), mode)

    def test_tianqi_slice_lane_stops_before_sync_then_skip_resumes(self):
        """改了切片的车道：天启篇默认合并停在同步前（不自动跑 同步正式西游.py），XIYOU_MERGE_SYNC=skip 重跑接着合、不调同步。"""
        slice_file = self.wt / merge.TOOLS / 'xiyou_slice.json'
        slice_file.parent.mkdir(parents=True, exist_ok=True); slice_file.write_text('{"maps": []}\n')
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'slice', cwd=self.wt)
        with mock.patch.dict(os.environ, {'XIYOU_MERGE_SYNC': ''}):
            self.assertEqual(self.call(), 1)
        self.assertIn('天启篇默认不自动同步', self.last_output)
        self.assertIn('XIYOU_MERGE_SYNC=skip', self.last_output)
        state = json.loads((self.root / '.git/lane-merge/state.json').read_text())
        self.assertEqual(state['phase'], 'merged')
        self.assertNotIn('syncSince', state)
        # main 上没有 同步正式西游.py：真去调同步就会失败，返回 0 说明 skip 没碰同步
        with mock.patch.dict(os.environ, {'XIYOU_MERGE_SYNC': 'skip'}):
            self.assertEqual(self.call(), 0, self.last_output)
        self.assertIn('按总装决定不同步', self.last_output)

    def test_tianqi_legacy_switch_restores_oracle_in_merge_check(self):
        log = self.args_checker()
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        with mock.patch.dict(os.environ, {'XIYOU_LEGACY_SYNC': '1'}):
            self.assertEqual(self.call('--finish'), 0, self.last_output)
        self.assertEqual(log.read_text().split(), ['--oracle'])

    def test_finish_without_affected_runs_full_check(self):
        log = self.args_checker()
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)
        self.assertEqual(log.read_text().split(), [])  # 天启篇默认（11-14）：合并检查不带 --oracle
        body = self.g('log', '-1', '--format=%B')
        self.assertIn('验证: 全量', body)             # tools60（审查 37 P3）：全量 finish 也写尾注，云端选测.py 的基准认它
        self.assertNotIn('验证: 选测', body)
        self.assertNotIn('手补:', body)

    def close(self, *args, **env):
        result = subprocess.run([sys.executable, str(HERE / '合并车道.py'), '--root', str(self.root), '--close-batch', *args],
                                capture_output=True, text=True, env=dict(os.environ, **env))
        self.last_output = result.stdout + result.stderr
        return result.returncode

    def batch_two(self):
        wt2, checks = self.batch_fixture()
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish', '--batch'), 0, self.last_output)
        self.assertEqual(self.call_task('task2'), 0, self.last_output)
        self.register_both()
        self.assertEqual(self.call_task('task2', '--finish', '--batch'), 0, self.last_output)
        return wt2, checks

    def test_close_batch_checks_once_cleans_and_pushes(self):
        bare = self.github()
        self.assertEqual(self.close(), 1)  # 没有攒着的批
        base = self.g('rev-parse', 'main')
        wt2, checks = self.batch_two()
        self.assertFalse(checks.exists())
        self.assertEqual(self.close('--batch'), 1)
        self.assertEqual(self.close(), 0, self.last_output)
        self.assertEqual(checks.read_text().split(), ['run'])
        self.assertFalse(self.wt.exists()); self.assertFalse(wt2.exists())
        self.assertFalse((self.root / '.git/lane-merge/batch.json').exists())
        self.assertIn('本批 2 条收口', self.last_output)
        self.assertEqual(self.g('rev-parse', 'main', cwd=bare), self.g('rev-parse', 'main'))
        # 收口检查通过的就是 HEAD 本身（收口前工作区干净），推送后照样立锚点（tools78；tools77 时这里不立）
        self.assertEqual(self.cloud_lines(), ['trust %s --reason 收口推送后自动' % self.g('rev-parse', 'main')])
        self.assertIn('立云端锚点（收口推送后自动）', self.last_output)
        self.assertEqual(self.close(), 1)  # 已收口
        self.assertTrue(base)

    def test_close_batch_without_push_does_not_anchor(self):
        """收口没推出去（无 github 远端）就不立；收口检查失败更不立（tools78）。"""
        self.cloud_stub()
        wt2, checks = self.batch_two()
        self.assertEqual(self.close(CHECK_RC='1'), 1)
        self.assertEqual(self.close(), 0, self.last_output)
        self.assertIn('无 github 远端', self.last_output)
        self.assertEqual(self.cloud_lines(), [])

    def lane_board(self, extra_rows=''):
        """交接板写成真交接板的样子：「需要用户决定」有 O 行、待核查有表头；正在进行登记两条车道（清理时认得出）。"""
        self.put(str(merge.BOARD), '# board\n## 正在进行\n| claude/task |\n| D | `lane2` |\n%s\n## 需要用户决定\n\n- O-001 旧项（默认保留）\n- O-118 最后一项（默认保留）\n- 别的决定\n\n'
                 '## 待交叉核查\n\n| 提交 | 执行者 | 内容 | 核查者 |\n| --- | --- | --- | --- |\n| old/branch | cc | 旧 | 待审查 |\n## end\n' % extra_rows)
        self.g('add', '.'); self.g('commit', '-m', 'board')

    def tool(self, *args):
        result = subprocess.run([sys.executable, str(HERE / '合并车道.py'), '--root', str(self.root), *args], capture_output=True, text=True)
        self.last_output = result.stdout + result.stderr
        return result.returncode

    def test_lane_one_step_prepares_fills_board_and_batches(self):
        """--lane：准备→交接板补新优化的「需要用户决定」行（插在最后一条 O 行后）与待核查首行→--finish --batch（tools78，原总装 lane.sh＋addrow.py）。"""
        tok = 'O-' + '待定'
        self.realistic_checker()
        self.registry('| O-001 | 旧项 | a | b | c | d | e | f |\n| O-118 | 最后一项 | a | b | c | d | e | f |')
        self.lane_board()
        self.g('merge', 'main', cwd=self.wt)
        row = '| %s | 甲项 | 问题 | 做法 | 理由 | 回退 | 车道 | 待用户决定 |' % tok
        self.sheet_with('\n## 优化登记草稿\n\n| 编号 | 项目 | 原版问题 | 重制做法 | 理由 | 回退 | 提出 | 状态 |\n| --- | --- | --- | --- | --- | --- | --- | --- |\n' + row + '\n')
        before = self.g('rev-parse', 'main')
        self.assertEqual(self.tool('--lane', 'task', '--who', 'cc（哪吒）', '--desc', 'CK：一步合'), 0, self.last_output)
        board = (self.root / merge.BOARD).read_text().split('\n')
        i = board.index('- O-118 最后一项（默认保留）')
        self.assertEqual(board[i + 1], '- O-119 甲项（默认保留，重制完成后由用户逐条决定）')
        j = board.index('| --- | --- | --- | --- |')
        self.assertEqual(board[j + 1], '| claude/task | cc（哪吒） | CK：一步合 | 待审查 |')
        self.assertEqual(board[j + 2], '| old/branch | cc | 旧 | 待审查 |')
        self.assertFalse((self.root / '.git/lane-merge/state.json').exists())
        self.assertEqual([x['task'] for x in json.loads((self.root / '.git/lane-merge/batch.json').read_text())], ['task'])
        self.assertIn('收尾', self.g('log', '-1', '--format=%s', 'main'))
        self.assertNotEqual(self.g('rev-parse', 'main'), before)
        self.assertFalse(merge.dirty(self.root))
        self.assertTrue(self.wt.exists())                  # --batch：工作树等收口再清

    def test_lane_rerun_after_prepare_does_not_duplicate_rows(self):
        """准备过了（如上次 --finish --batch 没过）重跑同一条 --lane：不重复准备、交接板不重插。"""
        self.lane_board()
        self.g('merge', 'main', cwd=self.wt)
        self.assertEqual(self.call(), 0, self.last_output)               # 已准备
        state = json.loads((self.root / '.git/lane-merge/state.json').read_text())
        merge.board_add(self.root, state, 'cc（哪吒）', '内容')            # 上次已补过
        self.assertEqual(self.tool('--lane', 'task', '--who', 'cc（哪吒）', '--desc', '内容'), 0, self.last_output)
        self.assertEqual((self.root / merge.BOARD).read_text().count('| claude/task | cc（哪吒） | 内容 | 待审查 |'), 1)
        self.assertEqual(self.g('log', '-1', '--format=%B', 'main').count('核查:'), 1)

    def test_new_placeholders_counts_only_lines_new_since_base(self):
        tok = 'O-' + '待定'
        self.put(str(merge.PROJECT / 'modes/旧.gd'), '# 旧 %s 原有\n' % tok)
        self.g('add', '.'); self.g('commit', '-m', 'old placeholder')
        base = self.g('rev-parse', 'HEAD')
        self.assertEqual(merge.new_placeholders(self.root, base), [])
        self.put(str(merge.PROJECT / 'modes/新.gd'), '# 新 %s 没换号\n' % tok)
        self.g('add', '.')
        self.assertEqual(merge.new_placeholders(self.root, base), ['# 新 %s 没换号' % tok])

    def test_lane_passes_registered_named_placeholder_in_code(self):
        """tools-merge-args4：代码里新冒出来的「O-待定·名字」，优化登记已有同名行就放行（与交付单检查同一规则）；
        登记里没有的、不带名字的照旧拦；本批另有不带名字的草稿号时，带名字的不被换掉前半。"""
        tok = 'O-' + '待定'
        self.lane_board()
        self.g('merge', 'main', cwd=self.wt)
        self.assertEqual(self.call(), 0, self.last_output)
        reg = self.root / merge.OPT_REGISTRY
        reg.parent.mkdir(parents=True, exist_ok=True)
        reg.write_text('# 优化登记\n\n| 编号 | 项目 |\n| --- | --- |\n| %s·升级文字 | 位置 |\n' % tok)
        self.put(str(merge.PROJECT / 'modes/升级.gd'), '# %s·升级文字：开关\n' % tok)
        self.put(str(merge.PROJECT / 'modes/漏.gd'), '# %s·别的名字\n' % tok)
        self.assertEqual(self.tool('--lane', 'task', '--who', 'cc', '--desc', 'x'), 1)
        self.assertIn('别的名字', self.last_output)
        self.assertIn('放行（优化登记已有同名行）', self.last_output)
        self.assertNotIn('# %s·升级文字' % tok, self.last_output.split('留了没换号')[-1])
        (self.root / merge.PROJECT / 'modes/漏.gd').unlink()
        self.tool('--lane', 'task', '--who', 'cc', '--desc', 'x')                          # 只剩登记过的：不再停在占位检查
        self.assertNotIn('留了没换号', self.last_output)
        self.assertIn('放行（优化登记已有同名行）', self.last_output)
        state = {'optNumbers': {tok: 'O-236'}}
        self.assertEqual(merge.substitute_opt('a %s b %s·升级文字' % (tok, tok), state), 'a O-236 b %s·升级文字' % tok)
        self.assertEqual(merge.orphan_tokens('x %s·升级文字 y' % tok, set()), [])
        self.assertEqual(merge.orphan_tokens('x %s y' % tok, set()), [tok])

    def test_lane_numbers_newly_registered_named_placeholders(self):
        """审查 60 P3-1／P3-2：本次合并新登记的「O-待定·名字」行（名字可带空格）发正式号，首格、代码、交接板一起换；
        早先就在登记里的具名行只列出来不动。"""
        tok = 'O-' + '待定'
        self.realistic_checker()
        self.lane_board()
        self.registry('| O-118 | 最后一项 | a | b | c | d | e | f |\n| %s·旧名字 | 旧 | a | b | c | d | e | 待分配 |' % tok)
        reg = self.wt / merge.OPT_REGISTRY
        reg.write_text(reg.read_text().rstrip('\n') + '\n| %s·Sv 先清再解析 | 甲项 | a | b | c | `XFoo.FIX = false` | e | 待用户确认 |\n' % tok)
        code = self.wt / merge.PROJECT / 'modes/sv.gd'
        code.write_text('## %s·Sv 先清再解析：回退开关\nstatic var FIX := true\n' % tok)
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'named opt', cwd=self.wt)
        self.assertEqual(self.tool('--lane', 'task', '--who', 'cc', '--desc', 'x'), 0, self.last_output)
        self.assertIn('具名占位发号：%s·Sv 先清再解析 → O-119' % tok, self.last_output)
        self.assertIn('早先登记、没发号的具名占位（旧名字）', self.last_output)
        text = (self.root / merge.OPT_REGISTRY).read_text()
        self.assertIn('| O-119 | 甲项 |', text)
        self.assertIn('| %s·旧名字 |' % tok, text)
        self.assertEqual((self.root / merge.PROJECT / 'modes/sv.gd').read_text().split('\n')[0], '## O-119：回退开关')
        self.assertIn('- O-119 甲项（默认保留，重制完成后由用户逐条决定）', (self.root / merge.BOARD).read_text())
        self.assertFalse(merge.dirty(self.root))
        # 名字只对上一半（空格前）：照拦，并说明要逐字同名
        self.assertEqual(merge.unregistered_named('x %s·Sv 别的' % tok, '| %s·Sv 先清再解析 | a |' % tok), ['%s·Sv' % tok])
        self.assertTrue(merge.opt_tokens_registered('x %s·Sv 先清再解析。' % tok, '| %s·Sv 先清再解析 | a |' % tok))

    def test_number_named_all_also_numbers_old_rows(self):
        tok = 'O-' + '待定'
        self.registry('| O-118 | 最后一项 | a | b | c | d | e | f |\n| %s·旧名字 | 旧 | a | b | c | d | e | 待分配 |' % tok)
        self.put(str(merge.PROJECT / 'modes/旧.gd'), '# %s·旧名字\n' % tok)
        self.g('add', '.'); self.g('commit', '-m', 'old code')
        base = self.g('rev-parse', 'HEAD')
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(merge.number_named(self.root, base), ([], []))
            with mock.patch.dict(os.environ, {'XIYOU_NUMBER_NAMED': 'all'}):
                added, changed = merge.number_named(self.root, base)
        self.assertEqual(added, [('O-119', '旧')])
        self.assertEqual((self.root / merge.PROJECT / 'modes/旧.gd').read_text(), '# O-119\n')
        self.assertIn(str(merge.OPT_REGISTRY), changed)

    def test_number_named_starts_above_all_used_numbers_and_respects_name_boundaries(self):
        """审查 62：①起点与草稿发号同口径（变更记录、全树已用的号都算），不撞号；②变更记录里的同名占位也换，
        按完整名字边界换：名字互为前缀的另一条未发号占位、「名字的说明」这种连着写的都不动。"""
        tok = 'O-' + '待定'
        self.registry('| O-118 | 最后一项 | a | b | c | d | e | f |\n| %s·AB | 旧 | a | b | c | d | e | 待分配 |' % tok)
        self.put(str(merge.LOG), '# log\n\n- 早先手编的 O-150\n- 新的 %s·A。\n' % tok)
        self.put(str(merge.PROJECT / 'modes/x.gd'), '# O-160 只写在代码里的号\n')
        self.g('add', '.'); self.g('commit', '-m', 'used numbers')
        base = self.g('rev-parse', 'HEAD')
        reg = self.root / merge.OPT_REGISTRY
        reg.write_text(reg.read_text().rstrip('\n') + '\n| %s·A | 甲 | a | b | c | d | e | 待用户确认 |\n' % tok)
        self.put(str(merge.PROJECT / 'modes/a.gd'), '# %s·AB 与 %s·A：开关；%s·A的说明\n' % (tok, tok, tok))
        self.g('add', '.'); self.g('commit', '-m', 'lane row')
        with contextlib.redirect_stdout(io.StringIO()):
            added, changed = merge.number_named(self.root, base)
        self.assertEqual(added, [('O-161', '甲')])                      # 不是 O-119：变更记录 O-150、代码 O-160 都算
        self.assertEqual((self.root / merge.PROJECT / 'modes/a.gd').read_text(), '# %s·AB 与 O-161：开关；%s·A的说明\n' % (tok, tok))
        self.assertIn('- 新的 O-161。', (self.root / merge.LOG).read_text())
        self.assertIn('| %s·AB |' % tok, reg.read_text())
        self.assertIn(str(merge.LOG), changed)

    def test_named_number_and_dev_placeholder_in_same_file_survive_finish_and_rerun(self):
        """审查 63 P2-1：同一文件既有开发编号占位又有「O-待定·名字」（含优化登记行写了开发编号占位）时，准备阶段已记下 versionEdits.after，
        发号再改它，--finish 的 validate_version_edits 原来报「还有其它改动」停下、重跑照停。现在发号后更新那份摘要；
        中途停下重跑同一条 --lane 照计划接着做、不重复记交接板行。"""
        tok, dev = 'O-' + '待定', merge.VERSION_MARKER
        self.realistic_checker()
        self.lane_board()
        self.registry('| O-118 | 最后一项 | a | b | c | d | e | f |\n| %s·旧 | 旧 | a | b | c | d | e | 待分配 |' % tok)
        reg = self.wt / merge.OPT_REGISTRY
        reg.write_text(reg.read_text().rstrip('\n') + '\n| %s·双占位 | 甲项 | a | b | c | `XFoo.FIX = false` | %s | 待用户确认 |\n' % (tok, dev))
        doc = self.wt / merge.SUB / '00_设计/说明.md'
        doc.parent.mkdir(parents=True, exist_ok=True)
        doc.write_text('# 说明\n%s 起：%s·双占位 开关；另一条 %s·旧 不动\n' % (dev, tok, tok))
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'both placeholders', cwd=self.wt)
        real_main, calls = merge.main, []
        def stop_first_finish(argv):
            calls.append(argv)
            if '--finish' in argv and sum('--finish' in c for c in calls) == 1:
                return 1                                  # 模拟收尾中途停下
            return real_main(argv)
        with mock.patch.object(merge, 'main', side_effect=stop_first_finish), contextlib.redirect_stdout(io.StringIO()), \
             contextlib.redirect_stderr(io.StringIO()):
            with self.assertRaisesRegex(RuntimeError, 'finish --batch 没过'):
                merge.lane_one(self.root, 'task', None, 'cc', 'x', 'cc')
            merge.lane_one(self.root, 'task', None, 'cc', 'x', 'cc')       # 重跑同一条：照计划接着做
        text = (self.root / merge.OPT_REGISTRY).read_text()
        self.assertIn('| O-119 | 甲项 |', text)
        self.assertNotIn(dev, text)
        self.assertNotIn(dev, (self.root / merge.SUB / '00_设计/说明.md').read_text())
        self.assertIn('O-119 开关；另一条 %s·旧 不动' % tok, (self.root / merge.SUB / '00_设计/说明.md').read_text())
        self.assertEqual((self.root / merge.BOARD).read_text().count('- O-119 甲项'), 1)
        self.assertFalse((self.root / '.git/lane-merge/state.json').exists())
        self.assertFalse(merge.dirty(self.root))

    def test_lane_stops_on_new_placeholder_and_keeps_board(self):
        tok = 'O-' + '待定'
        self.lane_board()
        self.g('merge', 'main', cwd=self.wt)
        self.assertEqual(self.call(), 0, self.last_output)
        self.put(str(merge.PROJECT / 'modes/漏.gd'), '# %s 漏换\n' % tok)        # 模拟准备后工程里还留着没换号的占位
        board = (self.root / merge.BOARD).read_text()
        self.assertEqual(self.tool('--lane', 'task', '--who', 'cc', '--desc', 'x'), 1)
        self.assertIn('留了没换号的 ' + tok, self.last_output)
        self.assertEqual((self.root / merge.BOARD).read_text(), board)
        self.assertTrue((self.root / '.git/lane-merge/state.json').exists())

    def test_queue_rerun_skips_lanes_already_in_batch(self):
        """--queue 中途停下（第二条没过）后重跑同一条：已攒进本批的第一条跳过，接着合第二条再收口。"""
        self.cloud_stub()
        wt2, checks = self.batch_fixture()
        self.lane_board()
        self.g('merge', 'main', cwd=self.wt)                          # 第二条不合 main：准备时交接板冲突前先看第一条
        self.assertEqual(self.tool('--lane', 'task', '--who', 'cc', '--desc', '第一条'), 0, self.last_output)
        self.g('merge', 'main', cwd=wt2)
        self.assertEqual(self.tool('--queue', 'task,task2=claude/task2', '--who', 'cc', '--desc', '第一条', '--desc', '第二条'), 0, self.last_output)
        self.assertIn('task 已在本批，跳过', self.last_output)
        self.assertIn('本批 2 条收口', self.last_output)
        self.assertEqual((self.root / merge.BOARD).read_text().count('| claude/task | cc | 第一条 | 待审查 |'), 1)

    def test_lane_and_queue_argument_errors(self):
        self.assertEqual(self.tool('--lane', 'task', '--desc', 'x'), 1)
        self.assertIn('--lane 要各给一个 --who、--desc', self.last_output)
        self.assertEqual(self.tool('--lane', 'task', '--who', 'a|b', '--desc', 'x'), 1)
        self.assertIn('不能有「|」', self.last_output)
        self.assertEqual(self.tool('--lane', 'task', '--who', 'a', '--desc', 'x', '--finish'), 1)
        self.assertEqual(self.tool('--queue', 'task,task2', '--who', 'a', '--desc', 'x', '--desc', 'y', '--desc', 'z'), 1)
        self.assertIn('--desc 要给 1 个或 2 个', self.last_output)
        self.assertEqual(self.tool('--queue', 'task', '--branch', 'claude/task', '--who', 'a', '--desc', 'x'), 1)
        self.assertFalse((self.root / '.git/lane-merge/state.json').exists())

    def test_queue_who_desc_split_on_ascii_comma(self):
        """三十一 11-07：--who "a,b" 一个值被当成一条，几行待核查写成同一串。--who 按英文逗号拆、--desc 按「｜」拆，段数要等于条数；
        审查 57 P3-1：全队同用的 --desc 里英文逗号数碰巧等于条数−1 时原来会被悄悄拆开，现在 --desc 不按逗号拆。"""
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(merge.queue_items('a,b=cc/b', [], ['cc（哪吒）, cc（八戒）'], ['甲：x｜乙：y']),
                             [('a', None, 'cc（哪吒）', '甲：x'), ('b', 'cc/b', 'cc（八戒）', '乙：y')])
        self.assertEqual(merge.queue_items('a,b', [], ['cc'], ['同一句, 带逗号']), [('a', None, 'cc', '同一句, 带逗号'), ('b', None, 'cc', '同一句, 带逗号')])
        self.assertEqual(merge.queue_items('a', [], ['x,y'], ['d｜e']), [('a', None, 'x,y', 'd｜e')])   # 只一条：原样
        for who, desc in [('x,y,z', 'd'), ('x,', 'd'), ('x', 'd｜e｜f')]:
            with self.assertRaisesRegex(RuntimeError, '对不上'):
                merge.queue_items('a,b', [], [who], [desc])

    def test_queue_rejects_per_lane_flags_and_lane_passes_them_on(self):
        """--queue 原来收了 --also 不报错也不转；现在拒绝并指路。--lane 把 --also 等转给准备与收尾那两步。"""
        for extra in (['--also', 'x.md'], ['--accept-changes', 'a.json'], ['--accept-doc-edits']):
            self.assertEqual(self.tool('--queue', 'task,task2', '--who', 'a', '--desc', 'x', *extra), 1)
            self.assertIn('只对一条', self.last_output)
        self.assertEqual(self.tool('task', '--who', 'a'), 1)
        self.assertIn('只配 --lane／--queue', self.last_output)
        calls, folder = [], self.root / '.git/lane-merge'
        def fake(argv):
            calls.append(argv)
            folder.mkdir(exist_ok=True)
            (folder / 'state.json').write_text(json.dumps({'task': 'task', 'phase': 'prepared', 'base': 'HEAD', 'branch': 'claude/task'}))
            return 0
        with mock.patch.object(merge, 'main', side_effect=fake), mock.patch.object(merge, 'new_placeholders', return_value=[]), \
             mock.patch.object(merge, 'board_add'):
            merge.lane_one(self.root, 'task', None, 'cc', 'x', 'cc', ['--also', 'a.gd', '--no-parse-check'], ['--also', 'a.gd'])
        self.assertEqual(calls[0][-3:], ['--also', 'a.gd', '--no-parse-check'])
        self.assertEqual(calls[1][-4:], ['--finish', '--batch', '--also', 'a.gd'])

    def test_queue_merges_in_order_then_closes_and_anchors(self):
        """--queue a,b：逐条 --lane，最后自动 --close-batch（一次检查、清理、推送、立锚点）。"""
        bare = self.github()
        wt2, checks = self.batch_fixture()
        self.lane_board()
        self.g('merge', 'main', cwd=self.wt); self.g('merge', 'main', cwd=wt2)
        self.assertEqual(self.tool('--queue', 'task,task2=claude/task2', '--who', 'cc（哪吒）', '--desc', '第一条', '--desc', '第二条'), 0, self.last_output)
        board = (self.root / merge.BOARD).read_text().split('\n')
        j = board.index('| --- | --- | --- | --- |')
        self.assertEqual(board[j + 1:j + 3], ['| claude/task2 | cc（哪吒） | 第二条 | 待审查 |', '| claude/task | cc（哪吒） | 第一条 | 待审查 |'])
        self.assertEqual(checks.read_text().split(), ['run'])            # 只在收口检查一次
        self.assertIn('本批 2 条收口', self.last_output)
        self.assertFalse(self.wt.exists()); self.assertFalse(wt2.exists())
        head = self.g('rev-parse', 'main')
        self.assertEqual(self.g('rev-parse', 'main', cwd=bare), head)
        self.assertEqual(self.cloud_lines(), ['trust %s --reason 收口推送后自动' % head])

    def test_close_batch_failure_keeps_everything_and_reports(self):
        bare = self.github()
        wt2, checks = self.batch_two()
        self.assertEqual(self.close(CHECK_RC='1'), 1)
        self.assertIn('各条车道带进来的改动', self.last_output)
        self.assertTrue(self.wt.exists()); self.assertTrue(wt2.exists())
        self.assertTrue((self.root / '.git/lane-merge/batch.json').exists())
        self.assertNotEqual(self.g('rev-parse', 'main', cwd=bare), self.g('rev-parse', 'main'))
        self.assertEqual(self.close(), 0, self.last_output)  # 修好后重跑同一命令
        self.assertFalse(wt2.exists())

    def test_close_batch_affected_uses_first_base_and_refuses_dirty_or_open_merge(self):
        log = Path(self.tmp.name) / 'check_args'
        wt2, _ = self.batch_fixture()
        checker = self.root / merge.ENV / '检查.sh'
        checker.write_text('#!/bin/zsh\necho "$*" >> %s\n' % log); checker.chmod(0o755)
        self.g('add', '.'); self.g('commit', '-m', 'args checker')
        base = self.g('rev-parse', 'main')
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish', '--batch'), 0, self.last_output)
        self.assertEqual(self.call_task('task2'), 0, self.last_output)  # 第二条还在合并中
        self.assertEqual(self.close(), 1)
        self.assertIn('还有一条车道在合并中', self.last_output)
        self.register_both()
        self.assertEqual(self.call_task('task2', '--finish', '--batch'), 0, self.last_output)
        self.put('stray', 'x')
        self.assertEqual(self.close(), 1)
        (self.root / 'stray').unlink()
        self.assertEqual(self.close('--affected'), 0, self.last_output)
        self.assertEqual(log.read_text().split(), ['--affected', base])

    def fake_sync(self):
        """main 上放一个假同步：记下参数；没带 --accept-changes 时按「测量有改变」退出 2。"""
        record = Path(self.tmp.name) / 'sync_args'
        self.put(str(merge.TOOLS / '同步正式西游.py'),
                 'import sys\nopen(%r, "a").write(" ".join(sys.argv[1:]) + "\\n")\n'
                 'sys.exit(0 if "--accept-changes" in sys.argv else 2)\n' % str(record))
        self.g('add', '.'); self.g('commit', '-m', 'fake sync')
        self.g('merge', 'main', cwd=self.wt)
        slice_ = self.wt / merge.TOOLS / 'xiyou_slice.json'
        slice_.write_text('{"troops": [1]}\n')
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'slice', cwd=self.wt)
        return record

    def test_sync_rejection_prints_draft_command_then_accept_changes_resumes(self):
        record = self.fake_sync()
        self.assertEqual(self.call(), 1)
        self.assertIn('生成接受单.py --out ' + str(merge.ACCEPT / 'claude_task.json'), self.last_output)
        self.assertIn('--accept-changes', self.last_output)
        sheet = self.root / merge.ACCEPT / 'claude_task.json'
        self.assertEqual(self.call('--accept-changes', str(sheet)), 1)  # 还没写接受单
        self.put(str(merge.ACCEPT / 'claude_task.json'), '{"schema": 1, "accept": []}\n')
        self.assertEqual(self.call('--finish', '--accept-changes', str(sheet)), 1)
        self.assertEqual(self.call('--accept-changes', str(self.root / 'elsewhere.json')), 1)
        self.assertEqual(self.call('--accept-changes', str(sheet)), 0, self.last_output)
        last = record.read_text().splitlines()[-1].split()
        self.assertEqual(last[last.index('--accept-changes') + 1], str(merge.ACCEPT / 'claude_task.json'))
        state = json.loads((self.root / '.git/lane-merge/state.json').read_text())
        self.assertEqual(state['phase'], 'prepared')
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)
        self.assertIn(str(merge.ACCEPT / 'claude_task.json'), self.g('-c', 'core.quotepath=false', 'show', '--name-only', '--format=', 'HEAD'))
        self.assertEqual(self.call('--accept-changes', str(sheet)), 1)  # 已收尾：没有准备中的合并也不新开

    def test_single_abort_restores_main_generated_and_baseline(self):
        """10-27 ce-fix2：单条合并手动 reset 撤出后，同步写出的 common_scripts.json 留在产物里，下一次同步拿它当基线被拒。"""
        gen, results = merge.GENERATED, merge.SUB / '04_验证/本地结果'
        self.put('.gitignore', str(gen) + '/\n' + str(results) + '/\n')
        self.put(str(gen / 'manifest.json'), '{"v": "before"}\n')
        self.put(str(gen / 'oracle/a.json'), '{"a": 1}\n')
        # 假同步按真同步的顺序：建基线（不存在时取当前产物）→ 备份产物 → 写新产物；第二个参数让它拒收（退出码 2）
        self.put(str(merge.TOOLS / '同步正式西游.py'), '''import datetime, hashlib, shutil, sys
from pathlib import Path
root = Path.cwd(); gen = root / %r; res = root / %r
base = res / '同步基线' / hashlib.sha256(str(gen.resolve()).encode()).hexdigest()
if not base.exists():
    shutil.copytree(gen / 'oracle', base / 'oracle'); shutil.copy2(gen / 'manifest.json', base / 'manifest.json')
bk = res / '自动同步' / (datetime.datetime.now().strftime('%%Y%%m%%d_%%H%%M%%S_%%f') + '_v-v')  # 同真同步：time.strftime 不认 %%f，同一秒两次会撞名
shutil.copytree(gen / 'oracle', bk / 'oracle'); shutil.copy2(gen / 'manifest.json', bk / 'manifest.json')
(gen / 'oracle/common_scripts.json').write_text('{}'); (gen / 'manifest.json').write_text('{"v": "lane"}')
(gen / 'sync_stamp.json').write_text('{}')
sys.exit(0)
''' % (str(gen), str(results)))
        self.g('add', '.'); self.g('commit', '-m', 'fake sync')
        self.g('merge', 'main', cwd=self.wt)
        (self.wt / merge.TOOLS / 'xiyou_slice.json').write_text('{"troops": [1]}\n')
        self.g('add', '.', cwd=self.wt); self.g('commit', '-m', 'slice', cwd=self.wt)
        before = self.g('rev-parse', 'HEAD')
        self.assertEqual(self.call('--abort'), 1)  # 没有准备中的合并
        self.assertEqual(self.call(), 0, self.last_output)
        self.assertTrue((self.root / gen / 'oracle/common_scripts.json').exists())
        self.assertNotEqual(self.g('rev-parse', 'HEAD'), before)
        self.assertTrue(list((self.root / results / '同步基线').iterdir()))
        self.assertEqual(self.call('--abort'), 0, self.last_output)
        self.assertEqual(self.g('rev-parse', 'HEAD'), before)
        self.assertFalse(merge.dirty(self.root))
        self.assertFalse((self.root / '.git/lane-merge/state.json').exists())
        self.assertFalse((self.root / gen / 'oracle/common_scripts.json').exists())
        self.assertFalse((self.root / gen / 'sync_stamp.json').exists())
        self.assertEqual((self.root / gen / 'manifest.json').read_text(), '{"v": "before"}\n')
        self.assertFalse(list((self.root / results / '同步基线').iterdir()))
        self.assertTrue(self.wt.exists())
        self.assertTrue(self.g('for-each-ref', 'refs/lane-merge/'))
        # 车道修好后重新交付：照常合并，基线按还原后的产物重建
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)

    def test_undo_sync_uses_pinned_snapshot_not_rotated_backups(self):
        """沙僧第七期 T1：同一合并多轮同步后滚动备份只剩三份，首轮前的备份被轮换；撤回须还原到首轮同步前（固定快照），
        同步前没有的项（如 maps）同步新建了也要删；快照丢了就拒绝声称还原、保留现场。"""
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            gen = root / merge.GENERATED
            (gen / 'oracle').mkdir(parents=True)
            (gen / 'oracle/a.json').write_text('state0')
            (gen / 'manifest.json').write_text('state0')
            state = {'syncSince': '20260101_000000', 'task': 'x'}
            state['preSync'] = merge.pin_generated(root, root / 'lane/pre-sync/x')
            self.assertEqual(state['preSync']['absent'], ['db', 'maps', 'slice.json'])
            # 四轮同步：每轮改产物、新建 maps，滚动备份只剩后三份（内容都不是 state0）
            bk = root / merge.SYNC_BACKUPS
            for i in range(1, 5):
                (gen / 'oracle/a.json').write_text('state%d' % i)
                (gen / 'manifest.json').write_text('state%d' % i)
                (gen / 'maps').mkdir(exist_ok=True)
                (gen / 'maps/m.json').write_text('new')
                if i > 1:
                    (bk / ('20260101_00000%d_v' % i)).mkdir(parents=True, exist_ok=True)
                    (bk / ('20260101_00000%d_v' % i) / 'manifest.json').write_text('state%d' % (i - 1))
                    (bk / ('20260101_00000%d_v' % i) / 'oracle').mkdir()
            note = merge.undo_sync(root, state)
            self.assertEqual((gen / 'oracle/a.json').read_text(), 'state0', note)
            self.assertEqual((gen / 'manifest.json').read_text(), 'state0')
            self.assertFalse((gen / 'maps').exists(), note)
            # 快照丢了：不动现场，也不声称已还原
            state['preSync'] = merge.pin_generated(root, root / 'lane/pre-sync/x')
            (gen / 'oracle/a.json').write_text('later')
            merge.drop_pin(state)
            note = merge.undo_sync(root, state)
            self.assertEqual((gen / 'oracle/a.json').read_text(), 'later')
            self.assertIn('无法确定原状态', note)

    def test_single_abort_during_conflict(self):
        self.put(str(merge.PROJECT / 'modes/测试.gd'), '# main version\n')
        self.g('add', '.'); self.g('commit', '-m', 'conflicting main update')
        before = self.g('rev-parse', 'HEAD')
        self.assertEqual(self.call(), 1)
        self.assertEqual(self.call('--abort'), 0, self.last_output)
        self.assertEqual(self.g('rev-parse', 'HEAD'), before)
        self.assertFalse((self.root / '.git/MERGE_HEAD').exists())
        self.assertFalse(merge.dirty(self.root))
        self.assertIn('本次合并还没同步过', self.last_output)

    def test_finish_accepts_amended_merge_and_explains_extra_commit(self):
        self.assertEqual(self.call(), 0, self.last_output)
        merged = self.g('rev-parse', 'HEAD')
        gd = self.root / merge.PROJECT / 'modes/测试.gd'
        gd.write_text('# fixed by tangseng\n')
        self.g('add', str(gd)); self.g('commit', '--amend', '--no-edit')
        self.register()
        self.assertEqual(self.call('--finish'), 0, self.last_output)
        self.assertIn('合并提交已修正', self.last_output)
        self.assertEqual(gd.read_text(), '# fixed by tangseng\n')
        self.assertNotEqual(self.g('rev-parse', 'HEAD^'), merged)

    def test_finish_extra_commit_hint_and_untracked_exclude_hint(self):
        (self.root / 'notice.tmp').write_text('x')
        self.assertEqual(self.call(), 1)
        self.assertIn('.git/info/exclude', self.last_output)
        self.assertIn('notice.tmp', self.last_output)
        (self.root / '.git/info').mkdir(exist_ok=True)
        with open(self.root / '.git/info/exclude', 'a') as f:
            f.write('notice.tmp\n')
        self.assertEqual(self.call(), 0, self.last_output)
        self.put('extra.md', 'x\n'); self.g('add', 'extra.md'); self.g('commit', '-m', 'separate fix')
        self.register()
        self.assertEqual(self.call('--finish'), 1)
        self.assertIn('--also', self.last_output)
        self.assertIn('git reset --soft', self.last_output)
        self.assertIn('separate fix', self.last_output)  # 点名多出的是哪个提交

    def test_uid_of_lane_new_script_is_committed(self):
        # 车道新加 modes/测试.gd 但漏交 .uid：main 上导入生成后收尾自动带入；别的未跟踪 .uid 仍拦
        self.assertEqual(self.call(), 0)
        self.register()
        uid = merge.PROJECT / 'modes/测试.gd.uid'
        self.put(str(uid), 'uid://fixture\n')
        self.put(str(merge.PROJECT / 'modes/别的.gd.uid'), 'uid://other\n')
        self.assertEqual(self.call('--finish'), 1)
        self.assertIn('别的.gd.uid', self.last_output)
        (self.root / merge.PROJECT / 'modes/别的.gd.uid').unlink()
        self.assertEqual(self.call('--finish'), 0, self.last_output)
        self.assertIn(str(uid), self.g('-c', 'core.quotepath=false', 'show', '--name-only', '--format=', 'HEAD'))

    def test_also_allows_extra_change_at_finish(self):
        self.assertEqual(self.call(), 0)
        self.register(); self.put('AGENTS.md', 'rule tweak during merge\n')
        self.assertEqual(self.call('--finish'), 1)
        self.assertEqual(self.call('--finish', '--also', 'AGENTS.md'), 0, self.last_output)
        self.assertIn('AGENTS.md', self.g('show', '--name-only', '--format=', 'HEAD'))
        self.assertIn('手补: AGENTS.md', self.g('log', '-1', '--format=%B'))   # tools60：收尾带了非版本／登记／文档的改动就记下，基准函数据此退回合并提交

    def test_also_allows_hand_edit_on_version_replaced_file(self):
        """编号替换过的文件在 --finish 时默认不许带手改；--also 显式点名后放行，更新替换后哈希并在尾注记「手补: <文件>」。"""
        self.located_lane(
            [('-1', '`core/tianqi_random.gd` `FIX`', '`XTianqi.FIX = false`')],
            {'modes/xiyou/core/tianqi_random.gd': '## 说明段\n## 开关（TOK，回退＝改回 false）。\nstatic var FIX := true\n'})
        rel = str(merge.PROJECT / 'modes/xiyou/core/tianqi_random.gd')
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        replaced = (self.root / rel).read_text()
        self.assertIn('O-119', replaced)
        patched = replaced.replace('## 开关（', '\n## 开关（', 1)
        (self.root / rel).write_text(patched)
        # 没带 --also：拦下
        self.assertEqual(self.call('--finish'), 1)
        self.assertIn('编号替换文件还有其它改动', self.last_output)
        self.assertIn(rel, self.last_output)
        # --also 点了别的文件：照旧拦
        self.assertEqual(self.call('--finish', '--also', 'AGENTS.md'), 1)
        self.assertIn('编号替换文件还有其它改动', self.last_output)
        # --also 点名该文件：放行，且尾注记录「手补: <文件>」
        self.assertEqual(self.call('--finish', '--also', rel), 0, self.last_output)
        self.assertIn(rel, self.g('-c', 'core.quotepath=false', 'show', '--name-only', '--format=', 'HEAD'))
        self.assertIn('手补: ' + rel, self.g('log', '-1', '--format=%B'))
        self.assertEqual((self.root / rel).read_text(), patched)

    def test_also_allows_hand_edit_on_version_replaced_file_in_batch(self):
        """--finish --batch 时：没列在 --also 的编号替换文件手改照拦，列在 --also 的放行并在尾注记「手补: <文件>」。"""
        self.located_lane(
            [('-1', '`core/a.gd` `FIX_A`', '`XA.FIX_A = false`'),
             ('-2', '`core/b.gd` `FIX_B`', '`XB.FIX_B = false`')],
            {'modes/xiyou/core/a.gd': '## 开关 A（TOK，回退＝改回 false）。\nstatic var FIX_A := true\n',
             'modes/xiyou/core/b.gd': '## 开关 B（TOK，回退＝改回 false）。\nstatic var FIX_B := true\n'})
        rel_a = str(merge.PROJECT / 'modes/xiyou/core/a.gd')
        rel_b = str(merge.PROJECT / 'modes/xiyou/core/b.gd')
        self.assertEqual(self.call(), 0, self.last_output)
        self.register()
        replaced_b = (self.root / rel_b).read_text()
        patched_a = (self.root / rel_a).read_text().replace('## 开关 A', '\n## 开关 A', 1)
        (self.root / rel_a).write_text(patched_a)
        (self.root / rel_b).write_text(replaced_b + '# unlisted hand edit\n')
        # 只列了 rel_a，没列 rel_b：照旧拦 rel_b
        self.assertEqual(self.call('--finish', '--batch', '--also', rel_a), 1)
        self.assertIn('编号替换文件还有其它改动', self.last_output)
        self.assertIn(rel_b, self.last_output)
        # 还原 rel_b，只保留 rel_a 的手补并点名 rel_a：放行且尾注只记 rel_a
        (self.root / rel_b).write_text(replaced_b)
        self.assertEqual(self.call('--finish', '--batch', '--also', rel_a), 0, self.last_output)
        body = self.g('log', '-1', '--format=%B')
        self.assertIn('手补: ' + rel_a, body)
        self.assertNotIn(rel_b, body)
        self.assertEqual((self.root / rel_a).read_text(), patched_a)

    def test_release_only_path_matches_cloud_tool(self):
        cloud = load('cloud_select_for_release', HERE / '云端选测.py')
        for path, expect in [('03_再刷重制_Godot/开发编号.json', True), ('00_项目管理/变更记录.md', True), ('03_再刷重制_Godot/00_设计/优化登记.md', True),
                             ('x.gd.uid', True), ('03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/power.gd', False), ('AGENTS.md', False)]:
            self.assertEqual(merge.release_only_path(path), expect, path)
            self.assertEqual(cloud.release_only([path]), expect, path)


class AwaitTernaryTests(unittest.TestCase):
    """第十五批 FG：await 的优先级高于三元式，三元式两边的异步调用会被静默跳过（Godot 只报错不中断）。"""
    def lines(self, body):
        return [no for no, _ in merge.await_ternaries('func f():\n' + body)]

    def test_flags_unawaited_branch_calls(self):
        for body in ['\tvar r = await (host.show_parallel_message(m) if parallel else host.show_message(m))\n',   # mapev1 原句
                     '\tvar r = await a() if c else b()\n',             # (await a()) if c else b()：b() 没 await
                     '\tif ok: x = await a() if c else obj.b(1)\n',     # 一行写完的 if
                     '\tvar q = (await (a()\n\t\tif c else b()))\n',   # 跨行
                     '\treturn await (a() if c else b())\n']:
            with self.subTest(body=body):
                self.assertEqual(self.lines(body), [2])

    def test_ignores_safe_forms(self):
        for body in ['\tawait f(a if b else c())\n',                    # 三元式只在实参里
                     '\tvar n = await f() if c else null\n',             # else 那边没有调用
                     '\tvar cmd = [null] if d else await g()\n',          # await 在分支里
                     '\tvar r = await (sig_a if c else sig_b)\n',         # 只是挑信号
                     '\t_check(await w(1) and z, [m.id if m else -1])\n',
                     '\tvar s = "await (a() if b else c())"  # await (a() if b else c())\n',
                     '\tvar ok = await a() if c else b()  # await-ternary-ok\n',
                     '\tawait get_tree().process_frame\n\tvar t = a if b else c()\n']:
            with self.subTest(body=body):
                self.assertEqual(self.lines(body), [])

    def test_gdignore_dirs_skipped(self):
        # 出安卓包生成的 android/build 带 .gdignore、里面有模板自带的测试 .gd：解析检查、await 扫描、语法检查.py 都整棵跳过
        bad = 'func f():\n\tvar r = await a() if c else b()\n'
        with tempfile.TemporaryDirectory() as t:
            proj = Path(t)
            for rel in ['modes/ok.gd', 'android/build/src/test/T.gd', 'android/x.gd', '.godot/cache.gd', 'addons/y/.godot/z.gd']:
                (proj / rel).parent.mkdir(parents=True, exist_ok=True)
                (proj / rel).write_text(bad)
            (proj / 'android/build/.gdignore').touch()
            self.assertEqual([f.relative_to(proj).as_posix() for f in merge.project_gd_files(proj)], ['android/x.gd', 'modes/ok.gd'])
            self.assertEqual(sorted(p.split(':')[1] for p in merge.gd_await_ternary_problems(proj)), ['//android/x.gd', '//modes/ok.gd'])
            # parse_check 交给 godot 的文件清单（外置 load 脚本）也走同一函数
            src = (HERE / '合并车道.py').read_text()
            body = src[src.index('def parse_check('):src.index('def merge_head(')]
            self.assertIn('project_gd_files(project)', body)
            self.assertNotIn('rglob', body)

    def test_syntax_checker_skips_gdignore(self):
        # 语法检查.py 借 parse_check：没有 godot 时只做纯文本扫描，.gdignore 目录里的坏脚本不报，工程里的照报
        bad = 'func f():\n\tvar r = await a() if c else b()\n'
        with tempfile.TemporaryDirectory() as t:
            root = Path(t)
            subprocess.run(['git', 'init', '-q', str(root)], check=True)
            subprocess.run(['git', '-C', str(root), '-c', 'user.name=f', '-c', 'user.email=f@example.invalid', 'commit', '-q', '--allow-empty', '-m', 'base'], check=True)
            ignored = root / merge.PROJECT / 'android/build/src/T.gd'
            ignored.parent.mkdir(parents=True)
            ignored.write_text(bad)
            (root / merge.PROJECT / 'android/build/.gdignore').touch()
            run = lambda: subprocess.run([sys.executable, str(HERE / '语法检查.py'), '--root', str(root)], capture_output=True, text=True)
            ok = run()
            self.assertEqual(ok.returncode, 0, ok.stdout + ok.stderr)
            (root / merge.PROJECT / 'modes').mkdir()
            (root / merge.PROJECT / 'modes/m.gd').write_text(bad)
            out = run()
            self.assertEqual(out.returncode, 1, out.stdout + out.stderr)
            self.assertIn('modes/m.gd', out.stdout)
            self.assertNotIn('T.gd', out.stdout)

    def test_real_project_has_none(self):
        project = HERE.parent / '01_Godot工程'
        self.assertEqual(merge.gd_await_ternary_problems(project), [])


if __name__ == '__main__':
    suite = unittest.defaultTestLoader.loadTestsFromModule(sys.modules[__name__])
    extra = load('incremental_workflow_tests', HERE / '测试增量同步.py')
    suite.addTests(unittest.defaultTestLoader.loadTestsFromModule(extra))
    if sys.argv[1:]:  # 只跑名字含任一参数的用例（类名或方法名片段），调试单项用；TEST_RESULT 只算选中的
        def flat(s):
            for t in s:
                yield from (flat(t) if isinstance(t, unittest.TestSuite) else [t])
        suite = unittest.TestSuite(t for t in flat(suite) if any(a in t.id() for a in sys.argv[1:]))
    result = unittest.TextTestRunner().run(suite)
    passed = result.testsRun - len(result.failures) - len(result.errors)
    # 收尾单列失败用例（哪吒_7 t4 第 4 项：负载下 171/172 那一项没抓到名字）：每项一行，不被进度点覆盖
    for case, _ in result.failures + result.errors:
        print('FAILED_CASE=' + case.id())
    print('TEST_RESULT=' + json.dumps({'passed': passed, 'total': result.testsRun}))
    raise SystemExit(0 if result.wasSuccessful() else 1)
