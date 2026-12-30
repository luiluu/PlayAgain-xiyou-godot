class_name XTianqiAbyssSix
extends RefCounted
## 【cc·天启篇·未经审查】深渊六式的获取途径（T949，D542）。只管启封，西游档每个入口第一行就返回。
## 数据 tianqi_data/abyss_six.json：六招各挂 13、15、20、22、24、26 层的深渊未知存在。招式和被动的数值在 general_books.json（XTianqiGeneralBooks）。
## - 主动书：打赢那一层的未知存在每场掷一次，照招牌掉落递增、记在 flags.tianqi.drop.pity 的「abyss6:层号」（XTianqiDrop.roll_signature）。
##   队里有人学会、或背包和仓库里有这本，就不掷也不计数。
## - 强化、附带两本被动：人族首领「深渊秘传」页，和主动书同一层开页，只收人道意志碎片（XTianqiSect.ev54_extra_goods 接到 shelf）。
## - 18 本书的说明换成启封的（XDB.rec("Items") 接到 item_rec），原来写的是原版数值和积分价。

## 开关：false＝主动书不掉、被动不上架、书的说明回到原版（学会的照旧能用）
static var ENABLED := true

const PATH := "res://modes/xiyou/tianqi_data/abyss_six.json"
const SHELF_TAB := "abyss"

static var _data: Dictionary = {}
## 物品号 → [哪一招, "book"／"boost"／"attach"]
static var _by_item := {}
static var _recs := {}


static func data() -> Dictionary:
	if _data.is_empty():
		if XDataFile.missing(PATH):  # 发行包里没有
			return {}
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = d if d is Dictionary else {}
		_by_item = {}
		for art in _data.get("arts", []):
			for part in ["book", "boost", "attach"]:
				_by_item[int(art[part][0])] = [art, part]
	return _data


static func reload_table() -> void:
	_data = {}
	_by_item = {}
	_recs = {}


static func on(s = null) -> bool:
	return ENABLED and XTianqi.active(s if s != null else XState.current) and not data().is_empty()


# ---- 主动书掉落 ----

static func pity_key(art: Dictionary) -> String:
	return "abyss6:%d" % int(art.floor)


## 有人学会，或手里还有一本（背包和本档各个仓库都算，XTianqiFukongParts.owned；星级仓库只收装备和宠物，存不进书）
static func owned(s: XState, art: Dictionary) -> bool:
	if XTianqiFukongParts.owned(s, int(art.book[0])) > 0:
		return true
	return s.actors.values().any(func(a): return a.skill_ids.has(int(art.book[1])))


static func chance(half: float, famine := 1.0) -> float:
	var d: Dictionary = data().get("drop", {})
	return clampf(float(d.get("base", 0.0)) * half * famine, 0.0, float(d.get("cap", 0.0)))


## 打赢这一场给不给主动书（XTianqiDrop.battle_troop_drops 调，一场一次）。认地图也认敌群
static func drops(s: XState, troop_id: int, half: float, famine := 1.0) -> Array:
	if not on(s):
		return []
	var out := []
	for art in data().arts:
		if int(art.map) != int(s.map_id) or not (art.troops as Array).any(func(t): return int(t) == troop_id) or owned(s, art):
			continue
		if XTianqiDrop.roll_signature(s, pity_key(art), chance(half, famine), true):
			out.append({"kind": 1, "id": int(art.book[0]), "tq_troop": true, "sig": pity_key(art)})
	return out


## 图鉴、地图预览：这只未知存在身上的主动书 [{kind, id, chance, fails}]
static func preview_rows(s: XState, enemy_id: int) -> Array:
	if not on(s):
		return []
	var out := []
	for art in data().arts:
		if not owned(s, art) and _has_enemy(art, enemy_id):
			out.append({"kind": 1, "id": int(art.book[0]), "chance": chance(XTianqiDrop.half_mult(s)), "fails": XTianqiDrop.signature_fails(s, pity_key(art))})
	return out


static func _has_enemy(art: Dictionary, enemy_id: int) -> bool:
	return (art.troops as Array).any(func(t): return XDB.rec("Troops", int(t)).get("members", []).any(func(m): return int(m.enemyId) == enemy_id))


# ---- 人族首领「深渊秘传」 ----

## 最早开页的层
static func first_floor() -> int:
	return int(data().arts[0].floor) if not data().is_empty() else 0


## 货单 [[0, 物品号, 0, 0], …]：到了哪层就有哪几招的两本
static func shelf(s, tab: String, top_floor: int) -> Array:
	if tab != SHELF_TAB or not on(s):
		return []
	var out := []
	for art in data().arts:
		if top_floor >= int(art.floor):
			out.append([0, int(art.boost[0]), 0, 0])
			out.append([0, int(art.attach[0]), 0, 0])
	return out


# ---- 书的说明 ----

static func touches_item(id: int) -> bool:
	if not on():
		return false
	return _by_item.has(id)


static func item_rec(id: int, src: Dictionary) -> Dictionary:
	if not touches_item(id):
		return src
	var hit = _recs.get(id)
	if hit != null and is_same(hit[0], src):
		return hit[1]
	var art: Dictionary = _by_item[id][0]
	var part: String = _by_item[id][1]
	var out := src.duplicate(true)
	out.price = 0
	var move := str(XDB.rec("Skills", int(art.book[1])).get("name", ""))
	var lines := ["<quality:5>", "<ici:5>"]
	var help := []  # 说明卡从上到下的次序
	if part == "book":
		out.description = "第 %d 层深渊【未知存在】掉落；学会或持有后不再掉落。" % int(art.floor)
		help = ["用法：使用后学会玄技「%s」" % move, "获得：第 %d 层深渊【未知存在】掉落，学会或持有后不再掉落" % int(art.floor)]
	else:
		var price := int(data().price[part])
		lines.append("<item %d Buy Price: %d>" % [int(data().price.item), price])
		out["_tq_price_ver"] = "abyss6_%d" % price
		var scope := ("追加段与招式增伤仅对「%s」生效，未习得该技能也可先修" if part == "boost" else "仅对「%s」生效，未习得该技能也可先修") % move
		out.description = "占 1 个秘籍格；%s。" % scope
		help = ["用法：使用后学会被动「%s」，占 1 个秘籍格" % str(XDB.rec("Skills", int(art[part][1])).get("name", "")), "适用：" + scope,
			"获得：人族首领「深渊秘传」（第 %d 层起）" % int(art.floor)]
	out["_tq_note_says_all"] = true
	help.reverse()  # 说明卡把同一位置的 <pos> 行倒着排，后写的在上面
	lines.append_array(help.map(_line))
	out.note = "\n".join(lines)
	out.meta = XTianqiSkills.parse_meta(out.note)
	_recs[id] = [src, out]
	return out


static func _line(text: String) -> String:
	return "<pos=APs text=\\c[1]%s size=18 color=rgba(255,255,255,1) line=false align=0>" % text
