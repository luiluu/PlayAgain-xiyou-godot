extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【cc·T858 F4】弱者专属词条量数台：本人戴着词条、条目打开、三名队友照常出手、敌人会还手，同一种子只切「戴／不戴」。
## 旧台（t773／t687）只有本人一个、敌人攻击压到 1，引导、还手、守护、传球这类词条在那里量不出来。不是专项（不在 tests/ 顶层），单独跑：
##   占槽.py -- 07_开发环境/godot --headless --audio-driver Dummy --path 01_Godot工程 res://tests/virtual_player/t858_weak_bench.tscn -- \
##     --keys=w42,w86 --scene=dummy|boss [--seeds=1,…,10] [--diff=jiusi] [--floor=N] [--turns=12] [--mates=13,127,96] [--helper=71] [--selfcheck] [--out=<json>]
## 木桩场（dummy，缺省 31 层）：--foes 只普通敌人（缺省 2），每回合补满、防御钉住，攻击照原样，会还手；我方每回合补满生命（倒下的扶起来），量满 12 回合。
## 守层者场（boss，缺省 28 层）：真打，不补血、照跑敌群事件，打到分出胜负或 --max-turns 回合。
## 木桩单只（--foes=1）是 F3 的定数口径；玛莎的「戴」按敏捷配装、「不戴」按魔攻配装。
## 每行：本人伤害、全队伤害（含敌人回合里的还手）每回合，戴÷不戴，逐种子和中位；另报本人还手和派生多出的扣血次数：靠还手、追打的条目这里是 0 就等于没触发，不能拿来定数。
## --selfcheck：另打一遍「戴着但总开关关掉」，必须和不戴逐点相同。
## 出手用虚拟玩家出手层（有人倒下先复活）；档、装备照 t438 的 B 模板（同 T850 守层者台）。
const WA := preload("res://modes/xiyou/core/tianqi_weak_affix.gd")
const CT := preload("res://tests/virtual_player/c_tier.gd")
var keys: Array = []
var scene := "dummy"
var diff := "jiusi"
var floor_no := 0
var turns := 12
var foes := 2
var mates: Array = [13, 127, 96]
var helper := 71
var selfcheck := false
var force_cast := 0  # --cast=技能号：戴、不戴都让本人能放就放这一招
var sets: Array = []  # 临时改表里的数试算：--set=invite.owe_pct:0（只对正在量的那条里有的格子生效）


class BenchLogic extends VPLogic:
	var dmg := {}       # 角色号 → 打掉敌人的血
	var kinds := {}     # 本人每种出手扣了几次血（root／follow／recast／counter／derived）
	var by_kind := {}   # 本人每种出手打掉的血（拆出超在哪一块）
	var casts := {}     # 本人每招出手几次（技能号 → 次数），解释戴上以后出手换没换
	var guard_rolls: Array = []  # 原生护短掷过的骰（查「不戴」那遍护短出没出）
	var force_cast := 0  # 本人能放就放这一招（量「平时出手表不选它」的词条，如飞雷神）
	var full_mp := false  # 本人每次出手前魔法补满：两遍装备不同时，有的装备挨打扣魔法，会把某一遍饿成普攻
	var focus := 0
	var _in := 0        # 几个扣血入口会互相套，只算最外层

	func _note(u, t, before: float) -> void:
		if _in == 0 and t is XEnemy and u is XActor:
			var id := int(u.actor_id)
			var lost := maxf(0.0, before - float(t.hp))
			dmg[id] = float(dmg.get(id, 0.0)) + lost
			if id == focus:
				var k: String = WA.kind(self)
				by_kind[k] = float(by_kind.get(k, 0.0)) + lost

	func _float(tag := "") -> float:
		var v: float = super(tag)
		if tag == "tianqi_skill_guard":
			guard_rolls.append(snappedf(v, 0.001))
		return v

	func decide(b: XBattler) -> Array:
		if full_mp and b is XActor and int(b.actor_id) == focus:
			b.mp = b.mmp
		var cmd: Array = super(b)
		if force_cast > 0 and b is XActor and int(b.actor_id) == focus and b.skill_ids.has(force_cast):
			var sk := XDB.rec("Skills", force_cast)
			if can_use(b, sk):
				return [sk, null]
		return cmd

	func act(u: XBattler, skill, target) -> Array:
		if u is XActor and int(u.actor_id) == focus and skill is Dictionary:
			var id := str(int(skill.get("id", 0)))
			casts[id] = int(casts.get(id, 0)) + 1
		return super(u, skill, target)

	func _execute_hp_damage(u: XBattler, t: XBattler, value: float, drain: bool) -> float:
		var before := float(t.hp)
		_in += 1
		var res := super(u, t, value, drain)
		_in -= 1
		if t is XEnemy and u is XActor and int(u.actor_id) == focus:
			var k: String = WA.kind(self)
			kinds[k] = int(kinds.get(k, 0)) + 1
		_note(u, t, before)
		return res

	func gain_hp(b: XBattler, amount: float) -> void:
		var before := float(b.hp)
		_in += 1
		super(b, amount)
		_in -= 1
		_note(XImportedBalance.acting_battler(), b, before)

	func sequence_gain(t: XBattler, kind: String, value: float, subject: XBattler = null, resources: XResourceContext = null) -> float:
		var before := float(t.hp)
		_in += 1
		var res := super(t, kind, value, subject, resources)
		_in -= 1
		if kind == "HP":
			_note(subject, t, before)
		return res


func _ready() -> void:
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "t858_weak_bench"):
		return
	seeds = range(1, 11)
	var ints := func(x): return int(x)
	for a in OS.get_cmdline_user_args():
		var v: String = a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--keys": keys = Array(v.split(","))
			"--scene": scene = v
			"--seeds": seeds = Array(v.split(",")).map(ints)
			"--diff": diff = v
			"--floor": floor_no = int(v)
			"--turns": turns = int(v)
			"--max-turns": max_turns = int(v)
			"--foes": foes = int(v)
			"--mates": mates = Array(v.split(",")).map(ints)
			"--set": sets = Array(v.split(","))
			"--cast": force_cast = int(v)
			"--full-mp": full_mp = true
			"--helper": helper = int(v)
			"--selfcheck": selfcheck = true
			"--out": out_path = v
	if floor_no == 0:
		floor_no = 28 if scene == "boss" else 31
	_run.call_deferred()


## 一场。arm：off 不戴、on 戴着、dead 戴着但总开关关掉
func _arm(key: String, arm: String, sd: int) -> Dictionary:
	var row: Dictionary = WA.data().entries[key]
	var aid := int(row.actor)
	var full := 20261222 + floor_no * 100 + sd
	WA.test_entries.clear()
	WA.ENABLED = true
	var team: Array = [aid] + mates
	bench_key = key
	dress_key = key if arm != "off" else ""
	var s: XState = _build_state("B", diff, {"field": team, "roles": ["输出", "坦克", "辅助", "辅助"], "helper": helper}, floor_no, 75, "war", full).state
	dress_key = ""
	var a: XActor = s.actor(aid)
	if arm != "off":
		if not (a.equips[0] is Dictionary):
			return {"error": "主手是空的，戴不上"}
		a.equips[0][WA.ITEM_KEY] = {"key": key}
		var e := row.duplicate(true)
		e.enabled = true
		for x in sets:
			var path: String = x.get_slice(":", 0)
			var box = e.get(path.get_slice(".", 0))
			if box is Dictionary and box.has(path.get_slice(".", 1)):
				box[path.get_slice(".", 1)] = int(x.get_slice(":", 1))
			if path.get_slice_count(".") == 3:  # T871：proj.4507.mult_pct 这类三层的，没有就补上
				e[path.get_slice(".", 0)][path.get_slice(".", 1)][path.get_slice(".", 2)] = int(x.get_slice(":", 1))
		WA.test_entries[key] = e
		WA.ENABLED = arm != "dead"
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	var params := [2, 3, 4, 5, 6, 7].map(func(i): return a.param(i))  # 攻、防、魔攻、魔防、敏、运：看配装对不对路
	var cnt0 := snappedf(a.xparam(6), 0.001)  # 开场的原生反击率
	var lg := BenchLogic.new()
	lg.focus = aid
	lg.force_cast = force_cast
	lg.full_mp = full_mp
	var r := {}
	if scene == "boss":
		r = _fight_d271_floor(s, floor_no, "war", full, lg)
	else:
		r = _dummy(s, lg, full)
	if r.has("error"):
		return r
	var n := maxf(1.0, float(r.turns))
	var all := 0.0
	for x in lg.dmg.values():
		all += float(x)
	WA.test_entries.clear()
	WA.ENABLED = true
	return {"own": float(lg.dmg.get(aid, 0.0)) / n, "team": all / n, "turns": int(r.turns), "won": bool(r.get("won", false)), "falls": int(r.get("falls_total", 0)), "kinds": lg.kinds, "casts": lg.casts, "by_kind": lg.by_kind, "guard_rolls": lg.guard_rolls, "cnt": cnt0, "foe": lg.enemies.map(func(e): return [e.enemy_id, e.param(2), e.param(6)]), "params": params, "weapon": [str(a.equips[0].get("name", "")), int(a.equips[0].get("wtypeId", 0))] if a.equips[0] is Dictionary else [], "killed": int(r.get("killed", 0))}


## 戴「属性换读」类词条（玛莎御风术）时按词条配装：挑装备那一刻把被换的招当成读新属性，装完马上还原。不戴照旧按魔攻配
var dress_key := ""
var full_mp := false
var bench_key := ""  # 正在量的那条，戴不戴都设


## 词条里点名的招要什么武器类型（克洛什绿矢要弓、张三丰太极拳要拳爪）。配装按分数挑，挑到别的类型招就放不出来、整场普攻，量出来的比值是虚的
func _need_wtypes(row: Dictionary) -> Array:
	var ids: Array = row.get("proj", {}).keys()
	for box in row.values():
		if box is Dictionary and box.has("cast"):
			ids.append(box.cast)
	var out := []
	for id in ids:
		var sk := XDB.rec("Skills", int(id))
		for k in ["requiredWtypeId1", "requiredWtypeId2"]:
			if int(sk.get(k, 0)) > 0 and not out.has(int(sk[k])):
				out.append(int(sk[k]))
	return out


## 主手类型不对就换：同一池子（先 65～75 级 5～6 品，没有再放宽）里分最高的那把，词条照同一个随机流掷
func _fix_weapon(s: XState, a: XActor, role: String, need: Array, lv: int, rng: RandomNumberGenerator) -> void:
	if need.is_empty() or (a.equips[0] is Dictionary and need.has(int(a.equips[0].get("wtypeId", 0)))):
		return
	var w := K.main_weights(a)
	for band in [[65, 5], [40, 3], [1, 1]]:
		var best := {}
		var top := -1.0
		for row in _db_items(1):
			if int(row.req) < band[0] or int(row.req) > mini(75, lv) or int(row.grade) < band[1] or int(row.grade) > 6 or not need.has(int(row.rec.get("wtypeId", 0))):
				continue
			var item := XGear.template("weapon", int(row.rec.id))
			if not a.can_equip(item) or not XTianqiGear.applies(item):
				continue
			var sc := _role_gear_score(XTianqiGear.effective_params(item), role, w, 1) + float(row.req) * 2.0 + float(row.grade) * 50.0
			if sc > top:
				top = sc
				best = item
		if not best.is_empty():
			best["instanceId"] = "t858_fix_%d" % int(a.actor_id)
			XTianqiAffixRoll.apply(best, s, func(): return rng.randf())
			a.equips[0] = best
			return


func _equip_actor(s: XState, a: XActor, tpl: String, d: String, role: String, f: int, lv: int, rng: RandomNumberGenerator, qstream: XRandomStream, preferred_weapon := "") -> Array:
	var kept := {}
	var row: Dictionary = WA.data().entries.get(dress_key, {})
	if int(row.get("actor", 0)) == int(a.actor_id):
		for sid in row.get("proj", {}):
			var swap: Dictionary = row.proj[sid].get("stat_swap", {})
			var dmg: Dictionary = XTianqiSkills.spec(int(sid)).get("damage", {})
			if swap.is_empty() or dmg.is_empty():
				continue
			kept[sid] = dmg.stats
			var st := {}
			for k in dmg.stats:
				st[swap.get(k, k)] = dmg.stats[k]
			dmg.stats = st
	var out: Array = super(s, a, tpl, d, role, f, lv, rng, qstream, preferred_weapon)
	for sid in kept:
		XTianqiSkills.spec(int(sid)).damage.stats = kept[sid]
	var me: Dictionary = WA.data().entries.get(bench_key, {})
	if int(me.get("actor", 0)) == int(a.actor_id):
		_fix_weapon(s, a, role, _need_wtypes(me), lv, rng)
	return out


## 木桩照本层守层者的攻击、敏捷、幸运出手。原木桩是一级小怪（物攻十几），大半打空、打中也是 0 伤害，靠挨打触发的原生机制全出不来
func _arm_foe(d: XEnemy) -> void:
	if not GUARDIAN.has(floor_no) and not XGuardianRework.TROOPS.has(floor_no):
		return
	var troop := int(GUARDIAN[floor_no]) if GUARDIAN.has(floor_no) else int(XGuardianRework.TROOPS[floor_no])
	var g := XEnemy.new().setup(int(XDB.rec("Troops", troop).members[0].enemyId), d.difficulty_id, 100.0)
	g.param_refresh()
	for i in [2, 4, 6, 7]:
		d.add_param(i, maxf(0.0, float(g.param(i)) - float(d.param(i))))
	d.param_mark_dirty()
	d.param_refresh()


func _dummy(s: XState, lg: BenchLogic, sd: int) -> Dictionary:
	seed(sd + 55555)
	lg.setup(CT.dummy_troop(foes), s, XBattleRandom.create(str(s.random_master)))
	lg.auto = true
	var ds: Array = lg.alive(lg.enemies).slice(0, foes)
	if ds.size() != foes:
		return {"error": "木桩只有 %d 只" % ds.size()}
	for e in lg.enemies:
		if not ds.has(e):
			e.hp = 0.0
			e.add_state(1)
	for d in ds:
		d._rates = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
		d.param_mark_dirty()
		d.refresh_passive()
		d.add_param(0, 1.0e10)
		_arm_foe(d)
		d.param_mark_dirty()
	var falls := 0
	var killed := 0  # 一回合里就被打倒的木桩（伤害会被剩余生命截断，出现就不能用）
	var done := 0
	for _r in turns:
		for d in ds:
			K._pin_def(d)
			d.hp = d.mhp
		for a in lg.actors:
			if a.is_dead():
				falls += 1
				a.remove_state(1)
			a.hp = a.mhp
		lg.start_turn()
		lg.take_turn_start_logs()
		for _i in 80:
			var u = lg.next_subject()
			if u == null:
				break
			if u is XEnemy:
				for a in lg.actors:
					a.shield = 0.0  # 木桩场不留护盾：伤害全被吸掉的话原生护短出不来，「不戴」那遍会偏低（守层者场照真实情况留着）
			var cmd := lg.decide(u)
			lg.act(u, cmd[0], cmd[1])
			if lg.is_over():
				break
		if lg.is_over():
			return {"error": "第 %d 回合就分了胜负（木桩血 %s）" % [done + 1, ds.map(func(d): return d.hp)]}
		killed += ds.filter(func(d): return d.is_dead() or d.hp <= 0.0).size()
		lg.end_turn()
		done += 1
	lg.end_battle(0)
	return {"turns": done, "falls_total": falls, "killed": killed}


static func _bare(r: Dictionary) -> Dictionary:
	var x := r.duplicate()
	x.erase("kinds")
	x.erase("casts")
	x.erase("by_kind")
	x.erase("foe")
	x.erase("cnt")
	x.erase("guard_rolls")
	return x


static func _mid(v: Array) -> float:
	var x := v.duplicate()
	x.sort()
	return (float(x[(x.size() - 1) / 2]) + float(x[x.size() / 2])) / 2.0 if not x.is_empty() else 0.0


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t858_bench_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	CT.JOIN_ALL = true
	var crown := OS.get_cache_dir().path_join("t858_crown_%d.json" % OS.get_process_id())
	var prev := XDemonCrown.path_override
	XDemonCrown.path_override = crown
	var bad := 0
	var out := []
	for key in keys:
		if not WA.data().entries.has(key):
			print("T858_BAD|%s|表里没有这一条" % key)
			bad += 1
			continue
		# 热身一场，不计数：进程里头一场各处缓存是冷的，随机取数次序和后面不一样（F3：同种子「戴但总开关关」和「不戴」对不上就是这个）
		var full_turns := [turns, max_turns]
		turns = mini(turns, 3)
		max_turns = mini(max_turns, 3)
		_reset_crown_file(crown)
		_arm(key, "off", int(seeds[0]))
		turns = full_turns[0]
		max_turns = full_turns[1]
		var rows := []
		for sd in seeds:
			var one := {"seed": sd}
			for arm in ["off", "on"] + (["dead"] if selfcheck else []):
				_reset_crown_file(crown)
				one[arm] = _arm(key, arm, sd)
				if one[arm].has("error"):
					print("T858_BAD|%s|种子 %d %s|%s" % [key, sd, arm, one[arm].error])
					bad += 1
			if int(one.off.get("killed", 0)) + int(one.on.get("killed", 0)) > 0:
				print("T858_BAD|%s|种子 %d 木桩在回合里被打倒，伤害被截断" % [key, sd])
				bad += 1
			if one.off.has("error") or one.on.has("error"):
				continue
			if selfcheck:
				one.dead.erase("casts")
				one.dead.erase("by_kind")
				one.dead.erase("foe")
				one.dead.erase("cnt")
				one.dead.erase("guard_rolls")
				one.dead.erase("kinds")  # 总开关关掉就不分出手种类，只比伤害、回合、倒下
			if selfcheck and JSON.stringify(one.dead) != JSON.stringify(_bare(one.off)):
				print("T858_BAD|%s|种子 %d 总开关关掉仍和不戴不同|%s|%s" % [key, sd, one.dead, one.off])
				bad += 1
			rows.append(one)
			print("T858_ROW|%s|%s" % [key, JSON.stringify(one)])
		if rows.is_empty():
			continue
		var ratio := func(k: String): return rows.map(func(r): return snappedf(float(r.on[k]) / maxf(1.0, float(r.off[k])), 0.001))
		var own: Array = ratio.call("own")
		var team: Array = ratio.call("team")
		var fired := 0
		for r in rows:
			for k in [WA.COUNTER, WA.DERIVED]:
				fired += int(r.on.kinds.get(k, 0)) - int(r.off.kinds.get(k, 0))
		var turn_of := func(arm: String): return "/".join(rows.map(func(r): return str(r[arm].turns) + ("胜" if r[arm].won else "")))
		print("T858|%s|%s|%s|%s %d层|本人 中位=%.3f %s|全队 中位=%.3f %s|多出的还手和派生段数=%d|回合 戴=%s 不戴=%s" % [scene, key, WA.data().entries[key].name, diff, floor_no,
			_mid(own), str(own), _mid(team), str(team), fired, turn_of.call("on"), turn_of.call("off")])
		out.append({"key": key, "scene": scene, "diff": diff, "floor": floor_no, "own_mid": _mid(own), "team_mid": _mid(team), "rows": rows})
	_cleanup_crown(crown, prev)
	if out_path != "":
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		if fh != null:
			fh.store_string(JSON.stringify(out, " "))
			fh.close()
	print("T858_BENCH_DONE bad=%d" % bad)
	get_tree().quit.call_deferred(1 if bad > 0 else 0)
