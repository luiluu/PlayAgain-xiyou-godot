class_name XGuide
extends RefCounted
## 修行指引（installNativeGuidanceRuntime，CodexGuide）第一批：状态页「修行」页的行（JAH_Window_Status_Zhenqi.buildRows）与战力条旁的真气文字。
## 参照 zhenqi_probe 的 page.* 用例（tests/xiyou_zhenqi 逐行比）。
## - 行：{type: head/text/cols/blank, …}，text 里保留 \C[n] 颜色码（XMVCanvas 按 drawTextEx 画）。
## - 加成只显示、按数值平衡不移植：页上与战力条的「加成 ×N」「天道补偿 ×N」照原版算，但重制版伤害不乘（见 XZhenqi.APPLY_TO_DAMAGE）。
## - 「五个乘区」一段（CodexZones，五乘区预算软上限）按数值平衡不移植（用户 2026-10-12），整段不显示（O-044）。
## - 第二阶段：区段里程碑（首次进新区段时的对话，每段一次，看过记 XState.guide_seen）与方桌大厅「商店向导」→「下一步建议」。
##   区段表 G.ATLAS 照原版（modes/xiyou/guide_atlas.json，冻结源抽出，tests/xiyou_guide 与参照比对）。参照 mv_oracle/guide_probe.cjs → generated/oracle/guide.json。
##   「战力短板」一段来自五乘区预算（CodexZones），同修行页不移植（O-050）；「洪荒权能」一句随洪荒路线（XHonghuang）。
## - Boss 预告原版关闭（G.PREVIEW_ENABLED=false，无调用处），不做。

## 难度技能名单（CodexGuide.difficultySkillIds）
static var MANAGED: Array = _managed()


static func _managed() -> Array:
	var out := [6241, 10300, 5561, 5547, 5548, 5549, 5562, 5564, 5980, 5968, 5969, 5970, 5971, 5972, 5973, 6250, 6251, 6252, 6253, 6168, 6216, 6235,
		8100, 8105, 8106, 8107, 8108, 8109, 8110, 8111]
	for i in range(2872, 2898):
		out.append(i)
	for i in range(7201, 7216):
		out.append(i)
	return out


static func pct(v: float, sign := false) -> String:
	var t := XZhenqi.group(v * 100) + "%"
	return "+" + t if sign and v > 0 else t


## settlement：技能与装备备注 <Start(WT)PushState N: 100%> 推送的状态，取 Custom Confirm Effect 里 value * k 的 k 连乘
static func settlement(a: XActor) -> float:
	var prod := 1.0
	var seen := {}
	var notes := []
	for sk in a.skills():
		notes.append(str((sk if sk is Dictionary else XDB.rec("Skills", int(sk))).get("note", "")))
	for e in a.equip_list():
		if e != null:
			notes.append(str(e.get("note", "")))
	var re := RegEx.create_from_string("(?i)<Start(?:WT)?PushState(\\d+):\\s*100%>")
	var kre := RegEx.create_from_string("(?is)<Custom Confirm Effect>.*?value\\s*\\*\\s*([\\d.]+).*?</Custom Confirm Effect>")
	for n in notes:
		for m in re.search_all(n):
			var id := int(m.get_string(1))
			if seen.has(id):
				continue
			seen[id] = true
			var k := kre.search(str(XDB.rec("States", id).get("note", "")))
			if k:
				prod *= float(k.get_string(1))
	return prod


static func _snap(a: XActor) -> Dictionary:
	a.refresh_passive()
	var pc: Dictionary = a.passive_cache()
	return {"cri": a.cri, "hit": a.hit, "crit": float(pc.get("critHarmRi", 0.0)), "fin": float(pc.get("globalHarmRi", 0.0)),
		"atk": a.atk, "mat": a.mat, "settle": settlement(a)}


## CodexGuide.compare：现状与「忘掉难度技能」相减（原版深拷贝角色；这里临时改技能表后原样恢复）
static func compare(a: XActor) -> Dictionary:
	var now := _snap(a)
	var saved := a.skill_ids.duplicate()
	for id in saved:
		if MANAGED.has(int(id)):
			a.forget_skill(int(id))
	var base := _snap(a)
	a.skill_ids = saved
	a.refresh_passive()
	return {"now": now, "base": base, "diff": {"cri": now.cri - base.cri, "hit": now.hit - base.hit, "crit": now.crit - base.crit, "fin": now.fin - base.fin,
		"atk": now.atk / base.atk if base.atk else 1.0, "mat": now.mat / base.mat if base.mat else 1.0, "settle": now.settle / base.settle if base.settle else 1.0}}


static func context(s: XState) -> Dictionary:
	var r := XZhenqi.route(s)
	var f := clampi(int(s.variable(20)) if int(s.variable(20)) else 1, 1, 33)
	return {"route": r, "floor": f, "comp": XZhenqi.comp_for(r.key, f)}


static var TIANQI_STATUS_ENABLED := true


static func _tianqi_status_on(s = null) -> bool:
	var st = s if s != null else XState.current
	return TIANQI_STATUS_ENABLED and st != null and XTianqi.active(st)


static func tips(s: XState, a: XActor, c: Dictionary) -> Array:
	var out := []
	var tq := _tianqi_status_on(s)
	if not tq:
		var st := XZhenqi.state_of(s, a)
		if st.pending:
			out.append("\\C[17]有 %d 项突破奖励未选：打开菜单「真气」选择。" % int(st.pending))
		if st.canBreak:
			out.append("\\C[17]真气已到%s大圆满：打开菜单「真气」挑战%s，突破%s。" % [XZhenqi.REALMS[st.realm].name, XZhenqi.REALMS[st.realm + 1].trial, st.next])
	if c.now.cri < 1:
		out.append("\\C[2]暴击率只有 %s（难度扣了 %s）：学暴击率被动，或换带暴击率的装备。" % [pct(c.now.cri), pct(-c.diff.cri)])
	if 1.5 + c.now.crit <= 1:
		out.append("\\C[2]爆伤被扣到底，暴击只有 ×1：%s。" % ("从装备、词条、秘境被动书与种族祝福补充爆伤" if tq else "学爆伤被动（爆伤书、天赋、境界奖励）"))
	if c.now.hit < 1:
		out.append("\\C[2]命中只有 %s：带命中或暴击率的被动（命中书已改为暴击率）。" % pct(c.now.hit))
	if c.diff.atk < 0.5 or c.diff.mat < 0.5:
		out.append("\\C[2]难度把攻击压到 %s：%s。" % [XZhenqi.mult(maxf(c.diff.atk, c.diff.mat)), "从装备、词条、秘境被动书与种族祝福提升" if tq else "学属性%被动、吃淬元丹"])
	if out.is_empty():
		out.append("\\C[3]各项门槛都已越过：现在主要看伤害量（%s）和首领机制。" % ("装备、词条、结算类被动" if tq else "真气、装备、结算类被动"))
	return out


static func _head(t: String) -> Dictionary:
	return {"type": "head", "text": t}


static func _line(t: String) -> Dictionary:
	return {"type": "text", "text": t}


static func _cols(cells: Array, system := false, warn := false) -> Dictionary:
	return {"type": "cols", "cells": cells, "system": system, "warn": warn}


## 真气段（buildRows 的前 5 行）
static func zhenqi_rows(s: XState, a: XActor) -> Array:
	var st := XZhenqi.state_of(s, a)
	var d := XZhenqi.data(a)
	var shown := XZhenqi.display_rate(s, a)
	var rows := [_head("真气"),
		_line("境界：\\C[6]%s·%s\\C[0]　真气 %s　加成 \\C[3]%s\\C[0]" % [st.world, st.name, XZhenqi.group(st.qi), XZhenqi.mult(shown)])]
	var nxt := ""
	if st.next == null:
		nxt = "已至道祖，之后每 10 万真气一重。"
	elif st.capped and not st.canBreak:
		nxt = "需通关第%d层后突破（已通关%d层）" % [int(st.gate.required), int(st.gate.passed)]
	elif st.capped:
		nxt = "\\C[17]已到瓶颈：打开菜单「真气」打赢%s，突破%s\\C[0]" % [XZhenqi.REALMS[st.realm + 1].trial, st.next]
	else:
		nxt = "下一境：%s（还差 %s 真气）" % [st.next, XZhenqi.group(st.need)]
	rows.append(_line(nxt))
	var df := XZhenqi.DAOFA.filter(func(k): return d.daofa.get(k, 0)).map(func(k): return XZhenqi.DAOFA_NAME[k])
	rows.append(_line("道法：" + ("、".join(df) if not df.is_empty() else "未领悟") + ("　\\C[17]待选奖励 %d 项\\C[0]" % int(st.pending) if st.pending else "")))
	rows.append(_line("来源：守层者（每层一次）、副本首领与神兵试炼（可反复刷）、超出上限的再动（每场最多 10）。层数和难度越高越多。"))
	return rows


## 修行页两页（v0.62 起 installNativeGuidanceRuntime：第一页 G.panelRows 精简成路线／挑战评估／境界／必备属性／建议，
## 原「真气」「难度对照」挪到第二页「修行·详细」G.detailRows）。O-292：关＝v0.28 一页写法（真气、难度对照、建议）。
static var PANEL_V062 := true


## 第一页「修行」的行
static func page_rows(s: XState, a: XActor) -> Array:
	return panel_rows(s, a) if PANEL_V062 else page_rows_v028(s, a)


## v0.28 一页写法：真气、（五个乘区不移植）、难度对照、建议
static func page_rows_v028(s: XState, a: XActor) -> Array:
	var tq := _tianqi_status_on(s)
	var rows := [] if tq else zhenqi_rows(s, a)
	var c := compare(a)
	var ctx := context(s)
	if not tq:
		rows.append({"type": "blank"})
		if XZhenqi.APPLY_TO_DAMAGE:
			var eff := XZhenqi.combined_mult(a, ctx.route.key, ctx.floor, s)
			rows.append(_head("难度对照　%s·第 %d 层　真气×天道 %s" % [ctx.route.name, ctx.floor, XZhenqi.mult(eff)]))
		else:
			rows.append(_head("难度对照　%s·第 %d 层　天道补偿 %s" % [ctx.route.name, ctx.floor, XZhenqi.mult(ctx.comp)]))
	else:
		rows.append(_head("难度对照　%s·第 %d 层" % [ctx.route.name, ctx.floor]))
	rows.append(_cols(["项目", "难度（含补强）", "自身", "当前"], true))
	rows.append(_cols(["暴击率", pct(c.diff.cri, true), pct(c.base.cri), pct(c.now.cri)], false, c.now.cri < 1))
	rows.append(_cols(["爆伤", pct(c.diff.crit, true), pct(c.base.crit, true), "暴击 " + XZhenqi.mult(maxf(1, 1.5 + c.now.crit))], false, 1.5 + c.now.crit <= 1))
	rows.append(_cols(["命中", pct(c.diff.hit, true), pct(c.base.hit), pct(c.now.hit)], false, c.now.hit < 1))
	rows.append(_cols(["伤害", pct(c.diff.fin, true), pct(c.base.fin, true), pct(c.now.fin, true)]))
	rows.append(_cols(["物攻", XZhenqi.mult(c.diff.atk), XZhenqi.group(c.base.atk), XZhenqi.group(c.now.atk)], false, c.diff.atk < 0.5))
	rows.append(_cols(["魔攻", XZhenqi.mult(c.diff.mat), XZhenqi.group(c.base.mat), XZhenqi.group(c.now.mat)], false, c.diff.mat < 0.5))
	rows.append(_cols(["结算倍率", XZhenqi.mult(c.diff.settle), XZhenqi.mult(c.base.settle), XZhenqi.mult(c.now.settle)], false, c.diff.settle < 0.01))
	rows.append(_line("\\C[8]暴击率还要减去敌人的暴击闪避；结算倍率是开战后推送的状态连乘。\\C[0]"))
	rows.append({"type": "blank"})
	rows.append(_head("建议"))
	for t in tips(s, a, c):
		rows.append(_line(t))
	return rows


# ---- v0.62 两页写法（G.panelRows／G.detailRows）----
## 面板专用格式（原版注释：整数不加千分位；×N 一律换成伤害 +N%／−N%）
static func _abs_pct(p: float) -> String:
	var a := absf(p)
	if a >= 100:
		return str(int(XPower.js_round(a)))
	if a >= 99:
		return XZhenqi._fixed(minf(99.9, a), 1)
	return str(int(XPower.js_round(a)))


static func pct0(v: float) -> String:
	var p := v * 100
	return ("−" if p < 0 else "") + _abs_pct(p) + "%"


static func signed_pct0(v: float) -> String:
	var t := pct0(v)
	return "+" + t if v > 0 else t


## 倍率换成伤害 +N%／−N%
static func dmg_pct(v: float) -> String:
	if not (v > 0):
		return "−100%"
	if v >= 1:
		return "+" + str(int(XPower.js_round((v - 1) * 100))) + "%"
	return "−" + _abs_pct((1 - v) * 100) + "%"


static func stat_pct(v: float) -> String:
	var p := v * 100
	if p < 0 and absf(p) >= 999.5:
		return "−" + XZhenqi._fixed(absf(p) / 100, 1) + "点"
	return pct0(v)


static func mult1(v: float) -> String:
	if not (v > 0):
		return "×0"
	return "×" + (XZhenqi._fixed(v, 1) if v >= 1 else XZhenqi._fixed(v, 2))


static func big_panel(v: float) -> String:
	var large := XXiyouNumber.scientific_override(v)
	if large != "":
		return large
	var a := absf(v)
	if a >= 1e12:
		return XZhenqi._fixed(v / 1e12, 1) + "万亿"
	if a >= 1e8:
		return XZhenqi._fixed(v / 1e8, 1) + "亿"
	if a >= 1e4:
		return XZhenqi._fixed(v / 1e4, 1) + "万"
	return str(int(XPower.js_round(v)))


## 秘境抽奖被动：每类四级，返回下一本的名字，学满返回空
const MIJING_IDS := {"爆伤": [6309, 6310, 6311, 6312], "结算伤害": [6325, 6326, 6327, 6328]}
const MIJING_LV := ["Lv1", "Lv2", "Lv3", "LvMax"]


static func next_mijing(a: XActor, key: String) -> String:
	var lv := 0
	var ids: Array = MIJING_IDS.get(key, [])
	for i in ids.size():
		if a.skill_ids.has(int(ids[i])):
			lv = i + 1
	if lv >= 4:
		return ""
	return "秘境抽奖·" + key + "·" + MIJING_LV[lv]


## G.panelSuggestions：按优先级给出全部适用项，页面只显示前两条
static func panel_suggestions(s: XState, a: XActor, c: Dictionary) -> Array:
	var out := []
	var tq := _tianqi_status_on(s)
	if not tq:
		var st := XZhenqi.state_of(s, a)
		if st.pending:
			out.append({"key": "pending", "text": "选择突破奖励（菜单「真气」）"})
		if st.canBreak and st.next != null:
			out.append({"key": "break", "text": "挑战「%s」突破境界（菜单「真气」）" % XZhenqi.REALMS[st.realm + 1].trial})
	if c.now.cri < 1 or c.now.hit < 1:
		out.append({"key": "crit", "text": "镶嵌「宝珠·鹰眼」（菜单「宝珠坊」）"})
	if 1.5 + c.now.crit <= 1:
		var b := next_mijing(a, "爆伤")
		out.append({"key": "critHarm", "text": "学习「%s」（方桌大厅·秘境被动书兑换）" % b if b != "" else ("从装备、词条与种族祝福补充爆伤" if tq else "服用加暴伤的丹药（来源见物品说明）")})
	if c.diff.atk < 0.5 or c.diff.mat < 0.5:
		out.append({"key": "atk", "text": "从装备、词条、秘境被动书与种族祝福提升攻击" if tq else ("服用「%s」（蜜雪冰城·洪荒女皇）" % ("裂山霸力丹" if c.now.atk >= c.now.mat else "九霄焚天丹"))})
	if c.now.settle < 0.5:
		var b2 := next_mijing(a, "结算伤害")
		out.append({"key": "settle", "text": "学习「%s」（方桌大厅·秘境被动书兑换）" % b2 if b2 != "" else ("从装备与结算类被动补充伤害" if tq else "服用加结算伤害的丹药（来源见物品说明）")})
	if out.is_empty():
		out.append({"key": "ok", "text": "挑战副本首领获取抽奖券、神秘珠与专属掉落" if tq else "挑战副本首领获取真气"})
	return out


## G.challenge
static func challenge(c: Dictionary) -> String:
	var n := 0
	if c.now.cri < 1:
		n += 1
	if 1.5 + c.now.crit <= 1:
		n += 1
	if c.now.hit < 1:
		n += 1
	if c.diff.atk < 0.5 or c.diff.mat < 0.5:
		n += 1
	if n:
		return "属性不足（%d项）" % n
	return "属性达标，伤害偏低" if c.now.settle < 0.5 else "可以挑战"


## G.panelRows：第一页「修行」
static func panel_rows(s: XState, a: XActor) -> Array:
	var c := compare(a)
	var ctx := context(s)
	var rows := [_head("%s·第%d层" % [ctx.route.name, ctx.floor]), _line("挑战评估：" + challenge(c))]
	if not _tianqi_status_on(s):
		var st := XZhenqi.state_of(s, a)
		var shown_rate := XZhenqi.display_rate(s, a)
		rows.append(_line("境界：\\C[6]%s\\C[0]　真气：伤害 \\C[3]%s\\C[0]" % [st.name, dmg_pct(shown_rate)]))
		if st.next == null:
			rows.append(_line("境界：已至道祖"))
		elif st.capped and st.canBreak:
			rows.append(_line("突破条件：挑战「%s」（菜单「真气」）" % XZhenqi.REALMS[st.realm + 1].trial))
		elif st.capped:
			rows.append(_line("突破条件：通关第%d层（已通关%d层）" % [int(st.gate.required), int(st.gate.passed)]))
		else:
			rows.append(_line("下一境所需真气：%s点" % big_panel(st.need)))
		if st.pending:
			rows.append(_line("\\C[17]待选突破奖励：%d项（菜单「真气」）\\C[0]" % int(st.pending)))
		if ctx.comp > 1.0001:
			if XZhenqi.APPLY_TO_DAMAGE:
				var eff := XZhenqi.combined_mult(a, ctx.route.key, ctx.floor, s)
				rows.append(_line("天道加持：连同真气，本层伤害 \\C[3]%s\\C[0]（自动生效）" % dmg_pct(eff)))
			else:
				rows.append(_line("天道加持：伤害 %s（本层自动获得）" % dmg_pct(ctx.comp)))
	else:
		for t in XTianqiBrand.status_rows(s, a):  # 天启篇烙印行（T121；T145 已藏真气行；烙印关着为空）
			rows.append(_line(t))
	var low: bool = c.now.settle < 0.5
	rows.append(_line(("\\C[2]" if low else "") + "结算伤害：" + dmg_pct(c.now.settle) + ("" if c.now.settle >= 1 else "（本层难度削弱）") + ("\\C[0]" if low else "")))
	var req := PackedStringArray()
	req.append("暴击率 " + ("√" if c.now.cri >= 1 else "\\C[2]×（差%s）\\C[0]" % pct0(1 - c.now.cri)))
	var cm: float = 1.5 + c.now.crit
	req.append("暴伤 " + ("√" if cm > 1 else "\\C[2]×（差%s）\\C[0]" % pct0(1 - cm)))
	req.append("命中 " + ("√" if c.now.hit >= 1 else "\\C[2]×（差%s）\\C[0]" % pct0(1 - c.now.hit)))
	var ar := maxf(c.diff.atk, c.diff.mat)
	req.append("攻击 " + ("√" if ar >= 0.5 else "\\C[2]×（压至%d%%）\\C[0]" % int(XPower.js_round(ar * 100))))
	rows.append(_line("必备属性：" + "　".join(req)))
	var sug := panel_suggestions(s, a, c)
	rows.append(_line("建议：1. " + str(sug[0].text)))
	if sug.size() > 1:
		rows.append(_line("　2. " + str(sug[1].text)))
	rows.append(_line("详细数据：见「修行·详细」页"))
	return rows


static func _ratio(base: float, now: float) -> float:
	return now / base if base else 1.0


## 启封烙印常驻代价的白话说明（T904：只列名字时玩家以为是治疗、复活坏了）。数字从 brand.json 读，改表跟着变。
## 「每场限复活 1 次」本身就是一句话，不另写。
const TEXT_BIRD := "出头鸟：上回合打过敌人时，更容易被敌人单体招盯上"
const TEXT_THIN := "皮薄：物防、魔防降低，烙印越深降得越多，最多 %d%%"
const TEXT_WEAK_HEAL := "虚不受补：战斗中生命高于 %d%% 时，受到的回复只剩 %d%%"
const TEXT_NO_GROUP := "不合群：收不到队友的全体治疗、辅助和道具；单体照常"
const TEXT_BURN := "烧命：每次出手前失去当前生命 %d%%，不会因此倒下"
const TEXT_ONE_LIFE := "一条命：战斗中倒下后无法复活"


static func cost_lines(a, s: XState) -> Array:
	var out := []
	for row in XTianqiBrand.data().get("costs", {}).get("list", []):
		var key := str(row.get("key", ""))
		if not XTianqiBrand.has_cost(a, key, s):
			continue
		match key:
			"bird":
				out.append(TEXT_BIRD)
			"thin":
				out.append(TEXT_THIN % roundi(float(row.get("at_full", 0.25)) * 100.0))
			"weak_heal":
				out.append(TEXT_WEAK_HEAL % [roundi(float(row.get("hp_above", 0.5)) * 100.0), roundi(float(row.get("heal_mult", 0.5)) * 100.0)])
			"no_group":
				out.append(TEXT_NO_GROUP)
			"burn":
				out.append(TEXT_BURN % roundi(float(row.get("hp_pct", 0.04)) * 100.0))
			"one_life":
				out.append(TEXT_ONE_LIFE)
	return out


## G.detailRows：第二页「修行·详细」。「战力构成」一段（CodexZones 五乘区预算）照 O-044 不移植，连同其后的空行整段不显示。
static func detail_rows(s: XState, a: XActor) -> Array:
	var rows := []
	if not _tianqi_status_on(s):
		var st := XZhenqi.state_of(s, a)
		var d := XZhenqi.data(a)
		var ctx_z := context(s)
		var zq_line := "真气：伤害 " + dmg_pct(XZhenqi.display_rate(s, a))
		if XZhenqi.APPLY_TO_DAMAGE and ctx_z.comp > 1.0001:
			var eff := XZhenqi.combined_mult(a, ctx_z.route.key, ctx_z.floor, s)
			zq_line = "真气与天道（%s·第%d层）：伤害 %s" % [ctx_z.route.name, ctx_z.floor, dmg_pct(eff)]
		rows = [_head("真气"), _line("境界：%s　真气：%s点" % [st.name, big_panel(st.qi)]), _line(zq_line)]
		var df := XZhenqi.DAOFA.filter(func(k): return d.daofa.get(k, 0)).map(func(k): return XZhenqi.DAOFA_NAME[k])
		rows.append(_line("道法：" + ("、".join(df) if not df.is_empty() else "未领悟")))
		rows.append(_line("来源：守层者（每层一次）、副本首领、神兵试炼、溢出再动（每场最多10次）"))
		rows.append({"type": "blank"})
	else:
		var br := XTianqiBrand.status_rows(s, a)  # 天启篇烙印段（T121；烙印关着为空，整段不显示）
		if not br.is_empty():
			rows.append(_head("烙印"))
			for t in br:
				rows.append(_line(t))
			var cn := XTianqiBrand.cost_names(a, s)
			rows.append(_line(XTianqiBrand.TEXT_COSTS % ("、".join(cn) if not cn.is_empty() else "无")))
			for t in cost_lines(a, s):
				rows.append(_line(t))
			rows.append({"type": "blank"})
	var c := compare(a)
	var ctx := context(s)
	rows.append(_head("难度对照　%s·第%d层" % [ctx.route.name, ctx.floor]))
	rows.append(_cols(["项目", "难度影响", "不含难度", "实际"], true))
	rows.append(_cols(["暴击率", dmg_pct(_ratio(c.base.cri, c.now.cri)), stat_pct(c.base.cri), stat_pct(c.now.cri)], false, c.now.cri < 1))
	var bm: float = 1.5 + c.base.crit
	var nm: float = 1.5 + c.now.crit
	rows.append(_cols(["暴伤", mult1(nm / bm if bm else 1.0), mult1(bm), mult1(nm)], false, nm <= 1))
	rows.append(_cols(["命中", dmg_pct(_ratio(c.base.hit, c.now.hit)), stat_pct(c.base.hit), stat_pct(c.now.hit)], false, c.now.hit < 1))
	rows.append(_cols(["伤害", dmg_pct(_ratio(c.base.fin, c.now.fin)), signed_pct0(c.base.fin), signed_pct0(c.now.fin)]))
	rows.append(_cols(["物攻", dmg_pct(c.diff.atk), big_panel(c.base.atk), big_panel(c.now.atk)], false, c.diff.atk < 0.5))
	rows.append(_cols(["魔攻", dmg_pct(c.diff.mat), big_panel(c.base.mat), big_panel(c.now.mat)], false, c.diff.mat < 0.5))
	rows.append(_line("结算伤害·本层难度：" + dmg_pct(c.diff.settle)))
	rows.append(_line("结算伤害·你的被动：" + dmg_pct(c.base.settle)))
	rows.append(_line("结算伤害·合计：" + dmg_pct(c.now.settle)))
	rows.append(_line("\\C[8]暴击率：还需减去敌人暴击闪避\\C[0]"))
	rows.append(_line("\\C[8]结算伤害：开战时获得的状态合计\\C[0]"))
	rows.append_array(XAffixRate.detail_rows(s))  # v0.62 installAffixDifficultyRateRuntime 的 G.detailRows 包装（O-302）
	return rows


## 战力条旁的真气文字（refreshCombatPowerSummary 的右端 300 宽）：[文字, 是否瓶颈／待选（橙色）]
static func strip_text(s: XState, a: XActor) -> Array:
	if _tianqi_status_on(s):
		return ["", false]
	var st := XZhenqi.state_of(s, a)
	var mult_val: float = st.rate
	if XZhenqi.APPLY_TO_DAMAGE:
		var ctx := context(s)
		mult_val = XZhenqi.combined_mult(a, ctx.route.key, ctx.floor, s)
	return ["真气·" + st.name + " " + XZhenqi.mult(mult_val) + ("（待选）" if st.pending else ("（瓶颈）" if st.capped else "")), st.capped or st.pending > 0]


# ---- 第二阶段：区段里程碑与「下一步建议」 ----
## Scene_Map.update 的里程碑开关（G.MILESTONE_ENABLED）；无画面测试可关掉
static var MILESTONE_ENABLED := true
static var _atlas = null


## G.ATLAS：[{key, lo, hi, title, intro, power, special, bosses:[{f, where, n}]}]
static func atlas() -> Array:
	if _atlas == null:
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://modes/xiyou/guide_atlas.json"))
		_atlas = d.get("atlas", []) if d is Dictionary else []
	return _atlas


## G.segmentOf：落在 lo～hi 的区段，都不在时取最后一段
static func segment_of(f: int) -> Dictionary:
	var a := atlas()
	for seg in a:
		if f >= int(seg.lo) and f <= int(seg.hi):
			return seg
	return a.back() if not a.is_empty() else {}


## G.seen：$gameSystem._codexGuideSeen
static func seen(s: XState, key: String, set_it := false) -> bool:
	if set_it:
		s.guide_seen[key] = 1
	return s.guide_seen.has(key)


static func _boss_summary(seg: Dictionary, n: int) -> String:
	var b: Array = seg.get("bosses", [])
	var shown := PackedStringArray()
	for x in b.slice(0, n):
		shown.append("%d层 %s%s" % [int(x.f), str(x.where), "（%d个）" % int(x.n) if int(x.n) > 1 else ""])
	return "、".join(shown) + (" 等 %d 处" % b.size() if b.size() > n else "")


## powerLine：洪荒路线（开关 2483／2463）下本段不朽存在的权能掉率
static func _power_line(seg: Dictionary) -> String:
	var s := XState.current
	if not XHonghuang.is_honghuang(s) or seg.get("power") == null:
		return ""
	return "\\C[4]洪荒权能\\C[0]：本段不朽存在通关后掉%s，每场每本 %s%%（诅咒倍率×%s）。" % ["、".join(PackedStringArray(seg.power)),
		XHonghuang._fixed1(XHonghuang.power_chance(s) * 100.0), XHonghuang._fixed1(XHonghuang.party_bonus(s))]


static var TIANQI_MILESTONE_ENABLED := true


static func _tianqi_milestone_on(s = null) -> bool:
	var st = s if s != null else XState.current
	return TIANQI_MILESTONE_ENABLED and st != null and XTianqi.active(st)


static func milestone_title(seg: Dictionary, s = null) -> String:
	var title := str(seg.get("title", ""))
	if _tianqi_milestone_on(s):
		return title.replace("神魔之塔", "高塔")
	return title


## 区段原表保留冻结来源；显示内容遵循已定数值原则与当前实际掉率（天启篇存档单独改写为天启篇规则）。
static func milestone_intro(seg: Dictionary, s = null) -> String:
	var intro := str(seg.intro)
	var rate := pct(float(XDB.table("CodexOrbs").get("dropRate", 0.1)))
	if _tianqi_milestone_on(s):
		match str(seg.key):
			"a":
				return "守层者每层只能打一次，每通关 5 层高塔可抽取一位新伙伴。副本首领可反复刷，胜利给肝帝积分抽奖券（方桌大厅抽奖），并有 %s 掉未鉴定神秘珠（菜单「宝珠坊」鉴定，高层品质更好）。可随时向方桌大厅的「改版向导」或「商店向导」查看指引。" % rate
			"b":
				return "进入中前段后，可留意大厅与菜单中的阶段成长入口并按条件挑战试炼；本段副本首领起也会掉落Ⅱ阶通用祝福石。"
			"c":
				return "13层起深渊抽书更容易出高等级秘境被动书；13层不朽深渊的未知存在还会掉落神器「心之钢」与「狂妄」。"
			"d":
				return "打开状态界面「%s」页的难度对照，核对暴击率、爆伤、命中、攻击与结算伤害的难度影响，再通过装备、词条、秘境被动书与种族祝福调整队伍。" % ("修行·详细" if PANEL_V062 else "修行")
			"e":
				return "专属掉落集中在深渊副本：同一个首领可以反复刷，书上写有来源；19层起抽秘境被动书更容易出高等级。"
			"f":
				return "后段敌人防御更高，打不动时可提高攻击、元素与技能增伤、暴击爆伤，或使用无视防御。牌局开启时，对敌人的旧百分比穿透每 4% 折为 1% 无视防御，换算部分最多 15%。首领机制免伤不受穿透影响。" if XTianqiLedger.no_enemy_flat_mit_on() else "后段敌人有固定减伤：打不穿时优先提高攻击、元素与技能增伤、暴击爆伤、破防或固定减伤穿透；结算类倍率也在固定减伤之前计算。"
			"g":
				return "高塔后段难度按本档难度系数与强弱档位结算，33层之后仍会延续至34～36层；炼狱、证道难度还可在不朽存在处获取号卷。「修行·详细」页的难度对照可以帮你判断差在哪。"
		return intro
	match str(seg.key):
		"a":
			return intro.replace("20%", rate)
		"c":
			return "首通守层者可以获得真气；副本首领可以反复挑战。积累真气、突破境界、学习道法，提升队伍能力。"
		"d":
			return "打开状态界面「%s」页的难度对照，查看暴击率、爆伤、命中与攻击的变化，再通过装备、被动和真气调整队伍。" % ("修行·详细" if PANEL_V062 else "修行")
		"g":
			return intro.replace("五个乘区和难度对照", "难度对照").replace("战力构成和难度对照", "难度对照")
	return intro


## G.milestoneTexts
static func milestone_texts(seg: Dictionary, s = null) -> Array:
	var t := ["\\C[6]%s\\C[0]　%s" % [milestone_title(seg, s), milestone_intro(seg, s)]]
	if not seg.get("bosses", []).is_empty():
		t.append("\\C[4]可反复刷的副本首领\\C[0]：" + _boss_summary(seg, 4) + "。")
	var more: Array = seg.get("special", []).duplicate()
	if not _tianqi_milestone_on(s):
		var pw := _power_line(seg)
		if pw != "":
			more.append(pw)
	if not more.is_empty():
		t.append("".join(PackedStringArray(more)))
	return t


## 原版插入解释器的指令列：每段文字一页（101 无头像、窗口、下方＋401 <WordWrap>），末尾结束指令
static func page_list(texts: Array) -> Array:
	var out := []
	for t in texts:
		out.append({"code": 101, "indent": 0, "parameters": ["", 0, 0, 2]})
		out.append({"code": 401, "indent": 0, "parameters": ["<WordWrap>" + str(t)]})
	out.append({"code": 0, "indent": 0, "parameters": []})
	return out


## Scene_Map.update：修行进度层所在区段没看过时返回该段（调用方记看过并显示），否则空
static func pending_milestone(s: XState) -> Dictionary:
	if not MILESTONE_ENABLED or s == null:
		return {}
	var seg := segment_of(XZhenqi.progress_floor(s))
	if seg.is_empty() or seen(s, "seg:" + str(seg.key)):
		return {}
	return seg


static var TIANQI_ADVICE_ENABLED := true


static func _tianqi_advice_on(s = null) -> bool:
	var st = s if s != null else XState.current
	return TIANQI_ADVICE_ENABLED and st != null and XTianqi.active(st)


## G.adviceTexts（方桌大厅「商店向导」→「下一步建议」）：进度与待选／可突破、本段副本首领、养成入口与祝福石；战力短板段不移植（O-050）
static func advice_texts(s: XState) -> Array:
	var f := XZhenqi.progress_floor(s)
	var seg := segment_of(f)
	var out := []
	var tq := _tianqi_advice_on(s)
	if tq:
		var p1 := "\\C[6]修行建议\\C[0]　难度：%s，已通过第%d层，" % [XZhenqi.route(s).name, f]
		p1 += "守层者已全部通过，可继续推进34～36层或挑战副本首领获取养成材料与专属掉落。" if f >= 33 else "下一个守层者在第%d层（每层只能打一次；每通关 5 层高塔可抽取一位新伙伴）。" % (f + 1)
		out.append(p1)
		if not seg.is_empty():
			var rate := pct(float(XDB.table("CodexOrbs").get("dropRate", 0.1)))
			out.append("\\C[4]%s\\C[0]可反复刷：%s。胜利给抽奖券（另加 层数÷3 张）；同一个副本首领打满 1／10／50 次另给 10／30／100 张券，10 次后专属书掉率×2、50 次后×3；每场另有 %s 掉未鉴定神秘珠（菜单「宝珠坊」鉴定，高层品质更好）。" % [str(seg.title).replace("神魔之塔", "高塔"), _boss_summary(seg, 5), rate])
			var sp := "".join(PackedStringArray(seg.get("special", [])))
			if sp != "":
				out.append(sp)
	else:
		var pend := PackedStringArray()
		var cap := PackedStringArray()
		for a in s.members():
			var st := XZhenqi.state_of(s, a)
			if st.pending:
				pend.append(a.display_name())
			elif st.canBreak:
				cap.append(a.display_name() + "→" + str(st.next))
		var p1 := "\\C[6]修行建议\\C[0]　路线：%s，已通过第%d层，" % [XZhenqi.route(s).name, f]
		p1 += "守层者已全部通过，真气主要靠副本首领、神兵试炼和溢出再动。" if f >= 33 else "下一个守层者在第%d层（每层只能打一次，首通给大量真气）。" % (f + 1)
		if not pend.is_empty():
			p1 += "\\C[2]待选奖励\\C[0]：" + "、".join(pend.slice(0, 6)) + (" 等" if pend.size() > 6 else "") + "——打开菜单「真气」补选。"
		if not cap.is_empty():
			p1 += "\\C[2]可突破\\C[0]：" + "、".join(cap.slice(0, 4)) + (" 等" if cap.size() > 4 else "") + "——打开菜单「真气」打瓶颈之战。"
		out.append(p1)
		if not seg.is_empty():
			out.append("\\C[4]%s\\C[0]可反复刷：%s。胜利给抽奖券（另加 层数÷3 张）和真气（1～15层保留原奖励的1/3，16～25层保留1/2，26～33层保留2/3）；同一个副本首领打满 1／10／50 次另给 10／30／100 张券，10 次后权能和专属书掉率×2、50 次后×3；每场另有 10%% 掉神秘珠（宝珠坊鉴定，一半出原作宝珠）。" % [seg.title, _boss_summary(seg, 5)])
			var sp := "".join(PackedStringArray(seg.get("special", [])))
			var pw := _power_line(seg)
			if sp != "" or pw != "":
				out.append(sp + pw)
	var entry := "\\C[4]养成入口\\C[0]：菜单「宝珠坊」鉴定、分解并查看套装；「种族祝福」逐人换族与进阶；"
	if tq:
		entry += "状态界面%s可查看挑战评估、必备属性与难度对照。" % ("「修行」与「修行·详细」页" if PANEL_V062 else "「修行」页")
	else:
		entry += "菜单「真气」突破、领奖与挑战神兵试炼，大厅「闭关」也可操作。"
	var races = XDB.table("CodexRaces")
	var bands: Array = races.get("bands", []) if races is Dictionary else []
	var band := -1
	for i in bands.size():
		if f >= int(bands[i][0]) and f <= int(bands[i][1]):
			band = i
	if band >= 0:
		var first = s.race_supply.get("first", {})
		var claimed := first is Dictionary and bool(first.get(str(band + 2), false))
		entry += "本段副本首领提供%s，%s每累计5场再1份。" % [str(XDB.rec("Items", int(races.stones[band])).get("name", "")), "" if claimed else "首次胜利1份，"]
	out.append(entry)
	return out
