extends Node
## T839 法宝浸染打开总开关专项（D472，Kyo 12-17 稳档打开）：
## 1 默认开；2 西游档零改动；3 证道通关自选覆盖全开放名册，逐人验证本命入队。
## 4 旧启封档（开关关时存的）打开后读档不丢、不重复发、不顶掉玩家已穿的法宝，再关回去不坏档；
## 7 升阶保住宝珠和出售锁定（返修）：逐个种子开档，凑够带孔的旧件，镶满真宝珠再升；孔数取两件里多的，宝珠照原孔位全跟过去；孔数超上限的异常旧件，多的退回背包；
## 5 奈叶铁匠升阶 4572→4574（XTianqiJinranForge）：30 层／60 级／异源门槛，升后本命、品阶、词条、法宝等级保住，穿着就换上；强化件不上架。

const J := preload("res://modes/xiyou/core/tianqi_jinran.gd")
const F := preload("res://modes/xiyou/core/tianqi_jinran_forge.gd")
var results: Array = []


class ForgeDialog extends RefCounted:
	var choices: Array = []
	var text: Array = []

	func show_text_with_choices(_face: String, _index: int, lines: Array, options: Array, _cancel: int) -> int:
		text.append_array(lines)
		choices.append(options)
		return 1 if choices.size() == 1 else 0

	func show_text(_face: String, _index: int, lines: Array) -> void:
		text.append_array(lines)


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _new(lineup: Array, difficulty := "jianxian") -> XState:
	var s := XTianqi.start_new_game(3, difficulty, lineup)
	XTianqi.take_pending()
	for id in lineup:
		_join(s, int(id))
	s.map_id = 0
	XState.current = s
	return s


func _join(s: XState, id: int) -> void:
	XState.current = s
	s.add_actor(id)
	XTianqi.wear_left(s, id)


func _save(s: XState) -> Dictionary:
	return JSON.parse_string(JSON.stringify(s.to_dict()))


func _reload(d: Dictionary) -> XState:
	var s := XState.from_dict(JSON.parse_string(JSON.stringify(d)))
	XState.current = s
	return s


func _owned(s: XState) -> Array:
	return J._owned(s)


func _marked(s: XState, id: int) -> Array:
	var bases := J.legal_bases(id)
	return _owned(s).filter(func(e): return bases.has(int(e.get("base", 0))) and e.get(J.FIELD) is Dictionary)


func _worn(s: XState, id: int, item) -> bool:
	return item != null and s.actor(id).raw_equip_list().any(func(e): return is_same(e, item))


func _count_legal(s: XState, id: int) -> int:
	var bases := J.legal_bases(id)
	return _owned(s).filter(func(e): return str(e.get("kind", "")) == "armor" and bases.has(int(e.get("base", 0)))).size()


func _slot_of(a: XActor, item) -> int:
	for i in range(a.equips.size()):
		if is_same(a.equips[i], item):
			return i
	return -1


func _roster() -> Array:
	var ids := []
	for t in [XTier.WEAK, XTier.STRONG, XTier.SUPER]:
		for id in XTianqiSkills.ids(t, true):
			if not XTianqi._disabled(int(id)) and not ids.has(int(id)):
				ids.append(int(id))
	if not ids.has(XGojo.ACTOR):
		ids.append(XGojo.ACTOR)
	ids.sort()
	return ids


func _snapshot(value) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(value)))


func _generic_fabao() -> int:
	for r in XDB.table("Armors"):
		if r is Dictionary and r.get("meta", {}).has("Magic Weapon") and str(r.meta.get("req_actors", "")).strip_edges() == "" \
				and str(r.get("name", "")) != "" and int(r.get("meta", {}).get("req_level", 0)) <= 1:
			return int(r.id)
	return 0


func _run() -> void:
	XMessageBox.auto = true
	XTestMode.unlock_override = "user://test_tianqi_jinran_t839_no_unlock"
	XGojo.unlock_override = 1
	var prev_override := J.material_override

	# ---- 1 默认开（T839：打开 ENABLED） ----
	_check("1_default_on", J.ENABLED == true)
	J.ENABLED = true

	# ---- 2 西游档：铁匠不拦、不绑 ----
	var sy := XState.new_game_blank()
	XState.current = sy
	sy.add_actor(108)
	_check("2_xiyou_untouched", not J.on(sy) and not F.intercepts(sy, F.MAP, F.EVENT_ID) and F.offers(sy).is_empty()
		and _owned(sy).all(func(e): return not e.has(J.FIELD)) and not sy.flags.has("tianqi"))

	# ---- 3 全开放名册：真实入队口实跑 ----
	var bad := []
	var picks := []
	var waiting_for_wear := []
	# 铁匠原高难度商店比基础页多出的专属件，奈叶单列在第 5 组。
	var forge_roster := {93: 4528, 96: 4558, 100: 4559, 101: 4560, 102: 4564, 104: 3550, 106: 4554, 107: 4571,
		109: 4573, 115: 4561, 117: 4556, 118: 4565, 119: 4566, 120: 4567, 122: 4575, 123: 4576,
		124: 4557, 127: 4562, 128: 4563, 129: 4568, 130: 4569, 131: 4570}
	var received_at_forge := []
	for id in _roster():
		var s := _new([], "zhengdao")
		s.set_variable(20, 31)
		s.flags.tianqi["draws"] = 4  # 证道第 5 次通关招募，正式规则全档自选
		var drawn := XTianqi.take_draw(s, id)
		var row := J.benming_row(id)
		if not drawn or not s.party.has(id):
			bad.append({"id": id, "why": "没入队"})
			continue
		if row.has("pick"):
			var choices := J.pick_options(s, id)
			if J.bound_item(s, id) != null or choices.size() != (row.pick as Array).size():
				bad.append({"id": id, "why": "自选"})
				continue
			if J.pick(s, id, int(forge_roster.get(id, choices[0]))).has("error"):
				bad.append({"id": id, "why": "自选失败"})
				continue
			picks.append(id)
		var it = J.bound_item(s, id)
		var m := _marked(s, id)
		var worn_or_retry: bool = it != null and (_worn(s, id, it) or (J._retry.get(id, []) as Array).has(str(it.get("instanceId", ""))))
		if it == null or m.size() != 1 or not worn_or_retry:
			bad.append({"id": id, "bound": it != null, "marked": m.size(), "worn": _worn(s, id, it), "drawn": drawn})
			continue
		if not _worn(s, id, it):
			waiting_for_wear.append(id)
		if int(forge_roster.get(id, 0)) == int(it.base):
			received_at_forge.append(id)
	print("T839_ROSTER=", JSON.stringify({"count": _roster().size(), "picks": picks, "waiting_for_wear": waiting_for_wear, "forge": received_at_forge}))
	_check("3_roster_real_join", bad.is_empty(), bad)
	_check("3_forge_roster", received_at_forge == forge_roster.keys(), received_at_forge)

	# ---- 4 旧启封档：开关关时存的，玩家穿着通用法宝 ----
	var gen := _generic_fabao()
	J.ENABLED = false
	var weak: Array = XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id) \
		and J.benming_row(int(id)).has("base") and not J.benming_row(int(id)).has("side") and not J.benming_row(int(id)).has("up") \
		and XTianqi.horn_gifts(int(id)).gear.is_empty())
	var oid := int(weak[0])
	var so := _new([oid])
	so.gain_gear("armor", gen, 1)
	var gi: Dictionary = so.gear[so.gear.size() - 1]
	var oa := so.actor(oid)
	var wore_gen := XTianqi._wear_items(so, oa, [gi]).is_empty() and _worn(so, oid, gi)
	var old_save := _save(so)
	J.ENABLED = true
	var l1 := _reload(old_save)
	var b1 = J.bound_item(l1, oid)
	var gen_still := l1.actor(oid).raw_equip_list().any(func(e): return int(e.get("base", 0)) == gen)
	_check("4_old_load_binds_bag", gen != 0 and wore_gen and b1 != null and not _worn(l1, oid, b1) and _count_legal(l1, oid) == 1,
		[gen, wore_gen, b1 != null])
	_check("4_old_load_keeps_worn", gen_still)
	var l2 := _reload(_save(l1))
	var l3 := _reload(_save(l2))
	_check("4_no_duplicate_on_reload", _count_legal(l3, oid) == 1 and str(J.bound_item(l3, oid).instanceId) == str(b1.instanceId))
	# 再关回去：读档不坏、不改装备、本命锁解除；再开还是同一件
	J.ENABLED = false
	var off := _reload(_save(l3))
	var off_ok := off.party.has(oid) and _count_legal(off, oid) == 1 and J.bound_item(off, oid) == null \
		and off.actor(oid).raw_equip_list().any(func(e): return int(e.get("base", 0)) == gen) \
		and _owned(off).filter(func(e): return e.has(J.FIELD)).all(func(e): return not J.is_benming(off, e))
	var off_save := _save(off)
	J.ENABLED = true
	var on2 := _reload(off_save)
	_check("4_off_roundtrip", off_ok and _count_legal(on2, oid) == 1 and J.bound_item(on2, oid) != null
		and str(J.bound_item(on2, oid).instanceId) == str(b1.instanceId)
		and on2.actor(oid).raw_equip_list().any(func(e): return int(e.get("base", 0)) == gen))
	# 旧档本命已穿着：开开关后穿着的那件就是本命，不另发
	J.ENABLED = false
	var sw := _new([oid])
	sw.gain_gear("armor", int(J.benming_row(oid).base), 1)
	var wi: Dictionary = sw.gear[sw.gear.size() - 1]
	XTianqi._wear_items(sw, sw.actor(oid), [wi])
	var wsave := _save(sw)
	J.ENABLED = true
	var wl := _reload(wsave)
	_check("4_old_worn_benming_reused", _count_legal(wl, oid) == 1 and _worn(wl, oid, J.bound_item(wl, oid)))

	# ---- 5 奈叶铁匠升阶 ----
	J.material_override = 0
	var mid := J.material_id()
	var fr := F.row(108)
	_check("5_forge_row", int(fr.get("from", 0)) == 4572 and int(fr.get("to", 0)) == 4574 and int(fr.get("floor", 0)) == 30
		and J.benming_row(108).get("up", []).has(4574.0) and mid > 0)
	var sn := _new([108])
	var nb = J.bound_item(sn, 108)
	_check("5_join_gets_4572", nb != null and int(nb.base) == 4572 and _worn(sn, 108, nb))
	_check("5_offer_in_tianqi", F.intercepts(sn, F.MAP, F.EVENT_ID) and F.offers(sn) == [108] and not F.intercepts(sn, F.MAP, 11)
		and not F.intercepts(sn, 4, F.EVENT_ID))
	# 门槛：层数 → 等级 → 材料
	sn.set_variable(20, 30)  # 打过 29 层
	var e_floor := str(F.check(sn, 108).get("error", ""))
	sn.set_variable(20, 31)
	sn.actor(108)._lv = 59
	var e_lv := str(F.check(sn, 108).get("error", ""))
	sn.actor(108)._lv = 60
	XActor.read_touch()
	sn.gain_item(mid, int(fr.cost) - 1)
	var e_mat := str(F.check(sn, 108).get("error", ""))
	var no_change := J.bound_item(sn, 108) != null and int(J.bound_item(sn, 108).base) == 4572 and sn.item_count(mid) == int(fr.cost) - 1
	_check("5_gates", e_floor.contains("30") and e_lv.contains("60") and e_mat.contains("异源") and no_change, [e_floor, e_lv, e_mat])
	sn.gain_item(mid, 1)
	# 摆出进度：浸到第 3 阶（异态，两格词条）＋法宝等级
	var old: Dictionary = J.bound_item(sn, 108)
	old[J.FIELD].tier = 3
	old[J.FIELD].slots[1] = {"key": str(J.base_pool(2)[0]), "tone": "dan"}
	old[J.FIELD].res["4"] = 2
	old[J.FIELD].wash_marks = 1
	XMagicWeapon.gain_exp(old, 5000.0, null)
	var lv0 := XMagicWeapon.level_of(old)
	var jr0 := _snapshot(old[J.FIELD])
	var exp0 := XMagicWeapon.exp_of(old)
	var old_iid := str(old.instanceId)
	var smith := MVEvent.new()
	smith.map_id = F.MAP
	smith.event_id = F.EVENT_ID
	var dialog := ForgeDialog.new()
	_check("5_hall_dispatch", XTianqiHall.intercepts(dialog, sn, smith.map_id, smith.event_id))
	await XTianqiHall.run_host(dialog, sn, smith)
	smith.free()
	var nw = J.bound_item(sn, 108)
	_check("5_upgrade_ok", nw != null and int(nw.base) == 4574 and str(nw.instanceId) != old_iid, dialog.text)
	_check("5_dialog", dialog.choices.size() == 2 and dialog.choices[0].has(F.label(108)) and dialog.choices[1].has("升阶")
		and dialog.text.any(func(line): return line.contains("词条")), dialog.text)
	_check("5_upgrade_keeps_progress", nw != null and _snapshot(nw[J.FIELD]) == jr0 and XMagicWeapon.level_of(nw) == lv0 and XMagicWeapon.exp_of(nw) == exp0,
		[lv0, XMagicWeapon.level_of(nw) if nw != null else -1])
	_check("5_upgrade_book", XActorBook.jinran_summary(108) == "%s · 异态" % XDB.rec("Armors", 4574).name)
	_check("5_upgrade_worn_old_gone", nw != null and _worn(sn, 108, nw) and _count_legal(sn, 108) == 1 and _marked(sn, 108).size() == 1
		and sn.item_count(mid) == 0 and J.is_benming(sn, nw))
	_check("5_no_more_offer", F.offers(sn).is_empty() and not F.intercepts(sn, F.MAP, F.EVENT_ID))
	var sl := _reload(_save(sn))
	_check("5_upgrade_reload", J.bound_item(sl, 108) != null and int(J.bound_item(sl, 108).base) == 4574 and _count_legal(sl, 108) == 1
		and _snapshot(J.bound_item(sl, 108)[J.FIELD]) == jr0)
	# 同一份存档重来升阶：同来源键，出同一件
	var before_forge := _save(_prep_forge())
	var sa := _reload(before_forge)
	F.upgrade(sa, 108)
	var sb := _reload(before_forge)
	F.upgrade(sb, 108)
	var strip := func(it): var d: Dictionary = it.duplicate(true); d.erase("instanceId"); return JSON.stringify(d)
	_check("5_upgrade_reproducible", strip.call(J.bound_item(sa, 108)) == strip.call(J.bound_item(sb, 108)))
	# 本命在背包（没穿）：升完留在背包，不替玩家穿
	var sbag := _prep_forge()
	var ba := sbag.actor(108)
	XEquipment.change(sbag, ba, _slot_of(ba, J.bound_item(sbag, 108)), null)
	F.upgrade(sbag, 108)
	_check("5_upgrade_bag_stays_bag", J.bound_item(sbag, 108) != null and int(J.bound_item(sbag, 108).base) == 4574
		and not _worn(sbag, 108, J.bound_item(sbag, 108)) and _count_legal(sbag, 108) == 1)
	# 开关关：铁匠照原样
	J.ENABLED = false
	var soff := _prep_forge()
	_check("5_off_no_forge", not F.intercepts(soff, F.MAP, F.EVENT_ID) and F.check(soff, 108).has("error"))
	J.ENABLED = true
	# 强化件不上架：覆盖原页含强化件的高难度商店，也覆盖没有奈叶时的原商店入口。
	var sh := _new([108])
	var has_upgrade := func(g): return int(g[0]) == 2 and int(g[1]) == 4574
	var pages_with_upgrade := 0
	for page in XDB.map(F.MAP).events[F.EVENT_ID].pages:
		var goods: Array = page.list.filter(func(cmd): return int(cmd.code) in [302, 605]).map(func(cmd): return cmd.parameters)
		if goods.any(has_upgrade):
			pages_with_upgrade += 1
		var expected := goods.filter(func(g): return not has_upgrade.call(g))
		_check("5_qifeng_shop_goods", XTianqiTrim.shop_goods(sh, F.MAP, F.EVENT_ID, goods) == expected
			and XTianqiTrim.shop_goods(sy, F.MAP, F.EVENT_ID, goods) == goods
			and XTianqiTrim.shop_goods(sh, F.MAP, F.EVENT_ID - 1, goods) == goods)
	_check("5_shop_fixture_has_upgrade", pages_with_upgrade > 0)

	# J8 三件神话底本单列：用真实本命与实际生效面板比对四档系数。
	var mythic := _new([85, 92, 108], "zhengdao")
	mythic.set_variable(20, 37)
	mythic.actor(108)._lv = 80
	XActor.read_touch()
	mythic.gain_item(mid, int(fr.cost))
	_check("6_forge_mythic_source", F.upgrade(mythic, 108).has("ok"))
	for id in [85, 92, 108]:
		var item = J.bound_item(mythic, id)
		if not item is Dictionary:
			_check("6_mythic_%d" % id, false)
			continue
		item.level = XMagicWeapon.max_level_in(item, mythic)
		var view: Dictionary = XTianqiSkills.gear_view(item)
		var coeffs := []
		var hp := []
		for stage in range(1, 5):
			item[J.FIELD].tier = stage
			coeffs.append(J.item_coef_pct(view, 200, mythic))
			hp.append(XTianqiGear.fabao_param(view, 0))
		print("T839_MYTHIC=", JSON.stringify({"name": view.name, "coeffs": coeffs, "hp": hp}))
		_check("6_mythic_%d" % id, XQuality.grade(view) == 6 and coeffs == [200, 230, 260, 300]
			and hp[0] > 0.0 and absf(hp[3] - hp[0] * 1.5) <= 1.5)

	await _forge_keeps_gems()

	J.material_override = prev_override
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		if not x.passed:
			print("FAIL ", x.name, " ", JSON.stringify(x.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 奈叶入队、打过 30 层、60 级、异源够
func _prep_forge() -> XState:
	var s := _new([108])
	s.set_variable(20, 31)
	s.actor(108)._lv = 60
	XActor.read_touch()
	s.gain_item(J.material_id(), int(F.row(108).cost))
	return s


const GEM_SAMPLES := 14  # 至少验这么多件带孔的


func _gems_on(item: Dictionary) -> Array:
	var out := []
	for i in (item.get("augmentSlotItems", []) as Array).size():
		var g := XOrbs.gem_in_slot(item, i)
		if not g.is_empty():
			out.append(int(g.id))
	return out


## 这种孔能镶的宝珠：各类取一颗，同一件上不重类（同类镶不进）
func _gem_for(item: Dictionary, slot: int) -> int:
	var type := str(item.augmentSlots[slot]).to_upper().strip_edges()
	for g in XDB.table("Items"):
		if g is Dictionary and not XOrbs.spec(int(g.id)).is_empty() and (XOrbs.parse(g).types as Array).has(type) and XOrbs.can_attach(item, g, slot):
			return int(g.id)
	return 0


## 真镶（XOrbs.apply 扣背包里的），返回镶上的物品号
func _fill_gems(s: XState, item: Dictionary) -> Array:
	XOrbs.ensure(item)
	for i in XOrbs.slots(item).size():
		if not XOrbs.valid_slot(item, i):
			continue
		var id := _gem_for(item, i)
		if id > 0:
			s.gain_item(id, 1)
			XOrbs.apply(item, XDB.rec("Items", id), i, s)
	return _gems_on(item)


func _over_slots(item: Dictionary) -> void:
	item.augmentSlots = []
	for i in XOrbs.max_sockets(item) + 1:
		item.augmentSlots.append(XOrbs.socket_type(item))
	XOrbs.ensure(item)


func _forge_state(sd: int) -> XState:
	var s := XTianqi.start_new_game(3, "jianxian", [108])
	XTianqi.take_pending()
	s.orb_seed = sd
	_join(s, 108)
	s.map_id = 0
	XState.current = s
	s.set_variable(20, 31)
	s.actor(108)._lv = 60
	XActor.read_touch()
	s.gain_item(J.material_id(), int(F.row(108).cost))
	return s


func _forge_keeps_gems() -> void:
	var seen := 0
	var padded := 0  # 新件自己的孔比旧件少、靠补齐的
	var slot_bad := []
	var lost := []
	var lock_bad := []
	var stat_bad := []
	for sd in range(1, 121):
		var s := _forge_state(sd)
		var old: Dictionary = J.bound_item(s, 108)
		var gems := _fill_gems(s, old)
		if gems.is_empty():
			continue
		seen += 1
		var locked := seen % 2 == 1
		if locked:
			XItemMarks.toggle_lock(s, old)
		if seen % 3 == 0:  # 三件里一件放背包里升
			XEquipment.change(s, s.actor(108), _slot_of(s.actor(108), old), null)
		var in_bag := {}
		for id in gems:
			in_bag[id] = s.item_count(id)
		var held: Array = old.augmentSlotItems.duplicate()
		var res := F.upgrade(s, 108)
		var neu = J.bound_item(s, 108)
		if not res.has("ok") or neu == null or int(neu.base) != 4574:
			lost.append([sd, res])
			continue
		if int(res.gems_back) != 0 or (neu.augmentSlotItems as Array).slice(0, held.size()) != held or in_bag.keys().any(func(id): return s.item_count(id) != int(in_bag[id])):
			lost.append([sd, held, neu.augmentSlotItems, res.gems_back])
		# 同一个种子新件自己掷出几个孔
		var own := XOrbs.slots(J.make_for(_forge_state(sd), 108, 4574, "jinran|108|forge")).size()
		var n := XOrbs.slots(neu).size()
		if n != maxi(own, held.size()) or n > XOrbs.max_sockets(neu) or not range(n).all(func(i): return XOrbs.valid_slot(neu, i)):
			slot_bad.append([sd, held.size(), own, n])
		if own < held.size():
			padded += 1
		if XItemMarks.is_locked(s, neu) != locked:
			lock_bad.append(sd)
		# 镶上去的宝珠真生效：同一件干净新件照原孔位镶一遍，属性和特性一样
		var clean := _forge_state(sd)
		F.upgrade(clean, 108)
		var ref: Dictionary = J.bound_item(clean, 108)
		XOrbs.ensure(ref)
		for i in (neu.augmentSlotItems as Array).size():
			var g := XOrbs.gem_in_slot(neu, i)
			if not g.is_empty():
				XOrbs.install_to_slot(ref, g, i)
		if [neu.get("params"), neu.get("traits"), neu.get("yep")] != [ref.get("params"), ref.get("traits"), ref.get("yep")]:
			stat_bad.append(sd)
		if seen >= GEM_SAMPLES and padded > 0:
			break
	print("T839_GEMS=", JSON.stringify({"seen": seen, "padded": padded}))
	_check("7_gem_samples", seen >= GEM_SAMPLES and padded > 0 and padded < seen, [seen, padded])
	_check("7_slots_not_fewer", slot_bad.is_empty(), slot_bad)
	_check("7_gems_never_lost", lost.is_empty(), lost)
	_check("7_lock_follows", lock_bad.is_empty(), lock_bad)
	_check("7_gems_effective", stat_bad.is_empty(), stat_bad)
	# 异常旧件：孔数比部位上限多一个。多出来那颗退回背包
	# 要退回的宝珠背包放不下：不升，材料、旧件、宝珠、穿着都不动
	var sf := _forge_state(1)
	var of: Dictionary = J.bound_item(sf, 108)
	_over_slots(of)
	var gf := _fill_gems(sf, of)
	for id in gf:
		sf.gain_item(id, XOrbs.free_space(sf, id))
	var before := _snapshot(_save(sf).get("items"))
	var bag := sf.gear.size()
	var rf := F.upgrade(sf, 108)
	_check("7_full_bag_refuses", rf.has("error") and is_same(J.bound_item(sf, 108), of) and _gems_on(of) == gf and _worn(sf, 108, of)
		and sf.gear.size() == bag and _snapshot(_save(sf).get("items")) == before, rf)
	# 走铁匠对话：确认话讲清宝珠和锁定，成了以后说退回几颗；存读后宝珠还在
	var sd2 := _forge_state(1)
	_over_slots(J.bound_item(sd2, 108))
	var gd := _fill_gems(sd2, J.bound_item(sd2, 108))
	var talk := ForgeDialog.new()
	var ev := MVEvent.new()
	ev.map_id = F.MAP
	ev.event_id = F.EVENT_ID
	await XTianqiHall.run_host(talk, sd2, ev)
	ev.free()
	var says := func(w): return talk.text.any(func(l): return str(l).contains(w))
	_check("7_dialog_tells", says.call("锁定都留着") and says.call("宝珠孔不会变少") and says.call("孔位不足，1 颗宝珠退回背包")
		and talk.text.all(func(l): return str(l).count("\\n") <= 1), talk.text)
	var on2 := _gems_on(J.bound_item(sd2, 108))
	_check("7_over_cap_refunds_one", gd.size() == XOrbs.max_sockets(J.bound_item(sd2, 108)) + 1 and on2 == gd.slice(0, -1) and sd2.item_count(int(gd[-1])) == 1, [gd, on2])
	var rl := _reload(_save(sd2))
	_check("7_gems_after_reload", _gems_on(J.bound_item(rl, 108)) == on2 and gd.all(func(id): return rl.item_count(id) + on2.count(id) >= 1), [gd, on2])
