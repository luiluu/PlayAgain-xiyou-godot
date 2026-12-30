class_name XTianqiOrbs
extends RefCounted
## 【cc·T518·天启篇·未经审查】宝珠新表（T013 第二期 2G；养成线稿 v0.3 第三节第 1 条，D141 丙照稿不让）。只认天启篇存档（XTianqi.active），西游档原样。
## - 读时换表、存档不改写：镶嵌／取下照旧按物品原备注写进装备实例（XOrbs.apply：特性带「族:阶」标记 _codexOrb、元素增幅加进 yep），
##   天启篇读装备时（XTianqiGear.stat_list → views）按「族:阶」换数：标记特性换成新表的值，元素增幅减去这几颗原备注那份、加上新表那份。
##   老档镶着的宝珠不动，效果按新表读；关掉开关就回原表（存档里本来就是原表的数）。
## - 新表（五阶一排，整数）：元素族（锋刃物理、八个元素、水、风、春泽治疗）本系伤害 ELEM＝3/5/6/8/10%；
##   其余百分比行（属性族每行、元素族附带的那点攻防）ATTR＝1/2/3/5/6%。同族一个人只算阶最高的 3 颗（familyCap），元素增幅也算进这条上限
##   （原表只限特性，稿：「同族最多算 3 颗，所以一个人本系最多 +30%」）。
## - 补水、风两族（第 16、17 族，镶武器孔、不进任何共鸣套）：表外物品号段 3301～3310（水 3301～3305、风 3306～3310，各五阶），
##   按寒霜／雷霆同阶那颗复制，备注照新表写；只在天启篇存档里读得到（XDB.rec 挂点），神秘珠鉴定 18 族等概率。
## - 原作 91 颗旧宝珠天启篇不再掉：鉴定不出（legacyShare 0）、怪物掉落行去掉（535 那一行）、地图事件给的（13～30 层守层者首胜、Map132）
##   换成同值的宝珠残片（＝宝珠坊分解它能拿到的残片数 × 颗数），提示里的宝珠名同步换。已经在背包里、镶在装备上的照旧能用、能分解。
## - 显示：宝珠物品说明（备注 <pos> 行、description 第二行）、宝珠坊说明、插槽页（gear_detail.socket_rows）每颗新宝珠下一行新表效果。
##   光耀度（T164）只管固定加值；新宝珠全是百分比行，没有固定加值，光耀行照旧不出——插槽页由本模块补上新表效果行。
## 回退开关 TABLE：false 整个回原表（含水风两族读不到、旧宝珠照旧掉）。专项 xiyou_tianqi_orbs 设过回退值。

static var TABLE := true

const ELEM := [3, 5, 6, 8, 10]   # 元素族本系伤害（养成线稿 第三节第 1 条「数值」）
const ATTR := [1, 2, 3, 5, 6]    # 属性族每颗每行；元素族附带的攻防也按这排（稿：宝珠的副属性「很小」）
## 特性 22 的行（每回合回复 HRG/MRG、闪避 EVA/MEV、暴击 CRI、命中 HIT）另排小表 1/3/6/10/15%（Kyo 11-26 事项81，
## 预算稿 v0.16 第 83、169 行已回写；原九.6 五阶 3% 已被改）。同属性 3 颗封顶 45%；长生三颗五阶 45% 入九.7甲 回复额度
const SMALL := [1, 3, 6, 10, 15]
## 回退开关（专项设过回退值）：SMALL_ON false＝特性 22 行回到属性排；ATTR_CAP false＝不限同属性跨族 3 颗（只限同族）；
## CAT_SWORD_X2 false＝小猫持剑不翻宝珠（Kyo 11-26 事项81：照原版翻倍、翻倍后封顶照算）
static var SMALL_ON := true
static var ATTR_CAP := true
static var CAT_SWORD_X2 := true
## T691（Kyo 12-04 事项 129 方案 A）：天启篇 26 层丹房（Map181）EV2 清风／EV3 明月／EV4 天尊投影胜后 1/101 彩蛋
## 原给下架仙丹 1726～1728 → 换宝珠残片 ×33（小童）／神秘珠·太初 ×1（天尊），紧跟的 355 吐司同步替换；
## 独立回退开关 DANFANG_REWARD = false 回原版事件（专项 xiyou_tianqi_t691 设过回退值），西游档零改动。
static var DANFANG_REWARD := true
const DANFANG_MAP_ID := 181
const DANFANG_EVENT_IDS := [2, 3, 4]
const DANFANG_REWARDS := {
	1726: {"item": 2531, "count": 33, "toast": "丹炉余烬里摸出了 33 枚宝珠残片！"},
	1727: {"item": 2531, "count": 33, "toast": "丹炉余烬里摸出了 33 枚宝珠残片！"},
	1728: {"item": 3031, "count": 1, "toast_tpl": "趁乱从丹炉里摸出一颗%s！"},
}
const NEW_FIRST := 3301
const NEW_LAST := 3310
## T966（D551，v0.2 推荐表＋护盾共鸣用「铁岩盾」＋五阶末档「神耀」）：启封宝珠／神秘珠／共鸣命名与图标唯一真源。
## 西游档不动；其余脚本与测试一律从本表／XOrbs.config() 读取。
const TQ_TIERS := ["裂纹", "粗粝", "明净", "无瑕", "神耀"]
const TQ_BANDS := [
	{"itemId": 3027, "name": "尘封", "icon": 2393},
	{"itemId": 3028, "name": "微醒", "icon": 2391},
	{"itemId": 3029, "name": "深藏", "icon": 2430},
	{"itemId": 3030, "name": "圣封", "icon": 2394},
	{"itemId": 3031, "name": "原初", "icon": 2395},
]
const TQ_SETS := [
	"雷火裁决", "裂魔刃", "冻牢", "铁岩盾", "复苏之泉",
	"怒刃", "夜袭", "爆雷闪", "圣岩重誓", "夜雾步",
]
const TQ_FAMILIES := [
	{"name": "斩铁", "icon": 2429},   # 0 edge
	{"name": "炼狱火", "icon": 2388}, # 1 fire
	{"name": "永冻", "icon": 2389},   # 2 ice
	{"name": "黑岩", "icon": 2393},   # 3 earth
	{"name": "疾雷", "icon": 2390},   # 4 lightning
	{"name": "古藤", "icon": 2392},   # 5 nature
	{"name": "秘瞳", "icon": 2430},   # 6 arcane
	{"name": "净光", "icon": 2394},   # 7 holy
	{"name": "永夜", "icon": 2395},   # 8 dark
	{"name": "慈悲露", "icon": 2392}, # 9 heal
	{"name": "重铠", "icon": 2429},   # 10 guard
	{"name": "心脉", "icon": 2392},   # 11 life
	{"name": "魔井", "icon": 2430},   # 12 mana
	{"name": "残影步", "icon": 2391}, # 13 speed
	{"name": "猎瞳", "icon": 2430},   # 14 aim
	{"name": "棱镜", "icon": 2430},   # 15 mind
]
const UPGRADE_170_ID := 170
const UPGRADE_170_NAME := "引雷髓"
## 新两族：template＝复制物品记录用的同阶族（寒霜 2、雷霆 4）
const NEW_FAMILIES := [
	{"key": "water", "name": "深潮", "icon": 2391, "role": "水系输出", "slot": "武器宝珠", "sets": [], "template": 2, "first": 3301,
		"lines": [["Element Amplify 14", 3, "水伤害"], ["MAT", 1, "魔法攻击"], ["MDF", 1, "魔法防御"]]},
	{"key": "wind", "name": "暴风眼", "icon": 2390, "role": "风系输出", "slot": "武器宝珠", "sets": [], "template": 4, "first": 3306,
		"lines": [["Element Amplify 15", 3, "风伤害"], ["MAT", 1, "魔法攻击"], ["AGI", 1, "敏捷"]]},
]
const FRAGMENT_TOAST_RE := "窃取了[一二三四五六七八九十\\d]+个宝珠：[^！!']*[！!]"
const FRAGMENT_TOAST := "获得了%d枚宝珠残片！"
const CAP_TEXT_OLD := "单件同族限 1 颗；全身同族只算最高 3 颗"
const CAP_TEXT := "单件同族限 1 颗；全身同族、同项属性各只算最高 3 颗"

static var _cfg := {}
static var _item_views := {}
static var _new_items := {}
static var _cache_sig := -1


static func on(s = null) -> bool:
	if not TABLE:
		return false
	var st = s if s != null else XState.current
	return st is XState and XTianqi.active(st)


static func clear_cache() -> void:
	_cfg = {}
	_item_views = {}
	_new_items = {}
	_cache_sig = -1


## T550（T518 复核 P3-5）：SMALL_ON／ATTR_CAP 运行期切换后自动失效配置与物品视图缓存
static func _sync_cache() -> void:
	var sig := (1 if SMALL_ON else 0) | (2 if ATTR_CAP else 0)
	if _cache_sig != sig:
		clear_cache()
		_cache_sig = sig


# ---- 配置（XOrbs.config 的天启篇版）----
## 原表加水风两族、阶名/族名/共鸣名/神秘珠名换启封名、物品效果换新表、鉴定不出旧宝珠
static func config(raw: Dictionary) -> Dictionary:
	if raw.is_empty():
		return raw
	_sync_cache()
	if not _cfg.is_empty() and is_same(_cfg.get("_src"), raw):
		return _cfg.cfg
	var c: Dictionary = raw.duplicate(true)
	c["tiers"] = TQ_TIERS.duplicate()
	var bands: Array = c.get("bands", [])
	for bi in mini(bands.size(), TQ_BANDS.size()):
		(bands[bi] as Dictionary)["name"] = str(TQ_BANDS[bi].name)
	var sets: Array = c.get("sets", [])
	for si in mini(sets.size(), TQ_SETS.size()):
		(sets[si] as Dictionary)["name"] = str(TQ_SETS[si])
	var fams: Array = c.get("families", [])
	for fi in mini(fams.size(), TQ_FAMILIES.size()):
		(fams[fi] as Dictionary)["name"] = str(TQ_FAMILIES[fi].name)
		(fams[fi] as Dictionary)["icon"] = int(TQ_FAMILIES[fi].icon)
	for f in NEW_FAMILIES:
		var ids := []
		for r in 5:
			ids.append(int(f.first) + r)
		c.families.append({"key": f.key, "name": f.name, "icon": int(f.icon), "role": f.role, "lines": (f.lines as Array).duplicate(true),
			"ids": ids, "sets": [], "slot": f.slot})
	for fi in c.families.size():
		var fam: Dictionary = c.families[fi]
		for r in 5:
			var id := int(fam.ids[r])
			c.items[str(id)] = {"family": fi, "rank": r + 1, "effects": effects(fam, r + 1)}
	c["legacyShare"] = 0
	_cfg = {"_src": raw, "cfg": c}
	return c


static func family_icon(fi: int) -> int:
	if fi >= 0 and fi < TQ_FAMILIES.size():
		return int(TQ_FAMILIES[fi].icon)
	var ni := fi - TQ_FAMILIES.size()
	if ni >= 0 and ni < NEW_FAMILIES.size():
		return int(NEW_FAMILIES[ni].icon)
	return 0


static func band_spec(id: int) -> Dictionary:
	for b in TQ_BANDS:
		if int(b.itemId) == id:
			return b
	return {}


## 一行在新表里的百分数
static func line_value(line: String, rank: int) -> int:
	var r := clampi(rank, 1, 5) - 1
	var u := line.to_upper().strip_edges()
	if u.begins_with("ELEMENT AMPLIFY"):
		return int(ELEM[r])
	if SMALL_ON and XOrbs.XPARAMS.has(u):
		return int(SMALL[r])
	return int(ATTR[r])


## 某族某阶的效果文字（同原表 items.effects 的写法「物理伤害+3%」）
static func effects(fam: Dictionary, rank: int) -> Array:
	return (fam.get("lines", []) as Array).map(func(l): return "%s+%d%%" % [str(l[2]), line_value(str(l[0]), rank)])


# ---- 读时换表（装备视图）----
## 孔里的新宝珠 [{slot, family, rank, id}]（只认 "item N" 且 CodexOrbs 里有的；不编译正则，战斗里每次行动调几千次）
static func _orbs_of(eq: Dictionary, cfg: Dictionary) -> Array:
	var out := []
	var held = eq.get("augmentSlotItems")
	if not held is Array:
		return out
	var items: Dictionary = cfg.get("items", {})
	for i in (held as Array).size():
		var h := str(held[i])
		if not h.begins_with("item "):
			continue
		var sp = items.get(h.substr(5).strip_edges())
		if sp is Dictionary:
			out.append({"slot": i, "family": int(sp.family), "rank": int(sp.rank), "id": int(h.substr(5))})
	return out


## T676（3B 化刃）：反查这组装备归属的角色（只扫开了化刃的角色；无则零开销返回 null）
static func _owner_of(list: Array):
	var s := XState.current
	if s == null or list.is_empty():
		return null
	var candidates := []
	for a in s.actors.values():
		if a is XActor and XTianqiBrandRealm.orb_rank_bonus(a) > 0:
			candidates.append(a)
	if candidates.is_empty():
		return null
	for a in candidates:
		for e in list:
			if not e is Dictionary:
				continue
			var held = e.get("augmentSlotItems")
			for eq in (a as XActor).equips:
				if not eq is Dictionary or (eq as Dictionary).is_empty():
					continue
				if is_same(e, eq) or (held is Array and not (held as Array).is_empty() and is_same(held, eq.get("augmentSlotItems"))):
					return a
	for a in candidates:
		var matched_any := false
		var all_ok := true
		for e in list:
			if not e is Dictionary:
				continue
			var held = e.get("augmentSlotItems")
			if not held is Array or (held as Array).is_empty():
				continue
			var found_eq := false
			for eq in (a as XActor).equips:
				if eq is Dictionary and str(eq.get("kind", "")) == str(e.get("kind", "")) and int(eq.get("id", 0)) == int(e.get("id", 0)) and int(e.get("id", 0)) > 0 and eq.get("augmentSlotItems") == held:
					found_eq = true
					break
			if found_eq:
				matched_any = true
			else:
				all_ok = false
				break
		if matched_any and all_ok:
			return a
	return null


## stat_list 末尾：天启篇存档里带新宝珠的装备换成新表视图，其余原样（同一对象）
## T676（3B 化刃）：apply_realm 为真时按持有者化刃境支给每颗宝珠升一阶（五阶不再升；增量记境支）
static func views(list: Array, actor = null, apply_realm := true) -> Array:
	if not on():
		return list
	var cfg := XOrbs.config()
	if cfg.is_empty():
		return list
	var found := []
	var any := false
	for e in list:
		var o: Array = _orbs_of(e, cfg) if e is Dictionary and not (e as Dictionary).is_empty() and not (e as Dictionary).has("_tq_orb_amp") else []
		found.append(o)
		any = any or not o.is_empty()
	if not any:
		return list
	var rank_plus := 0
	var max_rank := 5
	if apply_realm:
		var owner = actor if actor is XActor else _owner_of(list)
		if owner is XActor:
			rank_plus = XTianqiBrandRealm.orb_rank_bonus(owner)
			max_rank = XTianqiBrandRealm.orb_max_rank(owner)
	var mults := list.map(func(e): return sword_mult(e))
	var alloc := _alloc(found, mults, int(cfg.get("familyCap", 0)), cfg, rank_plus, max_rank)
	var out := []
	for i in list.size():
		out.append(list[i] if (found[i] as Array).is_empty() else view(list[i], found[i], alloc.get(i, {}), int(mults[i])))
	return out


## 单件装备的说明卡、战力（XHelpCard）：只看这一件的新表数（一件上同族只能一颗，族上限不涉及）；已是视图的原样
static func card_view(obj):
	if not obj is Dictionary or (obj as Dictionary).is_empty() or not on():
		return obj
	return views([obj], null, false)[0]


## 小猫（178）持剑翻倍视图（XCat.sword_view 打的 _xcat_sword 标记）的倍数；不是剑视图为 1
static func sword_mult(e) -> int:
	return int(e.get("_xcat_sword", 1)) if e is Dictionary else 1


## 一行的统一键：元素增幅「A<元素号>」、能力值「P<号>」、特性 22「X<号>」（宝珠行写法与装备特性两头都能认）
static func line_key(line: String) -> String:
	var u := line.to_upper().strip_edges()
	if u.begins_with("ELEMENT AMPLIFY "):
		return "A%d" % int(u.substr(16))
	var xi := XOrbs.XPARAMS.find(u)
	if xi >= 0:
		return "X%d" % xi
	for pi in XOrbs.PARAM_NAMES.size():
		if (XOrbs.PARAM_NAMES[pi] as Array).has(u):
			return "P%d" % pi
	return u


static func trait_key(t: Dictionary) -> String:
	match int(t.get("code", 0)):
		21: return "P%d" % int(t.get("dataId", -1))
		22: return "X%d" % int(t.get("dataId", -1))
	return ""


## 算数的那几颗、每行给多少 {装备下标: {族: {行键: 百分数}}}：
## ① 同族全身只留阶最高的 familyCap 颗（阶同装备靠前优先，同 XOrbs.cap_drops）；
## ② 同一项属性（行键）跨族全身只算阶最高的 familyCap 颗（预算稿 v0.16 九.6，D290；ATTR_CAP 开关）；
## ③ 小猫持剑翻倍之后，一项属性的宝珠合计不超过 familyCap × 五阶值（本系 30%、属性 18%、小表 45%），超的从翻倍那份扣（Kyo 11-26 事项81：翻倍不能绕封顶）。
## 超上限的在视图里直接不给（不再靠下游 filter_traits 按身份剔，视图深拷贝过就认不出——核查 P1-2）。
static func _alloc(found: Array, mults: Array, cap: int, cfg: Dictionary, rank_plus: int = 0, max_rank: int = 5) -> Dictionary:
	var by_fam := {}
	for i in found.size():
		var best := {}
		for o in found[i]:
			var eff_r := mini(max_rank, int(o.rank) + rank_plus) if rank_plus > 0 else int(o.rank)
			best[o.family] = maxi(int(best.get(o.family, 0)), eff_r)
		for f in best:
			if not by_fam.has(f):
				by_fam[f] = []
			by_fam[f].append({"i": i, "f": int(f), "rank": int(best[f])})
	var by_line := {}
	for f in by_fam:
		var rows: Array = by_fam[f]
		rows.sort_custom(_rank_first)
		if cap > 0:
			rows = rows.slice(0, cap)
		for x in rows:
			for l in cfg.families[int(f)].lines:
				var k := line_key(str(l[0]))
				if not by_line.has(k):
					by_line[k] = []
				by_line[k].append({"i": x.i, "f": x.f, "rank": x.rank, "line": str(l[0])})
	var alloc := {}
	for k in by_line:
		var rows: Array = by_line[k]
		rows.sort_custom(_rank_first)
		if cap > 0 and ATTR_CAP:
			rows = rows.slice(0, cap)
		var total := 0
		for x in rows:
			x["pct"] = line_value(str(x.line), int(x.rank)) * (int(mults[x.i]) if CAT_SWORD_X2 else 1)
			total += int(x.pct)
		var limit := line_value(str(rows[0].line), 5) * cap if cap > 0 else total
		for x in rows:
			if total <= limit:
				break
			if int(mults[x.i]) > 1:
				var cut := mini(total - limit, int(x.pct))
				x.pct = int(x.pct) - cut
				total -= cut
		for x in rows:
			if not alloc.has(x.i):
				alloc[x.i] = {}
			if not alloc[x.i].has(x.f):
				alloc[x.i][x.f] = {}
			alloc[x.i][x.f][k] = int(x.pct)
	return alloc


static func _rank_first(x: Dictionary, y: Dictionary) -> bool:
	if int(x.rank) != int(y.rank):
		return int(x.rank) > int(y.rank)
	if int(x.i) != int(y.i):
		return int(x.i) < int(y.i)
	return int(x.f) < int(y.f)


## 一件装备的新表视图：浅拷贝，宝珠特性按 alloc 换新表值（不在 alloc 里的直接不给），yep 深拷贝后改元素增幅：
## 减去孔里所有新宝珠原备注那份（剑视图已乘 mult，按 mult 倍扣），加上 alloc 给的。_tq_orb_amp 记新表算进来的元素增幅（伤害加成总账 orb 桶读它）
static func view(eq: Dictionary, orbs: Array, alloc: Dictionary, mult: int = 1) -> Dictionary:
	var v: Dictionary = eq.duplicate(false)
	var traits := []
	for t in eq.get("traits", []):
		if t is Dictionary and t.has("_codexOrb"):
			var f := int(str(t._codexOrb).get_slice(":", 0))
			var got = (alloc.get(f, {}) as Dictionary).get(trait_key(t))
			if got == null:
				continue
			var nt: Dictionary = t.duplicate()
			var pct := float(got) / 100.0
			nt["value"] = pct if int(t.get("code", 0)) == 22 else 1.0 + pct
			traits.append(nt)
			continue
		traits.append(t)
	v["traits"] = traits
	var amp_old := {}
	var amp_new := {}
	var slots: Array = eq.get("augmentSlots", []) if eq.get("augmentSlots") is Array else []
	for o in orbs:
		var gem := XDB.rec("Items", int(o.id))
		var type := str(slots[o.slot] if o.slot < slots.size() else "").to_upper().strip_edges()
		for line in XOrbs.parse(gem).attach.get(type, []):
			var m := _amp_re().search(str(line))
			if m:
				amp_old[m.get_string(1)] = float(amp_old.get(m.get_string(1), 0.0)) + float(m.get_string(2)) / 100.0 * mult
	for f in alloc:
		for k in alloc[f]:
			if str(k).begins_with("A"):
				var ek := str(k).substr(1)
				amp_new[ek] = float(amp_new.get(ek, 0.0)) + float(alloc[f][k]) / 100.0
	if not amp_old.is_empty() or not amp_new.is_empty():
		var yep: Dictionary = (eq.get("yep", {}) as Dictionary).duplicate(true) if eq.get("yep") is Dictionary else {}
		var amp: Dictionary = yep.get("elementAmplify", {}) if yep.get("elementAmplify") is Dictionary else {}
		for k in amp_old:
			amp[k] = float(amp.get(k, 0.0)) - float(amp_old[k])
		for k in amp_new:
			amp[k] = float(amp.get(k, 0.0)) + float(amp_new[k])
		for k in amp.keys():
			if absf(float(amp[k])) < 1e-9:
				amp.erase(k)
		yep["elementAmplify"] = amp
		v["yep"] = yep
	v["_tq_orb_amp"] = amp_new
	return v


static var _amp_re_c: RegEx
static func _amp_re() -> RegEx:
	if _amp_re_c == null:
		_amp_re_c = RegEx.create_from_string("(?i)ELEMENT AMPLIFY[ ](\\d+):[ ]([\\+\\-]\\d+)[%％]")
	return _amp_re_c


# ---- 表外物品（水、风两族 3301～3310）----
static func has_new(name: String, id: int) -> bool:
	return name == "Items" and id >= NEW_FIRST and id <= NEW_LAST and on()


static func new_rec(id: int, t: Array) -> Dictionary:
	if not has_new("Items", id):
		return {}
	_sync_cache()
	if _new_items.has(id):
		return _new_items[id]
	var k := id - NEW_FIRST
	var f: Dictionary = NEW_FAMILIES[k / 5]
	var rank := k % 5 + 1
	var raw: Dictionary = XDB.table("CodexOrbs") if XDB.table("CodexOrbs") is Dictionary else {}
	if raw.is_empty():
		return {}
	var cfg := config(raw)
	var tpl_id := int(raw.families[int(f.template)].ids[rank - 1])
	if tpl_id >= t.size() or not t[tpl_id] is Dictionary:
		return {}
	var tier := str(cfg.tiers[rank - 1])
	var out: Dictionary = (t[tpl_id] as Dictionary).duplicate(true)
	out["id"] = id
	out["name"] = str(f.name)
	out["iconIndex"] = int(f.icon)
	var fx := effects(f, rank)
	var aug := ["<Augment: %s>" % f.slot]
	for l in f.lines:
		aug.append("%s: +%d%%" % [str(l[0]), line_value(str(l[0]), rank)])
	aug.append("</Augment: %s>" % f.slot)
	var q := 4 + rank
	var note := aug + ["<quality:%d>" % q, "<ici:%d>" % q, "<CodexOrb: %s:%d>" % [f.key, rank]]
	note.append_array(_orb_pos_lines(str(f.slot), fx, "所属共鸣：暂无"))
	out["note"] = "\n".join(note)
	out["meta"] = XTianqiSkills.parse_meta(out.note)
	out["description"] = "%s（镶武器孔）\n%s\n所属共鸣：暂无" % [f.role, "\n".join(fx)]
	out["_tq_note_says_all"] = true  # 逐行说明已写全属性和共鸣，description 只给新皮肤卡片
	_new_items[id] = out
	return out


static func _pos(text: String) -> String:
	return "<pos=APs text=%s size=18 color=rgba(255,255,255,1) line=false align=0>" % text


## 宝珠说明卡的正文，从上到下：部位、上限、属性、所属共鸣、共鸣说明。说明卡把同一位置的 <pos> 行倒着排，所以倒着写
static func _orb_pos_lines(slot: String, fx: Array, set_line: String, tail := []) -> Array:
	var lines := ["镶嵌部位：%s孔" % slot, CAP_TEXT if ATTR_CAP else CAP_TEXT_OLD] + fx + [set_line] + tail
	lines.reverse()
	return lines.map(func(t): return _pos(str(t)))


# ---- 原表宝珠物品、神秘珠与 170 号物品的启封显示视图（只改显示用的名字、图标、说明与 <pos> 行，<Augment> 镶嵌行不动）----
static func touches_item(id: int) -> bool:
	if not on():
		return false
	if id == UPGRADE_170_ID or not band_spec(id).is_empty():
		return true
	var raw = XDB.table("CodexOrbs")
	return raw is Dictionary and (raw.get("items", {}) as Dictionary).has(str(id))


static func _strip_pos_lines(raw_note: String) -> Array:
	var out := []
	for line in raw_note.split("\n"):
		if not line.begins_with("<pos="):
			out.append(line)
	return out


static func item_view(id: int, rec: Dictionary) -> Dictionary:
	if not on():
		return rec
	_sync_cache()
	var c = _item_views.get(id)
	if c is Array and is_same(c[0], rec):
		return c[1]
	var out: Dictionary = rec.duplicate()
	if id == UPGRADE_170_ID:
		out["name"] = UPGRADE_170_NAME
		_item_views[id] = [rec, out]
		return out
	var raw: Dictionary = XDB.table("CodexOrbs")
	var cfg := config(raw)
	var bspec := band_spec(id)
	if not bspec.is_empty():
		var band_row := {}
		for b in cfg.get("bands", []):
			if int(b.get("itemId", 0)) == id:
				band_row = b
				break
		var floor_span := "%d～%s层" % [int(band_row.get("from", 1)), "顶" if int(band_row.get("to", 1)) >= 99 else str(int(band_row.get("to", 1)))]
		var bname := str(band_row.get("name", bspec.name))
		out["name"] = "神秘珠·" + bname
		out["iconIndex"] = int(bspec.icon)
		out["description"] = "未鉴定神秘珠\n源自%s副本%s；在菜单「宝珠坊」鉴定。" % [floor_span, "首领" if XTextFix.DICT else "Boss"]
		var note_lines := _strip_pos_lines(str(rec.get("note", "")))
		# 原版悬停卡从下往上排这几行，所以倒着写：看到的是 封印、用途、品阶概率（高的在前）、未鉴定
		note_lines.append(_pos("未鉴定：无法镶嵌"))
		var weights: Array = band_row.get("weights", [])
		for r in weights.size():
			if int(weights[r]) != 0:
				note_lines.append(_pos("品阶概率：%s %d%%" % [str(cfg.tiers[r]), int(weights[r])]))
		note_lines.append(_pos("用途：在宝珠坊鉴定出随机宝珠"))
		note_lines.append(_pos("封印：%s（源自%s）" % [bname, floor_span]))
		out["note"] = "\n".join(note_lines)
		out["meta"] = XTianqiSkills.parse_meta(out.note)
		_item_views[id] = [rec, out]
		return out
	var sp: Dictionary = cfg.items[str(id)]
	var fi := int(sp.family)
	var fam: Dictionary = cfg.families[fi]
	var fx: Array = sp.effects
	var sets: Array = fam.get("sets", []).map(func(si): return str(cfg.sets[int(si)].name))
	var slot_short := "武器孔" if str(fam.get("slot", "")) == XOrbs.WEAPON_TYPE else "防具孔"
	out["name"] = str(fam.name)
	out["iconIndex"] = family_icon(fi)
	var desc_lines := ["%s（镶%s）" % [str(fam.role), slot_short]]
	desc_lines.append_array(fx)
	var set_line := "所属共鸣：" + ("、".join(sets) if not sets.is_empty() else "暂无")
	desc_lines.append(set_line)
	out["description"] = "\n".join(desc_lines)
	out["_tq_note_says_all"] = true  # 逐行说明已写全属性和共鸣，description 只给新皮肤卡片
	var head_lines := _strip_pos_lines(str(rec.get("note", "")))
	head_lines.append_array(_orb_pos_lines(str(fam.get("slot", XOrbs.WEAPON_TYPE)), fx, set_line,
		["全身装备集齐2／3种组件触发共鸣", "按组件最低品阶成长；详见宝珠坊共鸣图谱"] if not sets.is_empty() else []))
	out["note"] = "\n".join(head_lines)
	out["meta"] = XTianqiSkills.parse_meta(out.note)
	_item_views[id] = [rec, out]
	return out


# ---- 原作旧宝珠不再掉 ----
## T1011：天启篇已删宝物栏位（armorTypes=[6]），5 种宝物专用精华液（初级～神圣）商店一并下架
const DEAD_UPGRADES := [270, 271, 272, 273, 455]
## T1011 返修 1（P1-1）：启封藏宝图奖池替换——旧宝珠 56/57 换同档最低阶 3027 神秘珠·尘封，
## 宝物精华液 270～272 换同档同价护甲片 266～268，273（20000 金）换同档同价可用强化石 261 古磨刀石（因原版 269 古代护甲片备注缺空格不可镶嵌），455 换 454。
const TREASURE_SWAP := {
	56: 3027, 57: 3027,
	270: 266, 271: 267, 272: 268, 273: 261,
	455: 454,
}
## T1011 返修 1：清空的 7 处旧宝珠商店改造——
## 1) 世界之眼 Map095 EV2、21 层 Map117 EV4 神秘使者改直达宝珠坊；
## 2) 深渊 5 图克苏鲁的化身 758→756（诺登的旧约）、759→760（努茨的祝福），沿用 23 层同名商人现成价格（58 不朽灵魂）。
const ORB_ENVOY_MAPS := {95: 2, 117: 4}
const ORB_ENVOY_TEXT := "\\n<神秘使者>宝珠已改由副本产出，此处不再出售。要鉴定神秘珠或兑换残片，可直接进宝珠坊。"
const ABYSS_BOOK_MAPS := {110: 7, 113: 8, 141: 7, 167: 7, 168: 8}
const ABYSS_BOOK_SWAP := {758: 756, 759: 760}


static func legacy(id: int) -> bool:
	var raw = XDB.table("CodexOrbs")
	return raw is Dictionary and raw.get("legacyRefund", {}).has(str(id))


## T1011 返修 1（P1-1）：藏宝图开出物品在启封换为同档可用物；西游档或 TABLE=false 原样返回。
static func treasure_item_id(s, id: int) -> int:
	if not on(s):
		return id
	if TREASURE_SWAP.has(id):
		return int(TREASURE_SWAP[id])
	if legacy(id):
		return 3027
	return id


## T1011：商店商品表去掉 91 颗原作旧宝珠与已删宝物栏专用精华液（270～273、455）。
## 西游档或 TABLE=false 原样返回；其余纯旧宝珠商店由调用方先判 XItemMarks.shop_orb_only(raw) 弹提示关闭，不进空店。
static func shop_goods(goods: Array) -> Array:
	if not on():
		return goods
	return goods.filter(func(g): return not (int(g[0]) == 0 and (legacy(int(g[1])) or DEAD_UPGRADES.has(int(g[1])))))


## 怪物掉落行（battle_logic.drop_chances 末尾）：天启篇去掉旧宝珠那几行
static func drop_rows(s, rows: Array) -> Array:
	if not on(s):
		return rows
	return rows.filter(func(r): return not (int(r.get("kind", 0)) == 1 and legacy(int(r.get("id", 0)))))


## 地图事件（XDB.map 读图时改缓存副本；换档时 XTextFix.sync_mode 清地图缓存）：
## 1) Map181 EV2～EV4（T691，开关 DANFANG_REWARD）：原下架仙丹 1726～1728 换成方案 A（小童 2531×33、天尊 3031×1），紧跟 355 吐司同步替换；
## 2) 全图「增减物品」给旧宝珠的换成同值宝珠残片，紧跟的提示「窃取了N个宝珠：名字！」换成「获得了M枚宝珠残片！」。只换加（操作 0、常量）的；扣的不动；
## 3) T1011：神秘使者两处（Map095 EV2、Map117 EV4）选「购买」直开宝珠坊并改一句对话；深渊五处克苏鲁的化身商店 758→756、759→760。
static func patch_map(map_id: int, data) -> void:
	if not data is Dictionary:
		return
	if map_id == DANFANG_MAP_ID:
		_patch_danfang(data)
	if not on():
		return
	if ORB_ENVOY_MAPS.has(map_id):
		_patch_orb_envoy(data, int(ORB_ENVOY_MAPS[map_id]))
	if ABYSS_BOOK_MAPS.has(map_id):
		_patch_abyss_books(data, int(ABYSS_BOOK_MAPS[map_id]))
	var raw = XDB.table("CodexOrbs")
	if not raw is Dictionary:
		return
	var frag := int(raw.get("fragment", 0))
	var refund: Dictionary = raw.get("legacyRefund", {})
	var re := RegEx.create_from_string(FRAGMENT_TOAST_RE)
	for ev in data.get("events", []):
		if not ev is Dictionary:
			continue
		for page in ev.get("pages", []):
			var list: Array = page.get("list", []) if page is Dictionary else []
			for k in list.size():
				var c = list[k]
				if not c is Dictionary or int(c.get("code", 0)) != 126:
					continue
				var p: Array = c.get("parameters", [])
				if p.size() < 4 or int(p[1]) != 0 or int(p[2]) != 0 or not refund.has(str(int(p[0]))):
					continue
				var n := int(refund[str(int(p[0]))]) * int(p[3])
				var np := p.duplicate()
				np[0] = frag
				np[3] = n
				list[k] = c.duplicate()
				list[k]["parameters"] = np
				if k + 1 < list.size() and list[k + 1] is Dictionary and int(list[k + 1].get("code", 0)) == 355:
					var tp: Array = list[k + 1].get("parameters", [])
					if tp.size() > 0 and re.search(str(tp[0])) != null:
						var nt := tp.duplicate()
						nt[0] = re.sub(str(tp[0]), FRAGMENT_TOAST % n)
						list[k + 1] = (list[k + 1] as Dictionary).duplicate()
						list[k + 1]["parameters"] = nt


## T1011 返修 1＋T1013：世界之眼（Map095 EV2）／21 层（Map117 EV4）神秘使者改为宝珠坊入口（选「进宝珠坊」直开宝珠坊，对话改一句）
static func _patch_orb_envoy(data: Dictionary, ev_id: int) -> void:
	var events: Array = data.get("events", [])
	if ev_id <= 0 or ev_id >= events.size() or not (events[ev_id] is Dictionary):
		return
	for page in events[ev_id].get("pages", []):
		if not page is Dictionary:
			continue
		var list: Array = page.get("list", [])
		var out := []
		var i := 0
		while i < list.size():
			var c = list[i]
			if c is Dictionary and int(c.get("code", 0)) == 401 and str((c.get("parameters", [""]) as Array)[0]).contains("神性的宝珠"):
				var nc := (c as Dictionary).duplicate()
				nc["parameters"] = [ORB_ENVOY_TEXT]
				out.append(nc)
				i += 1
				continue
			if c is Dictionary and int(c.get("code", 0)) == 102:
				var p102: Array = c.get("parameters", [])
				if not p102.is_empty() and p102[0] is Array and (p102[0] as Array).has("购买物品"):
					var nc102 := (c as Dictionary).duplicate()
					var np102 := p102.duplicate(true)
					var ch: Array = np102[0]
					for ci in ch.size():
						if str(ch[ci]) == "购买物品":
							ch[ci] = "进宝珠坊"
					nc102["parameters"] = np102
					out.append(nc102)
					i += 1
					continue
			if c is Dictionary and int(c.get("code", 0)) == 402:
				var p402: Array = c.get("parameters", [])
				if p402.size() >= 2 and int(p402[0]) == 0 and str(p402[1]) == "购买物品":
					var nc402 := (c as Dictionary).duplicate()
					var np402 := p402.duplicate()
					np402[1] = "进宝珠坊"
					nc402["parameters"] = np402
					out.append(nc402)
					i += 1
					continue
			if c is Dictionary and int(c.get("code", 0)) == 302:
				var p: Array = c.get("parameters", [])
				if p.size() >= 2 and int(p[0]) == 0 and legacy(int(p[1])):
					out.append({"code": 355, "indent": int(c.get("indent", 1)), "parameters": ["CodexOrbs.open()"]})
					i += 1
					while i < list.size() and list[i] is Dictionary and int(list[i].get("code", 0)) == 605:
						i += 1
					continue
			out.append(c)
			i += 1
		page["list"] = out


## T1011 返修 1：深渊五图克苏鲁的化身商店 758→756（诺登的旧约）、759→760（努茨的祝福），沿用 23 层现成不朽灵魂 58 价格
static func _patch_abyss_books(data: Dictionary, ev_id: int) -> void:
	var events: Array = data.get("events", [])
	if ev_id <= 0 or ev_id >= events.size() or not (events[ev_id] is Dictionary):
		return
	for page in events[ev_id].get("pages", []):
		if not page is Dictionary:
			continue
		var list: Array = page.get("list", [])
		for k in list.size():
			var c = list[k]
			if not c is Dictionary or not [302, 605].has(int(c.get("code", 0))):
				continue
			var p: Array = c.get("parameters", [])
			if p.size() >= 2 and int(p[0]) == 0 and ABYSS_BOOK_SWAP.has(int(p[1])):
				var np := p.duplicate()
				np[1] = int(ABYSS_BOOK_SWAP[int(p[1])])
				list[k] = (c as Dictionary).duplicate()
				list[k]["parameters"] = np


## T691：天启篇丹房（Map181）EV2～EV4 胜后 1/101 彩蛋：126 换宝珠残片／神秘珠·太初，紧跟 355 吐司同步替换。
## 独立受 DANFANG_REWARD 与 XTianqi.active 守卫，不改 generated/maps/Map181.json，西游档零改动。
static func _patch_danfang(data: Dictionary) -> void:
	if not DANFANG_REWARD:
		return
	var st = XState.current
	if not (st is XState and XTianqi.active(st)):
		return
	var events: Array = data.get("events", [])
	for ev_id in DANFANG_EVENT_IDS:
		if ev_id >= events.size() or not (events[ev_id] is Dictionary):
			continue
		for page in events[ev_id].get("pages", []):
			var list: Array = page.get("list", []) if page is Dictionary else []
			for k in list.size():
				var c = list[k]
				if not c is Dictionary or int(c.get("code", 0)) != 126:
					continue
				var p: Array = c.get("parameters", [])
				if p.size() < 4 or int(p[1]) != 0 or int(p[2]) != 0:
					continue
				var spec = DANFANG_REWARDS.get(int(p[0]))
				if spec == null:
					continue
				var np := p.duplicate()
				np[0] = int(spec.item)
				np[3] = int(spec.count)
				list[k] = c.duplicate()
				list[k]["parameters"] = np
				if k + 1 < list.size() and list[k + 1] is Dictionary and int(list[k + 1].get("code", 0)) == 355:
					var tp: Array = list[k + 1].get("parameters", [])
					if tp.size() > 0 and str(tp[0]).contains("$.toaster("):
						var nt := tp.duplicate()
						var msg := str(spec.get("toast", ""))
						if spec.has("toast_tpl"):
							msg = str(spec.toast_tpl) % XOrbs.item_name(int(spec.item))
						nt[0] = "$.toaster({ message : '%s'});" % msg
						list[k + 1] = (list[k + 1] as Dictionary).duplicate()
						list[k + 1]["parameters"] = nt


# ---- 插槽页 ----
## 第 n 个孔是新宝珠时，下面补一行新表效果（「　　水系伤害+3%　魔法攻击+1%……」）
static func slot_lines(eq: Dictionary, slot: int, size: int, color: String) -> Array:
	if not on():
		return []
	var gem := XOrbs.gem_in_slot(eq, slot)
	var sp := XOrbs.spec_of(gem)
	if sp.is_empty():
		return []
	return [["　　" + "　".join(XOrbs.config().items[str(int(gem.id))].effects), size, color, false, 0]]
