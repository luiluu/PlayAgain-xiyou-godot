extends "res://tests/virtual_player/t867_boss_bench.gd"
## 【小A·T984】全员重量 · 组 C 台子（队友增益与御天光环同种子配对＋批 3B 六人接 t911_weak_boss_bench＋T949 深渊六式 5 人对照＋三敌群攻代表）。
## 改动说明（返修 1）：
## - 返修 2（P2-8）：批 3B 改成两侧同一份首领录像、同一份受击和控制，只差专属本身，见 B3BLogic 上面的说明；
## - P1-3：批 3B 六人（9/27/35/39/54/89，迪昂=54）直接复用 t911_weak_boss_bench.gd 的 BenchLogic、28 层九死 B 模板与 t911_policy 固定打法；
##         每件专属必须先证明专属触发次数 > 0 才出倍率，未触发报错（ratio=null, err=b3b_no_trigger），绝不写成 1.000；
## - P2-6：ally 只比另外三人伤害（同种子配对），御天光环由 142 天海麒麟星穿 A134 并验证 4892 生效；
##         abyss6 严格对齐 t949_measure.gd（必中、不暴击、不闪避、不反击、单人上场、自带招排除秘籍/通用书、按各自楼层量 plain/full）。
## 参数：--suite=ally|b3b|abyss6|aoe3（逗号分隔，默认全部） --seed=1 --turns=8 --allow-pre-merge --out=<json>

const PF := preload("res://tests/virtual_player/t984_preflight.gd")
const CT := preload("res://tests/virtual_player/c_tier.gd")
const P3B := preload("res://tests/virtual_player/t911_policy.gd")
const T911B := preload("res://tests/virtual_player/t911_weak_boss_bench.gd")
const T949 := preload("res://tests/virtual_player/t949_measure.gd")

const B3B_ACTORS := [9, 27, 35, 39, 54, 89]
## 每位批 3B 角色的专属实触发战报键（来自 T911B.WORDS）：每组至少触发过一个，缺一组就不出倍率
const B3B_TRIGGER_KEYS := {
	9: [["bear"], ["crush"]],
	27: [["rage"]],
	35: [["give"], ["repay"]],
	39: [["counter", "late"]],
	54: [["take"], ["shatter"]],
	89: [["song"]],
}
## 迪昂的狂乱*灭要 50 TP：两侧固定成每三回合攒够一次，前两回合放 30 TP 的乘胜追击
## 齐格鲁德的还手也要 50 TP：不被封技时他一路花 TP、永远攒不到，两侧固定成每三回合有一次够（T911 实战里 12 回合约还 3 次）
const B3B_TP := {27: [20, 35, 60], 54: [30, 30, 50]}
## 对照打法，按设计不触发：沙和尚不放护体。齐格鲁德照常那格（27:std）每三回合照样还手，不算对照，没触发要报错（返修 3，P2-15）
const B3B_CONTROL := ["39:none"]
## 虎姐多量一格：戴着一直防御且先手（每回合唱 5%），对不戴照常出招（每回合唱 3%）。同打法时两侧都是每回合唱一次 3%，看不出差别
const B3B_EXTRA_POL := {89: ["guard"]}
## 深渊六式每人固定吃哪种攻击的招（返修 3，P2-14）：107、152 两种攻击几乎一样高，按配装后的面板现挑会随种子翻边。重量台子.py 的清单也读这张表
const ABYSS6_MAIN := {96: "mat", 177: "mat", 107: "mat", 152: "mat", 178: "atk"}  # 小毒／璇／岩王爷／北凉柿子／粉红妖精
const AOE3_REPS := [108, 168, 169, 170, 171, 172, 174, 179]

var suites := ["ally", "b3b", "abyss6", "aoe3"]
var allow_pre_merge := false
var seed_num := 1
var c_turns := 8


class TeamBench extends Bench:
	var max_acts_per_turn := 0
	var _turn_acts := {}
	var guard_mates := false
	var guard_only_aid := 0

	func start_turn() -> void:
		_turn_acts.clear()
		super()

	func auto_battle_action(a: XActor) -> Array:
		if guard_only_aid > 0 and int(a.actor_id) == guard_only_aid:
			return [XDB.rec("Skills", GUARD_SKILL), a]
		if guard_mates and focus > 0 and int(a.actor_id) != focus:
			return [XDB.rec("Skills", GUARD_SKILL), a]
		return super(a)

	func act(u: XBattler, skill, target) -> Array:
		var k := int(u.actor_id) if u is XActor else -int(u.enemy_id)
		_turn_acts[k] = int(_turn_acts.get(k, 0)) + 1
		max_acts_per_turn = maxi(max_acts_per_turn, int(_turn_acts[k]))
		return super(u, skill, target)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--suite="):
			suites = Array(a.substr(8).split(",", false))
		elif a == "--allow-pre-merge":
			allow_pre_merge = true
		elif a.begins_with("--seed="):
			seed_num = int(a.substr(7))
		elif a.begins_with("--turns="):
			c_turns = int(a.substr(8))
	use_ladder = true
	super()


func _dummy_fight(s: XState, n_foes: int, sd: int, turns_n: int, guard_mates := false, focus_aid := 0, exclude_aid := 0, guard_only_aid := 0) -> Dictionary:
	XState._become_current(s)
	for m in s.members():
		m.recover_all()
	seed(sd)
	var L := TeamBench.new()
	L.focus = focus_aid if focus_aid > 0 else int(s.members()[0].actor_id)
	L.guard_mates = guard_mates
	L.guard_only_aid = guard_only_aid
	RF.open_dummy(L, CT.dummy_troop(n_foes), s, XBattleRandom.create(XRandomStream.hex64(sd)))
	L.auto = true
	var ds: Array = L.alive(L.enemies).slice(0, n_foes)
	for e in L.enemies:
		if not ds.has(e):
			e.hp = 0.0
			e.add_state(1)
	for d in ds:
		# 用 31 层守层者正常血量量级（5e7），避免 1e11 血量放大百分比生命扣血
		d.add_param(0, 5e7 - float(d.param(0)))
		K._pin_def(d)
		d.add_param(2, 2000.0 - float(d.param(2)))
		d.add_param(4, 2000.0 - float(d.param(4)))
		d.param_mark_dirty()
		d.param_refresh()
		d.hp = d.mhp
	_drain(L, L.troop_events())
	for _r in turns_n:
		for d in ds:
			d.hp = d.mhp
		for m in L.actors:
			if m.is_alive():
				m.hp = m.mhp
				m.mp = m.mmp
		L.start_turn()
		L.take_turn_start_logs()
		_drain(L, L.troop_events())
		for _st in 60:
			if L.is_over():
				break
			var u = L.next_subject()
			if u == null:
				break
			if u is XActor:
				var p := L.auto_battle_action(u)
				L.act(u, p[0], p[1])
				_drain(L, [])
		if L.is_over():
			break
		L.end_turn()
		_drain(L, L.troop_events(null, true))
	var aborted := "" if (L.aborted == null or (L.aborted is bool and not L.aborted)) else str(L.aborted)
	var focus_dmg := float(L.dmg.get(L.focus, 0.0))
	var team_dmg := L.total()
	var others_dmg := 0.0
	for aid_k in L.dmg:
		if int(aid_k) != exclude_aid:
			others_dmg += float(L.dmg[aid_k])
	var max_a := L.max_acts_per_turn
	L.end_battle(0)
	return {
		"focus_dpt": roundi(focus_dmg / maxi(1, turns_n)),
		"team_dpt": roundi(team_dmg / maxi(1, turns_n)),
		"others_dpt": roundi(others_dmg / maxi(1, turns_n)),
		"max_acts": max_a,
		"aborted": aborted,
		"err": "",
	}


## 队友增益与御天光环同种子配对：只比另外三人的伤害（P2-6 + 派单第 5 条）
func _run_ally(crown: String) -> Array:
	var out := []
	# 1) 白色恶魔（108 奈叶）在场 vs 102 碧霄在场：只比另外三人 [1, 13, 120] 的伤害总和
	var n_res := {}
	var bs_n := 20261229 + seed_num * 37
	for tag in ["off", "on"]:
		_reset_crown_file(crown)
		var carrier_id := 108 if tag == "on" else 102
		var s: XState = _build_state("C", "lianyu", {"field": [1, carrier_id, 13, 120], "roles": ROLES, "helper": HELPER}, 31, floor_level_cap(31), "war", bs_n).state
		n_res[tag] = _dummy_fight(s, 1, bs_n, c_turns, false, 1, carrier_id)
	out.append({
		"suite": "ally", "case": "nanoha_aura", "seed": seed_num,
		"on_others_dpt": n_res.on.others_dpt, "off_others_dpt": n_res.off.others_dpt,
		"on_team_dpt": n_res.on.team_dpt, "off_team_dpt": n_res.off.team_dpt,
		"ratio": snappedf(float(n_res.on.others_dpt) / maxf(1.0, float(n_res.off.others_dpt)), 0.001),
		"team_ratio": snappedf(float(n_res.on.team_dpt) / maxf(1.0, float(n_res.off.team_dpt)), 0.001),
		"max_acts": maxi(int(n_res.on.max_acts), int(n_res.off.max_acts)),
		"aborted": n_res.on.aborted if n_res.on.aborted != "" else n_res.off.aborted, "err": "",
	}.merged(RF.row()))

	# 2) 麒麟啸风甲*御天麒麟（A134 → 4892 御天光环）：142 天海麒麟星穿 A134 vs 脱 A134，同种子配对只比另外三人 [1, 13, 120] 伤害与生命
	var q_res := {}
	var q_mhp := {}
	var ally_has_4892 := false
	var bs_q := 20261229 + seed_num * 41
	for tag in ["off", "on"]:
		_reset_crown_file(crown)
		var s: XState = _build_state("C", "lianyu", {"field": [1, 142, 13, 120], "roles": ROLES, "helper": HELPER}, 31, floor_level_cap(31), "war", bs_q).state
		XState._become_current(s)
		var c142: XActor = s.actor(142)
		# 清掉 142 自身可能已学的光环，确保只测 A134 赐予的 4892 御天光环
		for aura_id in [4892, 10616, 10615, 7434, 7435]:
			if c142.skill_ids.has(aura_id):
				c142.forget_skill(aura_id)
		var it134 := XGear.template("armor", 134)
		var slot := c142.equip_slots().find(int(it134.get("etypeId", 4)))
		if slot >= 0:
			if tag == "on":
				c142.equips[slot] = it134
				s.register_gear(it134)
			else:
				c142.equips[slot] = null
		XSkillShare.refresh(s, XPartySkills.records(s))
		for m in s.members():
			m.param_mark_dirty()
			m.refresh_passive()
			m.recover_all()
		var others_hp := 0.0
		for oid in [1, 13, 120]:
			var om: XActor = s.actor(oid)
			others_hp += float(om.mhp)
			if tag == "on" and om.skills().any(func(k): return int(k.id) == 4892):
				ally_has_4892 = true
		q_mhp[tag] = others_hp
		# 让 142 全程防御不消耗随机序列，确保另外三人 [1,13,120] 在完全相同的 RNG 序列下同种子配对
		q_res[tag] = _dummy_fight(s, 1, bs_q, c_turns, false, 1, 142, 142)
	var q_err := "" if ally_has_4892 else "qilin_4892_not_shared"
	var q_ratio = snappedf(float(q_res.on.others_dpt) / maxf(1.0, float(q_res.off.others_dpt)), 0.001) if ally_has_4892 else null
	out.append({
		"suite": "ally", "case": "qilin_aura", "seed": seed_num,
		"on_others_dpt": q_res.on.others_dpt, "off_others_dpt": q_res.off.others_dpt,
		"on_team_dpt": q_res.on.team_dpt, "off_team_dpt": q_res.off.team_dpt,
		"others_mhp_ratio": snappedf(float(q_mhp.on) / maxf(1.0, float(q_mhp.off)), 0.001),
		"ally_has_4892": ally_has_4892,
		"ratio": q_ratio,
		"max_acts": maxi(int(q_res.on.max_acts), int(q_res.off.max_acts)),
		"aborted": q_res.on.aborted if q_res.on.aborted != "" else q_res.off.aborted, "err": q_err,
	}.merged(RF.row()))
	return out


## 批 3B：量「这件专属本身给了多少」（返修 2，P2-8）。戴／不戴两侧除了专属，别的都摆成一样：
## - 不戴那侧照首领自己的 AI 出招并逐次录下来（回合、第几次、哪一招、点了谁）；戴的那侧照录像放，首领不重新选招；
## - 每次行动开头按「种子＋回合＋谁＋第几次」重开随机流，一侧多掷一次不会带歪后面；
## - 本人身上的封技、封魔、放逐、魅惑这类控制，首领一挂上就摘掉（两侧都摘），倍率里不再混「封没封到」；
## - 每回合开头我方回满，首领血量按回合表走，三名队友固定普攻，满 12 回合收场；快被打死的先抬血再挨，被即死的当场扶起来，不会少人；
## - 两侧「第几回合被谁用哪一招打中了谁」逐条比，不一样就报 b3b_unpaired，不出倍率。
class B3BLogic extends T911B.BenchLogic:
	## 28 层守层者本身不带 w9 管的三种控制、也不带 w54 接的普通减益：到点由首领对一名队友追加一次状态招，走完整 act 链路。
	## 放在回合结算之后（碎甲只挂 1 回合，放前面当场就散了）。[状态号, 几回合一次, 从第几回合起]
	var inject: Array = []
	var start_hp := 1.0     # 每回合开头我方血量占比：量治疗的压到一半，奶满了不会少算
	var go_first := false   # 本人每回合先动（虎姐防御那格：先摆好姿态再挨打）
	var tape := {}          # "回合:敌人序号:第几次" → [招, 目标序号]
	var replay := false
	var missing := 0        # 首领轮到了、录像里却没有这一手：让它空手过
	var base_seed := 0
	var tp_table: Array = []  # 本人每回合开头的 TP；空＝不管
	var keep: Array = []    # 摘控制时放过的状态（迪昂接来的减益）
	var struck_rows: Array = []
	var heal := 0.0         # 本人的招让我方实际回上来的血
	var taken := 0.0        # 我方被敌人打掉的血
	var lifted := 0         # 扶起来几次
	var extra_turns := 0    # 戴的一侧本人还排着、录像里没有的行动次数（没让他动，倍率里不含）
	var controls := 0       # 从本人身上摘掉的控制次数
	var _nth := {}
	var _in_act := false
	var _foe_act := ""      # 首领自己那一下正在打的招（反击、派生不算受击）

	func _uid(u: XBattler) -> String:
		return "a%d" % int(u.actor_id) if u is XActor else "e%d" % enemies.find(u)

	func _reseed(tag: String) -> void:
		var h := XRandomStream.derive(XRandomStream.hex64(base_seed), "b3b|%d|%s" % [turn, tag])
		random.rule = XRandomStream.create(h, "rule")
		seed(XRandomStream.parse64(h))

	func start_turn() -> void:
		_nth.clear()
		for a in actors:
			a.hp = floorf(float(a.mhp) * start_hp)
			a.mp = a.mmp
			if int(a.actor_id) == focus_aid and not tp_table.is_empty():
				a.tp = float(tp_table[turn % tp_table.size()])
		for e in enemies:
			if e.is_alive():
				e.hp = maxf(1.0, floorf(float(e.mhp) * (1.0 - 0.04 * turn)))
		_reseed("start")
		super()
		if go_first and not replay:
			var me: Array = current_order.filter(func(b): return b is XActor and int(b.actor_id) == focus_aid)
			current_order = me + current_order.filter(func(b): return not me.has(b))

	func decide(u) -> Array:
		if u is XEnemy:
			var n := int(_nth.get("pick" + _uid(u), 0))
			_nth["pick" + _uid(u)] = n + 1
			var k := "%d:%s:%d" % [turn, _uid(u), n]
			if replay:
				if not tape.has(k):
					missing += 1
					return [null, null]
				return [tape[k][0], actors[int(tape[k][1])] if int(tape[k][1]) >= 0 else null]
			_reseed("pick|" + k)
			var dec: Array = super(u)
			tape[k] = [dec[0], actors.find(dec[1])]
			return dec
		if int(u.actor_id) == focus_aid:
			if pol == "guard":
				st.casts["guard"] = int(st.casts.get("guard", 0)) + 1
				return [XDB.rec("Skills", GUARD_SKILL), u]
			return P3B.pick(self, u, pol, st)
		return [u.attack_skill(), alive(enemies)[0]]

	## 敌群事件在出手之外掷「天道」哪一招，也按回合重开，不然本人多一次命中就换成另一招
	func troop_events(first_subject: XBattler = null, turn_end := false) -> Array:
		var n := int(_nth.get("events", 0))
		_nth["events"] = n + 1
		_reseed("events|%d" % n)
		return super(first_subject, turn_end)

	## 出手顺序也录下来照放：谁先动、首领动几手，会被速度和多掷的随机数挤动；首领身上的定身、封技两侧都摘掉，不让本人的招改掉受击次数
	## 回放时把录到的那一位提到队首，照样走引擎的取人（返修 3，P2-15）：余气、器灵、云裳来源、行动上限这些钩子两侧都走到。
	## 队伍整条留着不拆，器灵要数本人后面还剩几手
	func next_subject() -> XBattler:
		_free(enemies)
		var k := "%d:order" % turn
		if not replay:
			var got: XBattler = super()
			if got != null:
				tape[k] = tape.get(k, []) + [_uid(got)]
			return got
		var order: Array = tape.get(k, [])
		while int(_nth.get("order", 0)) < order.size():
			var id: String = order[int(_nth.get("order", 0))]
			_nth["order"] = int(_nth.get("order", 0)) + 1
			for b in actors + enemies:
				if _uid(b) == id and b.is_alive():
					current_order.erase(b)
					current_order.push_front(b)
					return super()
		extra_turns += current_order.filter(func(b): return b is XActor and int(b.actor_id) == focus_aid).size()
		return null

	## 随机点人也录下来：队友身上状态不同，权重跟着变，现点会点到不同的人。掷还是照掷，随机数不少取
	func _random_target(list: Array, user: XBattler = null, skill: Dictionary = {}) -> XBattler:
		var got := super(list, user, skill)
		if not user is XEnemy:
			return got
		var n := int(_nth.get("aim" + _uid(user), 0))
		_nth["aim" + _uid(user)] = n + 1
		var k := "%d:%s:aim%d" % [turn, _uid(user), n]
		if not replay:
			tape[k] = actors.find(got)
		elif tape.has(k) and int(tape[k]) >= 0 and list.has(actors[int(tape[k])]):
			return actors[int(tape[k])]
		return got

	## 一次行动：重开随机流，记着首领正在打哪一招；打完摘控制。嵌在里面的强制行动不再单开
	func _begin(u: XBattler, skill) -> bool:
		if _in_act:
			return false
		var id := _uid(u)
		_nth[id] = int(_nth.get(id, 0)) + 1
		_reseed("act|%s|%d" % [id, int(_nth[id])])
		_foe_act = str(int(skill.id)) if u is XEnemy and skill is Dictionary else ""
		_in_act = true
		return true

	func _finish(u: XBattler) -> void:
		_in_act = false
		_foe_act = ""
		if u is XEnemy:
			_free_focus()

	func act(u: XBattler, skill, target) -> Array:
		var root := _begin(u, skill)
		var logs: Array = super(u, skill, target)
		if root:
			_finish(u)
		return logs

	## 事件里强制的那一根不走 act，战报也不从那里回来（逆鳞的还手原来就漏在这里）
	func _forced_run(u: XBattler, skill: Dictionary, target: XBattler, first_subject: XBattler) -> Array:
		var root := _begin(u, skill)
		var logs: Array = super(u, skill, target, first_subject)
		if root:
			_finish(u)
			note(logs)
		return logs

	func _free_focus() -> void:
		_free(actors.filter(func(a): return int(a.actor_id) == focus_aid))

	## 摘控制：不能动、不听使唤、封技能类、封某一招（首领挂在本人身上的、我方挂在首领身上的都用它）
	func _free(list: Array) -> void:
		for a in list:
			for id in a.state_ids.duplicate():
				if keep.has(int(id)):
					continue
				var rec := XDB.rec("States", int(id))
				if int(id) != 1 and (int(rec.get("restriction", 0)) > 0 or (rec.get("traits", []) as Array).any(func(t): return int(t.code) in [XBattler.TRAIT_STYPE_SEAL, XBattler.TRAIT_SKILL_SEAL])):
					a.remove_state(int(id))
					if a is XActor:
						controls += 1

	## 战报可能套几层数组，逐层看（原来只看最外一层，漏记过一次还手）
	func note(logs: Array) -> Array:
		for l in logs:
			if l is Array:
				note(l)
		super(logs.filter(func(l): return l is Dictionary))
		return logs

	func apply(u: XBattler, skill: Dictionary, t: XBattler) -> Dictionary:
		var before := float(t.hp)
		var res := super(u, skill, t)
		if u is XEnemy and t is XActor and str(int(skill.get("id", 0))) == _foe_act and int(skill.get("damage", {}).get("type", 0)) in [1, 5]:
			struck_rows.append("%d:%s:%d:%d" % [turn, _uid(u), int(skill.get("id", 0)), int(t.actor_id)])
		if u is XActor and int(u.actor_id) == focus_aid and t is XActor:
			heal += maxf(0.0, float(t.hp) - before)
		_raise()
		return res

	func _execute_hp_damage(u: XBattler, t: XBattler, value: float, drain: bool) -> float:
		if u is XEnemy and t is XActor and value >= float(t.hp):
			t.hp = minf(float(t.mhp), value + floorf(float(t.mhp) * 0.5))
		var before := float(t.hp)
		var res := super(u, t, value, drain)
		if u is XEnemy and t is XActor:
			taken += maxf(0.0, before - maxf(0.0, float(t.hp)))
		return res

	## 被首领一招带走（即死、斩杀不走扣血那条路）的当场扶起来：少一个人，后面点谁就全错开了
	func _raise() -> void:
		for a in actors:
			if a.is_dead():
				a.remove_state(1)
				a.hp = floorf(float(a.mhp) * 0.5)
				lifted += 1

	func end_turn() -> Array:
		_reseed("end")
		var logs: Array = super()
		_raise()
		_free_focus()
		if not inject.is_empty() and turn >= int(inject[2]) and (turn - int(inject[2])) % int(inject[1]) == 0:
			var foes: Array = alive(enemies)
			var mates: Array = alive(actors).filter(func(m): return int(m.actor_id) != focus_aid)
			if not foes.is_empty() and not mates.is_empty():
				logs += act(foes[0], {
					"id": 99000 + int(inject[0]), "name": "首领施加状态", "stypeId": 1, "scope": 1,
					"hitType": 0, "successRate": 100, "repeats": 1, "mpCost": 0, "tpCost": 0, "tpGain": 0,
					"damage": {"type": 0, "elementId": 0, "formula": "0", "variance": 0, "critical": false},
					"effects": [{"code": 21, "dataId": int(inject[0]), "value1": 1.0, "value2": 0.0}],
					"note": "", "meta": {},
				}, mates[turn % mates.size()])
		return logs


## 批 3B 六人（9 罗琳、27 齐格鲁德、35 摇光、39 沙和尚、54 迪昂、89 虎姐）：28 层九死 B 模板、t911_policy 固定打法
func _run_b3b(crown: String) -> Array:
	var out := []
	var list: Array = B3B_ACTORS.filter(func(x): return actors_arg.has(int(x))) if not actors_arg.is_empty() else B3B_ACTORS.duplicate()
	var saved_max_turns := max_turns
	max_turns = 12
	var fl := 28
	for aid in list:
		for pol in P3B.KITS_B[int(aid)].on + B3B_EXTRA_POL.get(int(aid), []):
			var t0 := Time.get_ticks_msec()
			var pair := {}
			var ab := ""
			var tape := {}
			var bs := 20261222 + fl * 100 + seed_num
			for on in [false, true]:
				_reset_crown_file(crown)
				var built := _build_state("B", "jiusi", {"field": [int(aid)] + T911B.MATES, "roles": T911B.ROLES, "helper": 71}, fl, floor_level_cap(fl), "war", bs)
				for a in built.state.battle_members():
					if int(a.actor_id) == int(aid):
						P3B.dress(a, on, "book")
				var logic := B3BLogic.new()
				logic.focus_aid = int(aid)
				logic.pol = "std" if not on and str(pol) == "guard" else str(pol)
				logic.inject = {9: [9, 2, 2], 54: [12, 3, 2]}.get(int(aid), [])
				logic.go_first = str(pol) == "guard"
				logic.start_hp = 0.5 if int(aid) == 89 else 1.0
				logic.keep = XTianqiWeakB3B._p("w54").get("states", []).map(func(x): return int(x)) if int(aid) == 54 else []
				logic.tp_table = B3B_TP.get(int(aid), [])
				logic.base_seed = bs
				logic.replay = on
				logic.tape = tape
				var r := _fight_d271_floor(built.state, fl, "war", bs, logic)
				var turns := maxi(1, int(r.turns))
				var ab_raw = r.get("aborted", "")
				var ab_s := "" if (ab_raw == null or (ab_raw is bool and not ab_raw)) else str(ab_raw)
				if ab == "" and ab_s != "":
					ab = ab_s
				pair[on] = {
					"dpt": roundi(logic.focus_dmg / float(turns)), "team_dpt": roundi(logic.team_dmg / float(turns)),
					"heal": roundi(logic.heal / float(turns)), "taken": roundi(logic.taken / float(turns)),
					"turns": int(r.turns), "casts": logic.st.casts, "fired": logic.fired,
					"struck": logic.struck_rows, "missing": logic.missing, "controls": logic.controls, "lifted": logic.lifted, "extra_turns": logic.extra_turns,
				}
			var fired_on: Dictionary = pair[true].fired
			var is_control_pol := B3B_CONTROL.has("%d:%s" % [int(aid), str(pol)])
			var triggered := is_control_pol
			var trigger_count := 0
			for group in B3B_TRIGGER_KEYS[int(aid)]:  # 每组里至少一个键触发过
				var n := 0
				for tk in group:
					n += int(fired_on.get(tk, 0))
				trigger_count += n
			if not is_control_pol:
				triggered = B3B_TRIGGER_KEYS[int(aid)].all(func(group): return group.any(func(tk): return int(fired_on.get(tk, 0)) > 0))
			var err_s := ""
			if int(pair[true].turns) != int(pair[false].turns) or pair[true].struck != pair[false].struck:
				err_s = "b3b_unpaired:%d:%s" % [int(aid), str(pol)]
			elif not triggered:
				err_s = "b3b_no_trigger:%d:%s" % [int(aid), str(pol)]
			if err_s != "":
				var x: Array = pair[false].struck
				var y: Array = pair[true].struck
				var at := range(mini(x.size(), y.size())).filter(func(i): return x[i] != y[i])
				push_error("T984_C_B3B|%s|seed=%d|missing=%d|rows=%d/%d|diff=%s|fired=%s" % [err_s, seed_num, int(pair[true].missing), x.size(), y.size(),
					str([x.slice(at[0], at[0] + 4), y.slice(at[0], at[0] + 4)]) if not at.is_empty() else "-", JSON.stringify(fired_on)])
			var metric := "heal" if int(aid) == 89 else "dpt"  # 虎姐的专属给的是治疗
			var rate := func(k: String): return snappedf(float(pair[true][k]) / maxf(1.0, float(pair[false][k])), 0.001) if err_s == "" else null
			out.append({
				"suite": "b3b", "case": "b3b_%d_%s" % [int(aid), str(pol)],
				"actor": int(aid), "pol": str(pol), "floor": fl, "seed": seed_num, "metric": metric,
				"on_dpt": pair[true].dpt, "off_dpt": pair[false].dpt,
				"on_team_dpt": pair[true].team_dpt, "off_team_dpt": pair[false].team_dpt,
				"on_heal": pair[true].heal, "off_heal": pair[false].heal,
				"on_taken": pair[true].taken, "off_taken": pair[false].taken,
				"on_casts": pair[true].casts, "off_casts": pair[false].casts,
				"control_policy": is_control_pol, "struck": pair[false].struck.size(), "controls": [pair[false].controls, pair[true].controls], "lifted": [pair[false].lifted, pair[true].lifted],
				"foe_idle": int(pair[true].missing),  # 戴的一侧首领多轮到、录像里没有的空手次数；受击逐条一致就不影响倍率
				"extra_turns": int(pair[true].extra_turns),
				"trigger_count": trigger_count, "fired": fired_on,
				"ratio": rate.call(metric), "team_ratio": rate.call("team_dpt"), "taken_ratio": rate.call("taken"),
				"aborted": ab, "err": err_s, "ms": Time.get_ticks_msec() - t0,
			}.merged(RF.row()))
			print("T984_C_B3B|%d|%s|s=%d|ratio=%s|fired=%s|err=%s" % [int(aid), str(pol), seed_num, str(out[-1].ratio), JSON.stringify(fired_on), err_s])
	max_turns = saved_max_turns
	return out


func _collect_t949(logs, out: Array) -> void:
	for r in logs:
		if r is Array:
			_collect_t949(r, out)
		elif r is Dictionary and str(r.get("type", "")) == "hit" and r.get("target") is XEnemy and not bool(r.get("reflected", false)):
			out.append(maxf(0.0, float(r.get("shown", {}).get("hp", r.get("hp", 0.0)))) + float(r.get("hit_extra", 0.0)))


## T949 确定性单次施放：必中、不暴击、不闪避、不反击、中性高血木桩（P2-6）
func _cast_t949(s: XState, a: XActor, sid: int, troop: int, sd: int) -> Array:
	var lg := T949.Det.new()
	RF.open_dummy(lg, troop, s, XBattleRandom.create(XRandomStream.hex64(sd)))
	lg.enemies = [lg.enemies[0]]
	var e = lg.enemies[0]
	e.horseman = {}
	e._rates = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
	e.add_param(0, 1e11)
	e.param_mark_dirty()
	e.refresh_passive()
	e.hp = e.mhp
	a.recover_all()
	a.tp = 100.0
	a.cooldowns.clear()
	var segs := []
	_collect_t949(lg.act(a, XDB.rec("Skills", sid), e), segs)
	lg.end_battle(0)
	return [segs.reduce(func(x, y): return x + y, 0.0), segs.size()]


## T949 深渊六式 5 人对照（P2-6：对齐 t949_measure.gd 口径）
func _run_abyss6(crown: String) -> Array:
	var out := []
	var arts: Array = XTianqiAbyssSix.data().get("arts", [])
	var sd := 949 + (seed_num - 1) * 1000
	for aid in ABYSS6_MAIN:
		for art in arts:
			var sid := int(art.book[1])
			var fl := int(art.floor)
			var lv := XTianqiDrop.level_of(fl)
			if not XTianqiGeneralBooks.spec(sid).damage.stats.has(ABYSS6_MAIN[aid]):
				continue
			_reset_crown_file(crown)
			var mates := [13, 127, 96].map(func(m): return m if m != int(aid) else 12)
			var s: XState = _build_state("B", "jiusi", {"field": [int(aid)] + mates, "roles": ["输出", "坦克", "辅助", "辅助"], "helper": 71}, fl, lv, "war", sd).state
			for i in [1, 2, 3, 4]:
				s.set_battle_slot(i, 0)
			XState._become_current(s)
			RF.enter(s, fl, 0, int(art.map))   # 六式的书在这张深渊图里出，敌群也是那里的
			var a: XActor = s.actor(int(aid))
			# 自带招：只看本人已会的凡技/玄技/天技，严格排除秘籍与通用书（T949 口径）
			var best_own := 0.0
			var best_own_id := 0
			for k in a.skill_ids.duplicate():
				var t := XTianqiSkillCategory.tier_of(a, int(k))
				if not t in ["fanji", "xuanji", "tianji"] or not XTianqiGeneralBooks.spec(int(k)).is_empty() or not XTianqiSkills.spec(int(k)).has("damage"):
					continue
				if not XSmartAI.for_opponent(XDB.rec("Skills", int(k))):
					continue
				var v := _cast_t949(s, a, int(k), int(art.troops[0]), sd)
				if float(v[0]) > best_own:
					best_own = float(v[0])
					best_own_id = int(k)
			a.learn_skill(sid)
			var plain_v := _cast_t949(s, a, sid, int(art.troops[0]), sd)
			a.learn_skill(int(art.boost[1]))
			var full_v := _cast_t949(s, a, sid, int(art.troops[0]), sd)
			out.append({
				"suite": "abyss6", "case": "a%d_f%d_s%d" % [int(aid), fl, sid],
				"actor": int(aid), "floor": fl, "seed": seed_num,
				"own_best": roundi(best_own), "own_skill": best_own_id,
				"six_plain": roundi(float(plain_v[0])), "six_best": roundi(float(full_v[0])), "six_skill": sid,
				"ratio": snappedf(float(full_v[0]) / maxf(1.0, best_own), 0.001),
				"plain_ratio": snappedf(float(plain_v[0]) / maxf(1.0, best_own), 0.001),
				"aborted": "", "err": "",
			}.merged(RF.row()))
	return out


func _run_aoe3(crown: String) -> Array:
	var out := []
	var list: Array = actors_arg if not actors_arg.is_empty() else AOE3_REPS.duplicate()
	for aid in list:
		var bs: int = 20261229 + int(aid) * 29 + seed_num
		var mates := MATES.map(func(m): return m if m != int(aid) else 12)
		_reset_crown_file(crown)
		var s1: XState = _build_state("C", "lianyu", {"field": [int(aid)] + mates, "roles": ROLES, "helper": HELPER}, 31, floor_level_cap(31), "war", bs).state
		var r1 := _dummy_fight(s1, 1, bs, c_turns, true, int(aid))
		_reset_crown_file(crown)
		var s3: XState = _build_state("C", "lianyu", {"field": [int(aid)] + mates, "roles": ROLES, "helper": HELPER}, 31, floor_level_cap(31), "war", bs).state
		var r3 := _dummy_fight(s3, 3, bs, c_turns, true, int(aid))
		out.append({
			"suite": "aoe3", "case": "aoe3_%d" % int(aid), "actor": int(aid), "seed": seed_num,
			"dpt_1": r1.focus_dpt, "dpt_3": r3.focus_dpt,
			"aoe_ratio": snappedf(float(r3.focus_dpt) / maxf(1.0, float(r1.focus_dpt)), 0.001),
			"ratio": snappedf(float(r3.focus_dpt) / maxf(1.0, float(r1.focus_dpt)), 0.001),
			"aborted": r3.aborted if r3.aborted != "" else r1.aborted, "err": "",
		}.merged(RF.row()))
	return out


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t984_c_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XImportedBalance.probe_enabled = XImportedBalance.probe_enabled + K.PROBE_ENABLE
	XGojo.unlock_override = 1
	XTianqiPlaceholders.unlock_override = {181: true, 182: true, 183: true}
	XEnemy.force_roll = 100.0
	verbose = false
	var crown := OS.get_cache_dir().path_join("t984_c_crown_%d.json" % OS.get_process_id())
	var prev := XDemonCrown.path_override
	XDemonCrown.path_override = crown

	_reset_crown_file(crown)
	var probe_s: XState = _build_state("C", "lianyu", {"field": [1, 102, 13, 120], "roles": ROLES, "helper": HELPER}, 31, floor_level_cap(31), "war", 20261229).state
	XState._become_current(probe_s)
	var pf := PF.enforce(probe_s, allow_pre_merge, "group_c")
	if not bool(pf.ok) and not allow_pre_merge:
		_cleanup_crown(crown, prev)
		if out_path != "":
			var dir := out_path.get_base_dir()
			if dir != "":
				DirAccess.make_dir_recursive_absolute(dir)
			var fh := FileAccess.open(out_path, FileAccess.WRITE)
			if fh != null:
				fh.store_string(JSON.stringify({"group": "C", "suites": suites, "preflight": pf, "rows": [], "err": "preflight_failed"}, " "))
				fh.close()
		get_tree().quit.call_deferred(2)
		return

	var rows := []
	if suites.has("ally"):
		var r := _run_ally(crown)
		rows.append_array(r)
		print("T984_C_SUB|ally|%d" % r.size())
	if suites.has("b3b"):
		var r := _run_b3b(crown)
		rows.append_array(r)
		print("T984_C_SUB|b3b|%d" % r.size())
	if suites.has("abyss6"):
		var r := _run_abyss6(crown)
		rows.append_array(r)
		print("T984_C_SUB|abyss6|%d" % r.size())
	if suites.has("aoe3"):
		var r := _run_aoe3(crown)
		rows.append_array(r)
		print("T984_C_SUB|aoe3|%d" % r.size())
	_cleanup_crown(crown, prev)
	if out_path != "":
		var dir := out_path.get_base_dir()
		if dir != "":
			DirAccess.make_dir_recursive_absolute(dir)
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		if fh != null:
			fh.store_string(JSON.stringify({"group": "C", "suites": suites, "seed": seed_num, "preflight": pf, "pre_merge_missing": pf.get("missing", []), "rows": rows}, " "))
			fh.close()
	print("T984_C_DONE|seed=%d|rows=%d" % [seed_num, rows.size()])
	get_tree().quit.call_deferred(0)
