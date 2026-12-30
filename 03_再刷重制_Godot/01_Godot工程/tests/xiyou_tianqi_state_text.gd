extends Node
## 【cc·T946 返修·未经审查】启封状态「实际改了什么」五处一致且等于实战数：我方状态页（XPartyStatusPanel.rows_for）、首领面板（XBossStatus.entries）、
## 战斗侧栏（XSideStatus.visible_state）、状态弹窗（XTianqiStateTip.effect_text）、装备卡（XTianqiGearCard.state_effect／push_rows）。
## 增量复核补（P1-3、P2-3）：技能说明「完整说明」里写的状态也同一句；首领面板只写我方挂的元素承伤，缓存跟着开关和谁挂的走。
## 实战数从真人身上量：把状态挂上去读 param_state、traits_pi、xparam、sparam、受击脚本，再跟文字里的数对；T946 开、关各量一遍；西游档逐字照旧。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const C := preload("res://modes/xiyou/core/tianqi_gear_card.gd")
const STAT := {"最大生命": [0], "最大魔法": [1], "物攻": [2], "物抗": [3], "魔攻": [4], "魔抗": [5], "敏捷": [6], "幸运": [7], "双攻": [2, 4], "双抗": [3, 5], "六维": [2, 3, 4, 5, 6, 7], "全属性": [0, 1, 2, 3, 4, 5, 6, 7]}
const XP := {"闪避": [1], "暴击率": [2], "暴击闪避": [3], "魔法闪避": [4], "魔法反射": [5], "反击率": [6], "全闪避": [1, 3, 4]}
const BOSS_CAP := "（对首领每回合至多 5%）"
const BOSS_CAP_LIFE := "（对首领，生命部分每回合至多 5%）"  # T962 返修：43、643、644 生命和面板混着算，封顶只夹生命那部分
const EL := ["火焰", "寒冰", "大地", "雷电", "自然", "奥术", "神圣", "黑暗"]
const SP := {"仇恨": 0, "受疗": 2, "魔耗": 4, "充能": 5}
## 受击脚本不是固定倍数（看防御、看剩余生命、封到 1 点、反伤），文字不写成百分比
const REACT_SKIP := [1701, 1702, 1668]
## 小A 复核抽查的 15 个
const PICK := [13, 67, 139, 150, 153, 295, 461, 655, 768, 769, 776, 789, 791, 813, 818]
var passed := 0
var total := 0
var _res := {}


func _check(n: String, ok: bool, got = "") -> void:
	total += 1
	passed += 1 if ok else 0
	if not ok:
		print("✗ ", n, " ", str(got).left(900))


func _ready() -> void:
	_run.call_deferred()


func _rx(p: String) -> RegEx:
	if not _res.has(p):
		_res[p] = RegEx.create_from_string(p)
	return _res[p]


func _names() -> Array:
	var out := []
	for r in XDB.table("States"):
		if r is Dictionary and str(XDB.rec("States", int(r.id)).get("name", "")) != "":
			out.append(int(r.id))
	for k in XTianqiSkills.data().get("new_states", {}):
		out.append(int(k))
	return out


## 文字里某组名目写的百分比，按格连乘
func _read(text: String, table: Dictionary) -> Array:
	var out := []
	out.resize(8)
	out.fill(1.0)
	for part in text.split("，"):
		for m in _rx("^(?:下[^：]*：|每层)?([\\x{4e00}-\\x{9fff}]+) ([+−])([\\d.]+)%$").search_all(part.strip_edges()):
			for i in table.get(m.get_string(1), []):
				out[i] *= 1.0 + (1.0 if m.get_string(2) == "+" else -1.0) * float(m.get_string(3)) / 100.0
	return out


func _taken_text(text: String) -> Array:
	var out := [1.0, 1.0]
	for m in _rx("(所有伤害|物理|魔法)承伤 ([+−])([\\d.]+)%").search_all(text):
		for k in 2:
			if m.get_string(1) in ["所有伤害", ["物理", "魔法"][k]]:
				out[k] *= 1.0 + (1.0 if m.get_string(2) == "+" else -1.0) * float(m.get_string(3)) / 100.0
	return out


func _wear(b: XBattler, ids: Array) -> void:
	b.state_ids.clear()
	b.state_ids.append_array(ids)
	b.foe_states_ours = {}
	for id in ids:
		b.foe_states_ours[id] = true  # 敌人身上的都当我方挂的；敌人自己挂的在 _foe_elem 单量
	b.param_mark_dirty()
	b.param_refresh()


func _near(a: Array, b: Array, idx: Array) -> bool:
	return idx.all(func(i): return absf(float(a[i]) - float(b[i])) < 0.0006)


## 挂着这个状态时八项各乘几（<G_ShuXing> 换算 × 特性 21）；固定数（计数器状态）不在这里
func _stat_real(b: XBattler, base: Array) -> Array:
	var out := []
	for i in 8:
		out.append((1.0 + b.traits_pi(21, i) - base[i]) * (1.0 + b.param_state(i, 1000000.0, 0.0) / 1000000.0))
	return out


func _run() -> void:
	var kit := Kit.new("tianqi_state_text")
	var s := Kit.new_game()
	s.map_id = 4
	var a: XActor = s.actor(int(s.party[0]))
	a.change_level(81)
	var foe := XEnemy.new()
	foe.enemy_id = 1
	var ids := _names()
	_check("全库状态扫到的够多", ids.size() > 1990, ids.size())
	_keep_list(ids)
	var gs := ids.filter(func(id): return XPower.state_params(XDB.rec("States", id)).any(func(x): return float(x) != 0.0))
	_check("六维状态够多", gs.size() > 250, gs.size())
	for tune in [true, false]:
		XTianqiBase.TUNE_T946 = tune
		var bad := _sweep(a, foe, ids if tune else gs, tune)
		for k in bad:
			_check("T946 %s：%s" % ["开" if tune else "关", k], (bad[k] as Array).is_empty(), [bad[k].size(), bad[k].slice(0, 8)])
	XTianqiBase.TUNE_T946 = true
	_picks(a, foe)
	_layers(a)
	_foe_elem(foe, ids)
	_skill_details(a)
	_merged(s, a)
	_gear_rows(s, a)
	# 撤掉这次的统一写法，上面的断言要红
	C.STATE_FX_ONE = false
	var old := _sweep(a, foe, gs, true)
	_check("撤掉统一函数会红", old["六维＝实战"].size() > 100 and old["五处同一句"].size() > 100 and old["改了六维的都显示"].size() > 50, old.keys().map(func(k): return [k, old[k].size()]))
	C.STATE_FX_ONE = true
	_west(ids)
	kit.teardown()
	print('TEST_RESULT={"passed":%d,"total":%d}' % [passed, total])
	get_tree().quit.call_deferred(0 if passed == total else 1)


## 补进说明里的分句：每一条都要真能在那个状态的说明里找到
func _keep_list(ids: Array) -> void:
	var miss := []
	for id in C.STATE_NOTE_KEEP:
		for p in C.STATE_NOTE_KEEP[id]:
			if not ids.has(id) or _rx(p).search(C._state_note_raw(XDB.rec("States", id))) == null:
				miss.append([id, p])
	_check("登记的补句都在说明里", miss.is_empty(), miss)


func _sweep(a: XActor, foe: XEnemy, ids: Array, _tune: bool) -> Dictionary:
	var bad := {"六维＝实战": [], "闪避暴击等＝实战": [], "倍率＝实战": [], "承伤＝实战": [], "元素承伤＝实战": [], "五处同一句": [], "首领面板六维＝实战": [], "改了六维的都显示": []}
	_wear(a, [])
	_wear(foe, [])
	var b21 := range(8).map(func(i): return a.traits_pi(21, i))
	var f21 := range(8).map(func(i): return foe.traits_pi(21, i))
	var b22 := range(8).map(func(i): return a.traits_sum(22, i))
	var b11 := range(11).map(func(i): return a.traits_pi(11, i))
	var bsp := range(10).map(func(i): return a.sparam(i))
	var s6 := range(2, 8)
	for id in ids:
		var st := XDB.rec("States", id)
		if id == 1 or XTianqiElementEffects.state_detail(id) != "":
			continue  # 无法战斗、元素效果（XTianqiElementEffects.state_detail 自己就是结算同源）
		_wear(a, [id])
		_wear(foe, [id])
		# 动态减疗面板按刚挂上的回合数显示，便于与无持有者的初始说明对照。
		var live_heal_cut := C.state_fx_on() and XTianqiCombat.HEAL_REC_UNIFY and not XTianqiSkills.heal_cut_cfg(id).is_empty()
		if live_heal_cut:
			var turns := int(st.get("maxTurns", 2))
			a.state_turns[id] = turns
			foe.state_turns[id] = turns
		var tip := XTianqiStateTip.effect_text(st, XTianqiStateTip.TARGET_SELF)
		var eng := str(XTianqiBase.abs_entry("state_shuxing", id).get("new", {}).get("mode", "")) == "raw"
		var rows := XPartyStatusPanel.rows_for(a).filter(func(r): return r.id is int and r.id == id)
		var page := str(rows[0].description) if not rows.is_empty() else ""
		var boss := ""
		for r in XBossStatus.entries(foe):
			if r.id is int and r.id == id:
				boss = str(r.description)
		if live_heal_cut:
			a.state_turns.erase(id)
			foe.state_turns.erase(id)
		var card := C.state_effect(st, true)
		var capped := func(t: String) -> bool: return t.contains(BOSS_CAP) or t.contains(BOSS_CAP_LIFE)
		if capped.call(tip) or capped.call(page) or capped.call(card):  # 挂在自己人身上的弹窗、状态页、装备卡都不写首领封顶（含 43、643、644 混合那句）
			bad["五处同一句"].append([id, "自己身上写了首领封顶", tip, page, card])
			tip = tip.replace(BOSS_CAP, "")
		if not eng:
			var real := _stat_real(a, b21)
			for t in [tip, page, card] if page != "" else [tip, card]:
				if not _near(_read(t, STAT), real, range(8)) and not (t == card and card == ""):
					bad["六维＝实战"].append([id, t, real])
					break
			if not _near(_read(boss, STAT), _stat_real(foe, f21), range(8)):
				bad["首领面板六维＝实战"].append([id, boss])
			if page == "" and not _near(real, [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0], s6) and XSideStatus._re_hidden.search(str(st.name)) == null and not str(st.name).is_valid_int() \
					and not str(st.name).contains("战斗形象"):
				bad["改了六维的都显示"].append([id, st.name])
		# 五处同一句：弹窗＝状态页＝装备卡（装备卡写不出来的留装备自己的原句）＝侧栏显不显示
		if XBattler.floor_stackable(id):
			tip = tip.trim_prefix("每层")  # 可叠的：没有持有者写每层，有持有者写它身上的总数
			card = card.trim_prefix("每层")
		if tip == "" and page == str(st.name).strip_edges():
			tip = page  # 说明只有名字的不弹窗
		var live_prefix := "当前" if live_heal_cut else ""
		var boss_card := C.state_effect(st, false, true).trim_prefix("每层")
		if page != "" and page != live_prefix + tip or card != "" and card != tip or (page != "") != XSideStatus.visible_state(st):
			bad["五处同一句"].append([id, tip, page, card])
		elif boss != "无说明" and boss_card != "" and boss.trim_prefix("每层") != live_prefix + boss_card:
			bad["五处同一句"].append([id, "首领", boss])
		var xt := _read(tip, XP)
		if range(1, 7).any(func(i): return absf(float(xt[i]) - 1.0 - (a.traits_sum(22, i) - b22[i])) > 0.0006):
			bad["闪避暴击等＝实战"].append([id, tip, range(1, 7).map(func(i): return a.traits_sum(22, i) - b22[i])])
		for n in SP:
			var m := _rx("(?:^|，)(?:下[^：]*：|每层)?" + n + " ×([\\d.]+)").search(tip)
			var v: float = a.traits_pi(23, SP[n]) * (1.0 + a.traits_pi(11, 10) - b11[10] if n == "受疗" else 1.0)
			if absf((float(m.get_string(1)) if m != null else 1.0) - v) > 0.006:
				bad["倍率＝实战"].append([id, n, tip, v])
		var el := {}
		for m in _rx("([\\x{4e00}-\\x{9fff}、]+)承伤 ([+−])([\\d.]+)%").search_all(tip):
			for n in (EL if m.get_string(1) == "所有元素" else Array(m.get_string(1).split("、"))):
				el[n] = (1.0 if m.get_string(2) == "+" else -1.0) * float(m.get_string(3)) / 100.0
		if range(2, 10).any(func(e): return absf(maxf(-float(b11[e]), float(el.get(EL[e - 2], 0.0))) - (a.traits_pi(11, e) - b11[e])) > 0.0006):
			bad["元素承伤＝实战"].append([id, tip, range(2, 10).map(func(e): return a.traits_pi(11, e) - b11[e])])
		if not id in REACT_SKIP:
			var tk := []
			for k in 2:
				var ctx := {"attacker": foe, "defender": a, "item": {"hitType": k + 1, "damage": {"type": 1}}, "value": 1000000.0, "execute": false}
				var hit := 1.0
				if st.get("effects", []).any(func(e): return str(e.get("phase", "")) == "react" and str(e.get("op", "")) in ["mul", "value_program"]):
					hit = XStateEffects.run_one("react", a, st, ctx) / 1000000.0
				tk.append((1.0 + a.sparam(6 + k) - bsp[6 + k]) * hit * XTianqiSkills.state_taken_mult(a))
			var tt := _taken_text(tip)
			var phys: float = tk[0] * (1.0 + a.traits_pi(11, 1) - b11[1])  # 「物理承伤」也可能是物理这一系的元素承伤
			if absf(tt[1] - tk[1]) > 0.0015 or absf(tt[0] - tk[0]) > 0.0015 and absf(tt[0] - phys) > 0.0015:  # 蓝染 720 另有千分之一转魔法
				bad["承伤＝实战"].append([id, tip, tk])
	_wear(a, [])
	return bad


func _picks(a: XActor, foe: XEnemy) -> void:
	for id in PICK:
		var st := XDB.rec("States", id)
		_wear(a, [id])
		_wear(foe, [id])
		var got := [XTianqiStateTip.effect_text(st), C.state_effect(st, true)]
		got.append_array(XPartyStatusPanel.rows_for(a).map(func(r): return r.description))
		got.append_array(XBossStatus.entries(foe).map(func(r): return r.description))
		_check("抽查 %d 五处一样" % id, got.size() == 4 and got.all(func(t): return t == got[0]) and XSideStatus.visible_state(st), got)
	_wear(a, [])
	_check("67 号停滞写 −5%", XTianqiStateTip.effect_text(XDB.rec("States", 67)) == "行动速度 −5%，暴击率 −20%" and str(XTianqiSkills.data().states["67"].state_note).contains("敏捷 −5%"), XTianqiStateTip.effect_text(XDB.rec("States", 67)))
	# T952：原来写了没生效的六个都接上了；1320 查不到原版要给什么，照写没有
	for r in [[25, "敏捷 −5%"], [103, "敏捷 −22%"], [178, "六维 −5%"], [227, "敏捷 −5%"], [241, "敏捷 −11%"], [834, "物攻"], [1320, "无数值效果"]]:
		_check("%d 接上后写实数" % r[0], XTianqiStateTip.effect_text(XDB.rec("States", r[0])).contains(r[1]), XTianqiStateTip.effect_text(XDB.rec("States", r[0])))
	# 状态上的 passiveSPBST 减伤：结算读不读跟 XTianqiGearCard.STATE_SPBST_LIVE 一致（T952 起读）
	_wear(a, [])
	var b6 := a.sparam(6)
	_wear(a, [1021])
	_check("状态减伤标签：结算读不读跟开关一致", (absf(a.sparam(6) - b6) > 0.001) == C.STATE_SPBST_LIVE, [b6, a.sparam(6)])
	for id in [115, 285, 854, 963]:
		_check("%d 减伤写出来" % id, XTianqiStateTip.effect_text(XDB.rec("States", id)).contains("承伤 −") and C.state_effect(XDB.rec("States", id)).contains("承伤 −"), XTianqiStateTip.effect_text(XDB.rec("States", id)))
	# 脚本里才有的条件照留
	for r in [[902, "魔攻 ×10"], [1302, "最多 −13%"], [1828, "反弹"], [2719, "生命低于 50% 时"], [2774, "战斗结束时倒下"], [114, "回复生命 30%"], [2721, "下次攻击：伤害 +30%"]]:
		_check("%d 条件没丢" % r[0], XTianqiStateTip.effect_text(XDB.rec("States", r[0])).contains(r[1]), XTianqiStateTip.effect_text(XDB.rec("States", r[0])))
	# 装备卡：开关一关整张退回旧数
	var row := func() -> String: return "".join(C.push_rows("<PushState0769:100%>").map(func(r): return str(r.text)))
	var now: String = row.call()
	XTianqiBase.TUNE_T946 = false
	var off: String = row.call()
	XTianqiBase.TUNE_T946 = true
	_check("装备卡开 −27%、关退回 −91%／−94%", now.contains("双抗 −27%") and off.contains("物抗 −91%") and off.contains("魔抗 −94%") and not off.contains("27%"), [now, off])


## 首领面板的元素承伤＝结算（XTianqiElements.element_rate_for）：我方挂的写、敌人自己挂的不写；开关一换马上跟着变，不留旧缓存
func _foe_elem(foe: XEnemy, ids: Array) -> void:
	var with := ids.filter(func(id): return id != 1 and XTianqiElementEffects.state_detail(id) == "" and XDB.rec("States", id).get("traits", []).any(func(t): return int(t.code) == 11 and int(t.dataId) in range(2, 10) and absf(float(t.value) - 1.0) > 0.0006))
	_check("带元素承伤的状态够多", with.size() > 30, with.size())
	var rate := func() -> Array: return range(2, 10).map(func(e): return float(XTianqiElements.element_rate_for(foe, e, false, null, {"preview": true}, XState.current).rate))
	var said := func() -> Array:
		var el := {}
		for r in XBossStatus.entries(foe):
			for m in _rx("([\\x{4e00}-\\x{9fff}、]+)承伤 ([+−])([\\d.]+)%").search_all(str(r.description)):
				for n in (EL if m.get_string(1) == "所有元素" else Array(m.get_string(1).split("、"))):
					el[n] = (1.0 if m.get_string(2) == "+" else -1.0) * float(m.get_string(3)) / 100.0
		return EL.map(func(n): return float(el.get(n, 0.0)))
	for on in [true, false]:
		XTianqiElements.FOE_STATE_ELEM = on
		for ours in [true, false]:
			var bad := []
			var shown := 0
			for id in with:
				_wear(foe, [])
				var base: Array = rate.call()
				_wear(foe, [id])
				if not ours:
					foe.foe_states_ours.clear()
				var real: Array = rate.call()
				var txt: Array = said.call()
				shown += 1 if txt.any(func(v): return v != 0.0) else 0
				for i in 8:
					if base[i] > 0.0 and absf(maxf(0.01, base[i] + txt[i]) - real[i]) > 0.0006:
						bad.append([id, EL[i], base[i], real[i], txt[i]])
						break
			_check("首领面板元素承伤＝实战（开关 %s、%s挂）" % [on, "我方" if ours else "敌人自己"], bad.is_empty() and (shown > 30) == (on and ours), [shown, bad.size(), bad.slice(0, 5)])
	XTianqiElements.FOE_STATE_ELEM = true
	_wear(foe, [797])
	var st := XDB.rec("States", 797)
	var seen := [C.state_text(st, foe)]
	XTianqiElements.FOE_STATE_ELEM = false
	seen.append(C.state_text(st, foe))
	XTianqiElements.FOE_STATE_ELEM = true
	foe.foe_states_ours.clear()
	seen.append(C.state_text(st, foe))
	foe.foe_states_ours[797] = true
	seen.append(C.state_text(st, foe))
	_check("797 换开关、换谁挂的都不吃旧缓存", str(seen[0]).contains("火焰承伤 +30%") and not str(seen[1]).contains("承伤") and not str(seen[2]).contains("承伤") and seen[3] == seen[0], seen)
	_wear(foe, [])


## 技能说明「完整说明」：全库技能，凡写着某个附加状态名字的那一行，六维＝实战；由统一函数补的行跟点开的弹窗同一句
func _skill_details(a: XActor) -> void:
	var on := _skill_scan(a)
	_check("全库技能说明扫到的状态行够多", on.rows > 300, on.rows)
	_check("技能说明里的状态六维＝实战", on.real.is_empty(), [on.real.size(), on.real.slice(0, 12)])
	_check("技能说明里的状态＝弹窗", on.tip.is_empty(), [on.tip.size(), on.tip.slice(0, 12)])
	# 卡面手排的那一行（状态由被动挂上，招的附加里没有）也从同一处取
	for sid in [5928, 5935]:
		var txt := ""
		var sk := XDB.rec("Skills", sid)
		for sec in XHelpCard.skin_card_data(XHelpCard.content(sk, "skill", false, 300.0), sk, a).get("detail_sections", []):
			for row in sec.get("rows", []):
				if str(row.text).begins_with("我不到啊："):
					txt = _rx("（[^（）]*回合）$").sub(str(row.text).trim_prefix("我不到啊："), "")
		_check("%d「我不到啊」写实战数" % sid, txt != "" and txt == XTianqiStateTip.effect_text(XDB.rec("States", 2031)), txt)
	C.STATE_FX_ONE = false
	var off := _skill_scan(a)
	C.STATE_FX_ONE = true
	_check("技能说明撤掉统一函数会红", off.real.size() > 30, off.real.size())
	_wear(a, [])


func _skill_scan(a: XActor) -> Dictionary:
	var out := {"rows": 0, "real": [], "tip": []}
	_wear(a, [])
	var b21 := range(8).map(func(i): return a.traits_pi(21, i))
	var norm := func(t: String) -> String: return _rx("（[^（）]*回合）$").sub(t.replace(" ", ""), "")
	var real := {}
	for r in XDB.table("Skills"):
		if not r is Dictionary or str(r.get("name", "")) == "":
			continue
		var sk := XDB.rec("Skills", int(r.id))
		var by := {}
		for e in sk.get("effects", []):
			if e is Dictionary and int(e.get("code", 0)) == 21 and int(e.get("dataId", 0)) > 1:
				var nm := str(XDB.rec("States", int(e.dataId)).get("name", "")).strip_edges()
				if nm != "" and not by.has(nm):
					by[nm] = int(e.dataId)
		if by.is_empty():
			continue
		var rows := []
		XTianqiSkillCategory._append_state_details(sk, rows)
		for row in rows:
			var t := str(row.text)
			var nm := t.left(t.find("："))
			var id: int = by[nm]
			var body: String = _rx("（[^（）]*回合）$").sub(t.substr(t.find("：") + 1), "")
			out.rows += 1
			if XTianqiElementEffects.state_detail(id) == "" and str(XTianqiBase.abs_entry("state_shuxing", id).get("new", {}).get("mode", "")) != "raw":
				if not real.has(id):
					_wear(a, [id])
					real[id] = _stat_real(a, b21)
				var check_bodies := [body.get_slice("，队友 ", 0).trim_prefix("自己 "), body.get_slice("，队友 ", 1)] if (body.begins_with("自己 ") and body.contains("，队友 ")) else [body]
				if check_bodies.any(func(cb): return not _near(_read(str(cb), STAT), real[id], range(8))):
					out.real.append([int(r.id), id, body])
			var sk_tgt := XTianqiStateTip.skill_state_target(sk, id)
			if norm.call(body) != norm.call(XTianqiStateTip.effect_text(XDB.rec("States", id), sk_tgt)):
				out.tip.append([int(r.id), id, body, XTianqiStateTip.effect_text(XDB.rec("States", id), sk_tgt)])
	return out


## 并进 T898、协调补的五处：合写六维、混乱剑气的倍率、换刃只管一击、蛊毒的封顶、紫罗兰能量的奥术；再抽 10 个状态看四处同数同词
func _merged(s: XState, a: XActor) -> void:
	var tip := func(id: int) -> String: return XTianqiStateTip.effect_text(XDB.rec("States", id))
	_check("双攻双抗敏捷幸运同数合写六维", tip.call(2031) == "六维 −5%" and tip.call(1105).contains("敏捷 −66%"), [tip.call(2031), tip.call(1105)])
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create("0000000000000946"))
	_wear(a, [])
	# 混乱剑气：每层扣（施加者敏捷＋物攻）×22.5
	_check("混乱剑气写乘好的倍率", tip.call(550) == "每层每回合受到（敏捷 ＋ 物攻）×22.5 伤害", tip.call(550))
	for e in XDB.rec("States", 550).effects:
		if str(e.op) == "poison_tick":
			var out := XStateEffects.PhaseValueProgram.new().run_phase(e.program, {"user": a, "target": lg.enemies[0], "origin": a, "phase": "regenerate", "state_id": 550, "item": {}, "variables": {}, "switches": {}}, 0.0, true, {"stacks": 2.0})
			_check("混乱剑气两层＝结算", out.available and absf(float(out.value) - (a.agi + a.atk) * 45.0) < 1.0, [out, a.agi, a.atk])
	# 换刃：身上有的时候，行动一次就没
	var foe: XEnemy = lg.enemies[0]
	a.add_state(10813)
	var had: bool = a.state_ids.has(10813) and lg.item_cri(a, XDB.rec("Skills", 1), foe) >= 1.0
	lg.act(a, XDB.rec("Skills", 1), foe)
	_check("换刃行动一次就没，写「下一击」", had and not a.state_ids.has(10813) and tip.call(10813) == "下一击必定暴击", [had, a.state_ids.has(10813), tip.call(10813)])
	for id in [2721, 10813, 973]:  # 2721 是回合末才算的，作对照：证明这样放确实挂得上
		_wear(a, [])
		var tmp: Dictionary = XDB.rec("Skills", 10728).duplicate(true)
		tmp.effects = [{"code": 21, "dataId": id, "value1": 1.0, "value2": 0.0}]
		lg.act(a, tmp, a)
		_check("自己放招挂 %d：放完还在" % id, a.state_ids.has(id), a.state_ids)
	_wear(a, [])
	# 蛊毒：小怪每回合 72% 生命上限，首领封 5%
	_check("蛊毒写 72% 带首领封顶", tip.call(181) == "每回合受到最大生命 72% 持续伤害（对首领每回合至多 5%）", tip.call(181))
	for pair in [["小怪", 1], ["首领", foe.enemy_id]]:
		var e := foe
		if pair[0] == "小怪":
			e = XEnemy.new()
			e.enemy_id = 1
			lg.enemies.append(e)
		_wear(e, [181])
		e.hp = e.mhp
		var before := float(e.hp)
		XExtDot.tick(lg, e, [])
		print("蛊毒 %s 扣了最大生命的 %.3f" % [pair[0], (before - float(e.hp)) / float(e.mhp)])
	# P3-15：扣满血的首领照样只扣 5%，说明带上；P3-10：封顶那句紧跟在扣血后面
	_wear(foe, [1705])
	foe.hp = foe.mhp
	XTianqiCombat.reset_dot_budget(foe)  # 前面蛊毒把这回合的 5% 用掉了
	_check("1705 首领实战夹在 5%，写了封顶", absf(foe.regen_rates()[0] + 0.05) < 1e-6 and XTianqiCombat.state_boss_dot_capped(XDB.rec("States", 1705)) and tip.call(1705).contains("每回合损失生命 1000%" + BOSS_CAP), [foe.regen_rates(), tip.call(1705)])
	for mid in [43, 643, 644]:
		var mst := XDB.rec("States", mid)
		_wear(foe, [mid])
		var boss_m := ""
		for r in XBossStatus.entries(foe):
			if r.id is int and r.id == mid:
				boss_m = str(r.description)
		var enemy_tip := XTianqiStateTip.effect_text(mst, XTianqiStateTip.TARGET_ENEMY)
		var enemy_card := C.state_effect(mst, false, true)
		_check("%d 敌方混合公式写生命部分每回合至多 5%%" % mid,
			enemy_tip.contains(BOSS_CAP_LIFE) and enemy_card.contains(BOSS_CAP_LIFE) and boss_m.contains(BOSS_CAP_LIFE),
			[enemy_tip, enemy_card, boss_m])
	_wear(foe, [])
	var off_place := []
	var old_word := []
	for id in _names():
		var t: String = tip.call(id)
		if t.contains(BOSS_CAP) and _rx("(?:损失生命 [\\d.]+%|持续伤害)" + BOSS_CAP).search(t) == null:
			off_place.append([id, t])
		_wear(a, [id])
		for r in XPartyStatusPanel.rows_for(a):
			if str(r.description).contains("倍率"):
				old_word.append([id, r.description])
	_check("首领封顶紧跟扣血那一段", off_place.is_empty() and tip.call(2749).contains("每回合损失生命 20%" + BOSS_CAP + "，受疗 ×0.8") and tip.call(1011).ends_with("受疗 ×0.8"), [off_place.slice(0, 5), tip.call(2749), tip.call(1011)])
	_check("我方状态页没有「倍率」旧句", old_word.is_empty(), old_word.slice(0, 5))
	# P3-12：有特性文案的状态也写伤害、爆伤（数照结算：自己挂的伤害封 30%、爆伤封 50%）
	for w in [[637, "伤害 +25%"], [637, "爆伤 +25%"], [740, "伤害 +25%"], [740, "爆伤 +50%"], [810, "伤害 +30%"], [810, "爆伤 +50%"], [846, "爆伤 +30%"], [846, "暴击率 −10%"], [1838, "伤害 +30%"]]:
		var self_t := XTianqiStateTip.effect_text(XDB.rec("States", w[0]), XTianqiStateTip.TARGET_SELF)
		_check("%d 写了 %s" % w, self_t.contains(w[1]), self_t)
	_wear(a, [])
	# 紫罗兰能量：备注写了奥术、物理各 +20%，T952 起两个都算
	_wear(a, [])
	var hit := func(e: int) -> float:
		var item: Dictionary = XDB.rec("Skills", 1).duplicate(true)
		item.merge({"note": "", "meta": {}, "effects": [], "hitType": 1}, true)
		item.damage.merge({"type": 1, "elementId": e, "critical": false, "variance": 0}, true)
		return float(XDamage.calculate(item, a, foe, {"preview": true, "variance": false, "critical": false, "rawValue": 100000.0, "vars": lg.vars(), "battleRound": 1, "tianqi_logic": lg}).value)
	_four(a)
	_wear(foe, [])
	var base := [hit.call(1), hit.call(7)]
	_wear(a, [119])
	var now := [hit.call(1), hit.call(7)]
	_check("紫罗兰能量：物理、奥术都加，卡面照实", now[0] > base[0] * 1.05 and now[1] > base[1] * 1.05 and tip.call(119).contains("物理") and tip.call(119).contains("奥术") and tip.call(119).contains("+20%"), [base, now, tip.call(119)])
	_wear(a, [])


## 技能卡、装备卡、弹窗、我方状态页：同一个状态，数和用词一样（首领封顶那句只在弹窗、技能卡、挂给敌人的装备卡上）
func _four(a: XActor) -> void:
	var gear := {}
	for db in ["Weapons", "Armors"]:
		var tbl: Array = XDB.table(db)
		for i in range(1, tbl.size()):
			if not tbl[i] is Dictionary or not str(tbl[i].get("note", "")).contains("Push"):
				continue
			for r in C.push_rows(str(XDB.rec(db, i).get("note", "")), XDB.rec(db, i).get("traits", [])):
				if bool(r.get("exact", false)):
					gear[int(r.sid)] = gear.get(int(r.sid), []) + [[str(r.text), str(r.get("state_target", ""))]]
	var skill := {}
	for r in XDB.table("Skills"):
		if r is Dictionary:
			var sk := XDB.rec("Skills", int(r.id))
			var rows := []
			for e in sk.get("effects", []):
				if int(e.get("code", 0)) == 21 and gear.has(int(e.dataId)) and not skill.has(int(e.dataId)):
					rows.clear()
					XTianqiSkillCategory._append_state_details(sk, rows)
					for row in rows:
						if str(row.text).begins_with(str(XDB.rec("States", int(e.dataId)).name) + "："):
							skill[int(e.dataId)] = [str(row.text), XTianqiStateTip.skill_state_target(sk, int(e.dataId))]
	var bad := []
	for id in skill:
		var st := XDB.rec("States", id)
		var tip_self := XTianqiStateTip.effect_text(st, XTianqiStateTip.TARGET_SELF)
		var tip_sk := XTianqiStateTip.effect_text(st, str(skill[id][1]))
		_wear(a, [id])
		var page: Array = XPartyStatusPanel.rows_for(a).map(func(r): return str(r.description))
		var got := [str(skill[id][0]).contains(tip_sk), page.is_empty() or page[0] == tip_self, gear[id].all(func(g): return str(g[0]).contains(XTianqiStateTip.effect_text(st, str(g[1]))))]
		if got.has(false):
			bad.append([id, got, tip_self, tip_sk, skill[id], page, gear[id][0]])
	_check("四处同数同词（%d 个状态）" % skill.size(), skill.size() >= 10 and bad.is_empty(), [bad.size(), bad.slice(0, 6)])
	print("四处 ", skill.keys())


## 收 T946 终核 P1-4 ＋ T957 清零豁免：全库装备（含表外深渊武器）挂的状态，不分开场、命中、治疗、暴击，也不分挂给谁，
## 点开状态弹窗按该行对象写封顶后的数，卡面＝弹窗＝实战封顶后，0 件豁免
const TIP_OTHER := {}


func _gear_rows(s: XState, a: XActor) -> void:
	var rows := {}  # [状态, 怎么挂, 按不按自己封, 效果] → 第一件
	var n := 0
	var off := {}
	for db in ["Weapons", "Armors"]:
		var ids: Array = range(1, XDB.table(db).size()).filter(func(i): return XDB.table(db)[i] is Dictionary)
		if db == "Weapons":
			ids.append_array(XTianqiAbyssWeapons.ids().filter(func(i): return XTianqiAbyssWeapons.has_new("Weapons", int(i)) and int(i) >= XDB.table(db).size()))
		for i in ids:
			var it := XGear.template("weapon" if db == "Weapons" else "armor", int(i))
			var sl := XTianqiGear.stat_list([it]) if not it.is_empty() else []
			if sl.is_empty():
				continue
			for r in C.push_rows(str(sl[0].get("note", "")), sl[0].get("traits", [])):
				if not r.exact:
					continue
				n += 1
				var key := "%s:%d" % [db[0], int(i)]
				var st := XDB.rec("States", int(r.sid))
				var tip := XTianqiStateTip.effect_text(st, str(r.get("state_target", "")))
				if tip != "" and not str(r.text).contains(tip):
					off[key] = [int(r.sid), str(r.get("state_target", "")), str(r.text), tip]
				var how := "自己" if r.is_self else "队友治疗" if r.label == "治疗" else "敌人"
				var k := [int(r.sid), how]
				if not rows.has(k):
					rows[k] = [key, str(r.text)]
	_check("装备卡上的状态＝弹窗（%d 行，豁免清零）" % n, n > 300 and TIP_OTHER.is_empty() and off.is_empty(), off)
	# 实战：同一下伤害，挂上前后的比值＝（1＋伤害）×（1＋该系伤害），暴击再乘（1.5＋爆伤）÷1.5
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create("0000000000000946"))
	var foe: XEnemy = lg.enemies[0]
	var hit := func(u: XBattler, t: XBattler, e: int, crit: bool) -> float:
		var item: Dictionary = XDB.rec("Skills", 1).duplicate(true)
		item.merge({"note": "", "meta": {}, "effects": [], "hitType": 0}, true)
		item.damage.merge({"type": 1, "elementId": e, "critical": crit, "variance": 0}, true)
		return float(XDamage.calculate(item, u, t, {"preview": true, "variance": false, "critical": crit, "rawValue": 1.0e7, "vars": lg.vars(), "battleRound": 1, "tianqi_logic": lg}).value)
	var set_on := func(b: XBattler, ids: Array, from) -> void:
		b.state_origins.clear()
		_wear(b, ids)
		if from != null:
			b.state_origins[ids[0]] = weakref(from)
		b.refresh_passive()
	# 开场挂给队友的那一下不记施加者，结算当自己挂的
	var mate: XActor = s.actor(int(s.party[1])) if s.party.size() > 1 else a
	set_on.call(mate, [], null)
	XTianqiElements.hold(a)
	lg._state_add(mate, 810)
	XTianqiElements.hold(null)
	_check("开场挂给队友的按自己挂的封顶", mate.state_ids.has(810) and not XTianqiLedger.state_by_other(mate, 810) and C.push_self_cap("全队", "开场") and C.push_self_cap("随机一名队友", "开场") and not C.push_self_cap("目标", "治疗"), mate.state_origins)
	set_on.call(mate, [], null)
	# 同一句里同一项属性只写一次（特性 21 和 <G_ShuXing> 合写）；复活几率 1191、1255、1258 是掷出大于门槛才活
	var twice := []
	for id in _names():
		var had := {}
		for part in XTianqiStateTip.effect_text(XDB.rec("States", id)).split("，"):
			var m := _rx("^([\\x{4e00}-\\x{9fff}]+) [+−][\\d.]+%$").search(part)
			for i in STAT.get(m.get_string(1), []) if m != null else []:
				if had.has(i):
					twice.append([id, part])
				had[i] = true
	_check("同一项属性不写两遍", twice.is_empty(), twice.slice(0, 6))
	for w in [[1191, "25% 概率复活"], [1255, "85% 概率复活"], [1258, "60% 概率复活"], [2560, "立即复活"], [672, "双攻 +12.2%"]]:
		_check("%d 写 %s" % w, XTianqiStateTip.effect_text(XDB.rec("States", w[0])).contains(w[1]), XTianqiStateTip.effect_text(XDB.rec("States", w[0])))
	var bad := []
	var seen := 0
	var zero := {}
	for how in ["自己", "敌人"]:
		var u: XBattler = foe if how == "敌人" else a
		var t: XBattler = a if how == "敌人" else foe
		set_on.call(a, [], null)
		set_on.call(foe, [], null)
		zero[how] = range(1, 10).map(func(e): return hit.call(u, t, e, false)) + [hit.call(u, t, 1, true)]
	zero["队友治疗"] = zero["自己"]
	for k in rows:
		var note := str(XDB.rec("States", k[0]).get("note", ""))
		if _rx("(?i)<passive(?:Cr)?HarmRi:|<passiveELUP|<Element Amplify").search(note) == null:
			continue
		var u: XBattler = foe if k[1] == "敌人" else a
		var t: XBattler = a if k[1] == "敌人" else foe
		set_on.call(a, [], null)
		set_on.call(foe, [], null)
		set_on.call(u, [k[0]], {"自己": null, "队友治疗": foe, "敌人": a}[k[1]])
		var want := _harm_text(str(rows[k][1]))
		seen += 1
		var got: Array = range(1, 10).map(func(e): return hit.call(u, t, e, false)) + [hit.call(u, t, 1, true)]
		for i in 10:
			var el: float = want.el[(i + 1) if i < 9 else 1]
			if i == 5 and k[1] != "敌人":  # 量的这名角色自带奥术 +20%：同一条线相加，自己挂的合起来封 30%
				el = (minf(0.2 + el - 1.0, 0.3) if k[1] == "自己" else 0.2 + el - 1.0) / 1.2 + 1.0 / 1.2
			var w: float = el * want.all * ((1.5 + want.crit) / 1.5 if i == 9 else 1.0)
			if zero[k[1]][i] > 0.0 and absf(got[i] / zero[k[1]][i] - maxf(0.0, w)) > 0.004:
				bad.append([k, rows[k], i, got[i] / zero[k[1]][i], w])
				break
	set_on.call(a, [], null)
	set_on.call(foe, [], null)
	_check("装备卡上的伤害、爆伤、各系伤害＝实战（%d 个状态）" % seen, seen >= 37 and bad.is_empty(), [bad.size(), bad.slice(0, 12)])


## 卡面这一行写的伤害、爆伤、各系伤害
func _harm_text(text: String) -> Dictionary:
	var out := {"all": 1.0, "crit": 0.0, "el": []}
	out.el.resize(11)
	out.el.fill(1.0)
	var names := ["", "物理"] + EL
	for part in text.get_slice("　", text.get_slice_count("　") - 1).split("，"):
		var m := _rx("^([\\x{4e00}-\\x{9fff}、]*?)(伤害|爆伤) ([+−])([\\d.]+)%$").search(part.strip_edges())
		if m == null:
			continue
		var v := (1.0 if m.get_string(3) == "+" else -1.0) * float(m.get_string(4)) / 100.0
		if m.get_string(2) == "爆伤":
			out.crit += v
		elif m.get_string(1) in ["", "所有"]:
			out.all += v
		else:
			for i in range(1, 10):
				if m.get_string(1) == "全系" or m.get_string(1) == "除物理外全系" and i > 1 or names[i] in m.get_string(1).split("、"):
					out.el[i] += v
	return out


## 层数、谁施加的
func _layers(a: XActor) -> void:
	var id := 1323
	_wear(a, [id])
	a.state_floors[id] = 3
	a.param_mark_dirty()
	a.param_refresh()
	var d := XPartyStatusPanel.rows_for(a)
	_check("隐月三层写三层的数", d.size() == 1 and str(d[0].description) == "暴击率 +6%" and XTianqiStateTip.effect_text(XDB.rec("States", id)) == "每层暴击率 +2%", d)
	a.state_floors.erase(id)
	_wear(a, [677])
	var own := C.state_text(XDB.rec("States", 677), a)
	var mate := XEnemy.new()
	a.state_origins[677] = weakref(mate)
	var other := C.state_text(XDB.rec("States", 677), a)
	a.state_origins.erase(677)
	_check("自己挂的按自带上限、别人挂的不封", own != other and own == C.state_effect(XDB.rec("States", 677), true) and other == C.state_effect(XDB.rec("States", 677), false), [own, other])
	_wear(a, [])


## 西游档：开关开、关逐字一样（不走新函数）
func _west(ids: Array) -> void:
	XState.current = XState.new_game(3, 1, [8])
	var diff := []
	var n := 0
	for id in ids:
		var st := XDB.rec("States", id)
		if st.is_empty():
			continue
		n += 1
		var foe := XEnemy.new()
		foe.enemy_id = 1
		foe.state_ids.append(id)
		var got := []
		for on in [true, false]:
			C.STATE_FX_ONE = on
			got.append([XPartyStatusPanel.description(st), XSideStatus.visible_state(st), XTianqiStateTip.effect_text(st), XBossStatus.entries(foe).map(func(r): return r.description), C.state_effect(st), C.state_effect(st, false, true)])
		C.STATE_FX_ONE = true
		if got[0] != got[1]:
			diff.append([id, got])
	_check("西游档 %d 个状态逐字不变" % n, n > 1900 and diff.is_empty(), [diff.size(), diff.slice(0, 3)])
