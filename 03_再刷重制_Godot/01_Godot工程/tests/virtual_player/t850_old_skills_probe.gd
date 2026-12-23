extends "res://tests/virtual_player/t527_trade_probe.gd"
## T850：九人老招改写复量。沿用 T527 口径（炼狱毕业装、36 层、单木桩、换伤支全选），只在建档后把各人的事件招学上、
## 小青心法摆满 20 层，再配 --force-all-tiers 把本角色改写招逐个强制量一遍。用法同 T527，另加 --force-all-tiers --act-tail。

const LEARN := {87: [5844, 5843, 5847, 5848, 5849, 5850, 5852, 5853, 5854], 91: [7481, 7471, 7476], 103: [7088, 7091], 58: [6140, 6132, 6128, 6129, 6130, 6131],
	12: [2839, 2840], 88: [5889, 5890], 41: [3705, 3700, 2843], 42: [2841, 3700], 43: [3704, 3700], 44: [3701, 3700]}


## 在成长（熟练度 80%）之前学上，跟别的招同一档熟练度
func _secrets(a: XActor) -> void:
	super._secrets(a)
	var id := int(a.actor_id)
	for sid in LEARN.get(id, []):
		if not a.skill_ids.has(sid):
			a.learn_skill(sid)
	if id == 58:
		XState.current.set_variable(375, 20)
	if id == 88 and a.skill_ids.has(5877):  # 眼睛最高阶（同时只有一只）
		a.forget_skill(5877)
		a.learn_skill(5882)
