extends Node
## 【小A·T984】全员重量 · 组 D 台子（武器／装备／书特效超线总账，并入 T933 深渊武器 28 把＋最坏三组合＋灾厄上限前后＋小青 6126+6132）。
## 改动说明（返修 1）：
## - P1-1：修复 t928_gear_measure.gd 路径为 res://tests/tools/t928_gear_measure.gd；
## - P1-4：同时输出旧口径分母与同面板白板分母；判超线（over_line）与建议压回倍率（suggest_mult）严格按旧口径：
##         * T960/T962：dpt_book ÷ dpt_best（与同人穿同件最强打法比，含 1× 原血量生命 DoT 与防串快照，同 t960/t962_gear_measure.gd）
##         * T928/T941/T946：on_val ÷ peer_median（与同层等级差 ≤5、同栏位同类型的启封掉落池装备中位数比，同 t941/t946）
##         * w21 御风术换回其管的 4507 风旋术／10707 狂风术，w48 燃血换回 1212 炎帝→1211/1215 蓄血焰→1216 裂焱，并改用 XTianqiWeakAffix.ITEM_KEY 正确挂载；
## - P2-4：补齐深渊武器最坏三组合（默风之戾再动／升龙之怒集火／苍穹不灭双奶）、灾厄 +30% 放上限前后差值、小青同持 6126+6132。
## - 返修 2（P2-10）：默风、升龙改用炼狱档齐装，分母是同一把武器去掉特效（`same_weapon_no_effect`），超线只看特效自己；整把对白板另列 plain_ratio。
## - 返修 3：白板留等级、品质和底子，只清特效、词条、放大（P1-11，每次先拿普通武器自查）；17 层测试场清空弱抗，发牌规则照开（P1-12）；T943 改成易伤留场的量法。
## - T890 返修 1：比同类只认主攻一致的件，双数取中间两件平均，每件的数写进 peer_vals；一件都没有就标 no_peer 不出倍率。plain_ratio 是「整套附加对白板」，不是特效净增。
## 参数：
##   --suite=abyss28|t928|t941|t943|t946|t960|t962|special（逗号分隔，默认全部）
##   --seed=1 --rounds=6 --limit=0 --only=关键字（逗号分隔，仅测匹配项） --allow-pre-merge --out=<json>

const PF := preload("res://tests/virtual_player/t984_preflight.gd")
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const T928 := preload("res://tests/tools/t928_gear_measure.gd")
const K := preload("res://tests/virtual_player/k_calibrate.gd")
const CT := preload("res://tests/virtual_player/c_tier.gd")
const RF := preload("res://tests/virtual_player/real_floor.gd")
const BB := preload("res://tests/virtual_player/t867_boss_bench.gd")

const T928_LIST := ["weapon:1154", "weapon:1155", "weapon:1504", "weapon:1507", "weapon:1510", "weapon:1521", "weapon:1523", "weapon:1077", "weapon:1146"]
const T941_LIST := ["weapon:1539", "weapon:1826", "armor:4369", "armor:3681", "weapon:1847", "weapon:1504", "weapon:1760"]
const T943_LIST := [
	["weapon:1708", 2], ["armor:4321", 2], ["armor:4288", 2], ["armor:4292", 7], ["weapon:1406", 2],
	["weapon:1677", 1], ["weapon:1680", 2], ["weapon:1682", 1], ["weapon:1833", 2], ["weapon:1843", 2], ["armor:4536", 2],
]
const T946_LIST := ["weapon:2001", "weapon:1852", "armor:4320"]
## [标签键, 穿戴件, 对照件, 技能ID, 角色ID, 等级, 是否通用书, 基准线, 是否计入1x生命DoT]
const T960_LIST := [
	["w1024_s794", ["weapon:1024"], [], 794, 3, 35, true, 1.15, false],
	["a1033_s784", ["armor:1033"], [], 784, 43, 40, true, 1.15, false],
	["w673_s449", ["weapon:673"], [], 449, 3, 30, true, 1.15, false],
	["a241_s275", ["armor:241"], [], 275, 43, 30, true, 1.15, false],
	["a484_3664_483_s282", ["armor:484", "armor:3664", "armor:483"], [], 282, 43, 50, true, 1.15, false],
	["a1008_s787", ["armor:1008"], [], 787, 43, 40, true, 1.15, false],
	["w1100_s939_calamity", ["weapon:1100"], [], 939, 43, 50, true, 1.15, false],
]
const T962_LIST := [
	["a506_s459", ["weapon:7", "armor:506"], ["weapon:7"], 459, 20, 30, true, 1.15, true],
	["w196_s122", ["weapon:196"], ["weapon:11"], 122, 3, 15, true, 1.15, true],
	["a943_944_s786", ["armor:943", "armor:944"], ["armor:943"], 786, 43, 35, true, 1.15, false],
	["a488_574_s463", ["weapon:6", "armor:488", "armor:574"], ["weapon:6"], 463, 3, 30, true, 1.15, false],
	["a1008_1052_s787", ["armor:1008", "armor:1052"], [], 787, 43, 40, true, 1.15, false],
	["a1052_s787", ["armor:1052"], [], 787, 43, 40, true, 1.15, false],
	["a1002_1003_s789", ["weapon:10", "armor:1002", "armor:1003"], ["weapon:10"], 789, 20, 35, true, 1.15, false],
]

## 白板只留这两种特性：攻击属性（31）、双手占位（54）
const PLAIN_TRAITS := [31, 54]
const PLAIN_CHECK := "weapon:1246"

var suites := ["abyss28", "t928", "t941", "t943", "t946", "t960", "t962", "special"]
var seed_num := 1
var rounds := 6
var limit := 0
var only_keys := []
var allow_pre_merge := false
var out_path := ""
var _peer_memo := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--suite="):
			suites = Array(a.substr(8).split(",", false))
		elif a.begins_with("--seed="):
			seed_num = int(a.substr(7))
		elif a.begins_with("--rounds="):
			rounds = int(a.substr(9))
		elif a.begins_with("--limit="):
			limit = int(a.substr(8))
		elif a.begins_with("--only="):
			only_keys = Array(a.substr(7).split(",", false))
		elif a == "--allow-pre-merge":
			allow_pre_merge = true
		elif a.begins_with("--out="):
			out_path = a.substr(6)
	_run.call_deferred()


func _want(key: String) -> bool:
	if only_keys.is_empty():
		return true
	return only_keys.any(func(k): return key.contains(str(k)))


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
	return a


func _plain_copy(it: Dictionary) -> Dictionary:
	var p := it.duplicate(true)
	p["base"] = 0
	p["id"] = 999000 + int(it.get("id", 0)) % 90000
	# 白板＝同等级、同品质、同底子，只清特效、词条和放大（返修 3，P1-11）。等级和品质没了，八项就退回原版面板
	p["meta"] = {}
	if XTianqiGear.applies(it):
		p["meta"] = {"req_level": XTianqiGear._req_text(it), "quality": str(it.meta.quality)}
	if XTianqiGear._ov(it, "keep_params") is Array:
		p["base"] = it.get("base", it.get("id", 0))  # 巨灵大斧敏捷 −20 是底子的一部分，按底装备号认
	p["note"] = "\n".join(p.meta.keys().map(func(k): return "<%s:%s>" % [k, p.meta[k]]))
	p["traits"] = (it.get("traits", []) as Array).filter(func(t): return int(t.code) in PLAIN_TRAITS)
	p["yep"] = {}
	p.erase("customParams")
	if p.get("equipment") is Dictionary:
		p.equipment.affixes = []
		p.equipment.suits = []
	return p


## 拿来量的守层者（17 层、敌群 22 是 4 层）先把弱点、抗性、免疫清空（返修 3，P1-12；同 T943 的量法）：发牌规则开着，穿透换算、元素易伤这些照实战算，
## 只是不让某一把、某一招碰巧撞上免疫或弱点。敌群 23 本来就没有弱抗
func _neutral_foe(s: XState) -> void:
	for fl in [4, 17]:
		var deck := XTianqiElements.floor_deck(s, fl)
		for k in ["weak", "resist", "immune"]:
			deck[k].clear()


## 白板量法自查：没有特效、词条、放大的普通武器，原样和白板要一个数都不差。不对就整份报错
func _plain_check(kit: Kit) -> Dictionary:
	var s := kit.new_game("jianxian", "war", 984)
	s.map_id = 4
	XState._become_current(s)
	_neutral_foe(s)
	var a := _prep_actor(s, int(s.party[0]), 50)
	var on_v := _gear_turns_dpt(s, a, PLAIN_CHECK, 0, "0984", 20, false)
	var plain_v := _gear_turns_dpt(s, a, PLAIN_CHECK, 0, "0984", 20, true)
	return {"key": PLAIN_CHECK, "on": roundi(on_v), "plain": roundi(plain_v)}


func _equip_keys(a: XActor, keys: Array, strip_fx := false) -> void:
	for i in a.equips.size():
		a.equips[i] = null
	var slots := a.equip_slots()
	for k in keys:
		var it := T928.item_of(str(k))
		if strip_fx:
			it = _plain_copy(it)
		var placed := false
		for i in slots.size():
			if int(slots[i]) == int(it.get("etypeId", 0)) and a.equips[i] == null:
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


func _snap(a: XActor) -> Dictionary:
	return {"group": a.mastery_group.duplicate(true), "levels": a.mastery_levels.duplicate(), "uses": a.mastery_uses.duplicate(), "skills": a.skill_ids.duplicate()}


func _restore_mastery(a: XActor, snap: Dictionary) -> void:
	a.mastery_group = (snap.group as Dictionary).duplicate(true)
	a.mastery_levels = (snap.levels as Dictionary).duplicate()
	a.mastery_uses = (snap.uses as Dictionary).duplicate()


func _restore(a: XActor, snap: Dictionary, without := 0) -> void:
	a.skill_ids.assign((snap.skills as Array).filter(func(id): return id != without))
	XActor.read_touch()
	for m in a.get_meta_list():
		if str(m).begins_with("xtq_"):
			a.remove_meta(m)
	for st in a.state_ids.duplicate():
		a.remove_state(st)
	a.cooldowns.clear()
	a.warmups.clear()
	_restore_mastery(a, snap)
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()


func _seed_hex(tag_seed: int) -> String:
	return "000000000000%04d" % (absi(tag_seed) % 10000)


func _life_dot(id: int) -> bool:
	return not XTianqiBase.abs_entry("state_dot", id).is_empty() or XExtDot._reads_life(XDB.rec("States", id).get("dot", {}).get("program", {}), false)


## 开战前站到这个敌群真正在的那层那张图：守层者 22 在 4 层、17 层守层者在 17 层，23 是 5 层图里的（战斗入口.py）
func _stand(s: XState, troop: int) -> void:
	for fl in XGuardianRework.TROOPS:
		if int(XGuardianRework.TROOPS[fl]) == troop:
			RF.stand(s, int(fl))
			return
	RF.stand(s, {23: 5}[troop], {23: 10}[troop])


func _real_battle(s: XState, troop_id: int, seed_s: String) -> XBattleLogic:
	XEnemy.measure_hp_mult = 1.0
	var lg := XBattleLogic.new()
	_stand(s, troop_id)
	RF.arm(s)
	lg.setup(troop_id, s, XBattleRandom.create(seed_s))
	RF.guard(lg, s)
	for e in lg.enemies:
		e.param_mark_dirty()
		e.param_refresh()
	return lg


func _turn_dots(lg: XBattleLogic, real: XBattleLogic, a: XActor) -> float:
	var sum := 0.0
	var logs := lg.end_turn()
	var keep := XEnemy.measure_hp_mult
	XEnemy.measure_hp_mult = 1.0
	for e in real.enemies:
		e.param_mark_dirty()
		e.param_refresh()
	for r in logs:
		if not r is Dictionary or str(r.get("type", "")) != "regen" or not r.has("state") or not r.get("target") is XEnemy:
			continue
		var id := int(r.state)
		var idx := lg.enemies.find(r.target)
		var tick := XExtDot.expected_tick(real, a, real.enemies[idx], id) if (_life_dot(id) and idx >= 0 and idx < real.enemies.size()) else maxf(0.0, float(r.hp))
		sum += tick
	XEnemy.measure_hp_mult = keep
	return sum


func _hit_sum(logs: Array, a: XActor) -> float:
	var sum := 0.0
	for r in logs:
		if r is Dictionary and r.get("type") == "hit" and not is_same(r.get("target"), a):
			sum += maxf(0.0, float(r.get("hp", 0.0)))
	return sum


## T941 / T946 装备旧口径：每 10 回合一局（重挂开场状态、毒从零叠）、固定满级熟练度、普攻或 282 魔攻招＋回合末 DoT
func _gear_turns_dpt(s: XState, a: XActor, key: String, cast_sid: int, sd_s: String, n_rounds: int, strip_fx := false, elem := -1) -> float:
	_equip_keys(a, [key], strip_fx)
	var nuke: Dictionary = XDB.rec("Skills", cast_sid) if cast_sid > 0 else {}
	if elem >= 0:
		nuke = nuke.duplicate(true)
		nuke.damage.elementId = elem
	var skill: Dictionary = nuke if cast_sid > 0 else a.attack_skill()
	a.mastery_levels = {int(skill.id): XTianqiSkills.mastery_cap()}
	a.mastery_uses = {}
	var hit := 0.0
	var dot := 0.0
	var groups := maxi(1, n_rounds / 10)
	XEnemy.measure_hp_mult = 1.0
	for g in groups:
		for x in a.state_ids.duplicate():
			a.remove_state(x)
		var lg := XBattleLogic.new()
		_stand(s, int(XGuardianRework.TROOPS[17]))
		RF.arm(s)
		lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create("0000000000%02d" % g + sd_s))
		RF.guard(lg, s)
		lg._battle_start_states()
		var t = lg.enemies.filter(func(x): return not x.hidden)[0]
		if elem >= 0:
			t.added_params[7] = -1e9  # T943：敌人幸运压到最低，写着必挂的真的必挂
		for i in mini(10, n_rounds):
			lg.turn = i + 1  # 不走整套回合开场，回合号要自己推：一直停在 0，默风每一下都算静默（减半），「每回合一次」的深渊特效都不触发（返修 3）
			a.hp = a.mhp
			a.mp = a.mmp
			t.hp = t.mhp
			a.cooldowns.clear()
			var use: Dictionary = nuke if cast_sid > 0 else a.attack_skill()
			for r in lg.act(a, use, t):
				if r is Dictionary and r.get("type") == "hit" and r.get("target") == t:
					hit += maxf(0.0, float(r.get("hp", 0.0)))
			t.hp = t.mhp
			for r in lg.end_turn():
				if r is Dictionary and r.get("type") == "regen" and r.get("target") == t:
					dot += maxf(0.0, float(r.get("hp", 0.0)))
		lg.end_battle(1)
	return (hit + dot) / float(maxi(1, groups * mini(10, n_rounds)))


## T960 / T962 旧口径：6 回合每回合均伤（mode=="book" 优先放该招冷却期普攻；mode=="best" 用 XSmartAI 选同人穿同件最强打法）
func _book_dpt(s: XState, a: XActor, snap: Dictionary, sid: int, troop_id: int, sd_s: String, mode: String, is_book: bool, include_dot: bool, n_rounds: int) -> Dictionary:
	_restore(a, snap, sid if mode == "best" and is_book else 0)
	var real := _real_battle(s, troop_id, sd_s) if include_dot else null
	XEnemy.measure_hp_mult = 1000.0
	var lg := XBattleLogic.new()
	_stand(s, troop_id)
	RF.arm(s)
	lg.setup(troop_id, s, XBattleRandom.create(sd_s))
	RF.guard(lg, s)
	lg._battle_start_states()
	var alive_e: Array = lg.enemies.filter(func(x): return not x.hidden)
	for e in alive_e:
		e.param_mark_dirty()
		e.param_refresh()
		e.hp = e.mhp
		e.eva = 0.0
		e.cnt = 0.0
	a.tp = 50
	var total_dmg := 0.0
	var used_names := {}
	for rd in n_rounds:
		lg.turn = rd + 1  # 同 _gear_turns_dpt：回合号自己推，元素效果的冷却才会到期（返修 4）
		if real != null:
			real.turn = lg.turn
		_restore_mastery(a, snap)
		a.hp = a.mhp
		for e in alive_e:
			if e.is_state_affected(1):
				e.remove_state(1)
			e.hp = e.mhp
		var sk: Dictionary
		var t = alive_e[0]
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
		total_dmg += _hit_sum(lg.act(a, sk, t), a)
		if include_dot:
			total_dmg += _turn_dots(lg, real, a)
		else:
			lg.end_turn()
	lg.end_battle(1)
	XEnemy.measure_hp_mult = 1.0
	return {"dpt": total_dmg / float(maxi(1, n_rounds)), "used": used_names}


func _cast_avg(s: XState, a: XActor, snap: Dictionary, sid: int, troop_id: int, sd_s: String, include_dot: bool, samples := 12) -> float:
	_restore(a, snap)
	var real := _real_battle(s, troop_id, sd_s) if include_dot else null
	XEnemy.measure_hp_mult = 1000.0
	var lg := XBattleLogic.new()
	_stand(s, troop_id)
	RF.arm(s)
	lg.setup(troop_id, s, XBattleRandom.create(sd_s))
	RF.guard(lg, s)
	var alive_e: Array = lg.enemies.filter(func(x): return not x.hidden)
	for e in alive_e:
		e.eva = 0.0
		e.cnt = 0.0
		e.hp = e.mhp
	var sk := XDB.rec("Skills", sid)
	var sum := 0.0
	for i in samples:
		lg.turn = i + 1  # 每一下当一个新回合（返修 4）
		if real != null:
			real.turn = lg.turn
		_restore(a, snap)
		a.tp = 100
		for e in alive_e:
			for est in e.state_ids.duplicate():
				e.remove_state(est)
			e.hp = e.mhp
		sum += _hit_sum(lg.act(a, sk, alive_e[0]), a)
		if include_dot:
			sum += _turn_dots(lg, real, a)
	lg.end_battle(1)
	XEnemy.measure_hp_mult = 1.0
	return sum / float(maxi(1, samples))


func _row(suite_name: String, key: String, on_v: float, off_v: float, cap_line: float, denom_mode: String, plain_on := -1.0, plain_off := -1.0, extra := {}) -> Dictionary:
	var ratio := snappedf(on_v / maxf(1.0, off_v), 0.001)
	var over := ratio > cap_line + 0.0005  # 倍率留三位；正好压在线上（1.150）不因浮点尾差算超线
	var suggest := snappedf(cap_line / maxf(0.001, ratio), 0.001) if over else 1.0
	var r := {
		"suite": suite_name, "key": key, "seed": seed_num,
		"denom_mode": denom_mode,
		"on_val": roundi(on_v), "off_val": roundi(off_v),
		"ratio": ratio, "cap_line": cap_line, "over_line": over, "suggest_mult": suggest,
		"aborted": "", "err": "",
	}
	if plain_on >= 0.0 and plain_off > 0.0:
		r["plain_on"] = roundi(plain_on)
		r["plain_off"] = roundi(plain_off)
		r["plain_ratio"] = snappedf(plain_on / maxf(1.0, plain_off), 0.001)
	for k in extra:
		r[k] = extra[k]
	return r.merged(RF.row())


func _slice(arr: Array) -> Array:
	return arr.slice(0, limit) if limit > 0 and arr.size() > limit else arr


## 主加哪种攻击：atk 物攻｜mat 魔攻｜both 两样一样多｜none 都没有。按战斗里真正吃到的八项判（精铸旧兵、七印这些原版八项不作数）
func _main_atk(it: Dictionary) -> String:
	var p := XTianqiGear.effective_params(it)
	var atk := float(p[2])
	var mat := float(p[4])
	if atk <= 0.0 and mat <= 0.0:
		return "none"
	return "both" if is_equal_approx(atk, mat) else ("atk" if atk > mat else "mat")


## 同类＝同栏位、武器同种类、等级差 5 以内、主攻一致（T890 返修 1：以前物攻、魔攻、双攻混在一起，法系武器的分母被压低）。
## 返回 {件: 每回合伤害}，一件都没有就是空表
func _peer_vals(s: XState, a: XActor, k: String, lv: int, cast_sid: int, sd_s: String) -> Dictionary:
	var me := T928.item_of(k)
	var main := _main_atk(me)
	var pool := XTianqiGear.drop_pool()
	var peers_of := []
	for r in pool:
		var o := "%s:%d" % ["weapon" if int(r[0]) == 2 else "armor", int(r[1])]
		if o == k or not k.begins_with(o.get_slice(":", 0)):
			continue
		var it := T928.item_of(o)
		if int(it.etypeId) == int(me.etypeId) and absi(T928.shelf_level(o) - lv) <= 5 and (not k.begins_with("weapon") or int(it.wtypeId) == int(me.wtypeId)) and _main_atk(it) == main:
			peers_of.append(o)
	while peers_of.size() > 11:
		peers_of = range(0, peers_of.size(), 2).map(func(i): return peers_of[i])
	var vals := {}
	for o in peers_of:
		var mk := "%s/%d/%d/%s" % [o, lv, cast_sid, sd_s]
		if not _peer_memo.has(mk):
			_peer_memo[mk] = _gear_turns_dpt(s, a, o, cast_sid, sd_s, 20, false)
		vals[o] = roundi(float(_peer_memo[mk]))
	return vals


## 比同类的一行：分母＝同类中位（双数件取中间两件的平均），每件的数都写进行里；没有同类就不出倍率，标 no_peer
func _peer_row(suite_name: String, key: String, on_v: float, plain_v: float, cap_line: float, vals: Dictionary, extra: Dictionary) -> Dictionary:
	var v := vals.values()
	v.sort()
	var n := v.size()
	var med := (float(v[(n - 1) / 2]) + float(v[n / 2])) / 2.0 if n > 0 else 0.0
	var r := _row(suite_name, key, on_v, med, cap_line, "peer_median" if n > 0 else "no_peer", on_v, plain_v,
		extra.merged({"peers": n, "peer_vals": vals, "main": _main_atk(T928.item_of(key))}))
	r["off_val"] = med
	if n == 0:
		r.merge({"off_val": null, "ratio": null, "over_line": false, "suggest_mult": 1.0}, true)
	return r


func _run_abyss28(kit: Kit) -> Array:
	var out := []
	var aw = JSON.parse_string(FileAccess.get_file_as_string("res://modes/xiyou/tianqi_data/abyss_weapons.json"))
	var weapons: Array = _slice(aw.get("weapons", [])) if aw is Dictionary else []
	var sd_s := "%04d" % (932 + seed_num)
	for w in weapons:
		var wid := int(w.get("id", 0))
		var key := "weapon:%d" % wid
		if not _want(key):
			continue
		var s := kit.new_game("jianxian", "war", 933 + seed_num)
		s.map_id = 4
		XState._become_current(s)
		_neutral_foe(s)
		var a := _prep_actor(s, int(s.party[0]), 75)
		var is_mat := _main_atk(T928.item_of(key)) == "mat"
		var cast_sid := 282 if is_mat else 0
		if is_mat and not a.skill_ids.has(282):
			a.learn_skill(282)
		var on_v := _gear_turns_dpt(s, a, key, cast_sid, sd_s, maxi(20, rounds * 3), false)
		var plain_v := _gear_turns_dpt(s, a, key, cast_sid, sd_s, maxi(20, rounds * 3), true)
		out.append(_peer_row("abyss28", key, on_v, plain_v, 1.05, _peer_vals(s, a, key, 75, cast_sid, sd_s), {"weapon_id": wid, "mat_mode": is_mat}))
	return out


## T928 / T941 / T946：旧口径（同层同类启封掉落池中位数）＋新口径白板双出（P1-4）
func _run_gear_peer_list(kit: Kit, suite_name: String, keys: Array, cap_line: float, seed_base: int) -> Array:
	var out := []
	var sd_s := "%04d" % (seed_base + seed_num)
	var s := kit.new_game("jianxian", "war", seed_base + seed_num)
	s.map_id = 4
	XState._become_current(s)
	_neutral_foe(s)
	var a := _prep_actor(s, int(s.party[0]), 40)
	for key in _slice(keys):
		if not _want(str(key)):
			continue
		var lv := maxi(1, T928.shelf_level(str(key)))
		a.change_level(lv)
		var cast_sid := 282 if _main_atk(T928.item_of(str(key))) == "mat" else 0
		if cast_sid > 0 and not a.skill_ids.has(cast_sid):
			a.learn_skill(cast_sid)
		var on_v := _gear_turns_dpt(s, a, str(key), cast_sid, sd_s, 30, false)
		var plain_v := _gear_turns_dpt(s, a, str(key), cast_sid, sd_s, 30, true)
		out.append(_peer_row(suite_name, str(key), on_v, plain_v, cap_line, _peer_vals(s, a, str(key), lv, cast_sid, sd_s), {"lv": lv}))
	return out


## 我方挂到敌人身上的元素易伤接上／不接（返修 3：原来每次出手前都把敌人状态清掉、改了元素的招也没用上，11 件全量成 1.0）。
## 照 T943 的量法：每局 10 回合一直放该系单体招，挂上的易伤留着吃
func _run_t943(kit: Kit) -> Array:
	var out := []
	var sd_s := "%04d" % (942 + seed_num)
	for item in _slice(T943_LIST):
		var key: String = item[0]
		if not _want(key):
			continue
		var elem := int(item[1])
		var s := kit.new_game("jianxian", "war", 943 + seed_num)
		s.map_id = 4
		XState._become_current(s)
		_neutral_foe(s)
		var a := _prep_actor(s, int(s.party[0]), maxi(40, T928.shelf_level(key)))
		if not a.skill_ids.has(282):
			a.learn_skill(282)
		XTianqiElements.FOE_STATE_ELEM = false
		var off_v := _gear_turns_dpt(s, a, key, 282, sd_s, 20, false, elem)
		XTianqiElements.FOE_STATE_ELEM = true
		var on_v := _gear_turns_dpt(s, a, key, 282, sd_s, 20, false, elem)
		out.append(_row("t943", key, on_v, off_v, 1.15, "t943_switch", on_v, off_v, {"element": elem}))
	return out


## T960 / T962：旧口径（dpt_book ÷ dpt_best 同人最强打法）＋新口径（cast_on ÷ cast_off）双出（P1-4）
func _run_book_cases(kit: Kit, suite_name: String, list: Array, seed_base: int) -> Array:
	var out := []
	var sd_s := "000000000000%04d" % (seed_base + seed_num)
	for c in _slice(list):
		var key: String = c[0]
		if not _want(key):
			continue
		var on_gear: Array = c[1]
		var off_gear: Array = c[2]
		var sid := int(c[3])
		var aid := int(c[4])
		var lv := int(c[5])
		var is_book := bool(c[6])
		var cap_line := float(c[7])
		var include_dot := bool(c[8])
		var s := kit.new_game("jianxian", "war", seed_base)
		s.map_id = 4
		XState._become_current(s)
		_neutral_foe(s)
		var a := _prep_actor(s, aid, lv)
		if not a.skill_ids.has(sid):
			a.learn_skill(sid)
		var snap := _snap(a)
		for troop_pair in [["1foe", 22, 1], ["3foe", 23, 3]]:
			var suf: String = troop_pair[0]
			var tid := int(troop_pair[1])
			var foes := int(troop_pair[2])
			_equip_keys(a, on_gear)
			var d_book := _book_dpt(s, a, snap, sid, tid, sd_s, "book", is_book, include_dot, rounds)
			var d_best := _book_dpt(s, a, snap, sid, tid, sd_s, "best", is_book, include_dot, rounds)
			var c_on := _cast_avg(s, a, snap, sid, tid, sd_s, include_dot, 12)
			_equip_keys(a, off_gear)
			var c_off := _cast_avg(s, a, snap, sid, tid, sd_s, include_dot, 12)
			out.append(_row(suite_name, "%s_%s" % [key, suf], float(d_book.dpt), float(d_best.dpt), cap_line, "vs_best_dpt", c_on, c_off, {
				"skill": sid, "actor": aid, "foes": foes, "best_skills": d_best.used, "book_skills": d_book.used,
			}))
	return out


## 21 玛莎御风术（4507 风旋术／10707 狂风术）与 48 莉娜燃血（1212 炎帝→1211/1215 蓄血焰→1216 裂焱）
func _run_weak_affix_special(kit: Kit) -> Array:
	var out := []
	var sd_s := "000000000000%04d" % (910 + seed_num)
	# 1) w21 玛莎御风术：戴 vs 不戴（XTianqiWeakAffix.ITEM_KEY），实打她管的 4507 风旋术（1敌）与 10707 狂风术（若存在）
	if _want("w21_yufeng"):
		var s := kit.new_game("jianxian", "war", 910 + seed_num)
		s.map_id = 4
		XState._become_current(s)
		_neutral_foe(s)
		var a := _prep_actor(s, 21, 75)
		# 配标准 75 级武器＋敏捷向常规防具以复现玛莎高敏捷/魔攻差距
		var w_it := T928.item_of("weapon:11")
		a.equips[0] = w_it
		for sid in [4507, 10707]:
			if not XDB.rec("Skills", sid).is_empty() and not a.skill_ids.has(sid):
				a.learn_skill(sid)
		var target_sid := 4507
		var snap := _snap(a)
		w_it.erase(XTianqiWeakAffix.ITEM_KEY)
		a.param_mark_dirty()
		a.refresh_passive()
		var off_v := _cast_avg(s, a, snap, target_sid, 22, sd_s, false, 16)
		w_it[XTianqiWeakAffix.ITEM_KEY] = {"key": "w21"}
		a.param_mark_dirty()
		a.refresh_passive()
		var on_v := _cast_avg(s, a, snap, target_sid, 22, sd_s, false, 16)
		out.append(_row("special", "w21_yufeng", on_v, off_v, 1.15, "weak_affix_skill", on_v, off_v, {"actor": 21, "affix": "w21", "skill": target_sid, "agi": roundi(a.param(6)), "mat": roundi(a.param(4))}))

	# 2) w48 莉娜燃血：固定放 1212 炎帝 → 1211 光击阵 → 1215 野火 → 1216 裂焱（4 回合完整燃血循环 × 2 轮），戴 vs 不戴
	if _want("w48_ranxue"):
		var s := kit.new_game("jianxian", "war", 910 + seed_num)
		s.map_id = 4
		XState._become_current(s)
		_neutral_foe(s)
		var a := _prep_actor(s, 48, 75)
		var w_it := T928.item_of("weapon:11")
		a.equips[0] = w_it
		for sid in [1212, 1211, 1215, 1216]:
			if not a.skill_ids.has(sid):
				a.learn_skill(sid)
		var snap := _snap(a)
		var seq := [1212, 1211, 1215, 1216, 1212, 1211, 1215, 1216]
		var pair := {}
		var detonated := 0
		for on in [false, true]:
			if on:
				w_it[XTianqiWeakAffix.ITEM_KEY] = {"key": "w48"}
			else:
				w_it.erase(XTianqiWeakAffix.ITEM_KEY)
			_restore(a, snap)
			XEnemy.measure_hp_mult = 1000.0
			var lg := XBattleLogic.new()
			_stand(s, 22)
			RF.arm(s)
			lg.setup(22, s, XBattleRandom.create(sd_s))
			RF.guard(lg, s)
			lg._battle_start_states()
			var t = lg.enemies.filter(func(x): return not x.hidden)[0]
			t.eva = 0.0
			t.cnt = 0.0
			var total := 0.0
			for sid in seq:
				lg.turn += 1
				a.hp = a.mhp
				a.mp = a.mmp
				a.tp = 100.0
				a.cooldowns.clear()
				t.hp = t.mhp
				var logs := lg.act(a, XDB.rec("Skills", sid), t)
				total += _hit_sum(logs, a)
				if on:
					for r in logs:
						if r is Dictionary and str(r.get("type", "")) == "battle_text" and str(r.get("text", "")).contains("引爆"):
							detonated += 1
				lg.end_turn()
			lg.end_battle(1)
			XEnemy.measure_hp_mult = 1.0
			pair[on] = total / float(seq.size())
		var err_s := "" if detonated > 0 else "w48_no_detonate"
		out.append(_row("special", "w48_ranxue", float(pair[true]), float(pair[false]), 1.15, "weak_affix_cycle", float(pair[true]), float(pair[false]), {"actor": 48, "affix": "w48", "detonated": detonated, "err": err_s}))
	return out


## 深渊最坏组合的队伍：炼狱档 C 模板、31 层等级、配齐装（同 B 组首领台）。超强者上场上限 2 个，队伍里多了会被清走，所以这里核一遍
func _abyss_team(field: Array, roles: Array, wid: int, arm: String, sd: int) -> XState:
	var crown := OS.get_cache_dir().path_join("t984_d_crown_%d.json" % OS.get_process_id())
	XDemonCrown.path_override = crown
	var bb = BB.new()
	bb._reset_crown_file(crown)
	var s: XState = bb._build_state("C", "lianyu", {"field": field, "roles": roles, "helper": 6}, 31, bb.floor_level_cap(31), "war", sd).state
	bb._cleanup_crown(crown, "")
	bb.free()
	XState._become_current(s)
	_neutral_foe(s)
	var a := s.actor(int(field[0]))
	a.keep_unequippable = true
	var it := T928.item_of("weapon:%d" % wid)
	a.equips[0] = _plain_copy(it) if arm == "plain" else it
	for m in s.members():
		m.param_mark_dirty()
		m.refresh_passive()
		m.recover_all()
	return s


## 三种拿法各跑一遍：off＝同一把、底子和普通加成都在，只把特效那一栏清空（只改本进程内存）；on＝原样；plain＝整把对白板（只供参考，不判线）
func _abyss_arms(wid: int, fn: Callable) -> Dictionary:
	var row: Dictionary = XTianqiAbyssWeapons.row(wid)
	var saved: Dictionary = row.effect
	var res := {}
	for arm in ["off", "on", "plain"]:
		row.effect = saved if arm == "on" else {}
		res[arm] = fn.call(arm)
	row.effect = saved
	return res


func _abyss_foe(s: XState, sd: int) -> XBattleLogic:
	XEnemy.measure_hp_mult = 1000.0
	var lg := XBattleLogic.new()
	_stand(s, 22)
	RF.arm(s)
	lg.setup(22, s, XBattleRandom.create(XRandomStream.hex64(sd)))
	RF.guard(lg, s)
	lg._battle_start_states()
	for e in lg.enemies:
		e.param_mark_dirty()
		e.param_refresh()
		e.hp = e.mhp
	return lg


## 默风之戾：每回合换着放本人最疼的两招，三缕就多动一次；冷却、消耗不拦（只会更有利）。12 回合，设计上限每 3 回合 1 次。
## 另跑一遍「每回合硬多动 3 次」（代替再动词条堆满），只验积风还是每回合只认首次出手，不进倍率
func _abyss_mofeng() -> Dictionary:
	var aid := 3
	var sd := 20261229 + seed_num
	var turns := 12
	var ranked := []
	var trig := {}
	var one := func(arm: String, extra := 0) -> float:
		var s := _abyss_team([aid, 102, 13, 120], ["输出", "坦克", "辅助", "辅助"], 1870, arm, sd)
		var a: XActor = s.actor(aid)
		if ranked.is_empty():
			var snap := _snap(a)
			for sk in a.skills():
				if XSmartAI.for_opponent(sk) and int(sk.get("damage", {}).get("type", 0)) in [1, 5] and XBattleLogic.wtype_ok(a, sk):
					ranked.append([_cast_avg(s, a, snap, int(sk.id), 22, XRandomStream.hex64(sd), false, 4), int(sk.id), XTianqiSkillCategory.tier_of(a, int(sk.id)) == "tianji"])
			ranked.sort_custom(func(x, y): return x[0] > y[0])
			s = _abyss_team([aid, 102, 13, 120], ["输出", "坦克", "辅助", "辅助"], 1870, arm, sd)
			a = s.actor(aid)
		var lg := _abyss_foe(s, sd)
		var t = lg.enemies.filter(func(x): return not x.hidden)[0]
		var total := 0.0
		var n_trig := 0
		for rd in turns:
			for m in lg.actors:
				m.hp = m.mhp
				m.mp = m.mmp
				m.tp = 100.0
				m.cooldowns.clear()
				m.warmups.clear()
			t.hp = t.mhp
			lg.start_turn()
			var nth := 0
			for _st in 40:
				var u = lg.next_subject()
				if u == null:
					break
				if not is_same(u, a):
					if u is XActor:
						lg.act(u, XDB.rec("Skills", 2), u)
					continue
				var un: Dictionary = XTianqiAbyssWeapons._unit(XTianqiAbyssWeapons._st(lg), a)
				var hush := int(un.silent_turn) == int(lg.turn)
				if hush:
					n_trig += 1
				var usable: Array = ranked.filter(func(r): return not hush or not bool(r[2]))
				var pick: Array = usable[0] if hush or nth > 0 else usable[rd % mini(2, usable.size())]
				total += _hit_sum(lg.act(a, XDB.rec("Skills", int(pick[1])), t), a)
				if not hush:
					nth += 1
					if nth <= extra:
						lg.current_order.push_front(a)
			lg.end_turn()
		lg.end_battle(1)
		XEnemy.measure_hp_mult = 1.0
		trig["%s%d" % [arm, extra]] = n_trig
		return total / float(turns)
	var res := _abyss_arms(1870, func(arm): return one.call(arm))
	one.call("on", 3)
	var err := ""
	if ranked.size() < 2:
		err = "mofeng_skills:%d" % ranked.size()
	elif int(trig.on0) == 0:
		err = "mofeng_no_trigger"
	elif maxi(int(trig.on0), int(trig.on3)) > turns / 3:
		err = "mofeng_over_limit:%d:%d" % [int(trig.on0), int(trig.on3)]
	return _row("special", "abyss_w3_mofeng", float(res.on), float(res.off), 1.25, "same_weapon_no_effect", float(res.on), float(res.plain), {
		"weapon_id": 1870, "actor": aid, "skills": ranked.slice(0, 2).map(func(r): return int(r[1])), "triggers": int(trig.on0), "triggers_extra3": int(trig.on3), "turns": turns, "err": err})


## 升龙之怒：弱者 9 罗琳拿弓，两名超强者（炼狱上限）168、171 加强者 170 全打同一个目标。只算她自己打的加龙咬补的
func _abyss_dragon() -> Dictionary:
	var ids := [9, 168, 171, 170]
	var sd := 20261229 + seed_num
	var turns := 8
	var info := {}
	var res := _abyss_arms(1860, func(arm: String) -> float:
		var s := _abyss_team(ids, ["输出", "输出", "输出", "输出"], 1860, arm, sd)
		var lg := _abyss_foe(s, sd)
		var a: XActor = s.actor(9)
		var t = lg.enemies.filter(func(x): return not x.hidden)[0]
		var own := 0.0
		var bite := 0.0
		var mates := 0.0
		var base := 0.0  # 龙咬封顶认的底数：她本回合对这个目标的直接伤害
		var worst := 0.0  # 逐回合：龙咬 ÷ 底数，封顶 20% 验这个。T1005 之后龙咬不再二次吃交锋加伤，不许再除掉那一层
		var clash_max := 1.0
		var on_field: Array = lg.actors.map(func(m): return int(m.actor_id))
		for _rd in turns:
			for m in lg.actors:
				m.hp = m.mhp
				m.mp = m.mmp
				m.tp = 100.0
			t.hp = t.mhp
			lg.start_turn()
			for _st in 40:
				var u = lg.next_subject()
				if u == null:
					break
				if not u is XActor:
					continue
				var pick: Array = lg.decide(u) if not lg.brand_forced(u).is_empty() else lg.auto_battle_action(u)
				var sk = pick[0]
				if not sk is Dictionary or not XSmartAI.for_opponent(sk):
					sk = u.attack_skill()
				var h := _hit_sum(lg.act(u, sk, t), u)
				if is_same(u, a):
					own += h
			var dealt: Dictionary = XTianqiAbyssWeapons._st(lg).get("dealt", {}).get(t, {})
			for x in dealt:
				if is_same(x, a):
					base += float(dealt[x])
				else:
					mates += float(dealt[x])
			clash_max = maxf(clash_max, XTianqiWarAlien.clash_mult(lg))
			var bite_before := bite
			for r in lg.end_turn():
				if r is Dictionary and str(r.get("type", "")) == "hit" and r.get("target") is XEnemy and is_same(r.get("user", a), a):
					bite += maxf(0.0, float(r.get("hp", 0.0)))
			worst = maxf(worst, (bite - bite_before) / maxf(1.0, float(dealt.get(a, 0.0))))
		lg.end_battle(1)
		XEnemy.measure_hp_mult = 1.0
		info[arm] = {"own": own, "bite": bite, "mates": mates, "base": base, "worst": worst, "clash": clash_max, "field": on_field}
		return (own + bite) / float(turns))
	var on: Dictionary = info.on
	var bite_pct := snappedf(float(on.bite) / maxf(1.0, float(on.own)), 0.001)
	var bite_of_base := snappedf(float(on.bite) / maxf(1.0, float(on.base)), 0.001)
	var err := ""
	if on.field != ids:
		err = "dragon_field:%s" % "-".join(on.field.map(func(x): return str(x)))
	elif float(on.bite) <= 0.0:
		err = "dragon_no_bite"
	elif float(on.worst) > 0.2005:
		err = "dragon_over_limit:%s" % str(snappedf(float(on.worst), 0.001))
	return _row("special", "abyss_w3_dragon_bite", float(res.on), float(res.off), 1.25, "same_weapon_no_effect", float(res.on), float(res.plain), {
		"weapon_id": 1860, "bite_to_self_ratio": bite_pct, "bite_of_cap_base": bite_of_base, "bite_worst": snappedf(float(on.worst), 0.001), "clash_max": snappedf(float(on.clash), 0.01), "bite_off": roundi(float(info.off.bite)),
		"mates_to_self_ratio": snappedf(float(on.mates) / maxf(1.0, float(on.own)), 0.01), "field": on.field, "err": err})


## P2-4 补漏：深渊武器最坏三组合（默风之戾／升龙之怒／苍穹不灭）＋灾厄上限前后差值＋小青双持 6126+6132
func _run_p2_4_extras(kit: Kit) -> Array:
	var out := []
	var sd_s := "000000000000%04d" % (984 + seed_num)

	# 1)、2) 默风之戾、升龙之怒：炼狱档配齐装，和「同一把去掉特效」比
	if _want("abyss_w3_mofeng"):
		out.append(_abyss_mofeng())
	if _want("abyss_w3_dragon_bite"):
		out.append(_abyss_dragon())

	# 3) 深渊武器最坏组合 C：苍穹不灭（weapon:1867），双奶（120 希格雯＋100 奶妈）同持，反复致命伤验全队护佑免死总次数 ≤ 2、单人 ≤ 1
	if _want("abyss_w3_aegis"):
		var s := kit.new_game("jianxian", "war", 933 + seed_num)
		s.map_id = 4
		XState._become_current(s)
		var team_ids := [1, 120, 100, 13]
		for tid in team_ids:
			if not s.actors.has(tid):
				XTianqi._joining = true
				s.add_actor(tid)
				XTianqi._joining = false
			var m := s.actor(tid)
			m.keep_unequippable = true
			m.change_level(75)
			m.equips[0] = T928.item_of("weapon:1862")
		s.battle_slots.assign(team_ids)
		s.party.assign(team_ids)
		s.actor(120).equips[0] = T928.item_of("weapon:1867")
		s.actor(100).equips[0] = T928.item_of("weapon:1867")
		for tid in team_ids:
			s.actor(tid).param_mark_dirty()
			s.actor(tid).refresh_passive()
			s.actor(tid).recover_all()
		var lg := XBattleLogic.new()
		_stand(s, 22)
		RF.arm(s)
		lg.setup(22, s, XBattleRandom.create(sd_s))
		RF.guard(lg, s)
		lg._battle_start_states()
		var foe = lg.enemies.filter(func(x): return not x.hidden)[0]
		# 寻找两位治疗的治疗技能（scope 7/8/11 且 damage.type == 3）
		var heal_sk := {}
		for hid in [120, 100]:
			var h := s.actor(hid)
			for sk in h.skills():
				if int(sk.get("damage", {}).get("type", 0)) == 3 and int(sk.get("scope", 0)) in [7, 8]:
					heal_sk[hid] = sk
					break
		var lethal_sk: Dictionary = XDB.rec("Skills", 1).duplicate(true)
		lethal_sk["hitType"] = 0
		lethal_sk["successRate"] = 100
		foe.add_param(2, 5e6 - float(foe.param(2)))
		foe.param_mark_dirty()
		foe.param_refresh()
		var aegis_saves := 0
		var saves_by_actor := {}
		for tid in [1, 13, 120, 100]:
			var tgt: XActor = s.actor(tid)
			for _attempt in 2:
				if not tgt.is_alive():
					break
				lg.turn += 1
				for hid in [120, 100]:
					var h := s.actor(hid)
					if h.is_alive() and heal_sk.has(hid):
						h.mp = h.mmp
						h.cooldowns.clear()
						lg.act(h, heal_sk[hid], tgt)
				var hp_before := float(tgt.hp)
				tgt.eva = 0.0
				tgt.cnt = 0.0
				lg.act(foe, lethal_sk, tgt)
				if tgt.is_alive() and hp_before > 0.0:
					aegis_saves += 1
					saves_by_actor[str(tid)] = int(saves_by_actor.get(str(tid), 0)) + 1
		lg.end_battle(1)
		var max_per_actor := 0
		for v in saves_by_actor.values():
			max_per_actor = maxi(max_per_actor, int(v))
		var cap_ok := aegis_saves <= 2 and max_per_actor <= 1
		var err_s := "" if cap_ok else "aegis_cap_exceeded:total=%d:max=%d" % [aegis_saves, max_per_actor]
		out.append(_row("special", "abyss_w3_aegis", float(aegis_saves), 2.0, 1.0, "aegis_cap_limit", float(aegis_saves), 2.0, {"weapon_id": 1867, "aegis_saves": aegis_saves, "max_per_actor": max_per_actor, "saves_by_actor": saves_by_actor, "err": err_s}))

	# 4) 灾厄 +30% 放在上限前后差值（T960 P3-1：tianqi_general_books.gd:276）
	if _want("calamity_cap"):
		var s := kit.new_game("jianxian", "war", 960 + seed_num)
		s.map_id = 4
		XState._become_current(s)
		_neutral_foe(s)
		var a := _prep_actor(s, 43, 50)
		if not a.skill_ids.has(939):
			a.learn_skill(939)
		_equip_keys(a, ["weapon:1100"])
		var snap := _snap(a)
		var sp939 := XTianqiGeneralBooks.spec(939)
		var d939: Dictionary = sp939.get("damage", {})
		var coef939 := float(d939.get("coef_pct", 0.0)) / 100.0 if d939.has("coef_pct") else float(d939.get("coef", 0.0))
		var hit_cap := XTianqiBase.single_hit_cap(a)
		var eff_raw := coef939 * (XTianqiSkills.hit_weight(d939) if hit_cap > 0.0 else 1.0)
		var cap_lim := hit_cap * XTianqiSkills.cap_hits(d939)
		# 若 +30% 挪到 single_hit_cap 之前：再放那一次的增幅变为 min(eff_raw * 1.3, cap_lim) / min(eff_raw, cap_lim)
		var after_mult := 1.3
		var before_mult := (minf(eff_raw * 1.3, cap_lim) / maxf(0.001, minf(eff_raw, cap_lim))) if cap_lim > 0.0 else 1.3
		for troop_pair in [["1foe", 22, 1], ["3foe", 23, 3]]:
			var tid := int(troop_pair[1])
			var after_v := _cast_avg(s, a, snap, 939, tid, sd_s, false, 12)
			# 实测 1×（无灾厄再放）vs 有灾厄（1 + after_mult）：推算再放单份在上限前后的实际整次伤害差
			_equip_keys(a, [])
			var base_v := _cast_avg(s, a, snap, 939, tid, sd_s, false, 12)
			_equip_keys(a, ["weapon:1100"])
			# 现状整次 = 首放 + 再放(×1.3)；挪到上限前整次 = 首放 + 再放(×before_mult)
			var recast_after := maxf(0.0, after_v - base_v)
			var before_v := base_v + recast_after * (before_mult / after_mult)
			out.append(_row("special", "calamity_cap_%s" % troop_pair[0], after_v, before_v, 1.15, "after_vs_before_cap", after_v, base_v, {
				"skill": 939, "foes": int(troop_pair[2]), "eff_raw": snappedf(eff_raw, 0.01), "cap_lim": snappedf(cap_lim, 0.01),
				"after_mult": after_mult, "before_mult": snappedf(before_mult, 0.001), "cap_diff_pct": snappedf((after_v - before_v) / maxf(1.0, before_v) * 100.0, 0.1),
			}))

	# 5) 小青双持 6126 + 6132（T962 交付单第四节）
	if _want("xiaoqing_6126"):
		var s := kit.new_game("jianxian", "war", 962 + seed_num)
		s.map_id = 4
		XState._become_current(s)
		_neutral_foe(s)
		var a := _prep_actor(s, 58, 75)
		if not a.skill_ids.has(6126):
			a.learn_skill(6126)
		if not a.skill_ids.has(6132):
			a.learn_skill(6132)
		var snap_both := _snap(a)
		a.forget_skill(6132)
		var snap_only := _snap(a)
		for troop_pair in [["1foe", 22, 1], ["3foe", 23, 3]]:
			var tid := int(troop_pair[1])
			var d_book := _book_dpt(s, a, snap_both, 6126, tid, sd_s, "book", true, false, rounds)
			var d_best := _book_dpt(s, a, snap_both, 6126, tid, sd_s, "best", true, false, rounds)
			var c_both := _cast_avg(s, a, snap_both, 6126, tid, sd_s, false, 12)
			var c_only := _cast_avg(s, a, snap_only, 6126, tid, sd_s, false, 12)
			out.append(_row("special", "xiaoqing_6126_%s" % troop_pair[0], float(d_book.dpt), float(d_best.dpt), 1.15, "vs_best_dpt", c_both, c_only, {
				"actor": 58, "skill": 6126, "passive": 6132, "foes": int(troop_pair[2]),
				"best_skills": d_best.used, "book_skills": d_book.used,
			}))
	return out


func _run_special(kit: Kit) -> Array:
	var out := []
	var sd_s := "000000000000%04d" % (956 + seed_num)
	# 1) 红色小药丸（S5094 弯道超车 IV / S5098 遥遥领先 IV 满阶对比）
	for pair in [["pill_wandao_iv", 5094], ["pill_yaoyao_iv", 5098]]:
		if not _want(str(pair[0])):
			continue
		var s := kit.new_game("jianxian", "war", 956 + seed_num)
		s.map_id = 4
		XState._become_current(s)
		_neutral_foe(s)
		var a := _prep_actor(s, 3, 60)
		var snap0 := _snap(a)
		var off_v := _cast_avg(s, a, snap0, int(a.attack_skill().get("id", 1)), int(XGuardianRework.TROOPS[17]), sd_s, false, 16)
		a.learn_skill(int(pair[1]))
		a.param_mark_dirty()
		a.refresh_passive()
		var snap1 := _snap(a)
		var on_v := _cast_avg(s, a, snap1, int(a.attack_skill().get("id", 1)), int(XGuardianRework.TROOPS[17]), sd_s, false, 16)
		out.append(_row("special", str(pair[0]), on_v, off_v, 1.15, "pill_on_vs_off", on_v, off_v, {"skill": int(pair[1])}))
	# 2) 3684 井中月(挂550混乱剑气) / 1888 蛊毒风暴(挂181蛊毒) 原血量实打每回合真数 vs 自身最强打法
	for pair2 in [["skill_3684_dot", 3684], ["skill_1888_dot", 1888]]:
		if not _want(str(pair2[0])):
			continue
		var s := kit.new_game("jianxian", "war", 946 + seed_num)
		s.map_id = 4
		XState._become_current(s)
		_neutral_foe(s)
		var a := _prep_actor(s, 1, 75)
		var sid := int(pair2[1])
		a.learn_skill(sid)
		var snap := _snap(a)
		var d_book := _book_dpt(s, a, snap, sid, int(XGuardianRework.TROOPS[17]), sd_s, "book", true, true, 4)
		var d_best := _book_dpt(s, a, snap, sid, int(XGuardianRework.TROOPS[17]), sd_s, "best", true, true, 4)
		out.append(_row("special", str(pair2[0]), float(d_book.dpt), float(d_best.dpt), 1.15, "vs_best_dpt", float(d_book.dpt), float(d_best.dpt), {"skill": sid}))
	# 3) w21 御风术、w48 燃血（各自管的招）
	out.append_array(_run_weak_affix_special(kit))
	# 4) P2-4 补漏：深渊最坏三组合＋灾厄上限前后＋小青双持
	out.append_array(_run_p2_4_extras(kit))
	return out


func _run() -> void:
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	RF.goods = false
	RF.neutral = true
	XTianqiSegAlien.ENABLED = RF.legacy   # 装备对照拿守层者当中性靶（弱抗免也清空了），不带异化的机制、减伤；自检按「不该有异化」核
	var kit := Kit.new("t984_d_%d" % OS.get_process_id())
	var probe_s := kit.new_game()
	XState._become_current(probe_s)
	var pf := PF.enforce(probe_s, allow_pre_merge, "group_d")
	if not bool(pf.ok) and not allow_pre_merge:
		if out_path != "":
			var dir := out_path.get_base_dir()
			if dir != "":
				DirAccess.make_dir_recursive_absolute(dir)
			var fh := FileAccess.open(out_path, FileAccess.WRITE)
			if fh != null:
				fh.store_string(JSON.stringify({"group": "D", "suites": suites, "preflight": pf, "rows": [], "err": "preflight_failed"}, " "))
				fh.close()
		kit.teardown()
		get_tree().quit.call_deferred(2)
		return

	var rows := []
	var check := {}
	var doc_err := ""
	if ["abyss28", "t928", "t941", "t946"].any(func(x): return suites.has(x)):
		check = _plain_check(kit)
		if int(check.on) != int(check.plain) or int(check.on) <= 0:
			doc_err = "plain_check:%d:%d" % [int(check.on), int(check.plain)]
			push_error("T984_D_PLAIN: 白板对自己不是 1：%s" % JSON.stringify(check))
	if suites.has("abyss28"):
		rows.append_array(_run_abyss28(kit))
	if suites.has("t928"):
		rows.append_array(_run_gear_peer_list(kit, "t928", T928_LIST, 1.15, 927))
	if suites.has("t941"):
		rows.append_array(_run_gear_peer_list(kit, "t941", T941_LIST, 1.15, 940))
	if suites.has("t943"):
		rows.append_array(_run_t943(kit))
	if suites.has("t946"):
		rows.append_array(_run_gear_peer_list(kit, "t946", T946_LIST, 1.15, 945))
	if suites.has("t960"):
		rows.append_array(_run_book_cases(kit, "t960", T960_LIST, 960))
	if suites.has("t962"):
		rows.append_array(_run_book_cases(kit, "t962", T962_LIST, 962))
	if suites.has("special"):
		rows.append_array(_run_special(kit))
	kit.teardown()
	if out_path != "":
		var dir := out_path.get_base_dir()
		if dir != "":
			DirAccess.make_dir_recursive_absolute(dir)
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		if fh != null:
			fh.store_string(JSON.stringify({"group": "D", "suites": suites, "seed": seed_num, "preflight": pf, "pre_merge_missing": pf.get("missing", []), "plain_check": check, "err": doc_err, "rows": rows}, " "))
			fh.close()
	print("T984_D_DONE|seed=%d|rows=%d" % [seed_num, rows.size()])
	get_tree().quit.call_deferred(0)
