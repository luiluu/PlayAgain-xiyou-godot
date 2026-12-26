extends Node
## T949 量数（不是测试）：深渊六式单人放一次打多少，和同一个人自带的伤害招比（口径：不超过 0.8 倍，D542）。
## 每招在自己那一层量，等级取那一层掉装备用的等级（XTianqiDrop.level_of）；弱、强、超强三档各取 5 个主攻方向对得上的人，不穿装备（两边一样）；
## 靶子是一只中性木桩（生命极厚、双防按那一层未知存在的原样、属性抗性全 1、没有被动）；命中必中、不暴击；一次出手连同它自己引出的追加都算。
## 六式按「学了强化」量，另列没学强化的；自带招取本人在这一级已会的主动伤害招里打得最多的一招，另列只看玄技的。种子 3 个，各种子单列。
## 用法：占槽.py --label T949 -- perl -e "alarm 600; exec @ARGV" -- 07_开发环境/godot --headless --audio-driver Dummy --path 01_Godot工程 res://tests/t949_measure.tscn
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const SEEDS := ["0000000000000949", "0000000000001949", "0000000000002949"]
const PER_TIER := 5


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


func _state(id: int, level: int) -> XState:
	var s := XTianqi.start_new_game(3, "jianxian", [id])
	s.orb_seed = 949
	XTianqi.take_pending()
	XTianqi._joining = true
	s.add_actor(id)
	XTianqi._joining = false
	XState._become_current(s)
	s.actor_max_level = 80
	s.map_id = 4
	s.actor(id).change_level_mv(level)
	return s


func _cast(s: XState, a: XActor, sid: int, troop: int, seed_s: String) -> float:
	var lg := Det.new()
	lg.setup(troop, s, XBattleRandom.create(seed_s))
	for e in lg.enemies:
		e.horseman = {}
		e._rates = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
		e.add_param(0, 1e11)
		e.param_mark_dirty()
		e.refresh_passive()
		e.hp = e.mhp
	a.recover_all()
	a.tp = 100.0
	a.cooldowns.clear()
	var sum := 0.0
	for r in lg.act(a, XDB.rec("Skills", sid), lg.enemies[0]):
		if r is Dictionary and str(r.get("type", "")) == "hit" and is_same(r.get("user"), a):
			sum += maxf(0.0, float(r.get("hp", 0.0)))
	return sum


func _run() -> void:
	var kit = Kit.new("t949_measure")
	for art in XTianqiAbyssSix.data().arts:
		var sid := int(art.book[1])
		var level := XTianqiDrop.level_of(int(art.floor))
		var phys: bool = XTianqiGeneralBooks.spec(sid).damage.stats.has("atk")
		var troop := int(art.troops[0])
		for tier in [XTier.WEAK, XTier.STRONG, XTier.SUPER]:
			var n := 0
			for id in XTianqiSkills.ids(tier):
				if n >= PER_TIER or XImportedBalance.is_disabled_actor(int(id)):
					continue
				var s := _state(int(id), level)
				var a: XActor = s.actor(int(id))
				if (a.atk > a.mat) != phys:
					continue
				var own := []
				for k in a.skill_ids:
					var t := XTianqiSkillCategory.tier_of(int(k))
					if t in ["fanji", "xuanji", "tianji"] and int(XDB.rec("Skills", int(k)).get("damage", {}).get("type", 0)) == 1:
						own.append([int(k), t])
				if own.is_empty():
					continue
				n += 1
				for seed_s in SEEDS:
					var best := [0.0, 0]
					var best_x := [0.0, 0]
					for o in own:
						var v := _cast(s, a, o[0], troop, seed_s)
						if v > best[0]:
							best = [v, o[0]]
						if o[1] == "xuanji" and v > best_x[0]:
							best_x = [v, o[0]]
					a.skill_ids.append(sid)
					a.param_mark_dirty()
					var plain := _cast(s, a, sid, troop, seed_s)
					a.learn_skill(int(art.boost[1]))
					var full := _cast(s, a, sid, troop, seed_s)
					a.skill_ids.erase(sid)
					a.skill_ids.erase(int(art.boost[1]))
					XActor.skills_touch()
					a.param_mark_dirty()
					a.refresh_passive()
					print("ROW\t", "\t".join([art.floor, XDB.rec("Skills", sid).name, level, tier, id, a.display_name(), seed_s.right(4), roundi(plain), roundi(full), roundi(best[0]), best[1], roundi(best_x[0]), best_x[1]].map(func(v): return str(v))))
	kit.teardown()
	get_tree().quit()
