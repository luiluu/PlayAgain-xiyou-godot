class_name XGearSpend
extends RefCounted
## 【cc·天启篇·未经审查】启封档「装备当材料」的共用判断（T854）：配方、事件按底子扣装备，七印熔／分解／献武器，词条吸取、异化分解／取核都问这里。
## - 锁定的、正绑着的本命、被异化吞器借用的，一律不当材料；只剩这些时扣不成，说一句原因。
## - 按底子扣时先扣没镶宝珠、没培养过的，同一类里照背包次序。
## 只认启封存档（XTianqi.active）。西游档照原版：按底子拿背包里第一件，不看锁定。

## 回退开关：false＝启封档也照原版
static var ENABLED := true


static func on(s) -> bool:
	return ENABLED and s is XState and XTianqi.active(s)


## 这件为什么不能当材料；能当返回 ""
static func kept(s, e) -> String:
	if not on(s) or not e is Dictionary:
		return ""
	if XTianqiJinran.is_benming(s, e):
		return "本命"
	if XAlienation.locked(e):
		return "锁定"
	return "借用" if XAlienation.reserved(s, e) else ""


## 镶了宝珠、升过级、吸取过词条或做过符文之语的：排在后面扣
static func invested(e: Dictionary) -> bool:
	if XSafeSell._grown(e, XSafeSell.template(e)) or not (e.get("runewords", []) as Array).is_empty():
		return true
	return not XAffixAbsorb.absorptions(e).is_empty() or (e.get("tianqi_affixes", []) as Array).any(func(a): return a is Dictionary and bool(a.get("absorbed", false)))


static func _of(s: XState, kind: String, base: int) -> Array:
	return s.gear.filter(func(e): return e.kind == kind and int(e.base) == base)


## 背包里这个底子能扣的，按扣的先后
static func usable(s: XState, kind: String, base: int) -> Array:
	var all := _of(s, kind, base).filter(func(e): return kept(s, e) == "")
	return all.filter(func(e): return not invested(e)) + all.filter(func(e): return invested(e))


## 能当材料的件数（西游档＝背包件数）
static func count(s: XState, kind: String, base: int) -> int:
	if not on(s):
		return s.gear_count(kind, base)
	return _of(s, kind, base).filter(func(e): return kept(s, e) == "").size()


## 要 need 件却不够、而背包里有留着不扣的：说明原因；否则 ""
static func hint(s: XState, kind: String, base: int, need: int) -> String:
	if not on(s) or count(s, kind, base) >= need:
		return ""
	return why_line(_of(s, kind, base).map(func(e): return kept(s, e)), str(XDB.rec("Weapons" if kind == "weapon" else "Armors", base).get("name", "")))


## 一批保留原因合成一句
static func why_line(whys: Array, name := "") -> String:
	var parts := PackedStringArray()
	for w in ["锁定", "本命", "借用"]:
		var n := whys.count(w)
		if n > 0:
			parts.append("%s %d 件" % [{"锁定": "锁定的", "本命": "本命", "借用": "被借用的"}[w], n])
	if parts.is_empty():
		return ""
	return "%s%s，不会当材料。%s" % ["「%s」有" % name if name != "" else "背包里有", "、".join(parts), "要用就先解锁。" if whys.has("锁定") else ""]


## 列表 list 从 from 往后还会不会扣这个底子的装备：会就返回最多一次扣几件，不会返回 0。
## 事件先查有没有、有几件，再扣再发奖；查的时候就只数能扣的，锁着的不够数就走事件自己的「数量不够」，不会白拿奖励
static func takes_later(list: Array, from: int, kind: String, base: int) -> int:
	var code := 127 if kind == "weapon" else 128
	var most := 0
	for i in range(maxi(0, from), list.size()):
		var c: Dictionary = list[i]
		if int(c.code) == code and int(c.parameters[0]) == base and int(c.parameters[1]) == 1:
			most = maxi(most, int(c.parameters[3]) if int(c.parameters[2]) == 0 else 1)
	return most


## 事件里查件数：后面要扣的只数能扣的，不够就提示；别的照数
static func event_count(s: XState, list: Array, from: int, kind: String, base: int) -> int:
	if not on(s):
		return s.gear_count(kind, base)
	var need := takes_later(list, from, kind, base)
	if need <= 0:
		return s.gear_count(kind, base)
	var line := hint(s, kind, base, need)
	if line != "":
		XToast.show_text(line)
	return count(s, kind, base)
