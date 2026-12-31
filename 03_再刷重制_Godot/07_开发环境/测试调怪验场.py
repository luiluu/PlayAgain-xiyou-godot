#!/usr/bin/env python3
"""调怪验场.py 的回归：每条过线标准和报警拿假数据喂出来，缺数坏数不许出结论。假数据都先过云端收数那道清洗。不联网、不起 Godot。"""
import argparse
import contextlib
import importlib.util
import io
import json
import re
import tempfile
import unittest
from pathlib import Path
from unittest import mock

spec = importlib.util.spec_from_file_location('tune', Path(__file__).resolve().parent / '调怪验场.py')
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
FREEZE = {'kit': 'ladder_v0.3', 'K': 0.5, 'enemy_hp_pct': 40, 'code_md5': 'a' * 32, 'data_md5': 'b' * 32, 'bleed': 0.0}


def stand(f, **kw):
    """站在这一层守层者那张图、天平货照真实生效"""
    return {'f': f, 'place': f, 'map': m.SPEC.STAND_MAP[f], 'resist': f, 'alien': [[1, 'x']] if 6 <= f <= 33 else [], 'grow': True, 'goods': 'on', 'given': False, 'lv': m.SPEC.level_cap(f), 'gear_lv': 1, 'prog': f, 'squad': 'first', 'supply': 'none',
            'line': 'war', 'troop': 2, 'who': [1, 2, 3, 4], 'lead': 'on', 'lv_cap': m.SPEC.level_cap(kw.get('prog', f)), 'gear_cap': m.SPEC.gear_cap(kw.get('prog', f)), **kw}


STAND = stand(22)


LOSS = {'n': 900, 'i': 100, 'e': 0, 's': 0, 'o': 0, 'g': 0, 'q': 0, 'bal': 0}
SPLIT = {'foe': LOSS, 'ours': LOSS, 'kills': [[9, 80, '168', 3333, '0:532', 'n']], 'acts': 80, 'boss': {'0:532': {'can': 10, 'act': 9, 'lost': 1, 'forced': 0, 'fail': 0, 'took': 0, 'main': True, 'on': {'22': 6}, 'fon': {}}}, 'mob_only': False, 'put': {}, 'seal': {}}


def rows(n, wins, turns=10, **over):
    return [{'won': int(i < wins), 'lost': int(i >= wins), 'timeout': 0, 'aborted': 0, 'turns': turns, 'half': 0, 'enrage': 0, 'bleed': 0.0, 'stand': dict(STAND), 'split': SPLIT, **over} for i in range(n)]


def cell(kind, f, diff, seeds, line='-', **kw):
    return dict(kind=kind, f=f, diff=diff, line=line, seeds={i + 1: r for i, r in enumerate(seeds)}, **kw)


def codes(cells):
    out, alarms = m.judge(cells)
    return [c['verdict'] for c in out], [a['code'] for a in alarms]


class JudgeTests(unittest.TestCase):
    def test_upper_line(self):
        self.assertEqual(codes([cell('up', 22, 'jianxian', [rows(10, 9, 8)] * 3)]), (['过线'], []))
        self.assertEqual(codes([cell('up', 22, 'jianxian', [rows(10, 8, 8)] * 3)])[0], ['不过线'])
        self.assertEqual(codes([cell('up', 22, 'jianxian', [rows(10, 9, 11)] * 3)])[0], ['不过线'])
        self.assertEqual(codes([cell('up', 36, 'zhengdao', [rows(10, 8, 16)] * 3, 'war')])[0], ['不过线'])
        self.assertEqual(codes([cell('up', 34, 'zhengdao', [rows(10, 8, 16)] * 3)])[0], ['过线'])
        self.assertEqual(codes([cell('up', 22, 'jianxian', [rows(10, 9, 8)] * 2)])[0], ['场数不够'])

    def test_turns_only_from_wins(self):
        rs = rows(10, 9, 8)
        rs[-1]['turns'] = 24
        self.assertEqual(m.summary(rs)['turns'], 8)

    def test_seed_split(self):
        got = codes([cell('up', 22, 'jianxian', [rows(10, 10, 8), rows(10, 10, 8), rows(10, 7, 8)])])
        self.assertEqual(got, (['种子分歧'], ['seed_split']))

    def test_lower_uses_upper_bound(self):
        self.assertAlmostEqual(m.upper95(0, 300), 100 * (1 - 0.05 ** (1 / 300)), places=6)
        self.assertAlmostEqual(m.upper95(75, 300), 29.46, delta=0.1)
        self.assertEqual(codes([cell('lo', 22, 'zhengdao', [rows(100, 25)] * 3)])[0], ['过线'])
        out, _ = m.judge([cell('lo', 22, 'zhengdao', [rows(100, 28)] * 3)])
        self.assertEqual(out[0]['verdict'], '不过线')  # 点估计 28% 看着过，上界过了 30%
        self.assertIn('上界', out[0]['bad'][0])
        self.assertEqual(codes([cell('lo', 22, 'zhengdao', [rows(10, 0)] * 3)])[0], ['场数不够'])
        self.assertEqual(codes([cell('lo', 22, 'jiusi', [rows(10, 6)] * 3)])[0], ['不过线'])
        self.assertEqual(codes([cell('lo', 11, 'jiusi', [rows(10, 10)] * 3)])[0], ['观测'])

    def test_weak4(self):
        weak, up = cell('w4', 22, 'jianxian', [rows(10, 4, 8)] * 3), cell('up', 22, 'jianxian', [rows(10, 9, 8)] * 3)
        self.assertEqual(codes([weak, up])[1], ['weak4_low'])
        self.assertEqual(codes([cell('w4', 22, 'jianxian', [rows(10, 10, 8)] * 3), up])[1], ['weak4_beats'])
        self.assertEqual(codes([cell('w4', 22, 'jiusi', [rows(10, 1, 8)] * 3)])[1], [])

    def test_hp_half(self):
        up = lambda **kw: cell('up', 22, 'jianxian', [rows(10, 9, 8, **kw)] * 3)
        self.assertEqual(codes([up(half=1)]), (['不过线'], ['hp_half']))
        self.assertEqual(codes([up(half=2)]), (['待判'], ['hp_pending']))
        self.assertEqual(codes([cell('lo', 11, 'jiusi', [rows(10, 10, half=2)] * 3)]), (['待判'], ['hp_pending']))
        self.assertEqual(codes([cell('lo', 11, 'jiusi', [rows(10, 10, half=1)] * 3)]), (['不过线'], ['hp_half']))  # 只观测的格，掉血确认过半也不能写观测

    def test_hp_trial_settles_pending(self):
        def tried(v, phi):
            seeds = [rows(10, 9, 8, half=2) for _ in range(3)]
            seeds[0][0].update(trial=v, trial_phi=phi)
            return codes([cell('up', 22, 'jianxian', seeds)])
        self.assertEqual(tried(3, 0.2), (['过线'], []))
        self.assertEqual(tried(1, 0.7), (['不过线'], ['hp_half']))
        self.assertEqual(tried(2, 0.7), (['待判'], ['hp_pending']))
        seeds = [rows(10, 9, 8, half=2, pend=[['skill:1', 0.3], ['skill:2', -0.1]]) for _ in range(3)]
        seeds[0][0].update(trial=2, trial_phi=None, trial_why=['action|skill:1 branch_mismatch'])
        said = m.judge([cell('up', 22, 'jianxian', seeds)])[1][0]
        self.assertIn('branch_mismatch', str(said))
        self.assertIn('30%', str(said))

    def test_instant_kill(self):
        """核查的坏例：9 胜 1 负，三个败场分别在第 1、2、3 回合全灭"""
        def seeds(*ts):
            out = [rows(10, 9, 8) for _ in ts]
            for rs, t in zip(out, ts):
                rs[-1]['turns'] = t
            return out
        self.assertEqual(codes([cell('up', 22, 'jianxian', seeds(1, 2, 3))]), (['不过线'], ['instant_kill']))
        self.assertEqual(codes([cell('up', 22, 'jianxian', seeds(4, 5, 6))]), (['过线'], []))
        self.assertEqual(codes([cell('ca', 31, 'zhengdao', [rows(10, 4, 2)] * 3)])[1], ['instant_kill'])

    def test_aborted_removed_instant_kept(self):
        a = rows(10, 9, 8)
        a[-1]['aborted'] = 1
        s = m.summary(a)
        self.assertEqual((s['n'], s['win'], s['aborted']), (9, 100.0, 1))
        self.assertEqual(codes([cell('up', 22, 'jianxian', [a] * 4)])[1], ['aborted'])
        self.assertEqual(m.summary(rows(10, 5, 2))['instant'], 5)
        self.assertEqual(m.summary(rows(10, 5, 2))['n'], 10)

    def test_carry_and_columns(self):
        self.assertEqual(codes([cell('ca', 31, 'zhengdao', [rows(10, 4, 19)] * 3)])[0], ['过线'])
        self.assertEqual(codes([cell('ca', 31, 'zhengdao', [rows(10, 3, 19)] * 3)])[0], ['不过线'])
        self.assertEqual(codes([cell('co', 22, 'jiusi', [rows(10, 10, 2)] * 3, tier='杂兵')])[0], ['过线'])
        self.assertEqual(codes([cell('co', 22, 'jiusi', [rows(10, 10, 3)] * 3, tier='杂兵')])[0], ['不过线'])
        self.assertEqual(codes([cell('co', 22, 'jiusi', [rows(10, 10, 5)] * 3, tier='首领')])[0], ['不过线'])
        self.assertEqual(codes([cell('co', 22, 'jiusi', [rows(10, 0, 5)] * 3, tier='深渊')])[0], ['不过线'])
        self.assertEqual(codes([cell('co', 36, 'jiusi', [rows(10, 0, 5)] * 3, tier='天外首领')])[0], ['观测'])
        self.assertEqual(codes([cell('co', 36, 'jiusi', [rows(10, 0, 2)] * 3, tier='天外首领')]), (['观测'], []))

    def test_cliff_and_enrage(self):
        up = lambda f, w: cell('up', f, 'zhengdao', [rows(10, w, 15)] * 3)
        self.assertEqual(codes([up(18, 10), up(19, 8)])[1], ['cliff'])
        self.assertEqual(codes([up(18, 9), up(19, 8)])[1], [])
        self.assertEqual(codes([cell('en', 36, 'zhengdao', [rows(3, 0, 18, enrage=16)] * 3, 'war')])[1], [])
        self.assertEqual(codes([cell('en', 36, 'zhengdao', [rows(3, 0, 28, enrage=16)] * 3, 'war')])[1], ['enrage'])

    def test_xinmo(self):
        def r(c, win, guard, to=False):
            return {'passed': c, 'xinmo': {'won': win, 'lost': not win and not to, 'to': to}, 'guardian': {'won': guard}}
        out, alarms = m.judge_xinmo([r(5, True, True), r(5, False, True), r(10, True, True), r(10, False, False, True)])
        self.assertEqual([(x['gap'], x['lost'], x['timeout']) for x in out], [(-50, 50, 0), (0, 0, 50)])
        self.assertEqual([a['code'] for a in alarms], ['xinmo_order'])


class GatherTests(unittest.TestCase):
    def setUp(self):
        self.cells = [c for c in m.plan('pilot', [22], ['jianxian'], ['up', 'w4'])]
        self.spec = json.loads(json.dumps({'mode': 'pilot', 'name': 'x', 'seeds': [1, 2, 3], 'cells': self.cells, 'n': dict.fromkeys(m.KIND, 10)}))

    def merged(self, edit=None):
        jobs = {}
        for i, c in enumerate(self.cells):
            for sd in (1, 2, 3):
                doc = {'cell': c['cell'], 'seed': sd, 'freeze': dict(FREEZE), 'errors': [], 'rows': rows(10, 9, 8)}
                if edit and i == 0 and sd == 2:
                    edit(doc)
                with tempfile.TemporaryDirectory() as tmp:  # 走真的收数：写成附件再收回来
                    jid = 's%de%d' % (sd, i)
                    (Path(tmp) / (jid + '.json')).write_text(json.dumps(doc, ensure_ascii=False))
                    jobs[jid] = {'seed': sd, 'each': {'cell': c['cell']}, **m.cloud.collect(tmp, jid, 0, '', 1)}
        return {'jobs': jobs}

    def test_clean_run(self):
        text, data, rc = m.report(self.spec, self.merged())
        self.assertEqual(rc, 0, text)
        self.assertEqual(data['rows'][0]['diff'], 'jianxian')

    def test_over_line_is_never_pass(self):
        """核查用过的越线坏例，逐个走到汇总：不许写成过线，返回值不许是 0"""
        def lose(d): d['rows'] = rows(10, 0, 8)
        def slow(d): [r.update(turns=20) for r in d['rows']]
        def half(d): d['rows'][0]['half'] = 1
        def wait(d): d['rows'][0]['half'] = 2
        def dead(d): d['rows'][-1]['turns'] = 2
        for edit, word in ((lose, '不过线'), (slow, '不过线'), (half, '不过线'), (wait, '待判'), (dead, '不过线')):
            run = self.merged()
            jobs = [j for j in run['jobs'].values() if j['each']['cell'] == self.cells[0]['cell']]
            for j in jobs:
                edit(next(iter(j['result'].values())))
            text, data, rc = m.report(self.spec, run)
            self.assertEqual((rc, data['rows'][0]['verdict']), (1, word), edit.__name__)
            self.assertIn('过线 0，', text)
            self.assertIn('待判 %d，' % (word == '待判'), text)

    def test_real_row_survives_cleaning(self):
        doc = {'cell': 'co_22_jianxian_485.119.22_0', 'rows': rows(1, 1)}
        self.assertEqual(m.cloud.clean(doc), doc)
        src = (m.ROOT / '01_Godot工程/tests/virtual_player/tune_field.gd').read_text(encoding='utf-8')
        body = src[src.index('	return {"i": idx'):src.index('## 分栏（杂兵')]
        body = re.sub('#.*', '', body)  # 注释不进输出
        self.assertIsNone(m.cloud.CJK.search(body))

    def test_bad_data_gives_no_verdict(self):
        def drop(d): d['rows'] = []
        def short(d): d['rows'] = d['rows'][:7]
        def err(d): d['errors'] = ['missing:rune:1']
        def mix(d): d['freeze']['K'] = 1
        def wrong(d): d['cell'] = 'up_22_jiusi_-_0'
        for edit in (drop, short, err, mix, wrong):
            text, data, rc = m.report(self.spec, self.merged(edit))
            self.assertEqual(rc, 2, edit.__name__)
            self.assertNotIn('过线', text)
        lost = self.merged()
        lost['jobs'].popitem()
        self.assertEqual(m.report(self.spec, lost)[2], 2)

    def test_bleed_never_enters_real_report(self):
        """对照用的假掉血混进来：一条、只写在行里、旧数没写，都不出结论；弹性那份同样拦；显式放行才出，并标明"""
        def both(d): d['freeze']['bleed'] = 0.13; [r.update(bleed=0.13) for r in d['rows']]
        def one(d): d['rows'][3]['bleed'] = 0.13
        def head(d): d['freeze']['bleed'] = 0.13
        def old(d): del d['freeze']['bleed']
        for edit in (both, one, head, old):
            text, _, rc = m.report(self.spec, self.merged(edit))
            self.assertEqual(rc, 2, edit.__name__)
            self.assertIn('bleed', text)
            self.assertNotIn('过线', text)
        for edit in (both, one, head, None):   # 只有 freeze 不为 0、甚至全是 0，加了开关就都是对照
            text, data, rc = m.report(self.spec, self.merged(edit), allow_bleed=True)
            self.assertEqual((rc, data['bleed'], {r['verdict'] for r in data['rows']}), (m.CONTROL, True, {'对照'}))
            self.assertIn('不作验收', text)
            self.assertNotIn('过线', text + json.dumps(data, ensure_ascii=False))
        self.assertFalse(m.report(self.spec, self.merged())[1]['bleed'])
        raw = {'up_22_jianxian_-': [{'bleed': 0.0}, {'bleed': 0.13}]}
        self.assertEqual(m.report(self.spec, self.merged(), raw)[2], 2)

    def test_wrong_stand_gives_no_verdict(self):
        """站错层、没写站位、天平货口径混了、旧站法：一条就不出结论"""
        def cut(d): d['rows'][3].pop('stand')
        def floor(d): d['rows'][3]['stand'] = stand(21)
        def nomap(d): d['rows'][3]['stand']['map'] = 0
        def goods(d): d['rows'][3]['stand']['goods'] = 'off'
        def legacy(d): d['rows'][3]['stand'] = {'legacy': True}
        def other(d): d['rows'][3]['stand']['map'] = 9999
        def resist(d): d['rows'][3]['stand']['resist'] = 21
        def named(d): d['rows'][3]['stand'].update(map=9999, given=True)
        def free(d): d['rows'][3]['stand']['supply'] = 'free'
        def nosplit(d): d['rows'][3].pop('split')
        def mobsplit(d): d['rows'][3]['split'] = {**SPLIT, 'mob_only': True, 'boss': {k: {**b, 'main': False} for k, b in SPLIT['boss'].items()}}
        def badsplit(d): d['rows'][3]['split'] = {**SPLIT, 'boss': {}}
        for edit, word in ((other, '该站 119 号图'), (resist, '抗性按 21 层算'), (named, '不该自己点名图'), (cut, '没写站在'), (floor, '实际站在 21 层'), (nomap, '没写站在'), (goods, '天平货口径'), (legacy, '没写站在'), (free, '无限补给'), (nosplit, '分账'), (badsplit, '没有敌人的行动账'), (mobsplit, '里没有首领')):
            text, _, rc = m.report(self.spec, self.merged(edit))
            self.assertEqual(rc, 2, edit.__name__)
            self.assertIn(word, text)
            self.assertNotIn('过线', text)

    def test_plan_before_send(self):
        """返修3 P3-5：发出去之前 plan.json 就写好。发完本机硬断，收回来照样出报告；没发出去的不留东西，同名还能再开"""
        class Cut(BaseException):
            pass
        with tempfile.TemporaryDirectory() as tmp, mock.patch.object(m.cloud, 'state_dir', lambda name: Path(tmp) / name):
            d = Path(tmp) / 'h'
            argv = ['run', 'xinmo', '--name', 'h', '--seeds', '1', '--n', '2']
            def refused(*_): raise SystemExit('工作树不干净')
            with mock.patch.object(m, 'run_cloud', refused), self.assertRaises(SystemExit):
                m.main(argv)
            self.assertEqual(list(d.iterdir()), [])
            def sent(*_):
                self.assertEqual(json.loads((d / 'plan.json').read_text())['teams'], 2)   # 发的那一刻已经在了
                (d / 'state.json').write_text('{}')
                raise Cut()
            with mock.patch.object(m, 'run_cloud', sent), self.assertRaises(Cut):
                m.main(argv)
            (d / 'merged.json').write_text(json.dumps({'jobs': {}}))
            self.assertEqual(m.main(['report', 'h']), 2)   # 一条没收回：点名缺哪些，不是 FileNotFoundError
            self.assertIn('缺', (d / 'report.md').read_text())
            with self.assertRaises(SystemExit):
                m.main(argv)   # 发过的不许同名重开

    def test_xinmo_stand(self):
        """心魔在大厅打，守层者站通关层那张图，两场都算通关的那一层、都是进度多一层的队；六档都要过；行里写的层、种子、难度、队号要跟作业一样"""
        spec = {'mode': 'xinmo', 'name': 'x', 'seeds': [1], 'passed': [5], 'teams': 2, 'diff': 'jianxian', 'n': {}}
        def run(c=5, edit=lambda rows: None):
            spec['passed'] = [c]
            heart = lambda **kw: stand(c, prog=c + 1, squad='heart', **kw)
            rs = [{'passed': c, 'floor': c, 'seed': 1, 'diff': 'jianxian', 'team_idx': i, 'xinmo': {'won': True, 'lost': False, 'to': False, 'real': heart(map=4, given=True, goods='none')}, 'guardian': {'won': True, 'real': heart()}} for i in (0, 1)]
            edit(rs)
            return ''.join(m.gather({'jobs': {'a': {'seed': 1, 'each': {'passed': str(c)}, 'ok': True, 'result': {'x': {'rows': rs, 'missing': []}}}}}, spec)[2])
        for c in (5, 10, 15, 20, 25, 30):
            self.assertEqual(run(c), '')
            self.assertIn('心魔那场', run(c, lambda rs: rs[1]['xinmo'].update(real=stand(c + 1, map=4, given=True, prog=c + 2, squad='heart'))))
            self.assertIn('守层者那场', run(c, lambda rs: rs[1]['guardian'].update(real=stand(c - 1, prog=c, squad='heart'))))
            self.assertIn('队型不对', run(c, lambda rs: rs[0]['guardian'].update(real=stand(c))))
        self.assertIn('该在大厅打', run(5, lambda rs: rs[0]['xinmo']['real'].update(map=10)))
        for key, bad in (('passed', 99), ('floor', 99), ('seed', 99), ('seed', '1'), ('diff', 'lianyu'), ('floor', None)):   # 小o 的反例：真结果只改这几栏
            self.assertIn('行里%s 写的是 %s' % (key, bad), run(5, lambda rs: rs[1].update({key: bad})))
        for bad in (0, 2, None):
            self.assertIn('队号是', run(5, lambda rs: rs[1].update(team_idx=bad)))
        self.assertIn('没写站在', run(5, lambda rs: rs[1].pop('guardian')))

    def test_bleed_must_be_a_finite_number(self):
        """小A P1-4 的坏例：字符串、布尔、空、NaN、无穷、缺字段，写在 freeze 或行里，放不放行都返回 2、不抛异常"""
        gone = object()
        for bad in ('0.13', '0', '', True, False, None, [], {}, float('nan'), float('inf'), -float('inf'), gone):
            for spot in (lambda d: d['freeze'], lambda d: d['rows'][3]):
                def edit(d):
                    spot(d).pop('bleed')
                    if bad is not gone:
                        spot(d)['bleed'] = bad
                    d['rows'][5]['bleed'] = 0.13   # 跟正常数字混在一起
                for allow in (False, True):
                    text, data, rc = m.report(self.spec, self.merged(edit), allow_bleed=allow)
                    self.assertEqual((rc, 'rows' in data), (2, False), (bad, allow))
                    self.assertIn('bleed', text)
            row = {} if bad is gone else {'bleed': bad}
            for allow in (False, True):
                self.assertEqual(m.report(self.spec, self.merged(), {'up_22_jianxian_-': [{'bleed': 0.13}, row]}, allow)[2], 2, bad)
        self.assertEqual(m.report(self.spec, self.merged(lambda d: d.pop('freeze')), allow_bleed=True)[2], 2)

    def test_elastic_command_refuses_bleed(self):
        """走真的 elastic 命令：补量那批里有一条带假掉血（只写在 freeze、只写在行里、坏类型），返回 2，也不写进 elastic.json；放行收下的，事后不加开关照样拦"""
        s = importlib.util.spec_from_file_location('sim', Path(__file__).resolve().parent / '测试血量弹性.py')
        sim = importlib.util.module_from_spec(s)
        s.loader.exec_module(sim)
        run = self.merged()
        for j in run['jobs'].values():
            if j['each']['cell'] == self.cells[0]['cell']:
                next(iter(j['result'].values()))['rows'][0]['half'] = 2
        with tempfile.TemporaryDirectory() as tmp, mock.patch.object(m.cloud, 'state_dir', lambda name: Path(tmp) / name):
            for i, (head, row, args, want) in enumerate(((0.13, 0.0, [], 2), (0.0, 0.13, [], 2), (0.0, 0.0, [], 0), ('0.13', 0.0, [], 2), (0.0, False, ['--allow-bleed'], 2),
                                                         (0.13, 0.0, ['--allow-bleed'], m.CONTROL), (0.0, 0.13, ['--allow-bleed'], m.CONTROL))):
                name = 'b%d' % i
                d = Path(tmp) / name
                d.mkdir()
                (d / 'plan.json').write_text(json.dumps(self.spec))
                (d / 'merged.json').write_text(json.dumps(run))

                def fake(jobs, scene, nm):
                    out = {}
                    for i, (j, r) in enumerate(zip(jobs, sim.rows(len(jobs), const=sim.flat(30)))):
                        h, b = (head, row) if i == 1 else (0.0, 0.0)
                        doc = {'cell': j['each']['cell'], 'seed': j['seed'], 'freeze': dict(FREEZE, bleed=h), 'errors': [], 'rows': [dict(r, bleed=b, stand=dict(STAND))]}
                        out[j['id']] = {'seed': j['seed'], 'each': j['each'], 'ok': True, 'result': {'x.json': doc}}
                    (Path(tmp) / nm).mkdir()
                    (Path(tmp) / nm / 'merged.json').write_text(json.dumps({'jobs': out}))
                with mock.patch.object(m, 'run_local', fake), contextlib.redirect_stdout(io.StringIO()) as said:
                    self.assertEqual(m.main(['elastic', name, '--local'] + args), want)
                self.assertEqual((d / 'elastic.json').exists(), want != 2)
                self.assertEqual('bleed' in said.getvalue(), want != 0)
                if want == m.CONTROL:
                    with contextlib.redirect_stdout(io.StringIO()):
                        self.assertEqual(m.main(['report', name]), 2)


class ElasticWiring(unittest.TestCase):
    """血量弹性接进判线：算法本身在 测试血量弹性.py，这里只看接没接对"""
    def setUp(self):
        s = importlib.util.spec_from_file_location('sim', Path(__file__).resolve().parent / '测试血量弹性.py')
        self.sim = importlib.util.module_from_spec(s)
        s.loader.exec_module(self.sim)
        self.direct = self.sim.rows(6, const=self.sim.flat(30))
        self.share = self.sim.rows(6, const=self.sim.flat(5), prop=0.025)

    def run_cells(self, cells, raw):
        cells = {m.cell_key(c): c for c in cells}
        for k, e in m.judge_elastic(cells, raw).items():
            cells[k]['elastic'] = e
        out, alarms = m.judge(list(cells.values()))
        return out, [a['code'] for a in alarms]

    def test_settles_pending(self):
        up = lambda **kw: cell('up', 22, 'jianxian', [rows(10, 9, 8, half=2, **kw)] * 3)
        out, codes_ = self.run_cells([up()], {'up_22_jianxian_-': self.direct})
        self.assertEqual((out[0]['verdict'], codes_), ('过线', []))
        self.assertIn('弹性', m.hp_text(out[0]['sum']))
        out, codes_ = self.run_cells([up()], {'up_22_jianxian_-': self.share})
        self.assertEqual((out[0]['verdict'], codes_), ('不过线', ['hp_half']))
        out, codes_ = self.run_cells([up()], {'up_22_jianxian_-': self.direct[:2]})
        self.assertEqual((out[0]['verdict'], codes_), ('待判', ['hp_pending']))

    def test_split_result_wins(self):
        seeds = [rows(10, 9, 8, half=2) for _ in range(3)]
        seeds[0][0].update(trial=1, trial_phi=0.7)
        self.assertEqual(self.run_cells([cell('up', 22, 'jianxian', seeds)], {'up_22_jianxian_-': self.direct})[0][0]['verdict'], '不过线')

    def test_conflict_is_loud(self):
        raw = [dict(r, t538=1) for r in self.direct]
        got = self.run_cells([cell('up', 22, 'jianxian', [rows(10, 9, 8, half=2)] * 3)], {'up_22_jianxian_-': raw})
        self.assertIn('elastic_conflict', got[1])

    def test_small_fry_pooled(self):
        cs = [cell('co', 22, d, [rows(10, 10, 2, half=2)] * 3, line='485.119.22', tier='杂兵') for d in m.DIFF[:3]]
        out, _ = self.run_cells(cs, {m.cell_key(c): self.direct[i * 2:i * 2 + 2] for i, c in enumerate(cs)})
        self.assertEqual([r['verdict'] for r in out], ['过线'] * 3)
        self.assertIn('合并', m.hp_text(out[0]['sum']))


class PlanTests(unittest.TestCase):
    def test_trial_once_per_boss_cell(self):
        cells = m.plan('pilot')
        spec, _, jobs, _ = m.make_spec(argparse.Namespace(mode='pilot', name='x', seeds='1-3', floors=None, diffs=None, kinds=None, parts=1, n=None))
        got = [j['each']['cell'] for j in jobs if '--trial' in j['args']]
        self.assertEqual(len(got), len(set(got)))
        want = [c['cell'] for c in cells if c['cell'].endswith('_0') and (c['kind'] in ('up', 'lo', 'w4', 'ca') or c.get('tier') in m.TRIAL_TIERS)]
        self.assertEqual(sorted(got), sorted(want))
        self.assertFalse(any(c.get('tier') == '杂兵' and c['cell'] in got for c in cells))

    def test_counts(self):
        up = lambda mode: sum(c['kind'] == 'up' for c in m.plan(mode, kinds=['up'])) * 30
        self.assertEqual((up('pilot'), up('matrix'), up('knights')), (300, 2100, 1200))
        lo = [c for c in m.plan('pilot', [22], kinds=['lo']) if c['diff'] == 'zhengdao']
        self.assertEqual(len(lo) * 10 * 3, 300)
        cells = [c['cell'] for mode in ('pilot', 'matrix', 'knights') for c in m.plan(mode)]
        self.assertEqual(len(cells), len(set(cells)))
        self.assertFalse(any(',' in c or m.cloud.CJK.search(c) for c in cells))


if __name__ == '__main__':
    unittest.main()
