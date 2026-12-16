extends Node
## 【cc·T803】圣诞 H 卡专项：红袜子袜中藏珍（XAffixAbsorb 红袜分支）＋ D373 混沌限一 ＋ D374 老档多混沌保留。
## 接口审第六节 H 行：穿戴者升降级／换人、旧档多混沌存读一致、拒新混沌材料不扣、允许旧档非混沌换格、1→1 混沌替换、禁灵影与启封旁路。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
var results: Array = []
var kit: Kit
var heard: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool, detail = null) -> bool:
	results.append({"name": label, "passed": ok})
	if not ok:
		print("FAIL ", label, " ", JSON.stringify(detail).left(1000))
	return ok


func _slot_of(a: XActor, etype: int) -> int:
	var slots := a.equip_slots()
	for i in slots.size():
		if int(slots[i]) == etype:
			return i
	return -1


func _d(x: Dictionary) -> Dictionary:
	return {"db": str(x.db), "id": int(x.id)}


## 背包里放一件带指定额外特效的材料（商人抽出的那种：只认这一条）
func _mat(s: XState, d: Dictionary) -> Dictionary:
	var m := XGear.template("weapon", 1)
	m[XAffixAbsorb.EXTRA_KEY] = d.duplicate()
	s.register_gear(m)
	s.gear.append(m)
	return m


func _ids(list: Array) -> String:
	return JSON.stringify(list.map(func(x): return [str(x.db), int(x.id)] if x is Dictionary else null))


func _has(s: XState, e: Dictionary) -> bool:
	return s.gear.any(func(x): return is_same(x, e))


func _note_has(v: Dictionary, d: Dictionary) -> bool:
	var rec := XAffixAbsorb.record(d)
	var lines := str(rec.get("note", "")).split("\n")
	for line in lines:
		if line.contains("特效"):
			return str(v.get("note", "")).contains(line)
	return false


func _wear(a: XActor, s: XState, e: Dictionary, slot: int) -> void:
	s.gear.erase(e)
	a.equips[slot] = e
	a.refresh_passive()


func _test_stocking(mod: Array, chaos: Array) -> void:
	var s := XState.new_game(3, 1, [8])
	XState.current = s
	var a: XActor = s.members()[0]
	a.change_level(1)
	var sock := XXmasGear.grant(s, "armor", XXmas.ARMOR_STOCKING)
	if not _check("sock_granted", not sock.is_empty() and XAffixAbsorb.is_stocking(sock)):
		return
	var ss := _slot_of(a, 17)
	if not _check("sock_slot17", ss >= 0, a.equip_slots()):
		return
	# 没穿：能列出、0 格、吸取拒绝、材料不扣
	var m0 := _mat(s, mod[0])
	_check("unworn_target_listed", XAffixAbsorb.targets(s).any(func(t): return is_same(t, sock)))
	_check("unworn_cap0", XAffixAbsorb.capacity(sock, s) == 0)
	_check("unworn_reject", XAffixAbsorb.absorb(s, sock, m0, mod[0], 0) == "请先穿戴「圣诞老人的红袜子」。" and _has(s, m0) and not sock.has(XAffixAbsorb.KEY))
	var sr0 := XMerchant29Page.slot_rows(s, sock)
	_check("unworn_slot_rows", sr0.map(func(r): return r.enabled) == [false, false, false] and str(sr0[0].text) == "槽位1：穿戴后开放", sr0)
	# 入口：没学 10455 的角色穿上就列出
	a.skill_ids.erase(XActor.AFFIX_ABSORB_SKILL)
	var had_skill := a.skills().any(func(k): return int(k.id) == XActor.AFFIX_ABSORB_SKILL)
	_wear(a, s, sock, ss)
	_check("entry_skill_listed", not had_skill and a.skills().any(func(k): return int(k.id) == XActor.AFFIX_ABSORB_SKILL))
	_check("worn_cap1", XAffixAbsorb.capacity(sock, s) == 1 and XAffixAbsorb.capacity(sock, s, a) == 1)
	_check("wearer", XAffixAbsorb.wearer(sock, s) == a)
	# 吸取第一格
	heard.clear()
	_check("absorb_slot0", XAffixAbsorb.absorb(s, sock, m0, mod[0], 0) == "" and not _has(s, m0))
	_check("listener", heard.size() == 1 and is_same(heard[0][1], sock) and int(heard[0][2]) == 0, heard.size())
	var v: Dictionary = a.equip_list().filter(func(e): return XXmas.is_stocking(e))[0]
	_check("view_applies", v.has(XAffixAbsorb.VIEW_FLAG) and _note_has(v, mod[0]))
	_check("help_view_same", is_same(XAffixAbsorb.view(sock), v))
	# 35 级 2 格；同条不能重复，材料不扣
	a.change_level(35)
	_check("cap35", XAffixAbsorb.capacity(sock, s) == 2)
	var m_dup := _mat(s, mod[0])
	_check("dup_reject", XAffixAbsorb.absorb(s, sock, m_dup, mod[0], 1) == "红袜子不可重复吸取同一条特效。" and _has(s, m_dup))
	# 混沌一条
	var mc0 := _mat(s, chaos[0])
	_check("chaos_first_ok", XAffixAbsorb.absorb(s, sock, mc0, chaos[0], 1) == "" and not _has(s, mc0))
	a.change_level(60)
	_check("cap60", XAffixAbsorb.capacity(sock, s) == 3)
	var mc1 := _mat(s, chaos[1])
	var before := JSON.stringify(sock.get(XAffixAbsorb.KEY))
	_check("chaos_second_reject", XAffixAbsorb.absorb(s, sock, mc1, chaos[1], 2).begins_with("混沌神话特效最多吸取 1 条") and _has(s, mc1)
		and JSON.stringify(sock.get(XAffixAbsorb.KEY)) == before)
	_check("chaos_second_reject_slot0", XAffixAbsorb.slot_error(sock, chaos[1], 0) != "")
	# 1→1 混沌替换
	_check("chaos_1to1", XAffixAbsorb.absorb(s, sock, mc1, chaos[1], 1) == "" and not _has(s, mc1)
		and sock[XAffixAbsorb.KEY] == [mod[0], chaos[1]], sock.get(XAffixAbsorb.KEY))
	var m2 := _mat(s, mod[1])
	_check("third_slot_ok", XAffixAbsorb.absorb(s, sock, m2, mod[1], 2) == "")
	var v3: Dictionary = a.equip_list().filter(func(e): return XXmas.is_stocking(e))[0]
	_check("view3_all", _note_has(v3, mod[0]) and _note_has(v3, chaos[1]) and _note_has(v3, mod[1]))
	# 灵影不能当材料
	var spirit := XXmasGear.grant(s, "armor", XXmas.ARMOR_MOUNT_SPIRIT)
	if XItemMarks.is_locked(s, spirit):
		XItemMarks.toggle_lock(s, spirit)
	var sx := XAffixAbsorb.extra_affixes(spirit)
	_check("spirit_not_material", not XAffixAbsorb.materials(s, sock).any(func(e): return is_same(e, spirit)))
	_check("spirit_reject", XAffixAbsorb.absorb(s, sock, spirit, sx[0] if not sx.is_empty() else mod[2], 0) == "「圣冬雪夜灵影」不可作为吸取材料。" and _has(s, spirit))
	# 换成低级穿戴者：高格停用、不清；换回恢复
	s.add_actor(70)
	s.remove_actor(70)  # R1：换人这段用不在队里的已建档角色穿（替补口径），连带覆盖
	var b := s.actor(70)
	b.change_level(1)
	var bs := _slot_of(b, 17)
	a.equips[ss] = null
	a.refresh_passive()
	b.equips[bs] = sock
	b.refresh_passive()
	_check("swap_cap1", XAffixAbsorb.capacity(sock, s) == 1 and XAffixAbsorb.wearer(sock, s) == b)
	var vb: Dictionary = b.equip_list().filter(func(e): return XXmas.is_stocking(e))[0]
	_check("swap_view_slot0_only", _note_has(vb, mod[0]) and not _note_has(vb, chaos[1]) and not _note_has(vb, mod[1]))
	_check("swap_kept", (sock[XAffixAbsorb.KEY] as Array).size() == 3)
	_check("swap_old_actor_clean", not a.equip_list().any(func(e): return XXmas.is_stocking(e)) and not XAffixAbsorb.wears_stocking(a) and XAffixAbsorb.wears_stocking(b))
	var srb := XMerchant29Page.slot_rows(s, sock)
	_check("swap_slot_rows", srb.map(func(r): return r.enabled) == [true, false, false] and str(srb[1].text).contains("穿戴者35级生效"), srb)
	# R1 P2-1：替补（不在出战位）穿着也能吸，吸后刷新替补被动；资格／容量／目标／槽位行／吸取同一口径
	_check("bench_not_member", not s.members().has(b))
	_check("bench_target_listed", XAffixAbsorb.targets(s, 70).any(func(t): return is_same(t, sock)))
	var mb := _mat(s, mod[2])
	b._passive_cache = {"r1_sentinel": true}
	_check("bench_absorb_ok", XAffixAbsorb.absorb(s, sock, mb, mod[2], 0) == "" and not _has(s, mb) and (sock[XAffixAbsorb.KEY] as Array)[0] == mod[2],
		sock.get(XAffixAbsorb.KEY))
	_check("bench_passive_refreshed", not b._passive_cache.has("r1_sentinel") and b._passive_cache.has("harmRe"))
	var vb2: Dictionary = b.equip_list().filter(func(e): return XXmas.is_stocking(e))[0]
	_check("bench_view_applies", _note_has(vb2, mod[2]) and not _note_has(vb2, mod[0]))
	var mb0 := _mat(s, mod[0])
	_check("bench_restore_slot0", XAffixAbsorb.absorb(s, sock, mb0, mod[0], 0) == "" and _ids(XAffixAbsorb.absorptions(sock)) == _ids([mod[0], chaos[1], mod[1]]))
	b.equips[bs] = null
	a.equips[ss] = sock
	a.refresh_passive()
	b.refresh_passive()
	var va: Dictionary = a.equip_list().filter(func(e): return XXmas.is_stocking(e))[0]
	_check("swap_back_restore", XAffixAbsorb.capacity(sock, s) == 3 and _note_has(va, chaos[1]) and _note_has(va, mod[1]))
	# 存读往返：槽和视图一致
	_check("sock_save", kit.save())
	var back := kit.reload()
	if _check("sock_loaded", back != null):
		var ba: XActor = back.actor(a.actor_id)
		var bsock = ba.equips[ss]
		_check("sock_load_slots", bsock is Dictionary and _ids(XAffixAbsorb.absorptions(bsock)) == _ids([mod[0], chaos[1], mod[1]]),
			bsock.get(XAffixAbsorb.KEY) if bsock is Dictionary else null)
		var bv: Dictionary = ba.equip_list().filter(func(e): return XXmas.is_stocking(e))[0]
		_check("sock_load_view", _note_has(bv, chaos[1]) and _note_has(bv, mod[1]))
	# 启封旁路：复制件进启封档，不能吸、不开格、不给入口、档不变
	var tq := Kit.new_game()
	XState.current = tq
	var tsock: Dictionary = JSON.parse_string(JSON.stringify(sock))
	tsock.instanceId = "xg:tq-copy"
	tq.gear.append(tsock)
	var tm := _mat(tq, mod[2])
	var before_tq := JSON.stringify(tq.to_dict())
	_check("tq_cap0", XAffixAbsorb.capacity(tsock, tq) == 0 and not XAffixAbsorb.can_absorb(tsock, tq))
	_check("tq_reject", XAffixAbsorb.absorb(tq, tsock, tm, mod[2], 0) == "当前存档无法为红袜子吸取特效。" and _has(tq, tm))
	_check("tq_not_target", not XAffixAbsorb.targets(tq).any(func(t): return is_same(t, tsock)))
	_check("tq_no_entry", not XAffixAbsorb.wears_stocking(tq.members()[0]))
	_check("tq_unchanged", JSON.stringify(tq.to_dict()) == before_tq)
	_check("tq_view_plain", is_same(XAffixAbsorb.view(tsock, tq), tsock))


## 专武：新吸混沌限一（D373），旧档多混沌保留只拦新吸（D374）
func _test_weapon(mod: Array, chaos: Array) -> void:
	XState.current = XState.new_game_blank()
	XTextFix.sync_mode()  # 上一段切过启封档：专武表按档位缓存，切回西游
	var wid := 0
	var aid := 0
	for w in XDB.table("Weapons"):
		if w is Dictionary and not XActor.absorb_owners(int(w.id)).is_empty():
			wid = int(w.id)
			aid = int(XActor.absorb_owners(wid)[0])
			break
	if not _check("w_found", wid > 0):
		return
	var s := XState.new_game_blank()
	XState.current = s
	s.party.clear()
	s.add_actor(aid)
	if not s.party.has(aid):
		s.party.append(aid)
	var a := s.actor(aid)
	a.change_level(60)
	var w := XGear.create("weapon", wid, s)
	s.register_gear(w)
	a.equips[0] = w
	var mc0 := _mat(s, chaos[0])
	_check("w_chaos_first", XAffixAbsorb.absorb(s, w, mc0, chaos[0], 0) == "")
	var mc1 := _mat(s, chaos[1])
	_check("w_chaos_second_reject", XAffixAbsorb.absorb(s, w, mc1, chaos[1], 1).begins_with("混沌神话特效最多吸取 1 条") and _has(s, mc1)
		and w[XAffixAbsorb.KEY] == [chaos[0]])
	_check("w_chaos_1to1", XAffixAbsorb.absorb(s, w, mc1, chaos[1], 0) == "" and w[XAffixAbsorb.KEY] == [chaos[1]])
	var md := _mat(s, mod[0])
	var md2 := _mat(s, mod[0])
	_check("w_dup_allowed_weapon", XAffixAbsorb.absorb(s, w, md, mod[0], 1) == "" and XAffixAbsorb.absorb(s, w, md2, mod[0], 2) == "")  # 专武同条重复照原版
	# R1 P2-2：红袜子开关关掉，专武照样不收灵影
	var spirit := XXmasGear.grant(s, "armor", XXmas.ARMOR_MOUNT_SPIRIT)
	if XItemMarks.is_locked(s, spirit):
		XItemMarks.toggle_lock(s, spirit)
	var sx := XAffixAbsorb.extra_affixes(spirit)
	XAffixAbsorb.STOCKING = false
	_check("w_spirit_has_extras", not sx.is_empty())
	_check("w_spirit_not_material_stocking_off", not XAffixAbsorb.materials(s, w).any(func(e): return is_same(e, spirit)))
	var kw := JSON.stringify(w.get(XAffixAbsorb.KEY))
	_check("w_spirit_reject_stocking_off", not sx.is_empty() and XAffixAbsorb.absorb(s, w, spirit, sx[0], 0) == "「圣冬雪夜灵影」不可作为吸取材料。"
		and _has(s, spirit) and JSON.stringify(w.get(XAffixAbsorb.KEY)) == kw)
	XAffixAbsorb.STOCKING = true
	# 旧档：三格里两条混沌（D373 前吸的）
	var old := XGear.create("weapon", wid, s)
	s.register_gear(old)
	old[XAffixAbsorb.KEY] = [chaos[0], chaos[1], mod[0]]
	a.equips[0] = old
	w = {}
	a.refresh_passive()
	var v: Dictionary = a.equip_list()[0]
	_check("old_both_chaos_live", _note_has(v, chaos[0]) and _note_has(v, chaos[1]) and _note_has(v, mod[0]))
	var mn := _mat(s, mod[1])
	_check("old_non_chaos_swap", XAffixAbsorb.absorb(s, old, mn, mod[1], 2) == "" and old[XAffixAbsorb.KEY] == [chaos[0], chaos[1], mod[1]])
	var mc2 := _mat(s, chaos[2])
	_check("old_new_chaos_into_non_chaos_reject", XAffixAbsorb.absorb(s, old, mc2, chaos[2], 2) != "" and _has(s, mc2))
	_check("old_chaos_replace_chaos_reject", XAffixAbsorb.absorb(s, old, mc2, chaos[2], 0) != "" and _has(s, mc2)
		and old[XAffixAbsorb.KEY] == [chaos[0], chaos[1], mod[1]])
	var rows := XMerchant29Page.slot_rows(s, old)
	_check("old_rows_three", rows.size() == 3 and rows.all(func(r): return r.enabled))
	# 先把多余混沌换成非混沌，之后才能写别的混沌
	var mn2 := _mat(s, mod[2])
	_check("old_fix_then_ok", XAffixAbsorb.absorb(s, old, mn2, mod[2], 1) == "" and XAffixAbsorb.absorb(s, old, mc2, chaos[2], 0) == ""
		and old[XAffixAbsorb.KEY] == [chaos[2], mod[2], mod[1]], old.get(XAffixAbsorb.KEY))
	# 旧档多混沌存读一致（不截、不清）
	old[XAffixAbsorb.KEY] = [chaos[0], chaos[1], mod[0]]
	XAffixAbsorb.revision += 1
	_check("old_save", kit.save())
	var back := kit.reload()
	if _check("old_loaded", back != null):
		var bw = back.actor(aid).equips[0]
		_check("old_load_slots", bw is Dictionary and _ids(XAffixAbsorb.absorptions(bw)) == _ids([chaos[0], chaos[1], mod[0]]))
		var bv: Dictionary = back.actor(aid).equip_list()[0]
		_check("old_load_view", _note_has(bv, chaos[0]) and _note_has(bv, chaos[1]))
	# 开关回退：不限
	XAffixAbsorb.CHAOS_LIMIT = false
	_check("switch_off_no_limit", XAffixAbsorb.slot_error({XAffixAbsorb.KEY: [chaos[0]], "kind": "weapon"}, chaos[1], 1) == "")
	XAffixAbsorb.CHAOS_LIMIT = true


func _run() -> void:
	kit = Kit.new("xiyou_xmas_absorb")
	XXmas.ENABLED = true
	XXmas.reset_clock_overrides()
	var cfg: Dictionary = XAbyssMerchant.config()
	var mod: Array = (cfg.affixes.mod as Array).slice(0, 3).map(_d)
	var chaos: Array = (cfg.affixes.chaos as Array).slice(0, 3).map(_d)
	_check("cfg_pools", mod.size() == 3 and chaos.size() == 3 and chaos.all(func(c): return XAffixAbsorb.is_chaos(c)) and not mod.any(func(c): return XAffixAbsorb.is_chaos(c)))
	XAffixAbsorb.listeners.append(func(s, t, slot, d): heard.append([s, t, slot, d]))
	_test_stocking(mod, chaos)
	_test_weapon(mod, chaos)
	XAffixAbsorb.listeners.clear()
	XState.current = null
	kit.teardown()
	var passed := results.filter(func(x): return x.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
