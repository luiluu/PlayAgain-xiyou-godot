extends "res://tests/virtual_player/t681_3c_ablation.gd"
## 【cc·T687】二次复量：D271 五档基准队（X 寻常／A 艰险／B 九死／C 炼狱／D 证道）× 31～36 层，在 T438 脚手架上把已合的养成线叠满，
## 同队同装同种子只切开关，量拆 N07 旧顶前后与各条线的实际贡献。只测不改游戏本体与数值表；开关都只在本进程内存里设。
## 不是专项（不在 tests/ 顶层，检查.sh 不跑）；单独跑必带 --audio-driver Dummy 与临时 HOME。
##
## 叠满（overlay）＝ D271 原配装（含七印装备与随机词条、本人法宝）之上：
##   3C：t681 的 _equip_3c_build（境支＋槽 1/3/5 道法，输出位槽 3 轮流破甲／连击）
##   套装 2F：输出／均衡按主系穿攻·本系 5+2（同 T694 atk_elem_52）；坦克 104 庇护灵阵 3＋183 律法 3（守 −19%）；辅助 181 玄女 5
##   符文之语 2K：同 T675 bench 的职责选法（冻血／祭礼／治疗之神／庇护者，108/179/180 卓越、171 破晓）
##   宝珠 2G＋共鸣：同 T674 的职责选法（坤岳／春生／剑魄／焚雷三件五阶，经 XOrbs.apply 合法镶嵌）
## 模式（--modes=逗号分隔）：
##   full_uncap   叠满，CAP_NINE=false（拆旧顶，二次复量主口径）
##   full_cap     叠满，CAP_NINE=true（现网旧顶）
##   bare_cap     不叠（D271 原配装＋3C），CAP_NINE=true
##   bare_uncap   不叠，CAP_NINE=false
##   no_lianji    full_uncap，输出位槽 3 的连击换成破甲（量道法连击贡献）
##   no_yingyuan  full_uncap，输出位境 1 的映元换成清心（量映元贡献）
##   yingyuan_multi full_uncap，映元限次关（YINGYUAN_ONCE_T791=false，量「限次」本身）
##   armor_final  full_uncap＋XTianqiGear.ARMOR_FINAL=true（事项 94：防具单件元素伤改读终态 1～3%，对照现行 5～20% 合计封 20%）
##   jinran       full_uncap＋法宝浸染开（XTianqiJinran.ENABLED=true），出战 4 人＋助力位本命法宝 4 阶、T606 混配器灵（jinran.json 现表＝稳档）
## 层：31～34 层每队每种子 1 场（线按队×种子轮），35／36 层四线全打（同 T527）；--rotate-lines 时 35／36 层也按队×种子轮线（消融用）。--inner 另跑七印里副本（7 印 × 3 战连打，33 层配装）。
## 记录：每场胜负三态、回合、我方逐人「出手期间敌人总血净下降」（含追击／连击／附伤，不含回合末跳伤）。

const ELEM_PAIRS_T694 := {
	1: [167, 211], 2: [173, 202], 3: [174, 203], 4: [175, 205], 5: [176, 206],
	6: [177, 222], 7: [178, 207], 8: [179, 209], 9: [180, 36],
}
const ORB_LOADOUT := {
	"kunyue": {"name": "坤岳", "wpn": [2966], "arm": [3001, 3006]},
	"chunsheng": {"name": "春生", "wpn": [2976, 2996], "arm": [3006]},
	"jianpo": {"name": "剑魄", "wpn": [2951, 3021], "arm": [3001]},
	"fenlei": {"name": "焚雷", "wpn": [2956, 2971, 3026], "arm": []},
}
const JINRAN_MIXED := [
	["suiji", "suihen", "manying"], ["suiji", "yishi", "wuding"],
	["dangzai", "canguang", "juyi"], ["buzhu", "tunyan", "juyi"],
]
const T694 := preload("res://tests/virtual_player/t694_suit_matrix_bench.gd")

var _inner := false
var _rotate := false
var _inner_floor := 33
var _cur_mode := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--inner":
			_inner = true
		elif a == "--rotate-lines":
			_rotate = true
		elif a == "--canglong-pool":  # 把苍龙破晓放回抽取池（T815 前的池子），只为复现合并前的队伍
			XImportedBalance.CANGLONG_TIANQI = true
		elif a.begins_with("--inner-floor="):
			_inner_floor = int(a.substr(14))
	XTianqiRunewords.ENABLED = true
	XTianqiRunewords.STANDALONE = true
	XTianqiRunewords.STONE_TRANSITION = true
	XTianqiSuits.TEMPLATE = true
	XTianqiSuits.PER_TIER = true
	XTianqiSuits.ATTACK_STANDALONE = true
	XTianqiOrbs.TABLE = true
	XTianqiOrbs.SMALL_ON = true
	XTianqiOrbs.ATTR_CAP = true
	XTianqiLedger.POOL_ORB = true
	XTianqiLedger.SPLIT_CAPS = true
	super._ready()


static func _overlay_on(mode: String) -> bool:
	return not mode.begins_with("bare_")


func _apply_t687_mode(mode: String) -> void:
	_cur_mode = mode
	XTianqiLedger.CAP_NINE = mode.ends_with("_cap")
	XTianqiBrandRealm.ENABLED = true
	XTianqiBrandRealm.DAOFA_ENABLED = true
	XTianqiBrandRealm.LINKS_ENABLED = true
	XTianqiBrandRealm.YINGYUAN_ONCE_T791 = mode != "yingyuan_multi"
	XTianqiGear.ARMOR_FINAL = mode == "armor_final"
	XTianqiJinran.ENABLED = false  # 装队时关；jinran 模式在装完本命后再开（同 T606 _sample）
	XTianqiOrbs.clear_cache()
	XActor.skills_touch()
	print("T687_MODE|mode=%s|cap_nine=%s|overlay=%s|yingyuan_once=%s" % [mode, str(XTianqiLedger.CAP_NINE), str(_overlay_on(mode)), str(XTianqiBrandRealm.YINGYUAN_ONCE_T791)])


## 3C：沿用 t681 配法；no_lianji／no_yingyuan 在 t681 已有的 skip 口里换掉（连击→破甲由下面补；映元→清心用 t681 的 alt 表）
func _build_3c(s: XState, mode: String) -> Array:
	var sub := "all_on"
	if mode == "no_yingyuan":
		sub = "skip_branch:yingyuan"
	var snap := _equip_3c_build(s, sub)
	if mode == "no_lianji":
		for a in s.battle_members():
			var d := XZhenqi.data(a)
			if d.get("daofa") is Dictionary and d.daofa.has("lianji"):
				var slot_r := int(d.daofaStages.get("lianji", 3))
				d.daofa.erase("lianji")
				d.daofaStages.erase("lianji")
				_grant_daofa_safe(a, "pojia", slot_r, 0)
				a.param_mark_dirty()
				a.refresh_passive()
				for row in snap:
					if int(row.actor_id) == int(a.actor_id):
						row.daofas = (row.daofas as Array).map(func(x): return "pojia" if str(x) == "lianji" else x)
	return snap


func _role(a: XActor) -> String:
	return str(_role_map.get(int(a.actor_id), "输出"))


func _has_heal(a: XActor) -> bool:
	for sid in a.skill_ids:
		var sk := XDB.rec("Skills", int(sid))
		if int((sk.get("damage", {}) as Dictionary).get("type", 0)) == 3:
			return true
	return false


func _rw_pick(a: XActor) -> int:
	var role := _role(a)
	if role == "坦克":
		return 187
	if role == "辅助":
		return 169 if _has_heal(a) else 163
	if int(a.actor_id) in [108, 180, 179]:
		return 100
	if int(a.actor_id) == 171:
		return 15
	return 119


func _orb_pick(a: XActor) -> String:
	var role := _role(a)
	if role == "坦克":
		return "kunyue"
	if role == "辅助" and _has_heal(a):
		return "chunsheng"
	return "jianpo" if float(a.atk) >= float(a.mat) else "fenlei"


func _ensure_sockets(eq: Dictionary, need: int, sock_type: String) -> void:
	XOrbs.ensure(eq)
	var slots: Array = eq.get("augmentSlots", [])
	var target := mini(need, 3 if sock_type == XOrbs.WEAPON_TYPE else 2)
	while slots.size() < target:
		slots.append(sock_type)
		(eq.augmentSlotEnable as Array).append(true)
		(eq.augmentSlotItems as Array).append(XOrbs.NONE)
	eq["augmentSlots"] = slots


func _inlay(s: XState, equips: Array, gem_ids: Array, sock_type: String) -> int:
	var placed := 0
	for gid_raw in gem_ids:
		var gem := XDB.rec("Items", int(gid_raw))
		if gem.is_empty():
			continue
		var done := false
		for eq in equips:
			if not (eq is Dictionary) or (eq as Dictionary).is_empty() or XOrbs.socket_type(eq) != sock_type:
				continue
			_ensure_sockets(eq, 3 if sock_type == XOrbs.WEAPON_TYPE else 2, sock_type)
			var held: Array = eq.get("augmentSlotItems", [])
			for si in held.size():
				if str(held[si]) == XOrbs.NONE and XOrbs.can_attach(eq, gem, si):
					s.gain_item(int(gid_raw), 1)
					if XOrbs.apply(eq, gem, si, s) == "":
						placed += 1
						done = true
						break
			if done:
				break
	return placed


## 套装：照 T694 _inject_suits 的剥离再贴标（七印套装件的词条迁进 tianqi_affixes，不丢词条与白板）
func _suits(a: XActor) -> Array:
	var by_et := {}
	for i in a.equips.size():
		var e = a.equips[i]
		if not (e is Dictionary) or e.is_empty():
			continue
		var c: Dictionary = e.duplicate(true)
		var eq: Dictionary = c.get("equipment", {}).duplicate(true) if c.get("equipment") is Dictionary else {}
		eq["suits"] = []
		c["equipment"] = eq
		if c.get("qiyin") is Dictionary and str(c.qiyin.get("kind", "")) == "set":
			var qa: Array = c.qiyin.get("affixes", []) if c.qiyin.get("affixes") is Array else []
			var ta: Array = c.get("tianqi_affixes", []) if c.get("tianqi_affixes") is Array else []
			for x in qa:
				if x is Dictionary:
					var xd: Dictionary = x.duplicate(true)
					if not xd.has("tier"):
						xd["tier"] = 4
					ta.append(xd)
			c["tianqi_affixes"] = ta
			c.erase("qiyin")
		a.equips[i] = c
		var et := int(c.get("etypeId", 0))
		if et > 0 and not by_et.has(et):
			by_et[et] = i
	var role := _role(a)
	var picked := []
	if role == "坦克":
		T694._tag_slots(a, by_et, [5, 7, 8], 104)
		T694._tag_slots(a, by_et, [3, 4, 6], 183)
		picked = [104, 183]
	elif role == "辅助":
		T694._tag_slots(a, by_et, [3, 4, 5, 6, 7], 181)
		picked = [181]
	else:
		var dom := T694._dominant_elem(a)
		var pair: Array = ELEM_PAIRS_T694.get(dom, [167, 211])
		T694._tag_slots(a, by_et, [3, 4, 5, 6, 7], int(pair[0]))
		T694._tag_slots(a, by_et, [8, 9] if int(pair[1]) == 36 else [9, 10], int(pair[1]))
		picked = pair
	return picked


func _overlay(s: XState) -> Array:
	var out := []
	for a in s.battle_members():
		var suits := _suits(a)
		var rid := _rw_pick(a)
		var rec := XTianqiRunewords.recipe_by_id(rid)
		if not rec.is_empty():
			for eq in a.equips:
				if eq is Dictionary and str(eq.get("kind", "")) == str(rec.slot):
					eq["runewords"] = [rid]
					eq["runewordName"] = str(rec.name)
					eq["_rw_clean"] = true
					break
		a.param_mark_dirty()
		a.param_refresh()
		a.refresh_passive()
		var ok := _orb_pick(a)
		var spec: Dictionary = ORB_LOADOUT[ok]
		var wp := _inlay(s, a.equips, spec.wpn, XOrbs.WEAPON_TYPE)
		var ap := _inlay(s, a.equips, spec.arm, XOrbs.ARMOR_TYPE)
		a.param_mark_dirty()
		a.param_refresh()
		a.refresh_passive()
		a.recover_all()
		var act := XTianqiRunewords.active_of(a)
		var sets := XOrbs.active_sets(a.equips).map(func(x): return "%s%d" % [str(x.name), int(x.pieces)])
		out.append({"actor": int(a.actor_id), "role": _role(a), "suits": suits, "rw": str(act.get("name", "")), "orb": ok,
			"orbs_placed": wp + ap, "orb_sets": sets})
	return out


func _install_jinran(s: XState) -> Dictionary:
	var J := XTianqiJinran
	var bound := J.book(s).bound as Dictionary
	var members := s.battle_members()
	var helper := s.helper()
	if helper != null:
		members = members + [helper]
	var n := 0
	var slots_out := []
	for i in members.size():
		var a: XActor = members[i]
		var fslot := a.equip_slots().find(13)
		var bases := J.legal_bases(a.actor_id)
		if fslot < 0 or bases.is_empty():
			slots_out.append("none")
			continue
		var it := XGear.template("armor", int(bases[0]))
		if it.is_empty() or not a.can_equip(it):
			slots_out.append("illegal")
			continue
		it.instanceId = "t687_%d" % i
		if XMagicWeapon.is_magic(it):
			it.level = XMagicWeapon.max_level_in(it, s)
			it.exp = 0.0
		var slots: Array = JINRAN_MIXED[i].slice(0, J.slot_count(4)) if i < 4 else []
		it[J.FIELD] = {"tier": 4, "slots": slots.map(func(k): return {"key": k, "tone": "dan"})}
		a.equips[fslot] = it
		bound[str(a.actor_id)] = it.instanceId
		a.param_mark_dirty()
		a.refresh_passive()
		a.recover_all()
		slots_out.append(slots)
		n += 1
	return {"bound": n, "slots": slots_out}


## 打一场（同 _fight_d271_floor 的回合循环），另记每人出手期间敌人总血净下降
func _fight_tracked(s: XState, troop: int, run_events: bool, sd: int, logic: XBattleLogic) -> Dictionary:
	XState._become_current(s)
	seed(sd + 55555)
	logic.setup(troop, s, XBattleRandom.create(str(s.random_master)))
	logic.auto = true
	if run_events:
		_drain(logic, logic.troop_events())
	var enemy_hp0 := 0.0
	for e in logic.enemies:
		if e.is_alive():
			enemy_hp0 += float(e.mhp)
	var dealt := {}
	var acts := {}
	var done := 0
	for _r in max_turns:
		if logic.is_over():
			break
		logic.start_turn()
		logic.take_turn_start_logs()
		var count := 0
		var turn_first := true
		while count < 120:
			var u := logic.next_subject()
			if run_events:
				_drain(logic, logic.troop_events(u if turn_first else null))
				turn_first = false
				if logic.is_over():
					break
			if u == null:
				break
			count += 1
			var before := _enemy_hp(logic)
			var cmd := [null, null] if run_events and logic.take_cleared(u) else logic.decide(u)
			logic.act(u, cmd[0], cmd[1])
			if u is XActor:
				var k := str(int(u.actor_id))
				dealt[k] = float(dealt.get(k, 0.0)) + maxf(0.0, before - _enemy_hp(logic))
				acts[k] = int(acts.get(k, 0)) + 1
			if logic.is_over():
				break
		if not logic.is_over():
			logic.end_turn()
			if run_events:
				_drain(logic, logic.troop_events(null, true))
		done += 1
		if logic.is_over():
			break
	var won := logic.is_won()
	var lost := logic.is_lost()
	var left := 0.0
	for e in logic.enemies:
		if e.is_alive():
			left += maxf(0.0, float(e.hp))
	var falls := 0
	for v in logic.falls.values():
		falls += int(v)
	var deaths := logic.actors.filter(func(a): return a.is_dead()).size()
	logic.end_battle(0 if won else 2)
	return {"aborted": logic.aborted, "won": won, "lost": lost, "timeout": (not won) and (not lost), "turns": done, "deaths": deaths,
		"falls_total": falls, "enemy_hp0": roundi(enemy_hp0), "enemy_hp_left_pct": snappedf(left / maxf(1.0, enemy_hp0), 0.001),
		"dealt": dealt, "acts": acts}


static func _enemy_hp(logic) -> float:
	var t := 0.0
	for e in logic.enemies:
		if e.is_alive():
			t += maxf(0.0, float(e.hp))
	return t


## 31～36 层：守层者／鸿钧／骑士的准备照 _fight_d271_floor
func _fight_floor_t687(s: XState, f: int, ln: String, sd: int) -> Dictionary:
	XState._become_current(s)
	var troop := 0
	if f <= 33:
		troop = int(GUARDIAN[f]) if GUARDIAN.has(f) else int(XGuardianRework.TROOPS[f])
	elif f == 34:
		XTianqiSummit.prepare_hongjun(s)
		troop = int(XTianqiSummit.data().hongjun.troop)
	else:
		if not XTianqiHorsemen.prepare(ln, s, "shadow" if f == 35 else "body"):
			return {"error": "prepare 失败: " + ln, "won": false, "turns": 0, "deaths": 4, "falls_total": 0}
		troop = int(XTianqiLine.data(ln).shell_troop)
	return _fight_tracked(s, troop, f <= 34, sd, VPLogic.new())


func _prep(built: Dictionary, mode: String) -> Dictionary:
	var s: XState = built.state
	XState._become_current(s)
	var cfg := _build_3c(s, mode)
	var ov := _overlay(s) if _overlay_on(mode) else []
	var jr := {}
	if mode == "jinran":
		XTianqiJinran.ENABLED = true
		jr = _install_jinran(s)
	return {"build_3c": cfg, "overlay": ov, "jinran": jr, "armor_amp": _armor_amp(s)}


## 事项 94：每人普通防具本体给的元素／物理增幅（elem_amp_view 换过的单件 amp，未缩），按系合计
static func _armor_amp(s: XState) -> Array:
	var out := []
	for a in s.battle_members():
		var tot := {}
		var pieces := 0
		for e in a.equip_list():
			if not (e is Dictionary) or e.is_empty() or not XTianqiGear.ARMOR_CAP_ETYPES.has(int(e.get("etypeId", 0))):
				continue
			var v = XTianqiGear.elem_amp_view(e)
			if v is Dictionary and v.has("_tq_ea_amp"):
				pieces += 1
				var amp = v["_tq_ea_amp"]
				if amp is Dictionary:
					for k in amp:
						tot[str(k)] = float(tot.get(str(k), 0.0)) + float(amp[k])
		out.append({"actor": int(a.actor_id), "pieces": pieces, "amp": tot})
	return out


func _run() -> void:
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t687_crown_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_msec()])
	var prev_crown_path := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	clear_pick_cache()
	var teams_by_tpl := {}
	for tpl in template_keys:
		var tl := _pick_ablation_teams(str(tpl))
		if tl.is_empty():
			push_error("T687: 模板 %s 抽不出合法阵容" % tpl)
			_cleanup_crown(tmp_crown, prev_crown_path)
			get_tree().quit(2)
			return
		teams_by_tpl[str(tpl)] = tl
	var bad := false
	for mode_raw in _modes:
		var mode := str(mode_raw)
		_apply_t687_mode(mode)
		var t0 := Time.get_ticks_msec()
		var results := {}
		for tpl_raw in template_keys:
			var tpl := str(tpl_raw)
			var diff := force_diff if force_diff != "" else _ab_diff(tpl)
			var build_tpl := _ab_build_tpl(tpl)
			var team_list: Array = teams_by_tpl[tpl]
			var tpl_out := {"template": tpl, "build_template": build_tpl, "label": _ab_label(tpl), "difficulty": diff, "teams": team_list, "floors": {}}
			var flist: Array = [_inner_floor] if _inner else floors
			for f in flist:
				var fi := int(f)
				var lv := floor_level_cap(fi)
				var cases := []
				for ti in team_list.size():
					var tinfo: Dictionary = team_list[ti]
					for si in seeds.size():
						var sd := int(seeds[si])
						if _seed_only > 0 and sd != _seed_only:
							continue
						var run_lines: Array = lines if (fi >= 35 and not _inner and not _rotate) else [str(lines[(ti * seeds.size() + si) % lines.size()])]
						for ln_raw in run_lines:
							var ln := str(ln_raw)
							var build_seed := base_seed + _ab_offset(tpl) + fi * 1000 + ti * 100 + sd
							_reset_crown_file(tmp_crown)
							XTianqiJinran.ENABLED = false
							var built := _build_state(build_tpl, diff, tinfo, fi, lv, ln, build_seed)
							var prep := _prep(built, mode)
							var s: XState = built.state
							if _inner:
								for key in XTianqiQiyin.seal_keys():
									var st := XState.from_dict(s.to_dict().duplicate(true))
									XState._become_current(st)
									var info := XTianqiQiyin.seal_info(str(key))
									var troops: Array = info.troops
									XTianqiQiyin.set_current(str(key))
									var legs := []
									var cleared := true
									for fi2 in troops.size():
										XTianqiQiyinRule.prepare(str(key), fi2 == troops.size() - 1, {})
										var r := _fight_tracked(st, int(troops[fi2]), false, build_seed + fi2, VPLogic.new())
										r["troop"] = int(troops[fi2])
										r["state"] = _case_state(r, max_turns)
										legs.append(r)
										if str(r.state) != "won":
											cleared = false
											break
									XTianqiQiyin.set_current("")
									var turns_sum := 0
									var dealt := {}
									for lg in legs:
										turns_sum += int(lg.turns)
										for k in lg.dealt:
											dealt[k] = float(dealt.get(k, 0.0)) + float(lg.dealt[k])
									var last: Dictionary = legs[-1]
									var aborted := legs.any(func(x): return str(x.state) == "aborted")
									var rec := {"seal": str(key), "rule": str(info.rule), "legs": legs, "won": cleared, "lost": bool(last.get("lost", false)),
										"aborted": aborted, "turns": turns_sum, "boss_turns": int(last.turns) if cleared else -1, "dealt": dealt,
										"deaths": int(last.deaths), "falls_total": legs.reduce(func(acc, x): return acc + int(x.falls_total), 0)}
									rec["state"] = "aborted" if aborted else ("won" if cleared else ("lost" if bool(last.get("lost", false)) else "timeout"))
									rec.merge({"team_idx": ti, "team": tinfo.field, "helper": int(tinfo.helper), "seed": sd, "line": ln, "prep": prep})
									cases.append(rec)
									print("T687_INNER|mode=%s|tpl=%s|seal=%s|s=%d|state=%s|turns=%d|legs=%s" % [mode, tpl, str(key), sd, str(rec.state), turns_sum,
										",".join(legs.map(func(x): return "%s%d" % [str(x.state).substr(0, 1), int(x.turns)]))])
								continue
							var rec := _fight_floor_t687(s, fi, ln, build_seed)
							if rec.has("error"):
								bad = true
							rec.merge({"team_idx": ti, "team": tinfo.field, "helper": int(tinfo.helper), "seed": sd, "line": ln, "prep": prep})
							rec["state"] = _case_state(rec, max_turns)
							cases.append(rec)
							print("T687_CASE|mode=%s|tpl=%s|f=%d|s=%d|line=%s|state=%s|turns=%d|deaths=%d|left=%.3f" % [
								mode, tpl, fi, sd, ln, str(rec.state), int(rec.turns), int(rec.deaths), float(rec.get("enemy_hp_left_pct", 0.0))])
				var turns := []
				var wins := 0
				var kept := 0
				for c in cases:
					if str(c.state) == "aborted":
						continue
					kept += 1
					turns.append(int(c.turns))
					if str(c.state) == "won":
						wins += 1
				tpl_out.floors[str(fi)] = {"level": lv, "summary": {"n_total": cases.size(), "n": kept, "aborted": cases.size() - kept, "wins": wins,
					"turns_median": _median(turns)}, "cases": cases}
				print("T687_ROW|mode=%s|tpl=%s|floor=%d|win=%d/%d|aborted=%d|turns_med=%s" % [mode, tpl, fi, wins, kept, cases.size() - kept, _fmt_med(_median(turns))])
			results[tpl] = tpl_out
		var payload := {"meta": {"script": "t687_recount_bench.gd", "mode": mode, "cap_nine": XTianqiLedger.CAP_NINE, "inner": _inner,
			"templates": template_keys, "floors": [_inner_floor] if _inner else floors, "lines": lines, "teams_per_template": teams_n,
			"seeds": seeds, "max_turns": max_turns, "elapsed_sec": (Time.get_ticks_msec() - t0) / 1000.0}, "results": results}
		if _out_dir != "":
			DirAccess.make_dir_recursive_absolute(_out_dir)
			var fname := "%s%s%s.json" % ["inner_" if _inner else "", mode, ("_" + _tag) if _tag != "" else ""]
			var fh := FileAccess.open(_out_dir.path_join(fname), FileAccess.WRITE)
			if fh != null:
				fh.store_string(JSON.stringify(payload, " "))
				fh.close()
				print("WROTE %s" % _out_dir.path_join(fname))
	XTianqiLedger.CAP_NINE = true
	XTianqiJinran.ENABLED = false
	XTianqiGear.ARMOR_FINAL = false
	XTianqiBrandRealm.YINGYUAN_ONCE_T791 = true
	_cleanup_crown(tmp_crown, prev_crown_path)
	get_tree().quit(1 if bad else 0)
