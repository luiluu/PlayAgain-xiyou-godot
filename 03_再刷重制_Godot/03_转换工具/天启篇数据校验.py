#!/usr/bin/env python3
"""天启篇数据表校验（只用标准库，云端没有 Godot 和转换产物也能跑）。

  python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py [--params <设计仓库>/重制设定/数值测算/参数.json]

每张表一个检查函数，登记在 CHECKS 里；表文件不在就跳过那一张（打印「跳过」）。
- balance_table.json（档位与五档难度）：
  A 组：和设计仓库的测算 参数.json 逐项对照。不给 --params 时跳过（游戏仓库公开，检查.sh 里没有设计仓库）。
  B 组：规则自检，和 tests/xiyou_tianqi_balance 同一套（难度键与 core/tianqi.gd 的 DIFFICULTIES 用正则对照）。
- horsemen.json（天启四骑士）：
  A 组：和 参数.json「骑士」一节逐项对照（生命、攻防、行动、系数、计量、终焉、骑士血量倍率）；不给 --params 时跳过。
  B 组：规则自检（五档骑士血量倍率齐全；站位 layout 四线齐全、位子数同各线小怪上限、坐标整数）。
- war_line.json、famine_line.json、plague_line.json、death_line.json（各线关卡流程与异化，XTianqiLine）：只有 B 组，预设和台词齐全、开场步骤用到的台词／地图／坐标／预设都在表里；战争线 alien.kinds.pyro.finale_bomb_pct（T407）是 1～100 整数。
- summit.json（31～36 层重做）：只有 B 组，34～36 层齐全、台词齐全。
- seg_alien.json（按段异化，四线共用）：只有 B 组，1～36 层段表连续不重叠、级名和难度键齐全、几率在 0～100。
- qiyin_gear.json、qiyin_drop.json、qiyin_dragon.json、qiyin_altar.json（七印祭坛）：只有 B 组，印键只有七个、部位键只有六个、几率在 0～1、权重非负且不全为 0；qiyin_gear 另查类型号在 core/tianqi_gear.gd 的 ORDER 里、七套各 6 件、毕业武器 13 把、神器 5 件；跨表查另三张引用的套装、武器、神器、印、部位都在 qiyin_gear 里。只查表里现有的字段，不认识的键不报错。
- skill_rework.json（全角色技能重构）：forced_copy_pending（T255 登记：技能号→原因）、forced_copy_unreachable（T261：副本分支天启篇走不到，技能号→原因）；卡里技能的效果 44 调公共事件强制放副本、副本没进卡的，要 effects_remove 或副本进卡或登记；只有 B 组，超强者 17（含五条悟）／强者 54 不重叠、技能行系数大于 0、覆盖层全开后系数和属性权重不得有小数（整数或整数百分比，T191）、治疗比例与追加几率在 0～1；技能行 tags（T519）只能填持续伤害／减益、不重复、只给主动招打；状态行 battle_end 是布尔（T263）；状态行 effects_remove 是布尔或阶段名列表（T528）；状态行 state_note_append 是布尔（T566）、state_kind 只能是 异常／增益／常驻（T566）、effect_nums 是数字对列表、effect_floor_hp_gain 是布尔（T570）、cast_grant 是布尔（T570 R1）；技能行 self_states_on_hit 只能是 true 且要带 self_states（T264）；技能行 cast_pick、seg_elements_of、伤害条件 stat_floor 的格式（T268）；角色自带入池上限（T528）：单条技能／状态与全库角色可同时生效合计的技能伤／元素伤每系／终伤 ≤+30%、爆伤 ≤+50%（共用进阶超越极限 1240/1241/1242/1244 单算）。
- abyss_weapons.json（启封深渊新武器，T931）：只有 B 组，键和特效参数齐全且是正整数、卡面写的数和参数对得上、号在原表之外、模板同类型、不和原表重名（三把沿用旧名的除外）；货架那张图里正好一只怪掉它（在 abyss_gear 的检查里）。
- abyss_six.json（深渊六式获取途径，T949）：只有 B 组，六招层号递增、书教的就是那一招、敌群和那张图里的未知存在一致、概率和价钱在范围内。
- reforge.json、alien_gear.json、abyss_shelves.json、qiyin_equip.json、qiyin_show.json、qiyin_dragon_run.json（重铸、异化装备、深渊商人货架、七印装备底子、七印演出、七首之龙流程）：只有 B 组，只查代码读的字段，类型和范围（几率 0～1、百分比 0～100、花费非负、随阶／随级不降、颜色 #RRGGBB、能力值 8 项）；跨表查货架的层和阶在 affix_table、品质在 tianqi_affix_roll.gd 的 QUALITY_KEYS、异化词条在 rewards.json 的 finale.lines、七印装备的部位和武器类型与 qiyin_gear 对得上、演出的印齐七个；参照表不在就跳过那一项。
- brand.json（烙印，T073-a）：只有 B 组，节点递增且末项 100、配满加成不超过 0.5、不刻印封顶是节点之一且正好是 uncarved_max_realm 那境、换伤支四条且伤害＝承伤、常驻六条发作六种齐且 over 照节点、熟的花样名单是六种的子集且不含抽自己／六亲不认／换人、灼痕各级递增、首通加起来不超过 100 且每 5 层末等于节点、折法＝满了才算、带 _range 的数落在范围里。稿定的数带 4。realm 段（T514 境底＋境支）：七行境底、19 支、换伤支对 trade、别的支两项属性不带攻。
- balance_table.json 的 guardian_phase4（守层者三表，T239）：hp_base／atk_scale／resist 层号 1～34、值为正；focus 层号 5～33、{skill: 正整数, scale: 正数[, single: 1]}（T363）。lifesteal_cap {skills: 正整数列表, pct: {五档难度键齐全: 正整数}}（T392）。dot_pct {层号 1～34: {状态号: 1～100 整数}}（T402）。hp_pct {层号 1～34: 1～100 整数}（T406）。
- guardian_params.json（守层者能力值重锚，T237／T245）：只有 B 组，ref_enemy 是正整数、stats 八项对 0～7、floors 只有 31～34 层、qiyin 行（可没有）和每层只写 stats 里的项（下划线开头的注释键除外）、取值是正整数百分比（附则 E）。
- growth.json（渡鸦、奈叶、流萤无限成长，T256）：只有 B 组，全表整数（附则 E）、层价分段从 1 层起连续且份数不降、翻倍倍数 ≥2、拐点在分段里、Q6 判定四项范围、三人行齐全且角色号对、一份是正整数、平加只认能力编号 0～7 且渡鸦只加魔攻、奈叶只加生命魔法、流萤不走平加。
- suit_template.json（原版套装模板，T515／T529）：只有 B 组，件数档、默认一排数（不出 4）、默认各档四阶取数是一排往前挪、values_by_kind（仅攻·本系稿定排放行 4，同 brand.json 先例；其余不出 4；逐阶逐档严格递增）、类型与 standalone／affix／drop 约束、掉率单件封顶 ≤10、样板套装号在 EquipSuits 且有多件档（转换产物不在就跳过这一项）。
- jinran.json（法宝浸染，T597）：只有 B 组，全表整数、三步成功率／每败加成在 1～100、每步花费不降、品阶倍率异痕 100 且逐阶递增、词条四档幅度不降、第 1 格行为类和每轮候选数装得下（稿 3.6 每轮保证）；本命表 benming（T598）：字段只认 base／pick／up／forms／side，base 与 pick 二选一，一个底本只归一个人，有转换产物时本命底本（base／pick／up／forms）要是这个人的专属法宝、有法宝标记和每级属性（T913；五条悟眼罩是代码补的，读 core/gojo.gd 的 FABAO_NOTE）。
- six_dim.json（天启篇六维，T275）：只有 B 组，八档刻度、全整数（附则 E）、韧性抗控表 −10～+10 随档不降、R1～R3（SSS 唯一极化、SS 其余五维至少 2 项 ≤C、S 稀有度）逐份过，R4 分档总分只报告不拦（T280）、普通怪模板 8～10 个、样板角色号在 base_line.json、骑士键同 horsemen.json。\n有不一致就逐条打印「项、游戏数据、参数.json」，退出码 1；全过退出码 0。
"""
import argparse
import ast
import importlib.util
import json
import re
import sys
from pathlib import Path
from 天启篇通用书生成 import (
    GROUP as GENERAL_BOOKS_B2, MASTERY, RANKED_SERIES, START_STATE, TAG,
    passive_damage_factor, plan as general_books_b2_plan,
)

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parent / '01_Godot工程'
DATA_DIR = PROJECT / 'modes' / 'xiyou' / 'tianqi_data'
TIANQI_GD = PROJECT / 'modes' / 'xiyou' / 'core' / 'tianqi.gd'

EPS = 1e-9
WEAK, STRONG, SUPER = '弱者', '强者', '超强者'  # 同 core/tier.gd 的 XTier 常量
FIELD_SIZE = 4  # 同一场上场人数，同 XTianqiBalance.FIELD_SIZE
# 难度一行里 scaling 的键 → 参数.json「难度」的键
SCALING_KEYS = {'enemy_hp': '敌人血量', 'enemy_atk': '敌人攻击', 'party_damage': '我方伤害', 'quality_offset': '品质偏移'}
ROSTER_KEYS = {'pool': '候选池', 'super_cap': '超强者上限', 'min_weak': '至少弱者', 'helper_super': '助力位放超强者'}
TIER_KEYS = {'damage_dealt': '出伤', 'damage_taken': '承伤', 'secret_cap': '秘籍上限'}


def num_text(x) -> str:
    """和 XTianqiBalance._num_text 一样：整数不带小数点，其余去掉尾零。"""
    x = float(x)
    if x == int(x):
        return str(int(x))
    return ('%.6f' % x).rstrip('0').rstrip('.')


def same(a, b) -> bool:
    if isinstance(a, (int, float)) and isinstance(b, (int, float)) and not isinstance(a, bool):
        return abs(float(a) - float(b)) < EPS
    return a == b


def tianqi_difficulties(path: Path = TIANQI_GD) -> list:
    """从 core/tianqi.gd 的 DIFFICULTIES 取 key、name、super_cap、min_weak（只读）。"""
    text = path.read_text(encoding='utf-8')
    m = re.search(r'const DIFFICULTIES := \[(.*?)\n\]', text, re.S)
    if not m:
        raise ValueError('tianqi.gd 里找不到 DIFFICULTIES')
    out = []
    for line in m.group(1).splitlines():
        if '"key"' not in line:
            continue
        row = {}
        for k in ('key', 'name'):
            row[k] = re.search(r'"%s":\s*"([^"]*)"' % k, line).group(1)
        for k in ('super_cap', 'min_weak'):
            # 第三批起 tianqi.gd 不再写这两项（difficulty() 并自本表，单一来源）；没写就不对照
            m2 = re.search(r'"%s":\s*(-?\d+)' % k, line)
            row[k] = int(m2.group(1)) if m2 else None
        out.append(row)
    return out


# ---- balance_table.json ----

def tier_mult(table, tier, key):
    return 1.0 + float(table['tiers'][tier][key])


def assist(table, weak_count, key):
    n = max(0, min(weak_count, FIELD_SIZE))
    return n * float(table['weak_assist'][key])


def team(table, tiers, kind):
    """全队相对出伤（kind='damage'）或承伤（'taken'）：Σ(1＋档位) ×(1＋上场弱者数×协力)。"""
    tk, ak = ('damage_dealt', 'damage_dealt_per') if kind == 'damage' else ('damage_taken', 'damage_taken_per')
    return sum(tier_mult(table, t, tk) for t in tiers) * (1.0 + assist(table, tiers.count(WEAK), ak))


def balance_rules(table: dict, tianqi: list) -> list:
    """B 组规则自检，返回失败说明列表。"""
    bad = []

    def check(name, ok, detail=''):
        if not ok:
            bad.append('%s：%s' % (name, detail))

    # 1. 齐全、与 tianqi.gd 一致
    for h in ('version', 'source', 'dev'):
        check('表头 ' + h, str(table.get(h, '')) != '')
    tiers = table.get('tiers', {})
    check('档位只有三个', sorted(tiers) == sorted([WEAK, STRONG, SUPER]), list(tiers))
    for t in (WEAK, STRONG, SUPER):
        check('档位齐全：' + t, all(k in tiers.get(t, {}) for k in TIER_KEYS), tiers.get(t))
    if bad:
        return bad
    diffs = table.get('difficulties', [])
    keys = [d.get('key') for d in diffs]
    want = [d['key'] for d in tianqi]
    check('难度键与顺序同 tianqi.gd', keys == want, '表 %s，tianqi.gd %s' % (keys, want))
    by_key = {d.get('key'): d for d in diffs}
    for x in tianqi:
        d = by_key.get(x['key'])
        if d is None:
            continue
        r = d.get('roster', {})
        check('难度名同开局：' + x['key'], d.get('name') == x['name'], '%s / %s' % (d.get('name'), x['name']))
        for k in ('super_cap', 'min_weak'):
            if x[k] is not None:
                check('%s 同开局：%s' % (k, x['key']), r.get(k) == x[k], '表 %s，tianqi.gd %s' % (r.get(k), x[k]))
        cap = x['super_cap'] if x['super_cap'] is not None else r.get('super_cap', 0)
        pool_want = [WEAK, STRONG] + ([SUPER] if cap > 0 else [])
        check('候选池同开局规则：' + x['key'], r.get('pool') == pool_want, '表 %s，应为 %s' % (r.get('pool'), pool_want))
        for k in SCALING_KEYS:
            check('难度有 %s：%s' % (k, x['key']), isinstance(d.get('scaling', {}).get(k), (int, float)))
    if bad:
        return bad
    # 2. 档位单调
    w, s, u = (tier_mult(table, t, 'damage_dealt') for t in (WEAK, STRONG, SUPER))
    check('出伤 弱 < 强 < 超强', w < s < u, (w, s, u))
    tw, ts, tu = (tier_mult(table, t, 'damage_taken') for t in (WEAK, STRONG, SUPER))
    check('承伤 弱 ≥ 强 ≥ 超强', tw >= ts >= tu, (tw, ts, tu))
    cw, cs, cu = (tiers[t]['secret_cap'] for t in (WEAK, STRONG, SUPER))
    check('秘籍上限 弱 ≥ 强 ≥ 超强', cw >= cs >= cu, (cw, cs, cu))
    # 3. 档位盖过本体 ±20%（测算报告第一节同名两项）
    check('档位盖过本体浮动（强者对弱者）', 0.8 * s >= 1.2 * w - EPS, '0.8×%.3f < 1.2×%.3f' % (s, w))
    check('档位盖过本体浮动（超强者对强者）', 0.8 * u > 1.2 * s + EPS, '0.8×%.3f ≤ 1.2×%.3f' % (u, s))
    # 4. 协力不让弱者多的队更强（强者、超强者各换一遍）
    check('协力给出伤、减承伤', assist(table, 1, 'damage_dealt_per') > 0 and assist(table, 1, 'damage_taken_per') < 0)
    aura = float(table.get('assist_slot', {}).get('team_damage_dealt', 0))
    check('助力位光环在 0～1 之间', 0 < aura < 1, aura)
    for other in (STRONG, SUPER):
        for weak in range(FIELD_SIZE, 0, -1):
            more = [WEAK] * weak + [other] * (FIELD_SIZE - weak)
            less = [WEAK] * (weak - 1) + [other] * (FIELD_SIZE - weak + 1)
            dm, dl = team(table, more, 'damage'), team(table, less, 'damage')
            check('协力：%d弱 出伤低于 %d弱（换%s）' % (weak, weak - 1, other), dm < dl - EPS, '%.4f ≥ %.4f' % (dm, dl))
            tm, tl = team(table, more, 'taken'), team(table, less, 'taken')
            check('协力：%d弱 承伤高于 %d弱（换%s）' % (weak, weak - 1, other), tm > tl + EPS, '%.4f ≤ %.4f' % (tm, tl))
    # 5. 难度单调、低难度没有超强者、D282 秘籍格随难度加成（五档非负整数且单调不降）
    want_bonus = {'xunchang': 0, 'jianxian': 0, 'jiusi': 1, 'lianyu': 2, 'zhengdao': 3}
    for d in diffs:
        dk = d.get('key')
        bv = d.get('secret_cap_bonus')
        is_ok = isinstance(bv, int) and not isinstance(bv, bool) and bv >= 0
        check('难度 secret_cap_bonus 非负整数：' + str(dk), is_ok, bv)
        if is_ok and dk in want_bonus:
            check('难度 secret_cap_bonus 符 D282：' + str(dk), bv == want_bonus[dk], '表 %s，应为 %s' % (bv, want_bonus[dk]))
    for a, b in zip(diffs, diffs[1:]):
        for k in ('enemy_hp', 'enemy_atk'):
            va, vb = a['scaling'][k], b['scaling'][k]
            check('%s 不降：%s→%s' % (k, a['key'], b['key']), vb >= va, '%s → %s' % (va, vb))
        ba, bb = a.get('secret_cap_bonus'), b.get('secret_cap_bonus')
        if isinstance(ba, int) and not isinstance(ba, bool) and isinstance(bb, int) and not isinstance(bb, bool):
            check('secret_cap_bonus 不降：%s→%s' % (a['key'], b['key']), bb >= ba, '%s → %s' % (ba, bb))
    for k in ('xunchang', 'jianxian'):
        r = by_key.get(k, {}).get('roster', {})
        check('低难度候选池没有超强者：' + k, SUPER not in r.get('pool', []) and r.get('super_cap') == 0, r)
    bad.extend(guardian_phase4_rules(table.get('guardian_phase4')))
    return bad


def guardian_phase4_rules(g) -> list:
    """守层者三表（T239，可没有）：hp_base／atk_scale／resist 键是 1～34 的层号、值是正数；
    focus（T239 第 6 轮，D248 C）每层 {skill: 正整数技能号, scale: 正数}，只在 5～33 层；T363 可另带 single: 1（那招在守层者手里改打一人）。"""
    bad = []
    if g is None:
        return bad
    if not isinstance(g, dict):
        return ['guardian_phase4 不是对象：%r' % (g,)]
    num = lambda v: isinstance(v, (int, float)) and not isinstance(v, bool) and v > 0
    for name in ('hp_base', 'atk_scale', 'resist'):
        t = g.get(name, {})
        if not isinstance(t, dict):
            bad.append('guardian_phase4.%s 不是对象' % name)
            continue
        for k, v in t.items():
            if not (str(k).isdigit() and 1 <= int(k) <= 34) or not num(v):
                bad.append('guardian_phase4.%s[%s]＝%r：层号要 1～34、值要正数' % (name, k, v))
    f = g.get('focus', {})
    if not isinstance(f, dict):
        bad.append('guardian_phase4.focus 不是对象')
        f = {}
    for k, v in f.items():
        ok = str(k).isdigit() and 5 <= int(k) <= 33 and isinstance(v, dict) and set(v) in ({'skill', 'scale'}, {'skill', 'scale', 'single'}) \
            and isinstance(v.get('skill'), int) and not isinstance(v.get('skill'), bool) and v['skill'] > 0 and num(v.get('scale')) \
            and v.get('single', 1) == 1 and not isinstance(v.get('single'), bool)
        if not ok:
            bad.append('guardian_phase4.focus[%s]＝%r：层号要 5～33，值要 {skill: 正整数, scale: 正数[, single: 1]}' % (k, v))
    lc = g.get('lifesteal_cap')
    if lc is not None:   # T392：{skills: [正整数技能号…], pct: {难度键: 正整数}}，五档难度键要齐（T392 核 P3-3）
        isint = lambda v: isinstance(v, int) and not isinstance(v, bool)
        sk, pc = (lc.get('skills'), lc.get('pct')) if isinstance(lc, dict) else (None, None)
        if not isinstance(sk, list) or not sk or not all(isint(x) and x > 0 for x in sk):
            bad.append('guardian_phase4.lifesteal_cap.skills＝%r：要非空的正整数技能号列表' % (sk,))
        if not isinstance(pc, dict) or set(pc) != set(DIFF_NAMES) or not all(isint(v) and v > 0 for v in pc.values()):
            bad.append('guardian_phase4.lifesteal_cap.pct＝%r：五档难度键要齐（%s，不多不少）、值要正整数（百分比）' % (pc, '／'.join(DIFF_NAMES)))
        for k in (lc if isinstance(lc, dict) else {}):
            if k not in ('skills', 'pct') and not str(k).startswith('_'):
                bad.append('guardian_phase4.lifesteal_cap 有不认识的键：%s' % k)
    dp = g.get('dot_pct')
    if dp is not None:   # T402：{层号: {状态号: 正整数%}}，层号 1～34、状态号正整数、值 1～100 整数（附则 E）
        isint = lambda v: isinstance(v, int) and not isinstance(v, bool)
        if not isinstance(dp, dict):
            bad.append('guardian_phase4.dot_pct＝%r：要 {层号: {状态号: 整数%%}}' % (dp,))
        else:
            for f, row in dp.items():
                if str(f).startswith('_'):
                    continue
                if not (str(f).isdigit() and 1 <= int(f) <= 34) or not isinstance(row, dict) or not row:
                    bad.append('guardian_phase4.dot_pct[%s]＝%r：层号要 1～34，值要非空的 {状态号: 整数%%}' % (f, row))
                    continue
                for sid, v in row.items():
                    if not (str(sid).isdigit() and int(sid) > 0) or not isint(v) or not 1 <= v <= 100:
                        bad.append('guardian_phase4.dot_pct[%s][%s]＝%r：状态号要正整数、值要 1～100 的整数（百分比）' % (f, sid, v))
    hpp = g.get('hp_pct')
    if hpp is not None:   # T406：{层号: 整数%}，层号 1～34、值 1～100 整数（附则 E）
        isint = lambda v: isinstance(v, int) and not isinstance(v, bool)
        if not isinstance(hpp, dict):
            bad.append('guardian_phase4.hp_pct＝%r：要 {层号: 整数%%}' % (hpp,))
        else:
            for f, v in hpp.items():
                if str(f).startswith('_'):
                    continue
                if not (str(f).isdigit() and 1 <= int(f) <= 34) or not isint(v) or not 1 <= v <= 100:
                    bad.append('guardian_phase4.hp_pct[%s]＝%r：层号要 1～34、值要 1～100 的整数（百分比）' % (f, v))
    for k in g:
        if k not in ('hp_base', 'atk_scale', 'resist', 'focus', 'lifesteal_cap', 'dot_pct', 'hp_pct') and not str(k).startswith('_'):
            bad.append('guardian_phase4 有不认识的键：%s' % k)
    return bad


def balance_vs_params(table: dict, params: dict) -> list:
    """A 组：逐项对照 参数.json，返回 (项, 游戏数据, 参数.json) 列表。"""
    diff = []

    def cmp(item, game, ref):
        if not same(game, ref):
            diff.append((item, game, ref))

    for t in (WEAK, STRONG, SUPER):
        for k, pk in TIER_KEYS.items():
            cmp('档位/%s/%s' % (t, pk), table['tiers'].get(t, {}).get(k), params['档位'].get(t, {}).get(pk))
    wa, pa = table['weak_assist'], params['弱者协力']
    cmp('弱者协力/每人出伤', wa.get('damage_dealt_per'), pa.get('每人出伤'))
    cmp('弱者协力/每人承伤', wa.get('damage_taken_per'), pa.get('每人承伤'))
    cmp('助力位/光环全队出伤', table['assist_slot'].get('team_damage_dealt'), params['助力位'].get('光环全队出伤'))
    pd = params['难度']
    names = [d.get('name') for d in table['difficulties']]
    cmp('难度/顺序', names, pd.get('顺序'))
    for d in table['difficulties']:
        ref = pd.get(d.get('name'), {})
        for k, pk in SCALING_KEYS.items():
            cmp('难度/%s/%s' % (d.get('name'), pk), d.get('scaling', {}).get(k), ref.get(pk))
        for k, pk in ROSTER_KEYS.items():
            cmp('难度/%s/%s' % (d.get('name'), pk), d.get('roster', {}).get(k), ref.get(pk))
    return diff


def check_balance_table(params_path) -> bool:
    path = DATA_DIR / 'balance_table.json'
    if not path.is_file():
        print('跳过：没有 %s' % path.name)
        return True
    table = json.loads(path.read_text(encoding='utf-8'))
    ok = True
    bad = balance_rules(table, tianqi_difficulties())
    if bad:
        ok = False
        print('balance_table.json 规则自检 %d 项不过：' % len(bad))
        for b in bad:
            print('  ' + b)
    else:
        print('balance_table.json 规则自检：通过')
    if params_path is None:
        print('balance_table.json 对照参数：跳过：没有参数.json')
        return ok
    params = json.loads(Path(params_path).read_text(encoding='utf-8'))
    diff = balance_vs_params(table, params)
    if diff:
        ok = False
        print('balance_table.json 和 参数.json 有 %d 项不一致（项、游戏数据、参数.json）：' % len(diff))
        for item, game, ref in diff:
            print('  %s：%s ≠ %s' % (item, json.dumps(game, ensure_ascii=False), json.dumps(ref, ensure_ascii=False)))
    else:
        print('balance_table.json 对照参数：通过（%s）' % params_path)
    return ok


# ---- horsemen.json（天启四骑士） ----

LINE_NAMES = {'death': '死亡', 'war': '战争', 'famine': '饥荒', 'plague': '瘟疫'}
DIFF_NAMES = {'xunchang': '寻常', 'jianxian': '艰险', 'jiusi': '九死', 'lianyu': '炼狱', 'zhengdao': '证道'}
# (骑士, 游戏表里的路径, 参数.json 里的键)
HORSEMEN_FIELDS = [
    ('death', 'hp', '生命'), ('death', 'atk', '攻击'), ('death', 'def', '防御'), ('death', 'mdf', '魔防'),
    ('death', 'actions', '每回合行动'), ('death', 'gems/red', '红宝石'), ('death', 'gems/blue', '蓝宝石'), ('death', 'gems/holy', '圣水'),
    ('death', 'follow_coef', '普攻系数'), ('death', 'holy_sword/every', '神圣剑间隔'), ('death', 'captain', '骑士队长'),
    ('death', 'finale/full', '终末满层'), ('death', 'finale/coef', '终末大招系数'),
    ('war', 'hp', '生命'), ('war', 'mat', '魔攻'), ('war', 'def', '防御'), ('war', 'actions', '每回合行动'), ('war', 'max_extra', '再动上限'),
    ('war', 'reinforce/every', '援军间隔'), ('war', 'reinforce/per_wave', '援军每波'), ('war', 'reinforce/max_adds', '援军上限'),
    ('war', 'sparks/rally', '号令'), ('war', 'crit', '暴击率'), ('war', 'crit_mult', '爆伤倍率'),
    ('war', 'crackle/coef', '三响每段'), ('war', 'crackle/bonus_hits', '连珠三响加段'), ('war', 'wave/coef', '焰浪每段'),
    ('war', 'wave/bonus_hits', '连珠焰浪加段'), ('war', 'wave/spark_chance', '焰浪三倍几率'), ('war', 'wave/burn', '灼烧'),
    ('war', 'wave/kindle_hits', '添柴加段'), ('war', 'kindle/cooldown', '添柴冷却'), ('war', 'bomb/coef', '雷火弹每段'),
    ('war', 'bomb/fire_hits', '雷火弹火段'), ('war', 'bomb/cooldown', '雷火弹冷却'), ('war', 'bomb/shrapnel_hits', '碎甲加段'),
    ('war', 'bomb/resist_down', '碎甲'), ('war', 'bomb/turns', '碎甲回合'), ('war', 'bomb/special', '莉co特调'),
    ('war', 'bomb/fire_up', '雷火弹火伤'), ('war', 'bomb/fire_cap', '雷火弹火伤上限'), ('war', 'fireworks/coef', '漫天烟火每段'),
    ('war', 'fireworks/hits', '漫天烟火段数'), ('war', 'fireworks/bonus_hits', '满天星火加段'), ('war', 'fireworks/fuse', '引信已燃'),
    ('war', 'fireworks/cooldown', '漫天烟火冷却'), ('war', 'sparks/barrage_per', '炮火连天每动'),
    ('famine', 'hp', '生命'), ('famine', 'mat', '魔攻'), ('famine', 'def', '防御'), ('famine', 'actions', '每回合行动'),
    ('famine', 'start_adds', '开场小怪'), ('famine', 'devour', '结党吞噬'), ('famine', 'devour_up', '结党增伤'),
    ('famine', 'seniority/per', '资历每层倍率'), ('famine', 'seniority/lines', '资历线'), ('famine', 'sea/coef', '题海系数'),
    ('famine', 'landing/coef', '上岸系数'), ('famine', 'bankrupt/every', '破产一剑间隔'), ('famine', 'bankrupt/coef', '破产一剑系数'),
    ('famine', 'sword_rain/every', '百亿仙剑间隔'), ('famine', 'sword_rain/hits', '百亿仙剑段数'), ('famine', 'sword_rain/coef', '百亿仙剑每段'),
    ('famine', 'sword_rain/all_up', '百亿仙剑全属性'),
    ('plague', 'hp', '生命'), ('plague', 'atk', '攻击'), ('plague', 'def', '防御'), ('plague', 'actions', '每回合行动'),
    ('plague', 'self_atk_down', '自我修养降攻'), ('plague', 'self_reduce', '自我修养减伤'), ('plague', 'taunt_reduce', '不服削伤'),
    ('plague', 'bash/coef', '盾击系数'), ('plague', 'plague/down_start', '疫病开局降属性'), ('plague', 'plague/down_per', '疫病每回合降属性'),
    ('plague', 'plague/down_cap', '疫病降属性上限'), ('plague', 'plague/dot', '疫病每回合掉血'), ('plague', 'plague/confuse', '疫病混乱几率'),
    ('plague', 'frail/per', '病弱每个减益'), ('plague', 'frail/cap', '病弱上限'), ('plague', 'defiance/per_add', '不服每回合'),
    ('plague', 'defiance/full', '不服满层'), ('plague', 'shield/break', '破盾累计'),
]


def _path(d, path):
    for k in path.split('/'):
        if not isinstance(d, dict):
            return None
        d = d.get(k)
    return d


def horsemen_vs_params(table: dict, params: dict) -> list:
    diff = []
    pk = params.get('骑士', {})

    def cmp(item, game, ref):
        if not same(game, ref):
            diff.append((item, game, ref))

    for line, path, key in HORSEMEN_FIELDS:
        cmp('%s/%s' % (LINE_NAMES[line], key), _path(table['knights'].get(line, {}), path), pk.get(LINE_NAMES[line], {}).get(key))
    for k, name in DIFF_NAMES.items():
        cmp('骑士血量倍率/' + name, table.get('hp_rate', {}).get(k), pk.get('血量难度倍率', {}).get(name))
    cmp('阶段门槛', table.get('phase_hp'), pk.get('阶段门槛'))
    cmp('死亡/死期间隔', [_path(table['knights']['death'], 'doom/interval'), _path(table['knights']['death'], 'doom/phase_interval')],
        pk.get('死亡', {}).get('死期间隔'))
    cmp('瘟疫/三阶段破盾倍数', round(_path(table['knights']['plague'], 'shield/break3') / _path(table['knights']['plague'], 'shield/break'), 1),
        pk.get('瘟疫', {}).get('三阶段破盾倍数'))
    for k, name in DIFF_NAMES.items():
        ref = pk.get('瘟疫', {}).get('各档生命', {}).get(name)
        if ref is not None:
            cmp('瘟疫/各档生命/' + name, table['knights']['plague'].get('hp_override', {}).get(k), ref)
    return diff


HORSEMEN_ELEM_PATHS = (
    'adds/element',
    'knights/death/follow_element', 'knights/death/holy_sword/element', 'knights/death/finale/element',
    'knights/war/crackle/element', 'knights/war/wave/element', 'knights/war/bomb/fire_element',
    'knights/war/bomb/thunder_element', 'knights/war/fireworks/element',
    'knights/famine/sea/element', 'knights/famine/landing/element',
    'knights/famine/bankrupt/element', 'knights/famine/sword_rain/element',
    'knights/plague/bash/element', 'knights/plague/shadow_cry/element',
    'knights/plague/minions/A/element', 'knights/plague/minions/B/element',
)
HORSEMEN_ACTIVE_ELEMENTS = frozenset((2, 3, 4, 5, 6, 7, 8, 9, 11, 12, 13, 14, 15))


def horsemen_rules(table: dict) -> list:
    bad = []
    if set(table.get('hp_rate', {})) != set(DIFF_NAMES):
        bad.append('骑士血量倍率不是五档齐全：%s' % sorted(table.get('hp_rate', {})))
    if set(table.get('knights', {})) != set(LINE_NAMES):
        bad.append('四骑士不齐：%s' % sorted(table.get('knights', {})))
    for p in HORSEMEN_ELEM_PATHS:
        v = _path(table, p)
        if isinstance(v, bool) or not isinstance(v, int) or v not in HORSEMEN_ACTIVE_ELEMENTS:
            bad.append('horsemen 元素字段 %s 必须是 13 种活跃元素整数（2..9/11..15）：%r' % (p, v))
    calib = table.get('elem_calib_pct')
    if not isinstance(calib, dict):
        bad.append('horsemen 缺少 elem_calib_pct 整数百分比重标表')
    else:
        for mode in ('shadow', 'body'):
            row = calib.get(mode)
            if not isinstance(row, dict) or set(row) != set(LINE_NAMES):
                bad.append('elem_calib_pct.%s 必须四线齐全：%r' % (mode, row))
                continue
            for ln in LINE_NAMES:
                v = row.get(ln)
                if isinstance(v, bool) or not isinstance(v, int) or not (1 <= v <= 500):
                    bad.append('elem_calib_pct.%s.%s 必须是 1..500 整数（附则 E）：%r' % (mode, ln, v))
    # 站位（T997）：四线齐全，骑士一点、小怪位子数跟各线上限一致，坐标是画面里的整数
    layout, knights = table.get('layout', {}), table.get('knights', {})
    slots = {'death': 0, 'war': _path(knights, 'war/reinforce/max_adds'),
             'famine': _path(knights, 'famine/start_adds'), 'plague': _path(knights, 'plague/adds/max')}

    def whole(v, lo, hi):
        return isinstance(v, int) and not isinstance(v, bool) and lo <= v <= hi
    if not whole(layout.get('add_cap'), 1, 720):
        bad.append('layout.add_cap 必须是 1..720 整数：%r' % layout.get('add_cap'))
    for ln, n in slots.items():
        row = layout.get(ln, {})
        adds = row.get('adds')
        if not isinstance(adds, list) or len(adds) != n:
            bad.append('layout.%s.adds 要正好 %s 个位子：%r' % (ln, n, adds))
            continue
        for p in [row.get('knight'), row.get('solo', row.get('knight'))] + adds:
            if not (isinstance(p, list) and len(p) == 2 and whole(p[0], 0, 1280) and whole(p[1], 0, 720)):
                bad.append('layout.%s 的坐标要是画面里的整数 [x, y]：%r' % (ln, p))
    for k in ('finale_step', 'finale_cap'):
        if not whole(_path(layout, 'death/' + k), 0, 100):
            bad.append('layout.death.%s 必须是 0..100 整数' % k)
    return bad


def check_horsemen(params_path) -> bool:
    path = DATA_DIR / 'horsemen.json'
    if not path.is_file():
        print('跳过：没有 %s' % path.name)
        return True
    table = json.loads(path.read_text(encoding='utf-8'))
    ok = True
    bad = horsemen_rules(table)
    if bad:
        ok = False
        print('horsemen.json 规则自检 %d 项不过：' % len(bad))
        for b in bad:
            print('  ' + b)
    else:
        print('horsemen.json 规则自检：通过')
    if params_path is None:
        print('horsemen.json 对照参数：跳过：没有参数.json')
        return ok
    diff = horsemen_vs_params(table, json.loads(Path(params_path).read_text(encoding='utf-8')))
    if diff:
        ok = False
        print('horsemen.json 和 参数.json 有 %d 项不一致（项、游戏数据、参数.json）：' % len(diff))
        for item, game, ref in diff:
            print('  %s：%s ≠ %s' % (item, json.dumps(game, ensure_ascii=False), json.dumps(ref, ensure_ascii=False)))
    else:
        print('horsemen.json 对照参数：通过（%s）' % params_path)
    return ok


# ---- war_line.json（战争线） ----

WAR_PRESETS = ['omen', 'spread', 'apostle10', 'apostle20', 'apostle30']
WAR_SCENES = ['choose', 'omen_before', 'omen_arrive', 'omen_win', 'spread_before', 'spread_win', 'lose_retry', 'rift_before',
              'rift_survived', 'rift_lost', 'rift_after', 'rift_home', 'apostle10', 'apostle20', 'apostle30', 'echo15', 'rumor25',
              'shadow_before', 'final_before', 'final_win', 'final_lost']


def war_line_rules(table: dict) -> list:
    bad = []
    miss = [k for k in WAR_PRESETS if k not in table.get('presets', {})]
    if miss:
        bad.append('缺异化预设：%s' % miss)
    miss = [k for k in WAR_SCENES if not table.get('scenes', {}).get(k)]
    if miss:
        bad.append('缺台词：%s' % miss)
    pyro = table.get('alien', {}).get('kinds', {}).get('pyro', {})
    if 'finale_bomb_pct' in pyro:   # T407：终焉烟火师轰炸按生命上限百分比，1～100 整数（附则 E）
        v = pyro['finale_bomb_pct']
        if not (isinstance(v, int) and not isinstance(v, bool) and 1 <= v <= 100):
            bad.append('alien.kinds.pyro.finale_bomb_pct＝%r：要 1～100 的整数（百分比）' % (v,))
    return bad


def line_rules(table: dict) -> list:
    """四线共用（XTianqiLine）：开场每节的步骤只用 say／go／fight，用到的台词、地图、坐标、预设都在表里。"""
    bad = war_line_rules(table)
    scenes = table.get('scenes', {})
    for i, steps in enumerate(table.get('opening', [])):
        for st in steps:
            if st[0] == 'say' and not scenes.get(st[1]):
                bad.append('开场第 %d 节缺台词：%s' % (i + 1, st[1]))
            elif st[0] == 'go' and (st[1] not in table.get('maps', {}) or st[2] not in table.get('pos', {})):
                bad.append('开场第 %d 节缺地图或坐标：%s' % (i + 1, st[1:]))
            elif st[0] == 'fight' and st[1] not in table.get('presets', {}):
                bad.append('开场第 %d 节缺预设：%s' % (i + 1, st[1]))
            elif st[0] not in ('say', 'go', 'fight'):
                bad.append('开场第 %d 节不认识的步骤：%s' % (i + 1, st[0]))
    for beat, m in table.get('beats', {}).items():
        if m not in table.get('maps', {}) or not scenes.get(beat):
            bad.append('楼层节点缺地图或台词：%s' % beat)
    for k in ('hall', 'tianwai'):
        if k not in table.get('maps', {}) or k not in table.get('pos', {}):
            bad.append('缺地图或坐标：%s' % k)
    return bad


def check_line(name: str) -> bool:
    path = DATA_DIR / ('%s_line.json' % name)
    if not path.is_file():
        print('跳过：没有 %s' % path.name)
        return True
    bad = line_rules(json.loads(path.read_text(encoding='utf-8')))
    for b in bad:
        print('  ' + b)
    print('%s 规则自检：' % path.name + ('通过' if not bad else '%d 项不过' % len(bad)))
    return not bad


def check_war_line(_args) -> bool:
    return check_line('war')


# ---- summit.json（31～36 层重做） ----

SUMMIT_SCENES = ['door', 'door_top', 'arrive34', 'arrive35', 'arrive36', 'ask', 'hongjun_before', 'hongjun_win', 'hongjun_lost',
                 'shadow_win', 'lost', 'not_ready', 'honghuang_ask', 'honghuang_done', 'honghuang_skip', 'rechallenge_head']


def summit_rules(table: dict) -> list:
    bad = []
    top, low = int(table.get('top', 0)), int(table.get('from', 0))
    miss = [n for n in range(low, top + 1) if str(n) not in table.get('floors', {})]
    if not low or top < low or miss:
        bad.append('层不齐：from=%s top=%s 缺 %s' % (low, top, miss))
    for n, f in table.get('floors', {}).items():
        if f.get('boss') not in ('hongjun', 'shadow', 'final') or len(f.get('pos', [])) != 3 or len(f.get('tone', [])) != 4:
            bad.append('%s 层数据不全：%s' % (n, f))
    knight = table.get('floors', {}).get(str(top), {}).get('knight')  # T1015：36 层路上的本线骑士 [x, y, 朝向]
    if not (isinstance(knight, list) and len(knight) == 3 and all(type(v) is int and v >= 0 for v in knight)
            and knight[2] in (2, 4, 6, 8)):
        bad.append('%s 层 knight 要是 [x, y, 朝向 2/4/6/8] 三个整数：%r' % (top, knight))
    if len(table.get('hongjun', {}).get('rate', [])) != 8:
        bad.append('鸿钧 rate 要 8 项')
    miss = [k for k in SUMMIT_SCENES if not table.get('scenes', {}).get(k)]
    if miss:
        bad.append('缺台词：%s' % miss)
    return bad


def check_summit(_args) -> bool:
    path = DATA_DIR / 'summit.json'
    if not path.is_file():
        print('跳过：没有 %s' % path.name)
        return True
    bad = summit_rules(json.loads(path.read_text(encoding='utf-8')))
    for b in bad:
        print('  ' + b)
    print('summit.json 规则自检：' + ('通过' if not bad else '%d 项不过' % len(bad)))
    return not bad


# ---- seg_alien.json（按段异化） ----

SEG_CLASSES = ['rare', 'very_rare', 'guardian', 'abyss']
SEG_DIFFS = ['xunchang', 'jianxian', 'jiusi', 'lianyu', 'zhengdao']


def seg_alien_rules(table: dict) -> list:
    bad = []
    tiers = table.get('tiers', [])
    want = 1
    for seg in table.get('segments', []):
        if int(seg.get('from', 0)) != want:
            bad.append('段表不连续：%s 从 %s 起，应从 %d 起' % (seg.get('name'), seg.get('from'), want))
        want = int(seg.get('to', 0)) + 1
        for cls in SEG_CLASSES:
            row = seg.get(cls)
            if row is None:
                continue
            if row.get('tier') not in tiers or (row.get('up') and row.get('up') not in tiers):
                bad.append('%s %s 级名不对' % (seg.get('name'), cls))
            for k in ('rate', 'up_rate'):
                if not 0 <= float(row.get(k, 0)) <= 100:
                    bad.append('%s %s %s 不在 0～100' % (seg.get('name'), cls, k))
    if want - 1 != int(table.get('floor_max', 0)):
        bad.append('段表到 %d 层，floor_max 是 %s' % (want - 1, table.get('floor_max')))
    miss = [d for d in SEG_DIFFS if d not in table.get('difficulty', {})]
    if miss:
        bad.append('缺难度：%s' % miss)
    return bad


def check_seg_alien(_args) -> bool:
    path = DATA_DIR / 'seg_alien.json'
    if not path.is_file():
        print('跳过：没有 %s' % path.name)
        return True
    bad = seg_alien_rules(json.loads(path.read_text(encoding='utf-8')))
    for b in bad:
        print('  ' + b)
    print('seg_alien.json 规则自检：' + ('通过' if not bad else '%d 项不过' % len(bad)))
    return not bad


# ---- gear_table.json（装备栏第二批：坐骑、神器上限、掉落重抽；占位数，draft）----

MOUNT_GRADES = ['普通', '优秀', '精良', '史诗', '传说', '不朽', '神话']  # 同 core/quality.gd 的七档顺序
GEAR_CAP_KEYS = ('heartsteel_stage', 'hubris_stage', 'crown_bonus_pct')
GEAR_CAP_3E_KEYS = ('stage_floor_div', 'heartsteel_step_pct', 'hubris_step_pct', 'hubris_pierce_pct', 'ataraxia_pierce_pct')


def gear_rules(table: dict) -> list:
    """装备表规则自检（与 tests/xiyou_tianqi_gear2 的 table_* 同一套），返回失败说明列表。"""
    bad = []

    def check(name, ok, detail=''):
        if not ok:
            bad.append('%s：%s' % (name, detail))

    for h in ('version', 'source'):
        check('表头 ' + h, str(table.get(h, '')) != '')
    check('标 draft', table.get('draft') is True, table.get('draft'))
    m = table.get('mount', {})
    check('坐骑七档', m.get('grades') == MOUNT_GRADES, m.get('grades'))
    for k in ('agi_pct', 'preempt_pct'):
        v = m.get(k, [])
        check('坐骑 %s 七个数' % k, isinstance(v, list) and len(v) == 7, v)
        if isinstance(v, list) and len(v) == 7:
            check('坐骑 %s 随品质不降' % k, all(v[i] <= v[i + 1] for i in range(6)), v)
            check('坐骑 %s 都是正数' % k, all(isinstance(x, (int, float)) and x > 0 for x in v), v)
    cap = m.get('preempt_cap_pct')
    check('先制总上限在 0～100', isinstance(cap, (int, float)) and 0 < cap <= 100, cap)
    pre = m.get('preempt_pct', [])
    if isinstance(cap, (int, float)) and isinstance(pre, list) and pre:
        check('单件先制不超过总上限', max(pre) <= cap, [max(pre), cap])
    c = table.get('artifact_cap', {})
    for k in GEAR_CAP_KEYS:
        check('神器上限 %s 是正整数' % k, isinstance(c.get(k), int) and not isinstance(c.get(k), bool) and c.get(k) > 0, c.get(k))
    for k in GEAR_CAP_3E_KEYS:
        check('神器 3E 参数 %s 是正整数' % k, isinstance(c.get(k), int) and not isinstance(c.get(k), bool) and c.get(k) > 0, c.get(k))
    if all(isinstance(c.get(k), int) and not isinstance(c.get(k), bool) for k in ('hubris_pierce_pct', 'ataraxia_pierce_pct')):
        check('狂妄穿透低于杰作无我且不超过 100', 0 < c['hubris_pierce_pct'] < c['ataraxia_pierce_pct'] <= 100,
              [c['hubris_pierce_pct'], c['ataraxia_pierce_pct']])
    for k in ('heartsteel_step_pct', 'hubris_step_pct'):
        if isinstance(c.get(k), int) and not isinstance(c.get(k), bool):
            check('神器每阶增量 %s 在 1～100' % k, 1 <= c[k] <= 100, c[k])
    band = table.get('drop_reroll', {}).get('level_band')
    check('重抽等级段是正整数', isinstance(band, int) and band > 0, band)
    ef = table.get('element_fabaos')
    if ef is not None:
        isint = lambda v: isinstance(v, int) and not isinstance(v, bool)
        check('element_fabaos 是对象', isinstance(ef, dict), ef)
        if isinstance(ef, dict):
            bp = ef.get('bonus_pct')
            check('element_fabaos.bonus_pct 是 1～100 整数', isint(bp) and 1 <= bp <= 100, bp)
            sc = ef.get('strip_trait_codes', [])
            check('element_fabaos.strip_trait_codes 含 11/21/22/34/61',
                  isinstance(sc, list) and all(isint(x) for x in sc) and {11, 21, 22, 34, 61}.issubset(set(sc)), sc)
            stags = ef.get('strip_note_tags', [])
            check('element_fabaos.strip_note_tags 非空字符串列表且含 ShieldEffect',
                  isinstance(stags, list) and bool(stags) and all(isinstance(x, str) and x for x in stags) and 'ShieldEffect' in stags, stags)
            check('element_fabaos.no_aura_line 非空字符串',
                  isinstance(ef.get('no_aura_line'), str) and bool(ef.get('no_aura_line')), ef.get('no_aura_line'))
            items = ef.get('items', [])
            check('element_fabaos.items 共 12 把', isinstance(items, list) and len(items) == 12, len(items) if isinstance(items, list) else items)
            if isinstance(items, list):
                ids, elems, names = [], [], []
                want_elems = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 14, 15}
                for row in items:
                    if not isinstance(row, dict):
                        check('element_fabaos 行是对象', False, row)
                        continue
                    aid = row.get('id')
                    el = row.get('element')
                    rp = row.get('bonus_pct')
                    lbl = row.get('effect_label', '')
                    check('element_fabaos.%s id 是正整数' % aid, isint(aid) and aid > 0, aid)
                    check('element_fabaos.%s element 合法' % aid, isint(el) and el in want_elems, el)
                    check('element_fabaos.%s bonus_pct 与表头一致的整数' % aid, isint(rp) and rp == bp, [rp, bp])
                    check('element_fabaos.%s effect_label 非空' % aid, isinstance(lbl, str) and bool(lbl), lbl)
                    check('element_fabaos.%s description 非空' % aid, isinstance(row.get('description'), str) and bool(row.get('description')), row.get('description'))
                    check('element_fabaos.%s main_stat 为 atk/mat' % aid, row.get('main_stat') in ('atk', 'mat'), row.get('main_stat'))
                    if aid == 4543:
                        check('4543 方案 C 参数完整',
                              row.get('main_stat') == 'atk' and row.get('no_aura') is True
                              and row.get('req_level') == 70 and row.get('buy_price') == 300 and row.get('shop_stock') == 1, row)
                    else:
                        check('element_fabaos.%s 方案 A 品质 4 且单魔攻' % aid,
                              row.get('quality') == 4 and row.get('main_stat') == 'mat' and not row.get('no_aura'), row)
                    ids.append(aid)
                    elems.append(el)
                    if 'name' in row:
                        nm = row.get('name', '')
                        check('element_fabaos.%s 新名非空' % aid, isinstance(nm, str) and bool(nm), nm)
                        names.append(nm)
                    if aid == 4548:
                        check('4548 改名避免与风系冲突', isinstance(row.get('name'), str) and bool(row.get('name')) and row.get('name') != '御风灵剑', row.get('name'))
                        check('4548 标待文字审', row.get('text_review') == 'pending', row.get('text_review'))
                    if isint(aid) and aid > 8000:
                        tpl = row.get('template')
                        check('表外法宝 %s template 在 4543～4552' % aid, isint(tpl) and 4543 <= tpl <= 4552, tpl)
                        check('表外法宝 %s 含 name/description/icon/buy_price' % aid,
                              isinstance(row.get('name'), str) and bool(row.get('name'))
                              and isinstance(row.get('description'), str) and bool(row.get('description'))
                              and isint(row.get('icon')) and row.get('icon') > 0
                              and isint(row.get('buy_price')) and row.get('buy_price') > 0, row)
                        check('表外法宝 %s 标待文字审' % aid, row.get('text_review') == 'pending', row.get('text_review'))
                check('element_fabaos id 无重复', len(set(ids)) == len(ids), ids)
                check('element_fabaos 覆盖 12 系（物理+基础十系+治疗）', set(elems) == want_elems and len(elems) == 12, elems)
                check('element_fabaos 改写/新增名无重名', len(set(names)) == len(names), names)
    xd = table.get('xiandao_pouxu')
    if xd is not None:
        isint = lambda v: isinstance(v, int) and not isinstance(v, bool)
        check('xiandao_pouxu 是对象', isinstance(xd, dict), xd)
        if isinstance(xd, dict):
            check('xiandao_pouxu 基础定位',
                  xd.get('armor_id') == 5198 and xd.get('state_id') == 1223
                  and xd.get('atype_id') == 12 and xd.get('req_level') == 50
                  and xd.get('buy_price') == 120 and xd.get('shop_stock') == 1, xd)
            check('xiandao_pouxu 数值参数',
                  xd.get('hit_pct') == 30 and xd.get('cri_pct') == 25
                  and xd.get('burst_turns') == 3 and xd.get('burst_final_pct') == 20
                  and xd.get('burst_crit_pct') == 25 and xd.get('steady_final_pct') == 8, xd)
            check('xiandao_pouxu 文案非空且标待审',
                  all(isinstance(xd.get(k), str) and bool(xd.get(k)) for k in ('description', 'state_name', 'state_note', 'effect_text'))
                  and xd.get('text_review') == 'pending', xd)
    return bad


def check_note_tags(_args) -> bool:
    """T941：启封装备、状态、技能的生效备注里，解析器没认的标签（位置不对、多空格少空格、重名、漏套装登记）。已知的登记在 备注标签检查_已知.json。"""
    if not (PROJECT / 'modes/xiyou/generated/db/Armors.json').exists():
        print('备注标签：没有转换产物，跳过')
        return True
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import 备注标签检查 as tags
    rows, stale = tags.run()
    for r in rows:
        print('备注标签没人读：%s %s %s %s' % r[:4])
    for k in stale:
        print('备注标签已知单可以删：' + k)
    if not rows:
        print('备注标签全库检查：通过')
    return not rows


def check_gear_table(_args) -> bool:
    path = DATA_DIR / 'gear_table.json'
    if not path.is_file():
        print('跳过：没有 %s' % path.name)
        return True
    bad = gear_rules(json.loads(path.read_text(encoding='utf-8')))
    if bad:
        print('gear_table.json 规则自检 %d 项不过：' % len(bad))
        for b in bad:
            print('  ' + b)
        return False
    print('gear_table.json 规则自检：通过')
    return True


# ---- affix_text.json（词条的玩家文字，和 tests/xiyou_tianqi_affix_text 验同一套） ----

QUALITY_GD = PROJECT / 'modes' / 'xiyou' / 'core' / 'quality.gd'
AFFIX_LINE_MAX_HAN = 16  # 词条行（不算成色、稀有标记）最多几个汉字，不算数字和符号
PLACEHOLDER_RE = re.compile(r'\{[a-z0-9_]*\}')


def _affix_table_module():
    """词条总表的查表算法在 天启篇词条表校验.py（AffixTable），中文文件名用 importlib 载。"""
    import importlib.util
    spec = importlib.util.spec_from_file_location('tianqi_affix_table_check', HERE / '天启篇词条表校验.py')
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


class AffixText:
    """和 XTianqiAffixText 同样的填法（改一边要改另一边）。"""

    def __init__(self, text: dict, table):
        self.d = text
        self.t = table  # 天启篇词条表校验.AffixTable
        self.entries = {e['key']: e for e in text.get('affixes', [])}

    def _fills(self, key, tier, grade, extra):
        v = self.t.value(key, tier, grade)
        if v is None or key not in self.entries:
            return None
        a = self.t.affixes[key]
        d = self.d
        names = d.get('tier_names', [])
        f = {'v': num_text(v), 'tier': names[tier - 1] if tier - 1 < len(names) else '',
             'elements': d.get('element_join', '、').join(e['name'] for e in self.t.d.get('elements', []))}
        v2 = self.t.secondary_value(key, tier, grade)
        if v2 is not None:
            f['v2'] = num_text(v2)
        el = {e['key']: e['name'] for e in self.t.d.get('elements', [])}.get(extra.get('element', ''), '')
        f['element'] = el or d.get('element_any', '')
        variants = a.get('variants', [])
        if variants:
            f['variants'] = '、'.join(x['name'] for x in variants)
            f['variant'] = a.get('name', '')
            f['sign'] = d.get('variant_any_sign', '')
            for x in variants:
                if x['key'] == extra.get('variant', ''):
                    f['variant'] = x['name']
                    f['sign'] = d.get('variant_signs', {}).get(x.get('direction', ''), '')
        for k in ('cap_total', 'cap_per_hit_mhp'):
            if k in a:
                f['cap'] = num_text(a[k])
        if key == 'lifesteal':
            f['later'] = '25'  # T978：同 XTianqiAffixBattle.STEAL_EFF.later
        if 'rate' in a.get('condition', {}):
            f['rate'] = num_text(a['condition']['rate'])
        if 'turns' in a:
            f['turns'] = num_text(a['turns'])
        return f

    @staticmethod
    def _fill(template, f):
        out = template
        for k, v in f.items():
            out = out.replace('{%s}' % k, str(v))
        return out

    def body(self, key, tier, grade, extra=None):
        f = self._fills(key, tier, grade, extra or {})
        if f is None:
            return ''
        prefix = self.d.get('aura_prefix', '') if self.t.affixes[key]['layer'] == 'aura' else ''
        return prefix + self._fill(self.entries[key].get('line', ''), f)

    def marks(self, key, tier, grade):
        f = self._fills(key, tier, grade, {})
        if f is None:
            return []
        a = self.t.affixes[key]
        out = []
        g = self.d.get('grades', {}).get(grade, {})
        if not a.get('fixed') and g.get('mark', ''):
            out.append({'text': self._fill(g['mark'], f), 'color': g.get('color')})
        if a.get('rare'):
            r = self.d.get('rare', {})
            out.append({'text': r.get('mark', ''), 'color': r.get('color')})
        return out

    def line(self, key, tier, grade, extra=None):
        b = self.body(key, tier, grade, extra)
        return ''.join(m['text'] for m in self.marks(key, tier, grade)) + b if b else ''

    def detail(self, key, tier, grade, extra=None):
        f = self._fills(key, tier, grade, extra or {})
        if f is None:
            return ''
        d, a = self.d, self.t.affixes[key]
        hf = dict(f, layer=d.get('layers', {}).get(a['layer'], {}).get('name', ''),
                  grade=d.get('grades', {}).get(grade, {}).get('name', ''))
        head = d.get('detail_header_fixed' if a.get('fixed') else 'detail_header', '')
        lines = [self._fill(head, hf), self._fill(self.entries[key].get('detail', ''), f)]
        if a.get('rare'):
            lines.append(d.get('rare', {}).get('detail', ''))
        st = d.get('stack_text', {}).get(a.get('stack', ''), '')
        if st:
            lines.append(st)
        return '\n'.join(lines)

    def extras(self, key):
        """这条词条要试的变体：不传一种，元素九系、引敌／避敌各一种。"""
        a = self.t.affixes[key]
        out = [{}]
        if a.get('random_element'):
            out += [{'element': e['key']} for e in self.t.d.get('elements', [])]
        out += [{'variant': x['key']} for x in a.get('variants', [])]
        return out


def han_count(s: str) -> int:
    return sum(1 for c in s if '一' <= c <= '鿿')


def ici_color_ids(path: Path = QUALITY_GD) -> set:
    m = re.search(r'const ICI_COLORS := \{(.*?)\}', path.read_text(encoding='utf-8'), re.S)
    return {int(x) for x in re.findall(r'(\d+):', m.group(1))} if m else set()


def affix_text_rules(text: dict, table_data: dict, ici: set) -> list:
    """返回失败说明列表（和 Godot 专项同一套检查）。"""
    bad = []

    def check(name, ok, detail=''):
        if not ok:
            bad.append('%s：%s' % (name, detail))

    mod = _affix_table_module()
    t = mod.AffixTable(table_data)
    x = AffixText(text, t)
    grades = list(mod.GRADES)
    # 1. 表头与键一一对应
    for h in ('version', 'source', 'dev'):
        check('表头 ' + h, str(text.get(h, '')) != '')
    keys = [e.get('key') for e in text.get('affixes', [])]
    want = [a['key'] for a in table_data['affixes']]
    check('文字条数 51', len(keys) == 51, len(keys))
    check('文字键不重复', len(set(keys)) == len(keys), sorted(k for k in set(keys) if keys.count(k) > 1))
    check('文字键和词条总表一一对应', set(keys) == set(want),
          '缺 %s，多 %s' % (sorted(set(want) - set(keys)), sorted(set(keys) - set(want))))
    for e in text.get('affixes', []):
        check('有词条行和说明：' + str(e.get('key')), str(e.get('line', '')) != '' and str(e.get('detail', '')) != '')
    check('四层都有名字和颜色', all(text.get('layers', {}).get(l['key'], {}).get('name') for l in table_data['layers']))
    check('三种成色都有', sorted(text.get('grades', {})) == sorted(grades), list(text.get('grades', {})))
    check('普通不标，上品和极各有标记', text['grades']['normal'].get('mark') == ''
          and text['grades']['fine'].get('mark') and text['grades']['perfect'].get('mark'))
    check('稀有有标记', bool(text.get('rare', {}).get('mark')))
    check('光环前缀含「全队」', '全队' in text.get('aura_prefix', ''), text.get('aura_prefix'))
    colors = [v.get('color') for v in text.get('layers', {}).values()]
    colors += [v.get(k) for v in text.get('grades', {}).values() for k in ('color', 'line_color') if v.get(k) is not None]
    colors.append(text.get('rare', {}).get('color'))
    check('颜色键都是 XQuality.ICI_COLORS 里现成的编号', all(c in ici for c in colors), [c for c in colors if c not in ici])
    for k in ('stack', ):
        miss = sorted({a[k] for a in table_data['affixes']} - set(text.get('stack_text', {})))
        check('每种叠法都有说明', not miss, miss)
    # 2. 全部词条 × 能出的阶 × 三种成色 × 变体：填得上
    bad_fill, too_long, minus = [], [], []
    for a in table_data['affixes']:
        k = a['key']
        for tier in range(1, 5):
            for g in grades:
                if t.value(k, tier, g) is None:
                    continue
                for ex in x.extras(k):
                    ln, dt, bd = x.line(k, tier, g, ex), x.detail(k, tier, g, ex), x.body(k, tier, g, ex)
                    tag = '%s/%d/%s/%s' % (k, tier, g, ex or '-')
                    for s in (ln, dt):
                        if s == '' or '{' in s or '}' in s or 'null' in s.lower() or 'nan' in s.lower() or 'none' in s.lower():
                            bad_fill.append('%s：%s' % (tag, s))
                        if re.search(r'-\d', s):
                            minus.append('%s：%s' % (tag, s))
                    if han_count(bd) > AFFIX_LINE_MAX_HAN:
                        too_long.append('%s（%d 字）：%s' % (tag, han_count(bd), bd))
        for tier in range(1, 5):
            if t.value(k, tier, 'normal') is None:
                check('不能出的阶返回空：%s/%d' % (k, tier), x.line(k, tier, 'normal') == '' and x.detail(k, tier, 'normal') == '')
    check('模板都填得上（不剩花括号、没有 null／nan）', not bad_fill, '；'.join(bad_fill[:5]))
    check('负号用全角「−」', not minus, '；'.join(minus[:5]))
    check('词条行不超过 %d 个汉字' % AFFIX_LINE_MAX_HAN, not too_long, '；'.join(too_long[:5]))
    # 3. 抽查（设计稿 v0.3 与 Kyo 11-11 01:21 整数版）
    spot = [
        ('物攻四阶极', x.line('atk', 4, 'perfect'), '天·物攻 +8%'),
        ('终伤四阶上品', x.line('final_damage', 4, 'fine'), '玄·伤害 +12%'),
        ('再动四阶极', x.line('reaction', 4, 'perfect'), '天·〔稀有〕每回合 15% 概率额外行动 1 次'),
        ('全能光环四阶极', x.line('aura_versatile', 4, 'perfect'), '天·全队·八项属性 +6%'),
        ('连击', x.line('combo', 4, 'perfect'), '〔稀有〕攻击速度 +100%'),
        ('暴怒四阶普通', x.line('aura_fury', 4, 'normal'), '全队·暴击率 +3%，爆伤 +6%'),
        ('火焰增伤四阶极', x.line('element_damage', 4, 'perfect', {'element': 'fire'}), '天·火焰伤害 +22%'),
        ('避敌四阶普通', x.line('target_rate', 4, 'normal', {'variant': 'avoid'}), '避敌：被选为目标的概率 −10%'),
        ('物攻一阶普通', x.line('atk', 1, 'normal'), '物攻 +1%'),
    ]
    for name, got, exp in spot:
        check('抽查 ' + name, got == exp, '%s ≠ %s' % (got, exp))
    check('技能消耗写出 −50% 上限', '−50%' in x.detail('skill_cost', 4, 'perfect'), x.detail('skill_cost', 4, 'perfect'))
    ls_dt = x.detail('lifesteal', 4, 'perfect')
    check('吸血写出每段 10% 上限、后续段 25%、群体三分之一（T978）', all(w in ls_dt for w in ('每段上限最大生命 10%', '普攻首段全额', '按 25%', '群体再按 1/3')), ls_dt)
    for v, w in (('zhan', '战技回响'), ('mo', '魔法回响')):  # T978：再释放拆成两种回响
        check('回响短行 ' + w, x.line('recast', 4, 'perfect', {'variant': v}).endswith(w + ' +15%'), x.line('recast', 4, 'perfect', {'variant': v}))
    check('破绽写出持续 2 回合、同一目标只有一层', '2 回合' in x.detail('expose', 4, 'normal') and '上限 1 层' in x.detail('expose', 4, 'normal'))
    check('光环说明写出同名全队只生效最高', '同名光环全队只生效最高一条' in x.detail('aura_guard', 2, 'normal'))
    check('元素说明写全九系', all(e['name'] in x.detail('element_resist', 3, 'fine') for e in table_data['elements']))
    check('连击说明不写阶和成色', (x.detail('combo', 4, 'perfect').splitlines() or [''])[0] == '传说词条', x.detail('combo', 4, 'perfect'))
    return bad


def check_affix_text(text_path=None) -> bool:
    path = Path(text_path) if text_path else DATA_DIR / 'affix_text.json'
    table_path = DATA_DIR / 'affix_table.json'
    if not path.is_file() or not table_path.is_file():
        print('跳过：没有 %s 或 %s' % (path.name, table_path.name))
        return True
    try:
        bad = affix_text_rules(json.loads(path.read_text(encoding='utf-8')),
                               json.loads(table_path.read_text(encoding='utf-8')), ici_color_ids())
    except Exception as e:  # 缺键、格式坏也算失败
        bad = ['能读表并跑完全部检查：%s: %s' % (type(e).__name__, e)]
    if bad:
        print('affix_text.json 检查 %d 项不过：' % len(bad))
        for b in bad:
            print('  ' + b)
        return False
    print('affix_text.json 检查：通过')
    return True


# ---- rewards.json（天启篇奖励：净印、遗物、终焉词条；测试参数，draft）----

REWARD_LINES = ('death', 'war', 'famine', 'plague')


def rewards_rules(table: dict) -> list:
    """奖励表规则自检（与 tests/xiyou_tianqi_rewards 的 _data 同一套），返回失败说明列表。"""
    bad = []

    def check(name, ok, detail=''):
        if not ok:
            bad.append('%s：%s' % (name, detail))

    for h in ('version', 'source'):
        check('表头 ' + h, str(table.get(h, '')) != '')
    check('标 draft', table.get('draft') is True, table.get('draft'))
    seal = table.get('seal', {})
    check('净印是项链（类型 9）', seal.get('etype') == 9, seal.get('etype'))
    check('净印档名三个', len(seal.get('tier_names', [])) == 3, seal.get('tier_names'))
    check('净印来源档在 1～3', all(isinstance(v, int) and 1 <= v <= 3 for v in seal.get('sources', {}).values()), seal.get('sources'))
    relic = table.get('relic', {})
    check('遗物放神器栏（类型 17）', relic.get('etype') == 17, relic.get('etype'))
    fin = table.get('finale', {})
    keys = []
    for line in REWARD_LINES:
        v = seal.get('lines', {}).get(line, {}).get('values', [])
        check('净印三档 ' + line, isinstance(v, list) and len(v) == 3, v)
        r = relic.get('lines', {}).get(line, {})
        check('遗物完整版和半强度 ' + line, isinstance(r.get('full'), dict) and isinstance(r.get('half'), dict)
              and set(r.get('full', {})) == set(r.get('half', {})), r)
        f = fin.get('lines', {}).get(line, [])
        check('终焉词条每线 4 条 ' + line, isinstance(f, list) and len(f) == 4, f)
        keys.extend(f)
    check('终焉词条不重复', len(keys) == len(set(keys)), keys)
    check('终焉词条都有名字', all(k in fin.get('names', {}) for k in keys), [k for k in keys if k not in fin.get('names', {})])
    un = table.get('unlocks', {})
    rows = {k: v for k, v in un.items() if k != '_note'} if isinstance(un, dict) else {}
    check('角色解锁（T922）正好是芙空、咩咩子', set(rows) == {'fukong', 'miemiezi'}, sorted(rows))
    for k, r in rows.items():
        if not isinstance(r, dict):
            check('角色解锁 %s 要是对象' % k, False, r)
            continue
        check('角色解锁 %s 只有认得的键' % k, set(r) <= {'difficulties', 'max_rounds', 'needs', 'with'}, sorted(r))
        check('角色解锁 %s 只认炼狱、证道' % k, r.get('difficulties') == ['lianyu', 'zhengdao'], r.get('difficulties'))
        if 'max_rounds' in r:
            check('角色解锁 %s 回合数是正整数' % k, type(r['max_rounds']) is int and r['max_rounds'] > 0, r['max_rounds'])
        for f in ('needs', 'with'):
            check('角色解锁 %s 的 %s 是表里的别人' % (k, f), f not in r or (r[f] in rows and r[f] != k), r.get(f))
    check('芙空要限回合', 'max_rounds' in (rows.get('fukong') or {}))
    check('咩咩子要先解锁芙空并带芙空', all((rows.get('miemiezi') or {}).get(f) == 'fukong' for f in ('needs', 'with')))
    return bad


def check_rewards(_args) -> bool:
    path = DATA_DIR / 'rewards.json'
    if not path.is_file():
        print('跳过：没有 %s' % path.name)
        return True
    bad = rewards_rules(json.loads(path.read_text(encoding='utf-8')))
    if bad:
        print('rewards.json 规则自检 %d 项不过：' % len(bad))
        for b in bad:
            print('  ' + b)
        return False
    print('rewards.json 规则自检：通过')
    return True


# ---- 七印祭坛四张表：qiyin_gear／qiyin_drop／qiyin_dragon／qiyin_altar（只读草稿，另两条车道还在加字段）----
# 只查表里现有的字段：缺了就不查，不认识的键不报错。

TIANQI_GEAR_GD = PROJECT / 'modes' / 'xiyou' / 'core' / 'tianqi_gear.gd'
QIYIN_SEALS = ('bai', 'hong', 'hei', 'hui', 'xun', 'zhen', 'mo')
QIYIN_PARTS = ('head', 'body', 'hands', 'waist', 'legs', 'feet')
QIYIN_SET_PIECES = 6
QIYIN_WEAPONS = 13
QIYIN_ARTIFACTS = 5


def tianqi_gear_order(path: Path = None) -> list:
    """从 core/tianqi_gear.gd 的 ORDER 取天启篇装备栏的类型号（只读）。"""
    text = Path(path or TIANQI_GEAR_GD).read_text(encoding='utf-8')
    m = re.search(r'const ORDER\s*:?=\s*\[([^\]]*)\]', text)
    if not m:
        raise ValueError('tianqi_gear.gd 里找不到 ORDER')
    return [int(x) for x in re.findall(r'-?\d+', m.group(1))]


def _is_num(v) -> bool:
    return isinstance(v, (int, float)) and not isinstance(v, bool)


def _walk(v, path=''):
    """逐个给出 (路径, 键, 值)，跳过 _note。"""
    if isinstance(v, dict):
        for k, x in v.items():
            if k == '_note':
                continue
            p = path + '/' + str(k)
            yield p, k, x
            yield from _walk(x, p)
    elif isinstance(v, list):
        for i, x in enumerate(v):
            p = '%s/%d' % (path, i)
            yield p, None, x
            yield from _walk(x, p)


def _is_chance_key(k) -> bool:
    return isinstance(k, str) and (k == 'chance' or k.endswith('_chance'))


def qiyin_common_rules(table: dict) -> list:
    """四张表共用：几率在 0～1、权重非负且不全为 0（D205 起不再查数字避开 4）。"""
    bad = []
    for p, k, v in _walk(table):
        if _is_chance_key(k):
            vals = list(v.values()) if isinstance(v, dict) else [v]
            for x in vals:
                if not (_is_num(x) and 0 <= x <= 1):
                    bad.append('几率在 0～1：%s=%s' % (p, v))
                    break
        if isinstance(k, str) and (k == 'weights' or k.endswith('_weights')) and isinstance(v, dict):
            nums = [x for x in v.values() if _is_num(x)]
            if any(x < 0 for x in nums) or len(nums) != len(v):
                bad.append('权重非负：%s=%s' % (p, v))
            elif not any(x > 0 for x in nums):
                bad.append('权重不全为 0：%s=%s' % (p, v))
        if isinstance(k, str) and k.endswith('_weight') and _is_num(v) and v < 0:
            bad.append('权重非负：%s=%s' % (p, v))
    return bad


def _seal_refs(table: dict, name: str) -> list:
    """表里引用印键的地方：[(说明, 键)]。只看已知字段。"""
    out = []

    def add(where, keys):
        if isinstance(keys, (list, tuple)):
            out.extend((where, k) for k in keys)
        elif isinstance(keys, dict):
            out.extend((where, k) for k in keys if k != '_note')
        elif keys is not None:
            out.append((where, keys))

    if name == 'gear':
        add('seals', [s.get('key') for s in table.get('seals', []) if isinstance(s, dict)])
        add('sets', table.get('sets'))
        add('schools', table.get('schools'))
        add('weapons.seal', [w.get('seal') for w in table.get('weapons', []) if isinstance(w, dict) and 'seal' in w])
    elif name == 'drop':
        add('seals', table.get('seals'))
        add('weapon_classes', table.get('weapon_classes'))
        for fl, ks in table.get('floor_first_kill', {}).items():
            if fl != '_note':
                add('floor_first_kill.' + fl, ks)
    elif name == 'dragon':
        add('seals', table.get('seals'))
        fight = table.get('fight', {})
        add('fight.reveal_order', fight.get('reveal_order'))
        add('fight.grey_reprieve.seal', fight.get('grey_reprieve', {}).get('seal'))
    elif name == 'altar':
        add('seals', table.get('seals'))
        unlock = table.get('unlock', {})
        add('unlock', unlock)
        for k, u in unlock.items():
            if isinstance(u, dict):
                add('unlock.%s.after_seals' % k, u.get('after_seals'))
    return out


def _part_refs(table: dict, name: str) -> list:
    out = []
    if name == 'gear':
        out += [('parts', p.get('key')) for p in table.get('parts', []) if isinstance(p, dict)]
        for sk, s in table.get('sets', {}).items():
            if isinstance(s, dict):
                out += [('sets.%s.pieces' % sk, p.get('part')) for p in s.get('pieces', []) if isinstance(p, dict) and 'part' in p]
    elif name == 'drop':
        out += [('parts', k) for k in table.get('parts', [])]
    elif name == 'dragon':
        out += [('reward.set_parts', k) for k in table.get('reward', {}).get('set_parts', [])]
    elif name == 'altar':
        out += [('names.parts', k) for k in table.get('names', {}).get('parts', {})]
    return out


def qiyin_key_rules(table: dict, name: str) -> list:
    """印键只有七个、部位键只有六个。"""
    bad = []
    for where, k in _seal_refs(table, name):
        if k not in QIYIN_SEALS:
            bad.append('印键只有 %s：%s 里有 %s' % ('、'.join(QIYIN_SEALS), where, k))
    for where, k in _part_refs(table, name):
        if k not in QIYIN_PARTS:
            bad.append('部位键只有 %s：%s 里有 %s' % ('、'.join(QIYIN_PARTS), where, k))
    return bad


def qiyin_gear_rules(table: dict, order: list) -> list:
    """qiyin_gear.json：共用规则＋键＋类型号对 ORDER＋七套各 6 件、毕业武器 13 把、神器 5 件。"""
    bad = qiyin_common_rules(table) + qiyin_key_rules(table, 'gear')

    def check(n, ok, detail=''):
        if not ok:
            bad.append('%s：%s' % (n, detail))

    part_etype = {p.get('key'): p.get('etype') for p in table.get('parts', []) if isinstance(p, dict)}
    for k, e in part_etype.items():
        if e is not None:
            check('部位类型号在 tianqi_gear.gd 的 ORDER 里：' + str(k), e in order, '%s 不在 %s' % (e, order))
    if 'sets' in table:
        sets = table['sets']
        check('套装七套', sorted(sets) == sorted(QIYIN_SEALS), sorted(sets))
        for sk, s in sets.items():
            pieces = s.get('pieces', []) if isinstance(s, dict) else []
            check('套装 %s 有 %d 件' % (sk, QIYIN_SET_PIECES), len(pieces) == QIYIN_SET_PIECES, len(pieces))
            parts = [p.get('part') for p in pieces if isinstance(p, dict)]
            check('套装 %s 部位不重复' % sk, len(parts) == len(set(parts)), parts)
            for p in pieces:
                if not isinstance(p, dict) or 'etype' not in p:
                    continue
                check('套装件类型号在 ORDER 里：%s %s' % (sk, p.get('part')), p['etype'] in order, '%s 不在 %s' % (p['etype'], order))
                want = part_etype.get(p.get('part'))
                if want is not None:
                    check('套装件类型号同部位：%s %s' % (sk, p.get('part')), p['etype'] == want, '%s / 部位 %s' % (p['etype'], want))
    art_etype = table.get('artifact_rule', {}).get('etype')
    if art_etype is not None:
        check('神器类型号在 ORDER 里', art_etype in order, '%s 不在 %s' % (art_etype, order))
    if 'weapons' in table:
        ws = table['weapons']
        check('毕业武器 %d 把' % QIYIN_WEAPONS, len(ws) == QIYIN_WEAPONS, len(ws))
        keys = [w.get('key') for w in ws if isinstance(w, dict)]
        check('毕业武器键不重复', len(keys) == len(set(keys)), keys)
        types = {t.get('key') for t in table.get('weapon_types', []) if isinstance(t, dict)}
        if types:
            for w in ws:
                if isinstance(w, dict) and w.get('type') is not None:
                    check('毕业武器类型在 weapon_types 里：%s' % w.get('key'), w['type'] in types, w['type'])
            for sk, sc in table.get('schools', {}).items():
                if isinstance(sc, dict) and isinstance(sc.get('types'), list):
                    miss = [t for t in sc['types'] if t not in types]
                    check('流派武器类型在 weapon_types 里：' + sk, not miss, miss)
    if 'artifacts' in table:
        arts = table['artifacts']
        check('神器 %d 件' % QIYIN_ARTIFACTS, len(arts) == QIYIN_ARTIFACTS, len(arts))
        keys = [a.get('key') for a in arts if isinstance(a, dict)]
        check('神器键不重复', len(keys) == len(set(keys)), keys)
    return bad


def qiyin_refs(gear: dict, others: dict) -> list:
    """跨表：qiyin_drop／qiyin_dragon／qiyin_altar 引用的套装、武器、神器、印、部位都要在 qiyin_gear 里有。"""
    bad = []
    seals = {s.get('key') for s in gear.get('seals', []) if isinstance(s, dict)}
    sets = set(gear.get('sets', {}))
    parts = {p.get('key') for p in gear.get('parts', []) if isinstance(p, dict)}
    arts = {a.get('key') for a in gear.get('artifacts', []) if isinstance(a, dict)}
    wtypes = {t.get('name'): t.get('key') for t in gear.get('weapon_types', []) if isinstance(t, dict)}
    schools = gear.get('schools', {})
    for name, t in others.items():
        fname = 'qiyin_%s.json' % name
        for where, k in _seal_refs(t, name):
            if 'seals' in gear and k not in seals:
                bad.append('%s 的印在 qiyin_gear 的 seals 里：%s 里有 %s' % (fname, where, k))
            if 'sets' in gear and k not in sets:
                bad.append('%s 的套装在 qiyin_gear 的 sets 里：%s 里有 %s' % (fname, where, k))
        if 'parts' in gear:
            for where, k in _part_refs(t, name):
                if k not in parts:
                    bad.append('%s 的部位在 qiyin_gear 的 parts 里：%s 里有 %s' % (fname, where, k))
        art_refs = []
        if name == 'drop':
            art_refs = [('artifact.keys', k) for k in t.get('artifact', {}).get('keys', [])]
        elif name == 'dragon':
            art_refs = [('reward.artifacts', k) for k in t.get('reward', {}).get('artifacts', [])]
        if 'artifacts' in gear:
            for where, k in art_refs:
                if k not in arts:
                    bad.append('%s 的神器在 qiyin_gear 的 artifacts 里：%s 里有 %s' % (fname, where, k))
        if name == 'drop' and wtypes:
            for sk, cls in t.get('weapon_classes', {}).items():
                if sk == '_note' or not isinstance(cls, list):
                    continue
                miss = [c for c in cls if c not in wtypes]
                if miss:
                    bad.append('%s 的武器类型在 qiyin_gear 的 weapon_types 里：weapon_classes.%s 里有 %s' % (fname, sk, miss))
                want = schools.get(sk, {}).get('types') if isinstance(schools.get(sk), dict) else None
                if isinstance(want, list) and not miss and sorted(wtypes[c] for c in cls) != sorted(want):
                    bad.append('%s 的武器类型同 qiyin_gear 的流派：weapon_classes.%s=%s，schools.%s.types=%s' % (fname, sk, cls, sk, want))
    return bad


def _qiyin_load(name: str):
    path = DATA_DIR / ('qiyin_%s.json' % name)
    return json.loads(path.read_text(encoding='utf-8')) if path.is_file() else None


def _report(fname: str, what: str, bad: list) -> bool:
    if bad:
        print('%s %s %d 项不过：' % (fname, what, len(bad)))
        for b in bad:
            if isinstance(b, tuple):  # 部分规则返回 (说明, 违例值)
                label, val = b
                b = label if val is None else '%s：%r' % (label, val)
            print('  ' + b)
        return False
    print('%s %s：通过' % (fname, what))
    return True


def check_qiyin(name: str) -> bool:
    fname = 'qiyin_%s.json' % name
    if not (DATA_DIR / fname).is_file():
        print('跳过：没有 %s' % fname)
        return True
    try:
        t = _qiyin_load(name)
        if name == 'gear':
            bad = qiyin_gear_rules(t, tianqi_gear_order())
        else:
            bad = qiyin_common_rules(t) + qiyin_key_rules(t, name)
    except Exception as e:  # 缺键、格式坏也算失败
        bad = ['能读表并跑完全部检查：%s: %s' % (type(e).__name__, e)]
    return _report(fname, '规则自检', bad)


def check_qiyin_refs(_args) -> bool:
    if not (DATA_DIR / 'qiyin_gear.json').is_file():
        print('跳过：没有 qiyin_gear.json（七印跨表引用）')
        return True
    try:
        gear = _qiyin_load('gear')
        others = {n: t for n in ('drop', 'dragon', 'altar') for t in [_qiyin_load(n)] if t is not None}
        bad = qiyin_refs(gear, others)
    except Exception as e:
        bad = ['能读表并跑完全部检查：%s: %s' % (type(e).__name__, e)]
    return _report('七印四张表', '跨表引用', bad)


# ---- skill_rework.json（全角色技能重构，XTianqiSkills） ----

SKILL_TAGS = ('持续伤害', '减益')
# 不是主动招的 kind（缺 kind 或空串同属此类），带不了 tags
PASSIVE_KINDS = ('被动', '心法', '领袖', '领袖说明', '血脉', '光环', '进阶', '', None)


# T528（沿用 T524 方案）：状态效果的阶段名（generated/db/States.json effects[].phase 全集）
STATE_EFFECT_PHASES = frozenset(('remove', 'initiate', 'select', 'action_end', 'respond', 'apply', 'battle', 'react', 'turn_start', 'leave',
                                  'conclude', 'turn_end', 'confirm', 'deselect', 'crit', 'victory', 'action_start', 'regenerate', 'establish'))


ROSTER_SEPARATE = {183}  # 轮回者·里德：走兑换码，开放由 XTianqiReid 管，不写进超强者名单


def super_roster_rules(table: dict, six: dict) -> list:
    """超强者名单按六维表核（T922，原来写死 17 人）：名单要正好是六维表里 class＝super 的人（含 placeholders 段的芙空、咩咩子，不含里德），不重复。"""
    names = table.get('tiers', {}).get(SUPER, [])
    want = {int(k) for sec in ('actors', 'placeholders') for k, v in six.get(sec, {}).items()
            if isinstance(v, dict) and v.get('class') == 'super'} - ROSTER_SEPARATE
    bad = []
    if len(names) != len(set(names)):
        bad.append('超强者名单有重复：%s' % sorted(i for i in set(names) if names.count(i) > 1))
    if not want:
        bad.append('six_dim.json 里一个 class＝super 的角色都没有，超强者名单没法核')
    if want - set(names):
        bad.append('超强者名单缺 %s（六维表里是 super）' % sorted(want - set(names)))
    if set(names) - want:
        bad.append('超强者名单多出 %s（六维表里不是 super，或该另做）' % sorted(set(names) - want))
    return bad


# T952 返修 1：skill_rework.json 每一行认得的字段（都有代码读）。新字段先接上读的地方再加进来；说明写成下划线开头
REWORK_FIELDS = {
    'ai_casts', 'skills': frozenset((
        'actor', 'actor_only', 'ally_state', 'boss', 'cast_grow', 'cast_pick', 'certain_hit', 'consume', 'consume_keep_with', 'consume_self',
        'cooldown', 'cooldown_share', 'counter', 'counter_next', 'crit_add', 'crit_if', 'critical', 'damage', 'desc', 'dmg_type', 'effects',
        'effects_add', 'effects_remove', 'element', 'end_states', 'extend_self', 'fields', 'finish_seq', 'foe_drain', 'foe_states', 'follow',
        'follow_seq', 'force_cut', 'forced_free', 'free_action', 'gojo_hits', 'gojo_pairs', 'guard', 'guard_note_remove', 'header', 'heal',
        'hit_type', 'hp_equalize', 'hp_free_with', 'kill_grow', 'kill_tp', 'kind', 'mode', 'mp', 'mp_back', 'mp_drain', 'mp_pct', 'name', 'nanoha',
        'need_var', 'no_recast', 'note_add', 'note_remove', 'note_sub', 'pierce', 'prep', 'repeats', 'scope', 'seg_elements_of', 'self_heal',
        'self_hp_to', 'self_mp', 'self_states', 'self_states_on_hit', 'seq', 'setup_seq', 'shield', 'tags', 'terminal', 'terminal_hits', 'tp',
        'tp_act', 'tp_act_with', 'tp_drain', 'tp_gain', 'tp_once', 'var_add', 'variance', 'variants',
    )),
    'states': frozenset((
        'auto', 'battle_end', 'cast_grant', 'dot', 'dot_remove', 'effect_floor_hp_gain', 'effect_nums', 'effects_remove', 'end_down', 'end_on_act',
        'heal_cut', 'hit_extra_burst', 'hit_extra_every', 'hit_extra_pct', 'hp_cost_floor', 'icon', 'name', 'next_strike', 'note_add', 'note_remove', 'note_sub',
        'reflect', 'reflect_var', 'reflect_with', 'restrict_remove', 'restriction', 'revive', 'state_kind', 'state_note',
        'state_note_append', 'taken_pct', 'traits', 'traits_add', 'turns',
    )),
    'gear': frozenset((
        'counter', 'desc', 'name', 'note_add', 'note_remove', 'note_sub', 'traits_remove', 'traits_set',
    )),
    'new_states': frozenset((
        'from',
    )),
    'new_skills': frozenset((
        'from',
    )),
    'actors': frozenset((
        'attack1', 'battle_extra', 'boss_control', 'charge', 'conds', 'finish_pct', 'foe_turns', 'follow', 'grow',
        'heal_mult', 'heal_pct', 'name', 'on_hit', 'reserve_cap', 'reserve_cap_relic', 'start_main', 'start_recover',
        'start_tp', 'start_turns', 'traits_add', 'traits_remove', 'traits_set',
    )),
}


def rework_field_rules(table: dict) -> list:
    """字段名不在上表里的：拼错了，或者写了没人读（T952 返修 1）"""
    bad = []
    for where, part in [('', table)] + [('tune/%s/' % k, v) for k, v in table.get('tune', {}).items() if isinstance(v, dict)]:
        for sec, known in REWORK_FIELDS.items():
            for sid, row in part.get(sec, {}).items():
                if isinstance(row, dict):
                    bad += ['%s%s/%s 写了没人读的字段 %s' % (where, sec, sid, k) for k in row if not k.startswith('_') and k not in known]
    return bad


def skill_rework_rules(table: dict) -> list:
    """档位名单人数和不重叠、技能行的系数／比例／几率范围（D205 起不再查数字避开 4）。"""
    bad = []
    tiers = table.get('tiers', {})
    sup, strong, hidden = (set(tiers.get(k, [])) for k in (SUPER, STRONG, '不开放'))
    if len(strong) != 54:
        bad.append('强者名单 %d 人（应 54：T280 D239 绿司机 2、维利 22 由弱者升强者）' % len(strong))
    growth = tiers.get('growth')
    if not isinstance(growth, dict) or not any(str(k).isdigit() for k in growth):
        bad.append('tiers.growth 成长型角色名单要非空（全弱者通关资格靠它排除三笠、饿狼，空了 XTianqiWeakClear 一律不授予）')
    for a, b, name in ((sup, strong, '超强者∩强者'), (sup, hidden, '超强者∩不开放'), (strong, hidden, '强者∩不开放')):
        if a & b:
            bad.append('%s 重叠：%s' % (name, sorted(a & b)))
    for sid, row in table.get('skills', {}).items():
        if not str(sid).isdigit():
            continue
        d = row.get('damage')
        if d is not None and 'flat' in d:  # T549 R2 P2-6：固定伤害行（凌厉长鞭打队友 100）不带系数，只要求固定值是正整数
            if not (isinstance(d['flat'], int) and d['flat'] > 0 and float(d.get('coef', 0)) == 0 and not d.get('stats')):
                bad.append('skills/%s 固定伤害 flat 要正整数、不带系数和属性' % sid)
        elif d is not None and not float(d.get('coef', 0)) > 0:
            bad.append('skills/%s 伤害系数要大于 0' % sid)
        if 'tags' in row:  # T519（T013 2J）：招式类别补标，符文之语认；只给主动招打
            tags = row['tags']
            if not (isinstance(tags, list) and tags and all(t in SKILL_TAGS for t in tags) and len(set(tags)) == len(tags)):
                bad.append('skills/%s tags 要是非空、不重复的数组，只能填 %s' % (sid, '／'.join(SKILL_TAGS)))
            if row.get('kind') in PASSIVE_KINDS:
                bad.append('skills/%s tags 只给主动招打（被动、心法、领袖、血脉、光环、进阶、kind 为空的不打）' % sid)
        h = row.get('heal')
        if h is not None and not all(0 <= float(q) <= 1 for v in h.values() for q in (v.values() if isinstance(v, dict) else [v])):  # mhp_pct_with（T941）是 装备键 → 比例
            bad.append('skills/%s 治疗比例要在 0～1' % sid)
        if 'mp_pct' in row and not 0 < float(row['mp_pct']) <= 100:
            bad.append('skills/%s 魔法比例要在 0～100' % sid)
        if 'mode' in row and row['mode'] not in ('physical', 'magical', 'mixed'):
            bad.append('skills/%s mode（伤害防御口径覆写，T760）要是 physical／magical／mixed：%r' % (sid, row['mode']))
        for f in row.get('follow', []):
            rates = [f.get('rate', 0)] + list(f.get('rate_with', {}).values())
            if not all(0 <= float(r) <= 1 for r in rates):
                bad.append('skills/%s 追加几率要在 0～1' % sid)
        if 'desc' in row and not isinstance(row['desc'], list):
            bad.append('skills/%s desc 要是列表' % sid)
        if row.get('self_states_on_hit') is not None and (row['self_states_on_hit'] is not True or not row.get('self_states')):
            bad.append('skills/%s self_states_on_hit（强制放的技能命中时自挂状态，T264）要是 true 且带 self_states' % sid)
        if 'self_hp_to' in row and (type(row['self_hp_to']) is not int or row['self_hp_to'] < 1):
            bad.append('skills/%s self_hp_to（放完生命降到多少，T881）要是 1 以上的整数：%r' % (sid, row['self_hp_to']))
        cp = row.get('cast_pick')
        if cp is not None:
            pk = cp.get('pick') if isinstance(cp, dict) else None
            if not (isinstance(cp, dict) and isinstance(cp.get('rate', 100), int) and 0 < cp.get('rate', 100) <= 100
                    and isinstance(pk, list) and pk
                    and all(isinstance(x, dict) and len(x) == 1 and next(iter(x)) in ('foe', 'self') and isinstance(next(iter(x.values())), int) for x in pk)):
                bad.append('skills/%s cast_pick（每次施放掷一次、挑一项挂，T268）要 {rate 1～100 整数, pick [{foe|self: 状态号}…] 非空}' % sid)
        se = row.get('seg_elements_of')
        if se is not None and not (isinstance(se, list) and se and all(isinstance(x, int) and x > 0 for x in se)):
            bad.append('skills/%s seg_elements_of（逐段借技能属性，T268）要是非空的技能号列表' % sid)
        for c in (d or {}).get('conds', []):
            if c.get('if') == 'stat_floor':
                ints = [c.get(k) for k in ('from', 'full', 'to', 'hits')]
                if not (c.get('stat') in ('mhp', 'mmp', 'atk', 'def', 'mat', 'mdf', 'agi', 'luk') and all(isinstance(v, int) for v in ints)
                        and c['full'] > c['from'] >= 0 and c['to'] > 0 and c['hits'] >= 1):
                    bad.append('skills/%s stat_floor（副属性抬下限，T268）要 stat 是八项之一、from／full／to／hits 整数且 full>from、to>0、hits≥1' % sid)
    for where, rows in [('states', table.get('states', {}))] + [('tune/%s/states' % k, v.get('states', {})) for k, v in table.get('tune', {}).items() if isinstance(v, dict)]:
        for sid, row in rows.items():
            if isinstance(row, dict) and 'next_strike' in row and row['next_strike'] not in ('crit', 'use'):
                bad.append('%s/%s next_strike（下一击，T952）只能是 crit（整招必暴）或 use（只管用掉）' % (where, sid))
            if isinstance(row, dict) and 'heal_cut' in row:
                hc = row['heal_cut']
                if not (isinstance(hc, dict) and all(type(hc.get(k)) is int for k in ('base', 'decay', 'step', 'cap'))
                        and 0 < hc['base'] <= hc['cap'] <= 100 and 0 <= hc['decay'] <= hc['base'] and 0 <= hc['step'] <= 100):
                    bad.append('%s/%s heal_cut（会加深的减疗，T963）要 {base, decay, step, cap} 四个整数且 0<base<=cap<=100' % (where, sid))
    for sid, row in table.get('states', {}).items():
        if isinstance(row, dict) and 'battle_end' in row and not isinstance(row['battle_end'], bool):
            bad.append('states/%s battle_end（战斗结束移除，T263）要是 true／false' % sid)
        if isinstance(row, dict) and 'taken_pct' in row and (type(row['taken_pct']) is not int or not 1 <= row['taken_pct'] <= 300):
            bad.append('states/%s taken_pct（受到的伤害 +N%%，T881）要是 1～300 的整数：%r' % (sid, row['taken_pct']))
        if isinstance(row, dict) and 'hp_cost_floor' in row and (type(row['hp_cost_floor']) is not int or row['hp_cost_floor'] < 1):
            bad.append('states/%s hp_cost_floor（代价扣生命最低留几点，T908）要是 1 以上的整数：%r' % (sid, row['hp_cost_floor']))
        if isinstance(row, dict) and 'end_down' in row and row['end_down'] is not True:
            bad.append('states/%s end_down（战斗结束时还带着就倒下，T908）只能写 true：%r' % (sid, row['end_down']))
        if isinstance(row, dict) and 'taken_pct' in row and any(isinstance(t, dict) and t.get('code') == 23 and t.get('dataId') in (6, 7) for t in (row.get('traits') if isinstance(row.get('traits'), list) else [])):
            bad.append('states/%s 受伤加成写了两份：taken_pct 和 traits 里的物理／魔法受伤倍率会相乘（合批 1224d）' % sid)
        if isinstance(row, dict) and 'end_on_act' in row and not isinstance(row['end_on_act'], bool):
            bad.append('states/%s end_on_act（正常行动一次后解除，T760）要是 true／false' % sid)
        if isinstance(row, dict) and 'state_note_append' in row and not isinstance(row['state_note_append'], bool):
            bad.append('states/%s state_note_append（原记录没有 <StateNote> 时补一段，默认补，T566）要是 true／false' % sid)
        if isinstance(row, dict) and 'icon' in row and (type(row['icon']) is not int or row['icon'] <= 0):
            bad.append('states/%s icon（状态图标号，T925）要是正整数：%r' % (sid, row['icon']))
        if isinstance(row, dict) and 'state_kind' in row and row['state_kind'] not in ('异常', '增益', '常驻'):
            bad.append('states/%s state_kind（状态窗页签显式指定，T566）要是 异常／增益／常驻：%r' % (sid, row['state_kind']))
        if isinstance(row, dict) and 'effects_remove' in row:
            er = row['effects_remove']
            if not (isinstance(er, bool) or (isinstance(er, list) and er and len(set(er)) == len(er)
                                             and all(x in STATE_EFFECT_PHASES for x in er))):
                bad.append('states/%s effects_remove（状态脚本整段去掉，T528 起也可只去指定阶段）要是 true／false，或不重复的阶段名列表' % sid)
        if isinstance(row, dict) and 'hit_extra_pct' in row:
            v = row['hit_extra_pct']
            if not (isinstance(v, int) and not isinstance(v, bool) and 1 <= v <= 100):
                bad.append('states/%s hit_extra_pct（命中追加伤害整数 %%，T411）要是 1～100 的整数：%r' % (sid, v))
        if isinstance(row, dict) and ('hit_extra_every' in row or 'hit_extra_burst' in row):
            ev, bu = row.get('hit_extra_every'), row.get('hit_extra_burst')
            if 'hit_extra_pct' not in row or not all(type(v) is int for v in (ev, bu)) or not (2 <= ev <= 20 and 1 <= bu <= 100):
                bad.append('states/%s hit_extra_every／hit_extra_burst（每 N 段引爆，T862）要成对、跟 hit_extra_pct 一起，段数 2～20、百分比 1～100 的整数：%r／%r' % (sid, ev, bu))
        if isinstance(row, dict) and 'effect_nums' in row:
            v = row['effect_nums']
            num = lambda x: isinstance(x, (int, float)) and not isinstance(x, bool)
            if not (isinstance(v, list) and v and all(isinstance(p, list) and len(p) == 2 and num(p[0]) and num(p[1]) for p in v)):
                bad.append('states/%s effect_nums（预编译效果里的数字换成设计值，T570）要是 [[原值, 新值]…] 数字对列表：%r' % (sid, v))
        if isinstance(row, dict) and 'effect_floor_hp_gain' in row and not isinstance(row['effect_floor_hp_gain'], bool):
            bad.append('states/%s effect_floor_hp_gain（回血向下取整，T570）要是 true／false' % sid)
        if isinstance(row, dict) and 'cast_grant' in row and not isinstance(row['cast_grant'], bool):
            bad.append('states/%s cast_grant（施放挂上时补发开战次数，T570 R1）要是 true／false' % sid)
    for aid, row in table.get('actors', {}).items():
        if isinstance(row, dict) and 'traits_remove' in row:
            tr = row['traits_remove']
            if not (isinstance(tr, list) and all(isinstance(p, list) and len(p) == 2 and all(isinstance(x, int) and not isinstance(x, bool) for x in p) for p in tr)):
                bad.append('actors/%s traits_remove（角色本体特性移除，T411）要是 [[code, dataId]…] 整数对列表：%r' % (aid, tr))
        if isinstance(row, dict) and 'traits_add' in row:
            ta = row['traits_add']
            if not (isinstance(ta, list) and ta and all(isinstance(p, list) and len(p) == 3 and all(isinstance(x, int) and not isinstance(x, bool) for x in p[:2])
                                                        and isinstance(p[2], (int, float)) and not isinstance(p[2], bool) for p in ta)):
                bad.append('actors/%s traits_add（角色本体补特性，T871）要是 [[code, dataId, 值]…] 列表：%r' % (aid, ta))
        if isinstance(row, dict) and 'attack1' in row:
            bad += _attack1_shape(aid, row['attack1'])
    al = table.get('attack_line')  # T863 普攻流的数（XTianqiAttackLine）
    pos = lambda v, hi: isinstance(v, int) and not isinstance(v, bool) and 1 <= v <= hi
    if al is not None:
        if not (pos(al.get('lianji_pct'), 200) and pos(al.get('ramp_max_pct'), 100)):
            bad.append('attack_line 的 lianji_pct 要 1～200、ramp_max_pct 要 1～100 的整数')
        pool = al.get('gear_pool')  # T977 装备池优先级表
        if not isinstance(pool, list) or not all(isinstance(g, list) and len(g) == 2 and pos(g[1], 200) for g in pool) \
                or sorted(g[0] for g in pool) != ['bone', 'combo', 'seal', 'trait', 'zhanfeng', 'zhihu']:
            bad.append('attack_line/gear_pool（T977）要 [[来源, 1～200 整数], …]，trait、combo、zhihu、bone、zhanfeng、seal 各一条：%r' % (pool,))
        rp = al.get('replace', {})
        if set(rp) - {'skills', 'exempt'}:
            bad.append('attack_line/replace 只有 skills、exempt 两栏（折扣按技能号管，不按装备号）：%r' % sorted(rp))
        for key, row in rp.get('skills', {}).items():
            if not key.isdigit() or not isinstance(row, dict) or set(row) - {'extra_pct', 'base_pct', 'except', 'armors'} or not pos(row.get('extra_pct'), 100) or not pos(row.get('base_pct', 100), 1000) \
                    or not all(pos(x, 9999) for x in row.get('except', []) + row.get('armors', [])):
                bad.append('attack_line/replace/skills/%s 键要技能号，值要 {extra_pct: 1～100, base_pct: 1～1000, except: [角色号…], armors: [防具号…]}：%r' % (key, row))
        seen = [int(k) for k in rp.get('skills', {}) if k.isdigit()]
        for why, group in rp.get('exempt', {}).items():
            if not isinstance(group, list) or not all(pos(x, 99999) for x in group):
                bad.append('attack_line/replace/exempt/%s 要技能号列表：%r' % (why, group))
            else:
                seen += group
        if len(seen) != len(set(seen)):
            bad.append('attack_line/replace 同一个技能号写了两处：%r' % sorted(x for x in set(seen) if seen.count(x) > 1))
        if not all(pos(x, 99999) for x in al.get('one_share', [])) or not set(al.get('one_share', [])) <= set(seen):
            bad.append('attack_line/one_share（T874 一次只给一份的替换普攻）要技能号列表，且都登记在 replace 里：%r' % al.get('one_share'))
        for aid, row in al.get('actors', {}).items():
            top = {'extra_pct': 100, 'warm_pct': 100, 'mastery_cap': 200, 'level_pct': 1000, 'element': 15}
            if not aid.isdigit() or set(row) - set(top) - {'counter_level'} or not all(pos(v, top[k]) for k, v in row.items() if k in top) or not isinstance(row.get('counter_level', True), bool):
                bad.append('attack_line/actors/%s 只能写 extra_pct、warm_pct（1～100）、mastery_cap（1～200）、level_pct（1～1000）、element（1～15）整数和 counter_level：%r' % (aid, row))
            if 'mastery_cap' in row and 'level_pct' not in row:
                bad.append('attack_line/actors/%s 写了 mastery_cap 就要写 level_pct：等级开了 mastery_cap 退场，漏写会按 default_pct 涨（T881）：%r' % (aid, row))
        lv = al.get('level')  # T881 普攻等级
        if not isinstance(lv, dict) or set(lv) != {'default_pct', 'over_pct', 'aoe_pct', 'guard_level', 'guard_pct'} or not pos(lv['default_pct'], 1000) or not pos(lv['aoe_pct'], 100) \
                or not pos(lv['guard_level'], 13) or not pos(lv['guard_pct'], 100) or not isinstance(lv['over_pct'], list) or len(lv['over_pct']) != 3 or not all(pos(x, 300) for x in lv['over_pct']):
            bad.append('attack_line/level（T881）要 default_pct、over_pct（11～13 级三个数）、aoe_pct、guard_level、guard_pct 整数：%r' % (lv,))
    for sid, row in table.get('skills', {}).items():
        if isinstance(row, dict) and 'prep' in row:
            pr = row['prep']
            ok = isinstance(pr, dict) and all(isinstance(pr.get(k), int) and not isinstance(pr.get(k), bool) and pr.get(k) > 0 for k in ('state', 'cast'))
            if not ok:
                bad.append('skills/%s prep（每次施放前准备，T644）要是 {state: 状态号, cast: 准备招号} 正整数：%r' % (sid, pr))
            else:
                if str(pr['cast']) not in table.get('skills', {}) and str(pr['cast']) not in table.get('new_skills', {}):
                    bad.append('skills/%s prep.cast %s 不在 skills／new_skills 里' % (sid, pr['cast']))
                if str(pr['state']) not in table.get('states', {}) and str(pr['state']) not in table.get('new_states', {}) and not _db_state_exists(pr['state']):
                    bad.append('skills/%s prep.state %s 不在 states／new_states、也不是原表状态' % (sid, pr['state']))
    return bad


def _db_state_exists(sid) -> bool:
    """原表 States.json 里有没有这个号（转换产物不在时按没有算；小A 核 P3-2）。"""
    try:
        rows = json.loads((PROJECT / 'modes' / 'xiyou' / 'generated' / 'db' / 'States.json').read_text(encoding='utf-8'))
    except (OSError, ValueError):
        return False
    return isinstance(sid, int) and 0 < sid < len(rows) and isinstance(rows[sid], dict)


def _attack1_shape(aid, a1) -> list:
    """T644（小o 核 P3-1）：角色行 attack1（这名角色的 1 号普攻规格，XTianqiSkills.attack1_spec 读）：
    要是字典，damage 是字典，stats 是 {属性: 正数} 字典（属性在 atk def mat mdf agi luk mhp mmp 里），coef 是正数；游戏按 Dictionary 读，坏了会直接报错或算 0。"""
    bad = []
    tag = 'actors/%s attack1（T644 角色普攻规格）' % aid
    if not isinstance(a1, dict):
        return [tag + ' 要是字典：%r' % (a1,)]
    d = a1.get('damage')
    if not isinstance(d, dict):
        return [tag + ' 的 damage 要是字典：%r' % (d,)]
    st = d.get('stats')
    if not isinstance(st, dict) or not st:
        bad.append(tag + ' 的 damage.stats 要是非空字典：%r' % (st,))
    else:
        for k, w in st.items():
            if k not in ('atk', 'def', 'mat', 'mdf', 'agi', 'luk', 'mhp', 'mmp') or isinstance(w, bool) or not isinstance(w, (int, float)) or w <= 0:
                bad.append(tag + ' 的 damage.stats.%s 要是认识的属性、正数：%r' % (k, w))
    c = d.get('coef')
    if isinstance(c, bool) or not isinstance(c, (int, float)) or c <= 0:
        bad.append(tag + ' 的 damage.coef 要是正数：%r' % (c,))
    return bad


TUNE_KEYS = ('D189', 'D200', 'D198', 'D208', 'D209', 'D287', 'T644', 'T643', 'T645', 'T783', 'T771', 'T863', 'T874', 'T865', 'T870', 'T870F', 'T871', 'T899', 'T935', 'T941', 'T952', 'T1023', 'T1030', 'T1032', 'T1035')  # 同 XTianqiSkills.data()：按这个顺序叠（T192 加 D198；T204 加 D208、D209；T496 加 D287；T644 加 K-D 改型；T643 加 K-C 13 人落表；T645 加 K-E 辅助出伤档；T783 加必中稀有化；T771 加启封撤专武；T874 加替换普攻的装备；T865 加实放和卡面对平；T870、T870F 加副属性折算和祈求者连放；T941、T952 加写了没生效的；T1023 加卡面对平；T1030 加术式精研；T838A／T838B 还没加进来，加了有 7 项小数不过，等定）


def tune_merge(base: dict, patch: dict) -> dict:
    """同 XTianqiSkills.tune_merge：字典逐层合并，其余整段换；_ 开头的说明键不进。"""
    import copy
    out = copy.deepcopy(base)
    for k, v in patch.items():
        if str(k).startswith('_'):
            continue
        if isinstance(v, dict) and isinstance(out.get(k), dict):
            out[k] = tune_merge(out[k], v)
        else:
            out[k] = copy.deepcopy(v)
    return out


def apply_skill_tune(table: dict) -> dict:
    """游戏里开着 XTianqiBase.TUNE_D189 时读到的表：tune.<键>.skills／actors 覆盖到原卡上（T163）。"""
    import copy
    out = copy.deepcopy(table)
    for key in TUNE_KEYS:
        tune = table.get('tune', {}).get(key, {})
        for sec in ('skills', 'states', 'actors', 'gear', 'attack_line'):  # attack_line：T874；gear：T209＋D213 改百谷生卡面
            for k, v in tune.get(sec, {}).items():
                if str(k).startswith('_'):
                    continue
                cur = out.setdefault(sec, {}).get(k)
                out[sec][k] = tune_merge(cur if isinstance(cur, dict) else {}, v)
                if key == 'T645' and sec == 'skills':
                    pending = out.get('rules', {}).get('single_hit_cap_pending', {})
                    if isinstance(pending, dict):
                        pending.pop(k, None)
        if key == 'T643':  # T643 R1（P2-1）：同 tianqi_skills.gd，叠入 T643 时才清 K-C 17 条待拆，底表留 23 条供回退
            pend = out.get('rules', {}).get('single_hit_cap_pending')
            if isinstance(pend, dict):
                for sid in ('5696', '5703', '5704', '5705', '6027', '10126', '10140', '10142', '10148', '10150', '10173', '10230', '10232', '10233', '10256', '10257', '10639'):
                    pend.pop(sid, None)
    return out


def _int_like(v, scale=1) -> bool:
    return isinstance(v, (int, float)) and not isinstance(v, bool) and abs(v * scale - round(v * scale)) < 1e-9


def _int_or_pct(v) -> bool:
    """整数，或小于 1 的整数百分比（0.45＝45%）。"""
    return _int_like(v) or (0 < v < 1 and _int_like(v, 100))


def _plain_always(c: dict) -> bool:
    return c.get('if') == 'always' and not any(k not in ('if', 'mult', '_fix', '_note') for k in c)


# 卡面伤害行允许留小数的技能：数不是我们定的系数（剑心多一段 +0.5 是 cat.gd 里的代码常数；棱光星影加段 +1.2 是 xuan_battle.gd 的「每个星影 20%×系数」，T175 已列）
DESC_DECIMAL_EXEMPT = {'10437', '10438', '10439', '10337'}
# 系数允许留小数的技能（Kyo 拍板破例；天启篇系数取整.py 的 KEEP_DECIMAL 同名单，测试天启篇数据校验.py 核两边一致）
COEF_DECIMAL_EXEMPT = {'10718'}  # T565（D295）：怒战八方替换普攻 物攻×1.2


def coef_integer_rules(table: dict) -> list:
    """T175／T191（附则 E，Kyo D137②、11-18「系数不要小数」，D200 A 全表取整）：覆盖层全开（D189＋D200）后游戏读到的每一行伤害——
    系数写整数或小于 1 的整数百分比；属性权重写整数或整数百分比（生命上限×1% 写 0.01）；每项有效系数 coef×权重 也只能是整数或 1%～99% 的整数百分比；
    无条件的 always 倍率要并进系数；五条悟茈的 gojo_pairs 也要整数；卡面伤害行不带小数（代码常数的几招豁免）。"""
    bad = []
    merged = apply_skill_tune(table)
    for sid, row in merged.get('skills', {}).items():
        if not str(sid).isdigit() or not isinstance(row, dict):
            continue
        d = row.get('damage')
        if isinstance(d, dict):
            coef = float(d.get('coef', 0))
            if sid in COEF_DECIMAL_EXEMPT:
                pass
            elif 'coef' in d and not _int_or_pct(coef):
                bad.append('系数不得有小数：skills/%s/damage/coef=%s' % (sid, num_text(d['coef'])))
            for st, w in d.get('stats', {}).items():
                if not _int_or_pct(float(w)):
                    bad.append('属性权重要整数或整数百分比：skills/%s/damage/stats/%s=%s' % (sid, st, num_text(w)))
                    continue
                e = coef * float(w)
                if _int_or_pct(coef) and e and not (_int_like(e) or (0.01 - 1e-9 <= e < 1 and _int_like(e, 100))):
                    bad.append('有效系数（系数×权重）要整数或不低于 1%% 的整数百分比：skills/%s/damage %s=%s' % (sid, st, num_text(round(e, 6))))
            for c in d.get('conds', []):
                if _plain_always(c):
                    bad.append('无条件倍率要并进系数：skills/%s/damage/conds always×%s' % (sid, num_text(c.get('mult', 1))))
        if 'force_cut' in row:  # T870：连放牌带出来的招打折
            fc = row['force_cut']
            if not (isinstance(fc, dict) and set(fc) == {'ce', 'pct'} and all(isinstance(x, int) and not isinstance(x, bool) for x in fc.values()) and fc['ce'] > 0 and 1 <= fc['pct'] <= 100):
                bad.append('force_cut 要写 {ce: 公共事件号, pct: 1～100 的整数百分比}：skills/%s=%r' % (sid, fc))
        pairs = row.get('gojo_pairs')
        if isinstance(pairs, list):
            for i, x in enumerate(pairs):
                if not _int_like(float(x)):
                    bad.append('系数不得有小数：skills/%s/gojo_pairs/%d=%s' % (sid, i, num_text(x)))
        if sid not in DESC_DECIMAL_EXEMPT:
            for line in row.get('desc', []):
                if str(line).startswith('伤害') and re.search(r'\d\.\d', str(line)):
                    bad.append('卡面伤害行带小数：skills/%s「%s」' % (sid, line))
    for aid, row in merged.get('actors', {}).items():  # T644（小o 核 P3-1）：角色普攻规格 attack1 同技能一样守整数
        a1 = row.get('attack1') if isinstance(row, dict) else None
        d = a1.get('damage') if isinstance(a1, dict) else None
        if not isinstance(d, dict) or not isinstance(d.get('stats'), dict):
            continue
        try:
            coef = float(d.get('coef', 1))
        except (TypeError, ValueError):
            continue
        if not _int_or_pct(coef):
            bad.append('系数不得有小数：actors/%s/attack1/damage/coef=%s' % (aid, num_text(d.get('coef'))))
        for st, w in d['stats'].items():
            if isinstance(w, bool) or not isinstance(w, (int, float)) or not _int_or_pct(float(w)):
                bad.append('属性权重要整数或整数百分比：actors/%s/attack1/damage/stats/%s=%r' % (aid, st, w))
                continue
            e = coef * float(w)  # 小A 核 P3-2：同技能行，乘积有效系数也要整数或不低于 1% 的整数百分比
            if _int_or_pct(coef) and e and not (_int_like(e) or (0.01 - 1e-9 <= e < 1 and _int_like(e, 100))):
                bad.append('有效系数（系数×权重）要整数或不低于 1%% 的整数百分比：actors/%s/attack1/damage %s=%s' % (aid, st, num_text(round(e, 6))))
    return bad


def _with_tune(rules):
    """原卡、覆盖后各查一遍（开关两边都是游戏会读到的表），覆盖后的失败前面标「tune 覆盖后」。"""
    def run(table):
        bad = list(rules(table))
        if table.get('tune'):
            bad += ['tune 覆盖后：' + b for b in rules(apply_skill_tune(table)) if b not in bad]
        return bad
    return run


DB_DIR = PROJECT / 'modes' / 'xiyou' / 'generated' / 'db'


def _forced_targets(ce: dict, cid: int, seen=None) -> set:
    """公共事件 cid（含嵌套 117 调用）里强制行动（339）放的技能号。"""
    seen = seen if seen is not None else set()
    if cid in seen or cid not in ce:
        return set()
    seen.add(cid)
    out = set()
    for c in ce[cid]['list']:
        if c['code'] == 339:
            out.add(int(c['parameters'][2]))
        elif c['code'] == 117:
            out |= _forced_targets(ce, int(c['parameters'][0]), seen)
    return out


def forced_copy_gaps(table: dict, skills: dict, ce: dict) -> dict:
    """T255：卡里技能有效果 44→公共事件→强制放副本技能，副本不在卡里、又没 effects_remove 去掉 → {技能号: [(公共事件, 副本)]}。"""
    cards = {**table.get('skills', {}), **table.get('new_skills', {})}
    gaps = {}
    for sid, row in cards.items():
        if not str(sid).isdigit() or int(sid) not in skills:
            continue
        removed = {(int(e[0]), int(e[1])) for e in row.get('effects_remove', [])}
        for e in skills[int(sid)].get('effects', []):
            if e['code'] != 44 or (44, e['dataId']) in removed:
                continue
            for t in sorted(_forced_targets(ce, e['dataId'])):
                if str(t) not in cards:
                    gaps.setdefault(str(sid), []).append((e['dataId'], t))
    return gaps


def forced_copy_rules(table: dict, db_dir: Path = None) -> list:
    """T255：副本技能没进卡的强制追击要么 effects_remove 去掉、要么副本进卡；还没定的登记在 forced_copy_pending（技能号→原因），登记了却已不是缺口的要删。"""
    db_dir = db_dir or DB_DIR
    if not (db_dir / 'Skills.json').is_file() or not (db_dir / 'CommonEvents.json').is_file():
        return []
    skills = {x['id']: x for x in json.loads((db_dir / 'Skills.json').read_text(encoding='utf-8')) if x}
    ce = {x['id']: x for x in json.loads((db_dir / 'CommonEvents.json').read_text(encoding='utf-8')) if x}
    pending = table.get('forced_copy_pending', {})
    dead = table.get('forced_copy_unreachable', {})
    bad = []
    if not isinstance(pending, dict) or not isinstance(dead, dict):
        return ['forced_copy_pending／forced_copy_unreachable 要是 {技能号: 原因}']
    gaps = forced_copy_gaps(table, skills, ce)
    for sid, why in dead.items():  # T261：副本分支在天启篇走不到（缺的前置拿不到），写明原因就放行；变成走得到、或已不是缺口要删
        if sid not in gaps:
            bad.append('forced_copy_unreachable.%s 已经不是缺口，删掉登记' % sid)
        elif not isinstance(why, str) or not why.strip():
            bad.append('forced_copy_unreachable.%s 要写原因（为什么天启篇走不到）' % sid)
    for sid, rows in gaps.items():
        if sid in dead:
            continue
        if sid not in pending:
            bad.append('技能 %s 的效果 44 调公共事件强制放副本 %s，副本没进卡：在卡上加 effects_remove [44, 公共事件号]，或让副本进卡，或先登记 forced_copy_pending' % (sid, sorted({r[1] for r in rows})))
    for sid, why in pending.items():
        if sid not in gaps or sid in dead:
            bad.append('forced_copy_pending.%s 已经不是缺口，删掉登记' % sid)
        elif not isinstance(why, str) or not why.strip():
            bad.append('forced_copy_pending.%s 要写原因' % sid)
    return bad


# T528（预算稿 v0.16 六.1／九.3＋D290）：角色自带加成入池上限（技能伤／元素伤每系／终伤 ≤+30%，爆伤 ≤+50%）
INNATE_CAPS = {'skill': 30.0, 'elem': 30.0, 'harm': 30.0, 'crit': 50.0}
INNATE_SHARED_ADV = frozenset(('1240', '1241', '1242', '1244'))  # 全员共用进阶线「超越极限 I～IV」，不算单角色自带
INNATE_REALM_IDS = frozenset(('5707', '5714', '5777', '5778', '8083', '9976', '9982', '10018'))  # XTianqiBase.REALM_IDS 已停用
INNATE_GEAR_SKILLS = frozenset(('4892',))  # 装备共享来的技能（麒麟啸风甲*御天麒麟），不是角色自带的配表；数照原版 +35%，战斗里由 XTianqiLedger._self_cap 夹到 +30%（T945）。有角色学到它时下面的角色合计照样拦
INNATE_FOE_COPIES = frozenset(('10506', '10507'))  # 天虎令对手那份招的副本：启封领悟时换回本人的 7497／7500（XTianqiOldSkills.TIANHU_COPY），拿不到
INNATE_DISABLED_ACTORS = frozenset(('141', '146', '152', '161'))  # CodexDisabledActor 停用角色
INNATE_MUTEX_GROUPS = (
    frozenset(('sk:4732', 'sk:4733', 'sk:4734')),
    frozenset(('sk:3792', 'sk:3793')),  # 2 绿司机脱帽／戴帽（T896）：CE689／690 学新忘旧，同时只会一个
    frozenset(('sk:2768', 'sk:4772', 'sk:4773')),
    frozenset(('sk:6910', 'sk:6911')),
    frozenset(('sk:4944', 'sk:4945', 'sk:4946', 'sk:4947')),
    frozenset(('sk:5859', 'sk:5861')),
    frozenset(('sk:7500', 'sk:7517')),
    frozenset(('sk:5877', 'sk:5879', 'sk:5880', 'sk:5881', 'sk:5882')),  # 88 西西卡血轮眼（T850）：CE1614 进化时学新忘旧，同时只会一个
    frozenset('sk:%d' % x for x in range(4397, 4409)),  # 3 黄昏的信徒 +1～+12（T862）：CE819 学新忘旧，同时只会一个
    frozenset(('sk:10113', 'sk:10579', 'sk:10580', 'sk:10581', 'sk:10582', 'sk:10583',
               'sk:10585', 'sk:10586', 'sk:10587', 'sk:10588', 'sk:10589', 'sk:10591')),
)
# T848：99 小明九个门派的同一段记忆只能留一派（公共事件 1560 先忘再学），自带加成按「一个门派学满六阶」逐派合计，不把九派相加；
# 混搭几派时由运行时 SELF_CAP 封顶。8000～8059 个位数是门派号（1 佛门…9 龙虎）。
INNATE_BRANCH_ACTOR = '99'
INNATE_BRANCHES = tuple(range(1, 10))


def _other_branch(sid: str, branch: int) -> bool:
    return sid.isdigit() and 8000 < int(sid) < 8060 and int(sid) % 10 not in (0, branch)


# T528 R2（核查 P1-1）：贝吉特界王拳／超赛形态不再静态假定互斥——施放招要真的带「移除其余形态」（效果 22）才按互斥取最大，
# 否则按叠加求和（会越线报错）。超蓝 2774 是终形：移除会触发倒下，其余招不移除它；低阶招在学超蓝前已被公共事件 1716～1720 遗忘。
VEGETA_FORM_SKILLS = {'9943': '2567', '10562': '2770', '10563': '2771', '10564': '2772', '10565': '2773', '10566': '2774'}
VEGETA_TERMINAL_FORM = '2774'


def vegeta_mutex_missing(skills_sr: dict, db_skills: dict) -> list:
    """返回缺的 [技能号, 该移除而没移除的状态号]；空表示形态互斥由数据落实。"""
    missing = []
    for sid, own in VEGETA_FORM_SKILLS.items():
        sp = skills_sr.get(sid) or {}
        effs = list(db_skills.get(sid, {}).get('effects', []))
        rem = {(int(x[0]), int(x[1])) for x in sp.get('effects_remove', []) if isinstance(x, list) and len(x) >= 2}
        effs = [e for e in effs if (int(e.get('code', -1)), int(e.get('dataId', -1))) not in rem] + list(sp.get('effects_add', []))
        removed = {str(int(e.get('dataId', 0))) for e in effs if int(e.get('code', 0)) == 22 and float(e.get('value1', 0)) >= 1}
        for other in VEGETA_FORM_SKILLS.values():
            if other != own and other != VEGETA_TERMINAL_FORM and other not in removed:
                missing.append([sid, other])
    return missing

_RE_HARM = re.compile(r'(?i)<passiveHarmRi:([-]?\d+(?:\.\d+)?)(%?)>')
_RE_CRIT = re.compile(r'(?i)<passiveCrHarmRi:([-]?\d+(?:\.\d+)?)(%?)>')
_RE_STYPE = re.compile(r'<SkillTypesDvup([A-Za-z]+):\s*([\d.]+%?)>')
_RE_SKET = re.compile(r'<SkETypeHarmRi(\d+):\s*([+-]?[\d.]+%?)>')
_RE_SPASS = re.compile(r'(?i)<SkillPass(\d+):([^>]+)>')
_RE_ELUP = re.compile(r'(?i)<passiveELUP(\d+):([-]?\d+(?:\.\d+)?)(%?)>')
_RE_ELAMP = re.compile(r'(?i)<Element Amplify (\d+):\s*([+-]?\d+(?:\.\d+)?)(%?)>')
_RE_START_ST = re.compile(r'(?i)<Start(?:WT)?PushState(\d+):')
_RE_PUSH_SELF = re.compile(r'(?i)<(?:PushsubState|RecPushState)(\d+):')
_RE_FIRST_NUM = re.compile(r'[-]?\d+(?:\.\d+)?')


def _apply_note_edit(note: str, sp) -> str:
    if not isinstance(sp, dict):
        return note
    for pat in sp.get('note_remove', []):
        note = re.sub(r'(?i)<' + pat + r'(?::[^>]*|\s+[^>]*)?>', '', note)
    for pair in sp.get('note_sub', []):
        if isinstance(pair, list) and len(pair) == 2:
            note = re.sub(pair[0], pair[1], note)
    note += str(sp.get('note_add', ''))
    return note


def _scan_innate_note(note: str) -> dict:
    def _num(s: str) -> float:
        m = _RE_FIRST_NUM.search(str(s))
        return float(m.group(0)) if m else 0.0

    res = {'harm': 0.0, 'crit': 0.0, 'elem': {}, 'skill': {}}
    res['harm'] = sum(float(m.group(1)) for m in _RE_HARM.finditer(note))
    res['crit'] = sum(float(m.group(1)) for m in _RE_CRIT.finditer(note))
    for m in _RE_STYPE.finditer(note):
        k = 'stype:' + m.group(1)
        res['skill'][k] = res['skill'].get(k, 0.0) + _num(m.group(2))
    for m in _RE_SKET.finditer(note):
        k = 'sket:' + m.group(1)
        res['skill'][k] = res['skill'].get(k, 0.0) + _num(m.group(2))
    for m in _RE_SPASS.finditer(note):
        if '%' in m.group(2):
            k = 'spass:' + str(int(m.group(1)))
            res['skill'][k] = res['skill'].get(k, 0.0) + _num(m.group(2))
    for m in _RE_ELUP.finditer(note):
        e = str(int(m.group(1)))
        res['elem'][e] = res['elem'].get(e, 0.0) + float(m.group(2))
    for m in _RE_ELAMP.finditer(note):
        e = str(int(m.group(1)))
        res['elem'][e] = res['elem'].get(e, 0.0) + float(m.group(2))
    return res


def _max_with_mutex(items: list, groups=INNATE_MUTEX_GROUPS) -> float:
    used = set()
    total = 0.0
    for grp in groups:
        g_vals = [v for tag, v in items if tag in grp]
        if g_vals:
            total += max(g_vals)
            used |= grp
    total += sum(v for tag, v in items if tag not in used)
    return total


def actor_innate_cap_rules(table: dict, db_dir=None) -> list:
    """T528（预算稿 v0.16 六.1／九.3）：校验角色自带入池加成（技能／元素每系／终伤 ≤+30%、爆伤 ≤+50%）。"""
    bad = []
    merged = apply_skill_tune(table)
    skills_sr = merged.get('skills', {})
    states_sr = merged.get('states', {})
    db_dir = Path(db_dir) if db_dir else DB_DIR
    has_db = (db_dir / 'Skills.json').is_file() and (db_dir / 'States.json').is_file()
    db_skills = {str(x['id']): x for x in json.loads((db_dir / 'Skills.json').read_text(encoding='utf-8')) if x} if has_db else {}
    db_states = {str(x['id']): x for x in json.loads((db_dir / 'States.json').read_text(encoding='utf-8')) if x} if has_db else {}

    for sid, sp in skills_sr.items():
        if not str(sid).isdigit() or not isinstance(sp, dict) or str(sid) in INNATE_SHARED_ADV | INNATE_GEAR_SKILLS | INNATE_FOE_COPIES:
            continue
        r = _scan_innate_note(_apply_note_edit(str(db_skills.get(str(sid), {}).get('note', '')), sp))
        if r['harm'] > INNATE_CAPS['harm'] + 1e-6:
            bad.append('角色自带入池上限(T528)：skills/%s 终伤 +%.0f%% 超 +30%%' % (sid, r['harm']))
        if r['crit'] > INNATE_CAPS['crit'] + 1e-6:
            bad.append('角色自带入池上限(T528)：skills/%s 爆伤 +%.0f%% 超 +50%%' % (sid, r['crit']))
        for e, v in r['elem'].items():
            if v > INNATE_CAPS['elem'] + 1e-6:
                bad.append('角色自带入池上限(T528)：skills/%s 元素%s +%.0f%% 超 +30%%' % (sid, e, v))
        for k, v in r['skill'].items():
            if v > INNATE_CAPS['skill'] + 1e-6:
                bad.append('角色自带入池上限(T528)：skills/%s 技能伤(%s) +%.0f%% 超 +30%%' % (sid, k, v))

    for stid, sp in states_sr.items():
        if not str(stid).isdigit() or not isinstance(sp, dict):
            continue
        r = _scan_innate_note(_apply_note_edit(str(db_states.get(str(stid), {}).get('note', '')), sp))
        if r['harm'] > INNATE_CAPS['harm'] + 1e-6:
            bad.append('角色自带入池上限(T528)：states/%s 终伤 +%.0f%% 超 +30%%' % (stid, r['harm']))
        if r['crit'] > INNATE_CAPS['crit'] + 1e-6:
            bad.append('角色自带入池上限(T528)：states/%s 爆伤 +%.0f%% 超 +50%%' % (stid, r['crit']))
        for e, v in r['elem'].items():
            if v > INNATE_CAPS['elem'] + 1e-6:
                bad.append('角色自带入池上限(T528)：states/%s 元素%s +%.0f%% 超 +30%%' % (stid, e, v))
        for k, v in r['skill'].items():
            if v > INNATE_CAPS['skill'] + 1e-6:
                bad.append('角色自带入池上限(T528)：states/%s 技能伤(%s) +%.0f%% 超 +30%%' % (stid, k, v))

    if not (has_db and (db_dir / 'Actors.json').is_file() and (db_dir / 'Classes.json').is_file() and (DATA_DIR / 'base_line.json').is_file()):
        return bad

    groups = INNATE_MUTEX_GROUPS
    miss = vegeta_mutex_missing(skills_sr, db_skills)
    if miss:
        bad.append('角色自带入池上限(T528)：贝吉特形态招没移除其余形态（效果 22），形态会叠加：%s' % miss)
    else:
        groups = groups + (frozenset('st:' + x for x in VEGETA_FORM_SKILLS.values()),)
    db_actors = {str(x['id']): x for x in json.loads((db_dir / 'Actors.json').read_text(encoding='utf-8')) if x}
    db_classes = {str(x['id']): x for x in json.loads((db_dir / 'Classes.json').read_text(encoding='utf-8')) if x}
    base_actors = json.loads((DATA_DIR / 'base_line.json').read_text(encoding='utf-8')).get('actors', {})
    actor_skills = {aid: set() for aid in base_actors}
    for aid in base_actors:
        a = db_actors.get(aid)
        if not a:
            continue
        c = db_classes.get(str(a.get('classId', 0)))
        if c:
            for l in c.get('learnings', []):
                actor_skills[aid].add(str(l['skillId']))
        for t in a.get('traits', []):
            if t.get('code') == 43:
                actor_skills[aid].add(str(t['dataId']))
    for sid, sp in skills_sr.items():
        if isinstance(sp, dict) and sp.get('actor') is not None and str(sid) not in INNATE_GEAR_SKILLS:  # actor 只是归属，装备共享招不算他自带
            actor_skills.setdefault(str(sp['actor']), set()).add(str(sid))

    for aid, branch in ((x, g) for x in sorted(base_actors, key=int) for g in (INNATE_BRANCHES if x == INNATE_BRANCH_ACTOR else (0,))):
        if aid in INNATE_DISABLED_ACTORS:
            continue
        harm_src, crit_src = [], []
        elem_src, skill_src = {}, {}
        states_added = set()
        for sid in sorted(actor_skills.get(aid, ()), key=lambda x: int(x) if x.isdigit() else 0):
            if sid in INNATE_REALM_IDS or sid in INNATE_SHARED_ADV or (branch and _other_branch(sid, branch)):
                continue
            base = db_skills.get(sid, {})
            sp = skills_sr.get(sid)
            note = _apply_note_edit(str(base.get('note', '')), sp)
            r = _scan_innate_note(note)
            if r['harm'] > 0:
                harm_src.append(('sk:' + sid, r['harm']))
            if r['crit'] > 0:
                crit_src.append(('sk:' + sid, r['crit']))
            for e, v in r['elem'].items():
                if v > 0:
                    elem_src.setdefault(e, []).append(('sk:' + sid, v))
            for k, v in r['skill'].items():
                if v > 0:
                    skill_src.setdefault(k, []).append(('sk:' + sid, v))
            if base.get('scope', 0) in (0, 7, 8, 9, 10, 11):
                effs = list(base.get('effects', []))
                rem = (sp or {}).get('effects_remove', [])
                if rem:
                    rem_set = {(int(x[0]), int(x[1])) for x in rem if isinstance(x, list) and len(x) >= 2}
                    effs = [e for e in effs if (int(e.get('code', -1)), int(e.get('dataId', -1))) not in rem_set]
                effs.extend((sp or {}).get('effects_add', []))
                for e in effs:
                    if int(e.get('code', 0)) == 21 and int(e.get('dataId', 0)) > 0:
                        states_added.add(str(int(e['dataId'])))
            for ss in (sp or {}).get('self_states', []):
                if isinstance(ss, dict) and ss.get('state'):
                    states_added.add(str(int(ss['state'])))
                elif isinstance(ss, int):
                    states_added.add(str(ss))
            for m in _RE_START_ST.finditer(note):
                states_added.add(str(int(m.group(1))))
            for m in _RE_PUSH_SELF.finditer(note):
                states_added.add(str(int(m.group(1))))
        for stid in sorted(states_added):
            stb = db_states.get(stid, {})
            stsp = states_sr.get(stid)
            r = _scan_innate_note(_apply_note_edit(str(stb.get('note', '')), stsp))
            if r['harm'] > 0:
                harm_src.append(('st:' + stid, r['harm']))
            if r['crit'] > 0:
                crit_src.append(('st:' + stid, r['crit']))
            for e, v in r['elem'].items():
                if v > 0:
                    elem_src.setdefault(e, []).append(('st:' + stid, v))
            for k, v in r['skill'].items():
                if v > 0:
                    skill_src.setdefault(k, []).append(('st:' + stid, v))
        hs = _max_with_mutex(harm_src, groups)
        cs = _max_with_mutex(crit_src, groups)
        if hs > INNATE_CAPS['harm'] + 1e-6:
            bad.append('角色自带入池上限(T528)：actor/%s 合计终伤 +%.0f%% 超 +30%%' % (aid, hs))
        if cs > INNATE_CAPS['crit'] + 1e-6:
            bad.append('角色自带入池上限(T528)：actor/%s 合计爆伤 +%.0f%% 超 +50%%' % (aid, cs))
        for e, lst in elem_src.items():
            es = _max_with_mutex(lst, groups)
            if es > INNATE_CAPS['elem'] + 1e-6:
                bad.append('角色自带入池上限(T528)：actor/%s 元素%s合计 +%.0f%% 超 +30%%' % (aid, e, es))
        st_m = max((_max_with_mutex(lst, groups) for k, lst in skill_src.items() if k.startswith('stype:')), default=0.0)
        sk_m = max((_max_with_mutex(lst, groups) for k, lst in skill_src.items() if k.startswith('sket:')), default=0.0)
        sp_m = max((_max_with_mutex(lst, groups) for k, lst in skill_src.items() if k.startswith('spass:')), default=0.0)
        if st_m + sk_m + sp_m > INNATE_CAPS['skill'] + 1e-6:
            bad.append('角色自带入池上限(T528)：actor/%s 合计技能伤 +%.0f%% 超 +30%%' % (aid, st_m + sk_m + sp_m))
    return bad


_RE_NEED_E = re.compile(r'e(\d+)')
_RE_NEED_GEAR = re.compile(r'(weapon|armor):(\d+)')


def sub_coef_rules(table: dict, db_dir=None) -> list:
    """T642（T628 v1.1 第一节 1.2、第六节第 8 件 (a)）：全体招主副分算的副目标系数 damage.sub_coef（XTianqiSkills.splits）。
    覆盖层全开后：副系数要大于 0、不超过主系数 coef，同 coef 写整数或小于 1 的整数百分比（附则 E），副系数×属性权重同样整数或 1%～99%；
    不能和固定伤害 flat 一起写；招要是敌方全体（行上 scope，没写看原表 Skills.json），别的范围游戏不分主副、写了也不生效。"""
    bad = []
    merged = apply_skill_tune(table)
    db_dir = Path(db_dir) if db_dir else DB_DIR
    db_skills = {}
    if (db_dir / 'Skills.json').is_file():
        db_skills = {str(x['id']): x for x in json.loads((db_dir / 'Skills.json').read_text(encoding='utf-8')) if x}
    for sid, row in merged.get('skills', {}).items():
        if not str(sid).isdigit() or not isinstance(row, dict):
            continue
        d = row.get('damage')
        if not isinstance(d, dict) or 'sub_coef' not in d:
            continue
        sub = d['sub_coef']
        if isinstance(sub, bool) or not isinstance(sub, (int, float)) or not sub > 0:
            bad.append('skills/%s/damage/sub_coef 要是大于 0 的数：%r' % (sid, sub))
            continue
        if 'flat' in d:
            bad.append('skills/%s 固定伤害 flat 不分主副，不能写 sub_coef' % sid)
        if float(sub) > float(d.get('coef', 0)) + 1e-9:
            bad.append('skills/%s/damage/sub_coef=%s 超过主目标系数 coef=%s' % (sid, num_text(sub), num_text(d.get('coef', 0))))
        if not _int_or_pct(float(sub)):
            bad.append('系数不得有小数：skills/%s/damage/sub_coef=%s' % (sid, num_text(sub)))
        else:
            for st, w in d.get('stats', {}).items():
                e = float(sub) * float(w)
                if _int_or_pct(float(w)) and e and not (_int_like(e) or (0.01 - 1e-9 <= e < 1 and _int_like(e, 100))):
                    bad.append('有效副系数（副系数×权重）要整数或不低于 1%% 的整数百分比：skills/%s/damage %s=%s' % (sid, st, num_text(round(e, 6))))
        scope = row.get('scope', db_skills.get(str(sid), {}).get('scope'))
        if scope is not None and int(scope) != 2:
            bad.append('skills/%s 写了 sub_coef，但范围 scope=%s 不是敌方全体（2），游戏不分主副' % (sid, scope))
    return bad


def need_gear_rules(table: dict) -> list:
    """T579：条件「要有」的装备键。"e底号" 按 gear 表里这个底号登记的类别（武器／防具）比，所以底号在表里只能有一类；
    两类都有的要写明 "weapon:底号"／"armor:底号"，写明的要在 gear 表里。"""
    gear = {str(k) for k in table.get('gear', {}) if ':' in str(k)}
    kinds = {}
    for k in gear:
        kind, _, base = k.partition(':')
        kinds.setdefault(base, set()).add(kind)
    abyss = _load_opt('abyss_gear.json') or {}  # T928：深渊货架覆盖表里的件也算登记过
    gear |= {'%s:%s' % (kind, k) for sec, kind in (('weapons', 'weapon'), ('armors', 'armor')) for k in abyss.get(sec, {}) if str(k).isdigit()}
    bad, seen = [], set()

    def walk(v, where):
        if isinstance(v, dict):
            for k, x in v.items():
                walk(k, where)
                walk(x, '%s/%s' % (where, k))
        elif isinstance(v, list):
            for x in v:
                walk(x, where)
        elif isinstance(v, str) and (where, v) not in seen:
            seen.add((where, v))
            m = _RE_NEED_E.fullmatch(v)
            if m and len(kinds.get(m.group(1), ())) != 1:
                bad.append('%s 要有 "%s"：gear 表里底号 %s 有 %s 类，要只有一类，不然写明 "weapon:%s"／"armor:%s"' % (
                    where, v, m.group(1), len(kinds.get(m.group(1), ())), m.group(1), m.group(1)))
            elif _RE_NEED_GEAR.fullmatch(v) and v not in gear:
                bad.append('%s 要有 "%s"：gear 表和 abyss_gear.json 里都没有这件' % (where, v))

    for sec in ('actors', 'skills', 'states', 'shared', 'rules'):
        walk(table.get(sec, {}), sec)
    return bad


# ---- T876：限时状态不许带永久标记 ----
# <Permanent> 的作用不是「不到期」（回合照减、到点照样去掉），而是倒下、复活、recoverAll 不清，净化、驱散、盗形也动不了它，状态窗还写「常驻」。
# 说明写着 N 回合的状态带着它，就会倒下再复活还在、减益解不掉。确实要带的登记在 PERMANENT_TIMED_OK，写清依据。
PERMANENT_NOTE = re.compile(r'(?i)<\s*Permanent\s*>|<\s*永続ステート\s*>')

PERMANENT_TIMED_OK = {
    # 改写表里的：有用才留
    1317: '亲朋好友：队友倒下后要靠身上还留着这个状态，才触发鼬开万花筒（Deselect 效果 → 公共事件 1514），去掉就开不了',
    1833: '恨锁天地·己：放完招自己 1 回合不能动的代价；去掉标记后队友净化能把代价解掉',
    # 原版记录、改写招还在用的：机制要它，或没效果不用动（1045、1311、1316、1839、2035 协调 12-23 定保留）
    1045: '破阵——特殊魅惑：本来就要净化不掉，行动 5 次后自己解除',
    1311: '水晶·修改：跟着「始源之律者」形态走，不单独清',
    1316: '替身术免死：免死，去掉会被提前清掉',
    1839: '恨魂不屈3：每场一次复活链上的一环（1837 → 1838＋1839），去掉会被提前清掉',
    2003: '太极破坏效果：上身扣双防、解除时加回来；倒下清掉不走解除，扣掉的加不回来',
    2010: '查克拉属性提升：上身加双攻、解除时扣回去；倒下清掉不走解除，加的收不回来',
    2035: '整事儿弄景：空状态，没有效果，不用动',
}
PERMANENT_TIMED_PENDING = set()  # 别的分支正在去标记、去没去掉都不算过时的号（1223b 合完 T848 已清空）
# 原版库里没有启封改写招在用的（食物酒水 50～500 回合跨战斗、难度模式被动、怪物与剧情状态等），原样留着；改写招新用到里面某一条、
# 或给它写了改写行，要从这里拿出去重新判断
PERMANENT_TIMED_BASE = frozenset((
    289, 333, 334, 525, 649, 650, 651, 652, 653, 655, 656, 657, 658, 659, 660, 661, 662, 663, 664, 666, 667, 668, 669, 670, 671, 672, 673, 674,
    675, 677, 678, 679, 680, 681, 682, 683, 684, 685, 699, 754, 755, 756, 757, 992, 1068, 1091, 1111, 1113, 1114, 1143, 1144, 1147, 1149, 1224,
    1225, 1228, 1251, 1267, 1268, 1289, 1299, 1349, 1390, 1395, 1462, 1463, 1464, 1465, 1466, 1467, 1469, 1470, 1529, 1666, 1685, 1704, 1706,
    1723, 1728, 1729, 1730, 1732, 1743, 1744, 1745, 1746, 1779, 2025, 2027, 2030, 2048, 2049, 2050, 2300, 2579))


def permanent_timed_rules(rework: dict, books: dict, db_states) -> list:
    """限时（解除时机 1／2）的状态带着 <Permanent> 且没登记的报出来；登记了却已经不带的也报。
    db_states＝原版 States.json（没有转换产物时给 None：只查改写行自己写进去的标记，不查过时登记）。改写行用生效值算（回合、解除时机、备注增删）。"""
    bad = []
    has_db = db_states is not None
    base = {int(x['id']): x for x in (db_states or []) if isinstance(x, dict) and x.get('id')}
    for nid, spec in rework.get('new_states', {}).items():
        if str(nid).isdigit() and isinstance(spec, dict):
            base[int(nid)] = dict(base.get(int(spec.get('from', 0) or 0), {}), id=int(nid))
    rows = {}
    for name, table in (('skill_rework', rework), ('general_books', books)):  # 同 XDB.rec 的先后
        for sid, sp in table.get('states', {}).items():
            if str(sid).isdigit() and isinstance(sp, dict):
                rows.setdefault(int(sid), []).append((name, sp))
    hit = set()
    for sid in sorted(set(base) | set(rows)):
        rec = base.get(sid, {})
        note, auto, name = str(rec.get('note') or ''), int(rec.get('autoRemovalTiming') or 0), str(rec.get('name') or '')
        for _t, sp in rows.get(sid, []):
            note = _apply_note_edit(note, sp)
            auto = int(sp.get('auto', auto))
            name = str(sp.get('name', name))
            if not rec and 'turns' in sp:
                auto = auto or 2  # 没有原版库时，写了回合数就当限时
        if auto not in (1, 2) or PERMANENT_NOTE.search(note) is None:
            continue
        hit.add(sid)
        if sid in PERMANENT_TIMED_OK or (sid in PERMANENT_TIMED_BASE and sid not in rows):
            continue
        where = '／'.join(t for t, _sp in rows.get(sid, [])) or '原版库'
        bad.append('状态 %d「%s」（%s）有回合数却带着 <Permanent>：倒下复活后还在、净化不掉。限时的在改写行 note_remove 里加 "Permanent"；'
                   '确实要带的登记进 PERMANENT_TIMED_OK 写清依据' % (sid, name, where))
    if has_db:
        for sid in sorted((set(PERMANENT_TIMED_OK) - PERMANENT_TIMED_PENDING | PERMANENT_TIMED_BASE) - hit):
            bad.append('状态 %d 已经不是「限时带永久标记」，把它从 PERMANENT_TIMED_OK／BASE 里删掉' % sid)
    return bad


def turns_tick_rules(rework: dict, books: dict, db_states: list) -> list:
    """T899：改写行写了 turns（99 回合以上当整场），解除时机却是 0：引擎不倒数，几回合都等于整场。没有原版库时只查行里写了 auto 0 的。"""
    base = {int(x['id']): x for x in (db_states or []) if isinstance(x, dict) and x.get('id')}
    bad = []
    for name, table in (('skill_rework', rework), ('general_books', books)):
        for sid, sp in table.get('states', {}).items():
            if not str(sid).isdigit() or not isinstance(sp, dict) or int(sp.get('turns', 99)) >= 99 or sp.get('next_strike'):  # next_strike（T952）：下一招用掉，不靠回合倒数
                continue
            frm = (table.get('new_states', {}).get(str(sid)) or {}).get('from', sid)
            rec = base.get(int(frm))
            if int(sp.get('auto', (rec.get('autoRemovalTiming') or 0) if rec else (2 if not base else 0)) or 0) == 0:
                bad.append('%s states/%s「%s」写了 %s 回合，解除时机却是 0，整场不掉：加 "auto": 2（回合末）或 1（行动后）；有意整场的删掉 turns，卡面写「本场」' % (name, sid, sp.get('name', ''), sp['turns']))
    return bad


def check_permanent_timed(_args) -> bool:
    try:
        path = PROJECT / 'modes' / 'xiyou' / 'generated' / 'db' / 'States.json'
        db = json.loads(path.read_text(encoding='utf-8')) if path.is_file() else None
        bad = permanent_timed_rules(_read_table('skill_rework.json'), _read_table('general_books.json'), db)
    except Exception as e:
        bad = ['能读表并跑完全部检查：%s: %s' % (type(e).__name__, e)]
    return _report('skill_rework.json＋general_books.json', '限时状态不带永久标记（T876）', bad)


# T878：行动脚本各段用哪个键改（同 XTianqiSkills.build）。seq 改 whole、target；开头、收尾几段各用自己的键
SEQ_PHASES = {'seq': ('whole', 'target'), 'setup_seq': ('setup',), 'follow_seq': ('follow',), 'finish_seq': ('finish',)}


def seq_phase_rules(table: dict, db_skills=None) -> list:
    """setup_seq／follow_seq／finish_seq 只能 drop_cmd、drop_if、replace_cmd；四个键里按命令名找的改写，在对应段里要真有这条命令（写错段会一声不响地没删掉）。
    db_skills＝原版 Skills.json（没有转换产物时给 None：只查格式）。"""
    bad = []
    base = {int(x['id']): x for x in (db_skills or []) if isinstance(x, dict) and x.get('id')}
    for sid, row in table.get('skills', {}).items():
        if not str(sid).isdigit() or not isinstance(row, dict):
            continue
        seqs = base.get(int(sid), {}).get('yepSeq')
        for key, phases in SEQ_PHASES.items():
            if key not in row:
                continue
            ops = row[key]
            if key != 'seq' and not (isinstance(ops, list) and ops and all(
                    isinstance(o, dict) and str(o.get('match') or '') and (o.get('op') in ('drop_cmd', 'drop_if') or (o.get('op') == 'replace_cmd' and str(o.get('to') or ''))) for o in ops)):
                bad.append('skills/%s %s 要是非空数组，每条 {op: drop_cmd／drop_if, match} 或 {op: replace_cmd, match, to}' % (sid, key))
                continue
            if not isinstance(seqs, dict):
                if key != 'seq' and db_skills is not None and int(sid) in base:
                    bad.append('skills/%s 原版没有行动脚本，%s 改不到东西' % (sid, key))
                continue
            has = {str(c[0]) for ph in phases for c in (seqs.get(ph) or []) if isinstance(c, list) and c}
            for o in ops:
                if key != 'seq' and o.get('op') == 'drop_if' and not any(h.startswith('if ') and str(o.get('match')) in h for h in has):
                    bad.append('skills/%s %s 要删的条件「%s」不在 %s 段里' % (sid, key, o.get('match'), '／'.join(phases)))
                if o.get('op') not in ('drop_cmd', 'replace_cmd'):
                    continue
                name = str(o.get('match') or '')
                if name not in has:
                    real = [ph for ph, cs in seqs.items() if isinstance(cs, list) and any(isinstance(c, list) and c and str(c[0]) == name for c in cs)]
                    bad.append('skills/%s %s 要改的「%s」不在 %s 段里%s' % (sid, key, name, '／'.join(phases), '（在 %s 段，换对应的键）' % '／'.join(real) if real else ''))
                elif o.get('op') == 'replace_cmd':
                    has.add(str(o.get('to') or ''))
    return bad


def check_turns_tick(_args) -> bool:
    try:
        path = PROJECT / 'modes' / 'xiyou' / 'generated' / 'db' / 'States.json'
        db = json.loads(path.read_text(encoding='utf-8')) if path.is_file() else None
        bad = turns_tick_rules(apply_skill_tune(_read_table('skill_rework.json')), _read_table('general_books.json'), db)
    except Exception as e:
        bad = ['能读表并跑完全部检查：%s: %s' % (type(e).__name__, e)]
    return _report('skill_rework.json＋general_books.json', '写了回合数的状态会倒数（T899）', bad)


def check_seq_phase(_args) -> bool:
    try:
        path = PROJECT / 'modes' / 'xiyou' / 'generated' / 'db' / 'Skills.json'
        db = json.loads(path.read_text(encoding='utf-8')) if path.is_file() else None
        bad = _with_tune(lambda t: seq_phase_rules(t, db))(_read_table('skill_rework.json'))
    except Exception as e:
        bad = ['能读表并跑完全部检查：%s: %s' % (type(e).__name__, e)]
    return _report('skill_rework.json', '行动脚本改写落在对的段（T878）', bad)


# T899：动作脚本、效果带的公共事件挂的状态，效果表和卡面都没写就报。内部标记、另有实现的进白名单，写理由
SEQ_KEY_OF = {ph: k for k, phs in SEQ_PHASES.items() for ph in phs}
SEQ_ADD = re.compile(r'(?i)^add[ _]state (\d+(?:\s*,\s*\d+)*)')
SEQ_WHITE = Path(__file__).with_name('动作脚本挂状态白名单.json')


def seq_after(cmds: list, ops: list) -> list:
    """四个改写键生效后剩下的命令 [(命令, 所在条件)]；只算删命令、换命令、删条件块（别的操作只动段数）。同 XTianqiSkills._seq_edit。"""
    cmds = [list(c) for c in cmds if isinstance(c, list) and c]
    for o in ops or []:
        op, mt = o.get('op'), str(o.get('match') or '')
        if op == 'drop_cmd':
            cmds = [c for c in cmds if str(c[0]) != mt]
        elif op == 'replace_cmd':
            cmds = [[str(o.get('to') or '')] + c[1:] if str(c[0]) == mt else c for c in cmds]
        elif op in ('drop_if', 'if_to_effects'):
            out, i = [], 0
            while i < len(cmds):
                if str(cmds[i][0]).startswith('if ') and mt in str(cmds[i][0]):
                    depth, i = 1, i + 1
                    while i < len(cmds) and depth:
                        depth += str(cmds[i][0]).startswith('if ') - (str(cmds[i][0]) == 'end')
                        i += 1
                    continue
                out.append(cmds[i])
                i += 1
            cmds = out
    res, conds = [], []
    for c in cmds:
        low = str(c[0]).strip().lower()
        if low.startswith('if '):
            conds.append(str(c[0])[3:])
        elif low == 'end':
            conds = conds[:-1]
        else:
            res.append((str(c[0]), ' '.join(conds)))
    return res


def event_drops() -> dict:
    """XTianqiOldSkills.DROP：启封从公共事件里删掉的命令 {事件: [[代码, 状态号]…]}"""
    src = (PROJECT / 'modes' / 'xiyou' / 'core' / 'tianqi_old_skills.gd').read_text(encoding='utf-8')
    m = re.search(r'^const DROP := (\{.*\})$', src, re.M)
    return ast.literal_eval(m.group(1)) if m else {}


def seq_state_hits(table: dict, db_skills: list, states: dict, ces: dict, drops: dict) -> list:
    """[(技能号, 状态号, 从哪来)]：改写表里的招实际会挂、但效果表和卡面都没写的状态。卡面＝本招，或条件里点名的那个被动写了状态名"""
    base = {int(x['id']): x for x in db_skills if isinstance(x, dict) and x.get('id')}
    out = []
    rows = table.get('skills', {})
    for sid, row in rows.items():
        if not str(sid).isdigit() or not isinstance(row, dict):
            continue
        frm = table.get('new_skills', {}).get(str(sid), {})
        db = base.get(int(sid)) or base.get(int(frm.get('from', 0) if isinstance(frm, dict) else 0))
        if not db:
            continue
        cut = {(int(e[0]), int(e[1])) for e in row.get('effects_remove', [])}
        eff = [(int(e.get('code', 0)), int(e.get('dataId', 0))) for e in db.get('effects', []) + row.get('effects_add', [])]
        eff = [e for e in eff if e not in cut]
        written = {d for c, d in eff if c == 21}
        got = []
        for ph, cmds in (db.get('yepSeq') or {}).items():
            for cmd, cond in seq_after(cmds if isinstance(cmds, list) else [], row.get(SEQ_KEY_OF.get(ph, ''), [])):
                m = SEQ_ADD.match(cmd)
                got += [(int(n), '动作脚本 %s 段' % ph, re.findall(r'\d+', cond)) for n in (re.findall(r'\d+', m.group(1)) if m else [])]
        for c, cid in eff:
            if c != 44:
                continue
            need = []
            for cmd in ces.get(cid, {}).get('list', []):
                p, code = cmd.get('parameters', []), int(cmd.get('code', 0))
                if code == 111 and len(p) > 3 and p[0] == 4 and p[2] == 3:
                    need.append(str(p[3]))
                st = p[3] if code == 313 and p[2] == 0 else (p[2] if code == 333 and p[1] == 0 else None)
                if st is not None and not any(d[0] == code and d[1] in (-1, st) for d in drops.get(cid, [])):
                    got.append((int(st), '公共事件 %d' % cid, list(need)))
        for st, src, need in got:
            if st in written:
                continue
            cards = ' '.join(' '.join(map(str, (rows.get(k) or {}).get('desc', []))) for k in [str(sid)] + need)
            name = re.sub(r'^破阵[—\-]+', '', str((table.get('states', {}).get(str(st)) or {}).get('name') or states.get(st, {}).get('name') or '')).strip()
            if (name and name in cards) or (int(sid), st, src) in out:
                continue
            out.append((int(sid), st, src))
    return out


def seq_state_rules(table: dict, db_skills: list, states: dict, ces: dict, drops: dict, white: dict) -> list:
    bad = []
    ws, wk = white.get('states', {}), white.get('skills', {})
    for k, v in list(ws.items()) + [('%s/%s' % (a, b), r) for a, d in wk.items() for b, r in d.items()]:
        if not str(v or '').strip():
            bad.append('白名单 %s 没写理由' % k)
    hits = seq_state_hits(table, db_skills, states, ces, drops)
    for sid, st, src in hits:
        if str(st) in ws or str(st) in wk.get(str(sid), {}):
            continue
        bad.append('skills/%s「%s」%s挂了状态 %s「%s」，效果表和卡面都没写：删掉、补卡面，或进 %s 写理由' % (
            sid, (table['skills'].get(str(sid)) or {}).get('name', ''), src, st, states.get(st, {}).get('name', ''), SEQ_WHITE.name))
    live = {(str(a), str(b)) for a, b, _ in hits}
    for a, d in wk.items():
        bad += ['白名单 skills/%s 的状态 %s 已经不挂了，删掉这行' % (a, b) for b in d if (str(a), str(b)) not in live]
    bad += ['白名单 states/%s 已经没有招挂它，删掉这行' % b for b in ws if b not in {y for _, y in live}]
    return bad


def check_seq_states(_args) -> bool:
    try:
        db = PROJECT / 'modes' / 'xiyou' / 'generated' / 'db'
        if not (db / 'Skills.json').is_file():
            return _report('skill_rework.json', '动作脚本挂的状态都有出处（T899；没有转换产物，跳过）', [])
        load = lambda n: json.loads((db / (n + '.json')).read_text(encoding='utf-8'))
        by = lambda rows: {int(x['id']): x for x in rows if isinstance(x, dict) and x.get('id')}
        bad = seq_state_rules(apply_skill_tune(_read_table('skill_rework.json')), load('Skills'), by(load('States')), by(load('CommonEvents')),
                              event_drops(), json.loads(SEQ_WHITE.read_text(encoding='utf-8')))
    except Exception as e:
        bad = ['能读表并跑完全部检查：%s: %s' % (type(e).__name__, e)]
    return _report('skill_rework.json', '动作脚本挂的状态都有出处（T899）', bad)


# T895：被动类别的技能不能在战斗里主动放（启封徐凤年剑一～剑八改了类别没封场合，自动战斗放出 1 万亿）。
# 下面三条是原版就用「点一下」开选择框／变身的功能键，照旧
PASSIVE_ACTIVE_OK = {2504: '五行移位', 5883: '重生之流派选择系统', 10538: '完全形态*虚白'}
PASSIVE_STYPE = 4


def passive_castable_rules(table: dict, skills_db=None) -> list:
    """技能改写 kind＝被动，或技能类型＝被动的技能，改写后场合不能是 0（总是）／1（战斗中）。要读 generated/db/Skills.json，不在时只查改写行自己写了场合的。"""
    if skills_db is None:
        try:
            rows = json.loads((DB_DIR / 'Skills.json').read_text(encoding='utf-8'))
        except (OSError, ValueError):
            rows = []
        skills_db = {r['id']: r for r in rows if r}
    sk = table.get('skills', {})
    new = table.get('new_skills', {})
    bad = []
    for sid in sorted(set(skills_db) | {int(k) for k in sk if k.isdigit()} | {int(k) for k in new if k.isdigit()}):
        row = sk.get(str(sid)) or {}
        base = skills_db.get(sid) or skills_db.get((new.get(str(sid)) or {}).get('from')) or {}
        fields = row.get('fields') or {}
        occ = fields.get('occasion', base.get('occasion'))
        stype = fields.get('stypeId', base.get('stypeId'))
        if occ in (0, 1) and (row.get('kind') == '被动' or stype == PASSIVE_STYPE) and sid not in PASSIVE_ACTIVE_OK:
            bad.append('skills/%d %s 是被动却能在战斗里主动放：改写行加 "fields": {"occasion": 3}' % (sid, row.get('name') or base.get('name', '')))
    return bad


def check_skill_rework(_args) -> bool:
    path = DATA_DIR / 'skill_rework.json'
    if not path.is_file():
        print('跳过：没有 skill_rework.json')
        return True
    try:
        table = _read_table('skill_rework.json')
        bad = rework_field_rules(table) + _with_tune(skill_rework_rules)(table) + super_roster_rules(table, _read_table('six_dim.json')) + coef_integer_rules(table) + forced_copy_rules(table) + actor_innate_cap_rules(table) + need_gear_rules(table) + sub_coef_rules(table) + _with_tune(passive_castable_rules)(table)
    except Exception as e:
        bad = ['能读表并跑完全部检查：%s: %s' % (type(e).__name__, e)]
    return _report('skill_rework.json', '规则自检', bad)


def elements_table_rules(table: dict) -> list:
    bad = []
    base = table.get('base_elements', [])
    higher = table.get('higher_elements', [])
    if sorted(base) != [2, 3, 4, 5, 6, 7, 8, 9, 14, 15]:
        bad.append('base_elements 应为 10 个基础属性 [2..9, 14, 15]：%s' % (base,))
    if sorted(higher) != [11, 12, 13]:
        bad.append('higher_elements 应为 [11, 12, 13]：%s' % (higher,))
    rules = table.get('deck_rules', {})
    n_base = len(base)
    if int(rules.get('total_floors', 0)) != 33:
        bad.append('total_floors 应为 33')
    if int(rules.get('per_element_weak', 0)) * n_base != int(rules.get('double_floors', 0)) * 2 + int(rules.get('single_floors', 0)):
        bad.append('弱点总量与双单层分布不匹配')
    if int(rules.get('per_element_resist', 0)) * n_base != int(rules.get('double_floors', 0)) * 2 + int(rules.get('single_floors', 0)):
        bad.append('抗性总量与双单层分布不匹配')
    if int(rules.get('immune_min_floor', 0)) != 6:
        bad.append('immune_min_floor 应为 6（1~5 层无免疫）')
    cb = table.get('conversion_books', {})
    hd = cb.get('higher_drop')
    if not isinstance(hd, dict):
        bad.append('conversion_books.higher_drop 应为对象')
    else:
        mf = hd.get('min_floor')
        if isinstance(mf, bool) or not isinstance(mf, int) or not (1 <= mf <= 33):
            bad.append('conversion_books.higher_drop.min_floor 应为 1～33 的整数：%r' % (mf,))
        ch = hd.get('chances')
        allowed = cb.get('higher_drop_difficulties', [])
        if not isinstance(ch, dict) or not ch:
            bad.append('conversion_books.higher_drop.chances 应为非空字典')
        else:
            if not isinstance(allowed, list) or set(ch.keys()) != set(allowed):
                bad.append('conversion_books.higher_drop.chances 键应与 higher_drop_difficulties 一致：%r vs %r' % (sorted(ch), allowed))
            for dk, dv in ch.items():
                if dk not in DIFF_NAMES:
                    bad.append('conversion_books.higher_drop.chances 含未知难度：%r' % (dk,))
                if isinstance(dv, bool) or not isinstance(dv, (int, float)) or not (0 < dv <= 1):
                    bad.append('conversion_books.higher_drop.chances[%s] 应在 (0, 1]：%r' % (dk, dv))
    bad.extend(element_effects_rules(table))
    return bad


EFFECT_KEYS = {'burn', 'slow', 'shatter', 'paralyze', 'parasite', 'arcane', 'holy', 'veil', 'soak', 'gust'}
EFFECT_CATEGORIES = {'dot', 'debuff', 'stop', 'buff'}


def element_effects_rules(table: dict) -> list:
    """T480 元素独特效果（设计稿 元素独特效果 v0.3 第 6 节）：element_effects／effect_tiers／effect_tier_of／effect_rules／effect_immunity／effect_merge。
    表里没有 element_effects 时整段不查（旧表）。"""
    bad = []
    eff = table.get('element_effects')
    if eff is None:
        return bad
    base = sorted(int(x) for x in table.get('base_elements', []))
    if not isinstance(eff, dict) or sorted(int(k) for k in eff) != base:
        return ['element_effects 应恰好覆盖基础十系：%r' % (sorted(eff) if isinstance(eff, dict) else eff,)]
    keys = set()
    for k, v in eff.items():
        key = v.get('key')
        keys.add(key)
        if key not in EFFECT_KEYS:
            bad.append('element_effects[%s].key 不认识：%r' % (k, key))
        if v.get('category') not in EFFECT_CATEGORIES:
            bad.append('element_effects[%s].category 应为 %s 之一' % (k, sorted(EFFECT_CATEGORIES)))
        if v.get('category') != 'stop' and not (isinstance(v.get('turns'), int) and 1 <= v['turns'] <= 5):
            bad.append('element_effects[%s].turns 应为 1～5 的整数' % k)
        if 'value' in v and not (isinstance(v['value'], (int, float)) and 0 < v['value'] < 1):
            bad.append('element_effects[%s].value 应在 (0, 1)' % k)
        boss = v.get('boss', {})
        if 'turns' in boss and not (isinstance(boss['turns'], int) and 1 <= boss['turns'] <= 5):
            bad.append('element_effects[%s].boss.turns 应为 1～5 的整数' % k)
        if 'chance' in boss:  # T516：首领档单列几率，直接替代「档几率 × boss_chance_rate」
            c = boss['chance']
            if not (isinstance(c, (int, float)) and not isinstance(c, bool) and 0 <= c <= 1 and abs(c * 100 - round(c * 100)) < 1e-9):
                bad.append('element_effects[%s].boss.chance 应为 [0, 1] 内的整数百分比：%r' % (k, c))
            if not (isinstance(boss.get('chance_source'), str) and boss['chance_source']):
                bad.append('element_effects[%s].boss.chance 要带 chance_source 写来源' % k)
    if len(keys) != len(eff):
        bad.append('element_effects 的 key 有重复')
    tiers = table.get('effect_tiers', {})
    for name, t in tiers.items():
        c = t.get('chance')
        if not (isinstance(c, (int, float)) and 0 <= c <= 1):
            bad.append('effect_tiers[%s].chance 应在 [0, 1]' % name)
    tier_of = table.get('effect_tier_of', {})
    if sorted(int(k) for k in tier_of) != base or any(v not in tiers for v in tier_of.values()):
        bad.append('effect_tier_of 应给基础十系每系一个 effect_tiers 里有的档')
    rules = table.get('effect_rules', {})
    for name in ('cooldown', 'boss_cooldown', 'stun_shared_cooldown', 'freeze_per_battle', 'freeze_on_slow_count', 'holy_boss_per_battle'):
        if not (isinstance(rules.get(name), int) and rules[name] >= 0):
            bad.append('effect_rules.%s 应为非负整数' % name)
    for name in ('boss_chance_rate', 'dot_tick_cap'):
        if not (isinstance(rules.get(name), (int, float)) and 0 <= rules[name] <= 1):
            bad.append('effect_rules.%s 应在 [0, 1]' % name)
    rt = rules.get('resist_through')  # T891：元素抗性折挂上几率的上下限
    if not (isinstance(rt, dict) and set(rt) == {'min', 'max'}
            and all(isinstance(x, (int, float)) and not isinstance(x, bool) for x in rt.values()) and 0 <= rt['min'] <= rt['max'] <= 1):
        bad.append('effect_rules.resist_through 应为 {min, max}，0 ≤ min ≤ max ≤ 1：%r' % (rt,))
    for k, v in table.get('effect_immunity', {}).items():
        if int(k) not in base or int(k) == 8:
            bad.append('effect_immunity 键应为神圣以外的基础十系：%s' % k)
        for c in v.get('constitution', []):
            if c not in base:
                bad.append('effect_immunity[%s].constitution 含基础十系以外的元素号：%r' % (k, c))
        for c in v.get('boost', {}):
            if int(c) not in base:
                bad.append('effect_immunity[%s].boost 含基础十系以外的元素号：%r' % (k, c))
        for r in v.get('race', []):
            if not (isinstance(r, int) and 1 <= r <= 15):
                bad.append('effect_immunity[%s].race 种族号应为 1～15：%r' % (k, r))
    seen_old = set()
    for k, v in table.get('old_state_elements', {}).items():  # T891：旧状态归系
        if int(k) not in base or not isinstance(v, list) or not all(isinstance(x, int) and not isinstance(x, bool) and x > 1 for x in v):
            bad.append('old_state_elements[%s] 应为基础十系 → 状态号列表' % k)
            continue
        if seen_old & set(v):
            bad.append('old_state_elements 同一个状态归了两系：%r' % sorted(seen_old & set(v)))
        seen_old |= set(v)
    for k, v in table.get('effect_merge', {}).items():
        if int(k) not in base or not isinstance(v, list) or not all(isinstance(x, str) and x for x in v):
            bad.append('effect_merge[%s] 应为基础十系 → BuffType 名列表' % k)
    ha = table.get('holy_ally')  # T480 R2：哪些己方技算神圣（by_nature＋skills 白名单＋exclude 排除）
    if ha is not None:
        if not isinstance(ha, dict):
            bad.append('holy_ally 应为对象')
        else:
            if not isinstance(ha.get('by_nature', True), bool):
                bad.append('holy_ally.by_nature 应为布尔')
            for key in ('skills', 'exclude'):
                ids = ha.get(key, [])
                if not isinstance(ids, list) or not all(isinstance(x, int) and not isinstance(x, bool) and x > 0 for x in ids):
                    bad.append('holy_ally.%s 应为正整数技能号列表：%r' % (key, ids))
            if isinstance(ha.get('skills'), list) and isinstance(ha.get('exclude'), list):
                both = set(ha['skills']) & set(ha['exclude'])
                if both:
                    bad.append('holy_ally 的 skills 与 exclude 重叠：%r' % sorted(both))
    er = table.get('enemy_effect_rules')  # T485 B2：敌方施效预算与软替换
    if not isinstance(er, dict):
        bad.append('enemy_effect_rules 应为对象')
    else:
        bc = er.get('base_chance')
        if isinstance(bc, bool) or not isinstance(bc, (int, float)) or not (0 <= bc <= 1):
            bad.append('enemy_effect_rules.base_chance 应在 [0, 1]')
        for name in ('boss_per_action_cap', 'elite_stun_per_battle'):
            v = er.get(name)
            if isinstance(v, bool) or not isinstance(v, int) or v < 1:
                bad.append('enemy_effect_rules.%s 应为正整数' % name)
        if not isinstance(er.get('stun_soft_replace'), bool):
            bad.append('enemy_effect_rules.stun_soft_replace 应为布尔')
    return bad


def check_elements_table(_args) -> bool:
    path = DATA_DIR / 'elements_table.json'
    if not path.is_file():
        print('跳过：没有 elements_table.json')
        return True
    try:
        bad = elements_table_rules(json.loads(path.read_text(encoding='utf-8')))
    except Exception as e:
        bad = ['能读表并跑完全部检查：%s: %s' % (type(e).__name__, e)]
    return _report('elements_table.json', '规则自检', bad)


def enemy_nature_rules(table: dict, elements: dict, enemy_ids=None) -> list:
    """enemy_nature.json（T479，天启篇敌人自然体质）：号、元素号、来源、守层者／鸿钧／骑士对 elements_table。"""
    bad = []
    base = set(elements.get('base_elements', []))
    srcs = {'guardian', 'hongjun', 'keyword', 'race', 'manual', 'none', 'keyword+race'}
    take = table.get('guardian_take')
    if take not in (1, 2):
        bad.append('guardian_take 应为 1 或 2：%r' % (take,))
    cons = elements.get('guardian_constitutions', {})
    for k, e in (table.get('enemies') or {}).items():
        if not str(k).isdigit():
            bad.append('敌人号不是整数：%r' % (k,))
            continue
        if enemy_ids is not None and int(k) not in enemy_ids:
            bad.append('%s 号不在 Enemies.json' % k)
        nat = e.get('natures')
        if not isinstance(nat, list) or not 1 <= len(nat) <= 2 or len(set(nat)) != len(nat):
            bad.append('%s 号 natures 应为 1～2 个不重复元素号（没体质的不写条目）：%r' % (k, nat))
            continue
        if any(n not in base for n in nat):
            bad.append('%s 号 natures 含基础十系以外的元素号：%r' % (k, nat))
        if e.get('src') not in srcs:
            bad.append('%s 号 src 不认识：%r' % (k, e.get('src')))
        if e.get('src') == 'manual' and not e.get('verdict'):
            bad.append('%s 号 src=manual 要有 verdict' % k)
        if e.get('src') == 'guardian':
            f = e.get('floor')
            if not isinstance(f, int) or not 1 <= f <= 33:
                bad.append('%s 号守层者 floor 应为 1～33：%r' % (k, f))
            elif nat != [x for x in cons.get(str(f), [])[:take or 2] if x in base]:
                bad.append('%s 号守层者体质 %r 与 guardian_constitutions 第 %d 层前 %s 个 %r 不一致' % (k, nat, f, take, cons.get(str(f))))
    sp = table.get('special') or {}
    if (sp.get('hongjun') or {}).get('natures') != elements.get('fixed_entries', {}).get('hongjun', {}).get('constitutions'):
        bad.append('special.hongjun 与 elements_table.fixed_entries.hongjun.constitutions 不一致')
    if (sp.get('knight') or {}).get('natures') != []:
        bad.append('special.knight 应硬留空（4.3）')
    return bad


def check_enemy_nature(_args) -> bool:
    path = DATA_DIR / 'enemy_nature.json'
    if not path.is_file():
        print('跳过：没有 enemy_nature.json')
        return True
    try:
        elements = json.loads((DATA_DIR / 'elements_table.json').read_text(encoding='utf-8'))
        ids = None
        db = PROJECT / 'modes' / 'xiyou' / 'generated' / 'db' / 'Enemies.json'
        if db.is_file():  # 云端没有转换产物时跳过号核对
            ids = {x['id'] for x in json.loads(db.read_text(encoding='utf-8')) if x}
        bad = enemy_nature_rules(json.loads(path.read_text(encoding='utf-8')), elements, ids)
    except Exception as e:
        bad = ['能读表并跑完全部检查：%s: %s' % (type(e).__name__, e)]
    return _report('enemy_nature.json', '规则自检', bad)


ACTOR_NATURE_NOT_USED = {172, 180}  # 宿傩、五条悟：Kyo 11-22 暂不用，不进我方体质表（T484 返修 R2）


def actor_nature_rules(table: dict, elements: dict, usable_ids=None) -> list:
    """actor_nature.json（T484，天启篇我方自然体质，设计稿 4.4）：每个可用角色一行，natures 空或 1 个基础十系，且与得票规则对得上。"""
    bad = []
    base = set(elements.get('base_elements', []))
    higher = set(elements.get('higher_elements', []))
    srcs = {'majority', 'tie_first', 'neutral', 'higher', 'no_attack', 'manual'}
    rows = table.get('actors') or {}
    for i in sorted(ACTOR_NATURE_NOT_USED):
        if str(i) in rows:
            bad.append('%d 号按 Kyo 11-22 不用，不该有体质行' % i)
    if usable_ids is not None:
        usable_ids = set(usable_ids) - ACTOR_NATURE_NOT_USED
        miss = sorted(i for i in usable_ids if str(i) not in rows)
        extra = sorted(int(k) for k in rows if str(k).isdigit() and int(k) not in usable_ids)
        if miss:
            bad.append('可用角色缺行：%s' % miss)
        if extra:
            bad.append('表里有不可用角色的行：%s' % extra)
    for k, e in rows.items():
        if not str(k).isdigit():
            bad.append('角色号不是整数：%r' % (k,))
            continue
        nat = e.get('natures')
        if not isinstance(nat, list) or len(nat) > 1 or len(set(nat)) != len(nat):
            bad.append('%s 号 natures 应为空或 1 个元素号：%r' % (k, nat))
            continue
        if any(n not in base for n in nat):
            bad.append('%s 号 natures 含基础十系以外的元素号：%r' % (k, nat))
        src = e.get('src')
        if src not in srcs:
            bad.append('%s 号 src 不认识：%r' % (k, src))
            continue
        if src == 'manual':
            if not e.get('verdict'):
                bad.append('%s 号 src=manual 要有 verdict' % k)
            continue
        if e.get('basis') not in ('card', 'original'):
            bad.append('%s 号 basis 应为 card 或 original：%r' % (k, e.get('basis')))
        votes = {int(a): b for a, b in (e.get('votes') or {}).items()}
        if not votes:
            if src != 'no_attack' or nat:
                bad.append('%s 号没有得票却不是 no_attack 空体质' % k)
            continue
        # 口径（设计稿字面）：只在基础十系元素招里数多数，无属性、高等三系只作证据不参与比票
        bv = {a: b for a, b in votes.items() if a in base}
        if not bv:
            want_src = 'higher' if any(a in higher for a in votes) else 'neutral'
            if nat or src != want_src:
                bad.append('%s 号没有基础十系招，应无体质且 src=%s：%r／%r' % (k, want_src, nat, src))
            continue
        top = max(bv.values())
        tied = sorted(a for a in bv if bv[a] == top)
        if sorted(e.get('tie') or []) != (tied if len(tied) > 1 else []):
            bad.append('%s 号 tie %r 与基础十系得票并列项 %r 不一致' % (k, e.get('tie'), tied))
        if len(tied) == 1:
            if nat != tied or src != 'majority':
                bad.append('%s 号基础十系得票唯一最高 %d，体质应为 %r、src=majority：表里是 %r／%r' % (k, tied[0], tied, nat, src))
        else:
            # 并列时赢家取决于技能号，表里不存技能号，只要求结果在并列项里
            if src != 'tie_first' or len(nat) != 1 or nat[0] not in tied:
                bad.append('%s 号基础十系并列最高 %r，应 src=tie_first 且体质在并列项里：%r／%r' % (k, tied, nat, src))
    return bad


def check_actor_nature(_args) -> bool:
    path = DATA_DIR / 'actor_nature.json'
    if not path.is_file():
        print('跳过：没有 actor_nature.json')
        return True
    try:
        elements = json.loads((DATA_DIR / 'elements_table.json').read_text(encoding='utf-8'))
        rework = _read_table('skill_rework.json')
        usable = None
        db = PROJECT / 'modes' / 'xiyou' / 'generated' / 'db' / 'Actors.json'
        gd = PROJECT / 'modes' / 'xiyou' / 'core' / 'imported_balance.gd'
        if db.is_file() and gd.is_file():  # 云端没有转换产物时跳过「每个可用角色都有一行」
            gt = gd.read_text(encoding='utf-8')
            dis = set(json.loads(re.search(r'^const DISABLED_ACTORS\s*:?=\s*(\[[^\]]*\])', gt, re.M).group(1)))
            dis -= {int(x) for x in re.findall(r'^const (?:CANGLONG|XUFENG)\s*:?=\s*(\d+)', gt, re.M)}
            closed = set(rework['tiers'].get('不开放', []))
            usable = {x['id'] for x in json.loads(db.read_text(encoding='utf-8')) if x and str(x.get('name', '')).strip() and x['id'] not in closed and x['id'] not in dis}
        bad = actor_nature_rules(json.loads(path.read_text(encoding='utf-8')), elements, usable)
    except Exception as e:
        bad = ['能读表并跑完全部检查：%s: %s' % (type(e).__name__, e)]
    return _report('actor_nature.json', '规则自检', bad)


# ---- 第三批：reforge／alien_gear／abyss_shelves／qiyin_equip／qiyin_show／qiyin_dragon_run（cc/pro-tianqi-datacheck3）----
# 只查代码真读的字段（读表的模块写在各函数说明里）；字段缺了不查，不认识的键不报错。
# 跨表引用的那张表不在就跳过那一项（例如没有 qiyin_gear.json 就不查部位、武器类型对不对得上）。

TIANQI_AFFIX_ROLL_GD = PROJECT / 'modes' / 'xiyou' / 'core' / 'tianqi_affix_roll.gd'
HEX_COLOR_RE = re.compile(r'^#[0-9A-Fa-f]{6}$')
RM_PARAMS = 8  # RPG Maker 八项能力值


def quality_keys(path: Path = None) -> list:
    """从 core/tianqi_affix_roll.gd 的 QUALITY_KEYS 取七档品质键（只读）。"""
    text = Path(path or TIANQI_AFFIX_ROLL_GD).read_text(encoding='utf-8')
    m = re.search(r'const QUALITY_KEYS\s*:?=\s*\[([^\]]*)\]', text)
    if not m:
        raise ValueError('tianqi_affix_roll.gd 里找不到 QUALITY_KEYS')
    return re.findall(r'"([^"]*)"', m.group(1))


# T568：这两张表里的角色名写成「{角色号}」，游戏读表时按 actor_names.json 展开；校验规则查的是展开后的文字。
ACTOR_REF_TABLES = ('skill_rework.json', 'actor_notes.json')
ACTOR_REF = re.compile(r'(?<!\$)\{(\d+)\}')  # 前面带 $ 的是 note_sub 正则回填
# 和某个新名同字、但不是在指这个角色的原字（T562 改名前就这么写：原版技能／状态／装备名、故事里的普通词）：改名时不跟着变
ACTOR_REF_LITERALS = {
    'skill_rework.json': {
        'skills/7095/name': '头柱',
        **{'%sskills/%d/desc/1' % (pre, sid): '椰羊' for pre in ('', 'tune/D200/') for sid in range(7222, 7227)},
        'skills/7235/name': '椰羊', 'gear/armor:4554/name': '椰羊', 'gear/armor:4554/desc/0': '椰羊',
        'skills/9967/name': '钢琴卡', 'tune/T1022/gear/armor:138/desc/0': '钢琴卡', 'states/1539/name': '不摇碧莲',
    },
    'actor_notes.json': {
        'actors/96/story': '人鱼歌姬', 'actors/120/story': '护士长', 'actors/142/story': '半边天', 'actors/154/story': '菠萝包',
    },
}


def expand_actor_refs(value, names: dict):
    if isinstance(value, dict):
        return {k: expand_actor_refs(v, names) for k, v in value.items()}
    if isinstance(value, list):
        return [expand_actor_refs(v, names) for v in value]
    if isinstance(value, str):
        return ACTOR_REF.sub(lambda m: names.get(m.group(1), m.group(0)), value)
    return value


def _read_table(fname: str):
    table = json.loads((DATA_DIR / fname).read_text(encoding='utf-8'))
    if fname in ACTOR_REF_TABLES:
        table = expand_actor_refs(table, (_load_opt('actor_names.json') or {}).get('names', {}))
    return table


def _load_opt(fname: str):
    return _read_table(fname) if (DATA_DIR / fname).is_file() else None


def actor_ref_rules(names: dict, fname: str, raw) -> list:
    """T568：对没展开的原表查——角色名一律写 {角色号}（写死新名的话 Kyo 改名时它不跟着变），引用的号要在命名表里。
    _ 开头的注释键不查；ACTOR_REF_LITERALS 登记的同字原文除外。返回 (说明, 违例值)。"""
    bad = []
    literals = ACTOR_REF_LITERALS.get(fname, {})
    order = sorted(names.items(), key=lambda kv: -len(kv[1]))

    def walk(x, path):
        if isinstance(x, dict):
            for k, v in x.items():
                if not str(k).startswith('_'):
                    walk(v, '%s/%s' % (path, k) if path else str(k))
        elif isinstance(x, list):
            for i, v in enumerate(x):
                walk(v, '%s/%d' % (path, i))
        elif isinstance(x, str):
            for ref in ACTOR_REF.findall(x):
                if ref not in names:
                    bad.append(('%s %s 引用了命名表里没有的角色号 {%s}' % (fname, path, ref), x[:60]))
            rest = x.replace(literals[path], '') if path in literals else x
            for aid, name in order:
                if name in rest:
                    bad.append(('%s %s 写死了角色名「%s」，改成 {%s}' % (fname, path, name, aid), x[:60]))
                    rest = rest.replace(name, '')

    walk(raw, '')
    return bad


def check_actor_refs(_args) -> bool:
    names = (_load_opt('actor_names.json') or {}).get('names', {})
    ok = True
    for fname in ACTOR_REF_TABLES:
        ok = _run_table(fname, lambda _t, f=fname: actor_ref_rules(
            names, f, json.loads((DATA_DIR / f).read_text(encoding='utf-8')))) and ok
    return ok


def _is_int(v) -> bool:
    return isinstance(v, int) and not isinstance(v, bool)


def _checker():
    bad = []

    def check(name, ok, detail=''):
        if not ok:
            bad.append('%s：%s' % (name, detail))
    return bad, check


def _run_table(fname: str, rules) -> bool:
    """表不在就跳过；读坏、缺键也算失败。rules(table) 返回失败说明列表。"""
    if not (DATA_DIR / fname).is_file():
        print('跳过：没有 %s' % fname)
        return True
    try:
        bad = rules(_read_table(fname))
    except Exception as e:
        bad = ['能读表并跑完全部检查：%s: %s' % (type(e).__name__, e)]
    return _report(fname, '规则自检', bad)


def affix_tier_ids(affix: dict) -> list:
    return [t.get('tier') for t in affix.get('tiers', []) if isinstance(t, dict)]


def affix_layer_keys(affix: dict) -> list:
    return [l.get('key') for l in affix.get('layers', []) if isinstance(l, dict)]


# reforge.json：XTianqiReforge（costs 按词条的阶取、超出取最后一档；allow_perfect、allow_rare 开关）

def reforge_rules(table: dict, affix: dict = None) -> list:
    bad, check = _checker()
    if 'costs' in table:
        c = table['costs']
        check('costs 是非空列表', isinstance(c, list) and c, c)
        if isinstance(c, list) and c:
            check('costs 都是非负整数', all(_is_int(x) and x >= 0 for x in c), c)
            if all(_is_int(x) for x in c):
                check('costs 随阶不降', all(c[i] <= c[i + 1] for i in range(len(c) - 1)), c)
            if affix is not None and affix_tier_ids(affix):
                n = len(affix_tier_ids(affix))
                check('costs 档数不超过 affix_table 的阶数 %d' % n, len(c) <= n, len(c))
    for k in ('allow_perfect', 'allow_rare'):
        if k in table:
            check('%s 是布尔' % k, isinstance(table[k], bool), table[k])
    return bad


# T772（D339）：品质 → 随机词条数、特效上限、传说上限、武器吸取次数
AFFIX_SLOTS = {'putong': (1, 0, 0, 0), 'youxiu': (2, 0, 0, 0), 'jingliang': (3, 0, 0, 0), 'shishi': (4, 2, 0, 0),
               'chuanshuo': (5, 2, 0, 1), 'buxiu': (6, 3, 1, 2), 'shenhua': (7, 3, 2, 3)}


def affix_slot_rules(table: dict, drop: dict = None, gear: dict = None) -> list:
    """affix_table 的 1～7 条、每件层上限、吸取次数；能掷装备的三组基础池都装得下最多的条数（7 条不出空槽）；七印成色条数跟着走。"""
    bad, check = _checker()
    qs = {q.get('key'): q for q in table.get('qualities', [])}
    check('品质七档齐', list(qs) == list(AFFIX_SLOTS), list(qs))
    for k, (n, sp, lg, ab) in AFFIX_SLOTS.items():
        q = qs.get(k, {})
        check('%s 随机词条 %d 条' % (k, n), q.get('slots') == n, q.get('slots'))
        check('%s 特效上限 %d、传说上限 %d' % (k, sp, lg), q.get('per_item_max') == {'special': sp, 'legendary': lg}, q.get('per_item_max'))
        check('%s 吸取 %d 次' % (k, ab), q.get('absorb') == ab, q.get('absorb'))
        check('%s 的层对得上上限' % k, q.get('layers') == ['base'] + (['special'] if sp else []) + (['legendary'] if lg else []), q.get('layers'))
    need = max(v[0] for v in AFFIX_SLOTS.values())
    for g in table.get('slot_groups', []):
        if 'base' not in g.get('layers', []):
            continue
        base = [a['key'] for a in table.get('affixes', []) if a.get('layer') == 'base' and a.get('tag') in g.get('tags', [])]
        check('%s组基础池 ≥ %d' % (g.get('name'), need), len(base) >= need, base)
    c = table.get('absorb_cost', {})
    check('absorb_cost 三层都有、是正整数', all(_is_int(c.get(k)) and c[k] > 0 for k in ('base', 'special', 'legendary')), c)
    if drop is not None:
        g = drop.get('grades', {})
        check('qiyin_drop.grades.slots 同神话条数', g.get('slots') == need, g.get('slots'))
        check('qiyin_drop.grades.true_count 在 1～slots', _is_int(g.get('true_count')) and 1 <= g['true_count'] <= need, g.get('true_count'))
        r = g.get('true_rest', {})
        check('qiyin_drop.grades.true_rest：保底成色认识、几率 0～1', r.get('grade') in g.get('weights', {}) and _is_num(r.get('upgrade_chance')) and 0 <= r['upgrade_chance'] <= 1, r)
    if gear is not None:
        for k in ('set_rule', 'weapon_rule'):
            n = gear.get(k, {}).get('affixes', {}).get('slots')
            check('qiyin_gear.%s.affixes.slots 同神话条数' % k, n == need, n)
    return bad


def check_affix_slots(_args) -> bool:
    return _run_table('affix_table.json', lambda t: affix_slot_rules(t, _qiyin_load('drop'), _qiyin_load('gear')))


def skill_level_rules(table: dict, text: dict = None, groups: dict = None) -> list:
    """affix_table.skill_level（T873 技能等级词条，XTianqiSkillAffix 读）：层几率只多不少且留得出基础层、权重与计价范围、文字占位；
    给了 skill_groups 就查常驻规矩：渡鸦不涨级的招、宿傩借源的招不许当成能掷的招。"""
    bad, check = _checker()
    c = table.get('skill_level', {})
    a = c.get('affix', {})
    check('skill_level.affix 键、层、部位', a.get('key') == 'skill_level' and a.get('layer') == 'special'
          and sorted(a.get('slots', [])) == ['necklace', 'offhand', 'ring', 'weapon'], a)
    check('skill_level 固定 +1、三阶起、史诗起', a.get('fixed') is True and a.get('values') == [1] and a.get('min_tier') == 3 and a.get('min_quality') == 'shishi', a)
    check('skill_level.weight 是正数', _is_num(a.get('weight')) and a['weight'] > 0, a.get('weight'))
    check('skill_level 不进 affixes（别处掷不到）', all(x.get('key') != 'skill_level' for x in table.get('affixes', [])))
    odds = table.get('layer_odds', {})
    so = c.get('special_odds', {})
    check('special_odds 只有兵器、饰品', sorted(so) == ['bingqi', 'shipin'], sorted(so))
    for g, row in so.items():
        check('special_odds.%s 难度齐' % g, sorted(row) == sorted(odds), sorted(row))
        for k, v in row.items():
            o = odds.get(k, {})
            check('special_odds.%s.%s 在原特效几率以上、留得出基础层' % (g, k),
                  _is_num(v) and o.get('special', 1) <= v and v + o.get('legendary', 0) < 1, v)
    check('seats 是 5（出战 4＋助力位 1）', c.get('seats') == 5, c.get('seats'))
    check('max_level 是 13（D497）', c.get('max_level') == 13, c.get('max_level'))
    check('main_weight 是正整数', _is_int(c.get('main_weight')) and c['main_weight'] >= 1, c.get('main_weight'))
    check('price_tier 是阶', c.get('price_tier') in [t.get('tier') for t in table.get('tiers', [])], c.get('price_tier'))
    check('price_mult_cap 是正数', _is_num(c.get('price_mult_cap')) and c['price_mult_cap'] > 0, c.get('price_mult_cap'))
    if text is not None:
        e = text.get('skill_level', {})
        check('affix_text.skill_level 行里有人、招、数', all(x in e.get('line', '') for x in ('{who}', '{skill}', '{v}')), e.get('line'))
        check('affix_text.skill_level 说明和没学会的话', bool(e.get('detail')) and bool(e.get('unlearned')))
    if groups is not None:
        types = {g['type'] for x in groups.get('actors', {}).values() for g in x['groups']}
        check('main_types 都在归并表的类别里', c.get('main_types') and set(c['main_types']) <= types | {'普攻'}, c.get('main_types'))
        for aid, x in groups.get('actors', {}).items():
            for g in x['groups']:
                if 10127 <= g['root'] <= 10139:
                    check('渡鸦不涨级的招不进归并表', False, g['root'])
                if aid == '172' and g['root'] in (10233, 10234, 10235, 10236, 10237, 10238):
                    check('宿傩借源的招要标 source', bool(g.get('source')), g['root'])
    return bad


def check_skill_level(_args) -> bool:
    return _run_table('affix_table.json', lambda t: skill_level_rules(t, _load_opt('affix_text.json'), _load_opt('skill_groups.json')))


def skill_peak_rules(t: dict, groups: dict = None, affix: dict = None) -> list:
    """skill_peak.json（T884 技能 11～13 级和 13 级新效果，XTianqiSkillPeak 读）：数的范围、各档从低到高、手写名单都在归并表里、
    渡鸦和宿傩借源的招不在绵长名单；给了 affix_table 就查等级上限和 T873 词条是同一个数。"""
    bad, check = _checker()
    frac = lambda v, top=1.0: _is_num(v) and 0 < v <= top
    check('train_max 10、max_level 13', t.get('train_max') == 10 and t.get('max_level') == 13, (t.get('train_max'), t.get('max_level')))
    for k, top in (('damage_per_level', 0.2), ('lone_foe', 0.5), ('opener', 1.0), ('heal_per_level', 0.2), ('revive_per_level', 0.2),
                   ('overheal_shield', 0.2), ('cost_per_level', 0.05), ('function_cost_step', 0.2)):
        check('%s 在 0～%s' % (k, top), frac(t.get(k), top), t.get(k))
    carry = t.get('carry', {})
    check('carry 只有爆发、大招，大招不低于爆发', sorted(carry) == sorted(['爆发', '大招']) and all(frac(v) for v in carry.values())
          and carry['大招'] >= carry['爆发'], carry)
    pr = t.get('practice', {})
    check('practice 每次一档、封顶不低于一档', frac(pr.get('step'), 0.5) and frac(pr.get('cap'), 0.5) and pr['cap'] >= pr['step'], pr)
    for k in ('free_tp_every', 'extend_turns'):
        check('%s 是正整数' % k, _is_int(t.get(k)) and t[k] >= 1, t.get(k))
    if all(frac(t.get(k)) for k in ('cost_per_level', 'function_cost_step')):
        check('功能招最多省的不到一半', t['cost_per_level'] * 10 + t['function_cost_step'] * 3 <= 0.5 + 1e-9, (t['cost_per_level'], t['function_cost_step']))
    ext = t.get('extend', {})
    check('extend 每招挂的状态是编号列表', bool(ext) and all(k.isdigit() and isinstance(v, list) and v and all(_is_int(x) and x > 0 for x in v)
                                                  for k, v in ext.items()), ext)
    sh = t.get('shield', {})
    check('shield 每级、13 级加成在 0～0.2，多持续是正整数', frac(sh.get('per_level'), 0.2) and frac(sh.get('top'), 0.2) and _is_int(sh.get('turns')) and sh['turns'] >= 1, sh)
    check('shield 名单只写 turns／amount', bool(sh.get('ids')) and set(sh['ids'].values()) <= {'turns', 'amount'}, sh.get('ids'))
    check('护盾招不和绵长、冷却重复', not set(sh.get('ids', {})) & (set(ext) | set(t.get('cooldown', {}))), sh.get('ids'))
    if groups is not None:
        kinds, where = {}, {}
        for aid, x in groups.get('actors', {}).items():
            for g in x['groups']:
                kinds.setdefault(g['type'], 0)
                for i in [g['root']] + list(g.get('ids', [])):
                    where.setdefault(str(i), []).append((aid, g))
        for k in ('damage_types', 'carry_types'):
            check('%s 都是归并表的类别' % k, t.get(k) and set(t[k]) <= set(kinds) | {'普攻'}, t.get(k))
        check('余势不给爆发、大招', not set(t.get('carry_types', [])) & set(carry), t.get('carry_types'))
        for k in list(ext) + list(t.get('pairs', {})) + list(t.get('cooldown', {})) + list(sh.get('ids', {})):
            check('手写名单里的招在归并表里', k in where, k)
        for k in ext:
            for aid, g in where.get(k, []):
                check('绵长只给功能招', (g.get('types') or {}).get(k, g['type']) == '功能', (aid, k))
                check('绵长不给宿傩借源的招', not g.get('source'), (aid, k))
                check('绵长不给无限成长的角色', int(aid) not in t.get('no_effect', []), (aid, k))
        for k in sh.get('ids', {}):
            for aid, g in where.get(k, []):
                check('护盾名单只收功能招', (g.get('types') or {}).get(k, g['type']) == '功能', (aid, k))
        ups = groups.get('uses_by_level') or []
        check('uses_by_level 从 1 级起、级数递增、次数是正整数且不减', bool(ups) and all(len(r) == 2 and _is_int(r[0]) and _is_int(r[1]) and r[1] > 0 for r in ups)
              and ups[0][0] == 1 and all(x[0] < y[0] and x[1] <= y[1] for x, y in zip(ups, ups[1:])), ups)
        check('start_below 是正整数', _is_int(groups.get('start_below')) and groups['start_below'] >= 1, groups.get('start_below'))
        check('no_effect 的角色在归并表里', bool(t.get('no_effect')) and all(str(a) in groups.get('actors', {}) for a in t['no_effect']), t.get('no_effect'))
    if affix is not None:
        check('max_level 和 affix_table.skill_level 一致', t.get('max_level') == affix.get('skill_level', {}).get('max_level'), t.get('max_level'))
    return bad


def check_skill_peak(_args) -> bool:
    return _run_table('skill_peak.json', lambda t: skill_peak_rules(t, _load_opt('skill_groups.json'), _load_opt('affix_table.json')))


def skill_categories_rules(t: dict, groups: dict = None, rework: dict = None, books: dict = None) -> list:
    """skill_categories.json（T893／T897 技能两轴分类系统，XTianqiSkillCategory 读）：
    档次四档（basic/fanji/xuanji/tianji）＋用途四类（damage/heal/revive/support）齐全、角标唯一、
    淡雅配色避开 T888 属性色与品质色且在暗炭底 #1e1b1b 对比度 ≥ 4.5、
    internal_tier_map／internal_role_map 覆盖 skill_groups 全类别、
    non_damage_tiers 精确覆盖 skill_groups 全部非伤害主动招（治疗／复活／功能）且无多余键、
    每个主动招（含 155 人归并表、共用普攻、角色缺漏、装备主动、通用书主动）必须同时有合法档次和合法用途。"""
    bad, check = _checker()
    want_tiers = ['basic', 'fanji', 'xuanji', 'tianji']
    want_roles = ['damage', 'heal', 'revive', 'support']
    non_basic_tiers = ['fanji', 'xuanji', 'tianji']
    check('tier_order 为四档固定顺序', t.get('tier_order') == want_tiers, t.get('tier_order'))
    check('role_order 为四用途固定顺序', t.get('role_order') == want_roles, t.get('role_order'))
    tiers = t.get('tiers', {})
    roles = t.get('roles', {})
    check('tiers 恰好包含四档', isinstance(tiers, dict) and set(tiers) == set(want_tiers), sorted(tiers) if isinstance(tiers, dict) else tiers)
    check('roles 恰好包含四用途', isinstance(roles, dict) and set(roles) == set(want_roles), sorted(roles) if isinstance(roles, dict) else roles)
    # T888 属性色＋品质色（不得撞色）
    forbidden = {
        '#f47c7c', '#86d67f', '#6ba6f8', '#bf92f5', '#f0a04b', '#c9b318', '#5cd3d0',
        '#bfe06a', '#f3a6d2', '#46e0b0',
        '#ebf0f7', '#8fdc5a', '#80ff1c', '#39b9ff', '#9d88ff', '#ffa040', '#ffd65a', '#ff483c', '#ff5c84',
    }

    def _lum(hx: str) -> float:
        r, g, b = (int(hx[i:i + 2], 16) / 255.0 for i in (1, 3, 5))
        f = lambda c: c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
        return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b)

    bg_lum = _lum('#1e1b1b')
    badges = set()
    names = set()
    for axis_name, axis_keys, axis_map in (('tiers', want_tiers, tiers), ('roles', want_roles, roles)):
        for k in axis_keys:
            row = axis_map.get(k, {}) if isinstance(axis_map, dict) else {}
            nm = row.get('name', '')
            col = str(row.get('color', '')).lower()
            bdg = row.get('badge', '')
            tip = row.get('tip', '')
            check('%s.%s 名称非空不重复' % (axis_name, k), isinstance(nm, str) and bool(nm) and nm not in names, nm)
            names.add(nm)
            check('%s.%s 角标非空不重复' % (axis_name, k), isinstance(bdg, str) and bool(bdg) and bdg not in badges, bdg)
            badges.add(bdg)
            if axis_name == 'roles' and k == 'damage':
                check('roles.damage 不写冗余提示', tip == '', tip)
            else:
                check('%s.%s 提示短句 4～32 字' % (axis_name, k), isinstance(tip, str) and 4 <= len(tip) <= 32, tip)
            hex_ok = bool(re.match(r'^#[0-9a-f]{6}$', col))
            check('%s.%s 颜色为 #rrggbb 且不撞属性/品质色' % (axis_name, k), hex_ok and col not in forbidden, col)
            if hex_ok:
                cr = (_lum(col) + 0.05) / (bg_lum + 0.05)
                check('%s.%s 在暗炭底对比度 ≥ 4.5' % (axis_name, k), cr >= 4.5, round(cr, 2))
    timap = t.get('internal_tier_map', {})
    rimap = t.get('internal_role_map', {})
    check('internal_tier_map 全部落入四档', isinstance(timap, dict) and bool(timap) and all(v in want_tiers for v in timap.values()), timap)
    check('internal_role_map 全部落入四用途', isinstance(rimap, dict) and bool(rimap) and all(v in want_roles for v in rimap.values()), rimap)
    ndt = t.get('non_damage_tiers', {})
    check('non_damage_tiers 为非空字典且值全为凡／玄／天技',
          isinstance(ndt, dict) and bool(ndt) and all(str(k).isdigit() and v in non_basic_tiers for k, v in ndt.items()),
          len(ndt) if isinstance(ndt, dict) else ndt)
    if groups is not None:
        g_types = set()
        nd_ids = set()
        miss_tier_or_role = []
        for x in groups.get('actors', {}).values():
            for g in x.get('groups', []):
                base_t = g.get('type', '')
                g_types.add(base_t)
                mixed = g.get('types') or {}
                for v in mixed.values():
                    g_types.add(v)
                for sid in g.get('ids', []):
                    s_id = str(sid)
                    eff = mixed.get(s_id, base_t)
                    role = rimap.get(eff, '')
                    if eff in timap:
                        tier = timap[eff]
                    else:
                        nd_ids.add(s_id)
                        tier = ndt.get(s_id, '') if isinstance(ndt, dict) else ''
                    if tier not in want_tiers or role not in want_roles:
                        miss_tier_or_role.append((s_id, eff, tier, role))
        g_types.add('普攻')
        check('internal_role_map 覆盖 skill_groups 全部内部类别', g_types <= set(rimap), sorted(g_types - set(rimap)))
        check('skill_groups 每个主动招必须有档次和用途', not miss_tier_or_role, miss_tier_or_role[:10])
        if isinstance(ndt, dict):
            extra_ndt = sorted(set(ndt) - nd_ids)
            miss_ndt = sorted(nd_ids - set(ndt))
            check('non_damage_tiers 精确覆盖全部非伤害归并招且无多余键', not extra_ndt and not miss_ndt, {'extra': extra_ndt[:10], 'miss': miss_ndt[:10]})
    rules = t.get('rules', {})
    dt = rules.get('damage_tiers', {}) if isinstance(rules, dict) else {}
    f_r, x_r, t_r = dt.get('fanji', {}), dt.get('xuanji', {}), dt.get('tianji', {})
    check('damage_tiers TP 阈值严格递增',
          all(_is_int(v) for v in (f_r.get('tp_max'), x_r.get('tp_min'), x_r.get('tp_max'), t_r.get('tp_min')))
          and f_r['tp_max'] < x_r['tp_min'] <= x_r['tp_max'] < t_r['tp_min'], dt)
    check('damage_tiers 冷却阈值严格递增',
          all(_is_int(v) for v in (f_r.get('cd_max'), x_r.get('cd_min'), x_r.get('cd_max'), t_r.get('cd_min')))
          and f_r['cd_max'] < x_r['cd_min'] <= x_r['cd_max'] < t_r['cd_min'], dt)
    check('rules.boundaries 边界齐全',
          isinstance(rules.get('boundaries'), dict)
          and {'cooldown_only', 'mp_only', 'hp_cost_and_self_ko', 'free_action_no_cast_tier', 'support_with_chip_damage', 'prep_and_warmup', 'per_battle', 'custom_resource', 'awakening_and_fork', 'non_damage_tiers'} <= set(rules['boundaries'])
          and all(isinstance(v, str) and bool(v) for v in rules['boundaries'].values()), list(rules.get('boundaries', {}).keys()))
    exc = t.get('exceptions', [])
    check('exceptions 每条含 id/category/reason',
          isinstance(exc, list) and bool(exc) and all(_is_int(e.get('id')) and e.get('category') in want_tiers and isinstance(e.get('reason'), str) and bool(e['reason']) for e in exc), len(exc))
    ex = t.get('extra_skills', {})
    buckets = ('actor_missing', 'gear_active', 'general_books')
    seen_extra = {}
    for b in buckets:
        m = ex.get(b, {}) if isinstance(ex, dict) else {}
        check('extra_skills.%s 为非空字典' % b, isinstance(m, dict) and bool(m), b)
        for sid, row in (m.items() if isinstance(m, dict) else []):
            ok_pair = isinstance(row, dict) and set(row) == {'tier', 'role'} and row.get('tier') in want_tiers and row.get('role') in want_roles
            check('extra_skills.%s 每个主动招必须有档次和用途' % b, str(sid).isdigit() and ok_pair, (sid, row))
            check('extra_skills 跨桶不重复', sid not in seen_extra, (sid, seen_extra.get(sid), b))
            seen_extra[sid] = b
    sg_ids = set()
    if groups is not None:
        sg_ids.update(str(i) for i in groups.get('attack_shared', []))
        for x in groups.get('actors', {}).values():
            sg_ids.update(str(i) for i in x.get('attack', []))
            for g in x.get('groups', []):
                sg_ids.update(str(i) for i in g.get('ids', []))
        overlap = sorted(set(seen_extra) & sg_ids)
        check('extra_skills 不与 skill_groups 重叠', not overlap, overlap[:10])
    if rework is not None and groups is not None:
        passive = {'被动', '光环', '心法', '血脉', '领袖', '领袖说明', '进阶', None}
        follow_ids = {str(x) for x in t.get('follow_of', {}).keys()} if isinstance(t.get('follow_of'), dict) else set()
        miss_gear = []
        for k, v in rework.get('skills', {}).items():
            if not k.isdigit() or not isinstance(v, dict):
                continue
            if not (v.get('actor') is None or v.get('actor_only')):
                continue
            if v.get('kind') in passive or v.get('kind') == '敌人自疗':
                continue
            if k not in sg_ids and k not in seen_extra and k not in follow_ids:
                miss_gear.append(k)
        check('装备/套装主动招全部有档次和用途', not miss_gear, miss_gear[:10])
    if books is not None and groups is not None:
        db_path = DATA_DIR.parent / 'generated' / 'db' / 'Skills.json'
        if db_path.is_file():
            db_sk = {s['id']: s for s in json.loads(db_path.read_text(encoding='utf-8')) if s}
            miss_gb = []
            for k in books.get('skills', {}):
                if not k.isdigit():
                    continue
                s = db_sk.get(int(k), {})
                if s.get('stypeId') in (4, 10, 11) or s.get('occasion', 3) == 3:
                    continue
                if k not in sg_ids and k not in seen_extra:
                    miss_gb.append(k)
            check('通用技能书主动招全部有档次和用途', not miss_gb, miss_gb[:10])
    fsubs = t.get('followup_sub_ids', [])
    check('followup_sub_ids 为非空正整数数组且无重复',
          isinstance(fsubs, list) and bool(fsubs) and all(_is_int(x) and x > 0 for x in fsubs) and len(set(fsubs)) == len(fsubs), fsubs)
    if isinstance(fsubs, list):
        bad_fsub = [x for x in fsubs if str(x) not in seen_extra and str(x) not in sg_ids]
        check('followup_sub_ids 均已在分类表中登记', not bad_fsub, bad_fsub)
    dv = t.get('dvup', {})  # T939：装备技能增伤的对照表
    dv_tier = dv.get('tier', {}) if isinstance(dv, dict) else {}
    check('dvup.tier 三个标签字母各对一档凡／玄／天技',
          isinstance(dv_tier, dict) and set(dv_tier) == {'A', 'B', 'C'} and set(dv_tier.values()) == {'fanji', 'xuanji', 'tianji'}, dv_tier)
    dv_only = dv.get('only_gear') if isinstance(dv, dict) else None
    check('dvup.only_gear：键一个字母，值是 A／B／C 顺序的字母串',
          isinstance(dv_only, dict) and all(k in ('A', 'B', 'C') and isinstance(v, str) and v and ''.join(sorted(set(v))) == v and set(v) <= {'A', 'B', 'C'} for k, v in dv_only.items()), dv_only)
    follow = t.get('follow_of', {})  # T939：另号的再次释放按哪一招的档次吃技能增伤
    check('follow_of 为非空字典：再放技能号 → 放它的技能号数组',
          isinstance(follow, dict) and bool(follow) and all(str(k).isdigit() and isinstance(v, list) and v and all(_is_int(x) and x > 0 for x in v) for k, v in follow.items()), follow)
    if isinstance(follow, dict) and groups is not None:
        atk_all = {str(i) for i in groups.get('attack_shared', [])} | {str(i) for g in groups.get('actors', {}).values() for i in g.get('attack', [])}
        bad_fo = [k for k, v in follow.items() if k in seen_extra or k in sg_ids or any(str(x) not in seen_extra and str(x) not in sg_ids and str(x) not in atk_all for x in (v if isinstance(v, list) else []))]
        check('follow_of 的再放号自己没登记、放它的招都登记了', not bad_fo, bad_fo)
    dual = t.get('dual_attack_book_tiers', {})
    check('dual_attack_book_tiers 为非空字典且值全为凡／玄／天技',
          isinstance(dual, dict) and bool(dual) and all(str(k).isdigit() and v in non_basic_tiers for k, v in dual.items()), dual)
    if isinstance(dual, dict) and groups is not None:
        atk_shared = {str(i) for i in groups.get('attack_shared', [])}
        bad_dual = [k for k in dual if k not in atk_shared]
        check('dual_attack_book_tiers 均在 skill_groups.attack_shared 中', not bad_dual, bad_dual)
    pov = t.get('panel_overrides', {})
    if pov:
        check('panel_overrides 为字典且键为数字技能号',
              isinstance(pov, dict) and all(str(k).isdigit() and isinstance(v, dict) for k, v in pov.items()),
              list(pov)[:5] if isinstance(pov, dict) else type(pov).__name__)
        if isinstance(pov, dict):
            allow_k = {'desc', 'cost', 'revive', 'attach', 'attach_t1021', 'cond', 'detail', 'detail_only', 'no_damage', 'rows'}  # 不许 damage：伤害行一律从实际公式取（T893 返修）
            bad_pov = []
            for k, v in pov.items():
                if not isinstance(v, dict):
                    continue
                extra_k = set(v) - allow_k
                if extra_k:
                    bad_pov.append((k, '非法键', sorted(extra_k)))
                # detail_only＝清掉旧说明带出来的解释、只留覆写的；得是 true，且本条自己写了内容
                if 'detail_only' in v and (v['detail_only'] is not True or not (v.get('detail') or v.get('attach'))):
                    bad_pov.append((k, 'detail_only', v['detail_only']))
                if 'rows' in v and not (isinstance(v['rows'], list) and v['rows'] and all(
                        isinstance(r, dict) and set(r) == {'label', 'text'} and len(r['label']) == 2 and r['text'] for r in v['rows'])):
                    bad_pov.append((k, 'rows', '每行要有两字名目和正文'))
                for lst_k in ('attach', 'attach_t1021', 'cond'):
                    for line in v.get(lst_k, []):
                        if not isinstance(line, str) or len(line) > 30:
                            bad_pov.append((k, lst_k, line))
            check('panel_overrides 字段合法且附加/条件单行 ≤ 30 字', not bad_pov, bad_pov[:8])
    hits = {k: v for k, v in t.get('panel_hits', {}).items() if k != '_说明'}
    bad_hits = [(k, v) for k, v in hits.items() if not (k.isdigit() and isinstance(v, dict) and set(v) <= {'main', 'rest', 'split', 'rest_rate'}
                and all(isinstance(n, int) and n >= 1 for n in v.values()) and 'main' in v)]
    check('panel_hits 键为技能号、值为正整数段数', not bad_hits, bad_hits[:8])
    cast = {k: v for k, v in t.get('panel_cast', {}).items() if k != '_说明'}
    bad_cast = [(k, v) for k, v in cast.items() if not (k.isdigit() and isinstance(v, int) and v > 0 and str(v) not in cast)]
    check('panel_cast 键和值都是技能号，不连环', not bad_cast, bad_cast[:8])
    return bad


def check_skill_categories(_args) -> bool:
    ok = _run_table('skill_categories.json', lambda t: skill_categories_rules(
        t, _load_opt('skill_groups.json'), _load_opt('skill_rework.json'), _load_opt('general_books.json')))
    base_dir = Path(__file__).resolve().parents[1]
    tsv_p = base_dir / '04_验证' / 'T893_技能类别' / '全技能面板导出.tsv'
    ex_p = base_dir / '04_验证' / 'T893_技能类别' / '面板校验例外.json'
    if tsv_p.exists():
        import importlib.util
        spec = importlib.util.spec_from_file_location('export_skill_panel', Path(__file__).resolve().parent / '导出技能面板.py')
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        errs = mod.check_tsv(tsv_p, ex_p, base_dir)
        if errs:
            print(f'全技能面板导出.tsv 规则自检不通过（{len(errs)} 处）：')
            for r, sid, nm, det in errs[:12]:
                print(f'  [{r}] {sid} {nm} | {det}')
            return False
        print('全技能面板导出.tsv 规则自检：通过（0 处违规）')
    return ok


def check_reforge(_args) -> bool:
    return _run_table('reforge.json', lambda t: reforge_rules(t, _load_opt('affix_table.json')))


# jinran.json：XTianqiJinran（法宝浸染，T597 J1；设计稿 v0.5 第三、五、十节）。全表整数（附则 E）
JINRAN_STEPS = ('2', '3', '4')


def jinran_rules(t: dict) -> list:
    bad = []

    def is_int(v):
        return isinstance(v, int) and not isinstance(v, bool)

    def ints(path, v, lo=None, hi=None):
        if not is_int(v):
            bad.append('%s 要是整数：%r' % (path, v))
        elif (lo is not None and v < lo) or (hi is not None and v > hi):
            bad.append('%s 超出 %s～%s：%r' % (path, lo, hi, v))

    ints('material_item', t.get('material_item'), 0)
    names = t.get('tier_names')
    if not (isinstance(names, list) and len(names) == 4 and all(isinstance(x, str) and x for x in names)):
        bad.append('tier_names 要四个名字')
    sb = t.get('slots_by_tier')
    if sb != [1, 2, 2, 3]:
        bad.append('slots_by_tier 要是 [1, 2, 2, 3]（稿 3.6；改格数要连代码一起改）：%r' % (sb,))
    steps = t.get('steps', {})
    last_cost = 0
    for k in JINRAN_STEPS:
        st = steps.get(k)
        if not isinstance(st, dict):
            bad.append('steps 缺 %s' % k)
            continue
        ints('steps.%s.base' % k, st.get('base'), 1, 100)
        ints('steps.%s.per_fail' % k, st.get('per_fail'), 1, 100)
        ints('steps.%s.cost' % k, st.get('cost'), 1)
        if is_int(st.get('cost')) and st['cost'] < last_cost:
            bad.append('steps.%s.cost 不能比上一步少（Kyo：每阶需求都要提高）' % k)
        last_cost = st.get('cost') if is_int(st.get('cost')) else last_cost
    mult = t.get('tier_mult_pct')
    if not (isinstance(mult, list) and len(mult) == 4 and all(is_int(x) for x in mult) and mult[0] == 100
            and all(mult[i] < mult[i + 1] for i in range(3))):
        bad.append('tier_mult_pct 要四个整数、异痕 100、逐阶严格递增（C 案每阶都涨）：%r' % (mult,))
    ints('coef_cap_pct', t.get('coef_cap_pct'), 0)
    w = t.get('wash', {})
    for k in ('cost', 'cands', 'per_round', 'marks_need'):
        ints('wash.%s' % k, w.get(k), 1)
    tone = t.get('tone', {})
    ints('tone.nong_pct', tone.get('nong_pct'), 0, 100)
    ints('tone.nong_amp_pct', tone.get('nong_amp_pct'), 100)
    for k in ('amp_cap_pct', 'hit_cap_pct', 'dangzai_team_cap'):
        ints(k, t.get(k), 0)
    aff = {k: v for k, v in t.get('affixes', {}).items() if not k.startswith('_')}
    if len(aff) < 2:
        bad.append('affixes 太少')
    kinds = t.get('slot1_kinds', [])
    extra = t.get('slot1_extra', [])
    for k, a in aff.items():
        if not isinstance(a, dict):
            bad.append('affixes.%s 要是表' % k)
            continue
        if not (isinstance(a.get('name'), str) and a['name']):
            bad.append('affixes.%s 缺 name' % k)
        ints('affixes.%s.weight' % k, a.get('weight'), 0)
        if 'hit_cap_pct' in a:
            if a.get('kind') != 'chushou':
                bad.append('affixes.%s.hit_cap_pct 只适用于出手词条' % k)
            ints('affixes.%s.hit_cap_pct' % k, a['hit_cap_pct'], 1)
        for f in ('amp', 'turns', 'times'):
            if f not in a and f != 'amp':
                continue
            v = a.get(f)
            if not (isinstance(v, list) and len(v) == 4 and all(is_int(x) and x > 0 for x in v) and all(v[i] <= v[i + 1] for i in range(3))):
                bad.append('affixes.%s.%s 要四档正整数、随品阶不降：%r' % (k, f, v))
    for k in extra:
        if k not in aff:
            bad.append('slot1_extra 的 %s 不在 affixes' % k)
    slot1 = [k for k, a in aff.items() if isinstance(a, dict) and (a.get('kind') in kinds or k in extra)]
    cands = w.get('cands') if is_int(w.get('cands')) else 3
    rounds = w.get('per_round') if is_int(w.get('per_round')) else 3
    # 异构三格都满时第 1 格的合法池最少 = 行为类 − 别的两格；要装得下一次的候选数
    if len(slot1) - 2 < cands:
        bad.append('第 1 格行为类 %d 条，异构时去掉别的两格后装不下 %d 个候选' % (len(slot1), cands))
    # 稿 3.6：每格合法池最多 8 条，一轮 cands×per_round 个候选一定装得下（每轮每条至少出现一次）
    if len(aff) - 2 > cands * rounds:
        bad.append('第 2、3 格合法池 %d 条，一轮 %d 个候选装不下（每轮保证会破）' % (len(aff) - 2, cands * rounds))
    src = t.get('sources')
    if not isinstance(src, dict):
        bad.append('sources 要是表')
    else:
        bp = src.get('battle_permille')
        if not (isinstance(bp, list) and len(bp) == 3 and all(is_int(x) and 1 <= x <= 1000 for x in bp) and bp[0] <= bp[1] <= bp[2]):
            bad.append('sources.battle_permille 要三个 1～1000 整数且不降：%r' % (bp,))
        dm = src.get('dungeon_mult')
        if not (isinstance(dm, list) and len(dm) == 4 and all(is_int(x) and x >= 1 for x in dm) and all(dm[i] <= dm[i + 1] for i in range(3))):
            bad.append('sources.dungeon_mult 要四个正整数且不降：%r' % (dm,))
        gf = src.get('guardian_first')
        if not (isinstance(gf, list) and len(gf) == 3 and all(is_int(x) and x >= 1 for x in gf) and gf[0] <= gf[1] <= gf[2]):
            bad.append('sources.guardian_first 要三个正整数且不降：%r' % (gf,))
        ms = src.get('guardian_milestones')
        if not isinstance(ms, dict):
            bad.append('sources.guardian_milestones 要是表')
        else:
            for mk, mv in ms.items():
                if not (isinstance(mk, str) and mk.isdigit() and 1 <= int(mk) <= 30):
                    bad.append('sources.guardian_milestones 键要是 1～30 层号：%r' % (mk,))
                ints('sources.guardian_milestones.%s' % mk, mv, 1)
        ints('sources.guardian_31_33', src.get('guardian_31_33'), 1)
        ints('sources.summit_first', src.get('summit_first'), 1)
        ints('sources.summit_repeat', src.get('summit_repeat'), 1)
        if is_int(src.get('summit_first')) and is_int(src.get('summit_repeat')) and src['summit_repeat'] > src['summit_first']:
            bad.append('sources.summit_repeat 不能大于 summit_first')
        tr = src.get('treasure_range')
        if not (isinstance(tr, list) and len(tr) == 2 and all(is_int(x) and x >= 1 for x in tr) and tr[0] <= tr[1]):
            bad.append('sources.treasure_range 要两个正整数 [lo, hi] 且 lo<=hi：%r' % (tr,))
    bad += jinran_benming_rules(t.get('benming'))
    bad += jinran_forge_rules(t.get('forge'), t.get('benming'))
    return bad


# T839 铁匠升阶 forge：角色号 → {from 本命基础件, to 强化件（要在 up 里）, floor 1～36, cost ≥1}
def jinran_forge_rules(fg, bm) -> list:
    if fg is None:
        return []
    if not isinstance(fg, dict):
        return ['forge 要是表（角色号 → 升阶行）']
    bad = []
    bm = bm if isinstance(bm, dict) else {}
    for k, r in fg.items():
        if k.startswith('_'):
            continue
        if not isinstance(r, dict) or set(r) != {'from', 'to', 'floor', 'cost'}:
            bad.append('forge.%s 要正好有 from、to、floor、cost' % k)
            continue
        row = bm.get(k) if isinstance(bm.get(k), dict) else {}
        if not all(_is_int(r[f]) for f in ('from', 'to', 'floor', 'cost')):
            bad.append('forge.%s 的字段都要是整数' % k)
            continue
        if row.get('base') != r['from']:
            bad.append('forge.%s.from 要是本命表这个人的 base' % k)
        if r['to'] not in row.get('up', []):
            bad.append('forge.%s.to 要在本命表这个人的 up 里' % k)
        if not 1 <= r['floor'] <= 36:
            bad.append('forge.%s.floor 要在 1～36' % k)
        if r['cost'] < 1:
            bad.append('forge.%s.cost 要是正整数' % k)
    return bad


# T598 J2 本命表 benming：角色号 → {base | pick, up, forms, side}（稿 4.5、D300）
JINRAN_BM_KEYS = {'base', 'up', 'forms', 'pick', 'side'}
# T913：代码补的专属法宝（转换产物里没有）：护甲号 → (源文件, 备注常量名, 专属角色号)
JINRAN_CODE_ARMORS = {8001: (PROJECT / 'modes' / 'xiyou' / 'core' / 'gojo.gd', 'FABAO_NOTE', 180),
                       8002: (PROJECT / 'modes' / 'xiyou' / 'core' / 'tianqi_reid.gd', 'FABAO_NOTE', 183)}
# T918：芙空天赫龙核三形态、咩咩子万龙头骨（同一组每级成长）
_FUKONG_RELIC = PROJECT / 'modes' / 'xiyou' / 'core' / 'tianqi_fukong_relic.gd'
JINRAN_CODE_ARMORS.update({8121: (_FUKONG_RELIC, 'FABAO_NOTE', 181), 8122: (_FUKONG_RELIC, 'FABAO_NOTE', 181),
                           8123: (_FUKONG_RELIC, 'FABAO_NOTE', 181), 8124: (_FUKONG_RELIC, 'FABAO_NOTE', 182)})
PER_LEVEL_KEY = re.compile(r'^(mhp|mmp|atk|def|mat|mdf|agi|luk) Param [+-]\d+(\.\d+)? per Level$')


def jinran_code_armor(base: int):
    """代码补的专属法宝按备注常量拼出 meta；常量读不到时返回 None。"""
    path, name, actor = JINRAN_CODE_ARMORS[base]
    m = re.search(r'^const %s := "(.*)"$' % name, path.read_text(encoding='utf-8'), re.M) if path.is_file() else None
    if not m:
        return None
    note = m.group(1).replace('\\n', '\n')
    meta = {k: (v if c else True) for k, c, v in re.findall(r'<([^<>:]+)(:?)([^>]*)>', note)}
    meta['req_actors'] = str(actor)
    return {'id': base, 'meta': meta}


def jinran_fabao_gaps(meta: dict) -> list:
    """专属法宝缺哪几样（T913）。"""
    gaps = [k for k in ('Magic Weapon',) if k not in meta]
    per = [k for k in meta if PER_LEVEL_KEY.match(k) and not re.search(r' [+-]0(\.0+)? ', k)]
    if not per:
        gaps.append('每级属性')
    return gaps


def jinran_benming_rules(bm, db_dir: Path = None) -> list:
    bad = []
    if not isinstance(bm, dict) or not bm:
        return ['benming 要是非空表（角色号 → 本命行）']
    armors = None
    path = (db_dir or DB_DIR) / 'Armors.json'
    if path.is_file():
        armors = {x['id']: x for x in json.loads(path.read_text(encoding='utf-8')) if x}
    owner = {}
    for k, r in bm.items():
        if k.startswith('_'):
            continue
        if not k.isdigit():
            bad.append('benming 的键要是角色号：%r' % k)
            continue
        if not isinstance(r, dict):
            bad.append('benming.%s 要是表' % k)
            continue
        extra = set(r) - JINRAN_BM_KEYS
        if extra:
            bad.append('benming.%s 有不认识的字段 %s' % (k, sorted(extra)))
        if ('base' in r) == ('pick' in r):
            bad.append('benming.%s 要有 base 或 pick 其中一个' % k)
        ids = []
        if 'base' in r:
            if not (_is_int(r['base']) and r['base'] > 0):
                bad.append('benming.%s.base 要是正整数' % k)
            else:
                ids.append(r['base'])
        for f in ('up', 'forms', 'pick', 'side'):
            if f in r:
                v = r[f]
                if not (isinstance(v, list) and v and all(_is_int(x) and x > 0 for x in v)):
                    bad.append('benming.%s.%s 要是非空正整数列表' % (k, f))
                else:
                    ids += v
        for b in ids:
            if b in owner and owner[b] != k:
                bad.append('底本 %d 同时在 benming.%s 和 benming.%s（本命一人一件）' % (b, owner[b], k))
            owner[b] = k
            # 底本要是法宝、有每级属性、专属要含这个人（转换产物在时；代码补的读源码常量，T913）
            if b in r.get('side', []):
                continue  # 副件不是本命（西西卡带土的面具）
            if b in JINRAN_CODE_ARMORS or armors is not None:
                a = jinran_code_armor(b) if b in JINRAN_CODE_ARMORS else armors.get(b)
                if a is None:
                    bad.append('benming.%s 的底本 %d 在 Armors 里不存在' % (k, b))
                    continue
                meta = a.get('meta', {})
                req = [x.strip() for x in str(meta.get('req_actors', '')).split(',') if x.strip()]
                if 'Magic Weapon' not in meta or int(k) not in [int(x) for x in req if x.isdigit()]:
                    bad.append('benming.%s 的底本 %d 不是这个人的专属法宝' % (k, b))
                gaps = jinran_fabao_gaps(meta)
                if gaps:
                    bad.append('benming.%s 的底本 %d 缺%s' % (k, b, '、'.join(gaps)))
    return bad


def check_jinran(_args) -> bool:
    return _run_table('jinran.json', jinran_rules)


# alien_gear.json：XTianqiAlienGear（levels、level_order、late_only、costs、new_affixes）、XTianqiAlienAffix（effects）

ALIEN_PCT_FIELDS = {('thrift', 'cost'), ('thrift', 'heal'), ('venom', 'chance'), ('again', 'taken')}


def alien_gear_rules(table: dict, rewards: dict = None) -> list:
    bad, check = _checker()
    levels = {k: v for k, v in table.get('levels', {}).items() if k != '_note'}
    for k, lv in levels.items():
        if not isinstance(lv, dict):
            check('异化级是字典：' + k, False, lv)
            continue
        if 'rate' in lv:
            check('异化几率在 0～1：' + k, _is_num(lv['rate']) and 0 <= lv['rate'] <= 1, lv['rate'])
        if 'energy' in lv:
            check('分解能量是正整数：' + k, _is_int(lv['energy']) and lv['energy'] > 0, lv['energy'])
        if 'refund' in lv:
            check('净化退还是非负整数：' + k, _is_int(lv['refund']) and lv['refund'] >= 0, lv['refund'])
            if _is_int(lv.get('energy')) and _is_int(lv['refund']):
                check('净化退还不超过分解能量：' + k, lv['refund'] <= lv['energy'], [lv['refund'], lv['energy']])
        if 'name' in lv:
            check('级名非空：' + k, isinstance(lv['name'], str) and lv['name'] != '', lv['name'])
    order = table.get('level_order')
    if order is not None and levels:
        check('level_order 不重复', len(order) == len(set(order)), order)
        check('level_order 都在 levels 里', all(k in levels for k in order), [k for k in order if k not in levels])
        check('levels 都排进 level_order', all(k in order for k in levels), [k for k in levels if k not in order])
        rates = [levels[k].get('rate') for k in order if k in levels and isinstance(levels[k], dict)]
        if all(_is_num(r) for r in rates):
            check('异化几率随级不降', all(rates[i] <= rates[i + 1] for i in range(len(rates) - 1)), rates)
        en = [levels[k].get('energy') for k in order if k in levels and isinstance(levels[k], dict)]
        if all(_is_int(e) for e in en):
            check('分解能量随级不降', all(en[i] <= en[i + 1] for i in range(len(en) - 1)), en)
    late = table.get('late_only', {})
    if 'min_level' in late and levels:
        check('late_only.min_level 在 levels 里', late['min_level'] in levels, late['min_level'])
    for k, v in table.get('costs', {}).items():
        if k != '_note':
            check('工坊花费是非负整数：' + k, _is_int(v) and v >= 0, v)
    new = {k for k in table.get('new_affixes', {}) if k != '_note'}
    n_lv = len(order) if isinstance(order, list) else 0
    for key, fx in table.get('effects', {}).items():
        if key == '_note':
            continue
        if new:
            check('effects 的词条在 new_affixes 里：' + key, key in new, key)
        if not isinstance(fx, dict):
            continue
        for f, v in fx.items():
            vals = v if isinstance(v, list) else [v]
            check('effects 数值都是非负数：%s.%s' % (key, f), vals and all(_is_num(x) and x >= 0 for x in vals), v)
            if isinstance(v, list) and n_lv:
                check('effects 分级数组 %d 个（同 level_order）：%s.%s' % (n_lv, key, f), len(v) == n_lv, len(v))
            if (key, f) in ALIEN_PCT_FIELDS and all(_is_num(x) for x in vals):
                check('effects 百分比在 0～100：%s.%s' % (key, f), all(0 <= x <= 100 for x in vals), v)
            if (key, f) in (('again', 'every'), ('dying', 'per_battle')) and all(_is_num(x) for x in vals):
                check('effects 至少 1：%s.%s' % (key, f), all(x >= 1 for x in vals), v)
    # 跨表：词条键要在 rewards.json 的 finale.lines 里（XTianqiAlienGear.line_keys 从那里取）
    lines = (rewards or {}).get('finale', {}).get('lines', {})
    known = {k for ks in lines.values() if isinstance(ks, list) for k in ks}
    if known:
        miss = [k for k in late.get('keys', []) if k not in known]
        check('late_only.keys 在 rewards.json 的 finale.lines 里', not miss, miss)
        miss = sorted(k for k in new if k not in known)
        check('new_affixes 在 rewards.json 的 finale.lines 里', not miss, miss)
    return bad


def check_alien_gear(_args) -> bool:
    return _run_table('alien_gear.json', lambda t: alien_gear_rules(t, _load_opt('rewards.json')))


# abyss_shelves.json：XTianqiMerchant（treasure／collection 两档：cost、rare_cost、layer、min_tier、min_quality）

ABYSS_SHELVES = ('treasure', 'collection')


def abyss_shelves_rules(table: dict, affix: dict = None, qualities: list = None) -> list:
    bad, check = _checker()
    layers = affix_layer_keys(affix) if affix else []
    tiers = affix_tier_ids(affix) if affix else []
    for k in ABYSS_SHELVES:
        sh = table.get(k)
        if sh is None:
            continue
        if not isinstance(sh, dict):
            check('货架是字典：' + k, False, sh)
            continue
        for c in ('cost', 'rare_cost'):
            if c in sh:
                check('%s.%s 是非负整数' % (k, c), _is_int(sh[c]) and sh[c] >= 0, sh[c])
        if _is_int(sh.get('cost')) and _is_int(sh.get('rare_cost')):
            check('%s 稀有价不低于原价' % k, sh['rare_cost'] >= sh['cost'], [sh['cost'], sh['rare_cost']])
        if 'layer' in sh and layers:
            check('%s.layer 在 affix_table 的 layers 里' % k, sh['layer'] in layers, '%s 不在 %s' % (sh['layer'], layers))
        if 'min_tier' in sh:
            check('%s.min_tier 是正整数' % k, _is_int(sh['min_tier']) and sh['min_tier'] > 0, sh['min_tier'])
            if tiers:
                check('%s.min_tier 在 affix_table 的 tiers 里' % k, sh['min_tier'] in tiers, '%s 不在 %s' % (sh['min_tier'], tiers))
        if 'min_quality' in sh and qualities:
            check('%s.min_quality 在 QUALITY_KEYS 里' % k, sh['min_quality'] in qualities, '%s 不在 %s' % (sh['min_quality'], qualities))
    return bad


def check_abyss_shelves(_args) -> bool:
    return _run_table('abyss_shelves.json',
                      lambda t: abyss_shelves_rules(t, _load_opt('affix_table.json'), quality_keys()))


# abyss_gear.json：XTianqiAbyss（T928 启封深渊覆盖层）＋两条门禁：深渊货架不得为空、货架和深渊怪掉落里不得有没人能穿的

_DROP_LINE = re.compile(r'(?im)^\s*(Weapon|Armor)\s+(\d+):\s*([\d.]+)%')


def _gd_ints(path: Path, name: str) -> set:
    """从 .gd 里取一个整数数组常量"""
    m = re.search(r'const %s\s*:?=\s*\[([^\]]*)\]' % name, path.read_text(encoding='utf-8'))
    if not m:
        raise ValueError('%s 里找不到 %s' % (path.name, name))
    return {int(x) for x in re.findall(r'\d+', m.group(1))}


def abyss_gear_rules(table: dict, db_dir: Path = None, new_weapons: dict = None) -> list:
    """new_weapons：abyss_weapons.json 的内容，不给就读工程里那份（表外武器掉落要登记过，货架上的每把也要有怪掉）"""
    bad, check = _checker()
    new_rows = {w['id']: w for w in ((_load_opt('abyss_weapons.json') if new_weapons is None else new_weapons) or {}).get('weapons', [])}
    db_dir = Path(db_dir) if db_dir else DB_DIR
    need = [db_dir / (n + '.json') for n in ('CodexMerchants', 'Weapons', 'Armors', 'Enemies', 'Classes')]
    if not all(f.is_file() for f in need):
        return bad
    merch, weapons, armors, enemies, classes = (json.loads(f.read_text(encoding='utf-8')) for f in need)
    core = TIANQI_GEAR_GD.parent
    slots = _gd_ints(core / 'tianqi_gear.gd', 'ORDER')
    retired = _gd_ints(core / 'tianqi_weapon_rework.gd', 'WEAPONS')
    can = {51: set(), 52: set()}
    for c in classes:
        for t in (c or {}).get('traits', []):
            if t.get('code') in can:
                can[t['code']].add(int(t['dataId']))
    removed = set(table.get('remove', []))
    check('remove 不重复', len(removed) == len(table.get('remove', [])))

    def why(key: str) -> str:
        """这件为什么不能用；能用返回空"""
        kind, _, num = key.partition(':')
        rows = {'weapon': weapons, 'armor': armors}.get(kind)
        if kind == 'weapon' and num.isdigit() and int(num) in new_rows:
            return '' if new_rows[int(num)].get('wtype') in can[51] else '没有职业能拿'
        if rows is None or not num.isdigit() or int(num) >= len(rows) or not rows[int(num)]:
            return '数据库里没有'
        r = rows[int(num)]
        if key in removed:
            return '在 remove 名单里'
        if kind == 'weapon':
            if int(num) in retired:
                return '启封停产的专武'
            return '' if int(r.get('wtypeId', 0)) in can[51] else '没有职业能拿'
        if int(r.get('etypeId', 0)) not in slots:
            return '启封没有这个栏位'
        return '' if int(r.get('atypeId', 0)) in can[52] else '没有职业能穿'

    shelves = table.get('shelves', {})
    routes = merch.get('routes', {})
    check('shelves 都是深渊商人路线图', all(m in routes for m in shelves), [m for m in shelves if m not in routes])
    foes = set()
    for m, r in routes.items():
        old = ['%s:%d' % ('weapon' if p['db'] == 'Weapons' else 'armor', p['id']) for p in r.get('pool', [])]
        pool = shelves[m] if m in shelves else [k for k in old if k not in removed]
        check('深渊货架不为空：图 %s' % m, bool(pool), pool)
        check('深渊货架不重复：图 %s' % m, len(set(pool)) == len(pool), pool)
        no = {k: why(k) for k in pool if why(k)}
        check('深渊货架没有没人能穿的：图 %s' % m, not no, no)
        foes |= set(r.get('enemyIds', []))
    drops = table.get('drops', {})
    for e in enemies:
        if not e:
            continue
        row = drops.get(str(e['id']), {})
        m = re.search(r'(?is)<Enemy Drops>(.*?)</Enemy Drops>', e.get('note', ''))
        old = ['%s:%s' % (a.lower(), b) for a, b, _ in _DROP_LINE.findall(m.group(1))] if m else []
        swap = row.get('swap', {})
        gone = [k for k in swap if k not in old]
        check('drops.swap 的旧件在这只怪的掉落行里：%d' % e['id'], not gone, gone)
        if e['id'] not in foes:
            continue
        now = [swap.get(k, k) for k in old if swap.get(k, k)] + [a[0] for a in row.get('add', [])]
        now += ['%s:%d' % ({2: 'weapon', 3: 'armor'}[d['kind']], d['dataId']) for d in e.get('dropItems', []) if d.get('kind') in (2, 3)]
        check('深渊怪原来掉装备的现在也掉：%d' % e['id'], bool(now) or not old, now)
        check('深渊怪掉落行不重复：%d' % e['id'], len(set(now)) == len(now), now)
        no = {k: why(k) for k in now if why(k)}
        check('深渊怪掉落没有没人能穿的：%d' % e['id'], not no, no)
        check('drops.add 是 [件, 0～100 的百分数]：%d' % e['id'],
              all(isinstance(a, list) and len(a) == 2 and _is_num(a[1]) and 0 < a[1] <= 100 for a in row.get('add', [])), row.get('add'))
    for w in new_rows.values():  # T931：表外武器上哪张图的货架，就由哪张图的怪掉，各一行
        if 'replace' in w:
            continue  # 原表就有的，来源没动
        at = [int(e) for e, row in drops.items() for a in row.get('add', []) if a[0] == 'weapon:%d' % w['id']]
        ids = routes.get(str(w.get('shelf')), {}).get('enemyIds', [])
        check('表外武器 %d 只由它货架那张图（%s）的一只怪掉' % (w['id'], w.get('shelf')), len(at) == 1 and at[0] in ids, at)
    fields = {'req_level', 'quality', 'note_remove', 'note_sub', 'note_add', 'desc', 'traits', 'suits', 'description'}
    for sec, rows in (('armors', armors), ('weapons', weapons)):
        for k, row in table.get(sec, {}).items():
            tag = '%s.%s' % (sec, k)
            rec = rows[int(k)] if k.isdigit() and int(k) < len(rows) else None
            check('%s 数据库里有' % tag, bool(rec))
            check('%s 字段认识、不空' % tag, bool(row) and set(row) <= fields, sorted(set(row) - fields))
            if not rec:
                continue
            if 'req_level' in row:
                check('%s.req_level 是正整数' % tag, _is_int(row['req_level']) and row['req_level'] > 0, row['req_level'])
            if 'quality' in row:
                check('%s.quality 只能是 8（不朽），原来比它低' % tag, row['quality'] == 8 and int(rec['meta'].get('quality', 0)) < 8, row['quality'])
            # 替换串对着原版备注试：原版的错字读表时已改（奥数→奥术），两种写法都试
            note = rec.get('note', '')
            for pat, _to in row.get('note_sub', []):
                check('%s.note_sub 命中原版备注' % tag, any(re.search('(?s)' + pat, n) for n in (note, note.replace('奥数', '奥术'))), pat)
            for pat in row.get('note_remove', []):
                check('%s.note_remove 命中原版备注' % tag, re.search(r'<\s*(?:%s)\s*(?::[^>]*)?>' % pat, note, re.I) is not None, pat)
    return bad


# abyss_weapons.json：XTianqiAbyssWeapons（T931 启封深渊新武器）。code → 要的参数（都是正整数）
ABYSS_WEAPON_FX = {
    'first_strike': ('pct',),
    'mirror': ('pct', 'max'),
    'stalk': ('pct',),
    'rampart': ('def_ignore', 'shield_pct'),
    'third_prayer': ('every', 'pct'),
    'iron_guard': ('hp_pct', 'turns', 'every'),
    'record': ('pct', 'max'),
    'stagger': ('pct',),
    'thunderfall': ('every', 'pct'),
    'skewer': ('pct', 'solo_pct'),
    'chain_blast': ('hits', 'pct'),
    'last_rite': ('pct',),
    'no_return': ('pct', 'max'),
    'butterfly': ('chance', 'step', 'pct'),
    # T932 28 层
    'scorch_eye': ('pct', 'max'),
    'quick_draw': ('pct', 'turns', 'cut'),
    'dragon_bite': ('pct', 'max'),
    'count_bone': ('turns', 'full'),
    'scorpion': ('turns', 'max', 'cut', 'pct'),
    'shatter': ('max', 'pct'),
    'halo': ('per_turn', 'max', 'pct'),
    'dread_wave': ('every', 'pct', 'turns', 'cut'),
    'aegis': ('turns', 'heal_pct', 'team'),
    'ember': ('pct', 'every'),
    'soul_burn': ('step', 'pct'),
    'silent_wind': ('need', 'cut'),
    'tide': ('tp', 'pct', 'max'),
    'await_thunder': ('pct', 'max'),
}
ABYSS_WEAPON_PCTS = ('hit_crit_pct', 'skill_pct', 'crit_dmg_pct', 'heal_pct', 'mhp_pct', 'damage_reduction_pct')
ABYSS_WEAPON_KEYS = {'id', 'name', 'wtype', 'template', 'icon', 'main', 'elements', 'element_pct', 'shelf', 'effect_name', 'effect_text', 'effect',
                     'level', 'replace', 'attack_element', 'attack_times', 'replace_attack', 'extra_lines'} | set(ABYSS_WEAPON_PCTS)
ABYSS_WEAPON_ELEMENTS = set(range(1, 10)) | {15}  # 15 风
# 沿用原表里拿不到的旧武器的名字（设计稿定的），别的不许和原表重名
ABYSS_WEAPON_OLD_NAMES = {'袭击者', '狩猎大弓', '流星蝴蝶剑'}


def abyss_weapons_rules(t: dict, db_dir: Path = None) -> list:
    bad, check = _checker()
    for k in ('level', 'quality', 'attack', 'agi', 'luk'):
        check('%s 是正整数' % k, _is_int(t.get(k)) and t[k] > 0, t.get(k))
    f = (db_dir or DB_DIR) / 'Weapons.json'
    db = json.loads(f.read_text(encoding='utf-8')) if f.is_file() else None
    ws = t.get('weapons', [])
    for key in ('id', 'name', 'effect_name'):
        v = [w.get(key) for w in ws]
        check('%s 不重复' % key, bool(v) and len(set(v)) == len(v), v)
    for w in ws:
        n = '武器 %s' % w.get('id')
        check(n + ' 没有不认识的键', set(w) <= ABYSS_WEAPON_KEYS, sorted(set(w) - ABYSS_WEAPON_KEYS))
        check(n + ' name、effect_name、effect_text 是非空文字', all(isinstance(w.get(k), str) and w[k] for k in ('name', 'effect_name', 'effect_text')))
        old = 'replace' in w  # 原表就有的武器整条换：来源不动，没有 shelf
        ints = ['id', 'icon', 'template'] + ([] if old else ['shelf']) + [k for k in ('level', 'attack_element', 'attack_times', 'replace_attack') if k in w]
        check(n + ' id、icon、template、shelf 等是正整数', all(_is_int(w.get(k)) and w[k] > 0 for k in ints), {k: w.get(k) for k in ints})
        check(n + ' replace 只写 true、不写 shelf', not old or (w['replace'] is True and 'shelf' not in w))
        check(n + ' attack_element 只给 replace 的', 'attack_element' not in w or (old and w['attack_element'] in ABYSS_WEAPON_ELEMENTS))
        check(n + ' extra_lines 是非空文字', 'extra_lines' not in w or (bool(w['extra_lines']) and all(isinstance(x, str) and x for x in w['extra_lines'])))
        check(n + ' wtype 1～12', _is_int(w.get('wtype')) and 1 <= w['wtype'] <= 12, w.get('wtype'))
        check(n + ' main 是 atk／mat', w.get('main') in ('atk', 'mat'), w.get('main'))
        el = w.get('elements')
        check(n + ' elements 是 1～9 或 15、最多两系、不重复', isinstance(el, list) and len(el) <= 2 and len(set(el)) == len(el) and all(_is_int(x) and x in ABYSS_WEAPON_ELEMENTS for x in el), el)
        check(n + ' element_pct 有系才有数', _is_int(w.get('element_pct')) and (w['element_pct'] > 0) == bool(el), w.get('element_pct'))
        for k in ABYSS_WEAPON_PCTS:
            check('%s %s 是 1～100 的整数' % (n, k), k not in w or (_is_int(w[k]) and 0 < w[k] <= 100), w.get(k))
        check(n + ' 有 hit_crit_pct', 'hit_crit_pct' in w)
        fx = w.get('effect') or {}
        code = fx.get('code')
        check(n + ' 特效代码认识', code in ABYSS_WEAPON_FX, code)
        need = ABYSS_WEAPON_FX.get(code, ())
        check(n + ' 特效参数齐、没多余、都是正整数', set(fx) == {'code'} | set(need) and all(_is_int(fx.get(k)) and fx[k] > 0 for k in need), fx)
        # 卡面写的数要和参数对得上（次数写成「第 2 次、第 3 次起」的除外）
        text = {int(x) for x in re.findall(r'\d+', str(w.get('effect_text', '')))}
        check(n + ' 卡面写了每个参数的数', {fx[k] for k in need if _is_int(fx.get(k))} <= text, [fx, w.get('effect_text')])
        if db:
            if old:
                src = db[w['id']] if _is_int(w.get('id')) and 0 < w['id'] < len(db) else None
                check(n + ' replace 的号在原表里，名字、类型、图标同原表', bool(src) and [src['name'], src['wtypeId'], src['iconIndex'], src['id']] == [w.get('name'), w.get('wtype'), w.get('icon'), w.get('template')],
                      [w.get('name'), src and src['name']])
                continue
            check(n + ' 号在原表之外', _is_int(w.get('id')) and w['id'] >= len(db), w.get('id'))
            tpl = db[w['template']] if _is_int(w.get('template')) and 0 < w['template'] < len(db) else None
            check(n + ' template 同类型、不是专武', bool(tpl) and tpl.get('wtypeId') == w.get('wtype') and '<req_actors' not in str(tpl.get('note', '')), w.get('template'))
            check(n + ' 不和原表重名', w.get('name') in ABYSS_WEAPON_OLD_NAMES or w.get('name') not in {x['name'] for x in db if x}, w.get('name'))
    return bad


def abyss_rec(sec: str, k, rec: dict, table=None) -> dict:
    """装备原件套上 abyss_gear.json 的覆盖（同 XTianqiAbyss._gear_rec，只做别的校验要看的：备注、元素增幅、套装）"""
    table = _load_opt('abyss_gear.json') if table is None else table
    row = ((table or {}).get(sec) or {}).get(str(k))
    if not row or not rec:
        return rec
    out = dict(rec)
    note = rec.get('note', '')
    for pat in row.get('note_remove', []):
        note = re.sub(r'<\s*(?:%s)\s*(?::[^>]*)?>' % pat, '', note, flags=re.I)
    for pat, to in row.get('note_sub', []):
        note = re.sub('(?s)' + pat, lambda _m, t=to: t, note)
    out['note'] = note + row.get('note_add', '')
    amp = {}
    for a, b in re.findall(r'(?i)<Element Amplify (\d+): *([+-]\d+)[%％]>', out['note']):
        amp[a] = amp.get(a, 0) + int(b) / 100
    out['yep'] = {**(rec.get('yep') or {}), 'elementAmplify': amp}
    if 'suits' in row:
        out['equipment'] = {**(rec.get('equipment') or {}), 'suits': row['suits']}
    return out


def check_abyss_gear(_args) -> bool:
    return _run_table('abyss_gear.json', abyss_gear_rules)


def abyss_six_rules(t: dict, db_dir: Path = None) -> list:
    """abyss_six.json：XTianqiAbyssSix（T949 深渊六式的获取途径）"""
    bad, check = _checker()
    d, pr, arts = t.get('drop', {}), t.get('price', {}), t.get('arts', [])
    check('drop.base、cap 在 0～1 且 base 不大于 cap', all(isinstance(d.get(k), (int, float)) for k in ('base', 'cap')) and 0 < d['base'] <= d['cap'] <= 1, d)
    check('price 是正整数，币种是人道意志碎片 2530', pr.get('item') == 2530 and all(_is_int(pr.get(k)) and pr[k] > 0 for k in ('boost', 'attach')), pr)
    check('六招', len(arts) == 6, len(arts))
    floors = [a.get('floor') for a in arts]
    check('层号递增不重复', floors == sorted(set(floors)), floors)
    ids = [a[p][0] for a in arts for p in ('book', 'boost', 'attach')]
    check('18 本书不重复', len(set(ids)) == len(ids) == 18, ids)
    root = db_dir or DB_DIR
    if (root / 'Items.json').is_file():
        items, troops = (json.loads((root / f).read_text(encoding='utf-8')) for f in ('Items.json', 'Troops.json'))
        for a in arts:
            n = '%s 层' % a.get('floor')
            for p in ('book', 'boost', 'attach'):
                check('%s %s 的书教的就是这一招' % (n, p), [e['dataId'] for e in items[a[p][0]]['effects'] if e['code'] == 43] == [a[p][1]], a[p])
            check(n + ' 敌群都是未知存在', bool(a['troops']) and all('【未知存在】' in troops[x]['name'] for x in a['troops']), a['troops'])
            f = root.parent / 'maps' / ('Map%03d.json' % a['map'])
            if f.is_file():
                used = {c['parameters'][1] for e in json.loads(f.read_text(encoding='utf-8'))['events'] if e for pg in e['pages'] for c in pg['list'] if c['code'] == 301 and c['parameters'][0] == 0}
                unknown = {x for x in used if '【未知存在】' in troops[x]['name']}
                check(n + ' 敌群和那张图里的未知存在一致', unknown == set(a['troops']), sorted(unknown))
    return bad


def check_abyss_weapons(_args) -> bool:
    return _run_table('abyss_weapons.json', abyss_weapons_rules)


# qiyin_equip.json：XTianqiQiyinEquip（armor.parts[部位].base_id／params、armor.atype、weapons[武器类型键]、artifact.base_id、quality_legacy、names）

def _params_ok(p) -> bool:
    return isinstance(p, list) and len(p) == RM_PARAMS and all(_is_num(x) and x >= 0 for x in p)


def qiyin_equip_rules(table: dict, gear: dict = None) -> list:
    bad, check = _checker()
    if 'quality_legacy' in table:
        check('quality_legacy 是非负整数', _is_int(table['quality_legacy']) and table['quality_legacy'] >= 0, table['quality_legacy'])
    armor = table.get('armor', {})
    if 'atype' in armor:
        check('armor.atype 是正整数', _is_int(armor['atype']) and armor['atype'] > 0, armor['atype'])
    if 'any_class' in armor:
        check('armor.any_class 是布尔', isinstance(armor['any_class'], bool), armor['any_class'])
    parts = {k: v for k, v in armor.get('parts', {}).items() if k != '_note'}
    rows = [('armor.parts.' + k, v) for k, v in parts.items()]
    weapons = {k: v for k, v in table.get('weapons', {}).items() if k != '_note'}
    rows += [('weapons.' + k, v) for k, v in weapons.items()]
    for where, row in rows:
        if not isinstance(row, dict):
            check('底子是字典：' + where, False, row)
            continue
        check('base_id 是正整数：' + where, _is_int(row.get('base_id')) and row['base_id'] > 0, row.get('base_id'))
        check('params 是 %d 个非负数：%s' % (RM_PARAMS, where), _params_ok(row.get('params')), row.get('params'))
    art = table.get('artifact')
    if isinstance(art, dict) and 'base_id' in art:
        check('artifact.base_id 是正整数', _is_int(art['base_id']) and art['base_id'] > 0, art['base_id'])
    for k in parts:
        check('部位键只有 %s：armor.parts 里有 %s' % ('、'.join(QIYIN_PARTS), k), k in QIYIN_PARTS)
    for k, v in table.get('names', {}).items():
        if k != '_note':
            check('names 是字符串：' + k, isinstance(v, str), v)
    # 跨表：qiyin_gear 的六个部位、各武器类型都要有底子（_make_set／_make_weapon 找不到就做不出来）
    if gear:
        if 'parts' in gear and 'parts' in armor:
            gp = [p.get('key') for p in gear['parts'] if isinstance(p, dict)]
            check('qiyin_gear 的部位都有底子', all(k in parts for k in gp), [k for k in gp if k not in parts])
            check('armor.parts 的部位在 qiyin_gear 的 parts 里', all(k in gp for k in parts), [k for k in parts if k not in gp])
        if 'weapon_types' in gear and 'weapons' in table:
            wt = [t.get('key') for t in gear['weapon_types'] if isinstance(t, dict)]
            check('qiyin_gear 的武器类型都有底子', all(k in weapons for k in wt), [k for k in wt if k not in weapons])
            check('weapons 的类型在 qiyin_gear 的 weapon_types 里', all(k in wt for k in weapons), [k for k in weapons if k not in wt])
    return bad


def check_qiyin_equip(_args) -> bool:
    return _run_table('qiyin_equip.json', lambda t: qiyin_equip_rules(t, _qiyin_load('gear')))


# qiyin_show.json：XTianqiQiyinShow（seals[印].glyph／color／accent、true_glow、各段 se／hold／dim／power…、art 路径）

SHOW_SECTIONS = ('set', 'weapon', 'true_seal', 'artifact', 'reveal', 'rift', 'dragon_cut')
SHOW_SECONDS = ('hold', 'flash', 'fade_out', 'step')
SHOW_SHAKE = ('power', 'speed', 'frames')


def qiyin_show_rules(table: dict, gear: dict = None) -> list:
    bad, check = _checker()
    seals = {k: v for k, v in table.get('seals', {}).items() if k != '_note'}
    if 'seals' in table:
        check('seals 七印齐全', sorted(seals) == sorted(QIYIN_SEALS), sorted(seals))
    for k, s in seals.items():
        if k not in QIYIN_SEALS:
            check('印键只有 %s：seals 里有 %s' % ('、'.join(QIYIN_SEALS), k), False)
        if not isinstance(s, dict):
            continue
        for c in ('color', 'accent'):
            if c in s:
                check('%s.%s 是 #RRGGBB' % (k, c), isinstance(s[c], str) and HEX_COLOR_RE.match(s[c]), s[c])
        if 'glyph' in s:
            check('%s.glyph 非空' % k, isinstance(s['glyph'], str) and s['glyph'] != '', s['glyph'])
    if 'true_glow' in table:
        check('true_glow 是 #RRGGBB', isinstance(table['true_glow'], str) and HEX_COLOR_RE.match(table['true_glow']), table['true_glow'])
    for sec in SHOW_SECTIONS:
        d = table.get(sec)
        if not isinstance(d, dict):
            continue
        for k in ('se', 'light_se'):
            if k in d:
                check('%s.%s 是字符串' % (sec, k), isinstance(d[k], str), d[k])
        for k in SHOW_SECONDS:
            if k in d:
                check('%s.%s 秒数非负' % (sec, k), _is_num(d[k]) and d[k] >= 0, d[k])
        if 'dim' in d:
            check('%s.dim 在 0～1' % sec, _is_num(d['dim']) and 0 <= d['dim'] <= 1, d['dim'])
        for k in SHOW_SHAKE:
            if k in d:
                check('%s.%s 是正整数' % (sec, k), _is_int(d[k]) and d[k] > 0, d[k])
    for k, v in table.get('art', {}).items():
        if k != '_note':
            check('art.%s 是 res:// 路径' % k, isinstance(v, str) and v.startswith('res://'), v)
    if gear and 'seals' in gear and seals:
        gs = {s.get('key') for s in gear['seals'] if isinstance(s, dict)}
        miss = sorted(gs - set(seals))
        check('qiyin_gear 的印都有演出', not miss, miss)
    return bad


def check_qiyin_show(_args) -> bool:
    return _run_table('qiyin_show.json', lambda t: qiyin_show_rules(t, _qiyin_load('gear')))


# qiyin_dragon_run.json：XTianqiQiyinDragonRun（fight.troop／shell_enemy／rate／extra_actions／tone／name／battler、scenes、logs）

def qiyin_dragon_run_rules(table: dict) -> list:
    bad, check = _checker()
    f = table.get('fight', {})
    for k in ('troop', 'shell_enemy'):
        if k in f:
            check('fight.%s 是正整数' % k, _is_int(f[k]) and f[k] > 0, f[k])
    if 'extra_actions' in f:
        check('fight.extra_actions 是非负整数', _is_int(f['extra_actions']) and f['extra_actions'] >= 0, f['extra_actions'])
    if 'rate' in f:
        r = f['rate']
        check('fight.rate 是 %d 个正数' % RM_PARAMS,
              isinstance(r, list) and len(r) == RM_PARAMS and all(_is_num(x) and x > 0 for x in r), r)
    if 'tone' in f:
        t = f['tone']
        ok = isinstance(t, list) and len(t) == 4 and all(_is_num(x) for x in t)
        check('fight.tone 是四个数（红绿蓝 -255～255、灰 0～255）',
              ok and all(-255 <= x <= 255 for x in t[:3]) and 0 <= t[3] <= 255, t)
    for k in ('name', 'battler'):
        if k in f:
            check('fight.%s 非空' % k, isinstance(f[k], str) and f[k] != '', f[k])
    for k in ('open_reveal', 'segment_lock'):
        if k in f:
            check('fight.%s 是布尔' % k, isinstance(f[k], bool), f[k])
    for k, rows in table.get('scenes', {}).items():
        if k == '_note':
            continue
        ok = isinstance(rows, list) and rows and all(
            isinstance(r, list) and len(r) == 2 and all(isinstance(x, str) for x in r) for r in rows)
        check('scenes.%s 是 [说话人, 台词] 的列表' % k, ok, rows)
    for k, v in table.get('logs', {}).items():
        if k != '_note':
            check('logs.%s 是非空字符串' % k, isinstance(v, str) and v != '', v)
    return bad


def check_qiyin_dragon_run(_args) -> bool:
    return _run_table('qiyin_dragon_run.json', qiyin_dragon_run_rules)


# ---- T080 期四暗装填表（基础数值重构 v0.3）：base_line.json、gear_base.json、damage_ledger.json 的 phase4、balance_table 的两个新键、技能卡单段上限 ----

ROLE_NAMES = ('输出', '均衡', '坦克', '辅助')
SPEED_NAMES = ('快', '中', '慢')
LINE_HP, LINE_MP = 25.0, 25.0  # 标准线的生命、魔法倍数（base_line.json line 里的值，校验时再核对）


def cond_max(c: dict) -> float:
    """一条伤害条件「成立到最大」时的倍率（只减不加的不算：<1 当 1；自耗类 self_mp_frac 取它的 cap，它本身就是最大倍率）。"""
    i = c.get('if')
    if i == 'self_mp_frac':
        return min(1.0, float(c.get('cap', 1.0)))
    if 'steps' in c:
        m = max(float(x[1]) for x in c['steps'])
    elif 'mult' in c:
        m = float(c['mult'])
    elif 'cap' in c:
        cap = float(c['cap'])
        for v in c.get('cap_with', {}).values():
            cap = max(cap, float(v))
        m = 1.0 + cap
    else:
        m = 1.0
    return max(1.0, m)


def skill_weight(d: dict) -> float:
    """技能伤害里属性权重的合计，折到标准角色：生命、魔法上限按标准线是攻击的 25 倍；max_of 再加 1。"""
    w = 0.0
    for k, v in d.get('stats', {'atk': 1}).items():
        w += float(v) * (LINE_HP if k == 'mhp' else LINE_MP if k == 'mmp' else 1.0)
    if 'max_of' in d:
        w += 1.0
    return w


def tier_of(rework: dict, actor) -> str:
    t = rework.get('tiers', {})
    a = int(actor)
    if a in [int(x) for x in t.get(SUPER, [])]:
        return SUPER
    if a in [int(x) for x in t.get(STRONG, [])]:
        return STRONG
    if a in [int(x) for x in t.get('不开放', [])]:
        return '不开放'
    return WEAK


def single_hit_effective(rework: dict, sid: str, row: dict) -> float:
    """单段有效系数 ＝ 卡上的系数 × Σ属性权重 × 这一段能同时成立的技能条件倍率（技能行 conds＋角色行带 skills 过滤且点到本招的 conds；不带 skills 过滤的角色行 conds 是伤池，不乘进单段有效系数）÷ cap_hits（T192／T641）。"""
    d = row['damage']
    m = 1.0
    for c in d.get('conds', []):
        m *= cond_max(c)
    a = row.get('actor')
    if a is not None:
        for c in rework.get('actors', {}).get(str(a), {}).get('conds', []):
            if 'skills' not in c or int(sid) not in [int(x) for x in c['skills']]:
                continue
            m *= cond_max(c)
    return float(d.get('coef', 0)) * skill_weight(d) * m / cap_hits(d)


def cap_hits(d: dict) -> float:
    """T192：卡上系数是「N 段合计」、由模块代码按段分的技能写 damage.cap_hits（段数），单段按合计÷段数算（同 XTianqiSkills.cap_hits）。"""
    return max(1.0, float(d.get('cap_hits', 1)))


def _tier_damage_mults(balance: dict = None) -> dict:
    """各档位出伤倍率（1＋balance_table.tiers.<档>.damage_dealt，缺表回落 1.0/1.5/2.5）。"""
    out = {WEAK: 1.0, STRONG: 1.5, SUPER: 2.5}
    if isinstance(balance, dict):
        tiers = balance.get('tiers', {})
        for t in (WEAK, STRONG, SUPER):
            if isinstance(tiers.get(t), dict) and 'damage_dealt' in tiers[t]:
                out[t] = 1.0 + float(tiers[t]['damage_dealt'])
    return out


def _is_pure_int(x) -> bool:
    return isinstance(x, int) and not isinstance(x, bool)


SUPER_BANDS_OUTPUT = {
    '常规': {'main': [8, 11], 'sub_max': 6, 'min_hits': 1},
    '爆发': {'main': [16, 20], 'sub_max': 10, 'min_hits': 2},
    '大招': {'main': [24, 30], 'sub_max': 16, 'min_hits': 3},
}
SUPER_BANDS_SUPPORT = {
    '常规': {'main': [5, 7]},
    '爆发': {'main': [11, 13]},
    '大招': {'main': [16, 20]},
}


def super_coef_bands_rules(rules: dict) -> list:
    """T641（T628 v1.1，Kyo 12-01 事项 125 全按推荐）：rules.super_coef_bands 结构与全整数校验（附则 E）。"""
    bad = []
    bands = rules.get('super_coef_bands')
    if not isinstance(bands, dict):
        return ['rules.super_coef_bands 缺失或不是字典（T628 v1.1 超强者含档区间表）']
    out = bands.get('output')
    if not isinstance(out, dict) or set(out) != set(SUPER_BANDS_OUTPUT):
        bad.append('rules.super_coef_bands.output 要含 常规／爆发／大招 三档，现在 %s' % (list(out) if isinstance(out, dict) else out))
    else:
        for k, want in SUPER_BANDS_OUTPUT.items():
            row = out.get(k)
            if not isinstance(row, dict) or row != want or not (
                isinstance(row.get('main'), list) and len(row['main']) == 2
                and all(_is_pure_int(x) for x in row['main'])
                and _is_pure_int(row.get('sub_max')) and _is_pure_int(row.get('min_hits'))
            ):
                bad.append('rules.super_coef_bands.output.%s 要是整数 %s，现在 %s' % (k, want, row))
    sup = bands.get('support')
    if not isinstance(sup, dict) or set(sup) != set(SUPER_BANDS_SUPPORT):
        bad.append('rules.super_coef_bands.support 要含 常规／爆发／大招 三档，现在 %s' % (list(sup) if isinstance(sup, dict) else sup))
    else:
        for k, want in SUPER_BANDS_SUPPORT.items():
            row = sup.get(k)
            if not isinstance(row, dict) or row != want or not (
                isinstance(row.get('main'), list) and len(row['main']) == 2
                and all(_is_pure_int(x) for x in row['main'])
            ):
                bad.append('rules.super_coef_bands.support.%s 要是整数 %s，现在 %s' % (k, want, row))
    cap_super = rules.get('single_hit_cap', {}).get(SUPER)
    if not _is_pure_int(bands.get('single_hit_max')) or bands.get('single_hit_max') != cap_super:
        bad.append('rules.super_coef_bands.single_hit_max 要是整数且等于 single_hit_cap.超强者(%s)，现在 %s' % (cap_super, bands.get('single_hit_max')))
    prep = bands.get('prep_bonus_per_turn')
    if not isinstance(prep, dict) or prep != {'main': 11, 'sub': 5} or not all(_is_pure_int(v) for v in prep.values()):
        bad.append('rules.super_coef_bands.prep_bonus_per_turn 要是整数 {main: 11, sub: 5}，现在 %s' % prep)
    if not _is_pure_int(bands.get('followup_max_per_turn')) or bands.get('followup_max_per_turn') != 3:
        bad.append('rules.super_coef_bands.followup_max_per_turn 要是整数 3，现在 %s' % bands.get('followup_max_per_turn'))
    return bad


def single_hit_cap_rules(rework: dict, balance: dict = None) -> list:
    """T080／T641（T628 K-A，Kyo 12-01 第 2 件改拦）：
    - rules.single_hit_cap 全整数 {弱者 8, 强者 11, 超强者 11}；single_hit_cap_incl_tier 为 [超强者]（含档口径，游戏表 11÷2.5＝4.4）。
    - 弱者、强者：原卡与 tune 覆盖后全查（不含档）；超强者：查 tune 覆盖后实表（含档，同 coef_integer_rules；原卡留 D189 前旧数）。
    - 超上限技能必须登记进 rules.single_hit_cap_pending 写理由，否则拦；已不超上限的必须从 pending 删掉。"""
    bad = []
    rules = rework.get('rules', {})
    cap = rules.get('single_hit_cap')
    if cap != {WEAK: 8, STRONG: 11, SUPER: 11} or not all(_is_pure_int(v) for v in cap.values()):
        bad.append('rules.single_hit_cap 要是 {弱者 8、强者 11、超强者 11}（D137／T641，整数），现在 %s' % cap)
        return bad
    incl = rules.get('single_hit_cap_incl_tier')
    if incl != [SUPER]:
        bad.append('rules.single_hit_cap_incl_tier 要是 ["超强者"]（T641 含档口径），现在 %s' % incl)
        return bad
    bad.extend(super_coef_bands_rules(rules))
    pending = rules.get('single_hit_cap_pending', {})
    if not isinstance(pending, dict):
        bad.append('rules.single_hit_cap_pending 要是字典，现在 %s' % type(pending).__name__)
        return bad
    for sid, reason in pending.items():
        if not isinstance(reason, str) or not reason.strip():
            bad.append('rules.single_hit_cap_pending[%s] 要写非空理由' % sid)
    mults = _tier_damage_mults(balance)
    incl_set = set(incl)

    def _scan_over(tbl: dict, tiers_allow: set) -> list:
        res = []
        for sid, row in tbl.get('skills', {}).items():
            if not str(sid).isdigit() or 'damage' not in row or 'flat' in row['damage'] or row.get('actor') is None:
                continue
            tier = tier_of(tbl, row['actor'])
            if tier not in cap or tier not in tiers_allow:
                continue
            eff = single_hit_effective(tbl, sid, row)
            tmult = mults[tier] if tier in incl_set else 1.0
            if eff * tmult > cap[tier] + 1e-6:
                res.append((sid, row['name'], tier, eff, eff * tmult, tier in incl_set))
        return res

    merged = apply_skill_tune(rework) if rework.get('tune') else rework
    # T643/T645：覆盖层解析后，已完成重标的招式退出临时上限。
    live_pending = merged.get('rules', {}).get('single_hit_cap_pending', {})
    over_merged = _scan_over(merged, {WEAK, STRONG, SUPER})
    over_base = _scan_over(rework, {WEAK, STRONG} - incl_set) if rework.get('tune') else []
    seen_over = set()
    for tag, rows in (('', over_base), ('tune 覆盖后：' if rework.get('tune') else '', over_merged)):
        for sid, name, tier, eff, paper, is_incl in rows:
            seen_over.add(sid)
            if sid not in live_pending:
                if is_incl:
                    bad.append('%sskills/%s %s（%s）单段有效系数 %.2f（含档 %.2f）超过上限 %s（游戏表 %.2f），要拆段（合计不变），或登记进 rules.single_hit_cap_pending 写理由'
                               % (tag, sid, name, tier, eff, paper, cap[tier], cap[tier] / mults[tier]))
                else:
                    bad.append('%sskills/%s %s（%s）单段有效系数 %.2f 超过上限 %s，要拆段（合计不变），或登记进 rules.single_hit_cap_pending 写理由'
                               % (tag, sid, name, tier, eff, cap[tier]))
    for sid in live_pending:
        if sid not in seen_over:
            bad.append('rules.single_hit_cap_pending 里的 %s 已经不超上限，把它从待拆名单里删掉' % sid)
    return bad


def super_coef_bands_report(rework: dict, balance: dict = None) -> list:
    """T641：超强者含档区间表非阻塞报告（T628 第五节：不加一招总系数上限，区间是设计口径，校验只报不拦）。"""
    merged = apply_skill_tune(rework) if rework.get('tune') else rework
    bands = merged.get('rules', {}).get('super_coef_bands', {})
    out_bands = bands.get('output', {})
    if not out_bands:
        return []
    tmult = _tier_damage_mults(balance)[SUPER]
    pending = merged.get('rules', {}).get('single_hit_cap_pending', {})
    up_map = {'常规': out_bands['常规']['main'][1], '爆发': out_bands['爆发']['main'][1],
              '大招': out_bands['大招']['main'][1], '终式': out_bands['大招']['main'][1]}
    sub_map = {'常规': out_bands['常规']['sub_max'], '爆发': out_bands['爆发']['sub_max'],
               '大招': out_bands['大招']['sub_max'], '终式': out_bands['大招']['sub_max']}
    cap_paper = float(bands.get('single_hit_max', 11))
    n_scan = n_over_single = n_over_band = 0
    for sid, row in merged.get('skills', {}).items():
        if not str(sid).isdigit() or 'damage' not in row or 'flat' in row['damage'] or row.get('actor') is None:
            continue
        if tier_of(merged, row['actor']) != SUPER:
            continue
        kind = str(row.get('kind') or '')
        base_kind = kind.replace('全体', '')
        if base_kind not in up_map:
            continue
        n_scan += 1
        d = row['damage']
        per_paper = single_hit_effective(merged, sid, row) * tmult
        if per_paper > cap_paper + 1e-6:
            n_over_single += 1
        hits = int(cap_hits(d))
        for q in row.get('seq') or []:
            if isinstance(q, dict) and q.get('op') in ('split_effects', 'keep_effects'):
                hits = max(hits, int(q.get('n', 1)))
        tot_paper = per_paper * hits
        lim = sub_map[base_kind] if '全体' in kind else up_map[base_kind]
        if tot_paper > lim + 1e-6:
            n_over_band += 1
    return ['T628 区间报告（只报不拦）：超强者主动伤害招 %d 条，单段含档 >%g 共 %d 条（待拆登记 %d 条），单段/已知分段合计超输出档上限 %d 条'
            % (n_scan, cap_paper, n_over_single, len(pending), n_over_band)]


def backtest_rules(base: dict, rework: dict) -> list:
    """回验（基础数值重构 v0.3 第四节第 4 条）：Σ(权重×本体属性)÷标准线攻击 对卡面系数，偏差超 ±10% 的必须在 backtest_notes 里有理由。"""
    bad = []
    line = base.get('line', {})
    hp_mult, mp_mult = float(line.get('hp_mult', LINE_HP)), float(line.get('mp_mult', LINE_MP))
    noted = {(int(n['skill']), int(n['actor'])) for n in base.get('backtest_notes', [])}
    seen = set()
    for sid, row in rework.get('skills', {}).items():
        d = row.get('damage')
        if not d or row.get('actor') is None or 'max_of' in d or not str(sid).isdigit():
            continue
        ac = base.get('actors', {}).get(str(row['actor']))
        if not ac:
            continue
        r = base['roles'][ac['role']]
        tw = {k: (v if isinstance(v, (int, float)) else float(v.get('mult', 1.0))) for k, v in ac.get('tweak', {}).items()}
        mult = {'mhp': hp_mult * r['hp'] * tw.get('mhp', 1.0), 'mmp': mp_mult * tw.get('mmp', 1.0),
                'def': r['def'] * tw.get('def', 1.0), 'mdf': r['def'] * tw.get('mdf', 1.0),
                'agi': base['speed'][ac['speed']] * tw.get('agi', 1.0)}
        nom = new = 0.0
        for k, w in d.get('stats', {'atk': 1}).items():
            nom += float(w) * (hp_mult if k == 'mhp' else mp_mult if k == 'mmp' else 1.0)
            new += float(w) * mult.get(k, tw.get(k, 1.0))
        dev = new / nom - 1.0
        if abs(dev) > 0.1 + 1e-9:
            seen.add((int(sid), int(row['actor'])))
            if (int(sid), int(row['actor'])) not in noted:
                bad.append('回验：技能 %s %s（%s）偏差 %+.1f%%，超过 ±10%%，要改微调或权重，或在 backtest_notes 写理由' % (sid, row['name'], ac['name'], dev * 100))
    for k in sorted(noted - seen):
        bad.append('backtest_notes 里的 技能 %s／角色 %s 回验已经不超 ±10%%，删掉这条理由' % k)
    return bad


def stat_fold_rules(sf) -> list:
    """T870：副属性折算表。panel 四项是正整数；pct 三项是 100～500、取到 10 的整数百分比，而且正好等于由 panel 重算的值。"""
    if not isinstance(sf, dict):
        return ['stat_fold 要是对象（T870 副属性折算表）']
    bad = []
    panel, pct = sf.get('panel'), sf.get('pct')
    whole = lambda v: isinstance(v, int) and not isinstance(v, bool) and v > 0
    if not isinstance(panel, dict) or set(panel) != {'main', 'off', 'agi', 'luk'} or not all(whole(v) for v in panel.values()):
        return ['stat_fold.panel 要正好是 main、off、agi、luk 四个正整数：%r' % (panel,)]
    if not isinstance(pct, dict) or set(pct) != {'agi', 'luk', 'pair'}:
        return ['stat_fold.pct 要正好是 agi、luk、pair 三项：%r' % (pct,)]
    m = panel['main']
    want = {'agi': m / panel['agi'], 'luk': m / panel['luk'], 'pair': 2 * m / (m + panel['off'])}
    for k, v in pct.items():
        if not whole(v) or v % 10 or not 100 <= v <= 500:
            bad.append('stat_fold.pct.%s 要是 100～500、取到 10 的整数百分比：%r' % (k, v))
        elif v != int(want[k] * 10 + 0.5) * 10:
            bad.append('stat_fold.pct.%s=%s 和 panel 重算的 %d 对不上' % (k, v, int(want[k] * 10 + 0.5) * 10))
    return bad


def base_line_rules(table: dict, rework: dict = None) -> list:
    bad = []
    line = table.get('line', {})
    for k in ('A0', 'A1', 'hp_mult', 'mp_mult'):
        if not isinstance(line.get(k), (int, float)) or line[k] <= 0:
            bad.append('line.%s 要是正数' % k)
    if (line.get('hp_mult'), line.get('mp_mult')) != (LINE_HP, LINE_MP):
        bad.append('line.hp_mult／mp_mult 起点都是 25（技能卡的权重按这个折的），现在 %s／%s' % (line.get('hp_mult'), line.get('mp_mult')))
    bad.extend(stat_fold_rules(table.get('stat_fold')))
    roles = table.get('roles', {})
    if set(roles) != set(ROLE_NAMES):
        bad.append('roles 要正好是 %s' % '、'.join(ROLE_NAMES))
    speed = table.get('speed', {})
    if set(speed) != set(SPEED_NAMES):
        bad.append('speed 要正好是 %s' % '、'.join(SPEED_NAMES))
    for k, v in list(roles.items()):
        for f in ('hp', 'def'):
            if not 0.8 <= float(v.get(f, 0)) <= 1.2:
                bad.append('roles.%s.%s 要在 0.8～1.2（职责浮动 ±20%%）' % (k, f))
    for k, v in speed.items():
        if not 0.8 <= float(v) <= 1.2:
            bad.append('speed.%s 要在 0.8～1.2' % k)
    lo, hi = table.get('tweak_range', [0.8, 1.2])
    actors = table.get('actors', {})
    for aid, a in actors.items():
        if not str(aid).isdigit():
            bad.append('actors 键要是角色号：%s' % aid)
            continue
        if a.get('role') not in ROLE_NAMES:
            bad.append('actors/%s 职责要是 %s' % (aid, '／'.join(ROLE_NAMES)))
        if a.get('speed') not in SPEED_NAMES:
            bad.append('actors/%s 速度档要是 %s' % (aid, '／'.join(SPEED_NAMES)))
        for stat, tw in a.get('tweak', {}).items():
            if stat not in ('mhp', 'mmp', 'atk', 'def', 'mat', 'mdf', 'agi', 'luk'):
                bad.append('actors/%s 微调的项不认识：%s' % (aid, stat))
            if not isinstance(tw, dict) or not lo <= float(tw.get('mult', 0)) <= hi or not tw.get('reason'):
                bad.append('actors/%s 微调 %s 要写成 {mult: 0.8～1.2, reason: 理由}' % (aid, stat))
    for u in table.get('unclear', []):
        if str(u) not in actors:
            bad.append('unclear 里的 %s 不在 actors 里' % u)
    if rework is not None:
        t = rework.get('tiers', {})
        for tier in (SUPER, STRONG):
            for i in t.get(tier, []):
                row = actors.get(str(i)) or table.get('placeholders', {}).get(str(i), {})  # T922：芙空、咩咩子的三格在 placeholders 段
                if not row or '待定' in (row.get('role'), row.get('speed')):
                    bad.append('%s名单里的 %s 没有在 base_line.actors 里填三格' % (tier, i))
        for i in t.get('不开放', []):
            if str(i) in actors:
                bad.append('不开放的角色 %s 不填 base_line.actors' % i)
        bad += backtest_rules(table, rework)
    return bad


def apply_base_tune(table: dict) -> tuple:
    """游戏里开着 XTianqiBase.TUNE_D189 时读到的本体成长：tune.<键>.actors.<id>.tweak 逐项代替 actors.<id>.tweak（XTianqiBase.actor_mult）。
    返回 (合并后的表, 覆盖层自己的问题)。覆盖层的值游戏按数读，合并时折成 {mult, reason} 好让 base_line_rules 照常查范围（T163 甲核 P3-2）。"""
    import copy
    out = copy.deepcopy(table)
    bad = []
    stats = ('mhp', 'mmp', 'atk', 'def', 'mat', 'mdf', 'agi', 'luk')
    for key in TUNE_KEYS:
        for aid, row in table.get('tune', {}).get(key, {}).get('actors', {}).items():
            if str(aid).startswith('_'):
                continue
            if str(aid) not in out.get('actors', {}):
                bad.append('tune.%s.actors/%s 不在 actors 里' % (key, aid))
                continue
            tw = out['actors'][str(aid)].setdefault('tweak', {})
            for st, v in row.get('tweak', {}).items():
                if st not in stats or isinstance(v, bool) or not isinstance(v, (int, float)):
                    bad.append('tune.%s.actors/%s 微调要写成 属性: 数（游戏按数读）：%s=%r' % (key, aid, st, v))
                    continue
                tw[st] = {'mult': float(v), 'reason': row.get('_note') or 'tune.%s' % key}
    return out, bad


def check_base_line(_args) -> bool:
    if not (DATA_DIR / 'base_line.json').is_file():
        print('跳过：没有 base_line.json')
        return True
    rework = _load_opt('skill_rework.json')
    tuned = apply_skill_tune(rework) if rework else None

    def rules(t):
        bad = base_line_rules(t, rework)
        if not t.get('tune') and not (rework or {}).get('tune'):
            return bad
        tb, tune_bad = apply_base_tune(t)
        tuned_bad = base_line_rules(tb, tuned if tuned is not None else rework)
        # T191：回验理由只要覆盖前或覆盖后有一边用得上就留（取整改了权重比例，偏差只在覆盖后超 ±10%）；两边都用不上才报多余
        stale = 'backtest_notes 里的'
        both = {b for b in bad if b.startswith(stale)} & {b for b in tuned_bad if b.startswith(stale)}
        bad = [b for b in bad if not b.startswith(stale) or b in both]
        tuned_bad = [b for b in tuned_bad if not b.startswith(stale) or b in both]
        return bad + ['tune 覆盖后：' + b for b in tune_bad + tuned_bad if b not in bad]
    return _run_table('base_line.json', rules)


def gear_base_rules(table: dict, base: dict = None) -> list:
    bad = []
    slots = table.get('slots', {})
    if len(slots) != 10:
        bad.append('slots 要 10 个部位（武器、副手、头部、盔甲、护手、腰带、裤子、鞋子、项链、戒指），现在 %d 个' % len(slots))
    etypes = [v.get('etype') for v in slots.values()]
    if sorted(etypes) != list(range(1, 11)):
        bad.append('slots 的 etype 要正好是 1～10 各一个：%s' % etypes)
    tot = {k: 0.0 for k in ('atk', 'hp', 'def', 'agi', 'luk')}
    for name, v in slots.items():
        for k in tot:
            tot[k] += float(v.get(k, 0))
        for k in v:
            if k not in tot and k != 'etype':
                bad.append('slots/%s 不认识的项 %s' % (name, k))
    for k, (lo, hi) in table.get('slot_totals_range', {}).items():
        if not lo - 1e-9 <= tot.get(k, 0) <= hi + 1e-9:
            bad.append('全身合计 %s ＝ %.2f，不在 %s～%s' % (k, tot.get(k, 0), lo, hi))
    keys = ['putong', 'youxiu', 'jingliang', 'shishi', 'chuanshuo', 'buxiu', 'shenhua']
    try:
        keys = quality_keys()
    except Exception:
        pass
    g = table.get('grades', {})
    if list(g) != keys:
        bad.append('grades 的键要同 tianqi_affix_roll.gd 的 QUALITY_KEYS：%s' % keys)
    else:
        vals = [float(g[k]) for k in keys]
        step = float(table.get('grade_step_min', 0.2))
        for a, b in zip(vals, vals[1:]):
            if b - a < step - 1e-9:
                bad.append('品质系数相邻两档至少差 %s：%s' % (step, vals))
                break
        if vals[-1] > vals[0] * float(table.get('grade_max_over_min', 3.5)) + 1e-9:
            bad.append('神话不超过普通的 %s 倍：%s' % (table.get('grade_max_over_min', 3.5), vals))
    ratio = table.get('ratio', {})
    if sorted(int(k) for k in ratio) != list(range(0, 91)):
        bad.append('ratio 要有装备等级 0～90 各一行')
    prev = None
    for k in sorted(ratio, key=int):
        row = ratio[k]
        if set(row) != {'atk', 'hp', 'def', 'agi', 'luk'} or not all(float(v) > 0 for v in row.values()):
            bad.append('ratio/%s 要有 atk、hp、def、agi、luk 五个正数' % k)
        elif int(k) >= 20 and not all(3.0 <= float(v) <= 8.0 for v in row.values()):
            bad.append('ratio/%s 超出常理范围 3～8（原版弱者本体约是标准线的六分之一）：%s' % (k, row))
    q = table.get('qiyin', {})
    if q.get('level') != 80 or q.get('first_kill_level') != 75 or q.get('grade') != 'shenhua' or q.get('weapon_and_true_seal_mult') != 1.1:
        bad.append('qiyin 要写 80 级神话、首杀 75 级、武器和真印 ×1.1（qiyin_gear.json 的规则）：%s' % q)
    return bad


def check_gear_base(_args) -> bool:
    return _run_table('gear_base.json', gear_base_rules)


def ledger_phase4_rules(table: dict, balance: dict = None) -> list:
    bad = []
    p4 = table.get('phase4')
    if not isinstance(p4, dict):
        return ['damage_ledger.json 要有 phase4 小节']
    now = {r['id']: r for r in table.get('derived', [])}
    rows = p4.get('derived_qiyin', [])
    if [r['id'] for r in rows] != [i for i in now if i.startswith('qiyin.')]:
        bad.append('phase4.derived_qiyin 要正好是 derived 里的七印 4 行（同序）')
    for r in rows:
        cur = now.get(r['id'])
        if cur is not None and any(r.get(k) != cur.get(k) for k in ('per_turn', 'ratio', 'enforced')):
            bad.append('phase4.derived_qiyin/%s 要照 derived 现值，一个不改（D16）' % r['id'])
    mods = [r['id'] for r in p4.get('derived_module', [])]
    if mods != [i for i in now if i.startswith('module.')]:
        bad.append('phase4.derived_module 要正好是 derived 里的全部 module.* 行（同序）：%s' % mods)
    if p4.get('nine_crit_dmg_cap') != 0.3:
        bad.append('phase4.nine_crit_dmg_cap 要是 0.3（九线爆伤合计封顶 +30%）')
    if p4.get('secret_slot') != 0.15:
        bad.append('phase4.secret_slot 要是 0.15（D274① 秘籍每格上限 +15%，原 D203 +8% 已改）')
    if p4.get('brand', {}).get('id') != 'brand':
        bad.append('phase4.brand 要登记烙印一行')
    sc = table.get('split_caps')
    if not isinstance(sc, dict):
        bad.append('damage_ledger.json 要有 split_caps 小节（T530 九线分池）')
    else:
        for sec in ('lines', 'affix_def', 'regen', 'def_ignore', 'immunity_fold'):
            if not isinstance(sc.get(sec), dict):
                bad.append('split_caps.%s 要是对象' % sec)
        reg = sc.get('regen', {})
        if isinstance(reg, dict):
            parts = [reg.get(k) for k in ('affix_pct', 'orb_pct', 'suit_pct', 'aura_pct', 'actor_pct')]
            tot = reg.get('total_pct')
            if not all(isinstance(v, int) and not isinstance(v, bool) and v >= 0 for v in parts + [tot]):
                bad.append('split_caps.regen 各项和 total_pct 要是非负整数')
            elif sum(parts) != tot or tot != 81:
                bad.append('split_caps.regen 各线之和要等于 total_pct=81（九.7甲＋Kyo 11-26 事项81 长生宝珠 45）：%s' % reg)
        di = sc.get('def_ignore', {})
        if isinstance(di, dict):
            if di.get('percent_pen_ratio') != 4 or di.get('percent_pen_cap_pct') != 15:
                bad.append('split_caps.def_ignore 旧百分比穿透须为 4:1、上限 15%%（九.9甲）：%s' % di)
            if di.get('total_cap_pct') != 40 or di.get('ataraxia_cap_pct') != 45:
                bad.append('split_caps.def_ignore 无视防御合计上限须为 40%%/杰作 45%%（21②）：%s' % di)
        ad = sc.get('affix_def', {})
        if isinstance(ad, dict):
            if ad.get('damage_reduction_pct') != 25 or ad.get('element_resist_pct') != 40 or ad.get('hrg_pct') != 15 or 'lifesteal_per_cast_pct' in ad or ad.get('offense_uncapped') is not True:
                bad.append('split_caps.affix_def 数值须对齐 v0.16 六.4／九.8：%s' % ad)
        imm = sc.get('immunity_fold', {})
        if isinstance(imm, dict):
            if imm.get('weapon_ids') != [] or imm.get('resist_pct') != 30:
                bad.append('split_caps.immunity_fold 免疫武器表须为空（T771 专武停产）、折 30%%：%s' % imm)
        selfl = sc.get('lines', {}).get('self') if isinstance(sc.get('lines'), dict) else None
        if not isinstance(selfl, dict) or [selfl.get(k) for k in ('skill_pct', 'element_pct', 'bonus_pct', 'crit_pct', 'element_resist_pct')] != [30, 30, 30, 50, 10]:
            bad.append('split_caps.lines.self 角色自带硬顶须为技能／元素／终伤 30、爆伤 50、元素减伤 10（v0.16 第三节／T530 R2／T693）：%s' % selfl)
        bms = sc.get('boss_mech_flat_states')
        if not isinstance(bms, list) or not all(isinstance(x, int) and not isinstance(x, bool) for x in bms):
            bad.append('split_caps.boss_mech_flat_states 要是整数数组')
    return bad


def check_ledger_phase4(_args) -> bool:
    return _run_table('damage_ledger.json', ledger_phase4_rules)


def combat_rules_phase4_rules(table: dict) -> list:
    bad = []
    cr = table.get('combat_rules', {})
    k = cr.get('base_damage')
    # T996（D569）：去掉天启注视压制，base_damage 改为 1.0（允许 0.05～1.0 含 1.0，整数百分比）；enemy_hp_pct 80
    if (not isinstance(k, (int, float)) or isinstance(k, bool) or not 0.05 <= float(k) <= 1.0
            or abs(float(k) * 100 - round(float(k) * 100)) > 1e-9):
        bad.append('combat_rules.base_damage（K）要在 0.05～1.0（含 1.0）、写整数百分比（如 1.0＝100%%）：%s' % k)
    hp = cr.get('enemy_hp_pct', 100)
    if not isinstance(hp, int) or isinstance(hp, bool) or not 10 <= hp <= 100:
        bad.append('combat_rules.enemy_hp_pct（天启篇敌人生命统一折算）要是 10～100 的整数百分比（T996 定 80）：%s' % hp)
    u = cr.get('boss_hp_temp_unit')
    if not isinstance(u, dict) or set(u) != {'crit', 'no_crit'}:
        bad.append('combat_rules.boss_hp_temp_unit 要是 {crit, no_crit} 两个数')
    else:
        for kk, v in u.items():
            # T241（D222 丙）：U 改整数百分比，先填 100＝不打折，标定后约 20～30
            if not isinstance(v, int) or isinstance(v, bool) or not 10 <= v <= 100:
                bad.append('combat_rules.boss_hp_temp_unit.%s 要是 10～100 的整数百分比（先填 100，标定后约 20～30）：%s' % (kk, v))
    cap = cr.get('boss_neg_hrg_cap_pct')
    if cap is not None and (not isinstance(cap, int) or isinstance(cap, bool) or not 1 <= cap <= 100):
        bad.append('combat_rules.boss_neg_hrg_cap_pct 要是 1～100 的整数百分比：%r' % (cap,))
    dl = cr.get('debuff_luck')  # T1020
    num = lambda v: isinstance(v, int) and not isinstance(v, bool)
    if not isinstance(dl, dict) or not num(dl.get('swing_pct')) or not 0 <= dl['swing_pct'] <= 100:
        bad.append('combat_rules.debuff_luck.swing_pct 要是 0～100 的整数百分比：%r' % (dl,))
    else:
        std = dl.get('std')
        if (not isinstance(std, list) or not std or not all(isinstance(r, list) and len(r) == 2 and num(r[0]) and num(r[1]) and r[1] > 0 for r in std)
                or [r[0] for r in std] != sorted({r[0] for r in std})):
            bad.append('combat_rules.debuff_luck.std 要是 [[层, 幸运], …]，层从小到大不重复、幸运是正整数：%r' % (std,))
    if 'boss_neg_hrg_cap_extdot_states' in cr:  # T944：不再点名，由 XExtDot.life_share 从换算表和公式认
        bad.append('combat_rules.boss_neg_hrg_cap_extdot_states 已停用（T944），删掉这一行')
    return bad


LUCK_BASELINE = PROJECT.parent / '00_设计' / '启封调怪' / '基准线_试算.json'


def luck_anchors(baseline: dict) -> list:
    """T1020 返修 1：基准线表各层 L → 运行时锚点 [[层, 幸运], …]：L 变了的那一层记一次。五档难度的 L 要一致（运行时不分难度）"""
    out = []
    for f in sorted(baseline['base'], key=int):
        ls = {row['L'] for row in baseline['base'][f].values()}
        if len(ls) != 1:
            raise ValueError('基准线第 %s 层各难度的 L 不一致：%s' % (f, sorted(ls)))
        v = ls.pop()
        if not out or out[-1][1] != v:
            out.append([int(f), v])
    return out


def debuff_luck_source_rules(table: dict, baseline: dict) -> list:
    """运行时的标准幸运要和基准线表一致；摆幅锁 25（设计值，要改先改规则）"""
    dl = table.get('combat_rules', {}).get('debuff_luck', {})
    bad = []
    try:
        want = luck_anchors(baseline)
    except (KeyError, TypeError, ValueError) as e:
        return ['基准线表取不出标准幸运：%s' % e]
    if dl.get('std') != want:
        bad.append('combat_rules.debuff_luck.std 和 00_设计/启封调怪/基准线_试算.json 不一致，跑「天启篇数据校验.py --sync-luck」同步：现在 %r，应为 %r' % (dl.get('std'), want))
    if dl.get('swing_pct') != 25:
        bad.append('combat_rules.debuff_luck.swing_pct 定为 25（倍数 0.75～1.25）：%r' % (dl.get('swing_pct'),))
    return bad


def sync_luck() -> None:
    """只换 balance_table.json 里 debuff_luck.std 那一段，别的字节不动"""
    p = PROJECT / 'modes' / 'xiyou' / 'tianqi_data' / 'balance_table.json'
    text = p.read_text(encoding='utf-8')
    std = json.dumps(luck_anchors(json.loads(LUCK_BASELINE.read_text(encoding='utf-8'))))
    new, n = re.subn(r'("debuff_luck": \{.*?"std": )\[\[.*?\]\]', lambda m: m.group(1) + std, text, count=1, flags=re.S)
    if n != 1:
        raise SystemExit('balance_table.json 里找不到 debuff_luck.std')
    p.write_text(new, encoding='utf-8')
    print('标准幸运%s：%s' % ('没变' if new == text else '已同步', std))


def check_combat_rules_phase4(_args) -> bool:
    return _run_table('balance_table.json', lambda t: combat_rules_phase4_rules(t) + debuff_luck_source_rules(t, json.loads(LUCK_BASELINE.read_text(encoding='utf-8'))))


def _int_pct(v, lo=-1, hi=100) -> bool:
    return isinstance(v, int) and not isinstance(v, bool) and lo <= v <= hi


def enemy_xparam_cap_rules(table: dict) -> list:
    """T285（D237 丙）：combat_rules.enemy_xparam_cap 全是整数百分比（-1＝不封顶），cev_tiers 的 max_floor 递增、cap 按难度键齐全且随难度不降"""
    bad = []
    c = table.get('combat_rules', {}).get('enemy_xparam_cap')
    if c is None:
        return bad  # 没有这张表＝不封顶（代码按 -1）
    if not isinstance(c, dict):
        return ['combat_rules.enemy_xparam_cap 要是一张表']
    keys = [str(d.get('key')) for d in table.get('difficulties', [])]
    for k in ('eva', 'cri', 'mev', 'mrf', 'cnt'):
        if k in ('mrf', 'cnt') and k not in c:
            continue
        v = c.get(k)
        if isinstance(v, dict):  # T397（D242 按难度）：按难度键的整数表
            if list(v) != keys:
                bad.append('enemy_xparam_cap.%s 的键要和 difficulties 同序：%s' % (k, list(v)))
            vals = list(v.values())
            if not all(_int_pct(x) for x in vals):
                bad.append('enemy_xparam_cap.%s 要全是 -1～100 的整数：%s' % (k, vals))
            elif vals != sorted(vals):
                bad.append('enemy_xparam_cap.%s 要随难度不降：%s' % (k, vals))
        elif not _int_pct(v):
            bad.append('enemy_xparam_cap.%s 要是 -1～100 的整数或按难度键的整数表：%s' % (k, v))
    if not _int_pct(c.get('toji_cev_pct'), 0, 100):
        bad.append('enemy_xparam_cap.toji_cev_pct 要是 0～100 的整数：%s' % c.get('toji_cev_pct'))
    tiers = c.get('cev_tiers')
    if not isinstance(tiers, list) or not tiers:
        bad.append('enemy_xparam_cap.cev_tiers 要是非空列表')
        return bad
    last = 0
    for n, r in enumerate(tiers):
        mf = r.get('max_floor') if isinstance(r, dict) else None
        if not isinstance(mf, int) or isinstance(mf, bool) or mf <= last:
            bad.append('cev_tiers[%d].max_floor 要是递增的正整数：%s' % (n, mf))
        else:
            last = mf
        cap = r.get('cap') if isinstance(r, dict) else None
        if isinstance(cap, dict):
            if list(cap) != keys:
                bad.append('cev_tiers[%d].cap 的键要和 difficulties 同序：%s' % (n, list(cap)))
            vals = list(cap.values())
            if not all(_int_pct(v) for v in vals):
                bad.append('cev_tiers[%d].cap 要全是 -1～100 的整数：%s' % (n, vals))
            elif vals != sorted(vals):
                bad.append('cev_tiers[%d].cap 要随难度不降：%s' % (n, vals))
        elif not _int_pct(cap):
            bad.append('cev_tiers[%d].cap 要是整数或按难度键的整数表：%s' % (n, cap))
    return bad


def check_enemy_xparam_cap(_args) -> bool:
    return _run_table('balance_table.json', enemy_xparam_cap_rules)


def check_single_hit_cap(_args) -> bool:
    bal = _load_opt('balance_table.json')
    ok = _run_table('skill_rework.json', lambda t: single_hit_cap_rules(t, bal))
    if (DATA_DIR / 'skill_rework.json').is_file():
        try:
            for line in super_coef_bands_report(json.loads((DATA_DIR / 'skill_rework.json').read_text(encoding='utf-8')), bal):
                print('  ' + line)
        except Exception as e:
            print('  T628 区间报告读不出来：%s: %s' % (type(e).__name__, e))
    return ok


def abs_rescale_rules(table: dict) -> list:
    bad = []
    for i, e in enumerate(table.get('entries', [])):
        if not all(k in e for k in ('kind', 'id', 'name', 'orig', 'new')):
            bad.append('entries/%d 要有 kind、id、name、orig、new' % i)
            continue
        n = e['new']
        if e['kind'] == 'state_shuxing':  # T228：持有者自身 8 项的整数百分比；计数器状态 mode＝raw 保留原数
            if not isinstance(n, dict) or n.get('pct_of') != 'self':
                bad.append('entries/%d（state_shuxing %s）new.pct_of 要是 self：%s' % (i, e['id'], n))
            elif n.get('mode') == 'raw':
                if not n.get('reason'):
                    bad.append('entries/%d（state_shuxing %s）mode＝raw 要写 reason' % (i, e['id']))
            elif not (isinstance(n.get('pct'), list) and len(n['pct']) == 8
                      and all(isinstance(x, int) and not isinstance(x, bool) for x in n['pct'])):
                bad.append('entries/%d（state_shuxing %s）new.pct 要是 8 个整数：%s' % (i, e['id'], n.get('pct')))
            elif not n.get('note_pct') and not n.get('exempt') and any(abs(x) > table['base']['shuxing_rule']['cap'] for x in n['pct'][2:]):
                bad.append('entries/%d（state_shuxing %s）六维单项超过上限 ±%d%%，要么改，要么登记 new.exempt 写理由：%s' % (i, e['id'], table['base']['shuxing_rule']['cap'], n['pct']))
            elif n.get('note_pct') is not None and not (n['note_pct'] is True and n['pct'] == e.get('orig')):
                bad.append('entries/%d（state_shuxing %s）new.note_pct（T242，备注本来就是百分比）只能是 true，且 pct 要等于 orig：%s' % (i, e['id'], n))
            continue
        if e['kind'] in ('skill_fixed_heal', 'skill_fixed_drain'):  # T243：结构化；固定底数 base 换成对象上限的整数 %（附则 E），没底数的 mode＝raw
            tag = 'entries/%d（%s %s）' % (i, e['kind'], e['id'])
            isint = lambda x: isinstance(x, int) and not isinstance(x, bool)
            if not isinstance(n, dict):
                bad.append(tag + 'new 要是结构化的 {pct_of, pct, base} 或 {mode: raw, reason}：%s' % (n,))
            elif n.get('mode') == 'raw':
                if not n.get('reason'):
                    bad.append(tag + 'mode＝raw 要写 reason')
            elif not (isint(n.get('pct')) and 1 <= n['pct'] <= 100 and n.get('pct_of') in ('mhp', 'mmp')
                      and isinstance(n.get('base'), (int, float)) and not isinstance(n.get('base'), bool) and n['base'] > 0
                      and ('over100' not in n or (isint(n['over100']) and n['over100'] > 100))
                      and isinstance(e['orig'], str) and e['orig']):
                bad.append(tag + 'new 要是 pct_of mhp／mmp、pct 1～100 的整数、base 正数、over100（有的话）大于 100 的整数，orig 是完整原公式：%s' % (n,))
            continue
        # T246：其余几类也全部结构化：药品、常数持续伤害 {pct_of, pct}（整数，附则 E）；公式型持续伤害另带 base、sha256；
        # 护盾（state_shield、note_shieldeffect）、吸血（note_dbhplsteal）、重复的 note_regen_formula 只能 mode＝raw
        tag = 'entries/%d（%s %s）' % (i, e['kind'], e['id'])
        isint = lambda x: isinstance(x, int) and not isinstance(x, bool)
        if not isinstance(n, dict):
            bad.append(tag + 'new 要是结构化的 {pct_of, pct} 或 {mode: raw, reason}，不能是文字说明：%s' % (n,))
            continue
        if n.get('mode') == 'raw':
            if not n.get('reason'):
                bad.append(tag + 'mode＝raw 要写 reason')
            continue
        if e['kind'] in ('state_shield', 'note_shieldeffect', 'note_dbhplsteal', 'note_regen_formula'):
            bad.append(tag + '护盾／吸血倍率、重复列出的回复公式只能 mode＝raw（没有代码按 pct 读它）：%s' % (n,))
            continue
        if not (isint(n.get('pct')) and 1 <= n['pct'] <= 100 and n.get('pct_of') in ('mhp', 'mmp')
                and ('over100' not in n or (isint(n['over100']) and n['over100'] > 100))):
            bad.append(tag + 'new 要是 pct_of mhp／mmp、pct 1～100 的整数（附则 E）、over100（有的话）大于 100 的整数：%s' % (n,))
        elif 'base' in n:
            if e['kind'] != 'state_dot' or n['pct_of'] != 'mhp':
                bad.append(tag + '带 base 的只认公式型 state_dot（按持有者生命上限）：%s' % (n,))
            elif not (isinstance(n['base'], (int, float)) and not isinstance(n['base'], bool) and n['base'] > 0
                      and isinstance(n.get('sha256'), str) and len(n['sha256']) == 64 and isinstance(e['orig'], str) and e['orig']):
                bad.append(tag + '公式型要有正数 base、64 位 sha256（程序指纹，运行时对不上照原式）、orig 是公式原文：%s' % (n,))
        elif not isinstance(e['orig'], (int, float)) or isinstance(e['orig'], bool):
            bad.append(tag + '整条换算的 orig 要是原数：%r' % (e['orig'],))
    un = table.get('unscanned')
    if not (isinstance(un, list) and un and all(isinstance(x, str) and x for x in un)):
        bad.append('unscanned 要列出还没扫的范围（horsemen.json 没盘，不能清空）')
    elif any('Custom Regenerate' in x for x in un):
        bad.append('unscanned 不该再列 Custom Regenerate Effect（T249 已盘进 groups.custom_regen）')
    bad += abs_groups_rules(table.get('groups', {}))
    return bad


# T249：groups 里敌人技能底数、属性门槛、脚本型回复三组定口径，都不接线；口径写在 new（mode、reason）
THRESHOLD_MODES = ('card', 'card_off', 'raw')


def abs_groups_rules(groups: dict) -> list:
    bad = []
    raw_ok = lambda n: isinstance(n, dict) and n.get('mode') == 'raw' and isinstance(n.get('reason'), str) and n['reason']
    g = groups.get('enemy_skill_fixed_base')
    if not isinstance(g, dict) or not raw_ok(g.get('new')):
        bad.append('groups.enemy_skill_fixed_base 要有 new {mode: raw, reason}（T249：期四敌人攻击魔攻没换，底数占比不变，不接线）')
    elif 'new_rule' in g:
        bad.append('groups.enemy_skill_fixed_base 不该再有 new_rule（T249 已定 raw，没有代码按它换）')
    elif not all(isinstance(r, list) and len(r) == 4 and isinstance(r[0], int) for r in g.get('rows', [])) or not g.get('rows'):
        bad.append('groups.enemy_skill_fixed_base.rows 要是 [技能号, 名字, 底数, 占比] 四格')
    t = groups.get('abs_threshold_in_notes', {})
    for r in t.get('rows', []) if isinstance(t, dict) else []:
        n = r.get('new')
        tag = 'groups.abs_threshold_in_notes/%s ' % r.get('id')
        if not (isinstance(n, dict) and n.get('mode') in THRESHOLD_MODES and isinstance(n.get('reason'), str) and n['reason']):
            bad.append(tag + 'new 要是 {mode: card／card_off／raw, reason}：%s' % (n,))
        elif (n['mode'] == 'card') != bool(r.get('in_card')):
            bad.append(tag + 'mode＝card 只给 in_card＝true 的行（卡里 drop_if 去掉门槛段），反过来也一样：%s' % (n,))
    c = groups.get('custom_regen')
    if not isinstance(c, dict) or not raw_ok(c.get('new')):
        bad.append('groups.custom_regen 要有 new {mode: raw, reason}（T249：脚本型回复随施法者属性走，不接线）')
    else:
        rows = c.get('rows', [])
        ids = [r.get('id') for r in rows if isinstance(r, dict)]
        if not rows or len(ids) != len(rows) or len(set(ids)) != len(ids) or not all(isinstance(i, int) for i in ids):
            bad.append('groups.custom_regen.rows 要是 {id, name, uses} 且 id 不重复')
        for r in rows:
            u = r.get('uses') if isinstance(r, dict) else None
            if not isinstance(u, list) or not all(isinstance(x, str) for x in u):
                bad.append('groups.custom_regen/%s uses 要是属性名列表' % (r.get('id') if isinstance(r, dict) else r))
    return bad


def check_abs_rescale(_args) -> bool:
    return _run_table('abs_rescale.json', abs_rescale_rules)


# brand.json：烙印（T073-a，稿《天启篇_烙印 v0.5》第十节第 1 条）。现在没有代码读它；稿定的数带 4（0.4、40、4%）
BRAND_FITS = ['发呆', '哑火', '抽自己', '破防', '六亲不认', '换人']
BRAND_COSTS = ['bird', 'thin', 'weak_heal', 'no_group', 'burn', 'one_life']
BRAND_SEAR_LEVELS = ['没异化', '侵染', '蚀骨', '化形', '终焉']
BRAND_RIPE_FORBID = ('抽自己', '六亲不认', '换人')


def _brand_ranges(node, path, bad):
    """任何 X 旁边有 X_range 的，X 要落在范围里（范围里的数就是稿第十节第 2 条的参数范围）。"""
    if isinstance(node, dict):
        for k, v in node.items():
            r = node.get(k + '_range')
            if isinstance(v, (int, float)) and not isinstance(v, bool) and isinstance(r, list) and len(r) == 2:
                if not r[0] - EPS <= v <= r[1] + EPS:
                    bad.append('%s/%s=%s 不在范围 %s 里' % (path, k, num_text(v), r))
            _brand_ranges(v, path + '/' + k, bad)
    elif isinstance(node, list):
        for i, x in enumerate(node):
            _brand_ranges(x, '%s/%d' % (path, i), bad)


def brand_rules(table: dict, balance: dict = None) -> list:
    bad = []
    num = lambda v: isinstance(v, (int, float)) and not isinstance(v, bool)
    try:
        nodes, realms = table['nodes']['caps'], table['nodes']['realms']
        power, costs, fits = table['power'], table['costs'], table['fits']
        ripe, sear, gain = table['ripe'], table['sear'], table['gain']
        boss, trade, aggro = table['boss'], table['trade'], table['aggro']
    except (KeyError, TypeError) as e:
        return ['brand.json 缺段：%s（要有 power、nodes、aggro、costs、fits、ripe、sear、gain、boss、trade）' % e]
    # 节点
    if len(realms) != 7 or len(nodes) != 7:
        bad.append('nodes 要正好七境七个节点')
    if not all(num(n) for n in nodes) or any(b <= a for a, b in zip(nodes, nodes[1:])):
        bad.append('nodes.caps 要严格递增：%s' % nodes)
    if nodes and nodes[-1] != 100:
        bad.append('nodes.caps 末项要是 100：%s' % nodes[-1:])
    if not num(power.get('max_bonus')) or power['max_bonus'] > 0.5 + EPS:
        bad.append('power.max_bonus 不超过 0.5（D147）：%s' % power.get('max_bonus'))
    # 不刻印
    ucap, urealm = gain.get('uncarved_cap'), gain.get('uncarved_max_realm')
    if ucap not in nodes:
        bad.append('gain.uncarved_cap 要是节点之一：%s' % ucap)
    elif not _is_int(urealm) or not 0 <= urealm < len(nodes) or nodes[urealm] != ucap:
        bad.append('gain.uncarved_cap 要正好是 uncarved_max_realm 那一境的节点：%s／%s' % (ucap, urealm))
    # 换伤支
    br = trade.get('branches', [])
    if len(br) != 4:
        bad.append('trade.branches 要正好四条：%d' % len(br))
    for b in br:
        if b.get('damage') != b.get('taken'):
            bad.append('trade/%s 伤害和承伤要相等：%s／%s' % (b.get('key'), b.get('damage'), b.get('taken')))
        if b.get('realm') not in realms:
            bad.append('trade/%s 的境不在七境里：%s' % (b.get('key'), b.get('realm')))
    # 常驻六条、发作六种：齐，且 over 照节点（第 i 条在 caps[i] 之后）
    ck = [c.get('key') for c in costs.get('list', [])]
    if ck != BRAND_COSTS:
        bad.append('costs.list 要是常驻六条（%s）：%s' % ('、'.join(BRAND_COSTS), ck))
    fn = [f.get('name') for f in fits.get('list', [])]
    if fn != BRAND_FITS:
        bad.append('fits.list 要是发作六种（%s）：%s' % ('、'.join(BRAND_FITS), fn))
    for what, rows in (('costs', costs.get('list', [])), ('fits', fits.get('list', []))):
        if [r.get('over') for r in rows] != nodes[:6]:
            bad.append('%s.list 各条的 over 要等于前六个节点 %s：%s' % (what, nodes[:6], [r.get('over') for r in rows]))
        if [r.get('realm') for r in rows if 'realm' in r] and [r['realm'] for r in rows] != realms[1:]:
            bad.append('%s.list 各条的境要是不染到逆命' % what)
    thin = next((c for c in costs.get('list', []) if c.get('key') == 'thin'), None)
    if thin and num(thin.get('step')) and thin['step'] > 0:
        want = (100 - thin['over']) / thin['step'] * thin.get('per_step', 0)
        if abs(want - thin.get('at_full', -1)) > 1e-6:
            bad.append('皮薄 100%% 时要降 (100−over)÷step×per_step ＝ %s：%s' % (num_text(want), thin.get('at_full')))
    ol = costs.get('one_life', {})
    one = next((c for c in costs.get('list', []) if c.get('key') == 'one_life'), {})
    if ol.get('no_revive_over') != one.get('over') or not num(ol.get('revive_once_over')) or ol['revive_once_over'] >= one.get('over', 0):
        bad.append('一条命：no_revive_over 要等于它的 over，前一档 revive_once_over 要更早：%s／%s' % (ol, one.get('over')))
    # 熟
    rf = ripe.get('fits', [])
    if not rf or not set(rf) <= set(BRAND_FITS):
        bad.append('ripe.fits 要是六种花样的子集且不空：%s' % rf)
    if set(rf) & set(BRAND_RIPE_FORBID):
        bad.append('ripe.fits 不含抽自己、六亲不认、换人：%s' % sorted(set(rf) & set(BRAND_RIPE_FORBID)))
    # 灼痕
    ph = sear.get('per_hit', {})
    vals = [ph.get(k) for k in BRAND_SEAR_LEVELS]
    if set(ph) != set(BRAND_SEAR_LEVELS) or not all(num(v) for v in vals) or any(b <= a for a, b in zip(vals, vals[1:])):
        bad.append('sear.per_hit 要有 %s 五级且逐级递增：%s' % ('、'.join(BRAND_SEAR_LEVELS), ph))
    st = sear.get('settle', {})
    if st.get('折法') != '满了才算':
        bad.append('sear.settle.折法 要是「满了才算」（D143 ①）：%s' % st.get('折法'))
    if not _is_int(st.get('max_per_fight')) or st['max_per_fight'] < 1:
        bad.append('sear.settle.max_per_fight 要是正整数：%s' % st.get('max_per_fight'))
    # 首通
    fc = gain.get('first_clear', {})
    per_floor = {}
    for sg in fc.get('segments', []):
        for f in range(sg['from'], sg['to'] + 1):
            per_floor[f] = sg['each']
    for f, v in fc.get('floors', {}).items():
        per_floor[int(f)] = v
    total, running = 0, {}
    for f in sorted(per_floor):
        total += per_floor[f]
        running[f] = total
    if total > 100:
        bad.append('首通给的数加起来不超过 100：%s' % total)
    for i, f in enumerate(range(5, 31, 5)):
        if running.get(f) != nodes[i]:
            bad.append('第 %d 层末首通累计要正好等于节点 %s：%s' % (f, nodes[i], running.get(f)))
    for f, v in gain.get('layer_line', {}).items():
        if running.get(int(f)) != v:
            bad.append('layer_line/%s 要等于首通累计 %s：%s' % (f, running.get(int(f)), v))
    # 难度系数的键照 balance_table
    if balance:
        keys = [d.get('key') for d in balance.get('difficulties', [])]
        if keys and list(gain.get('replay', {}).get('difficulty', {})) != keys:
            bad.append('gain.replay.difficulty 的键要和 balance_table 难度同序：%s' % keys)
    # 首领判定
    ids = boss.get('exclude_enemy_ids', [])
    if not ids or not all(_is_int(i) for i in ids):
        bad.append('boss.exclude_enemy_ids 要是敌人编号整数、不空：%s' % ids)
    if not boss.get('prefixes') or len(set(boss['prefixes'])) != len(boss['prefixes']):
        bad.append('boss.prefixes 不空、不重复')
    if boss.get('special') != ['心魔', '五条悟试炼', '神兵试炼']:
        bad.append('boss.special 要是心魔、五条悟试炼、神兵试炼：%s' % boss.get('special'))
    if not (num(aggro.get('outsider_base')) and num(aggro.get('bird_mult')) and aggro['bird_mult'] >= 1):
        bad.append('aggro 外人项、出头鸟项要是数且出头鸟 ≥ 1')
    _brand_ranges(table, '', bad)
    bad += _brand_realm_rules(table.get('realm'), realms, br)
    return bad


BRAND_PARAMS = ('mhp', 'mmp', 'atk', 'def', 'mat', 'mdf', 'agi', 'luk')
BRAND_REALM_EFFECTS = {'low_heal': ('below', 'up'), 'big_hit': ('over', 'cut'), 'rally': ('below', 'heal')}
BRAND_POOL_GROUPS = {'amplify', 'dealt', 'taken', 'utility'}
BRAND_POOL_GROUP_COUNTS = {'amplify': 8, 'dealt': 1, 'taken': 3, 'utility': 6}
BRAND_POOLS = {
    'amplify_suit', 'amplify_daofa', 'amplify_race', 'amplify_alien_affix',
    'amplify_orb', 'amplify_runeword', 'amplify_qiyin',
    'dealt_final', 'taken_realm', 'utility',
}


def _brand_realm_rules(rm, realms: list, trade: list) -> list:
    """brand.json realm（T514 3A 境底＋境支；T676 3B 18 条标池）：七行境底照七境顺序、数是整数；不染～逆命各有支（3/3/3/3/3/4 共 19），
    key 不重；带 trade 的支名要在 trade.branches 里、境对得上，且没有属性；别的支正好两项属性、不含物攻魔攻（D129）；
    18 条通用支（非 hidden）逐条标池（pool_group/pool/target/owner=brand_branch/effect 全整数，计数 amplify=8/dealt=1/taken=3/utility=6）。"""
    if rm is None:
        return []
    bad = []
    base = rm.get('base', [])
    if [b.get('realm') for b in base] != realms:
        bad.append('realm.base 要按七境顺序七行：%s' % [b.get('realm') for b in base])
    for b in base:
        for k, v in (b.get('params') or {}).items():
            if k not in BRAND_PARAMS or not _is_int(v):
                bad.append('realm.base/%s 属性键或数不对（要整数百分）：%s=%s' % (b.get('realm'), k, v))
        for k in ('taken', 'debuff_resist'):
            if k in b and not _is_int(b[k]):
                bad.append('realm.base/%s.%s 要整数百分：%s' % (b.get('realm'), k, b[k]))
        for k, subs in BRAND_REALM_EFFECTS.items():  # T514 核 P2-2：三组生存对象的子字段也要整数百分、不为负
            if k not in b:
                continue
            o = b[k]
            if not isinstance(o, dict) or set(o) != set(subs) or not all(_is_int(o[x]) and o[x] >= 0 for x in subs):
                bad.append('realm.base/%s.%s 要正好有 %s、都是非负整数百分：%s' % (b.get('realm'), k, '、'.join(subs), o))
    if not _is_int(rm.get('branch_pct')):
        bad.append('realm.branch_pct 要整数：%s' % rm.get('branch_pct'))
    if rm.get('link_owner') != 'brand_branch':
        bad.append('realm.link_owner 要是 brand_branch：%r' % (rm.get('link_owner'),))
    if not _is_int(rm.get('amplify_cap_pct')) or rm.get('amplify_cap_pct') != 35:
        bad.append('realm.amplify_cap_pct 要是整数 35：%r' % (rm.get('amplify_cap_pct'),))
    lpools = rm.get('link_pools')
    if not isinstance(lpools, dict) or set(lpools) != BRAND_POOL_GROUPS:
        bad.append('realm.link_pools 要含 %s：%r' % (sorted(BRAND_POOL_GROUPS), lpools))
    groups = rm.get('branches', [])
    if [g.get('realm') for g in groups] != realms[1:]:
        bad.append('realm.branches 要是不染到逆命六组：%s' % [g.get('realm') for g in groups])
    sizes = [len(g.get('list', [])) for g in groups]
    if sizes != [3, 3, 3, 3, 3, 4]:
        bad.append('realm.branches 每境 3 支、逆命 4 支（共 19）：%s' % sizes)
    tmap = {t.get('key'): t.get('realm') for t in trade}
    keys = []
    pg_counts = {k: 0 for k in BRAND_POOL_GROUPS}
    for g in groups:
        for b in g.get('list', []):
            keys.append(b.get('key'))
            ps = b.get('params', [])
            if b.get('trade'):
                if tmap.get(b.get('name')) != g.get('realm') or ps:
                    bad.append('realm 换伤支 %s 要在 trade.branches 里、境对得上、不带属性' % b.get('name'))
            elif b.get('hidden'):
                continue
            elif len(ps) != 2 or any(p not in BRAND_PARAMS for p in ps) or {'atk', 'mat'} & set(ps):
                bad.append('realm 支 %s 要两项属性、不带物攻魔攻（D129）：%s' % (b.get('name'), ps))
            # T676（3B）：18 条通用支逐条标池（增量记境支，数值全整数）
            pg = b.get('pool_group')
            pl = b.get('pool')
            tg = b.get('target')
            ow = b.get('owner')
            ef = b.get('effect')
            if pg not in BRAND_POOL_GROUPS:
                bad.append('realm 支 %s pool_group 不合法：%r' % (b.get('name'), pg))
            else:
                pg_counts[pg] += 1
            if pl not in BRAND_POOLS:
                bad.append('realm 支 %s pool 不合法：%r' % (b.get('name'), pl))
            if not isinstance(tg, str) or not tg:
                bad.append('realm 支 %s 缺 target' % b.get('name'))
            if ow != 'brand_branch':
                bad.append('realm 支 %s owner 要是 brand_branch（增量记境支）：%r' % (b.get('name'), ow))
            if not isinstance(ef, dict) or not ef:
                bad.append('realm 支 %s 缺 effect 对象' % b.get('name'))
            else:
                for ek, ev in ef.items():
                    if isinstance(ev, (int, float)) and not isinstance(ev, bool) and not _is_int(ev):
                        bad.append('realm 支 %s effect.%s 要整数（附则 E）：%r' % (b.get('name'), ek, ev))
                if pg == 'taken':
                    if not _is_int(ef.get('taken')) or ef['taken'] >= 0 or not isinstance(ef.get('cond'), str) or not ef['cond']:
                        bad.append('realm 承伤支 %s effect 要有负整数 taken 和 cond：%r' % (b.get('name'), ef))
                elif pg == 'dealt':
                    if not _is_int(ef.get('hp_below_pct')) or ef['hp_below_pct'] <= 0 or not _is_int(ef.get('final_add_pct')) or ef['final_add_pct'] <= 0:
                        bad.append('realm 出伤支 %s effect 要有正整数 hp_below_pct 和 final_add_pct：%r' % (b.get('name'), ef))
    if pg_counts != BRAND_POOL_GROUP_COUNTS:
        bad.append('realm 18 条标池分组计数不对（期望 %s，实际 %s）' % (BRAND_POOL_GROUP_COUNTS, pg_counts))
    if len(keys) != len(set(keys)):
        bad.append('realm.branches 的 key 有重复')
    if not _is_int(rm.get('swap_price_units')) or rm['swap_price_units'] < 0:
        bad.append('realm.swap_price_units 要是非负整数（附则 E）：%s' % rm.get('swap_price_units'))
    # T681（3C）：天启篇道法重做表（slots=[1,3,5]、base_choices=3、max_count=3、真形=4 起全额 100%/之前 50%、9 种全整数）
    df = rm.get('daofa')
    if not isinstance(df, dict):
        bad.append('realm.daofa 缺失（T681 3C 天启篇道法表）')
    else:
        if df.get('slots') != [1, 3, 5]:
            bad.append('realm.daofa.slots 要是 [1, 3, 5]（不染／砥柱／迎劫）：%r' % (df.get('slots'),))
        for k, expect in (('base_choices', 3), ('max_count', 3), ('full_from_realm', 4), ('half_scale_pct', 50), ('full_scale_pct', 100)):
            if not _is_int(df.get(k)) or df[k] != expect:
                bad.append('realm.daofa.%s 要是整数 %d：%r' % (k, expect, df.get(k)))
        dlist = df.get('list', [])
        want_keys = ['lianji', 'fenshen', 'lingtai', 'benming', 'linggen', 'huichun', 'jinshen', 'pojia', 'hufa']
        if not isinstance(dlist, list) or [x.get('key') for x in dlist if isinstance(x, dict)] != want_keys:
            bad.append('realm.daofa.list 要按序 9 种道法：%r' % ([x.get('key') for x in dlist if isinstance(x, dict)] if isinstance(dlist, list) else dlist,))
        else:
            for item in dlist:
                ef = item.get('effect')
                if not isinstance(ef, dict) or not ef:
                    bad.append('realm.daofa %s 缺 effect 对象' % item.get('key'))
                    continue
                for ek, ev in ef.items():
                    if isinstance(ev, (int, float)) and not isinstance(ev, bool) and not _is_int(ev):
                        bad.append('realm.daofa %s effect.%s 要整数（附则 E）：%r' % (item.get('key'), ek, ev))
                if not isinstance(item.get('pool'), str) or not item['pool']:
                    bad.append('realm.daofa %s 缺 pool' % item.get('key'))
    return bad


# ---- guardian_params.json（守层者能力值重锚，T237；七印里副本 qiyin 行 T245） ----

GP_STATS = {'mhp': 0, 'mmp': 1, 'atk': 2, 'def': 3, 'mat': 4, 'mdf': 5, 'agi': 6, 'luk': 7}


def _gp_row(name: str, row, stats: dict) -> list:
    bad = []
    if not isinstance(row, dict):
        return ['%s 不是对象' % name]
    for k, v in row.items():
        if str(k).startswith('_'):
            continue
        if k not in stats:
            bad.append('%s 的 %s 不在 stats 里' % (name, k))
        elif k == 'mhp':
            bad.append('%s 写了 mhp（rescale_params 只换 1～7 项，血量走 HP_BASE，写了不生效）' % name)
        if isinstance(v, bool) or not isinstance(v, (int, float)) or float(v) != int(v) or int(v) <= 0:
            bad.append('%s 的 %s＝%r 不是正整数百分比' % (name, k, v))
    return bad


def guardian_params_rules(table: dict) -> list:
    bad = []
    ref = table.get('ref_enemy')
    if isinstance(ref, bool) or not isinstance(ref, int) or ref <= 0:
        bad.append('ref_enemy＝%r 不是正整数' % (ref,))
    stats = table.get('stats', {})
    if stats != GP_STATS:
        bad.append('stats 不是八项 0～7：%r' % (stats,))
    floors = table.get('floors', {})
    if not isinstance(floors, dict):
        bad.append('floors 不是对象')
        floors = {}
    for f, row in floors.items():
        if f not in ('31', '32', '33', '34'):
            bad.append('floors 有 %s 层（只认 31～34，代码 rescale_params 只看这四层）' % f)
        bad += _gp_row('%s 层' % f, row, GP_STATS)
    if 'qiyin' in table:
        bad += _gp_row('qiyin', table['qiyin'], GP_STATS)
    return bad


def check_guardian_params(_args) -> bool:
    return _run_table('guardian_params.json', guardian_params_rules)


# ---- growth.json（渡鸦、奈叶、流萤无限成长，T256） ----

GROWTH_ACTORS = {'raven': 167, 'nanoha': 108, 'liuying': 179}


def _growth_ints(node, path, bad):
    """附则 E：表里的数一律整数（下划线开头的注释键、字符串除外）。"""
    if isinstance(node, dict):
        for k, v in node.items():
            if not str(k).startswith('_'):
                _growth_ints(v, '%s.%s' % (path, k) if path else str(k), bad)
    elif isinstance(node, list):
        for i, v in enumerate(node):
            _growth_ints(v, '%s[%d]' % (path, i), bad)
    elif isinstance(node, float):
        bad.append('%s＝%r 不是整数（附则 E）' % (path, node))


def _pos_int(v, allow_zero=False) -> bool:
    return _is_int(v) and (v >= 0 if allow_zero else v > 0)


def growth_rules(table: dict) -> list:
    bad = []
    _growth_ints(table, '', bad)
    price = table.get('price', {})
    segs = price.get('segments', [])
    if not isinstance(segs, list) or not segs:
        bad.append('price.segments 是空的')
        segs = []
    nxt, last = 1, 0
    for i, sg in enumerate(segs):
        f, t, sh = sg.get('from'), sg.get('to'), sg.get('shares')
        if not (_pos_int(f) and _pos_int(t) and _pos_int(sh)):
            bad.append('price.segments[%d] 的 from／to／shares 不是正整数：%r' % (i, sg))
            continue
        if f != nxt or t < f:
            bad.append('price.segments[%d] 不连续：从 %d 层起，应从 %d 层起、到不早于起' % (i, f, nxt))
        if sh < last:
            bad.append('price.segments[%d] 每层份数 %d 比上一段 %d 少（层价只升不降）' % (i, sh, last))
        nxt, last = t + 1, sh
    if not (_is_int(price.get('grow')) and price.get('grow') >= 2):
        bad.append('price.grow＝%r 不是 ≥2 的整数' % (price.get('grow'),))
    if not (_pos_int(price.get('turn')) and price.get('turn') < nxt):
        bad.append('price.turn＝%r 不在分段写明的层里（1～%d）' % (price.get('turn'), nxt - 1))
    if not (_is_int(price.get('max_layer')) and price.get('max_layer') >= nxt):
        bad.append('price.max_layer＝%r 比分段末层还小' % (price.get('max_layer'),))
    fr = table.get('floor_rule', {})
    if not _pos_int(fr.get('window'), True):
        bad.append('floor_rule.window＝%r 不是非负整数' % (fr.get('window'),))
    if not (_pos_int(fr.get('crown_window'), True) and fr.get('crown_window') <= 36):
        bad.append('floor_rule.crown_window＝%r 不是 0～36 的整数（魔冠头顶的层数窗口，T548）' % (fr.get('crown_window'),))
    if not (_pos_int(fr.get('abyss_cap')) and fr.get('abyss_cap') <= 36):
        bad.append('floor_rule.abyss_cap＝%r 不在 1～36' % (fr.get('abyss_cap'),))
    if not (isinstance(fr.get('abyss_prefix'), str) and fr.get('abyss_prefix')):
        bad.append('floor_rule.abyss_prefix 不是非空字符串')
    if not (_pos_int(fr.get('king_tier')) and fr.get('king_tier') <= 4):
        bad.append('floor_rule.king_tier＝%r 不在 1～4（XDungeon.VAR_TIER 的档）' % (fr.get('king_tier'),))
    acts = table.get('actors', {})
    for key, aid in GROWTH_ACTORS.items():
        r = acts.get(key)
        if not isinstance(r, dict):
            bad.append('actors 缺 %s' % key)
            continue
        if r.get('actor') != aid:
            bad.append('actors.%s.actor＝%r，应是 %d' % (key, r.get('actor'), aid))
        if not _pos_int(r.get('base'), True):
            bad.append('actors.%s.base＝%r 不是非负整数' % (key, r.get('base')))
        if not _pos_int(r.get('share')):
            bad.append('actors.%s.share＝%r 不是正整数（一份）' % (key, r.get('share')))
        flat = r.get('flat', {})
        if not isinstance(flat, dict):
            bad.append('actors.%s.flat 不是对象' % key)
            flat = {}
        for k, v in flat.items():
            if str(k) not in ('0', '1', '2', '3', '4', '5', '6', '7'):
                bad.append('actors.%s.flat 的键 %s 不是能力编号 0～7' % (key, k))
            if not _pos_int(v):
                bad.append('actors.%s.flat.%s＝%r 不是正整数' % (key, k, v))
    rv, nh, ly = acts.get('raven', {}), acts.get('nanoha', {}), acts.get('liuying', {})
    if isinstance(rv, dict):
        if not _pos_int(rv.get('need_skill')):
            bad.append('actors.raven.need_skill 不是正整数（至尊鸦皇 10136）')
        if set(rv.get('flat', {}).keys()) != {'4'}:
            bad.append('actors.raven.flat 只该有 4（魔法攻击）：%r' % (rv.get('flat'),))
    if isinstance(nh, dict) and set(nh.get('flat', {}).keys()) != {'0', '1'}:
        bad.append('actors.nanoha.flat 只该有 0、1（最大生命、最大魔法）：%r' % (nh.get('flat'),))
    if isinstance(ly, dict):
        if ly.get('flat'):
            bad.append('actors.liuying 不走平加，不该有 flat（稿 3.5 末条）')
        for k in ('ember', 'ember_cap', 'dmg_step'):
            if not _pos_int(ly.get(k)):
                bad.append('actors.liuying.%s＝%r 不是正整数' % (k, ly.get(k)))
        if not _pos_int(ly.get('dmg_pct'), True):
            bad.append('actors.liuying.dmg_pct＝%r 不是非负整数' % (ly.get('dmg_pct'),))
    return bad


def check_growth(_args) -> bool:
    return _run_table('growth.json', growth_rules)


def check_brand(_args) -> bool:
    bal = DATA_DIR / 'balance_table.json'
    balance = json.loads(bal.read_text(encoding='utf-8')) if bal.is_file() else None
    return _run_table('brand.json', lambda t: brand_rules(t, balance))


# ---- six_dim.json（天启篇六维，T275；设定稿 天启篇_角色六维_v0.3定稿 第一节 R1～R4） ----

SIX_LETTERS = ['E', 'D', 'C', 'B', 'A', 'S', 'SS', 'SSS']
SIX_DIMS = ['output', 'survive', 'speed', 'wit', 'resolve', 'support']
SIX_CLASSES = ['minion', 'weak', 'strong', 'super', 'elite', 'knight']
# T531（预算稿 v0.16 九.15／D290／D238）：超强者预算带改 24～30，弱者下移 2 分至 11～20（改带子不改人）
SIX_BUDGETS = {'minion': (10, 18), 'weak': (11, 20), 'strong': (18, 25), 'super': (24, 30), 'elite': (18, 25), 'knight': (20, 26)}


def six_dim_row_rules(name: str, row: dict, cls: str) -> list:
    """一份六维（六个字母）过 R1～R4。"""
    bad = []
    if cls not in SIX_BUDGETS:
        return ['%s：class 要是 %s 之一：%r' % (name, SIX_CLASSES, cls)]
    if sorted(k for k in row if k in SIX_DIMS) != sorted(SIX_DIMS):
        return ['%s：六维要齐全（%s）' % (name, SIX_DIMS)]
    sc = {}
    for k in SIX_DIMS:
        if row[k] not in SIX_LETTERS:
            return ['%s：%s 的档位 %r 不在 %s' % (name, k, row[k], SIX_LETTERS)]
        sc[k] = SIX_LETTERS.index(row[k]) + 1
    total = sum(sc.values())
    n_sss = sum(1 for v in sc.values() if v == 8)
    n_ss = sum(1 for v in sc.values() if v == 7)
    n_s = sum(1 for v in sc.values() if v == 6)
    # R4 分档总分：T280 起只报告不拦（见 six_dim_r4_report），Kyo 11-19 说超强者／强者／弱者总分给得不合理，等他看完分布再定预算
    if n_sss > 1:
        bad.append('%s：R1 SSS 至多 1 个，现在 %d 个' % (name, n_sss))
    if n_sss + n_ss > 1:
        bad.append('%s：R2 SS 与 SSS 合计至多 1 个，现在 %d 个' % (name, n_sss + n_ss))
    if n_sss == 1:
        rest = [v for v in sc.values() if v != 8]
        if any(v >= 6 for v in rest):
            bad.append('%s：R1 有 SSS 时其余五维不许 S／SS／SSS' % name)
        if sum(1 for v in rest if v == 5) > 1:
            bad.append('%s：R1 有 SSS 时其余五维最多 1 项 A' % name)
        if sum(1 for v in rest if v <= 3) < 3:
            bad.append('%s：R1 有 SSS 时其余五维至少 3 项 ≤C' % name)
        if not any(v <= 2 for v in rest):
            bad.append('%s：R1 有 SSS 时其余五维至少 1 项 ≤D' % name)
        if total > 22:
            bad.append('%s：R1 有 SSS 时总分要 ≤22，现在 %d' % (name, total))
    elif n_ss == 1:
        rest = [v for v in sc.values() if v != 7]
        if sum(1 for v in rest if v == 6) > 1:
            bad.append('%s：R2 有 SS 时其余五维 S 至多 1 项' % name)
        # T280（Kyo 11-19「SS 的代价有点高：至少两个 C 及以下就行，不用 D」）：其余五维至少 2 项 ≤C
        if sum(1 for v in rest if v <= 3) < 2:
            bad.append('%s：R2 SS 无明显短板（其余五维要至少 2 项 ≤C）' % name)
    else:
        cap = 1 if cls in ('minion', 'weak') else 2
        if n_s > cap:
            bad.append('%s：R3 %s 档 S 至多 %d 项，现在 %d 项' % (name, cls, cap, n_s))
    return bad


def _six_ints(node, path, bad):
    """附则 E：表里不许有小数（下划线开头的注释键除外）。"""
    if isinstance(node, dict):
        for k, v in node.items():
            if not str(k).startswith('_'):
                _six_ints(v, path + '/' + str(k), bad)
    elif isinstance(node, list):
        for i, v in enumerate(node):
            _six_ints(v, '%s[%d]' % (path, i), bad)
    elif isinstance(node, float):
        bad.append('%s 是小数 %r（附则 E：全整数）' % (path, node))


def six_dim_rules(table: dict, base: dict = None, horsemen: dict = None) -> list:
    bad = []
    _six_ints(table, '', bad)
    if table.get('scale') != {l: i + 1 for i, l in enumerate(SIX_LETTERS)}:
        bad.append('scale 要正好是 E～SSS＝1～8')
    if table.get('dims') != SIX_DIMS:
        bad.append('dims 要是 %s' % SIX_DIMS)
    for key in ('resist_pct', 'ai_tier'):
        if list(table.get(key, {})) != SIX_LETTERS:
            bad.append('%s 要有 E～SSS 八档（按序）' % key)
    rp = table.get('resist_pct', {})
    if rp.get('C') != 0 or any(not -10 <= v <= 10 for v in rp.values() if isinstance(v, int)):
        bad.append('resist_pct：C 要是 0、全在 −10～10')
    if any(a > b for a, b in zip(list(rp.values()), list(rp.values())[1:])):
        bad.append('resist_pct 要随档位不降')
    for k, v in table.get('ai_weights', {}).items():
        if list(v) != SIX_LETTERS:
            bad.append('ai_weights/%s 要有 E～SSS 八档（按序）' % k)
    if {k: list(v) for k, v in table.get('budgets', {}).items()} != {k: list(v) for k, v in SIX_BUDGETS.items()}:
        bad.append('budgets 要同设定稿 R4：%s' % SIX_BUDGETS)
    tpl = table.get('templates', {})
    if not 8 <= len(tpl) <= 10:
        bad.append('templates 要 8～10 个，现在 %d 个' % len(tpl))
    for k, v in tpl.items():
        bad += six_dim_row_rules('templates/%s' % k, v, v.get('class'))
    for k, v in table.get('knights', {}).items():
        bad += six_dim_row_rules('knights/%s' % k, v, v.get('class'))
        if v.get('class') != 'knight':
            bad.append('knights/%s class 要是 knight' % k)
    for k, v in table.get('actors', {}).items():
        bad += six_dim_row_rules('actors/%s' % k, v, v.get('class'))
        if v.get('class') not in ('weak', 'strong', 'super'):
            bad.append('actors/%s class 要是 weak／strong／super' % k)
        if base is not None and k not in base.get('actors', {}):
            bad.append('actors/%s 不在 base_line.json 的 actors 里' % k)
    for k, v in table.get('enemies', {}).items():
        if v.get('template') not in tpl:
            bad.append('enemies/%s 的 template %r 不在 templates 里' % (k, v.get('template')))
            continue
        # 合并模板后过 R1～R4；class 行内优先，没写取模板的（T303）
        for key in v:
            if key not in ('template', 'class') and key not in SIX_DIMS and not str(key).startswith('_'):
                bad.append('enemies/%s 有不认识的键 %r（只许 template／class／六维／下划线注释）' % (k, key))
        if v.get('class') == 'knight':
            bad.append('enemies/%s class 不许是 knight（骑士只在 knights 段）' % k)
        merged = dict(tpl[v['template']])
        merged.update(v)
        bad += six_dim_row_rules('enemies/%s' % k, merged, merged.get('class'))
    if horsemen is not None:
        if sorted(table.get('knights', {})) != sorted(horsemen.get('knights', {})):
            bad.append('knights 的键要同 horsemen.json：%s' % sorted(horsemen.get('knights', {})))
    return bad


def six_dim_r4_report(table: dict) -> list:
    """R4 分档总分（只报告不拦，T280）：每档人数、总分最小／中位／最大／均值、超出预算的人数。"""
    groups = {}
    for part, key_cls in (('templates', None), ('knights', None), ('actors', None)):
        for k, v in table.get(part, {}).items():
            cls = v.get('class')
            if cls in SIX_BUDGETS and all(d in v and v[d] in SIX_LETTERS for d in SIX_DIMS):
                groups.setdefault(cls, []).append((part + '/' + k, sum(SIX_LETTERS.index(v[d]) + 1 for d in SIX_DIMS)))
    lines = []
    for cls in SIX_CLASSES:
        rows = groups.get(cls)
        if not rows:
            continue
        tot = sorted(x[1] for x in rows)
        lo, hi = SIX_BUDGETS[cls]
        out = [n for n, s in rows if not lo <= s <= hi]
        mid = tot[len(tot) // 2] if len(tot) % 2 else (tot[len(tot) // 2 - 1] + tot[len(tot) // 2]) // 2
        lines.append('R4 报告 %s：%d 份，总分 %d～%d（中位 %d，均值 %d），预算 %d～%d，超出预算 %d 份'
                     % (cls, len(rows), tot[0], tot[-1], mid, sum(tot) // len(tot), lo, hi, len(out)))
    return lines


def check_six_dim(_args) -> bool:
    ok = _run_table('six_dim.json', lambda t: six_dim_rules(t, _load_opt('base_line.json'), _load_opt('horsemen.json')))
    if (DATA_DIR / 'six_dim.json').is_file():
        try:
            for line in six_dim_r4_report(json.loads((DATA_DIR / 'six_dim.json').read_text(encoding='utf-8'))):
                print('  ' + line)
        except Exception as e:  # 报告读不出来不拦，只提示
            print('  R4 报告读不出来：%s: %s' % (type(e).__name__, e))
    return ok


# ---- xinmo_traits.json（天启篇心魔特点，T316 设计 v0.3 第四节，T318 建） ----

XINMO_KEYS = {
    '1': ('zhanchen', ['chance_pct', 'debuff_turns', 'debuff_params', 'need_debuffs', 'bonus_dmg_pct']),
    '2': ('tougu', ['per_stack_pct', 'max_stacks', 'turns', 'block_shed']),
    '3': ('niliu', ['heal_split_pct', 'high_hp_heal_pct', 'low_hp_heal_pct', 'wash_hp_pct', 'hp_loss_pct', 'mp_loss_pct',
                    'per_washed_dmg_pct', 'max_surge_pct']),
    '4': ('daoxing', ['steal_interval', 'max_steal_count', 'stacks_per_steal', 'fallback_stacks', 'max_stacks', 'turns',
                      'per_stack_dealt_pct', 'per_stack_taken_reduce_pct', 'break_normal', 'break_when_debuffed']),
    '5': ('yingjie', ['first_warn_turn', 'cycle_turns', 'max_stacks', 'ally_shed', 'challenger_shed', 'single_tier_pcts',
                      'single_hp_cap_pcts', 'aoe_scale_pct', 'aoe_tier_pcts', 'aoe_hp_cap_pcts', 'sear_min_stacks',
                      'sear_single_add', 'sear_aoe_add']),
    '6': ('tongduo', ['brand_scale_pct', 'resonance_cap_pct', 'even_turn_sear_add', 'max_stacks', 'stack_turns',
                      'max_gain_per_turn', 'per_stack_dealt_pct', 'per_stack_taken_reduce_pct', 'total_dealt_cap_pct',
                      'suppress_shed', 'suppress_rounds']),
}
## 没有标定范围的固定项
XINMO_FIXED = {'debuff_params', 'steal_interval'}
## 触发播报的占位个数（游戏里 % 格式化，个数不对会报错）
XINMO_TEXT_ARGS = {('tougu', 'stack'): 3, ('tougu', 'shed'): 2, ('niliu', 'wash'): 2,
                   ('daoxing', 'steal'): 3, ('daoxing', 'fallback'): 2, ('daoxing', 'break'): 3,
                   ('yingjie', 'charge'): 4, ('yingjie', 'shed'): 1, ('yingjie', 'skill'): 1,
                   ('tongduo', 'stack'): 2, ('tongduo', 'suppress'): 3, ('tongduo', 'suppress_only'): 2}  # T323：消去层数、压制回合改占位
## 开战播报带占位的段（同堕报队伍平均烙印与增伤）；别的段 open 不许有占位
XINMO_OPEN_ARGS = {'tongduo': 2}
## D174：玩家可见文字不用「境」「锚」、西游词「灵台」，不用 brand.json 的异化级名
XINMO_BANNED = ['境', '锚', '灵台', '侵染', '蚀骨', '化形', '终焉']


def _fmt_args(text: str) -> int:
    return len(re.findall(r'%[sd]', text.replace('%%', '')))


def xinmo_traits_rules(table: dict) -> list:
    bad = []
    _growth_ints(table, '', bad)
    tr = table.get('traits')
    if not isinstance(tr, dict) or sorted(tr) != sorted(XINMO_KEYS):
        return bad + ['traits 要正好有段位 1～6：%r' % (sorted(tr) if isinstance(tr, dict) else tr)]
    for seg, (key, need) in XINMO_KEYS.items():
        row = tr[seg]
        w = 'traits.%s' % seg
        if row.get('key') != key:
            bad.append('%s.key 应为 %s：%r' % (w, key, row.get('key')))
        for f in ('name', 'desc', 'open'):
            if not isinstance(row.get(f), str) or not row.get(f).strip():
                bad.append('%s.%s 要有文字' % (w, f))
        p, rg = row.get('params', {}), row.get('ranges', {})
        if sorted(p) != sorted(need):
            bad.append('%s.params 键不对：缺 %s 多 %s' % (w, sorted(set(need) - set(p)), sorted(set(p) - set(need))))
        want_rg = set(need) - XINMO_FIXED
        if set(rg) != want_rg:
            bad.append('%s.ranges 键不对：缺 %s 多 %s' % (w, sorted(want_rg - set(rg)), sorted(set(rg) - want_rg)))
        for k in need:
            v = p.get(k)
            if k == 'debuff_params':
                if not (isinstance(v, list) and v and all(_is_int(x) and 2 <= x <= 7 for x in v)):
                    bad.append('%s.params.debuff_params 要是 2～7 的能力值号：%r' % (w, v))
                continue
            if k in XINMO_FIXED:
                if not _is_int(v) or v <= 0:
                    bad.append('%s.params.%s 要是正整数：%r' % (w, k, v))
                continue
            r = rg.get(k)
            if isinstance(v, list):
                if len(v) != 4 or not all(_is_int(x) and x > 0 for x in v) or v != sorted(v):
                    bad.append('%s.params.%s 要是 0～3 层四档递增正整数：%r' % (w, k, v))
                if not (_is_int(r) and r >= 0):
                    bad.append('%s.ranges.%s 要是各档 ± 的整数：%r' % (w, k, r))
            elif not _is_int(v):
                bad.append('%s.params.%s 要是整数：%r' % (w, k, v))
            elif not (isinstance(r, list) and len(r) == 2 and all(_is_int(x) for x in r) and r[0] <= v <= r[1]):
                bad.append('%s.params.%s＝%r 不在标定范围 %r' % (w, k, v, r))
        if _fmt_args(str(row.get('open', ''))) != XINMO_OPEN_ARGS.get(key, 0):
            bad.append('%s.open 要有 %d 个占位：%r' % (w, XINMO_OPEN_ARGS.get(key, 0), row.get('open')))
        texts = row.get('texts', {})
        for tk, n in XINMO_TEXT_ARGS.items():
            if tk[0] == key and _fmt_args(str(texts.get(tk[1], ''))) != n:
                bad.append('%s.texts.%s 要有 %d 个占位：%r' % (w, tk[1], n, texts.get(tk[1])))
        shown = [row.get('name', ''), row.get('desc', ''), row.get('open', '')] + [str(x) for x in texts.values()]
        for word in XINMO_BANNED:
            if any(word in str(x) for x in shown):
                bad.append('%s 玩家可见文字用了「%s」（D174）' % (w, word))
    return bad


def check_xinmo_traits(_args) -> bool:
    return _run_table('xinmo_traits.json', xinmo_traits_rules)


# ---- K5（T391）：drop_table／gojo_trials／money_table／ring_styles／trumpet／weak_affix_table 六份表的形状、范围、引用 ----

K5_DIFFS = ('xunchang', 'jianxian', 'jiusi', 'lianyu', 'zhengdao')  # 同 core/tianqi.gd 的 DIFFICULTIES
K5_FLOOR_MAX = 36
K5_GRADE_MAX = 6  # 品质 0 普通～6 神话


def _num(v) -> bool:
    return isinstance(v, (int, float)) and not isinstance(v, bool)


def _in(v, lo, hi) -> bool:
    return _num(v) and lo <= v <= hi


def _text(v) -> bool:
    return isinstance(v, str) and bool(v.strip())


def _pos_ints(v, n=None, strict=False) -> bool:
    """正整数列表；strict＝要严格递增。"""
    if not isinstance(v, list) or not v or (n is not None and len(v) != n):
        return False
    if not all(_is_int(x) and x > 0 for x in v):
        return False
    return all(a < b for a, b in zip(v, v[1:])) if strict else True


def _db_ids(fname: str, db_dir: Path = None):
    """数据库表（Items／Skills／States）里的号集合；没有转换产物就返回 None，引用检查跳过（云端同款）。"""
    path = (db_dir or DB_DIR) / fname
    if not path.is_file():
        return None
    return {x['id'] for x in json.loads(path.read_text(encoding='utf-8')) if x}


def _need_ref(bad, where, ids, v):
    # 转换产物 generated/db 不进仓库、会比表旧：号比库里最大号还大的当「库比表旧」不判，只抓库里范围内的空洞
    if ids and v not in ids and v <= max(ids):
        bad.append('%s＝%r 在数据库里不存在' % (where, v))


def _drop_signature_v10(bad, check, g, old_range, db_dir):
    """v10.signature（T834，C3）：普通招牌区间与硬顶、二档稀有款名单、绝世和神话收藏、按敌群挂的极光剑一。"""
    check('v10.signature', isinstance(g, dict), '要是对象')
    if not isinstance(g, dict):
        return
    known = {'_note', 'gear_range_by_diff', 'caps_by_diff', 'rare2', 'raw_only', 'removed', 'epic', 'troop_rare'}
    check('v10.signature 的键', set(g) == known, '多或缺：%r' % sorted(set(g) ^ known))
    rng, caps = g.get('gear_range_by_diff'), g.get('caps_by_diff')
    grades = {'3', '4', '5', '6'}
    shape = all(isinstance(x, dict) and set(x) == grades and all(isinstance(d, dict) and set(d) == set(K5_DIFFS) for d in x.values()) for x in (rng, caps))
    check('v10.signature 区间和硬顶', shape, '要 3～6 品质、五档都有')
    if shape:
        for q in sorted(grades):
            for d in K5_DIFFS:
                r, c = rng[q][d], caps[q][d]
                ok = isinstance(r, list) and len(r) == 2 and all(_in(x, 0, 1) and x > 0 for x in r) and r[0] <= r[1] and _in(c, 0, 1) and r[1] <= c
                check('v10.signature 区间 %s/%s' % (q, d), ok, '要 0<下限≤上限≤硬顶≤1：%r 顶 %r' % (r, c))
                old = old_range.get(q) if isinstance(old_range, dict) else None
                if ok and isinstance(old, list) and len(old) == 2:
                    check('v10.signature 区间不比旧的高 %s/%s' % (q, d), r[0] <= old[0] and r[1] <= old[1], '%r 旧 %r' % (r, old))
    seen = {}

    def gear(where, x):
        ok = isinstance(x, list) and len(x) == 2 and x[0] in (2, 3) and _is_int(x[1]) and x[1] > 0
        check(where, ok, '要是 [2 或 3, 编号]：%r' % (x,))
        if ok:
            check('v10.signature 不重复', tuple(x) not in seen, '%r 同时在 %s 和 %s' % (x, seen.get(tuple(x)), where))
            seen[tuple(x)] = where
            _need_ref(bad, where, _db_ids('Weapons.json' if x[0] == 2 else 'Armors.json', db_dir), x[1])

    def base_cap(where, r):
        check(where, _in(r.get('base'), 0, 1) and _in(r.get('cap'), 0, 1) and 0 < r['base'] <= r['cap'], '要 0<base≤cap≤1：%r' % ([r.get('base'), r.get('cap')],))

    def troops(where, x):
        ok = _pos_ints(x) and bool(x) and len(set(x)) == len(x)
        check(where, ok, '要是不重复的敌群号')
        for tid in (x if ok else []):
            _need_ref(bad, where, _db_ids('Troops.json', db_dir), tid)

    rare = g.get('rare2')
    check('v10.signature.rare2', isinstance(rare, dict) and bool(rare) and all(isinstance(r, dict) and set(r) == {'base', 'cap', 'gear'} and isinstance(r['gear'], list)
                                                                              for r in rare.values()), '每档要有 base、cap、gear')
    for k, r in (rare.items() if isinstance(rare, dict) else []):
        if isinstance(r, dict) and isinstance(r.get('gear'), list):
            base_cap('v10.signature.rare2.%s' % k, r)
            for x in r['gear']:
                gear('v10.signature.rare2.%s.gear' % k, x)
    for k in ('raw_only', 'removed'):
        check('v10.signature.' + k, isinstance(g.get(k), list), '要是列表')
        for x in (g.get(k) if isinstance(g.get(k), list) else []):
            gear('v10.signature.' + k, x)
    for k, need, more in (('epic', {'gear', 'p', 'troops'}, {'diffs', 'hall_troops', 'summit', 'keep_rows'}), ('troop_rare', {'gear', 'base', 'cap', 'troops'}, set())):
        rows = g.get(k)
        check('v10.signature.' + k, isinstance(rows, list) and bool(rows), '要是非空列表')
        for i, r in enumerate(rows if isinstance(rows, list) else []):
            w = 'v10.signature.%s[%d]' % (k, i)
            ok = isinstance(r, dict) and need <= set(r) <= need | more
            check(w + ' 的键', ok, '%r' % (sorted(r) if isinstance(r, dict) else r,))
            if not ok:
                continue
            gear(w + '.gear', r['gear'])
            troops(w + '.troops', r['troops'])
            if k == 'epic':
                check(w + '.p', _in(r['p'], 0, 0.01) and r['p'] > 0, '绝世要在 (0, 1%%]：%r' % (r['p'],))
                if 'diffs' in r:
                    check(w + '.diffs', isinstance(r['diffs'], list) and bool(r['diffs']) and set(r['diffs']) <= set(K5_DIFFS), '%r' % (r['diffs'],))
                if 'hall_troops' in r:
                    troops(w + '.hall_troops', r['hall_troops'])
                for f in ('summit', 'keep_rows'):
                    if f in r:
                        check(w + '.' + f, isinstance(r[f], bool), '要是真假值')
            else:
                base_cap(w, r)


def drop_table_rules(t: dict, db_dir: Path = None) -> list:
    bad, check = _checker()
    check('version', _is_int(t.get('version')), '要是整数')
    g = t.get('generic', {})
    check('generic.pieces', _in(g.get('pieces'), 0, 10) and g.get('pieces') > 0, '要在 (0,10]：%r' % g.get('pieces'))
    fl = g.get('floors')
    floors_ok = isinstance(fl, list) and len(fl) == 2 and all(_is_int(x) for x in fl) and 1 <= fl[0] <= fl[1] <= K5_FLOOR_MAX
    check('generic.floors', floors_ok, '要是 [起,止]，1～%d 且起≤止：%r' % (K5_FLOOR_MAX, fl))
    fm = g.get('floor_mult', {})
    check('generic.floor_mult', isinstance(fm, dict) and all(str(k).isdigit() and 1 <= int(k) <= K5_FLOOR_MAX and _in(v, 0.01, 100)
                                                           for k, v in fm.items()), '键要是 1～%d 的层号、倍数在 0.01～100：%r' % (K5_FLOOR_MAX, fm))
    qw = g.get('quality_weights')
    check('generic.quality_weights', isinstance(qw, list) and qw and all(_is_int(x) and x >= 0 for x in qw) and sum(qw) > 0,
          '要是非负整数且不全为 0：%r' % (qw,))
    for k in ('top_grade', 'table_cut_grade'):
        check('generic.' + k, _is_int(g.get(k)) and 0 <= g.get(k) <= K5_GRADE_MAX, '要是 0～%d 的整数：%r' % (K5_GRADE_MAX, g.get(k)))
    check('generic.level_window', _is_int(g.get('level_window')) and g.get('level_window') > 0, '要是正整数：%r' % g.get('level_window'))
    for k in ('smart_share', 'rare_below'):
        check('generic.' + k, _in(g.get(k), 0, 1), '要在 0～1：%r' % g.get(k))
    lv = g.get('level_by_floor')
    lv_ok = isinstance(lv, list) and lv and all(isinstance(r, list) and len(r) == 2 and all(_is_int(x) and x > 0 for x in r) for r in lv)
    check('generic.level_by_floor', lv_ok, '要是 [[层, 等级], …] 正整数：%r' % (lv,))
    if lv_ok:
        check('generic.level_by_floor 顺序', all(a[0] < b[0] and a[1] <= b[1] for a, b in zip(lv, lv[1:])), '层要严格递增、等级不降')
        check('generic.level_by_floor 范围', lv[0][0] == 1 and lv[-1][0] <= K5_FLOOR_MAX, '要从第 1 层起、不超过 %d 层' % K5_FLOOR_MAX)
    gd = t.get('guardian', {})
    check('guardian.first', _pos_ints(gd.get('first'), 2), '要是 [高一档件数, 门槛档件数] 两个正整数：%r' % (gd.get('first'),))
    for k in ('repeat', 'late_repeat'):
        check('guardian.' + k, _is_int(gd.get(k)) and gd.get(k) > 0, '要是正整数：%r' % gd.get(k))
    check('guardian.late_floors', _is_int(gd.get('late_floors')) and 1 <= gd.get('late_floors') <= K5_FLOOR_MAX, '要是 1～%d 的层号：%r' % (K5_FLOOR_MAX, gd.get('late_floors')))
    bt = t.get('dungeon_up', {}).get('by_tier')
    check('dungeon_up.by_tier', isinstance(bt, list) and len(bt) == 4 and all(_in(x, 1, 100) for x in bt) and bt == sorted(bt),
          '要是普通～王者四档、≥1 且不降：%r' % (bt,))
    b = t.get('bonus', {})
    check('bonus.k', _in(b.get('k'), 1, 100000), '要是正数：%r' % b.get('k'))
    tiers = b.get('tiers')
    tiers_ok = isinstance(tiers, list) and tiers and all(isinstance(r, list) and len(r) == 2 and all(_is_int(x) and x > 0 for x in r) for r in tiers)
    check('bonus.tiers', tiers_ok and all(a[0] < c[0] and a[1] <= c[1] for a, c in zip(tiers, tiers[1:])), '要是 [[原值小于, 新值], …]，两列都递增：%r' % (tiers,))
    check('bonus.top', _is_int(b.get('top')) and b.get('top') > 0 and (not tiers_ok or b.get('top') >= tiers[-1][1]), '要是正整数且不小于最后一档新值：%r' % b.get('top'))
    for k in ('treasure_hunter', 'soul_drain'):
        check('bonus.' + k, _is_int(b.get(k)) and b.get(k) >= 0, '要是非负整数：%r' % b.get(k))
    check('bonus.negative_floor', _is_int(b.get('negative_floor')) and -100 < b.get('negative_floor') < 0, '要在 -99～-1：%r' % b.get('negative_floor'))
    ig = b.get('ignore_skills')
    check('bonus.ignore_skills', _pos_ints(ig) and len(set(ig)) == len(ig), '要是不重复的技能号：%r' % (ig,))
    sk = _db_ids('Skills.json', db_dir)
    for sid in (ig if _pos_ints(ig) else []):
        _need_ref(bad, 'bonus.ignore_skills', sk, sid)
    s = t.get('signature', {})
    gr = s.get('gear_range', {})
    check('signature.gear_range', isinstance(gr, dict) and gr and all(str(k).isdigit() and 0 <= int(k) <= K5_GRADE_MAX and isinstance(v, list) and len(v) == 2
                                                                     and all(_in(x, 0, 1) for x in v) and v[0] <= v[1] for k, v in gr.items()),
          '键要是 0～%d 的品质档，值 [下限, 上限] 在 0～1 且下限≤上限：%r' % (K5_GRADE_MAX, gr))
    for k in ('item_base', 'item_floor', 'prd_exact_from'):
        check('signature.' + k, _in(s.get(k), 0, 1), '要在 0～1：%r' % s.get(k))
    # 掉率重设计 v1.0（T830）；C2～C5 往这一段加键时在这里补规则，不认识的键报错
    v = t.get('v10')
    check('v10', isinstance(v, dict), '要是对象')
    if isinstance(v, dict):
        known = {'_note', 'bonus', 'diff_mult', 'item_no_floor_max', 'item_floor_keep_ids', 'prd_fine_snap', 'generic', 'signature'}
        check('v10 的键', set(v) <= known, '不认识：%r' % sorted(set(v) - known))
        vb = v.get('bonus', {})
        vb = vb if isinstance(vb, dict) else {}
        check('v10.bonus 的键', set(vb) <= {'k', 'eff_cap'}, '不认识：%r' % sorted(set(vb) - {'k', 'eff_cap'}))
        check('v10.bonus.k', _in(vb.get('k'), 1, 100000), '要是正数：%r' % vb.get('k'))
        check('v10.bonus.eff_cap', _in(vb.get('eff_cap'), 1, 1000) and _num(vb.get('k')) and vb['eff_cap'] < vb['k'],
              '要是正数且小于 k（不然永远到不了顶）：%r' % vb.get('eff_cap'))
        check('v10.bonus 不比旧曲线高', _num(vb.get('k')) and _num(b.get('k')) and vb['k'] <= b['k'], 'v10 %r，bonus.k %r' % (vb.get('k'), b.get('k')))
        dm = v.get('diff_mult')
        dm_ok = isinstance(dm, dict) and set(dm) == set(K5_DIFFS) and all(_in(x, 1, 100) for x in dm.values())
        check('v10.diff_mult', dm_ok, '要五档都有、都 ≥1：%r' % (dm,))
        if dm_ok:
            seq = [dm[d] for d in K5_DIFFS]
            check('v10.diff_mult 顺序', seq == sorted(seq), '难度越高不能越低：%r' % (seq,))
        nf = v.get('item_no_floor_max')
        check('v10.item_no_floor_max', _in(nf, 0, 1) and nf > 0 and _num(s.get('item_floor')) and nf <= s['item_floor'], '要在 (0, signature.item_floor]：%r' % (nf,))
        fk = v.get('item_floor_keep_ids')
        fk_ok = isinstance(fk, list) and all(_is_int(x) and x > 0 for x in fk) and len(set(fk)) == len(fk)
        check('v10.item_floor_keep_ids', fk_ok, '要是不重复的正整数道具号列表：%r' % (fk,))
        if fk_ok:
            item_ids_v10 = _db_ids('Items.json', db_dir)
            for iid in fk:
                _need_ref(bad, 'v10.item_floor_keep_ids', item_ids_v10, iid)
        check('v10.prd_fine_snap', _in(v.get('prd_fine_snap'), 0, 0.001) and v.get('prd_fine_snap') > 0, '要在 (0, 0.001]：%r' % v.get('prd_fine_snap'))
        vg = v.get('generic')
        check('v10.generic', isinstance(vg, dict), '要是对象')
        if isinstance(vg, dict):
            g_known = {
                'pool_rare_below', 'f1_25_weights', 'f26_30_from',
                'f26_30_wild_epic', 'f26_30_king_epic',
                'f26_30_wild_imm', 'f26_30_king_imm', 'f26_30_tier_t',
                'slot_weights_10', 'min_slot_cands', 'reroll_cut_raw',
            }
            check('v10.generic 的键', set(vg) <= g_known, '不认识：%r' % sorted(set(vg) - g_known))
            check('v10.generic.pool_rare_below', _in(vg.get('pool_rare_below'), 0, 1) and vg.get('pool_rare_below') > 0,
                  '要在 (0,1]：%r' % vg.get('pool_rare_below'))
            fw = vg.get('f1_25_weights')
            check('v10.generic.f1_25_weights', isinstance(fw, list) and len(fw) == 4 and all(_is_int(x) and x >= 0 for x in fw) and sum(fw) == 100,
                  '要是 4 个非负整数且和为 100：%r' % (fw,))
            check('v10.generic.f26_30_from', _is_int(vg.get('f26_30_from')) and 1 <= vg.get('f26_30_from') <= K5_FLOOR_MAX,
                  '要是 1～%d 的整数：%r' % (K5_FLOOR_MAX, vg.get('f26_30_from')))
            we = vg.get('f26_30_wild_epic')
            ke = vg.get('f26_30_king_epic')
            check('v10.generic.f26_30_wild_epic', _in(we, 0, 1), '要在 0～1：%r' % (we,))
            check('v10.generic.f26_30_king_epic', _in(ke, 0, 1), '要在 0～1：%r' % (ke,))
            wi = vg.get('f26_30_wild_imm')
            ki = vg.get('f26_30_king_imm')
            wi_ok = isinstance(wi, dict) and set(wi) == set(K5_DIFFS) and all(_in(x, 0, 1) and x > 0 for x in wi.values())
            ki_ok = isinstance(ki, dict) and set(ki) == set(K5_DIFFS) and all(_in(x, 0, 1) and x > 0 for x in ki.values())
            check('v10.generic.f26_30_wild_imm', wi_ok, '要五档都有且在 (0,1]：%r' % (wi,))
            check('v10.generic.f26_30_king_imm', ki_ok, '要五档都有且在 (0,1]：%r' % (ki,))
            if wi_ok and _in(we, 0, 1):
                check('v10.generic.f26_30_wild_imm 上界', all(we + wi[d] < 1.0 for d in K5_DIFFS), '史诗＋不朽不能 ≥1')
            if ki_ok and _in(ke, 0, 1):
                check('v10.generic.f26_30_king_imm 上界', all(ke + ki[d] < 1.0 for d in K5_DIFFS), '史诗＋不朽不能 ≥1')
            if wi_ok and ki_ok:
                check('v10.generic 王者不朽不低于野外', all(ki[d] >= wi[d] for d in K5_DIFFS), '王者不朽占比不能低于野外')
            tt = vg.get('f26_30_tier_t')
            check('v10.generic.f26_30_tier_t', isinstance(tt, list) and len(tt) == 4 and all(_in(x, 0, 1) for x in tt)
                  and tt == sorted(tt) and tt[0] == 0 and tt[-1] == 1, '要是四档递增插值 [0,…,1]：%r' % (tt,))
            sw = vg.get('slot_weights_10')
            reg10 = {'1', '2', '3', '4', '5', '6', '7', '8', '9', '10'}
            sw_ok = isinstance(sw, dict) and set(sw) == reg10 and all(_is_int(x) and x > 0 for x in sw.values()) and sum(sw.values()) == 100
            check('v10.generic.slot_weights_10', sw_ok, '要是 10 个常规栏位（1～10）的正整数权重且和为 100：%r' % (sw,))
            check('v10.generic.min_slot_cands', _is_int(vg.get('min_slot_cands')) and 1 <= vg.get('min_slot_cands') <= 20,
                  '要是 1～20 的整数：%r' % vg.get('min_slot_cands'))
            check('v10.generic.reroll_cut_raw', _in(vg.get('reroll_cut_raw'), 0, 1) and vg.get('reroll_cut_raw') > 0,
                  '要在 (0,1]：%r' % vg.get('reroll_cut_raw'))
        _drop_signature_v10(bad, check, v.get('signature'), gr, db_dir)
    od = t.get('orb_drop', {})
    check('orb_drop', isinstance(od, dict), '要是对象')
    if isinstance(od, dict):
        check('orb_drop.guardian_first', _is_int(od.get('guardian_first')) and od.get('guardian_first') > 0,
              '要是正整数：%r' % od.get('guardian_first'))
        check('orb_drop.boss_rate', _in(od.get('boss_rate'), 0, 1) and od.get('boss_rate') > 0,
              '要在 (0,1]：%r' % od.get('boss_rate'))
        ofl = od.get('floors')
        ofl_ok = isinstance(ofl, list) and len(ofl) == 2 and all(_is_int(x) for x in ofl) and 1 <= ofl[0] <= ofl[1] <= K5_FLOOR_MAX
        check('orb_drop.floors', ofl_ok, '要是 [起,止]，1～%d 且起≤止：%r' % (K5_FLOOR_MAX, ofl))
        bands = od.get('bands')
        bands_ok = isinstance(bands, list) and bool(bands) and all(isinstance(b, dict) for b in bands)
        check('orb_drop.bands', bands_ok, '要是非空对象列表')
        if bands_ok:
            item_ids = _db_ids('Items.json', db_dir)
            prev_to = None
            prev_ranks = None
            row_ok = True
            for i, b in enumerate(bands):
                bf, bt = b.get('from'), b.get('to')
                iid = b.get('item_id')
                rk = b.get('ranks')
                wt = b.get('weights')
                f_ok = _is_int(bf) and _is_int(bt) and 1 <= bf <= bt <= K5_FLOOR_MAX
                r_ok = isinstance(rk, list) and len(rk) == 2 and all(_is_int(x) and 1 <= x <= 5 for x in rk) and rk[0] <= rk[1]
                w_ok = isinstance(wt, list) and len(wt) == 5 and all(_is_int(x) and x >= 0 for x in wt) and sum(wt) == 100
                check('orb_drop.bands[%d].范围' % i, f_ok, '%r～%r' % (bf, bt))
                check('orb_drop.bands[%d].item_id' % i, _is_int(iid) and iid > 0, '%r' % (iid,))
                check('orb_drop.bands[%d].name' % i, _text(b.get('name')), '%r' % (b.get('name'),))
                check('orb_drop.bands[%d].ranks' % i, r_ok, '%r' % (rk,))
                check('orb_drop.bands[%d].weights' % i, w_ok, '%r' % (wt,))
                if _is_int(iid) and iid > 0:
                    _need_ref(bad, 'orb_drop.bands[%d].item_id' % i, item_ids, iid)
                if r_ok and w_ok:
                    nz = [idx + 1 for idx, v in enumerate(wt) if v > 0]
                    check('orb_drop.bands[%d].ranks对weights' % i, bool(nz) and [nz[0], nz[-1]] == rk,
                          'ranks=%r weights=%r' % (rk, wt))
                if f_ok:
                    if prev_to is not None:
                        check('orb_drop.bands 连续', bf == prev_to + 1, '第 %d 段起 %d ≠ 上段止 %d + 1' % (i, bf, prev_to))
                    prev_to = bt
                else:
                    row_ok = False
                if r_ok:
                    if prev_ranks is not None:
                        check('orb_drop.bands[%d].ranks不降' % i, rk[0] >= prev_ranks[0] and rk[1] >= prev_ranks[1],
                              '%r → %r' % (prev_ranks, rk))
                    prev_ranks = rk
                else:
                    row_ok = False
            if row_ok and ofl_ok:
                check('orb_drop.bands 覆盖 floors', bands[0]['from'] == ofl[0] and bands[-1]['to'] == ofl[1],
                      '[%d,%d] ≠ %r' % (bands[0]['from'], bands[-1]['to'], ofl))
            codex_path = (db_dir or DB_DIR) / 'CodexOrbs.json'
            if codex_path.is_file() and row_ok and ofl_ok and _num(od.get('boss_rate')):
                codex = json.loads(codex_path.read_text(encoding='utf-8'))
                check('orb_drop.boss_rate 同 CodexOrbs', same(od['boss_rate'], codex.get('dropRate', -1)),
                      '表 %r，CodexOrbs %r' % (od['boss_rate'], codex.get('dropRate')))
                cbands = codex.get('bands', [])
                for f in range(ofl[0], ofl[1] + 1):
                    mine = next((b for b in bands if b['from'] <= f <= b['to']), None)
                    theirs = next((b for b in cbands if int(b['from']) <= f <= int(b['to'])), None)
                    if mine and theirs:
                        check('orb_drop 第%d层同CodexOrbs' % f,
                              mine['item_id'] == int(theirs['itemId']) and mine['weights'] == [int(x) for x in theirs['weights']],
                              '表 (%r,%r) ≠ CodexOrbs (%r,%r)' % (mine['item_id'], mine['weights'], theirs['itemId'], theirs['weights']))
    bd = t.get('breaker_drop')
    if bd is not None:
        check('breaker_drop 是对象', isinstance(bd, dict))
        if isinstance(bd, dict):
            tr = bd.get('trial', {})
            sl = bd.get('seal', {})
            ir = bd.get('iron', {})
            check('breaker_drop.trial.floors 是 [22, 27]', tr.get('floors') == [22, 27], str(tr.get('floors')))
            check('breaker_drop.seal.floors 是 [28, 31]', sl.get('floors') == [28, 31], str(sl.get('floors')))
            check('breaker_drop.iron.floors 是 [30, 31]', ir.get('floors') == [30, 31], str(ir.get('floors')))
            for k in ('boss_rate', 'elite_rate'):
                check('breaker_drop.trial.%s 在 (0,1]' % k, _in(tr.get(k), 0, 1) and tr.get(k) > 0, str(tr.get(k)))
            for k in ('guardian_rate', 'elite_rate', 'floor31_rate'):
                check('breaker_drop.seal.%s 在 (0,1]' % k, _in(sl.get(k), 0, 1) and sl.get(k) > 0, str(sl.get(k)))
            tr_dirs, sl_dirs = set(), set()
            for b in tr.get('bands', []):
                tr_dirs.update(b.get('directions', []))
            for b in sl.get('bands', []):
                sl_dirs.update(b.get('directions', []))
            check('breaker_drop.trial 覆盖 6 方向', tr_dirs == {1, 2, 3, 4, 5, 6}, str(sorted(tr_dirs)))
            check('breaker_drop.seal.bands 覆盖 6 方向', sl_dirs == {1, 2, 3, 4, 5, 6}, str(sorted(sl_dirs)))
            f31 = sl.get('floor31_troops', {})
            troop_ids = _db_ids('Troops.json', db_dir)
            f31_dirs = set()
            for tk, ds in f31.items():
                check('breaker_drop.floor31_troops 敌群号有效', str(tk).isdigit() and (troop_ids is None or int(tk) in troop_ids), str(tk))   # 没有 Troops 转换产物照 _db_ids 约定只查格式
                f31_dirs.update(ds if isinstance(ds, list) else [])
            check('breaker_drop.floor31_troops 覆盖 6 方向', f31_dirs == {1, 2, 3, 4, 5, 6}, str(sorted(f31_dirs)))
            check('breaker_drop.iron.rate 在 (0,1]', _in(ir.get('rate'), 0, 1) and ir.get('rate') > 0, str(ir.get('rate')))
            breaker_v10_rules(bd.get('v10'), check)
            bw_path = DATA_DIR / 'breaker_weapons.json'
            if bw_path.is_file():
                bw = json.loads(bw_path.read_text(encoding='utf-8'))
                check('breaker_drop.iron.item_id 同 breaker_weapons.iron_item',
                      ir.get('item_id') == bw.get('iron_item'), '%r vs %r' % (ir.get('item_id'), bw.get('iron_item')))
    return bad


BREAKER_ENTRIES = ('f31', 'trial_boss', 'abyss_elite', 'trial_elite')


def breaker_v10_rules(v, check) -> None:
    """T835（掉率重设计 v1.0 卡 4）：破印兵器四个可反复入口的五档基础率、硬顶和保底。"""
    check('breaker_drop.v10', isinstance(v, dict), '要是对象')
    if not isinstance(v, dict):
        return
    known = {'_note', 'pity', 'guardian_first_sure', 'rechallenge_troops', 'entries'}
    check('breaker_drop.v10 的键', set(v) <= known, '不认识：%r' % sorted(set(v) - known))
    check('breaker_drop.v10.pity', _is_int(v.get('pity')) and v['pity'] >= 2, '要是 ≥2 的整数：%r' % v.get('pity'))
    check('breaker_drop.v10.guardian_first_sure', isinstance(v.get('guardian_first_sure'), bool), '要是真假值')
    rt = v.get('rechallenge_troops')
    check('breaker_drop.v10.rechallenge_troops', isinstance(rt, list) and bool(rt) and all(_is_int(x) and x > 0 for x in rt), '要是敌群号列表：%r' % (rt,))
    en = v.get('entries')
    ok = isinstance(en, dict) and set(en) == set(BREAKER_ENTRIES)
    check('breaker_drop.v10.entries', ok, '要正好四个入口')
    if not ok:
        return
    for name in BREAKER_ENTRIES:
        row = en[name]
        shaped = isinstance(row, dict) and set(row) == {'rate', 'cap'} and all(
            isinstance(row[k], dict) and set(row[k]) == set(K5_DIFFS) and all(_in(x, 0, 1) and 0 < x < 1 for x in row[k].values()) for k in ('rate', 'cap'))
        check('breaker_drop.v10.%s' % name, shaped, 'rate、cap 要五档都有、都在 (0,1)')
        if not shaped:
            continue
        for k in ('rate', 'cap'):
            seq = [row[k][d] for d in K5_DIFFS]
            check('breaker_drop.v10.%s.%s 不倒挂' % (name, k), seq == sorted(seq), '难度越高不能越低：%r' % seq)
        check('breaker_drop.v10.%s 硬顶高于基础' % name, all(row['cap'][d] > row['rate'][d] for d in K5_DIFFS), '硬顶要高于基础率')


def check_drop_table(_args) -> bool:
    return _run_table('drop_table.json', drop_table_rules)


DROP_FX_TOP = {'version', 'tiers', 'alien_tiers', 'breaker_tiers', 'v10'}
DROP_FX_V10 = {'_note', 'tiers', 'dh_tiers', 'prestige_tier', 'immortal_tier', 'rift_alien_tiers', 'classic_alien_tiers'}
DROP_FX_LEGEND = {'armor:4486', 'armor:4538', 'armor:4536'}


def drop_fx_rules(t: dict, db_dir: Path = None) -> list:
    """稀有掉落特效分档（drop_fx.json）：T830-C5 的 v10 段是启封档独立分档，第 4 档只有三件绝世。"""
    bad = []

    def check(name, ok, detail=''):
        if not ok:
            bad.append('%s %s' % (name, detail))

    def tier(v):
        return isinstance(v, int) and not isinstance(v, bool) and 1 <= v <= 4

    check('顶层键', set(t) <= DROP_FX_TOP, '不认识：%r' % sorted(set(t) - DROP_FX_TOP))
    v = t.get('v10')
    check('v10', isinstance(v, dict), '要是对象')
    if not isinstance(v, dict):
        return bad
    check('v10 的键', set(v) == DROP_FX_V10, '多或缺：%r' % sorted(set(v) ^ DROP_FX_V10))
    for sec, tiers in (('tiers', t.get('tiers')), ('v10.tiers', v.get('tiers'))):
        ok = isinstance(tiers, dict) and bool(tiers)
        check(sec, ok, '要是非空对象')
        for k, n in (tiers.items() if ok else ()):
            check(sec, bool(re.fullmatch(r'(weapon|armor|item):[1-9][0-9]*', k)) and tier(n), '%s: %r' % (k, n))
    for sec in ('dh_tiers', 'rift_alien_tiers', 'classic_alien_tiers'):
        m = v.get(sec)
        check('v10.' + sec, isinstance(m, dict) and bool(m) and all(tier(n) for n in m.values()), '%r' % (m,))
    for sec in ('prestige_tier', 'immortal_tier'):
        check('v10.' + sec, tier(v.get(sec)), '%r' % (v.get(sec),))
    dh = v.get('dh_tiers')
    if isinstance(dh, dict) and tier(v.get('immortal_tier')):  # classify 先看 dh 再看品质、取高的：dh 档高了，没点名的不朽就落不到 immortal_tier
        over = {k: n for k, n in dh.items() if tier(n) and n > v['immortal_tier']}
        check('v10.dh_tiers 不高过 immortal_tier', not over, '%r' % over)
    if isinstance(v.get('tiers'), dict):
        four = {k for k, n in v['tiers'].items() if n == 4}
        check('v10.tiers 第 4 档', four == DROP_FX_LEGEND, '只能是三件绝世：%r' % sorted(four ^ DROP_FX_LEGEND))
    return bad


def check_drop_fx(_args) -> bool:
    return _run_table('drop_fx.json', drop_fx_rules)


def gojo_trials_rules(t: dict, six: dict = None, db_dir: Path = None) -> list:
    bad, check = _checker()
    for k in ('troop', 'shell_enemy', 'settle'):
        check(k, _is_int(t.get(k)) and t.get(k) > 0, '要是正整数：%r' % t.get(k))
    tint = t.get('tint')
    check('tint', isinstance(tint, list) and len(tint) == 3 and all(_in(x, 0, 1) for x in tint), '要是 3 个 0～1 的颜色分量：%r' % (tint,))
    check('def_nominal', _in(t.get('def_nominal'), 0, 1) and t.get('def_nominal') > 0, '要在 (0,1]：%r' % t.get('def_nominal'))
    tr = t.get('trials')
    if not isinstance(tr, dict) or not tr or sorted(tr) != [str(i) for i in range(1, len(tr) + 1)]:
        return bad + ['trials 的键要是从 1 起连续的试炼号：%r' % (sorted(tr) if isinstance(tr, dict) else tr)]
    troops = _db_ids('Troops.json', db_dir)
    enemies = _db_ids('Enemies.json', db_dir)
    _need_ref(bad, 'troop', troops, t.get('troop'))
    _need_ref(bad, 'shell_enemy', enemies, t.get('shell_enemy'))
    keys = set()
    for no, r in tr.items():
        w = 'trials.%s' % no
        for f in ('key', 'name', 'foe', 'sv'):
            check('%s.%s' % (w, f), _text(r.get(f)), '要有文字')
        check(w + '.key 不重复', r.get('key') not in keys, '重复：%r' % r.get('key'))
        keys.add(r.get('key'))
        check(w + '.hp_units', _is_int(r.get('hp_units')) and r.get('hp_units') > 0, '要是正整数：%r' % r.get('hp_units'))
        check(w + '.atk_def', _in(r.get('atk_def'), 0, 100) and r.get('atk_def') > 0, '要在 (0,100]：%r' % r.get('atk_def'))
        check(w + '.mdf_mat', _in(r.get('mdf_mat'), 0, 100), '要在 0～100：%r' % r.get('mdf_mat'))
        check(w + '.agi_rate', _in(r.get('agi_rate'), 0, 10) and r.get('agi_rate') > 0, '要在 (0,10]：%r' % r.get('agi_rate'))
        check(w + '.actions', _is_int(r.get('actions')) and 1 <= r.get('actions') <= 5, '要是 1～5 的整数：%r' % r.get('actions'))
        ra = r.get('ratio')
        check(w + '.ratio', isinstance(ra, dict) and ra and all(_text(k) and _in(v, 0, 1) and v > 0 for k, v in ra.items()), '要是 {招名: (0,1] 的占比}：%r' % (ra,))
        if 'awaken_below' in r:
            check(w + '.awaken_below', _in(r['awaken_below'], 0, 1) and 0 < r['awaken_below'] < 1, '要在 (0,1)：%r' % r['awaken_below'])
        if 'phase4_dmg_pct' in r:
            check(w + '.phase4_dmg_pct', _is_int(r['phase4_dmg_pct']) and 1 <= r['phase4_dmg_pct'] <= 100, '要是 1～100 的整数：%r' % r['phase4_dmg_pct'])
        if 'domain' in r:
            dm = r['domain']
            check(w + '.domain', isinstance(dm, dict) and sorted(dm) == ['every', 'first', 'turns'] and all(_is_int(v) and v > 0 for v in dm.values()),
                  '要有 first／every／turns 三个正整数：%r' % (dm,))
    return bad


def check_gojo_trials(_args) -> bool:
    return _run_table('gojo_trials.json', lambda t: gojo_trials_rules(t))


def money_table_rules(t: dict, db_dir: Path = None) -> list:
    bad, check = _checker()
    check('version', _is_int(t.get('version')), '要是整数')
    check('draft', isinstance(t.get('draft'), bool), '要是布尔')
    f = t.get('field_gold', {})
    bf = f.get('by_floor')
    check('field_gold.floor_max', _is_int(f.get('floor_max')) and 1 <= f.get('floor_max') <= K5_FLOOR_MAX, '要是 1～%d：%r' % (K5_FLOOR_MAX, f.get('floor_max')))
    check('field_gold.by_floor', _pos_ints(bf) and len(bf) == f.get('floor_max'), '要是 floor_max 个正整数：%r 个' % (len(bf) if isinstance(bf, list) else bf))
    pm = {k: v for k, v in t.get('price_mult', {}).items() if not k.startswith('_')}
    check('price_mult', isinstance(pm, dict) and set(pm) == set(K5_DIFFS) and all(_in(v, 0.01, 100) for v in pm.values()), '五档键要齐、倍数在 0.01～100：%r' % (pm,))
    if isinstance(pm, dict) and set(pm) == set(K5_DIFFS) and all(_num(v) for v in pm.values()):
        seq = [pm[d] for d in K5_DIFFS]
        check('price_mult 顺序', seq == sorted(seq), '难度越高价格倍数不降：%r' % seq)
    i = t.get('income', {})
    check('income.k', _in(i.get('k'), 1, 100000), '要是正数：%r' % i.get('k'))
    check('income.negative_floor', _is_int(i.get('negative_floor')) and -100 < i.get('negative_floor') < 0, '要在 -99～-1：%r' % i.get('negative_floor'))
    check('income.party_gold_double', _is_int(i.get('party_gold_double')) and i.get('party_gold_double') >= 0, '要是非负整数：%r' % i.get('party_gold_double'))
    ig = i.get('ignore_skills')
    check('income.ignore_skills', _pos_ints(ig) and len(set(ig)) == len(ig), '要是不重复的技能号：%r' % (ig,))
    sk = _db_ids('Skills.json', db_dir)
    for sid in (ig if _pos_ints(ig) else []):
        _need_ref(bad, 'income.ignore_skills', sk, sid)
    bg = t.get('sell', {}).get('by_grade')
    check('sell.by_grade', isinstance(bg, list) and len(bg) == K5_GRADE_MAX + 1 and all(_in(x, 0, 1000) for x in bg) and bg == sorted(bg),
          '要是 0～%d 七档、非负且不降：%r' % (K5_GRADE_MAX, bg))
    r = t.get('reforge', {})
    check('reforge.base', _in(r.get('base'), 0, 1e6) and r.get('base') > 0, '要是正数：%r' % r.get('base'))
    tc = r.get('tier_coef')
    check('reforge.tier_coef', isinstance(tc, list) and len(tc) == 4 and all(_in(x, 0, 1000) and x > 0 for x in tc) and tc == sorted(tc), '要是词条阶 1～4 的正系数、不降：%r' % (tc,))
    check('reforge.step', _in(r.get('step'), 0, 10), '要在 0～10：%r' % r.get('step'))
    check('reforge.cap', _in(r.get('cap'), 1, 1000), '要 ≥1：%r' % r.get('cap'))
    check('reforge.lock_mult', _in(r.get('lock_mult'), 1, 1000), '要 ≥1：%r' % r.get('lock_mult'))
    check('reforge.lock_max', _is_int(r.get('lock_max')) and r.get('lock_max') >= 0, '要是非负整数：%r' % r.get('lock_max'))
    adv = t.get('advance', {}).get('gold')
    check('advance.gold', _pos_ints(adv, strict=True), '要是逐阶严格变贵的正整数：%r' % (adv,))
    tn = t.get('training', {})
    check('training.params', tn.get('params') == 8, '修炼是八项属性，要是 8：%r' % tn.get('params'))
    check('training.levels', _is_int(tn.get('levels')) and tn.get('levels') > 0, '要是正整数：%r' % tn.get('levels'))
    check('training.floors_per_level', _is_int(tn.get('floors_per_level')) and tn.get('floors_per_level') > 0, '要是正整数：%r' % tn.get('floors_per_level'))
    if _is_int(tn.get('levels')) and _is_int(tn.get('floors_per_level')):
        check('training 开放层', tn['levels'] * tn['floors_per_level'] <= K5_FLOOR_MAX, '级数×每级层数不能超过 %d 层' % K5_FLOOR_MAX)
    check('training.first', _in(tn.get('first'), 0, 1e6) and tn.get('first') > 0, '要是正数：%r' % tn.get('first'))
    check('training.step', _in(tn.get('step'), 0, 10), '要在 0～10：%r' % tn.get('step'))
    check('training.pct_per_level', _in(tn.get('pct_per_level'), 0, 1) and tn.get('pct_per_level') > 0, '要在 (0,1]：%r' % tn.get('pct_per_level'))
    s = t.get('scale', {})
    check('scale.price', _in(s.get('price'), 0, 1e6) and s.get('price') > 0, '要是正数：%r' % s.get('price'))
    check('scale.max_buys', _is_int(s.get('max_buys')) and s.get('max_buys') >= 1, '要是正整数：%r' % s.get('max_buys'))
    check('scale.famine_mult', _in(s.get('famine_mult'), 1, 100), '要 ≥1：%r' % s.get('famine_mult'))
    for k in ('oil', 'wine'):
        check('scale.' + k, _in(s.get(k), 0, 1), '要在 0～1：%r' % s.get(k))
    return bad


def check_money_table(_args) -> bool:
    return _run_table('money_table.json', money_table_rules)


RING_LAYERS = ('band', 'center', 'orb')
RING_INTROS = ('burn', 'fade')
RING_ART_DIR = PROJECT / 'content' / 'tianqi' / 'ring_style'
RING_WHEN = {'qiyin_set_pieces', 'orig_set_full', 'jingyin', 'runeword_active', 'relic', 'qiyin_artifact', 'qiyin_weapon', 'qiyin_engrave', 'breaker_seal', 'item_tag'}
RING_COLOR_RE = re.compile(r'^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$')


def ring_styles_rules(t: dict, art_dir: Path = None, res_root: Path = None) -> list:
    """art_dir／res_root 给反例测试换目录；文件不在只报缺图（XTianqiRingStyle 没图用灰圈占位，但表里写了就该有）。"""
    bad, check = _checker()
    art_dir = art_dir or RING_ART_DIR
    res_root = res_root or PROJECT
    check('version', _is_int(t.get('version')), '要是整数')
    tints = t.get('seal_tints', {})
    check('seal_tints', isinstance(tints, dict) and sorted(tints) == sorted(QIYIN_SEALS) and all(isinstance(v, str) and RING_COLOR_RE.match(v) for v in tints.values()),
          '键要正好是七印、值是 #RRGGBB：%r' % (tints,))
    st = t.get('styles', {})
    if not isinstance(st, dict) or not st:
        return bad + ['styles 要是非空的 {样式键: 样式}']
    for k, s in st.items():
        w = 'styles.%s' % k
        check(w + '.layer', s.get('layer') in RING_LAYERS, '要是 %s 之一：%r' % (RING_LAYERS, s.get('layer')))
        if s.get('layer') != 'orb' or 'name' in s:
            check(w + '.name', isinstance(s.get('name'), str), '要有 name 字段（可为空串）')
        if 'priority' in s:
            check(w + '.priority', _is_int(s['priority']) and 0 <= s['priority'] <= 100, '要是 0～100 的整数：%r' % s['priority'])
        elif s.get('layer') in ('band', 'center'):
            bad.append('%s.priority 缺：环身、环心要有优先级' % w)
        if 'intro' in s:
            check(w + '.intro', s['intro'] in RING_INTROS, '要是 %s 之一：%r' % (RING_INTROS, s['intro']))
        for ck, cv in (s.get('style') or {}).items():
            if isinstance(cv, str):
                check(w + '.style.' + ck, bool(RING_COLOR_RE.match(cv)), '颜色要是 #RRGGBB(AA)：%r' % cv)
        mo = s.get('motion')
        if mo is not None:
            check(w + '.motion', isinstance(mo, dict) and all(_in(mo.get(f), 0, 100) for f in ('spin', 'breath', 'motes')) and _is_int(mo.get('motes'))
                  and isinstance(mo.get('mote_color'), str) and RING_COLOR_RE.match(mo['mote_color']), '要有 spin／breath／motes（整数）／mote_color')
        hf = s.get('half')
        if hf is not None:
            check(w + '.half', isinstance(hf, dict) and _in(hf.get('dim'), 0, 1) and _text(hf.get('suffix')), '要有 dim（0～1）和 suffix')
        if 'tint_by' in s:
            check(w + '.tint_by', s['tint_by'] in ('seal', 'quality'), '目前只认 seal／quality：%r' % s['tint_by'])
        if 'outline_w' in s:
            check(w + '.outline_w', _in(s['outline_w'], 0, 20), '要在 0～20：%r' % s['outline_w'])
        if 'red_safe_tint' in s:
            check(w + '.red_safe_tint', isinstance(s['red_safe_tint'], str) and bool(RING_COLOR_RE.match(s['red_safe_tint'])), '要是 #RRGGBB：%r' % s['red_safe_tint'])
        art = s.get('art')
        if s.get('layer') in ('band', 'center', 'orb') and k != 'glint' and 'tint_by' not in s or art is not None and not isinstance(art, dict):
            check(w + '.art', isinstance(art, dict) and art, '要有 art')
        for ak, av in (art or {}).items():
            if ak in ('band', 'frame'):
                check('%s.art.%s' % (w, ak), isinstance(av, str) and (art_dir / av).is_file(), '图 %r 不在 content/tianqi/ring_style/' % av)
            elif ak == 'circle':
                ok = isinstance(av, str) and av.startswith('res://') and (res_root / av[len('res://'):]).is_file()
                check('%s.art.circle' % w, ok, '图 %r 不存在' % av)
            elif ak == 'circle_a':
                check('%s.art.circle_a' % w, _in(av, 0, 1), '要在 0～1：%r' % av)
            elif ak == 'circle_tint':
                check('%s.art.circle_tint' % w, isinstance(av, str) and bool(RING_COLOR_RE.match(av)), '要是 #RRGGBB：%r' % av)
    rules = t.get('rules')
    if not isinstance(rules, list) or not rules:
        return bad + ['rules 要是非空列表']
    for i, r in enumerate(rules):
        w = 'rules[%d]' % i
        sk = r.get('style', '')
        when = r.get('when')
        check(w + '.when', isinstance(when, dict) and when and set(when) <= RING_WHEN, '要是非空条件、键只能是 %s：%r' % (sorted(RING_WHEN), when))
        if not isinstance(sk, str):
            bad.append('%s.style 要是字符串' % w)
            continue
        if '{seal}' in sk:
            want = [sk.replace('{seal}', x) for x in QIYIN_SEALS]
        elif '{line}' in sk:
            want = [sk.replace('{line}', x) for x in ('death', 'war', 'famine', 'plague')]
        else:
            want = [sk]
        for x in want:
            check(w + '.style', x in st, '样式 %r 不在 styles 里' % x)
        if isinstance(when, dict) and 'item_tag' in when:
            check(w + '.when.item_tag', when['item_tag'] == 'ring_style', '目前只认 ring_style：%r' % when['item_tag'])
    md = t.get('dots', {}).get('min_pieces')
    check('dots.min_pieces', _is_int(md) and 1 <= md <= QIYIN_SET_PIECES, '要是 1～%d 的整数：%r' % (QIYIN_SET_PIECES, md))
    return bad


def check_ring_styles(_args) -> bool:
    return _run_table('ring_styles.json', ring_styles_rules)


# breaker_weapons.json：XTianqiBreaker（T773 破印兵器）。code → 要的参数（stat_rate.param 可为 0，其余正整数）
BREAKER_FX = {
    'attack_times': ('value',),
    'attack_line_hit': ('value',),
    'warm': ('pct', 'max'),
    'turn_hits_skill_dmg': ('hits', 'value'),
    'dart_followup': ('pct', 'per_turn'),
    'shadow_stack': ('agi_pct', 'dmg_pct', 'max'),
    'ally_bolt': ('pct', 'per_turn'),
    'poise_strike': ('dmg_pct', 'tp'),
    'heavy_cost': ('mp_pct', 'tp_cost', 'def_ignore', 'dmg_pct'),
    'odd_thunder': ('dmg_pct', 'splash_pct'),
    'pierce_peak': ('dmg_pct', 'def_ignore'),
    'no_crit': (),
    'sure_hit': (),
    'crit_to_dmg': ('per_crit', 'value', 'max'),
    'execute_dmg': ('below_pct', 'value'),
    'kill_restore': ('mp_pct', 'tp', 'per_turn'),
    'low_hp_def_ignore': ('below_pct', 'def_ignore'),
    'missing_hp_dmg': ('step_pct', 'value', 'max'),
    'kill_next_def_ignore': ('def_ignore',),
    'ailment_res_down': ('value', 'turns'),
    'dot_dmg_bonus': ('value',),
    'elem_switch_bonus': ('dmg_pct', 'refund_pct'),
    'fire_ice_dual': ('weak_dmg_pct', 'status_chance', 'status_turns'),
    'debuff_count_dmg': ('per_debuff', 'max'),
    'extend_debuff': ('turns', 'per_target_turn'),
    'attack_as_skill': (),
    'attack_restore': ('tp', 'mp_pct'),
    'star_mark': ('turns', 'hit_pct', 'crit_dmg_pct'),
    'silent_aid': ('hp_pct', 'tp'),
    'attack_mp_restore': ('mp_pct',),
    'attack_cleanse': ('chance',),
    'support_mp_refund': ('mp_pct',),
    'stat_rate': ('param', 'value'),
    'periodic_shield': ('every_turns', 'hp_pct'),
    'shielded_dmg': ('value',),
    'heal_shield_taken': ('value',),
    'shield_bonus_dmg': ('shield_pct', 'atk_cap_pct'),
    'party_loss_shield': ('hp_pct', 'cooldown'),
    'hp_counter': ('min_hp_pct', 'pct', 'heal_pct', 'per_turn'),
}


def breaker_weapons_rules(t: dict, db_dir: Path = None) -> list:
    """结构；complete 为真时查 24 把、每类 2 把、每方向 4 把、同类方向互异、全库零重名、材料与底模引用有效。"""
    bad, check = _checker()
    st = t.get('stages', {})
    check('stages 是 trial、seal 两阶', set(st) == {'trial', 'seal'}, str(sorted(st)))
    for k, lv, q in (('trial', 65, 6), ('seal', 75, 8)):
        r = st.get(k, {})
        check('stages.%s 是 %d 级、旧档品质 %d' % (k, lv, q), r.get('level') == lv and r.get('quality') == q, str(r))
        check('stages.%s 有 prefix' % k, isinstance(r.get('prefix'), str))
    iron_id = t.get('iron_item', 0)
    check('iron_item 是正整数', _is_int(iron_id) and iron_id > 0, str(iron_id))
    item_ids = _db_ids('Items.json', db_dir) | ({iron_id} if _is_int(iron_id) and iron_id > 0 else set())
    for sec in ('craft_trial', 'upgrade'):
        blk = t.get(sec, {})
        check('%s.gold 是非负整数' % sec, _is_int(blk.get('gold')) and blk['gold'] >= 0, str(blk.get('gold')))
        check('%s.items 非空' % sec, isinstance(blk.get('items'), list) and bool(blk['items']), str(blk.get('items')))
        for m in blk.get('items', []):
            ok_item = _is_int(m.get('id')) and m['id'] in item_ids and _is_int(m.get('count')) and m['count'] > 0
            check('%s.items 物品号与数量有效' % sec, ok_item, str(m))
    rf = t.get('refine')  # T874 旧兵精铸（XTianqiBreaker.refine）
    if rf is not None:
        check('refine 的 min_floor、level、quality 是正整数，gold 非负', all(_is_int(rf.get(k)) and rf[k] > 0 for k in ('min_floor', 'level', 'quality')) and _is_int(rf.get('gold')) and rf['gold'] >= 0, str(rf))
        check('refine.prefix 非空', isinstance(rf.get('prefix'), str) and bool(rf['prefix']))
        check('refine.weapons 是武器号', bool(rf.get('weapons')) and all(_is_int(x) and x in _db_ids('Weapons.json', db_dir) for x in rf.get('weapons', [])), str(rf.get('weapons')))
        check('refine.prices 只写名单里的武器，物品号与数量有效', all(str(k).isdigit() and int(k) in rf.get('weapons', []) and _is_int(v.get('gold')) and v['gold'] >= 0 and v.get('items') and all(m.get('id') in item_ids and _is_int(m.get('count')) and m['count'] > 0 for m in v['items']) for k, v in rf.get('prices', {}).items()), str(rf.get('prices')))
        check('refine.main 只写名单里的武器，值是 atk／mat', all(str(k).isdigit() and int(k) in rf.get('weapons', []) and v in ('atk', 'mat') for k, v in rf.get('main', {}).items()), str(rf.get('main')))
        check('refine.items 物品号与数量有效', bool(rf.get('items')) and all(m.get('id') in item_ids and _is_int(m.get('count')) and m['count'] > 0 for m in rf.get('items', [])), str(rf.get('items')))
    weapons_db = json.loads(((db_dir or DB_DIR) / 'Weapons.json').read_text(encoding='utf-8'))
    db_names = {w['name'] for w in weapons_db if isinstance(w, dict) and w.get('name')}
    qy_path = DATA_DIR / 'qiyin_gear.json'
    if qy_path.is_file():
        qy = json.loads(qy_path.read_text(encoding='utf-8'))
        db_names.update(w['name'] for w in qy.get('weapons', []) if isinstance(w, dict) and w.get('name'))
    ws = t.get('weapons', [])
    keys, names, wtypes, dirs = [], [], {}, {}
    for w in ws:
        n = 'weapons.%s' % w.get('key')
        keys.append(w.get('key'))
        names.append(w.get('name'))
        check(n + ' key、name、desc 是非空文字', all(isinstance(w.get(k), str) and w[k] for k in ('key', 'name', 'desc')))
        check(n + ' wtype 1～12', _is_int(w.get('wtype')) and 1 <= w['wtype'] <= 12, str(w.get('wtype')))
        check(n + ' direction 1～6', _is_int(w.get('direction')) and 1 <= w['direction'] <= 6, str(w.get('direction')))
        check(n + ' base_id、element 是正整数', all(_is_int(w.get(k)) and w[k] > 0 for k in ('base_id', 'element')))
        check(n + ' 名称不与原库或七印重名', w.get('name') not in db_names, str(w.get('name')))
        bid = w.get('base_id')
        if _is_int(bid) and 0 < bid < len(weapons_db) and isinstance(weapons_db[bid], dict):
            tpl = weapons_db[bid]
            check(n + ' base_id wtype 匹配且非专武',
                  tpl.get('wtypeId') == w.get('wtype') and '<req_actors' not in str(tpl.get('note', '')),
                  'base=%s wt=%s' % (bid, tpl.get('wtypeId')))
        else:
            check(n + ' base_id 存在于 Weapons.json', False, str(bid))
        wtypes.setdefault(w.get('wtype'), []).append(w.get('direction'))
        dirs[w.get('direction')] = dirs.get(w.get('direction'), 0) + 1
        fx = w.get('effects', [])
        check(n + ' 有固有特效', bool(fx))
        for f in fx:
            c = f.get('code')
            check('%s 的 code 认识（归既有五池／既定通道）' % n, c in BREAKER_FX, str(c))
            for k in BREAKER_FX.get(c, ()):
                v = f.get(k)
                if c == 'stat_rate' and k == 'param':
                    check('%s.%s.%s 在 0～7' % (n, c, k), _is_int(v) and 0 <= v <= 7, str(v))
                else:
                    check('%s.%s.%s 是正整数' % (n, c, k), _is_int(v) and v > 0, str(v))
            check('%s.%s 没有多余的键' % (n, c), set(f) <= {'code'} | set(BREAKER_FX.get(c, ())), str(sorted(f)))
    check('key 不重复', len(set(keys)) == len(keys))
    check('name 不重复', len(set(names)) == len(names))
    for wt, ds in wtypes.items():
        check('武器类型 %s 最多 2 把、方向不同' % wt, len(ds) <= 2 and len(set(ds)) == len(ds), str(ds))
    check('complete 是布尔', isinstance(t.get('complete'), bool))
    if t.get('complete'):
        check('共 24 把', len(ws) == 24, str(len(ws)))
        check('12 类每类正好 2 把', sorted(wtypes) == list(range(1, 13)) and all(len(d) == 2 for d in wtypes.values()), str(wtypes))
        check('6 个方向每个正好 4 把', dirs == {d: 4 for d in range(1, 7)}, str(dirs))
    return bad


def check_breaker_weapons(_args) -> bool:
    return _run_table('breaker_weapons.json', breaker_weapons_rules)


TRUMPET_LIMIT_KEYS = ('弱者', '强者', '超强者')
TRUMPET_PCT_KEYS = ('aoe', 'single', 'low', 'high', 'over_time', 'heal_taken', 'taken', 'crit', 'after', 'late', 'drop', 'gold')
TRUMPET_RATE_KEYS = ('low_rate', 'high_rate', 'revive_hp')  # 0～100 的百分点


def trumpet_rules(t: dict, db_dir: Path = None) -> list:
    bad, check = _checker()
    check('version', _is_int(t.get('version')), '要是整数')
    d = t.get('drop', {})
    check('drop.difficulties', isinstance(d.get('difficulties'), list) and d['difficulties'] and set(d['difficulties']) <= set(K5_DIFFS)
          and len(set(d['difficulties'])) == len(d['difficulties']), '要是难度键（%s）且不重复：%r' % ('／'.join(K5_DIFFS), d.get('difficulties')))
    check('drop.base', _in(d.get('base'), 0, 100), '要在 0～100：%r' % d.get('base'))
    check('drop.step', _in(d.get('step'), 0, 100), '要在 0～100：%r' % d.get('step'))
    seg = d.get('segments')
    seg_ok = isinstance(seg, list) and seg and all(isinstance(r, list) and len(r) == 2 and all(_is_int(x) and x >= 0 for x in r) and r[0] <= r[1] for r in seg)
    check('drop.segments', seg_ok, '要是 [[起层,止层], …]，起≤止：%r' % (seg,))
    if seg_ok:
        check('drop.segments 衔接', seg[0][0] == 0 and all(b[0] == a[1] + 1 for a, b in zip(seg, seg[1:])), '要从 0 层起、前一段止层+1＝后一段起层（不留缝不重叠）')
    lm = t.get('limit', {})
    check('limit', isinstance(lm, dict) and sorted(lm) == sorted(TRUMPET_LIMIT_KEYS) and all(_is_int(v) and 0 < v <= 7 for v in lm.values()),
          '键要是 弱者／强者／超强者，值是 1～7：%r' % (lm,))
    if isinstance(lm, dict) and all(_is_int(lm.get(k)) for k in TRUMPET_LIMIT_KEYS):
        check('limit 顺序', lm['弱者'] >= lm['强者'] >= lm['超强者'], '越强的人可学越少：%r' % (lm,))
    fg = t.get('forget', {})
    check('forget', _text(fg.get('name')) and _text(fg.get('desc')), '要有 name 和 desc')
    check('forget.difficulties', isinstance(fg.get('difficulties'), list) and fg['difficulties'] and set(fg['difficulties']) <= set(K5_DIFFS), '要是难度键：%r' % (fg.get('difficulties'),))
    ch = t.get('chorus', {})
    check('chorus', _text(ch.get('name')) and _is_int(ch.get('first_turn_damage')) and 0 <= ch['first_turn_damage'] <= 100, '要有 name，first_turn_damage 是 0～100 的整数')
    sc = t.get('scrolls')
    if not isinstance(sc, list) or len(sc) != 7:
        return bad + ['scrolls 要正好七卷：%r' % (len(sc) if isinstance(sc, list) else sc)]
    items, skills = _db_ids('Items.json', db_dir), _db_ids('Skills.json', db_dir)
    seen = {'n': set(), 'key': set(), 'item': set(), 'skill': set()}
    for i, r in enumerate(sc):
        w = 'scrolls[%d]' % i
        check(w + '.n', r.get('n') == i + 1, '要按 1～7 顺序：%r' % r.get('n'))
        for f in ('key', 'name', 'lore', 'sweet', 'bitter'):
            check('%s.%s' % (w, f), _text(r.get(f)), '要有文字')
        for f in ('item', 'skill'):
            check('%s.%s' % (w, f), _is_int(r.get(f)) and r[f] > 0, '要是正整数号：%r' % r.get(f))
        for f in ('key', 'item', 'skill'):
            check('%s.%s 不重复' % (w, f), r.get(f) not in seen[f], '重复：%r' % r.get(f))
            seen[f].add(r.get(f))
        check(w + '.segment', _is_int(r.get('segment')) and (not seg_ok or 1 <= r['segment'] <= len(seg)), '要是 1～%d 的段号：%r' % (len(seg) if seg_ok else 0, r.get('segment')))
        for f in TRUMPET_PCT_KEYS:
            if f in r:
                check('%s.%s' % (w, f), _is_int(r[f]) and -100 <= r[f] <= 100, '百分数要是 -100～100 的整数：%r' % r[f])
        for f in TRUMPET_RATE_KEYS:
            if f in r:
                check('%s.%s' % (w, f), _is_int(r[f]) and 0 < r[f] <= 100, '要是 1～100 的整数：%r' % r[f])
        for f in ('saves', 'revives', 'from_turn'):
            if f in r:
                check('%s.%s' % (w, f), _is_int(r[f]) and r[f] > 0, '要是正整数：%r' % r[f])
        if _is_int(r.get('item')):
            _need_ref(bad, w + '.item', items, r['item'])
        if _is_int(r.get('skill')):
            _need_ref(bad, w + '.skill', skills, r['skill'])
    rt = t.get('retired', {}).get('items')
    check('retired.items', _pos_ints(rt) and len(set(rt)) == len(rt), '要是不重复的物品号：%r' % (rt,))
    if _pos_ints(rt):
        check('retired.items 不和七卷重号', not (set(rt) & seen['item']), '退役的号卷不能还在 scrolls 里：%r' % sorted(set(rt) & seen['item']))
        for x in rt:
            _need_ref(bad, 'retired.items', items, x)
    return bad


def check_trumpet(_args) -> bool:
    return _run_table('trumpet.json', trumpet_rules)


WEAK_SUB_SKILL_KEYS = {'settle': ('skill',), 'mark': ('skill',), 'pass': ('cast',), 'invite': ('throw', 'cast', 'cnt_skill'), 'ward': ('cast', 'guard_skill')}
WEAK_SUB_PCT_KEYS = {'mark': ('cut_pct',), 'pass': ('pct',), 'invite': ('pct', 'cnt_pct', 'owe_pct'), 'ward': ('pct',)}
WEAK_PROJ_KEYS = {'stat_swap', 'mult', 'mult_pct', 'scope', 'header', 'text', 'line'}
WEAK_PROJ_KEYS |= {'pct', 'drop_if', 'drop_need'}  # T855：整数百分比倍率、拿走的条件加成（按条件名／按条件要的技能号）
WEAK_PROJ_KEYS |= {'sub'}  # T856：说明整句换掉
WEAK_PROJ_KEYS |= {'coef', 'tp_gain'}  # T883：整条系数换成这个整数、命中回的 TP
WEAK_STOCK_IDS = ('gain', 'release', 'mask', 'single', 'forms')  # T855 攒放表 stock：技能号列表
WEAK_STOCK_INTS = ('per', 'cap', 'cast', 'cast_from', 'cost', 'pct', 'full_pct', 'main_mpct', 'side_mpct', 'mpct', 'all_mpct', 'one_mpct', 'more_every', 'base', 'key_state', 'mute_state', 'over_tp')


def _weak_stock_rules(w, e, skills, bad, check):
    for f in ('need', 'ban'):
        if f in e:
            check('%s.%s' % (w, f), _pos_ints(e[f]), '要是技能号列表：%r' % e[f])
            for x in e[f] if _pos_ints(e[f]) else []:
                _need_ref(bad, '%s.%s' % (w, f), skills, x)
    if 'stock' not in e:
        return
    s = e['stock']
    if not isinstance(s, dict):
        check(w + '.stock', False, '要是字典')
        return
    check(w + '.stock.label', _text(s.get('label')), '要有角标名')
    check(w + '.stock.cap', _is_int(s.get('cap')) and s['cap'] > 0, '要有正整数上限：%r' % s.get('cap'))
    for f in WEAK_STOCK_IDS:
        if f in s:
            check('%s.stock.%s' % (w, f), _pos_ints(s[f]), '要是技能号列表：%r' % s[f])
            for x in s[f] if _pos_ints(s[f]) else []:
                _need_ref(bad, '%s.stock.%s' % (w, f), skills, x)
    for f in WEAK_STOCK_INTS:
        if f in s:
            check('%s.stock.%s' % (w, f), _is_int(s[f]) and s[f] > 0, '要是正整数：%r' % s[f])
    known = set(WEAK_STOCK_IDS) | set(WEAK_STOCK_INTS) | {'label', 'cap_with', 'once_turn', 'gain_first', 'more_with'}
    check(w + '.stock 字段', set(s) <= known, '不认识：%s' % sorted(set(s) - known))


# 定名表（D110，私密仓 天启篇_弱者专属词条定名_v1.md）：角色号 → 定名。加条目时从定名表抄一行进来，表里名字要一字不差（T853／F2）
WEAK_NAMES = {3: '一坤年之威', 17: '精准击中', 21: '御风术', 23: '蓄雷', 31: '催花', 42: '半人马竞技场', 86: '太极宗师', 103: '黄色闪光'}
WEAK_NAMES |= {34: '真·悔过书', 57: '吐纳太刀术', 61: '芝士雪豹', 62: '土钉', 73: '蓄星·塞西莉', 75: '蓄星·智甚'}  # T855
WEAK_NAMES |= {14: '偃月拖刀', 18: '踏雪', 28: '战象分三砸', 49: '致残太刀', 53: '吞咒天罚'}  # T856
WEAK_NAMES |= {36: '一根猴毛·火', 37: '天蓬神力', 78: '万丝缠身', 80: '长平先赊刀'}  # T857
WEAK_NAMES |= {10: '先制猫步', 12: '变色龙', 20: '超·武神强踢', 32: '强袭之力', 52: '小元气弹', 58: '外门剑法精通', 97: '赤狐真体', 156: '阴晴圆缺'}  # T883
WEAK_NAMES |= {6: '辕门斩', 19: '魔术戏法', 30: '倾城一掷', 55: '破伤风射线', 66: '连环电', 90: '三法·莫名剑术', 91: '双龙'}  # T882
WEAK_NAMES |= {5: '痣之威', 25: '萨满图腾', 33: '五芒星封印', 65: '制衡分气', 69: '木兰兵法', 74: '醉步', 105: '魂环·联动'}  # T885
WEAK_NAMES |= {48: '燃血', 68: '猎杀名单', 76: '感染骨毒'}  # T906
WEAK_NAMES |= {9: '无异凡人', 27: '逆鳞', 35: '神盾易主', 39: '流沙河神', 54: '免疫纯体', 89: '返场'}  # T911
WEAK_NAMES |= {15: '一夫当关', 26: '匿影术', 60: '接化发', 64: '领袖精神', 72: '替身仪式', 83: '至尊骨'}  # T905
# 停用的弱者不在 skill_rework 的「不开放」里（XImportedBalance.DISABLED_ACTORS），单列（T853／F1）
WEAK_DISABLED = {141, 161}


def WEAK_B5A_REFS(skills, states):
    """b5a 里哪些字段是技能号、哪些是状态号（T885）"""
    return [(f, skills) for f in ('skills', 'ice', 'field', 'field_up', 'stone', 'wind', 'wild', 'dragon_need', 'soul', 'soul_one', 'stasis', 'fire', 'skill', 'finisher', 'givers', 'dragon', 'steps')] \
        + [(f, states) for f in ('chills', 'as_state', 'field_states', 'drop', 'states', 'states_one')]



def weak_extra_cost_rules(w: str, c, skills, bad: list, check) -> None:
    """批 0B-1 额外费用（T858）：XTianqiWeakAffix.extra_cost_of 读"""
    if not isinstance(c, dict):
        bad.append(w + '.extra_cost 要是对象')
        return
    check(w + '.extra_cost.skills', _pos_ints(c.get('skills')), '要是技能号列表：%r' % (c.get('skills'),))
    for sid in c['skills'] if _pos_ints(c.get('skills')) else []:
        _need_ref(bad, w + '.extra_cost.skills', skills, sid)
    kind = c.get('kind')
    check(w + '.extra_cost.kind', kind in ('hp', 'soul'), '只能是 hp／soul：%r' % (kind,))
    f = 'amount' if kind == 'soul' else 'pct'
    check(w + '.extra_cost.' + f, _is_int(c.get(f)) and c[f] > 0 and (f == 'amount' or c[f] < 100), '要是正整数（百分比小于 100）：%r' % (c.get(f),))
    check(w + '.extra_cost.replace_mp', isinstance(c.get('replace_mp', False), bool), '要是布尔')
    check(w + '.extra_cost.fallback', c.get('fallback') in ('normal', 'block'), '只能是 normal／block：%r' % (c.get('fallback'),))


def weak_affix_rules(t: dict, six: dict = None, db_dir: Path = None, tiers: dict = None) -> list:
    bad, check = _checker()
    check('version', _text(t.get('version')), '要有版本文字')
    r = t.get('rules', {})
    check('rules.drop_rate', _in(r.get('drop_rate'), 0, 1), '要在 0～1：%r' % r.get('drop_rate'))
    if 'drop_min_tier' in r:
        check('rules.drop_min_tier', _is_int(r.get('drop_min_tier')) and 1 <= r['drop_min_tier'] <= 4, '要在 1～4：%r' % r.get('drop_min_tier'))
    if 'drop_min_quality' in r:
        q_keys = ('putong', 'youxiu', 'jingliang', 'shishi', 'chuanshuo', 'buxiu', 'shenhua')
        check('rules.drop_min_quality', r.get('drop_min_quality') in q_keys, '要是合法品质键：%r' % r.get('drop_min_quality'))
    if 'first_pity_floor' in r:
        check('rules.first_pity_floor', _is_int(r.get('first_pity_floor')) and 1 <= r['first_pity_floor'] <= 30, '要在 1～30：%r' % r.get('first_pity_floor'))
    sl = r.get('slots')
    check('rules.slots', isinstance(sl, list) and sl and all(_is_int(x) and x >= 0 for x in sl) and len(set(sl)) == len(sl), '要是不重复的栏位号：%r' % (sl,))
    for f in ('boss_control', 'boss_debuff'):
        check('rules.' + f, _text(r.get(f)), '要有取值')
    gs = t.get('guidable_skills')
    check('guidable_skills', _pos_ints(gs) and len(set(gs)) == len(gs), '要是不重复的技能号')
    skills, states = _db_ids('Skills.json', db_dir), _db_ids('States.json', db_dir)
    if _pos_ints(gs):
        for sid in gs:
            _need_ref(bad, 'guidable_skills', skills, sid)
    en = t.get('entries')
    if not isinstance(en, dict) or not en:
        return bad + ['entries 要是非空 {词条键: 词条}']
    actors = (six or {}).get('actors')
    nos, actor_seen = set(), set()
    for k, e in en.items():
        w = 'entries.%s' % k
        check(w + '.no', _is_int(e.get('no')) and e['no'] > 0 and k == 'w%d' % e['no'], '键要是 w<no>：%r／%r' % (k, e.get('no')))
        check(w + '.no 不重复', e.get('no') not in nos, '重复：%r' % e.get('no'))
        nos.add(e.get('no'))
        check(w + '.actor', _is_int(e.get('actor')) and e['actor'] > 0, '要是角色号：%r' % e.get('actor'))
        check(w + '.actor 不重复', e.get('actor') not in actor_seen, '同一角色只配一条：%r' % e.get('actor'))
        actor_seen.add(e.get('actor'))
        if isinstance(actors, dict) and _is_int(e.get('actor')):
            check(w + '.actor 在六维表', str(e['actor']) in actors, '角色 %r 不在 six_dim.json 的 actors 里' % e['actor'])
        if isinstance(tiers, dict) and _is_int(e.get('actor')):
            other = [x for x in ('超强者', '强者', '不开放') if e['actor'] in tiers.get(x, [])]
            check(w + '.actor 是启封弱者', not other and e['actor'] not in WEAK_DISABLED, '角色 %r 是%s，掉不出专属' % (e['actor'], '、'.join(other) or '停用角色'))
        check(w + '.enabled', isinstance(e.get('enabled'), bool), '要是布尔')
        check(w + '.name', _text(e.get('name')), '要有显示名')
        check(w + '.name 同定名表', e.get('name') == WEAK_NAMES.get(e.get('actor')), '%r≠定名 %r' % (e.get('name'), WEAK_NAMES.get(e.get('actor'))))
        if 'extra_cost' in e:
            weak_extra_cost_rules(w, e['extra_cost'], skills, bad, check)
        _weak_stock_rules(w, e, skills, bad, check)
        pj = e.get('proj', {})
        check(w + '.proj', isinstance(pj, dict) and all(str(a).isdigit() and isinstance(v, dict) and v and set(v) <= WEAK_PROJ_KEYS for a, v in pj.items()),
              '键要是技能号、值只用 %s' % sorted(WEAK_PROJ_KEYS))
        for sid in pj if isinstance(pj, dict) else []:
            if str(sid).isdigit():
                _need_ref(bad, '%s.proj' % w, skills, int(sid))
            v = pj[sid] if isinstance(pj[sid], dict) else {}
            if 'mult_pct' in v:
                check('%s.proj.%s.mult_pct' % (w, sid), _is_int(v['mult_pct']) and v['mult_pct'] > 0, '要是正整数百分比：%r' % v['mult_pct'])
            if 'pct' in v:
                check('%s.proj.%s.pct' % (w, sid), _is_int(v['pct']) and v['pct'] > 0, '要是正整数百分比：%r' % v['pct'])
            if 'drop_need' in v:
                check('%s.proj.%s.drop_need' % (w, sid), _pos_ints(v['drop_need']), '要是技能号列表：%r' % v['drop_need'])
            if 'drop_if' in v:
                check('%s.proj.%s.drop_if' % (w, sid), isinstance(v['drop_if'], list) and v['drop_if'] and all(_text(x) for x in v['drop_if']), '要是条件名列表：%r' % v['drop_if'])
            if 'mult' in v:
                check('%s.proj.%s.mult' % (w, sid), _is_int(v['mult']) and v['mult'] > 0, '要是正整数倍率：%r' % v['mult'])
            for f in ('coef', 'tp_gain'):  # T883
                if f in v:
                    check('%s.proj.%s.%s' % (w, sid, f), _is_int(v[f]) and v[f] > 0, '要是正整数：%r' % v[f])
            if 'scope' in v:
                check('%s.proj.%s.scope' % (w, sid), _is_int(v['scope']) and v['scope'] > 0, '要是范围号：%r' % v['scope'])
        for sub, fields in WEAK_SUB_SKILL_KEYS.items():
            if sub in e:
                sd = e[sub]
                for f in fields:
                    ok = isinstance(sd, dict) and _is_int(sd.get(f)) and sd[f] > 0
                    check('%s.%s.%s' % (w, sub, f), ok, '要是技能号：%r' % (sd.get(f) if isinstance(sd, dict) else sd))
                    if ok:
                        _need_ref(bad, '%s.%s.%s' % (w, sub, f), skills, sd[f])
                for f in WEAK_SUB_PCT_KEYS.get(sub, ()):
                    check('%s.%s.%s' % (w, sub, f), isinstance(sd, dict) and _is_int(sd.get(f)) and 0 < sd[f] <= 100, '要是 1～100 的整数')
        if 'settle' in e and isinstance(e['settle'], dict):
            check(w + '.settle.state', _is_int(e['settle'].get('state')) and e['settle']['state'] > 0, '要是状态号')
            if _is_int(e['settle'].get('state')):
                _need_ref(bad, w + '.settle.state', states, e['settle']['state'])
        if 'mark' in e and isinstance(e['mark'], dict):
            m = e['mark']
            check(w + '.mark.state', _is_int(m.get('state')) and m['state'] > 0, '要是状态号')
            if _is_int(m.get('state')):
                _need_ref(bad, w + '.mark.state', states, m['state'])
            check(w + '.mark.turns', _is_int(m.get('turns')) and m['turns'] > 0, '要是正整数')
            check(w + '.mark.shift', _is_int(m.get('shift')), '要是整数')
        if 'b5a' in e:  # 卡 5A（T885）：XTianqiWeakB5A._p 读，正整数或正整数列表；技能号、状态号要在库里或新号表里
            fd = e['b5a']
            ok = isinstance(fd, dict) and fd and all((_is_int(x) and x > 0) or (isinstance(x, list) and x and all(_is_int(y) and y > 0 for y in x)) for x in fd.values())
            check(w + '.b5a', ok, '要是 {名字: 正整数或正整数列表}：%r' % (fd,))
            for f, ids in WEAK_B5A_REFS(skills, states) if ok else ():
                for x in (fd[f] if isinstance(fd.get(f), list) else [fd[f]] if f in fd else []):
                    _need_ref(bad, '%s.b5a.%s' % (w, f), ids, x)
        if 'b5b' in e:  # 卡 5B（T906／T910）：XTianqiWeakB5B._p 读，正整数或技能号列表；技能号、状态号要在库里或新号表里
            fd = e['b5b']
            ok = isinstance(fd, dict) and fd and all((_is_int(x) and x > 0) or _pos_ints(x) for x in fd.values())
            check(w + '.b5b', ok, '要是 {名字: 正整数或技能号列表}：%r' % (fd,))
            for f, ids in (('skill', skills), ('fillers', skills), ('burst', skills), ('need', skills), ('rain', skills), ('arrows', skills), ('bursts', skills), ('state', states)) if ok else ():
                for x in (fd[f] if isinstance(fd.get(f), list) else [fd[f]] if f in fd else []):
                    _need_ref(bad, '%s.b5b.%s' % (w, f), ids, x)
            for f in ('stack_pct', 'cut_pct'):
                if ok and f in fd:
                    check('%s.b5b.%s' % (w, f), fd[f] <= 100, '百分比不超过 100：%r' % fd[f])
        if 'b3b' in e:  # 卡 3B（T911）：XTianqiWeakB3B._p 读，正整数或编号列表；技能号、状态号要在库里或新号表里
            fd = e['b3b']
            ok = isinstance(fd, dict) and fd and all((_is_int(x) and x > 0) or _pos_ints(x) for x in fd.values())
            check(w + '.b3b', ok, '要是 {名字: 正整数或编号列表}：%r' % (fd,))
            for f, ids in (('skill', skills), ('skills', skills), ('forms', skills), ('guard', skills), ('need', skills), ('states', states), ('crush', states)) if ok else ():
                for x in (fd[f] if isinstance(fd.get(f), list) else [fd[f]] if f in fd else []):
                    _need_ref(bad, '%s.b3b.%s' % (w, f), ids, x)
            for f in ('pct', 'heal', 'guard_heal', 'tp'):
                if ok and f in fd:
                    check('%s.b3b.%s' % (w, f), _is_int(fd[f]) and fd[f] <= 100, '不超过 100：%r' % fd[f])
            if ok and ('skills' in fd or 'forms' in fd):
                check(w + '.b3b.forms', isinstance(fd.get('skills'), list) and isinstance(fd.get('forms'), list) and len(fd['skills']) == len(fd['forms']), 'skills 和 forms 要一一对应')
        if 'b3a' in e:  # 卡 3A（T905）：XTianqiWeakB3A._n 读，全是正整数；技能号、状态号要在库里或新号表里
            ad = e['b3a']
            ok = isinstance(ad, dict) and ad and all(_is_int(x) and x > 0 for x in ad.values())
            check(w + '.b3a', ok, '要是 {名字: 正整数}：%r' % (ad,))
            for f, ids in [(f, skills) for f in ('roar', 'stab', 'cast', 'rage', 'rite', 'undying', 'ripple', 'sword')] + [(f, states) for f in ('stun', 'turned', 'dread', 'shield')] if ok else ():
                if f in ad:
                    _need_ref(bad, '%s.b3a.%s' % (w, f), ids, ad[f])
        if 'b1c' in e:  # 卡 1C（T857）：XTianqiWeakB1C._p 读，全是正整数
            bd = e['b1c']
            check(w + '.b1c', isinstance(bd, dict) and bd and all(_is_int(x) and x > 0 for x in bd.values()), '要是 {名字: 正整数}：%r' % (bd,))
        if 'c2b' in e:  # 卡 2B（T883）：XTianqiWeakC2B._p 读，全是正整数；技能号、状态号要在库里或新号表里
            cd = e['c2b']
            check(w + '.c2b', isinstance(cd, dict) and cd and all(_is_int(x) and x > 0 for x in cd.values()), '要是 {名字: 正整数}：%r' % (cd,))
            for f, ids in (('cast', skills), ('wave', skills), ('state', states)):
                if isinstance(cd, dict) and _is_int(cd.get(f)):
                    _need_ref(bad, '%s.c2b.%s' % (w, f), ids, cd[f])
        if 'b2a' in e:  # 卡 2A（T882）：XTianqiWeakB2A.p 读，正整数或正整数列表；技能号要存在
            bd = e['b2a']
            check(w + '.b2a', isinstance(bd, dict) and bd and all(_pos_ints(x) or (_is_int(x) and x > 0) for x in bd.values()), '要是 {名字: 正整数或正整数列表}：%r' % (bd,))
            for f in ('skills', 'fire', 'others', 'rays', 'guns', 'dragons', 'flower', 'storm', 'ray', 'ball', 'sword', 'weave', 'water', 'drop_need'):
                v = bd.get(f, []) if isinstance(bd, dict) else []
                for sid in v if isinstance(v, list) else [v]:
                    _need_ref(bad, '%s.b2a.%s' % (w, f), skills, sid)
        if 'thunder' in e:
            th = e['thunder'] if isinstance(e['thunder'], dict) else {}
            cs = th.get('casts')
            check(w + '.thunder.casts', _pos_ints(cs), '要是技能号列表：%r' % (cs,))
            if _pos_ints(cs):
                for sid in cs:
                    _need_ref(bad, w + '.thunder.casts', skills, sid)
            for f in ('full_low', 'full_high'):
                check('%s.thunder.%s' % (w, f), _is_int(th.get(f)) and th[f] > 0, '要是正整数：%r' % th.get(f))
            if _is_int(th.get('full_low')) and _is_int(th.get('full_high')):
                check(w + '.thunder 满格', th['full_high'] <= th['full_low'], '高档满格不能比低档更多：%r／%r' % (th['full_high'], th['full_low']))
            check(w + '.thunder.high_from', _is_int(th.get('high_from')) and 0 < th['high_from'] <= 100, '要是 1～100 的整数：%r' % th.get('high_from'))
        if 'pass' in e and isinstance(e['pass'], dict):
            check(w + '.pass.stock', _is_int(e['pass'].get('stock')) and e['pass']['stock'] > 0, '要是正整数')
    return bad


def check_weak_affix_table(_args) -> bool:
    return _run_table('weak_affix_table.json', lambda t: weak_affix_rules(t, _load_opt('six_dim.json'), None, (_load_opt('skill_rework.json') or {}).get('tiers')))


def secret_books_rules(t: dict, db_dir: Path = None) -> list:
    bad, check = _checker()
    check('version', _is_int(t.get('version')) and t['version'] >= 1, '要是正整数')
    rules = t.get('rules')
    if not isinstance(rules, dict):
        return bad + ['rules 要是对象']
    check('rules.seal_field_units', _in(rules.get('seal_field_units'), 0, 100) and rules.get('seal_field_units') > 0,
          '要是 (0, 100] 的场钱倍数：%r' % (rules.get('seal_field_units'),))
    check('rules.seal_fallback_gold', _is_int(rules.get('seal_fallback_gold')) and rules['seal_fallback_gold'] > 0,
          '要是正整数：%r' % (rules.get('seal_fallback_gold'),))
    rng = rules.get('per_book_damage_pct_range')
    check('rules.per_book_damage_pct_range',
          isinstance(rng, list) and len(rng) == 2 and all(_is_int(x) and x > 0 for x in rng) and rng[0] <= rng[1],
          '要是 [下限, 上限] 两个正整数（D274 5~15）：%r' % (rng,))
    stypes = rules.get('slot_stypes')
    check('rules.slot_stypes',
          isinstance(stypes, list) and all(_is_int(x) and x > 0 for x in stypes) and 4 in stypes and 6 in stypes,
          '要是含 4、6 的正整数数组：%r' % (stypes,))
    check('rules.unseal_cost_units', _in(rules.get('unseal_cost_units', 0), 0, 100),
          '要在 0～100：%r' % (rules.get('unseal_cost_units'),))

    inc = t.get('include_skills')
    inc_all = set()
    if not isinstance(inc, dict):
        bad.append('include_skills 要是对象')
    else:
        for k in ('abyss_six_passives', 'sect_passives', 'conversion_skills'):
            arr = inc.get(k)
            ok_arr = isinstance(arr, list) and len(arr) > 0 and all(_is_int(x) and x > 0 for x in arr) and len(arr) == len(set(arr))
            check('include_skills.' + k, ok_arr, '要是非空去重正整数数组：%r' % (arr,))
            if ok_arr:
                inc_all.update(arr)
        for req in (6185, 6204, 6192, 6203, 6206, 6211, 5068, 5075, 11201, 11205):
            check('include_skills 含 %d' % req, req in inc_all, '缺少预留占格技能 %d' % req)

    ex = t.get('seal_exempt')
    ex_all = set()
    if not isinstance(ex, dict):
        bad.append('seal_exempt 要是对象')
    else:
        for k in ('bloodlines', 'not_book'):
            arr = ex.get(k)
            ok_arr = isinstance(arr, list) and len(arr) > 0 and all(_is_int(x) and x > 0 for x in arr) and len(arr) == len(set(arr))
            check('seal_exempt.' + k, ok_arr, '要是非空去重正整数数组：%r' % (arr,))
            if ok_arr:
                ex_all.update(arr)
        cr = ex.get('costume_range')
        ok_cr = isinstance(cr, list) and len(cr) == 2 and all(_is_int(x) and x > 0 for x in cr) and cr[0] <= cr[1]
        check('seal_exempt.costume_range', ok_cr, '要是 [起, 止] 两个正整数：%r' % (cr,))
        if ok_cr:
            ex_all.update(range(cr[0], cr[1] + 1))
        check('seal_exempt 与 include_skills 无交集', not (inc_all & ex_all), '冲突技能：%r' % sorted(inc_all & ex_all))

    ci = t.get('conversion_items')
    if not isinstance(ci, dict) or not ci:
        bad.append('conversion_items 要是非空对象')
    else:
        conv_skills = set(inc.get('conversion_skills', [])) if isinstance(inc, dict) else set()
        for k, v in ci.items():
            if str(k).startswith('_'):
                continue
            check('conversion_items.%s' % k, str(k).isdigit() and _is_int(v) and v in conv_skills,
                  '键要为物品号、值要在 conversion_skills 中：%r -> %r' % (k, v))

    ign = t.get('ignore_items', [])
    check('ignore_items', isinstance(ign, list) and all(_is_int(x) and x > 0 for x in ign), '要是正整数数组：%r' % (ign,))

    # ---- T013-1c：功法门表、重标表、状态 1656、EV054 货架 ----
    schools = t.get('schools')
    sk_tbl = t.get('skills')
    check('schools', isinstance(schools, dict) and len(schools) >= 20, '功法门表 schools 要是非空对象')
    check('skills', isinstance(sk_tbl, dict) and len(sk_tbl) >= 60, '功法重标表 skills 要是非空对象（50 原版＋新增）')
    max_dmg = int(rng[1]) if isinstance(rng, list) and len(rng) == 2 and _is_int(rng[1]) else 15
    seen_items = {}
    school_skills = set()
    if isinstance(schools, dict):
        for sc_key, sc_val in schools.items():
            tiers_map = sc_val.get('tiers') if isinstance(sc_val, dict) else None
            check('schools.%s.tiers' % sc_key, isinstance(tiers_map, dict) and len(tiers_map) > 0, '要有非空 tiers 映射')
            if isinstance(tiers_map, dict):
                for tk, arr in tiers_map.items():
                    check('schools.%s.tiers.%s' % (sc_key, tk),
                          str(tk).isdigit() and int(tk) in (1, 2, 3) and isinstance(arr, list) and len(arr) > 0 and all(_is_int(x) and x > 0 for x in arr),
                          'tier 要在 1..3 且技能号非空正整数：%r' % (arr,))
                    if isinstance(arr, list):
                        for sid in arr:
                            check('schools 技能号不重复:%s' % sid, sid not in school_skills, '技能 %s 出现在多个门' % sid)
                            school_skills.add(sid)
        for req_sc in ('phys', 'fire', 'ice', 'earth', 'thunder', 'nature', 'arcane', 'holy', 'dark', 'water', 'wind',
                       'liemo', 'jiuyang', 'jiuyin', 'yijin_miao', 'xuantian', 'yijin_xisui', 'xunbao', 'xingzi', 'shenzhao', 'gudu', 'zixia'):
            check('schools 含 %s' % req_sc, req_sc in schools, '缺少功法门 %s' % req_sc)
        for wf in ('water', 'wind'):
            wt = schools.get(wf, {}).get('tiers', {}) if isinstance(schools.get(wf), dict) else {}
            check('schools.%s 三重齐全' % wf, set(wt.keys()) == {'1', '2', '3'}, '水/风门要有 1/2/3 三重：%r' % (wt,))

    forbidden_tag_re = re.compile(r'(?i)(DepassiveHarmRe|passiveAPLUS|AgainUse|passiveEXTTP|passivePRETP|passiveWPNM|StartPushState|RecPushState0980|ConsumeReduce\w*:\s*100)')
    if isinstance(sk_tbl, dict):
        for k, row in sk_tbl.items():
            if not (str(k).isdigit() and isinstance(row, dict)):
                bad.append('skills.%s 键要为数字、值要为对象' % k)
                continue
            sid = int(k)
            iid = row.get('item')
            check('skills.%d.id' % sid, int(row.get('skill', 0)) == sid and _is_int(iid) and iid > 0, 'skill/item 编号不合法')
            check('skills.%d.item 唯一' % sid, iid not in seen_items, '物品 %s 被多个功法复用' % iid)
            seen_items[iid] = sid
            sc_key = row.get('school')
            tier_v = row.get('tier')
            check('skills.%d.school' % sid, isinstance(sc_key, str) and isinstance(schools, dict) and sc_key in schools and _is_int(tier_v) and tier_v in (1, 2, 3),
                  '归属门/重不合法：%r/%r' % (sc_key, tier_v))
            dmg_pct = row.get('damage_pct', 0)
            check('skills.%d.damage_pct' % sid, _is_int(dmg_pct) and 0 <= dmg_pct <= max_dmg and (dmg_pct == 0 or (dmg_pct % 10 != 4)),
                  '伤害百分比要是 0..%d 的整数且避 4：%r' % (max_dmg, dmg_pct))
            bp = row.get('buy_price', 0)
            check('skills.%d.buy_price' % sid, _is_int(bp) and bp >= 0 and (bp == 0 or (bp % 10 != 4)), '碎片价要是避 4 非负整数：%r' % (bp,))
            tags = row.get('tags', [])
            check('skills.%d.tags' % sid, isinstance(tags, list) and all(isinstance(x, str) for x in tags), 'tags 要是字符串数组')
            if isinstance(tags, list):
                for tg in tags:
                    check('skills.%d.tag 禁项:%s' % (sid, tg), forbidden_tag_re.search(tg) is None, '含已禁用原版标签：%s' % tg)
            if row.get('banned'):
                check('skills.%d.banned 空效果' % sid, tags == [] and dmg_pct == 0, '停用功法 tags 必须为空且 damage_pct=0')
                check('skills.%d.banned 无封字' % sid,
                      '封' not in str(row.get('description', '')) and '封' not in str(row.get('effect_text', '')),
                      '停用功法文案不能用「封」字以免与秘籍格封印冲突')
            check('skills.%d.desc 无功法首行' % sid, not str(row.get('description', '')).startswith('功法\n'),
                  'description 不应以「功法\\n」开头以免与右栏重复')
            if 'legacy_only' in row:
                check('skills.%d.legacy_only' % sid, isinstance(row['legacy_only'], bool), 'legacy_only 要是布尔')
            if 'obtain_text' in row:
                check('skills.%d.obtain_text' % sid, isinstance(row['obtain_text'], str) and row['obtain_text'].startswith('获得：'),
                      'obtain_text 要是以「获得：」开头的非空字符串：%r' % (row['obtain_text'],))
            if sc_key == 'xunbao':
                dp = row.get('drop_pct', 0)
                gp = row.get('gold_pct', 0)
                check('skills.%d.xunbao' % sid, _is_int(dp) and _is_int(gp) and 1 <= dp <= 10 and 1 <= gp <= 10,
                      '寻宝决掉率/金钱须在 1..10：%r/%r' % (dp, gp))
            if sid >= 10000 or (isinstance(iid, int) and iid >= 3000):
                check('skills.%d.template' % sid, _is_int(row.get('template_item')) and _is_int(row.get('template_skill')),
                      '表外新功法必须提供 template_item 与 template_skill')
        for bsid in (7135, 7144):
            check('停用功法 %d' % bsid, bool(sk_tbl.get(str(bsid), {}).get('banned', False)), 'D274④ 炎黄后裔/九阳淬体图必须标记 banned=true')
        for zsid in (7178, 7179):
            check('紫霞专属 %d' % zsid, sk_tbl.get(str(zsid), {}).get('only_actor') == 70, 'D274④ 紫霞神功录必须限 only_actor=70')
        check('行字诀 7140/7141 首回合提前',
              sk_tbl.get('7140', {}).get('first_turn_mode') == 1 and sk_tbl.get('7141', {}).get('first_turn_mode') == 2,
              '九秘行字诀须设 first_turn_mode 1/2')
        check('玄天功 7139 标 legacy_only', bool(sk_tbl.get('7139', {}).get('legacy_only', False)), '7139 须标 legacy_only=true')
        check('行字诀全篇与传承升华带出处',
              '22 层' in str(sk_tbl.get('7141', {}).get('obtain_text', '')) and '28 层' in str(sk_tbl.get('7187', {}).get('obtain_text', '')),
              '7141/7187 须带 obtain_text 出处')

    st_tbl = t.get('states')
    st1656 = st_tbl.get('1656') if isinstance(st_tbl, dict) else None
    check('states.1656', isinstance(st1656, dict) and st1656.get('stat_rate_pct') == 5 and st1656.get('final_dmg_pct') == 8 and st1656.get('turns') == 2,
          '状态 1656 神照经妙法重标须为全属性 +5%、终伤 +8%、2 回合')

    ev54 = t.get('ev54_shop')
    tabs = ev54.get('tabs') if isinstance(ev54, dict) else None
    check('ev54_shop.tabs', isinstance(tabs, dict) and {'gongfa_t1', 'gongfa_t2', 'gongfa_t3', 'fabao', 'divine'}.issubset(set(tabs.keys())),
          'ev54_shop.tabs 必须含 5 个页签')
    if isinstance(tabs, dict):
        all_ev54 = []
        for tk, tv in tabs.items():
            goods = tv.get('goods', []) if isinstance(tv, dict) else []
            all_ev54.extend(goods)
            for ex_blk in (tv.get('extra_by_floor', []) if isinstance(tv, dict) else []):
                all_ev54.extend(ex_blk.get('goods', []))
        pill_ids = set(range(1685, 1718))
        legacy_items = {int(row['item']) for row in (sk_tbl.values() if isinstance(sk_tbl, dict) else []) if isinstance(row, dict) and row.get('legacy_only')}
        bad_goods = {(2, 4553), (2, 4540), (0, 1981), (0, 2237), (0, 2240), (0, 2328), (0, 2329)}
        for g in all_ev54:
            pair = (int(g[0]), int(g[1]))
            check('ev54 无禁售品 %r' % (pair,), pair not in bad_goods and not (pair[0] == 0 and (pair[1] in pill_ids or pair[1] in legacy_items)),
                  'EV054 含丹药/洪荒三件/紫霞/停用书/老档专属：%r' % (pair,))
        fabao_pairs = {(int(g[0]), int(g[1])) for g in tabs.get('fabao', {}).get('goods', [])}
        for fid in list(range(4544, 4553)) + [8101, 8102]:
            check('ev54.fabao F13 含 %d' % fid, (2, fid) in fabao_pairs, '缺少系别法宝 %d' % fid)
        check('ev54.fabao F13 不含勇者神剑 4543', (2, 4543) not in fabao_pairs, '4543 须拆至 F28 上架')
        fabao_ex_by_floor = {
            int(b.get('min_floor', 0)): {(int(g[0]), int(g[1])) for g in b.get('goods', [])}
            for b in tabs.get('fabao', {}).get('extra_by_floor', []) if isinstance(b, dict)
        }
        fabao_ex = set().union(*fabao_ex_by_floor.values()) if fabao_ex_by_floor else set()
        for wid in (2019, 2020, 2021, 78, 92, 2022, 2023):
            check('ev54.fabao 21层专武 %d' % wid, (1, wid) in fabao_ex, '缺少角色专武 %d' % wid)
        check('ev54.fabao 28层勇者神剑 4543', (2, 4543) in fabao_ex_by_floor.get(28, set()), '勇者神剑 4543 须在 F28 上架')
        div_pairs = [(int(g[0]), int(g[1])) for g in tabs.get('divine', {}).get('goods', [])]
        check('ev54.divine 仙道模式去重', div_pairs == [(2, 5198)], '神武页只留 1 版仙道模式 5198：%r' % (div_pairs,))

    # 若本地有转换后的数据库，抽查原版号段（<10000）技能与物品存在，且 50 本原版 stype=6 功法 100% 覆盖
    db = db_dir or (PROJECT / 'modes' / 'xiyou' / 'generated' / 'db')
    sk_path = db / 'Skills.json'
    it_path = db / 'Items.json'
    if sk_path.exists():
        skills = json.loads(sk_path.read_text(encoding='utf-8'))
        for sid in sorted(inc_all | ex_all):
            if sid < 10000:
                check('Skills[%d]' % sid, sid < len(skills) and isinstance(skills[sid], dict), '技能不存在')
        if it_path.exists() and isinstance(sk_tbl, dict):
            items = json.loads(it_path.read_text(encoding='utf-8'))
            orig_gongfa = {}
            for it in items:
                if not isinstance(it, dict):
                    continue
                for ef in it.get('effects', []):
                    if int(ef.get('code', 0)) == 43:
                        sid = int(ef.get('dataId', 0))
                        if sid < len(skills) and isinstance(skills[sid], dict) and int(skills[sid].get('stypeId', 0)) == 6:
                            orig_gongfa[sid] = int(it['id'])
            missing_gf = sorted(set(orig_gongfa.keys()) - {int(k) for k in sk_tbl if str(k).isdigit()})
            check('50本原版功法全覆盖', len(orig_gongfa) == 50 and not missing_gf,
                  '全库 stype=6 功法 %d 本，漏标：%r' % (len(orig_gongfa), missing_gf))
            for sid, iid in orig_gongfa.items():
                row = sk_tbl.get(str(sid), {})
                check('原版功法 %d->%d 映射一致' % (iid, sid), int(row.get('item', 0)) == iid,
                      '物品号不匹配：表 %r vs 库 %d' % (row.get('item'), iid))
    if it_path.exists() and isinstance(ci, dict):
        items = json.loads(it_path.read_text(encoding='utf-8'))
        for k in ci:
            if str(k).startswith('_') or not str(k).isdigit():
                continue
            iid = int(k)
            if iid < 3000:
                check('Items[%d]' % iid, iid < len(items) and isinstance(items[iid], dict), '物品不存在')
    return bad


def check_secret_books(_args) -> bool:
    return _run_table('secret_books.json', secret_books_rules)


def general_books_rules(t: dict, db_dir: Path = None) -> list:
    """T444/T445 通用书重标表校验。"""
    bad = []

    def check(name, ok, detail=''):
        if not ok:
            bad.append('%s：%s' % (name, detail))

    isint = lambda v: isinstance(v, int) and not isinstance(v, bool)
    check('version 正整数', isint(t.get('version')) and t['version'] >= 1, t.get('version'))
    check('dev 非空', isinstance(t.get('dev'), str) and bool(t['dev'].strip()), t.get('dev'))
    rules = t.get('rules')
    check('rules 对象', isinstance(rules, dict), type(rules).__name__)
    groups = t.get('groups')
    check('groups 对象', isinstance(groups, dict), type(groups).__name__)
    skills = t.get('skills')
    check('skills 非空对象', isinstance(skills, dict) and bool(skills), type(skills).__name__)
    states = t.get('states')
    check('states 非空对象', isinstance(states, dict) and bool(states), type(states).__name__)
    if bad:
        return bad

    check('rules.module', rules.get('module') == 'tianqi_general_book', rules.get('module'))
    lcaps = rules.get('lottery_caps', {})
    check('rules.lottery_caps 对象', isinstance(lcaps, dict) and bool(lcaps), lcaps)
    for k, v in (lcaps.items() if isinstance(lcaps, dict) else []):
        check('lottery_caps.%s 正整数' % k, isint(v) and v > 0, v)

    # groups 与 skills 一一对应
    g_ids = {}
    for gname in ('sect_ding2', 'ev054_actives', 'lottery_passives', GENERAL_BOOKS_B2):
        arr = groups.get(gname)
        check('groups.%s 非空列表' % gname, isinstance(arr, list) and bool(arr), gname)
        if isinstance(arr, list):
            for x in arr:
                check('groups.%s 技能号正整数' % gname, isint(x) and x > 0, x)
                check('groups 技能号唯一', str(x) not in g_ids, x)
                g_ids[str(x)] = gname
    check('groups 覆盖全部 skills', set(g_ids) == set(skills), 'diff=%s' % sorted(set(g_ids) ^ set(skills))[:8])
    exemptions = t.get('coverage_exemptions')
    check('coverage_exemptions 非空对象', isinstance(exemptions, dict) and bool(exemptions))
    if isinstance(exemptions, dict):
        for k, reason in exemptions.items():
            check('coverage_exemptions[%s] 有原因且未同时重标' % k,
                  str(k).isdigit() and k not in skills and isinstance(reason, str) and bool(reason.strip()))

    # 教派包丁二＋EV054 4 主动必含技能
    must_ding2 = {6185, 6204, 2826, 2827, 2828, 2829, 2830, 6236, 6237, 6239} | set(range(6186, 6204)) | set(range(6206, 6212)) | set(range(6217, 6235))
    must_ev054 = {7163, 7164, 7165, 7188}
    check('丁二必含技能齐', all(str(x) in skills for x in must_ding2), sorted(x for x in must_ding2 if str(x) not in skills))
    check('EV054 4主动必含齐', all(str(x) in skills for x in must_ev054), sorted(x for x in must_ev054 if str(x) not in skills))

    forbid_re = re.compile(r'<(passiveAPLUS|AgainUse\w+|DepassiveHarmRe\d+|passiveHarmRe\d+|passiveWPNM\d+|passivePBSTEX\d+|StartPushState(?:1245|1246|1247|1248|1645))\b', re.I)
    active_forbid_re = re.compile(rf'<\s*(?:{START_STATE}|RecPushState\d+|{MASTERY})\s*:', re.I)
    flat_pbst_re = re.compile(r'<passivePBST\d:\s*[+-]?\d+(?:\.\d+)?\s*>')
    setup_state_re = re.compile(r'(?:add|remove) state\b', re.I)
    damage_factors = {}
    for sid in (6181, 6128, 6129, 6130, 6131):
        check('派生技能 %d 已重标' % sid, str(sid) in skills)

    for sid_s, sp in skills.items():
        if not str(sid_s).isdigit() or not isinstance(sp, dict):
            bad.append('skills[%s] 非法条目' % sid_s)
            continue
        check('skills[%s].group 一致' % sid_s, sp.get('group') == g_ids.get(sid_s), (sp.get('group'), g_ids.get(sid_s)))
        d = sp.get('damage')
        if isinstance(d, dict):
            if 'coef_pct' in d:
                pct = d['coef_pct']
                check('skills[%s].damage.coef_pct 正整数且不与 coef 共存' % sid_s,
                      isint(pct) and 0 < pct < 100 and 'coef' not in d, pct)
                coef = pct / 100 if isint(pct) else 0
            else:
                coef = float(d.get('coef', 0))
            check('skills[%s].damage.coef 整数或整数百分比' % sid_s, coef > 0 and _int_or_pct(coef), coef)
            for st_k, w in d.get('stats', {}).items():
                wf = float(w)
                check('skills[%s].damage.stats.%s 整数或整数百分比' % (sid_s, st_k), wf > 0 and _int_or_pct(wf), w)
                check('skills[%s].damage.coef*%s 整数或整数百分比' % (sid_s, st_k), _int_or_pct(coef * wf), coef * wf)
        h = sp.get('heal')
        if isinstance(h, dict):
            for hk in ('mhp_pct', 'mmp_pct'):
                if hk in h:
                    hv = float(h[hk])
                    check('skills[%s].heal.%s 合法百分比' % (sid_s, hk), 0 < hv <= 1 and _int_or_pct(hv), hv)
        na = str(sp.get('note_add', ''))
        check('skills[%s].note_add 无违规标签' % sid_s, forbid_re.search(na) is None, na)
        check('skills[%s].note_add 无固定 passivePBST' % sid_s, flat_pbst_re.search(na) is None, na)
        if sp.get('group') == GENERAL_BOOKS_B2:
            is_active = str(sp.get('template', '')).startswith(('A', 'B'))
            if is_active:
                check('skills[%s] 主动书无开战状态或额外熟练度公式' % sid_s,
                      active_forbid_re.search(na) is None)
            else:
                try:
                    tags = dict(TAG.findall(na))
                    stats = dict(tuple(map(int, x.split(':'))) for x in tags.pop('CodexParamRate', '').split(',') if x)
                    factor = passive_damage_factor(tags, stats)
                    damage_factors[int(sid_s)] = factor
                    check('skills[%s] 单本跨池伤害倍率上限 115%%' % sid_s, factor <= 115 * 100**4, factor)
                except ValueError as exc:
                    bad.append('skills[%s] 跨池预算要求整数值：%s' % (sid_s, exc))
            if 'setup_seq' in sp:
                setup = sp['setup_seq']
                check('skills[%s].setup_seq 仅删除旧状态命令' % sid_s,
                      is_active and isinstance(setup, list) and bool(setup)
                      and all(isinstance(op, dict) and op.get('op') == 'drop_cmd'
                              and setup_state_re.match(str(op.get('match', ''))) for op in setup))
        if sp.get('group') == 'lottery_passives' and isinstance(lcaps, dict):
            for m in re.finditer(r'<passiveHarmRi:\s*(-?\d+)>', na):
                check('lottery[%s] 终伤不超限' % sid_s, int(m.group(1)) <= int(lcaps.get('harm_pct', 5)), m.group(1))
            for m in re.finditer(r'<passiveELUP\d+:\s*(-?\d+)%>', na):
                check('lottery[%s] 元素伤不超限' % sid_s, int(m.group(1)) <= int(lcaps.get('elem_pct', 6)), m.group(1))
            for m in re.finditer(r'<passiveCrHarmRi:\s*(-?\d+)>', na):
                check('lottery[%s] 爆伤不超限' % sid_s, int(m.group(1)) <= int(lcaps.get('crit_dmg_pct', 12)), m.group(1))
            for m in re.finditer(r'<passiveXPBST2:\s*(-?\d+)%>', na):
                check('lottery[%s] 暴击率不超限' % sid_s, int(m.group(1)) <= int(lcaps.get('crit_rate_pct', 8)), m.group(1))
            for m in re.finditer(r'<passiveIRUP:\s*(-?\d+)>', na):
                check('lottery[%s] 掉率不超限' % sid_s, int(m.group(1)) <= int(lcaps.get('drop_pct', 10)), m.group(1))
            for m in re.finditer(r'<passiveGRUP:\s*(-?\d+)>', na):
                check('lottery[%s] 金钱不超限' % sid_s, int(m.group(1)) <= int(lcaps.get('gold_pct', 10)), m.group(1))
            for m in re.finditer(r'<ConsumeReduce\w+:\s*(\d+)%>', na):
                check('lottery[%s] 减耗不超限' % sid_s, int(m.group(1)) <= int(lcaps.get('consume_reduce_pct', 15)), m.group(1))
            for m in re.finditer(r'<passiveEXTTP:\s*(\d+)>', na):
                check('lottery[%s] TP上限不超限' % sid_s, int(m.group(1)) <= int(lcaps.get('ext_tp', 30)), m.group(1))
            for m in re.finditer(r'<SkillPass\d+:\s*(\d+)%>', na):
                check('lottery[%s] 技能专伤不超限' % sid_s, int(m.group(1)) <= int(lcaps.get('skill_pass_pct', 10)), m.group(1))
            for m in re.finditer(r'<passivePBST\d:\s*(-?\d+)%>', na):
                check('lottery[%s] 基础属性不超限' % sid_s, int(m.group(1)) <= int(lcaps.get('param_pct', 6)), m.group(1))
            for m in re.finditer(r'<CodexParamRate:\s*([^>]+)>', na):
                for part in m.group(1).split(','):
                    kv = part.split(':')
                    if len(kv) == 2:
                        check('lottery[%s] CodexParamRate不超限' % sid_s, int(kv[1].strip()) <= int(lcaps.get('param_pct', 6)), kv)

    for first in RANKED_SERIES:
        factors = [damage_factors.get(sid, 0) for sid in range(first, first + 4)]
        check('skills[%d] 四档伤害逐级提高并落在 5%%～15%%' % first,
              factors == sorted(set(factors)) and factors[0] >= 105 * 100**4
              and factors[-1] <= 115 * 100**4, factors)

    for stid_s, sp in states.items():
        if not str(stid_s).isdigit() or not isinstance(sp, dict):
            bad.append('states[%s] 非法条目' % stid_s)
            continue
        for tr in sp.get('traits', []):
            check('states[%s] 无再动特性 61' % stid_s, isinstance(tr, dict) and int(tr.get('code', -1)) != 61, tr)
        na = str(sp.get('note_add', ''))
        check('states[%s] 无固定减伤/固定属性标签' % stid_s, 'passiveHarmRe' not in na and 'G_ShuXing' not in na, na)

    # 与 skill_rework.json 零技能号重叠
    sr_path = DATA_DIR / 'skill_rework.json'
    if sr_path.exists():
        sr = _read_table('skill_rework.json')
        sr_sk = {k for k in sr.get('skills', {}) if str(k).isdigit()}
        ov = sorted(sr_sk & set(skills), key=int)
        check('与 skill_rework.json 零重叠', not ov, ov[:8])

    # 本地数据库在时做全量覆盖率＋改后零残留实查
    db = db_dir or (PROJECT / 'modes' / 'xiyou' / 'generated' / 'db')
    sk_path, it_path, st_path = db / 'Skills.json', db / 'Items.json', db / 'States.json'
    if sk_path.exists() and it_path.exists() and st_path.exists():
        sk_db = json.loads(sk_path.read_text(encoding='utf-8'))
        it_db = json.loads(it_path.read_text(encoding='utf-8'))
        st_db = json.loads(st_path.read_text(encoding='utf-8'))
        if all((db / f'{name}.json').exists() for name in ('CommonEvents', 'System')):
            expected, exempt, _ = general_books_b2_plan(t, db, DATA_DIR)
            actual = {sid: row for sid, row in skills.items() if isinstance(row, dict)
                      and row.get('group') == GENERAL_BOOKS_B2}
            diff = sorted(sid for sid in expected.keys() | actual.keys()
                          if expected.get(sid) != actual.get(sid))
            check('直接教书、公共事件和派生技能重标或归属齐全', not diff and exempt == exemptions, diff[:12])
        taught5 = sorted({
            int(e['dataId'])
            for it in it_db if isinstance(it, dict)
            for e in it.get('effects', [])
            if int(e.get('code', 0)) == 43 and int(e.get('dataId', 0)) < len(sk_db) and isinstance(sk_db[int(e['dataId'])], dict) and int(sk_db[int(e['dataId'])].get('stypeId', 0)) == 5
        })
        miss5 = [sid for sid in taught5 if str(sid) not in skills]
        check('147 抽奖被动书全覆盖', len(taught5) == 147 and not miss5, 'count=%d miss=%s' % (len(taught5), miss5[:8]))
        gongfa_ov = [int(k) for k in skills if int(k) < len(sk_db) and isinstance(sk_db[int(k)], dict) and int(sk_db[int(k)].get('stypeId', 0)) == 6]
        check('与 T443 stype=6 功法零重叠', not gongfa_ov, gongfa_ov)
        for sid_s, sp in skills.items():
            sid = int(sid_s)
            if sid >= len(sk_db) or not isinstance(sk_db[sid], dict):
                bad.append('Skills[%d] 不存在' % sid)
                continue
            note = str(sk_db[sid].get('note', '')).replace('\u200b', '')
            for tag in sp.get('note_remove', []):
                note = re.sub(r'<\s*(?:%s)\s*(?::[^>]*)?>' % str(tag), '', note)
            note += str(sp.get('note_add', ''))
            check('Skills[%d] 改后无违规标签' % sid, forbid_re.search(note) is None, sid)
            check('Skills[%d] 改后无固定 passivePBST' % sid, flat_pbst_re.search(note) is None, sid)
            if (sp.get('group') == GENERAL_BOOKS_B2 and str(sp.get('template', '')).startswith(('A', 'B'))):
                check('Skills[%d] 改后无开战状态或额外熟练度公式' % sid,
                      active_forbid_re.search(note) is None, sid)
                dropped = {op.get('match') for op in sp.get('setup_seq', []) if isinstance(op, dict)}
                legacy = {cmd[0] for cmd in sk_db[sid].get('yepSeq', {}).get('setup', [])
                          if setup_state_re.match(cmd[0])}
                check('Skills[%d] 施放前无旧状态命令' % sid, legacy <= dropped, sorted(legacy - dropped))
        for stid_s, sp in states.items():
            stid = int(stid_s)
            if stid >= len(st_db) or not isinstance(st_db[stid], dict):
                bad.append('States[%d] 不存在' % stid)
                continue
            note = str(st_db[stid].get('note', ''))
            for tag in sp.get('note_remove', []):
                note = re.sub(r'<\s*(?:%s)\s*(?::[^>]*)?>' % str(tag), '', note)
            for pair in sp.get('note_sub', []):
                note = re.sub(str(pair[0]), str(pair[1]), note, flags=re.S)
            note += str(sp.get('note_add', ''))
            check('States[%d] 改后无 G_ShuXing/passiveHarmRe' % stid, 'G_ShuXing' not in note and 'G_shuxing' not in note and 'passiveHarmRe' not in note, stid)
    # T783：校验 general_books.json 的 tune.T783（通用主动书归位物/魔 + 3 本大奉先被动书取消必中改命中率 +20%）
    t783_gb = t.get('tune', {}).get('T783', {}) if isinstance(t.get('tune'), dict) else {}
    if isinstance(t783_gb, dict) and isinstance(t783_gb.get('skills'), dict):
        for sid_s, patch in t783_gb['skills'].items():
            if str(sid_s).startswith('_'):
                continue
            check('tune.T783.skills[%s] 在 skills 中且为对象' % sid_s, sid_s in skills and isinstance(patch, dict), sid_s)
            if not isinstance(patch, dict):
                continue
            if 'hit_type' in patch:
                ht = patch['hit_type']
                check('tune.T783.skills[%s].hit_type 为 1 或 2' % sid_s, isint(ht) and ht in (1, 2), ht)
            na = str(patch.get('note_add', ''))
            check('tune.T783.skills[%s].note_add 无违规标签' % sid_s, forbid_re.search(na) is None, na)
            check('tune.T783.skills[%s].note_add 无 SkillCertainHit' % sid_s, 'SkillCertainHit' not in na, na)
        for dfx_id in ('4767', '4768', '4770'):
            p = t783_gb['skills'].get(dfx_id, {})
            check('tune.T783 大奉先书 %s 已去必中改命中' % dfx_id,
                  isinstance(p, dict) and any('SkillCertainHit' in str(x) for x in p.get('note_remove', []))
                  and '<passiveXPBST0: 20%>' in str(p.get('note_add', '')), p)
    return bad


def check_general_books(_args) -> bool:
    return _run_table('general_books.json', lambda t: general_books_rules(t) + need_gear_rules(t))


def gear_elem_amp_rules(table: dict, rework: dict = None, gear_table: dict = None, db_dir: Path = None) -> list:
    """gear_elem_amp.json（T451，Kyo 11-24 事项 50）：通用武器（5～50%）与保留栏位普通防具（5～20%）元素/物理增幅分档表。"""
    bad = []

    def check(name, ok, detail=''):
        if not ok:
            bad.append('%s：%s' % (name, detail))

    def no4_floor(x: int) -> int:
        while x > 1 and '4' in str(x):
            x -= 1
        return x

    check('表头 version', _is_int(table.get('version')) and table['version'] >= 1, table.get('version'))
    check('表头 source', _text(table.get('source')), table.get('source'))
    # T532（v0.16 九.2＋D290）：防具本体元素伤全身合计上限；终态单件重排（final，ARMOR_FINAL 开关默认关）
    final_tiers = {}
    if table.get('version', 1) >= 2:
        ac = table.get('armor_cap')
        check('armor_cap', isinstance(ac, dict) and _is_int(ac.get('pct')) and 1 <= ac['pct'] <= 100 and '4' not in str(ac['pct']) and _text(ac.get('source')), ac)
        fr = table.get('armor_final_rule')
        ok_fr = isinstance(fr, dict) and _text(fr.get('source')) and isinstance(fr.get('tiers'), dict)
        check('armor_final_rule', ok_fr, fr)
        if ok_fr:
            for tk, rng in fr['tiers'].items():
                if not (str(tk).isdigit() and isinstance(rng, list) and len(rng) == 2 and all(_is_int(x) and x >= 1 and '4' not in str(x) for x in rng) and rng[0] <= rng[1]):
                    bad.append('armor_final_rule.tiers[%s]＝%r：要 [下, 上] 避 4 正整数' % (tk, rng))
                else:
                    final_tiers[int(tk)] = rng
    w_caps = {1: 10, 2: 15, 3: 25, 4: 35, 5: 50}
    a_caps = {1: 7, 2: 10, 3: 13, 4: 18, 5: 20}
    w_floors = {1: 5, 2: 10, 3: 15, 4: 20, 5: 35}
    a_floors = {1: 5, 2: 8, 3: 10, 4: 15, 5: 18}
    w_lv = {1: (1, 29), 2: (30, 49), 3: (50, 69), 4: (70, 80), 5: (81, 999)}
    a_lv = {1: (1, 29), 2: (30, 49), 3: (50, 69), 4: (70, 79), 5: (80, 999)}
    # 原版元素增幅低于 5% 的两件防具白名单（不私涨原值：armor:327 原 3%，armor:501 原 4% 避 4 降 3%）
    # weapon:1146 的物理是 T936 补的，量过只给 +2%（协调 12-25 定，补多了超同位中位 1.15 倍；T890 重量时再校）
    low_orig_whitelist = {('armor', '327'), ('armor', '501'), ('weapon', '1146')}
    rw_gear = set((rework or {}).get('gear', {}).keys())
    efabao = {int(r['id']) for r in (gear_table or {}).get('element_fabaos', {}).get('items', []) if isinstance(r, dict) and 'id' in r}

    # 本地数据库存在时补查：档位与 req_level 对齐、修后不高于原值、不低于 min(档位下限, 原值) 避 4、subs 命中原版 note
    db = db_dir or DB_DIR
    raw_dbs = {}
    for sec, fname in (('weapons', 'Weapons.json'), ('armors', 'Armors.json')):
        p = db / fname
        if p.is_file():
            raw_dbs[sec] = json.loads(p.read_text(encoding='utf-8'))
    req_lv_re = re.compile(r'等级需求[：:]\s*(\d+)')

    for sec, kind, caps, floors, lv_rng in (
        ('weapons', 'weapon', w_caps, w_floors, w_lv),
        ('armors', 'armor', a_caps, a_floors, a_lv),
    ):
        rows = table.get(sec)
        check(sec, isinstance(rows, dict) and len(rows) > 0, '要非空字典')
        if not isinstance(rows, dict):
            continue
        raw_db = raw_dbs.get(sec)
        for k, v in rows.items():
            if not (str(k).isdigit() and int(k) > 0):
                bad.append('%s[%s]：键要是正整数 ID' % (sec, k))
                continue
            if not isinstance(v, dict):
                bad.append('%s[%s]：值要是对象' % (sec, k))
                continue
            t = v.get('tier')
            if not (_is_int(t) and t in caps):
                bad.append('%s[%s].tier＝%r：要在 1～5' % (sec, k, t))
                continue
            amp = v.get('amp')
            if not isinstance(amp, dict) or not amp:
                bad.append('%s[%s].amp：要非空字典' % (sec, k))
                continue
            cap = caps[t]
            min_v = 1 if (kind, str(k)) in low_orig_whitelist else 5
            for ek, val in amp.items():
                if not (str(ek).isdigit() and int(ek) >= 0):
                    bad.append('%s[%s].amp[%s]：元素键要是非负整数' % (sec, k, ek))
                elif not (_is_int(val) and min_v <= val <= cap and '4' not in str(val)):
                    bad.append('%s[%s].amp[%s]＝%r：要是 %d～%d 的避 4 整数' % (sec, k, ek, val, min_v, cap))
            if 'subs' in v:
                subs = v['subs']
                if not isinstance(subs, list) or not all(isinstance(p, list) and (len(p) == 2 or (len(p) == 3 and p[2] == 're')) and all(isinstance(s, str) for s in p) for p in subs):
                    bad.append('%s[%s].subs：要是 [旧, 新] 字符串对或 [正则, 换成, "re"] 列表' % (sec, k))
            if 'final' in v:
                fv = v['final']
                if kind != 'armor' or not isinstance(fv, dict) or not isinstance(fv.get('amp'), dict):
                    bad.append('%s[%s].final：只给防具，要 {amp, subs?}' % (sec, k))
                else:
                    if set(map(str, fv['amp'].keys())) != set(map(str, amp.keys())):
                        bad.append('%s[%s].final.amp 元素键要和 amp 一致' % (sec, k))
                    rng = final_tiers.get(t)
                    for ek, val in fv['amp'].items():
                        if not (_is_int(val) and val >= 1 and '4' not in str(val) and (not _is_int(amp.get(ek)) or val <= amp[ek])
                                and (rng is None or rng[0] <= val <= rng[1] or val == amp.get(ek))):
                            bad.append('%s[%s].final.amp[%s]＝%r：要避 4 正整数、不高于 T451 值、在本档 %r 内' % (sec, k, ek, val, rng))
                    fs = fv.get('subs')
                    if fs is not None and not (isinstance(fs, list) and isinstance(v.get('subs'), list) and len(fs) == len(v['subs'])
                                               and all(isinstance(p, list) and len(p) == len(q) and p[0] == q[0] and all(isinstance(x, str) for x in p) for p, q in zip(fs, v['subs']))):
                        bad.append('%s[%s].final.subs：要与 subs 逐对同旧串、同形' % (sec, k))
            elif table.get('version', 1) >= 2 and kind == 'armor':
                bad.append('%s[%s]：version 2 起防具要有 final' % (sec, k))
            gkey = '%s:%s' % (kind, k)
            if gkey in rw_gear:
                bad.append('%s 与 skill_rework.gear 重叠' % gkey)
            if kind == 'armor' and int(k) in efabao:
                bad.append('%s 与 gear_table.element_fabaos 重叠' % gkey)
            if raw_db is not None:
                gid = int(k)
                if gid >= len(raw_db) or not isinstance(raw_db[gid], dict):
                    bad.append('%s 不存在于原版库' % gkey)
                    continue
                raw_note = str(raw_db[gid].get('note', ''))
                rec = abyss_rec(sec, k, raw_db[gid])
                note = raw_note + '\n' + str(rec.get('note', ''))  # 卡面旧串两边都认：读表时先套覆盖再换
                rl_str = str((rec.get('meta') or {}).get('req_level', '')).strip()
                lv = int(rl_str) if rl_str.isdigit() else None
                if lv is None:
                    m = req_lv_re.search(note)
                    if m:
                        lv = int(m.group(1))
                if lv is not None and lv > 0:
                    lo_lv, hi_lv = lv_rng[t]
                    if not (lo_lv <= lv <= hi_lv):
                        bad.append('%s tier＝%d 与 req_level＝%d 不对齐（应在 %d～%d）' % (gkey, t, lv, lo_lv, hi_lv))
                # P3-1 备忘：此处先套 abyss_rec 再算 eff_lo，W1833（tier 4）物理 +12% 靠 abyss_gear.json 的 Element Amplify 1: +12% 满足有效下限；后续勿借 abyss_gear 绕过高档武器下限
                orig_ea = {str(int(x)): v for x, v in ((rec.get('yep') or {}).get('elementAmplify') or {}).items()}  # T952：4553、4555 原备注写成 01～09
                orig_ea.update({ek: n / 100 for ek, n in v.get('orig', {}).items()})  # T1032：原版只写了字、没给标签的，字上的百分数当原值
                for ek, val in amp.items():
                    if str(ek).isdigit() and str(ek) != str(int(ek)):
                        bad.append('%s.amp[%s] 元素号带前导 0，结算查不到' % (gkey, ek))
                        continue
                    if not (_is_int(val) and str(ek).isdigit()):
                        continue
                    if str(ek) not in orig_ea:
                        bad.append('%s.amp[%s] 原版无此元素增幅' % (gkey, ek))
                        continue
                    orig_pct = round(float(orig_ea[str(ek)]) * 100)
                    if val > orig_pct:
                        bad.append('%s.amp[%s]＝%d 高于原值 %d%%（禁止私涨原值）' % (gkey, ek, val, orig_pct))
                    eff_lo = no4_floor(min(floors[t], orig_pct))
                    if val < eff_lo:
                        bad.append('%s.amp[%s]＝%d 低于有效下限 %d%%（档位下限 %d%%、原值 %d%%）' % (gkey, ek, val, eff_lo, floors[t], orig_pct))
                if isinstance(v.get('subs'), list):
                    for pair in v['subs']:
                        if isinstance(pair, list) and len(pair) == 2 and isinstance(pair[0], str) and pair[0] not in note:
                            bad.append('%s.subs 旧串未命中原版 note：%r' % (gkey, pair[0]))
                        elif isinstance(pair, list) and len(pair) == 3 and isinstance(pair[0], str) and re.search('(?s)' + pair[0], note) is None:
                            bad.append('%s.subs 正则未命中原版 note：%r' % (gkey, pair[0]))
    return bad



# ---- T928 复核 P2-1：卡面写的元素百分比要等于实际（全库武器、防具）----
CARD_ELEMS = {'物理': (1,), '火焰': (2,), '寒冰': (3,), '冰霜': (3,), '大地': (4,), '雷电': (5,), '自然': (6,), '奥术': (7,), '神圣': (8,), '黑暗': (9,),
              '治疗': (10,), '虚空': (11,), '阴阳': (11,), '混沌': (12,), '空间': (13,), '所有元素': tuple(range(2, 10)), '全元素': tuple(range(2, 10)),
              '所有': tuple(range(1, 10)), '全': tuple(range(1, 10)), '全属性': tuple(range(1, 10)), '所有属性': tuple(range(1, 10))}
_CARD_W = '|'.join(sorted(CARD_ELEMS, key=len, reverse=True))
# 简写「物伤、火伤」先换成全称再认；「寒冰伤」「大地伤」这类全称里的末字不动
_CARD_SHORT = {'物': '物理', '火': '火焰', '冰': '寒冰', '地': '大地', '雷': '雷电', '电': '雷电', '圣': '神圣', '暗': '黑暗'}
_RE_CARD_SHORT = re.compile(r'(?<![寒大神黑雷])([物火冰地雷电圣暗])(?=伤)')
_RE_CARD_BARE = re.compile(r'(?<![全有理焰冰霜地电然术圣暗])元素(?=伤)')  # 只写「元素伤」；「黑暗元素伤」不是
# 「物理及大地伤害+8%」「自然、大地伤+3%」「所有伤害+15%(物理+22%)」「所有伤害提高13%」；词后面要跟「伤」「效果」，括号里的特例（物理+22%）另认
_CARD_UP = r'\s*(?:[+＋]|(?:提高|提升|增加)\s*[+＋]?)\s*'
_RE_CARD_PCT = re.compile(r'((?:%s)(?:(?:伤害|伤)?(?:及|和|与|级|、|，|,| )(?:%s))*)(?:元素)?(?:伤害|伤|效果)+%s(\d+)[%%％]' % (_CARD_W, _CARD_W, _CARD_UP))
_RE_CARD_OTHER = re.compile(r'(?:[(（]|，)(%s)[+＋](\d+)[%%％]' % _CARD_W)
# 不是常驻增幅的行：套装、限时、符石、挂在目标或队友身上的（光环加的是全队，不在自己的增幅表里）
_RE_CARD_BUT = re.compile(r'除((?:%s|及|和|与|、)+)(?:之)?外' % _CARD_W)
_RE_CARD_RANGE = re.compile(r'[+＋](\d+)[%％]?[～~](\d+)[%％]')
_RE_CARD_SKIP = re.compile(r'套装|回合|符石|持续|目标|光环|每(?:唱|次|层)|直到|战斗开始')
_RE_CARD_TAKEN = re.compile(r'受到的?[^，；,;]*|无视[^，；,;]*')  # 「受到的寒冰伤害提高 5%」「无视物理伤害抵抗」说的不是自己打出去的


# 卡面写着、启封里没有这个常驻增幅的，按「装备 → 缺的元素」登记；同一件的别的元素照查。只减不增（单测里有底册，加一条就红）。
# 新出现的要么补上能力，要么改掉卡面；修好了要从这里删掉
CARD_ELEM_MISSING = {
    # 只对专属角色的治疗（不是自己的元素增幅）
    'armor:3588': (10,), 'armor:3614': (10,), 'armor:4306': (10,), 'armor:4513': (10,),
    # 测试武器
    'weapon:1518': (1, 2, 3, 4, 5, 6, 7, 8, 9),
}


def card_full_words(line: str) -> str:
    """简写换成全称，去掉说「受到的伤害」「无视抗性」的半句"""
    line = _RE_CARD_BARE.sub('所有元素', _RE_CARD_TAKEN.sub('', line))
    return _RE_CARD_SHORT.sub(lambda m: _CARD_SHORT[m[1]], line)


def card_elem_lines(note: str) -> list:
    """[(整行, {元素号: (最小, 最大百分比)})]，只认常驻的"""
    out = []
    for raw in re.findall(r'<pos=APs text=([^>]*?)\s*size=', note):
        if _RE_CARD_SKIP.search(raw):
            continue
        line = card_full_words(raw)
        rng = _RE_CARD_RANGE.search(line)
        but = {e for m in _RE_CARD_BUT.findall(line) for w in re.findall(_CARD_W, m) for e in CARD_ELEMS[w]}
        want = {}
        for words, pct in _RE_CARD_PCT.findall(line) + _RE_CARD_OTHER.findall(line):
            hi = int(rng[2]) if rng and rng[1] == pct else int(pct)
            for w in re.findall(_CARD_W, words):
                want.update({e: (int(pct), hi) for e in CARD_ELEMS[w] if e not in but})
        if want:
            out.append((raw, want))
    return out


def card_elem_unsaid(note: str, amp: dict) -> list:
    """反过来查：有这个增幅、卡面哪一行都没写（元素名和这个百分数要在同一行）。符石不查；写了「所有元素」「全伤」的，物理、治疗和
    11～15 号这些一起算写了（1～9 号逐个写全的也是）；15 号以后不是元素，不查。"""
    lines = [card_full_words(x) for x in re.findall(r'<pos=APs text=([^>]*?)\s*size=', note)]
    if any('符石' in x for x in lines):
        return []
    said = set()
    for line in lines:
        pcts = {int(x) for x in re.findall(r'(\d+)[%％]', line)}
        words = set(re.findall(_CARD_W, re.sub(r'物理攻击|全属性(?=[+＋*x×])', '', line)))
        got = {e for w in words for e in CARD_ELEMS[w]}
        if words & {'所有元素', '全元素', '所有', '全', '全属性', '所有属性'} or got >= set(range(1, 10)):
            got |= set(amp)
        said |= {e for e in got if amp.get(e) in pcts or any(int(a) <= amp.get(e, -1) <= int(b) for a, b in _RE_CARD_RANGE.findall(line))}
    return sorted(e for e in amp if amp[e] and e <= 15 and e not in said)


def card_elem_view(sec: str, k: str, raw: dict, table: dict, rework: dict, abyss: dict) -> tuple:
    """启封里这件的（备注, {元素号: 百分比}）：同游戏的次序，奥数改奥术 → 深渊覆盖 → 专属改写 → 元素增幅表（防具取 final）"""
    note = abyss_rec(sec, k, raw, abyss).get('note', '')
    row = ((abyss or {}).get(sec) or {}).get(k) or {}
    if 'desc' in row:
        note = re.sub(r'<pos=APs text=(?!等级需求)[^>]*>', '', note) + ''.join('<pos=APs text=%s size=18>' % x for x in row['desc'])
    amp = {}
    sp = ((rework or {}).get('gear') or {}).get('%s:%s' % (sec[:-1], k))
    if isinstance(sp, dict):
        note = _apply_note_edit(note, sp)
        if 'desc' in sp:
            note = re.sub(r'<pos=APs text=\\c\[1\][^>]*>', '', note) + ''.join('<pos=APs text=\\c[1]%s size=18>' % x for x in sp['desc'])
        for e, v in re.findall(r'<passiveELUP(\d+):\s*([+-]?\d+)[%％]?>', sp.get('note_add', '')):  # 只有改写表自己写的 passiveELUP 在启封算数
            amp[int(e)] = amp.get(int(e), 0) + int(v)
    for e, v in re.findall(r'(?i)<Element Amplify (\d+): ([+-]\d+)[%％]>', note):
        amp[int(e)] = amp.get(int(e), 0) + int(v)
    row = (table.get(sec) or {}).get(k)
    if isinstance(row, dict) and 'tune' in row:  # T1032：卡面那句由同名 tune 层放回来
        for pat, to in rework['tune'][row['tune']]['gear']['%s:%s' % (sec[:-1], k)]['note_sub']:
            note = re.sub(pat, lambda m, t=to: t.replace('$1', m.group(1)), note)
    if isinstance(row, dict):
        use = row.get('final', row) if sec == 'armors' else row
        for pair in use.get('subs') or []:
            if len(pair) == 3:
                note = re.sub('(?s)' + pair[0], lambda m, t=pair[1]: m.expand(re.sub(r'\$\{?(\d+)\}?', r'\\g<\1>', t)), note)
            else:
                note = note.replace(pair[0], pair[1])
        amp.update({int(e): int(v) for e, v in use.get('amp', {}).items()})
    return note.replace('奥数', '奥术'), amp


def card_elem_rules(table: dict, rework: dict = None, abyss: dict = None, db_dir: Path = None) -> list:
    """T928／T936：卡面上每个常驻的元素百分比都要等于实际增幅，有增幅的卡面也要写；全库武器防具都查。
    写了、实际没有的按「装备 → 元素」登记在 CARD_ELEM_MISSING，登记过时也报。"""
    abyss = abyss or {}
    gone = {str(x) for x in abyss.get('remove', [])}
    core = TIANQI_GEAR_GD.parent
    slots = _gd_ints(core / 'tianqi_gear.gd', 'ORDER')
    retired = _gd_ints(core / 'tianqi_weapon_rework.gd', 'WEAPONS')
    bad, seen = [], {}
    for sec, fn in (('weapons', 'Weapons.json'), ('armors', 'Armors.json')):
        p = (db_dir or DB_DIR) / fn
        if not p.is_file():
            return bad
        for raw in json.loads(p.read_text(encoding='utf-8')):
            if not isinstance(raw, dict) or not raw.get('name'):
                continue
            k = str(raw['id'])
            key = '%s:%s' % (sec[:-1], k)
            if key in gone or (raw['id'] in retired if sec == 'weapons' else int(raw.get('etypeId', 0)) not in slots):
                continue
            note, amp = card_elem_view(sec, k, raw, table, rework, abyss)
            for line, want in card_elem_lines(note):
                none = [e for e in want if not amp.get(e)]
                seen.setdefault(key, set()).update(none)
                none = [e for e in none if e not in CARD_ELEM_MISSING.get(key, ())]
                if none:
                    bad.append('%s「%s」卡面写了元素增幅、实际没有：%s，元素 %s' % (key, raw['name'], line, none))
                diff = {e: amp[e] for e in want if amp.get(e) and not want[e][0] <= amp[e] <= want[e][1]}
                if diff:
                    bad.append('%s「%s」卡面和实际对不上：%s，实际 %s' % (key, raw['name'], line, diff))
            unsaid = card_elem_unsaid(note, amp)
            if unsaid:
                bad.append('%s「%s」有元素增幅、卡面没写：%s' % (key, raw['name'], {e: amp[e] for e in unsaid}))
    for key, elems in sorted(CARD_ELEM_MISSING.items()):
        for e in sorted(set(elems) - seen.get(key, set())):
            bad.append('%s 元素 %d 已经不是「卡面写了、实际没有」，从 CARD_ELEM_MISSING 里删掉' % (key, e))
    return bad


def check_gear_elem_amp(_args) -> bool:
    return _run_table('gear_elem_amp.json', lambda t: gear_elem_amp_rules(t, _load_opt('skill_rework.json'), _load_opt('gear_table.json'))
                      + card_elem_rules(t, _load_opt('skill_rework.json'), _load_opt('abyss_gear.json')))


# ---- 表外号登记（T936；T912 和 T928 都登记过状态 10882）----
# 只写在脚本常量里、表里没有登记的号段：表里的新号不许落进来。加新号段要在这里补一行
OFF_TABLE_CODE = {
    'states': ((10940, 10951, '元素效果 tianqi_element_effects.gd'), (10961, 10961, '破印冻伤 tianqi_breaker_weapons.gd'),
               (11501, 11539, '芙空、咩咩子 tianqi_fukong*.gd'), (11600, 11629, '咩咩子 tianqi_miemiezi.gd')),
    'skills': ((10634, 10658, '五条悟 gojo.gd'), (11501, 11573, '芙空、咩咩子 tianqi_fukong*.gd')),
    'items': ((3301, 3310, '宝珠水、风 tianqi_orbs.gd'),),
    'armors': ((8001, 8001, '五条悟眼罩 gojo.gd'), (8010, 8012, '冠军戒指 fest_ring.gd')),
    'weapons': (),
}
# 原表长（表外号从这里起）
OFF_TABLE_FROM = {'states': 2792, 'skills': 10634, 'items': 3064, 'armors': 8001, 'weapons': 4005}


def json_dup_keys(text: str) -> list:
    """JSON 里同一个对象写了两遍的键（json.loads 会悄悄留后一个）"""
    dup = []

    def hook(pairs):
        seen = set()
        for k, _v in pairs:
            if k in seen:
                dup.append(k)
            seen.add(k)
        return dict(pairs)

    json.loads(text, object_pairs_hook=hook)
    return dup


def off_table_ids(tabs: dict) -> list:
    """表里登记的表外号：[(种类, 号, 在哪登记)]"""
    out = []
    rework = tabs.get('skill_rework.json') or {}
    for kind in ('states', 'skills'):
        out += [(kind, int(k), 'skill_rework.new_%s' % kind) for k in rework.get('new_' + kind, {})]
    books = (tabs.get('elements_table.json') or {}).get('conversion_books', {})
    for part in ('shop_pair', 'higher'):
        for r in books.get(part, []):
            out += [('items', r['item'], 'elements_table.' + part), ('skills', r['skill'], 'elements_table.' + part)]
    for k, r in (tabs.get('secret_books.json') or {}).get('skills', {}).items():
        out.append(('skills', int(k), 'secret_books.skills'))
        if _is_int(r.get('item')):
            out.append(('items', r['item'], 'secret_books.skills.item'))
    for fname, key in (('jinran.json', 'material_item'), ('breaker_weapons.json', 'iron_item')):
        if _is_int((tabs.get(fname) or {}).get(key)):
            out.append(('items', tabs[fname][key], '%s.%s' % (fname[:-5], key)))
    for r in ((tabs.get('gear_table.json') or {}).get('element_fabaos') or {}).get('items', []):
        out.append(('armors', r['id'], 'gear_table.element_fabaos'))
    for r in (tabs.get('abyss_weapons.json') or {}).get('weapons', []):
        out.append(('weapons', r['id'], 'abyss_weapons'))
    return [x for x in out if x[1] >= OFF_TABLE_FROM[x[0]]]


def off_table_rules(texts: dict) -> list:
    """texts：{文件名: 原文}。同一个号登记两次、落进脚本占着的号段都报"""
    bad = []
    for fname, text in sorted(texts.items()):
        dup = json_dup_keys(text)
        if dup:
            bad.append('%s 同一个键写了两遍：%s' % (fname, sorted(set(dup))))
    who = {}
    for kind, i, where in off_table_ids({k: json.loads(v) for k, v in texts.items()}):
        who.setdefault((kind, i), []).append(where)
    for (kind, i), at in sorted(who.items()):
        at = at + [name for lo, hi, name in OFF_TABLE_CODE[kind] if lo <= i <= hi]
        if len(at) > 1:
            bad.append('%s 表外号 %d 重复登记：%s' % (kind, i, '、'.join(at)))
    return bad


def check_off_table(_args) -> bool:
    return _report('表外号', '登记', off_table_rules({f.name: f.read_text(encoding='utf-8') for f in DATA_DIR.glob('*.json')}))


# ---- 原版套装模板 suit_template.json（养成线二期 2B，T515／T529；XTianqiSuits 读）----
EQUIP_SUITS_DB = PROJECT / 'modes' / 'xiyou' / 'generated' / 'db' / 'EquipSuits.json'
SUIT_TEMPLATE_TYPES = ('atk', 'def', 'func', 'drop')
SUIT_DROP_CAP = 10  # 九线共规第 4 条：掉率、金钱加成单件不超过 +10%
# T529（预算稿 v0.16 附表一 2B＋D290）：仅攻·本系这一稿定排（2 件 1/2/4/6）放行数字 4（同 brand.json 先例），默认 values 排与其余类别仍不出 4
SUIT_ALLOW_DIGIT4_KINDS = ('atk_element',)


# T670 返修：归类套必须有足够的真实成员装备（按部位 etypeId 去重数 ≥ 最高件数档）。旧账：143 是 0 成员空套（见交付单），列明豁免，不再新增
SUIT_EMPTY_LEGACY = {143}
# T778（D340）：2D 十二套招牌套正式名单（13 个 ID，含幸运女神赐福普通 #12 与至臻 #217，以及自 100 套迁出的 #160/#181/#182/#200），不进 2C suits 模板表
SUIT_SIGNATURES_2D = {6, 12, 160, 164, 181, 182, 187, 196, 200, 201, 210, 217, 220}
SUIT_SIG_KEYS = {'chiyou', 'arcane', 'hongmo', 'ice', 'yunya', 'dragon', 'mishu', 'lucky', 'aizen', 'xuannv', 'ancient', 'jianlai'}
SUIT_ITEM_DBS = ('Weapons.json', 'Armors.json')


_SUIT_MEMBERS_CACHE = {}


def suit_real_members(suit_id: int) -> list:
    """真实装备库里挂这套的成员，返回 [(部位 etypeId, 装备号, 名字)]；库不在返回 None。"""
    key = []
    for fn in SUIT_ITEM_DBS:
        f = EQUIP_SUITS_DB.parent / fn
        if not f.is_file():
            return None
        key.append((str(f), f.stat().st_mtime_ns))
    ck = tuple(key)
    idx = _SUIT_MEMBERS_CACHE.get(ck)
    if idx is None:
        idx = {}
        for fn in SUIT_ITEM_DBS:
            f = EQUIP_SUITS_DB.parent / fn
            for r in json.loads(f.read_text(encoding='utf-8')):
                if isinstance(r, dict):
                    r = abyss_rec(fn[:-5].lower(), r.get('id'), r)
                    for s in (r.get('equipment') or {}).get('suits', []):
                        idx.setdefault(int(s), []).append((r.get('etypeId'), r.get('id'), r.get('name')))
        _SUIT_MEMBERS_CACHE.clear()
        _SUIT_MEMBERS_CACHE[ck] = idx
    return idx.get(int(suit_id), [])


def suit_template_rules(t: dict, affix: dict = None, suits_db: list = None) -> list:
    """steps 正整数升序且 ≥2；values 每档 4 个（一～四阶）正整数、随阶不降、随档不降、不出 4、都在 row 里且四阶取数是 row 往前挪一格；
    values_by_kind（可选）每类按 steps 排 4 个正整数、随阶随档严格递增（仅 atk_element 稿定排放行 4，其余不出 4）；
    kinds 类型四种、standalone 仅限 atk 且不与 drop 共存、非 standalone 的 affix 和 drop 二选一、affix 在 affix_table（给了才查）、掉率类 cap ≤10；
    suits 的 kind 认识、要元素的带元素（在 affix_table elements 里）、套装号在 EquipSuits（给了才查）且有多件档、不是 12 套招牌之外的单件套。"""
    bad, check = _checker()
    for h in ('version', 'source'):
        check('表头 ' + h, str(t.get(h, '')) != '')
    steps = t.get('steps', [])
    check('steps 正整数、升序、≥2', isinstance(steps, list) and steps and all(_is_int(x) and x >= 2 for x in steps)
          and steps == sorted(set(steps)), steps)
    row = t.get('row', [])
    check('row 正整数升序、不出 4', isinstance(row, list) and row and all(_is_int(x) and x > 0 and '4' not in str(x) for x in row)
          and row == sorted(set(row)), row)
    vals = t.get('values', {})
    check('values 每个件数档都有', isinstance(vals, dict) and sorted(vals) == sorted(str(x) for x in steps), sorted(vals) if isinstance(vals, dict) else vals)
    prev = None
    for st in steps if isinstance(steps, list) else []:
        v = vals.get(str(st)) if isinstance(vals, dict) else None
        ok = isinstance(v, list) and len(v) == 4 and all(_is_int(x) and x > 0 and '4' not in str(x) for x in v) and v == sorted(v)
        check('values[%s] 四阶正整数、随阶不降、不出 4' % st, ok, v)
        if ok and isinstance(row, list) and v[-1] in row:
            i = row.index(v[-1])
            check('values[%s] 是 row 从四阶往前每阶挪一格' % st, i >= 3 and row[i - 3:i + 1] == v, (v, row))
        elif ok:
            check('values[%s] 四阶的数在 row 里' % st, False, v)
        if ok and prev is not None:
            check('values[%s] 每阶不小于上一档' % st, all(a >= b for a, b in zip(v, prev)), (v, prev))
        prev = v if ok else prev
    kinds = t.get('kinds', {})
    akeys = {a.get('key') for a in (affix or {}).get('affixes', [])}
    elems = {e.get('key') for e in (affix or {}).get('elements', [])}
    check('kinds 非空', isinstance(kinds, dict) and kinds)
    for k, d in (kinds.items() if isinstance(kinds, dict) else []):
        check('kinds.%s 类型' % k, d.get('type') in SUIT_TEMPLATE_TYPES, d.get('type'))
        check('kinds.%s 名字' % k, str(d.get('name', '')) != '')
        drop = d.get('drop') is True
        standalone = d.get('standalone') is True
        if 'standalone' in d:
            check('kinds.%s standalone 是布尔' % k, isinstance(d.get('standalone'), bool), d.get('standalone'))
        if standalone:
            check('kinds.%s standalone 仅限 atk 类且非 drop' % k, d.get('type') == 'atk' and not drop, d)
        else:
            check('kinds.%s affix 和 drop 二选一' % k, drop != bool(d.get('affix')), d)
        if d.get('affix') and affix is not None:
            check('kinds.%s affix 在 affix_table' % k, d['affix'] in akeys, d['affix'])
        if 'cap' in d:
            check('kinds.%s cap 正整数' % k, _is_int(d['cap']) and d['cap'] > 0, d['cap'])
        if drop:
            check('kinds.%s 掉率单件封顶 ≤%d' % (k, SUIT_DROP_CAP), _is_int(d.get('cap')) and d['cap'] <= SUIT_DROP_CAP, d.get('cap'))
        check('kinds.%s 类型 drop 才是掉率' % k, drop == (d.get('type') == 'drop'), d)
    vbk = t.get('values_by_kind', {})
    if 'values_by_kind' in t:
        check('values_by_kind 是字典', isinstance(vbk, dict), type(vbk).__name__)
    if isinstance(kinds, dict) and isinstance(kinds.get('atk_element'), dict) and kinds['atk_element'].get('standalone') is True:
        check('atk_element 独立乘须在 values_by_kind 有独立排', isinstance(vbk, dict) and 'atk_element' in vbk, sorted(vbk) if isinstance(vbk, dict) else vbk)
    for k, vmap in (vbk.items() if isinstance(vbk, dict) else []):
        check('values_by_kind.%s 在 kinds 里' % k, isinstance(kinds, dict) and k in kinds, k)
        check('values_by_kind.%s 每个件数档都有' % k, isinstance(vmap, dict) and sorted(vmap) == sorted(str(x) for x in steps),
              sorted(vmap) if isinstance(vmap, dict) else vmap)
        allow4 = k in SUIT_ALLOW_DIGIT4_KINDS
        prev_k = None
        for st in steps if isinstance(steps, list) else []:
            v = vmap.get(str(st)) if isinstance(vmap, dict) else None
            ok = isinstance(v, list) and len(v) == 4 and all(_is_int(x) and x > 0 for x in v) and v == sorted(set(v))
            check('values_by_kind.%s[%s] 四阶正整数且严格递增' % (k, st), ok, v)
            if ok and not allow4:
                check('values_by_kind.%s[%s] 不出 4' % (k, st), all('4' not in str(x) for x in v), v)
            if ok and prev_k is not None:
                check('values_by_kind.%s[%s] 每阶严格大于上一档' % (k, st), all(a > b for a, b in zip(v, prev_k)), (v, prev_k))
            prev_k = v if ok else prev_k
    def _check_suit_entry(section: str, sid, e, allow_sig: bool) -> int:
        ok_sid = isinstance(sid, str) and sid.isascii() and sid.isdigit() and int(sid) > 0 and str(int(sid)) == sid
        check('%s.%s 号是标准正整数字符串（无前导零）' % (section, sid), ok_sid, sid)
        if ok_sid:
            if allow_sig:
                check('%s.%s 属于 2D 招牌套名单' % (section, sid), int(sid) in SUIT_SIGNATURES_2D, sid)
            else:
                check('%s.%s 不碰 2D 招牌套名单' % (section, sid), int(sid) not in SUIT_SIGNATURES_2D, sid)
        if not isinstance(e, dict):
            check('%s.%s 是字典' % (section, sid), False, e)
            return int(sid) if ok_sid else 0
        has_kind = 'kind' in e
        has_tiers = 'tiers' in e
        check('%s.%s 须且仅须写 kind 或 tiers 之一' % (section, sid), has_kind != has_tiers, sorted(e.keys()))
        cfg_reqs = []
        if has_kind:
            kd = kinds.get(e.get('kind'), None) if isinstance(kinds, dict) else None
            check('%s.%s kind 认识' % (section, sid), kd is not None, e.get('kind'))
            if kd and kd.get('needs_element'):
                check('%s.%s 带元素' % (section, sid), str(e.get('element', '')) != '' and (affix is None or e.get('element') in elems), e.get('element'))
        elif has_tiers:
            tmap = e.get('tiers')
            check('%s.%s tiers 是非空字典' % (section, sid), isinstance(tmap, dict) and bool(tmap), tmap)
            seen_kinds = set()
            atk_count = 0
            for rk, raw in (tmap.items() if isinstance(tmap, dict) else []):
                ok_rk = isinstance(rk, str) and rk.isascii() and rk.isdigit() and int(rk) >= 2 and str(int(rk)) == rk
                check('%s.%s.tiers.%s 档位是标准 ≥2 整数字符串（无前导零）' % (section, sid, rk), ok_rk, rk)
                if ok_rk:
                    cfg_reqs.append(int(rk))
                if isinstance(raw, dict):
                    specs = [raw]
                elif isinstance(raw, list) and len(raw) >= 1:
                    specs = raw
                else:
                    check('%s.%s.tiers.%s 是字典或非空字典列表' % (section, sid, rk), False, raw)
                    continue
                for idx_s, spec in enumerate(specs):
                    tag = '%s.%s.tiers.%s' % (section, sid, rk) if isinstance(raw, dict) else '%s.%s.tiers.%s[%d]' % (section, sid, rk, idx_s)
                    check('%s 是字典' % tag, isinstance(spec, dict), spec)
                    if not isinstance(spec, dict):
                        continue
                    kname = spec.get('kind')
                    kd = kinds.get(kname, None) if isinstance(kinds, dict) else None
                    check('%s kind 认识' % tag, kd is not None, kname)
                    if kd:
                        check('%s 同套不重复 kind' % tag, kname not in seen_kinds, kname)
                        seen_kinds.add(kname)
                        if kd.get('type') == 'atk':
                            atk_count += 1
                        if kd.get('needs_element'):
                            check('%s 带元素' % tag, str(spec.get('element', '')) != '' and (affix is None or spec.get('element') in elems), spec.get('element'))
            check('%s.%s tiers 同套至多一档攻类（守住通×1.20／同系×1.26）' % (section, sid), atk_count <= 1, atk_count)
        if suits_db is not None and ok_sid:
            i = int(sid)
            rec = suits_db[i] if 0 < i < len(suits_db) else None
            check('%s.%s 在 EquipSuits' % (section, sid), isinstance(rec, dict), sid)
            if isinstance(rec, dict):
                tiers = [b.get('requirePieces', 0) for b in rec.get('bonuses', [])]
                check('%s.%s 有多件档（单件套归 2E，不进模板）' % (section, sid), any(x >= 2 for x in tiers), tiers)
                if cfg_reqs:
                    check('%s.%s tiers 档位都在 EquipSuits 原档里' % (section, sid), all(r in tiers for r in cfg_reqs), (cfg_reqs, tiers))
                mem = suit_real_members(i)
                if mem is not None and i not in SUIT_EMPTY_LEGACY:
                    slots = {m[0] for m in mem}
                    need_slots = max(cfg_reqs) if cfg_reqs else (max(tiers) if tiers else 0)
                    check('%s.%s 有足够真实成员装备（部位数 ≥ 最高生效档，空套不算）' % (section, sid), need_slots > 0 and len(slots) >= need_slots, (need_slots, tiers, sorted(slots)))
        return int(sid) if ok_sid else 0

    suits = t.get('suits', {})
    check('suits 是字典', isinstance(suits, dict), type(suits).__name__)
    suits_int_ids = set()
    for sid, e in (suits.items() if isinstance(suits, dict) else []):
        i = _check_suit_entry('suits', sid, e, allow_sig=False)
        if i > 0:
            suits_int_ids.add(i)
    # T778（D340）：2D 十二套招牌套正式表（signatures）：覆盖全部 13 个 2D ID、与 suits 零重叠、全整数、红线与成员校验
    check('已移除旧过渡段 signature_interim', 'signature_interim' not in t, 'signature_interim')
    sig_map = t.get('signatures')
    check('signatures 是字典', isinstance(sig_map, dict), type(sig_map).__name__)
    sig_int_ids = set()
    for sid, e in (sig_map.items() if isinstance(sig_map, dict) else []):
        ok_sid = isinstance(sid, str) and sid.isascii() and sid.isdigit() and int(sid) > 0 and str(int(sid)) == sid
        check('signatures.%s 号是标准正整数字符串（无前导零）' % sid, ok_sid, sid)
        if ok_sid:
            sig_int_ids.add(int(sid))
            check('signatures.%s 属于 2D 招牌套名单' % sid, int(sid) in SUIT_SIGNATURES_2D, sid)
        check('signatures.%s 是字典' % sid, isinstance(e, dict), e)
        if not isinstance(e, dict):
            continue
        check('signatures.%s key 认识' % sid, e.get('key') in SUIT_SIG_KEYS, e.get('key'))
        check('signatures.%s name 非空' % sid, isinstance(e.get('name'), str) and bool(e.get('name', '').strip()), e.get('name'))
        tmap = e.get('tiers')
        dmap = e.get('desc')
        check('signatures.%s tiers 是非空字典' % sid, isinstance(tmap, dict) and bool(tmap), tmap)
        check('signatures.%s desc 是非空字典' % sid, isinstance(dmap, dict) and bool(dmap), dmap)
        cfg_reqs = []
        if isinstance(tmap, dict):
            for rk, cfg in tmap.items():
                ok_rk = isinstance(rk, str) and rk.isascii() and rk.isdigit() and int(rk) >= 2 and str(int(rk)) == rk
                check('signatures.%s.tiers.%s 档位是标准 ≥2 整数字符串（无前导零）' % (sid, rk), ok_rk, rk)
                if ok_rk:
                    cfg_reqs.append(int(rk))
                check('signatures.%s.tiers.%s 是非空字典' % (sid, rk), isinstance(cfg, dict) and bool(cfg), cfg)
                if isinstance(dmap, dict):
                    ds = dmap.get(rk)
                    check('signatures.%s.desc.%s 非空字符串' % (sid, rk), isinstance(ds, str) and bool(ds.strip()), ds)
                if not isinstance(cfg, dict):
                    continue
                for fk, fv in cfg.items():
                    if fk == 'atk_element':
                        check('signatures.%s.tiers.%s.atk_element 认识' % (sid, rk), isinstance(fv, str) and (affix is None or fv in elems), fv)
                    elif fk == 'skills':
                        check('signatures.%s.tiers.%s.skills 为正整数列表' % (sid, rk), isinstance(fv, list) and bool(fv) and all(_is_int(x) and x > 0 for x in fv), fv)
                    elif isinstance(fv, bool):
                        pass
                    else:
                        check('signatures.%s.tiers.%s.%s 为正整数（附则 E 无小数）' % (sid, rk, fk), _is_int(fv) and fv > 0, fv)
                if 'drop_plus' in cfg:
                    check('signatures.%s.tiers.%s 掉率 ≤%d' % (sid, rk, SUIT_DROP_CAP), _is_int(cfg['drop_plus']) and cfg['drop_plus'] <= SUIT_DROP_CAP, cfg['drop_plus'])
                if 'hrg' in cfg:
                    check('signatures.%s.tiers.%s 回复套 ≤5' % (sid, rk), _is_int(cfg['hrg']) and cfg['hrg'] <= 5, cfg['hrg'])
                if 'damage_reduction' in cfg:
                    check('signatures.%s.tiers.%s 守套减承伤 ≤15' % (sid, rk), _is_int(cfg['damage_reduction']) and cfg['damage_reduction'] <= 15, cfg['damage_reduction'])
        if isinstance(tmap, dict) and isinstance(dmap, dict):
            check('signatures.%s desc 与 tiers 档位键一致' % sid, set(dmap.keys()) == set(tmap.keys()), (sorted(dmap.keys()), sorted(tmap.keys())))
        if suits_db is not None and ok_sid:
            i = int(sid)
            rec = suits_db[i] if 0 < i < len(suits_db) else None
            check('signatures.%s 在 EquipSuits' % sid, isinstance(rec, dict), sid)
            if isinstance(rec, dict):
                tiers = [b.get('requirePieces', 0) for b in rec.get('bonuses', [])]
                check('signatures.%s 有多件档' % sid, any(x >= 2 for x in tiers), tiers)
                if cfg_reqs:
                    check('signatures.%s tiers 档位都在 EquipSuits 原档里' % sid, all(r in tiers for r in cfg_reqs), (cfg_reqs, tiers))
                mem = suit_real_members(i)
                if mem is not None:
                    slots = {m[0] for m in mem}
                    need_slots = max(cfg_reqs) if cfg_reqs else (max(tiers) if tiers else 0)
                    check('signatures.%s 有足够真实成员装备（部位数 ≥ 最高生效档）' % sid, need_slots > 0 and len(slots) >= need_slots, (need_slots, tiers, sorted(slots)))
    if isinstance(sig_map, dict):
        check('signatures 覆盖全部 13 个 2D 招牌套 ID', sig_int_ids == SUIT_SIGNATURES_2D, (sorted(sig_int_ids), sorted(SUIT_SIGNATURES_2D)))
        check('signatures 与 suits 零重叠', suits_int_ids.isdisjoint(sig_int_ids), sorted(suits_int_ids & sig_int_ids))
    return bad


def check_suit_template(_args) -> bool:
    suits_db = json.loads(EQUIP_SUITS_DB.read_text(encoding='utf-8')) if EQUIP_SUITS_DB.is_file() else None
    return _run_table('suit_template.json', lambda t: suit_template_rules(t, _load_opt('affix_table.json'), suits_db))


# ---- 单件套装拆归固定词条 suit_single_fixed.json（养成线二期 2E，T672；T717 D308 压线与双计去重；XTianqiSuitFixed 读）----
SUIT_SINGLE_CATS = ('combat', 'drop_money', 'empty')
SUIT_OPEN_ETYPES = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 13, 16, 17}
# 返修 R1（P3-1）：固有特效标题里的占位字样——xx、套名前后单独一个「新／旧」（如「凯旋 新」）；「新手护符」这类词内的字不算
SUIT_TITLE_PLACEHOLDER = re.compile(r'[xX]{2}|(^|\s)[新旧](\s|$)')
# T717（Kyo 12-05 D308）：单件掉率＋金钱合计上限、4 套双计去掉的技能、T672 R1＋T717 标题改名
SUIT_SINGLE_DROP_MONEY_CAP = 10
# T721（Kyo 12-06 D316 方案丙）：#135 黄金腰包固有特效重做为「黄金，黄金！」掉率、金钱各 +5%（原版 699／700 自身减益不要），不再按原记录推算；
# R2（P3-1）：同时锁定重做类别与效果，防止回退成 combat＋原版 699／700 时被放行
SUIT_SINGLE_REDESIGN = {135: ('drop_money', {'drop_plus': 5, 'money_plus': 5})}
SUIT_SINGLE_DEDUP_SKILLS = {3: [277], 215: [277, 281], 216: [351], 219: [4818]}
SUIT_SINGLE_TITLE_RENAMES = {
    32: '凯旋',
    80: '寻珍',
    135: '黄金，黄金！',
    192: '先声',
    193: '蓄势',
    213: '至臻收割',
    221: '执念',
}


def _expected_single_suit_effects(sid: int, category: str, rec: dict) -> dict:
    """按 T672＋T717（D308）＋T721（D316）口径由 EquipSuits 原记录推算 suit_single_fixed.json 期望 effects：
    重做套按 SUIT_SINGLE_REDESIGN 锁定目标效果；其余 combat／empty 与原版 1 件档精确相等；
    drop_money 去掉双计技能并压线至 drop_plus+money_plus≤10（两样都有各 5）。"""
    if sid in SUIT_SINGLE_REDESIGN:
        return dict(SUIT_SINGLE_REDESIGN[sid][1])
    eff = _extract_single_suit_effects(rec)
    if category != 'drop_money':
        return eff
    dedup = set(SUIT_SINGLE_DEDUP_SKILLS.get(sid, []))
    if dedup and 'skills' in eff:
        kept = [x for x in eff['skills'] if x not in dedup]
        if kept:
            eff['skills'] = kept
        else:
            eff.pop('skills', None)
    d0 = eff.get('drop_plus', 0)
    m0 = eff.get('money_plus', 0)
    if d0 > 0 and m0 > 0:
        eff['drop_plus'] = SUIT_SINGLE_DROP_MONEY_CAP // 2
        eff['money_plus'] = SUIT_SINGLE_DROP_MONEY_CAP // 2
    elif d0 > 0:
        eff['drop_plus'] = min(int(d0), SUIT_SINGLE_DROP_MONEY_CAP)
        eff.pop('money_plus', None)
    elif m0 > 0:
        eff['money_plus'] = min(int(m0), SUIT_SINGLE_DROP_MONEY_CAP)
        eff.pop('drop_plus', None)
    return eff


def _extract_single_suit_effects(rec: dict) -> dict:
    """从 EquipSuits 原记录的 1 件档精确提取固有特效汇总，供与 suit_single_fixed.json 拆前拆后总额一致性核对。"""
    st_list, sr_list, sk_list = [], [], []
    b_plus, b_rate = [0.0, 0.0, 0.0], [1.0, 1.0, 1.0]
    p_plus, p_rate = [0.0] * 8, [1.0] * 8
    x_plus, x_rate = [0.0] * 10, [1.0] * 10
    s_plus, s_rate = [0.0] * 10, [1.0] * 10
    for b in rec.get('bonuses', []):
        if int(b.get('requirePieces', 1)) > 1:
            continue
        for st in b.get('states', []):
            if int(st) not in st_list:
                st_list.append(int(st))
        for sr in b.get('statesResist', []):
            if int(sr) not in sr_list:
                sr_list.append(int(sr))
        for sk in b.get('skills', []):
            if int(sk) not in sk_list:
                sk_list.append(int(sk))
        for j in range(3):
            b_plus[j] += float(b.get('bResultPlus', [0, 0, 0])[j])
            b_rate[j] *= float(b.get('bResultRate', [1, 1, 1])[j])
        for j in range(8):
            p_plus[j] += float(b.get('paramPlus', [0] * 8)[j])
            p_rate[j] *= float(b.get('paramRate', [1] * 8)[j])
        for j in range(10):
            x_plus[j] += float(b.get('xparamPlus', [0] * 10)[j])
            x_rate[j] *= float(b.get('xparamRate', [1] * 10)[j])
            s_plus[j] += float(b.get('sparamPlus', [0] * 10)[j])
            s_rate[j] *= float(b.get('sparamRate', [1] * 10)[j])
    def _n(v):
        fv = float(v)
        return int(round(fv)) if abs(fv - round(fv)) < 1e-9 else fv
    eff = {}
    if st_list:
        eff['states'] = st_list
    if sr_list:
        eff['states_resist'] = sr_list
    if sk_list:
        eff['skills'] = sk_list
    if abs(b_plus[0]) > 1e-9:
        eff['exp_plus'] = _n(b_plus[0])
    if abs(b_plus[1]) > 1e-9:
        eff['money_plus'] = _n(b_plus[1])
    if abs(b_plus[2]) > 1e-9:
        eff['drop_plus'] = _n(b_plus[2])
    if any(abs(v - 1.0) > 1e-9 for v in b_rate):
        eff['bresult_rate'] = [_n(v) for v in b_rate]
    if any(abs(v) > 1e-9 for v in p_plus):
        eff['param_plus'] = [_n(v) for v in p_plus]
    if any(abs(v - 1.0) > 1e-9 for v in p_rate):
        eff['param_rate'] = [_n(v) for v in p_rate]
    if any(abs(v) > 1e-9 for v in x_plus):
        eff['xparam_plus'] = [_n(v) for v in x_plus]
    if any(abs(v - 1.0) > 1e-9 for v in x_rate):
        eff['xparam_rate'] = [_n(v) for v in x_rate]
    if any(abs(v) > 1e-9 for v in s_plus):
        eff['sparam_plus'] = [_n(v) for v in s_plus]
    if any(abs(v - 1.0) > 1e-9 for v in s_rate):
        eff['sparam_rate'] = [_n(v) for v in s_rate]
    return eff


def suit_single_fixed_rules(t: dict, suits_db: list = None, suit_tpl: dict = None) -> list:
    """2E 单件套拆归固定词条表校验（T672＋T717 D308）：表头齐全；suits 标准正整数键、不与 suit_template 或 2D 招牌冲突；
    每套 category 合法、ledger_bucket == 'equip'、members 非空且栏位标记与 13 栏一致；
    drop_money 34 套掉率＋金钱合计 ≤10（整数、两样都有各 5），#3/#215/#216/#219 去掉双计技能 277/281/351/4818；
    给了 EquipSuits.json 时，核对全库纯单件套（有成员 49 套＋0 成员 42 套）一套不少、一套不多，
    combat／empty 与原版 1 件档精确一致，drop_money 与 D308 压线去重目标一致。"""
    bad, check = _checker()
    for h in ('version', 'source'):
        check('表头 ' + h, str(t.get(h, '')) != '')
    suits = t.get('suits', {})
    check('suits 是非空字典', isinstance(suits, dict) and bool(suits), type(suits).__name__)
    empty_ids = t.get('empty_single_ids', [])
    check('empty_single_ids 是严格递增正整数列表',
          isinstance(empty_ids, list) and all(_is_int(x) and x > 0 for x in empty_ids) and empty_ids == sorted(set(empty_ids)),
          empty_ids)
    tpl_suits = set((suit_tpl or {}).get('suits', {}).keys())
    seen_sids = set()
    for sid, e in (suits.items() if isinstance(suits, dict) else []):
        ok_sid = isinstance(sid, str) and sid.isascii() and sid.isdigit() and int(sid) > 0 and str(int(sid)) == sid
        check('suits.%s 号是标准正整数字符串（无前导零）' % sid, ok_sid, sid)
        if not isinstance(e, dict):
            check('suits.%s 是字典' % sid, False, e)
            continue
        if ok_sid:
            iv = int(sid)
            seen_sids.add(iv)
            check('suits.%s 不与 suit_template 冲突' % sid, sid not in tpl_suits, sid)
            check('suits.%s 不碰 2D 招牌套名单' % sid, iv not in SUIT_SIGNATURES_2D, sid)
            if isinstance(empty_ids, list):
                check('suits.%s 不在 empty_single_ids 里' % sid, iv not in empty_ids, sid)
        check('suits.%s category 合法' % sid, e.get('category') in SUIT_SINGLE_CATS, e.get('category'))
        if ok_sid and int(sid) in SUIT_SINGLE_REDESIGN:
            want_cat, want_eff_r = SUIT_SINGLE_REDESIGN[int(sid)]
            check('suits.%s 重做类别须为 %s' % (sid, want_cat), e.get('category') == want_cat, e.get('category'))
            check('suits.%s 重做 effects 须与 D316 目标一致' % sid, e.get('effects') == want_eff_r, (e.get('effects'), want_eff_r))
        check('suits.%s open 是布尔' % sid, isinstance(e.get('open'), bool), e.get('open'))
        check('suits.%s ledger_bucket 为 equip' % sid, e.get('ledger_bucket') == 'equip', e.get('ledger_bucket'))
        mems = e.get('members', [])
        check('suits.%s members 非空列表' % sid, isinstance(mems, list) and bool(mems), mems)
        any_open = False
        for idx_m, m in enumerate(mems if isinstance(mems, list) else []):
            ok_m = isinstance(m, dict) and m.get('kind') in ('weapon', 'armor') and _is_int(m.get('id')) and m['id'] > 0 and _is_int(m.get('etype')) and isinstance(m.get('open'), bool)
            check('suits.%s.members[%d] 字段合法' % (sid, idx_m), ok_m, m)
            if ok_m:
                want_open = (m['kind'] == 'weapon') or (m['etype'] in SUIT_OPEN_ETYPES)
                check('suits.%s.members[%d] open 与天启 13 栏一致' % (sid, idx_m), m['open'] == want_open, (m['open'], want_open))
                any_open = any_open or m['open']
        if isinstance(mems, list) and mems and isinstance(e.get('open'), bool):
            check('suits.%s open 等于成员可穿并集' % sid, e['open'] == any_open, (e['open'], any_open))
        eff = e.get('effects', None)
        check('suits.%s effects 是字典' % sid, isinstance(eff, dict), eff)
        if isinstance(eff, dict) and e.get('category') == 'drop_money':
            dp = eff.get('drop_plus', 0)
            mp = eff.get('money_plus', 0)
            ok_int = (_is_int(dp) and dp >= 0) and (_is_int(mp) and mp >= 0)
            check('suits.%s 掉率与金钱为非负整数' % sid, ok_int, (dp, mp))
            if ok_int:
                check('suits.%s 单件掉率＋金钱合计 ≤%d（D308 压线）' % (sid, SUIT_SINGLE_DROP_MONEY_CAP),
                      0 < dp + mp <= SUIT_SINGLE_DROP_MONEY_CAP, (dp, mp))
            if ok_sid and int(sid) in SUIT_SINGLE_DEDUP_SKILLS:
                rem = set(eff.get('skills', [])) & set(SUIT_SINGLE_DEDUP_SKILLS[int(sid)])
                check('suits.%s 双计技能已去掉（D308 去重）' % sid, not rem, sorted(rem))
        if 'display_name' in e:
            check('suits.%s display_name 是非空字符串' % sid, isinstance(e['display_name'], str) and e['display_name'].strip() != '', e['display_name'])
        if ok_sid and int(sid) in SUIT_SINGLE_TITLE_RENAMES:
            want_dn = SUIT_SINGLE_TITLE_RENAMES[int(sid)]
            check('suits.%s 标题改名已落 display_name=%s' % (sid, want_dn), e.get('display_name') == want_dn, e.get('display_name'))
        title = e.get('display_name') or e.get('name', '')
        check('suits.%s 玩家看到的标题没有占位字样（xx／单独的新、旧）' % sid,
              isinstance(title, str) and not SUIT_TITLE_PLACEHOLDER.search(title), title)
        if suits_db is not None and ok_sid:
            iv = int(sid)
            rec = suits_db[iv] if 0 < iv < len(suits_db) else None
            check('suits.%s 在 EquipSuits' % sid, isinstance(rec, dict), sid)
            if isinstance(rec, dict):
                reqs = sorted({int(b.get('requirePieces', 0)) for b in rec.get('bonuses', [])})
                check('suits.%s 是纯单件套（最高档 ≤1）' % sid, bool(reqs) and reqs[-1] <= 1, reqs)
                want_eff = _expected_single_suit_effects(iv, e.get('category', ''), rec)
                msg = 'suits.%s effects 符合 D308 压线与双计去重' if e.get('category') == 'drop_money' else 'suits.%s effects 与 EquipSuits 原版总额一致（额不变）'
                check(msg % sid, eff == want_eff, (eff, want_eff))
                rmem = suit_real_members(iv)
                if rmem is not None:
                    got_ids = sorted(int(m['id']) for m in mems if isinstance(m, dict) and _is_int(m.get('id')))
                    want_ids = sorted(int(x[1]) for x in rmem)
                    check('suits.%s members 与库内装备一致' % sid, got_ids == want_ids, (got_ids, want_ids))
    if suits_db is not None and isinstance(suits, dict) and isinstance(empty_ids, list):
        want_mem, want_empty = set(), set()
        for i, rec in enumerate(suits_db):
            if not isinstance(rec, dict):
                continue
            reqs = sorted({int(b.get('requirePieces', 0)) for b in rec.get('bonuses', [])})
            if not reqs or reqs[-1] > 1:
                continue
            rmem = suit_real_members(i)
            if rmem:
                want_mem.add(i)
            elif rmem is not None:
                want_empty.add(i)
        if want_mem or want_empty:
            check('全库有成员纯单件套全部收录（不漏不多）', seen_sids == want_mem, (sorted(seen_sids - want_mem), sorted(want_mem - seen_sids)))
            check('全库 0 成员空单件套全部收录（不漏不多）', set(empty_ids) == want_empty, (sorted(set(empty_ids) - want_empty), sorted(want_empty - set(empty_ids))))
    return bad


def check_suit_single_fixed(_args) -> bool:
    suits_db = json.loads(EQUIP_SUITS_DB.read_text(encoding='utf-8')) if EQUIP_SUITS_DB.is_file() else None
    return _run_table('suit_single_fixed.json', lambda t: suit_single_fixed_rules(t, suits_db, _load_opt('suit_template.json')))


# ---- 符文之语核心表 runewords.json（养成线二期 2K，T675；XTianqiRunewords 读）----
RUNEWORDS_DB = PROJECT / 'modes' / 'xiyou' / 'generated' / 'db' / 'Runewords.json'
RUNEWORD_SLOTS = ('weapon', 'armor')
RUNEWORD_MODES = ('damage', 'heal', 'shield', 'guard', 'debuff', 'none')


def runewords_rules(t: dict, rw_db: list = None) -> list:
    """36 条分三档（每档 12 条，3/5/6 颗，6/16/26 层起）；全表整数（附则 E）；
    符石号段合法；每条 id/name/signature 唯一、slot 为 weapon/armor、materials 长度等于该档颗数且皆在符石/神文号段；
    同槽位配方无重复、无前缀/尾缀碰撞；stat_kind 认识、none 对应 pct==0 其余 pct>0 且 ≤35；
    若给出 Runewords.json 则核 id 在原表且名字命中。"""
    bad, check = _checker()
    check('max_active_per_actor == 1', _is_int(t.get('max_active_per_actor')) and t.get('max_active_per_actor') == 1, t.get('max_active_per_actor'))
    rng = t.get('stone_item_range')
    check('stone_item_range 为合法整数对 [lo, hi]', isinstance(rng, list) and len(rng) == 2 and all(_is_int(x) for x in rng) and 0 < rng[0] <= rng[1], rng)
    ets = t.get('armor_etypes')
    check('armor_etypes 非空正整数表', isinstance(ets, list) and len(ets) > 0 and all(_is_int(x) and x > 0 for x in ets), ets)
    tiers = t.get('tiers')
    check('tiers 有 1/2/3 三档', isinstance(tiers, dict) and set(tiers.keys()) == {'1', '2', '3'}, list(tiers.keys()) if isinstance(tiers, dict) else tiers)
    tier_stones = {}
    if isinstance(tiers, dict):
        prev_st, prev_fl = 0, 0
        for tk in ('1', '2', '3'):
            row = tiers.get(tk)
            if not isinstance(row, dict):
                continue
            st, fl = row.get('stones'), row.get('unlock_floor')
            check(f'tiers.{tk}.stones 正整数递增', _is_int(st) and st > prev_st and st <= 6, st)
            check(f'tiers.{tk}.unlock_floor 正整数递增', _is_int(fl) and fl > prev_fl, fl)
            if _is_int(st):
                tier_stones[int(tk)] = st
                prev_st = st
            if _is_int(fl):
                prev_fl = fl
    skinds = t.get('stat_kinds')
    check('stat_kinds 为非空字典且含 none', isinstance(skinds, dict) and 'none' in skinds, list(skinds.keys()) if isinstance(skinds, dict) else skinds)
    if isinstance(skinds, dict):
        for sk, kd in skinds.items():
            check(f'stat_kinds.{sk} mode 合法', isinstance(kd, dict) and kd.get('mode') in RUNEWORD_MODES, kd)
    recs = t.get('recipes')
    check('recipes 恰好 36 条', isinstance(recs, list) and len(recs) == 36, len(recs) if isinstance(recs, list) else recs)
    if not isinstance(recs, list):
        return bad
    db_by_id = {r['id']: r for r in rw_db if isinstance(r, dict) and 'id' in r} if isinstance(rw_db, list) else None
    seen_id, seen_nm, seen_sig = set(), set(), set()
    tier_cnt = {1: 0, 2: 0, 3: 0}
    by_slot = {'weapon': [], 'armor': []}
    for i, r in enumerate(recs):
        p = f'recipes[{i}]'
        if not isinstance(r, dict):
            bad.append(f'{p}: 不是字典')
            continue
        rid, nm, tr, sl = r.get('id'), r.get('name'), r.get('tier'), r.get('slot')
        sk, pct, sig, mats = r.get('stat_kind'), r.get('pct'), r.get('signature'), r.get('materials')
        check(f'{p}.id 唯一正整数', _is_int(rid) and rid > 0 and rid not in seen_id, rid)
        if _is_int(rid):
            seen_id.add(rid)
        check(f'{p}.name 唯一非空串', isinstance(nm, str) and nm != '' and nm not in seen_nm, nm)
        if isinstance(nm, str):
            seen_nm.add(nm)
        check(f'{p}.signature 唯一非空串', isinstance(sig, str) and sig != '' and sig not in seen_sig, sig)
        if isinstance(sig, str):
            seen_sig.add(sig)
        check(f'{p}.signature_name 非空串', isinstance(r.get('signature_name'), str) and r.get('signature_name') != '', r.get('signature_name'))
        check(f'{p}.signature_desc 非空串', isinstance(r.get('signature_desc'), str) and r.get('signature_desc') != '', r.get('signature_desc'))
        check(f'{p}.tier 为 1/2/3', _is_int(tr) and tr in (1, 2, 3), tr)
        if _is_int(tr) and tr in tier_cnt:
            tier_cnt[tr] += 1
        check(f'{p}.slot 为 weapon/armor', sl in RUNEWORD_SLOTS, sl)
        check(f'{p}.stat_kind 认识', isinstance(skinds, dict) and sk in skinds, sk)
        check(f'{p}.pct 整数且在合法范围', _is_int(pct) and ((sk == 'none' and pct == 0) or (sk != 'none' and 1 <= pct <= 35)), (sk, pct))
        check(f'{p}.team_unique 布尔', isinstance(r.get('team_unique'), bool), r.get('team_unique'))
        want_len = tier_stones.get(tr, -1)
        check(f'{p}.materials 长度对齐档位且全在符石/神文号段(280~314)', isinstance(mats, list) and len(mats) == want_len and all(_is_int(m) and 280 <= m <= 314 for m in mats), mats)
        if sl in by_slot and isinstance(mats, list):
            by_slot[sl].append((rid, nm, mats))
        if db_by_id is not None and _is_int(rid):
            orig = db_by_id.get(rid)
            check(f'{p}.id={rid} 在 Runewords.json 且名字匹配', isinstance(orig, dict) and isinstance(nm, str) and nm in str(orig.get('name', '')), orig.get('name') if isinstance(orig, dict) else None)
    for tk in (1, 2, 3):
        check(f'第 {tk} 档恰好 12 条', tier_cnt[tk] == 12, tier_cnt[tk])
    for sl, arr in by_slot.items():
        for a_i in range(len(arr)):
            for b_i in range(a_i + 1, len(arr)):
                r1, n1, m1 = arr[a_i]
                r2, n2, m2 = arr[b_i]
                check(f'{sl} 配方 {r1}({n1}) 与 {r2}({n2}) 不重复', m1 != m2, (m1, m2))
                if len(m1) < len(m2):
                    check(f'{sl} 配方 {r1}({n1}) 不为 {r2}({n2}) 前缀/尾缀', m2[:len(m1)] != m1 and m2[-len(m1):] != m1, (m1, m2))
                elif len(m2) < len(m1):
                    check(f'{sl} 配方 {r2}({n2}) 不为 {r1}({n1}) 前缀/尾缀', m1[:len(m2)] != m2 and m1[-len(m2):] != m2, (m2, m1))
    return bad


def check_runewords(_args) -> bool:
    rw_db = json.loads(RUNEWORDS_DB.read_text(encoding='utf-8')) if RUNEWORDS_DB.is_file() else None
    return _run_table('runewords.json', lambda t: runewords_rules(t, rw_db))


ACTOR_NOTES_FORBIDDEN = re.compile(
    r'[0-9%×*]|测试角色|定制角色|特殊角色|图像已接入|繁星版|纳西妲版本|高爆版|隐藏加成'
    r'|候选池|图鉴|玩法'
    r'|(?<![A-Za-z])(?:TP|MP|HP)(?![A-Za-z])'
)
ACTOR_NOTES_STORY_META = re.compile(r'暂未(?:被)?编入天启篇|(?:角色|人物|战斗)模板')
ACTOR_NOTES_TRAIT_META = re.compile(r'收藏|模板|编入|暂未')
# 特点行额外禁「倍」（防倍伤／倍增／双倍等倍率说法）；故事行保留 Kyo 审定样稿 127 小铃兰「九倍的温柔与坚强」
ACTOR_NOTES_TRAIT_FORBIDDEN = re.compile(r'倍')
ACTOR_NOTES_HIDDEN = {141, 157, 160, 161, 166}  # 同 core/imported_balance.gd（146 苍龙、152 徐凤年已解放）


def actor_notes_rules(table: dict, actors_db=None, actor_names=None) -> list:
    """actor_notes.json（T556，天启篇人物图鉴全员备注，Kyo 11-27 事项 84 定稿）：
    两行无前缀（story 一两句故事＋trait 角色定位与特点），禁止内部数值、编号与出戏元词；
    转换产物 Actors.json 在时核对全部 163 位天启篇图鉴可见角色齐全且名字一致。"""
    bad = []
    def check(label, ok, val=None):
        if not ok:
            bad.append((label, val))
    check('version 是 1', table.get('version') == 1, table.get('version'))
    actors = table.get('actors')
    check('actors 是非空字典', isinstance(actors, dict) and len(actors) > 0, type(actors).__name__)
    if not isinstance(actors, dict):
        return bad
    check('天启篇可见角色共 163 人', len(actors) == 163, len(actors))
    for k, row in actors.items():
        check('键 %s 是正整数字符串' % k, isinstance(k, str) and k.isdigit() and int(k) > 0, k)
        if not isinstance(row, dict):
            check('actors.%s 是字典' % k, False, type(row).__name__)
            continue
        nm = row.get('name')
        check('actors.%s.name 非空字符串' % k, isinstance(nm, str) and nm.strip() != '', nm)
        for fld in ('story', 'trait'):
            txt = row.get(fld)
            ok_str = isinstance(txt, str) and txt.strip() != '' and txt == txt.strip()
            check('actors.%s.%s 非空无首尾空白' % (k, fld), ok_str, txt)
            if not ok_str:
                continue
            check('actors.%s.%s 不含换行' % (k, fld), '\n' not in txt and '\r' not in txt, txt)
            check('actors.%s.%s 长度在 15～65 字内' % (k, fld), 15 <= len(txt) <= 65, len(txt))
            check('actors.%s.%s 以中文句号结尾' % (k, fld), txt.endswith('。'), txt[-4:])
            meta = ACTOR_NOTES_STORY_META if fld == 'story' else ACTOR_NOTES_TRAIT_META
            m = ACTOR_NOTES_FORBIDDEN.search(txt) or meta.search(txt)
            check('actors.%s.%s 不含内部数值编号与禁用词' % (k, fld), m is None, m.group(0) if m else None)
            if fld == 'trait':
                m2 = ACTOR_NOTES_TRAIT_FORBIDDEN.search(txt)
                check('actors.%s.trait 不含倍率词「倍」' % k, m2 is None, m2.group(0) if m2 else None)
    names = actor_names or {}
    for sid, name in names.items():
        check('actors.%s 名字与天启篇命名表一致' % sid,
              isinstance(actors.get(sid), dict) and actors[sid].get('name') == name, name)
    if isinstance(actors_db, list):
        want = {}
        for rec in actors_db:
            if isinstance(rec, dict) and rec.get('name') and int(rec.get('id', 0)) not in ACTOR_NOTES_HIDDEN:
                want[str(int(rec['id']))] = str(rec['name'])
        want['180'] = '五条悟'  # 天启篇动态注册（core/gojo.gd）
        for sid in want.keys() & names.keys():
            want[sid] = names[sid]
        missing = sorted(set(want) - set(actors), key=int)
        extra = sorted(set(actors) - set(want), key=lambda x: int(x) if x.isdigit() else 999999)
        check('覆盖全部天启篇图鉴可见角色', not missing, missing[:10])
        check('无多余未知角色号', not extra, extra[:10])
        for sid, wname in want.items():
            if sid in actors and isinstance(actors[sid], dict):
                check('actors.%s 名字与数据库一致' % sid, actors[sid].get('name') == wname,
                      (actors[sid].get('name'), wname))
    return bad


def check_actor_notes(_args) -> bool:
    actors_path = PROJECT / 'modes' / 'xiyou' / 'generated' / 'db' / 'Actors.json'
    actors_db = json.loads(actors_path.read_text(encoding='utf-8')) if actors_path.is_file() else None
    names = _load_opt('actor_names.json').get('names', {})
    return _run_table('actor_notes.json', lambda t: actor_notes_rules(t, actors_db, names))


def actor_names_rules(table: dict) -> list:
    bad = []
    names = table.get('names')
    if not isinstance(names, dict) or len(names) != 57:
        return [('names 应有 57 个人物新名', type(names).__name__)]
    if any(not k.isdecimal() or int(k) < 1 or not isinstance(v, str) or not v.strip() for k, v in names.items()):
        return [('names 须为角色号到非空文字的表', names)]
    saved = table.get('saved_names')
    if not isinstance(saved, dict) or saved.keys() != names.keys() or any(
        not isinstance(row, list) or not row or any(not isinstance(v, str) or not v for v in row)
        for row in saved.values()
    ):
        bad.append(('saved_names 须逐角色列出可识别的旧名', None))

    def check_pairs(label, pairs):
        if not isinstance(pairs, list):
            bad.append((label + ' 须为替换数组', pairs))
            return
        for pair in pairs:
            if not isinstance(pair, list) or len(pair) != 2 or any(not isinstance(x, str) or not x for x in pair):
                bad.append((label + ' 须为 [原文字, 新文字]', pair))
                continue
            if any(ref not in names for ref in re.findall(r'\{([^{}]+)\}', pair[1])):
                bad.append((label + ' 引用了不存在的角色', pair))

    for section in ('tables', 'advance', 'wardrobe'):
        rows = table.get(section)
        if not isinstance(rows, dict) or not rows:
            bad.append((section + ' 须为非空字典', rows))
            continue
        for key, row in rows.items():
            if section == 'advance':
                check_pairs(key, row)
                continue
            if not isinstance(row, dict) or not row:
                bad.append((section + '.' + key + ' 须为非空字典', row))
                continue
            for path, pairs in row.items():
                check_pairs(key + '/' + path, pairs)
    return bad


# T562：skill_rework.json 写的是天启篇卡面字面文字，不过 actor_names.json；别的车道合进来时容易把原名带回（T528 合并带回「超级贝吉特」）。
ACTOR_NAMES_REWORK_HOMOGRAPHS = ('黄泉路见',)  # 81 申公豹「道友请上路」的效果名，与 169 黄泉无关


def actor_names_leftover_rules(table: dict, rework) -> list:
    """skill_rework.json 里玩家可见的字段（跳过 _ 开头的注释键与 note_* 正则）不应再出现已改名角色的原名。
    单字原名（74 陈）太容易误伤，只在两种结构里查：本角色的技能（skills.*.actor 是它）里任何可见文字，和「觉醒／进阶／羁绊:名」这类标签。
    note_add 是要加进备注的字面文字，只查其中 <pos … text=… size=…> 的展示文字，内部标签照旧跳过（T562 P3-1）。"""
    if not isinstance(rework, dict):
        return []
    saved = table.get('saved_names') or {}
    olds = sorted({o for row in saved.values() if isinstance(row, list)
                   for o in row if isinstance(o, str) and len(o) >= 2}, key=len, reverse=True)
    singles = {str(aid): o for aid, row in saved.items() if isinstance(row, list)
               for o in row if isinstance(o, str) and len(o) == 1}
    if not olds and not singles:
        return []
    pat = re.compile('|'.join(map(re.escape, olds))) if olds else None
    tag_pat = re.compile('(?:觉醒|进阶|羁绊)\\s*[:：·]\\s*(%s)' % '|'.join(map(re.escape, singles.values()))) if singles else None
    pos_pat = re.compile(r'<pos=\S+\s+text=([\s\S]*?)\s+size=')
    bad = []

    def check(text, raw, path, owner):
        for h in ACTOR_NAMES_REWORK_HOMOGRAPHS:
            text = text.replace(h, '')
        m = pat.search(text) if pat else None
        if m is None and tag_pat:
            m = tag_pat.search(text)
            if m:
                bad.append(('skill_rework%s 仍写原名「%s」（天启篇改名 D294，改成 actor_names.json 的新名）' % (path, m.group(1)), raw[:60]))
                return
        if m is None and owner in singles and singles[owner] in text:
            bad.append(('skill_rework%s 仍写原名「%s」（天启篇改名 D294，改成 actor_names.json 的新名）' % (path, singles[owner]), raw[:60]))
            return
        if m:
            bad.append(('skill_rework%s 仍写原名「%s」（天启篇改名 D294，改成 actor_names.json 的新名）' % (path, m.group(0)), raw[:60]))

    def walk(x, path, owner):
        if isinstance(x, str):
            check(x, x, path, owner)
        elif isinstance(x, list):
            for i, v in enumerate(x):
                walk(v, '%s/%d' % (path, i), owner)
        elif isinstance(x, dict):
            if 'actor' in x and not isinstance(x.get('actor'), (dict, list)):
                owner = str(x.get('actor'))
            for k, v in x.items():
                k = str(k)
                if k == 'note_add' and isinstance(v, str):
                    for pm in pos_pat.finditer(v):
                        check(pm.group(1), v, '%s/%s' % (path, k), owner)
                elif not k.startswith('_') and not k.startswith('note_'):
                    walk(v, '%s/%s' % (path, k), owner)

    walk(rework, '', '')
    return bad


_SKILL_OVR_DB_CACHE = {}


def _skill_ovr_load_db(db_dir: Path | None):
    """按需加载 Skills.json、Enemies.json 与 enemy_line.json 认档规则（云端无生成库时返回 None）。"""
    d = db_dir or DB_DIR
    key = str(d)
    if key in _SKILL_OVR_DB_CACHE:
        return _SKILL_OVR_DB_CACHE[key]
    sk_p, en_p = d / 'Skills.json', d / 'Enemies.json'
    skills = json.loads(sk_p.read_text(encoding='utf-8')) if sk_p.is_file() else None
    enemies = json.loads(en_p.read_text(encoding='utf-8')) if en_p.is_file() else None
    el_p = DATA_DIR / 'enemy_line.json'
    el = json.loads(el_p.read_text(encoding='utf-8')) if el_p.is_file() else None
    _SKILL_OVR_DB_CACHE[key] = (skills, enemies, el)
    return _SKILL_OVR_DB_CACHE[key]


def _enemy_tier_from_name(name: str, el: dict | None) -> str:
    """按 enemy_line.json prefixes/priority 认档（与 XTianqiEnemyLine.tier_of_name 同口径）。"""
    if not isinstance(el, dict):
        return ''
    pre = el.get('prefixes') or {}
    pri = el.get('priority') or []
    best = ''
    for tag in re.findall(r'【([^】]+)】', name):
        t = pre.get(tag)
        if not t:
            continue
        if not best or (t in pri and best in pri and pri.index(t) < pri.index(best)):
            best = t
    return best or 'minion'


def skill_overrides_pending_field_counts(table: dict) -> tuple:
    """统计 skill_overrides.json 中带 pending_fields 的行数及各字段条数：(行数, {字段名: 条数})。"""
    row_cnt = 0
    by_field = {}
    for buckets in (table.get('by_enemy') or {}, table.get('by_battle_grade') or {}, {'': table.get('default') or {}}):
        for rows in buckets.values():
            if isinstance(rows, dict):
                for row in rows.values():
                    if isinstance(row, dict) and isinstance(row.get('pending_fields'), list) and row['pending_fields']:
                        row_cnt += 1
                        for f in row['pending_fields']:
                            by_field[f] = by_field.get(f, 0) + 1
    return row_cnt, by_field


def skill_overrides_rules(table: dict, db_dir: Path | None = None) -> list:
    """E3 影子表字段和查找键。战斗层的判档与生效守卫由 E1/T993 接线。"""
    bad, check = _checker()
    top_allow = {
        'version', 'mode', 'scope', 'fallback', 'source', 'schema_doc', 'action_overrides',
        'by_enemy', 'by_battle_grade', 'default', 'review_reasons', 'review_queue',
        'special_cases', 'gojo_trials', 'summon_samples',
    }
    extra_top = set(table) - top_allow
    check('top_keys', not extra_top, '顶层存在未知字段：%s' % sorted(extra_top))
    check('version', type(table.get('version')) is int and table['version'] == 1, '须为 1')
    check('mode', table.get('mode') == 'shadow', 'E3 只认影子')
    check('scope', table.get('scope') == {
        'mode': 'tianqi', 'guard': 'XTianqi.active', 'caster': 'enemy',
    }, '须为启封敌方')
    check('fallback', table.get('fallback') == {
        'on_miss': 'warn_and_keep_original', 'on_pending': 'review_and_keep_original',
    }, '缺行和待判须保留原式')

    sdoc = table.get('schema_doc')
    pf_rule_text = 'pending_fields 里列的字段沿用原招，其余字段照常生效，并计数'
    check('schema_doc', isinstance(sdoc, dict)
          and isinstance(sdoc.get('summary'), str) and bool(sdoc['summary'].strip())
          and isinstance(sdoc.get('lookup_order'), list) and len(sdoc['lookup_order']) == 3
          and sdoc.get('pending_fields_rule') == pf_rule_text
          and isinstance(sdoc.get('fields'), dict) and pf_rule_text in str(sdoc['fields'].get('pending_fields', ''))
          and isinstance(sdoc.get('minimal_example'), dict) and bool(sdoc['minimal_example']),
          '表头须含完整 schema_doc 字段说明、pending_fields 统一读法与最小例子（T994/T993 对齐）')

    skills_db, enemies_db, el_tbl = _skill_ovr_load_db(db_dir)
    default = table['default']
    check('default.1', default.get('1', {}).get('role') == 'attack', '普攻缺失')
    grades = {'minion', 'uncommon', 'rare', 'elite', 'boss', 'unseen', 'abyss',
              'guardian', 'outer_boss', 'horseman'}
    power = {'attack': 100, 'minor': 150, 'major': 250, 'finisher': 400}

    # 白名单键集合（防止字段名拼错或回流已废除的 needs_base_line）
    row_allow = {
        'kind', 'role', 'stat', 'power_pct', 'target', 'side_effects', 'telegraph', 'segments',
        'modifier', 'hp', 'heal', 'resource', 'removed_formula_inputs', 'decision_ref',
        'design_change', 'live_tianqi_ref', 'resolution_note', 'guardian_floor', 'focus_ref',
        'tuning_status', 'tuning_note', 'enrage_warning', 'reason', 'pending_fields', 'cost_override',
    }
    tgt_allow = {'scope', 'mode', 'group_pct', 'random_can_repeat', 'seq_enemies_as',
                 'mixed_tail_scope', 'mixed_tail_once_per_cast'}
    seg_allow = {'mode', 'count', 'conditional_extra_segments'}
    ces_allow = {'condition', 'state_id', 'extra_count', 'max_total_count', 'cap_basis', 'per_segment_basis'}
    ces_cond_allow = {'target_has_state', 'target_agi_lt_user'}
    side_allow = {'preserve_original', 'lifesteal_cap', 'dot', 'resource_drain',
                  'resource_drain_review', 'instant_death_review', 'strip_seq_fixed_hp', 'ignore_change_to'}
    hp_direct_allow = {'basis', 'rate_pct', 'scope', 'once_per_cast'}
    hp_mech_allow = {'basis', 'rate_pct', 'cap_per_target_cast_pct', 'nonlethal', 'route'}
    cost_allow = {'mp', 'tp'}
    pf_allow = {'power_pct', 'heal.pct', 'side_effects.lifesteal_cap.pct'}

    # T994 实测核定的 8 个自伤重定向招白名单（非白名单招不得乱标 seq_enemies_as）
    seq_enemies_exact = {
        '263': 'actors', '3967': 'actors', '4332': 'actors',
        '2428': 'target', '2429': 'target', '2432': 'target',
        '10505': 'target', '10015': 'target',
    }
    # T994 核定的 6 个余波招（均为 1 主段 + 1 全体余波 = 2 段，余波整招只打一次）
    tail_aoe_skills = ('263', '874', '3967', '4034', '4186', '4332')
    # T994 核定的 5 个条件追加段招：(condition, state_id, base_count, extra_count, max_total_count)
    cond_seg_exact = {
        '754': ('target_has_state', 20, 1, 2, 3),
        '756': ('target_has_state', 20, 1, 2, 3),
        '758': ('target_has_state', 20, 1, 2, 3),
        '760': ('target_has_state', 20, 1, 2, 3),
        '2121': ('target_agi_lt_user', None, 2, 1, 3),
    }

    review = {}
    pending_locs = []
    for level, buckets in (
        ('by_enemy', table['by_enemy']), ('by_battle_grade', table['by_battle_grade']),
        ('default', {'': default}),
    ):
        for key, rows in buckets.items():
            if level == 'by_enemy':
                check(level, re.fullmatch(r'[1-9][0-9]*', key) is not None, '敌人键须为正整数串')
            if level == 'by_battle_grade':
                check(level, key in grades, '战斗档键无效')
            for skill, row in rows.items():
                loc = '.'.join(filter(None, (level, key, skill)))
                check(loc, re.fullmatch(r'[1-9][0-9]*', skill) is not None and skill in default,
                      '招式键须为清单内的正整数串')
                extra_rk = set(row) - row_allow
                check(loc + '.keys', not extra_rk, '招式行含未知/已废除字段：%s' % sorted(extra_rk))

                target = row['target']
                extra_tk = set(target) - tgt_allow
                check(loc + '.target.keys', not extra_tk, 'target 含未知字段：%s' % sorted(extra_tk))
                scope = target['scope']
                grouped = scope in (2, 4, 5, 6)
                t_mode = target['mode']
                rcr = target['random_can_repeat']
                rcr_ok = (rcr is (scope in (4, 5, 6))) if t_mode == 'original' else (
                    type(rcr) is bool and (not rcr or scope in (4, 5, 6))
                )
                check(loc, _is_int(scope) and 0 <= scope <= 11
                      and t_mode in ('original', 'override')
                      and _is_int(target['group_pct']) and target['group_pct'] == (60 if grouped else 100)
                      and rcr_ok, '目标须符合档值口径')
                if t_mode == 'original' and isinstance(skills_db, list):
                    sid_i = int(skill)
                    if 0 <= sid_i < len(skills_db) and isinstance(skills_db[sid_i], dict):
                        db_scope = skills_db[sid_i].get('scope')
                        check(loc + '.target.db_scope', scope == db_scope,
                              f'mode=original 时 target.scope={scope} 与 Skills.json scope={db_scope} 不符')
                if 'seq_enemies_as' in target:
                    check(loc + '.target.seq_enemies_as',
                          target['seq_enemies_as'] in ('target', 'actors')
                          and row.get('design_change') is True
                          and isinstance(row.get('live_tianqi_ref'), str) and bool(row['live_tianqi_ref'].strip()),
                          'seq_enemies_as 只能是 target/actors，且须标 design_change=true 与 live_tianqi_ref')
                    check(loc + '.target.seq_enemies_as_allowlist',
                          skill in seq_enemies_exact and target['seq_enemies_as'] == seq_enemies_exact[skill],
                          f'招 {skill} 不在实测自伤重定向白名单或方向不符（只允许已实测确实打自己的 8 招）')
                if 'mixed_tail_scope' in target:
                    check(loc + '.target.mixed_tail_scope',
                          _is_int(target['mixed_tail_scope']) and target['mixed_tail_scope'] == 2
                          and target.get('mixed_tail_once_per_cast') is True,
                          'mixed_tail_scope 须为整数 2 且配 mixed_tail_once_per_cast=true（余波整招只打一次）')
                elif 'mixed_tail_once_per_cast' in target:
                    check(loc + '.target.mixed_tail_once_per_cast', False,
                          'mixed_tail_once_per_cast 只能与 mixed_tail_scope=2 同用')

                side = row['side_effects']
                extra_sk = set(side) - side_allow
                check(loc + '.side_effects.keys', not extra_sk, 'side_effects 含未知字段：%s' % sorted(extra_sk))
                check(loc, side.get('preserve_original') is True, '须显式保留原副作用')
                if 'strip_seq_fixed_hp' in side:
                    check(loc + '.side_effects.strip_seq_fixed_hp', type(side['strip_seq_fixed_hp']) is bool,
                          'strip_seq_fixed_hp 须为布尔')
                if 'ignore_change_to' in side:
                    check(loc + '.side_effects.ignore_change_to', type(side['ignore_change_to']) is bool,
                          'ignore_change_to 须为布尔')
                if 'lifesteal_cap' in side:
                    cap = side['lifesteal_cap']
                    amount = cap['pct']
                    check(loc, cap['basis'] == 'caster_max_hp' and cap['window'] == 'turn'
                          and (amount is None or _int_pct(amount, 0, 100)), '吸血须按每回合最大生命百分比')

                segments = row['segments']
                extra_segk = set(segments) - seg_allow
                check(loc + '.segments.keys', not extra_segk, 'segments 含未知字段：%s' % sorted(extra_segk))
                count = segments['count']
                kind = row['kind']
                role = row.get('role')
                check(loc, kind in ('direct', 'mechanic_hp', 'mechanic_heal', 'mechanic_resource', 'keep', 'pending'), '未知行类型')
                check(loc, segments['mode'] in ('original', 'equal')
                      and (count is None or _is_int(count) and count >= 1), '段数须为正整数或待核')
                if 'conditional_extra_segments' in segments:
                    ces = segments['conditional_extra_segments']
                    ok_ces = (isinstance(ces, dict)
                              and not (set(ces) - ces_allow)
                              and ces.get('condition') in ces_cond_allow
                              and _is_int(ces.get('extra_count')) and ces['extra_count'] >= 1
                              and _is_int(count) and _is_int(ces.get('max_total_count'))
                              and ces['max_total_count'] == count + ces['extra_count']
                              and ces.get('cap_basis') == 'max_total_count'
                              and ces.get('per_segment_basis') == 'max_total_count')
                    if ok_ces and ces.get('condition') == 'target_has_state':
                        ok_ces = _is_int(ces.get('state_id')) and ces['state_id'] >= 1
                    elif ok_ces and 'state_id' in ces:
                        ok_ces = _is_int(ces['state_id']) and ces['state_id'] >= 1
                    check(loc + '.segments.conditional_extra_segments', ok_ces,
                          '条件追加段须在已知条件白名单内、正整数 extra_count、max_total_count=count+extra_count 且 cap_basis/per_segment_basis=max_total_count')
                if 'cost_override' in row:
                    co = row['cost_override']
                    ok_co = (isinstance(co, dict) and bool(co) and not (set(co) - cost_allow)
                             and all(_is_int(v) and 0 <= v <= 9999 for v in co.values()))
                    check(loc + '.cost_override', ok_co, 'cost_override 须为含 mp/tp 非负整数的非空对象')
                if 'guardian_floor' in row:
                    check(loc, level == 'by_enemy' and _is_int(row['guardian_floor'])
                          and 1 <= row['guardian_floor'] <= 33, '守层者场合限制无效')
                if kind == 'pending':
                    pending_locs.append(loc)
                    review.setdefault(row['reason'], []).append([level, key, int(skill)])
                if kind == 'direct':
                    check(loc, segments['mode'] == 'equal' and count is not None
                          and row['stat'] in ('atk', 'mat', 'atk_mat'), '直伤须有主属性及编译生效段数')
                    amount = row['power_pct']
                    if role == 'focus':
                        check(loc, level == 'by_enemy' and 'guardian_floor' in row
                              and row.get('focus_ref') == 'D248' and amount is None, '集火须按本层 D248 反解')
                    else:
                        check(loc, role in power and _is_int(amount) and amount == power.get(role)
                              and (role != 'attack' or skill == '1'), '直伤档值无效')
                    if 'modifier' in row:
                        modifier = row['modifier']
                        check(loc, _int_pct(modifier['target_hp_lte_pct'], 1, 100)
                              and _is_int(modifier['power_pct']) and modifier['power_pct'] > amount,
                              '条件倍率与含等号的血线须为整数')
                    if 'hp' in row:
                        dhp = row['hp']
                        check(loc + '.hp', isinstance(dhp, dict)
                              and not (set(dhp) - hp_direct_allow)
                              and dhp.get('basis') == 'target_max_hp'
                              and _int_pct(dhp.get('rate_pct'), 1, 25)
                              and _is_int(dhp.get('scope')) and dhp['scope'] == 2
                              and dhp.get('once_per_cast') is True,
                              '直伤附加 hp 块须为 target_max_hp、1~25 整数%、scope=2、once_per_cast=true')
                if role == 'finisher':
                    cue = row['telegraph'] or {}
                    check(loc, _is_int(cue.get('lead_turns')) and cue['lead_turns'] >= 1
                          and _is_int(cue.get('max_per_battle')) and cue['max_per_battle'] == 1,
                          '终结须有预告且每场最多一次')
                else:
                    check(loc, row['telegraph'] is None, '预告未定时须留空')
                if kind == 'mechanic_hp':
                    hp = row['hp']
                    current = hp['basis'] == 'target_current_hp'
                    check(loc, not (set(hp) - hp_mech_allow)
                          and hp['basis'] in ('target_current_hp', 'target_max_hp')
                          and _int_pct(hp['cap_per_target_cast_pct'], 1, 50 if current else 25)
                          and _int_pct(hp['rate_pct'], 1, hp['cap_per_target_cast_pct'])
                          and hp['nonlethal'] is current and hp['route'] == 'original',
                          '生命机制须记录单目标整招封顶和原结算路径')
                if kind == 'mechanic_heal':
                    hl = row.get('heal')
                    check(loc + '.heal', isinstance(hl, dict) and hl.get('basis') == 'caster_max_hp'
                          and (hl.get('pct') is None or _int_pct(hl.get('pct'), 0, 100))
                          and hl.get('tier_cap_ref') == '3.2',
                          '4.4 回复机制须按施放者最大生命%、pct 为 null 或 0～100 整数%并标 3.2 上限参考')
                if kind == 'mechanic_resource':
                    res = row.get('resource')
                    check(loc + '.resource', isinstance(res, dict) and res.get('basis') == 'target_max_resource'
                          and _int_pct(res.get('mp_max_pct'), 0, 100) and _int_pct(res.get('tp_max_pct'), 0, 100)
                          and (res.get('mp_max_pct', 0) > 0 or res.get('tp_max_pct', 0) > 0)
                          and res.get('route') == 'original',
                          'D439 资源扣除机制须按目标最大资源整数%且至少一项 >0')
                if 'resource_drain' in side:
                    rd = side['resource_drain']
                    check(loc + '.side_effects.resource_drain', isinstance(rd, dict) and rd.get('basis') == 'target_max_resource'
                          and _int_pct(rd.get('mp_max_pct'), 0, 100) and _int_pct(rd.get('tp_max_pct'), 0, 100),
                          'D439 副作用资源扣除须按目标最大资源整数%')
                if 'enrage_warning' in row:
                    ew = row['enrage_warning']
                    ew_mode = ew.get('mode') if isinstance(ew, dict) else None
                    ok_ew = isinstance(ew, dict) and ew_mode in ('live_warning', 'original_opening_hint')
                    if ok_ew and ew_mode == 'live_warning':
                        ok_ew = (_is_int(ew.get('trigger_turn')) and ew['trigger_turn'] >= 2
                                 and _is_int(ew.get('lead_turns')) and ew['lead_turns'] >= 1
                                 and _is_int(ew.get('warn_turn')) and ew['warn_turn'] == ew['trigger_turn'] - ew['lead_turns']
                                 and ew.get('once_per_battle') is True and 'repeat_every' not in ew)
                    check(loc + '.enrage_warning', ok_ew, 'D436 到点秒杀警告配置无效（须为 live_warning、once_per_battle=true 且无 repeat_every）')
                if 'tuning_status' in row:
                    check(loc + '.tuning_status', isinstance(row['tuning_status'], str) and bool(row['tuning_status'].strip()),
                          'tuning_status 须为非空字符串')
                if 'design_change' in row:
                    check(loc + '.design_change', type(row['design_change']) is bool
                          and (not row['design_change'] or (isinstance(row.get('live_tianqi_ref'), str) and row['live_tianqi_ref'].strip())),
                          'design_change 须为布尔且为真时须附带启封现行实扣说明 live_tianqi_ref')
                if 'live_tianqi_ref' in row:
                    check(loc + '.live_tianqi_ref', isinstance(row['live_tianqi_ref'], str) and bool(row['live_tianqi_ref'].strip()),
                          'live_tianqi_ref 须为非空字符串')
                if 'resolution_note' in row:
                    check(loc + '.resolution_note', isinstance(row['resolution_note'], str) and bool(row['resolution_note'].strip()),
                          'resolution_note 须为非空字符串')
                if 'removed_formula_inputs' in row:
                    rem = row['removed_formula_inputs']
                    check(loc + '.removed_formula_inputs', isinstance(rem, list) and len(rem) >= 1
                          and all(isinstance(x, str) and x.strip() for x in rem),
                          '移除的公式输入须为非空字符串数组')

                # T994 返修1（P1-2）：pending_fields 必须与该行实际缺数（值为 null）的字段精确一致，空的不写
                expected_pf = set()
                if kind == 'direct' and row.get('power_pct') is None:
                    expected_pf.add('power_pct')
                if kind == 'mechanic_heal' and (row.get('heal') or {}).get('pct') is None:
                    expected_pf.add('heal.pct')
                if 'lifesteal_cap' in side and side['lifesteal_cap'].get('pct') is None:
                    expected_pf.add('side_effects.lifesteal_cap.pct')
                if expected_pf:
                    pf_val = row.get('pending_fields')
                    check(loc + '.pending_fields',
                          isinstance(pf_val, list) and len(pf_val) == len(set(pf_val))
                          and set(pf_val) <= pf_allow and set(pf_val) == expected_pf,
                          f'pending_fields 须精确等于缺数字段 {sorted(expected_pf)}，当前为 {pf_val!r}')
                else:
                    check(loc + '.pending_fields', 'pending_fields' not in row,
                          f'无缺数字段的已定招不得写 pending_fields（当前为 {row.get("pending_fields")!r}）')

    # T994：全表 pending 必须为 0，review_queue 必须为空
    check('pending_zero', len(pending_locs) == 0, 'T994 要求全表招式 pending 必须为 0，当前剩余 %d：%s' % (len(pending_locs), pending_locs[:10]))
    queue = table['review_queue']
    check('review_queue', queue == {} and {k: sorted(v) for k, v in queue.items()} ==
          {k: sorted(v) for k, v in review.items()} and set(queue) <= set(table['review_reasons']),
          '待判索引须为空且与覆盖表一致（pending 必须为 0）')
    # special_cases 不得再留 status='pending'
    sc = table.get('special_cases') or {}
    for sk, sv in sc.items():
        if isinstance(sv, dict):
            check('special_cases.' + sk, sv.get('status') != 'pending', 'special_cases 不得留 pending')
    gojo = table['gojo_trials']
    check('gojo_trials', gojo['status'] == 'shadow_inventory_only'
          and len(gojo['skills']) == 8 and not (set(gojo['skills']) & set(default))
          and all(row.get('kind') == 'keep' for row in gojo['skills'].values()), '进阶影子八招须独立保留')
    war = table['summon_samples']['war_reinforcement']
    check('summon_samples', war['guard'] == 'XTianqi.active' and war['spawn']['damage'] is False
          and war['spawn']['book'] == 'member_and_arrival_turn' and war['action']['kind'] == 'keep'
          and war['action']['skill_key'] == 'add_attack', '召唤和无号招须独立记账且归 keep（第 10 档不进统一线）')

    # T994：选招倾向覆盖表 action_overrides 校验（含 Enemies.json 真实技能/原评分/认档交叉核对）
    ao = table.get('action_overrides')
    check('action_overrides', isinstance(ao, dict) and bool(ao), '缺顶层 action_overrides（软招名单选招倾向）')
    if isinstance(ao, dict):
        regular_tiers = {'minion', 'uncommon', 'rare'}
        heavy_tiers = {'elite', 'boss', 'unseen', 'abyss', 'guardian', 'outer_boss'}
        ao_allow = {'enemy_name', 'tier', 'max_actions', 'ratings', 'extra_actions', 'extra_actions_note'}
        rat_allow = {'orig_rating', 'new_rating', 'reason'}
        for eid, entry in ao.items():
            aloc = f'action_overrides.{eid}'
            if not isinstance(entry, dict):
                check(aloc, False, '须为对象')
                continue
            extra_ak = set(entry) - ao_allow
            check(aloc + '.keys', not extra_ak, 'action_overrides 条目含未知/已废除字段：%s' % sorted(extra_ak))
            tier = entry.get('tier')
            max_act = entry.get('max_actions')
            cap_limit = 1 if tier in regular_tiers else (2 if tier in heavy_tiers else 0)
            check(aloc, re.fullmatch(r'[1-9][0-9]*', eid) is not None
                  and isinstance(entry.get('enemy_name'), str) and bool(entry['enemy_name'].strip())
                  and cap_limit > 0 and _is_int(max_act) and 1 <= max_act <= cap_limit,
                  '敌人号、档位与最大行动数无效（常规小怪≤1动、精英/首领/深渊≤2动）')
            db_enemy = None
            if isinstance(enemies_db, list) and re.fullmatch(r'[1-9][0-9]*', eid):
                ei = int(eid)
                if 0 <= ei < len(enemies_db) and isinstance(enemies_db[ei], dict):
                    db_enemy = enemies_db[ei]
                check(aloc + '.db_enemy', db_enemy is not None, f'Enemies.json 不存在敌人 {eid}')
                if db_enemy is not None:
                    check(aloc + '.db_name', entry.get('enemy_name') == db_enemy.get('name'),
                          f'enemy_name 与 Enemies.json 不符：{entry.get("enemy_name")!r} != {db_enemy.get("name")!r}')
                    db_tier = _enemy_tier_from_name(str(db_enemy.get('name', '')), el_tbl)
                    if db_tier:
                        check(aloc + '.db_tier', tier == db_tier,
                              f'tier={tier} 与怪物名「{db_enemy.get("name")}」认档 {db_tier} 不符（不得篡改档位绕过行动数上限）')
            ratings = entry.get('ratings')
            check(aloc + '.ratings', isinstance(ratings, dict) and bool(ratings),
                  'ratings 须为非空字典（无评分改动的怪不进 action_overrides）')
            if isinstance(ratings, dict):
                db_act_ratings = {}
                if db_enemy is not None:
                    for act in db_enemy.get('actions') or []:
                        db_act_ratings.setdefault(str(act.get('skillId')), set()).add(act.get('rating'))
                for rsid, rrow in ratings.items():
                    rloc = f'{aloc}.ratings.{rsid}'
                    ok_r = (re.fullmatch(r'[1-9][0-9]*', rsid) is not None and isinstance(rrow, dict)
                            and not (set(rrow) - rat_allow)
                            and _is_int(rrow.get('orig_rating')) and 1 <= rrow['orig_rating'] <= 9
                            and _is_int(rrow.get('new_rating')) and 1 <= rrow['new_rating'] <= 9
                            and rrow['orig_rating'] != rrow['new_rating']
                            and isinstance(rrow.get('reason'), str) and bool(rrow['reason'].strip()))
                    check(rloc, ok_r, '评分覆盖须含正整数技能号、1~9 原/新评分（不同）与非空 reason')
                    if db_enemy is not None:
                        check(rloc + '.db_action', rsid in db_act_ratings,
                              f'E{eid} 行动表不含技能 {rsid}')
                        if rsid in db_act_ratings:
                            check(rloc + '.db_orig_rating', rrow.get('orig_rating') in db_act_ratings[rsid],
                                  f'E{eid} 技能 {rsid} orig_rating={rrow.get("orig_rating")} 与 Enemies.json 实际评分 {sorted(db_act_ratings[rsid])} 不符')
            ea = entry.get('extra_actions')
            check(aloc + '.extra_actions', ea is None or (_is_int(ea) and ea >= 0 and _is_int(max_act) and 1 + ea <= max_act),
                  'extra_actions 须为 null 或不超过 max_actions-1 的非负整数')
            if 'extra_actions_note' in entry:
                check(aloc + '.extra_actions_note', isinstance(entry['extra_actions_note'], str) and bool(entry['extra_actions_note'].strip()),
                      'extra_actions_note 须为非空字符串')

    # T994 专项守卫：关键招式不得缺行、8 自伤重定向、6 余波（含 4332 独占口径）、5 条件追加段、雷劫 4 招、六耳猕猴喷火不耗 TP
    required_default = (
        set(seq_enemies_exact) | set(tail_aoe_skills) | set(cond_seg_exact)
        | {'8079', '8080', '8081', '8084', '10556', '10015', '10016', '5746', '8202', '8206', '3562', '3802', '10613', '10614'}
    )
    for sid in sorted(required_default, key=int):
        check(f'default.{sid}.required', sid in default, f'T994 关键招式 default.{sid} 缺失')

    for sid, expect_dir in seq_enemies_exact.items():
        row = default.get(sid) or {}
        check(f'default.{sid}.seq_enemies_as_guard',
              (row.get('target') or {}).get('seq_enemies_as') == expect_dir and row.get('design_change') is True,
              f'自伤招 default.{sid} 须保留 seq_enemies_as={expect_dir!r} 与 design_change=true')

    for sid in tail_aoe_skills:
        row = default.get(sid) or {}
        tgt_r = row.get('target') or {}
        seg_r = row.get('segments') or {}
        check(f'default.{sid}.tail_guard',
              tgt_r.get('mixed_tail_scope') == 2 and tgt_r.get('mixed_tail_once_per_cast') is True
              and seg_r.get('mode') == 'equal' and seg_r.get('count') == 2,
              f'余波招 default.{sid} 须保持 mixed_tail_scope=2、mixed_tail_once_per_cast=true 且 segments.count=2')
    r4332 = default.get('4332') or {}
    t4332 = r4332.get('target') or {}
    check('default.4332.no_repeat_tail_once',
          t4332.get('scope') == 4 and t4332.get('mode') == 'override'
          and t4332.get('random_can_repeat') is False
          and t4332.get('mixed_tail_scope') == 2 and t4332.get('mixed_tail_once_per_cast') is True
          and (r4332.get('segments') or {}).get('count') == 2,
          '4332 恶·如来须为随机不重复选 2 人（random_can_repeat=false）、余波整招只打一次、segments.count=2')

    for sid, (expect_cond, expect_stid, expect_base, expect_extra, expect_max) in cond_seg_exact.items():
        row = default.get(sid) or {}
        seg_r = row.get('segments') or {}
        ces = seg_r.get('conditional_extra_segments') or {}
        check(f'default.{sid}.conditional_guard',
              seg_r.get('count') == expect_base
              and ces.get('condition') == expect_cond
              and (expect_stid is None or ces.get('state_id') == expect_stid)
              and ces.get('extra_count') == expect_extra
              and ces.get('max_total_count') == expect_max
              and ces.get('cap_basis') == 'max_total_count'
              and ces.get('per_segment_basis') == 'max_total_count',
              f'条件追加段招 default.{sid} 须保留 {expect_cond}/{expect_base}+{expect_extra}={expect_max} 与 max_total_count 口径')

    # 雷劫 8079/8080/8084 一次扣 10%、8081/8084 清零序列固定扣血、2121 禁用敌方 ChangeTo
    for sid, expect_seg in (('8079', 2), ('8080', 1), ('8084', 1)):
        row = default.get(sid) or {}
        dhp = row.get('hp') or {}
        check(f'default.{sid}.hp_once', row.get('kind') == 'direct'
              and (row.get('segments') or {}).get('count') == expect_seg
              and dhp.get('basis') == 'target_max_hp'
              and dhp.get('rate_pct') == 10 and dhp.get('scope') == 2 and dhp.get('once_per_cast') is True,
              f'雷劫 {sid} 须带直伤（{expect_seg} 段）＋全队只扣一次 10% 最大生命（说明.md:114）')
    for sid in ('8081', '8084'):
        check(f'default.{sid}.strip_seq_fixed_hp',
              (default.get(sid) or {}).get('kind') == 'direct'
              and (default.get(sid) or {}).get('side_effects', {}).get('strip_seq_fixed_hp') is True,
              f'{sid} 须标记 strip_seq_fixed_hp=true 清零序列固定扣血')
    check('default.2121.ignore_change_to',
          (default.get('2121') or {}).get('kind') == 'direct'
          and (default.get('2121') or {}).get('side_effects', {}).get('ignore_change_to') is True,
          '2121 飞龙剑诀须标记 ignore_change_to=true 防敌方变形成 5310')

    # P2-2：六耳猕猴 E359 喷火(1902) 在启封里不再耗 TP
    by_enemy = table['by_enemy']
    r359_1902 = (by_enemy.get('359') or {}).get('1902') or {}
    check('by_enemy.359.1902.tp_free',
          r359_1902.get('kind') == 'direct' and (r359_1902.get('cost_override') or {}).get('tp') == 0,
          '六耳猕猴 E359 喷火(1902) 须在 by_enemy.359.1902 设 cost_override.tp=0（不改公共行 default.1902）')
    # T994：24 层 527/3562 与 27 层 531/3802 照 D438 改全体（不再作单体集火）
    for eid, sid, expect_role in (('527', '3562', 'major'), ('531', '3802', 'minor')):
        row = (by_enemy.get(eid) or {}).get(sid) or {}
        tgt_r = row.get('target') or {}
        seg_r = row.get('segments') or {}
        check(f'by_enemy.{eid}.{sid}',
              row.get('kind') == 'direct' and row.get('role') == expect_role
              and row.get('decision_ref') == 'D438'
              and tgt_r.get('scope') == 2 and tgt_r.get('mode') == 'override'
              and seg_r.get('mode') == 'equal' and seg_r.get('count') == 1,
              f'D438 守层者 {eid}/{sid} 须为全体 1 段 {expect_role}')
    for eid, sid, fl, expect_kind, expect_role, expect_reason, expect_seg_mode, expect_seg_count in (
        ('538', '3798', 30, 'direct', 'focus', None, 'equal', 7),
        ('929', '3798', 32, 'direct', 'focus', None, 'equal', 7),
        ('930', '3798', 33, 'direct', 'focus', None, 'equal', 7),
    ):
        row = (by_enemy.get(eid) or {}).get(sid) or {}
        seg = row.get('segments') or {}
        check(
            f'by_enemy.{eid}.{sid}',
            row.get('guardian_floor') == fl
            and row.get('focus_ref') == 'D248'
            and row.get('kind') == expect_kind
            and row.get('role') == expect_role
            and row.get('reason') == expect_reason
            and seg.get('mode') == expect_seg_mode
            and seg.get('count') == expect_seg_count,
            f'守层者变身二阶段 {fl} 层集火缺失或口径不符',
        )
    # D438：F31 变身二阶段 929/3801（以及 530/532/535）照旧打全队，按全体大招 4 段
    for eid, fl in (('530', 26), ('532', 28), ('535', 31), ('929', 31)):
        row = (by_enemy.get(eid) or {}).get('3801') or {}
        seg = row.get('segments') or {}
        tgt = row.get('target') or {}
        check(
            f'by_enemy.{eid}.3801',
            row.get('guardian_floor') == fl
            and row.get('kind') == 'direct' and row.get('role') == 'major'
            and row.get('decision_ref') == 'D438'
            and tgt.get('scope') == 2 and seg.get('mode') == 'equal' and seg.get('count') == 4,
            f'D438 守层者 {fl} 层轮回绝境（{eid}/3801）须为全体大招 4 段',
        )
    # T610（E4）：已按 yepSeq 核定无条件段数的 7 层 54/372（5 段）与 16 层 129/903（1 段）须保持直伤集火
    for eid, sid, fl, seg_cnt in (('54', '372', 7, 5), ('129', '903', 16, 1)):
        row = (by_enemy.get(eid) or {}).get(sid) or {}
        seg = row.get('segments') or {}
        check(
            f'by_enemy.{eid}.{sid}',
            row.get('guardian_floor') == fl and row.get('focus_ref') == 'D248'
            and row.get('kind') == 'direct' and row.get('role') == 'focus'
            and seg.get('mode') == 'equal' and seg.get('count') == seg_cnt,
            f'E4 守层者 {fl} 层集火（{eid}/{sid}）须为 direct/focus/{seg_cnt}段',
        )
    # T610 R2（P2-5，D437）：守层者多段大招 6101/771/2353/2654 保持 major 250 并标「待复量定」（不得无测算估数）
    g_grade = (table.get('by_battle_grade') or {}).get('guardian') or {}
    for sid in ('6101', '771', '2353', '2654'):
        row = g_grade.get(sid) or {}
        check(
            f'by_battle_grade.guardian.{sid}',
            row.get('kind') == 'direct' and row.get('role') == 'major' and row.get('power_pct') == 250
            and row.get('decision_ref') == 'D437' and row.get('tuning_status') == '待复量定',
            f'D437 守层者多段招 {sid} 须保持 major 250 并标 tuning_status=待复量定（等 T687 复量和定 K 后量出）',
        )
    return bad


def check_skill_overrides(_args) -> bool:
    path = DATA_DIR / 'skill_overrides.json'
    if not path.is_file():
        print('跳过：没有 skill_overrides.json')
        return True
    table = json.loads(path.read_text(encoding='utf-8'))
    bad = skill_overrides_rules(table)
    row_n, by_f = skill_overrides_pending_field_counts(table)
    detail = '，'.join(f'{k}={by_f[k]}' for k in sorted(by_f))
    if bad:
        for b in bad:
            print('  ' + b)
        print('skill_overrides.json 规则自检：%d 项不过（pending_fields 行=%d：%s）' % (len(bad), row_n, detail))
        return False
    print('skill_overrides.json 规则自检：通过（pending=0，pending_fields 行=%d：%s）' % (row_n, detail))
    return True


# ---- 启封占位角色（事项 116，Kyo 11-29；core/tianqi_placeholders.gd XTianqiPlaceholders） ----
PLACEHOLDER_IDS = ('181', '182', '183', '184', '185', '186', '187')


def placeholder_rules(names: dict, notes: dict, base: dict, six: dict) -> list:
    """七个占位角色号在四张表里对得上：actor_names.placeholders 名字齐、不进天启篇改名表 names；
    actor_notes.placeholders 正好是这七个号、不进图鉴全员 actors；base_line、six_dim 的 placeholders 段正好是这七个号、
    每行是对象且名字同 actor_names，且不进 actors（核查 P2-1／P2-2：六维打分、R4 均值、对账都读 actors，占位行进去会被算进名额）。"""
    bad = []
    ph = names.get('placeholders')
    if not isinstance(ph, dict) or sorted(ph) != sorted(PLACEHOLDER_IDS) or any(not isinstance(v, str) or not v.strip() for v in ph.values()):
        return ['actor_names.placeholders 要正好是 %s 且名字非空：%r' % ('、'.join(PLACEHOLDER_IDS), ph)]
    nph = notes.get('placeholders')
    if not isinstance(nph, dict) or sorted(k for k in nph if not str(k).startswith('_')) != sorted(PLACEHOLDER_IDS):
        bad.append('actor_notes.placeholders 要正好是 %s：%r' % ('、'.join(PLACEHOLDER_IDS), sorted(nph) if isinstance(nph, dict) else nph))
        nph = nph if isinstance(nph, dict) else {}
    for fname, tbl in (('base_line', base), ('six_dim', six)):
        if 'pending' in tbl:
            bad.append('%s：占位行放 placeholders 段，不再用 pending' % fname)
        seg = tbl.get('placeholders')
        if not isinstance(seg, dict) or sorted(k for k in seg if not str(k).startswith('_')) != sorted(PLACEHOLDER_IDS):
            bad.append('%s.placeholders 要正好是 %s：%r' % (fname, '、'.join(PLACEHOLDER_IDS), sorted(seg) if isinstance(seg, dict) else seg))
    lo, hi = base.get('tweak_range', [0.8, 1.2])
    for i in PLACEHOLDER_IDS:
        if i in names.get('names', {}):
            bad.append('占位角色 %s 不进 actor_names.names（开放时再并）' % i)
        nrow = nph.get(i)
        if not isinstance(nrow, dict) or nrow.get('name') != ph[i]:
            bad.append('actor_notes.placeholders.%s 要有、名字同 actor_names：%r' % (i, nrow))
        if i in (notes.get('actors') or {}):
            bad.append('占位角色 %s 不进 actor_notes.actors（图鉴不列）' % i)
        for fname, tbl in (('base_line', base), ('six_dim', six)):
            if i in (tbl.get('actors') or {}):
                bad.append('%s：占位角色 %s 不进 actors（只放 placeholders 段）' % (fname, i))
            seg = tbl.get('placeholders')
            row = seg.get(i) if isinstance(seg, dict) else None
            if not isinstance(row, dict):
                bad.append('%s.placeholders.%s 要是对象：%r' % (fname, i, row))
                continue
            if row.get('name') != ph[i]:
                bad.append('%s：占位角色 %s 名字 %r 跟 actor_names 的 %r 不一样' % (fname, i, row.get('name'), ph[i]))
            if fname == 'base_line':
                # 核查 P3-2：复用职责、速度与 tweak 校验，明确允许待定行
                if row.get('role') != '待定' and row.get('role') not in ROLE_NAMES:
                    bad.append('base_line.placeholders.%s 职责要是 %s 或待定：%r' % (i, '／'.join(ROLE_NAMES), row.get('role')))
                if row.get('speed') != '待定' and row.get('speed') not in SPEED_NAMES:
                    bad.append('base_line.placeholders.%s 速度档要是 %s 或待定：%r' % (i, '／'.join(SPEED_NAMES), row.get('speed')))
                if 'tweak' in row:
                    tws = row.get('tweak')
                    if not isinstance(tws, dict):
                        bad.append('base_line.placeholders.%s tweak 要是对象：%r' % (i, tws))
                    else:
                        for stat, tw in tws.items():
                            if stat not in ('mhp', 'mmp', 'atk', 'def', 'mat', 'mdf', 'agi', 'luk'):
                                bad.append('base_line.placeholders.%s 微调的项不认识：%s' % (i, stat))
                            if not isinstance(tw, dict) or not lo <= float(tw.get('mult', 0)) <= hi or not tw.get('reason'):
                                bad.append('base_line.placeholders.%s 微调 %s 要写成 {mult: 0.8～1.2, reason: 理由}' % (i, stat))
            else:
                # 核查 P3-2：复用六维档字母与 R1～R3 校验，明确允许 dims="待定" 的待定行，且仍排除在 R4 与对账统计外
                cls = row.get('class')
                if cls not in ('weak', 'strong', 'super', '待定'):
                    bad.append('six_dim.placeholders.%s class 要是 weak／strong／super 或待定：%r' % (i, cls))
                    continue
                has_dims = any(d in row for d in SIX_DIMS)
                if row.get('dims') == '待定' and not has_dims:
                    continue
                if 'dims' in row:
                    bad.append('six_dim.placeholders.%s 待定行只能写 dims="待定" 且不带六维，已填草稿不写 dims' % i)
                elif cls == '待定':
                    bad.append('six_dim.placeholders.%s 已填六维草稿时 class 不能待定' % i)
                else:
                    bad += six_dim_row_rules('six_dim.placeholders/%s' % i, row, cls)
    return bad


ENEMY_LINE_DIFFS = ['xunchang', 'jianxian', 'jiusi', 'lianyu', 'zhengdao']
ENEMY_LINE_TIERS = ['minion', 'uncommon', 'rare', 'elite', 'boss', 'unseen', 'abyss', 'guardian', 'outer', 'horseman']
ENEMY_LINE_SPEEDS = (80, 100, 120, 150)


def _int_only(node, path: str, bad: list) -> None:
    """附则 E：系数一律整数。递归查数值，跳过 _note 等下划线键和字符串；bool 不算数。"""
    if isinstance(node, dict):
        for k, v in node.items():
            if not str(k).startswith('_'):
                _int_only(v, '%s.%s' % (path, k), bad)
    elif isinstance(node, list):
        for i, v in enumerate(node):
            _int_only(v, '%s[%d]' % (path, i), bad)
    elif isinstance(node, float):
        bad.append('%s：附则 E 系数要整数，不写小数：%r' % (path, node))


def _el_pos(v) -> bool:
    return type(v) is int and v > 0


def _el_nonneg(v) -> bool:
    return type(v) is int and v >= 0


def enemy_line_target_rules(targets) -> list:
    """T993 生效层的最终值表：键要能对上战斗读取，五项必填，全是大于 0 的整数（敏捷可不写）。空表合法。"""
    bad, check = _checker()
    if not isinstance(targets, dict):
        return ['targets 要是对象']
    num = lambda k, hi: k.isdigit() and 1 <= int(k) <= hi
    for dk, floors in targets.items():
        check('targets.' + dk, dk in ENEMY_LINE_DIFFS and isinstance(floors, dict), '难度键要是 %s' % ENEMY_LINE_DIFFS)
        for f, troops in (floors.items() if isinstance(floors, dict) else ()):
            check('targets.%s.%s' % (dk, f), num(f, 36) and isinstance(troops, dict), '层要是 1～36')
            for tr, rows in (troops.items() if isinstance(troops, dict) else ()):
                check('targets.%s.%s.%s' % (dk, f, tr), num(tr, 10 ** 6) and isinstance(rows, dict), '敌群号要是正整数')
                for k, r in (rows.items() if isinstance(rows, dict) else ()):
                    loc = 'targets.%s.%s.%s.%s' % (dk, f, tr, k)
                    if not re.fullmatch(r'[0-9]+:[1-9][0-9]*', k) or not isinstance(r, dict):
                        bad.append(loc + '：键要是「第几只:敌人号」，值要是对象')
                        continue
                    need = {'mhp', 'atk', 'mat', 'def', 'mdf'}
                    check(loc, need <= set(r) <= need | {'agi'} and all(type(v) is int and v > 0 for v in r.values()), '要写齐 mhp、atk、mat、def、mdf（agi 可选），都是大于 0 的整数')
    return bad


def enemy_line_rules(table: dict) -> list:
    """T607（E1）敌人统一线 enemy_line.json：影子模式、整数系数、难度五档与守层者目标回合一致、十档齐全、认档映射闭合、形状夹在 67～150。"""
    bad, check = _checker()
    check('version', type(table.get('version')) is int and table['version'] == 1, '须为 1')
    check('mode', table.get('mode') == 'shadow', 'E1 只认影子（生效走 E5 试点卡）')
    for sec in ('r_by_floor', 'difficulty', 'tiers', 'modifiers', 'rules', 'skill_grades', 'shapes', 'base_line', 'mechanics'):
        if sec not in table:
            bad.append('缺 %s 段' % sec)
    if bad:
        return bad
    for sec in ('pilot_floors', 'r_by_floor', 'difficulty', 'tiers', 'modifiers', 'rules', 'skill_grades', 'shapes', 'base_line', 'mechanics'):
        _int_only(table.get(sec), sec, bad)
    fb = table.get('floor_by', {})  # T879：按哪层算（D505、D506）
    ok_f = lambda v: type(v) is int and 1 <= v <= 36
    for sec in ('maps', 'troops', 'excluded', 'seals', 'level_floor', 'breaks', 'trial_troops', 'presets'):
        check('floor_by.' + sec, bool(fb.get(sec)), '缺这一段')
    for sec in ('maps', 'troops'):
        for k, r in fb.get(sec, {}).items():
            check('floor_by.%s.%s' % (sec, k), k.isdigit() and ok_f(r.get('floor')), '键要是编号，floor 要是 1～36 的整数')
    for ln, rows in fb.get('presets', {}).items():  # 骑士线剧情战单独写层（D509 同批定）
        known = json.loads((DATA_DIR / (ln + '_line.json')).read_text(encoding='utf-8')).get('presets', {}) if ln in ('war', 'famine', 'plague', 'death') else {}
        for k, r in rows.items():
            check('floor_by.presets.%s.%s' % (ln, k), isinstance(known.get(k), dict) and ok_f(r.get('floor')), '要是这条线真有的剧情战，floor 要是 1～36 的整数')
    check('floor_by.seals', set(fb.get('seals', {})) == {'bai', 'hong', 'hei', 'hui', 'xun', 'zhen', 'mo'} and all(ok_f(v) for v in fb.get('seals', {}).values()), '七印要齐，层是 1～36 的整数')
    lf = fb.get('level_floor') or []
    check('floor_by.level_floor', all(len(r) == 2 and ok_f(r[0]) and type(r[1]) is int for r in lf) and all(a[0] < b[0] and a[1] < b[1] for a, b in zip(lf, lf[1:])), '要是逐行递增的 [层, 等级上限]')
    for k, r in fb.get('breaks', {}).items():
        lv = r.get('levels') or []
        check('floor_by.breaks.' + k, bool(lv) and all(type(v) is int for v in lv) and lv == sorted(lv) and bool(lf) and lv[-1] <= lf[-1][1], 'levels 要从低到高，且不超过等级表')
    tiers = set(table.get('tiers', {}))
    for loc, t in [('troops.' + k, r.get('tier')) for k, r in fb.get('troops', {}).items()] + [('breaks.' + k, r.get('tier')) for k, r in fb.get('breaks', {}).items()] + [('trial_troops', fb.get('trial_troops', {}).get('tier'))]:
        check('floor_by.' + loc, t in tiers, '档位 %r 不在 tiers 里' % t)
    ex = fb.get('excluded', {}).get('troops', [])
    check('floor_by.excluded', not {str(t) for t in ex} & (set(fb.get('troops', {})) | set(fb.get('breaks', {}))), '不铺数的敌群不能同时又写死层')
    bad += enemy_line_target_rules(table.get('targets', {}))
    pf = table.get('pilot_floors')
    check('pilot_floors', isinstance(pf, list) and pf and all(type(f) is int and 1 <= f <= 36 for f in pf), '试点层要是 1～36 的整数')
    rt = table['r_by_floor']
    an = rt.get('anchors', {})
    check('r_by_floor.anchors', isinstance(an, dict) and an and all(re.fullmatch(r'[1-9][0-9]*', k) and type(v) is int and 0 < v <= 100 for k, v in an.items()),
          '锚点要是 {层号: 1～100 整数%}')
    cl = rt.get('clamp')
    check('r_by_floor.clamp', isinstance(cl, list) and len(cl) == 2 and all(type(x) is int for x in cl) and 0 < cl[0] < cl[1] <= 100, '要是 [下限, 上限]')
    d = table['difficulty']
    check('difficulty.keys', d.get('keys') == ENEMY_LINE_DIFFS, '五档键要是 %s' % ENEMY_LINE_DIFFS)
    segs = d.get('segments', [])
    ok_seg = isinstance(segs, list) and segs and segs[0][0] == 1 and segs[-1][1] == 36 and all(
        isinstance(x, list) and len(x) == 2 and x[0] <= x[1] for x in segs) and all(segs[i][1] + 1 == segs[i + 1][0] for i in range(len(segs) - 1))
    check('difficulty.segments', ok_seg, '要首尾相接盖满 1～36 层')
    for col in ('Q', 'R'):
        rows = d.get(col, {})
        for k, row in rows.items():
            if k.startswith('_'):
                continue
            check('difficulty.%s.%s' % (col, k), k in ENEMY_LINE_DIFFS and isinstance(row, list) and len(row) == len(segs)
                  and all(v is None or (type(v) is int and v > 0) for v in row), '每档一行、每段一格（正整数%或 null 未量）')
        check('difficulty.%s.jianxian' % col, rows.get('jianxian') == [100] * len(segs), '艰险是基准，恒 100')
    tturns = {'xunchang': 6, 'jianxian': 8, 'jiusi': 10, 'lianyu': 12, 'zhengdao': 15}
    check('difficulty.N', d.get('N') == tturns, '守层者目标回合 6／8／10／12／15 不动（Kyo 定）')
    w = d.get('W', {})
    check('difficulty.W', sorted(w) == sorted(ENEMY_LINE_DIFFS) and all(type(v) is int and v > 0 for v in w.values()), '五档各一个正整数%')
    dt = d.get('dungeon_tiers', {})
    check('difficulty.dungeon_tiers', sorted(dt) == ['1', '2', '3', '4'] and all(type(v) is int and v > 0 for v in dt.values()), '副本四档各一个正整数%')
    for fk, row in d.get('floor_overrides', {}).items():
        if fk.startswith('_'):
            continue
        check('difficulty.floor_overrides.%s' % fk, re.fullmatch(r'[1-9][0-9]*', fk) and 1 <= int(fk) <= 36 and isinstance(row, dict)
              and all(dk in ENEMY_LINE_DIFFS and isinstance(v, dict) and set(v) <= {'Q', 'R', 'E_direct'} for dk, v in row.items()), '层号 → 难度 → {Q,R,E_direct}')
        for dk, v in (row.items() if isinstance(row, dict) else []):
            for col, val in (v.items() if isinstance(v, dict) else []):
                check('difficulty.floor_overrides.%s.%s.%s' % (fk, dk, col), _el_pos(val), '要正整数（Q、R 是%，E_direct 是本档合计生命）')
    check('r_by_floor.after', type(rt.get('after', 60)) is int and 0 < rt.get('after', 60) <= 100, '1～100 整数%')
    # R1 P2-3：rules 逐项类型与值域（生成器直接读，字符串、负数、0 都会把 D248 目标、x 搜索弄坏）
    rules = table['rules']
    pct_rules = ('retinue_cap_pct', 'summon_pct', 'mech_over_pct', 'hp_floor_pool_pct', 'nonlinear_report_pct', 'focus_pct',
                 'xmin_pct', 'x_err_pct', 'pass_floor_pct', 'group_pct')
    for k in pct_rules:
        check('rules.' + k, _el_pos(rules.get(k)) and rules[k] <= 100, '要 1～100 整数%')
    for k in ('head_weight', 'x_hi_cap'):
        check('rules.' + k, _el_pos(rules.get(k)), '要正整数')
    sc = rules.get('shape_clamp')
    check('rules.shape_clamp', isinstance(sc, list) and len(sc) == 2 and all(_el_pos(x) for x in sc) and sc[0] < sc[1], '要 [下限, 上限] 正整数%')
    for k in rules:
        if not k.startswith('_') and k not in pct_rules + ('head_weight', 'x_hi_cap', 'shape_clamp'):
            bad.append('rules.%s：没登记的规则项（生成器不读，先在校验里登记值域）' % k)
    tiers = table['tiers']
    check('tiers', sorted(tiers) == sorted(ENEMY_LINE_TIERS), '十档要齐：%s' % ENEMY_LINE_TIERS)
    nos = sorted(t.get('no') for t in tiers.values() if isinstance(t, dict))
    check('tiers.no', nos == list(range(1, 11)), '档号 1～10 各一次')
    grades = table['skill_grades']
    check('skill_grades', grades == {'attack': 100, 'minor': 150, 'major': 250, 'finisher': 400}, '招式档 100／150／250／400（4.3）')
    for k, t in tiers.items():
        if k == 'horseman':
            check('tiers.horseman', t.get('group') == 'excluded', '天启骑士第一轮不进线')
            continue
        loc = 'tiers.' + k
        if k == 'outer':
            check(loc, type(t.get('hp_pct_of_guardian')) is int, '天外首领写守层者组的整数%')
        elif k == 'guardian':
            ht = t.get('hp_turns')
            check(loc + '.hp_turns', isinstance(ht, dict) and ht == {dk: n * 100 for dk, n in tturns.items()}, '守层者生命回合＝目标回合×100（2.4 热修）')
        else:
            check(loc + '.hp_turns', type(t.get('hp_turns')) is int and t['hp_turns'] > 0, '正整数%回合')
        check(loc + '.out_share', type(t.get('out_share')) is int and t['out_share'] > 0, '正整数%')
        b = t.get('burst')
        check(loc + '.burst', isinstance(b, list) and len(b) == 2 and all(type(x) is int and 0 < x <= 100 for x in b), '[整招%, 整回合%]')
        check(loc + '.max_grade', t.get('max_grade') in grades, '最高招式档要在 skill_grades 里')
        check(loc + '.pass_offset', type(t.get('pass_offset')) is int, '通过率偏移要整数百分点')
    check('tiers.guardian.out_share', tiers.get('guardian', {}).get('out_share') == 100, '守层者出伤份额是 100（基准）')
    pri = table.get('priority', [])
    check('priority', sorted(pri) == sorted(x for x in ENEMY_LINE_TIERS if x != 'horseman'), '优先级要列全九档（骑士除外）')
    for tag, t in table.get('prefixes', {}).items():
        check('prefixes.' + tag, t in pri, '前缀要映射到已知战斗档')
    mods = table['modifiers']
    for tag, m in table.get('prefix_modifiers', {}).items():
        check('prefix_modifiers.' + tag, m in mods and tag in table.get('prefixes', {}), '修饰要在 modifiers 里、前缀要在 prefixes 里')
    for k, m in mods.items():
        check('modifiers.%s.level' % k, m.get('level') in ('group', 'member'), '修饰分组级、成员级（2.6.2）')
        for col in ('hp', 'out'):
            if col in m:
                check('modifiers.%s.%s' % (k, col), _el_pos(m[col]), '修饰要正整数%')
    if bad:
        return bad
    lo, hi = table['rules'].get('shape_clamp', [67, 150])
    for eid, sh in table['shapes'].items():
        if eid.startswith('_'):
            continue
        loc = 'shapes.' + eid
        check(loc, re.fullmatch(r'[1-9][0-9]*', eid) is not None and isinstance(sh, dict), '敌人号 → 对象')
        for k in ('hp', 'atk', 'def', 'mdf'):
            if k in sh:
                check('%s.%s' % (loc, k), type(sh[k]) is int and lo <= sh[k] <= hi, '形状夹在 %d～%d' % (lo, hi))
        if 'phi_atk' in sh:
            check(loc + '.phi_atk', type(sh['phi_atk']) is int and 0 <= sh['phi_atk'] <= 100, '物攻占比 0～100')
        if 'speed' in sh:
            check(loc + '.speed', sh['speed'] in ENEMY_LINE_SPEEDS, '速度档 80／100／120／150')
        if 'tier' in sh:
            check(loc + '.tier', sh['tier'] in tiers, '档位要是已知档')
    for fk, row in table['base_line'].items():
        if fk.startswith('_'):
            continue
        check('base_line.' + fk, re.fullmatch(r'[1-9][0-9]*', fk) and 1 <= int(fk) <= 36 and isinstance(row, dict), '层号 1～36')
        for dk, b in (row.items() if isinstance(row, dict) else []):
            loc = 'base_line.%s.%s' % (fk, dk)
            check(loc, dk in ENEMY_LINE_DIFFS and isinstance(b, dict), '难度键')
            if not isinstance(b, dict):
                continue
            for k in ('H', 'E', 'S', 'L'):
                check('%s.%s' % (loc, k), type(b.get(k)) is int and b[k] > 0, '正整数')
            check(loc + '.team', isinstance(b.get('team'), list) and len(b['team']) == 4
                  and all(isinstance(m, dict) and type(m.get('mhp')) is int for m in b['team']), '参考队 4 人逐人值')
            # R1 P2-3：生成器直接消费的字段——A 两侧、逐人最大生命正整数，其余逐人项、G 给了就要在值域内
            a = b.get('A')
            check(loc + '.A', isinstance(a, dict) and all(_el_pos(a.get(k)) for k in ('atk', 'mat')), '主攻参照 {atk, mat} 正整数（防、x_hi 起点要用）')
            for mi, m in enumerate(b.get('team') or []):
                if not isinstance(m, dict):
                    continue
                ml = '%s.team[%d]' % (loc, mi)
                check(ml + '.mhp', _el_pos(m.get('mhp')), '最大生命要正整数（x_min、集火、爆发分母）')
                for k in ('def', 'mdf', 'take_phys', 'take_mag', 'take_certain'):
                    if k in m:
                        check('%s.%s' % (ml, k), _el_nonneg(m[k]), '非负整数')
                for k in ('hit', 'eva', 'mev'):
                    if k in m:
                        check('%s.%s' % (ml, k), _el_nonneg(m[k]) and m[k] <= 100, '整数% 0～100')
                if 'weak' in m:
                    check(ml + '.weak', type(m['weak']) is bool, '弱者位标记要 true／false')
            if 'G' in b:
                g = b['G']
                check(loc + '.G', isinstance(g, dict) and set(g) <= {'2', '3', '4', '5'} and all(_el_pos(v) for v in g.values()),
                      '群效率 {"2"～"5": 正整数%}')
    mech = table['mechanics']
    for st, v in mech.get('dr_states', {}).items():
        check('mechanics.dr_states.' + st, type(v) is int and 0 < v < 100, '免伤%在 1～99')
    for st, ad in mech.get('addon_states', {}).items():
        if str(st).startswith('_'):
            continue
        loc = 'mechanics.addon_states.' + str(st)
        check(loc, isinstance(ad, dict) and _el_nonneg(ad.get('atk', 0)) and _el_nonneg(ad.get('mat', 0))
              and ad.get('per', 'segment') == 'segment',
              'addon_states 须为非负整数%且依 D437 维持按段触发（不得使用已撤回的 cast_target）')
    for sid, r in mech.get('traj_rows', {}).get('rows', {}).items():  # T879：待判招的影子拆招
        loc = 'mechanics.traj_rows.rows.' + str(sid)
        ok = re.fullmatch(r'[1-9][0-9]*', str(sid)) and isinstance(r, dict) and isinstance(r.get('basis'), str) and r['basis']
        if ok and r.get('kind') == 'direct':
            tg, sg, hp = r.get('target', {}), r.get('segments', {}), r.get('hp', {})
            ok = (r.get('role') in ('attack', 'minor', 'major', 'finisher') and r.get('stat') in ('atk', 'mat', 'atk_mat') and _el_pos(r.get('power_pct'))
                  and tg.get('scope') in (1, 2, 3, 4, 5, 6) and _el_pos(tg.get('group_pct')) and _el_pos(sg.get('count'))
                  and (not hp or hp.get('basis') == 'target_max_hp' and _el_pos(hp.get('rate_pct')) and hp['rate_pct'] <= 100 and hp.get('scope') in (1, 2, 3, 4, 5, 6)))
        elif ok:
            ok = r.get('kind') == 'keep'
        check(loc, bool(ok), '拆招行：kind 只认 direct／keep，写明 basis；direct 要有定位、倍率、主属性、范围、段数')
    if 'easter_egg_excluded' in mech:
        for eid, ee in mech['easter_egg_excluded'].items():
            if str(eid).startswith('_'):
                continue
            loc = 'mechanics.easter_egg_excluded.' + str(eid)
            check(loc, re.fullmatch(r'[1-9][0-9]*', str(eid)) and isinstance(ee, dict)
                  and isinstance(ee.get('ref'), str) and bool(ee['ref'].strip())
                  and isinstance(ee.get('reason'), str) and bool(ee['reason'].strip()),
                  'D436 彩蛋排除须为正整数敌人号并写明 ref 与 reason')
    if 'enrage_warnings' in mech:
        troops_db = None
        if (DB_DIR / 'Troops.json').is_file():
            try:
                troops_db = json.loads((DB_DIR / 'Troops.json').read_text(encoding='utf-8'))
            except Exception:
                troops_db = None
        for sid, ew in mech['enrage_warnings'].items():
            ks = str(sid)
            if ks.startswith('_'):
                continue
            loc = 'mechanics.enrage_warnings.' + ks
            is_skill_key = re.fullmatch(r'[1-9][0-9]*', ks) is not None
            is_troop_key = re.fullmatch(r'troop_[1-9][0-9]*', ks) is not None
            ew_mode = ew.get('mode') if isinstance(ew, dict) else None
            ok_ew = (is_skill_key or is_troop_key) and isinstance(ew, dict) and ew_mode in ('live_warning', 'original_opening_hint', 'story_defeat_excluded')
            if ok_ew and ew_mode == 'story_defeat_excluded':
                eids = ew.get('enemy_ids')
                tids = ew.get('troop_ids')
                ok_ew = (isinstance(eids, list) and len(eids) >= 1 and all(_el_pos(x) for x in eids)
                         and isinstance(tids, list) and len(tids) >= 1 and all(_el_pos(x) for x in tids)
                         and isinstance(ew.get('note'), str) and bool(ew['note'].strip()))
            if ok_ew and ew_mode == 'live_warning':
                eids = ew.get('enemy_ids')
                tkind = ew.get('trigger_kind', 'force_skill')
                tids = ew.get('troop_ids')
                ok_ew = (isinstance(eids, list) and len(eids) >= 1 and all(_el_pos(x) for x in eids)
                         and tkind in ('force_skill', 'troop_wipe')
                         and ((tkind == 'force_skill' and is_skill_key) or (tkind == 'troop_wipe' and is_troop_key and isinstance(tids, list) and len(tids) >= 1 and all(_el_pos(x) for x in tids)))
                         and _el_pos(ew.get('trigger_turn')) and ew['trigger_turn'] >= 2
                         and _el_pos(ew.get('warn_turn'))
                         and _el_pos(ew.get('lead_turns')) and ew['warn_turn'] == ew['trigger_turn'] - ew['lead_turns']
                         and ew.get('once_per_battle') is True and 'repeat_every' not in ew
                         and isinstance(ew.get('warning_text'), str) and bool(ew['warning_text'].strip())
                         and isinstance(ew.get('ui_status'), str) and bool(ew['ui_status'].strip())
                         and 'ui_todo' not in ew)
                if ok_ew and isinstance(troops_db, list):
                    # T821：跨表核 Troops.json，配置 trigger_turn 须等于对应敌群页首次触发回合且 span==0（一场一次）
                    eid_set = {int(x) for x in eids}
                    tid_set = {int(x) for x in tids} if isinstance(tids, list) else None
                    matched_pages = []
                    for tr in troops_db:
                        if not isinstance(tr, dict):
                            continue
                        tr_id = int(tr.get('id', 0))
                        if tid_set is not None and tr_id not in tid_set:
                            continue
                        members = tr.get('members') or []
                        m_eids = [int(m.get('enemyId', 0)) for m in members if isinstance(m, dict)]
                        if not any(x in eid_set for x in m_eids):
                            continue
                        for pg in tr.get('pages') or []:
                            if not isinstance(pg, dict):
                                continue
                            cond = pg.get('conditions') or {}
                            if not cond.get('turnValid'):
                                continue
                            hit_page = False
                            if tkind == 'force_skill':
                                sid_int = int(ks)
                                for cmd in pg.get('list') or []:
                                    if isinstance(cmd, dict) and cmd.get('code') == 339:
                                        p = cmd.get('parameters') or []
                                        if len(p) >= 3 and int(p[0]) == 0 and int(p[2]) == sid_int:
                                            idx = int(p[1])
                                            if idx < 0 or (idx < len(m_eids) and m_eids[idx] in eid_set):
                                                hit_page = True
                                                break
                            else:
                                # troop_wipe：只认全队挂死亡（code 313 [0,0,0,1]）或直接结束（code 353），绝不把敌人自灭（code 333）误算成秒杀我方
                                for cmd in pg.get('list') or []:
                                    if not isinstance(cmd, dict):
                                        continue
                                    code = cmd.get('code')
                                    p = cmd.get('parameters') or []
                                    if code == 353 or (code == 313 and len(p) >= 4 and int(p[0]) == 0 and int(p[1]) == 0 and int(p[2]) == 0 and int(p[3]) == 1):
                                        hit_page = True
                                        break
                            if not hit_page:
                                continue
                            ta = int(cond.get('turnA', 0))
                            tb = int(cond.get('turnB', 0))
                            first_t = ta if tb == 0 else (ta if ta >= 1 else tb)
                            matched_pages.append((tr_id, int(pg.get('span', 0)), first_t))
                    ok_troop = (len(matched_pages) >= 1
                                and all(sp == 0 and ft == ew['trigger_turn'] for _, sp, ft in matched_pages))
                    check(loc + '.troop_sync', ok_troop,
                          'D436 秒杀配置须与敌群页首次触发回合一致且 span=0（一场一次），实测匹配=%s' % (matched_pages,))
            check(loc, ok_ew, 'D436 到点秒杀警告配置须合法（live_warning 须 once_per_battle=true、无 repeat_every、带 ui_status）')
    valid_affects = {'mhp', 'mmp', 'atk', 'def', 'mat', 'mdf', 'agi', 'luk'}
    if 'growth_skills' in mech:
        for sid, g in mech['growth_skills'].items():
            if str(sid).startswith('_'):
                continue
            loc = 'mechanics.growth_skills.' + str(sid)
            aff = g.get('affects') if isinstance(g, dict) else None
            check(loc, re.fullmatch(r'[1-9][0-9]*', str(sid)) and isinstance(g, dict)
                  and _el_pos(g.get('layer_pct')) and _el_pos(g.get('max_layers'))
                  and _el_pos(g.get('heal_pct')) and g['heal_pct'] <= 100
                  and isinstance(aff, list) and len(aff) >= 1 and all(x in valid_affects for x in aff),
                  '成长招须有正整数 layer_pct／max_layers／heal_pct(≤100) 与非空 affects 能力项列表')
            if str(sid) == '6104' and isinstance(aff, list):
                check(loc + '.affects', aff == ['mhp'], '6104 只加最大生命（mhp），不得乘到攻魔出伤（P2-1）')
    if 'lifesteal' in mech:
        ls = mech['lifesteal']
        check('mechanics.lifesteal', isinstance(ls, dict) and ls.get('basis') == 'max_hp_per_turn'
              and ls.get('ref') == 'D299'
              and (ls.get('pct') is None or (_el_nonneg(ls['pct']) and ls['pct'] <= 100)),
              'D299 吸血须为 max_hp_per_turn 且 pct 为 null 或 0～100 整数%')
        thc = ls.get('tier_heal_cap_pct') if isinstance(ls, dict) else None
        if thc is not None:
            check('mechanics.lifesteal.tier_heal_cap_pct', isinstance(thc, dict)
                  and all(k in ENEMY_LINE_TIERS and _el_nonneg(v) and v <= 100 for k, v in thc.items()),
                  '档位回血上限参考须为已知档位与 0～100 整数%')
    if 'target_hp_caps_pct' in mech:
        thp = mech['target_hp_caps_pct']
        mbt = thp.get('max_hp_by_tier') if isinstance(thp, dict) else None
        check('mechanics.target_hp_caps_pct', isinstance(thp, dict) and isinstance(mbt, dict)
              and all(k in ENEMY_LINE_TIERS and _el_nonneg(v) and v <= 25 for k, v in mbt.items())
              and thp.get('current_hp_max') == 50 and thp.get('current_hp_nonlethal') is True,
              '4.4 生命%封顶须为各档 ≤25%、当前生命 ≤50% 且不致死')
    return bad


def check_boss_list(_args) -> bool:
    """启封首领名单（T944）：启封打得到的敌人每只都归过「首领」或「不是」。新加敌人没归类就红，归类见 07_开发环境/启封首领名单.py。"""
    if not (DB_DIR / 'Enemies.json').is_file() or not (DB_DIR / 'Troops.json').is_file():
        print('跳过：没有转换产物，启封首领名单不核')
        return True
    try:
        spec = importlib.util.spec_from_file_location('boss_list', PROJECT.parent / '07_开发环境' / '启封首领名单.py')
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        bad = ['没归类：%s %s' % (i, n) for i, n in mod.unlisted().items()]
    except Exception as e:
        bad = ['能读入口清单并跑完：%s: %s' % (type(e).__name__, e)]
    return _report('t944_boss_list.json', '启封首领名单（多的跑 启封首领名单.py 看）', bad)


def check_placeholders(_args) -> bool:
    if not (DATA_DIR / 'actor_names.json').is_file():
        print('跳过：没有 actor_names.json')
        return True
    return _run_table('actor_names.json', lambda t: placeholder_rules(
        t, _load_opt('actor_notes.json') or {}, _load_opt('base_line.json') or {}, _load_opt('six_dim.json') or {}))
# 每张表一个检查函数：(名字, 函数(args) -> 是否通过)。词条表那张单加 affix_table 时往这里登记。
def resist_base_rules(table: dict) -> list:
    """resist_base.json（T889 启封防御公式只看抗性，XTianqiResist 读）：36 层都有、整数、随层不降；骑士场次的层号在 1～36（别的场次、地图读 enemy_line.json 的 floor_by，不在这张表里另写）。"""
    bad, check = _checker()
    base, std = table.get('base', {}), table.get('std_resist', {})
    want = [str(f) for f in range(1, 37)]
    for name, row in (('base', base), ('std_resist', std)):
        check('%s 是 1～36 层各一个正整数' % name, sorted(row) == sorted(want) and all(_is_int(v) and v > 0 for v in row.values()), sorted(set(want) ^ set(row)))
    if sorted(base) == sorted(want):
        drop = [f for f in range(2, 37) if base[str(f)] < base[str(f - 1)]]
        check('base 随层不降', not drop, drop)
    ok = lambda v: _is_int(v) and 1 <= v <= 36
    for k in ('horsemen',):
        wrong = {a: b for a, b in table.get(k, {}).items() if not ok(b)}
        check('%s 有值且层号在 1～36' % k, table.get(k) and not wrong, wrong)
    check('horsemen 三种场次齐', sorted(table.get('horsemen', {})) == ['body', 'shadow', 'survival'], sorted(table.get('horsemen', {})))
    fs = table.get('foe_set', {})
    ids = _db_ids('Enemies.json', None)
    wrong = {k: v for k, v in fs.items() if not k.isdigit() or (ids and int(k) not in ids) or not isinstance(v, list) or not all(ok(f) for f in v) or len(set(v)) != len(v)}
    check('foe_set 是 敌人号 → 不重复的层号数组（空＝哪层都算），敌人号在 Enemies.json 里', not wrong, wrong)
    extra = sorted(set(table) & {'maps', 'seals', 'troops', 'level_cap'})
    check('按哪层算不在这里另写一份', not extra, extra)
    return bad


def damage_kinds_rules(table: dict) -> list:
    """damage_kinds.json（T889、D511，XTianqiResist.type_of／mech_rate 读）：类型只有物理、魔法、真实；真实的每条要写理由，招不超过 3 个。"""
    bad, check = _checker()
    skills, mechs = table.get('skills', {}), table.get('mechs', {})
    for sid, r in skills.items():
        check('skills/%s 类型是 physical／magical／mixed／true，写了 name、why' % sid, sid.isdigit() and r.get('type') in ('physical', 'magical', 'mixed', 'true') and r.get('name') and r.get('why'), r)
    true_skills = [k for k, r in skills.items() if r.get('type') == 'true']
    check('真实伤害的招不超过 3 个', len(true_skills) <= 3, true_skills)
    check('keep 只写技能号、不和 skills 重复', all(k.isdigit() and v and k not in skills for k, v in table.get('keep', {}).items()), table.get('keep'))
    for k, r in mechs.items():
        check('mechs/%s 的 type、from、name' % k, r.get('type') in ('physical', 'magical', 'main', 'true') and r.get('from') in ('hit', 'stat', 'pct', 'true', 'def') and r.get('name'), r)
        check('mechs/%s 真实的 type 和 from 要一起写并写 why' % k, (r.get('type') == 'true') == (r.get('from') == 'true') and (r.get('type') != 'true' or r.get('why')), r)
    return bad


# ---- 直接扣血登记（T889 返工）：代码里每一处动生命的地方都要归过类 ----

MODES_DIR = DATA_DIR.parent
HP_LOSS_REG = Path(__file__).resolve().parent / '启封扣血登记.json'
HP_LOSS_KINDS = ('正式结算', '公共出口', '按面板', '从实扣折', '按生命比例', '真实', '自付代价', '不是伤害', '只在西游档')
_HP_WRITE = re.compile(r'''(?<![\w.])(?!r\.|r2\.|cost\.|out\.)[\w.\[\]]+\.hp\s*(?:-=|=(?!=))|(?<!func )\b(?:gain|_gain|set_resource|_set_resource)\((?!\w+,\s*"(?:mp|tp)")[^,()]*,\s*("hp"|resource|kind\b|str\((?:step|e)\.resource)|(?<!func )\b(?:gain_hp|execute_hp_damage|_execute_hp_damage|horseman_strike|qiling_strike|sequence_gain|_lose_hp|_derived_fixed)\(|\.set\((?:resource|"hp")''')
# 只会往上加、夹到上限的写法不用登记
_HP_UP = re.compile(r'\.hp\s*=\s*(?:(\w+)\.mhp\s*$|minf\((?:float\()?[\w.]+mhp\)?,\s*(?:float\()?[\w.]+\.hp\)?\s*\+|minf\([\w.]+\.hp,\s*[\w.]+mhp\))')


def hp_loss_sites(root: Path) -> dict:
    """{'core/x.gd::func': [代码行…]}：modes/xiyou 下（界面、转换产物除外）会让生命变少的写法"""
    out = {}
    for f in sorted(root.rglob('*.gd')):
        rel = f.relative_to(root).as_posix()
        if rel.split('/')[0] in ('ui', 'generated'):
            continue
        fn = ''
        for line in f.read_text(encoding='utf-8').splitlines():
            m = re.match(r'\t?(?:static )?func (\w+)', line)
            if m:
                fn = m.group(1)
                if not re.search(r':\s*return ', line):
                    continue
            code = re.sub(r'\s#.*', '', line).strip()
            if code.startswith('#') or _HP_UP.search(code) or not _HP_WRITE.search(code):
                continue
            out.setdefault('%s::%s' % (rel, fn), []).append(code)
    return out


def hp_loss_bodies(root: Path, keys) -> dict:
    out = {}
    for key in keys:
        rel, fn = key.split('::')
        f = root / rel
        m = re.search(r'^\t?(?:static )?func %s\(.*?(?=^\t?(?:static )?func |\Z)' % re.escape(fn), f.read_text(encoding='utf-8'), re.S | re.M) if f.is_file() else None
        out[key] = m.group(0) if m else ''
    return out


def hp_loss_rules(reg: dict, sites: dict, bodies: dict, mechs: dict) -> list:
    """每处都登记过、数目对得上；归「按面板」的函数里真的乘了抗性，写的 mechs 键在表里"""
    bad, check = _checker()
    rows = reg.get('sites', {})
    for key, lines in sites.items():
        row = rows.get(key)
        if row is None:
            bad.append('%s 直接改了生命，没登记：先想清楚过不过抗性，再写进 启封扣血登记.json。%s' % (key, ' ／ '.join(lines)[:200]))
            continue
        check('%s 登记 %s 处，代码里 %d 处' % (key, row.get('n'), len(lines)), row.get('n') == len(lines), ' ／ '.join(lines)[:200])
    for key, row in rows.items():
        check('%s 已经不在代码里，删掉登记' % key, key in sites)
        check('%s 的 kind、why' % key, row.get('kind') in HP_LOSS_KINDS and row.get('why'), row)
        for m in row.get('mechs', []):
            check('%s 写的 %s 不在 damage_kinds.json 的 mechs' % (key, m), m in mechs or (m.endswith(':') and any(k.startswith(m) for k in mechs)))
        if row.get('kind') == '按面板' and key in sites:
            check('%s 归按面板，函数里却没过抗性（mech_rate／strike_rate）' % key, re.search(r'mech_rate\(|strike_rate\(|XTianqiQiling\.settle\(', bodies.get(key, '')))
    return bad


def check_hp_loss(_args) -> bool:
    if not HP_LOSS_REG.is_file():
        print('不通过：没有 启封扣血登记.json')
        return False
    sites = hp_loss_sites(MODES_DIR)
    bad = hp_loss_rules(json.loads(HP_LOSS_REG.read_text(encoding='utf-8')), sites, hp_loss_bodies(MODES_DIR, sites), _load_opt('damage_kinds.json').get('mechs', {}))
    print('直接扣血登记：%d 个函数，%s' % (len(sites), '通过' if not bad else '%d 条不通过' % len(bad)))
    for b in bad:
        print('  ' + b)
    return not bad


CHECKS = [
    ('hp_loss', check_hp_loss),
    ('jinran', check_jinran),
    ('balance_table', lambda args: check_balance_table(args.params)),
    ('horsemen', lambda args: check_horsemen(args.params)),
    ('war_line', check_war_line),
    ('famine_line', lambda _args: check_line('famine')),
    ('plague_line', lambda _args: check_line('plague')),
    ('death_line', lambda _args: check_line('death')),
    ('summit', check_summit),
    ('seg_alien', check_seg_alien),
    ('gear_table', check_gear_table),
    ('note_tags', check_note_tags),
    ('affix_text', lambda args: check_affix_text(args.affix_text)),
    ('rewards', check_rewards),
    ('affix_slots', check_affix_slots),
    ('skill_level', check_skill_level),
    ('skill_peak', check_skill_peak),
    ('skill_categories', check_skill_categories),
    ('qiyin_gear', lambda _args: check_qiyin('gear')),
    ('qiyin_drop', lambda _args: check_qiyin('drop')),
    ('qiyin_dragon', lambda _args: check_qiyin('dragon')),
    ('qiyin_altar', lambda _args: check_qiyin('altar')),
    ('qiyin_refs', check_qiyin_refs),
    ('skill_rework', check_skill_rework),
    ('permanent_timed', check_permanent_timed),
    ('seq_phase', check_seq_phase),
    ('seq_states', check_seq_states),
    ('turns_tick', check_turns_tick),
    ('skill_overrides', check_skill_overrides),
    ('enemy_line', lambda _args: _run_table('enemy_line.json', enemy_line_rules)),
    ('resist_base', lambda _args: _run_table('resist_base.json', resist_base_rules)),
    ('damage_kinds', lambda _args: _run_table('damage_kinds.json', damage_kinds_rules)),
    ('elements_table', check_elements_table),
    ('enemy_nature', check_enemy_nature),
    ('actor_nature', check_actor_nature),
    ('reforge', check_reforge),
    ('alien_gear', check_alien_gear),
    ('abyss_shelves', check_abyss_shelves),
    ('abyss_gear', check_abyss_gear),
    ('abyss_weapons', check_abyss_weapons),
    ('abyss_six', lambda _args: _run_table('abyss_six.json', abyss_six_rules)),
    ('qiyin_equip', check_qiyin_equip),
    ('qiyin_show', check_qiyin_show),
    ('qiyin_dragon_run', check_qiyin_dragon_run),
    ('base_line', check_base_line),
    ('gear_base', check_gear_base),
    ('ledger_phase4', check_ledger_phase4),
    ('combat_rules_phase4', check_combat_rules_phase4),
    ('enemy_xparam_cap', check_enemy_xparam_cap),
    ('single_hit_cap', check_single_hit_cap),
    ('abs_rescale', check_abs_rescale),
    ('brand', check_brand),
    ('guardian_params', check_guardian_params),
    ('growth', check_growth),
    ('six_dim', check_six_dim),
    ('xinmo_traits', check_xinmo_traits),
    ('drop_table', check_drop_table),
    ('drop_fx', check_drop_fx),
    ('gojo_trials', check_gojo_trials),
    ('money_table', check_money_table),
    ('ring_styles', check_ring_styles),
    ('breaker_weapons', check_breaker_weapons),
    ('trumpet', check_trumpet),
    ('weak_affix_table', check_weak_affix_table),
    ('secret_books', check_secret_books),
    ('general_books', check_general_books),
    ('gear_elem_amp', check_gear_elem_amp),
    ('off_table', check_off_table),
    ('suit_template', check_suit_template),
    ('suit_single_fixed', check_suit_single_fixed),
    ('runewords', check_runewords),
    ('actor_notes', check_actor_notes),
    ('actor_refs', check_actor_refs),
    ('actor_names', lambda _args: _run_table('actor_names.json', lambda t: actor_names_rules(t)
                                             + actor_names_leftover_rules(t, _load_opt('skill_rework.json')))),
    ('placeholders', check_placeholders),
    ('boss_list', check_boss_list),
    ('opening_fold_table', lambda _args: _run_table('opening_fold_table.json', opening_fold_table_rules)),
]


def opening_fold_table_rules(table: dict) -> list:
    bad = []
    if not isinstance(table.get('entries'), list) or not table['entries']:
        return ['entries 必须是非空数组']
    if not isinstance(table.get('unified_line_rule'), str) or '1460' not in table['unified_line_rule']:
        bad.append('unified_line_rule 必须写明敌人统一线不许再乘本表且不许再算 1460')
    exempt = set(table.get('exempt_troops', []))
    if not ({270, 826} <= exempt):
        bad.append('exempt_troops 必须包含 270（秃头男）与 826（木桩）')
    seen = set()
    for i, row in enumerate(table['entries']):
        if not isinstance(row, dict):
            bad.append('entries[%d] 不是对象' % i)
            continue
        tid, eid = row.get('troop_id'), row.get('enemy_id')
        if not isinstance(tid, int) or not isinstance(eid, int) or tid <= 0 or eid <= 0:
            bad.append('entries[%d] troop_id/enemy_id 须为正整数' % i)
            continue
        if tid in exempt:
            bad.append('entries[%d] 含豁免敌群 %d' % (i, tid))
        if row.get('ref', 'qiyin') not in ('qiyin', 'hongjun'):  # 同一敌群的特殊场：七印里副本、34 层鸿钧（XTianqiOpeningFold.row_key）
            bad.append('entries[%d].ref 只认 qiyin、hongjun' % i)
        key = (tid, eid, row.get('ref', ''))
        if key in seen:
            bad.append('entries[%d] 重复 (%d,%d)' % (i, tid, eid))
        seen.add(key)
        for f in ('hp_mult', 'atk_mult', 'def_mult', 'agi_mult'):
            v = row.get(f)
            if not isinstance(v, (int, float)) or isinstance(v, bool) or v <= 0 or v > 20:
                bad.append('entries[%d].%s 越界：%r' % (i, f, v))
        if not isinstance(row.get('sources'), list) or not row['sources']:
            bad.append('entries[%d].sources 必须非空' % i)
        if not isinstance(row.get('parts'), dict) or not row['parts']:
            bad.append('entries[%d].parts 必须非空' % i)
            continue
        for k, p in row['parts'].items():  # hp_dr＝打怪各入口统一读的折血倍率，缺了会按 1 算、吸血直伤全错
            if not isinstance(p, dict) or not isinstance(p.get('hp_dr'), (int, float)) or p['hp_dr'] < 1:
                bad.append('entries[%d].parts.%s 缺 hp_dr 或小于 1' % (i, k))
            elif not all(isinstance(v, (int, float)) and 0 < v <= 200 for v in p.get('out', {}).values()):
                bad.append('entries[%d].parts.%s.out 越界' % (i, k))
            elif not all(isinstance(v, (int, float)) and 0 < v <= 1e6 for v in p.get('flat', {}).values()):
                bad.append('entries[%d].parts.%s.flat 越界' % (i, k))
            elif 'layer' in p and (k != 'A5' or p['layer'] != 1 or p.get('def', 1) <= 1):  # 双防里含一层「全属性 +1」
                bad.append('entries[%d].parts.%s.layer 只能是 A5 且 def 大于 1 时写 1' % (i, k))
    return bad


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description='天启篇数据表校验')
    ap.add_argument('--params', help='设计仓库的 重制设定/数值测算/参数.json；不给就跳过和参数的对照')
    ap.add_argument('--affix-text', help='换一份 affix_text.json 检查（反向验证用）；不给就查工程里那份')
    ap.add_argument('--sync-luck', action='store_true', help='按基准线表重写 balance_table.json 的标准幸运锚点，然后退出（T1020）')
    args = ap.parse_args(argv)
    if args.sync_luck:
        sync_luck()
        return 0
    ok = True
    for name, fn in CHECKS:
        ok = fn(args) and ok
    print('天启篇数据校验：' + ('全部通过' if ok else '有不通过'))
    return 0 if ok else 1


if __name__ == '__main__':
    sys.exit(main())
