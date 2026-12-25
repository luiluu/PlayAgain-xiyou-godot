extends "res://tests/t928_gear_measure.gd"
## T936 量数（不是测试）：补了元素增幅的武器，戴着打出来的伤害和同类型、等级差 5 以内、启封掉得到的武器比。
## 同一个人、同一场、同一招（普攻换成这把武器补的那一系；法杖用魔攻招 939），每件打 N 次取平均；「拿掉」＝同一把去掉补的增幅。

const N := 60
## [武器, 元素, 层, 等级]
const WS := [[1077, 1, 17, 45], [1146, 1, 7, 20], [1154, 1, 13, 35], [1155, 1, 13, 35], [1392, 1, 15, 40], [1510, 4, 7, 20],
	[1504, 3, 5, 15], [1507, 1, 5, 15], [1521, 1, 13, 35], [1523, 9, 13, 35], [1833, 1, 29, 75]]


func level_of(it: Dictionary) -> int:
	var lv := str(it.get("meta", {}).get("req_level", ""))
	if lv.is_valid_int():
		return int(lv)
	var m := RegEx.create_from_string("等级需求[：:]\\s*(\\d+)").search(str(it.get("note", "")))
	return int(m.get_string(1)) if m != null else 0


func hit(s: XState, a: XActor, it: Dictionary, e: int, floor_n: int) -> float:
	for i in a.equips.size():
		a.equips[i] = null
	a.equips[0] = it
	a.param_mark_dirty()
	a.refresh_passive()
	var sk: Dictionary = XDB.rec("Skills", 939 if e == 9 else 1).duplicate(true)
	sk.damage.elementId = e
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[floor_n]), s, XBattleRandom.create("0000000000000936"))
	var total := 0.0
	for i in N:
		a.recover_all()
		a.tp = 100
		a.cooldowns.clear()
		var t = lg.enemies.filter(func(x): return not x.hidden)[0]
		t.hp = t.mhp
		for r in lg.act(a, sk, t):
			if r is Dictionary and r.get("type") == "hit" and r.get("target") != a:
				total += maxf(0.0, float(r.get("hp", 0.0)))
	lg.end_battle(1)
	return total / N


func _run() -> void:
	var kit := Kit.new("t936_weapon_measure")
	var s := Kit.new_game()
	s.map_id = 4
	var a: XActor = s.actor(int(s.party[0]))
	a.keep_unequippable = true
	var pool := XTianqiGear.drop_pool()
	for w in WS:
		a.change_level(int(w[3]))
		var me := XGear.template("weapon", w[0])
		var off := me.duplicate(true)
		off.id = 0  # 不走分档表，标签也拿掉
		off["base"] = 0
		off.note = RegEx.create_from_string("(?i)<Element Amplify[^>]*>").sub(str(off.note), "", true)
		if off.has("yep"):
			off.yep.erase("elementAmplify")
		var with := hit(s, a, me, w[1], w[2])
		var bare := hit(s, a, off, w[1], w[2])
		var list := {}
		for r in pool:
			if int(r[0]) != 2 or int(r[1]) == w[0]:
				continue
			var it := XGear.template("weapon", int(r[1]))
			if it.is_empty() or int(it.wtypeId) != int(me.wtypeId) or absi(level_of(it) - int(w[3])) > 5:
				continue
			list[str(int(r[1]))] = hit(s, a, it, w[1], w[2])
		var v := list.values()
		v.sort()
		var mid := float(v[v.size() / 2]) if not v.is_empty() else 0.0
		print("W936=", JSON.stringify({"w": w[0], "name": me.name, "elem": w[1], "with": roundi(with), "off": roundi(bare), "gain": snappedf(with / maxf(bare, 1.0), 0.001),
			"peers": v.size(), "median": roundi(mid), "ratio": snappedf(with / maxf(mid, 1.0), 0.01), "off_ratio": snappedf(bare / maxf(mid, 1.0), 0.01), "max": roundi(float(v[-1])) if not v.is_empty() else 0}))
	kit.teardown()
	get_tree().quit.call_deferred(0)
