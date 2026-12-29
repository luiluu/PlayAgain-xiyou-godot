extends "res://tests/tools/t928_gear_measure.gd"
## T936 量数（不是测试）：补了元素增幅的武器，戴着打出来的伤害和同类型、等级差 5 以内、启封掉得到的武器比。
## 种子用 T936_SEEDS="0936,0937,0938" 给，倍数按种子各算一遍再取中位；PARTS 行把每次出手拆成主招段数、追加段数、暴击率、不暴击单下、攻击面板，看高在哪。
## 同一个人、同一场、同一招（普攻换成这把武器补的那一系；法杖用魔攻招 939），每件打 N 次取平均；「拿掉」＝同一把去掉补的增幅。

var seed_n := "0936"
var parts := {}  # 上一次 hit() 的拆分
var N := maxi(60, int(OS.get_environment("T936_N")))
## [武器, 元素, 层, 等级]
const WS := [[1077, 1, 17, 45], [1146, 1, 7, 20], [1154, 1, 13, 35], [1155, 1, 13, 35], [1392, 1, 15, 40], [1510, 4, 7, 20],
	[1504, 3, 5, 15], [1507, 1, 5, 15], [1521, 1, 13, 35], [1523, 9, 13, 35], [1833, 1, 29, 75]]


func _median(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var m := a.size() / 2
	if a.size() % 2 == 1:
		return float(a[m])
	return (float(a[m - 1]) + float(a[m])) * 0.5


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
	lg.setup(int(XGuardianRework.TROOPS[floor_n]), s, XBattleRandom.create("000000000000" + seed_n))
	var total := 0.0
	var each := []
	var states := {}
	for i in N:
		a.recover_all()
		a.tp = 100
		a.cooldowns.clear()
		var t = lg.enemies.filter(func(x): return not x.hidden)[0]
		t.hp = t.mhp
		for r in lg.act(a, sk, t):
			if r is Dictionary and r.get("type") == "hit" and r.get("target") != a:
				total += maxf(0.0, float(r.get("hp", 0.0)))
				each.append([roundi(float(r.get("hp", 0.0))), r.get("critical", false), int((r.get("skill", {}) as Dictionary).get("id", 0))])
		for x in t.state_ids:
			states[int(x)] = int(states.get(int(x), 0)) + 1
	if OS.get_environment("T936_EACH") != "":
		var plain := each.filter(func(x): return not x[1] and x[0] > 0 and x[2] == int(sk.id)).map(func(x): return x[0])
		plain.sort()
		print("EACH ", it.name, " 增幅 ", XDamage.own_bonus(a, e), " 不暴击 ", plain.size(), " 下，中位 ", plain[plain.size() / 2] if not plain.is_empty() else 0, "；共 ", each.size(), " 下；目标身上状态 ", states, " ", each.slice(0, 6))
	var own := each.filter(func(x): return x[2] == int(sk.id))
	var calm := own.filter(func(x): return not x[1] and x[0] > 0).map(func(x): return x[0])
	calm.sort()
	var own_sum := 0.0
	for x in own:
		own_sum += x[0]
	parts = {"main_hits": snappedf(float(own.size()) / N, 0.01), "other_hits": snappedf(float(each.size() - own.size()) / N, 0.01),
		"other_share": snappedf(1.0 - own_sum / maxf(total, 1.0), 0.01), "crit": snappedf(float(own.filter(func(x): return x[1]).size()) / maxi(1, own.size()), 0.01),
		"calm": calm[calm.size() / 2] if not calm.is_empty() else 0, "atk": a.param(4 if e == 9 else 2), "agi": a.param(6), "amp": snappedf(XDamage.own_bonus(a, e), 0.01)}
	lg.end_battle(1)
	return total / N


func _run() -> void:
	if OS.get_environment("XIYOU_MEASURE") == "":  # 量数脚本不是专项：全量和云端扫到时直接退，要量先设 XIYOU_MEASURE=1
		print('TEST_RESULT={"passed":1,"total":1,"note":"量数脚本，没设 XIYOU_MEASURE，没有量"}')
		get_tree().quit.call_deferred(0)
		return
	var kit := Kit.new("t936_weapon_measure")
	var s := Kit.new_game()
	s.map_id = 4
	var a: XActor = s.actor(int(s.party[0]))
	a.keep_unequippable = true
	var pool := XTianqiGear.drop_pool()
	var only := OS.get_environment("T936_ONLY")  # "1077,1523"：只量这几把
	hit(s, a, XGear.template("weapon", 1108), 1, 17)  # 头一场先空跑一遍，免得第一把吃亏
	var seeds := (OS.get_environment("T936_SEEDS") if OS.get_environment("T936_SEEDS") != "" else "0936").split(",")
	for w in WS:
		if only != "" and not only.split(",").has(str(w[0])):
			continue
		a.change_level(int(w[3]))
		var me := XGear.template("weapon", w[0])
		var off := me.duplicate(true)
		off.note = RegEx.create_from_string("(?i)<Element Amplify[^>]*>").sub(str(off.note), "", true)
		if off.has("yep"):
			off.yep.erase("elementAmplify")
		var ratios := []
		for sd in seeds:
			seed_n = sd
			var with := hit(s, a, me, w[1], w[2])
			var mine := parts
			var rows: Dictionary = XTianqiGear.elem_amp_table().weapons
			var row = rows[str(w[0])]
			rows.erase(str(w[0]))  # 分档表这一行也拿掉，别的（号、等级、攻防底子）都不动
			var bare := hit(s, a, off, w[1], w[2])
			rows[str(w[0])] = row
			var list := {}
			var peer_parts := {}
			for r in pool:
				if int(r[0]) != 2 or int(r[1]) == w[0] or OS.get_environment("T936_EACH") != "":
					continue
				var it := XGear.template("weapon", int(r[1]))
				if it.is_empty() or int(it.wtypeId) != int(me.wtypeId) or absi(level_of(it) - int(w[3])) > 5:
					continue
				list[str(int(r[1]))] = hit(s, a, it, w[1], w[2])
				peer_parts[str(int(r[1]))] = parts
			var v := list.values()
			v.sort()
			var mid := _median(v)
			ratios.append(snappedf(with / maxf(mid, 1.0), 0.001))
			var peer_ref := float(v[v.size() / 2]) if not v.is_empty() else 0.0
			for k in list:
				if is_equal_approx(list[k], peer_ref):
					print("PARTS=", JSON.stringify({"w": w[0], "seed": sd, "mine": mine, "peer": k, "theirs": peer_parts[k]}))
					break
			print("W936=", JSON.stringify({"w": w[0], "seed": sd, "name": me.name, "elem": w[1], "with": roundi(with), "off": roundi(bare), "gain": snappedf(with / maxf(bare, 1.0), 0.001),
				"peers": v.size(), "median": roundi(mid), "ratio": snappedf(with / maxf(mid, 1.0), 0.01), "off_ratio": snappedf(bare / maxf(mid, 1.0), 0.01), "max": roundi(float(v[-1])) if not v.is_empty() else 0}))
		ratios.sort()
		print("RATIO=", w[0], " ", ratios, " 中位 ", snappedf(_median(ratios), 0.001))
	kit.teardown()
	print('TEST_RESULT={"passed":1,"total":1,"note":"量完"}')
	get_tree().quit.call_deferred(0)
