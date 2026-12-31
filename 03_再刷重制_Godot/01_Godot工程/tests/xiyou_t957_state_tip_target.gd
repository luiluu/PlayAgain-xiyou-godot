extends Node
## 【小A·T957·未经审查】状态弹窗按谁身上写数专项测试：
## 1. 5 件原豁免装备（W:2003、W:1658、W:4002、A:3843、A:3864）逐件断言 卡面＝弹窗＝实战（含 XSkinCard 与 XSkinGearDetail 真渲染点击）
## 2. 全装备卡（含表外深渊武器）与全技能卡全扫描，卡面与点击弹窗对不上的为 0
## 3. 状态页点开照身上实际的人写（自己挂 vs 队友挂 vs 敌人身上、叠层），照旧
## 4. 分不清对象的写状态本身的数，不猜（不封 self 线、不折敌人暴击上限）
## 5. 西游档零变动
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const C := preload("res://modes/xiyou/core/tianqi_gear_card.gd")

var passed := 0
var total := 0
var _re_comma: RegEx
var _re_turns: RegEx


func _check(n: String, ok: bool, got = "") -> void:
	total += 1
	passed += 1 if ok else 0
	if not ok:
		print("✗ ", n, " ", str(got).left(900))


func _ready() -> void:
	_re_comma = RegEx.create_from_string("(?<=\\d),(?=\\d)")
	_re_turns = RegEx.create_from_string("（[^（）]*回合）$")
	_run.call_deferred()


func _uncomma(s: String) -> String:
	return _re_comma.sub(s, "", true)


func _wear(b: XBattler, ids: Array, from = null) -> void:
	b.state_ids.clear()
	b.state_origins.clear()
	b.state_ids.append_array(ids)
	b.foe_states_ours = {}
	for id in ids:
		b.foe_states_ours[id] = true
		if from != null:
			b.state_origins[id] = weakref(from)
	b.param_mark_dirty()
	b.param_refresh()
	b.refresh_passive()


func _hit(lg: XBattleLogic, u: XBattler, t: XBattler, crit: bool) -> float:
	var item: Dictionary = XDB.rec("Skills", 1).duplicate(true)
	item.merge({"note": "", "meta": {}, "effects": [], "hitType": 0}, true)
	item.damage.merge({"type": 1, "elementId": 1, "critical": crit, "variance": 0}, true)
	return float(XDamage.calculate(item, u, t, {"preview": true, "variance": false, "critical": crit, "rawValue": 1.0e7, "vars": lg.vars(), "battleRound": 1, "tianqi_logic": lg}).value)


func _open_card_hit(card: XSkinCard, sid: int, match_text := "") -> Dictionary:
	card.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	var hits: Array = card.state_hits()
	for h in hits:
		if int(h.state_id) == sid and (match_text == "" or str(h.name) == match_text):
			card.close_state_popup()
			var opened := card.open_state_popup(int(h.state_id), h.rect, false, str(h.get("turns_override", "")), str(h.get("target", "")))
			return {"opened": opened, "hit": h, "popup": card.state_popup_data()}
	return {"opened": false, "hit": {}, "popup": {}, "all_hits": hits}


func _open_detail_hit(det: XSkinGearDetail, sid: int) -> Dictionary:
	det.body.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	for h in det.state_hits():
		if int(h.state_id) == sid:
			det.close_state_popup()
			var host := det._ensure_state_host()
			var opened := host.open_state_popup(int(h.state_id), h.rect, false, str(h.get("turns_override", "")), str(h.get("target", "")))
			return {"opened": opened, "hit": h, "popup": host.state_popup_data()}
	return {"opened": false, "hit": {}, "popup": {}, "all_hits": det.state_hits()}


## T1023 起极光剑一的天之帝王挂自己；「挂给敌人」的样例只在读它那一条时关开关取旧数据
func _old_data(old: bool) -> void:
	if XTianqiBase.TUNE_T1023 == old:
		XTianqiBase.TUNE_T1023 = not old
		XTianqiSkills.reload_table()


func _run() -> void:
	var kit := Kit.new("t957_state_tip_target")
	var s := Kit.new_game()
	s.map_id = 4
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create("0000000000000957"))
	var a: XActor = lg.actors[0]
	var mate: XActor = lg.actors[1]
	a.change_level(81)
	mate.change_level(81)
	var foe: XEnemy = lg.enemies[0]

	var host := Control.new()
	host.size = Vector2(1280, 1800)
	add_child(host)
	var card := XSkinCard.new()
	card.position = Vector2(20, 20)
	card.size = Vector2(520, 1760)
	card.fold = false
	host.add_child(card)
	var det := XSkinGearDetail.new()
	host.add_child(det)
	det.position = Vector2(560, 20)
	det.size = Vector2(680, 1760)

	await _test_five_gears(a, mate, foe, lg, card, det)
	await _test_same_name_w4002(a, card)
	await _test_drop_detail_panel(host)
	_test_full_gear_scan(a)
	_test_full_skill_scan(a)
	_test_p21_party_dual(lg, a, mate, foe)
	_test_p22_counter_attacker_target()
	_test_p31_real_cast_by_scope(s, a, mate)
	_test_status_page_unchanged(a, mate, foe)
	await _test_unknown_target_no_guess(card)
	_test_xiyou_unchanged()

	host.queue_free()
	kit.teardown()
	print('TEST_RESULT={"passed":%d,"total":%d}' % [passed, total])
	get_tree().quit.call_deferred(0 if passed == total else 1)


## 1. 5 件逐件断言：卡面（XSkinCard＋XSkinGearDetail）＝ 弹窗 ＝ 实战
func _test_five_gears(a: XActor, mate: XActor, foe: XEnemy, lg: XBattleLogic, card: XSkinCard, det: XSkinGearDetail) -> void:
	# 实测基线伤害与六维
	_wear(mate, [])
	_wear(foe, [])
	var mate_atk0 := float(mate.atk)
	var mate_crit0 := _hit(lg, mate, foe, true)
	var foe_hit0 := _hit(lg, foe, mate, false)

	var cases := [
		{"kind": "weapon", "gid": 2003, "sid": 336, "target": XTianqiStateTip.TARGET_ALLY, "want_sub": "爆伤 +200%", "crit_add": 2.0, "stat_pct": 0.35},
		{"kind": "armor", "gid": 3843, "sid": 411, "target": XTianqiStateTip.TARGET_ALLY, "want_sub": "爆伤 +60%", "crit_add": 0.60, "stat_pct": 0.22},
		{"kind": "armor", "gid": 3864, "sid": 413, "target": XTianqiStateTip.TARGET_ALLY, "want_sub": "爆伤 +75%", "crit_add": 0.75, "stat_pct": 0.27},
		{"kind": "weapon", "gid": 1658, "sid": 298, "target": XTianqiStateTip.TARGET_ENEMY, "want_sub": "伤害 +50%", "dmg_mult": 1.50},
		{"kind": "weapon", "gid": 4002, "sid": 2729, "target": XTianqiStateTip.TARGET_ENEMY, "want_sub": "暴击率提高到上限", "enemy_cri_cap": true, "old": true},
		{"kind": "weapon", "gid": 4002, "sid": 2729, "target": XTianqiStateTip.TARGET_SELF, "want_sub": "暴击率 +150%"},
	]
	for c in cases:
		_old_data(c.has("old"))
		var it := XGear.template(str(c.kind), int(c.gid))
		var d := XHelpCard.skin_card_data(XHelpCard.content(it, str(c.kind), false, 300.0), it, a)
		card.setup(d)
		det._key = []  # 详情按装备内容缓存，测试中途换了开关要让它重画
		det.set_data(it, a, null, false)
		var card_res := await _open_card_hit(card, int(c.sid))
		var det_res := await _open_detail_hit(det, int(c.sid))

		# 找到装备卡上该状态对应的行文本
		var row_txt := ""
		for sec in d.get("sections", []):
			for kv in sec.get("kv_rows", []):
				if int(kv.get("sid", 0)) == int(c.sid):
					row_txt = str(kv.get("text", ""))
					break
		var pop_eff := str(card_res.popup.get("effect", ""))
		var det_eff := str(det_res.popup.get("effect", ""))
		var label := "%s:%d(ST:%d)" % [str(c.kind)[0].to_upper(), int(c.gid), int(c.sid)]

		_check("%s 卡面＝弹窗（XSkinCard）" % label,
			bool(card_res.opened)
			and str(card_res.hit.get("target", "")) == str(c.target)
			and pop_eff.contains(str(c.want_sub))
			and _uncomma(row_txt).contains(pop_eff),
			{"row": row_txt, "pop": pop_eff, "target": card_res.hit.get("target", "")})
		_check("%s 卡面＝弹窗（XSkinGearDetail）" % label,
			bool(det_res.opened)
			and str(det_res.hit.get("target", "")) == str(c.target)
			and det_eff == pop_eff,
			{"det": det_eff, "pop": pop_eff, "target": det_res.hit.get("target", "")})

		# 实战断言
		if c.has("crit_add"):
			_wear(mate, [int(c.sid)], a)
			var mate_crit1 := _hit(lg, mate, foe, true)
			var want_ratio := (1.5 + float(c.crit_add)) / 1.5
			var got_ratio := mate_crit1 / mate_crit0
			var atk_ratio := float(mate.atk) / mate_atk0
			var want_atk := 1.0 + float(c.stat_pct)
			_check("%s 队友实战暴击＋六维＝弹窗" % label,
				absf(got_ratio - want_ratio) < 0.01 and absf(atk_ratio - want_atk) < 0.01,
				{"crit_ratio": got_ratio, "want_crit": want_ratio, "atk_ratio": atk_ratio, "want_atk": want_atk})
			_wear(mate, [])
		elif c.has("dmg_mult"):
			_wear(foe, [int(c.sid)], a)
			var foe_hit1 := _hit(lg, foe, mate, false)
			var got_dmg := foe_hit1 / foe_hit0
			_check("%s 敌人实战增伤＝弹窗" % label,
				absf(got_dmg - float(c.dmg_mult)) < 0.01,
				{"got": got_dmg, "want": c.dmg_mult})
			_wear(foe, [])
		elif bool(c.get("enemy_cri_cap", false)):
			_wear(foe, [int(c.sid)], a)
			var foe_cri := float(foe.cri)
			_check("%s 敌人实战暴击率封顶（<1.5）＝弹窗" % label,
				foe_cri > 0.0 and foe_cri < 1.0,
				{"foe_cri": foe_cri})
			_wear(foe, [])
	_old_data(false)
	card.close_state_popup()
	det.close_state_popup()


## 额外确认：W:4002 两条同名「碎魂斩邪」（839 双攻 +40%、840 双攻 −35%）各点各的都对得上
func _test_same_name_w4002(a: XActor, card: XSkinCard) -> void:
	var it := XGear.template("weapon", 4002)
	var d := XHelpCard.skin_card_data(XHelpCard.content(it, "weapon", false, 300.0), it, a)
	card.setup(d)
	var r839 := await _open_card_hit(card, 839)
	var r840 := await _open_card_hit(card, 840)
	_check("W:4002 同名碎魂斩邪 839/840 各点各的",
		bool(r839.opened) and bool(r840.opened)
		and str(r839.popup.get("effect", "")) == "双攻 +40%"
		and str(r840.popup.get("effect", "")) == "双攻 −35%",
		{"839": r839.popup.get("effect", ""), "840": r840.popup.get("effect", "")})
	card.close_state_popup()


## 额外确认：从掉落物详情面板（XSkinDropDetail，T959）点状态，弹窗也按那一行的对象写数（覆盖 self / ally / enemy）
func _test_drop_detail_panel(parent: Control) -> void:
	var panel := XSkinDropDetail.new()
	parent.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.position = Vector2.ZERO
	panel.size = Vector2(1280, 720)
	await get_tree().process_frame
	var cases := [
		{"kind": "weapon", "kind_int": 2, "gid": 1201, "sid": 145, "target": XTianqiStateTip.TARGET_SELF, "want": "火焰伤害 +30%"},
		{"kind": "weapon", "kind_int": 2, "gid": 2003, "sid": 336, "target": XTianqiStateTip.TARGET_ALLY, "want": "爆伤 +200%"},
		{"kind": "weapon", "kind_int": 2, "gid": 1658, "sid": 298, "target": XTianqiStateTip.TARGET_ENEMY, "want": "伤害 +50%"},
		{"kind": "weapon", "kind_int": 2, "gid": 4002, "sid": 2729, "target": XTianqiStateTip.TARGET_ENEMY, "want": "暴击率提高到上限", "old": true},
		{"kind": "weapon", "kind_int": 2, "gid": 4002, "sid": 2729, "target": XTianqiStateTip.TARGET_SELF, "want": "暴击率 +150%"},
		{"kind": "armor", "kind_int": 3, "gid": 3864, "sid": 413, "target": XTianqiStateTip.TARGET_ALLY, "want": "爆伤 +75%"},
	]
	var bad := []
	for c in cases:
		_old_data(c.has("old"))
		var it := XGear.template(str(c.kind), int(c.gid))
		panel.open_for({"kind": int(c.kind_int), "id": int(c.gid), "item": it, "rate": 0.05})
		await get_tree().process_frame
		await get_tree().process_frame
		var found := {}
		for h in panel.card.state_hits():
			if int(h.state_id) == int(c.sid):
				found = h
				break
		if found.is_empty():
			bad.append([c.gid, c.sid, "no_hit", panel.card.state_hits()])
			continue
		var r: Rect2 = found.rect
		if r.position.y < 0.0 or r.end.y > panel.card.size.y:
			panel.scroll_by(r.position.y - 24.0)
			await get_tree().process_frame
			await get_tree().process_frame
			for h2 in panel.card.state_hits():
				if int(h2.state_id) == int(c.sid):
					found = h2
					break
		var tapped := panel.card.try_tap_at((found.rect as Rect2).get_center())
		var pop := panel.card.state_popup_data()
		var eff := str(pop.get("effect", ""))
		if not tapped or panel.card.open_state_id() != int(c.sid) or panel.card.open_state_target() != str(c.target) or not eff.contains(str(c.want)):
			bad.append([c.gid, c.sid, tapped, panel.card.open_state_id(), panel.card.open_state_target(), c.target, eff, c.want])
		panel.card.close_state_popup()
	_old_data(false)
	panel.close()
	panel.queue_free()
	_check("掉落物详情面板点状态按行对象写数（self/ally/enemy 五件）", bad.is_empty(), bad)


## 2a. 全装备卡扫描（含表外深渊武器）：每条状态行点开弹窗，与卡面文本对不上的为 0
func _test_full_gear_scan(a: XActor) -> void:
	var checked_push := 0
	var checked_all := 0
	var bad_push := []
	var bad_other := []
	for db in ["Weapons", "Armors"]:
		var ids: Array = range(1, XDB.table(db).size()).filter(func(i): return XDB.table(db)[i] is Dictionary)
		if db == "Weapons":
			ids.append_array(XTianqiAbyssWeapons.ids().filter(func(i): return XTianqiAbyssWeapons.has_new("Weapons", int(i)) and int(i) >= XDB.table(db).size()))
		for i in ids:
			var kind := "weapon" if db == "Weapons" else "armor"
			var it := XGear.template(kind, int(i))
			if it.is_empty():
				continue
			var d := XHelpCard.skin_card_data(XHelpCard.content(it, kind, false, 300.0), it, a)
			var hints: Array = d.get("state_hints", [])
			for sec in d.get("sections", []):
				var tag := str(sec.get("tag", ""))
				if tag in ["detail", "flavor", "desc_only"]:
					continue
				for kv in sec.get("kv_rows", []):
					var lbl := str(kv.get("head", kv.get("label", "")))
					if bool(kv.get("dim", false)) or str(kv.get("group", "")) == "套装" or lbl in ["消耗", "冷却", "等级", "熟练", "上限", "极限", "伤害", "武器"]:
						continue
					var txt := XStatText.show(str(kv.get("text", "")))
					var row_hints: Array = ([int(kv.sid)] + hints) if int(kv.get("sid", 0)) > 0 else hints
					var row_tgt := str(kv.get("state_target", ""))
					var spans := XTianqiStateTip.find_spans(txt, row_hints)
					if kv.has("sid") and bool(kv.get("exact", false)):
						var sid := int(kv.sid)
						var st := XDB.rec("States", sid)
						var nm := str(st.get("name", "")).strip_edges()
						if nm.length() >= 2 and not nm.is_valid_int() and XTianqiStateTip.effect_text(st, row_tgt) != "":
							checked_push += 1
							var matched := spans.filter(func(sp): return int(sp.state_id) == sid)
							var pd := XTianqiStateTip.popup_data(sid, str(matched[0].get("turns_override", "")) if not matched.is_empty() else "", row_tgt)
							var peff := XStatText.show(str(pd.get("effect", "")))
							if peff == "" or not _uncomma(txt).contains(_uncomma(peff)):
								bad_push.append(["%s:%d" % [db[0], i], "text_mismatch", sid, row_tgt, txt, peff])
					for sp in spans:
						checked_all += 1
						var pd2 := XTianqiStateTip.popup_data(int(sp.state_id), str(sp.get("turns_override", "")), row_tgt)
						var peff2 := XStatText.show(str(pd2.get("effect", "")))
						if peff2 == "":
							bad_other.append(["%s:%d" % [db[0], i], int(sp.state_id), row_tgt, txt])
						elif kv.has("sid") and bool(kv.get("exact", false)) and int(sp.state_id) == int(kv.sid) and not _uncomma(txt).contains(_uncomma(peff2)):
							bad_other.append(["%s:%d" % [db[0], i], "hit_mismatch", int(sp.state_id), row_tgt, txt, peff2])
	_check("全装备卡状态行扫完（%d 条 exact 行、%d 处可点），对不上的为 0" % [checked_push, checked_all],
		checked_push > 300 and bad_push.is_empty() and bad_other.is_empty(),
		{"bad_push": bad_push.slice(0, 10), "bad_other": bad_other.slice(0, 10)})


## 2b. 全技能卡扫描：完整说明＝弹窗，且所有可点状态行对象准确、对不上的为 0
func _test_full_skill_scan(a: XActor) -> void:
	var checked_detail := 0
	var checked_kv := 0
	var bad_detail := []
	var bad_kv := []
	for r in XDB.table("Skills"):
		if not r is Dictionary or str(r.get("name", "")) == "":
			continue
		var sk := XDB.rec("Skills", int(r.id))
		var d := XHelpCard.skin_card_data(XHelpCard.content(sk, "skill", false, 300.0), sk, a)
		var hints: Array = d.get("state_hints", [])
		var eff_by_nm := {}
		for e in sk.get("effects", []):
			if e is Dictionary and int(e.get("code", 0)) == 21 and int(e.get("dataId", 0)) > 1:
				var st_id := int(e.dataId)
				var nm := str(XDB.rec("States", st_id).get("name", "")).strip_edges()
				if nm != "" and not eff_by_nm.has(nm):
					eff_by_nm[nm] = st_id
		# 完整说明与弹窗对照
		if not eff_by_nm.is_empty():
			var drows := []
			XTianqiSkillCategory._append_state_details(sk, drows)
			for row in drows:
				var t := str(row.text)
				var idx := t.find("：")
				if idx <= 0:
					continue
				var nm := t.left(idx)
				if not eff_by_nm.has(nm):
					continue
				var sid: int = eff_by_nm[nm]
				var body: String = _re_turns.sub(t.substr(idx + 1), "")
				var tgt := XTianqiStateTip.skill_state_target(sk, sid)
				var pop := str(XTianqiStateTip.popup_data(sid, "", tgt).get("effect", ""))
				checked_detail += 1
				if body.replace(" ", "") != pop.replace(" ", ""):
					bad_detail.append([int(r.id), sid, tgt, body, pop])
		# 技能卡主区域可点状态行对照
		var self_names := []
		for sid_s in XTianqiSkills.spec(int(r.id)).get("self_states", []):
			var sn := str(XDB.rec("States", int(sid_s)).get("name", "")).strip_edges()
			if sn != "":
				self_names.append(sn)
		for sec in d.get("sections", []):
			var prev_lbl := ""
			for kv in sec.get("kv_rows", []):
				var lbl := str(kv.get("label", ""))
				var full_lbl := lbl if lbl != "" else prev_lbl
				if lbl != "":
					prev_lbl = lbl
				if bool(kv.get("dim", false)) or full_lbl in ["消耗", "冷却", "等级", "熟练", "上限", "极限", "伤害", "武器"]:
					continue
				var txt := XStatText.show(str(kv.get("text", "")))
				var row_tgt := str(kv.get("state_target", ""))
				for sp in XTianqiStateTip.find_spans(txt, hints):
					checked_kv += 1
					var sid := int(sp.state_id)
					var want_tgt := XTianqiStateTip.TARGET_SELF if (not self_names.is_empty() and self_names.any(func(sn): return txt.contains(str(sn)))) else XTianqiStateTip.skill_state_target(sk, 0, txt, full_lbl)
					var pd := XTianqiStateTip.popup_data(sid, str(sp.get("turns_override", "")), row_tgt)
					var want_eff := XTianqiStateTip.effect_text(XDB.rec("States", sid), want_tgt)
					if row_tgt != want_tgt or str(pd.get("effect", "")) != want_eff or want_eff == "":
						bad_kv.append([int(r.id), sid, row_tgt, want_tgt, txt, pd.get("effect", ""), want_eff])
	_check("全技能卡扫完（%d 条完整说明、%d 处可点），对不上的为 0" % [checked_detail, checked_kv],
		checked_detail > 300 and checked_kv > 500 and bad_detail.is_empty() and bad_kv.is_empty(),
		{"bad_detail": bad_detail.slice(0, 10), "bad_kv": bad_kv.slice(0, 10)})

	# 抽检关键技能对象
	var sk10549 := XDB.rec("Skills", 10549)  # 麒麟天护 scope=8 全队（自己≠队友写双口径）
	var pd10549 := XTianqiStateTip.popup_data(2757, "", XTianqiStateTip.skill_state_target(sk10549, 2757))
	var sk749 := XDB.rec("Skills", 749)  # 冷血 scope=11 自身
	var pd749 := XTianqiStateTip.popup_data(65, "", XTianqiStateTip.skill_state_target(sk749, 65))
	var sk9943 := XDB.rec("Skills", 9943)  # 界王拳 scope=11 自身
	var pd9943 := XTianqiStateTip.popup_data(2567, "", XTianqiStateTip.skill_state_target(sk9943, 2567))
	var sk1888 := XDB.rec("Skills", 1888)  # 蛊毒风暴 scope=2 敌人
	var pd1888 := XTianqiStateTip.popup_data(181, "", XTianqiStateTip.skill_state_target(sk1888, 181))
	_check("技能对象抽检：10549(全队双口径)/749(自身)/9943(自身)/1888(敌人)",
		str(pd10549.effect) == "自身 六维 +40%，爆伤 +50%，队友 六维 +40%，爆伤 +100%"
		and str(pd749.effect) == "暴击率 +100%"
		and not str(pd9943.effect).contains("对首领")
		and str(pd1888.effect).contains("对首领每回合上限 5%"),
		{"10549": pd10549.effect, "749": pd749.effect, "9943": pd9943.effect, "1888": pd1888.effect})


func _hit_elem(lg: XBattleLogic, u: XBattler, t: XBattler, elem: int, crit: bool) -> float:
	var item: Dictionary = XDB.rec("Skills", 1).duplicate(true)
	item.merge({"note": "", "meta": {}, "effects": [], "hitType": 0}, true)
	item.damage.merge({"type": 1, "elementId": elem, "critical": crit, "variance": 0}, true)
	return float(XDamage.calculate(item, u, t, {"preview": true, "variance": false, "critical": crit, "rawValue": 1.0e7, "vars": lg.vars(), "battleRound": 1, "tianqi_logic": lg}).value)


## P2-1：全队类（scope 7/8/12 含施放者本人）全库列出真会不一样的 4 招 5 状态，实战施放分别验施放者与队友实得数，
## 以及一致的招照旧写一行
func _test_p21_party_dual(lg: XBattleLogic, a: XActor, mate: XActor, foe: XEnemy) -> void:
	# 1. 全库普查 scope 7/8/12 中 self != ally 的全部技能-状态对
	var found_diff := []
	for r in XDB.table("Skills"):
		if not r is Dictionary or str(r.get("name", "")) == "":
			continue
		var sk := XDB.rec("Skills", int(r.id))
		if not (int(sk.get("scope", 0)) in [7, 8, 12]):
			continue
		for hid in XTianqiStateTip.extract_hints(sk):
			var sid := int(hid)
			if sid >= XTianqiStateTip.TERM_BASE:
				continue
			var st := XDB.rec("States", sid)
			var s_txt := XTianqiStateTip.effect_text(st, XTianqiStateTip.TARGET_SELF)
			var a_txt := XTianqiStateTip.effect_text(st, XTianqiStateTip.TARGET_ALLY)
			if s_txt != a_txt:
				found_diff.append([int(r.id), sid])
	var want_pairs := [[5738, 1529], [5783, 1555], [7062, 1599], [10549, 2757], [10549, 2758]]
	_check("P2-1 全库 scope 7/8/12 自己≠队友仅 4 招 5 状态",
		found_diff == want_pairs,
		{"found": found_diff, "want": want_pairs})

	# 2. 实战施放这 4 招，分别量施放者（a）与队友（mate）的实得状态与伤害倍率
	var had_7053 := a.skill_ids.has(7053)
	var p21_bad := []
	for spec in [
		# [sk_id, st_id, a_phys_mult, a_crit_mult, m_phys_mult, m_crit_mult]
		# 5738 -> 1529: 自己 伤害+30%、全系伤害+30% => 1.3*1.3=1.69; 队友 伤害+300%、全系伤害+300% => 4.0*4.0=16.0
		[5738, 1529, 1.69, 1.69, 16.0, 16.0],
		# 5783 -> 1555 (+1560 伤害+5%): 自己 1.3(全系)*1.05(1560)=1.365; 队友 4.0(全系)*1.05(1560)=4.20
		[5783, 1555, 1.365, 1.365, 4.20, 4.20],
		# 7062 -> 1599 (+1598 伤害+5%): 自己 伤害封30%×爆伤封50% => 1.30 / 1.30*(2.0/1.5); 队友 伤害+105%×爆伤+100% => 2.05 / 2.05*(2.5/1.5)
		[7062, 1599, 1.30, 1.30 * (2.0 / 1.5), 2.05, 2.05 * (2.5 / 1.5)],
		# 10549 -> 2757(爆伤+100%) + 2758(伤害+50%、爆伤+50%): 自己 伤害封30%×爆伤封50% => 1.30 / 1.30*(2.0/1.5); 队友 伤害+50%×爆伤+150% => 1.50 / 1.50*(3.0/1.5)
		[10549, 2757, 1.30, 1.30 * (2.0 / 1.5), 1.50, 1.50 * (3.0 / 1.5)],
		[10549, 2758, 1.30, 1.30 * (2.0 / 1.5), 1.50, 1.50 * (3.0 / 1.5)],
	]:
		var sk_id := int(spec[0])
		var st_id := int(spec[1])
		# 7062 的 yepSeq 需要施放者会 7053 才给全队挂 1599；按该招施放前的同一角色状态量基线
		if sk_id == 7062 and not a.skill_ids.has(7053):
			a.learn_skill(7053)
		elif sk_id != 7062 and not had_7053 and a.skill_ids.has(7053):
			a.skill_ids.erase(7053)
		for b in lg.actors:
			_wear(b, [])
			b.hp = floorf(b.mhp * 0.6)
			b.mp = b.mmp
			b.tp = 100.0
		_wear(foe, [])
		var base_a_p := _hit_elem(lg, a, foe, 1, false)
		var base_a_c := _hit_elem(lg, a, foe, 1, true)
		var base_m_p := _hit_elem(lg, mate, foe, 1, false)
		var base_m_c := _hit_elem(lg, mate, foe, 1, true)
		var sk := XDB.rec("Skills", sk_id)
		lg.act(a, sk, a)
		a.param_mark_dirty(); a.param_refresh(); a.refresh_passive()
		mate.param_mark_dirty(); mate.param_refresh(); mate.refresh_passive()
		var st := XDB.rec("States", st_id)
		var got_on_both := a.state_ids.has(st_id) and mate.state_ids.has(st_id) and not XTianqiLedger.state_by_other(a, st_id) and XTianqiLedger.state_by_other(mate, st_id)
		var txt_a := C.state_text(st, a)
		var txt_m := C.state_text(st, mate)
		var tgt := XTianqiStateTip.skill_state_target(sk, st_id)
		var pop := str(XTianqiStateTip.popup_data(st_id, "", tgt).get("effect", ""))
		var want_pop := "自身 %s，队友 %s" % [txt_a, txt_m]
		var ra_p := _hit_elem(lg, a, foe, 1, false) / base_a_p
		var ra_c := _hit_elem(lg, a, foe, 1, true) / base_a_c
		var rm_p := _hit_elem(lg, mate, foe, 1, false) / base_m_p
		var rm_c := _hit_elem(lg, mate, foe, 1, true) / base_m_c
		var ratio_ok := absf(ra_p - float(spec[2])) < 0.02 and absf(ra_c - float(spec[3])) < 0.02 and absf(rm_p - float(spec[4])) < 0.02 and absf(rm_c - float(spec[5])) < 0.02
		if not got_on_both or tgt != XTianqiStateTip.TARGET_PARTY or pop != want_pop or not ratio_ok:
			p21_bad.append([sk_id, st_id, got_on_both, tgt, pop, want_pop, [ra_p, ra_c, rm_p, rm_c], spec.slice(2)])
	if not had_7053 and a.skill_ids.has(7053):
		a.skill_ids.erase(7053)
	for b in lg.actors:
		_wear(b, [])
	_check("P2-1 全队 4 招 5 状态实战施放：施放者＝自己段、队友＝队友段", p21_bad.is_empty(), p21_bad)

	# 3. 自己与队友封顶后一致的全队／友方招（scope 7/8）照旧写一行，不拆双口径（启封下 8028 圣光普照为 scope 9 倒下友方单体）
	var same_bad := []
	for pair in [[73, 31], [329, 36], [320, 31], [561, 47], [921, 92]]:
		var sk := XDB.rec("Skills", int(pair[0]))
		var sid := int(pair[1])
		var tgt := XTianqiStateTip.skill_state_target(sk, sid)
		var pop := str(XTianqiStateTip.popup_data(sid, "", tgt).get("effect", ""))
		var single := XTianqiStateTip.effect_text(XDB.rec("States", sid), XTianqiStateTip.TARGET_SELF)
		if tgt != XTianqiStateTip.TARGET_PARTY or pop != single or pop.contains("，队友 "):
			same_bad.append([pair, tgt, pop, single])
	_check("P2-1 自己＝队友的全队／友方招照旧写一行", same_bad.is_empty(), same_bad)


## P2-2：反击、受击时附给攻击者／来袭者等，按敌人算；不误伤受击自挂增益与伤害基数词
func _test_p22_counter_attacker_target() -> void:
	var want_enemy := [
		"受击时使攻击者附加「灼伤V」",
		"被攻击时对来袭者施加「天之帝王」",
		"反击时令攻击方陷入「黑日」",
		"被打时给进犯者挂上「邪毒入体」",
		"受到攻击时，使目标附加「灼伤IV」",
		"受击时来袭者有 50% 概率陷入「黑日」",
		"反击为物理伤害，附 1 层「裂伤」",
	]
	var bad_e := []
	for t in want_enemy:
		var got := XTianqiStateTip.infer_text_target(t)
		if got != XTianqiStateTip.TARGET_ENEMY:
			bad_e.append([t, got])
	var pop_cri := str(XTianqiStateTip.popup_data(2729, "", XTianqiStateTip.infer_text_target("被攻击时对来袭者施加「天之帝王」")).get("effect", ""))
	var pop_harm := str(XTianqiStateTip.popup_data(298, "", XTianqiStateTip.infer_text_target("受击时使攻击者附加「黑日」")).get("effect", ""))
	var pop_dot := str(XTianqiStateTip.popup_data(21, "", XTianqiStateTip.infer_text_target("受击时使攻击者附加「灼伤V」")).get("effect", ""))
	var not_enemy := [
		"受击时触发 3 回合「昂首」（伤害 +3%、爆伤 +6%）",
		"受到伤害时有 20% 概率获得「世界树赐福」",
		"每回合受到攻击者物攻 10% 的伤害",
	]
	var bad_ne := []
	for t in not_enemy:
		var got := XTianqiStateTip.infer_text_target(t)
		if got == XTianqiStateTip.TARGET_ENEMY:
			bad_ne.append([t, got])
	_check("P2-2 反击／受击给攻击者按敌人算且不误伤自挂与基数词",
		bad_e.is_empty() and bad_ne.is_empty()
		and pop_cri == "暴击率提高到上限"
		and pop_harm == "伤害 +50%"
		and pop_dot.contains("对首领每回合上限 5%"),
		{"bad_e": bad_e, "bad_ne": bad_ne, "cri": pop_cri, "harm": pop_harm, "dot": pop_dot})


## P3-1：真对照——抽启封实际出现的全部 11 种 scope（1～11，启封无 scope 12 技能）：
## 1～9、11 每种抽 3～4 招；scope 10 全库仅 5727、8021 共 2 招在启封下真实附状态（其余 7 招纯复活回血），全量覆盖。
## 实际施放看状态落在谁身上、实人数值是多少，再与弹窗逐一比对
func _test_p31_real_cast_by_scope(s: XState, _a: XActor, _mate: XActor) -> void:
	# 用训练用木桩（Troop 70：高血打不死、无闪避、无异常抗性）实测敌方与友方全部 11 种 scope
	var lg := XBattleLogic.new()
	lg.setup(70, s, XBattleRandom.create("0000000000000958"))
	var samples := [
		# [scope, sk_id, st_id]
		[1, 103, 12], [1, 107, 17], [1, 123, 365],
		[2, 80, 32], [2, 207, 18], [2, 323, 33],
		[3, 267, 22], [3, 6057, 264], [3, 6107, 264],
		[4, 138, 17], [4, 279, 23], [4, 325, 19],
		[5, 146, 22], [5, 257, 14], [5, 360, 19],
		[6, 731, 19], [6, 777, 69], [6, 5168, 521],
		[7, 73, 31], [7, 329, 36], [7, 482, 42],
		[8, 320, 31], [8, 561, 47], [8, 921, 92], [8, 10549, 2757],
		[9, 2698, 278], [9, 5659, 1183], [9, 7165, 1655],
		[10, 5727, 10821], [10, 8021, 1366],
		[11, 749, 65], [11, 1179, 119], [11, 9943, 2567],
	]
	var tested := 0
	var bad := []
	for item in samples:
		var sc := int(item[0])
		var sk_id := int(item[1])
		var st_id := int(item[2])
		var caster: XActor = lg.actors[0]
		var buddy: XActor = lg.actors[1]
		var sk: Dictionary = XDB.rec("Skills", sk_id)
		for b in lg.actors:
			b.immortal = false
			_wear(b, [])
			b.hp = b.mhp
			b.mp = b.mmp
			b.tp = 100.0
		for e in lg.enemies:
			e.immortal = false
			_wear(e, [])
			e.hp = e.mhp
		if sc in [9, 10]:
			buddy.hp = 0.0
			buddy.add_state(1)
		var tgt_b: XBattler = lg.enemies[0] if sc in [1, 2, 3, 4, 5, 6] else (buddy if sc in [7, 9, 10] else caster)
		lg.act(caster, sk, tgt_b)
		for b in lg.actors:
			b.param_mark_dirty(); b.param_refresh(); b.refresh_passive()
		for e in lg.enemies:
			e.param_mark_dirty(); e.param_refresh(); e.refresh_passive()
		var st := XDB.rec("States", st_id)
		var pop_tgt := XTianqiStateTip.skill_state_target(sk, st_id)
		var pop := str(XTianqiStateTip.popup_data(st_id, "", pop_tgt).get("effect", ""))
		tested += 1
		if sc in [1, 2, 3, 4, 5, 6]:
			var landed: Array = lg.enemies.filter(func(e): return e.state_ids.has(st_id))
			if landed.is_empty():
				bad.append([sc, sk_id, st_id, "not_landed_on_enemy"])
				continue
			var holder: XEnemy = landed[0]
			var real_txt := C.state_text(st, holder)
			if pop != real_txt:
				bad.append([sc, sk_id, st_id, "enemy_mismatch", pop, real_txt])
		elif sc == 11:
			if not caster.state_ids.has(st_id):
				bad.append([sc, sk_id, st_id, "not_landed_on_self"])
				continue
			var real_txt := C.state_text(st, caster)
			if pop != real_txt:
				bad.append([sc, sk_id, st_id, "self_mismatch", pop, real_txt])
		elif sc in [9, 10]:
			if not buddy.state_ids.has(st_id):
				bad.append([sc, sk_id, st_id, "not_landed_on_revived_ally"])
				continue
			var real_txt := C.state_text(st, buddy)
			if pop != real_txt:
				bad.append([sc, sk_id, st_id, "ally_mismatch", pop, real_txt])
		elif sc in [7, 8, 12]:
			# sc=7 单体友方再补施放一次给施放者自己，验证两人都能挂上且与弹窗一致
			if sc == 7:
				lg.act(caster, sk, caster)
				caster.param_mark_dirty(); caster.param_refresh(); caster.refresh_passive()
			if not caster.state_ids.has(st_id) or not buddy.state_ids.has(st_id):
				bad.append([sc, sk_id, st_id, "not_landed_on_party", caster.state_ids.has(st_id), buddy.state_ids.has(st_id)])
				continue
			var real_self := C.state_text(st, caster)
			var real_ally := C.state_text(st, buddy)
			var want_pop := real_self if real_self == real_ally else "自身 %s，队友 %s" % [real_self, real_ally]
			if pop != want_pop:
				bad.append([sc, sk_id, st_id, "party_mismatch", pop, want_pop])
	for b in lg.actors:
		_wear(b, [])
	_check("P3-1 启封全部 11 种 scope 抽样 33 招真施放对照（落人＋实人数值＝弹窗）",
		tested == samples.size() and bad.is_empty(),
		{"tested": tested, "bad": bad.slice(0, 10)})


## 3. 状态页照身上实际的人写，照旧
func _test_status_page_unchanged(a: XActor, mate: XActor, foe: XEnemy) -> void:
	# 自己给自己挂 336 -> self 线封顶 爆伤 +50%
	_wear(a, [336], null)
	var self_rows := XPartyStatusPanel.rows_for(a).filter(func(r): return r.id is int and r.id == 336)
	# 队友给角色挂 336 -> ally 不封顶 爆伤 +200%
	_wear(a, [336], mate)
	var ally_rows := XPartyStatusPanel.rows_for(a).filter(func(r): return r.id is int and r.id == 336)
	# 敌人身上挂 298 / 2729 -> 敌人实得数
	_wear(foe, [298], a)
	var foe_298 := XBossStatus.entries(foe).filter(func(r): return r.id is int and r.id == 298)
	_wear(foe, [2729], a)
	var foe_2729 := XBossStatus.entries(foe).filter(func(r): return r.id is int and r.id == 2729)
	# 叠层状态 1323
	_wear(a, [1323], null)
	a.state_floors[1323] = 3
	a.param_mark_dirty()
	a.param_refresh()
	var stack_rows := XPartyStatusPanel.rows_for(a).filter(func(r): return r.id is int and r.id == 1323)
	a.state_floors.erase(1323)
	_wear(a, [])
	_wear(foe, [])
	_check("状态页／首领面板照身上实际的人写，照旧",
		not self_rows.is_empty() and str(self_rows[0].description).contains("爆伤 +50%")
		and not ally_rows.is_empty() and str(ally_rows[0].description).contains("爆伤 +200%")
		and not foe_298.is_empty() and str(foe_298[0].description) == "伤害 +50%"
		and not foe_2729.is_empty() and str(foe_2729[0].description) == "暴击率提高到上限"
		and not stack_rows.is_empty() and str(stack_rows[0].description) == "暴击率 +6%",
		{"self": self_rows, "ally": ally_rows, "foe298": foe_298, "foe2729": foe_2729, "stack": stack_rows})


## 4. 分不清对象的，写状态本身的数，不猜
func _test_unknown_target_no_guess(card: XSkinCard) -> void:
	var p336 := str(XTianqiStateTip.popup_data(336).get("effect", ""))
	var p298 := str(XTianqiStateTip.popup_data(298).get("effect", ""))
	var p2729 := str(XTianqiStateTip.popup_data(2729).get("effect", ""))
	var p810 := str(XTianqiStateTip.popup_data(810).get("effect", ""))
	_check("分不清对象直接查询：写状态本身的数，不猜",
		p336.contains("爆伤 +200%")
		and p298 == "伤害 +50%"
		and p2729 == "暴击率 +150%"
		and p810.contains("爆伤 +100%") and p810.contains("伤害 +100%") and not p810.contains("对首领"),
		{"336": p336, "298": p298, "2729": p2729, "810": p810})

	# 在无对象信息的卡片行上点击状态名，弹窗 target == "" 且写状态本身的数
	card.setup({
		"title": "未知对象测试",
		"sections": [{"title": "", "size": XUiSkin.FS_AUX_MAX, "tag": "misc", "kv_rows": [
			{"label": "说明", "text": "提及「斡旋造化」与「天之帝王」", "color": XUiSkin.TEXT},
		]}],
		"state_hints": [336, 2729],
	})
	var r336 := await _open_card_hit(card, 336)
	var r2729 := await _open_card_hit(card, 2729)
	_check("卡片无对象行点击：target 为空且写状态本身",
		bool(r336.opened) and str(r336.hit.get("target", "")) == "" and str(r336.popup.get("effect", "")).contains("爆伤 +200%")
		and bool(r2729.opened) and str(r2729.hit.get("target", "")) == "" and str(r2729.popup.get("effect", "")) == "暴击率 +150%",
		{"336": r336.popup, "2729": r2729.popup})
	card.close_state_popup()


## 5. 西游档零变动
func _test_xiyou_unchanged() -> void:
	XState.current = XState.new_game(3, 1, [8])
	var same := true
	var detail := []
	for sid in [336, 411, 413, 298, 2729]:
		var st := XDB.rec("States", sid)
		var base := XTianqiStateTip.effect_text(st)
		for tgt in [XTianqiStateTip.TARGET_SELF, XTianqiStateTip.TARGET_ALLY, XTianqiStateTip.TARGET_ENEMY]:
			var got := XTianqiStateTip.effect_text(st, tgt)
			if got != base:
				same = false
				detail.append([sid, tgt, base, got])
	_check("西游档零变动（开关关闭且不随 target 变化）",
		not XTianqiStateTip.on() and not XTianqiGearCard.state_fx_on() and same,
		detail)
