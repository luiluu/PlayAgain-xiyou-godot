extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【小A·T678】T013 3E 成长神器（心之钢／利维坦、狂妄／无我、魔冠头顶）T438 同格对照与 D271 改前／改后量数脚手架。
## 依据：预算稿 v0.16 附表一 3E／附表五＋D290 21①～⑤；量数口径：D271 五档基准队、种子数 3、回合中位数＋胜率、剔除事件中止场（三态判）。
## 继承 T689 VP_TEST_MODE 护栏；只测不改游戏本体与数值表。
##
## 模式（--mode）：
##   d271（默认）：跑 T438 D271 基准队（--cap-on=0|1 控制 XTianqiGear.ARTIFACT_CAP，可配合 --artifact=none|cap|crown_cap|hh_cap）
##   slot：同阵容只换神器栏（栏位 17）这一格逐件对照：无神器／成长神器（0 层与满阶）／4 骑士遗物／5 七印神器；
##         分别验伤害线（物理输出位）、有效生命（坦克位）、零层无阶加成断言、狂妄／无我实打扬名权重（3 种子逐种子输出）。
##         扬名权重（R1 P2-2）：HitLogic 逐下记本人打到敌人的实扣（含同一行动触发的接续伤害），扬名那几下按同技能同目标的
##         有／无扬名比值换回当次无扬名基准；穿透只按实打物理命中占比折算（估算）；逐种子对空栏比回合与实打总伤是否相同。

var bench_mode := "d271"
var cap_on_flag := 1
var slot_floor := 31
var slot_line := "war"
var slot_tpl := "C"
var key_filter: Array = []
var side_filter := ""


## R1 P2-2：逐下记账。被观察角色每打到敌人一下（execute_hp_damage，含同一行动触发的追击、反击、事件接续伤害）都记一笔：
## 实扣、这一下的技能、当时扬名快照、是否物理命中（狂妄穿透只认这类）。扬名下的那一下事后（行动外）用同一技能打同一目标
## 各算一次有扬名／无扬名（不浮动、不暴击），按比值把实扣换回「当次无扬名基准」。
class HitLogic extends "res://tests/virtual_player/vp_battle_logic.gd":
	var watch_id := -1
	var hits: Array = []

	func execute_hp_damage(u: XBattler, t: XBattler, value: float, drain: bool, item := {}) -> float:
		var was := XHubris.active_bonus(u) > 0.0 if (u is XActor and int(u.actor_id) == watch_id) else false
		var snap = (XHubris._buff.get(u.actor_id) as Dictionary).duplicate() if was else null
		var out := super.execute_hp_damage(u, t, value, drain, item)
		if u is XActor and int(u.actor_id) == watch_id and t is XEnemy and out > 0.0:
			hits.append({"u": u, "t": t, "item": item, "out": out, "buffed": was, "snap": snap,
				"phys": not item.is_empty() and XHubris._physical(item), "ratio": -1.0})
		return out


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			bench_mode = a.substr(7)
		elif a.begins_with("--cap-on="):
			cap_on_flag = int(a.substr(9))
		elif a.begins_with("--slot-floor="):
			slot_floor = int(a.substr(13))
		elif a.begins_with("--slot-line="):
			slot_line = a.substr(12)
		elif a.begins_with("--slot-tpl="):
			slot_tpl = a.substr(11)
		elif a.begins_with("--keys="):
			key_filter = Array(a.substr(7).split(",", false))
		elif a.begins_with("--side="):
			side_filter = a.substr(7)
	XTianqiGear.ARTIFACT_CAP = (cap_on_flag != 0)
	print("T678_BENCH|mode=%s|cap_on=%d" % [bench_mode, cap_on_flag])
	if bench_mode == "slot":
		if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "t678_growth_artifact_bench"):
			return
		_parse_cli_subset()
		_run_slot_suite.call_deferred()
		return
	super._ready()


func _parse_cli_subset() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			seeds = []
			for s in a.substr(8).split(",", false):
				seeds.append(int(s))
		elif a.begins_with("--max-turns="):
			max_turns = int(a.substr(12))
		elif a.begins_with("--out="):
			out_path = a.substr(6)
		elif a.begins_with("--base-seed="):
			base_seed = int(a.substr(12))


static func _make_slot_item(key: String) -> Dictionary:
	match key:
		"none":
			return {}
		"heartsteel_0":
			var it := XGear.template("armor", XHeartsteel.ARMOR).duplicate(true)
			it["instanceId"] = "t678_hs0"
			it[XHeartsteel.STACKS] = 0
			return it
		"heartsteel_10":
			var it := XGear.template("armor", XHeartsteel.ARMOR).duplicate(true)
			it["instanceId"] = "t678_hs10"
			it[XHeartsteel.STACKS] = XHeartsteel.stage_need(10)
			return it
		"leviathan_0":
			var it := XGear.template("armor", XHeartsteel.LEVIATHAN).duplicate(true)
			it["instanceId"] = "t678_lv0"
			it[XHeartsteel.STACKS] = 0
			return it
		"leviathan_10":
			var it := XGear.template("armor", XHeartsteel.LEVIATHAN).duplicate(true)
			it["instanceId"] = "t678_lv10"
			it[XHeartsteel.STACKS] = XHeartsteel.stage_need(10)
			return it
		"hubris_0":
			var it := XGear.template("armor", XHubris.ARMOR).duplicate(true)
			it["instanceId"] = "t678_hb0"
			it[XHubris.FAME] = 0
			return it
		"hubris_10":
			var it := XGear.template("armor", XHubris.ARMOR).duplicate(true)
			it["instanceId"] = "t678_hb10"
			it[XHubris.FAME] = XHeartsteel.stage_need(10)
			return it
		"ataraxia_0":
			var it := XGear.template("armor", XHubris.ATARAXIA).duplicate(true)
			it["instanceId"] = "t678_ax0"
			it[XHubris.FAME] = 0
			return it
		"ataraxia_10":
			var it := XGear.template("armor", XHubris.ATARAXIA).duplicate(true)
			it["instanceId"] = "t678_ax10"
			it[XHubris.FAME] = XHeartsteel.stage_need(10)
			return it
		"crown_0":
			var it := XGear.template("armor", XDemonCrown.ARMOR).duplicate(true)
			it["instanceId"] = "t678_cr0"
			it[XDemonCrown.BONUS] = 0.0
			XDemonCrown.describe(it)
			return it
		"crown_30":
			var it := XGear.template("armor", XDemonCrown.ARMOR).duplicate(true)
			it["instanceId"] = "t678_cr30"
			it[XDemonCrown.BONUS] = 30.0
			XDemonCrown.describe(it)
			return it
	if key.begins_with("relic_"):
		var ln := key.substr(6)
		var it := XTianqiRewards.make_item("relic", ln, 0, false)
		if not it.is_empty():
			it["instanceId"] = "t678_" + key
		return it
	if key.begins_with("qiyin_"):
		var qk := key.substr(6)
		var it := XTianqiQiyinEquip.make_artifact(qk)
		if not it.is_empty():
			it["instanceId"] = "t678_" + key
		return it
	return {}


static func _set_actor_slot17(a: XActor, item: Dictionary) -> void:
	var slot := a.equip_slots().find(XTianqiGear.ARTIFACT)
	if slot < 0:
		return
	a.equips[slot] = null if item.is_empty() else item
	a.refresh_passive()
	a.param_mark_dirty()
	a.param_refresh()


func _pick_phys_team(tpl: String) -> Dictionary:
	# 从 D271 合法阵容池里挑一支有物理输出位和坦克位的队伍，固定做同格对照
	teams_n = 8
	var list := _pick_template_teams(tpl)
	var diff := template_diff(tpl)
	var lv := floor_level_cap(slot_floor)
	for ti in list.size():
		var tinfo: Dictionary = list[ti]
		var b := _build_state(tpl, diff, tinfo, slot_floor, lv, slot_line, base_seed + 100 + ti)
		var s: XState = b.state
		var dps_idx := -1
		var tank_idx := -1
		for i in range(4):
			var a := s.actor(int(tinfo.field[i]))
			if str(tinfo.roles[i]) == "输出" and dps_idx < 0 and a.param(2) >= a.param(4):
				dps_idx = i
			if str(tinfo.roles[i]) == "坦克" and tank_idx < 0:
				tank_idx = i
		if dps_idx >= 0 and tank_idx >= 0:
			return {"team": tinfo, "dps_idx": dps_idx, "tank_idx": tank_idx}
	var fallback: Dictionary = list[0]
	return {"team": fallback, "dps_idx": 0, "tank_idx": 2}


func _prepare_troop(s: XState, f: int, ln: String) -> int:
	if f <= 33:
		return int(GUARDIAN[f]) if GUARDIAN.has(f) else int(XGuardianRework.TROOPS[f])
	elif f == 34:
		XTianqiSummit.prepare_hongjun(s)
		return int(XTianqiSummit.data().hongjun.troop)
	elif f == 35:
		if not XTianqiHorsemen.prepare(ln, s, "shadow"):
			return 0
		return int(XTianqiLine.data(ln).shell_troop)
	if not XTianqiHorsemen.prepare(ln, s, "body"):
		return 0
	return int(XTianqiLine.data(ln).shell_troop)


func _fight_with_hubris_stats(s: XState, f: int, ln: String, sd: int, watch_actor_id: int) -> Dictionary:
	XState._become_current(s)
	seed(sd + 55555)
	var troop_id := _prepare_troop(s, f, ln)
	if troop_id <= 0:
		return {"seed": sd, "won": false, "lost": true, "timeout": false, "aborted": true, "turns": 0}
	var logic := HitLogic.new()
	logic.watch_id = watch_actor_id
	logic.setup(troop_id, s, XBattleRandom.create(str(s.random_master)))
	logic.auto = true
	var run_events := f <= 34
	if run_events:
		_drain(logic, logic.troop_events())
	var enemy_hp0 := 0.0
	for e in logic.enemies:
		if e.is_alive():
			enemy_hp0 += float(e.mhp)
	var party_hp0 := 0.0
	for a in logic.actors:
		party_hp0 += float(a.mhp)

	# 零层校验：开战前（未触发扬名、未攒出第一阶）记录目标角色有效阶与面板
	var watch_a: XActor = s.actor(watch_actor_id)
	var pre_mhp := float(watch_a.mhp) if watch_a != null else 0.0
	var pre_atk := float(watch_a.atk) if watch_a != null else 0.0
	var pre_art := XHeartsteel.gear(watch_a)
	var pre_hub := XHubris.gear(watch_a)
	var pre_eff_stage := XHeartsteel.eff_stage(pre_art) if not pre_art.is_empty() else (XTianqiGear.hubris_stage(XHeartsteel.stage_of(XHubris.growth(pre_hub))) if not pre_hub.is_empty() else 0)

	var buffed_acts := 0
	var unbuffed_acts := 0
	var buffed_turns := 0
	var total_turns := 0

	var done := 0
	for _r in max_turns:
		if logic.is_over():
			break
		logic.start_turn()
		logic.take_turn_start_logs()
		total_turns += 1
		var turn_had_buff := false
		var count := 0
		var turn_first := true
		while count < 120:
			var u := logic.next_subject()
			if run_events:
				_drain(logic, logic.troop_events(u if turn_first else null))
				turn_first = false
				_flush_hits(logic)
				if logic.is_over():
					break
			if u == null:
				break
			count += 1
			var is_watch := u is XActor and int(u.actor_id) == watch_actor_id
			var was_buffed := is_watch and XHubris.active_bonus(u) > 0.0
			if was_buffed:
				turn_had_buff = true
			var cmd := [null, null] if run_events and logic.take_cleared(u) else logic.decide(u)
			logic.act(u, cmd[0], cmd[1])
			_flush_hits(logic)
			if is_watch:
				if was_buffed:
					buffed_acts += 1
				else:
					unbuffed_acts += 1
			if logic.is_over():
				break
		if turn_had_buff:
			buffed_turns += 1
		if not logic.is_over():
			logic.end_turn()
			if run_events:
				_drain(logic, logic.troop_events(null, true))
			_flush_hits(logic)
		done += 1
		if logic.is_over():
			break

	var won := logic.is_won()
	var lost := logic.is_lost()
	var timeout := (not won) and (not lost)
	var deaths := logic.actors.filter(func(a): return a.is_dead()).size()
	var falls_total := 0
	for v in logic.falls.values():
		falls_total += int(v)
	var enemy_hp_left := 0.0
	for e in logic.enemies:
		if e.is_alive():
			enemy_hp_left += maxf(0.0, float(e.hp))
	var fame_pending := XHubris.pending(XHubris.gear(watch_a)) if watch_a != null and not XHubris.gear(watch_a).is_empty() else 0
	_flush_hits(logic)
	var hs := _sum_hits(logic.hits)
	logic.end_battle(0 if won else 2)
	return {
		"fame_pending": fame_pending,
		"seed": sd,
		"won": won,
		"lost": lost,
		"timeout": timeout,
		"aborted": logic.aborted,
		"turns": done,
		"deaths": deaths,
		"falls_total": falls_total,
		"enemy_hp0": roundi(enemy_hp0),
		"enemy_hp_left_pct": snappedf(enemy_hp_left / maxf(1.0, enemy_hp0), 0.001),
		"party_hp0": roundi(party_hp0),
		"pre_mhp": roundi(pre_mhp),
		"pre_atk": roundi(pre_atk),
		"pre_eff_stage": pre_eff_stage,
		"watch_dmg": roundi(hs.actual),
		"buffed_dmg": roundi(hs.buffed_actual),
		"buffed_base": roundi(hs.buffed_base),
		"unbuffed_dmg": roundi(hs.unbuffed),
		"phys_dmg": roundi(hs.phys),
		"hits": int(hs.n),
		"buffed_hits": int(hs.buffed_n),
		"phys_hits": int(hs.phys_n),
		"enemy_dealt": roundi(enemy_hp0 - enemy_hp_left),
		"buffed_acts": buffed_acts,
		"unbuffed_acts": unbuffed_acts,
		"buffed_turns": buffed_turns,
		"total_turns": total_turns,
	}


## 行动外补算扬名那几下的「当次无扬名基准」比值：同一技能打同一目标，按记下的扬名快照各算一次（不浮动、不暴击）
static func _flush_hits(logic) -> void:
	for h in logic.hits:
		if float(h.ratio) >= 0.0:
			continue
		h.ratio = 1.0
		if not bool(h.buffed) or (h.item as Dictionary).is_empty() or h.u.is_dead():
			continue
		var u: XActor = h.u
		var aid := int(u.actor_id)
		var had := XHubris._buff.has(aid)
		var cur = XHubris._buff.get(aid)
		XHubris._buff[aid] = (h.snap as Dictionary).duplicate()
		u.param_mark_dirty()
		var opt := {"tianqi_logic": logic, "critical": false, "variance": false}
		var v_buf := float(XDamage.calculate(h.item, u, h.t, opt).value)
		XHubris._buff.erase(aid)
		u.param_mark_dirty()
		var v_no := float(XDamage.calculate(h.item, u, h.t, opt).value)
		if had:
			XHubris._buff[aid] = cur
		u.param_mark_dirty()
		if v_buf > 0.0 and v_no > 0.0:
			h.ratio = v_buf / v_no


static func _sum_hits(hits: Array) -> Dictionary:
	var o := {"actual": 0.0, "buffed_actual": 0.0, "buffed_base": 0.0, "unbuffed": 0.0, "phys": 0.0, "n": 0, "buffed_n": 0, "phys_n": 0}
	for h in hits:
		var v := float(h.out)
		o.actual += v
		o.n += 1
		if bool(h.phys):
			o.phys += v
			o.phys_n += 1
		if bool(h.buffed):
			o.buffed_actual += v
			o.buffed_base += v / maxf(1.0, float(h.ratio)) if float(h.ratio) > 1.0 else v
			o.buffed_n += 1
		else:
			o.unbuffed += v
	return o


static func _median_turns(cases: Array) -> float:
	var valid := cases.filter(func(c): return not bool(c.get("aborted", false)))
	if valid.is_empty():
		return -1.0
	var arr := valid.map(func(c): return float(c.turns))
	arr.sort()
	var n := arr.size()
	return arr[n / 2] if n % 2 == 1 else (arr[n / 2 - 1] + arr[n / 2]) / 2.0


## 本人学会的第一招「物理命中＋HP 伤害」技（狂妄穿透只认 hitType 1、damage.type 1/5）；没有就用 3 号连续攻击
static func _phys_skill(a: XActor) -> Dictionary:
	for sid in a.skill_ids:
		var r := XDB.rec("Skills", int(sid))
		if not r.is_empty() and int(r.get("hitType", 0)) == 1 and int(r.get("damage", {}).get("type", 0)) in [1, 5]:
			return r
	return XDB.rec("Skills", 3)  # 连续攻击：hitType 1、a.atk*4（库里普攻 1 号是 hitType 2，不算物理）


func _static_dps_probe(s: XState, dps: XActor, f: int, ln: String, item: Dictionary) -> Dictionary:
	var troop_id := _prepare_troop(s, f, ln)
	var lg := XBattleLogic.new()
	lg.setup(troop_id, s)
	var enemy: XEnemy = lg.enemies[0]
	var sk := {"id": 99911, "name": "物理基准招", "hitType": 1,
		"damage": {"type": 1, "elementId": 1, "formula": "a.atk * 4", "variance": 0, "critical": false}, "meta": {}}
	sk = _phys_skill(dps)  # 自造招在伤害表里没有登记、算出来是 0；普攻 1 号是 hitType 2 不吃狂妄穿透 → 取本人第一招物理伤害技
	var r_unbuf := XDamage.calculate(sk, dps, enemy, {"tianqi_logic": lg, "critical": false, "variance": false})
	var probe_skill := "%d %s" % [int(sk.get("id", 0)), str(sk.get("name", ""))]
	var dmg_unbuf := float(r_unbuf.value)
	var di_unbuf: Dictionary = r_unbuf.breakdown.row.get("defIgnore", {})
	var dmg_buf := dmg_unbuf
	var atk_unbuf := float(dps.atk)
	var atk_buf := atk_unbuf
	if XHubris.is_gear(item):
		lg.turn = 1
		XHeartsteel.start_battle(lg)
		XHubris.start_battle(lg)
		XHubris._award(lg, dps, item, 0)  # 按当前已有层数触发扬名（0 层测 0 阶，10 阶测 10 阶）
		atk_buf = float(dps.atk)
		var r_buf := XDamage.calculate(sk, dps, enemy, {"tianqi_logic": lg, "critical": false, "variance": false})
		dmg_buf = float(r_buf.value)
		XHubris.end_battle(lg, 1)
		XHeartsteel.end_battle(1)
	lg.end_battle(1)
	return {
		"atk_unbuf": roundi(atk_unbuf),
		"atk_buf": roundi(atk_buf),
		"dmg_unbuf": roundi(dmg_unbuf),
		"dmg_buf": roundi(dmg_buf),
		"probe_skill": probe_skill,
		"hubris_ign": snappedf(float(di_unbuf.get("hubris", 0.0)), 0.001),
		"quota_p": snappedf(float(di_unbuf.get("quota_p", 0.0)), 0.001),
		"cap": snappedf(float(di_unbuf.get("cap", 0.0)), 0.001),
	}


func _static_ehp_probe(s: XState, tank: XActor, f: int, ln: String) -> Dictionary:
	var troop_id := _prepare_troop(s, f, ln)
	var lg := XBattleLogic.new()
	lg.setup(troop_id, s)
	var enemy: XEnemy = lg.enemies[0]
	var sk_p := {"id": 99912, "name": "敌方物攻招", "hitType": 1,
		"damage": {"type": 1, "elementId": 1, "formula": "a.atk * 4", "variance": 0, "critical": false}, "meta": {}}
	var sk_m := {"id": 99913, "name": "敌方魔攻招", "hitType": 2,
		"damage": {"type": 1, "elementId": 2, "formula": "a.mat * 4", "variance": 0, "critical": false}, "meta": {}}
	sk_p = XDB.rec("Skills", 3)  # 物理命中（hitType 1）
	sk_m = XDB.rec("Skills", 1)  # 库里普攻 1 号是 hitType 2（魔法命中）
	var rp := XDamage.calculate(sk_p, enemy, tank, {"tianqi_logic": lg, "critical": false, "variance": false})
	var rm := XDamage.calculate(sk_m, enemy, tank, {"tianqi_logic": lg, "critical": false, "variance": false})
	lg.end_battle(1)
	var mhp := float(tank.mhp)
	var dp := maxf(1.0, float(rp.value))
	var dm := maxf(1.0, float(rm.value))
	return {
		"mhp": roundi(mhp),
		"def": roundi(tank.def),
		"mdf": roundi(tank.mdf),
		"taken_p": roundi(dp),
		"taken_m": roundi(dm),
		"ehp_hits_p": snappedf(mhp / dp, 0.01),
		"ehp_hits_m": snappedf(mhp / dm, 0.01),
	}


func _run_slot_suite() -> void:
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	artifact_mode = "none"
	var tmp_crown := OS.get_cache_dir().path_join("t678_crown_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_msec()])
	var prev_crown_path := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	var t0 := Time.get_ticks_msec()
	clear_pick_cache()

	var picked := _pick_phys_team(slot_tpl)
	var tinfo: Dictionary = picked.team
	var dps_idx := int(picked.dps_idx)
	var tank_idx := int(picked.tank_idx)
	var dps_id := int(tinfo.field[dps_idx])
	var tank_id := int(tinfo.field[tank_idx])
	var diff := template_diff(slot_tpl)
	var lv := floor_level_cap(slot_floor)
	print("T678_SLOT_TEAM tpl=%s floor=%d line=%s field=%s dps=%d(%s) tank=%d(%s)" % [
		slot_tpl, slot_floor, slot_line, str(tinfo.names), dps_id, str(tinfo.names[dps_idx]), tank_id, str(tinfo.names[tank_idx])])

	var dps_keys := [
		"none",
		"hubris_0", "hubris_10",
		"ataraxia_0", "ataraxia_10",
		"crown_0", "crown_30",
		"relic_war", "relic_plague", "relic_famine", "relic_death",
		"qiyin_bow_crown", "qiyin_great_sword", "qiyin_scales", "qiyin_grey_scythe", "qiyin_seven_seal_scroll",
	]
	var tank_keys := [
		"none",
		"heartsteel_0", "heartsteel_10",
		"leviathan_0", "leviathan_10",
		"crown_0", "crown_30",
		"relic_war", "relic_plague", "relic_famine", "relic_death",
		"qiyin_bow_crown", "qiyin_great_sword", "qiyin_scales", "qiyin_grey_scythe", "qiyin_seven_seal_scroll",
	]

	if not key_filter.is_empty():
		dps_keys = dps_keys.filter(func(k): return k == "none" or key_filter.has(k))
		tank_keys = tank_keys.filter(func(k): return k == "none" or key_filter.has(k))
	if side_filter == "dps":
		tank_keys = []
	elif side_filter == "tank":
		dps_keys = []
	var dps_rows := {}
	var base_dps_dmg := 1.0
	var base_dps_atk := 1.0
	for key in dps_keys:
		var cases := []
		var static_info := {}
		for si in seeds.size():
			var sd := int(seeds[si])
			var bseed := base_seed + _tpl_offset(slot_tpl) + slot_floor * 1000 + sd
			_reset_crown_file(tmp_crown)
			var built := _build_state(slot_tpl, diff, tinfo, slot_floor, lv, slot_line, bseed)
			var s: XState = built.state
			var dps_a: XActor = s.actor(dps_id)
			var item := _make_slot_item(str(key))
			_set_actor_slot17(dps_a, item)
			if si == 0:
				static_info = _static_dps_probe(s, dps_a, slot_floor, slot_line, item)
				if key == "none":
					base_dps_dmg = maxf(1.0, float(static_info.dmg_unbuf))
					base_dps_atk = maxf(1.0, float(static_info.atk_unbuf))
				# 静态探测完重置同种子干净现场打整场
				_reset_crown_file(tmp_crown)
				built = _build_state(slot_tpl, diff, tinfo, slot_floor, lv, slot_line, bseed)
				s = built.state
				dps_a = s.actor(dps_id)
				item = _make_slot_item(str(key))
				_set_actor_slot17(dps_a, item)
			var rec := _fight_with_hubris_stats(s, slot_floor, slot_line, bseed, dps_id)
			rec["seed"] = sd
			cases.append(rec)
		var valid := cases.filter(func(c): return not bool(c.aborted))
		var wins := valid.filter(func(c): return bool(c.won)).size()
		var med_t := _median_turns(cases)
		var b_dmg := 0.0
		var b_base := 0.0
		var u_dmg := 0.0
		var p_dmg := 0.0
		var all_dmg := 0.0
		var b_turns := 0
		var t_turns := 0
		for c in valid:
			b_dmg += float(c.buffed_dmg)
			b_base += float(c.buffed_base)
			u_dmg += float(c.unbuffed_dmg)
			p_dmg += float(c.phys_dmg)
			all_dmg += float(c.watch_dmg)
			b_turns += int(c.buffed_turns)
			t_turns += int(c.total_turns)
		var unbuf_gain := float(static_info.dmg_unbuf) / base_dps_dmg - 1.0
		var buf_gain := float(static_info.dmg_buf) / base_dps_dmg - 1.0
		# R1 P2-2：权重按实打逐下算（扬名那几下换回当次无扬名基准），不再拿探测招的倍率估
		var base_total := b_base + u_dmg
		var weight_base := b_base / base_total if base_total > 0.0 else 0.0
		var weight_raw := b_dmg / maxf(1.0, b_dmg + u_dmg) if (b_dmg + u_dmg) > 0.0 else 0.0
		var fame_gain := (b_dmg + u_dmg) / base_total - 1.0 if base_total > 0.0 else 0.0
		var phys_share := p_dmg / all_dmg if all_dmg > 0.0 else 0.0
		var turn_ratio := float(b_turns) / maxf(1.0, float(t_turns))
		# 穿透那份只在物理命中那几下吃到：探测得的穿透增幅 × 实打物理命中占比（估算，标明）
		var pierce_est := unbuf_gain * phys_share if XHubris.is_gear(_make_slot_item(str(key))) else 0.0
		var full_battle_gain := (1.0 + fame_gain) * (1.0 + pierce_est) - 1.0
		# 同种子对空栏：回合数、本人实打总伤是否一模一样
		var same_as_none := []
		if dps_rows.has("none") and key != "none":
			var nc: Array = dps_rows["none"].cases
			for i in mini(nc.size(), cases.size()):
				same_as_none.append(int(cases[i].turns) == int(nc[i].turns) and int(cases[i].watch_dmg) == int(nc[i].watch_dmg) and int(cases[i].enemy_dealt) == int(nc[i].enemy_dealt))
		dps_rows[key] = {
			"fame_gain_pct": snappedf(fame_gain * 100.0, 0.1),
			"phys_share_pct": snappedf(phys_share * 100.0, 0.1),
			"pierce_est_pct": snappedf(pierce_est * 100.0, 0.1),
			"same_as_none": same_as_none,
			"static": static_info,
			"unbuf_gain_pct": snappedf(unbuf_gain * 100.0, 0.1),
			"buf_gain_pct": snappedf(buf_gain * 100.0, 0.1),
			"weight_base_pct": snappedf(weight_base * 100.0, 0.1),
			"weight_raw_pct": snappedf(weight_raw * 100.0, 0.1),
			"turn_ratio_pct": snappedf(turn_ratio * 100.0, 0.1),
			"weighted_gain_pct": snappedf(full_battle_gain * 100.0, 0.1),
			"wins": wins,
			"n": valid.size(),
			"win_rate": snappedf(float(wins) / maxf(1.0, float(valid.size())), 0.001),
			"median_turns": med_t,
			"cases": cases,
		}
		print("T678_DPS key=%s atk=%d/%d probe=%d/%d(unbuf=%+.1f%%,buf=%+.1f%%) w_base=%.1f%%(turn=%.1f%%) fame=%+.1f%% phys=%.1f%% pierce_est=%+.1f%% w_gain=%+.1f%% same_as_none=%s win=%d/%d med_t=%.1f" % [
			key, int(static_info.atk_unbuf), int(static_info.atk_buf), int(static_info.dmg_unbuf), int(static_info.dmg_buf),
			unbuf_gain * 100.0, buf_gain * 100.0, weight_base * 100.0, turn_ratio * 100.0, fame_gain * 100.0, phys_share * 100.0,
			pierce_est * 100.0, full_battle_gain * 100.0, str(same_as_none), wins, valid.size(), med_t])
		for c in cases:
			print("T678_CASE side=%s key=%s seed=%d won=%s lost=%s aborted=%s turns=%d dmg=%d enemy_dealt=%d hits=%d b_hits=%d phys_hits=%d b_dmg=%d b_base=%d u_dmg=%d b_turns=%d fame_gain=%d" % [
				"dps", key, int(c.seed), str(c.won), str(c.lost), str(c.aborted), int(c.turns), int(c.watch_dmg), int(c.enemy_dealt), int(c.hits), int(c.buffed_hits), int(c.phys_hits),
				int(c.buffed_dmg), int(c.buffed_base), int(c.unbuffed_dmg), int(c.buffed_turns), int(c.get("fame_pending", 0))])

	var tank_rows := {}
	var base_mhp := 1.0
	var base_ehp_p := 1.0
	var base_ehp_m := 1.0
	for key in tank_keys:
		var cases := []
		var static_info := {}
		for si in seeds.size():
			var sd := int(seeds[si])
			var bseed := base_seed + _tpl_offset(slot_tpl) + slot_floor * 1000 + sd
			_reset_crown_file(tmp_crown)
			var built := _build_state(slot_tpl, diff, tinfo, slot_floor, lv, slot_line, bseed)
			var s: XState = built.state
			var tank_a: XActor = s.actor(tank_id)
			var item := _make_slot_item(str(key))
			_set_actor_slot17(tank_a, item)
			if si == 0:
				static_info = _static_ehp_probe(s, tank_a, slot_floor, slot_line)
				if key == "none":
					base_mhp = maxf(1.0, float(static_info.mhp))
					base_ehp_p = maxf(0.01, float(static_info.ehp_hits_p))
					base_ehp_m = maxf(0.01, float(static_info.ehp_hits_m))
				_reset_crown_file(tmp_crown)
				built = _build_state(slot_tpl, diff, tinfo, slot_floor, lv, slot_line, bseed)
				s = built.state
				tank_a = s.actor(tank_id)
				item = _make_slot_item(str(key))
				_set_actor_slot17(tank_a, item)
			var rec := _fight_with_hubris_stats(s, slot_floor, slot_line, bseed, tank_id)
			rec["seed"] = sd
			cases.append(rec)
		var valid := cases.filter(func(c): return not bool(c.aborted))
		var wins := valid.filter(func(c): return bool(c.won)).size()
		var med_t := _median_turns(cases)
		var mhp_gain := (float(static_info.mhp) / base_mhp - 1.0) * 100.0
		var ehp_p_gain := (float(static_info.ehp_hits_p) / base_ehp_p - 1.0) * 100.0
		var ehp_m_gain := (float(static_info.ehp_hits_m) / base_ehp_m - 1.0) * 100.0
		tank_rows[key] = {
			"static": static_info,
			"mhp_gain_pct": snappedf(mhp_gain, 0.1),
			"ehp_p_gain_pct": snappedf(ehp_p_gain, 0.1),
			"ehp_m_gain_pct": snappedf(ehp_m_gain, 0.1),
			"wins": wins,
			"n": valid.size(),
			"win_rate": snappedf(float(wins) / maxf(1.0, float(valid.size())), 0.001),
			"median_turns": med_t,
			"cases": cases,
		}
		print("T678_EHP key=%s mhp=%d(%+.1f%%) ehp_p=%.2f(%+.1f%%) ehp_m=%.2f(%+.1f%%) win=%d/%d med_t=%.1f" % [
			key, int(static_info.mhp), mhp_gain, float(static_info.ehp_hits_p), ehp_p_gain,
			float(static_info.ehp_hits_m), ehp_m_gain, wins, valid.size(), med_t])
		for c in cases:
			print("T678_CASE side=%s key=%s seed=%d won=%s lost=%s aborted=%s turns=%d dmg=%d enemy_dealt=%d" % [
				"tank", key, int(c.seed), str(c.won), str(c.lost), str(c.aborted), int(c.turns), int(c.watch_dmg), int(c.enemy_dealt)])

	# 零层无阶加成断言汇总（--keys／--side 只跑一部分时不出）
	var zero_checks := {}
	var zero_need := ["hubris_0", "ataraxia_0", "crown_0"]
	var zero_need_t := ["heartsteel_0", "leviathan_0", "heartsteel_10", "leviathan_10", "crown_0"]
	if zero_need.all(func(k): return dps_rows.has(k)) and zero_need_t.all(func(k): return tank_rows.has(k)):
		zero_checks = {
			"hubris_0_unbuf_atk_eq_none": int(dps_rows["hubris_0"].static.atk_unbuf) == int(base_dps_atk),
			"hubris_0_pre_stage_zero": int(dps_rows["hubris_0"].cases[0].pre_eff_stage) == 0,
			"ataraxia_0_unbuf_atk_eq_none": int(dps_rows["ataraxia_0"].static.atk_unbuf) == int(base_dps_atk),
			"ataraxia_0_pre_stage_zero": int(dps_rows["ataraxia_0"].cases[0].pre_eff_stage) == 0,
			"crown_0_atk_eq_none": int(dps_rows["crown_0"].static.atk_unbuf) == int(base_dps_atk),
			"heartsteel_0_mhp_eq_none": int(tank_rows["heartsteel_0"].static.mhp) == int(base_mhp),
			"heartsteel_0_pre_stage_zero": int(tank_rows["heartsteel_0"].cases[0].pre_eff_stage) == 0,
			"leviathan_0_mhp_110pct_only": absf(float(tank_rows["leviathan_0"].mhp_gain_pct) - 10.0) <= 0.2,
			"leviathan_0_pre_stage_zero": int(tank_rows["leviathan_0"].cases[0].pre_eff_stage) == 0,
			"heartsteel_10_mhp_150pct": absf(float(tank_rows["heartsteel_10"].mhp_gain_pct) - 50.0) <= 0.2,
			"leviathan_10_mhp_160pct": absf(float(tank_rows["leviathan_10"].mhp_gain_pct) - 60.0) <= 0.2,
			"crown_0_mhp_eq_none": int(tank_rows["crown_0"].static.mhp) == int(base_mhp),
		}
	print("T678_ZERO_CHECKS=" + JSON.stringify(zero_checks))

	XEnemy.force_roll = -1.0
	_cleanup_crown(tmp_crown, prev_crown_path)
	var out := {
		"task": "T678",
		"mode": "slot",
		"cap_on": cap_on_flag,
		"tpl": slot_tpl,
		"floor": slot_floor,
		"line": slot_line,
		"seeds": seeds,
		"team": tinfo,
		"dps_id": dps_id,
		"tank_id": tank_id,
		"zero_checks": zero_checks,
		"dps_rows": dps_rows,
		"tank_rows": tank_rows,
		"seconds": (Time.get_ticks_msec() - t0) / 1000.0,
	}
	if out_path != "":
		var dir := out_path.get_base_dir()
		if dir != "":
			DirAccess.make_dir_recursive_absolute(dir)
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		if fh != null:
			fh.store_string(JSON.stringify(out, "  "))
			fh.close()
	print("T678_SLOT_DONE seconds=%.2f" % float(out.seconds))
	get_tree().quit.call_deferred(0)
