class_name XTianqiSkillLevel
extends RefCounted
## 【cc·天启篇·未经审查】技能等级重做第一张（T869，方案 v0.2 的 S1＋6.2 的 8 处；D495～D498）：招式归并、层数上限、旧档不压低。
## 只管天启篇存档里的我方角色；西游档、敌人照旧。总开关 ENABLED 默认开（T900，Kyo 12-22）；回退设 false，每一处都走原来那一行。上限降低会让 1～29 层伤害低 2%～12%，低层调怪归 T890。
## - 归并（GROUPS）：一招的各个阶段共用一个等级，表是 tianqi_data/skill_groups.json（03_转换工具/天启篇技能归并生成.py 生成）。
##   等级、次数记在 XBattler.mastery_group（招的根号 → [等级, 次数]），原来的 mastery_levels／mastery_uses 一个字不改，就是备份：关掉开关即还原。
##   读的时候取「归并记录」和「各技能号旧记录」里最高的，所以旧档不用迁移。
##   追加招（sub）学在身上才共用；没学的是内部结算，照旧读自己的（0 级）。几招共用的追加（parents）读那几招里最高的，自己不涨。
##   普攻：本人所有替换普攻共用技能 1 的等级；甚尔（各咒具各练各的）、宿傩（读来源招）除外。
## - 上限（CAP）：按变量 20（当前层，全工程只加不减）查表 4～10 级，不读变量 8、13，不靠大厅对话；练得比上限高的按原等级，只是不再涨。
## - 次数（USES，T887，方案 2.2）：升到第几级要用几次查 skill_groups.json 的 uses_by_level，十一个另有公式的招和渡鸦也用这张表。
##   到上限后接着记，最多存满下一级要的次数；上限一抬（XState.set_variable 写层数、读档后）存满的立刻升一级，次数归 0，所以不会连升两级。
##   「已存几次」就是 XSkillMastery.uses，「一级要几次」就是 XSkillMastery.usage_max，界面读这两个。
## - 起步（START，T887，方案 2.3）：第一次入队的人、队里的人新学会的招，从「当前上限 −3」起步，至少 1 级。只给一次没用过、也没有归并记录的招，
##   所以有记录的招不会变高也不会变低，离队再回来不会再抬。没入过队的人先不记，入队那一刻才按当时的上限给。
## - USES、START 都只写归并记录，要 GROUPS 开着才算数；关掉总开关旧记录原样。
## - 练的等级是 XSkillMastery.effective，实际等级（练的＋装备词条）是 XSkillMastery.actual；词条那一份由 XTianqiSkillAffix 给（S3，T873）。

const PATH := "res://modes/xiyou/tianqi_data/skill_groups.json"
const FLOOR_VAR := 20
const ATTACK := 1
const HALL_MAP := 4
const HALL_DOOR := 36
const OLD_CAP_VAR := 8
const PASSIVE_TYPE := 4  # 技能类型「被动」
const OLD_TOAST := "技能等级上限＝"

## 总开关
static var ENABLED := true
## 分开关（方案 6.4）：都要总开关开着才算数
static var CAP := true
static var GROUPS := true
static var USES := true
static var START := true

static var _caps: Array = []  # [[从第几层起, 上限]…]
static var _uses: Array = []  # [[从升到第几级起, 每级几次]…]
static var _start_below := 0  # 起步比当前上限低几级
static var _index := {}  # 角色号 → {技能号: [根, 是不是追加]}
static var _groups := {}  # 角色号 → {根: 表里那一行}
static var _attack := {}  # 共用的普攻技能号
static var _apart := {}  # 普攻不归并的角色
static var _loaded := false


static func on(s = null) -> bool:
	return ENABLED and XTianqiSkills.mastery_on(s)


static func cap_on(s = null) -> bool:
	return CAP and on(s)


static func groups_on(s = null) -> bool:
	return GROUPS and on(s)


static func uses_on(s = null) -> bool:
	return USES and groups_on(s)


static func start_on(s = null) -> bool:
	return START and groups_on(s) and cap_on(s)


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if XDataFile.missing(PATH):  # 发行包里没有
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not d is Dictionary:
		push_error("XTianqiSkillLevel: 读不了 " + PATH)
		return
	_caps = d.cap_by_floor
	_uses = d.uses_by_level
	_start_below = int(d.start_below)
	for id in d.attack_shared:
		_attack[int(id)] = true
	for id in d.attack_apart:
		_apart[int(id)] = true
	for a in d.actors:
		var index := {}
		var rows := {}
		for id in d.actors[a].attack:
			index[int(id)] = [ATTACK, false]
		for g in d.actors[a].groups:
			g.ids = (g.ids as Array).map(func(v): return int(v))
			g.sub = (g.get("sub", []) as Array).map(func(v): return int(v))
			g.parents = (g.get("parents", []) as Array).map(func(v): return int(v))
			rows[int(g.root)] = g
			for id in g.ids:
				index[id] = [int(g.root), g.sub.has(id)]
		_index[int(a)] = index
		_groups[int(a)] = rows


# ---- 上限 ----

## 当前层的上限
static func cap(s: XState = null) -> int:
	_load()
	if s == null:
		s = XState.current
	return cap_at(int(s.variable(FLOOR_VAR)) if s != null else 1)


## 在第 f 层时的上限
static func cap_at(f: int) -> int:
	_load()
	var out := XTianqiSkills.mastery_cap() if _caps.is_empty() else int(_caps[0][1])
	for r in _caps:
		if f >= int(r[0]):
			out = int(r[1])
	return out


## 到第几层上限才会高过 lv；own＝这一招自己的上限。再也不会高了返回 0
static func next_floor(lv: int, own: int) -> int:
	_load()
	for r in _caps:
		if mini(int(r[1]), own) > lv:
			return int(r[0])
	return 0


## 这一招能练到几级：表里的上限，已经练得更高的按现有等级（不压低）；标了不涨级的是 0
static func max_level(b, skill_id: int) -> int:
	var own := XSkillMastery.note_max(skill_id)
	if own <= 0:
		return 0
	var c := mini(own, cap())
	return maxi(c, XSkillMastery.level(b, skill_id)) if b != null else c


# ---- 次数和存次数 ----

## 这一招的次数归新表管：我方角色、不是内部结算的追加
static func counts(b, skill_id: int) -> bool:
	return b is XActor and uses_on() and not is_internal(b, skill_id)


## 升到 lv 级要用几次
static func need(lv: int) -> int:
	_load()
	var out := 0
	for r in _uses:
		if out == 0 or lv >= int(r[0]):
			out = int(r[1])
	return out


## 不算「已经练得更高」的上限
static func _open_cap(skill_id: int) -> int:
	var c := XSkillMastery.max_level(skill_id)
	if not cap_on() and int(XState.current.variable(13)) == 1:  # 单独关了层数上限：gain_level 还会夹变量 8，别把存的次数清掉
		c = mini(c, int(XState.current.variable(OLD_CAP_VAR))) if int(XState.current.variable(OLD_CAP_VAR)) > 0 else c
	return c


## 到了上限还能存次数：以后还有更高的级可升。练满的、几招共用的追加（自己不涨）、从来源招读等级的不存
static func can_bank(b, skill_id: int) -> bool:
	if not counts(b, skill_id):
		return false
	var g := row(b, root(b, skill_id))
	return (g.get("parents", []) as Array).is_empty() and not g.has("source") \
		and XSkillMastery.level(b, skill_id) < mini(XSkillMastery.note_max(skill_id), XTianqiSkills.mastery_cap())


## XSkillMastery.set_uses 的启封写法：够数且没到上限就升一级，到上限的存着，最多存满（旧档本来就更多的不削）
static func put_uses(b, skill_id: int, value: float) -> void:
	var lv := XSkillMastery.level(b, skill_id)
	var full := float(need(lv + 1))
	if value >= full and lv < _open_cap(skill_id):
		XSkillMastery.gain_level(b, skill_id, 1)
	else:
		write(b, skill_id, lv, minf(value, maxf(full, XSkillMastery.uses(b, skill_id))))


## 存满的招升一级：抬层数时、读档后调。只看归并记录，旧档没再用过的招不动
static func settle(s) -> void:
	if s == null or s != XState.current or not uses_on(s):
		return
	for a in s.actors.values():
		for r in a.mastery_group.keys():
			var id := _shown(a, int(r))
			var now := trained(a, id)
			if is_internal(a, id) or XSkillMastery.note_max(id) <= 0:
				continue
			if now[1] >= need(now[0] + 1) and now[0] < _open_cap(id):
				XSkillMastery.gain_level(a, id, 1)


## 一招拿哪个技能号出面（升级通告写它的名字）：身上学会的那一阶，没有就用根号
static func _shown(b, root_id: int) -> int:
	var g := row(b, root_id)
	var own: Array = (g.get("ids", []) as Array).filter(func(i): return b.skill_ids.has(i) and not (g.get("sub", []) as Array).has(i))
	return int(own[-1]) if not own.is_empty() else root_id


# ---- 起步 ----

static func start_level(skill_id: int, s = null) -> int:
	return mini(XSkillMastery.note_max(skill_id), maxi(1, cap(s) - _start_below))


## 不涨级的被动、功法：归并表外（通用书、装备招、自带被动）只认主动招。起步等级（_start）和界面（XTianqiSkillText.info）都问这里
static func fixed(a, skill_id: int) -> bool:
	var r := root(a, skill_id)
	if r == ATTACK or not row(a, r).is_empty():
		return false
	var rec := XDB.rec("Skills", skill_id)
	return int(rec.get("occasion", 3)) == 3 or int(rec.get("stypeId", 0)) == PASSIVE_TYPE


## 给一招起步等级：用过的、已经有记录的不动
static func _start(s, a, skill_id: int) -> void:
	var e := entry(a, skill_id)
	var r := int(e[0])
	var g := row(a, r)
	if XSkillMastery.note_max(skill_id) <= 0 or a.mastery_group.has(r) or _internal(a, skill_id, e) \
			or not (g.get("parents", []) as Array).is_empty() or g.has("source"):
		return
	if fixed(a, skill_id):
		return
	var was := trained(a, skill_id)
	if was[0] <= 0 and was[1] <= 0.0:
		a.mastery_group[r] = [start_level(skill_id, s), 0.0]


## XState.add_actor：人刚进队
static func joined(s, actor_id: int) -> void:
	if not start_on(s):
		return
	var a = s.actor(actor_id)
	if not attack_apart(actor_id):
		_start(s, a, ATTACK)
	for id in a.skill_ids:
		_start(s, a, id)


## XActor.learn_skill 之后：队里的人新学会一招。预览用的副本、读档时正在搭的角色不是当前存档里那一个，不算
static func learned(a, skill_id: int) -> void:
	var s = XState.current
	if s != null and start_on(s) and s.party.has(int(a.actor_id)) and is_same(s.actors.get(int(a.actor_id)), a) and a.skill_ids.has(skill_id):
		_start(s, a, skill_id)


# ---- 归并 ----

## [根, 是不是追加]；表里没有的自己就是一招
static func entry(b, skill_id: int) -> Array:
	_load()
	var actor := int(b.actor_id)
	var hit = (_index.get(actor, {}) as Dictionary).get(skill_id)
	if hit != null:
		return hit
	if _attack.has(skill_id) and not _apart.has(actor):
		return [ATTACK, false]
	return [skill_id, false]


static func root(b, skill_id: int) -> int:
	return int(entry(b, skill_id)[0])


static func row(b, root_id: int) -> Dictionary:
	_load()
	return (_groups.get(int(b.actor_id), {}) as Dictionary).get(root_id, {})


## 这个技能号按哪一类算（普攻／爆发／大招／常规·…／治疗／复活／功能）。一组里各阶段类别可能不同（芙空两条觉醒路），要按号读，别直接读组的 type
static func type_of(b, skill_id: int) -> String:
	var r := root(b, skill_id)
	if r == ATTACK:
		return "普攻"
	var g := row(b, r)
	return str((g.get("types", {}) as Dictionary).get(str(skill_id), g.get("type", "")))


static func same(b, x: int, y: int) -> bool:
	return groups_on() and root(b, x) == root(b, y)


## 没学在身上的追加招：内部结算，用自己的旧记录
static func _internal(b, skill_id: int, e: Array) -> bool:
	return bool(e[1]) and not b.skill_ids.has(skill_id)


static func is_internal(b, skill_id: int) -> bool:
	return _internal(b, skill_id, entry(b, skill_id))


## 练的 [等级, 本级已用次数]
static func trained(b, skill_id: int) -> Array:
	var e := entry(b, skill_id)
	if _internal(b, skill_id, e):
		return _raw(b, skill_id)
	var r := int(e[0])
	var g := row(b, r)
	var best := [0, 0.0]
	if not (g.get("parents", []) as Array).is_empty():
		for p in g.parents:
			best = _higher(best, [trained(b, p)[0], 0.0])
		return best
	var kept = b.mastery_group.get(r)
	if kept is Array:
		best = [int(kept[0]), float(kept[1])]
	if r == ATTACK:  # 普攻号太多，倒过来扫身上有记录的
		for id in b.mastery_levels:
			if root(b, int(id)) == ATTACK:
				best = _higher(best, _raw(b, int(id)))
		for id in b.mastery_uses:
			if not b.mastery_levels.has(id) and root(b, int(id)) == ATTACK:
				best = _higher(best, _raw(b, int(id)))
		return best
	for id in g.get("ids", [r]):
		if not (g.get("sub", []) as Array).has(id):
			best = _higher(best, _raw(b, id))
	return best


static func _raw(b, skill_id: int) -> Array:
	return [int(b.mastery_levels.get(skill_id, 0)), float(b.mastery_uses.get(skill_id, 0.0))]


static func _higher(x: Array, y: Array) -> Array:
	return y if y[0] > x[0] or (y[0] == x[0] and y[1] > x[1]) else x


static func write(b, skill_id: int, lv: int, used: float) -> void:
	var e := entry(b, skill_id)
	if _internal(b, skill_id, e):
		b.mastery_levels[skill_id] = lv
		b.mastery_uses[skill_id] = used
	elif (row(b, int(e[0])).get("parents", []) as Array).is_empty():  # 几招共用的追加不自己涨
		b.mastery_group[int(e[0])] = [lv, used]


## 装备词条（XTianqiSkillAffix）该看哪几招：[[根号, 那一招练的等级（−1＝就是本招）]…]。
## 几招共用的追加看它的几个本招；没学在身上的追加是内部结算，一招都不看（留给 S4）
static func bonus_roots(b, skill_id: int) -> Array:
	var e := entry(b, skill_id)
	if _internal(b, skill_id, e):
		return []
	var parents: Array = row(b, int(e[0])).get("parents", [])
	return parents.map(func(p): return [root(b, p), XSkillMastery.level(b, p) if groups_on() else -1]) if not parents.is_empty() else [[int(e[0]), -1]]


## 归并表里这个角色的各招（一招一行）
static func actor_groups(actor_id: int) -> Array:
	_load()
	return (_groups.get(actor_id, {}) as Dictionary).values()


## 普攻不归并的角色（甚尔各咒具各练各的，宿傩读来源招）
static func attack_apart(actor_id: int) -> bool:
	_load()
	return _apart.has(actor_id)


## 一招的全部技能号
static func ids_of(actor_id: int, root_id: int) -> Array:
	_load()
	return (_groups.get(actor_id, {}) as Dictionary).get(root_id, {}).get("ids", [root_id])


# ---- 大厅进塔的门（Map004 EV036）：原来在这里抬变量 8、弹「技能等级上限＝11」 ----

static func skips_cap_write(map_id: int, event_id: int, first: int, last: int) -> bool:
	return first == OLD_CAP_VAR and last == OLD_CAP_VAR and map_id == HALL_MAP and event_id == HALL_DOOR and cap_on()


static func skips_toast(text: String) -> bool:
	return text.begins_with(OLD_TOAST) and cap_on()


# ---- 存档 ----

static func to_save(b) -> Dictionary:
	var out := {}
	for k in b.mastery_group:
		out[str(k)] = (b.mastery_group[k] as Array).duplicate()
	return out


static func from_save(b, d) -> void:
	b.mastery_group.clear()
	if d is Dictionary:
		for k in d:
			if str(k).is_valid_int() and d[k] is Array and d[k].size() == 2 and d[k].all(func(v): return v is int or v is float):
				b.mastery_group[int(k)] = [int(d[k][0]), float(d[k][1])]
