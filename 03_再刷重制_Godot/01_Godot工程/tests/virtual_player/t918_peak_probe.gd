extends "res://tests/virtual_player/t867_peak_probe.gd"
## 【cc·T918】芙空、咩咩子单招峰值：各形态 × 戴不戴法宝。每招取样和取最大照 T445 _measure_lianyu_fukong_pair，只是多了芙空基础形态和法宝；先粗筛再补满 hits 次。
## 用法同 t867_peak_probe（--actors=181,182 --seed=N …），多 --arms=relic,plain,generic,none；结果打印 T918|角色|形态|法宝|种子|峰值|招|物攻

const W := preload("res://tests/virtual_player/t918_wear.gd")


func _measure_lianyu_fukong_pair(s: XState, a: XActor, tier: String) -> Dictionary:
	var id := int(a.actor_id)
	var arms := ["relic", "generic", "none"]
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--arms="):
			arms = Array(x.substr(7).split(","))
	var base := s.to_dict().duplicate(true)
	for form in W.FORMS[id]:
		for arm in arms:
			var t := XState.from_dict(base.duplicate(true))
			XState._become_current(t)
			if not W.apply(t, id, form, arm):
				invalid = true
				continue
			var snap := t.to_dict().duplicate(true)
			var best := {}
			var first := {}
			var top := 0
			# 先每招 3 次粗筛，够得着最高那招 80% 的再补到 hits 次（浮动远小于两成，不会漏掉最大招；省约三分之二时间）
			for sid in XTianqiFukong.active_skill_ids(t.actor(id)):
				var sk := XDB.rec("Skills", int(sid))
				if sk.is_empty() or int(sk.get("damage", {}).get("type", 0)) != 1:
					continue
				for n in mini(3, hits):
					var r := _sample_fukong_pair(snap, id, form, sk, 20261117 + id + seed_off + n)
					if not r.is_empty() and (not first.has(sid) or int(r.peak) > int(first[sid].peak)):
						first[sid] = r
				if first.has(sid):
					top = maxi(top, int(first[sid].peak))
			for sid in first:
				var b: Dictionary = first[sid]
				if int(b.peak) >= top * 0.8:
					for n in range(3, hits):
						var r := _sample_fukong_pair(snap, id, form, XDB.rec("Skills", int(sid)), 20261117 + id + seed_off + n)
						if not r.is_empty() and int(r.peak) > int(b.peak):
							b = r
				if best.is_empty() or int(b.peak) > int(best.peak):
					best = b
			print("T918|%d|%s|%s|%d|%d|%s|%d" % [id, form, arm, seed_off / 1000, int(best.get("peak", 0)), str(best.get("skill_name", "")), roundi(float(best.get("atk", 0)))])
	XState._become_current(s)
	return {}  # 结果只看上面打印的 T918 行，不进 report（退出码不看）


## 芙空基础形态：原探针没量过，按满 3 层龙气量（同红光路的口径）
func _prime_fukong_form(logic: XBattleLogic, a: XActor, e, form: String, sk: Dictionary) -> void:
	if form == "fukong_base":
		XTianqiFukong.set_qi(logic, a, XTianqiFukong.QI_MAX)
	super(logic, a, e, form, sk)
