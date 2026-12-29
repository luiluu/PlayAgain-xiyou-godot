class_name XBattlePerf
extends RefCounted
## 【cc·T785·未经审查】开战耗时记录（玩家反馈 0.05.01「进战斗、放技能前卡一会儿」，Mac 上量不出，要从玩家手机上拿数）。
## 只在发行包（OS.has_feature("template")）的西游档里记：每场从地图开战起，记几个时间点（截图、建战斗、画面建好、入场、
## 开场敌群事件、第一回合、前几次指令窗与出招的逻辑／演出）和 50 毫秒以上的长帧（带当时的阶段名），
## 收场时追加进存档目录的 battle_perf.json（只留最近 KEEP 场）。游戏内「反馈」打存档包时整个存档目录打包，这份文件跟着走。
## 只写这一份小文件，不读不改存档、不碰战斗逻辑与随机数；天启篇存档不记（零变化）。
## 优化 O-725。回退：ENABLED = false（不记、不写）。测试／本机核对用 FORCE = true 或环境变量 XIYOU_BATTLE_PERF=1。
static var ENABLED := true
static var FORCE := false
const FILE := "battle_perf.json"
const KEEP := 30
const LONG_MS := 50.0
const MAX_LONG := 40
const MAX_MARKS := 24
## 记几次指令窗／出招（开场卡顿只看前几下）
const MAX_ACTS := 3

static var _rec := {}
static var _t0 := 0
static var _last := 0
static var _phase := ""
static var _acts := 0


static func on() -> bool:
	if not ENABLED:
		return false
	if not (FORCE or OS.has_feature("template") or OS.get_environment("XIYOU_BATTLE_PERF") == "1"):
		return false
	var s := XState.current
	return s != null and not XTianqi.active(s)


static func active() -> bool:
	return not _rec.is_empty()


## 地图开战第一步（截图之前）；from_scene＝战斗画面 setup 时补开（事件里直接建战斗、测试）：已在记就不重开
static func begin(troop: int, from_scene := false) -> void:
	if from_scene and active() and int(_rec.get("troop", -1)) == troop:
		return
	_rec = {}
	_acts = 0
	_last = 0
	if not on():
		return
	_t0 = Time.get_ticks_usec()
	var s := XState.current
	_rec = {
		"at": Time.get_datetime_string_from_system(),
		"code": XUpdateClient.current_code(),
		"platform": OS.get_name(),
		"troop": troop,
		"slots": s.battle_slots.duplicate(),
		"rift": XRift.stage(),
		"anim": XConfig.flag("CombatSkillAnimation"),
		"speed": XConfig.battle_speed(),
		"marks": [],
		"long": [],
		"frames": 0,
		"from": "scene" if from_scene else "map",
	}
	_phase = "start"


static func _ms() -> float:
	return snappedf((Time.get_ticks_usec() - _t0) / 1000.0, 0.1)


static func mark(name: String) -> void:
	if not active():
		return
	_phase = name
	var marks: Array = _rec.marks
	if marks.size() < MAX_MARKS:
		marks.append([name, _ms()])


## 指令窗／出招逐次记，只记前 MAX_ACTS 次
static func mark_act(name: String, extra := "") -> void:
	if not active() or _acts >= MAX_ACTS:
		_phase = name
		return
	mark(name + (":" + extra if extra != "" else ""))


static func act_done() -> void:
	if active():
		_acts += 1


## 战斗画面每帧调：两帧间隔超过 LONG_MS 记一条 [阶段, 毫秒, 距开战毫秒]
static func frame() -> void:
	if not active():
		return
	var now := Time.get_ticks_usec()
	_rec.frames = int(_rec.frames) + 1
	if _last > 0:
		var ms := (now - _last) / 1000.0
		if ms >= LONG_MS and (_rec.long as Array).size() < MAX_LONG:
			(_rec.long as Array).append([_phase, snappedf(ms, 0.1), _ms()])
	_last = now


## 收场（战斗画面离树）：追加进存档目录的 battle_perf.json，只留最近 KEEP 场
static func finish() -> void:
	if not active():
		return
	_rec["total_ms"] = _ms()
	var rec := _rec
	_rec = {}
	var path := XSave.dir().path_join(FILE)
	var list: Array = []
	if FileAccess.file_exists(path):
		var j := JSON.new()
		if j.parse(FileAccess.get_file_as_string(path)) == OK and j.data is Array:
			list = j.data
	list.append(rec)
	while list.size() > KEEP:
		list.pop_front()
	var dir_err := DirAccess.make_dir_recursive_absolute(XSave.dir())
	if dir_err != OK:
		push_warning("XBattlePerf: 创建性能日志目录失败：%s（err=%d）" % [XSave.dir(), dir_err])
		return
	var bytes := JSON.stringify(list).to_utf8_buffer()
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("XBattlePerf: 写入性能日志失败（无法打开）：%s（err=%d）" % [tmp, FileAccess.get_open_error()])
		return
	f.store_buffer(bytes)
	f.close()
	if FileAccess.get_file_as_bytes(tmp) != bytes or DirAccess.rename_absolute(tmp, path) != OK:
		DirAccess.remove_absolute(tmp)
		push_warning("XBattlePerf: 写入性能日志校验或替换失败：%s" % path)
