class_name XTianqiCountFix
extends RefCounted
## 【cc·天启篇·未经审查】T847 原版缺陷：持有数读进变量的公共事件只在「手里还有」时才写
## （111 [有物品] → 122 变量＝持有数）。东西在商店花光、卖光后变量停在旧数，后面照旧数判定：
## - 2488 安慰奖券 → 变量 1464：大厅 EV061 秘籍抽奖可以白抽；
## - 2489 人道意志碎片 → 变量 1478：大厅 EV063 丹药抽奖可以白抽；
## - 1315 九种炼材 → 变量 376～546（开战事件 1320 读）：材料没了，招式照旧按旧数加伤。
## 启封里把那层「手里还有」的判断去掉：每次跑到都按背包实有数重写，没有就是 0，原事件自己提示数量不够。
## 只改返回的指令副本，不动数据库；西游档原样。回退开关 ENABLED。

static var ENABLED := true

const EVENTS := [1315, 2488, 2489]


static func event_list(s, ce_id: int, list: Array) -> Array:
	if not ENABLED or not EVENTS.has(ce_id) or s == null or not XTianqi.active(s):
		return list
	var out := []
	var i := 0
	while i < list.size():
		# 111 [8, 物品] ／ 122 持有数 ／ 0 空行 ／ 412 → 只留 122
		if i + 3 < list.size() and _is_guarded_count(list[i], list[i + 1]) \
				and int(list[i + 2].code) == 0 and int(list[i + 3].code) == 412:
			out.append({"code": 122, "indent": list[i].indent, "parameters": list[i + 1].parameters})
			i += 4
			continue
		out.append(list[i])
		i += 1
	return out


static func _is_guarded_count(cond: Dictionary, write: Dictionary) -> bool:
	if int(cond.code) != 111 or int(write.code) != 122 or int(cond.parameters[0]) != 8:
		return false
	var p: Array = write.parameters
	return int(p[3]) == 3 and int(p[4]) == 0 and int(p[5]) == int(cond.parameters[1])
