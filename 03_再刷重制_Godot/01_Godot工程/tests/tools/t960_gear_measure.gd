extends Node
## 【小A·T960·未经审查】启封 16 件装备配技能书量数脚本（不是专项测试；无 XIYOU_MEASURE 直接退出 0）。
## 口径：
## - 4 段和 2 段的件（1574、484、1033、673、1024）排最前面，逐件量全部 15 件生效件＋2 组核心叠戴；
## - 单敌（Troop 22）和 3 敌（Troop 23）各 3 种子（0961, 0962, 0963）；
## - 每种子报两套数：
##   1) cast_on ÷ cast_off：戴这件 vs 脱下这件，单次施放该招的均伤（20 次平均，含暴击与浮动）；
##   2) dpt_book ÷ dpt_best：穿这件用该招（冷却期普攻）6 回合每回合均伤 vs 同人穿这件用自身技能组由 XSmartAI 选的最强打法 6 回合每回合均伤。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const T928 := preload("res://tests/tools/t928_gear_measure.gd")

const SEEDS := ["0961", "0962", "0963"]
const CAST_SAMPLES := 16
const ROUNDS := 6

## [标签, 穿戴装备组, 脱下对照装备组, 技能ID, 角色ID, 等级, 是否通用书(对比平时打法时移出)]
const CASES := [
	["armor:1574 破军长靴(破军枪法+4段)", ["armor:1574"], [], 957, 3, 50, true],
	["armor:484 波纹之靴(奥术波动+4段)", ["armor:484"], [], 282, 43, 35, true],
	["armor:1033 炽烈之魂长袍(炽烈火柱+2段)", ["armor:1033"], [], 784, 43, 40, true],
	["weapon:673 冲阵长枪(冲锋+2段)", ["weapon:673"], [], 449, 3, 30, true],
	["weapon:673 冲阵长枪(沙和尚·流沙冲锋+2段)", ["weapon:673"], [], 1108, 39, 30, false],
	["weapon:673 冲阵长枪(张飞·狂怒冲锋+2段)", ["weapon:673"], [], 321, 15, 30, false],
	["weapon:1024 大骑士长枪(无畏冲锋+2段)", ["weapon:1024"], [], 794, 3, 35, true],
	["weapon:1024 大骑士长枪(沙和尚·流沙冲锋+2段)", ["weapon:1024"], [], 1108, 39, 35, false],
	["weapon:1024 大骑士长枪(张飞·狂怒冲锋+2段)", ["weapon:1024"], [], 321, 15, 35, false],
	["armor:241 罗伊火焰手套(炎柱术+2段)", ["armor:241"], [], 275, 43, 30, true],
	["armor:3664 小龙人(奥术波动+2段)", ["armor:3664"], [], 282, 43, 50, true],
	["weapon:1100 灾厄(坍缩黑洞再放+30%)", ["weapon:1100"], [], 939, 43, 50, true],
	["armor:483 波动长袍(奥术波动再放1次)", ["armor:483"], [], 282, 43, 30, true],
	["armor:491 影子兜帽(影杀+1段且暴击+50%)", ["armor:491"], [], 448, 3, 30, true],
	["armor:480 游侠将军护手(钉刺射击+1段)", ["armor:480"], [], 117, 3, 30, true],
	["armor:480 游侠将军护手(后跳射击+1段)", ["armor:480"], [], 453, 3, 30, true],
	["armor:574 斗魂护胸(碎骨腿+1段)", ["armor:574"], [], 452, 3, 30, true],
	["armor:1008 疾风束带(肆虐之风+1段)", ["armor:1008"], [], 787, 43, 40, true],
	["armor:1086 重力之拳(配引力法杖·重力投杀+1段)", ["weapon:1061", "armor:1086"], ["weapon:1061"], 871, 43, 45, false],
	["armor:1566 霜魂头冠(星辰碎冰+1段)", ["armor:1566"], [], 949, 43, 45, true],
	["【叠戴】484+3664+483(奥术波动14段)", ["armor:484", "armor:3664", "armor:483"], [], 282, 43, 50, true],
	["【叠戴】673+1024双持(张飞·狂怒冲锋10段)", ["weapon:673", "weapon:1024"], [], 321, 15, 35, false],
]


func _ready() -> void:
	_run.call_deferred()


func _equip(a: XActor, keys: Array) -> void:
	for i in a.equips.size():
		a.equips[i] = null
	var slots := a.equip_slots()
	for k in keys:
		var it := T928.item_of(str(k))
		var placed := false
		for i in slots.size():
			if int(slots[i]) == int(it.etypeId) and a.equips[i] == null:
				a.equips[i] = it
				placed = true
				break
		if not placed:
			for i in slots.size():
				if a.equips[i] == null:
					a.equips[i] = it
					break
	a.param_mark_dirty()
	a.refresh_passive()


func _prep_actor(s: XState, actor_id: int, lv: int) -> XActor:
	if not s.actors.has(actor_id):
		XTianqi._joining = true
		s.add_actor(actor_id)
		XTianqi._joining = false
	s.battle_slots = [actor_id]
	s.party = [actor_id]
	var a: XActor = s.actor(actor_id)
	a.keep_unequippable = true
	a.change_level(lv)
	a.mastery_levels.clear()
	a.mastery_uses.clear()
	return a


func _setup_battle(s: XState, troop_id: int, seed_s: String) -> XBattleLogic:
	XEnemy.measure_hp_mult = 1000.0
	var lg := XBattleLogic.new()
	lg.setup(troop_id, s, XBattleRandom.create("000000000000" + seed_s))
	for e in lg.enemies:
		e.param_mark_dirty()
		e.hp = e.mhp
		e.eva = 0.0
		e.cnt = 0.0
	return lg


func _measure_cast(s: XState, a: XActor, sid: int, troop_id: int, seed_s: String) -> Dictionary:
	var lg := _setup_battle(s, troop_id, seed_s)
	var sum := 0.0
	var hits := 0
	var sk := XDB.rec("Skills", sid)
	for _i in range(CAST_SAMPLES):
		a.recover_all()
		a.hp = a.mhp
		a.mp = a.mmp
		a.tp = 100
		a.cooldowns.clear()
		for st in a.state_ids.duplicate():
			a.remove_state(st)
		for e in lg.enemies:
			e.hp = e.mhp
		var t = lg.enemies.filter(func(x): return not x.hidden and x.is_alive())[0]
		for r in lg.act(a, sk, t):
			if r is Dictionary and r.get("type") == "hit" and not is_same(r.get("target"), a):
				sum += maxf(0.0, float(r.get("hp", 0.0)))
				hits += 1
	lg.end_battle(1)
	return {"avg": sum / float(CAST_SAMPLES), "hits": float(hits) / float(CAST_SAMPLES)}


## 6 回合每回合均伤：mode=="book" 优先放 sid（冷却期普攻）；mode=="best" 用 XSmartAI 从自身技能组选最强打法
func _measure_dpt(s: XState, a: XActor, sid: int, troop_id: int, seed_s: String, mode: String, is_book: bool) -> Dictionary:
	var had := a.skill_ids.has(sid)
	if mode == "book" and not had:
		a.learn_skill(sid)
	elif mode == "best" and is_book and had:
		a.forget_skill(sid)
	a.mastery_levels.clear()
	a.mastery_uses.clear()
	var lg := _setup_battle(s, troop_id, seed_s)
	lg._battle_start_states()
	a.recover_all()
	a.hp = a.mhp
	a.mp = a.mmp
	a.tp = 50
	a.cooldowns.clear()
	var total_dmg := 0.0
	var used_names := {}
	for _rd in range(ROUNDS):
		a.hp = a.mhp
		for e in lg.enemies:
			e.hp = e.mhp
		var sk: Dictionary
		var t = lg.enemies.filter(func(x): return not x.hidden and x.is_alive())[0]
		if mode == "book":
			var cand := XDB.rec("Skills", sid)
			sk = cand if lg.can_use(a, cand) else a.attack_skill()
		else:
			var pick: Dictionary = XSmartAI.choose(lg, a, false, false)
			sk = pick.get("skill", a.attack_skill())
			if pick.get("target") != null and pick.target.is_alive():
				t = pick.target
		var sn := str(sk.get("name", ""))
		used_names[sn] = int(used_names.get(sn, 0)) + 1
		for r in lg.act(a, sk, t):
			if r is Dictionary and r.get("type") == "hit" and not is_same(r.get("target"), a):
				total_dmg += maxf(0.0, float(r.get("hp", 0.0)))
		lg.end_turn()
	lg.end_battle(1)
	if not had and a.skill_ids.has(sid):
		a.forget_skill(sid)
	elif had and not a.skill_ids.has(sid):
		a.learn_skill(sid)
	return {"dpt": total_dmg / float(ROUNDS), "used": used_names}


func _run() -> void:
	if OS.get_environment("XIYOU_MEASURE") == "":
		print('TEST_RESULT={"passed":1,"total":1,"note":"量数脚本，没设 XIYOU_MEASURE，没有量"}')
		get_tree().quit.call_deferred(0)
		return
	var kit := Kit.new("t960_gear_measure")
	var s := Kit.new_game("jianxian", "war", 960)
	s.map_id = 4
	XState.current = s
	var from_idx := int(OS.get_environment("T960_FROM")) if OS.get_environment("T960_FROM").is_valid_int() else 0
	for idx in range(from_idx, CASES.size()):
		var row: Array = CASES[idx]
		var lbl: String = row[0]
		var on_eq: Array = row[1]
		var off_eq: Array = row[2]
		var sid: int = row[3]
		var aid: int = row[4]
		var lv: int = row[5]
		var is_book: bool = row[6]
		var a := _prep_actor(s, aid, lv)
		for troop_tag in [["1敌", 22], ["3敌", 23]]:
			var tname: String = troop_tag[0]
			var tid: int = troop_tag[1]
			var per_seed := []
			for sd in SEEDS:
				_equip(a, on_eq)
				var c_on := _measure_cast(s, a, sid, tid, sd)
				var d_book := _measure_dpt(s, a, sid, tid, sd, "book", is_book)
				var d_best := _measure_dpt(s, a, sid, tid, sd, "best", is_book)
				_equip(a, off_eq)
				var c_off := _measure_cast(s, a, sid, tid, sd)
				per_seed.append({
					"seed": sd,
					"on": roundi(c_on.avg),
					"off": roundi(c_off.avg),
					"hits_on": snappedf(c_on.hits, 0.01),
					"hits_off": snappedf(c_off.hits, 0.01),
					"ratio": snappedf(c_on.avg / maxf(1.0, c_off.avg), 0.01),
					"dpt_book": roundi(d_book.dpt),
					"dpt_best": roundi(d_best.dpt),
					"vs_best": snappedf(d_book.dpt / maxf(1.0, d_best.dpt), 0.01),
					"best_skills": d_best.used,
				})
			print("M960=" + JSON.stringify({"case": lbl, "actor": str(a.data().get("name", a.actor_id)), "lv": lv, "mode": tname, "seeds": per_seed}))
	XEnemy.measure_hp_mult = 1.0
	kit.teardown()
	print('TEST_RESULT={"passed":1,"total":1,"note":"量完"}')
	get_tree().quit.call_deferred(0)
