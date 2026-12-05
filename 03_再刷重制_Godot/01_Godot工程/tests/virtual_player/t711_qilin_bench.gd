extends Node
## T711：西游档 142 天海麒麟星对 122 狂刀 Boss 实战倍数（Kyo 12-05 事项 131 定锚 1.2×；口径 D272＋D306「boss 实战校，不拿木桩」）。
## 不是专项（不在 tests/ 顶层，检查.sh 不跑）；单独跑：
##   godot --headless --audio-driver Dummy --path 01_Godot工程 -s res://tests/test_main_loop.gd res://tests/virtual_player/t711_qilin_bench.tscn -- [--anchor=0|1] [--demon=290] [--cases=lv50_f19,...]
##
## 口径（照 T708 xiyou_rimuru_rework 的 Boss 主锚写法＋T709 的层／等级对应）：
## - 单人上场（首位），西游档地狱难度（开关 2494），变量 20＝层号；洪荒档另开 2483；关漩涡随机异化；种子 1/2/3。
## - 等级：50 级 F19 炎龙队长（333）、70 级 F28 镇元子（464）、80 级 F33 鸿蒙老祖（469）；洪荒 F21 六道魔君（457，55 级）、洪荒 F33（469，80 级）。
##   法宝等级＝该层法宝上限 min(99, 9＋3×层)；技能熟练 50/55 级 24、70 级 30、80 级 32（同 T709）。
## - 装备（各自专属）：狂刀＝本人法宝 4575＋专武 2019（需求 60 级，50/55 级不穿）；
##   142＝法宝「般若」49＋专武「麒麟对剑」73（同法宝等级）＋战甲「冥地麒麟」135，学神农琉璃功 10 层 10589＋10590，除魔值取 --demon（缺省 290＝该套装上限）。
## - 量法 A（主锚，纯输出）：Boss 不出手，每击后血量补满；每次行动前我方满血满蓝 TP=100；打 10 回合，取 5R 与 10R 累计伤害；
##   狂刀按 6039→6028→6026→6025→6024→6023→6022→6021 先能放的放（同 T708／T440），142 用游戏 AI（XSmartAI.choose）。
##   比值＝(5R 中位比＋10R 中位比)/2（b_med），同 T708。
## - 量法 B（胜场）：真打，Boss 正常出手、不补血，至多 30 回合，记胜负、回合、总伤、dpt（总伤/回合）。
## - 领袖技：--lead=1 开战前跑 XPartySkills.finish（142 首位时全队爆伤 +25%、全属性 +5%）；缺省两种都量。

const CASES := {
	"lv50_f19": [50, 19, 333, false, 24],
	"lv70_f28": [70, 28, 464, false, 30],
	"lv80_f33": [80, 33, 469, false, 32],
	"hh_f21": [55, 21, 457, true, 24],
	"hh_f33": [80, 33, 469, true, 32],
}
const SEEDS := [1, 2, 3]
const KD_SKILLS := [6039, 6028, 6026, 6025, 6024, 6023, 6022, 6021]

var case_keys: Array = CASES.keys()
var demon := 290
var leads: Array = [false, true]
var do_real := true
var do_anchor := true
var pick := "best"   # best＝狂刀挑预估伤害最高的招、142 人→地→天轮转；t708＝狂刀按 KD_SKILLS 先能放的放、142 用游戏 AI


func _ready() -> void:
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "t711_qilin_bench"):
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--demon="):
			demon = int(arg.substr(8))
		elif arg.begins_with("--cases="):
			case_keys = Array(arg.substr(8).split(","))
		elif arg.begins_with("--lead="):
			leads = [arg.substr(7) == "1"]
		elif arg == "--no-real":
			do_real = false
		elif arg.begins_with("--anchor="):
			XQilinxing.ANCHOR_T711 = arg.substr(9) == "1"
		elif arg.begins_with("--pick="):
			pick = arg.substr(7)
		elif arg == "--no-anchor":
			do_anchor = false
	_run.call_deferred()


func _run() -> void:
	XRiftAlien.ENABLED = false
	XQilinxing.clear_cache()
	print("T711_CFG ", JSON.stringify({"anchor": XQilinxing.ANCHOR_T711, "demon": demon, "cases": case_keys, "leads": leads, "pick": pick}))
	for key in case_keys:
		var c: Array = CASES[key]
		for lead in leads:
			if do_anchor:
				var kd := _anchor_seeds(122, c, lead)
				var ql := _anchor_seeds(142, c, lead)
				var r5 := _median(ql.r5) / maxf(1e-30, _median(kd.r5))
				var r10 := _median(ql.r10) / maxf(1e-30, _median(kd.r10))
				print("T711_ANCHOR ", JSON.stringify({"case": key, "lead": lead, "lv": c[0], "troop": c[2], "hh": c[3],
					"kd_r5": kd.r5, "ql_r5": ql.r5, "kd_r10": kd.r10, "ql_r10": ql.r10,
					"r5_med": snappedf(r5, 0.0001), "r10_med": snappedf(r10, 0.0001), "b_med": snappedf((r5 + r10) * 0.5, 0.0001),
					"kd_skills": kd.skills, "ql_skills": ql.skills}))
			if do_real:
				var kr := []
				var qr := []
				for sd in SEEDS:
					kr.append(_real(122, c, lead, int(sd)))
					qr.append(_real(142, c, lead, int(sd)))
				var kd_dpt := kr.map(func(r): return r.dpt)
				var ql_dpt := qr.map(func(r): return r.dpt)
				print("T711_REAL ", JSON.stringify({"case": key, "lead": lead, "kd": kr, "ql": qr,
					"dpt_med_ratio": snappedf(_median(ql_dpt) / maxf(1e-30, _median(kd_dpt)), 0.0001),
					"kd_wins": kr.filter(func(r): return r.won).size(), "ql_wins": qr.filter(func(r): return r.won).size()}))
	print("T711_DONE")
	get_tree().quit(0)


static func fabao_lv(f: int) -> int:
	return mini(99, 9 + 3 * f)


func _equip_in_slot(a: XActor, eq: Dictionary) -> void:
	var etype := int(eq.get("etypeId", 0))
	var slots := a.equip_slots()
	for i in slots.size():
		if int(slots[i]) == etype:
			a.equips[i] = eq
			return


func _state(aid: int, c: Array, lead: bool, sd: int) -> XState:
	var lv: int = c[0]
	var f: int = c[1]
	var hh: bool = c[3]
	var mastery: int = c[4]
	var mix := 1000003 + aid * 7919 + sd
	seed(mix)
	var s := XState.new_game_blank()
	s.actor_max_level = 99
	s.random_master = XRandomStream.hex64(mix)
	s.set_switch(2494, true)
	if hh:
		s.set_switch(2483, true)
	s.set_variable(20, f)
	XState.current = s
	s.add_actor(aid)
	for i in 5:
		s.set_battle_slot(i, aid if i == 0 else 0)
	var a: XActor = s.actor(aid)
	a.change_level(lv)
	for i in a.equips.size():
		a.equips[i] = null
	var flv := fabao_lv(f)
	if aid == 122:
		var art: Dictionary = a.make_equip("armor", 4575)
		art["level"] = flv
		_equip_in_slot(a, art)
		if lv >= 60:
			a.equips[0] = a.make_equip("weapon", 2019)
	else:
		var art: Dictionary = a.make_equip("armor", 49)
		art["level"] = flv
		_equip_in_slot(a, art)
		var w: Dictionary = a.make_equip("weapon", 73)
		w["level"] = flv
		a.equips[0] = w
		_equip_in_slot(a, a.make_equip("armor", 135))
		a.learn_skill(XQilinxing.SKILL_SHENNONG_10)
		a.learn_skill(XQilinxing.SKILL_WANXIANG)
		s.set_variable(1540, demon)
	a.param_mark_dirty()
	a.refresh_passive()
	for sid in a.skill_ids:
		a.mastery_levels[sid] = mastery
	if lead:
		XPartySkills.finish(s)
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	return s


func _anchor_seeds(aid: int, c: Array, lead: bool) -> Dictionary:
	var out5 := []
	var out10 := []
	var skills := {}
	for sd in SEEDS:
		var s := _state(aid, c, lead, int(sd))
		var a: XActor = s.actor(aid)
		var logic := XBattleLogic.new()
		var rng := XBattleRandom.create(str(s.random_master))
		logic.setup(int(c[2]), s, rng)
		a = logic.actors[0]
		var foe: XEnemy = logic.enemies[0]
		foe.param_refresh()
		foe.recover_all()
		var orig_mhp := foe.mhp
		var total := 0.0
		var dmg5 := 0.0
		var rot := 0
		for t in 10:
			logic.start_turn()
			var n_act := 1
			for p in a.action_plus_set():
				if rng.rule_now().next_float("action_plus") < float(p):
					n_act += 1
			for _k in n_act:
				if not logic.can_move(a):
					continue
				a.mp = a.mmp
				a.tp = 100.0
				a.hp = a.mhp
				var sk = null
				if pick == "best":
					sk = _pick_best(logic, a, foe, rot)
					rot += 1
				elif aid == 122:
					for cand in KD_SKILLS:
						if a.skill_ids.has(cand) and logic.can_use(a, XDB.rec("Skills", cand)):
							sk = XDB.rec("Skills", cand)
							break
				if sk == null:
					sk = XSmartAI.choose(logic, a).get("skill")
				if sk == null:
					continue
				skills[str(int(sk.id))] = int(skills.get(str(int(sk.id)), 0)) + 1
				var logs: Array = logic.act(a, sk, foe)
				for e in logs:
					if e is Dictionary and str(e.get("type", "")) == "hit" and is_same(e.get("target"), foe):
						total += maxf(0.0, float(e.get("hp", 0.0)))
				if foe.is_dead():
					foe.remove_state(1)
				foe.hp = orig_mhp
			logic.end_turn()
			if t == 4:
				dmg5 = total
		out5.append(dmg5)
		out10.append(total)
		logic.end_battle(0)
	return {"r5": out5, "r10": out10, "skills": skills}


func _real(aid: int, c: Array, lead: bool, sd: int) -> Dictionary:
	var s := _state(aid, c, lead, sd)
	var logic := XBattleLogic.new()
	logic.setup(int(c[2]), s, XBattleRandom.create(str(s.random_master)))
	logic.auto = true
	var hp0 := 0.0
	for e in logic.enemies:
		hp0 += float(e.mhp)
	var total := 0.0
	var done := 0
	var skills := {}
	for r in 30:
		logic.start_turn()
		logic.take_turn_start_logs()
		var count := 0
		while count < 80:
			var u := logic.next_subject()
			if u == null:
				break
			count += 1
			var cmd := logic.decide(u)
			var before := _enemy_hp(logic)
			logic.act(u, cmd[0], cmd[1])
			if u is XActor:
				total += maxf(0.0, before - _enemy_hp(logic))
				if cmd[0] != null:
					skills[str(int(cmd[0].id))] = int(skills.get(str(int(cmd[0].id)), 0)) + 1
			if logic.is_over():
				break
		done += 1
		if logic.is_over():
			break
		logic.end_turn()
		if logic.is_over():
			break
	var out := {"seed": sd, "won": logic.is_won(), "lost": logic.is_lost(), "turns": done, "dmg": total, "enemyHp": hp0,
		"dpt": total / maxf(1.0, float(done)), "skills": skills}
	logic.end_battle(0)
	return out


## best：狂刀在 KD_SKILLS 里挑这一刻预估伤害（不暴击）最高的；142 照三誓顺序 人剑→地剑→天剑 轮转（放不了的跳下一招）
func _pick_best(logic: XBattleLogic, a: XActor, foe: XEnemy, rot: int):
	if int(a.actor_id) == 142:
		var order := [XQilinxing.SKILL_REN, XQilinxing.SKILL_DI, XQilinxing.SKILL_TIAN]
		for i in 3:
			var sid: int = order[(rot + i) % 3]
			var r := XDB.rec("Skills", sid)
			if a.skill_ids.has(sid) and logic.can_use(a, r):
				return r
		return null
	var best = null
	var best_v := -1.0
	for cand in KD_SKILLS:
		var r := XDB.rec("Skills", cand)
		if a.skill_ids.has(cand) and logic.can_use(a, r):
			var v := XDamage.preview_hit(r, a, foe, {"vars": logic.vars()}) * maxi(1, int(r.get("repeats", 1)))
			if v > best_v:
				best_v = v
				best = r
	return best


static func _enemy_hp(logic: XBattleLogic) -> float:
	var t := 0.0
	for e in logic.enemies:
		t += maxf(0.0, float(e.hp)) if e.is_alive() else 0.0
	return t


static func _median(arr: Array) -> float:
	if arr.is_empty():
		return 0.0
	var a := arr.duplicate()
	a.sort()
	var n := a.size()
	return float(a[n / 2]) if n % 2 == 1 else (float(a[n / 2 - 1]) + float(a[n / 2])) * 0.5
