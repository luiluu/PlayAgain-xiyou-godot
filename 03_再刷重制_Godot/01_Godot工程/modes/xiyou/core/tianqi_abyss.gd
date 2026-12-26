class_name XTianqiAbyss
extends RefCounted
## T928 启封深渊装备覆盖层（表 tianqi_data/abyss_gear.json）：15 层未知存在的货架整张换成 40 级不朽；各深渊商人名单去掉没人能穿的
## 和停产的装备；怪的掉落行里这些死件换成同图货架的活件（概率照原行）；三张图名去掉多余的数字；武器防具记录按表改（博学者 40 级、
## 24／25 层 15 件传说升不朽、苍苍白骨改偏生存、写错的元素标签、特效说明，见 _gear_rec）。
## 只认启封存档：西游档 XDB.rec 走快路、route 原样返回，generated/ 的原表不动。

const PATH := "res://modes/xiyou/tianqi_data/abyss_gear.json"

const SECTION := {"Enemies": "drops", "Armors": "armors", "Weapons": "weapons", "MapInfos": "map_names"}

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


## 深渊商人路线：换货架、去死件，再加上货架写在这张图的表外武器（T931，开关关着没有）
static func route(map_id: int, r: Dictionary) -> Dictionary:
	if r.is_empty() or not on() or data().is_empty():
		return r
	var hit = _routes.get(map_id)
	if hit != null and is_same(hit[0], r) and hit[2] == XTianqiAbyssWeapons.ENABLED:
		return hit[1]
	var out := r.duplicate()
	var shelf = data().get("shelves", {}).get(str(map_id))
	if shelf is Array:
		out.pool = (shelf as Array).map(func(k): return {"db": "Weapons" if str(k).begins_with("weapon:") else "Armors", "id": int(str(k).get_slice(":", 1))})
	else:
		out.pool = (r.get("pool", []) as Array).filter(func(d): return not dead(str(d.db), int(d.id)))
	for id in XTianqiAbyssWeapons.shelf_ids(map_id):
		out.pool.append({"db": "Weapons", "id": id})
	var title := _map_name(map_id)
	if title != "":
		out.name = title
	_routes[map_id] = [r, out, XTianqiAbyssWeapons.ENABLED]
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
	if name == "Enemies" and not XTianqiAbyssWeapons.ENABLED:
		key += ":off"
	var hit = _recs.get(key)
	if hit != null and is_same(hit[0], src):
		return hit[1]
	var out: Dictionary
	match name:
		"Enemies": out = _enemy_rec(src, data().drops[str(id)])
		"Armors", "Weapons": out = _gear_rec(src, data()[SECTION[name]][str(id)])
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
				if XTianqiAbyssWeapons.source_off(str(a[0])):
					continue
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


## 装备记录：req_level／quality 改数（quality 连名字颜色 ici、dh 一起换成不朽那套）；note_remove／note_sub／note_add 同 skill_rework.json 的写法；
## desc＝整张卡面的特效行换成这几条（需求等级行留着）；traits 整组换；suits 改套装登记
const IMMORTAL := {"quality": "8", "ici": "9", "dh": "183"}


## 覆盖层给了再次释放标签的件（"armor:编号"／"weapon:编号"），XTianqiSkills.again_sources 用
static func again_keys() -> Array:
	var out := []
	for sec in ["armors", "weapons"]:
		for id in data().get(sec, {}):
			if str(data()[sec][id].get("note_add", "")).contains("AgainUse"):
				out.append("%s:%s" % [sec.trim_suffix("s"), id])
	return out


static func _gear_rec(src: Dictionary, row: Dictionary) -> Dictionary:
	var out := src.duplicate()
	var old := str(src.get("note", ""))
	var note := XTianqiSkills._note_edit(old, row)
	if row.has("req_level"):
		var lv := str(int(row.req_level))
		note = RegEx.create_from_string("<req_level:\\s*\\d+>").sub(note, "<req_level:%s>" % lv)
		note = RegEx.create_from_string("(text=等级需求:)\\d+").sub(note, "${1}%s" % lv)
	if row.has("quality"):
		for k in IMMORTAL:
			note = RegEx.create_from_string("<%s:\\s*\\d+>" % k).sub(note, "<%s:%s>" % [k, IMMORTAL[k]])
	if row.has("desc"):
		note = RegEx.create_from_string("<pos=APs text=(?!等级需求)[^>]*>\\n?").sub(note, "", true)
		for line in row.desc:
			note += "\n<pos=APs text=%s size=18 color=rgba(255,255,255,1) line=false align=0>" % str(line)
	note += str(row.get("note_add", ""))
	out.note = note
	out.meta = XTianqiSkills.parse_meta(note)
	out.yep = XTianqiSkills._merge_yep(src.get("yep", {}), XTianqiSkills.parse_yep(old), XTianqiSkills.parse_yep(note))
	if (out.yep as Dictionary).is_empty():
		out.erase("yep")
	if row.has("traits"):
		out.traits = (row.traits as Array).duplicate(true)
	if row.has("suits"):
		var eq: Dictionary = (src.get("equipment", {}) as Dictionary).duplicate()
		eq.suits = (row.suits as Array).duplicate()
		out.equipment = eq
	if row.has("description"):
		out.description = str(row.description)
	return out
