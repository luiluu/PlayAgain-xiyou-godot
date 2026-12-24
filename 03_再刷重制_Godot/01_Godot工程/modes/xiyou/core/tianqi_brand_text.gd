class_name XTianqiBrandText
extends RefCounted
## T904：启封修行·详细页的烙印常驻代价说明。单独放天启篇模块（发行包里整份换空壳，玩法名不随西游代码进包）。

## 启封烙印常驻代价的白话说明（T904：只列名字时玩家以为是治疗、复活坏了）。数字从 brand.json 读，改表跟着变。
## 「每场限复活 1 次」本身就是一句话，不另写。
const TEXT_BIRD := "出头鸟：上回合打过敌人时，更容易被敌人单体招盯上"
const TEXT_THIN := "皮薄：物防、魔防降低，烙印越深降得越多，最多 %d%%"
const TEXT_WEAK_HEAL := "虚不受补：战斗中生命高于 %d%% 时，受到的回复只剩 %d%%"
const TEXT_NO_GROUP := "不合群：收不到队友的全体治疗、辅助和道具；单体照常"
const TEXT_BURN := "烧命：每次出手前失去当前生命 %d%%，不会因此倒下"
const TEXT_ONE_LIFE := "一条命：战斗中倒下后无法复活"


static func cost_lines(a, s: XState) -> Array:
	var out := []
	for row in XTianqiBrand.data().get("costs", {}).get("list", []):
		var key := str(row.get("key", ""))
		if not XTianqiBrand.has_cost(a, key, s):
			continue
		match key:
			"bird":
				out.append(TEXT_BIRD)
			"thin":
				out.append(TEXT_THIN % roundi(float(row.get("at_full", 0.25)) * 100.0))
			"weak_heal":
				out.append(TEXT_WEAK_HEAL % [roundi(float(row.get("hp_above", 0.5)) * 100.0), roundi(float(row.get("heal_mult", 0.5)) * 100.0)])
			"no_group":
				out.append(TEXT_NO_GROUP)
			"burn":
				out.append(TEXT_BURN % roundi(float(row.get("hp_pct", 0.04)) * 100.0))
			"one_life":
				out.append(TEXT_ONE_LIFE)
	return out
