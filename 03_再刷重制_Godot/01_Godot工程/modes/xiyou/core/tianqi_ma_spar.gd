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

## 正在切磋（战斗画面、逃跑、成就、存盘认它）
static var running := false
## 角色号 → 本场打到马老师身上的伤害（按招结算的部分；持续伤害等另记在「其他」）
static var damage := {}


static func on(s) -> bool:
	return ENABLED and s != null and XTianqi.active(s)


static func intercepts(s, map_id: int, event_id: int) -> bool:
	return on(s) and map_id == MAP and event_id == EVENT


static func run_event(host, s: XState) -> void:
	var i: int = await host.show_text_with_choices(FACE, 0, INTRO.duplicate(), CHOICES.duplicate(), 1)
	if i == 0:
		await spar(host, s)


## 开打：换上复制份，打完换回原状态。返回战斗结果码（切磋里恒为 0，开不了战是 -1）
static func spar(host, original: XState) -> int:
	var data := original.to_dict().duplicate(true)  # 深拷贝：from_dict 直接引用字典，浅拷贝会把原状态一起改了
	var dungeon_battle: Dictionary = XDungeon.battle.duplicate(true)
	var copy := XState.from_dict(data)
	running = true  # 放在读档之后：任何换档（XState._become_current）都会清掉这个标记
	damage = {}
	var result: int = await host.start_battle(TROOP, true, true)
	running = false
	if XState.current != copy:  # 切磋中途换了档（回标题、读档）：不把旧状态盖回去
		return result
	original.play_seconds = copy.play_seconds  # 游戏时间照走
	XState._become_current(original)
	XDungeon.battle = dungeon_battle
	return result


## 马老师：固定成中性的数（不吃启封敌人倍率）——物防、魔防照敌人表的 1，不会倒下
static func setup_enemies(logic) -> void:
	if not running:
		return
	for e in logic.enemies:
		e.immortal = true
		e._rates = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]  # 照敌人表原数：物防 1、魔防 1
		e.hp = e.mhp


static func tally(user, target, hp_damage: float) -> void:
	if not running or not (user is XActor and target is XEnemy):
		return
	var d := floorf(maxf(0.0, hp_damage))
	if d > 0.0:
		damage[user.actor_id] = float(damage.get(user.actor_id, 0.0)) + d


static func turns_up(logic) -> bool:
	return running and logic.turn >= TURNS


## [[名字, 伤害], …]＋总伤害。总伤害＝各行之和；马老师掉的血多过各人招式之和时（持续伤害、反击以外的结算）单列「其他」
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
	var lost := 0.0
	for e in logic.enemies:
		lost += maxf(0.0, floorf(e.mhp - e.hp))
	if lost > sum:
		rows.append(["其他", lost - sum])
		sum = lost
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
	elif map_id == TOWER_MAP and event_id == TOWER_EVENT and joined.contains("勇者之塔"):
		extra = TOWER_LINE
	if extra == "" or lines.has(extra):
		return msg
	msg["lines"] = lines + [extra]
	return msg
