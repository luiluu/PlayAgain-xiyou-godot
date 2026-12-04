#!/usr/bin/env python3
"""T564：天启篇装备招批 3（被动／光环／功能主动 297+1 招按被动预算折算＋烧火棍终伤压平）。

默认只检查，--write 写进 skill_rework.json（只替换／追加本单行，其余原样不动）。
口径依据：
- T445 通用书被动样板（天启篇通用书生成.py）：单招等效增伤保守上界 ≤ +15%（整数定点连乘），固定属性转百分比，TP 上限 ≤ +20，掉率／金钱 ≤ +10%，资源减耗 ≤ -10%。
- 全队光环（CodexAura／Share:ShareSkill）对齐 affix_table.json（1/2/3/6%、防御与集中 2/3/5/10%、庇护承伤 -1/-2/-3/-6%、恢复 1/2/3/6% 对齐 damage_ledger.regen.aura_pct=6）；全队光环不留再动／再释放（技能重构 v0.3 §一.6.3）。
- 未归类套装被动（suit_skill）对齐 suit_template.json／damage_ledger（2/3/5+ 件：伤害与减伤 5/10/15%，回血 ≤ 5%）。
- 固定减伤 passiveHarmRe 全部去掉，折算为百分比承伤（passiveSPBST6/7）；固定属性 passivePBST／passivePBSTEX 全部转百分比；武器／防具放大 passiveWPNM／passiveARMM 转 5%～10%；专属 SkillPass 封顶 20%（同 T549 绝世好剑／猫爪／墨锐先例；7328 觉醒:爱莉依设计稿移除 SkillPass）。
- 功能主动 7 招（含 R1 补入的 849 石中剑）按技能重构 v0.3 §一.3 治疗／增益／减益标准重定，并联动改写高危状态（801 雷火充能 +200%→+20%、414 屠龙之吼承伤 -50%→-20%、381 不死蚩尤去百倍血量反伤脚本、71/78/133/533/599/600/601/602/722～730）。
- 烧火棍（weapon:1552）：按 damage_ledger 固定词条终伤额度（equip.bonus_pct=10）压到 <passiveHarmRi:10> 并同步卡面，清掉 PENDING_CLASS_A。
- 附则 E：系数与百分比一律整数；卡面写清「物防」「魔防」（Kyo 12-02），不写模糊的「防御」「双防」。
- 所有技能行带 actor_only: True（T549 R1 P1-1），只对天启篇我方生效，西游档与敌方零改动。
"""

from __future__ import annotations

import argparse
from collections import defaultdict
import importlib.util
import json
from math import prod
from pathlib import Path
import re

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent / '01_Godot工程' / 'modes' / 'xiyou'
DATA = ROOT / 'tianqi_data'
DB = ROOT / 'generated' / 'db'
TAG = 'T564'

# 永久非改写项：5 空壳＋2 测试套装（在漏项扫描脚本显式记入 dropped）
SHELL_IDS = frozenset({1982, 3676, 6289, 7434, 7435})
TEST_SUIT_IDS = frozenset({1926, 1936})
# 已由 XMagicWeapon.TIANQI_SKIP_LEARN_SKILL 停用的 4 招：写入干净的禁用说明并清 StartPushState
SKIP_MAGIC_WEAPON_IDS = frozenset({7510, 7511, 7512, 7513})
# 7 招功能主动（原批 3 的 6 招＋T549 R1 补入的 849 石中剑）
FUNC_ACTIVE_IDS = frozenset({546, 779, 849, 2250, 3627, 4717, 6248})

STAT_NAMES = ('最大生命', '最大魔法', '物理攻击', '物防', '魔法攻击', '魔防', '敏捷', '幸运')
XPARAM_NAMES = (
    '命中率', '物理闪避率', '暴击率', '暴击闪避率', '魔法闪避率',
    '魔法反射率', '反击率', '每回合生命回复', '每回合魔法回复', '每回合 TP 回复',
)
COND_NAMES = {
    'HPUP': '生命值不低于', 'HPLW': '生命值不高于',
    'MPUP': '魔法值不低于', 'MPLW': '魔法值不高于',
    'TPUP': 'TP 不低于', 'TPLW': 'TP 不高于',
}

TAG_RE = re.compile(r'<\s*([A-Za-z][A-Za-z0-9_ ]*?)(?:\s*:\s*([^>\n]+))?>')
META_SKIP = {'quality', 'ici', 'Hide in Battle', 'Cast Animation', 'Port1227Source', 'Share', 'CodexAura', 'TeamA'}

# 4856～4891 Mod 特效光环 I～IV（严格对齐 affix_table.json 1/2/3/6% 与 2/3/5/10% 梯次，避 4）
AURA_SERIES: dict[int, dict] = {}


def _reg_series(start: int, builder):
    for rank in range(4):
        AURA_SERIES[start + rank] = builder(rank)


_reg_series(4856, lambda r: {
    'tags': {'passivePBST2': f'{(1, 2, 3, 6)[r]}%', 'passivePBST6': f'{(1, 2, 3, 6)[r]}%', 'passiveXPBST2': f'{(1, 2, 3, 6)[r]}%'},
    'desc': [f'效果：全队物理攻击、敏捷、暴击率 +{(1, 2, 3, 6)[r]}%'],
})
_reg_series(4860, lambda r: {
    'tags': {'passiveSPBST6': f'-{(1, 2, 3, 6)[r]}%', 'passiveSPBST7': f'-{(1, 2, 3, 6)[r]}%'},
    'desc': [f'效果：全队承受伤害 −{(1, 2, 3, 6)[r]}%'],
})
_reg_series(4864, lambda r: {
    'tags': {'passivePBST3': f'{(2, 3, 5, 10)[r]}%', 'passivePBST5': f'{(2, 3, 5, 10)[r]}%'},
    'desc': [f'效果：全队物防、魔防 +{(2, 3, 5, 10)[r]}%'],
})
_reg_series(4868, lambda r: {
    'tags': {'passiveXPBST0': f'{(2, 3, 5, 10)[r]}%'},
    'desc': [f'效果：全队命中率 +{(2, 3, 5, 10)[r]}%'],
})
_reg_series(4872, lambda r: {
    'tags': {'passiveXPBST1': f'{(1, 2, 3, 6)[r]}%', 'passiveXPBST3': f'{(1, 2, 3, 6)[r]}%',
             'passiveXPBST4': f'{(1, 2, 3, 6)[r]}%', 'passiveXPBST5': f'{(1, 2, 3, 6)[r]}%'},
    'desc': [f'效果：全队物理闪避率、暴击闪避率、魔法闪避率、魔法反射率 +{(1, 2, 3, 6)[r]}%'],
})
_reg_series(4876, lambda r: {
    'tags': {'passivePBST4': f'{(1, 2, 3, 6)[r]}%', 'passivePBST6': f'{(1, 2, 3, 6)[r]}%', 'passiveXPBST2': f'{(1, 2, 3, 6)[r]}%'},
    'desc': [f'效果：全队魔法攻击、敏捷、暴击率 +{(1, 2, 3, 6)[r]}%'],
})
_reg_series(4880, lambda r: {
    'tags': {'passiveXPBST2': f'{(1, 2, 3, 6)[r]}%', 'passiveCrHarmRi': f'{(2, 3, 6, 12)[r]}'},
    'desc': [f'效果：全队暴击率 +{(1, 2, 3, 6)[r]}%，暴击伤害 +{(2, 3, 6, 12)[r]}%'],
})
_reg_series(4884, lambda r: {
    'tags': {'passiveXPBST7': f'{(1, 2, 3, 6)[r]}%', 'passiveXPBST8': f'{(1, 2, 3, 6)[r]}%', 'passiveXPBST9': f'{(1, 2, 3, 6)[r]}'},
    'desc': [f'效果：全队每回合回复 {(1, 2, 3, 6)[r]}% 最大生命、{(1, 2, 3, 6)[r]}% 最大魔法与 {(1, 2, 3, 6)[r]} TP'],
})
_reg_series(4888, lambda r: {
    'tags': {'passivePBST6': f'{(1, 2, 3, 6)[r]}%'},
    'desc': [f'效果：全队敏捷 +{(1, 2, 3, 6)[r]}%'],
})

# 参宝养生光环 I～IV（3528/3599/3601/4714）对齐恢复光环梯次 1/2/3/6%
for _sid, _v in ((3528, 1), (3599, 2), (3601, 3), (4714, 6)):
    AURA_SERIES[_sid] = {
        'tags': {'passiveXPBST7': f'{_v}%', 'passiveXPBST8': f'{_v}%', 'passiveXPBST9': f'{_v}'},
        'desc': [f'效果：全队每回合回复 {_v}% 最大生命、{_v}% 最大魔法与 {_v} TP'],
    }
# 参宝躺平光环 I～IV（3527/3598/3600/4713）对齐庇护光环梯次 -1/-2/-3/-6%
for _sid, _v in ((3527, 1), (3598, 2), (3600, 3), (4713, 6)):
    AURA_SERIES[_sid] = {
        'tags': {'passiveSPBST6': f'-{_v}%', 'passiveSPBST7': f'-{_v}%'},
        'desc': [f'效果：全队承受伤害 −{_v}%'],
    }

# 神话特效匿名词条档位（5944～5958、5966）：严格对齐 T445／掉落／TP 预算
MYTH_SERIES: dict[int, dict] = {
    5944: {'tags': {'passiveIRUP': '5'}, 'desc': ['效果：物品掉落率 +5%']},
    5945: {'tags': {'passiveIRUP': '8'}, 'desc': ['效果：物品掉落率 +8%']},
    5946: {'tags': {'passiveIRUP': '10'}, 'desc': ['效果：物品掉落率 +10%']},
    5947: {'tags': {f'passiveARMM{i:02d}': '5%' for i in range(1, 13)}, 'desc': ['效果：穿戴任意防具时，防具基础属性 +5%']},
    5948: {'tags': {f'passiveARMM{i:02d}': '8%' for i in range(1, 13)}, 'desc': ['效果：穿戴任意防具时，防具基础属性 +8%']},
    5949: {'tags': {f'passiveARMM{i:02d}': '10%' for i in range(1, 13)}, 'desc': ['效果：穿戴任意防具时，防具基础属性 +10%']},
    5950: {'tags': {f'passiveWPNM{i:02d}': '5%' for i in range(1, 13)}, 'desc': ['效果：装备任意武器时，武器基础属性 +5%']},
    5951: {'tags': {f'passiveWPNM{i:02d}': '8%' for i in range(1, 13)}, 'desc': ['效果：装备任意武器时，武器基础属性 +8%']},
    5952: {'tags': {f'passiveWPNM{i:02d}': '10%' for i in range(1, 13)}, 'desc': ['效果：装备任意武器时，武器基础属性 +10%']},
    5953: {'tags': {'passiveEXTTP': '10'}, 'desc': ['效果：TP 上限 +10']},
    5954: {'tags': {'passiveEXTTP': '12'}, 'desc': ['效果：TP 上限 +12']},
    5955: {'tags': {'passiveEXTTP': '15'}, 'desc': ['效果：TP 上限 +15']},
    5956: {'tags': {'passiveEXTTP': '20'}, 'desc': ['效果：战斗结束保留 TP，TP 上限 +20']},
    5957: {'tags': {}, 'desc': ['效果：所有攻击必定命中']},
    5958: {'tags': {'passiveIRUP': '10', 'passiveGRUP': '10', 'passiveSPBST9': '10%'}, 'desc': ['效果：物品掉落率 +10%，精魂／金钱获取 +10%，经验获取 +10%']},
    5966: {'tags': {'passiveEXTTP': '20'}, 'desc': ['效果：战斗结束保留 TP，TP 上限 +20']},
    5967: {'tags': {'passiveIRUP': '10'}, 'desc': ['效果：物品掉落率 +10%']},
}

# 手工定点条目：7 招功能主动＋高危／特殊被动（如专属装备被动、不死蚩尤、空标记被动等）
MANUAL_SKILLS: dict[int, dict] = {
    # ---- 7 招功能主动 ----
    546: {
        'name': 'PUA', 'kind': '治疗', 'heal': {'mhp_pct': 0.1}, 'mp_pct': 15, 'tp': 0,
        'header': {'对象': '全体友方'},
        'desc': ['效果：恢复全体友方 10% 最大生命，并附加「PUA」（物理攻击、魔法攻击 +10%，3回合）', '消耗：最大魔法15%'],
        '_note': f'{TAG} 功能主动：原 550+魔攻×2 → 全体治疗 10%（技能重构 v0.3 §一.3），沿用已改写状态 31，耗最大魔法 15%',
    },
    779: {
        'name': '短暂能量', 'kind': '功能', 'mp': 0, 'tp': 0, 'cooldown': 6,
        'effects': [{'code': 12, 'dataId': 0, 'value1': 0.2, 'value2': 0}],
        'header': {'对象': '单个友方', '冷却时间': '6回合'},
        'desc': ['效果：为一名友方恢复 20% 最大魔法，并附加「短暂能量」（魔法攻击 +10%，3回合）', '冷却：6回合'],
        '_note': f'{TAG} 功能主动：原固定回 3000 魔法＋状态 71 魔攻 +150 → 20% 最大魔法＋状态 71 改魔法攻击 +10%（3回合），冷却 6',
    },
    849: {
        'name': '石中剑', 'kind': '普攻', 'mp': 0, 'tp': 0,
        'seq': [{'op': 'replace_cmd', 'match': 'Tp +35', 'to': 'Tp +20'}],
        'desc': ['效果：普通攻击变为拔出石中剑：进入防御状态，回复 20 TP，并获得「石中剑」（物理伤害 +15%，3回合）'],
        '_note': f'{TAG} 功能主动·替换普攻（T549 R1 P2-2）：石中剑原回 35 TP＋物理伤 +25% → 回 20 TP＋状态 78 物理伤害 +15%（3回合）＋防御',
    },
    2250: {
        'name': '能量修补', 'kind': '普攻', 'mp': 0, 'tp': 0,
        'effects': [{'code': 13, 'dataId': 0, 'value1': 20, 'value2': 0}],
        'header': {'对象': '单个友方', '伤害属性': '无', '冷却时间': '无'},
        'desc': ['效果：普通攻击变为为一名友方回复 20 TP'],
        '_note': f'{TAG} 功能主动·替换普攻：原单体回 30 TP（旧卡面误写治疗）→ 20 TP 并纠正卡面',
    },
    3627: {
        'name': '狮子之舞*极', 'kind': '功能', 'mp_pct': 15, 'tp': 0, 'cooldown': 3,
        'effects': [{'code': 13, 'dataId': 0, 'value1': 30, 'value2': 0}],
        'header': {'对象': '全体友方', '冷却时间': '3回合'},
        'desc': ['效果：全体友方回复 30 TP，并附加「捕猎之姿」（伤害 +10%，3回合）', '消耗：最大魔法15%', '冷却：3回合'],
        '_note': f'{TAG} 功能主动：原全队回 75 TP＋5 回合捕猎之姿、无冷却 → 30 TP＋状态 533 缩至 3 回合、冷却 3、耗最大魔法 15%',
    },
    4717: {
        'name': '雷火充能', 'kind': '功能', 'mp': 0, 'tp': 0, 'cooldown': 6,
        'header': {'冷却时间': '6回合', '对象': '自身'},
        'desc': ['效果：进入防御状态并获得「雷火充能」（火焰、雷电伤害 +20%，3回合）', '冷却：6回合'],
        '_note': f'{TAG} 高危功能主动：状态 801 雷火伤害 +200% → +20%（3回合），防御保留，冷却 6',
    },
    6248: {
        'name': '屠龙之吼', 'kind': '功能', 'mp_pct': 10, 'tp': 0, 'cooldown': 3,
        'header': {'对象': '自身'},
        'desc': ['效果：获得「破阵——挑衅」（受到攻击概率 ×5，承受伤害 −20%，3回合）', '消耗：最大魔法10%', '冷却：3回合'],
        '_note': f'{TAG} 功能主动：原无冷却、状态 414 承伤 −50% → 冷却 3、耗最大魔法 10%，状态 414 承伤压至 −20%（3回合）',
    },
    # ---- 特殊／高危被动手工定点 ----
    210: {
        'name': '格斗家', 'kind': '被动',
        'note_remove': ['passiveXPBST\\d+', 'SkETypeHarmRi\\d+'],
        'note_add': '\n<passiveXPBST0:2%>\n<passiveXPBST1:2%>\n<SkETypeHarmRi5:10%>',
        'desc': ['效果：命中率 +2%，物理闪避率 +2%，装备拳套时的技能伤害 +10%'],
        '_note': f'{TAG} 装备／角色共用被动（维利亦原生学会）：原值已低于预算，保持命中 +2%、闪避 +2%、拳套 +10%',
    },
    1314: {
        'name': '套装:世界树赐福(2)', 'kind': '被动',
        'note_remove': ['RecPushState\\d+'],
        'note_add': '\n<RecPushState0133:20%>',
        'desc': ['效果：受到伤害时有 20% 概率获得「世界树赐福」（六维属性 +5%，伤害 +5%，暴击伤害 +5%，3回合）'],
        '_note': f'{TAG} 套装被动：受击触发率 100%→20%，联动改写状态 133 去固定 +50 改为 +5% 六维与 +5% 终伤／爆伤',
    },
    1638: {
        'name': '恶魔诅咒', 'kind': '被动',
        'note_sub': [['(?s)<BuffTimeReduce>.*?</BuffTimeReduce>', '<BuffTimeReduce>\n诅咒:20%\n</BuffTimeReduce>']],
        'desc': ['效果：造成伤害时有 20% 概率使目标身上诅咒类状态持续时间 +1 回合'],
        '_note': f'{TAG} 套装功能被动：诅咒延长概率 40%→20%',
    },
    1870: {
        'name': '套装:铁将军的下装(2)', 'kind': '被动',
        'note_remove': ['AgainUseAll', 'passiveHarmRe\\d+'],
        'note_add': '\n<passiveSPBST6:-5%>\n<passiveSPBST7:-5%>',
        'desc': ['效果：承受伤害 −5%'],
        '_note': f'{TAG} 高危套装被动：去 AgainUseAll 与固定减伤 500 → 2 件套承伤 −5%',
    },
    1882: {
        'name': '智多星', 'kind': '被动',
        'note_remove': ['AgainUseMf'],
        'note_add': '\n<passivePBST4:8%>',
        'desc': ['效果：魔法攻击 +8%'],
        '_note': f'{TAG} 套装被动：去未预算 AgainUseMf 10% → 魔法攻击 +8%',
    },
    1887: {
        'name': '善咒', 'kind': '被动',
        'note_remove': ['AgainUseAll', 'ConsumeReduceAll', 'passiveCrHarmRi'],
        'note_add': '\n<ConsumeReduceAll:10%>\n<passiveCrHarmRi:10>',
        'desc': ['效果：资源消耗 −10%，暴击伤害 +10%'],
        '_note': f'{TAG} 高危套装被动：去 AgainUseAll 10%，减耗 25%→10%，爆伤 25%→10%',
    },
    1907: {
        'name': '逆转乾坤', 'kind': '被动',
        'note_remove': ['AgainUseAll'],
        'note_add': '\n<passiveHarmRi:10>',
        'desc': ['效果：伤害 +10%'],
        '_note': f'{TAG} 高危套装被动：去 AgainUseAll 10% → 最终伤害 +10%',
    },
    1909: {
        'name': '随心铁杆兵', 'kind': '被动',
        'desc': ['效果：装备矛时可施放所有战技'],
        '_note': f'{TAG} 专属法宝功能被动（金果棒，设计稿 v0.3 保留 SkETypeAll:9）',
    },
    1910: {
        'name': '三头六臂', 'kind': '被动',
        'note_remove': ['AgainUseAll', 'passiveAPLUS'],
        'note_add': '\n<passiveHarmRi:10>',
        'desc': ['效果：伤害 +10%'],
        '_note': f'{TAG} 高危套装被动：去 AgainUseAll 与 passiveAPLUS 各 10% → 最终伤害 +10%',
    },
    2184: {
        'name': '白马过隙', 'kind': '被动',
        'note_remove': ['passiveAPLUS'],
        'note_add': '\n<passivePBST6:10%>',
        'desc': ['效果：敏捷 +10%'],
        '_note': f'{TAG} 坐骑被动（嘶风逐日驹）：去 passiveAPLUS 10% → 敏捷 +10%',
    },
    2467: {
        'name': '高级无畏光环', 'kind': '光环',
        'desc': ['效果：全队免疫混乱、魅惑、激怒、睡眠'],
        '_note': f'{TAG} 异常免疫光环（纯功能 passiveSTREG，保留）',
    },
    3608: {
        'name': '套装:奥数璀璨(4)', 'kind': '被动',
        'note_remove': ['SkillPass\\d+'],
        'note_add': '\n<SkillPass0282:10%>\n<SkillPass0288:10%>\n<SkillPass0289:10%>\n<SkillPass8087:10%>',
        'desc': ['效果：「奥术飞弹」「奥术冲击」「奥术弹幕」等技能伤害 +10%'],
        '_note': f'{TAG} 高危套装被动：4 件套专属 SkillPass +500% → +10%',
    },
    3609: {
        'name': '套装:奥数璀璨(6)', 'kind': '被动',
        'note_remove': ['SkillPass\\d+'],
        'note_add': '\n<SkillPass0282:15%>\n<SkillPass0288:15%>\n<SkillPass0289:15%>\n<SkillPass8087:15%>',
        'desc': ['效果：「奥术飞弹」「奥术冲击」「奥术弹幕」等技能伤害 +15%，普通攻击次数 +1'],
        '_note': f'{TAG} 高危套装被动：6 件套专属 SkillPass +1000% → +15%（保留状态 524 普攻次数 +1）',
    },
    3617: {
        'name': '套装:北斗神拳(2)', 'kind': '被动',
        'note_remove': ['SkillPass\\d+'],
        'note_add': '\n<SkillPass2799:10%>',
        'desc': ['效果：「第一式：崩山」伤害 +10%'],
        '_note': f'{TAG} 高危套装被动：2 件套专属 SkillPass +300% → +10%',
    },
    3618: {
        'name': '套装:北斗神拳(4)', 'kind': '被动',
        'note_remove': ['SkillPass\\d+'],
        'note_add': '\n<SkillPass2800:15%>',
        'desc': ['效果：「第二式：断海」伤害 +15%'],
        '_note': f'{TAG} 高危套装被动：4 件套专属 SkillPass +300% → +15%',
    },
    3619: {
        'name': '套装:北斗神拳(6)', 'kind': '被动',
        'note_remove': ['SkillPass\\d+'],
        'note_add': '\n<SkillPass2801:20%>',
        'desc': ['效果：「第三式：诛神」伤害 +20%'],
        '_note': f'{TAG} 高危套装被动：6 件套专属 SkillPass +300% → +20%',
    },
    3846: {
        'name': '套装:树界风灵(5)', 'kind': '被动',
        'note_remove': ['passiveAPLUS', 'ConsumeReduce\\w+'],
        'note_add': '\n<ConsumeReduceMf:15%>\n<ConsumeReduceZj:15%>\n<passiveHarmRi:10>',
        'desc': ['效果：魔法与战技消耗 −15%，伤害 +10%'],
        '_note': f'{TAG} 套装 5 件被动：去 passiveAPLUS 20%，减耗压至 −15% 并补最终伤害 +10%',
    },
    3850: {
        'name': '套装:神圣信仰(5)', 'kind': '被动',
        'note_remove': ['ConsumeReduce\\w+', 'PushState\\d+', 'passiveCrHarmRi'],
        'note_add': '\n<ConsumeReduceMf:15%>\n<passiveCrHarmRi:15>\n<PushState0599:20%>',
        'desc': ['效果：魔法消耗 −15%，暴击伤害 +15%，造成伤害时有 20% 概率附加「神圣击破」（物防、魔防 −10%，3回合）'],
        '_note': f'{TAG} 套装 5 件被动：减耗 20%→15%，爆伤 50%→15%，附加率 100%→20%，联动改写状态 599 物防魔防 −10%',
    },
    3852: {
        'name': '套装:黑暗降临(5)', 'kind': '被动',
        'note_remove': ['passiveCrHarmRi', 'PushState\\d+'],
        'note_add': '\n<passiveCrHarmRi:15>\n<PushState0600:20%>',
        'desc': ['效果：暴击伤害 +15%，造成伤害时有 20% 概率附加「暗影湮灭」（物理闪避率、暴击闪避率、魔法闪避率 −10%，3回合）'],
        '_note': f'{TAG} 套装 5 件被动：爆伤压至 15%，附加率 100%→20%，联动改写状态 600 减益 −10%',
    },
    3853: {
        'name': '套装:九天玄女(3)', 'kind': '被动',
        'note_remove': ['passiveELUP\\d+'],
        'note_add': '\n<passiveELUP10:15%>',
        'desc': ['效果：治疗效果 +15%，免疫诅咒'],
        '_note': f'{TAG} 套装 3 件被动：治疗效果 +35% → +15%，保留诅咒免疫',
    },
    3854: {
        'name': '套装:九天玄女(5)', 'kind': '被动',
        'note_remove': ['RecPushState\\d+'],
        'note_add': '\n<RecPushState0601:20%>',
        'desc': ['效果：受到伤害时有 20% 概率获得「神赐」（六维属性 +5%，伤害 +5%，暴击伤害 +10%，3回合）'],
        '_note': f'{TAG} 套装 5 件被动：受击触发率 100%→20%，联动改写状态 601 去固定 +150',
    },
    3855: {
        'name': '套装:古代遗迹(2)', 'kind': '被动',
        'desc': ['效果：战斗结束保留 TP'],
        '_note': f'{TAG} 套装 2 件功能被动（passivePRETP，保留）',
    },
    3856: {
        'name': '套装:黄金律法(3)', 'kind': '光环',
        'desc': ['效果：全队获得「黄金律法」（承受伤害 −5%）'],
        '_note': f'{TAG} 套装 3 件光环入口（ShareSkill:3868，目标 3868 已同步改写为承受伤害 −5%）',
    },
    3857: {
        'name': '套装:黄金律法(5)', 'kind': '被动',
        'note_remove': ['Element Amplify \\d+'],
        'note_add': '\n' + '\n'.join(f'<passiveELUP{e:02d}:15%>' for e in (1, 2, 4, 5, 6, 7, 8, 9)),
        'desc': ['效果：物理、火焰、大地、雷电、自然、奥术、神圣、黑暗伤害 +15%，开战获得「回能」（每回合 TP 回复 +10，3回合）'],
        '_note': f'{TAG} 高危套装 5 件被动：清原版仅显示不进战斗的 Element Amplify +50%，改为 passiveELUP 8系 +15% 使战斗与卡面一致，联动改写状态 602 回能 +30%→+10%',
    },
    3863: {
        'name': '套装:上古黄金(3)', 'kind': '被动',
        'note_remove': ['passiveEXTTP'],
        'note_add': '\n<passiveEXTTP:20>',
        'desc': ['效果：TP 上限 +20，普通攻击次数 +1'],
        '_note': f'{TAG} 高危套装 3 件被动：TP 上限 100→20（保留状态 524 普攻次数 +1）',
    },
    3864: {
        'name': '套装:不死蚩尤(2)', 'kind': '被动',
        'note_remove': ['StartPushState\\d+'],
        'note_add': '\n<passiveXPBST7:5%>',
        'desc': ['效果：每回合回复 5% 最大生命'],
        '_note': f'{TAG} 套装 2 件被动：去开战状态 603（10% 回血且与敌方共用），改被动每回合回复 5% 最大生命对齐 suit.hrg_pct=5',
    },
    3866: {
        'name': '套装:不死蚩尤(6)', 'kind': '被动',
        'note_remove': ['StartPushState\\d+', 'passivePBST\\d+'],
        'note_add': '\n<passivePBST0:15%>\n<passiveSPBST6:-15%>\n<passiveSPBST7:-15%>',
        'desc': ['效果：最大生命 +15%，承受伤害 −15%'],
        '_note': f'{TAG} 高危套装 6 件被动：移除百倍自身血量反伤状态 381（同时在 states 拆掉 381 react 脚本）与固定生命 +20000，改最大生命 +15%、承受伤害 −15%',
    },
    3868: {
        'name': '黄金律法', 'kind': '光环',
        'note_remove': ['passiveHarmRe\\d+'],
        'note_add': '\n<passiveSPBST6:-5%>\n<passiveSPBST7:-5%>',
        'desc': ['效果：承受伤害 −5%'],
        '_note': f'{TAG} 高危光环目标（套装 3856 ShareSkill:3868 补齐）：固定减伤 1500 → 承受伤害 −5%',
    },
    3886: {
        'name': '装备:溢满', 'kind': '被动',
        'note_remove': ['passiveXPBSTEX\\d+'],
        'note_add': '\n<passiveXPBSTEX9:10,MPUP,100>',
        'desc': ['效果：魔法值为满时，每回合回复 10 TP'],
        '_note': f'{TAG} 装备条件被动：满魔回 TP 50 → 10',
    },
    3892: {
        'name': '光环:天尊长袍', 'kind': '光环',
        'note_remove': ['Element Amplify \\d+'],
        'note_add': '\n' + '\n'.join(f'<passiveELUP{e:02d}:5%>' for e in range(1, 10)),
        'desc': ['效果：全队全系伤害 +5%'],
        '_note': f'{TAG} 全队光环：清原版仅显示不进战斗的 Element Amplify +25%，改为 passiveELUP 9系 +5% 使战斗与卡面一致（技能重构 v0.3 §一.3 光环标准）',
    },
    3894: {
        'name': '光环:风母珠', 'kind': '光环',
        'note_remove': ['AgainUse\\w+'],
        'note_add': '\n<ConsumeReduceAll:5%>',
        'desc': ['效果：全队资源消耗 −5%'],
        '_note': f'{TAG} 全队光环：按技能重构 v0.3 §一.6.3 去掉光环再释放（AgainUseZj/Mf 10%），改全队资源消耗 −5%',
    },
    4532: {
        'name': '火法天下第一', 'kind': '被动',
        'note_remove': ['PushState\\d+'],
        'note_add': '\n<PushState0522:10%>',
        'desc': ['效果：火球术必定命中，造成伤害时有 10% 概率使目标附加「灼伤VI」'],
        '_note': f'{TAG} 套装被动：灼伤附加率 100%→10%（同 T445 单招状态附加预算），保留火球术必中',
    },
    4533: {
        'name': '冰法天下第一', 'kind': '被动',
        'note_remove': ['PushState\\d+'],
        'note_add': '\n<PushState0523:10%>',
        'desc': ['效果：冰刺术必定命中，造成伤害时有 10% 概率使目标附加「冰冷VI」'],
        '_note': f'{TAG} 套装被动：冰冷附加率 100%→10%（状态 523 已在重构表），保留冰刺术必中',
    },
    4957: {
        'name': '套装:嘤族的传承(2)', 'kind': '被动',
        'note_remove': ['SkillPass\\d+'],
        'note_add': '\n<SkillPass2797:20%>\n<SkillPass3509:20%>\n<SkillPass3510:20%>\n<SkillPass4709:20%>',
        'desc': ['效果：「强化·嘤嘤嘤」系列技能伤害 +20%'],
        '_note': f'{TAG} 高危套装被动：专属 SkillPass +400% → +20%（同 T549 专属增伤封顶先例）',
    },
    5842: {
        'name': '凡我弟子 喵喵喵喵', 'kind': '被动',
        'note_remove': ['SkillPass\\d+'],
        'note_add': '\n' + '\n'.join(f'<SkillPass{s}:20%>' for s in (5848, 5850, 5852, 5853, 5860, 5862, 5868, 5869)),
        'desc': ['效果：张三丰、{87}同时在场时，被动触发所需次数 −2', '效果：张三丰与{87}独特技能伤害 +20%'],
        '_note': f'{TAG} 高危专属法宝被动（圣火令）：专属 SkillPass +150% → +20%（同 T549 专属增伤封顶先例）',
    },
    5941: {
        'name': '今天几号？', 'kind': '被动',
        'note_remove': ['passiveAPLUS', 'passiveCrHarmRi', 'passiveHarmRi'],
        'note_add': '\n<passiveCrHarmRi:10>\n<passiveHarmRi:10>',
        'desc': ['效果：开局获得「死亡搁浅」（免疫死亡 2 回合），暴击伤害 +10%，伤害 +10%'],
        '_note': f'{TAG} 高危专属法宝被动（好果汁）：去 passiveAPLUS 100%，爆伤与终伤 +100% → +10%，保留死亡搁浅 2 回合免死',
    },
    6242: {
        'name': '究极嘤雄', 'kind': '被动',
        '_note': f'{TAG} 软绑定被动（运行期由 XTianqiGear.SOFT_PASSIVES 替换名称与卡面，不写全角 desc 以免 _APS 漏剥）',
    },
    7236: {
        'name': '星鹫赤羽·伤害转换·冰', 'kind': '被动',
        'desc': ['效果：攻击与技能伤害属性转换为寒冰'],
        '_note': f'{TAG} 元素转换功能被动（DamageElements:3，无附加增伤，保留）',
    },
    7237: {
        'name': '阿莫斯之弓·伤害转换·物', 'kind': '被动',
        'desc': ['效果：攻击与技能伤害属性转换为物理'],
        '_note': f'{TAG} 元素转换功能被动（DamageElements:1，无附加增伤，保留）',
    },
    7328: {
        'name': '觉醒:{85}', 'kind': '被动',
        'note_remove': ['SkillPass\\d+'],
        'desc': ['效果：开局获得「刻印环身盾」外观特效'],
        '_note': f'{TAG} 高危专武被动（真我之钥·无暇回归）：依技能重构 v0.3 移除 SkillPass7313/7314 +150%，保留刻印环身盾外观',
    },
    10592: {
        'name': '圣剑三绝', 'kind': '被动',
        'desc': [
            '效果：乾阳绝剑；至刚至阳，无物不摧，人剑追加 3 段伤害。',
            '效果：坤阴绝剑；至柔至阴，可化万物，地剑追加 3 段伤害。',
            '效果：乾坤灭；天乾地坤，万物灭，天剑追加 2 段伤害。',
            '圣剑*绝；{142} 除魔值上限 +50',
        ],
        '_note': f'{TAG} 专甲被动（Skills.json 无数值标签，保留原 4 行效果说明并按 D294 展开角色名）',
    },
    10620: {
        'name': '装备:纯阳*破军', 'kind': '被动',
        'note_remove': ['passiveWPNM\\d+', 'SkETypeHarmRi\\d+'],
        'note_add': '\n' + '\n'.join(f'<passiveWPNM{i:02d}:6%>' for i in range(1, 12)) + '\n' + '\n'.join(f'<SkETypeHarmRi{i}:8%>' for i in range(1, 12)),
        'desc': ['效果：装备任意武器时，武器基础属性 +6%，技能伤害 +8%'],
        '_note': f'{TAG} 装备被动：全武器基础属性 +100→+6%、全武器伤害 +25%→+8%（合计在单招 15% 预算内）',
    },
    936: {
        'name': '套装:庇护阵师(4)', 'kind': '光环',
        'desc': ['效果：全队获得「庇护法阵」（承受伤害 −5%）'],
        '_note': f'{TAG} 套装光环入口（ShareSkill:937，目标 937 已同步改写为承受伤害 −5%）',
    },
    937: {
        'name': '庇护法阵', 'kind': '光环',
        'note_remove': ['passiveHarmRe\\d+'],
        'note_add': '\n<passiveSPBST6:-5%>\n<passiveSPBST7:-5%>',
        'desc': ['效果：承受伤害 −5%'],
        '_note': f'{TAG} 高危光环目标（936 ShareSkill:937）：固定减伤 1000 → 承受伤害 −5%',
    },
    1041: {
        'name': '套装:高阶庇护阵师(4)', 'kind': '光环',
        'desc': ['效果：全队获得「庇护灵阵」（承受伤害 −5%）'],
        '_note': f'{TAG} 套装光环入口（ShareSkill:1042，目标 1042 已同步改写为承受伤害 −5%）',
    },
    1042: {
        'name': '庇护灵阵', 'kind': '光环',
        'note_remove': ['passiveHarmRe\\d+'],
        'note_add': '\n<passiveSPBST6:-5%>\n<passiveSPBST7:-5%>',
        'desc': ['效果：全队承受伤害 −5%'],
        '_note': f'{TAG} 高危光环目标（1041 ShareSkill:1042）：固定减伤 500 → 全队承受伤害 −5%',
    },
    2438: {
        'name': '套装:庇护灵纹(3)', 'kind': '光环',
        'desc': ['效果：全队获得「庇护灵纹阵」（承受伤害 −5%）'],
        '_note': f'{TAG} 套装光环入口（ShareSkill:2439，目标 2439 已同步改写为承受伤害 −5%）',
    },
    2439: {
        'name': '庇护灵纹阵', 'kind': '光环',
        'note_remove': ['passiveHarmRe\\d+'],
        'note_add': '\n<passiveSPBST6:-5%>\n<passiveSPBST7:-5%>',
        'desc': ['效果：承受伤害 −5%'],
        '_note': f'{TAG} 高危光环目标（2438 ShareSkill:2439）：固定减伤 1500 → 承受伤害 −5%',
    },
}

# 纯标记型套装／专武技能（Skills.json 里没有任何战斗数值标签，只展示或由套装表携带）
MARKER_DESCS: dict[int, str] = {
    176: '效果：斩首双刀 2 件套效果说明（具体数值以套装表为准）',
    273: '效果：狼魂 2 件套效果说明（具体数值以套装表为准）',
    486: '效果：黑魔法师 3 件套获得技能「暗影震爆」',
    487: '效果：狩猎大师 3 件套效果说明（具体数值以套装表为准）',
    586: '效果：饮魔套装效果说明（具体数值以套装表为准）',
    800: '效果：冰雪丝绸 2 件套效果说明（具体数值以套装表为准）',
    801: '效果：淤泥智者 2 件套效果说明（具体数值以套装表为准）',
    988: '效果：爆炎术士 2 件套效果说明（具体数值以套装表为准）',
    990: '效果：大箭士 3 件套效果说明（具体数值以套装表为准）',
    993: '效果：大地祭祀 2 件套效果说明（具体数值以套装表为准）',
    1044: '效果：自然先知 2 件套效果说明（具体数值以套装表为准）',
    1047: '效果：秘典 2 件套效果说明（具体数值以套装表为准）',
    1048: '效果：英勇 2 件套效果说明（具体数值以套装表为准）',
    1352: '效果：枪神一击额外造成 3 段伤害',
    4537: '效果：蓝染套装 3 件套效果说明（具体数值以套装状态表为准）',
    4538: '效果：红魔套装 3 件套效果说明（具体数值以套装状态表为准）',
}
# 6990～6997：真我之钥·无暇回归／花与鸟之矢附带饰名被动，原版无效果行与数值标签，不额外添加开发说明
NO_DESC_MARKER_IDS = frozenset(range(6990, 6998))

# 4540～4548 九系易伤被动（PushState722..730: 100% → 20%，并联动改写状态 722..730 易伤 +50%→+10% 3 回合）
ELEM_VULN_SPECS = [
    (4540, 722, '火语', 2, '火焰'),
    (4541, 723, '落冰', 3, '寒冰'),
    (4542, 724, '灭风', 6, '自然'),
    (4543, 725, '地鸣', 4, '大地'),
    (4544, 726, '雷扬', 5, '雷电'),
    (4545, 727, '星辰', 7, '奥术'),
    (4546, 728, '流光', 8, '神圣'),
    (4547, 729, '云压', 9, '黑暗'),
    (4548, 730, '斩沉', 1, '物理'),
]
for _sid, _stid, _nm, _eid, _enm in ELEM_VULN_SPECS:
    MANUAL_SKILLS[_sid] = {
        'name': _nm, 'kind': '被动',
        'note_remove': ['PushState\\d+', 'passiveELUP\\d+'],
        'note_add': f'\n<passiveELUP{_eid:02d}:10%>\n<PushState{_stid}:20%>',
        'desc': [f'效果：{_enm}伤害 +10%，造成伤害时有 20% 概率使目标附加「{_nm}」（受到的{_enm}伤害 +10%，3回合）'],
        '_note': f'{TAG} 套装元素易伤被动：{_enm}伤害 +100%→+10%，附加率 100%→20%，联动改写状态 {_stid} 易伤 +50%（5回合）→+10%（3回合）',
    }

# 联动改写的高危／固定值状态（写进 skill_rework.states）
STATES_PATCH: dict[int, dict] = {
    71: {
        'name': '短暂能量', 'state_kind': '增益', 'turns': 3,
        'note_sub': [['(?is)<G_ShuXing>.*?</G_ShuXing>', '']],
        'traits': [{'code': 21, 'dataId': 4, 'value': 1.1}],
        'state_note': '魔法攻击 +10%',
        '_note': f'{TAG}：779 短暂能量状态，去固定魔攻 +150 → 魔法攻击 +10%（3回合）',
    },
    78: {
        'name': '石中剑', 'state_kind': '增益', 'turns': 3,
        'note_remove': ['Element Amplify \\d+'],
        'note_add': '\n<Element Amplify 1: +15%>',
        'state_note': '物理伤害 +15%',
        '_note': f'{TAG}：849 石中剑状态，物理伤害 +25% → +15%（3回合）',
    },
    133: {
        'name': '世界树赐福', 'state_kind': '增益', 'turns': 3,
        'note_remove': ['passiveHarmRi', 'passiveCrHarmRi'],
        'note_sub': [['(?is)<G_ShuXing>.*?</G_ShuXing>', '']],
        'note_add': '\n<passiveHarmRi:5>\n<passiveCrHarmRi:5>',
        'traits': [{'code': 21, 'dataId': i, 'value': 1.05} for i in (2, 3, 4, 5, 6, 7)],
        'state_note': '六维属性 +5%，伤害 +5%，暴击伤害 +5%',
        '_note': f'{TAG}：1314 世界树赐福状态，去固定全属性 +50 → 六维 +5%、终伤 +5%、爆伤 +5%（3回合）',
    },
    381: {
        'name': '反伤属性', 'state_kind': '常驻',
        'effects_remove': ['react'],
        'note_sub': [['(?s)<Custom React Effect>.*?</Custom React Effect>', '']],
        '_note': f'{TAG} 高危状态：3866 套装:不死蚩尤(6) 原 100×自身最大生命反伤脚本停用',
    },
    414: {
        'name': '破阵——挑衅', 'state_kind': '增益', 'turns': 3,
        'effects_remove': ['react'],
        'note_sub': [['(?s)<Custom React Effect>.*?</Custom React Effect>', '']],
        'traits': [
            {'code': 23, 'dataId': 0, 'value': 5},
            {'code': 23, 'dataId': 6, 'value': 0.8},
            {'code': 23, 'dataId': 7, 'value': 0.8},
        ],
        'state_note': '受到攻击概率 ×5，承受伤害 −20%',
        '_note': f'{TAG}：6248 屠龙之吼状态，原 Custom React Effect 承伤 −50% → 承伤 −20%（PDR/MDR ×0.8），保留挑衅 ×5（3回合）',
    },
    533: {
        'name': '捕猎之姿', 'state_kind': '增益', 'turns': 3,
        'state_note': '伤害 +10%',
        '_note': f'{TAG}：3627 狮子之舞*极状态，持续 5 回合 → 3 回合（最终伤害 +10% 保留）',
    },
    599: {
        'name': '神圣击破', 'state_kind': '异常', 'turns': 3,
        'note_sub': [['(?is)<G_ShuXing>.*?</G_ShuXing>', '']],
        'traits': [{'code': 21, 'dataId': 3, 'value': 0.9}, {'code': 21, 'dataId': 5, 'value': 0.9}],
        'state_note': '物防、魔防 −10%',
        '_note': f'{TAG}：3850 套装:神圣信仰(5) 状态，去固定双防 -350 → 物防、魔防 −10%（3回合）',
    },
    600: {
        'name': '暗影湮灭', 'state_kind': '异常', 'turns': 3,
        'traits': [{'code': 22, 'dataId': 1, 'value': -0.1}, {'code': 22, 'dataId': 3, 'value': -0.1}, {'code': 22, 'dataId': 4, 'value': -0.1}],
        'state_note': '物理闪避率、暴击闪避率、魔法闪避率 −10%',
        '_note': f'{TAG}：3852 套装:黑暗降临(5) 状态，三项闪避 −35% → −10%（减益标准，3回合）',
    },
    601: {
        'name': '神赐', 'state_kind': '增益', 'turns': 3,
        'note_remove': ['passiveHarmRi', 'passiveCrHarmRi'],
        'note_sub': [['(?is)<G_ShuXing>.*?</G_ShuXing>', '']],
        'note_add': '\n<passiveHarmRi:5>\n<passiveCrHarmRi:10>',
        'traits': [{'code': 21, 'dataId': i, 'value': 1.05} for i in (2, 3, 4, 5, 6, 7)],
        'state_note': '六维属性 +5%，伤害 +5%，暴击伤害 +10%',
        '_note': f'{TAG}：3854 套装:九天玄女(5) 状态，去固定全属性 +150 → 六维 +5%、终伤 +5%、爆伤 +10%（3回合）',
    },
    602: {
        'name': '回能', 'state_kind': '增益', 'turns': 3,
        'traits': [{'code': 22, 'dataId': 9, 'value': 0.1}],
        'state_note': '每回合 TP 回复 +10',
        '_note': f'{TAG}：3857 套装:黄金律法(5) 状态，回能 +30% → +10%（3回合）',
    },
    801: {
        'name': '雷火充能', 'state_kind': '增益', 'turns': 3,
        'note_remove': ['Element Amplify \\d+'],
        'note_add': '\n<Element Amplify 2: +20%>\n<Element Amplify 5: +20%>',
        'state_note': '进入防御状态，火焰、雷电伤害 +20%',
        '_note': f'{TAG} 高危状态：4717 雷火充能（及 6609 抽奖版）火焰、雷电伤害 +200% → +20%（3回合），保留防御特性',
    },
}
for _sid, _stid, _nm, _eid, _enm in ELEM_VULN_SPECS:
    STATES_PATCH[_stid] = {
        'name': _nm, 'state_kind': '异常', 'turns': 3,
        'traits': [{'code': 11, 'dataId': _eid, 'value': 1.1}],
        'state_note': f'受到的{_enm}伤害 +10%',
        '_note': f'{TAG}：{_sid} {_nm} 状态，{_enm}易伤 +50%（5回合）→ +10%（3回合，标准减益）',
    }


def load_json(path: Path):
    return json.loads(path.read_text(encoding='utf-8'))


def load_scanner():
    spec = importlib.util.spec_from_file_location('leak_scan_b3', HERE / '天启篇漏项扫描.py')
    mod = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    spec.loader.exec_module(mod)
    return mod


def suit_piece_count(name: str, sources: list[dict]) -> int:
    m = re.search(r'[（(](\d+)[)）]', name)
    if m:
        return int(m.group(1))
    for s in sources:
        m2 = re.search(r'（(\d+)件）', s.get('raw', ''))
        if m2:
            return int(m2.group(1))
    return 2


def passive_damage_factor(tags: dict[str, str]) -> int:
    """D274／T445 保守上界：整数定点连乘，超过预算就按比例压回。"""
    elements: dict[int, int] = defaultdict(int)
    skill_types, skills, weapons, stats = [], [], [], []
    for k, raw in tags.items():
        val = int(re.match(r'^([+-]?\d+)', raw.strip()).group(1))
        if val <= 0:
            continue
        m_el = re.fullmatch(r'(?:passiveELUP|Element Amplify\s*)(\d+)', k)
        if m_el and int(m_el[1]) != 10:
            elements[int(m_el[1])] += val
        elif k.startswith('SkillTypesDvup'):
            skill_types.append(val)
        elif k.startswith('SkillPass'):
            skills.append(val)
        elif k.startswith('SkETypeHarmRi'):
            weapons.append(val)
        elif re.fullmatch(r'passive(?:PBST|PBSTEX)([2467])', k):
            stats.append(val)
        elif re.fullmatch(r'passiveWPNM\d+', k):
            stats.append(val)
    harm = max(0, int(re.match(r'^([+-]?\d+)', tags.get('passiveHarmRi', '0')).group(1)))
    crit = max(0, int(re.match(r'^([+-]?\d+)', tags.get('passiveCrHarmRi', '0')).group(1)))
    pools = (
        harm,
        crit,
        max(elements.values(), default=0),
        max(skill_types, default=0) + max(skills, default=0) + sum(sorted(weapons, reverse=True)[:2]),
        max(stats, default=0),
    )
    return prod(100 + pct for pct in pools)


def cap_damage_budget(tags: dict[str, str], cap_pct: int) -> None:
    limit = (100 + cap_pct) * (100 ** 4)
    if passive_damage_factor(tags) <= limit:
        return
    off_keys = [
        k for k in tags
        if (
            k in ('passiveHarmRi', 'passiveCrHarmRi')
            or (re.fullmatch(r'(?:passiveELUP|Element Amplify\s*)(\d+)', k) and int(re.search(r'\d+$', k)[0]) != 10)
            or k.startswith(('SkillTypesDvup', 'SkillPass', 'SkETypeHarmRi'))
            or re.fullmatch(r'passive(?:PBST|PBSTEX)([2467])', k)
            or re.fullmatch(r'passiveWPNM\d+', k)
        )
    ]
    orig = {k: tags[k] for k in off_keys}
    for scale in range(99, 0, -1):
        for k, raw in orig.items():
            m = re.match(r'^([+-]?\d+)(.*)$', raw.strip())
            v = int(m.group(1))
            if v > 0:
                nv = max(1, v * scale // 100)
                if nv == 4 and v >= 5:
                    nv = 3
                tags[k] = f'{nv}{m.group(2)}'
        if passive_damage_factor(tags) <= limit:
            return
    raise ValueError(f'无法将标签压回 +{cap_pct}% 预算：{tags}')


def fmt_pct(label: str, pct: int) -> str:
    return f'{label} {pct:+d}%'.replace('-', '−')


def describe_tags(tags: dict[str, str], is_aura: bool, skills_db: dict[int, dict], system: dict, extra_notes: list[str]) -> list[str]:
    """按改写后的实际标签生成玩家可读卡面；物防、魔防分写（Kyo 12-02）。"""
    parts: list[str] = []
    elems: dict[int, int] = {}
    pbst: dict[int, int] = {}
    xparam: dict[int, int] = {}
    spbst: dict[int, int] = {}
    stypes: dict[str, int] = {}
    spass: dict[int, list[str]] = defaultdict(list)
    wep_harm: dict[int, list[str]] = defaultdict(list)
    wpnm: dict[int, list[str]] = defaultdict(list)
    armm: dict[int, list[str]] = defaultdict(list)
    deharm: dict[int, list[int]] = defaultdict(list)
    pbstex_grp: dict[tuple[str, str, int], list[str]] = defaultdict(list)
    conds: list[str] = []

    for k, raw in tags.items():
        if k == 'passiveHarmRi':
            parts.append(fmt_pct('伤害', int(raw)))
        elif k == 'passiveCrHarmRi':
            parts.append(fmt_pct('暴击伤害', int(raw)))
        elif k == 'passiveIRUP':
            parts.append(fmt_pct('物品掉落率', int(raw)))
        elif k == 'passiveGRUP':
            parts.append(fmt_pct('精魂／金钱获取', int(raw)))
        elif k == 'passiveEXTTP':
            parts.append(f'TP 上限 +{int(raw)}')
        elif k == 'ConsumeReduceAll':
            parts.append(fmt_pct('资源消耗', -int(raw.rstrip('%'))))
        elif k == 'ConsumeReduceMf':
            parts.append(fmt_pct('魔法消耗', -int(raw.rstrip('%'))))
        elif k == 'ConsumeReduceZj':
            parts.append(fmt_pct('战技消耗', -int(raw.rstrip('%'))))
        elif k == 'SkillCriPushAll':
            parts.append(fmt_pct('技能暴击率', int(raw.rstrip('%'))))
        elif k == 'SkillCriPushMf':
            parts.append(fmt_pct('魔法暴击率', int(raw.rstrip('%'))))
        elif k == 'SkillCriPushZj':
            parts.append(fmt_pct('战技暴击率', int(raw.rstrip('%'))))
        elif re.fullmatch(r'SkillCriPush(\d+)', k):
            tid = int(k.removeprefix('SkillCriPush'))
            nm = skills_db.get(tid, {}).get('name', f'技能{tid}').replace(':', '：')
            parts.append(fmt_pct(f'「{nm}」暴击率', int(raw.rstrip('%'))))
        elif re.fullmatch(r'(?:passiveELUP|Element Amplify\s*)(\d+)', k):
            eid = int(re.search(r'\d+$', k)[0])
            elems[eid] = elems.get(eid, 0) + int(raw.rstrip('%').lstrip('+'))
        elif re.fullmatch(r'passivePBST(\d+)', k):
            ix = int(k.removeprefix('passivePBST'))
            pbst[ix] = int(raw.rstrip('%'))
        elif re.fullmatch(r'passiveXPBST(\d+)', k):
            ix = int(k.removeprefix('passiveXPBST'))
            xparam[ix] = int(raw.rstrip('%'))
        elif re.fullmatch(r'passiveSPBST(\d+)', k):
            ix = int(k.removeprefix('passiveSPBST'))
            spbst[ix] = int(raw.rstrip('%'))
        elif re.fullmatch(r'passivePBSTEX(\d+)', k):
            ix = int(k.removeprefix('passivePBSTEX'))
            amt, cnd, thr = [x.strip() for x in raw.split(',')]
            pbstex_grp[(cnd, thr, int(amt.rstrip('%')))].append(STAT_NAMES[ix])
        elif re.fullmatch(r'passiveXPBSTEX(\d+)', k):
            ix = int(k.removeprefix('passiveXPBSTEX'))
            amt, cnd, thr = [x.strip() for x in raw.split(',')]
            val = int(amt.rstrip('%'))
            if ix == 9:
                conds.append(f'{COND_NAMES.get(cnd, cnd)} {thr}% 时每回合回复 {val} TP')
            else:
                conds.append(f'{COND_NAMES.get(cnd, cnd)} {thr}% 时{fmt_pct(XPARAM_NAMES[ix], val)}')
        elif k.startswith('SkillTypesDvup'):
            stypes[k[-1]] = int(raw.rstrip('%'))
        elif re.fullmatch(r'SkillPass(\d+)', k):
            tid = int(k.removeprefix('SkillPass'))
            nm = skills_db.get(tid, {}).get('name', f'技能{tid}').replace(':', '：')
            spass[int(raw.rstrip('%'))].append(nm)
        elif re.fullmatch(r'SkETypeHarmRi(\d+)', k):
            wid = int(k.removeprefix('SkETypeHarmRi'))
            wn = system['weaponTypes'][wid] if 0 < wid < len(system['weaponTypes']) else f'武器{wid}'
            wep_harm[int(raw.rstrip('%'))].append(wn)
        elif re.fullmatch(r'passiveWPNM(\d+)', k):
            wid = int(k.removeprefix('passiveWPNM'))
            wn = system['weaponTypes'][wid] if 0 < wid < len(system['weaponTypes']) else f'武器{wid}'
            wpnm[int(raw.rstrip('%'))].append(wn)
        elif re.fullmatch(r'passiveARMM(\d+)', k):
            aid = int(k.removeprefix('passiveARMM'))
            an = system['armorTypes'][aid] if 0 < aid < len(system['armorTypes']) else f'防具{aid}'
            armm[int(raw.rstrip('%'))].append(an)
        elif re.fullmatch(r'DepassiveHarmRe(\d+)', k):
            eid = int(k.removeprefix('DepassiveHarmRe'))
            deharm[int(raw.rstrip('%'))].append(eid)

    # 承伤（passiveSPBST6/7 合写）
    if 6 in spbst and 7 in spbst and spbst[6] == spbst[7]:
        parts.append(fmt_pct('承受伤害', spbst.pop(6)))
        del spbst[7]
    for ix, pct in sorted(spbst.items()):
        nm = {6: '物理承受伤害', 7: '魔法承受伤害', 9: '经验获取'}.get(ix, f'特殊属性{ix}')
        parts.append(fmt_pct(nm, pct))

    # 元素伤（1..9 同值合写全系伤害，10 写治疗效果）
    if 10 in elems:
        parts.append(fmt_pct('治疗效果', elems.pop(10)))
    core_e = [e for e in range(1, 10) if e in elems]
    if len(core_e) == 9 and len({elems[e] for e in core_e}) == 1:
        parts.append(fmt_pct('全系伤害', elems[1]))
        for e in core_e:
            del elems[e]
    by_el_pct: dict[int, list[str]] = defaultdict(list)
    for eid in sorted(elems):
        if eid < len(system['elements']) and system['elements'][eid]:
            by_el_pct[elems[eid]].append(system['elements'][eid])
    for pct, names in by_el_pct.items():
        parts.append(fmt_pct('、'.join(names) + '伤害', pct))

    # 穿透
    for pct, eids in deharm.items():
        if set(range(1, 10)).issubset(set(eids)):
            parts.append(f'无视全系抗性 +{pct}%')
        else:
            enms = [system['elements'][e] for e in sorted(eids) if e < len(system['elements']) and system['elements'][e]]
            if enms:
                parts.append(f'无视{"、".join(enms)}抗性 +{pct}%')

    # 技能阶伤
    if stypes:
        if set(stypes) == {'A', 'B', 'C'} and len(set(stypes.values())) == 1:
            parts.append(fmt_pct('1～45 级及三阶技能伤害', stypes['A']))
        else:
            for k, pct in sorted(stypes.items()):
                parts.append(fmt_pct({'A': '1～30 级', 'B': '40～45 级', 'C': '三阶'}.get(k, k) + '技能伤害', pct))

    for pct, names in spass.items():
        uniq = list(dict.fromkeys(names))
        shown = '、'.join(f'「{n}」' for n in uniq[:3])
        parts.append(fmt_pct(shown + ('等技能伤害' if len(uniq) > 3 else '伤害'), pct))

    for pct, names in wep_harm.items():
        parts.append(fmt_pct(f'装备{"、".join(names)}时的技能伤害', pct))
    for pct, names in wpnm.items():
        parts.append(fmt_pct(f'装备{"、".join(names)}时武器基础属性', pct))
    for pct, names in armm.items():
        parts.append(fmt_pct(f'穿戴{"、".join(names)}时防具基础属性', pct))

    # 基础属性（合并同值，但物防与魔防始终明写全名！）
    by_st_pct: dict[int, list[str]] = defaultdict(list)
    for ix in sorted(pbst):
        by_st_pct[pbst[ix]].append(STAT_NAMES[ix])
    for pct, names in by_st_pct.items():
        parts.append(fmt_pct('、'.join(names), pct))

    # 额外属性
    if 7 in xparam and 8 in xparam and 9 in xparam and xparam[7] == xparam[8] == xparam[9]:
        v = xparam.pop(7)
        xparam.pop(8)
        xparam.pop(9)
        parts.append(f'每回合回复 {v}% 最大生命、{v}% 最大魔法与 {v} TP')
    by_xp_pct: dict[int, list[str]] = defaultdict(list)
    for ix in sorted(xparam):
        if ix == 9:
            parts.append(f'每回合回复 {xparam[ix]} TP')
        else:
            by_xp_pct[xparam[ix]].append(XPARAM_NAMES[ix])
    for pct, names in by_xp_pct.items():
        parts.append(fmt_pct('、'.join(names), pct))

    for (cnd, thr, pct), names in pbstex_grp.items():
        conds.insert(0, f'{COND_NAMES.get(cnd, cnd)} {thr}% 时{fmt_pct("、".join(names), pct)}')
    parts.extend(conds)
    parts.extend(extra_notes)
    prefix = '全队' if is_aura else ''
    return [f'效果：{prefix}' + '，'.join(parts)] if parts else ['效果：装备被动']


def build_passive_row(sid: int, sk: dict, sources: list[dict], skills_db: dict[int, dict], system: dict) -> dict:
    note = str(sk.get('note', ''))
    name = str(sk.get('name', ''))
    quality = int(str(sk.get('meta', {}).get('quality', '4')).strip() or 4)
    is_aura = ('<CodexAura>' in note) or ('<Share:ShareSkill>' in note) or ('光环' in name)
    is_suit = any(s['channel'] == 'suit_skill' for s in sources) and not is_aura
    pieces = suit_piece_count(name, sources) if is_suit else 0

    # 1. 手工定点
    if sid in MANUAL_SKILLS:
        return dict(MANUAL_SKILLS[sid])
    if sid in SKIP_MAGIC_WEAPON_IDS:
        return {
            'name': name, 'kind': '被动',
            'note_remove': ['StartPushState\\d+'],
            'desc': ['效果：此被动效果已停用'],
            '_note': f'{TAG}：由 XMagicWeapon.TIANQI_SKIP_LEARN_SKILL 接管停用，去 StartPushState 并补清 C 类扫描',
        }
    if sid in NO_DESC_MARKER_IDS:
        return {
            'name': name, 'kind': '被动',
            '_note': f'{TAG}：原版无效果行与数值标签，不额外添加说明',
        }
    if sid in MARKER_DESCS:
        return {
            'name': name, 'kind': '被动',
            'desc': [MARKER_DESCS[sid]],
            '_note': f'{TAG}：纯标记／说明技能（Skills.json 无数值标签），补齐天启篇说明',
        }

    # 2. 光环 I～IV 与神话特效系列
    if sid in AURA_SERIES:
        spec = AURA_SERIES[sid]
        raw_keys = sorted({re.sub(r'\d+$', r'\\d+', m.group(1).strip()) for m in TAG_RE.finditer(note)
                           if m.group(1).strip() not in META_SKIP})
        row = {
            'name': name, 'kind': '光环',
            'note_remove': raw_keys,
            'note_add': '\n' + '\n'.join(f'<{k}:{v}>' for k, v in spec['tags'].items()),
            'desc': spec['desc'],
            '_note': f'{TAG} 全队光环：按 affix_table.json 梯次折算（全整数、避 4），固定值转百分比',
        }
        return row
    if sid in MYTH_SERIES:
        spec = MYTH_SERIES[sid]
        raw_keys = []
        for m in TAG_RE.finditer(note):
            tk = m.group(1).strip()
            if tk in META_SKIP or tk in ('passivePRETP', 'SkillCertainHitss') or tk.startswith(('passiveEARM', 'passiveEWPN')):
                continue
            raw_keys.append(re.sub(r'\d+$', r'\\d+', tk))
        row = {'name': name, 'kind': '被动', 'desc': spec['desc'], '_note': f'{TAG} 神话特效：按天启篇被动／掉落／TP 预算折算'}
        if raw_keys:
            row['note_remove'] = sorted(set(raw_keys))
        if spec['tags']:
            row['note_add'] = '\n' + '\n'.join(f'<{k}:{v}>' for k, v in spec['tags'].items())
        return row

    # 3. 通用折算：按被动预算（光环／套装／普通装备三档）
    rank = 0 if quality < 4 else (1 if quality < 8 else 2)
    if is_aura:
        attr_cap, elem_cap, harm_cap, crit_cap, skill_cap, dr_cap, hrg_cap, cost_cap, cri_cap, bud_cap = (5, 5, 5, 10, 5, 5, 5, 5, 5, 10)
    elif is_suit:
        p_idx = 0 if pieces <= 2 else (1 if pieces == 3 else 2)
        attr_cap = (5, 8, 10)[p_idx]
        elem_cap = (5, 10, 15)[p_idx]
        harm_cap = (5, 10, 15)[p_idx]
        crit_cap = (8, 12, 15)[p_idx]
        skill_cap = (5, 10, 15)[p_idx]
        dr_cap = (5, 10, 15)[p_idx]
        hrg_cap = 5
        cost_cap = (5, 10, 15)[p_idx]
        cri_cap = (5, 8, 8)[p_idx]
        bud_cap = (8, 12, 15)[p_idx]
    else:
        attr_cap = (6, 8, 10)[rank]
        elem_cap = (8, 10, 12)[rank]
        harm_cap = (6, 8, 10)[rank]
        crit_cap = (8, 10, 12)[rank]
        skill_cap = (8, 10, 12)[rank]
        dr_cap = (5, 8, 10)[rank]
        hrg_cap = 5
        cost_cap = (6, 8, 10)[rank]
        cri_cap = (5, 6, 8)[rank]
        bud_cap = 15

    raw_tags = [(m.group(1).strip(), (m.group(2) or '').strip()) for m in TAG_RE.finditer(note)
                if m.group(1).strip() not in META_SKIP]
    out: dict[str, str] = {}
    removed: set[str] = set()
    extra_notes: list[str] = []
    has_harm_re = False
    harm_re_max = 0

    for k, v in raw_tags:
        if k.startswith(('passiveEARM', 'passiveEWPN', 'passiveSTREG')) or k in ('SkillCertainHitss', 'DamageElements', 'passivePRETP', 'SkETypeAll'):
            continue
        if k == 'SkillCertainHit':
            tid = int(v)
            nm = skills_db.get(tid, {}).get('name', f'技能{tid}').replace(':', '：')
            extra_notes.append(f'「{nm}」必定命中')
            continue

        # 记录要从原备注移除的标签正则
        if k.startswith('Element Amplify '):
            removed.add('Element Amplify \\d+')
        else:
            removed.add(re.sub(r'\d+$', r'\\d+', k))

        if re.fullmatch(r'passiveHarmRe\d+', k):
            has_harm_re = True
            harm_re_max = max(harm_re_max, abs(int(float(re.match(r'^([+-]?\d+(?:\.\d+)?)', v).group(1)))))
            continue

        if re.fullmatch(r'DepassiveHarmRe\d+', k):
            num = int(float(re.match(r'^([+-]?\d+(?:\.\d+)?)', v).group(1)))
            out[k] = f'{min(5, max(1, num))}%'
            continue

        if re.fullmatch(r'passivePBST(\d+)', k):
            ix = int(k.removeprefix('passivePBST'))
            is_pct = '%' in v
            num = float(re.match(r'^([+-]?\d+(?:\.\d+)?)', v).group(1))
            sign = -1 if num < 0 else 1
            an = abs(num)
            if is_pct:
                nv = min(attr_cap, max(1, int(an)))
            else:
                # 固定值转整数百分比（原版 10..5000 折入 3%..attr_cap%）
                nv = min(attr_cap, 3 if an <= 20 else (5 if an <= 50 else (8 if an <= 200 else attr_cap)))
            if sign < 0:
                nv = min(10, nv)
            out[k] = f'{sign * nv}%'
            continue

        if re.fullmatch(r'passivePBSTEX(\d+)', k):
            amt, cnd, thr = [x.strip() for x in v.split(',')]
            num = float(re.match(r'^([+-]?\d+(?:\.\d+)?)', amt).group(1))
            sign = -1 if num < 0 else 1
            nv = min(attr_cap, 8 if abs(num) <= 60 else attr_cap)
            out[k] = f'{sign * nv}%,{cnd},{thr}'
            continue

        if re.fullmatch(r'passiveXPBSTEX(\d+)', k):
            ix = int(k.removeprefix('passiveXPBSTEX'))
            amt, cnd, thr = [x.strip() for x in v.split(',')]
            num = int(float(re.match(r'^([+-]?\d+(?:\.\d+)?)', amt).group(1)))
            nv = min(10 if ix == 9 else cri_cap, max(1, abs(num)))
            out[k] = f'{nv},{cnd},{thr}'
            continue

        if re.fullmatch(r'passiveXPBST(\d+)', k):
            ix = int(k.removeprefix('passiveXPBST'))
            num = float(re.match(r'^([+-]?\d+(?:\.\d+)?)', v).group(1))
            sign = -1 if num < 0 else 1
            an = abs(int(num))
            if ix == 0:
                nv = min(10, max(1, an))
            elif ix == 2:
                nv = min(cri_cap, max(1, an))
            elif ix in (7, 8):
                nv = min(hrg_cap, max(1, an))
            elif ix == 9:
                nv = min(hrg_cap, max(1, an))
                out[k] = str(sign * nv)
                continue
            else:
                nv = min(5 if is_aura else 8, max(1, an))
            out[k] = f'{sign * nv}%'
            continue

        if re.fullmatch(r'passiveSPBST(\d+)', k):
            ix = int(k.removeprefix('passiveSPBST'))
            num = int(float(re.match(r'^([+-]?\d+(?:\.\d+)?)', v).group(1)))
            if ix == 9:
                out[k] = f'{min(10, max(1, abs(num)))}%'
            else:
                out[k] = f'{max(-dr_cap, min(10, num))}%'
            continue

        if k == 'passiveHarmRi':
            num = int(float(re.match(r'^([+-]?\d+(?:\.\d+)?)', v).group(1)))
            sign = -1 if num < 0 else 1
            out[k] = str(sign * min(harm_cap, max(1, abs(num))))
            continue

        if k == 'passiveCrHarmRi':
            num = int(float(re.match(r'^([+-]?\d+(?:\.\d+)?)', v).group(1)))
            sign = -1 if num < 0 else 1
            out[k] = str(sign * min(crit_cap, max(1, abs(num))))
            continue

        if re.fullmatch(r'(?:passiveELUP|Element Amplify\s*)(\d+)', k):
            eid = int(re.search(r'\d+$', k)[0])
            num = int(float(re.match(r'^([+-]?\d+(?:\.\d+)?)', v).group(1)))
            sign = -1 if num < 0 else 1
            cap = 10 if eid == 10 else elem_cap
            nv = min(cap, max(1, abs(num)))
            if k.startswith('Element Amplify'):
                out[k] = f'{sign * nv:+d}%'
            else:
                out[k] = f'{sign * nv}%'
            continue

        if k.startswith('SkillTypesDvup'):
            num = int(float(re.match(r'^([+-]?\d+(?:\.\d+)?)', v).group(1)))
            out[k] = f'{min(skill_cap, max(1, abs(num)))}%'
            continue

        if re.fullmatch(r'SkillPass(\d+)', k):
            num = int(float(re.match(r'^([+-]?\d+(?:\.\d+)?)', v).group(1)))
            cap = 15 if is_suit else 12
            out[k] = f'{min(cap, max(1, abs(num)))}%'
            continue

        if re.fullmatch(r'SkETypeHarmRi(\d+)', k):
            num = int(float(re.match(r'^([+-]?\d+(?:\.\d+)?)', v).group(1)))
            out[k] = f'{min(skill_cap, max(1, abs(num)))}%'
            continue

        if re.fullmatch(r'passive(?:WPNM|ARMM)\d+', k):
            num = int(float(re.match(r'^([+-]?\d+(?:\.\d+)?)', v).group(1)))
            nv = min(attr_cap, 5 if abs(num) <= 20 else (8 if abs(num) <= 50 else attr_cap))
            out[k] = f'{nv}%'
            continue

        if k.startswith('SkillCriPush'):
            num = int(float(re.match(r'^([+-]?\d+(?:\.\d+)?)', v).group(1)))
            out[k] = f'{min(cri_cap, max(1, abs(num)))}%'
            continue

        if k.startswith('ConsumeReduce'):
            num = int(float(re.match(r'^([+-]?\d+(?:\.\d+)?)', v).group(1)))
            out[k] = f'{min(cost_cap, max(1, abs(num)))}%'
            continue

        if k == 'passiveEXTTP':
            num = int(float(re.match(r'^([+-]?\d+(?:\.\d+)?)', v).group(1)))
            out[k] = str(min(20, max(5, abs(num))))
            continue

        if k in ('passiveIRUP', 'passiveGRUP'):
            num = int(float(re.match(r'^([+-]?\d+(?:\.\d+)?)', v).group(1)))
            out[k] = str(min(10, max(1, abs(num))))
            continue

        raise ValueError(f'未处理的被动标签：{sid} {name} <{k}:{v}>')

    if has_harm_re:
        # 固定减伤 → 百分比承伤 passiveSPBST6/7
        if is_aura:
            dr = min(dr_cap, 2 if harm_re_max <= 350 else (3 if harm_re_max <= 600 else dr_cap))
        elif is_suit:
            dr = min(dr_cap, 5 if harm_re_max <= 600 else (10 if harm_re_max <= 1500 else dr_cap))
        else:
            dr = min(dr_cap, 5 if harm_re_max <= 500 else (8 if harm_re_max <= 1200 else dr_cap))
        removed.add('passiveSPBST\\d+')
        out['passiveSPBST6'] = f'-{dr}%'
        out['passiveSPBST7'] = f'-{dr}%'

    # 统一避 4（非原版保留项中的 4 往下压 1 到 3，保证风格一致且不超过预算）
    for k, raw in list(out.items()):
        m = re.match(r'^([+-]?)(\d+)(.*)$', raw.strip())
        if m and int(m.group(2)) == 4 and not (',' in m.group(3)):
            out[k] = f'{m.group(1)}3{m.group(3)}'

    # 多池增伤预算校验（D274／T445 整数定点连乘）
    cap_damage_budget(out, bud_cap)

    desc = describe_tags(out, is_aura, skills_db, system, extra_notes)
    row: dict = {
        'name': name,
        'kind': '光环' if is_aura else '被动',
        'desc': desc,
    }
    if removed:
        row['note_remove'] = sorted(removed)
    if out:
        row['note_add'] = '\n' + '\n'.join(f'<{k}:{v}>' for k, v in out.items())
    row['_note'] = f'{TAG} 装备招批 3（{"光环" if is_aura else ("套装被动" if is_suit else "装备被动")}）：按天启篇被动预算（增伤 ≤+{bud_cap}%）整数折算，去固定值与超标标签'
    return row


def plan_gear(sr: dict) -> dict[str, dict]:
    """本单改动的装备卡面／数值：烧火棍 weapon:1552、石中剑 weapon:1044、修补能量锤 weapon:1390。"""
    out: dict[str, dict] = {}
    # 1. 烧火棍（weapon:1552）：保留 T549 噬魂卡面 note_sub，同时将终伤 +50% 压到 +10%（damage_ledger equip.bonus_pct=10）并同步卡面
    w1552 = json.loads(json.dumps(sr['gear']['weapon:1552']))
    subs = [p for p in w1552.get('note_sub', []) if '异彩' not in p[0] and 'passiveHarmRi' not in p[0]]
    subs.append([r'<passiveHarmRi:\s*50>', '<passiveHarmRi:10>'])
    subs.append([r'异彩\((?:终伤|伤害)\+50%\)', '异彩(伤害+10%)'])
    w1552['note_sub'] = subs
    w1552['_note'] = 'T549 R1 P2-3＋T564：保留噬魂卡面同步；烧火棍终伤 +50% 按 damage_ledger 固定词条额度（equip.bonus_pct=10）压到 +10%，卡面同步并移出 PENDING_CLASS_A'
    out['weapon:1552'] = w1552

    # 2. 石中剑（weapon:1044）：同步王者之剑替换普攻卡面（+35 TP / 物理 +20% → +20 TP / 物理 +15%）
    out['weapon:1044'] = {
        'name': '石中剑',
        'note_sub': [[
            r'(<pos=APs text=\\c\[1\]特效:王者之剑)(?=[(（])[^>]*?(?= size=)',
            '${1}(普通攻击变为拔出石中剑：进入防御状态，回复 20 TP，并获得「石中剑」物理伤害 +15%，持续 3 回合)',
        ]],
        '_note': f'{TAG}：同步石中剑（849）替换普攻与状态 78 改写后的装备卡面（被动终伤 +10% 已符合额度不动）',
    }

    # 3. 修补能量锤（weapon:1390）：同步能量修补替换普攻卡面（30 TP → 20 TP）
    out['weapon:1390'] = {
        'name': '修补能量锤',
        'note_sub': [[
            r'(<pos=APs text=\\c\[1\]特效:能量修补)(?=[(（])[^>]*?(?= size=)',
            '${1}(普通攻击变为能量修补，为一名友方回复 20 TP)',
        ]],
        '_note': f'{TAG}：同步能量修补（2250）替换普攻改写后的装备卡面（被动终伤 +10% 已符合额度不动）',
    }
    return out


def collect_target_items(sr_base: dict) -> tuple[dict[int, list[dict]], dict[int, dict], dict]:
    """用漏项扫描的原始 C 类清单（忽略已由 T564 写入的行）得到固定的 298 招来源映射。"""
    scan = load_scanner()
    skills = scan.load_table('Skills')
    states = scan.load_table('States')
    armors = scan.load_table('Armors')
    weapons = scan.load_table('Weapons')
    suits = scan.load_table('EquipSuits')
    system = load_json(DB / 'System.json')
    gb = load_json(DATA / 'general_books.json')
    sb = load_json(DATA / 'secret_books.json')
    tr = load_json(DATA / 'trumpet.json')
    suit_tpl = load_json(DATA / 'suit_template.json')

    # 剥离 T564 自己已写入的行，保证重复运行结果完全确定（幂等）
    sr_without_t564 = json.loads(json.dumps(sr_base))
    sr_without_t564['skills'] = {
        k: v for k, v in sr_without_t564['skills'].items()
        if not (isinstance(v, dict) and str(v.get('_note', '')).startswith(TAG))
    }
    res_c = scan.scan_class_c(sr_without_t564, gb, sb, tr, skills, states, weapons, armors, suits, suit_tpl)
    sources_by_id: dict[int, list[dict]] = {}
    for it in res_c['items']:
        sid = it['id']
        if sid in SHELL_IDS or sid in TEST_SUIT_IDS:
            continue
        sources_by_id[sid] = it['sources']
    # 补齐 3856 <ShareSkill:3868> 指向的光环目标技能 3868
    if 3868 not in sources_by_id:
        sources_by_id[3868] = [{'gear': 'skill:3856', 'gear_name': '套装:黄金律法(3)', 'channel': 'share_skill', 'raw': '<ShareSkill:3868>'}]
    return sources_by_id, skills, system


def plan(sr: dict):
    sources_by_id, skills_db, system = collect_target_items(sr)
    rows: dict[str, dict] = {}
    for sid in sorted(sources_by_id):
        row = build_passive_row(sid, skills_db[sid], sources_by_id[sid], skills_db, system)
        # 检验卡面不出现模糊「防御」／「双防」（Kyo 12-02）
        for line in row.get('desc', []):
            assert '双防' not in line, (sid, line)
            for m in re.finditer(r'防御', line):
                ctx = line[max(0, m.start() - 2): m.end() + 2]
                assert '防御状态' in ctx or '进入防御' in ctx, (sid, line)
        rows[str(sid)] = {**row, 'actor_only': True}
    gear_rows = plan_gear(sr)
    return rows, STATES_PATCH, gear_rows


def apply(sr: dict, rows: dict, states_patch: dict, gear_rows: dict) -> dict:
    out = json.loads(json.dumps(sr))
    for k, v in rows.items():
        if k in out['skills'] and not str(out['skills'][k].get('_note', '')).startswith(TAG):
            raise SystemExit(f'skills/{k} 已在改写表里、不是本单写的，不覆盖')
        out['skills'][k] = v
    for k, v in states_patch.items():
        sk = str(k)
        if sk in out['states'] and not str(out['states'][sk].get('_note', '')).startswith(TAG):
            raise SystemExit(f'states/{sk} 已在改写表里、不是本单写的，不覆盖')
        out['states'][sk] = v
    for k, v in gear_rows.items():
        if k != 'weapon:1552' and k in out['gear'] and not str(out['gear'][k].get('_note', '')).startswith(TAG):
            raise SystemExit(f'gear/{k} 已在改写表里、不是本单写的，不覆盖')
        out['gear'][k] = v
    return out


def patch_line(text: str, sec: str, key: str, value: dict) -> str:
    """保持 skill_rework.json「顶层一节一行一条」手排格式，只替换／追加本单行。"""
    lines = text.split('\n')
    head = f' "{sec}": {{'
    start = lines.index(head)
    end = start + 1
    while lines[end] not in (' },', ' }'):
        end += 1
    row = f'  {json.dumps(key, ensure_ascii=False)}: {json.dumps(value, ensure_ascii=False)}'
    pre = f'  {json.dumps(key, ensure_ascii=False)}: '
    for i in range(start + 1, end):
        if lines[i].startswith(pre):
            lines[i] = row + (',' if lines[i].endswith(',') else '')
            return '\n'.join(lines)
    lines[end - 1] += ','
    lines.insert(end, row)
    return '\n'.join(lines)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument('--write', action='store_true', help='写入 skill_rework.json')
    ap.add_argument('--list', action='store_true', help='打印逐招折算结果')
    args = ap.parse_args()

    path = DATA / 'skill_rework.json'
    sr = load_json(path)
    rows, states_patch, gear_rows = plan(sr)
    new = apply(sr, rows, states_patch, gear_rows)

    if args.list:
        for k, v in rows.items():
            print(f'{int(k):5d} [{v["kind"]}] {v["name"]}: {" / ".join(v["desc"])}')
        print(f'--- 联动状态 {len(states_patch)} 条，联动装备 {len(gear_rows)} 件 ---')

    if new == sr:
        print(f'{TAG}：改写表已是最新（{len(rows)} 招＋{len(states_patch)} 状态＋{len(gear_rows)} 装备）')
        return 0
    if not args.write:
        print(f'{TAG}：改写表与生成结果不一致（{len(rows)} 招＋{len(states_patch)} 状态＋{len(gear_rows)} 装备），传 --write 更新')
        return 1

    text = path.read_text(encoding='utf-8')
    for sec in ('skills', 'states', 'gear'):
        for k, v in new[sec].items():
            if sr[sec].get(k) != v:
                text = patch_line(text, sec, k, v)
    assert json.loads(text) == new, '文本补丁结果与生成结果不一致'
    path.write_text(text, encoding='utf-8')
    print(f'{TAG}：已写入 {len(rows)} 招＋{len(states_patch)} 状态＋{len(gear_rows)} 装备')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
