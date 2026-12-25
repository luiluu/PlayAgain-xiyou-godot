extends Node
## T648 芙空 K2 红光路（35 级觉醒）专项：
## 1) 路线存档字段 flags.tianqi.fukong.route（T647 核 P3④：不再用对象 meta）：默认 base、存读档保留、老档缺分区当 base、西游档不落盘；
## 2) 5 主动 6 被动按卡落地：滑翔斩（龙气+1、滞空）、俯冲（要滞空、主目标＋波及、滞空结束、超音速引擎预约最先出手）、
##    过载吸气（扣 15% 当前生命、补满龙气、护盾、下一招伤害招 +80% 只给主动招）、龙闪（龙气≥1、无视护盾、消耗全部龙气）、
##    奥义（龙气·三、焦土在敌方行动前掉血、放完滞空）；红光活性、制空权支配（不被反击、受全体招 −30%）、
##    超音速引擎（无视防御按速度差、合计封顶 50%）；
## 3) 结算顺序：余震看出招那一刻的活性、先余震后扣龙气、每回合 1 次；致命一击先不灭红光留 1 点再危机暴走；
##    35～54 级没有不灭红光直接倒下；危机暴走的龙闪按 3 层、不耗龙气、不进冷却、不吃过载；
## 4) 西游档零改动：XTianqi 不在时红光路技能、状态都不出表，路线恒 base。

const R := preload("res://modes/xiyou/core/tianqi_fukong_red.gd")

var passed := 0
var total := 0


func _ready() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", name, " ", JSON.stringify(detail))


func _new_tianqi_state() -> XState:
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var s := XTianqi.start_new_game(3, "lianyu", [w[0], w[1], w[2]])
	XTianqi.take_pending()
	XState.current = s
	return s


func _make_logic(s: XState, actor_ids: Array, troop_id := 2) -> XBattleLogic:
	XState.current = s
	s.party.clear()
	s.battle_slots.clear()
	for id in actor_ids:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	var logic := XBattleLogic.new()
	logic.elite_roll = 100.0
	logic.setup(troop_id, s)
	return logic


func _make_tanky(logic: XBattleLogic) -> void:
	for e in logic.enemies:
		e.add_param(0, 9999999.0)
		e.param_refresh()
		e.hp = e.mhp


func _set_enemy_param(e: XEnemy, idx: int, target: float) -> void:
	e.added_params.erase(idx)
	e.param_mark_dirty()
	e.param_refresh()
	var base_v := e.param(idx)
	e.add_param(idx, 100.0)
	e.param_refresh()
	var slope := maxf(0.01, (e.param(idx) - base_v) / 100.0)
	e.added_params.erase(idx)
	e.param_mark_dirty()
	e.param_refresh()
	e.add_param(idx, (target - base_v) / slope)
	e.param_refresh()


## 红光路芙空上场（level 级）；troop 找敌人 ≥2 的
func _red_battle(s: XState, level: int, multi := false) -> XBattleLogic:
	var fk := s.actor(181)
	fk.change_level(level)
	XTianqiFukong.set_fukong_route(fk, "red")
	var troop := 2
	if multi:
		troop = _multi_troop(s)
	var logic := _make_logic(s, [181], troop)
	_make_tanky(logic)
	var a := _fk(logic)
	if a.state_ids.has(1):
		logic._state_remove(a, 1)  # 上一场倒下的同一个角色对象
	a.hp = a.mhp  # 满血开场，免得危机暴走提前触发
	logic.turn = 1
	logic._acted = {}
	logic.current_order = []
	return logic


static var _multi_cache := 0


func _multi_troop(s: XState) -> int:
	if _multi_cache > 0:
		return _multi_cache
	for tid in range(2, 200):
		var l := XBattleLogic.new()
		l.elite_roll = 100.0
		l.setup(tid, s)
		var n: int = l.enemies.size()
		l.end_battle()
		if n >= 3:
			_multi_cache = tid
			return tid
	return 2


func _fk(logic: XBattleLogic) -> XActor:
	return logic.actors[0]


func _has_text(logs: Array, t: String) -> bool:
	return logs.any(func(l): return l is Dictionary and str(l.get("text", "")).contains(t))


func _run() -> void:
	XTianqiFukong.test_free_route = true  # T920 选路锁死后，测试反复切路线的口子
	XMessageBox.auto = true
	XTianqiFukongRelic.ENABLED = false  # T918：本场量技能本身，不戴专属法宝（法宝联动在 xiyou_tianqi_fukong_relic）
	XTianqiFukong.ENABLED = true
	XTianqiFukong.clear_cache()
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}

	_test_route_save_field()
	_test_db_records()
	_test_glide_and_dive()
	_test_overload()
	_test_flash_and_aftershock_order()
	_test_ult_scorch_free_ult()
	_test_air_dominance_and_engine()
	_test_crisis_and_immortal_order()
	_test_xiyou_guard()

	XTianqiPlaceholders.unlock_override = {}
	XTianqiFukongRelic.ENABLED = true
	XTianqiFukong.ENABLED = true
	XState.current = null
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)


# ---- 1. 路线存档字段 ----

func _test_route_save_field() -> void:
	var s := _new_tianqi_state()
	XTianqi._joining = true
	s.add_actor(181)
	XTianqi._joining = false
	var fk := s.actor(181)
	fk.change_level(40)
	check("route_default_base", XTianqiFukong.route_of(s) == "base" and XTianqiFukong.form_of(fk) == "fukong_base", XTianqiFukong.route_of(s))
	XTianqiFukong.set_fukong_route(fk, "red")
	var sec = XTianqiSave.peek(s, "fukong")
	check("route_in_save_section", sec is Dictionary and str(sec.get("route", "")) == "red" and not fk.has_meta("tq_fukong_route"), sec)
	check("route_red_form", XTianqiFukong.form_of(fk) == "fukong_red" and fk.attack_skill_id() == XTianqiFukong.FK_RED_GLIDE)
	fk.change_level(34)
	check("route_red_below35_is_base", XTianqiFukong.form_of(fk) == "fukong_base")
	fk.change_level(40)
	# 存读档保留
	var d = JSON.parse_string(JSON.stringify(s.to_dict()))
	var s2 := XState.from_dict(d)
	XState.current = s2
	check("route_survives_reload", XTianqiFukong.route_of(s2) == "red" and XTianqiFukong.form_of(s2.actor(181)) == "fukong_red", XTianqiFukong.route_of(s2))
	# 老档没有这个分区：读档当 base，不报错
	var old = JSON.parse_string(JSON.stringify(s.to_dict()))
	var tq = old.get("flags", {}).get("tianqi", {})
	if tq is Dictionary:
		tq.erase("fukong")
	var s3 := XState.from_dict(old)
	XState.current = s3
	check("route_old_save_base", XTianqiFukong.route_of(s3) == "base" and XTianqiFukong.form_of(s3.actor(181)) == "fukong_base", XTianqiFukong.route_of(s3))
	# 非法值归 base
	XTianqiSave.section(s3, "fukong")["route"] = "xxx"
	check("route_bad_value_base", XTianqiFukong.route_of(s3) == "base")
	XState.current = s


# ---- 2. 数据库视图 ----

func _test_db_records() -> void:
	_new_tianqi_state()
	var ok_states := true
	for sid in R.STATE_IDS:
		var st := XDB.rec("States", sid)
		ok_states = ok_states and int(st.get("id", 0)) == sid and str(st.get("name", "")) != ""
	check("red_states_records", ok_states)
	var ok_hidden := true
	for kid in R.HIDDEN_SKILLS:
		var sk := XDB.rec("Skills", kid)
		ok_hidden = ok_hidden and int(sk.get("id", 0)) == kid and str(sk.get("note", "")).contains("<Hide in Battle>")
	check("red_hidden_skills_records", ok_hidden)
	var act := XDB.rec("States", R.ST_RED_ACTIVE)
	var resist := (act.get("traits", []) as Array).filter(func(t): return int(t.code) == XBattler.TRAIT_STATE_RESIST).size()
	var resists_holy := (act.get("traits", []) as Array).any(func(t): return int(t.code) == XBattler.TRAIT_STATE_RESIST and int(t.dataId) == XTianqiElementEffects.ST_HOLY)
	check("red_active_resists_element_states", resist == XTianqiElementEffects.STATE_IDS.size() - 1 and not resists_holy, [resist, resists_holy])
	check("red_state_cached", XTianqiFukong._state_cache.has(R.ST_RED_ACTIVE))
	check("scorch_tick_certain_hit", int(XDB.rec("Skills", R.SK_SCORCH_TICK).get("hitType", -1)) == 0)
	check("red_numbers_settled_t662", str(R.NUMBERS_T662.status) == "T662已定值"
			and int(XDB.rec("Skills", R.DIVE).get("repeats", 0)) == R.DIVE_HITS
			and int(XDB.rec("Skills", R.ULT).get("repeats", 0)) == R.ULT_HITS)


# ---- 3. 滑翔斩、俯冲 ----

func _test_glide_and_dive() -> void:
	var s := _new_tianqi_state()
	var logic := _red_battle(s, 50, true)
	var fk := _fk(logic)
	var glide := XDB.rec("Skills", R.GLIDE)
	var dive := XDB.rec("Skills", R.DIVE)
	check("dive_needs_airborne", not XTianqiFukong.meets(fk, dive))
	var hp0 := logic.enemies.map(func(e): return float(e.hp))
	logic.act(fk, glide, logic.enemies[0])
	var all_hit := true
	for i in logic.enemies.size():
		all_hit = all_hit and float(logic.enemies[i].hp) < float(hp0[i])
	check("glide_hits_all", all_hit, logic.enemies.size())
	check("glide_qi_and_airborne", XTianqiFukong.qi(fk) == 1 and R.is_airborne(fk), [XTianqiFukong.qi(fk), R.is_airborne(fk)])
	check("dive_ok_airborne", XTianqiFukong.meets(fk, dive))
	logic.turn = 2
	var hp1 := logic.enemies.map(func(e): return float(e.hp))
	var logs := logic.act(fk, dive, logic.enemies[0])
	var others_hit := logic.enemies.size() >= 2
	for i in range(1, logic.enemies.size()):
		others_hit = others_hit and float(logic.enemies[i].hp) < float(hp1[i])
	check("dive_main_and_splash", float(logic.enemies[0].hp) < float(hp1[0]) and others_hit, logic.enemies.size())
	check("dive_ends_airborne", not R.is_airborne(fk))
	check("dive_engine_next_first", logic.has_meta(XTianqiFukong.META_NEXT_FIRST), logs.size())
	logic.end_battle()


# ---- 4. 过载吸气 ----

func _test_overload() -> void:
	var s := _new_tianqi_state()
	var logic := _red_battle(s, 40)
	var fk := _fk(logic)
	fk.hp = fk.mhp
	var hp0 := float(fk.hp)
	logic.act(fk, XDB.rec("Skills", R.OVERLOAD), fk)
	check("overload_cost_qi_shield_state", is_equal_approx(float(fk.hp), hp0 - floorf(hp0 * R.OVERLOAD_HP_COST))
			and XTianqiFukong.qi(fk) == 3 and float(fk.shield) >= floorf(float(fk.mhp) * R.OVERLOAD_SHIELD) - 0.5
			and fk.state_ids.has(R.ST_OVERLOAD), [fk.hp, hp0, XTianqiFukong.qi(fk), fk.shield])
	# 下一招主动伤害招吃 +80%，吃完状态没了
	var e = logic.enemies[0]
	R.begin(logic, fk, R.GLIDE)
	var ops := R.damage_ops(XDB.rec("Skills", R.GLIDE), fk, e)
	check("overload_bonus_on_next_damage", ops.any(func(o): return o.field == "finalMultiplier" and is_equal_approx(float(o.value), 1.0 + R.OVERLOAD_BONUS))
			and not fk.state_ids.has(R.ST_OVERLOAD), ops)
	# 派生出手（余震等）不吃
	R._depth = 1
	var ops2 := R.damage_ops(XDB.rec("Skills", R.GLIDE), fk, e)
	R._depth = 0
	check("overload_not_on_derived", not ops2.any(func(o): return o.field == "finalMultiplier"), ops2)
	# 生命 1 点放过载不会扣死
	R._d(fk).ctx = {}
	fk.hp = 1.0
	fk.cooldowns.erase(R.OVERLOAD)
	logic.turn = 5
	logic.act(fk, XDB.rec("Skills", R.OVERLOAD), fk)
	check("overload_keeps_1hp", fk.is_alive() and float(fk.hp) >= 1.0, fk.hp)
	logic.end_battle()


# ---- 5. 龙闪、余震顺序 ----

func _test_flash_and_aftershock_order() -> void:
	var s := _new_tianqi_state()
	var logic := _red_battle(s, 40)
	var fk := _fk(logic)
	var flash := XDB.rec("Skills", R.FLASH)
	XTianqiFukong.set_qi(logic, fk, 0)
	check("flash_needs_qi", not XTianqiFukong.meets(fk, flash))
	# 龙气 3 → 红光活性；放龙闪：出招那一刻在活性 → 余震照出；最后才扣龙气
	XTianqiFukong.set_qi(logic, fk, 3)
	check("red_active_on_full_qi", fk.state_ids.has(R.ST_RED_ACTIVE) and not fk.state_ids.has(XTianqiFukong.ST_QI_ACTIVE))
	var e = logic.enemies[0]
	# 无视护盾：龙气 2（不在活性、不出余震）放龙闪，护盾一点不少、生命照扣
	XTianqiFukong.set_qi(logic, fk, 2)
	e.shield = 999999999.0
	var hp0 := float(e.hp)
	logic.act(fk, flash, e)
	check("flash_ignores_shield", float(e.hp) < hp0 and float(e.shield) >= 999999999.0 - 0.5 and XTianqiFukong.qi(fk) == 0, [hp0, e.hp, e.shield])
	e.shield = 0.0
	fk.cooldowns.erase(R.FLASH)
	logic.turn = 2
	XTianqiFukong.set_qi(logic, fk, 3)
	var logs := logic.act(fk, flash, e)
	check("flash_aftershock_then_qi0", _has_text(logs, "龙气余震") and XTianqiFukong.qi(fk) == 0 and not fk.state_ids.has(R.ST_RED_ACTIVE), [XTianqiFukong.qi(fk)])
	check("flash_cooldown_3", int(fk.cooldowns.get(R.FLASH, 0)) >= 3, fk.cooldowns)
	# 同回合再满气放滑翔斩：余震每回合 1 次
	XTianqiFukong.set_qi(logic, fk, 3)
	var logs2 := logic.act(fk, XDB.rec("Skills", R.GLIDE), e)
	check("aftershock_once_per_turn", not _has_text(logs2, "龙气余震"))
	# 下回合不在活性（龙气 1）放滑翔斩：没有余震
	logic.turn = 3
	XTianqiFukong.set_qi(logic, fk, 1)
	var logs3 := logic.act(fk, XDB.rec("Skills", R.GLIDE), e)
	check("no_aftershock_without_active", not _has_text(logs3, "龙气余震") and XTianqiFukong.qi(fk) == 2)
	# 防御无视：龙闪 25%＋引擎，合计 ≤50%
	var ops := R.damage_ops(flash, fk, e)
	var ignore := 0.0
	for o in ops:
		if o.field == "physicalDefenseRate":
			ignore = 1.0 - float(o.value)
	check("flash_ignore_def_range", ignore >= R.FLASH_IGNORE_DEF - 1e-6 and ignore <= R.IGNORE_DEF_CAP + 1e-6, ignore)
	logic.end_battle()


# ---- 6. 奥义、焦土、彗星待发 ----

func _test_ult_scorch_free_ult() -> void:
	var s := _new_tianqi_state()
	var logic := _red_battle(s, 50)
	var fk := _fk(logic)
	var ult := XDB.rec("Skills", R.ULT)
	XTianqiFukong.set_qi(logic, fk, 2)
	check("ult_needs_qi3", not XTianqiFukong.meets(fk, ult))
	XTianqiFukong.set_qi(logic, fk, 3)
	var e = logic.enemies[0]
	logic.act(fk, ult, e)
	check("ult_qi0_airborne_scorch", XTianqiFukong.qi(fk) == 0 and R.is_airborne(fk) and e.state_ids.has(R.ST_SCORCH)
			and int(fk.cooldowns.get(R.ULT, 0)) >= 5, [XTianqiFukong.qi(fk), fk.cooldowns])
	# 敌方行动前掉血
	var hp0 := float(e.hp)
	var logs := XTianqiFukong.before_action(logic, e)
	check("scorch_ticks_before_enemy_action", float(e.hp) < hp0 and _has_text(logs, "龙气焦土"), [hp0, e.hp])
	# 我方不受焦土入口影响
	check("scorch_not_on_actor", XTianqiFukong.before_action(logic, fk).is_empty())
	# 彗星待发：没龙气也能放
	XTianqiFukong.set_qi(logic, fk, 0)
	logic._state_add(fk, R.ST_FREE_ULT)
	check("free_ult_meets_without_qi", XTianqiFukong.meets(fk, ult))
	# 走完整 act：被控跳过行动的敌人不吃焦土（小A 核 P2-2）
	var stun := 0
	for i in range(2, XDB.table("States").size()):
		var st = XDB.table("States")[i]
		if st is Dictionary and int(st.get("restriction", 0)) == 4 and str(st.get("name", "")) != "":
			stun = i
			break
	var atk := XDB.rec("Skills", 1)
	logic._state_add(e, stun)
	var hp1 := float(e.hp)
	var logs_stun := logic.act(e, atk, fk)
	check("scorch_skipped_when_controlled", stun > 0 and is_equal_approx(float(e.hp), hp1) and not _has_text(logs_stun, "龙气焦土"), [stun, hp1, e.hp])
	logic._state_remove(e, stun)
	# 焦土烧死：不提前返回，走完行动收尾（_acted 计数照记、敌人没出手）
	e.hp = 1.0
	var fk_hp := float(fk.hp)
	var acted0 := int(logic._acted.get(e, 0))
	var logs_kill := logic.act(e, atk, fk)
	check("scorch_kill_runs_act_tail", e.is_dead() and _has_text(logs_kill, "龙气焦土") and int(logic._acted.get(e, 0)) == acted0 + 1
			and is_equal_approx(float(fk.hp), fk_hp), [e.hp, logic._acted.get(e, 0), acted0, fk.hp, fk_hp])
	# restore_shield：目标已倒下不放回
	var saved := {"native": 500.0, "rows": null}
	R.restore_shield(e, saved)
	check("restore_shield_skips_dead", float(e.shield) == 0.0, e.shield)
	logic.end_battle()
	check("battle_end_clears_red_temp", R._t.is_empty() and R._scorch.is_empty())


# ---- 7. 制空权支配、超音速引擎 ----

func _test_air_dominance_and_engine() -> void:
	var s := _new_tianqi_state()
	var logic := _red_battle(s, 50)
	var fk := _fk(logic)
	var e: XEnemy = logic.enemies[0]
	R.enter_airborne(logic, fk)
	check("airborne_uncounterable", XTianqiFukong.uncounterable(fk))
	var aoe := {"id": 1, "scope": 2, "damage": {"type": 1}}
	var single := {"id": 1, "scope": 1, "damage": {"type": 1}}
	var ops_aoe := R.damage_ops(aoe, e, fk)
	var ops_single := R.damage_ops(single, e, fk)
	check("airborne_aoe_taken_minus30", ops_aoe.any(func(o): return o.field == "incomingMultiplier" and is_equal_approx(float(o.value), 0.7))
			and not ops_single.any(func(o): return o.field == "incomingMultiplier"), [ops_aoe, ops_single])
	var ops_self := R.damage_ops(XDB.rec("Skills", R.GLIDE), fk, e)
	check("airborne_crit_dmg", ops_self.any(func(o): return o.field == "criticalAdd" and float(o.value) >= R.AIR_CRIT_DMG - 1e-6), ops_self)
	# 引擎：速度高 25% → 无视 10%；高很多 → 封顶 25%；俯冲 30%＋引擎 25% → 合计封顶 50%
	_set_enemy_param(e, 6, float(fk.agi) / 1.25)
	var ig := R.engine_ignore(fk, e)
	check("engine_ignore_steps", ig >= 0.10 - 1e-6 and ig <= 0.10 + 0.05 + 1e-6, [ig, fk.agi, e.agi])
	_set_enemy_param(e, 6, maxf(1.0, float(fk.agi) / 5.0))
	check("engine_ignore_max25", is_equal_approx(R.engine_ignore(fk, e), R.ENGINE_MAX), R.engine_ignore(fk, e))
	var ops_dive := R.damage_ops(XDB.rec("Skills", R.DIVE), fk, e)
	var mul := 1.0
	for o in ops_dive:
		if o.field == "physicalDefenseRate":
			mul = float(o.value)
	check("ignore_def_cap_50", is_equal_approx(mul, 1.0 - R.IGNORE_DEF_CAP), mul)
	# 被控制：行动收尾时滞空结束
	var stun := 0
	for i in range(2, XDB.table("States").size()):
		var st = XDB.table("States")[i]
		if st is Dictionary and int(st.get("restriction", 0)) == 4 and str(st.get("name", "")) != "":
			stun = i
			break
	if stun > 0:
		logic._state_add(fk, stun)
		XTianqiFukong.flush_counters(logic)
		check("airborne_ends_when_controlled", not R.is_airborne(fk), [stun, fk.state_ids])
	else:
		check("airborne_ends_when_controlled", false, "no stun state")
	logic.end_battle()


# ---- 8. 致命一击：不灭红光先、危机暴走后；35～54 级没有不灭红光 ----

func _test_crisis_and_immortal_order() -> void:
	var s := _new_tianqi_state()
	var atk := XDB.rec("Skills", 1)

	# 非致命打到半血以下：危机暴走按 3 层放龙闪，不耗龙气、不耗魔法、不进冷却、不吃过载
	var logic := _red_battle(s, 40)
	var fk := _fk(logic)
	var e: XEnemy = logic.enemies[0]
	fk.hp = fk.mhp
	fk.mp = fk.mmp
	var mp0 := float(fk.mp)
	XTianqiFukong.set_qi(logic, fk, 0)
	logic._state_add(fk, R.ST_OVERLOAD)
	fk.hp = floorf(float(fk.mhp) * 0.4)
	var ehp := float(e.hp)
	var logs := XTianqiFukong.flush_counters(logic)
	check("crisis_fires", _has_text(logs, "红光暴走") and float(e.hp) < ehp and R.crisis_used(fk), [ehp, e.hp])
	check("crisis_flash_keeps_qi_no_cd_no_mp", XTianqiFukong.qi(fk) == 3 and not fk.cooldowns.has(R.FLASH) and is_equal_approx(float(fk.mp), mp0), [XTianqiFukong.qi(fk), fk.cooldowns, fk.mp, mp0])
	check("crisis_flash_keeps_overload", fk.state_ids.has(R.ST_OVERLOAD))
	var logs2 := XTianqiFukong.flush_counters(logic)
	check("crisis_once_per_battle", not _has_text(logs2, "红光暴走"))
	logic.end_battle()

	# 40 级（没有不灭红光）一击从满血致命：直接倒下，危机暴走不救
	var logic2 := _red_battle(s, 40)
	var fk2 := _fk(logic2)
	var e2: XEnemy = logic2.enemies[0]
	_set_enemy_param(e2, 2, 500000.0)
	fk2.hp = fk2.mhp
	XTianqiFukong.set_qi(logic2, fk2, 2)
	logic2.act(e2, atk, fk2)
	check("lv40_lethal_dies", fk2.is_dead(), [fk2.hp])
	logic2.end_battle()

	# 55 级：一击从满血致命 → 不灭红光留 1 点（清龙气、滞空、彗星待发、清奥义冷却）→ 再判危机暴走（龙气补满放龙闪）
	var logic3 := _red_battle(s, 55)
	var fk3 := _fk(logic3)
	var e3: XEnemy = logic3.enemies[0]
	_set_enemy_param(e3, 2, 500000.0)
	fk3.hp = fk3.mhp
	fk3.cooldowns[R.ULT] = 4
	XTianqiFukong.set_qi(logic3, fk3, 2)
	var logs3 := logic3.act(e3, atk, fk3)
	var immortal_i := -1
	var crisis_i := -1
	for i in logs3.size():
		var t := str(logs3[i].get("text", "")) if logs3[i] is Dictionary else ""
		if immortal_i < 0 and t.contains("不灭红光"):
			immortal_i = i
		if crisis_i < 0 and t.contains("红光暴走"):
			crisis_i = i
	check("lv55_immortal_1hp", fk3.is_alive() and is_equal_approx(float(fk3.hp), 1.0) and R.immortal_used(fk3), [fk3.hp])
	check("lv55_immortal_then_crisis", immortal_i >= 0 and crisis_i > immortal_i, [immortal_i, crisis_i, logs3.map(func(l): return str(l.get("text", l.get("type", ""))) if l is Dictionary else "")])
	check("lv55_free_ult_airborne_cd_cleared", fk3.state_ids.has(R.ST_FREE_ULT) and R.is_airborne(fk3) and not fk3.cooldowns.has(R.ULT), fk3.cooldowns)
	check("lv55_crisis_refills_qi", XTianqiFukong.qi(fk3) == 3)
	# 同场第二次致命：倒下
	fk3.hp = fk3.mhp
	logic3.act(e3, atk, fk3)
	check("immortal_once_per_battle", fk3.is_dead())
	logic3.end_battle()


# ---- 9. 西游档零改动 ----

func _test_xiyou_guard() -> void:
	var s := XState.new()
	XState.current = s
	XTianqiFukong.clear_cache()
	check("xiyou_no_red_states", not XTianqiFukong.has_state(R.ST_RED_ACTIVE) and XDB.rec("States", R.ST_SCORCH).is_empty())
	check("xiyou_no_red_hidden_skills", not XTianqiFukong.has_skill(R.SK_AFTERSHOCK) and XDB.rec("Skills", R.SK_AFTERSHOCK).is_empty())
	check("xiyou_route_base", XTianqiFukong.route_of(s) == "base")
	check("xiyou_not_uncounterable", not XTianqiFukong.uncounterable(null))
	# 开关回退：ENABLED 关掉红光路一样不出表
	_new_tianqi_state()
	XTianqiFukong.ENABLED = false
	XTianqiFukong.clear_cache()
	check("disabled_no_red", not XTianqiFukong.has_state(R.ST_AIRBORNE) and not XTianqiFukong.has_skill(R.SK_SCORCH_TICK))
	XTianqiFukong.ENABLED = true
	XTianqiFukong.clear_cache()
