#!/usr/bin/env python3
"""云端量数.py 的回归：任务表、分片上限、去中文、逐位比、临时提交不动工作区、对不上就停、只补没出结果的。不联网、不起 Godot。"""
import argparse
import importlib.util
import json
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location('bench', HERE / '云端量数.py')
bench = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bench)


class PureTests(unittest.TestCase):
    def test_jobs_default_and_each(self):
        jobs = bench.make_jobs(bench.parse_seeds('1-2'), ['a=7,8'], ['--actors={a}'])
        self.assertEqual([j['id'] for j in jobs], ['s1e0', 's1e1', 's2e0', 's2e1'])
        self.assertEqual(jobs[1]['args'], ['--actors=8', '--seed=1', '--out={OUT}.json'])
        with self.assertRaises(RuntimeError):
            bench.make_jobs([1], ['b=1'], [])

    def test_split_caps_at_12(self):
        jobs = bench.make_jobs(range(1, 41), [], [])
        groups = bench.split(jobs, 99)
        self.assertEqual(len(groups), 12)
        self.assertEqual(sorted(sum(groups, [])), sorted(j['id'] for j in jobs))

    def test_collect_strips_chinese_and_flags_bad(self):
        with tempfile.TemporaryDirectory() as d:
            Path(d, 's1.json').write_text(json.dumps({'rows': [{'peak': 3, '名': 1, 'skill': '火球'}]}))
            Path(d, 's10.json').write_text('{}')
            r = bench.collect(d, 's1', 0, '', 1)
            self.assertTrue(r['ok'])
            self.assertEqual(r['result'], {'s1.json': {'rows': [{'peak': 3}]}})
            self.assertFalse(bench.collect(d, 's1', 0, 'SCRIPT ERROR: x', 1)['ok'])
            self.assertFalse(bench.collect(d, 's10', 0, '', 1)['ok'])
            self.assertFalse(bench.collect(d, 's2', 0, '', 1)['ok'])

    def test_first_diff_is_exact(self):
        self.assertIsNone(bench.first_diff({'a': [1.5], 'ms': 1}, {'a': [1.5], 'ms': 9}, {'ms'}))
        self.assertIn('/a/0', bench.first_diff({'a': [0.1 + 0.2]}, {'a': [0.3]}, set()))
        self.assertIsNotNone(bench.first_diff({'a': 1}, {'a': 1.0}, set()))

    def test_free_slots_counts_other_runs(self):
        runs = [{'workflowName': '云端量数', 'status': 'in_progress', 'headBranch': 'ci-bench/b', 'displayTitle': 'ci bench b p10'},
                {'workflowName': '云端量数', 'status': 'completed', 'headBranch': 'ci-bench/c', 'displayTitle': 'ci bench c p12'}]
        with mock.patch.object(bench, 'gh_json', return_value=runs):
            self.assertEqual(bench.free_slots('ci-bench/a'), 2)

    def test_commit_overlay_leaves_worktree_alone(self):
        with tempfile.TemporaryDirectory() as d:
            run = lambda *a: subprocess.run(['git', '-C', d, '-c', 'user.name=t', '-c', 'user.email=t@t'] + list(a), check=True, capture_output=True, text=True).stdout
            run('init', '-q'); Path(d, 'a').write_text('1'); run('add', 'a'); run('commit', '-qm', 'a')
            run('config', 'user.name', 't'); run('config', 'user.email', 't@t')
            blob = bench.git('hash-object', '-w', 'a', root=d)
            c = bench.make_commit('HEAD', {'x/job.json': blob}, 'm', root=d)
            self.assertEqual(run('show', c + ':x/job.json'), '1')
            self.assertEqual(run('status', '--porcelain'), '')


class RemoteTests(unittest.TestCase):
    """真推到本地裸仓：别人的同名分支不盖，自己的可以盖。"""
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.remote, self.root = Path(tmp.name, 'r.git'), Path(tmp.name, 'w')
        subprocess.run(['git', 'init', '-q', '--bare', str(self.remote)], check=True)
        subprocess.run(['git', 'init', '-q', str(self.root)], check=True)
        for a in (['config', 'user.name', 't'], ['config', 'user.email', 't@t'], ['commit', '-q', '--allow-empty', '-m', 'a'],
                  ['remote', 'add', 'github', str(self.remote)]):
            bench.git(*a, root=self.root)
        for name, value in (('ROOT', self.root), ('STATE_ROOT', Path(tmp.name, 'state')), ('free_slots', lambda b: 12),
                            ('upload_generated', lambda: ('ref', 'c'))):
            p = mock.patch.object(bench, name, value)
            p.start()
            self.addCleanup(p.stop)
        self.st = {'name': 'x', 'scene': 's', 'head': bench.git('rev-parse', 'HEAD', root=self.root), 'overlay': {}, 'per_shard': 1,
                   'timeout': 1, 'jobs': bench.make_jobs([1, 2], [], []), 'done': {}, 'pushed': None}

    def tip(self):
        return bench.git('ls-remote', 'github', 'refs/heads/ci-bench/x', root=self.root).split()[0]

    def test_push_twice_own_branch(self):
        bench.dispatch(self.st, ['s1', 's2'], 2, 0)
        first = self.tip()
        bench.dispatch(self.st, ['s2'], 1, 0)
        self.assertEqual(self.tip(), self.st['pushed']['commit'])
        self.assertNotEqual(first, self.tip())

    def test_foreign_branch_not_overwritten(self):
        bench.git('push', '-q', 'github', 'HEAD:refs/heads/ci-bench/x', root=self.root)
        with self.assertRaises(RuntimeError):
            bench.dispatch(self.st, ['s1'], 1, 0)
        self.assertEqual(self.tip(), self.st['head'])

    def test_fetch_filters_workflow(self):
        self.st['pushed'] = {'branch': 'ci-bench/x', 'commit': 'c', 'time': 0}
        with mock.patch.object(bench, 'gh_json', return_value=[]) as g, self.assertRaises(RuntimeError):
            bench.fetch_results(self.st, 0, 0)
        self.assertEqual(g.call_args.args[:4], ('run', 'list', '--workflow', 'cloud-bench.yml'))


class FlowTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.sent, self.fail, self.same = [], set(), True

        def dispatch(st, ids, shards, deadline):
            self.sent.append(list(ids))
            st['pushed'] = {'ids': list(ids)}

        def fetch(st, deadline, interval):
            for i in st['pushed']['ids']:
                st['done'][i] = {'ok': i not in self.fail, 'result': {}}
            st['pushed'] = None
            bench.save(st)
        for name, value in (('STATE_ROOT', Path(tmp.name)), ('dispatch', dispatch), ('fetch_results', fetch),
                            ('local_check', lambda st, ids: self.same)):
            p = mock.patch.object(bench, name, value)
            p.start()
            self.addCleanup(p.stop)
        self.st = {'name': 'x', 'scene': 's', 'head': 'h', 'jobs': bench.make_jobs(range(1, 6), [], []), 'shards': 2,
                   'checked': False, 'mismatch': False, 'sent': False, 'pushed': None, 'done': {}}
        self.a = argparse.Namespace(wait=1, interval=0)

    def test_two_first_then_rest_then_rerun_only_failed(self):
        self.fail = {'s4'}
        self.assertEqual(bench.advance(self.st, self.a), 1)
        self.assertEqual(self.sent, [['s1', 's2'], ['s3', 's4', 's5']])
        self.fail = set()
        self.st['sent'] = False
        self.assertEqual(bench.advance(self.st, self.a), 0)
        self.assertEqual(self.sent[-1], ['s4'])
        self.assertTrue(json.loads((bench.STATE_ROOT / 'x/merged.json').read_text())['jobs']['s4']['ok'])

    def test_check_round_reruns_only_failed(self):
        self.fail = {'s2'}
        self.assertEqual(bench.advance(self.st, self.a), 1)
        self.fail, self.st['sent'] = set(), False
        self.assertEqual(bench.advance(self.st, self.a), 0)
        self.assertEqual(self.sent, [['s1', 's2'], ['s2'], ['s3', 's4', 's5']])

    def test_mismatch_stops(self):
        self.same = False
        self.assertEqual(bench.advance(self.st, self.a), 3)
        self.assertEqual(self.sent, [['s1', 's2']])


if __name__ == '__main__':
    unittest.main()
