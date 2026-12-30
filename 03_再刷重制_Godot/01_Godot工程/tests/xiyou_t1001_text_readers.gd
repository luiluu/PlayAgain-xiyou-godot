extends Node
## T1001 收红：靠读文字认效果的地方，新旧两种写法认出来要一样；拿一句话当钥匙去换字的，钥匙要真在说明里。
## 改玩家文字的单都会碰到这几处，字改了、读字的代码没跟上时这里红。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const Scan := preload("res://tests/lib/text_reader_scan.gd")
var results := []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _run() -> void:
	var kit = Kit.new("xiyou_t1001_text_readers")
	Kit.new_game("zhengdao")
	_fold()
	_scale()
	_weak_keys()
	_state_keep()
	_gear_card()
	_skill_panel()
	_recast()
	_all_keys()
	_fire_book()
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
	# 防御改叫抗性：物理防御、物防、魔法防御、魔防四个旧名换成新名，乘出来一样
	bad = []
	n = 0
	for k in tbl:
		var sp = tbl[k]
		if not (sp is Dictionary) or not (sp.get("damage") is Dictionary):
			continue
		var st: Dictionary = sp.damage.get("stats", {})
		for ln in sp.get("desc", []):
			var now := _def_new(str(ln))
			if not now.begins_with("伤害：") or not (now.contains("抗性") or now.contains("物抗") or now.contains("魔抗")) or st.is_empty():
				continue
			n += 1
			var was := now.replace("物理抗性", "物理防御").replace("魔法抗性", "魔法防御").replace("物抗", "物防").replace("魔抗", "魔防")
			var x := str(XTianqiBase.fold_desc_rows([now], st, sp.damage.get("max_of", []))[0])
			var y := _def_new(str(XTianqiBase.fold_desc_rows([was], st, sp.damage.get("max_of", []))[0]))
			if x != y:
				bad.append([k, now, x, y])
	_check("fold_def_same", bad.is_empty() and n >= 20, [n, bad.slice(0, 8)])


func _def_new(t: String) -> String:
	return t.replace("物理防御", "物理抗性").replace("魔法防御", "魔法抗性").replace("物防", "物抗").replace("魔防", "魔抗")


## 升级后盾量、合计伤害在说明里换数：新旧写法换出来的数一样
func _scale() -> void:
	const T := preload("res://modes/xiyou/core/tianqi_skill_text.gd")
	var shield := [T.scale_shield("每层给最大生命3%的护盾", 1.25), T.scale_shield("每层获最大生命 3% 护盾", 1.25)]
	_check("shield_scaled_same", shield == ["每层给最大生命3.75%的护盾", "每层获最大生命 3.75% 护盾"], shield)
	# 治疗、复活、消耗行：数字和「生命」之间空不空格，抬级后换出来的数一样
	const H := preload("res://tests/xiyou_tianqi_skill_text.gd")
	H.switches(true)
	var u: XActor = H.state(30).actor(56)
	var heal := []
	for c in [[2093, "效果：复活友方，恢复30%生命", "效果：复活友方，恢复 30% 生命"], [2089, "治疗：每人生命上限10%", "治疗：每人最大生命 10%"], [2089, "效果：全队回复20%生命", "效果：全队回复 20% 生命"], [2089, "消耗：最大魔法10%", "消耗：最大魔法 10%"]]:
		H.learn(u, c[0], 10)
		H.wear(u, 3, c[0])
		var got := []
		for t in [c[1], c[2]]:
			var rows := [[t]]
			T.scale_rows(u, XDB.rec("Skills", c[0]), rows)
			got.append(str(rows[0][0]).replace(" ", "").replace("最大生命", "生命上限"))
		if got[0] != got[1] or got[0] == str(c[1]):
			heal.append([c, got])
	_check("heal_scaled_same", heal.is_empty(), heal)
	# 秘籍说明和它真加的能力对得上（T1001 首批替换曾把别的秘籍的句子写进来）
	var books: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modes/xiyou/tianqi_data/secret_books.json")).skills
	const TAG_WORD := {"passivePBST0:": "最大生命", "passiveELUP01:": "物理", "passiveIRUP:": "掉落率", "passiveGRUP:": "精魂", "RecPushState": "治疗时", "passiveXPBST2:": "暴击率"}
	var wrong := []
	for k in books:
		for tag in books[k].get("tags", []):
			for w in TAG_WORD:
				if str(tag).begins_with(w) and not str(books[k].effect_text).contains(TAG_WORD[w]):
					wrong.append([k, tag, books[k].effect_text])
	_check("secret_text_matches_tags", wrong.is_empty() and books.size() >= 50, [books.size(), wrong])
	var hurt := [T.scale_effect("效果：合计×2，物防×20%＋敏捷×20%", 1.5), T.scale_effect("效果：合计×2，物抗×20%＋行动速度×20%", 1.5)]
	_check("effect_scaled_same", _def_new(hurt[0]).replace("敏捷", "行动速度") == hurt[1] and hurt[1].contains("行动速度×30%"), hurt)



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


## 读字代码的每条正则、关键句，在现行文案里至少命中一处。IDLE 是历来就配不上原始文案的（代码拼出来的句子、别档的写法），只减不加：
## 名单外的配不上＝改字时读字代码没跟上；名单里的又配上了或代码里没有了，把它从名单删掉
func _all_keys() -> void:
	var miss := Scan.missing(Scan.corpus())
	var idle: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/text_reader_idle.json"))
	var ks := Scan.keys()
	_check("reader_keys_hit", ks.size() >= 700 and miss.all(func(k): return idle.has(k)), miss.filter(func(k): return not idle.has(k)).map(func(k): return [ks[k], k]))
	_check("reader_idle_fresh", idle.all(func(k): return miss.has(k)), idle.filter(func(k): return not miss.has(k)))


## 离火：接线关掉（TUNE_T941=false）时卡上不许写炎帝回魔，开着要写
func _fire_book() -> void:
	var was := XTianqiBase.TUNE_T941
	var got := []
	for on in [true, false]:
		XTianqiBase.TUNE_T941 = on
		XTianqiSkills.reload_table()
		var g := XGear.template("armor", 3572)
		got.append(JSON.stringify(XHelpCard.skin_card_data(XHelpCard.content(g, "armor", false, 4000.0), g, null)).contains("「炎帝」施放后回复"))
	XTianqiBase.TUNE_T941 = was
	XTianqiSkills.reload_table()
	_check("fire_book_follows_switch", got == [true, false], got)
