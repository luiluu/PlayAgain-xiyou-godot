extends Node
## 【小A·T960·未经审查】启封 16 件装备配技能书特效专项（Kyo D546）：
## - 16 件逐件断言段数／再释放次数，各有脱下反证（472 乱披风确认无空话）
## - 多件管同一招叠加（484+3664+483 奥术波动、673+1024 双持冲锋、1566+1600 星辰碎冰）
## - 491 影杀追加段暴击率 +50% 且 State 39 用后必清（含词条再释放）；1100 灾厄再放伤害精确 +30%
## - 再次释放防无限循环、付费／冷却／TP 只算一次、与连击和再释放词条同戴有精确段数上限
## - 装备卡、掉落详情、技能面板、自动战斗估伤、实战五处同数
## - 西游档同种子零差异（ENABLED true vs false）

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const T928 := preload("res://tests/tools/t928_gear_measure.gd")

var passed := 0
var total := 0


func _check(name: String, ok: bool, detail = "") -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("✗ ", name, " :: ", str(detail).left(600))


func _ready() -> void:
	_run.call_deferred()


func _equip_only(a: XActor, keys: Array) -> void:
	for i in a.equips.size():
		a.equips[i] = null
	var slots := a.equip_slots()
	for k in keys:
		var it := T928.item_of(str(k))
		var placed := false
		for i in slots.size():
			if int(slots[i]) == int(it.etypeId) and a.equips[i] == null:
				a.equips[i] = it
				placed = true
				break
		if not placed:
			# 支援双持或跨栏位验证（如双持 673+1024、1089+1024）
			for i in slots.size():
				if a.equips[i] == null:
					a.equips[i] = it
					break
	a.param_mark_dirty()
	a.refresh_passive()


func _cast_once(s: XState, a: XActor, sid: int, seed_s := "0000000000000960", troop_id := 0, extra_setup: Callable = Callable()) -> Dictionary:
	var prev_hp_m := XEnemy.measure_hp_mult
	XEnemy.measure_hp_mult = 1000.0
	var lg := XBattleLogic.new()
	var tid := troop_id if troop_id > 0 else 22
	lg.setup(tid, s, XBattleRandom.create(seed_s))
	a.recover_all()
	a.hp = a.mhp
	a.mp = a.mmp
	a.tp = 100
	a.cooldowns.clear()
	for st in a.state_ids.duplicate():
		a.remove_state(st)
	for e in lg.enemies:
		e.param_mark_dirty()
		e.hp = e.mhp
		e.eva = 0.0
		e.cnt = 0.0
	if extra_setup.is_valid():
		extra_setup.call(lg, a)
	var t = lg.enemies.filter(func(x): return not x.hidden and x.is_alive())[0]
	var sk := XDB.rec("Skills", sid)
	var mp0 := float(a.mp)
	var tp0 := float(a.tp)
	var logs := lg.act(a, sk, t)
	var hits := []
	var actions := 0
	var recasts := 0
	for r in logs:
		if not (r is Dictionary):
			continue
		if r.get("type") == "action" and is_same(r.get("user"), a):
			actions += 1
			if bool(r.get("recast", false)):
				recasts += 1
		elif r.get("type") == "hit" and not is_same(r.get("target"), a) and int((r.get("skill", {}) as Dictionary).get("id", 0)) == sid:
			hits.append(r)
	var out := {
		"hits": hits.size(),
		"hit_rows": hits,
		"actions": actions,
		"recasts": recasts,
		"alive": a.is_alive(),
		"mp_spent": mp0 - float(a.mp),
		"mp_once": float(lg.skill_cost(a, sk).mp),
		"tp_once": float(lg.skill_cost(a, sk).tp),
		"tp_delta": float(a.tp) - tp0,
		"cd": float(a.cooldowns.get(sid, 0.0)),
		"cb_log": XTianqiLedger.cb_log(lg),
		"b_log": XTianqiLedger._budget(lg).get("log", []).duplicate(),
		"state39": a.is_state_affected(39),
	}
	lg.end_battle(1)
	XEnemy.measure_hp_mult = prev_hp_m
	return out


func _set_fx_enabled(v: bool) -> void:
	XTianqiGearBookFx.ENABLED = v
	XTianqiGeneralBooks._recs.clear()
	XTianqiSkills._recs.clear()
	XTianqiSkills._gear_if.clear()
	XActor.skills_touch()


func _run() -> void:
	var kit := Kit.new("t960_gear_book_fx")
	XConfig.ensure_loaded()
	XUiSkin.FORCE = true
	var s := Kit.new_game("jianxian", "war", 960)
	s.map_id = 4
	XState.current = s
	var a: XActor = s.actor(int(s.party[0]))
	a.keep_unequippable = true
	a.change_level(60)
	for sid in [117, 453, 275, 282, 448, 452, 787, 784, 949, 957, 449, 1108, 321, 794, 939]:
		if not a.skill_ids.has(sid):
			a.learn_skill(sid)
		a.mastery_levels[sid] = 0

	# 1. 逐件实测段数／再释放次数＋脱下反证（涵盖全部 15 件生效件＋472 反证）
	var cases := [
		["armor:480 钉刺射击", ["armor:480"], [], 117, 2, 1, 1],
		["armor:480 后跳射击", ["armor:480"], [], 453, 2, 1, 1],
		["armor:241 炎柱术", ["armor:241"], [], 275, 3, 1, 1],
		["armor:483 奥术波动(再放)", ["armor:483"], [], 282, 2, 1, 2],
		["armor:483 奥术波动·普攻(再放)", ["weapon:1397", "armor:483"], ["weapon:1397"], 288, 6, 3, 2],
		["armor:483 奥术波动·玄心(再放)", ["armor:4996", "armor:483"], ["armor:4996"], 8087, 6, 3, 2],
		["armor:491 影杀", ["armor:491"], [], 448, 2, 1, 1],
		["armor:484 奥术波动", ["armor:484"], [], 282, 5, 1, 1],
		["armor:484 奥术波动·普攻", ["weapon:1397", "armor:484"], ["weapon:1397"], 288, 7, 3, 1],
		["armor:484 奥术波动·玄心", ["armor:4996", "armor:484"], ["armor:4996"], 8087, 7, 3, 1],
		["armor:574 碎骨腿", ["armor:574"], [], 452, 2, 1, 1],
		["armor:1008 肆虐之风", ["armor:1008"], [], 787, 2, 1, 1],
		["armor:1008 肆虐之风(普攻)", ["weapon:1041", "armor:1008"], ["weapon:1041"], 788, 2, 1, 1],
		["armor:1033 炽烈火柱", ["armor:1033"], [], 784, 3, 1, 1],
		["armor:1033 炽烈火柱(普攻)", ["weapon:1109", "armor:1033"], ["weapon:1109"], 1004, 3, 1, 1],
		["armor:1086 重力投杀(配引力法杖)", ["weapon:1061", "armor:1086"], ["weapon:1061"], 871, 2, 1, 1],
		["armor:1566 星辰碎冰", ["armor:1566"], [], 949, 2, 1, 1],
		["armor:1574 破军枪法", ["armor:1574"], [], 957, 5, 1, 1],
		["armor:3664 小龙人 奥术波动", ["armor:3664"], [], 282, 3, 1, 1],
		["armor:3664 小龙人 奥术波动·普攻", ["weapon:1397", "armor:3664"], ["weapon:1397"], 288, 5, 3, 1],
		["weapon:673 冲锋", ["weapon:673"], [], 449, 3, 1, 1],
		["weapon:673 流沙冲锋", ["weapon:673"], [], 1108, 3, 1, 1],
		["weapon:673 狂怒冲锋(随机2敌)", ["weapon:673"], [], 321, 6, 2, 1],
		["weapon:1024 无畏冲锋", ["weapon:1024"], [], 794, 3, 1, 1],
		["weapon:1024 流沙冲锋", ["weapon:1024"], [], 1108, 3, 1, 1],
		["weapon:1024 狂怒冲锋(随机2敌)", ["weapon:1024"], [], 321, 6, 2, 1],
		["weapon:1024 天界冲锋(双持)", ["weapon:1089", "weapon:1024"], ["weapon:1089"], 944, 3, 1, 1],
		["weapon:1100 灾厄 坍缩黑洞(再放)", ["weapon:1100"], [], 939, 2, 1, 2],
	]
	for c in cases:
		var lbl: String = c[0]
		var on_eq: Array = c[1]
		var off_eq: Array = c[2]
		var sid: int = c[3]
		var want_on: int = c[4]
		var want_off: int = c[5]
		var want_acts: int = c[6]
		_equip_only(a, on_eq)
		var r_on := _cast_once(s, a, sid)
		_equip_only(a, off_eq)
		var r_off := _cast_once(s, a, sid)
		_check("实战段数 " + lbl, r_on.hits == want_on and r_on.actions == want_acts and r_off.hits == want_off and r_off.actions == 1,
			{"on": [r_on.hits, r_on.actions], "off": [r_off.hits, r_off.actions], "want": [want_on, want_acts, want_off]})

	# 2. 491 影杀追加段暴击率 +50% 且 State 39 用后必清（复用单场 lg 加速）
	_equip_only(a, ["armor:491"])
	var c1 := 0
	var c2 := 0
	var leak39 := false
	var lg491 := XBattleLogic.new()
	lg491.setup(22, s, XBattleRandom.create("0000000000004910"))
	var t491 = lg491.enemies.filter(func(x): return not x.hidden and x.is_alive())[0]
	t491.added_params[0] = 99999999.0
	t491.param_mark_dirty()
	t491.eva = 0.0
	t491.cnt = 0.0
	var sk448 := XDB.rec("Skills", 448)
	for _idx in range(120):
		a.hp = a.mhp
		a.mp = a.mmp
		a.tp = 100
		a.cooldowns.clear()
		t491.hp = t491.mhp
		var hrows := []
		for r in lg491.act(a, sk448, t491):
			if r is Dictionary and r.get("type") == "hit" and not is_same(r.get("target"), a) and int((r.get("skill", {}) as Dictionary).get("id", 0)) == 448:
				hrows.append(r)
		if hrows.size() == 2:
			if bool(hrows[0].get("critical", false)):
				c1 += 1
			if bool(hrows[1].get("critical", false)):
				c2 += 1
		if a.is_state_affected(39):
			leak39 = true
	lg491.end_battle(1)
	_check("491 影杀追加段暴击率显著高于首段且 State 39 不残留", c2 - c1 >= 30 and not leak39, {"c1": c1, "c2": c2, "leak39": leak39})

	# 3. 1100 灾厄再次释放伤害精确 +30%（与首放比 1.30，临时关元素体系排除弱点易伤 11% 与暗蚀干扰）且付费／冷却只算一次
	_equip_only(a, ["weapon:1100"])
	var prev_elem_on := XTianqiElements.ENABLED
	var prev_elem_fx := XTianqiElements.EFFECTS
	XTianqiElements.ENABLED = false
	XTianqiElements.EFFECTS = false
	var r1100 := _cast_once(s, a, 939, "0000000000001100")
	var sum0 := 0.0
	var sum1 := 0.0
	var n_same := 0
	var lg1100 := XBattleLogic.new()
	lg1100.setup(22, s, XBattleRandom.create("0000000000001101"))
	var t1100 = lg1100.enemies.filter(func(x): return not x.hidden and x.is_alive())[0]
	t1100.added_params[0] = 99999999.0
	t1100.param_mark_dirty()
	t1100.param_refresh()
	t1100.eva = 0.0
	t1100.cnt = 0.0
	var sk939 := XDB.rec("Skills", 939)
	for _idx2 in range(40):
		a.hp = a.mhp
		a.mp = a.mmp
		a.tp = 100
		a.cooldowns.clear()
		t1100.hp = t1100.mhp
		var hr2 := []
		for r in lg1100.act(a, sk939, t1100):
			if r is Dictionary and r.get("type") == "hit" and not is_same(r.get("target"), a) and int((r.get("skill", {}) as Dictionary).get("id", 0)) == 939:
				hr2.append(r)
		if hr2.size() == 2 and bool(hr2[0].get("critical", false)) == bool(hr2[1].get("critical", false)):
			sum0 += float(hr2[0].get("hp", 0.0))
			sum1 += float(hr2[1].get("hp", 0.0))
			n_same += 1
	lg1100.end_battle(1)
	XTianqiElements.ENABLED = prev_elem_on
	XTianqiElements.EFFECTS = prev_elem_fx
	var avg_ratio := sum1 / sum0 if sum0 > 0.0 else 0.0
	_check("1100 灾厄再次释放伤害 +30%", n_same >= 10 and absf(avg_ratio - 1.3) < 0.02, {"n_same": n_same, "avg_ratio": avg_ratio})
	# 验证 MP 与冷却只算一次（实扣 MP 精确等于 1 次 skill_cost，冷却与脱下一致）
	var mp_1100: float = r1100.mp_spent
	var mp_1100_once: float = r1100.mp_once
	var cd_1100: float = r1100.cd
	_equip_only(a, [])
	var r1100_off := _cast_once(s, a, 939, "0000000000001100")
	_check("1100 灾厄再放不二次扣蓝／冷却", is_equal_approx(mp_1100, mp_1100_once) and is_equal_approx(cd_1100, float(r1100_off.cd)),
		{"on": [mp_1100, mp_1100_once, cd_1100], "off_cd": r1100_off.cd})
	# 验证 483 波动长袍不二次扣蓝／冷却
	_equip_only(a, ["armor:483"])
	var r483_on := _cast_once(s, a, 282, "0000000000000483")
	_equip_only(a, [])
	var r483_off := _cast_once(s, a, 282, "0000000000000483")
	_check("483 波动长袍再放不二次扣蓝／冷却", is_equal_approx(float(r483_on.mp_spent), float(r483_on.mp_once)) and is_equal_approx(float(r483_on.cd), float(r483_off.cd)),
		{"on": [r483_on.mp_spent, r483_on.mp_once, r483_on.cd], "off_cd": r483_off.cd})

	# 4. 多件同管一招叠戴（照原版叠）
	_equip_only(a, ["armor:484", "armor:3664", "armor:483"])
	var r_arc := _cast_once(s, a, 282)
	_check("484+3664+483 奥术波动叠戴 = (1+4+2)×2 = 14 段", r_arc.hits == 14 and r_arc.actions == 2, [r_arc.hits, r_arc.actions])
	_equip_only(a, ["armor:1566", "armor:1600"])
	var r_ice := _cast_once(s, a, 949)
	_check("1566+1600 星辰碎冰叠戴 = 1+1+2 = 4 段", r_ice.hits == 4 and r_ice.actions == 1, [r_ice.hits, r_ice.actions])
	_equip_only(a, ["weapon:673", "weapon:1024"])
	var r_ch1 := _cast_once(s, a, 1108)
	var r_ch2 := _cast_once(s, a, 321)
	_check("673+1024 双持流沙冲锋 5 段／狂怒冲锋 10 段", r_ch1.hits == 5 and r_ch2.hits == 10, [r_ch1.hits, r_ch2.hits])

	# 5. 再次释放＋连击＋再释放词条同戴：防无限循环与一回合段数上限
	var full_recast := [{"key": "recast", "tier": 4, "grade": "perfect", "value": 100, "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "value": 100, "extra": {"variant": "mo"}}]
	# 5a) 483 + 484 + 3664 + 必触发再释放词条放 282：主放 7 + 483 再放 7 + 词条回响 7，3 轮 21 段（T978 返修 1：说明里有「召唤」二字不再误拦）
	_equip_only(a, ["weapon:673", "armor:483", "armor:484", "armor:3664"])
	for eq in a.equips:
		if eq is Dictionary:
			eq["tianqi_affixes"] = full_recast.duplicate(true)
			break
	a.param_mark_dirty()
	a.refresh_passive()
	var r_cap1 := _cast_once(s, a, 282, "0000000000009601")
	_check("483+484+3664+必触发再释放词条 282 上限 3 轮 21 段（无熔断循环）",
		r_cap1.actions == 3 and r_cap1.recasts == 2 and r_cap1.hits == 21 and (r_cap1.cb_log as Array).is_empty(),
		{"acts": r_cap1.actions, "rc": r_cap1.recasts, "hits": r_cap1.hits, "cb": r_cap1.cb_log})
	# 5b) 1100 + 1578 + 必触发再释放词条放 939：主放 3 + 1100 再放 3 (+30%) + 词条再放 3 (原伤) = 9 段（3 轮）
	_equip_only(a, ["weapon:1100", "armor:1578"])
	for eq in a.equips:
		if eq is Dictionary:
			eq["tianqi_affixes"] = full_recast.duplicate(true)
			break
	a.param_mark_dirty()
	a.refresh_passive()
	var r_cap2 := _cast_once(s, a, 939, "0000000000009602")
	_check("1100+1578+必触发再释放词条 939 上限 3 轮 9 段（无熔断循环）",
		r_cap2.actions == 3 and r_cap2.recasts == 2 and r_cap2.hits == 9 and (r_cap2.cb_log as Array).is_empty(),
		{"acts": r_cap2.actions, "rc": r_cap2.recasts, "hits": r_cap2.hits, "cb": r_cap2.cb_log})
	# 5c) 483 + 288 替换普攻 + 必触发再释放词条：普攻不吃词条再释放，上限 2 轮 6 段
	_equip_only(a, ["weapon:1397", "armor:483"])
	for eq in a.equips:
		if eq is Dictionary:
			eq["tianqi_affixes"] = full_recast.duplicate(true)
			break
	a.param_mark_dirty()
	a.refresh_passive()
	var r_cap3 := _cast_once(s, a, 288, "0000000000009603")
	_check("483+288 替换普攻+必触发再释放词条 上限 2 轮 6 段（不无限循环）",
		r_cap3.actions == 2 and r_cap3.recasts == 1 and r_cap3.hits == 6 and (r_cap3.cb_log as Array).is_empty(),
		{"acts": r_cap3.actions, "rc": r_cap3.recasts, "hits": r_cap3.hits, "cb": r_cap3.cb_log})
	# 5d) 491 影杀 + 必触发再释放词条：2 轮 4 段且 State 39 不残留
	_equip_only(a, ["weapon:673", "armor:491"])
	for eq in a.equips:
		if eq is Dictionary:
			eq["tianqi_affixes"] = full_recast.duplicate(true)
			break
	a.param_mark_dirty()
	a.refresh_passive()
	var r_cap4 := _cast_once(s, a, 448, "0000000000009604")
	_check("491+必触发再释放词条 448 打 2 轮 4 段且 State 39 清干净",
		r_cap4.actions == 2 and r_cap4.hits == 4 and not bool(r_cap4.state39),
		{"acts": r_cap4.actions, "hits": r_cap4.hits, "s39": r_cap4.state39})
	# 5e) 483 + 484 + 3664 + 七印红印连击（seal=hong, extra_hits +1）+ 再释放词条放 282：T977 起红印不给技能加段，每轮 7 段，3 轮共 21 段
	_equip_only(a, ["weapon:673", "armor:483", "armor:484", "armor:3664"])
	var w_qiyin: Dictionary = a.equips[0]
	w_qiyin["tianqi_affixes"] = full_recast.duplicate(true)
	w_qiyin["qiyin"] = {"kind": "weapon", "seal": "hong", "key": "duanjian", "true_seal": false}
	a.param_mark_dirty()
	a.refresh_passive()
	var r_cap5 := _cast_once(s, a, 282, "0000000000009605")
	_check("483+484+3664+红印连击+再释放词条 282 上限 3 轮 21 段（无熔断循环）",
		r_cap5.actions == 3 and r_cap5.recasts == 2 and r_cap5.hits == 21 and (r_cap5.cb_log as Array).is_empty(),
		{"acts": r_cap5.actions, "rc": r_cap5.recasts, "hits": r_cap5.hits, "alive": r_cap5.alive, "blog": r_cap5.b_log})
	# 5f) 1100 + 1578 + 七印红印连击（extra_hits +1）+ 再释放词条放 939：每轮 3 段，3 轮共 9 段
	_equip_only(a, ["weapon:1100", "armor:1578"])
	var w_qiyin2: Dictionary = a.equips[0]
	w_qiyin2["tianqi_affixes"] = full_recast.duplicate(true)
	w_qiyin2["qiyin"] = {"kind": "weapon", "seal": "hong", "key": "duanjian", "true_seal": false}
	a.param_mark_dirty()
	a.refresh_passive()
	var r_cap6 := _cast_once(s, a, 939, "0000000000009606")
	_check("1100+1578+红印连击+再释放词条 939 上限 3 轮 9 段（无熔断循环）",
		r_cap6.actions == 3 and r_cap6.recasts == 2 and r_cap6.hits == 9 and (r_cap6.cb_log as Array).is_empty(),
		{"acts": r_cap6.actions, "rc": r_cap6.recasts, "hits": r_cap6.hits, "alive": r_cap6.alive, "blog": r_cap6.b_log})

	# 6. 五处同数（装备卡、掉落详情、技能面板、自动战斗估伤、实战）
	# 6a) 装备卡 & 掉落详情：15 件规范文本一致且不含旧长句；472 无空话
	var card_bad := []
	for e in XTianqiGearBookFx.ENTRIES:
		var it := XGear.template(str(e.kind), int(e.id))
		var b := XTianqiGearCard.build(it)
		var is_suit := not (e.get("set_ids", []) as Array).is_empty()
		var rows_t: Array = (b.rows as Array).map(func(r): return str(r.text))
		var suits_t: Array = (b.suits as Array).map(func(r): return str(r.text))
		var want := str(e.card)
		var drop_lines := XMapTransferScene.fixed_traits(it)
		var has_card: bool = suits_t.has(want) if is_suit else rows_t.has(want)
		var has_drop: bool = drop_lines.has(want)
		var has_old: bool = (rows_t + suits_t).any(func(x): return x != want and XTianqiGearBookFx.is_legacy_line(it, x))
		if not has_card or not has_drop or has_old:
			card_bad.append([e.kind, e.id, has_card, has_drop, has_old, rows_t, suits_t, drop_lines])
	_check("15 件装备卡与掉落详情同文同数且无旧长句", card_bad.is_empty(), card_bad)
	var it472 := XGear.template("weapon", 472)
	var b472 := XTianqiGearCard.build(it472)
	var d472 := XMapTransferScene.fixed_traits(it472)
	var c472 := str(XTianqiGearBookFx.entry_for("weapon", 472).get("card", ""))
	var ok472: bool = c472 != "" and (b472.rows as Array).any(func(r): return str(r.text) == c472) and d472.has(c472)
	_check("472 乱披风卡面与掉落详情同步新规范句（T962 已补装备给技）", ok472, [c472, b472.rows, d472])

	# 6b) 技能面板：穿上显示总段数／附加行，脱下还原
	var panel_bad := []
	for pc in [
		[["armor:480"], [], 117, 2, 1, ""],
		[["armor:241"], [], 275, 3, 1, ""],
		[["armor:484"], [], 282, 5, 1, ""],
		[["armor:484", "armor:3664"], [], 282, 7, 1, ""],
		[["armor:491"], [], 448, 2, 1, "追加 1 段暴击率 +50%"],
		[["armor:574"], [], 452, 2, 1, ""],
		[["armor:1008"], [], 787, 2, 1, ""],
		[["armor:1033"], [], 784, 3, 1, ""],
		[["weapon:1061", "armor:1086"], ["weapon:1061"], 871, 2, 1, ""],
		[["armor:1566"], [], 949, 2, 1, ""],
		[["armor:1574"], [], 957, 5, 1, ""],
		[["weapon:673"], [], 449, 3, 1, ""],
		[["weapon:673", "weapon:1024"], [], 1108, 5, 1, ""],
		[["weapon:673", "weapon:1024"], [], 321, 10, 2, ""],
		[["armor:483"], [], 282, 1, 1, "施放后再次释放 1 次"],
		[["weapon:1100"], [], 939, 1, 1, "施放后再次释放 1 次（该次伤害 +30%）"],
	]:
		_equip_only(a, pc[0])
		var sk_on := XDB.rec("Skills", int(pc[2]))
		var h_on := XTianqiSkillCategory.real_hits(sk_on, a)
		var card_on := XHelpCard.skin_card_data(XHelpCard.content(sk_on, "skill"), sk_on, a)
		var bag_on := _card_bag(card_on)
		_equip_only(a, pc[1])
		var sk_off := XDB.rec("Skills", int(pc[2]))
		var h_off := XTianqiSkillCategory.real_hits(sk_off, a)
		var card_off := XHelpCard.skin_card_data(XHelpCard.content(sk_off, "skill"), sk_off, a)
		var bag_off := _card_bag(card_off)
		var tag_ok := str(pc[5]) == "" or (bag_on.contains(str(pc[5])) and not bag_off.contains(str(pc[5])))
		if h_on != int(pc[3]) or h_off != int(pc[4]) or not tag_ok:
			panel_bad.append([pc[2], h_on, h_off, pc[3], pc[4], tag_ok, bag_on])
	_check("技能面板段数与附加行同数且脱下还原", panel_bad.is_empty(), panel_bad)

	# 6c) 自动战斗估伤：同装备下切 ENABLED true ÷ false 精确等于段数／再释放倍率
	var ai_bad := []
	for ac in [
		[["armor:480"], 117, 2.0],
		[["armor:241"], 275, 3.0],
		[["armor:483"], 282, 2.0],
		[["armor:484"], 282, 5.0],
		[["armor:484", "armor:3664", "armor:483"], 282, 14.0],
		[["armor:491"], 448, 2.0],
		[["armor:574"], 452, 2.0],
		[["armor:1008"], 787, 2.0],
		[["armor:1033"], 784, 3.0],
		[["weapon:1061", "armor:1086"], 871, 2.0],
		[["armor:1566"], 949, 2.0],
		[["armor:1574"], 957, 5.0],
		[["weapon:673"], 449, 3.0],
		[["weapon:673", "weapon:1024"], 1108, 5.0],
		[["weapon:1100"], 939, 2.3],
	]:
		_equip_only(a, ac[0])
		var sid_ai: int = ac[1]
		var want_r: float = ac[2]
		_set_fx_enabled(true)
		var lg1 := XBattleLogic.new()
		lg1.setup(22, s, XBattleRandom.create("0000000000009610"))
		var t1 = lg1.enemies.filter(func(x): return not x.hidden)[0]
		var d_on := XSmartAI.new(lg1, a)._safe_damage(a, t1, XDB.rec("Skills", sid_ai))
		lg1.end_battle(1)
		_set_fx_enabled(false)
		var lg2 := XBattleLogic.new()
		lg2.setup(22, s, XBattleRandom.create("0000000000009610"))
		var t2 = lg2.enemies.filter(func(x): return not x.hidden)[0]
		var d_off := XSmartAI.new(lg2, a)._safe_damage(a, t2, XDB.rec("Skills", sid_ai))
		lg2.end_battle(1)
		_set_fx_enabled(true)
		var ratio := d_on / d_off if d_off > 0.0 else 0.0
		if absf(ratio - want_r) > 0.02:
			ai_bad.append([sid_ai, ratio, want_r, d_on, d_off])
	_check("自动战斗估伤倍率与实战同数（15 条）", ai_bad.is_empty(), ai_bad)

	# 7. 西游档同种子零差异（ENABLED true vs false）
	var xs := XState.new_game(2, 1, [])
	XState.current = xs
	var xa: XActor = xs.actor(int(xs.party[0]))
	xa.keep_unequippable = true
	xa.change_level(50)
	for sid in [117, 275, 282, 448, 939, 957, 449]:
		if not xa.skill_ids.has(sid):
			xa.learn_skill(sid)
	var xy_bad := []
	for xc in [
		[["armor:480"], 117],
		[["armor:241"], 275],
		[["armor:483", "armor:484", "armor:3664"], 282],
		[["armor:491"], 448],
		[["armor:1574"], 957],
		[["weapon:1100"], 939],
		[["weapon:673"], 449],
	]:
		_equip_only(xa, xc[0])
		_set_fx_enabled(true)
		var r_true := _cast_once(xs, xa, int(xc[1]), "0000000000009699", 1)
		var td_true := XMapTransferScene.fixed_traits(XGear.template(str(xc[0][0]).get_slice(":", 0), int(str(xc[0][0]).get_slice(":", 1))))
		_set_fx_enabled(false)
		var r_false := _cast_once(xs, xa, int(xc[1]), "0000000000009699", 1)
		var td_false := XMapTransferScene.fixed_traits(XGear.template(str(xc[0][0]).get_slice(":", 0), int(str(xc[0][0]).get_slice(":", 1))))
		_set_fx_enabled(true)
		var hps_t: Array = (r_true.hit_rows as Array).map(func(r): return roundi(float(r.get("hp", 0.0))))
		var hps_f: Array = (r_false.hit_rows as Array).map(func(r): return roundi(float(r.get("hp", 0.0))))
		if r_true.hits != r_false.hits or hps_t != hps_f or td_true != td_false:
			xy_bad.append([xc[1], r_true.hits, r_false.hits, hps_t, hps_f])
	_check("西游档同种子零差异（战斗段数／伤害／掉落详情）", xy_bad.is_empty(), xy_bad)

	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)


func _card_bag(card: Dictionary) -> String:
	var parts := []
	for sec in card.get("sections", []):
		for r in sec.get("kv_rows", []):
			parts.append(str(r.get("label", "")) + " " + str(r.get("text", "")))
		for r in sec.get("rows", []):
			parts.append(str(r.get("text", "")))
	return "|".join(PackedStringArray(parts))
