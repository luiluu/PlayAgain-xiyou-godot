class_name XTianqiRelicFx
extends RefCounted
## 【cc·天启篇·T1027·未经审查】专属法宝特效（设计《启封_专属法宝特效_设计_v0.2》第九节，Kyo D577 点头）。
## 第一批 A＋B＋C 共 18 件；D、E 两类另有一单。
## - 只在启封档、期四角色卡开着时生效；只认本人身上穿着的那一件（worn）。别人穿、没穿、西游档都不动。
## - 卡面在 skill_rework.json 的 tune.T1022.gear；炭治郎、希格雯、金狐的「下一招」加成写在 actors.conds／skills.crit_if，读这里挂的状态。
## - 这场战斗里的次数、冷却存在战斗对象上（fx），换一场就没了；挂的状态战斗结束就掉。
## - 主招的结算放在行动最后（act_end）：回响、追加、反击都算完了才挂状态、给盾、反击，所以它们不会多给一份。
## 开关：XTianqiBase.TUNE_T1022＝false 后 XTianqiSkills.reload_table()，整批关掉。

# 角色号 → 法宝底号
const RELIC := {93: 4528, 98: 4526, 120: 4567}

# 挂的状态（skill_rework.json 的 states／new_states）
const ST_SUN := 11721      # 日息：刚放过日之呼吸，下一招水之呼吸 +15%
const ST_WATER := 11722    # 水息
const ST_MOON := 11723     # 月华：下一次灵狐之箭必定暴击
const ST_CARE := 11724     # 心弦：下一次伤害版水疗法／注射 +15%

const SUN := [7097, 7098, 7101, 7102, 7103, 7104, 7106, 7107, 7108, 7110]
const WATER := [7115, 7116, 7117, 7118, 7119, 7120, 7121, 7122, 7123, 7124, 7125, 7126, 7127, 7128, 7129]
const ARROW := 7074
const MOON_DANCE := 7072
const HYDRO_HEAL := 5623
const HYDRO_HIT := [5622, 5624, 5625]


static func on(s = null) -> bool:
	return XTianqiBase.TUNE_T1022 and XTianqiSkills.cards_flag() and XTianqiSkills.cards_on() and XTianqi.active(s if s != null else XState.current)


## 本人身上穿着自己那件专属法宝
static func worn(u, actor: int) -> bool:
	return u is XActor and int(u.actor_id) == actor and on() and XTianqiSkills.owns(u, "armor:%d" % int(RELIC[actor]))


## 本场的次数、冷却
static func fx(logic) -> Dictionary:
	if not logic.has_meta("relic_fx"):
		logic.set_meta("relic_fx", {})
	return logic.get_meta("relic_fx")


static func _has(b, id: int) -> bool:
	return b.state_ids.has(id)


static func _drop(logic, b, id: int) -> void:
	if _has(b, id):
		logic._state_remove(b, id, true)


## 一次行动全部结算完（XBattleLogic._act_body 末尾）。skill＝主招；没放成（被控、被跳过）为 null
static func act_end(logic, u, skill) -> Array:
	var logs := []
	if not on(logic.state):
		return logs
	if u is XActor and u.is_alive() and skill is Dictionary and not XBattleLogic.is_item(skill):
		_cast_done(logic, u, int(skill.get("id", 0)), logs)
	return logs


## 自己放完一招
static func _cast_done(logic, u, id: int, _logs: Array) -> void:
	match int(u.actor_id):
		93:
			if worn(u, 93):  # 日、水只留最近放的那一种；功能招不打断
				if SUN.has(id):
					_drop(logic, u, ST_WATER)
					logic._state_add(u, ST_SUN)
				elif WATER.has(id):
					_drop(logic, u, ST_SUN)
					logic._state_add(u, ST_WATER)
		98:
			if id == ARROW:
				_drop(logic, u, ST_MOON)
			elif id == MOON_DANCE and worn(u, 98):
				logic._state_add(u, ST_MOON)
		120:
			if HYDRO_HIT.has(id):
				_drop(logic, u, ST_CARE)
			elif id == HYDRO_HEAL and worn(u, 120):
				logic._state_add(u, ST_CARE)
