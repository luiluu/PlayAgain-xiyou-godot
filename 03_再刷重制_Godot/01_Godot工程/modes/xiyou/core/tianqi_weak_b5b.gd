class_name XTianqiWeakB5B
extends RefCounted
## 【cc·T906·未经审查】天启篇弱者专属词条卡 5B（私密仓 重制设定/天启篇_弱者专属词条设计_v0.6 第四、五、十节；核查报告/T589_v0.6复审）。
## 三人：w48 莉娜「燃血」、w68 尤妮娅「猎杀名单」、w76 白晶晶「感染骨毒」。
## 地基在 XTianqiWeakAffix：额外费用 0B-1（extra_cost）、状态的跳和续 0B-2（倒下快照、move_state、copy_state）；数值在 weak_affix_table.json 各条的
## b5b、extra_cost 里，条目默认关。「真执行了才算、混乱时照原招打」沿用卡 5A 的 Base、ran、acting。
##
## w48（T910 重做）：主动放炎帝，根收尾进余烬：放出那一回合的余下行动，加之后 turns 回合（自然回合计，再动不缩减；余烬内再放炎帝只刷新回合、保留血焰）。
##   期间血焰未满 cap 时，光击阵／野火照常耗魔法，另付最大生命的 pct%（0B-1，replace_mp false、fallback normal），本招伤害按 cut_pct% 并蓄 1 份血焰；
##   血焰满或付不起血照常施放、不扣血不减伤。余烬内裂焱命中且有血焰时尽数引爆并散去余烬，每份对主目标派生 1 段火魔法（魔攻×mpct%，不触发追击／再次释放／玩火；
##   主目标倒下转给另一名存活敌人，无敌则止）。余烬结束、倒下、换装、战斗结束血焰清零。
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


# ---- 48 莉娜「燃血」（T910 蓄焰引爆） ----

## 余烬还剩几回合（放炎帝那一回合也算在里面，显示满数）；0＝没有
static func ember(logic, a) -> int:
	if not XTianqiWeakB5A.wears(logic, a, "w48"):
		return 0
	var until := int(XTianqiWeakAffix.stock(logic, a, "w48").get("until", -1))
	return clampi(until - int(logic.turn) + 1, 0, _n("w48", "turns"))


## 当前已蓄的血焰份数；不在余烬里恒为 0
static func blood(logic, a) -> int:
	if ember(logic, a) <= 0:
		return 0
	return clampi(int(XTianqiWeakAffix.stock(logic, a, "w48").get("blood", 0)), 0, _n("w48", "cap"))


static func blood_cap() -> int:
	return _n("w48", "cap")


## 界面、自动战斗估价：这招此刻额外付的生命与是否免掉魔法 {hp, replace_mp}；没触发＝{hp: 0, replace_mp: false}
static func hp_cost_info(logic, a, skill) -> Dictionary:
	if logic == null or not (a is XActor) or not (skill is Dictionary):
		return {"hp": 0, "replace_mp": false}
	var ex := XTianqiWeakAffix.extra_cost_of(logic, a, skill)
	if ex.is_empty() or str(ex.kind) != "hp" or not bool(ex.affordable):
		return {"hp": 0, "replace_mp": false}
	return {"hp": int(ex.amount), "replace_mp": bool(ex.replace_mp)}


## 兼容旧接口：魔法换成生命时返回血费，否则 0
static func hp_instead(logic, a, skill) -> int:
	var info := hp_cost_info(logic, a, skill)
	return int(info.hp) if bool(info.replace_mp) else 0


## 实读 w48 的余烬／血焰说明数据（卡面弹窗 XTianqiStateTip 与战斗状态页 XPartyStatusPanel 共用一份）
static func term_info(term: String) -> Dictionary:
	var e := XTianqiWeakAffix.entry("w48")
	if e.is_empty():
		return {}
	var p := _p("w48")
	var ec: Dictionary = e.get("extra_cost", {}) if e.get("extra_cost") is Dictionary else {}
	var turns := int(p.get("turns", 3))
	var pct := int(ec.get("pct", 5))
	var cut := int(p.get("cut_pct", 80))
	var cap := int(p.get("cap", 2))
	var mpct := int(p.get("mpct", 200))
	if term == "余烬":
		return {
			"name": "余烬",
			"kind": "增益",
			"turns": "%d 回合" % turns,
			"stack": "不叠加，再施「炎帝」刷新回合并保留血焰",
			"effect": "「光击阵」「野火」另付 %d%% 最大生命，伤害变为 %d%% 并蓄 1 份血焰（至多 %d 份）；「裂焱」命中时引爆全部血焰并散去余烬。血焰满 %d 份或生命不足时照常施展。" % [pct, cut, cap, cap],
		}
	if term == "血焰":
		return {
			"name": "血焰",
			"kind": "增益",
			"turns": "随余烬结束清零",
			"stack": "上限 %d 份" % cap,
			"effect": "「裂焱」命中时尽数引爆并散去余烬，每份对目标追击 1 段火魔法（魔攻 ×%d%%）；目标倒下则转击另一名存活敌人。余烬结束、阵亡或战后清零。" % mpct,
		}
	return {}


## 战斗状态页（XPartyStatusPanel.rows_for）：莉娜处于余烬／持血焰时补两条可查看的状态卡（不占主界面状态栏条、西游档恒空）
static func status_rows(b: XBattler) -> Array:
	var logic = XAlienBattle.active_logic()
	if logic == null or not (b is XActor) or not XTianqiWeakB5A.wears(logic, b, "w48"):
		return []
	var left := ember(logic, b)
	if left <= 0:
		return []
	var out := []
	var em := term_info("余烬")
	if not em.is_empty():
		out.append({"id": "tq_w48_ember", "name": "余烬", "icon": 0, "kind": "增益", "stack": 1,
			"duration": "%d回合" % left, "description": str(em.effect)})
	var bl := blood(logic, b)
	if bl > 0:
		var bt := term_info("血焰")
		if not bt.is_empty():
			out.append({"id": "tq_w48_blood", "name": "血焰", "icon": 0, "kind": "增益", "stack": bl,
				"duration": "%d回合" % left, "description": str(bt.effect)})
	return out


## 智能选招（XSmartAI.choose）：戴着燃血时走「先裂焱→炎帝→凡技蓄焰×2→裂焱引爆」顺序，返回本回合暂缓施放的技能号列表
static func ai_hold(logic, a, candidates: Array, long_fight: bool) -> Array:
	if not XTianqiWeakB5A.acting(logic, a, "w48"):
		return []
	var yandi := _n("w48", "skill")
	var burst := _n("w48", "burst")
	var cap := _n("w48", "cap")
	var has_skill := func(sid: int) -> bool:
		return candidates.any(func(c): return not bool(c.get("item", false)) and int(c.rec.get("id", 0)) == sid)
	var left := ember(logic, a)
	if left <= 0:
		# 不在余烬中且非一招收尾：裂焱和炎帝都就绪先放裂焱；裂焱已在冷却且炎帝就绪则立刻放炎帝进余烬
		if long_fight and has_skill.call(yandi):
			var fs := (_p("w48").get("fillers", []) as Array).map(func(x): return int(x))
			return fs + [yandi] if has_skill.call(burst) else fs
		return []
	var cur := blood(logic, a)
	var has_charge := false
	for c in candidates:
		if bool(c.get("item", false)):
			continue
		var sid := int(c.rec.get("id", 0))
		if _is("w48", "fillers", sid) and int(hp_cost_info(logic, a, c.rec).hp) > 0:
			has_charge = true
			break
	# 血焰已满或余烬只剩最后 1 回合且已有血焰：裂焱就绪就立刻引爆，暂缓凡技和炎帝
	if cur > 0 and (cur >= cap or left == 1) and has_skill.call(burst):
		return (_p("w48").get("fillers", []) as Array).map(func(x): return int(x)) + [yandi]
	# 余烬还有至少 2 回合、血焰未满且付得起血放凡技：先用凡技蓄焰，暂缓裂焱和炎帝
	if left >= 2 and cur < cap and has_charge:
		return [burst, yandi]
	return []


## 构造血焰引爆的单段火魔法记录：吃火抗、魔抗、火伤加成，无额外状态、无行动序列、不触发追击／玩火／再次释放
static func _blood_cast() -> Dictionary:
	var base: Dictionary = XDB.rec("Skills", _n("w48", "burst")).duplicate(true)
	base.effects = []
	base.erase("yepSeq")
	base.repeats = 1
	return XTianqiWeakB1B._copy(base, {"stats": {"mat": _n("w48", "mpct") / 100.0}})


static func _detonate_target(logic, main):
	if main is XEnemy and XTianqiWeakAffix.legal(logic, main):
		return main
	for e in logic.enemies:
		if XTianqiWeakAffix.legal(logic, e):
			return e
	return null


class Ember extends XTianqiWeakB5A.Base:
	func extra_cost_on(logic, a, _skill, _target) -> bool:
		return XTianqiWeakB5B.ember(logic, a) > 0 and XTianqiWeakB5A.acting(logic, a, "w48") and XTianqiWeakB5B.blood(logic, a) < XTianqiWeakB5B._n("w48", "cap")

	func reshape(logic, _f: Dictionary, u, skill: Dictionary, targets: Array) -> Dictionary:
		if XBattleLogic.is_item(skill) or not XTianqiWeakB5A.acting(logic, u, "w48") or not XTianqiWeakB5B._is("w48", "fillers", int(skill.get("id", 0))):
			return {}
		var ex := XTianqiWeakAffix.extra_paid(logic)
		if str(ex.get("key", "")) != "w48":
			return {}
		return {"skill": XTianqiWeakB1B._copy(skill, {"pct": XTianqiWeakB5B._n("w48", "cut_pct")}), "targets": targets, "logs": []}

	func root_end(logic, f: Dictionary) -> Array:
		var u = f.get("user")
		if not XTianqiWeakB5A.ran(f) or not XTianqiWeakB5A.acting(logic, u, "w48"):
			return []
		var sid := XTianqiWeakB5A._sid(f)
		var s := XTianqiWeakAffix.stock(logic, u, "w48")
		if sid == XTianqiWeakB5B._n("w48", "skill"):
			var n := XTianqiWeakB5B._n("w48", "turns")
			var had := XTianqiWeakB5B.ember(logic, u) > 0
			var cap := XTianqiWeakB5B._n("w48", "cap")
			s.until = int(logic.turn) + n
			s.blood = mini(int(s.get("blood", 0)), cap) if had else 0
			return [XTianqiWeakAffix.say("燃血：余烬 %d 回合" % n)]
		if XTianqiWeakB5B._is("w48", "fillers", sid):
			if XTianqiWeakB5B.ember(logic, u) <= 0 or str(f.get("extra", {}).get("key", "")) != "w48":
				return []
			var cap := XTianqiWeakB5B._n("w48", "cap")
			var cur := mini(cap, int(s.get("blood", 0)) + 1)
			s.blood = cur
			return [XTianqiWeakAffix.say("燃血：蓄得血焰（%d/%d）" % [cur, cap])]
		if sid == XTianqiWeakB5B._n("w48", "burst"):
			var cur := XTianqiWeakB5B.blood(logic, u)
			if cur <= 0 or (f.get("hits", []) as Array).is_empty():
				return []
			s.erase("blood")
			s.erase("until")
			var cast := XTianqiWeakB5B._blood_cast()
			var logs := [XTianqiWeakAffix.say("燃血：引爆 %d 份血焰！" % cur)]
			var main = f.get("main")
			for _i in range(cur):
				if not u.is_alive():
					break
				var t = XTianqiWeakB5B._detonate_target(logic, main)
				if t == null:
					break
				logs.append_array(XTianqiWeakB1B._derive(logic, u, cast, [t]))
			return logs
		return []

	func turn_end(logic) -> void:
		for a in logic.actors:
			if not XTianqiWeakB5A.wears(logic, a, "w48"):
				continue
			var s := XTianqiWeakAffix.stock(logic, a, "w48")
			if s.has("until") and int(s.until) <= int(logic.turn):
				s.erase("until")
				s.erase("blood")

	func badge(logic, b) -> String:
		var n := XTianqiWeakB5B.ember(logic, b)
		if n <= 0:
			return ""
		var bl := XTianqiWeakB5B.blood(logic, b)
		return "余烬 %d · 血焰 %d/%d" % [n, bl, XTianqiWeakB5B._n("w48", "cap")] if bl > 0 else "余烬 %d" % n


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
