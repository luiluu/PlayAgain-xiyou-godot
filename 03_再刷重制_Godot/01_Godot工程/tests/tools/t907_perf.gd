extends Node
## 工具（不是专项）：T907 切行计时。40 件六词条不朽装，背包、装备页各连切 100 次；另量单次 card_data 和展开页拖动时每帧。
## 用法：godot --headless --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t907_perf.tscn [-- --parts]（--parts 另列建卡各段）
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const AFF := [["mmp", "normal"], ["mdf", "fine"], ["mhp", "perfect"], ["luk", "normal"], ["hrg", "fine"], ["cri", "normal"]]


func _ready() -> void:
	_run.call_deferred()


func _times(n: int, step: Callable) -> Array:
	var out := []
	for i in n:
		var t := Time.get_ticks_usec()
		step.call(i)
		out.append((Time.get_ticks_usec() - t) / 1000.0)
	return out


func _say(name: String, a: Array) -> void:
	var b := a.duplicate()
	b.sort()
	var top := range(a.size())
	top.sort_custom(func(x, y): return a[x] > a[y])
	print("PERF %s 均 %.2fms 中位 %.2fms 峰 %.2fms（%d 次；最慢的几次 %s）" % [name, a.reduce(func(x, y): return x + y) / a.size(), b[b.size() / 2], b[-1], a.size(), ", ".join(PackedStringArray(top.slice(0, 4).map(func(i): return "第%d %.1f" % [i, a[i]])))])


func _run() -> void:
	var kit := Kit.new("t907_perf")
	XConfig.ensure_loaded()
	XUiSkin.FORCE = true
	var s := Kit.new_game()
	XState.current = s
	s.gear.clear()
	s.party = [9]
	var a := s.actor(9)
	a.change_level(80)
	for i in range(1, XDB.table("Armors").size()):
		if s.gear.size() >= 40:
			break
		var t := XGear.template("armor", i)
		if t.is_empty() or XQuality.grade(t) != 5 or int(t.get("etypeId", 0)) != 4 or not a.can_equip(t):
			continue
		var it := XGear.create("armor", i, s)
		it["instanceId"] = "perf_%d" % i
		it["tianqi_affixes"] = AFF.map(func(x): return {"key": x[0], "tier": 4, "grade": x[1], "extra": {}})
		s.gear.append(it)
	print("PERF 件数 ", s.gear.size())
	if "--parts" in OS.get_cmdline_user_args():
		_say("套装表第一次", _times(1, func(_i): XTianqiGearCard.members(0)))
	var bag := XItemScene.new()
	add_child(bag)
	for k in 6:
		await get_tree().process_frame
	bag._cat = 3
	bag._refresh()
	bag._ok()
	bag._refresh()
	await get_tree().process_frame
	var n := maxi(bag.entries().size(), 1)
	_say("背包切行", _times(100, func(i): bag._index = (i + 1) % n; bag._refresh()))
	if "--parts" in OS.get_cmdline_user_args():
		var bk := bag.skin
		bk._syncing = true
		var go := func(i): bag._index = (i + 1) % n
		_say("  bag entries", _times(40, func(i): go.call(i); bag.entries()))
		_say("  bag windows", _times(40, func(i): go.call(i); for w in [bag.cat_win, bag.status_win, bag.list_win, bag.info_win, bag.actor_win, bag.bulk_win]: w.refresh()))
		_say("  bag help", _times(40, func(i): go.call(i); bag._update_help()))
		_say("  bag cats", _times(40, func(i): go.call(i); bk._sync_categories()))
		_say("  bag list", _times(40, func(i): go.call(i); bk._sync_list("list")))
		_say("  bag card", _times(40, func(i): go.call(i); bk._sync_card("list")))
	bag.queue_free()
	await get_tree().process_frame
	var page := XEquipScene.new()
	add_child(page)
	for k in 6:
		await get_tree().process_frame
	page._slot = a.equip_slots().find(4)
	page._mode = "item"
	page._cand_rev += 1
	page._item_index = 0
	page._refresh()
	await get_tree().process_frame
	var m := maxi(page.candidates().size(), 1)
	_say("装备页切行", _times(100, func(i): page._item_index = (i + 1) % m; page._refresh()))
	if "--parts" in OS.get_cmdline_user_args():
		var k := page.skin
		k._syncing = true
		_say("  env", _times(40, func(_i): k._read_env(a)))
		var mv := func(i): page._item_index = (i + 1) % m
		_say("  preview", _times(40, func(i): mv.call(i); k.preview_actor(a)))
		_say("  sync_list", _times(40, func(i): mv.call(i); k.preview_actor(a); k._sync_list(a)))
		_say("  sync_card", _times(40, func(i): mv.call(i); k.preview_actor(a); k._cache_compare(a, k.preview_actor(a)); k._sync_card(a)))
		_say("  compare", _times(40, func(i): mv.call(i); k.preview_actor(a); k._cache_compare(a, k.preview_actor(a))))
		_say("  help_card", _times(40, func(i): mv.call(i); page._update_help()))
		var tmp := range(m - 1).map(func(i): return XEquipment.preview(a, page._slot, page.candidates()[i].rec))
		_say("  冷 preview", _times(39, func(i): XActor.read_begin(); XEquipment.preview(a, page._slot, page.candidates()[i % (m - 1)].rec); XActor.read_end()))
		_say("  冷 一项能力", _times(39, func(i): XActor.read_begin(); tmp[i % (m - 1)].param(2); XActor.read_end()))
		_say("  冷 八项能力", _times(39, func(i): XActor.read_begin(); k.change_lines(a, tmp[i % (m - 1)], k._params_of(a)); XActor.read_end()))
		_say("  冷 技能等级", _times(39, func(i): XActor.read_begin(); XTianqiSkillText.change_rows(a, tmp[i % (m - 1)]); XActor.read_end()))
		_say("  冷 牌", _times(39, func(i): XSkinItemPage.card_data(page.candidates()[i % (m - 1)].rec, true, tmp[i % (m - 1)])))
		_say("  冷 宝珠", _times(39, func(i): XTianqiOrbSets.active_of(tmp[i % (m - 1)])))
		_say("  冷 词条比较", _times(39, func(i): XTianqiSkinShow.compare_affix_section(page._slot_item(), page.candidates()[i % (m - 1)].rec)))
		_say("  冷 双持", _times(39, func(i): XEquipment.dual_blocked(a, page._slot, page.candidates()[i % (m - 1)].rec); XEquipment.can_change(a, page._slot)))
		_say("  冷 dim", _times(39, func(i): XTianqiSkillText.dim_sections(a, page.candidates()[i % (m - 1)].rec, [])))
		_say("  sync_ring", _times(40, func(i): mv.call(i); k._sync_ring(a)))
	page.queue_free()
	await get_tree().process_frame
	_say("card_data", _times(80, func(i): XSkinItemPage.card_data(s.gear[i % s.gear.size()])))
	var g := XSkinGearDetail.new()
	add_child(g)
	g.size = Vector2(500, 300)
	g.set_data(s.gear[0], a, null, false)
	var fr := []
	for i in 40:
		g.scroll_by(6.0)
		g.queue_redraw()
		var t0 := Time.get_ticks_usec()
		await get_tree().process_frame
		fr.append((Time.get_ticks_usec() - t0) / 1000.0)
	_say("展开页拖动一帧", fr)
	if "--parts" in OS.get_cmdline_user_args():
		var L: Array = s.gear
		var C := XTianqiGearCard
		_say("  title 等", _times(40, func(i): XQuality.list_name(L[i % L.size()]); XGear.color(L[i % L.size()]); XQuality.label(L[i % L.size()], "armor")))
		_say("  dress", _times(40, func(i): C.dress({}, L[i % L.size()], a)))
		_say("  section_tags", _times(40, func(i): XHelpCard.section_tags(XHelpCard.detail_rows(L[i % L.size()], 300.0), L[i % L.size()])))
		_say("  _content", _times(40, func(i): XHelpCard._content(L[i % L.size()], "", false, false, false, true)))
		var push_in := func(it): return [XTianqiGear.stat_list([it])[0], XHelpCard.gear_note_views(it)]
		_say("  rx 空跑", _times(40, func(_i): for q in 200: C._rx("(?<=\\d%)、")))
		_say("  stat_rows＋num", _times(40, func(i): for r in C.stat_rows(C.stats(L[i % L.size()]).cap): C.num_item(r)))
		_say("  push", _times(40, func(i): C.push_rows(str(push_in.call(L[i % L.size()])[1].note), [])))
		_say("  effective_params", _times(40, func(i): XTianqiGear.effective_params(L[i % L.size()])))
		_say("  panel_view", _times(40, func(i): XHelpCard.panel_view(L[i % L.size()], XHelpCard._content(L[i % L.size()], "", false, false, false, true), 300.0)))
		_say("  signature", _times(40, func(i): XTianqiSuits.signature_note_view(L[i % L.size()], XHelpCard.gear_note_views)))
		_say("  suitfixed", _times(40, func(i): XTianqiSuitFixed.note_view(L[i % L.size()], XHelpCard.gear_note_views)))
		_say("  desc_params", _times(40, func(i): XHelpCard.desc_params(L[i % L.size()], 2)))
		_say("  fixed_fx", _times(40, func(i): C.fixed_fx(L[i % L.size()])))
		_say("  growth", _times(40, func(i): C.growth_rows(L[i % L.size()])))
		_say("  skill_rows", _times(40, func(i): C.skill_rows(L[i % L.size()], "", a)))
		_say("  rule_rows", _times(40, func(i): C.rule_rows(L[i % L.size()])))
		_say("  detail_rows", _times(40, func(i): XHelpCard.detail_rows(L[i % L.size()], 300.0)))
		_say("  build", _times(40, func(i): C.build(L[i % L.size()], a)))
		_say("  stats", _times(40, func(i): C.stats(L[i % L.size()])))
		_say("  affix card_items", _times(40, func(i): XTianqiAffixText.card_items(L[i % L.size()])))
		_say("  affix skin_rows", _times(40, func(i): XTianqiAffixText.skin_affix_rows(L[i % L.size()])))
		_say("  affix rules", _times(40, func(i): XTianqiAffixText.detail_rule_rows(L[i % L.size()])))
		_say("  suit_rows", _times(40, func(i): C.suit_rows(L[i % L.size()], a, [])))
		_say("  hints", _times(40, func(i): XTianqiStateTip.extract_hints(L[i % L.size()])))
		_say("  hash", _times(40, func(i): L[i % L.size()].hash()))
		_say("  gear_note_views", _times(40, func(i): XHelpCard.gear_note_views(L[i % L.size()])))
		_say("  stat_list", _times(40, func(i): XTianqiGear.stat_list([L[i % L.size()]])))
		_say("  base_params", _times(40, func(i): C.base_params(L[i % L.size()])))
	kit.teardown()
	print('TEST_RESULT={"passed":1,"total":1,"note":"计时完"}')
	get_tree().quit.call_deferred(0)
