class_name XTianqiWeakMarks
extends RefCounted
## 【cc·T856·未经审查】天启篇弱者专属词条共用件「场上标记」：某人的某条专属挂在敌人（或队友）身上的计时标记（雪痕、致残……）。
## 不是状态：不进状态栏、不吃免疫和首领折半、不会被净化；要减属性的另挂真状态。
## 存在主人本场库存里（XTianqiWeakAffix.stock），所以主人换装、卸下、倒下、离场、战斗结束都跟着清，不写存档。
## 回合数按自然回合：put 时写 turns，每个自然回合结束 tick 减 1，到 0 摘掉（当回合挂的，当回合末也减，同「回合末到期」的状态）。
## 用法：处理对象 root_end 里 put／take，turn_end 里 tick，每根收尾 prune 一次（目标倒下就摘，拉起来也不再有）。

const SLOT := "marks"


static func _map(logic, owner, key: String) -> Dictionary:
	var s := XTianqiWeakAffix.stock(logic, owner, key)
	if s.is_empty() and not XTianqiWeakAffix._active(logic):
		return {}
	if not s.has(SLOT):
		s[SLOT] = {}
	return s[SLOT]


## 挂上或刷新（同一个目标只有一处）；目标不合法（倒下、不在场）不挂
static func put(logic, owner, key: String, t, turns: int) -> bool:
	if turns <= 0 or not XTianqiWeakAffix.legal(logic, t):
		return false
	_map(logic, owner, key)[t] = turns
	return true


static func left(logic, owner, key: String, t) -> int:
	return int(_map(logic, owner, key).get(t, 0)) if t != null else 0


static func has(logic, owner, key: String, t) -> bool:
	return left(logic, owner, key, t) > 0


## 用掉：有就摘下返回 true
static func take(logic, owner, key: String, t) -> bool:
	return has(logic, owner, key, t) and _map(logic, owner, key).erase(t)


## 带标记、此刻合法的目标，按场上位置排
static func list(logic, owner, key: String) -> Array:
	var m := _map(logic, owner, key)
	return (logic.enemies + logic.actors).filter(func(b): return m.has(b) and XTianqiWeakAffix.legal(logic, b))


## 倒下、离场的摘掉
static func prune(logic, owner, key: String) -> void:
	var m := _map(logic, owner, key)
	for t in m.keys():
		if not XTianqiWeakAffix.legal(logic, t):
			m.erase(t)


## 自然回合结束
static func tick(logic, owner, key: String) -> void:
	var m := _map(logic, owner, key)
	for t in m.keys():
		m[t] = int(m[t]) - 1
		if int(m[t]) <= 0 or not XTianqiWeakAffix.legal(logic, t):
			m.erase(t)
