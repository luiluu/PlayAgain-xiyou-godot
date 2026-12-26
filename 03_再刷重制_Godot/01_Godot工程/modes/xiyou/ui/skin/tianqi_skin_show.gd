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
		if reason.contains("已习得"):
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
