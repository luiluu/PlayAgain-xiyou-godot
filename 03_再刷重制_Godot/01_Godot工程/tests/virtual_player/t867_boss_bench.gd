extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【cc·T867】启封全角色复量：首领实战（28、31、36 层守层者）。只量数，不改游戏数值；不是专项（不在 tests/ 顶层）。
## 炼狱档模板 C（D281、D271），同一份脚本也拷进 T826 前（aa4bc9a87）的工程副本里跑，所以本文件不直接写新开关的名字，
## 新开关放在 t867_modes.gd，--mode 不是 now／old 时才加载。
##   --mode=now|old|act|armor|weapon|tune|jinran|cap  --actors=单人名单  --teams=0,1…（TEAMS 下标）  --floors=28,31,36  --seeds=1-5
##   --max-turns=25  --out=<jsonl>：逐场追加，已有的（同 mode／case／层／种子）跳过，断了直接重跑同一条命令。
## 单人：被量的人＋固定队友（102 碧霄、13 刘备、120 希格雯，助力 6 吕布；同 T826 赤狐、甚尔两组的队友），只记他自己打掉的血。
## 36 层是四骑士本体，线按种子轮（1 战争 2 饥荒 3 死亡 4 瘟疫 5 战争）。

const MATES := [102, 13, 120]
const ROLES := ["输出", "坦克", "辅助", "辅助"]
const HELPER := 6
const SUN := [7113, 7097, 7098, 7099, 7100, 7101, 7102, 7103, 7104, 7105, 7106, 7107, 7108, 7110]
## 6 支常见队：T687 4.0 换池后的基准队（艰险 1、九死 2、炼狱 2、证道 1），都按炼狱练度量
var TEAMS: Array = []
var mode := "now"
var actors_arg: Array = []
var teams_arg: Array = []
var done := {}


## 人和人比，天平货一律不算（T1017）
func _init() -> void:
	RF.goods = false


class Bench extends VPLogic:
	var dmg := {}   # 角色号 → 打掉的血
	var acts := {}  # 角色号 → 行动次数（不含再释放）
	var casts := {}
	var heal := 0.0  # T871：被量的人自己出手时，我方实际回上来的血（复活也算，溢出不算）
	var derived := {}  # T935：被量的人出手时，云裳那条派生伤害（山河击蓄势等，直接扣血、不进 dmg）按技能号合计
	var trace: Array = []  # 每回合末的累计 [被量的人, 全队]，拆账批只打 8 回合，靠它和 now 的前 8 回合对齐
	var focus := 0
	var diag := false

	func total() -> float:
		var v := 0.0
		for k in dmg:
			v += float(dmg[k])
		return v

	func mark() -> void:
		trace.append([roundi(float(dmg.get(focus, 0.0))), roundi(total())])

	func start_turn() -> void:
		if turn > 0 and trace.size() < turn:
			mark()
		super()

	func _add(u, v: float) -> void:
		if u is XActor and v > 0.0:
			var id := int(u.actor_id)
			dmg[id] = float(dmg.get(id, 0.0)) + v

	static var force := Callable()  # T935：被量的人固定打法 (台子, 人, 本来选的招, 目标) → [招, 目标]

	func act(u: XBattler, skill, target) -> Array:
		if force.is_valid() and u is XActor and int(u.actor_id) == focus:
			var pick: Array = force.call(self, u, skill, target)
			skill = pick[0]
			target = pick[1]
		if diag and u is XActor and int(u.actor_id) == focus:  # 查「整场普攻」：蓝、状态、被封的技能类、哪些招能放
			var sk: Array = u.skills().filter(func(x): return int(x.get("occasion", 0)) <= 1 and int(x.get("stypeId", 0)) > 0)
			for e in alive(enemies):
				print("T867_FOE|t%d|%d%s|mdef=%d|元素=%s" % [turn, int(e.enemy_id), e.display_name() if e.has_method("display_name") else "", int(e.param(5)), str(range(1, 25).map(func(i): return "%d:%.2f" % [i, e.element_rate(i)]))])
			print("T867_DIAG|t%d|%s|mp=%d/%d tp=%d|states=%s|sealtype=%s|sealskill=%s|types=%s|can=%s|cost=%s" % [turn, str(skill.get("name", "")) if skill is Dictionary else "null", int(u.mp), int(u.mmp), int(u.tp),
				str(u.state_ids.map(func(i): return "%d%s" % [i, XDB.rec("States", i).get("name", "")])), str(u.traits_set(XBattler.TRAIT_STYPE_SEAL)), str(u.traits_set(XBattler.TRAIT_SKILL_SEAL)), str(u.traits_set(XBattler.TRAIT_STYPE_ADD)),
				str(sk.filter(func(x): return can_use(u, x)).map(func(x): return x.name)), str(sk.map(func(x): return "%s:%d" % [x.name, int(skill_cost(u, x).mp)]))])
		if u is XActor and skill is Dictionary:
			var id := int((u as XActor).actor_id)
			acts[id] = int(acts.get(id, 0)) + 1
			casts["%d:%d" % [id, int(skill.get("id", 0))]] = int(casts.get("%d:%d" % [id, int(skill.get("id", 0))], 0)) + 1
		if not (u is XActor and int(u.actor_id) == focus):
			return super(u, skill, target)
		var before: Array = actors.map(func(a): return maxf(0.0, float(a.hp)))
		var logs: Array = super(u, skill, target)
		for x in logs:
			if x is Dictionary and str(x.get("type", "")) == "yunshang_derived":
				var k := str(int(x.skill.id))
				derived[k] = float(derived.get(k, 0.0)) + float(x.hp)
		for i in mini(before.size(), actors.size()):
			heal += maxf(0.0, float(actors[i].hp) - float(before[i]))
		return logs

	func _execute_hp_damage(u: XBattler, t: XBattler, value: float, drain: bool) -> float:
		var before := float(t.hp)
		var res := super(u, t, value, drain)
		if t is XEnemy:
			_add(u, before - maxf(0.0, float(t.hp)))
		return res

	func gain_hp(b: XBattler, amount: float) -> void:
		var before := float(b.hp)
		super(b, amount)
		if b is XEnemy and amount < 0.0:
			_add(XImportedBalance.acting_battler(), before - maxf(0.0, float(b.hp)))

	func sequence_gain(t: XBattler, kind: String, value: float, subject: XBattler = null, resources: XResourceContext = null) -> float:
		var before := float(t.hp)
		var res := super(t, kind, value, subject, resources)
		if kind == "HP" and t is XEnemy:
			_add(subject, before - maxf(0.0, float(t.hp)))
		return res


func _ready() -> void:
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "t867_boss_bench"):
		return
	floors = [28, 31, 36]
	seeds = [1, 2, 3, 4, 5]
	max_turns = 25
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.substr(6)
		elif a.begins_with("--mode="):
			mode = a.substr(7)
		elif a.begins_with("--actors="):
			actors_arg = Array(a.substr(9).split(",", false)).map(func(x): return int(x))
		elif a.begins_with("--teams="):
			teams_arg = Array(a.substr(8).split(",", false)).map(func(x): return int(x))
		elif a.begins_with("--floors="):
			floors = Array(a.substr(9).split(",", false)).map(func(x): return int(x))
		elif a.begins_with("--seeds="):
			var p := a.substr(8).split("-")
			seeds = range(int(p[0]), int(p[p.size() - 1]) + 1)
		elif a.begins_with("--max-turns="):
			max_turns = int(a.substr(12))
	_run.call_deferred()


func _equip_actor(s: XState, a: XActor, tpl: String, diff: String, role: String, f: int, lv: int, rng: RandomNumberGenerator, qstream: XRandomStream, preferred_weapon := "") -> Array:
	if int(a.actor_id) == 95:  # 三笠：锻炼做满才算超强者（同 T445 _lianyu_state）
		s.set_variable(1490, 10)
	if int(a.actor_id) == 93:  # 炭治郎：日之呼吸全套（同 T760 首领台）
		for sid in SUN:
			if not a.skill_ids.has(sid):
				a.learn_skill(sid)
	if int(a.actor_id) == 71:  # 诸葛：五行招由遁甲天书·终篇（CE359）教，照事件的学会／忘掉顺序跑（T871；第一轮没补，整场普攻）
		for c in XDB.rec("CommonEvents", 359).list:
			if int(c.code) == 318:
				if int(c.parameters[2]) == 0:
					a.learn_skill(int(c.parameters[3]))
				else:
					a.forget_skill(int(c.parameters[3]))
	a.param_mark_dirty()
	a.refresh_passive()
	if preferred_weapon == "":
		preferred_weapon = str(WEAPONS.get(int(a.actor_id), ""))
	return super(s, a, tpl, diff, role, f, lv, rng, qstream, preferred_weapon)


## 按主招吃什么发武器，和峰值口径同一把（没列的照 T438 自己挑）
## T867 R1：98 金狐、108 奈叶主招吃魔攻，物攻不低于魔攻，自动挑会挑成物理武器，也写明法杖
const WEAPONS := {98: "staff", 108: "staff", 95: "katana", 122: "katana", 163: "fist", 167: "staff", 1: "sword", 3: "staff", 18: "sword", 169: "katana",
	171: "sword", 179: "sword", 180: "staff", 153: "staff", 78: "staff", 99: "staff", 124: "staff", 2: "staff", 100: "staff", 127: "staff"}


func _wpn(s: XState) -> Dictionary:
	var o := {}
	for a in s.members():
		var e = a.equips[0]
		o[str(a.actor_id)] = e.get("id", 0) if e is Dictionary else 0
	return o


func _load_done() -> void:
	if out_path == "" or not FileAccess.file_exists(out_path):
		return
	for l in FileAccess.get_file_as_string(out_path).split("\n", false):
		var d = JSON.parse_string(l)
		if d is Dictionary:
			done[str(d.key)] = true


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t867_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XImportedBalance.probe_enabled = XImportedBalance.probe_enabled + K.PROBE_ENABLE  # 同 k_calibrate：152、180 当已解锁
	XGojo.unlock_override = 1
	XEnemy.force_roll = 100.0
	verbose = false
	var crown := OS.get_cache_dir().path_join("t867_crown_%d.json" % OS.get_process_id())
	var prev := XDemonCrown.path_override
	XDemonCrown.path_override = crown
	TEAMS = JSON.parse_string(FileAccess.get_file_as_string("res://tests/virtual_player/t867_teams.json"))
	if not mode in ["now", "old", "act"]:
		load("res://tests/virtual_player/t867_modes.gd").apply(mode)
	_load_done()
	var cases := []
	for id in actors_arg:
		cases.append({"case": "a%d" % id, "focus": id, "tinfo": {"field": [id] + MATES, "roles": ROLES, "helper": HELPER}})
	for i in teams_arg:
		var t: Dictionary = TEAMS[i]
		cases.append({"case": "t%d" % i, "focus": 0, "tinfo": {"field": t.field.map(func(x): return int(x)), "roles": t.roles, "helper": int(t.helper)}})
	for c in cases:
		for fl in floors:
			for sd in seeds:
				var key := "%s|%s|%d|%d" % [mode, c.case, fl, sd]
				if done.has(key):
					continue
				var t0 := Time.get_ticks_msec()
				_reset_crown_file(crown)
				var ln: String = lines[(int(sd) - 1) % 4]
				var bs := 20261223 + int(fl) * 1000 + int(sd)
				var built := _build_state("C", "lianyu", c.tinfo.duplicate(true), int(fl), floor_level_cap(int(fl)), ln, bs)
				var s: XState = built.state
				var stat := {}
				for a in s.members():
					stat[str(a.actor_id)] = [roundi(a.mhp), roundi(a.param(2)), roundi(a.param(4)), roundi(a.param(6))]
				if sd == seeds[0]:
					for a in s.members():
						print("T867_GEAR|%s|%d|%s" % [key, int(a.actor_id), "、".join(PackedStringArray(a.equips.map(func(x): return str(x.get("name", x)) if x is Dictionary else (str(x.name) if x is Object and "name" in x else str(x)))))])
				var L := Bench.new()
				L.focus = int(c.focus)
				L.diag = OS.get_cmdline_user_args().has("--diag")
				var t1 := Time.get_ticks_msec()
				var r := _fight_d271_floor(s, int(fl), ln, bs, L)
				var turns := maxi(1, int(r.turns))
				L.mark()
				var team := L.total()
				var row := {"key": key, "mode": mode, "case": c.case, "floor": fl, "seed": sd, "won": r.won, "lost": r.get("lost", false),
					"turns": r.turns, "aborted": r.get("aborted", ""), "err": r.get("error", ""), "hp0": r.get("enemy_hp0", 0), "left": r.get("enemy_hp_left_pct", 0), "deaths": r.deaths,
					"focus_dpt": roundi(float(L.dmg.get(int(c.focus), 0.0)) / turns), "team_dpt": roundi(team / turns),
					"dmg": L.dmg, "heal": roundi(L.heal / turns), "trace": L.trace, "acts": L.acts, "derived": L.derived, "casts": L.casts, "stat": stat, "wpn": _wpn(s), "ms": [t1 - t0, Time.get_ticks_msec() - t1]}
				if out_path != "":
					var f := FileAccess.open(out_path, FileAccess.READ_WRITE if FileAccess.file_exists(out_path) else FileAccess.WRITE)
					f.seek_end()
					f.store_line(JSON.stringify(row))
					f.close()
				print("T867|%s|won=%s|turns=%d|focus=%d|team=%d|left=%s|ms=%s" % [key, str(r.won), int(r.turns), row.focus_dpt, row.team_dpt, str(row.left), str(row.ms)])
	_cleanup_crown(crown, prev)
	print("T867_BOSS_DONE")
	get_tree().quit.call_deferred(0)
