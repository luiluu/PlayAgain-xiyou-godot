extends "res://tests/virtual_player/t984_group_c_team.gd"
## 【cc·T890】批 3B 的首领免疫表：每个种子 28 层免疫哪一系，六人每招伤害是哪一系。只导出，不打架。
## 重量汇总.py 拿它判「戴不戴都是 0」是不是真被免疫；台子的种子、楼层、配装改了要重导：--out=<t984_b3b_immune.json 的绝对路径>

const FLOOR := 28
const SEEDS := 30


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.substr(6)
	var immune := {}
	for sd in range(1, SEEDS + 1):
		var s := XState.new_game(XTianqi.legacy_of("jiusi"), 35, [])
		s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": "jiusi", "lineup": [35], "line": "war"}
		s.orb_seed = _battle_seed(sd)
		immune[str(sd)] = XTianqiElements.floor_deck(s, FLOOR).immune
	var elements := {}
	for aid in B3B_ACTORS:
		var by_skill := {}
		for on in [false, true]:
			var b := _build_state("B", "jiusi", {"field": [int(aid)] + T911B.MATES, "roles": T911B.ROLES, "helper": 71}, FLOOR, 75, "war", _battle_seed(1))
			XState._become_current(b.state)
			var a: XActor = b.state.actor(int(aid))
			P3B.dress(a, on, "book")
			for sk in a.skills() + [a.attack_skill()]:
				if int(sk.get("damage", {}).get("type", 0)) in [1, 5]:
					var seen: Array = by_skill.get(str(int(sk.id)), [])
					for e in XDamage.action_elements(sk, a):
						if not seen.has(int(e)):
							seen.append(int(e))
					by_skill[str(int(sk.id))] = seen
		elements[str(aid)] = by_skill
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"floor": FLOOR, "immune": immune, "elements": elements}, " ", true) + "\n")
	f.close()
	print("T984_IMMUNE|seeds=%d|actors=%d" % [immune.size(), elements.size()])
	get_tree().quit.call_deferred(0)


## 和 _run_b3b 里的 bs 同一个式子
func _battle_seed(sd: int) -> int:
	return 20261222 + FLOOR * 100 + sd
