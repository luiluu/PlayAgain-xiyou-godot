class_name XTianqiSuits
extends RefCounted
## 【cc·T513·未经审查】天启篇套装同台上限（养成线二期 2A；私密设计仓《天启篇_原版养成线重做方案_v0.3》第三节第 3 条，
## Kyo 11-14 上午「原版套装照方案」已定；拆卡见 协作交接/派单/T513_二三期拆卡.md）。
## - 一人最多生效 CAP（2）套，七印套装也算在这两套里，件数多的优先。31 层后七印 5 件＋3 件一穿，原版套装自然退场。
## - 「单件就生效」的套装（所有档都只要 1 件）稿里说「其实不是套装，是这件装备自带的特殊效果」，不占名额（2E T672 已由 XTianqiSuitFixed 拆出 XEquipSuits 归装备固定词条／固有特效，ENABLED 独立回退）。
##   混合套（有 1 件档又有多件档，如 101 哥布林脚趾 1／3 件）：1 件档同单件套照旧生效、不占名额；多件档才进名额竞争，
##   被挤掉时只退多件档（件数压到 1）。小A 核 T513 P2-2。
## - 候选：原版套装穿够最低一个多件档；七印至少 2 件（七印最低一档 2 件）。
## - 排序用的件数是「生效件数」＝min(穿的件数, 这套最高一档)：2 件套穿 3 件按 2 算、七印穿 6 件按 5 算（P2-1 第 4 点）。
## - 件数相同：七印优先 → 原版套装号大的优先（后期、高层套号大，免得低层旧套挤掉刚换的高层新套；协调 11-25 定，小A 核 P2-1）
##   → 七印按印序。开关 NEWER_FIRST＝false 回到「套装号小的优先」。
## - 老存档：存档里什么都不改，算效果时按件数多的两套算（同节「老存档」）。
## 入口：XEquipSuits._active_now（filter_suits）、XTianqiQiyinEffects.live_set_counts（filter_seals）、装备页说明牌（note）。
## 只对天启篇存档生效（XTianqi.active）；西游档、开关关时原样。
##
## 【cc·T515·未经审查】原版套装模板引擎（养成线二期 2B；同稿同节「模板套」）：表 tianqi_data/suit_template.json。
## 【小A·T529·未经审查】2B 续（预算稿 v0.16 六.3／九.6 甲／附表一 2B＋D290；收 T515 P2）：
## - 攻类（攻·伤害、攻·本系）改为单独乘、同一乘区相加、混穿逐招（XDamage._calculate 按攻击方系 oe 调 attack_mult），不进词条池；
##   攻·伤害沿用默认排（单套 5 件 ×1.15、两套 5+2 ×1.20），攻·本系用独立排 values_by_kind.atk_element（2/3/5 件 1/2/4/6、6/7/10/12、11/13/16/20，单套 5 件 ×1.20、两套 5+2 ×1.26）。
## - 守类、功能类照旧走词条池（XTianqiAffixBattle.personal），掉率类照旧走掉落池（XTianqiDrop.sources_of）。
## - 开关解耦（T515 P2）：template_on 不再依赖 2A 开关 ENABLED；走词条通道的类别在 XTianqiAffixBattle.on() 关着时不替换原效果，避免白板。
## - 回退开关 ATTACK_STANDALONE＝false 回到 T515 做法（攻类回词条池并共用默认 values 排）。
## - 归了类的套装（表 suits）多件档不再读原效果，按「类型 × 件数档 × 阶」从表里取一条；名字、部件、存档都不动，算效果时读表（老存档也一样）。
## - 件数档只取够到的最高一档、不累加，且不超过原套最高件数；原套最低多件档没穿够不算成套（和名额判定同一口径）。1 件档照原样。
## - 阶＝这套身上部件里最低的那一阶（部件 req_level 按词条四阶分界，同宝珠共鸣「按最低阶算」；协调 11-25）。
## - 没归类的套装照旧（表没填完不会全灭套装）。
## 入口：XEquipSuits._active_now（bonuses_of）、XDamage._calculate（attack_mult）、XTianqiAffixBattle.personal（affix_entries）、XTianqiDrop.sources_of（tqTemplate 标记）。

## 回退开关（O-669）：false＝天启篇也不限套数（回到 T513 之前：原版套装与七印各自全部生效）
static var ENABLED := true
## 回退开关（O-669，同号）：false＝同件数时原版套装号小的优先（T513 首版口径）
static var NEWER_FIRST := true
## 回退开关（O-672）：false＝原版套装照原效果（回到 T515 之前），模板表不读
static var TEMPLATE := true
## 回退开关（O-675，T529）：false＝攻类模板套退回 T515 做法（进终伤／元素词条池，共用默认 values 排，attack_mult 恒 1）
static var ATTACK_STANDALONE := true
## 回退开关（O-708，T694）：false＝带 tiers 的混合套退回单档取最高已达档，不按每档各归一类
static var PER_TIER := true
## 回退开关（O-716，T671／T778 2D）：false＝12 套（13 个 ID）2D 招牌套退回原版多件档、全部招牌战斗机制短路；
## 与 TEMPLATE／ENABLED 解耦，金骨 +1 不作用于招牌套，西游档零改动
static var SIGNATURES := true
## 兼容旧引用别名（T671 过渡开关名，双向映射到 SIGNATURES）
static var SIGNATURE_INTERIM: bool:
	get:
		return SIGNATURES
	set(v):
		SIGNATURES = v
## 一人最多生效几套（养成线 v0.3 第三节第 3 条：一人最多两套）
const CAP := 2
const QIYIN_MIN := 2
const QIYIN_TOP := 5
## 装备页说明牌上的提示（小A 文字审 T513 方案 A；玩家可见，待小A 复核）
const TEXT_CROWDED := "本套未生效（每人限同时生效 2 套，件数多的优先）"


static func on(a) -> bool:
	return ENABLED and a is XActor and XTianqi.active(XState.current)


## 原版套装各档要的件数（升序去重）；表里没有返回空
static func _tiers(suit_id: int) -> Array:
	var defs: Array = XDB.table("EquipSuits")
	if suit_id <= 0 or suit_id >= defs.size() or defs[suit_id] == null:
		return []
	var out := []
	for b in defs[suit_id].bonuses:
		var r := int(b.requirePieces)
		if not out.has(r):
			out.append(r)
	out.sort()
	return out


## 原版套装是不是「单件套」：所有档都只要 1 件
static func single_piece(suit_id: int) -> bool:
	var t := _tiers(suit_id)
	return not t.is_empty() and int(t[-1]) <= 1


## 最低的多件档（≥2 件）；没有（单件套、表里没有）返回 0
static func _multi_low(suit_id: int) -> int:
	for r in _tiers(suit_id):
		if int(r) >= 2:
			return int(r)
	return 0


## 有没有 1 件档
static func _has_one(suit_id: int) -> bool:
	var t := _tiers(suit_id)
	return not t.is_empty() and int(t[0]) <= 1


## 候选排序后的列表：[{kind: "suit"|"qiyin", key: 套装号|印, pieces（生效件数）, order}]
static func ranked(suit_pieces: Dictionary, seal_pieces: Dictionary) -> Array:
	var out := []
	for id in suit_pieces:
		var sid := int(id)
		var low := _multi_low(sid)
		var n := int(suit_pieces[id])
		if low <= 0 or n < low:
			continue
		out.append({"kind": "suit", "key": sid, "pieces": mini(n, int(_tiers(sid)[-1])), "order": -sid if NEWER_FIRST else sid})
	var seals: Array = XTianqiQiyinGear.seal_keys()
	for seal in seal_pieces:
		var ord := seals.find(str(seal))
		if ord < 0 or int(seal_pieces[seal]) < QIYIN_MIN:  # 不认识的印不进名额（P3-1）
			continue
		out.append({"kind": "qiyin", "key": str(seal), "pieces": mini(int(seal_pieces[seal]), QIYIN_TOP), "order": ord})
	out.sort_custom(func(x, y):
		if int(x.pieces) != int(y.pieces):
			return int(x.pieces) > int(y.pieces)
		if str(x.kind) != str(y.kind):
			return str(x.kind) == "qiyin"
		return int(x.order) < int(y.order))
	return out


## 用已算好的件数挑生效的那几套：{"suits": [原版套装号], "seals": [七印]}
static func _pick(suit_pieces: Dictionary, seal_pieces: Dictionary) -> Dictionary:
	var keep := {"suits": [], "seals": []}
	var picked := ranked(suit_pieces, seal_pieces)
	for i in range(mini(CAP, picked.size())):
		var c: Dictionary = picked[i]
		keep["suits" if str(c.kind) == "suit" else "seals"].append(c.key)
	return keep


static func _seal_pieces(a) -> Dictionary:
	return XTianqiQiyinEffects.set_counts(a) if XTianqiQiyinEffects.on() else {}


## 生效的那几套；不限（不在天启篇、开关关）时返回空字典
static func live(a) -> Dictionary:
	if not on(a):
		return {}
	return _pick(XEquipSuits.counts(a), _seal_pieces(a))


## XEquipSuits._active_now 用（pieces＝XEquipSuits.counts(a)）：没排进前两套的原版套装去掉；单件套、没到多件档的照旧留着；
## 混合套被挤掉时压到 1 件（只留 1 件档）
static func filter_suits(a, pieces: Dictionary) -> Dictionary:
	if pieces.is_empty() or not on(a):
		return pieces
	var keep := _pick(pieces, _seal_pieces(a))
	var out := {}
	for id in pieces:
		var sid := int(id)
		var low := _multi_low(sid)
		if low <= 0 or int(pieces[id]) < low or keep.suits.has(sid):
			out[id] = pieces[id]
		elif _has_one(sid):
			out[id] = 1
	return out


## XTianqiQiyinEffects.live_set_counts 用（counts＝set_counts(a)）：没排进前两套的七印去掉
static func filter_seals(a, counts: Dictionary) -> Dictionary:
	if counts.is_empty() or not on(a):
		return counts
	var keep := _pick(XEquipSuits.counts(a), counts)
	var out := {}
	for seal in counts:
		if keep.seals.has(str(seal)) or int(counts[seal]) < QIYIN_MIN:
			out[seal] = counts[seal]
	return out


## 这套原版套装穿够了多件档却因为超过两套没生效
static func crowded_out(a, suit_id: int) -> bool:
	var keep := live(a)
	if keep.is_empty():
		return false
	var low := _multi_low(suit_id)
	return low > 0 and int(XEquipSuits.counts(a).get(suit_id, 0)) >= low and not keep.suits.has(suit_id)


## 这一印的七印套装穿够 2 件却因为超过两套没生效
static func seal_crowded_out(a, seal: String) -> bool:
	var keep := live(a)
	if keep.is_empty():
		return false
	return int(XTianqiQiyinEffects.set_counts(a).get(seal, 0)) >= QIYIN_MIN and not keep.seals.has(seal)


## 装备页说明牌：这件装备（身上穿着的）所属的套装被挤掉时给提示，否则 ""。原版套装件、七印套装件都认
static func note(a, rec: Dictionary) -> String:
	if rec.is_empty() or not on(a):
		return ""
	var m := XTianqiQiyinEffects.mark_of(rec)
	if str(m.get("kind", "")) == "set" and seal_crowded_out(a, str(m.get("seal", ""))):
		return TEXT_CROWDED
	for sid in rec.get("equipment", {}).get("suits", []):
		if crowded_out(a, int(sid)):
			return TEXT_CROWDED
	return ""


# ---- 原版套装模板（2B，T515） ----

const TEMPLATE_DATA := "res://modes/xiyou/tianqi_data/suit_template.json"
static var _tpl := {}
static var _tpl_failed := false
## 合成出来的套装档（键「套装号|件数档|阶」）；表换了清掉
static var _tpl_bonus := {}


static func template_table() -> Dictionary:
	if _tpl.is_empty() and not _tpl_failed:
		var d = JSON.parse_string(FileAccess.get_file_as_string(TEMPLATE_DATA)) if FileAccess.file_exists(TEMPLATE_DATA) else null
		_tpl = d if d is Dictionary else {}
		_tpl_failed = _tpl.is_empty()
	return _tpl


## 测试用：换掉表（传空字典＝下次重新读文件）
static func reload_template(d := {}) -> void:
	_tpl = d
	_tpl_failed = false
	_tpl_bonus.clear()


## 模板开关与 2A 名额开关 ENABLED 解耦（T515 P2，T529 收）：只看 TEMPLATE、是角色且在天启篇存档
static func template_on(a) -> bool:
	return TEMPLATE and a is XActor and XTianqi.active(XState.current)


## 2D 招牌套正式总开关（T778，D340；独立于 TEMPLATE 与 ENABLED；西游档零改动）
static func signature_on(a = null) -> bool:
	return SIGNATURES and (a == null or a is XActor) and XTianqi.active(XState.current)


## 这套是不是 2D 招牌套正式项（T778）：{key, name, tiers, desc}；不是返回空
static func signature_of(suit_id: int) -> Dictionary:
	var e = template_table().get("signatures", {}).get(str(suit_id), null)
	return e if e is Dictionary else {}


## 这套在表里是否登记为 2D 招牌套（T778，全部 12 套 13 个 ID）
static func is_signature_2d(suit_id: int) -> bool:
	return not signature_of(suit_id).is_empty()


static func _kind_standalone(kind: String) -> bool:
	if not ATTACK_STANDALONE:
		return false
	var k: Dictionary = template_table().get("kinds", {}).get(kind, {})
	return bool(k.get("standalone", false))


static func _kind_uses_affix(kind: String) -> bool:
	var k: Dictionary = template_table().get("kinds", {}).get(kind, {})
	if bool(k.get("drop", false)) or _kind_standalone(kind):
		return false
	return str(k.get("affix", "")) != ""


static func _kind_type(kind: String) -> String:
	return str(template_table().get("kinds", {}).get(kind, {}).get("type", ""))


## 按 steps 表把件数映射到够到的最高模板档（2／3／5）；不够返回 0
static func _step_for(pieces: int) -> int:
	var out := 0
	for s in template_table().get("steps", []):
		if int(s) <= pieces and int(s) > out:
			out = int(s)
	return out


## 这套归了哪一类：{kind, element?…} 或 {tiers: {"3": {kind, element?}, …}}；没归类返回空
static func template_of(suit_id: int) -> Dictionary:
	var e = template_table().get("suits", {}).get(str(suit_id), null)
	return e if e is Dictionary else {}


## 件数档：穿 n 件（原套最高档封顶）够到的最高一档；原套最低多件档没穿够、或一档都不够返回 0。
## T676（3B 金骨）：已穿够最低多件档（成套）时，bonus > 0 按多算 bonus 件取档、最高 max_step（5 件档；攻类两套 5+2：2 件档按 3 件档取，×1.20→×1.25、本系 ×1.26→×1.32）
static func template_step(suit_id: int, n: int, bonus: int = 0, max_step: int = 5) -> int:
	var low := _multi_low(suit_id)
	if low <= 0 or n < low:
		return 0
	var eff := mini(n, int(_tiers(suit_id)[-1]))
	if bonus > 0:
		eff = mini(eff + bonus, max_step)
	return _step_for(eff)


## 身上这套部件里最低的那一阶（1～4）；一件都没有返回 0
static func suit_tier(a, suit_id: int) -> int:
	var out := 0
	if not a is XActor:
		return out
	for e in (a as XActor).equip_list():
		if not e is Dictionary:
			continue
		var ids: Array = e.get("equipment", {}).get("suits", [])
		if not ids.has(suit_id) and not ids.has(float(suit_id)):
			continue
		var t := XTianqiAffixRoll.tier_of(e)
		out = t if out == 0 else mini(out, t)
	if out > 0:
		out = maxi(out, XTianqiSuitEnd.min_tier(suit_id))  # T762：2 件配方饰品套最低按表里的阶算（小表＋回退开关）
	return out


## 表里的数：件数档 step、阶 tier（1～4，越界夹住），再按这一类的 cap 封顶。
## 独立乘攻类有专属排（values_by_kind[kind]，如 atk_element）时优先读专属排；ATTACK_STANDALONE 关掉时一律读默认 values 排。
static func template_value(kind: String, step: int, tier: int) -> float:
	var tbl := template_table()
	var vals = tbl.get("values_by_kind", {}).get(kind, null) if _kind_standalone(kind) else null
	if not vals is Dictionary:
		vals = tbl.get("values", {})
	var row = vals.get(str(step), null)
	if not row is Array or (row as Array).is_empty():
		return 0.0
	var v := float(row[clampi(tier, 1, row.size()) - 1])
	var k: Dictionary = tbl.get("kinds", {}).get(kind, {})
	if k.has("cap"):
		v = minf(v, float(k.cap))
	return v


## 合成一档套装效果（字段和原版套装档一样，数都是空的）：掉率类填 bResultPlus[2]，独立乘攻类带 tqAttack，其余带 tqAffix（词条汇总用）
## req_pieces：传给 XEquipSuits._active_now 的门槛（默认＝step；T676 金骨件数 +1 时传 mini(n, step) 以通过件数过滤）
static func _template_bonus(suit_id: int, step: int, tier: int, req_pieces: int = -1) -> Dictionary:
	return _template_bonus_for(suit_id, template_of(suit_id), step, tier, req_pieces)


## 按指定档位配置 spec（{kind, element?}）合成一档模板效果；req_pieces 传给 XEquipSuits._active_now 的件数门槛；is_sig 标出 2D 招牌过渡接管
static func _template_bonus_for(suit_id: int, spec: Dictionary, step: int, tier: int, req_pieces: int = -1, is_sig: bool = false) -> Dictionary:
	var kind := str(spec.get("kind", ""))
	var elem := str(spec.get("element", ""))
	var standalone := _kind_standalone(kind)
	var req := step if req_pieces < 0 else req_pieces
	var key := "%d|%s|%s|%d|%d|%d|%d|%d" % [suit_id, kind, elem, step, tier, 1 if standalone else 0, req, 1 if is_sig else 0]
	if _tpl_bonus.has(key):
		return _tpl_bonus[key]
	var k: Dictionary = template_table().get("kinds", {}).get(kind, {})
	var v := template_value(kind, step, tier)
	var meta := {"suit": suit_id, "kind": kind, "step": step, "tier": tier, "value": v}
	if is_sig:
		meta["signature_interim"] = true
	if bool(k.get("needs_element", false)):
		meta["element"] = elem
	var b := {"requirePieces": req, "states": [], "statesResist": [], "skills": [],
		"paramPlus": [0, 0, 0, 0, 0, 0, 0, 0], "paramRate": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
		"xparamPlus": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "xparamRate": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
		"sparamPlus": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "sparamRate": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
		"bResultPlus": [0, 0, 0], "bResultRate": [1.0, 1.0, 1.0],
		"tqTemplate": meta}
	if bool(k.get("drop", false)):
		b.bResultPlus[2] = v
	elif standalone:
		var sa := {"kind": kind, "value": v, "suit": suit_id}
		if bool(k.get("needs_element", false)):
			sa["element"] = elem
		b["tqAttack"] = sa
	elif str(k.get("affix", "")) != "":
		var x := {"key": str(k.affix), "value": v, "suit": suit_id}
		if bool(k.get("needs_element", false)):
			x["extra"] = {"element": elem}
		b["tqAffix"] = x
	_tpl_bonus[key] = b
	return b


## 把 tiers[rk] 归一化为字典列表（支持单条字典或同档多效数组，如 169 魔能 2 件同给消耗＋暴击）
static func _tier_specs(raw) -> Array:
	if raw is Dictionary:
		return [raw]
	if raw is Array:
		var out := []
		for item in raw:
			if item is Dictionary:
				out.append(item)
		return out
	return []


## T694：每档各归一类的已达档列表 [{req, step, spec}]（升序）。
## 同套内攻类（type=="atk"）最多生效 1 档、同一非攻 kind 最多生效 1 档，均取已达最高档（不叠加、守住通×1.20／同系×1.26）。
## 仅认标准正整数字符串档键（str(r) == ks，不认 "03" 这类前导零键）；单档可为单字典或非冲突多效数组。
## 金骨件数 +1（bonus_p > 0）作用于原套最高档时按 eff 取档（如 2 件满档套 2→3），与单类套口径一致。
## 回退开关 PER_TIER=false 时只取最高已达档首条效果，退回单档口径。
static func _reached_tiers(tiers_map: Dictionary, eff: int, max_orig_tier: int = 0, bonus_p: int = 0) -> Array:
	var reqs: Array[int] = []
	for rk in tiers_map:
		var ks := str(rk)
		if not ks.is_valid_int():
			continue
		var r := int(ks)
		if r >= 2 and str(r) == ks and r <= eff and not _tier_specs(tiers_map[rk]).is_empty():
			reqs.append(r)
	if reqs.is_empty():
		return []
	reqs.sort()
	if not PER_TIER:
		var hi := reqs[-1]
		var first_spec: Dictionary = _tier_specs(tiers_map[str(hi)])[0]
		return [{"req": hi, "step": _step_for(eff), "spec": first_spec}]
	var order := []
	var by_slot := {}
	for r in reqs:
		var st := _step_for(eff) if (bonus_p > 0 and max_orig_tier > 0 and r == reqs[-1] and r == max_orig_tier) else _step_for(r)
		for spec in _tier_specs(tiers_map[str(r)]):
			var kind := str(spec.get("kind", ""))
			if kind == "":
				continue
			var slot := "__atk__" if _kind_type(kind) == "atk" else kind
			if not by_slot.has(slot):
				order.append(slot)
			by_slot[slot] = {"req": r, "step": st, "spec": spec}
	var out := []
	for slot in order:
		out.append(by_slot[slot])
	return out


## XEquipSuits._active_now 用：这套（穿 n 件，已过名额筛）该读的档。
## 2D 招牌套（T778，D340）：独立总开关 SIGNATURES，全整数固定值（不做四阶下推），不吃 3B 金骨件数 +1；
## 2B/2C 模板套：1 件档照原样＋够到的模板档（单类套或每档一类 tiers），吃 3B 金骨件数 +1；
## 没归类、不在天启篇、开关关、或纯词条档在词条战斗层关闭时（防白板）：原样保留对应原版档。
static func bonuses_of(a, suit_id: int, n: int, bonuses: Array) -> Array:
	if not template_on(a) and not signature_on(a):
		return bonuses
	var t := template_of(suit_id) if template_on(a) else {}
	if t.is_empty() and signature_on(a):
		var sig := signature_of(suit_id)
		if not sig.is_empty():
			return _signature_bonuses(a, suit_id, n, bonuses, sig)
	if t.is_empty():
		return bonuses
	var tiers_map = t.get("tiers", null)
	# T676（3B 金骨）：原版模板套装件数 +1；七印与 2D 招牌套不吃金骨（tianqi_brand_realm.gd:21）
	var bonus_p := XTianqiBrandRealm.suit_piece_bonus(a)
	var max_st := XTianqiBrandRealm.suit_max_step(a)
	if not (tiers_map is Dictionary) or (tiers_map as Dictionary).is_empty():
		if _kind_uses_affix(str(t.get("kind", ""))) and not XTianqiAffixBattle.on():
			return bonuses
		var out := []
		for b in bonuses:
			if int(b.requirePieces) <= 1:
				out.append(b)
		var step := template_step(suit_id, n, bonus_p, max_st)
		if step > 0:
			out.append(_template_bonus_for(suit_id, t, step, maxi(1, suit_tier(a, suit_id)), mini(n, step), false))
		return out
	var out := []
	for b in bonuses:
		if int(b.requirePieces) <= 1:
			out.append(b)
	var low := _multi_low(suit_id)
	if low <= 0 or n < low:
		return out
	var max_orig_tier := int(_tiers(suit_id)[-1])
	var eff := mini(n, max_orig_tier)
	if bonus_p > 0:
		eff = mini(eff + bonus_p, max_st)
	var reached := _reached_tiers(tiers_map, eff, max_orig_tier, bonus_p)
	var tier_lv := maxi(1, suit_tier(a, suit_id))
	var affix_on := XTianqiAffixBattle.on()
	var fallback_reqs := {}
	for entry in reached:
		var spec: Dictionary = entry.spec
		var kind := str(spec.get("kind", ""))
		if _kind_uses_affix(kind) and not affix_on:
			var req_i := int(entry.req)
			if not fallback_reqs.has(req_i):
				fallback_reqs[req_i] = true
				for b in bonuses:
					if int(b.requirePieces) == req_i:
						out.append(b)
		else:
			var st := int(entry.step)
			if st > 0:
				out.append(_template_bonus_for(suit_id, spec, st, tier_lv, mini(n, st), false))
	return out


## T778（D340）：合成 2D 招牌套各已达档位 bonus（不吃金骨 +1、不做低阶下推、同套攻类不累加取最高已达档）
static func _signature_bonuses(_a, suit_id: int, n: int, bonuses: Array, sig: Dictionary) -> Array:
	var out := []
	for b in bonuses:
		if int(b.requirePieces) <= 1:
			out.append(b)
	var low := _multi_low(suit_id)
	if low <= 0 or n < low:
		return out
	var max_orig_tier := int(_tiers(suit_id)[-1])
	var eff := mini(n, max_orig_tier)
	var tiers_map: Dictionary = sig.get("tiers", {})
	var reqs: Array[int] = []
	for rk in tiers_map:
		var ks := str(rk)
		if ks.is_valid_int():
			var r := int(ks)
			if r >= 2 and str(r) == ks and r <= eff and tiers_map[rk] is Dictionary:
				reqs.append(r)
	reqs.sort()
	var affix_on := XTianqiAffixBattle.on()
	var sig_key := str(sig.get("key", ""))
	var atk_owner: Dictionary = {}
	for r in reqs:
		var cfg: Dictionary = tiers_map[str(r)]
		var has_affix := cfg.has("hrg") or cfg.has("mhp") or cfg.has("damage_reduction") or cfg.has("heal_dealt")
		var has_non_affix := false
		for ck in cfg:
			if not (str(ck) in ["hrg", "mhp", "damage_reduction", "heal_dealt"]):
				has_non_affix = true
				break
		if has_affix and not has_non_affix and not affix_on:
			for ob in bonuses:
				if int(ob.requirePieces) == r:
					out.append(ob)
			continue
		var b := {
			"requirePieces": r, "states": [], "statesResist": [], "skills": [],
			"paramPlus": [0, 0, 0, 0, 0, 0, 0, 0], "paramRate": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
			"xparamPlus": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "xparamRate": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
			"sparamPlus": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "sparamRate": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
			"bResultPlus": [0, 0, 0], "bResultRate": [1.0, 1.0, 1.0],
			"tqTemplate": {"suit": suit_id, "signature": true, "key": sig_key, "req": r},
			"tqSig": {"suit": suit_id, "key": sig_key, "req": r, "cfg": cfg},
		}
		if cfg.has("drop_plus"):
			b.bResultPlus[2] = float(cfg.drop_plus)
		if cfg.has("skills"):
			for sk_id in cfg.skills:
				if not b.skills.has(int(sk_id)):
					b.skills.append(int(sk_id))
		var sa := {}
		if cfg.has("atk_final"):
			sa = {"kind": "atk_final", "value": float(cfg.atk_final), "suit": suit_id}
		elif cfg.has("atk_element") and cfg.has("atk_value"):
			sa = {"kind": "atk_element", "element": str(cfg.atk_element), "value": float(cfg.atk_value), "suit": suit_id}
		elif cfg.has("atk_all_element"):
			sa = {"kind": "atk_all_element", "all_element": true, "value": float(cfg.atk_all_element), "suit": suit_id}
		elif cfg.has("sword_phys_dmg"):
			sa = {"kind": "sword_phys", "sword_phys": true, "value": float(cfg.sword_phys_dmg), "suit": suit_id}
		if not sa.is_empty():
			if not atk_owner.is_empty():
				atk_owner.erase("tqAttack")  # 同套高档攻类覆盖低档，绝不累加
			b["tqAttack"] = sa
			atk_owner = b
		if affix_on:
			var afs := []
			for ak in ["hrg", "mhp", "damage_reduction", "heal_dealt"]:
				if cfg.has(ak):
					afs.append({"key": ak, "value": float(cfg[ak]), "suit": suit_id})
			if not afs.is_empty():
				b["tqAffixes"] = afs
		out.append(b)
	return out


## XDamage._calculate 候选循环用（T529／T778）：攻类模板套与 2D 招牌套独立乘区（攻·伤害、攻·本系、全元素、剑技与冰冷击杀叠层同区相加，混穿逐招按 oe／item 算）。
## 只对天启篇我方打敌人且 ATTACK_STANDALONE 与对应开关（TEMPLATE 或 SIGNATURES）开着时生效；西游档、开关关恒返回 1.0（发行空壳照首句生成 return 1.0）。
static func attack_mult(a, b, element_id: int, item: Dictionary = {}, options: Dictionary = {}, dmg_mode: String = "") -> float:
	if not ATTACK_STANDALONE or (not template_on(a) and not signature_on(a)) or b is XActor:
		return 1.0
	var add := 0.0
	for bonus in XEquipSuits.active(a):
		if not bonus.has("tqAttack"):
			continue
		var sa: Dictionary = bonus.tqAttack
		if bool(sa.get("all_element", false)):
			if element_id < 2:
				continue
		elif bool(sa.get("sword_phys", false)):
			if element_id != 1 or not _is_sword_phys_skill(a, item, dmg_mode if dmg_mode != "" else str(options.get("mode", ""))):
				continue
		elif sa.has("element"):
			var eid := XTianqiAffixBattle.element_id(str(sa.element))
			if eid <= 0 or eid != element_id:
				continue
		add += float(sa.get("value", 0.0))
	if element_id == 3 and signature_on(a):
		var ice_cfg := _active_sig_cfg(a, "ice")
		if not ice_cfg.is_empty():
			var logic = _sig_logic(options)
			if _sig_active(logic):
				var stacks := int(_sig_store(logic).ice_kills.get(a, 0))
				var per := int(ice_cfg.get("kill_ice_pct", 3))
				var max_s := int(ice_cfg.get("kill_ice_max_stacks", 3))
				add += float(mini(stacks, max_s) * per)
	return maxf(0.0, 1.0 + add / 100.0)


## XTianqiAffixBattle.personal 用：生效的模板档／2D 招牌档记成的词条 [{key, value, extra?}]
static func affix_entries(a) -> Array:
	var out := []
	if not template_on(a) and not signature_on(a):
		return out
	for b in XEquipSuits.active(a):
		if b.has("tqAffix"):
			out.append(b.tqAffix)
		if b.has("tqAffixes"):
			for x in b.tqAffixes:
				out.append(x)
	return out


# ---- 2D 十二套招牌套战斗运行态与详情视图（T778，D340） ----

const SIG_META := "xsuits_sig"
const ANCIENT_TP_META := "xtq_ancient_tp"
const DEATH_STATE := 1
static var last_sig_stats: Dictionary = {}
const ARCANE_WAVE_IDS := [282, 288, 289, 660, 661, 1324, 1332, 4008, 8087]
const ICE_LANCE_IDS := [276, 279, 627, 3982, 4505]
const SWORD_WTYPE := 2

static var _re_sig_pos: RegEx
static var _re_sig_suit_line: RegEx
static var _re_curse_tag: RegEx


static func _sig_logic(options: Dictionary = {}):
	if options.has("tianqi_logic") and options.tianqi_logic != null:
		return options.tianqi_logic
	return XAlienBattle.active_logic()


static func _sig_active(logic) -> bool:
	return SIGNATURES and logic != null and logic.has_meta(SIG_META) and XTianqi.active(logic.state)


static func _sig_store(logic) -> Dictionary:
	return logic.get_meta(SIG_META)


static func _sig_bump(st: Dictionary, key: String, delta := 1) -> void:
	var sd: Dictionary = st.stats
	sd[key] = int(sd.get(key, 0)) + delta


static func _sig_add_float(st: Dictionary, key: String, delta: float) -> void:
	var sd: Dictionary = st.stats
	sd[key] = float(sd.get(key, 0.0)) + delta


## 测试／消融查询：读取本场 2D 招牌套触发与数值统计
static func sig_stats(logic) -> Dictionary:
	if not _sig_active(logic):
		return {}
	return (_sig_store(logic).stats as Dictionary).duplicate(true)


## 测试查询：读取本场 2D 招牌套内部状态
static func sig_debug_state(logic) -> Dictionary:
	if not _sig_active(logic):
		return {}
	return _sig_store(logic)


## 合并角色当前已生效（已过 2 套上限与脱装检查）的某 key 招牌套所有已达档位字段；未生效返回 {}
static func _active_sig_cfg(a, key: String) -> Dictionary:
	if not signature_on(a):
		return {}
	var merged := {}
	for b in XEquipSuits.active(a as XActor):
		if not b.has("tqSig"):
			continue
		var sg: Dictionary = b.tqSig
		if str(sg.get("key", "")) != key:
			continue
		var cfg: Dictionary = sg.get("cfg", {})
		for ck in cfg:
			merged[ck] = cfg[ck]
	return merged


static func _boss_scale(b) -> float:
	if b is XEnemy and XTianqiCombat.boss_or(b, bool(b.boss_difficulty_boss) or bool(XEnemy.boss_id(int(b.enemy_id)))):
		return 0.5
	return 1.0


static func _refresh_battler(b) -> void:
	if b != null and is_instance_valid(b) and b is XBattler:
		(b as XBattler).param_mark_dirty()
		(b as XBattler).param_refresh()


static func _is_arcane_wave(skill: Dictionary) -> bool:
	if skill.is_empty() or XBattleLogic.is_item(skill):
		return false
	if int(skill.get("stypeId", 0)) == 4:
		return false
	var dt := int((skill.get("damage", {}) as Dictionary).get("type", 0))
	if not (dt in [1, 5]):
		return false
	var id := int(skill.get("id", 0))
	if ARCANE_WAVE_IDS.has(id):
		return true
	var nm := str(skill.get("name", ""))
	return nm.contains("奥术波动") or nm.contains("奥数波动")


static func _is_ice_lance(skill: Dictionary) -> bool:
	if skill.is_empty() or XBattleLogic.is_item(skill):
		return false
	var id := int(skill.get("id", 0))
	if ICE_LANCE_IDS.has(id):
		return true
	return str(skill.get("name", "")) == "冰刺术"


## T778 R1（P2-3）：剑来（#160）剑类物理技能伤 +6% 显式排除道具，并校验伤害模式必须为 physical
static func _is_sword_phys_skill(_a, skill: Dictionary, dmg_mode: String = "") -> bool:
	if skill.is_empty() or XBattleLogic.is_item(skill):
		return false
	var dt := int((skill.get("damage", {}) as Dictionary).get("type", 0))
	if not (dt in [1, 5]):
		return false
	var m := dmg_mode if dmg_mode != "" else XTianqiResist.mode_of(skill)
	if m != "physical":
		return false
	var id := int(skill.get("id", 0))
	if id == 3574:
		return true
	return int(skill.get("requiredWtypeId1", 0)) == SWORD_WTYPE or int(skill.get("requiredWtypeId2", 0)) == SWORD_WTYPE


## 判断技能本身是否属于元素法术（不含基础蓝耗判定，供减耗与实付回魔共用）
static func _is_element_spell(a, skill: Dictionary) -> bool:
	if skill.is_empty() or XBattleLogic.is_item(skill) or not (a is XActor):
		return false
	if (a as XActor).is_attack(skill) or int(skill.get("stypeId", 0)) == 4:
		return false
	var dt := int((skill.get("damage", {}) as Dictionary).get("type", 0))
	if not (dt in [1, 5]):
		return false
	# T986：启封按 D511 魔法/混合归类（hitType=2／stypeId=2 的物理元素招不误算元素法术，必中魔法元素招纳入）
	var is_magic := XTianqiResist.match_mag(skill, true) if XTianqiResist.kind_match_on() else (int(skill.get("stypeId", 0)) == 2 or XDamage.is_magical(skill))
	if not is_magic:
		return false
	var es := XDamage.action_elements(skill, a)
	for raw_e in es:
		if XTianqiElements.map_element_id(int(raw_e)) >= 2:
			return true
	return false


static func _is_mp_element_spell(a, skill: Dictionary) -> bool:
	if not _is_element_spell(a, skill):
		return false
	var nc := XBattleLogic.note_costs(skill)
	var base_mp := float(nc.get("mpCost", skill.get("mpCost", 0))) + (a as XActor).mmp * float(nc.get("mpCostPer", 0.0))
	return base_mp > 0.0 or float(skill.get("mpCostCurrentRate", 0.0)) > 0.0


static func _is_curse_state(id: int) -> bool:
	if id <= 1:
		return false
	var st := XDB.rec("States", id)
	if st.is_empty():
		return false
	if _re_curse_tag == null:
		_re_curse_tag = RegEx.create_from_string("(?i)<BuffType\\s*:\\s*([^>]+)>")
	var note := str(st.get("note", ""))
	var m := _re_curse_tag.search(note)
	if m != null and m.get_string(1).contains("诅咒"):
		return true
	var nm := str(st.get("name", ""))
	return nm.contains("诅咒") and id != 995


## T778 R1（P1-3）：九天玄女（#181）5 件仅响应治疗技能，显式排除治疗道具（如威德舍利）
static func _is_heal_skill(skill: Dictionary, r: Dictionary, actor = null) -> bool:
	if skill.is_empty() or XBattleLogic.is_item(skill):
		return false
	var dt := int((skill.get("damage", {}) as Dictionary).get("type", 0))
	if dt == 3:
		return true
	if float(r.get("hp", 0.0)) < 0.0:
		return true
	return XTianqiRunewords.matches_skill("heal", skill, actor)


## T778 R1（P1-2）：统一拦截一切派生／再释放／原生反射与反击／七印派生／兵器器灵派生／模块子段伤害，
## 守住蓝染（#200）、蚩尤（#187）6 件与奥数璀璨（#164）仅对主动直接命中生效。
static func _is_non_direct_context(logic) -> bool:
	if logic == null:
		return false
	if _sig_active(logic) and int(_sig_store(logic).extra_depth) > 0:
		return true
	var wk := XTianqiWeakAffix.kind(logic)
	if wk == XTianqiWeakAffix.DERIVED or wk == XTianqiWeakAffix.COUNTER or wk == XTianqiWeakAffix.RECAST or wk == XTianqiWeakAffix.FOLLOW:
		return true
	if XTianqiWeakAffix.in_derived(logic):
		return true
	if bool(logic.get("_reflecting")) or XTianqiSkills.counter_depth > 0:
		return true
	if XTianqiQiyinEffects.in_derived(logic):
		return true
	if XTianqiWeaponRework.deriving or XTianqiQiling.striking or XLiuying.sub or XTianqiMiemiezi._in_derived or XToji.internal:
		return true
	if XTianqiLedger.is_recast(logic):
		return true
	if logic.has_meta("xaffix") and int((logic.get_meta("xaffix") as Dictionary).get("depth", 0)) > 0:
		return true
	if logic.has_meta("xtqs") and int((logic.get_meta("xtqs") as Dictionary).get("depth", 0)) > 0:
		return true
	return false


## 只读判定：状态本身能否被 cleanse_one_debuff（九天玄女 5 件／奈叶穹极／境支涤尘）净化（不含角色级替身锁定 keeps）
static func cleanseable_debuff(id: int) -> bool:
	if id <= 1:
		return false
	if XSideStatus.unified():
		return XSideStatus.debuff_tab(XDB.rec("States", id))  # T1020 返修 1：与界面「减益」页签同一份
	if not (XSmartAI.harmful_state(id) or XTianqiRunewords.is_debuff_state(id)):
		return false
	var st := XDB.rec("States", id)
	if bool(st.get("tq_unclearable", false)):
		return false
	var nl := str(st.get("note", "")).to_lower()
	return not (nl.contains("<permanent>") or nl.contains("<cannot dispel>"))


## 清掉一个可清减益，返回状态号；没有可清的返回 0。异化疫囊、囚厄锁着的移不掉，跳过它试下一个（T912：原来照样返回它的号，「一直清到没有」会卡死，套装的次数也白扣）
## longest：先清剩余回合最长的（不会自己到期的算最长），一样长先清状态号小的（T1028 清愈灵微）
static func cleanse_one_debuff(logic, target: XActor, longest := false) -> int:
	var ids: Array = target.state_ids.duplicate()
	if longest:
		var left := func(x) -> int: return int(target.state_turns.get(int(x), 0)) if int(XDB.rec("States", int(x)).get("autoRemovalTiming", 0)) > 0 else 9999
		ids.sort_custom(func(x, y): return left.call(x) > left.call(y) if left.call(x) != left.call(y) else int(x) < int(y))
	for sid in ids:
		var id := int(sid)
		if not cleanseable_debuff(id) or XTianqiWeakB3A.keeps(target, id):  # T905：替身的转化不洗
			continue
		var turns := int(target.state_turns.get(id, 0))
		logic._state_remove(target, id)
		if not target.state_ids.has(id) or int(target.state_turns.get(id, 0)) < turns:  # T1012：同一状态里只清掉敌人多给的回合，也算净化了一个
			return id
	return 0


# ---- 战斗数值薄调用接口（首句均带西游档／开关短路，供发行空壳自动提取） ----

## #201 红魔套装（3 件）：自身受伤害 +15%（XDamage._calculate 调；西游档／关开关恒 1.0）
static func taken_mult(b) -> float:
	if not signature_on(b):
		return 1.0
	var cfg := _active_sig_cfg(b, "hongmo")
	if cfg.is_empty():
		return 1.0
	return 1.0 + float(int(cfg.get("taken_increase", 0))) / 100.0


## #210 云压套装（2 件）：目标受黑暗伤害 +10%（首领减半为 5%，不穿免疫；XDamage._calculate 调）
static func dark_vuln_mult(b, element_id: int, options: Dictionary = {}) -> float:
	if element_id != 9 or not SIGNATURES or b == null or not XTianqi.active(XState.current):
		return 1.0
	var logic = _sig_logic(options)
	if not _sig_active(logic):
		return 1.0
	var rec: Dictionary = _sig_store(logic).yunya.get(b, {})
	if rec.is_empty() or int(rec.get("turns", 0)) <= 0:
		return 1.0
	return 1.0 + float(int(rec.get("pct", 10))) * _boss_scale(b) / 100.0


## #196 冰冷套装（3 件）：「冰刺术」必中（XBattleLogic.certain_hit／item_eva 调）
static func sure_hit(u, skill: Dictionary) -> bool:
	if not signature_on(u) or skill.is_empty():
		return false
	var cfg := _active_sig_cfg(u, "ice")
	return bool(cfg.get("ice_lance_sure", false)) and _is_ice_lance(skill)


## #6 秘术绸缎（4 件）：耗蓝元素法术蓝耗 -15%（并入 XTianqiAffixBattle._cost 词条 skill_cost 池封顶 50%）
static func elem_spell_mp_cost_pct(a, skill: Dictionary) -> float:
	if not signature_on(a) or skill.is_empty():
		return 0.0
	var cfg := _active_sig_cfg(a, "mishu")
	var pct := int(cfg.get("elem_spell_mp_cost", 0))
	if pct <= 0 or not _is_mp_element_spell(a, skill):
		return 0.0
	return float(pct)


## #181 九天玄女（3 件）：免疫诅咒类异常（XBattler._add_state／XBattleLogic 状态附加调）
static func blocks_state(b, id: int) -> bool:
	if not signature_on(b) or id <= 1:
		return false
	var cfg := _active_sig_cfg(b, "xuannv")
	return bool(cfg.get("curse_immune", false)) and _is_curse_state(id)


## #181 九天玄女（5 件）：「神赐」暴击率 +8%（XBattleLogic.item_cri_raw 调）
static func cri_bonus(logic, u) -> float:
	if not SIGNATURES or logic == null or not (u is XActor) or not XTianqi.active(logic.state):
		return 0.0
	if not _sig_active(logic):
		return 0.0
	var rec: Dictionary = _sig_store(logic).xuannv_bless.get(u, {})
	if rec.is_empty() or int(rec.get("turns", 0)) <= 0:
		return 0.0
	return float(int(rec.get("pct", 8))) / 100.0


## #196 冰冷敏捷 -15%（首领减半）＋ #220 龙人双攻 +3%/层（最多 3 层）（XActor／XBattler.param_rate 调）
static func param_rate(b, i: int) -> float:
	if not SIGNATURES or b == null or not (i == 2 or i == 4 or i == 6) or not XTianqi.active(XState.current):
		return 1.0
	var logic = XAlienBattle.active_logic()
	if not _sig_active(logic):
		return 1.0
	var st := _sig_store(logic)
	var r := 1.0
	if b is XActor and (i == 2 or i == 4) and st.dragon.has(b):
		var dr: Dictionary = st.dragon[b]
		if int(dr.get("turns", 0)) > 0 and int(dr.get("stacks", 0)) > 0:
			r *= 1.0 + float(int(dr.stacks) * int(dr.get("pct", 3))) / 100.0
	if i == 6 and st.ice_slow.has(b):
		var sr: Dictionary = st.ice_slow[b]
		if int(sr.get("turns", 0)) > 0:
			r *= maxf(0.1, 1.0 - float(int(sr.get("pct", 15))) * _boss_scale(b) / 100.0)
	return r


## #200 蓝染套装（3 件）：仅对敌人直接伤害生效（派生／DOT／反伤／器灵／机制直扣不耗 MP），
## 在护盾与阻伤之后、真正扣 HP 之前将 25% 伤害改由魔法承担（1 MP 抵 1 伤，不足扣完余下扣血）
static func aizen_mp_absorb(logic, u, t, value: float, direct := true) -> float:
	if not direct or value <= 0.0 or not signature_on(t) or not (u is XEnemy) or not (t is XActor) or u == t or not t.is_alive():
		return value
	if _is_non_direct_context(logic):
		return value
	var cfg := _active_sig_cfg(t, "aizen")
	var pct := int(cfg.get("mp_absorb_pct", 0))
	if pct <= 0 or float(t.mp) <= 0.0:
		return value
	var want := floorf(value * float(pct) / 100.0)
	var pay := minf(want, maxf(0.0, float(t.mp)))
	if pay <= 0.0:
		return value
	t.mp = maxf(0.0, float(t.mp) - pay)
	if _sig_active(logic):
		var st := _sig_store(logic)
		_sig_bump(st, "aizen_triggers")
		_sig_add_float(st, "aizen_mp_paid", pay)
	return maxf(0.0, value - pay)


# ---- 战斗生命周期钩子（XBattleLogic 调） ----

## 开战：初始化招牌套本场状态；#182 古代遗迹恢复上场保留能量并补足至 30
static func start(logic) -> void:
	if logic == null:
		return
	if logic.has_meta(SIG_META):
		logic.remove_meta(SIG_META)
	if not SIGNATURES or not XTianqi.active(logic.state):
		return
	var st := {
		"chiyou_turn": {},    # actor -> {turn: int, count: int}
		"ice_kills": {},      # actor -> int (0..3)
		"ice_counted": {},    # enemy -> bool (避免同一敌人重复计数)
		"ice_slow": {},       # battler -> {turns: int, pct: int}
		"yunya": {},          # battler -> {turns: int, pct: int}
		"dragon": {},         # actor -> {stacks: int, turns: int, pct: int}
		"lucky_turn": {},     # actor -> int (上次触发回合)
		"xuannv_bless": {},   # actor -> {turns: int, pct: int}
		"act_stack": [],      # [{u, depth, arcane_mp_done, mishu_mp_done, xuannv_cleansed, ice_pending}]
		"extra_depth": 0,
		"stats": {},
	}
	logic.set_meta(SIG_META, st)
	for a in logic.actors:
		if not (a is XActor) or not a.is_alive():
			continue
		var cfg := _active_sig_cfg(a, "ancient")
		var kept := 0
		if a.has_meta(ANCIENT_TP_META):
			kept = int(a.get_meta(ANCIENT_TP_META))
			a.remove_meta(ANCIENT_TP_META)
		if cfg.is_empty():
			continue
		var tp_floor := float(int(cfg.get("start_tp_floor", 30)))
		var before_tp := float(a.tp)
		var target_tp := before_tp
		if kept > 0:
			target_tp = maxf(target_tp, float(kept))
		if target_tp < tp_floor:
			target_tp = tp_floor
		a.tp = clampf(target_tp, 0.0, a.max_tp())
		_sig_bump(st, "ancient_start")
		_sig_add_float(st, "ancient_start_tp_gain", maxf(0.0, float(a.tp) - before_tp))


static func _current_act(st: Dictionary, u) -> Dictionary:
	var stack: Array = st.act_stack
	if not stack.is_empty() and is_same(stack[-1].u, u):
		return stack[-1]
	return {}


## 行动开始：建本次行动的去重帧（T778 R1 P1-1：act／_forced_run／execute 严格成对调用 begin_action 与 end_action，杜绝帧残留）
static func begin_action(logic, u, skill = {}, via_battle := false) -> void:
	if not _sig_active(logic) or u == null:
		return
	var st := _sig_store(logic)
	var stack: Array = st.act_stack
	if not stack.is_empty() and is_same(stack[-1].u, u):
		stack[-1].depth = int(stack[-1].depth) + 1
		return
	stack.append({
		"u": u, "depth": 1, "via_battle": via_battle, "casted": false,
		"exec_skill": skill if skill is Dictionary else {}, "mp_paid": -1.0,
		"arcane_mp_done": false, "mishu_mp_done": false, "xuannv_cleansed": {}, "ice_pending": [],
	})


## T778 R1（P1-1／P1-4）：_execute_body 真实付费出手后记录最终施放技能与实际扣除的 MP（供秘术 4 件按实扣 MP > 0 判回魔）
static func note_cast(logic, u, skill: Dictionary, mp_paid: float) -> void:
	if not _sig_active(logic) or u == null:
		return
	var f := _current_act(_sig_store(logic), u)
	if f.is_empty() or bool(f.get("casted", false)):
		return
	f.casted = true
	f.exec_skill = skill
	f.mp_paid = maxf(0.0, mp_paid)


## #187 不死蚩尤（6 件）核心反伤结算：受敌人直接攻击反弹 30%（无视防、不暴击、每回合最多 3 次、单次 ≤15% 最大生命；派生／反伤／反击／DOT 不触发）
static func _apply_chiyou_reflect(logic, st: Dictionary, u, dt: XActor, hp_dealt: float, r: Dictionary) -> void:
	var cy := _active_sig_cfg(dt, "chiyou")
	var rpct := int(cy.get("reflect_pct", 0))
	if rpct <= 0:
		return
	var max_t := int(cy.get("reflect_max_per_turn", 3))
	var cap_pct := int(cy.get("reflect_cap_mhp_pct", 15))
	var rec: Dictionary = st.chiyou_turn.get(dt, {"turn": -1, "count": 0})
	if int(rec.turn) != int(logic.turn):
		rec = {"turn": int(logic.turn), "count": 0}
	if int(rec.count) >= max_t:
		return
	var raw_ref := floorf(hp_dealt * float(rpct) / 100.0)
	var cap_ref := floorf(float(dt.mhp) * float(cap_pct) / 100.0)
	var ref := floorf(minf(raw_ref, cap_ref) * XTianqiOpeningFold.hp_dr_mult(u)) if u is XEnemy else minf(raw_ref, cap_ref)  # T996：反伤不走 React，跟怪血同缩
	if ref <= 0.0:
		return
	rec.count = int(rec.count) + 1
	st.chiyou_turn[dt] = rec
	# T778 R5（P1-6／P2-6）：反伤与七印额外扣血（XTianqiQiyinEffects._lose_hp，T793）走同一条首领锁血路径——
	# 七首之龙段底锁 → 骑士生存战锁血（留 1 点）＋混子之盾累计；不另写一套。计划值 ref、锁后 locked、实扣 lost 分开记。
	var locked := XTianqiQiyinDragonRun.hp_damage(logic, u, ref)
	locked = XTianqiHorsemen.extra_loss(logic, u, locked)
	var lost := 0.0
	if locked > 0.0:
		st.extra_depth = int(st.extra_depth) + 1
		var before_hp := float(u.hp)
		var net: float = float((u as XBattler).absorb_shield(locked))
		if net > 0.0:
			u.hp = maxf(0.0, float(u.hp) - net)
		u.refresh_resources()
		lost = maxf(0.0, before_hp - float(u.hp))
		if u.hp <= 0.0 and u.is_dead():
			logic._die(u)
			r["user_died"] = true
		st.extra_depth = maxi(0, int(st.extra_depth) - 1)
	r["chiyou_reflect_planned"] = float(r.get("chiyou_reflect_planned", 0.0)) + ref
	r["chiyou_reflect"] = float(r.get("chiyou_reflect", 0.0)) + locked
	r["chiyou_reflect_loss"] = float(r.get("chiyou_reflect_loss", 0.0)) + lost
	_sig_bump(st, "chiyou_reflect_hits")
	_sig_add_float(st, "chiyou_reflect_dmg", locked)


## T778 R3（P1-2）：四骑士主技能直伤结算后补齐 #187 不死蚩尤（6 件）反伤挂点（仅 direct 为真且敌人对我方造成有效直接伤害；机制追加段 follow 不触发）
static func after_horseman_strike(logic, u, skill: Dictionary, t, r: Dictionary, direct: bool) -> void:
	if not direct or not _sig_active(logic) or u == null or t == null or skill.is_empty():
		return
	var st := _sig_store(logic)
	if int(st.extra_depth) > 0:
		return
	if bool(r.get("missed", false)) or bool(r.get("evaded", false)):
		return
	if _is_non_direct_context(logic) or bool(r.get("reflected", false)) or bool(r.get("counter", false)):
		return
	var dt: XBattler = r.get("hit_target", t) if r.get("hit_target") is XBattler else t
	var dmg_type := int((skill.get("damage", {}) as Dictionary).get("type", 0))
	var hp_skill := dmg_type in [1, 5]
	var hp_dealt := float(r.get("hp_loss", r.get("hp", 0.0))) if r.has("hp_loss") else float(r.get("hp", 0.0))  # T778 R4（P1-2）：按实际净 HP 损失结算反伤，不计残血溢出
	if u is XEnemy and dt is XActor and hp_skill and hp_dealt > 0.0 and u.is_alive():
		_apply_chiyou_reflect(logic, st, u, dt as XActor, hp_dealt, r)


## 每次 apply 后：幸运女神、蚩尤反伤、奥数回蓝与余波、冰冷减速与击杀、云压易伤、九天玄女驱散与神赐
static func after_apply(logic, u, skill: Dictionary, t, r: Dictionary) -> void:
	if not _sig_active(logic) or u == null or t == null or skill.is_empty():
		return
	if XTianqiLedger.is_recast(logic):
		return  # T826 R1：再释放窗口不触发套装击杀叠层与额外命中钩子
	var st := _sig_store(logic)
	if int(st.extra_depth) > 0:
		return

	# 1. #12/#217 幸运女神赐福：成功闪避时回 10 TP（每回合最多 1 次）
	if bool(r.get("evaded", false)) and t is XActor and t.is_alive():
		_try_lucky_tp(logic, st, t as XActor, "evade")
		return
	if bool(r.get("missed", false)) or bool(r.get("evaded", false)):
		return

	# 2. #12/#217 幸运女神赐福：打出暴击时回 10 TP（每回合最多 1 次）
	var tail := XTianqiAttackLine.is_tail(logic)  # T977
	if bool(r.get("critical", false)) and u is XActor and u.is_alive() and not tail:
		_try_lucky_tp(logic, st, u as XActor, "crit")

	var dt: XBattler = r.get("hit_target", t) if r.get("hit_target") is XBattler else t
	var dmg_type := int((skill.get("damage", {}) as Dictionary).get("type", 0))
	var hp_skill := dmg_type in [1, 5]
	var dmg_skill := dmg_type in [1, 2, 5, 6]
	var hp_dealt := float(r.get("hp", 0.0))
	var mp_dealt := float(r.get("mp", 0.0))
	var immune := XTianqiElements.immune_hit(logic, u, skill, dt, r)
	var best_row: Dictionary = r.get("best_row", {})
	var settled_elem := int(best_row.get("element", 0))
	var attack_elem := int(best_row.get("origElement", settled_elem))

	var non_direct := _is_non_direct_context(logic) or bool(r.get("reflected", false)) or bool(r.get("counter", false))

	# 3. #187 不死蚩尤（6 件）：仅受敌人直接攻击反弹 30%（无视防、不暴击、每回合最多 3 次、单次 ≤15% 最大生命；派生／反伤／反击／DOT 不触发；T778 R4 P1-2：按实际净 HP 损失结算，不计残血溢出）
	var chiyou_hp := float(r.get("hp_loss", hp_dealt)) if r.has("hp_loss") else hp_dealt
	if not non_direct and u is XEnemy and dt is XActor and hp_skill and chiyou_hp > 0.0 and not immune and u.is_alive():
		_apply_chiyou_reflect(logic, st, u, dt as XActor, chiyou_hp, r)

	# 4. 我方进攻类触发：#164 奥数璀璨、#196 冰冷套装、#210 云压套装
	if u is XActor and dt is XEnemy and dmg_skill and not immune:
		var actor := u as XActor
		var enemy := dt as XEnemy

		# 4a. #164 奥数璀璨：仅对主动直接施放的「奥术波动」类招式生效（派生／再释放／反击反射不触发二次余波与回蓝）
		if not non_direct and not tail and _is_arcane_wave(skill):
			var ac := _active_sig_cfg(actor, "arcane")
			if not ac.is_empty():
				var mp_pct := int(ac.get("arcane_wave_mp_regen", 0))
				if mp_pct > 0 and actor.is_alive():
					var f := _current_act(st, actor)
					if f.is_empty() or not bool(f.arcane_mp_done):
						if not f.is_empty():
							f.arcane_mp_done = true
						_restore_actor_mp_pct(st, actor, mp_pct, "arcane_mp")
				var aft_pct := int(ac.get("arcane_wave_aftershock_pct", 0))
				if aft_pct > 0 and hp_skill and hp_dealt > 0.0 and enemy.is_alive():
					var extra_dmg := floorf(hp_dealt * float(aft_pct) / 100.0)
					if extra_dmg > 0.0:
						st.extra_depth = int(st.extra_depth) + 1
						var net: float = float(enemy.absorb_shield(extra_dmg))
						if net > 0.0:
							enemy.hp = maxf(0.0, float(enemy.hp) - net)
						enemy.refresh_resources()
						if enemy.hp <= 0.0 and enemy.is_dead():
							logic._die(enemy)
							r["died"] = true
						st.extra_depth = maxi(0, int(st.extra_depth) - 1)
						var extra_list: Array = r.get("extra", []).duplicate()
						extra_list.append(extra_dmg)
						r["extra"] = extra_list
						r["record_hp"] = float(r.get("record_hp", 0.0)) + floorf(extra_dmg)
						r["arcane_aftershock"] = float(r.get("arcane_aftershock", 0.0)) + extra_dmg
						_sig_bump(st, "arcane_aftershock_hits")
						_sig_add_float(st, "arcane_aftershock_dmg", extra_dmg)

		# 4b. #196 冰冷套装：寒冰伤 20% 挂敏捷 -15%（2 回合、首领减半）；击倒敌人寒冰伤 +3% 最多 3 层（P2-4 口径：仅认常规直接结算 apply，不含 DOT 跳伤）
		var ic := _active_sig_cfg(actor, "ice")
		if not ic.is_empty():
			if not tail and hp_skill and hp_dealt > 0.0 and (settled_elem == 3 or attack_elem == 3) and enemy.is_alive():
				var ch := int(ic.get("ice_slow_chance", 20))
				if ch > 0 and logic._float("tianqi_suit_ice_slow") * 100.0 < float(ch) * XTianqiElementEffects.elem_through(logic, u, enemy, skill, 3, best_row):  # T891：看寒冰抗性
					st.ice_slow[enemy] = {"turns": int(ic.get("ice_slow_turns", 2)), "pct": int(ic.get("ice_slow_agi_pct", 15))}
					_refresh_battler(enemy)
					_sig_bump(st, "ice_slow_hits")
			if enemy.is_dead() and not bool(st.ice_counted.get(enemy, false)):
				_credit_ice_kill(st, actor, enemy, ic)
			elif enemy.immortal and enemy.hp <= 0.0 and not bool(st.ice_counted.get(enemy, false)):
				var f := _current_act(st, actor)
				if not f.is_empty() and not (f.ice_pending as Array).has(enemy):
					(f.ice_pending as Array).append(enemy)

		# 4c. #210 云压套装：造成常规直接伤害 30% 挂「云压」（目标受黑暗伤 +10%、2 回合、刷新不叠、首领减半；P2-4 口径：仅认常规直接结算 apply，不含 DOT 跳伤）
		var yy := _active_sig_cfg(actor, "yunya")
		if not tail and not yy.is_empty() and (hp_dealt > 0.0 or mp_dealt > 0.0) and enemy.is_alive():
			var ych := int(yy.get("yunya_chance", 30))
			if ych > 0 and logic._float("tianqi_suit_yunya") * 100.0 < float(ych) * XTianqiElementEffects.elem_through(logic, u, enemy, skill, 9, best_row):  # T891：看黑暗抗性
				st.yunya[enemy] = {"turns": int(yy.get("yunya_turns", 2)), "pct": int(yy.get("yunya_dark_vuln", 10))}
				_sig_bump(st, "yunya_hits")

	# 5. #181 九天玄女（5 件）：治疗技能驱散目标 1 个可清除减益并给 2 回合「神赐」（暴击率 +8%、刷新不叠）
	if u is XActor and t is XActor and t.is_alive() and _is_heal_skill(skill, r, u):
		var xn := _active_sig_cfg(u, "xuannv")
		var bcri := int(xn.get("heal_bless_cri", 0))
		var disp := int(xn.get("heal_dispel", 0))
		if bcri > 0 or disp > 0:
			var target_actor := t as XActor
			if disp > 0:
				var f := _current_act(st, u)
				var already := not f.is_empty() and bool((f.xuannv_cleansed as Dictionary).get(target_actor, false))
				if not already:
					var removed_id := cleanse_one_debuff(logic, target_actor)
					if removed_id > 0:
						if not f.is_empty():
							(f.xuannv_cleansed as Dictionary)[target_actor] = true
						r["xuannv_cleansed"] = removed_id
						_sig_bump(st, "xuannv_dispels")
			if bcri > 0:
				st.xuannv_bless[target_actor] = {"turns": int(xn.get("heal_bless_turns", 2)), "pct": bcri}
				_sig_bump(st, "xuannv_bless")


static func _try_lucky_tp(logic, st: Dictionary, a: XActor, reason: String) -> void:
	var lk := _active_sig_cfg(a, "lucky")
	var tp_gain := int(lk.get("crit_eva_tp", 0))
	if tp_gain <= 0:
		return
	var cur_turn := int(logic.turn)
	if int(st.lucky_turn.get(a, -999)) == cur_turn:
		return
	st.lucky_turn[a] = cur_turn
	var before := float(a.tp)
	a.tp = minf(a.max_tp(), before + float(tp_gain))
	_sig_bump(st, "lucky_tp_" + reason)
	_sig_add_float(st, "lucky_tp_gain", maxf(0.0, float(a.tp) - before))


static func _restore_actor_mp_pct(st: Dictionary, a: XActor, pct: int, tag: String) -> void:
	var add := floorf(float(a.mmp) * float(pct) / 100.0)
	if add <= 0.0:
		return
	var before := float(a.mp)
	a.mp = minf(float(a.mmp), before + add)
	_sig_bump(st, tag + "_hits")
	_sig_add_float(st, tag + "_gain", maxf(0.0, float(a.mp) - before))


static func _credit_ice_kill(st: Dictionary, a: XActor, enemy: XEnemy, ic: Dictionary) -> void:
	st.ice_counted[enemy] = true
	var max_s := int(ic.get("kill_ice_max_stacks", 3))
	var cur := int(st.ice_kills.get(a, 0))
	if cur < max_s:
		st.ice_kills[a] = cur + 1
		_sig_bump(st, "ice_kills")


static func _confirm_ice_pending(st: Dictionary, u, f: Dictionary) -> void:
	var pend: Array = f.get("ice_pending", [])
	if pend.is_empty() or not (u is XActor):
		return
	var ic := _active_sig_cfg(u, "ice")
	if ic.is_empty():
		f.ice_pending = []
		return
	var remain := []
	for pe in pend:
		if pe is XEnemy and pe.is_dead() and not bool(st.ice_counted.get(pe, false)):
			_credit_ice_kill(st, u as XActor, pe as XEnemy, ic)
		elif pe is XEnemy and pe.immortal and pe.hp <= 0.0 and not bool(st.ice_counted.get(pe, false)):
			remain.append(pe)
	f.ice_pending = remain


## 行动结束：复核冰冷延迟击杀；#220 龙人传说叠双攻（仅技能、排除道具）；#6 秘术绸缎按本次实付 MP > 0 回蓝；#164 奥数波动未命中时兜底回蓝
static func end_action(logic, u, skill, started: bool, skipped: bool) -> void:
	if not _sig_active(logic) or u == null:
		return
	var st := _sig_store(logic)
	var stack: Array = st.act_stack
	var popped := {}
	if not stack.is_empty() and is_same(stack[-1].u, u):
		var f: Dictionary = stack[-1]
		_confirm_ice_pending(st, u, f)
		f.depth = int(f.depth) - 1
		if int(f.depth) <= 0:
			popped = stack.pop_back()
		else:
			return
	if not started or skipped or not (u is XActor) or not u.is_alive():
		return
	if bool(popped.get("via_battle", false)) and not bool(popped.get("casted", false)):
		return
	var eff_skill = popped.get("exec_skill", skill) if bool(popped.get("casted", false)) and popped.get("exec_skill") is Dictionary and not (popped.get("exec_skill") as Dictionary).is_empty() else skill
	if not (eff_skill is Dictionary) or (eff_skill as Dictionary).is_empty():
		return
	var actor := u as XActor
	var sk := eff_skill as Dictionary
	if XBattleLogic.is_item(sk):
		return
	var dt := int((sk.get("damage", {}) as Dictionary).get("type", 0))

	# #220 龙人传说：每次主动伤害技能后双攻 +3%，持续 2 回合，最多 3 层（刷新时长；P1-3 排除道具）
	if dt in [1, 5] and not actor.is_attack(sk):
		var dr_cfg := _active_sig_cfg(actor, "dragon")
		if not dr_cfg.is_empty():
			var prev: Dictionary = st.dragon.get(actor, {"stacks": 0, "turns": 0, "pct": int(dr_cfg.get("active_atk_mat_pct", 3))})
			var max_s := int(dr_cfg.get("active_atk_mat_max_stacks", 3))
			var nxt := mini(max_s, int(prev.stacks) + 1) if int(prev.turns) > 0 else 1
			st.dragon[actor] = {"stacks": nxt, "turns": int(dr_cfg.get("active_atk_mat_turns", 2)), "pct": int(dr_cfg.get("active_atk_mat_pct", 3))}
			_refresh_battler(actor)
			_sig_bump(st, "dragon_stacks")

	# #6 秘术绸缎（4 件）：每次施放耗蓝元素法术回复自身最大魔法 3%（P1-4：必须本次实际扣除 MP > 0）
	var ms := _active_sig_cfg(actor, "mishu")
	var ms_mp := int(ms.get("elem_spell_mp_regen", 0))
	if ms_mp > 0 and not bool(popped.get("mishu_mp_done", false)) and _is_element_spell(actor, sk):
		var paid_ok := false
		if bool(popped.get("via_battle", false)) or float(popped.get("mp_paid", -1.0)) >= 0.0:
			paid_ok = float(popped.get("mp_paid", 0.0)) > 0.0
		else:
			paid_ok = int(logic.skill_cost(actor, sk).get("mp", 0)) > 0
		if paid_ok:
			_restore_actor_mp_pct(st, actor, ms_mp, "mishu_mp")

	# #164 奥数璀璨（4 件）兜底：放奥术波动类招式即使未命中也回 1 次 5% 最大魔法
	if _is_arcane_wave(sk) and not bool(popped.get("arcane_mp_done", false)):
		var ac := _active_sig_cfg(actor, "arcane")
		var ac_mp := int(ac.get("arcane_wave_mp_regen", 0))
		if ac_mp > 0:
			_restore_actor_mp_pct(st, actor, ac_mp, "arcane_mp")


## 回合末：递减冰冷减速、云压、龙人双攻、玄女神赐持续回合，到期清除并刷新面板
static func end_turn(logic) -> void:
	if not _sig_active(logic):
		return
	var st := _sig_store(logic)
	var dirty := []
	for k in ["ice_slow", "yunya", "dragon", "xuannv_bless"]:
		var d: Dictionary = st[k]
		for b in d.keys():
			var rec: Dictionary = d[b]
			var nv := int(rec.get("turns", 0)) - 1
			if nv <= 0:
				d.erase(b)
				if k in ["ice_slow", "dragon"] and not dirty.has(b):
					dirty.append(b)
			else:
				rec["turns"] = nv
	for b in dirty:
		_refresh_battler(b)


## #182 古代遗迹（2 件）：战后清 TP 前保留 50% 当前能量（上限 50）带入下一场
## P2-2 口径：同局内存跨场生效，存读档重开不改存档结构
static func save_ancient_tp(logic, b) -> void:
	if logic == null or not (b is XActor):
		return
	var actor := b as XActor
	if not SIGNATURES or not XTianqi.active(logic.state):
		if actor.has_meta(ANCIENT_TP_META):
			actor.remove_meta(ANCIENT_TP_META)
		return
	var cfg := _active_sig_cfg(actor, "ancient")
	if cfg.is_empty():
		if actor.has_meta(ANCIENT_TP_META):
			actor.remove_meta(ANCIENT_TP_META)
		return
	var pct := int(cfg.get("keep_tp_pct", 50))
	var cap := int(cfg.get("keep_tp_cap", 50))
	var kept := mini(cap, maxi(0, floori(maxf(0.0, float(actor.tp)) * float(pct) / 100.0)))
	actor.set_meta(ANCIENT_TP_META, kept)


## 战斗结束：清本场所有招牌套运行态（冰冷击杀层数战后清零等），保留一份 last_sig_stats 供消融／测试读取
static func finish(logic) -> void:
	if logic != null and logic.has_meta(SIG_META):
		last_sig_stats = (_sig_store(logic).stats as Dictionary).duplicate(true)
		logic.remove_meta(SIG_META)


# ---- 详情展示与玩家可见文案视图（XHelpCard._content／XGearInfo.details） ----

static func _init_sig_res() -> void:
	if _re_sig_pos != null:
		return
	_re_sig_pos = RegEx.create_from_string("(?i)<pos=.+ text=(.+) size=.+ color=.+ line=(?:true|false) align=[012]>")
	_re_sig_suit_line = RegEx.create_from_string("^(?:\\\\c\\[\\d+\\])?\\s*套装(?:[:：\\(（])")


## XGearInfo.details 展示用：返回某 2D 招牌套的档位说明列表 [{req, text, name}]；非招牌套或关开关返回 []
static func signature_gear_lines(suit_id: int) -> Array:
	if not signature_on():
		return []
	var sig := signature_of(suit_id)
	if sig.is_empty():
		return []
	var sname := str(sig.get("name", ""))
	var dmap: Dictionary = sig.get("desc", {})
	var reqs: Array[int] = []
	for rk in dmap:
		if str(rk).is_valid_int():
			reqs.append(int(rk))
	reqs.sort()
	var out := []
	for r in reqs:
		out.append({"req": r, "text": str(dmap.get(str(r), "")), "name": sname})
	return out


## 正式详情入口（XHelpCard._content，用于说明卡与装备页／物品页 detail_rows）：
## 对属于 2D 十二套招牌套的装备，剔除原版夸张旧套装备注行，替换为 D340 定稿简练招牌说明行；
## 同件其他词条／独立词缀行照留；西游档／关开关原样返回。
static func signature_note_view(obj: Dictionary, views := Callable()) -> Dictionary:
	if not signature_on() or obj.is_empty() or not (obj.has("wtypeId") or obj.has("atypeId")):
		return obj
	var eq = obj.get("equipment", {})
	var sids: Array[int] = []
	for v in (eq.get("suits", []) if eq is Dictionary else []):
		var iv := int(v)
		if is_signature_2d(iv) and not sids.has(iv):
			sids.append(iv)
	if sids.is_empty():
		return obj
	_init_sig_res()
	var own_lines := XTianqiSuitFixed._own_lines(obj, sids, views)
	var lines := []
	for line in str(obj.get("note", "")).split("\n"):
		if XTianqiSuitFixed._take_line(own_lines, line):
			var m := _re_sig_pos.search(line)
			if m != null and _re_sig_suit_line.search(m.get_string(1).strip_edges()) != null:
				continue
		lines.append(line)
	for sid in sids:
		var sig := signature_of(sid)
		var sname := str(sig.get("name", ""))
		for row in signature_gear_lines(sid):
			lines.append("<pos=APs text=\\c[3]套装：%s（%d件）%s size=18 color=rgba(255,255,255,1) line=false align=0>" % [sname, int(row.req), str(row.text)])
	var o := obj.duplicate()
	o["note"] = "\n".join(lines)
	return o
