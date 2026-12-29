class_name XTianqiDrop
extends RefCounted
## 【cc·天启篇·未经审查】天启篇掉落重构第一期（掉落重构方案 v0.8，Kyo 2026-11-13 23:15「根据你的建议来」）。
## 只对天启篇存档生效（XTianqi.active），原版档照旧。规则表 tianqi_data/drop_table.json。
##
## - 通用掉落（GENERIC）：每场打赢掷一次，不看每只怪的表。件数期望 pieces（第 1 层翻倍）× 全队倍率 × 难度倍率；
##   品质以这一层法宝上限的喂养门槛档（XFabaoFeed.min_grade）为中心：低一档 30%、门槛 55%、高一档 12%、高两档 3%，最高到不朽；
##   装备从「敌人掉落表里出现过、不是专属、保留栏位」的池里按等级段挑，六成偏向当前队伍能穿的。只管 1～30 层（31 层起归七印祭坛）。
##   同时怪物表里精良及以下的装备不再掷（都交给通用掉落）。
## - 掉率加成（BONUS）：上场＋助力位的全部来源相加，再按 有效＝合计×k÷(合计＋k) 递减（k＝200，最高逼近 3 倍；T830-C1 起装备改 k＝155、最高 1.95 倍，材料仍是这条）。
##   来源：被动 passiveIRUP（技能重构改过的照它的值，别的按原值落五档 5／10／15／20／30）、套装物品掉率（同样落档）、
##   寻宝猎人状态 +30（原版是把 0.2 底率变成 1）、亡魂汲取 +20、词条「物品掉落」。原版是全部连乘。
## - 难度倍率（DIFFICULTY）：寻常 1、艰险 1.1、九死 1.3、炼狱 1.5、证道 1.8，和全队倍率相乘；读 balance_table.json 每档 scaling.reward（XTianqiBalance.reward_mult，和金钱共用；T830-C1 起只有材料走它，装备读 v10.diff_mult）。
## - 招牌掉落（SIGNATURE，第二期）：怪物表里留下的行。史诗及以上的装备不再乘 0.2，按品质夹在范围里
##   （史诗 3%～10%、传说 2%～6%、不朽 1%～3%、神话 0.5%～2%，原来必掉的还是必掉）；材料和道具实际概率不变（原表 × 0.2），最低 0.5%。
##   乘全队倍率和难度倍率后按递增概率掷（Dota 2 的伪随机分布）：同一只怪的同一件东西每次没出，下一次概率涨一截，出了归零，
##   长期平均等于面板概率。连着没出的次数、掷过的总次数、种子都记在存档（flags.tianqi.drop），随机数由它们算出来，读档重打结果一样。
##   SIGNATURE 关着（或 BONUS 关着，招牌的倍率要用新加成）时：留下的行照原表 × 0.2 × 加成，用战斗随机流掷。
##
## - 第三期：守层者不走每场的掷法，固定给（首杀 1 件高一档＋3 件门槛档，再打 2 件，28～30 层没有随机遇敌、再打 6 件），不吃加成；
##   副本里按所选档位把高一档、高两档的权重乘 1／1.3／1.6／2（件数不变）；商店买来的装备打上 tq_bought，不能喂法宝（NO_FEED_BOUGHT）。
##
## - 第四期：挂机「屏蔽掉落」开着时，通用掉落里低于门槛档的自动按卖价折成钱、够门槛的留着（AUTO_SELL；原版是精良及以下全丢）；
##   怪物图鉴、地图传送预览的掉率换成招牌掉落的面板概率，图鉴里标「已连续 N 次没出」。
##
## 返修（T099，O-549）：原版的低档稀有装备（精良及以下，全部敌人里最高掉率低于 generic.rare_below）不进通用池、
##   也不当删除栏位重抽的替补；怪物表里那一行照留，按原表 × 底率掷（不垫到 item_floor）。光明独角兽、嘶风逐日驹（1 级坐骑）
##   原版只在剑道争锋巅峰首领身上 1/700、1/500，数据品质写的是普通、等级需求 1，没有这条会成为第 1 层最常见的掉落之一（Kyo 11-16 反馈）。
##   `RARE_KEEP = false` 回到旧写法。
##
## T395（Kyo 11-22「首层者只能打一次的啊。所以是必须要掉落」）：35 种奖碑（换楼层奖励用）原表必掉的行在天启篇照旧必掉，
##   不乘 0.2、不走递增概率，也不吃「荒年」这类减掉率（roll_signature 按键认出奖碑直接给）。奖碑在哪只怪身上都算（项目经理cc 批 A）。
##   补（Kyo 11-22「2按推荐 3改」）：只能打一次的天道信物 1958、天道研究日志[典藏版] 1961、配方:究极进化花仙子 1001 同样必掉（SURE_EXTRA）；T401 再加混沌避难所五件祭祀物 724～728；
##   28 层乌尔奇奥拉（敌人 2025，Map145 EV012 能反复打）那一行排除（SURE_EXCLUDE_ENEMIES），照原表 × 0.2。
##   `MEDAL_SURE = false` 回到原表 × 0.2。
##
## T673（T013 2I，D331 2026-12-08）：1～30 层守层者（含替身）每层首胜必给 1 颗本层段未鉴定神秘珠
##   （不吃全队掉率与难度倍率、不走挂机屏蔽与折钱；13～30 层与 T236 原有残片奖励并发，两样都给）；
##   同一层（正身与替身共用层号）只给一次，旧档已过层（var 20 > floor）不补发，副本首领仍走 XOrbs.drop_boss_pearl 每场 10%。
##   drop_table.json 新增 orb_drop.bands（沿用 CodexOrbs.bands 1～30 边界，无数值改动），提供 orb_band／orb_max_rank／orb_tier_table 供 N03 进度标尺读取。
##   `GUARDIAN_ORB = false` 回到旧写法（守层者不给神秘珠）。
##
## 回退（O-403）：`SEED_FROM_SAVE`／`PITY_RESET_ON_SURE`（O-429，返修）关掉回旧写法；`AUTO_SELL = false` 屏蔽掉落照原版丢；`NO_FEED_BOUGHT = false` 商店货也能喂；`GUARDIAN_ORB = false` 关守层者神秘珠；`XTianqiDrop.ENABLED = false` 整个关；`GENERIC`／`BONUS`／`DIFFICULTY`／`SIGNATURE` 各关一项。

##
## T830-C1 概率底座（掉率重设计 v1.0，D464～D467；优化号 O-744，通用池与部位 O-745，显示／抽取／保底 O-746）：只对启封档。
## - 全队加成改 v10.bonus（k＝155、有效加成封顶 95%），难度掉落倍率改 v10.diff_mult，和金钱的 scaling.reward 脱钩；
## - 倍率按行取（row_mults）：材料和道具（kind 1）整条走旧曲线 × 旧难度倍率，装备走新曲线 × 新难度倍率；
## - 原表 ≤ v10.item_no_floor_max（0.05%）的材料不再垫到 item_floor；
## - 递增概率的步长可按 v10.prd_fine_snap 精细取整（prd_step 的 fine）。
## 回退：`BASE_CURVE_V10 = false` 只关这一张卡；`REDESIGN_V10 = false` 五张卡一起关。
##
## T834（T830-C3）招牌装、稀有款、绝世（v10.signature，方案 3.3～3.5 节）：只对启封档，要 C1 开着。
## - 普通招牌装按品质、难度夹在新区间里，乘完倍率再夹硬顶（row_chance）；28 层 18 只随机头目身上的 47 件不朽也走这条；
## - 72 件二档稀有款＋命运骰子＋牛马王的嘶风逐日驹：固定基础率，只吃一半全队加成、不吃难度，步长按 0.001% 精细取整；
## - 绝世和神话收藏、按敌群挂的极光剑一：每场每件只掷一次（battle_troop_drops），掉落带 tq_troop 标记，倒下即发的锁不拦；
##   前者不吃加成、不吃难度、不累计；后者吃一半全队加成、照招牌累计。它们原来在怪物表里的低概率行不再掷（moved_row）；
##   光明独角兽、嘶风逐日驹（D492）例外：剑道首领身上那行一次性的照旧（keep_rows）。
## 回退：`SIGNATURE_V10 = false` 逐行回到 C2。

## 掉率重设计 v1.0 总开关（C1～C5 都受它管）
static var REDESIGN_V10 := true
## C1：新加成曲线、难度掉落倍率、按行倍率、极低概率材料不托底、精细取整
static var BASE_CURVE_V10 := true
## 装备招牌行也用精细取整（跟着 C3 一起生效，SIGNATURE_V10 关着不认）
static var PRD_FINE_GEAR_V10 := true
## C3：普通招牌新区间和硬顶、二档稀有款、绝世和神话收藏每场一次、按敌群挂的极光剑一
static var SIGNATURE_V10 := true
## C2：稀有件移出通用池（132 件）、10 栏部位均衡与两步防重复、五档不朽占比、删栏重抽堵漏（方案 3.2、6.3 卡 2）
static var POOL_AND_SLOT_V10 := true
## D482（Kyo 12-22）：11 种无其他来源的 ≤0.05% 材料白名单恢复 0.5% 托底
static var ITEM_FLOOR_KEEP_V10 := true
static var ENABLED := true
static var GENERIC := true
static var BONUS := true
static var DIFFICULTY := true
static var SIGNATURE := true
static var NO_FEED_BOUGHT := true
static var AUTO_SELL := true
## 返修（O-429）：旧档首次掉落种子由存档种子派生；必掉也清连败、推进总次数
static var SEED_FROM_SAVE := true
static var PITY_RESET_ON_SURE := true
## 返修（T099）：低档稀有装备不进通用池、留在原怪物表
static var RARE_KEEP := true
## T395：奖碑必掉（O-637）
static var MEDAL_SURE := true
## T673（2I，D331）：1～30 层守层者（含替身）首胜必给 1 颗本层段神秘珠（13～30 层与 T236 并发，同层只给一次，旧档已过层不补）
static var GUARDIAN_ORB := true
## T830-C5（D467）：角色进阶石、命座石递增概率＋硬保底（STONES），计数记 flags.tianqi.drop.stone_pity；false＝照原来每次独立掷
static var STONE_PITY_V10 := true
## T830-C5：副本首领奖励（公共事件 1439）按难度给抽奖券、不再掷天顶剑·封印；false＝照原事件
static var BOSS_EXTRA_V10 := true

const PATH := "res://modes/xiyou/tianqi_data/drop_table.json"
const BASE_RATE := 0.2
const TREASURE_HUNTER := 5  # 特性 64 的「双倍掉落」（XMapTransfer.DROP_ITEM_DOUBLE）

static var _table: Dictionary = {}
static var _load_failed := false
## 品质档 → [[种类 2／3, 编号, 等级需求], …]
static var _pool: Dictionary = {}
## 同上，去掉低档稀有装备（RARE_KEEP 开着时用）
static var _pool_common: Dictionary = {}
## "种类:编号" → 全部敌人掉落表里的最高概率（dropItems 1÷分母、<Enemy Drops> 百分数）
static var _best_rate: Dictionary = {}
## "种类:编号" → 全部敌人掉落表里的非必掉（raw < 1.0）最高概率（仅含必掉行或未出现为 0）
static var _best_non_sure_rate: Dictionary = {}
## "RARE_KEEP:品质档" → C2 过滤后的通用池（切换开关自动分桶，无残留）
static var _pool_v10: Dictionary = {}
## "POOL_V10:RARE_KEEP:层号:品质档" → C2 10 栏候选与有效权重缓存
static var _slot_cache: Dictionary = {}
## D482 恢复 0.5% 托底的物品 ID 集合缓存（由 drop_table.json v10.item_floor_keep_ids 构建）
static var _floor_keep_set: Dictionary = {}
static var _floor_keep_loaded := false
## C3 逐件规则索引 {rare: {"种类:编号": 档}, raw_only: {…}, moved: {…}}，和敌人 → 挂在它所在敌群上的行
static var _sig_index: Dictionary = {}
static var _troop_rows_by_enemy: Dictionary = {}
## 10 个常规装备栏位（武器、副手、头、甲、手、腰、裤、鞋、项链、戒指）
const REG_SLOTS_10 := [1, 2, 3, 4, 6, 8, 5, 7, 9, 10]
## 35 种奖碑的道具编号（Items.json 名字以「奖碑」开头的全部；原版只靠敌人掉落拿到，见 T393 交付单）
const MEDALS := [9, 11, 13, 30, 54, 60, 63, 65, 78, 99, 102, 143, 145, 148, 153, 176, 190, 193, 195, 246, 438,
	1543, 1544, 1545, 1546, 1547, 1548, 1549, 1550, 1551, 1552, 1553, 1554, 1555, 1556]
## 奖碑以外的必掉道具（T395 清单，Kyo 11-22 定）；T401 加混沌避难所五件开门祭祀物 724～728（Kyo 11-22 事项 28「改必掉」，5 只首领能反复打，为的是不用平均 25 场凑一轮）
const SURE_EXTRA := [1001, 1958, 1961, 724, 725, 726, 727, 728]
## 能反复打的敌人：身上的奖碑照原表 × 0.2（乌尔奇奥拉·西法，打赢后有「再次挑战」）
const SURE_EXCLUDE_ENEMIES := [2025]


static func table() -> Dictionary:
	if _table.is_empty():
		if _load_failed or XDataFile.missing(PATH):  # 发行包里没有（没发行的内容）
			return {}
		var f := FileAccess.open(PATH, FileAccess.READ)
		var parsed = JSON.parse_string(f.get_as_text()) if f != null else null
		if not parsed is Dictionary:
			_load_failed = true
			push_error("XTianqiDrop: 读不到或解析失败 " + PATH)
			return {}
		_table = parsed
	return _table


static func on(s = null) -> bool:
	if not ENABLED:
		return false
	if s == null:
		s = XState.current
	return XTianqi.active(s) and not table().is_empty()


static func generic_on(s = null) -> bool:
	return GENERIC and on(s)


static func bonus_on(s = null) -> bool:
	return BONUS and on(s)


# ---- 掉率加成 ----

## 原值落档（不是技能重构定过的来源）；负的照样是负的
static func tier(v: float) -> float:
	var b: Dictionary = table().get("bonus", {})
	var a := absf(v)
	if a <= 0.0:
		return 0.0
	var out := float(b.get("top", 30))
	for row in b.get("tiers", []):
		if a < float(row[0]):
			out = float(row[1])
			break
	return out if v > 0.0 else -out


## 技能重构给这个技能定的掉率（没定过返回 NAN）。重构只对指定角色生效，所以还要和实际读到的值对上才算
static func rework_value(skill_id: int) -> float:
	var gf := XTianqiSecrets.gongfa_drop_value(skill_id)
	if not is_nan(gf):
		return gf
	var e = XTianqiSkills.data().get("skills", {}).get(str(skill_id))
	if not e is Dictionary and XTianqiGeneralBooks.on():
		e = XTianqiGeneralBooks.spec(skill_id)
	if not e is Dictionary or (e as Dictionary).is_empty():
		return NAN
	var m := RegEx.create_from_string("passiveIRUP:\\s*(-?[\\d.]+)").search(str(e.get("note_add", "")))
	return float(m.get_string(1)) if m else NAN


## 一个角色身上的掉率来源：[{name, value}]（界面和测试也用）
static func sources_of(a: XActor) -> Array:
	var out := []
	var ignore: Array = table().get("bonus", {}).get("ignore_skills", []).map(func(x): return int(x))
	for sk in a.skills():
		var m: Dictionary = sk.get("meta", {})
		if not m.has("passiveIRUP") or ignore.has(int(sk.get("id", 0))):
			continue
		var v := XActor._num(m["passiveIRUP"])
		var rw := rework_value(int(sk.get("id", 0)))
		out.append({"name": str(sk.get("name", "")), "value": v if not is_nan(rw) and is_equal_approx(rw, v) else tier(v)})
	for b in XEquipSuits.active(a):
		var plus: Array = b.get("bResultPlus", [])
		if plus.size() > 2 and float(plus[2]) != 0.0:
			out.append({"name": "套装", "value": float(plus[2]) if b.has("tqTemplate") else tier(float(plus[2]))})  # 原版套装模板（T515）已按表值封顶，不再落档
	for b in XTianqiSuitFixed.active(a):  # 2E 单件套拆归装备固有特效（T672；T717 表内已按 D308 压线 ≤10%，直出不再落档；表外空套照旧落档）
		var plus: Array = b.get("bResultPlus", [])
		if plus.size() > 2 and float(plus[2]) != 0.0:
			var in_tbl := bool(b.get("tqSuitFixed", {}).get("in_table", false))
			out.append({"name": XTianqiSuitFixed.LABEL_DROP_SRC, "value": float(plus[2]) if in_tbl else tier(float(plus[2]))})
	out.append_array(XTianqiTrumpet.drop_sources(a))  # 天启篇号卷七号·赏赐（定值，不落档）
	return out


## 全队掉率加成合计（百分数，没递减）。members 不给时取出战栏的上场＋助力位
static func party_bonus(s: XState, members = null) -> float:
	var ms: Array = members if members is Array else XTianqiAffixBattle.members(s)
	var b: Dictionary = table().get("bonus", {})
	var total := 0.0
	var hunter := false
	var drain := false
	for a in ms:
		for src in sources_of(a):
			total += float(src.value)
		hunter = hunter or not a.traits_with_id(64, TREASURE_HUNTER).is_empty()
		drain = drain or XRaven.has(a, XRaven.SOUL_DRAIN)
	if hunter:
		total += float(b.get("treasure_hunter", 30))
	if drain:
		total += float(b.get("soul_drain", 20))
	total += XTianqiAffixBattle.party_sum(ms, "drop_rate")
	return total


## T830-C1 的规则开着没有（不看存档；s 版见 base_curve_on）
static func _base_v10() -> bool:
	return REDESIGN_V10 and BASE_CURVE_V10 and table().get("v10") is Dictionary


static func base_curve_on(s = null) -> bool:
	return _base_v10() and on(s)


## T830-C2 的通用池与部位均衡规则开着没有（不看存档；s 版见 pool_slot_on）
static func _pool_slot_v10() -> bool:
	return REDESIGN_V10 and POOL_AND_SLOT_V10 and table().get("v10", {}).get("generic") is Dictionary


static func pool_slot_on(s = null) -> bool:
	return _pool_slot_v10() and on(s)


## D482：白名单里的 11 种无其他来源材料恢复 0.5% 托底（ID 从 drop_table.json 读）
static func _item_floor_kept(id: int) -> bool:
	if not ITEM_FLOOR_KEEP_V10 or id <= 0 or not _base_v10():
		return false
	if not _floor_keep_loaded:
		_floor_keep_set = {}
		for x in table().v10.get("item_floor_keep_ids", []):
			_floor_keep_set[int(x)] = true
		_floor_keep_loaded = true
	return _floor_keep_set.has(id)


## T830-C2：删除栏位防具直接过滤不掉的概率截断线（raw < 0.003）；开关关着返回 0
static func reroll_cut_raw() -> float:
	if not _pool_slot_v10():
		return 0.0
	return float(table().v10.generic.get("reroll_cut_raw", 0.003))


## 递减后的有效加成（百分数）：新曲线 k＝155、封顶 95%；C1 关着回旧曲线
static func effective(total: float) -> float:
	if total <= 0.0 or not _base_v10():
		return legacy_effective(total)
	var b: Dictionary = table().v10.get("bonus", {})
	var k := float(b.get("k", 155))
	return minf(float(b.get("eff_cap", 95)), total * k / (total + k))


## 旧曲线（k＝200、不封顶）：材料和道具一直走它
static func legacy_effective(total: float) -> float:
	var b: Dictionary = table().get("bonus", {})
	if total <= 0.0:
		return maxf(total, float(b.get("negative_floor", -90)))
	var k := float(b.get("k", 200))
	return total * k / (total + k)


static func party_mult(s: XState, members = null) -> float:
	var total := party_bonus(s, members)
	return 1.0 + (effective(total) if base_curve_on(s) else legacy_effective(total)) / 100.0


## 状态页「全队掉率」：有封顶时写「当前/封顶」，到顶只写封顶和「满」；没有封顶（C1 关着）只写当前
static func party_mult_text(s: XState) -> String:
	var now := roundi(party_mult(s) * 100.0)
	if not base_curve_on(s):
		return "%d%%" % now
	var cap := 100 + int(table().v10.get("bonus", {}).get("eff_cap", 95))
	return "%d%% 满" % cap if now >= cap else "%d/%d%%" % [now, cap]


static func legacy_party_mult(s: XState, members = null) -> float:
	return 1.0 + legacy_effective(party_bonus(s, members)) / 100.0


static func difficulty_mult(s: XState) -> float:
	if not DIFFICULTY or s == null or not s.flags.get("tianqi") is Dictionary:
		return 1.0
	return XTianqiBalance.reward_mult(s)  # 难度奖励倍率：balance_table.json scaling.reward，和金钱共用（金钱重构 v0.2）


## 装备的难度掉落倍率（v10.diff_mult，和金钱脱钩）；C1 关着同 difficulty_mult
static func drop_diff_mult(s: XState) -> float:
	var old := difficulty_mult(s)
	if not DIFFICULTY or s == null or not s.flags.get("tianqi") is Dictionary or not base_curve_on(s):
		return old
	return float(table().v10.get("diff_mult", {}).get(str(s.flags.tianqi.get("difficulty", "")), old))


## 一只怪的掉落行按种类取的倍率 [材料和道具, 装备]（全队 × 难度，没含荒年）；C1 关着两个一样
static func row_mults(s: XState, members = null) -> Array:
	var total := party_bonus(s, members)
	var item := (1.0 + legacy_effective(total) / 100.0) * difficulty_mult(s)
	if not base_curve_on(s):
		return [item, item]
	return [item, (1.0 + effective(total) / 100.0) * drop_diff_mult(s)]


## 只吃一半全队加成、不吃难度的倍率（二档稀有款、按敌群挂的极光剑一）
static func half_mult(s: XState, members = null) -> float:
	return 1.0 + (party_mult(s, members) - 1.0) * 0.5


## 这一行用哪个倍率（mults＝row_mults 的结果）
static func row_mult(mults: Array, kind: int) -> float:
	return float(mults[0 if kind < 2 else 1])


## 怪物表掉落的倍率（XBattleLogic.drop_chances，招牌关着时用；仍带 0.2 底率，不再有寻宝猎人的 ×5 和神话怪）。kind：行的种类，材料走旧倍率
static func table_rate(logic, kind := 2) -> float:
	var s: XState = logic.state
	if kind < 2:
		return BASE_RATE * legacy_party_mult(s, _members(logic)) * difficulty_mult(s)
	return BASE_RATE * party_mult(s, _members(logic)) * drop_diff_mult(s)


static func _members(logic) -> Array:
	var ms: Array = XTianqiAffixBattle._reward_members(logic)
	return ms if not ms.is_empty() else XTianqiAffixBattle.members(logic.state)


## 怪物表里这一条在天启篇还掷不掷：通用掉落开着时，精良及以下的装备不掷；C2 开着时 raw < 0.003 的删除栏位防具也直接过滤不掉
static func keeps_row(s: XState, kind: int, id: int, raw := -1.0) -> bool:
	if not generic_on(s) or kind < 2:
		return true
	if kind == 3 and pool_slot_on(s) and XTianqiGear.CLEAN_DELETED and XTianqiGear.deleted_armor(id):
		if raw >= 0.0 and raw < reroll_cut_raw() - 1e-12:
			return false  # T830-C2：堵死删栏重抽漏洞，raw < 0.003 直接不掉
	if rare_gear(kind, id):
		return true  # 低档稀有装备不进通用池，照原表掉
	var rec := XDB.rec("Weapons" if kind == 2 else "Armors", id)
	return XQuality.grade(rec) > int(table().get("generic", {}).get("table_cut_grade", 2))


# ---- 招牌掉落 ----

static func signature_on(s = null) -> bool:
	return SIGNATURE and on(s)


## 一行的面板概率（没乘全队倍率、难度倍率）：raw 是原表的概率（1÷分母，或 <Enemy Drops> 的百分数）；
## enemy_id：这一行在哪只敌人身上（T395 排除能反复打的敌人用，-1＝不看）
static func signature_base(kind: int, id: int, raw: float, enemy_id := -1) -> float:
	var g: Dictionary = table().get("signature", {})
	var item_p := minf(1.0, maxf(raw * float(g.get("item_base", BASE_RATE)), float(g.get("item_floor", 0.005))))
	if raw >= 1.0 and sure_medal(kind, id, enemy_id):
		return 1.0
	if kind < 2:
		return raw * float(g.get("item_base", BASE_RATE)) if low_item(kind, raw, id) else item_p
	if raw >= 1.0:
		return 1.0
	if kind == 3 and _pool_slot_v10() and XTianqiGear.CLEAN_DELETED and XTianqiGear.deleted_armor(id):
		if raw < reroll_cut_raw() - 1e-12:
			return 0.0  # T830-C2：raw < 0.003 的删除栏位防具不掉
		return minf(1.0, raw * float(g.get("item_base", BASE_RATE)))  # T830-C2：其余删栏防具按 raw × 0.2 掷，不垫 1%～3% 托底
	if rare_gear(kind, id):
		return minf(1.0, raw * float(g.get("item_base", BASE_RATE)))  # 低档稀有装备：原表 × 底率，不垫底
	var range_ = g.get("gear_range", {}).get(str(XQuality.grade(XDB.rec("Weapons" if kind == 2 else "Armors", id))))
	if not range_ is Array:
		return item_p  # 精良及以下（通用掉落关着或异化装备挑本体时才会问到）
	return clampf(raw, float(range_[0]), float(range_[1]))


## T830-C1：原表概率极低（≤0.05%）的材料和道具，不垫到 item_floor（D482 白名单 11 种除外）。留一点浮点余量：图鉴那边的 raw 是两次倒数算回来的
static func low_item(kind: int, raw: float, id := -1) -> bool:
	if kind != 1 or not _base_v10():
		return false
	if raw > float(table().v10.get("item_no_floor_max", 0.0005)) + 1e-12:
		return false
	return not _item_floor_kept(id)


## 这一行的递增步长用不用精细取整
static func fine_row(kind: int, raw: float, id := -1) -> bool:
	return low_item(kind, raw, id) or (kind >= 2 and PRD_FINE_GEAR_V10 and _sig_v10())


# ---- C3：招牌新区间、二档稀有款、绝世 ----

## C3 的规则开着没有（不看存档；s 版见 signature_v10_on）。要 C1 开着：新区间和硬顶是按新曲线定的
static func _sig_v10() -> bool:
	return SIGNATURE_V10 and _base_v10() and table().v10.get("signature") is Dictionary


static func signature_v10_on(s = null) -> bool:
	return _sig_v10() and bonus_on(s) and signature_on(s)


static func _index() -> Dictionary:
	if _sig_index.is_empty():
		var g: Dictionary = table().v10.signature
		var out := {"rare": {}, "raw_only": {}, "moved": {}}
		for t in g.get("rare2", {}).values():
			for x in t.gear:
				out.rare["%d:%d" % [int(x[0]), int(x[1])]] = t
		for x in g.get("raw_only", []):
			out.raw_only["%d:%d" % [int(x[0]), int(x[1])]] = true
		for x in g.get("removed", []):
			out.moved["%d:%d" % [int(x[0]), int(x[1])]] = true
		for row in (g.get("epic", []) as Array) + (g.get("troop_rare", []) as Array):
			if not row.get("keep_rows", false):
				out.moved["%d:%d" % [int(row.gear[0]), int(row.gear[1])]] = true
		_sig_index = out
	return _sig_index


# ---- T868（D501）：33 层守层者变身后（930 号）的天道制裁·混沌至高 ----
## 正式 33 层打赢第一次必给一把（大厅牢妲再挑战不算首杀），之后每场独立掷一次 F33_CHANCE，不吃爆率和难度、不累计，
## 走绝世的掉落路径（battle_troop_drops）；930 原表那一行在天启篇不再掷。31 层七位守护者照旧走 v10.signature.epic。
## F33_JUDGMENT = false 回到原表必掉。
static var F33_JUDGMENT := true
const F33_ENEMY := 930
const F33_WEAPON := 2011
const F33_FLOOR := 33
const F33_CHANCE := 0.001


static func f33_on(s) -> bool:
	return F33_JUDGMENT and XTianqi.active(s) and signature_v10_on(s)


## 首杀那把领过没有：有记录，或旧档已经过了 33 层（变量 20 大于 33）。只读，不建分区
static func f33_claimed(s: XState) -> bool:
	if int(s.variable(20)) > F33_FLOOR:
		return true
	var acct = XTianqiSave.peek(s, "drop")
	return acct is Dictionary and bool(acct.get("f33_judgment_got", false))


## 这一场打赢是不是必给：没领过，且不是大厅牢妲的再挑战
static func f33_sure(s: XState) -> bool:
	return not f33_claimed(s) and int(s.map_id) != XTianqi.HALL_MAP


## XBattleLogic.grant 在掉落入包后调：本场掉的是首杀那把就记下
static func f33_commit(s: XState, drops: Array) -> void:
	if drops.any(func(d): return d.get("f33_first", false)):
		store(s).f33_judgment_got = true


## 这一场 930 号那把掉不掉（[] 或一行）。34 层鸿钧借同一个敌群，不算。roll_fn 给一个 0～1 随机数，必给时不取
static func _f33_drops(logic, roll_fn: Callable) -> Array:
	var s: XState = logic.state
	if not f33_on(s) or XTianqiSummit.last_was_hongjun() or not logic.enemies.any(func(e): return not e.hidden and int(e.enemy_id) == F33_ENEMY):
		return []
	var first := f33_sure(s)
	if not first and float(roll_fn.call()) >= F33_CHANCE:
		return []
	var d := {"kind": 2, "id": F33_WEAPON, "tq_troop": true}
	if first:
		d["f33_first"] = true
	return [d]


# ---- D568（T988）：「天才灵魂的钱包」由第 20 层守层者首次打赢必给 ----
## 塔门不再有天才灵魂那场（D566），他身上必掉的钱包挪到守层者（含替身）；每档一件，和 _f33_drops 同一条路进结算面板，不吃爆率。
## 天才灵魂那一行在启封不再掷。false 回到原表
static var WALLET_F20 := true
const WALLET := 3612
const WALLET_FLOOR := 20
const WALLET_OLD_ENEMY := 522


static func wallet_on(s) -> bool:
	return WALLET_F20 and XTianqi.active(s) and signature_v10_on(s)


## 这件是不是钱包（只在启封档认），锁没锁都算
static func is_wallet(s, e: Dictionary) -> bool:
	return wallet_on(s) and str(e.get("kind", "")) == "armor" and int(e.get("base", 0)) == WALLET


## 领过没有。只读，不建分区
static func wallet_claimed(s: XState) -> bool:
	var acct = XTianqiSave.peek(s, "drop")
	return acct is Dictionary and bool(acct.get("wallet_got", false))


## XBattleLogic.grant 在掉落入包后调
static func wallet_commit(s: XState, drops: Array) -> void:
	if drops.any(func(d): return d.get("wallet_first", false)):
		store(s).wallet_got = true


static func _wallet_drops(s: XState, troop_id: int) -> Array:
	if not wallet_on(s) or wallet_claimed(s) or XTianqiJinran.guardian_floor_1_30(troop_id) != WALLET_FLOOR:
		return []
	return [{"kind": 3, "id": WALLET, "tq_troop": true, "wallet_first": true}]


## 图鉴、地图预览：这只敌人在不在第 20 层守层者的敌群里
static func _wallet_enemy(enemy_id: int) -> bool:
	return XZhenqi.GUARDIANS.keys().any(func(t): return int(XZhenqi.GUARDIANS[t]) == WALLET_FLOOR and XDB.rec("Troops", int(t)).get("members", []).any(func(m): return int(m.enemyId) == enemy_id))


## 改成按敌群每场掷的装备（和麒麟啸风甲）：怪物表里原来的低概率行不掷，必掉行照旧
static func moved_row(s: XState, kind: int, id: int, raw: float) -> bool:
	return kind >= 2 and raw < 1.0 and signature_v10_on(s) and _index().moved.has("%d:%d" % [kind, id])


## 品质低、又不在通用掉落 10 个部位里的（白马 A4472、剑道首领身上的两匹）：C2 起通用掉落抽不到它，怪物表那一行要照原表 × 底率留着，不然没有来源
static func off_slot_low(kind: int, id: int) -> bool:
	if kind != 3 or XTianqiGear.deleted_armor(id):
		return false
	var rec := XDB.rec("Armors", id)
	return not REG_SLOTS_10.has(int(rec.get("etypeId", 0))) and XQuality.grade(rec) <= int(table().get("generic", {}).get("table_cut_grade", 2))


## 怪物表这一行掷不掷。all_rows：连交给通用掉落的行也算（异化装备挑本体用），但搬走的绝世行一样不算
static func row_open(s: XState, kind: int, id: int, raw: float, all_rows := false, enemy_id := -1) -> bool:
	if XTianqi.active(s):
		var tbl := "Items" if kind == 1 else ("Weapons" if kind == 2 else ("Armors" if kind == 3 else ""))
		if tbl == "" or str(XDB.rec(tbl, id).get("name", "")).strip_edges() == "":
			return false  # T959：启封过滤无名空白记录（如 Item 2878），面板不列、实战不掉；西游档不动
	if enemy_id == F33_ENEMY and kind == 2 and id == F33_WEAPON and f33_on(s):
		return false  # T868：这一行改由 _f33_drops 给
	if enemy_id == WALLET_OLD_ENEMY and kind == 3 and id == WALLET and wallet_on(s):
		return false  # D568：改由 _wallet_drops 给
	if moved_row(s, kind, id, raw):
		return false
	return all_rows or keeps_row(s, kind, id, raw) or (signature_v10_on(s) and pool_slot_on(s) and off_slot_low(kind, id))


## 怪物表一行最后的面板概率：mults＝row_mults，half＝half_mult，famine＝荒年。实战和图鉴都走这里。
## C3 关着、材料、必掉行、删除栏位的防具：signature_base × 倍率
static func row_chance(s: XState, kind: int, id: int, raw: float, enemy_id: int, mults: Array, half: float, famine := 1.0) -> float:
	var mult := row_mult(mults, kind) * famine
	if kind >= 2 and raw < 1.0 and signature_v10_on(s) and not (kind == 3 and XTianqiGear.CLEAN_DELETED and XTianqiGear.deleted_armor(id)):
		var key := "%d:%d" % [kind, id]
		var g: Dictionary = table().v10.signature
		var rare = _index().rare.get(key)
		if rare is Dictionary:
			return minf(float(rare.cap), float(rare.base) * half * famine)
		if _index().raw_only.has(key) or off_slot_low(kind, id):
			return minf(1.0, raw * float(table().get("signature", {}).get("item_base", BASE_RATE)) * mult)
		var gr := str(XQuality.grade(XDB.rec("Weapons" if kind == 2 else "Armors", id)))
		if g.gear_range_by_diff.has(gr):
			var diff := str(s.flags.tianqi.get("difficulty", ""))
			var by_diff: Dictionary = g.gear_range_by_diff[gr]
			var range_: Array = by_diff.get(diff, by_diff.xunchang)
			var caps: Dictionary = g.caps_by_diff[gr]
			return minf(float(caps.get(diff, caps.xunchang)), clampf(raw, float(range_[0]), float(range_[1])) * mult)
	return minf(1.0, signature_base(kind, id, raw, enemy_id) * mult)


## 绝世这一行在这一场算不算：敌群在名单里；hall_troops 只认大厅的再挑战（首次通关那场不算）；summit 认 34～36 层再挑战的标记，不看借来的敌群号
static func epic_here(s: XState, row: Dictionary, troop_id: int, rechallenge := 0) -> bool:
	var diffs: Array = row.get("diffs", [])
	if not diffs.is_empty() and not diffs.has(str(s.flags.tianqi.get("difficulty", ""))):
		return false
	if rechallenge > 0:
		return bool(row.get("summit", false))
	return _has_troop(row.troops, troop_id) or (s.map_id == XTianqi.HALL_MAP and _has_troop(row.get("hall_troops", []), troop_id))


static func _has_troop(list: Array, troop_id: int) -> bool:
	return list.any(func(t): return int(t) == troop_id)


## 按敌群挂的极光剑一：整张名单共用一份累计（flags.tianqi.drop.pity），换着敌群打也接着数
static func troop_key(row: Dictionary) -> String:
	return "troop:%d:%d" % [int(row.gear[0]), int(row.gear[1])]


static func troop_rare_chance(row: Dictionary, half: float, famine := 1.0) -> float:
	return minf(float(row.cap), float(row.base) * half * famine)


## 这一场按敌群挂的掉落 [{kind, id, tq_troop}]：每件只掷一次，和敌群里有几只怪无关。roll_fn 每次给一个 0～1 随机数，只有绝世用
static func troop_drops(s: XState, troop_id: int, rechallenge: int, half: float, famine: float, roll_fn: Callable) -> Array:
	var out := []
	if not signature_v10_on(s):
		return out
	var g: Dictionary = table().v10.signature
	for row in g.epic:
		if epic_here(s, row, troop_id, rechallenge) and float(roll_fn.call()) < float(row.p):
			out.append({"kind": int(row.gear[0]), "id": int(row.gear[1]), "tq_troop": true})
	if rechallenge > 0:
		return out  # 34～36 层再挑战借用别的敌群号，不按敌群号给极光剑一
	for row in g.troop_rare:
		if _has_troop(row.troops, troop_id) and roll_signature(s, troop_key(row), troop_rare_chance(row, half, famine), true):
			out.append({"kind": int(row.gear[0]), "id": int(row.gear[1]), "tq_troop": true, "sig": troop_key(row)})
	return out


## XBattleLogic.rewards 调：一场只掷一次（rewards 会被多处调用）。不受挂机屏蔽掉落、品质屏蔽影响（白马·洪荒等数据品质是普通，会被误丢）
static func battle_troop_drops(logic) -> Array:
	if not signature_v10_on(logic.state):
		return []
	if not logic.has_meta("tianqi_troop_drops"):
		var drops := []
		if not logic.enemies.any(func(e): return e.zq_trial_loot) and logic.enemies.any(func(e): return not e.hidden):
			var roll := func(): return logic.random.reward_for("tianqi_epic").next_float("tianqi_epic", "battle")
			drops = troop_drops(logic.state, int(logic.troop_id), int(logic.get_meta("tianqi_rechallenge", 0)),
				half_mult(logic.state, _members(logic)), XTianqiFamineAlien.drop_mult(logic), roll)
			drops.append_array(_f33_drops(logic, roll))
			drops.append_array(_wallet_drops(logic.state, int(logic.troop_id)))
			if int(logic.get_meta("tianqi_rechallenge", 0)) == 0:  # 34～36 层再挑战借用别的敌群号，不算
				drops.append_array(XTianqiAbyssSix.drops(logic.state, int(logic.troop_id), half_mult(logic.state, _members(logic)), XTianqiFamineAlien.drop_mult(logic)))  # T949 深渊六式主动书，自己记账，不取这里的随机数
		logic.set_meta("tianqi_troop_drops", drops)
	return (logic.get_meta("tianqi_troop_drops") as Array).duplicate(true)


## 图鉴、地图预览：这只敌人所在敌群上挂的行 [{kind, id, chance, fails}]（概率按场算）
static func troop_rows(s: XState, enemy_id: int) -> Array:
	if not signature_v10_on(s):
		return []
	var g: Dictionary = table().v10.signature
	if _troop_rows_by_enemy.is_empty():
		for part in ["epic", "troop_rare"]:
			for i in (g[part] as Array).size():
				var seen := {}
				for t in (g[part][i].troops as Array) + (g[part][i].get("hall_troops", []) as Array):
					for m in XDB.rec("Troops", int(t)).get("members", []):
						seen[int(m.enemyId)] = true
				for eid in seen:
					if not _troop_rows_by_enemy.has(eid):
						_troop_rows_by_enemy[eid] = []
					_troop_rows_by_enemy[eid].append([part, i])
	var out := []
	if enemy_id == F33_ENEMY and f33_on(s):  # T868：930 不在任何敌群里，图鉴单独列
		out.append({"kind": 2, "id": F33_WEAPON, "chance": F33_CHANCE if f33_claimed(s) else 1.0, "fails": 0})
	if wallet_on(s) and _wallet_enemy(enemy_id):  # 领过也列着，好查来源；once：行尾写「首胜必得／已领取」，不写概率
		out.append({"kind": 3, "id": WALLET, "chance": 0.0 if wallet_claimed(s) else 1.0, "fails": 0, "once": true})
	for ref in _troop_rows_by_enemy.get(enemy_id, []):
		var row: Dictionary = g[ref[0]][ref[1]]
		if ref[0] == "epic":
			var diffs: Array = row.get("diffs", [])
			if diffs.is_empty() or diffs.has(str(s.flags.tianqi.get("difficulty", ""))):
				out.append({"kind": int(row.gear[0]), "id": int(row.gear[1]), "chance": float(row.p), "fails": 0})
		else:
			out.append({"kind": int(row.gear[0]), "id": int(row.gear[1]), "chance": troop_rare_chance(row, half_mult(s)), "fails": signature_fails(s, troop_key(row))})
	out.append_array(XTianqiAbyssSix.preview_rows(s, enemy_id))
	return out


## T395：原表必掉时一定给的奖碑和 SURE_EXTRA 八样（MEDAL_SURE 关掉不认；SURE_EXCLUDE_ENEMIES 身上的不算）
static func sure_medal(kind: int, id: int, enemy_id := -1) -> bool:
	return MEDAL_SURE and kind == 1 and (MEDALS.has(id) or SURE_EXTRA.has(id)) and not SURE_EXCLUDE_ENEMIES.has(enemy_id)


## 招牌键 "敌人:种类:编号" 是不是奖碑，且原表这一行必掉（荒年等减掉率乘下去后 p 不到 1，也照给）
static func _sure_medal_key(key: String) -> bool:
	if not MEDAL_SURE:
		return false
	var parts := key.split(":")
	if parts.size() != 3 or not sure_medal(int(parts[1]), int(parts[2]), int(parts[0])):
		return false
	var e := XDB.rec("Enemies", int(parts[0]))
	for d in e.get("dropItems", []):
		if int(d.get("kind", 0)) == 1 and int(d.get("dataId", 0)) == int(parts[2]) and float(d.get("denominator", 0)) > 0.0 and float(d.denominator) <= 1.0:
			return true
	# T401 返修（小A 核 P1-1）：<Enemy Drops>（YEP_ExtraEnemyDrops）里写 100% 的行也算必掉（混沌避难所 724～728 配在这里）
	for x in XBattleLogic._extra_drops(e):
		if int(x.kind) == 1 and int(x.id) == int(parts[2]) and float(x.rate) >= 1.0:
			return true
	return false


## 递增概率的步长 C：第 n 次（从 1 数）掷中的几率是 min(1, C×n)，长期平均是 p
static var _prd: Dictionary = {}
## fine：低于 prd_exact_from 的按 v10.prd_fine_snap（0.001%）取整，再低到它的 100 倍以下就不取整（取了误差反而超过 1%）；否则按 0.1% 取整
static func prd_step(p: float, fine := false) -> float:
	if p <= 0.0:
		return 0.0
	if p >= 1.0:
		return 1.0
	if fine and _base_v10() and p < float(table().get("signature", {}).get("prd_exact_from", 0.05)):
		var snap := float(table().v10.get("prd_fine_snap", 0.00001))
		var q := p if p < snap * 100.0 else snappedf(p, snap)
		return PI * q * q / 2.0
	var key := snappedf(p, 0.001)
	if key <= 0.0:
		return PI * p * p / 2.0
	if _prd.has(key):
		return float(_prd[key])
	var c: float
	if key < float(table().get("signature", {}).get("prd_exact_from", 0.05)):
		c = PI * key * key / 2.0  # 小概率的近似式，误差百分之几
	else:
		var lo := 0.0
		var hi := key
		for i in 40:
			c = (lo + hi) / 2.0
			if _prd_mean(c) > key:
				hi = c
			else:
				lo = c
		c = (lo + hi) / 2.0
	_prd[key] = c
	return c


## 步长 c 时的长期平均概率
static func _prd_mean(c: float) -> float:
	var by := 0.0
	var expect := 0.0
	var n := 1
	while by < 1.0 - 1e-12 and n <= 100000:
		var on_n := minf(1.0, c * n) * (1.0 - by)
		by += on_n
		expect += n * on_n
		n += 1
	return 1.0 / expect if expect > 0.0 else 1.0


## 存档里的掉落账：{seed, pity: {键: [连着没出的次数, 掷过的总次数]}}（存档门面分区 drop，XTianqiSave）
static func store(s: XState) -> Dictionary:
	return XTianqiSave.section(s, "drop")


## 存档门面的补法（XTianqiSave._fill）：made＝刚建的空账
static func fill(s: XState, d: Dictionary, made: bool) -> void:
	if made:
		# 没有掉落账的旧档：种子由存档里已有的宝珠种子（orbSeed，随存档保存；更旧的档由存档内容算出）派生，
		# 读同一个档每次都一样，首次招牌掉落不能靠读档重掷（gpt 甲档补核 P2）。SEED_FROM_SAVE 关掉回到全局随机
		d["seed"] = XOrbs.hash32("tianqi-drop|%d" % int(s.orb_seed if s != null else 0)) if SEED_FROM_SAVE else randi()  # 随机守卫：开关关时的旧路
	if not d.get("pity") is Dictionary:
		d["pity"] = {}
	if not d.get("breaker_pity") is Dictionary:
		d["breaker_pity"] = {}  # T835 破印兵器四个入口的保底账（XTianqiBreaker.v10_roll）
	if not d.get("breaker_guardian_got") is Array:
		d["breaker_guardian_got"] = []  # T835 首杀破印兵器已领的守层者层号


## 这一次掷中的几率（已经连着没出 n 次）
static func signature_chance(p: float, fails: int, fine := false) -> float:
	return minf(1.0, prd_step(p, fine) * float(fails + 1)) if p < 1.0 else 1.0


## 掷一次招牌掉落：key＝「敌人号:种类:编号」，p＝乘完倍率的面板概率。结果由存档里的种子和次数算出，记账后返回中没中；fine 见 fine_row
static func roll_signature(s: XState, key: String, p: float, fine := false) -> bool:
	if p > 0.0 and p < 1.0 and _sure_medal_key(key):
		p = 1.0  # T395：奖碑必掉，荒年等倍率压到 1 以下也照给
	if p <= 0.0:
		return false
	if p >= 1.0:
		# 必掉也算出了：已有账的清掉连败、推进总次数（「出了归零」，gpt 甲档补核 P2）；没账的不新建，免得存档里堆一堆必掉行。
		# PITY_RESET_ON_SURE 关掉回到直接返回
		var acct = XTianqiSave.peek(s, "drop")
		if PITY_RESET_ON_SURE and acct is Dictionary:
			var row0 = acct.get("pity", {}).get(key)
			if row0 is Array and row0.size() >= 2:
				store(s).pity[key] = [0, int(row0[1]) + 1]
		return true
	var d := store(s)
	var row = d.pity.get(key)
	var fails := int(row[0]) if row is Array and row.size() >= 2 else 0
	var total := int(row[1]) if row is Array and row.size() >= 2 else 0
	# 字符串自带的 hash 对相邻的次数不够散（实测命中率偏低），用 sha256 的前 32 位（R2 收进 XTianqiRandom.drop_hash，公式不变）
	var r := XTianqiRandom.drop_hash(int(d.get("seed", 0)), key, total)
	var hit := r < signature_chance(p, fails, fine)
	d.pity[key] = [0 if hit else fails + 1, total + 1]
	return hit


## 连着没出几次了（图鉴指路用）
static func signature_fails(s: XState, key: String) -> int:
	var acct = XTianqiSave.peek(s, "drop")
	if not signature_on(s) or not acct is Dictionary:
		return 0
	var row = acct.get("pity", {}).get(key)
	return int(row[0]) if row is Array and row.size() >= 2 else 0


# ---- 通用掉落 ----

## 这场战斗算哪一层（0＝不掉通用装备）
static func floor_of(s: XState) -> int:
	var f := XDungeon.boss_floor(s.map_id)
	var range_: Array = table().get("generic", {}).get("floors", [1, 30])
	return f if f >= int(range_[0]) and f <= int(range_[1]) else 0


## 这一层的门槛品质档（法宝上限对应的喂养门槛）
static func gate_grade(floor_no: int) -> int:
	return XFabaoFeed.min_grade(float(mini(XMagicWeapon.CAP_TOP, 9 + 3 * maxi(1, floor_no))))


## 这一层挑装备用的等级（按层插值）
static func level_of(floor_no: int) -> int:
	var rows: Array = table().get("generic", {}).get("level_by_floor", [])
	if rows.is_empty():
		return 99
	var prev: Array = rows[0]
	for row in rows:
		if floor_no <= int(row[0]):
			if int(row[0]) == int(prev[0]):
				return int(row[1])
			var t := float(floor_no - int(prev[0])) / float(int(row[0]) - int(prev[0]))
			return roundi(lerpf(float(prev[1]), float(row[1]), clampf(t, 0.0, 1.0)))
		prev = row
	return int(prev[1])


## 每场期望件数
static func pieces(s: XState, floor_no: int, members = null) -> float:
	var g: Dictionary = table().get("generic", {})
	var n := float(g.get("pieces", 0.9)) * float(g.get("floor_mult", {}).get(str(floor_no), 1.0))
	return maxf(0.0, n * party_mult(s, members) * drop_diff_mult(s))


## 副本里高一档、高两档权重的倍数（不在副本里是 1）
static func dungeon_up(s: XState) -> float:
	if s == null or int(s.variable(XDungeon.VAR_INSIDE)) <= 0:
		return 1.0
	var tiers: Array = table().get("dungeon_up", {}).get("by_tier", [1.0])
	return float(tiers[clampi(int(s.variable(XDungeon.VAR_TIER)) - 1, 0, tiers.size() - 1)])


## 26～30 层副本四档插值系数（野外/普通 0、冒险 0.33、勇士 0.67、王者 1.0）
static func _dungeon_tier_t(s: XState, up := 1.0) -> float:
	var ts: Array = table().v10.generic.get("f26_30_tier_t", [0.0, 0.33, 0.67, 1.0])
	if s != null and int(s.variable(XDungeon.VAR_INSIDE)) > 0:
		return float(ts[clampi(int(s.variable(XDungeon.VAR_TIER)) - 1, 0, ts.size() - 1)])
	if up <= 1.0:
		return float(ts[0])
	var by_tier: Array = table().get("dungeon_up", {}).get("by_tier", [1.0, 1.3, 1.6, 2.0])
	for i in by_tier.size():
		if is_equal_approx(up, float(by_tier[i])) and i < ts.size():
			return float(ts[i])
	var top_up := float(by_tier.back()) if not by_tier.is_empty() else 2.0
	return clampf((up - 1.0) / maxf(0.001, top_up - 1.0), 0.0, 1.0)


## T830-C2：26～30 层品质概率 [史诗, 传说, 不朽]（按难度与副本档位线性插值）
static func f26_30_probs(s: XState, up := 1.0) -> Array:
	var vg: Dictionary = table().v10.generic
	var diff := "xunchang"
	if s != null and s.flags.get("tianqi") is Dictionary:
		diff = str(s.flags.tianqi.get("difficulty", "xunchang"))
	var t := _dungeon_tier_t(s, up)
	var wild_epic := float(vg.get("f26_30_wild_epic", 0.28))
	var king_epic := float(vg.get("f26_30_king_epic", 0.26))
	var wild_imm := float(vg.get("f26_30_wild_imm", {}).get(diff, vg.get("f26_30_wild_imm", {}).get("xunchang", 0.13)))
	var king_imm := float(vg.get("f26_30_king_imm", {}).get(diff, vg.get("f26_30_king_imm", {}).get("xunchang", 0.193)))
	var epic := lerpf(wild_epic, king_epic, t)
	var imm := lerpf(wild_imm, king_imm, t)
	var leg := maxf(0.0, 1.0 - epic - imm)
	return [epic, leg, imm]


## 品质档：r 是 0～1 随机数；up 是高一档、高两档权重的倍数（C2：1～25 层走 f1_25_weights 仍乘 up，26～30 层按五档不朽占比与副本四档插值）
static func roll_grade(floor_no: int, r: float, up := 1.0, s: XState = null) -> int:
	var st: XState = s if s != null else XState.current
	var g: Dictionary = table().get("generic", {})
	if pool_slot_on(st):
		var vg: Dictionary = table().v10.generic
		var gate_v10 := gate_grade(floor_no)
		var top_v10 := int(g.get("top_grade", 5))
		if floor_no >= int(vg.get("f26_30_from", 26)):
			var probs := f26_30_probs(st, up)
			if r < float(probs[0]):
				return clampi(gate_v10 - 1, 0, top_v10)
			if r < float(probs[0]) + float(probs[1]):
				return clampi(gate_v10, 0, top_v10)
			return clampi(gate_v10 + 1, 0, top_v10)
		var w1: Array = (vg.get("f1_25_weights", [28, 57, 12, 3]) as Array).duplicate()
		for i in range(2, w1.size()):
			w1[i] = float(w1[i]) * up
		var total1 := 0.0
		for x in w1:
			total1 += float(x)
		var acc1 := 0.0
		var pick1 := w1.size() - 1
		for i in w1.size():
			acc1 += float(w1[i])
			if r * total1 < acc1:
				pick1 = i
				break
		return clampi(gate_v10 - 1 + pick1, 0, top_v10)
	var w: Array = (g.get("quality_weights", [30, 55, 12, 3]) as Array).duplicate()
	for i in range(2, w.size()):
		w[i] = float(w[i]) * up
	var gate := gate_grade(floor_no)
	var total := 0.0
	for x in w:
		total += float(x)
	var acc := 0.0
	var pick := w.size() - 1
	for i in w.size():
		acc += float(w[i])
		if r * total < acc:
			pick = i
			break
	return clampi(gate - 1 + pick, 0, int(g.get("top_grade", 5)))


static func pool(grade: int) -> Array:
	if _pool.is_empty():
		for r in XTianqiGear.drop_pool():
			var rec := XDB.rec("Weapons" if int(r[0]) == 2 else "Armors", int(r[1]))
			if not XTianqiGear._reroll_ok(int(r[0]), rec):
				continue
			if int(r[0]) == 3 and XTianqiGear.deleted_armor(int(r[1])):
				continue
			var gr := XQuality.grade(rec)
			if not _pool.has(gr):
				_pool[gr] = []
			_pool[gr].append([int(r[0]), int(r[1]), int(rec.get("meta", {}).get("req_level", 0))])
	if _pool_slot_v10():
		var key := "%d:%d" % [1 if RARE_KEEP else 0, grade]
		if not _pool_v10.has(key):
			_pool_v10[key] = (_pool.get(grade, []) as Array).filter(func(x): return not is_pool_rare(int(x[0]), int(x[1])))
		return _pool_v10[key]
	if not RARE_KEEP:
		return _pool.get(grade, [])
	if not _pool_common.has(grade):
		_pool_common[grade] = (_pool.get(grade, []) as Array).filter(func(x): return not rare_gear(int(x[0]), int(x[1])))
	return _pool_common[grade]


## 这件装备在全部敌人掉落表里的最高概率（没出现过是 0）
static func best_rate(kind: int, id: int) -> float:
	if _best_rate.is_empty():
		var enemies = XDB.table("Enemies")
		for e in (enemies if enemies is Array else []):
			if not e is Dictionary:
				continue
			e = XTianqiAbyss.enemy(e)
			for d in e.get("dropItems", []):
				if int(d.get("kind", 0)) in [2, 3] and float(d.get("denominator", 0)) > 0:
					_note_rate("%d:%d" % [int(d.kind), int(d.dataId)], 1.0 / float(d.denominator))
			for x in XBattleLogic._extra_drops(e):
				if int(x.kind) in [2, 3]:
					_note_rate("%d:%d" % [int(x.kind), int(x.id)], float(x.rate))
	return float(_best_rate.get("%d:%d" % [kind, id], 0.0))


static func _note_rate(key: String, p: float) -> void:
	_best_rate[key] = maxf(float(_best_rate.get(key, 0.0)), p)


## T830-C2：这件装备在全部敌人掉落表里的非必掉（raw < 1.0）最高概率（仅含必掉行或未出现返回 0）
static func best_non_sure_rate(kind: int, id: int) -> float:
	if _best_non_sure_rate.is_empty():
		var enemies = XDB.table("Enemies")
		for e in (enemies if enemies is Array else []):
			if not e is Dictionary:
				continue
			e = XTianqiAbyss.enemy(e)
			for d in e.get("dropItems", []):
				if int(d.get("kind", 0)) in [2, 3] and float(d.get("denominator", 0)) > 0:
					var p := 1.0 / float(d.denominator)
					if p < 1.0:
						var k := "%d:%d" % [int(d.kind), int(d.dataId)]
						_best_non_sure_rate[k] = maxf(float(_best_non_sure_rate.get(k, 0.0)), p)
			for x in XBattleLogic._extra_drops(e):
				if int(x.kind) in [2, 3]:
					var p := float(x.rate)
					if p < 1.0:
						var k := "%d:%d" % [int(x.kind), int(x.id)]
						_best_non_sure_rate[k] = maxf(float(_best_non_sure_rate.get(k, 0.0)), p)
	return float(_best_non_sure_rate.get("%d:%d" % [kind, id], 0.0))


## T830-C2：是否移出通用池与删栏重抽池（保持 rare_gear 原样不动）。开关关着时回退为 rare_gear
static func is_pool_rare(kind: int, id: int) -> bool:
	if kind < 2:
		return false
	if not _pool_slot_v10():
		return rare_gear(kind, id)
	if kind == 2 and XTianqiWeaponRework.retired("weapon", id):
		return true
	if rare_gear(kind, id):
		return true
	var cut := float(table().v10.generic.get("pool_rare_below", 0.002))
	return best_non_sure_rate(kind, id) < cut - 1e-12


## 低档稀有装备：精良及以下、原版最高掉率低于 generic.rare_below（RARE_KEEP 关着时都不算）
static func rare_gear(kind: int, id: int) -> bool:
	if not RARE_KEEP or kind < 2:
		return false
	var g: Dictionary = table().get("generic", {})
	var p := best_rate(kind, id)
	if p <= 0.0 or p >= float(g.get("rare_below", 0.0)):
		return false
	return XQuality.grade(XDB.rec("Weapons" if kind == 2 else "Armors", id)) <= int(g.get("table_cut_grade", 2))


static func _slot_of(row: Array) -> int:
	if int(row[0]) == 2:
		return 1
	return int(XDB.rec("Armors", int(row[1])).get("etypeId", 0))


## T830-C2：10 栏部位均衡与两步防重复规则（返回 {slots, weights, cands, total}，带开关态缓存）
static func slot_candidates(floor_no: int, grade: int) -> Dictionary:
	var key := "%d:%d:%d:%d" % [1 if _pool_slot_v10() else 0, 1 if RARE_KEEP else 0, floor_no, grade]
	if _slot_cache.has(key):
		return _slot_cache[key]
	var g: Dictionary = table().get("generic", {})
	var vg: Dictionary = table().get("v10", {}).get("generic", {})
	var lv := level_of(floor_no)
	var window := int(g.get("level_window", 15))
	var min_cands := maxi(1, int(vg.get("min_slot_cands", 3)))
	var w_map: Dictionary = vg.get("slot_weights_10", {})
	var all: Array = pool(grade)
	var by_slot_in := {}
	var by_slot_below := {}
	for s_id in REG_SLOTS_10:
		by_slot_in[s_id] = []
		by_slot_below[s_id] = []
	for x in all:
		var et := _slot_of(x)
		if not by_slot_in.has(et):
			continue
		var rlv := int(x[2])
		if rlv > lv:
			continue
		if rlv >= lv - window:
			(by_slot_in[et] as Array).append(x)
		else:
			(by_slot_below[et] as Array).append(x)
	var slots := []
	var weights := []
	var cands := {}
	var total := 0.0
	for s_id in REG_SLOTS_10:
		var list: Array = (by_slot_in[s_id] as Array).duplicate()
		if list.size() < min_cands:
			var below: Array = by_slot_below[s_id]
			if not below.is_empty():
				below.sort_custom(func(a, b):
					if int(a[2]) != int(b[2]):
						return int(a[2]) > int(b[2])
					if int(a[0]) != int(b[0]):
						return int(a[0]) < int(b[0])
					return int(a[1]) < int(b[1]))
				var need := min_cands - list.size()
				if below.size() <= need:
					list.append_array(below)
				else:
					var cut_lv := int(below[need - 1][2])
					for item_row in below:
						if int(item_row[2]) >= cut_lv:
							list.append(item_row)
						else:
							break
		cands[s_id] = list
		var c_eff := list.size()
		if c_eff > 0:
			var w_base := float(w_map.get(str(s_id), 0))
			var w_eff := w_base * (float(mini(c_eff, min_cands)) / float(min_cands))
			if w_eff > 0.0:
				slots.append(s_id)
				weights.append(w_eff)
				total += w_eff
	var res := {"slots": slots, "weights": weights, "cands": cands, "total": total}
	_slot_cache[key] = res
	return res


## 有人能穿这一件（按栏位、类型、专属判，等级也算）
static func _wearable(s: XState, row: Array, members: Array) -> bool:
	var rec := XDB.rec("Weapons" if int(row[0]) == 2 else "Armors", int(row[1]))
	if rec.is_empty():
		return false
	var item := rec.duplicate()
	item["kind"] = "weapon" if int(row[0]) == 2 else "armor"
	for a in members:
		if a.can_equip(item):
			return true
	return false


## 挑一件：品质档 grade（池空就往下一档），等级不超过这一层、尽量贴近。r1 决定要不要偏向能穿的，r2 挑哪一件；C2 开着时先按 r_slot 抽 10 栏部位，再在部位内做能穿偏向。没得挑返回 {}
static func pick(s: XState, floor_no: int, grade: int, members: Array, r1: float, r2: float, r_slot := -1.0) -> Dictionary:
	var g: Dictionary = table().get("generic", {})
	if pool_slot_on(s):
		var gr_v10 := grade
		while gr_v10 >= 0:
			var sc := slot_candidates(floor_no, gr_v10)
			var total := float(sc.total)
			if total > 0.0:
				var slots: Array = sc.slots
				var weights: Array = sc.weights
				var rs := r_slot if r_slot >= 0.0 else r2
				var target := clampf(rs, 0.0, 0.9999999) * total
				var acc := 0.0
				var pick_idx := slots.size() - 1
				var prev_acc := 0.0
				for i in slots.size():
					var w := float(weights[i])
					if target < acc + w:
						pick_idx = i
						prev_acc = acc
						break
					acc += w
					prev_acc = acc - w
				var chosen_slot := int(slots[pick_idx])
				var local_r2 := r2
				if r_slot < 0.0:
					var w_chosen := maxf(1e-9, float(weights[pick_idx]))
					local_r2 = clampf((target - prev_acc) / w_chosen, 0.0, 0.9999999)
				var cands_v10: Array = sc.cands[chosen_slot]
				if r1 < float(g.get("smart_share", 0.6)) and not members.is_empty():
					var smart_v10: Array = cands_v10.filter(func(x): return _wearable(s, x, members))
					if not smart_v10.is_empty():
						cands_v10 = smart_v10
				var row_v10: Array = cands_v10[clampi(floori(local_r2 * cands_v10.size()), 0, cands_v10.size() - 1)]
				return {"kind": int(row_v10[0]), "id": int(row_v10[1]), "generic": true}
			gr_v10 -= 1
		return {}
	var lv := level_of(floor_no)
	var window := int(g.get("level_window", 15))
	var gr := grade
	while gr >= 0:
		var all: Array = pool(gr)
		var cands: Array = all.filter(func(x): return int(x[2]) <= lv and int(x[2]) >= lv - window)
		if cands.is_empty():
			cands = all.filter(func(x): return int(x[2]) <= lv)
		if not cands.is_empty():
			if r1 < float(g.get("smart_share", 0.6)):
				var smart: Array = cands.filter(func(x): return _wearable(s, x, members))
				if not smart.is_empty():
					cands = smart
			var row: Array = cands[clampi(floori(r2 * cands.size()), 0, cands.size() - 1)]
			return {"kind": int(row[0]), "id": int(row[1]), "generic": true}
		gr -= 1
	return {}


## 守层者这一场固定给的品质档列表（不是守层者返回 null）：首杀＝还没过这一层（变量 20 不大于这一层）
static func guardian_grades(s: XState, troop_id: int):
	var floor_no := int(XZhenqi.GUARDIANS.get(troop_id, 0))
	var range_: Array = table().get("generic", {}).get("floors", [1, 30])
	if floor_no < int(range_[0]) or floor_no > int(range_[1]):
		return null
	var g: Dictionary = table().get("guardian", {})
	var gate := gate_grade(floor_no)
	var top := int(table().get("generic", {}).get("top_grade", 5))
	var out := []
	if int(s.variable(20)) <= floor_no:
		var first: Array = g.get("first", [1, 3])
		for i in int(first[0]):
			out.append(mini(gate + 1, top))
		for i in int(first[1]):
			out.append(gate)
	else:
		for i in int(g.get("late_repeat", 6)) if floor_no >= int(g.get("late_floors", 28)) else int(g.get("repeat", 2)):
			out.append(gate)
	return [floor_no, out]


## 这一场的通用掉落 [{kind, id, generic}]；roll 每次给一个 0～1 随机数。troop_id 是守层者时固定给
static func roll(s: XState, members: Array, roll_fn: Callable, troop_id := 0) -> Array:
	var out := []
	if not generic_on(s):
		return out
	var use_v10 := pool_slot_on(s)
	var fixed = guardian_grades(s, troop_id) if troop_id > 0 else null
	if fixed is Array:
		for gr in fixed[1]:
			var d := pick(s, int(fixed[0]), int(gr), members, float(roll_fn.call()), float(roll_fn.call()), float(roll_fn.call()) if use_v10 else -1.0)
			if not d.is_empty():
				out.append(d)
		return out
	var floor_no := floor_of(s)
	if floor_no <= 0:
		return out
	var n := pieces(s, floor_no, members)
	var count := floori(n)
	if float(roll_fn.call()) < n - float(count):
		count += 1
	var up := dungeon_up(s)
	for i in count:
		var d := pick(s, floor_no, roll_grade(floor_no, float(roll_fn.call()), up, s), members, float(roll_fn.call()), float(roll_fn.call()), float(roll_fn.call()) if use_v10 else -1.0)
		if not d.is_empty():
			out.append(d)
	return out


## 商店成交后调：这次买进来的装备（背包里 from 之后新增的）打上标记，不能喂法宝；price≥0 时记下单价（回售价封顶用，XTianqiMoney.sell_price）。
## 标记只是记账，天启篇档都打，不看掉落总开关：用不用由各自的开关定（NO_FEED_BOUGHT 管喂、XTianqiMoney.SELL_BOUGHT_CAP 管卖）
static func mark_bought(s: XState, from: int, price := -1) -> void:
	if s == null or not XTianqi.active(s):
		return
	for i in range(maxi(0, from), s.gear.size()):
		if s.gear[i] is Dictionary:
			s.gear[i]["tq_bought"] = true
			if price >= 0:
				s.gear[i]["tq_buy_price"] = price


## 这件装备因为是商店买的不能喂法宝
static func feed_blocked(s: XState, item: Dictionary) -> bool:
	return NO_FEED_BOUGHT and on(s) and bool(item.get("tq_bought", false))


# ---- 宝珠（神秘珠）掉落与各层阶表（T673 / T013 2I）----

static func guardian_orb_on(s = null) -> bool:
	return GUARDIAN_ORB and on(s)


## 1～30 层神秘珠层段（沿用 CodexOrbs.bands 1～30 边界，无数值改动；供守层者掉落与 N03 进度标尺共用）
static func orb_band(floor_no: int) -> Dictionary:
	var cfg: Dictionary = table().get("orb_drop", {})
	var fl: Array = cfg.get("floors", [1, 30])
	if fl.size() < 2 or floor_no < int(fl[0]) or floor_no > int(fl[1]):
		return {}
	for b in cfg.get("bands", []):
		if b is Dictionary and floor_no >= int(b.get("from", 0)) and floor_no <= int(b.get("to", 0)):
			return b
	return {}


## 本层神秘珠鉴定可达最高阶（1～5；不在 1～30 层返回 0，供 N03 进度标尺建档读取）
static func orb_max_rank(floor_no: int) -> int:
	var ranks: Array = orb_band(floor_no).get("ranks", [])
	return int(ranks[1]) if ranks.size() >= 2 else 0


## 1～30 逐层宝珠可达阶表 [{floor, item_id, name, min_rank, max_rank, weights}]（供 N03／T450 建档读取）
static func orb_tier_table() -> Array:
	var cfg: Dictionary = table().get("orb_drop", {})
	var fl: Array = cfg.get("floors", [1, 30])
	if fl.size() < 2:
		return []
	var out := []
	for f in range(int(fl[0]), int(fl[1]) + 1):
		var b := orb_band(f)
		if b.is_empty():
			continue
		var ranks: Array = b.get("ranks", [0, 0])
		var iid := int(b.get("item_id", 0))
		var bname := str(XTianqiOrbs.band_spec(iid).get("name", str(b.get("name", "")))) if XTianqiOrbs.on() else str(b.get("name", ""))
		out.append({
			"floor": f,
			"item_id": iid,
			"name": bname,
			"min_rank": int(ranks[0]) if ranks.size() >= 1 else 0,
			"max_rank": int(ranks[1]) if ranks.size() >= 2 else 0,
			"weights": (b.get("weights", []) as Array).duplicate(),
		})
	return out


## 1～30 层守层者层号（含替身守层者；非 1～30 层守层者返回 0）
static func orb_guardian_floor(troop_id: int) -> int:
	if troop_id <= 0:
		return 0
	var f := int(XZhenqi.GUARDIANS.get(troop_id, 0))
	if f == 0:
		f = int(XZhenqi.STAND_IN_GUARDIANS.get(troop_id, 0))
	var fl: Array = table().get("orb_drop", {}).get("floors", [1, 30])
	return f if fl.size() >= 2 and f >= int(fl[0]) and f <= int(fl[1]) else 0


## 这一层的守层者首胜神秘珠是否已在本存档领取（纯读不新建 flags.tianqi.drop 分区；兼容 JSON 读回的 float）
static func guardian_orb_claimed(s: XState, floor_no: int) -> bool:
	if s == null or floor_no <= 0:
		return false
	var acct = XTianqiSave.peek(s, "drop")
	if not acct is Dictionary:
		return false
	var got = acct.get("orb_got")
	if not got is Array:
		return false
	return (got as Array).any(func(v): return int(v) == floor_no)


## 记录这一层的守层者首胜神秘珠已领取（胜利结算 grant_sold 提交；正身与替身共用 floor_no）
static func _mark_guardian_orb_claimed(s: XState, floor_no: int) -> void:
	if s == null or floor_no <= 0 or not guardian_orb_on(s):
		return
	var d := store(s)
	if not d.get("orb_got") is Array:
		d["orb_got"] = []
	if not (d.orb_got as Array).any(func(v): return int(v) == floor_no):
		(d.orb_got as Array).append(floor_no)


## 试算一场 1～30 层守层者的首胜神秘珠（纯计算不写存档，供 battle_drops 缓存；胜利结算由 grant_sold 提交已领记录）。
## 规则（D331）：1～30 层每个守层者（含替身）首胜必给 1 颗本层段未鉴定神秘珠；13～30 层与 T236 残片奖励并发；
## 同一层（含替身）只给一次，旧档已过层（var 20 > floor_no）不补发。
## 返回 {grant: bool, floor: int, item_id: int, count: int, already_cleared: bool}
static func preview_guardian_orb(s: XState, troop_id: int) -> Dictionary:
	var empty := {"grant": false, "floor": 0, "item_id": 0, "count": 0, "already_cleared": false}
	if not guardian_orb_on(s):
		return empty
	var floor_no := orb_guardian_floor(troop_id)
	if floor_no <= 0:
		return empty
	if guardian_orb_claimed(s, floor_no) or int(s.variable(20)) > floor_no:
		return {"grant": false, "floor": floor_no, "item_id": 0, "count": 0, "already_cleared": true}
	var b := orb_band(floor_no)
	var item_id := int(b.get("item_id", 0))
	var cnt := int(table().get("orb_drop", {}).get("guardian_first", 1))
	if item_id <= 0 or cnt <= 0:
		return empty
	return {"grant": true, "floor": floor_no, "item_id": item_id, "count": cnt, "already_cleared": false}


## XBattleLogic.rewards 调：一场只掷一次（rewards 会被多处调用），屏蔽掉落照样管；
## T673（2I，D331）：1～30 层守层者（含替身）首胜必给 1 颗本层段神秘珠（与 T236 并发、同层不重复、旧档已过层不补、不走挂机屏蔽与折钱，背包满走宝珠坊暂存箱）。
static func battle_drops(logic) -> Array:
	var gen_on := generic_on(logic.state)
	var orb_on := guardian_orb_on(logic.state)
	if not gen_on and not orb_on:
		return []
	if not logic.has_meta("tianqi_generic"):
		var drops := []
		if not logic.enemies.any(func(e): return e.zq_trial_loot) and logic.enemies.any(func(e): return not e.hidden):
			if gen_on:
				drops = roll(logic.state, _members(logic), func(): return logic.random.reward_for("tianqi_generic").next_float("tianqi_generic", "battle"), int(logic.troop_id))
				drops = XPingbi.filter_drops(logic.state, _auto_sell(logic, drops))
			if orb_on:
				var orb := preview_guardian_orb(logic.state, int(logic.troop_id))
				if bool(orb.get("grant", false)):
					var oid := int(orb.item_id)
					var cnt := int(orb.count)
					logic.set_meta("tianqi_guardian_orb_floor", int(orb.floor))
					var direct := mini(cnt, XOrbs.free_space(logic.state, oid))
					for _i in direct:
						drops.append({"kind": 1, "id": oid, "generic": true, "guardian_orb": true})
					if cnt > direct:
						logic.set_meta("tianqi_guardian_orb_inbox", [oid, cnt - direct])
		logic.set_meta("tianqi_generic", drops)
	return (logic.get_meta("tianqi_generic") as Array).duplicate(true)


## 挂机「屏蔽掉落」开着时：通用掉落里低于这一层门槛档的不进背包，按卖价折成钱（原版是普通、优秀、精良一律丢掉；
## 天启篇这些装备是法宝的口粮，够门槛的要留着）。折的钱记在本场，XBattleLogic.grant 里发。AUTO_SELL 关着时照原版丢。
static func _auto_sell(logic, drops: Array) -> Array:
	var s: XState = logic.state
	if not (XHangUp.is_active(s) and bool(XHangUp.settings(s).DropShield)):
		return drops
	if not AUTO_SELL:
		return XHangUp.shield_drops(s, drops)
	var fixed = guardian_grades(s, int(logic.troop_id))
	var gate := gate_grade(int(fixed[0]) if fixed is Array else floor_of(s))
	var kept := []
	var gold := 0
	for d in drops:
		var rec := XDB.rec("Weapons" if int(d.kind) == 2 else "Armors", int(d.id))
		if XQuality.grade(rec) < gate:
			var tq := XTianqiMoney.sell_price_grade(s, XQuality.grade(rec))  # 金钱重构：按品质的卖价（场钱）
			gold += tq if tq >= 0 else floori(float(rec.get("price", 0)) / 2.0)
		else:
			kept.append(d)
	logic.set_meta("tianqi_generic_gold", gold)
	return kept


## XBattleLogic.grant 调：发自动卖掉的钱；并提交本场守层者首胜神秘珠已领记录与背包满暂存箱（仅胜利提交一次）
static func grant_sold(logic) -> int:
	var orb_floor := int(logic.get_meta("tianqi_guardian_orb_floor", 0))
	if orb_floor > 0:
		logic.set_meta("tianqi_guardian_orb_floor", 0)
		_mark_guardian_orb_claimed(logic.state, orb_floor)
	if logic.has_meta("tianqi_guardian_orb_inbox"):
		var inbox_pair = logic.get_meta("tianqi_guardian_orb_inbox", [])
		logic.remove_meta("tianqi_guardian_orb_inbox")
		if inbox_pair is Array and inbox_pair.size() >= 2 and int(inbox_pair[0]) > 0 and int(inbox_pair[1]) > 0:
			var inbox: Dictionary = logic.state.orb_state.inbox
			var k := str(int(inbox_pair[0]))
			inbox[k] = int(inbox.get(k, 0)) + int(inbox_pair[1])
	var gold := int(logic.get_meta("tianqi_generic_gold", 0))
	if gold > 0:
		logic.state.gain_gold(gold)
		logic.set_meta("tianqi_generic_gold", 0)
	return gold


# ---- 角色进阶石／命座石保底、副本首领附加（T830-C5，方案 v1.0 第 4.2 节） ----

## 道具号 → 哪个角色用、满几阶、平均几场一颗、最多几场必出；都不吃全队掉率和难度
const STONES := {
	2903: {"actor": 168, "max": 3, "one_in": 30, "cap": 75},   # 黑龙进阶石（米拉，深渊胜利）
	2894: {"actor": 107, "max": 6, "one_in": 35, "cap": 88},   # 岩晶命座石（公共事件 1439）
	2895: {"actor": 120, "max": 6, "one_in": 35, "cap": 88},   # 冰晶命座石（公共事件 1439）
	2935: {"actor": 171, "max": 1, "one_in": 50, "cap": 125},  # 甚尔进阶石
	2937: {"actor": 172, "max": 3, "one_in": 50, "cap": 125},  # 咒王进阶石（宿傩）
	2944: {"actor": 175, "max": 5, "one_in": 50, "cap": 125},  # 谷种金缮石（谷雨）
}
const BOSS_EVENT := 1439
const BOSS_TICKET := 1639
const BOSS_TICKET_BASE := 8  # 原事件每次必给的张数，按难度换成下面的数；事件里别的加发不动
const BOSS_TICKETS := {"xunchang": 6, "jianxian": 8, "jiusi": 10, "lianyu": 12, "zhengdao": 15}
const VAR_SWORD_ROLL := 1463  # 天顶剑·封印那一段掷的变量
## 命座石那两段掷的变量 → 道具
const STONE_ROLL_VARS := {1465: 2895, 1459: 2894}
## 换进事件里的脚本行：XTianqiDrop.stone(道具,变量)，由 MVScript 交给 stone_script
const STONE_JS := "XTianqiDrop.stone("


static func stone_on(s = null) -> bool:
	return STONE_PITY_V10 and REDESIGN_V10 and on(s)


static func boss_extra_on(s = null) -> bool:
	return BOSS_EXTRA_V10 and REDESIGN_V10 and on(s)


## 这一次算不算保底：角色在队、还差进阶、背包里没拿够才算。不算的照原来的规矩（该独立掷的独立掷、该不掷的不掷），计数不动
static func stone_counts(s: XState, id: int) -> bool:
	if not stone_on(s) or not STONES.has(id):
		return false
	var row: Dictionary = STONES[id]
	return s.party.has(int(row.actor)) and s.item_count(id) < int(row.max) - XAdvance.rank(s, int(row.actor))


## 已经连着几次没出（只看，不建账）
static func stone_fails(s: XState, id: int) -> int:
	var acct = XTianqiSave.peek(s, "drop")
	var book = acct.get("stone_pity") if acct is Dictionary else null
	var row = book.get(str(id)) if book is Dictionary else null
	return int(row[0]) if row is Array and row.size() >= 2 else 0


## 连着没出 fails 次后，这一次的几率；第 cap 次必出
static func stone_chance(id: int, fails: int) -> float:
	var row: Dictionary = STONES[id]
	return 1.0 if fails + 1 >= int(row.cap) else signature_chance(1.0 / float(row.one_in), fails, true)


## 掷一次并记账（调用前先问 stone_counts）。同招牌掉落：由存档种子和次数算出，读档重来结果一样，不取别处的随机数
static func roll_stone(s: XState, id: int) -> bool:
	if not stone_on(s) or not STONES.has(id):
		return false
	var d := store(s)
	if not d.get("stone_pity") is Dictionary:
		d["stone_pity"] = {}  # 旧档没有这一项：从 0 数起
	var row = d.stone_pity.get(str(id))
	var fails := int(row[0]) if row is Array and row.size() >= 2 else 0
	var total := int(row[1]) if row is Array and row.size() >= 2 else 0
	var hit := XTianqiRandom.drop_hash(int(d.get("seed", 0)), "stone:%d" % id, total) < stone_chance(id, fails)
	d.stone_pity[str(id)] = [0 if hit else fails + 1, total + 1]
	return hit


## 公共事件 1439 在启封档跑哪份指令（MVEventCore 117）。不改原数据，每次给一份改过的副本：
## 必给的抽奖券按难度换数；天顶剑·封印整段拿掉；命座石「掷 1～35」换成 STONE_JS（外层「没拿满 6 颗」的条件照旧）
static func boss_event_list(s: XState, ce_id: int, list: Array) -> Array:
	if ce_id != BOSS_EVENT or not (boss_extra_on(s) or stone_on(s)):
		return list
	var out := []
	var skip_indent := -1
	for c in list:
		var code := int(c.code)
		var p: Array = c.parameters
		if skip_indent >= 0:
			if code == 412 and int(c.indent) == skip_indent:
				skip_indent = -1
			continue
		if boss_extra_on(s):
			if code == 122 and int(p[0]) == VAR_SWORD_ROLL:
				skip_indent = int(c.indent)
				continue
			if code == 126 and int(p[0]) == BOSS_TICKET and int(p[1]) == 0 and int(p[2]) == 0 and int(p[3]) == BOSS_TICKET_BASE:
				out.append({"code": code, "indent": c.indent, "parameters": [p[0], p[1], p[2],
					int(BOSS_TICKETS.get(str(s.flags.tianqi.get("difficulty", "")), BOSS_TICKET_BASE))]})
				continue
		if stone_on(s) and code == 122 and STONE_ROLL_VARS.has(int(p[0])) and int(p[3]) == 2:
			var id := int(STONE_ROLL_VARS[int(p[0])])
			if stone_counts(s, id):  # 角色不在队、已拿够：留着原来的 1/35
				out.append({"code": 355, "indent": c.indent, "parameters": ["%s%d,%d);" % [STONE_JS, id, int(p[0])]]})
				continue
		out.append(c)
	return out


## STONE_JS 那一行：掷中把变量置 1（后面原指令照常给石头、记颗数、弹提示），没中置 0
static func stone_script(s: XState, js: String) -> void:
	var a := js.trim_prefix(STONE_JS).trim_suffix(";").trim_suffix(")").split(",")
	if a.size() == 2:
		s.set_variable(int(a[1]), 1 if roll_stone(s, int(a[0])) else 0)
