extends Node
## 【cc·T952·未经审查】状态、装备上写了的数实战都有：一行几个元素增幅、状态上的减伤、六维加减、缺空格的公式、重伤、下一击、混元星河剑。
## 全库逐条量（备注里写的数＝结算读到的数），每项都关掉开关反证一次；西游档同种子开关前后逐字一样。
## 参数 --wound：只量带重伤的首领一场 20 回合里，我方有几成人次在「回不了血」；--table：只打影响表（开关前后每 1 点原始伤害打多少、受多少）。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const TIP := preload("res://modes/xiyou/core/tianqi_state_tip.gd")
## 写了六维、启封没人挂或来路已经停用的，理由在 03_转换工具/备注标签检查_已知.json
const SX_KNOWN := [402, 403, 404, 1616, 2032, 2040, 2048, 2049, 2574, 2782, 2783, 2784, 2785]
const SPBST := [115, 285, 854, 963, 1021]
var passed := 0
var total := 0


func _check(n: String, ok: bool, got = "") -> void:
	total += 1
	passed += 1 if ok else 0
	if not ok:
		print("✗ ", n, " ", str(got).left(900))


func _ready() -> void:
	_run.call_deferred()


static func _switch(on: bool) -> void:
	XTianqiSkills.YEP_ALL_TAGS = on
	XTianqiGearCard.STATE_SPBST_LIVE = on
	XTianqiGear.ELEM_KEY_FIX = on
	XTianqiBase.TUNE_T952 = on
	XTianqiSkills.reload_table()


func _run() -> void:
	var kit := Kit.new("xiyou_tianqi_state_live")
	var s := Kit.new_game("jianxian", "war", 952)
	var a: XActor = s.actor(int(s.party[0]))
	a.change_level(81)
	if "--table" in OS.get_cmdline_user_args():
		_table(s, a)
	elif Array(OS.get_cmdline_user_args()).any(func(x): return str(x).begins_with("--wound")):
		_wound_rate(s)
	elif "--halo" in OS.get_cmdline_user_args():
		_halo()
		_misc()
		_again(s, a)
	else:
		_elem()
		_spbst(a)
		_shuxing(a)
		_wound(s, a)
		_lock(s, a)
		_halo()
		_misc()
		_again(s, a)
		_dot(s, a)
		_text()
		_gear()
		_next(s, a)
		_west()
	_switch(true)
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)


func _wear(b: XBattler, ids: Array) -> void:
	for id in b.state_ids.duplicate():
		b.remove_state(id)
	for id in ids:
		b.add_state(id)
	b.param_mark_dirty()


func _ids() -> Array:
	var out := []
	for r in XDB.table("States"):
		if r is Dictionary:
			out.append(int(r.id))
	for k in XTianqiSkills.data().get("new_states", {}):
		out.append(int(k))
	return out


## 备注里每个 <Element Amplify 号: ±N%>，按元素号加起来
func _wrote(note: String) -> Dictionary:
	var out := {}
	for m in RegEx.create_from_string("(?i)<Element Amplify (\\d+): ([+-]?\\d+)%>").search_all(note):
		var k := str(int(m.get_string(1)))
		out[k] = float(out.get(k, 0.0)) + float(m.get_string(2)) / 100.0
	return out


func _elem_bad() -> Array:
	var bad := []
	for id in _ids():
		var rec := XDB.rec("States", id)
		var amp: Dictionary = rec.get("yep", {}).get("elementAmplify", {})
		var want := _wrote(str(rec.get("note", "")))
		for k in want:
			if not is_equal_approx(float(amp.get(k, 0.0)), want[k]):
				bad.append([id, k, want[k], amp.get(k, 0.0)])
	return bad


func _elem() -> void:
	_check("状态：写了几系就加几系", _elem_bad().is_empty(), _elem_bad().slice(0, 6))
	XTianqiSkills.YEP_ALL_TAGS = false
	XTianqiSkills.reload_table()
	var n := {}
	for r in _elem_bad():
		n[r[0]] = true
	_check("反证：只认第一个时 19 个状态漏", n.size() == 19, n.keys())
	_switch(true)


func _spbst_bad(a: XActor) -> Array:
	var bad := []
	var rx := RegEx.create_from_string("<passiveSPBST([67]):\\s*([+-]?[\\d.]+)%?\\s*>")
	var foe := XEnemy.new()
	foe.enemy_id = 1
	for id in _ids():
		var want := {6: 0.0, 7: 0.0}
		for m in rx.search_all(str(XDB.rec("States", id).get("note", ""))):
			want[int(m.get_string(1))] += float(m.get_string(2)) / 100.0
		if want[6] == 0.0 and want[7] == 0.0:
			continue
		for b in [a, foe]:
			for i in [6, 7]:
				var fixed := 1.0  # 状态自己的特性 23 照乘
				for t in XDB.rec("States", id).get("traits", []):
					if int(t.code) == 23 and int(t.dataId) == i:
						fixed *= float(t.value)
				b.state_ids.clear()
				b.param_mark_dirty()
				var was: float = b.sparam(i)
				b.state_ids.append(id)
				b.param_mark_dirty()
				var w: float = (b as XEnemy).warehouse_rate() if b is XEnemy else 1.0
				if absf(b.sparam(i) - (was * fixed + want[i] * w)) > 0.0001:
					bad.append([id, b is XEnemy, i, was, b.sparam(i), want[i] * w])
		a.state_ids.clear()
	return bad


func _spbst(a: XActor) -> void:
	var got := _spbst_bad(a)
	_check("状态减伤：我方敌方都照写的减", got.is_empty(), got.slice(0, 6))
	XTianqiGearCard.STATE_SPBST_LIVE = false
	var off := {}
	for r in _spbst_bad(a):
		off[r[0]] = true
	_check("反证：关掉时五个都不减", SPBST.all(func(id): return off.has(id)), off.keys())
	_switch(true)
	for id in SPBST:
		_check("%d 说明写了承伤" % id, TIP.effect_text(XDB.rec("States", id)).contains("承伤 −"), TIP.effect_text(XDB.rec("States", id)))


func _shuxing_bad() -> Array:
	var bad := []
	var line := RegEx.create_from_string("^\\s*([A-Za-z.]+)\\s*[=＝]\\s*([+-]?)\\s*(\\d+)")
	for id in _ids():
		var st := XDB.rec("States", id)
		var loose := [0, 0, 0, 0, 0, 0, 0, 0]
		var on := false
		for l in str(st.get("note", "")).split("\n"):
			if l.to_lower().contains("<g_shuxing>"):
				on = true
			elif l.to_lower().contains("</g_shuxing>"):
				on = false
			elif on and line.search(l) != null:
				var m := line.search(l)
				var k := XPower._shuxing(m.get_string(1).to_upper())
				var v := int(m.get_string(3)) * (-1 if m.get_string(2) == "-" else 1)
				for j in 8:
					if k == j or k == 8:
						loose[j] += v
		if XPower.state_params(st) != loose:
			bad.append(id)
	return bad


func _shuxing(a: XActor) -> void:
	_check("状态六维：读不到的只剩登记过的", _shuxing_bad() == SX_KNOWN, _shuxing_bad())
	var want := {25: "敏捷 −5%", 103: "敏捷 −22%", 183: "敏捷 −27%", 227: "敏捷 −5%", 241: "敏捷 −11%", 178: "六维 −5%"}
	for id in want:
		_check("%d 说明写 %s" % [id, want[id]], TIP.effect_text(XDB.rec("States", id)).contains(want[id]), TIP.effect_text(XDB.rec("States", id)))
	_wear(a, [])
	var was: float = a.agi
	_wear(a, [183])
	_check("时间停滞真扣敏捷 27%", absf(a.agi / was - 0.73) < 0.02, [was, a.agi])
	_wear(a, [])
	XTianqiBase.TUNE_T952 = false
	XTianqiSkills.reload_table()
	_check("反证：关掉多出 9 个读不到", _shuxing_bad().size() >= SX_KNOWN.size() + 8, _shuxing_bad())
	_switch(true)


func _logic(s: XState) -> XBattleLogic:
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create("0000000000000952"))
	return lg


func _wound(s: XState, a: XActor) -> void:
	var lg := _logic(s)
	_wear(a, [])
	var was: float = a.rec
	for on in [true, false]:
		_switch(on)
		XStateEffects.battle_turn = 1
		_wear(a, [])
		a.add_state(53)
		a.param_mark_dirty()
		_check("重伤 %s：受疗" % on, (absf(a.rec - was * 0.6) < 1e-6 if on else absf(a.rec - was) < 1e-6) and was > 0.5, [was, a.rec])
		_wear(a, [53, 1011])
		a.hp = a.mhp
		var logs := []
		lg._regenerate(a, logs)
		if on:
			_check("重伤挡回复、不挡持续扣血", a.hrg < 0.0 and is_equal_approx(a.mhp - a.hp, -floorf(a.mhp * a.hrg)), [a.hrg, a.hp, a.mhp])
	_switch(true)
	_check("重伤说明与能不能净化", TIP.effect_text(XDB.rec("States", 53)) == "受疗 −40%，下回合 −30%；再次受重伤刷新并加重 10%（上限 −60%）；吸血不受影响", [TIP.effect_text(XDB.rec("States", 53)), TIP.cleanse_text(XDB.rec("States", 53)), TIP.turns_text(XDB.rec("States", 53))])
	print("重伤 净化=", TIP.cleanse_text(XDB.rec("States", 53)), " 回合=", TIP.turns_text(XDB.rec("States", 53)))
	_wear(a, [])
	XStateEffects.battle_turn = 0


## T963 返修 1：取消重伤不刷新与免疫，改为会加深的减疗（40%→30%，同回合不加重，跨回合 +10% 封顶 60%，掉了清零）；敌我一样。关掉照旧
func _lock(s: XState, a: XActor) -> void:
	for on in [true, false]:
		_switch(on)
		var lg := _logic(s)
		for b in [a, lg.enemies[0]]:
			var who := "%s %s" % ["敌方" if b is XEnemy else "我方", on]
			_wear(b, [])
			XTianqiSkills.heal_cut_on_clear(b, 53)
			XStateEffects.battle_turn = 1
			b.add_state(53)
			var c1 := XTianqiSkills.heal_cut_pct(b, 53)
			# 同回合再中只刷新不加重。首领（这一场的敌人）身上重伤按减益减半，2 回合成 1 回合：当回合照样 40%，回合末就掉，没有次回合的 30%（T1020 返修 1）
			b.state_turns[53] = 1
			b.add_state(53)
			var c1_again := XTianqiSkills.heal_cut_pct(b, 53)
			_check("%s：同回合再中只刷新不加重" % who, (c1 == 40 and c1_again == 40 and int(b.state_turns[53]) == (1 if b is XEnemy else 2)) if on else (c1 == 0 and c1_again == 0), [c1, c1_again, b.state_turns.get(53)])
			# 回合末减时间：40% → 30%
			lg._tick_states(b, 2)
			var c_next := XTianqiSkills.heal_cut_pct(b, 53)
			_check("%s：下回合回落 30%%" % who, ((c_next == 0 and not b.state_ids.has(53)) if b is XEnemy else (c_next == 30 and int(b.state_turns[53]) == 1)) if on else c_next == 0, [c_next, b.state_turns.get(53)])
			# 隔回合再中：加重到 50%，下回合 40%，再隔回合封顶 60%
			XStateEffects.battle_turn = 2
			b.add_state(53)
			var c2 := XTianqiSkills.heal_cut_pct(b, 53)
			XStateEffects.battle_turn = 3
			b.add_state(53)
			var c3 := XTianqiSkills.heal_cut_pct(b, 53)
			XStateEffects.battle_turn = 4
			b.add_state(53)
			var c4 := XTianqiSkills.heal_cut_pct(b, 53)
			_check("%s：跨回合加深 50→60 封顶" % who, ([c2, c3, c4] == ([40, 50, 60] if b is XEnemy else [50, 60, 60])) if on else ([c2, c3, c4] == [0, 0, 0]), [c2, c3, c4])
			# 净化后重挂回到 40%；倒下清掉也回到 40%
			b.remove_state(53)
			XStateEffects.battle_turn = 5
			b.add_state(53)
			var after_purify := XTianqiSkills.heal_cut_pct(b, 53)
			b.add_new_state(1)
			b.remove_state(1)
			b.hp = b.mhp
			XStateEffects.battle_turn = 6
			b.add_state(53)
			var after_death := XTianqiSkills.heal_cut_pct(b, 53)
			_check("%s：净化与倒下清零重算" % who, ([after_purify, after_death] == [40, 40]) if on else ([after_purify, after_death] == [0, 0]), [after_purify, after_death])
			_wear(b, [])
			XTianqiSkills.heal_cut_on_clear(b, 53)
	_switch(true)
	XStateEffects.battle_turn = 0


## 补 1：麒麟啸风甲的光环。133、7989 给 10616，134 给 4892；几件同时在只算最高
func _halo() -> void:
	var s := Kit.new_game("jianxian", "war", 952)
	XTianqi._joining = true
	s.add_actor(142)
	XTianqi._joining = false
	var q: XActor = s.actor(142)
	var team: Array = [q] + s.party.filter(func(i): return int(i) != 142).slice(0, 4).map(func(i): return s.actor(int(i)))
	s.battle_slots.assign(team.map(func(x): return x.actor_id))
	for x in team:
		x.change_level(81)
	var lg0 := _logic(s)
	var foe: XEnemy = lg0.enemies[0]
	var wear := func(x: XActor, id: int) -> void:
		x.equips[3] = XGear.template("armor", id) if id > 0 else {}
		if id > 0:
			s.register_gear(x.equips[3])
	var sync := func() -> void:
		XSkillShare.refresh(s, XPartySkills.records(s))
		for x in team:
			x.param_mark_dirty()
			x.refresh_passive()
	var has := func(x: XActor) -> Array: return XTianqiSkills.HALO_RANK.filter(func(i): return x.skills().any(func(k): return int(k.id) == i))
	var read := func() -> Array: return team.map(func(x): return [_hit(x, foe, lg0), x.mhp])
	for id in [133, 7989, 134]:
		var want: int = 4892 if id == 134 else 10616
		wear.call(q, id)
		_switch(false)
		sync.call()
		_check("反证：关掉时 %d 不给光环" % id, team.all(func(x): return has.call(x).is_empty()), team.map(has))
		var was: Array = read.call()
		_switch(true)
		sync.call()
		_check("%d 全队拿到 %d" % [id, want], team.all(func(x): return has.call(x) == [want]), team.map(has))
		var now: Array = read.call()
		var up := []
		for i in team.size():
			up.append([team[i].actor_id, snappedf(100.0 * (now[i][0] / was[i][0] - 1.0), 0.1), snappedf(100.0 * (now[i][1] / was[i][1] - 1.0), 0.1)])
		var add := func(rows: Array, k: int) -> float: return rows.reduce(func(m, x): return m + x[k], 0.0)
		print("光环|", id, "|[角色, 伤害 +%, 最大生命 +%] ", up, "|五人合计 伤害 +", snappedf(100.0 * (add.call(now, 0) / add.call(was, 0) - 1.0), 0.1), "% 生命 +", snappedf(100.0 * (add.call(now, 1) / add.call(was, 1) - 1.0), 0.1), "%")
		_check("%d 伤害和生命都涨" % id, up.all(func(u): return u[1] > 0.0 and u[2] > 0.0), up)
		_check("%d 只有这两项：不开场挂 2291、不学空技能" % id, not _logic(s).actors.any(func(x): return x.state_ids.has(2291) or x.state_ids.has(2782) or x.skill_ids.has(7429)))
		var view: Dictionary = XTianqiGear.stat_list([XGear.template("armor", id)])[0] as Dictionary
		var card := str(XTianqiGearCard.skill_rows(view, str(view.note), q).rows.map(func(r): return r.text))
		_check("%d 装备卡写名字和两项数" % id, card.contains("「御天光环」：全队" if id == 134 else "「麒麟光环」：全队") and card.contains("+5%") and card.contains("+8%" if id == 134 else "+3%"), card)
	# 队里 133 和 134 同时在，麒麟星自己还学了三档：只留 4892
	wear.call(team[1], 133)
	for i in [10616, 10617, 10618, 10619]:
		q.learn_skill(i)
	sync.call()
	_check("几件同时在只算最高", team.all(func(x): return has.call(x) == [4892]), team.map(has))
	wear.call(q, 0)
	sync.call()
	_check("四档都不给全队空技能", team.all(func(x): return not range(7429, 7433).any(func(i): return x.skill_ids.has(i))), team.map(func(x): return x.skill_ids.filter(func(i): return i in range(7429, 7433))))
	_check("脱了 134：自己退回学过的最高档，队友只剩 133 给的", team.map(has) == [[10619], [10616], [10616], [10616], [10616]], team.map(has))
	_switch(false)
	sync.call()
	_check("自己学的四档没被刷新忘掉", [10616, 10617, 10618, 10619].all(func(i): return q.skill_ids.has(i)), q.skill_ids)
	_check("反证：关掉时全队学到空技能", team[2].skill_ids.has(7430), team[2].skill_ids)
	_check("反证：关掉时叠着算", has.call(q).size() == 4, team.map(has))
	_switch(true)


## 返修 1（小A 核）
func _again(s: XState, a: XActor) -> void:
	var lg := _logic(s)
	var foe: XEnemy = lg.enemies[0]
	var zero := _ids().filter(func(id): return XDB.rec("States", id).get("traits", []).any(func(t): return int(t.code) == 23 and int(t.dataId) == 2 and float(t.value) <= 0.0))
	var loss := func(b: XBattler, ids: Array) -> float:
		b.state_ids.assign(ids)
		b.param_mark_dirty()
		b.hp = b.mhp
		lg._regenerate(b, [])
		return b.mhp - b.hp
	_check("受疗 ≤0 的状态只剩绝对死亡等三个", zero == [1385, 1723, 1729] and not XTianqiSkills.heal_cut_cfg(53).is_empty(), zero)
	_check("首领封顶开着", XTianqiCombat.boss_neg_hrg_cap(foe) < 0.0)
	for b in [foe, a]:
		var plain: float = loss.call(b, [4])
		for id in zero:
			if b is XActor and XDB.rec("States", id).traits.any(func(t): return int(t.code) == 22 and int(t.dataId) == 7):
				continue  # 1385 绝对死亡自己就扣满血，我方没有封顶，不能比
			_check("受疗 ×0（%d）不改持续扣血 %s" % [id, "首领" if b is XEnemy else "我方"], plain > 0.0 and loss.call(b, [4, id]) == plain, [plain, loss.call(b, [4, id])])
	_check("首领每回合最多 5%", loss.call(foe, [4, 53]) <= ceilf(foe.mhp * 0.05), [loss.call(foe, [4, 53]), foe.mhp])
	XTianqiBase.TUNE_T952 = false
	XTianqiCombat.HEAL_REC_UNIFY = false
	_check("反证：关掉时受疗 ×0 连扣血也免", loss.call(foe, [4, 1723]) == 0.0, loss.call(foe, [4, 1723]))
	XTianqiCombat.HEAL_REC_UNIFY = true
	XTianqiBase.TUNE_T952 = true
	foe.state_ids.clear()
	foe.param_mark_dirty()
	foe.hp = foe.mhp
	# 下一击：反击、强制行动、派生不吃也不耗；跟着主招的追加照吃
	var atk := XDB.rec("Skills", 1)
	var dmg := func() -> float: return float(lg._calculate_damage(a, atk, foe, false).value)
	var kinds := {"反击": func(): XTianqiSkills.counter_depth += 1, "强制行动": func(): XTianqiSkills.next_begin(lg, a, {}),
		"破印派生": func(): XTianqiBreaker.deriving += 1, "别人行动里": func(): XTianqiSkills.next_begin(lg, foe, atk),
		"专属派生": func():
			XTianqiWeakAffix.root_begin(lg, a, atk)
			XTianqiSkills.next_begin(lg, a, atk)
			XTianqiWeakAffix.push_kind(lg, XTianqiWeakAffix.DERIVED),
		"追加": func():
			XTianqiWeakAffix.root_begin(lg, a, atk)
			XTianqiSkills.next_begin(lg, a, atk)
			XTianqiWeakAffix.set_kind(lg, XTianqiWeakAffix.FOLLOW)}
	var off := func() -> void:
		XTianqiSkills.counter_depth = 0
		XTianqiBreaker.deriving = 0
		XTianqiWeakAffix.finish(lg)
		lg.remove_meta(XTianqiSkills.NEXT_META)
	for on in [true, false]:
		_switch(on)
		for k in kinds:
			for id in [230, 2721, 10813]:
				_wear(a, [])
				kinds[k].call()
				var was: float = dmg.call()
				off.call()
				_wear(a, [id])
				var ids: Array = a.state_ids.duplicate()
				kinds[k].call()
				var now: float = dmg.call()
				var crit := XTianqiSkills.next_crit(lg, a)
				off.call()
				if not on:
					if id != 10813:
						_check("反证：关掉时%s照吃 %d" % [k, id], now > was * 1.05, [was, now])
				elif k == "追加":
					_check("追加跟着主招吃 %d" % id, crit == 1 if id == 10813 else now > was * 1.05, [was, now, crit])
				else:
					_check("%s不吃 %d" % [k, id], now == was and crit == 0 and a.state_ids == ids, [was, now, crit, a.state_ids])
	_switch(true)
	for id in [230, 2721, 10813]:
		_wear(a, [id])
		lg._counter_attack(foe, a)
		_check("真反击不耗 %d" % id, a.state_ids.has(id), a.state_ids)
		foe.hp = foe.mhp
		lg._forced_run(a, atk, foe, foe)
		_check("真强制行动不耗 %d" % id, a.state_ids.has(id), a.state_ids)
		foe.hp = foe.mhp
		lg.act(a, atk, foe)
		_check("真打一招用掉 %d" % id, not a.state_ids.has(id), a.state_ids)
		foe.hp = foe.mhp
	# 收帧要在收根（专属派生）之后：两处次序写死查源码
	var src := FileAccess.get_file_as_string("res://modes/xiyou/battle/battle_logic.gd")
	var cuts := [["func _act_body(", "\nfunc "], ["func _forced_run_body(", "\nfunc "]]
	for c in cuts:
		var body := src.substr(src.find(c[0]))
		body = body.left(body.find(c[1], 10))
		var last := maxi(body.rfind("XTianqiWeakAffix.root_end("), maxi(body.rfind("lianji_followup("), body.rfind("XTianqiRewards.after_action(")))
		_check("%s 整串结束才清下一击" % c[0], last > 0 and body.find("XTianqiSkills.next_end(") > last)
	# 812：身上已有时再触发，刷新的那次留到下次行动
	var g: Dictionary = XDB.rec("Skills", 10728).duplicate(true)
	g.effects = [{"code": 21, "dataId": 812, "value1": 1.0, "value2": 0.0}]
	_wear(a, [])
	lg.act(a, g, a)
	lg.act(a, g, a)
	_check("812 刷新的那次也留着", a.state_ids.has(812), a.state_ids)
	lg.act(a, XDB.rec("Skills", XBattleLogic.GUARD_SKILL), a)
	_check("812 下次行动完就没（刷新过）", not a.state_ids.has(812), a.state_ids)
	XTianqiBase.TUNE_T952 = false
	lg.act(a, g, a)
	_check("反证：关掉时 812 当场就没", not a.state_ids.has(812), a.state_ids)
	XTianqiBase.TUNE_T952 = true
	# 重伤加深记号（FIGHT_MARKS）：换下换上保留，战后、重来开战全队（含不在场的）都清
	var bench: XActor = s.members().filter(func(x): return not lg.actors.has(x))[0] if s.members().size() > lg.actors.size() else null
	_check("有一个不在场的", bench != null, [s.party, lg.actors.size()])
	var mark := func() -> void:
		XStateEffects.battle_turn = 1
		for x in [a, bench]:
			_wear(x, [])
			x.add_state(53)
		XStateEffects.battle_turn = 2
		for x in [a, bench]:
			x.add_state(53)
	mark.call()
	lg._battle_start_states([a])
	_check("换上场保留重伤层数", a.state_ids.has(53) and XTianqiSkills.heal_cut_pct(a, 53) == 50 and a.has_meta(XTianqiSkills.WOUND_STACK_META))
	XTianqiSkills.finish(lg)
	_check("战后全队清", not a.has_meta(XTianqiSkills.WOUND_STACK_META) and not a.has_meta(XTianqiSkills.WOUND_TURN_META) and not bench.has_meta(XTianqiSkills.WOUND_STACK_META) and not bench.has_meta(XTianqiSkills.WOUND_TURN_META))
	mark.call()
	_check("反证：没清之前两人都有", a.has_meta(XTianqiSkills.WOUND_STACK_META) and bench.has_meta(XTianqiSkills.WOUND_STACK_META))
	_logic(s)
	_check("重来开战全队清", not a.has_meta(XTianqiSkills.WOUND_STACK_META) and not bench.has_meta(XTianqiSkills.WOUND_STACK_META))
	# 混元星河剑：回退真退回去
	for on in [true, false]:
		XTianqiGear.ELEM_KEY_FIX = on
		var amp: Dictionary = XTianqiGear.stat_list([XGear.template("armor", 4553)])[0].yep.elementAmplify
		_check("混元星河剑 %s" % on, amp.has("1") == on, amp)
	_switch(true)


func _hit(u: XBattler, t: XBattler, lg: XBattleLogic) -> float:
	var item: Dictionary = XDB.rec("Skills", 1).duplicate(true)
	item.merge({"note": "", "meta": {}, "effects": [], "hitType": 1}, true)
	item.damage.merge({"type": 1, "elementId": 1, "critical": false, "variance": 0}, true)
	return float(XDamage.calculate(item, u, t, {"preview": true, "variance": false, "critical": false, "rawValue": 100000.0, "vars": lg.vars(), "battleRound": 1, "tianqi_logic": lg}).value)


## 补 1 第 3 条：圣光福音（230）真有人挂；织神天梭「下一招伤害 +20%」真加
func _misc() -> void:
	var s := Kit.new_game("jianxian", "war", 952)
	XTianqi._joining = true
	s.add_actor(63)
	s.add_actor(174)
	XTianqi._joining = false
	s.battle_slots.assign([63, 174, int(s.party[0]), int(s.party[1]), int(s.party[2])])
	var p: XActor = s.actor(63)
	var y: XActor = s.actor(174)
	for x in [p, y]:
		x.change_level(99)
	for i in [2317, 2318, 2319]:
		p.learn_skill(i)
	var lg := _logic(s)
	for i in [2317, 2318]:
		for x in lg.actors:
			x.remove_state(230)
		p.cooldowns.clear()
		p.mp = p.mmp
		p.tp = 100
		lg.act(p, XDB.rec("Skills", i), p)
		lg.troop_events()
		_check("%d 放完全队有圣光福音" % i, lg.actors.all(func(x): return x.state_ids.has(230)), lg.actors.map(func(x): return x.state_ids))
	y.equips[4] = XGear.template("armor", 7935)
	s.register_gear(y.equips[4])
	_check("戴着织神天梭", XYunshang.relic(y))
	var atk := XDB.rec("Skills", 1)
	var got := []
	for glow in [false, true, false]:   # 第三次不再给：上一招已经用掉
		if glow:
			XYunshang.afterglow[y] = true
		XYunshang.prepare(lg, y, atk)
		got.append(XYunshang.tq_ops(atk, y, lg.enemies[0]).reduce(func(m, o): return m * float(o.value), 1.0))
	XYunshang.frame = {}
	_check("织神天梭：下一招 ×1.2，只一招", got == [1.0, 1.2, 1.0], got)
	y.equips[3] = XGear.template("armor", XYunshang.ROBE_FIRST)
	s.register_gear(y.equips[3])
	var lg2 := _logic(s)
	XYunshang.afterglow.clear()
	_check("唤醒天衣就给下一招加成", XYunshang.wake(lg2, y) and bool(XYunshang.afterglow.get(y, false)), [XYunshang.key(y), XYunshang.data(y)])


func _dot(s: XState, a: XActor) -> void:
	for on in [true, false]:
		_switch(on)
		var lg := _logic(s)
		var foe: XEnemy = lg.enemies[0]
		_wear(foe, [])
		foe.hp = foe.mhp
		foe.add_state(834)
		foe.state_origins[834] = weakref(a)
		var was: float = foe.hp
		lg.turn_end_battler(foe, [])
		_check("怒龙之击 %s：每回合扣血" % on, (foe.hp < was) == on, [was, foe.hp, a.atk, a.mhp])
	_switch(true)


func _text() -> void:
	var t := func(id: int) -> String: return TIP.effect_text(XDB.rec("States", id))
	_check("1320 无数值效果", t.call(1320) == "无数值效果", t.call(1320))
	_check("1664 三项都写", t.call(1664).contains("六维 −30%") and t.call(1664).contains("命中 −10%") and t.call(1664).contains("伤害 −10%"), t.call(1664))
	_check("1228 写翻倍", t.call(1228) == "无法行动，所有伤害承伤 +100%" and str(XTianqiSkills.data().states["1228"].state_note).contains("×2"), t.call(1228))
	for id in [973, 10813]:
		_check("%d 写下一击必暴、打出为止" % id, t.call(id) == "下一击必定暴击" and TIP.turns_text(XDB.rec("States", id)) == "持续至下次攻击后", [t.call(id), TIP.turns_text(XDB.rec("States", id))])


func _gear_bad() -> Array:
	var bad := []
	for db in ["Weapons", "Armors"]:
		var tbl: Array = XDB.table(db)
		for i in range(1, tbl.size()):
			if not tbl[i] is Dictionary:
				continue
			var item := XDB.rec(db, i)
			for k in item.get("yep", {}).get("elementAmplify", {}):
				if str(k) != str(int(str(k))):
					bad.append([db, i, k])
	return bad


func _gear() -> void:
	var ids := {}
	for r in _gear_bad():
		ids["%s%d" % [r[0], r[1]]] = true
	_check("装备元素号带前导 0 的只有混元星河剑两件", ids.keys() == ["Armors4553", "Armors4555"], ids.keys())
	for i in [4553, 4555]:
		for on in [true, false]:
			XTianqiGear.ELEM_KEY_FIX = on
			XTianqiGear._elem_amp_views.clear()
			var got: Dictionary = XTianqiGear.elem_amp_view(XGear.template("armor", i))
			var amp: Dictionary = got.get("yep", {}).get("elementAmplify", {})
			var ok := range(1, 10).all(func(e): return is_equal_approx(float(amp.get(str(e), 0.0)), 0.13 if i == 4553 else 0.07)) and amp.keys().all(func(k): return str(k) == str(int(str(k))))
			_check("混元星河剑 %d 九系都有（开关 %s）" % [i, on], ok == on, amp)
	XTianqiGear.ELEM_KEY_FIX = true
	XTianqiGear._elem_amp_views.clear()
	for r in [["weapon", 2004], ["armor", 4125], ["armor", 5000]]:
		var txt := func() -> String: return "".join(XTianqiGearCard.build(XGear.template(r[0], r[1])).rows.map(func(q): return str(q.text)))
		var card: String = txt.call()
		XTianqiGearCard.SKILL_POOL_NOTE = false
		var off: String = txt.call()
		XTianqiGearCard.SKILL_POOL_NOTE = true
		_check("%s %d 写了合计封顶" % r, card.contains("合计上限 +12%") and not off.contains("合计上限"), [card, off])


## 换刃：给自己挂 → 这次收尾还在 → 防御不耗 → 打出一招必暴 → 没了
func _next(s: XState, a: XActor) -> void:
	var atk := XDB.rec("Skills", 1)
	var swap := XDB.rec("Skills", 10728)
	for id in [10813, 973]:
		var lg := _logic(s)
		var foe: XEnemy = lg.enemies[0]
		_wear(a, [])
		var put: Dictionary = swap.duplicate(true)
		put.effects = [{"code": 21, "dataId": id, "value1": 1.0, "value2": 0.0}]
		lg.act(a, put, a)
		_check("%d 自己挂上，这次收尾还在" % id, a.state_ids.has(id), a.state_ids)
		lg.act(a, XDB.rec("Skills", XBattleLogic.GUARD_SKILL), a)
		_check("%d 防御不耗" % id, a.state_ids.has(id), a.state_ids)
		_check("%d 选招估伤按必暴" % id, lg.item_cri(a, atk, foe) >= 1.0, lg.item_cri(a, atk, foe))
		XTianqiSkills.counter_depth += 1
		var ctr := lg.item_cri(a, atk, foe)
		XTianqiSkills.counter_depth -= 1
		_check("%d 反击不吃" % id, ctr < 1.0, ctr)
		foe.hp = foe.mhp
		var seen := []
		for v in lg.act(a, atk, foe):
			if v is Dictionary and v.has("critical"):
				seen.append(v.critical)
		_check("%d 打出就没" % id, not a.state_ids.has(id), [a.state_ids, seen])
		_check("%d 用掉之后不再必暴" % id, lg.item_cri(a, atk, foe) < 1.0)
	# 打的时候真暴击：行动里量 item_cri
	var lg2 := _logic(s)
	_wear(a, [10813])
	var prev := XTianqiSkills.next_begin(lg2, a, atk)
	_check("行动里整招必暴", lg2.item_cri(a, atk, lg2.enemies[0]) >= 1.0)
	XTianqiSkills.next_end(lg2, a, prev, true)
	_check("行动帧收干净", not lg2.has_meta(XTianqiSkills.NEXT_META) and not a.state_ids.has(10813))
	# 行动里再套一招：主招刚挂上的不给内层吃掉；主招上膛的内层跟着必暴、由外层用掉
	_wear(a, [])
	var top := XTianqiSkills.next_begin(lg2, a, atk)
	a.add_state(973)
	var sub := XTianqiSkills.next_begin(lg2, a, atk)
	_check("内层不吃刚挂上的", XTianqiSkills.next_crit(lg2, a) == 0)
	XTianqiSkills.next_end(lg2, a, sub, true)
	XTianqiSkills.next_end(lg2, a, top, true)
	_check("内层不耗刚挂上的", a.state_ids.has(973), a.state_ids)
	top = XTianqiSkills.next_begin(lg2, a, atk)
	sub = XTianqiSkills.next_begin(lg2, a, atk)
	_check("内层跟着主招必暴", XTianqiSkills.next_crit(lg2, a) == 1)
	XTianqiSkills.next_end(lg2, a, sub, true)
	_check("内层收尾还不耗", a.state_ids.has(973))
	XTianqiSkills.next_end(lg2, a, top, true)
	_check("外层收尾用掉", not a.state_ids.has(973))
	# 凝气成罡：挂上还在，打一招就没
	_wear(a, [2721])
	lg2.act(a, atk, lg2.enemies[0])
	_check("凝气成罡打一招就没", not a.state_ids.has(2721), a.state_ids)
	# 君岑 812：自己挂的 1 回合，这次收尾不算
	_wear(a, [])
	var g: Dictionary = swap.duplicate(true)
	g.effects = [{"code": 21, "dataId": 812, "value1": 1.0, "value2": 0.0}]
	lg2.act(a, g, a)
	_check("812 挂上那次收尾还在", a.state_ids.has(812), a.state_ids)
	lg2.act(a, XDB.rec("Skills", XBattleLogic.GUARD_SKILL), a)
	_check("812 下次行动完就没", not a.state_ids.has(812), a.state_ids)
	# 反证
	_switch(false)
	var lg3 := _logic(s)
	_wear(a, [])
	lg3.act(a, XDB.rec("Skills", 10728), a)
	_check("反证：关掉时换刃当场就没", not a.state_ids.has(10813), a.state_ids)
	_switch(true)
	_wear(a, [])


func _west_log() -> String:
	var s := XState.new_game(3, 1, [8])
	XState.current = s
	var lg := XBattleLogic.new()
	lg.setup(1, s, XBattleRandom.create("0000000000000952"))
	var a: XActor = s.actor(int(s.party[0]))
	var out := []
	for id in [115, 1021, 53, 119, 973, 183]:
		_wear(a, [id])
		_wear(lg.enemies[0], [id])
		lg.enemies[0].hp = lg.enemies[0].mhp
		a.hp = a.mhp
		out.append(str(lg.act(a, XDB.rec("Skills", 1), lg.enemies[0]).size()))
		out.append([id, a.state_ids.duplicate(), a.sparam(6), a.sparam(7), a.rec, a.agi, a.cri, lg.enemies[0].hp, lg.enemies[0].sparam(6)])
		out.append(str(lg.act(lg.enemies[0], XDB.rec("Skills", 1), a).size()))
		lg.turn_end_battler(a, [])
		out.append([a.hp, a.state_ids.duplicate()])
	return var_to_str(out)


func _west() -> void:
	var tq := XState.current
	var on := _west_log()
	_switch(false)
	var off := _west_log()
	_switch(true)
	_check("西游档同种子开关前后一样", on == off and on.length() > 200, [on.left(400), off.left(400)])
	XState.current = tq


func _table(s: XState, a: XActor) -> void:
	var lg := _logic(s)
	var foe: XEnemy = lg.enemies[0]
	var hit := func(u: XBattler, t: XBattler, e: int, ht: int) -> float:
		var item: Dictionary = XDB.rec("Skills", 1).duplicate(true)
		item.merge({"note": "", "meta": {}, "effects": [], "hitType": ht}, true)
		item.damage.merge({"type": 1, "elementId": e, "critical": false, "variance": 0}, true)
		return float(XDamage.calculate(item, u, t, {"preview": true, "variance": false, "critical": false, "rawValue": 100000.0, "vars": lg.vars(), "battleRound": 1, "tianqi_logic": lg}).value)
	var ids := []
	XTianqiSkills.YEP_ALL_TAGS = false
	XTianqiSkills.reload_table()
	for r in _elem_bad():
		if not ids.has(r[0]):
			ids.append(r[0])
	_switch(true)
	for id in ids + SPBST + [25, 101, 103, 171, 178, 183, 227, 241, 2516, 53]:
		var row := []
		for on in [false, true]:
			_switch(on)
			_wear(a, [])
			_wear(foe, [])
			var base := []
			for e in range(1, 10):
				base.append(hit.call(a, foe, e, 1))
			var tk := [hit.call(foe, a, 1, 1), hit.call(foe, a, 1, 2)]
			var agi: float = a.agi
			_wear(a, [id])
			var o := []
			for e in range(1, 10):
				o.append(roundi((hit.call(a, foe, e, 1) / base[e - 1] - 1.0) * 100.0))
			row.append([o, roundi((hit.call(foe, a, 1, 1) / tk[0] - 1.0) * 100.0), roundi((hit.call(foe, a, 1, 2) / tk[1] - 1.0) * 100.0), roundi((a.agi / agi - 1.0) * 100.0)])
		print("表|", id, "|", XDB.rec("States", id).name, "|前 ", row[0], "|后 ", row[1], "|", TIP.effect_text(XDB.rec("States", id)))
	_check("表", true)


## 我方不死、首领不死，打 20 回合 × 5 个种子；每回合末（回合末回复结算之前）每人看一眼，53 在身上就算这回合回不了血
func _wound_rate(s: XState) -> void:
	for tid in _tids():
		var seen := 0
		var hurt := 0
		var streak := 0
		for seed in 3:
			var lg := XBattleLogic.new()
			lg.setup(tid, s, XBattleRandom.create("%016d" % (952 + seed)))
			var who: Array = lg.actors
			var run := {}
			for r in 20:
				for b in who + lg.enemies:
					b.hp = b.mhp
				lg.start_turn()
				for n in 60:
					var u = lg.next_subject()
					if u == null:
						break
					var had := {}
					for x in who:
						if x.state_ids.has(53):
							had[x] = x.state_turns.get(53, 1)
					if u is XActor:
						lg.act(u, XDB.rec("Skills", XBattleLogic.GUARD_SKILL), u)
					else:
						var d: Array = lg.decide(u)
						lg.act(u, d[0], d[1])
					for b in who:
						if b.state_ids.has(1):  # 打死的当场救起来，原来有的重伤连剩余回合直接写回去（不走 add_state，免得被补 1 的锁挡掉）；要死的那一下挂的不算，所以量出来偏低
							b.remove_state(1)
							b.hp = b.mhp
							if had.has(b):
								b.state_ids.append(53)
								b.state_turns[53] = had[b]
								b.param_mark_dirty()
						b.hp = b.mhp
				for b in who:
					seen += 1
					var on: bool = b.state_ids.has(53)
					hurt += 1 if on else 0
					run[b] = int(run.get(b, 0)) + 1 if on else 0
					streak = maxi(streak, run[b])
				lg.end_turn()
		print("重伤|敌群 %d|%s|回不了血 %d%%|同一个人最长连着 %d 回合（共看 %d 人次）" % [tid, "、".join(PackedStringArray(_logic_names(tid, s))), roundi(100.0 * hurt / maxi(1, seen)), streak, seen])
	_check("量", true)


func _logic_names(tid: int, s: XState) -> Array:
	var lg := XBattleLogic.new()
	lg.setup(tid, s)
	return lg.enemies.map(func(e): return str(XDB.rec("Enemies", e.enemy_id).name))


## 带重伤招的敌群；--wound=462,787 只量这几个
func _tids() -> Array:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--wound="):
			return Array(arg.substr(8).split(",")).map(func(x): return int(x))
	return [91, 94, 98, 141, 145, 151, 162, 167, 204, 207, 365, 377, 462, 761, 787]
