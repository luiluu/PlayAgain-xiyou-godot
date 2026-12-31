#!/usr/bin/env python3
"""装备卡核数.py 的「卡面写了数、数值区要有」那一段（T1032）：删掉数值、换并列写法、混进相近名目时要能认出来。"""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import 装备卡核数 as chk  # noqa: E402

W1683 = "特效:全元素伤+20%，爆伤+20%，1-45技能伤+12%，伤害+10%"
FULL = ["暴击率", "除物理外全系伤害", "技能伤害", "爆伤", "伤害"]


def kinds(line, labels):
    return [k for k, _ in chk.unmet([line], labels)]


class TestUnmet(unittest.TestCase):
    def test_general_damage_not_covered_by_element_or_skill(self):
        self.assertEqual(kinds(W1683, FULL), [])
        self.assertEqual(kinds(W1683, FULL[:-1]), ["伤害百分比"])  # 删掉伤害标签，剩下的元素伤、技能伤不能顶替
        self.assertEqual(kinds(W1683.replace("伤害+10%", "终伤+10%"), FULL[:-1]), ["伤害百分比"])

    def test_flat_mitigation_not_covered_by_percent(self):
        line = "特效:重装骑士(受到的所有伤害-600)"
        self.assertEqual(kinds(line, ["每段承伤"]), [])
        self.assertEqual(kinds(line, ["物理承伤", "承伤"]), ["承伤固定值"])

    def test_joined_crit_and_final(self):
        for line in ("特效:爆伤、终伤+50%", "特效:终伤、爆伤+50%", "特效:终伤 爆伤+50%", "特效:暴击伤害，最终伤害+50%"):
            self.assertEqual(kinds(line, ["神圣伤害"]), ["爆伤", "伤害百分比"], line)
            self.assertEqual(kinds(line, ["爆伤", "伤害"]), [], line)

    def test_heal_without_plus(self):
        self.assertEqual(kinds("特效:桃木(治疗值4500)", ["治疗"]), ["治疗值"])
        self.assertEqual(kinds("特效:桃木(治疗值+4500)", ["每次治疗"]), [])
        self.assertEqual(kinds("特效:桃木(治疗值+4500)", ["每次主动治疗"]), [])  # T1034 改的名目

    def test_element_and_skill(self):
        self.assertEqual(kinds("特效:黑暗伤+2%", ["黑暗伤害"]), [])
        self.assertEqual(kinds("特效:黑暗伤+2%", ["伤害"]), ["限定伤害"])
        self.assertEqual(kinds("特效:1-45技能伤+12%", ["黑暗伤害"]), ["技能伤害"])
        self.assertEqual(kinds("特效:凡技伤害 +20%，玄技、天技伤害 +15%", ["技能伤害"]), [])
        self.assertEqual(kinds("特效:暴击伤害+20%", ["爆伤"]), [])

    def test_ahead_exempt(self):  # T1028 那两件：合进来后认出的类别要和登记的对上
        for k, line in (("A:4528", "特效：交替施放「日之呼吸」与「水之呼吸」主动伤害技能时，此技能伤害 +15%"),
                        ("A:4567", "特效：施放「弹跳水疗法·治」后，下次「弹跳水疗法」或「过饱和心意注射」伤害 +15%（至多保有 1 层）")):
            self.assertEqual({(k, x) for x in kinds(line, [])}, {q for q in chk.EXEMPT_AHEAD if q[0] == k})


if __name__ == "__main__":
    unittest.main()
