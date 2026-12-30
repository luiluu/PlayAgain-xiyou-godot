extends Node
## T1001 收红：靠读文字认效果的地方，新旧两种写法认出来要一样；拿一句话当钥匙去换字的，钥匙要真在说明里。
## 改玩家文字的单都会碰到这几处，字改了、读字的代码没跟上时这里红。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
var results := []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _run() -> void:
	var kit = Kit.new("xiyou_t1001_text_readers")
	Kit.new_game("zhengdao")
	_fold()
	_weak_keys()
	_state_keep()
	_gear_card()
	_skill_panel()
	_recast()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, "" if r.passed else " " + JSON.stringify(r.detail).left(3000))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	kit.teardown()
	get_tree().quit(0 if passed == results.size() else 1)


## 卡面折算倍数：「敏捷」「行动速度」乘出来一样，而且真的乘了
func _fold() -> void:
	var bad := []
	var n := 0
	var tbl: Dictionary = XTianqiSkills.data().get("skills", {})
	for k in tbl:
		var sp = tbl[k]
		if not (sp is Dictionary) or not (sp.get("damage") is Dictionary):
			continue
		var st: Dictionary = sp.damage.get("stats", {})
		if float(st.get("agi", 0)) <= 0.0:
			continue
		for ln in sp.get("desc", []):
			var now := str(ln).replace("敏捷", "行动速度")
			if not now.begins_with("伤害：") or not now.contains("行动速度"):
				continue
			n += 1
			var a := str(XTianqiBase.fold_desc_rows([now], st, sp.damage.get("max_of", []))[0])
			var b := str(XTianqiBase.fold_desc_rows([now.replace("行动速度", "敏捷")], st, sp.damage.get("max_of", []))[0])
			if a != b.replace("敏捷", "行动速度") or a == now:
				bad.append([k, now, a, b])
	_check("fold_same", bad.is_empty() and n >= 60, [n, bad.slice(0, 8)])
	var dot := ["敏捷×20%", "行动速度×20%"].map(func(x): return XTianqiBase.fold_dot_note(x, "agi"))
	_check("fold_dot_same", dot[0].replace("敏捷", "行动速度") == dot[1] and dot[1] != "行动速度×20%", dot)


## 专属词条把说明里某句换掉（sub 换整段说明，text 只换伤害行）、换属性名（stat_swap）：那句得在
func _weak_keys() -> void:
	var miss := []
	var n := 0
	var ents: Dictionary = XTianqiWeakAffix.data().get("entries", {})
	for e in ents:
		var proj = ents[e].get("proj", {})
		if not (proj is Dictionary):
			continue
		for sid in proj:
			if not (proj[sid] is Dictionary):
				continue
			var note := str(XDB.rec("Skills", int(sid)).get("note", ""))
			var raw := "\n".join(PackedStringArray((XTianqiSkills.spec(int(sid)).get("desc", []) as Array).map(func(x): return str(x))))
			var at := "%s/%s" % [e, sid]
			for w in proj[sid].get("sub", {}).keys() + proj[sid].get("text", {}).keys():
				n += 1
				var there := note.contains(str(w)) or raw.contains(str(w))
				if not there:
					miss.append([at, w])
			for k in proj[sid].get("stat_swap", {}):
				n += 1
				if raw != "" and not raw.contains(str(XTianqiWeakAffix.STAT_NAMES.get(str(k), k))):
					miss.append([at, "swap", k])
	_check("weak_keys_found", miss.is_empty() and n >= 40, [n, miss])


## 状态说明里要原样留下的句子（条件、次数、回合）：正则都得在那条状态的说明里找得到
func _state_keep() -> void:
	var bad := []
	for id in XTianqiGearCard.STATE_NOTE_KEEP:
		var note := XTianqiGearCard._state_note_raw(XDB.rec("States", int(id)))
		for p in XTianqiGearCard.STATE_NOTE_KEEP[id]:
			if RegEx.create_from_string(str(p)).search(note) == null:
				bad.append([id, p, note.left(120)])
	_check("state_keep_found", bad.is_empty(), bad)


func _gear_card() -> void:
	var a := XTianqiGearCard.name_spans("寒冰、雷电伤害无视防御")
	var b := XTianqiGearCard.name_spans("寒冰、雷电伤害无视双抗")
	_check("pen_spans_same", a.size() == b.size() and a.size() > 1 and str(b.back()[0]) == "伤害无视双抗", [a, b])
	var st := {"flat": -0.1, "rate:1": 0.9}
	_check("taken_covered", XTianqiGearCard.topic_covered("受到的伤害 −10%", st, [], false) and XTianqiGearCard.topic_covered("承伤 −10%", st, [], false))
	_check("foe_taken_kept", not XTianqiGearCard.topic_covered("命中后目标承伤 +10%", {}, [], false))
	_check("cap_line_kept", ["成长生命封顶 +20%→+30%", "成长最大生命上限 +20%→+30%"].all(func(c): return not XTianqiGearCard.topic_covered(c, {"p:0": 0.2}, [], false)))


## 技能面板：同一条规则的新旧写法拆出来一样
func _skill_panel() -> void:
	var bad := []
	for c in [["物理攻击×2，按物防结算", "物理攻击×2，按物抗结算"], ["物理攻击×3（火焰，按物防减伤）", "物理攻击×3（火焰，按物抗减伤）"],
			["物理攻击×60%，对物防", "物理攻击×60%，对物抗"], ["魔法攻击×1＋敏捷×1，对魔防", "魔法攻击×1＋行动速度×1，对魔抗"]]:
		var out: Array = c.map(func(x): return XTianqiSkillCategory.clean_formula_text(x, {"scope": "单体"}).replace("敏捷", "行动速度"))
		if out[0] != out[1] or out[1].contains("抗"):
			bad.append([c, out])
	_check("formula_same", bad.is_empty(), bad)
	bad = []
	for c in [["五段全体攻击", "全体 5 段攻击"], ["全体四段，随机倍率", "全体 4 段，随机倍率"]]:
		var out: Array = c.map(func(x): return XTianqiSkillCategory._drop_seg_talk(x, {"real": 5}))
		if out[0] != out[1]:
			bad.append([c, out])
	_check("seg_talk_same", bad.is_empty(), bad)
	bad = []
	for c in [["放完得金光（承伤 −10%，2 回合）", "施放后得金光（承伤 −10%，2 回合）"], ["打完给目标挂灼伤VI（2 回合）", "施放后施加灼伤VI（2 回合）"]]:
		var out: Array = c.map(func(x): return JSON.stringify(XTianqiSkillCategory._parse_attach_clause(x, [], {"scope": "单体"}, {}).map(func(r): return [r.label, r.text])))
		if out[0] != out[1]:
			bad.append([c, out])
	_check("attach_same", bad.is_empty(), bad)
	var sk := XDB.rec("Skills", 306)
	var a := XState.current.actor(XState.current.party[0])
	var metas := ["冷却：3回合", "冷却：3 回合"].map(func(x): return {"text": x, "rank": 0, "at": 0})
	var rows := XTianqiSkillCategory.compress_skill_meta(metas, sk, a)
	_check("cooldown_once", rows.size() == 1 and str(rows[0].text).count("回合") == 1, rows)


## 再释放：「每场限 1 次」和旧写法「每场一次」都拦；会放的招里没有因为这句话新拦下的
func _recast() -> void:
	var a := XState.current.actor(XState.current.party[0])
	var base := {"id": 999901, "name": "测", "note": "", "meta": {}, "damage": {"type": 1}}
	var got := ["效果：每场一次", "效果：每场限 1 次", "效果：每回合限 1 次"].map(func(d):
		var s := base.duplicate(true)
		s["description"] = d
		return XTianqiAffixBattle.can_recast_skill(null, a, s))
	_check("once_blocks_recast", got == [false, false, true], got)
