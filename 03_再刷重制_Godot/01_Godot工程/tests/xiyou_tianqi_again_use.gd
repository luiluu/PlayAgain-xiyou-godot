extends Node
## 天启篇改写技能的「再释放」接通（T063，Kyo D124=B；开关 XBattleLogic.TIANQI_AGAIN）：
## 一、名单＝改写稿 note_add 写了 AgainUse 的 22 处（20 个技能＋armor:3670、weapon:2021）＋说明写着「战技 10% 再次释放」、标签沿用原版的 2071、2356，
##     技能卡开时改写后的记录里真有这个标签、说明写着再释放。
## 二、每一处都生效：学了这招（或装上这件）的角色，again_use 几率与改写稿一致；按类型（All／Mf／Zj）分、掷在边界上（roll×100 < 几率）。
## 三、只认名单：原版留下的再释放（7190 时之主宰 100%、改写说明没写的遗留标签 7457 精灵至血 32%）、atkk（1817）天启篇照旧不读；
##     技能卡关、开关关、敌人、心钢 10227 不加。
## 四、实战 execute：198 雪山飞狐（药水）、826 倾国倾城（普攻）、2030 怨咒（魔法）掷中时多打一轮、没掷中照旧；
##     预算先用掉（take_extra 已经 false）照样再放，execute 前后回合预算的记录、再释放计数、extra_used 都不变（不占 take_extra）。
## 五、固定种子下真随机数：198 掷 400 次，触发率在 10% 附近（5%～15%）。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
var results: Array = []
var kit: Kit

## T978：逆天难、龙虎天师只给魔法回响。T826（D463）：保留的 3 处再释放被动（全降到 5%：诸葛孔明 5162、阿语 5506、渡鸦 10137）；T848 小明龙虎派 8039 照 D463 的 5% 新加一处
const EXPECT := {
	# T862 狼堡科技 1 级～满级：1%～5%
	4588: ["AgainUseAll", 1], 4589: ["AgainUseAll", 1], 4590: ["AgainUseAll", 2], 4591: ["AgainUseAll", 2], 4592: ["AgainUseAll", 3],
	4593: ["AgainUseAll", 3], 4594: ["AgainUseAll", 4], 4595: ["AgainUseAll", 4], 4596: ["AgainUseAll", 5], 4597: ["AgainUseAll", 5],
	5162: ["AgainUseMf", 5], 5506: ["AgainUseAll", 5], 10137: ["AgainUseMf", 5], 8039: ["AgainUseMf", 5],
	4924: ["AgainUseZj", 10],  # T978：斧头帮主「万象灰烬」学到的那版「金箍」，祥云换成战技回响
	"armor:4110": ["AgainUseAll", 5],  # T928 奔走之友
}
const ATTACK := 1
const WAR := 9  # 战技 stypeId 1
const MAGIC := 51  # 魔法 stypeId 2


## 只把再释放这一路的随机数换成定值（roll < 0 时照走真随机数），别的照原样
class RollLogic extends XBattleLogic:
	var roll := -1.0
	func _float(reason: String) -> float:
		if reason == "again_use" and roll >= 0.0:
			return roll
		return super._float(reason)


func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _state() -> XState:
	var w := XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var lineup := [w[0], w[1], w[2], w[3], w[4]]
	var s := XTianqi.start_new_game(3, "jianxian", lineup)
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	XState.current = s
	return s


func _run() -> void:
	# T220（T012-c）：期四总开关、熟练度默认开了；本专项是总开关关着时写的（原版量级、K 按 1、治疗 ×5、CARDS 单独隔离卡），照原条件拨回关跑
	XTianqiBase.PHASE4 = false
	XTianqiSkills.MASTERY = false
	XTianqiSkills.reload_table()
	XTianqiBase.clear_cache()
	kit = Kit.new("xiyou_tianqi_again_use")
	seed(20261116)
	XTianqiSkills.reload_table()
	XTianqiSkills.CARDS = true
	var prev_uncap := XTianqiLedger.UNCAP_ACTIONS
	XTianqiLedger.UNCAP_ACTIONS = false  # 本专项先测 passive_repeats 回退通路；再切回 true 验 T826 统一收口
	_table()
	_each()
	_scope()
	_execute()
	_seeded()
	XTianqiLedger.UNCAP_ACTIONS = prev_uncap
	_t826_unified()
	XTianqiSkills.CARDS = false
	XBattleLogic.TIANQI_AGAIN = true
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail).left(3000))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


# ---- 一、22 处 ----
func _table() -> void:
	_state()
	var tab := XTianqiSkills.again_sources()
	var keys := tab.keys().map(func(k): return str(k))
	keys.sort()
	var want := EXPECT.keys().map(func(k): return str(k))
	want.sort()
	_check("table_is_the_16", keys == want and keys.size() == 16, [keys.size(), keys])
	var bad := []
	for k in EXPECT:
		if k is int:
			var r := XDB.rec("Skills", k)
			var desc := str(r.get("description", "")) + str(r.get("note", ""))
			if not (r.get("meta", {}) as Dictionary).has(EXPECT[k][0]) or not desc.contains("回响"):
				bad.append(k)
	_check("rec_meta_has_tag", bad.is_empty(), bad)


# ---- 二、每一处 ----
func _each() -> void:
	var L := RollLogic.new()
	var atk := XDB.rec("Skills", ATTACK)
	var war := XDB.rec("Skills", WAR)
	var mag := XDB.rec("Skills", MAGIC)
	_check("probe_skill_types", int(war.stypeId) == 1 and int(mag.stypeId) == 2, [war.stypeId, mag.stypeId])
	var bad := []
	for k in EXPECT:
		var s := _state()
		var a := s.actor(int(s.battle_slots[0]))
		if k is int:
			a.learn_skill(k)
		else:
			var kind := str(k).split(":")[0]
			var item := XGear.create(kind, int(str(k).split(":")[1]), s)
			var slot := 0 if kind == "weapon" else a.equip_slots().find(int(item.etypeId))
			a.equips[slot] = item
		a.refresh_passive()
		var rate := int(EXPECT[k][1])
		var tag := str(EXPECT[k][0])
		var got := {"war": XTianqiSkills.again_use(a, war), "mag": XTianqiSkills.again_use(a, mag), "atk": XTianqiSkills.again_use(a, atk)}
		var want := {"war": rate if tag != "AgainUseMf" else 0, "mag": rate if tag != "AgainUseZj" else 0, "atk": rate if tag == "AgainUseAll" else 0}
		# 边界：roll×100 < 几率 才 +1（用这一处吃得到的那招）
		var probe := mag if tag == "AgainUseMf" else war
		L.roll = (rate - 0.01) / 100.0
		var hit := L.passive_repeats(a, probe, 1)
		L.roll = rate / 100.0
		var miss := L.passive_repeats(a, probe, 1)
		L.roll = 0.0
		var atk_n := L.passive_repeats(a, atk, 1)
		if got != want or hit != 2 or miss != 1 or atk_n != (2 if tag == "AgainUseAll" else 1):
			bad.append({"k": k, "got": got, "want": want, "hit": hit, "miss": miss, "atk": atk_n})
	_check("each_of_3_rolls", bad.is_empty(), bad)


# ---- 三、只认改写稿 ----
func _scope() -> void:
	var L := RollLogic.new()
	L.roll = 0.0
	var war := XDB.rec("Skills", WAR)
	var s := _state()
	var a := s.actor(int(s.battle_slots[0]))
	for id in [7190, 7457, 1817]:
		a.learn_skill(id)
	a.refresh_passive()
	_check("original_tags_not_read", XTianqiSkills.again_use(a, war) == 0 and L.passive_repeats(a, war, 1) == 1, L.passive_repeats(a, war, 1))
	a.learn_skill(5506)
	a.refresh_passive()
	_check("rework_tag_read", L.passive_repeats(a, war, 1) == 2)
	_check("heartsteel_skipped", L.passive_repeats(a, XDB.rec("Skills", XHeartsteel.SKILL), 1) == 1 and L.passive_repeats(a, XDB.rec("Skills", XHeartsteel.LEV_SKILL), 1) == 1)
	XBattleLogic.TIANQI_AGAIN = false
	_check("switch_off", L.passive_repeats(a, war, 1) == 1)
	XBattleLogic.TIANQI_AGAIN = true
	XTianqiSkills.CARDS = false
	_check("cards_off", XTianqiSkills.again_use(a, war) == 0 and L.passive_repeats(a, war, 1) == 1)
	XTianqiSkills.CARDS = true
	var e := XEnemy.new().setup(1, 3)
	_check("enemy_untouched", L.passive_repeats(e, war, 1) == 1)
	# 西游档不读改写稿（198 原版标签另算：西游档走 passive_again，这里只看 again_use）
	XState.current.flags.erase("tianqi")
	_check("xiyou_no_rework", not XTianqiLedger.active() and XTianqiSkills.again_use(a, war) == 0)


# ---- 四、实战 ----
func _hits(logs: Array, t) -> int:
	return logs.filter(func(l): return str(l.get("type", "")) == "hit" and l.get("target") == t).size()


## 学 id、用 how（"potion" 对自己用药水；否则对敌人用这招）出手一次；返回 [命中数, 预算记录前后是否一样, take_extra 已用完]
func _act(id: int, how, roll: float) -> Dictionary:
	var s := _state()
	var a := s.actor(int(s.battle_slots[0]))
	a.learn_skill(id)
	a.refresh_passive()
	var L := RollLogic.new()
	L.roll = roll
	L.elite_roll = 100.0
	L.setup(2, s)
	for e in L.enemies:
		e.hp = e.mhp
	# 先把这回合多 1 次的预算用掉：再释放照样放才算「不占预算」
	var used := XTianqiLedger.take_extra(L, a, "test.prefill", true) and not XTianqiLedger.take_extra(L, a, "test.prefill2", true)
	var before := JSON.stringify(XTianqiLedger._budget(L))
	var extra_before := XTianqiLedger.extra_used(L, a)
	var logs: Array
	var target
	if how is String and how == "potion":
		s.gain_item(1, 3)
		a.hp = 1.0
		target = a
		logs = L.execute(a, XDB.rec("Items", 1), a)
	else:
		var sk := XDB.rec("Skills", int(how))
		a.mp = a.mmp
		a.tp = 100
		target = L.enemies[0]
		logs = L.execute(a, sk, target)
	var after := JSON.stringify(XTianqiLedger._budget(L))
	var out := {"hits": _hits(logs, target), "budget_same": before == after and XTianqiLedger.extra_used(L, a) == extra_before,
		"budget_on": XTianqiLedger.budget_on(L, a), "prefilled": used}
	L.end_battle()
	return out


func _execute() -> void:
	var rows := {}
	var ok := true
	for c in [[5506, "potion"], [5506, ATTACK], [10137, MAGIC]]:  # T977：普攻只吃攻击速度，不再释放
		var on := _act(int(c[0]), c[1], 0.02)
		var off := _act(int(c[0]), c[1], 0.5)
		rows[str(c)] = [on, off]
		ok = ok and int(off.hits) >= 1 and int(on.hits) == (1 if c[1] is int and c[1] == ATTACK else 2) * int(off.hits) and on.budget_same and on.budget_on and on.prefilled
	_check("execute_recasts_free_of_budget", ok, rows)
	# 魂海刻度是魔法再释放：普攻不加
	var war := _act(10137, ATTACK, 0.02)
	var war_off := _act(10137, ATTACK, 0.5)
	_check("execute_mf_not_on_attack", int(war.hits) == int(war_off.hits) and int(war.hits) >= 1, [war, war_off])


# ---- 五、真随机数 ----
func _seeded() -> void:
	var s := _state()
	var a := s.actor(int(s.battle_slots[0]))
	a.learn_skill(5506)
	a.refresh_passive()
	var L := RollLogic.new()
	L.setup(2, s)
	var war := XDB.rec("Skills", WAR)
	var n := 0
	for i in 400:
		n += L.passive_repeats(a, war, 1) - 1
	L.end_battle()
	_check("seeded_rate_near_5pct", n >= 8 and n <= 36, n)


# ---- 六、T826 开启时收口进 XTianqiAffixBattle.end_action，passive_repeats 不重复掷骰 ----
func _t826_unified() -> void:
	var s := _state()
	var a := s.actor(int(s.battle_slots[0]))
	a.learn_skill(5506)
	a.refresh_passive()
	var L := RollLogic.new()
	L.roll = 0.0
	var war := XDB.rec("Skills", WAR)
	_check("t826_passive_repeats_no_dup", XTianqiSkills.again_use(a, war) == 5 and L.passive_repeats(a, war, 1) == 1,
		[XTianqiSkills.again_use(a, war), L.passive_repeats(a, war, 1)])
