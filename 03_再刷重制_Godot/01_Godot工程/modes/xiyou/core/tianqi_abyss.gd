class_name XTianqiAbyss
extends RefCounted
## T928 启封深渊装备覆盖层（表 tianqi_data/abyss_gear.json）：15 层未知存在的货架整张换成 40 级不朽；各深渊商人名单去掉没人能穿的
## 和停产的装备；怪的掉落行里这些死件换成同图货架的活件（概率照原行）；博学者需求等级改 40；三张图名去掉多余的数字。
## 只认启封存档：西游档 XDB.rec 走快路、route 原样返回，generated/ 的原表不动。

const PATH := "res://modes/xiyou/tianqi_data/abyss_gear.json"

const SECTION := {"Enemies": "drops", "Armors": "armors", "MapInfos": "map_names"}

static var _data: Dictionary = {}
static var _dead := {}
## "表:编号" → 改好的记录；键里带原记录，原记录换了（重读表）就重做
static var _recs := {}
static var _routes := {}


static func data() -> Dictionary:
	if _data.is_empty():
		if XDataFile.missing(PATH):
			return {}
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = parsed if parsed is Dictionary else {}
		for k in _data.get("remove", []):
			_dead[str(k)] = true
	return _data


static func on() -> bool:
	return XTianqi.active(XState.current)


static func _key(db: String, id: int) -> String:
	return "%s:%d" % ["weapon" if db == "Weapons" else "armor", id]


## 没人能穿或停产的（"weapon:编号"／"armor:编号"）
static func dead(db: String, id: int) -> bool:
	return not data().is_empty() and _dead.has(_key(db, id))


## 深渊商人路线：换货架、去死件
static func route(map_id: int, r: Dictionary) -> Dictionary:
	if r.is_empty() or not on() or data().is_empty():
		return r
	var hit = _routes.get(map_id)
	if hit != null and is_same(hit[0], r):
		return hit[1]
	var out := r.duplicate()
	var shelf = data().get("shelves", {}).get(str(map_id))
	if shelf is Array:
		out.pool = (shelf as Array).map(func(k): return {"db": "Weapons" if str(k).begins_with("weapon:") else "Armors", "id": int(str(k).get_slice(":", 1))})
	else:
		out.pool = (r.get("pool", []) as Array).filter(func(d): return not dead(str(d.db), int(d.id)))
	var title := _map_name(map_id)
	if title != "":
		out.name = title
	_routes[map_id] = [r, out]
	return out


static func touches(name: String, id: int) -> bool:
	if not on():
		return false
	return data().get(SECTION[name], {}).has(str(id))


static func _map_name(map_id: int) -> String:
	return str(data().get("map_names", {}).get(str(map_id), ""))


## XDB.map 载入时改显示名（换档会清地图缓存重读，见 XTextFix.sync_mode）
static func patch_map(map_id: int, map) -> void:
	if on() and map is Dictionary and _map_name(map_id) != "":
		map.displayName = _map_name(map_id)


static func rec(name: String, id: int, src: Dictionary) -> Dictionary:
	var key := "%s:%d" % [name, id]
	var hit = _recs.get(key)
	if hit != null and is_same(hit[0], src):
		return hit[1]
	var out: Dictionary
	match name:
		"Enemies": out = _enemy_rec(src, data().drops[str(id)])
		"Armors": out = _armor_rec(src, data().armors[str(id)])
		_:
			out = src.duplicate()
			out.name = _map_name(id)
	_recs[key] = [src, out]
	return out


## 直接扫敌人原表的地方（掉落池、最高掉率）用：有改写的给改写后的记录
static func enemy(e: Dictionary) -> Dictionary:
	var id := int(e.get("id", 0))
	return rec("Enemies", id, e) if touches("Enemies", id) else e


## 深渊死件都写在备注 <Enemy Drops> 里（dropItems 里没有，见专项）
static func _enemy_rec(src: Dictionary, row: Dictionary) -> Dictionary:
	var out := src.duplicate()
	var swap: Dictionary = row.get("swap", {})
	var lines := []
	var inside := false
	for line in str(src.get("note", "")).split("\n"):
		var t := str(line).strip_edges().to_lower()
		if t == "<enemy drops>":
			inside = true
		elif t == "</enemy drops>":
			for a in row.get("add", []):
				lines.append(_drop_line(str(a[0]), str(a[1])))
			inside = false
		elif inside and t.contains(":"):
			var head := t.get_slice(":", 0).split(" ", false)
			var k := ":".join(head)
			if swap.has(k):
				if str(swap[k]) != "":
					lines.append(_drop_line(str(swap[k]), t.get_slice(":", 1).strip_edges().trim_suffix("%")))
				continue
		lines.append(line)
	out.note = "\n".join(lines)
	return out


static func _drop_line(k: String, pct: String) -> String:
	return "%s %s: %s%%" % [k.get_slice(":", 0).capitalize(), k.get_slice(":", 1), pct]


static func _armor_rec(src: Dictionary, row: Dictionary) -> Dictionary:
	var out := src.duplicate()
	if row.has("req_level"):
		var lv := str(int(row.req_level))
		out.note = RegEx.create_from_string("<req_level:\\s*\\d+>").sub(str(src.note), "<req_level:%s>" % lv)
		out.note = RegEx.create_from_string("(text=等级需求:)\\d+").sub(str(out.note), "${1}%s" % lv)
		var meta: Dictionary = src.get("meta", {}).duplicate()
		meta["req_level"] = lv
		for k in meta:
			if str(k).ends_with("text=等级需求"):
				meta[k] = RegEx.create_from_string("^\\d+").sub(str(meta[k]), lv)
		out.meta = meta
	return out
