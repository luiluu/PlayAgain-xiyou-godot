extends Node
## 天启篇全弱者通关资格专项（XTianqiWeakClear）。
## 一、全弱者打赢 36 层决战：本档资格记上、别的档没有、结算有一行、成就 142 点亮、读档后还在、读档界面标「全弱者」。
## 二、输了、上场有强者、助力位是强者、战斗中换进强者（行动过再换回去、中途加入又撤下没行动、换上来没行动就倒下）；成长型角色（三笠、饿狼）不管练没练、在哪个位置：不记（Kyo 11-14）。
## 五、战斗中断留下的跟踪：换了存档不记不收，下一次开战重置。
## 六、出战栏写入收拢在 XState（set_battle_slot／setter），同一事件里写进又改回也记；源码里不许再直接写格子；成长型名单缺失或为空时不授予。
## 三、另开一档（寻常）：只记寻常，和艰险档互不影响。
## 四、原版弱者挑战在天启篇走不到；原版档一切照旧；开关关掉不记、成就开关关掉只记不点亮。

const DIR := "user://test_xiyou_tianqi_weak_clear"

class FakeHost extends RefCounted:
	var said: Array = []
	var results: Array = []
	var during := Callable()
	func show_text(_f: String, _i: int, lines: Array) -> void:
		said.append_array(lines)
	func show_text_with_choices(_f: String, _i: int, _lines: Array, options: Array, _cancel: int) -> int:
		return options.size() - 1
	func start_battle(_troop: int, _can_escape: bool, _can_lose: bool, _random := false) -> int:
		XTianqiHorsemen._pending = ""
		XTianqiHorsemen._pending_mode = "body"
		if during.is_valid():
			during.call()
		return int(results.pop_front()) if not results.is_empty() else 0


const Kit := preload("res://tests/lib/tq_save_kit.gd")
var results: Array = []
var kit: Kit
var weak: Array = []
var strong: Array = []


func _ready() -> void:
	kit = Kit.new("xiyou_tianqi_weak_clear")
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _usable(id) -> bool:
	return not XImportedBalance.is_disabled_actor(int(id)) and not XActorModules.IDS.has(int(id)) and int(id) != XGojo.ACTOR


## 天启篇存档（难度 diff，战争线开场已打完）；slots 是出战栏 5 格（第 5 格助力位）
func _state(diff: String, slots: Array) -> XState:
	var lineup := weak.slice(0, 5)
	var s := XTianqi.start_new_game(3, diff, lineup)
	XTianqi.take_pending()
	for id in lineup + slots:
		if not s.party.has(int(id)):
			XTianqi._joining = true
			s.add_actor(int(id))
			XTianqi._joining = false
	s.battle_slots = slots.duplicate()
	s.map_id = 4
	s.set_variable(20, 36)
	s.flags.tianqi["line"] = "war"
	XTianqiWarLine.progress(s)["stage"] = XTianqiWarLine.STAGE_DONE
	XState.current = s
	return s


func _run() -> void:
	XMessageBox.auto = true
	seed(20261113)
	XTianqiWarLine.reload_table()
	XTianqiHorsemen.reload_table()
	weak = XTianqiSkills.ids(XTier.WEAK, true).filter(_usable).filter(func(id): return not XTianqiWeakClear.is_growth(int(id)))
	strong = XTianqiSkills.ids(XTier.STRONG, true).filter(_usable)
	_check("pool", weak.size() >= 6 and strong.size() >= 1, [weak.size(), strong.size()])
	await _all_weak()
	await _not_weak()
	await _other_difficulty()
	_slot_write_guard()
	await _growth_fail_closed()
	await _legacy_and_switches()
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _all_weak() -> void:
	var s := _state("jianxian", weak.slice(0, 5))
	_check("lineup_weak", s.battle_members().size() == 4 and s.helper() != null
		and s.battle_members().all(func(a): return XTianqiWeakClear.is_weak(a.actor_id, s)) and XTianqiWeakClear.is_weak(s.helper().actor_id, s))
	var host := FakeHost.new()
	host.results = [2, 0]
	_check("lost_no_record", await XTianqiWarLine.run_final(host, s) == 2 and not XTianqiWeakClear.has(s))
	_check("lost_no_line", not host.said.any(func(t): return str(t).contains("全弱者通关")))
	_check("win", await XTianqiWarLine.run_final(host, s) == 0 and XTianqiWeakClear.has(s) and XTianqiWeakClear.has(s, "jianxian"))
	_check("only_this_difficulty", ["xunchang", "jiusi", "lianyu", "zhengdao"].all(func(k): return not XTianqiWeakClear.has(s, k)))
	var rec: Dictionary = s.flags.tianqi.weak_clear.jianxian
	var expect := weak.slice(0, 5)
	expect.sort()
	_check("record_members", rec.line == "war" and rec.members == expect, rec)
	_check("result_line", host.said.any(func(t): return str(t).contains("全弱者通关（本档）") and str(t).contains("艰险")), host.said)
	_check("achievement_142", s.achievements.get("142") == true)
	_check("no_global_weak_flag", not XConfig.flag(XWeakChallenge.CONFIG_KEY) and s.flags.get(XWeakChallenge.FLAG) != true)
	var d := s.to_dict()
	XState.current = s
	var back := kit.roundtrip()
	XState.current = s
	_check("after_load", XTianqiWeakClear.has(back, "jianxian") and not XTianqiWeakClear.has(back, "xunchang"))
	_check("save_mark", XTianqiWeakClear.save_mark(d) == "　全弱者" and XTianqiWeakClear.save_mark(_state("jianxian", weak.slice(0, 5)).to_dict()) == "")
	# 再打一次：不重复记（成员不覆盖），结算照说一行
	host.said.clear()
	_check("second_win_keeps", await XTianqiWarLine.run_final(host, s) == 0 and s.flags.tianqi.weak_clear.size() == 1
		and host.said.any(func(t): return str(t).contains("全弱者通关")))


func _not_weak() -> void:
	var host := FakeHost.new()
	# 上场有一名强者
	var slots := weak.slice(0, 5)
	slots[1] = strong[0]
	var s := _state("jianxian", slots)
	_check("fighter_strong", await XTianqiWarLine.run_final(host, s) == 0 and not XTianqiWeakClear.has(s))
	# 助力位是强者
	slots = weak.slice(0, 4) + [strong[0]]
	s = _state("jianxian", slots)
	_check("helper_strong", await XTianqiWarLine.run_final(host, s) == 0 and not XTianqiWeakClear.has(s))
	# 战斗中换进强者：开战全弱者，打到一半助力位换成强者、换上场行动一回合，再换回去——结束时又是全弱者，也不记
	s = _state("jianxian", weak.slice(0, 5))
	var acted := {}
	host.during = func():
		var lg := XBattleLogic.new()
		lg.setup(1, s)
		var w: XActor = s.helper()
		XTianqi._joining = true
		s.add_actor(int(strong[0]))  # 中途入队的强者
		XTianqi._joining = false
		s.battle_slots[XTianqi.HELPER_SLOT] = int(strong[0])
		var st: XActor = lg.tianqi_swap(lg.actors[0])
		var c := {}
		for a in lg.actors:
			c[a] = [XDB.rec("Skills", 2), null]
		lg.run_turn(c)
		acted["seen"] = XTianqiWeakClear._seen.has(int(strong[0]))
		acted["swap"] = st != null and int(st.actor_id) == int(strong[0])
		acted["back"] = lg.tianqi_swap(st) != null
		s.battle_slots[XTianqi.HELPER_SLOT] = w.actor_id  # 强者再从助力位撤下（结束时出战栏又是开战时的 5 个弱者）
		lg.end_battle(0)
	_check("swap_in_strong", await XTianqiWarLine.run_final(host, s) == 0 and not XTianqiWeakClear.has(s), acted)
	_check("swap_seen_by_action", acted.get("swap") == true and acted.get("seen") == true and acted.get("back") == true, acted)
	_check("swap_back_all_weak", s.battle_members().all(func(a): return XTianqiWeakClear.is_weak(a.actor_id, s))
		and not s.battle_slots.has(int(strong[0])), s.battle_slots)
	# 战斗中强者入队进了助力位、没上场没行动：结束时出战栏有他，不记
	s = _state("jianxian", weak.slice(0, 5))
	host.during = func():
		XTianqi._joining = true
		s.add_actor(int(strong[0]))
		XTianqi._joining = false
		s.battle_slots[XTianqi.HELPER_SLOT] = int(strong[0])
	_check("join_helper_mid_battle", await XTianqiWarLine.run_final(host, s) == 0 and not XTianqiWeakClear.has(s))
	# gpt 甲档核查 P2：中途加入又撤下、没行动（助力位不行动也在吃光环）——每回合开头记出战栏
	s = _state("jianxian", weak.slice(0, 5))
	var seen_turn := {}
	host.during = func():
		var lg := XBattleLogic.new()
		lg.setup(1, s)
		var w: XActor = s.helper()
		XTianqi._joining = true
		s.add_actor(int(strong[0]))
		XTianqi._joining = false
		s.battle_slots[XTianqi.HELPER_SLOT] = int(strong[0])
		var c := {}
		for a in lg.actors:
			c[a] = [XDB.rec("Skills", 2), null]
		lg.run_turn(c)
		seen_turn["acted"] = lg.actors.any(func(a): return a is XActor and int(a.actor_id) == int(strong[0]))
		s.battle_slots[XTianqi.HELPER_SLOT] = w.actor_id
		lg.end_battle(0)
	_check("join_then_leave_no_action", await XTianqiWarLine.run_final(host, s) == 0 and not XTianqiWeakClear.has(s)
		and seen_turn.get("acted") == false and not s.battle_slots.has(int(strong[0])), seen_turn)
	# gpt 复核 P2：同一事件里 add_actor 强者→设助力槽→恢复原弱者，不过任何回合、行动、换人边界——写入那一刻记（XState.set_battle_slot）
	s = _state("jianxian", weak.slice(0, 5))
	var ev := {}
	host.during = func():
		var w: XActor = s.helper()
		XTianqi._joining = true
		s.add_actor(int(strong[0]))
		XTianqi._joining = false
		s.set_battle_slot(XTianqi.HELPER_SLOT, int(strong[0]))
		ev["mid"] = XTianqiWeakClear._seen.has(int(strong[0]))
		s.set_battle_slot(XTianqi.HELPER_SLOT, w.actor_id)
	_check("same_event_slot_write", await XTianqiWarLine.run_final(host, s) == 0 and not XTianqiWeakClear.has(s)
		and ev.get("mid") == true and not s.battle_slots.has(int(strong[0])), ev)
	# 整列赋值（setter）同样记：换成带强者的一列再换回
	s = _state("jianxian", weak.slice(0, 5))
	host.during = func():
		var keep: Array = s.battle_slots.duplicate()
		XTianqi._joining = true
		s.add_actor(int(strong[0]))
		XTianqi._joining = false
		var bad := keep.duplicate()
		bad[XTianqi.HELPER_SLOT] = int(strong[0])
		s.battle_slots = bad
		s.battle_slots = keep
	_check("same_event_slots_assign", await XTianqiWarLine.run_final(host, s) == 0 and not XTianqiWeakClear.has(s))
	host.during = Callable()
	# gpt 三次复核 P2：enforce_party（清超出上限的超强者）补进来的替补是正角色号写入，要走 set_battle_slot 记上
	var supers: Array = XTianqiSkills.ids(XTier.SUPER, true).filter(_usable).filter(func(id): return not XTianqiWeakClear.is_growth(int(id)))
	s = _state("xunchang", weak.slice(0, 5))
	var cap := XTianqi.super_cap(s)
	var ep := {"cap": cap}
	if cap >= 0 and cap + 1 <= XTianqi.FIGHTERS and supers.size() > cap:
		XTianqiWeakClear.begin(s)
		var sl: Array = supers.slice(0, cap + 1) + weak.slice(cap + 1, XTianqi.FIGHTERS) + [weak[4]]
		for id in sl + [strong[0]]:
			if not s.party.has(int(id)):
				XTianqi._joining = true
				s.add_actor(int(id))
				XTianqi._joining = false
		for id in weak.slice(0, 5):
			if not sl.has(id):
				s.party.erase(id)  # 替补只剩那名强者
		for i in sl.size():
			s.battle_slots[i] = int(sl[i])  # 测试里直接摆好（模拟绕过上限的阵容）
		XTianqiWeakClear._seen.erase(int(strong[0]))
		ep["changed"] = XItemMarks.enforce_party(s)
		ep["slot"] = int(s.battle_slots[cap])
		ep["seen"] = XTianqiWeakClear._seen.get(int(strong[0]))
		XTianqiWeakClear._tracking = false
		XTianqiWeakClear._state = null
	_check("enforce_party_fill_noted", ep.get("changed") == true and ep.get("slot") == int(strong[0]) and ep.get("seen") == false, ep)
	# 换上来没行动就倒下、再撤走——换人那一刻记
	s = _state("jianxian", weak.slice(0, 5))
	var sw := {}
	host.during = func():
		var lg := XBattleLogic.new()
		lg.setup(1, s)
		var w: XActor = s.helper()
		XTianqi._joining = true
		s.add_actor(int(strong[0]))
		XTianqi._joining = false
		s.battle_slots[XTianqi.HELPER_SLOT] = int(strong[0])
		var out_id := int(lg.actors[0].actor_id)
		var st: XActor = lg.tianqi_swap(lg.actors[0])
		sw["in"] = st != null and int(st.actor_id) == int(strong[0])
		if st != null:
			st.hp = 0
			sw["dead"] = st.is_dead()
			sw["back"] = lg.tianqi_swap(st) == null  # 倒下的人不能换（D57 单起，XTianqi.HELPER_RULES）；改由出战栏直接撤走
			s.battle_slots[s.battle_slots.find(int(strong[0]))] = out_id
		s.battle_slots[XTianqi.HELPER_SLOT] = w.actor_id
		lg.end_battle(0)
	_check("swap_in_dead_no_action", await XTianqiWarLine.run_final(host, s) == 0 and not XTianqiWeakClear.has(s)
		and sw.get("in") == true and sw.get("dead") == true and sw.get("back") == true and not s.battle_slots.has(int(strong[0])), sw)
	# 成长型角色一律不算弱者（Kyo 11-14）：三笠 95（锻炼变量 1490）、饿狼 173（进阶）
	_check("growth_list", XTianqiWeakClear.is_growth(95) and XTianqiWeakClear.is_growth(173) and not weak.any(func(id): return XTianqiWeakClear.is_growth(int(id))))
	host.during = Callable()
	var mk := 95
	var gslots := weak.slice(0, 4) + [mk]
	# 未练：战斗档是弱者（档位加成照弱者算，别处不动），全弱者判定不算
	s = _state("jianxian", gslots)
	s.set_variable(1490, 0)
	var raw_weak := XTianqiSkills.battle_tier(mk, s) == XTier.WEAK
	_check("growth_untrained_not_counted", raw_weak and not XTianqiWeakClear.is_weak(mk, s)
		and await XTianqiWarLine.run_final(host, s) == 0 and not XTianqiWeakClear.has(s), raw_weak)
	# 练满：强者，也不算
	s = _state("jianxian", gslots)
	s.set_variable(1490, 10)
	_check("growth_trained_not_counted", XTianqiSkills.battle_tier(mk, s) != XTier.WEAK
		and await XTianqiWarLine.run_final(host, s) == 0 and not XTianqiWeakClear.has(s))
	# 饿狼没进阶（人类形态，战斗档弱者）放在上场位：也不算
	var wolf := 173
	s = _state("jianxian", [wolf] + weak.slice(0, 4))
	var wolf_weak := XTianqiSkills.battle_tier(wolf, s) == XTier.WEAK
	_check("growth_wolf_not_counted", await XTianqiWarLine.run_final(host, s) == 0 and not XTianqiWeakClear.has(s), wolf_weak)
	# 只在战斗中行动过（不在开战、结束的出战栏）也不算：真战斗里换上三笠行动一回合再换回去
	s = _state("jianxian", weak.slice(0, 5))
	s.set_variable(1490, 0)
	host.during = func():
		var lg := XBattleLogic.new()
		lg.setup(1, s)
		var w: XActor = s.helper()
		XTianqi._joining = true
		s.add_actor(mk)
		XTianqi._joining = false
		s.battle_slots[XTianqi.HELPER_SLOT] = mk
		var st: XActor = lg.tianqi_swap(lg.actors[0])
		var c := {}
		for x in lg.actors:
			c[x] = [XDB.rec("Skills", 2), null]
		lg.run_turn(c)
		if st != null:
			lg.tianqi_swap(st)
		s.battle_slots[XTianqi.HELPER_SLOT] = w.actor_id
		lg.end_battle(0)
	_check("growth_mid_battle_not_counted", await XTianqiWarLine.run_final(host, s) == 0 and not XTianqiWeakClear.has(s) and not s.battle_slots.has(mk))
	host.during = Callable()
	# 对照：纯固定弱者照记
	var s3 := _state("jianxian", weak.slice(0, 5))
	_check("fixed_weak_records", await XTianqiWarLine.run_final(host, s3) == 0 and XTianqiWeakClear.has(s3))
	# 再挑战 36 层（不记通关）不算
	var s2 := _state("jianxian", weak.slice(0, 5))
	XTianqiSummit.progress(s2)["cleared"] = true
	await XTianqiSummit.rechallenge(host, s2, 36)
	_check("rechallenge_not_counted", not XTianqiWeakClear.has(s2))


## gpt 复核 P2：游戏代码里写出战栏只能走 XState.set_battle_slot（单格）或 battle_slots 的 setter（整列赋值）。
## 扫 modes/xiyou 全部 .gd，三类绕过写法逐文件计数，和白名单比（新加一处就挂）：
## - index：battle_slots[…] = 直接下标赋值
## - mutate：battle_slots.append／insert／erase／pop_* 等原地修改
## - alias：把 battle_slots 本身（不是 duplicate）交给别的变量、函数参数或字典值——之后经别名原地写就绕过了上面两条
## 白名单依据见交付单「核查返修」三次复核一节。
func _slot_write_guard() -> void:
	var allow := {
		"res://modes/xiyou/core/xstate.gd": {"index": 1, "alias": 1},  # set_battle_slot 本身；to_dict 存档字典（存盘只读）
		"res://modes/xiyou/ui/party_scene.gd": {"index": 6},  # 整队页：战斗里打不开
		"res://modes/xiyou/core/imported_balance.gd": {"index": 1},  # 写 0（读档迁移时停用角色移出）
		"res://modes/xiyou/core/actor_warehouse.gd": {"mutate": 1},  # erase：角色仓库（大厅页面）移出
	}
	var kinds := {
		"index": RegEx.create_from_string("battle_slots\\[[^\\]]*\\]\\s*=[^=]"),
		"mutate": RegEx.create_from_string("battle_slots\\.(append|append_array|insert|erase|remove_at|clear|fill|assign|resize|push_back|push_front|pop_back|pop_front|pop_at|reverse|sort|sort_custom|shuffle)\\("),
		"alias": RegEx.create_from_string("(=|\\(|,|:)\\s*(?:[A-Za-z_][A-Za-z0-9_()]*\\.)*battle_slots\\s*(\\)|,|\\}|$)"),
	}
	var found := {}
	var stack := ["res://modes/xiyou"]
	while not stack.is_empty():
		var dir: String = stack.pop_back()
		for sub in DirAccess.get_directories_at(dir):
			stack.append(dir.path_join(sub))
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".gd"):
				continue
			var path := dir.path_join(f)
			var counts := {}
			for line in FileAccess.get_file_as_string(path).split("\n"):
				var code := line.split("#")[0].strip_edges()
				if not code.contains("battle_slots"):
					continue
				for k in kinds:
					if kinds[k].search(code) != null:
						counts[k] = int(counts.get(k, 0)) + 1
			if not counts.is_empty():
				found[path] = counts
	_check("slot_write_choke", found == allow, found)


func _growth_fail_closed() -> void:
	var host := FakeHost.new()
	var tiers: Dictionary = XTianqiSkills.data().tiers
	var keep: Dictionary = tiers.growth
	XTianqiWeakClear._growth_warned = true  # 游戏里报一次 push_error；测试里先压掉（并行测试把 ERROR: 行判失败）
	# 名单缺失
	tiers.erase("growth")
	var s := _state("jianxian", weak.slice(0, 5))
	s.achievements.erase("142")
	_check("growth_missing_closed", not XTianqiWeakClear.growth_ok() and await XTianqiWarLine.run_final(host, s) == 0
		and not XTianqiWeakClear.has(s) and not s.achievements.has("142") and not host.said.any(func(t): return str(t).contains("全弱者通关")))
	# 名单为空
	tiers["growth"] = {}
	s = _state("jianxian", weak.slice(0, 5))
	s.achievements.erase("142")
	_check("growth_empty_closed", not XTianqiWeakClear.growth_ok() and await XTianqiWarLine.run_final(host, s) == 0
		and not XTianqiWeakClear.has(s) and not s.achievements.has("142"))
	tiers["growth"] = keep
	s = _state("jianxian", weak.slice(0, 5))
	_check("growth_restored_records", XTianqiWeakClear.growth_ok() and await XTianqiWarLine.run_final(host, s) == 0 and XTianqiWeakClear.has(s))


func _other_difficulty() -> void:
	var host := FakeHost.new()
	var s := _state("xunchang", weak.slice(0, 5))
	_check("xunchang_win", await XTianqiWarLine.run_final(host, s) == 0 and XTianqiWeakClear.has(s, "xunchang") and not XTianqiWeakClear.has(s, "jianxian"))
	_check("xunchang_line", host.said.any(func(t): return str(t).contains("寻常")))


func _legacy_and_switches() -> void:
	# 战斗中断（run_final 没走到 finish）：换档时统一清掉上一档的跟踪，新档不记、不能收；下一次 begin 重置
	var old := _state("jianxian", weak.slice(0, 5))
	XTianqiWeakClear.begin(old)
	var fresh := _state("jiusi", weak.slice(0, 5))
	XTianqiWeakClear.note_slots(fresh)
	var sh := FakeHost.new()
	_check("stale_other_save", not XTianqiWeakClear._tracking and not XTianqiWeakClear._live(old) and not XTianqiWeakClear._live(fresh)
		and not await XTianqiWeakClear.finish(sh, fresh, 0) and not XTianqiWeakClear.has(fresh) and sh.said.is_empty())
	XTianqiWeakClear.begin(old)
	var slots := weak.slice(0, 5)
	slots[0] = strong[0]
	var s0 := _state("jianxian", slots)
	XTianqiWeakClear.begin(s0)
	var w2 := _state("jianxian", weak.slice(0, 5))
	_check("stale_reset_by_begin", await XTianqiWarLine.run_final(sh, w2) == 0 and XTianqiWeakClear.has(w2)
		and not XTianqiWeakClear._tracking and XTianqiWeakClear._seen.is_empty())
	# 原版弱者挑战：天启篇存档的难度号到不了混沌（9），Map157／敌群 469 也不判
	var s := _state("zhengdao", weak.slice(0, 5))
	s.map_id = XWeakChallenge.FINAL_MAP
	XWeakChallenge.battle_setup(s, XWeakChallenge.FINAL_TROOP)
	_check("legacy_unreachable", s.difficulty != XWeakChallenge.CHAOS and XWeakChallenge.final_battle == null, s.difficulty)
	XWeakChallenge.final_battle = null
	# 原版档：不判、不记、行动不记
	var p := XState.new_game_blank()
	for id in weak.slice(0, 5):
		p.add_actor(int(id))
	XState.current = p
	XTianqiWeakClear.begin(p)
	var lg := XBattleLogic.new()
	lg.setup(1, p)
	var c := {}
	for a in lg.actors:
		c[a] = [XDB.rec("Skills", 2), null]
	lg.run_turn(c)
	_check("plain_not_tracked", not XTianqiWeakClear._tracking and XTianqiWeakClear._seen.is_empty())
	lg.end_battle(0)
	var ph := FakeHost.new()
	_check("plain_finish", not await XTianqiWeakClear.finish(ph, p, 0) and not XTianqiWeakClear.has(p) and ph.said.is_empty()
		and not p.flags.has("tianqi"))
	_check("plain_save_mark", XTianqiWeakClear.save_mark(p.to_dict()) == "")
	# 开关关掉：不记、读档界面不标
	var host := FakeHost.new()
	s = _state("jiusi", weak.slice(0, 5))
	XTianqiWeakClear.ENABLED = false
	_check("switch_off", await XTianqiWarLine.run_final(host, s) == 0 and not s.flags.tianqi.has("weak_clear")
		and not host.said.any(func(t): return str(t).contains("全弱者通关")))
	XTianqiWeakClear.ENABLED = true
	s.flags.tianqi["weak_clear"] = {"jiusi": {}}
	XTianqiWeakClear.ENABLED = false
	_check("switch_off_save_mark", XTianqiWeakClear.save_mark(s.to_dict()) == "")
	XTianqiWeakClear.ENABLED = true
	# 成就开关关掉：只记资格，不点亮 142
	s = _state("lianyu", weak.slice(0, 5))
	s.achievements.erase("142")
	XTianqiWeakClear.ACHIEVEMENT = false
	_check("achievement_off", await XTianqiWarLine.run_final(host, s) == 0 and XTianqiWeakClear.has(s, "lianyu") and not s.achievements.has("142"))
	XTianqiWeakClear.ACHIEVEMENT = true
