extends Node
## T869 技能等级重做第一张（XTianqiSkillLevel）：招式归并、层数上限、旧档不压低，总开关默认关。
## 一、归并表：启封角色的主动招个个有归属、不重复；二、开着时 10 级以内每个技能号的伤害和关着逐点相同；
## 三、上限按层数，五个难度一样，变量 8、13 怎么设都一样；四、旧档更高的等级读档、升级、再存都不压；
## 五、换进阶、换形态、换普攻等级都在，追加招学在身上才共用；六、渡鸦、宿傩、甚尔、饿狼、小猫剑圣、斯盖、无面异化逐个验；
## 七、战力缓存签名、测试模式、进塔那扇门；八、敌人、西游档照旧；九、关掉开关旧记录原样。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const FLOORS := {1: 4, 5: 4, 6: 5, 10: 5, 11: 6, 15: 6, 16: 7, 20: 7, 21: 8, 25: 8, 26: 9, 29: 9, 30: 10, 36: 10}
var results: Array = []
var kit


class Host extends Node:
	var toasts := []
	func refresh_events() -> void:
		pass
	func character(_id: int, _event_id: int):
		return null
	func toast(text: String) -> void:
		toasts.append(text)


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _state(lineup: Array, floor_no := 1, diff := 3) -> XState:
	var s := XTianqi.start_new_game(diff, "jianxian", lineup)
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	XState._become_current(s)
	s.actor_max_level = 80
	s.set_variable(20, floor_no)
	for id in lineup:
		s.actor(int(id)).change_level_mv(80)
	return s


func _switch(v: bool) -> void:
	XTianqiSkillLevel.ENABLED = v


## 真打法：付费记一次，行动结束结算
func _use(a, id: int, times := 1) -> void:
	for i in times:
		XSkillMastery.record(a, XDB.rec("Skills", id))
		XSkillMastery.all_actions_end(a)


func _raw(a, id: int, lv: int, used := 0.0) -> void:
	a.mastery_levels[id] = lv
	a.mastery_uses[id] = used


func _run() -> void:
	XTianqiSkillLevel.USES = false  # 次数表、存次数、起步是 T887 加的，在 xiyou_tianqi_skill_uses 里测；这里照老次数测归并和上限
	XTianqiSkillLevel.START = false
	kit = Kit.new("xiyou_tianqi_skill_level")
	_check("default_on", XTianqiSkillLevel.ENABLED)
	_switch(false)  # T900 起默认开；下面先关掉走回退那一段，再打开走正文
	XTianqiSkillAffix.ENABLED = false  # 词条、巅峰各有专项，这里只测等级归并和上限
	XTianqiSkillPeak.ENABLED = false
	XTianqiAttackLine.LEVEL = false  # 普攻等级（T881）有自己的专项；开着时五条悟的替换普攻不走每级 +3%
	var s0 := _state([2])
	_check("off_everywhere", not XTianqiSkillLevel.on() and not XTianqiSkillLevel.cap_on() and not XTianqiSkillLevel.groups_on())
	_table()
	_same_damage()
	_caps()
	_old_save()
	_stages()
	_subs()
	_specials()
	await _others()
	_restore(s0)
	_switch(false)
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_tianqi_skill_level", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _table() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(XTianqiSkillLevel.PATH))
	var dup := []
	var gone := []
	var moves := 0
	for a in d.actors:
		var seen := {}
		for g in d.actors[a].groups:
			moves += 0 if g.get("only_sub", false) else 1
			if not (g.ids as Array).has(g.root) or str(g.get("type", "")) == "":
				gone.append([a, g.root])
			for p in g.get("parents", []):
				if int(p) != 1 and not (d.actors[a].groups as Array).any(func(x): return x.root == p):
					gone.append([a, g.root, p])
			for id in g.ids:
				if seen.has(int(id)):
					dup.append([a, id])
				seen[int(id)] = true
	_check("table_no_dup", dup.is_empty(), dup)
	_check("table_rows_ok", gone.is_empty(), gone)
	_check("table_size", d.actors.size() == 156 and moves > 600, [d.actors.size(), moves])
	# 改写表里有角色、又不是被动、运行时能涨级的技能都有归属
	# 停用角色没进等级表，先跳过（T896 给胡桃 161 预备了 10070）；从停用名单拿掉后这条会报红，提醒补等级表
	var passive := ["被动", "光环", "心法", "血脉", "领袖", "领袖说明", "进阶", "<null>", ""]
	var lost := []
	for id in XTianqiSkills._skills:
		var sp: Dictionary = XTianqiSkills.spec(id)
		if sp.get("actor") == null or passive.has(str(sp.get("kind", ""))) or bool(sp.get("actor_only", false)) or XSkillMastery.note_max(int(id)) <= 0:
			continue
		if XImportedBalance.DISABLED_ACTORS.has(int(sp.actor)):
			continue
		var who: Dictionary = d.actors.get(str(int(sp.actor)), {})
		if not (who.get("attack", []) as Array).has(float(id)) and not who.get("groups", []).any(func(g): return (g.ids as Array).has(float(id))):
			lost.append(id)
	_check("table_all_owned", lost.is_empty(), lost)
	# 分类（1223a 按小A 复核改；T893 改 12 招）：[角色, 技能号, 类别]
	var wrong := []
	for t in [[131, 5651, "功能"], [131, 5648, "功能"], [107, 5671, "功能"], [107, 5674, "功能"], [102, 5589, "功能"], [71, 2516, "功能"], [44, 3701, "复活"],
			[119, 5613, "功能"], [123, 6034, "功能"], [123, 6035, "功能"],
			[14, 322, "爆发"], [149, 9964, "爆发"], [149, 9965, "爆发"], [149, 9966, "爆发"], [149, 9967, "爆发"], [174, 10271, "爆发"], [176, 10318, "爆发"],
			[33, 5434, "大招"], [168, 10146, "大招"],
			[93, 7117, "常规·单体"], [48, 1211, "常规·多段或随机"],
			[22, 212, "常规·单体"], [33, 675, "常规·全体"], [33, 6921, "常规·单体"], [147, 10487, "大招"], [147, 10488, "大招"],
			[181, 11502, "常规·单体"], [181, 11508, "常规·全体"], [181, 11519, "爆发"], [181, 11503, "功能"], [181, 11509, "功能"], [181, 11520, "爆发"], [181, 11501, "普攻"]]:
		var who := XActor.new()
		who.actor_id = t[0]
		var got := XTianqiSkillLevel.type_of(who, t[1])
		if got != t[2]:
			wrong.append([t, got])
	_check("table_types", wrong.is_empty(), wrong)
	# 渡鸦 10127 起不涨级，不进表；宿傩借来源招的标 source，和运行时同一张
	var raven := (d.actors["167"].groups as Array).filter(func(g): return int(g.root) > XSkillMastery.RAVEN_CAPPED_LAST)
	_check("table_no_raven_zero", raven.is_empty(), raven)
	var src := {}
	for g in d.actors["172"].groups:
		if g.has("source"):
			src[int(g.root)] = int(g.source)
	_check("table_sukuna_source", src.size() == 4 and src.keys().all(func(k): return XSukuna.MASTERY_SOURCE[k] == src[k]), src)


## 每个角色的每个技能号，0～10 级：开着和关着的 masteryDamage 逐点相同（30 层，上限 10）
func _same_damage() -> void:
	var s := _state([2], 30)
	s.set_variable(8, 11)  # 现状过 6 层就是 11 以上；渡鸦、宿傩现在夹它
	XTianqiSkillLevel._load()
	var bad := []
	var n := 0
	for actor in XTianqiSkillLevel._index:
		var a: XActor = s.actor(int(actor))
		if a == null:
			continue
		for id in XTianqiSkillLevel._index[actor]:
			var rec := XDB.rec("Skills", id)
			if rec.is_empty():
				continue
			for lv in [0, 1, 4, 7, 10]:
				a.mastery_levels.clear()
				a.mastery_uses.clear()
				a.mastery_group.clear()
				_raw(a, id, lv)
				_switch(false)
				var x := XSkillMastery.damage(rec, a, 1000.0)
				_switch(true)
				var y := XSkillMastery.damage(rec, a, 1000.0)
				n += 1
				# 几招共用的追加读本招的等级（追加招学在身上才算）、宿傩读来源招：不比
				if x != y and (XTianqiSkillLevel.row(a, XTianqiSkillLevel.root(a, id)).get("parents", []) as Array).is_empty():
					bad.append([actor, id, lv, x, y])
	_check("damage_same_within_10", bad.is_empty() and n > 4500, [n, bad.slice(0, 5)])


func _caps() -> void:
	_switch(true)
	var bad := []
	for diff in [1, 2, 3, 4, 5]:
		var s := _state([2], 1, diff)
		var a: XActor = s.actor(2)
		for f in FLOORS:
			s.set_variable(20, f)
			for v13 in [0, 1]:
				for v8 in [0, 8, 11]:
					s.set_variable(13, v13)
					s.set_variable(8, v8)
					if XSkillMastery.max_level(102, a) != FLOORS[f] or XSkillMastery.max_level(102) != FLOORS[f]:
						bad.append([diff, f, v13, v8, XSkillMastery.max_level(102, a)])
	_check("cap_by_floor", bad.is_empty(), bad.slice(0, 5))
	# 变量 13＝1、变量 8＝8 的档，到 30 层能练到 10 级，停在 10
	var s := _state([2], 30)
	s.set_variable(13, 1)
	s.set_variable(8, 8)
	var a: XActor = s.actor(2)
	_use(a, 102, 200)
	_check("reach_10_at_30", XSkillMastery.level(a, 102) == 10 and XSkillMastery.is_maxed(a, 102), XSkillMastery.level(a, 102))
	s = _state([2], 1)
	a = s.actor(2)
	_use(a, 102, 200)
	_check("stop_4_at_1", XSkillMastery.level(a, 102) == 4, XSkillMastery.level(a, 102))
	s.set_variable(20, 6)
	_use(a, 102, 6)
	_check("rise_5_at_6", XSkillMastery.level(a, 102) == 5, XSkillMastery.level(a, 102))
	_check("guard_stays_0", XSkillMastery.max_level(2, a) == 0)


func _old_save() -> void:
	_switch(false)
	var s := _state([2], 10)
	_raw(s.actor(2), 102, 8, 3.0)
	_raw(s.actor(2), 504, 7)
	var dmg := XSkillMastery.damage(XDB.rec("Skills", 102), s.actor(2), 1000.0)
	var back: XState = kit.roundtrip()
	_check("off_no_new_key", not back.to_dict().actors["2"].has("masteryGroups"))
	_switch(true)
	var a: XActor = back.actor(2)
	_check("old_not_lowered", XSkillMastery.level(a, 102) == 8 and XSkillMastery.uses(a, 102) == 3.0 and XSkillMastery.damage(XDB.rec("Skills", 102), a, 1000.0) == dmg, XSkillMastery.level(a, 102))
	_use(a, 102, 20)
	_check("old_no_gain_over_cap", XSkillMastery.level(a, 102) == 8)
	XSkillMastery.gain_level(a, 102, 1)
	XSkillMastery.set_level(a, 504, 7)
	_check("old_gain_set_keep", XSkillMastery.level(a, 102) == 8 and XSkillMastery.level(a, 504) == 7, [XSkillMastery.level(a, 102), XSkillMastery.level(a, 504)])
	back = kit.roundtrip()
	a = back.actor(2)
	_check("old_resave_same", XSkillMastery.level(a, 102) == 8 and XSkillMastery.level(a, 504) == 7 and back.to_dict().actors["2"].has("masteryGroups"))
	XTianqiSkillLevel.from_save(back.actor(2), {"102": [8, 3.0], "504": ["x", {}], "y": [1, 1], "161": 5})
	_check("bad_save_skipped", back.actor(2).mastery_group.keys() == [102])
	XTianqiSkillLevel.from_save(back.actor(2), {"102": [8, 0.0]})
	back.set_variable(20, 26)
	_use(a, 102, 6)
	_check("old_resume_at_26", XSkillMastery.level(a, 102) == 9, XSkillMastery.level(a, 102))


func _stages() -> void:
	_switch(true)
	var s := _state([2, 24, 71], 30)
	var a: XActor = s.actor(2)
	_raw(a, 504, 6, 2.0)
	a.forget_skill(504)
	a.learn_skill(4755)
	_check("stage_keeps", XSkillMastery.level(a, 4755) == 6 and XSkillMastery.uses(a, 4755) == 2.0)
	_use(a, 4755, 4)
	_check("stage_shared_gain", XSkillMastery.level(a, 4755) == 7 and XSkillMastery.level(a, 504) == 7 and a.mastery_levels[504] == 6)
	_check("stage_other_move", XSkillMastery.level(a, 102) == 0)
	# 名字不同的换招、五行换系
	_raw(s.actor(24), 223, 5)
	_check("rename_keeps", XSkillMastery.level(s.actor(24), 5088) == 5)
	_raw(s.actor(71), 2511, 5)
	_check("element_keeps", XSkillMastery.level(s.actor(71), 2514) == 5 and XSkillMastery.level(s.actor(71), 2518) == 0)
	# 普攻：换成别的普攻等级还在；别人的招不受影响
	_raw(a, 1, 4)
	_use(a, 308, 6)
	_check("attack_shared", XSkillMastery.level(a, 1) == 5 and XSkillMastery.level(a, 12) == 5 and XSkillMastery.level(s.actor(24), 1) == 0)
	# 装备预览、战力用的副本带着
	_check("clone_carries", XSkillMastery.level(XEquipment.clone(a), 4755) == 7)


func _subs() -> void:
	_switch(true)
	var s := _state([3, 23], 30)
	var a: XActor = s.actor(3)  # 大灌篮！506 追加 球来~！4370
	_raw(a, 506, 6)
	a.skill_ids.erase(4370)
	_check("sub_internal_0", XSkillMastery.level(a, 4370) == 0)
	a.skill_ids.append(4370)
	_check("sub_learned_shares", XSkillMastery.level(a, 4370) == 6)
	var b: XActor = s.actor(23)  # 天罡五雷 533 三招共用
	if not b.skill_ids.has(533):
		b.skill_ids.append(533)
	_raw(b, 217, 3)
	_raw(b, 218, 5)
	_check("sub_parents_max", XSkillMastery.level(b, 533) == 5)
	_use(b, 533, 12)
	_check("sub_parents_no_gain", XSkillMastery.level(b, 533) == 5 and XSkillMastery.level(b, 218) == 5)


func _specials() -> void:
	_switch(true)
	var s := _state([167, 172, 171, 173], 10)
	s.set_variable(8, 3)
	s.set_variable(13, 1)
	# 渡鸦：旧档 8 级不压；没练过的练到上限 5；第 6 招起不涨
	var r: XActor = s.actor(167)
	_raw(r, 10122, 8)
	_check("raven_not_lowered", XSkillMastery.effective(r, 10122) == 8 and XSkillMastery.actual(r, 10122, true) == 8)
	_use(r, 10123, 200)
	_check("raven_cap", XSkillMastery.effective(r, 10123) == 5, XSkillMastery.effective(r, 10123))
	_check("raven_rest_0", XSkillMastery.max_level(10127, r) == 0 and XSkillMastery.max_level(10139, r) == 0)
	# 宿傩：派生招读来源招，不夹变量 8
	var u: XActor = s.actor(172)
	_raw(u, 10229, 8)
	_raw(u, 10232, 5)
	_check("sukuna_source", [10229, 10234, 10236, 10238].all(func(i): return XSkillMastery.effective(u, i) == 8) and XSkillMastery.effective(u, 10233) == 5)
	_check("sukuna_attack_apart", XTianqiSkillLevel.root(u, 1) == 1 and XTianqiSkillLevel.root(u, 10238) == 10238 and XSkillMastery.effective(u, 10231) == 0)
	# 甚尔：各咒具各练各的，普攻读当前咒具；说明卡和等级一致
	var t: XActor = s.actor(171)
	_raw(t, 10216, 3, 2.0)
	_raw(t, 10217, 4)
	_check("toji_each_tool", XSkillMastery.level(t, 10216) == 3 and XSkillMastery.level(t, 10217) == 4 and XSkillMastery.level(t, 10219) == 0)
	_check("toji_attack_reads_tool", t.skillMasteryLevel(t.attack_skill_id()) == XSkillMastery.level(t, t.attack_skill_id()) and XToji.MAIN.has(t.attack_skill_id()))
	_use(t, 10216, 4)
	_check("toji_gain", XSkillMastery.level(t, 10216) == 4 and XSkillMastery.level(t, 10217) == 4)
	# 饿狼：进阶继承、追击借主拳
	var g: XActor = s.actor(173)
	_raw(g, 10250, 8, 3.0)
	_check("garou_main_shared", XSkillMastery.level(g, 10251) == 8 and XSkillMastery.uses(g, 10251) == 3.0 and XSkillMastery.level(g, 10259) == 8)
	XGarou.mastery_source = 10251
	_check("garou_borrow", XSkillMastery.effective(g, 10258) == 8, XSkillMastery.effective(g, 10258))
	XGarou.mastery_source = 0
	XTianqiSkillLevel.GROUPS = false
	XSkillMastery.set_level(g, 10251, 8, true)
	_check("garou_inherit_without_groups", XSkillMastery.level(g, 10251) == 8, XSkillMastery.level(g, 10251))
	XTianqiSkillLevel.GROUPS = true
	# 小猫剑圣、斯盖
	s = _state([178, 12], 10)
	s.set_variable(8, 3)
	var c: XActor = s.actor(178)
	if not c.skill_ids.has(10437):
		c.learn_skill(10437)
	_raw(c, 10437, 8)
	_check("cat_not_lowered", XCat.mastery(c) == 8, XCat.mastery(c))
	var k: XActor = s.actor(12)
	_raw(k, 318, 8, 2.0)
	k.learn_skill(2839)
	_check("sigai_carry", XSkillMastery.level(k, 2839) == 8 and XSkillMastery.uses(k, 2839) == 2.0)
	XTianqiSkillLevel.GROUPS = false
	XTianqiOldSkills._carry_mastery(k)
	_check("sigai_carry_without_groups", XSkillMastery.level(k, 2839) == 8, XSkillMastery.level(k, 2839))
	XTianqiSkillLevel.GROUPS = true


func _others() -> void:
	_switch(true)
	var s := _state([2], 10)
	var a: XActor = s.actor(2)
	var sig := XPower._signature(a)
	s.set_variable(8, 12)
	_check("power_sig_no_var8", XPower._signature(a) == sig)
	s.set_variable(20, 11)
	_check("power_sig_floor", XPower._signature(a) != sig)
	_switch(false)
	sig = XPower._signature(a)
	s.set_variable(8, 13)
	_check("power_sig_off_var8", XPower._signature(a) != sig)
	_switch(true)
	_raw(a, 504, 8)
	s.set_variable(8, 3)
	s.set_variable(13, 1)
	_check("test_mode_cap", XTestMode.mastery_cap(a, 102) == 6 and XTestMode.mastery_cap(a, 504) == 8)
	# 进塔那扇门：6 层那一段，开着不写变量 8 也不弹，关着照旧
	for v in [true, false]:
		_switch(v)
		s = _state([2], 6)
		s.set_variable(8, 8)
		for sw in [2500, 2494, 2489]:
			s.set_switch(sw, sw == 2500)
		var h: Host = await _door(1)
		var told := h.toasts.filter(func(t): return str(t).contains("技能等级上限"))
		_check("door_" + ("on" if v else "off"), s.variable(8) == (8 if v else 11) and told.size() == (0 if v else 1), [s.variable(8), h.toasts])
		h.queue_free()
	# 敌人照旧：不吃层数上限
	_switch(true)
	var lg := XBattleLogic.new()
	s = _state([2], 1)
	lg.setup(2, s)
	var e = lg.enemies[0]
	for i in 200:
		XSkillMastery.record(e, XDB.rec("Skills", 102))
		XSkillMastery.all_actions_end(e)
	_check("enemy_as_before", XSkillMastery.level(e, 102) == 10 and e.mastery_group.is_empty(), XSkillMastery.level(e, 102))
	# 西游档：总开关开着也照旧
	var x := XState.new_game_blank(false)
	XState._become_current(x)
	x.set_variable(8, 11)
	x.set_variable(13, 1)
	x.set_variable(20, 1)
	var y: XActor = x.actor(2)
	_use(y, 102, 200)
	_check("xiyou_as_before", not XTianqiSkillLevel.on() and XSkillMastery.level(y, 102) == 11 and y.mastery_group.is_empty() and y.mastery_levels[102] == 11, XSkillMastery.level(y, 102))


## 大厅 Map004 EV036 的某一页里的条件、改变量、脚本，按原顺序跑
func _door(page: int) -> Host:
	var list := []
	for e in XDB.map(4).events:
		if e is Dictionary and int(e.get("id", 0)) == 36:
			list = e.pages[page - 1].list.filter(func(c): return [0, 111, 411, 412, 122, 355, 655].has(int(c.code))).duplicate(true)
	var h := Host.new()
	add_child(h)
	await MVInterpreter.new(h, 4, 36, list).run()
	return h


## 关掉开关：旧记录一个字没动
func _restore(_s: XState) -> void:
	_switch(true)
	var s := _state([2], 30)
	var a: XActor = s.actor(2)
	_raw(a, 504, 6, 2.0)
	var before := [a.mastery_levels.duplicate(), a.mastery_uses.duplicate()]
	_use(a, 504, 30)
	_use(a, 4755, 3)
	_check("on_grew", XSkillMastery.level(a, 504) > 6)
	_switch(false)
	_check("off_restores", XSkillMastery.level(a, 504) == 6 and XSkillMastery.uses(a, 504) == 2.0 and XSkillMastery.level(a, 4755) == 0 and [a.mastery_levels, a.mastery_uses] == before)
