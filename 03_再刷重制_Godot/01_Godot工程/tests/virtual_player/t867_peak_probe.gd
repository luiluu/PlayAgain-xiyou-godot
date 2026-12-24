extends "res://tests/virtual_player/t687_peak_probe.gd"
## 【cc·T867】全角色峰值。口径、参数和 t687_peak_probe 逐字相同，只多一处：147 非天带上十场剑道争锋全胜学到的招和被动
## （同 t849_feitian_probe 的 --feitian=full，启封走得到的上限）。93 炭治郎分日呼、水呼两支，另用 t760_tanjiro_t687_probe 量。


## 【cc·T870】--event-tail：出招以后再把这次行动预约的公共事件（效果 44 → CE → 339 强制行动，如命运之手 6861 → CE1213）和强制行动队列
## （暴击追加等，XStateEffects.queue_force）跑完，打到木桩的段另记进 report.event_casts，不并进原来的 peak（原量数逐字不变）。
## 每条 {actor, skill, forced, n 采样次数, base [每次本体], ev [每次事件段合计], hits [每次事件段数], by {技能号: 合计}}。
## 原探针按「有改写伤害的招」逐个量，所以事件强制出来的招（6862～6867、6875）本来就单独量到了；漏的是「本体＋事件」连着打的合计，
## 和本体没有伤害、又没进改写表的招。--fold=0：在本进程里关掉 T870 折算（改前对照）。
var event_casts := {}
var _ev_key := ""


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--fold=0"):
		XTianqiBase.STAT_FOLD = false
		XTianqiSkills.reload_table()
		print("T870|fold=0")
	if OS.get_cmdline_user_args().has("--t871=0"):
		XTianqiBase.TUNE_T871 = false
		XTianqiSkills.reload_table()
	super._ready()


func _run() -> void:
	super._run()
	if OS.get_cmdline_user_args().has("--event-tail"):
		report["event_casts"] = event_casts.values()
		if out_path != "":
			var f := FileAccess.open(out_path, FileAccess.WRITE)
			if f != null:
				f.store_string(JSON.stringify(report, " "))


func _cast_whole(logic, u, sk: Dictionary, e, facs: Dictionary, input_landing := false) -> Dictionary:
	if not OS.get_cmdline_user_args().has("--event-tail"):
		return super._cast_whole(logic, u, sk, e, facs, input_landing)
	XStateEffects.clear_queues()
	if int(u.actor_id) == 94:  # 命运编织者：条件全中＝六种命运已集齐五种以上，命运之手连终极 6875 一起放
		for sw in range(2261, 2267):
			logic.state.set_switch(sw, true)
	var out := super._cast_whole(logic, u, sk, e, facs, input_landing)
	var rows := _event_rows(logic, e)
	var base := 0.0
	for v in out.segs:
		base += float(v)
	_event_note(int(u.actor_id), int(sk.id), base, rows)
	return out


## 跑完预约；开战自带的 CE1320 不算预约
func _event_rows(logic, e) -> Array:
	var rows := []
	var ce := XBattleCommonEvent.direct_reserved(logic)
	if (ce > 0 and ce != XBattleCommonEvent.START_EVENT) or XStateEffects.has_pending_forces():
		XStateEffects.force_critical = true
		_hits_skill(logic.run_events(), e, rows)
		XStateEffects.force_critical = false
	XStateEffects.clear_queues()
	return rows


func _event_note(id: int, sid: int, base: float, rows: Array) -> void:
	var key := "%d|%d|%s" % [id, sid, _prime_forced]
	if not event_casts.has(key):
		event_casts[key] = {"actor": id, "skill": sid, "forced": _prime_forced, "base": [], "ev": [], "hits": [], "by": {}}
	var r: Dictionary = event_casts[key]
	var sum := 0.0
	for x in rows:
		sum += float(x[1])
		r.by[str(x[0])] = roundi(float(r.by.get(str(x[0]), 0)) + float(x[1]))
	r.base.append(roundi(base))
	r.ev.append(roundi(sum))
	r.hits.append(rows.size())


## 原探针不量的招（没有改写伤害、或目标不是敌人）里带公共事件的，各放 5 次只看事件段
func _event_extra(s: XState, a: XActor) -> void:
	var id := int(a.actor_id)
	var snapshot := s.to_dict().duplicate(true)
	var battle_seed := 20261117 + id + seed_off
	var probe := _lianyu_battle(s, a, battle_seed)
	var skills: Array = probe.battle_skills(a).duplicate()
	probe.end_battle()
	for sk in skills:
		var spec := XTianqiSkills.spec(int(sk.id))
		if XSmartAI.for_opponent(sk) and (spec.has("damage") or spec.has("variants")) and not spec.has("heal"):
			continue
		if not sk.get("effects", []).any(func(x): return int(x.get("code", 0)) == 44) and not str(sk.get("note", "")).to_lower().contains("common event"):
			continue
		for n in 5:
			var s2 := XState.from_dict(snapshot.duplicate(true))
			XState._become_current(s2)
			var u := s2.actor(id)
			var logic := _lianyu_battle(s2, u, battle_seed + n)
			var e = logic.enemies[0]
			e.hp = e.mhp
			if id == 94:
				for sw in range(2261, 2267):
					s2.set_switch(sw, true)
			XStateEffects.clear_queues()
			XStateEffects.force_critical = true
			var own := []
			_hits_skill(logic.execute(u, sk, e if XSmartAI.for_opponent(sk) else u, true), e, own)
			XStateEffects.force_critical = false
			var base := 0.0
			for x in own:
				base += float(x[1])
			_event_note(id, int(sk.id), base, _event_rows(logic, e))
			logic.end_battle()
	XState._become_current(s)


func _lianyu_state(id: int) -> XState:
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--fix="):  # 试补法：读表之后换一次
			load("res://tests/virtual_player/t867_modes.gd").apply_fix(x.substr(6))
	var s := super._lianyu_state(id)
	if id == 99:  # T871：--wear=4994 小明戴唐门の屌丝，--wear=0 专属栏空着；不带这个参数照原来
		for x in OS.get_cmdline_user_args():
			if x.begins_with("--wear="):
				_wear(s, s.actor(id), int(x.substr(7)))
	if id != 147:
		return s
	var a := s.actor(id)
	for sid in [10547, 10494, 10485, 10486, 10487, 10488, 10546, 10482, 10548]:
		a.learn_skill(sid)
	for v in range(1580, 1590):
		s.set_variable(v, 1)
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	return s


func _wear(s: XState, a: XActor, armor: int) -> void:
	for slot in a.equip_slots().size():
		if int(a.equip_slots()[slot]) != 13:
			continue
		var old = a.equips[slot]
		var it := XGear.template("armor", armor) if armor > 0 else {}
		if armor > 0 and not XEquipment.fits(a, slot, it):
			push_error("T871 小明专属装不上：%d" % armor)
			invalid = true
		a.equips[slot] = it.duplicate(true) if armor > 0 else null
		a.param_mark_dirty()
		a.refresh_passive()
		a.recover_all()
		print("T871_WEAR|%d|%s -> %s" % [slot, str(old.get("name", "")) if old is Dictionary else "空", str(it.get("name", "空"))])


## 【cc·T870】--panel-only：不出招，只打印开战后的八项面板（T870_PANEL），给副属性折算表做实测对照
func _measure_lianyu(s: XState, a: XActor, tier: String) -> Dictionary:
	if not OS.get_cmdline_user_args().has("--panel-only"):
		if OS.get_cmdline_user_args().has("--event-tail"):
			_event_extra(s, a)
		return super._measure_lianyu(s, a, tier)
	var logic := _lianyu_battle(s, a, 20261117 + int(a.actor_id) + seed_off)
	print("T870_PANEL|%d|%s" % [int(a.actor_id), JSON.stringify(range(8).map(func(i): return roundi(a.param(i))))])
	logic.end_battle()
	return {}
