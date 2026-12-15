class_name XEquipSuits
extends RefCounted
## GT_EquipSuitCore 的累计件数门槛：满足的每个档位都同时生效，不把套装状态写进存档。
static func counts(a: XActor) -> Dictionary:
	var out := {}
	for e in a.equip_list():
		for id in e.get("equipment",{}).get("suits",[]):out[int(id)] = int(out.get(int(id),0)) + 1
	return out

static func active(a: XActor) -> Array:
	if XActor.READ_MEMO and XActor._read_depth > 0:  # 只读窗口缓存（O-348）：窗口里同一名角色生效的套装只算一次
		var m := a._read_memo()
		var key := "su1" if a._cat_bare else "su0"
		if m.has(key):
			if XActor.READ_VERIFY:
				a._read_verify("suits", m[key], _active_now(a))
			return (m[key] as Array).duplicate()
		var gen := XActor._read_gen
		var fresh := _active_now(a)
		if gen == XActor._read_gen:
			m[key] = fresh
			return fresh.duplicate()
		return fresh
	return _active_now(a)

static func _active_now(a: XActor) -> Array:
	var out := []
	var defs: Array = XDB.table("EquipSuits")
	var pieces := XTianqiSuitFixed.strip_single(a, XTianqiSuits.filter_suits(a, counts(a)))  # 天启篇一人最多两套（T513）＋单件套拆归固词（T672），西游档原样
	for id in pieces:
		out.append_array(suit_bonuses(a, id, int(pieces[id]), defs))
	return out

## 一套在 n 件时生效的档位（_active_now 与 XTianqiSuitFixed 拆前顺序复原共用）
static func suit_bonuses(a: XActor, id: int, n: int, defs: Array) -> Array:
	var out := []
	var def = defs[id] if id > 0 and id < defs.size() else (XDB.rec("EquipSuits", id) if id >= defs.size() else null)  # 表外套装（T800 圣诞老人套装 351，XXmasRecords 按档过滤）
	if def == null or (def is Dictionary and def.is_empty()):return out
	for b in XTianqiSuits.bonuses_of(a, id, n, def.bonuses):  # 天启篇原版套装模板（T515，西游档原样）
		if n >= int(b.requirePieces):out.append(b)
	return out

static func value(a: XActor, group: String, id: int, rate: bool) -> float:
	var result := 1.0 if rate else 0.0
	for b in active(a):
		var n := float(b[group + ("Rate" if rate else "Plus")][id])
		result = result * n if rate else result + n
	return result

static func ids(a: XActor, key: String) -> Array:
	var out := []
	for b in active(a):
		for id in b.get(key,[]):
			if not out.has(int(id)):out.append(int(id))
	return out

static func reward(members: Array, base: float, id: int) -> float:
	var plus := 0.0
	var rate := 1.0
	for a in members:
		plus += XTianqiSuitFixed.merge_value(a, "bResult", id, false, value(a,"bResult",id,false)) / 100
		rate *= XTianqiSuitFixed.merge_value(a, "bResult", id, true, value(a,"bResult",id,true))
	var result := base * (1+plus) * rate
	return result if id == 2 else floorf(result)
