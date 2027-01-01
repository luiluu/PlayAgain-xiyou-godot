class_name XTianqiOldSkills
extends RefCounted
## 天启篇「老招改写」的事件侧收口（T850，D488；依据 重制设定/启封_未改写招式收口方案_v0.1.md 第四节）。
## 招式本身的数在 tianqi_data/skill_rework.json；这里只管表里写不了的几件事，全部只在天启篇存档、改写卡开着时生效，西游档原样：
## - edit：公共事件的改写副本（XBattleCommonEvent.command_list 与 XMapScene.run_common_event 共用一个入口，不改数据库）
##   CE1514 鼬觉醒：不再忘 7470、7480，不去状态 1317、1318；觉醒后每倒下一名队友叠一层「万花筒」（伤害 +10%，最多两层）
##   CE1314 小青六灭秘本：满 20 层后只提示，不再扣积分
##   CE1598／1599 张无忌：去掉击杀永久加生命（没有上限，卡面一直写着暂未实装）
##   CE9022／9023 天虎令对手的红尘一步（T896）：原版从天虎令自己的 CE1406／1407 抄来，角色号错写成炭治郎（93），他不在队也误学；
##   改回天虎令（104），在队才领悟，两招副本 10506、10507 换回本人的 7497、7500；对手出招不再替我方攒剑思、挂状态、放招
##   CE1406／1407 天虎令「冉冉纤尘」（7502）的接招（T896）：原版写 90%，而且第一段掷进变量 1169、判的却是 1168，等于必接；
##   主招每回合都打成三招。启封压到 20%，判的就是刚掷的那个数
##   DROP（T899）：公共事件里设计稿已去掉的旧增益，逐条命令删，其余照跑
##   CE1617／1618 西西卡进阶三、四拷贝（T1025）：最大魔法门槛 5 万、8 万是原版面板的数，启封普通配装 55 级约 3.9 万、60 级约 4.5 万，
##   按同样留一成余量的难度改成 3.5 万、4 万，提示整句换；50 级、60 级的限制在 CE1627，不动
##   CE1627 流派选择（5883，启封改成菜单里能点）：「不能再学」原版只判次数 ＝6，用进阶三把次数顶过 6 就又放开，改成 ≥6
## - force_ok：张无忌乾坤倒置（挨打反击 5850、出招追加 5838）合起来每回合最多一次
## - listed：西西卡学会须佐能乎*神威雷切后，战斗里不再列神威雷切（单体的雷切留着）
## - learned：斯盖拿龙魂强击换来天龙帝爪时，熟练度跟过来（两招同数，从零练起就是越学越弱）
## - after_load：旧档里已经觉醒、被原事件忘掉两招的鼬补回来；裴钱身上的「天道注视」剥掉
## - blocks_learn／hides（T862）：裴钱「天道注视」6213（恶性扣属性、扣掉率）启封不学，给它的 Map064 EV007 整件不出——
##   那件事只有「一线生机换天道注视」一个内容，两样在启封都早就没了（CE1330 整段不做），留着只会弹假提示

## false＝回到只改表、不改事件的样子
static var ENABLED := true

const CE_ITACHI := 1514
const CE_XIAOQING := 1314
const CE_WUJI := [1598, 1599]
const CE_TIANHU_FOE := 9022
const CE_TIANHU_FOE_CHAIN := 9023

const CE_TIANHU_CHAIN := [1406, 1407]
const TIANHU_CHAIN_VAR := 1169
const TIANHU_CHAIN_RATE := 20

## 事件号 → [原门槛, 启封门槛, 启封提示]
const COPY_MP := {1617: [50000, 35000, "变强一些再来复制吧！（需要最大魔法 3.5 万）"], 1618: [80000, 40000, "变强一些再来复制吧！（需要最大魔法 4 万）"]}
const CE_COPY_MENU := 1627
const COPY_COUNT_VAR := 1235
const COPY_COUNT_MAX := 6

## 86 张三丰「三丰突破」：物理攻击门槛 [原版, 启封]；1607 进攻太极是学会陆地神仙后替他出手的事件，见 zhang_hit
const CE_ZHANG := 1600
const ZHANG_ATK := [15000, 12000]
const ZHANG_CHOICE := "突破（物理攻击 1.2 万以上再点）"
const CE_ZHANG_CAST := 1607
const ZHANG_LAYER_VAR := 1204
const ZHANG_HIT_VAR := 1205
const ZHANG := 86
const ZHANG_GOD := 5870
static var ZHANG_HITS := 4   # 几次伤害替他出手一次、每回合最多几次；改了要一起改 5870 的卡面
static var ZHANG_CAP := 3
const ZHANG_REST := 2002   # 陆地神仙自己带的「不能行动」，不算被控
const ZHANG_LINK := 5842   # 张无忌「凡我弟子」：同时在场，所需次数 −2
const CE_SHENNONG := 2500

const TIANHU := 104
const TIANHU_WRONG := 93  # 原版抄错的角色号
const TIANHU_COPY := {10506: 7497, 10507: 7500}  # 对手那份里的副本 → 本人的招（已改写）
const TIANHU_ROLL_VAR := 1166  # 领悟的掷点，从这一条起都是领悟

## T899：事件号 → 要删的命令 [代码, 状态号（−1＝这个代码全删）]。随 XTianqiBase.TUNE_T899 开关
## 236 青龙乱舞永久加物攻（击杀 +1% 已由 kill_grow 做）；334 真气珠多回的 20 TP；1084 给敌人减伤的 851；
## 1619／1622 全队「易碎」2027、「我跟你没完」2032；9039 除魔值永久加八维（老档已加的不回收，点数照涨）
const CE_TIDE := 1222  # 朵莉亚逐浪的公共事件
const DROP := {236: [[317, -1]], 334: [[326, -1]], 1084: [[333, 851]], 1619: [[313, 2027], [313, 2032]], 1622: [[313, 2032]], 9039: [[317, -1]]}

const ITACHI := 91
const ITACHI_KEEP := [7470, 7480]  # 原事件觉醒时忘掉的两招
const ITACHI_EYES := [7481, 7482]  # 万花筒血轮眼（带动画／不带动画），会一个就算觉醒过
const ITACHI_VAR := 1163  # 觉醒的掷点；状态 1318 每回合开头只在它为 0 时放「亲朋好友」
const ITACHI_STACK := [10861, 10862]

const XIAOQING_LV_VAR := 375
const XIAOQING_LV_MAX := 20

const WUJI := 87
const WUJI_FLIP := [5838, 5850]
const META_FLIP := "tq_wuji_flip"

const XIXIKA_OLD := 5889
const XIXIKA_NEW := 5890


const PEIQIAN := 79
const CURSED := [6213]
const HIDDEN_EVENTS := {"64:7": true}


## 学技能前（XActor.learn_skill）：天启篇不学的惩罚被动
static func blocks_learn(id: int) -> bool:
	return CURSED.has(id) and on()


## 地图上整件不出（MVEvent._is_hidden_event）
static func hides(map_id: int, event_id: int) -> bool:
	return HIDDEN_EVENTS.has("%d:%d" % [map_id, event_id]) and on()


static func on() -> bool:
	return ENABLED and XTianqi.active(XState.current) and XTianqiSkills.cards_on()


static func _cmd(code: int, indent: int, params: Array = []) -> Dictionary:
	return {"code": code, "indent": indent, "parameters": params}


## 公共事件实际要跑的指令表；没有改写的原样返回
## logic：真要开跑时（XBattleCommonEvent.take）才给，陆地神仙在这一刻扣次数
static func edit(id: int, list: Array, logic = null) -> Array:
	if not on():
		return list
	if id == CE_ITACHI:
		return _itachi(list)
	if id == CE_XIAOQING:
		return _xiaoqing(list)
	list = XTianqiRelicFx.sword_edit(id, list)  # T1028 烽舞
	if CE_WUJI.has(id):
		return _without_kill_growth(list)
	if id == CE_TIANHU_FOE:
		return _tianhu_foe(list)
	if id == CE_TIANHU_FOE_CHAIN:
		return [_cmd(0, 0)]
	if CE_TIANHU_CHAIN.has(id):
		return _tianhu_chain(list)
	if COPY_MP.has(id):
		return _copy_mp(list, COPY_MP[id])
	if id == CE_COPY_MENU:
		return _copy_menu(list)
	if id == CE_ZHANG:
		return _zhang(list)
	if id == CE_ZHANG_CAST:
		return _zhang_cast(logic)
	if id == CE_SHENNONG:   # 原版会了圆满就再也升不到大圆满，还漏忘旧的那层；用西游档修好的那份
		var ce := {"list": list.duplicate(true)}
		XQilinxing._patch_ce_2500(ce)
		return ce.list
	if id == CE_TIDE and XTianqiBase.TUNE_T1021:
		return _tide(list)
	if DROP.has(id) and XTianqiBase.TUNE_T899:
		return list.filter(func(c): return not DROP[id].any(func(d): return _drops(c, d)))
	return list


## 西西卡高阶拷贝：换掉最大魔法那条判断的数和提示里的数，其余照旧
static func _copy_mp(list: Array, row: Array) -> Array:
	var out := list.duplicate(true)
	for c in out:
		var p: Array = c.get("parameters", [])
		if int(c.code) == 111 and int(p[0]) == 1 and int(p[2]) == 0 and int(p[3]) == int(row[0]):
			p[3] = row[1]
		elif int(c.code) == 401:
			if str(p[0]).contains("需求"):
				p[0] = row[2]
	return out


static func _zhang(list: Array) -> Array:
	var out := list.duplicate(true)
	for c in out:
		var p: Array = c.get("parameters", [])
		if int(c.code) == 111 and int(p[0]) == 1 and int(p[3]) == ZHANG_ATK[0]:
			p[3] = ZHANG_ATK[1]
		elif int(c.code) == 102:
			p[0][0] = ZHANG_CHOICE
		elif int(c.code) == 402 and int(p[0]) == 0:
			p[1] = ZHANG_CHOICE
	return out


## 陆地神仙：队友造成伤害满 ZHANG_HITS 次，按当前形态替他出手一次，每回合最多 ZHANG_CAP 次。
## 原版由敌人身上的状态 2009 每受一次伤害预约一次 1607，预约只有一格：几次只算到一次，还会顶掉刚放的招自己带的事件。启封不用它，改成：
## - zhang_hit 记次数，和「造成伤害时」的被动同一处、同一条线（XBattleLogic._push_states）：护盾全挡下的算，被吸收、0 伤害、普攻尾击不算
## - zhang_reserves 看满没满，满了排在别的事件后面；他被控、被封、倒下时不排，次数留着（最多一次的量），解除后再排
## - 真轮到事件开跑（_zhang_cast）才清零、记这回合的次数；排队期间再打出的伤害不另起一次，所以一招最多触发一次
static func zhang_hit(logic, u) -> void:
	if not (u is XActor) or int(u.actor_id) == ZHANG or not on():
		return
	var a := _zhang_up(logic)
	if a != null and _zhang_done(logic) < ZHANG_CAP:
		logic.state.set_variable(ZHANG_HIT_VAR, minf(logic.state.variable(ZHANG_HIT_VAR) + 1, ZHANG_HITS))


static func zhang_reserves(logic, ids: Array) -> Array:
	if (not ids.has(CE_ZHANG_CAST) and logic.state.variable(ZHANG_HIT_VAR) < ZHANG_HITS) or not on():
		return ids
	if _zhang_ready(logic) and not logic.get_meta("battle_ce_after", []).has(CE_ZHANG_CAST):
		XBattleCommonEvent.reserve_after(logic, CE_ZHANG_CAST)
	return ids.filter(func(i): return i != CE_ZHANG_CAST)


## 开战、战斗结束：次数不带到下一场
static func zhang_clear(logic) -> void:
	if logic.state != null and on():
		logic.state.set_variable(ZHANG_HIT_VAR, 0)


## 场上学会了陆地神仙的张三丰（倒下的也算在场，次数照记）
static func _zhang_up(logic) -> XActor:
	var a: XActor = logic.state.actor(ZHANG)
	return a if a != null and logic.actors.has(a) and a.skill_ids.has(ZHANG_GOD) else null


static func _zhang_done(logic) -> int:
	var done: Array = logic.get_meta("zhang_done", [-1, 0])   # [回合, 这回合替他出手几次]
	return int(done[1]) if int(done[0]) == int(logic.turn) else 0


static func _zhang_skill(a: XActor) -> int:
	return 5860 if a.skill_ids.has(5859) else 5862


static func _zhang_ready(logic) -> bool:
	var a := _zhang_up(logic)
	if a == null or a.is_dead() or logic.state.variable(ZHANG_HIT_VAR) < ZHANG_HITS or _zhang_done(logic) >= ZHANG_CAP:
		return false
	var skill := XDB.rec("Skills", _zhang_skill(a))
	return not a.states().any(func(s): return int(s.restriction) > 0 and int(s.id) != ZHANG_REST) \
		and not a.traits_set(XBattler.TRAIT_STYPE_SEAL).has(int(skill.stypeId)) and not a.traits_set(XBattler.TRAIT_SKILL_SEAL).has(int(skill.id)) \
		and not XTianqiQiyinEffects.silenced(logic, a) and not XAlienBattle.sealed(logic, a, skill) \
		and logic.enemies.any(func(e): return e.is_alive())


## 回合末：他身上按行动计时、又挡着他出手的状态（沉默等）。他只有自动出手才算行动，被挡住就一直不减，等于永远解不掉。
## 当回合出过手的已经减过，不再减
static func zhang_stuck(logic, b) -> void:
	if not (b is XActor) or int(b.actor_id) != ZHANG or not on() or not is_same(_zhang_up(logic), b) or _zhang_done(logic) > 0:
		return
	var skill := XDB.rec("Skills", _zhang_skill(b))
	for s in b.states():
		var id := int(s.id)
		var seals: bool = s.get("traits", []).any(func(t):
			return (int(t.code) == XBattler.TRAIT_STYPE_SEAL and int(t.dataId) == int(skill.stypeId)) or (int(t.code) == XBattler.TRAIT_SKILL_SEAL and int(t.dataId) == int(skill.id)))
		if int(s.get("autoRemovalTiming", 0)) != 1 or (int(s.restriction) <= 0 and not seals) or XTianqiQiyinRule.keeps_state(logic, id, b):
			continue
		b.state_turns[id] = int(b.state_turns.get(id, 1)) - 1
		if b.state_turns[id] <= 0:
			logic._state_remove(b, id, true)


static func _zhang_cast(logic) -> Array:
	if logic == null or not _zhang_ready(logic):
		return [_cmd(0, 0)]
	logic.set_meta("zhang_done", [int(logic.turn), _zhang_done(logic) + 1])
	var w: XActor = logic.state.actor(WUJI)
	var linked: bool = w != null and logic.actors.has(w) and w.is_alive() and w.skill_ids.has(ZHANG_LINK)
	logic.state.set_variable(ZHANG_HIT_VAR, 2 if linked else 0)   # 原版也是出手后先送 2 次
	return [_cmd(339, 0, [1, ZHANG, _zhang_skill(logic.state.actor(ZHANG)), -2]), _cmd(122, 0, [ZHANG_LAYER_VAR, ZHANG_LAYER_VAR, 1, 0, 1]), _cmd(0, 0)]


static func _copy_menu(list: Array) -> Array:
	var out := list.duplicate(true)
	for c in out:
		var p: Array = c.get("parameters", [])
		if int(c.code) == 111 and int(p[0]) == 1 and int(p[1]) == COPY_COUNT_VAR and int(p[3]) == COPY_COUNT_MAX:
			p[4] = 1  # ≥
	return out


## T1021 朵莉亚「逐浪」：原事件先放欢歌·再施放、后开泳池，这一首吃不到刚开的泳池翻倍。只把两条强制行动对调，次数不变
static func _tide(list: Array) -> Array:
	var out := list.duplicate()
	var at := {}
	for i in out.size():
		if int(out[i].code) == 339:
			at[int(out[i].parameters[2])] = i
	if at.has(8151) and at.has(8153) and at[8151] < at[8153]:
		out[at[8151]] = list[at[8153]]
		out[at[8153]] = list[at[8151]]
	return out


## 冉冉纤尘：只改「掷点 ≤ 90」那一条判断的变量和线，其余照旧
static func _tianhu_chain(list: Array) -> Array:
	var out := list.duplicate()
	for i in out.size():
		var p: Array = out[i].get("parameters", [])
		if int(out[i].code) == 111 and int(p[0]) == 1 and [1168, TIANHU_CHAIN_VAR].has(int(p[1])) and int(p[3]) == 90:
			out[i] = _cmd(111, int(out[i].indent), [1, TIANHU_CHAIN_VAR, 0, TIANHU_CHAIN_RATE, 2])
	return out


## 天虎令看对手使「红尘一步」：只留领悟那一半，改教天虎令本人，在队才算。领悟过的开关和 CE1406 共用，不会重学
static func _tianhu_foe(list: Array) -> Array:
	var from := 0
	while from < list.size() and not (int(list[from].code) == 122 and int(list[from].parameters[0]) == TIANHU_ROLL_VAR):
		from += 1
	var out := [_cmd(111, 0, [4, TIANHU, 0])]
	for c in list.slice(from):
		var row: Dictionary = c.duplicate(true)
		row.indent = int(c.indent) + 1
		var p: Array = row.get("parameters", [])
		if int(row.code) == 318 and int(p[1]) == TIANHU_WRONG:
			p[1] = TIANHU
			p[3] = TIANHU_COPY.get(int(p[3]), int(p[3]))
		out.append(row)
	out.append(_cmd(412, 0))
	out.append(_cmd(0, 0))
	return out


static func _drops(c: Dictionary, d: Array) -> bool:
	if int(c.code) != int(d[0]):
		return false
	var p: Array = c.get("parameters", [])
	return int(d[1]) < 0 or int(p[3] if int(d[0]) == 313 else p[2]) == int(d[1])


## 鼬：没觉醒照原事件掷 1/3（学 7481、7471、7476、7478，提示音效照旧），去掉忘招和去状态的几条，学完挂第一层万花筒；
## 觉醒过的这一次只叠层。最后把掷点清 0，下回合开头照样放「亲朋好友」
static func _itachi(list: Array) -> Array:
	var body := []
	for c in list:
		var code := int(c.code)
		var p: Array = c.get("parameters", [])
		if code == 318 and int(p[2]) == 1 and ITACHI_KEEP.has(int(p[3])):
			continue
		if code == 313 and int(p[2]) == 1:
			continue
		if code == 0 and int(c.indent) == 0:
			continue
		var row: Dictionary = c.duplicate(true)
		row.indent = int(c.indent) + 2
		if code == 318 and int(p[2]) == 0 and int(p[3]) == ITACHI_EYES[0]:
			body.append(_cmd(313, int(row.indent), [0, ITACHI, 0, ITACHI_STACK[0]]))
		body.append(row)
	var out := []
	for i in ITACHI_EYES.size():
		out.append(_cmd(111, i, [4, ITACHI, 3, ITACHI_EYES[i]]))
		out.append_array(_itachi_stack(i + 1))
		out.append(_cmd(0, i + 1))
		out.append(_cmd(411, i))
	out.append_array(body)
	out.append(_cmd(0, 2))
	out.append(_cmd(412, 1))
	out.append(_cmd(0, 1))
	out.append(_cmd(412, 0))
	out.append(_cmd(122, 0, [ITACHI_VAR, ITACHI_VAR, 0, 0, 0]))
	out.append(_cmd(0, 0))
	return out


## 叠一层：没有 → 第一层；第一层 → 第二层；第二层不动
static func _itachi_stack(ind: int) -> Array:
	return [
		_cmd(111, ind, [4, ITACHI, 6, ITACHI_STACK[0]]),
		_cmd(313, ind + 1, [0, ITACHI, 1, ITACHI_STACK[0]]),
		_cmd(313, ind + 1, [0, ITACHI, 0, ITACHI_STACK[1]]),
		_cmd(0, ind + 1),
		_cmd(411, ind),
		_cmd(111, ind + 1, [4, ITACHI, 6, ITACHI_STACK[1]]),
		_cmd(0, ind + 2),
		_cmd(411, ind + 1),
		_cmd(313, ind + 2, [0, ITACHI, 0, ITACHI_STACK[0]]),
		_cmd(0, ind + 2),
		_cmd(412, ind + 1),
		_cmd(0, ind + 1),
		_cmd(412, ind),
	]


## 小青：满层先提示、结束事件，后面的扣积分和升层都走不到
static func _xiaoqing(list: Array) -> Array:
	return [
		_cmd(111, 0, [1, XIAOQING_LV_VAR, 0, XIAOQING_LV_MAX, 1]),
		_cmd(101, 1, ["", 0, 0, 2, ""]),
		_cmd(401, 1, ["六灭秘本心法已至第二十层，无可再进。"]),
		_cmd(115, 1),
		_cmd(0, 1),
		_cmd(412, 0),
	] + list


## 张无忌：最外层里装着 317（增减能力值）的条件分支整段去掉，其余照旧
static func _without_kill_growth(list: Array) -> Array:
	var out := []
	var i := 0
	while i < list.size():
		if int(list[i].code) == 111 and int(list[i].indent) == 0:
			var j := i
			var grow := false
			while j < list.size() and not (int(list[j].code) == 412 and int(list[j].indent) == 0):
				grow = grow or int(list[j].code) == 317
				j += 1
			if not grow:
				out.append_array(list.slice(i, j + 1))
			i = j + 1
			continue
		out.append(list[i])
		i += 1
	return out


## 强制行动放行（XBattleLogic._force_action 在行动者没倒下时问一次，放行就记下）：乾坤倒置每回合一次
static func force_ok(logic, u, skill_id: int) -> bool:
	if not WUJI_FLIP.has(skill_id) or not (u is XActor) or int(u.actor_id) != WUJI or not on():
		return true
	if int(logic.get_meta(META_FLIP, -1)) == int(logic.turn):
		return false
	logic.set_meta(META_FLIP, int(logic.turn))
	return true


## 战斗技能列表里列不列（XBattleLogic.battle_skills、XSmartAI 候选共用）
static func listed(a, s: Dictionary) -> bool:
	if int(s.get("id", 0)) != XIXIKA_OLD or not (a is XActor) or not on():
		return true
	return not a.skill_ids.has(XIXIKA_NEW)


const SIGAI := 12
const SIGAI_OLD := 318
const SIGAI_NEW := 2839


## 学会技能之后（XActor.learn_skill）：天龙帝爪接过龙魂强击的熟练度，已经练得更高的不动
static func learned(a, id: int) -> void:
	if id == SIGAI_NEW and a is XActor and int(a.actor_id) == SIGAI and on():
		_carry_mastery(a)


static func _carry_mastery(a) -> void:
	if XTianqiSkillLevel.same(a, SIGAI_OLD, SIGAI_NEW):
		return  # 招式归并开着：两招同一个等级
	var lv := XSkillMastery.level(a, SIGAI_OLD)
	if not XTianqiSkillLevel.cap_on():
		lv = mini(lv, XSkillMastery.max_level(SIGAI_NEW))
	if lv > XSkillMastery.level(a, SIGAI_NEW):
		XSkillMastery.set_level(a, SIGAI_NEW, lv, true)


## 读档补正（XTianqiSave.after_load）：幂等；没觉醒过的、西游档不动
static func after_load(s: XState) -> void:
	if not ENABLED or s == null or not XTianqi.active(s):
		return
	if s.actors.has(SIGAI) and s.actors[SIGAI].skill_ids.has(SIGAI_NEW):
		_carry_mastery(s.actors[SIGAI])
	if s.actors.has(PEIQIAN):
		for id in CURSED:
			if s.actors[PEIQIAN].skill_ids.has(id):
				s.actors[PEIQIAN].forget_skill(id)
	if not s.actors.has(ITACHI):
		return
	var a: XActor = s.actors[ITACHI]
	if not ITACHI_EYES.any(func(id): return a.skill_ids.has(id)):
		return
	for id in ITACHI_KEEP:
		if not a.skill_ids.has(id):
			a.learn_skill(id)
	s.set_variable(ITACHI_VAR, 0)
