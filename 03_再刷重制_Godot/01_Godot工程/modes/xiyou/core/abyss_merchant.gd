class_name XAbyssMerchant
extends RefCounted
## 【cc·八戒·未经审查】深渊／不朽商人（正式西游 v0.30 起 installAbyssMerchantRuntime，CodexAbyssMerchant v30；数据 db/CodexMerchants.json）。
## - 每张商人路线地图（routes）在 Game_Map.setup 时开新一轮 {sequence（全局递增）, claimed, appeared, used, seed}（$gameMap._merchantRun29，这里在 XState.flags）。
## - 开战（BattleManager.startBattle 包装）记本场：地图、敌群是否在路线的 troops 里、身份、本轮序号；endBattle 记胜负（不进存档，同原版闭包变量）。
## - complete（CE1439 末条 355）：本轮没领过、本场胜利且敌群合格、还在同一张图同一轮 → 领点（reward 10）记到身份键上（点数账 $gameSystem._codexMerchants29）；
##   出现＝该身份已连续 pity−1 次没出现，或 Math.random < encounterRate（0.5）；提示「获得本副本战利品点＋10。（深渊商人出现了。）」，出现就打开商人。
## - 身份键：未知存在地图（云裳 unknownBattles）按来源地图分开（「:from:来源」，没有来源用「legacy-变量107」），不朽通关是「immortal:」，其余「abyss:」。
## - hasMerchant：本轮已领且出现 → 商人事件（备注 <CodexMerchant29>）第 2 页成立，不看页面条件（MVEvent._find_page）。
## - draw(档位, 分组)：本轮种子＋已抽次数×104729 的线性同余随机数，先等概率选基础装备、再选本档类别的特效（同库优先），
##   照 DreamX 生成一件必带这条前缀的独立装备，扣点、次数＋1；每轮最多 visitLimit（3）次。出错照原版的提示文字。
## MERCHANT29_FIX（MVEvent，O-286）：新源 v0.62.12 的 33 条 355 把 parameters 存成字符串，原版只 eval 第一个字符，complete 与 openCurrent
## 从不生效（v0.62.13 正式 MOD 已修）；默认按修好的跑，false 回到 v0.62.12 原版（商人永不出现）。

## 按层合账（T224，Kyo 11-18「同一层深渊战利点不再分 boss 计算」；11-19 改每层两份，O-603）：同一层塔里分两份战利品点——
## 深渊一份「layer:层:abyss」（同层各张深渊图共用，如 13 层的 37、38）、未知存在一份「layer:层:unknown」（同层未知存在图，普通和不朽共用，
## 如 152）；只有一张图的层照样按这张图是哪种记。领点、出现保底、商人抽取都按所属那份算，两份互不相通。
## 旧存档里按图／来源／不朽分开的点数，第一次读账时并进对应那份（记在账本 merged 里，每个旧键只并一次）。
## false＝回到原版：每张图、未知存在按来源、不朽另算（已并过的点数不拆回）。
static var LAYER_LEDGER := true
## 地图 → 层（MapInfos 的父链：各深渊挂在哪一层下面；天之上三图合一层；159 单独一张图）
const LAYERS := {37: "13", 38: "13", 152: "13", 50: "15", 51: "15", 160: "15", 52: "17", 53: "17", 161: "17",
	56: "19", 57: "19", 58: "19", 59: "19", 162: "19", 107: "天之上", 110: "天之上", 113: "天之上",
	164: "20", 165: "20", 176: "20", 167: "22", 168: "22", 141: "22", 174: "24", 177: "24", 175: "25",
	184: "26", 223: "26", 211: "28", 210: "28", 216: "29", 159: "159"}

## 按难度、出现概率给点（T224，Kyo 11-19 定 C 方案，O-603，随 LAYER_LEDGER）：同层高难恒多于低难，红柱越少见差距越大，
## 每层按两档出现概率算的期望正好 10（商人 30／90／150 档价不动）。高难＝深渊图是云裳未知存在表里的不朽来源图
## （XYunshangOrders.UNKNOWN 各图的 immortal，如 13 层的 38），未知存在是不朽通关；其余为低难。
## 出现概率（原版各层首领通关事件先掷变量 106＝1 出门，再掷 107 选图；19 层先掷 136 选一对）：13 层高难 1/3 → 低 8、高 14；
## 15～22 层高难 2/3 → 低 8、高 11。同层未知存在两档入口率相同，不朽率＝本层高难图率，用同一行。
## 表外的层（天之上不分高低、单图层、只有不朽的未知存在）每场 REWARD_FLAT。false＝每场照原版 reward（10）。
static var TIERED_REWARD := true
## 层 → [低难, 高难]
const REWARDS := {"13": [8, 14], "15": [8, 11], "17": [8, 11], "19": [8, 11], "20": [8, 11], "22": [8, 11]}
const REWARD_FLAT := 10

## T621（Kyo 11-28「深渊商人强制跳出来影响体验」）：原版 complete 末尾商人一出现就 openCurrent 直接弹出商人界面（v0.62.12
## installAbyssMerchantRuntime.js 第 31 行），打完首领连着被拉进商店。改成只提示「出现了」、商人事件照旧在图上出现（第 2 页），
## 玩家自己走过去对话才打开（商人第 2 页本来就是 openCurrent）。本轮这张图里商人一直在，离开这张图才走。
## false＝回到原版：出现就直接弹出商人界面。
static var NO_FORCE_OPEN := true

## T621（Kyo 11-28「深渊商人位置可能不对」）：逐图核过站位（游戏自己的通行判断，从首领格出发走得到哪里），这几张原版把商人摆在
## 墙里：174、184、211、216（39×35 十字图，原 (13,20) 站在左下墙沿上、只有北面一格挨得到）、177、210、223（19×19 菱形图，原 (13,17)
## 整个埋在墙里、四面都走不到）。挪到同形状别的深渊图商人的位置：十字图 (16,14)、菱形图 (4,7)，四面通行同那些图。
## 175（71×45 多房间，原 (13,20) 也埋在墙里）随 EXTRA_ROUTES 补上商人后挪到 EV006 首领那间屋右下角 (10,22)，不挡路、两面走得到
## （175 商人出现时当场打开，见 EXTRA_ROUTES）。其余 24 张原位能走到、不挡路、不站传送点，不动。
## false＝回到原版站位。
static var MOVE_STUCK := true
const STUCK_POS := {174: [Vector2i(13, 20), Vector2i(16, 14)], 184: [Vector2i(13, 20), Vector2i(16, 14)],
	211: [Vector2i(13, 20), Vector2i(16, 14)], 216: [Vector2i(13, 20), Vector2i(16, 14)],
	177: [Vector2i(13, 17), Vector2i(4, 7)], 210: [Vector2i(13, 17), Vector2i(4, 7)], 223: [Vector2i(13, 17), Vector2i(4, 7)],
	175: [Vector2i(13, 20), Vector2i(10, 22)]}


## T621（Kyo 11-28 定）：53、107、110、113、175 五张商人路线图（CodexMerchants 里有路线、商人事件、敌群表）原版首领事件不调 CE1439，
## complete 从不执行、商人从不出现。开着时载入地图数据时给首领事件那页补一条 complete（XDB.map → patch_map），跟别的深渊图一样：
## 同一套出现率与保底、按层合账、按难度给点、不强制弹出。补在哪：53 照 37 的次序放在 CE1438 之后（「前往未知存在」选完之后，
## 选了去未知存在就换图、不领点，同 37）；107、110、113 放在首领战之后（这三张没有去未知存在的选项，也不调 CE1438）。
## 175（25 层）十个首领事件打完当场就要选「前往未知存在／否」，两头都换图，人留不下，所以补在战斗之后、选项之前，商人出现时
## 照原版当场打开（关掉再选去向）；只补商人这一条，CE1439 别的奖励（肝帝积分券等）不补。启封五张都跑整份 CE1439（T928，extra_reward）。
## false＝不补（原版：这五张图商人从不出现）。
static var EXTRA_ROUTES := true
const EXTRA_JS := "CodexAbyssMerchant.completeExtra(this);"
const EXTRA_JS_OPEN := "CodexAbyssMerchant.completeExtra(this,'open');"
## 图 → [[事件, 页], …]（首领战那页）
const EXTRA_PAGES := {53: [[5, 1]], 107: [[5, 1]], 110: [[5, 1]], 113: [[5, 1]],
	175: [[3, 0], [4, 0], [5, 0], [6, 0], [7, 0], [8, 0], [9, 0], [10, 0], [11, 0], [30, 0]]}


## XDB.map 载入时补 complete（每份地图数据只补一次；找不到插入点就不动）
static func patch_map(map_id: int, data) -> void:
	if not EXTRA_ROUTES or not EXTRA_PAGES.has(map_id) or not data is Dictionary:
		return
	var events: Array = data.get("events", [])
	for pair in EXTRA_PAGES[map_id]:
		var eid: int = pair[0]
		if eid >= events.size() or not events[eid] is Dictionary or int(pair[1]) >= (events[eid].pages as Array).size():
			continue
		var list: Array = events[eid].pages[pair[1]].list
		if list.any(func(c): return int(c.code) == 355 and str(c.parameters[0]).begins_with("CodexAbyssMerchant.completeExtra")):
			continue
		var at := _extra_index(list)
		if at < 0:
			continue
		var js := EXTRA_JS_OPEN if map_id == 175 else EXTRA_JS
		list.insert(at, {"code": 355, "indent": int(list[at - 1].indent), "parameters": [js]})


## 插在哪：有 CE1438 就紧跟其后；否则跟在最后一场战斗后面（战斗带胜负分支时跟在分支收尾 412 之后，否则紧跟 301）
static func _extra_index(list: Array) -> int:
	for i in list.size():
		if int(list[i].code) == 117 and int(list[i].parameters[0]) == 1438:
			return i + 1
	var last := -1
	for i in list.size():
		if int(list[i].code) == 301:
			last = i
	if last < 0:
		return -1
	var ind := int(list[last].indent)
	if ind == 0 or last + 1 >= list.size() or int(list[last + 1].code) != 0:
		return last + 1
	# 301 在条件分支里（111 … 0 412）：跳到包它的那个分支收尾 412 之后
	for i in range(last + 1, list.size()):
		if int(list[i].code) == 412 and int(list[i].indent) == ind - 1:
			return i + 1
	return -1


## 商人事件该站哪：卡墙里的那几张给新位置；不是商人、不在表里或开关关着返回 (-1,-1)（照数据原位）
static func fixed_pos(map_id: int, ev: Dictionary) -> Vector2i:
	if not MOVE_STUCK or not STUCK_POS.has(map_id) or not str(ev.get("note", "")).contains("<CodexMerchant29>"):
		return Vector2i(-1, -1)
	var row: Array = STUCK_POS[map_id]
	return row[1] if Vector2i(int(ev.get("x", -1)), int(ev.get("y", -1))) == row[0] else Vector2i(-1, -1)


const RUN_FLAG := "_merchantRun29"
const LEDGER_FLAG := "_codexMerchants29"
const LABELS := ["Mod特效", "神话特效", "混沌神话特效"]
const CATEGORIES := ["mod", "mythic", "chaos"]

## 本场战斗（原版闭包变量 battle）：{map, troop, eligible, identity, won, run}；不在路线地图开战为空
static var battle: Dictionary = {}
## 商人界面开着（M.active）
static var active := false


static func config() -> Dictionary:
	var c = XDB.table("CodexMerchants")
	return c if c is Dictionary else {}


static func route(map_id: int) -> Dictionary:
	return XTianqiAbyss.route(map_id, config().get("routes", {}).get(str(map_id), {}))


## T928：启封执行补的那条时跑整份 CE1439（肝帝积分券、首领熟练度、残片，末条就是领深渊点和商人），同别的深渊图。
## 175 打完当场问去向、人留不下，所以商人在问去向之前当场打开（opens_at_once）。西游档照旧只补商人这一条
const REWARD_EVENT := 1439


static func extra_reward(s: XState, js: String) -> bool:
	return EXTRA_ROUTES and (js == EXTRA_JS or js == EXTRA_JS_OPEN) and XTianqi.active(s)


## T928（启封）：打赢后选「前往未知存在」，原版在 CE1439 之前就换了图，刚打完这张的深渊点丢了。换图前只把点领了
## （人要走，不掷商人、不动保底）；未知存在那份打赢后照领。已领过、没打赢、不是从深渊去未知存在的都不动
static func before_transfer(interp, to: int) -> void:
	var s := XState.current
	if XTianqi.active(s) and is_unknown(to) and not is_unknown(int(s.map_id)):
		await complete(s, interp, false, true)


## 商人出现时要不要当场打开（启封 175）
static func opens_at_once(s: XState) -> bool:
	return EXTRA_ROUTES and int(s.map_id) == 175 and XTianqi.active(s)


static func ledger(s: XState) -> Dictionary:
	if not s.flags.get(LEDGER_FLAG) is Dictionary:
		s.flags[LEDGER_FLAG] = {"sequence": 0, "balances": {}, "misses": {}}
	var l: Dictionary = s.flags[LEDGER_FLAG]
	if LAYER_LEDGER:
		merge_layers(l)
	return l


## 本层这张图记哪一份：layer:层:abyss／layer:层:unknown；不在层表里返回空
static func layer_key(map_id: int) -> String:
	if not LAYERS.has(map_id):
		return ""
	return "layer:%s:%s" % [LAYERS[map_id], "unknown" if is_unknown(map_id) else "abyss"]


## 旧键（abyss:地图[:from:来源]、immortal:地图[:from:来源]）→ 所属那份的层键；认不出的地图返回空（不动）
static func layer_key_of(old_key: String) -> String:
	var parts := old_key.split(":")
	if parts.size() < 2 or not (parts[0] == "abyss" or parts[0] == "immortal") or not parts[1].is_valid_int():
		return ""
	return layer_key(int(parts[1]))


## 高难的深渊图：未知存在表里各图的不朽来源
static func high_abyss(map_id: int) -> bool:
	return XYunshangOrders.UNKNOWN.values().any(func(r): return (r.get("immortal", []) as Array).has(map_id))


## 这一场领多少点：按层表取低／高难，表外的层 REWARD_FLAT；关掉时照配置 reward
static func reward_of(who: Dictionary) -> int:
	if LAYER_LEDGER and TIERED_REWARD and who.has("high"):
		var row: Array = REWARDS.get(str(LAYERS.get(int(who.get("map", 0)), "")), [])
		return int(row[1 if bool(who.high) else 0]) if row.size() == 2 else REWARD_FLAT
	return int(config().get("reward", 10))


## 点数名（提示文字用）
static func points_name(key: String) -> String:
	if not LAYER_LEDGER:
		return "本副本战利品点"
	return "本层未知存在战利品点" if ledger_key(key).ends_with(":unknown") else "本层深渊战利品点"


## 把账本里的旧键并进层键：点数相加，保底计数取大；并过的记进 merged（旧键→点数），旧键删掉
static func merge_layers(l: Dictionary) -> void:
	var bal: Dictionary = l.get("balances", {})
	var miss: Dictionary = l.get("misses", {})
	var olds := []
	for k in bal.keys() + miss.keys():
		if not olds.has(k) and layer_key_of(str(k)) != "":
			olds.append(k)
	if olds.is_empty():
		return
	if not l.get("merged") is Dictionary:
		l.merged = {}
	for k in olds:
		var to := layer_key_of(str(k))
		if bal.has(k):
			bal[to] = int(bal.get(to, 0)) + int(bal[k])
			l.merged[k] = int(l.merged.get(k, 0)) + int(bal[k])
			bal.erase(k)
		if miss.has(k):
			miss[to] = maxi(int(miss.get(to, 0)), int(miss[k]))
			miss.erase(k)


static func run(s: XState):
	var r = s.flags.get(RUN_FLAG)
	return r if r is Dictionary else null


## Game_Map.setup 包装（换图时，见 XMapScene._load_map）
static func on_map_setup(s: XState, from: int, to: int) -> void:
	if from == to:
		return
	if not route(to).is_empty():
		var l := ledger(s)
		l.sequence = int(l.sequence) + 1
		s.flags[RUN_FLAG] = {"sequence": l.sequence, "claimed": false, "appeared": false, "used": 0,
			"seed": floori(MVEventCore.random_float(s) * 0x7fffffff)}
	else:
		s.flags.erase(RUN_FLAG)


static func is_unknown(map_id: int) -> bool:
	return XYunshangOrders.UNKNOWN.has(map_id)


static func identity(s: XState, troop: int) -> Dictionary:
	var id := int(s.map_id)
	var origin = s.flags.get(XYunshangOrders.ORIGIN_FLAG)
	if origin == null:
		origin = s.unknown_origin
	var unknown := is_unknown(id)
	var immortal := unknown and XYunshangOrders.immortal_clear(s, troop)
	var key := ("immortal:" if immortal else "abyss:") + str(id)
	if LAYER_LEDGER and LAYERS.has(id):
		return {"key": layer_key(id), "kind": "不朽商人" if immortal else "深渊商人", "map": id,
			"high": immortal if unknown else high_abyss(id)}
	if unknown:
		key += ":from:" + (("legacy-" + str(int(s.variable(107)))) if origin == null else str(int(origin)))
	return {"key": key, "kind": "不朽商人" if immortal else "深渊商人", "map": id}


## BattleManager.startBattle 包装
static func battle_started(s: XState, troop: int) -> void:
	var r := route(int(s.map_id))
	if r.is_empty():
		battle = {}
		return
	var cur = run(s)
	battle = {"map": int(s.map_id), "troop": troop, "eligible": (r.get("troops", []) as Array).any(func(t): return int(t) == troop), "identity": identity(s, troop),
		"won": false, "run": int(cur.sequence) if cur != null else -1}


## BattleManager.endBattle 包装（0 胜利）
static func battle_ended(result: int) -> void:
	if not battle.is_empty():
		battle.won = result == 0


static func has_merchant(s: XState) -> bool:
	var r = run(s) if s != null else null
	return r != null and bool(r.claimed) and bool(r.appeared)


static func balance(s: XState, key: String) -> int:
	return int(ledger(s).balances.get(ledger_key(key), 0))


## 记账用的键：按层合账时旧身份键（升级前就开着的这一轮）也落到所属层
static func ledger_key(key: String) -> String:
	if LAYER_LEDGER:
		var k := layer_key_of(key)
		if k != "":
			return k
	return key


## M.complete(interpreter)：领到点数返回 true；出现时提示（NO_FORCE_OPEN 关着时提示后直接打开商人，interp 为 null 时不开）
## points_only（T928，启封选了去未知存在）：只领点，不掷商人、不动保底
static func complete(s: XState, interp = null, force_open := false, points_only := false) -> bool:
	var cur = run(s)
	var r := route(int(s.map_id))
	if cur == null or r.is_empty() or bool(cur.claimed) or battle.is_empty() or not bool(battle.won) or not bool(battle.eligible) \
			or int(battle.map) != int(s.map_id) or int(battle.run) != int(cur.sequence):
		return false
	var c := config()
	var l := ledger(s)
	var who: Dictionary = battle.identity
	cur.claimed = true
	cur.identity = who.duplicate()
	cur.pool = (r.get("pool", []) as Array).duplicate(true)
	var gain := reward_of(who)
	l.balances[who.key] = int(l.balances.get(who.key, 0)) + gain
	var misses := int(l.misses.get(who.key, 0))
	cur.appeared = not points_only and (misses >= int(c.pity) - 1 or MVEventCore.random_float(s) < float(c.encounterRate))
	if not points_only:
		l.misses[who.key] = 0 if cur.appeared else misses + 1
	# 按层合账时带上这一份现有的点数（Kyo 11-19 清单 3；玩家可见文字，待小A 审）
	var total := ("（本层共 %d 点）" % int(l.balances[who.key])) if LAYER_LEDGER else ""
	# T621：不强制弹出时提示玩家自己去找（玩家可见文字，待小A 审）
	var walk := NO_FORCE_OPEN and not force_open
	var met := (str(who.kind) + ("出现了，走过去和他对话就能交易。" if walk else "出现了。")) if cur.appeared else ""
	var text := "获得%s＋%d%s。" % [points_name(str(who.key)), gain, total] + met
	if XTianqi.active(s):  # T928：启封照文字审定稿，西游档留原文
		met = (str(who.kind) + ("已现身，前往对话即可交易。" if walk else "已现身。")) if cur.appeared else ""
		text = "获得%s +%d%s。" % [points_name(str(who.key)), gain, total] + met
	if interp != null:
		if interp.host.has_method("refresh_events"):
			interp.host.refresh_events()
		interp.host.toast(text)
		if cur.appeared and not walk:
			await open_current(interp)
	return true


## M.openCurrent：有商人且界面没开着时打开（事件停在这条指令上，关掉再往下）
static func open_current(interp) -> bool:
	if not has_merchant(XState.current) or active:
		return false
	active = true
	if interp != null and interp.host.has_method("open_merchant29"):
		await interp.host.open_merchant29()
	active = false
	return true


## group(d)：武器／饰品（装备类型 9～12）／防具
static func group(d: Dictionary) -> String:
	if str(d.db) == "Weapons":
		return "武器"
	return "饰品" if [9, 10, 11, 12].has(int(XDB.rec("Armors", int(d.id)).get("etypeId", 0))) else "防具"


static func item(d: Dictionary) -> Dictionary:
	return XDB.rec(str(d.db), int(d.id))


## M.pool(g)：本轮领点时定下的池（没领过用路线的），按分组筛；g 为空不筛
static func pool(s: XState, g := "") -> Array:
	var cur = run(s)
	var src: Array = cur.pool if cur != null and cur.has("pool") else route(int(s.map_id)).get("pool", [])
	return src.filter(func(d): return g == "" or group(d) == g)


## seedRandom：s = s×1664525＋1013904223（32 位），返回 s／2³²
static func seed_random(seed: int) -> Callable:
	var box := [seed & 0xFFFFFFFF]
	return func() -> float:
		box[0] = (int(box[0]) * 1664525 + 1013904223) & 0xFFFFFFFF
		return float(box[0]) / 4294967296.0


static func _choose(list: Array, random: Callable):
	return list[floori(float(random.call()) * list.size())] if not list.is_empty() else null


static func candidates(cat: String, typ: String) -> Array:
	var all: Array = config().get("affixes", {}).get(cat, [])
	var native := all.filter(func(d): return str(d.db) == typ)
	return native if not native.is_empty() else all


## M.draw(tier, g)：成功返回装备实例，失败返回原版的错误文字（String）
static func draw(s: XState, tier, g := "") -> Variant:
	var cur = run(s)
	if not has_merchant(s) or not cur.has("identity"):
		return "当前没有可交易的商人。"
	if not (tier is int) or tier < 0 or tier > 2:
		return "层级无效。" if XTianqi.active(s) else "抽奖档位无效。"
	var c := config()
	var key := str(cur.identity.key)
	var cost := int(c.costs[tier])
	if int(cur.used) >= int(c.visitLimit):
		return "本次商人的抽取次数已用完。"
	if balance(s, key) < cost:
		return points_name(key) + "不足。"
	var list := pool(s, g)
	if list.is_empty():
		return "本分组暂无装备。"
	var random := seed_random(int(cur.seed) + int(cur.used) * 104729)
	var d: Dictionary = _choose(list, random)
	var affix = _choose(candidates(CATEGORIES[tier], str(d.db)), random)
	if affix == null:
		return "对应类别没有可用特效。"
	var made := generate(s, d, affix, random, "abyss|%s" % key)
	if made.is_empty():
		return "装备生成失败，未扣除点数。"
	ledger(s).balances[ledger_key(key)] = balance(s, key) - cost
	cur.used = int(cur.used) + 1
	return made


## M.generate：去掉模板自带的词缀表，换成「这条特效 100%」的前缀，照 DreamX makeItem 生成；随机数全用 random，
## 预掷池（RomDreamX 等）这次从空开始、用完还原
## O-674（T547，Kyo 11-26「深渊的装备也会随机词条」）：西游档商人买的装备保留底装备自带的随机词条行，照普通掉落掷
## （同一张词条表、同样的概率与行数），买的那条特效先合进去、照旧必出；随机数照旧用本轮种子。只管新买的，旧装备不动。
## 天启篇不走这里（XTianqiMerchant）。false＝原版：删掉底装备的词条表，只留买的那一条。
static var KEEP_BASE_AFFIXES := true


static func generate(s: XState, d: Dictionary, affix: Dictionary, random: Callable, source := "") -> Dictionary:
	var kind := "weapon" if str(d.db) == "Weapons" else "armor"
	var blue := XGear.template(kind, int(d.id))
	if blue.is_empty():
		return {}
	var keep := KEEP_BASE_AFFIXES and not XTianqi.active(s)
	var forced := []
	if keep:
		forced = [{"table": str(affix.db), "id": int(affix.id), "kind": "prefix"}]
	else:
		var eq: Dictionary = blue.get("equipment", {}).duplicate(true)
		eq.affixes = [{"kind": "prefix", "choices": [{"chance": 100, "ids": [int(affix.id)]}]}]
		blue.equipment = eq
		var meta: Dictionary = blue.get("meta", {})
		for k in ["prefix", "suffix", "prefixSuffixUseWeaponDatabase", "prefixSuffixUseArmorDatabase"]:
			meta.erase(k)
		meta["prefixSuffixUseArmorDatabase" if str(affix.db) == "Armors" else "prefixSuffixUseWeaponDatabase"] = true
		blue.meta = meta
	var saved := {}
	for k in ["x", "xn", "xs", "xsn"]:
		saved[k] = s.rom.get(k)
	s.rom.x = []
	s.rom.xn = 0
	s.rom.xs = []
	s.rom.xsn = 0
	var saved_fn := XGear.roll_fn
	XGear.roll_fn = random
	var made := XGear.roll_item(blue, s, [], forced)
	XGear.roll_fn = saved_fn
	for k in saved:
		if saved[k] == null:
			s.rom.erase(k)
		else:
			s.rom[k] = saved[k]
	if made.is_empty():
		return {}
	made._codexExtraAffix29 = {"db": str(affix.db), "id": int(affix.id)}
	made._codexMerchant29 = true
	s.register_gear(made, source)
	s.gear.append(made)
	return made
