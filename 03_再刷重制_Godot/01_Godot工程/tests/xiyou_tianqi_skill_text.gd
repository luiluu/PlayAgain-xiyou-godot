extends Node
## T886 技能等级的界面和文字（XTianqiSkillText）：开关默认关。
## 一、关着和西游档什么都不出；二、等级几种写法（没满、到顶、存着次数、旧档更高、满 10、超出 13）；三、界面等级和倍率与战斗同一个数；
## 四、倍率改写规则（占比不动、条件不动、连乘只改一次）和全表常驻检查；五、13 级新效果每类一句；六、装备变灰、换上后的等级；七、上限提升提示；八、列表排版。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const Text := preload("res://modes/xiyou/core/tianqi_skill_text.gd")
const GREEN := 2  # 绿司机
const BURST := 504  # 绿光普照
var results: Array = []
var kit


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


static func switches(on: bool) -> void:
	XTianqiSkillLevel.ENABLED = on
	XTianqiSkillAffix.ENABLED = on
	XTianqiSkillPeak.ENABLED = on


static func state(floor_no: int, lineup := [2, 3, 4, 55, 56]) -> XState:
	var s := XTianqi.start_new_game(3, "jianxian", lineup.slice(0, 5))
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	XState._become_current(s)
	s.map_id = 0
	s.set_variable(20, floor_no)
	return s


static func entry(actor: int, skill: int) -> Dictionary:
	return {"key": "skill_level", "tier": 4, "grade": "normal", "extra": {"actor": actor, "skill": skill}}


static func gear(name: String, list: Array) -> Dictionary:
	var it := {"kind": "armor", "name": name, "id": 1, "note": "", "description": "", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3}
	XTianqiAffixRoll.set_affixes(it, list)
	return it


static func wear(a: XActor, n: int, skill: int, actor := 0) -> void:
	a.keep_unequippable = true
	for i in a.equips.size():
		a.equips[i] = null
	for i in n:
		a.equips[i + 1] = gear("测试", [entry(actor if actor > 0 else int(a.actor_id), skill)])
	a.param_mark_dirty()


## 真装备（换装预览会把穿不上的卸掉，假件不行）：给 a 的前 n 个能穿的部位各穿一件带词条的四阶不朽，返回这些部位
static func dress(s: XState, a: XActor, n: int, skill: int) -> Array:
	a.keep_unequippable = false
	for i in a.equips.size():
		a.equips[i] = null
	var out := []
	for i in range(1, a.equips.size()):
		if out.size() >= n:
			break
		var it := piece(s, a, i, [entry(int(a.actor_id), skill)])
		if not it.is_empty():
			a.equips[i] = it
			out.append(i)
	a.param_mark_dirty()
	return out


static func piece(s: XState, a: XActor, slot: int, list: Array) -> Dictionary:
	for r in XDB.table("Armors"):
		if r is Dictionary and str(r.get("name", "")) != "" and int(r.get("price", 0)) > 0:
			var t := XGear.template("armor", int(r.id))
			if XQuality.grade(t) == 5 and XTianqiAffixRoll.tier_of(t) == 4 and not XEquipment.is_exclusive(t) and XEquipment.fits(a, slot, t):
				var it := XGear.create("armor", int(r.id), s)
				XTianqiAffixRoll.set_affixes(it, list)
				s.register_gear(it)
				return it
	return {}


static func learn(a: XActor, id: int, lv: int, used := 0.0) -> void:
	if not a.skill_ids.has(id):
		a.skill_ids.append(id)
	a.mastery_group.clear()
	XSkillMastery._write(a, id, lv, used)


func _lines(a, id: int) -> Array:
	return Text.card_rows(a, XDB.rec("Skills", id)).map(func(r): return str(r[0]))


func _spans(a, id: int) -> String:
	return "|".join(PackedStringArray(Text.row_spans(a, id).map(func(x): return str(x.text) + str(x.get("tail", "")))))


func _run() -> void:
	kit = Kit.new("xiyou_tianqi_skill_text")
	XUiSkin.FORCE = true
	_check("default_on", XTianqiSkillLevel.ENABLED and XTianqiSkillAffix.ENABLED and XTianqiSkillPeak.ENABLED)
	switches(false)  # T900 起默认开；下面先关掉走回退那一段，再打开走正文
	_check("off_everywhere", not Text.on())
	_off()
	switches(true)
	_levels()
	_same_as_battle()
	_scale()
	_table()
	_effects()
	_gear()
	_prefix()
	_toast()
	_list()
	_west()
	switches(false)
	XUiSkin.FORCE = false
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_tianqi_skill_text", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _card(a, id: int) -> Array:
	XHelpCard.cost_actor = a
	var rows := XHelpCard.content(XDB.rec("Skills", id), "skill", false, 300.0)
	XHelpCard.cost_actor = null
	return rows


func _silent(tag: String, s: XState) -> void:
	var a := s.actor(GREEN)
	var with := _card(a, BURST)
	Text.SHOW = false
	var without := _card(a, BURST)
	Text.SHOW = true
	s.set_variable(20, 11)
	_check(tag + "_prefix", Text.prefix(a, BURST) == "" and Text.log_prefix(a, XDB.rec("Skills", BURST)) == "")
	_check(tag, _lines(a, BURST).is_empty() and _spans(a, BURST) == "" and with == without and Text.changes(a, a).is_empty()
		and not Text.idle(a, gear("x", [entry(3, 506)])) and Text._risen.is_empty() and Text.hall_toast(4) == "")


func _off() -> void:
	var s := state(5)
	learn(s.actor(GREEN), BURST, 4)
	_silent("off_silent", s)


func _west() -> void:
	var s := XState.new_game(3, 2, [3])
	XState._become_current(s)
	_check("west_is_west", not XTianqi.active(s))
	_silent("west_silent", s)
	var t := _titles(s.actor(GREEN))
	_check("west_damage_title", t.has("伤害怎么算") and not t.has("伤害"), t)


func _titles(a) -> Array:
	return XHelpCard.skin_card_data(_card(a, BURST), XDB.rec("Skills", BURST)).sections.map(func(x): return x.title)


func _levels() -> void:
	var s := state(11)
	var a := s.actor(GREEN)
	learn(a, BURST, 5, 1.0)
	var umax := int(XSkillMastery.usage_max(a, BURST))
	_check("below_cap", _lines(a, BURST).slice(0, 2) == ["5 / 13 级", "熟练 1 / %d" % umax], _lines(a, BURST))
	_check("below_row", _spans(a, BURST) == "5 级", _spans(a, BURST))
	learn(a, BURST, 6)
	_check("at_cap", _lines(a, BURST).slice(0, 2) == ["6 / 13 级", "第 16 层提升上限"], _lines(a, BURST))
	_check("at_cap_row", _spans(a, BURST) == "6 级", _spans(a, BURST))
	learn(a, BURST, 6, 12.0)
	_check("stored", _lines(a, BURST)[1] == "第 16 层提升上限　已存 12 次", _lines(a, BURST))
	learn(a, BURST, 8)
	_check("old_save", _lines(a, BURST).slice(0, 2) == ["8 / 13 级", "第 26 层提升上限"], _lines(a, BURST))
	learn(a, BURST, 5)
	wear(a, 2, BURST)
	_check("not_full_gear", _lines(a, BURST)[0] == "7 / 13 级　5 +2" and _spans(a, BURST) == "7 级|5 +2", _lines(a, BURST))
	s.set_variable(20, 30)
	learn(a, BURST, 10)
	_check("twelve", _lines(a, BURST) == ["12 / 13 级　10 +2", "极限　下次凡技或普攻伤害 +40%"], _lines(a, BURST))
	_check("twelve_row", _spans(a, BURST) == "12 级|10 +2", _spans(a, BURST))
	wear(a, 4, BURST)
	_check("over", _lines(a, BURST) == ["13 / 13 级　10 +4", "极限　下次凡技或普攻伤害 +40%"], _lines(a, BURST))
	var card := XHelpCard.skin_card_data(_card(a, BURST), XDB.rec("Skills", BURST), a)
	var kv_lv: Array = card.sections[0].kv_rows.filter(func(x): return str(x.get("label", "")) == "等级")
	var first: Dictionary = kv_lv[0]
	_check("over_dim", "".join(PackedStringArray(first.spans.map(func(x): return x[0]))) == first.text and first.spans.has(["+4", Color(Text.ROW_DIM)])
		and Text.row_spans(a, BURST)[1].tail_color == XUiSkin.TEXT_3 and Text.row_spans(a, BURST)[1].color == XUiSkin.TEXT_2, first)
	_check("damage_title", XHelpCard.section_title("formula") == "伤害" and card.sections[0].kv_rows.any(func(x): return str(x.get("label", "")) == "伤害"), card.sections[0].kv_rows)
	_check("follows", Text.next_text({"follows": ["甲", "乙"], "full": false, "next_floor": 0}) == "随甲、乙提升" and Text.next_text({"follows": ["甲"], "full": true, "next_floor": 0}) == ""
		and Text._leads(s.actor(2), {"source": BURST}) == ["绿光普照"])
	_check("over_actual", XSkillMastery.actual(a, BURST) == 13 and XTianqiSkillAffix.bonus(a, BURST, 10) == 3)
	wear(a, 2, XTianqiSkillLevel.ATTACK)
	learn(a, 1, 10)
	_check("attack_ready", Text.info(a, 1).get("level", 0) == 12, Text.info(a, 1))


## 界面写的等级、倍率，和战斗伤害函数算出来的比
func _same_as_battle() -> void:
	var s := state(30)
	var a := s.actor(GREEN)
	var want := [1.0, 1.03, 1.06, 1.09, 1.12, 1.15, 1.18, 1.21, 1.24, 1.27, 1.30, 1.40, 1.50, 1.60]
	var bad := []
	var texts := {}
	for lv in 14:
		learn(a, BURST, mini(lv, 10))
		wear(a, maxi(0, lv - 10), BURST)
		var k := XSkillMastery.damage(XDB.rec("Skills", BURST), a, 1000.0) / 1000.0
		var rows := _card(a, BURST).map(func(r): return XHelpCard.plain(str(r[0])).replace("\\lock[1]", ""))
		var dmg: Array = rows.filter(func(t): return t.contains("×"))
		texts[lv] = dmg
		var shown := Text.info(a, BURST).level as int
		var coef := RegEx.create_from_string("×(\\d+(?:\\.\\d+)?)").search(str(dmg[0])) if not dmg.is_empty() else null
		if shown != lv or a.skillMasteryLevel(BURST) != lv or not is_equal_approx(k, want[lv]) or coef == null \
				or absf(float(coef.get_string(1)) - 9.0 * k) > 0.006:
			bad.append([lv, shown, k, dmg])
	_check("coef_same_as_battle", bad.is_empty(), bad if not bad.is_empty() else texts[13])
	var tags := XHelpCard.section_tags(_card(a, BURST), XDB.rec("Skills", BURST))
	_check("own_section", tags.count("level") == 2, tags)
	_check("no_actor_no_change", not XHelpCard.content(XDB.rec("Skills", BURST), "skill").any(func(r): return Text.is_row(r)))


func _scale() -> void:
	var cases := [
		["伤害：魔法攻击×9", 1.3, "伤害：魔法攻击×11.7"],
		["伤害：每段 （物攻×0.35＋生命上限×1.25%＋双抗各×0.225）×0.83（合计5.0）", 2.0, "伤害：每段 （物攻×0.35＋生命上限×1.25%＋双抗各×0.225）×1.66（合计10）"],
		["伤害：每个敌人 (物理攻击×0.5＋魔法攻击×0.5)×6.0×1.5×1.2", 1.5, "伤害：每个敌人 (物理攻击×0.5＋魔法攻击×0.5)×9×1.5×1.2"],
		["伤害：每段 （物理攻击＋幸运）÷2×1，按物抗结算", 1.3, "伤害：每段 （物理攻击＋幸运）÷2×1.3，按物抗结算"],
		["伤害：魔法攻击×3.6，第二下×0～7.2", 1.5, "伤害：魔法攻击×5.4，第二下×0～10.8"],
		["伤害：每段 物理攻击×1（火焰，五段合计×5，灼伤目标合计×7，按物抗减伤）", 1.3, "伤害：每段 物理攻击×1.3（火焰，五段合计×6.5，灼伤目标合计×9.1，按物抗减伤）"],
		["伤害：每个敌人 魔法攻击×1.8／3.6／6.0（按1～3对）", 1.5, "伤害：每个敌人 魔法攻击×2.7／5.4／9（按1～3对）"],
		["伤害：物理攻击×1.5＋双抗各×0.8；滑稽值每点 +1%，上限 +20%", 1.5, "伤害：物理攻击×2.25＋双抗各×1.2；滑稽值每点 +1%，上限 +20%"],
		["伤害：物理攻击×2；冰冻目标伤害×1.2", 1.5, "伤害：物理攻击×3；冰冻目标伤害×1.2"],
	]
	for i in cases.size():
		var got := Text.scale_damage(cases[i][0], cases[i][1])
		_check("scale_%d" % i, got == cases[i][2], got)
	_check("effect_total", Text.scale_effect("效果：四段伤害；每层骨毒伤害 +1.2并引爆（三层时合计7.2）", 1.5) == "效果：四段伤害；每层骨毒伤害 +1.8并引爆（三层时合计10.8）")
	_check("effect_dot_kept", Text.scale_effect("效果：上一层骨毒（每层每回合 幸运×0.5，3回合）", 1.5) == "效果：上一层骨毒（每层每回合 幸运×0.5，3回合）")


## 常驻：每个角色每一招（有等级的）说明卡都出得来；伤害招写了倍率的，练满后数真的变了
func _table() -> void:
	var s := state(30)
	var stuck := []
	var n := 0
	var empty := []
	var low := []
	for k in XTianqiSkillLevel._groups:
		var actor := s.actor(int(k))
		if actor == null:
			continue
		for g in XTianqiSkillLevel._groups[k].values():
			var id := int(g.root)
			if bool(g.get("only_sub", false)) or XSkillMastery.note_max(id) <= 0 or g.has("source"):
				continue
			learn(actor, id, 10)
			var rec := XDB.rec("Skills", id)
			if XSkillMastery.note_max(id) < 10:
				low.append([k, id, XSkillMastery.note_max(id)])
			if not (Text.card_rows(actor, rec)[0][0] as String).begins_with("10 / 13 级"):
				empty.append([k, id])
			var raw := RegEx.create_from_string("伤害[：:][^>]*(?:攻击|物攻|魔攻|\\)|）)×\\d").search(str(rec.get("note", "")))
			if raw == null:
				continue
			n += 1
			Text.SHOW = false
			var before := _card(actor, id)
			Text.SHOW = true
			var after := _card(actor, id).filter(func(r): return not Text.is_row(r))
			if before == after and not is_equal_approx(XSkillMastery.damage(rec, actor, 1.0), 1.0):  # 实战倍率没变的（甘雨 7222 按普攻封顶，T863）卡面也不该变
				stuck.append([k, id, rec.name])
	_check("every_skill_has_rows", empty.is_empty(), empty.slice(0, 12))
	_check("max_is_ten", low.is_empty(), low.slice(0, 12))
	_check("every_coef_scales", n > 300 and stuck.is_empty(), [n, stuck.size(), stuck.slice(0, 12)])


func _effects() -> void:
	var s := state(30)
	var want := {[2, 504]: "下次凡技或普攻伤害 +40%", [4, 3517]: "下次凡技或普攻伤害 +80%", [2, 161]: "仅余一敌时伤害 +10%",
		[3, 312]: "首段伤害 +30%", [2, 102]: "每次施放伤害 +2%（上限 +10%）",
		[56, 2089]: "治疗溢出转为护盾（上限最大生命 8%）", [56, 2095]: "增益持续 +1 回合", [2, 313]: ""}
	for k in want:
		var got := Text.effect(s.actor(k[0]), k[1])
		_check("effect_%d" % k[1], got == want[k], got)
	XTianqiSkillPeak.EFFECTS = false
	_check("effect_switch", Text.effect(s.actor(GREEN), BURST) == "")
	XTianqiSkillPeak.EFFECTS = true
	# 治疗、复活、消耗行跟着战斗的倍率
	var h := s.actor(56)
	learn(h, 2089, 10)
	wear(h, 3, 2089)
	var rows := [["\\c[1]治疗：每人最大生命10%"], ["\\c[1]消耗：最大魔法10%"]]
	Text.scale_rows(h, XDB.rec("Skills", 2089), rows)
	_check("heal_rows", rows == [["\\c[1]治疗：每人最大生命11.5%"], ["\\c[1]消耗：最大魔法8%"]], rows)
	learn(h, 2093, 10)
	wear(h, 3, 2093)
	rows = [["\\c[1]效果：复活友方，恢复30% 生命"]]
	Text.scale_rows(h, XDB.rec("Skills", 2093), rows)
	_check("revive_rows", rows == [["\\c[1]效果：复活友方，恢复45% 生命"]], rows)


func _gear() -> void:
	var s := state(30)
	var a := s.actor(GREEN)
	learn(a, BURST, 10)
	var it := gear("坠子", [entry(GREEN, BURST), {"key": "cri", "tier": 4, "grade": "normal", "extra": {}}])
	_check("idle_owner", not Text.idle(a, it))
	_check("idle_other", Text.idle(s.actor(3), it))
	a.skill_ids.erase(BURST)
	_check("idle_unlearned", Text.idle(a, it))
	a.skill_ids.append(4755)
	_check("idle_later_stage", not Text.idle(a, it))
	a.skill_ids.erase(4755)
	a.skill_ids.append(BURST)
	var rows: Array = Array(str(it.description).split("\n")).map(func(t): return {"text": t, "color": Color.WHITE, "spans": []})
	Text.dim_rows(s.actor(3), it, rows)
	_check("dim_one_row", rows.filter(func(r): return r.get("dim", false)).size() == 1 and str(rows.filter(func(r): return r.get("dim", false))[0].text).contains("等级 +1"), rows)
	# 换装预览 ＝ 真穿上
	a.change_level(90)
	var at := dress(s, a, 3, BURST)
	_check("dressed", at.size() == 3 and XSkillMastery.actual(a, BURST) == 13, at)
	var temp := XEquipment.preview(a, at[0], null)
	var ch := Text.changes(a, temp)
	_check("preview", ch.size() == 1 and ch[0].before == 13 and ch[0].after == 12 and ch[0].lost and ch[0].prefix == "", ch)
	_check("preview_rows", Text.change_rows(a, temp).map(func(r): return r.text) == ["绿光普照 13 → 12 级 ▼", "失去极限"], Text.change_rows(a, temp))
	_check("preview_back", Text.change_rows(temp, a).map(func(r): return r.text) == ["极限·绿光普照 12 → 13 级 ▲", "达到极限"])
	a.equips[at[0]] = null
	a.param_mark_dirty()
	_check("preview_real", XSkillMastery.actual(a, BURST) == ch[0].after)
	at = dress(s, a, 4, BURST)
	_check("preview_spare", Text.changes(a, XEquipment.preview(a, at[0], null)).is_empty())
	_check("preview_keeps_trained", XSkillMastery.level(a, BURST) == 10)


## 挂机设置（次数、顺序，新旧两种窗口）、升级提示、遗忘页写的名字
func _others(s: XState, a: XActor, pre: String) -> void:
	var tag := "limit" if pre != "" else "plain"
	var rec := XDB.rec("Skills", BURST)
	var full := pre + "绿光普照"
	for kind in ["counts", "order"]:
		var p := XHangUpSubPage.new()
		p.kind = kind
		p.actor = a
		p._skills = [rec]
		p._order = {"skills": [{"skill": rec}], "order": [1]}
		var row: Dictionary = p.skin_rows()[0]
		var card: Dictionary = p.skin_card(0)
		_check("hangup_%s_%s" % [kind, tag], p.rows()[0][0] == full and str(row.get("lead", "")) + str(row.get("prefix", "")) + str(row.text) == ("1　" if kind == "order" else "") + full and str(card.get("title_prefix", "")) + str(card.title) == full, [p.rows()[0], row, card.title])
		p.free()
	var n := {"actorId": GREEN, "skillId": BURST, "actorName": "绿司机", "skillName": "绿光普照", "from": 9, "to": 10}
	var box := XSkillNotice.NoticeBox.new()
	box.row = n
	var old: String = box.lines()[1][0]
	box.skinned = true
	_check("notice_" + tag, XSkillNotice.lane_item(n).title == "绿司机 · " + full and old == "绿司机 · " + full and box.lines()[1][0] == old, old)
	box.free()


func _prefix() -> void:
	var s := state(30)
	var a := s.actor(GREEN)
	learn(a, BURST, 10)
	var rec := XDB.rec("Skills", BURST)
	wear(a, 2, BURST)
	_check("twelve_no_prefix", Text.prefix(a, BURST) == "" and Text.log_prefix(a, rec) == "")
	wear(a, 3, BURST)
	_check("prefix", Text.prefix(a, BURST) == "极限·" and Text.log_prefix(a, rec) == "\\c[14]极限·\\c[0]" and str(rec.name) == "绿光普照", Text.log_prefix(a, rec))
	_check("prefix_enemy", Text.log_prefix(null, rec) == "" and Text.log_prefix(s.actor(3), rec) == "")
	var b := XBattleScene.new()
	b.logic.setup(3, s, XBattleRandom.create("0000000000000176"))
	var row := b._list_entry(a, rec, false)
	_check("battle_row", str(row.get("prefix", "")) + str(row.text) == "极限·绿光普照", row)
	b.free()
	_others(s, a, "极限·")
	_check("notice_other_actor", XSkillNotice.skill_text({"actorId": 3, "skillId": BURST, "skillName": "绿光普照"}) == "绿光普照")
	wear(a, 2, BURST)
	_others(s, a, "")
	wear(a, 3, 161)
	learn(a, 161, 10)
	_check("prefix_dot", Text.prefix(a, 161) == "极限 " and Text.prefix(a, BURST) == "", Text.prefix(a, 161))
	# 没有单独新效果的：复活不写；要花消耗的功能招照实写再省一档，写的和战斗真省的一样；奈叶也加前缀
	var h := s.actor(56)
	learn(h, 2093, 10)
	wear(h, 3, 2093)
	_check("revive_prefix", Text.prefix(h, 2093) == "极限·" and _lines(h, 2093).size() == 1, _lines(h, 2093))
	var said := []
	var wrong := []
	for k in XTianqiSkillLevel._groups:
		var u := s.actor(int(k))
		if u == null:
			continue
		for g in XTianqiSkillLevel._groups[k].values():
			var id := int(g.root)
			var sk := XDB.rec("Skills", id)
			if bool(g.get("only_sub", false)) or g.has("source") or XSkillMastery.note_max(id) <= 0 or not Text.effect(u, id).begins_with("技能消耗"):
				continue
			learn(u, id, 10)
			wear(u, 2, id)
			var c12 := XTianqiSkillPeak.cost_rate(u, sk)
			wear(u, 3, id)
			said.append(id)
			if Text.effect(u, id) != "技能消耗 −10%" or not is_equal_approx(c12 - XTianqiSkillPeak.cost_rate(u, sk), 0.1):
				wrong.append([k, id, c12])
	_check("saving_same_as_battle", said.size() > 5 and wrong.is_empty(), [said.size(), wrong.slice(0, 8)])
	var f := XUiSkin.font("body")
	var fit := XSkinList.fit_prefixed(f, "极限·", "医疗模式(点击切换为作战模式)", 120.0, 20, 15)
	_check("name_cut_first", str(fit[0]).ends_with("…") and float(fit[2]) > 20.0 and float(fit[2]) + f.get_string_size(str(fit[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fit[1])).x <= 121.0, fit)


func _toast() -> void:
	var s := state(5)
	Text._risen = []
	s.set_variable(20, 6)
	_check("toast_waits_hall", Text.hall_toast(46) == "" and Text.hall_toast(4) == "技能等级上限　4 → 5")
	_check("toast_once", Text.hall_toast(4) == "")
	s.set_variable(20, 7)
	_check("toast_only_when_raised", Text.hall_toast(4) == "")
	s.set_variable(20, 11)
	s.set_variable(20, 16)
	_check("toast_from_first", Text.hall_toast(4) == "技能等级上限　5 → 7")
	s.set_variable(20, 21)
	state(1)
	_check("toast_not_other_save", Text.hall_toast(4) == "")
	Text._risen = []


func _list() -> void:
	var l := XSkinList.new()
	var f := XUiSkin.font("body")
	var it := {"text": "医疗模式(点击切换为作战模式)", "sub_spans": [{"text": "12 级"}, {"text": "10 +2"}]}
	_check("spans_all", l.sub_spans_fit(f, it, 400.0).size() == 2)
	_check("spans_drop_tail", l.sub_spans_fit(f, it, 40.0).size() == 1)
	_check("spans_none", l.sub_spans_fit(f, {"text": "x"}, 100.0).is_empty())
	l.free()
