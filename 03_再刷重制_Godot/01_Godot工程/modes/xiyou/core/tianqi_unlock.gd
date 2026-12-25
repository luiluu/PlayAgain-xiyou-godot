class_name XTianqiUnlock
extends RefCounted
## 【cc·未经审查】启封角色解锁（T922；设计：私密仓《芙空与咩咩子：进阶与解锁 v0.2》第四节，Kyo 已定）。
## - 芙空 181：炼狱或证道，max_rounds 回合内打赢 36 层骑士战。
## - 咩咩子 182：芙空已解锁后，带芙空上场，在炼狱或证道再赢一次 36 层，不限回合。
##   解锁芙空的那一场不能同时解锁咩咩子：结算时先照一份「开打前谁已解锁」，两条都按这一份判。
## 规则写在 tianqi_data/rewards.json 的 unlocks（角色 key → 难度、回合上限、要先解锁谁、要谁上场）；加人只加表。
## 记在全局配置 codexTianqiUnlocks（跨存档、只增不减；XConfigTransfer 的进度名单里有它，不随「导出配置」走）。
## 角色能不能用统一问 XTianqiPlaceholders.formally_unlocked()，它读这里的 unlocked()。
##
## 出战名单也在这里记，五条悟「最强之名」（XGojo.strongest_check）共用：
## - starters：开战时站在场上的人（五条悟照旧只看这个）；
## - fight.fielded：开战时的人（含开场被异化夺舍走的）＋中途换上来的助力位，倒下、换下都算上过场。
## 一场只结算一次：settle 一进来就把 fight 清掉；打输、逃跑、中途退出、不是这份存档打的都不算。
## 开关：ENABLED＝false 时没人能解锁，也当作都没解锁（配置里的记录不动）。

static var ENABLED := true

static var starters: Array = []
## 最近一场天启篇战斗：{state 存档实例号, fielded 上过场的角色号, result 结果（-1 没打完）, rounds 打完时的回合数}
static var fight := {}


# ---- 战斗里记名单（XBattleLogic 调；西游档不记） ----

static func start_battle(logic, everyone: Array) -> void:
	starters = []
	fight = {}
	if not XTianqi.active(logic.state):
		return
	starters = _ids(logic.actors)
	fight = {"state": logic.state.get_instance_id(), "fielded": _ids(everyone), "result": -1, "rounds": 0}


static func _ids(list: Array) -> Array:
	return list.filter(func(x): return x is XActor).map(func(x): return int(x.actor_id))


## 助力位换上场
static func note_fielded(a: XActor) -> void:
	if not fight.is_empty() and not fight.fielded.has(int(a.actor_id)):
		fight.fielded.append(int(a.actor_id))


static func end_battle(logic, result: int) -> void:
	if not fight.is_empty():
		fight.result = result
		fight.rounds = int(logic.turn)


# ---- 规则、记录 ----

static func rule(id: int) -> Dictionary:
	var t = XTianqiRewards.data().get("unlocks", {}).get(_key(id))
	return t if t is Dictionary else {}


static func _key(id: int) -> String:
	return str(XTianqiPlaceholders.ROSTER.get(id, {}).get("key", ""))


static func _id_of(key: String) -> int:
	for id in XTianqiPlaceholders.ROSTER:
		if _key(id) == key:
			return id
	return 0


static func unlocked(id: int) -> bool:
	return ENABLED and not rule(id).is_empty() and XConfig.tianqi_unlocked(_key(id))


## 36 层骑士战打赢后结算（XTianqiRewards.after_final，首次和再挑战都走）：返回这一场新解锁的角色号
static func settle(s: XState) -> Array:
	var f := fight
	fight = {}
	if not ENABLED or f.is_empty() or int(f.result) != 0 or not XTianqi.active(s) or int(f.state) != s.get_instance_id():
		return []
	var ids: Array = XTianqiPlaceholders.ids().filter(func(id): return not rule(id).is_empty())
	var before: Array = ids.filter(func(id): return XTianqiPlaceholders.formally_unlocked(id))
	var out := []
	for id in ids:
		if not before.has(id) and _met(rule(id), f, before, str(s.flags.tianqi.get("difficulty", ""))):
			XConfig.tianqi_unlock_mark(_key(id))
			out.append(id)
	return out


static func _met(r: Dictionary, f: Dictionary, before: Array, difficulty: String) -> bool:
	if not (r.get("difficulties", []) as Array).has(difficulty):
		return false
	if r.has("max_rounds") and int(f.rounds) > int(r.max_rounds):
		return false
	if r.has("needs") and not before.has(_id_of(str(r.needs))):
		return false
	return not r.has("with") or f.fielded.has(_id_of(str(r.with)))


# ---- 玩家文字（待小A 审；T930 里没有这几句） ----

static func toast(id: int) -> String:
	var nm := XTianqiPlaceholders.name_of(id)
	return "%s已解锁：之后天启篇的候选池里会出现%s。" % [nm, nm]


## 图鉴剪影下的一行条件；没有解锁规则的角色返回空
static func condition_text(id: int) -> String:
	var r := rule(id)
	if r.is_empty() or not ENABLED:
		return ""
	var where := "或".join(PackedStringArray((r.get("difficulties", []) as Array).map(func(k): return str(XTianqi.difficulty(str(k)).get("name", k)))))
	var need := "解锁%s后，" % XTianqiPlaceholders.name_of(_id_of(str(r.needs))) if r.has("needs") else ""
	var team := "携%s上场，" % XTianqiPlaceholders.name_of(_id_of(str(r.with))) if r.has("with") else ""
	var rounds := " %d 回合内" % int(r.max_rounds) if r.has("max_rounds") else ""
	return "解锁条件：%s%s于%s难度%s击败 36 层骑士" % [need, team, where, rounds]
