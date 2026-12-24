extends Node
## T895：启封徐凤年剑一～剑八（9987～9994）改成被动后仍能主动放（自动战斗放 9994 打出原版写死的 1 万亿）。
## 1) 31 层、种子 1：自动战斗（智能 AI、技能顺序表每回合排 9994）一次都放不出剑一～剑八；
## 2) 手动、挂机清单、技能顺序表、战斗技能表同样放不出；被动效果（开战挂 2530～2537、命中追加伤害）照旧，剑九、9998 照旧能放；
## 3) 数据校验：启封下类别是「被动」的技能不得在战斗中能主动放（场合 0／1），白名单见 PASSIVE_ACTIVE_OK。
const PASSIVE_ACTIVE_OK := {
	2504: "五行移位：原版就是用了切换五行术的功能键",
	5883: "重生之流派选择系统：原版就是用了开选择框",
	10538: "完全形态*虚白：原版就是用了变身",
}
const SWORD_FIRST := 9987
const SWORD_LAST := 9994
var passed := 0
var total := 0


func check(tag: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", tag, " ", JSON.stringify(detail))


func _ready() -> void:
	_run.call_deferred()


func _is_sword(sk: Dictionary) -> bool:
	return int(sk.get("id", 0)) >= SWORD_FIRST and int(sk.get("id", 0)) <= SWORD_LAST


func _make_state() -> XState:
	var s := XState.new_game(XTianqi.legacy_of("zhengdao"), 152, [])
	s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": "zhengdao", "lineup": [152]}
	s.random_master = XRandomStream.hex64(1)
	s.actor_max_level = 81
	XState.current = s
	if not s.party.has(152):
		XTianqi._joining = true
		s.add_actor(152)
		XTianqi._joining = false
	for i in 5:
		s.set_battle_slot(i, 152 if i == 0 else 0)
	s.set_variable(20, 31)
	var a := s.actor(152)
	a.change_level_mv(81)
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	return s


func _run() -> void:
	XSave.dir_override = "user://test_xiyou_t895"
	XConfig.path_override = XSave.dir().path_join("options.json")
	XMessageBox.auto = true
	seed(1)

	# ---- 一、31 层自动战斗 ----
	for smart in [true, false]:
		XConfig.set_smart_ai(smart)
		var s := _make_state()
		var a := s.actor(152)
		for t in range(1, 7 if not smart else 1):  # 智能 AI 那轮不排顺序表，让 AI 自己挑
			XHangUpAuto.data(s, "ActSkill")[a.display_name() + XHangUpAuto.three(t)] = SWORD_LAST
		var logic := XBattleLogic.new()
		logic.setup(125, s, XBattleRandom.create(XRandomStream.hex64(1)))
		logic.auto = true
		var states := range(2530, 2538).filter(func(id): return not a.is_state_affected(id))
		check("passive_states.smart_%s" % smart, states.is_empty(), states)  # 被动效果不能跟着封掉
		var cast: Array = []
		for t in 5:
			# 首领先手会打死单人队，这里只走徐凤年自己这一步：回合开始 → 自动战斗选招 → 出手
			logic.start_turn()
			for e in logic.enemies:
				e.hp = e.param(0)
			a.hp = a.param(0)
			a.mp = a.param(1)
			a.tp = 100
			var cmd: Array = logic.auto_battle_action(a)
			cast.append(int(cmd[0].id))
			logic.act(a, cmd[0], cmd[1])
		var bad := cast.filter(func(id): return id >= SWORD_FIRST and id <= SWORD_LAST)
		check("auto_31f.smart_%s" % smart, not cast.is_empty() and bad.is_empty(), cast)

		# 二、各条出招口子
		var usable := logic.usable_skills(a).filter(_is_sword).map(func(x): return int(x.id))
		check("usable.smart_%s" % smart, usable.is_empty(), usable)
		var bet := XHangUpAuto.bet_skills(logic, a).filter(_is_sword).map(func(x): return int(x.id))
		check("hangup_list.smart_%s" % smart, bet.is_empty(), bet)
		var can := []
		for id in range(SWORD_FIRST, SWORD_LAST + 1):
			if logic.can_use(a, XDB.rec("Skills", id)):
				can.append(id)
		check("can_use.smart_%s" % smart, can.is_empty(), can)
		check("scheduled.smart_%s" % smart, XHangUpAuto.scheduled_skill(s, logic, a, 1).is_empty())
		check("learned", a.skill_ids.has(SWORD_LAST), a.skill_ids)
		check("sword9_still_active", int(XDB.rec("Skills", 9995).occasion) == 1 and int(XDB.rec("Skills", 9998).occasion) == 1)

	# ---- 三、数据校验：被动类别不得能主动放 ----
	var s2 := _make_state()
	XState.current = s2
	var leaks := []
	var stype_passive: int = XDB.table("System").skillTypes.find("被动")
	var ids := {}
	for r in XDB.table("Skills"):
		if r is Dictionary:
			ids[int(r.id)] = true
	for k in XTianqiSkills.data().get("new_skills", {}):
		ids[int(k)] = true
	for id in ids:
		var sk := XDB.rec("Skills", id)
		if sk.is_empty() or not int(sk.get("occasion", 0)) in [0, 1]:
			continue
		if int(sk.get("stypeId", 0)) == stype_passive or str(XTianqiSkills.spec(id).get("kind", "")) == "被动":
			if not PASSIVE_ACTIVE_OK.has(id):
				leaks.append([id, str(sk.name)])
	check("data.passive_not_castable", stype_passive > 0 and leaks.is_empty(), leaks)

	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)
