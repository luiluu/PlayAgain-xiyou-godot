class_name XYunshangOrders
extends RefCounted
## 【cc·白龙_12·未经审查】云裳的订单账本与天衣铺二期（installNativeYunshangRuntime.js 第 94～200、235～244、554～584 行）：
## 制作、领取、回合进度、不朽天丝奖励、角色进阶。参照 yunshang_probe 的 p8（tests/fixtures/yunshang_oracle.json），专项 xiyou_yunshang_shop。
## - 账本是存档目录旁的独立文件 yunshang_orders_v1.json（原版 StorageManager.localFileDirectoryPath()），整份写：先写临时文件再改名。
##   {version 2, profiles {编号: {journal, order, clears, bonusClears, stage, recruited}}, legacyProfiles {旧档身份: 编号}}。
##   存档里只记本档的编号 flags._yunProfile 与已重放到第几条 flags._yunSeq（原版 $gameSystem._yunProfile／_yunSeq）。
##   改账本一律走 transaction：复制整份、改本档那条、写盘、再 replay——从 _yunSeq 起把日志补到当前存档：
##   物品增减 delta、发天衣 grant（按 _yunUid 已有就不发）、移除 remove（按 _yunUid，找不到再按记下的实例号；穿着的先卸下）；
##   最后把云裳的进阶次数设成账本的 stage 并同步技能。所以开工后读早先的档，天丝照扣、订单还在，不能重抽；领取后读档天衣照发。
## - 编号：原版 Date.now＋Math.random，重制取 8 字节随机（Crypto），不碰游戏的随机数。
## - 本档还没有编号时（新局、旧档）：照原版在第一次要用账本时建一条，旧档按「读档身份」（第几格＋存档文件的 sha256）对上已有的那条，
##   同一个旧档读几次都是同一条。原版新局开局就建；重制等到第一次用（制作、领取、进阶、不朽天丝、读档重放）才写盘，测试不平白写文件。
##   **重制补的迁移**：新建的那条 stage 取存档里云裳当前的进阶次数（XAdvance.rank），旧档里已进阶的不归零（原版建条时一律 0）。
## - 账本读写出错（文件坏了、版本不对、本档编号在账本里找不到）：天衣铺首页换兜底页；不朽天丝与回合进度停下，第一次出错时提示
##   「云裳订单记录不可用，制作/进阶及天丝奖励暂停」，本局之后不再写（原版 optionalJournal、Y._storageError；新局、读档重放成功时清掉）。
## - 制作 Y.submit：战斗外、没有订单、制作池非空（按等级与进阶开放，C.robes）、不朽天丝 2942 至少 15 份；随机选一件（Math.randomInt，重制取装备随机数 XGear.roll），
##   底子是那件天衣，八项能力换成最高需求等级的布衣模板（Y.equipmentCap／model：需求等级最高、带 <Prefixes> 的 1 号防具类型身体装备，
##   同级取编号小的＝4282 如来的袈裟）的、特性清空，属性浮动用模板的 Random Variance；原版往备注里补了模板的
##   <Prefixes>，但 DreamX 的词缀表在读数据库时就解析好了，补在备注里不生效（参照 roll 0.1 也没掷出词缀）；O-224 默认照作者本意掷模板的前缀。掷完名字改回天衣名、记 _yunUid；
##   开工时就排好镶嵌孔（XOrbs.layout，同一个实例号算法），领取不重排。扣 15 份天丝、记订单 {id, spec, progress 0, roundTokens []}。
## - 回合进度 Y.progress：云裳在出战成员里时，每回合末（endTurn 包装，同一回合只记一次）用「本场编号:敌群回合数」记 1 格，满 10 格可领；同一个 token 不重记。
## - 领取 Y.claim：满 10 格；把订单那件天衣发进背包（grant）、清订单。
## - 不朽天丝（endBattle 包装，胜利、每场一次）：本场是不朽的未知战斗——地图在 C.unknownBattles、敌群在其中，来源地图在 immortalOrigins；
##   没记来源时 152／176 用 Leviathan 记的来源（XState.unknown_origin），再没有就看 unpaired 或难度变量 107 在 legacyDifficulty 里。
##   clears＋1、天丝＋2（v0.28 是＋1，见 V062）；云裳出战且学了天丝成锦 10280 时 bonusClears＋1，偶数次再多给同样一份。来源地图 Game_Map.setup 包装记在 flags._yunUnknownOrigin。
## - 进阶 Y.advance：C.advance＝[{35 级, 天衣 3 件, 人道意志碎片 2530×50}, {50 级, 9 件, ×188}]；只认背包里的天衣（穿着的要先卸下）；
##   扣碎片、移除所选天衣、stage＋1，提示「云裳完成第N次进阶」。不走进阶表那一行的学技能、扣金钱（原版 onConfirmOk 包装不调旧的），技能由同步按等级与进阶学。
## - 失去天衣（gainItem 包装，第 200～204 行）：带 _yunUid 的天衣被直接失去（商店卖出、存进仓库、分解，走 XState.lose_gear）时记一条 remove，
##   读领取前的档时重放发了再移除，不能再领一次；穿上卸下、按底子扣（事件、合成材料、星级仓库）照原版不记。参照 p8.lose。
##   O-696（T616）起存进方桌仓库不再记（见 WAREHOUSE_KEEP）。
## 招募仍按存档旗标（一期），不进账本。

const FILE := "yunshang_orders_v1.json"
const SILK := 2942
const SHARD := 2530
const COST := 15
const PROGRESS := 10
const PROFILE_FLAG := "_yunProfile"
const SEQ_FLAG := "_yunSeq"
const ORIGIN_FLAG := "_yunUnknownOrigin"
const SILK_SKILL := 10280
## C.robes：[编号, 名字, 等级, 进阶]
const ROBES := [[7920, "山河作骨", 35, 0], [7921, "百厄成锦", 35, 0], [7922, "赊月偿星", 35, 0], [7923, "不渡黄泉", 40, 1], [7924, "逆命换锦", 40, 1],
	[7925, "千军入袖", 40, 1], [7926, "空袖藏星", 45, 1], [7927, "九曲回针", 45, 1], [7928, "六衡裁身", 45, 1], [7929, "寸光留仙", 50, 2],
	[7930, "孤灯照众", 50, 2], [7931, "同袍换日", 50, 2], [7932, "一身两世", 55, 2], [7933, "万法同裳", 55, 2], [7934, "七曜流霞", 55, 2]]
const ADVANCE := [{"level": 35, "robes": 3, "shards": 50}, {"level": 50, "robes": 9, "shards": 188}]
## C.unknownBattles：地图 → {troops, immortalOrigins, legacyDifficulty, unpaired}
const UNKNOWN := {141: {"troops": [577, 578, 579, 580, 581, 582], "immortal": [168], "legacy": [2, 3]},
	152: {"troops": [454, 455], "immortal": [38], "legacy": [1]},
	160: {"troops": [470, 471, 472, 473, 474], "immortal": [51], "legacy": [2, 3]},
	161: {"troops": [544, 545, 546, 547, 548], "immortal": [53], "legacy": [2, 3]},
	162: {"troops": [539, 540, 541, 542], "immortal": [57, 59], "legacy": [2, 3]},
	176: {"troops": [570, 571, 572, 573, 574, 575], "immortal": [165, 108], "legacy": [2, 3]},
	177: {"troops": [584, 585, 586, 587, 588, 589], "immortal": [174, 175], "unpaired": true},
	210: {"troops": [724, 725, 726, 727, 728, 729], "immortal": [211, 216], "unpaired": true},
	223: {"troops": [647, 648, 649, 650, 651, 652, 653, 654, 655, 656, 657, 658, 659], "immortal": [184], "unpaired": true}}
const STORAGE_TEXT := "云裳订单记录不可用，制作/进阶及天丝奖励暂停"

## T903（仅启封／天启篇）：true＝启封档的云裳订单、流水、进阶、碎片消耗、天衣归属与已领记录全部存在本档
## flags.tianqi.yunshang，完全不读写外部账本 yunshang_orders_v1；备份／复制文件互不串档，外部账本损坏不影响启封。
## false＝退回改前（启封档照旧走外部账本）。西游档行为恒不受此开关影响。
static var TIANQI_LOCAL := true
const TQ_SECTION := "yunshang"

## 测试改路径；空则跟 XSave.dir()
static var path_override := ""
static var _loaded_path := "<unloaded>"
static var _ledger = null
## 本局的旧档身份与出错原因（按 XState 对象记：换了局就清，等于原版 setupNewGame 清 legacyIdentity／_storageError）
static var _state_ref: WeakRef
static var _legacy := ""
static var storage_error := ""
## 上一次失败的原因（原版 throw 的 message）
static var error := ""
## 本场编号（startBattle 包装里 battle=uuid）、本场已发过不朽天丝、上次记进度的回合
static var battle_id := ""
static var _rewarded := false
static var _round_end := -1


static func path() -> String:
	return XSaveSeal.resolve(path_override if path_override != "" else XSave.dir().path_join(FILE))  # 封存时 .ksv


static func uuid() -> String:
	return Crypto.new().generate_random_bytes(8).hex_encode()


static func _for(s: XState) -> void:
	if _state_ref == null or _state_ref.get_ref() != s:
		_state_ref = weakref(s)
		_legacy = ""
		storage_error = ""


static func _fail(text: String):
	error = text
	return null


# ---- 账本文件 ----
## loadLedger：读一次后留在内存（换了路径重读）；坏了、版本不对返回 null（error 记原因）
static func load_ledger():
	var p := path()
	if p == _loaded_path and _ledger != null:
		return _ledger
	var next = {"version": 2, "profiles": {}, "legacyProfiles": {}}
	if not XSaveSeal.missing(p):
		var r := XSaveSeal.read(p)  # 封存（D28）：校验失败不读、不覆盖（save_ledger 也拒写）
		if str(r.status) == "failed":
			return _fail("云裳订单记录" + XSaveSeal.FAIL_TEXT)
		var json := JSON.new()
		if json.parse(str(r.text)) != OK or not json.data is Dictionary:
			return _fail("云裳订单记录损坏")
		next = json.data
		if int(next.get("version", 0)) != 1 and int(next.get("version", 0)) != 2:
			return _fail("云裳订单记录版本不兼容")
		if not next.get("profiles") is Dictionary:
			return _fail("云裳订单记录损坏")
	next.version = 2
	if not next.get("legacyProfiles") is Dictionary:
		next.legacyProfiles = {}
	next.erase("active")
	_ledger = next
	_loaded_path = path()
	return _ledger


## saveLedger：先写临时文件再改名
static func save_ledger(next: Dictionary) -> bool:
	# Codex 审查第 2 项：原来 store_string／close 不查写没写完整，截断的文件照样换上去；现在写不完整就不替换、返回 false
	#（调用方的扣材料都在写成之后的重放里，失败就不扣），替换前留一份上一版 .bak（XSave.write_text_safely）
	if not XSave.write_text_safely(path(), JSON.stringify(next)):
		_fail("云裳订单记录无法写入")
		return false
	_ledger = next
	_loaded_path = path()
	return true


## Y.reloadJournal：丢掉内存里的，下次重读文件
static func reload() -> void:
	_ledger = null
	_loaded_path = "<unloaded>"


## O-142：旧档第一次建订单档案时，原版 stage 写 0（已进阶的云裳进阶账归零，之后按进阶次数补材料会对不上）。
## true＝取当前进阶次数 XAdvance.rank；false＝照原版 0
static var o_profile_stage := true


static func _new_profile(s: XState) -> Dictionary:
	return {"journal": [], "order": null, "clears": 0, "stage": XAdvance.rank(s, XYunshang.ACTOR) if o_profile_stage else 0, "recruited": false}


static func _tq_local(s: XState) -> bool:
	return TIANQI_LOCAL and s != null and XTianqi.active(s)


## XTianqiSave._fill 回调：补齐 flags.tianqi.yunshang 本档订单账本默认键
static func fill_tq_section(s: XState, d: Dictionary) -> void:
	if not d.get("journal") is Array:
		d["journal"] = []
	if not d.has("order"):
		d["order"] = null
	if not d.has("clears"):
		d["clears"] = 0
	if not d.has("bonusClears"):
		d["bonusClears"] = 0
	if not d.has("stage"):
		d["stage"] = XAdvance.rank(s, XYunshang.ACTOR) if (o_profile_stage and s != null) else 0
	if not d.has("recruited"):
		d["recruited"] = false
	if not d.has("seq"):
		d["seq"] = (d["journal"] as Array).size()
	if not d.has("orderSeq"):
		d["orderSeq"] = 0
	if not d.get("claimed") is Dictionary:
		d["claimed"] = {}


static func _tq_peek(s: XState) -> Dictionary:
	var sec = XTianqiSave.peek(s, TQ_SECTION)
	return sec if sec is Dictionary else {}


static func _tq_profile(s: XState) -> Dictionary:
	var sec: Dictionary = XTianqiSave.section(s, TQ_SECTION)
	fill_tq_section(s, sec)
	return sec


static func _has_order_context(s: XState) -> bool:
	if _tq_local(s):
		var sec := _tq_peek(s)
		return not sec.is_empty() and sec.get("order") != null
	return str(s.flags.get(PROFILE_FLAG, "")) != ""


## profile()：本档那一条；启封本地模式直接返回本档 flags.tianqi.yunshang，绝不读写外部账本。
## 西游档没有编号就新建（旧档按读档身份对上），编号在、账本里没有＝记录缺失，返回 null。
static func profile(s: XState):
	_for(s)
	if _tq_local(s):
		return _tq_profile(s)
	var l = load_ledger()
	if l == null:
		return null
	var id := str(s.flags.get(PROFILE_FLAG, ""))
	if id != "" and not (l.profiles as Dictionary).has(id):
		return _fail("此存档的云裳订单记录缺失；请恢复对应订单文件，暂不可制作或进阶")
	if id == "":
		id = str(l.legacyProfiles.get(_legacy, "")) if _legacy != "" else ""
		if id == "":
			id = uuid()
			var n: Dictionary = l.duplicate(true)
			n.profiles[id] = _new_profile(s)
			if _legacy != "":
				n.legacyProfiles[_legacy] = id
			if not save_ledger(n):
				return null
		if not (_ledger.profiles as Dictionary).has(id):
			return _fail("云裳旧档绑定记录损坏")
		s.flags[PROFILE_FLAG] = id
	return _ledger.profiles[id]


## 存档里的数读回是浮点：按 _yunUid 找身上与背包里的天衣（启封本地模式同时检查方桌仓库，防存仓后重发）
static func find_uid(s: XState, uid: String) -> Dictionary:
	if uid == "":
		return {}
	for e in s.gear:
		if str(e.get("_yunUid", "")) == uid:
			return e
	for a in s.actors.values():
		for e in a.raw_equip_list():
			if str(e.get("_yunUid", "")) == uid:
				return e
	if _tq_local(s):
		for w in s.warehouses.values():
			if not (w is Dictionary) or not (w.get("items") is Dictionary):
				continue
			for cat in XWarehouse.CATEGORIES:
				var arr = (w.items as Dictionary).get(cat, [])
				if arr is Array:
					for e in arr:
						if e is Dictionary and str(e.get("_yunUid", "")) == uid:
							return e
	return {}


## O-472（玩家反馈 v0.01.10「强退重进云裳装备没了」）：读档重放账本时，remove 的那件天衣在这份存档里正穿在角色身上，就不卸、不移除，以存档为准。
## 账本是存档目录旁的独立文件、每次卖出／存仓／分解天衣当场写盘，存档要等玩家存；两份写入时机不同，强退后读回较早的档时，
## 档里还穿着、之后才卸下失去的天衣会被账本的 remove 从身上扒掉（原版同样会，属原版设计在强退场景下的缺陷）。
## 只放过「读档时穿着」、且不是进阶消耗的：背包里的照旧移除；**进阶消耗的照旧移除**（co 甲档核查 P2：进阶次数随账本保留，
## 若放过被消耗的那件，等于进阶白拿一件）——进阶的 remove 带 src "advance"；本修复之前写下的旧账本没有来源，按账本结构认：
## 进阶在同一个事务里写「人道意志碎片 −50／−188」紧跟恰好 3／9 条 remove（ADVANCE 表），卖出／分解的 remove 一次只写一条、前面不带碎片扣除。
## 卖出／分解的收益随旧档一起回滚，放过不算刷。false＝照原版连穿着的一起卸下移除。
static var KEEP_WORN_ON_LOAD := true
## O-696（T616，玩家反馈 0.04.08 头顶存仓库消失，同类问题）：原版存仓库走 loseItem，天衣被记一条 remove（同卖掉）；读存仓库之前的档时
## 重放这条把背包里那件删掉。true（默认）：存进方桌仓库不记 remove（XWarehouse.deposit）；修复后真失去的 remove 带 src "lose"；
## 修复前写下、没有来源、又不是进阶消耗的 remove，读档时指向本档背包里那件就以存档为准保留（穿着的照旧归 KEEP_WORN_ON_LOAD 管）（口径 A，同头顶 XDemonCrown.WAREHOUSE_KEEP，
## 卖掉的钱随旧档一起回滚，不算刷）。读档前把账本原样复制一份 FILE＋BACKUP_SUFFIX（只备一次，不覆盖）。false：照原版。
static var WAREHOUSE_KEEP := true
const BACKUP_SUFFIX := ".t616bak"
## 读档重放中（after_load 里置真）
static var _loading := false
## 读档重放时放过的穿着天衣（_yunUid），给专项与日志看
static var kept_on_load: Array = []
## T829：当前事务显式要移除的实例引用（优先按引用定位，防同 _yunUid 时误删他件）
static var _remove_targets: Array = []
## T829 R1（P2-1）：读档重放前记录档内原已重复 _yunUid 的件，供进阶消耗回放时按实例号＋底子找回
static var _load_dup_items: Array = []


## T829：按「身上穿着 → 背包（instanceId 升序）→ 方桌仓库（仓库名升序）」收集当前存档全部带 _yunUid 的装备实例（同引用去重）
static func _all_uid_gear(s: XState, include_warehouse := true) -> Array:
	var out := []
	if s == null:
		return out
	var add := func(e):
		if e is Dictionary and str(e.get("_yunUid", "")) != "" and not out.any(func(x): return is_same(x, e)):
			out.append(e)
	var actor_ids := s.actors.keys()
	actor_ids.sort()
	for id in actor_ids:
		for e in s.actors[id].raw_equip_list():
			add.call(e)
	var bag := s.gear.filter(func(e): return e is Dictionary and str(e.get("_yunUid", "")) != "")
	bag.sort_custom(func(a, b): return XItemScene.instance_no(a) < XItemScene.instance_no(b))
	for e in bag:
		add.call(e)
	if not include_warehouse:
		return out
	var wh_names := s.warehouses.keys()
	wh_names.sort()
	for title in wh_names:
		var items = s.warehouses[title].get("items", {})
		if not (items is Dictionary):
			continue
		for cat in XWarehouse.CATEGORIES:
			var arr = items.get(cat, [])
			if arr is Array:
				for e in arr:
					add.call(e)
	return out


static func _used_uids(s: XState) -> Dictionary:
	var used := {}
	for e in _all_uid_gear(s):
		used[str(e.get("_yunUid", ""))] = true
	var p = null
	if _tq_local(s):
		var sec := _tq_peek(s)
		if not sec.is_empty():
			p = sec
	else:
		var pid := str(s.flags.get(PROFILE_FLAG, ""))
		if pid != "" and _ledger is Dictionary and _ledger.get("profiles") is Dictionary and (_ledger.profiles as Dictionary).has(pid):
			p = _ledger.profiles[pid]
	if p is Dictionary:
		var ord = p.get("order")
		if ord is Dictionary and ord.get("spec") is Dictionary:
			var ou := str((ord.spec as Dictionary).get("_yunUid", ""))
			if ou != "":
				used[ou] = true
		var journal = p.get("journal", [])
		if journal is Array:
			for op in journal:
				if op is Dictionary:
					if op.get("grant") is Dictionary:
						var gu := str((op.grant as Dictionary).get("_yunUid", ""))
						if gu != "":
							used[gu] = true
					var ru := str(op.get("remove", ""))
					if ru != "":
						used[ru] = true
		var claimed = p.get("claimed", {})
		if claimed is Dictionary:
			for cu in claimed.values():
				if str(cu) != "":
					used[str(cu)] = true
	return used


static func _fresh_uid(used: Dictionary) -> String:
	var u := uuid()
	while u == "" or used.has(u):
		u = uuid()
	used[u] = true
	return u


## T829：已有重复 _yunUid 的老存档读入后，保留首件（穿着优先、再背包实例先后、再方桌仓库）的原 _yunUid，
## 其余重复件各分派一个全新独立 _yunUid；绝不删、不吞任何一件，也不改动其属性／词条／镶嵌／强化／锁定。
static func dedup_uids(s: XState) -> int:
	if s == null:
		return 0
	var all := _all_uid_gear(s)
	var seen := {}
	var dups := []
	for e in all:
		var u := str(e.get("_yunUid", ""))
		if seen.has(u):
			dups.append(e)
		else:
			seen[u] = true
	if dups.is_empty():
		return 0
	var used := _used_uids(s)
	for e in dups:
		e._yunUid = _fresh_uid(used)
	return dups.size()


## T829：从星级仓库等外部容器取出天衣放进本档前，若本档（身上／背包／方桌仓库）已有同 _yunUid 的另一件，
## 为刚取出的这件分派独立新 _yunUid；无冲突时原样保留原 _yunUid。
static func ensure_unique_uid(s: XState, item: Dictionary) -> bool:
	if s == null or item.is_empty():
		return false
	var uid := str(item.get("_yunUid", ""))
	if uid == "":
		return false
	var conflict := false
	for e in _all_uid_gear(s):
		if not is_same(e, item) and str(e.get("_yunUid", "")) == uid:
			conflict = true
			break
	if not conflict:
		return false
	var used := _used_uids(s)
	item._yunUid = _fresh_uid(used)
	return true


static func _collect_dup_uid_items(s: XState) -> Array:
	var all := _all_uid_gear(s)
	var counts := {}
	for e in all:
		var u := str(e.get("_yunUid", ""))
		counts[u] = int(counts.get(u, 0)) + 1
	return all.filter(func(e): return int(counts.get(str(e.get("_yunUid", "")), 0)) >= 2)


static func _find_remove_target(s: XState, uid: String, instance: String, base_id: int, consumed := false) -> Dictionary:
	# 1) 本次事务显式选中的目标实例（is_same 精准命中，绝不误伤同 _yunUid 的其他件）
	for k in range(_remove_targets.size()):
		var t = _remove_targets[k]
		if not (t is Dictionary) or not s.owns_gear(t):
			continue
		if str(t.get("_yunUid", "")) == uid and (instance == "" or str(t.get("instanceId", "")) == instance):
			_remove_targets.remove_at(k)
			return t
	# 2) 按记下的 instanceId 与 _yunUid 精准匹配（背包与身上均查）
	if instance != "":
		for e in s.gear:
			if str(e.get("instanceId", "")) == instance and str(e.get("_yunUid", "")) == uid:
				return e
		for a in s.actors.values():
			for e in a.raw_equip_list():
				if str(e.get("instanceId", "")) == instance and str(e.get("_yunUid", "")) == uid:
					return e
	# 3) T829 R1（P2-2）：退回按 _yunUid 查找时用「先身上、再背包」次序（排除方桌仓库），与 dedup_uids 保留原号的次序一致
	for e in _all_uid_gear(s, false):
		if str(e.get("_yunUid", "")) == uid:
			return e
	# 4) 兼容旧记录无 _yunUid 按实例号＋底子补号（P3-1：放回按编号找之后）
	if instance != "":
		for e in s.gear:
			if str(e.get("instanceId", "")) == instance and int(e.get("base", 0)) == base_id and str(e.get("_yunUid", "")) == "":
				e._yunUid = uid
				return e
		# 5) T829 R1（P2-1）：读档重放进阶消耗时，若该件在重放前属重复编号（因读档拆号写入了新 _yunUid），按实例号＋底子在重放前重复件中找回
		if _loading and consumed:
			for e in _load_dup_items:
				if s.owns_gear(e) and str(e.get("instanceId", "")) == instance and int(e.get("base", 0)) == base_id:
					return e
	return {}


static func _worn(s: XState, item: Dictionary) -> bool:
	for a in s.actors.values():
		for e in a.equips:
			if e is Dictionary and is_same(e, item):
				return true
	return false


## removeUid：优先按本次目标引用／记下的实例号精准定位，找不到再按 _yunUid 移除；穿着的先卸下
static func remove_uid(s: XState, uid: String, instance: String, base_id: int, consumed := false, legacy := false) -> void:
	var item := _find_remove_target(s, uid, instance, base_id, consumed)
	if item.is_empty():
		return
	if _loading and KEEP_WORN_ON_LOAD and not consumed and _worn(s, item):
		kept_on_load.append(uid)
		print("云裳账本：读档重放的移除 %s 指向身上穿着的天衣「%s」，以存档为准保留" % [uid, str(item.get("name", ""))])
		return
	if _loading and WAREHOUSE_KEEP and legacy and not consumed and not _worn(s, item):  # O-696 T616：修复前的 remove 分不清存仓库还是卖掉，背包里的以存档为准（穿着的归 O-472）
		kept_on_load.append(uid)
		print("云裳账本：读档重放的移除 %s 是修复前写的（可能是存仓库），指向本档的天衣「%s」，以存档为准保留" % [uid, str(item.get("name", ""))])
		return
	for a in s.actors.values():
		for slot in range(a.equips.size()):
			if a.equips[slot] is Dictionary and is_same(a.equips[slot], item):
				if not XEquipment.change(s, a, slot, null):
					a.equips[slot] = null
					a.refresh_passive()
	var i := s.gear.find_custom(func(e): return is_same(e, item))
	if i >= 0:
		s.gear.remove_at(i)


## grantSpec：同一个 _yunUid 已有就不发；新实例号
static func grant_spec(s: XState, spec: Dictionary) -> void:
	if not find_uid(s, str(spec.get("_yunUid", ""))).is_empty():
		return
	var n := spec.duplicate(true)
	n.erase("instanceId")
	XTianqiSave.strip_on_copy(n)  # 天启篇随机身份、随机计数等不随复制品走（GEAR_KEYS copy=false）
	s.register_gear(n)
	if XTianqiAffixRoll.YUNSHANG_ROBE_V1 and XTianqiAffixRoll.on(s) and XYunshang.is_robe(n) \
			and int(n.get(XTianqiAffixRoll.ROBE_VER_KEY, 0)) < XTianqiAffixRoll.ROBE_AFFIX_VER:
		n.erase("tq_reforges")
		XTianqiAffixRoll.roll_yunshang_robe(n, s)  # T827（D460）：旧未领订单发货时按 _yunUid 确定性重出一次
	s.gear.append(n)


## 日志里哪些 remove 是进阶消耗的（下标 → true）：带 src "advance" 的；没有来源的旧记录按结构认——
## 碎片扣除正好是某一阶的数量（−50／−188）、紧跟其后连续的 remove 取前「该阶天衣数」条（3／9）
static func advance_removes(journal: Array) -> Dictionary:
	var out := {}
	for i in journal.size():
		var op: Dictionary = journal[i]
		if op.has("remove") and str(op.get("src", "")) == "advance":
			out[i] = true
		if not op.has("delta") or int(op.get("item", 0)) != SHARD:
			continue
		var need := -1
		for row in ADVANCE:
			if int(op.delta) == -int(row.shards):
				need = int(row.robes)
		var k := i + 1
		while need > 0 and k < journal.size() and journal[k].has("remove") and not journal[k].has("delta") and journal[k].get("grant") == null:
			out[k] = true
			need -= 1
			k += 1
	return out


## replay：从已重放序号起把日志补到当前存档，再把云裳的进阶次数设成账本的
static func replay(s: XState) -> bool:
	var p = profile(s)
	if p == null:
		return false
	var journal: Array = p.journal
	var consumed := advance_removes(journal)
	var is_local := _tq_local(s)
	var start_seq := int(p.get("seq", 0)) if is_local else int(s.flags.get(SEQ_FLAG, 0))
	for j in range(start_seq, journal.size()):
		var op: Dictionary = journal[j]
		if op.has("delta"):
			s.gain_item(int(op.item), int(op.delta))
		if op.get("grant") is Dictionary:
			grant_spec(s, op.grant)
		if op.has("remove"):
			remove_uid(s, str(op.remove), str(op.get("instance", "")), int(op.get("baseId", 0)), consumed.has(j), not op.has("src"))
		if is_local:
			p["seq"] = j + 1
		else:
			s.flags[SEQ_FLAG] = j + 1
	if is_local and not journal.is_empty():
		# T903 R1（P3-3）：启封已不依赖跨档重放，已结清流水即刻裁掉，避免存档随制作次数无限膨胀
		journal.clear()
		p["seq"] = 0
	if s.actors.has(XYunshang.ACTOR):
		if int(p.stage) > 0:
			s.actor_advance[XYunshang.ACTOR] = int(p.stage)
		else:
			s.actor_advance.erase(XYunshang.ACTOR)
		XYunshang.sync(s.actor(XYunshang.ACTOR))
	return true


## transaction：启封本地模式直接改本档 flags.tianqi.yunshang 并重放（零外部写盘）；西游档复制整份、改本档那条、写盘、重放
static func transaction(s: XState, fn: Callable) -> bool:
	if _tq_local(s):
		var p_local := _tq_profile(s)
		fn.call(p_local)
		return replay(s)
	if profile(s) == null:
		return false
	var n: Dictionary = _ledger.duplicate(true)
	fn.call(n.profiles[str(s.flags[PROFILE_FLAG])])
	return save_ledger(n) and replay(s)


## optionalJournal：本局出过错就不再写；这次出错记下、提示一次
static func _optional(s: XState, fn: Callable) -> void:
	_for(s)
	if _tq_local(s):
		fn.call()
		return
	if storage_error != "":
		return
	error = ""
	if not bool(fn.call()) and error != "":
		storage_error = error
		XToast.show_text(STORAGE_TEXT)


## Y.ledger：本档那条的副本（null＝不可用）
static func ledger(s: XState):
	var p = profile(s)
	return p.duplicate(true) if p != null else null


static func order(s: XState):
	if _tq_local(s):
		var sec := _tq_peek(s)
		return sec.get("order") if not sec.is_empty() else null
	var p = profile(s)
	return p.order if p != null else null


## 账本原样备份一次（不覆盖已有的备份）；没有账本文件不用备（O-696 T616）
static func backup_once() -> void:
	var p := path()
	var b := p + BACKUP_SUFFIX
	if FileAccess.file_exists(p) and not FileAccess.file_exists(b):
		var err := DirAccess.copy_absolute(p, b)
		if err != OK:
			push_warning("云裳订单记录备份失败：%s" % error_string(err))


static func _needs_robe_migration(spec) -> bool:
	return spec is Dictionary and XYunshang.is_robe(spec) \
		and int(spec.get(XTianqiAffixRoll.ROBE_VER_KEY, 0)) < XTianqiAffixRoll.ROBE_AFFIX_VER


## 把账本里单件旧天衣 spec（order.spec 或 journal.grant）迁移到新随机词条版本并锁定；若存档里同 _yunUid 已迁移过则直接对齐其词条
static func _migrate_ledger_robe(spec: Dictionary, s: XState, by_uid: Dictionary) -> void:
	var uid := str(spec.get("_yunUid", ""))
	if uid != "" and by_uid.has(uid):
		var src: Dictionary = by_uid[uid]
		spec.erase("tq_reforges")
		if src.has("tianqi_desc_base"):
			spec["tianqi_desc_base"] = str(src.tianqi_desc_base)
		if src.get("tianqi_affixes") is Array:
			XTianqiAffixRoll.set_affixes(spec, (src.tianqi_affixes as Array).duplicate(true))
		spec[XTianqiAffixRoll.ROBE_VER_KEY] = int(src.get(XTianqiAffixRoll.ROBE_VER_KEY, XTianqiAffixRoll.ROBE_AFFIX_VER))
		return
	spec.erase("tq_reforges")
	XTianqiAffixRoll.roll_yunshang_robe(spec, s)


static func _collect_migrated_robes(s: XState) -> Dictionary:
	var by_uid := {}
	var add := func(e):
		if e is Dictionary and XYunshang.is_robe(e) and int(e.get(XTianqiAffixRoll.ROBE_VER_KEY, 0)) >= XTianqiAffixRoll.ROBE_AFFIX_VER:
			var u := str(e.get("_yunUid", ""))
			if u != "" and not by_uid.has(u):
				by_uid[u] = e
	for e in s.gear:
		add.call(e)
	var ids := s.actors.keys()
	ids.sort()
	for id in ids:
		for e in s.actors[id].raw_equip_list():
			add.call(e)
	var titles := s.warehouses.keys()
	titles.sort()
	for title in titles:
		var items = s.warehouses[title].get("items", {})
		for cat in XWarehouse.CATEGORIES:
			for e in (items.get(cat, []) if items is Dictionary else []):
				add.call(e)
	return by_uid


## T827 R1（P2-1）：天启档读档重放后／进铺／领取前，把本档账本里未迁移的旧未领订单 order.spec 与旧 journal.grant 重出一次并 transaction 写回账本锁死；
## 写盘失败不动账本、不污染 storage_error，下次再试。西游档／关开关／已全部迁移时零写盘空转
static func migrate_tianqi_ledger(s: XState) -> bool:
	if s == null or not XTianqiAffixRoll.YUNSHANG_ROBE_V1 or not XTianqiAffixRoll.on(s):
		return false
	_for(s)
	var p = null
	if _tq_local(s):
		var sec := _tq_peek(s)
		if sec.is_empty():
			return false
		p = sec
	else:
		var pid := str(s.flags.get(PROFILE_FLAG, ""))
		if pid == "":
			return false
		var l = load_ledger()
		if l == null or not (l.profiles as Dictionary).has(pid):
			return false
		p = l.profiles[pid]
	var need := p.get("order") is Dictionary and _needs_robe_migration((p.order as Dictionary).get("spec"))
	if not need and p.get("journal") is Array:
		for op in p.journal:
			if op is Dictionary and _needs_robe_migration(op.get("grant")):
				need = true
				break
	if not need:
		return true
	var by_uid := _collect_migrated_robes(s)
	var saved_err := error
	var ok := transaction(s, func(np):
		if np.get("order") is Dictionary and _needs_robe_migration((np.order as Dictionary).get("spec")):
			_migrate_ledger_robe(np.order.spec, s, by_uid)
		if np.get("journal") is Array:
			for op in np.journal:
				if op is Dictionary and _needs_robe_migration(op.get("grant")):
					_migrate_ledger_robe(op.grant, s, by_uid))
	if not ok:
		error = saved_err
	return ok


# ---- 读档 ----
## extractSaveContents 包装：记下旧档身份（第几格＋文件的 sha256），重放；出错只记下、普通读档照常。
## 启封本地模式（T903）完全不读写外部 yunshang_orders_v1：只在本档已有 flags.tianqi.yunshang 时重放并同步进阶。
static func after_load(s: XState, identity: String) -> void:
	_for(s)
	_legacy = identity
	error = ""
	if _tq_local(s):
		storage_error = ""
		kept_on_load = []
		if not _tq_peek(s).is_empty():
			_loading = true
			_load_dup_items = _collect_dup_uid_items(s)
			replay(s)
			_load_dup_items = []
			_loading = false
			migrate_tianqi_ledger(s)
		dedup_uids(s)
		XTianqiAffixRoll.backfill_yunshang_robes(s)
		return
	if str(s.flags.get(PROFILE_FLAG, "")) == "":
		var l = load_ledger()
		if l == null or not (l.legacyProfiles as Dictionary).has(identity):
			storage_error = "" if l != null else error
			dedup_uids(s)  # T829：无账本档里带重复 _yunUid 的老天衣同样自然拆成各自独立，不删不吞
			return
	kept_on_load = []
	if WAREHOUSE_KEEP:
		backup_once()  # O-696 T616：修复版第一次读档重放之前留一份原样（只备一次）
	_loading = true
	_load_dup_items = _collect_dup_uid_items(s)
	var ok := replay(s)
	_load_dup_items = []
	_loading = false
	storage_error = "" if ok else error
	if storage_error != "" and s.actors.has(XYunshang.ACTOR):
		XYunshang.sync(s.actor(XYunshang.ACTOR))
	dedup_uids(s)  # T829：重放之后，老存档里仍并存的重复 _yunUid 天衣全部保住并拆成各自独立
	if ok:
		migrate_tianqi_ledger(s)  # T827 R1（P2-1）：天启档重放成功后锁定旧未领订单 order.spec 与旧 grant 词条进账本（写盘失败不动，下次再试）
	XTianqiAffixRoll.backfill_yunshang_robes(s)  # T827（D460）：账本重放可能刚发出旧天衣，重放后补扫一次（幂等，西游档空操作）


static func identity(slot: int, text: String) -> String:
	return "legacy-slot:%d:%s" % [slot, text.sha256_text()]


# ---- 制作、领取 ----
## Y.pool：按等级与进阶开放的天衣
static func pool(a: XActor) -> Array:
	var st := XYunshang.stage(a)
	return ROBES.filter(func(r): return a.level >= int(r[2]) and st >= int(r[3]))


## Y.equipmentCap：带 <Prefixes>、有需求等级的 1 号防具类型身体装备里最高的需求等级（编号 8001 以前）；
## model：其中编号在天衣之前、需求等级最高的（同级取编号小的；没有时 4282 C.ordinaryClothModel）
static var _model := -1
static var _cap := 1
static func model() -> int:
	if _model < 0:
		_model = 4282
		var best := -1
		var re := RegEx.create_from_string("(?i)<req_level:\\s*(\\d+)>")
		var pre := RegEx.create_from_string("(?i)<Prefixes>")
		for id in range(1, 8001):
			var r := XDB.rec("Armors", id)
			if r.is_empty() or int(r.get("etypeId", 0)) != 4 or int(r.get("atypeId", 0)) != 1:
				continue
			var m := re.search(str(r.get("note", "")))
			if m == null or pre.search(str(r.note)) == null:
				continue
			_cap = maxi(_cap, int(m.get_string(1)))
			if id < XYunshang.ROBE_FIRST and int(m.get_string(1)) > best:
				best = int(m.get_string(1))
				_model = id
	return _model


## O-224：原版 Y.submit 往天衣备注补模板的 <Prefixes> 再 processYanflyTags，注释写「保留原生的基础属性／词缀分布」，
## 但 DreamX 的词缀表只在读库时解析，补的不生效，天衣从不掷词缀（参照 p8 roll 0.1）。true＝照作者本意掷模板的前缀（normalizeRobe 保住品质）；false 重现原版。
static var FIX_TEMPLATE_PREFIXES := true

## submit：成功返回 ""，否则返回原因
static func submit(s: XState) -> String:
	error = ""
	if not replay(s):
		return error
	var p = profile(s)
	var a := s.actor(XYunshang.ACTOR)
	var list := pool(a)
	if p.order != null:
		return "请先完成并领取当前订单"
	if list.is_empty():
		return "35 级解锁首批天衣制作"
	if s.item_count(SILK) < COST:
		return "不朽天丝不足（需 15）"
	var is_local := _tq_local(s)
	var order_seq := maxi(0, int(p.get("orderSeq", 0)))
	var robe_roll := 0.0
	var uid := ""
	var oid := ""
	if is_local:
		# T903 R1（P2-1）：启封开工选件与 _yunUid 均由本档 orb_seed ＋ 订单序号派生，读档重开结果一致，换下一单才变
		var base_hex := XRandomStream.hex64(int(s.orb_seed))
		var order_hex := XRandomStream.derive(base_hex, "tianqi_yunshang_order|%d" % order_seq)
		if not XGear.roll_seq.is_empty() or XGear.force_roll >= 0.0:
			robe_roll = XGear.roll(s)
		else:
			robe_roll = XRandomStream.create(order_hex, "tianqi_yunshang_order").next_float("robe")
		uid = "tq-yun-%d-%s" % [order_seq, order_hex.left(16)]
		oid = "tq-ord-%d-%s" % [order_seq, order_hex.substr(16, 16)]
	else:
		robe_roll = XGear.roll(s)
		uid = uuid()
		oid = uuid()
	var r: Array = list[mini(floori(robe_roll * list.size()), list.size() - 1)]
	var tq_robe := XTianqiAffixRoll.YUNSHANG_ROBE_V1 and XTianqiAffixRoll.on(s)
	var locked := XGear.template("armor", int(r[0]))
	var spec: Dictionary
	if tq_robe:
		# T827（D460）：天启篇不借 4282 模板前缀与浮动；先写 _yunUid，由 XGear.roll_item → XTianqiAffixRoll.roll_yunshang_robe 按 max(req_level, 云裳等级) 确定性掷随机词条
		model()  # 保证 _cap 已初始化
		locked.traits = []
		locked._yunUid = uid
		spec = XGear.roll_item(locked, s)
	else:
		var tpl := XGear.template("armor", model())
		locked.params = (tpl.params as Array).duplicate()
		locked.traits = []
		var variance = tpl.get("meta", {}).get("Random Variance")
		if variance != null:
			locked.meta["Random Variance"] = variance
		else:
			locked.meta.erase("Random Variance")
		var keep := {"quality": locked.get("meta", {}).get("quality"), "ici": locked.get("meta", {}).get("ici")}
		if FIX_TEMPLATE_PREFIXES:
			var eq: Dictionary = (locked.get("equipment", {}) as Dictionary).duplicate(true)
			var rows: Array = (eq.get("affixes", []) as Array).duplicate(true)
			rows.append_array(((tpl.get("equipment", {}) as Dictionary).get("affixes", []) as Array).filter(func(row): return str(row.kind) == "prefix").duplicate(true))
			eq.affixes = rows
			locked.equipment = eq
		spec = XGear.roll_item(locked, s)
		if FIX_TEMPLATE_PREFIXES:
			for k in keep:  # normalizeRobe：普通词缀的品质不顶掉天衣自己的品质
				if keep[k] == null:
					spec.meta.erase(k)
				else:
					spec.meta[k] = keep[k]
	spec.name = str(r[1])
	spec.baseName = str(r[1])
	spec._yunUid = uid
	spec._yunRobeKey = int(r[0]) - XYunshang.ROBE_FIRST
	spec._yunEquipmentCap = _cap
	spec.instanceId = "xg:%d" % s.next_gear_id
	XOrbs.layout(spec, s.orb_seed)
	spec.erase("instanceId")
	var ok := transaction(s, func(n):
		if is_local:
			n["orderSeq"] = order_seq + 1
		n.journal.append({"item": SILK, "delta": -COST})
		n.order = {"id": oid, "spec": spec, "progress": 0, "roundTokens": []})
	return "" if ok else error


static func claim(s: XState) -> String:
	error = ""
	if not replay(s):
		return error
	migrate_tianqi_ledger(s)  # T827 R1（P2-1）：若旧订单尚未迁移落盘，先锁死进账本再领取
	var p = profile(s)
	if p.order == null or int(p.order.progress) < PROGRESS:
		return "订单尚未完成"
	var result: Dictionary = p.order.spec.duplicate(true)
	if XTianqiAffixRoll.YUNSHANG_ROBE_V1 and XTianqiAffixRoll.on(s) and _needs_robe_migration(result):
		result.erase("tq_reforges")
		XTianqiAffixRoll.roll_yunshang_robe(result, s)  # 兜底：确保写进 journal.grant 的天衣必带锁定词条与版本标记
	var uid := str(result.get("_yunUid", ""))
	if _tq_local(s):
		var oid := str(p.order.get("id", ""))
		var claimed: Dictionary = p.get("claimed", {}) if p.get("claimed") is Dictionary else {}
		if oid != "" and claimed.has(oid):
			transaction(s, func(n):
				n.order = null)
			return "订单尚未完成"
		if uid != "" and not find_uid(s, uid).is_empty():
			# T903 R1（P3-1）：本档未领过此单，但已持有同 UID 天衣（如备份档经星级仓库取出）→ 换新 UID 照常发，宁可多不可吞单
			var used := _used_uids(s)
			uid = _fresh_uid(used)
			result._yunUid = uid
	var ok := transaction(s, func(n):
		if _tq_local(s):
			var oid2 := str(n.order.get("id", ""))
			if oid2 != "":
				n.claimed[oid2] = uid
		n.journal.append({"grant": result, "order": n.order.id})
		n.order = null)
	if not ok:
		return error
	var got := find_uid(s, uid)
	if not got.is_empty():
		var toast := XTianqiAffixText.claim_robe_toast(got, s)
		if toast != "":
			XToast.show_text(toast, true)
	return ""


## Y.progress：记一格（已满、同一个 token、没订单返回 false）；账本不可用返回 null
static func progress(s: XState, token: String):
	var p = profile(s)
	if p == null:
		return null
	if p.order == null or int(p.order.progress) >= PROGRESS or (p.order.roundTokens as Array).has(token):
		return false
	return transaction(s, func(n):
		n.order.roundTokens.append(token)
		n.order.progress = mini(PROGRESS, int(n.order.progress) + 1))


# ---- 战斗 ----
static func start_battle() -> void:
	battle_id = uuid()
	_rewarded = false
	_round_end = -1


## endTurn 包装：云裳在出战成员里时记 1 格（同一回合一次）。本档还没有账本编号／订单就不去建
static func end_turn(logic) -> void:
	var s: XState = logic.state
	if s == null or _round_end == int(logic.turn) or not _has_order_context(s):
		return
	_round_end = int(logic.turn)
	if logic.actors.any(func(a): return XYunshang.own(a)):
		_optional(s, func(): return progress(s, "%s:%d" % [battle_id, int(logic.turn)]) != null)


## Game_Map.setup 包装：去未知战斗的地图时记上一张图（同图重进保留），去别处清掉
static func on_map_setup(s: XState, from: int, to: int) -> void:
	if not UNKNOWN.has(to):
		s.flags.erase(ORIGIN_FLAG)
	elif from != to:
		s.flags[ORIGIN_FLAG] = from


## Y.isImmortalClear
static func immortal_clear(s: XState, troop: int) -> bool:
	var route: Dictionary = UNKNOWN.get(s.map_id, {})
	if route.is_empty() or not (route.troops as Array).has(troop):
		return false
	var origin = s.flags.get(ORIGIN_FLAG)
	if origin == null and (s.map_id == 152 or s.map_id == 176):
		origin = s.unknown_origin
	if origin != null:
		return (route.immortal as Array).has(int(origin))
	return bool(route.get("unpaired", false)) or (route.get("legacy", []) as Array).has(int(s.variables.get(107, 0)))


## 跟到 v0.62.12（O-309·云裳天丝与订单回合）：不朽天丝每场 2 份（天丝成锦偶数次再多 2）；胜利时补记最后没走完的回合（v0.49，
## 一击结束的战斗也算 1 格订单进度）。false＝回到 v0.28：每场 1 份（偶数次多 1）、胜利不补记
static var V062 := true

## endBattle 包装（原 endBattle 之前）：胜利时补记本回合订单进度；胜利且是不朽的未知战斗，每场一次给不朽天丝
static func end_battle(logic, result: int) -> void:
	var s: XState = logic.state
	if V062 and s != null and result == 0 and battle_id != "" and int(logic.turn) > 0 and _has_order_context(s) \
			and logic.actors.any(func(a): return XYunshang.own(a)):
		_optional(s, func(): return progress(s, "%s:%d" % [battle_id, int(logic.turn)]) != null)
	if s == null or result != 0 or _rewarded or not immortal_clear(s, int(logic.troop_id)):
		return
	_rewarded = true
	var cloud = null
	for a in logic.actors:
		if XYunshang.own(a):
			cloud = a
	var bonus: bool = cloud != null and (cloud.skill_ids as Array).has(SILK_SKILL)
	_optional(s, func(): return transaction(s, func(p):
		p.clears = int(p.clears) + 1
		if bonus:
			p.bonusClears = int(p.get("bonusClears", 0)) + 1
		var unit := 2 if V062 else 1
		p.journal.append({"item": SILK, "delta": unit + (unit if bonus and int(p.bonusClears) % 2 == 0 else 0)})))


## gainItem 包装：这一件被直接失去时记移除（transaction 的重放会把它从背包拿掉）；账本不可用返回 false
static func lost(s: XState, item: Dictionary) -> bool:
	error = ""
	var uid := str(item.get("_yunUid", ""))
	if uid == "":
		return false
	# T829：若本档（身上／背包／方桌仓库）还有另一件相同 _yunUid 的天衣，先给被失去的这件分派独立新 _yunUid，
	# 既防止本次重放删错另一件，也防止账本写入原 _yunUid 的 remove 在后续读旧档时误伤留下的另一件。
	var has_sibling := false
	for e in _all_uid_gear(s):
		if not is_same(e, item) and str(e.get("_yunUid", "")) == uid:
			has_sibling = true
			break
	if has_sibling:
		var used := _used_uids(s)
		uid = _fresh_uid(used)
		item._yunUid = uid
	_remove_targets = [item]
	var ok := transaction(s, func(p):
		var op := {"remove": uid, "instance": str(item.get("instanceId", "")), "baseId": int(item.get("base", 0))}
		if WAREHOUSE_KEEP:
			op.src = "lose"  # O-696 T616：修复后的真失去，读更早的档照旧移除
		p.journal.append(op))
	_remove_targets = []
	return ok


# ---- 进阶 ----
## owned()：背包里的天衣（穿着的不算），照 $gameParty.armors() 的次序（YEP independentItemSort：按底子，同底子按实例先后，同 XItemScene.bag_gear）
static func owned(s: XState) -> Array:
	var list := s.gear.filter(func(e): return str(e.get("kind", "")) == "armor" and int(e.get("base", 0)) >= XYunshang.ROBE_FIRST and int(e.get("base", 0)) < XYunshang.ROBE_END)
	list.sort_custom(func(a, b): return [int(a.base), XItemScene.instance_no(a)] < [int(b.base), XItemScene.instance_no(b)])
	return list


## Y.robeLabel：「名字　编号N」（N＝在背包天衣里的第几件）
static func robe_label(s: XState, item: Dictionary) -> String:
	var list := owned(s)
	return "%s　编号%d" % [str(item.get("name", "")), list.find_custom(func(e): return is_same(e, item)) + 1]


## 可用于云裳进阶的背包天衣：天启篇排除已锁定天衣（T827 防误吞），西游档照原版同 owned(s)
static func advanceable_owned(s: XState) -> Array:
	var list := owned(s)
	if XTianqiAffixRoll.YUNSHANG_ROBE_V1 and XTianqiAffixRoll.on(s):
		return list.filter(func(e): return not XAlienation.locked(e))
	return list


## Y.advanceRequirements：够了返回 ""
static func requirements(s: XState, a: XActor) -> String:
	var st := XYunshang.stage(a)
	if st >= ADVANCE.size():
		return "已达进阶上限"
	var req: Dictionary = ADVANCE[st]
	if a.level < int(req.level):
		return "等级不足（需 %d 级）" % int(req.level)
	if s.item_count(SHARD) < int(req.shards):
		return "人道意志碎片不足（需 %d）" % int(req.shards)
	if advanceable_owned(s).size() < int(req.robes):
		if XTianqiAffixRoll.YUNSHANG_ROBE_V1 and XTianqiAffixRoll.on(s) and owned(s).size() >= int(req.robes):
			return "可用天衣不足：需要%d件（已锁定天衣须先解锁）" % int(req.robes)
		return "背包天衣不足：需要%d件（已装备天衣须先卸下）" % int(req.robes)
	return ""


static func needed(a: XActor) -> int:
	var st := XYunshang.stage(a)
	return int(ADVANCE[st].robes) if st < ADVANCE.size() else 0


## Y.advance(selected)：成功返回 ""
static func advance(s: XState, selected: Array) -> String:
	error = ""
	if not replay(s):
		return error
	var a := s.actor(XYunshang.ACTOR)
	var st := XYunshang.stage(a)
	if st >= ADVANCE.size() or a.level < int(ADVANCE[st].level):
		return "等级不足或已达进阶上限"
	var req: Dictionary = ADVANCE[st]
	if selected.size() != int(req.robes):
		return "天衣数量不符"
	var allowed := advanceable_owned(s)
	var seen := []
	for i in selected:
		if XTianqiAffixRoll.YUNSHANG_ROBE_V1 and XTianqiAffixRoll.on(s) and XAlienation.locked(i):
			return "已锁定天衣不可用于进阶，请先解锁"
		if not allowed.any(func(e): return is_same(e, i)) or seen.any(func(e): return is_same(e, i)):
			return "请选择背包中的不同天衣，已装备天衣须先卸下"
		seen.append(i)
	if s.item_count(SHARD) < int(req.shards):
		return "人道意志碎片不足"
	var used := _used_uids(s)
	var all_uid_items := _all_uid_gear(s)
	var claimed_uids := {}
	for i in selected:
		var u := str(i.get("_yunUid", ""))
		var clash := u == "" or claimed_uids.has(u)
		if not clash:
			for e in all_uid_items:
				if not is_same(e, i) and str(e.get("_yunUid", "")) == u:
					clash = true
					break
		if clash:
			u = _fresh_uid(used)
			i._yunUid = u
		claimed_uids[u] = true
	_remove_targets = selected.duplicate()
	var ok := transaction(s, func(p):
		p.journal.append({"item": SHARD, "delta": -int(req.shards)})
		for i in selected:
			p.journal.append({"remove": str(i._yunUid), "instance": str(i.get("instanceId", "")), "baseId": int(i.base), "src": "advance"})
		p.stage = st + 1)
	_remove_targets = []
	if not ok:
		return error
	XToast.show_text("云裳完成第 %d 次进阶" % (st + 1), true)
	return ""
