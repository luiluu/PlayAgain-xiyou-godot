extends Node
## T865 启封卡面与实放对账（常驻）：会放、能放的主动攻击招对着三个木桩各实放一遍，卡面写的段数、目标、倍率和实际不一致就红。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const STAND_IN := 3
var results: Array = []
var kit


func _ready() -> void:
	kit = Kit.new("xiyou_tianqi_card_cast")
	_run.call_deferred()


func _solo(id: int) -> XState:
	var st := XState.new_game(XTianqi.legacy_of("zhengdao"), id, [])
	st.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": "zhengdao", "lineup": [id]}
	st.random_master = XRandomStream.hex64(20261222 + id)
	seed(20261222 + id)
	st.set_variable(20, 36)
	st.actor_max_level = 99
	XState.current = st
	st.party.erase(id)
	XTianqi._joining = true
	st.add_actor(id)
	XTianqi._joining = false
	while st.battle_slots.size() < 5:
		st.battle_slots.append(0)
	for i in 5:
		st.set_battle_slot(i, id if i == 0 else 0)
	return st


func _refs(v, acc: Dictionary) -> void:
	if v is Dictionary:
		for k in v:
			if str(k) in ["cast", "learn", "skill", "skill_id", "to"] and typeof(v[k]) in [TYPE_INT, TYPE_FLOAT]:
				acc[int(v[k])] = true
			elif str(k) == "skills" and v[k] is Array and v.has("need"):
				for x in v[k]:
					acc[int(x)] = true
			else:
				_refs(v[k], acc)
	elif v is Array:
		for x in v:
			_refs(x, acc)


## {角色号: [技能号]}：开放角色自己会的（升级、进阶、特性、卡上写归属的）＋带出来的招＋通用书、秘籍
func _wanted() -> Dictionary:
	var own := {}  # 技能号 → 角色号
	var seen := {}
	var put := func(sid: int, who: int) -> void:
		if not own.has(sid):
			own[sid] = who
	var actors: Dictionary = XTianqiSkills.data().get("actors", {})
	var cards: Dictionary = XTianqiSkills.data().get("skills", {})
	var by := {}
	for k in cards:
		if cards[k] is Dictionary and typeof(cards[k].get("actor")) in [TYPE_INT, TYPE_FLOAT]:
			by.get_or_add(int(cards[k].actor), []).append(int(k))
	for id in range(1, XDB.table("Actors").size()):
		if XTianqi._disabled(id) or (XTianqiSkills.tier_of(id, true) == "" and id != XGojo.ACTOR):
			continue
		var r := XDB.rec("Actors", id)
		if str(r.get("name", "")) == "":
			continue
		seen[id] = true
		var st := _solo(id)
		var a := st.actor(id)
		var ids: Array = a.skill_ids.duplicate()
		var cls := XDB.rec("Classes", a.class_id)
		for l in XTianqiSkills.learnings(a, cls.get("learnings", [])):
			ids.append(int(l.skillId))
		for t in [r, cls]:
			for tr in t.get("traits", []):
				if int(tr.code) == 43:
					ids.append(int(tr.dataId))
		for av in XAdvance.rows():
			if int(av.actor) == id:
				for v in av.learn:
					ids.append(int(v))
		var acc := {}
		_refs(actors.get(str(id), {}), acc)
		ids.append_array(acc.keys())
		ids.append_array(by.get(id, []))
		while not ids.is_empty():
			var sid := int(ids.pop_back())
			if sid <= 0 or own.get(sid, 0) == id:
				continue
			if cards.get(str(sid), {}) is Dictionary and typeof(cards.get(str(sid), {}).get("actor")) in [TYPE_INT, TYPE_FLOAT] and int(cards[str(sid)].actor) != id:
				continue
			if own.has(sid):
				continue
			own[sid] = id
			var rec := XDB.rec("Skills", sid)
			var a2 := {}
			_refs(XTianqiSkills.spec(sid), a2)
			for m in RegEx.create_from_string("(?i)<(?:ChangeTo\\[\\d+\\]|Replace Attack|Attack Replace|Change To \\d+)\\s*:?\\s*(\\d+)|<ChangeTo\\[(\\d+)\\]|forceAction\\s*\\(\\s*(\\d+)").search_all(str(rec.get("note", ""))):
				for g in 3:
					if m.get_string(g + 1) != "":
						a2[int(m.get_string(g + 1))] = true
			ids.append_array(a2.keys())
	for tab in [XTianqiGeneralBooks.data().get("skills", {}), XTianqiSecrets.data().get("skills", {})]:
		for k in tab:
			if str(k).is_valid_int():
				put.call(int(k), STAND_IN)
	var out := {}
	for sid in own:
		var r := XDB.rec("Skills", sid)
		if r.is_empty() or str(r.get("name", "")).strip_edges() == "" or not int(r.get("damage", {}).get("type", 0)) in [1, 5] or not int(r.get("scope", 0)) in range(1, 7) or int(r.get("occasion", 0)) == 3:
			continue
		out.get_or_add(own[sid], []).append(sid)
	return out


## 一个有三个敌人的敌群，全是非首领小怪
func _stump() -> int:
	for t in range(1, 1200):
		var ms: Array = XDB.rec("Troops", t).get("members", [])
		if ms.size() != 3 or ms.any(func(m): return bool(m.get("hidden", false)) or XGuardianRework.floor_of(int(m.enemyId)) > 0 or XEnemy.boss_id(int(m.enemyId)) or str(XDB.rec("Enemies", int(m.enemyId)).get("name", "")) == ""):
			continue
		return t
	return 1


func _pin_def(e) -> void:
	for i in [3, 5]:
		for _n in 6:
			e.param_mark_dirty()
			e.param_refresh()
			var cur := float(e.param(i))
			if absf(cur - 100.0) < 1.0:
				break
			var raw := float(e.param_base_unscaled(i)) + float(e.added_params.get(i, 0.0))
			var f := cur / raw if raw > 0.0 and cur > 0.0 else 1.0
			e.add_param(i, (100.0 - cur) / maxf(1e-6, f))
	e.param_mark_dirty()
	e.param_refresh()


func _hits(logs, logic, acc: Array) -> void:
	for x in logs:
		if x is Array:
			_hits(x, logic, acc)
		elif x is Dictionary and str(x.get("type", "")) == "hit" and not bool(x.get("reflected", false)) and x.get("user") is XActor:
			var at: int = logic.enemies.find(x.get("target"))
			acc.append([int(x.get("skill", {}).get("id", 0)), at, roundi(absf(float(x.get("shown", {}).get("hp", 0.0)) + float(x.get("hit_extra", 0.0))))])


func _cast(st: XState, a: XActor, sk: Dictionary, troop: int, n: int) -> Array:
	var logic := XBattleLogic.new()
	logic.setup(troop, st, XBattleRandom.create(str(st.random_master) + str(n)))
	for e in logic.enemies:
		e.add_param(0, 1.0e12)
		_pin_def(e)
		e.hp = e.mhp
	a.hp = a.mhp
	a.mp = a.mmp
	a.tp = 0
	var segs := []
	XStateEffects.force_critical = true
	_hits(logic.execute(a, sk, logic.enemies[0], true), logic, segs)
	XStateEffects.force_critical = false
	XSukuna.cast = {}
	logic.end_battle(0)
	return segs


static var _esc := RegEx.create_from_string("(?i)\\\\[a-z]+\\[[^\\]]*\\]|\\\\[a-z{}!.|^<>]")


func _card(rec: Dictionary) -> Array:
	var out := []
	for row in XHelpCard.content(rec, "skill", false, 4000.0):
		var t := _esc.sub(str(row[0]), "", true).strip_edges()
		if t != "":
			out.append(t)
	return out


func _measure() -> Dictionary:
	var rows := {}
	var troop := _stump()
	var want := _wanted()
	for id in want:
		var st := _solo(id)
		var a := st.actor(id)
		a.change_level_mv(99)
		for i in a.equips.size():
			a.equips[i] = null
		for sid in want[id]:
			var sk := XDB.rec("Skills", sid).duplicate(true)
			sk.damage["variance"] = 0
			sk.damage["elementId"] = 0
			sk.hitType = 0
			var only: Array[int] = [sid]
			a.read_touch()
			a.skill_ids = only
			a.refresh_passive()
			var row := {"actor": id, "name": str(sk.name), "scope": int(sk.scope), "card": _card(XDB.rec("Skills", sid)), "runs": [], "spec": XTianqiSkills.spec(sid) if XTianqiSkills.has(sid) else XTianqiGeneralBooks.spec(sid), "params": range(8).map(func(i): return a.param(i)), "seq": sk.get("yepSeq", {}), "rep": int(sk.get("repeats", 1))}
			for n in 2:
				row.runs.append(_cast(st, a, sk, troop, n))
			rows[str(sid)] = row
		print("CAST ", id, " ", want[id].size())
	return rows



# ---- 卡面怎么读 ----

const NUM := "(\\d+(?:\\.\\d+)?|[一二两俩双三四五六七八九十]+)"
const CNUM := {"一": 1, "二": 2, "两": 2, "俩": 2, "双": 2, "三": 3, "四": 4, "五": 5, "六": 6, "七": 7, "八": 8, "九": 9}
static var _seg := RegEx.create_from_string("(?<![第每最追加外共满前后打到出一二两三四五六七八九十])" + NUM + "\\s*(?:段(?!数)|刀|剑|箭|拳|连击|连斩|次攻击)(?![式主])")
static var _seg2 := RegEx.create_from_string("(?:连续攻击|攻击|分|随机攻击|随机释放)\\s*" + NUM + "\\s*次")
static var _panel := RegEx.create_from_string("段数：(\\d+)")
static var _pick := RegEx.create_from_string("随机(?:攻击|释放|斩击)?\\s*" + NUM + "\\s*(?:个(?:敌人|目标)|名敌人|次|段|箭|道)")
static var _each := RegEx.create_from_string("(?:各|每次|每道)\\s*(?:斩)?" + NUM + "\\s*段")
static var _cond := RegEx.create_from_string("再释放|再放|追加|额外|另外|随后|之后|觉醒|习得|学会|学了|若|时|几率|概率|多[一两]段|每多|强化后|进阶|级起|时分|满|达到|\\+\\d段")
static var _paren := RegEx.create_from_string("（[^（）]*(?:级|学会|习得|概率|时|最多|强化)[^（）]*）")
static var _target := RegEx.create_from_string("^(?:伤害属性.*?|.*\\s)?目标[：:](.*?)(?=命中[：:]|暴击[：:]|伤害[：:]|消耗[：:]|$)")


static func _n(t: String) -> int:
	if t.is_valid_float():
		return int(t.to_float())
	if t.contains("十"):
		var p := t.split("十")
		return int(CNUM.get(p[0], 1)) * 10 + int(CNUM.get(p[1], 0))
	return int(CNUM.get(t, 0))


## 卡面 → {target 目标行, cls 目标行归类, text 正文归类, segs 写到的每一个段数, pick 随机几次, spread 写了波及}
static func read_card(card: Array) -> Dictionary:
	var out := {"target": "", "cls": "", "all": false, "spread": false, "segs": [], "pick": 0, "each": 0}
	for i in range(1, card.size()):
		var ln := str(card[i])
		var m := _target.search(ln)
		if m != null and out.target == "":
			out.target = m.get_string(1).strip_edges()
			_read_clause(out.target, out)
			continue
		m = _panel.search(ln)
		if m != null and not ln.begins_with("效果"):
			_put(out.segs, int(m.get_string(1)))
			continue
		if not (ln.begins_with("效果") or ln.begins_with("伤害：")):
			continue
		if RegEx.create_from_string("其他敌人|其余|所有敌人再|溅射|扩散|波及").search(ln) != null:
			out.spread = true
		ln = _paren.sub(ln, "", true)
		for c in ln.replace("伤害：", "").replace("效果：", "").replace("。", "；").split("；"):
			if _cond.search(c) != null and not c.strip_edges().begins_with("每段"):
				continue
			if RegEx.create_from_string("全体|每个敌人|所有敌人|群体").search(c) != null:
				out.all = true
			_read_clause(c, out)
	var t: String = out.target
	out.cls = "random" if t.contains("随机") else "all" if RegEx.create_from_string("全体|群体|所有敌人").search(t) != null else "one" if RegEx.create_from_string("单|攻击1次").search(t) != null else ""
	return out


static func _put(list: Array, n: int) -> void:
	if n > 0 and not list.has(n):
		list.append(n)


static func _read_clause(c: String, out: Dictionary) -> void:
	var p := _pick.search(c)
	if p != null:
		out.pick = maxi(out.pick, _n(p.get_string(1)))
		c = c.replace(p.get_string(0), "")
	var e := _each.search(c)
	if e != null:
		out.each = _n(e.get_string(1))
		c = c.replace(e.get_string(0), "")
	for re in [_seg, _seg2]:
		for m in re.search_all(c):
			_put(out.segs, _n(m.get_string(1)))


const STAT_IDX := {"物理攻击": 2, "物攻": 2, "魔法攻击": 4, "魔攻": 4, "物理防御": 3, "物防": 3, "魔法防御": 5, "魔防": 5, "敏捷": 6, "幸运": 7, "生命上限": 0, "最大生命": 0, "魔法上限": 1, "最大MP": 1}
const NAMES := "(?:物理攻击|物攻|魔法攻击|魔攻|物理防御|物防|魔法防御|魔防|敏捷|幸运|生命上限|最大生命|魔法上限|最大MP|双防|双攻)"
static var _term := RegEx.create_from_string("(（?)(" + NAMES + "(?:[、＋]" + NAMES + ")*)(）?)\\s*(取高|各)?\\s*(?:×|的)?\\s*(\\d+(?:\\.\\d+)?)?\\s*(%|倍)?")


## 卡面伤害行 → {v 按 params 算出来的一段（或合计）数, total 写的是不是合计}；读不出为空
static func read_damage(card: Array, params: Array) -> Dictionary:
	for i in range(1, card.size()):
		var ln := str(card[i]).replace("（满级；1 级一半）", "")
		if not (ln.begins_with("伤害：") or (ln.begins_with("效果") and RegEx.create_from_string("造成" + NAMES).search(ln) != null)):
			continue
		for c in ln.split("；"):
			var v := 0.0
			var last := -1
			for m in _term.search_all(c):
				if last >= 0 and not c.substr(last, m.get_start() - last).strip_edges() in ["", "＋", "+"]:
					break
				last = m.get_end()
				var names := RegEx.create_from_string(NAMES).search_all(m.get_string(2)).map(func(x): return x.get_string(0))
				var idx := []
				for n in names:
					idx.append_array([3, 5] if n == "双防" else [2, 4] if n == "双攻" else [STAT_IDX[n]])
				var k := m.get_string(5).to_float() if m.get_string(5) != "" else 1.0
				if m.get_string(6) == "%":
					k /= 100.0
				var vals := idx.map(func(x): return float(params[x]))
				if m.get_string(4) == "取高":
					v += k * float(vals.max())
				elif m.get_string(4) == "各" or m.get_string(1) != "" or idx.size() == 1 or m.get_string(2).contains("、"):
					v += k * float(vals.reduce(func(x, y): return x + y, 0.0))
				else:  # 物攻＋生命上限×2%：前面的按 1 倍
					v += k * float(vals.back())
					for x in vals.slice(0, -1):
						v += x
			if v > 0.0:
				var head := c.substr(0, _term.search(c).get_start())
				return {"v": v, "total": head.contains("合计")}
	return {}


# ---- 对账 ----

## 实放两遍里取自己段数少的那遍（避开随机再放）；全换成了同一个变招时按变招数
static func own_hits(sid: int, runs: Array) -> Array:
	var best: Array = []
	for run in runs:
		var ids := {}
		for h in run:
			ids[int(h[0])] = true
		var own: Array = run.filter(func(h): return int(h[0]) == sid)
		if own.is_empty() and ids.size() == 1:
			own = run
		if best.is_empty() or (not own.is_empty() and own.size() < best.size()):
			best = own
	return best


static func judge(sid: int, row: Dictionary) -> Array:
	var bad := []
	var own := own_hits(sid, row.runs)
	if own.is_empty():
		return ["放出来没有伤害"]
	if own.any(func(h): return int(h[1]) < 0):
		bad.append("打到自己人")
	var n := [0, 0, 0]
	for h in own:
		if int(h[1]) >= 0:
			n[int(h[1])] += 1
	var c := read_card(row.card)
	var random: bool = int(row.scope) in [3, 4, 5, 6]
	var cls: String = "random" if random else "all" if n[1] > 0 and n[2] > 0 else "one" if n[1] + n[2] == 0 else "some"
	var said: String = "random" if c.pick > 0 else "all" if c.all else "one"
	var real := "%s %s" % [cls, n]
	if cls == "all" and c.spread and c.cls in ["one", ""]:
		pass  # 单体主目标＋波及其他人
	elif c.cls != "" and c.cls != cls:
		bad.append("目标行写「%s」，实际 %s" % [c.target, real])
	elif said != cls and c.cls == "":
		bad.append("正文没写清打谁，实际 %s" % real)
	var main: int = n[0]
	if random:
		main = n[0] + n[1] + n[2]
		var want: int = maxi(1, c.pick) * maxi(1, c.each)
		if main != want:
			bad.append("写随机 %d 次、每次 %d 段，实际共 %d 段" % [c.pick, maxi(1, c.each), main])
	else:
		if c.segs.is_empty() and c.each == 0:
			if main != 1:
				bad.append("没写段数，实际 %d 段" % main)
		for s in c.segs + ([c.each] if c.each > 0 else []):
			if int(s) != main:
				bad.append("写 %d 段，实际 %d 段" % [s, main])
	return bad


func _run() -> void:
	XTianqiSegAlien.ENABLED = false
	Kit.new_game("zhengdao")
	var rows: Dictionary
	if OS.has_environment("T865_ROWS"):
		rows = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("T865_ROWS")))
	else:
		rows = _measure()
	if OS.has_environment("T865_OUT"):
		var f := FileAccess.open(OS.get_environment("T865_OUT"), FileAccess.WRITE)
		f.store_string(JSON.stringify(rows))
		f.close()
	var per := {}
	for k in rows:
		var row: Dictionary = rows[k]
		row["bad"] = judge(int(k), row)
		row["own"] = own_hits(int(k), row.runs)
		var d := read_damage(row.card, row.params)
		var mine: Array = row.own.filter(func(h): return int(h[1]) == 0)
		if mine.is_empty():
			mine = row.own
		if d.is_empty() or mine.is_empty():
			row["k"] = -1.0
			continue
		var got := 0.0
		if d.total:
			for h in mine:
				got += float(h[2])
		else:
			got = float(mine[0][2])
		row["k"] = got / float(d.v)
		per.get_or_add(int(row.actor), []).append(row.k)
	var mid := {}
	for a in per:
		per[a].sort()
		mid[a] = per[a][per[a].size() / 2]
	for k in rows:
		var row: Dictionary = rows[k]
		if row.k < 0.0:
			row["bad"].append("伤害行读不出倍率")
		elif absf(row.k / mid[int(row.actor)] - 1.0) > 0.04:
			row["bad"].append("倍率和实际差 ×%.3f" % (row.k / mid[int(row.actor)]))
		if not row.bad.is_empty():
			print("BAD %s %d %s | %s | %s" % [k, int(row.actor), row.name, "；".join(row.bad), " / ".join(row.card.slice(1).filter(func(l): return RegEx.create_from_string("目标：|段数：|^效果|^伤害：").search(l) != null))])
	print("MID ", mid)
	kit.teardown()
	get_tree().quit(0)
