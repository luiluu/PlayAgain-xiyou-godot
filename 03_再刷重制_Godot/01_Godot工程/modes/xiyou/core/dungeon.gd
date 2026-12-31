class_name XDungeon
extends RefCounted
## 副本系统（框架维护约定「跨楼层共性系统 → 副本入口与上下文」）。参照：oracle/dungeon.json（mv_oracle/dungeon_probe.cjs，冻结 v0.28）。
## 副本本身是普通 MV 事件：入口门按开关 1561～1660 每档一页，选档后「Difficulty SetID 档」、扣挑战符文、变量 21/5 加一、
## 变量 6＝副本编号、变量 94＝宝箱档次、变量 450＝所选档、传进副本、ProhibitHangUp；逃离／通关／重置时把这些减回并「Difficulty SetID 1」。
## 解释器只把两条插件指令和事件结束、事件战斗交给这里；这里记一份副本上下文（随存档），并接副本 Boss 奖励（CE1439 的 Codex 脚本）。
## - 难度：Vitsuno「Difficulty SetID」直接改游戏难度。原版离开副本后难度停在 1（宝宝），选档后没进成（缺符文／要重置）也停在所选档，
##   要到下次换层／回大厅时公共事件 714 按难度开关恢复。O-038 改为离开或没进成时立即恢复进门前的难度。
## - 挂机：ProhibitHangUp 只关开关（$gameParty._hangUpSiwitch），运行中的挂机状态不动；原版要到大厅大工匠（Map004 EV7）处重开。
##   O-040 改为离开副本时恢复成进门前的开关。
## - 上下文：入口地图／事件、副本编号（变量 6）、所选档（450）、进门前难度与挂机开关、挑战符文、进入后的地图。不另存变量 5/6/21/94/450
##   与开关（它们本来就在 XState 里随存档），重读后照原版继续，不会重复扣符文。

const VAR_SEALED := 5      # 副本未重置（入口「请重置副本！」）
const VAR_ID := 6          # 当前副本编号
const VAR_INSIDE := 21     # 在副本内（枫叶回城、地图传送都被禁）
const VAR_LOOT := 94       # 宝箱档次
const VAR_TIER := 450      # 所选档：1 普通 2 冒险 3 勇士 4 王者

## O-038：离开副本（变量 21 归零后的 Difficulty SetID）或选档后没进成时，难度恢复成进门前；false 恢复原版。
static var restore_difficulty := true
## O-040：离开副本时挂机开关恢复成进门前；false 恢复原版（到大厅大工匠处重开）。
static var restore_hang_up := true
## T055（玩家 11-16「副本内可以存档回城，副本外刚好反过来」）：变量 21 是「在副本内」计数，进门加一、逃离／通关／重置减一，
## 枫叶回城（CE10 等 45 个回城公共事件）与存档（CE1）都要它＝0。两处会让它在副本外停在 −1：
## ① 抽奖强制存档（CE1431～1434；Map141「深渊:未知存在」进门就调 CE1434）先把变量 21 减一、调 CE1 存档、再加一。原版存档连地图解释器
##    一起存，读档后从存档那条接着跑、把这一减补回来；重制不存解释器，读档后存档里的变量 21 少一：在副本里存的读回来是 0，
##    逃离再减一就成 −1，从此副本外不能回城、不能存档，进副本反而是 0 能回城。true：这种「减一→调 CE1→加一」包着的存档
##    按加回后的值写进存档（同原版读档后的结果）；false 回旧写法（O-543）。
static var save_resume_fix := true
## ② 原版数据：猿神空间两扇门（Map128、Map154 事件 3）「重置副本」连减两次变量 21，重置完也是 −1（O-543）。
## true：变量 21 不会是负数——顶层事件结束时小于 0 就归零；「在副本内」只认大于 0；读档时按副本上下文修正旧档里残留的错值
## （见 repair_after_load）。false 回旧判断（≠0 算在副本内、不归零、读档不修）。
static var inside_repair := true

## installNativeEconomyRuntime：副本 Boss 熟练度与抽奖券
const TICKET := 1639
const FLOOR_DIV := 3
const MASTERY := [[1, 10, 1], [10, 30, 2], [50, 100, 3]]
const BOOK_RATE := 0.05
const BOSS_BOOKS := {221: 2240, 377: 2236, 603: 2237, 604: 2237, 605: 2237, 695: 2337}
## 甚尔、宿傩进阶石（installNativeTojiRuntime／installNativeSukunaRuntime 的 rollAdvanceStone）
const TOJI := {"actor": 171, "stone": 2935}
const SUKUNA := {"actor": 172, "stone": 2937}

## 最近一场事件战斗（BattleManager.setup 时记楼层，endBattle 记胜负）：Boss 奖励、神秘珠、种族补给只认这一场，各领一次
static var battle := {}
## 地图事件对照用：参照的 event_probe 只回调战斗结果、不走 BattleManager.endBattle，胜负不记（神秘珠、种族补给不发）
static var battle_end_counts := true


# ---- 入口定义 ----

## 从入口页的指令里读出副本入口：挑战符文、传送目的地、各档（Difficulty SetID 与变量 94 的范围）。
## 同时有 ProhibitHangUp、变量 21 加一与持有物品条件的才算副本入口，否则返回 {}（Map001 选难度、大厅挑战等不算）。
static func entry_spec(list: Array) -> Dictionary:
	var spec := {"rune": 0, "transfers": [], "tiers": [], "loot": []}
	var prohibit := false
	var enters := false
	for c in list:
		var p: Array = c.get("parameters", [])
		match int(c.code):
			356:
				var line := str(p[0])
				if line == "ProhibitHangUp":
					prohibit = true
				elif line.begins_with("Difficulty SetID "):
					var n := int(line.get_slice(" ", 2))
					if not spec.tiers.has(n):
						spec.tiers.append(n)
			111:
				if int(p[0]) == 8 and spec.rune == 0:
					spec.rune = int(p[1])
			122:
				if int(p[0]) == VAR_INSIDE and int(p[2]) == 1:
					enters = true
				if int(p[0]) == VAR_LOOT and int(p[3]) == 2:
					spec.loot.append([int(p[4]), int(p[5])])
			201:
				if int(p[0]) == 0:
					var to := [int(p[1]), int(p[2]), int(p[3])]
					if not spec.transfers.has(to):
						spec.transfers.append(to)
	return spec if prohibit and enters and spec.rune > 0 else {}


static func context(s: XState) -> Dictionary:
	return s.dungeon.get("context", {})


static func inside(s: XState) -> bool:
	return s.variable(VAR_INSIDE) > 0 if inside_repair else s.variable(VAR_INSIDE) != 0


## save_resume_fix：解释器在 list[at] 这条 117 调公共事件 ce_id 时问一句——是不是「变量 21 减 n → 调 CE1 存档 → 变量 21 加 n」。
## 是就返回 {21: n}：子游标里的存档按变量 21 加 n 后的值写（MVScript 存档分支），写完还原，不改当前局面。
static func save_bias(list: Array, at: int, ce_id: int) -> Dictionary:
	if not save_resume_fix or ce_id != 1 or at < 1 or at + 1 >= list.size():
		return {}
	var before: Dictionary = list[at - 1]
	var after: Dictionary = list[at + 1]
	if int(before.get("code", 0)) != 122 or int(after.get("code", 0)) != 122:
		return {}
	var a: Array = before.get("parameters", [])
	var b: Array = after.get("parameters", [])
	if a.size() < 5 or b.size() < 5:
		return {}
	# [起, 止, 操作 2 减／1 加, 操作数类型 0 常量, 值]
	if int(a[0]) != VAR_INSIDE or int(a[1]) != VAR_INSIDE or int(a[2]) != 2 or int(a[3]) != 0:
		return {}
	if int(b[0]) != VAR_INSIDE or int(b[1]) != VAR_INSIDE or int(b[2]) != 1 or int(b[3]) != 0 or int(b[4]) != int(a[4]):
		return {}
	return {VAR_INSIDE: int(a[4])}


## inside_repair：读档后修正变量 21（旧档兼容，不改存档结构）。有副本上下文（进门时记、离开时清）且变量 5（副本未重置）≥1
## 才算人在副本里，此时变量 21 应为 1；否则不在副本里，变量 21 小于 0 就归零，残留的上下文清掉（只按 O-040 恢复挂机开关，
## 难度不动——离开后玩家可能已自己改过）。返回修正说明，没改返回 ""。
static func repair_after_load(s: XState) -> String:
	if not inside_repair or s == null:
		return ""
	var v := int(s.variable(VAR_INSIDE))
	var ctx := context(s)
	var in_dungeon := not ctx.is_empty() and int(s.variable(VAR_SEALED)) >= 1
	if in_dungeon and v <= 0:
		s.set_variable(VAR_INSIDE, 1)
		return "变量21 %d→1（副本内）" % v
	if not in_dungeon and v < 0:
		s.set_variable(VAR_INSIDE, 0)
		if not ctx.is_empty():
			s.dungeon.erase("context")
			if restore_hang_up and bool(ctx.get("hangEnabled", false)):
				set_hang_up(s, true)
		return "变量21 %d→0（副本外）" % v
	return ""


# ---- 插件指令与事件钩子（MVInterpreter 调用） ----

## Vitsuno「Difficulty SetID N」
static func set_difficulty(s: XState, n: int, interp) -> void:
	var ctx := context(s)
	if not ctx.is_empty() and not inside(s):
		s.difficulty = n
		leave(s)
		return
	if ctx.is_empty() and not inside(s) and not s.dungeon.has("pending") and interp != null and interp._depth == 0:
		var spec := entry_spec(interp.list)
		if not spec.is_empty():
			s.dungeon.pending = {"entryMap": interp.map_id, "entryEvent": interp.event_id, "baseDifficulty": s.difficulty,
				"hangEnabled": XHangUp.enabled(s), "rune": spec.rune}
	s.difficulty = n
	XWeakChallenge.check(s)  # 弱者挑战 setDifficultyId 包装：最终战中改难度作废


## XdRs_HangUp「ProhibitHangUp / EnableHangUp」：只改开关
static func set_hang_up(s: XState, enabled: bool) -> void:
	s.flags["HangUpProhibited"] = not enabled


## 顶层事件结束：入口事件进了副本就记上下文，没进成就清掉（O-038 恢复难度）；
## 逃离事件没有「Difficulty SetID 1」的副本（二十三层陈塘关）变量 21 归零后也在这里离开，免得难度和挂机开关停在副本里
static func event_finished(s: XState) -> void:
	if s == null:
		return
	if inside_repair and s.variable(VAR_INSIDE) < 0:
		s.set_variable(VAR_INSIDE, 0)  # T055②：猿神空间重置连减两次等，顶层事件结束时不留负数
	if not s.dungeon.has("pending") and s.dungeon.has("context") and not inside(s):
		leave(s)
	if not s.dungeon.has("pending"):
		return
	var pending: Dictionary = s.dungeon.pending
	s.dungeon.erase("pending")
	if inside(s):
		pending.merge({"id": int(s.variable(VAR_ID)), "tier": int(s.variable(VAR_TIER)), "difficulty": s.difficulty, "map": s.map_id})
		s.dungeon["context"] = pending
	elif restore_difficulty:
		s.difficulty = int(pending.baseDifficulty)


## 离开副本（逃离、通关传回、入口重置）：清上下文；O-038 恢复难度，O-040 恢复挂机开关
static func leave(s: XState) -> void:
	var ctx := context(s)
	s.dungeon.erase("context")
	if ctx.is_empty():
		return
	if restore_difficulty:
		s.difficulty = int(ctx.baseDifficulty)
	if restore_hang_up and bool(ctx.hangEnabled):
		set_hang_up(s, true)


## 事件战斗（指令 301）：setup 时取 Boss 所在楼层，结束记胜负（result 0 为胜）
static func battle_finished(troop: int, result: int, map_id: int) -> void:
	battle = {"troop": troop, "floor": boss_floor(map_id), "won": result == 0 and battle_end_counts, "orb": false, "supply": false, "jinran": false}
	if battle.won:
		for t in XTianqiFukongParts.after_run(XState.current, troop, map_id):  # T919：芙空进阶稀有料（只启封档）
			XToast.show_text(t)
		for t in XTianqiMiemieziSoul.after_run(XState.current, troop, map_id):  # T921：咩咩子进阶用的荒魂（只启封档）
			XToast.show_text(t)


# ---- 副本 Boss 奖励（CE1439 的 Codex 脚本） ----

## installNativeHonghuangRuntime.mapFloor：沿地图树往上找名字里的「N层」或「十二层」。
## 启封先查固定层表（XTianqiEnemyLine.fixed_floor，D509，T928）：沿树找不到层号的图、名字里的「一层」不是塔层的勇者之塔都按表
## 34～36 层和开场生存战借的图不看名字，只认正在跑的那一层（XTianqiSummit.floor_on，T1016）
static func map_floor(map_id: int) -> int:
	var run := XTianqiSummit.floor_on(map_id)
	if run >= 0:
		return run
	var fixed := XTianqiEnemyLine.fixed_floor(map_id)
	if fixed > 0:
		return fixed
	var i := map_id
	var guard := 0
	while i > 0 and guard < 20:
		guard += 1
		var info := XDB.rec("MapInfos", i)
		if info.is_empty():
			break
		var f := parse_floor(str(info.get("name", "")))
		if f > 0:
			return f
		i = int(info.get("parentId", 0))
	return 0


## 正在打的这一场按哪一层：D505／D506 单独定了层的（主席、骑士线剧情战等，见 XTianqiEnemyLine.fight_begin）照那层，其余同 map_floor
static func fight_floor(map_id: int) -> int:
	var f := XTianqiEnemyLine.fight_floor(map_id)
	return f if f > 0 else map_floor(map_id)


static func parse_floor(t: String) -> int:
	var m := RegEx.create_from_string("(\\d+)\\s*层").search(t)
	if m:
		return int(m.get_string(1))
	m = RegEx.create_from_string("([一二三四五六七八九十]+)层").search(t)
	if not m:
		return 0
	const CN := "零一二三四五六七八九十"
	var s := m.get_string(1)
	if not s.contains("十"):
		return CN.find(s)
	var parts := s.split("十")
	return (CN.find(parts[0]) if parts[0] != "" else 1) * 10 + (CN.find(parts[1]) if parts[1] != "" else 0)


## CodexHonghuang.bossFloor：地图所在层，否则修行进度层（CodexZhenqi.progressFloor：变量 20 − 1，限 0～33）
static func boss_floor(map_id: int) -> int:
	var f := fight_floor(map_id)
	if f > 0:
		return f
	var s := XState.current
	return clampi(int(s.variable(20)) - 1, 0, 33) if s else 0


## 熟练度达到的最高一档的专属书掉率倍数（CodexEconomy.powerFactor）
static func power_factor(s: XState, troop: int) -> float:
	var n := int(s.boss_mastery.get(str(troop), 0))
	var f := 1.0
	for r in MASTERY:
		if n >= int(r[0]):
			f = float(r[2])
	return f


## CodexEconomy.bossReward（含 installNativeOrbRuntime 的神秘珠、installNativeRaceRuntime 的种族补给）。返回提示文字列表。
static func boss_reward(s: XState) -> Array:
	var toasts := []
	var t := int(battle.get("troop", 0))
	if t == 0:
		return toasts
	var n := int(s.boss_mastery.get(str(t), 0)) + 1
	s.boss_mastery[str(t)] = n
	var f := boss_floor(s.map_id)
	var extra := floori(maxi(0, f) / float(FLOOR_DIV))
	var bonus := 0
	var next := []
	for r in MASTERY:
		if n == int(r[0]):
			bonus += int(r[1])
		if next.is_empty() and n < int(r[0]):
			next = r
	var total := extra + bonus
	if total > 0:
		s.gain_item(TICKET, total)
	var name := RegEx.create_from_string("【[^】]*】").sub(str(XDB.rec("Troops", t).get("name", "")), "", true).split(",")[0].strip_edges()
	var msg := "%s 熟练度 %d 次：抽奖券 +%d" % [name, n, total]
	if extra > 0:
		msg += "（%d层 +%d%s）" % [f, extra, ("，熟练度 +%d" % bonus) if bonus > 0 else ""]
	if not next.is_empty():
		msg += "，再打 %d 次领 +%d%s" % [int(next[0]) - n, int(next[1]), ("、专属书掉率×%d" % int(next[2])) if int(next[2]) > 1 else ""]
	toasts.append(msg)
	var book := int(BOSS_BOOKS.get(t, 0))
	if book > 0 and MVInterpreter.random_float(s) < minf(1.0, BOOK_RATE * power_factor(s, t)):
		s.gain_item(book, 1)
		toasts.append("副本首领专属掉落：%s！" % str(XDB.rec("Items", book).get("name", "")))
	# 神秘珠（O.dropBossPearl：本场胜利、每场一次）
	if bool(battle.get("won", false)) and not bool(battle.get("orb", false)):
		battle.orb = true
		var drop := XOrbs.drop_boss_pearl(s, int(battle.floor))
		if not drop.is_empty():
			toasts.append(str(drop.toast))
	# 种族补给（R.claimSupply）
	var supply := race_supply(s)
	if supply != "":
		toasts.append(supply)
	# 法宝浸染（T602 J4）：启封副本首领四档异源（只胜、每场一次、不吃难度与掉率倍率）
	if bool(battle.get("won", false)) and not bool(battle.get("jinran", false)):
		battle.jinran = true
		var jn := XTianqiJinran.grant_dungeon_boss(s, int(battle.floor), int(s.variable(VAR_TIER)), t, n)
		if jn > 0:
			toasts.append("副本首领掉落：%s ×%d" % [XTianqiJinran.MATERIAL_NAME, jn])
	return toasts


## installNativeRaceRuntime.claimSupply：Boss 所在层落在 bands 第 k 段时记一次，第一次与每满 5 次各给一枚该段的祝福进阶石
static func race_supply(s: XState) -> String:
	var races = XDB.table("CodexRaces")
	if not (races is Dictionary) or not bool(battle.get("won", false)) or bool(battle.get("supply", false)):
		return ""
	battle.supply = true
	var rank := 0
	var bands: Array = races.get("bands", [])
	for i in bands.size():
		if int(battle.floor) >= int(bands[i][0]) and int(battle.floor) <= int(bands[i][1]):
			rank = i + 2
	if rank == 0:
		return ""
	var sup: Dictionary = s.race_supply
	for k in ["counts", "first", "inbox"]:
		if not sup.has(k):
			sup[k] = {}
	var key := str(rank)
	var n := int(sup.counts.get(key, 0)) + 1
	sup.counts[key] = n
	var total := 0
	if not bool(sup.first.get(key, false)):
		sup.first[key] = true
		total += 1
	if n >= 5:
		sup.counts[key] = n % 5
		total += 1
	if total == 0:
		return ""
	var id := int(races.stones[rank - 2])
	var before := s.item_count(id)
	s.gain_item(id, total)
	var pending := total - (s.item_count(id) - before)
	if pending > 0:
		sup.inbox[str(id)] = int(sup.inbox.get(str(id), 0)) + pending
	return "获得%s×%d%s" % [str(XDB.rec("Items", id).get("name", "")), total, "；背包已满，已暂存至种族祝福" if pending > 0 else ""]


## 甚尔／宿傩的进阶石（rollAdvanceStone）：甚尔已进阶或背包已有一枚、宿傩还差的枚数（3－进阶次数）不大于背包数时不掷；否则 1/50 得一枚
static func roll_advance_stone(s: XState, who: Dictionary) -> String:
	var rank := XAdvance.rank(s, int(who.actor))
	var need := (1 if rank < 1 else 0) if who == TOJI else 3 - rank
	if need <= 0:
		return ""
	var id := int(who.stone)
	if s.item_count(id) >= need:
		return ""
	var pity := XTianqiDrop.stone_counts(s, id)  # T830-C5：启封档角色在队时走保底，其余照原版独立掷
	if (not XTianqiDrop.roll_stone(s, id)) if pity else (MVInterpreter.random_int(0, 49, s) != 0):
		return ""
	s.gain_item(id, 1)
	return "获得了 %s！" % str(XDB.rec("Items", id).get("name", "甚尔进阶石" if who == TOJI else "咒王进阶石"))


# ---- 秘境抽奖（installNativeMijingDrawRuntime：CE1440 特殊被动书等） ----

## Lv1、Lv2、Lv3、LvMax 的权重（按档 I～IV）
const MIJING_WEIGHTS := {1: [70, 30, 0, 0], 2: [30, 55, 15, 0], 3: [0, 30, 55, 15], 4: [0, 0, 65, 35]}
static var _mijing := {}

## 物品备注 <CodexMijing: 系列,等级>：系列按物品 ID 顺序第一次出现排列，每系列 [Lv1, Lv2, Lv3, LvMax] 的物品 ID
static func mijing_pool() -> Dictionary:
	if not _mijing.is_empty():
		return _mijing
	var re := RegEx.create_from_string("<CodexMijing:\\s*([^,>]+?)\\s*,\\s*([1-4])\\s*>")
	var items = XDB.table("Items")
	for it in items:
		if not (it is Dictionary):
			continue
		var m := re.search(str(it.get("note", "")))
		if m:
			var fam: Array = _mijing.get(m.get_string(1), [0, 0, 0, 0])
			fam[int(m.get_string(2)) - 1] = int(it.id)
			_mijing[m.get_string(1)] = fam
	return _mijing


static func mijing_tier(floor_no: int) -> int:
	return 4 if floor_no >= 26 else 3 if floor_no >= 19 else 2 if floor_no >= 13 else 1


## CodexMijing.pickHere：按所在塔层的档位抽（见 mijing_pick）
static func mijing_pick_here(s: XState) -> int:
	var f := map_floor(s.map_id)
	if f <= 0:
		f = int(s.variable(20)) if s.variable(20) != 0 else 1
	return mijing_pick(s, mijing_tier(f))


## CodexMijing.pick(档位)：先等概率选系列，再按档位掷等级（没有该级的往下找；档位不在 1～4 按 1）
static func mijing_pick(s: XState, tier: int) -> int:
	var pool := mijing_pool()
	if pool.is_empty():
		return 0
	var fam: Array = pool.values()[floori(MVInterpreter.random_float(s) * pool.size())]
	var w: Array = MIJING_WEIGHTS.get(tier, MIJING_WEIGHTS[1])
	var r := MVInterpreter.random_float(s) * 100.0
	var level := w.size() - 1
	for i in w.size():
		if r < float(w[i]):
			level = i
			break
		r -= float(w[i])
	while level > 0 and int(fam[level]) == 0:
		level -= 1
	if int(fam[level]) != 0:
		return int(fam[level])
	for id in fam:
		if int(id) != 0:
			return int(id)
	return 0
