extends "res://tests/virtual_player/t687_peak_probe.gd"
## 【cc·T687 R1】五条悟、甚尔、流萤、狂刀的主招和 T527 差在哪：同一份配装、同一组种子，只在本进程内存里逐个关开关，看等效单段和五池。只读诊断，不进量数。
## 用法同 t687_peak_probe，--actors=180,171,179,122 --seed=N（不传 --out）。

const SIDS := {180: [10636, 10641], 171: [10218], 179: [10623], 122: [6026, 6027]}


func _measure_lianyu(s: XState, a: XActor, tier: String) -> Dictionary:
	var id := int(a.actor_id)
	var snapshot := s.to_dict().duplicate(true)
	var battle_seed := 20261117 + id + seed_off
	for mode in ["现行", "各线分池关·旧合用顶开（T527 时的封顶规则）", "必中改魔法命中关", "单段含档上限关", "七印借号视图修复（T794）关"]:
		var old_rule: bool = mode.contains("T527")
		XTianqiLedger.SPLIT_CAPS = not old_rule and not mode.begins_with("各线")
		XTianqiLedger.SELF_CAP = XTianqiLedger.SPLIT_CAPS
		XTianqiLedger.CAP_NINE = old_rule
		XTianqiBase.TUNE_T783 = not mode.contains("必中")
		XTianqiGear.QIYIN_OWN_NOTE = not mode.contains("T794")
		XDamage.MAIN_STAT_PASS = not mode.contains("主属性")
		XTianqiBase.CAP_SUPER_INCL_TIER = not mode.contains("单段含档")
		XTianqiSkills.reload_table()
		_prime_forced = true
		for sid in SIDS.get(id, []):
			var sk := XDB.rec("Skills", sid)
			var best := 0
			for n in hits:
				var row := _sample_lianyu(snapshot, id, sk, battle_seed + n, true)
				if not row.is_empty():
					best = maxi(best, int(row.peak))
			var st := XState.from_dict(snapshot.duplicate(true))
			XState._become_current(st)
			var u := st.actor(id)
			var lg = _lianyu_battle(st, u, battle_seed)
			var e = lg.enemies[0]
			_prime(lg, u, e, sk)
			if id == 180:
				XGojo.cast = {"skill": sid, "pairs": 3}
			var res := XDamage.calculate(sk, u, e, {"tianqi_logic": lg, "variance": false, "critical": true})
			var row2: Dictionary = res.get("breakdown", {}).get("row", {})
			var lim: Dictionary = res.get("breakdown", {}).get("row", {}).duplicate()
			for k in ["pools", "splitCap", "nineCap", "trace"]:
				lim.erase(k)
			if mode == "现行" or old_rule:
				print("T687GOJO_ROW|%s|%d|%s" % [mode, sid, JSON.stringify(lim).left(1500)])
			print("T687GOJO|%s|%d %s|peak=%d|hit_type=%d|atk=%.0f|mat=%.0f|mhp=%.0f|settled=%.0f|split=%s|nine=%s|pools=%s" % [mode, sid, str(sk.name), best, int(sk.get("hitType", -1)), u.atk, u.mat, u.mhp, float(res.get("settled", 0.0)), JSON.stringify(row2.get("splitCap", {})), JSON.stringify(row2.get("nineCap", {})), JSON.stringify(row2.get("pools", {}))])
			if mode == "现行" and sid == SIDS[id][-1]:
				var by: Dictionary = u.passive_cache().get("bySource", {})
				print("T687GOJO_ELEM|" + JSON.stringify({"amp": by.get("elementAmplify", {}), "elup": by.get("passiveELUP", {})}))
				print("T687GOJO_AFF|" + JSON.stringify(u.equip_list().map(func(x): return [x.get("name", ""), (x.get("qiyin", {}).get("affixes", []) if x.get("qiyin") is Dictionary else x.get("tianqi_affixes", [])).map(func(y): return "%s/%s/%s%s" % [y.get("key", ""), y.get("grade", ""), y.get("tier", ""), "" if y.get("extra", {}).is_empty() else str(y.extra)])])))
			lg.end_battle(0)
	XTianqiLedger.SPLIT_CAPS = true
	XTianqiLedger.SELF_CAP = true
	XTianqiLedger.CAP_NINE = cap_nine_arg > 0
	XTianqiBase.TUNE_T783 = true
	XTianqiBase.CAP_SUPER_INCL_TIER = true
	XTianqiGear.QIYIN_OWN_NOTE = true
	XTianqiSkills.reload_table()
	return super._measure_lianyu(s, a, tier)
