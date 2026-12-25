class_name XTianqiWeakB5B
extends RefCounted
## 【cc·T906·未经审查】天启篇弱者专属词条卡 5B（私密仓 重制设定/天启篇_弱者专属词条设计_v0.6 第四、五、十节；核查报告/T589_v0.6复审）。
## 三人：w48 莉娜「燃血」、w68 尤妮娅「猎杀名单」、w76 白晶晶「感染骨毒」。
## 地基在 XTianqiWeakAffix：额外费用 0B-1（extra_cost）、状态的跳和续 0B-2（倒下快照、move_state、copy_state）；数值在 weak_affix_table.json 各条的
## b5b、extra_cost 里，条目默认关。「真执行了才算、混乱时照原招打」沿用卡 5A 的 Base、ran、acting。
##
## w48：主动放炎帝，根收尾进余烬：放出那一回合的余下行动，加之后 turns 回合。期间 extra_cost.skills 那几招付最大生命的 pct%，不耗魔法；
##   付不起改回付魔法，魔法也不够就跳过（0B-1）。余烬记在本场库存，倒下、换装、战斗结束由地基清。
## w68：箭雨只给一人上印记（选目标那一刻定：已带着的那名，没有就生命最高的），场上只留一个。带印记的真倒下：印记照搬剩余回合跳到生命最高的敌人，
##   每回合一次。有印记时狩神三箭全射向他；第四箭接着打这次打到的人，自然也是他。印记只认尤妮娅上的，别人上的同名印记不管。
## w76：毒爆主目标带骨毒、场上还有别的敌人：每层加成改成 stack_pct%；收尾时引爆几层就给几名别的敌人各染 1 层（至多 max 人，层数少的先染）。
##   只剩一名敌人照原样。染上的来源算她，重新计 3 回合，首领照首领规则折。

static var _installed := false


static func install() -> void:
	if _installed:
		return
	_installed = true
	XTianqiWeakAffix.register("w48", Ember.new())
	XTianqiWeakAffix.register("w68", Hunt.new())
	XTianqiWeakAffix.register("w76", Plague.new())


static func _p(key: String) -> Dictionary:
	var p = XTianqiWeakAffix.entry(key).get("b5b", {})
	return p if p is Dictionary else {}


static func _n(key: String, name: String) -> int:
	return int(_p(key).get(name, 0))


static func _is(key: String, name: String, id: int) -> bool:
	return (_p(key).get(name, []) as Array).any(func(x): return int(x) == id)


# ---- 48 莉娜「燃血」 ----

## 余烬还剩几回合（放炎帝那一回合也算在里面，显示满数）；0＝没有
static func ember(logic, a) -> int:
	if not XTianqiWeakB5A.wears(logic, a, "w48"):
		return 0
	var until := int(XTianqiWeakAffix.stock(logic, a, "w48").get("until", -1))
	return clampi(until - int(logic.turn) + 1, 0, _n("w48", "turns"))


## 界面、自动战斗估价：这招此刻的魔法换成多少生命；0＝没换（照常显示魔法）
static func hp_instead(logic, a, skill) -> int:
	if logic == null or not (a is XActor) or not (skill is Dictionary):
		return 0
	var ex := XTianqiWeakAffix.extra_cost_of(logic, a, skill)
	return int(ex.amount) if not ex.is_empty() and str(ex.kind) == "hp" and bool(ex.replace_mp) and bool(ex.affordable) else 0


class Ember extends XTianqiWeakB5A.Base:
	func extra_cost_on(logic, a, _skill, _target) -> bool:
		return XTianqiWeakB5B.ember(logic, a) > 0 and XTianqiWeakB5A.acting(logic, a, "w48")

	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		if not XTianqiWeakB5A.ran(f) or not XTianqiWeakB5A.acting(logic, u, "w48") or XTianqiWeakB5A._sid(f) != XTianqiWeakB5B._n("w48", "skill"):
			return []
		var n := XTianqiWeakB5B._n("w48", "turns")
		XTianqiWeakAffix.stock(logic, u, "w48").until = int(logic.turn) + n
		return [XTianqiWeakAffix.say("燃血：余烬 %d 回合" % n)]

	func badge(logic, b) -> String:
		var n := XTianqiWeakB5B.ember(logic, b)
		return "余烬 %d" % n if n > 0 else ""


# ---- 68 尤妮娅「猎杀名单」 ----

## 这一条印记是不是她上的；没有来源的（开局挂上时没有行动者）也算她的
static func _hers(origin, a) -> bool:
	var by = origin.get_ref() if origin is WeakRef else null
	return by == null or is_same(by, a)


static func marked(logic, a) -> Array:
	var id := _n("w68", "state")
	return logic.enemies.filter(func(e): return e.state_ids.has(id) and _hers(e.state_origins.get(id), a) and XTianqiWeakAffix.legal(logic, e))


## 该盯谁：已带印记的（混乱时照原招上过好几个，取生命最高的那个），没有就生命最高的
static func prey(logic, a):
	var m := marked(logic, a)
	return XTianqiWeakB5A._strongest(m if not m.is_empty() else logic.enemies.filter(func(e): return XTianqiWeakAffix.legal(logic, e)))


## 场上只留 keep 身上那一个
static func _only(logic, a, keep) -> void:
	for e in marked(logic, a):
		if not is_same(e, keep):
			logic._state_remove(e, _n("w68", "state"))


## XTianqiSkills._on_hit 上状态那一行之前：真＝这个目标这次不上印记
static func skips_mark(logic, u, skill_id: int, row: Dictionary, t) -> bool:
	if not (u is XActor) or skill_id != _n("w68", "rain") or int(row.get("state", 0)) != _n("w68", "state") or not XTianqiWeakB5A.acting(logic, u, "w68"):
		return false
	var f := XTianqiWeakAffix._frame(logic)
	return not is_same(f.get("w68") if f.has("w68") else prey(logic, u), t)


class Hunt extends XTianqiWeakB5A.Base:
	func reshape(logic, f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		if XBattleLogic.is_item(skill) or not XTianqiWeakB5A.acting(logic, u, "w68"):
			return {}
		var id := int(skill.get("id", 0))
		if id == XTianqiWeakB5B._n("w68", "rain"):
			f.w68 = XTianqiWeakB5B.prey(logic, u)
			f.w68_new = XTianqiWeakB5B.marked(logic, u).is_empty()
			return {}
		if id != XTianqiWeakB5B._n("w68", "arrows") or targets.is_empty() or XTianqiWeakB5B.marked(logic, u).is_empty():
			return {}
		var t = XTianqiWeakB5B.prey(logic, u)
		return {"skill": skill, "targets": targets.map(func(_x): return t), "logs": [XTianqiWeakAffix.say("猎杀名单：三箭尽追 %s" % XTianqiWeakB5A._name(t))]}

	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		if not f.has("w68") or not XTianqiWeakB5A.ran(f) or not XTianqiWeakB5A.acting(logic, u, "w68") or not XTianqiSkills.owns(u, XTianqiWeakB5B._n("w68", "need")):
			return []
		if XTianqiWeakB5B.marked(logic, u).is_empty():  # 定好的那人躲开了、或没上印记就倒了：换打中的人里生命最高的
			var t = XTianqiWeakB5A._strongest(XTianqiWeakB5A._struck(logic, f))
			if t == null:
				return []
			f.w68 = t
			var prev = XImportedBalance.acting_battler()
			XImportedBalance.set_acting(u)
			XTianqiSkills._on_hit(logic, u, XDB.rec("Skills", XTianqiWeakB5B._n("w68", "rain")), t, {})  # 照箭雨打中那一条上（洞轩多 1 回合也在里面）
			XImportedBalance.set_acting(prev)
		var list := XTianqiWeakB5B.marked(logic, u)
		if list.is_empty():
			return []
		var keep = XTianqiWeakB5B.prey(logic, u)
		XTianqiWeakB5B._only(logic, u, keep)
		return [XTianqiWeakAffix.say("猎杀名单：猎人印记锁定 %s" % XTianqiWeakB5A._name(keep))] if bool(f.w68_new) else []

	## 带印记的敌人真倒下（自动复活判过之后）：谁打倒的、尤妮娅自己能不能动都不管
	func on_fallen(logic, b, snap: Array) -> Array:
		var id := XTianqiWeakB5B._n("w68", "state")
		if not (b is XEnemy):
			return []
		for a in logic.actors:
			if not XTianqiWeakB5A.wears(logic, a, "w68") or XTianqiWeakAffix.turn_count(logic, a, "w68") > 0:
				continue
			for e in snap:
				if int(e.id) != id or not XTianqiWeakB5B._hers(e.origin, a):
					continue
				var foes: Array = logic.enemies.filter(func(x): return XTianqiWeakAffix.legal(logic, x))
				foes.sort_custom(func(x, y): return x.hp > y.hp)
				for t in foes:  # 挂不上的（免疫）让给下一名
					if XTianqiWeakAffix.move_state(logic, b, t, id, {"allow": [id], "snap": e, "hop": true}).ok:
						XTianqiWeakAffix.take_turn(logic, a, "w68")
						XTianqiWeakB5B._only(logic, a, t)
						return [XTianqiWeakAffix.say("猎杀名单：猎人印记转锁 %s" % XTianqiWeakB5A._name(t))]
		return []


# ---- 76 白晶晶「感染骨毒」 ----

static func bone(b) -> int:
	var id := _n("w76", "state")
	return maxi(1, int(b.state_data.get(XTianqiWeakAffix.STACK_KEY % id, 1))) if b is XBattler and b.state_ids.has(id) else 0


static func bone_cap(a) -> int:
	return _n("w76", "cap_more") if XTianqiSkills.owns(a, "e%d" % _n("w76", "cap_item")) else _n("w76", "cap")


class Plague extends XTianqiWeakB5A.Base:
	func reshape(logic, f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		if XBattleLogic.is_item(skill) or targets.is_empty() or not XTianqiWeakB5A.acting(logic, u, "w76") or not XTianqiWeakB5B._is("w76", "bursts", int(skill.get("id", 0))):
			return {}
		var t = targets[0]
		var n := XTianqiWeakB5B.bone(t)
		if n <= 0 or not logic.enemies.any(func(e): return not is_same(e, t) and XTianqiWeakAffix.legal(logic, e)):
			return {}
		var id := XTianqiWeakB5B._n("w76", "state")
		for e in XTianqiWeakAffix.snapshot_states(t):  # 引爆前抄一份：打完它就没了
			if int(e.id) == id:
				e.turns = int(XDB.rec("States", id).get("maxTurns", 3))
				e.origin = weakref(u)
				e.boss = false  # 新染的一层，首领从头照首领规则折一次
				f.w76 = {"n": n, "from": t, "snap": e}
		return {"skill": XTianqiWeakB1B._copy(skill, {"stack_pct": XTianqiWeakB5B._n("w76", "stack_pct")}), "targets": targets, "logs": []}

	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		if not f.has("w76") or not XTianqiWeakB5A.acting(logic, u, "w76") or XTianqiWeakAffix.hits_on(f, f.w76.from) <= 0:
			return []
		var id := XTianqiWeakB5B._n("w76", "state")
		var foes: Array = logic.enemies.filter(func(e): return not is_same(e, f.w76.from) and XTianqiWeakAffix.legal(logic, e))
		var rows := []
		for i in foes.size():
			rows.append([XTianqiWeakB5B.bone(foes[i]), i])
		rows.sort()  # 层数少的先染，一样多按站位
		var left := mini(int(f.w76.n), XTianqiWeakB5B._n("w76", "max"))
		var names := []
		for r in rows:
			if left <= 0:
				break
			var t = foes[r[1]]
			if XTianqiWeakAffix.copy_state(logic, f.w76.from, t, id, {"allow": [id], "snap": f.w76.snap, "add_stacks": true, "stacks": 1, "cap": XTianqiWeakB5B.bone_cap(u)}).ok:
				names.append(XTianqiWeakB5A._name(t))
				left -= 1
		return [XTianqiWeakAffix.say("感染骨毒：骨毒染上 %s" % "、".join(names))] if not names.is_empty() else []

	func badge(_logic, b) -> String:
		var n := XTianqiWeakB5B.bone(b) if b is XEnemy else 0
		return "骨毒 %d" % n if n > 0 else ""
