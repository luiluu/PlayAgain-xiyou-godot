class_name XTianqiReid
extends RefCounted
## 【cc·未经审查】天启篇 183 轮回者·里德（T915；设计：私密仓《天启篇_全角色技能重构_v0.3》第 11 节，口径：T915_口径答复）。
## 边界：只在天启篇存档生效；没开放（XTianqiPlaceholders.unlocked）时照占位那一套隐藏。西游档每个入口都原样返回。
## 招的系数、说明、类别写在 tianqi_data/skill_rework.json（11701～11714，状态 11701～11711），这里只管机制：
## - 六道：英勇打击占攻击指令那一格（command_attack），按 人→畜生→饿鬼→修罗→地狱→天 转；每次行动（再释放、派生不算）进一格。
##   它不是「普攻」：attack_skill_id 仍是 1，反击、派生、混乱、被沉默时打的是普通一击；普攻装备、连击、攻击次数、普攻等级都不吃。
## - 轮回：累计走满六格得 1 层，最多 3 层；每层六道 +10%（伤池，不进单段上限）；满 3 层时天道换成打全体（11707）。
## - 定：下一次英勇打击打完不进格；转：立刻进一格（算进六格）。都不占行动、同一回合各最多一次、冷却 3。
## - 转世：倒下时有轮回层就用 1 层以 30% 生命站起，每场一次；走 remove_state(1)，禁复活照样拦。
##   没站起来、或由别人救起来的：层数清空，轮盘回人道。
## - 起手道存 flags.tianqi.reid.start（XTianqiSave 分区 reid），在技能页点「决心」换。
## 开关：ENABLED＝false 回到占位（不能入队、没有招）。

static var ENABLED := true

const ACTOR := 183
const CLASS := 181
const TEMPLATE_CLASS := 11
const DAOS := [11701, 11702, 11703, 11704, 11705, 11706]
const HEAVEN := 11706
const HEAVEN_ALL := 11707
const HUNGRY := 11703
const HOLD := 11708
const TURN := 11709
const RESOLVE := 11710
const NOVICE := 11711
const REBIRTH := 11712
const FOUR_SOULS := 11713
const HEAD_HIGH := 11714
const ST_DAO := 11701  # 11701～11706 当前这一道
const ST_LAYER := 11707  # 11707～11709 轮回·一～三
const ST_HOLD := 11710
const DAO_NAMES := ["人道", "畜生道", "饿鬼道", "修罗道", "地狱道", "天道"]
const FOUR := [8, 9, 10, 11]
const LAYER_MAX := 3
const LAYER_PCT := 10  # 每层轮回：六道伤害 +10%
const DRAIN_PCT := 30  # 饿鬼道：伤害的 30% 回给自己
const HEAVEN_HEAL_PCT := 10  # 天道：全队回最大生命 10%，每名在场四小强 +5
const SOUL_HEAL_PCT := 5
const SOUL_DMG_PCT := 5
const REBIRTH_PCT := 30
const WTYPES := 12  # 武器类型 1～12（System.weaponTypes）
const ARMOR := 8002  # 专属法宝「六道木剑」
const ARMOR_SLOT_TYPE := 13
const TEMPLATE_ARMOR := 4581  # 同五条悟眼罩（XGojo.TEMPLATE_ARMOR）
## 数同五条悟眼罩（XGojo.FABAO_NOTE，T913：超强者输出型专属法宝 12 件的中位），主攻一列归到物攻、副攻归魔攻
const FABAO_NOTE := "\n<Magic Weapon>\n<Init Exp: 0>\n<Init Level: 1>\n<Max Level: 888>\n<mhp Param +17 per Level>\n<mmp Param +19 per Level>\n<atk Param +32 per Level>\n<def Param +17 per Level>\n<mat Param +15 per Level>\n<mdf Param +17 per Level>\n<agi Param +18 per Level>\n<luk Param +15 per Level>\n<quality:9>\n<ici:9>"
const ADVANCE_ROW := 521
const SAVE_SECTION := "reid"

static var _d := {}  # XActor → {pos, steps, layers, hold, hold_turn, skip_turn, reborn, fell, drain, start, walked, last}
static var _logic: WeakRef = null
static var _class_cache := {}
static var _actor_cache := []
static var _armor_cache := {}


static func on(s = null) -> bool:
	return ENABLED and XTianqi.active(s if s != null else XState.current)


static func own(a) -> bool:
	return a is XActor and int(a.actor_id) == ACTOR and on()


static func knows(a, id: int) -> bool:
	return own(a) and a.skill_ids.has(id)


static func is_dao(id: int) -> bool:
	return id >= DAOS[0] and id <= HEAVEN_ALL


# ---- 名单、数据（XDB.rec 的表外视图，只在天启篇存档可见） ----

static func owns_actor(id: int) -> bool:
	return ENABLED and id == ACTOR


## 候选池、档位：开新局时当前存档还不是天启篇，只看开放了没有
static func locked(id: int) -> bool:
	return id == ACTOR and not (ENABLED and XTianqiPlaceholders.unlocked(ACTOR))


## 进不进随机阵容、通关抽角色、超强者名单：只认正式开放，本机自选（T937）放开的不进
static func pool_locked() -> bool:
	return not (ENABLED and XTianqiPlaceholders.formally_unlocked(ACTOR))


static func touches_actor(id: int) -> bool:
	return ENABLED and id == ACTOR and XTextFix.tq_on()  # 读档途中认目标档（同 XTianqiFukong.touches_actor，T937）


static func actor_rec(base: Dictionary) -> Dictionary:
	if _actor_cache.size() == 2 and is_same(_actor_cache[0], base):
		return _actor_cache[1]
	var r: Dictionary = base.duplicate(true)
	r.classId = CLASS
	r.equips = [0, 0, 0, 0, 0]
	r.initialLevel = 1
	r.maxLevel = 99
	r.profile = "「英勇打击」依六道轮转，走满一轮获 1 层轮回。"
	r.traits = (r.get("traits", []) as Array).filter(func(t): return int(t.code) != 43)  # 11 号本体自带的决心（33）换成 11710
	r.note = "<Actorquality: 10>\n<ActorNote>走完一整轮回来的初心者，只会「英勇打击」，依六道轮转出招。</ActorNote>\n<KyoTier:超强者>"
	r.meta = XTianqiSkills.parse_meta(r.note)
	_actor_cache = [base, r]
	return r


static func has_class(id: int) -> bool:
	return ENABLED and id == CLASS and XTextFix.tq_on()


## 职业：11 号的职业去掉自带习得，招走 skill_rework.json 的 learn
static func class_rec(id: int, t: Array) -> Dictionary:
	if not _class_cache.has(id):
		var r: Dictionary = (t[TEMPLATE_CLASS] as Dictionary).duplicate(true)
		r.id = id
		r.name = "轮回者"
		r.learnings = []
		_class_cache[id] = r
	return _class_cache[id]


## 图鉴用：[[等级, 技能号]…]。招写在 skill_rework.json 的 learn，职业表是空的，图鉴只看职业表就一条都没有；别人、没开放时给空
static func book_learn(id: int) -> Array:
	return XTianqiSkills.data().get("learn", {}).get(str(id), []) if touches_actor(id) and not locked(id) else []


## 初心：会了就能拿任何类型的武器（防具类型 11 号职业本来就全开）；专属装备另有角色要求，不放开。返回要补的特性
static func novice_traits(a) -> Array:
	if not knows(a, NOVICE):
		return []
	return range(1, WTYPES + 1).map(func(w): return {"code": 51, "dataId": w, "value": 1})


static func has_armor(id: int) -> bool:
	# 本机自选闸门关着读选过他的档：人丢了，脱在背包、仓库里的木剑还在，记录照给（T937）
	return id == ARMOR and on() and (not locked(ACTOR) or XTianqiPlaceholders.picked(XState.current, ACTOR))


## 六道木剑：按正常专属法宝走（等级、喂入、浸染，本命登记在 jinran.json 183 行），外加「开战自带 1 层轮回」
static func armor_rec(t: Array) -> Dictionary:
	if _armor_cache.is_empty() and t.size() > TEMPLATE_ARMOR and t[TEMPLATE_ARMOR] is Dictionary:
		var r: Dictionary = (t[TEMPLATE_ARMOR] as Dictionary).duplicate(true)
		var who := XTianqiPlaceholders.name_of(ACTOR)
		r.id = ARMOR
		r.name = "六道木剑"
		r.description = "法宝\n%s携行一整轮的木剑，剑身刻有六道。" % who
		r.traits = []
		r.note = "<req_level:1>\n<req_actors: %d>\n<pos=APs text=\\c[2]专属：%s size=18 color=rgba(255,255,255,1) line=false align=0>\n<pos=APs text=\\c[1]特效：开战时自带 1 层轮回 size=18 color=rgba(255,255,255,1) line=false align=0>" % [ACTOR, who]
		r.note += FABAO_NOTE
		r.meta = XTianqiSkills.parse_meta(r.note)
		if r.get("equipment") is Dictionary:
			r.equipment.requirements = {"actors": [ACTOR]}
			r.equipment.variance = 0
		_armor_cache = r
	return _armor_cache


static func wears_sword(a) -> bool:
	return own(a) and a.equip_list().any(func(e): return e is Dictionary and int(e.get("base", e.get("id", 0))) == ARMOR)


## 入队（XState.add_actor）：没带六道木剑就背包里拿或给一件，装进专属法宝那一格（同五条悟眼罩）
static func on_join(s, id: int) -> void:
	if id != ACTOR or not on(s):
		return
	var a: XActor = s.actor(ACTOR)
	var slot := a.equip_slots().find(ARMOR_SLOT_TYPE)
	if slot < 0 or wears_sword(a):
		return
	var idx: int = s.gear.find_custom(func(e): return e.kind == "armor" and int(e.base) == ARMOR)
	if idx < 0:
		s.gain_gear("armor", ARMOR, 1)
		idx = s.gear.find_custom(func(e): return e.kind == "armor" and int(e.base) == ARMOR)
	if idx < 0:
		return
	var item: Dictionary = s.gear[idx]
	s.gear.remove_at(idx)
	var worn = a.equips[slot]
	if worn is Dictionary and not worn.is_empty():
		s.gear.append(worn)
	a.equips[slot] = item
	a.refresh_passive()


## 四次进阶（50／60／70／80 级，材料照五条悟旧版表，魂灯直接写 188）：每次学通用的超越极限，第四次另学「昂首」
static func patch_plugins(p: Dictionary) -> void:
	if not ENABLED or not p.get("Star_ActorAdvanced") is Dictionary:
		return
	var adv: Dictionary = p.Star_ActorAdvanced
	var rows := [[50, 100000, "[[188,1]]", "[1240]"], [60, 500000, "[[188,2],[180,15]]", "[1241]"], [70, 100000, "[[188,3],[180,30]]", "[1242]"], [80, 100000, "[[188,6],[180,30]]", "[1244,%d]" % HEAD_HIGH]]
	for i in rows.size():
		var key := "Advanced %d" % (ADVANCE_ROW + i)
		if str(adv.get(key, "")).strip_edges() != "":
			push_error("XTianqiReid: 进阶行 %s 已被占用" % key)
			return
		var r: Array = rows[i]
		adv[key] = JSON.stringify({"AdvancedName": "轮回者·里德" + ["一阶", "二阶", "三阶", "四阶"][i], "AdvancedActNum": str(i), "AdvancedActNumMaX": "4",
			"AdvancedActId": str(ACTOR), "AdvancedActLevel": str(r[0]), "AdvancedGold": str(r[1]), "AdvancedItem": r[2],
			"AdvancedSkiId": r[3], "AdvancedForId": "[]", "AdvancedNote": "\"\""})


# ---- 起手道（存档） ----

static func fill(d: Dictionary) -> void:
	d["start"] = clampi(int(d.get("start", 0)), 0, 5)


static func start_of(s = null) -> int:
	var st = s if s != null else XState.current
	if not on(st):
		return 0
	var d = XTianqiSave.peek(st, SAVE_SECTION)
	return clampi(int(d.get("start", 0)), 0, 5) if d is Dictionary else 0


## 技能页点「决心」：换到下一道，返回新的起手道名
static func cycle_start(s) -> String:
	if not on(s):
		return ""
	var d: Dictionary = XTianqiSave.section(s, SAVE_SECTION)
	d["start"] = (start_of(s) + 1) % 6
	return DAO_NAMES[int(d.start)]


## 技能页那一行「英勇打击」：放起手那一道的卡（名字和「▶」跟着起手道走），等级、熟练度本来就六道共用
static func menu_skill(a, sk: Dictionary) -> Dictionary:
	return XDB.rec("Skills", DAOS[start_of()]) if int(sk.get("id", 0)) == DAOS[0] and own(a) else sk


## 技能页「英勇打击·某道」那一行不写「战斗专用」：两列窄格里会把道名挤掉
static func hide_reason(a, sk: Dictionary) -> bool:
	return own(a) and is_dao(int(sk.get("id", 0))) and int(sk.get("occasion", 0)) == 1


# ---- 战斗内状态 ----

static func data(a) -> Dictionary:
	if not _d.has(a):
		_d[a] = {"pos": start_of(), "steps": 0, "layers": 0, "hold": false, "hold_turn": -1, "skip_turn": -1, "reborn": false, "fell": false, "drain": 0.0,
			"start": start_of(), "walked": [], "last": -1}
	return _d[a]


static func layers(a) -> int:
	return int(_d[a].layers) if own(a) and _d.has(a) else 0


## 现在这一下是哪个技能号（不在战斗里＝起手那一道）
static func current_id(a) -> int:
	if not _d.has(a):
		return DAOS[start_of()]
	return id_at(int(_d[a].pos), int(_d[a].layers))


static func id_at(pos: int, n: int) -> int:
	return HEAVEN_ALL if pos == 5 and n >= LAYER_MAX else int(DAOS[pos])


## 攻击指令那一格放什么：183 换成当前这一道，放不了（沉默、封印等）退回普通一击；别人照原样
static func command_attack(logic, a) -> Dictionary:
	if knows(a, DAOS[0]):
		var sk := XDB.rec("Skills", current_id(a))
		if not sk.is_empty() and (logic == null or logic.can_use(a, sk)):
			return sk
	return a.attack_skill()


## 指令窗那一格的字
static func command_text(a, sk: Dictionary) -> String:
	return str(sk.name) if own(a) and is_dao(int(sk.get("id", 0))) else a.attack_command_text()


## 战斗技能列表不列六道（在攻击指令那一格）
static func listed(a, sk: Dictionary) -> bool:
	return not (own(a) and is_dao(int(sk.get("id", 0))))


## 走一格；满六格得 1 层
static func _advance(d: Dictionary) -> void:
	d.pos = (int(d.pos) + 1) % 6
	d.steps = int(d.steps) + 1
	if int(d.steps) >= 6:
		d.steps = 0
		d.layers = mini(LAYER_MAX, int(d.layers) + 1)


static func _reset_wheel(d: Dictionary) -> void:
	d.pos = 0
	d.steps = 0
	d.hold = false
	d.start = 0
	d.walked = []
	d.last = -1


## 状态栏：当前这一道、轮回层数、定
static func _sync(logic, a) -> void:
	var d := data(a)
	var want := []
	if a.is_alive():
		want.append(ST_DAO + int(d.pos))
		if int(d.layers) > 0:
			want.append(ST_LAYER + int(d.layers) - 1)
		if bool(d.hold):
			want.append(ST_HOLD)
	for id in range(ST_DAO, ST_HOLD + 1):
		if a.state_ids.has(id) and not want.has(id):
			logic._state_remove(a, id)
	var removed: Array = a.runtime_result.get("removedStates", [])
	for id in want:
		if not a.state_ids.has(id):
			removed.erase(id)  # P2-6：同次行动先切道移除、收尾反伤致死又当场转世重挂同道时，清掉本行动 removedStates 拦截
			logic._state_add(a, id)


static func start_battle(logic) -> void:
	_d.clear()
	_logic = weakref(logic) if logic != null and on(logic.state) else null
	if _logic == null:
		return
	for a in logic.actors:
		_first_enter(logic, a)


## 每人每场只建一次：起手道、六道木剑给的 1 层。开战在场的在 start_battle 建，助力位的第一次换上来时建
static func _first_enter(logic, a) -> void:
	if not own(a) or _d.has(a):
		return
	var d := data(a)
	d.pos = start_of(logic.state)
	d.start = d.pos
	d.layers = 1 if wears_sword(a) else 0


## 战斗中换人（XBattleLogic.tianqi_swap）：换下的收起状态栏图标，轮盘、层数、定、转世用没用过都留着；换上的没来过就建，来过就接着用
static func on_swap(logic, out, h) -> void:
	if own(out) and _d.has(out):
		for id in range(ST_DAO, ST_HOLD + 1):
			if out.state_ids.has(id):
				logic._state_remove(out, id)
	if own(h) and _logic != null and is_same(_logic.get_ref(), logic):
		_first_enter(logic, h)
		h.runtime_result = XResourceContext.empty_result()  # 换下时收图标留的「刚解除」没人清，不清的话同一个图标加不回来
		_sync(logic, h)


static func setup_done(logic) -> void:
	for a in _d:
		if own(a):
			_sync(logic, a)


static func end_battle(logic) -> void:
	if logic != null:
		for a in _d:
			if a is XActor:
				for id in range(ST_DAO, ST_HOLD + 1):
					if a.state_ids.has(id):
						logic._state_remove(a, id)
	_d.clear()
	_logic = null


# ---- 出招 ----

## 不占行动的两招（行动收尾不减状态回合）
static func is_free(skill) -> bool:
	return skill is Dictionary and int(skill.get("id", 0)) in [HOLD, TURN] and skill.has("stypeId") and on()


static func meets(a, skill: Dictionary) -> bool:
	var id := int(skill.get("id", 0))
	if not id in [HOLD, TURN] or not skill.has("stypeId") or not own(a) or not _d.has(a):
		return true
	var logic = _logic.get_ref() if _logic != null else null
	if logic == null:
		return true
	return not bool(_d[a].hold) and int(_d[a].hold_turn) != int(logic.turn) if id == HOLD else int(_d[a].skip_turn) != int(logic.turn)


## 出手那一刻：主行动给一条 reid_dao 事件（再释放、派生不给）
static func begin(u, skill: Dictionary, primary := true) -> Array:
	var id := int(skill.get("id", 0))
	if not own(u) or not _d.has(u) or not is_dao(id):
		return []
	if not primary:
		return []
	var d: Dictionary = _d[u]
	d.drain = 0.0
	d.last = mini(id, HEAVEN) - DAOS[0]
	return [{"type": "reid_dao", "user": u, "dao": d.last, "skipped": false, "wheel": wheel(u)}]


# ---- 六道神环的状态接口（D520、D522；显示另开卡，这里只给数，不画） ----

## 现在的轮盘（道一律 0～5＝人道起）：start 这一轮的起始道；walked 本轮已走过的道（定留下的那次不算、转跳过的算，按先后）；
## last 刚触发的道（还没出过手 -1）；next 下一下是哪道；layers 轮回层数；hold 是否定住。
## 不在战斗里（地图、菜单、读档后）：start、next 是存档里的起手道，其余为空。
static func wheel(a) -> Dictionary:
	if own(a) and _d.has(a):
		var d: Dictionary = _d[a]
		return {"start": int(d.start), "walked": (d.walked as Array).duplicate(), "last": int(d.last), "next": int(d.pos), "layers": int(d.layers), "hold": bool(d.hold)}
	var s := start_of()
	return {"start": s, "walked": [], "last": -1, "next": s, "layers": 0, "hold": false}


## 战斗读数（XBattleLogic.view_of）带上轮盘：演出时实时状态已是结算后的，神环要画那一刻的（T925）
static func view_into(v: Dictionary, b) -> void:
	if own(b) and _d.has(b):
		v["reid"] = wheel(b)


## 走一格并给事件：转跳过的给 reid_dao（skipped）；走完六格给 reid_layer（gained＝这次真多了一层，满 3 层后为 false）。
## reid_layer 里的 wheel 是新一轮的（walked 已清空）
static func _step(u, skipped: bool, logs: Array) -> void:
	var d: Dictionary = _d[u]
	var from := int(d.pos)
	var before := int(d.layers)
	var done := int(d.steps) + 1 >= 6
	d.walked.append(from)
	_advance(d)
	if skipped:
		logs.append({"type": "reid_dao", "user": u, "dao": from, "skipped": true, "wheel": wheel(u)})
	if done:
		d.walked = []
		d.start = int(d.pos)
		logs.append({"type": "reid_layer", "user": u, "layers": int(d.layers), "gained": int(d.layers) > before, "wheel": wheel(u)})


static func after_apply(u, skill: Dictionary, r: Dictionary) -> void:
	if own(u) and _d.has(u) and int(skill.get("id", 0)) == HUNGRY and skill.has("stypeId") and float(r.get("hp", 0.0)) > 0.0:
		_d[u].drain = float(_d[u].drain) + float(r.hp) * XTianqiNoX6.actor_dmg_heal_mult(u, r.get("target"))  # T996：去天启注视折回原回复量


## 主行动收尾（一次行动只来一次，再释放、派生不走这里）
static func finish(logic, u, skill) -> Array:
	var logs := []
	if not own(u) or not _d.has(u) or not skill is Dictionary or not skill.has("stypeId") or not on(logic.state):
		return logs
	var d: Dictionary = _d[u]
	var id := int(skill.get("id", 0))
	if u.is_dead():
		return logs  # 倒下的由 flush 收
	if id == HOLD:
		d.hold = true
		d.hold_turn = int(logic.turn)
	elif id == TURN:
		d.skip_turn = int(logic.turn)
		_step(u, true, logs)
	elif is_dao(id):
		_drain(logic, u, logs)
		if id in [HEAVEN, HEAVEN_ALL]:
			var pct := heaven_heal_pct(logic, u)
			for t in logic.alive(logic.actors):
				_heal(logic, t, XTianqiAbyssWeapons.heal_value(logic, u, floorf(float(t.mhp) * pct / 100.0)), logs, "ally_heal")  # T932 默风再动那次减半；T963：吃受疗
		if bool(d.hold):
			d.hold = false
		else:
			_step(u, false, logs)
	else:
		return logs
	_sync(logic, u)
	return logs


## 饿鬼道吸血：攒下的伤害回 30%。主招在 finish 收一次，再次释放打的在 flush 里收
static func _drain(logic, u, logs: Array) -> void:
	var d: Dictionary = _d[u]
	if float(d.drain) > 0.0:
		_heal(logic, u, floorf(float(d.drain) * DRAIN_PCT / 100.0), logs, "drain")
	d.drain = 0.0


static func _heal(logic, t, amount: float, logs: Array, kind := "ally_heal") -> void:
	var before := float(t.hp)
	amount = XTianqiCombat.heal_amount(t, amount, kind, logic.state)
	if amount <= 0.0 or not t.is_alive():
		return
	logic.gain_hp(t, amount)
	if float(t.hp) != before:
		logs.append({"type": "regen", "target": t, "hp": before - float(t.hp), "views": logic.views([t])})


## 四小强：场上活着的 8、9、10、11 号（183 自己不算）
static func four_alive(logic) -> int:
	return logic.actors.filter(func(x): return x is XActor and FOUR.has(int(x.actor_id)) and x.is_alive()).size()


static func heaven_heal_pct(logic, u) -> int:
	return HEAVEN_HEAL_PCT + (SOUL_HEAL_PCT * four_alive(logic) if knows(u, FOUR_SOULS) else 0)


# ---- 伤害、命中 ----

## 轮回：六道每层 +10%（XTianqiSkills._cond 的 reid_samsara；角色行不带 skills 过滤，算伤池）
static func samsara_mult(a, skill_id: int) -> float:
	return 1.0 + layers(a) * LAYER_PCT / 100.0 if is_dao(skill_id) else 1.0


## 四小强之魂：场上有会这招的 183 活着，四小强伤害 +5%
static func damage_ops(item: Dictionary, a) -> Array:
	if _logic == null or not a is XActor or not FOUR.has(int(a.actor_id)) or not int(item.get("damage", {}).get("type", 0)) in [1, 5]:
		return []
	var logic = _logic.get_ref()
	if logic == null or not logic.actors.any(func(x): return knows(x, FOUR_SOULS) and x.is_alive()):
		return []
	return [{"op": "mul", "field": "finalMultiplier", "value": 1.0 + SOUL_DMG_PCT / 100.0}]


## 昂首：六道必中、不能闪避
static func sure(u, skill: Dictionary) -> bool:
	return is_dao(int(skill.get("id", 0))) and skill.has("stypeId") and knows(u, HEAD_HIGH)


# ---- 倒下与转世 ----

static func on_death(b) -> void:
	if own(b) and _d.has(b):
		_d[b].fell = true


## 被人救起（XActor.remove_state）：倒下时已经清过轮盘的，把当前这一道挂回状态栏；还没结算的留给 flush
static func revived(b, id: int, had: bool) -> void:
	if id != 1 or not had or not own(b) or not _d.has(b) or bool(_d[b].fell) or not b.is_alive():
		return
	var logic = _logic.get_ref() if _logic != null else null
	if logic != null and logic.actors.has(b):
		_sync(logic, b)


static func _can_rebirth(a) -> bool:
	var d: Dictionary = _d[a]
	return a.is_dead() and bool(d.fell) and not bool(d.reborn) and int(d.layers) > 0 and knows(a, REBIRTH)


## 倒下了、还没结算转世：这一刻不判全灭（XBattleLogic.is_lost）
static func pending(logic) -> bool:
	if _d.is_empty() or _logic == null or not is_same(_logic.get_ref(), logic):
		return false
	return logic.actors.any(func(a): return own(a) and _d.has(a) and _can_rebirth(a))


## 主招收尾、整次行动最后（再次释放、破印、反伤等都跑完）、回合末各问一次：
## 先收再次释放攒下的吸血，再给倒下过的结算转世，或清层回人道
static func flush(logic) -> Array:
	var logs := []
	if _d.is_empty() or not on(logic.state):
		return logs
	for a in logic.actors:
		if not own(a) or not _d.has(a):
			continue
		_drain(logic, a, logs)
		if not bool(_d[a].fell):
			continue
		var d: Dictionary = _d[a]
		var n := int(d.layers)
		if _can_rebirth(a):
			logic._state_remove(a, 1)
			if a.is_alive():
				d.reborn = true
				a.hp = maxf(1.0, floorf(float(a.mhp) * REBIRTH_PCT / 100.0))
				n -= 1
				logs.append({"type": "battle_text", "text": "%s 消耗 1 层轮回，转世归来！" % a.display_name()})
				logs.append({"type": "regen", "target": a, "hp": -float(a.hp), "views": logic.views([a])})
			else:
				n = 0
		else:
			n = 0
		d.fell = false
		d.layers = n
		_reset_wheel(d)
		_sync(logic, a)
	return logs


# ---- 智能选招：先放定、转还是直接打 ----

const PLAN_STEPS := 6

## 各道这一下大概值多少（按表里的系数；地狱、满层天道按敌人数，天道、饿鬼按缺血加权）
static func _worth(pos: int, n: int, foes: int, need: float, self_need: float) -> float:
	var sp := XTianqiSkills.spec(id_at(pos, n))
	var hit: Dictionary = sp.get("damage", {})
	var hits: int = [1, 2, 1, 2, 2, 3][pos]
	var v := float(hit.get("coef", 0.0)) + float(hit.get("sub_coef", 0.0)) * (foes - 1)
	v *= hits
	if pos == 3:
		v *= 1.5  # 必暴
	v *= 1.0 + n * LAYER_PCT / 100.0
	if pos == 2:
		v += 6.0 * self_need
	elif pos == 4:
		v += 2.0 * foes  # 灼烧
	elif pos == 5:
		v += 16.0 * need
	return v


## 往后推 left 步（每步一次英勇打击，可以先转、先定），返回 [总值, 这一步先放什么]
static func _search(pos: int, steps: int, n: int, hold_cd: int, skip_cd: int, left: int, foes: int, need: float, self_need: float) -> Array:
	if left <= 0:
		return [0.05 * steps + 1.0 * n, 0]
	var best := [-1.0, 0]
	for act in [0, HOLD, TURN]:  # 先转再定：转完重想一次就会接着定
		if (act == HOLD and hold_cd > 0) or (act == TURN and skip_cd > 0):
			continue
		var d := {"pos": pos, "steps": steps, "layers": n}
		var hc := hold_cd
		var sc := skip_cd
		if act == TURN:
			_advance(d)
			sc = 3
		var v := _worth(int(d.pos), int(d.layers), foes, need, self_need)
		if act == HOLD:
			hc = 3
		else:
			_advance(d)
		var fade := 0.6 if int(d.pos) != pos and pos == 5 else 0.9  # 缺血靠天道补，打过一次就没那么急
		v += float(_search(int(d.pos), int(d.steps), int(d.layers), maxi(0, hc - 1), maxi(0, sc - 1), left - 1, foes, need * fade, self_need * fade)[0])
		if v > float(best[0]) + 0.001:
			best = [v, act]
	return best


## XSmartAI 选招前问：要先放定／转就返回那一招，不用返回 {}
static func ai_first(logic, a, unit_damage := 0.0) -> Dictionary:
	if not knows(a, DAOS[0]) or not _d.has(a) or logic.alive(logic.enemies).is_empty() or not is_dao(int(command_attack(logic, a).id)):
		return {}
	var d: Dictionary = _d[a]
	if bool(d.hold):
		return {}
	var hold := XDB.rec("Skills", HOLD)
	var skip := XDB.rec("Skills", TURN)
	var can_hold: bool = knows(a, HOLD) and logic.can_use(a, hold)
	var can_skip: bool = knows(a, TURN) and logic.can_use(a, skip)
	if not can_hold and not can_skip:
		return {}
	var foes: Array = logic.alive(logic.enemies)
	var mates: Array = logic.alive(logic.actors)
	var left := PLAN_STEPS
	if unit_damage > 0.0:
		var total := 0.0
		for e in foes:
			total += float(e.hp)
		left = clampi(ceili(total / (unit_damage * maxi(1, mates.size()))), 1, PLAN_STEPS)
	var lost := 0.0
	for m in mates:
		lost += 1.0 - float(m.hp) / maxf(1.0, float(m.mhp))
	var need := lost / maxi(1, mates.size())
	var self_need := 1.0 - float(a.hp) / maxf(1.0, float(a.mhp))
	var pick := int(_search(int(d.pos), int(d.steps), int(d.layers), 0 if can_hold else 9, 0 if can_skip else 9, left, foes.size(), need, self_need)[1])
	return hold if pick == HOLD else skip if pick == TURN else {}
