extends "res://tests/xiyou_tianqi_weak_b2.gd"
## 天启篇弱者专属词条批 1A 六人（T855：34 签弟、57 龙马、61 町甄、62 布兰博、73 塞西莉、75 智甚）＋攒放共用件、卡面显示共用件专项。
## 设计稿 v0.6 第五、六节；夹具沿用批 2 的（xiyou_tianqi_weak_b2.gd），_run 只跑这里的。

const W := preload("res://modes/xiyou/core/tianqi_weak_stock.gd")
const KEYS := ["w34", "w57", "w61", "w62", "w73", "w75"]
## 每人：人物号、要学的、一次「攒」、一次「放」
const WHO := {
	"w34": {"id": 34, "learn": [1016, 1017], "gain": 1016, "release": 1017},
	"w57": {"id": 57, "learn": [2118, 2121, 2124, 2125, 5311, 5313], "gain": 2118, "release": 2125},
	"w61": {"id": 61, "learn": [5525, 5526, 5522], "gain": 5525, "release": 5526},
	"w62": {"id": 62, "learn": [4506, 10713, 10715, 5448], "gain": 4506, "release": 10715},
	"w73": {"id": 73, "learn": [2726, 2729, 2731, 2735, 5120, 5122], "gain": 2726, "release": 2731},
	"w75": {"id": 75, "learn": [2682, 2684, 5123, 5129], "gain": 2684, "release": 2684},
}
var _rows_keep := {}
var _seed := 20261222

## 批 2 的夹具开战时没给随机种子（每次跑的暴击、浮动都不同），加血后又没刷新能力值缓存（出手时还读原血 1667）：
## 两样凑一起就时死时活、断言时红时绿。这里固定种子并当场刷新（T855）
func _logic(lineup: Array) -> XBattleLogic:
	var s := _state(lineup)
	var lg := XBattleLogic.new()
	lg.setup(2, s, XBattleRandom.create("%016x" % _seed))
	for a in lg.actors:
		a.change_level(99)
		a.param_refresh()
	for e in lg.enemies:
		e.add_param(0, 1.0e12)
		e.param_refresh()
		e.hp = e.mhp
	return lg



func _run() -> void:
	XMessageBox.auto = true
	var sd := 20261222
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			sd = int(a.substr(7))  # 换种子重跑，查偶发
	seed(sd)
	_seed = sd
	_logic([1]).end_battle(0)  # 先把技能改写表读进来
	_table()
	for k in KEYS:
		_common(k)
	_repent()
	_breath()
	_leopard()
	_nails()
	_meteors()
	_stars()
	_xiyou_zero()
	var bx := Rect2(100, 100, 80, 26)
	_check("badge_clears_ring", XTianqiWeakBadges.clear_shift(bx, [Rect2(60, 95, 60, 32), Rect2(300, 95, 60, 32)]) == 24.0 and XTianqiWeakBadges.clear_shift(bx, [Rect2(0, 0, 500, 500)]) == 0.0 and XTianqiWeakBadges.clear_shift(bx, []) == 0.0)
	XTianqiWeakAffix.test_entries.clear()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", "" if r.passed else JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


# ---- 夹具 ----

func _hero(key: String, on := true) -> Array:
	XTianqiWeakAffix.test_entries.clear()
	var id := int(WHO[key].id)
	var lg := _logic([id, 1, 2])
	var a: XActor = lg.state.actor(id)
	_learn(a, WHO[key].learn)
	if on:
		_on(key)
		_exclusive(a, key)
	_fresh(lg)
	_ready_cd(a)
	return [lg, a]


## 冷却清掉（测的是攒放，不是冷却）
func _ready_cd(a: XActor) -> void:
	a.cooldowns.clear()


func _go(lg: XBattleLogic, a: XActor, id: int, t = null, keep := []) -> Array:
	_ready_cd(a)
	return _act(lg, a, id, t if t != null else lg.enemies[0], keep)


## 存着几份：布兰博看主目标身上几枚
func _n(lg: XBattleLogic, a: XActor, key: String, t = null) -> int:
	if key == "w62":
		return int((XTianqiWeakAffix.stock(lg, a, key).get("nails", {}) as Dictionary).get(t if t != null else lg.enemies[0], 0))
	return W.count(lg, a, key)


func _set_n(lg: XBattleLogic, a: XActor, key: String, n: int, t = null) -> void:
	var s := XTianqiWeakAffix.stock(lg, a, key)
	if key == "w62":
		if not s.has("nails"):
			s.nails = {}
		s.nails[t if t != null else lg.enemies[0]] = n
	else:
		s.n = n


## 变招、追加的几率拨成确定的；_restore 还原
func _pin_rows(id: int, field: String, rate: Callable) -> void:
	XTianqiSkills.spec(id)
	var sp: Dictionary = XTianqiSkills._skills[id]
	if not _rows_keep.has([id, field]):
		_rows_keep[[id, field]] = sp.get(field)
	var rows: Array = (_rows_keep[[id, field]] as Array).duplicate(true)
	for r in rows:
		r.rate = rate.call(r)
		r.erase("rate_add_with")
		r.erase("rate_with")
	sp[field] = rows


func _restore() -> void:
	for k in _rows_keep:
		XTianqiSkills._skills[k[0]][k[1]] = _rows_keep[k]
	_rows_keep.clear()


## 智甚：这一次一定掷出多 k 颗（0＝没多）
func _stars_roll(k: int) -> void:
	_pin_rows(2684, "variants", func(r): return 1.0 if k > 0 and int(r.cast) == 5123 + k and int(r.get("need_skill", 0)) != 6907 else 0.0)


func _seg(logs: Array, a, id: int, t) -> int:
	return logs.filter(func(l): return l is Dictionary and l.get("type") == "hit" and is_same(l.get("user"), a) and is_same(l.get("target"), t) and int(l.get("skill", {}).get("id", 0)) == id).size()


## 不真打的一根：开根、报招、定主目标，hits 里放谁就算打中谁，然后收尾
func _root(lg: XBattleLogic, u, id: int, main, hit := []) -> Array:
	var sk := XDB.rec("Skills", id)
	XTianqiWeakAffix.root_begin(lg, u, sk)
	XTianqiWeakAffix.root_skill(lg, sk)
	XTianqiWeakAffix._frame(lg).main = main
	for t in hit:
		XTianqiWeakAffix.note_hit(lg, u, sk, t, {"type": "hit", "hp": 10.0})
	return XTianqiWeakAffix.root_end(lg)


func _kill(e) -> void:
	e.hp = 0.0
	e.add_state(1)


# ---- 表：名字、卡面、默认关、说明行里的数和结算同一份 ----
func _table() -> void:
	var ents: Dictionary = XTianqiWeakAffix.data().entries
	_check("table_default_on", KEYS.all(func(k): return bool(ents[k].enabled) == (k != "w48")))
	_check("table_names", KEYS.map(func(k): return ents[k].name) == ["真·悔过书", "吐纳太刀术", "芝士雪豹", "土钉", "蓄星·塞西莉", "蓄星·智甚"])
	_check("table_line_61", str(ents.w61.proj["5522"].line).contains("回复 %d 点 TP" % int(ents.w61.stock.over_tp)))
	_check("table_line_34", str(ents.w34.proj["1017"].line).contains("×%d%%" % int(ents.w34.stock.main_mpct)) and str(ents.w34.proj["1017"].line).contains("×%d%%" % int(ents.w34.stock.side_mpct)))
	_check("table_line_62", str(ents.w62.proj["10715"].line).contains("×%d%%" % int(ents.w62.stock.mpct)) and str(ents.w62.proj["4506"].line) != "")
	_check("table_line_73", str(ents.w73.proj["2731"].line).contains("×%d%%" % int(ents.w73.stock.one_mpct)) and str(ents.w73.proj["2729"].line).contains("×%d%%" % int(ents.w73.stock.all_mpct)) and str(ents.w73.proj["2735"].line).contains("×%d%%" % int(ents.w73.stock.all_mpct)))


# ---- 六人都要过的：戴不戴、开关、前置、角标、清零、再次释放、反击、多动、存读档、显示 ----
func _common(key: String) -> void:
	var w: Dictionary = WHO[key]
	_stars_roll(2)
	var h := _hero(key)
	var lg: XBattleLogic = h[0]
	var a: XActor = h[1]
	var e0: XEnemy = lg.enemies[0]
	var ally: XActor = lg.state.actor(1)
	# 触发、角标
	var logs := _go(lg, a, w.gain)
	var one := _n(lg, a, key)
	_check(key + "_gain", one > 0, _texts(logs))
	var seat = e0 if key == "w62" else a
	var bd := XTianqiWeakAffix.badges(lg, seat)
	_check(key + "_badge", bd.size() == 1 and str(bd[0]).begins_with("%s %d/" % [W.spec(key).label, one]), bd)
	# 上限
	for i in 8:
		_next_turn(lg)
		_go(lg, a, w.gain)
	var cap := W.cap_of(a, key)  # 签弟自带弦鸣 e3808，上限是 8
	_check(key + "_cap_of", cap == (8 if key == "w34" and XTianqiSkills.owns(a, "e3808") else int(W.spec(key).cap)), cap)
	_check(key + "_cap", _n(lg, a, key) == cap, [_n(lg, a, key), cap])
	# 再次释放（震印七条拉满＝必定再放一次）：不多攒
	_next_turn(lg)
	_set_n(lg, a, key, 0)
	_wear_affix(a, _recast7())
	_set_n(lg, a, key, 0)
	if lg.has_meta(XTianqiLedger.BUDGET_META):
		lg.remove_meta(XTianqiLedger.BUDGET_META)
	logs = _go(lg, a, w.gain)
	_check(key + "_recast_no_gain", _n(lg, a, key) == one, [one, _n(lg, a, key), _actions(logs, a, w.gain)])
	_set_n(lg, a, key, 2)
	_next_turn(lg)
	_wear_affix(a, [])
	# 反击、追加、派生里报招：不攒不放
	_set_n(lg, a, key, cap)
	for kd in [XTianqiWeakAffix.COUNTER, XTianqiWeakAffix.FOLLOW, XTianqiWeakAffix.RECAST, XTianqiWeakAffix.DERIVED]:
		for id in [w.gain, w.release]:
			XTianqiWeakAffix.root_begin(lg, a, XDB.rec("Skills", 1))
			XTianqiWeakAffix.push_kind(lg, kd)
			XTianqiWeakAffix.root_skill(lg, XDB.rec("Skills", id))
			XTianqiWeakAffix.note_hit(lg, a, XDB.rec("Skills", id), e0, {"type": "hit", "hp": 10.0})
			XTianqiWeakAffix.pop_kind(lg)
			XTianqiWeakAffix.root_end(lg)
	_check(key + "_only_root", _n(lg, a, key) == cap, _n(lg, a, key))
	# 换下清零、换回也不恢复
	_exclusive(a, "")
	_check(key + "_unequip_badge_gone", XTianqiWeakAffix.badges(lg, seat).is_empty())
	_root(lg, ally, 1, e0)  # 换下后有人行动过一次（地基在每一根开头对签名）
	_exclusive(a, key)
	_check(key + "_unequip_clears", _n(lg, a, key) == 0)
	# 本人倒下清零
	_set_n(lg, a, key, cap)
	_kill(a)
	_check(key + "_dead_hidden", XTianqiWeakAffix.badges(lg, seat).is_empty())
	XTianqiWeakAffix.unit(lg, a)
	a.remove_state(1)
	a.hp = a.mhp
	_check(key + "_dead_clears", _n(lg, a, key) == 0, _n(lg, a, key))
	# 前置没满足：整条不生效，投影也没有
	var need: Array = XTianqiWeakAffix.entry(key).get("need", [])
	for id in need:
		a.forget_skill(int(id))
		_set_n(lg, a, key, 0)
		_next_turn(lg)
		_go(lg, a, w.gain)
		_check("%s_need_%d" % [key, int(id)], not W.ready(lg, a, key) and _n(lg, a, key) == 0 and XTianqiWeakAffix.proj_of(a, w.gain, lg.state).is_empty())
		_learn(a, [int(id)])
	# 显示：装备卡（本人、别人、没人）、说明卡、图鉴、技能说明
	var item: Dictionary = a.equips[0]
	var ent := XTianqiWeakAffix.entry(key)
	var rows := XTianqiWeakCard.card_rows(item)
	_check(key + "_card_mine", rows.size() == 2 + (ent.tips as Array).size() and str(rows[0][0]) == "专属·%s（仅%s生效）" % [ent.name, XTianqiWeakCard.owner_name(key)] and str(rows[1][0]) == ent.card and rows.all(func(r): return r[2] != XTianqiWeakCard.GREY_CSS), rows)
	XTianqiWeakCard.viewer = ally
	rows = XTianqiWeakCard.card_rows(item)
	XTianqiWeakCard.viewer = null
	_check(key + "_card_other_gray", not rows.is_empty() and rows.all(func(r): return r[2] == XTianqiWeakCard.GREY_CSS), rows)
	var loose := item.duplicate(true)
	loose.instanceId = "t855-loose"
	_check(key + "_card_loose_plain", XTianqiWeakCard.card_rows(loose).all(func(r): return r[2] != XTianqiWeakCard.GREY_CSS) and not XTianqiWeakCard.card_rows(loose).is_empty())
	_check(key + "_help_card", XHelpCard.detail_rows(item, 300.0).any(func(r): return str(r[0]) == ent.card) and XHelpCard.content(item).any(func(r): return str(r[0]) == ent.card))
	# T907：装备卡各节不写小标题，专属行进 gear_kv（head == "专属"）
	var cd := XSkinItemPage.card_data(item)
	var tags: Array = cd.sections.map(func(x): return str(x.get("tag", "")))
	var kv_idx := tags.find("gear_kv")
	var kv_secs: Array = cd.sections.filter(func(x): return str(x.get("tag", "")) == "gear_kv")
	var weak_rows: Array = (kv_secs[0].get("kv_rows", []) as Array).filter(func(r): return str(r.get("head", "")) == "专属") if kv_secs.size() == 1 else []
	var head_text := "%s（仅%s生效）" % [ent.name, XTianqiWeakCard.owner_name(key)]
	_check(key + "_skin_order", kv_idx >= 0 and kv_idx <= 2, tags)
	_check(key + "_skin_section", weak_rows.size() == 2 + (ent.tips as Array).size() \
		and str(weak_rows[0].get("label", "")) == "专属" \
		and str(weak_rows[0].get("text", "")) == XTianqiGearCard.group_nums(head_text) \
		and str(weak_rows[1].get("text", "")) == XTianqiGearCard.group_nums(ent.card), weak_rows)
	_check(key + "_book", (XSkinBookPage.actor_info(a.actor_id).note as Array).has(ent.card))
	for sid in ent.proj:
		_check("%s_skill_text_%s" % [key, sid], str(XTianqiWeakAffix.skill_view(XDB.rec("Skills", int(sid)), a).get("note", "")).contains(ent.proj[sid].line))
	# 条目关：不攒、角标没有、卡面图鉴都不出
	_off(key)
	_set_n(lg, a, key, 0)
	_next_turn(lg)
	_go(lg, a, w.gain)
	_check(key + "_switch_off", XTianqiWeakAffix.badges(lg, seat).is_empty() and XTianqiWeakCard.card_rows(item).is_empty() and XTianqiWeakCard.book_lines(a.actor_id).is_empty() and not W.ready(lg, a, key))
	_on(key)
	# 模块总开关关
	XTianqiWeakAffix.ENABLED = false
	_check(key + "_module_off", XTianqiWeakCard.card_rows(item).is_empty() and XTianqiWeakAffix.proj_of(a, w.gain, lg.state).is_empty() and not W.ready(lg, a, key))
	XTianqiWeakAffix.ENABLED = true
	# 别人戴：不生效
	_exclusive(a, "")
	_exclusive(ally, key)
	_check(key + "_not_owner", W.holder(lg, key) == null)
	_exclusive(ally, "")
	_exclusive(a, key)
	# 存读档：键跟着装备走，库存不进存档
	_set_n(lg, a, key, cap)
	var s2 := XState.from_dict(lg.state.to_dict())
	lg.end_battle(0)
	_check(key + "_end_clears", XTianqiWeakAffix.badges(lg, seat).is_empty() and not lg.has_meta(XTianqiWeakAffix.META))
	XState.current = s2
	var lg2 := XBattleLogic.new()
	lg2.setup(2, s2)
	var a2: XActor = s2.actor(a.actor_id)
	_check(key + "_load", XTianqiWeakAffix.item_key(a2.equips[0]) == key and W.ready(lg2, a2, key) and _n(lg2, a2, key) == 0)
	lg2.end_battle(0)
	_restore()


func _recast7() -> Array:
	var out := []
	for i in 7:
		out.append({"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}})
		out.append({"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}})
	return out


# ---- 34 签弟 ----
func _repent() -> void:
	var h := _hero("w34")
	var lg: XBattleLogic = h[0]
	var a: XActor = h[1]
	var e: Array = lg.enemies
	# 没写过：赎罪照原生，不追加
	var logs := _go(lg, a, 1017)
	var plain := [_seg(logs, a, 1017, e[0]), _seg(logs, a, 1017, e[1])]
	_check("w34_zero_plain", _actions(logs, a, 1017) == 1 and plain[0] > 0, plain)
	# 三页：主目标多三段、其余各三段（段数＝页数），用光
	_set_n(lg, a, "w34", 3)
	logs = _go(lg, a, 1017)
	_check("w34_release_segments", _seg(logs, a, 1017, e[0]) - plain[0] == 3 and _seg(logs, a, 1017, e[1]) - plain[1] == 3 and _n(lg, a, "w34") == 0 and _has_text(logs, "焚去悔过书 3 页"), [plain, _seg(logs, a, 1017, e[0]), _seg(logs, a, 1017, e[1])])
	# 忏悔不再加赎罪威力：放过三次忏悔，公式不变；关掉条目就有 +30%
	for i in 3:
		_next_turn(lg)
		_go(lg, a, 1016)
	var on := XTianqiSkills.formula(a, e[0], XDB.rec("Skills", 1017))
	_off("w34")
	var off := XTianqiSkills.formula(a, e[0], XDB.rec("Skills", 1017))
	_on("w34")
	_check("w34_no_count_bonus", on > 0.0 and absf(off / on - 1.3) < 0.02, [on, off])
	# 学了幡然醒悟：那两段全体照打，段数不跟页数走
	_check("w34_two_pages_each", (func():
		_set_n(lg, a, "w34", 0)
		_next_turn(lg)
		_go(lg, a, 1016)
		return _n(lg, a, "w34") == 2).call())
	# 主目标被这一下打倒：打它的那份作废，其余敌人照打，页数用掉
	_set_n(lg, a, "w34", 2)
	e[0].hp = 1.0
	logs = _go(lg, a, 1017, e[0], [e[0]])
	_check("w34_main_dead", e[0].is_dead() and _n(lg, a, "w34") == 0 and _seg(logs, a, 1017, e[1]) - plain[1] == 2, [_seg(logs, a, 1017, e[1]), plain])
	# 上限随弦鸣到 8
	var had := XTianqiSkills.owns(a, "e3808")
	for i in a.equips.size():
		if a.equips[i] is Dictionary and int(a.equips[i].get("base", a.equips[i].get("id", 0))) == 3808:
			a.equips[i] = null
	a.param_mark_dirty()
	a.refresh_passive()
	_check("w34_cap_without_3808", had and not XTianqiSkills.owns(a, "e3808") and W.cap_of(a, "w34") == 6, [had, W.cap_of(a, "w34")])
	# 多动：同一回合两次忏悔写四页
	_next_turn(lg)
	_go(lg, a, 1016)
	_go(lg, a, 1016)
	_check("w34_two_casts", _n(lg, a, "w34") == 4, _n(lg, a, "w34"))
	lg.end_battle(0)


# ---- 57 龙马 ----
func _breath() -> void:
	var h := _hero("w57")
	var lg: XBattleLogic = h[0]
	var a: XActor = h[1]
	var e0: XEnemy = lg.enemies[0]
	for id in [2118, 2121, 2124, 2125]:
		_pin_rows(id, "follow", func(_r): return 1.0)
	# 差一步：存 1 层放收势招（自己加一层＝2）不出刀；原生追加几率拨满也不出
	_set_n(lg, a, "w57", 1)
	var logs := _go(lg, a, 2125)
	_check("w57_two_no_cut", _actions(logs, a, 5310) == 0 and _n(lg, a, "w57") == 2, _n(lg, a, "w57"))
	# 先加再判：存 2 层放收势招＝3 层，出一刀用 3
	_next_turn(lg)
	logs = _go(lg, a, 2125)
	_check("w57_three_cut", _actions(logs, a, 5310) == 1 and _n(lg, a, "w57") == 0, [_actions(logs, a, 5310), _n(lg, a, "w57")])
	_next_turn(lg)
	_set_n(lg, a, "w57", 4)
	logs = _go(lg, a, 2124)
	_check("w57_five_leaves_two", _actions(logs, a, 5310) == 1 and _n(lg, a, "w57") == 2, _n(lg, a, "w57"))
	# 六层：双倍、全用
	_next_turn(lg)
	_set_n(lg, a, "w57", 5)
	logs = _go(lg, a, 2125)
	_check("w57_six_full", _actions(logs, a, 5310) == 1 and _n(lg, a, "w57") == 0 and _has_text(logs, "全力出刀"), _texts(logs))
	# 每回合一次：同回合再满也不出，层数留着
	_set_n(lg, a, "w57", 6)
	logs = _go(lg, a, 2125)
	_check("w57_once_per_turn", _actions(logs, a, 5310) == 0 and _n(lg, a, "w57") == 6)
	# 非收势招满层不出刀
	_next_turn(lg)
	logs = _go(lg, a, 2118)
	_check("w57_other_no_cut", _actions(logs, a, 5310) == 0 and _n(lg, a, "w57") == 6)
	# 主目标已倒：落空，层数照用
	_next_turn(lg)
	_kill(e0)
	logs = _root(lg, a, 2125, e0)
	_check("w57_dead_target", _actions(logs, a, 5310) == 0 and _n(lg, a, "w57") == 0, _texts(logs))
	_fresh(lg)
	# 满层被单体招打中散一层；每回合一层；不满不散；全体招、没打中不散
	_next_turn(lg)
	_set_n(lg, a, "w57", 6)
	var multi := 2729  # 随便一个打全体的招（scope 2）
	_root(lg, e0, 1, a)
	_check("w57_missed_keeps", _n(lg, a, "w57") == 6)
	_root(lg, e0, multi, a, [a])
	_check("w57_all_target_keeps", int(XDB.rec("Skills", multi).scope) == 2 and _n(lg, a, "w57") == 6, multi)
	_root(lg, e0, 1, a, [a])
	_check("w57_hit_loses_one", _n(lg, a, "w57") == 5)
	_set_n(lg, a, "w57", 6)
	_root(lg, e0, 1, a, [a])
	_check("w57_loss_once_per_turn", _n(lg, a, "w57") == 6)
	_next_turn(lg)
	_set_n(lg, a, "w57", 5)
	_root(lg, e0, 1, a, [a])
	_check("w57_not_full_keeps", _n(lg, a, "w57") == 5)
	# 关条目：原生追加照掷
	_off("w57")
	_next_turn(lg)
	logs = _go(lg, a, 2125)
	_check("w57_off_native", _actions(logs, a, 5310) == 1, _actions(logs, a, 5310))
	_restore()
	lg.end_battle(0)


# ---- 61 町甄 ----
func _leopard() -> void:
	var h := _hero("w61")
	var lg: XBattleLogic = h[0]
	var a: XActor = h[1]
	var e0: XEnemy = lg.enemies[0]
	var logs := _go(lg, a, 5525)
	_check("w61_no_native", _actions(logs, a, 5526) == 0 and _n(lg, a, "w61") == 1, _actions(logs, a, 5526))
	_go(lg, a, 5525)
	_check("w61_once_per_turn", _n(lg, a, "w61") == 1)
	_next_turn(lg)
	_go(lg, a, 5525)
	_check("w61_two", _n(lg, a, "w61") == 2)
	# 满两只再存：份数不变，改回自己 TP；同一回合第二次不再回；TP 满了不提示、不超上限；没满时存只加份数
	var over := int(XTianqiWeakStock.spec("w61").over_tp)
	var tps := []
	for full in [true, false]:   # 戴着满 2 只／1 只各放一次同一招，差的就是溢出那份
		_set_n(lg, a, "w61", 2 if full else 1)
		_next_turn(lg)
		a.tp = 0.0
		logs = _go(lg, a, 5525)
		tps.append(a.tp)
		_check("w61_over_text_%s" % full, _has_text(logs, "雪豹已满，回复 %d 点 TP" % over) == full and _n(lg, a, "w61") == 2)
	_check("w61_over_tp", tps[0] - tps[1] == over, tps)
	_next_turn(lg)
	_go(lg, a, 5525)
	a.tp = 0.0
	logs = _go(lg, a, 5525)
	_check("w61_over_once_per_turn", not _has_text(logs, "雪豹已满"))
	tps.clear()
	for full in [true, false]:   # TP 本来就满：满 2 只和 1 只放完 TP 一样，不多不少
		_set_n(lg, a, "w61", 2 if full else 1)
		_next_turn(lg)
		a.tp = a.max_tp()   # _go 会把 TP 拨回 100，这里走不真打的一根
		logs = _root(lg, a, 5525, e0)
		tps.append(a.tp)
		_check("w61_over_capped_text_%s" % full, not _has_text(logs, "雪豹已满"))
	_check("w61_over_capped", tps[0] == tps[1], tps)
	# 队友放瑞克五代：不存
	var ally: XActor = lg.state.actor(1)
	_set_n(lg, a, "w61", 1)
	_next_turn(lg)
	_learn(ally, [5525])
	_go(lg, ally, 5525)
	_check("w61_ally_no_gain", _n(lg, a, "w61") == 1)
	# 雾蕴杀意是每段 10%，出手前钉成必中再比（T952：原来靠种子恰好两次都中）
	var fog: Dictionary = XDB.rec("Skills", 5517)
	var fog_note := str(fog.note)
	fog.note = fog_note.replace("<PushsubState0973: 10%>", "<PushsubState0973: 100%>")
	XActor.skills_touch()
	a.refresh_passive()
	_check("w61_fog_pinned", a.passive_cache().pushSelfStates.any(func(r): return int(r.stateId) == 973 and float(r.probability) == 100.0), a.passive_cache().pushSelfStates)
	# 放：主招 1 次＋每份 1 次；TP 只付一次、雾蕴杀意只拿主招那一份
	_set_n(lg, a, "w61", 0)
	a.remove_state(973)
	_next_turn(lg)
	_go(lg, a, 5526)
	var base := [a.tp, a.is_state_affected(973), a.state_turns.get(973, -1)]
	_set_n(lg, a, "w61", 2)
	a.remove_state(973)
	_next_turn(lg)
	logs = _go(lg, a, 5526)
	_check("w61_release", _actions(logs, a, 5526) == 3 and _n(lg, a, "w61") == 0, _actions(logs, a, 5526))
	_check("w61_no_extra_tp_state", [a.tp, a.is_state_affected(973), a.state_turns.get(973, -1)] == base and not W.mutes(973), [base, a.tp, a.is_state_affected(973), a.state_turns.get(973, -1)])
	fog.note = fog_note
	XActor.skills_touch()
	a.refresh_passive()
	# 主目标已倒：作废、用掉、不换人
	_set_n(lg, a, "w61", 2)
	_kill(e0)
	logs = _root(lg, a, 5526, e0)
	_check("w61_dead_target", _actions(logs, a, 5526) == 0 and _n(lg, a, "w61") == 0)
	_fresh(lg)
	_off("w61")
	_next_turn(lg)
	logs = _go(lg, a, 5525)
	_check("w61_off_native", _actions(logs, a, 5526) == 1, _actions(logs, a, 5526))
	lg.end_battle(0)


# ---- 62 布兰博 ----
func _nails() -> void:
	var h := _hero("w62")
	var lg: XBattleLogic = h[0]
	var a: XActor = h[1]
	var e: Array = lg.enemies
	# 土锥每段 80%，并没了群山崩殒 +10%：关条目比开条目＝1.1/0.8
	var on := XTianqiSkills.formula(a, e[0], XDB.rec("Skills", 4506))
	_off("w62")
	var off := XTianqiSkills.formula(a, e[0], XDB.rec("Skills", 4506))
	_on("w62")
	_check("w62_cone_pct", on > 0.0 and absf(off / on - 1.1 / 0.8) < 0.01, [on, off])
	# 没打中不钉；每名敌人各算
	_root(lg, a, 4506, e[0])
	_check("w62_missed_no_nail", _n(lg, a, "w62") == 0)
	_go(lg, a, 4506, e[0])
	_go(lg, a, 4506, e[0])
	var l1 := _go(lg, a, 4506, e[1])
	_check("w62_per_enemy", _n(lg, a, "w62", e[0]) == 2 and _n(lg, a, "w62", e[1]) == 1, [_n(lg, a, "w62", e[0]), _n(lg, a, "w62", e[1]), l1.filter(func(l): return l is Dictionary and l.get("type") in ["action", "hit"]).map(func(l): return [l.type, l.get("skill", {}).get("id"), lg.enemies.find(l.get("target")), l.get("hp")]), e.map(func(x): return [x.hp, x.mhp, x.state_ids, x.hidden, x.immortal, lg.enemies.has(x)]), XTianqiWeakAffix.stock(lg, a, "w62").get("nails", {}).values(), _texts(l1)])
	_check("w62_not_state", XTianqiWeakAffix.badges(lg, e[1]) == ["土钉 1/3"] and XTianqiWeakAffix.badges(lg, a).is_empty())
	# 地裂术不埋不引
	_go(lg, a, 10713)
	_check("w62_rift_untouched", _n(lg, a, "w62", e[0]) == 2 and _n(lg, a, "w62", e[1]) == 1)
	# 山崩没打中：不引爆
	_root(lg, a, 10715, e[0])
	_check("w62_missed_no_blast", _n(lg, a, "w62", e[0]) == 2)
	# 山崩打 e0：引爆两枚（多两段），e1 的留着
	_next_turn(lg)
	var logs := _go(lg, a, 10715, e[0])
	_check("w62_blast", _seg(logs, a, 10715, e[0]) == 5 and _n(lg, a, "w62", e[0]) == 0 and _n(lg, a, "w62", e[1]) == 1 and _has_text(logs, "土钉引爆 ×2"), [_seg(logs, a, 10715, e[0]), _texts(logs)])
	# 敌人倒下：钉没了，复活也不留
	_set_n(lg, a, "w62", 3, e[1])
	_kill(e[1])
	_root(lg, a, 1, e[0])
	e[1].remove_state(1)
	e[1].hp = e[1].mhp
	_check("w62_dead_enemy_clears", _n(lg, a, "w62", e[1]) == 0)
	lg.end_battle(0)


# ---- 73 塞西莉 ----
func _meteors() -> void:
	var h := _hero("w73")
	var lg: XBattleLogic = h[0]
	var a: XActor = h[1]
	var e: Array = lg.enemies
	var logs := _go(lg, a, 2726)
	_check("w73_no_native", _actions(logs, a, 5121) == 0 and _n(lg, a, "w73") == 1)
	_go(lg, a, 2726)
	_check("w73_once_per_turn", _n(lg, a, "w73") == 1)
	# 先落再存：存 2 放寒风＝全体每人两段，之后存着 1
	_next_turn(lg)
	_set_n(lg, a, "w73", 2)
	logs = _go(lg, a, 2729)
	_check("w73_all", lg.enemies.all(func(x): return _seg(logs, a, 5121, x) == 2) and _n(lg, a, "w73") == 1, [lg.enemies.map(func(x): return _seg(logs, a, 5121, x)), _n(lg, a, "w73")])
	_next_turn(lg)
	_set_n(lg, a, "w73", 3)
	logs = _go(lg, a, 2735)
	_check("w73_rain_all", lg.enemies.all(func(x): return _seg(logs, a, 5121, x) == 3) and _n(lg, a, "w73") == 1)
	# 爆冰：只砸主目标
	_next_turn(lg)
	_set_n(lg, a, "w73", 3)
	logs = _go(lg, a, 2731, e[1])
	_check("w73_one", _seg(logs, a, 5121, e[1]) == 3 and _seg(logs, a, 5121, e[0]) == 0, lg.enemies.map(func(x): return _seg(logs, a, 5121, x)))
	# 碎冰只存不落
	_next_turn(lg)
	_set_n(lg, a, "w73", 2)
	logs = _go(lg, a, 2726)
	_check("w73_shard_only_gain", _actions(logs, a, 5121) == 0 and _n(lg, a, "w73") == 3)
	# 爆冰时主目标已倒：作废、用掉、不换人；这一颗照存
	_next_turn(lg)
	_kill(e[0])
	logs = _root(lg, a, 2731, e[0])
	_check("w73_dead_target", _actions(logs, a, 5121) == 0 and _n(lg, a, "w73") == 1, _n(lg, a, "w73"))
	_fresh(lg)
	_off("w73")
	_next_turn(lg)
	logs = _go(lg, a, 2726)
	_check("w73_off_native", _actions(logs, a, 5121) == 1, _actions(logs, a, 5121))
	lg.end_battle(0)


# ---- 75 智甚 ----
func _stars() -> void:
	var h := _hero("w75")
	var lg: XBattleLogic = h[0]
	var a: XActor = h[1]
	var e0: XEnemy = lg.enemies[0]
	# 掷出十星：当场还是七星闪，三颗存着，不接闪流月明
	_stars_roll(3)
	var logs := _go(lg, a, 2684)
	_check("w75_store", _actions(logs, a, 2684) == 1 and _actions(logs, a, 5126) == 0 and _actions(logs, a, 5130) == 0 and _n(lg, a, "w75") == 3, _n(lg, a, "w75"))
	# TP 照这次掷出的结果收（现行掷出八星以上不收）
	_check("w75_tp_as_rolled", a.tp >= 100.0 - 0.01, a.tp)
	_stars_roll(0)
	_next_turn(lg)
	_go(lg, a, 2684)
	_check("w75_tp_plain", a.tp < 100.0 and _n(lg, a, "w75") == 3, a.tp)
	# 没灵光不放；带灵光：七段＋3＝十星闪那一招，接闪流月明；这次新掷的 1 颗照存
	_next_turn(lg)
	a.add_state(10811)
	_stars_roll(1)
	logs = _go(lg, a, 2684)
	_check("w75_release", _actions(logs, a, 5126) == 1 and _actions(logs, a, 2684) == 0 and _actions(logs, a, 5130) == 1 and _n(lg, a, "w75") == 1, [_actions(logs, a, 5126), _actions(logs, a, 5130), _n(lg, a, "w75")])
	# 八星那次不接闪流月明
	_next_turn(lg)
	_stars_roll(0)
	if not a.is_state_affected(10811):
		a.add_state(10811)
	logs = _go(lg, a, 2684)
	_check("w75_eight_no_moon", _actions(logs, a, 5124) == 1 and _actions(logs, a, 5130) == 0 and _n(lg, a, "w75") == 0)
	# 没打中：不存；放出去的不退
	_next_turn(lg)
	_set_n(lg, a, "w75", 2)
	_stars_roll(3)
	var sk := XDB.rec("Skills", 2684)
	if not a.is_state_affected(10811):
		a.add_state(10811)
	XTianqiWeakAffix.root_begin(lg, a, sk)
	var form: Dictionary = XTianqiSkills.change_to(lg, a, sk)
	XTianqiWeakAffix.root_skill(lg, form)
	XTianqiWeakAffix._frame(lg).main = e0
	XTianqiWeakAffix.root_end(lg)
	_check("w75_missed", int(form.id) == 5125 and _n(lg, a, "w75") == 0, [form.id, _n(lg, a, "w75")])
	# 两种怒目金刚：整条不生效
	for ban in [6907, 6908]:
		_learn(a, [ban])
		_check("w75_ban_%d" % ban, not W.ready(lg, a, "w75") and XTianqiWeakAffix.proj_of(a, 2684, lg.state).is_empty())
		a.forget_skill(ban)
	# 关条目：掷出什么当场打什么
	_off("w75")
	_next_turn(lg)
	_stars_roll(3)
	logs = _go(lg, a, 2684)
	_check("w75_off_native", _actions(logs, a, 5126) == 1 and _actions(logs, a, 5130) == 1)
	_restore()
	lg.end_battle(0)


# ---- 西游档：条目全开、本人装着，也和没有这套一样 ----
func _xiyou_zero() -> void:
	for key in KEYS:
		var h := _hero(key)
		var lg: XBattleLogic = h[0]
		var a: XActor = h[1]
		var tq = lg.state.flags.get("tianqi")
		lg.state.flags.erase("tianqi")
		var cands := [[XDB.rec("Skills", 5310), 1.0]]
		_check(key + "_xiyou_off", XTianqiWeakAffix.active_keys(lg, a).is_empty() and is_same(W.mask(lg, a, cands), cands) and W.holder(lg, key) == null and XTianqiWeakCard.card_rows(a.equips[0]).is_empty() and XTianqiWeakCard.book_lines(a.actor_id).is_empty() and XTianqiWeakAffix.proj_of(a, WHO[key].gain, lg.state).is_empty() and is_same(W.star_form(lg, a, XDB.rec("Skills", 2684), XDB.rec("Skills", 5126)), XDB.rec("Skills", 5126)))
		lg.state.flags["tianqi"] = tq
		lg.end_battle(0)
