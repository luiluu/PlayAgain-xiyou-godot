extends "res://tests/virtual_player/xiyou_all_same_seed.gd"
## T939：西游档全员同种子对照，另给出手的人穿上带 A／B／C 技能增伤的装备（1223 三档 +50%、1875 A20 B15 C15），
## 证明西游档仍按技能标签吃、数一点没变。在本分支和 main 的 modes/xiyou 上各跑一遍，逐行比。-- --out=<文件>


func _act_once(s: XState, troop: int, actor_id: int, sid: int, states := 0, self_rate_state := 0) -> Dictionary:
	var a: XActor = s.actor(actor_id)
	a.keep_unequippable = true
	a.equips[0] = XActor.make_equip("weapon", 1223)
	a.equips[1] = XActor.make_equip("armor", 1875)
	a.param_mark_dirty()
	a.refresh_passive()
	if (a.passive_cache().skillTypeDvup as Dictionary).size() != 3:
		print("ERR 没穿上：", actor_id)
	return super(s, troop, actor_id, sid, states, self_rate_state)
