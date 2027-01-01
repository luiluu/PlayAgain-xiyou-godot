extends "res://tests/virtual_player/t867_boss_bench.gd"
## 【cc·T945 返修】甚尔天逆鉾、云裳钉影、迎锋、饿狼首领战改前改后各量一场首领战。只量数，不进整套，不改数值。
##   --cases=toji,spear,yunshang,yingfeng,garou  --seeds=1-4
## 改前＝把这个文件放进改前（e25032c16）的工程副本里跑，同一条命令；不用返修后才有的名字。
## 炼狱、固定队友（T867 单人那组）。甚尔自动选招、云裳打 28 层守层者；甚尔专打天逆鉾打 26 层金角银角（银角没有霸体；有霸体的守层者每到偶数回合自己清掉封印）；迎锋打 26 层替身（敌群 761 的求道者，改前不认）；饿狼打低层副本首领（敌群 20，改前不认），看突破涨多少。
const CASES := {
	"toji": {"who": 171, "troop": 0, "floor": 28},  # 自动选招
	"spear": {"who": 171, "troop": 462, "floor": 26, "force": [10219, 10215]},  # 手动专打天逆鉾（10215 切到这个形态）
	"yunshang": {"who": 174, "troop": 0, "floor": 28},
	"yingfeng": {"who": 163, "troop": 761, "floor": 26},
	"garou": {"who": 173, "troop": 20, "floor": 26},
}


class Count extends Bench:
	var sealed := 0  # 首领被封掉的行动
	var took := 0.0  # 我方掉的血
	var raw := 0.0  # 首领打出来的伤害（扣护盾之前）
	var hits := 0
	var foe := {}  # 敌人每次出手用的技能（带「封」＝出手时有天逆鉾封印）
	var mine := {}

	func act(u: XBattler, skill, target) -> Array:
		var was := XToji.seal_count(u) if u is XEnemy else 0
		if u is XEnemy:
			var k := "%s%s" % ["封 " if was > 0 else "", str(skill.get("id", 0)) if skill is Dictionary else "无"]
			foe[k] = int(foe.get(k, 0)) + 1
		elif int(u.actor_id) == focus and skill is Dictionary:
			mine[str(int(skill.id))] = int(mine.get(str(int(skill.id)), 0)) + 1
		var logs: Array = super(u, skill, target)
		if u is XEnemy and was > 0 and XToji.seal_count(u) < was:
			sealed += 1
		return logs

	func _execute_hp_damage(u: XBattler, t: XBattler, value: float, drain: bool) -> float:
		var before := float(t.hp)
		var res := super(u, t, value, drain)
		if t is XActor and u is XEnemy:
			took += maxf(0.0, before - maxf(0.0, float(t.hp)))
			raw += maxf(0.0, value)
			hits += 1
		return res


func _run() -> void:
	var cases := CASES.keys()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cases="):
			cases = Array(a.substr(8).split(",", false))
	preload("res://tests/xiyou_test_env.gd").isolate("t945fix_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XGojo.unlock_override = 1
	XEnemy.force_roll = 100.0
	verbose = false
	var crown := OS.get_cache_dir().path_join("t945_crown_%d.json" % OS.get_process_id())
	var prev := XDemonCrown.path_override
	XDemonCrown.path_override = crown
	for c in cases:
		for sd in seeds:
			_reset_crown_file(crown)
			var spec: Dictionary = CASES[c]
			var fl := int(spec.floor)
			var bs := 20261226 + fl * 1000 + int(sd)
			var info := {"name": c, "field": [int(spec.who)] + MATES, "roles": ROLES.duplicate(), "helper": HELPER}
			var s: XState = _build_state("C", "lianyu", info, fl, floor_level_cap(fl), "war", bs).state
			if c == "yingfeng":
				for a in s.battle_members():
					XZhenqi.data(a)
					a.zhenqi["brand_realm"] = 5
					a.zhenqi["brand"] = XTianqiBrand.node_of(5)
					a.zhenqi["brand_carved"] = 1
					a.zhenqi[XTianqiBrandRealm.KEY] = {"5": "yingfeng"}
					a.param_mark_dirty()
					a.refresh_passive()
					a.recover_all()
			var L := Count.new()
			L.focus = int(spec.who)
			var only: Array = spec.get("force", [])
			Bench.force = (func(lg, u, skill, target):
				for id in only:
					var sk: Dictionary = XDB.rec("Skills", id)
					if lg.can_use(u, sk) and not lg.alive(lg.enemies).is_empty():
						return [sk, u if id == 10215 else lg.alive(lg.enemies)[0]]
				return [skill, target]) if not only.is_empty() else Callable()
			if c == "garou":
				RF.stand(s, 4, 8)   # 敌群 20 在 4 层的图里
			_go(s, int(spec.troop) if int(spec.troop) > 0 else int(GUARDIAN[fl]) if GUARDIAN.has(fl) else int(XGuardianRework.TROOPS[fl]), bs, L)
			var hp0 := 0.0
			var left := 0.0
			for e in L.enemies:
				hp0 += float(e.mhp)
				left += maxf(0.0, float(e.hp))
			var bt := 0
			if c == "garou" and L.is_won():
				s.garou["breakthroughs"] = 100
				XGarou.credit_victory(s, L._garou, L._garou_boss)
				bt = int(s.garou.breakthroughs) - 100
			print("T945FIX|", JSON.stringify({"case": c, "seed": sd, "won": L.is_won(), "turns": L.turn, "deaths": L.actors.filter(func(a): return a.is_dead()).size(),
				"left": snappedf(left / maxf(1.0, hp0), 0.001), "dmg": roundi(float(L.dmg.get(L.focus, 0.0))), "team": roundi(L.total()), "took": roundi(L.took), "raw": roundi(L.raw), "hits": L.hits, "sealed": L.sealed, "foe": L.foe, "mine": L.mine, "bt": bt}.merged(RF.row())))
			L.end_battle(0 if L.is_won() else 2)
	_cleanup_crown(crown, prev)
	print("T945_BENCH_DONE")
	get_tree().quit.call_deferred(0)


func _go(s: XState, troop: int, sd: int, L: XBattleLogic) -> void:
	XState._become_current(s)
	seed(sd + 55555)
	RF.arm(s)
	L.setup(troop, s, XBattleRandom.create(str(s.random_master)))
	RF.guard(L, s)
	L.auto = true
	_drain(L, L.troop_events())
	for _r in max_turns:
		if L.is_over():
			return
		L.start_turn()
		L.take_turn_start_logs()
		var turn_first := true
		for _n in 120:
			var u := L.next_subject()
			_drain(L, L.troop_events(u if turn_first else null))
			turn_first = false
			if L.is_over() or u == null:
				break
			var cmd := [null, null] if L.take_cleared(u) else L.decide(u)
			L.act(u, cmd[0], cmd[1])
			if L.is_over():
				break
		if not L.is_over():
			L.end_turn()
			_drain(L, L.troop_events(null, true))
