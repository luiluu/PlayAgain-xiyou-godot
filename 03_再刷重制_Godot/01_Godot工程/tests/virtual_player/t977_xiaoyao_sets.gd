extends "res://tests/tools/t766_xiaoyao_lag.gd"
## 【cc·T977】李逍遥 10753 带外源攻速（自带＋道法连击＋指虎＝400%）打 4 个敌人，合并演出开／关各量一次帧数


func _set_extra_times(a: XActor, _n: int) -> void:
	var zq := XZhenqi.data(a)
	zq.daofa = {"lianji": 1}
	zq.daofaStages = {"lianji": 3}
	zq["brand_realm"] = 4
	zq["brand"] = XTianqiBrand.node_of(4)
	zq.erase(XTianqiBrandRealm.KEY)
	XZhenqi.learn_key(a, "daofa:lianji")
	a.equips[1] = XTianqiBreaker.make("zhihu", "seal", XState.current)  # 副手放指虎：装备池 100
	a.state_ids.append(2564)  # 人剑合一：自带那一套
	a.refresh_passive()
	a.param_mark_dirty()
	a.read_touch()
	print("T977X speed=%s own=%d lianji=%d gear=%d" % [XTianqiAttackLine.speed_text(a), XTianqiLedger.own_attack_times(a), XTianqiAttackLine.lianji_pct(a), XTianqiAttackLine.gear_pct(a)])


func _run() -> void:
	XSave.dir_override = "user://test_t977_xiaoyao_sets"
	XConfig.path_override = XSave.dir().path_join("options.json")
	XMessageBox.auto = true
	var troop := 0
	var t: Array = XDB.table("Troops")
	for i in t.size():
		if t[i] is Dictionary and (t[i].get("members", []) as Array).size() == 4:
			troop = i
			break
	for on in [true, false]:
		XXiaoyao.COMPACT_SEQ = on
		print("T977X compact=%s troop=%d" % [on, troop])
		await _scene_case(true, troop, 10753, 4, true, false, 4)
	print("T977X_DONE")
	get_tree().quit.call_deferred(0)
