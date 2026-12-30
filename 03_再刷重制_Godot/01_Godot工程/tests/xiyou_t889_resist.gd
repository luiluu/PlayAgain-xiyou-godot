extends Node
## 【cc·T889】启封防御公式只看抗性（D508）＋结算只分物理、魔法、真实（D511）专项
## 1. 公式：基准÷(基准＋抗性)、负抗 2－基准÷(基准－抗性)、5% 保底、0 附近连续、单调
## 2. 顺序：减抗在 param 里先算完，无视只啃正的，固定穿透最多减到 0
## 3. 正式结算：通过率跟攻击方物攻、敏捷、幸运、生命、防御都无关；真实不看；混合两份各过各的
## 4. 表：36 层都有、整数、随层不降；层数各来源
## 5. 敌人出伤找平：打本层标准抗性的人跟旧公式一样，场上加攻不改通过率；FOE_LEVEL 关掉＝纯通过率
## 6. 开关 ON 关：逐点回旧公式（含 T533／T870 那段）；西游档开关无关
## 7. D511：固定数归进物理／魔法、必中按类型取承伤、keep 照旧不过抗性、面板型机制过一次、实扣型不再过；KINDS 关＝只换公式
## 9. 直接扣血：叠毒、附骨之疽、轮回困难附加、一株莲各过一次抗性；真伤不被铜墙铁壁减半；数据里动生命的状态、技能都登记过
## 8. 说明卡表头「伤害类型」跟结算读的是同一个

var results: Array = []
const R := preload("res://modes/xiyou/core/tianqi_resist.gd")


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _near(a: float, b: float, eps := 1e-6) -> bool:
	return absf(a - b) <= eps * maxf(1.0, absf(b))


func _state(tianqi := true) -> XState:
	var w: Array = XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "jianxian", w.slice(0, 5))
		XTianqi.take_pending()
	else:
		s = XState.new()
	for id in w.slice(0, 5):
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	XState.current = s
	for id in w.slice(0, 5):
		s.actor(id).change_level(81)
		s.actor(id).recover_all()
	return s


func _raw(over := {}) -> Dictionary:
	var it := {"id": 99889, "scope": 1, "hitType": 1, "stypeId": 1, "mpCost": 0, "tpCost": 0, "damage": {"type": 1, "elementId": 0, "critical": false, "variance": 0, "formula": "a.atk * 4"}, "effects": [], "note": ""}
	it.merge(over, true)
	return it


func _calc(item: Dictionary, a, b, more := {}) -> Dictionary:
	var o := {"critical": false, "variance": false, "rawValue": 10000.0}
	o.merge(more, true)
	return XDamage.calculate(item, a, b, o)


func _row(item: Dictionary, a, b, more := {}) -> Dictionary:
	return _calc(item, a, b, more).get("breakdown", {}).get("row", {})


## 9. 直接扣血的入口（T889 返工：小A 复核 P1-1、P1-2、P2-1、P2-2、P2-4）
func _walk(node, f: Callable) -> void:
	if node is Dictionary:
		f.call(node)
		for k in node:
			_walk(node[k], f)
	elif node is Array:
		for c in node:
			_walk(c, f)


## 状态脚本跑一次，回持有者（或目标）掉了多少血
func _script_loss(phase: String, id: int, holder, src, victim, item := {}) -> float:
	var hp0: float = victim.hp
	victim.hp = victim.mhp
	holder.state_data["_stackingPoison"] = 0
	holder.state_origins[id] = weakref(src)
	var before: float = victim.hp
	var ctx := {"execute": true, "attacker": src, "defender": victim, "item": item, "value": 100.0, "record": {}, "resources": XResourceContext.new()}
	XStateEffects.run_one(phase, holder, XDB.rec("States", id), ctx)
	var lost: float = before - victim.hp
	victim.hp = hp0
	victim.refresh_resources()
	return lost


func _direct_loss(s: XState, lg, a: XActor, e: XEnemy, base: float) -> void:
	XAlienBattle._logic_ref = weakref(lg)
	var std := R.std_resist(R.current_floor(lg))
	for spec in [["894", 3, "regenerate"], ["550", 3, "regenerate"], ["260", 5, "regenerate"]]:
		var id := int(spec[0])
		var i: int = spec[1]
		R.KINDS = false
		var old := _script_loss(spec[2], id, a, e, a)
		R.KINDS = true
		var got := _script_loss(spec[2], id, a, e, a)
		var want := old * R.pass_rate(R.resist_of(a, i), base) / R.pass_rate(std, base)
		_check("d9_state_%d" % id, old > 0.0 and absf(got - minf(want, a.mhp)) <= 2.0 and got != old, [old, got, want])
		a.add_param(i, 20000)
		var hard := _script_loss(spec[2], id, a, e, a)
		a.add_param(i, -20000)
		_check("d9_state_%d_resist_matters" % id, hard < got, [got, hard])
	# 我方挂给敌人的不找平
	_check("d9_ours_no_level", _near(R.mech_rate(lg, a, e, "state:550"), R.pass_rate(R.resist_of(e, 3), base)))
	# 轮回困难：攻击、魔攻各过各的
	R.KINDS = false
	var add_old := _script_loss("establish", 1460, e, e, a, _raw())
	R.KINDS = true
	var add_new := _script_loss("establish", 1460, e, e, a, _raw())
	var want_add := floorf(roundf(e.atk * e.output_scale) * R.mech_rate(lg, e, a, "param:atk")) + floorf(roundf(e.mat * e.output_scale) * R.mech_rate(lg, e, a, "param:mat"))
	_check("d9_param_damage", add_old > 0.0 and absf(add_new - minf(want_add, a.mhp)) <= 2.0, [add_old, add_new, want_add])
	# 一株莲：同一份回复量，按各自魔抗
	var sk := XDB.rec("Skills", 7303)
	var ally: XActor = s.actor(int(s.party[1]))
	ally.hp = ally.mhp
	var loss := []
	for plus in [0, 50000]:
		e.add_param(5, plus)
		e.param_cells = []
		e.hp = e.mhp
		var rows: Array = lg._lotus_strike(a, sk, [ally], {ally: ally.mhp - 200.0})
		loss.append([rows[0].hp, floorf(100.0 * lg._lotus_rate(a, sk, e, int(sk.damage.elementId)) * R.pass_rate(R.resist_of(e, 5), base) * 4.0)])  # T996：10 层守层者的「轮回困难」减伤折成血 ×2，不过 React 的直伤同乘 2；夹具拿掉了开局指令，没有「怪承伤减半」，T996 的 K 0.5→1.0 在这里没人抵消，再 ×2
		e.add_param(5, -plus)
		e.param_cells = []
	e.hp = e.mhp
	_check("d9_lotus", loss[0][0] == loss[0][1] and loss[1][0] == loss[1][1] and loss[1][0] < loss[0][0], loss)
	# 3640 不带毒
	_check("d9_3640_clean", XDB.rec("Skills", 3640).effects.filter(func(x): return int(x.code) == 21 and int(x.dataId) == 643).is_empty(), XDB.rec("Skills", 3640).effects)
	# 真伤不被铜墙铁壁、天使庇护减半，也不消耗次数
	var RS := XTianqiRunewordSigs
	var st := RS._store(lg)
	st.first_hit_ready[a] = true
	st.aegis[a] = true
	var act: bool = RS._active(lg)
	var tv := RS.hp_damage(lg, e, a, 100.0, XDB.rec("Skills", 2602))
	_check("d9_true_not_halved", act and tv == 100.0 and st.first_hit_ready[a] == true and st.aegis.has(a), [act, tv])
	_check("d9_normal_halved", RS.hp_damage(lg, e, a, 100.0, phys_rec()) < 60.0)
	st.first_hit_ready[a] = false
	st.aegis.erase(a)
	# 正负抗跨 0 点：仓库、首领倍率两边都乘
	_check("d9_unclamped_same_scale", _near(e.param_unclamped(3), e.param(3), 2e-3), [e.param_unclamped(3), e.param(3), e.warehouse_rate(), e.boss_attribute_rate()])
	# 登记齐不齐：启封实际生效的状态、技能里动生命的都要在 mechs 或 scripts
	var mechs: Dictionary = R.kinds().mechs
	var ok_scripts: Dictionary = R.kinds().scripts
	var miss := []
	var seen := 0
	for i in XDB.table("States").size():
		var rec := XDB.rec("States", i)
		if rec.is_empty():
			continue
		var key := "state:%d" % i
		var hit := false
		for ef in rec.get("effects", []):
			var op := str(ef.get("op", ""))
			if op == "poison_tick":
				hit = true
			elif op == "user_param_damage":
				for p in ef.params:
					if not mechs.has("param:" + str(p)):
						miss.append("param:" + str(p))
			elif not op in ["hit_extra_pct", "revive"]:  # 从实扣折的、拉起倒下的人
				var found := [str(ef.get("resource", "")) == "hp"]
				_walk(ef, func(d): found[0] = found[0] or str(d.get("resource", "")) == "hp" or str(d.get("name", "")) == "set_hp")
				hit = hit or found[0]
		var d = rec.get("dot")
		if d is Dictionary and not d.is_empty() and not bool(d.get("healing", false)):
			var pct := not XTianqiBase.abs_entry("state_dot", i).is_empty() and str(XTianqiBase.abs_entry("state_dot", i).new.get("mode", "")) != "raw"
			hit = hit or str(d.get("kind", "")) == "tianqi" or XExtDot._reads_origin(d.get("program", {})) or not (pct or _reads_holder(d.get("program", {})))
		if hit:
			seen += 1
			if not mechs.has(key) and not ok_scripts.has(str(i)):
				miss.append("%s %s" % [key, rec.get("name")])
	for i in XDB.table("Skills").size():
		for rec in [XDB.rec("Skills", i), XDB.foe_skill(i)]:
			var got := {}
			_walk(rec.get("damage", {}), func(d): if str(d.get("op", "")) == "gain" and str(d.get("resource", "")) == "hp" and str(d.get("receiver", "")) == "b": got["skill:%d" % i] = 1)
			for ph in (rec.get("yepSeq") if rec.get("yepSeq") is Dictionary else {}).values():
				for row in ph:
					var cmd := str(row[0]).strip_edges().to_upper()
					if cmd.begins_with("HP -") and not cmd.contains("%") and not (row.size() > 1 and str(row[1]).to_upper().contains("USER")):
						got["seq:%d" % i] = 1
			seen += got.size()
			for k in got:
				if not mechs.has(k) and not miss.has(k):
					miss.append(k)
	_check("d9_all_registered", seen > 40 and miss.is_empty(), [seen, miss])


func phys_rec() -> Dictionary:
	return XDB.rec("Skills", 1)


func _reads_holder(program: Dictionary) -> bool:
	var f := [false]
	_walk(program, func(d): f[0] = f[0] or (str(d.get("receiver", "")) == "b" and str(d.get("name", "")) == "mhp"))
	return f[0]


func _run() -> void:
	# 1. 公式
	_check("f1_zero", R.pass_rate(0.0, 500.0) == 1.0)
	_check("f1_equal_half", _near(R.pass_rate(500.0, 500.0), 0.5))
	_check("f1_neg", _near(R.pass_rate(-500.0, 500.0), 1.5) and R.pass_rate(-1e12, 500.0) < 2.0)
	_check("f1_floor", R.pass_rate(1e9, 500.0) == 0.05)
	_check("f1_continuous", absf(R.pass_rate(0.001, 500.0) - R.pass_rate(-0.001, 500.0)) < 1e-5)
	var mono := true
	for x in range(-2000, 2000, 50):
		mono = mono and R.pass_rate(x, 500.0) >= R.pass_rate(x + 50, 500.0)
	_check("f1_monotone", mono)
	# 2. 顺序
	_check("o2_pen_positive_only", R.after_pen(-300.0, 0.6, 50.0) == -300.0 and R.after_pen(0.0, 0.6, 50.0) == 0.0)
	_check("o2_pct_then_flat", _near(R.after_pen(1000.0, 0.6, 50.0), 550.0) and R.after_pen(40.0, 0.5, 50.0) == 0.0)
	# 4. 表
	var d := R.data()
	var ok := true
	for f in range(1, 37):
		for k in ["base", "std_resist"]:
			var v = d.get(k, {}).get(str(f))
			ok = ok and v != null and float(v) == floorf(float(v)) and float(v) > 0.0
		if f > 1:
			ok = ok and R.base_of(f) >= R.base_of(f - 1)
	_check("t4_table_complete", ok)
	_check("t4_level_floor", XTianqiEnemyLine.level_floor(25) == 8 and XTianqiEnemyLine.level_floor(55) == 21 and XTianqiEnemyLine.level_floor(81) == 36)

	var s := _state(true)
	var a: XActor = s.actor(int(s.party[0]))
	_check("t4_maps", true)
	for row in [[67, 30], [69, 21], [203, 17], [138, 23], [87, 31], [149, 11]]:
		s.map_id = row[0]
		_check("t4_map_%d" % row[0], R.place_floor(s) == row[1], R.place_floor(s))
	s.map_id = 4
	var lg := XBattleLogic.new()
	lg.setup(XGuardianRework.TROOPS[10], s, XBattleRandom.create("t889"))
	_check("t4_guardian_battle_floor", R.current_floor(lg, s) == 10, R.current_floor(lg, s))
	var e: XEnemy = lg.enemies[0]
	var base := R.base_of(10)
	# 3. 正式结算
	var phys := _raw()
	var mag := _raw({"hitType": 2})
	R.KINDS = false
	var r0 := float(_row(phys, a, e).defense)
	_check("c3_pass_value", _near(r0, R.pass_rate(R.resist_of(e, 3), base)), [r0, e.def, base])
	_check("c3_magic_uses_mdf", _near(float(_row(mag, a, e).defense), R.pass_rate(R.resist_of(e, 5), base)))
	for i in [0, 2, 3, 4, 6, 7]:
		a.add_param(i, 5000)
		_check("c3_independent_of_param_%d" % i, _near(float(_row(phys, a, e).defense), r0), _row(phys, a, e).defense)
		a.add_param(i, -5000)
	_check("c3_true_ignores", _near(float(_row(phys, a, e, {"kind": "true"}).defense), 1.0))
	var it_mix: Dictionary = {}
	for id in [7020, 1094, 10174]:
		if XDamage.item_mode(XDB.rec("Skills", id)) == "mixed":
			it_mix = XDB.rec("Skills", id)
	if not it_mix.is_empty():
		var c := _calc(it_mix, a, e)
		var w: Array = c.breakdown.weights
		_check("c3_mixed_two_parts", _near(float(c.breakdown.row.defense), w[0] * R.pass_rate(R.resist_of(e, 3), base) + w[1] * R.pass_rate(R.resist_of(e, 5), base), 1e-5), [w, c.breakdown.row.defense])
	# 减到负抗
	var def0 := e.def
	e.add_param(3, -int(def0) - 1000)
	e.param_cells = []
	_check("c3_negative_resist", e.def <= 0.0 and R.resist_of(e, 3) < 0.0 and float(_row(phys, a, e).defense) > 1.0, [e.def, R.resist_of(e, 3), _row(phys, a, e).defense])
	e.add_param(3, int(def0) + 1000)
	e.param_cells = []
	_check("c3_restore", _near(float(_row(phys, a, e).defense), r0))
	# 5. 找平
	var std := R.std_resist(10)
	var fo := R.foe_out(lg, e, a)
	_check("l5_std_same_as_old", _near(R.pass_rate(std, base) * float(fo[0]), XDamage.defense_rate(e.param_base(2) * e.warehouse_rate() * e.boss_attribute_rate(), std), 1e-5), fo)
	var p1 := float(_row(phys, e, a).defense)
	e.add_param(2, 9999)
	e.param_cells = []
	_check("l5_buff_not_in_pass", _near(float(_row(phys, e, a).defense), p1))
	e.add_param(2, -9999)
	e.param_cells = []
	R.FOE_LEVEL = false
	_check("l5_switch", _near(float(_row(phys, e, a).defense), R.pass_rate(R.resist_of(a, 3), base)))
	R.FOE_LEVEL = true
	# 逐只排除：按新公式铺过数的怪不找平，别的怪、别的层照旧
	var fs: Dictionary = R.data().get("foe_set", {}).duplicate(true)
	var eid := str(int(e.enemy_id))
	var bare := R.pass_rate(R.resist_of(a, 3), base)
	R.data()["foe_set"] = {eid: [float(R.current_floor(lg))]}
	_check("l5_set_this_floor", _near(float(_row(phys, e, a).defense), bare) and R.foe_out(lg, e, a) == [1.0, 1.0] and R.fixed_out(lg, e, a) == [1.0, 1.0])
	R.data()["foe_set"] = {eid: []}
	_check("l5_set_all_floors", _near(float(_row(phys, e, a).defense), bare))
	R.data()["foe_set"] = {eid: [float(R.current_floor(lg) + 1)], "1": []} if eid != "1" else {eid: [float(R.current_floor(lg) + 1)]}
	_check("l5_set_other", _near(float(_row(phys, e, a).defense), p1))
	R.data()["foe_set"] = fs
	_check("l5_reduction_pct", _near(R.reduction_pct(base, 10), 50.0) and _near(R.reduction_pct(-base, 10), -50.0) and R.reduction_pct(0.0, 10) == 0.0)
	# 6. 开关
	R.ON = false
	_check("s6_off_old", _near(float(_row(phys, a, e).defense), XDamage.defense_rate(a.atk, e.def)) and _near(float(_row(phys, e, a).defense), XDamage.defense_rate(e.atk, a.def)))
	_check("s6_off_no_kinds", not R.kinds_on(s) and R.kind_of(phys, "fixed", s) == "fixed")
	var it_def: Dictionary = XDB.rec("Skills", 5647)
	_check("s6_off_main_stat", _near(float(_row(it_def, a, e).defense), XDamage.defense_rate(a.def, e.mdf if XDamage.item_mode(it_def) == "magical" else e.def), 1e-5))
	R.ON = true
	# 7. D511
	R.KINDS = true
	XTianqiSkills.reload_table()
	_check("k7_on", R.kinds_on(s))
	var fixed_item := XDB.rec("Skills", 131)  # 敌招，原表记固定数、物理
	_check("k7_fixed_type", R.type_of(fixed_item, s) == "physical" and R.kind_of(fixed_item, "fixed", s) == "normal")
	var fr := float(_row(fixed_item, e, a).defense)
	_check("k7_fixed_uses_resist", _near(fr, R.pass_rate(R.resist_of(a, 3), base) / R.pass_rate(std, base), 1e-5), fr)
	_check("k7_keep", R.kind_of(XDB.rec("Skills", 5557), "percent", s) == "percent" and _near(float(_row(XDB.rec("Skills", 5557), e, a).defense), 1.0))
	_check("k7_override_magic", R.type_of(XDB.rec("Skills", 7327), s) == "magical")
	_check("k7_true_skill", R.type_of(XDB.rec("Skills", 2602), s) == "true")
	_check("k7_heal_empty", R.type_of(_raw({"damage": {"type": 3}}), s) == "")
	var sure := _raw({"hitType": 0})
	var inc_on := float(_row(sure, e, a).incoming)
	_check("k7_certain_physical", _near(inc_on, maxf(0.0, a.pdr)), [inc_on, a.pdr, a.mdr])
	R.KINDS = false
	var inc_off := float(_row(sure, e, a).incoming)
	_check("k7_off_t534", _near(inc_off, minf(1.0, maxf(0.0, maxf(a.pdr, a.mdr)))), inc_off)
	_check("k7_off_fixed_bypass", _near(float(_row(fixed_item, e, a).defense), 1.0))
	R.KINDS = true
	_check("k7_mech_stat", _near(R.mech_rate(lg, a, e, "qiyin:plague"), R.pass_rate(R.resist_of(e, 3), base)))
	_check("k7_mech_hit_once", R.mech_rate(lg, a, e, "element:burn") == 1.0 and R.mech_rate(lg, a, e, "state:106") == 1.0 and R.mech_rate(lg, a, e, "没有这个") == 1.0)
	# 敌人招：命中写一种、原表记另一种的只有一个类型，抗性、承伤都读它；敌我共用号的我方改写版照自己的卡
	var suck := XDB.foe_skill(4037)
	var sr := _row(suck, e, a)
	_check("k7_foe_one_type", int(suck.hitType) == 1 and R.type_of(suck, s) == "magical" and _near(float(sr.incoming), maxf(0.0, a.mdr)), [suck.get("hitType"), a.pdr, a.mdr, sr.get("incoming")])
	_check("k7_shared_id", R.type_of(XDB.foe_skill(309), s) == "physical" and R.type_of(XDB.rec("Skills", 309), s) == "magical", [R.type_of(XDB.foe_skill(309), s), R.type_of(XDB.rec("Skills", 309), s)])
	var by := {}
	for en in XDB.table("Enemies"):
		for ac in (en.get("actions", []) if en is Dictionary else []):
			var sk := XDB.foe_skill(int(ac.skillId))
			var nm := str(sk.get("name", "")).strip_edges()
			if R.type_of(sk, s) != "" and not R.kinds().keep.has(str(int(ac.skillId))) and str(XDamage.elements_data().skills.get(str(int(ac.skillId)), {}).get("kind", "")) == "fixed":
				by[nm] = by.get(nm, {})
				by[nm][R.type_of(sk, s)] = int(ac.skillId)
	_check("k7_same_name_same_type", by.size() > 40 and by.keys().filter(func(n): return by[n].size() > 1).is_empty(), by.keys().filter(func(n): return by[n].size() > 1))
	_direct_loss(s, lg, a, e, base)
	# 8. 说明卡：带「命中类型」表头的伤害招必须有「伤害类型」一行，跟结算读的是同一个，用全角冒号
	var bad := []
	var n := 0
	for table in [XTianqiSkills.data().get("skills", {}), XTianqiGeneralBooks.data().get("skills", {})]:
		for k in table:
			var r := XDB.rec("Skills", int(k))
			var note := str(r.get("note", ""))
			var t := R.type_name(R.type_of(r, s, XTianqiSkills.actor_only(int(k))))
			if r.is_empty() or t == "" or not note.contains("<pos=APs text=命中类型"):
				continue
			n += 1
			if not note.contains("<pos=APs text=伤害类型：%s size=" % t) or not str(r.get("meta", {})).contains("伤害类型：" + t):
				bad.append("%s %s" % [k, r.get("name")])
	_check("h8_header_matches", n > 100 and bad.is_empty(), [n, bad.size(), bad.slice(0, 40)])
	# 西游档
	var sx := _state(false)
	var ax: XActor = sx.actor(int(sx.party[0]))
	var ex := XEnemy.new().setup(1, 3, 100.0)
	_check("x6_xiyou_off", not R.on(sx) and not R.kinds_on(sx))
	var v_on := float(_calc(fixed_item, ex, ax).value)
	var v2_on := float(_calc(phys, ax, ex).value)
	R.ON = false
	_check("x6_xiyou_same", v_on == float(_calc(fixed_item, ex, ax).value) and v2_on == float(_calc(phys, ax, ex).value))
	R.ON = true
	var passed := 0
	for r in results:
		if r.passed:
			passed += 1
		else:
			print("FAIL %s %s" % [r.name, JSON.stringify(r.detail)])
	print("TEST_RESULT=%s" % JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit(0 if passed == results.size() else 1)
