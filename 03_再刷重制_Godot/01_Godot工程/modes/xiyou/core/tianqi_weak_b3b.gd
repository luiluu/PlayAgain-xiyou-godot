class_name XTianqiWeakB3B
extends RefCounted
## 【cc·T911·未经审查】天启篇弱者专属词条卡 3B（私密仓 重制设定/天启篇_弱者专属词条设计_v0.6 第四、五、八节；核查报告/T589_v0.6复审）。
## 六人：w9 罗琳「无异凡人」、w27 齐格鲁德「逆鳞」、w35 摇光「神盾易主」、w39 沙和尚「流沙河神」、w54 迪昂「免疫纯体」、w89 虎姐「返场」。
## 地基在 XTianqiWeakAffix；数值在 weak_affix_table.json 各条的 b3b 里，条目默认关。「真执行了才算、混乱时照原招打」沿用卡 5A 的 ran、acting。
## 自带被动里拿走的那份（信念 −10%→−5%、天人之力的防敏两份）写在 proj 的 sub 里，换的是本人看到的技能备注，被动和开战状态都从那里读。
##
## 「被打中」：敌人自己那一根里、伤人的招直接命中（多段、全体都只算一次；没扣到血也算；持续伤害、反击、再次释放不算）。
## 还手一律等敌人整根打完，走 strike：算专属派生，不触发任何人的专属，敌人不能反击它。倒下、不能动、混乱时不还，也不占次数。
##
## w9：敌人给队友挂魅惑、混乱、愤怒，状态上身前拦下（XBattler._add_state），每回合一次；存一份碎甲，下一次主动放叛逆十字军不掷变招，
##   直接出碎甲那一式、必定挂上。四骑士的技能不代受（登记表没放行）。她得真免疫那个异常才接。
## w27：被打中且 TP 够，还一次愤怒连击，两段都打那个敌人。原生 10% 反击同一根里只出一个：逆鳞能出就先把原生的压住。上回合被打中过，这回合不能主动放。
## w35：圣临一击的盾改套给生命比例最低的队友（序列里改对象，再次释放重放同一份），出手不回 TP；她给的那面盾被打掉时回 TP。
## w39：护体后不接乱舞；她给的盾被敌人打掉几面，整根打完就对那个敌人还几次半伤冲锋，每次护体最多 max 次；一面没破就散了，补上那次乱舞。
## w54：敌人这一根给队友新挂上的普通减益（states 清单）搬一个到他身上，每回合一个、最多背 max 个；放狂乱*灭（2067）收尾震碎一个。
## w89：自己放招不再带出说唱；每回合第一次被打中后开唱，防御着多回一点；整回合没挨打，回合末补唱一次。

const SHIELD := 105
const SAND := 112
const RAGE_CAST := 386
const CHARGE := 1108
const DANCE := 1114
const SONG := 5930

## 虎姐整回合没挨打，回合末补唱一次（T1029）。false＝没挨打就不唱
static var ENCORE := true

static var _installed := false


static func install() -> void:
	if _installed:
		return
	_installed = true
	XTianqiWeakAffix.register("w9", Luolin.new())
	XTianqiWeakAffix.register("w27", Sigurd.new())
	XTianqiWeakAffix.register("w35", Yaoguang.new())
	XTianqiWeakAffix.register("w39", Sha.new())
	XTianqiWeakAffix.register("w54", Dion.new())
	XTianqiWeakAffix.register("w89", Tiger.new())


static func _p(key: String) -> Dictionary:
	var p = XTianqiWeakAffix.entry(key).get("b3b", {})
	return p if p is Dictionary else {}


static func _n(key: String, name: String) -> int:
	return int(_p(key).get(name, 0))


static func _at(key: String, name: String, id: int) -> int:
	var list: Array = _p(key).get(name, [])
	for i in list.size():
		if int(list[i]) == id:
			return i
	return -1


static func _stock(logic, a, key: String) -> Dictionary:
	return XTianqiWeakAffix.stock(logic, a, key)


static func _say(text: String) -> Dictionary:
	return XTianqiWeakAffix.say(text)


static func _name(b) -> String:
	return XTianqiWeakB2._name(b)


static func _live():
	return XTianqiWeakAffix._live.get_ref() if XTianqiWeakAffix._live != null else null


## 戴着、开着、站着的那个人；没有＝null
static func holder(logic, key: String):
	if logic == null or not XTianqiWeakAffix._active(logic):
		return null
	var id := int(XTianqiWeakAffix.entry(key).get("actor", 0))
	for a in logic.actors:
		if a is XActor and int(a.actor_id) == id:
			return a if XTianqiWeakB5A.wears(logic, a, key) else null
	return null


## 此刻能不能还手、接手：站着、能动、没混乱
static func able(logic, a) -> bool:
	return a != null and XTianqiWeakAffix.legal(logic, a) and logic.can_move(a) and not XConfusion.confused(a)


## 这一根是敌人打的，伤人的招直接打中了 b
static func struck(f: Dictionary, b) -> bool:
	return f.get("user") is XEnemy and b != null and bool(f.get("b3b_dmg", true)) and XTianqiWeakAffix.hits_on(f, b) > 0


## 这一根真执行的是不是 a 自己主动放的那一招，没混乱
static func _did(logic, f: Dictionary, a, key: String, id: int) -> bool:
	return is_same(f.get("user"), a) and XTianqiWeakB5A.ran(f) and not bool(f.get("b3b_item", false)) and str(f.get("skill", "")) == str(id) and XTianqiWeakB5A.acting(logic, a, key)


## 还手、补放：专属派生，敌人不能反击；不回 TP。shape 写进这一份招
static func strike(logic, a, id: int, shape: Dictionary, targets: Array) -> Array:
	var rec := XTianqiWeakAffix.skill_view(XDB.rec("Skills", id), a)
	var sh := shape.duplicate()
	sh.no_counter = true
	var cast := XTianqiWeakB1B._copy(rec, sh)
	cast.tpGain = 0
	return XTianqiWeakB1B._derive(logic, a, cast, targets)


## 六条都记下这一根真执行了、是不是道具（道具号和技能号会撞）、伤不伤人
class Base:
	func root_skill(logic, f: Dictionary, skill) -> void:
		XTianqiWeakB5A._mark_ran(f)
		f.b3b_item = XBattleLogic.is_item(skill)
		f.b3b_dmg = skill is Dictionary and int(skill.get("damage", {}).get("type", 0)) in [1, 2, 5, 6]
		started(logic, f)

	func started(_logic, _f: Dictionary) -> void:
		pass


# ---- 别处的薄入口 ----

## XBattler._add_state 真要新挂上之前：真＝罗琳接走了，这个人不挂
static func bears(b, id: int) -> bool:
	if not (b is XActor) or _at("w9", "states", id) < 0 or b.state_ids.has(id):
		return false
	var logic = _live()
	if logic == null or not logic.actors.has(b) or not (XImportedBalance.acting_battler() is XEnemy):
		return false
	var f := XTianqiWeakAffix._frame(logic)
	if f.is_empty() or str(f.get("skill", "")).begins_with("h:") and not XTianqiWeakAffix.horsemen_permit(str(f.skill).get_slice(":", 1), "bear"):
		return false
	var a = holder(logic, "w9")
	if a != null and (XTianqiPlagueAlien.forced_state(a, id) or XAlienBattle.forced_state(a, id)):
		return false  # 终焉疫源、疫囊、囚厄让免疫失效（特性还在）：她自己也挡不住，不代受
	if a == null or is_same(a, b) or not able(logic, a) or not a.traits_set(XBattler.TRAIT_STATE_RESIST).has(id) or not XTianqiWeakAffix.take_turn(logic, a, "w9"):
		return false
	_stock(logic, a, "w9").crush = 1
	f.b3b_logs = (f.get("b3b_logs", []) as Array) + [_say("无异凡人：%s 替 %s 承受「%s」" % [_name(a), _name(b), str(XDB.rec("States", id).get("name", ""))])]
	return true


## XBattleLogic._execute_body 掷变招之前：有碎甲存着就直接出碎甲那一式；{}＝照原来掷
static func crush_form(logic, u, skill: Dictionary, forcing: bool) -> Dictionary:
	if forcing or not (u is XActor) or int(u.actor_id) != int(XTianqiWeakAffix.entry("w9").get("actor", 0)) or XBattleLogic.is_item(skill):
		return {}
	var i := _at("w9", "skills", int(skill.get("id", 0)))
	if i < 0 or not XTianqiWeakB5A.acting(logic, u, "w9") or int(_stock(logic, u, "w9").get("crush", 0)) <= 0:
		return {}
	var f := XTianqiWeakAffix._frame(logic)
	if f.is_empty() or XTianqiWeakAffix.kind(logic) != XTianqiWeakAffix.ROOT or not is_same(f.user, u):
		return {}
	f.w9 = true
	var c: Dictionary = XTianqiWeakAffix.skill_view(XDB.rec("Skills", int(_p("w9").forms[i])), u).duplicate()
	c.effects = (c.effects as Array).map(func(e):
		if int(e.code) != 21 or int(e.dataId) != _n("w9", "crush"):
			return e
		var n: Dictionary = e.duplicate()
		n.value1 = 100.0  # 命中就挂上：幸运差压不下来；对方免疫照样挂不上
		return n)
	return c


## XBattleLogic.can_use：真＝这一招此刻不能选（逆鳞：上回合被打中过，不能主动放愤怒连击）
static func blocks(logic, a, skill: Dictionary) -> bool:
	return a is XActor and int(skill.get("id", 0)) == RAGE_CAST and not XBattleLogic.is_item(skill) and int(a.actor_id) == int(XTianqiWeakAffix.entry("w27").get("actor", 0)) \
		and XTianqiWeakB5A.wears(logic, a, "w27") and int(_stock(logic, a, "w27").get("hit", -9)) == int(logic.turn) - 1


## XBattleLogic._invoke_core：真＝这一下不会被反击。还手、补放那几招；或者齐格鲁德这一根要用逆鳞还（原生反击让位）
static func stops_counter(logic, u, skill: Dictionary, t) -> bool:
	return bool(skill.get(XTianqiWeakAffix.SHAPE, {}).get("no_counter", false)) or _rage_first(logic, u, t)


static func _rage_first(logic, u, t) -> bool:
	return u is XEnemy and t is XActor and int(t.actor_id) == int(XTianqiWeakAffix.entry("w27").get("actor", 0)) and XTianqiWeakAffix.kind(logic) == XTianqiWeakAffix.ROOT \
		and not XTianqiWeakAffix._frame(logic).has("w27_native") and rage_ready(logic, t)


## XBattleLogic._counter_attack：原生反击真出了手，这一根就不再用逆鳞
static func countered(logic, t) -> void:
	if t is XActor and int(t.actor_id) == int(XTianqiWeakAffix.entry("w27").get("actor", 0)):
		var f := XTianqiWeakAffix._frame(logic) if XTianqiWeakAffix._active(logic) else {}
		if not f.is_empty():
			f.w27_native = true


## XStateEffects._break_shield：单次护盾被打掉的那一刻（状态还在身上）；by＝打掉它的人
static func shield_broken(b, id: int, by) -> void:
	if id != SHIELD and id != SAND:
		return
	var logic = _live()
	if logic == null or not logic.actors.has(b):
		return
	if id == SHIELD:
		var y = holder(logic, "w35")
		if y != null and is_same(_stock(logic, y, "w35").get("who"), b) and _from(b, id, y):
			_stock(logic, y, "w35").who = null
			_stock(logic, y, "w35").due = true
		return
	var s = holder(logic, "w39")
	if s == null or not (_stock(logic, s, "w39").get("who", []) as Array).has(b) or not _from(b, id, s):
		return
	var st := _stock(logic, s, "w39")
	st.who = (st.who as Array).filter(func(x): return not is_same(x, b))
	st.broken = int(st.get("broken", 0)) + 1
	var f := XTianqiWeakAffix._frame(logic)
	# 只认敌人自己那一根：反击打破的不还（第四节：反击不触发任何人的专属），盾照样算破了
	if by is XEnemy and not f.is_empty() and XTianqiWeakAffix.kind(logic) == XTianqiWeakAffix.ROOT and is_same(f.get("user"), by):
		f.w39 = (f.get("w39", []) as Array) + [by]


## b 身上这个状态是不是 a 给的
static func _from(b, id: int, a) -> bool:
	var o = b.state_origins.get(id)
	return o is WeakRef and is_same(o.get_ref(), a)


## XTianqiSkills.end_action 掷追加前：沙和尚护体后不接那次半伤乱舞
static func follow(logic, u, skill, cands: Array) -> Array:
	if not (skill is Dictionary) or not (u is XActor) or XBattleLogic.is_item(skill) or int(skill.get("id", 0)) != _n("w39", "guard") or not XTianqiWeakB5A.acting(logic, u, "w39"):
		return cands
	return cands.filter(func(c): return int(c[0].get("id", 0)) != DANCE)


## XBattleLogic._force_action：真＝虎姐放招带出的说唱这次不放。混乱时那一招照原样带，和返场共用每回合一次
static func mutes(logic, u, skill_id: int) -> bool:
	if skill_id != SONG or not (u is XActor) or not XTianqiWeakB5A.wears(logic, u, "w89"):
		return false
	return not bool(_stock(logic, u, "w89").get("astray", false)) or not XTianqiWeakAffix.take_turn(logic, u, "w89")


## XBattleLogic._end_turn_body：回合末补放乱舞、破盾回 TP 的那几行
static func take_logs(logic) -> Array:
	if not XTianqiWeakAffix._active(logic):
		return []
	var st := XTianqiWeakAffix._store(logic)
	var out: Array = st.get("b3b_logs", [])
	st.b3b_logs = []
	return out


static func _late(logic, logs: Array) -> void:
	var st := XTianqiWeakAffix._store(logic)
	st.b3b_logs = (st.get("b3b_logs", []) as Array) + logs


# ---- 9 罗琳「无异凡人」 ----

class Luolin extends Base:
	func started(logic, f: Dictionary) -> void:
		if bool(f.get("w9", false)):
			XTianqiWeakB3B._stock(logic, f.user, "w9").crush = 0

	func root_end(_logic, f: Dictionary) -> Array:
		var out: Array = f.get("b3b_logs", [])
		f.b3b_logs = []
		return out + ([XTianqiWeakB3B._say("无异凡人：「叛逆十字军」必定碎甲！")] if bool(f.get("w9", false)) and XTianqiWeakB5A.ran(f) else [])

	func badge(logic, b) -> String:
		return "碎甲待发" if b is XActor and int(b.actor_id) == 9 and XTianqiWeakB5A.wears(logic, b, "w9") and int(XTianqiWeakB3B._stock(logic, b, "w9").get("crush", 0)) > 0 else ""


# ---- 27 齐格鲁德「逆鳞」 ----

static func rage_ready(logic, a) -> bool:
	return XTianqiWeakB5A.wears(logic, a, "w27") and able(logic, a) and XTianqiSkills.owns(a, RAGE_CAST) and float(a.tp) >= _n("w27", "tp") and XTianqiWeakAffix.turn_count(logic, a, "w27") < 1


class Sigurd extends Base:
	func root_end(logic, f: Dictionary) -> Array:
		var a = XTianqiWeakB3B.holder(logic, "w27")
		if a == null or not XTianqiWeakB3B.struck(f, a):
			return []
		XTianqiWeakB3B._stock(logic, a, "w27").hit = int(logic.turn)
		var u = f.user
		if f.has("w27_native") or not XTianqiWeakAffix.legal(logic, u) or not XTianqiWeakB3B.rage_ready(logic, a):
			return []
		XTianqiWeakAffix.take_turn(logic, a, "w27")
		a.tp = float(a.tp) - XTianqiWeakB3B._n("w27", "tp")
		return logic.mark_views([XTianqiWeakB3B._say("逆鳞：%s 以「愤怒连击」还以颜色！" % XTianqiWeakB3B._name(a))]) \
			+ XTianqiWeakB3B.strike(logic, a, XTianqiWeakB3B.RAGE_CAST, {"pct": XTianqiWeakB3B._n("w27", "pct")}, [u, u])

	func badge(logic, b) -> String:
		return "逆鳞" if b is XActor and int(b.actor_id) == 27 and XTianqiWeakB3B.rage_ready(logic, b) else ""


# ---- 35 摇光「神盾易主」 ----

## 盾给谁：生命比例最低的队友，身上已有同名盾的往后排；没有队友＝null
static func shield_for(logic, a):
	var best = null
	for m in logic.actors:
		if is_same(m, a) or not XTianqiWeakAffix.legal(logic, m):
			continue
		if best == null:
			best = m
			continue
		var x: bool = m.state_ids.has(SHIELD)
		var y: bool = best.state_ids.has(SHIELD)
		if x != y and y or x == y and m.hp / maxf(1.0, m.mhp) < best.hp / maxf(1.0, best.mhp):
			best = m
	return best


class Yaoguang extends Base:
	func reshape(logic, f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		if XBattleLogic.is_item(skill) or int(skill.get("id", 0)) != XTianqiWeakB3B._n("w35", "skill") or not XTianqiWeakB5A.acting(logic, u, "w35"):
			return {}
		var t = XTianqiWeakB3B.shield_for(logic, u)
		if t == null:
			return {}
		var s := XTianqiWeakB3B._stock(logic, u, "w35")
		var old = s.get("who")
		if old != null and not is_same(old, t) and old.state_ids.has(XTianqiWeakB3B.SHIELD) and XTianqiWeakB3B._from(old, XTianqiWeakB3B.SHIELD, u):
			logic._state_remove(old, XTianqiWeakB3B.SHIELD)  # 场上只留 1 面
			old.param_refresh()  # 撤状态是先刷新后标脏，不补的话受击效果表里还留着旧盾，会白挡一次
		s.who = null
		f.w35 = t
		var c := XTianqiWeakB1B._copy(skill, {})
		c.tpGain = 0
		c.yepSeq = (c.yepSeq as Dictionary).duplicate(true)
		for cmd in c.yepSeq.target:
			if str(cmd[0]).to_lower() == "add state %d" % XTianqiWeakB3B.SHIELD:
				cmd[1] = ["actor %d" % logic.actors.find(t)]
		return {"skill": c, "targets": targets, "logs": [XTianqiWeakB3B._say("神盾易主：%s 将护盾交予 %s" % [XTianqiWeakB3B._name(u), XTianqiWeakB3B._name(t)])]}

	func root_end(logic, f: Dictionary) -> Array:
		var a = XTianqiWeakB3B.holder(logic, "w35")
		if a == null:
			return []
		if f.has("w35") and is_same(f.user, a) and f.w35.state_ids.has(XTianqiWeakB3B.SHIELD):
			XTianqiWeakB3B._stock(logic, a, "w35").who = f.w35
			f.w35.param_refresh()  # 序列加的状态要等本人下一次刷新才进受击效果表，不补就挡不住第一下；只重算这张表，不走整套 refresh（那会提前清 stale_state_ids）
		return XTianqiWeakB3B.repay(logic, a)

	func turn_end(logic) -> void:
		var a = XTianqiWeakB3B.holder(logic, "w35")
		if a == null:
			return
		var s := XTianqiWeakB3B._stock(logic, a, "w35")
		if s.get("who") != null and not s.who.state_ids.has(XTianqiWeakB3B.SHIELD):
			s.who = null  # 到时间自己消失的，不回 TP
		XTianqiWeakB3B._late(logic, XTianqiWeakB3B.repay(logic, a))

	func badge(logic, b) -> String:
		var a = XTianqiWeakB3B.holder(logic, "w35")
		return "神盾" if a != null and is_same(XTianqiWeakB3B._stock(logic, a, "w35").get("who"), b) and b.state_ids.has(XTianqiWeakB3B.SHIELD) else ""


## 盾被打掉欠她的 TP
static func repay(logic, a) -> Array:
	var s := _stock(logic, a, "w35")
	if not bool(s.get("due", false)):
		return []
	s.due = false
	var before := float(a.tp)
	a.tp = minf(a.max_tp(), before + _n("w35", "tp"))
	return logic.mark_views([_say("神盾易主：护盾击破，%s 回复 %d TP" % [_name(a), int(a.tp - before)])])


# ---- 39 沙和尚「流沙河神」 ----

class Sha extends Base:
	func root_end(logic, f: Dictionary) -> Array:
		var a = XTianqiWeakB3B.holder(logic, "w39")
		if a == null:
			return []
		var s := XTianqiWeakB3B._stock(logic, a, "w39")
		if XTianqiWeakB3B._did(logic, f, a, "w39", XTianqiWeakB3B._n("w39", "guard")):
			s.who = logic.actors.filter(func(m): return m.state_ids.has(XTianqiWeakB3B.SAND) and XTianqiWeakB3B._from(m, XTianqiWeakB3B.SAND, a))
			s.left = XTianqiWeakB3B._n("w39", "max")
			s.broken = 0
			return [XTianqiWeakB3B._say("流沙河神：击破沙盾者，必遭反扑")] if not (s.who as Array).is_empty() else []
		var logs := []
		for foe in f.get("w39", []):
			if int(s.get("left", 0)) <= 0 or not XTianqiWeakB3B.able(logic, a):
				break
			if not XTianqiWeakAffix.legal(logic, foe):
				continue  # 打破盾的人已经倒下：这一次作废，不占次数
			s.left = int(s.left) - 1
			logs.append(XTianqiWeakB3B._say("流沙河神：%s 反扑 %s！" % [XTianqiWeakB3B._name(a), XTianqiWeakB3B._name(foe)]))
			logs.append_array(XTianqiWeakB3B.strike(logic, a, XTianqiWeakB3B.CHARGE, {"pct": XTianqiWeakB3B._n("w39", "pct")}, [foe]))
		return logs

	## 盾都散了：一面没破才补那次乱舞（原来要学狂沙才有，没学就没得补）
	func turn_end(logic) -> void:
		var a = XTianqiWeakB3B.holder(logic, "w39")
		if a == null:
			return
		var s := XTianqiWeakB3B._stock(logic, a, "w39")
		if (s.get("who", []) as Array).is_empty() or (s.who as Array).any(func(m): return m.state_ids.has(XTianqiWeakB3B.SAND)):
			return
		s.who = []
		if int(s.get("broken", 0)) > 0 or not XTianqiSkills.owns(a, XTianqiWeakB3B._n("w39", "need")) or not XTianqiWeakB3B.able(logic, a) or logic.is_over() or logic.alive(logic.enemies).is_empty():
			return
		var st := XTianqiWeakAffix._store(logic)
		var rec := XDB.rec("Skills", XTianqiWeakB3B.DANCE)
		XTianqiWeakAffix.root_begin(logic, a, rec)
		XTianqiWeakAffix.set_kind(logic, XTianqiWeakAffix.DERIVED)
		var logs: Array = [XTianqiWeakB3B._say("流沙河神：沙盾未破，补放「流沙乱舞」")] + XTianqiWeakB3B.strike(logic, a, XTianqiWeakB3B.DANCE, {}, XTianqiSkills._follow_foes(logic, a, rec, []))
		logs.append_array(XTianqiWeakAffix._settle_fallen(logic, st))
		st.frames.pop_back()
		XTianqiWeakB3B._late(logic, logs)

	func badge(logic, b) -> String:
		if not (b is XActor) or int(b.actor_id) != 39 or not XTianqiWeakB5A.wears(logic, b, "w39"):
			return ""
		var s := XTianqiWeakB3B._stock(logic, b, "w39")
		return "反扑 %d" % int(s.left) if not (s.get("who", []) as Array).is_empty() and int(s.get("left", 0)) > 0 else ""


# ---- 54 迪昂「免疫纯体」 ----

## 身上还在的、转来的减益
static func carried(logic, a) -> Array:
	var s := _stock(logic, a, "w54")
	s.got = (s.get("got", []) as Array).filter(func(id): return a.state_ids.has(id))
	return s.got


class Dion extends Base:
	func started(logic, f: Dictionary) -> void:
		if not (f.get("user") is XEnemy) or XTianqiWeakB3B.holder(logic, "w54") == null:
			return
		f.w54 = {}
		for m in logic.actors:
			f.w54[m] = m.state_ids.duplicate()

	func root_end(logic, f: Dictionary) -> Array:
		var a = XTianqiWeakB3B.holder(logic, "w54")
		if a == null:
			return []
		if XTianqiWeakB3B._did(logic, f, a, "w54", XTianqiWeakB3B._n("w54", "skill")):
			var got := XTianqiWeakB3B.carried(logic, a)
			if got.is_empty():
				return []
			var id := int(got.pop_front())
			logic._state_remove(a, id)
			return logic.mark_views([XTianqiWeakB3B._say("免疫纯体：%s 震碎「%s」" % [XTianqiWeakB3B._name(a), str(XDB.rec("States", id).get("name", ""))])])
		if not f.has("w54") or not XTianqiWeakB3B.able(logic, a) or XTianqiWeakAffix.turn_count(logic, a, "w54") > 0 or XTianqiWeakB3B.carried(logic, a).size() >= XTianqiWeakB3B._n("w54", "max"):
			return []  # 四骑士的合成技能不进 root_skill，没有 w54 快照，一概不转
		for m in logic.actors:
			if is_same(m, a) or not XTianqiWeakAffix.legal(logic, m) or not f.w54.has(m):
				continue
			for id in m.state_ids.duplicate():
				if XTianqiWeakB3B._at("w54", "states", int(id)) < 0 or not XTianqiWeakB3B._from(m, id, f.user):
					continue
				if (f.w54[m] as Array).has(id) and not f.hits.any(func(h): return is_same(h.target, m) and (h.added as Array).has(id)):
					continue  # 早就挂着的，这一根没有再挂
				if not XTianqiWeakAffix.move_state(logic, m, a, int(id), {"allow": [id]}).ok:
					continue  # 迪昂免疫、原件去不掉：留在队友身上，看下一个
				XTianqiWeakAffix.take_turn(logic, a, "w54")
				var got := XTianqiWeakB3B.carried(logic, a)
				if not got.has(int(id)):
					got.append(int(id))
				return logic.mark_views([XTianqiWeakB3B._say("免疫纯体：%s 接过 %s 的「%s」" % [XTianqiWeakB3B._name(a), XTianqiWeakB3B._name(m), str(XDB.rec("States", int(id)).get("name", ""))])])
		return []

	func badge(logic, b) -> String:
		if not (b is XActor) or int(b.actor_id) != 54 or not XTianqiWeakB5A.wears(logic, b, "w54"):
			return ""
		var n: int = (XTianqiWeakB3B._stock(logic, b, "w54").get("got", []) as Array).filter(func(id): return b.state_ids.has(id)).size()
		return "代受 %d/%d" % [n, XTianqiWeakB3B._n("w54", "max")] if n > 0 else ""


# ---- 89 虎姐「返场」 ----

## 唱得出来：没被沉默（封了战技或魔法、封了这一招）
static func can_sing(logic, a) -> bool:
	var sealed: Array = a.traits_set(XBattler.TRAIT_STYPE_SEAL)
	return able(logic, a) and not sealed.has(1) and not sealed.has(2) and not a.traits_set(XBattler.TRAIT_SKILL_SEAL).has(SONG)


class Tiger extends Base:
	func started(logic, f: Dictionary) -> void:
		if XTianqiWeakB5A.wears(logic, f.get("user"), "w89"):
			XTianqiWeakB3B._stock(logic, f.user, "w89").astray = XTianqiWeakB5A.astray(logic, f.user)

	func root_end(logic, f: Dictionary) -> Array:
		var a = XTianqiWeakB3B.holder(logic, "w89")
		if a == null or not XTianqiWeakB3B.struck(f, a):
			return []
		XTianqiWeakB3B._stock(logic, a, "w89").hit = int(logic.turn)
		if not XTianqiSkills.owns(a, XTianqiWeakB3B._n("w89", "need")) or not XTianqiWeakB3B.can_sing(logic, a) or not XTianqiWeakAffix.take_turn(logic, a, "w89"):
			return []
		return [XTianqiWeakB3B._say("返场：%s 即兴开唱！" % XTianqiWeakB3B._name(a))] \
			+ XTianqiWeakB3B.strike(logic, a, XTianqiWeakB3B.SONG, {"heal_pct": XTianqiWeakB3B._n("w89", "guard_heal" if a.guarding else "heal")}, logic.alive(logic.actors))

	## T1029：整回合没挨过打，回合末补唱一次（治疗按 heal，不算防御那一档）
	func turn_last(logic) -> void:
		var a = XTianqiWeakB3B.holder(logic, "w89")
		if not XTianqiWeakB3B.ENCORE or a == null or int(XTianqiWeakB3B._stock(logic, a, "w89").get("hit", -9)) == int(logic.turn) or not XTianqiSkills.owns(a, XTianqiWeakB3B._n("w89", "need")) \
				or not XTianqiWeakB3B.can_sing(logic, a) or logic.is_over() or logic.alive(logic.enemies).is_empty() or not XTianqiWeakAffix.take_turn(logic, a, "w89"):
			return
		var st := XTianqiWeakAffix._store(logic)
		XTianqiWeakAffix.root_begin(logic, a, XDB.rec("Skills", XTianqiWeakB3B.SONG))
		XTianqiWeakAffix.set_kind(logic, XTianqiWeakAffix.DERIVED)
		var logs: Array = [XTianqiWeakB3B._say("返场：%s 压轴开唱！" % XTianqiWeakB3B._name(a))] \
			+ XTianqiWeakB3B.strike(logic, a, XTianqiWeakB3B.SONG, {"heal_pct": XTianqiWeakB3B._n("w89", "heal")}, logic.alive(logic.actors))
		st.frames.pop_back()
		XTianqiWeakB3B._late(logic, logs)

	func badge(logic, b) -> String:
		return "待返场" if b is XActor and int(b.actor_id) == 89 and XTianqiWeakB5A.wears(logic, b, "w89") and XTianqiSkills.owns(b, XTianqiWeakB3B._n("w89", "need")) and XTianqiWeakAffix.turn_count(logic, b, "w89") < 1 else ""
