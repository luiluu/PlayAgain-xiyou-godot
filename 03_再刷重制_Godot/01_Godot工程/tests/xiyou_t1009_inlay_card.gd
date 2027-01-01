extends Node
## T1009 专项：启封背包里宝珠、符石的牌面。每颗都比三处：牌上写的、镶嵌页预览、真镶到装备上穿起来角色多出来的。
## 另查：符石 280～305 单镶不加东西；神秘珠概率；下架丹药不写旧效果；看牌不动存档、不耗随机；西游档不变；翻页耗时。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const P := ["生命", "魔法", "物攻", "物抗", "魔攻", "魔抗", "行动速度", "幸运"]
## 只有这几类不逐项对数：开场状态开战才挂（代表数里写死）、习得的招只核学到了、其余是说明文字
const NO_TOTAL := ["开场", "习得", "说明", "共鸣", "上限", "", "部位"]
var kit
var s: XState
var a: XActor
var foe: XEnemy
var gears := {}
var share := {}
var _pass := 0
var _total := 0
var _skipped := {}


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, got = "") -> void:
	_total += 1
	_pass += 1 if ok else 0
	if not ok:
		print("  FAIL ", name, "  ", got)


func _rows(d: Dictionary, head := "") -> Array:
	var out := []
	for sec in d.sections:
		if head == "" or str(sec.get("title", "")).begins_with(head):
			out.append_array(sec.get("kv_rows", []))
	return out


static func _t(rows: Array) -> Array:
	return rows.map(func(r): return "%s|%s" % [r.label, r.text])


## 这一类里等级最高的一件空白装备（没有镶嵌）；宝物、轻甲没有 80 级的，按它自己的光耀度折算
func _gear(kind: String, type: int) -> Dictionary:
	var key := "%s%d" % [kind, type]
	if not gears.has(key):
		var best := {}
		for r in XDB.table("Weapons" if kind == "weapon" else "Armors"):
			if not r is Dictionary or str(r.get("name", "")) == "" or int(r.get("wtypeId" if kind == "weapon" else "atypeId", 0)) != type:
				continue
			var g := XGear.create(kind, int(r.id), s)
			if g.is_empty() or int(g.get("wtypeId" if kind == "weapon" else "atypeId", 0)) != type or not XTianqiGear.applies(g) or not best.is_empty() and XTianqiGear._level(g) <= XTianqiGear._level(best):
				continue
			best = g
			if XTianqiGear._level(g) >= 80:
				break
		if not best.is_empty():
			best.instanceId = "t1009_" + key
			best.upgradeSlots = 6
			best.originalUpgradeSlots = 6
			best.upgrades = []
		gears[key] = best
	return (gears[key] as Dictionary).duplicate(true)


func _first(kind: String, types: Array) -> Dictionary:
	for t in types:
		var g := _gear(kind, int(t))
		if not g.is_empty():
			return g
	return {}


## 穿上这件以后角色身上的数：固定八项＋各种百分比的总数
func _read(g: Dictionary) -> Dictionary:
	XTianqiGear.clear_effective_cache()
	a.equips.fill(null)
	var slot := maxi(a.equip_slots().find(int(g.get("etypeId", 1))), 0)
	a.equips[slot] = g
	XSkillShare.refresh(s, share)   # 装备给的被动由队伍技能刷新学上（地图上空闲时跑的就是它）
	a.refresh_passive()
	a.param_mark_dirty()
	var out := {}
	for i in 8:
		out["f%d" % i] = float(a.param_plus(i))
		out["p%d" % i] = a.param_rate(i)
		out["pb%d" % i] = a.param_base(i) / maxf(a.param_base_direct(i), 1.0)
	for i in 10:
		out["x%d" % i] = a.xparam(i) if i > 0 else a.traits_sum(XBattler.TRAIT_XPARAM, 0)   # 命中有九成保底，读保底之前的
	out["tpmax"] = a.max_tp()
	var pc := a.passive_cache()
	var by: Dictionary = pc.bySource
	var sum := func(d: Dictionary) -> float: return d.values().reduce(func(x, y): return x + float(y), 0.0)
	out["bonus"] = sum.call(by.globalHarmRi)
	out["crit"] = sum.call(by.critHarmRi)
	for pair in [["passiveELUP", "el:"], ["elementAmplify", "el:"], ["skillTypeDvup", "sk:"], ["SkETypeHarmRi", "wt:"], ["skillPass", "skp:"]]:
		for k in by[pair[0]]:
			var key: String = pair[1] + str(k)
			out[key] = float(out.get(key, 0.0)) + sum.call(by[pair[0]][k])
	for pair in [["All", pc.consumeReduce.all], ["Mf", pc.consumeReduce.byType.Mf], ["Zj", pc.consumeReduce.byType.Zj]]:
		out["use:" + pair[0]] = float(pair[1]) / 100.0
	for pair in [["All", pc.critPush.all], ["Mf", pc.critPush.byType.Mf], ["Zj", pc.critPush.byType.Zj]]:
		out["cri:" + pair[0]] = float(pair[1]) / 100.0
	for id in pc.critPush.bySkill:
		out["cri:%d" % id] = float(pc.critPush.bySkill[id]) / 100.0
	out["drop"] = XTianqiDrop.party_bonus(s, [a]) / 100.0
	for e in pc.penetratePercent:   # 无视双抗：读结算时真用的那个数
		out["pen:" + str(e)] = float(XTianqiLedger.def_ignore_summary(a, foe, int(e), {"physicalDefenseRate": 1.0, "magicalDefenseRate": 1.0}, [], {}).pen)
	for i in 10:
		out["s%d" % i] = a.sparam(i)
	for e in range(1, 16):
		out["rate:%d" % e] = a.element_rate(e)
	var imm_types := []
	var typed_ids := {}
	if XTianqiBuffType.on():
		for sk in a.skills():
			for t in XTianqiBuffType.types(str(sk.get("note", "")), "ImmunityBuff"):
				if not imm_types.has(t):
					imm_types.append(t)
				for sid in XTianqiBuffType.ids(t):
					typed_ids[int(sid)] = true
	var resists := a.traits_set(XBattler.TRAIT_STATE_RESIST)
	if not imm_types.is_empty() and typed_ids.keys().all(func(sid): return resists.has(int(sid))):
		out["@免疫|" + "、".join(PackedStringArray(imm_types))] = 1.0
	for id in resists:
		if not typed_ids.has(int(id)):
			out["imm:%d" % int(id)] = 1.0
	# 「@」开头的不是能力数，是牌上该有的整行（「@~」只核开头）
	out["@gold"] = XTianqiMoney.income_bonus([a], s) / 100.0
	for id in pc.certainHit.bySkill:
		out["@招式|「%s」必中" % XDB.rec("Skills", id).name] = 1.0
	if a.is_preserve_tp():
		out["@效果|战斗结束保留 TP"] = 1.0
	for pair in [["recPushStates", "治疗"], ["pushStates", "命中"]]:
		for x in pc[pair[0]]:
			out["@~%s|%d%% 概率目标附加「%s」" % [pair[1], int(x.probability), XDB.rec("States", int(x.stateId)).name]] = 1.0
	return out


func _diff(before: Dictionary, after: Dictionary) -> Dictionary:
	var out := {}
	for k in after:
		var v: float = after[k] - float(before.get(k, 0.0))
		if k == "@gold" and absf(v) > 1e-6:
			k = "@精魂掉落率|" + XTianqiGearCard._pct(v)
		if str(k)[0] == "p" and str(k).length() == 2:   # 八项百分比各来源连乘
			v = after[k] / before[k] - 1.0
		if absf(v) > 1e-6:
			out[k] = v + (1.0 if XTianqiGearCard._is_rate(k) else 0.0)
	if a.skills().any(func(x): return int(x.id) == 3868) and out.has("s6"):   # 黄金律法是全队共享的光环，牌上写成一句
		_check("黄金律法物魔承伤一样", is_equal_approx(out.s6, out.s7), out)
		out["@效果|全队获得「黄金律法」（承伤 %s）" % XTianqiGearCard._pct(out.s6 - 1.0)] = 1.0
		out.erase("s6")
		out.erase("s7")
	return out


## 牌上这一节（rows）和角色多出来的（got）、镶嵌页预览（lines）对数
func _same(tag: String, rows: Array, got: Dictionary, lines: Array, g: Dictionary) -> void:
	var card := _t(rows)
	var flat := []
	var cap := {}
	var want := []
	for k in got:
		if str(k)[0] == "@":
			var head := str(k).trim_prefix("@").trim_prefix("~")
			var hit := card.filter(func(t): return str(t).begins_with(head) if str(k)[1] == "~" else t == head)
			_check(tag + " 写了没漏 " + head, hit.size() == 1, card)
			want.append_array(hit)
		elif str(k)[0] == "f":
			var i := int(str(k).substr(1))
			var pw := XTianqiGemPower.power_of(g, i)
			var gb := XTianqiGear.gem_base(g)
			var exact_full := XTianqiGemPower.full_value(float(gb[i]), i)
			var exact_delta := exact_full * pw
			var row := card.filter(func(t): return str(t).begins_with(P[i] + "|"))
			var num := float(str(row[0]).get_slice("|", 1).replace("−", "-")) if row.size() == 1 else NAN
			_check(tag + " 面板 " + P[i], num == float(roundi(exact_full)) and absf(exact_delta - float(got[k])) <= 1.0, [row, exact_full, pw, got[k]])
			flat.append(["光耀%d%%" % roundi(pw * 100.0), exact_delta])
		else:
			cap[k] = got[k]
	var ok := lines.slice(1).size() == flat.size()
	for i in flat.size() if ok else 0:   # 「光耀100%　物理攻击 +50」
		var l := str(lines[i + 1])
		ok = ok and l.begins_with(flat[i][0]) and absf(float(l.get_slice(" ", l.get_slice_count(" ") - 1)) - flat[i][1]) <= 1.0
	_check(tag + " 镶嵌页", ok, [lines, flat])
	want.append_array(_t(XTianqiSkinShow._ability_rows(cap)))
	for t in want:
		_check(tag + " 百分比", card.has(t), [t, card])
	for t in card:
		var lab := str(t).get_slice("|", 0)
		if want.has(t) or P.has(lab):
			if not want.has(t):
				_check(tag + " 没多写 " + lab, got.has("f%d" % P.find(lab)), card)
			continue
		_skipped[lab] = int(_skipped.get(lab, 0)) + 1
		_check(tag + " 牌上多写", NO_TOTAL.has(lab), [t, want])


func _run() -> void:
	kit = Kit.new("t1009_inlay_card")
	XUiSkin.FORCE = true
	s = Kit.new_game()
	a = s.members()[0]
	foe = XEnemy.new().setup(1, 1)
	_orbs()
	_stones()
	_runes_and_random()
	_fixed_numbers()
	_others()
	_quiet()
	await _pages()
	_speed()
	_west()
	print("  没有现成总数、只核了被动在身的行：", _skipped)
	XUiSkin.FORCE = false
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": _pass, "total": _total}))
	get_tree().quit(0 if _pass == _total else 1)


func _orbs() -> void:
	var n := 0
	for rec0 in XDB.table("Items"):
		if not rec0 is Dictionary:
			continue
		var rec := XDB.rec("Items", int(rec0.id))
		for type in XOrbs.parse(rec).types:
			n += 1
			var weapon := str(type) == XOrbs.WEAPON_TYPE
			var g := _first("weapon" if weapon else "armor", range(1, 20))
			g.augmentSlots = [type]
			g.augmentSlotItems = [XOrbs.NONE]
			g.augmentSlotEnable = [true]
			var before := _read(g.duplicate(true))
			var lines := XTianqiGemPower.preview_lines(g, rec, "augment", 0)
			XOrbs.install_to_slot(g, rec, 0)
			var after := _read(g)
			var rows := _rows(XSkinItemPage.card_data(rec, false), "镶武器孔" if weapon else "镶防具孔")
			var tag := "宝珠 %d %s" % [rec.id, rec.name]
			_check(tag + " 不空", not rows.is_empty())
			_same(tag, rows, _diff(before, after), lines, g)
			for id in XSkillShare._ids(XSkillShare._learn_re, str(rec.note)):
				_check(tag + " 被动在身 %d" % id, a.skills().any(func(k): return int(k.id) == id))
	_check("宝珠颗数", n >= 100, n)
	print("  宝珠 ", n)


func _stones() -> void:
	var n := 0
	for rec0 in XDB.table("Items"):
		if not rec0 is Dictionary:
			continue
		var rec := XDB.rec("Items", int(rec0.id))
		if XTianqiOrbs.DEAD_UPGRADES.has(int(rec.id)):
			continue
		var rule := XGearUpgrade.rule(rec)
		if rule.is_empty() or not rule.get("issues", []).is_empty():
			continue
		var d := XSkinItemPage.card_data(rec, false)
		for kind in ["weapon", "armor"]:
			var fx: Array = rule.get(kind, [])
			if fx.is_empty() or fx.any(func(e): return bool(e.get("random", false)) or str(e.op) == "slots"):
				continue
			n += 1
			var g := _first(kind, rule[kind + "Types"])
			var tag := "符石 %d %s %s" % [rec.id, rec.name, kind]
			_check(tag + " 有装备可试", not g.is_empty(), rule[kind + "Types"])
			if g.is_empty():
				continue
			_check(tag + " 能镶", XGearUpgrade.reason(g, rec, 1) == "", XGearUpgrade.reason(g, rec, 1))
			var before := _read(g.duplicate(true))
			var lines := XTianqiGemPower.preview_lines(g, rec, "upgrade")
			XGearUpgrade.apply_effects(g, rec, true, s)
			var got := _diff(before, _read(g))
			if XTianqiRunewords.is_rune_stone(int(rec.id)):
				_check(tag + " 单镶无效果", got.is_empty() and lines.is_empty(), [got, lines])
				_check(tag + " 写明用途", _t(_rows(d))[0] == "用途|单镶无属性，按序镶嵌组成符文之语" and not d.get("detail_sections", []).is_empty(), _t(_rows(d)))
				_check(tag + " 没有旧数", not _t(_rows(d)).any(func(x): return RegEx.create_from_string("\\d").search(x) != null), _t(_rows(d)))
				continue
			var head := "镶武器" if kind == "weapon" else "镶"
			if kind == "armor" and not rule.get("weapon", []).is_empty():
				head = "镶防具"
			_same(tag, _rows(d, head), got, lines, g)
	_check("符石条数", n >= 80, n)
	print("  符石 ", n)


## 神文单镶有属性，配方也要列；庚金一类随机镶嵌在法宝上真吃得到，范围和牌上一致
func _runes_and_random() -> void:
	for id in range(306, 315):
		var d := XSkinItemPage.card_data(XDB.rec("Items", id), false)
		var used := XTianqiRunewords.all_recipes().any(func(r): return (r.materials as Array).any(func(m): return int(m) == id))
		_check("神文 %d 说明" % id, d.desc == ("神文\n单镶自带属性，亦可按序组成符文之语" if used else "神文\n单镶即可为装备附加属性"), d.desc)
		_check("神文 %d 列出配方" % id, d.sections.any(func(x): return x.title == "可组成的符文之语") == used and d.has("detail_sections") == used, d.sections)
	for c in [[1826, 3], [1827, 5], [1828, 7]]:
		var rec := XDB.rec("Items", c[0])
		var rows := _t(_rows(XSkinItemPage.card_data(rec, false), "镶法宝"))
		_check("随机镶嵌 %d 牌面" % c[0], rows.size() == 6 and rows.all(func(t): return str(t).ends_with("随机 −%d～+%d" % [c[1], c[1] + 1])), rows)
		for edge in [[0.0, -float(c[1])], [0.9999, c[1] + 1.0]]:
			var g := XGear.create("armor", 13, s)   # 大罗剑胎：法宝
			g.upgradeSlots = 6
			g.originalUpgradeSlots = 6
			var before := _read(g.duplicate(true))
			XGear.force_roll = edge[0]
			XGearUpgrade.apply_effects(g, rec, true, s)
			XGear.force_roll = -1
			var after := _read(g)
			_check("随机镶嵌 %d 真涨 %d" % [c[0], edge[1]], range(2, 8).all(func(i): return after["f%d" % i] - before["f%d" % i] == edge[1]), edge)


## 背包页：药酒的状态不被「选目标」盖住（点了使用才展开名单）；16:9、20:9 放不下的都能按详情展开
func _pages() -> void:
	var ids := [2950, 287, 306, 1904, 521, 912, 940, 214]
	for id in ids:
		s.gain_item(id, 1)
	for vp in [["16比9", Vector2(1280, 720), 0], ["20比9", Vector2(1560, 720), 1]]:
		XUiSkin.touch_override = vp[2]
		var page := XItemScene.new()
		add_child(page)
		await _frames(4)
		page.skin.layout.view_override = vp[1]
		page.skin.relayout()
		for id in ids:
			var tag := "%s %d" % [vp[0], id]
			page._mode = "list"
			var idx := -1
			for cat in XShop.CATEGORIES.size():
				page._cat = cat
				idx = page.entries().find_custom(func(e): return int(e.rec.get("id", 0)) == id)
				if idx >= 0:
					break
			_check(tag + " 在背包里", idx >= 0)
			if idx < 0:
				continue
			page._index = idx
			page._refresh()
			await _frames(1)
			var c: XSkinCard = page.skin.card
			_check(tag + " 放得下或能展开", c.fold or c.natural_height(c.size.x) <= c.size.y + 0.5, c.natural_height(c.size.x))
			_check(tag + " 名单没盖住说明", not page.skin.targets.visible)
			for sec in c.sections:
				_check(tag + " 标题一行放得下", str(sec.get("title", "")).length() <= 14, sec.get("title", ""))
			if id == 912:
				page._ok()
				if page._mode == "action":
					page._act = 0
					page._ok()
				await _frames(1)
				_check(tag + " 点使用后出名单", page._mode == "actor" and page.skin.targets.visible, page._mode)
		page.queue_free()
		await _frames(2)
	XUiSkin.touch_override = -1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## 写死的代表数：数据或换算一改就要有人看见
func _fixed_numbers() -> void:
	for c in [
		[2950, "镶武器孔", ["物攻|+5%", "物理伤害|+8%"]],
		[443, "镶武器孔", ["魔攻|+217", "火焰伤害|+5%"]],
		[666, "镶武器孔", ["无视双抗|0.25%", "招式|「陨星碎」伤害 +12%"]],
		[2006, "镶武器孔", ["寒冰伤害|+10%"]],
		[2051, "镶武器孔", ["TP 上限|+20", "伤害|+5%", "开场|自身：攻击速度 +100%，整场战斗"]],
		[261, "镶武器", ["物攻|+75"]],
		[1025, "镶武器", ["物攻|+93", "魔攻|+93", "物理伤害|+5%"]],
		[306, "镶武器", ["物理伤害|+1%"]],
		[1989, "镶武器", ["强化插槽|−1"]],
		[3006, "镶", ["生命|+6%", "回生|+15%"]],
		[2032, "镶", ["招式|「天堂之拳」暴击率 +8%", "招式|「天堂之拳」伤害 +12%", "招式|「天堂之拳」必中"]],
		[2046, "镶", ["治疗|+15%", "免疫|诅咒", "治疗|20% 概率目标附加「神赐」　六维 +5%，爆伤 +10%，伤害 +5%，3 回合"]],
		[2052, "镶", ["承伤|−25%", "回生|+5%", "基础生命|+25%"]],
		[2055, "镶", ["物品掉落率|+10%", "精魂掉落率|+10%"]],
		[3027, "鉴定可得品阶", []],
	]:
		var got := _t(_rows(XSkinItemPage.card_data(XDB.rec("Items", c[0]), false), c[1]))
		_check("代表数 %d" % c[0], got == c[2] if not c[2].is_empty() else got.size() >= 1, got)


func _others() -> void:
	for id in range(3027, 3032):
		var rows := _t(_rows(XSkinItemPage.card_data(XDB.rec("Items", id), false)))
		var want := XOrbs.probabilities(id).map(func(t): return str(t).replace(" ", "|"))
		_check("神秘珠 %d" % id, rows == want and not rows.is_empty(), [rows, want])
	for id in XTianqiOrbs.DEAD_UPGRADES:
		var d := XSkinItemPage.card_data(XDB.rec("Items", int(id)), false)
		_check("下架精华液 %d" % int(id), _t(_rows(d)) == ["效果|已下架，无法使用"] and d.sections.size() == 1, d.sections)
		_check("下架精华液 %d 不算镶嵌物" % int(id), str(d.desc) == "" and not ["fold", "state_hints", "category_tag", "detail_sections"].any(func(k): return d.has(k)), d.desc)
	for r in XTianqiLedger.PILL_RANGES:
		for id in range(int(r[0]), int(r[1]) + 1):
			var d := XSkinItemPage.card_data(XDB.rec("Items", id), false)
			_check("下架丹药 %d" % id, _t(_rows(d)) == ["效果|已下架，无法使用"] and d.sections.size() == 1, d.sections)
			_check("下架丹药 %d 没有旧说明" % id, not str(d.desc).contains("\n") and not ["fold", "state_hints", "category_tag", "detail_sections"].any(func(k): return d.has(k)), d.desc)
	var secs: Array = XSkinItemPage.card_data(XDB.rec("Items", 912), false).sections
	var titles := secs.map(func(x): return str(x.get("title", "")))
	_check("活力水写明概率", titles.has("活力水（50% 概率）") and titles.has("活力水负面（50% 概率）") and titles.has("无法战斗（5% 概率）"), titles)
	for id in [940, 960, 976, 415]:
		var rows := _t(_rows(XSkinItemPage.card_data(XDB.rec("Items", id), false)))
		_check("免疫不列一长串 %d" % id, rows.any(func(t): return str(t).contains("免疫「")) and rows.all(func(t): return str(t).length() < 40), rows)
	# T1029 按类型免疫宝珠（2046 九天玄女）：真读实机卡面核对「免疫|诅咒」，并验关开关时同步回退
	var rows_on := _t(_rows(XSkinItemPage.card_data(XDB.rec("Items", 2046), false), "镶武器孔"))
	_check("宝珠 2046 卡面写免疫诅咒", rows_on.has("免疫|诅咒"), rows_on)
	XTianqiBase.TUNE_T1029 = false
	XTianqiSkills.reload_table()
	var rows_off := _t(_rows(XSkinItemPage.card_data(XDB.rec("Items", 2046), false), "镶武器孔"))
	_check("宝珠 2046 关开关回退", not rows_off.has("免疫|诅咒"), rows_off)
	XTianqiBase.TUNE_T1029 = true
	XTianqiSkills.reload_table()


## 看牌不进背包、不改存档、不耗随机；看同号的武器不会把宝珠记成没效果
func _quiet() -> void:
	XOrbs._parsed.erase(2951)
	XSkinItemPage.card_data(XDB.rec("Weapons", 2951), false)
	_check("同号武器没有宝珠行", XOrbs.parse(XDB.rec("Weapons", 2951)).types.is_empty())
	_check("同号武器不串宝珠", not XOrbs.parse(XDB.rec("Items", 2951)).types.is_empty())
	a.equips.fill(null)
	a.refresh_passive()
	kit.save()
	var before := JSON.stringify(kit.raw())
	kit.save()
	var again := JSON.stringify(kit.raw())
	seed(1009)
	var want := [randi(), randi()]
	seed(1009)
	for id in [2950, 443, 306, 280, 3027, 1826, 1904, 912, 1497]:
		XSkinItemPage.card_data(XDB.rec("Items", id), true)
	_check("不耗全局随机", [randi(), randi()] == want)
	kit.save()
	var after := JSON.stringify(kit.raw())
	_check("存档不变", _strip(before) == _strip(again) and _strip(after) == _strip(again), after.length() - again.length())


## 存盘次数、时间、游戏时长每次都不一样，不比
func _strip(t: String) -> String:
	return RegEx.create_from_string("\"(?:saveCount|timestamp|playtime|play_time|saved_at|time|frames)\":[^,}]*").sub(t, "", true)


## 快速翻页：全部镶嵌物和药酒各排一遍牌
func _speed() -> void:
	var ids := []
	for r in XDB.table("Items"):
		if r is Dictionary and (not XOrbs.parse(r).types.is_empty() or not XGearUpgrade.rule(r).is_empty()):
			ids.append(int(r.id))
	var cache := XSkinItemPage.CardCache.new()
	for turn in ["第一遍", "第二遍"]:
		var all := []
		for id in ids:
			var rec := XDB.rec("Items", id)
			var t0 := Time.get_ticks_usec()
			cache.card(rec)
			all.append((Time.get_ticks_usec() - t0) / 1000.0)
		var top := all.max() as float
		var at: int = ids[all.find(top)]
		all.sort()
		print("  翻页 %s %d 张：中位 %.2f 毫秒，九五分位 %.2f，最慢 %.2f（%d）" % [turn, all.size(), all[all.size() / 2], all[int(all.size() * 0.95)], top, at])
		if turn == "第二遍":
			_check("翻页九五分位在一帧内", all[int(all.size() * 0.95)] < 16.0, all[int(all.size() * 0.95)])


func _west() -> void:
	XState.current = XState.new_game(2, 1, [8, 9])
	for id in [443, 280, 306, 3027, 912, 1497, 1989]:
		var d := XSkinItemPage.card_data(XDB.rec("Items", id), false)
		_check("西游档 %d 没多出栏目" % id, d.sections.all(func(x): return not x.has("kv_rows")), d.sections)
