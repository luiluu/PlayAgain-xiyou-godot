extends "res://tests/virtual_player/t876_boss_bench.gd"
## T939：装备技能增伤按凡技／玄技／天技算，改前改后同种子单人各打 10 回合守层者。
## 台子照 T876（九死档 B 模板、75 级、四人配装），只留一个人上场；每次行动后敌我都补满，量纯输出，不受谁先倒下影响。
## 每招伤害分开记，附开战时身上的 A／B／C 增伤，用来算「只加凡技／只加天技的装备他能用上多少」。
## 用法：… res://tests/virtual_player/t939_solo_bench.tscn -- --actors=21,46 --seeds=1,2,3 --floor=28 [--part=k-n] [--mode=main|allon] --out=<json>
## --mode=allon（或 --allon）：T900 要打开的六个开关全开（main 默认关着的）。--wear=A:40 之类：另加一份只加某档的增伤，验证「能用上多少」

var wear := {}
## --gear=zhihu／qingjingzhang／buliwenzi：武器换成这把（普攻视为凡技的三件），看改前改后
var hold := ""
## --attack：每回合只放普攻（这三件本来就是给普攻打法的，智能选招多半放技能，看不出差别）
var attack_only := false


class SoloLogic extends BenchLogic:
	var by_skill := {}
	var _now := 0
	var _weak := false
	var attack_only := false

	func auto_battle_action(a: XActor) -> Array:
		if attack_only:
			return [a.attack_skill(), alive(enemies).filter(func(e): return not e.hidden)[0]]
		return super(a)

	func execute(u: XBattler, skill: Dictionary, target: XBattler = null, forcing := false, streaming := false) -> Array:
		if not _weak:  # 守层者照常出手（反击、受击触发都在），攻击压到 1，单人站得满 10 回合
			_weak = true
			for e in enemies:
				e.add_param(2, 1.0 - float(e.param(2)))
				e.add_param(4, 1.0 - float(e.param(4)))
		var was := _now
		if u is XActor and not XBattleLogic.is_item(skill):
			_now = int(skill.get("id", 0))
		var res := super(u, skill, target, forcing, streaming)
		_now = was
		for b in actors + enemies:
			if b.is_alive():
				b.hp = b.mhp
		return res

	func _note(u, t: XBattler, before: float) -> void:
		var had := focus_dmg
		super(u, t, before)
		if focus_dmg != had:
			by_skill[_now] = float(by_skill.get(_now, 0.0)) + focus_dmg - had


static func all_on() -> void:
	XSmartAI.o_tianqi_preview_damage = true
	XTianqiAttackLine.LEVEL = true
	XTianqiBrand.REAL_SWAP = true
	XTianqiSkillAffix.ENABLED = true
	XTianqiSkillLevel.ENABLED = true
	XTianqiSkillPeak.ENABLED = true


## 开放、有档位的角色
static func roster() -> Array:
	var out := []
	for id in range(1, XDB.table("Actors").size()):
		if not XTianqi._disabled(id) and XTianqiSkills.tier_of(id, true) != "" and str(XDB.rec("Actors", id).get("name", "")) != "" and not id in [71]:
			out.append(id)
	return out


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t939_bench_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	if OS.get_cmdline_user_args().has("--open-new"):  # 芙空、咩咩子要解锁才上得了场
		XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	var part := [0, 1]
	for a in OS.get_cmdline_user_args():
		if a == "--allon":
			all_on()
		elif a.begins_with("--mode="):
			if a == "--mode=allon":
				all_on()
		elif a.begins_with("--part="):
			part = Array(a.substr(7).split("-")).map(func(x): return int(x))
		elif a == "--attack":
			attack_only = true
		elif a.begins_with("--gear="):
			hold = a.substr(7)
		elif a.begins_with("--wear="):
			for x in a.substr(7).split(","):
				wear[x.get_slice(":", 0)] = x.get_slice(":", 1).to_float() / 100.0
	max_turns = 10
	var tmp_crown := OS.get_cache_dir().path_join("t939_crown_%d.json" % OS.get_process_id())
	var prev_crown := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	XTianqiSkills.data()
	if bench_actors.is_empty():
		XState._become_current(_build_state("B", "jiusi", {"field": [1, 13, 127, 96], "roles": ROLES, "helper": 71}, bench_floor, 75, "war", 1).state)
		bench_actors = roster()
	bench_actors = range(bench_actors.size()).filter(func(i): return i % int(part[1]) == int(part[0])).map(func(i): return bench_actors[i])
	var rows := []
	for aid in bench_actors:
		for sd in bench_seeds:
			for old in order:
				var t0 := Time.get_ticks_msec()
				_reset_crown_file(tmp_crown)
				XTianqiTierDvup.ENABLED = not old
				var s0: int = 20261226 + bench_floor * 100 + int(sd)
				var built := _build_state("B", "jiusi", {"field": [aid] + MATES.map(func(m): return m if m != aid else 12), "roles": ROLES, "helper": 71}, bench_floor, 75, "war", s0)
				for i in [1, 2, 3, 4]:
					built.state.set_battle_slot(i, 0)
				var a: XActor = built.state.actor(aid)
				if hold != "":
					a.keep_unequippable = true
					if hold == "buliwenzi":
						a.equips[0] = XTianqiQiyinEquip.make({"kind": "weapon", "seal": "mo", "wtype": "katana", "true_seal": false, "grades": []}, "jiusi", XRandomStream.create("0000000000000939", "t939"))
					else:
						a.equips[0] = XTianqiBreaker.make(hold, "seal", built.state, func(): return 0.5)
						XTianqiAffixRoll.set_affixes(a.equips[0], [])
					built.state.register_gear(a.equips[0])
					a.param_mark_dirty()
					a.refresh_passive()
					a.read_touch()
				if not wear.is_empty():
					var note := ""
					for l in wear:
						for x in l:
							note += "<SkillTypesDvup%s: %d%%>" % [x, roundi(float(wear[l]) * 100.0)]
					for e in a.equips:
						if e is Dictionary and not e.is_empty():
							e.note = str(e.get("note", "")) + note
							break
					a.refresh_passive()
				var logic := SoloLogic.new()
				logic.focus_aid = aid
				logic.attack_only = attack_only
				var r := _fight_d271_floor(built.state, bench_floor, "war", s0, logic)
				var by := {}
				for sid in logic.by_skill:
					by[str(sid)] = [roundi(logic.by_skill[sid]), XTianqiTierDvup.tier_of(a, sid), _label(sid)]
				rows.append({"actor": aid, "seed": sd, "old": old, "turns": int(r.turns), "focus": roundi(logic.focus_dmg), "by": by, "dvup": a.passive_cache().get("skillTypeDvup", {}), "died": logic.died, "ms": Time.get_ticks_msec() - t0})
				print("T939_SOLO ", aid, " ", sd, " ", old, " ", rows.back().focus, " ", rows.back().ms)
	XTianqiTierDvup.ENABLED = true
	_cleanup_crown(tmp_crown, prev_crown)
	if out_path != "":
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		fh.store_string(JSON.stringify(rows, " "))
		fh.close()
	print("T939_SOLO_DONE")
	get_tree().quit.call_deferred(0)


static func _label(sid: int) -> String:
	var p = JSON.parse_string(str(XDB.rec("Skills", sid).get("meta", {}).get("SkillTypes", "[]")))
	return "".join(PackedStringArray(p.map(func(x): return str(x)))) if p is Array else ""
