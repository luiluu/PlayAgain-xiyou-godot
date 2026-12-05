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
##   combat／empty 套总额不变，drop_money 33 套按 D308 压线且表内直出不落档。混合套（含 1 件档与 ≥2 件档：101 哥布林脚趾、143 xx套装）仍留 XEquipSuits。
## - 与 2A（XTianqiSuits.ENABLED）及 2B/2C（XTianqiSuits.TEMPLATE）完全解耦，不碰 suit_template.json。
## - 只对天启篇存档生效（XTianqi.active）；西游档、ENABLED=false 恒透传回原样。
## 入口：XEquipSuits._active_now（strip_single）、XEquipSuits.reward（merge_value）、
##       XActor（merge_ids／merge_value／param_rate）、XTianqiLedger（bucket_of／nine_off／param_cap／actor_element_rate）、
##       XTianqiDrop.sources_of（active）、XTianqiMoney.income_bonus（merge_value）、XGearInfo.details（is_fixed_suit／fixed_header／fixed_bonuses）。

## 回退开关（O-709，T672）：false＝天启篇单件套退回 XEquipSuits 套装系统（回到 2E 之前）
static var ENABLED := true

const TABLE_DATA := "res://modes/xiyou/tianqi_data/suit_single_fixed.json"
const LABEL_HEADER := "固有特效："
const LABEL_DROP_SRC := "固有特效"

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
