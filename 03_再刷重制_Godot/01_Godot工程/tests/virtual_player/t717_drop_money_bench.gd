extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【小A·T717】D308 单件套掉率金钱压线与 4 套双计去重 D271 基准队量数脚手架。
## 继承 T438 D271 脚手架与 T689 VP_TEST_MODE 护栏；只测不改游戏本体与数值表。
## 口径：D271 五档基准队（现有 A～D 四模板）× 3 种子（默认 1,2,3），零剔除，量单件掉率金钱合计逐套（33 套）与全队总账（改前 ENABLED=false vs 改后 ENABLED=true）。


## T717 R1（P3-1）：父类 T438 默认 seeds=[1, 2]、floors=31～36、lines 四条；本单口径默认三种子、31 层、war/famine/death，
## 不传参也跑满 4 模板 × 3 种子 = 12 组（命令行 --seeds=／--floors=／--lines= 照旧可覆盖，父类 _ready 解析参数在 _init 之后）。
func _init() -> void:
	seeds = [1, 2, 3]
	floors = [31]
	lines = ["war", "famine", "death"]


func _db_gear(kind: String, id: int) -> Dictionary:
	var rec := XDB.rec("Weapons" if kind == "weapon" else "Armors", id).duplicate(true)
	rec["kind"] = kind
	return rec


func _equip_only(a: XActor, recs: Array) -> void:
	a.keep_unequippable = true
	for i in range(a.equips.size()):
		a.equips[i] = {}
	for i in range(recs.size()):
		var item: Dictionary = (recs[i] as Dictionary).duplicate(true)
		if i + 1 < a.equips.size():
			a.equips[i + 1] = item
		else:
			a.equips.append(item)
	a.param_mark_dirty()
	a.param_refresh()
	a.refresh_passive()


func _party_ledger(s: XState) -> Dictionary:
	var ms := XTianqiAffixBattle.members(s)
	var db := snappedf(XTianqiDrop.party_bonus(s, ms), 0.0001)
	var dm := snappedf(XTianqiDrop.party_mult(s, ms), 0.0001)
	var mb := snappedf(XTianqiMoney.income_bonus(ms, s), 0.0001)
	var me := snappedf(XTianqiMoney.effective(mb), 0.0001)
	var src_n := 0
	var dup_sks := []
	for a in ms:
		if a is XActor:
			src_n += XTianqiDrop.sources_of(a).size()
			for sk_id in [277, 281, 351, 4818]:
				if (a as XActor).native_skill_ids().has(sk_id) and not dup_sks.has(sk_id):
					dup_sks.append(sk_id)
	dup_sks.sort()
	return {
		"drop_bonus": db,
		"drop_mult": dm,
		"money_bonus": mb,
		"money_effective": me,
		"drop_source_count": src_n,
		"dup_skills_present": dup_sks,
		"ledger_violations": XTianqiLedger.violations.size(),
	}


func _run() -> void:
	XMessageBox.auto = true
	var tmp_crown := OS.get_cache_dir().path_join("t717_crown_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_msec()])
	var prev_crown_path := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	var t0 := Time.get_ticks_msec()
	clear_pick_cache()

	XTianqiSuits.ENABLED = true
	XTianqiSuits.TEMPLATE = true
	XTianqiSuits.ATTACK_STANDALONE = true
	XTianqiSuits.PER_TIER = true
	XTianqiSuitFixed.ENABLED = true
	XTianqiSuitFixed.reload_table()

	var suits_map: Dictionary = XTianqiSuitFixed.table().get("suits", {})
	var dm_sids := []
	for k in suits_map:
		if str(suits_map[k].get("category", "")) == "drop_money":
			dm_sids.append(int(k))
	dm_sids.sort()

	var fi := int(floors[0]) if not floors.is_empty() else 31
	var lv := floor_level_cap(fi)
	var use_seeds: Array = seeds if not seeds.is_empty() else [1, 2, 3]  # 默认见 _init（三种子）
	var results := {}
	var all_pass := true
	var max_after_sum := 0.0
	var over_cap_cases := []

	for tpl in template_keys:
		var diff := force_diff if force_diff != "" else template_diff(str(tpl))
		var team_list := _pick_template_teams(str(tpl))
		var tinfo: Dictionary = team_list[0]
		var seed_rows := []
		for si in use_seeds.size():
			var sd := int(use_seeds[si])
			var ln := str(lines[si % lines.size()])
			var build_seed := base_seed + _tpl_offset(str(tpl)) + fi * 1000 + sd
			_reset_crown_file(tmp_crown)
			var built := _build_state(str(tpl), diff, tinfo, fi, lv, ln, build_seed)
			var s: XState = built.state
			XState._become_current(s)

			# 1. D271 基准队原配装总账（改前 vs 改后）
			XTianqiSuitFixed.ENABLED = false
			for a in XTianqiAffixBattle.members(s):
				if a is XActor:
					(a as XActor).refresh_passive()
			var base_before := _party_ledger(s)
			XTianqiSuitFixed.ENABLED = true
			for a in XTianqiAffixBattle.members(s):
				if a is XActor:
					(a as XActor).refresh_passive()
			var base_after := _party_ledger(s)

			# 2. 基准队 4 主力各穿一件 4 套双计装（#3/#215/#216/#219）全队总账（改前 vs 改后）
			var bms := s.battle_members()
			var saved_equips := []
			for a in bms:
				saved_equips.append((a.equips as Array).duplicate(true))
			var dedup_gears := [
				_db_gear("armor", 240),
				_db_gear("armor", 4369),
				_db_gear("armor", 4374),
				_db_gear("armor", 4382),
			]
			for idx in range(mini(bms.size(), dedup_gears.size())):
				_equip_only(bms[idx], [dedup_gears[idx]])
			XTianqiSuitFixed.ENABLED = false
			for a in bms:
				a.refresh_passive()
			var quad_before := _party_ledger(s)
			XTianqiSuitFixed.ENABLED = true
			for a in bms:
				a.refresh_passive()
			var quad_after := _party_ledger(s)

			# 3. 逐套测 33 套 drop_money（在基准队队长身上单独穿该件，相对空身增量）
			var lead: XActor = bms[0]
			_equip_only(lead, [])
			XTianqiSuitFixed.ENABLED = false
			lead.refresh_passive()
			var bare_d0 := XTianqiDrop.party_bonus(s, [lead])
			var bare_m0 := XTianqiMoney.income_bonus([lead], s)
			var bare_sn0 := XTianqiDrop.sources_of(lead).size()
			XTianqiSuitFixed.ENABLED = true
			lead.refresh_passive()
			var bare_d1 := XTianqiDrop.party_bonus(s, [lead])
			var bare_m1 := XTianqiMoney.income_bonus([lead], s)
			var bare_sn1 := XTianqiDrop.sources_of(lead).size()

			var per_suit := []
			var sum_before_total := 0.0
			var sum_after_total := 0.0
			for sid in dm_sids:
				var entry: Dictionary = suits_map[str(sid)]
				var m0: Dictionary = entry.members[0]
				var rec := _db_gear(str(m0.kind), int(m0.id))
				_equip_only(lead, [rec])
				XTianqiSuitFixed.ENABLED = false
				lead.refresh_passive()
				var d_b := snappedf(XTianqiDrop.party_bonus(s, [lead]) - bare_d0, 0.0001)
				var m_b := snappedf(XTianqiMoney.income_bonus([lead], s) - bare_m0, 0.0001)
				var sn_b := XTianqiDrop.sources_of(lead).size() - bare_sn0
				XTianqiSuitFixed.ENABLED = true
				lead.refresh_passive()
				var d_a := snappedf(XTianqiDrop.party_bonus(s, [lead]) - bare_d1, 0.0001)
				var m_a := snappedf(XTianqiMoney.income_bonus([lead], s) - bare_m1, 0.0001)
				var sn_a := XTianqiDrop.sources_of(lead).size() - bare_sn1
				var sum_b := snappedf(d_b + m_b, 0.0001)
				var sum_a := snappedf(d_a + m_a, 0.0001)
				sum_before_total += sum_b
				sum_after_total += sum_a
				max_after_sum = maxf(max_after_sum, sum_a)
				if sum_a > 10.0001 or sn_a > 1:
					all_pass = false
					over_cap_cases.append({"tpl": tpl, "seed": sd, "suit": sid, "d_a": d_a, "m_a": m_a, "sn_a": sn_a})
				per_suit.append({
					"suit": sid,
					"name": str(entry.get("display_name", entry.name)),
					"open": bool(entry.open),
					"before": {"drop": d_b, "money": m_b, "sum": sum_b, "drop_sources": sn_b},
					"after": {"drop": d_a, "money": m_a, "sum": sum_a, "drop_sources": sn_a},
				})

			# 还原装备
			for idx in range(bms.size()):
				bms[idx].equips = saved_equips[idx]
				bms[idx].refresh_passive()

			var row := {
				"seed": sd,
				"line": ln,
				"excluded": false,
				"team": tinfo.field,
				"helper": int(tinfo.helper),
				"base_before": base_before,
				"base_after": base_after,
				"quad_dedup_before": quad_before,
				"quad_dedup_after": quad_after,
				"suits_33_sum_before": snappedf(sum_before_total, 0.0001),
				"suits_33_sum_after": snappedf(sum_after_total, 0.0001),
				"suits_33_max_after": snappedf(per_suit.map(func(x): return float(x.after.sum)).max(), 0.0001),
				"suits_33": per_suit,
			}
			seed_rows.append(row)
			print("T717_SEED tpl=%s diff=%s seed=%d line=%s quad_drop=%.1f->%.1f quad_money=%.1f->%.1f quad_dup_sk=%s->%s sum33=%.1f->%.1f max_after=%.1f" % [
				str(tpl), diff, sd, ln,
				float(quad_before.drop_bonus), float(quad_after.drop_bonus),
				float(quad_before.money_bonus), float(quad_after.money_bonus),
				str(quad_before.dup_skills_present), str(quad_after.dup_skills_present),
				sum_before_total, sum_after_total, float(row.suits_33_max_after),
			])
		results[str(tpl)] = {"template": str(tpl), "difficulty": diff, "seeds": seed_rows}

	_cleanup_crown(tmp_crown, prev_crown_path)
	var out := {
		"task": "T717",
		"source": "D308",
		"basis": "D271",
		"floor": fi,
		"seeds": use_seeds,
		"excluded_count": 0,
		"all_33_le_10": all_pass,
		"max_after_sum": max_after_sum,
		"over_cap_cases": over_cap_cases,
		"elapsed_ms": Time.get_ticks_msec() - t0,
		"templates": results,
	}
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(out, "  ") + "\n")
			f.close()
			print("T717_OUT=" + out_path)
	print("T717_SUMMARY all_33_le_10=%s max_after_sum=%.1f elapsed_ms=%d" % [str(all_pass), max_after_sum, int(out.elapsed_ms)])
	get_tree().quit.call_deferred(0 if all_pass else 1)
