#!/usr/bin/env python3
"""天启篇数据校验.py 的回归：七印祭坛四张表的检查和跨表引用；第三批六张表（reforge、alien_gear、abyss_shelves、qiyin_equip、qiyin_show、qiyin_dragon_run）。

  python3 03_再刷重制_Godot/03_转换工具/测试天启篇数据校验.py

正例：对工程里的真表跑一遍全过（main 退出码 0）。
反例：每条新规则一个夹具：把真表抄进临时目录、改坏一处，把脚本的 DATA_DIR（和 TIANQI_GEAR_GD）指过去，确认能报出来。
"""
import contextlib
import copy
import importlib.util
import io
import json
from pathlib import Path
import shutil
import tempfile
import unittest

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location('tianqi_check', HERE / '天启篇数据校验.py')
chk = importlib.util.module_from_spec(spec)
spec.loader.exec_module(chk)

REAL_DIR = chk.DATA_DIR
REAL_GD = chk.TIANQI_GEAR_GD
NAMES = ('gear', 'drop', 'dragon', 'altar')
BATCH3 = ('reforge.json', 'alien_gear.json', 'abyss_shelves.json', 'qiyin_equip.json', 'qiyin_show.json', 'qiyin_dragon_run.json')
REFS3 = ('affix_table.json', 'rewards.json', 'qiyin_gear.json')  # 第三批跨表要读的参照表


def run(fn, *a):
    """跑检查函数，返回 (是否通过, 打印内容)。"""
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        ok = fn(*a)
    return ok, buf.getvalue()


class AbyssGearRules(unittest.TestCase):
    """T928：深渊货架不得为空、不得有没人能穿的（反向：改坏一处要报）。"""

    def bad(self, change):
        t = chk._read_table('abyss_gear.json')
        change(t)
        return ' '.join(chk.abyss_gear_rules(t))

    def setUp(self):
        if not (chk.DB_DIR / 'CodexMerchants.json').is_file():
            self.skipTest('没有生成数据')

    def test_real(self):
        self.assertEqual(self.bad(lambda t: None), '')

    def test_gear_rows(self):
        """T928 第 8、12 条：改的件和字段都得真有；特效条件写的件要登记过"""
        self.assertNotEqual(self.bad(lambda t: t['armors'].__setitem__('999999', {'quality': 8})), '')
        self.assertNotEqual(self.bad(lambda t: t['armors']['3774'].__setitem__('quality', 99)), '')
        self.assertNotEqual(self.bad(lambda t: t['weapons']['1108'].__setitem__('note_sub', [['没有这句', 'x']])), '')
        books = chk._read_table('general_books.json')
        self.assertEqual(chk.need_gear_rules(books), [])
        books['skills']['793']['damage']['conds'][0]['need'] = 'weapon:999999'
        self.assertIn('weapon:999999', ' '.join(chk.need_gear_rules(books)))

    def test_empty_shelf(self):
        self.assertIn('深渊货架不为空：图 160', self.bad(lambda t: t['shelves'].__setitem__('160', [])))

    def test_dead_on_shelf(self):
        self.assertIn('深渊货架没有没人能穿的：图 160', self.bad(lambda t: t['shelves']['160'].append('armor:1015')))
        self.assertIn('深渊货架没有没人能穿的：图 160', self.bad(lambda t: t['shelves']['160'].append('weapon:1526')))
        self.assertIn('深渊货架没有没人能穿的：图 37', self.bad(lambda t: t['remove'].remove('armor:1015')))

    def test_drops(self):
        self.assertIn('深渊怪掉落没有没人能穿的：149', self.bad(lambda t: t['drops'].pop('149')))
        self.assertIn('深渊怪原来掉装备的现在也掉：665', self.bad(lambda t: t['drops']['665']['swap'].__setitem__('armor:3783', '')))


class CardElemRules(unittest.TestCase):
    """T928 复核 P2-1：卡面写的元素百分比要等于实际（反向：漏写、写错、只写一半、登记过时都要报）。"""

    def setUp(self):
        if not (chk.DB_DIR / 'Armors.json').is_file():
            self.skipTest('没有生成数据')
        self.t, self.r, self.a = (chk._read_table(n) for n in ('gear_elem_amp.json', 'skill_rework.json', 'abyss_gear.json'))

    def bad(self):
        return ' '.join(chk.card_elem_rules(self.t, self.r, self.a))

    def test_real(self):
        self.assertEqual(self.bad(), '')

    def test_missing_final_text(self):
        """原来漏的那种：最终数值有、卡面没换"""
        self.t['armors']['157']['final'].pop('subs')
        self.assertIn('armor:157「仙灵饰品」卡面和实际对不上', self.bad())

    def test_heal_and_all(self):
        self.t['armors']['1196']['final']['amp']['10'] = 3
        self.t['armors']['3936']['final']['amp'].pop('1')
        self.a['armors'].pop('3936')
        out = self.bad()
        self.assertIn('armor:1196「圣疗挂坠」卡面和实际对不上', out)
        self.assertIn('armor:3936「古代遗迹护手」卡面写了元素增幅、实际没有', out)

    def test_wrong_element(self):
        self.a['armors'].pop('996')
        self.t['armors']['996']['final']['amp'] = {'3': 2}
        self.assertIn('armor:996「敲鱼短棍」卡面写了元素增幅、实际没有', self.bad())

    def test_stale_register(self):
        self.r['gear']['armor:3588'].setdefault('note_add', '')
        self.r['gear']['armor:3588']['note_add'] += '\n<passiveELUP10:5%>'
        self.assertIn('armor:3588 元素 10 已经不是', self.bad())

    def test_register_only_shrinks(self):
        """登记的底册：只剩专属治疗和测试武器。要加新的，先去补能力或改卡面"""
        base = {'armor:3588': (10,), 'armor:3614': (10,), 'armor:4306': (10,), 'armor:4513': (10,), 'weapon:1518': tuple(range(1, 10))}
        for k, v in chk.CARD_ELEM_MISSING.items():
            self.assertLessEqual(set(v), set(base.get(k, ())), k)

    def test_register_by_element(self):
        """登记了治疗的件，别的元素照查（原来整件跳过）"""
        self.r['gear']['armor:3588']['note_add'] = '\n<pos=APs text=神圣伤害+9% size=18>'
        self.assertIn('armor:3588「仁德」卡面写了元素增幅、实际没有：神圣伤害+9%，元素 [8]', self.bad())

    def test_t936_pieces(self):
        """补能力的件拿掉能力要报、删文字的件拿掉删除也要报"""
        for sec, k in (('armors', '328'), ('armors', '4079'), ('weapons', '1510'), ('weapons', '1523')):
            self.t[sec].pop(k)
            self.a[sec].pop(k)
        for k in ('127', '632', '4045', '4368', '122'):
            self.a['armors'].pop(k)
        self.t['armors']['2939']['final']['amp'].pop('8')
        self.t['armors']['2939']['amp'].pop('8')
        self.a['armors']['2939']['note_sub'] = [['<Element Amplify 8: \\+60%>', '']]
        out = self.bad()
        for k in ('armor:328', 'armor:4079', 'weapon:1510', 'weapon:1523', 'armor:127', 'armor:632', 'armor:4045', 'armor:4368', 'armor:122', 'armor:2939'):
            self.assertIn(k + '「', out)

    def test_unsaid(self):
        """有能力没写字的也报"""
        self.a['weapons'].pop('1563')
        self.a['armors']['1668'].pop('note_add')
        out = self.bad()
        self.assertIn('weapon:1563「负能大斧」有元素增幅、卡面没写：{1: 20}', out)
        self.assertIn('armor:1668「冰风魔术之裤」有元素增幅、卡面没写', out)

    def test_unsaid_words(self):
        def one(text, amp):
            return chk.card_elem_unsaid('<pos=APs text=%s size=18>' % text, amp)
        self.assertEqual(one('特效:物理+6%', {1: 6}), [])
        self.assertEqual(one('特效:物理+6%', {1: 7}), [1])
        self.assertEqual(one('特效:所有元素伤害+5%', {1: 5, 3: 5, 11: 5}), [])
        self.assertEqual(one('特效:物理攻击+6%', {1: 6}), [1])
        self.assertEqual(one('特效:全属性*110%', {2: 110}), [2])
        self.assertEqual(one('受到的寒冰伤害-5%', {3: 5}), [3])
        self.assertEqual(one('符石:石块(大地伤害+50%)', {3: 50}), [])

    def test_wide_words(self):
        def one(text):
            got = chk.card_elem_lines('<pos=APs text=%s size=18>' % text)
            return got[0][1] if got else {}
        every = {e: (99, 99) for e in range(1, 10)}
        self.assertEqual(one('全属性伤害+99%'), every)
        self.assertEqual(one('所有属性伤+99%'), every)
        self.assertEqual(one('寒冰伤害提高99%'), {3: (99, 99)})
        self.assertEqual(one('所有伤害提升 99%'), every)
        self.assertEqual(one('物伤、火伤+20%'), {1: (20, 20), 2: (20, 20)})
        self.assertEqual(one('寒冰、暗伤+20%'), {3: (20, 20), 9: (20, 20)})
        self.assertEqual(one('元素伤+28%'), {e: (28, 28) for e in range(2, 10)})
        self.assertEqual(one('奥术及黑暗元素伤害+2%'), {7: (2, 2), 9: (2, 2)})
        self.assertEqual(one('火焰，冰霜，雷电伤害+1%'), {2: (1, 1), 3: (1, 1), 5: (1, 1)})
        self.assertEqual(one('使其受到的所有伤害提高15%'), {})
        self.assertEqual(one('爆伤、终伤+300%'), {})

    def test_words(self):
        def one(text):
            got = chk.card_elem_lines('<pos=APs text=%s size=18>' % text)
            return got[0][1] if got else {}
        self.assertEqual(one('特效：火焰、寒冰伤害 +10%'), {2: (10, 10), 3: (10, 10)})
        self.assertEqual(one('特效:甲(除神圣及黑暗外，所有元素伤害+2%)'), {e: (2, 2) for e in range(2, 8)})
        self.assertEqual(one('特效:乙(所有伤害+15%～18%，暴击伤害+45%)'), {e: (15, 18) for e in range(1, 10)})
        self.assertEqual(one('套装(2)：物理伤害+5%'), {})


class AbyssWeaponRules(unittest.TestCase):
    """T931：启封深渊新武器表（反向：改坏一处要报）。"""

    def bad(self, change):
        t = chk._read_table('abyss_weapons.json')
        change(t['weapons'])
        return ' '.join(chk.abyss_weapons_rules(t))

    def test_real(self):
        self.assertEqual(self.bad(lambda w: None), '')

    def test_fields(self):
        self.assertIn('id 不重复', self.bad(lambda w: w[1].__setitem__('id', w[0]['id'])))
        self.assertIn('不认识的键', self.bad(lambda w: w[0].__setitem__('skil_pct', 5)))
        self.assertIn('特效代码认识', self.bad(lambda w: w[0]['effect'].__setitem__('code', 'x')))
        self.assertIn('特效参数齐', self.bad(lambda w: w[1]['effect'].pop('max')))
        self.assertIn('特效参数齐', self.bad(lambda w: w[0]['effect'].__setitem__('pct', 1.5)))
        self.assertIn('卡面写了每个参数的数', self.bad(lambda w: w[0]['effect'].__setitem__('pct', 16)))
        self.assertIn('element_pct', self.bad(lambda w: w[0].__setitem__('elements', [])))

    def test_replace_rows(self):
        """T932：原表就有的 28 层武器（replace）"""
        at = next(i for i, w in enumerate(chk._read_table('abyss_weapons.json')['weapons']) if w['id'] == 1858)
        self.assertIn('不写 shelf', self.bad(lambda w: w[at].__setitem__('shelf', 210)))
        self.assertIn('attack_element 只给', self.bad(lambda w: w[0].__setitem__('attack_element', 2)))
        self.assertIn('elements 是', self.bad(lambda w: w[at].__setitem__('elements', [14])))
        if (chk.DB_DIR / 'Weapons.json').is_file():
            self.assertIn('名字、类型、图标同原表', self.bad(lambda w: w[at].__setitem__('name', '火目')))
            self.assertIn('号在原表之外', self.bad(lambda w: w[at].pop('replace')))

    def test_drop_each(self):
        if not (chk.DB_DIR / 'CodexMerchants.json').is_file():
            self.skipTest('没有生成数据')
        g = chk._read_table('abyss_gear.json')
        self.assertEqual(chk.abyss_gear_rules(g), [])
        w = chk._read_table('abyss_weapons.json')
        w['weapons'][0]['shelf'] = 223
        self.assertIn('表外武器 8301', ' '.join(chk.abyss_gear_rules(g, None, w)))
        g['drops']['724']['add'].append(['weapon:8301', 0.2])
        self.assertIn('表外武器 8301', ' '.join(chk.abyss_gear_rules(g)))


class OffTableRules(unittest.TestCase):
    """T936：新状态、新技能、表外物品同一个号登记两次要报（T912 和 T928 都用过 10882）。"""

    def setUp(self):
        self.x = {f.name: f.read_text(encoding='utf-8') for f in chk.DATA_DIR.glob('*.json')}

    def bad(self):
        return ' '.join(chk.off_table_rules(self.x))

    def edit(self, fname, fn):
        t = json.loads(self.x[fname])
        fn(t)
        self.x[fname] = json.dumps(t, ensure_ascii=False)

    def test_real(self):
        self.assertEqual(self.bad(), '')

    def test_same_key_twice(self):
        """两条车道各登记一次、合并时两边都留：json.loads 只剩后一个，这里要报"""
        s = self.x['skill_rework.json']
        self.assertIn('"10882": {"from": 1759}', s)
        self.x['skill_rework.json'] = s.replace('"10882": {"from": 1759}', '"10882": {"from": 1759}, "10882": {"from": 222}')
        self.assertIn("skill_rework.json 同一个键写了两遍：['10882']", self.bad())

    def test_new_weapon_twice(self):
        self.edit('abyss_weapons.json', lambda t: t['weapons'][1].__setitem__('id', 8301))
        self.assertIn('weapons 表外号 8301 重复登记', self.bad())

    def test_state_in_code_range(self):
        self.edit('skill_rework.json', lambda t: t['new_states'].__setitem__('10945', {'from': 26}))
        self.assertIn('states 表外号 10945 重复登记', self.bad())

    def test_skill_two_tables(self):
        self.edit('skill_rework.json', lambda t: t['new_skills'].__setitem__('11301', {'from': 26}))
        self.assertIn('skills 表外号 11301 重复登记：skill_rework.new_skills、secret_books.skills', self.bad())

    def test_item(self):
        self.edit('jinran.json', lambda t: t.__setitem__('material_item', 3411))
        self.edit('secret_books.json', lambda t: t['skills']['11301'].__setitem__('item', 3305))
        self.assertIn('items 表外号 3411 重复登记', self.bad())
        self.assertIn('items 表外号 3305 重复登记', self.bad())

    def test_armor(self):
        self.edit('gear_table.json', lambda t: t['element_fabaos']['items'][-1].__setitem__('id', 8101))
        self.assertIn('armors 表外号 8101 重复登记', self.bad())


class PermanentTimedRules(unittest.TestCase):
    """T876：限时状态带 <Permanent> 要报；登记过的放行，登记过时也报。"""
    DB = [None, {'id': 1, 'name': '甲', 'note': '<Permanent>', 'autoRemovalTiming': 2}, {'id': 2, 'name': '乙', 'note': '<permanent>', 'autoRemovalTiming': 0}]

    def setUp(self):
        self.keep = chk.PERMANENT_TIMED_OK, chk.PERMANENT_TIMED_BASE, chk.PERMANENT_TIMED_PENDING
        chk.PERMANENT_TIMED_OK, chk.PERMANENT_TIMED_BASE, chk.PERMANENT_TIMED_PENDING = {}, frozenset(), set()

    def tearDown(self):
        chk.PERMANENT_TIMED_OK, chk.PERMANENT_TIMED_BASE, chk.PERMANENT_TIMED_PENDING = self.keep

    def ids(self, states, new=None, books=None, db=DB):
        out = chk.permanent_timed_rules({'states': states, 'new_states': new or {}}, {'states': books or {}}, db)
        return [int(x.split('「')[0].split()[1]) for x in out]

    def test_base(self):
        self.assertEqual(self.ids({}), [1])

    def test_removed(self):
        self.assertEqual(self.ids({'1': {'note_remove': ['Permanent']}}), [])

    def test_whole_battle_turned_timed(self):  # 整场的改成按回合，忘了去标记
        self.assertEqual(self.ids({'1': {'note_remove': ['Permanent']}, '2': {'turns': 2, 'auto': 2}}), [2])

    def test_timed_turned_whole_battle(self):
        self.assertEqual(self.ids({'1': {'auto': 0}}), [])

    def test_new_state(self):
        self.assertEqual(self.ids({'1': {'note_remove': ['Permanent']}, '10999': {'turns': 2}}, {'10999': {'from': 1}}), [10999])

    def test_books_and_note_add(self):
        self.assertEqual(self.ids({'1': {'note_remove': ['Permanent']}}, books={'1': {'note_add': '<Permanent>'}}), [1])

    def test_no_db(self):
        self.assertEqual(self.ids({'5': {'turns': 2, 'note_add': '<Permanent>'}}, db=None), [5])

    def test_registered(self):
        chk.PERMANENT_TIMED_OK = {1: '有依据'}
        self.assertEqual(self.ids({}), [])

    def test_base_list_not_for_reworked(self):  # 原版名单只管没改写行的
        chk.PERMANENT_TIMED_BASE = frozenset((1,))
        self.assertEqual(self.ids({}), [])
        self.assertEqual(self.ids({'1': {'turns': 3}}), [1])

    def test_stale(self):
        chk.PERMANENT_TIMED_OK = {1: '有依据', 2: '过时'}
        self.assertEqual(len(chk.permanent_timed_rules({}, {}, self.DB)), 1)


class SeqPhaseRules(unittest.TestCase):
    """T878：动作脚本改写要落在有这条命令的段；开头、收尾几段只许删、换命令。"""
    DB = [None, {'id': 1, 'yepSeq': {'setup': [['Add State 954', ['actors']]], 'whole': [['action effect', []]], 'target': [['Add State 7', ['target']]]}}, {'id': 2}]
    DROP = {'op': 'drop_cmd', 'match': 'Add State 954'}

    def bad(self, row, sid='1', db=DB):
        return chk.seq_phase_rules({'skills': {sid: row}}, db)

    def test_ok(self):
        self.assertEqual(self.bad({'setup_seq': [self.DROP]}), [])
        self.assertEqual(self.bad({'seq': [{'op': 'drop_cmd', 'match': 'Add State 7'}, {'op': 'drop_if', 'match': 'x'}]}), [])
        self.assertEqual(self.bad({'setup_seq': [{'op': 'replace_cmd', 'match': 'Add State 954', 'to': 'Add State 8'}, {'op': 'drop_cmd', 'match': 'Add State 8'}]}), [])

    def test_wrong_phase(self):  # 签弟忏悔第一次就是这么写的：seq 够不到 setup 段
        out = self.bad({'seq': [self.DROP]})
        self.assertEqual(len(out), 1)
        self.assertIn('在 setup 段', out[0])
        self.assertTrue(self.bad({'finish_seq': [self.DROP]}))

    def test_format(self):
        for ops in ([], {}, [{'op': 'keep_effects', 'n': 1}], [{'op': 'drop_cmd'}], [{'op': 'replace_cmd', 'match': 'Add State 954'}]):
            self.assertTrue(self.bad({'setup_seq': ops}), ops)
            self.assertTrue(self.bad({'setup_seq': ops}, db=None), ops)

    def test_no_script(self):
        self.assertTrue(self.bad({'setup_seq': [self.DROP]}, '2'))
        self.assertEqual(self.bad({'setup_seq': [self.DROP]}, db=None), [])


class TurnsTickRules(unittest.TestCase):
    """T899：写了几回合、解除时机却是 0（引擎不倒数，等于整场）要报。"""
    DB = [None, {'id': 1, 'name': '甲', 'autoRemovalTiming': 0}, {'id': 2, 'name': '乙', 'autoRemovalTiming': 2}]

    def bad(self, sp, sid='1', books=False):
        t, b = ({}, {'states': {sid: sp}}) if books else ({'states': {sid: sp}}, {})
        return chk.turns_tick_rules(t, b, self.DB)

    def test_never_ticks(self):
        self.assertEqual(len(self.bad({'turns': 3})), 1)
        self.assertEqual(len(self.bad({'turns': 3, 'auto': 0}, '2')), 1)
        self.assertEqual(len(self.bad({'turns': 3}, books=True)), 1)

    def test_ok(self):
        self.assertEqual(self.bad({'turns': 3, 'auto': 2}), [])
        self.assertEqual(self.bad({'turns': 3}, '2'), [])
        self.assertEqual(self.bad({'turns': 99}), [])  # 有意整场
        self.assertEqual(self.bad({}), [])


class SeqStateRules(unittest.TestCase):
    """T899：动作脚本、公共事件挂的状态，效果表和卡面都没写要报；进白名单的放行，白名单没理由、过时也报。"""
    ST = {7: {'id': 7, 'name': '破阵——炽魂'}}
    CE = {5: {'id': 5, 'list': [{'code': 313, 'parameters': [0, 1, 0, 7]}]}}

    def bad(self, row=None, seq=(['Add State 7', ['user']],), eff=(), white=None, drops=None, extra=None):
        db = [None, {'id': 1, 'yepSeq': {'whole': list(seq)}, 'effects': list(eff)}]
        t = {'skills': {'1': dict({'desc': ['造成伤害。']}, **(row or {})), **(extra or {})}}
        return chk.seq_state_rules(t, db, self.ST, self.CE, drops or {}, white or {})

    def test_hidden_state(self):
        out = self.bad()
        self.assertEqual(len(out), 1)
        self.assertIn('动作脚本 whole 段挂了状态 7', out[0])

    def test_written_or_dropped(self):
        self.assertEqual(self.bad({'desc': ['自身获得炽魂。']}), [])
        self.assertEqual(self.bad(eff=[{'code': 21, 'dataId': 7}]), [])
        self.assertEqual(self.bad({'seq': [{'op': 'drop_cmd', 'match': 'Add State 7'}]}), [])
        self.assertEqual(self.bad({'seq': [{'op': 'drop_if', 'match': 'isLearned'}]}, seq=(['if isLearned(9)', []], ['Add State 7', ['user']], ['end', []])), [])

    def test_condition_card(self):  # 条件里点名的被动写了就算写了
        seq = (['if user.isLearnedSkill(9)', []], ['Add State 7', ['user']], ['end', []])
        self.assertEqual(self.bad(seq=seq, extra={'9': {'desc': ['攻击后获得炽魂。']}}), [])
        self.assertEqual(len(self.bad(seq=seq, extra={'9': {'desc': ['攻击 +5%。']}})), 1)

    def test_common_event(self):
        eff = [{'code': 44, 'dataId': 5}]
        self.assertIn('公共事件 5', self.bad(seq=(), eff=eff)[0])
        self.assertEqual(self.bad(seq=(), eff=eff, drops={5: [[313, 7]]}), [])
        self.assertEqual(self.bad(seq=(), eff=eff, drops={5: [[313, -1]]}), [])

    def test_white(self):
        self.assertEqual(self.bad(white={'skills': {'1': {'7': '内部标记'}}}), [])
        self.assertEqual(self.bad(white={'states': {'7': '内部标记'}}), [])
        self.assertEqual(len(self.bad(white={'states': {'7': ''}})), 1)
        self.assertEqual(len(self.bad(seq=(), white={'skills': {'1': {'7': '内部标记'}}})), 1)

    def test_event_drops_parse(self):
        self.assertIn([333, 851], chk.event_drops()[1084])


class AffixSlotRules(unittest.TestCase):
    """T772：1～7 条、层上限、吸取次数、兵器组基础池 ≥ 7、七印七条。"""
    def setUp(self):
        load = lambda n: json.loads((chk.DATA_DIR / n).read_text(encoding='utf-8'))
        self.t, self.d, self.g = load('affix_table.json'), load('qiyin_drop.json'), load('qiyin_gear.json')

    def bad(self, text):
        out = chk.affix_slot_rules(self.t, self.d, self.g)
        self.assertTrue(any(text in x for x in out), out)

    def test_ok(self):
        self.assertEqual(chk.affix_slot_rules(self.t, self.d, self.g), [])

    def test_slots(self):
        self.t['qualities'][6]['slots'] = 6
        self.bad('shenhua 随机词条')

    def test_caps(self):
        self.t['qualities'][5]['per_item_max']['legendary'] = 2
        self.bad('buxiu 特效上限')

    def test_absorb(self):
        self.t['qualities'][3]['absorb'] = 1
        self.bad('shishi 吸取')

    def test_pool(self):
        k = next(a for a in self.t['affixes'] if a['layer'] == 'base' and a['tag'] == 'atk')
        self.t['affixes'].remove(k)
        self.bad('兵器组基础池')

    def test_qiyin(self):
        self.d['grades']['slots'] = 3
        self.bad('qiyin_drop.grades.slots')
        self.g['weapon_rule']['affixes']['slots'] = 3
        self.bad('qiyin_gear.weapon_rule')
        self.d['grades']['true_rest'] = {'grade': 'x', 'upgrade_chance': 2}
        self.bad('true_rest')


class ResistRules(unittest.TestCase):
    """T889 启封防御公式基准表、结算归类表"""

    def setUp(self):
        self.b, self.k = (json.loads((chk.DATA_DIR / n).read_text(encoding='utf-8')) for n in ('resist_base.json', 'damage_kinds.json'))

    def bad(self, text):
        out = chk.resist_base_rules(self.b) + chk.damage_kinds_rules(self.k)
        self.assertTrue(any(text in x for x in out), out)

    def test_ok(self):
        self.assertEqual(chk.resist_base_rules(self.b) + chk.damage_kinds_rules(self.k), [])

    def test_missing_floor(self):
        del self.b['base']['17']
        self.bad('1～36 层各一个正整数')

    def test_not_int(self):
        self.b['std_resist']['3'] = 450.5
        self.bad('std_resist 是')

    def test_drop(self):
        self.b['base']['20'] = 1
        self.bad('base 随层不降')

    def test_map_floor(self):
        self.b['horsemen']['body'] = 40
        self.bad('horsemen')

    def test_foe_set(self):
        self.b['foe_set'] = {'2020': [22], '2015': []}
        self.assertEqual(chk.resist_base_rules(self.b), [])
        bads = [{'虎面剑客': [22]}, {'2020': 22}, {'2020': [40]}, {'2020': [22, 22]}]
        if chk._db_ids('Enemies.json'):  # 云端没有转换产物时不查敌人号
            bads.append({'99999999': [22]})
        for bad in bads:
            self.b['foe_set'] = bad
            self.bad('foe_set')

    def test_second_floor_table(self):
        self.b['maps'] = {'69': 21}
        self.bad('不在这里另写一份')

    def test_kind_type(self):
        self.k['skills']['7327']['type'] = 'fixed'
        self.bad('skills/7327')

    def test_too_many_true(self):
        for s in ('5135', '5136', '5137'):
            self.k['skills'][s]['type'] = 'true'
        self.bad('不超过 3 个')

    def test_true_needs_why(self):
        del self.k['mechs']['state:106']['why']
        self.bad('mechs/state:106')


class HpLossRules(unittest.TestCase):
    """T889 返工：直接扣血没登记就报"""

    def setUp(self):
        self.reg = json.loads(chk.HP_LOSS_REG.read_text(encoding='utf-8'))
        self.mechs = json.loads((chk.DATA_DIR / 'damage_kinds.json').read_text(encoding='utf-8'))['mechs']
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        (self.root / 'core').mkdir()

    def tearDown(self):
        self.tmp.cleanup()

    def run_on(self, code, sites):
        (self.root / 'core' / 'x.gd').write_text(code, encoding='utf-8')
        found = chk.hp_loss_sites(self.root)
        return chk.hp_loss_rules({'sites': sites}, found, chk.hp_loss_bodies(self.root, found), self.mechs)

    def test_current_ok(self):
        sites = chk.hp_loss_sites(chk.MODES_DIR)
        self.assertEqual(chk.hp_loss_rules(self.reg, sites, chk.hp_loss_bodies(chk.MODES_DIR, sites), self.mechs), [])

    def test_every_write_form_is_seen(self):
        for line in ('t.hp -= v', 't.hp = maxf(0.0, t.hp - v)', 'logic.gain_hp(t, -v)', 'rc.gain(t, "hp", -v)', 'logic.actors[i].hp -= v',
                     'execute_hp_damage(u, t, v, false)', 'logic.horseman_strike(u, t, sk, v, false)', '_lose_hp(logic, t, v, logs)',
                     'res.set_resource(t, "hp", 0.0)', 'logic.sequence_gain(t, "HP", -v)', 'b.set("hp", v)'):
            bad = self.run_on('static func new_hit(logic, u, t, v):\n\t%s  # 注释\n' % line, {})
            self.assertTrue(any('没登记' in b for b in bad), line)

    def test_heal_and_comment_ignored(self):
        self.assertEqual(self.run_on('func a(t):\n\t# t.hp -= 1\n\tt.hp = minf(t.mhp, t.hp + 5)\n\tt.hp = t.mhp\n\tif t.hp == 1.0:\n\t\tpass\n', {}), [])

    def test_second_write_in_registered_func(self):
        row = {'core/x.gd::a': {'kind': '公共出口', 'n': 1, 'why': '测试'}}
        self.assertEqual(self.run_on('func a(t, v):\n\tt.hp -= v\n', row), [])
        self.assertTrue(self.run_on('func a(t, v):\n\tt.hp -= v\n\tt.hp -= v\n', row))

    def test_stat_needs_resist(self):
        row = {'core/x.gd::a': {'kind': '按面板', 'n': 1, 'why': '测试', 'mechs': ['state:894']}}
        self.assertTrue(any('没过抗性' in b for b in self.run_on('func a(t, v):\n\tt.hp -= v\n', row)))
        self.assertEqual(self.run_on('func a(t, v):\n\tt.hp -= v * XTianqiResist.mech_rate(null, t, t, "state:894")\n', row), [])
        row['core/x.gd::a']['mechs'] = ['没有这个']
        self.assertTrue(any('不在 damage_kinds' in b for b in self.run_on('func a(t, v):\n\tt.hp -= v * mech_rate(t)\n', row)))


class SkillLevelRules(unittest.TestCase):
    """T873 技能等级词条"""

    def setUp(self):
        d = chk.DATA_DIR
        self.t, self.x, self.g = (json.loads((d / n).read_text(encoding='utf-8')) for n in ('affix_table.json', 'affix_text.json', 'skill_groups.json'))

    def bad(self, text):
        out = chk.skill_level_rules(self.t, self.x, self.g)
        self.assertTrue(any(text in x for x in out), out)

    def test_ok(self):
        self.assertEqual(chk.skill_level_rules(self.t, self.x, self.g), [])

    def test_odds(self):
        self.t['skill_level']['special_odds']['bingqi']['zhengdao'] = 0.9
        self.bad('留得出基础层')

    def test_entrance(self):
        self.t['affixes'].append(self.t['skill_level']['affix'])
        self.bad('不进 affixes')

    def test_raven(self):
        self.g['actors']['167']['groups'].append({'root': 10127, 'type': '功能'})
        self.bad('渡鸦')

    def test_sukuna(self):
        for g in self.g['actors']['172']['groups']:
            g.pop('source', None)
        self.bad('宿傩')


class SkillPeakRules(unittest.TestCase):
    """T884 技能 11～13 级"""

    def setUp(self):
        d = chk.DATA_DIR
        self.t, self.g, self.a = (json.loads((d / n).read_text(encoding='utf-8')) for n in ('skill_peak.json', 'skill_groups.json', 'affix_table.json'))

    def bad(self, text):
        out = chk.skill_peak_rules(self.t, self.g, self.a)
        self.assertTrue(any(text in x for x in out), out)

    def test_ok(self):
        self.assertEqual(chk.skill_peak_rules(self.t, self.g, self.a), [])

    def test_numbers(self):
        self.t['damage_per_level'] = 1
        self.bad('damage_per_level')
        self.t['carry']['大招'] = 0.1
        self.bad('大招不低于爆发')
        self.t['function_cost_step'] = 0.2
        self.bad('不到一半')

    def test_level_cap(self):
        self.a['skill_level']['max_level'] = 12
        self.bad('affix_table.skill_level')

    def test_extend(self):
        self.t['extend']['999999'] = [1]
        self.bad('在归并表里')
        ultimate = next(g['root'] for x in self.g['actors'].values() for g in x['groups'] if g['type'] == '大招')
        self.t['extend'][str(ultimate)] = [1]
        self.bad('只给功能招')

    def test_carry_types(self):
        self.t['carry_types'].append('大招')
        self.bad('余势不给')


class SkillCategoryRules(unittest.TestCase):
    """T893／T897 技能两轴分类系统"""

    def setUp(self):
        d = chk.DATA_DIR
        self.t, self.g, self.r, self.b = (
            json.loads((d / n).read_text(encoding='utf-8'))
            for n in ('skill_categories.json', 'skill_groups.json', 'skill_rework.json', 'general_books.json')
        )

    def bad(self, text):
        out = chk.skill_categories_rules(self.t, self.g, self.r, self.b)
        self.assertTrue(any(text in x for x in out), out)

    def test_ok(self):
        self.assertEqual(chk.skill_categories_rules(self.t, self.g, self.r, self.b), [])

    def test_color_collision_and_badge_dup(self):
        self.t['tiers']['fanji']['color'] = '#f47c7c'
        self.bad('不撞属性/品质色')
        self.t['tiers']['fanji']['color'] = '#c8c4bc'
        self.t['roles']['damage']['badge'] = self.t['tiers']['fanji']['badge']
        self.bad('角标非空不重复')

    def test_non_damage_tiers_must_cover_all(self):
        self.t['non_damage_tiers'].pop('313')
        self.bad('每个主动招必须有档次和用途')
        self.t['non_damage_tiers']['313'] = 'tianji'
        self.t['non_damage_tiers']['999999'] = 'fanji'
        self.bad('精确覆盖全部非伤害归并招且无多余键')

    def test_extra_overlap_and_missing_axes(self):
        self.t['extra_skills']['actor_missing']['101'] = {'tier': 'fanji', 'role': 'damage'}
        self.bad('不与 skill_groups 重叠')
        self.t['extra_skills']['actor_missing'].pop('101')
        self.t['extra_skills']['actor_missing']['10127'] = {'tier': 'tianji'}
        self.bad('每个主动招必须有档次和用途')
        self.t['extra_skills']['actor_missing']['10127'] = {'tier': 'tianji', 'role': 'support'}
        self.t['extra_skills']['gear_active'].pop('345')
        self.bad('装备/套装主动招')

    def test_internal_role_map_missing(self):
        self.t['internal_role_map'].pop('爆发')
        self.bad('覆盖 skill_groups')

    def test_damage_role_tip_must_be_empty(self):
        self.t['roles']['damage']['tip'] = '冗余说明'
        self.bad('不写冗余提示')

    def test_panel_detail_only(self):
        self.t['panel_overrides']['3493']['detail_only'] = 1
        self.bad('panel_overrides 字段合法')
        self.t['panel_overrides']['3493'] = {'desc': '甩出骨链。', 'detail_only': True}  # 清空了解释，自己又没写
        self.bad('panel_overrides 字段合法')

    def test_followup_sub_and_dual_attack(self):
        self.t['followup_sub_ids'].append(999999)
        self.bad('followup_sub_ids 均已在分类表中登记')
        self.t['followup_sub_ids'].pop()
        self.t['dual_attack_book_tiers']['999999'] = 'fanji'
        self.bad('dual_attack_book_tiers 均在 skill_groups.attack_shared 中')
        self.t['dual_attack_book_tiers'].pop('999999')
        self.t['dual_attack_book_tiers']['3897'] = 'basic'
        self.bad('dual_attack_book_tiers 为非空字典且值全为凡／玄／天技')


class GuardianPhase4Rules(unittest.TestCase):
    def test_ok_and_absent(self):
        self.assertEqual(chk.guardian_phase4_rules(None), [])
        g = {'hp_base': {'1': 866, '34': 5960000}, 'atk_scale': {'5': 0.2}, 'resist': {'19': 29800}, 'focus': {'20': {'skill': 3560, 'scale': 1.5}}}
        self.assertEqual(chk.guardian_phase4_rules(g), [])

    def test_bad_focus(self):
        self.assertTrue(chk.guardian_phase4_rules({'focus': {'3': {'skill': 1, 'scale': 1.0}}}))
        self.assertTrue(chk.guardian_phase4_rules({'focus': {'20': {'skill': 0, 'scale': 1.0}}}))
        self.assertTrue(chk.guardian_phase4_rules({'focus': {'20': {'skill': 9, 'scale': -1}}}))
        self.assertTrue(chk.guardian_phase4_rules({'focus': {'20': {'skill': 9}}}))
        self.assertEqual(chk.guardian_phase4_rules({'focus': {'12': {'skill': 661, 'scale': 1.5, 'single': 1}}}), [])   # T363
        self.assertTrue(chk.guardian_phase4_rules({'focus': {'12': {'skill': 661, 'scale': 1.5, 'single': 2}}}))
        self.assertTrue(chk.guardian_phase4_rules({'focus': {'12': {'skill': 661, 'scale': 1.5, 'single': True}}}))
        ok = {'skills': [3805], 'pct': {'xunchang': 50, 'jianxian': 100, 'jiusi': 150, 'lianyu': 200, 'zhengdao': 300}}   # T392
        self.assertEqual(chk.guardian_phase4_rules({'lifesteal_cap': ok}), [])
        self.assertTrue(chk.guardian_phase4_rules({'lifesteal_cap': dict(ok, pct={'jianxian': 1.5})}))   # 不是整数
        self.assertTrue(chk.guardian_phase4_rules({'lifesteal_cap': dict(ok, pct={'hard': 100})}))   # 难度键不认识
        self.assertTrue(chk.guardian_phase4_rules({'lifesteal_cap': dict(ok, pct={'xunchang': 50, 'zhengdao': 300})}))   # 五档不齐（T392 核 P3-3）
        self.assertTrue(chk.guardian_phase4_rules({'lifesteal_cap': dict(ok, pct=dict(ok['pct'], hard=100))}))   # 多了不认识的键
        self.assertTrue(chk.guardian_phase4_rules({'lifesteal_cap': dict(ok, skills=[])}))
        self.assertTrue(chk.guardian_phase4_rules({'lifesteal_cap': dict(ok, extra=1)}))
        dp = {'_note': 'x', '22': {'177': 15, '91': 13}}   # T402
        self.assertEqual(chk.guardian_phase4_rules({'dot_pct': dp}), [])
        self.assertTrue(chk.guardian_phase4_rules({'dot_pct': {'22': {'177': 15.5}}}))   # 不是整数
        self.assertTrue(chk.guardian_phase4_rules({'dot_pct': {'22': {'177': 0}}}))
        self.assertTrue(chk.guardian_phase4_rules({'dot_pct': {'22': {'177': 101}}}))
        self.assertTrue(chk.guardian_phase4_rules({'dot_pct': {'35': {'177': 15}}}))   # 层号越界
        self.assertTrue(chk.guardian_phase4_rules({'dot_pct': {'22': {'x': 15}}}))
        self.assertTrue(chk.guardian_phase4_rules({'dot_pct': {'22': {}}}))
        self.assertTrue(chk.guardian_phase4_rules({'dot_pct': []}))   # T402 P2-1：非字典不崩（报错串 %% 转义）
        self.assertTrue(chk.guardian_phase4_rules({'dot_pct': 'bad'}))

    def test_bad_tables(self):
        self.assertTrue(chk.guardian_phase4_rules({'hp_base': {'35': 1}}))
        self.assertTrue(chk.guardian_phase4_rules({'atk_scale': {'5': 0}}))
        self.assertTrue(chk.guardian_phase4_rules({'oops': {}}))

    def test_boss_neg_hrg_cap_rules(self):
        base = {'combat_rules': {'base_damage': 0.5, 'enemy_hp_pct': 40, 'boss_hp_temp_unit': {'crit': 100, 'no_crit': 100},
                                 'debuff_luck': {'swing_pct': 25, 'std': [[1, 231], [30, 2995]]}}}
        self.assertEqual(chk.combat_rules_phase4_rules(base), [])
        for bad_l in (None, {'swing_pct': 2.5, 'std': [[1, 1]]}, {'swing_pct': 25, 'std': []}, {'swing_pct': 25, 'std': [[5, 9], [1, 9]]}, {'swing_pct': 25, 'std': [[1, 0]]}):  # T1020
            self.assertTrue(chk.combat_rules_phase4_rules({'combat_rules': dict(base['combat_rules'], debuff_luck=bad_l)}), repr(bad_l))
        # T1020 返修 1：标准幸运跟着基准线表走，表变了没同步、摆幅被改、难度之间不一致都报错
        line = {'base': {str(f): {d: {'L': v} for d in 'ab'} for f, v in ((1, 231), (2, 231), (5, 359), (30, 2995))}}
        ok = {'combat_rules': {'debuff_luck': {'swing_pct': 25, 'std': [[1, 231], [5, 359], [30, 2995]]}}}
        self.assertEqual(chk.debuff_luck_source_rules(ok, line), [])
        moved = json.loads(json.dumps(line)); moved['base']['5'] = {d: {'L': 360} for d in 'ab'}
        split = json.loads(json.dumps(line)); split['base']['5']['b']['L'] = 1
        swing = json.loads(json.dumps(ok)); swing['combat_rules']['debuff_luck']['swing_pct'] = 26
        for t, b in ((ok, moved), (ok, split), (ok, {}), (swing, line)):
            self.assertTrue(chk.debuff_luck_source_rules(t, b))
        self.assertEqual(chk.debuff_luck_source_rules(json.loads((chk.PROJECT / 'modes/xiyou/tianqi_data/balance_table.json').read_text(encoding='utf-8')),
                                                      json.loads(chk.LUCK_BASELINE.read_text(encoding='utf-8'))), [])
        # T996（D569）：K 写整数百分比、0.05～1.0（含 1.0）；enemy_hp_pct 10～100 整数
        for ok_k in (0.13, 0.5, 0.99, 1, 1.0):
            self.assertEqual(chk.combat_rules_phase4_rules({'combat_rules': dict(base['combat_rules'], base_damage=ok_k)}), [], repr(ok_k))
        for bad_k in (0.555, 0.04, 1.01, 1.25, True, '0.5', None):
            self.assertTrue(chk.combat_rules_phase4_rules({'combat_rules': dict(base['combat_rules'], base_damage=bad_k)}), repr(bad_k))
        for ok_h in (10, 40, 100):
            self.assertEqual(chk.combat_rules_phase4_rules({'combat_rules': dict(base['combat_rules'], enemy_hp_pct=ok_h)}), [], repr(ok_h))
        for bad_h in (0, 9, 101, 40.0, True, '40'):
            self.assertTrue(chk.combat_rules_phase4_rules({'combat_rules': dict(base['combat_rules'], enemy_hp_pct=bad_h)}), repr(bad_h))
        self.assertEqual(chk.combat_rules_phase4_rules({'combat_rules': dict(base['combat_rules'], boss_neg_hrg_cap_pct=5)}), [])
        for bad_v in (0, -5, 101, 5.5, True, '5', []):
            self.assertTrue(chk.combat_rules_phase4_rules({'combat_rules': dict(base['combat_rules'], boss_neg_hrg_cap_pct=bad_v)}), repr(bad_v))
        self.assertTrue(chk.combat_rules_phase4_rules({'combat_rules': dict(base['combat_rules'], boss_neg_hrg_cap_extdot_states=[243])}))  # T944：点名表停用


class RealTables(unittest.TestCase):
    def test_real_tables_pass(self):
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            code = chk.main([])
        self.assertEqual(code, 0, buf.getvalue())
        for n in NAMES:
            self.assertIn('qiyin_%s.json 规则自检：通过' % n, buf.getvalue())
        self.assertIn('跨表引用：通过', buf.getvalue())
        for f in BATCH3:
            self.assertIn('%s 规则自检：通过' % f, buf.getvalue())

    def test_coef_decimal_exempt_matches_round_script(self):
        # T565（D295）：取整破例名单两边一致；10718 怒战留 1.2、不在 tune.D200 里；别的小数系数照旧报
        rs = importlib.util.spec_from_file_location('tq_round', HERE / '天启篇系数取整.py')
        rm = importlib.util.module_from_spec(rs)
        rs.loader.exec_module(rm)
        self.assertEqual(set(rm.KEEP_DECIMAL), chk.COEF_DECIMAL_EXEMPT)
        table = chk._load_opt('skill_rework.json')
        self.assertNotIn('10718', table['tune']['D200']['skills'])
        self.assertEqual(chk.apply_skill_tune(table)['skills']['10718']['damage']['coef'], 1.2)
        self.assertEqual(chk.coef_integer_rules(table), [])
        bad = copy.deepcopy(table)
        bad['skills']['99919'] = {'name': '夹具', 'damage': {'stats': {'atk': 1}, 'coef': 1.2}, 'desc': []}
        self.assertTrue(any('skills/99919/damage/coef' in b for b in chk.coef_integer_rules(bad)))

    def test_quality_keys_parsed_from_gd(self):
        q = chk.quality_keys()
        self.assertEqual(len(q), 7)
        self.assertIn('buxiu', q)

    def test_order_parsed_from_gd(self):
        order = chk.tianqi_gear_order()
        self.assertIn(17, order)
        self.assertIn(3, order)


class QiyinFixture(unittest.TestCase):
    """临时目录里放四张真表的副本，各用例改坏一处。"""

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix='qiyin_check_'))
        self.t = {n: json.loads((REAL_DIR / ('qiyin_%s.json' % n)).read_text(encoding='utf-8')) for n in NAMES}
        chk.DATA_DIR = self.tmp
        chk.TIANQI_GEAR_GD = REAL_GD

    def tearDown(self):
        chk.DATA_DIR = REAL_DIR
        chk.TIANQI_GEAR_GD = REAL_GD
        shutil.rmtree(self.tmp, ignore_errors=True)

    def write(self, skip=()):
        for n, t in self.t.items():
            if n not in skip:
                (self.tmp / ('qiyin_%s.json' % n)).write_text(json.dumps(t, ensure_ascii=False), encoding='utf-8')

    def fails(self, name, needle, skip=()):
        """name 是表名或 'refs'；断言检查不过且输出里有 needle。"""
        self.write(skip)
        if name == 'refs':
            ok, out = run(chk.check_qiyin_refs, None)
        else:
            ok, out = run(chk.check_qiyin, name)
        self.assertFalse(ok, out)
        self.assertIn(needle, out)
        return out

    def passes(self, name):
        self.write()
        ok, out = run(chk.check_qiyin_refs, None) if name == 'refs' else run(chk.check_qiyin, name)
        self.assertTrue(ok, out)

    # 夹具本身没坏
    def test_copy_passes(self):
        for n in NAMES:
            self.passes(n)
        self.passes('refs')

    # 表不在就跳过、算通过
    def test_missing_table_skips(self):
        for n in NAMES:
            ok, out = run(chk.check_qiyin, n)
            self.assertTrue(ok)
            self.assertIn('跳过', out)
        ok, out = run(chk.check_qiyin_refs, None)
        self.assertTrue(ok)
        self.assertIn('跳过', out)

    # 不认识的键不报错
    def test_unknown_keys_ok(self):
        for n, t in self.t.items():
            t['future_field'] = {'whatever': 'x', 'seal': 'qing', 'part': 'tail'}
        self.t['gear']['sets']['bai']['new_thing'] = True
        self.t['drop']['boss_set']['new_param'] = 'x'
        for n in NAMES:
            self.passes(n)
        self.passes('refs')

    # ---- D205（Kyo 11-18）：数值不用避开 4，带 4 的数照常通过 ----
    def test_four_allowed_d205(self):
        self.t['gear']['set_rule']['level'] = 84
        self.t['drop']['boss_set']['pity_misses'] = 24
        self.t['dragon']['fight']['max_hp_jianxian'] = 2400000
        self.t['altar']['keys']['first_open'] = 4
        for n in ('gear', 'drop', 'dragon', 'altar'):
            self.passes(n)

    # ---- 印键只有七个 ----
    def test_seal_key_gear(self):
        self.t['gear']['weapons'][0]['seal'] = 'qing'
        self.fails('gear', 'weapons.seal 里有 qing')

    def test_seal_key_drop(self):
        self.t['drop']['floor_first_kill']['31'] = ['bai', 'qing']
        self.fails('drop', 'floor_first_kill.31 里有 qing')

    def test_seal_key_dragon(self):
        self.t['dragon']['fight']['reveal_order'][6] = 'qing'
        self.fails('dragon', 'fight.reveal_order 里有 qing')

    def test_seal_key_altar(self):
        self.t['altar']['unlock']['mo']['after_seals'].append('qing')
        self.fails('altar', 'unlock.mo.after_seals 里有 qing')

    # ---- 部位键只有六个 ----
    def test_part_key_gear(self):
        self.t['gear']['sets']['hong']['pieces'][0]['part'] = 'tail'
        self.fails('gear', 'sets.hong.pieces 里有 tail')

    def test_part_key_drop(self):
        self.t['drop']['parts'].append('tail')
        self.fails('drop', '部位键只有')

    def test_part_key_dragon(self):
        self.t['dragon']['reward']['set_parts'][0] = 'neck'
        self.fails('dragon', 'reward.set_parts 里有 neck')

    def test_part_key_altar(self):
        self.t['altar']['names']['parts']['tail'] = '尾巴'
        self.fails('altar', 'names.parts 里有 tail')

    # ---- 几率在 0～1 ----
    def test_chance_drop_by_difficulty(self):
        self.t['drop']['boss_weapon']['chance']['zhengdao'] = 1.5
        self.fails('drop', '几率在 0～1：/boss_weapon/chance')

    def test_chance_dragon_negative(self):
        self.t['dragon']['reward']['weapon_chance'] = -0.1
        self.fails('dragon', '几率在 0～1：/reward/weapon_chance')

    def test_chance_altar_percent_written(self):
        self.t['altar']['keys']['refund_chance'] = 33
        self.fails('altar', '几率在 0～1：/keys/refund_chance')

    # ---- 权重非负且不全为 0 ----
    def test_weights_negative(self):
        self.t['gear']['grade_weights']['fine'] = -1
        self.fails('gear', '权重非负：/grade_weights')

    def test_weights_all_zero(self):
        self.t['drop']['grades']['weights'] = {'putong': 0, 'shangpin': 0, 'ji': 0}
        self.fails('drop', '权重不全为 0：/grades/weights')

    def test_single_weight_negative(self):
        self.t['drop']['boss_set']['owned_part_weight'] = -0.5
        self.fails('drop', '权重非负：/boss_set/owned_part_weight')

    # ---- qiyin_gear：类型号对 ORDER、件数 ----
    def test_part_etype_not_in_order(self):
        for p in self.t['gear']['parts']:
            if p['key'] == 'head':
                p['etype'] = 11
        self.fails('gear', '部位类型号在 tianqi_gear.gd 的 ORDER 里：head')

    def test_piece_etype_differs_from_part(self):
        self.t['gear']['sets']['bai']['pieces'][0]['etype'] = 9
        self.fails('gear', '套装件类型号同部位：bai head')

    def test_order_read_from_gd(self):
        gd = self.tmp / 'tianqi_gear.gd'
        gd.write_text('const ORDER := [1, 2, 3, 4, 6, 8, 5, 7, 9, 10, 13, 16]\n', encoding='utf-8')
        chk.TIANQI_GEAR_GD = gd
        self.fails('gear', '神器类型号在 ORDER 里')

    def test_seven_sets(self):
        del self.t['gear']['sets']['mo']
        self.fails('gear', '套装七套')

    def test_six_pieces(self):
        self.t['gear']['sets']['hui']['pieces'].pop()
        self.fails('gear', '套装 hui 有 6 件')

    def test_thirteen_weapons(self):
        self.t['gear']['weapons'].pop()
        self.fails('gear', '毕业武器 13 把')

    def test_five_artifacts(self):
        a = copy.deepcopy(self.t['gear']['artifacts'][0])
        a['key'] = 'extra'
        self.t['gear']['artifacts'].append(a)
        self.fails('gear', '神器 5 件')

    # ---- 跨表引用 ----
    def test_ref_set_missing(self):
        del self.t['gear']['sets']['zhen']
        self.fails('refs', 'qiyin_drop.json 的套装在 qiyin_gear 的 sets 里')

    def test_ref_seal_missing(self):
        self.t['gear']['seals'] = [s for s in self.t['gear']['seals'] if s['key'] != 'mo']
        out = self.fails('refs', 'qiyin_altar.json 的印在 qiyin_gear 的 seals 里')
        self.assertIn('qiyin_dragon.json 的印', out)

    def test_ref_part_missing(self):
        self.t['gear']['parts'] = [p for p in self.t['gear']['parts'] if p['key'] != 'feet']
        out = self.fails('refs', 'qiyin_drop.json 的部位在 qiyin_gear 的 parts 里')
        self.assertIn('qiyin_dragon.json 的部位', out)
        self.assertIn('qiyin_altar.json 的部位', out)

    def test_ref_artifact_drop(self):
        self.t['drop']['artifact']['keys'].append('nope')
        self.fails('refs', 'qiyin_drop.json 的神器在 qiyin_gear 的 artifacts 里')

    def test_ref_artifact_dragon(self):
        self.t['dragon']['reward']['artifacts'][0] = 'nope'
        self.fails('refs', 'qiyin_dragon.json 的神器在 qiyin_gear 的 artifacts 里')

    def test_ref_weapon_class_unknown(self):
        self.t['drop']['weapon_classes']['bai'].append('鞭')
        self.fails('refs', 'qiyin_drop.json 的武器类型在 qiyin_gear 的 weapon_types 里')

    def test_ref_weapon_class_vs_school(self):
        self.t['drop']['weapon_classes']['bai'] = ['剑', '斧']
        self.fails('refs', 'qiyin_drop.json 的武器类型同 qiyin_gear 的流派')

    def test_ref_skips_missing_other_tables(self):
        self.t['drop']['artifact']['keys'].append('nope')
        self.write(skip=('drop',))
        ok, out = run(chk.check_qiyin_refs, None)
        self.assertTrue(ok, out)


def _set(path, value):
    """返回一个改坏函数：按路径（键或下标）把那一处改成 value；value 是 DEL 就删掉。"""
    def f(t):
        for k in path[:-1]:
            t = t[k]
        if value is DEL:
            del t[path[-1]]
        else:
            t[path[-1]] = value
    return f


DEL = object()


def _seq(*fns):
    def f(t):
        for fn in fns:
            fn(t)
    return f


# (表, 改坏法, 输出里应有的字)。每条规则一个反例；表名不带 .json；'ref:xxx' 表示改的是参照表 xxx。
BATCH3_CASES = [
    # reforge.json
    ('reforge', _set(['costs'], []), 'costs 是非空列表'),
    ('reforge', _set(['costs', 0], -1), 'costs 都是非负整数'),
    ('reforge', _set(['costs', 0], 1.5), 'costs 都是非负整数'),
    ('reforge', _set(['costs', 3], 2000), 'costs 随阶不降'),
    ('reforge', _set(['costs'], [1000, 3000, 6000, 10000, 20000]), 'costs 档数不超过 affix_table 的阶数'),
    ('reforge', _set(['allow_rare'], 'no'), 'allow_rare 是布尔'),
    # alien_gear.json
    ('alien_gear', _set(['levels', 'shigu', 'rate'], 8), '异化几率在 0～1：shigu'),
    ('alien_gear', _set(['levels', 'qinran', 'energy'], 0), '分解能量是正整数：qinran'),
    ('alien_gear', _set(['levels', 'qinran', 'refund'], -1), '净化退还是非负整数：qinran'),
    ('alien_gear', _set(['levels', 'huaxing', 'refund'], 4 + 2), '净化退还不超过分解能量：huaxing'),
    ('alien_gear', _set(['levels', 'zhongyan', 'name'], ''), '级名非空：zhongyan'),
    ('alien_gear', _set(['levels', 'qinran'], 3), '异化级是字典：qinran'),
    ('alien_gear', _set(['level_order', 3], 'qinran'), 'level_order 不重复'),
    ('alien_gear', lambda t: t['level_order'].append('bogus'), 'level_order 都在 levels 里'),
    ('alien_gear', lambda t: t['level_order'].pop(), 'levels 都排进 level_order'),
    ('alien_gear', _set(['levels', 'huaxing', 'rate'], 0.01), '异化几率随级不降'),
    ('alien_gear', _set(['levels', 'zhongyan', 'energy'], 3), '分解能量随级不降'),
    ('alien_gear', _set(['late_only', 'min_level'], 'bogus'), 'late_only.min_level 在 levels 里'),
    ('alien_gear', _set(['costs', 'reroll'], -1), '工坊花费是非负整数：reroll'),
    ('alien_gear', lambda t: t['effects'].__setitem__('bogus', {'x': 1}), 'effects 的词条在 new_affixes 里：bogus'),
    ('alien_gear', _set(['effects', 'again', 'taken'], -5), 'effects 数值都是非负数：again.taken'),
    ('alien_gear', lambda t: t['effects']['dying']['atk_rate'].pop(), 'effects 分级数组 4 个（同 level_order）：dying.atk_rate'),
    ('alien_gear', _set(['effects', 'venom', 'chance', 3], 150), 'effects 百分比在 0～100：venom.chance'),
    ('alien_gear', _set(['effects', 'again', 'every', 0], 0), 'effects 至少 1：again.every'),
    ('alien_gear', lambda t: t['late_only']['keys'].append('bogus'), 'late_only.keys 在 rewards.json 的 finale.lines 里'),
    ('alien_gear', lambda t: t['new_affixes'].__setitem__('bogus', {}), 'new_affixes 在 rewards.json 的 finale.lines 里'),
    ('ref:rewards', lambda t: t['finale']['lines']['war'].remove('again'), 'new_affixes 在 rewards.json 的 finale.lines 里'),
    # abyss_shelves.json
    ('abyss_shelves', _set(['treasure', 'cost'], -10), 'treasure.cost 是非负整数'),
    ('abyss_shelves', _set(['collection', 'rare_cost'], 30), 'collection 稀有价不低于原价'),
    ('abyss_shelves', _set(['treasure', 'layer'], 'epic'), 'treasure.layer 在 affix_table 的 layers 里'),
    ('abyss_shelves', _set(['collection', 'min_tier'], 0), 'collection.min_tier 是正整数'),
    ('abyss_shelves', _set(['collection', 'min_tier'], 9), 'collection.min_tier 在 affix_table 的 tiers 里'),
    ('abyss_shelves', _set(['collection', 'min_quality'], 'shenqi'), 'collection.min_quality 在 QUALITY_KEYS 里'),
    ('abyss_shelves', _set(['treasure'], 'x'), '货架是字典：treasure'),
    # qiyin_equip.json
    ('qiyin_equip', _set(['quality_legacy'], -1), 'quality_legacy 是非负整数'),
    ('qiyin_equip', _set(['armor', 'atype'], 0), 'armor.atype 是正整数'),
    ('qiyin_equip', _set(['armor', 'any_class'], 1), 'armor.any_class 是布尔'),
    ('qiyin_equip', _set(['weapons', 'bow', 'base_id'], DEL), 'base_id 是正整数：weapons.bow'),
    ('qiyin_equip', lambda t: t['armor']['parts']['feet']['params'].pop(), 'params 是 8 个非负数：armor.parts.feet'),
    ('qiyin_equip', _set(['weapons', 'axe', 'params', 2], -350), 'params 是 8 个非负数：weapons.axe'),
    ('qiyin_equip', _set(['artifact', 'base_id'], '4537'), 'artifact.base_id 是正整数'),
    ('qiyin_equip', lambda t: t['armor']['parts'].__setitem__('tail', t['armor']['parts']['feet']), '部位键只有 head、body、hands、waist、legs、feet：armor.parts 里有 tail'),
    ('qiyin_equip', _set(['names', 'cost'], 3), 'names 是字符串：cost'),
    ('qiyin_equip', _set(['armor', 'parts', 'waist'], DEL), 'qiyin_gear 的部位都有底子'),
    ('ref:qiyin_gear', lambda t: t['parts'].pop(), 'armor.parts 的部位在 qiyin_gear 的 parts 里'),
    ('qiyin_equip', _set(['weapons', 'book'], DEL), 'qiyin_gear 的武器类型都有底子'),
    ('qiyin_equip', lambda t: t['weapons'].__setitem__('whip', t['weapons']['bow']), 'weapons 的类型在 qiyin_gear 的 weapon_types 里'),
    # qiyin_show.json
    ('qiyin_show', _set(['seals', 'mo'], DEL), 'seals 七印齐全'),
    ('qiyin_show', lambda t: t['seals'].__setitem__('qing', t['seals']['bai']), '印键只有 bai、hong、hei、hui、xun、zhen、mo：seals 里有 qing'),
    ('qiyin_show', _set(['seals', 'hong', 'color'], 'red'), 'hong.color 是 #RRGGBB'),
    ('qiyin_show', _set(['seals', 'hei', 'glyph'], ''), 'hei.glyph 非空'),
    ('qiyin_show', _set(['true_glow'], '#E026'), 'true_glow 是 #RRGGBB'),
    ('qiyin_show', _set(['reveal', 'se'], 5), 'reveal.se 是字符串'),
    ('qiyin_show', _set(['rift', 'fade_out'], -1), 'rift.fade_out 秒数非负'),
    ('qiyin_show', _set(['weapon', 'dim'], 1.5), 'weapon.dim 在 0～1'),
    ('qiyin_show', _set(['true_seal', 'frames'], 0), 'true_seal.frames 是正整数'),
    ('qiyin_show', _set(['art', 'rift'], 'content/rift.png'), 'art.rift 是 res:// 路径'),
    ('ref:qiyin_gear', lambda t: t['seals'].append({'key': 'qing'}), 'qiyin_gear 的印都有演出'),
    # qiyin_dragon_run.json
    ('qiyin_dragon_run', _set(['fight', 'troop'], 0), 'fight.troop 是正整数'),
    ('qiyin_dragon_run', _set(['fight', 'shell_enemy'], '238'), 'fight.shell_enemy 是正整数'),
    ('qiyin_dragon_run', _set(['fight', 'extra_actions'], -1), 'fight.extra_actions 是非负整数'),
    ('qiyin_dragon_run', lambda t: t['fight']['rate'].pop(), 'fight.rate 是 8 个正数'),
    ('qiyin_dragon_run', _set(['fight', 'tone', 3], -5), 'fight.tone 是四个数'),
    ('qiyin_dragon_run', _set(['fight', 'name'], ''), 'fight.name 非空'),
    ('qiyin_dragon_run', _set(['fight', 'segment_lock'], 'true'), 'fight.segment_lock 是布尔'),
    ('qiyin_dragon_run', _set(['scenes', 'win'], [['', '七首之龙倒下了。', '多一列']]), 'scenes.win 是 [说话人, 台词] 的列表'),
    ('qiyin_dragon_run', _set(['logs', 'cut'], ''), 'logs.cut 是非空字符串'),
]

# D205（Kyo 11-18）：带 4 的数不再报（表头已无 nice_number_exempt 键）
BATCH3_WITH_FOUR = [
    ('qiyin_equip', _set(['quality_legacy'], 14), None),
    ('qiyin_show', _set(['true_seal', 'power'], 4), None),
    ('qiyin_dragon_run', _set(['fight', 'troop'], 241), None),
    ('qiyin_dragon_run', _set(['fight', 'rate', 0], 0.4), None),
    ('reforge', _set(['costs', 1], 3400), None),
    ('alien_gear', _set(['levels', 'shigu', 'energy'], 4), None),
    ('abyss_shelves', _set(['treasure', 'cost'], 14), None),
]


class Batch3Fixture(unittest.TestCase):
    """临时目录里放第三批六张表和参照表的真表副本，各用例改坏一处。"""

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix='tianqi_check3_'))
        chk.DATA_DIR = self.tmp

    def tearDown(self):
        chk.DATA_DIR = REAL_DIR
        shutil.rmtree(self.tmp, ignore_errors=True)

    def copy_all(self):
        return {f: json.loads((REAL_DIR / f).read_text(encoding='utf-8')) for f in BATCH3 + REFS3}

    def write(self, tables):
        for f, t in tables.items():
            (self.tmp / f).write_text(json.dumps(t, ensure_ascii=False), encoding='utf-8')

    def run_all(self):
        """跑第三批六个检查，返回 (都通过, 打印内容)。"""
        buf = io.StringIO()
        ok = True
        with contextlib.redirect_stdout(buf):
            for name, fn in chk.CHECKS:
                if name + '.json' in BATCH3:
                    ok = fn(None) and ok
        return ok, buf.getvalue()

    def test_copy_passes(self):
        self.write(self.copy_all())
        ok, out = self.run_all()
        self.assertTrue(ok, out)
        self.assertEqual(out.count('规则自检：通过'), len(BATCH3), out)

    def test_missing_tables_skip(self):
        ok, out = self.run_all()
        self.assertTrue(ok, out)
        self.assertEqual(out.count('跳过'), len(BATCH3), out)

    def test_missing_ref_tables_skip_cross_checks(self):
        t = self.copy_all()
        t['qiyin_equip.json']['weapons'].pop('book')
        t['alien_gear.json']['late_only']['keys'].append('bogus')
        t['abyss_shelves.json']['treasure']['layer'] = 'epic'
        self.write({f: v for f, v in t.items() if f not in REFS3})
        ok, out = self.run_all()
        self.assertTrue(ok, out)

    def test_unknown_keys_ok(self):
        t = self.copy_all()
        for f in BATCH3:
            t[f]['future_field'] = {'whatever': 'x', 'rate': 9, 'cost': -1}
        t['alien_gear.json']['levels']['qinran']['future'] = 'x'
        t['qiyin_show.json']['seals']['bai']['future'] = -1
        t['qiyin_dragon_run.json']['fight']['future'] = [-1]
        self.write(t)
        ok, out = self.run_all()
        self.assertTrue(ok, out)

    def test_broken_json_fails(self):
        self.write(self.copy_all())
        (self.tmp / 'reforge.json').write_text('{', encoding='utf-8')
        ok, out = self.run_all()
        self.assertFalse(ok)
        self.assertIn('能读表并跑完全部检查', out)

    def test_each_rule_has_counterexample(self):
        for i, (name, mutate, needle) in enumerate(BATCH3_CASES):
            with self.subTest(i=i, table=name, needle=needle):
                t = self.copy_all()
                key = (name[4:] if name.startswith('ref:') else name) + '.json'
                mutate(t[key])
                self.write(t)
                ok, out = self.run_all()
                self.assertFalse(ok, out)
                self.assertIn(needle, out)

    def test_values_with_four_pass_d205(self):
        for i, (name, mutate, _) in enumerate(BATCH3_WITH_FOUR):
            with self.subTest(i=i, table=name):
                t = self.copy_all()
                mutate(t[name + '.json'])
                self.write(t)
                ok, out = self.run_all()
                self.assertTrue(ok, out)

    def test_no_four_check_d205(self):
        t = self.copy_all()
        t['reforge.json']['base_id'] = 4533
        self.write(t)
        ok, out = self.run_all()
        self.assertTrue(ok, out)
        self.assertNotIn('带 4', out)


class UnreadFieldT952(unittest.TestCase):
    """T952 返修 1（小A 核 P2-6）：没人读的字段、没人读的带数标签都要红。"""

    def test_fields(self):
        t = chk._load_opt('skill_rework.json')
        self.assertEqual(chk.rework_field_rules(t), [])
        t = copy.deepcopy(t)
        t['skills']['10616']['bogus_dmg_mult'] = 1.5
        t['tune']['T952']['skills']['4892']['bogus_skill_rate'] = 30
        t['tune']['T952']['gear']['armor:133']['bogus_armor_val'] = 99
        t['tune']['T952']['states']['53']['heal_ct'] = {}
        t['tune']['T952']['states']['53']['_随便写'] = 2
        first_actor = next(iter(t['actors']))
        t['actors'][first_actor]['bogus_actor_field'] = 1
        first_tune_actor = next(iter(t['tune']['T899']['actors']))
        t['tune']['T899']['actors'][first_tune_actor]['bogus_tune_actor'] = 2
        self.assertEqual(len(chk.rework_field_rules(t)), 6)

    def test_tags(self):
        import 备注标签检查 as tags
        for text in ('<passiveFOO: 10%>', '<passiveHarmRii:5>', '<SkillTypesDvupQ: 5%>'):
            self.assertIn(('没人读', text), tags.faults('state:53', text), text)
        for text in ('<passiveHarmRi:5>', '<ConsumeReduceAll: 15%>', '<SkillTypesDvupA: 30%>', '<Element Amplify 1: +10%>', '<PushState 5: 10%>'):
            self.assertNotIn('没人读', [w for w, _ in tags.faults('state:53', text)], text)


class SkillReworkT644(unittest.TestCase):
    """T644（小o 核 P3-1）：角色行 attack1 的伤害结构与整数约束、技能行 prep 结构；坏字段要拒绝。"""

    def _table(self):
        return chk._load_opt('skill_rework.json')

    def _bad(self, t):
        return chk._with_tune(chk.skill_rework_rules)(t) + chk.coef_integer_rules(t)

    def test_real_ok(self):
        self.assertFalse([b for b in self._bad(self._table()) if 'attack1' in b or 'prep' in b])

    def test_attack1_damage_array(self):
        t = self._table()
        t['tune']['T644']['actors']['152']['attack1']['damage'] = [1, 2]
        self.assertTrue(any('attack1' in b and 'damage 要是字典' in b for b in self._bad(t)))

    def test_attack1_bad_stat(self):
        t = self._table()
        t['tune']['T644']['actors']['152']['attack1']['damage']['stats'] = {'foo': 1}
        self.assertTrue(any('stats.foo' in b for b in self._bad(t)))

    def test_attack1_decimal(self):
        t = self._table()
        t['tune']['T644']['actors']['152']['attack1']['damage']['stats'] = {'atk': 3.3}
        self.assertTrue(any('actors/152/attack1/damage/stats/atk' in b for b in self._bad(t)))

    def test_attack1_not_dict(self):
        t = self._table()
        t['tune']['T644']['actors']['152']['attack1'] = 'atk*3'
        self.assertTrue(any('attack1' in b and '要是字典' in b for b in self._bad(t)))

    def test_attack1_product(self):
        t = self._table()
        t['tune']['T644']['actors']['152']['attack1']['damage'] = {'stats': {'mhp': 0.01}, 'coef': 0.5}
        self.assertTrue(any('actors/152/attack1/damage mhp' in b for b in self._bad(t)))

    def test_prep_state_missing(self):
        t = self._table()
        t['tune']['T644']['skills']['10151']['prep'] = {'state': 99999, 'cast': 10780}
        self.assertTrue(any('prep.state 99999' in b for b in self._bad(t)))

    def test_prep_bad(self):
        t = self._table()
        t['tune']['T644']['skills']['10151']['prep'] = {'state': 10834}
        self.assertTrue(any('prep' in b and '正整数' in b for b in self._bad(t)))
        t['tune']['T644']['skills']['10151']['prep'] = {'state': 10834, 'cast': 99999}
        self.assertTrue(any('prep.cast 99999' in b for b in self._bad(t)))


class SkillReworkGrowth(unittest.TestCase):
    """tiers.growth 成长型名单非空（XTianqiWeakClear 失败即关闭靠它，gpt 复核 P2）。"""

    def _table(self):
        return chk._load_opt('skill_rework.json')

    def test_real_ok(self):
        self.assertFalse([b for b in chk.skill_rework_rules(self._table()) if 'growth' in b])

    def test_missing(self):
        t = self._table()
        del t['tiers']['growth']
        self.assertTrue(any('growth' in b for b in chk.skill_rework_rules(t)))

    def test_empty(self):
        t = self._table()
        t['tiers']['growth'] = {}
        self.assertTrue(any('growth' in b for b in chk.skill_rework_rules(t)))

    def test_self_states_on_hit(self):
        t = self._table()
        self.assertFalse([b for b in chk.skill_rework_rules(t) if 'self_states_on_hit' in b])
        t['skills']['6863']['self_states_on_hit'] = False
        self.assertTrue(any('self_states_on_hit' in b for b in chk.skill_rework_rules(t)))

    def test_fate_t268_fields(self):
        t = self._table()
        self.assertFalse([b for b in chk.skill_rework_rules(t) if 'T268' in b])
        t['skills']['6867']['cast_pick'] = {'rate': 10.5, 'pick': [{'foe': 18}]}
        self.assertTrue(any('cast_pick' in b for b in chk.skill_rework_rules(t)))
        t = self._table()
        t['skills']['6867']['cast_pick'] = {'rate': 100, 'pick': [{'enemy': 18}]}
        self.assertTrue(any('cast_pick' in b for b in chk.skill_rework_rules(t)))
        t = self._table()
        t['skills']['6875']['seg_elements_of'] = []
        self.assertTrue(any('seg_elements_of' in b for b in chk.skill_rework_rules(t)))
        t = self._table()
        t['skills']['6862']['damage']['conds'][0]['to'] = 3.5
        self.assertTrue(any('stat_floor' in b for b in chk.skill_rework_rules(t)))

    def test_state_effects_remove_phases(self):
        t = self._table()
        self.assertFalse([b for b in chk.skill_rework_rules(t) if 'effects_remove（状态脚本' in b])
        t['states']['2774']['effects_remove'] = ['confirm', 'confirm']
        self.assertTrue(any('effects_remove（状态脚本' in b for b in chk.skill_rework_rules(t)))
        t['states']['2774']['effects_remove'] = ['bogus']
        self.assertTrue(any('effects_remove（状态脚本' in b for b in chk.skill_rework_rules(t)))
        t['states']['2774']['effects_remove'] = True
        self.assertFalse([b for b in chk.skill_rework_rules(t) if 'effects_remove（状态脚本' in b])

    def test_actor_innate_cap_rules(self):
        t = self._table()
        self.assertEqual(chk.actor_innate_cap_rules(t), [])
        t['skills']['41']['note_add'] = '<passiveELUP01:35%>'
        self.assertTrue(any('角色自带入池上限' in b for b in chk.actor_innate_cap_rules(t)))
        t = self._table()
        t['states']['2774']['note_add'] = '<passiveHarmRi:35>'
        self.assertTrue(any('角色自带入池上限' in b for b in chk.actor_innate_cap_rules(t)))
        t = self._table()
        t['states']['850']['note_add'] = '<passiveCrHarmRi:60>'
        self.assertTrue(any('角色自带入池上限' in b for b in chk.actor_innate_cap_rules(t)))

    def test_vegeta_form_mutex_enforced(self):
        # T528 R2（核查 P1-1）：贝吉特形态招少一条「移除旧形态」就不再按互斥算，要报错
        t = self._table()
        self.assertFalse([b for b in chk.actor_innate_cap_rules(t) if '形态' in b])
        t['skills']['10566']['effects_add'] = [e for e in t['skills']['10566']['effects_add'] if e['dataId'] != 2773]
        self.assertTrue(any('没移除其余形态' in b for b in chk.actor_innate_cap_rules(t)))
        t = self._table()
        del t['skills']['10563']['effects_add']
        self.assertTrue(any('没移除其余形态' in b for b in chk.actor_innate_cap_rules(t)))

    def test_state_note_append_bool(self):
        t = self._table()
        self.assertFalse([b for b in chk.skill_rework_rules(t) if 'state_note_append' in b])
        for ok in (True, False):
            t['states']['850']['state_note_append'] = ok
            self.assertFalse([b for b in chk.skill_rework_rules(t) if 'state_note_append' in b])
        for wrong in ('false', 'true', 0, 1, None):
            t['states']['850']['state_note_append'] = wrong
            self.assertTrue(any('states/850 state_note_append' in b for b in chk.skill_rework_rules(t)), repr(wrong))

    def test_state_kind_value(self):
        t = self._table()
        self.assertFalse([b for b in chk.skill_rework_rules(t) if 'state_kind' in b])
        for ok in ('异常', '增益', '常驻'):
            t['states']['850']['state_kind'] = ok
            self.assertFalse([b for b in chk.skill_rework_rules(t) if 'state_kind' in b])
        for wrong in ('减益', '', True, None):
            t['states']['850']['state_kind'] = wrong
            self.assertTrue(any('states/850 state_kind' in b for b in chk.skill_rework_rules(t)), repr(wrong))

    def test_effect_nums_and_floor(self):
        t = self._table()
        self.assertFalse([b for b in chk.skill_rework_rules(t) if 'effect_nums' in b or 'effect_floor_hp_gain' in b])
        t['states']['850']['effect_nums'] = [[0.01, 0.3], [3, 1]]
        t['states']['850']['effect_floor_hp_gain'] = True
        self.assertFalse([b for b in chk.skill_rework_rules(t) if 'effect_nums' in b or 'effect_floor_hp_gain' in b])
        for wrong in ([], [[1]], [[1, '0.3']], [[True, 1]], [1, 0.3], 'x'):
            t['states']['850']['effect_nums'] = wrong
            self.assertTrue(any('states/850 effect_nums' in b for b in chk.skill_rework_rules(t)), repr(wrong))
        t['states']['850']['effect_floor_hp_gain'] = 1
        self.assertTrue(any('states/850 effect_floor_hp_gain' in b for b in chk.skill_rework_rules(t)))
        t['states']['850']['cast_grant'] = True
        self.assertFalse([b for b in chk.skill_rework_rules(t) if 'cast_grant' in b])
        t['states']['850']['cast_grant'] = 1
        self.assertTrue(any('states/850 cast_grant' in b for b in chk.skill_rework_rules(t)))

    def test_end_on_act_bool(self):
        t = self._table()
        t['states']['10837']['end_on_act'] = 1
        self.assertTrue(any('end_on_act' in b for b in chk.skill_rework_rules(t)))

    def test_battle_end_bool(self):
        t = self._table()
        self.assertFalse([b for b in chk.skill_rework_rules(t) if 'battle_end' in b])
        t['states']['1485']['battle_end'] = 1
        self.assertTrue(any('battle_end' in b for b in chk.skill_rework_rules(t)))


class XinmoTraitsRules(unittest.TestCase):
    """xinmo_traits.json（T318）：真表全过；改坏一处都要报错。"""

    def _t(self):
        return json.loads((REAL_DIR / 'xinmo_traits.json').read_text(encoding='utf-8'))

    def test_real_ok(self):
        self.assertEqual(chk.xinmo_traits_rules(self._t()), [])

    def test_mutations(self):
        def flt(t): t['traits']['1']['params']['bonus_dmg_pct'] = 112.5
        def out_rng(t): t['traits']['3']['params']['high_hp_heal_pct'] = 30
        def miss_seg(t): del t['traits']['6']
        def miss_key(t): del t['traits']['2']['params']['max_stacks']
        def bad_key(t): t['traits']['3']['key'] = 'jiliu'
        def tier(t): t['traits']['5']['params']['single_tier_pcts'] = [105, 120, 135]
        def tier_down(t): t['traits']['5']['params']['aoe_tier_pcts'] = [155, 140, 125, 110]
        def pid(t): t['traits']['1']['params']['debuff_params'] = [0, 2]
        def fmt(t): t['traits']['3']['texts']['wash'] = '【逆流】倒卷！%d 名'
        def word(t): t['traits']['6']['open'] = t['traits']['6']['open'] + '守住灵台'
        def no_desc(t): t['traits']['4']['desc'] = ''
        def rng_float(t): t['traits']['2']['ranges']['turns'] = [2, 3.5]
        def shed_fmt(t): t['traits']['2']['texts']['shed'] = '%s 稳住架势，震散了 1 层「骨裂」！'  # T319：层数改占位
        def steal_fmt(t): t['traits']['4']['texts']['steal'] = '心魔发动【盗形】，剥走 %s！'
        def charge_fmt(t): t['traits']['5']['texts']['charge'] = '心魔蓄起 %d 层「影势」！'
        def open_fmt(t): t['traits']['6']['open'] = '心魔特点【同堕】：均深 %d%%。'
        def open_extra(t): t['traits']['1']['open'] = t['traits']['1']['open'] + '%d'
        for fn in (flt, out_rng, miss_seg, miss_key, bad_key, tier, tier_down, pid, fmt, word, no_desc, rng_float,
                   shed_fmt, steal_fmt, charge_fmt, open_fmt, open_extra):
            with self.subTest(fn.__name__):
                t = self._t()
                fn(t)
                self.assertTrue(chk.xinmo_traits_rules(t), fn.__name__)


class BrandRules(unittest.TestCase):
    """brand.json（T073-a）：真表全过；每条规则改坏一处都要报错。"""

    def _t(self):
        return json.loads((REAL_DIR / 'brand.json').read_text(encoding='utf-8'))

    def test_real_ok(self):
        self.assertEqual(chk.brand_rules(self._t()), [])

    def test_mutations(self):
        def nodes(t): t['nodes']['caps'][3] = 35
        def last(t): t['nodes']['caps'][6] = 95
        def bonus(t): t['power']['max_bonus'] = 0.6
        def ucap(t): t['gain']['uncarved_cap'] = 45
        def urealm(t): t['gain']['uncarved_max_realm'] = 3
        def trade(t): t['trade']['branches'].pop()
        def trade_eq(t): t['trade']['branches'][0]['taken'] = 0.04
        def cost(t): t['costs']['list'].pop()
        def fit(t): t['fits']['list'][0]['name'] = '发愣'
        def ripe(t): t['ripe']['fits'].append('换人')
        def sear(t): t['sear']['per_hit']['蚀骨'] = 6
        def fold(t): t['sear']['settle']['折法'] = '按比例'
        def first(t): t['gain']['first_clear']['segments'][1]['each'] = 4
        def over(t): t['costs']['list'][2]['over'] = 41
        def rng(t): t['ripe']['chance_coef'] = 0.9
        def thin(t): t['costs']['list'][1]['at_full'] = 0.3
        for fn in (nodes, last, bonus, ucap, urealm, trade, trade_eq, cost, fit, ripe, sear, fold, first, over, rng, thin):
            with self.subTest(fn.__name__):
                t = self._t()
                fn(t)
                self.assertTrue(chk.brand_rules(t), fn.__name__)

    def test_check_reports_bad_file(self):
        with tempfile.TemporaryDirectory() as d:
            t = self._t()
            t['sear']['settle']['折法'] = '按比例'
            Path(d, 'brand.json').write_text(json.dumps(t, ensure_ascii=False), encoding='utf-8')
            old = chk.DATA_DIR
            chk.DATA_DIR = Path(d)
            try:
                ok, out = run(chk.check_brand, None)
            finally:
                chk.DATA_DIR = old
        self.assertFalse(ok, out)
        self.assertIn('折法', out)


class SkillTune(unittest.TestCase):
    """T163：skill_rework.json 的 tune.D189 覆盖层也要过规则（开关开着时游戏读的是覆盖后的表）。"""
    def table(self, coef):
        return {'skills': {'1': {'damage': {'coef': 3.0, 'stats': {'atk': 1}}, 'desc': ['a']}},
                'tune': {'D189': {'_note': 'x', 'skills': {'1': {'_note': 'y', 'damage': {'coef': coef}}}}}}

    def test_merge_keeps_other_keys(self):
        t = chk.apply_skill_tune(self.table(5.0))
        self.assertEqual(t['skills']['1']['damage'], {'coef': 5.0, 'stats': {'atk': 1}})
        self.assertNotIn('_note', t['skills']['1'])

    def test_tuned_four_caught(self):
        rules = chk._with_tune(lambda tb: ['%s=%s' % ('skills/1/damage/coef', chk.num_text(tb['skills']['1']['damage']['coef']))]
                               if '4' in chk.num_text(tb['skills']['1']['damage']['coef']) else [])
        self.assertEqual(rules(self.table(5.0)), [])
        self.assertEqual(rules(self.table(4.2)), ['tune 覆盖后：skills/1/damage/coef=4.2'])


class SubCoef(unittest.TestCase):
    """T642：全体招主副分算的副目标系数 damage.sub_coef。"""
    def _t(self, dm, scope=2, tune=None):
        row = {'damage': dm}
        if scope is not None:
            row['scope'] = scope
        t = {'skills': {'1': row}}
        if tune:
            t['tune'] = tune
        return t

    def test_ok(self):
        self.assertEqual(chk.sub_coef_rules(self._t({'coef': 4, 'sub_coef': 2, 'stats': {'atk': 1}})), [])
        self.assertEqual(chk.sub_coef_rules(self._t({'coef': 1, 'sub_coef': 0.6, 'stats': {'mat': 1}})), [])
        self.assertEqual(chk.sub_coef_rules(self._t({'coef': 4, 'stats': {'atk': 1}}, scope=1)), [])  # 没写不查

    def test_bad_value(self):
        self.assertEqual(len(chk.sub_coef_rules(self._t({'coef': 4, 'sub_coef': 0, 'stats': {'atk': 1}}))), 1)
        self.assertEqual(len(chk.sub_coef_rules(self._t({'coef': 4, 'sub_coef': '2', 'stats': {'atk': 1}}))), 1)
        self.assertIn('超过主目标系数', chk.sub_coef_rules(self._t({'coef': 4, 'sub_coef': 5, 'stats': {'atk': 1}}))[0])
        self.assertIn('小数', chk.sub_coef_rules(self._t({'coef': 4, 'sub_coef': 2.5, 'stats': {'atk': 1}}))[0])
        self.assertIn('有效副系数', chk.sub_coef_rules(self._t({'coef': 4, 'sub_coef': 0.5, 'stats': {'atk': 0.15}}))[0])

    def test_scope_and_flat(self):
        self.assertIn('不是敌方全体', chk.sub_coef_rules(self._t({'coef': 4, 'sub_coef': 2, 'stats': {'atk': 1}}, scope=1))[0])
        self.assertTrue(any('flat' in x for x in chk.sub_coef_rules(self._t({'flat': 100, 'sub_coef': 2}))))

    def test_tune_merged(self):
        t = self._t({'coef': 4, 'stats': {'atk': 1}}, tune={'D189': {'skills': {'1': {'damage': {'sub_coef': 6}}}}})
        bad = chk.sub_coef_rules(t)
        self.assertTrue(any('超过主目标系数' in x for x in bad), bad)

    def test_live_table_clean(self):
        table = chk._read_table('skill_rework.json')
        self.assertEqual(chk.sub_coef_rules(table), [])


class CoefInteger(unittest.TestCase):
    """T175／T191：覆盖层全开（D189＋D200）后游戏读到的系数一律整数或小于 1 的整数百分比（附则 E、D200 A）；权重同；
    无条件 always 要并进系数；卡面伤害行不带小数（代码常数的几招豁免）；本体成长覆盖层合并后照查范围（T163 甲核 P3-2）。"""
    def _t(self, dm, desc=('伤害：x',), tune=None):
        t = {'skills': {'1': {'damage': dm, 'desc': list(desc)}}}
        if tune:
            t['tune'] = tune
        return t

    def test_decimal_coef_caught(self):
        self.assertEqual(chk.coef_integer_rules(self._t({'coef': 2.6, 'stats': {'atk': 1}})),
                         ['系数不得有小数：skills/1/damage/coef=2.6'])

    def test_integer_and_percent_pass(self):
        for dm in ({'coef': 3, 'stats': {'atk': 1}}, {'coef': 0.45, 'stats': {'atk': 1}},
                   {'coef': 18, 'stats': {'mhp': 0.01}}, {'coef': 1, 'stats': {'atk': 2, 'agi': 0.6, 'mhp': 0.03}}):
            self.assertEqual(chk.coef_integer_rules(self._t(dm)), [], dm)

    def test_decimal_weight_caught(self):
        self.assertEqual(len(chk.coef_integer_rules(self._t({'coef': 1, 'stats': {'mhp': 0.002}}))), 1)
        self.assertEqual(len(chk.coef_integer_rules(self._t({'coef': 1, 'stats': {'atk': 1.5}}))), 1)

    def test_plain_always_caught_need_skill_kept(self):
        bad = chk.coef_integer_rules(self._t({'coef': 2, 'stats': {'atk': 1}, 'conds': [{'if': 'always', 'mult': 0.9}]}))
        self.assertEqual(len(bad), 1)
        self.assertIn('无条件倍率', bad[0])
        self.assertEqual(chk.coef_integer_rules(self._t({'coef': 2, 'stats': {'atk': 1}, 'conds': [{'if': 'always', 'need_skill': 5, 'mult': 0.3333}]})), [])

    def test_desc_decimal_caught_and_exempt(self):
        self.assertEqual(len(chk.coef_integer_rules(self._t({'coef': 2, 'stats': {'atk': 1}}, ['伤害：物理攻击×2.0']))), 1)
        self.assertEqual(chk.coef_integer_rules(self._t({'coef': 2, 'stats': {'atk': 1}}, ['效果：三段共5.0', '伤害：物理攻击×2'])), [])
        t = {'skills': {'10437': {'damage': {'coef': 1, 'stats': {'atk': 2}}, 'desc': ['伤害：剑心多一段（+0.5）']}}}
        self.assertEqual(chk.coef_integer_rules(t), [])

    def test_product_checked(self):
        # T191 R1（小A P2-3）：各自合规、乘起来出小数百分比或低于 1% 的也要拦
        self.assertEqual(len(chk.coef_integer_rules(self._t({'coef': 0.5, 'stats': {'atk': 0.15}}))), 1)
        self.assertEqual(len(chk.coef_integer_rules(self._t({'coef': 0.5, 'stats': {'mhp': 0.01}}))), 1)
        self.assertEqual(chk.coef_integer_rules(self._t({'coef': 12, 'stats': {'mat': 0.5, 'mmp': 0.02}})), [])

    def test_gojo_pairs_checked(self):
        # T191 R1（小A P1-1）：五条悟茈的对数系数表也要整数
        t = {'skills': {'1': {'gojo_pairs': [1.8, 3.6, 6.0], 'desc': ['伤害：魔法攻击×2']}}}
        self.assertEqual(len(chk.coef_integer_rules(t)), 2)
        t['skills']['1']['gojo_pairs'] = [2, 4, 6]
        self.assertEqual(chk.coef_integer_rules(t), [])

    def test_tune_layers_in_order(self):
        tune = {'D189': {'skills': {'1': {'damage': {'coef': 2.6}}}}, 'D200': {'skills': {'1': {'damage': {'coef': 3}}}}}
        self.assertEqual(chk.coef_integer_rules(self._t({'coef': 1.8, 'stats': {'atk': 1}}, tune=tune)), [])
        self.assertEqual(chk.apply_skill_tune(self._t({'coef': 1.8, 'stats': {'atk': 1}}, tune=tune))['skills']['1']['damage']['coef'], 3)

    def test_real_table(self):
        t = chk._load_opt('skill_rework.json')
        self.assertEqual(chk.coef_integer_rules(t), [])
        merged = chk.apply_skill_tune(t)
        self.assertEqual(merged['skills']['10727']['damage']['coef'], 5)  # D199
        self.assertGreater(len(chk.coef_integer_rules({k: v for k, v in t.items() if k != 'tune'})), 500)  # 关掉覆盖层就是原卡的小数

    def test_base_tune_merged_and_ranged(self):
        base = {'actors': {'7': {'tweak': {}}}, 'tune': {'D189': {'actors': {'7': {'_note': 'n', 'tweak': {'atk': 1.3}}, '9': {'tweak': {'atk': 1}}}}}}
        tb, bad = chk.apply_base_tune(base)
        self.assertEqual(tb['actors']['7']['tweak']['atk'], {'mult': 1.3, 'reason': 'n'})
        self.assertEqual(bad, ['tune.D189.actors/9 不在 actors 里'])



class EnemyNature(unittest.TestCase):
    """enemy_nature.json（T479）：敌人体质表的格式与跟 elements_table 的对账。"""

    def setUp(self):
        self.t = json.loads((chk.DATA_DIR / 'enemy_nature.json').read_text(encoding='utf-8'))
        self.el = json.loads((chk.DATA_DIR / 'elements_table.json').read_text(encoding='utf-8'))

    def test_real_passes(self):
        self.assertEqual(chk.enemy_nature_rules(self.t, self.el), [])

    def test_three_natures_fails(self):
        k = next(iter(self.t['enemies']))
        self.t['enemies'][k]['natures'] = [2, 3, 4]
        self.assertTrue(any('1～2 个' in b for b in chk.enemy_nature_rules(self.t, self.el)))

    def test_higher_element_fails(self):
        k = next(iter(self.t['enemies']))
        self.t['enemies'][k]['natures'] = [11]
        self.assertTrue(any('基础十系以外' in b for b in chk.enemy_nature_rules(self.t, self.el)))

    def test_guardian_mismatch_fails(self):
        k = next(k for k, e in self.t['enemies'].items() if e['src'] == 'guardian')
        self.t['enemies'][k]['natures'] = [2]
        self.assertTrue(any('guardian_constitutions' in b for b in chk.enemy_nature_rules(self.t, self.el)))

    def test_knight_must_be_empty(self):
        self.t['special']['knight']['natures'] = [2]
        self.assertTrue(any('knight' in b for b in chk.enemy_nature_rules(self.t, self.el)))

    def test_manual_needs_verdict(self):
        k = next(iter(self.t['enemies']))
        self.t['enemies'][k]['src'] = 'manual'
        self.assertTrue(any('verdict' in b for b in chk.enemy_nature_rules(self.t, self.el)))


class EnemyNatureGuardianFloor5(unittest.TestCase):
    """T479 返修 R2 P1-3：五层第二个守层者敌群（245，敌人 263 驯龙猎手）也有守层者体质。"""

    def test_second_floor5_guardian_has_nature(self):
        t = json.loads((chk.DATA_DIR / 'enemy_nature.json').read_text(encoding='utf-8'))
        el = json.loads((chk.DATA_DIR / 'elements_table.json').read_text(encoding='utf-8'))
        e = t['enemies'].get('263')
        self.assertIsNotNone(e)
        self.assertEqual((e['src'], e['floor']), ('guardian', 5))
        self.assertEqual(e['natures'], [x for x in el['guardian_constitutions']['5'] if x in el['base_elements']][:t['guardian_take']])

    def test_name_clash_enemies_have_no_keyword_nature(self):
        # 音译人名／人名撞字：普雷西 98、格雷果 100、葛雷果 331、范海辛 54、巴风特 430／434、关羽 880、海拉 924／幻影 174
        t = json.loads((chk.DATA_DIR / 'enemy_nature.json').read_text(encoding='utf-8'))
        for i in (98, 100, 331, 54, 430, 434, 880, 924, 174):
            self.assertNotIn(str(i), t['enemies'])


class ActorNature(unittest.TestCase):
    """actor_nature.json（T484）：我方体质表的格式与得票规则对账。"""

    def setUp(self):
        self.t = json.loads((chk.DATA_DIR / 'actor_nature.json').read_text(encoding='utf-8'))
        self.el = json.loads((chk.DATA_DIR / 'elements_table.json').read_text(encoding='utf-8'))

    def _one(self, src):
        return next(k for k, e in self.t['actors'].items() if e['src'] == src)

    def test_real_passes(self):
        self.assertEqual(chk.actor_nature_rules(self.t, self.el), [])

    def test_two_natures_fails(self):
        self.t['actors'][self._one('majority')]['natures'] = [2, 3]
        self.assertTrue(any('空或 1 个' in b for b in chk.actor_nature_rules(self.t, self.el)))

    def test_higher_element_fails(self):
        self.t['actors'][self._one('majority')]['natures'] = [11]
        self.assertTrue(any('基础十系以外' in b for b in chk.actor_nature_rules(self.t, self.el)))

    def test_nature_vs_votes_fails(self):
        e = self.t['actors'][self._one('majority')]
        e['natures'] = [next(n for n in (2, 3, 4) if [n] != e['natures'])]
        self.assertTrue(any('体质应为' in b for b in chk.actor_nature_rules(self.t, self.el)))

    def test_neutral_with_nature_fails(self):
        self.t['actors'][self._one('neutral')]['natures'] = [2]
        self.assertTrue(chk.actor_nature_rules(self.t, self.el))

    def test_neutral_majority_does_not_block_element(self):
        # 无属性票最多但有元素招：按设计稿字面只数基础十系，应有体质（4 号：无属性 4、圣 1）
        e = self.t['actors']['4']
        self.assertEqual((e['natures'], e['src']), ([8], 'majority'))
        e['natures'], e['src'] = [], 'neutral'
        self.assertTrue(any('体质应为' in b for b in chk.actor_nature_rules(self.t, self.el)))

    def test_not_used_actors_have_no_row(self):
        # 五条悟 180、宿傩 172 按 Kyo 11-22 不进表；修 8 的转属链不算原生，应无体质
        self.assertNotIn('180', self.t['actors'])
        self.assertNotIn('172', self.t['actors'])
        self.assertEqual((self.t['actors']['8']['natures'], self.t['actors']['8']['src']), ([], 'neutral'))
        self.t['actors']['180'] = dict(self.t['actors']['8'])
        self.assertTrue(any('不用' in b for b in chk.actor_nature_rules(self.t, self.el)))

    def test_canglong_counts_runtime_class_skills(self):
        e = self.t['actors']['146']
        self.assertEqual((e['n_attack'], e['votes']), (5, {'0': 4, '5': 1}))

    def test_missing_usable_row_fails(self):
        self.assertTrue(any('缺行' in b for b in chk.actor_nature_rules(self.t, self.el, {99999})))

    def test_manual_needs_verdict(self):
        self.t['actors'][self._one('majority')]['src'] = 'manual'
        self.assertTrue(any('verdict' in b for b in chk.actor_nature_rules(self.t, self.el)))


class GuardianParams(unittest.TestCase):
    """guardian_params.json（T237／T245）：只认 31～34 层和 qiyin 行，取值是正整数百分比。"""

    def setUp(self):
        self.t = json.loads((chk.DATA_DIR / 'guardian_params.json').read_text(encoding='utf-8'))

    def test_real_passes(self):
        self.assertEqual(chk.guardian_params_rules(self.t), [])
        self.assertIn('qiyin', self.t)

    def test_decimal_fails(self):
        self.t['qiyin']['def'] = 12.5
        self.assertTrue(any('qiyin 的 def' in b for b in chk.guardian_params_rules(self.t)))

    def test_unknown_stat_fails(self):
        self.t['qiyin']['hit'] = 100
        self.assertTrue(any('hit 不在 stats' in b for b in chk.guardian_params_rules(self.t)))

    def test_floor_out_of_range(self):
        self.t['floors']['35'] = {'def': 130}
        self.assertTrue(any('35 层' in b for b in chk.guardian_params_rules(self.t)))

    def test_qiyin_optional(self):
        del self.t['qiyin']
        self.assertEqual(chk.guardian_params_rules(self.t), [])


class AbsRescaleT246(unittest.TestCase):
    """T246：abs_rescale.json 五类定口径后全部结构化；药品、持续伤害 pct 整数；guardian_params 不放行 mhp（T245 复核 P3）。"""
    def setUp(self):
        self.t = json.loads((REAL_DIR / 'abs_rescale.json').read_text(encoding='utf-8'))

    def row(self, kind, i):
        return next(e for e in self.t['entries'] if e['kind'] == kind and e['id'] == i)

    def test_real_passes(self):
        self.assertEqual(chk.abs_rescale_rules(self.t), [])

    def test_item_pct_decimal(self):
        self.row('item_fixed_heal', 1)['new']['pct'] = 7.2
        self.assertTrue(chk.abs_rescale_rules(self.t))

    def test_dot_formula_sha(self):
        self.row('state_dot', 43)['new']['sha256'] = 'x'
        self.assertTrue(chk.abs_rescale_rules(self.t))

    def test_shield_must_be_raw(self):
        self.row('state_shield', 1174)['new'] = {'pct_of': 'mhp', 'pct': 20}
        self.assertTrue(chk.abs_rescale_rules(self.t))

    def test_text_new_rejected(self):
        self.row('note_dbhplsteal', 72)['new'] = '待定'
        self.assertTrue(chk.abs_rescale_rules(self.t))

    def test_shuxing_over_cap(self):
        """T946：六维单项超过尺子上限要报，登记了 exempt 的放行"""
        n = self.row('state_shuxing', 139)['new']
        n['pct'][3] = 45
        self.assertTrue(chk.abs_rescale_rules(self.t))
        n['exempt'] = '理由'
        self.assertEqual(chk.abs_rescale_rules(self.t), [])

    def test_unscanned_not_empty(self):
        self.t['unscanned'] = []
        self.assertTrue(chk.abs_rescale_rules(self.t))

    def test_guardian_qiyin_mhp(self):
        g = json.loads((REAL_DIR / 'guardian_params.json').read_text(encoding='utf-8'))
        g['qiyin']['mhp'] = 50
        self.assertTrue(chk.guardian_params_rules(g))


class AbsGroupsT249(unittest.TestCase):
    """T249：敌人技能底数、属性门槛、脚本型回复三组口径（mode、reason）。"""
    def setUp(self):
        self.t = json.loads((REAL_DIR / 'abs_rescale.json').read_text(encoding='utf-8'))
        self.g = self.t['groups']

    def th(self, i):
        return next(r for r in self.g['abs_threshold_in_notes']['rows'] if r['id'] == i)

    def test_real_passes(self):
        self.assertEqual(chk.abs_rescale_rules(self.t), [])

    def test_enemy_base_new_rule_back(self):
        self.g['enemy_skill_fixed_base']['new_rule'] = '固定底数 → 标准线攻击(81级) × 占比%'
        self.assertTrue(chk.abs_rescale_rules(self.t))

    def test_enemy_base_needs_reason(self):
        self.g['enemy_skill_fixed_base']['new'] = {'mode': 'raw'}
        self.assertTrue(chk.abs_rescale_rules(self.t))

    def test_threshold_card_only_in_card(self):
        self.th(10474)['new'] = {'mode': 'card', 'reason': 'x'}
        self.assertTrue(chk.abs_rescale_rules(self.t))

    def test_threshold_bad_mode(self):
        self.th(7063)['new'] = {'mode': 'pct', 'reason': 'x'}
        self.assertTrue(chk.abs_rescale_rules(self.t))

    def test_regen_must_be_raw(self):
        self.g['custom_regen']['new'] = {'pct_of': 'mhp', 'pct': 5}
        self.assertTrue(chk.abs_rescale_rules(self.t))

    def test_regen_back_in_unscanned(self):
        self.t['unscanned'].append('Custom Regenerate Effect 脚本型回复（25 个状态）')
        self.assertTrue(chk.abs_rescale_rules(self.t))

    def test_regen_dup_id(self):
        self.g['custom_regen']['rows'].append(dict(self.g['custom_regen']['rows'][0]))
        self.assertTrue(chk.abs_rescale_rules(self.t))


class Growth(unittest.TestCase):
    """growth.json（T256）：全整数、层价分段连续、三人行齐全、平加只认对的能力项。"""

    def setUp(self):
        self.t = json.loads((chk.DATA_DIR / 'growth.json').read_text(encoding='utf-8'))

    def _bad(self, part):
        return any(part in b for b in chk.growth_rules(self.t))

    def test_real_passes(self):
        self.assertEqual(chk.growth_rules(self.t), [])

    def test_decimal_fails(self):
        self.t['actors']['nanoha']['flat']['1'] = 2000.5
        self.assertTrue(self._bad('附则 E'))

    def test_gap_in_segments(self):
        self.t['price']['segments'][1]['from'] = 14
        self.assertTrue(self._bad('不连续'))

    def test_price_down(self):
        self.t['price']['segments'][2]['shares'] = 1
        self.assertTrue(self._bad('层价只升不降'))

    def test_missing_actor(self):
        del self.t['actors']['liuying']
        self.assertTrue(self._bad('缺 liuying'))

    def test_raven_flat_only_mat(self):
        self.t['actors']['raven']['flat']['2'] = 100
        self.assertTrue(self._bad('raven.flat 只该有 4'))

    def test_liuying_no_flat(self):
        self.t['actors']['liuying']['flat'] = {'0': 500}
        self.assertTrue(self._bad('不走平加'))

    def test_share_zero(self):
        self.t['actors']['raven']['share'] = 0
        self.assertTrue(self._bad('一份'))

    def test_note_keys_ignored(self):
        self.t['actors']['raven']['_x'] = 1.5
        self.assertEqual(chk.growth_rules(self.t), [])

class ForcedCopyT255(unittest.TestCase):
    """T255：卡里技能效果 44→公共事件→强制放副本，副本没进卡：要 effects_remove、副本进卡或登记 forced_copy_pending。"""
    def setUp(self):
        self.t = chk._load_opt('skill_rework.json')

    def test_real_passes(self):
        self.assertEqual(chk.forced_copy_rules(self.t), [])

    def test_unremoved_is_gap(self):
        self.t['skills']['502']['effects_remove'] = []
        self.assertTrue(any('502' in b for b in chk.forced_copy_rules(self.t)))

    def test_pending_registers_gap(self):
        self.t['skills']['502']['effects_remove'] = []
        self.t['forced_copy_pending']['502'] = '测试'
        self.assertEqual(chk.forced_copy_rules(self.t), [])

    def test_stale_pending(self):
        self.t['forced_copy_pending']['7057'] = '已去掉'
        self.assertTrue(any('7057' in b for b in chk.forced_copy_rules(self.t)))

    def test_pending_needs_reason(self):
        self.t['skills']['502']['effects_remove'] = []
        self.t['forced_copy_pending']['502'] = ' '
        self.assertTrue(any('502' in b for b in chk.forced_copy_rules(self.t)))

    def test_unreachable_needs_reason_and_gap(self):
        # 走不到的副本登在 forced_copy_unreachable 放行，要写原因（表里原来的一条 4507 玛莎风旋术 T862 起副本 4893 已进卡，不用登）
        self.t['skills']['502']['effects_remove'] = []
        self.t['forced_copy_unreachable']['502'] = '测试：走不到'
        self.assertEqual(chk.forced_copy_rules(self.t), [])
        self.t['forced_copy_unreachable']['502'] = ' '
        self.assertTrue(any('502' in b for b in chk.forced_copy_rules(self.t)))
        del self.t['forced_copy_unreachable']['502']
        self.assertTrue(any('502' in b for b in chk.forced_copy_rules(self.t)))

    def test_masha_secret_copy_in_card(self):
        # T862：公共事件 945 会强制放的 4893 进卡，不再靠「走不到」登记；4893 自己不再调 945（不然自己带出自己）
        self.assertNotIn('4507', self.t['forced_copy_unreachable'])
        self.assertIn([44, 945], self.t['skills']['4893']['effects_remove'])
        del self.t['skills']['4893']
        self.assertTrue(any('4893' in b for b in chk.forced_copy_rules(self.t)))

    def test_hit_extra_burst_format(self):
        row = self.t['states']['1642']
        self.assertFalse(any('hit_extra_every' in b for b in chk.skill_rework_rules(self.t)))
        row['hit_extra_every'] = 1
        self.assertTrue(any('hit_extra_every' in b for b in chk.skill_rework_rules(self.t)))

    def test_unreachable_stale(self):
        self.t['forced_copy_unreachable']['502'] = '测试'
        self.assertTrue(any('502' in b for b in chk.forced_copy_rules(self.t)))

    def test_b1_copies_in_card(self):
        # T261：B 组一的副本都进卡（或 623 去强制），不再登记待定
        pend = self.t.get('forced_copy_pending', {})
        for sid in ('4374', '4380', '4383', '5497', '5848', '5852', '5853', '5928', '5935', '7313', '623'):
            self.assertNotIn(sid, pend)
        for sid in ('2836', '2837', '5837', '5838', '5494', '5930', '7314'):
            self.assertIn(sid, self.t['skills'])
        self.assertEqual(self.t['skills']['623']['effects_remove'], [[44, 91]])

    def test_b2_copy_eye_cards(self):
        # T262：西西卡拷贝之眼 15 个复制版进卡（原技能卡系数 ×0.8，并进系数取整数百分比），5888 不再登记待定；T261 遗留三条
        self.assertNotIn('5888', self.t.get('forced_copy_pending', {}))
        ids = ('5891', '5894', '5896', '5898', '5900', '5904', '5906', '5908', '5910', '5912', '5913', '5918', '5919', '5924', '5926')
        for sid in ids:
            c = self.t['skills'][sid]
            self.assertEqual(c['actor'], 88, sid)
            self.assertIn({'op': 'drop_if', 'match': 'includes(588'}, c['seq'], sid)  # 流派被动的额外段全去掉，只留原技能的段数
            self.assertFalse(any(x.get('if') == 'always' for x in c['damage'].get('conds', [])), sid)  # 无条件倍率已并进系数
        self.assertEqual(self.t['skills']['5494']['seq'][-1], {'op': 'keep_effects', 'n': 5})  # 瑞普：模式融合拆五段
        self.assertEqual(self.t['skills']['5494']['damage']['stats'], {'atk': 0.24})
        self.assertNotIn('妖精之羽', ''.join(self.t['skills']['624']['desc']))  # 623 无条件给羽，624 不再写
        self.assertIn('pos=APs text=效果', self.t['skills']['5838']['note_remove'])  # 去掉旧行「效果:两段伤害」

    def test_copy_in_card_ok(self):
        # 副本进卡就不算缺口（7057 的 2365 强制 7075：把 7075 登成卡、撤掉 effects_remove）
        self.t['skills']['7057']['effects_remove'] = []
        self.t['skills']['7075'] = {'actor': 98, 'name': '副本'}
        self.assertFalse(any("技能 7057" in b for b in chk.forced_copy_rules(self.t)))


class FateCopyT263(unittest.TestCase):
    """T263：命运编织者 6861→公共事件 1213 的七种命运副本（6862～6867、6875）都在卡里，6861 不再登记待定。"""
    def setUp(self):
        self.t = chk._load_opt('skill_rework.json')

    def test_not_pending(self):
        self.assertNotIn('6861', self.t['forced_copy_pending'])
        self.assertFalse(any('6861' in b for b in chk.forced_copy_rules(self.t)))

    def test_ultimate_card_needed(self):
        del self.t['skills']['6875']
        self.assertTrue(any('技能 6861' in b and '6875' in b for b in chk.forced_copy_rules(self.t)))

class SixDim(unittest.TestCase):
    """T275：six_dim.json 的规则自检；三种违规（双 SSS、SS 无短板、小数）都能报错；R4 总分只报告（T280）。"""

    def setUp(self):
        self.t = json.loads((REAL_DIR / 'six_dim.json').read_text(encoding='utf-8'))
        self.base = json.loads((REAL_DIR / 'base_line.json').read_text(encoding='utf-8'))
        self.hm = json.loads((REAL_DIR / 'horsemen.json').read_text(encoding='utf-8'))

    def bad(self):
        return chk.six_dim_rules(self.t, self.base, self.hm)

    def test_real_pass(self):
        self.assertEqual(self.bad(), [])

    def test_double_sss(self):
        self.t['actors']['45'].update(output='E', survive='D', speed='SSS', wit='C', resolve='D', support='E')  # 不靠真表里 45 恰好是 SSS
        self.t['actors']['45']['output'] = 'SSS'
        self.assertTrue(any('R1 SSS 至多 1' in b for b in self.bad()))

    def test_ss_no_shortboard(self):
        self.t['actors']['180'].update(output='A', survive='A', speed='B', wit='SS', resolve='B', support='C')
        self.assertTrue(any('R2 SS 无明显短板' in b for b in self.bad()))

    def test_over_budget_report_only(self):
        # T280：R4 分档总分只报告不拦——总分爆表不进 bad，只在报告里多一份「超出预算」
        before = [l for l in chk.six_dim_r4_report(self.t) if 'weak' in l][0]
        self.t['actors']['60'].update(output='A', survive='A', speed='A', wit='A', resolve='A', support='A')
        self.assertFalse(any('R4' in b for b in self.bad()))
        after = [l for l in chk.six_dim_r4_report(self.t) if 'weak' in l][0]
        self.assertNotEqual(before, after)
        self.assertIn('R4 报告 weak', after)

    def test_ss_two_c_cost(self):
        # Kyo 11-19：SS 其余五维至少 2 项 ≤C 就行（不用 D）
        self.t['actors']['180'].update(output='S', survive='B', speed='C', wit='SS', resolve='C', support='B')
        self.assertFalse(any('R2' in b for b in self.bad()))
        self.t['actors']['180'].update(speed='B')
        self.assertTrue(any('R2 SS 无明显短板' in b for b in self.bad()))

    def test_decimal(self):
        self.t['ai_weights']['support_pct']['C'] = 100.5
        self.assertTrue(any('是小数' in b for b in self.bad()))

    def test_sss_with_s(self):
        self.t['actors']['45'].update(output='E', survive='D', speed='SSS', wit='C', resolve='D', support='E')  # 不靠真表里 45 恰好是 SSS
        self.t['actors']['45']['output'] = 'S'
        self.assertTrue(any('R1' in b for b in self.bad()))

    def test_s_cap(self):
        self.t['actors']['6'].update(output='S', survive='S')
        self.assertTrue(any('R3' in b for b in self.bad()))

    def test_unknown_actor_and_knight_key(self):
        self.t['actors']['99999'] = dict(self.t['actors']['6'])
        self.t['knights']['pest'] = self.t['knights'].pop('plague')
        b = self.bad()
        self.assertTrue(any('不在 base_line.json' in x for x in b))
        self.assertTrue(any('同 horsemen.json' in x for x in b))

    def test_budgets_t531(self):
        # T531（预算稿 v0.16 九.15／D290／D238）：超强者 24～30、弱者 11～20（下移 2 分）
        self.assertEqual(self.t['budgets']['super'], [24, 30])
        self.assertEqual(self.t['budgets']['weak'], [11, 20])
        self.t['budgets']['super'] = [20, 26]
        self.assertTrue(any('budgets' in x for x in self.bad()))
        self.t['budgets']['super'] = [24, 30]
        self.t['budgets']['weak'] = [13, 22]
        self.assertTrue(any('budgets' in x for x in self.bad()))


class K5SixTables(unittest.TestCase):
    """T391（K5）：drop_table／gojo_trials／money_table／ring_styles／trumpet／weak_affix_table 六份表的规则；每份先正例再多条反例（形状、范围、引用）。"""

    def load(self, name):
        return json.loads((REAL_DIR / name).read_text(encoding='utf-8'))

    def has(self, bad, word):
        self.assertTrue(any(word in b for b in bad), '没报出「%s」：%r' % (word, bad))

    def test_real_pass_and_in_checks(self):
        names = [n for n, _ in chk.CHECKS]
        for n in ('drop_table', 'gojo_trials', 'money_table', 'ring_styles', 'trumpet', 'weak_affix_table'):
            self.assertIn(n, names)
        self.assertEqual(chk.drop_table_rules(self.load('drop_table.json')), [])
        self.assertEqual(chk.gojo_trials_rules(self.load('gojo_trials.json'), self.load('six_dim.json')), [])
        self.assertEqual(chk.money_table_rules(self.load('money_table.json')), [])
        self.assertEqual(chk.ring_styles_rules(self.load('ring_styles.json')), [])
        self.assertEqual(chk.trumpet_rules(self.load('trumpet.json')), [])
        self.assertEqual(chk.weak_affix_rules(self.load('weak_affix_table.json'), self.load('six_dim.json')), [])

    # ---- drop_table ----
    def test_drop_shape_and_range(self):
        t = self.load('drop_table.json')
        t['generic']['floors'] = [30, 1]
        self.has(chk.drop_table_rules(t), 'generic.floors')
        t = self.load('drop_table.json')
        t['generic']['quality_weights'] = [0, 0, 0, 0]
        self.has(chk.drop_table_rules(t), 'quality_weights')
        t = self.load('drop_table.json')
        t['generic']['smart_share'] = 1.5
        self.has(chk.drop_table_rules(t), 'smart_share')
        t = self.load('drop_table.json')
        t['generic']['level_by_floor'][2][0] = 3   # 层号倒退
        self.has(chk.drop_table_rules(t), 'level_by_floor 顺序')
        t = self.load('drop_table.json')
        t['dungeon_up']['by_tier'] = [1.0, 2.0, 1.6, 2.0]
        self.has(chk.drop_table_rules(t), 'dungeon_up.by_tier')
        t = self.load('drop_table.json')
        t['signature']['gear_range']['3'] = [0.2, 0.1]
        self.has(chk.drop_table_rules(t), 'signature.gear_range')
        t = self.load('drop_table.json')
        del t['guardian']
        self.has(chk.drop_table_rules(t), 'guardian.first')
        t = self.load('drop_table.json')
        t['orb_drop']['guardian_first'] = 0
        self.has(chk.drop_table_rules(t), 'orb_drop.guardian_first')
        t = self.load('drop_table.json')
        t['orb_drop']['boss_rate'] = 0
        self.has(chk.drop_table_rules(t), 'orb_drop.boss_rate')
        t = self.load('drop_table.json')
        t['orb_drop']['bands'][1]['from'] = 8   # 第 7 层断档
        self.has(chk.drop_table_rules(t), 'orb_drop.bands 连续')
        t = self.load('drop_table.json')
        t['orb_drop']['bands'][0]['ranks'] = [1, 3]   # 与 weights 非零区间不符
        self.has(chk.drop_table_rules(t), 'ranks对weights')

    def test_drop_v10(self):
        """T830-C1/C2 + D482：v10 段的曲线、难度倍率、托底分界、白名单、精细取整、C2 通用池与部位权重。"""
        def bad(word, fn):
            t = self.load('drop_table.json')
            fn(t['v10'])
            self.has(chk.drop_table_rules(t), word)
        bad('v10.bonus 的键', lambda v: v['bonus'].update(extra=1))
        bad('v10.bonus.k', lambda v: v['bonus'].update(k=0))
        bad('v10.bonus.eff_cap', lambda v: v['bonus'].update(eff_cap=155))
        bad('不比旧曲线高', lambda v: v['bonus'].update(k=201))
        bad('v10.diff_mult', lambda v: v['diff_mult'].pop('jiusi'))
        bad('v10.diff_mult 顺序', lambda v: v['diff_mult'].update(zhengdao=1.2))
        bad('v10.item_no_floor_max', lambda v: v.update(item_no_floor_max=0.01))
        bad('v10.item_floor_keep_ids', lambda v: v.update(item_floor_keep_ids=[661, 661]))
        bad('v10.prd_fine_snap', lambda v: v.update(prd_fine_snap=0))
        bad('v10 的键', lambda v: v.update(nope=1))
        bad('v10.generic', lambda v: v.pop('generic'))
        bad('v10.generic 的键', lambda v: v['generic'].update(nope=1))
        bad('v10.generic.pool_rare_below', lambda v: v['generic'].update(pool_rare_below=0))
        bad('v10.generic.f1_25_weights', lambda v: v['generic'].update(f1_25_weights=[30, 50, 10, 5]))
        bad('v10.generic.f26_30_wild_imm', lambda v: v['generic']['f26_30_wild_imm'].pop('jiusi'))
        bad('王者不朽不低于野外', lambda v: v['generic']['f26_30_king_imm'].update(xunchang=0.10))
        bad('v10.generic.f26_30_tier_t', lambda v: v['generic'].update(f26_30_tier_t=[0.0, 0.5, 0.3, 1.0]))
        bad('v10.generic.slot_weights_10', lambda v: v['generic']['slot_weights_10'].update({'1': 20}))
        bad('v10.generic.min_slot_cands', lambda v: v['generic'].update(min_slot_cands=0))
        bad('v10.generic.reroll_cut_raw', lambda v: v['generic'].update(reroll_cut_raw=0))
        # T834（C3）：招牌区间、稀有款名单、绝世与敌群
        bad('v10.signature', lambda v: v.pop('signature'))
        bad('v10.signature 的键', lambda v: v['signature'].update(nope=1))
        bad('v10.signature 区间和硬顶', lambda v: v['signature']['caps_by_diff']['5'].pop('jiusi'))
        bad('v10.signature 区间 5/xunchang', lambda v: v['signature']['caps_by_diff']['5'].update(xunchang=0.02))
        bad('区间不比旧的高 5/xunchang', lambda v: v['signature']['gear_range_by_diff']['5'].update(xunchang=[0.02, 0.03]))
        bad('v10.signature.rare2.2A', lambda v: v['signature']['rare2']['2A'].update(cap=0.001))
        bad('v10.signature 不重复', lambda v: v['signature']['raw_only'].append([3, 4486]))
        bad('epic[0].p', lambda v: v['signature']['epic'][0].update(p=0.5))
        bad('epic[0] 的键', lambda v: v['signature']['epic'][0].update(cap=0.1))
        bad('epic[0].diffs', lambda v: v['signature']['epic'][0].update(diffs=['nope']))
        bad('epic[8].keep_rows', lambda v: v['signature']['epic'][8].update(keep_rows=1))
        bad('troop_rare[0].troops', lambda v: v['signature']['troop_rare'][0]['troops'].append(125))
        t = self.load('drop_table.json')
        del t['v10']
        self.has(chk.drop_table_rules(t), 'v10')

    def test_breaker_drop_v10(self):
        """T835：破印兵器四入口的五档基础率、硬顶、保底。"""
        def bad(word, fn):
            t = self.load('drop_table.json')
            fn(t['breaker_drop']['v10'])
            self.has(chk.drop_table_rules(t), word)
        bad('breaker_drop.v10 的键', lambda v: v.update(nope=1))
        bad('breaker_drop.v10.pity', lambda v: v.update(pity=1))
        bad('breaker_drop.v10.guardian_first_sure', lambda v: v.update(guardian_first_sure=1))
        bad('breaker_drop.v10.rechallenge_troops', lambda v: v.update(rechallenge_troops=[]))
        bad('breaker_drop.v10.entries', lambda v: v['entries'].pop('f31'))
        bad('breaker_drop.v10.f31', lambda v: v['entries']['f31']['rate'].pop('jiusi'))
        bad('breaker_drop.v10.f31', lambda v: v['entries']['f31']['cap'].update(zhengdao=1.0))
        bad('不倒挂', lambda v: v['entries']['trial_boss']['rate'].update(zhengdao=0.26))
        bad('硬顶高于基础', lambda v: v['entries']['trial_elite']['cap'].update(xunchang=0.1))
        t = self.load('drop_table.json')
        del t['breaker_drop']['v10']
        self.has(chk.drop_table_rules(t), 'breaker_drop.v10')

    def test_drop_fx(self):
        """T830-C5：启封独立分档 v10 段。"""
        self.assertEqual(chk.drop_fx_rules(self.load('drop_fx.json')), [])

        def bad(word, fn):
            t = self.load('drop_fx.json')
            fn(t)
            self.has(chk.drop_fx_rules(t), word)
        bad('v10 要是对象', lambda t: t.pop('v10'))
        bad('v10 的键', lambda t: t['v10'].pop('dh_tiers'))
        bad('v10.tiers', lambda t: t['v10']['tiers'].update({'armor:0': 1}))
        bad('v10.tiers', lambda t: t['v10']['tiers'].update({'armor:9': 5}))
        bad('第 4 档', lambda t: t['v10']['tiers'].update({'armor:4483': 4}))
        bad('第 4 档', lambda t: t['v10']['tiers'].pop('armor:4486'))
        bad('v10.immortal_tier', lambda t: t['v10'].update(immortal_tier=0))
        bad('不高过 immortal_tier', lambda t: t['v10']['dh_tiers'].update({'183': 2}))
        bad('顶层键', lambda t: t.update(nope=1))

    def test_drop_refs(self):
        t = self.load('drop_table.json')
        with tempfile.TemporaryDirectory() as d:
            (Path(d) / 'Skills.json').write_text(json.dumps([None, {'id': 5547}, {'id': 5549}, {'id': 9000}]), encoding='utf-8')
            self.has(chk.drop_table_rules(t, Path(d)), 'bonus.ignore_skills')   # 5548 落在库里范围内的空洞
        with tempfile.TemporaryDirectory() as d:
            (Path(d) / 'CodexOrbs.json').write_text(json.dumps({
                'dropRate': 0.2,
                'bands': [{'from': 1, 'to': 30, 'itemId': 3027, 'weights': [85, 15, 0, 0, 0]}],
            }), encoding='utf-8')
            self.has(chk.drop_table_rules(t, Path(d)), 'orb_drop.boss_rate 同 CodexOrbs')
        t['bonus']['ignore_skills'] = [5547, 5547]
        self.has(chk.drop_table_rules(t), '不重复')

    # ---- gojo_trials ----
    def test_gojo(self):
        six = self.load('six_dim.json')
        t = self.load('gojo_trials.json')
        t['trials']['3'] = t['trials'].pop('2')   # 试炼号断档
        self.has(chk.gojo_trials_rules(t, six), 'trials 的键')
        t = self.load('gojo_trials.json')
        t['trials']['2']['key'] = t['trials']['1']['key']
        self.has(chk.gojo_trials_rules(t, six), 'key 不重复')
        t = self.load('gojo_trials.json')
        t['trials']['1']['ratio']['spear'] = 1.5
        self.has(chk.gojo_trials_rules(t, six), 'ratio')
        t = self.load('gojo_trials.json')
        t['trials']['2']['domain'].pop('turns')
        self.has(chk.gojo_trials_rules(t, six), 'domain')
        t = self.load('gojo_trials.json')
        t['tint'] = [0.5, 2, 0.5]
        t['trials']['1']['awaken_below'] = 1
        b = chk.gojo_trials_rules(t, six)
        self.has(b, 'tint')
        self.has(b, 'awaken_below')
        t = self.load('gojo_trials.json')
        with tempfile.TemporaryDirectory() as d:
            (Path(d) / 'Troops.json').write_text(json.dumps([None, {'id': 1}, {'id': 99}]), encoding='utf-8')
            self.has(chk.gojo_trials_rules(t, six, Path(d)), 'troop')   # 30 在库里范围内缺失

    # ---- money_table ----
    def test_money(self):
        t = self.load('money_table.json')
        t['field_gold']['by_floor'].pop()
        self.has(chk.money_table_rules(t), 'field_gold.by_floor')
        t = self.load('money_table.json')
        del t['price_mult']['zhengdao']
        self.has(chk.money_table_rules(t), 'price_mult')
        t = self.load('money_table.json')
        t['price_mult']['jiusi'] = 0.1   # 比艰险还便宜
        self.has(chk.money_table_rules(t), 'price_mult 顺序')
        t = self.load('money_table.json')
        t['sell']['by_grade'] = [0.1, 0.2]
        self.has(chk.money_table_rules(t), 'sell.by_grade')
        t = self.load('money_table.json')
        t['advance']['gold'] = [100000, 100000, 600000, 1000000]
        self.has(chk.money_table_rules(t), 'advance.gold')
        t = self.load('money_table.json')
        t['training']['levels'] = 20   # 20×3 层超过 36
        self.has(chk.money_table_rules(t), 'training 开放层')
        t = self.load('money_table.json')
        t['scale']['oil'] = 5
        t['reforge']['tier_coef'] = [1, 2, 3]
        b = chk.money_table_rules(t)
        self.has(b, 'scale.oil')
        self.has(b, 'reforge.tier_coef')

    # ---- ring_styles ----
    def test_ring_styles(self):
        t = self.load('ring_styles.json')
        t['styles']['seal_bai']['layer'] = 'ring'
        self.has(chk.ring_styles_rules(t), 'seal_bai.layer')
        t = self.load('ring_styles.json')
        t['rules'][0]['style'] = 'seal_{seal}x'   # 展开后的样式不存在
        self.has(chk.ring_styles_rules(t), "不在 styles 里")
        t = self.load('ring_styles.json')
        t['rules'][1]['when'] = {'nonsense': True}
        self.has(chk.ring_styles_rules(t), 'when')
        t = self.load('ring_styles.json')
        t['styles']['seal_bai']['art']['band'] = 'no_such_band.png'
        self.has(chk.ring_styles_rules(t), 'art.band')
        t = self.load('ring_styles.json')
        t['styles']['seal_bai']['art']['circle'] = 'res://content/tianqi/qiyin/circles/none.png'
        self.has(chk.ring_styles_rules(t), 'art.circle')
        t = self.load('ring_styles.json')
        t['seal_tints'].pop('mo')
        t['styles']['seal_hong']['style']['knot'] = 'red'
        t['styles']['relic_war']['intro'] = 'boom'
        t['dots']['min_pieces'] = 0
        b = chk.ring_styles_rules(t)
        for w in ('seal_tints', 'style.knot', 'intro', 'min_pieces'):
            self.has(b, w)

    # ---- trumpet ----
    def test_trumpet(self):
        t = self.load('trumpet.json')
        t['scrolls'].pop()
        self.has(chk.trumpet_rules(t), '正好七卷')
        t = self.load('trumpet.json')
        t['scrolls'][1]['item'] = t['scrolls'][0]['item']
        self.has(chk.trumpet_rules(t), 'item 不重复')
        t = self.load('trumpet.json')
        t['scrolls'][2]['segment'] = 9
        self.has(chk.trumpet_rules(t), 'segment')
        t = self.load('trumpet.json')
        t['drop']['segments'][1][0] = 20   # 段间有缝
        self.has(chk.trumpet_rules(t), 'drop.segments')
        t = self.load('trumpet.json')
        t['drop']['difficulties'] = ['lianyu', 'hell']
        self.has(chk.trumpet_rules(t), 'drop.difficulties')
        t = self.load('trumpet.json')
        t['limit']['强者'] = 5   # 强者比弱者可学更多
        t['limit']['弱者'] = 3
        self.has(chk.trumpet_rules(t), 'limit 顺序')
        t = self.load('trumpet.json')
        t['scrolls'][0]['aoe'] = 20.5
        t['scrolls'][1]['low_rate'] = 0
        t['retired']['items'].append(t['scrolls'][0]['item'])
        b = chk.trumpet_rules(t)
        for w in ('aoe', 'low_rate', '不和七卷重号'):
            self.has(b, w)
        t = self.load('trumpet.json')
        with tempfile.TemporaryDirectory() as d:
            (Path(d) / 'Items.json').write_text(json.dumps([None, {'id': 1654}, {'id': 1718}, {'id': 9999}]), encoding='utf-8')
            self.has(chk.trumpet_rules(t, Path(d)), 'scrolls[1].item')   # 1655 落在库里范围内的空洞

    # ---- weak_affix_table ----
    def test_weak_affix(self):
        six = self.load('six_dim.json')
        t = self.load('weak_affix_table.json')
        t['entries']['w21']['actor'] = 99999
        self.has(chk.weak_affix_rules(t, six), 'actor 在六维表')
        t = self.load('weak_affix_table.json')
        t['entries']['w17']['no'] = 18
        self.has(chk.weak_affix_rules(t, six), '.no')
        t = self.load('weak_affix_table.json')
        t['entries']['w21']['enabled'] = 'no'
        self.has(chk.weak_affix_rules(t, six), 'enabled')
        t = self.load('weak_affix_table.json')
        t['rules']['drop_rate'] = 1.5
        self.has(chk.weak_affix_rules(t, six), 'drop_rate')
        t = self.load('weak_affix_table.json')
        t['rules']['drop_min_tier'] = 9
        t['rules']['drop_min_quality'] = 'bad_q'
        t['rules']['first_pity_floor'] = 99
        b_rules = chk.weak_affix_rules(t, six)
        for w in ('drop_min_tier', 'drop_min_quality', 'first_pity_floor'):
            self.has(b_rules, w)
        t = self.load('weak_affix_table.json')
        t['entries']['w999'] = dict(t['entries']['w21'], no=999)
        self.has(chk.weak_affix_rules(t, six), 'actor 不重复')
        t = self.load('weak_affix_table.json')
        t['guidable_skills'].append(t['guidable_skills'][0])
        self.has(chk.weak_affix_rules(t, six), 'guidable_skills')
        t = self.load('weak_affix_table.json')
        t['entries']['w21']['proj']['4507']['oops'] = 1
        self.has(chk.weak_affix_rules(t, six), 'proj')
        t = self.load('weak_affix_table.json')
        t['entries']['w17']['proj']['188']['mult_pct'] = 1.1  # 倍率填整数百分比（附则 E）
        self.has(chk.weak_affix_rules(t, six), 'proj.188.mult_pct')
        t = self.load('weak_affix_table.json')
        t['entries']['w23']['thunder']['full_high'] = 9   # 高档满格比低档多
        t['entries']['w103']['mark']['cut_pct'] = 0
        t['entries']['w42']['invite'].pop('cast')
        b = chk.weak_affix_rules(t, six)
        for w in ('thunder 满格', 'cut_pct', 'invite.cast'):
            self.has(b, w)
        # T853／T858：定名、启封档位、额外费用
        tiers = self.load('skill_rework.json')['tiers']
        t = self.load('weak_affix_table.json')
        self.assertEqual(chk.weak_affix_rules(t, six, None, tiers), [])
        t['entries']['w42']['name'] = '掷矛邀战'
        self.has(chk.weak_affix_rules(t, six), 'name 同定名表')
        for bad_actor in (2, 141):
            t = self.load('weak_affix_table.json')
            t['entries']['w21']['actor'] = bad_actor
            self.has(chk.weak_affix_rules(t, six, None, tiers), 'actor 是启封弱者')
        t = self.load('weak_affix_table.json')
        t['entries']['w21']['extra_cost'] = {'skills': [4507], 'kind': 'hp', 'pct': 5, 'replace_mp': True, 'fallback': 'normal'}
        self.assertEqual(chk.weak_affix_rules(t, six, None, tiers), [])
        t['entries']['w21']['extra_cost'].update(pct=0.5, fallback='free')
        b = chk.weak_affix_rules(t, six)
        for w in ('extra_cost.pct', 'extra_cost.fallback'):
            self.has(b, w)
        t = self.load('weak_affix_table.json')
        t['entries']['w62']['proj']['4506']['pct'] = 0.8   # T855 攒放表：小数百分比、小数系数、没上限、不认识的字段、前置不是列表
        t['entries']['w62']['proj']['4506']['drop_need'] = 5448
        t['entries']['w62']['stock']['mpct'] = 0.9
        t['entries']['w34']['stock'].pop('cap')
        t['entries']['w73']['stock']['oops'] = 1
        t['entries']['w61']['need'] = 5522
        b = chk.weak_affix_rules(t, six)
        for w in ('4506.pct', '4506.drop_need', 'w62.stock.mpct', 'w34.stock.cap', 'w73.stock 字段', 'w61.need'):
            self.has(b, w)
        t = self.load('weak_affix_table.json')
        with tempfile.TemporaryDirectory() as d:
            (Path(d) / 'Skills.json').write_text(json.dumps([None, {'id': 623}, {'id': 9000}]), encoding='utf-8')
            self.has(chk.weak_affix_rules(t, six, Path(d)), 'guidable_skills')   # 库里范围内缺的技能号

    def test_check_functions_skip_when_missing(self):
        # 表文件不在就跳过（云端没有转换产物同款）
        with tempfile.TemporaryDirectory() as d:
            old = chk.DATA_DIR
            chk.DATA_DIR = Path(d)
            try:
                for fn in (chk.check_drop_table, chk.check_gojo_trials, chk.check_money_table, chk.check_ring_styles, chk.check_trumpet, chk.check_weak_affix_table):
                    ok, out = run(fn, None)
                    self.assertTrue(ok)
                    self.assertIn('跳过', out)
            finally:
                chk.DATA_DIR = old

    def test_broken_file_fails(self):
        with tempfile.TemporaryDirectory() as d:
            (Path(d) / 'drop_table.json').write_text('{"generic": 3}', encoding='utf-8')
            old = chk.DATA_DIR
            chk.DATA_DIR = Path(d)
            try:
                ok, out = run(chk.check_drop_table, None)
            finally:
                chk.DATA_DIR = old
            self.assertFalse(ok)



class ElementEffectsRules(unittest.TestCase):
    """T480 元素独特效果字段（element_effects 等）。"""
    def setUp(self):
        self.t = json.loads((REAL_DIR / 'elements_table.json').read_text(encoding='utf-8'))

    def test_real_passes(self):
        self.assertEqual(chk.element_effects_rules(self.t), [])
        self.assertEqual(chk.elements_table_rules(self.t), [])

    def test_higher_drop_rules(self):
        cases = [
            (lambda t: t['conversion_books'].pop('higher_drop'), 'higher_drop 应为对象'),
            (lambda t: t['conversion_books']['higher_drop'].__setitem__('min_floor', 0), 'min_floor'),
            (lambda t: t['conversion_books']['higher_drop'].__setitem__('min_floor', True), 'min_floor'),
            (lambda t: t['conversion_books']['higher_drop']['chances'].pop('zhengdao'), 'higher_drop_difficulties 一致'),
            (lambda t: t['conversion_books']['higher_drop']['chances'].__setitem__('lianyu', 0), '应在 (0, 1]'),
            (lambda t: t['conversion_books']['higher_drop']['chances'].__setitem__('lianyu', 1.2), '应在 (0, 1]'),
        ]
        for mut, word in cases:
            t = copy.deepcopy(self.t)
            mut(t)
            bad = chk.elements_table_rules(t)
            self.assertTrue(any(word in b for b in bad), (word, bad))

    def test_absent_skips(self):
        t = copy.deepcopy(self.t)
        t.pop('element_effects')
        self.assertEqual(chk.element_effects_rules(t), [])

    def test_bad_values(self):
        cases = [
            (lambda t: t['element_effects'].pop('15'), '覆盖基础十系'),
            (lambda t: t['element_effects']['2'].__setitem__('key', 'fire'), 'key 不认识'),
            (lambda t: t['element_effects']['4'].__setitem__('turns', 0), 'turns'),
            (lambda t: t['element_effects']['4'].__setitem__('value', 1.5), 'value'),
            (lambda t: t['effect_tiers']['many'].__setitem__('chance', 2), 'chance'),
            (lambda t: t['effect_tier_of'].__setitem__('5', 'huge'), 'effect_tier_of'),
            (lambda t: t['effect_rules'].__setitem__('stun_shared_cooldown', -1), 'stun_shared_cooldown'),
            (lambda t: t['effect_rules'].pop('resist_through'), 'resist_through'),
            (lambda t: t['effect_rules']['resist_through'].__setitem__('max', 1.5), 'resist_through'),
            (lambda t: t['effect_immunity']['2']['constitution'].append(11), 'constitution'),
            (lambda t: t['effect_immunity'].__setitem__('8', {}), '神圣以外'),
            (lambda t: t['effect_merge'].__setitem__('2', ''), 'effect_merge'),
            (lambda t: t['old_state_elements']['3'].append(17), '归了两系'),
            (lambda t: t['holy_ally'].__setitem__('by_nature', 1), 'by_nature'),
            (lambda t: t['holy_ally']['skills'].append('5571'), 'holy_ally.skills'),
            (lambda t: t['holy_ally']['exclude'].append(5571), '重叠'),
            (lambda t: t['enemy_effect_rules'].__setitem__('base_chance', 1.5), 'base_chance'),
            (lambda t: t['enemy_effect_rules'].__setitem__('boss_per_action_cap', 0), 'boss_per_action_cap'),
            (lambda t: t['enemy_effect_rules'].__setitem__('stun_soft_replace', 1), 'stun_soft_replace'),
            (lambda t: t['enemy_effect_rules'].__setitem__('elite_stun_per_battle', 0), 'elite_stun_per_battle'),
        ]
        for mut, word in cases:
            t = copy.deepcopy(self.t)
            mut(t)
            bad = chk.element_effects_rules(t)
            self.assertTrue(any(word in b for b in bad), (word, bad))


class SuitTemplateT515(unittest.TestCase):
    """原版套装模板表（2B）：现表通过；改坏几处要报。"""
    def setUp(self):
        self.t = json.loads((chk.DATA_DIR / 'suit_template.json').read_text(encoding='utf-8'))
        self.affix = json.loads((chk.DATA_DIR / 'affix_table.json').read_text(encoding='utf-8'))
        self.db = json.loads(chk.EQUIP_SUITS_DB.read_text(encoding='utf-8')) if chk.EQUIP_SUITS_DB.is_file() else None

    def test_current_passes(self):
        self.assertEqual(chk.suit_template_rules(self.t, self.affix, self.db), [])

    def test_broken(self):
        cases = [
            (lambda t: t['values']['3'].__setitem__(3, 14), '不出 4'),
            (lambda t: t['values'].__setitem__('5', [8, 10, 12, 12]), '往前每阶挪一格'),
            (lambda t: t['values'].__setitem__('3', [1, 2, 2, 3]), '不小于上一档'),
            (lambda t: t['kinds']['drop'].__setitem__('cap', 15), '掉率单件封顶'),
            (lambda t: t['kinds']['atk_final'].__setitem__('affix', 'no_such'), 'affix 在 affix_table'),
            (lambda t: t['suits']['14'].pop('element'), '带元素'),
            (lambda t: t['suits'].__setitem__('9', {'kind': 'nope'}), 'kind 认识'),
            (lambda t: t.__setitem__('steps', [1, 3]), 'steps'),
        ]
        for mut, word in cases:
            t = copy.deepcopy(self.t)
            mut(t)
            bad = chk.suit_template_rules(t, self.affix, self.db)
            self.assertTrue(any(word in b for b in bad), (word, bad))

    def test_single_piece_suit_rejected(self):
        if self.db is None:
            self.skipTest('没有转换产物 EquipSuits.json')
        single = next(i for i, r in enumerate(self.db) if r and r.get('bonuses') and all(b['requirePieces'] <= 1 for b in r['bonuses']))
        t = copy.deepcopy(self.t)
        t['suits'][str(single)] = {'kind': 'atk_final'}
        self.assertTrue(any('多件档' in b for b in chk.suit_template_rules(t, self.affix, self.db)))

    def test_t529_standalone_and_values_by_kind(self):
        # 攻·本系稿定排含 4 放行，其余类别 values_by_kind 含 4 仍拦、standalone 限 atk、逐阶逐档严格递增
        self.assertEqual(self.t['values_by_kind']['atk_element']['2'], [1, 2, 4, 6])
        cases = [
            (lambda t: t['values_by_kind'].pop('atk_element'), '独立乘须在 values_by_kind'),
            (lambda t: t['values_by_kind'].__setitem__('atk_final', {'2': [1, 2, 4, 6], '3': [6, 7, 10, 12], '5': [11, 13, 16, 20]}), '不出 4'),
            (lambda t: t['values_by_kind']['atk_element'].__setitem__('3', [6, 7, 7, 12]), '严格递增'),
            (lambda t: t['values_by_kind']['atk_element'].__setitem__('3', [1, 2, 4, 6]), '严格大于上一档'),
            (lambda t: t['values_by_kind'].__setitem__('no_kind', {'2': [1, 2, 3, 5], '3': [5, 6, 8, 10], '5': [8, 10, 12, 15]}), '在 kinds 里'),
            (lambda t: t['kinds']['def_hp'].__setitem__('standalone', True), '仅限 atk'),
        ]
        for mut, word in cases:
            t = copy.deepcopy(self.t)
            mut(t)
            bad = chk.suit_template_rules(t, self.affix, self.db)
            self.assertTrue(any(word in b for b in bad), (word, bad))

    def test_t694_per_tier_and_2d_guard(self):
        # T694：每档一类 tiers 格式（含单档多效与严格档键格式）、同套攻类最多一档、同套不重复 kind、不碰 2D 招牌套
        cases = [
            (lambda t: t['suits'].__setitem__('220', {'kind': 'atk_final'}), '2D 招牌套'),
            (lambda t: t['suits'].__setitem__('183', {'kind': 'atk_final', 'tiers': {'3': {'kind': 'def_reduce'}}}), 'kind 或 tiers 之一'),
            (lambda t: t['suits'].__setitem__('183', {'tiers': {'3': {'kind': 'atk_element', 'element': 'fire'}, '5': {'kind': 'atk_final'}}}), '至多一档攻类'),
            (lambda t: t['suits'].__setitem__('183', {'tiers': {'3': {'kind': 'def_reduce'}, '5': {'kind': 'def_reduce'}}}), '不重复 kind'),
            (lambda t: t['suits'].__setitem__('183', {'tiers': {'2': {'kind': 'func_state'}}}), '原档里'),
            (lambda t: t['suits'].__setitem__('183', {'tiers': {'3': {'kind': 'atk_element'}}}), '带元素'),
            (lambda t: t['suits'].__setitem__('183', {'tiers': {'03': {'kind': 'func_state'}}}), '无前导零'),
            (lambda t: t['suits'].__setitem__('183', {'tiers': {'３': {'kind': 'func_state'}}}), '无前导零'),
            (lambda t: t['suits'].__setitem__('014', {'kind': 'atk_element', 'element': 'fire'}), '无前导零'),
            (lambda t: t['suits'].__setitem__('169', {'tiers': {'2': []}}), '非空字典列表'),
            (lambda t: t['suits'].__setitem__('169', {'tiers': {'2': [{'kind': 'func_cost'}, {'kind': 'func_cost'}]}}), '不重复 kind'),
            (lambda t: t['suits'].__setitem__('169', {'tiers': {'2': [{'kind': 'atk_final'}, {'kind': 'atk_element', 'element': 'fire'}]}}), '至多一档攻类'),
        ]
        for mut, word in cases:
            t = copy.deepcopy(self.t)
            mut(t)
            bad = chk.suit_template_rules(t, self.affix, self.db)
            if word == '原档里' and self.db is None:
                continue
            self.assertTrue(any(word in b for b in bad), (word, bad))

    def test_t778_signatures_formal(self):
        # T778：2D 十二套招牌套正式表（signatures）覆盖全部 13 个 ID、与 suits 零重叠、全整数、红线与文案完备
        self.assertEqual({int(k) for k in self.t['signatures']}, chk.SUIT_SIGNATURES_2D)
        self.assertEqual(len(chk.SUIT_SIGNATURES_2D), 13)
        self.assertNotIn('signature_interim', self.t)
        cases = [
            (lambda t: t.pop('signatures'), 'signatures 是字典'),
            (lambda t: t.__setitem__('signature_interim', {}), '移除旧过渡段'),
            (lambda t: t['signatures'].pop('201'), '覆盖全部 13 个'),
            (lambda t: t['signatures'].__setitem__('14', {'key': 'hongmo', 'name': '误入', 'tiers': {'3': {'atk_final': 10}}, 'desc': {'3': 'x'}}), '属于 2D 招牌套'),
            (lambda t: t['signatures'].__setitem__('06', {'key': 'mishu', 'name': 'x', 'tiers': {'2': {'atk_all_element': 5}}, 'desc': {'2': 'x'}}), '无前导零'),
            (lambda t: t['signatures']['12']['tiers']['2'].__setitem__('drop_plus', 12), '掉率 ≤10'),
            (lambda t: t['signatures']['187']['tiers']['2'].__setitem__('hrg', 6), '回复套 ≤5'),
            (lambda t: t['signatures']['200']['tiers']['3'].__setitem__('damage_reduction', 16), '守套减承伤 ≤15'),
            (lambda t: t['signatures']['201']['tiers']['3'].__setitem__('atk_final', 15.5), '正整数'),
            (lambda t: t['signatures']['187']['tiers'].__setitem__('3', {'hrg': 5}), '原档里'),
            (lambda t: t['signatures']['201']['desc'].__setitem__('3', ' '), '非空字符串'),
        ]
        for mut, word in cases:
            t = copy.deepcopy(self.t)
            mut(t)
            bad = chk.suit_template_rules(t, self.affix, self.db)
            if word == '原档里' and self.db is None:
                continue
            self.assertTrue(any(word in b for b in bad), (word, bad))


class ActorNotesT556(unittest.TestCase):
    """人物图鉴全员备注表（T556）：现表通过；缺人、夹数字或禁词要报。"""
    def setUp(self):
        self.t = chk._load_opt('actor_notes.json')
        actors_path = chk.PROJECT / 'modes' / 'xiyou' / 'generated' / 'db' / 'Actors.json'
        self.actors_db = json.loads(actors_path.read_text(encoding='utf-8')) if actors_path.is_file() else None
        self.names = chk._load_opt('actor_names.json')['names']

    def test_current_passes(self):
        self.assertEqual(chk.actor_notes_rules(self.t, self.actors_db, self.names), [])

    def test_broken(self):
        cases = [
            (lambda t: t['actors']['127'].__setitem__('trait', '全能辅助，伤害+20%。'), '不含内部数值编号与禁用词'),
            (lambda t: t['actors']['172'].__setitem__('story', '病友世界来的测试角色，横行千年前的诅咒之王。'), '不含内部数值编号与禁用词'),
            (lambda t: t['actors']['175'].__setitem__('trait', '自然治疗神明，花期消耗MP追加自然伤害。'), '不含内部数值编号与禁用词'),
            (lambda t: t['actors']['72'].__setitem__('trait', '神暗双仪式辅助，交替施展神光与恶魇可触发双倍伤害。'), '不含倍率词「倍」'),
            (lambda t: t['actors']['107'].__setitem__('trait', '前排护盾坦克，以雄厚生命撑起玉璋护盾'), '中文句号'),
            (lambda t: t['actors']['167'].__setitem__('story', '太短。'), '长度'),
            (lambda t: t['actors'].pop('180'), '163 人'),
        ]
        for mut, word in cases:
            t = copy.deepcopy(self.t)
            mut(t)
            bad = chk.actor_notes_rules(t, self.actors_db, self.names)
            self.assertTrue(any(word in str(b) for b in bad), (word, bad))

    def test_trait_meta_each_word(self):
        for term in ('收藏', '模板', '编入', '暂未', '候选池', '图鉴', '玩法'):
            with self.subTest(term=term):
                t = copy.deepcopy(self.t)
                t['actors']['143']['trait'] = f'穿行于苍茫星海的魔法少女，擅长使用{term}支援队友。'
                self.assertIn(('actors.143.trait 不含内部数值编号与禁用词', term),
                              chk.actor_notes_rules(t, self.actors_db, self.names))

    def test_story_word_in_context(self):
        t = copy.deepcopy(self.t)
        t['actors']['143']['story'] = '她收藏各色雕刻模板，暂未收到回信，后来被编入边境巡队。'
        self.assertEqual(chk.actor_notes_rules(t, self.actors_db, self.names), [])
        t['actors']['143']['story'] = '她暂未编入天启篇，是四处行走的魔法少女。'
        self.assertIn(('actors.143.story 不含内部数值编号与禁用词', '暂未编入天启篇'),
                      chk.actor_notes_rules(t, self.actors_db, self.names))

    def test_name_dictionary_contract(self):
        catalog = chk._load_opt('actor_names.json')
        self.assertEqual(chk.actor_names_rules(catalog), [])
        catalog['tables']['Actors']['85/name'][0][1] = '{99999}'
        self.assertIn(('Actors/85/name 引用了不存在的角色', ['爱莉', '{99999}']),
                      chk.actor_names_rules(catalog))


    def test_skill_rework_leftover_old_names(self):
        catalog = chk._load_opt('actor_names.json')
        rework = chk._load_opt('skill_rework.json')
        self.assertEqual(chk.actor_names_leftover_rules(catalog, rework), [])
        rework = copy.deepcopy(rework)
        rework['skills']['10563']['name'] = '超级贝吉特'
        rework['skills']['10563']['_note'] = '注释里写贝吉特不算'
        bad = chk.actor_names_leftover_rules(catalog, rework)
        self.assertEqual([b[0] for b in bad], ['skill_rework/skills/10563/name 仍写原名「贝吉特」（天启篇改名 D294，改成 actor_names.json 的新名）'])

    def test_skill_rework_leftover_single_char_and_note_add(self):
        # T562 P3-1：单字原名按结构查（觉醒:陈、本角色技能），note_add 只查 <pos> 的展示文字；各反例独立
        catalog = chk._load_opt('actor_names.json')
        base = chk._load_opt('skill_rework.json')
        msg = 'skill_rework/skills/%s 仍写原名「%s」（天启篇改名 D294，改成 actor_names.json 的新名）'
        rework = copy.deepcopy(base)
        rework['skills']['10563']['desc'] = ['觉醒:陈']
        self.assertEqual([b[0] for b in chk.actor_names_leftover_rules(catalog, rework)], [msg % ('10563/desc/0', '陈')])
        rework = copy.deepcopy(base)
        rework['skills']['5470']['desc'][0] = '效果：身与意合，陈开局时获得「凝神」状态'
        self.assertEqual([b[0] for b in chk.actor_names_leftover_rules(catalog, rework)], [msg % ('5470/desc/0', '陈')])
        rework = copy.deepcopy(base)
        rework['skills']['10563']['desc'] = ['橙色光环，陈列在旁']  # 别的角色技能里的「陈」不算
        self.assertEqual(chk.actor_names_leftover_rules(catalog, rework), [])
        rework = copy.deepcopy(base)
        rework['skills']['10563']['note_add'] = '<pos=APs text=\\c[1]特效:召唤伏黑甚尔 size=18 color=rgba(255,255,255,1) line=false align=0>'
        self.assertEqual([b[0] for b in chk.actor_names_leftover_rules(catalog, rework)], [msg % ('10563/note_add', '伏黑甚尔')])
        rework = copy.deepcopy(base)
        rework['skills']['10563']['note_add'] = '<KyoUnique: 伏黑甚尔>'  # 内部标签不算
        self.assertEqual(chk.actor_names_leftover_rules(catalog, rework), [])

    def test_tuple_violations_report_line_by_line(self):
        # T583：actor_names／actor_notes 的规则返回 (说明, 违例值)，汇报要逐行打出、不能崩
        rework = copy.deepcopy(chk._load_opt('skill_rework.json'))
        rework['skills']['10563']['name'] = '超级贝吉特'
        rework['skills']['5470']['desc'][0] = '陈开局时获得「凝神」状态'
        bad = chk.actor_names_leftover_rules(chk._load_opt('actor_names.json'), rework)
        self.assertEqual(len(bad), 2)
        ok, out = run(chk._run_table, 'actor_names.json',
                      lambda t: chk.actor_names_leftover_rules(t, rework) + [('只有说明', None), '纯文字违例'])
        self.assertFalse(ok)
        self.assertEqual(out.splitlines(), ['actor_names.json 规则自检 4 项不过：']
                         + ['  %s：%r' % b for b in bad] + ['  只有说明', '  纯文字违例'])


class ActorRefsT568(unittest.TestCase):
    """T568：skill_rework.json、actor_notes.json 里的角色名写成 {角色号}，改名只改 actor_names.json。"""

    def setUp(self):
        self.names = chk._load_opt('actor_names.json')['names']

    def _raw(self, fname):
        return json.loads((chk.DATA_DIR / fname).read_text(encoding='utf-8'))

    def test_current_tables_pass(self):
        for fname in chk.ACTOR_REF_TABLES:
            self.assertEqual(chk.actor_ref_rules(self.names, fname, self._raw(fname)), [], fname)

    def test_literal_new_name_is_reported(self):
        raw = self._raw('skill_rework.json')
        raw['actors']['25']['name'] = self.names['25']
        raw['skills']['1202']['_note'] = '注释里写%s不算' % self.names['47']
        self.assertEqual([b[0] for b in chk.actor_ref_rules(self.names, 'skill_rework.json', raw)],
                         ['skill_rework.json actors/25/name 写死了角色名「%s」，改成 {25}' % self.names['25']])

    def test_literal_exemption_is_per_path_and_name(self):
        raw = self._raw('actor_notes.json')
        raw['actors']['154']['story'] += self.names['172']  # 登记过「菠萝包」的这一条，写别人的名字照报
        raw['actors']['25']['story'] += self.names['154']  # 别的位置写登记过的字照报
        self.assertEqual(sorted(b[0] for b in chk.actor_ref_rules(self.names, 'actor_notes.json', raw)), sorted([
            'actor_notes.json actors/154/story 写死了角色名「%s」，改成 {172}' % self.names['172'],
            'actor_notes.json actors/25/story 写死了角色名「%s」，改成 {154}' % self.names['154']]))

    def test_unknown_ref_is_reported_and_regex_backref_is_not(self):
        raw = {'a': ['{99999}登场'], 'note_sub': [['(x)', '${1}30%']]}
        self.assertEqual([b[0] for b in chk.actor_ref_rules(self.names, 'skill_rework.json', raw)],
                         ['skill_rework.json a/0 引用了命名表里没有的角色号 {99999}'])

    def test_rename_follows_one_line(self):
        names = dict(self.names, **{'25': '改名样例', '154': '另一个样例'})
        rework = chk.expand_actor_refs(self._raw('skill_rework.json'), names)
        notes = chk.expand_actor_refs(self._raw('actor_notes.json'), names)
        self.assertEqual(rework['actors']['25']['name'], '改名样例')
        self.assertEqual(rework['skills']['1770']['name'], '觉醒:改名样例')
        self.assertEqual(notes['actors']['25']['name'], '改名样例')
        self.assertEqual(notes['actors']['154']['name'], '另一个样例')
        self.assertIn('香甜的菠萝包', notes['actors']['154']['story'])  # 指食物，不跟着改


class PlaceholdersK116(unittest.TestCase):
    """启封占位角色 181～187（事项 116）：现表通过；名单缺人、进了改名表或图鉴、进了 actors、段里多号缺号、行不是对象、名字对不上要报。"""
    def setUp(self):
        self.args = [chk._load_opt(f) for f in ('actor_names.json', 'actor_notes.json', 'base_line.json', 'six_dim.json')]

    def test_current_passes(self):
        self.assertEqual(chk.placeholder_rules(*self.args), [])

    def test_broken(self):
        cases = [
            (lambda n, no, b, s: n['placeholders'].pop('187'), '要正好是'),
            (lambda n, no, b, s: n['names'].__setitem__('181', '芙空'), '不进 actor_names.names'),
            (lambda n, no, b, s: no['actors'].__setitem__('182', {'name': '咩咩子'}), '不进 actor_notes.actors'),
            (lambda n, no, b, s: no['placeholders']['183'].__setitem__('name', '超里德'), 'actor_notes.placeholders.183'),
            # 核查 P3-1：备注段多一个现役角色号、占位行换成字符串都要报
            (lambda n, no, b, s: no['placeholders'].__setitem__('11', {'name': '里德'}), 'actor_notes.placeholders 要正好是'),
            (lambda n, no, b, s: b['placeholders'].__setitem__('184', '待定'), 'base_line.placeholders.184 要是对象'),
            (lambda n, no, b, s: s['placeholders'].__setitem__('183', 'x'), 'six_dim.placeholders.183 要是对象'),
            # 核查 P2-1／P2-2：占位行进 actors 要报（六维打分、R4、对账都读 actors）
            (lambda n, no, b, s: b['actors'].__setitem__('181', dict(b['placeholders']['181'])), 'base_line：占位角色 181 不进 actors'),
            (lambda n, no, b, s: s['actors'].__setitem__('182', dict(s['placeholders']['182'])), 'six_dim：占位角色 182 不进 actors'),
            (lambda n, no, b, s: s['placeholders'].pop('181'), 'six_dim.placeholders 要正好是'),
            (lambda n, no, b, s: s['placeholders']['186'].__setitem__('name', '吕茂'), '名字'),
            (lambda n, no, b, s: b['placeholders'].__setitem__('11', {'name': '里德'}), 'base_line.placeholders 要正好是'),
            (lambda n, no, b, s: b.__setitem__('pending', {}), '不再用 pending'),
            # 核查 P3-2（R2）：占位草稿的职责、速度、tweak、class、六维字母与 R1～R3 都要校验
            (lambda n, no, b, s: b['placeholders']['181'].__setitem__('role', '错位'), 'base_line.placeholders.181 职责要是'),
            (lambda n, no, b, s: b['placeholders']['181'].__setitem__('speed', '极快'), 'base_line.placeholders.181 速度档要是'),
            (lambda n, no, b, s: b['placeholders']['181'].__setitem__('tweak', {'atk': {'mult': 1.5, 'reason': 'x'}}), 'base_line.placeholders.181 微调 atk'),
            (lambda n, no, b, s: s['placeholders']['181'].__setitem__('output', 'SSSS'), '不在'),
            (lambda n, no, b, s: s['placeholders']['181'].__setitem__('survive', 'SS'), 'R2 SS 与 SSS 合计至多 1 个'),
            (lambda n, no, b, s: s['placeholders']['183'].__setitem__('class', 'knight'), 'six_dim.placeholders.183 class 要是'),
            (lambda n, no, b, s: s['placeholders']['184'].__setitem__('dims', '错'), '待定行只能写 dims="待定"'),
            (lambda n, no, b, s: s['placeholders']['185'].__setitem__('output', 'S'), '待定行只能写 dims="待定"'),
        ]
        for mut, word in cases:
            a = copy.deepcopy(self.args)
            mut(*a)
            bad = chk.placeholder_rules(*a)
            self.assertTrue(any(word in str(x) for x in bad), (word, bad))


class SingleHitCapT641Tests(unittest.TestCase):
    """T641（T628 K-A）：单段有效系数与伤池解耦、超强者含档单段上限改拦、超强者区间表格式与全整数校验。"""

    def setUp(self):
        self.raw = json.loads((chk.DATA_DIR / 'skill_rework.json').read_text(encoding='utf-8'))
        self.bal = json.loads((chk.DATA_DIR / 'balance_table.json').read_text(encoding='utf-8'))
        self.merged = chk.apply_skill_tune(self.raw)

    def test_real_table_passes(self):
        self.assertEqual(chk.single_hit_cap_rules(self.raw, self.bal), [])

    def test_decouple_pool_vs_skills_filter(self):
        # T643：渡鸦 10122 渡魂鸦啄（mat4＋mhp1%，权重 4.25，伤池不进 eff → 4.25 ≤ 4.4）
        self.assertAlmostEqual(chk.single_hit_effective(self.merged, '10122', self.merged['skills']['10122']), 4.25, places=6)
        # T643：流萤 10622 天火轰击（atk2＋mat1, cap_hits=5，伤池不进 eff → 0.6）
        self.assertAlmostEqual(chk.single_hit_effective(self.merged, '10622', self.merged['skills']['10622']), 0.6, places=6)
        # T643：三笠 10730 雷枪（atk2，伤池不进 eff → 2.0）
        self.assertAlmostEqual(chk.single_hit_effective(self.merged, '10730', self.merged['skills']['10730']), 2.0, places=6)
        # T643：米拉 10140 赤鳞断（atk3.3 → 3＋mat? 现 atk3＋mat0.3 权重 3.3 × 鳞甲护身带 skills 过滤 1.3 → 4.29 ≤ 4.4）
        self.assertAlmostEqual(chk.single_hit_effective(self.merged, '10140', self.merged['skills']['10140']), 4.29, places=6)
        # 钟离 5670 地心·岩脊（带 skills 过滤 岩者 ×1.2）：仍进 eff（与未过滤前一致）
        r5670 = self.merged['skills']['5670']
        expected_5670 = float(r5670['damage']['coef']) * chk.skill_weight(r5670['damage']) * 1.2 / chk.cap_hits(r5670['damage'])
        for c in r5670['damage'].get('conds', []):
            expected_5670 *= chk.cond_max(c)
        self.assertAlmostEqual(chk.single_hit_effective(self.merged, '5670', r5670), expected_5670, places=6)

    def test_super_cap_blocks_unregistered_and_stale_pending(self):
        # 删掉一条超 4.4 的待拆登记（现表 T643+T645 已清空 23 条待拆；关掉 T643、T871 两层复原 10126 超限后删其登记）→ 必须拦
        t1 = copy.deepcopy(self.raw)
        t1['tune'].pop('T643', None)
        t1['tune'].pop('T871', None)  # T871 又改了 10126 的系数，不一起去掉就复原不到超限
        t1['rules']['single_hit_cap_pending'].pop('10126')
        bad1 = chk.single_hit_cap_rules(t1, self.bal)
        self.assertTrue(any('10126' in x and '含档' in x for x in bad1), bad1)
        # 新增一条未登记的超强者技能 coef=5（含档 12.5 > 11）→ 必须拦
        t2 = copy.deepcopy(self.raw)
        t2['skills']['999991'] = {'actor': 167, 'name': '测试超限招', 'kind': '常规', 'damage': {'coef': 5, 'stats': {'atk': 1}}}
        bad2 = chk.single_hit_cap_rules(t2, self.bal)
        self.assertTrue(any('999991' in x and '超过上限' in x for x in bad2), bad2)
        # 把一条已不超 4.4 的超强者技能（渡鸦 10122 eff=4.0 ≤ 4.4）塞进 pending → 必须拦
        t3 = copy.deepcopy(self.raw)
        t3['rules']['single_hit_cap_pending']['10122'] = '误登'
        bad3 = chk.single_hit_cap_rules(t3, self.bal)
        self.assertTrue(any('10122' in x and '已经不超上限' in x for x in bad3), bad3)

    def test_weak_and_strong_caps_unchanged(self):
        # 弱者超 8、强者超 11 仍然拦（且原卡也查）
        t1 = copy.deepcopy(self.raw)
        t1['skills']['999992'] = {'actor': 1, 'name': '强者超限', 'kind': '爆发', 'damage': {'coef': 12, 'stats': {'atk': 1}}}
        bad1 = chk.single_hit_cap_rules(t1, self.bal)
        self.assertTrue(any('999992' in x and '超过上限 11' in x for x in bad1), bad1)
        t2 = copy.deepcopy(self.raw)
        t2['skills']['999993'] = {'actor': 3, 'name': '弱者超限', 'kind': '爆发', 'damage': {'coef': 9, 'stats': {'atk': 1}}}
        bad2 = chk.single_hit_cap_rules(t2, self.bal)
        self.assertTrue(any('999993' in x and '超过上限 8' in x for x in bad2), bad2)

    def test_super_coef_bands_validation(self):
        cases = [
            (lambda r: r['rules'].__setitem__('single_hit_cap_incl_tier', []), 'single_hit_cap_incl_tier'),
            (lambda r: r['rules'].pop('super_coef_bands'), 'super_coef_bands 缺失'),
            (lambda r: r['rules']['super_coef_bands']['output']['常规'].__setitem__('main', [8.0, 11]), '整数'),
            (lambda r: r['rules']['super_coef_bands'].__setitem__('single_hit_max', 10), 'single_hit_max'),
            (lambda r: r['rules']['super_coef_bands'].__setitem__('followup_max_per_turn', 4), 'followup_max_per_turn'),
        ]
        for mut, word in cases:
            t = copy.deepcopy(self.raw)
            mut(t)
            bad = chk.single_hit_cap_rules(t, self.bal)
            self.assertTrue(any(word in x for x in bad), (word, bad))


class SkillOverridesPhase2GuardT646Tests(unittest.TestCase):
    """T646（T609 R1 P2-3）：30～33 层守层者变身二阶段 D248 守卫检查 F31 待判原因与 F30/F32/F33 集火类型、段数。"""

    def setUp(self):
        self.t = json.loads((chk.DATA_DIR / 'skill_overrides.json').read_text(encoding='utf-8'))

    def test_real_table_passes(self):
        self.assertEqual(chk.skill_overrides_rules(self.t), [])

    def test_f31_d438_aoe_major_and_segments_guarded(self):
        # F31 (929/3801) 按 D438 改全体大招 4 段：改单目标 scope=1 → 必须拦
        t1 = copy.deepcopy(self.t)
        t1['by_enemy']['929']['3801']['target'] = {'scope': 1, 'mode': 'original', 'group_pct': 100, 'random_can_repeat': False}
        bad1 = chk.skill_overrides_rules(t1)
        self.assertTrue(any('by_enemy.929.3801' in x and '31 层轮回绝境' in x for x in bad1), bad1)

        # F31 (929/3801) 改 kind=keep → 必须拦
        t2 = copy.deepcopy(self.t)
        row2 = t2['by_enemy']['929']['3801']
        row2['kind'] = 'keep'
        row2.pop('role', None)
        bad2 = chk.skill_overrides_rules(t2)
        self.assertTrue(any('by_enemy.929.3801' in x and '31 层轮回绝境' in x for x in bad2), bad2)

        # F31 (929/3801) 改段数为 7 → 必须拦
        t3 = copy.deepcopy(self.t)
        t3['by_enemy']['929']['3801']['segments'] = {'mode': 'equal', 'count': 7}
        bad3 = chk.skill_overrides_rules(t3)
        self.assertTrue(any('by_enemy.929.3801' in x and '31 层轮回绝境' in x for x in bad3), bad3)

    def test_f30_f32_f33_focus_kind_role_and_segments_guarded(self):
        for eid, sid, fl in (('538', '3798', 30), ('929', '3798', 32), ('930', '3798', 33)):
            # 改段数（7 → 6）→ 必须拦
            t1 = copy.deepcopy(self.t)
            t1['by_enemy'][eid][sid]['segments']['count'] = 6
            bad1 = chk.skill_overrides_rules(t1)
            self.assertTrue(any(f'by_enemy.{eid}.{sid}' in x and f'{fl} 层集火' in x for x in bad1), bad1)

            # 改 segments.mode（equal → original）→ 必须拦
            t2 = copy.deepcopy(self.t)
            t2['by_enemy'][eid][sid]['segments']['mode'] = 'original'
            bad2 = chk.skill_overrides_rules(t2)
            self.assertTrue(any(f'by_enemy.{eid}.{sid}' in x and f'{fl} 层集火' in x for x in bad2), bad2)

            # 改 kind=keep（仍保留 guardian_floor/focus_ref）→ 必须拦
            t3 = copy.deepcopy(self.t)
            row3 = t3['by_enemy'][eid][sid]
            row3['kind'] = 'keep'
            row3.pop('role', None)
            row3.pop('stat', None)
            row3.pop('power_pct', None)
            bad3 = chk.skill_overrides_rules(t3)
            self.assertTrue(any(f'by_enemy.{eid}.{sid}' in x and f'{fl} 层集火' in x for x in bad3), bad3)

            # 改 role=major（即使补 power_pct=250 过直伤基本校验）→ 二阶段守卫必须拦
            t4 = copy.deepcopy(self.t)
            row4 = t4['by_enemy'][eid][sid]
            row4['role'] = 'major'
            row4['power_pct'] = 250
            bad4 = chk.skill_overrides_rules(t4)
            self.assertTrue(any(f'by_enemy.{eid}.{sid}' in x and f'{fl} 层集火' in x for x in bad4), bad4)


class EnemyLineT607Tests(unittest.TestCase):
    """T607（E1）：enemy_line.json 校验——真表通过；小数系数、难度回合、十档缺档、认档映射、形状越界、基准线格式各改一处都要拦。"""

    def setUp(self):
        self.t = json.loads((chk.DATA_DIR / 'enemy_line.json').read_text(encoding='utf-8'))

    def _bad(self, mut, word):
        t = copy.deepcopy(self.t)
        mut(t)
        bad = chk.enemy_line_rules(t)
        self.assertTrue(any(word in x for x in bad), (word, bad))

    def test_real_table_passes(self):
        self.assertEqual(chk.enemy_line_rules(self.t), [])

    def test_floor_by_blocked(self):
        self._bad(lambda t: t.pop('floor_by'), 'floor_by.maps')
        self._bad(lambda t: t['floor_by']['maps']['186'].__setitem__('floor', 37), 'floor_by.maps.186')
        self._bad(lambda t: t['floor_by']['presets']['death']['omen'].__setitem__('floor', 0), 'floor_by.presets.death.omen')
        self._bad(lambda t: t['floor_by']['presets']['death'].__setitem__('omne', {'floor': 5}), 'floor_by.presets.death.omne')
        self._bad(lambda t: t['floor_by']['troops']['661'].__setitem__('tier', 'king'), 'floor_by.troops.661')
        self._bad(lambda t: t['floor_by']['seals'].pop('mo'), 'floor_by.seals')
        self._bad(lambda t: t['floor_by']['breaks']['824'].__setitem__('levels', [75, 60]), 'floor_by.breaks.824')
        self._bad(lambda t: t['floor_by']['level_floor'].reverse(), 'floor_by.level_floor')
        self._bad(lambda t: t['floor_by']['excluded']['troops'].append(661), 'floor_by.excluded')

    def test_float_coefficient_blocked(self):
        self._bad(lambda t: t['tiers']['rare'].__setitem__('out_share', 50.5), '附则 E')
        self._bad(lambda t: t['difficulty']['W'].__setitem__('lianyu', 1.75), '附则 E')
        self._bad(lambda t: t['modifiers']['very_uncommon'].__setitem__('hp', 1.25), '附则 E')

    def test_mode_and_turns_blocked(self):
        self._bad(lambda t: t.__setitem__('mode', 'live'), 'mode')
        self._bad(lambda t: t['difficulty']['N'].__setitem__('jianxian', 9), 'difficulty.N')
        self._bad(lambda t: t['tiers']['guardian']['hp_turns'].__setitem__('jianxian', 900), 'tiers.guardian.hp_turns')
        self._bad(lambda t: t['difficulty']['Q'].__setitem__('jianxian', [100, 100, 100, 100, 100, 90]), 'difficulty.Q.jianxian')
        self._bad(lambda t: t['difficulty']['segments'].pop(), 'difficulty.segments')

    def test_tiers_and_mapping_blocked(self):
        self._bad(lambda t: t['tiers'].pop('abyss'), 'tiers')
        self._bad(lambda t: t['prefixes'].__setitem__('精英', 'elitee'), 'prefixes.精英')
        self._bad(lambda t: t['prefix_modifiers'].__setitem__('十分罕见', 'nope'), 'prefix_modifiers.十分罕见')
        self._bad(lambda t: t['tiers']['rare'].__setitem__('max_grade', 'ultimate'), 'tiers.rare.max_grade')
        self._bad(lambda t: t['skill_grades'].__setitem__('major', 300), 'skill_grades')

    def test_shapes_and_base_blocked(self):
        self._bad(lambda t: t['shapes'].__setitem__('525', {'hp': 200}), 'shapes.525.hp')
        self._bad(lambda t: t['shapes'].__setitem__('525', {'speed': 110}), 'shapes.525.speed')
        self._bad(lambda t: t['base_line'].__setitem__('22', {'jianxian': {'H': 1000, 'E': 40000, 'S': 1, 'L': 1, 'team': []}}), 'base_line.22.jianxian.team')
        self._bad(lambda t: t['base_line'].__setitem__('40', {}), 'base_line.40')

    @staticmethod
    def _base_row(**kw):
        team = [{'mhp': m, 'def': 3000, 'mdf': 3000} for m in (9000, 10000, 11000, 10000)]
        row = {'H': 1000, 'E': 40000, 'S': 300, 'L': 100, 'A': {'atk': 2000, 'mat': 2000}, 'G': {'2': 150}, 'team': team}
        row.update(kw)
        return row

    def test_r1_generator_inputs_blocked(self):
        """R1 P2-3：小o 复核四个反例逐一要拦；合法基准行要放行。"""
        self._bad(lambda t: t['rules'].__setitem__('focus_pct', 'not an integer'), 'rules.focus_pct')
        self._bad(lambda t: t['modifiers']['very_uncommon'].__setitem__('hp', -1), 'modifiers.very_uncommon.hp')
        self._bad(lambda t: t['difficulty']['floor_overrides'].__setitem__('29', {'jianxian': {'E_direct': 0}}),
                  'difficulty.floor_overrides.29.jianxian.E_direct')
        zero_team = self._base_row(team=[{'mhp': 0} for _ in range(4)])
        zero_team.pop('A')
        self._bad(lambda t: t['base_line'].__setitem__('22', {'jianxian': zero_team}), 'base_line.22.jianxian.A')
        self._bad(lambda t: t['base_line'].__setitem__('22', {'jianxian': zero_team}), 'base_line.22.jianxian.team[0].mhp')
        self._bad(lambda t: t['rules'].__setitem__('x_hi_cap', 0), 'rules.x_hi_cap')
        self._bad(lambda t: t['base_line'].__setitem__('22', {'jianxian': self._base_row(G={'2': -5})}), 'base_line.22.jianxian.G')
        ok = copy.deepcopy(self.t)
        ok['base_line']['22'] = {'jianxian': self._base_row()}
        ok['difficulty']['floor_overrides']['29'] = {'lianyu': {'E_direct': 82000}}
        self.assertEqual(chk.enemy_line_rules(ok), [])

    def test_targets(self):  # T993 生效层最终值表
        row = {'mhp': 1000, 'atk': 10, 'mat': 10, 'def': 5, 'mdf': 5}
        t = copy.deepcopy(self.t)
        t['targets'] = {'jianxian': {'22': {'458': {'0:462': dict(row), '1:9': dict(row, agi=3)}}}}
        self.assertEqual(chk.enemy_line_rules(t), [])
        at = lambda t, k='0:462': t['targets']['jianxian']['22']['458'][k]
        for mut in (lambda t: t['targets'].__setitem__('easy', {}), lambda t: t['targets']['jianxian'].__setitem__('37', {}),
                    lambda t: t['targets']['jianxian']['22'].__setitem__('x', {}), lambda t: t['targets']['jianxian']['22']['458'].__setitem__('462', dict(row)),
                    lambda t: at(t).pop('mdf'), lambda t: at(t).__setitem__('atk', 1.5), lambda t: at(t).__setitem__('mhp', 0), lambda t: at(t).__setitem__('hp', 5)):
            bad = copy.deepcopy(t)
            mut(bad)
            self.assertTrue(any('targets' in x for x in chk.enemy_line_rules(bad)))


class BossMechanicsT610Tests(unittest.TestCase):
    """T610（E4＋R1＋D436～D439 拍板）：到点秒杀警告与彩蛋、D437 撤 cast_target 调低多段、D438 轮回绝境全体大招、D439 扣最大蓝TP 20% 守卫。"""

    def setUp(self):
        self.el = json.loads((chk.DATA_DIR / 'enemy_line.json').read_text(encoding='utf-8'))
        self.ovr = json.loads((chk.DATA_DIR / 'skill_overrides.json').read_text(encoding='utf-8'))

    def test_real_tables_pass_and_e4_entries_present(self):
        self.assertEqual(chk.enemy_line_rules(self.el), [])
        self.assertEqual(chk.skill_overrides_rules(self.ovr), [])
        # 轮回困难 1460 在启封整条去掉（T996），两段清空；D437：守层者多段大招保持 major 250 并标「待复量定」
        self.assertEqual(self.el['mechanics']['addon_states'], {})
        self.assertEqual(self.el['mechanics']['dr_states'], {})
        for sid in ('6101', '771', '2353', '2654'):
            row_g = self.ovr['by_battle_grade']['guardian'][sid]
            self.assertEqual(row_g['role'], 'major')
            self.assertEqual(row_g['power_pct'], 250)
            self.assertEqual(row_g.get('decision_ref'), 'D437')
            self.assertEqual(row_g.get('tuning_status'), '待复量定')
        # D436：303 秃头男彩蛋排除、983/8203 实战警告配置（一场一次，与敌群页首次触发回合对齐，无 repeat_every）、8208 照原版开场提示
        self.assertIn('303', self.el['mechanics']['easter_egg_excluded'])
        for sid, exp_t, exp_w in (('983', 10, 9), ('8203', 20, 19)):
            ew_el = self.el['mechanics']['enrage_warnings'][sid]
            self.assertEqual(ew_el['mode'], 'live_warning')
            self.assertEqual(ew_el['trigger_turn'], exp_t)
            self.assertEqual(ew_el['warn_turn'], exp_w)
            self.assertIs(ew_el.get('once_per_battle'), True)
            self.assertNotIn('repeat_every', ew_el)
            self.assertNotIn('ui_todo', ew_el)
            self.assertTrue(ew_el.get('ui_status'))
            ew_ov = self.ovr['default'][sid]['enrage_warning']
            self.assertEqual(ew_ov['mode'], 'live_warning')
            self.assertEqual(ew_ov['trigger_turn'], exp_t)
            self.assertEqual(ew_ov['warn_turn'], exp_w)
            self.assertIs(ew_ov.get('once_per_battle'), True)
            self.assertNotIn('repeat_every', ew_ov)
        self.assertEqual(self.el['mechanics']['enrage_warnings']['8208']['mode'], 'original_opening_hint')
        ew_825 = self.el['mechanics']['enrage_warnings']['troop_825']
        self.assertEqual(ew_825['mode'], 'live_warning')
        self.assertEqual(ew_825['trigger_kind'], 'troop_wipe')
        self.assertEqual((ew_825['trigger_turn'], ew_825['warn_turn']), (30, 29))
        self.assertIs(ew_825.get('once_per_battle'), True)
        self.assertNotIn('repeat_every', ew_825)
        ew_2014 = self.el['mechanics']['enrage_warnings']['troop_2014']
        self.assertEqual(ew_2014['mode'], 'story_defeat_excluded')
        self.assertTrue(ew_2014.get('note'))
        for sid in ('983', '1692', '8203', '8208'):
            self.assertEqual(self.ovr['default'][sid]['kind'], 'keep')
            self.assertEqual(self.ovr['default'][sid]['decision_ref'], 'D436')
        # D438：轮回绝境照旧打全队，按全体大招 4 段
        for sid in ('3801', '4082', '4100', '4118', '4357'):
            r = self.ovr['default'][sid]
            self.assertEqual((r['kind'], r['role'], r['target']['scope'], r['segments']['count']), ('direct', 'major', 2, 4))
        for eid in ('530', '532', '535', '929'):
            r = self.ovr['by_enemy'][eid]['3801']
            self.assertEqual((r['kind'], r['role'], r['target']['scope'], r['segments']['count']), ('direct', 'major', 2, 4))
        # D439：6 招抽蓝改扣目标最大蓝 20%，净化之雷 857/4013 改扣目标最大蓝/TP 各 20%
        for sid in ('500', '550', '853', '977', '4012', '4152'):
            r = self.ovr['default'][sid]
            self.assertEqual(r['kind'], 'mechanic_resource')
            self.assertEqual(r['resource']['mp_max_pct'], 20)
        for sid in ('857', '4013'):
            rd = self.ovr['default'][sid]['side_effects']['resource_drain']
            self.assertEqual((rd['mp_max_pct'], rd['tp_max_pct']), (20, 20))
        # P2-1：6104 仅加 mhp，6106/6056 含 mhp 与 atk/mat
        self.assertEqual(self.el['mechanics']['growth_skills']['6104']['affects'], ['mhp'])
        self.assertIn('atk', self.el['mechanics']['growth_skills']['6106']['affects'])
        self.assertIn('mhp', self.el['mechanics']['growth_skills']['6056']['affects'])
        # D299 吸血留待定
        self.assertIsNone(self.el['mechanics']['lifesteal']['pct'])
        # P2-2 + T994：5557=15%，8202 已清零改直伤 minor 并标设计改动，10527 改直伤，10503/10504/8206/8207 标设计改动
        self.assertEqual(self.ovr['default']['5557']['hp']['cap_per_target_cast_pct'], 15)
        self.assertEqual(self.ovr['by_enemy']['960']['8202']['kind'], 'direct')
        self.assertEqual(self.ovr['by_enemy']['960']['8202']['role'], 'minor')
        self.assertTrue(self.ovr['by_enemy']['960']['8202'].get('design_change'))
        self.assertEqual(self.ovr['default']['10527']['kind'], 'direct')
        for sid in ('10503', '10504', '8207'):
            self.assertTrue(self.ovr['default'][sid].get('design_change'))
            self.assertTrue(self.ovr['default'][sid].get('live_tianqi_ref'))
        self.assertTrue(self.ovr['by_enemy']['961']['8206'].get('design_change'))
        # P3：已定掉项
        self.assertEqual(self.ovr['default']['372']['segments']['count'], 5)
        self.assertEqual(self.ovr['default']['2662']['target']['scope'], 2)
        self.assertEqual(self.ovr['default']['3570']['kind'], 'mechanic_heal')

    def test_enemy_line_mechanics_bad_cases_blocked(self):
        # D437：再写回 cast_target 必须拦
        t1 = copy.deepcopy(self.el)
        t1['mechanics']['addon_states']['1460'] = {'atk': 100, 'mat': 100, 'skill': 8111, 'per': 'cast_target'}
        self.assertTrue(any('addon_states.1460' in x for x in chk.enemy_line_rules(t1)))

        # D436：警告回合算错、写回 repeat_every 或 trigger_turn 与敌群页不符必须拦
        t1b = copy.deepcopy(self.el)
        t1b['mechanics']['enrage_warnings']['983']['warn_turn'] = 8
        self.assertTrue(any('enrage_warnings.983' in x for x in chk.enemy_line_rules(t1b)))
        t1c = copy.deepcopy(self.el)
        t1c['mechanics']['enrage_warnings']['983']['repeat_every'] = 10
        self.assertTrue(any('enrage_warnings.983' in x for x in chk.enemy_line_rules(t1c)))
        if (chk.DB_DIR / 'Troops.json').is_file():
            t1d = copy.deepcopy(self.el)
            t1d['mechanics']['enrage_warnings']['983']['trigger_turn'] = 11
            t1d['mechanics']['enrage_warnings']['983']['warn_turn'] = 10
            self.assertTrue(any('enrage_warnings.983.troop_sync' in x for x in chk.enemy_line_rules(t1d)))
            t1e = copy.deepcopy(self.el)
            t1e['mechanics']['enrage_warnings']['troop_825']['trigger_turn'] = 29
            t1e['mechanics']['enrage_warnings']['troop_825']['warn_turn'] = 28
            self.assertTrue(any('enrage_warnings.troop_825.troop_sync' in x for x in chk.enemy_line_rules(t1e)))
            # 雷劫使（T823）是敌人自灭（撑过回合即胜），若误配成 troop_wipe 必须拦
            t1f = copy.deepcopy(self.el)
            t1f['mechanics']['enrage_warnings']['troop_823'] = {
                'enemy_ids': [933], 'troop_ids': [823], 'trigger_kind': 'troop_wipe', 'name': '雷劫',
                'trigger_turn': 15, 'warn_turn': 14, 'lead_turns': 1, 'once_per_battle': True,
                'mode': 'live_warning', 'warning_text': '测试误配', 'ui_status': '测试',
            }
            self.assertTrue(any('enrage_warnings.troop_823.troop_sync' in x for x in chk.enemy_line_rules(t1f)))

        t2 = copy.deepcopy(self.el)
        t2['mechanics']['growth_skills']['6104']['heal_pct'] = 150
        self.assertTrue(any('growth_skills.6104' in x for x in chk.enemy_line_rules(t2)))

        t2b = copy.deepcopy(self.el)
        t2b['mechanics']['growth_skills']['6104']['affects'] = ['mhp', 'atk']
        self.assertTrue(any('growth_skills.6104.affects' in x for x in chk.enemy_line_rules(t2b)))

        t3 = copy.deepcopy(self.el)
        t3['mechanics']['lifesteal']['basis'] = 'damage_dealt'
        self.assertTrue(any('mechanics.lifesteal' in x for x in chk.enemy_line_rules(t3)))

        t4 = copy.deepcopy(self.el)
        t4['mechanics']['target_hp_caps_pct']['max_hp_by_tier']['guardian'] = 30
        self.assertTrue(any('target_hp_caps_pct' in x for x in chk.enemy_line_rules(t4)))

    def test_skill_overrides_e4_guards_blocked(self):
        o1 = copy.deepcopy(self.ovr)
        o1['by_enemy']['54']['372']['segments']['count'] = 7
        self.assertTrue(any('by_enemy.54.372' in x for x in chk.skill_overrides_rules(o1)))

        o2 = copy.deepcopy(self.ovr)
        o2['by_enemy']['129']['903']['segments']['count'] = 2
        self.assertTrue(any('by_enemy.129.903' in x for x in chk.skill_overrides_rules(o2)))

        o3 = copy.deepcopy(self.ovr)
        o3['default']['8207']['removed_formula_inputs'] = []
        self.assertTrue(any('removed_formula_inputs' in x for x in chk.skill_overrides_rules(o3)))

        o4 = copy.deepcopy(self.ovr)
        o4['default']['3570']['heal']['basis'] = 'fixed'
        self.assertTrue(any('default.3570.heal' in x for x in chk.skill_overrides_rules(o4)))

        o5 = copy.deepcopy(self.ovr)
        o5['default']['10503'].pop('live_tianqi_ref', None)
        self.assertTrue(any('default.10503.design_change' in x for x in chk.skill_overrides_rules(o5)))

        o6 = copy.deepcopy(self.ovr)
        o6['default']['500']['resource']['mp_max_pct'] = 0
        self.assertTrue(any('default.500.resource' in x for x in chk.skill_overrides_rules(o6)))

        # R2 P2-5 反例：去掉 6101 待复量定标记或无测算改回 150 必须拦
        o7 = copy.deepcopy(self.ovr)
        o7['by_battle_grade']['guardian']['6101'].pop('tuning_status', None)
        self.assertTrue(any('by_battle_grade.guardian.6101' in x for x in chk.skill_overrides_rules(o7)))

        o8 = copy.deepcopy(self.ovr)
        o8['by_battle_grade']['guardian']['6101']['role'] = 'minor'
        o8['by_battle_grade']['guardian']['6101']['power_pct'] = 150
        self.assertTrue(any('by_battle_grade.guardian.6101' in x for x in chk.skill_overrides_rules(o8)))


class SkillOverridesT994PendingZeroTests(unittest.TestCase):
    """T994／返修1：全表 pending=0、schema_doc、pending_fields、4332 不重复余波一次、8084、六耳猕猴不耗 TP 与 16 种错全拦。"""

    def setUp(self):
        self.ovr = json.loads((chk.DATA_DIR / 'skill_overrides.json').read_text(encoding='utf-8'))

    def test_real_table_zero_pending_and_reports_pending_fields(self):
        self.assertEqual(chk.skill_overrides_rules(self.ovr), [])
        self.assertEqual(self.ovr['review_queue'], {})
        row_n, by_f = chk.skill_overrides_pending_field_counts(self.ovr)
        self.assertEqual(row_n, 169)
        self.assertEqual(by_f, {'power_pct': 27, 'heal.pct': 29, 'side_effects.lifesteal_cap.pct': 114})
        ok, out = run(chk.check_skill_overrides, None)
        self.assertTrue(ok, out)
        self.assertIn('pending=0', out)
        self.assertIn('pending_fields 行=169', out)
        self.assertIn('power_pct=27', out)
        self.assertIn('heal.pct=29', out)
        self.assertIn('side_effects.lifesteal_cap.pct=114', out)

    def test_any_pending_blocked(self):
        t1 = copy.deepcopy(self.ovr)
        t1['default']['113']['kind'] = 'pending'
        t1['default']['113']['reason'] = 'mixed_role'
        self.assertTrue(any('pending_zero' in x for x in chk.skill_overrides_rules(t1)))

        t2 = copy.deepcopy(self.ovr)
        t2['review_queue'] = {'mixed_role': [['default', '', 113]]}
        self.assertTrue(any('review_queue' in x for x in chk.skill_overrides_rules(t2)))

        t3 = copy.deepcopy(self.ovr)
        t3['special_cases']['reachability']['status'] = 'pending'
        self.assertTrue(any('special_cases.reachability' in x for x in chk.skill_overrides_rules(t3)))

        t4 = copy.deepcopy(self.ovr)
        t4['summon_samples']['war_reinforcement']['action']['kind'] = 'pending'
        self.assertTrue(any('summon_samples' in x for x in chk.skill_overrides_rules(t4)))

    def test_new_fields_and_guards_blocked(self):
        # 雷劫 8079/8080/8084 必须 once_per_cast=true 且 10%
        for sid in ('8079', '8080', '8084'):
            t = copy.deepcopy(self.ovr)
            t['default'][sid]['hp']['once_per_cast'] = False
            self.assertTrue(any(f'default.{sid}.hp' in x for x in chk.skill_overrides_rules(t)), sid)
            t2 = copy.deepcopy(self.ovr)
            t2['default'][sid]['hp']['rate_pct'] = 20
            self.assertTrue(any(f'default.{sid}.hp_once' in x for x in chk.skill_overrides_rules(t2)), sid)

        # 8081/8084 清零固定扣血、2121 禁用 ChangeTo、359.1902 取消耗 TP
        for sid in ('8081', '8084'):
            t = copy.deepcopy(self.ovr)
            t['default'][sid]['side_effects']['strip_seq_fixed_hp'] = False
            self.assertTrue(any(f'default.{sid}.strip_seq_fixed_hp' in x for x in chk.skill_overrides_rules(t)), sid)

        t4 = copy.deepcopy(self.ovr)
        t4['default']['2121']['side_effects']['ignore_change_to'] = False
        self.assertTrue(any('default.2121.ignore_change_to' in x for x in chk.skill_overrides_rules(t4)))

        t_tp = copy.deepcopy(self.ovr)
        t_tp['by_enemy']['359']['1902']['cost_override']['tp'] = 20
        self.assertTrue(any('by_enemy.359.1902.tp_free' in x for x in chk.skill_overrides_rules(t_tp)))

        # 4332 随机不重复且余波只打一次
        t_4332 = copy.deepcopy(self.ovr)
        t_4332['default']['4332']['target']['random_can_repeat'] = True
        self.assertTrue(any('default.4332.no_repeat_tail_once' in x for x in chk.skill_overrides_rules(t_4332)))

        # 缺数字段漏 pending_fields 必须拦；旧字段 needs_base_line 回流必须拦
        t7 = copy.deepcopy(self.ovr)
        t7['default']['915'].pop('pending_fields', None)
        self.assertTrue(any('default.915.pending_fields' in x for x in chk.skill_overrides_rules(t7)))

        t7b = copy.deepcopy(self.ovr)
        t7b['default']['915']['needs_base_line'] = True
        self.assertTrue(any('default.915.keys' in x for x in chk.skill_overrides_rules(t7b)))

        # 常规小怪 action_overrides 超过 1 动必须拦；首领超过 2 动必须拦；空 ratings 必须拦
        t8 = copy.deepcopy(self.ovr)
        t8['action_overrides']['307']['max_actions'] = 2
        self.assertTrue(any('action_overrides.307' in x for x in chk.skill_overrides_rules(t8)))

        t9 = copy.deepcopy(self.ovr)
        t9['action_overrides']['756']['max_actions'] = 3
        self.assertTrue(any('action_overrides.756' in x for x in chk.skill_overrides_rules(t9)))

        t9b = copy.deepcopy(self.ovr)
        t9b['action_overrides']['307']['ratings'] = {}
        self.assertTrue(any('action_overrides.307.ratings' in x for x in chk.skill_overrides_rules(t9b)))

        # 缺表头 schema_doc 或 pending_fields_rule 改坏必须拦
        t10 = copy.deepcopy(self.ovr)
        t10.pop('schema_doc', None)
        self.assertTrue(any('schema_doc' in x for x in chk.skill_overrides_rules(t10)))

    def test_review_report_16_faults_all_blocked(self):
        """T994 返修1（P2-5）：核查报告第 6 节造的 16 种错全部拦下。"""
        has_db = (chk.DB_DIR / 'Skills.json').is_file() and (chk.DB_DIR / 'Enemies.json').is_file()

        def mutate_and_check(name, fn, need_db=False):
            if need_db and not has_db:
                return
            t = copy.deepcopy(self.ovr)
            fn(t)
            bad = chk.skill_overrides_rules(t)
            self.assertTrue(bool(bad), f'故障未拦下：{name}')

        # 1. 塞回待定
        mutate_and_check('1_塞回待定', lambda t: t['default']['113'].update({'kind': 'pending', 'reason': 'mixed_role'}))
        # 2. 条件总段数写错
        mutate_and_check('2_条件总段数写错', lambda t: t['default']['754']['segments']['conditional_extra_segments'].__setitem__('max_total_count', 5))
        # 3. 雷劫改成每次都扣
        mutate_and_check('3_雷劫改每次都扣', lambda t: t['default']['8079']['hp'].__setitem__('once_per_cast', False))
        # 4. 2428 去掉改打我方
        mutate_and_check('4_2428去掉改打我方', lambda t: t['default']['2428']['target'].pop('seq_enemies_as'))
        # 5. 4332 段数改成 9
        mutate_and_check('5_4332段数改9', lambda t: t['default']['4332']['segments'].__setitem__('count', 9))
        # 6. 删掉 754 条件段
        mutate_and_check('6_删754条件段', lambda t: t['default']['754']['segments'].pop('conditional_extra_segments'))
        # 7. 条件名乱写
        mutate_and_check('7_条件名乱写', lambda t: t['default']['754']['segments']['conditional_extra_segments'].__setitem__('condition', 'bogus_cond'))
        # 8. 给普通招乱标改打我方
        mutate_and_check('8_普通招乱标改打我方', lambda t: (
            t['default']['1']['target'].__setitem__('seq_enemies_as', 'target'),
            t['default']['1'].__setitem__('design_change', True),
            t['default']['1'].__setitem__('live_tianqi_ref', 'fake'),
        ))
        # 9. 给已定招乱标缺字段
        mutate_and_check('9_已定招乱标缺字段', lambda t: t['default']['1'].__setitem__('pending_fields', ['power_pct']))
        # 10. 评分写不存在的招
        mutate_and_check('10_评分写不存在的招', lambda t: t['action_overrides']['307']['ratings'].__setitem__('9999', {'orig_rating': 5, 'new_rating': 3, 'reason': 'x'}), need_db=True)
        # 11. 原评分写错
        mutate_and_check('11_原评分写错', lambda t: t['action_overrides']['307']['ratings']['1715'].__setitem__('orig_rating', 8), need_db=True)
        # 12. 把稀有怪改成首领两动
        mutate_and_check('12_稀有怪改首领两动', lambda t: t['action_overrides']['307'].update({'tier': 'boss', 'max_actions': 2}), need_db=True)
        # 13. 字段名拼错
        mutate_and_check('13_字段名拼错', lambda t: t['default']['1'].__setitem__('power_ptc', 100))
        # 14. 删掉余波
        mutate_and_check('14_删掉余波', lambda t: (
            t['default']['874']['target'].pop('mixed_tail_scope'),
            t['default']['874']['target'].pop('mixed_tail_once_per_cast'),
        ))
        # 15. 目标范围改错
        mutate_and_check('15_目标范围改错', lambda t: (
            t['default']['1']['target'].__setitem__('scope', 2),
            t['default']['1']['target'].__setitem__('group_pct', 60),
        ), need_db=True)
        # 16. 整行删掉 2428
        mutate_and_check('16_整行删2428', lambda t: t['default'].pop('2428'))


class RunewordsCheckTest(unittest.TestCase):
    """T675（2K）：runewords.json 36 条配方表校验与防碰撞守卫。"""

    def setUp(self):
        self.t = chk._load_opt('runewords.json')
        self.db = json.loads(chk.RUNEWORDS_DB.read_text(encoding='utf-8')) if chk.RUNEWORDS_DB.is_file() else None

    def test_current_table_passes(self):
        self.assertEqual(chk.runewords_rules(self.t, self.db), [])

    def test_rejects_decimal_pct(self):
        t = copy.deepcopy(self.t)
        t['recipes'][0]['pct'] = 10.5
        bad = chk.runewords_rules(t, self.db)
        self.assertTrue(any('pct' in x for x in bad), bad)

    def test_rejects_suffix_collision(self):
        t = copy.deepcopy(self.t)
        # 让石心（armor, 5 颗）以铜墙铁壁（armor, 3 颗）结尾 → 必须拦
        by_id = {r['id']: r for r in t['recipes']}
        by_id[26]['materials'] = [286, 286] + list(by_id[21]['materials'])
        bad = chk.runewords_rules(t, self.db)
        self.assertTrue(any('前缀/尾缀' in x for x in bad), bad)

    def test_rejects_wrong_stone_len(self):
        t = copy.deepcopy(self.t)
        t['recipes'][0]['materials'] = [300, 300]
        bad = chk.runewords_rules(t, self.db)
        self.assertTrue(any('materials' in x for x in bad), bad)


class HorsemenElementRules(unittest.TestCase):
    def setUp(self):
        self.hm = json.loads((REAL_DIR / 'horsemen.json').read_text(encoding='utf-8'))

    def test_real_passes(self):
        self.assertEqual(chk.horsemen_rules(self.hm), [])

    def test_bad_elements_and_calib(self):
        t1 = copy.deepcopy(self.hm)
        t1['adds']['element'] = 1  # 物理(1)不在 13 种活跃元素池内
        self.assertTrue(any('adds/element' in x for x in chk.horsemen_rules(t1)))

        t1b = copy.deepcopy(self.hm)
        t1b['adds']['element'] = 10  # 治疗(10)不在 13 种活跃元素池内
        self.assertTrue(any('adds/element' in x for x in chk.horsemen_rules(t1b)))

        t2 = copy.deepcopy(self.hm)
        del t2['knights']['war']['bomb']['thunder_element']
        self.assertTrue(any('thunder_element' in x for x in chk.horsemen_rules(t2)))

        t3 = copy.deepcopy(self.hm)
        t3['elem_calib_pct']['body']['war'] = 112.5  # 非整数
        self.assertTrue(any('elem_calib_pct.body.war' in x for x in chk.horsemen_rules(t3)))

        t4 = copy.deepcopy(self.hm)
        t4['elem_calib_pct']['shadow']['death'] = True  # bool 不算整数
        self.assertTrue(any('elem_calib_pct.shadow.death' in x for x in chk.horsemen_rules(t4)))


class SuitSingleFixedCheckTest(unittest.TestCase):
    """T672（2E）＋T717（D308）：suit_single_fixed.json 49 套有成员纯单件套＋42 套空单件套拆归固词、33 套压线与 4 套双计去重校验。"""

    def setUp(self):
        self.t = chk._load_opt('suit_single_fixed.json')
        self.tpl = chk._load_opt('suit_template.json')
        self.db = json.loads(chk.EQUIP_SUITS_DB.read_text(encoding='utf-8')) if chk.EQUIP_SUITS_DB.is_file() else None

    def test_current_table_passes(self):
        self.assertEqual(chk.suit_single_fixed_rules(self.t, self.db, self.tpl), [])
        self.assertEqual(len(self.t['suits']), 49)
        self.assertEqual(len(self.t['empty_single_ids']), 42)
        dm = [e for e in self.t['suits'].values() if e['category'] == 'drop_money']
        self.assertEqual(len(dm), 34)

    def test_rejects_drop_money_over_cap(self):
        t = copy.deepcopy(self.t)
        t['suits']['47']['effects']['drop_plus'] = 30
        bad = chk.suit_single_fixed_rules(t, self.db, self.tpl)
        self.assertTrue(any('suits.47' in x and '压线' in x for x in bad), bad)

    def test_rejects_both_not_5_5(self):
        t = copy.deepcopy(self.t)
        t['suits']['7']['effects']['drop_plus'] = 6
        t['suits']['7']['effects']['money_plus'] = 4
        bad = chk.suit_single_fixed_rules(t, self.db, self.tpl)
        self.assertTrue(any('suits.7' in x and 'D308' in x for x in bad), bad)

    def test_rejects_duplicate_skill_residual(self):
        for sid, sk in (('3', [277]), ('215', [277, 281]), ('216', [351]), ('219', [4818])):
            t = copy.deepcopy(self.t)
            t['suits'][sid]['effects']['skills'] = sk
            bad = chk.suit_single_fixed_rules(t, self.db, self.tpl)
            self.assertTrue(any('suits.%s' % sid in x and '双计' in x for x in bad), (sid, bad))

    def test_rejects_combat_effect_drift(self):
        t = copy.deepcopy(self.t)
        t['suits']['8']['effects']['states'] = [39]
        bad = chk.suit_single_fixed_rules(t, self.db, self.tpl)
        self.assertTrue(any('suits.8' in x and '额不变' in x for x in bad), bad)

    def test_rejects_non_equip_bucket(self):
        t = copy.deepcopy(self.t)
        t['suits']['8']['ledger_bucket'] = 'suit'
        bad = chk.suit_single_fixed_rules(t, self.db, self.tpl)
        self.assertTrue(any('ledger_bucket' in x for x in bad), bad)

    def test_rejects_placeholder_or_missing_rename(self):
        for sid, title in (('135', None), ('32', None), ('80', None), ('192', None), ('193', None), ('213', None), ('221', None), ('8', '缝合小刀 旧')):
            t = copy.deepcopy(self.t)
            if title is None:
                t['suits'][sid].pop('display_name')
            else:
                t['suits'][sid]['name'] = title
            bad = chk.suit_single_fixed_rules(t, self.db, self.tpl)
            self.assertTrue(any('suits.%s' % sid in x for x in bad), (sid, bad))
        self.assertIsNone(chk.SUIT_TITLE_PLACEHOLDER.search('新手护符'))

    def test_rejects_redesign_belt135_revert(self):
        # T721 R2（P3-1）：保留新标题、把 #135 类别与效果回退回原版 combat＋699/700，带或不带 EquipSuits 都必须拦下
        t = copy.deepcopy(self.t)
        t['suits']['135']['category'] = 'combat'
        t['suits']['135']['effects'] = {'states': [699, 700]}
        for db in (self.db, None):
            bad = chk.suit_single_fixed_rules(t, db, self.tpl)
            self.assertTrue(any('suits.135' in x and '重做类别' in x for x in bad), (db is not None, bad))
            self.assertTrue(any('suits.135' in x and '重做 effects' in x for x in bad), (db is not None, bad))
        # 类别仍为 drop_money 但效果漂移也必须拦下
        t2 = copy.deepcopy(self.t)
        t2['suits']['135']['effects'] = {'drop_plus': 6, 'money_plus': 4}
        bad2 = chk.suit_single_fixed_rules(t2, self.db, self.tpl)
        self.assertTrue(any('suits.135' in x and 'effects' in x for x in bad2), bad2)

    def test_rejects_missing_single_suit(self):
        t = copy.deepcopy(self.t)
        t['suits'].pop('3')
        bad = chk.suit_single_fixed_rules(t, self.db, self.tpl)
        self.assertTrue(any('不漏不多' in x for x in bad), bad)


class StatFoldAndForceCut(unittest.TestCase):
    """T870：副属性折算表、连放牌打折的格式。"""
    GOOD = {'panel': {'main': 12580, 'off': 3583, 'agi': 5182, 'luk': 3829}, 'pct': {'agi': 240, 'luk': 330, 'pair': 160}}

    def test_stat_fold(self):
        self.assertEqual(chk.stat_fold_rules(self.GOOD), [])
        self.assertTrue(chk.stat_fold_rules(None))
        for sec, k, v in (('pct', 'agi', 250), ('pct', 'luk', 3.3), ('pct', 'pair', 165), ('panel', 'agi', 0), ('panel', 'main', 25160)):
            bad = copy.deepcopy(self.GOOD)
            bad[sec][k] = v
            self.assertTrue(chk.stat_fold_rules(bad), (sec, k, v))
        bad = copy.deepcopy(self.GOOD)
        del bad['pct']['pair']
        self.assertTrue(chk.stat_fold_rules(bad))

    def test_force_cut(self):
        t = lambda fc: {'skills': {'9967': {'force_cut': fc}}}
        self.assertEqual(chk.coef_integer_rules(t({'ce': 1683, 'pct': 28})), [])
        for fc in ({'ce': 1683, 'pct': 0.28}, {'ce': 1683, 'pct': 0}, {'ce': 1683}, {'ce': 0, 'pct': 28}, 28):
            self.assertTrue(chk.coef_integer_rules(t(fc)), fc)


class T881Rows(unittest.TestCase):
    """T881：mastery_cap 必带 level_pct、放完降生命 self_hp_to、状态受伤加成 taken_pct 的格式。"""
    def setUp(self):
        self.t = copy.deepcopy(chk._read_table('skill_rework.json'))

    def bad(self, word):
        return [x for x in chk.skill_rework_rules(self.t) if word in x]

    def test_ok(self):
        self.assertEqual(self.bad('T881'), [])

    def test_mastery_cap_needs_level(self):
        del self.t['attack_line']['actors']['152']['level_pct']
        self.assertTrue(self.bad('就要写 level_pct'))

    def test_self_hp_to(self):
        for v in (0, 0.5, '1', True):
            self.t['skills']['10458']['self_hp_to'] = v
            self.assertTrue(self.bad('self_hp_to'), v)

    def test_taken_pct(self):
        for v in (0, 0.5, 301, True):
            self.t['states']['2720']['taken_pct'] = v
            self.assertTrue(self.bad('taken_pct'), v)

    def test_cost_floor_and_end_down(self):  # T908
        self.assertEqual(self.bad('T908'), [])
        for v in (0, 0.5, True):
            self.t['states']['1306']['hp_cost_floor'] = v
            self.assertTrue(self.bad('hp_cost_floor'), v)
        for v in (False, 1):
            self.t['states']['2774']['end_down'] = v
            self.assertTrue(self.bad('end_down'), v)

    def test_taken_pct_not_twice(self):
        self.t['tune']['T899']['states']['2720'] = {'traits': [{'code': 23, 'dataId': 6, 'value': 1.5}]}
        self.t = chk.apply_skill_tune(self.t)
        self.assertTrue(self.bad('写了两份'))


class T913BlindfoldRules(unittest.TestCase):
    """T913：代码补的本命法宝（五条悟眼罩）要有法宝标记和每级属性。"""
    def test_ok(self):
        self.assertEqual(chk.jinran_fabao_gaps(chk.jinran_code_armor(8001)['meta']), [])

    def test_gaps(self):
        meta = chk.jinran_code_armor(8001)['meta']
        self.assertEqual(chk.jinran_fabao_gaps({k: v for k, v in meta.items() if k != 'Magic Weapon'}), ['Magic Weapon'])
        self.assertEqual(chk.jinran_fabao_gaps({k: v for k, v in meta.items() if 'per Level' not in k}), ['每级属性'])

    def test_note_unreadable(self):
        keep = chk.JINRAN_CODE_ARMORS[8001]
        self.addCleanup(chk.JINRAN_CODE_ARMORS.__setitem__, 8001, keep)
        for bad in ((keep[0], 'NO_SUCH_NOTE', 180), (keep[0].with_name('没有这个文件.gd'), keep[1], 180)):
            chk.JINRAN_CODE_ARMORS[8001] = bad
            self.assertIsNone(chk.jinran_code_armor(8001))


class T922Unlock(unittest.TestCase):
    """T922：超强者名单按六维表核；rewards.unlocks 两人的解锁规则。"""

    def setUp(self):
        self.rw, self.six, self.rew = (chk._load_opt(n) for n in ('skill_rework.json', 'six_dim.json', 'rewards.json'))

    def test_real_ok(self):
        self.assertEqual(chk.super_roster_rules(self.rw, self.six), [])
        self.assertEqual(chk.rewards_rules(self.rew), [])
        self.assertTrue({181, 182} <= set(self.rw['tiers']['超强者']))
        self.assertNotIn(183, self.rw['tiers']['超强者'])

    def test_roster_bad(self):
        names = self.rw['tiers']['超强者']
        for change, word in ((lambda: names.remove(181), '缺 [181]'), (lambda: names.append(183), '多出 [183]'),
                             (lambda: names.append(1), '多出 [1]'), (lambda: names.append(180), '重复')):
            keep = list(names)
            change()
            self.assertTrue(any(word in b for b in chk.super_roster_rules(self.rw, self.six)), word)
            names[:] = keep
        self.assertTrue(chk.super_roster_rules(self.rw, {}))

    def test_base_line_placeholder_rows(self):
        base = chk._load_opt('base_line.json')
        self.assertFalse([b for b in chk.base_line_rules(base, self.rw) if '填三格' in b])
        base['placeholders']['181']['role'] = '待定'
        del base['placeholders']['182']
        self.assertEqual(len([b for b in chk.base_line_rules(base, self.rw) if '填三格' in b]), 2)

    def test_unlock_bad(self):
        for change in (lambda u: u.pop('miemiezi'), lambda u: u.update(knight_war={'difficulties': ['lianyu', 'zhengdao']}),
                       lambda u: u['fukong'].update(max_rounds=0), lambda u: u['fukong'].update(max_rounds=2.5), lambda u: u['fukong'].pop('max_rounds'),
                       lambda u: u['fukong'].update(difficulties=['jiusi']), lambda u: u['fukong'].update(rounds=3),
                       lambda u: u['miemiezi'].pop('needs'), lambda u: u['miemiezi'].pop('with'), lambda u: u['miemiezi'].update(needs='miemiezi')):
            t = chk._load_opt('rewards.json')
            change(t['unlocks'])
            self.assertTrue(chk.rewards_rules(t))


if __name__ == '__main__':
    unittest.main()
