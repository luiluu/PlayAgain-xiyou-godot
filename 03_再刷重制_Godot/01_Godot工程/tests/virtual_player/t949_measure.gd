extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## T949 量数（不是测试）：深渊六式单人放一次打多少，和同一个人自带的伤害招比（口径：不超过 0.8 倍，D542）。
## 每招在自己那一层量：等级取那一层掉装备用的等级（XTianqiDrop.level_of），配装、进阶、养成照 T438 的 B 模板（九死档），只留一个人上场；
## 弱、强、超强三档各取前 PER_TIER 个主攻方向对得上的人。靶子是那一层未知存在改成的中性木桩（生命极厚、双防原样、属性抗性全 1、没有被动）；
## 命中必中、不暴击；一次出手连同它自己引出的追加都算，每次出手另开一场，不串状态。
## 六式按「学了强化」量，另列没学强化的；自带招取本人已会的主动伤害招里打得最多的一招（秘籍、技能书学来的不算），另列只看玄技的。种子 3 个（配装和战斗随机一起换），各种子单列。
## 用法：占槽.py --label T949 -- perl -e "alarm 600; exec @ARGV" -- 07_开发环境/godot --headless --audio-driver Dummy --path 01_Godot工程 res://tests/virtual_player/t949_measure.tscn -- [--floor=13,15]
const SEEDS := [949, 1949, 2949]
const PER_TIER := 3
const FIELD := {"roles": ["输出", "坦克", "辅助", "辅助"], "helper": 71}


class Det extends XBattleLogic:
	func _float(reason: String) -> float:
		match reason:
			"hit":
				return 0.0
			"evade", "critical", "counter":
				return 0.9999
		return super._float(reason)


func _ready() -> void:
	_run.call_deferred()


func _solo(id: int, floor_no: int, level: int, sd: int) -> XState:
	var mates := [13, 127, 96].map(func(m): return m if m != id else 12)
	var s: XState = _build_state("B", "jiusi", {"field": [id] + mates, "roles": FIELD.roles, "helper": FIELD.helper}, floor_no, level, "war", sd).state
	for i in [1, 2, 3, 4]:
		s.set_battle_slot(i, 0)
	return s


func _collect(logs, a, out: Array) -> void:
	for r in logs:
		if r is Array:
			_collect(r, a, out)
		elif r is Dictionary and str(r.get("type", "")) == "hit" and r.get("target") is XEnemy and not bool(r.get("reflected", false)):
			out.append(maxf(0.0, float(r.get("shown", {}).get("hp", r.get("hp", 0.0)))) + float(r.get("hit_extra", 0.0)))


## 放一次：[合计, 段数]
func _cast(s: XState, a: XActor, sid: int, troop: int, sd: int) -> Array:
	var lg := Det.new()
	lg.setup(troop, s, XBattleRandom.create(XRandomStream.hex64(sd)))
	lg.enemies = [lg.enemies[0]]
	var e = lg.enemies[0]
	e.horseman = {}
	e._rates = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
	e.add_param(0, 1e11)
	e.param_mark_dirty()
	e.refresh_passive()
	e.hp = e.mhp
	a.recover_all()
	a.tp = 100.0
	a.cooldowns.clear()
	var segs := []
	_collect(lg.act(a, XDB.rec("Skills", sid), e), a, segs)
	lg.end_battle(0)
	return [segs.reduce(func(x, y): return x + y, 0.0), segs.size()]


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t949_measure_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	XTianqiSkills.data()
	var t0 := Time.get_ticks_msec()
	var t_build := 0
	var floors_only := []
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--floor="):
			floors_only = Array(x.substr(8).split(",")).map(func(v): return int(v))
	for art in XTianqiAbyssSix.data().arts:
		var sid := int(art.book[1])
		var fl := int(art.floor)
		if not floors_only.is_empty() and not fl in floors_only:
			continue
		var level := XTianqiDrop.level_of(fl)
		var phys: bool = XTianqiGeneralBooks.spec(sid).damage.stats.has("atk")
		for tier in [XTier.WEAK, XTier.STRONG, XTier.SUPER]:
			var n := 0
			for id in XTianqiSkills.ids(tier):
				if n >= PER_TIER:
					break
				if XTianqi._disabled(int(id)) or int(id) == int(FIELD.helper):
					continue
				var used := false
				for sd in SEEDS:
					var tb := Time.get_ticks_msec()
					var s := _solo(int(id), fl, level, sd)
					var a: XActor = s.actor(int(id))
					t_build += Time.get_ticks_msec() - tb
					if (a.param(2) > a.param(4)) != phys:
						break
					var best := [0.0, 0, 0]
					var best_x := [0.0, 0, 0]
					for k in a.skill_ids.duplicate():
						var t := XTianqiSkillCategory.tier_of(a, int(k))
						if not t in ["fanji", "xuanji", "tianji"] or not XTianqiGeneralBooks.spec(int(k)).is_empty() or not XTianqiSkills.spec(int(k)).has("damage"):
							continue
						if not XSmartAI.for_opponent(XDB.rec("Skills", int(k))):
							continue
						var v := _cast(s, a, int(k), int(art.troops[0]), sd)
						if v[0] > best[0]:
							best = [v[0], int(k), v[1]]
						if t == "xuanji" and v[0] > best_x[0]:
							best_x = [v[0], int(k), v[1]]
					a.learn_skill(sid)
					var plain := _cast(s, a, sid, int(art.troops[0]), sd)
					a.learn_skill(int(art.boost[1]))
					var full := _cast(s, a, sid, int(art.troops[0]), sd)
					used = true
					print("ROW\t", "\t".join([fl, XDB.rec("Skills", sid).name, level, tier, id, a.display_name(), sd, roundi(plain[0]), roundi(full[0]), roundi(best[0]), best[1], roundi(best_x[0]), best_x[1], plain[1], full[1], best[2], roundi(a.param(2)), roundi(a.param(4))].map(func(v): return str(v))))
				if used:
					n += 1
	print("DONE ", Time.get_ticks_msec() - t0, "ms，其中搭台 ", t_build, "ms")
	get_tree().quit()
