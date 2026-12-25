class_name XTianqiSuitFixed
extends RefCounted
## 【小A·T672·未经审查】天启篇原版单件套装拆归固定词条／装备固有特效（养成线二期 2E）：
## - 依据：养成方案 v0.3 第三节第 3 条（单件 49 套实为装备自带特效、从套装拆出）与第三节共规第 4 条（掉率、金钱进同一池，单件不超过 +10%）；
##   预算稿 v0.16 附表一 2E＋D290（拆出来的效果归固定词条额度）；
##   T522 后续卡草稿第二节 2E；Kyo 12-03 事项 73（T672 dev.1031）；
##   Kyo 12-05 事项 73 定 D308（T717：33 套单件掉率＋金钱合计压到 ≤10%、两样都有各 5%，#3/#215/#216/#219 去掉双计技能 277/281/351/4818；小o 文字审 5 套改名＋#172 空标题省略）。
## - 机制：天启篇开启 ENABLED 时，所有纯单件套（XTianqiSuits.single_piece，全库 49 套有成员＋42 套 0 成员空套）
##   从 XEquipSuits.active 中剥离，不再作为「套装」生效；其固有特效改由本模块按 suit_single_fixed.json（表外空套兜底读 EquipSuits）
##   提供给角色（states／statesResist／skills／param／xparam／sparam／bResult），在 XTianqiLedger 中统一归进 equip（固定词条）桶；
##   combat／empty 套总额不变，drop_money 34 套按 D308 压线且表内直出不落档。混合套（含 1 件档与 ≥2 件档：101 哥布林脚趾、143 xx套装）仍留 XEquipSuits。
## - 与 2A（XTianqiSuits.ENABLED）及 2B/2C（XTianqiSuits.TEMPLATE）完全解耦，不碰 suit_template.json。
## - 只对天启篇存档生效（XTianqi.active）；西游档、ENABLED=false 恒透传回原样。
## 入口：XEquipSuits._active_now（strip_single）、XEquipSuits.reward（merge_value）、
##       XActor（merge_ids／merge_value／param_rate）、
##       XBattleLogic（start／begin_action／after_apply／end_action／finish）、XTianqiQiyinEffects（followup_kill）、
##       XTianqiLedger（bucket_of／nine_off／param_cap／actor_element_rate）、
##       XTianqiDrop.sources_of（active）、XTianqiMoney.income_bonus（merge_value）、XGearInfo.details（is_fixed_suit／fixed_header／fixed_bonuses）。

## 回退开关（O-709，T672）：false＝天启篇单件套退回 XEquipSuits 套装系统（回到 2E 之前）；
## T721（D310／D315）：#24 饮魔击杀回魔同受本开关＋XTianqi.active 守卫；#135 黄金腰包按 D315 撤回减益、D316 改为掉率／金钱各 +5%（走 drop_money 表，不在 COMBAT_DESC）
static var ENABLED := true
## T783（D344，Kyo 12-09）：启封 #113 人马必胜（States 648）取消全技能必中，改为命中率 +30%；false＝回退到原版必中与 +1000% 命中。
static var SUIT_113_T783 := true
const SUIT_113_STATE := 648
static var _state_648_cache := []

const TABLE_DATA := "res://modes/xiyou/tianqi_data/suit_single_fixed.json"
const LABEL_HEADER := "固有特效："
const LABEL_DROP_SRC := "固有特效"
## T721（D310）：#24 饮魔击杀敌人恢复最大魔法整数百分比（每次行动最多触发 1 次）。
## 对照同档单件套（#224 新手护符开战 5% 蓝、#32 凯旋 Lv35 不朽胜场 20% 血蓝、#194 魔星 Lv70 不朽每回合 25% 蓝）
## 与传说词条「斩获」（3 阶起 6%～15% 血蓝双回、每次行动最多 1 次）及原占位 300÷2696≈11%，定为 10% 最大魔法（整数）。
const KILL_MP_SUIT := 24
const KILL_MP_PCT := 10
const _KILL_META := "xtqsf_kill"

static var _tbl := {}
static var _tbl_failed := false
static var _bonus_cache := {}


static func on(a = null) -> bool:
	return ENABLED and (a == null or a is XActor) and XTianqi.active(XState.current)


static func table() -> Dictionary:
	if _tbl.is_empty() and not _tbl_failed:
		var d = JSON.parse_string(FileAccess.get_file_as_string(TABLE_DATA)) if FileAccess.file_exists(TABLE_DATA) else null
		_tbl = d if d is Dictionary else {}
		_tbl_failed = _tbl.is_empty()
	return _tbl


## 测试用：换掉表（传空字典＝下次重新读文件）
static func reload_table(d := {}) -> void:
	_tbl = d
	_tbl_failed = false
	_bonus_cache.clear()


## 这套在表里的登记项；没登记（如 42 套 0 成员空单件套）返回 {}
static func entry_of(suit_id: int) -> Dictionary:
	var e = table().get("suits", {}).get(str(suit_id), null)
	return e if e is Dictionary else {}


## 这套是不是 2E 要拆的纯单件套（有档且所有档 requirePieces≤1，排除含 ≥2 件档的混合套）
static func is_single_suit(suit_id: int) -> bool:
	return XTianqiSuits.single_piece(suit_id)


## 当前存档下该套装号是否已拆归装备固有特效（西游档／开关关恒 false）
static func is_fixed_suit(suit_id: int) -> bool:
	if not on():
		return false
	return is_single_suit(suit_id)


## 旧详情页标题前缀（西游档／开关关原样返回 suit_name）
## 返修 R1（P3-1）：表里给了 display_name 的套（原版套名是 xx套装、凯旋 新 这类占位）改显示它
static func fixed_header(suit_name: String, suit_id := 0) -> String:
	if not on():
		return suit_name
	return LABEL_HEADER + display_name(suit_id, suit_name)


## 拆出单件套给玩家看的名字：表里 display_name 优先，没有就用原版套名
static func display_name(suit_id: int, fallback: String) -> String:
	var dn := str(entry_of(suit_id).get("display_name", "")) if suit_id > 0 else ""
	return dn if dn != "" else fallback


## 旧详情页（XGearInfo.details）展示用：返回该拆出单件套在天启篇生效的固有特效列表；
## 无固有数值／状态／防状态／技能（如 #172 黄金律法鞋子掉落）返回 []，调用方据此省略空标题（T717）。
static func fixed_bonuses(suit_id: int) -> Array:
	if not on() or not is_single_suit(suit_id):
		return []
	var b := _build_bonus(suit_id)
	return [b] if _bonus_has_effect(b) else []


## T717 R1：4 套双计去重套（装备技能 277/281/351/4818 已去），成员备注里写技能效果的「被动:」行在天启篇不再显示
const DEDUP_SUITS := [3, 215, 216, 219]
## T719：非 drop_money 但成员旧备注仍写无实际来源的掉率／精魂说法的拆出单件套：
## #172 黄金律法之鞋（A3985，原版空套无掉落效果）；
## 走与 drop_money 同一条 note_view／gear_note_views 清理链，只去成员旧备注里的掉率／精魂片段（空行整行去掉），同件其他词条与独立词缀照留。
const STALE_DROP_SUITS := [172]
## 备注里写掉率／金钱的片段（物品掉落率+20%、物品掉落率提高30%、物品掉落增加15%、物品掉落+50、精魂获取率+100%、灵魂掉落+30%、金币掉落+40%、物品、精魂掉落+51%）
const DROP_MONEY_FRAG := "(?:物品、精魂掉落|物品掉落率?|(?:精魂|灵魂|金币)(?:掉落率?|获取率))(?:提高|增加|额外)?\\s*[+＋]?\\s*\\d+%?"
static var _re_pos: RegEx
static var _re_frag: RegEx
static var _re_esc: RegEx
static var _re_passive: RegEx
static var _re_empty: RegEx


## 正式详情入口（XHelpCard._content：说明卡与装备页／物品页详情 detail_rows）的显示视图，只改显示副本：
## - 34 套 drop_money（含 T721 方案丙的 #135 黄金腰包）以及 STALE_DROP_SUITS（#172 黄金律法之鞋，T719）成员备注里原版的掉率／金钱／精魂片段去掉（原数已按 D308 压线或无实际来源）；去掉后整行没内容（如「特效:迈鸽()」「特效:黄金腰包()」）就整行不显示；
## - DEDUP_SUITS 成员备注的「被动:」行（写的是已去掉的装备技能）不显示；
## - 每个有效果的拆出单件套补一行「固有特效：<显示名>（压线去重后的实际效果）」；无效果的空套（#172 黄金律法鞋子掉落）不补，省略空标题，
##   同件别的备注行（如黄金律法之鞋的多件套说明）照旧。
## 西游档／开关关（on() 为假）、非装备、没有拆出单件套的装备原样返回。
## 返修 R3（P2-3）：views 传入口的说明改写视图链（XHelpCard.gear_note_views）。obj 的备注已被这条链改写过
## （元素增幅分档重调、技能重构的专属法宝备注等），成员原件备注也先过同一条链再逐行比对，才认得出成员自己的行。
static func note_view(obj: Dictionary, views := Callable()) -> Dictionary:
	if not on() or obj.is_empty() or not (obj.has("wtypeId") or obj.has("atypeId")):
		return obj
	var eq = obj.get("equipment", {})
	var sids := []
	for v in (eq.get("suits", []) if eq is Dictionary else []):
		if is_fixed_suit(int(v)) and not sids.has(int(v)):
			sids.append(int(v))
	if sids.is_empty():
		return obj
	var dm_sids := sids.filter(func(sid): return str(entry_of(sid).get("category", "")) == "drop_money" or STALE_DROP_SUITS.has(sid))
	var dd_sids := sids.filter(func(sid): return DEDUP_SUITS.has(sid))
	var fx_sids := sids.filter(func(sid): return not _combat_note_fixes(sid).is_empty())
	# 返修 R2（P2-2）：只清理对应单件套成员自己的旧文案；同件上合进来的独立词缀（如 Mod特效:物品掉落+20%）照旧保留
	var strip_own := _own_lines(obj, dm_sids, views)
	var passive_own := _own_lines(obj, dd_sids, views)
	var fix_own := {}
	for sid in fx_sids:
		fix_own[sid] = _own_lines(obj, [sid], views)
	_init_res()
	var lines := []
	for line in str(obj.get("note", "")).split("\n"):
		var orig := line
		var fixed := false
		for sid in fx_sids:
			if _take_line(fix_own[sid], orig) and orig.begins_with("<pos="):
				for pr in _combat_note_fixes(sid):
					var nxt := line.replace(str(pr[0]), str(pr[1]))
					if nxt != line:
						line = nxt
						fixed = true
		if fixed:
			var mf := _re_pos.search(line)
			if mf != null and _effect_empty(mf.get_string(1)):
				continue
		var strip := _take_line(strip_own, orig)
		var no_passive := _take_line(passive_own, orig)
		var m := _re_pos.search(line) if strip or no_passive else null
		if m == null:
			lines.append(line)
			continue
		var t := m.get_string(1)
		if no_passive and _re_passive.search(t) != null:
			continue
		if strip:
			var t2 := _re_frag.sub(t, "", true)
			if t2 != t:
				if _effect_empty(t2):
					continue
				line = line.replace("text=" + t + " size=", "text=" + t2 + " size=")
		lines.append(line)
	for sid in sids:
		var fbs := fixed_bonuses(sid)
		if fbs.is_empty():
			continue
		var suit := XDB.rec("EquipSuits", sid)
		lines.append("<pos=APs text=\\c[1]%s（%s） size=18 color=rgba(255,255,255,1) line=false align=0>" % [fixed_header(str(suit.get("name", "")), sid), effect_text(fbs[0])])
	var o := obj.duplicate()
	o["note"] = "\n".join(lines)
	return o


## 返修 R2（P2-2）：备注里哪些行是 suit_ids 这些单件套成员自己写的（行文→次数）。
## 装备实例（XGear.template 出来的，带 base／kind）：底材原件和 affixIds 里带这些套装号的词缀原件的备注行；
## 数据库原件（没有 base）：整份备注都是成员自己的。XGear.combine 合进来的其他词缀行不在里面，不清理。
## 返修 R3（P2-3）：传了 views 时，每份原件备注换进 obj 的副本（底号、类别、特性都跟 obj 一样，去掉已套过的视图标记 _tq_ea_view／_tq_efabao_v）
## 再过同一条视图链，按改写后的行文计数；改写前的原文行也照计（同一行只按两种写法里次数多的算，不重复多扣）。
static func _own_lines(obj: Dictionary, suit_ids: Array, views := Callable()) -> Dictionary:
	var out := {}
	if suit_ids.is_empty():
		return out
	var srcs := []
	if obj.has("base") and obj.has("kind"):
		srcs.append(XDB.rec("Weapons" if str(obj.kind) == "weapon" else "Armors", int(obj.base)))
		for af in obj.get("affixIds", []):
			if af is Dictionary:
				srcs.append(XDB.rec(str(af.get("table", "Weapons")), int(af.get("id", 0))))
	else:
		srcs.append(obj)
	for r in srcs:
		var carries := false
		var req = r.get("equipment", {})
		for v in (req.get("suits", []) if req is Dictionary else []):
			if suit_ids.has(int(v)):
				carries = true
		if not carries:
			continue
		var cnt := {}
		for line in str(r.get("note", "")).split("\n"):
			cnt[line] = int(cnt.get(line, 0)) + 1
		if views.is_valid():
			var probe := obj.duplicate(false)
			probe["note"] = str(r.get("note", ""))
			probe.erase("_tq_ea_view")
			probe.erase("_tq_efabao_v")  # 系别法宝老档已就地改写过的实例：原件备注照样按视图改写
			var pv = views.call(probe)
			var vcnt := {}
			for line in str(pv.get("note", "") if pv is Dictionary else "").split("\n"):
				vcnt[line] = int(vcnt.get(line, 0)) + 1
			for line in vcnt:
				cnt[line] = maxi(int(cnt.get(line, 0)), int(vcnt[line]))
		for line in cnt:
			out[line] = int(out.get(line, 0)) + int(cnt[line])
	return out


## 这行是不是成员自己的（是就扣掉一次，同文的词缀行排在后面不会被顶掉）
static func _take_line(own: Dictionary, line: String) -> bool:
	var n := int(own.get(line, 0))
	if n <= 0:
		return false
	own[line] = n - 1
	return true


## 返修 R2（P3-2，小o 文字审）：15 套战斗类固有特效写实际效果，不再复用状态名、技能标签（「状态 观世正宗」「获得 装备:饮魔」）。
## 每条照 Godot 实际结算写（状态 effects 编译程序、特性、天启篇 abs_rescale 换算），数只写代码里有的：
## 8 缝合 States 38 确认阶段 HP 伤害 +ceil(5%)（天启篇进九线池）；25／55 States 50／97 普攻物理命中另造成 1250／5250×目标雷电（5）／自然（6）有效度；
## 32 States 79 胜利时回 20% 生命、魔法；60 States 102 行动消耗的魔法 ×3 回生命；67 States 5 命中 -50%、防石化（126）；
## 106 States 250 受到 HP 伤害 floor(30%) 改扣魔法、最多扣到 0；113 States 648 <SkillCertainHitss> 全技能必中＋命中 +1000%；
## 135 States 699＋700 <G_ShuXing> 天启篇按 abs_rescale state_shuxing 换成自身百分比（两状态相加）；
## 192／193 States 607／609 开战回 200 能量（193 原版套名「回能75」、武器备注写 75，状态实际是 200）；194 States 630 开战 +100 能量、回满魔法，魔法再生 25%、能量再生 25 点（100×25%）；
## 221 States 857 开战 +50 能量；224 States 917 开战 +5 能量、+floor(5% 最大魔法)；
## 24 饮魔 States 49 只记上次技能（effects noop，全库没有读它的结算），技能 586 是只显示的被动（无效果、无 passive 标签），实际没有恢复效果，照实写。
## 返修 R3（P3-2，小o 复核实测）：25／55 的 1250／5250 是原版状态原值，天启篇经 XTianqiNoX6.program_hp 折算，对中性目标实扣 83／350，
## 不写原值，改写「物理普通攻击命中时追加雷电／自然伤害，伤害随目标对应抗性变化」；
## T721（D310／D315）：实装 #24 饮魔击杀敌人恢复 10% 最大魔法（每次行动最多触发 1 次），固有特效说明改为实际效果；
## #135 黄金腰包原版 699 重伤＋700 鱼咒为自身减益，Kyo 12-06 D315 不要真生效，D316 改走 drop_money 表（黄金，黄金！：掉率、金钱各 +5%），不再列 COMBAT_DESC。
const COMBAT_DESC := {
	8: "造成的生命伤害+5%",
	24: "击杀敌人时恢复10%最大魔法，每次行动最多触发1次",
	25: "物理普通攻击命中时追加雷电伤害，伤害随目标雷电抗性变化",
	32: "战斗胜利时恢复20%生命和20%魔法",
	55: "物理普通攻击命中时追加自然伤害，伤害随目标自然抗性变化",
	60: "行动消耗的魔法值按3倍转为生命恢复",
	67: "自身陷入黑暗：命中率-50%，免疫石化",
	106: "受到的生命伤害有30%改由魔法值承受，魔法扣完后不再分担",
	113: "所有技能必定命中、不会被反击或反射，命中率+1000%",
	192: "开战 TP +200",
	193: "开战 TP +200",
	194: "开战 TP +100 并回满魔法，每回合恢复 25% 魔法与 25 TP",
	221: "开战 TP +50",
	224: "开战 TP +5 与 5% 魔法",
}


## 返修 R3（P3-2）：战斗类单件套成员自己的旧备注里跟实际效果对不上的说法，在正式详情里改成同一说法（只改这一段，同行其他词条保留；替换后若整行为空则省去该行）：
## 8 缝合 旧「暴击伤害+5%」→ 实际生命伤害 +5%；24 饮魔 旧「特效:饮魔(所有元素伤害+12%)」无对应 traits／结算（T721 R2 P2-1 去掉，由下方固有特效行说明实际回魔效果）；
## 193 五丁开山 旧「能量+75」→ 状态 609 实回 200；194 魔星 旧「恢复魔法、能量+25%」→ 25% 魔法、25 点能量；25／55 旧「1250／5250点真实伤害、不会被增幅」→ 随目标抗性变化（同上）。
const COMBAT_NOTE_FIX := {
	8: [["暴击伤害+5%", "造成的生命伤害+5%"]],
	24: [["特效:饮魔(所有元素伤害+12%)", ""]],
	25: [["你的普通攻击会附带1250点真实雷电伤害，该伤害不会被增幅", "物理普通攻击命中时追加雷电伤害，伤害随目标雷电抗性变化"]],
	55: [["你的普通攻击会附带5250点真实自然伤害，该伤害不会被增幅", "物理普通攻击命中时追加自然伤害，伤害随目标自然抗性变化"]],
	193: [["战斗开始能量+75", "开战 TP +200"]],
	194: [["恢复魔法、能量+25%", "恢复 25% 魔法与 25 TP"]],
}


static func _combat_note_fixes(suit_id: int) -> Array:
	if suit_id == 113 and SUIT_113_T783:
		return [["，且必定命中", ""]]
	return COMBAT_NOTE_FIX.get(suit_id, [])


## T783（D344）：XDB.rec("States", id) 钩子——启封且 SUIT_113_T783 开着时拦截 States 648（人马必胜），
## 移除 <SkillCertainHitss> 并将特性 22-0 命中率由 10（+1000%）改为 0.3（+30%）；与单件套拆出开关 ENABLED 正交解耦，西游档与开关关原样透传。
static func touches_state(id: int) -> bool:
	return id == SUIT_113_STATE and SUIT_113_T783 and XTianqi.active(XState.current)


static func state_rec(id: int, base: Dictionary) -> Dictionary:
	if base.is_empty() or not touches_state(id):
		return base
	if _state_648_cache.size() == 2 and is_same(_state_648_cache[0], base):
		return _state_648_cache[1]
	var r: Dictionary = base.duplicate(true)
	var note := RegEx.create_from_string("(?i)<\\s*SkillCertainHit\\w*\\s*(?::[^>]*)?>").sub(str(r.get("note", "")), "", true)
	r.note = note.strip_edges()
	r.meta = XTianqiSkills.parse_meta(r.note)
	for tr in r.get("traits", []):
		if tr is Dictionary and int(tr.get("code", -1)) == 22 and int(tr.get("dataId", -1)) == 0:
			tr["value"] = 0.3
	_state_648_cache = [base, r]
	return r


## 战斗类固有特效写给玩家看的实际效果；不是这 15 套返回空串
static func combat_desc(suit_id: int) -> String:
	if suit_id == 113 and SUIT_113_T783:
		return "命中率+30%"
	return str(COMBAT_DESC.get(suit_id, ""))


## 固有特效写给玩家看的效果：战斗类 15 套写实际效果（COMBAT_DESC）；掉率、金钱照备注的叫法（物品掉落率／精魂掉落率），其余照 XGearInfo.bonus_text
static func effect_text(b: Dictionary) -> String:
	var desc := combat_desc(int(b.get("tqSuitFixed", {}).get("suit", 0)))
	if desc != "":
		return desc
	var parts := []
	var br: Array = b.get("bResultPlus", [0.0, 0.0, 0.0])
	if br.size() > 2 and not is_zero_approx(float(br[2])):
		parts.append("物品掉落率+%d%%" % roundi(float(br[2])))
	if br.size() > 1 and not is_zero_approx(float(br[1])):
		parts.append("精魂掉落率+%d%%" % roundi(float(br[1])))
	var rest := b.duplicate(true)
	rest["bResultPlus"] = [0.0, 0.0, 0.0]
	if _bonus_has_effect(rest):
		parts.append(XGearInfo.bonus_text(rest))
	return "，".join(parts)


static func _init_res() -> void:
	if _re_pos != null:
		return
	_re_pos = RegEx.create_from_string("(?i)<pos=.+ text=(.+) size=.+ color=.+ line=(?:true|false) align=[012]>")
	_re_frag = RegEx.create_from_string("[，,、]\\s*" + DROP_MONEY_FRAG + "|" + DROP_MONEY_FRAG + "\\s*[，,、]?")
	_re_esc = RegEx.create_from_string("(?i)\\\\c\\[\\d+\\]")
	_re_passive = RegEx.create_from_string("^(?:\\\\c\\[\\d+\\])?\\s*被动[:：]")
	_re_empty = RegEx.create_from_string("^[^()（）]*[（(]\\s*[）)]$")


## 去掉掉率／金钱片段后这行还有没有内容（「特效:」「特效:迈鸽()」算没有）
static func _effect_empty(t: String) -> bool:
	var p := _re_esc.sub(t, "", true).strip_edges()
	for head in ["特效:", "特效：", "效果:", "效果：", "被动:", "被动："]:
		if p.begins_with(head):
			p = p.substr(head.length()).strip_edges()
			break
	return p == "" or _re_empty.search(p) != null


static func _bonus_has_effect(b: Dictionary) -> bool:
	if not (b.get("states", []) as Array).is_empty() or not (b.get("statesResist", []) as Array).is_empty() or not (b.get("skills", []) as Array).is_empty():
		return true
	for group in ["param", "xparam", "sparam", "bResult"]:
		for v in b.get(group + "Plus", []):
			if not is_zero_approx(float(v)):
				return true
		for v in b.get(group + "Rate", []):
			if not is_equal_approx(float(v), 1.0):
				return true
	return false


## XEquipSuits._active_now 入口：把所有纯单件套从 XEquipSuits 活跃字典剥离（西游档／开关关原样返回 pieces）
static func strip_single(a, pieces: Dictionary) -> Dictionary:
	if not on(a):
		return pieces
	if pieces.is_empty():
		return pieces
	var out := {}
	for id in pieces:
		if not is_single_suit(int(id)):
			out[id] = pieces[id]
	return out


## 把 suit_single_fixed.json 的单条登记编译为标准 bonus 结构（与 EquipSuits 档位字段完全同形，附 tqSuitFixed 标记）
static func _build_bonus(sid: int) -> Dictionary:
	if _bonus_cache.has(sid):
		return _bonus_cache[sid]
	var entry := entry_of(sid)
	var b := {
		"requirePieces": 1,
		"states": [],
		"statesResist": [],
		"skills": [],
		"paramPlus": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
		"paramRate": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
		"xparamPlus": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
		"xparamRate": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
		"sparamPlus": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
		"sparamRate": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
		"bResultPlus": [0.0, 0.0, 0.0],
		"bResultRate": [1.0, 1.0, 1.0],
		"tqSuitFixed": {"suit": sid, "bucket": "equip", "name": str(entry.get("display_name", entry.get("name", ""))), "in_table": not entry.is_empty()},
	}
	if not entry.is_empty():
		var eff: Dictionary = entry.get("effects", {})
		for st in eff.get("states", []):
			if not b.states.has(int(st)):
				b.states.append(int(st))
		for sr in eff.get("states_resist", []):
			if not b.statesResist.has(int(sr)):
				b.statesResist.append(int(sr))
		for sk in eff.get("skills", []):
			if not b.skills.has(int(sk)):
				b.skills.append(int(sk))
		if eff.has("exp_plus"):
			b.bResultPlus[0] = float(eff.exp_plus)
		if eff.has("money_plus"):
			b.bResultPlus[1] = float(eff.money_plus)
		if eff.has("drop_plus"):
			b.bResultPlus[2] = float(eff.drop_plus)
		_copy_arr(eff.get("bresult_rate", []), b.bResultRate)
		_copy_arr(eff.get("param_plus", []), b.paramPlus)
		_copy_arr(eff.get("param_rate", []), b.paramRate)
		_copy_arr(eff.get("xparam_plus", []), b.xparamPlus)
		_copy_arr(eff.get("xparam_rate", []), b.xparamRate)
		_copy_arr(eff.get("sparam_plus", []), b.sparamPlus)
		_copy_arr(eff.get("sparam_rate", []), b.sparamRate)
	else:
		# 42 套 0 成员空单件套或测试动态穿上的表外单件套：兜底从 EquipSuits 原档精确聚合，保证拆前拆后总额不变
		var defs: Array = XDB.table("EquipSuits")
		if sid > 0 and sid < defs.size() and defs[sid] != null:
			b.tqSuitFixed["name"] = str(defs[sid].get("name", ""))
			for ob in defs[sid].get("bonuses", []):
				if int(ob.get("requirePieces", 1)) > 1:
					continue
				for st in ob.get("states", []):
					if not b.states.has(int(st)):
						b.states.append(int(st))
				for sr in ob.get("statesResist", []):
					if not b.statesResist.has(int(sr)):
						b.statesResist.append(int(sr))
				for sk in ob.get("skills", []):
					if not b.skills.has(int(sk)):
						b.skills.append(int(sk))
				for j in range(3):
					b.bResultPlus[j] += float(ob.bResultPlus[j])
					b.bResultRate[j] *= float(ob.bResultRate[j])
				for j in range(8):
					b.paramPlus[j] += float(ob.paramPlus[j])
					b.paramRate[j] *= float(ob.paramRate[j])
				for j in range(10):
					b.xparamPlus[j] += float(ob.xparamPlus[j])
					b.xparamRate[j] *= float(ob.xparamRate[j])
					b.sparamPlus[j] += float(ob.sparamPlus[j])
					b.sparamRate[j] *= float(ob.sparamRate[j])
	_bonus_cache[sid] = b
	return b


static func _copy_arr(src, dst: Array) -> void:
	if not src is Array:
		return
	for j in range(mini((src as Array).size(), dst.size())):
		dst[j] = float(src[j])


## 角色身上已拆归固词的单件套固有特效列表（按 suit_id 去重，保持装备穿戴次序，带只读窗口缓存）
static func active(a) -> Array:
	if not on(a):
		return []
	var act := a as XActor
	if XActor.READ_MEMO and XActor._read_depth > 0:
		var m := act._read_memo()
		var key := "sf1" if act._cat_bare else "sf0"
		if m.has(key):
			return (m[key] as Array).duplicate()
		var gen := XActor._read_gen
		var fresh := _active_now(act)
		if gen == XActor._read_gen:
			m[key] = fresh
			return fresh.duplicate()
		return fresh
	return _active_now(act)


static func _active_now(a: XActor) -> Array:
	var seen := {}
	var out := []
	for e in a.equip_list():
		for raw_id in e.get("equipment", {}).get("suits", []):
			var sid := int(raw_id)
			if seen.has(sid) or not is_single_suit(sid):
				continue
			seen[sid] = true
			out.append(_build_bonus(sid))
	return out


## 角色身上当前生效的已拆出单件套号（升序，测试／查核用）
static func active_suits(a) -> Array:
	if not on(a):
		return []
	var out := []
	for b in active(a):
		var sid := int(b.get("tqSuitFixed", {}).get("suit", 0))
		if sid > 0 and not out.has(sid):
			out.append(sid)
	out.sort()
	return out


## 拆出单件套提供的 states / statesResist / skills 去重 ID 列表
static func ids(a, key: String) -> Array:
	if not on(a):
		return []
	var out := []
	for b in active(a):
		for id in b.get(key, []):
			var iv := int(id)
			if not out.has(iv):
				out.append(iv)
	return out


## XActor 入口：把拆出单件套的 ID 去重并入 XEquipSuits.ids 结果（西游档／开关关原样返回 base_ids）
## 返修 R1（P2-1）：拆出的 ID 按拆前的套装位置插回，不再统一追加在末尾——
## 同优先级状态的先后（确认阶段等按状态表顺序结算）与拆前完全一致。
static func merge_ids(a, key: String, base_ids: Array) -> Array:
	if not on(a):
		return base_ids
	if ids(a, key).is_empty():
		return base_ids
	var act := a as XActor
	if XActor.READ_MEMO and XActor._read_depth > 0:
		var m := act._read_memo()
		var mk := ("sfo1_" if act._cat_bare else "sfo0_") + key
		if m.has(mk):
			return (m[mk] as Array).duplicate()
		var gen := XActor._read_gen
		var fresh := _ordered_ids(act, key)
		if gen == XActor._read_gen:
			m[mk] = fresh
			return fresh.duplicate()
		return fresh
	return _ordered_ids(act, key)


## 按拆前 XEquipSuits._active_now 的套装次序（counts→filter_suits，不剥单件套）重排：
## 单件套取拆出后的固有特效，其余套取 XEquipSuits 同一套的生效档，整体去重
static func _ordered_ids(a: XActor, key: String) -> Array:
	var out := []
	var defs: Array = XDB.table("EquipSuits")
	var pieces := XTianqiSuits.filter_suits(a, XEquipSuits.counts(a))
	for id in pieces:
		var sid := int(id)
		var rows: Array = [_build_bonus(sid)] if is_single_suit(sid) else XEquipSuits.suit_bonuses(a, sid, int(pieces[id]), defs)
		for b in rows:
			for v in b.get(key, []):
				var iv := int(v)
				if not out.has(iv):
					out.append(iv)
	return out


## 拆出单件套在某组（param／xparam／sparam／bResult）上的累加值或累乘率
static func value(a, group: String, id: int, rate: bool) -> float:
	if not on(a):
		return 1.0 if rate else 0.0
	var result := 1.0 if rate else 0.0
	var fld := group + ("Rate" if rate else "Plus")
	for b in active(a):
		var arr: Array = b.get(fld, [])
		if id >= 0 and id < arr.size():
			var n := float(arr[id])
			result = result * n if rate else result + n
	return result


## XActor／XEquipSuits.reward／XTianqiMoney 入口：合并拆出单件套的数值（西游档／开关关原样返回 base_val）
static func merge_value(a, group: String, id: int, rate: bool, base_val: float) -> float:
	if not on(a):
		return base_val
	var fv := value(a, group, id, rate)
	return base_val * fv if rate else base_val + fv


## XActor.param_rate／XTianqiLedger.param_cap 入口：拆出单件套的属性倍率（归固定词条 equip 桶；西游档／开关关恒 1.0）
static func param_rate(a, id: int) -> float:
	if not on(a):
		return 1.0
	return value(a, "param", id, true)


## T721（D310）：#24 饮魔击杀回魔百分比（整数）；未穿戴、关开关或西游档返回 0
static func kill_mp_pct(a) -> int:
	if not on(a):
		return 0
	for b in active(a):
		if int(b.get("tqSuitFixed", {}).get("suit", 0)) == KILL_MP_SUIT:
			return KILL_MP_PCT
	return 0


static func _battle_on(logic, u = null) -> bool:
	if not ENABLED:
		return false
	if u != null and not (u is XActor):
		return false
	var st_ref = logic.state if logic != null else XState.current
	return XTianqi.active(st_ref)


static func _kill_store(logic) -> Dictionary:
	if not logic.has_meta(_KILL_META):
		logic.set_meta(_KILL_META, {"stack": [], "last": {}, "stats": {"triggers": 0, "mp_raw": 0.0, "mp_actual": 0.0}})
	return logic.get_meta(_KILL_META)


## 本场战斗 #24 饮魔击杀回魔统计（量数与测试用；无记录返回零字典）
static func battle_stats(logic) -> Dictionary:
	if logic == null or not logic.has_meta(_KILL_META):
		return {"triggers": 0, "mp_raw": 0.0, "mp_actual": 0.0}
	return (_kill_store(logic).get("stats", {"triggers": 0, "mp_raw": 0.0, "mp_actual": 0.0}) as Dictionary).duplicate()


## 开战清空本场 #24 饮魔行动帧与统计
static func start(logic) -> void:
	if logic == null:
		return
	if logic.has_meta(_KILL_META):
		logic.remove_meta(_KILL_META)
	if _battle_on(logic):
		_kill_store(logic)


## 行动开始：建本次行动的击杀回魔帧（一次完整行动最多触发 1 次；同行动者内的派生 execute 复用外层帧，不重置 recovered）
static func begin_action(logic, u) -> void:
	if logic == null or not _battle_on(logic):
		return
	var st := _kill_store(logic)
	var stack: Array = st.stack
	if not stack.is_empty() and is_same(stack[-1].u, u):
		stack[-1].depth = int(stack[-1].depth) + 1
		return
	stack.append({"u": u, "depth": 1, "recovered": false, "pending": []})
	if stack.size() == 1:
		st.last = {}


## 每次 apply 后：#24 饮魔击杀敌人恢复 KILL_MP_PCT% 最大魔法；序列 IMMORTAL 下打到 0 血暂存 pending 待 end_action 确认
static func after_apply(logic, u, t, hp_before: float, r: Dictionary) -> void:
	if not _battle_on(logic, u) or not (t is XEnemy) or hp_before <= 0.0:
		return
	if XTianqiLedger.is_recast(logic):
		return  # T826 R1：再释放击倒不触发 #24 饮魔击杀回蓝
	var enemy := t as XEnemy
	var actor := u as XActor
	var pct := kill_mp_pct(actor)
	if pct <= 0:
		return
	var hit := not bool(r.get("missed", false)) and not bool(r.get("evaded", false))
	var dmg := float(r.get("hp", 0.0))
	var killed: bool = enemy.is_dead() and (dmg > 0.0 or bool(r.get("died", false)))
	var imm_zero: bool = hit and dmg > 0.0 and enemy.immortal and enemy.hp <= 0.0
	if not killed and not imm_zero:
		return
	if logic == null:
		if killed and actor.is_alive():
			_apply_kill_mp(null, actor, pct)
		return
	var st := _kill_store(logic)
	var stack: Array = st.stack
	if not stack.is_empty() and is_same(stack[-1].u, actor):
		var f: Dictionary = stack[-1]
		if bool(f.recovered):
			return
		if killed and actor.is_alive():
			f.recovered = true
			_apply_kill_mp(logic, actor, pct)
		elif imm_zero:
			var pend: Array = f.pending
			if not pend.has(enemy):
				pend.append(enemy)
		return
	if stack.is_empty():
		var last: Dictionary = st.last
		if not last.is_empty() and is_same(last.u, actor):
			if bool(last.recovered):
				return
			if killed and actor.is_alive():
				last.recovered = true
				_apply_kill_mp(logic, actor, pct)
			return
	# 独立调用 logic.apply（无 act 帧的单元测试路径，或非当前行动者的回合外单次补刀）
	if killed and actor.is_alive():
		_apply_kill_mp(logic, actor, pct)


## 确认当前帧在序列 IMMORTAL 解除后已真阵亡的待定击杀；仍处 IMMORTAL 的保留给外层 end_action 继续观察
static func _confirm_pending(logic, f: Dictionary) -> void:
	var pend: Array = f.get("pending", [])
	if pend.is_empty():
		return
	var remain := []
	var killed_any := false
	for t in pend:
		if t.is_dead():
			killed_any = true
		elif t.immortal and t.hp <= 0.0:
			remain.append(t)
	f.pending = remain
	if not bool(f.recovered) and killed_any and f.u is XActor and f.u.is_alive():
		var pct := kill_mp_pct(f.u)
		if pct > 0:
			f.recovered = true
			_apply_kill_mp(logic, f.u, pct)


## 行动结束：确认序列 IMMORTAL 下待定的击杀；内层派生退出只减深度保留外层帧，最外层退出时记 last 供追加出手结算去重
static func end_action(logic, u) -> void:
	if logic == null or not logic.has_meta(_KILL_META):
		return
	var st := _kill_store(logic)
	var stack: Array = st.stack
	if stack.is_empty() or not is_same(stack[-1].u, u):
		return
	var f: Dictionary = stack[-1]
	if _battle_on(logic):
		_confirm_pending(logic, f)
	f.depth = int(f.depth) - 1
	if int(f.depth) > 0:
		return
	stack.pop_back()
	if stack.is_empty():
		st.last = {"u": u, "recovered": bool(f.recovered)}


## 追加出手（七印派生、词条再释放、技能追加释放）击倒敌人时由 XTianqiQiyinEffects.followup_settle 调用
static func followup_kill(logic, u) -> void:
	if logic == null or not _battle_on(logic, u) or not u.is_alive():
		return
	var st := _kill_store(logic)
	var stack: Array = st.stack
	var frame: Dictionary = stack[-1] if not stack.is_empty() and is_same(stack[-1].u, u) else st.get("last", {})
	if frame.is_empty() or not is_same(frame.u, u) or bool(frame.recovered):
		return
	var pct := kill_mp_pct(u)
	if pct <= 0:
		return
	frame.recovered = true
	_apply_kill_mp(logic, u, pct)


## 战斗结束：清行动帧，保留本场 stats 供调用方读取至下一场 start
static func finish(logic) -> void:
	if logic == null or not logic.has_meta(_KILL_META):
		return
	var st := _kill_store(logic)
	st.stack = []
	st.last = {}


static func _apply_kill_mp(logic, u: XActor, pct: int) -> void:
	var add := floorf(u.mmp * float(pct) / 100.0)
	if add <= 0.0:
		return
	var before := u.mp
	u.mp = minf(u.mmp, u.mp + add)
	if logic != null:
		var stats: Dictionary = _kill_store(logic).stats
		stats.triggers = int(stats.triggers) + 1
		stats.mp_raw = float(stats.mp_raw) + add
		stats.mp_actual = float(stats.mp_actual) + maxf(0.0, u.mp - before)
