class_name XTianqiLedger
extends RefCounted
## 【cc·天启篇·未经审查】伤害加成总账·期一「总账入口（不改数）」（设计仓《天启篇_伤害加成总账_v0.4》第八节期一细则）。只对天启篇存档生效，原版档不进这里。
## 表：modes/xiyou/tianqi_data/damage_ledger.json（只读）。每个「乘」一行，三种状态：
##   pooled 已归池（出现就失败）／exempt 豁免（写到期 expires，到期那一期起出现就失败）／allowed 永久允许（不判）／never 天启篇不会出现（期四 T083，出现就失败）。
## 守卫（GUARD）：天启篇里我方出手的每一下伤害，把落在单独相乘字段上的操作（钩子帧、技能专属被动起点、种族乘数、原版独立乘区）
##   按「来源」认一遍；来源没登记、字段不在这一行、已归池或豁免到期 → push_error（并行测试把 ERROR 行判失败）并记进 violations。
##   只记、不改数：伤害照算。来源由 XActorDamageHooks.capture 分段打标签（tags 跟 ops 一一对应），别的注册表模块按模块号认。
## 来源分桶（BUCKETS）：被动缓存（XActor._refresh_passive_now）并排多存一份 bySource，按秘籍格、符文之语、宝珠、原版装备、种族、成长装备、
##   天启篇、角色自带、状态分；原合计字段不动、西游档不建这份。
## 五池明细（DETAIL）：伤害详情（breakdown.row.pools）多一份五池和单独相乘残余，只加明细。
## 开关都默认开；全关＝回到 main（数值本来就不变）。
## 期二「归池清场」（第五节第 1 条全表，D16＝乙）：表的 phase＝2，期一「豁免·期二到期」的七行改成已归池，每样一个回退开关（POOL_* 等，见下）；
##   另加套装确认阶段乘、万灵增元丹被动、暴击敏捷挪 combat_rules；确认阶段运行期守卫 audit_confirm（期一核查 P2）。

const PATH := "res://modes/xiyou/tianqi_data/damage_ledger.json"
## 单独相乘的口子（第三节第 1 条）：落在这些字段上的操作就算「乘」，不论 add／mul／set
const MUL_FIELDS := ["skillMultiplier", "elementMultiplier", "finalMultiplier", "settlementMultiplier",
	"physicalDamageMultiplier", "magicalDamageMultiplier", "growthMultiplier"]
## 注册表模块号 → 总账来源（actor-modules 按 tags 逐条认）
const MODULE_SOURCE := {"orb-sets": "orb_resonance", "race-blessings": "race", "cat-sword": "module.cat", "alienation": "alienation"}

static var GUARD := true
static var BUCKETS := true
static var DETAIL := true
## 测试用：不 push_error，只记（专项故意造违规时用）
static var QUIET := false

# ---- 期二「归池清场」（设计稿第五节第 1 条全表；D16＝乙，qiyin_gear.json 的数一个不改）----
## 每样一个回退开关，默认开；关掉＝这一样回到期一的单独相乘（守卫把那一行当作「回退中」，不报）。只对天启篇存档生效。
static var POOL_QIYIN := true        # 七印条件增伤 ×(1＋x) → 各自 ＋x 进池（群体、天平进①，元素进②，其余进③；末段 ×2 → ＋100% 进③）
static var POOL_ORB := true          # 宝珠共鸣 finalMultiplier ×(1＋g) → ＋g 进③
static var POOL_RACE := true         # 种族祝福 finalMultiplier／物理魔法伤害乘数 ×(1＋q) → ＋q 进③（魔族爆伤本来就进④）
static var POOL_ENEMY_RACE := true   # 对某族敌人增伤 <EnemyRaceBo> 种族乘数 → 进③
static var NO_SELF_RATE := true      # 原版独立乘区 <SelfPhysRate>／<SelfElemRate> 天启篇不读
static var POOL_SUIT := true         # 原版套装给的状态在确认阶段的「结果 ×k」（铁头娃II ×2）→ ＋(k−1) 进③
static var POOL_AFFIX_SKILL := true  # 词条技能伤 skillMultiplier 加项 → normalAdd（①）
static var POOL_SKILL_PASS := true   # 技能专属被动 skillPass.rate（skillMultiplier 起点）→ normalAdd（①）
static var NO_PILL_PASSIVES := true  # 万灵增元丹类被动 5974～5977 的开战状态天启篇不挂
static var COMBAT_RULES := true      # 暴击 ＋50%、战斗中敏捷 ×0.8 改读档位表全局规则 balance_table.combat_rules（数不变）

# ---- 期三「丹药下架」（设计稿第五节第 3 条）----
## 天启篇里这些丹药不上架、「使用」不可用并提示；背包里已有的不删、不收回。
## 已吃下去的：淬元丹计数天启篇不读（XPercentPills.param）；万灵增元丹类学到的被动 5974～5977 期二已不生效（NO_PILL_PASSIVES）；
## 一品到四品、养神丹、破厄丹加进永久加值合计（mv_param_plus），分不出来源、照算（只影响本地测试档）。
static var NO_PILLS := true
const PILL_RANGES := [[1497, 1500], [1685, 1700], [1702, 1717], [1726, 1728], [2882, 2887]]
const PILL_NOTICE := "天启篇已下架"


static func is_pill_item(id: int) -> bool:
	for r in PILL_RANGES:
		if id >= int(r[0]) and id <= int(r[1]):
			return true
	return false


## 这件物品在天启篇是不是已下架的丹药（开关开、天启篇存档）
static func pill_delisted(id: int) -> bool:
	return NO_PILLS and is_pill_item(id) and active()


## 淬元丹已吃的计数天启篇不读
static func pill_counts_ignored() -> bool:
	return NO_PILLS and active()


## 商店进货行 [类型 0物品/1武器/2防具, ID, …]：天启篇滤掉下架丹药
static func filter_pill_goods(rows: Array) -> Array:
	if not NO_PILLS or not active():
		return rows
	return rows.filter(func(g): return not (int(g[0]) == 0 and is_pill_item(int(g[1]))))


## 万灵增元丹类：物品 1497～1500 学到的被动（全属性 ×120%、结算伤害 ×120%／×150%、降敌暴击闪避），天启篇不生效
const PILL_PASSIVES := [5974, 5975, 5976, 5977]

static var _data: Dictionary = {}
static var _rows: Dictionary = {}
static var _load_failed := false
static var violations: Array = []
static var _reported := {}


static func data() -> Dictionary:
	if _data.is_empty():
		if _load_failed or XDataFile.missing(PATH):
			return {}
		var f := FileAccess.open(PATH, FileAccess.READ)
		var parsed = JSON.parse_string(f.get_as_text()) if f != null else null
		if not parsed is Dictionary:
			_load_failed = true
			push_error("XTianqiLedger: 读不到或解析不了 " + PATH)
			return {}
		_data = parsed
		_rows = {}
		for r in _data.get("rows", []):
			_rows[str(r.id)] = r
	return _data


static func reload_table() -> void:
	_data = {}
	_rows = {}
	_confirm_ids = {}
	_confirm_card = {}
	_confirm_never = {}
	_confirm_pool = {}
	_confirm_reduce = {}
	_confirm_program = {}
	_live_table = {}  # T185 核查 P3-2：换表（专项改 data、reload）后 live 归池表要跟着重读
	_load_failed = false


static func phase() -> int:
	return int(data().get("phase", 1))


static func row(source: String) -> Dictionary:
	data()
	var r = _rows.get(source)
	return r if r is Dictionary else {}


static func active() -> bool:
	return XTianqi.active(XState.current)


static func auditing(a = null) -> bool:
	return GUARD and (a == null or a is XActor) and active() and not data().is_empty()


static func bucketing() -> bool:
	return BUCKETS and active() and not data().is_empty()


static func detail_on() -> bool:
	return DETAIL and active()


## 归池开关名 → 当前值（damage_ledger.json 的行用 "switch" 指过来；关着的行守卫当回退中、不报）
static func switch_on(name: String) -> bool:
	match name:
		"POOL_QIYIN": return POOL_QIYIN
		"POOL_ORB": return POOL_ORB
		"POOL_RACE": return POOL_RACE
		"POOL_ENEMY_RACE": return POOL_ENEMY_RACE
		"NO_SELF_RATE": return NO_SELF_RATE
		"POOL_SUIT": return POOL_SUIT
		"POOL_AFFIX_SKILL": return POOL_AFFIX_SKILL
		"POOL_SKILL_PASS": return POOL_SKILL_PASS
		"NO_PILL_PASSIVES": return NO_PILL_PASSIVES
		"COMBAT_RULES": return COMBAT_RULES
		"NO_PILLS": return NO_PILLS
		"CAP_NINE": return CAP_NINE
		"SECRET_CAP": return SECRET_CAP
		"SPLIT_CAPS": return SPLIT_CAPS
		"REBUILD_SOURCES": return REBUILD_SOURCES
		"ELEM_RESIST_CAP": return ELEM_RESIST_CAP
		"NO_ENEMY_FLAT_MIT": return NO_ENEMY_FLAT_MIT
		"TURN_BUDGET": return TURN_BUDGET
		# 期四（T083）：16 个旧模块行归池＝卡开着时 MODULE_CAP_ALL 把增伤拦掉；卡或收口关着就是回退中
		"MODULE_CAP": return XTianqiSkills.MODULE_CAP and XTianqiSkills.MODULE_CAP_ALL and XTianqiSkills.cards_on()
		# 期四（T083）：state_confirm_class.never 各条「不会出现」靠的开关，关着＝回到会出现
		"POOL_LIVE": return POOL_LIVE or XTianqiBase.PHASE4  # T185／T187：live 增伤归池或停用（产品默认关，期四总开关开着就开，同角色卡）
		"POOL_LIVE_PROBE": return POOL_LIVE_PROBE  # T205：程序类增伤按探针运行期归池（pool 表带 probe 的那几条）
		"CARDS": return XTianqiSkills.cards_flag()  # T187：卡已删掉挂状态的标签（技能卡、装备卡）
		"GEAR_SLOTS": return XTianqiGear.ENABLED  # T187：来源是删除栏位的装备（O-266）
		"NO_HONGHUANG": return XTianqiTrim.NO_HONGHUANG  # T187（D203②）：来源是洪荒（O-410）
		"TRUMPET": return XTianqiTrumpet.ENABLED  # T187：来源技能号被天启篇号卷改写（2709／2711）
		"NO_SOURCE": return true  # T187 R1：工程里找不到任何挂它的路径（1454、1669、1766、1722），没有回退
		"NO_DIFF_PASSIVE": return XTianqiNoDiffPassive.ENABLED
		"UNIFIED_LEGACY": return XTianqi.UNIFIED_LEGACY
		"UNCAP_ACTIONS": return UNCAP_ACTIONS
	return true


## 这一样现在归不归池：开关开、天启篇存档（读不到总账表也照归：归池是数值口径，不靠守卫）
static func pool_on(name: String) -> bool:
	return switch_on(name) and active()


## 期二要关的全部开关（基准对照 --ledger=off、专项回退用）
static func set_all_p2(on: bool) -> void:
	POOL_QIYIN = on
	POOL_ORB = on
	POOL_RACE = on
	POOL_ENEMY_RACE = on
	NO_SELF_RATE = on
	POOL_SUIT = on
	POOL_AFFIX_SKILL = on
	POOL_SKILL_PASS = on
	NO_PILL_PASSIVES = on
	COMBAT_RULES = on


## 原版套装给的状态（XEquipSuits.ids "states"）里，确认阶段的「结果 ×k」（op mul、k>1，如铁头娃II 713 ×2）：
## 天启篇我方打敌人时改成 ＋(k−1) 进③（damage._calculate 加 finalAdd），确认阶段那一步对敌人的伤害不再乘（suit_confirm_rows 加 skipTypes）。
## 治疗、打自己人照旧乘（skipTypes 只在目标是敌人、伤害类型 1/2/5/6 时跳过）。返回 [[状态号, 效果], ...]
const SUIT_SKIP_TYPES := [1, 2, 5, 6]
const SUIT_POOLED := "_ledgerSuitPooled"

static func suit_confirm_effects(a) -> Array:
	var out := []
	if not a is XActor or not pool_on("POOL_SUIT"):
		return out
	for sid in XEquipSuits.ids(a, "states"):  # 套装状态不进 state_ids，只在 states() 里（XActor._actor_states_memo）
		for e in XDB.rec("States", int(sid)).get("effects", []):
			if e is Dictionary and str(e.get("phase", "")) == "confirm" and str(e.get("op", "")) == "mul" and float(e.get("k", 1.0)) > 1.0:
				out.append([int(sid), e])
	return out


## damage._calculate：这一下（我方打敌人、伤害类型 dmg_type）套装确认阶段乘改进③的量
static func suit_confirm_add(a, b, dmg_type := 1) -> float:
	if not b is XEnemy or not dmg_type in SUIT_SKIP_TYPES:
		return 0.0
	var add := 0.0
	for pair in suit_confirm_effects(a):
		var e: Dictionary = pair[1]
		if bool(e.get("hpOnly", false)) and not dmg_type in [1, 5]:
			continue
		add += float(e.k) - 1.0
	return add


## XStateEffects.run("confirm")：把这些状态的那一步换成带 skipTypes 的副本（对敌人的伤害不乘，已进③）
static func suit_confirm_rows(holder, rows: Array) -> Array:
	var pairs := suit_confirm_effects(holder)
	if pairs.is_empty():
		return rows
	var ids := {}
	for pair in pairs:
		ids[int(pair[0])] = true
	var out := []
	for st in rows:
		if not ids.has(int(st.get("id", 0))):
			out.append(st)
			continue
		var copy: Dictionary = st.duplicate()
		var effects := []
		for e in st.get("effects", []):
			if e is Dictionary and str(e.get("phase", "")) == "confirm" and str(e.get("op", "")) == "mul" and float(e.get("k", 1.0)) > 1.0:
				var e2: Dictionary = e.duplicate()
				e2.skipTypes = SUIT_SKIP_TYPES
				e2[SUIT_POOLED] = true  # audit_confirm 只认这个标记放行（期三收紧 T004 P3-1：原来凡带 skipTypes 的都放行）
				effects.append(e2)
			else:
				effects.append(e)
		copy.effects = effects
		out.append(copy)
	return out


# ---- 期四 live 状态归池或停用（T185 样板 → T187 铺开；damage_ledger.json state_confirm_class.pool，基础数值重构 v0.3 第七节第 7 条，D203）----
## POOL_LIVE 开着时，天启篇我方打敌人（伤害类型 1/2/5/6），pool 表里的状态确认阶段「结果 ×k」那一步对敌人的伤害不再乘：
##   pool 归池 → 改成 ＋add% 进③（add 是整数百分数＝k−1）。cap＝nine（装备来的）算进九线③合计封 ＋35%；
##     cap＝secret（秘籍格的书 book 教的）同一本书的几个状态先合并封 ＋8%，再交给 apply_nine_cap 和这本书上别的③增伤合并封顶、
##     并进秘籍格排序（T185 核查 P3-1：不各吃 ＋8%）；cap＝none（角色桶、机制）不封。
##   stop 停用 → 只是不乘，不进池。
## 认的效果：mul（k>1），或只有加成段的 value_steps（暴击专属段的 k 是 0）。治疗、打自己人照旧乘（同套装那一步）。
## T200：程序写法、但确认阶段其实是固定 ×k 的（38 缝合），表里带 as＝换写后的效果列表：归池时这个状态确认阶段那几条整个换成 as
##   （as 里的 mul 照上面带 skipTypes；不改 value 的程序原样执行，只打放行标记）。
## 产品默认关，期四总开关（XTianqiBase.PHASE4）开着就开；关着＝原版现状，守卫当回退中不报。
static var POOL_LIVE := false
## T205（O-598）：程序类增伤（倍率跟变量、血量比、状态数、存活人数、暴击走）pool 表带 probe：
##   出手时用这一击的上下文、探针值空跑一遍那一步（不执行），得出这一下的 k，max(k−1, 0) 进③；确认阶段那一步打敌人只留缩小那部分
##   （XStateEffects._keep_down，2583 目标血量比小时 <1 照乘）。暴击专属段（1522、2556）表里带 crit：非暴击段 add 进③、暴击段 crit 进④。
##   1666 半步真仙按 as 换写成固定 ③＋100%。这 8 条都挂这个开关，关＝回到确认阶段照乘（守卫当回退中不报）。要 POOL_LIVE 也开着。
static var POOL_LIVE_PROBE := true
const LIVE_POOLED := "_ledgerLivePooled"
const PROBE_VALUE := 1000000.0
static var _live_table := {}

static func live_table() -> Dictionary:
	if _live_table.is_empty():
		for e in data().get("state_confirm_class", {}).get("pool", []):
			_live_table[int(e.id)] = e
		if _live_table.is_empty():
			_live_table[-1] = {}  # 占位：表里没有，别每次都重读
	return _live_table


## value_steps 能当固定 ×k 的：每组只有「加」段，暴击专属段的 k 都是 0
static func _plain_steps(e: Dictionary) -> bool:
	for g in e.get("groups", []):
		for step in g.get("steps", []):
			if str(step.get("kind", "")) != "add" or (bool(step.get("criticalOnly", false)) and float(step.get("k", 0.0)) != 0.0):
				return false
	return true


static func _live_effect(e, row := {}) -> bool:
	if not e is Dictionary or str(e.get("phase", "")) != "confirm":
		return false
	if bool(row.get("probe", false)):  # T205：倍率按探针算，程序、查询都认
		return str(e.get("op", "")) in ["value_program", "value_query"]
	if row.has("crit"):  # T205：带暴击专属段的 value_steps（1522、2556），非暴击段 add 进③、暴击段 crit 进④
		return str(e.get("op", "")) == "value_steps"
	match str(e.get("op", "")):
		"mul":
			return float(e.get("k", 1.0)) > 1.0
		"value_steps":
			return _plain_steps(e)
	return false


## 这一下 hpOnly 认不认（mul 在效果上，value_steps 在组上）
static func _live_hp_ok(e: Dictionary, dmg_type: int) -> bool:
	if dmg_type in [1, 5]:
		return true
	if bool(e.get("hpOnly", false)):
		return false
	return not (e.get("groups", []) as Array).any(func(g): return bool(g.get("hpOnly", false)))


## 这个角色身上生效的表内状态 [[状态号, 条目, 效果], ...]（开关关、不在天启篇恒空）
static func live_pool_effects(a) -> Array:
	var out := []
	if not a is XActor or not pool_on("POOL_LIVE"):
		return out
	for st in a.states():
		var row := _live_row(st)
		if row.is_empty():
			continue
		for e in _live_source_effects(st, row):
			if _live_effect(e, row):
				out.append([int(st.get("id", 0)), row, e])
	return out


## 这个状态在 pool 表里、开关开着、身上这条确实有要认的效果：返回表里那一行，否则 {}
static func _live_row(st) -> Dictionary:
	if not st is Dictionary:
		return {}
	var sid := int(st.get("id", 0))
	var tab := live_table()
	if sid <= 0 or not tab.has(sid) or not switch_on(str(tab[sid].get("switch", ""))):
		return {}
	var row: Dictionary = tab[sid]
	return row if _live_source_effects(st, row).any(func(e): return _live_effect(e, row)) else {}


## T200：表里带 as 的状态（且身上这条确实有确认阶段效果）认 as；其余认状态自己的 effects
static func _live_source_effects(st: Dictionary, row: Dictionary) -> Array:
	if row.has("as") and (st.get("effects", []) as Array).any(func(e): return e is Dictionary and str(e.get("phase", "")) == "confirm"):
		return row.as
	return st.get("effects", [])


## damage._calculate：这一下（我方打敌人、伤害类型 dmg_type）表内状态进③的量：
## {add 进 finalAdd 的总量（秘籍格已按本合并封到 ＋8%）, nine 算进九线合计封顶的那部分, books {"#书号": 这本书进③的量}（交给 apply_nine_cap 和书上别的增伤合并封顶、排秘籍格）}
## item、critical、vars：probe 条目（T205）空跑那一步要用这一击的上下文；不给 item 时 probe 条目恒 ＋0
static func live_confirm_add(a, b, dmg_type := 1, item := {}, critical := false, vars = null) -> Dictionary:
	var out := {"add": 0.0, "nine": 0.0, "books": {}, "crit": 0.0}
	if not b is XEnemy or not dmg_type in SUIT_SKIP_TYPES:
		return out
	var per := XTianqiBase.secret_slot(nine_cap("secret_slot"))
	var raw_books := {}
	for trip in live_pool_effects(a):
		var row: Dictionary = trip[1]
		var e: Dictionary = trip[2]
		if str(row.get("action", "")) != "pool" or not _live_hp_ok(e, dmg_type):
			continue
		var cap_kind := str(row.get("cap", ""))
		if cap_kind == "secret" and XTianqiSecrets.on():
			var bid := int(row.get("book", trip[0]))
			if XTianqiSecrets.is_sealed(a, bid):
				continue
			if not XTianqiSecrets.occupies_slot(bid):
				cap_kind = "none"
		var x := maxf(0.0, _probe_k(a, b, int(trip[0]), e, item, critical, vars) - 1.0) if bool(row.get("probe", false)) else float(int(row.get("add", 0))) / 100.0
		out.crit += float(int(row.get("crit", 0))) / 100.0  # T205（协调定 B）：暴击专属段进④（frame.criticalAdd，只在暴击时生效）
		match cap_kind:
			"secret":
				var key := "#%d" % int(row.get("book", trip[0]))
				raw_books[key] = float(raw_books.get(key, 0.0)) + x
				continue
			"nine":
				out.nine += x
		out.add += x
	for key in raw_books:
		var x := minf(float(raw_books[key]), per)
		out.books[key] = x
		out.add += x
	return out


## T205：probe 条目这一下的倍率——用这一击的上下文、探针值空跑那一步（execute 假：不改变量、不扣血、不删状态）
static func _probe_k(a, b, sid: int, e: Dictionary, item: Dictionary, critical: bool, vars) -> float:
	if item.is_empty():
		return 1.0
	var ctx := {"attacker": a, "defender": b, "item": item, "critical": critical, "execute": false, "value": PROBE_VALUE}
	if vars is Array and not vars.is_empty():
		ctx.variables = vars
	if not (XStateEffects.battle_units.get("actors", []) as Array).is_empty():
		ctx.party_members = XStateEffects.battle_units.actors  # 同 battle_logic 出手时给确认阶段的 party_members（孤世独行 1834 数活着的人）
	return XStateEffects.run_one("confirm", a, {"id": sid, "effects": [e]}, ctx) / PROBE_VALUE


## XStateEffects.run("confirm")：表内状态那一步换成带 skipTypes 的副本（对敌人的伤害不乘；pool 的已进③，stop 的就没了）
## T346：认这次要跑的 rows（行动内确认阶段列表，XBattler.effect_states），不认实时 states()——列表一次行动只建一次，
##   1666 这类打完一下就自删的，第 2 段起身上没了、列表里还在：原来认不出就不换写，原版程序照跑（1666 另扣一次血＝二次扣血，
##   守卫报 confirm#1666）；现在照样换写（打敌人不乘、不另扣），③ 仍按实时身上的算（live_confirm_add），所以只吃第一下。
##   回退：LIVE_ROWS_SNAPSHOT = false（照原来认实时身上的）。
static var LIVE_ROWS_SNAPSHOT := true

static func live_confirm_rows(holder, rows: Array) -> Array:
	var ids := {}
	if not LIVE_ROWS_SNAPSHOT:
		for trip in live_pool_effects(holder):
			ids[int(trip[0])] = trip[1]
	elif holder is XActor and pool_on("POOL_LIVE"):
		for st in rows:
			var r := _live_row(st)
			if not r.is_empty():
				ids[int(st.get("id", 0))] = r
	if ids.is_empty():
		return rows
	var out := []
	for st in rows:
		if not ids.has(int(st.get("id", 0))):
			out.append(st)
			continue
		var copy: Dictionary = st.duplicate()
		var effects := []
		var src: Array = st.get("effects", [])
		var row: Dictionary = ids[int(st.get("id", 0))]
		if row.has("as"):  # T200：确认阶段那几条换成 as（不改 value 的程序也打放行标记）
			src = src.filter(func(e): return not (e is Dictionary and str(e.get("phase", "")) == "confirm"))
			for e in row.as:
				var e3: Dictionary = (e as Dictionary).duplicate(true)
				if not _live_effect(e3):
					e3[LIVE_POOLED] = true
					XStateEffects.fix_self_remove(e3, int(st.get("id", 0)))  # T205 R1：1666 原版删的是被打的人，按 FIX_HALFSTEP_1666 改删持有者
				src.append(e3)
		for e in src:
			if _live_effect(e, row):
				var e2: Dictionary = e.duplicate(true)
				if str(e2.op) == "value_steps":
					for g in e2.groups:
						g.skipTypes = SUIT_SKIP_TYPES  # value_steps 按组判 _active
				else:
					e2.skipTypes = SUIT_SKIP_TYPES
				e2[LIVE_POOLED] = true  # audit_confirm 认这个标记放行
				effects.append(e2)
			else:
				effects.append(e)
		copy.effects = effects
		out.append(copy)
	return out


## 天启篇里不挂开战状态的被动（XActor.battle_start_state_tags 跳过）
static func skips_passive(skill_id: int) -> bool:
	return PILL_PASSIVES.has(skill_id) and pool_on("NO_PILL_PASSIVES")


## 一个操作是不是「乘」：落在单独相乘字段上、且不是恒等（mul/set 1、add 0）
static func is_mul(op: Dictionary) -> bool:
	var f := str(op.get("field", ""))
	if not MUL_FIELDS.has(f):
		return false
	var kind := str(op.get("op", ""))
	var v := float(op.get("value", 1.0 if kind != "add" else 0.0))
	return not (v == 0.0 if kind == "add" else v == 1.0)


## 这一条乘是不是增伤（乘或设 >1、加 >0）；pooled_scope＝boost 的行只判这种
static func _boost_op(op: Dictionary) -> bool:
	var v := float(op.get("value", 0.0))
	return v > 0.0 if str(op.get("op", "")) == "add" else v > 1.0


## 来源 source 在字段 field 上乘一次合不合规：返回 "" 合规，否则是原因
static func check(source: String, field: String) -> String:
	var r := row(source)
	if r.is_empty():
		return "unregistered"
	if not (r.get("fields", []) as Array).has(field):
		return "field_not_registered"
	if r.has("switch") and not switch_on(str(r.switch)):
		return ""  # 期二归池的回退开关关着：这一样回到单独相乘，是有意回退，不报
	match str(r.get("status", "")):
		"allowed":
			return ""
		"exempt":
			return "" if phase() < int(r.get("expires", 0)) else "exempt_expired"
		"pooled":
			return "pooled"
		"never":  # 期四（T083）：天启篇里不会出现，出现就失败
			return "never"
	return "bad_status"


static func _flag(source: String, field: String, reason: String, ctx: Dictionary) -> void:
	var v := {"source": source, "field": field, "reason": reason}
	v.merge(ctx)
	violations.append(v)
	var key := source + "|" + field + "|" + reason
	if not QUIET and not _reported.has(key):
		_reported[key] = true
		push_error("伤害加成总账：天启篇出现没登记的乘区 %s.%s（%s，技能 %s）——登记进 tianqi_data/damage_ledger.json 或归池" % [source, field, reason, str(ctx.get("skill", ""))])


## 守卫本体：damage._calculate 在钩子之后调用。trace＝注册表 dispatch 的 trace；facts 里 actorModules.tags 跟 ops 一一对应。
## extras：{skill_pass, race, independent}（不走钩子的三处，值是这一下的倍率）
static func audit(item: Dictionary, a, trace: Array, facts: Dictionary, extras: Dictionary) -> Array:
	var found := []
	if not auditing(a):
		return found
	var ctx := {"skill": int(item.get("id", 0)), "actor": int(a.actor_id) if a is XActor else 0}
	for t in trace:
		var mod := str(t.get("module", ""))
		var ops: Array = t.get("ops", [])
		var tags: Array = facts.get("actorModules", {}).get("tags", []) if mod == "actor-modules" else []
		for i in ops.size():
			var op = ops[i]
			if not op is Dictionary or not is_mul(op):
				continue
			var source: String = str(tags[i]) if i < tags.size() else str(MODULE_SOURCE.get(mod, "module:" + mod))
			var why := check(source, str(op.field))
			if why == "pooled" and str(row(source).get("pooled_scope", "")) == "boost" and not _boost_op(op):
				why = ""  # 期四（T083）：旧模块行归池只管增伤；收口之后留下的缩小（拆段、扩散比例）是机制、不是加成
			found.append({"source": source, "field": str(op.field), "op": str(op.op), "value": float(op.get("value", 0.0)), "ok": why == ""})
			if why != "":
				_flag(source, str(op.field), why, ctx)
	for pair in [["skill_pass", "skillMultiplier"], ["race", "race"], ["independent", "independent"], ["suit", "suitMultiplier"]]:
		var v := float(extras.get(pair[0], 1.0))
		if v == 1.0:
			continue
		var source: String = {"skill_pass": "skill_pass", "race": "enemy_race_bonus", "independent": "self_rate", "suit": "suit_template"}[pair[0]]
		var why := check(source, pair[1])
		found.append({"source": source, "field": pair[1], "op": "mul", "value": v, "ok": why == ""})
		if why != "":
			_flag(source, pair[1], why, ctx)
	return found


## 原版状态确认阶段乘：只认登记的那批状态号（state_confirm_ids）
static var _confirm_ids := {}

static func state_confirm_registered(state_id: int) -> bool:
	if _confirm_ids.is_empty():
		for id in data().get("state_confirm_ids", []):
			_confirm_ids[int(id)] = true
	return _confirm_ids.has(state_id)


## 期四（T083，T187 铺开）：191 个状态的分类（damage_ledger.json state_confirm_class）→ 走哪一行：
## card 卡改写过 → state_confirm_card（允许）；never 天启篇不会出现 → state_confirm_never（出现就失败，各条带回退开关）；
## pool 归池或停用 → state_confirm_pool（归池，开关 POOL_LIVE）；reduce 缩小类 → state_confirm_reduce（允许）；
## program 程序类 → state_confirm_program（允许，T200）；其余（T200 起 live 已清零，只剩 POOL_SUIT 关着时的 713）→ state_confirm（豁免）。
## 表里没有 state_confirm_class（期四以前）一律走 state_confirm。
static var _confirm_card := {}
static var _confirm_never := {}
static var _confirm_pool := {}
static var _confirm_reduce := {}
static var _confirm_program := {}

static func confirm_source(state_id: int) -> String:
	if _confirm_card.is_empty() and _confirm_never.is_empty():
		var cls: Dictionary = data().get("state_confirm_class", {})
		for id in cls.get("card", {}).get("ids", []):
			_confirm_card[int(id)] = true
		for e in cls.get("never", []):
			_confirm_never[int(e.id)] = e
		for e in cls.get("pool", []):  # T187：归池或停用的增伤
			_confirm_pool[int(e.id)] = e
		for e in cls.get("reduce", []):  # T187：缩小类（机制）
			_confirm_reduce[int(e.id)] = true
		for e in cls.get("program", []):  # T200：程序类（不改伤害、附加扣血、倍率随运行期量变、暴击专属段）
			_confirm_program[int(e.id)] = true
		if _confirm_card.is_empty() and _confirm_never.is_empty():
			_confirm_card[-1] = true  # 占位：表里没有分类，别每次都重读
	if _confirm_card.has(state_id):
		return "state_confirm_card"
	if _confirm_never.has(state_id):
		return "state_confirm_never"
	if _confirm_pool.has(state_id):
		return "state_confirm_pool"
	if _confirm_reduce.has(state_id):
		return "state_confirm_reduce"
	if _confirm_program.has(state_id):
		return "state_confirm_program"
	return "state_confirm"


## 一个状态确认阶段效果的指纹（只取 phase＝confirm、op 不是 noop 的那几条，键排序后 md5 前 8 位）；
## damage_ledger.json 的 state_confirm_fp 存期一快照，专项比对：既有状态号的确认阶段效果改了也认得出（期一核查 P2）。
static func confirm_fingerprint(st: Dictionary) -> String:
	var effects := (st.get("effects", []) as Array).filter(func(e): return e is Dictionary and str(e.get("phase", "")) == "confirm" and str(e.get("op", "")) != "noop")
	return "" if effects.is_empty() else JSON.stringify(effects, "", true).md5_text().substr(0, 8)


## 确认阶段（XStateEffects.run "confirm"）的运行期守卫（期一核查 P2：原来只在专项里认状态号，不过 check，到期也不报）：
## 天启篇我方打敌人时，身上每个带确认阶段效果的状态逐个认来源——套装状态那一步已进③（套装行，只认 suit_confirm_rows 打的 SUIT_POOLED 标记；
##   原版数据自带 skipTypes 的确认阶段效果照样要过 check，期三收紧）；天启篇难度被动等价行不算；
## 其余按 state_confirm 那一行判（没登记的状态号＝unregistered，到期＝exempt_expired）。只记不改数。
const CONFIRM_SYNTH := "天启篇·难度被动等价"
## T185：只记不报的计数——audit_confirm 实际碰到的状态号 → 次数（期四长 climb 打出来，查静态扫描没找到来源的 41 个）
static var confirm_seen := {}

static func audit_confirm(holder, rows: Array, ctx: Dictionary) -> Array:
	var found := []
	if not auditing(holder) or not ctx.get("defender") is XEnemy:
		return found
	var ctxx := {"skill": int(ctx.get("item", {}).get("id", 0)), "actor": int(holder.actor_id)}
	for st in rows:
		if not st is Dictionary or str(st.get("name", "")) == CONFIRM_SYNTH:
			continue
		var effects := (st.get("effects", []) as Array).filter(func(e): return e is Dictionary and str(e.get("phase", "")) == "confirm" and str(e.get("op", "")) != "noop" and not bool(e.get(SUIT_POOLED, false)) and not bool(e.get(LIVE_POOLED, false)))
		if effects.is_empty():
			continue
		var sid := int(st.get("id", 0))
		confirm_seen[sid] = int(confirm_seen.get(sid, 0)) + 1
		var source := confirm_source(sid)
		var why := "" if state_confirm_registered(sid) else "unregistered"
		var entry: Dictionary = _confirm_never.get(sid, {}) if source == "state_confirm_never" else _confirm_pool.get(sid, {}) if source == "state_confirm_pool" else {}
		var rollback := not switch_on(str(entry.get("switch", "")))  # never 各条、pool 的 probe 条（T205）带自己的回退开关，关着＝回退中
		if why == "" and not rollback:  # rollback：这一条「不会出现」靠的开关关着＝回退中，不报
			why = check(source, "confirm")
		found.append({"source": source, "state": sid, "ok": why == ""})
		if why != "":
			var c := ctxx.duplicate()
			c.state = sid
			_flag(source, "confirm#%d" % sid, why, c)
	return found


# ---- MODULE_CAP 白名单 ----
## 卡开着时模块的增伤默认拦；白名单 [{module, skill, field}] 才放（skill 0＝该模块全部技能）
## 期四（T130）：总开关 XTianqiBase.PHASE4 开着时另读 phase4.module_whitelist（白名单初审的结果，暗装在新小节里；关着只读旧键、期初为空）
static func whitelisted(module: String, skill: int, field: String) -> bool:
	var lists: Array = [data().get("module_whitelist", [])]
	if XTianqiBase.on():
		lists.append(XTianqiBase.ledger_phase4().get("module_whitelist", []))
	for l in lists:
		for w in l:
			if str(w.get("module", "")) == module and str(w.get("field", "")) == field and (int(w.get("skill", 0)) == 0 or int(w.get("skill", 0)) == skill):
				return true
	return false


# ---- 来源分桶（第五节第 4 条（3）；T530 补系别法宝 fabao、强化 enhance 拆出单记）----
const BUCKET_NAMES := {"secret": "秘籍格（功法、通用被动书）", "runeword": "符文之语", "orb": "宝珠", "equip": "原版装备", "race": "种族",
	"hubris": "成长装备", "tianqi": "天启篇自己的", "actor": "角色自带、技能", "state": "状态", "suit": "原版套装", "zhenqi": "真气", "ally_state": "别人施加的状态（队友增益等）",
	"fabao": "系别法宝", "enhance": "强化（符石／晶石／神文）", "advance": "超越极限（共用进阶）",
	"crystal": "强化·晶石（每孔元素伤 +5%，T532 拆单记，额度仍随强化桶）", "rune": "强化·神文（每孔元素伤 +1%，T532 拆单记，额度仍随强化桶）"}


## T530（v0.16 六.3）：这件装备是不是系别法宝（4543～4552＋8101／8102），从 equip 桶拆出单记
static func is_element_fabao(o: Dictionary) -> bool:
	if str(o.get("kind", "")) != "armor":
		return false
	if int(o.get("_tq_efabao_v", 0)) > 0:
		return true
	var bid := int(o.get("base", o.get("id", 0)))
	return bid > 0 and XTianqiGear.element_fabao_ids().has(bid)


## 装备本体的基础桶（不含符文之语覆盖，用于老装备按来源重建后的残余归属）
static func _base_gear_bucket(o: Dictionary) -> String:
	if o.has("qiyin") or o.has("tq_reward"):
		return "tianqi"
	# T678：五件成长神器（心之钢、利维坦、狂妄、无我、「头顶」）都归成长装备桶。按天启篇（九线账本身只在天启篇记）生效，
	# 不看 XTianqiGear.ARTIFACT_CAP：关掉成长上限开关回退时，「头顶」照旧留在成长装备桶，不回到装备桶（回退边界）
	if XTianqiGear.is_growth_artifact(o):
		return "hubris"
	if is_element_fabao(o):
		return "fabao"
	return "equip"


## 一个特性对象（装备实例、技能、状态）归哪个桶
static func bucket_of(o: Dictionary, a = null) -> String:
	if o.has("kind") and str(o.kind) in ["weapon", "armor"]:
		# T473：原版装备／符文之语／成长装只是挂了天启词条（tianqi_affixes）或天启异化（alien.tq）时，
		# 词条本身走 XTianqiAffixBattle／XAlienBattle／XTianqiAlienAffix 独立通道，
		# 装备自带的原版 note／yep／traits 必须仍按本体归进 equip／runeword／hubris 受九线封顶与停用管束，
		# 只有纯天启篇底子装备（七印 qiyin、净印／遗物 tq_reward）才归 tianqi 桶。
		if o.has("qiyin") or o.has("tq_reward"):
			return "tianqi"
		if XTianqiGear.is_growth_artifact(o):  # 五件成长神器归成长装备桶，不受 ARTIFACT_CAP 控制（同 _base_gear_bucket）
			return "hubris"
		if not (o.get("runewords", []) as Array).is_empty() or str(o.get("runewordName", "")) != "":
			return "runeword"
		if is_element_fabao(o):
			return "fabao"
		return "equip"
	if a is XActor and o.has("id") and not o.has("stypeId") and not is_same(o, a.data()) and not is_same(o, a.class_data()):
		var oid := int(o.id)
		if XTianqiSuitFixed.ids(a, "states").has(oid):
			return "equip"  # 2E 单件套拆归固定词条／装备固有特效（T672，不再归 suit 桶）
		if XEquipSuits.ids(a, "states").has(oid):
			return "suit"  # 原版套装给的状态（期三九线封顶要分得出来）；角色、职业本体号可能和套装状态同号（赤狐 97 穿套装 55 给状态 97），先排掉（小A 核 P1）
	if a is XBattler and a.states().has(o):
		return "state"
	if o.has("stypeId"):
		var id := int(o.get("id", 0))
		if not XRace.skill_info(id).is_empty():
			return "race"
		if a is XActor and XTianqiSuitFixed.ids(a, "skills").has(id) and not (a as XActor).skill_ids.has(id):
			return "equip"  # 2E 单件套拆出技能归固定词条桶（T672），不漏进 actor 自带 30% 桶
		if XTianqiSecrets.on():
			return "secret" if XTianqiSecrets.occupies_slot(id) else "actor"
		if is_secret_skill(id, int(o.get("stypeId", 0))):
			return "secret"
		return "actor"
	return "actor"


## 秘籍格占格的技能（养成线 v0.3：功法、通用被动书、转换书都占格）：洪荒权能书，或者由物品「学会技能」（效果 43）教的
## 被动 4／其他 5／功法 6 类技能。不算：种族技能（种族桶）、天启篇号卷（另有 3／2／1 卷）、万灵增元丹被动（期二已不生效）、
## 没有书教的「其他」类（羁绊、套装这类角色自带的）。期三核查 P1：原来只认权能书和类型 5，真功法（6）、通用被动书（4）漏进角色桶、羁绊误占格。
static var _book_skills := {}
## 期三补（复核遗留）：超越极限 1240／1241／1242／1244 是进阶被动（XGojo、进阶给的），小药丸 CE645～648 开头 `var i = 1240` 只是要忘掉的旧被动，
## 被 `var kX = N` 那条规则顺带扫进来；诸葛孔明专属被动 2498 由伙伴号角招募事件（CE342）用「学会技能」给固定角色，_ce_skills 已按招募排掉。
const NOT_BOOK := [1240, 1241, 1242, 1244]

static func is_secret_skill(id: int, stype: int) -> bool:
	if PILL_PASSIVES.has(id) or XTianqiTrumpet.of_skill(id) != 0:
		return false  # 号卷占的是号卷格（3／2／1），不占秘籍格；号卷物品带 <CodexPower>，要先排掉
	if NOT_BOOK.has(id):
		return false  # 期三补：进阶被动「超越极限」，小药丸事件里只是忘掉的旧被动（见 NOT_BOOK）
	if XPowerBooks.is_power(id):
		return true
	if not stype in [4, 5, 6]:
		return false
	if _book_skills.is_empty():
		_book_skills[0] = true
		for it in XDB.table("Items"):
			if it is Dictionary:
				for e in it.get("effects", []):
					if int(e.get("code", 0)) == 43:
						_book_skills[int(e.get("dataId", 0))] = true
					elif int(e.get("code", 0)) == 44:
						_ce_skills(int(e.get("dataId", 0)))
	return _book_skills.has(id)


## 物品「公共事件」（效果 44）教的技能（复核 P2①：精通 5189～5308、谢幕 3680、莫等闲 3184、吾之剑道 3687、小药丸 5091～5098 这类）：
## 事件里的「增减技能·学会」（318）、脚本里写死的 learnSkill(N)，和精通系列脚本开头列的 var kX = N（穿心枪术精通★ 5214 只在这里出现）
static func _ce_skills(ce_id: int) -> void:
	var ces = XDB.table("CommonEvents")
	if not ces is Array or ce_id <= 0 or ce_id >= ces.size() or not ces[ce_id] is Dictionary:
		return
	var re_learn := RegEx.create_from_string("learnSkill\\((\\d+)\\)")
	var re_var := RegEx.create_from_string("var\\s+\\w+\\s*=\\s*(\\d+)\\s*;")
	# 期三补：伙伴号角的招募事件（同一事件里「增减队伍成员·加入」129 加的那个固定角色）用「学会技能」给的是角色专属被动，不是书
	var recruits := {}
	for c in ces[ce_id].get("list", []):
		var p0: Array = c.get("parameters", [])
		if int(c.get("code", 0)) == 129 and p0.size() > 1 and int(p0[1]) == 0:
			recruits[int(p0[0])] = true
	for c in ces[ce_id].get("list", []):
		var code := int(c.get("code", 0))
		var p: Array = c.get("parameters", [])
		if code == 318 and p.size() > 3 and int(p[2]) == 0:
			if int(p[0]) == 0 and recruits.has(int(p[1])):
				continue
			_book_skills[int(p[3])] = true
		elif code in [355, 655] and not p.is_empty():
			var line := str(p[0])
			for m in re_learn.search_all(line):
				_book_skills[int(m.get_string(1))] = true
			for m in re_var.search_all(line):
				var sid := int(m.get_string(1))
				if int(XDB.rec("Skills", sid).get("stypeId", 0)) == 4:
					_book_skills[sid] = true


static func _add(d: Dictionary, key, bucket: String, v: float) -> void:
	if v == 0.0:
		return
	var row: Dictionary = d.get(key, {})
	row[bucket] = float(row.get(bucket, 0.0)) + v
	d[key] = row


## T530（v0.16 六.2 第 4 条）：老装备按来源重建开关（false＝回到整件按 bucket_of 归桶，只拆宝珠）
static var REBUILD_SOURCES := true


## 装备上已做成的符文之语模板记录（按配方号或名字回查 Runewords 表）；没有返回 {}
static func _runeword_template(eq: Dictionary) -> Dictionary:
	if not (eq.has("kind") and str(eq.kind) in ["weapon", "armor"]):
		return {}
	var rws: Array = eq.get("runewords", [])
	var rname := str(eq.get("runewordName", ""))
	if rws.is_empty() and rname == "":
		return {}
	var recipes = XDB.table("Runewords")
	if not recipes is Array:
		return {}
	var tbl := "Weapons" if str(eq.kind) == "weapon" else "Armors"
	for r in recipes:
		if not r is Dictionary:
			continue
		var rid := int(r.get("id", -1))
		var matched := (not rws.is_empty() and int(rws[0]) == rid)
		if not matched and rws.is_empty() and rname != "":
			var tid0 := XRunewords.template_id(r, eq)
			if tid0 > 0 and str(XDB.rec(tbl, tid0).get("name", "")) == rname:
				matched = true
		if matched:
			var tid := XRunewords.template_id(r, eq)
			return XDB.rec(tbl, tid) if tid > 0 else {}
	return {}


## 扫描单条对象的备注／meta 被动份额（用于老装备按来源重建时扣除符文之语模板份额）
static func _scan_passive_obj(o: Dictionary) -> Dictionary:
	var res := {"globalHarmRi": 0.0, "critHarmRi": 0.0, "skillTypeDvup": {}, "SkETypeHarmRi": {}, "skillPass": {}, "passiveELUP": {}}
	if o.is_empty():
		return res
	var sc := XActor._note_scans(str(o.get("note", "")))
	for m in sc[4]:
		res.globalHarmRi = float(res.globalHarmRi) + float(m[0]) / 100.0
	for m in sc[5]:
		res.critHarmRi = float(res.critHarmRi) + float(m[0]) / 100.0
	for m in XTianqiTierDvup.split(sc[2], o):  # T939
		var k := str(m[0])
		res.skillTypeDvup[k] = float(res.skillTypeDvup.get(k, 0.0)) + XActor._num(m[1]) / 100.0
	for m in sc[3]:
		var k := int(m[0])
		res.SkETypeHarmRi[k] = float(res.SkETypeHarmRi.get(k, 0.0)) + XActor._num(m[1]) / 100.0
	var meta: Dictionary = o.get("meta", {})
	for k in meta:
		var tag := str(k)
		if tag.begins_with("SkillPass") and str(meta[k]).contains("%"):
			var sid := int(tag.substr(9))
			res.skillPass[sid] = float(res.skillPass.get(sid, 0.0)) + XActor._num(meta[k]) / 100.0
		elif tag.begins_with("passiveELUP"):
			var eid := int(tag.substr(11))
			res.passiveELUP[eid] = float(res.passiveELUP.get(eid, 0.0)) + XActor._num(meta[k]) / 100.0
	return res


## 装备镶嵌历史（upgrades）加的元素增幅（符石／晶石／神文等 op=="element" 项），用于老装备按来源重建
## src：""＝全部（enhance 桶照旧合计，额度不变）；"crystal"／"rune"／"other"＝只取晶石／神文／其它材料那份（T532 按孔拆单记）
static func upgrade_amplify(eq: Dictionary, src := "") -> Dictionary:
	var out := {}
	for h in upgrade_holes(eq):
		if src != "" and str(h.src) != src:
			continue
		var k := str(h.element)
		out[k] = float(out.get(k, 0.0)) + float(h.value)
	return out


## T532（预算稿 v0.16 附表四：晶石每孔 5、神文每孔 1）：镶嵌历史逐孔拆开，每一孔一行 {hole, item, src, element, value, cost}
## src 按材料号段认：晶石 1025～1034、神文 306～314，其余记 other
const CRYSTAL_ITEMS := [1025, 1034]
const RUNE_ITEMS := [306, 314]
static func upgrade_holes(eq: Dictionary) -> Array:
	var out := []
	if not (eq.has("kind") and str(eq.kind) in ["weapon", "armor"]):
		return out
	var kind := str(eq.kind)
	var hole := 0
	for u in eq.get("upgrades", []):
		if not u is Dictionary:
			continue
		var iid := int(u.get("item", 0))
		var item := XDB.rec("Items", iid)
		var cost := int(u.get("cost", 1))
		if item.is_empty():
			hole += cost
			continue
		var src := "crystal" if iid >= CRYSTAL_ITEMS[0] and iid <= CRYSTAL_ITEMS[1] else ("rune" if iid >= RUNE_ITEMS[0] and iid <= RUNE_ITEMS[1] else "other")
		for eff in XGearUpgrade.rule(item).get(kind, []):
			if eff is Dictionary and str(eff.get("op", "")) == "element":
				out.append({"hole": hole, "item": iid, "src": src, "element": int(eff.get("element", 0)), "value": float(eff.get("value", 0.0)), "cost": cost})
		hole += cost
	return out


## 被动缓存的按来源分桶：和 _refresh_passive_now 同一批对象、同样的扫描，求和前按对象的桶分开记。
## 返回 {globalHarmRi: {桶: 值}, critHarmRi, skillTypeDvup: {类型: {桶: 值}}, SkETypeHarmRi, skillPass: {技能: {桶: rate}}, passiveELUP: {元素: {桶}}, elementAmplify: {元素: {桶}}}
static func passive_buckets(a, objs: Array) -> Dictionary:
	var out := {"globalHarmRi": {}, "critHarmRi": {}, "skillTypeDvup": {}, "SkETypeHarmRi": {}, "skillPass": {}, "passiveELUP": {}, "elementAmplify": {}, "enhanceSplit": {}, "enhanceHoles": []}
	# 期三九线封顶：秘籍格按本数封，所以秘籍桶再并排按本记一份（同样的形状，桶名 "#技能号"）
	var books := {"globalHarmRi": {}, "critHarmRi": {}, "skillTypeDvup": {}, "SkETypeHarmRi": {}, "skillPass": {}, "passiveELUP": {}, "elementAmplify": {}}
	for o in objs:
		if o.has("stypeId") and XTianqiSecrets.is_sealed(a, int(o.get("id", 0))):
			continue
		var is_gear: bool = o is Dictionary and o.has("kind") and str(o.kind) in ["weapon", "armor"]
		var bucket := _self_state_split(a, o, bucket_of(o, a))
		if SELF_CAP and bucket == "actor" and o.has("stypeId") and SHARED_ADVANCE.has(int(o.get("id", 0))):
			bucket = "advance"  # T530 R2：共用进阶不进角色自带上限（事项 81）
		var book := "#%d" % int(o.get("id", 0)) if bucket == "secret" else ""
		if REBUILD_SOURCES and is_gear and bucket == "runeword":
			var rw_tpl := _runeword_template(o)
			var tot := _scan_passive_obj(o)
			var rwp := _scale_scan(_scan_passive_obj(rw_tpl), XTianqiOrbs.sword_mult(o))  # T530 R2（核查 P2-2）：小猫持剑视图备注已翻倍，模板份额同倍扣
			var base_b := _base_gear_bucket(o)
			var g_rw := float(rwp.globalHarmRi)
			var g_rem := float(tot.globalHarmRi) - g_rw
			if absf(g_rw) > 1e-9:
				_add(out, "globalHarmRi", "runeword", g_rw)
			if absf(g_rem) > 1e-9:
				_add(out, "globalHarmRi", base_b, g_rem)
			var c_rw := float(rwp.critHarmRi)
			var c_rem := float(tot.critHarmRi) - c_rw
			if absf(c_rw) > 1e-9:
				_add(out, "critHarmRi", "runeword", c_rw)
			if absf(c_rem) > 1e-9:
				_add(out, "critHarmRi", base_b, c_rem)
			for sub_key in ["skillTypeDvup", "SkETypeHarmRi", "skillPass"]:
				var tmap: Dictionary = tot[sub_key]
				var rmap: Dictionary = rwp[sub_key]
				var keys := {}
				for k in tmap:
					keys[k] = true
				for k in rmap:
					keys[k] = true
				for k in keys:
					var rv := float(rmap.get(k, 0.0))
					var rem := float(tmap.get(k, 0.0)) - rv
					if absf(rv) > 1e-9:
						_add(out[sub_key], k, "runeword", rv)
					if absf(rem) > 1e-9:
						_add(out[sub_key], k, base_b, rem)
			if XTianqiSkills.is_passive_elup_obj(o):
				for eid in tot.passiveELUP:
					_add(out.passiveELUP, int(eid), "tianqi", float(tot.passiveELUP[eid]))
			continue
		var sc := XActor._note_scans(str(o.get("note", "")))
		var meta: Dictionary = o.get("meta", {})
		var put := func(key: String, sub, v: float) -> void:
			for pair in [[out, bucket], [books, book]]:
				if pair[1] == "":
					continue
				if sub == null:
					_add(pair[0], key, pair[1], v)
				else:
					_add(pair[0][key], sub, pair[1], v)
		for m in sc[4]:
			put.call("globalHarmRi", null, float(m[0]) / 100.0)
		for m in sc[5]:
			put.call("critHarmRi", null, float(m[0]) / 100.0)
		for m in XTianqiTierDvup.split(sc[2], o):  # T939
			put.call("skillTypeDvup", str(m[0]), XActor._num(m[1]) / 100.0)
		for m in sc[3]:
			put.call("SkETypeHarmRi", int(m[0]), XActor._num(m[1]) / 100.0)
		for k in meta:
			var tag := str(k)
			if tag.begins_with("SkillPass") and str(meta[k]).contains("%"):
				put.call("skillPass", int(tag.substr(9)), XActor._num(meta[k]) / 100.0)
			elif tag.begins_with("passiveELUP") and o.has("stypeId"):
				put.call("passiveELUP", int(tag.substr(11)), XActor._num(meta[k]) / 100.0)
			elif tag.begins_with("passiveELUP") and XTianqiSkills.is_passive_elup_obj(o):
				var eb := bucket if bucket in ["state", "ally_state"] else "tianqi"  # T451：skill_rework 改写装备的 passiveELUP 属天启篇改写数，不计进九线 equip 桶
				_add(out.passiveELUP, int(tag.substr(11)), eb, XActor._num(meta[k]) / 100.0)
	out["books"] = books
	# 元素增幅（damage.own_bonus 的 elementAmplify 来源：状态＋装备＋角色＋职业）；老装备按来源重建（宝珠、强化、符文之语、剩余本体各拆各的）
	var amp_objs: Array = a.states() + (a.stat_equips() if a.has_method("stat_equips") else []) + ([a.data(), a.class_data()] if a is XActor else [])
	for o in amp_objs:
		var amp: Dictionary = o.get("yep", {}).get("elementAmplify", {})
		if amp.is_empty():
			continue
		var is_gear: bool = o is Dictionary and o.has("kind") and str(o.kind) in ["weapon", "armor"]
		var bucket := _self_state_split(a, o, bucket_of(o, a)) if not (o is Dictionary and (is_same(o, a.data()) or is_same(o, a.class_data()))) else "actor"
		var orb := orb_amplify(o)
		# T530 R2（核查 P2-2）：小猫持剑视图（XCat.sword_view）把元素增幅整体翻倍；按视图倍数折算各来源，
		# 旧宝珠解析、强化、符文之语模板都乘倍数（T518 新表 _tq_orb_amp 已按视图算过，不再乘）
		var sm := XTianqiOrbs.sword_mult(o) if is_gear else 1
		if sm != 1 and not o.get("_tq_orb_amp") is Dictionary:
			var orb2 := {}
			for k in orb:
				orb2[k] = float(orb[k]) * sm
			orb = orb2
		if REBUILD_SOURCES and is_gear:
			var enh := upgrade_amplify(o)
			var enh_src := {} if enh.is_empty() else {"crystal": upgrade_amplify(o, "crystal"), "rune": upgrade_amplify(o, "rune"), "other": upgrade_amplify(o, "other")}
			if not enh.is_empty():  # T532（小o 核 P1-2）：逐孔明细带装备实例与孔位，enhance 合计照旧
				for h in upgrade_holes(o):
					out.enhanceHoles.append({"instance": str(o.get("instanceId", "")), "base": int(o.get("base", o.get("id", 0))), "etype": int(o.get("etypeId", 0)),
						"hole": int(h.hole), "item": int(h.item), "src": str(h.src), "element": int(h.element), "value": float(h.value) * sm})
			var rw_tpl := _runeword_template(o)
			var rw_amp: Dictionary = rw_tpl.get("yep", {}).get("elementAmplify", {})
			var base_b := _base_gear_bucket(o)
			for e in amp:
				var ek := str(e)
				var v_orb := float(orb.get(ek, 0.0))
				var v_enh := float(enh.get(ek, 0.0)) * sm
				var v_rw := float(rw_amp.get(ek, 0.0)) * sm
				var rem := float(amp[e]) - v_orb - v_enh - v_rw
				if absf(rem) > 1e-9:
					_add(out.elementAmplify, int(e), base_b, rem)
				if absf(v_orb) > 1e-9:
					_add(out.elementAmplify, int(e), "orb", v_orb)
				if absf(v_enh) > 1e-9:
					_add(out.elementAmplify, int(e), "enhance", v_enh)
					for src in enh_src:  # T532：enhance 桶的明细（晶石／神文按孔拆单记；额度照旧只看 enhance 合计）
						var v_src := float(enh_src[src].get(ek, 0.0)) * sm
						if absf(v_src) > 1e-9:
							_add(out.enhanceSplit, int(e), src, v_src)
				if absf(v_rw) > 1e-9:
					_add(out.elementAmplify, int(e), "runeword", v_rw)
		else:
			for e in amp:
				var own := float(amp[e]) - float(orb.get(str(e), 0.0))
				_add(out.elementAmplify, int(e), bucket, own)
				_add(out.elementAmplify, int(e), "orb", float(orb.get(str(e), 0.0)))
	return out


## 装备孔里宝珠加的元素增幅（XOrbs.effect 的 ELEMENT AMPLIFY 行，按孔的类型取镶嵌行）
static func orb_amplify(eq: Dictionary) -> Dictionary:
	if eq.get("_tq_orb_amp") is Dictionary:
		return eq._tq_orb_amp  # T518 宝珠新表视图：新表算进来的那份（含同族 3 颗上限）
	var out := {}
	var held: Array = eq.get("augmentSlotItems", [])
	for i in held.size():
		var gem := XOrbs.gem_in_slot(eq, i)
		if gem.is_empty():
			continue
		var p := XOrbs.parse(gem)
		var lines: Array = p.attach.get(XOrbs.socket_type(eq).to_upper(), [])
		for line in lines:
			var m := RegEx.create_from_string("(?i)ELEMENT AMPLIFY[ ](\\d+):[ ]([\\+\\-]\\d+)[%％]").search(str(line))
			if m:
				out[m.get_string(1)] = float(out.get(m.get_string(1), 0.0)) + float(m.get_string(2)) / 100.0
	return out


## 合计（期三九线封顶接这里：caps {桶: 上限}，不给就是原合计）
static func bucket_total(buckets: Dictionary, caps := {}) -> float:
	var total := 0.0
	for b in buckets:
		var v := float(buckets[b])
		total += minf(v, float(caps[b])) if caps.has(b) else v
	return total


# ---- 期三「回合预算」与 T826 拆全局上限（D457／D459／D463）----
## UNCAP_ACTIONS＝true（默认）：拆掉 max_extra_actions=1 全局玩法上限，再动与再释放分开记账，
## 仅留三道纯技术防死循环熔断：单人单回合 20 动、我方全队单回合 60 动、单次行动内再释放 5 次；
## 碰到熔断静默拒绝并记结构化日志，绝不卡死。派生攻击次数（take_derived）完全照旧。
## UNCAP_ACTIONS＝false：回退到旧回合预算（每人每回合最多多 1 次，再动与再释放共用）。
static var TURN_BUDGET := true
static var UNCAP_ACTIONS := true
const BUDGET_META := "xtq_turn_budget"
const CB_LOG_META := "xtq_cb_log"
const ACTION_CB_ACTOR := 20
const ACTION_CB_PARTY := 60
const RECAST_CB_ACTION := 5


static func uncap_actions_on(s = null) -> bool:
	return TURN_BUDGET and UNCAP_ACTIONS and (XTianqi.active(s) if s != null else active())


static func budget_on(logic, u) -> bool:
	return TURN_BUDGET and u is XActor and logic != null and active() and logic.actors.has(u)


static func _budget(logic) -> Dictionary:
	var b: Dictionary = logic.get_meta(BUDGET_META) if logic.has_meta(BUDGET_META) else {}
	if int(b.get("turn", -1)) != int(logic.turn):
		b = {"turn": int(logic.turn), "extra": {}, "recast": {}, "action_recast": 0, "recast_depth": 0, "free": {}, "derived": {}, "log": [], "cb_hits": []}
		logic.set_meta(BUDGET_META, b)
	return b


## 主行动开始时清空单次出手内的再释放计数（不干扰嵌套再释放层）
static func begin_action(logic, u) -> void:
	if not budget_on(logic, u):
		return
	var b := _budget(logic)
	if int(b.get("recast_depth", 0)) == 0:
		b["action_recast"] = 0


## 标记进入／离开「再释放或一身两世复演」结算区间：区间内禁止再触发再动、再释放、冷却推进与九曲回针计次
static func push_recast(logic) -> void:
	if logic == null or not active():
		return
	var b := _budget(logic)
	b["recast_depth"] = int(b.get("recast_depth", 0)) + 1


static func pop_recast(logic) -> void:
	if logic == null or not active():
		return
	var b := _budget(logic)
	b["recast_depth"] = maxi(0, int(b.get("recast_depth", 0)) - 1)


static func is_recast(logic) -> bool:
	if logic == null or not active() or not logic.has_meta(BUDGET_META):
		return false
	var b: Dictionary = logic.get_meta(BUDGET_META)
	return int(b.get("turn", -1)) == int(logic.turn) and int(b.get("recast_depth", 0)) > 0


## 记录一次防死循环熔断命中（静默停、记结构化日志，不抛异常）
static func note_cb(logic, u, kind: String, source: String, count: int, limit: int) -> void:
	if logic == null:
		return
	var entry := {
		"turn": int(logic.turn),
		"actor": int(u.actor_id) if u is XActor else 0,
		"kind": kind,
		"source": source,
		"count": count,
		"limit": limit,
	}
	var b := _budget(logic)
	(b.cb_hits as Array).append(entry)
	var all: Array = logic.get_meta(CB_LOG_META) if logic.has_meta(CB_LOG_META) else []
	all.append(entry)
	logic.set_meta(CB_LOG_META, all)
	push_warning("XTianqiLedger circuit-breaker hit: %s" % JSON.stringify(entry))


## 取整场战斗累计的熔断日志（测试与量数核查用）
static func cb_log(logic) -> Array:
	if logic == null or not logic.has_meta(CB_LOG_META):
		return []
	return logic.get_meta(CB_LOG_META)


## 单人本回合已行动＋队列里已排次数（in_action＝当前行动尚未记入 _acted）
static func actor_planned_actions(logic, u, in_action := false) -> int:
	return int(logic._acted.get(u, 0)) + int(logic.current_order.count(u)) + (1 if in_action else 0)


## 我方全队本回合已行动＋队列里已排总次数
static func party_planned_actions(logic, in_action := false) -> int:
	var total := 1 if in_action else 0
	for a in logic.actors:
		total += int(logic._acted.get(a, 0)) + int(logic.current_order.count(a))
	return total


## 我方全队本回合已实际执行完的行动总数
static func party_acted_total(logic) -> int:
	var total := 0
	for a in logic.actors:
		total += int(logic._acted.get(a, 0))
	return total


static func max_extra() -> int:
	return int(XTianqiSkills.rules().get("max_extra_actions", 1))


## 本回合已经用掉的「多出来的完整出手」：旧预算模式下共用；UNCAP_ACTIONS 开着时仅作兼容读数（不含再释放）
static func extra_used(logic, u, in_action := false) -> int:
	var b := _budget(logic)
	var planned: int = int(logic._acted.get(u, 0)) + int(logic.current_order.count(u)) + (1 if in_action else 0) - int(b.free.get(u, 0))
	if UNCAP_ACTIONS:
		return maxi(0, planned - 1)
	return maxi(0, planned - 1) + int(b.recast.get(u, 0))


## 统一入口：UNCAP_ACTIONS 开着时再动与再释放分账，仅受三道防死循环熔断与「再释放中不触发再动」约束；
## 关着时回退到旧 max_extra_actions = 1 玩法上限。不归预算管的（敌人、西游档、开关关）恒真。
static func take_extra(logic, u, source: String, recast := false, in_action := false) -> bool:
	if XTianqiAbyssWeapons.silent(logic, u):
		return false  # T932 默风再动的那一次，不再引出再动、再次释放
	if not budget_on(logic, u):
		return true
	var b := _budget(logic)
	if not UNCAP_ACTIONS:
		var ok_old := extra_used(logic, u, in_action) < max_extra()
		if ok_old and recast:
			b.recast[u] = int(b.recast.get(u, 0)) + 1
		b.log.append({"actor": int(u.actor_id), "source": source, "recast": recast, "ok": ok_old})
		return ok_old
	if recast:
		var cur_rc := int(b.get("action_recast", 0))
		if cur_rc >= RECAST_CB_ACTION:
			note_cb(logic, u, "recast_action", source, cur_rc, RECAST_CB_ACTION)
			b.log.append({"actor": int(u.actor_id), "source": source, "recast": true, "ok": false, "reason": "cb_recast"})
			return false
		b["action_recast"] = cur_rc + 1
		b.recast[u] = int(b.recast.get(u, 0)) + 1
		b.log.append({"actor": int(u.actor_id), "source": source, "recast": true, "ok": true})
		return true
	if is_recast(logic):
		b.log.append({"actor": int(u.actor_id), "source": source, "recast": false, "ok": false, "reason": "in_recast"})
		return false
	var a_cnt := actor_planned_actions(logic, u, in_action)
	if a_cnt >= ACTION_CB_ACTOR:
		note_cb(logic, u, "actor_turn", source, a_cnt, ACTION_CB_ACTOR)
		b.log.append({"actor": int(u.actor_id), "source": source, "recast": false, "ok": false, "reason": "cb_actor"})
		return false
	var p_cnt := party_planned_actions(logic, in_action)
	if p_cnt >= ACTION_CB_PARTY:
		note_cb(logic, u, "party_turn", source, p_cnt, ACTION_CB_PARTY)
		b.log.append({"actor": int(u.actor_id), "source": source, "recast": false, "ok": false, "reason": "cb_party"})
		return false
	b.extra[u] = int(b.extra.get(u, 0)) + 1
	b.log.append({"actor": int(u.actor_id), "source": source, "recast": false, "ok": true})
	return true


## 不占预算的插队（技能卡 free_action 里不造成伤害的）：记一笔，仍受防死循环熔断兜底
static func note_free(logic, u) -> void:
	if budget_on(logic, u):
		var b := _budget(logic)
		b.free[u] = int(b.free.get(u, 0)) + 1


## 昏迷醒来补排当前回合（battle_logic._insert_orders）：
## UNCAP_ACTIONS 开着时只补齐基础 1 动（不重掷再动），且尊重全队 60 动熔断；关着回退旧预算；-1＝不归预算管
static func wake_times(logic, u) -> int:
	if not budget_on(logic, u):
		return -1
	if UNCAP_ACTIONS:
		if party_planned_actions(logic) >= ACTION_CB_PARTY:
			return 0
		return maxi(0, 1 - int(logic._acted.get(u, 0)))
	var b := _budget(logic)
	return maxi(0, 1 + max_extra() - int(logic._acted.get(u, 0)) - int(b.recast.get(u, 0)))


## 派生攻击每回合次数（damage_ledger.json derived 表）：还没到上限就记一次、返回真
static func take_derived(logic, u, source: String) -> bool:
	if not budget_on(logic, u):
		return true
	var row: Dictionary = derived_row(source)
	if row.is_empty():
		_flag("derived:" + source, "per_turn", "unregistered", {"actor": int(u.actor_id)})
		return true
	var b := _budget(logic)
	var key := "%d|%s" % [int(u.actor_id), source]
	var n := int(b.derived.get(key, 0))
	if n >= int(row.get("per_turn", 0)):
		return false
	b.derived[key] = n + 1
	return true


## 专属模块派生 7 行（damage_ledger.json phase4.derived_module，T130 夹具量的数）：派生打出去之前问一次。
## 总开关关着、西游档、不归预算管的恒真（不记数，原来的行为逐字节不变）；开着时只认 enforced 为真、per_turn 是数的行，每回合到上限返回假（调用方就不打这一次）。
## 一次派生＝一次触发（扩散到几个敌人也算一次），和七印的 take_derived 共用预算里的 derived 计数。
## TRACE（专项用，游戏里恒 null）：非 null 时每次触发记 {turn, actor, source, ok, hp0}，derived_close 补 hp1（敌方合计生命，量「是原招的几成」）。
static var TRACE = null


## trigger（T137）：替别人出手的来源（璇棱光）传触发它的那个行动者，TRACE 记 trigger，专项按那人那次行动的主伤害算比例；不影响计数（照旧记在 u 名下）
static func take_module_derived(logic, u, source: String, trigger = null) -> bool:
	var ok := true
	if XTianqiBase.on() and budget_on(logic, u):
		var row: Dictionary = module_derived_row(source)
		if bool(row.get("enforced", false)) and (row.get("per_turn") is int or row.get("per_turn") is float):
			var b := _budget(logic)
			var key := "%d|%s" % [int(u.actor_id), source]
			var n := int(b.derived.get(key, 0))
			ok = n < int(row.per_turn)
			if ok:
				b.derived[key] = n + 1
	if TRACE is Array and logic != null:
		var hp := _foe_hp(logic)
		TRACE.append({"turn": int(logic.turn), "actor": int(u.actor_id) if u is XActor else 0, "source": source, "ok": ok, "hp0": hp, "hp1": -1.0 if ok else hp,
			"trigger": int(trigger.actor_id) if trigger is XActor else 0, "hps": _foe_hps(logic)})
	return ok


## 派生结算完（专项量伤害用）：给最近一条没收尾的记录补 hp1
static func derived_close(logic) -> void:
	if not TRACE is Array or logic == null:
		return
	for i in range((TRACE as Array).size() - 1, -1, -1):
		if float(TRACE[i].hp1) < 0.0:
			TRACE[i].hp1 = _foe_hp(logic)
			var before: Array = TRACE[i].get("hps", [])
			var now := _foe_hps(logic)
			var n := 0
			for k in mini(before.size(), now.size()):
				if float(now[k]) < float(before[k]):
					n += 1
			TRACE[i]["targets"] = n  # T137：这次派生打到了几个敌人（per_target 口径的分母）
			return


static func _foe_hps(logic) -> Array:
	return logic.enemies.map(func(e): return float(e.hp))


static func _foe_hp(logic) -> float:
	var v := 0.0
	for e in logic.enemies:
		v += float(e.hp)
	return v


static func module_derived_row(source: String) -> Dictionary:
	for r in XTianqiBase.ledger_phase4().get("derived_module", []):
		if r is Dictionary and str(r.get("id", "")) == source:
			return r
	return {}


static func derived_row(source: String) -> Dictionary:
	for r in data().get("derived", []):
		if str(r.get("id", "")) == source:
			return r
	return {}


# ---- 期三补「九线来源停用」（设计稿第五节第 2 条表下「九线来源停用（照 v0.1，并进上面的框架）」）----
## NINE_OFF：天启篇我方角色身上，九条养成线带来的多动、多段来源不生效（回合预算之外再收口；西游档、敌人照旧）：
## ① 攻击次数＋（特性 34）、追加行动（特性 61 号 0）：特性来自没有天启篇标记的装备（原版装备、套装件、符文之语、成长装备、人族首领法宝）、
##    原版套装给的状态、镶进任何装备的宝珠特性（_codexOrb）。角色、职业自带的，技能挂上的状态，天启篇装备上的，照算（不是九线）。
## ② <passiveAPLUS> 追加行动：秘籍格的书教的被动（is_secret_skill：功法、通用被动书、抽奖被动、权能书）和原版套装给的技能；
##    天启篇技能重构改写过的技能（技能卡开着时 XTianqiSkills.has）不停——改写稿自己定的再动数。
## ③ 真气道法「连击」「分神」：天启篇不生效（XActor.attack_times_add／action_plus_set 两处）。
## ④ 符文之语再释放 <AgainUseAll>（6 件符石）和被动 atkk：原版是 numRepeats 掷 +1 段；天启篇里只有小猫剑圣 XCat.native_repeats 读（西游档通用出手由 XBattleLogic.passive_repeats 读，T046，天启篇不走），按同样的来源停（XBattleLogic.passive_again）。
## 人族「九九六」走回合预算（race.human996），不在这里。开关关＝回到期三现状。
static var NINE_OFF := true
const NINE_OFF_BUCKETS := ["equip", "runeword", "hubris", "suit"]


static func nine_off(a) -> bool:
	return NINE_OFF and a is XActor and active()


## 一个对象（特性对象、装备、技能、状态）是不是要停的九线来源；不在天启篇／开关关恒假
static func nine_off_source(a, o) -> bool:
	if not nine_off(a) or not o is Dictionary:
		return false
	if o.has("stypeId"):
		return nine_off_skill(a, o)
	return bucket_of(o, a) in NINE_OFF_BUCKETS


static func nine_off_skill(a, sk: Dictionary) -> bool:
	var id := int(sk.get("id", 0))
	if XTianqiSkills.cards_on() and XTianqiSkills.has(id):
		return false
	return is_secret_skill(id, int(sk.get("stypeId", 0))) or XEquipSuits.ids(a, "skills").has(id) or XTianqiSuitFixed.ids(a, "skills").has(id)


## 原版套装给的技能（不是卡改写的）：九线停用开着时它在开战挂的状态（StartPushState 等）也不挂（T082，T137 核 P2：
## 套装 164 技能 3609、套装 186 技能 3863 开战挂 524「套装6攻击次数+1」漏停）
static func nine_off_suit_skill(a, o) -> bool:
	if not nine_off(a) or not o is Dictionary or not o.has("stypeId"):
		return false
	var id := int(o.get("id", 0))
	if XTianqiSkills.cards_on() and XTianqiSkills.has(id):
		return false
	return XEquipSuits.ids(a, "skills").has(id) or XTianqiSuitFixed.ids(a, "skills").has(id)


## 天启篇留下的特性（code 34／61 用）：和 XActor.all_traits 同一批对象、同样次序，去掉九线来源的整份和宝珠特性
## （宝珠特性整份停，所以同族超上限丢掉的那几颗不用另算）
static func nine_kept_traits(a, code: int) -> Array:
	var out := []
	for o in a.trait_objects():
		if o is Dictionary:
			out.append_array(_nine_kept_of(a, o, code))
	return out


## T826（D463）：清原版残留再动（仅天启篇）：流萤职业 177 的 30% trait 61；4 件旧装开局再动状态（244／690／764／805）与精神酒状态（652）的 trait 61
const LEGACY_APLUS_STATES := [244, 690, 764, 805, 652]
const LIUYING_CLASS_ID := 177


## 同上，一个对象
static func _nine_kept_of(a, o: Dictionary, code: int) -> Array:
	if not nine_off(a):  # 九线停用关着：全算
		return o.get("traits", []).filter(func(t): return int(t.code) == code)
	if code == 61 and uncap_actions_on():
		if o.has("expParams") and int(o.get("id", 0)) == LIUYING_CLASS_ID:
			return []
		if o.has("restriction") and int(o.get("id", 0)) in LEGACY_APLUS_STATES:
			return []
	var out := []
	if nine_off_source(a, o):
		# 卡改写的专属装备（skill_rework.gear 的 traits_set）：卡定的那几条照算，其余照停（T130）
		var kept := XTianqiSkills.gear_set_traits(o).filter(func(e): return int(e.get("code", -1)) == code)
		for t in o.get("traits", []):
			if int(t.code) == code and not t.has("_codexOrb") and kept.any(func(e): return int(e.get("dataId", -1)) == int(t.get("dataId", -1))):
				out.append(t)
		return out
	for t in o.get("traits", []):
		if int(t.code) == code and not t.has("_codexOrb"):
			out.append(t)
	return out


## 一件装备本身留下的特性（code 34／61），不看是谁穿：T907 装备卡写「连击」「再动」时用
static func nine_kept_traits_of(o: Dictionary, code: int) -> Array:
	var stopped := NINE_OFF and active() and bucket_of(o) in NINE_OFF_BUCKETS
	var set_ones := XTianqiSkills.gear_set_traits(o) if stopped else []
	return o.get("traits", []).filter(func(t): return int(t.code) == code and (not NINE_OFF or not t.has("_codexOrb")) \
		and (not stopped or set_ones.any(func(e): return int(e.get("code", -1)) == code and int(e.get("dataId", -1)) == int(t.get("dataId", -1)))))


## 天启篇的特性 34 合计（Game_BattlerBase.attackTimesAdd 同口径，不小于 0）
static func nine_attack_times(a) -> float:
	var v := 0.0
	for t in nine_kept_traits(a, 34):
		v += float(t.value)
	return maxf(v, 0.0)


## ---- 装备攻次封顶（T773，D339；设计稿 8.1 第 1 条）----
## 装备给的「攻击次数 +N」合计最多 EQUIP_EXTRA_HITS_CAP：破印兵器 attack_times、词条「连击」、装备自带的特性 34、七印红印 extra_hits。
## 前三样走 XActor.attack_times_add（普攻和读攻击次数的招），红印走 XTianqiQiyinEffects.repeats（所有伤害招）：
## 同一招两边都会走到时，红印只补前面没占满的。角色、职业、技能、状态自带的特性 34 和各角色自己的段数不算、不封。
## EQUIP_HITS＝false：回到封顶前（两边各加各的，破印兵器不加）
static var EQUIP_HITS := true
static var EQUIP_EXTRA_HITS_CAP := 1


static func equip_hits_on() -> bool:
	return EQUIP_HITS and active()


## 特性 34 里来自装备的、不是装备的两份
static func _attack_times_split(a) -> Array:
	var gear := 0.0
	var own := 0.0
	for o in a.trait_objects():
		if not o is Dictionary:
			continue
		var v := 0.0
		for t in _nine_kept_of(a, o, 34):
			v += float(t.value)
		if str(o.get("kind", "")) in ["weapon", "armor"]:
			gear += v
		else:
			own += v
	return [gear, own]


## 装备攻次（不含红印），已封顶
static func equip_attack_times(a) -> int:
	return _cap_equip_hits(a, float(_attack_times_split(a)[0]))


static func _cap_equip_hits(a, gear: float) -> int:
	return clampi(floori(gear + XTianqiAffixBattle.attack_times(a) + float(XTianqiBreaker.fx(a, "attack_times").get("value", 0)) + float(XTianqiAbyssWeapons.attack_times(a))), 0, EQUIP_EXTRA_HITS_CAP)


## XActor.attack_times_add：自带的＋封顶后的装备攻次
static func attack_times(a) -> float:
	var sp := _attack_times_split(a)
	var own := maxf(0.0, float(sp[1]))
	if XTianqiAttackLine.OWN_CAP:
		own = minf(own, 1.0)  # T863：自带攻次封顶 1，负数按 0
	return own + float(_cap_equip_hits(a, float(sp[0])))


## 这一招段数里已经含装备攻次的：普攻、渡鸦冥羽；黄泉、镜流、流萤的招段数整个换掉，前面加的不剩
static func _counts_attack_times(a, skill: Dictionary) -> bool:
	if XYomiJingliu._j_action(a, skill) or XYomiJingliu._yomi_action(a, skill) or XLiuying._action(a, skill):
		return false
	return a.is_attack(skill) or XRaven.own(a) and int(skill.get("id", 0)) == XRaven.FEATHER


## 红印这一招还能补几段（seal：红印给的次数）
static func seal_hits(a, skill: Dictionary, seal: int) -> int:
	if seal <= 0 or not equip_hits_on():
		return seal
	return seal_room(a, seal, skill) if _counts_attack_times(a, skill) else mini(EQUIP_EXTRA_HITS_CAP, seal)


## 段数里已经含装备攻次时，红印还能补几段
static func seal_room(a, seal: int, skill := {}) -> int:
	var used := equip_attack_times(a) + (XTianqiAttackLine.zhihu_adds(a, skill) if not skill.is_empty() else 0)  # T863：指虎的 +1 也占装备那一格
	return maxi(0, mini(EQUIP_EXTRA_HITS_CAP, used + seal) - used)


## 天启篇的特性 61 号 0 几率表 ＋ 留下的 <passiveAPLUS>（同 XActor.action_plus_set 前半段的次序）
static func nine_action_plus(a) -> Array:
	var out := []
	for t in nine_kept_traits(a, 61):
		if int(t.dataId) == 0:
			out.append(float(t.value))
	return out


static func nine_aplus_values(a) -> Array:
	var out := []
	for sk in a.skills():
		var m: Dictionary = sk.get("meta", {})
		if m.has("passiveAPLUS") and not nine_off_skill(a, sk):
			out.append(m.passiveAPLUS)
	return out


# ---- 期三「九线来源临时封顶」（设计稿第五节第 4 条；养成线三期逐条重做之前）----
## CAP_NINE：天启篇我方出手，九线来源进各池的量封顶（只扣超出的，不足的照算）：
## （1）秘籍格单列：按档位格数（balance_table 档位行 secret_cap：弱者 6、强者 4、超强者 3），每本书每个池最多 ＋8%；
##     学了超过格数的按「对伤害贡献」从高到低取前几本（临时规则：每本各池封后取最大值相加排序，同分技能号小的先），其余不算。
## （2）其余九线（符文之语、宝珠、原版装备与套装、种族、成长装备、真气）每个池合计封顶：①技能池 ＋15%、②元素池 ＋30%（每一系）、
##     ③伤害加成池 ＋35%（含种族祝福、宝珠共鸣、套装确认阶段 ＋(k−1) 这三条钩子来的量）；④暴击只封秘籍（稿子没给其余九线的数）。
## （3）属性 ＋30%：原版套装的属性倍率 × 符文之语、成长装备上的属性倍率特性（param_cap）；宝珠镶进装备的、原版装备本身的分不出来源，不封。
## 白印「持续伤害 ＋20%」（疫，不过伤害帧）不封（期二补记 3）。超出的量记在伤害详情 nineCap（「九线封顶」）。
## 【cc·未经审查】T687（N07 拆旧顶，D290／D332／D334／D337）：九条养成线各有自己的额度（SPLIT_CAPS）且矩阵都过了线或有 Kyo 批的例外，
## 上面（2）（3）的九线合用顶（含九线爆伤合计 ＋30%）默认关；true 回到合用顶。（1）秘籍格不是九线，拆出来由 SECRET_CAP 单独管，照留。
static var CAP_NINE := false
## 【cc·未经审查】T687：上面（1）秘籍格每本每池封顶（D203／D274①：＋15%）。原先捆在 CAP_NINE 里，拆旧顶时分开；false 不封（只作对照）
static var SECRET_CAP := true
## T838（D468，Kyo 12-17）：「原版装备」线（split_caps.lines.equip）补元素上限 element_pct（+30%，每一系），和宝珠、角色自带同额；
## 拆旧顶后旧装高元素武器（如绝世好剑物理 +200%）不再全额生效。false＝不封这一项（回到拆顶后、补顶前）
static var EQUIP_ELEM_CAP := true
## T530（v0.16 六.2～4 / 九.1·7甲·8·9甲·19·21②）：九线分池各线独立额度＋自动回复分线封顶（与 CAP_NINE 并存、各自独立可开关；旧顶 T687 已拆）
static var SPLIT_CAPS := true
## T530（v0.16 六.4 / 九.19 甲）：4 件整系免疫武器折 −30% 抗性＋固定词条元素抗性每系封 −30%（角色主动限时无敌保留）
static var ELEM_RESIST_CAP := true
## T530（v0.16 九.9 甲 / 附表二 / 21②）：清敌人固定减伤（读时跳过不删数据）、首领机制免伤不吃穿透、牌局开打敌旧百分比穿透 4:1 转无视防御（≤15%，合计上限 40%／无我 45% 含狂妄）
static var NO_ENEMY_FLAT_MIT := true

## T530 R2（核查 P1-1 / v0.16 第 163 行、第三节「角色自带加成设入池上限」、T528 追加）：角色自带（actor 本体、职业、非秘籍格技能＋身上状态）
## 进各池合计硬顶：技能伤、元素伤（每系）、终伤各 +30%，爆伤 +50%（damage_ledger.json split_caps.lines.self）；超越极限 I～IV 共用进阶单记 advance 桶不算（事项 81）。
## 随机进攻词条走 XTianqiAffixBattle 独立通道，不在这两个桶里。关＝回到只靠 T528 数据重标、不兜底
static var SELF_CAP := true
const SELF_BUCKETS := ["actor", "state"]


## T530 R2（小o 复核 P2-6）：身上状态按施加者分：自己给自己的（或没记来源）留在 state 桶算自带；
## 队友等别人施加的（stateOrigin 是别的战斗者）改记 ally_state 桶，另记、不进自带上限。SELF_CAP 关＝都回 state 桶
static func _self_state_split(a, o: Dictionary, bucket: String) -> String:
	if not SELF_CAP or bucket != "state" or not a is XBattler:
		return bucket
	return "ally_state" if state_by_other(a, int(o.get("id", 0))) else "state"


## 这个状态是不是别人施加的（state_origins 记的来源存在且不是持有者本人）
static func state_by_other(a: XBattler, id: int) -> bool:
	var w = a.state_origins.get(id)
	if not w is WeakRef:
		return false
	var src = w.get_ref()
	return src != null and not is_same(src, a)


## 被动缓存签名补一段：各状态施加者是不是本人（只在天启篇分桶＋SELF_CAP 时有内容）。
## 同一状态换了施加者（自己↔别人）时被动缓存要按新来源重建
static func state_origin_sig(a: XBattler) -> String:
	if not SELF_CAP or not bucketing() or a.state_origins.is_empty():
		return ""
	var out := []
	for id in a.state_ids:
		if state_by_other(a, int(id)):
			out.append(str(id))
	return ",".join(out)
## 超越极限 I～IV（所有角色共用的进阶被动，见 skill_rework.json shared）
const SHARED_ADVANCE := [1240, 1241, 1242, 1244]

const NINE_BUCKETS := ["runeword", "orb", "equip", "suit", "race", "hubris", "zhenqi"]
const SPLIT_BUCKETS := ["equip", "fabao", "orb", "runeword", "suit", "race", "hubris", "zhenqi", "enhance"]
const NINE_DEFAULTS := {"skill": 0.15, "element": 0.30, "bonus": 0.35, "param": 0.30, "secret_slot": 0.08}


static func nine_cap(key: String) -> float:
	return float(data().get("nine_caps", {}).get(key, NINE_DEFAULTS[key]))


static func split_caps_on() -> bool:
	return SPLIT_CAPS and active() and XTianqiBase.on()


static func elem_resist_cap_on() -> bool:
	return ELEM_RESIST_CAP and active()


static func no_enemy_flat_mit_on() -> bool:
	return NO_ENEMY_FLAT_MIT and active()


static func split_caps() -> Dictionary:
	var sc = data().get("split_caps", {})
	return sc if sc is Dictionary else {}


## 读取某条线的单项额度（返回 0～1 小数，没定义返回 fallback）
static func split_cap_line(bucket: String, pct_key: String, fallback := -1.0) -> float:
	var lines = split_caps().get("lines", {})
	if lines is Dictionary and lines.has(bucket) and lines[bucket] is Dictionary and (lines[bucket] as Dictionary).has(pct_key):
		return float(lines[bucket][pct_key]) / 100.0
	return fallback


## 读取随机词条防守／回复／吸血／再释上限（返回百分数）
static func split_cap_affix(key: String, fallback: float) -> float:
	var ad = split_caps().get("affix_def", {})
	return float(ad.get(key, fallback)) if ad is Dictionary else fallback


## 读取自动回复各线上限（返回 0～1 小数）
static func split_cap_regen(key: String, fallback_pct: float) -> float:
	var reg = split_caps().get("regen", {})
	return float(reg.get(key, fallback_pct)) / 100.0 if reg is Dictionary else fallback_pct / 100.0


## 读取无视防御换算与封顶参数
static func def_ignore_cfg() -> Dictionary:
	var di = split_caps().get("def_ignore", {})
	var d: Dictionary = di if di is Dictionary else {}
	return {
		"ratio": maxf(1.0, float(d.get("percent_pen_ratio", 4))),
		"pen_cap": float(d.get("percent_pen_cap_pct", 15)) / 100.0,
		"total_cap": float(d.get("total_cap_pct", 40)) / 100.0,
		"ataraxia_cap": float(d.get("ataraxia_cap_pct", 45)) / 100.0,
	}


## 首领机制固定免伤状态号名单（T538/N15 填入；这些状态的 passiveHarmRe 不被清、也不吃穿透）
static var BOSS_MECH_FLAT_STATES: Array = []

static func boss_mech_flat_states() -> Array:
	if not BOSS_MECH_FLAT_STATES.is_empty():
		return BOSS_MECH_FLAT_STATES
	var arr = split_caps().get("boss_mech_flat_states", [])
	return arr if arr is Array else []


## 首领机制免伤中由状态挂上的那一份（只认名单内状态；不吃穿透）
static func boss_mech_state_flat(b, e: int) -> float:
	var ids := boss_mech_flat_states()
	if ids.is_empty() or not (b is XEnemy):
		return 0.0
	var total := 0.0
	for st in b.states():
		if not (st is Dictionary):
			continue
		var sid := int(st.get("id", 0))
		if not ids.any(func(x): return int(x) == sid):
			continue
		for m in XActor._scan(str(st.get("note", "")), "<passiveHarmRe(\\d+):\\s*([\\d.]+)>"):
			if int(m[0]) == e:
				total += float(m[1])
	return total


static func secret_slots(a, s: XState = null) -> int:
	if not (a is XActor):
		return 0
	if s == null:
		s = XState.current
	var tier := XTianqiSkills.tier_of(a, true) if (XTianqi.active(s) and XTianqiSkills.tiers_on(s)) else ""
	if tier == "":
		tier = XTier.tier_of(a)
	var base := XTianqiBalance.secret_cap(tier)
	if base <= 0:
		return 0
	return base + XTianqiSecrets.difficulty_bonus(s)


## 某一桶（或某一本书 "#id"）在这一下各池的量：skill（①，按这一招的技能类型、装备的武器类型、技能专属被动）、bonus（③）、crit（④）、element {e: ②}
static func _hit_share(by: Dictionary, b: String, hit: Dictionary) -> Dictionary:
	var skill := 0.0
	for wt in hit.wtypes:
		skill += float(by.SkETypeHarmRi.get(wt, {}).get(b, 0.0))
	for t in hit.types:
		skill += float(by.skillTypeDvup.get(str(t), {}).get(b, 0.0))
	if hit.pass_pooled:
		skill += float(by.skillPass.get(hit.skill, {}).get(b, 0.0))
	var elem := {}
	for e in by.elementAmplify:
		elem[int(e)] = float(elem.get(int(e), 0.0)) + float(by.elementAmplify[e].get(b, 0.0))
	for e in by.passiveELUP:
		elem[int(e)] = float(elem.get(int(e), 0.0)) + float(by.passiveELUP[e].get(b, 0.0))
	return {"skill": skill, "bonus": float(by.globalHarmRi.get(b, 0.0)), "crit": float(by.critHarmRi.get(b, 0.0)), "element": elem}


## 状态页常驻元素加成扣除装备分线的超额，口径和战斗一致。
static func equip_element_panel_cut(a, cache: Dictionary) -> Dictionary:
	if not EQUIP_ELEM_CAP or not split_caps_on() or not cache.has("bySource"):
		return {}
	var cap := split_cap_line("equip", "element_pct")
	if cap < 0.0:
		return {}
	var hit := {"wtypes": [], "types": [], "pass_pooled": false}
	var elem: Dictionary = _hit_share(cache.bySource, "equip", hit).element
	var cut := {}
	for e in elem:
		if float(elem[e]) > cap:
			cut[e] = float(elem[e]) - cap
	_cap_derived_elements(a, cut)
	return cut


## 一本书各池封到 ＋8% 后的量
static func _book_capped(share: Dictionary, per: float) -> Dictionary:
	var elem := {}
	for e in share.element:
		elem[e] = minf(float(share.element[e]), per)
	return {"skill": minf(share.skill, per), "bonus": minf(share.bonus, per), "crit": minf(share.crit, per), "element": elem}


## 秘籍格：取前几本（按各池封顶后最大可能贡献；书号升序定次序）。返回生效的书 ["#id", ...]
static func secret_kept(a, by: Dictionary) -> Array:
	var books: Dictionary = by.get("books", {})
	var ids := {}
	for key in books:
		for sub in books[key]:
			var row = books[key][sub]
			if row is Dictionary:
				for b in row:
					ids[b] = true
			else:
				ids[sub] = true
	if XTianqiSecrets.on():
		# 新秘籍格开着时，格数与已封状态已由 XTianqiSecrets 管住，不再用旧期三桶做截断（T446 P1-1）
		var out := []
		for b in ids:
			var bid := int(str(b).substr(1))
			if XTianqiSecrets.occupies_slot(bid) and not XTianqiSecrets.is_sealed(a, bid):
				out.append(b)
		out.sort_custom(func(x, y): return int(str(x).substr(1)) < int(str(y).substr(1)))
		return out
	var per := XTianqiBase.secret_slot(nine_cap("secret_slot"))  # 期四开着读 phase4.secret_slot
	var scored := []
	for b in ids:
		var bid := int(str(b).substr(1))
		var score := minf(_max_of(books.globalHarmRi, b), per) + minf(_max_of(books.critHarmRi, b), per)
		score += minf(maxf(maxf(_max_nested(books.skillTypeDvup, b), _max_nested(books.SkETypeHarmRi, b)), _max_nested(books.skillPass, b)), per)
		score += minf(maxf(_max_nested(books.elementAmplify, b), _max_nested(books.passiveELUP, b)), per)
		scored.append([score, bid, b])
	scored.sort_custom(func(x, y): return x[0] > y[0] or (x[0] == y[0] and x[1] < y[1]))
	return scored.slice(0, secret_slots(a)).map(func(x): return x[2])


static func _max_of(d: Dictionary, b: String) -> float:
	return float(d.get(b, 0.0))


static func _max_nested(d: Dictionary, b: String) -> float:
	var v := 0.0
	for k in d:
		v = maxf(v, float(d[k].get(b, 0.0)))
	return v


## damage._calculate：钩子之后、算乘区之前调用。扣掉这一下九线超出的部分（frame 的 normalAdd、finalAdd、criticalAdd、elementAdd），
## 记在 frame.nineCap（及 T530 各线分池裁切 frame.splitCap）。hooks＝{race, orb, suit, live, live_books}。
static func apply_nine_cap(item: Dictionary, a, frame: Dictionary, cache: Dictionary, hooks: Dictionary) -> Dictionary:
	var use_split := split_caps_on()
	var use_nine := CAP_NINE and active()
	var use_secret := SECRET_CAP and active()
	if not (use_split or use_nine or use_secret) or not a is XActor or not cache.has("bySource"):
		return {}
	var by: Dictionary = _with_live_books(cache.bySource, hooks.get("live_books", {}))
	var types := XTianqiTierDvup.types_of(a, item, hooks.get("save"))  # T939（D536）：和 XDamage 同一口径，封顶才扣得对
	var wtypes := []
	for wt in by.SkETypeHarmRi:
		if (a as XActor).equip_list().any(func(e): return e.kind == "weapon" and int(e.wtypeId) == int(wt)):
			wtypes.append(wt)
	var hit := {"types": types, "wtypes": wtypes, "skill": int(item.get("id", 0)), "pass_pooled": pool_on("POOL_SKILL_PASS")}
	var cut := {"skill": 0.0, "bonus": 0.0, "crit": 0.0, "element": {}}
	# （1）秘籍格每本每池封顶（SECRET_CAP；T687 起和九线旧顶分开）；占格、封存由 XTianqiSecrets 管
	if use_secret:
		var raw_secret := _hit_share(by, "secret", hit)
		var kept := {"skill": 0.0, "bonus": 0.0, "crit": 0.0, "element": {}}
		var per := XTianqiBase.secret_slot(nine_cap("secret_slot"))  # 期四开着读 phase4.secret_slot
		for b in secret_kept(a, by):
			var c := _book_capped(_hit_share(by.books, b, hit), per)
			for k in ["skill", "bonus", "crit"]:
				kept[k] += float(c[k])
			for e in c.element:
				kept.element[e] = float(kept.element.get(e, 0.0)) + float(c.element[e])
		for k in ["skill", "bonus", "crit"]:
			cut[k] += maxf(0.0, float(raw_secret[k]) - float(kept[k]))
		for e in raw_secret.element:
			var x := maxf(0.0, float(raw_secret.element[e]) - float(kept.element.get(e, 0.0)))
			if x > 0.0:
				cut.element[e] = x
	# （2）九线分池各线独立额度（T530：SPLIT_CAPS，与旧合用顶 CAP_NINE 并存；fabao／enhance 拆出九线合用桶单记）
	var hook_map := {
		"race": float(hooks.get("race", 0.0)),
		"orb": float(hooks.get("orb", 0.0)),
		"suit": float(hooks.get("suit", 0.0)),
		"equip": float(hooks.get("live", 0.0)),
	}
	var kept_lines := {}
	var split_cut := {}
	for b in SPLIT_BUCKETS:
		var sh := _hit_share(by, b, hit)
		sh.bonus = float(sh.bonus) + float(hook_map.get(b, 0.0))
		if use_split:
			var bc := {}
			var cs := split_cap_line(b, "skill_pct")
			if cs >= 0.0 and float(sh.skill) > cs:
				var ex := float(sh.skill) - cs
				cut.skill += ex
				sh.skill = cs
				bc["skill"] = ex
			var cb := split_cap_line(b, "bonus_pct")
			if cb >= 0.0 and float(sh.bonus) > cb:
				var ex := float(sh.bonus) - cb
				cut.bonus += ex
				sh.bonus = cb
				bc["bonus"] = ex
			var cc := split_cap_line(b, "crit_pct")
			if cc >= 0.0 and float(sh.crit) > cc:
				var ex := float(sh.crit) - cc
				cut.crit += ex
				sh.crit = cc
				bc["crit"] = ex
			var ce := split_cap_line(b, "element_pct") if (b != "equip" or EQUIP_ELEM_CAP) else -1.0
			if ce >= 0.0:
				var ecut := {}
				for e in sh.element:
					var ev := float(sh.element[e])
					if ev > ce:
						var ex := ev - ce
						cut.element[e] = float(cut.element.get(e, 0.0)) + ex
						sh.element[e] = ce
						ecut[e] = ex
				if not ecut.is_empty():
					bc["element"] = ecut
			if not bc.is_empty():
				split_cut[b] = bc
		kept_lines[b] = sh
	# （2b）T530 R2：角色自带（actor＋自己给自己的 state 合计；别人施加的 ally_state 不算，P2-6）硬顶，技能／元素每系／终伤 +30%、爆伤 +50%
	if use_split and SELF_CAP:
		var sc := _self_cap(by, hit, cut)
		if not sc.is_empty():
			split_cut["self"] = sc
	# （3）旧九线合用封顶（T687 起默认关；开着时汇总各线分池后的余量，避免重复扣减）
	if use_nine:
		var nine := {"skill": 0.0, "bonus": 0.0, "crit": 0.0, "element": {}}
		# T530 R2（核查 P2-1）：分池关着时 fabao／enhance 没有自己的额度，照合并前同记在装备里、吃旧合用顶
		for b in (NINE_BUCKETS if use_split else NINE_BUCKETS + ["fabao", "enhance"]):
			var sh: Dictionary = kept_lines.get(b, _hit_share(by, b, hit))
			nine.skill += float(sh.skill)
			nine.bonus += float(sh.bonus)
			nine.crit += float(sh.crit)
			for e in sh.element:
				nine.element[e] = float(nine.element.get(e, 0.0)) + float(sh.element[e])
		cut.skill += maxf(0.0, nine.skill - nine_cap("skill"))
		cut.bonus += maxf(0.0, nine.bonus - nine_cap("bonus"))
		var crit_cap := XTianqiBase.nine_crit_cap()  # 期四：九线爆伤合计封顶（phase4.nine_crit_dmg_cap）；关着 −1 不封
		if crit_cap >= 0.0:
			cut.crit += maxf(0.0, nine.crit - crit_cap)
		for e in nine.element:
			var x := maxf(0.0, float(nine.element[e]) - nine_cap("element"))
			if x > 0.0:
				cut.element[e] = float(cut.element.get(e, 0.0)) + x
	_cap_derived_elements(a, cut.element)
	if not split_cut.is_empty():
		frame.splitCap = split_cut
	if cut.skill == 0.0 and cut.bonus == 0.0 and cut.crit == 0.0 and cut.element.is_empty():
		return {}
	frame.normalAdd = float(frame.normalAdd) - cut.skill
	frame.finalAdd = float(frame.finalAdd) - cut.bonus
	frame.criticalAdd = float(frame.criticalAdd) - cut.crit
	for e in cut.element:
		frame.elementAdd[str(e)] = float(frame.elementAdd.get(str(e), 0.0)) - float(cut.element[e])
	frame.nineCap = cut
	return cut


## T530 R2（核查 P1-1）：角色自带 actor＋state（自己施加的状态；别人施加的在 ally_state 桶，P2-6）两桶合计按 split_caps.lines.self 封顶，超出加进 cut（就地改），返回各项扣了多少
static func _self_cap(by: Dictionary, hit: Dictionary, cut: Dictionary) -> Dictionary:
	var tot := {"skill": 0.0, "bonus": 0.0, "crit": 0.0, "element": {}}
	for b in SELF_BUCKETS:
		var sh := _hit_share(by, b, hit)
		for k in ["skill", "bonus", "crit"]:
			tot[k] += float(sh[k])
		for e in sh.element:
			tot.element[e] = float(tot.element.get(e, 0.0)) + float(sh.element[e])
	var out := {}
	for pair in [["skill", "skill_pct", 0.30], ["bonus", "bonus_pct", 0.30], ["crit", "crit_pct", 0.50]]:
		var cap := split_cap_line("self", pair[1], pair[2])
		if cap >= 0.0 and float(tot[pair[0]]) > cap + 1e-9:
			var ex := float(tot[pair[0]]) - cap
			cut[pair[0]] = float(cut[pair[0]]) + ex
			out[pair[0]] = ex
	var ce := split_cap_line("self", "element_pct", 0.30)
	if ce >= 0.0:
		var ecut := {}
		for e in tot.element:
			var ev := float(tot.element[e])
			if ev > ce + 1e-9:
				ecut[e] = ev - ce
				cut.element[e] = float(cut.element.get(e, 0.0)) + ev - ce
		if not ecut.is_empty():
			out["element"] = ecut
	return out


## T530 R2（核查 P2-2）：_scan_passive_obj 的结果整体乘 m（小猫持剑视图倍数；m＝1 原样返回）
static func _scale_scan(d: Dictionary, m: int) -> Dictionary:
	if m == 1:
		return d
	var out := {}
	for k in d:
		var v = d[k]
		if v is Dictionary:
			var sub := {}
			for kk in v:
				sub[kk] = float(v[kk]) * m
			out[k] = sub
		else:
			out[k] = float(v) * m
	return out


## T187（T185 核查 P3-1）：确认阶段归池的秘籍格那份（live_confirm_add 的 books）并进这本书的 ③，和书上别的增伤合并封顶、一起排秘籍格。
## 只在这一下的副本上加，不改被动缓存
static func _with_live_books(by: Dictionary, live_books: Dictionary) -> Dictionary:
	if live_books.is_empty():
		return by
	var out := by.duplicate()
	var books: Dictionary = by.get("books", {}).duplicate()
	var g: Dictionary = by.get("globalHarmRi", {}).duplicate()
	var bg: Dictionary = books.get("globalHarmRi", {}).duplicate()
	for key in live_books:
		g["secret"] = float(g.get("secret", 0.0)) + float(live_books[key])
		bg[key] = float(bg.get(key, 0.0)) + float(live_books[key])
	out.globalHarmRi = g
	books.globalHarmRi = bg
	out.books = books
	return out


## 虚空～风（11～15）的元素加成是 max(自身, 火～暗 2～9 里最低的一系)（XDamage.element_bonus）：照同样的取法算封顶前后，
## 差多少就扣多少（期三核查 P2③：原来只按 11～15 自己那份扣，借来的火～暗那份漏封）。cut：{元素: 扣的量}，就地改
static func _cap_derived_elements(a, cut: Dictionary) -> void:
	if cut.is_empty():
		return
	var low_raw := INF
	var low_cap := INF
	for c in [2, 3, 4, 5, 6, 7, 8, 9]:
		var own := XDamage.own_bonus(a, c)
		low_raw = minf(low_raw, own)
		low_cap = minf(low_cap, own - float(cut.get(c, 0.0)))
	for e in [11, 12, 13, 14, 15]:
		var own := XDamage.own_bonus(a, e)
		var x := maxf(own, low_raw) - maxf(own - float(cut.get(e, 0.0)), low_cap)
		if x > 0.0:
			cut[e] = x
		else:
			cut.erase(e)


## 钩子帧里种族祝福、宝珠共鸣写进③（finalAdd add）的量
static func hook_bonus(trace: Array, module: String) -> float:
	var v := 0.0
	for t in trace:
		if str(t.get("module", "")) != module:
			continue
		for op in t.get("ops", []):
			if op is Dictionary and str(op.get("field", "")) == "finalAdd" and str(op.get("op", "")) == "add":
				v += float(op.get("value", 0.0))
	return v


## 属性 ＋30%（XActor.param_rate 里乘）：九线来的属性倍率合计超过 ＋30% 时扣掉超出的部分。
## 口径跟实际一致（期三核查 P2②）：特性 21 在 XBattler.traits_pi 里是加算（1＋Σ(v−1)），原版套装属性倍率在外面另乘。
## 九线的份：符文之语、成长装备整件的特性 21；别的装备上宝珠镶进去的特性 21（XOrbs 打的 _codexOrb 标记）；套装倍率 (suit−1)。
## 超出的先从特性那份扣、不够再从套装那份扣；base＝不含套装的特性倍率（super.param_rate）。返回要再乘的系数。
static func param_cap(a, i: int, base: float, suit_rate: float) -> float:
	var use_split := split_caps_on()
	var use_nine := CAP_NINE and active()
	if not (use_split or use_nine) or not a is XActor:
		return 1.0
	var orb_traits := 0.0
	var rw_traits := 0.0
	var hub_traits := 0.0
	var eq_traits := 0.0
	# 同族宝珠超过上限丢掉的那几颗（XActor.all_traits 经 XOrbs.filter_traits 不算），这里也不算（复核 P1）。
	# T550（T518 复核 P3-5）：先滤普通坐骑再调 cap_drops（同 XTianqiGear.stat_list），避免老档坐骑镶高阶同族珠少计 1 件
	var dm := _dropped_orbs_map(a as XActor)
	for eq in (a as XActor).stat_equips():
		var bkt := bucket_of(eq)
		var rw_param := 0.0
		if REBUILD_SOURCES and bkt == "runeword":
			for rt in _runeword_template(eq).get("traits", []):
				if rt is Dictionary and int(rt.get("code", 0)) == 21 and int(rt.get("dataId", -1)) == i:
					rw_param += (float(rt.get("value", 1.0)) - 1.0) * XTianqiOrbs.sword_mult(eq)  # T530 R2（P2-2）：持剑视图 21 号特性按倍数翻
		var non_orb := 0.0
		for t in eq.get("traits", []):
			if t.has("_codexOrb"):
				if _orb_trait_dropped(eq, t, dm):
					continue
				if int(t.get("code", 0)) == 21 and int(t.get("dataId", -1)) == i:
					orb_traits += float(t.get("value", 1.0)) - 1.0
				continue
			if int(t.get("code", 0)) == 21 and int(t.get("dataId", -1)) == i:
				non_orb += float(t.get("value", 1.0)) - 1.0
		if bkt == "hubris":
			hub_traits += non_orb
		elif bkt == "runeword":
			if REBUILD_SOURCES:
				rw_traits += rw_param
				if _base_gear_bucket(eq) == "equip":
					eq_traits += non_orb - rw_param
				elif _base_gear_bucket(eq) == "hubris":
					hub_traits += non_orb - rw_param
			else:
				rw_traits += non_orb
		elif bkt == "equip":
			eq_traits += non_orb
	eq_traits += XTianqiSuitFixed.param_rate(a, i) - 1.0  # 2E 单件套属性倍率归固定词条 equip 额度（T672）
	var split_cut_t := 0.0
	if use_split:
		var eq_cap := split_cap_line("equip", "param_pct", 0.10)
		if eq_cap >= 0.0 and eq_traits > eq_cap:
			split_cut_t += eq_traits - eq_cap
			eq_traits = eq_cap
		var hub_cap := split_cap_line("hubris", "param_pct", 0.30)
		if hub_cap >= 0.0 and hub_traits > hub_cap:
			split_cut_t += hub_traits - hub_cap
			hub_traits = hub_cap
	var from_traits := rw_traits + hub_traits + orb_traits
	var nine_cut_t := 0.0
	var nine_cut_s := 0.0
	if use_nine:
		var excess := from_traits + (suit_rate - 1.0) - nine_cap("param")
		if excess > 0.0:
			nine_cut_t = minf(excess, maxf(0.0, from_traits))
			nine_cut_s = excess - nine_cut_t
	var cut_t := split_cut_t + nine_cut_t
	var cut_s := nine_cut_s
	if cut_t <= 0.0 and cut_s <= 0.0:
		return 1.0
	var f := 1.0
	if base > 0.0 and cut_t > 0.0:
		f *= maxf(0.0, base - cut_t) / base
	if suit_rate > 0.0 and cut_s > 0.0:
		f *= maxf(0.0, suit_rate - cut_s) / suit_rate
	return f


# ---- T530：免疫折抗、自动回复分线封顶、旧百分比穿透 4:1 转无视防御（v0.16 六.4 / 九.7甲·9甲·19·21② / 附表二）----

## 构建装备同族超上限丢弃宝珠的查找表（和 param_cap／XTianqiGear.stat_list 同口径：天启篇坐骑表生效时先滤普通坐骑，避免老档坐骑高阶珠占名额）
static func _dropped_orbs_map(a: XActor) -> Dictionary:
	var eqs: Array = a.equips.filter(func(e): return e is Dictionary and not (e as Dictionary).is_empty() and not (XTianqiGear.mount_on() and XTianqiGear.plain_mount(e)))
	var drops := XOrbs.cap_drops(eqs)
	var dropped := {}
	for d in drops:
		for eq0 in eqs:
			if str(eq0.get("instanceId", "")) != "" and (eq0.get("traits", []) as Array).any(func(t): return is_same(t, d)):
				dropped["%s|%s|%d" % [str(eq0.instanceId), str(d.get("_codexOrb", "")), int(d.get("dataId", -1))]] = true
	return {"drops": drops, "dropped": dropped}


static func _orb_trait_dropped(eq: Dictionary, t: Dictionary, dm: Dictionary) -> bool:
	if not t.has("_codexOrb"):
		return false
	if (dm.drops as Array).any(func(d): return is_same(d, t)):
		return true
	var iid := str(eq.get("instanceId", ""))
	return iid != "" and (dm.dropped as Dictionary).has("%s|%s|%d" % [iid, str(t._codexOrb), int(t.get("dataId", -1))])


## 天启篇我方角色元素有效度（XBattler.element_rate 调；西游档／ELEM_RESIST_CAP 关不走）：
## - 4 件整系免疫武器（94、2021、2022、2023，及其余装备级 value<=0 的常驻免疫）折成该系 −30%（0.70）
## - 固定词条装备来源的同系元素抗性合计封在 −30%（最低 0.70），易伤（>1）照加
## - T693（Kyo 12-04 事项 98 拍 T536 拍板卡甲）：本体＋职业＋被动 passiveELEM（含无自动解除的常驻免疫状态，如夏娜 2543）
##   合成自带有效度，每系最低 0.90（最多 −10%，常驻免疫／近免疫压到 0.90、易伤照留），和装备一路相乘；天启篇我方不读元素吸收
## - 仅真正有回合／行动解除（autoRemovalTiming∈{1,2} 且 maxTurns>0）的限时无敌／免疫状态（如佛祖金身 1375）保留 0；非 0 状态沿用加算叠在装备×自带之后
static func actor_element_rate(a: XActor, e: int) -> float:
	var imm: Dictionary = split_caps().get("immunity_fold", {}) if split_caps().get("immunity_fold") is Dictionary else {}
	var fold_res := float(imm.get("resist_pct", 30)) / 100.0
	var fixed_cap := split_cap_line("equip", "element_resist_pct", 0.30)
	if fixed_cap < 0.0:
		fixed_cap = 0.30
	var self_cap := split_cap_line("self", "element_resist_pct", 0.10)
	if self_cap < 0.0:
		self_cap = 0.10
	var self_floor := maxf(0.0, 1.0 - self_cap)
	var dm := _dropped_orbs_map(a)
	var actor_obj := XTianqiSkills.actor_trait_obj(a, a.data())
	var cls_obj := a.class_data()
	var gear_res := 0.0
	var gear_weak := 0.0
	var self_delta := 0.0
	var self_imm := false
	var state_delta := 0.0
	for o in a.trait_objects():
		if not (o is Dictionary):
			continue
		var is_gear: bool = o.has("kind") and str(o.kind) in ["weapon", "armor"]
		var is_fixed_st: bool = not is_gear and o.has("id") and not o.has("stypeId") and not is_same(o, actor_obj) and not is_same(o, a.data()) and not is_same(o, cls_obj) and XTianqiSuitFixed.ids(a, "states").has(int(o.id))
		var is_self: bool = not is_gear and not is_fixed_st and (is_same(o, actor_obj) or is_same(o, a.data()) or is_same(o, cls_obj))
		for t in o.get("traits", []):
			if not (t is Dictionary) or int(t.get("code", 0)) != XBattler.TRAIT_ELEMENT_RATE or int(t.get("dataId", 0)) != e:
				continue
			if is_gear and _orb_trait_dropped(o, t, dm):
				continue
			var v := float(t.get("value", 1.0))
			if is_gear or is_fixed_st:
				if v <= 0.0:
					v = 1.0 - fold_res
				if v < 1.0:
					gear_res += 1.0 - v
				elif v > 1.0:
					gear_weak += v - 1.0
			elif is_self:
				if v <= 0.0:
					self_imm = true  # 本体／职业常驻免疫压进自带线 0.90，不直接免疫
				else:
					self_delta += v - 1.0
			else:
				if v <= 0.0:
					var timed: bool = int(o.get("autoRemovalTiming", 0)) in [1, 2] and int(o.get("maxTurns", 0)) > 0
					if timed:
						return 0.0  # 仅真正有回合／行动解除的限时无敌／免疫状态保留 0
					self_imm = true  # 无自动解除的常驻／开战被动免疫（如夏娜 2543）收进自带线吃 0.90 封顶
				else:
					state_delta += v - 1.0
	for p in a.passive_element_values(e):
		var pv := float(p)
		if pv <= 0.0:
			self_imm = true
		else:
			self_delta += pv - 1.0
	var eff_gear_res := minf(fixed_cap, gear_res)
	var gear_rate := maxf(0.0, 1.0 - eff_gear_res + gear_weak)
	var self_rate := self_floor if self_imm else maxf(self_floor, 1.0 + self_delta)
	return XYomiJingliu.element_rate(a, e, maxf(0.0, gear_rate * self_rate + state_delta))


## 天启篇我方每回合自动回复分线封顶（XTianqiAffixBattle.xparam(a, 7, value) 调；九.7甲）：
## 词条 ≤15% ＋ 长生宝珠 ≤45%（Kyo 11-26 事项81：五阶每颗 15%、三颗封顶 45%；原九.7甲为 9%）＋ 回复套（全身只算一套）≤5% ＋ 恢复光环 ≤6% ＋ 角色自带 ≤10% ＝ 合计 ≤81%；
## 负再生（中毒／灼烧／流血等）完整保留、不折。心之钢回合末是另一路，不经这里。
static func cap_actor_hrg(a: XActor, base_v: float, affix_hrg_pct: float, suit_hrg_pct: float, aura_hrg_pct: float) -> float:
	var cap_affix := split_cap_regen("affix_pct", 15.0)
	var cap_orb := split_cap_regen("orb_pct", 45.0)
	var cap_suit := split_cap_regen("suit_pct", 5.0)
	var cap_aura := split_cap_regen("aura_pct", 6.0)
	var cap_actor := split_cap_regen("actor_pct", 10.0)
	var cap_total := split_cap_regen("total_pct", 81.0)
	var dm := _dropped_orbs_map(a)
	var neg_sum := 0.0
	var orb_pos := 0.0
	var suit_pos_orig := maxf(0.0, XEquipSuits.value(a, "xparam", 7, false) / 100.0)
	for o in a.trait_objects():
		if not (o is Dictionary):
			continue
		var is_gear: bool = o is Dictionary and o.has("kind") and str(o.kind) in ["weapon", "armor"]
		var is_suit_st: bool = not is_gear and bucket_of(o, a) == "suit"
		for t in o.get("traits", []):
			if not (t is Dictionary) or int(t.get("code", 0)) != XBattler.TRAIT_XPARAM or int(t.get("dataId", -1)) != 7:
				continue
			if is_gear and _orb_trait_dropped(o, t, dm):
				continue
			var tv := float(t.get("value", 0.0))
			if tv < 0.0:
				neg_sum += tv
			elif tv > 0.0:
				if is_gear and t.has("_codexOrb"):
					orb_pos += tv
				elif is_suit_st:
					suit_pos_orig += tv
	var actor_pos := maxf(0.0, base_v - neg_sum - orb_pos - suit_pos_orig)
	var c_affix := minf(maxf(0.0, affix_hrg_pct) / 100.0, cap_affix)
	var c_orb := minf(orb_pos, cap_orb)
	var c_suit := minf(suit_pos_orig + maxf(0.0, suit_hrg_pct) / 100.0, cap_suit)
	var c_aura := minf(maxf(0.0, aura_hrg_pct) / 100.0, cap_aura)
	var c_actor := minf(actor_pos, cap_actor)
	var pos_total := minf(c_affix + c_orb + c_suit + c_aura + c_actor, cap_total)
	return pos_total + neg_sum


## T530（九.9 甲 / 附表二 / 21②）：我方打敌人时的无视防御合计与封顶：
## - 牌局开（XTianqiElements.deck_on()）时旧百分比穿透按 4:1 转无视防御，上限 15%；牌局关时不换算（留给旧抗性穿透）
## - 与种族无视防御（妖族／神族）、狂妄／杰作无我物防穿透、T764 秘锋宝珠共鸣无视双防相加封顶：上限 40%（穿杰作无我 45%）
## - 角色技能机制自带的无视防御（五条悟、宿傩、逆骨等非额度来源）按原倍率保留，不被 40%/45% 误截
static func def_ignore_summary(a, b, element: int, frame: Dictionary, trace: Array, facts: Dictionary, item: Dictionary = {}, options: Dictionary = {}) -> Dictionary:
	var p_raw := maxf(0.0, float(frame.physicalDefenseRate))
	var m_raw := maxf(0.0, float(frame.magicalDefenseRate))
	if not (no_enemy_flat_mit_on() and a is XActor and b is XEnemy):
		return {"active": false, "eff_p_rate": p_raw, "eff_m_rate": m_raw}
	var cfg := def_ignore_cfg()
	var race_p_rate := 1.0
	var race_m_rate := 1.0
	var hubris_p_rate := 1.0
	for t in trace:
		var mod := str(t.get("module", ""))
		var ops: Array = t.get("ops", [])
		if mod == "race-blessings":
			for op in ops:
				if op is Dictionary and str(op.get("op", "")) == "mul":
					var f := str(op.get("field", ""))
					if f == "physicalDefenseRate":
						race_p_rate *= float(op.get("value", 1.0))
					elif f == "magicalDefenseRate":
						race_m_rate *= float(op.get("value", 1.0))
		elif mod == "actor-modules":
			var tags: Array = facts.get("actorModules", {}).get("tags", [])
			for idx in ops.size():
				var op = ops[idx]
				if idx < tags.size() and str(tags[idx]) == "hubris" and op is Dictionary and str(op.get("op", "")) == "mul" and str(op.get("field", "")) == "physicalDefenseRate":
					hubris_p_rate *= float(op.get("value", 1.0))
	var race_p_ign := clampf(1.0 - race_p_rate, 0.0, 1.0)
	var race_m_ign := clampf(1.0 - race_m_rate, 0.0, 1.0)
	var hubris_p_ign := clampf(1.0 - hubris_p_rate, 0.0, 1.0)
	var orb_ign := XTianqiOrbSets.def_ignore_rate(a, element, item, options)
	var breaker_ign := XTianqiBreaker.def_ignore_rate(a, b, item, options) + XTianqiAbyssWeapons.def_ignore_rate(a, b, item, options)  # T773 C2：破印兵器无视防御；T931 裂垒（计入总上限）
	var denom_p := race_p_rate * hubris_p_rate
	var non_q_p := 0.0 if p_raw <= 0.0 else (p_raw / denom_p if denom_p > 1e-9 else 1.0)
	var non_q_m := 0.0 if m_raw <= 0.0 else (m_raw / race_m_rate if race_m_rate > 1e-9 else 1.0)
	var pen_ignore := 0.0
	if XTianqiElements.deck_on() and element > 0:
		var pct := maxf(0.0, float(a.passive_cache().get("penetratePercent", {}).get(element, 0.0)))
		pen_ignore = minf(pct / (100.0 * float(cfg.ratio)), float(cfg.pen_cap))
	var cap := float(cfg.ataraxia_cap) if XHubris.is_ataraxia(XHubris.gear(a)) else float(cfg.total_cap)
	var base_p := minf(cap, pen_ignore + race_p_ign + hubris_p_ign + breaker_ign)
	var base_m := minf(cap, pen_ignore + race_m_ign + breaker_ign)
	var quota_p := minf(cap, pen_ignore + race_p_ign + hubris_p_ign + breaker_ign + orb_ign)
	var quota_m := minf(cap, pen_ignore + race_m_ign + breaker_ign + orb_ign)
	var orb_eff_p := maxf(0.0, quota_p - base_p)
	var orb_eff_m := maxf(0.0, quota_m - base_m)
	var cap_p := orb_ign > 0.0 and (pen_ignore + race_p_ign + hubris_p_ign + breaker_ign + orb_ign) > cap + 1e-9
	var cap_m := orb_ign > 0.0 and (pen_ignore + race_m_ign + breaker_ign + orb_ign) > cap + 1e-9
	var mode_s := str(frame.get("mode", ""))
	var orb_capped := cap_p if mode_s == "physical" else (cap_m if mode_s == "magical" else (cap_p or cap_m))
	return {
		"active": true,
		"pen": pen_ignore,
		"race_p": race_p_ign,
		"race_m": race_m_ign,
		"hubris": hubris_p_ign,
		"orb_p": orb_ign,
		"orb_m": orb_ign,
		"orb_eff_p": orb_eff_p,
		"orb_eff_m": orb_eff_m,
		"orb_capped_p": cap_p,
		"orb_capped_m": cap_m,
		"orb_capped": orb_capped,
		"cap": cap,
		"quota_p": quota_p,
		"quota_m": quota_m,
		"eff_p_rate": maxf(0.0, non_q_p * (1.0 - quota_p)),
		"eff_m_rate": maxf(0.0, non_q_m * (1.0 - quota_m)),
	}


# ---- 五池明细（第四节第 1 条；T530 补 T529 P2-1 suit_mult 与 splitCap；T675 核查 P3-3 补 rw_mult／rw_guard）----
## element_pool＝(1＋自身元素增幅＋elementAdd)（不含 elementMultiplier），其余照 damage._calculate 那一行的值
static func pools(frame: Dictionary, element: int, element_pool: float, normal: float, crit: float, tier: float, race: float, independent: float, suit_mult: float = 1.0, rw_mult: float = 1.0, rw_guard: float = 1.0) -> Dictionary:
	var out := {"pools": {"skill": normal, "element": element_pool, "bonus": maxf(0.0, 1.0 + float(frame.finalAdd)), "crit": crit, "tier": tier},
		"residual": {"skillMultiplier": float(frame.skillMultiplier), "elementMultiplier": float(frame.elementMultiplier.get(str(element), 1.0)),
			"finalMultiplier": maxf(0.0, float(frame.finalMultiplier)), "race": race, "independent": independent,
			"suitMultiplier": suit_mult, "runewordMultiplier": rw_mult, "runewordGuardMultiplier": rw_guard,
			"physicalDamageMultiplier": float(frame.physicalDamageMultiplier), "magicalDamageMultiplier": float(frame.magicalDamageMultiplier)}}
	if frame.has("nineCap"):
		out["nineCap"] = frame.nineCap  # 「九线封顶」：这一下各池扣掉的量（期三）
	if frame.has("splitCap"):
		out["splitCap"] = frame.splitCap  # 「九线分池」：这一下各线各自扣掉的量（T530）
	return out
