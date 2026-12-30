class_name XGearSpend
extends RefCounted
## 【cc·天启篇·未经审查】启封档「装备当材料」的共用判断（T854）：配方、事件按底子扣装备，七印熔／分解／献武器，词条吸取、异化分解／取核都问这里。
## - 锁定的、正绑着的本命、被异化吞器借用的，一律不当材料；只剩这些时扣不成，说一句原因。
## - 扣掉的装备走 take：镶着的宝珠一律退回背包；背包放不下这些宝珠的，这件也不能扣（和铁匠升阶同一套，room_for／give_back）。
## - 按底子扣时分三档：没镶没培养的 → 只镶了宝珠的（宝珠会退回来）→ 培养过的（强化、词条重铸等，扣了回不来）；同一档里照背包次序。
## 只认启封存档（XTianqi.active）。西游档照原版：按底子拿背包里第一件，不看锁定。

## 回退开关：false＝启封档也照原版
static var ENABLED := true
## T988：净印、遗物（含残缺版）只发一次，不当材料、不卖、不存星级仓库和方桌仓库。false＝不拦
static var KEEP_REWARD := true
## T958 P2-1：交互确认后临时放行带弱者专属装备的自动扣料（经 run_with_exclusive 设／清；默认 false，未经确认绝不默默扣掉带专属件）
static var _exclusive_confirmed := false


static func on(s) -> bool:
	return ENABLED and s is XState and XTianqi.active(s)


## 这件在启封档里是否带弱者专属词条（西游档恒 false）
static func is_exclusive(s, e) -> bool:
	return on(s) and e is Dictionary and XTianqiWeakAffix.item_key(e) != ""


## 在玩家明确确认消耗带专属装备后，临时放行当次自动扣料
static func run_with_exclusive(fn: Callable):
	var prev := _exclusive_confirmed
	_exclusive_confirmed = true
	var res = fn.call()
	_exclusive_confirmed = prev
	return res


## 这件是任务发的净印、遗物（只在启封档认）：丢了不会补发。当材料走 kept，喂法宝、出售、星级仓库、方桌仓库各自问这里
static func is_reward(s, e) -> bool:
	return KEEP_REWARD and on(s) and not XTianqiRewards.tag(e).is_empty()


## 这件为什么不能当材料；能当返回 ""
static func kept(s, e) -> String:
	if not on(s) or not e is Dictionary:
		return ""
	if is_reward(s, e):
		return "任务奖励"
	if XTianqiJinran.is_benming(s, e):
		return "本命"
	if XAlienation.locked(e):
		return "锁定"
	if XAlienation.reserved(s, e):
		return "借用"
	return "" if room_for(s, gems_of(e)) else "放不下"


## 这一件不能当材料的说明；能当返回 ""
static func refuse(s, e) -> String:
	return {"": "", "任务奖励": "任务奖励不能当材料", "本命": "本命法宝不能当材料", "锁定": "已锁定，先解锁", "借用": "已被异化装备借用", "放不下": "背包放不下上面的宝珠"}[kept(s, e)]


# ---- 宝珠退回（铁匠升阶也用） ----

## 镶着的宝珠 {物品号: 颗数}；add 里已有的一起加上
static func gems_of(e: Dictionary, add := {}) -> Dictionary:
	var out: Dictionary = add.duplicate()
	for i in (e.get("augmentSlotItems", []) as Array).size():
		var id := int(XOrbs.gem_in_slot(e, i).get("id", 0))
		if id > 0:
			out[id] = int(out.get(id, 0)) + 1
	return out


static func room_for(s: XState, gems: Dictionary) -> bool:
	return gems.keys().all(func(id): return not s.item_gain_blocked(id) and XOrbs.free_space(s, id) >= int(gems[id]))


## 退回背包，返回颗数
static func give_back(s: XState, gems: Dictionary) -> int:
	var n := 0
	for id in gems:
		s.gain_item(id, int(gems[id]))
		n += int(gems[id])
	return n


## 扣掉装备的唯一入口：启封先看能不能扣、宝珠放不放得下，再拿掉装备、退宝珠；一件不能扣就全不动，返回 false。
## 西游档＝逐件 lose_gear，宝珠随装备消失（原版）。quiet：不弹退宝珠的提示
static func take(s: XState, items: Array, record := true, quiet := false) -> bool:
	if not on(s):
		var ok := true
		for e in items:
			ok = s.lose_gear(e, record) and ok
		return ok
	var gems := {}
	for e in items:
		if kept(s, e) != "" or not s.gear.any(func(g): return is_same(g, e)):
			return false
		gems = gems_of(e, gems)
	if not room_for(s, gems):
		return false
	for e in items:
		s.lose_gear(e, record)
	var n := give_back(s, gems)
	if n > 0 and not quiet:
		XToast.show_text("拆下 %d 颗宝珠，放回背包了。" % n)
	return true


## 扣的先后：0 没镶没培养；1 只镶了宝珠；2 培养过；3 带弱者专属（T958 P2-1：永远先扣普通件）
static func tier(e: Dictionary) -> int:
	if XTianqiWeakAffix.item_key(e) != "":
		return 3
	if invested(e):
		return 2
	return 0 if gems_of(e).is_empty() else 1


## 培养过（镶宝珠不算）：升过级、强化过、异化过、重铸过词条、吸取过词条、做过符文之语
static func invested(e: Dictionary) -> bool:
	var bare := e.duplicate()
	bare.erase("augmentSlotItems")
	if XSafeSell._grown(bare, XSafeSell.template(e)) or not (e.get("runewords", []) as Array).is_empty() or int(e.get("tq_reforges", 0)) > 0:
		return true
	return not XAffixAbsorb.absorptions(e).is_empty() or (e.get("tianqi_affixes", []) as Array).any(func(a): return a is Dictionary and bool(a.get("absorbed", false)))


static func _of(s: XState, kind: String, base: int) -> Array:
	return s.gear.filter(func(e): return e.kind == kind and int(e.base) == base)


## 背包里这个底子能扣的，按扣的先后（先耗尽全部普通件 0→1→2，最后才轮到带弱者专属 3）。
## include_exclusive＝false 时不纳入带弱者专属件（未经玩家确认的自动扣料绝不默默扣掉带专属件）。
static func usable(s: XState, kind: String, base: int, include_exclusive := true) -> Array:
	var all := _of(s, kind, base).filter(func(e): return kept(s, e) == "")
	var out := []
	var gems := {}
	var tiers := [[], [], [], []]
	for e in all:
		tiers[tier(e)].append(e)
	var ordered: Array = tiers[0] + tiers[1] + tiers[2]
	if include_exclusive:
		ordered.append_array(tiers[3])
	for e in ordered:
		var next := gems_of(e, gems)
		if room_for(s, next):
			gems = next
			out.append(e)
	return out


## 能当材料的件数（西游档＝背包件数）
static func count(s: XState, kind: String, base: int, include_exclusive := true) -> int:
	if not on(s):
		return s.gear_count(kind, base)
	return usable(s, kind, base, include_exclusive).size()


## 按底子扣 need 件时，实际会动到哪几件带弱者专属的装备（普通件够扣则返回 []）
static func exclusive_in_take(s: XState, kind: String, base: int, need: int) -> Array:
	if not on(s) or need <= 0:
		return []
	return usable(s, kind, base, true).slice(0, need).filter(func(e): return is_exclusive(s, e))


## 制作配方 r 共 times 次时，实际会动到哪几件带弱者专属的装备（普通件够扣则返回 []）
static func exclusive_in_recipe(s: XState, r: Dictionary, times := 1) -> Array:
	if not on(s) or r.is_empty() or XGrowthForge.is_forge_recipe(int(r.id)):
		return []
	var out := []
	var mul := maxi(1, times)
	for m in r.get("materials", []):
		var t := str(m.get("type", ""))
		if t in ["weapon", "armor"]:
			out.append_array(exclusive_in_take(s, t, int(m.id), int(m.amount) * mul))
	return out


## 消耗带专属装备的确认弹窗文案
static func exclusive_confirm_body(s: XState, items: Array) -> String:
	var lines := PackedStringArray(["普通材料不足，本次将消耗带专属词条的装备："])
	for e in items:
		var wt := XTianqiWeakCard.short_tag(e, s)
		lines.append("・%s%s" % [str(e.get("name", "")), " · " + wt if wt != "" else ""])
	lines.append("消耗后不可恢复，确定继续？")
	return "\n".join(lines)


## 配方要的几种装备一起扣时，宝珠放不放得下（每种单看都够、合起来放不下的情形）
static func fits(s: XState, materials: Array) -> bool:
	if not on(s):
		return true
	var gems := {}
	for m in materials:
		if str(m.type) in ["weapon", "armor"]:
			for e in usable(s, str(m.type), int(m.id)).slice(0, int(m.amount)):
				gems = gems_of(e, gems)
	return room_for(s, gems)


## 要 need 件却不够、而背包里有留着不扣的：说明原因；否则 ""
static func hint(s: XState, kind: String, base: int, need: int, include_exclusive := true) -> String:
	if not on(s) or count(s, kind, base, include_exclusive) >= need:
		return ""
	var ok := usable(s, kind, base, include_exclusive)
	var skipped := _of(s, kind, base).filter(func(e): return not ok.any(func(x): return is_same(x, e)))
	var whys := skipped.map(func(e):
		var k := kept(s, e)
		if k != "":
			return k
		if not include_exclusive and is_exclusive(s, e):
			return "专属"
		return "放不下")
	return why_line(whys, str(XDB.rec("Weapons" if kind == "weapon" else "Armors", base).get("name", "")))


## 一批保留原因合成一句
static func why_line(whys: Array, name := "") -> String:
	var parts := PackedStringArray()
	for w in ["任务奖励", "锁定", "本命", "借用", "专属", "放不下"]:
		var n := whys.count(w)
		if n > 0:
			parts.append("%s %d 件" % [{"任务奖励": "任务奖励", "锁定": "锁定的", "本命": "本命", "借用": "被借用的", "专属": "带专属词条的", "放不下": "上面宝珠放不下的"}[w], n])
	if parts.is_empty():
		return ""
	var tip := ""
	if whys.has("锁定") and whys.has("放不下"):
		tip = "请先解锁，并给宝珠腾出背包位置。"
	elif whys.has("锁定"):
		tip = "要用就先解锁。"
	elif whys.has("专属"):
		tip = "未确认不会自动消耗。"
	elif whys.has("放不下"):
		tip = "先给宝珠腾出位置。"
	return "%s%s，不会当材料。%s" % ["「%s」有" % name if name != "" else "背包里有", "、".join(parts), tip]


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
