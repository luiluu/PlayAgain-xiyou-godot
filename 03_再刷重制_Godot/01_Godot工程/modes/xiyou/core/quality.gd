class_name XQuality
extends RefCounted
## 七档品质（正式西游 v0.15～v0.19 installUnifiedQualityRuntime）：只换名称、颜色与说明卡边框；
## 旧 0～15 档（备注 <quality:N>）的数值、掉落、排序先后都不变，排序仍按旧档细分（XGear.quality）。
## 旧档 → 七档：0粗糙/1普通→普通、2→优秀、3→精良、4→史诗、5神器/6传说/7传承→传说、
## 8不朽/9传家宝/10远古/11太古/13 Mod专属→不朽、12超·神器/14神话Mod/15混沌Mod→神话。
## 列表名字：有品质标记的按七档色，没有的照 ItemColor 按 <ici>（缺省 1 白）；战斗技能/物品列表原版白字，不走这里。

## ItemColor 改写后的 Window_Base.itemColor（1 为 textColor(0) 白）
const ICI_COLORS := {1: "ffffff", 2: "80ff80", 3: "39b9ff", 4: "8064f5", 5: "ff28ff", 6: "ff8000", 7: "ffff00",
	8: "b0b0b0", 9: "ffb100", 10: "8d0919", 11: "ab716e", 12: "a891c8", 13: "2c968c", 14: "fffa32", 15: "a873b9"}


## 天启篇（T112，D160）：低档稀有坐骑（XTianqiDrop.rare_gear 且是坐骑栏 etypeId 16）只在显示上提到与稀有度相称的品质，
## 数据里的旧档、属性、掉落、排序、词条都不动（逻辑一律用 grade／legacy，显示才用 show_*）。
## 光明独角兽、嘶风逐日驹（原版 1 级「普通」、只在剑道争锋巅峰首领身上 1/700、1/500）、白马·洪荒（1/10000）显示「不朽」，
## 依据：同系的嘶风逐日驹·洪荒 1/1000、嘶风逐日驹 1/1 都是不朽，全部装备里不朽档的掉率中位数约 1/500。
## `RARE_SHOW = false` 回到数据原品质（西游档本来就不走这里）。
static var RARE_SHOW := true
const MOUNT_ETYPE := 16
const RARE_SHOW_LEGACY := 8  # 旧档 8（不朽）→ 七档 5

## 转换器从正式版 installUnifiedQualityRuntime 导出；各处只通过本类取值。
static func config() -> Dictionary:
	return XDB.table("UnifiedQuality")


static func has_quality(item: Dictionary) -> bool:
	return item.get("meta", {}).has("quality")


## 旧档（Q.legacy：没有标记或不是数字时为 1）
static func legacy(item: Dictionary) -> int:
	var q := str(item.get("meta", {}).get("quality", "")).strip_edges()
	return maxi(0, int(q)) if q.is_valid_int() and int(q) >= 0 else 1


static func grade_of(q: int) -> int:
	var grades: Array = config().itemGrades
	return int(grades[q]) if q >= 0 and q < grades.size() else (6 if q >= 12 else 0)


static func grade(item: Dictionary) -> int:
	return grade_of(legacy(item))


## 显示用的旧档：天启篇的低档稀有坐骑提到不朽，其余等于 legacy
static func show_legacy(item: Dictionary) -> int:
	var q := legacy(item)
	return RARE_SHOW_LEGACY if rare_mount(item) and grade_of(q) < grade_of(RARE_SHOW_LEGACY) else q


## 显示用的七档（名称、颜色、边框都按它；掉落门槛、词条档、排序仍按 grade／legacy）
static func show_grade(item: Dictionary) -> int:
	return grade_of(show_legacy(item))


static func rare_mount(item: Dictionary) -> bool:
	if not RARE_SHOW or int(item.get("etypeId", 0)) != MOUNT_ETYPE or not XTianqiDrop.on():
		return false
	var kind := gear_kind(item)
	if kind != "armor":
		return false
	return XTianqiDrop.rare_gear(3, int(item.get("base", item.get("id", 0))))


static func grade_name(item: Dictionary) -> String:
	return str(config().names[show_grade(item)])


static func color_text(item: Dictionary) -> String:
	if XYunshang.is_robe(item):  # 云裳 normalcolor／namecolor 包装：15 件天衣用粉色
		return XYunshang.ROBE_COLOR
	return str(config().colors[show_grade(item)])


static func color(item: Dictionary) -> Color:
	return parse_rgba(color_text(item))


## v0.17 神话档星级：只给武器、防具（超·神器★、神话特效★★、混沌特效★★★）
static func stars(item: Dictionary, kind := "") -> String:
	if kind == "":
		kind = gear_kind(item)
	if kind != "weapon" and kind != "armor":
		return ""
	return str(config().get("starMarks", {}).get(str(legacy(item)), ""))


## 武器/防具判断：背包实例有 kind，数据库记录看 wtypeId/atypeId
static func gear_kind(item: Dictionary) -> String:
	if item.has("kind"):
		return str(item.kind)
	return "weapon" if item.has("wtypeId") else "armor" if item.has("atypeId") else ""


## 列表里画出的名字（Yanfly drawItemName 经 starScope：v0.18 起星级在名字前，item.name 不变）
static func list_name(item: Dictionary) -> String:
	return stars(item) + str(item.get("name", ""))


## 说明卡品质行：装备带标签，例如「神话（混沌特效）」「不朽（传家宝）」；v0.18 起不加星（星级在名字行前）；神武为防具类型 17
static func label(item: Dictionary, kind: String) -> String:
	var tags := []
	if kind == "weapon" or kind == "armor":
		var t = config().gearTags.get(str(legacy(item)))
		if t != null:
			tags.append(t)
		if kind == "armor" and int(item.get("etypeId", 0)) == 17:
			tags.append(XTianqiGear.type_name(17))  # 天启篇叫神器
	return grade_name(item) + ("（%s）" % "·".join(tags) if not tags.is_empty() else "")


## 说明卡边框：旧档 0～15 换成七档代表图
static func window_skin(q: int) -> int:
	return int(config().windows[grade_of(q)]) if q >= 0 and q <= 15 else q


## 列表名字色：启封新宝珠按五阶品质色（QUALITY[1..5]），其余有品质按七档，否则按 <ici>
static func list_color(item: Dictionary) -> Color:
	if XTianqiOrbs.on():
		var orb_col := XOrbs.orb_name_color(item)
		if orb_col.a > 0.0:
			return orb_col
	if has_quality(item):
		return color(item)
	var ici := str(item.get("meta", {}).get("ici", "1")).strip_edges()
	return Color(ICI_COLORS.get(int(ici) if ici.is_valid_int() else 1, "ffffff"))


static func parse_rgba(text: String) -> Color:
	var m := RegEx.create_from_string("rgba\\(\\s*(\\d+)\\s*,\\s*(\\d+)\\s*,\\s*(\\d+)\\s*,\\s*([\\d.]+)\\s*\\)").search(text)
	if m == null:
		return Color.WHITE
	return Color(float(m.get_string(1)) / 255, float(m.get_string(2)) / 255, float(m.get_string(3)) / 255, float(m.get_string(4)))


# ---- 角色品质单一查询层（T825，合并原 XActorBook／XChangeClothes 两份 ACTOR_GRADES；天启篇走 XTianqiActorQuality 守卫） ----

## installUnifiedQualityRuntime actorGrades：人物原生品质 → 七档（12 按 10 处理，未列出的为 0）
const ACTOR_GRADES := {0: 0, 1: 0, 2: 1, 3: 2, 4: 3, 5: 4, 6: 5, 7: 4, 8: 5, 9: 5, 10: 6, 12: 6}


## 角色原生 <Actorquality: N>（缺省或非整数为 0）
static func actor_raw(d: Dictionary) -> int:
	var q := str(d.get("meta", {}).get("Actorquality", "")).strip_edges()
	if not q.is_valid_float():
		return 0
	var f := float(q)
	return int(f) if f == floorf(f) else 0


## 原生数字 → 七档编号（0..6）
static func actor_legacy_grade_of(raw: int) -> int:
	if raw == 12:
		raw = 10
	return int(ACTOR_GRADES.get(raw, 0))


## 原生角色记录 → 七档编号（raw == 0 返回 -1，表示无品质标记）
static func actor_legacy_grade(d: Dictionary) -> int:
	var raw := actor_raw(d)
	if raw == 0:
		return -1
	return actor_legacy_grade_of(raw)


## 角色当前生效的七档品质编号（0..6；无品质为 -1）：
## 西游档读原 <Actorquality: N>；天启篇（XTianqiActorQuality.on）按 XTianqiSkills 名单档派生（弱史诗 3／强不朽 5／超神话 6）。
static func actor_grade(actor_or_id, s: XState = null, force := false) -> int:
	var id := 0
	var d := {}
	if actor_or_id is Dictionary:
		d = actor_or_id
		id = int(d.get("id", 0))
	elif actor_or_id is Object:
		id = int(actor_or_id.actor_id)
		d = XDB.rec("Actors", id)
	else:
		id = int(actor_or_id)
		d = XDB.rec("Actors", id)
	var legacy := actor_legacy_grade(d)
	return XTianqiActorQuality.grade_override(id, legacy, s, force)


static func actor_grade_name(actor_or_id, s: XState = null, force := false) -> String:
	var g := actor_grade(actor_or_id, s, force)
	return str(config().names[g]) if g >= 0 else "无"


static func actor_color(actor_or_id, s: XState = null, force := false) -> Color:
	var g := actor_grade(actor_or_id, s, force)
	return parse_rgba(str(config().colors[maxi(0, g)]))


static func actor_skin_color(actor_or_id, s: XState = null, force := false) -> Color:
	var g := actor_grade(actor_or_id, s, force)
	return XUiSkin.quality_color(clampi(g, 0, 6)) if g >= 0 else XUiSkin.TEXT
