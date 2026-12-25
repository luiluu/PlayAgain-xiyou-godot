extends "res://tests/virtual_player/t867_boss_bench.gd"
## T912：用结果扫漏改的老招——启封每个可用角色学得到的每一招，满级满进阶、满配下各放一次，记放招前后全队八项属性。
## 只看源码关键词会漏「备注每层 +1、层数由脚本按面板算」这类状态（奈叶星煌 1776）。
## 一行：k＝角色|技能，now＝放完立刻变了多少，next＝过一回合后和「同种子没放」比；每条 [我方第几人, 属性号, 之前, 之后]。
## start＝开战前后比（被动、开场招）。名单 t912_skills.json 由 天启篇漏项扫描.py 的 D 类追踪加书、号卷、装备招合成；0 组＝书和装备招，拿 1 号当施放者。
## 用法：godot --headless --audio-driver Dummy --path <工程> res://tests/virtual_player/t912_param_sweep.tscn -- --actors=108 [--skills=5694] --out=<jsonl>

const LIST := "res://tests/virtual_player/t912_skills.json"
const REL := 1.0
const ABS := 5000.0
var only: Array = []


static func panel(L: XBattleLogic) -> Array:
	return L.actors.map(func(a): return range(8).map(func(i): return a.param(i)))


static func diff(p: Array, q: Array) -> Array:
	var out := []
	for m in mini(p.size(), q.size()):
		for i in 8:
			var d: float = q[m][i] - p[m][i]
			if absf(d) > ABS or absf(d) > REL * absf(p[m][i]):
				out.append([m, i, roundi(p[m][i]), roundi(q[m][i])])
	return out


func _fresh(aid: int, sd: int) -> XState:
	seed(sd)
	return _build_state("C", "lianyu", {"field": [aid] + MATES.map(func(m): return m if m != aid else 12), "roles": ROLES, "helper": HELPER if aid != HELPER else 12}, 31, floor_level_cap(31), "war", sd).state


## 开一场，走到第一回合开头
func _open(s: XState, sd: int) -> XBattleLogic:
	XState._become_current(s)
	for a in s.members():
		a.recover_all()
	seed(sd)
	var L := XBattleLogic.new()
	L.setup(int(GUARDIAN[31]), s, XBattleRandom.create(str(s.random_master)))
	_flush(L)
	L.start_turn()
	L.take_turn_start_logs()
	_flush(L)
	return L


## 技能、状态预约的公共事件（奈叶穹极刷新领域走这条）跑完；没有预约也照实战查一次敌群页
func _flush(L: XBattleLogic) -> void:
	for i in 6:
		if L.is_over():
			return
		_drain(L, L.troop_events())
		if XBattleCommonEvent.reserved(L) <= 0:
			return


func _next(L: XBattleLogic) -> void:
	if not L.is_over():
		L.end_turn()
		_drain(L, L.troop_events(null, true))
	if not L.is_over():
		L.start_turn()
		L.take_turn_start_logs()
		_flush(L)


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--skills="):
			only = Array(a.substr(9).split(",", false)).map(func(x): return int(x))
	preload("res://tests/xiyou_test_env.gd").isolate("t912_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XImportedBalance.probe_enabled = XImportedBalance.probe_enabled + K.PROBE_ENABLE
	XGojo.unlock_override = 1
	XEnemy.force_roll = 100.0
	verbose = false
	var crown := OS.get_cache_dir().path_join("t912_crown_%d.json" % OS.get_process_id())
	var prev := XDemonCrown.path_override
	XDemonCrown.path_override = crown
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LIST))
	var rows := []
	for aid: int in actors_arg:
		var part := aid - 1000  # 1000～1011：0 组（书、号卷、装备招 387 招）分 12 份跑
		if part >= 0:
			aid = 0
		var who: int = aid if aid > 0 else 1
		var sd: int = 20261224 + int(aid)
		_reset_crown_file(crown)
		var s := _fresh(who, sd)
		var out_panel: Array = s.battle_members().map(func(a): return range(8).map(func(i): return a.param(i)))
		var L := _open(s, sd)
		var row0 := {"k": "%d|0" % aid, "start": diff(out_panel, panel(L)), "base": panel(L)[0].map(func(v): return roundi(v))}
		_next(L)
		var ctrl := panel(L)
		rows.append(row0)
		print("T912 " + JSON.stringify(row0))
		var ids: Array = list.get(str(aid), [])
		for n in ids.size():
			var id := int(ids[n])
			if part >= 0 and n % 12 != part:
				continue
			if not only.is_empty() and not only.has(id):
				continue
			var t0 := Time.get_ticks_msec()
			_reset_crown_file(crown)
			s = _fresh(who, sd)
			L = _open(s, sd)
			var u: XActor = s.actor(who)
			var rec := XDB.rec("Skills", id)
			if rec.is_empty():
				rows.append({"k": "%d|%d" % [aid, id], "err": "no_rec"})
				continue
			if not u.skill_ids.has(id):
				u.learn_skill(id)
			u.mp = u.mmp
			u.tp = 100.0
			var p0 := panel(L)
			var sc := int(rec.get("scope", 0))
			var t: XBattler = u if sc == 11 or sc == 0 else (s.battle_members()[1] if sc >= 7 else L.enemies[0])
			var usable := L.can_use(u, rec)
			L.act(u, rec, t)
			_drain(L, [])
			_flush(L)
			var p1 := panel(L)
			_next(L)
			var row := {"k": "%d|%d" % [aid, id], "use": usable, "now": diff(p0, p1), "next": diff(ctrl, panel(L)) if not L.is_over() else [], "ms": Time.get_ticks_msec() - t0}
			rows.append(row)
			if not row.now.is_empty() or not row.next.is_empty():
				print("T912 " + JSON.stringify(row))
	_cleanup_crown(crown, prev)
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(rows))
		f.close()
	print("T912_DONE %d" % rows.size())
	get_tree().quit.call_deferred(0)
