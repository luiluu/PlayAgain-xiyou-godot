extends Node
## 【cc·未经审查】专武·特效吸取（XAffixAbsorb＋商人页 absorb 模式＋技能页入口），对照 installAbyssMerchantRuntime v0.36 的规则写的手算断言
## （没有 mv_oracle 参照：原版吸取要走界面，探针未做）：开放专武、槽位按所属角色等级、额外特效识别、吸取校验与错误文字、
## 效果视图（equip_list 换视图、raw_equip_list／real 取本体、特性与备注带上吸取的特效、本体改动后视图跟着变）、存档往返、界面行文字。
var checks := 0
var failures: Array = []


func check(tag: String, ok: bool, detail = null) -> void:
	checks += 1
	if not ok:
		failures.append(tag)
		print("FAIL ", tag, " ", JSON.stringify(detail).left(800))


func _ready() -> void:
	_run.call_deferred()


## 找一把开放专武和它的一名所属角色
func pick_weapon() -> Array:
	for w in XDB.table("Weapons"):
		if w is Dictionary and not XActor.absorb_owners(int(w.id)).is_empty():
			return [int(w.id), int(XActor.absorb_owners(int(w.id))[0])]
	return []


func material_with(s: XState, base: int, d: Dictionary) -> Dictionary:
	var m := XGear.template("weapon", base)
	XGear.combine(m, XAffixAbsorb.record(d), "prefix")
	m.affixIds.append({"table": str(d.db), "id": int(d.id), "kind": "prefix"})
	s.register_gear(m)
	s.gear.append(m)
	return m


func _run() -> void:
	var wa := pick_weapon()
	check("found weapon", not wa.is_empty())
	if wa.is_empty():
		_finish()
		return
	var wid: int = wa[0]
	var aid: int = wa[1]
	var s := XState.new_game_blank()
	XState.current = s
	s.party.clear()
	s.add_actor(aid)
	var a := s.actor(aid)
	if not s.party.has(aid):
		s.party.append(aid)  # 有的所属角色新局 add_actor 进不了队（天启篇／禁用名单等），测试直接放进队伍
	a.change_level(1)
	var cfg: Dictionary = XAbyssMerchant.config()
	var d1: Dictionary = cfg.affixes.mod[0]
	var d2: Dictionary = cfg.affixes.mythic[0]
	d1 = {"db": str(d1.db), "id": int(d1.id)}
	d2 = {"db": str(d2.db), "id": int(d2.id)}
	var target := XGear.create("weapon", wid, s)
	s.register_gear(target)
	a.equips[0] = target
	var plain := XGear.template("weapon", 1)
	s.register_gear(plain)
	s.gear.append(plain)
	var m1 := material_with(s, 1, d1)
	var m2 := material_with(s, 1, d2)

	# 开放专武、槽位
	check("can_absorb", XAffixAbsorb.can_absorb(target))
	check("not absorb plain", not XAffixAbsorb.can_absorb(plain))
	check("cap lv1", XAffixAbsorb.capacity(target, s) == 1)
	check("targets", XAffixAbsorb.targets(s).size() == 1 and is_same(XAffixAbsorb.targets(s)[0], target))
	check("label", XAffixAbsorb.label(d1) == "Mod特效:最大物攻+5%", XAffixAbsorb.label(d1))

	# 额外特效
	var ex := XAffixAbsorb.extra_affixes(m1)
	check("extra m1", ex.any(func(x): return x.db == d1.db and x.id == d1.id), ex)
	check("extra plain none", XAffixAbsorb.extra_affixes(plain).is_empty())
	var mats := XAffixAbsorb.materials(s, target)
	check("materials", mats.size() == 2 and mats.any(func(x): return is_same(x, m1)) and mats.any(func(x): return is_same(x, m2)), mats.map(func(x): return x.name))
	var merch := XGear.template("weapon", 1)
	merch[XAffixAbsorb.EXTRA_KEY] = d2
	check("extra merchant only", XAffixAbsorb.extra_affixes(merch) == [d2])

	# 校验与错误文字
	check("err slot", XAffixAbsorb.absorb(s, target, m1, d1, 1) == "所选吸取槽位尚未开放。")
	check("err affix", XAffixAbsorb.absorb(s, target, m1, d2, 0) == "材料不包含所选额外特效。")
	check("err plain target", XAffixAbsorb.absorb(s, plain, m1, d1, 0) == "请先持有当前开放的专武。")
	var name0 := str(m1.name)
	m1.name = name0 + "[锁定]"
	check("err locked", XAffixAbsorb.absorb(s, target, m1, d1, 0) == "请选择背包中未锁定、未装备的材料。")
	m1.name = name0
	check("unchanged after errors", not target.has(XAffixAbsorb.KEY) and s.gear.has(m1))

	# 吸取
	var traits0 := (target.traits as Array).size()
	var rec1 := XAffixAbsorb.record(d1)
	check("absorb ok", XAffixAbsorb.absorb(s, target, m1, d1, 0) == "")
	check("material consumed", not s.gear.any(func(x): return is_same(x, m1)))
	check("stored", target[XAffixAbsorb.KEY] == [d1], target.get(XAffixAbsorb.KEY))
	var v: Dictionary = a.equip_list()[0]
	check("view", v.has(XAffixAbsorb.VIEW_FLAG) and not is_same(v, target))
	check("view traits", (v.traits as Array).size() == traits0 + (rec1.traits as Array).size())
	check("view note", str(v.note).contains("Mod特效:最大物攻+5%"))
	check("view cached", is_same(a.equip_list()[0], v))
	check("real", is_same(XAffixAbsorb.real(v), target))
	check("raw list", is_same(a.raw_equip_list()[0], target))
	check("owns", s.owns_gear(target))
	check("target untouched", (target.traits as Array).size() == traits0 and not str(target.note).contains("Mod特效:最大物攻+5%"))
	var t1: Dictionary = rec1.traits[0]
	check("actor trait", a.all_traits().any(func(t): return int(t.code) == int(t1.code) and int(t.dataId) == int(t1.dataId) and float(t.value) == float(t1.value)))
	check("rows", XMerchant29Page.absorb_rows(s)[0].text == "%s（1／1条）" % str(target.name), XMerchant29Page.absorb_rows(s))

	# 本体改动后视图跟着变
	var atk0 := float(v.params[2])
	target.params[2] = float(target.params[2]) + 10.0
	check("view follows params", float(a.equip_list()[0].params[2]) == atk0 + 10.0)

	# 等级开槽、第二槽、替换
	a.change_level(35)
	check("cap lv35", XAffixAbsorb.capacity(target, s) == 2)
	var sr := XMerchant29Page.slot_rows(s, target)
	check("slot rows", sr.map(func(r): return r.text) == ["槽位1：Mod特效:最大物攻+5%", "槽位2：空槽", "槽位3：所属角色60级开放"] and sr.map(func(r): return r.enabled) == [true, true, false], sr)
	check("absorb slot2", XAffixAbsorb.absorb(s, target, m2, d2, 1) == "")
	check("stored2", target[XAffixAbsorb.KEY] == [d1, d2])
	var v2: Dictionary = a.equip_list()[0]
	check("view2 notes", str(v2.note).contains("Mod特效:最大物攻+5%") and str(v2.note).contains(XAffixAbsorb.label(d2)))
	a.change_level(60)
	check("cap lv60", XAffixAbsorb.capacity(target, s) == 3)
	var m3 := material_with(s, 1, d2)
	check("replace slot1", XAffixAbsorb.absorb(s, target, m3, d2, 0) == "")
	check("stored3", target[XAffixAbsorb.KEY] == [d2, d2])

	# 存档往返（JSON 把编号变成小数）
	var back = JSON.parse_string(JSON.stringify(target))
	back.instanceId = "xg:test-roundtrip"
	var rv := XAffixAbsorb.view(back, s)
	check("roundtrip view", rv.has(XAffixAbsorb.VIEW_FLAG) and (rv.traits as Array).size() == (v2.traits as Array).size() - (rec1.traits as Array).size() + (XAffixAbsorb.record(d2).traits as Array).size())

	# 旧单条描述（字典）照认
	var legacy := XGear.create("weapon", wid, s)
	s.register_gear(legacy)
	legacy[XAffixAbsorb.KEY] = d1
	check("legacy", XAffixAbsorb.absorptions(legacy) == [d1] and XAffixAbsorb.view(legacy, s).has(XAffixAbsorb.VIEW_FLAG))

	# 核查 P3（11-15）：lose_gear 传吸取视图也能拿掉背包里的原始实体；视图缓存满 64 只丢最早的一条、不整表清空
	var held := XGear.create("weapon", wid, s)
	s.register_gear(held)
	held[XAffixAbsorb.KEY] = [d1]
	s.gear.append(held)
	var held_view: Dictionary = XAffixAbsorb.view(held, s)
	var n_gear := s.gear.size()
	check("lose_gear.view", held_view.has(XAffixAbsorb.VIEW_FLAG) and s.lose_gear(held_view, false) and s.gear.size() == n_gear - 1 and not s.gear.any(func(e): return is_same(e, held)))
	var first_src := XGear.create("weapon", wid, s)
	s.register_gear(first_src)
	first_src[XAffixAbsorb.KEY] = [d1]
	var first_view: Dictionary = XAffixAbsorb.view(first_src, s)
	for i in range(64):
		var w := XGear.create("weapon", wid, s)
		s.register_gear(w)
		w[XAffixAbsorb.KEY] = [d1]
		XAffixAbsorb.view(w, s)
		if i == 0:
			first_src = w
			first_view = XAffixAbsorb.view(w, s)
	check("views.keep_recent", is_same(XAffixAbsorb.real(first_view), first_src))
	check("has_absorb_weapon.raw", a.has_absorb_weapon())

	# 技能页入口
	var sc := XSkillScene.new()
	add_child(sc)
	await get_tree().process_frame
	sc.actor_index = 0
	check("skill usable", sc.usable(XDB.rec("Skills", XActor.AFFIX_ABSORB_SKILL)))
	sc.open_absorb()
	await get_tree().process_frame
	check("page open", sc.absorb_page != null and sc.absorb_page.mode == "absorb" and sc.absorb_page.rows.size() == 1 and XAbyssMerchant.active)
	sc.absorb_page._close()
	await get_tree().process_frame
	check("page closed", sc.absorb_page == null and not XAbyssMerchant.active)
	sc.queue_free()

	await _test_t779_xufeng_and_isolation(d1, d2)
	_finish()


## T779 回归：老西游档徐凤年补学 10455、W76/W94 吸取与已有词缀读档保真、其他专武角色与跨档缓存、天启篇零变化、回退开关
func _test_t779_xufeng_and_isolation(d1: Dictionary, d2: Dictionary) -> void:
	var was_rel_xf := XImportedBalance.RELEASE_XUFENG
	var was_rel_rm := XImportedBalance.RELEASE_RIMURU
	var was_sync := XAffixAbsorb.SYNC_ON_LOAD

	# 1) 模拟 T411（11-23）解放徐凤年前的老西游档：152 与 166 已在 s.actors 中落盘，均无 10455
	XImportedBalance.RELEASE_XUFENG = false
	XImportedBalance.RELEASE_RIMURU = false
	check("t779.owners_off", XActor.absorb_owners(76).is_empty() and XActor.absorb_owners(94).is_empty() and XActor.absorb_owners(93).is_empty())
	var old_s := XState.new_game_blank()
	old_s.set_switch(2494, true)
	XState.current = old_s
	old_s.party.assign([1])
	old_s.actor(1)
	var old_152 := old_s.actor(152)
	old_152.change_level(75)
	old_152.learn_skill(6216)
	var old_166 := old_s.actor(166)
	old_166.change_level(60)
	var old_161 := old_s.actor(161)  # 禁用角色胡桃：始终不应学 10455
	check("t779.old_no_10455", not old_152.skill_ids.has(10455) and not old_166.skill_ids.has(10455) and not old_161.skill_ids.has(10455))
	var old_dict: Dictionary = JSON.parse_string(JSON.stringify(old_s.to_dict()))

	# 恢复解放开关
	XImportedBalance.RELEASE_XUFENG = true
	XImportedBalance.RELEASE_RIMURU = true
	check("t779.owners_on", XActor.absorb_owners(76) == [152] and XActor.absorb_owners(94) == [152] and XActor.absorb_owners(93) == [166])

	# 2) 回退开关 SYNC_ON_LOAD = false：读档不补学 10455
	XAffixAbsorb.SYNC_ON_LOAD = false
	var s_off := XState.from_dict(old_dict.duplicate(true))
	check("t779.rollback_off", not s_off.actor(152).skill_ids.has(10455) and not s_off.actor(166).skill_ids.has(10455))
	XAffixAbsorb.SYNC_ON_LOAD = true

	# 3) 开启后读老西游档：152 与 166 自动补学 10455，161 胡桃不误学
	var s := XState.from_dict(old_dict.duplicate(true))
	s.add_actor(152)
	var xf := s.actor(152)
	check("t779.healed_152", xf.skill_ids.has(10455))
	check("t779.healed_166", s.actor(166).skill_ids.has(10455))
	check("t779.skip_disabled_161", not s.actor(161).skill_ids.has(10455))
	# 未持有 W76/W94 时 skills() 仍按原版不列 10455
	check("t779.hidden_without_wpn", not xf.has_absorb_weapon() and not xf.skills().any(func(sk): return int(sk.id) == 10455))

	# 4) 持有 W76 绣冬（含已有吸取词缀 d1）与 W94 合一：技能页可见、可用，打开吸取页能选到两把专武，并可继续吸取 d2 到槽位 2
	var w76 := XGear.create("weapon", 76, s)
	s.register_gear(w76)
	xf.equips[0] = w76
	var m_init := material_with(s, 1, d1)
	check("t779.w76_absorb_slot1", XAffixAbsorb.absorb(s, w76, m_init, d1, 0) == "")
	var w94 := XGear.create("weapon", 94, s)
	s.register_gear(w94)
	s.gear.append(w94)
	check("t779.visible_with_wpn", xf.has_absorb_weapon() and xf.skills().any(func(sk): return int(sk.id) == 10455))

	# 经存读档往返（触发 XXufeng.after_load + XAffixAbsorb.after_load）后：W76 已有吸取特效仍在，10455 仍在（JSON 把编号转成小数，按 db+int(id) 比）
	var norm := func(arr: Array) -> Array:
		return arr.map(func(x): return [str(x.db), int(x.id)] if x is Dictionary else null)
	var s_rt := XState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	var xf_rt := s_rt.actor(152)
	var w76_rt: Dictionary = xf_rt.raw_equip_list()[0]
	var w76_view: Dictionary = xf_rt.equip_list()[0]
	check("t779.rt_w76_kept", norm.call(XAffixAbsorb.absorptions(w76_rt)) == norm.call([d1]) and w76_view.has(XAffixAbsorb.VIEW_FLAG) and str(w76_view.note).contains(XAffixAbsorb.label(d1)), XAffixAbsorb.absorptions(w76_rt))
	check("t779.rt_skill_present", xf_rt.skill_ids.has(10455) and xf_rt.skills().any(func(sk): return int(sk.id) == 10455))

	# 技能页打开「其他」分类 → 选中 10455 → 打开吸取页看到 W76 与 W94 → 在 W76 槽位 2 吸取 d2
	var sc := XSkillScene.new()
	add_child(sc)
	await get_tree().process_frame
	sc.actor_index = s_rt.party.find(152)
	var types := sc.types()
	var idx5 := types.find(5)
	check("t779.scene_has_type5", idx5 >= 0, types)
	sc.type_index = idx5
	var ents := sc.entries()
	check("t779.scene_lists_10455", ents.any(func(sk): return int(sk.id) == 10455), ents.map(func(sk): return int(sk.id)))
	check("t779.scene_usable_10455", sc.usable(XDB.rec("Skills", 10455)))
	sc.open_absorb()
	await get_tree().process_frame
	var targets := XAffixAbsorb.targets(s_rt)
	check("t779.targets_w76_w94", targets.any(func(t): return int(t.get("base", 0)) == 76) and targets.any(func(t): return int(t.get("base", 0)) == 94))
	check("t779.page_rows_2", sc.absorb_page != null and sc.absorb_page.rows.size() == 2)
	sc.absorb_page._close()
	await get_tree().process_frame
	sc.queue_free()

	var m_slot2 := material_with(s_rt, 1, d2)
	check("t779.w76_absorb_slot2", XAffixAbsorb.absorb(s_rt, w76_rt, m_slot2, d2, 1) == "")
	check("t779.w76_both_kept", norm.call(XAffixAbsorb.absorptions(w76_rt)) == norm.call([d1, d2]), XAffixAbsorb.absorptions(w76_rt))

	# 5) 其他有专武角色不受影响（如 122 狂刀 W2019、163 拳一 W90）
	s_rt.add_actor(122)
	var kd := s_rt.actor(122)
	var w_kd := XGear.create("weapon", 2019, s_rt)
	s_rt.register_gear(w_kd)
	s_rt.gear.append(w_kd)
	check("t779.other_kd_ok", kd.skill_ids.has(10455) and kd.has_absorb_weapon() and kd.skills().any(func(sk): return int(sk.id) == 10455))
	check("t779.other_qiyu_owner", XActor.absorb_owners(90) == [163])

	# 6) 天启篇零变化＋跨档（天启篇 → 西游档）不污染 absorb_owners 缓存
	var tq := XState.new_game_blank()
	tq.flags["tianqi"] = {"rules": 1}
	XState._become_current(tq)
	var tq_152 := tq.actor(152)
	tq_152.skill_ids.erase(10455)
	var tq_dict: Dictionary = JSON.parse_string(JSON.stringify(tq.to_dict()))
	var tq_rt := XState.from_dict(tq_dict)
	check("t779.tq_zero_change", not tq_rt.actor(152).skill_ids.has(10455) and XAffixAbsorb.after_load(tq_rt) == 0)
	check("t779.tq_rimuru_excluded", XActor.absorb_owners(93).is_empty() and XActor.absorb_owners(76).is_empty())  # T771 启封撤专武：启封没有开放专武
	# 从天启篇直接读西游档：absorb_owners 立即切回西游档口径，152 与 166 专武都可识别
	var xy_after_tq := XState.from_dict(old_dict.duplicate(true))
	check("t779.cross_load_xy_owners", XActor.absorb_owners(76) == [152] and XActor.absorb_owners(93) == [166])
	check("t779.cross_load_xy_healed", xy_after_tq.actor(152).skill_ids.has(10455) and xy_after_tq.actor(166).skill_ids.has(10455))

	# 7) T779 R1 P2-1（与原版排序规则一致）：合成旧档徐凤年 skills=[6216, 8, 1] 通过 XSave.valid_data，
	#    补学关闭时保留原序 [6216, 8, 1]（同父提交 a3b10d632）；开启时按原版 Game_Actor.prototype.learnSkill
	#    （js/rpg_οbjects.js:4105-4112，installIntegratedV029Runtime.js:80,87）升序排为 [1, 8, 6216, 10455]
	var synth_dict: Dictionary = old_dict.duplicate(true)
	synth_dict.actors["152"].skills = [6216, 8, 1]
	check("t779.r1.p2_1_valid", XSave.valid_data(synth_dict))
	XAffixAbsorb.SYNC_ON_LOAD = false
	var synth_off := XState.from_dict(synth_dict.duplicate(true))
	var skills_off: Array = synth_off.to_dict().actors["152"].skills.map(func(v): return int(v))
	check("t779.r1.p2_1_off_order", skills_off == [6216, 8, 1], skills_off)
	XAffixAbsorb.SYNC_ON_LOAD = true
	var synth_on := XState.from_dict(synth_dict.duplicate(true))
	var skills_on: Array = synth_on.to_dict().actors["152"].skills.map(func(v): return int(v))
	check("t779.r1.p2_1_mv_sort", skills_on == [1, 8, 6216, 10455], skills_on)

	# 8) T779 R1 P2-2（两组父提交对照：固定开关 + 同进程先关解放预热缓存再开解放新建档入队）
	#    8a) 固定开关关总回退：补学前后除 152/166 技能外无额外改动，且 152/166 不补学
	XAffixAbsorb.SYNC_ON_LOAD = false
	var fixed_off := XState.from_dict(synth_dict.duplicate(true))
	var fixed_off_d := fixed_off.to_dict()
	check("t779.r1.p2_2_fixed_off", not fixed_off.actor(152).skill_ids.has(10455) and not fixed_off.actor(166).skill_ids.has(10455) and fixed_off_d.actors["152"].skills.map(func(v): return int(v)) == [6216, 8, 1])
	#    8b) 同进程切开关关总回退：同档内先关解放并预热 W76 缓存，再开解放入队 152 → 与父提交 a3b10d632 一致（W76 所属为空、152 未学 10455）；
	#        换新档则由 T948 统一切档清缓存（XActor._absorb_src 归 null）
	var sw_off_s := XState.new_game_blank()
	sw_off_s.set_switch(2494, true)
	XState.current = sw_off_s
	sw_off_s.party.assign([1])
	XActor._absorb_src = null
	XImportedBalance.RELEASE_XUFENG = false
	check("t779.r1.p2_2_warm_off", XActor.absorb_owners(76).is_empty())
	XImportedBalance.RELEASE_XUFENG = true
	sw_off_s.add_actor(152)
	check("t779.r1.p2_2_toggle_off_parent", XActor.absorb_owners(76).is_empty() and not sw_off_s.actor(152).skill_ids.has(10455))
	var sw_off_next := XState.new_game_blank()
	check("t779.r1.p2_2_cleared_on_switch", XActor._absorb_src == null and sw_off_next != null)
	#    8c) 开总开关后，同进程先关再开解放并新建西游档入队 152 → 缓存立即刷新，W76 所属 [152] 且 152 学会 10455
	XAffixAbsorb.SYNC_ON_LOAD = true
	XImportedBalance.RELEASE_XUFENG = false
	check("t779.r1.p2_2_warm_on", XActor.absorb_owners(76).is_empty())
	XImportedBalance.RELEASE_XUFENG = true
	var sw_on_s := XState.new_game_blank()
	sw_on_s.set_switch(2494, true)
	XState.current = sw_on_s
	sw_on_s.party.assign([1])
	sw_on_s.add_actor(152)
	check("t779.r1.p2_2_toggle_on_fixed", XActor.absorb_owners(76) == [152] and sw_on_s.actor(152).skill_ids.has(10455))

	# 9) T779 R1 P3（双状态反例）：预先在西游状态建好缺 10455 的利姆露 166，再切当前档到天启状态，
	#    向原西游状态调用 add_actor(166) → 按目标西游档资格补学 10455，且当前天启档 absorb_owners(93) 仍为空
	var was_rm_gate := XImportedBalance.RIMURU_HORN_GATE
	XImportedBalance.RIMURU_HORN_GATE = false
	var xy_dual := XState.new_game_blank()
	xy_dual.set_switch(2494, true)
	XState._become_current(xy_dual)
	xy_dual.party.assign([1])
	var rm_dual := xy_dual.actor(166)
	rm_dual.skill_ids.erase(10455)
	check("t779.r1.p3_pre_no_10455", not rm_dual.skill_ids.has(10455) and not xy_dual.party.has(166))
	var tq_dual := XState.new_game_blank()
	tq_dual.flags["tianqi"] = {"rules": 1}
	XState._become_current(tq_dual)
	check("t779.r1.p3_cur_is_tq", XTextFix.tq_on() and XActor.absorb_owners(93).is_empty())
	xy_dual.add_actor(166)
	check("t779.r1.p3_dual_join_healed", xy_dual.party.has(166) and xy_dual.actor(166).skill_ids.has(10455))
	check("t779.r1.p3_tq_not_polluted", XTextFix.tq_on() and XActor.absorb_owners(93).is_empty())
	XImportedBalance.RIMURU_HORN_GATE = was_rm_gate

	XImportedBalance.RELEASE_XUFENG = was_rel_xf
	XImportedBalance.RELEASE_RIMURU = was_rel_rm
	XAffixAbsorb.SYNC_ON_LOAD = was_sync


func _finish() -> void:
	print("TEST_RESULT=" + JSON.stringify({"passed": checks - failures.size(), "total": checks, "failures": failures}))
	get_tree().quit(0 if failures.is_empty() else 1)
