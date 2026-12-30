class_name XTianqiWeaponAbsorb
extends RefCounted
## 【cc·天启篇·未经审查】启封全武器词条吸取（T772；设计稿《天启篇_专武撤除与替代武器_v0.2》5.2 节，D339）。
## - 目标：背包里或队员身上的传说／不朽／神话武器，带天启篇随机词条（tianqi_affixes，七印武器是 qiyin.affixes）。次数 1／2／3（affix_table.json qualities.absorb）。
## - 材料：背包里没穿、没锁、没被占用、不是目标自己的武器或副手；吸一条，材料整件消失，再花精魂。
## - 只换随机词条数组里的一条，原样带着阶、成色、变体，加记 absorbed: true；固有词条、七印印记、异化槽、宝珠、强化都不碰。
## - 换过的条数到上限后不能再动没换过的条，换过的条可以一直拿新材料覆写。
## - 不能越阶（材料词条的阶 ≤ 目标的阶）、不能和其余条同名、换完不能超这个品质的每件层上限。
## - 原版神话／Mod 特效不在随机词条数组里，天生选不到；不写原版 _codexAbsorbed29。
## 重铸那边（XTianqiReforge）默认跳过 absorbed 的条。界面在异化工坊「武器词条吸取」一节。只认天启篇存档。
## 先全部查完再扣：材料扣不掉就什么都不动，不吞装备和精魂。

## 开关：false＝没有吸取（已经吸好的词条照旧生效）
static var ENABLED := true

const T := preload("res://modes/xiyou/core/tianqi_affix_table.gd")


static func on(s: XState = null) -> bool:
	return ENABLED and XTianqiAffixRoll.on(s)


## 装备的随机词条数组（引用，没有＝空数组）：七印装备是 qiyin.affixes，其余是 tianqi_affixes
static func entries(item: Dictionary) -> Array:
	var q = item.get("qiyin", null)
	var l = q.get("affixes", null) if q is Dictionary else item.get("tianqi_affixes", null)
	return l if l is Array else []


static func entry_tier(e: Dictionary) -> int:
	return int(e.get("tier", XTianqiAffixBattle.DEFAULT_TIER))


## 目标的阶：七印装备都是四阶，其余看等级需求
static func tier_of(item: Dictionary) -> int:
	return XTianqiAffixBattle.DEFAULT_TIER if item.get("qiyin", null) is Dictionary else XTianqiAffixRoll.tier_of(item)


static func cap(item: Dictionary) -> int:
	return T.absorb_count(XTianqiAffixRoll.quality_key(item)) if str(item.get("kind", "")) == "weapon" else 0


static func used(item: Dictionary) -> int:
	return entries(item).filter(func(e): return bool(e.get("absorbed", false))).size()


static func _worn_by_member(s: XState, item: Dictionary) -> bool:
	return s.members().any(func(a): return a.raw_equip_list().any(func(x): return is_same(x, item)))


static func is_target(s: XState, item: Dictionary) -> bool:
	return cap(item) > 0 and not entries(item).is_empty() and (XAlienation._has(s.gear, item) or _worn_by_member(s, item))


## 能吸的武器：身上的在前（队伍顺序），再背包
static func targets(s: XState) -> Array:
	var out := []
	for a in s.members():
		for e in a.raw_equip_list():
			if is_target(s, e) and not XAlienation._has(out, e):
				out.append(e)
	for e in s.gear:
		if is_target(s, e) and not XAlienation._has(out, e):
			out.append(e)
	return out


static func is_material(s: XState, target: Dictionary, item: Dictionary) -> bool:
	return not is_same(item, target) and XAlienation._has(s.gear, item) and not XAlienation.locked(item) and not XAlienation.bound(s, item) and XGearSpend.kept(s, item) == "" \
		and XTianqiAffixRoll.slot_key(item) in ["weapon", "offhand"] and not entries(item).is_empty()


static func materials(s: XState, target: Dictionary) -> Array:
	return XAlienation.owned(s).filter(func(e): return is_material(s, target, e))


## 目标第 slot 条现在能不能动；能＝""
static func slot_error(target: Dictionary, slot: int) -> String:
	var list := entries(target)
	if slot < 0 or slot >= list.size():
		return "没有这条词条"
	if not bool(list[slot].get("absorbed", false)) and used(target) >= cap(target):
		return "这件的吸取次数用完了，只能覆盖已吸取的词条"
	return ""


## 材料第 idx 条能不能换到目标第 slot 条；能＝""（不看精魂）
static func error_of(s: XState, target: Dictionary, slot: int, material: Dictionary, idx: int) -> String:
	if not on(s):
		return "不可吸取"
	if not is_target(s, target):
		return "只有传说以上、带词条的武器能吸取"
	var err := slot_error(target, slot)
	if err != "":
		return err
	if XGearSpend.kept(s, material) in ["本命", "放不下"]:
		return XGearSpend.refuse(s, material)
	if not is_material(s, target, material):
		return "材料要背包里未装备、未锁定的武器或副手"
	var theirs := entries(material)
	if idx < 0 or idx >= theirs.size():
		return "材料无此词条"
	var e: Dictionary = theirs[idx]
	var key := str(e.get("key", ""))
	if T.is_action_rare(key):
		return "「再动」「战技回响」「魔法回响」不可吸取"
	var layer := str(T.affix(key).get("layer", ""))
	if layer == "":
		return "材料无此词条"
	if entry_tier(e) > tier_of(target):
		return "这条词条的阶比目标武器高"
	var q := XTianqiAffixRoll.quality_key(target)
	if not T.quality_layers(q).has(layer):
		return "目标品质不足，不可承载此阶词条"
	var same := 1 if (layer == "legendary" and XTianqiWeakAffix.item_key(target) != "") else 0  # T958：弱者专属占 1 格传说词条名额
	var list := entries(target)
	for i in list.size():
		if i == slot:
			continue
		if str(list[i].get("key", "")) == key:
			return "目标武器已有同名词条"
		if str(T.affix(str(list[i].get("key", ""))).get("layer", "")) == layer:
			same += 1
	var lim := T.per_item_max(layer, q)
	if lim >= 0 and same + 1 > lim:
		return "目标武器此层词条已达上限"
	return ""


## 吸这条要多少精魂（草案，没核）：这条阶的重铸起步价（不随重铸次数涨）× 层倍数
static func price_of(s: XState, entry: Dictionary) -> int:
	var mult := float(T.data().get("absorb_cost", {}).get(str(T.affix(str(entry.get("key", ""))).get("layer", "")), 1))
	if XTianqiMoney.reforge_on(s):
		return XTianqiMoney.price(s, XTianqiMoney._line_units(entry_tier(entry)) * mult)
	return roundi(XTianqiReforge.cost({"tier": entry_tier(entry)}) * mult)


## 吸取。返回 {ok: 新的那条} 或 {error}
static func absorb(s: XState, target: Dictionary, slot: int, material: Dictionary, idx: int) -> Dictionary:
	var err := error_of(s, target, slot, material, idx)
	if err != "":
		return {"error": err}
	var e: Dictionary = (entries(material)[idx] as Dictionary).duplicate(true)
	var price := price_of(s, e)
	if int(s.gold) < price:
		return {"error": "%s不足（需 %d）" % [str(XDB.system().get("currencyUnit", "精魂")), price]}
	if not XGearSpend.take(s, [material]) or XAlienation._has(s.gear, material):
		return {"error": "材料消耗失败"}
	s.gain_gold(-price)
	e["tier"] = entry_tier(e)
	e["absorbed"] = true
	if target.get("qiyin", null) is Dictionary:
		target.qiyin.affixes[slot] = e
		XTianqiQiyinEquip.describe(target)
	else:
		var list: Array = entries(target).duplicate(true)
		list[slot] = e
		XTianqiAffixRoll.set_affixes(target, list)
	for a in s.members():
		a.refresh_passive()
	return {"ok": e}
