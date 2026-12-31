extends Node
## 【cc·T907·未经审查】启封装备卡专项（D535）：按来源分段、数字在前、成色凡玄天、列表和卡同一个数、商人分页不丢行；西游档一字不变。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const C := preload("res://modes/xiyou/core/tianqi_gear_card.gd")
var passed := 0
var total := 0


func _check(n: String, ok: bool, got = "") -> void:
	total += 1
	passed += 1 if ok else 0
	if not ok:
		print("✗ ", n, " ", str(got).left(600))


func _ready() -> void:
	_run.call_deferred()


func _item(s: XState, kind: String, id: int, aff := []) -> Dictionary:
	var it := XGear.create(kind, id, s)
	it["instanceId"] = "gc_%s%d" % [kind, id]
	it["tianqi_affixes"] = aff.map(func(x): return {"key": x[0], "tier": 4, "grade": x[1], "extra": {}})
	return it


func _sec(d: Dictionary, tag: String) -> Dictionary:
	for q in d.sections:
		if str(q.get("tag", "")) == tag:
			return q
	return {}


func _run() -> void:
	var kit := Kit.new("tianqi_gear_card")
	XConfig.ensure_loaded()
	XUiSkin.FORCE = true
	var s := Kit.new_game()
	XState.current = s
	_card(s)
	_rename()
	var rs := XStatText.runs("〔吸〕天·生命 +12%")
	_check("洗词条里的成色字同色", rs.size() == 2 and rs[0] == [3, 4, XTianqiAffixText.grade_color("perfect")] and XStatText.runs("玄·魔抗 +10%")[0][2] == XTianqiAffixText.grade_color("fine"), rs)
	_check("列表小标", XTianqiAffixText.item_summary_tags(_item(s, "armor", XYunshang.ROBE_FIRST, AFF)).has("天"), XTianqiAffixText.item_summary_tags(_item(s, "armor", 4012, AFF)))
	_code_fx()
	_found()
	_t938_rules(s)
	_t938_review_fixes(s)
	_numbers()
	_layout()
	_pages(s)
	await _fold()
	await _list(s)
	await _tips(s)
	await _cache(s)
	_qiyin(s)
	_robe(s)
	await _slots(s)
	await _bag(s)
	_xiyou()
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)


## 技能动作、公共事件里写着「装着这件就……」的，原句带多一段、再次释放这类话时，卡上必须有这句（从数据库反查，漏登记会红）
func _code_fx() -> void:
	var used := {}
	var rx := RegEx.create_from_string("has(Armor|Weapon)\\(\\$data\\w+\\[(\\d+)\\]")
	var live_ces := {}
	var sk_tbl: Array = XDB.table("Skills")
	for i in range(1, sk_tbl.size()):
		if not (sk_tbl[i] is Dictionary):
			continue
		var r: Dictionary = XDB.rec("Skills", i)
		if r.is_empty():
			continue
		for ef in r.get("effects", []):
			if ef is Dictionary and int(ef.get("code", 0)) == 44 and not (i in [207, 440, 2260]):
				live_ces[int(ef.get("dataId", 0))] = true
		# 只扫运行时真正执行的 yepSeq（drop_if 已剥离的分支不会残留），并跳过全库无学习/调用出口的废弃招（289/438/454/455/1271/1272/10472）
		if i in [289, 438, 454, 455, 1271, 1272, 10472]:
			continue
		for m in rx.search_all(JSON.stringify(r.get("yepSeq", {}))):
			used["%s:%s" % [m.get_string(1).to_lower(), m.get_string(2)]] = true
	var ce_tbl: Array = XDB.table("CommonEvents")
	for i in range(1, ce_tbl.size()):
		if not (ce_tbl[i] is Dictionary) or not live_ces.has(i) or i == 74:  # CE 74 需状态 345，启封无触发路径
			continue
		for m in rx.search_all(JSON.stringify(XDB.rec("CommonEvents", i))):
			used["%s:%s" % [m.get_string(1).to_lower(), m.get_string(2)]] = true
	# 启封技能改写表里用 "e装备号" 点名的（条件、上限、几率、治疗量……）
	var need := RegEx.create_from_string("\"e(\\d+)\"")
	for m in need.search_all(JSON.stringify(XTianqiSkills.data())):
		var gk := str(XTianqiSkills._need_gear.get("e" + m.get_string(1), ""))
		if gk != "":
			used[gk] = true
	for kind in C.CODE_FX:
		for id in C.CODE_FX[kind]:
			used["%s:%d" % [kind, id]] = true
	var fx := RegEx.create_from_string(C.CODE_FX_RX)
	var strip := RegEx.create_from_string("[^\\x{4e00}-\\x{9fff}0-9]")
	var txt := RegEx.create_from_string("text=(.*?) size")
	var col := RegEx.create_from_string("\\\\c\\[\\d+\\]")
	var bad := []
	var hit := 0
	for k in used:
		var kind := str(k).get_slice(":", 0)
		var base_id := int(str(k).get_slice(":", 1))
		var rec: Dictionary = XGear.template(kind, base_id)
		if rec.is_empty():
			continue
		var bag := ""
		for sec in XHelpCard.skin_card_data(XHelpCard.content(rec, kind), rec).sections:
			for r in sec.get("kv_rows", []):
				bag += str(r.text)
		bag = strip.sub(bag, "", true)
		if XTianqiGearBookFx.has_gear(kind, base_id):
			hit += 1
			var want := strip.sub(str(XTianqiGearBookFx.entry_for(kind, base_id).get("card", "")), "", true)
			if want == "" or not bag.contains(want):
				bad.append([k, want])
			continue
		for t in txt.search_all(str(XTianqiGear.stat_list([rec])[0].get("note", ""))):
			var ln := col.sub(t.get_string(1), "", true)
			var m := fx.search(ln)
			if m == null or ln.begins_with("套装"):
				continue
			hit += 1
			if not bag.contains(strip.sub(m.get_string(0), "", true)):
				bad.append([k, ln])
	_check("按装备判断的效果一句不少", bad.is_empty() and hit >= 12, [hit, bad])


## 小A 复核（T907 返修）点名的漏写、断头句、空书名号：整张卡拼成一串逐条核
func _found() -> void:
	var bad := []
	for c in [
		["armor", 1014, ["+10% 物品掉落率"], []], ["armor", 240, ["+7% 物品掉落率"], []], ["armor", 4514, ["+10% 物品掉落率"], []], ["armor", 4537, ["物品掉落率 +10%"], []],
		["armor", 4100, ["所受生命伤害 30% 改由魔法承担（魔法耗尽后不再分担）"], []], ["armor", 487, ["+5% 伤害"], []], ["weapon", 1071, ["+30% 命中"], []], ["armor", 4094, ["每回合恢复魔法 25% 与 25 TP"], []],
		["armor", 3588, ["刘备治疗效果 +10%"], []], ["armor", 3614, ["茉蕾治疗效果 +10%"], []], ["armor", 4306, ["修治疗效果 +10%"], []], ["armor", 4564, ["缚龙索捆住的目标受到碧霄的伤害 +10%"], []],
		["armor", 3822, ["安抚之光多持续 1 回合"], []], ["armor", 3550, ["专属 虎面剑客"], ["使用等级"]],
		["armor", 3819, ["−20% 战技消耗"], []], ["armor", 4130, ["50% 概率自身附加「怒涛」", "每段承伤 −2,000，伤害 +30%"], []],
		["armor", 13, ["剑诀多一段（+20%）"], []], ["armor", 49, ["加成 ×2（60 点满）"], []], ["armor", 4523, ["对首领也有效（回合减半，至少 1 回合）"], []], ["armor", 3823, ["杰诺承伤 −10%（破血狂攻后的防御更稳）"], []],
		["armor", 7904, ["当前等级：1/888", "每层再 +1%（满层共 +10%）"], []], ["armor", 8010, ["物攻、魔攻 +1（60 级封顶）"], []], ["armor", 5180, [], ["500 参悟值"]],
		["weapon", 1418, ["习得 「湮灭黑洞」"], ["附加 魔法", "附加 战技"]], ["armor", 1609, [], ["附加 魔法|", "附加 战技|"]], ["armor", 3902, ["+12% 武器伤害"], ["+25%"]],
		["weapon", 73, ["+1% 暴击率"], []], ["armor", 122, ["「往生秘传枪法」"], ["「」"]], ["weapon", 79, ["「往生秘传枪法」　单体"], ["「」"]],
		["armor", 3686, ["绿矢*极"], ["×极"]], ["armor", 4141, ["死亡弹幕*灭"], ["×灭"]], ["armor", 1087, ["就令人胆寒"], ["就当人"]],
		["armor", 242, ["被动 魔法满时魔攻 +6%"], ["+50"]], ["armor", 471, ["生命不低于 60% 时物抗、魔抗 +8%"], ["双抗 +50"]], ["armor", 4327, ["生命不高于 50% 时"], ["+1,000"]], ["weapon", 93, ["「野调终章」"], ["黑炎", "100% 概率"]],
		["armor", 4098, ["光环 全队 全系伤害 +5%"], []], ["weapon", 1111, ["光环 全队 除物理外全系伤害 +5%"], []],
		["armor", 1832, ["光环 全队 承伤 所有伤害 −3%，神圣伤害 +5%"], []], ["armor", 2675, ["光环 全队 承伤 所有伤害 −5%，黑暗伤害 +5%"], []],
		["armor", 136, ["被动 持械 任意武器伤害 +8%，装备任意武器时武器基础属性 +6%"], []],
		["armor", 341, ["被动 装备剑、太刀时武器基础属性 +5%"], ["+20"]], ["armor", 4371, ["装备剑、太刀时武器基础属性 +3%"], ["+40"]],
		["weapon", 79, ["+10% 生命"], ["最大生命 240%"]], ["armor", 3552, ["+10% 魔法"], ["魔法值 120%"]],
		["armor", 3663, ["+5% 「黑魔法:坍缩黑洞」「湮灭黑洞」伤害"], ["技能坍缩黑洞", "技能湮灭黑洞"]],
		["armor", 3741, ["+12% 「黑魔法:坍缩黑洞」「湮灭黑洞」伤害"], ["技能坍缩黑洞", "技能湮灭黑洞"]],
		["armor", 4140, ["+12% 持剑时伤害"], ["用剑时"]], ["armor", 2943, ["+12% 持暗器时伤害"], ["使用暗器时"]],
		["armor", 2580, ["开场 自身「流光」"], ["开场身化流光"]], ["armor", 4108, ["开场 全队「神纹加持」\u3000天技伤害 +20%，1 回合"], ["开始全友军"]],
		["armor", 4541, ["你与我之始"], ["附加 与我之始"]], ["armor", 1907, ["免疫死亡，2 回合"], ["免疫死亡 1"]],
	]:
		var b := C.build(XGear.template(c[0], c[1]))
		var all := "|".join(PackedStringArray(b.nums.map(func(r): return "%s %s" % [r.num, r.name]) + b.rows.map(func(r): return "%s %s" % [r.label, r.text]) + [b.desc])) + "|"
		if not c[2].all(func(x): return all.contains(x)) or c[3].any(func(x): return all.contains(x)):
			bad.append([c[0], c[1], all])
	_check("复核点名的装备写全、没有断头句", bad.is_empty(), bad)
	# 单件固定套装：全部开放的都要在卡上（掉率、精魂、伤害……）
	var miss := []
	var n := 0
	for db in [["weapon", "Weapons"], ["armor", "Armors"]]:
		for r in XDB.table(db[1]):
			if not r is Dictionary or not r.get("equipment") is Dictionary:
				continue
			for sid in r.equipment.get("suits", []):
				if not XTianqiSuitFixed.is_fixed_suit(int(sid)):
					continue
				var t := XGear.template(db[0], int(r.id))
				if t.is_empty():
					continue
				n += 1
				var b := C.build(t)
				var got := C._bare("".join(PackedStringArray(b.nums.map(func(q): return str(q.name) + str(q.num)) + b.rows.map(func(q): return str(q.text)))))
				for fx in XTianqiSuitFixed.fixed_bonuses(int(sid)):
					for part in C._clean(XTianqiSuitFixed.effect_text(fx)).split("，", false):
						var key := C._bare(C.group_nums(part))
						if not got.contains(key) and not got.contains(key.replace("命中率", "命中")):
							miss.append([r.name, part, got])
	_check("单件固定套装一条不漏", n >= 40 and miss.is_empty(), [n, miss.slice(0, 5)])
	var st := XTianqiAffixText.line("skill_damage", 4, "normal")
	_check("词条术语统一", st.contains("技能伤害 +") and not XTianqiAffixText.detail("eva", 4, "normal").contains("闪避率") and not XTianqiAffixText.detail("suppress", 4, "normal").contains("闪避率"), st)


## T938 第二段每条新规则的撤掉会红专项断言
func _t938_rules(_s: XState) -> void:
	var flat_txt := func(kind: String, id: int) -> String:
		var b := C.build(XGear.template(kind, id))
		return "|".join(PackedStringArray(b.nums.map(func(r): return "%s %s" % [r.num, r.name]) + b.rows.map(func(r): return "%s %s" % [r.label, r.text]) + b.suits.map(func(r): return "%s %s" % [r.head, r.text]) + [b.desc])) + "|"
	# 1. 98 套模板套实读（含单类、混合双效、abyss 改号教爷 189），不出现原版西游失效旧词，且随 TEMPLATE 开关联动
	var s189_a: String = flat_txt.call("armor", 4141)
	var s189_w: String = flat_txt.call("weapon", 1684)
	_check("T938 教爷模板套 189 两件齐全实读", s189_a.contains("教爷　共 2 件") and s189_a.contains("2 件 伤害 +5%") and s189_w.contains("教爷　共 2 件") and s189_w.contains("2 件 伤害 +5%"), [s189_a, s189_w])
	var tpl_suits: Dictionary = XTianqiSuits.template_table().get("suits", {})
	var bad_tpl := []
	var checked_tpl := 0
	for sid_s in tpl_suits:
		var sid := int(sid_s)
		var mem := C.members(sid)
		if mem.size() < 2:
			continue
		var first_key := str(mem[0].key)
		var k0 := "weapon" if first_key.begins_with("Weapons:") else "armor"
		var id0 := int(first_key.get_slice(":", 1))
		var b0 := C.build(XGear.template(k0, id0))
		var su_txt := "|".join(PackedStringArray(b0.suits.map(func(r): return "%s %s" % [r.head, r.text])))
		checked_tpl += 1
		if b0.suits.is_empty() or not b0.suits.any(func(r): return str(r.head).ends_with(" 件")) or su_txt.contains("攻击次数") or su_txt.contains("攻击速度") or su_txt.contains("再动") or su_txt.contains("回响") or su_txt.contains("再释放"):
			bad_tpl.append([sid, su_txt])
	_check("T938 全模板套均出启封真件数档且无西游失效词", checked_tpl >= 85 and bad_tpl.is_empty(), [checked_tpl, bad_tpl.slice(0, 5)])
	# 2. 15 件漏配 <Equip Suit> 的装备不出假套装档
	var fake_suit_bad := []
	for aid in [4027, 4028, 4029, 4031, 4032, 4033, 4035, 4036, 4037, 4039, 4040, 4041, 4043, 4044, 4045]:
		if not C.build(XGear.template("armor", aid)).suits.is_empty():
			fake_suit_bad.append(aid)
	_check("T938 15 件漏配 Equip Suit 不出假套装档", fake_suit_bad.is_empty(), fake_suit_bad)
	# 3. 护盾 value_query / 叠层毒 poison_tick AST / 状态被动 / 整场战斗 / 禁词替换 / 空状态隐藏
	var st_cases := [
		["weapon", 1694, ["自身「佛陀真身」", "整场战斗"], []],
		["armor", 4131, ["自身「不祥之力」", "爆伤 +25%", "伤害 +25%", "整场战斗"], ["获得'不详之力'"]],
		["armor", 4137, ["抵抗 1 次除大地以外的伤害", "六维 +5%", "3 回合"], ["除神圣", "100 全属性"]],
		["weapon", 1673, ["抵抗 1 次除雷电以外的伤害", "雷电伤害 +30%", "3 回合"], ["除神圣"]],
		["weapon", 1675, ["抵抗 1 次伤害，3 回合"], ["除神圣", "持续 2 回合"]],
		["armor", 3652, ["每层每回合受到敏捷 ×5 伤害"], []],
		["armor", 4242, ["每层每回合受到敏捷 ×20 伤害"], ["×80"]],
		["weapon", 1742, ["每层每回合受到（魔攻 ×3 ＋ 物攻 ×3） ×等级伤害"], []],
		["weapon", 1851, ["自身附加「死亡之眼」", "每层每回合受到物攻 ＋ 魔攻伤害"], ["死亡诅咒"]],
		["armor", 3604, ["每回合损失生命 25%"], ["掉血", "30%"]],
		["armor", 1191, ["目标附加「污染者」", "回合末受最大生命 3% 持续伤害（对首领每回合上限 5%），整场战斗"], []],
		["armor", 1906, ["自身「必中」", "全部技能必中"], []],
		["armor", 4336, ["+10% 伤害"], ["邪光领域", "愤怒状态"]],
	]
	var st_bad := []
	for c in st_cases:
		var got: String = flat_txt.call(c[0], c[1])
		if not c[2].all(func(x): return got.contains(x)) or c[3].any(func(x): return got.contains(x)):
			st_bad.append([c[0], c[1], got])
	_check("T938 状态护盾/叠层毒/被动/整场战斗/空状态实读", st_bad.is_empty(), st_bad)
	# 4. 符石武器 6 件去掉 +200%，保留持械增伤
	var rune_bad := []
	for wid in [1159, 1160, 1161, 1162, 1163, 1171]:
		var got: String = flat_txt.call("weapon", wid)
		if got.contains("200") or not got.contains("+12% 持"):
			rune_bad.append([wid, got])
	_check("T938 符石武器 6 件去掉 +200%", rune_bad.is_empty(), rune_bad)
	# 5. 药效 s3、冠军戒指一穿四、专属空格、抵抗无法战斗、饮魔者去重、未生效数据项与 drop_if 不上假字
	var rule_cases := [
		["armor", 271, ["×1.2 药剂回复"], ["使用药剂时"]],
		["armor", 497, ["×1.4 药剂回复"], ["使用药剂时"]],
		["armor", 921, ["×1.75 药剂回复"], ["药物回复"]],
		["armor", 8011, ["本场每倒下一个敌人，伤害 +5%，最多 4 层"], []],
		["armor", 8012, ["本场每倒下一个敌人，伤害 +8%，最多 4 层"], []],
		["armor", 132, ["专属 草莓"], []],
		["armor", 1179, ["5% 概率抵抗「无法战斗」"], ["活下来"]],
		["armor", 4974, ["75% 概率抵抗「无法战斗」"], ["免疫死亡"]],
		["weapon", 1640, ["50% 概率抵抗「启示·放逐」"], ["免疫守层的放逐"]],
		["armor", 1584, ["行动消耗的魔法按 3 倍转为生命回复"], ["放大 3 倍"]],
		["armor", 3670, ["专属 女帝", "+8% 伤害"], []],
		["armor", 3816, ["专属 橙", "+5% 回生", "+5% 回魔"], ["每回合 10%"]],
		["armor", 3572, ["专属 火女", "「炎帝」施放后回复魔法 20%"], []],
		["armor", 3668, ["专属 小白龙", "生命之水全体那一次从 5% 提到 10%"], []],
		["armor", 3673, ["专属 沙师弟", "沙和尚受击时 20% 反击一次怒击"], []],
		["armor", 3560, ["+10% 「奥术爆破」「群体奥术爆破」「紫气东来拳」「奥能轰炸」伤害"], ["拳法、奥术交替"]],
		["armor", 3600, ["+12% 「真火连击」「横扫千军」「擎天棍法」伤害"], ["随机倍率下限提高"]],
		["weapon", 1692, ["专属 二师兄"], ["最大 TP 值 +30"]],
		["armor", 1002, ["+5% 闪避", "「怪物猎人」　精准射杀 +1 段"], ["额外造成一段"]],
		["armor", 484, [], ["伤害次数 +4"]],
		["weapon", 1024, [], ["额外造成 2 次"]],
		["armor", 3664, ["「奥术波动」必中"], ["额外攻击"]],
		["armor", 4536, ["启示·道争（神魔战纹）"], ["造成伤害结果 ×1.2", "全属性全面提升 150%"]],
		["armor", 4544, ["可携 1 条法宝光环"], ["每级增加"]],
		["armor", 121, [], ["法宝每级增加"]],
		["weapon", 1503, ["残毒", "碎甲V"], []],
	]
	var rule_bad := []
	for c in rule_cases:
		var got: String = flat_txt.call(c[0], c[1])
		if not c[2].all(func(x): return got.contains(x)) or c[3].any(func(x): return got.contains(x)):
			rule_bad.append([c[0], c[1], got])
	_check("T938 药效/一穿四/抵抗/去重/无效项与 drop_if 剔除", rule_bad.is_empty(), rule_bad)
	# 6. 破限之心启封分支：不拼原版高倍率，保留真实信息
	var garou_bad := []
	for aid in XGarou.RELICS:
		var got: String = flat_txt.call("armor", aid)
		if not got.contains("当前等级：1/888") or not got.contains("战斗进化每层再 +1%") or got.contains("物攻倍率") or got.contains("伤害 +33%") or got.contains("暴击 +1,888%") or got.contains("每级成长"):
			garou_bad.append([aid, got])
	_check("T938 破限之心启封分支清原版高倍率", garou_bad.is_empty(), garou_bad)
	# 7. 37 组新增背景错字生效
	var typo_cases := [
		["weapon", 36, "军用手枪", "军统手枪"],
		["weapon", 46, "一种纯步兵武器", "\n种纯步兵武器"],
		["weapon", 67, "一护的实力", "一户的实力"],
		["weapon", 713, "带来不祥", "带来不详"],
		["weapon", 969, "破碎一切的拳套", "破碎一切打的拳套"],
		["armor", 3566, "津津乐道的手套", "服手套"],
		["armor", 1198, "五色光辉", "无色光辉"],
		["armor", 7920, "以双抗蓄势", "以双防蓄势"],
	]
	var typo_bad := []
	for c in typo_cases:
		var d0: String = C.build(XGear.template(c[0], c[1])).desc
		if not d0.contains(c[2]) or d0.contains(c[3]):
			typo_bad.append([c[0], c[1], d0])
	_check("T938 37 组新增背景错字修正", typo_bad.is_empty(), typo_bad)
	# 8. 64 招超两行短定稿均已入表且在电脑版卡宽（288px, 17 号字）下 ≤2 行
	var short64 := [222, 311, 328, 1067, 2377, 2704, 2709, 4504, 4505, 4506, 4507, 4508, 5132, 5525, 5544, 5545, 5913, 5998, 5999, 6013, 6028, 6267, 7327, 7471, 7476, 7481, 7482, 7485, 7508, 8041, 8152, 8155, 9950, 10098, 10099, 10100, 10462, 10485, 10494, 10539, 10540, 11501, 11502, 11507, 11508, 11509, 11510, 11511, 11518, 11519, 11520, 11521, 11522, 11523, 11531, 11532, 11533, 11534, 11540, 11541, 11542, 11543, 11544, 11545]
	var f17 := XUiSkin.font("body")
	var over64 := []
	for sid in short64:
		var sk := XDB.rec("Skills", sid)
		var dtxt := XTianqiSkillCategory.skill_desc(sk, str(sk.get("description", "")))
		var lines := XSkinText.wrap_ranges(dtxt, f17, XUiSkin.FS_AUX_MAX, 288.0)
		if dtxt == "" or dtxt.contains("…") or lines.size() > 2:
			over64.append([sid, lines.size(), dtxt])
	_check("T938 64 招短定稿全部 ≤2 行且无省略号", short64.size() == 64 and over64.is_empty(), over64)


## T938 返修（cc 复核 P2×6、P3×3）每条撤掉会红的专项断言
func _t938_review_fixes(_s: XState) -> void:
	var flat_txt := func(kind: String, id: int) -> String:
		var b := C.build(XGear.template(kind, id))
		return "|".join(PackedStringArray(b.nums.map(func(r): return "%s %s" % [r.num, r.name]) + b.rows.map(func(r): return "%s %s" % [r.label, r.text]) + b.suits.map(func(r): return "%s %s" % [r.head, r.text]) + [b.desc])) + "|"
	# P2-1a：状态六维漏写 25 件代表实读（从 XPower.state_params + XTianqiBase 同源计算）
	var p21_add := [
		["armor", 3875, ["敏捷 +35%", "暴击率 +50%", "1 回合"], []],
		["armor", 3900, ["双抗 −13%", "全闪避 −25%", "3 回合"], []],
		["armor", 3918, ["双抗 −32%", "整场战斗"], []],
		["armor", 3919, ["双抗 −37%", "幸运 −37%"], []],
		["armor", 4256, ["双攻 −40%", "双抗 −40%", "幸运 −40%"], []],
		["armor", 4090, ["六维 −8%"], []],
		["armor", 4135, ["六维 +5%"], []],
		["armor", 4137, ["抵抗 1 次除大地以外的伤害", "六维 +5%"], []],
		["armor", 4535, ["六维 −27%", "最大生命 +248.6%", "最大魔法 +606.65%", "六维 +5%"], []],
		["weapon", 1667, ["封印战技、魔法", "双抗 −11%", "敏捷 −40%"], []],
		["weapon", 1347, ["六维 −5%"], []],
	]
	var bad_21a := []
	for c in p21_add:
		var got: String = flat_txt.call(c[0], c[1])
		if not c[2].all(func(x): return got.contains(x)) or c[3].any(func(x): return got.contains(x)):
			bad_21a.append([c[0], c[1], got])
	_check("T938 P2-1 状态六维漏写实读补齐", bad_21a.is_empty(), bad_21a)
	# P2-1b：照抄旧数 46 件代表替换为实战百分比
	var p21_old := [
		["weapon", 1644, ["六维 +40%"], ["+500"]],
		["weapon", 1183, ["敏捷 −27%", "3 回合"], ["−50"]],
		["weapon", 1177, ["敏捷 −27%", "整场战斗"], ["−100"]],
		["armor", 3785, ["双抗 −27%", "全闪避 −50%"], ["−300"]],
		["weapon", 1588, ["六维 +5%", "5 回合"], ["所有属性 +30", "全属性 +30"]],
		["armor", 1713, ["最大生命 +278%", "整场战斗"], ["30,000"]],
	]
	var bad_21b := []
	for c in p21_old:
		var got: String = flat_txt.call(c[0], c[1])
		if not c[2].all(func(x): return got.contains(x)) or c[3].any(func(x): return got.contains(x)):
			bad_21b.append([c[0], c[1], got])
	_check("T938 P2-1 状态六维旧数替换为实战百分比", bad_21b.is_empty(), bad_21b)
	# P2-1c：T941 修好等号多空格后，这 9 件（含 W:1838 吞灵）自动从数据写出实战百分比；关 TUNE_T941 时仍不写假六维
	var bad_21c := []
	for p_on in [
		[1504, "目标附加「冰冷III」　敏捷 −5%，3 回合"],
		[1731, "目标附加「冰冷III」　敏捷 −5%，3 回合"],
		[1889, "目标附加「冰冷III」　敏捷 −5%，3 回合"],
		[1581, "随机一名敌人「音晨」　敏捷 −11%，整场战斗"],
		[1751, "全队「冲锋之姿」　双攻 +5%，敏捷 +5%，3 回合"],
		[1826, "自身「大鹏风起」　物攻 +16%，敏捷 +16%，3 回合"],
		[1838, "敌方全体「吞灵」　双攻 −13%，全闪避 −50%，2 回合"],
		[1842, "目标附加「斩魄」　双抗 −27%，3 回合"],
		[1847, "敌我全体「魔拥」　双抗 −27%，敏捷 −35%，5 回合"],
	]:
		var got_on: String = flat_txt.call("weapon", p_on[0])
		if not got_on.contains(p_on[1]):
			bad_21c.append(["on", p_on[0], got_on])
	XTianqiBase.TUNE_T941 = false
	XTianqiSkills.reload_table()
	XBattler._state_param_cache.clear()
	for wid in [1504, 1731, 1889, 1581, 1751, 1826, 1842, 1847]:
		var got: String = flat_txt.call("weapon", wid)
		if ["冰冷", "音晨", "冲锋之姿", "大鹏", "陨星", "斩魄", "魔拥", "护甲 −250"].any(func(w): return got.contains(w)):
			bad_21c.append(["off", wid, got])
	var w1838_off: String = flat_txt.call("weapon", 1838)
	if not w1838_off.contains("全闪避 −50%") or w1838_off.contains("双攻 −"):
		bad_21c.append(["off", 1838, w1838_off])
	XTianqiBase.TUNE_T941 = true
	XTianqiSkills.reload_table()
	XBattler._state_param_cache.clear()
	_check("T938 P2-1 等号多空格修后自动上卡、关开关不上假六维", bad_21c.is_empty(), bad_21c)
	# T898：W:1847 魔魂之拥等开场双侧同状态合并为「敌我全体」、W:1848 概率不足 100% 写「敌我双方各 30% 概率全体」（P3-6）、W:1652 魔法满时 TP 回复补空格（P3-7①）、A:4536 来历移入背景 desc、表外深渊武器 8301 正常出卡
	var b1847 := C.build(XGear.template("weapon", 1847))
	var r1847: Array = (b1847.rows as Array).filter(func(r): return str(r.head) == "开场")
	_check("T898 W1847 敌我全体合并为单行", r1847.size() == 1 and str(r1847[0].text).begins_with("敌我全体「魔拥」"), r1847)
	var b1848 := C.build(XGear.template("weapon", 1848))
	var r1848: Array = (b1848.rows as Array).filter(func(r): return str(r.head) == "开场")
	_check("T898 P3-6 W1848 敌我双方各 30% 概率全体", r1848.size() == 3 and r1848.all(func(r): return str(r.text).begins_with("敌我双方各 30% 概率全体「妖影")), r1848)
	var w1652_txt: String = flat_txt.call("weapon", 1652)
	_check("T898 P3-7① W1652 魔法满时 TP 回复留空", w1652_txt.contains("魔法满时 TP 回复 +10%") and not w1652_txt.contains("魔法满时TP"), w1652_txt)
	var b4536 := C.build(XGear.template("armor", 4536))
	var a4536_bad_row: bool = (b4536.rows as Array).any(func(r): return str(r.text).contains("爬塔挑战赛") or str(r.text).contains("牧苏苏"))
	_check("T898 A4536 来历归背景不在附加行", not a4536_bad_row and str(b4536.desc).contains("爬塔挑战赛的第二名奖励【牧苏苏】"), [b4536.desc, b4536.rows])
	var b8301 := C.build(XGear.template("weapon", 8301))
	_check("T898 表外深渊武器 8301 正常构卡", not b8301.is_empty() and (b8301.rows as Array).any(func(r): return str(r.text).contains("先手")), b8301.rows)
	var b1854 := C.build(XGear.template("weapon", 1854))
	var n1854 := str(b1854.nums)
	_check("T898 瞬狱魔典写除物理外全系伤害且伤害统一写法", n1854.contains("除物理外全系伤害") and not n1854.contains("火焰、寒冰") and n1854.contains("\"name\": \"伤害\"") and not n1854.contains("所有伤害"), n1854)
	var b_xp := C.build(XGear.template("armor", 3600))
	var xp_all := str(b_xp.nums) + str(C.build(XGear.template("armor", 4242)).nums)
	_check("T898 装备卡避暴改暴击闪避且回气改TP回复", C.XP[3] == "暴击闪避" and C.XP[9] == "TP 回复" and not xp_all.contains("避暴") and not xp_all.contains("回气"), [C.XP[3], C.XP[9]])
	var sl_it := XTianqiAffixText.card_item({"key": "skill_level", "tier": 4, "grade": "normal", "extra": {"actor": 2, "skill": 504}}, 4)
	_check("T898 技能等级词条补同宽技字方块", str(sl_it.get("tag", "")) == "技" and sl_it.get("tag_color") == XUiSkin.GOLD_LIGHT, sl_it)
	var w6_eq: Dictionary = XGear.template("weapon", 1854).duplicate(true)
	w6_eq[XTianqiWeakAffix.ITEM_KEY] = {"key": "w6"}
	var b_w6 := C.build(w6_eq)
	var w6_rows: Array = (b_w6.rows as Array).filter(func(r): return str(r.head) == "专属")
	_check("T898 专属行去重不重复写专属·", not w6_rows.is_empty() and str(w6_rows[0].text).begins_with("辕门斩（仅吕布生效）") and not str(w6_rows[0].text).contains("专属·"), w6_rows)
	var sp_sk := C.name_spans("技能伤害")
	var sp_xt := C.name_spans("玄技、天技伤害")
	var st_runs := XStatText.runs("技能伤害 +10%，玄技、天技伤害 +15%")
	_check("T898 技能伤害与玄技天技伤害上色", sp_sk.size() == 1 and sp_sk[0][1] == XStatText.COLORS.mat and sp_xt.size() == 1 and sp_xt[0][1] == XStatText.COLORS.mat and st_runs.size() == 2 and st_runs[0][2] == XStatText.COLORS.mat and st_runs[1][2] == XStatText.COLORS.mat, [sp_sk, sp_xt, st_runs])
	# P2-2：同一效果只写一遍、不自相矛盾；A:1023 两条真效果均保留不合并
	var a4076: String = flat_txt.call("armor", 4076)
	var a1023: String = flat_txt.call("armor", 1023)
	var bad_22 := []
	if not a4076.contains("全队「神圣庇护」　每段承伤 −1,500，3 回合") or a4076.contains("−500") or a4076.contains("复活"):
		bad_22.append(["A:4076", a4076])
	if not a1023.contains("伤害 +10%") or not a1023.contains("全系伤害 +25%") or a1023.count("全系伤害 +25%") != 1:
		bad_22.append(["A:1023", a1023])
	for pair in [["armor", 1714], ["armor", 3753], ["armor", 4330], ["weapon", 1201], ["weapon", 1827]]:
		var b22 := C.build(XGear.template(pair[0], pair[1]))
		for r in b22.rows:
			if str(r.head) in ["开场", "命中", "治疗", "普攻命中", "暴击"]:
				var body := str(r.text).get_slice("　", 1)
				var seen := {}
				for seg in body.split("，", false):
					if seen.has(seg):
						bad_22.append([pair, str(r.text)])
					seen[seg] = true
	_check("T938 P2-2 状态行按项去重无矛盾且保住狗铃双项", bad_22.is_empty(), bad_22)
	# P2-3：自身施加状态按 self 线封顶（伤害/元素 +30%，爆伤 +50%，负值不封）；开场挂给全队、随机队友的不记施加者，一样封（T946 终核 P1-4），治疗挂给队友的不封（W:1859 已在 dev.1108 改做深渊武器）
	var p23_cases := [
		["weapon", 1849, ["爆伤 +50%，1 回合", "伤害 −200%，1 回合"], ["+400%"]],
		["armor", 4330, ["自身附加「万仞」　全系伤害 +30%，整场战斗"], ["全系伤害 +200%"]],
		["armor", 4976, ["自身「毁灭2」　伤害 +30%，整场战斗"], ["+300%"]],
		["armor", 1714, ["自身附加「卓越」　全系伤害 +30%，3 回合"], ["+50%"]],
		["weapon", 1226, ["自身附加「卓越」　全系伤害 +30%，3 回合"], ["+50%"]],
		["armor", 3753, ["爆伤 +50%，伤害 +15%，整场战斗"], ["+55%"]],
		["weapon", 1201, ["全队「灼热武器」　火焰伤害 +30%，整场战斗"], []],
		["weapon", 1827, ["全队「扶摇千里」　全系伤害 +30%，3 回合"], ["+75%"]],
		["weapon", 1713, ["全队「桃太郎」　爆伤 +50%，3 回合"], ["再动"]],
		["weapon", 2003, ["目标附加「斡旋造化」", "爆伤 +200%"], []],
	]
	var bad_23 := []
	for c in p23_cases:
		var got: String = flat_txt.call(c[0], c[1])
		if not c[2].all(func(x): return got.contains(x)) or c[3].any(func(x): return got.contains(x)):
			bad_23.append([c[0], c[1], got])
	_check("T938 P2-3 自身、开场全队状态按 self 线封顶，治疗队友的不封", bad_23.is_empty(), bad_23)
	# P2-4：无触发路径 4 件 + 空状态 2 件清理，且绝不漏出原始代码与公式变量（T960 按 D546 补回 483/491/1100/574/1086/1566/241；T962 按装备给技补回 472 乱披风）
	var p24_cases := [
		["weapon", 402, ["跳跃射击", "再施放"]],
		["armor", 648, ["灵光连刃", "再施放"]],
		["armor", 498, ["神光斩", "额外造成"]],
		["weapon", 1025, ["袭杀暴击率"]],
		["weapon", 1355, ["atk =", "无数值效果"]],
		["weapon", 1356, ["atk =", "无数值效果"]],
	]
	var bad_24 := []
	for c in p24_cases:
		var got: String = flat_txt.call(c[0], c[1])
		if c[2].any(func(x): return got.contains(x)):
			bad_24.append([c[0], c[1], got])
	_check("T938 P2-4 无触发路径与空壳剧毒清干净无代码泄露", bad_24.is_empty(), bad_24)
	for i in [1355, 1356]:  # T952：虚弱剧毒接上了，照实写
		_check("T952 %d 写虚弱剧毒的实数" % i, flat_txt.call("weapon", i).contains("虚弱剧毒」　六维 −5%"), flat_txt.call("weapon", i))
	# P2-5：持续回合补齐 + 千骨/引星定稿 + 无 b.def 变量泄露（W:1860 已在 dev.1108 改做深渊武器）
	var a4331: String = flat_txt.call("armor", 4331)
	var p25_cases := [
		["armor", 1191, ["目标附加「污染者」　回合末受最大生命 3% 持续伤害（对首领每回合上限 5%），整场战斗"], []],
		["armor", 4331, ["回合末受施加者最大生命 1% 持续伤害，1～3 回合", "回合末受施加者物攻 ×0.1 + 施加者魔攻 ×0.1 持续伤害，1～3 回合"], ["b.def", "b.mdf", "a.mhp", "×15"]],
		["weapon", 1681, ["每回合回复 魔攻 ×6 生命，5 回合"], []],
		["weapon", 732, ["回合末受最大生命 29% 持续伤害（对首领每回合上限 5%），受疗 ×0.8，整场战斗"], []],
		["armor", 3604, ["每回合损失生命 25%，整场战斗"], []],
		["armor", 4372, ["每回合损失生命 25%，整场战斗"], []],
		["armor", 5198, ["自身「仙道·破虚」　前 3 回合伤害 +20%、爆伤 +25%；第 4 回合起转为常驻伤害 +8%，整场战斗"], []],
	]
	var bad_25 := []
	for c in p25_cases:
		var got: String = flat_txt.call(c[0], c[1])
		if not c[2].all(func(x): return got.contains(x)) or c[3].any(func(x): return got.contains(x)):
			bad_25.append([c[0], c[1], got])
	_check("T938 P2-5 持续回合补齐与千骨引星定稿", bad_25.is_empty(), bad_25)
	# P2-6 & P3-2 & P3-3：智识定稿、W:2222 去背景伪被动、W:1760 无物攻t、W:1678 暴击闪避合并 −50%
	var a4975: String = flat_txt.call("armor", 4975)
	var w2222: String = flat_txt.call("weapon", 2222)
	var w1760: String = flat_txt.call("weapon", 1760)
	var w1678: String = flat_txt.call("weapon", 1678)
	_check("T938 P2-6 智识的演算恢复定稿", a4975.contains("开场 自身「智识」，整场战斗：非必中技能命中后，每有 150,000 最大魔法追加 1 段（上限 10 段），每段为此次伤害 80%～120%"), a4975)
	_check("T938 P2-6 真我之钥去背景伪被动", not w2222.contains("执拗的花朵") and not w2222.contains("被动 "), w2222)
	_check("T938 P3-2 丧尸毒牙无物攻t且有回合", w1760.contains("回合末受施加者物攻 ×0.1 + 施加者幸运 ×0.1 持续伤害，1～3 回合") and not w1760.contains("物攻t") and not w1760.contains("atkt"), w1760)
	_check("T938 P3-3 遁龙柱暴击闪避合写 −50%", w1678.contains("暴击闪避 −50%") and not w1678.contains("暴击闪避 −25%"), w1678)
	# P2-7：归池／停用状态按实战实读（W:1868 已在 dev.1108 改做深渊武器）
	var p27_cases := [
		["weapon", 2010, ["开场 自身「紫炎」　伤害 +10%，整场战斗"], ["造成伤害结果", "×2.49"]],
		["weapon", 2011, ["开场 自身「紫炎混沌」　伤害 +10%，整场战斗"], ["造成伤害结果", "×10"]],
		["weapon", 4002, ["自身「极光剑一」　伤害 +10%，整场战斗"], ["造成伤害结果", "×1.2"]],
		["weapon", 2025, ["开场 自身「天顶剑」　免疫死亡，整场战斗"], ["造成伤害结果", "结算伤害 ×2", "×2"]],
	]
	var bad_27 := []
	for c in p27_cases:
		var got: String = flat_txt.call(c[0], c[1])
		if not c[2].all(func(x): return got.contains(x)) or c[3].any(func(x): return got.contains(x)):
			bad_27.append([c[0], c[1], got])
	_check("T938 P2-7 归池状态按实战 +10% 写、天顶剑停用倍率去掉", bad_27.is_empty(), bad_27)
	# P2-8：四件旧装再动（T826 清理）去掉，其余效果保留；对照组神魔战纹保留再动
	var p28_cases := [
		["armor", 4304, ["开场 全队「星痕」　敏捷 +16%，3 回合"], ["吻月", "再动"]],
		["weapon", 1410, ["怨魂之力:幽魂", "免疫怨魂之力:暴戾、破阵——狂攻"], ["再动"]],
		["weapon", 1713, ["开场 全队「桃太郎」　爆伤 +50%，3 回合"], ["再动"]],
		["weapon", 1834, ["限制 占用副手"], ["子午乾坤", "再动"]],
		["armor", 4536, ["再动 +20%"], []],
	]
	var bad_28 := []
	for c in p28_cases:
		var got: String = flat_txt.call(c[0], c[1])
		if not c[2].all(func(x): return got.contains(x)) or c[3].any(func(x): return got.contains(x)):
			bad_28.append([c[0], c[1], got])
	_check("T938 P2-8 四件已清理再动去掉、对照组保留", bad_28.is_empty(), bad_28)
	# P2-9：三件状态每回合回血按 cap_actor_hrg 封顶 10% 写，回魔 100% 不动
	var p29_cases := [
		["armor", 4116, ["每回合回复生命 10%，每回合回复魔法 100%"], ["回复生命 100%"]],
		["armor", 4135, ["每回合回复生命 10%，每回合回复魔法 100%"], ["回复生命 100%"]],
		["armor", 4136, ["每回合回复生命 10%，每回合回复魔法 100%"], ["回复生命 100%"]],
	]
	var bad_29 := []
	for c in p29_cases:
		var got: String = flat_txt.call(c[0], c[1])
		if not c[2].all(func(x): return got.contains(x)) or c[3].any(func(x): return got.contains(x)):
			bad_29.append([c[0], c[1], got])
	_check("T938 P2-9 状态回血封顶 10%、回魔 100% 不动", bad_29.is_empty(), bad_29)
	# P3-4：不朽的龙鳞复活概率 60% 实读（丹书铁券无 below 保持立即复活）
	var a4968: String = flat_txt.call("armor", 4968)
	var w1232: String = flat_txt.call("weapon", 1232)
	_check("T938 P3-4 复活状态按 cond.below 实读概率", a4968.contains("受致命伤时 60% 概率复活") and not a4968.contains("立即复活") and w1232.contains("受致命伤时立即复活"), [a4968, w1232])
	# P2-10：装备自带正回生封顶 10%（5 件），回魔不动
	var p210_cases := [
		["weapon", 2011, ["+10% 回生", "+1,000% 回魔"], ["+1,000% 回生"]],
		["armor", 4477, ["+10% 回生", "+15% 回魔"], ["+15% 回生"]],
		["armor", 4484, ["+10% 回生", "+15% 回魔"], ["+15% 回生"]],
		["armor", 4967, ["+10% 回生"], ["+30% 回生"]],
		["armor", 4974, ["+10% 回生"], ["+100% 回生"]],
	]
	var bad_210 := []
	for c in p210_cases:
		var got: String = flat_txt.call(c[0], c[1])
		if not c[2].all(func(x): return got.contains(x)) or c[3].any(func(x): return got.contains(x)):
			bad_210.append([c[0], c[1], got])
	_check("T938 P2-10 装备自带回生封顶 10%、回魔不动", bad_210.is_empty(), bad_210)
	# P2-11：给敌人挂的元素承伤，卡面跟着实战走：T943 开着（默认）写出来，关掉就隐藏；自身／队友那份一直在。表里第 3、4 列是关着时该有、不该有的
	var p211_cases := [
		["armor", 2939, [], ["神圣击破", "神圣承伤"]],
		["armor", 4288, [], ["赤珠指环", "火焰承伤"]],
		["armor", 4292, [], ["八千梦", "奥术承伤"]],
		["armor", 4321, ["命中 自身附加「天破」\u3000所有元素承伤 +15%，1～5 回合"], ["目标附加「天破」", "+30%"]],
		["armor", 4536, ["开场 敌方全体「启示·道争（神魔战纹）」\u3000最大生命 +30%，最大魔法 +30%，双抗 +30%，幸运 +30%，每回合回复生命 5%，攻击速度 +100%，再动 +20%，整场战斗"], ["所有元素承伤 −15%"]],
		["armor", 4999, ["专属 小明"], ["龙虎", "雷电伤害", "2 回合"]],
		["weapon", 1406, [], ["痛苦加深", "所有元素承伤"]],
		["weapon", 1677, ["命中 目标附加「最后的轻语」\u3000物抗 −11%，3 回合"], ["物理承伤"]],
		["weapon", 1680, [], ["太虚", "火焰承伤"]],
		["weapon", 1682, ["命中 目标附加「最后的轻语」\u3000物抗 −11%，3 回合"], ["物理承伤"]],
		["weapon", 1708, ["成长 人物每升 1 级"], ["椰子锤", "逆伤", "所有元素承伤"]],
		["weapon", 1736, [], ["佛光刻印", "神圣承伤"]],
		["weapon", 1833, [], ["蔑视", "物理承伤"]],
		["weapon", 1843, ["命中 自身附加「陨星」"], ["斩魄", "目标附加"]],
		["weapon", 1891, [], ["佛光刻印", "神圣承伤"]],
		["weapon", 2003, ["治疗 目标附加「斡旋造化」"], ["云势滔天", "敌方全体"]],
		["weapon", 4002, ["自身附加「陨星」"], ["斩魄"]],
		["armor", 4330, ["自身附加「地渊」", "大地承伤 +200%", "黑暗承伤 +200%"], []],
	]
	var on_211 := {2939: ["神圣承伤 +15%"], 4288: ["火焰承伤 +30%"], 4292: ["奥术承伤 +88%"], 4536: ["所有元素承伤 −15%"], 4999: ["雷电承伤 +10%"], 1406: ["所有元素承伤 +15%"], 1677: ["物理承伤 +30%"], 1680: ["火焰承伤 +35%", "物理承伤 −25%"], 1682: ["物理承伤 +30%"], 1708: ["所有元素承伤 +50%"], 1736: ["神圣承伤 +25%"], 1833: ["物理承伤 +15%"], 1843: ["目标附加「斩魄」\u3000物理承伤 +30%"], 1891: ["神圣承伤 +25%"], 2003: ["敌方全体「云势滔天」\u3000所有元素承伤 +30%"], 4002: ["目标附加「斩魄」\u3000物理承伤 +30%"], 4321: ["目标附加「天破」\u3000所有元素承伤 +30%"]}
	var bad_211 := []
	for on in [true, false]:
		XTianqiElements.FOE_STATE_ELEM = on
		for c in p211_cases:
			var got: String = flat_txt.call(c[0], c[1])
			if on and on_211.has(c[1]):
				if not on_211[c[1]].all(func(x): return got.contains(x)):
					bad_211.append(["开", c[1], got])
			elif not c[2].all(func(x): return got.contains(x)) or c[3].any(func(x): return got.contains(x)):
				bad_211.append(["关", c[0], c[1], got])
	XTianqiElements.FOE_STATE_ELEM = true
	var old_deck := XTianqiElements.DECK
	XTianqiElements.DECK = false
	var a4288_on: String = flat_txt.call("armor", 4288)
	var a4999_on: String = flat_txt.call("armor", 4999)
	XTianqiElements.DECK = old_deck
	_check("T938 P2-11 敌方状态元素承伤按实战动态隐藏且恢复后自动写回", bad_211.is_empty() and a4288_on.contains("火焰承伤 +30%") and a4999_on.contains("雷电承伤 +10%"), [bad_211, a4288_on, a4999_on])
	# T943：W:1063 普攻换成 884，必挂暗影印记，数值要上卡
	var w1063: String = flat_txt.call("weapon", 1063)
	_check("T943 暗影之击卡面写出暗影印记的承伤", w1063.contains("「暗影印记」：黑暗承伤 +20%，整场战斗"), w1063)
	# P2-12＋T955＋T1024：W:466 名刀 饮血只写吸血（实回多少随怪的折血倍数变），并标每段回复上限
	var w466: String = flat_txt.call("weapon", 466)
	_check("T938 P2-12 名刀饮血普攻吸血不写百分比", w466.contains("吸血，每段最多回复最大生命 10%（与词条吸血共用上限）") and w466.count("最多回复") == 1 and w466.count("吸血") == 2 and not w466.contains("吸取造成伤害"), w466)
	# P3-7＋T944：凡真受首领每回合 5% 封顶的敌方持续扣血均统一写「（对首领每回合上限 5%）」，不叠两遍、不留旧句「首领最多」；自身扣血不误加（A:4328 敌我全体合为单行并保留封顶注记）
	var bad_37 := []
	for pair in [
		["armor", 3754, "每回合损失生命 8%（对首领每回合上限 5%）"],
		["armor", 3757, "每回合损失生命 8%（对首领每回合上限 5%）"],
		["weapon", 1593, "每回合损失生命 8%（对首领每回合上限 5%）"],
		["weapon", 1612, "每回合损失生命 8%（对首领每回合上限 5%）"],
		["weapon", 1886, "每回合损失生命 8%（对首领每回合上限 5%）"],
		["weapon", 1127, "每回合损失生命 5%（对首领每回合上限 5%）"],
		["weapon", 1141, "回合末受最大生命 43% 持续伤害（对首领每回合上限 5%）"],
		["weapon", 732, "回合末受最大生命 29% 持续伤害（对首领每回合上限 5%）"],
		["armor", 2617, "回合末受最大生命 100% 持续伤害（对首领每回合上限 5%）"],
		["weapon", 404, "回合末受最大生命 4% 持续伤害（对首领每回合上限 5%）"],
		["armor", 1191, "回合末受最大生命 3% 持续伤害（对首领每回合上限 5%）"],
		["weapon", 1731, "（对首领每回合上限 5%）"],
		["weapon", 1415, "（对首领每回合上限 5%）"],
		["weapon", 1666, "每回合损失生命 3%（对首领每回合上限 5%）"],
		["weapon", 1674, "每回合损失生命 2%（对首领每回合上限 5%）"],
		["armor", 4328, "敌我全体「邪目领域」"],
	]:
		var got: String = flat_txt.call(pair[0], pair[1])
		if not got.contains(pair[2]) or got.contains("首领最多") or got.count("对首领每回合上限 5%") != 1:
			bad_37.append([pair, got])
	var r4328: Array = (C.build(XGear.template("armor", 4328)).rows as Array).filter(func(r): return str(r.head) == "开场")
	if r4328.size() != 1 or not str(r4328[0].text).contains("（对首领每回合上限 5%）"):
		bad_37.append(["A:4328_merge", r4328])
	for self_pair in [["armor", 3604], ["armor", 4327], ["armor", 4310]]:
		var sg: String = flat_txt.call(self_pair[0], self_pair[1])
		if sg.contains("首领最多") or sg.contains("对首领每回合上限"):
			bad_37.append([self_pair, sg])
	_check("T938 P3-7＋T944 首领掉血封顶 5% 统一注明、不叠写、自身扣血不误加", bad_37.is_empty(), bad_37)
	# dev.1108 并入校验：深渊武器数据直出完整保留
	var bad_abyss := []
	for pair in [["weapon", 1858, "「灼瞳」"], ["weapon", 1859, "「拔枪」"], ["weapon", 1860, "「怒龙之咬」"], ["weapon", 1868, "「余火」"]]:
		var got: String = flat_txt.call(pair[0], pair[1])
		if not got.contains(pair[2]):
			bad_abyss.append([pair, got])
	_check("T938 并 dev.1108 深渊武器直出完整保留", bad_abyss.is_empty(), bad_abyss)
	# P3-8：我方状态元素承伤相加（W:1843、W:4002 陨星自然承伤 +30%，非 +32.25%）
	var w1843_38: String = flat_txt.call("weapon", 1843)
	var w4002_38: String = flat_txt.call("weapon", 4002)
	_check("T938 P3-8 我方状态元素承伤相加 +30%", w1843_38.contains("自然承伤 +30%") and not w1843_38.contains("32.25%") and w4002_38.contains("自然承伤 +30%") and not w4002_38.contains("32.25%"), [w1843_38, w4002_38])
	# P3-9：W:4002 目标附加「天之帝王」超敌方暴击上限改写「暴击率提高到上限」（对照组 A:4329 50% 不超保留）
	var a4329_39: String = flat_txt.call("armor", 4329)
	# T1023 起极光剑一的天之帝王挂自己；这条考的是「挂给敌人超上限」的写法，关掉开关取旧数据当样例
	XTianqiBase.TUNE_T1023 = false
	XTianqiSkills.reload_table()
	var w4002_foe: String = flat_txt.call("weapon", 4002)
	XTianqiBase.TUNE_T1023 = true
	XTianqiSkills.reload_table()
	_check("T938 P3-9 敌方超暴击上限写提高到上限、未超保留", w4002_foe.contains("目标附加「天之帝王」\u3000暴击率提高到上限，3 回合") and not w4002_foe.contains("+150%") and w4002_38.contains("自身附加「天之帝王」\u3000暴击率 +150%") and a4329_39.contains("暴击率 +50%"), [w4002_foe, w4002_38, a4329_39])
	# P3-10：W:1238、A:4105 极度冰寒补写「吸血 ×0.6」
	var w1238_310: String = flat_txt.call("weapon", 1238)
	var a4105_310: String = flat_txt.call("armor", 4105)
	_check("T938 P3-10 极度冰寒补写吸血 ×0.6", w1238_310.contains("受疗 ×0.2，吸血 ×0.6，2 回合") and a4105_310.contains("受疗 ×0.2，吸血 ×0.6，2 回合"), [w1238_310, a4105_310])


func _click(c: Control, at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	c._gui_input(e)


## 装备详情页：拖着滚不弹词条、松手才弹；手柄焦点有框；折行的词条第二行也能点；没凑够的套装档压暗
func _tips(s: XState) -> void:
	_check("没有名字的内部招不写空书名号", range(1, 3000).all(func(i): return XDB.rec("Skills", i).is_empty() or not XTianqiGearCard._skill(i).contains("「」")) and range(1, 3000).any(func(i): return not XDB.rec("Skills", i).is_empty() and str(XDB.rec("Skills", i).get("name", "")).strip_edges() == ""))
	s.party = [1]
	var a := s.actor(1)
	var it := _item(s, "armor", 4012, AFF)
	var g := XSkinGearDetail.new()
	add_child(g)
	g.size = Vector2(300, 420)
	g.set_data(it, a, null, false)
	var made := g._head.duplicate()
	for k in 3:
		await get_tree().process_frame
	_check("牌头开页时排好，绘制时不再排整张牌", made.title == g._head.title and g._head.icon != null and not FileAccess.get_file_as_string("res://modes/xiyou/ui/skin/skin_gear_detail.gd").get_slice("func _draw() -> void:", 1).get_slice("\nfunc ", 0).contains("card_data("))
	var dims: Array = g._rows.filter(func(r): return bool(r.get("dim", false)))
	_check("没凑够的套装档压暗，凑够的不压", not dims.is_empty() and dims.all(func(r): return XSkinGearDetail.row_colors(r) == [XUiSkin.TEXT_3, XUiSkin.TEXT_3]) and XSkinGearDetail.row_colors({"color": XUiSkin.TEXT}) == [XUiSkin.TEXT_2, XUiSkin.TEXT])
	g.scroll_by(0)
	var tall := -1
	while tall < 0 and g.scroll < g.max_scroll() + 1.0:   # 找到折成两行的那条
		await get_tree().process_frame
		tall = g.state_hits().find_custom(func(h): return int(h.state_id) >= XSkinCard.TIP_BASE and h.rect.size.y > 40.0 and h.rect.position.y >= 0.0 and h.rect.end.y <= g.body.size.y)
		if tall < 0:
			if g.scroll >= g.max_scroll():
				break
			g.scroll_by(40)
	_check("折行的词条整条都能点", tall >= 0, g.state_hits())
	if tall < 0:
		g.queue_free()
		return
	var hit: Dictionary = g.state_hits()[tall]
	var host := g._state_card_host
	var at := g.body.position + Vector2(hit.rect.position.x + 20.0, hit.rect.end.y - 6.0)   # 点第二行
	if XUiSkin.TOUCH_V2:
		_click(g, at, true)
		_check("按下不弹", host.open_state_id() == 0)
		var mv := InputEventMouseMotion.new()
		mv.position = at + Vector2(0, 40)
		g._gui_input(mv)
		mv = mv.duplicate()
		mv.position = at   # 拖出去又拖回来：松手时正好落在词条上，也不能弹
		g._gui_input(mv)
		_click(g, at, false)
		_check("拖过再松手不弹", host.open_state_id() == 0)
		_click(g, at, true)
		_click(g, at, false)
	else:
		_check("触屏新做法开着", false)
	_check("点第二行也弹这一条", host.open_state_id() != 0 and str(host.state_popup_data().get("name", "")) == str(hit.name), [host.open_state_id(), hit])
	host.close_state_popup()
	# 手柄焦点：框画在第几条上（XSkinNumRows.draw_focus 记下最近一次的位置）
	await get_tree().process_frame
	await get_tree().process_frame
	XSkinNumRows.last_focus = Rect2()
	host.focus_state(0)
	g.body.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	var f0: Dictionary = g.state_hits()[0]
	_check("手柄焦点有高亮框", XSkinNumRows.last_focus.has_area() and absf(XSkinNumRows.last_focus.position.y - f0.rect.position.y) <= 2.0 and absf(XSkinNumRows.last_focus.size.y - f0.rect.size.y) <= 3.0, [XSkinNumRows.last_focus, f0.rect])
	g.queue_free()
	# 小弹窗内容最多记这么多，新记的都在
	var last := 0
	for i in XSkinCard.TIP_CAP * 2:
		last = XSkinCard.tip_id({"name": "t%d" % i, "kind": "", "effect": "", "kv_rows": []})
	_check("弹窗内容有上限", XSkinCard.tips.size() <= XSkinCard.TIP_CAP and XSkinCard.tips.has(last), XSkinCard.tips.size())


func _card_text(c: XSkinCard) -> String:
	return str([c.title, c.subtitle, c.sections.map(func(q): return [q.get("cells"), q.get("cmp"), q.get("nums", []).map(func(r): return [r.num, r.name]), q.get("kv_rows", []).map(func(r): return [r.text, r.get("dim", false)])])])


## 切行缓存：来回切不重排；换装、升级、镶嵌、洗词条、存档变量变了都重排，和现算的一样
func _cache(s: XState) -> void:
	s.gear.clear()
	s.party = [9]
	var a := s.actor(9)
	a.change_level(80)
	for i in range(1, XDB.table("Armors").size()):
		var t := XGear.template("armor", i)
		if s.gear.size() < 6 and not t.is_empty() and int(t.get("etypeId", 0)) == 4 and a.can_equip(t) and not C.suit_ids(t).is_empty():
			s.gear.append(_item(s, "armor", i, [["mhp", "perfect"], ["mdf", "fine"]]))
	var bag := XItemScene.new()
	add_child(bag)
	for k in 4:
		await get_tree().process_frame
	bag._cat = 3
	bag._ok()
	var go := func(i): bag._index = i; bag._refresh()
	for i in 6:
		go.call(i)
	var n := bag.skin._cards.made
	for i in 12:
		go.call(i % 6)
	_check("背包来回切不重排", n >= 5 and bag.skin._cards.made == n, [n, bag.skin._cards.made])
	_check("新界面不再白排旧说明卡", not bag.help_card.visible and bag.help_card.rows.is_empty(), bag.help_card.rows.size())
	go.call(0)
	var fresh := func() -> String:
		var c := XSkinCard.new()
		c.setup(XSkinItemPage.card_data(bag._current(), false, null))
		var t := _card_text(c)
		c.free()
		return t
	var stone := {}   # 能加属性的强化石
	for r in XDB.table("Items"):
		if stone.is_empty() and r is Dictionary and (r.get("upgrade", {}) as Dictionary).get("armor", []).any(func(e): return str(e.op) == "param" and not e.param is String and int(e.param) == 0 and float(e.value) > 0.0 and not bool(e.get("random", false))):
			stone = r
	_check("找得到强化石", not stone.is_empty())
	for step in [
		["洗词条", func(r): r.tianqi_affixes[0].grade = "normal"], ["强化升级", func(r): XGearUpgrade.apply_effects(r, stone, false)],
		["改名", func(r): r["name"] = "改过的名字"], ["镶嵌", func(r): r["note"] = str(r.get("note", "")) + "<passiveCrHarmRi:15%>"],
	]:
		var was := _card_text(bag.skin.card)
		step[1].call(bag._current())
		go.call(0)
		var now := _card_text(bag.skin.card)
		_check("%s后重排" % step[0], now != was and now == fresh.call(), now)
	var m := bag.skin._cards.made
	s.variables[20] = int(s.variables.get(20, 0)) + 7
	go.call(0)
	_check("层数、养成变量变了重排", bag.skin._cards.made == m + 1)
	bag.queue_free()
	await get_tree().process_frame
	# 装备页：换装后（件数、换上后的角色、变化）全部重算
	var page := XEquipScene.new()
	add_child(page)
	for k in 6:
		await get_tree().process_frame
	page._slot = a.equip_slots().find(4)
	page._mode = "item"
	page._item_index = 1
	page._refresh()
	var sk: XSkinEquipPage = page.skin
	var t0 := sk.preview_actor(a)
	page._item_index = 2
	page._refresh()
	page._item_index = 1
	page._refresh()
	_check("装备页来回切用同一份", is_same(sk.preview_actor(a), t0))
	var hp := t0.param(0)
	var rec: Dictionary = page.candidates()[1].rec
	XGearUpgrade.apply_effects(rec, stone, false)
	page._refresh()
	_check("候选自己变了重算", sk.preview_actor(a).param(0) > hp and sk._compare.lines.any(func(l): return int(l.param) == 0 and int(l.delta) == int(sk.preview_actor(a).param(0)) - int(a.param(0))), [hp, sk.preview_actor(a).param(0), sk._compare])
	var was2: Array = sk._compare.lines.duplicate(true)
	XEquipment.change(s, a, page._slot, page.candidates()[0].rec)
	page._cand_rev += 1
	page._item_index = 1
	page._refresh()
	var want := XSkinEquipPage.change_lines(a, XEquipment.preview(a, page._slot, page._candidate()))
	_check("换装后变化重算", str(sk._compare.lines) == str(want.lines) and str(want.lines) != str(was2), [sk._compare.lines, want.lines])
	a.change_level(90)
	page._refresh()
	_check("人升级后重算", str(sk._compare.lines) == str(XSkinEquipPage.change_lines(a, XEquipment.preview(a, page._slot, page._candidate())).lines))
	page.queue_free()
	await get_tree().process_frame
	# P2-11：装备详情页槽位模式（t == null）下换装改变套装件数或环境变量变化时必须失效重排
	var g1 := _item(s, "armor", 3746)
	var g2 := _item(s, "armor", 3748)
	var keep_eq := a.equips.duplicate()
	var s_body := a.equip_slots().find(int(g1.etypeId))
	var s_hand := a.equip_slots().find(int(g2.etypeId))
	a.equips[s_body] = g1
	a.equips[s_hand] = null
	var gd := XSkinGearDetail.new()
	add_child(gd)
	gd.set_data(g1, a, null, false, g1)
	var before_txt := str(gd._rows.map(func(r): return str(r.get("text", ""))))
	a.equips[s_hand] = g2
	gd.set_data(g1, a, null, false, g1)
	var after_txt := str(gd._rows.map(func(r): return str(r.get("text", ""))))
	_check("详情页槽位模式换装后套装件数重排", before_txt.contains("1/6") and after_txt.contains("2/6"), [before_txt, after_txt])
	a.equips = keep_eq
	gd.queue_free()
	await get_tree().process_frame
	_check("敌人种族含 11 机械与 12 外界", C.RACES.get(11, "") == "机械" and C.RACES.get(12, "") == "外界", C.RACES)


const AFF := [["mmp", "normal"], ["mdf", "fine"], ["mhp", "perfect"], ["luk", "normal"], ["hrg", "fine"], ["reaction", "fine"], ["cri", "normal"]]


func _card(s: XState) -> void:
	var it := _item(s, "armor", 4012, AFF)
	var d := XSkinItemPage.card_data(it)
	var tags: Array = d.sections.map(func(q): return str(q.get("tag", "")))
	_check("四段次序", tags.slice(0, 4) == ["base", "gear_own", "gear_affix", "gear_suit"], tags)
	_check("不写段名", d.sections.all(func(q): return str(q.get("title", "")) == ""))
	var own: Array = _sec(d, "gear_own").nums.map(func(q): return str(q.num) + " " + str(q.name))
	_check("固有加成次序和写法", own == ["+35% 暴击率", "+20% 爆伤", "+35% 命中", "+35% 反击", "+2% 全系伤害", "+12% 技能伤害"], own)
	var af: Array = _sec(d, "gear_affix").nums
	_check("词条按天玄凡排，同成色照原次序", af.map(func(q): return str(q.key)) == ["mhp", "mdf", "hrg", "reaction", "mmp", "luk", "cri"], af.map(func(q): return q.key))
	_check("小方块写成色字", af.map(func(q): return str(q.tag)) == ["天", "玄", "玄", "玄", "凡", "凡", "凡"])
	_check("数字提前，没写号的补加号", str(af[2].num).begins_with("+") and str(af[2].name) == "每回合回复最大生命", af[2])
	_check("没有数字打头的照原句", str(af[3].num) == "" and str(af[3].name).contains("每回合") and str(af[3].name).contains("概率额外行动 1 次"), af[3])
	_check("卡上不再写成色前缀", af.all(func(q): return not str(q.name).contains("玄·") and not str(q.name).contains("天·")))
	_check("词条的暴击率和固有同名", str(af[6].name) == "暴击率", af[6].name)
	var tip: Dictionary = af[0].tip
	_check("点词条看三种成色的数", tip.kv_rows.map(func(q): return str(q.label)) == ["凡", "玄", "天"] and tip.kv_rows.map(func(q): return q.text).size() == 3 and tip.kv_rows[0].text != tip.kv_rows[2].text and str(tip.kind).contains("四阶") and str(tip.kind).contains("天"), tip)
	_check("成色色同技能档次", af[0].tag_color == Color(str(XTianqiSkillCategory._ensure().tiers.tianji.color)) and af[1].tag_color == Color(str(XTianqiSkillCategory._ensure().tiers.xuanji.color)), af[0].tag_color)
	_check("弹窗走牌上的小弹窗", XSkinCard.tips.get(XSkinCard.tip_id(tip)) == tip)
	_check("名目按属性色", af[0].spans[0][1] == XStatText.COLORS.hp and _sec(d, "gear_own").nums[0].spans[0][1] == XStatText.COLORS.cri)
	var groups := {}
	for q in d.sections:
		for r in q.get("nums", []) + q.get("kv_rows", []):
			groups[str(r.group)] = true
	_check("每项带来源", groups.keys().all(func(g): return C.GROUPS.has(g)) and groups.has("固有加成") and groups.has("随机词条") and groups.has("套装"), groups.keys())
	var flat := C.flat_rows(it)
	_check("展开页也分段（属性、固有、词条、套装、背景、完整规则）", flat[0].has("cells") and flat.filter(func(r): return r.has("sep")).size() == 5 and not flat[-1].has("sep"), flat.map(func(r): return r.keys()))
	C.ENABLED = false
	_check("开关能退回", not XSkinItemPage.card_data(it).sections.any(func(q): return str(q.get("tag", "")).begins_with("gear_")))
	C.ENABLED = true


## 七印装备跟别的装备一个排法；头上那行「成色」不写；每一件毕业武器、神器的句子都要在卡上
func _qiyin(s: XState) -> void:
	var rng := XRandomStream.create("0123012301230123", "qiyin")
	var g3 := ["putong", "ji", "shangpin"]
	var mk := func(part: String) -> Dictionary: return XTianqiQiyinEquip.make({"kind": "set", "seal": "bai", "part": part, "true_seal": part == "head", "grades": g3}, "jianxian", rng)
	var a := s.actor(1)
	var keep := a.equips.duplicate()
	for part in ["body", "hands"]:
		var w: Dictionary = mk.call(part)
		a.equips[a.equip_slots().find(int(w.etypeId))] = w
	var head: Dictionary = mk.call("head")
	var d := XSkinItemPage.card_data(head, true, a)
	var tags: Array = d.sections.map(func(q): return str(q.get("tag", "")))
	_check("七印套装件分段", tags == ["base", "gear_affix", "gear_suit"], tags)
	_check("七印小字", str(d.subtitle).begins_with("白印 · 七印套装 · 神话 · ") and not str(d.subtitle).contains("真印") and str(d.subtitle).ends_with("级"), d.subtitle)
	var all := JSON.stringify(d.sections.map(func(q): return [q.get("nums", []).map(func(r): return str(r.num) + str(r.name)), q.get("kv_rows", q.get("rows", [])).map(func(r): return r.text)]))
	_check("七印不写成色行、不带成色前缀", not all.contains("成色") and not all.contains("天·") and not all.contains("玄·"), all)
	var af: Array = _sec(d, "gear_affix").nums
	_check("七印词条有方块、按天玄凡", af.map(func(q): return str(q.get("tag", ""))) == ["天", "玄", "凡"], af.map(func(q): return q.get("tag")))
	var su: Array = _sec(d, "gear_suit").kv_rows
	_check("七印套装写已穿几件", str(su[0].text).ends_with("3/6") and str(su[1].text) == "头、甲、手、腰、裤、鞋" and su[1].spans.filter(func(q): return q[1] == XUiSkin.TEXT).map(func(q): return q[0]) == ["头", "甲", "手"] and su.slice(2).map(func(r): return bool(r.dim)) == [false, false, true], su)
	a.equips[a.equip_slots().find(int(head.etypeId))] = mk.call("head")
	_check("换同一部位不多算一件", str(C.qiyin_suit_rows(head, a)[0].text).ends_with("3/6"))
	_check("没有穿的人只写共几件", str(C.qiyin_suit_rows(head, null)[0].text).ends_with("共 6 件") and str(C.qiyin_suit_rows(head, null)[1].label) != "部位")
	a.equips = keep
	var bad := []
	var n := [0]
	var put := func(it: Dictionary, want: Array) -> void:
		var got := "".join(PackedStringArray(C.build(it).rows.map(func(r): return C._bare(str(r.text)))))
		for fx in want:
			n[0] += 1
			if not got.contains(C._bare(C.group_nums(C._clean(str(fx.text))))):
				bad.append([it.name, fx.text, got])
	for w in XTianqiQiyinGear.weapons():
		for t in [w.get("type")] if w.get("type") != null else ["sword"]:
			var tn := str(XTianqiQiyinEquip.weapon_type(str(t)).get("name", "剑"))
			var it: Dictionary = XTianqiQiyinEquip.make({"kind": "weapon", "seal": w.seal, "wtype": tn, "true_seal": true, "grades": g3}, "jianxian", rng)
			if it.is_empty():
				bad.append([w.key, "造不出来"])
				continue
			var zg := str(it.qiyin.key) == XTianqiQiyinEffects.ZHIGE_KEY
			var eff: Array = (XTianqiQiyinGear.school(w.seal).mark + XTianqiQiyinGear.weapon(str(it.qiyin.key)).effects).filter(func(x): return str(x.code) != "random_unique").map(func(x): return XTianqiQiyinEffects.zhige_fx(x) if zg else x)
			put.call(it, eff.filter(func(x): return not x.is_empty()) + XTianqiQiyinGear.school(w.seal).true_extra)
	for af2 in XTianqiQiyinGear.artifacts():
		put.call(XTianqiQiyinEquip.make_artifact(str(af2.key)), af2.effects + af2.get("costs", []))
	_check("毕业武器、神器一句不少", bad.is_empty() and n[0] >= 40, [n, bad])


## 天衣：常驻在前、唤醒在后，词条是方块行
func _robe(s: XState) -> void:
	var bad := []
	for id in range(XYunshang.ROBE_FIRST, XYunshang.ROBE_END):
		var it := _item(s, "armor", id, AFF)
		var d := XSkinItemPage.card_data(it)
		var rows: Array = _sec(d, "gear_kv").get("kv_rows", [])
		var heads := rows.map(func(r): return str(r.head)).filter(func(x): return x in ["常驻", "唤醒"])
		if heads != ["常驻", "唤醒"] or _sec(d, "gear_affix").get("nums", []).size() != 7 or rows.any(func(r): return str(r.text).contains("特效")):
			bad.append([id, heads, rows.map(func(r): return r.text)])
	_check("天衣常驻、唤醒、七条词条", bad.is_empty(), bad.slice(0, 2))
	var g := XSkinGearDetail.new()
	add_child(g)
	g.set_data(_item(s, "armor", XYunshang.ROBE_FIRST, AFF), null, null, false)
	_check("天衣展开页词条不写两遍", not g._rows.any(func(r): return str(r.get("text", "")).contains("随机词条")), g._rows.map(func(r): return r.get("text")))
	g.queue_free()


## 洗词条、吸取、熔炼：每条行首一个方块（凡也有），次序就是槽位次序
func _slots(s: XState) -> void:
	s.party = [1]
	s.gold = 9999999
	s.gear.clear()
	var it := _item(s, "armor", 4012, AFF)
	s.gear.append(it)
	var ws := XAlienWorkshop.new()
	ws.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ws)
	for k in 4:
		await get_tree().process_frame
	for i in ws.skin_tabs.size():
		if str(ws.skin_tabs[i][0]).begins_with("装备重铸"):
			ws.skin_tab = i
			ws._skin_tab_name = str(ws.skin_tabs[i][0])
	ws.render(true)
	for k in 4:
		await get_tree().process_frame
	var lines: Array = ws.find_children("*", "", true, false).filter(func(c): return c is XSkinNumRows.Line and not c.is_queued_for_deletion())
	_check("洗词条每条有方块、按槽位", lines.map(func(c): return str(c.item.tag)) == ["凡", "玄", "天", "凡", "玄", "玄", "凡"] and lines.map(func(c): return str(c.item.key)) == AFF.map(func(x): return x[0]), lines.map(func(c): return c.item.get("tag")))
	var foot = ws.find_children("Foot", "", true, false).filter(func(c): return not c.is_queued_for_deletion())
	_check("洗词条最后一条下面留空", foot.size() == 1 and foot[0].size.y >= 20.0 and foot[0].get_index() == foot[0].get_parent().get_child_count() - 1, foot)
	_check("洗词条行有高度、不带文字前缀", not lines.is_empty() and lines.all(func(c): return c.size.y >= 20.0 and not str(c.item.name).contains("·")), lines.map(func(c): return c.size))
	ws.queue_free()
	await get_tree().process_frame
	var lb := XTianqiQiyinEquip.melt_label({"key": "mhp", "grade": "normal"})
	var t := XMVText.new(XMVText.convert_escapes(lb))
	t.run()
	_check("熔炼选条行首是方块", t.glyphs[0].get("grade", "") == "normal" and XMVText.plain(lb).ends_with("生命") and XMVText.plain(lb).begins_with("+"), [lb, XMVText.plain(lb)])


## 背包：16:9 一列、名字写全；宽屏两列也写全
func _bag(s: XState) -> void:
	for w in [Vector2i(1280, 720), Vector2i(1560, 720)]:
		get_window().content_scale_size = w
		get_window().size = w
		var p := XItemScene.new()
		add_child(p)
		for k in 4:
			await get_tree().process_frame
		p._cat = 3
		p._refresh()
		await get_tree().process_frame
		var l: XSkinList = p.skin.list
		var cell := l.cell_rect(0).size.x
		var f := XUiSkin.font("body")
		var room := cell - 28.0 - l.icon_size - 10.0 - XSkinList.RIGHT_GAP - XUiSkin.font("num").get_string_size("1/9,999", HORIZONTAL_ALIGNMENT_LEFT, -1, l.right_size).x
		_check("背包 %d 宽放得下八个字" % w.x, room >= f.get_string_size("不死蚩尤盔甲甲甲", HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x, [room, l.columns, l.size])
		_check("背包 %d 数量照旧" % w.x, l.items.size() > 0 and str(l.items[0].right) == "1/9,999" and l.columns == p.skin.columns, l.items.size())
		if w.x == 1280:  # 穿在身上的那件：套装写穿着它的人穿了几件
			var a := s.actor(1)
			var keep := a.equips.duplicate()
			var on := XTianqiQiyinEquip.make({"kind": "set", "seal": "bai", "part": "body", "grades": ["ji", "ji", "ji"]}, "jianxian", XRandomStream.create("0123012301230123", "qiyin"))
			a.equips[a.equip_slots().find(int(on.etypeId))] = on
			p._index = maxi(0, p.entries().find_custom(func(e): return e.get("owner") != null and XTianqiQiyinEquip.is_qiyin(e.rec)))
			p._mode = "list"
			p._refresh()
			_check("背包里穿着的写已穿几件", _sec({"sections": p.skin.card.sections}, "gear_suit").get("kv_rows", [{"text": ""}])[0].text == "胜而又胜　1/6", _sec({"sections": p.skin.card.sections}, "gear_suit"))
			a.equips = keep
			p._mode = "category"
		p._cat = 0
		p._refresh()
		_check("物品页签还是两列 %d" % w.x, l.columns == 2)
		p.queue_free()
		await get_tree().process_frame


func _rename() -> void:
	_check("成色三个名字", ["normal", "fine", "perfect"].map(func(g): return XTianqiAffixText.grade_name(g)) == ["凡", "玄", "天"])
	_check("七印成色", ["putong", "shangpin", "ji"].map(func(g): return XTianqiQiyin.grade_name(g)) == ["凡", "玄", "天"])
	_check("长句前缀", XTianqiAffixText.line("mhp", 4, "perfect").begins_with("天·") and XTianqiAffixText.line("mhp", 4, "fine").begins_with("玄·") and not XTianqiAffixText.line("mhp", 4, "normal").contains("·"))
	var bad := []
	for e in XTianqiAffixText.data().affixes:
		if RegEx.create_from_string("暴击(?![率时伤])|命中率").search(str(e.line).replace("暴击闪避", "").replace("被暴击时", "")) != null:
			bad.append(e.line)
	_check("词条行名目统一", bad.is_empty(), bad)
	_check("品质的普通没改", str(XUiSkin.QUALITY_NAMES[0]) == "普通")


func _numbers() -> void:
	var one := C.num_item({"label": "承伤", "text": "每段 −1500", "key": "flat"})
	_check("数字千分位", one.num == "−1,500" and one.name == "每段承伤", one)
	_check("相同破防标签只算一次", is_equal_approx(float(C._collect({"traits": [], "note": "<DepassiveHarmRe01:8%><DepassiveHarmRe01:8%>", "meta": {}})["pen:1"]), 0.08))
	var rows := C.stat_rows({"el:1": 0.1, "el:2": 0.1, "el:3": 0.1, "el:4": 0.1, "el:5": 0.1, "el:6": 0.1, "el:7": 0.1, "el:8": 0.1, "el:9": 0.1, "el:10": 0.05})
	_check("全系不吞掉治疗", rows.any(func(r): return r.label == "治疗" and r.text == "+5%") and rows.any(func(r): return r.text == "全系 +10%"), rows)


func _layout() -> void:
	var f := XUiSkin.font("body")
	var items := [{"num": "+35%", "name": "暴击率"}, {"num": "+20%", "name": "爆伤"}, {"num": "+12%", "name": "技能伤害"}, {"num": "+8%", "name": "火焰、寒冰、雷电、大地、自然伤害无视双抗，再长也要折行写完"}]
	for w in [150.0, 220.0, 360.0, 900.0]:
		var got := {}
		var over := []
		for line in XSkinNumRows.layout(items, 2, w, 17, f):
			for p in line:
				var t := "".join(PackedStringArray(p.spans.map(func(q): return str(q[0])))).substr(p.from, p.to - p.from)
				got[p.item.name] = str(got.get(p.item.name, "")) + t
				if p.x + p.nx + f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x > w + 17.0:
					over.append(t)
		_check("宽 %d 不截断" % w, items.all(func(q): return str(got.get(q.name, "")).replace(" ", "") == str(q.name).replace(" ", "")), got)
		_check("宽 %d 不出界" % w, over.is_empty(), over)
	_check("宽的两个一排", XSkinNumRows.layout(items.slice(0, 2), 2, 360.0, 17, f).size() == 1)
	_check("窄的一排一个", XSkinNumRows.layout(items.slice(0, 2), 2, 150.0, 17, f).size() == 2)


func _pages(s: XState) -> void:
	var d := XSkinItemPage.card_data(_item(s, "armor", 4012, AFF))
	var probe := XSkinCard.new()
	probe.pad = 0.0
	var measure := func(secs):
		probe.sections = secs
		return probe.natural_height(320.0)
	var all := func(secs: Array) -> Array:
		var out := []
		for q in secs:
			out.append_array(q.get("cells", []).map(func(c): return str(c)))
			out.append_array(q.get("nums", []).map(func(c): return str(c.num) + str(c.name)))
			out.append_array(q.get("kv_rows", q.get("rows", [])).map(func(c): return str(c.text)))
		return out
	var pages := C.pack_pages(d.sections, 200.0, measure)
	var joined := []
	for p in pages:
		joined.append_array(all.call(p))
	_check("分页不丢不重", joined == all.call(d.sections) and pages.size() > 2, [pages.size(), joined.size()])
	_check("每页不超高", pages.all(func(p): return float(measure.call(p)) <= 200.0 or all.call(p).size() <= 2))
	probe.free()


## 商店、仓库、打造这类页：装备卡放不下时能展开看全；换成别的牌就还原
func _fold() -> void:
	var page := XSkinTemplatePage.new()
	add_child(page)
	await get_tree().process_frame
	page.set_card(XSkinItemPage.card_data(XGear.template("armor", 4012)))
	page.card.size = Vector2(320, 300)
	page.card.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	_check("装备卡开折叠", page.card.fold)
	page.set_card({"title": "别的"})
	_check("换别的牌还原", not page.card.fold)
	page.card.fold = true
	page.set_card(XSkinItemPage.card_data(XGear.template("armor", 4012)))
	page.set_card({"title": "别的"})
	_check("页面自己开的折叠不动", page.card.fold)
	page.queue_free()
	await get_tree().process_frame


func _list(s: XState) -> void:
	s.gear.clear()
	s.party = [9]
	var a := s.actor(9)
	a.change_level(80)
	var ids := []
	for i in range(1, XDB.table("Armors").size()):
		var t := XGear.template("armor", i)
		if not t.is_empty() and int(t.get("etypeId", 0)) in a.equip_slots() and int(t.get("etypeId", 0)) == 4 and a.can_equip(t) and not C.base_params(t).is_empty() and float(C.base_params(t)[0]) > 1000.0:
			ids.append(i)
	for i in ids.slice(0, 30):
		s.gear.append(_item(s, "armor", i, [["mhp", "perfect"]]))
	var page := XEquipScene.new()
	add_child(page)
	for k in 6:
		await get_tree().process_frame
	page._slot = a.equip_slots().find(4)
	page._mode = "item"
	page._cand_rev += 1
	page._item_index = 0
	page._refresh()
	await get_tree().process_frame
	var bad := []
	var n := 0
	for i in mini(5, page.candidates().size() - 1):
		page._item_index = i
		page._refresh()
		var row: Dictionary = page.skin.list.items[i + 1]
		var rec: Dictionary = page.candidates()[i].rec
		var mp := XSkinEquipPage.main_param(rec)
		var cmp := {}
		for q in page.skin.card.sections:
			for r in q.get("cmp", []):
				cmp[str(r[0])] = r
		var r: Array = cmp.get(C.PARAM[mp], ["", "", 0])
		n += 1
		if row.right != "+" + str(r[1]) or row.right2.trim_prefix("▲").trim_prefix("▼") != (XMenu._group(absi(int(r[2]))) if int(r[2]) != 0 else ""):
			bad.append([rec.name, row.right, row.right2, r])
	_check("列表和卡同一个数、带千分位", n >= 3 and bad.is_empty(), [n, bad])
	var list: XSkinList = page.skin.list
	if list.items.size() > list.visible_rows() + 2:
		list.scroll_to(list.items.size())
		for k in 40:   # 一次翻进来很多行，分几帧补完
			if not list.items[-1].has("delta_param"):
				break
			await get_tree().process_frame
		_check("滚到底也补上变化", not list.items[-1].has("delta_param"), list.items[-1].keys())
	else:
		_check("滚到底也补上变化（候选不够一屏）", false, list.items.size())
	page.queue_free()
	await get_tree().process_frame


func _xiyou() -> void:
	XState.current = XState.new_game_blank()
	_check("西游档不走", not C.on() and not XTianqi.active(XState.current))
	var diff := []
	for i in range(1, 400, 7):
		var t := XGear.template("armor", i)
		if t.is_empty():
			continue
		C.ENABLED = true
		var x := str(XSkinItemPage.card_data(t).sections)
		C.ENABLED = false
		if x != str(XSkinItemPage.card_data(t).sections) or x.contains("nums"):
			diff.append(i)
	for aid in [132, 241, 271, 483, 484, 491, 498, 574, 648, 1023, 1086, 1179, 1566, 1584, 1713, 1714, 2939, 3560, 3600, 3604, 3670, 3753, 3754, 3757, 3785, 3875, 3900, 3902, 4012, 4027, 4076, 4105, 4116, 4131, 4135, 4136, 4137, 4141, 4242, 4256, 4288, 4292, 4304, 4321, 4329, 4330, 4331, 4336, 4477, 4484, 4535, 4536, 4544, 4967, 4968, 4974, 4975, 4976, 4999, 5198, 7904, 7911]:
		var t := XGear.template("armor", aid)
		if t.is_empty():
			continue
		C.ENABLED = true
		var x := str(XSkinItemPage.card_data(t).sections)
		C.ENABLED = false
		if x != str(XSkinItemPage.card_data(t).sections) or x.contains("nums"):
			diff.append(["A", aid])
	for wid in [36, 46, 67, 402, 466, 472, 732, 1025, 1100, 1159, 1177, 1183, 1201, 1226, 1238, 1355, 1356, 1406, 1410, 1503, 1504, 1588, 1593, 1612, 1644, 1667, 1673, 1675, 1677, 1678, 1680, 1681, 1682, 1684, 1692, 1694, 1708, 1713, 1736, 1742, 1760, 1827, 1833, 1834, 1842, 1843, 1849, 1851, 1858, 1859, 1860, 1868, 1886, 1891, 2001, 2003, 2010, 2011, 2025, 2222, 4002]:
		var t := XGear.template("weapon", wid)
		if t.is_empty():
			continue
		C.ENABLED = true
		var x := str(XSkinItemPage.card_data(t).sections)
		C.ENABLED = false
		if x != str(XSkinItemPage.card_data(t).sections) or x.contains("nums"):
			diff.append(["W", wid])
	C.ENABLED = true
	_check("西游档卡面不变", diff.is_empty(), diff)
	_check("西游档属性名不变", C.param_names() == XDB.system().terms.params)
	var g_xiyou := XGarou.relic_help_lines(XGear.template("armor", 7904))
	_check("西游档破限之心仍保留原版十行", g_xiyou.size() == 10 and str(g_xiyou).contains("物攻倍率") and str(g_xiyou).contains("伤害+33%"), g_xiyou.size())
