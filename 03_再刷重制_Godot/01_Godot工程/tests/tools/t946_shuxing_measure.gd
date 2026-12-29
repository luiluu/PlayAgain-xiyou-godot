extends "res://tests/tools/t941_gear_measure.gd"
## T946 量数（不是测试）：状态六维换算统一尺子前后。改前＝TUNE_T946 关，改后＝开；同一个人、同一场、同种子。
## 带 --out= 才量：--seed=1 --part=0..5（装备分六份）、--part=9（叠小状态）或 --part=8（129 号即兴碎拨） --out=x.json；上云端：
## 云端量数.py run tests/tools/t946_shuxing_measure.tscn --name t946 --seeds 1-3 --shards 6 --each part=0,1,2,3,4,5,9 -- --part={part}
## gear：这次百分比变了的状态挂得上的每件装备：每回合伤害、每回合挨打（守层者普攻）；伤害变了 1% 以上的再量同件中位
## stack：把小状态（食物、合剂、果汁）能叠的全叠上，每个弱者各量一遍

const ROUNDS := 30
const PARTS := 6
var rows := []


func _t946(on: bool) -> void:
	XTianqiBase.TUNE_T946 = on
	XActor.skills_touch()


## [每回合伤害, 每回合挨打]；挨打＝守层者普攻打一下（我方每下补满）
func fight(s: XState, a: XActor, k: String, seed_s: String, rounds := ROUNDS, extra := []) -> Array:
	for i in a.equips.size():
		a.equips[i] = null
	if k != "":
		var it: Dictionary = item_of(k)
		var names := a.equip_slots()
		for i in names.size():
			if int(names[i]) == int(it.etypeId):
				a.equips[i] = it
				break
	a.param_mark_dirty()
	a.refresh_passive()
	var skill: Dictionary = XDB.rec("Skills", _cast) if _cast > 0 else a.attack_skill()
	a.mastery_levels = {int(skill.id): XTianqiSkills.mastery_cap()}
	a.mastery_uses = {}
	var out := 0.0
	var took := 0.0
	for g in maxi(1, rounds / 10):
		for x in a.state_ids.duplicate():
			a.remove_state(x)
		for x in extra:
			a.add_state(x)
		var lg := XBattleLogic.new()
		lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create("0000000000%02d" % g + seed_s))
		lg._battle_start_states()
		var t = lg.enemies.filter(func(x): return not x.hidden)[0]
		for i in mini(10, rounds):
			a.hp = a.mhp
			a.mp = a.mmp
			t.hp = t.mhp
			a.cooldowns.clear()
			for r in lg.act(a, XDB.rec("Skills", _cast) if _cast > 0 else a.attack_skill(), t):
				if r is Dictionary and r.get("type") == "hit" and r.get("target") == t:
					out += maxf(0.0, float(r.get("hp", 0.0)))
			a.hp = a.mhp
			for r in lg.act(t, XDB.rec("Skills", 1), a):
				if r is Dictionary and r.get("type") == "hit" and r.get("target") == a:
					took += maxf(0.0, float(r.get("hp", 0.0)))
			if a.hp <= 0.0:
				a.recover_all()
			t.hp = t.mhp
			for r in lg.end_turn():
				if r is Dictionary and r.get("type") == "regen" and r.get("target") == t:
					out += maxf(0.0, float(r.get("hp", 0.0)))
			if not a.is_alive():
				a.recover_all()
		lg.end_battle(1)
	return [out / rounds, took / rounds]


## 百分比变了的状态挂得上的装备（备注标签、附带状态、自带技能）
func changed_gear() -> Array:
	var ids := {}
	for e in XTianqiBase.abs_data().entries:
		if e.kind != "state_shuxing" or not e.new.has("pct"):
			continue
		var v := XPower.state_params(XDB.rec("States", int(e.id)))
		for i in range(2, 8):
			if float(v[i]) == 0.0:
				continue
			_t946(false)
			var p := XTianqiBase.shuxing_pct(int(e.id), i, float(v[i]))
			_t946(true)
			if p != XTianqiBase.shuxing_pct(int(e.id), i, float(v[i])):
				ids[int(e.id)] = true
	var re := RegEx.create_from_string("<\\w*Push(?:sub)?State(\\d+)\\s*:")
	var out := []
	for db in ["Weapons", "Armors"]:
		for r in XDB.table(db):
			if not r is Dictionary or str(r.get("name", "")) == "":
				continue
			var k := "%s:%d" % ["weapon" if db == "Weapons" else "armor", int(r.id)]
			var it: Dictionary = XTianqiSkills.gear_view(XGear.template(k.get_slice(":", 0), int(r.id)))
			var hit := re.search_all(str(it.get("note", ""))).any(func(m): return ids.has(int(m.get_string(1))))
			hit = hit or it.get("traits", []).any(func(t): return int(t.code) == 32 and ids.has(int(t.dataId)))
			if hit:
				out.append(k)
	return out


func _run() -> void:
	var arg := {}
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--") and x.contains("="):
			arg[x.get_slice("=", 0)] = x.substr(x.find("=") + 1)
	if not arg.has("--out"):
		print('TEST_RESULT={"passed":1,"total":1,"note":"量数脚本，没给 --out，没有量"}')
		get_tree().quit.call_deferred(0)
		return
	var sd := "%04d" % (945 + int(arg.get("--seed", "1")))
	var part := int(arg.get("--part", "0"))
	var kit := Kit.new("t946_measure_%d_%s" % [part, sd])
	var s := Kit.new_game("jianxian", "war", int(arg.get("--orb", str(int(sd)))))  # 宝珠种子也定死：敌人的元素弱点由它掷，不定的话每次进程都不一样
	s.map_id = 4
	var a: XActor = s.actor(int(s.party[0]))
	a.keep_unequippable = true
	if part == 9:
		_stack(s, sd)
	elif part == 8:
		_riff(s, a, sd)
	else:
		_gear(s, a, sd, part)
	var f := FileAccess.open(str(arg["--out"]), FileAccess.WRITE)
	f.store_string(JSON.stringify({"rows": rows, "deck": XTianqiElements.ensure_deck(s).values().map(func(x): return [x.get("weak"), x.get("resist"), x.get("immune")]), "orb": s.orb_seed, "seed": XTianqiElements.store(s).get("seed")}))
	f.close()
	kit.teardown()
	print('TEST_RESULT={"passed":1,"total":1,"note":"量完"}')
	get_tree().quit.call_deferred(0)


func _gear(s: XState, a: XActor, sd: String, part: int) -> void:
	var pool := XTianqiGear.drop_pool()
	var memo := {}
	var list := changed_gear()
	print("LIST=", list.size())
	for n in list.size():
		if n % PARTS != part:
			continue
		var k: String = list[n]
		var me: Dictionary = item_of(k)
		_cast = CAST.get(k, 0)
		if float(me.params[2]) <= 0.0 and float(me.params[4]) > 0.0:
			_cast = 282
		var lv := maxi(1, shelf_level(k))
		a.change_level(lv)
		if memo.is_empty():  # 头一场先空跑
			fight(s, a, k, sd, 10)
			memo["x"] = 0
		var row := {"k": k, "name": me.name, "lv": lv, "seed": sd, "cast": _cast, "drop": pool.has([2 if k.begins_with("weapon") else 3, int(k.get_slice(":", 1))]),
			"dead": k.begins_with("armor") and XTianqiGear.deleted_armor(int(k.get_slice(":", 1)))}
		for on in [false, true]:
			_t946(on)
			row["on" if on else "off"] = fight(s, a, k, sd).map(func(x): return roundi(x))
		if absf(float(row.on[0]) - float(row.off[0])) > 0.01 * float(row.off[0]):
			var v := []
			for r in pool:
				var o := "%s:%d" % ["weapon" if int(r[0]) == 2 else "armor", int(r[1])]
				if o == k or not k.begins_with(o.get_slice(":", 0)):
					continue
				var it: Dictionary = item_of(o)
				if int(it.etypeId) == int(me.etypeId) and absi(shelf_level(o) - lv) <= 5 and (not k.begins_with("weapon") or int(it.wtypeId) == int(me.wtypeId)):
					v.append(o)
			while v.size() > 11:
				v = range(0, v.size(), 2).map(func(i): return v[i])
			v = v.map(func(o):
				var mk := "%s/%d/%d" % [o, lv, _cast]
				if not memo.has(mk):
					memo[mk] = fight(s, a, o, sd, 20)[0]
				return memo[mk])
			v.sort()
			row.peers = v.size()
			row.median = roundi(v[v.size() / 2]) if not v.is_empty() else 0
		rows.append(row)
		print("G946=", JSON.stringify(row))


func _stack(s: XState, sd: String) -> void:
	var small := {}
	for it in XDB.table("Items"):
		if not it is Dictionary:
			continue
		for e in it.get("effects", []):
			if int(e.code) == 21 and int(e.dataId) > 1 and not XTianqiBase.abs_entry("state_shuxing", int(e.dataId)).is_empty():
				var st := XDB.rec("States", int(e.dataId))
				if int(st.get("maxTurns", 0)) >= 100 and range(2, 8).any(func(i): return float(XPower.state_params(st)[i]) > 0.0):
					small[int(e.dataId)] = str(it.name)
	print("SMALL=", JSON.stringify(small))
	for id in s.party if OS.get_environment("T946_QUICK") == "" else []:
		var a: XActor = s.actor(int(id))
		a.keep_unequippable = true
		a.change_level(75)
		_cast = 0 if a.param(2) >= a.param(4) else 282
		var row := {"actor": int(id), "name": a.name if "name" in a else "", "seed": sd}
		for on in [false, true]:
			_t946(on)
			row["bare_on" if on else "bare_off"] = roundi(fight(s, a, "", sd)[0])
			row["on" if on else "off"] = fight(s, a, "", sd, ROUNDS, small.keys()).map(func(x): return roundi(x))
			for x in small:
				a.add_state(x)
			row["held"] = small.keys().filter(func(x): return a.state_ids.has(x)).size()
		_t946(true)
		rows.append(row)
		print("K946=", JSON.stringify(row))


## 129 号即兴碎拨（5633）：打中守层者以后，它的双攻和每下普攻打多少；跟没打的比，同一场同种子各 30 下
func _riff(s: XState, a: XActor, sd: String) -> void:
	a.change_level(75)
	for mode in ["none", "riff"]:
		var took := []
		var atk := []
		var held := 0
		var natural := 0
		for g in 30:
			var lg := XBattleLogic.new()
			lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create("0000000000%02d" % g + sd))
			lg._battle_start_states()
			var t = lg.enemies.filter(func(x): return not x.hidden)[0]
			if mode == "riff":
				lg.act(a, XDB.rec("Skills", 5633), t)
				t.hp = t.mhp
				natural += 1 if t.state_ids.has(1157) else 0
				t.add_state(1157)  # 守层者多半抗得住；这里量的是挂上以后的轻重
				t.param_mark_dirty()
			held += 1 if t.state_ids.has(1157) else 0
			atk = [t.param(2), t.param(4)]
			for k in 8:  # 不管闪避、暴击，取打中的头一下
				a.recover_all()
				var hit: Array = lg.act(t, XDB.rec("Skills", 1), a).filter(func(r): return r is Dictionary and r.get("type") == "hit" and r.get("target") == a and float(r.get("hp", 0.0)) > 0.0 and not r.get("critical", false))
				if not hit.is_empty():
					took.append(float(hit[0].hp))
					break
			lg.end_battle(1)
			a.recover_all()
		took.sort()
		rows.append({"mode": mode, "seed": sd, "atk": atk, "held": held, "natural": natural, "n": took.size(), "mean": roundi(took.reduce(func(x, y): return x + y, 0.0) / maxi(1, took.size())), "median": took[took.size() / 2] if took.size() else 0})
		print("R946=", JSON.stringify(rows[-1]))
