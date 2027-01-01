class_name XTianqiGear
extends RefCounted
## 天启篇第③步：装备栏（数值重构方案第八节第 9 条，Kyo 2026-11-08 14:36／14:39／14:42／14:43；神器栏 Kyo 2026-11-11 00:23）。
## 只在天启篇存档生效（XTianqi.active：flags.tianqi 规则版本），原版开局建的档、测试直接建的状态照原版 19 栏。
##
## 13 个栏位，排列（Kyo 14:42 采纳）：武器、副手｜头部、盔甲、护手、腰带、裤子、鞋子｜项链、戒指｜法宝、坐骑｜神器。
## - 戒指只有 1 个（原版本来就只有一个戒指类型 10）。
## - 删掉宝物 11、护符 12、灵兽 14、圣器 15、宝宝 18、形态 19：不显示、不能装；身上已有的卸回背包，开局自带的（天虎令、长崎爽世、椎名立希）直接不装。
## - 神器（Kyo 11-11 加的第 13 栏）：放独特物件，沿用原神武的装备类型 17，只认 ARTIFACTS 白名单；原神武里不在名单上的（黎明—破晓、禁锢之皇冕）不能装。
##   法宝因此只剩通用、专属两类（专属靠 <req_actors> 挡别人，原有判定）。
## - 坐骑：难度适应 1691 开战封印坐骑（特性 54 → 16）不再沿用（方案第八节第 9 条）；1691 对圣器、宝宝、形态的封印随栏位删除失效。
##
## 删除栏位上的软绑定（删除栏位角色专属物清单 v0.1，Kyo 11-11 00:04「根据你的建议来」）：
## - 茉蕾：觉醒（1752）时学「嘤雄」（沿用 6242 究极嘤雄的技能号，动作序列里 _skills.includes(6242) 那 3 段只算一次），
##   入队学「强化·嘤嘤嘤」2797（只留一档）。
## - 宇智波·鼬：入队学「通灵·乌鸦」7475，天启篇里补成生效的被动，不要求装备乌鸦。
## - 小龙人加段、渡鸦旧档配方、开局自带装：不迁移（栏位删了自然失效）。
## 两个被动的增伤是占位（SOFT_PASSIVES 里的 rate），档位数值那一步按标准线重标；嘤雄改名和说明都只在天启篇的技能视图里换，原版数据不动。

## 开关（O-266）：true＝天启篇存档按 13 栏；false＝天启篇存档也照原版 19 栏（含软绑定被动、坐骑封印）。
static var ENABLED := true

const MOUNT := 16
const ARTIFACT := 17
const ARTIFACT_NAME := "神器"
## 天启篇栏位排列（装备类型号）；装备数组照旧 19 格、按原槽位存（存档格式不变），这里只决定显示哪些、按什么顺序。
const ORDER := [1, 2, 3, 4, 6, 8, 5, 7, 9, 10, 13, 16, 17]
## 神器栏白名单（Armors 编号）：五件成长物（心之钢、杰作利维坦、狂妄、杰作无我、"头顶"）＋三件玩家纪念物（仙道模式两版、神魔战纹、游戏王的嘴炮）。
## 纪念物效果到设计神器时重做；成长物的成长上限在档位数值那一步加。
const ARTIFACTS := [7900, 7901, 7902, 7903, 7940, 4279, 5198, 4536, 4538]
## T678（3E，D290 21①）：五件成长神器原版白板在天启篇读时归零（存档实例不改写）
const GROWTH_ARTIFACTS := [7900, 7901, 7902, 7903, 7940]

const MOLEI := 7
const MOLEI_AWAKEN := 1752
const ITACHI := 91
## 天启篇给的技能：角色 → [[技能, 学会时机（0＝入队，否则学会该技能时）], …]
const GRANTS := {MOLEI: [[2797, 0], [6242, MOLEI_AWAKEN]], ITACHI: [[7475, 0]]}
## 软绑定被动在天启篇的技能视图（占位数值：Kyo 数值规则，整数、不带 4）
const SOFT_PASSIVES := {
	6242: {"name": "嘤雄", "skills": [3518, 4774, 4775], "rate": 100,
		"text": "茉蕾「一袋米扛几楼」「一桶油喝几斤」追加 3 段，伤害 +%d%%",
		"desc": "嘤嘤怪的力量已经化为茉蕾自己的本事。"},
	7475: {"name": "", "skills": [7465, 7466, 7467, 7471, 7472, 7473], "rate": 100,
		"text": "独特技能伤害 +%d%%", "desc": ""},
}


static func on(s: XState = null) -> bool:
	if not ENABLED:
		return false
	return XTianqi.active(s if s != null else XState.current)


## 这个装备类型的栏位在天启篇还在
static func open_type(etype: int) -> bool:
	return not on() or ORDER.has(etype)


## 栏位名：天启篇里类型 17 叫神器
static func type_name(etype: int) -> String:
	if etype == ARTIFACT and on():
		return ARTIFACT_NAME
	var types: Array = XDB.system().get("equipTypes", [])
	return str(types[etype]) if etype >= 0 and etype < types.size() else ""


## 显示用的槽位（槽位序号的列表，按天启篇排列；不是天启篇就是 0..n-1）
## 槽位序号 → 原装备类型（和 view 同源：双持时第 2 格照旧算副手 2；178 哈基米没有副手，槽 1 起是类型 3…）
static func base_types(a: XActor) -> Array:
	var base := []
	for i in range(a.equip_slots().size() + (1 if XCat.own(a) else 0)):
		base.append(i + 1)
	if XCat.own(a):
		base = base.filter(func(t): return t != 2)
	return base


static func view(a: XActor) -> Array:
	var slots := a.equip_slots()
	var out := []
	if not on():
		for i in range(slots.size()):
			out.append(i)
		return out
	var base := []  # 槽位序号 → 原装备类型（双持时第 2 格类型变成 1，排列仍按副手位置）
	for i in range(slots.size()):
		base.append(i + 1)
	if XCat.own(a):
		base = base.filter(func(t): return t != 2)
	for t in ORDER:
		var i := base.find(t)
		if i >= 0 and i < slots.size():
			out.append(i)
	return out


## 天启篇里这件装备能不能穿（只看栏位与神器白名单；角色、等级等照 can_equip 原判定）
static func allows(item: Dictionary) -> bool:
	if not on() or item.is_empty() or str(item.get("kind", "")) == "weapon":
		return true
	var etype := int(item.get("etypeId", 0))
	if not ORDER.has(etype):
		return false
	return etype != ARTIFACT or ARTIFACTS.has(int(item.get("base", item.get("id", 0)))) or XTianqiRewards.is_relic(item) \
		or str(XTianqiQiyinEffects.mark_of(item).get("kind", "")) == "artifact"  # 骑士遗物、七印神器


## 特性 54 的封印在天启篇不算的：坐骑（难度适应 1691 的封印不再沿用）
static func seal_ignored(etype: int) -> bool:
	return etype == MOUNT and on()


## 角色建好时（XActor.setup 末尾）：天启篇给的入队技能
static func on_setup(a: XActor) -> void:
	if not on():
		return
	for g in GRANTS.get(a.actor_id, []):
		if int(g[1]) == 0 or a.skill_ids.has(int(g[1])):
			a.learn_skill(int(g[0]))


## learn_skill 之后：学会觉醒等时机技能时给对应的技能
static func learned(a: XActor, id: int) -> void:
	if not on():
		return
	for g in GRANTS.get(a.actor_id, []):
		if int(g[1]) == id and not a.skill_ids.has(int(g[0])):
			a.learn_skill(int(g[0]))


## 技能视图（XActor._skill_records）：天启篇里软绑定被动换成生效的版本
static func skill_view(s: Dictionary) -> Dictionary:
	var id := int(s.get("id", 0))
	if not SOFT_PASSIVES.has(id) or not on():
		return s
	var p: Dictionary = SOFT_PASSIVES[id]
	if _views.has(id) and is_same(_views[id][0], s):
		return _views[id][1]
	var v := s.duplicate(true)
	if str(p.name) != "":
		v.name = p.name
	if str(p.desc) != "":
		v.description = "被动\n" + str(p.desc)
	var meta: Dictionary = v.get("meta", {}).duplicate()
	for sid in p.skills:
		meta["SkillPass%04d" % int(sid)] = "%d%%" % int(p.rate)
	v.meta = meta
	# 说明卡读备注里的 <pos=APs text=…>：换成天启篇的效果行
	var note := _APS.sub(str(v.get("note", "")), "", true)
	v.note = note + "<pos=APs text=\\c[1]效果:%s size=18 color=rgba(255,255,255,1) line=false align=0> " % (str(p.text) % int(p.rate))
	_views[id] = [s, v]
	return v

static var _views := {}
static var _APS := RegEx.create_from_string("<pos=APs text=\\\\c\\[1\\]效果:[^>]*>")


# ==== 第二批（交接单「装备栏下一批」，Max 发、Kyo 11-08 规则）：删除栏位物品清理、坐骑管速度先手、神器成长上限 ====
## 三件事都只在天启篇存档生效（on() 为真），原版档、原版对照不变；各一个开关，默认开。
## 数值（坐骑表、神器上限、重抽等级段）在 tianqi_data/gear_table.json，都是占位（draft），不带 4（天启篇数据校验.py 查）。

## A（O-327）：商店不卖删除栏位的防具；随机掉落抽到的换成同品质、同等级段、保留栏位的装备（重抽一次，池空才不给）。
## false＝回到第一批（商店照卖、掉落照给，只是穿不上）。事件、宝箱直接发放的不归这里管（搬图时处理）。
static var CLEAN_DELETED := true
## B（O-328）：坐骑本体只给敏捷百分比与先制几率（按品质查表），原来身上的特性、属性、开战状态在天启篇不算。
## false＝回到第一批（坐骑照原版数据生效，没有表里的加成）。
static var MOUNT_STATS := true
## C（O-329）：心之钢／杰作利维坦、狂妄／杰作无我的阶数、"头顶"的八项加成，算效果时夹上限；存档里的层数、盛名、成长不截。
## false＝回到第一批（无上限，同原版）。
static var ARTIFACT_CAP := true

const TABLE_PATH := "res://modes/xiyou/tianqi_data/gear_table.json"
static var _table: Dictionary = {}


static func table() -> Dictionary:
	if _table.is_empty():
		if XDataFile.missing(TABLE_PATH):  # 发行包里没有（没发行的内容，见 发行内容审计.py）
			return {}
		var f := FileAccess.open(TABLE_PATH, FileAccess.READ)
		if f == null:
			push_error("XTianqiGear: 读不到 " + TABLE_PATH)
			return {}
		var parsed = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			_table = parsed
		else:
			push_error("XTianqiGear: JSON 解析失败 " + TABLE_PATH)
	return _table


## 测试用：清掉缓存，下次重新读文件（反向验证改表后用）
static func reload_table() -> void:
	_table = {}
	_drop_pool = []
	_efabao_specs = {}
	_efabao_recs = {}
	_efabao_views = {}
	_efabao_strip_re = null
	_efabao_strip_re_noshield = null
	_xiandao_armor_rec = []
	_xiandao_state_rec = []
	_xiandao_views = {}
	_elem_amp_table = {}
	_elem_amp_views = {}


# ---- A. 删除栏位的物品不上架、不掉落 ----

## 这件防具（数据库编号）在天启篇的删除栏位上
static func deleted_armor(id: int) -> bool:
	var r := XDB.rec("Armors", id)
	return not r.is_empty() and not ORDER.has(int(r.get("etypeId", 0)))


## T1011 返修 1（P2-1）：3 件在启封保留栏位（戒指 10／腰带 8）但原表防具类型仍为 6（宝物）的装备，
## 启封下统一改为 5（饰品），令栏位、穿戴、镶嵌（护甲片／符石／神文）、掉落详情与图鉴一致；西游档或 CLEAN_DELETED=false 原样。
const TREASURE_TO_ACCESSORY := [3696, 3751, 3770]
static var _acc_fix_cache := {}


static func touches_accessory_atype(id: int) -> bool:
	return CLEAN_DELETED and TREASURE_TO_ACCESSORY.has(id) and on()


static func accessory_atype_rec(id: int, base: Dictionary) -> Dictionary:
	if not touches_accessory_atype(id) or base.is_empty():
		return base
	var hit = _acc_fix_cache.get(id)
	if hit is Array and is_same(hit[0], base):
		return hit[1]
	var out: Dictionary = base.duplicate(false)
	out["atypeId"] = 5
	_acc_fix_cache[id] = [base, out]
	return out


## T1013：启封数据覆盖层修复 4 件原版备注写坏（<Upgrade ArmorEffect> 缺空格致 upgrade 为空）的护甲片
## （269 古代、773 龙皮、275 食人魔、276 飞蛇；275/276 照牌面文字定为最大生命 +40）及 307 神文:焱武器元素误配（1→2 火焰）。
## 不动 generated/ 与转换器，西游档与 ENABLED=false 原样返回。
const UPGRADE_ARMOR_TYPES := [1, 2, 3, 4, 5]
const UPGRADE_ITEM_FIX := {
	269: {"armor": [[3, 12], [5, 12], [0, 60]]},
	773: {"armor": [[3, 8], [5, 8], [0, 50]]},
	275: {"armor": [[2, 2], [3, 8], [5, 8], [0, 40]]},
	276: {"armor": [[4, 2], [3, 8], [5, 8], [0, 40]]},
	307: {"weapon_element": 2},
}
static var _upg_fix_cache := {}


static func touches_upgrade_item(id: int) -> bool:
	return UPGRADE_ITEM_FIX.has(id) and on()


static func upgrade_item_rec(id: int, base: Dictionary) -> Dictionary:
	if not touches_upgrade_item(id) or base.is_empty():
		return base
	var hit = _upg_fix_cache.get(id)
	if hit is Array and is_same(hit[0], base):
		return hit[1]
	var spec: Dictionary = UPGRADE_ITEM_FIX[id]
	var out: Dictionary = base.duplicate(false)
	if spec.has("armor"):
		var effs := []
		for pair in spec.armor:
			effs.append({"op": "param", "param": int(pair[0]), "value": int(pair[1]), "percent": false, "random": false, "signed": true})
		out["upgrade"] = {
			"weapon": [],
			"armor": effs,
			"weaponTypes": [],
			"armorTypes": UPGRADE_ARMOR_TYPES.duplicate(),
			"cost": 1,
			"boost": 1,
			"issues": [],
		}
	elif spec.has("weapon_element") and base.get("upgrade") is Dictionary:
		var upg: Dictionary = (base.upgrade as Dictionary).duplicate(true)
		var we: Array = upg.get("weapon", [])
		if not we.is_empty() and we[0] is Dictionary:
			we[0]["element"] = int(spec.weapon_element)
		out["upgrade"] = upg
	_upg_fix_cache[id] = [base, out]
	return out


## Scene_Shop.prepare 外层（XShopStock.prepare_policy 调）：商品表去掉删除栏位的防具。商品 [种类 0 物品／1 武器／2 防具, 编号, 价格类型, 价格]
static func shop_goods(goods: Array) -> Array:
	if not CLEAN_DELETED or not on():
		return goods
	return goods.filter(func(g): return not (int(g[0]) == 2 and deleted_armor(int(g[1]))))


## 重抽的分组：[品质（七档）, 等级段]
static func drop_group(rec: Dictionary) -> Array:
	var band := maxi(1, int(table().get("drop_reroll", {}).get("level_band", 10)))
	return [XQuality.grade(rec), floori(float(int(rec.get("meta", {}).get("req_level", 0))) / band)]


## 能进重抽池的：保留栏位（不含神器栏）、不是专属（<req_actors>）
static func _reroll_ok(kind: int, rec: Dictionary) -> bool:
	if rec.is_empty() or str(rec.get("name", "")) == "":
		return false
	if XEquipment._req_actors_re.search(str(rec.get("note", ""))) != null:
		return false
	if kind == 2:
		return true
	var etype := int(rec.get("etypeId", 0))
	return ORDER.has(etype) and etype != ARTIFACT


## 全部敌人掉落表里出现过的武器、防具 [种类 2／3, 编号]（掉落种类同 dropItems）：重抽只从「本来就会掉的」里挑，不会掉出任务物、专属物
static var _drop_pool: Array = []
static func drop_pool() -> Array:
	if _drop_pool.is_empty():
		var seen := {}
		var enemies = XDB.table("Enemies")
		for e in (enemies if enemies is Array else []):
			if not e is Dictionary:
				continue
			e = XTianqiAbyss.enemy(e)
			var rows := []
			for d in e.get("dropItems", []):
				if int(d.get("kind", 0)) in [2, 3] and float(d.get("denominator", 0)) > 0:
					rows.append([int(d.kind), int(d.dataId)])
			for x in XBattleLogic._extra_drops(e):
				if int(x.kind) in [2, 3]:
					rows.append([int(x.kind), int(x.id)])
			for r in rows:
				var key := "%d:%d" % r
				if not seen.has(key):
					seen[key] = true
					_drop_pool.append(r)
		_drop_pool.sort()
	return _drop_pool


## 和 rec（删除栏位的防具）同品质、同等级段的保留栏位装备 [[种类, 编号], …]（编号升序，结果可复现）；pool 给数组时代替掉落表（测试用）
static func reroll_pool(rec: Dictionary, pool = null) -> Array:
	var want := drop_group(rec)
	var out := []
	for r in (pool if pool is Array else drop_pool()):
		var other := XDB.rec("Weapons" if int(r[0]) == 2 else "Armors", int(r[1]))
		if _reroll_ok(int(r[0]), other) and drop_group(other) == want and not XTianqiDrop.is_pool_rare(int(r[0]), int(r[1])):  # T099／T830-C2：稀有件不当替补
			out.append(r)
	return out


## 敌人掉落（XBattleLogic.drops_of，屏蔽掉落之前）：删除栏位的防具在同组里重抽一次（roll 每件取一个 0～1 随机数）；池空就不给
static func reroll_drops(drops: Array, roll: Callable, pool = null) -> Array:
	if not CLEAN_DELETED or not on():
		return drops
	var out := []
	for d in drops:
		if int(d.get("kind", 0)) != 3 or not deleted_armor(int(d.id)):
			out.append(d)
			continue
		var cands := reroll_pool(XDB.rec("Armors", int(d.id)), pool)
		if cands.is_empty():
			continue
		var pick: Array = cands[clampi(floori(float(roll.call()) * cands.size()), 0, cands.size() - 1)]
		var nd: Dictionary = d.duplicate()
		nd.kind = int(pick[0])
		nd.id = int(pick[1])
		nd["tianqi_reroll"] = int(d.id)
		out.append(nd)
	return out


# ---- B. 坐骑管速度和先手 ----

static func mount_on() -> bool:
	return MOUNT_STATS and on()


## 这件是天启篇的普通坐骑（坐骑栏的装备；独特坐骑本批不做，以后在表里另列）
static func plain_mount(item) -> bool:
	return item is Dictionary and not item.is_empty() and str(item.get("kind", "")) == "armor" \
		and int(item.get("etypeId", 0)) == MOUNT and mount_on()


## 坐骑按品质（七档 0 普通～6 神话）的一行：{agi, preempt}，都是百分数
static func mount_row(item: Dictionary) -> Dictionary:
	var m: Dictionary = table().get("mount", {})
	var g := clampi(XQuality.grade(item), 0, 6)
	var agi: Array = m.get("agi_pct", [])
	var pre: Array = m.get("preempt_pct", [])
	return {"agi": float(agi[g]) if g < agi.size() else 0.0, "preempt": float(pre[g]) if g < pre.size() else 0.0}


static func mount_of(a) -> Dictionary:
	if a is XActor:
		for e in a.equip_list():
			if plain_mount(e):
				return e
	return {}


## 算能力值、特性用的装备列表（XActor.stat_equips／_param_plus）：普通坐骑原来的特性、属性、开战状态在天启篇不算
static func stat_list(list: Array) -> Array:
	if XTianqiSkills.cards_flag():
		list = list.map(func(e): return XTianqiSkills.gear_view(e))  # 天启篇技能重构：专属法宝、武器换改写视图
	if element_fabaos_on():
		list = list.map(func(e): return element_fabao_view(e))  # 天启篇系别法宝（T442/T790）：老档已有实例去原版特性/标签，只留本系或治疗 +10%
	if xiandao_pouxu_on():
		list = list.map(func(e): return xiandao_view(e))  # T790（D347）：仙道模式 5198 方案 1 破虚视图
	if elem_amp_on():
		list = list.map(func(e): return elem_amp_view(e))  # T451：通用武器（5～50%）与保留栏位普通防具（5～20%）元素/物理增幅按档重调
		list = armor_elem_capped(list)  # T532：普通防具本体元素伤全身合计 ≤ +20%（每系各算，武器全额不进）
	list = list.filter(func(e): return not plain_mount(e)) if mount_on() else list  # 普通坐骑原来的特性不算（先滤，宝珠名额不让它占）
	list = XTianqiRunewords.views(list)  # T675（2K）：老档符石 xparam 与原版符文模板读时剥离（存档不改写）
	if not XTianqiOrbs.on():
		return list
	return XTianqiOrbs.views(list)  # T518：宝珠新表读时换表（普通坐骑先滤掉，不占同族／同属性名额；存档不改写）


## Game_Actor.param 包装（专属模块、心钢、狂妄、小猫剑圣之后，云裳夹值之前）：坐骑的敏捷百分比
static func param(a, i: int, v: float) -> float:
	if i != 6 or not mount_on():
		return v
	var m := mount_of(a)
	if m.is_empty():
		return v
	return roundf(v * (1.0 + float(mount_row(m).agi) / 100.0))


## 全队坐骑先制几率（0～1）：上场成员（battle_members，助力位不算）身上坐骑取最高一件，不相加
static func mount_preempt(s: XState) -> float:
	if not mount_on() or s == null:
		return 0.0
	var best := 0.0
	for a in s.battle_members():
		var m := mount_of(a)
		if not m.is_empty():
			best = maxf(best, float(mount_row(m).preempt))
	return best / 100.0


## 随机遇敌的先制率（XBattleLogic.roll_encounter，XPreempt.rates 之后）：加上坐骑先制，加完不超过总上限；
## 原来的先制率已经超过上限的不往下压（上限只管坐骑加出来的部分）。偷袭率不变。
static func apply_preempt(s: XState, rate: Dictionary) -> Dictionary:
	var bonus := mount_preempt(s)
	if bonus <= 0.0:
		return rate
	var cap := float(table().get("mount", {}).get("preempt_cap_pct", 33)) / 100.0
	rate.pre = maxf(float(rate.pre), minf(float(rate.pre) + bonus, cap))
	return rate


# ---- C. 神器成长上限 ----

static func cap_on() -> bool:
	return ARTIFACT_CAP and on()


static func _cap(key: String) -> float:
	return float(table().get("artifact_cap", {}).get(key, 0))


static func _cap_or(key: String, fallback: float) -> float:
	var c: Dictionary = table().get("artifact_cap", {})
	return float(c.get(key, fallback)) if c.has(key) else fallback


## 是否五件成长神器（心之钢、杰作利维坦、狂妄、杰作无我、"头顶"）
static func is_growth_artifact(item) -> bool:
	if not (item is Dictionary) or item.is_empty() or _kind(item) == "weapon":
		return false
	return XHeartsteel.is_gear(item) or XHubris.is_gear(item) or XDemonCrown.is_gear(item)


## 当前存档最高到达层（变量 20）对应的楼层阶上限：floor(最高到达层 ÷ 3)（附表五、D290 21⑤）
static func artifact_floor_stage(s: XState = null) -> int:
	var st := s if s != null else XState.current
	if st == null:
		return 0
	var div := maxi(1, int(_cap_or("stage_floor_div", 3.0)))
	var top_f := maxi(0, int(st.variable(20)))
	return floori(float(top_f) / float(div))


## 心之钢／杰作利维坦的有效阶数：min(实际阶, floor(最高到达层 ÷ 3), 表上限 10)
static func heart_stage(n: int) -> int:
	if not cap_on():
		return n
	var cap := int(_cap("heartsteel_stage"))
	if cap <= 0:
		return n
	return mini(maxi(0, n), mini(cap, artifact_floor_stage()))


## 狂妄／杰作无我的有效阶数：min(实际阶, floor(最高到达层 ÷ 3), 表上限 10)
static func hubris_stage(n: int) -> int:
	if not cap_on():
		return n
	var cap := int(_cap("hubris_stage"))
	if cap <= 0:
		return n
	return mini(maxi(0, n), mini(cap, artifact_floor_stage()))


## 心之钢／杰作利维坦每阶生命倍率增量（天启篇 0.05，西游档／回退 0.1）
static func heart_step() -> float:
	if not cap_on():
		return 0.1
	return _cap_or("heartsteel_step_pct", 5.0) / 100.0


## 狂妄／杰作无我每阶扬名物攻倍率增量（天启篇 0.01，西游档／回退 0.1）
static func hubris_step() -> float:
	if not cap_on():
		return 0.1
	return _cap_or("hubris_step_pct", 1.0) / 100.0


## 狂妄／杰作无我物防穿透率（天启篇读表 10%／15%，西游档／回退由调用方传原值 0.18／0.27）
static func hubris_pierce(ataraxia: bool, fallback := 0.18) -> float:
	if not cap_on():
		return fallback
	return _cap_or("ataraxia_pierce_pct" if ataraxia else "hubris_pierce_pct", 15.0 if ataraxia else 10.0) / 100.0


## "头顶"的有效八项加成（百分数）
static func crown_bonus(b: float) -> float:
	return minf(b, _cap("crown_bonus_pct")) if cap_on() and _cap("crown_bonus_pct") > 0.0 else b


## 说明行后缀：成长到了表上限（且楼层已放开到表上限）时「（已达上限）」；key 是 artifact_cap 里的键。
## 楼层夹阶（实阶高过 floor(最高层÷3)）不算「已达上限」，说明改走 floor_locked 那一行（T678 R1 P3-1）
const CAP_TEXT := "（已达上限）"
const FLOOR_LOCK_TEXT := "更高楼层解锁生效阶数，已累计层数保留"
static func cap_note(key: String, raw: float) -> String:
	if not cap_on():
		return ""
	var cap := _cap(key)
	if cap <= 0.0:
		return ""
	if key == "heartsteel_stage" or key == "hubris_stage":
		return CAP_TEXT if raw >= cap and artifact_floor_stage() >= int(cap) else ""
	return CAP_TEXT if raw >= cap else ""


## 心钢／盛名的实阶被楼层阶上限 floor(最高层÷3) 压住（压住的那几阶等楼层更高才生效）
static func floor_locked(key: String, raw: float) -> bool:
	if not cap_on() or not (key == "heartsteel_stage" or key == "hubris_stage"):
		return false
	var cap := _cap(key)
	if cap <= 0.0:
		return false
	var floor_cap := artifact_floor_stage()
	return floor_cap < int(cap) and raw > float(floor_cap)


# ---- D. 装备八项 effective_params（T104：基础数值重构 v0.4 第五节第 1、6 条，第七节第 2 条「装备八项」那一行）----
## 只认期四总开关 XTianqiBase.on()（关着、西游档一律返回实例原来的 params，同一个数组、逐字节不变）。
## 开着、而且这件读表（applies）时：
##   有效八项 ＝ 新底子 ＋ 换算比 ×（词缀固定属性 ＋ 镶嵌固定值 ＋ 宝珠固定值 ＋ 吸取特效加的属性） ［＋ 差值退路］
##   - 新底子：标准线(折算等级, 这一项) × 部位系数 × 品质系数；折算等级＝1＋装备等级×98÷90（等级＝<req_level>，夹在 0～90）。
##     主攻给物攻还是魔攻看原版那件（模板）物攻、魔攻哪个高，一样高各给一半；魔法上限表里没有部位系数，底子为 0。
##     七印装备（实例带 qiyin 标记）照同一张表，武器和真印再 ×weapon_and_true_seal_mult。
##   - 词缀固定属性＝XGear.affix_template（底装备＋affixIds 各词缀＋备注参数）－底装备模板，按记录重拼，不倒推。
##   - 镶嵌固定值按 upgrades 历史从物品数据重算（百分比按底装备算，同 XGearUpgrade.apply_effects）；宝珠按孔里的宝珠重算固定加减。
##   - 符文之语加的八项按 XRunewords.template_id 找回模板重算，当固定加值乘换算比（T082；认不出的才走差值退路）。
##   - 差值退路（稿第五节第 6 条）：实例 params 里剩下的（镶嵌随机值、认不出的符文之语、其它没记录的成长）只有在镶嵌历史里有随机项、
##     或者有认不出的符文之语时才算，乘换算比后夹在新底子的 ±10% 以内；都没有时剩下的就是生成浮动，天启篇不算。
## 只在内存里算，装备实例一个字节不改、不写存档。按 instanceId 缓存，实例的八项、镶嵌、词缀、等级、品质变了就重算。
const GEAR_BASE_PATH := "res://modes/xiyou/tianqi_data/gear_base.json"
## 八项 → 换算比表的列（魔法跟生命同一列：标准线两者都是 ×25）
const RATIO_COLS := ["hp", "hp", "atk", "def", "atk", "def", "agi", "luk"]
## 八项 → 部位系数的键（魔法没有，物攻／魔攻都读主攻 atk，物防／魔防都读 def）
const SLOT_COLS := ["hp", "", "atk", "def", "atk", "def", "agi", "luk"]
const RESID_BAND := 0.1
static var _gb: Dictionary = {}
static var _gb_slots: Dictionary = {}
static var _eff_cache: Dictionary = {}
static var _orb_res: Array = []


static func gear_base() -> Dictionary:
	if _gb.is_empty():
		_gb = {}
		_gb_slots = {}
		if XDataFile.missing(GEAR_BASE_PATH):  # 发行包没有 tianqi_data
			return _gb
		var f := FileAccess.open(GEAR_BASE_PATH, FileAccess.READ)
		var parsed = JSON.parse_string(f.get_as_text()) if f != null else null
		if not parsed is Dictionary:
			push_error("XTianqiGear: 读不到 " + GEAR_BASE_PATH)
			return _gb
		_gb = parsed
		for k in _gb.get("slots", {}):
			var row: Dictionary = _gb.slots[k]
			_gb_slots[int(row.get("etype", 0))] = row
	return _gb


## 测试用：清表和缓存
static func clear_effective_cache() -> void:
	_gb = {}
	_gb_slots = {}
	_eff_cache = {}
	_fabao_main = {}
	_efabao_specs = {}
	_efabao_recs = {}
	_efabao_views = {}
	_efabao_strip_re = null
	_efabao_strip_re_noshield = null
	_xiandao_armor_rec = []
	_xiandao_state_rec = []
	_xiandao_views = {}
	_elem_amp_table = {}
	_elem_amp_views = {}


## 这件装备在当前状态下读不读新底子（总开关开着、天启篇存档；武器／防具；部位 1～10 且不在例外里；有等级需求和品质标记；不是天启篇奖励装备）
static func applies(item) -> bool:
	if not (item is Dictionary) or not XTianqiBase.on():
		return false
	if _kind(item) == "" or item.has(XTianqiRewards.FIELD):
		return false
	gear_base()
	var etype := int(item.get("etypeId", 0))
	var ex: Dictionary = _gb.get("exceptions", {})
	if not _gb_slots.has(etype) or (ex.get("etypes", []) as Array).has(float(etype)) or (ex.get("ids", []) as Array).has(float(item.get("base", item.get("id", 0)))):
		return false
	return _req_text(item).is_valid_int() and XQuality.has_quality(item)


## 【T164·D191】补等级覆盖表（gear_base.json level_override）：8 件原版没写 req_level 字段的真装备。开关 LEVEL_OVERRIDE，关着回原样。
## direct：补成这个等级，整件读新底子（秘火 40、超能螺丝刀 40、传承：巨灵大斧 15——说明文字里本来就写着）；
## gem_only：只给宝石算光耀度用的等级（80），装备自身八项不读新表、数值不变，只有宝石那份固定加值按 80 级换算比放大；
## keep_params：direct 里这几列保持原版实例值（巨灵大斧敏捷 −20 的惩罚）。传家宝×2 不在表里（占位，不补）。键 "weapon:1385"＝种类:底装备号
static var LEVEL_OVERRIDE := true


static func _ov_key(item: Dictionary) -> String:
	return "%s:%d" % [_kind(item), int(item.get("base", item.get("id", 0)))]


static func _ov(item: Dictionary, group: String):
	if not LEVEL_OVERRIDE or _kind(item) == "":
		return null
	var t = gear_base().get("level_override", {}).get(group, {})
	return t.get(_ov_key(item)) if t is Dictionary else null


## 有效的等级文字：实例自己的 req_level；没有就看 direct 覆盖表
static func _req_text(item: Dictionary) -> String:
	var t := str(item.get("meta", {}).get("req_level", "")).strip_edges()
	if t.is_valid_int():
		return t
	var o = _ov(item, "direct")
	return str(int(o)) if o != null else t


## 只给宝石用的等级（gem_only）；没有返回 -1
static func gem_only_level(item) -> int:
	if not (item is Dictionary) or not XTianqiBase.on() or item.has(XTianqiRewards.FIELD) or applies(item):
		return -1
	var o = _ov(item, "gem_only")
	return int(o) if o != null else -1


## 宝石固定加值要不要按换算比放大：读表的装备，或表里「只给宝石用等级」的装备
static func gem_applies(item) -> bool:
	return applies(item) or gem_only_level(item) >= 0


## 统一入口：所有读装备八项的地方都走它。不读表时返回实例原来的 params（同一个数组，别改它）
static func effective_params(item: Dictionary) -> Array:
	if cap_on() and is_growth_artifact(item):  # T678（3E，D290 21①）：成长神器原版白板读时归零，不改写存档实例
		return _growth_without_whiteboard(item)
	if xiandao_pouxu_on() and is_xiandao_armor(item):  # T790（D347）：仙道模式 5198 破虚白板归零
		return _xiandao_without_whiteboard(item)
	if not XTianqiBase.PHASE4:
		return item.get("params", [])
	if not applies(item):
		return _gem_only_params(item) if gem_only_level(item) >= 0 else item.get("params", [])
	var id := str(item.get("instanceId", ""))
	var c = _eff_cache.get(id) if id != "" else null
	if c != null and _eff_fresh(c, item):
		return c.out
	var out := _compute(item)
	if id != "":
		if _eff_cache.size() > 512:
			_eff_cache.clear()
		var p: Array = item.get("params", [])
		_eff_cache[id] = {"pref": p, "p": p.duplicate(), "un": (item.get("upgrades", []) as Array).size(),
			"aff": item.get("affixIds"), "meta": _req_text(item) + "|" + str(item.get("meta", {}).get("quality", "")),
			"orb": JSON.stringify(item.get("augmentSlotItems", [])), "out": out}
	return out


## T678：成长神器八项＝原来那一路的读数 − 本件底子（模板 params，即原版白板）；词条、镶嵌、宝珠等加在白板之上的照留
static func _growth_without_whiteboard(item: Dictionary) -> Array:
	var cur: Array = _gem_only_params(item) if gem_only_level(item) >= 0 else item.get("params", [])
	var b := XGear.template(_kind(item), int(item.get("base", item.get("id", 0))))
	var bp: Array = b.get("params", []) if not b.is_empty() else []
	var out := []
	for i in 8:
		var v := float(cur[i]) if i < cur.size() else 0.0
		out.append(v - (float(bp[i]) if i < bp.size() else 0.0))
	return out


## 一项（不读表时同 float(params[i])）
static func param_of(item: Dictionary, i: int) -> float:
	var p := effective_params(item)
	return float(p[i]) if i >= 0 and i < p.size() else 0.0


## 固定加值（词缀、镶嵌、宝珠）在这件装备上的换算比；不读表时 1
static func flat_ratio(item, i: int) -> float:
	if not gem_applies(item):
		return 1.0
	return _ratio(_level(item), i)


## 光耀 100% 时的换算比＝80 级那一行；CAP_80 关着返回 1（显示回到「基础值」口径）
static func full_ratio(i: int) -> float:
	return _ratio(CAP_LEVEL, i) if CAP_80 else 1.0


static func _eff_fresh(c: Dictionary, item: Dictionary) -> bool:
	var p: Array = item.get("params", [])
	if not is_same(c.pref, p) or c.p != p or not is_same(c.aff, item.get("affixIds")):  # 不比对象本身：卡的改写视图（XTianqiSkills.gear_view）每次是新的浅拷贝，八项、词缀数组和本体是同一个
		return false
	if c.un != (item.get("upgrades", []) as Array).size():
		return false
	var meta: Dictionary = item.get("meta", {})
	if c.meta != _req_text(item) + "|" + str(meta.get("quality", "")):
		return false
	return c.orb == JSON.stringify(item.get("augmentSlotItems", []))


static func _kind(item: Dictionary) -> String:
	var k := str(item.get("kind", ""))
	if k == "weapon" or k == "armor":
		return k
	if item.has("wtypeId"):
		return "weapon"
	if item.has("atypeId"):
		return "armor"
	return ""


static func _level(item: Dictionary) -> int:
	var r := gear_base().get("level_map", {}).get("equip_level_range", [0, 90]) as Array
	var t := _req_text(item)
	var lv := int(t) if t.is_valid_int() else maxi(gem_only_level(item), 0)
	return clampi(lv, int(r[0]), int(r[1]))


## 【T164·D190】换算比取表时装备等级夹到 CAP_LEVEL（80）：光耀度最高 100%，超 80 级的特例（81、99、100 级共 5 件）按 80 级算固定加值。
## CAP_80 关掉回原样（读到 90 级）。只影响词缀／强化／镶嵌／宝珠的固定加值，不影响新底子（new_base 仍按原等级折算）
static var CAP_80 := true
const CAP_LEVEL := 80


static func _ratio(level: int, i: int) -> float:
	if CAP_80:
		level = mini(level, CAP_LEVEL)
	var row = gear_base().get("ratio", {}).get(str(level), {})
	return float(row.get(RATIO_COLS[i], 1.0)) if row is Dictionary else 1.0


## 七印装备的底子倍率：武器、真印 ×1.1，其余 1；不是七印 0
static func _qiyin_mult(item: Dictionary) -> float:
	var m := XTianqiQiyinEffects.mark_of(item)
	if m.is_empty():
		return 0.0
	if str(m.get("kind", "")) == "weapon" or bool(m.get("true_seal", false)):
		return float(gear_base().get("qiyin", {}).get("weapon_and_true_seal_mult", 1.0))
	return 1.0


## T163（D187，Kyo 11-17「直接修法宝」）：法宝读表——成长满时相当于半件同级装备（gear_base.json 的 fabao 节）。
## 开着（PHASE4＋天启篇存档）时 XActor.magic_param 改问这里：
##   攻击、生命 ＝ 标准线(1＋折算装备等级×98÷90, 这一项) × share × 法宝自己的品质系数；折算装备等级＝法宝等级×80÷99（99 级＝80 级装备）。
##   攻击给物攻还是魔攻看原版每级成长哪个大；一样大（含都为 0）两项都给。魔法、双防、敏捷、幸运不给。
## 法宝等级照旧受 XMagicWeapon.FLOOR_CAP 封顶（读表只把「等级 → 属性」换掉）。三法宝 60 级成长翻倍（XThreeGrowth）在读表时不算。
## 回退：`XTianqiGear.FABAO_TABLE = false`（照原版每级成长）。
static var FABAO_TABLE := true
static var _fabao_main := {}


## 只认法宝栏（etypeId 13，同 XTianqiAffixRoll）：别的栏带 Magic Weapon 备注的不读表（T163 甲核 P3-1）
static func fabao_applies(item) -> bool:
	return FABAO_TABLE and XTianqiBase.PHASE4 and item is Dictionary and XMagicWeapon.is_magic(item) and int(item.get("etypeId", 0)) == 13 \
		and XTianqiBase.on() and gear_base().has("fabao")


## 读表时这件法宝第 i 项给多少（不读表的项 0）；lv＜0 时 0
static func fabao_param(item: Dictionary, i: int) -> float:
	if i != 0 and i != 2 and i != 4:
		return 0.0
	var lv := float(XEquipmentView.level(item))
	if lv < 0.0:
		return 0.0
	var fb: Dictionary = gear_base().get("fabao", {})
	var base_id := int(item.get("base", item.get("id", 0)))
	var kind_s := str(item.get("kind", ""))
	if kind_s == "":
		kind_s = _kind(item)
	if i != 0:
		var ms := element_fabao_main_stat(kind_s, base_id)
		if ms == "atk":
			if i != 2:
				return 0.0
		elif ms == "mat":
			if i != 4:
				return 0.0
		else:
			var key := kind_s + ":" + str(base_id)
			if not _fabao_main.has(key):
				var rec := XDB.rec("Weapons" if kind_s == "weapon" else "Armors", base_id)
				var g := XPower.magic_growth(rec if not rec.is_empty() else item)
				_fabao_main[key] = [g[2] >= g[4], g[4] >= g[2]]
			if not _fabao_main[key][0 if i == 2 else 1]:
				return 0.0
	var eq_lv := minf(lv, float(fb.get("full_level", 99))) * float(fb.get("equip_level_at_full", 80)) / float(fb.get("full_level", 99))
	var conv := 1.0 + eq_lv * 98.0 / 90.0
	var grade := float(_gb.get("grades", {}).get(XTianqiAffixRoll.QUALITY_KEYS[clampi(XQuality.grade(item), 0, 6)], 1.0))
	if XTianqiJinran.ENABLED and item.has(XTianqiJinran.FIELD):  # 法宝浸染（T598 J2，稿 4.1 C 案）：本命＝原品质百分数×品阶倍率÷100（整数向下取整）
		grade = XTianqiJinran.item_coef_pct(item, roundi(grade * 100.0)) / 100.0
	var share := float(fb.get("share", {}).get("hp" if i == 0 else "atk", 0.0))
	return floorf(XTianqiBase.line(conv, XTianqiBase.STATS[i]) * share * grade)


## 原版副属性留的那一小份（D182，Kyo 11-17：主属性的 10%～15%，T082 量 K 时定数；gear_base.json 的 sub_stat.ratio）；表里没有按 0（不留）
static func sub_ratio() -> float:
	var sub = gear_base().get("sub_stat", {})
	return float(sub.get("ratio", 0.0)) if sub is Dictionary else 0.0


## 新底子（第五节第 1 条）。ref：判主攻用的原版八项（模板）。
## D182：部位表里没有、原版这一项又不为零的（匕首的敏捷、法袍的魔法、物理武器上的魔攻等）给一小份：
## 标准线(这一项) × 本部位最大的部位系数 × 品质 × sub_stat.ratio，正负随原版。七印装备（实例八项是占位）不给
static func new_base(item: Dictionary, ref: Array = []) -> Array:
	gear_base()
	var lv := _level(item)
	var conv := 1.0 + float(lv) * 98.0 / 90.0
	var grade := float(_gb.get("grades", {}).get(XTianqiAffixRoll.QUALITY_KEYS[clampi(XQuality.grade(item), 0, 6)], 1.0))
	var slot: Dictionary = _gb_slots.get(int(item.get("etypeId", 0)), {})
	var mult := _qiyin_mult(item)
	if mult == 0.0:
		mult = 1.0
	if ref.size() < 8:
		ref = item.get("params", [0, 0, 0, 0, 0, 0, 0, 0])
	var atk := float(ref[2])
	var mat := float(ref[4])
	var share := [1.0, 1.0, 1.0 if atk > mat else (0.5 if atk == mat else 0.0), 1.0, 1.0 if mat > atk else (0.5 if atk == mat else 0.0), 1.0, 1.0, 1.0]
	var sub := 0.0 if _qiyin_mult(item) != 0.0 else sub_ratio()
	var k_main := 0.0
	for col in ["atk", "hp", "def", "agi", "luk"]:
		k_main = maxf(k_main, float(slot.get(col, 0.0)))
	var out := []
	for i in 8:
		var col: String = SLOT_COLS[i]
		var k := float(slot.get(col, 0.0)) if col != "" else 0.0
		var v := XTianqiBase.line(conv, XTianqiBase.STATS[i]) * k * grade * float(share[i]) * mult
		if v == 0.0 and sub > 0.0 and float(ref[i]) != 0.0:
			v = XTianqiBase.line(conv, XTianqiBase.STATS[i]) * k_main * grade * sub * signf(float(ref[i]))
		out.append(v)
	return out


## 符文之语加的八项（T082，T104 小A 核第 3 条：按 XRunewords.template_id 找回做成时加的那件模板，替代差值退路的 ±10% 夹值）。
## 认不出（名字对不上任何对这件装备有模板的配方）返回空，调用方退回差值退路
static func runeword_params(item: Dictionary) -> Array:
	if XTianqiRunewords.on():
		if item.has("_rw_legacy_params") or str(item.get("runewordName", "")) != "" or not (item.get("runewords", []) as Array).is_empty():
			return [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		return []
	var name := str(item.get("runewordName", ""))
	if name == "":
		return []
	var kind := _kind(item)
	var probe := item
	if str(item.get("kind", "")) != kind:
		probe = item.duplicate()
		probe["kind"] = kind
	for r in XDB.table("Runewords"):
		if not r is Dictionary:
			continue
		var tid := XRunewords.template_id(r, probe)
		if tid == 0:
			continue
		var tpl := XDB.rec("Weapons" if kind == "weapon" else "Armors", tid)
		if str(tpl.get("name", "")) == name:
			return tpl.get("params", [])
	return []


## 宝珠孔里各宝珠的固定加减（<Augment Attach> 的「属性: ±N」行，同 XRaceBattle.weapon_body 的认法）
static func orb_fixed(eq: Dictionary) -> Array:
	var out := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var slots: Array = eq.get("augmentSlots", [])
	var held: Array = eq.get("augmentSlotItems", [])
	if held.is_empty():
		return out
	if _orb_res.is_empty():
		for n in XRaceBattle.BODY_NAMES:
			_orb_res.append(RegEx.create_from_string("(?i)^" + n + "\\s*:\\s*([+-]\\d+)$"))
	for i in held.size():
		var gem := XOrbs.gem_in_slot(eq, i)
		var type := str(slots[i] if i < slots.size() else "").to_upper().strip_edges()
		if gem.is_empty() or type == "":
			continue
		for line in XOrbs.parse(gem).attach.get(type, []):
			for p in 8:
				var m: RegExMatch = _orb_res[p].search(str(line).strip_edges())
				if m:
					out[p] += float(m.get_string(1))
	return out


## 镶嵌历史里的固定值（随机项不算，has_random 记下来）。base：底装备数据库原件（百分比项按它算）；cur：判 current 项用的八项
## T675（2K 符石过渡）：天启篇开启 STONE_TRANSITION 时，符石（280～305）的固定属性不计入 fixed；老档已写入 params 的符石份额另记 stripped 供 resid 扣除。
static func upgrade_fixed(item: Dictionary, cur: Array) -> Dictionary:
	var out := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var stripped := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var rnd := false
	var kind := _kind(item)
	var base := XDB.rec("Weapons" if kind == "weapon" else "Armors", int(item.get("base", 0)))
	var strip_stones := XTianqiRunewords.stone_transition_on()
	for u in item.get("upgrades", []):
		var uid := int(u.get("item", 0)) if u is Dictionary else 0
		var is_stone := strip_stones and XTianqiRunewords.is_rune_stone(uid)
		var no_stat := u is Dictionary and bool(u.get("no_stat", false))
		var data := XGearUpgrade.rule(XDB.rec("Items", uid))
		for effect in data.get(kind, []):
			if str(effect.get("op", "")) != "param":
				continue
			if bool(effect.get("random", false)):
				if not is_stone:
					rnd = true
				continue
			var ids: Array = range(8) if effect.param is String else [int(effect.param)]
			for i in ids:
				if effect.param is String and effect.param == "current" and float(cur[i]) + out[i] + stripped[i] == 0.0:  # 同 XGearUpgrade.apply_effects：看镶到这一步时的当前值（前面已镶的固定值算进去）
					continue
				var n := float(effect.value)
				if bool(effect.get("percent", false)):
					n *= float(base.get("params", [0, 0, 0, 0, 0, 0, 0, 0])[i]) / 100.0
				if is_stone:
					if not no_stat:
						stripped[i] += n
				else:
					out[i] += n
	return {"fixed": out, "random": rnd, "stripped": stripped}


## ---- T164 光耀度（D186）：只读取值，不改上面任何算式 ----
## 这件装备上宝石类固定值的「基础值」八项（镶嵌固定值＋符文之语＋宝珠固定加减，不含词缀、随机镶嵌、吸取），
## 正是 _compute 里乘换算比的那三项；实际值＝换算比×基础值。不读表（关着、不适用）返回八个 0
static func gem_base(item) -> Array:
	var out := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	if not XTianqiBase.PHASE4 or not gem_applies(item):
		return out
	var src: Dictionary = item
	if item.has(XAffixAbsorb.VIEW_FLAG):
		var raw = XAffixAbsorb.real(item)
		if raw is Dictionary and not is_same(raw, item):
			src = raw
	var orb := orb_fixed(src)
	var qiyin := _qiyin_mult(src) != 0.0
	var b := {} if qiyin else XGear.template(_kind(src), int(src.get("base", src.get("id", 0))))
	if qiyin or b.is_empty():
		return orb
	var t := XGear.affix_template(src, b)
	var tp: Array = t.get("params", b.get("params", [])) if not t.is_empty() else b.get("params", src.get("params", []))
	var up := upgrade_fixed(src, tp)
	var rw := runeword_params(src)
	for i in 8:
		out[i] = float(up.fixed[i]) + float(orb[i]) + (float(rw[i]) if rw.size() >= 8 else 0.0)
	return out


## 一组 <Augment Attach> 行（某类型下）的固定加减八项（同 orb_fixed 的认法；镶嵌预览用，宝珠还没镶进去）
static func orb_lines_fixed(lines: Array) -> Array:
	var out := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	if _orb_res.is_empty():
		for n in XRaceBattle.BODY_NAMES:
			_orb_res.append(RegEx.create_from_string("(?i)^" + n + "\\s*:\\s*([+-]\\d+)$"))
	for line in lines:
		for p in 8:
			var m: RegExMatch = _orb_res[p].search(str(line).strip_edges())
			if m:
				out[p] += float(m.get_string(1))
	return out


## 某一个宝珠孔的固定加减（同 orb_fixed 的认法，只算这一孔）
static func orb_slot_fixed(eq: Dictionary, slot: int) -> Array:
	var out := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var slots: Array = eq.get("augmentSlots", [])
	var gem := XOrbs.gem_in_slot(eq, slot)
	var type := str(slots[slot] if slot >= 0 and slot < slots.size() else "").to_upper().strip_edges()
	if gem.is_empty() or type == "":
		return out
	if _orb_res.is_empty():
		for n in XRaceBattle.BODY_NAMES:
			_orb_res.append(RegEx.create_from_string("(?i)^" + n + "\\s*:\\s*([+-]\\d+)$"))
	for line in XOrbs.parse(gem).attach.get(type, []):
		for p in 8:
			var m: RegExMatch = _orb_res[p].search(str(line).strip_edges())
			if m:
				out[p] += float(m.get_string(1))
	return out


static func _compute(item: Dictionary) -> Array:
	var out := _compute_core(item)
	var keep = _ov(item, "keep_params")
	if keep is Array:   # D191：这几列保持原版实例值（巨灵大斧敏捷 −20）
		var raw: Dictionary = item
		if item.has(XAffixAbsorb.VIEW_FLAG):
			var real = XAffixAbsorb.real(item)
			if real is Dictionary and not is_same(real, item):
				raw = real
		var p: Array = raw.get("params", [])
		for c in keep:
			if int(c) >= 0 and int(c) < 8 and int(c) < p.size():
				out[int(c)] = float(p[int(c)])
	return out


## D191 gem_only：自身八项原样，宝石固定加值（镶嵌、宝珠、符文之语）在原值里已按 1 倍算过，这里补到换算比倍：params＋(换算比−1)×宝石基础值
static func _gem_only_params(item: Dictionary) -> Array:
	var base: Array = item.get("params", [])
	if base.size() < 8:
		return base
	var gb := gem_base(item)
	var out := []
	for i in 8:
		out.append(roundf(float(base[i]) + (_ratio(_level(item), i) - 1.0) * float(gb[i])))
	return out


static func _compute_core(item: Dictionary) -> Array:
	var src := item
	var absorb := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	if item.has(XAffixAbsorb.VIEW_FLAG):  # 吸取视图：本体照算，视图多出来的（吸取的特效属性）当固定加值
		var raw = XAffixAbsorb.real(item)
		if raw is Dictionary and not is_same(raw, item):
			src = raw
			for i in 8:
				absorb[i] = float(item.params[i]) - float(raw.params[i])
	var params: Array = src.get("params", [0, 0, 0, 0, 0, 0, 0, 0])
	var lv := _level(src)
	var orb := orb_fixed(src)
	var qiyin := _qiyin_mult(src) != 0.0
	var b := {} if qiyin else XGear.template(_kind(src), int(src.get("base", src.get("id", 0))))
	var t := {} if qiyin or b.is_empty() else XGear.affix_template(src, b)
	var bp: Array = b.get("params", params) if not b.is_empty() else params
	var main := XTianqiBreaker.refine_main(src)  # T881：精铸旧兵主涨变招吃的那种攻击，另一种不涨
	var ref := bp
	if main > 0:
		ref = bp.duplicate()
		ref[main] = maxf(float(bp[2]), float(bp[4]))
		ref[6 - main] = 0.0
	var nb := new_base(src, ref)
	var out := []
	if qiyin or b.is_empty():
		# 七印装备：实例八项是占位（底表填 1），只有宝珠是后加的；底装备找不到的退回只换底子
		for i in 8:
			var v: float = float(nb[i]) + _ratio(lv, i) * (float(orb[i]) + float(absorb[i]))
			out.append(roundf(maxf(0.0, v) if float(params[i]) >= 0.0 else v))
		return out
	var tp: Array = t.get("params", bp) if not t.is_empty() else bp
	var up := upgrade_fixed(src, tp)
	var rw := runeword_params(src)
	if rw.size() < 8:
		rw = []
	var keep := bool(up.random) or (rw.is_empty() and (src.has("runewordName") or not (src.get("runewords", []) as Array).is_empty()))
	var leg_rw: Array = XTianqiRunewords.legacy_params(src) if (keep and XTianqiRunewords.on()) else []
	var up_strip: Array = up.get("stripped", [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	for i in 8:
		var r := _ratio(lv, i)
		var affix := float(tp[i]) - float(bp[i])
		var rwi := float(rw[i]) if not rw.is_empty() else 0.0
		var fixed: float = affix + float(up.fixed[i]) + float(orb[i]) + rwi
		var v: float = float(nb[i]) + r * (fixed + float(absorb[i]))
		if keep and main > 0 and i == 6 - main:
			pass  # 不涨的那一项底子是 0，出厂浮动也不留
		elif keep:
			var leg_rwi := float(leg_rw[i]) if leg_rw.size() >= 8 else 0.0
			var resid: float = float(params[i]) - float(tp[i]) - float(up.fixed[i]) - float(up_strip[i]) - float(orb[i]) - rwi - leg_rwi
			if float(nb[i]) == 0.0:  # 新底子为 0 的项（MP、副属性）：没有「±10%」可夹，符文之语／随机石加的数照比例放行（T148，T104 小A P3）
				v += r * resid
			else:
				var band: float = absf(float(nb[i])) * RESID_BAND
				v += clampf(r * resid, -band, band)
		out.append(roundf(maxf(0.0, v) if float(params[i]) >= 0.0 else v))
	return out


# ==== E. 系别法宝归法宝线（T442 / T013-1a，养成线方案 v0.3 第三节第 9 条）====
## 开关（T442）：true＝天启篇存档里 12 把系别法宝（原 4543～4552＋表外水 8101／风 8102）去掉原版全属性倍率（特性 21）、
## 暴击命中（特性 22）、再动（特性 61）、攻击次数（特性 34）、抗性/受治疗倍率（特性 11）与大额增伤/终伤/爆伤/穿透标签，
## 只留本系或治疗 +10%、FABAO_TABLE 成长与 1 条通用法宝光环；4548 改名「森罗灵剑」避免与风系冲突（标待小A·文字审）。
## false＝回退（4543～4552 照原版，8101／8102 不存在）。西游档恒不生效。
static var ELEMENT_FABAOS := true
## T790（D347 Kyo 12-09 事项 150）三块独立回退开关（仅 XTianqi.active 生效，西游档恒不生效）：
## 1) YONGZHE_PLAN_C：勇者神剑 4543 方案 C（留神话 2.0×/+10% 物理伤，取消光环、F28 上架、70 级、300 碎片、限购 1 把）；false＝回退改前。
static var YONGZHE_PLAN_C := true
## 2) EFABAO_PLAN_A：同店另外 11 把系别法宝方案 A（史诗 quality:4 1.2×、单主攻、保留 +10% 与光环）；false＝回退改前（神话 2.0×、双攻全满）。
static var EFABAO_PLAN_A := true
## 3) EFABAO_STRIP_SHIELD：厚土盾剑 4546 剥离原版 <ShieldEffect:150>；false＝回退改前（漏剥 +150% 护盾）。
static var EFABAO_STRIP_SHIELD := true
const YONGZHE_ID := 4543
const EFABAO_VER := 3
static var _efabao_specs: Dictionary = {}
static var _efabao_recs: Dictionary = {}
static var _efabao_views: Dictionary = {}
static var _efabao_strip_re: RegEx = null
static var _efabao_strip_re_noshield: RegEx = null
static var _efabao_re_aps := RegEx.create_from_string("<pos=APs text=\\\\c\\[1\\]特效[^>]*>\\r?\\n?")
static var _efabao_re_price := RegEx.create_from_string("(?i)<item\\s+2530\\s+Buy\\s+Price:[^>]*>")
static var _efabao_re_quality := RegEx.create_from_string("(?i)<quality\\s*:\\s*\\d+>")
static var _efabao_re_ici := RegEx.create_from_string("(?i)<ici\\s*:\\s*\\d+>")
static var _efabao_re_req := RegEx.create_from_string("(?i)<req_level\\s*:\\s*\\d+>")
static var _efabao_re_req_aps := RegEx.create_from_string("(<pos=APs text=等级需求:)\\d+")
static var _efabao_re_stock := RegEx.create_from_string("(?i)<kms_shop_stock\\s*:[^>]*>\\r?\\n?")
static var _efabao_re_atk_per_lv := RegEx.create_from_string("(?i)<atk\\s+Param\\s+[+-]\\d+\\s+per\\s+Level>\\r?\\n?")
static var _efabao_re_mat_per_lv := RegEx.create_from_string("(?i)<mat\\s+Param\\s+[+-]\\d+\\s+per\\s+Level>\\r?\\n?")


static func element_fabaos_on(s: XState = null) -> bool:
	return ELEMENT_FABAOS and on(s)


static func yongzhe_plan_c_on(s: XState = null) -> bool:
	return YONGZHE_PLAN_C and element_fabaos_on(s)


static func efabao_plan_a_on(s: XState = null) -> bool:
	return EFABAO_PLAN_A and element_fabaos_on(s)


static func _efabao_sig() -> String:
	return "%d%d%d" % [int(YONGZHE_PLAN_C), int(EFABAO_PLAN_A), int(EFABAO_STRIP_SHIELD)]


## XShopStock._spec_cache 键后缀：区分西游档／天启篇以及影响限购的开关，避免缓存串台
static func stock_cache_tag(s: XState = null) -> String:
	if not on(s):
		return ""
	return "|tq:%d%d%d" % [int(ELEMENT_FABAOS and YONGZHE_PLAN_C), int(XIANDAO_POXU), int(ELEMENT_FABAOS)]


## 方案 C（T790）：该法宝在天启篇是否禁止携带法宝光环（勇者神剑 4543）
static func no_aura_fabao(item: Dictionary, s: XState = null) -> bool:
	if not yongzhe_plan_c_on(s) or item.is_empty():
		return false
	if _kind(item) != "armor":
		return false
	var bid := int(item.get("base", item.get("id", 0)))
	var sp: Dictionary = _efabao_map().get(bid, {})
	return bool(sp.get("no_aura", false))


## 系别法宝单主攻（T790）：4543 物攻 atk；另外 11 把在 EFABAO_PLAN_A 开着时读表 main_stat（mat），关着返回 "" 回退双攻
static func element_fabao_main_stat(kind_s: String, base_id: int) -> String:
	if kind_s != "armor" or not element_fabaos_on():
		return ""
	var sp: Dictionary = _efabao_map().get(base_id, {})
	if sp.is_empty():
		return ""
	if base_id == YONGZHE_ID:
		return str(sp.get("main_stat", "atk"))
	return str(sp.get("main_stat", "")) if efabao_plan_a_on() else ""


static func _efabao_map() -> Dictionary:
	if _efabao_specs.is_empty():
		var items = table().get("element_fabaos", {}).get("items", [])
		if items is Array:
			for row in items:
				if row is Dictionary and int(row.get("id", 0)) > 0:
					_efabao_specs[int(row.id)] = row
	return _efabao_specs


static func element_fabao_ids() -> Array:
	var ids: Array = _efabao_map().keys()
	ids.sort()
	return ids


## XDB.rec("Armors", id) 挂点：天启篇存档且开着时接管 12 把系别法宝（含表外水/风 8101/8102）
static func touches_element_fabao(id: int) -> bool:
	if not element_fabaos_on():
		return false
	return _efabao_map().has(id)


## XDB.rec("Armors", id) 返回的改写记录（原 10 把就地改视图，表外 8101/8102 按 template 复制构造）
static func element_fabao_rec(id: int, base_table: Array) -> Dictionary:
	if not element_fabaos_on():
		return {}
	var sp: Dictionary = _efabao_map().get(id, {})
	if sp.is_empty():
		return {}
	var src_id := int(sp.get("template", id))
	if src_id <= 0 or src_id >= base_table.size() or not (base_table[src_id] is Dictionary):
		return {}
	var src: Dictionary = base_table[src_id]
	var ckey := "%d:%s" % [id, _efabao_sig()]
	var hit = _efabao_recs.get(ckey)
	if hit is Array and is_same(hit[0], src):
		return hit[1]
	var out := _build_element_fabao(src, sp, id)
	_efabao_recs[ckey] = [src, out]
	return out


static func _strip_re() -> RegEx:
	var keep_shield := EFABAO_STRIP_SHIELD
	if keep_shield and _efabao_strip_re != null:
		return _efabao_strip_re
	if not keep_shield and _efabao_strip_re_noshield != null:
		return _efabao_strip_re_noshield
	var tags: Array = table().get("element_fabaos", {}).get("strip_note_tags", ["Element Amplify \\d+", "DepassiveHarmRe\\d+", "passiveCrHarmRi", "passiveHarmRi", "ShieldEffect"])
	var parts: PackedStringArray = []
	for t in tags:
		var ts := str(t)
		if not keep_shield and ts.to_lower() == "shieldeffect":
			continue
		parts.append(ts)
	var re := RegEx.create_from_string("(?i)<(?:" + "|".join(parts) + ")(?::[^>]*)?>\\r?\\n?")
	if keep_shield:
		_efabao_strip_re = re
	else:
		_efabao_strip_re_noshield = re
	return re


static func _rewrite_efabao_note(src_note: String, sp: Dictionary, elem: int, pct: int, id: int = 0) -> String:
	var note := _strip_re().sub(src_note, "", true)
	note = _efabao_re_aps.sub(note, "", true)
	note = _efabao_re_stock.sub(note, "", true).strip_edges()
	var ef: Dictionary = table().get("element_fabaos", {})
	var is_yz := (id == YONGZHE_ID) or int(sp.get("id", 0)) == YONGZHE_ID
	var apply_c := is_yz and YONGZHE_PLAN_C
	var apply_a := (not is_yz) and EFABAO_PLAN_A
	var add_lines: PackedStringArray = []
	if apply_a and sp.has("quality"):
		var q := int(sp.quality)
		if _efabao_re_quality.search(note) != null:
			note = _efabao_re_quality.sub(note, "<quality:%d>" % q, true)
		else:
			add_lines.append("<quality:%d>" % q)
		if _efabao_re_ici.search(note) != null:
			note = _efabao_re_ici.sub(note, "<ici:%d>" % q, true)
		else:
			add_lines.append("<ici:%d>" % q)
	if apply_a:
		var ms := str(sp.get("main_stat", ""))
		if ms == "mat":
			note = _efabao_re_atk_per_lv.sub(note, "", true)
		elif ms == "atk":
			note = _efabao_re_mat_per_lv.sub(note, "", true)
	if apply_c and sp.has("req_level"):
		var rl := int(sp.req_level)
		if _efabao_re_req.search(note) != null:
			note = _efabao_re_req.sub(note, "<req_level:%d>" % rl, true)
		else:
			add_lines.append("<req_level:%d>" % rl)
		if _efabao_re_req_aps.search(note) != null:
			note = _efabao_re_req_aps.sub(note, "<pos=APs text=等级需求:%d" % rl, true)
	var use_bp := sp.has("buy_price") and (not is_yz or apply_c)
	if use_bp:
		var bp := int(sp.buy_price)
		if _efabao_re_price.search(note) != null:
			note = _efabao_re_price.sub(note, "<item 2530 Buy Price: %d>" % bp, true)
		else:
			add_lines.append("<item 2530 Buy Price: %d>" % bp)
	if apply_c and sp.has("shop_stock") and int(sp.shop_stock) > 0:
		add_lines.append("<kms_shop_stock: %d, 0>" % int(sp.shop_stock))
	var lbl := str(sp.get("effect_label", ""))
	if lbl != "":
		add_lines.append("<pos=APs text=\\c[1]特效：%s +%d%% size=18 color=rgba(255,255,255,1) line=false align=0>" % [lbl, pct])
	var no_aura := apply_c and bool(sp.get("no_aura", false))
	var aura_line := str(ef.get("no_aura_line", "")) if no_aura else str(ef.get("aura_line", ""))
	if aura_line != "":
		add_lines.append("<pos=APs text=\\c[1]特效：%s size=18 color=rgba(255,255,255,1) line=false align=0>" % aura_line)
	add_lines.append("<Element Amplify %d: +%d%%>" % [elem, pct])
	return (note + "\n" if note != "" else "") + "\n".join(add_lines)


static func _build_element_fabao(src: Dictionary, sp: Dictionary, id: int) -> Dictionary:
	var out: Dictionary = src.duplicate(true)
	out["id"] = id
	out["_table"] = "Armors"
	if sp.has("name") and str(sp.name) != "":
		out["name"] = str(sp.name)
	if sp.has("description"):
		out["description"] = str(sp.description)
	if sp.has("icon"):
		out["iconIndex"] = int(sp.icon)
	out["etypeId"] = 13
	out["traits"] = []
	var elem := int(sp.get("element", 0))
	var pct := int(sp.get("bonus_pct", table().get("element_fabaos", {}).get("bonus_pct", 10)))
	var note := _rewrite_efabao_note(str(src.get("note", "")), sp, elem, pct, id)
	out["note"] = note
	out["meta"] = XTianqiSkills.parse_meta(note)
	out["yep"] = {"elementAmplify": {str(elem): float(pct) / 100.0}}
	var is_yz := id == YONGZHE_ID
	if is_yz and YONGZHE_PLAN_C:
		if sp.has("buy_price"):
			out["_tq_price_ver"] = "efabao_c_%d" % int(sp.buy_price)
		if sp.has("shop_stock") and int(sp.shop_stock) > 0:
			out["shopStockCountMax"] = int(sp.shop_stock)
			out["shopStockSupplyInterval"] = 0
			out["shopStockSupplyMode"] = 0
	else:
		out.erase("shopStockCountMax")
		out.erase("shopStockSupplyInterval")
		out.erase("shopStockSupplyMode")
		if sp.has("buy_price") and not is_yz:
			out["_tq_price_ver"] = "efabao_%d" % int(sp.buy_price)
	out["_tq_efabao_v"] = EFABAO_VER
	out["_tq_efabao_sig"] = _efabao_sig()
	return out


## 替换改名系别法宝的名字，保留 [锁定] 前缀与 (+N) 强化后缀
static func _efabao_sync_name(old_name: String, base_id: int, new_base: String) -> String:
	if new_base == "":
		return old_name
	var raw_t = XDB.table("Armors")
	var raw_name := str(raw_t[base_id].get("name", "")) if raw_t is Array and base_id > 0 and base_id < raw_t.size() and raw_t[base_id] is Dictionary else ""
	if raw_name != "" and old_name.contains(raw_name) and not old_name.contains(new_base):
		return old_name.replace(raw_name, new_base)
	return new_base if old_name == "" else old_name


## 更新系别法宝说明，已有天启篇光环时保留末尾光环行
static func _efabao_apply_desc(item: Dictionary, new_desc: String) -> void:
	if new_desc == "":
		return
	var aff = item.get("tianqi_affixes", null)
	if aff is Array and not (aff as Array).is_empty():
		item["tianqi_desc_base"] = new_desc
		XTianqiAffixRoll.set_affixes(item, aff)
	else:
		item["description"] = new_desc


static func _efabao_clean_traits(src_traits, strip_codes: Array) -> Array:
	var traits: Array = []
	if src_traits is Array:
		for t in src_traits:
			if t is Dictionary and (t.has("_codexOrb") or not strip_codes.any(func(code): return int(code) == int(t.get("code", -1)))):
				traits.append(t)
	return traits


static func _efabao_clean_yep(item: Dictionary, elem: int, pct: int) -> Dictionary:
	var yep: Dictionary = (item.get("yep", {}) as Dictionary).duplicate(true)
	var amp := {str(elem): float(pct) / 100.0}
	var orb_amp := XTianqiLedger.orb_amplify(item)
	for k in orb_amp:
		amp[str(k)] = float(amp.get(str(k), 0.0)) + float(orb_amp[k])
	yep["elementAmplify"] = amp
	return yep


## 战斗/说明卡视图（XTianqiGear.stat_list、XHelpCard 调）：兼容老天启篇存档里已持有的 4543～4552 旧实例
static func element_fabao_view(item):
	if not element_fabaos_on() or not (item is Dictionary) or item.is_empty():
		return item
	if _kind(item) != "armor":  # 同号的技能、物品不是法宝，不能套法宝说明
		return item
	var base_id := int(item.get("base", item.get("id", 0)))
	var sp: Dictionary = _efabao_map().get(base_id, {})
	if sp.is_empty():
		return item
	var cur_ver := int(item.get("_tq_efabao_v", 0))
	var sig := _efabao_sig()
	if cur_ver >= EFABAO_VER and str(item.get("_tq_efabao_sig", "")) == sig:
		return item
	var elem := int(sp.get("element", 0))
	var pct := int(sp.get("bonus_pct", table().get("element_fabaos", {}).get("bonus_pct", 10)))
	var src_note := str(item.get("note", ""))
	var src_traits = item.get("traits", [])
	var strip_codes: Array = table().get("element_fabaos", {}).get("strip_trait_codes", [11, 21, 22, 34, 61])
	var ckey := "%d:%s" % [base_id, sig]
	var c = _efabao_views.get(ckey)
	if not (c is Array and is_same(c[1], src_traits) and c[0] == src_note and int(c[5]) == cur_ver):
		var traits: Array = _efabao_clean_traits(src_traits, strip_codes) if cur_ver < 1 else (src_traits as Array if src_traits is Array else [])
		var note := _rewrite_efabao_note(src_note, sp, elem, pct, base_id)
		c = [src_note, src_traits, note, XTianqiSkills.parse_meta(note), traits, cur_ver]
		_efabao_views[ckey] = c
	var v: Dictionary = item.duplicate(false)
	if sp.has("name") and str(sp.name) != "":
		v["name"] = _efabao_sync_name(str(item.get("name", "")), base_id, str(sp.name))
	if sp.has("description"):
		_efabao_apply_desc(v, str(sp.description))
	v["note"] = c[2]
	v["meta"] = c[3]
	v["traits"] = c[4]
	v["yep"] = _efabao_clean_yep(item, elem, pct)
	v["_tq_efabao_v"] = EFABAO_VER
	v["_tq_efabao_sig"] = sig
	return v


## 读档后同步老天启篇档里的系别法宝实例（XTianqiSave.after_load 调）：同步名字/说明/备注/特性/yep，西游档与开关关时不动
static func sync_element_fabaos(s: XState) -> void:
	if s == null or not element_fabaos_on(s):
		return
	var all := s.gear.duplicate()
	for a in s.actors.values():
		all.append_array(a.raw_equip_list())
	for w in s.warehouses.values():
		if w is Dictionary and w.get("items") is Dictionary:
			for list in w.items.values():
				if list is Array:
					for v in list:
						if v is Dictionary:
							all.append(v)
	var seen := []
	var touched := false
	var strip_codes: Array = table().get("element_fabaos", {}).get("strip_trait_codes", [11, 21, 22, 34, 61])
	for item in all:
		if not (item is Dictionary) or item.is_empty() or seen.any(func(x): return is_same(x, item)):
			continue
		seen.append(item)
		if str(item.get("kind", "")) != "armor":
			continue
		var base_id := int(item.get("base", item.get("id", 0)))
		var sp: Dictionary = _efabao_map().get(base_id, {})
		if sp.is_empty():
			continue
		var cur_ver := int(item.get("_tq_efabao_v", 0))
		var sig := _efabao_sig()
		if cur_ver >= EFABAO_VER and str(item.get("_tq_efabao_sig", "")) == sig:
			continue
		var elem := int(sp.get("element", 0))
		var pct := int(sp.get("bonus_pct", table().get("element_fabaos", {}).get("bonus_pct", 10)))
		if sp.has("name") and str(sp.name) != "":
			item["name"] = _efabao_sync_name(str(item.get("name", "")), base_id, str(sp.name))
			if item.has("baseName"):
				item["baseName"] = _efabao_sync_name(str(item.get("baseName", "")), base_id, str(sp.name))
		if sp.has("description"):
			_efabao_apply_desc(item, str(sp.description))
		if cur_ver < 1:
			item["traits"] = _efabao_clean_traits(item.get("traits", []), strip_codes)
		var note := _rewrite_efabao_note(str(item.get("note", "")), sp, elem, pct, base_id)
		item["note"] = note
		item["meta"] = XTianqiSkills.parse_meta(note)
		item["yep"] = _efabao_clean_yep(item, elem, pct)
		item["_tq_efabao_v"] = EFABAO_VER
		item["_tq_efabao_sig"] = sig
		touched = true
	if touched:
		for a in s.actors.values():
			a.refresh_passive()
			a.param_mark_dirty()


# ==== F. 通用武器与保留栏位普通防具元素/物理增幅分档重调（T451，Kyo 2026-11-24 事项 50）====
## 开关（T451）：true＝天启篇存档里 326 把通用武器按五档重调至 5%～50%（整数避 4）、540 件保留栏位普通防具按档重调至 5%～20%（整数避 4），
## 物理与火/冰/雷等其它元素增幅一并压低，并同步卡面 <pos=APs> 说明行与 <Element Amplify> 备注标签；宝珠／强化增量完整保留。
## false＝回退到原版增幅。西游档恒不生效。
static var GEAR_ELEM_RESCALE := true
const ELEM_AMP_PATH := "res://modes/xiyou/tianqi_data/gear_elem_amp.json"
static var _elem_amp_table: Dictionary = {}
static var _elem_amp_views: Dictionary = {}
static var _elem_amp_tag_re := RegEx.create_from_string("(?i)<ELEMENT AMPLIFY [^:>]+: [+-]\\d+(?:\\.\\d+)?[%％]>\\r?\\n?")


static func elem_amp_on(s: XState = null) -> bool:
	return GEAR_ELEM_RESCALE and on(s)


static func elem_amp_table() -> Dictionary:
	if _elem_amp_table.is_empty():
		if XDataFile.missing(ELEM_AMP_PATH):  # 发行包里没有（没发行的内容，见 发行内容审计.py）
			return {}
		var f := FileAccess.open(ELEM_AMP_PATH, FileAccess.READ)
		if f == null:
			push_error("XTianqiGear: 读不到 " + ELEM_AMP_PATH)
			return {}
		var parsed = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			_elem_amp_table = parsed
		else:
			push_error("XTianqiGear: JSON 解析失败 " + ELEM_AMP_PATH)
	return _elem_amp_table


static func _rewrite_elem_amp_note(src_note: String, sp: Dictionary) -> String:
	var note := src_note
	for pair in sp.get("subs", []):
		if pair is Array and pair.size() >= 3 and str(pair[2]) == "re":  # T549 R1：第三项 re 按正则替换（装备卡面行按锚点换，XTextFix 改过的字逐字对不上）
			note = RegEx.create_from_string("(?s)" + str(pair[0])).sub(note, str(pair[1]), true)
		elif pair is Array and pair.size() >= 2:
			var from := str(pair[0])
			var to := str(pair[1])
			if not note.contains(from):  # T928：表里抄的是原版文字，读表时 XTextFix 已把「奥数」「最终伤害」这类字改过，旧串对不上就两边同样改一遍再换
				from = _card_text_fixed(from)
				to = _card_text_fixed(to)
			note = note.replace(from, to)
	note = _elem_amp_tag_re.sub(note, "", true).strip_edges()
	var add_lines: PackedStringArray = []
	var amp: Dictionary = sp.get("amp", {})
	var keys := amp.keys()
	keys.sort_custom(func(a, b): return int(a) < int(b))
	for ek in keys:
		add_lines.append("<Element Amplify %s: +%d%%>" % [str(ek), int(amp[ek])])
	if add_lines.is_empty():
		return note
	return (note + "\n" if note != "" else "") + "\n".join(add_lines)


## 一段卡面文字照 XTextFix 读表时的改法走一遍
static func _card_text_fixed(text: String) -> String:
	var out := XTextFix.fix(text)
	return XTextFix._fix_tq_note(out) if XTextFix.DICT and XTextFix.tq_on() else out


## T952：混元星河剑 A4553／4555 原备注把元素号写成 01～09，转出来的键带前导 0，结算按「1」查不到，九系增伤是 0。true＝启封按数字对键；false＝回到旧样
static var ELEM_KEY_FIX := true


static func _plain_keys(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		var ks := str(int(str(k)))
		out[ks] = float(out.get(ks, 0.0)) + float(d[k])
	return out


static func _rescaled_elem_amp_yep(item: Dictionary, kind: String, base_id: int, amp: Dictionary) -> Dictionary:
	var yep: Dictionary = (item.get("yep", {}) as Dictionary).duplicate(true)
	var cur: Dictionary = yep.get("elementAmplify", {}) if yep.get("elementAmplify") is Dictionary else {}
	var raw_rec := XDB.rec("Weapons" if kind == "weapon" else "Armors", base_id)
	var raw_ea: Dictionary = raw_rec.get("yep", {}).get("elementAmplify", {}) if not raw_rec.is_empty() else {}
	if ELEM_KEY_FIX:
		cur = _plain_keys(cur)
		raw_ea = _plain_keys(raw_ea)
	else:  # 回退：表里的号已改成 1～9，换回跟装备一样的 01～09，结算照旧查不到
		var old := {}
		for k in amp:
			old["0" + str(k) if cur.has("0" + str(k)) and not cur.has(str(k)) else str(k)] = amp[k]
		amp = old
	var out_ea := {}
	for ek in cur:
		var ks := str(ek)
		if amp.has(ks):
			var extra := float(cur[ek]) - float(raw_ea.get(ks, 0.0))
			var val := float(amp[ks]) / 100.0 + extra
			if absf(val) >= 1e-9:
				out_ea[ks] = val
		else:
			out_ea[ks] = float(cur[ek])
	for ek in amp:
		var ks := str(ek)
		if not out_ea.has(ks) and not cur.has(ks):
			out_ea[ks] = float(amp[ks]) / 100.0
	if out_ea.is_empty():
		yep.erase("elementAmplify")
	else:
		yep["elementAmplify"] = out_ea
	return yep


## 开关（T794）：七印武器、套装件、神器只借原版装备的底号（图标、栏位），备注和特效出厂时就清空了（XTianqiQiyinEquip._blank，T082），
## 按底号换备注的两层视图（elem_amp_view、XTianqiSkills.gear_view）不该认它们：会把底子原版的增伤塞回来，还把等级、品质一起换掉，
## 期四读不到等级品质，攻防退回没换算的小数。false＝回到修前。专属武器刻印（engrave）是原版武器本身，照旧走视图。
static var QIYIN_OWN_NOTE := true


static func borrowed_base(item) -> bool:
	return QIYIN_OWN_NOTE and item is Dictionary and (str(XTianqiQiyinEffects.mark_of(item).get("kind", "")) in ["weapon", "set", "artifact"] or item.has(XTianqiBreaker.FIELD))


## 战斗／说明卡视图（XTianqiGear.stat_list、XHelpCard 调）：按 gear_elem_amp.json 替换元素／物理增幅与卡面文字，保留宝珠／强化增量
static func elem_amp_view(item):
	if not elem_amp_on() or not (item is Dictionary) or item.is_empty() or bool(item.get("_tq_ea_view", false)):
		return item
	if item.has(XTianqiBreaker.FIELD):
		return item  # T773：破印兵器只借原版武器的底号，备注是自己的；按底号换备注会连等级品质一起换掉，攻击归零
	var kind := _kind(item)
	if kind != "weapon" and kind != "armor":
		return item
	var base_id := int(item.get("base", item.get("id", 0)))
	if xiandao_pouxu_on() and kind == "armor" and base_id == XIANDAO_ARMOR_ID:
		return item  # T790：仙道模式 5198 方案 1 破虚已重写，不再走 T451 原版 +7% 元素增幅视图
	var sec := "weapons" if kind == "weapon" else "armors"
	var sp = elem_amp_table().get(sec, {}).get(str(base_id))
	if not (sp is Dictionary) or sp.is_empty() or borrowed_base(item) or (kind == "weapon" and XTianqiAbyssWeapons.touches("Weapons", base_id)):
		return item
	if str(sp.get("tune", "")) == "T1032" and not XTianqiBase.TUNE_T1032:
		return item  # T1032 才加进表的两件，跟着那一批的开关退
	var src_note := str(item.get("note", ""))
	var fin := armor_final_on() and kind == "armor" and sp.get("final") is Dictionary and plain_armor(item)
	if fin:
		sp = sp.final  # T532 终态：防具单件重排（ARMOR_FINAL；T838 D468 起默认开，单件 1%～3%）
	var amp: Dictionary = sp.get("amp", {})
	var ckey := "%s:%d%s" % [kind, base_id, ":f" if fin else ""]
	var c = _elem_amp_views.get(ckey)
	if not (c is Array and c[0] == src_note):
		var note := _rewrite_elem_amp_note(src_note, sp)
		c = [src_note, note, XTianqiSkills.parse_meta(note)]
		_elem_amp_views[ckey] = c
	var v: Dictionary = item.duplicate(false)
	v["note"] = c[1]
	v["meta"] = c[2]
	v["yep"] = _rescaled_elem_amp_yep(item, kind, base_id, amp)
	v["_tq_ea_view"] = true
	v["_tq_ea_amp"] = amp  # T532：本体那份（百分数整数），防具合计上限按它算
	return v


# ==== G. 固定词条元素伤终态（T532，预算稿 v0.16 九.2／附表四，D290）====
## 开关（T532）：true＝天启篇普通防具（gear_elem_amp.json 的 armors 段）本体给的元素／物理增幅，全身合计每一系不超过 armor_cap.pct（+20%），
## 超了各件按比例等缩；武器全额、不进这 20；宝珠、强化（晶石／神文）、符文之语、随机词条的增量不进、不缩；专武、系别法宝、神器、坐骑不在表里不进。
## false＝回退到 T451（各件全额相加）。西游档恒不生效（elem_amp_on 守 XTianqi.active）。
static var ARMOR_ELEM_CAP := true
## 开关（T532 终态）：true＝防具单件改读 armors.<id>.final（重排后单件数，满穿合计入额）；false＝照 T451 单件 5～20%。
## T838（D468，Kyo 12-17 事项 73／94 已定）：默认开启，单件 1%～3%。
## 视图层换算，存档里不存这个数：旧档读档即按新表，不删词条；合计上限 armor_cap 照旧兜底。
static var ARMOR_FINAL := true
## 进合计上限的防具栏（副手～戒指，etype 2～10）；法宝（13，系别法宝线）、坐骑（16）、神器（17，成长神器线）不进
const ARMOR_CAP_ETYPES := [2, 3, 4, 5, 6, 7, 8, 9, 10]


static func armor_final_on() -> bool:
	return ARMOR_FINAL and elem_amp_on()


static func armor_cap_pct() -> float:
	return float(elem_amp_table().get("armor_cap", {}).get("pct", 20))


## 防具本体元素伤全身合计上限：只缩表里普通防具本体那份（_tq_ea_amp），按每一系合计 ÷ 上限等比缩；不改原实例
static func _armor_capped_slot(e) -> bool:
	return e is Dictionary and e.get("_tq_ea_amp") is Dictionary and _kind(e) == "armor" and plain_armor(e)


## 进 T532 合计上限／终态单件的「普通防具」：副手～戒指栏，且不是七印生成件（借原版底板编号与栏位，T082 已清底板效果）、不是天启篇奖励实例
## （小o 核 P1-1：七印借号被当普通防具，抢额度又被缩）
static func plain_armor(e) -> bool:
	return e is Dictionary and ARMOR_CAP_ETYPES.has(int(e.get("etypeId", 0))) \
		and XTianqiQiyinEffects.mark_of(e).is_empty() and XTianqiRewards.tag(e).is_empty()


static func armor_elem_capped(list: Array) -> Array:
	if not ARMOR_ELEM_CAP or not elem_amp_on():
		return list
	var sums := {}
	for e in list:
		if _armor_capped_slot(e):
			for ek in e._tq_ea_amp:
				sums[str(ek)] = float(sums.get(str(ek), 0.0)) + float(e._tq_ea_amp[ek])
	var cap := armor_cap_pct()
	var over := {}
	for ek in sums:
		if float(sums[ek]) > cap + 1e-9:
			over[ek] = cap / float(sums[ek])
	if over.is_empty():
		return list
	var out := []
	for e in list:
		if not _armor_capped_slot(e):
			out.append(e)
			continue
		var hit := false
		for ek in e._tq_ea_amp:
			if over.has(str(ek)):
				hit = true
				break
		if not hit:
			out.append(e)
			continue
		var v: Dictionary = e.duplicate(false)
		var yep: Dictionary = (e.get("yep", {}) as Dictionary).duplicate(true)
		var ea: Dictionary = yep.get("elementAmplify", {}) if yep.get("elementAmplify") is Dictionary else {}
		var scaled := {}
		for ek in e._tq_ea_amp:
			var ks := str(ek)
			var base := float(e._tq_ea_amp[ek]) / 100.0
			if over.has(ks):
				var nb := base * float(over[ks])
				ea[ks] = float(ea.get(ks, base)) - base + nb
				scaled[ks] = nb * 100.0
			else:
				scaled[ks] = float(e._tq_ea_amp[ek])
		yep["elementAmplify"] = ea
		v["yep"] = yep
		v["_tq_ea_amp"] = scaled
		v["_tq_ea_capped"] = true
		out.append(v)
	return out


# ==== H. 仙道模式 Armor 5198 方案 1 破虚（T790，D347 Kyo 12-09 事项 150）====
## 开关（T790）：true＝天启篇存档里仙道模式 5198 改为「破虚」（白板归零、神武类型全职业可穿、命中 +30%、暴击 +25%、
## 开战挂改写后的 State 1223 保留变身外观：前 3 回合最终伤害 +20%、爆伤 +25%，第 4 回合起转为常驻最终伤害 +8%；
## 需求 50 级、120 意志碎片、限购 1 件）；false＝回退到改前（原版 5198＋T451 +7%＋原版 State 1223）。西游档恒不生效。
static var XIANDAO_POXU := true
const XIANDAO_ARMOR_ID := 5198
const XIANDAO_STATE_ID := 1223
const XIANDAO_VER := 1
static var _xiandao_armor_rec: Array = []
static var _xiandao_state_rec: Array = []
static var _xiandao_views: Dictionary = {}
static var _xiandao_re_harm := RegEx.create_from_string("(?i)<passiveHarmRi\\s*:[^>]*>\\r?\\n?")
static var _xiandao_re_statenote := RegEx.create_from_string("(?is)<StateNote>.*?</StateNote>")


static func xiandao_pouxu_on(s: XState = null) -> bool:
	return XIANDAO_POXU and on(s)


static func _xiandao_cfg() -> Dictionary:
	var c = table().get("xiandao_pouxu", {})
	return c if c is Dictionary else {}


static func is_xiandao_armor(item) -> bool:
	return item is Dictionary and not item.is_empty() and _kind(item) == "armor" \
		and int(item.get("base", item.get("id", 0))) == XIANDAO_ARMOR_ID


static func _xiandao_without_whiteboard(item: Dictionary) -> Array:
	if int(item.get("_tq_xiandao_v", 0)) >= XIANDAO_VER:
		return item.get("params", [0, 0, 0, 0, 0, 0, 0, 0])
	return orb_fixed(item)


static func touches_xiandao_armor(id: int) -> bool:
	return id == XIANDAO_ARMOR_ID and xiandao_pouxu_on()


static func touches_xiandao_state(id: int) -> bool:
	return id == XIANDAO_STATE_ID and xiandao_pouxu_on()


static func _build_xiandao_armor_note(cfg: Dictionary) -> String:
	var req := int(cfg.get("req_level", 50))
	var price := int(cfg.get("buy_price", 120))
	var stock := int(cfg.get("shop_stock", 1))
	var hit_p := int(cfg.get("hit_pct", 30))
	var cri_p := int(cfg.get("cri_pct", 25))
	var eff := str(cfg.get("effect_text", "开战触发仙道破虚（保留变身外观）：前 3 回合伤害 +20%、爆伤 +25%，第 4 回合起转为常驻伤害 +8%"))
	return "\n".join([
		"<dh:183>",
		"<req_level:%d>" % req,
		"<item 2530 Buy Price: %d>" % price,
		"<kms_shop_stock: %d, 0>" % stock,
		"<quality:10>",
		"<ici:10>",
		"<pos=APs text=等级需求:%d size=18 color=rgba(255,255,255,1) line=false align=0>" % req,
		"<pos=APs text=命中 +%d%%、暴击率 +%d%% size=18 color=rgba(255,255,255,1) line=false align=0>" % [hit_p, cri_p],
		"<pos=APs text=\\c[1]特效：%s size=18 color=rgba(255,255,255,1) line=false align=0>" % eff,
		"<SvPngFd: 3>",
		"<StartPushState%d: 100%%>" % XIANDAO_STATE_ID,
	])


static func xiandao_armor_rec(id: int, base_table: Array) -> Dictionary:
	if not touches_xiandao_armor(id) or id <= 0 or id >= base_table.size() or not (base_table[id] is Dictionary):
		return {}
	var src: Dictionary = base_table[id]
	if _xiandao_armor_rec.size() == 2 and is_same(_xiandao_armor_rec[0], src):
		return _xiandao_armor_rec[1]
	var cfg := _xiandao_cfg()
	var hit_p := float(cfg.get("hit_pct", 30)) / 100.0
	var cri_p := float(cfg.get("cri_pct", 25)) / 100.0
	var stock := int(cfg.get("shop_stock", 1))
	var price := int(cfg.get("buy_price", 120))
	var out: Dictionary = src.duplicate(true)
	out["id"] = id
	out["_table"] = "Armors"
	out["etypeId"] = ARTIFACT
	out["atypeId"] = int(cfg.get("atype_id", 12))
	out["price"] = 0
	out["params"] = [0, 0, 0, 0, 0, 0, 0, 0]
	out["traits"] = [
		{"code": 22, "dataId": 0, "value": hit_p},
		{"code": 22, "dataId": 2, "value": cri_p},
	]
	out["yep"] = {}
	out["equipment"] = {}
	out["description"] = str(cfg.get("description", "神器\n凝神破虚，开战触发仙道形态，擅长精准破闪与开局爆发。"))
	var note := _build_xiandao_armor_note(cfg)
	out["note"] = note
	out["meta"] = XTianqiSkills.parse_meta(note)
	out["shopStockCountMax"] = stock
	out["shopStockSupplyInterval"] = 0
	out["shopStockSupplyMode"] = 0
	out["_tq_price_ver"] = "xiandao_pouxu_%d" % price
	out["_tq_xiandao_v"] = XIANDAO_VER
	_xiandao_armor_rec = [src, out]
	return out


## 战斗／说明卡视图：兼容老实例或模板副本
static func xiandao_view(item):
	if not xiandao_pouxu_on() or not is_xiandao_armor(item):
		return item
	if int(item.get("_tq_xiandao_v", 0)) >= XIANDAO_VER:
		return item
	var rec := XDB.rec("Armors", XIANDAO_ARMOR_ID)
	if rec.is_empty():
		return item
	var src_traits = item.get("traits", [])
	var v: Dictionary = item.duplicate(false)
	v["atypeId"] = rec.atypeId
	v["description"] = rec.description
	v["note"] = rec.note
	v["meta"] = rec.meta
	v["yep"] = {}
	var kept_orb_traits: Array = []
	if src_traits is Array:
		for t in src_traits:
			if t is Dictionary and t.has("_codexOrb"):
				kept_orb_traits.append(t)
	v["traits"] = (rec.traits as Array).duplicate(true) + kept_orb_traits
	v["_tq_xiandao_v"] = XIANDAO_VER
	return v


static func xiandao_state_rec(id: int, base_table: Array) -> Dictionary:
	if not touches_xiandao_state(id) or id <= 0 or id >= base_table.size() or not (base_table[id] is Dictionary):
		return {}
	var src: Dictionary = base_table[id]
	if _xiandao_state_rec.size() == 2 and is_same(_xiandao_state_rec[0], src):
		return _xiandao_state_rec[1]
	var cfg := _xiandao_cfg()
	var out: Dictionary = src.duplicate(true)
	out["name"] = str(cfg.get("state_name", "仙道·破虚"))
	out["traits"] = []
	out["autoRemovalTiming"] = 0
	out["removeAtBattleEnd"] = true
	var note := _xiandao_re_harm.sub(str(src.get("note", "")), "", true)
	var sn := str(cfg.get("state_note", "前 3 回合伤害 +20%、爆伤 +25%；第 4 回合起转为常驻伤害 +8%"))
	if _xiandao_re_statenote.search(note) != null:
		note = _xiandao_re_statenote.sub(note, "<StateNote>\n%s\n</StateNote>" % sn, true)
	else:
		note = "<StateNote>\n%s\n</StateNote>\n" % sn + note
	out["note"] = note.strip_edges()
	# 审查 R1 P2-1：方案 1 明写「死后复活不掉层」。die 会清掉非 <Permanent> 状态，所以加永久标记；
	# removeAtBattleEnd＝true 保证出战斗仍清掉，回合数读自然回合所以复活后接着算
	out["note"] = (str(out["note"]) + "\n<Permanent>").strip_edges()
	out["meta"] = XTianqiSkills.parse_meta(out["note"])
	_xiandao_state_rec = [src, out]
	return out


## 战斗伤害挂点（XDamage._calculate 调）：开战挂有改写后的 State 1223 时，前 3 回合最终伤害 +20%、爆伤 +25%，第 4 回合起转为常驻最终伤害 +8%
static func xiandao_pouxu_damage(a, options: Dictionary = {}) -> Dictionary:
	if not xiandao_pouxu_on() or not (a is XActor):
		return {}
	if not (a as XActor).state_ids.has(XIANDAO_STATE_ID):
		return {}
	var cfg := _xiandao_cfg()
	var burst_turns := int(cfg.get("burst_turns", 3))
	var round_n := int(options.get("battleRound", 0))
	if round_n <= 0:
		var lg = options.get("tianqi_logic")
		if lg is Object and lg.get("turn") != null:
			round_n = int(lg.get("turn"))
	if round_n <= 0:
		round_n = XStateEffects.battle_turn
	if round_n <= 0:
		round_n = 1
	if round_n <= burst_turns:
		return {
			"final": float(cfg.get("burst_final_pct", 20)) / 100.0,
			"crit": float(cfg.get("burst_crit_pct", 25)) / 100.0,
		}
	return {
		"final": float(cfg.get("steady_final_pct", 8)) / 100.0,
		"crit": 0.0,
	}
