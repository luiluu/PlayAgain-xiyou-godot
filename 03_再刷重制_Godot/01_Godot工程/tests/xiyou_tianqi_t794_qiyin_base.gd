extends Node
## T794：七印装备只借原版底号，按底号换备注的两层视图（XTianqiGear.elem_amp_view、XTianqiSkills.gear_view）不认它们。
## 1 全部七印武器（13 把，「不立文字」12 类各一）、7 套 6 件、神器：进战斗的视图和面板同一组八项、没有底子原版的增伤；
## 2 穿上身：攻防真加到能力值里，战斗中、存读档后都对；3 底号换成没有改写表的那个，能力值一样；
## 4 普通装备、专属武器刻印照旧走视图；开关关掉回到修前；西游档零改动。

const TestEnv = preload("res://tests/xiyou_test_env.gd")
var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _state(tianqi := true) -> XState:
	var lineup: Array = XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id)).slice(0, 5)
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "jianxian", lineup)
		XTianqi.take_pending()
		s.flags.tianqi["line"] = "war"
	else:
		s = XState.new()
	XState.current = s
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	s.members()[0].keep_unequippable = true
	s.members()[0].change_level_mv(80)
	return s


func _put(a: XActor, slot: int, it) -> void:
	a.equips[slot] = it
	a.param_mark_dirty()
	a.refresh_passive()
	a.read_touch()


func _make(desc: Dictionary) -> Dictionary:
	return XTianqiQiyinEquip.make(desc, "jianxian", XRandomStream.create("5a5a5a5a5a5a5a5a", "t794"))


## 全部七印件：[{id, item, slot}]
func _all() -> Array:
	var out := []
	for w in XTianqiQiyinGear.weapons():
		for t in XTianqiQiyinGear.weapon_types():
			if t.get("wtype_id") == null or w.type != null and str(t.key) != str(w.type):
				continue
			for real in [false, true]:
				out.append({"id": "%s.%s.%s" % [w.key, t.key, real], "slot": 0, "item": _make({"kind": "weapon", "seal": w.seal, "wtype": t.name, "true_seal": real})})
	for seal in XTianqiQiyinGear.seal_keys():
		for p in XTianqiQiyinGear.set_of(seal).pieces:
			out.append({"id": "%s.%s" % [seal, p.part], "slot": int(p.etype) - 1, "item": _make({"kind": "set", "seal": seal, "part": p.part})})
	for k in XTianqiQiyinGear.artifacts():
		out.append({"id": "artifact." + str(k.key), "slot": XTianqiGear.ARTIFACT - 1, "item": _make({"kind": "artifact", "key": k.key})})
	return out


func _params(a: XActor) -> Array:
	return range(8).map(func(i): return a.param(i))


func _run() -> void:
	XMessageBox.auto = true
	seed(794)
	TestEnv.isolate("xiyou_tianqi_t794")
	var s := _state()
	var a: XActor = s.members()[0]
	var all := _all()
	var bad_made := []
	var bad_view := []
	var bad_amp := []
	var bad_worn := []
	var bad_base := []
	var bad_save := []
	var old_hit := {}
	for r in all:
		var it: Dictionary = r.item
		if it.is_empty():
			bad_made.append(r.id)
			continue
		s.register_gear(it)
		var v: Dictionary = XTianqiGear.stat_list([it])[0]
		var panel := XTianqiGear.effective_params(it)
		if XTianqiGear.effective_params(v) != panel or v.get("meta") != it.meta:
			bad_view.append([r.id, panel, XTianqiGear.effective_params(v)])
		if str(v.get("note", "")).contains("Element Amplify") or (v.get("yep", {}) as Dictionary).has("elementAmplify") or v.has("_tq_ea_amp"):
			bad_amp.append(r.id)
		if not str(r.id).begins_with("artifact."):
			XTianqiGear.QIYIN_OWN_NOTE = false
			var o: Dictionary = XTianqiGear.stat_list([it])[0]
			if XTianqiGear.effective_params(o) != panel:
				old_hit["%s:%d" % [it.kind, int(it.base)]] = true
			XTianqiGear.QIYIN_OWN_NOTE = true
			# 没有词条、没有套装件数差别时，身上攻防＝没穿＋面板（只摘词条，印记留着）
			var plain := it.duplicate(true)
			plain.qiyin["affixes"] = []
			plain.instanceId = str(it.instanceId) + "_p"
			_put(a, r.slot, null)
			var none := range(8).map(func(i): return a._param_plus(i))
			_put(a, r.slot, plain)
			var worn := range(8).map(func(i): return a._param_plus(i))
			var pp := XTianqiGear.effective_params(plain)
			# 生命、魔法两项各有自己的换算，这里只对攻防魔双防敏运
			if range(2, 8).any(func(i): return absf(worn[i] - none[i] - float(pp[i])) > 1.0):
				bad_worn.append([r.id, none, worn, pp])
			# 底号换成没有改写表的那个，能力值一样
			_put(a, r.slot, it)
			var p1 := _params(a)
			var twin := it.duplicate(true)
			twin.base = 1900 if it.kind == "weapon" else 4384
			twin.instanceId = str(it.instanceId) + "_t"
			_put(a, r.slot, twin)
			if _params(a) != p1:
				bad_base.append([r.id, p1, _params(a)])
			_put(a, r.slot, null)
		# 存读档
		var back: Dictionary = JSON.parse_string(JSON.stringify(it))
		var bv: Dictionary = XTianqiGear.stat_list([back])[0]
		if range(8).any(func(i): return float(XTianqiGear.effective_params(bv)[i]) != float(panel[i])):  # JSON 读回来整数变小数，按数值比
			bad_save.append(r.id)
	_check("made_%d" % all.size(), bad_made.is_empty() and all.size() == 12 * 2 + 12 * 2 + 42 + XTianqiQiyinGear.artifacts().size(), bad_made)
	_check("view_same_as_panel", bad_view.is_empty(), bad_view.slice(0, 3))
	_check("no_base_amp", bad_amp.is_empty(), bad_amp.slice(0, 5))
	_check("worn_is_panel", bad_worn.is_empty(), bad_worn.slice(0, 2))
	_check("base_number_irrelevant", bad_base.is_empty(), bad_base.slice(0, 2))
	_check("json_roundtrip", bad_save.is_empty(), bad_save)
	var keys := old_hit.keys()
	keys.sort()
	_check("switch_off_old", keys == ["armor:4102", "armor:4531", "armor:4532", "armor:4533", "armor:4534", "weapon:1107", "weapon:1411", "weapon:1892", "weapon:1903", "weapon:1904", "weapon:1905", "weapon:1907", "weapon:1908", "weapon:2003", "weapon:2004"], keys)
	_battle(s, a)
	_kept()
	_west()
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		if not x.passed:
			print("FAIL ", x.name, " ", x.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 整套穿上：战斗里的能力值＝进战斗前的面板；存读档后一样；修前修后差很多
func _battle(s: XState, a: XActor) -> void:
	for p in XTianqiQiyinGear.set_of("hong").pieces:
		var it := _make({"kind": "set", "seal": "hong", "part": p.part})
		s.register_gear(it)
		_put(a, int(p.etype) - 1, it)
	var w := _make({"kind": "weapon", "seal": "hong", "wtype": "剑"})
	s.register_gear(w)
	_put(a, 0, w)
	var panel := _params(a)
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	var u = lg.actors.filter(func(x): return x.actor_id == a.actor_id)[0]
	var in_battle := _params(u)
	lg.end_battle(0)
	# 开战有全队加成（红印），所以拿「底号换成没有改写表的」同一身装备再打一场对照：战斗里的八项要一样
	var keep := a.equips.duplicate()
	for i in a.equips.size():
		if a.equips[i] is Dictionary and XTianqiGear.borrowed_base(a.equips[i]):
			var t: Dictionary = a.equips[i].duplicate(true)
			t.base = 1900 if t.kind == "weapon" else 4384
			t.instanceId = str(t.instanceId) + "_b"
			_put(a, i, t)
	var lg2 := XBattleLogic.new()
	lg2.setup(2, s)
	var twin_battle := _params(lg2.actors.filter(func(x): return x.actor_id == a.actor_id)[0])
	lg2.end_battle(0)
	for i in keep.size():
		_put(a, i, keep[i])
	_check("battle_atk", in_battle == twin_battle and in_battle[2] >= panel[2], [panel, in_battle, twin_battle])
	var b := XState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	XState.current = b
	var ba: XActor = b.actor(a.actor_id)
	ba.keep_unequippable = true
	ba.read_touch()
	_check("save_worn", _params(ba) == _params(a), [_params(a), _params(ba)])
	XState.current = s
	XTianqiGear.QIYIN_OWN_NOTE = false
	a.param_mark_dirty()
	a.read_touch()
	var old := _params(a)
	XTianqiGear.QIYIN_OWN_NOTE = true
	a.param_mark_dirty()
	a.read_touch()
	_check("old_lower", old[2] < panel[2] - 3000.0, [old, panel])
	print("T794_SET 修前 ", old, " 修后 ", panel)


## 普通装备、刻印照旧走视图
func _kept() -> void:
	for id in [1903, 1908, 1842]:
		var n := XGear.template("weapon", id)
		var v: Dictionary = XTianqiGear.stat_list([n])[0]
		_check("plain_view_kept.%d" % id, v.has("_tq_ea_view"), v.get("note"))
	var e := XGear.template("weapon", 1904)
	e.qiyin = {"kind": "engrave", "seal": "bai", "key": "x"}
	_check("engrave_not_borrowed", not XTianqiGear.borrowed_base(e))
	_check("plain_gear_view_kept", not is_same(XTianqiSkills.gear_view(e), e))


func _west() -> void:
	var it := _make({"kind": "weapon", "seal": "hong", "wtype": "剑"})
	var s := _state(false)
	var n := XGear.template("weapon", 1903)
	var on := [XTianqiGear.stat_list([n]), XTianqiGear.stat_list([it])]
	XTianqiGear.QIYIN_OWN_NOTE = false
	var off := [XTianqiGear.stat_list([n]), XTianqiGear.stat_list([it])]
	XTianqiGear.QIYIN_OWN_NOTE = true
	_check("west_same", on == off and is_same(on[0][0], n) and is_same(on[1][0], it) and s != null)
