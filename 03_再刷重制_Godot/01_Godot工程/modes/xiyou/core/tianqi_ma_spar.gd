class_name XTianqiMaSpar
extends RefCounted
## T880（D505、D506；Kyo 12-23）启封：宗师马老师改成 10 回合切磋；副本协会主席、勇者之塔入口各加一句建议层数（16 层）。
## 只认 XTianqi.active 的存档；西游档与原版事件照旧。回退开关 ENABLED＝false。
##
## 切磋「什么都不算」的做法：开打前把当前状态整份复制一份换上去打，打完丢掉、换回原状态。经验、熟练、金钱、掉落、
## 血蓝 TP、冷却、状态、道具消耗、各类计数、任务、上一场队伍都写在状态里，跟着复制份一起丢掉；状态之外只有两处：
## 全局成就（XAchievement.reward 里挡掉）和写盘（XSave.save 里挡掉，切后台自动存档也走它）。

static var ENABLED := true

const MAP := 5
const EVENT := 9
const TROOP := 662
const TURNS := 10
## 主席对话与勇者之塔入口（建议层数，只加话）
const TOWER_MAP := 31
const TOWER_EVENT := 4
const CHAIRMAN_LINE := "想动手的，建议打到\\c[4]16层\\c[0]以后再来。"
const TOWER_LINE := "里面的家伙不好惹，建议\\c[4]16层\\c[0]以后再进。"
const FACE := "mbg"
const SPEAKER := "\\n<宗师 马老师>"
const INTRO := [SPEAKER + "年轻人，我先让你\\c[3]十回合\\c[0]，快点\\c[10]打我啊\\c[0]~！", "我只接招，不还手。想收手就选逃跑，打完给你报数。"]
const CHOICES := ["切磋", "取消"]
## 对话写法特殊、认不出开场白的几个主席事件（地图:事件 → 说话人），建议层数照样加
const ODD_CHAIRMAN := {"148:9": "协会会长>", "189:1": "副本协会 主席>", "198:1": "协会主席>"}
## 开场里告诉玩家他照第几层守层者算
const GUARD_LINE := "老夫这身筋骨，抵得上\\c[4]第%d层\\c[0]的守层者，放心招呼。"

## 正在切磋（战斗画面、逃跑、成就、存盘认它）
static var running := false
## 角色号 → 本场打到马老师身上的伤害（按打出的数记，超过他总生命也不截）
static var damage := {}
## 不归到某一名角色头上的掉血（持续伤害等），结算里写「其他」
static var other := 0.0
## 本场照抄的守层者数值 {floor, params[8], pdr, mdr}（开打时读），空＝不改
static var guard := {}

## 生命取哪一层：已通关最高层；没通关过取第 1 层。守层者表目前到 33 层（34 层鸿钧要先过四骑士布场，不在表里）
const HP_FLOOR_MAX := 33


static func on(s) -> bool:
	return ENABLED and s != null and XTianqi.active(s)


static func intercepts(s, map_id: int, event_id: int) -> bool:
	return on(s) and map_id == MAP and event_id == EVENT


static func run_event(host, s: XState) -> void:
	var lines: Array = INTRO.duplicate()
	lines.append(GUARD_LINE % hp_floor(s))
	var i: int = await host.show_text_with_choices(FACE, 0, lines, CHOICES.duplicate(), 1)
	if i == 0:
		await spar(host, s)


## 开打：换上复制份，打完换回原状态。返回战斗结果码（切磋里恒为 0，开不了战是 -1）
static func spar(host, original: XState) -> int:
	guard = guardian_profile(original)
	var data := original.to_dict().duplicate(true)  # 深拷贝：from_dict 直接引用字典，浅拷贝会把原状态一起改了
	var dungeon_battle: Dictionary = XDungeon.battle.duplicate(true)
	var saved_titles: Array = XTianqiTitles._pending.duplicate()
	var saved_risen: Array = XTianqiSkillText._risen.duplicate(true)
	var copy := XState.from_dict(data)
	running = true  # 放在读档之后：任何换档（XState._become_current）都会清掉这个标记
	damage = {}
	other = 0.0
	var result: int = await host.start_battle(TROOP, true, true)
	running = false
	if XState.current != copy:  # 切磋中途换了档（回标题、读档）：不把旧状态盖回去
		return result
	original.play_seconds = copy.play_seconds  # 游戏时间照走
	XState._become_current(original)
	XDungeon.battle = dungeon_battle
	XTianqiTitles._pending = saved_titles
	XTianqiSkillText._risen = saved_risen
	return result


## 这场按第几层守层者认场（烙印的生战熟战）：切磋里照抄的那一层，别的按敌群
static func guard_floor(logic) -> int:
	return int(guard.get("floor", 0)) if running else XGuardianRework.troop_floor(logic)


static func hp_floor(s: XState) -> int:
	return clampi(XTianqi.cleared_floors(s), 1, HP_FLOOR_MAX)


## 读同层守层者：在复制份上照当前难度摆一次那一层的守层者战，记下本体（多名取生命最高的）的能力值和减伤倍率，摆完丢掉。
## 只读数，守层者的限伤、变身、反击、援护、召唤都不带过来
static func guardian_profile(original: XState) -> Dictionary:
	var f := hp_floor(original)
	var dungeon_battle: Dictionary = XDungeon.battle.duplicate(true)
	var saved_titles: Array = XTianqiTitles._pending.duplicate()
	var saved_risen: Array = XTianqiSkillText._risen.duplicate(true)
	var probe := XState.from_dict(original.to_dict().duplicate(true))
	XState._become_current(probe)
	var logic := XBattleLogic.new()
	logic.setup(int(XGuardianRework.TROOPS[f]), probe)
	var best: XEnemy = null
	for e in logic.enemies:
		if XGuardianRework.floor_of(e.enemy_id) == f and (best == null or e.mhp > best.mhp):
			best = e
	if best == null:
		for e in logic.enemies:
			if best == null or e.mhp > best.mhp:
				best = e
	var out := {"floor": f, "params": [best.mhp] + range(1, 8).map(func(i): return best.param(i)), "pdr": best.pdr, "mdr": best.mdr}
	logic.end_battle(-1)
	XState._become_current(original)
	XDungeon.battle = dungeon_battle
	XTianqiTitles._pending = saved_titles
	XTianqiSkillText._risen = saved_risen
	return out


## 马老师：照同层守层者算（首领、能力值、减伤、按层的抗性弱抗表），没有行动；打不倒（生命最低留 1，所以击杀类效果不触发）
static func setup_enemies(logic) -> void:
	if not running:
		return
	for e in logic.enemies:
		e.immortal = true
		e.spar_dummy = true
		if e.has_meta(XGuardianRework.META_FLOOR):  # 大厅地图会被当第 1 层小怪标层号
			e.remove_meta(XGuardianRework.META_FLOOR)
		e._rates = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]  # 去掉启封敌人倍率
		e.spar_floor = int(guard.get("floor", 0))
		e.boss_difficulty_boss = e.spar_floor > 0  # 首领：「首领无效」、控制和减益按首领算
		e.spar_traits = []
		e.refresh_passive()
		e.param_mark_dirty()
		if not guard.is_empty():
			var warehouse: float = e.warehouse_rate()
			var param_scale: float = warehouse * e.boss_attribute_rate()
			for i in 8:
				var own: float = e.mhp if i == 0 else e.param(i)
				if own > 0.0:
					e._rates[i] = float(guard.params[i]) / own
				else:  # 守层者读数已含难度，补入基础值时先拆掉切磋还会乘的倍率。
					e.add_param(i, float(guard.params[i]) / param_scale)
			e.spar_traits = [
				{"code": XBattler.TRAIT_SPARAM, "dataId": 6, "value": 1.0 + (float(guard.pdr) - e.pdr) / warehouse},
				{"code": XBattler.TRAIT_SPARAM, "dataId": 7, "value": 1.0 + (float(guard.mdr) - e.mdr) / warehouse},
			]
			e.param_mark_dirty()
		e.hp = e.mhp
		e.mp = e.mmp


## 扣血结算（XBattleLogic.execute_hp_damage）每一下记一次：按打出的数记到出手者头上，记完马上回满
static func hit(user, target, value: float) -> void:
	if not running or not (target is XEnemy and target.spar_dummy):
		return
	var d := floorf(maxf(0.0, value))
	if d > 0.0:
		if user is XActor:
			damage[user.actor_id] = float(damage.get(user.actor_id, 0.0)) + d
		else:
			other += d
	target.hp = target.mhp


## 回满。不经扣血结算掉的血（按百分比直接扣、持续伤害）在这里记：知道是谁的行动就记给谁，否则记「其他」
static func refill(logic, user = null) -> void:
	if not running:
		return
	for e in logic.enemies:
		if not e.spar_dummy:
			continue
		var lost := floorf(maxf(0.0, e.mhp - e.hp))
		if lost > 0.0:
			if user is XActor:
				damage[user.actor_id] = float(damage.get(user.actor_id, 0.0)) + lost
			else:
				other += lost
		e.hp = e.mhp


static func turns_up(logic) -> bool:
	return running and logic.turn >= TURNS


## [[名字, 伤害], …]＋总伤害。总伤害＝各行之和；归不到人头上的单列「其他」
static func tallies(logic) -> Dictionary:
	var rows := []
	var sum := 0.0
	var seen := {}
	for a in logic.actors:
		seen[a.actor_id] = true
		var v := float(damage.get(a.actor_id, 0.0))
		rows.append([a.display_name(), v])
		sum += v
	for id in damage:  # 换下场的人
		if not seen.has(id) and logic.state.actors.has(id):
			rows.append([logic.state.actors[id].display_name(), float(damage[id])])
			sum += float(damage[id])
	if other > 0.0:
		rows.append(["其他", other])
		sum += other
	return {"rows": rows, "total": sum}


static func result_message(logic, reason: String) -> Dictionary:
	var t := tallies(logic)
	var lines := ["%s%s全队总伤害 \\c[10]%s\\c[0]" % [SPEAKER, reason, XDamageRecord.format_damage(t.total)]]
	var cells: Array = t.rows.map(func(r): return "%s \\c[6]%s\\c[0]" % [r[0], XDamageRecord.format_damage(r[1])])
	for i in range(0, cells.size(), 2):
		lines.append("　　".join(cells.slice(i, i + 2)))
	return {"face": FACE, "index": 0, "background": 0, "position": 2, "lines": lines}


## 事件对话补建议层数（指令 101，在改字之后）
static func rewrite_message(s, map_id: int, event_id: int, msg: Dictionary) -> Dictionary:
	if not on(s):
		return msg
	var lines: Array = msg.get("lines", [])
	var joined := "\n".join(lines)
	var extra := ""
	if joined.contains("副本协会主席>") and (joined.contains("真诚为大家") or joined.contains("天道扭曲")):
		extra = CHAIRMAN_LINE
	elif ODD_CHAIRMAN.has("%d:%d" % [map_id, event_id]) and joined.contains(ODD_CHAIRMAN["%d:%d" % [map_id, event_id]]):
		extra = CHAIRMAN_LINE
	elif map_id == TOWER_MAP and event_id == TOWER_EVENT and joined.contains("勇者之塔"):
		extra = TOWER_LINE
	if extra == "" or lines.has(extra):
		return msg
	msg["lines"] = lines + [extra]
	return msg
