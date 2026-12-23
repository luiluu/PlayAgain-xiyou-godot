class_name XTianqiReforge
extends RefCounted
## 【cc·天启篇·未经审查】天启篇装备重铸（cc 草案；词条稿 v0.3 第 8.3 节只定了约束：走同一套门槛和栏位分组、不改槽数、
## 能不能重铸出「极」和稀有词条单独定）。表 tianqi_data/reforge.json（draft）。
## - 选背包里（没穿、没锁）一件带天启篇词条的装备，选其中一条：在同一层、这件能出的词条里重抽（不含这件已有的别的词条），成色重新掷。
## - 阶不变（法宝光环的阶照旧随养成），槽数不变；allow_perfect＝能不能出极（草案：能），allow_rare＝能不能抽到连击、再动（草案：不能）。
## - 花金钱：按这条的阶 1000／3000／6000／10000。
## - 金钱重构 v0.2（XTianqiMoney.reforge_on，Kyo 11-14）：价钱改成 3 场钱 × 阶系数（1／2／3／5）× 各档价格倍数，同一件每重铸一次
##   涨 30%、最多 10 倍（装备上记 tq_reforges）；另加「锁一条洗其余」（reforge_locked），总价 ×3。关掉 XTianqiMoney.REFORGE 回到上面的定价。
## - 吸取来的条（absorbed，XTianqiWeaponAbsorb，T772）默认不洗：reforge 要传 redo_absorbed（界面先问一遍），洗完变回普通条、放出一次吸取；reforge_locked 一律跳过。
## 界面在异化工坊页（天启篇存档）底下「装备重铸」一节。只认天启篇存档（XTianqiAffixRoll.on）。
##
## 开关（O-360）：false＝没有重铸

## 开关：false＝没有重铸
static var ENABLED := true

const PATH := "res://modes/xiyou/tianqi_data/reforge.json"
const T := preload("res://modes/xiyou/core/tianqi_affix_table.gd")
static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		if XDataFile.missing(PATH):  # 发行包里没有（没发行的内容，见 发行内容审计.py）
			return {}
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = parsed if parsed is Dictionary else {}
	return _data


static func on(s: XState = null) -> bool:
	return ENABLED and XTianqiAffixRoll.on(s)


## 七印装备（词条在 qiyin.affixes）：只有吸取来的条能重铸，七印原生词条不许洗（T772 返修）
static func is_qiyin(item: Dictionary) -> bool:
	return item.get("qiyin", null) is Dictionary


## 这件的随机词条数组（引用）：七印装备是 qiyin.affixes，其余是 tianqi_affixes
static func list_of(item: Dictionary) -> Array:
	return XTianqiWeaponAbsorb.entries(item)


## 第 index 条能不能洗（不看钱）：七印装备只开放吸取来的条
static func slot_open(item: Dictionary, index: int) -> bool:
	var list := list_of(item)
	if index < 0 or index >= list.size():
		return false
	return not is_qiyin(item) or bool(list[index].get("absorbed", false))


static func _write(item: Dictionary, list: Array) -> void:
	if is_qiyin(item):
		item.qiyin.affixes = list
		XTianqiQiyinEquip.describe(item)  # 印记、固有、其余词条原样，只重拼说明
	else:
		XTianqiAffixRoll.set_affixes(item, list)


## 能重铸的：背包里没穿、没锁、带天启篇词条的装备（七印装备要有吸取来的条）
static func targets(s: XState) -> Array:
	return XAlienation.owned(s).filter(func(i): return not XAlienation.locked(i) and not XAlienation.bound(s, i) \
		and range(list_of(i).size()).any(func(n): return slot_open(i, n)))


## 这条词条的有效阶位（候选、费用、写回共用同一口径）：
## 有显式有效 tier（>=1）则夹到 [1, T.MAX_TIER]；缺省或非法时七印装备取 T.MAX_TIER（4 阶），其余取 1 阶。
static func effective_tier(item: Dictionary, entry: Dictionary) -> int:
	var raw := int(entry.get("tier", 0))
	if raw >= 1:
		return clampi(raw, 1, T.MAX_TIER)
	return T.MAX_TIER if is_qiyin(item) else 1


## 这件装备重铸用的有效品质（候选与写回共用）：七印装备恒按神话，其余按装备品质
static func effective_quality(item: Dictionary) -> String:
	return "shenhua" if is_qiyin(item) else XTianqiAffixRoll.quality_key(item)


static func cost(entry: Dictionary, item: Dictionary = {}) -> int:
	var c: Array = data().get("costs", [])
	var tier := XTianqiSkillAffix.price_tier(item, effective_tier(item, entry))
	return int(c[clampi(tier - 1, 0, c.size() - 1)]) if not c.is_empty() else 0


## 重铸第 index 条的价钱（金钱重构开着按场钱，否则照 reforge.json）
static func price_of(s: XState, item: Dictionary, index: int) -> int:
	var list: Array = list_of(item)
	if index < 0 or index >= list.size():
		return 0
	if XTianqiMoney.reforge_on(s):
		return XTianqiMoney.reforge_price(s, item, list[index])
	return cost(list[index], item)


## 能不能锁一条洗其余：金钱重构开着、这件至少两条
static func can_lock(s: XState, item: Dictionary) -> bool:
	return XTianqiMoney.reforge_on(s) and not is_qiyin(item) and (item.get("tianqi_affixes", []) as Array).size() >= 2 \
		and (item.tianqi_affixes as Array).any(func(a): return not bool(a.get("absorbed", false)))


## 锁第 keep 条时会洗的是哪几条：其余各条去掉吸取来的
static func washable(item: Dictionary, keep: int) -> Array:
	if is_qiyin(item):
		return []  # 七印装备不做「锁一条洗其余」，只能逐条重铸吸取来的条
	var list: Array = item.get("tianqi_affixes", [])
	return range(list.size()).filter(func(i): return i != keep and not bool(list[i].get("absorbed", false)))


## 这一条能重铸成的词条；s＝哪个存档（不给时认当前存档）
static func choices(item: Dictionary, index: int, s: XState = null) -> Array:
	var list: Array = list_of(item)
	if index < 0 or index >= list.size():
		return []
	var layer := str(T.affix(str(list[index].key)).get("layer", ""))
	var others := []
	for i in list.size():
		if i != index:
			others.append(str(list[i].key))
	if XTianqiSkillAffix.is_entry(list[index]):
		return [XTianqiSkillAffix.KEY] if XTianqiSkillAffix.on(s) else []  # 技能等级词条只在本类里换人换招（T873）
	var tier := effective_tier(item, list[index])
	var slot := XTianqiAffixRoll.slot_key(item)
	var q := effective_quality(item)
	var group := "fabao" if XTianqiAffixRoll.general_artifact(item) else T.slot_group(slot)
	var out := T.candidates(layer, group).filter(func(k): return not others.has(k) and T.available_for(k, tier, slot, q) \
		and not T.is_action_rare(k) \
		and (bool(data().get("allow_rare", false)) or not bool(T.affix(k).get("rare", false))))
	return out if others.has(XTianqiSkillAffix.KEY) else XTianqiSkillAffix.extend(out, s, layer, tier, slot, q)


## 重铸第 index 条；rng 返回 [0,1)（缺省存档派生流 XTianqiRandom.item_roll，开关关着回到 randf）。返回 {ok: 新的那条} 或 {error}
static func reforge(s: XState, item: Dictionary, index: int, rng := Callable(), redo_absorbed := false) -> Dictionary:
	if not on(s):
		return {"error": "现在不能重铸"}
	if not targets(s).any(func(i): return is_same(i, item)):
		return {"error": "只能重铸背包里未装备、未锁定的装备"}
	var list: Array = list_of(item).duplicate(true)
	if index < 0 or index >= list.size():
		return {"error": "没有这条词条"}
	if not slot_open(item, index):
		return {"error": "七印原生词条不能重铸，只能重铸吸取来的"}
	if bool(list[index].get("absorbed", false)) and not redo_absorbed:
		return {"error": "这条是吸取来的，默认不重铸", "absorbed": true}
	var c := choices(item, index, s)
	if c.is_empty():
		return {"error": "这条没有别的词条可重铸"}
	if XTianqiSkillAffix.is_entry(list[index]) and not XTianqiSkillAffix.can_swap(s, list[index]):
		return {"error": "没有别的招可换"}
	var price := price_of(s, item, index)
	if int(s.gold) < price:
		return {"error": "%s不足（要 %d）" % [str(XDB.system().get("currencyUnit", "精魂")), price]}
	if not rng.is_valid():
		rng = XTianqiRandom.item_roll(s, item, "reforge")  # 存档派生（装备 instanceId＋tq_rng_n），读档不能重掷（O-449）
	var key := XTianqiAffixRoll._pick(c, rng)
	var old: Dictionary = list[index]
	var e := XTianqiSkillAffix.make(key, c, effective_tier(item, old), effective_quality(item), rng, s, old)
	if e.is_empty():
		return {"error": "这条没有别的词条可重铸"}
	if not bool(data().get("allow_perfect", true)) and str(e.grade) == "perfect":
		e.grade = "fine"
	if is_qiyin(item) and index < 3 and bool(item.qiyin.get("true_seal", false)) and not XTianqiSkillAffix.is_entry(e):
		e.grade = "perfect"  # 真印前 3 槽固定极（吸取只占槽，重铸要保住）；第 4～7 槽照常掷成色
	if bool(old.get("growth", false)):
		e["growth"] = true
	list[index] = e
	s.gain_gold(-price)
	_write(item, list)
	if XTianqiMoney.reforge_on(s):
		XTianqiMoney.count_reforge(item)
	return {"ok": e}


## 锁住第 keep 条，其余各条依次重抽（每条都不和这件当时别的词条重复）。返回 {ok: 新列表} 或 {error}
static func reforge_locked(s: XState, item: Dictionary, keep: int, rng := Callable()) -> Dictionary:
	if not on(s) or not can_lock(s, item):
		return {"error": "现在不能锁词条重铸"}
	if not targets(s).any(func(i): return is_same(i, item)):
		return {"error": "只能重铸背包里未装备、未锁定的装备"}
	var list: Array = item.get("tianqi_affixes", [])
	if keep < 0 or keep >= list.size():
		return {"error": "没有这条词条"}
	if washable(item, keep).is_empty():
		return {"error": "没有能洗的词条"}
	var price := XTianqiMoney.lock_price(s, item, keep)
	if int(s.gold) < price:
		return {"error": "%s不足（要 %d）" % [str(XDB.system().get("currencyUnit", "精魂")), price]}
	if not rng.is_valid():
		rng = XTianqiRandom.item_roll(s, item, "reforge_lock")  # 同上
	var work: Array = list.duplicate(true)
	for i in washable(item, keep):
		var probe := item.duplicate()
		probe["tianqi_affixes"] = work
		var c := choices(probe, i, s)
		if c.is_empty():
			continue
		var old: Dictionary = work[i]
		var e := XTianqiSkillAffix.make(XTianqiAffixRoll._pick(c, rng), c, effective_tier(item, old), effective_quality(item), rng, s, old)
		if e.is_empty():
			continue
		if not bool(data().get("allow_perfect", true)) and str(e.grade) == "perfect":
			e.grade = "fine"
		if bool(old.get("growth", false)):
			e["growth"] = true
		work[i] = e
	s.gain_gold(-price)
	XTianqiAffixRoll.set_affixes(item, work)
	XTianqiMoney.count_reforge(item)
	return {"ok": work}
