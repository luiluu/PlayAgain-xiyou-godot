extends Node
## 心魔探针（T315，D244 甲）：心魔（立境，敌群 901／770）跟同层守层者同一口径各打一遍，报胜负。不是专项（不在 tests/ 顶层，检查.sh 不跑）；单独跑：
##   godot --headless --audio-driver Dummy --path 01_Godot工程 -s res://tests/test_main_loop.gd res://tests/virtual_player/xinmo_probe.tscn -- \
##     [--passed=5,10,15,20,25,30] [--teams=3] [--turns=40] [--seed=1] [--difficulty=jianxian] [--xinmo=off] [--no-guardian] [--out=<json>]
## 口径（T992 起）：队伍和存档走进度标尺正式建档器（ladder_build.gd），--difficulty 选档，默认艰险＝3 强 1 弱＋强助力。T315／T320 旧数是掉落中位装备，不能直接比。
## 「通关 C 层」：等级、装备、法宝取 C＋1 层，变量 20＝C＋1（XZhenqi.progress_floor＝C，心魔参照第 C 层守层者）。
## 每队两场：心魔（打心魔的是队里第一个输出职责的人，1 号走 770）、同层守层者（第 C 层那场）；都照游戏跑敌群事件，自动战斗打到分出胜负，最多 turns 回合。
## --traits=on|off：开关 XTianqiXinmoTraits.ENABLED（T320 r2；默认开。off＝T315 只对齐、无特点，对照用）。每场另报：特点挂上没有（key）、播报命中条数（hits=开战/触发文字 key:次数，沾尘无触发文字，用我方减益人次/回合 debuff 代替）、
##   fills（我方印纹满槽次数合计）、to（40 回合没打完＝超时，不算赢也不算输）。
## --keep-xparam：心魔不去守层者的闪避、魔闪、每回合回血（XGuardianRework.XINMO_DROP_XPARAM 置空），量胜率差是不是这几项带来的。
## 心魔「立住」＝赢且打心魔的人活着（XZhenqi.on_victory 同口径）。--xinmo=off：关 XGuardianRework.XINMO（心魔照原版，对照用）。
## 输出每行：XINMO passed=C team=[…] who=立境人 xinmo=won/stand/turns guardian=won/turns，末尾汇总 XINMO_SUMMARY。

const RF := preload("res://tests/virtual_player/real_floor.gd")
const BD := preload("res://tests/virtual_player/baseline_dps.gd")
const LB := preload("res://tests/virtual_player/ladder_build.gd")

var passed: Array = [5, 10, 15, 20, 25, 30]
var teams := 3
var turns := 40
var seed_v := 1
var difficulty := "jianxian"
var guardian := true
var out_path := ""
var missing: Array = []


func _ready() -> void:
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "xinmo_probe"):  # T689：量数一律关测试模式，关不掉就拒跑
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--passed="):
			passed = Array(a.substr(9).split(",")).map(func(x): return int(x))
		elif a.begins_with("--teams="):
			teams = int(a.substr(8))
		elif a.begins_with("--turns="):
			turns = int(a.substr(8))
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a.begins_with("--difficulty="):
			difficulty = a.substr(13)
		elif a == "--traits=off":
			XTianqiXinmoTraits.ENABLED = false
		elif a == "--traits=on":
			XTianqiXinmoTraits.ENABLED = true
		elif a == "--xinmo=off":
			XGuardianRework.XINMO = false
		elif a == "--keep-xparam":
			XGuardianRework.XINMO_DROP_XPARAM = []   # 心魔照守层者留着闪避、魔闪、每回合回血（对照：差距是不是这几项）
		elif a == "--no-guardian":
			guardian = false
		elif a.begins_with("--out="):
			out_path = a.substr(6)
	_run.call_deferred()


## 闭关在大厅打，已通 c 层；守层者那场站第 c 层的图
func _state(p: Dictionary, c: int, seed_val: int, hall := true) -> XState:
	var b := LB.build(c + 1, difficulty, difficulty, p.team, p.helper, seed_val)
	missing.append_array(b.report.missing)
	RF.enter(b.state, c, c + 1, RF.HALL if hall else 0, {"squad": "heart"})
	return b.state


## 打心魔的人：队里第一个输出职责（刻了印的）的人，没有就第一个
static func trial_actor(s: XState, team: Array) -> XActor:
	for id in team:
		if str(XTianqiBase.line_data().get("actors", {}).get(str(id), {}).get("role", "")) == "输出":
			return s.actor(int(id))
	return s.actor(int(team[0]))


## 按游戏开心魔战（XZhenqi._brand_trial 同样的 pending_trial），返回敌群号
static func start_xinmo(s: XState, a: XActor, c: int) -> int:
	var troop := int(XZhenqi.HEART_TROOP.get(a.actor_id, 0))
	if troop == 0:
		troop = int(XZhenqi.TRIAL_TROOP["心魔"])
	XZhenqi.pending_trial = {"actorId": a.actor_id, "target": maxi(1, c / 5), "ref": XZhenqi.trial_ref(s, 1), "kind": "心魔", "troopId": troop, "brand": true}
	return troop


func _fight(s: XState, troop: int, who: XActor = null) -> Dictionary:
	XState.current = s
	var logic := XBattleLogic.new()
	RF.arm(s, troop)
	logic.setup(troop, s, XBattleRandom.create(str(s.random_master)))
	RF.guard(logic, s)
	logic.auto = true
	var foe: Array = logic.enemies.filter(func(e): return not e.hidden)
	var info := {"enemy": foe.map(func(e): return e.display_name()), "eids": foe.map(func(e): return int(e.enemy_id)), "lv": s.battle_members().map(func(a): return int(a.level)), "hp": foe.map(func(e): return int(e.mhp)),
		"def": foe.map(func(e): return [int(e.param(3)), int(e.param(5))]), "atkScale": foe.map(func(e): return e.output_scale),
		"eva": foe.map(func(e): return snappedf(e.xparam(1), 0.01)), "hrg": foe.map(func(e): return snappedf(e.xparam(7), 0.01)),
		"harmRe": foe.map(func(e): return (e.passive_cache().harmRe as Dictionary).values().reduce(func(m, v): return maxf(m, float(v)), 0.0)),
		"skills": foe.map(func(e): return e.data().get("actions", []).map(func(x): return int(x.skillId)))}
	var hits := {}
	var key0 := XTianqiXinmoTraits.key_of(logic)
	var debuff_sum := 0
	BD._drain(logic, logic.troop_events())
	var done := 0
	for r in turns:
		logic.start_turn()
		_count(hits, logic.take_turn_start_logs(), key0)
		var count := 0
		var first := true
		while count < 80:
			var u := logic.next_subject()
			BD._drain(logic, logic.troop_events(u if first else null))
			first = false
			if u == null or logic.is_over():
				break
			count += 1
			var cmd := logic.decide(u)
			_count(hits, logic.act(u, cmd[0], cmd[1]), key0)
			if logic.is_over():
				break
		done += 1
		if logic.is_over():
			break
		for a in logic.actors:
			if a is XActor and a.is_alive():
				debuff_sum += XTianqiXinmoTraits.debuff_count(a)
		_count(hits, logic.end_turn(), key0)
	var fl := 0
	for a in logic.actors:
		fl += XTianqiBrand.fills_of(logic, a)
	info["fills"] = fl
	info["key"] = key0
	info["hits"] = hits
	info["debuff"] = debuff_sum
	var left := 0.0
	for e in logic.enemies:
		left += maxf(0.0, float(e.hp)) if e.is_alive() else 0.0
	info["won"] = logic.is_won()
	info["real"] = RF.row().stand   # stand 这个键已经给了「本人站着」
	info["lost"] = logic.is_lost()
	info["to"] = not logic.is_over()
	info["turns"] = done
	info["enemyLeft"] = int(left)
	info["stand"] = logic.is_won() and who != null and who.hp > 0
	XZhenqi.battle = {}
	XZhenqi.pending_trial = {}
	return info


## 把战报里的特点文字按 xinmo_traits.json 的 open／texts 归类计数（text 里 %s／%d 当通配）；没匹配的不数
func _count(hits: Dictionary, logs: Array, key: String) -> void:
	if key == "":
		return
	var row := XTianqiXinmoTraits.row(_target_of(key))
	var pats := {"open": _rx(str(row.get("open", "")))}
	for k in row.get("texts", {}):
		pats[k] = _rx(str(row.texts[k]))
	for l in logs:
		if not (l is Dictionary) or str(l.get("type", "")) != "battle_text":
			continue
		var t := str(l.get("text", ""))
		for k in pats:
			if (pats[k] as RegEx).search(t) != null:
				hits[k] = int(hits.get(k, 0)) + 1
				break


## 格式串（%s／%d／%%）→ 正则：字面部分逐字转义
static func _rx(fmt: String) -> RegEx:
	var out := "^"
	var i := 0
	while i < fmt.length():
		var ch := fmt[i]
		if ch == "%" and i + 1 < fmt.length():
			var n := fmt[i + 1]
			out += "%" if n == "%" else ".*"
			i += 2
			continue
		out += "\\" + ch if ch in "\\.^$*+?()[]{}|" else ch
		i += 1
	var r := RegEx.new()
	r.compile(out)
	return r


func _target_of(key: String) -> int:
	for t in range(1, 7):
		if XTianqiXinmoTraits.trait_key(t) == key:
			return t
	return 0


func _run() -> void:
	XEnemy.force_roll = 100.0
	XMessageBox.auto = true
	var rows := []
	var list := []
	var sum := {"xinmo": 0, "stand": 0, "guardian": 0, "lost": 0, "to": 0, "n": 0}
	for i in teams:
		var sd := seed_v * 1000 + i
		var p := LB.pick_team(difficulty, sd)
		if p.is_empty():
			push_error("XINMO: 抽不出 %s 队" % difficulty)
			get_tree().quit(2)
			return
		var team: Array = p.team
		list.append(p)
		for c in passed:
			var s := _state(p, int(c), sd)
			var who := trial_actor(s, team)
			var troop := start_xinmo(s, who, int(c))
			var xm := _fight(s, troop, who)
			var gd := {}
			if guardian:
				gd = _fight(_state(p, int(c), sd, false), int(XGuardianRework.TROOPS[int(c)]))
			rows.append({"passed": c, "floor": int(c), "diff": difficulty, "seed": seed_v, "team_idx": i, "helper": p.helper, "team": team, "who": who.actor_id, "troop": troop, "xinmo": xm, "guardian": gd})
			sum.n += 1
			sum.xinmo += 1 if bool(xm.won) else 0
			sum.lost += int(bool(xm.lost))
			sum.to += int(bool(xm.to))
			sum.stand += 1 if bool(xm.stand) else 0
			sum.guardian += 1 if bool(gd.get("won", false)) else 0
			print("XINMO passed=%d team=%s who=%d troop=%d xinmo=won:%s/stand:%s/to:%s/t%d key=%s fills=%d debuff=%d hits=%s hp=%s def=%s atk=%s eva=%s hrg=%s harmRe=%s left=%d skills=%s | guardian=%s" % [int(c), str(team), who.actor_id, troop,
				str(xm.won), str(xm.stand), str(xm.to), int(xm.turns), str(xm.key), int(xm.fills), int(xm.debuff), JSON.stringify(xm.hits), str(xm.hp), str(xm.def), str(xm.atkScale), str(xm.eva), str(xm.hrg), str(xm.harmRe), int(xm.enemyLeft), str(xm.skills),
				("won:%s/t%d hp=%s def=%s atk=%s" % [str(gd.won), int(gd.turns), str(gd.hp), str(gd.def), str(gd.atkScale)]) if not gd.is_empty() else "-"])
	XEnemy.force_roll = -1.0
	print("XINMO_SUMMARY drop_xparam=%s xinmo_on=%s won=%d/%d stand=%d/%d guardian_won=%d/%d lost=%d to=%d" % [str(XGuardianRework.XINMO_DROP_XPARAM), str(XGuardianRework.XINMO), int(sum.xinmo), int(sum.n), int(sum.stand), int(sum.n), int(sum.guardian), int(sum.n), int(sum.lost), int(sum.to)])
	if out_path != "":
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		fh.store_string(JSON.stringify({"xinmo": XGuardianRework.XINMO, "kit": LB.KIT, "difficulty": difficulty, "seed": seed_v, "missing": missing, "teams": list, "turns": turns, "rows": rows, "summary": sum}, "\t"))
	for m in missing:
		print("XINMO_ERROR missing ", m)
	get_tree().quit(0 if missing.is_empty() else 1)
