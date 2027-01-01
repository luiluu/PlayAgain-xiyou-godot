class_name XTianqiSkinShow
extends RefCounted
## 【cc·天启篇·未经审查】新界面里天启篇专属数据的展示（界面风格提案 v0.7；盘点清册 #81、#82；新界面第 3A 批）。
## 只读数据、只管怎么显示，不改七印、号卷、装备的任何逻辑和随机数。共用的新界面页面（物品、装备、角色条）各调一行，
## 类名带 XTianqi 前缀：发行包里整份换成空壳（发行空壳.py），共用页面在发行包里拿到的是空结果（新皮肤在发行包本来就不开）。
##
## - #82 七印装备：物品／装备页的详情牌（XSkinItemPage.card_data）小字前加「黑印 · 七印套装 · 真印」（T907：成色看词条前的小方块，不另写一行；正文走 XTianqiGearCard）。
## - #82 号卷：详情牌把号卷自己的几行（效果、代价、获得、限制、号声）排成分节；「给谁学」右侧写各人已学几卷（已学会的写「已学会」）。
## - #81 七印外观：新界面的角色条（XSkinPartyStrip）里戴着七印外观的人，头像外圈换本印颜色、右下角放一枚小印。
## 开关：沿用新界面总开关 XUiSkin.ENABLED（O-467），不另开；只在新界面里被调。


## ---- #82 详情牌 ----

## d：XSkinItemPage.card_data 刚做好的牌（会被改）
static func dress_card(rec: Dictionary, d: Dictionary) -> void:
	if not XUiSkin.on():
		return
	if XTianqiQiyinEquip.is_qiyin(rec):
		_qiyin_card(rec, d)
		_group(d)
	elif XTianqiAffixText.robe_split_affixes(rec):
		_robe_card(rec, d)
		_group(d)
	elif trumpet_no(rec) > 0:
		_trumpet_card(rec, d)


## T907：七印、天衣牌上的大数也带千分位（跟别的装备卡一致）
static func _group(d: Dictionary) -> void:
	if not XTianqiGearCard.on():
		return
	for sec in d.get("sections", []):
		if sec is Dictionary and sec.has("rows"):
			sec["rows"] = (sec.rows as Array).map(func(r):
				if not (r is Dictionary) or r.has("spans") or not r.has("text"):
					return r
				var q: Dictionary = r.duplicate()
				q["text"] = XTianqiGearCard.group_nums(str(r.text))
				return q)


## T827（D460）：天启篇天衣详情牌——四节清晰排布：自带 → 神纹 → 随机词条（N 条 · X阶，多色 spans） → 说明
static func _robe_card(rec: Dictionary, d: Dictionary) -> void:
	var arows := XTianqiAffixText.skin_affix_rows(rec)
	if arows.is_empty():
		return
	var tn := XTianqiAffixText.tier_name(XTianqiAffixText.item_tier(rec))
	var affix_title := "随机词条（%d 条%s）" % [arows.size(), " · " + tn if tn != "" else ""]
	var affix_sec := {"title": affix_title, "rows": arows}
	var out := []
	var inserted := false
	for sec in d.get("sections", []):
		if not (sec is Dictionary):
			continue
		var s2: Dictionary = sec.duplicate()
		if str(s2.get("title", "")) == "词条":
			s2["title"] = "神纹"
			out.append(s2)
			out.append(affix_sec)
			inserted = true
		else:
			out.append(s2)
	if not inserted:
		out.append(affix_sec)
	d.sections = out


## T827（D460）：装备详情弹窗（XSkinGearDetail tab 0）补上天衣随机词条着色行
static func dress_detail_rows(rec: Dictionary, rows: Array) -> void:
	if not XUiSkin.on() or XTianqiGearCard.applies(rec) or not XTianqiAffixText.robe_split_affixes(rec):   # T907：新排法已经带了词条
		return
	var arows := XTianqiAffixText.skin_affix_rows(rec)
	if arows.is_empty():
		return
	var tn := XTianqiAffixText.tier_name(XTianqiAffixText.item_tier(rec))
	rows.append({"text": "—— 随机词条（%d 条%s） ——" % [arows.size(), " · " + tn if tn != "" else ""], "color": XUiSkin.GOLD})
	for r in arows:
		rows.append({"text": str(r.text), "color": r.color})


## T827（D460）：装备对比——比较 cur_item（当前槽装备）与 cand_item（候选装备）的神纹与随机词条变化，返回 XSkinCard 分节（无变化返回 {}）
static func compare_affix_section(cur_item: Dictionary, cand_item: Dictionary) -> Dictionary:
	var rows := compare_affix_lines(cur_item, cand_item)
	return {"title": "词条与神纹变化", "rows": rows, "overflow_hint": "还有 %d 条（Y 查看全部）"} if not rows.is_empty() else {}


## 词条与神纹变化行 [{text, color}]（XSkinEquipPage 右牌与 XSkinGearDetail tab 1 共用）
static func compare_affix_lines(cur_item: Dictionary, cand_item: Dictionary) -> Array:
	if not XUiSkin.on() or not XTianqiAffixRoll.YUNSHANG_ROBE_V1 or not XTianqiAffixRoll.on():
		return []
	var cur_robe := XYunshang.is_robe(cur_item)
	var cand_robe := XYunshang.is_robe(cand_item)
	var cur_aff: Array = cur_item.get("tianqi_affixes", []) if cur_item.get("tianqi_affixes") is Array else []
	var cand_aff: Array = cand_item.get("tianqi_affixes", []) if cand_item.get("tianqi_affixes") is Array else []
	if not cur_robe and not cand_robe:
		return []
	if is_same(cur_item, cand_item):
		return []
	var rows := []
	if cand_robe and (not cur_robe or int(cur_item.get("base", 0)) != int(cand_item.get("base", 0))):
		rows.append({"text": "+ 神纹：%s（常驻＋唤醒）" % str(cand_item.get("baseName", cand_item.get("name", ""))), "color": XUiSkin.UP})
	if cur_robe and (not cand_robe or int(cur_item.get("base", 0)) != int(cand_item.get("base", 0))):
		rows.append({"text": "- 神纹：%s" % str(cur_item.get("baseName", cur_item.get("name", ""))), "color": XUiSkin.DOWN})
	var cur_map := _affix_text_map(cur_aff)
	var cand_map := _affix_text_map(cand_aff)
	for k in cand_map.keys():
		var nv: Dictionary = cand_map[k]
		if not cur_map.has(k):
			rows.append({"text": "+ " + str(nv.line), "color": XUiSkin.UP})
		elif str(cur_map[k].line) != str(nv.line):
			rows.append({"text": "~ %s（原：%s）" % [str(nv.line), str(cur_map[k].line)], "color": XUiSkin.GOLD_LIGHT})
	for k in cur_map.keys():
		if not cand_map.has(k):
			rows.append({"text": "- " + str(cur_map[k].line), "color": XUiSkin.DOWN})
	return rows


static func _affix_text_map(list: Array) -> Dictionary:
	var out := {}
	for a in list:
		if not (a is Dictionary):
			continue
		var key := str(a.get("key", ""))
		var extra: Dictionary = a.get("extra", {}) if a.get("extra") is Dictionary else {}
		var sig := key
		if extra.has("element"):
			sig += ":" + str(extra.element)
		if extra.has("variant"):
			sig += ":" + str(extra.variant)
		var line := XTianqiAffixText.entry_line(a, int(a.get("tier", 1)))
		if line != "":
			out[sig] = {"line": line, "key": key}
	return out


static func _qiyin_card(rec: Dictionary, d: Dictionary) -> void:
	var head := XTianqiGearCard.qiyin_head(rec)
	var sub := str(d.get("subtitle", ""))
	d.subtitle = " · ".join(PackedStringArray(head)) + (" · " + sub if sub != "" else "")
	_drop_quality_rows(d)   # 品质已写在小字里（小A核查 P2：不重复「品质：…」那行）


## 牌上分节里去掉说明卡的「品质：…」行（小字已写）
static func _drop_quality_rows(d: Dictionary) -> void:
	for sec in d.get("sections", []):
		if sec.has("rows"):
			sec.rows = (sec.rows as Array).filter(func(r): return not str(r.get("text", "")).begins_with("品质："))
	d.sections = (d.get("sections", []) as Array).filter(func(sec): return not sec.has("rows") or not (sec.rows as Array).is_empty())


## ---- T1009：宝珠、符石一类镶嵌物，以及挂状态的药酒 ----
## 数不另抄：宝珠按 XOrbs.install_to_slot 真镶到一件空白装备上再读（启封新表、<继承词缀> 给的被动都在里面），
## 符石读强化同一份规则（XGearUpgrade.rule、XTianqiRunewords.skip_stone_effects），能力写成行走装备卡（XTianqiGearCard.stat_rows）。
## 原版备注里的「镶嵌效果」是旧数（陨落星写 155%，启封实给 12%），一律不读。

const INLAY_PART_MAX := 8
const INLAY_LABEL_MAX := 6   # 名目超过这么多字就写进右边，左列不撑宽


## 镶嵌物的详情：每种部位一节，一项一行；不是镶嵌物不动 d
static func dress_inlay_card(rec: Dictionary, d: Dictionary) -> void:
	if not XUiSkin.on() or not XTianqi.active(XState.current) or not XOrbs.is_item_rec(rec):   # 武器、防具有同号的，XOrbs.parse 按编号记，混进去会把宝珠记成没效果
		return
	var id := int(rec.get("id", 0))
	var secs := []
	var flat := false
	if XTianqiLedger.pill_delisted(id) or (XTianqiOrbs.on() and XTianqiOrbs.DEAD_UPGRADES.has(id)):   # 下架的丹药与宝物精华液吃不了／镶不上，旧效果不写
		d.sections = [_kv_sec("", [_kv("效果", "已下架，无法使用")])]
		d.desc = "" if XTianqiOrbs.DEAD_UPGRADES.has(id) else str(d.desc).get_slice("\n", 0)
		for k in ["fold", "state_hints", "category_tag", "detail_sections"]:
			d.erase(k)
		return
	var seal := XOrbs.seal_of(rec)
	if not seal.is_empty() and XTianqiOrbs.on():
		d.sections.append(_kv_sec("鉴定可得品阶", _seal_rows(seal)))
		return
	if XTianqiRunewords.skip_stone_effects(id):
		d.desc = "符石"
		d.sections.append(_kv_sec("", [_kv("用途", "单镶无属性，按序镶嵌组成符文之语")]))
		d.sections.append_array(_rune_secs(id, d))
		d["fold"] = true
		return
	for type in XOrbs.parse(rec).types:
		var got := _orb_rows(rec, str(type))
		flat = flat or bool(got.flat)
		secs.append(_kv_sec("镶武器孔" if str(type) == XOrbs.WEAPON_TYPE else "镶防具孔", got.rows))
	var rule := XGearUpgrade.rule(rec)
	for kind in ["weapon", "armor"]:
		var got := _stone_rows(rule.get(kind, []))
		if got.rows.is_empty():
			continue
		flat = flat or bool(got.flat)
		var parts := _part_names(rule, kind)
		if parts.length() > INLAY_PART_MAX:   # 标题只有一行，部位多了会被裁掉
			secs.append(_kv_sec("镶防具", [_kv("部位", parts)] + got.rows))
		else:
			secs.append(_kv_sec("镶" + parts, got.rows))
	if secs.is_empty():
		if not rule.is_empty():
			d.sections.append(_kv_sec("", [_kv("效果", "无法镶嵌")]))
		return
	var orb := XOrbs.spec_of(rec)
	var tail := []
	if not orb.is_empty() and XTianqiOrbs.on():
		d.desc = str(d.desc).get_slice("\n", 0).get_slice("（镶", 0)   # 原来逐行写在说明里的部位、属性、共鸣已经排成行
		var cfg := XOrbs.config()
		var sets: Array = cfg.families[int(orb.family)].get("sets", []).map(func(i): return str(cfg.sets[int(i)].name))
		if not sets.is_empty():
			tail.append(_kv("共鸣", "、".join(PackedStringArray(sets))))
			tail.append(_kv("", "全身集齐 2／3 种组件触发，详见宝珠坊「共鸣图谱」"))
		tail.append(_kv("上限", XTianqiOrbs.CAP_TEXT if XTianqiOrbs.ATTR_CAP else XTianqiOrbs.CAP_TEXT_OLD))
	if flat:
		tail.append(_kv("说明", XTianqiGemPower.NOTE))
	if not tail.is_empty():
		secs.append(_kv_sec("", tail))
	var runes := _rune_secs(id, d)   # 神文单镶有属性，多数同时也是符文之语的材料
	secs.append_array(runes)
	if XTianqiRunewords.on() and id >= XTianqiLedger.RUNE_ITEMS[0] and id <= XTianqiLedger.RUNE_ITEMS[1]:
		d.desc = "神文\n" + ("单镶即可为装备附加属性" if runes.is_empty() else "单镶自带属性，亦可按序组成符文之语")
	d.sections.append_array(secs)
	d["fold"] = true


static func _kv_sec(title: String, rows: Array) -> Dictionary:
	return {"title": title, "size": XUiSkin.FS_AUX_MAX, "tag": "inlay", "kv_rows": rows}


static func _kv(label: String, text: String) -> Dictionary:
	return {"label": label, "head": label, "text": text, "color": XUiSkin.TEXT}


## 能力表 → 行。能写成「名目　数」的名目在左、数在右同色；名目太长的（几系并写）照装备卡的短名目
static func _ability_rows(cap: Dictionary) -> Array:
	var out := []
	for r in XTianqiGearCard.stat_rows(cap):
		var it := XTianqiGearCard.num_item(r)
		if it.is_empty() or str(it.name).length() > INLAY_LABEL_MAX:
			var txt := str(r.text)
			if not it.is_empty():
				out.append(_kv(str(r.label), "%s %s" % [it.name, it.num]).merged({"spans": it.spans + [[" " + str(it.num), it.spans[-1][1]]]}))
				continue
			out.append(_kv(str(r.label), txt))
			continue
		var col: Color = it.spans[0][1]
		out.append(_kv(str(it.name), str(it.num)).merged({"label_color": col, "color": col, "spans": [[str(it.num), col]]}, true))
	return out


## 固定加的八项：写光耀 100% 的值（同图鉴），镶到低级装备上的实际值看镶嵌页
static func _flat_rows(base: Array) -> Array:
	var out := []
	for i in XTianqiGemPower.touched(base):
		var v := XTianqiGemPower.full_value(float(base[i]), i) if XTianqiBase.on() else float(base[i])
		var nm: String = XTianqiGearCard.PARAM[i]
		var col: Color = XTianqiGearCard.name_spans(nm)[0][1]
		var num := XTianqiGemPower._num(v).replace("-", "−")
		out.append(_kv(nm, num).merged({"label_color": col, "color": col, "spans": [[num, col]]}, true))
	return out


static func _orb_rows(rec: Dictionary, type: String) -> Dictionary:
	var gear := {"kind": "weapon" if type == XOrbs.WEAPON_TYPE else "armor", "id": 0, "base": 0, "name": "", "note": "", "meta": {}, "traits": [], "yep": {},
		"params": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "augmentSlots": [type], "augmentSlotItems": [XOrbs.NONE]}
	XOrbs.install_to_slot(gear, rec, 0)
	var rows := _flat_rows(gear.params)
	var flat := not rows.is_empty()
	rows.append_array(_ability_rows(XTianqiGearCard.stats(gear).cap))
	rows.append_array(_granted_rows(str(gear.note)))
	return {"rows": rows, "flat": flat}


## 宝珠给的被动（<ShareLearnSkill>）：几个被动的同一项加在一起写（承伤也是相加，见 XActor._sparam_now）；免疫、状态、必中、精魂另起行；主动招写「习得」
static func _granted_rows(note: String) -> Array:
	var sum := {}
	var extra := []
	var imm := []
	for id in XSkillShare._ids(XSkillShare._learn_re, note):
		var sk := XDB.rec("Skills", id)
		var raw := XTianqiGearCard._collect(sk)
		for k in raw:
			var v := XTianqiGearCard.capped(sk, k, float(raw[k]))
			sum[k] = v if not sum.has(k) else float(sum[k]) + v - (1.0 if XTianqiGearCard._is_rate(k) else 0.0)
		var sk_imm := XTianqiBuffType.types(str(sk.get("note", "")), "ImmunityBuff") if XTianqiBuffType.on() else []
		for t in sk_imm:
			if not imm.has(t):
				imm.append(t)
		var push := XTianqiGearCard.push_rows(str(sk.get("note", "")))
		for r in push:
			extra.append(_kv(str(r.label), str(r.text)))
		var said := XInlayBook.pos_texts(str(sk.get("note", ""))).filter(func(t): return str(t).contains("效果")).map(func(t): return XTianqiGearCard._clean(str(t).replace("\\c[1]", "").trim_prefix("效果").trim_prefix("：").trim_prefix(":")))
		var gold := _gold_bonus(sk)
		if gold > 0.0:
			extra.append(_kv("精魂掉落率", XTianqiGearCard._pct(gold)))
		for m in _certain_re.search_all(str(sk.get("note", ""))):
			extra.append(_kv("招式", XTianqiGearCard._skill(int(m.get_string(1))) + "必中"))
		if raw.is_empty() and push.is_empty() and sk_imm.is_empty():
			if int(sk.get("occasion", 0)) != 3 and int(sk.get("scope", 0)) > 0:
				extra.append(_kv("习得", "「%s」" % str(sk.get("name", ""))))
			else:
				for t in said:
					extra.append(_kv("效果", str(t)))
	if not imm.is_empty():
		extra.push_front(_kv("免疫", "、".join(PackedStringArray(imm))))
	return _ability_rows(sum) + extra


static var _certain_re := RegEx.create_from_string("<SkillCertainHit:\\s*(\\d+)>")


## 被动加的战斗金钱（0.1＝+10%），口径同 XTianqiMoney.income_bonus
static func _gold_bonus(sk: Dictionary) -> float:
	if not XTianqiMoney.INCOME or not XTianqiMoney.on() or not sk.get("meta", {}).has("passiveGRUP") \
			or XTianqiMoney._sec("income").get("ignore_skills", []).any(func(x): return int(x) == int(sk.id)):
		return 0.0
	return XActor._num(sk.meta.passiveGRUP) / 100.0


## 强化规则的一侧（武器或防具）→ 行
static func _stone_rows(effects: Array) -> Dictionary:
	var base := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var cap := {}
	var tail := []
	for e in effects:
		var v := float(e.get("value", 0))
		match str(e.get("op", "")):
			"param":
				if bool(e.get("random", false)):   # 掷法见 XGearUpgrade.apply_effects：−n ～ n+1
					tail.append(_kv(XTianqiGearCard.PARAM[int(e.param)], "随机 −%d～+%d" % [int(v), int(v) + 1]))
				else:
					base[int(e.param)] += v
			"element": cap["el:%d" % int(e.element)] = minf(v, _enhance_cap())
			"xparam": cap["x%d" % int(e.param)] = v
			"slots": tail.append(_kv("强化插槽", ("%+d" % int(v)).replace("-", "−")))
	var rows := _flat_rows(base)
	return {"rows": rows + _ability_rows(cap) + tail, "flat": not rows.is_empty()}


static func _enhance_cap() -> float:
	var c := XTianqiLedger.split_cap_line("enhance", "element_pct") if XTianqiLedger.split_caps_on() else -1.0
	return c if c >= 0.0 else INF


static func _part_names(rule: Dictionary, kind: String) -> String:
	var ids: Array = rule.get(kind + "Types", []).map(func(v): return int(v))
	if kind == "weapon" and ids.size() >= 12:
		return "武器"
	var names: Array = XDB.system().get(kind + "Types", [])
	ids.sort()
	return "、".join(PackedStringArray(ids.map(func(i): return str(names[i]))))


## 神秘珠：各品阶的鉴定概率，和宝珠坊读同一份层段表（XOrbs.probabilities）
static func _seal_rows(seal: Dictionary) -> Array:
	var out := []
	for i in seal.weights.size():
		if int(seal.weights[i]) != 0:
			var col := XOrbs.tier_color(i + 1)
			out.append(_kv(XOrbs.tier_name(i + 1), "%d%%" % int(seal.weights[i])).merged({"label_color": col, "color": col}, true))
	return out


## 这颗材料能组成哪几条符文之语；配方顺序放进 d 的「完整规则」。不是材料返回空
static func _rune_secs(id: int, d: Dictionary) -> Array:
	var rows := []
	var detail := []
	if not XTianqiRunewords.on():
		return rows
	for slot in [["weapon", "武器"], ["armor", "防具"]]:
		var names := []
		for r in XTianqiRunewords.all_recipes():
			var mats: Array = (r.materials as Array).map(func(m): return int(m))
			if str(r.slot) != slot[0] or not mats.has(id):
				continue
			names.append(str(r.name))
			var order := " → ".join(PackedStringArray(mats.map(func(m): return str(XDB.rec("Items", m).get("name", "")).get_slice(":", 1))))
			detail.append(_kv(str(r.name), "%s，第 %d 层起；%s" % [slot[1], XTianqiRunewords.unlock_floor(int(r.tier)), order]))
		if not names.is_empty():
			rows.append(_kv(slot[1], "、".join(PackedStringArray(names))))
	if not detail.is_empty():
		d["detail_sections"] = [_kv_sec("镶嵌顺序（从左到右）", detail)]
	return [] if rows.is_empty() else [_kv_sec("可组成的符文之语", rows)]


## 药酒、食物、合剂挂的状态（效果码 21）：一个状态一节，读状态本身；有概率或挂几个状态时写明是哪个、几成
static func item_state_secs(rec: Dictionary) -> Array:
	var out := []
	if not XUiSkin.on() or not XTianqi.active(XState.current) or not XOrbs.is_item_rec(rec):
		return out
	var adds: Array = rec.get("effects", []).filter(func(e): return int(e.get("code", 0)) == 21 and int(e.get("dataId", 0)) > 0)
	for e in adds:
		var st := XDB.rec("States", int(e.dataId))
		var fx := "使用后倒下" if int(e.dataId) == 1 else XTianqiGearCard.state_effect(st, true)
		if fx == "":
			continue
		var rows := []
		for t in _short_immune(fx.split("，", false)):
			rows.append(_kv("状态" if rows.is_empty() else "", t))
		var turns := XTianqiStateTip.turns_text(st)
		if turns != "" and int(e.dataId) != 1:
			rows.append(_kv("持续", turns))
		var pct := roundi(float(e.get("value1", 1.0)) * 100.0)
		var title := "%s（%d%% 概率）" % [st.name, pct] if pct < 100 else str(st.name) if adds.size() > 1 else ""
		out.append(_kv_sec(title, rows))
	return out


## 「免疫西瓜、椰子、……」一串同类状态名：三个以上只写头两个和总数
static func _short_immune(parts: Array) -> Array:
	return parts.map(func(p):
		if not str(p).begins_with("免疫"):
			return p
		var names := str(p).trim_prefix("免疫").split("、", false)
		var said := "".join(Array(names).slice(0, 2).map(func(n): return "「%s」" % n))
		return "免疫%s" % said + ("等 %d 种状态" % names.size() if names.size() > 2 else ""))


## 第几卷号卷（不是号卷返回 0）
static func trumpet_no(rec: Dictionary) -> int:
	if not XTianqiTrumpet.on() or str(rec.get("kind", "")) not in ["", "item"] or rec.has("wtypeId") or rec.has("atypeId"):
		return 0
	return XTianqiTrumpet.of_item(int(rec.get("id", 0)))


static func _trumpet_card(rec: Dictionary, d: Dictionary) -> void:
	var sc := XTianqiTrumpet.scroll(trumpet_no(rec))
	if sc.is_empty():
		return
	var s := XState.current
	var sub := ["号卷", "第 %d 卷" % int(sc.n)]
	if s != null:
		sub.append("持有 %d" % s.item_count(int(rec.get("id", 0))))
	d.subtitle = " · ".join(PackedStringArray(sub))
	d.desc = str(sc.get("lore", ""))
	var rows := XSkinTemplatePage.help_rows(XHelpCard.content(rec, "item", false, 300.0))
	# 说明卡第一段是道具说明（「天启号卷／学习后获得被动……」），牌上已有名字和小字，只留号卷自己的几行
	rows = rows.filter(func(r): return not str(r.text).begins_with("天启号卷") and not str(r.text).begins_with("学习后获得被动") \
		and not str(r.text).ends_with(str(sc.get("lore", ""))))   # 「号声」那行就是牌上的说明，不重复
	d.sections = [{"title": "", "rows": rows}] if not rows.is_empty() else []
	_drop_quality_rows(d)   # 「品质：神话　天启号卷·消耗品」：小字已有「号卷 · 第 n 卷」（小A核查 P2）


## 「给谁学」一行（XSkinItemPage.target_rows 做好的 row，会被改）：号卷写已学几卷；
## 开关 BOOK_DEFER_TARGETS 开着时，全部归秘籍格管的书（含 code 43 与心法／转换书／小药丸等非 43 项）统一按 row.dim（即实际能不能用）填状态字，绝不反向改 dim
static func dress_target(rec: Dictionary, a: XActor, row: Dictionary) -> void:
	if not XUiSkin.on() or a == null:
		return
	var n := trumpet_no(rec)
	if n > 0:
		if XTianqiTrumpet.has(a, n):
			row.right = "已学会"
			row.right_color = XUiSkin.TEXT_3
			return
		var got := XTianqiTrumpet.learned(a).size()
		var cap := XTianqiTrumpet.limit(a)
		row.right = "已学 %d / %d" % [got, cap]
		row.right_color = XUiSkin.DOWN if got >= cap else XUiSkin.TEXT_2
		return
	if not XSkinItemPage.BOOK_DEFER_TARGETS or not XTianqiSecrets.on() or str(row.get("right", "")) != "":
		return
	var sec_eff := XTianqiSecrets.item_effective(a, rec)
	if sec_eff < 0:
		return
	row["no_bar"] = true
	var dim := bool(row.get("dim", false))
	if dim:
		var scope := int(rec.get("scope", 0))
		if a.is_dead() != (scope in [9, 10]):
			row.right = "不能学 · 倒下"
			row.right_color = XUiSkin.TEXT_3
			return
		var reason := XTianqiSecrets.item_learn_reason(a, rec)
		if reason.contains("已满 5★"):
			row.right = "已满 5★ · 已封印" if reason.contains("封印") else "已满 5★"
			row.right_color = XUiSkin.TEXT_3
		elif reason.contains("已习得"):
			row.right = "已学会 · 已封印" if reason.contains("封印") else "已学会"
			row.right_color = XUiSkin.TEXT_3
		elif reason.contains("秘籍上限") or reason.contains("秘籍格已满"):
			row.right = "不能学 · 秘籍格已满"
			row.right_color = XUiSkin.DOWN
		elif reason.contains("已停用"):
			row.right = "不能学 · 已停用"
			row.right_color = XUiSkin.DOWN
		elif reason.contains("同系"):
			row.right = "不能学 · 已有同系"
			row.right_color = XUiSkin.DOWN
		elif reason.contains("此秘籍仅"):
			var who := reason.trim_prefix("此秘籍仅").trim_suffix("可修习")
			row.right = ("不能学 · 仅%s" % who) if who != "" else "不能学"
			row.right_color = XUiSkin.DOWN
		else:
			row.right = "不能学"
			row.right_color = XUiSkin.DOWN
		return
	row.right = "秘籍格 %d/%d" % [XTianqiSecrets.used_slots(a), XTianqiSecrets.limit(a)]
	row.right_color = XUiSkin.TEXT_2


## ---- T956：走公共事件的非 code 43 秘籍（心法、元素转换书、小药丸、精通、前置技能书等 87 件）----

## T961 负责虚空／混沌／空间三本的来路说明，本处不动其原文，仅按 rec.note 透传
const HIGHER_CONV_ITEMS := [3103, 3104, 3105]
const PARAM_NAMES := ["最大生命", "最大魔法", "物理攻击", "物理防御", "魔法攻击", "魔法防御", "敏捷", "幸运"]


## 这件物品是否属于走公共事件的秘籍书（87 件：非 code 43、由 XTianqiSecrets 管控）
static func is_ce_book(rec: Dictionary) -> bool:
	if rec.is_empty() or XItemMarks.is_gear(rec) or not XTianqiSecrets.on():
		return false
	if XSkinItemPage._learns(rec):
		return false
	return XTianqiSecrets.item_effective(null, rec) >= 0


## 按物品触发的公共事件解析实际效果（零编造；查不到返回 {}）
## 返回：{kind, ce_id, fixed_actor, skills, routes, tiers, outcomes, prereqs, forgets, non_dungeon, gains}
static func ce_book_plan(rec: Dictionary) -> Dictionary:
	if rec.is_empty():
		return {}
	var ce_id := 0
	for e in rec.get("effects", []):
		if int(e.get("code", 0)) == 44 and int(e.get("dataId", 0)) > 0:
			ce_id = int(e.get("dataId", 0))
			break
	if ce_id <= 0:
		return {}
	var ce := XDB.rec("CommonEvents", ce_id)
	var lst: Array = ce.get("list", [])
	if lst.is_empty():
		return {}
	var iid := int(rec.get("id", 0))
	var re_learn := RegEx.create_from_string("learnSkill\\((\\d+)\\)")
	var re_forget := RegEx.create_from_string("forgetSkill\\((\\d+)\\)")
	var re_var_num := RegEx.create_from_string("var\\s+(\\w+)\\s*=\\s*(\\d+)")
	var re_has_var := RegEx.create_from_string("hasSkill\\((\\w+)\\)")
	var fixed_actor := _detect_fixed_actor(lst)
	var gains := _extract_gains(lst, iid)
	# 1. 选项分支（心法正／逆／邪三选一）
	if lst.any(func(c): return int(c.get("code", 0)) == 102):
		var routes := _parse_choice_routes(lst, re_learn, re_forget)
		if not routes.is_empty() or not gains.is_empty():
			return {"kind": "choice", "ce_id": ce_id, "fixed_actor": fixed_actor, "routes": routes, "gains": gains}
		return {}
	# 2. 精通升星（var ka..ke + 逐星 learnSkill）
	var mastery := _parse_mastery_tiers(lst, re_learn, re_var_num)
	if not mastery.is_empty():
		return {"kind": "mastery", "ce_id": ce_id, "fixed_actor": fixed_actor, "tiers": mastery, "gains": gains}
	# 3. 概率随机药丸（122 随机 + 111 阈值比较 + 两路 learnSkill）
	var random_plan := _parse_random_pill(lst, re_learn, re_var_num, re_has_var)
	if not random_plan.is_empty():
		random_plan["ce_id"] = ce_id
		random_plan["fixed_actor"] = fixed_actor
		random_plan["gains"] = gains
		return random_plan
	# 4. 直接学习／转换书／前置双招书
	var direct := _parse_direct_ce(lst, re_learn, re_forget, re_var_num, re_has_var)
	var sids: Array = direct.get("skills", [])
	if sids.is_empty() and gains.is_empty():
		return {}
	var kind := "conversion" if (sids.size() == 1 and XTianqiSecrets.is_conversion_skill(int(sids[0]))) else "direct"
	return {"kind": kind, "ce_id": ce_id, "fixed_actor": fixed_actor, "skills": sids,
		"prereqs": direct.get("prereqs", []), "forgets": direct.get("forgets", []), "gains": gains}


static func _detect_fixed_actor(lst: Array) -> int:
	var fixed := {}
	var dynamic := false
	for c in lst:
		var code := int(c.get("code", 0))
		var p: Array = c.get("parameters", [])
		if code == 318 and p.size() > 3 and int(p[2]) == 0:
			if int(p[0]) == 0 and int(p[1]) > 0:
				fixed[int(p[1])] = true
			else:
				dynamic = true
		elif code in [355, 655] and not p.is_empty():
			var line := str(p[0])
			if line.contains("_targetActorId") or line.contains("learnSkill("):
				dynamic = true
	return int(fixed.keys()[0]) if (not dynamic and fixed.size() == 1) else 0


static func _extract_gains(lst: Array, self_iid: int) -> Array:
	var out := []
	var in_cancel := false
	var cancel_indent := -1
	for c in lst:
		var code := int(c.get("code", 0))
		var ind := int(c.get("indent", 0))
		var p: Array = c.get("parameters", [])
		if code == 402 and p.size() > 1:
			if str(p[1]).contains("再想想"):
				in_cancel = true
				cancel_indent = ind
			else:
				in_cancel = false
		elif code == 404 and ind <= cancel_indent:
			in_cancel = false
		if in_cancel:
			continue
		if code == 317 and p.size() >= 6 and int(p[4]) == 0:
			var pid := int(p[2])
			var val := int(p[5])
			if pid >= 0 and pid < PARAM_NAMES.size() and val != 0:
				var sign_s := "+" if int(p[3]) == 0 else "−"
				out.append({"label": PARAM_NAMES[pid], "text": "%s%d" % [sign_s, abs(val)]})
		elif code == 125 and p.size() >= 3 and int(p[0]) == 0 and int(p[1]) == 0 and int(p[2]) > 0:
			out.append({"label": "精魂", "text": "+%d" % int(p[2])})
		elif code == 126 and p.size() >= 4 and int(p[1]) == 0 and int(p[2]) == 0:
			var gi := int(p[0])
			var cnt := int(p[3])
			if gi > 0 and gi != self_iid and cnt > 0:
				var nm := str(XDB.rec("Items", gi).get("name", "道具 #%d" % gi))
				out.append({"label": "道具", "text": "「%s」×%d" % [nm, cnt]})
		elif code == 127 and p.size() >= 4 and int(p[1]) == 0 and int(p[2]) == 0 and int(p[3]) > 0:
			var wn := str(XDB.rec("Weapons", int(p[0])).get("name", "武器 #%d" % int(p[0])))
			out.append({"label": "武器", "text": "「%s」×%d" % [wn, int(p[3])]})
		elif code == 128 and p.size() >= 4 and int(p[1]) == 0 and int(p[2]) == 0 and int(p[3]) > 0:
			var an := str(XDB.rec("Armors", int(p[0])).get("name", "护甲 #%d" % int(p[0])))
			out.append({"label": "护甲", "text": "「%s」×%d" % [an, int(p[3])]})
	return out


static func _clean_route_label(raw: String) -> String:
	if raw.contains("正练"):
		return "正练"
	if raw.contains("逆练"):
		return "逆练"
	if raw.contains("邪练"):
		return "邪练"
	return RegEx.create_from_string("^[✿❀❁\\s]+").sub(raw, "").strip_edges()


static func _parse_choice_routes(lst: Array, re_learn: RegEx, re_forget: RegEx) -> Array:
	var routes := []
	var i := 0
	while i < lst.size():
		var c: Dictionary = lst[i]
		if int(c.get("code", 0)) == 402 and (c.get("parameters", []) as Array).size() > 1:
			var ch_indent := int(c.get("indent", 0))
			var ch_text := str(c.parameters[1])
			var j := i + 1
			var block := []
			while j < lst.size():
				var cj: Dictionary = lst[j]
				var ci := int(cj.get("indent", 0))
				var cc := int(cj.get("code", 0))
				if ci == ch_indent and cc in [402, 403, 404]:
					break
				block.append(cj)
				j += 1
			if not ch_text.contains("再想想"):
				var route := _parse_route_block(_clean_route_label(ch_text), block, re_learn, re_forget)
				if not (route.get("learns", []) as Array).is_empty():
					routes.append(route)
			i = j
			continue
		i += 1
	return routes


static func _parse_route_block(label: String, block: Array, re_learn: RegEx, re_forget: RegEx) -> Dictionary:
	var prereqs: Array[int] = []
	var forgets: Array[int] = []
	var learns := []
	var seen_sids := {}
	var pxx_indent := -1
	var pxx_state := ""   # "then" (var[14]==1 破限) / "else" (常规)
	for c in block:
		var code := int(c.get("code", 0))
		var ind := int(c.get("indent", 0))
		var p: Array = c.get("parameters", [])
		if pxx_indent >= 0 and ind == pxx_indent:
			if code == 411:
				pxx_state = "else"
			elif code == 412:
				pxx_indent = -1
				pxx_state = ""
		if code == 111 and p.size() >= 5 and int(p[0]) == 1 and int(p[1]) == 14 and int(p[2]) == 0 and int(p[3]) == 1 and int(p[4]) == 0:
			pxx_indent = ind
			pxx_state = "then"
		elif code == 111 and p.size() >= 4 and int(p[0]) == 4 and int(p[2]) == 3:
			var req_sid := int(p[3])
			if req_sid > 0 and not prereqs.has(req_sid):
				prereqs.append(req_sid)
		elif code == 318 and p.size() > 3:
			var sid := int(p[3])
			if sid <= 0:
				continue
			if int(p[2]) == 1:
				if not forgets.has(sid):
					forgets.append(sid)
			elif int(p[2]) == 0:
				var cond := ("破限时" if pxx_state == "then" else ("常规" if pxx_state == "else" else ""))
				if not seen_sids.has(sid):
					seen_sids[sid] = learns.size()
					learns.append({"sid": sid, "cond": cond})
				elif str(learns[seen_sids[sid]].cond) != cond:
					learns[seen_sids[sid]].cond = ""   # 两条分支都学的技能无条件限制
		elif code in [355, 655] and not p.is_empty():
			var line := str(p[0])
			for m in re_forget.search_all(line):
				var fsid := int(m.get_string(1))
				if fsid > 0 and not forgets.has(fsid):
					forgets.append(fsid)
			for m in re_learn.search_all(line):
				var lsid := int(m.get_string(1))
				if lsid > 0 and not seen_sids.has(lsid):
					seen_sids[lsid] = learns.size()
					learns.append({"sid": lsid, "cond": ""})
	# 心法本体被动排在前、替换／新增的主动或附招排在后，阅读更顺
	learns.sort_custom(func(a, b):
		var sa := XDB.rec("Skills", int(a.sid))
		var sb := XDB.rec("Skills", int(b.sid))
		var pa := 0 if str(sa.get("name", "")).begins_with("心法:") else 1
		var pb := 0 if str(sb.get("name", "")).begins_with("心法:") else 1
		return pa < pb)
	return {"label": label, "prereqs": prereqs, "forgets": forgets, "learns": learns}


static func _parse_mastery_tiers(lst: Array, re_learn: RegEx, re_var_num: RegEx) -> Array:
	var has_ka := false
	var has_ke := false
	var learns: Array[int] = []
	for c in lst:
		if int(c.get("code", 0)) in [355, 655]:
			var line := str((c.get("parameters", []) as Array)[0]) if not (c.get("parameters", []) as Array).is_empty() else ""
			for m in re_var_num.search_all(line):
				var vn := m.get_string(1)
				if vn == "ka":
					has_ka = true
				elif vn == "ke":
					has_ke = true
			for m in re_learn.search_all(line):
				var sid := int(m.get_string(1))
				if sid > 0:
					learns.append(sid)
	if not (has_ka and has_ke) or learns.size() != 5:
		return []
	learns.reverse()   # CE 按 5★→4★→3★→2★→1★ 嵌套，翻成 1★→5★ 升序
	return learns


static func _parse_random_pill(lst: Array, re_learn: RegEx, re_var_num: RegEx, re_has_var: RegEx) -> Dictionary:
	var rand_var := 0
	var rand_lo := 0
	var rand_hi := 0
	var non_dungeon := false
	var vars := {}
	var prereqs: Array[int] = []
	var threshold := -1
	var cmp_op := -1
	var th_indent := -1
	var branch := ""
	var then_sids: Array[int] = []
	var else_sids: Array[int] = []
	for c in lst:
		var code := int(c.get("code", 0))
		var ind := int(c.get("indent", 0))
		var p: Array = c.get("parameters", [])
		if code == 122 and p.size() >= 6 and int(p[2]) == 0 and int(p[3]) == 2:
			rand_var = int(p[0])
			rand_lo = int(p[4])
			rand_hi = int(p[5])
		elif code == 111 and p.size() >= 5 and int(p[0]) == 1 and int(p[1]) == 5 and int(p[2]) == 0 and int(p[3]) == 0 and int(p[4]) == 0:
			non_dungeon = true
		elif code == 111 and p.size() >= 5 and rand_var > 0 and int(p[0]) == 1 and int(p[1]) == rand_var and int(p[2]) == 0:
			if th_indent < 0:
				threshold = int(p[3])
				cmp_op = int(p[4])
				th_indent = ind
				branch = "then"
		elif th_indent >= 0 and ind == th_indent:
			if code == 411:
				branch = "else"
			elif code == 412:
				th_indent = -1
				branch = ""
		elif code in [355, 655] and not p.is_empty():
			var line := str(p[0])
			for m in re_var_num.search_all(line):
				vars[m.get_string(1)] = int(m.get_string(2))
			for m in re_has_var.search_all(line):
				var vn := m.get_string(1)
				var sid := int(vars.get(vn, int(vn) if vn.is_valid_int() else 0))
				if sid > 0 and not prereqs.has(sid):
					prereqs.append(sid)
			for m in re_learn.search_all(line):
				var lsid := int(m.get_string(1))
				if lsid > 0:
					if branch == "then" and not then_sids.has(lsid):
						then_sids.append(lsid)
					elif branch == "else" and not else_sids.has(lsid):
						else_sids.append(lsid)
	if rand_var <= 0 or threshold < 0 or then_sids.is_empty() or else_sids.is_empty():
		return {}
	var span := maxi(rand_hi - rand_lo + 1, 1)
	var then_cnt := (threshold - rand_lo + 1) if cmp_op == 2 else (threshold - rand_lo if cmp_op == 4 else (rand_hi - threshold + 1 if cmp_op == 1 else (rand_hi - threshold if cmp_op == 3 else 0)))
	var p_then := clampi(roundi(float(then_cnt) * 100.0 / float(span)), 1, 99)
	return {"kind": "random", "non_dungeon": non_dungeon, "prereqs": prereqs,
		"outcomes": [{"sid": then_sids[0], "rate": p_then}, {"sid": else_sids[0], "rate": 100 - p_then}]}


static func _parse_direct_ce(lst: Array, re_learn: RegEx, re_forget: RegEx, re_var_num: RegEx, re_has_var: RegEx) -> Dictionary:
	var vars := {}
	var prereqs: Array[int] = []
	var forgets: Array[int] = []
	var skills: Array[int] = []
	for c in lst:
		var code := int(c.get("code", 0))
		var p: Array = c.get("parameters", [])
		if code == 111 and p.size() >= 4 and int(p[0]) == 4 and int(p[2]) == 3:
			var rs := int(p[3])
			if rs > 0 and not prereqs.has(rs):
				prereqs.append(rs)
		elif code == 318 and p.size() > 3:
			var sid := int(p[3])
			if sid > 0:
				if int(p[2]) == 0 and not skills.has(sid):
					skills.append(sid)
				elif int(p[2]) == 1 and not forgets.has(sid):
					forgets.append(sid)
		elif code in [355, 655] and not p.is_empty():
			var line := str(p[0])
			for m in re_var_num.search_all(line):
				vars[m.get_string(1)] = int(m.get_string(2))
			for m in re_has_var.search_all(line):
				var vn := m.get_string(1)
				var sid := int(vars.get(vn, int(vn) if vn.is_valid_int() else 0))
				if sid > 0 and not prereqs.has(sid):
					prereqs.append(sid)
			for m in re_forget.search_all(line):
				var fs := int(m.get_string(1))
				if fs > 0 and not forgets.has(fs):
					forgets.append(fs)
			for m in re_learn.search_all(line):
				var ls := int(m.get_string(1))
				if ls > 0 and not skills.has(ls):
					skills.append(ls)
	return {"prereqs": prereqs, "forgets": forgets, "skills": skills}


static func _note_source_line(rec: Dictionary) -> String:
	var note := str(rec.get("note", ""))
	if note == "":
		return ""
	var m := RegEx.create_from_string("<pos=APs\\s+text=([^>]+?)(?:\\s+size=|>)").search_all(note)
	for hit in m:
		var txt := XSkinItemPage._strip(hit.get_string(1))
		if txt.begins_with("来源：") or txt.begins_with("来源:"):
			return txt.substr(3).strip_edges()
	return ""


static func _skill_name(sid: int) -> String:
	return str(XDB.rec("Skills", sid).get("name", ""))


static func _quote(nm: String) -> String:
	return nm if nm.begins_with("《") else ("「%s」" % nm)


static func _append_built_skill(d: Dictionary, built: Dictionary, details: Array, hints: Array, allow_cat_tag := false) -> void:
	if built.is_empty():
		return
	if allow_cat_tag and not (built.get("cat_tag", {}) as Dictionary).is_empty():
		d["category_tag"] = built.cat_tag
	var sec: Dictionary = built.get("sec", {})
	if sec.has("kv_rows") or sec.has("rows"):
		d.sections.append(sec)
	for ds in built.get("detail_sections", []):
		details.append(ds)
	for sh in built.get("state_hints", []):
		if not hints.has(sh):
			hints.append(sh)


static func _kv_summary_text(built: Dictionary) -> String:
	var sec: Dictionary = built.get("sec", {})
	var parts := []
	for kv in sec.get("kv_rows", []):
		var t := str(kv.get("text", "")).strip_edges()
		if t != "":
			parts.append(t)
	if parts.is_empty():
		for r in sec.get("rows", []):
			var t2 := str(r.get("text", "")).strip_edges()
			if t2 != "":
				parts.append(t2)
	return "；".join(PackedStringArray(parts))


## T956：把 87 件走公共事件的秘籍（心法、转换书、小药丸、精通、前置技能书等）排成与 T954 技能书同一版式的详情牌
static func dress_ce_book_card(rec: Dictionary, d: Dictionary) -> void:
	if not is_ce_book(rec):
		return
	var plan := ce_book_plan(rec)
	if plan.is_empty():
		return
	var iid := int(rec.get("id", 0))
	var kind := str(plan.get("kind", ""))
	var fixed_actor := int(plan.get("fixed_actor", 0))
	var who := str(XDB.rec("Actors", fixed_actor).get("name", "")) if fixed_actor > 0 else ""
	var use_panel := XHelpCard.SECTIONS and XTianqiSkillCategory.on() and XTianqiSkillCategory.panel_v2_on()
	d["fold"] = true
	var info_rows := []
	var details := []
	var hints := []
	var occ := int(rec.get("occasion", 0))
	var occ_text: String = XSkinItemPage.OCCASION_TEXT[occ] if (occ > 0 and occ < XSkinItemPage.OCCASION_TEXT.size() and int(rec.get("itypeId", 1)) != 2) else ""
	# 顶部保留／改写说明（虚空／混沌／空间三本保留 T961 原来路说明不动）
	if who != "" and kind != "choice":
		info_rows.append({"text": "限定　仅「%s」使用" % who, "color": XUiSkin.GOLD_LIGHT})
	match kind:
		"conversion":
			var sid := int(plan.skills[0])
			var snm := _skill_name(sid)
			var is_higher := HIGHER_CONV_ITEMS.has(iid)
			if not is_higher:
				d.desc = "占 1 个秘籍格；每名角色限持 1 种，后学替换原转换"
			info_rows.append({"text": "效果　学会技能%s" % _quote(snm), "color": XUiSkin.TEXT})
			if is_higher:
				info_rows.append({"text": "限制　占 1 个秘籍格，每名角色限持 1 种", "color": XUiSkin.TEXT_2})
				var src_line := _note_source_line(rec)
				if src_line != "":
					info_rows.append({"text": "来源　%s" % src_line, "color": XUiSkin.TEXT_2})
			if occ_text != "":
				info_rows.append({"text": "用法　%s" % occ_text, "color": XUiSkin.TEXT})
			d.sections = [{"title": "", "rows": info_rows}]
			var built := XSkinItemPage.build_skill_section(sid, "", str(d.get("desc", "")), use_panel, true, false)
			_append_built_skill(d, built, details, hints, true)
		"direct":
			var sids: Array = plan.get("skills", [])
			var prereqs: Array = plan.get("prereqs", [])
			var forgets: Array = plan.get("forgets", [])
			var req_names := prereqs.map(func(x): return _quote(_skill_name(int(x))))
			var head_parts := ["占 1 个秘籍格"]
			if not req_names.is_empty():
				head_parts.append("需先学会%s，使用后替换原招" % "、".join(PackedStringArray(req_names)))
			d.desc = "；".join(PackedStringArray(head_parts))
			var learn_names := sids.map(func(x): return _quote(_skill_name(int(x))))
			var eff_s := "学会技能%s" % "、".join(PackedStringArray(learn_names))
			if sids.size() == 1 and not req_names.is_empty():
				eff_s += "（替换%s）" % req_names[0]
			info_rows.append({"text": "效果　%s" % eff_s, "color": XUiSkin.TEXT})
			if occ_text != "":
				info_rows.append({"text": "用法　%s" % occ_text, "color": XUiSkin.TEXT})
			d.sections = [{"title": "", "rows": info_rows}]
			for sid in sids:
				var snm := _skill_name(int(sid))
				var replaces := (not forgets.is_empty() or not prereqs.is_empty()) and (sids.size() == 1 or int(XDB.rec("Skills", int(sid)).get("stypeId", 0)) != 4)
				var title_s := _quote(snm) + ("（替换原招）" if replaces and sids.size() > 1 else "")
				var built := XSkinItemPage.build_skill_section(int(sid), title_s, str(d.get("desc", "")), use_panel, sids.size() == 1, false)
				_append_built_skill(d, built, details, hints, sids.size() == 1)
		"random":
			var prereqs: Array = plan.get("prereqs", [])
			var outcomes: Array = plan.get("outcomes", [])
			var req_s := "或".join(PackedStringArray(prereqs.map(func(x): return _quote(_skill_name(int(x))))))
			var head_parts := ["占 1 个秘籍格"]
			if bool(plan.get("non_dungeon", false)):
				head_parts.append("非副本可用")
			if req_s != "":
				head_parts.append("需先学会%s" % req_s)
			d.desc = "；".join(PackedStringArray(head_parts))
			var out_parts := outcomes.map(func(o): return "%d%%%s" % [int(o.rate), _quote(_skill_name(int(o.sid)))])
			info_rows.append({"text": "效果　随机 %s" % "／".join(PackedStringArray(out_parts)), "color": XUiSkin.TEXT})
			if occ_text != "":
				info_rows.append({"text": "用法　%s" % occ_text, "color": XUiSkin.TEXT})
			d.sections = [{"title": "", "rows": info_rows}]
			for o in outcomes:
				var sid := int(o.sid)
				var title_s := "%s（%d%%）" % [_quote(_skill_name(sid)), int(o.rate)]
				var built := XSkinItemPage.build_skill_section(sid, title_s, str(d.get("desc", "")), use_panel, false, false)
				_append_built_skill(d, built, details, hints, false)
		"mastery":
			var tiers: Array = plan.get("tiers", [])
			d.desc = "占 1 个秘籍格；重复使用逐星进阶（1★～%d★），后阶替换前阶" % tiers.size()
			var base_nm := str(rec.get("name", "")).trim_prefix("技能书:")
			info_rows.append({"text": "效果　逐星学会 %s（1★～%d★）" % [_quote(base_nm), tiers.size()], "color": XUiSkin.TEXT})
			if occ_text != "":
				info_rows.append({"text": "用法　%s" % occ_text, "color": XUiSkin.TEXT})
			d.sections = [{"title": "", "rows": info_rows}]
			var tier_kv := []
			for idx in tiers.size():
				var sid := int(tiers[idx])
				var built := XSkinItemPage.build_skill_section(sid, "", str(d.get("desc", "")), use_panel, false, false)
				var t_txt := _kv_summary_text(built)
				var snm := _skill_name(sid)
				if base_nm != "" and not snm.begins_with(base_nm):
					t_txt += "（实得「%s」）" % snm
				tier_kv.append({"label": "%d★" % (idx + 1), "text": t_txt, "color": XUiSkin.TEXT})
				for ds in built.get("detail_sections", []):
					details.append(ds)
				for sh in built.get("state_hints", []):
					if not hints.has(sh):
						hints.append(sh)
			d.sections.append({"title": "%s（1★～%d★）" % [_quote(base_nm), tiers.size()], "kv_rows": tier_kv})
		"choice":
			var routes: Array = plan.get("routes", [])
			var labels := routes.map(func(r): return str(r.label))
			if who != "":
				d.desc = "仅限「%s」使用；占 1 个秘籍格" % who
			else:
				d.desc = "占 1 个秘籍格；重用可切换"
			info_rows.append({"text": "效果　任选 %s 其一" % "／".join(PackedStringArray(labels)), "color": XUiSkin.TEXT})
			if occ_text != "":
				info_rows.append({"text": "用法　%s" % occ_text, "color": XUiSkin.TEXT})
			d.sections = [{"title": "", "rows": info_rows}]
			for r in routes:
				var rlabel := str(r.label)
				var prereqs: Array = r.get("prereqs", [])
				var forgets: Array = r.get("forgets", [])
				var learns: Array = r.get("learns", [])
				var req_text := "、".join(PackedStringArray(prereqs.map(func(x): return _quote(_skill_name(int(x))))))
				var forget_names := forgets.map(func(x): return _skill_name(int(x)))
				for li in learns.size():
					var item_l: Dictionary = learns[li]
					var sid := int(item_l.sid)
					var cond := str(item_l.get("cond", ""))
					var snm := _skill_name(sid)
					var tag := ""
					if cond != "":
						tag = "（%s）" % cond
					elif not snm.begins_with("心法:") and not forgets.is_empty():
						if forget_names.has(snm):
							tag = "（替换原招）"
						elif forgets.size() == 1 and not str(forget_names[0]).begins_with("心法:"):
							tag = "（替换%s）" % _quote(str(forget_names[0]))
					var title_s := "%s · %s%s" % [rlabel, _quote(snm), tag]
					var built := XSkinItemPage.build_skill_section(sid, title_s, str(d.get("desc", "")), use_panel, false, false)
					if li == 0 and req_text != "" and not built.is_empty():
						var sec: Dictionary = built.sec
						var kvs: Array = sec.get("kv_rows", [])
						kvs.push_front({"label": "前置", "text": "需先学会%s" % req_text, "color": XUiSkin.GOLD_LIGHT})
						sec["kv_rows"] = kvs
					_append_built_skill(d, built, details, hints, false)
	# 属性／道具收益（如有）：一项一行写数
	var gains: Array = plan.get("gains", [])
	if not gains.is_empty():
		var g_kv := gains.map(func(g): return {"label": str(g.label), "text": str(g.text), "color": XUiSkin.UP})
		d.sections.append({"title": "获得", "kv_rows": g_kv})
	if not details.is_empty():
		d["detail_sections"] = details
	if not hints.is_empty():
		d["state_hints"] = hints


## ---- #81 七印外观（角色条） ----

## 这人戴着哪一印的外观（没戴、外观关着返回 ""）
static func look_seal(a) -> String:
	if not XUiSkin.on() or not (a is XActor):
		return ""
	return XTianqiQiyinLook.worn(a)


static func look_color(seal: String) -> Color:
	return XTianqiQiyinShow.seal_color(seal) if seal != "" else Color(0, 0, 0, 0)


## 小印（七印徽记），美术没到时 null
static func look_badge(seal: String) -> Texture2D:
	return XTianqiQiyinShow.art("seal", seal) if seal != "" else null


## 角色条画头像后调：戴着外观的画本印颜色外圈＋右下角小印。c：圆心，r：头像半径
static func draw_look(ci: CanvasItem, seal: String, c: Vector2, r: float) -> void:
	if seal == "":
		return
	var col := look_color(seal)
	if col.a <= 0.0:
		return
	ci.draw_circle(c, r + 1.5, Color(col, 0.95), false, 2.5, true)
	var badge := look_badge(seal)
	if badge != null:
		var s := r * 0.9
		ci.draw_texture_rect(badge, Rect2(c + Vector2(r * 0.72 - s / 2.0, r * 0.72 - s / 2.0), Vector2(s, s)), false)
