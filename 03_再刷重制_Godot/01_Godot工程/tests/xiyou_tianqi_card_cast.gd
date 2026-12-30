extends Node
## T865 启封卡面与实放对账（常驻）：会放、能放的主动攻击招对着三个木桩各实放一遍，卡面写的段数、目标、倍率和实际不一致就红。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const PCast := preload("res://tests/lib/tq_panel_cast.gd")
## 全放一遍要六分多钟，按角色分成 PARTS 份，各有一个同名带号的场景（_2～_4 只换 part）；装备卡面和关开关对照只在第 1 份里跑
const PARTS := 4
const EXTRA := 5  # 第 5 份：前四份没收进来、面板却写着伤害行的招，只核面板
@export var part := 1
const STAND_IN := 3
var results: Array = []
var total := 0
var cast_params := []  # 出手前一刻的六维（含开战就生效的加成），卡面倍率按它算
var kit


func _ready() -> void:
	kit = Kit.new("xiyou_tianqi_card_cast_%d" % part)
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
		if r.is_empty() or str(r.get("name", "")).strip_edges() == "" or not int(r.get("damage", {}).get("type", 0)) in [1, 5] or not int(r.get("scope", 0)) in range(1, 7) or int(r.get("occasion", 0)) == 3 or int(r.get("stypeId", 0)) == 4:  # 4＝被动，战斗里不列（剑一～剑八）
			continue
		out.get_or_add(own[sid], []).append(sid)
	return out


## 第 EXTRA 份专放的招：面板表里写着伤害行、上面没收进来的（装备带的、自动触发的、五条悟和芙空咩咩子自己一套的）。
## 从面板表现算，不列名单：谁新加一招伤害招，不在前四份里就自动落到这里
func _extra(base: Dictionary) -> Dictionary:
	var have := {}
	for id in base:
		for sid in base[id]:
			have[int(sid)] = true
	var who := {}
	var groups: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(XTianqiSkillLevel.PATH)).actors
	for id in groups:
		for sid in groups[id].attack:
			who[int(sid)] = int(id)
		for g in groups[id].groups:
			for sid in g.ids:
				who[int(sid)] = int(id)
	var more: Dictionary = XTianqiSkillCategory._ensure().get("extra_skills", {})
	for b in more:
		if more[b] is Dictionary:
			for sid in more[b]:
				who.get_or_add(int(sid), STAND_IN)
	var out := {}
	var made := {}
	for sid in who:
		if have.has(sid):
			continue
		var id: int = who[sid]
		var own = XTianqiSkills.spec(sid).get("actor")
		if typeof(own) in [TYPE_INT, TYPE_FLOAT]:
			id = int(own)
		if XTianqiFukong.owns_actor(id):
			id = XTianqiFukong.ACTOR_FUKONG if sid < XTianqiFukong.MM_FLYING_SPIKE else XTianqiFukong.ACTOR_MIEMIEZI
		if not made.has(id):
			made[id] = _solo(id).actor(id)
			made[id].change_level_mv(99)
		if not panel_lines(sid, made[id]).is_empty():
			out.get_or_add(id, []).append(sid)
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


const MULS := ["critical", "defense", "bonus", "terminal", "matchup", "normal", "race", "growth", "guard", "incoming", "independent", "resistance", "runeword", "runewordGuard", "suit"]


## 这一下的公式值：打出的数 shown 除掉暴击、防御、元素、终态、档位这些卡面不写的乘区。没有明细返回 0
static func bare(row: Dictionary, shown: float) -> float:
	if row.is_empty():
		return 0.0
	var m := float((row.get("pools", {}) as Dictionary).get("tier", 1.0))
	for k in MULS:
		m *= float(row.get(k, 1.0))
	return shown / m if m > 0.0 else 0.0


## 「满足条件才加」的伤害项先全摘掉，量出来的就是卡面写的底数；无条件的（always）留着
func _strip_conds() -> void:
	var actors: Dictionary = XTianqiSkills.data().get("actors", {})
	for k in actors:
		if actors[k] is Dictionary:
			actors[k].erase("conds")  # 角色被动给的加成写在被动自己的卡上
	for tab in [XTianqiSkills.data().get("skills", {}), XTianqiGeneralBooks.data().get("skills", {})]:
		for k in tab:
			var d = tab[k].get("damage") if tab[k] is Dictionary else null
			if d is Dictionary and d.get("conds") is Array:
				d["conds"] = (d.conds as Array).filter(func(c): return str(c.get("if", "")) == "always")


## 一招的波及由模块另开一个号打出来的：算回这一招
const PART_OF := {XTianqiFukongRed.SK_DIVE_SPLASH: 11508}


func _hits(logs, logic, acc: Array) -> void:
	for x in logs:
		if x is Array:
			_hits(x, logic, acc)
		elif x is Dictionary and str(x.get("type", "")) == "hit" and not bool(x.get("reflected", false)) and x.get("user") is XActor:
			var at: int = logic.enemies.find(x.get("target"))
			if OS.has_environment("T865_ROW") and at == 0:  # 调试：这一下的结算明细
				print("ROW ", x.get("skill", {}).get("id", 0), " ", JSON.stringify(x.get("best_row", {})).left(1500))
			var from := int(x.get("skill", {}).get("id", 0))
			var shown := absf(float(x.get("shown", {}).get("hp", 0.0)) + float(x.get("hit_extra", 0.0)))
			acc.append([PART_OF.get(from, from), at, roundi(shown), bare(x.get("best_row", {}), shown)])


## 要先搭场面才放得出来的招：神灶要目标被斩过、神灶：开要在领域里、黑日焚界要先准备一回合、屠苏的支援招由武器自己放
func _fire(logic, a: XActor, sk: Dictionary):
	var id := int(sk.id)
	match id:
		10232:
			XSukuna.target_data(logic.enemies[0]).charged = true
		10233:
			logic._state_add(a, XSukuna.DOMAIN)
			XSukuna.temp(a).domain = 1
			XSukuna.temp(a).prep = 1
			return XSukuna.open(logic, a)
		10151:
			logic._state_add(a, 10834)  # 蓄焰：当作上一回合已经准备好
			a.set_meta(XTianqiSkills.PREP_META + "10151", int(logic.turn) - 1)
		10319, 10323:
			XTusu._logs = []
			XTusu.cast(logic, a, id, logic.enemies if id == 10319 else [logic.enemies[0]], true, {"support_bonus": 1.0})
			return XTusu._logs
		6044, 6045, 7481, 7482:  # 自己不出伤，公共事件放另一招；台上不跑事件，直接放那一招（面板写的就是它）
			var to := XDB.rec("Skills", int(XTianqiSkillCategory._ensure().panel_cast[str(id)])).duplicate(true)
			to.damage.merge({"variance": 0, "elementId": 0}, true)
			to.hitType = 0
			return logic.execute(a, to, logic.enemies[0], true)
		11508:  # 波及其余敌人在红光路的收尾里
			var had := a.skill_ids.duplicate()
			XTianqiFukong.set_fukong_route(a, "red")
			a.skill_ids = had
			a.refresh_passive()
			return [logic.execute(a, sk, logic.enemies[0], true), XTianqiFukong.finish(logic, a, sk)]  # 收尾归主行动管，execute 不带
		10640, 10641:  # 茈：苍印、赫印各 1，凑成 1 对
			XGojo.temp(a).merge({"blue": 1, "red": 1, "last": "blue" if id == 10640 else "red"}, true)
	return logic.execute(a, sk, logic.enemies[0], not a.is_attack(sk))  # T977：被强制普攻固定 1 套不吃攻速，主动普攻（如 10720/10556）须走非强制通路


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
	cast_params = range(8).map(func(i): return a.param(i))
	XStateEffects.force_critical = true
	_hits(_fire(logic, a, sk), logic, segs)
	XStateEffects.force_critical = false
	XSukuna.cast = {}
	logic.end_battle(0)
	return segs


## T893 新面板的伤害行（玩家眼里的字）；放招那名角色、当前等级
static func panel_lines(sid: int, a: XActor) -> Array:
	var rec := XDB.rec("Skills", sid)
	XHelpCard.cost_actor = a
	var card: Dictionary = XHelpCard.skin_card_data(XHelpCard.content(rec, "skill", false, 4000.0), rec, a)
	XHelpCard.cost_actor = null
	var out := []
	var label := ""
	for sec in card.get("sections", []):
		for kv in sec.get("kv_rows", []):
			label = str(kv.label) if str(kv.get("label", "")) != "" else label
			if label == "伤害":
				out.append(XStatText.show(str(kv.get("text", ""))))
	return out


## 拿存下来的实放结果重核时，面板按现在的代码重出
func _repanel(rows: Dictionary) -> void:
	var made := {}
	for k in rows:
		var id := int(rows[k].actor)
		if not made.has(id):
			made[id] = _solo(id).actor(id)
			made[id].change_level_mv(99)
		var only: Array[int] = [int(k)]
		made[id].skill_ids = only
		rows[k]["panel"] = panel_lines(int(k), made[id])


static var _esc := RegEx.create_from_string("(?i)\\\\[a-z]+\\[[^\\]]*\\]|\\\\[a-z{}!.|^<>]")


static func _card(rec: Dictionary) -> Array:
	var out := []
	for row in XHelpCard.content(rec, "skill", false, 4000.0):
		var t := _esc.sub(str(row[0]), "", true).strip_edges()
		if t != "":
			out.append(t)
	return out


## 卡面写的就是带着某个前置被动的样子：放的时候一起学上
const WITH := {2377: [2376]}


## 分给本份的招：角色整个归一份；通用书、秘籍都挂在替身 STAND_IN 名下，平均切开
func _share(want: Dictionary) -> Dictionary:
	var out := {}
	var load := range(PARTS).map(func(_i): return 0)
	var ids := want.keys()
	ids.erase(STAND_IN)
	ids.sort_custom(func(a, b): return want[a].size() > want[b].size() or (want[a].size() == want[b].size() and a < b))
	for id in ids:
		var to: int = load.find(load.min())
		load[to] += want[id].size()
		if to == part - 1:
			out[id] = want[id]
	var books: Array = want.get(STAND_IN, [])
	out[STAND_IN] = range(books.size()).filter(func(i): return i % PARTS == part - 1).map(func(i): return books[i])
	return out


func _measure() -> Dictionary:
	var rows := {}
	var troop := _stump()
	var want := _wanted()
	_strip_conds()
	total = want.values().reduce(func(n, l): return n + l.size(), 0)
	if part == EXTRA:
		XGojo.unlock_override = 1  # 五条悟要解锁、芙空、咩咩子、里德还没开放：台上都放开，不然出手被拦、打不出伤害
		XTianqiPlaceholders.unlock_override = {XTianqiFukong.ACTOR_FUKONG: true, XTianqiFukong.ACTOR_MIEMIEZI: true, XTianqiReid.ACTOR: true}
		want = _extra(want)
		total = want.values().reduce(func(n, l): return n + l.size(), 0)
	else:
		want = _share(want)
	if OS.has_environment("T865_ONLY"):  # 只放这几招（调试）
		var only_ids := Array(OS.get_environment("T865_ONLY").split(",")).map(func(x): return int(x))
		for id in want:
			want[id] = want[id].filter(func(x): return only_ids.has(int(x)))
	for id in want:
		if want[id].is_empty():
			continue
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
			only.append_array(WITH.get(sid, []))
			a.read_touch()
			a.skill_ids = only
			a.refresh_passive()
			var row := {"actor": id, "name": str(sk.name), "scope": int(sk.scope), "card": [], "runs": [], "spec": XTianqiSkills.spec(sid) if XTianqiSkills.has(sid) else XTianqiGeneralBooks.spec(sid), "params": range(8).map(func(i): return a.param(i)), "seq": sk.get("yepSeq", {}), "rep": int(sk.get("repeats", 1))}
			for n in 2:
				row.runs.append(_cast(st, a, sk, troop, n))
			row.params = cast_params
			# 两遍都换成了变招（变招自己另有一条）：把变招条件拿掉再放两遍量本招。「必定变成」的就按变招判
			if not str(sk.note).contains("必定变成") and (row.runs as Array).all(func(run): return not (run as Array).is_empty() and (run as Array).all(func(h): return int(h[0]) != sid)):
				sk.note = RegEx.create_from_string("<ChangeTo\\[").sub(str(sk.note), "<Off[", true)
				XTianqiSkills.spec(sid).erase("variants")
				var again := []
				for n in 2:
					again.append(_cast(st, a, sk, troop, n))
				if again.all(func(run): return (run as Array).any(func(h): return int(h[0]) == sid)):
					row.runs = again
				XTianqiSkills.reload_table()
				_strip_conds()
			row["panel"] = panel_lines(sid, a)
			row.card = _card(XDB.rec("Skills", sid))  # 云裳按等级自动补学被动，卡面跟着变，放完再取
			row["tag_target"] = XTianqiSkillCategory.battle_target_text(XDB.rec("Skills", sid), a) if XTianqiSkillCategory.on() else ""
			rows[str(sid)] = row
		print("CAST ", id, " ", want[id].size())
	XTianqiSkills.reload_table()
	XTianqiGeneralBooks._data = {}
	return rows



# ---- 卡面怎么读 ----

const NUM := "(\\d+(?:\\.\\d+)?|[一二两俩双三四五六七八九十]+)"
const CNUM := {"一": 1, "二": 2, "两": 2, "俩": 2, "双": 2, "三": 3, "四": 4, "五": 5, "六": 6, "七": 7, "八": 8, "九": 9}
static var _seg := RegEx.create_from_string("(?<![第每最追加外共满前后到这一二两三四五六七八九十])" + NUM + "\\s*(?:段(?!数)|刀|剑|箭|拳|连击|连斩|次攻击)(?![式主])")
static var _seg2 := RegEx.create_from_string("(?:连续攻击|攻击|分|随机攻击|随机释放)\\s*" + NUM + "\\s*次|连[抽撞打发]\\s*" + NUM + "\\s*[鞭下枚]")  # 后半：小明「连抽三鞭」「连撞五下」「连发四枚」
static var _panel := RegEx.create_from_string("段数：(\\d+)")
static var _pick := RegEx.create_from_string("随机(?:攻击|释放|斩击|敌人)?\\s*" + NUM + "\\s*(?:个(?:敌人|目标)|名(?:敌人)?|次|段|箭|道)")
static var _each := RegEx.create_from_string("(?:各|每次|每道)\\s*(?:斩)?" + NUM + "\\s*段")
static var _others := RegEx.create_from_string("其他敌人各\\s*" + NUM + "\\s*段")
static var _cond := RegEx.create_from_string("再释放|再放|追加|额外|另外|随后|之后|觉醒|习得|学会|学了|若|时|几率|概率|多[一两]段|每多|强化后|进阶|级起|时分|满(?!载)|达到|\\+\\s?\\d+\\s?段")
static var _plain := RegEx.create_from_string("平时")
static var _paren := RegEx.create_from_string("（[^（）]*(?:级|学会|习得|概率|时|最多|上限|强化|增至|之后)[^（）]*）")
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
	var out := {"target": "", "cls": "", "all": false, "spread": false, "segs": [], "pick": 0, "each": 0, "others": 0}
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
		ln = _paren.sub(_plain.sub(ln, "", true), "", true)
		for c in ln.replace("伤害：", "").replace("效果：", "").replace("。", "；").split("；"):
			for sub in c.split("，"):
				var o := _others.search(sub)
				if o != null:
					out.others = _n(o.get_string(1))
					out.spread = true
					c = c.replace(sub, "")
			if not c.strip_edges().begins_with("每段"):
				c = _before_cond(c)
			if RegEx.create_from_string("全体|每个敌人|所有敌人|群体").search(c) != null:
				out.all = true
			_read_clause(c, out)
	var t: String = out.target
	out.cls = "random" if t.contains("随机") else "one" if t.contains("波及") else "all" if RegEx.create_from_string("全体|群体|所有敌人").search(t) != null else "some" if t.contains("不同") else "one" if RegEx.create_from_string("单|攻击1次").search(t) != null else ""
	return out


## 「九段，之后施加灼烧」：条件只管它自己和后面的逗号句，前面写死的照样核
static func _before_cond(c: String) -> String:
	var keep := []
	for sub in c.split("，"):
		if _cond.search(sub) != null:
			break
		keep.append(sub)
	return "，".join(keep)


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
			_put(out.segs, _n(m.get_string(1) if m.get_string(1) != "" else m.get_string(2)))  # _seg2 有两种写法，数在第 1 或第 2 组


const STAT_IDX := {"物理攻击": 2, "物攻": 2, "魔法攻击": 4, "魔攻": 4, "物理防御": 3, "物防": 3, "物理抗性": 3, "物抗": 3, "魔法防御": 5, "魔防": 5, "魔法抗性": 5, "魔抗": 5, "敏捷": 6, "行动速度": 6, "幸运": 7, "生命上限": 0, "最大生命": 0, "魔法上限": 1, "最大MP": 1}
const NAMES := "(?:物理攻击|物攻|魔法攻击|魔攻|物理防御|物防|物理抗性|物抗|魔法防御|魔防|魔法抗性|魔抗|敏捷|行动速度|幸运|生命上限|最大生命|魔法上限|最大MP|双防|双抗|双攻)"
static var _term := RegEx.create_from_string("(（?)(" + NAMES + "(?:[、＋]" + NAMES + ")*)(）?)(?:÷(\\d+))?\\s*(取高|各)?\\s*(?:×|的)?\\s*(\\d+(?:\\.\\d+)?)?\\s*(%|倍)?")


static var _max_term := RegEx.create_from_string("(" + NAMES + "(?:×\\d+(?:\\.\\d+)?)?(?:、+" + NAMES + "(?:×\\d+(?:\\.\\d+)?)?)+)\\s*取高\\s*(?:×|的)?\\s*(\\d+(?:\\.\\d+)?)?\\s*(%|倍)?")


## 一句公式 → {v 按 params 算出来的数, k 倍率之和, head 公式前面的字}；没有公式 v 为 0
static func _formula(c: String, params: Array) -> Dictionary:
	var mm := _max_term.search(c)
	if mm != null:
		var best := 0.0
		var sub_re := RegEx.create_from_string("(" + NAMES + ")(?:×(\\d+(?:\\.\\d+)?))?")
		for sm in sub_re.search_all(mm.get_string(1)):
			var nm := sm.get_string(1)
			var sk := sm.get_string(2).to_float() if sm.get_string(2) != "" else 1.0
			var idxs := [3, 5] if nm in ["双防", "双抗"] else [2, 4] if nm == "双攻" else [STAT_IDX[nm]]
			for ix in idxs:
				best = maxf(best, float(params[ix]) * sk)
		var ok := mm.get_string(2).to_float() if mm.get_string(2) != "" else 1.0
		if mm.get_string(3) == "%":
			ok /= 100.0
		return {"v": best * ok, "k": ok, "head": c.substr(0, mm.get_start())}
	var v := 0.0
	var ks := 0.0
	var last := -1
	for m in _term.search_all(c):
		if last >= 0 and not c.substr(last, m.get_start() - last).strip_edges() in ["", "＋", "+"]:
			break
		last = m.get_end()
		var names := RegEx.create_from_string(NAMES).search_all(m.get_string(2)).map(func(x): return x.get_string(0))
		var idx := []
		for n in names:
			idx.append_array([3, 5] if n in ["双防", "双抗"] else [2, 4] if n == "双攻" else [STAT_IDX[n]])
		var k := m.get_string(6).to_float() if m.get_string(6) != "" else 1.0
		if m.get_string(7) == "%":
			k /= 100.0
		if m.get_string(4) != "":  # （物理攻击＋幸运）÷2×1
			k /= m.get_string(4).to_float()
		var vals := idx.map(func(x): return float(params[x]))
		if m.get_string(5) == "取高":
			v += k * float(vals.max())
			ks += k
		elif m.get_string(5) == "各" or m.get_string(1) != "" or idx.size() == 1 or m.get_string(2).contains("、"):
			v += k * float(vals.reduce(func(x, y): return x + y, 0.0))
			ks += k * idx.size()
		else:  # 物攻＋生命上限×2%：前面的按 1 倍
			v += k * float(vals.back())
			ks += k + idx.size() - 1
			for x in vals.slice(0, -1):
				v += x
	if v <= 0.0:
		return {"v": 0.0}
	return {"v": v, "k": ks, "head": c.substr(0, _term.search(c).get_start())}


static var _rest := RegEx.create_from_string("(?:其余|其他)(?:每个)?(?:敌人|目标)")
static var _rest_pct := RegEx.create_from_string("^[^，；（]*?([\\d.]+)%")
static var _sum := RegEx.create_from_string("合计\\s*" + NAMES + "?\\s*×?\\s*([\\d.]+)(%?)")
## 其他目标吃几成写在被动自己卡上的角色：角色号 → 被动
const REST_ON := {174: 10276}


static var _fold := RegEx.create_from_string("(物攻、魔攻各|行动速度|幸运)先乘(\\d+(?:\\.\\d+)?)")


## 卡面「折算：」行（T870）：点名的属性先乘上写的倍数，后面的公式再按它算
static func _folded(card: Array, params: Array) -> Array:
	var out := params.duplicate()
	for row in card:
		if str(row).begins_with("折算："):
			for m in _fold.search_all(str(row)):
				for i in {"物攻、魔攻各": [2, 4], "行动速度": [6], "幸运": [7]}[m.get_string(1)]:
					out[i] = float(params[i]) * m.get_string(2).to_float()
	return out


## 卡面伤害行 → {v 按 params 算出来的一段（或合计）数, total 写的是不是合计, rest 其他目标的一段是 v 的几倍, sums [[写的合计, 每段倍率]]}；读不出为空
static func read_damage(card: Array, params: Array, actor := 0) -> Dictionary:
	var out := {}
	params = _folded(card, params)
	for i in range(1, card.size()):
		var ln := str(card[i]).replace("（满级；1 级为 50%）", "")
		if not (ln.begins_with("伤害：") or (ln.begins_with("效果") and RegEx.create_from_string("造成" + NAMES).search(ln) != null)):
			continue
		for c in ln.split("；"):
			if out.has("v") and _rest.search(c) == null:
				continue
			var r := _rest.search(c)
			var f := _formula(c if r == null or out.has("v") else c.substr(0, r.get_start()), params)
			if f.v <= 0.0:
				continue
			if not out.has("v"):
				var after := RegEx.create_from_string("\\)×(\\d+)%").search(c)  # (物攻×1＋物防×10%)×90%
				if after != null:
					f.v *= after.get_string(1).to_float() / 100.0
				out = {"v": f.v, "total": str(f.head).contains("合计"), "sums": []}
			if str(f.head).contains("每段"):
				var sm := _sum.search(c)
				if sm != null:
					out.sums.append([sm.get_string(1).to_float() / (100.0 if sm.get_string(2) == "%" else 1.0), f.k])
		if out.has("v"):
			break
	if out.is_empty():
		return out
	for row in card + ([] if not REST_ON.has(actor) else _card(XDB.rec("Skills", REST_ON[actor]))):
		var r := _rest.search(str(row))
		if r != null and not out.has("rest"):
			var t := str(row).substr(r.get_end())
			var f := _formula(t, params)
			var p := _rest_pct.search(t)
			if f.v > 0.0:
				out["rest"] = f.v / out.v
			elif t.contains("一半"):
				out["rest"] = 0.5
			elif p != null:
				out["rest"] = p.get_string(1).to_float() / 100.0
	for row in card:
		var cut := RegEx.create_from_string("每段(?:按)?\\s*([\\d.]+)%(?:算)?(?!\\s*概率)").search(str(row))
		if cut != null:
			out.v *= cut.get_string(1).to_float() / 100.0
		var more := RegEx.create_from_string("每段命中追加该段伤害的\\s*([\\d.]+)%").search(str(row))  # 小明 取死之道
		if more != null:
			out.v *= 1.0 + more.get_string(1).to_float() / 100.0
	return out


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
	# P2-3：启封档范围已统一挪至合成标签（tag_target），正文不再重复写「目标：」行
	var tag_t := str(row.get("tag_target", ""))
	if c.cls == "" and tag_t != "":
		c.target = tag_t
		_read_clause(tag_t, c)
		if tag_t.contains("＋全体") or tag_t.contains("＋溅射"):
			c.cls = "one"
			c.spread = true
		elif tag_t.contains("随机"):
			c.cls = "some" if (row.card as Array).any(func(l): return str(l).contains("不同")) else "random"
		elif tag_t.contains("全体"):
			c.cls = "all"
		elif tag_t.contains("单体"):
			c.cls = "one"
	var random: bool = int(row.scope) in [3, 4, 5, 6]
	var cls: String = "random" if random else "all" if n[1] > 0 and n[2] > 0 else "one" if n[1] + n[2] == 0 else "some"
	var said: String = "random" if c.pick > 0 else "all" if c.all else "one"
	var real := "%s %s" % [cls, n]
	if c.others > 0 and (n[1] != c.others or n[2] != c.others):
		bad.append("写其他敌人各 %d 段，实际 %s" % [c.others, real])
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


## 溅射的折扣有的乘在终态乘区里（已除掉），这时拿实际打出的数跟主目标比；三个木桩防御一样，比值就是折扣
static func _splash_ok(own: Array, h: Array, rest: float) -> bool:
	return own.any(func(m): return int(m[1]) == 0 and float(m[2]) > 0.0 and absf(float(h[2]) / float(m[2]) / rest - 1.0) <= 0.02)


## 倍率：每一段、每个目标都要对上卡面（其他目标写了几成就按几成）；写了「合计 N」的，N＝每段倍率×卡面段数
static func judge_mult(row: Dictionary) -> Array:
	var own: Array = row.own.filter(func(h): return int(h[1]) >= 0)
	var d := read_damage(row.card, row.params, int(row.actor))
	if d.is_empty() or own.is_empty():
		return ["伤害行读不出倍率"]
	var bad := []
	# 写合计的：各段相加；模块自己把合计平分到各段的（cap_hits），分摊已在终态乘区里除掉，一段就是合计
	var split: bool = row.spec.get("damage") is Dictionary and float(row.spec.damage.get("cap_hits", 1)) > 1.0
	var random: bool = int(row.scope) in [3, 4, 5, 6]
	var off := {}
	for at in 3:
		var hs: Array = own.filter(func(h): return int(h[1]) == at)
		var want := float(d.v) * (float(d.get("rest", 1.0)) if at > 0 and not random else 1.0)
		for h in hs:
			var k := float(h[3]) * (hs.size() if d.total and not split else 1) / want
			if k <= 0.0:
				off["有一段没有结算明细，倍率对不了"] = true
			elif absf(k - 1.0) > 0.02 and not (at > 0 and d.get("rest", 1.0) < 1.0 and _splash_ok(own, h, float(d.rest))):
				off["%s倍率和实际差 ×%.2f" % ["" if at == 0 or random else "其他敌人", k]] = true
	bad.append_array(off.keys())
	var c := read_card(row.card)
	var segs: int = maxi(1, c.pick) * maxi(1, c.each) if random else int(c.segs[0]) if not c.segs.is_empty() else own.filter(func(h): return int(h[1]) == 0).size()
	for x in d.sums:
		if absf(float(x[0]) - float(x[1]) * segs) > 0.011 * float(x[0]):
			bad.append("合计倍率写 %s，按每段×%d 段是 %s" % [snappedf(x[0], 0.01), segs, snappedf(float(x[1]) * segs, 0.01)])
	return bad


func _run() -> void:
	XTianqiSegAlien.ENABLED = false
	# T900 起养成开关默认开：高层新人起步就有技能等级，这里核的是 0 级卡面，先关掉（带等级的面板和实打对账在 xiyou_tianqi_skill_text）
	XTianqiSkillLevel.ENABLED = false
	XTianqiSkillAffix.ENABLED = false
	XTianqiSkillPeak.ENABLED = false
	XTianqiAttackLine.LEVEL = false
	Kit.new_game("zhengdao")
	var rows: Dictionary
	if OS.has_environment("T865_ROWS"):
		rows = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("T865_ROWS")))
		_repanel(rows)
	else:
		rows = _measure()
	if OS.has_environment("T865_OUT"):
		var f := FileAccess.open(OS.get_environment("T865_OUT"), FileAccess.WRITE)
		f.store_string(JSON.stringify(rows))
		f.close()
	for k in rows:
		var row: Dictionary = rows[k]
		row["bad"] = [] if part == EXTRA else judge(int(k), row)
		row["own"] = own_hits(int(k), row.runs)
		if part != EXTRA:
			row["bad"].append_array(judge_mult(row))
		row["panel_bad"] = _judge_panel(int(k), row)
	var red := []
	var used := {}
	for k in rows:
		var row: Dictionary = rows[k]
		for b in row.bad:
			var why := excuse(int(k), str(b))
			if why != "":
				used["%s|%s" % [k, b]] = true
				continue
			red.append("%s %s：%s" % [k, row.name, b])
			print("BAD %s %d %s | %s | %s" % [k, int(row.actor), row.name, b, " / ".join(row.card.slice(1).filter(func(l): return RegEx.create_from_string("目标：|段数：|^效果|^伤害：").search(l) != null))])
	_check("cast_all_moves", rows.size() >= 80 if part == EXTRA else total >= 900 and rows.size() >= total / PARTS - 60, [rows.size(), total])
	_check("card_matches_cast", red.is_empty(), red.slice(0, 40))
	_check_panel(rows)
	var stale := []
	for why in EXEMPT:
		for id in EXEMPT[why]:
			for b in EXEMPT[why][id]:
				if rows.has(str(id)) and not used.has("%d|%s" % [id, b]):
					stale.append("%d %s（%s）" % [id, b, why])
	_check("no_stale_exempt", stale.is_empty(), stale)
	if part == EXTRA:
		_panel_negative(rows)
	if part == 1:
		_gear_cards()
		_switch_off()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, "" if r.passed else " " + JSON.stringify(r.detail).left(3000))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	kit.teardown()
	get_tree().quit(0 if passed == results.size() else 1)


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


# ---- 豁免：理由 → {技能号: [报出来的原话]}。连预期实打几段、差几倍一起写死：多一句、数不同都照样红；不再需要的也会红 ----

const EXEMPT := {
	"幸运到物攻一半、等于物攻各多一段，卡上写着；台上六维一样高，两段全吃到": {10171: ["写 2 段，实际 4 段"], 10172: ["写 2 段，实际 4 段"], 10173: ["写 2 段，实际 4 段"], 10174: ["写 6 段，实际 8 段"]},
	"敏捷高于目标多出手，卡上写着（三段时每段 −20%）；台上敏捷高": {1226: ["写 2 段，实际 3 段"], 2121: ["写 2 段，实际 3 段"]},
	"敏捷到目标 1.5 倍多两段，卡上写着；台上敏捷高": {10439: ["写 4 段，实际 6 段"]},
	"控制招，只挂长梦，卡上不写伤害": {5514: ["伤害行读不出倍率"]},
	"原版连击普攻，没有改写卡，卡上不写伤害": {3: ["伤害行读不出倍率"]},
	"按谷雨攒下的生命储备算，台上没有储备": {10292: ["有一段没有结算明细，倍率对不了"]},
	"剑势接近程度、朔望层数、霜痕都乘在公式里，卡上逐条写着": {10187: ["倍率和实际差 ×1.39"]},
	"岚脚会变成别的五式，两遍都变了招；变招各自另有一条对账": {223: ["倍率和实际差 ×1.33"]},
	"再释放才放的半伤版，单独放不减半": {1348: ["倍率和实际差 ×2.00"]},
	"合击：由在场的刘关张各放自己那一招（632～634），自身不出伤": {543: ["放出来没有伤害", "伤害行读不出倍率"]},
	"第一段挂上戮仙印记，之后每段 ×4；启封要不要留、卡上怎么写另开卡": {5576: ["倍率和实际差 ×4.00", "其他敌人倍率和实际差 ×4.00"], 5577: ["倍率和实际差 ×4.00", "其他敌人倍率和实际差 ×4.00"]},
}


# ---- 新面板的伤害行（T893）：每段倍率、段数、主次目标对实放，差 3% 以上就红。例外同上一张表的规矩 ----

const PANEL_EXEMPT := {
	"幸运到物攻一半、等于物攻各多一段，附加里写着；台上六维一样高，两段全吃到": {10171: ["写 2 段，实际 4 段"], 10172: ["写 2 段，实际 4 段"], 10173: ["写 2 段，实际 4 段"], 10174: ["写 6 段，实际 8 段"]},
	"敏捷高于目标多打一段、三段时每段 −20%，附加里写着；台上敏捷高": {1226: ["写 2 段，实际 3 段"], 2121: ["写 2 段，实际 3 段"]},
	"敏捷到目标 1.5 倍多两段，附加里写着；台上敏捷高": {10439: ["写 4 段，实际 6 段"]},
	"控制招，只挂长梦，面板不写伤害": {5514: ["面板没有伤害行"]},
	"原版连击普攻，没有改写卡，面板不写伤害": {3: ["面板没有伤害行"]},
	"合击：由在场的刘关张各放自己那一招（632～634），木桩台上只有一个人，自身不出伤": {543: ["放出来没有伤害"]},
	"岚脚会变成别的五式，两遍都变了招；变招各自另有一条对账": {223: ["倍率和实际差 ×1.33"]},
	"按谷雨攒下的生命储备算，台上没有储备": {10292: ["伤害行读不懂：谷雨生命储备 ×0.03"]},
	"学会就带黑暗伤害 +5%，附加里写着，倍率行只写招式本身": {8054: ["倍率和实际差 ×1.05"]},
	"第一段挂上戮仙印记，之后每段 ×4，附加里写着": {5576: ["倍率和实际差 ×4.00", "其余倍率和实际差 ×4.00"], 5577: ["倍率和实际差 ×4.00", "其余倍率和实际差 ×4.00"]},
	"武器库追加招：打中别人的 16% 是「扩散」，附加里写着": {10223: ["其余敌人也挨了 1 段，面板没写"]},
	"符针按枚数和拆段比例结算，附加里写着；双针并行（10277）让它打两遍、每下 55.5%，云丝展幅（10276）波及其余敌人，都写在被动自己的卡上": {10286: ["写 1 段，实际 2 段", "倍率和实际差 ×0.55", "其余敌人也挨了 2 段，面板没写"]},
	"云裳的被动双针并行（10277）让伤害招打两遍、每下按 55.5%，加成写在被动自己的卡上": {10270: ["写 1 段，实际 2 段", "倍率和实际差 ×0.56"], 10271: ["写 1 段，实际 2 段", "倍率和实际差 ×0.56"], 10274: ["写 1 段，实际 2 段", "倍率和实际差 ×0.55"], 10282: ["写 1 段，实际 2 段", "倍率和实际差 ×0.56"]},
}


func _judge_panel(sid: int, row: Dictionary) -> Array:
	var r := row.duplicate()
	r["own"] = own_hits(int(XTianqiSkillCategory._ensure().get("panel_cast", {}).get(str(sid), sid)), row.runs)
	if r.own.is_empty():
		r["own"] = own_hits(sid, row.runs)
	return PCast.judge(r)


## 例外的原话和报出来的是同一句：倍率末位差 0.01 算同一个（0.555 会在 0.55 和 0.56 之间跳）
static func _same(a: String, b: String) -> bool:
	var i := a.rfind("×")
	return a == b or (i > 0 and a.left(i) == b.left(b.rfind("×")) and absf(a.substr(i + 1).to_float() - b.substr(b.rfind("×") + 1).to_float()) < 0.015)


func _check_panel(rows: Dictionary) -> void:
	var red := []
	var used := {}
	for k in rows:
		for b in rows[k].panel_bad:
			var hit := ""
			for t in PANEL_EXEMPT.values():
				for e in t.get(int(k), []):
					if _same(str(e), b):
						hit = e
			if hit != "":
				used["%s|%s" % [k, hit]] = true
			else:
				red.append("%s %s：%s（面板 %s）" % [k, rows[k].name, b, rows[k].panel])
	var stale := []
	for why in PANEL_EXEMPT:
		for id in PANEL_EXEMPT[why]:
			for b in PANEL_EXEMPT[why][id]:
				if rows.has(str(id)) and not used.has("%d|%s" % [id, b]):
					stale.append("%d %s（%s）" % [id, b, why])
	for b in red:
		print("PBAD ", b)
	print("PANEL 对账 ", rows.size(), " 招，例外 ", used.size(), " 条")
	_check("panel_matches_cast", red.is_empty(), red.slice(0, 40))
	_check("panel_no_stale_exempt", stale.is_empty(), stale)


## 反例：拿对得上的行改坏，对账要红；差 2% 以内不红；关掉「倍率取生效公式」会冒出对不上的
func _panel_negative(rows: Dictionary) -> void:
	var one: Dictionary = rows.get("615", {})  # 单体四段
	var both: Dictionary = rows.get("11511", {})  # 主目标、其余各四段
	var bad := []
	var says := func(row: Dictionary, lines: Array) -> Array:
		var r := row.duplicate()
		r["panel"] = lines
		return PCast.judge(r)
	if one.is_empty() or both.is_empty() or not says.call(one, one.panel).is_empty() or not says.call(both, both.panel).is_empty():
		_check("panel_negative", false, [one.get("panel"), both.get("panel")])
		return
	var p := str(one.panel[0])
	var k := RegEx.create_from_string("×([\\d.]+)").search(p).get_string(1).to_float()
	var m := str(both.panel[0])
	var o := str(both.panel[1])
	for c in [[one, [p.replace("×%s" % snappedf(k, 0.01), "×%.3f" % (k * 1.04))]], [one, [p.replace("4 段", "3 段")]], [one, [p.replace(" · 4 段", "")]], [one, [p.trim_prefix("每段 ")]], [one, [p, "其余 " + p]], [one, []], [one, ["按谷雨储备算"]],
			[both, [m]], [both, [m, o.replace("4 段", "2 段")]], [both, [m, m.replace("主目标", "其余")]], [both, [m, "其余 各吃 50%"]]]:
		if says.call(c[0], c[1]).is_empty():
			bad.append(c[1])
	_check("panel_negative", bad.is_empty(), bad)
	_check("panel_tolerance", says.call(one, [p.replace("×%s" % snappedf(k, 0.01), "×%.3f" % (k * 1.02))]).is_empty(), p)


static func excuse(id: int, b: String) -> String:
	for why in EXEMPT:
		if (EXEMPT[why].get(id, []) as Array).has(b):
			return why
	return ""


# ---- 装备卡面：等级需求＝能不能穿实际读的那条；套装名＝正式名 ----

func _gear_bad() -> Array:
	var bad := []
	var seen := [0, 0]
	var lv := RegEx.create_from_string("等级需求\\s*[:：]\\s*(\\d+|无)")
	var st := RegEx.create_from_string("^套装\\s*[:：]\\s*([^(（]+?)\\s*[(（]\\s*\\d")
	for t in ["Weapons", "Armors"]:
		for i in range(1, XDB.table(t).size()):
			var raw := XDB.rec(t, i)
			if str(raw.get("name", "")) == "" or not (str(raw.get("note", "")).contains("等级需求") or str(raw.get("note", "")).contains("套装")):
				continue
			var need := int(raw.get("meta", {}).get("req_level", 0))
			var names := {}
			for sid in raw.get("equipment", {}).get("suits", []):
				names[XTianqiCardFix.suit_name(int(sid), str(XDB.rec("EquipSuits", int(sid)).get("name", "")))] = true
				names[str(XTianqiSuits.signature_of(int(sid)).get("name", ""))] = true
			for row in XHelpCard.content(raw, "weapon" if t == "Weapons" else "armor"):
				var ln := _esc.sub(str(row[0]), "", true).strip_edges()
				var m := lv.search(ln)
				if m != null:
					seen[0] += 1
					if m.get_string(1) != (str(need) if need > 0 else "无"):
						bad.append("%s%d %s 等级写 %s 实际 %d" % [t[0], i, raw.name, m.get_string(1), need])
				m = st.search(ln)
				if m != null:
					seen[1] += 1
					if not names.has(m.get_string(1)):
						bad.append("%s%d %s 套装写 %s 实际 %s" % [t[0], i, raw.name, m.get_string(1), names.keys()])
	_check("gear_seen", seen[0] > 500 and seen[1] > 100, seen) if XTianqi.active(XState.current) and XTianqiBase.TUNE_T865 else null
	return bad


func _gear_cards() -> void:
	var bad := _gear_bad()
	_check("gear_cards", bad.is_empty(), bad)


## 开关关掉回到改前；西游档一直是原版
func _switch_off() -> void:
	var line := func(t: String, i: int) -> String:
		return "\n".join(XHelpCard.content(XDB.rec(t, i)).map(func(r): return str(r[0])))
	_check("on_level", line.call("Weapons", 409).contains("等级需求:17") or line.call("Weapons", 409).contains("等级需求：17"), line.call("Weapons", 409))
	XTianqiBase.TUNE_T865 = false
	XTianqiSkills.reload_table()
	XTianqiGeneralBooks.reload_table()
	_check("off_level", not line.call("Weapons", 409).contains("17"))
	_check("off_seq", not XTianqiSkills.spec(1229).has("seq") or not JSON.stringify(XTianqiSkills.spec(1229).seq).contains("clear_effect_args"))
	_check("off_cat", line.call("Skills", 10437).contains("剑技等级"))
	XTianqiBase.TUNE_T865 = true
	XTianqiSkills.reload_table()
	XTianqiGeneralBooks.reload_table()
	_check("on_cat", not line.call("Skills", 10437).contains("剑技等级"))
	var tq := XState.current
	XState.current = XState.new_game(2, 1, [])
	_check("xiyou_gear", not line.call("Weapons", 409).contains("17") and XTianqiCardFix.suit_name(23, "所有伤害板甲") == "所有伤害板甲")
	_check("xiyou_skill", XDB.rec("Skills", 1229) == XDB.table("Skills")[1229] and XDB.rec("Skills", 790) == XDB.table("Skills")[790])
	_check("xiyou_cat", line.call("Skills", 10437).contains("剑技等级"))
	XState.current = tq
