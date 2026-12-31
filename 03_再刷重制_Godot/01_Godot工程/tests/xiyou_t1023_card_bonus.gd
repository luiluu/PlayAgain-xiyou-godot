extends Node
## T1023 守门：启封里拿得到的技能／被动，实际吃到的数值加成要写在卡面上；卡面写的加成要真的生效；
## 挂给对面的状态不能反过来帮了对面。放行的逐条登记在 t1023_card_bonus_known.json（键→原因），改掉一条就从里面删一条。
## 新增漏写、登记了但已经改好没删、登记没写原因，都报错。重写登记表：-- --write（旧原因保留，新条目原因空着、要手填）
## 从简：只认备注标签、特性（XTianqiGearCard._collect 那套）和下面 EXTRA 里的标签，代码里写死的加成扫不到；装备卡本身另有 装备卡反查.py。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const KNOWN := "res://tests/t1023_card_bonus_known.json"
const PARAM := ["生命", "魔法", "物攻|攻击|双攻", "物抗|物防|双防|双抗|防御", "魔攻|攻击|双攻", "魔抗|魔防|双防|双抗|防御", "敏捷|速度|敏", "幸运|运"]
const XP := ["命中", "闪避", "暴击率|暴击(?!伤害)", "暴击闪避|避暴|闪避", "魔闪|闪避", "反射", "反击", "生命|回生|回复", "魔法|回魔|回复", "TP|怒气|充能"]
const SP := ["仇恨|受到攻击", "防御", "受疗|治疗", "药", "魔耗|消耗", "充能|TP|怒气", "物理承伤|承伤|受到|所受", "承伤|受到|所受", "地形", "经验"]
const OTHER := {"crit": "爆伤|暴击伤害", "bonus": "(?<!暴击)伤害|终伤|全伤", "cri": "暴击(?!伤害)", "use": "消耗", "skp": "伤害|威力|系数", "tpmax": "TP|怒气", "hits": "次数|连击|段|次|攻击速度",
	"act": "再动|再次行动|行动", "sk": "伤害|技", "wt": "(?<!暴击)伤害", "flat": "减伤|伤害", "race": "(?<!暴击)伤害", "sr": "抵抗|抗", "dr": "抵抗|抗", "steal": "吸", "pen": "无视|穿透|破防"}
const EXTRA := {"passiveAPLUS": "再动|再次行动|行动", "AgainUseAll": "再次|再释放|回响", "AgainUseMf": "再次|再释放|回响", "AgainUseZj": "再次|再释放|回响",
	"DBHPLSteal": "吸", "SkillCriPushAll": "暴击(?!伤害)", "SkillCriPushMf": "暴击(?!伤害)", "SkillCriPushZj": "暴击(?!伤害)"}
const OPP := [1, 2, 3, 4, 5, 6]
## 启封拿不到的：原版难度／轮回挑战被动（开局跳过难度事件、五档一律借原版普通，XTianqiNoDiffPassive）和未开放角色 86 的治愈辅
const UNREACHABLE := [2872, 2875, 2877, 2878, 2881, 2883, 2891, 2894, 2896, 5561, 6213, 6251, 6252, 8106, 8107, 8108, 8109, 8110, 5978,
	2882, 2884, 2893, 2895, 2897, 6253]
## 虚写只查整行都是「纯数值名 +N%」的说明（可用顿号并列）；带条件、每层、上限、某招伤害、状态括号的整行不算
const STAT := "(?:暴击伤害|爆伤|暴击率|反击率|命中率|闪避率|行动速度|敏捷|幸运|物理攻击|魔法攻击|物攻|魔攻|双攻|最大生命|攻击速度|全属性伤害|全属性|所有属性|全系伤害|(?:物理|火焰|寒冰|雷电|水|大地|风|自然|神圣|黑暗|奥术|虚空|元素)(?:伤害)?|伤害)"
const CLAIM := "^(?:\\\\c\\[\\d+\\])?\\s*(?:效果[：:])?\\s*(?:全队)?(" + STAT + "(?:、" + STAT + ")*)\\s*[+＋]\\s*(\\d+(?:\\.\\d+)?)%?$"

var _rx := {}
var reach := {}
var st_from := {}   # 状态号 → 我方挂给敌人
var st_from_foe := {}


func _ready() -> void:
	_run.call_deferred()


func _re(p: String) -> RegEx:
	if not _rx.has(p):
		_rx[p] = RegEx.create_from_string(p)
	return _rx[p]


func _nums(t: String) -> Array:
	return _re("(?<![\\d.])\\d+(?:\\.\\d+)?").search_all(t.replace(",", "")).map(func(m): return float(m.get_string()))


func _has(nums: Array, n: float) -> bool:
	return nums.any(func(x): return absf(x - n) < 0.051)


func _card(o: Dictionary) -> String:
	var out := []
	var note := str(o.get("note", ""))
	for m in _re("<pos=APs text=(.*?) size=[^>]*>").search_all(note):
		out.append(m.get_string(1).replace("\\c[1]", ""))
	var sn := _re("(?s)<StateNote>(.*?)</StateNote>").search(note)
	if sn != null:
		out.append(sn.get_string(1))
	out.append(str(o.get("description", "")))
	return "\n".join(PackedStringArray(out))


func _root(id: int) -> void:
	if id > 0 and not id in UNREACHABLE and not reach.has(id) and not XDB.rec("Skills", id).is_empty():
		reach[id] = true


func _walk(v) -> void:
	if v is Dictionary:
		var p: Array = v.get("parameters", []) if v.get("parameters") is Array else []
		if int(v.get("code", 0)) == 318 and p.size() > 3 and int(p[2]) == 0:
			_root(int(p[3]))
		for x in v.values():
			_walk(x)
	elif v is Array:
		for x in v:
			_walk(x)
	elif v is String:
		for m in _re("learnSkill\\s*\\(\\s*(\\d+)").search_all(v):
			_root(int(m.get_string(1)))


## 备注、效果、特性里挂状态的：[状态号, 挂给对面?]
func _sends(note: String, effects: Array, scope: int, traits: Array) -> Array:
	var out := []
	for e in effects:
		if int(e.get("code", 0)) == 21 and int(e.get("dataId", 0)) > 0:
			out.append([int(e.dataId), scope in OPP])
	for m in _re("<(StartAEPushState|StartRomEmePushState|StartPushState|StartWTPushState|StartRomActPushState|PushState|PushsubState|RecPushState)(\\d+):\\s*\\d+").search_all(note):
		out.append([int(m.get_string(2)), m.get_string(1) in ["StartAEPushState", "StartRomEmePushState", "PushState"]])
	for t in traits:
		if int(t.get("code", 0)) == 32:
			out.append([int(t.dataId), true])
	return out


func _build_reach() -> void:
	var tiers: Dictionary = XTianqiSkills.data().tiers
	var actors: Array = XDB.table("Actors")
	for tier in tiers:
		if tier == "不开放" or not tiers[tier] is Array:
			continue
		for a in tiers[tier]:
			if int(a) >= actors.size() or actors[int(a)] == null:
				continue
			var actor := XDB.rec("Actors", int(a))
			var cls := XDB.rec("Classes", int(actor.classId))
			for l in cls.get("learnings", []):
				_root(int(l.skillId))
			for t in actor.get("traits", []) + cls.get("traits", []):
				if int(t.code) == 43:
					_root(int(t.dataId))
			for l in XTianqiSkills.data().get("learn", {}).get(str(int(a)), []):
				_root(int(l[1]))
	var refs := _re("(?i)<(?:Share(?:Learn)?Skill|Replace Attack|Attack Replace|ChangeTo\\[\\d+\\]|Weapon Unleash \\d+%|Magic Weapon Learn Skill \\d+)\\s*:\\s*(\\d+)")
	var suits := {}
	var gear_states := []
	for db in ["Weapons", "Armors"]:
		for i in range(1, XDB.table(db).size()):
			var raw = XDB.table(db)[i]
			if raw == null or str(raw.get("name", "")).strip_edges() == "":
				continue
			var v: Dictionary = XTianqiSkills.gear_view(XGear.template("weapon" if db == "Weapons" else "armor", i))
			for m in refs.search_all(str(v.get("note", ""))):
				_root(int(m.get_string(1)))
			for t in v.get("traits", []):
				if int(t.code) == 43:
					_root(int(t.dataId))
			if raw.get("equipment") is Dictionary:
				for s in raw.equipment.get("suits", []):
					suits[int(s)] = true
			gear_states.append_array(_sends(str(v.get("note", "")), [], 0, v.get("traits", [])))
	for su in XDB.table("EquipSuits"):
		if su != null and suits.has(int(su.id)):
			for b in su.bonuses:
				for s in b.get("skills", []):
					_root(int(s))
	for it in XDB.table("Items"):
		if it != null and str(it.get("name", "")).strip_edges() != "":
			for e in it.effects:
				if int(e.code) == 43:
					_root(int(e.dataId))
	_walk(XDB.table("CommonEvents"))
	_walk(XDB.table("Troops"))
	var maps := "res://modes/xiyou/generated/maps"
	for f in DirAccess.get_files_at(maps):
		if f.ends_with(".json"):
			_walk(JSON.parse_string(FileAccess.get_file_as_string(maps.path_join(f))))
	# 沿着「招里带招、招挂状态、状态带招」传下去
	var queue := reach.keys()
	var states := []
	for x in gear_states:
		states.append(x)
	var seen_state := {}
	while not queue.is_empty() or not states.is_empty():
		var before := reach.size()
		if not queue.is_empty():
			var sk := XDB.rec("Skills", int(queue.pop_back()))
			for m in refs.search_all(str(sk.get("note", ""))):
				_root(int(m.get_string(1)))
			states.append_array(_sends(str(sk.get("note", "")), sk.get("effects", []), int(sk.get("scope", 0)), []))
		else:
			var x: Array = states.pop_back()
			if x[1]:
				st_from[x[0]] = true
			if not seen_state.has(x[0]):
				seen_state[x[0]] = true
				var s := XDB.rec("States", int(x[0]))
				for t in s.get("traits", []):
					if int(t.code) == 43:
						_root(int(t.dataId))
				for m in refs.search_all(str(s.get("note", ""))):
					_root(int(m.get_string(1)))
		if reach.size() > before:
			queue.append_array(reach.keys().slice(before))
	for en in XDB.table("Enemies"):
		if en == null or str(en.get("name", "")) == "":
			continue
		var list := _sends(str(en.get("note", "")), [], 0, en.get("traits", []))
		for a in en.get("actions", []):
			var sk := XDB.rec("Skills", int(a.skillId))
			list.append_array(_sends(str(sk.get("note", "")), sk.get("effects", []), int(sk.get("scope", 0)), []))
		for x in list:
			if x[1]:
				st_from_foe[x[0]] = true


func _label(k: String) -> String:
	var head := k.get_slice(":", 0)
	var i := int(head.right(1))
	if head.begins_with("pb") or head.begins_with("pf") or (head.length() == 2 and head.begins_with("p")):
		return PARAM[i] + "|全属性|六维|属性|攻防|基础"
	if head.length() == 2 and head.begins_with("x"):
		return XP[i]
	if head.length() == 2 and head.begins_with("s") and head != "sk" and head != "sr":
		return SP[i]
	if head == "el" or head == "eln":
		var e := int(k.get_slice(":", 1))
		var name := str(XDB.system().elements[e])
		return "治疗" if e == 10 else name + "|" + name.left(1) + "|全系|全属性|元素|伤害|全伤|物伤"
	if head == "rate":
		return "承伤|受到|抗"
	return str(OTHER.get(head, "."))


## 一个小句里同时有这个数和这个词才算写了
func _said(card: String, n: float, label: String) -> bool:
	for c in _re("[。；;，,\\n]").sub(_re("(?<=\\d),(?=\\d{3})").sub(card, "", true), "\n", true).split("\n", false):
		if _has(_nums(c), n) and _re(label).search(c) != null:
			return true
	return false


## 标签和特性实际给的：[键, 原值, 卡面上该出现的数]
func _actual(o: Dictionary) -> Array:
	var out := []
	var raw: Dictionary = XTianqiGearCard._collect(o)
	for k in raw:
		var head := str(k).get_slice(":", 0)
		if head in ["imm", "drop", "s9"] or head.begins_with("wpn") or head.begins_with("arm"):
			continue
		var x: float = float(XTianqiGearCard.capped(o, k, float(raw[k])))
		var n := absf(x) * 100.0
		if head in ["rate", "sr", "dr"] or (head.length() == 2 and head.begins_with("s") and head != "sk"):
			n = absf(x - 1.0) * 100.0
		elif head in ["hits", "act"]:
			n = absf(x) * 100.0 if absf(x) < 3.0 else absf(x)
		elif head.begins_with("pf") or head in ["flat", "tpmax"]:
			n = absf(x)
		if n >= 1e-9:
			out.append([str(k), x, n])
	return out


## 卡面没写（实际有）的
func _missing(o: Dictionary, again: Dictionary) -> Array:
	var card := _card(o)
	var out := []
	for a in _actual(o):
		if not _said(card, a[2], _label(a[0])):
			out.append("%s=%s" % [a[0], snappedf(a[1], 0.0001)])
	var note := _re("<pos=APs[^>]*>").sub(str(o.get("note", "")), "", true)
	for tag in EXTRA:
		if str(tag).begins_with("AgainUse") and not again.has(int(o.id)):
			continue  # 启封只读改写稿写的回响，原版标签不生效，归下面「卡面写了没生效」
		for m in _re("(?i)<" + tag + "\\s*:\\s*([+-]?[\\d.]+)").search_all(note):
			var v := absf(float(m.get_string(1)))
			if v > 0.0 and not _said(card, v, EXTRA[tag]):
				out.append("%s=%s" % [tag, v])
	return out


## 这招的数实际落在哪：自己、开场给自己挂的状态、领袖展示项对应的那招领袖技
func _sources(o: Dictionary) -> Array:
	var out := [o]
	var aid := int(XTianqiSkills.spec(int(o.id)).get("actor", 0))
	var lead := XLeadActor.skill_of(aid) if str(o.name).begins_with("领袖:") else 0
	if lead > 0:
		out.append(XDB.rec("Skills", lead))
	for m in _re("<(?:StartPushState|StartWTPushState|StartRomActPushState)(\\d+):").search_all(str(o.get("note", ""))):
		out.append(XDB.rec("States", int(m.get_string(1))))
	return out


## 卡面写了、实际没有的：只查「改写表删了标签、卡面还是原版那句」的和原版回响（改写过卡面的由各自的专项管）
func _stale(o: Dictionary, again: Dictionary) -> Array:
	var id := int(o.id)
	var sp: Dictionary = XTianqiSkills.spec(id)
	var card := _card(o)
	var out := []
	var note := _re("<pos=APs[^>]*>").sub(str(o.get("note", "")), "", true)
	if not again.has(id) and _re("<AgainUse(?:All|Mf|Zj)\\s*:").search(note) != null and _re("再释放|再次释放|回响").search(card) != null:
		out.append("回响不生效")
	# 改写过说明的被动：说明里单独写的「某数值 +N%」要有标签／特性给出同一个词、同一个数（主动招的数在招式结算里，不查）
	if sp.has("desc") and int(o.get("occasion", 0)) == 3:
		var real := []
		for src in _sources(o):
			real.append_array(_actual(src).map(func(a): return [_label(a[0]), a[2]]))
		# 启封「攻击速度 +100%」＝普攻多打一套（自带上限 1 套）：角色自己带特性 34 就是真的
		if XDB.rec("Actors", int(sp.get("actor", 0))).get("traits", []).any(func(t): return int(t.code) == 34):
			real.append(["攻击速度", 100.0])
		for tag in EXTRA:
			for m in _re("(?i)<" + tag + "\\s*:\\s*([+-]?[\\d.]+)").search_all(note):
				real.append([EXTRA[tag], absf(float(m.get_string(1)))])
		for line in card.split("\n", false):
			var claims := Array(_re("[。；;，,]").sub(line, "\n", true).split("\n", false)).map(func(c): return _re(CLAIM).search(c.strip_edges()))
			if claims.any(func(x): return x == null):
				continue  # 行里有条件、状态名之类的别的话，整行不算
			for m in claims:
				var word: String = m.get_string(1)
				var v := float(m.get_string(2))
				if not real.any(func(r): return absf(r[1] - v) < 0.051 and _re(r[0]).search(word) != null):
					out.append("卡面%s+%s实际没有" % [word, m.get_string(2)])
	if not sp.has("note_remove") or sp.has("desc"):
		return out
	var have := _nums(note)
	var raw: Dictionary = XTianqiGearCard._collect(o)
	for k in raw:
		have.append(absf(float(raw[k])) * 100.0)
		have.append(absf(float(raw[k])))
	for m in _re("(?:[+\\-−]|提高)\\s*(\\d+(?:\\.\\d+)?)").search_all(card):
		if not _has(have, float(m.get_string(1))):
			out.append("卡面%s实际没有" % m.get_string())
	return out


## 挂在身上对持有者有利的项
func _good(s: Dictionary) -> Array:
	var out := []
	for t in s.get("traits", []):
		var c := int(t.code)
		var i := int(t.get("dataId", 0))
		var x := float(t.get("value", 0.0))
		if (c in [11, 12, 13] and x < 1.0) or c == 14 or (c == 21 and x > 1.0) or (c in [22, 34, 61] and x > 0.0) or (c == 23 and i in [6, 7] and x < 1.0):
			out.append("%d:%d=%s" % [c, i, snappedf(x, 0.0001)])
	var note := str(s.get("note", ""))
	if note.contains("<SkillCertainHit"):
		out.append("必中")
	for m in _re("<(passiveHarmRi|passiveCrHarmRi|passiveHarmRe\\d+|passiveAPLUS|passiveELUP\\d+):\\s*([\\d.]+)").search_all(note):
		if float(m.get_string(2)) > 0.0:
			out.append(m.get_string(1))
	return out


static func _gear_note(kind: String, id: int) -> String:
	return str(XTianqiSkills.gear_view(XGear.template(kind, id)).get("note", ""))


static func _has_all(text: String, parts: Array) -> bool:
	return parts.all(func(p): return text.contains(p))


func _run() -> void:
	var kit := Kit.new("xiyou_t1023_card_bonus")
	XState.current = Kit.new_game()
	_build_reach()
	var again := {}
	for k in XTianqiSkills.again_sources():
		if k is int:
			again[k] = true
	var found := {}
	var ids := reach.keys()
	ids.sort()
	for id in ids:
		var o := XDB.rec("Skills", id)
		for x in _missing(o, again):
			found["漏写 技能%d %s %s" % [id, o.name, x]] = true
		for x in _stale(o, again):
			found["虚写 技能%d %s %s" % [id, o.name, x]] = true
	for pair in [["我方挂给敌人", st_from], ["敌人挂给我方", st_from_foe]]:
		var sids: Array = pair[1].keys()
		sids.sort()
		for sid in sids:
			var s := XDB.rec("States", sid)
			if s.is_empty():
				continue
			var good := _good(s)
			if not good.is_empty():
				found["帮了对面 %s 状态%d %s %s" % [pair[0], sid, s.name, " ".join(PackedStringArray(good))]] = true
	var keys := found.keys()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(KNOWN)) if FileAccess.file_exists(KNOWN) else {}
	var notes: Array = saved.get("备注", [])  # 人手写的提醒，--write 原样带着
	var reasons: Dictionary = saved.get("登记", {})
	if "--write" in OS.get_cmdline_user_args():
		var out := {}
		for k in keys:
			out[k] = reasons.get(k, "")
		FileAccess.open(KNOWN, FileAccess.WRITE).store_string(JSON.stringify({"备注": notes, "登记": out}, "\t", false) + "\n")
		reasons = out
	var known: Array = reasons.keys()
	var passed := 0
	var checks := {
		"可达技能数正常": reach.size() > 1500,
		"没有新增漏写": keys.all(func(k): return known.has(k)),
		"登记里没有已经改好的": known.all(func(k): return found.has(k)),
		"登记逐条写了原因": reasons.values().all(func(v): return str(v).strip_edges() != ""),
		"2184 不再带最终伤害": not str(XDB.rec("Skills", 2184).note).contains("passiveHarmRi"),
		"803 是敌人伤害 -10%": str(XDB.rec("States", 803).note).contains("<passiveHarmRi:-10>") and XDB.rec("States", 803).traits.is_empty(),
		"极光剑一的两个增益挂自己": _has_all(_gear_note("weapon", 4002), ["<PushsubState2728:", "<PushsubState2729:"]) and not _gear_note("weapon", 4002).contains("<PushState2729"),
		"地域烙印开场不再给敌人挂必中": not _gear_note("weapon", 1659).contains("527") and not _gear_note("weapon", 1659).contains("鬼神印记"),
		"坐骑卡写出教的招": [4473, 4486, 7998].all(func(id): return str(XTianqiGearCard.build(XGear.template("armor", id)).rows).contains("「白马过隙」、「横戈跃马」")),
	}
	for name in checks:
		passed += 1 if checks[name] else 0
		print(("PASS " if checks[name] else "FAIL ") + name)
	for k in keys:
		if not known.has(k):
			print("  新增：", k)
	for k in known:
		if not found.has(k):
			print("  已改好请从登记删掉：", k)
	XTianqiBase.TUNE_T1023 = false
	XTianqiSkills.reload_table()
	var back: bool = str(XDB.rec("Skills", 2184).note).contains("<passiveHarmRi:10>") and not XDB.rec("States", 803).traits.is_empty()
	XTianqiBase.TUNE_T1023 = true
	XTianqiSkills.reload_table()
	passed += 1 if back else 0
	print(("PASS " if back else "FAIL ") + "关开关回到原版")
	print("reach=%d found=%d" % [reach.size(), keys.size()])
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t1023_card_bonus", "passed": passed, "total": checks.size() + 1}))
	get_tree().quit.call_deferred(0 if passed == checks.size() + 1 else 1)
