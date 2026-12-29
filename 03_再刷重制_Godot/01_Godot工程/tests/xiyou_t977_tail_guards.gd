extends "res://tests/xiyou_t977_attack_speed.gd"
## T977 返修：尾击守卫逐处成对断言（同一个钩子，外源整套份会触发、尾击不触发）；随机多目标每套重抽；攻速多打的整套回一半能量（D567）；
## 大刀阔斧末段、屠苏估伤、李逍遥合并演出、面板文字。


func _run() -> void:
	XTianqiSkillLevel.ENABLED = false
	XTianqiSkillAffix.ENABLED = false
	XTianqiSkillPeak.ENABLED = false
	XTianqiAttackLine.LEVEL = false
	XTianqiJinran.ENABLED = false  # 入队随机带的器灵会回 TP、回血，不定种子
	XMessageBox.auto = true
	XTianqiBalance.data()["combat_rules"]["enemy_hp_pct"] = 100
	var only: Array = Array(OS.get_cmdline_user_args()).filter(func(x): return x.begins_with("--only=")).map(func(x): return x.substr(7))
	for f in [_hooks_core, _hooks_gear, _hooks_modules, _hooks_rest, _seq_state, _repick_sets, _gain, _last_hit, _tusu, _xiaoyao_compact, _text]:
		if only.is_empty() or only[0].split(",").has(f.get_method()):
			f.call()
	XState.current = null
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		print("%s:%s -> %s" % ["PASS" if x.passed else "FAIL", x.name, str(x.detail).left(300)])
	print("TEST_RESULT=%s" % JSON.stringify({"total": results.size(), "passed": passed}))
	get_tree().quit(0 if passed == results.size() else 1)


## 整套份（1.0）和尾击（0.5）各来一次：prep 布置，go 触发，read 读数。整套份读数要变，尾击不能变
func _pair(name: String, prep: Callable, go: Callable, read: Callable, id := 0) -> void:
	var who: int = id if id > 0 else _weak()[0]
	var s := _state(who)
	XState.current = s
	var a: XActor = s.actor(who)
	var got := []
	for rate in [1.0, 0.5]:
		_dress(s, a, "")
		prep.call(null, a, null)
		a.refresh_passive()
		a.param_mark_dirty()
		a.read_touch()
		var lg := _fight(s, 97)
		var e: XEnemy = lg.enemies[0]
		var sk := _flat(a, 1)
		B.act_begin(lg, a, sk)
		XTianqiQiyinEffects.begin_action(lg, a, sk)
		XTianqiAffixBattle.begin_action(lg, a, sk)
		XTianqiSkills.begin_action(lg, a, sk)
		prep.call(lg, a, e)
		var before := str(read.call(lg, a, e))
		lg._extra_seg = int(sk.id)
		lg._extra_rate = rate
		go.call(lg, a, e, sk)
		lg._extra_seg = 0
		lg._extra_rate = 1.0
		got.append([before, str(read.call(lg, a, e))])
		lg.end_battle(0)
	_check("tail." + name, got[0][0] != got[0][1] and got[1][0] == got[1][1], got)


## 真打一段（走 _invoke，和出手处同一条路）
func _hit_it(lg, a, e, sk) -> void:
	lg._invoke(a, sk, e)


## 直接叫某个钩子：把「这一下是外源份」摆好
func _hook(f: Callable) -> Callable:
	return func(lg, a, e, sk) -> void:
		lg._extra_hit = {"u": a, "t": e, "id": int(sk.id), "rate": lg._extra_rate}
		f.call(lg, a, e, sk)
		lg._extra_hit = {}


const HIT := {"type": "hit", "hp": 1000.0, "hp_loss": 1000.0, "missed": false, "evaded": false, "critical": true, "added": []}


func _hooks_core() -> void:
	_pair("pojia", func(lg, a, _e):
		if lg == null:
			XZhenqi.data(a).daofa = {"pojia": 1}
			XZhenqi.learn_key(a, "daofa:pojia"), _hit_it, func(_lg, _a, e): return e.state_ids.has(2705))
	_pair("skill_state", func(_lg, _a, _e): pass, func(lg, a, e, sk):
		sk.effects = [{"code": 21, "dataId": 58, "value1": 100.0, "value2": 0.0}]
		lg._invoke(a, sk, e), func(_lg, _a, e): return e.state_ids.has(58))
	_pair("push_state", func(lg, a, _e):
		if lg != null:
			a.passive_cache()["pushStates"] = [{"stateId": 58, "probability": 100.0}], _hook(func(lg, a, e, sk): lg._push_states(a, sk, e, 1.0)), func(_lg, _a, e): return e.state_ids.has(58))
	_pair("element_note", func(lg, a, _e):
		if lg != null:
			XTianqiElementEffects.frame_begin(lg, a), _hit_it, func(lg, a, _e): return XTianqiElementEffects._frame_for(XTianqiElementEffects._fx(lg), a).segs.size())


func _hooks_gear() -> void:
	var inject := func(fx: Dictionary) -> Callable:
		return func(lg, a, _e):
			if lg != null:
				XTianqiQiyinEffects._store(lg).fx[a] = fx
	_pair("qiyin_hits_plague", inject.call({"plague_stack": {"per_hit": 1, "max_stacks": 9, "turns": 3}}), _hit_it, func(lg, a, e): return [XTianqiQiyinEffects._unit(lg, a).hits, XTianqiQiyinEffects._unit(lg, e).plague])
	_pair("qiyin_judgment", inject.call({"judgment:on_attack": {"trigger": "on_attack", "atk_pct": 100, "max_hp_pct": 5}}), _hit_it, func(lg, _a, _e): return XTianqiQiyinEffects._store(lg).act.judged.size())
	_pair("qiyin_execute", func(lg, a, e):
		if lg != null:
			XTianqiQiyinEffects._store(lg).fx[a] = {"execute_normal": {"below_pct": 100}}
			e.hp = e.mhp * 0.5, _hit_it, func(_lg, _a, e): return e.hp <= 0.0)
	_pair("expose_suppress", func(lg, a, _e):
		if lg == null:
			var it := B.make("dunfeng", "seal", XState.current)
			XTianqiAffixRoll.set_affixes(it, [{"key": "expose", "tier": 4, "grade": "perfect", "extra": {}}, {"key": "suppress", "tier": 4, "grade": "perfect", "extra": {}}])
			a.equips[0] = it, _hit_it, func(lg, _a, e): return [XTianqiAffixBattle._unit(lg, e).expose_turns, XTianqiAffixBattle._unit(lg, e).suppress_turns])
	var arm := func(key: String) -> Callable:
		return func(lg, a, _e):
			if lg == null:
				a.equips[0] = B.make(key, "seal", XState.current)
			else:
				a.tp = 0.0
	_pair("zhanfeng_hits", arm.call("zhanfeng"), _hit_it, func(lg, a, _e): return B._unit(lg, a).hits)
	_pair("shadow_stack", arm.call("lueyingren"), _hit_it, func(lg, a, _e): return B._unit(lg, a).shadow_stacks)
	_pair("warm_restore", arm.call("zhihu"), _hit_it, func(lg, a, _e): return [int(B._unit(lg, a).get("warm", 0)), B._store(lg).frames[-1].restored])
	_pair("star_mark", arm.call("dianxingchong"), _hit_it, func(lg, _a, _e): return B._store(lg).marks.size())
	_pair("cleanse", arm.call("qingjingzhang"), _hit_it, func(lg, _a, _e): return B._store(lg).frames[-1].cleanse_done)
	_pair("hit_count", arm.call("guanyue"), _hit_it, func(lg, _a, _e): return B._store(lg).frames[-1].hit_count)
	_pair("shield_bonus", func(lg, a, _e):
		if lg == null:
			a.equips[0] = B.make("chuanyunnu", "seal", XState.current)
		else:
			a.add_shield(1e6), _hit_it, func(lg, _a, _e): return B._store(lg).frames[-1].shield_bonus_done)


func _hooks_modules() -> void:
	var none := func(_lg, _a, _e): pass
	for c in [["hanyuan", 3], ["leiming", 5], ["yaoyue", 4]]:
		_pair("orb_" + c[0], func(lg, a, _e):
			if lg != null:
				XTianqiOrbSets._store(lg)["actor_set"] = {a: {"key": c[0], "pct": 10}},
			_hook(func(lg, a, e, sk): XTianqiOrbSets.after_apply(lg, a, sk, e, HIT.merged({"best_row": {"element": c[1], "origElement": c[1]}}))),
			func(lg, _a, _e): return XTianqiOrbSets._store(lg))
	_pair("void_engulf", none, _hook(func(lg, a, e, sk): XTianqiElements.after_apply(lg, a, sk, e, HIT.duplicate(), {"element": 11, "tianqiKind": ""})), func(lg, _a, _e): return XTianqiElements._battle(lg).void_engulfed.size())
	_pair("crit_flag", none, _hook(func(lg, a, e, sk): XTianqiSkills.after_apply(lg, a, sk, e, HIT.duplicate())), func(lg, _a, _e): return XTianqiSkills._fstore(lg).act.get("crit", false))
	for sig in ["bite", "mire"]:
		_pair("rune_" + sig, func(lg, a, _e):
			if lg != null:
				XTianqiRunewordSigs._store(lg).actor_sig[a] = sig,
			_hook(func(lg, a, e, sk):
				sk.scope = 2
				XTianqiRunewordSigs.after_apply(lg, a, sk, e, HIT.duplicate())), func(lg, _a, _e): return [XTianqiRunewordSigs._store(lg).get("act_bite_targets", []).size(), XTianqiRunewordSigs._store(lg).get("turn_hit_by", {}).size(), XTianqiRunewordSigs._store(lg).mire.size()])
	_pair("war_berserk", func(lg, _a, e):
		if lg != null:
			lg.set_meta(XTianqiWarAlien.META, {"units": {e: {"kind": "berserk", "idx": 2}}, "hit": {}}), _hook(func(lg, a, e, _sk): XTianqiWarAlien.hp_damage(lg, a, e, 100.0)), func(_lg, _a, e): return e.added_params.get(2, 0.0))
	_pair("rift_berserk", func(lg, _a, e):
		if lg != null:
			lg.set_meta(XRiftAlien.META, {"units": {e: {"kind": "berserk", "idx": 2}}, "poison": {}}), _hook(func(lg, a, e, _sk): XRiftAlien.hp_damage(lg, a, e, 100.0)), func(_lg, _a, e): return e.added_params.get(2, 0.0))
	# 器灵：尾击不发命中；打倒人时照发，但不算主段
	var Q := preload("res://modes/xiyou/core/tianqi_qiling.gd")
	var J := preload("res://modes/xiyou/core/tianqi_jinran.gd")
	var was: Array = Q.LISTENERS
	var on: bool = J.ENABLED
	J.ENABLED = true
	var seen := []
	Q.LISTENERS = [func(event: String, _logic, ctx: Dictionary):
		if event == "hit":
			seen.append(ctx.main)]
	_pair("qiling_hit", func(lg, _a, _e):
		seen.clear()
		if lg != null:
			Q.start(lg), _hit_it, func(_lg, _a, _e): return seen.size())
	Q.LISTENERS = was
	J.ENABLED = on
	# 宿傩伤口、黑闪
	_pair("black_flash", none, _hook(func(lg, a, e, sk):
		XBlackFlash.begin(a, sk, [e])
		var prev := XBlackFlash.apply_begin(a, sk, e)
		XBlackFlash.formula(lg, a, sk, e, 100.0)
		XBlackFlash.apply_end(prev)), func(_lg, _a, _e): return XBlackFlash.cast.get("attempted", false), XSukuna.ACTOR)
	# 数段（破绽先手）
	XTianqiSkillPeak.ENABLED = true
	_pair("peak_count", none, _hook(func(lg, a, e, sk):
		XTianqiSkillPeak.begin(lg, a, sk, true)
		XTianqiSkillPeak.note_hit(lg, a, sk, e)), func(lg, _a, _e): return XTianqiSkillPeak._peek(lg).get("frame", {}).get("total", 0))
	XTianqiSkillPeak.ENABLED = false
	# 侵蚀
	XTianqiPlaceholders.unlock_override = {181: true}
	_pair("erosion", func(lg, a, _e):
		if lg == null:
			a.change_level(80)
			XTianqiFukong.set_fukong_route(a, "alien")
		else:
			if a.state_ids.has(1):
				lg._state_remove(a, 1)
			a.hp = a.mhp
			XTianqiFukongAlien._d(a).ctx = {"id": XTianqiFukongAlien.THRUSTS, "eroded": {}, "killed": false, "hit_any": false, "main_iid": 0, "main_hit": false, "peak": {}},
		_hook(func(lg, a, e, sk):
			sk.id = XTianqiFukongAlien.THRUSTS
			XTianqiFukongAlien.after_apply(lg, a, sk, e, HIT.duplicate())), func(_lg, _a, e): return XTianqiFukongAlien.erosion(e), 181)
	XTianqiPlaceholders.unlock_override = {}


func _suit(a: XActor, sid: int, n: int) -> void:
	for i in n:
		a.equips[i + 1] = {"kind": "armor", "name": "套装件", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3 + i, "meta": {"req_level": "70"}, "equipment": {"suits": [sid]}}


func _hooks_rest() -> void:
	# 吸血附带状态（<RecPushState>）
	_pair("steal_push", func(lg, a, _e):
		if lg == null:
			a.equips[0] = {"kind": "weapon", "name": "t", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 1, "wtypeId": 2, "base": 1, "id": 1, "note": "<RecPushState58: 100%>", "meta": {}, "tq_reward": {"kind": "t"}},
		_hook(func(lg, a, e, _sk):
			lg._action_resources = lg._new_lifecycle_resources()
			lg._life_steal(a, 1e6, XDB.rec("Skills", 344), e)
			lg._action_resources = null), func(_lg, a, _e): return a.state_ids.has(58))
	# 饿狼、云裳记帧
	_pair("garou_frame", func(lg, a, _e):
		if lg != null:
			XGarou.frame = {"user": a, "triggered": "", "targets": [], "targets_rows": {}}, _hit_it, func(_lg, _a, _e): return XGarou.frame)
	_pair("yunshang_frame", func(lg, a, _e):
		if lg != null:
			XYunshang.battle = 1
			XYunshang.frame = {"user": a, "command": false, "planted": [], "total": 0.0, "hits": []}, _hit_it, func(_lg, _a, _e): return XYunshang.frame.command)
	XYunshang.battle = 0
	XYunshang.frame = {}
	XGarou.frame = {}
	# 真火追击：带印记的目标被火伤打中，来源追加横扫
	_pair("zhenhuo_chase", func(lg, a, e):
		if lg != null:
			a.skill_ids.append(XZhenhuo.PASSIVE)
			XZhenhuo.mark(lg, e)
			XZhenhuo.start_action(), func(lg, a, e, sk):
		sk.damage.elementId = XZhenhuo.FIRE
		lg._invoke(a, sk, e)
		a.skill_ids.erase(XZhenhuo.PASSIVE), func(_lg, _a, _e): return XZhenhuo.runs)
	# 弱者专属词条：直接命中记账
	_pair("weak_hits", func(lg, a, _e):
		if lg != null:
			XTianqiWeakAffix.root_begin(lg, a, _flat(a, 1))
			XTianqiWeakAffix.root_skill(lg, _flat(a, 1)), _hit_it, func(lg, _a, _e): return XTianqiWeakAffix._frame(lg).hits.size())
	# 套装：幸运女神暴击回能、冰冷减速、云压
	_pair("suit_lucky", func(lg, a, _e):
		if lg == null:
			_suit(a, 12, 2)
		else:
			a.tp = 0.0, _hook(func(lg, a, e, sk): XTianqiSuits.after_apply(lg, a, sk, e, HIT.duplicate())), func(_lg, a, _e): return a.tp)
	_pair("suit_yunya", func(lg, a, _e):
		if lg == null:
			_suit(a, 210, 2), _hook(func(lg, a, e, sk):
		for i in 40:  # 30% 几率，多叫几次
			XTianqiSuits.after_apply(lg, a, sk, e, HIT.duplicate())), func(lg, _a, _e): return XTianqiSuits._sig_store(lg).yunya.size())
	_pair("suit_ice", func(lg, a, _e):
		if lg == null:
			_suit(a, 196, 3), _hook(func(lg, a, e, sk):
		for i in 60:
			XTianqiSuits.after_apply(lg, a, sk, e, HIT.merged({"best_row": {"element": 3, "origElement": 3}}))), func(lg, _a, _e): return XTianqiSuits._sig_store(lg).ice_slow.size())
	# 少动一次、灼烧冻伤
	_pair("qiyin_lose_action", func(lg, a, _e):
		if lg != null:
			XTianqiQiyinEffects._store(lg).fx[a] = {"target_lose_action": {"count": 1}}
			XTianqiQiyinEffects._store(lg).act.idle = true, _hit_it, func(lg, _a, e): return XTianqiQiyinEffects._unit(lg, e).lose_next)
	_pair("fire_ice", func(lg, a, _e):
		if lg == null:
			a.equips[0] = B.make("ranshuang", "seal", XState.current), _hook(func(lg, a, e, sk): B.after_apply(lg, a, sk, e, HIT.merged({"best_row": {"element": 2, "resistance": 1.0}}))), func(lg, _a, _e): return B._store(lg).frames[-1].ranshuang_done)

## 目标段里的挂状态：尾击那份不跑
func _seq_state() -> void:
	var a := _one()
	var s: XState = XState.current
	var got := []
	for realm in [3, 4]:
		_dress(s, a, "", ["lianji"], realm)
		var lg := _fight(s, 98)
		var n := [0]
		var sk := _flat(a)
		sk.yepSeq = {"setup": [], "whole": [], "target": [["ACTION EFFECT"], ["HP +7", ["USER"]]], "follow": [], "finish": []}
		var from := floorf(a.mhp * 0.9)
		a.hp = from
		lg.act(a, sk, lg.enemies[0])
		n[0] = a.hp - from
		got.append(n[0])
	_check("seq.hp_tail_skipped", got[0] > 0.0 and got[1] == got[0] * 2.0, got)  # 150% 只回一次、200% 回两次


func _one() -> XActor:
	var id: int = _weak()[0]
	XState.current = _state(id)
	return XState.current.actor(id)


## 三个敌人里 weak 个只剩 1 血，出一次 kind（plain 非序列、seq 带 IMMORTAL 的序列、real 真实武器 1887 → 2802，三目标 × 300%）。返回 [[敌人, 伤害, 没中], …]
func _three(kind: String, weak: int, alone: bool, sd: int) -> Dictionary:
	var a := _one()
	var s: XState = XState.current
	_dress(s, a, "dunfeng", ["lianji"], 4, [COMBO])
	if kind == "real":
		a.equips[0] = XGear.create("weapon", 1887, s)
		XTianqiAffixRoll.set_affixes(a.equips[0], [COMBO])
		a.refresh_passive()
		a.param_mark_dirty()
		a.read_touch()
	var lg := _fight(s, sd)
	while lg.enemies.size() < 3:
		lg.enemies.append(XEnemy.new().setup(int(lg.enemies[0].enemy_id), 0, 100.0))
	for i in lg.enemies.size():
		var e: XEnemy = lg.enemies[i]
		e.add_param(0, 1e12)
		e.param_mark_dirty()
		e.recover_all()
		e.hp = 1.0 if i < weak else e.mhp
		if alone and i > 0 or i >= 3:
			e.hp = 0.0
			e.state_ids.append(1)
	var sk := _flat(a) if kind == "real" else _flat(a, 1)
	if kind != "real":
		sk.scope = 5
	if kind == "seq":
		sk.yepSeq = {"setup": [["IMMORTAL", ["TARGETS", "TRUE"]]], "whole": [], "target": [["ACTION EFFECT"]], "follow": [], "finish": [["IMMORTAL", ["TARGETS", "FALSE"]]]}
	var h := _hits(lg, a, lg.act(a, sk, lg.enemies[0]), int(sk.id))
	return {"h": h, "id": int(sk.id), "clean": not lg.enemies.any(func(e): return e.immortal), "dead": lg.enemies.slice(0, 3).filter(func(e): return e.is_dead()).size()}


## 第 k 套（0 起，每套 per 段）打了哪些敌人
static func _sets_of(h: Array, foe: int, per: int) -> Array:
	var out := []
	for i in h.size():
		if h[i][0] == foe and not out.has(i / per):
			out.append(i / per)
	return out


## 每套只从血量大于 0 的敌人里抽：残血敌只在它活着的那一套受击，全死、只剩一个残血都不多打
func _repick_sets() -> void:
	for kind in ["plain", "seq", "real"]:
		var per := 9 if kind == "real" else 3  # 一套：三个目标，霸王连斩每个 3 段
		var rows := []
		for sd in range(101, 111):
			var r := _three(kind, 1, false, sd)
			var h: Array = r.h
			rows.append([sd, h.size(), _sets_of(h, 0, per), r.clean, r.dead, r.id])
		if kind == "plain":  # 倒了的目标当套跳过，段数会少，按下数看
			_check("repick.plain.weak_once", rows.all(func(x): return x[1] >= 7 and x[3]), rows)
		else:
			_check("repick.%s.weak_one_set" % kind, rows.all(func(x): return x[1] == per * 3 and x[2].size() <= 1 and x[3] and x[4] == x[2].size()) and rows.any(func(x): return x[2].size() == 1), rows)
		var low := []
		for sd in range(101, 111):
			low.append(_three(kind, 1, false, sd).h.filter(func(x): return x[0] == 0).size())
		_check("repick.%s.weak_hits" % kind, low.all(func(n): return n <= (1 if kind == "plain" else per)), low)
		var all := []
		var one := []
		for sd in [101, 102, 103]:
			var r := _three(kind, 3, false, sd)
			all.append([r.h.size(), _sets_of(r.h, 0, per).size(), _sets_of(r.h, 1, per).size(), _sets_of(r.h, 2, per).size(), r.dead])
			one.append(_three(kind, 1, true, sd).h.size())
		_check("repick.%s.all_weak" % kind, all.all(func(x): return x[1] <= 1 and x[2] <= 1 and x[3] <= 1 and x[4] == 3 and x[0] <= per * 3), all)
		_check("repick.%s.last_weak_one_set" % kind, one.all(func(n): return n == (1 if kind == "plain" else per)), one)
	var a := _one()
	var s: XState = XState.current
	# 尾击也重抽：200%＋40%，份额仍是最后三段
	_dress(XState.current, a, "", ["lianji"], 3)
	var lg2 := _fight(s, 104)
	var sk2 := _flat(a, 1)
	sk2.scope = 5
	var h2 := _hits(lg2, a, lg2.act(a, sk2, lg2.enemies[0]), int(sk2.id))
	var top := 0.0
	for x in h2:
		top = maxf(top, x[1])
	# 三个残血、第一套全打倒：尾击不打
	_dress(s, a, "", ["lianji"], 3)
	var lg3 := _fight(s, 104)
	for i in lg3.enemies.size():
		lg3.enemies[i].hp = 1.0 if i == 0 else 0.0
		if i > 0:
			lg3.enemies[i].state_ids.append(1)
	var sk3 := _flat(a, 1)
	sk3.scope = 5
	sk3.yepSeq = {"setup": [["IMMORTAL", ["TARGETS", "TRUE"]]], "whole": [], "target": [["ACTION EFFECT"]], "follow": [], "finish": [["IMMORTAL", ["TARGETS", "FALSE"]]]}
	var h3 := _hits(lg3, a, lg3.act(a, sk3, lg3.enemies[0]), int(sk3.id))
	_check("repick.tail_none_left", h3.size() == 3, h3)
	_check("repick.tail_last", h2.size() == 6 and h2.slice(0, 3).all(func(x): return x[1] > top * 0.75) and h2.slice(3).all(func(x): return x[1] < top * 0.55), h2)


## D567：外源每个整套回一半，自带全额，尾击不回；小数向下取整
func _gain() -> void:
	for c in [[_weak()[0], "dunfeng", 4, true, 10, 20.0], [150, "dunfeng", 4, true, 10, 30.0], [_weak()[0], "", 3, false, 10, 10.0], [_weak()[0], "dunfeng", 4, true, 5, 9.0]]:
		var s := _state(int(c[0]))
		XState.current = s
		var a: XActor = s.actor(int(c[0]))
		_dress(s, a, c[1], ["lianji"], c[2], [COMBO] if c[3] else [])
		var lg := _fight(s, 99)
		var sk := _flat(a, 1)
		sk.tpGain = c[4]
		a.tp = 0.0
		lg.act(a, sk, lg.enemies[0])
		_check("gain.%d_%d_%d" % [c[0], c[2], c[4]], a.tp == c[5], [a.tp, a.tcr, L.speed(a, a.attack_skill())])
	_check("gain.mp_seq", [0.0, 1.0, 0.5].map(func(r): return L.outer_gain(r, 15.0)) == [15.0, 7.0, 0.0])


## 大刀阔斧：前面落空一段，尾击也不吃末段 +100%
func _last_hit() -> void:
	var a := _one()
	var s: XState = XState.current
	_dress(s, a, "")
	var lg := _fight(s, 96)
	var sk := _flat(a, 1)
	XTianqiQiyinEffects.begin_action(lg, a, sk)
	XTianqiQiyinEffects._store(lg).fx[a] = {"last_hit_mult": {"mult": 2}}
	var f: Dictionary = XTianqiQiyinEffects._store(lg).act
	f.planned = 6
	f.per_target[lg.enemies[0]] = 5
	var got := []
	for rate in [1.0, 0.5]:
		lg._extra_hit = {"u": a, "t": lg.enemies[0], "id": 1, "rate": rate}
		got.append(XTianqiQiyinEffects.damage_ops(sk, a, lg.enemies[0]).filter(func(o): return str(o.field) == "finalAdd").size())
	lg._extra_hit = {}
	_check("last_hit.tail_no", got == [1, 0], got)


## 屠苏选招的估伤按攻速折，不按次数进一
func _tusu() -> void:
	var a := _one()
	var s: XState = XState.current
	var got := []
	for c in [["", [], 4], ["", ["lianji"], 3], ["", ["lianji"], 4]]:
		_dress(s, a, c[0], c[1], c[2])
		var lg := _fight(s, 95)
		var sk := a.attack_skill()
		var one := float(XDamage.calculate(sk, a, lg.enemies[0], {"preview": true, "critical": false, "vars": lg.vars()}).value)
		got.append(snappedf(XTusu._preview(lg, a, sk, lg.enemies[0]) / one, 0.01))
	_check("tusu.preview_rate", got == [1.0, 1.5, 2.0], got)


## 李逍遥带外源攻速仍走合并演出，逐段比例不丢
func _xiaoyao_compact() -> void:
	var s := _state(165)
	XState.current = s
	var a: XActor = s.actor(165)
	var out := {}
	for on in [true, false]:
		XXiaoyao.COMPACT_SEQ = on
		_dress(s, a, "", ["lianji"], 3)
		a.equips[0] = XGear.create("weapon", 78, s) if not out.has("w") else out.w
		out["w"] = a.equips[0]
		a.refresh_passive()
		a.param_mark_dirty()
		a.read_touch()
		var lg := _fight(s, 24)
		var sk := _flat(a)
		var logs := lg.act(a, sk, lg.enemies[0])
		out[on] = [_shares(_hits(lg, a, logs, int(sk.id))), logs.filter(func(x): return x is Dictionary and str(x.get("name", "")) == "WAIT").size()]
	XXiaoyao.COMPACT_SEQ = true
	var sorted := func(d: Dictionary) -> Array: return d.values().map(func(v): return [v.count(1.0), v.count(0.5)])
	_check("xiaoyao.compact_shares", sorted.call(out[true][0]) == sorted.call(out[false][0]) and out[true][0].values().all(func(v): return v.count(0.5) == 3 and v.count(1.0) == 3), [out[true][0], out[false][0]])
	_check("xiaoyao.compact_kept", out[true][1] < out[false][1], [out[true][1], out[false][1]])


func _text() -> void:
	var s := _state(XToji.ACTOR)
	XState.current = s
	var a: XActor = s.actor(XToji.ACTOR)
	_dress(s, a, "")
	var bare := L.speed_text(a)
	_dress(s, a, "zhihu", ["lianji"])
	_check("text.toji", bare == "100%" and L.speed_text(a) == "100%（整套伤害 +10%）", [bare, L.speed_text(a)])
