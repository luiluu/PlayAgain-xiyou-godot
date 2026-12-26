extends "res://tests/virtual_player/t867_boss_bench.gd"
## 【cc·T944】首领持续伤害封顶前后量数（台子取自 T942 诊断 v0.1 文末 t942_fast，场景、种子、挂法照旧）。只量数，不进整套。
## 用法：占槽.py --label T944 -- perl -e "alarm 600; exec @ARGV" -- <godot> --audio-driver Dummy --headless --path <工程> res://tests/virtual_player/t944_dot_bench.tscn
## 环境变量 T944_PICK＝难度/层/样本，逗号隔开（空＝九死、炼狱 × 28、36 层 × 3 个样本）。
## T944_STATUS：每回合重新挂，不出手，十回合逐跳实扣。T944_GEAR：单人穿这一件、每回合普攻一次，逐回合 [直伤, 回合末实扣]，末尾是普攻附加状态的 {状态: [挂上几率, 自己幸运, 首领幸运]}。
## 改前的数在 4e65f3537 的树里跑同一个脚本。

const FLOORS := [28, 36]
const DIFFS := ["jiusi", "lianyu"]
const SPECS := [[54], [35], [95], [164], [19], [243], [35, 54, 95], [243, 19]]
const GEAR := [["weapon", 1141], ["weapon", 732], ["weapon", 404], ["armor", 1191], ["weapon", 1731], ["weapon", 1889], ["armor", 2617]]


func _ready() -> void:
	_run.call_deferred()


func _setup_probe(s: XState, fl: int, ln: String, bs: int) -> XBattleLogic:
	XState._become_current(s)
	seed(bs + 55555)
	var troop := int(XGuardianRework.TROOPS.get(fl, 0))
	if fl == 36:
		if not XTianqiHorsemen.prepare(ln, s, "body"):
			return null
		troop = int(XTianqiLine.data(ln).shell_troop)
	var lg := XBattleLogic.new()
	lg.setup(troop, s, XBattleRandom.create(str(s.random_master)))
	if fl < 36:
		_drain(lg, lg.troop_events())
	return lg


func _boss(lg: XBattleLogic) -> XEnemy:
	for e in lg.enemies:
		if e.is_alive() and not e.hidden and XTianqiCombat.is_neg_hrg_boss(e):
			return e
	return null


func _status(lg: XBattleLogic, b: XBattler, source: XBattler, sid: int) -> void:
	XImportedBalance.set_acting(source)
	lg._state_add(b, sid)
	XImportedBalance.set_acting(null)


## 十回合逐跳实扣；挂法同 T942 _row（keep）
func _row(lg: XBattleLogic, target: XBattler, sources: Array, ids: Array) -> Array:
	target.hp = target.mhp
	var hits := []
	for turn_index in 10:
		lg.turn = turn_index + 1
		if target.is_alive():
			for i in sources.size():
				_status(lg, target, sources[i], int(ids[i]))
		var before := target.hp
		lg.turn_end_battler(target, [])
		hits.append(roundi(maxf(0.0, before - target.hp)))
	return hits


func _saved(b: XBattler) -> Array:
	return [b.hp, b.mp, b.tp, b.shield, b.state_ids.duplicate(), b.state_turns.duplicate(),
		b.state_origins.duplicate(), b.state_floors.duplicate(), b.state_data.duplicate(true),
		b.buffs.duplicate(), b.buff_turns.duplicate(), b.resource_death_blocked]


func _restore(b: XBattler, s: Array) -> void:
	b.state_ids.assign(s[4])
	b.state_turns = s[5].duplicate()
	b.state_origins = s[6].duplicate()
	b.state_floors = s[7].duplicate()
	b.state_data = s[8].duplicate(true)
	b.buffs.assign(s[9])
	b.buff_turns.assign(s[10])
	b.runtime_result = XResourceContext.empty_result()
	b.resource_death_blocked = s[11]
	b.param_mark_dirty()
	b.param_refresh()
	b.hp = s[0]
	b.mp = s[1]
	b.tp = s[2]
	b.shield = s[3]


func _clean(s: XState) -> void:
	for a in s.members():
		for sid in a.state_ids.duplicate():
			a.remove_state(sid)
		a.recover_all()


func _solo(lg: XBattleLogic, a: XActor, e: XEnemy, kind: String, id: int) -> Array:
	a.keep_unequippable = true
	var it := XGear.template(kind, id)
	lg.state.register_gear(it)
	var slot := a.equip_slots().find(int(it.etypeId))
	a.equips[slot] = it
	if kind == "weapon" and a.equips[1] is Dictionary and str(a.equips[1].get("kind", "")) == "weapon":
		a.equips[1] = null
	a.param_mark_dirty()
	a.refresh_passive()
	XActor.read_touch()
	a.mastery_levels = {a.attack_skill_id(): XTianqiSkills.mastery_cap()}
	a.mastery_uses = {}
	lg._battle_start_states()
	var odds := {}  # 特性 32 的普攻附加状态：挂上几率＝状态有效度×付与率×幸运差（XBattleLogic 效果 21）
	for tr in it.get("traits", []):
		if int(tr.code) == XBattler.TRAIT_ATTACK_STATE:
			odds[str(int(tr.dataId))] = [snappedf(lg.state_rate(e, int(tr.dataId)) * a.attack_states_rate(int(tr.dataId)) * XBattleLogic._luk_rate(a, e), 0.001), roundi(a.luk), roundi(e.luk)]
	var rows := []
	for ix in 10:
		if not e.is_alive() or not a.is_alive():
			rows.append([0, 0])
			continue
		lg.start_turn()
		var h0 := e.hp
		a.mp = a.mmp
		lg.act(a, a.attack_skill(), e)
		var h1 := e.hp
		lg.turn_end_battler(e, [])
		if a.is_alive():
			lg.turn_end_battler(a, [])
		rows.append([roundi(maxf(0.0, h0 - h1)), roundi(maxf(0.0, h1 - e.hp))])
	return [str(it.name), a.equips[slot] is Dictionary and int(a.equips[slot].get("base", 0)) == id, rows, odds]


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t944_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	verbose = false
	var crown := OS.get_cache_dir().path_join("t944_%d.json" % OS.get_process_id())
	var prev := XDemonCrown.path_override
	XDemonCrown.path_override = crown
	var teams: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/virtual_player/t867_teams.json"))
	var picked := OS.get_environment("T944_PICK").split(",", false)
	var count := 0
	var detached := 0
	for diff in DIFFS:
		var team: Dictionary = teams[1 if diff == "jiusi" else 4].duplicate(true)
		team.field = team.field.map(func(x): return int(x))
		team.helper = int(team.helper)
		var tpl := "B" if diff == "jiusi" else "C"
		for fl in FLOORS:
			for sample in [1, 2, 3]:
				var key := "%s/%d/%d" % [diff, fl, sample]
				if not picked.is_empty() and not picked.has(key):
					continue
				var ln := str(lines[sample - 1])
				var bs: int = 20261226 + fl * 1000 + sample
				_reset_crown_file(crown)
				var s: XState = _build_state(tpl, diff, team, fl, floor_level_cap(fl), ln, bs).state
				var lg := _setup_probe(s, fl, ln, bs)
				var e := _boss(lg)
				var a: XActor = lg.actors[0]
				var start_e := _saved(e)
				var start_random := lg.random.snapshot()
				print("T944_ANCHOR|%s|%s" % [key, JSON.stringify([e.display_name(), roundi(e.mhp), a.display_name()])])
				for ids in SPECS:
					_restore(e, start_e)
					lg.random = XBattleRandom.restore(start_random)
					print("T944_STATUS|%s|%s|%s" % [key, JSON.stringify(ids), JSON.stringify(_row(lg, e, lg.actors.slice(0, ids.size()), ids))])
				lg.end_battle(1)
				var worn := a.equips.duplicate()
				var mastery := a.mastery_levels.duplicate()
				var uses := a.mastery_uses.duplicate()
				for g in GEAR:
					_clean(s)
					a.equips = worn.duplicate()
					a.mastery_levels = mastery.duplicate()
					a.mastery_uses = uses.duplicate()
					a.param_mark_dirty()
					a.refresh_passive()
					XActor.read_touch()
					lg = _setup_probe(s, fl, ln, bs)
					var w := _solo(lg, lg.actors[0], _boss(lg), str(g[0]), int(g[1]))
					detached += 0 if bool(w[1]) else 1
					print("T944_GEAR|%s|%s:%d|%s" % [key, g[0], g[1], JSON.stringify(w)])
					lg.end_battle(1)
				count += 1
	_cleanup_crown(crown, prev)
	var total := picked.size() if not picked.is_empty() else 12
	print("TEST_RESULT=" + JSON.stringify({"passed": count - detached, "total": total}))
	get_tree().quit(0 if count == total and detached == 0 else 1)
