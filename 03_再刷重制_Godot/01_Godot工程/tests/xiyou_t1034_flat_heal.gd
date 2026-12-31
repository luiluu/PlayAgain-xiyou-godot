extends Node
## T1034：装备「每次主动治疗 +N」接进启封治疗结算。
## 查：单体、群体各一整份；目标受疗怎么变，固定值和主治疗量的比例都不变；施法者的治疗加成不放大它；
## 启封全部会回血的招照 fixtures/xiyou_t1034_heal_skills.json 逐招真放一遍（加或不加），自动战斗估的治疗量同步；
## 道具、吸血、持续回血、复活、护盾招、敌人都不加；新补标签的 6 件；关开关和西游档不变。加 --dump-table 只打印量到的结果。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const N := 750.0
const HEALER := 40   # 小白龙
const SINGLE := 1118 # 生命之水
const GROUP := 5930  # 说唱（全体）

var checks := 0
var passed := 0
var s: XState
var healer := HEALER


func _check(n: String, ok: bool, got = "") -> void:
	checks += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", n, " ", str(got).left(500))


func _ready() -> void:
	_run.call_deferred()


## 三人队，施法者只穿一件 it；prep(logic) 摆状态
func _arena(it: Dictionary, prep := Callable()) -> XBattleLogic:
	s.party.clear()
	s.battle_slots.clear()
	for id in [healer, 2, 13]:
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
		var m: XActor = s.actor(id)
		m.change_level(75)
		for k in m.equips.size():
			m.equips[k] = null
	var a: XActor = s.actor(healer)
	if not it.is_empty():
		a.equips[a.equip_slots().find(int(it.etypeId))] = it
	for m in s.members():
		m.param_mark_dirty()
		m.refresh_passive()
		m.recover_all()
		m.buffs.fill(0)  # 上一招加的能力提升别带过来
	var logic := XBattleLogic.new()
	logic.setup(194, s, XBattleRandom.create("0000000000001034"))
	for m in logic.actors:
		m.hp = 1
	if prep.is_valid():
		prep.call(logic)
	return logic


## 放一招，返回 {目标号: 结算回血}（结算值，不受最大生命截断）
func _cast(it: Dictionary, rec: Dictionary, on: bool, prep := Callable(), ti := 1, only := 0) -> Dictionary:
	XTianqiCombat.FLAT_HEAL = on
	only = only if only > 0 else int(rec.id)
	var logic := _arena(it, prep)
	var out := {}
	for l in logic.act(logic.actors[0], rec, logic.actors[ti]):
		if l is Dictionary and l.get("type") == "hit" and l.get("target") is XActor and float(l.get("hp", 0.0)) < 0.0 and int(l.skill.get("id", 0)) == only:
			var k := int(l.target.actor_id)
			out[k] = float(out.get(k, 0.0)) - float(l.hp)
	XTianqiCombat.FLAT_HEAL = true
	return out


## 开－关，每个目标的差
func _diff(it: Dictionary, rec: Dictionary, prep := Callable(), ti := 1, only := 0) -> Array:
	var x := _cast(it, rec, true, prep, ti, only)
	var y := _cast(it, rec, false, prep, ti, only)
	return x.keys().map(func(k): return x[k] - float(y.get(k, 0.0)))


func _gear(kind: String, id: int) -> Dictionary:
	return XGear.template(kind, id)


## 给一件装备加一条受疗特性
func _rec_gear(v: float) -> Dictionary:
	var it := _gear("armor", 1832)
	it.traits = (it.traits as Array) + [{"code": 23, "dataId": 2, "value": v}]
	return it


func _new_game() -> XState:
	var g: XState = Kit.new_game("lianyu")
	XState.current = g
	return g


## 目标受疗的各种来源，单独和叠着：固定值部分 ÷ 主治疗部分都等于没有任何倍率时的比例
func _ratio(single: Dictionary) -> void:
	var book := _gear("armor", 1832)
	var up := _rec_gear(1.5)
	var wound := func(logic): logic.actors[0].add_state(53)
	var scroll := func(logic):
		if not logic.has_meta("xtrumpet"):
			logic.set_meta("xtrumpet", {"holders": {}, "units": {}})
		logic.get_meta("xtrumpet").holders[3] = [logic.actors[0]]
	var affix_gear := book.duplicate(true)
	affix_gear.tianqi_affixes = [{"key": "heal_received", "tier": 4, "grade": "normal", "extra": {}}]
	var both := func(logic):
		wound.call(logic)
		scroll.call(logic)
	var m0 := float(_cast(book, single, false, Callable(), 0).values()[0])
	for c in [["wound", book, wound], ["rec_up", up, Callable()], ["rec_up_wound", up, wound], ["scroll3", book, scroll], ["affix", affix_gear, Callable()], ["wound_scroll3", book, both],
			["rec_up_wound_scroll3", up, both]]:
		var m := float(_cast(c[1], single, false, c[2], 0).values()[0])
		var f := float(_cast(c[1], single, true, c[2], 0).values()[0]) - m
		_check("ratio." + c[0], absf(m - m0) > 1.0 and f > 0.0 and absf(f - N * m / m0) <= 1.5, [m0, m, f, N * m / m0])
	# 疫病在扣血回血那一步整笔乘，叠着受疗加成和重伤：直接走结算
	var hp := []
	for c in [[false, true], [false, false], [true, true], [true, false]]:
		XTianqiCombat.FLAT_HEAL = c[1]
		var logic := _arena(up, wound)
		var a: XActor = logic.actors[0]
		logic._action_resources = logic._new_lifecycle_resources()
		var v := float(XDamage.calculate(single, a, a, {"variance": false, "vars": logic.vars(), "tianqi_logic": logic}).value)
		if c[0]:
			logic.set_meta(XTianqiHorsemen.META, {"line": "", "mode": "", "knight": null, "marks": {a: {"plague": true}}})
		logic.execute_hp_damage(a, a, v, false, single)
		logic.remove_meta(XTianqiHorsemen.META)
		hp.append(a.hp - 1.0)
	XTianqiCombat.FLAT_HEAL = true
	_check("ratio.plague", hp[3] < hp[1] * 0.9 and hp[3] > 0.0 and absf((hp[2] - hp[3]) / hp[3] - (hp[0] - hp[1]) / hp[1]) < 0.001, hp)
	_check("rec0.none", _cast(book, single, true, func(logic): logic.actors[0].add_state(1385), 0).is_empty())


## 施法者自己的治疗加成（治疗词条、开刃·书）只放大主治疗，固定值照旧一份
func _caster_side(single: Dictionary) -> void:
	var m0 := float(_cast(_gear("armor", 1832), single, false).values()[0])
	var book := _gear("armor", 1832)
	book.tianqi_affixes = [{"key": "heal_dealt", "tier": 4, "grade": "normal", "extra": {}}]
	var p: Array = _cast(book, single, false).values()
	_check("caster.affix", float(p[0]) > m0 * 1.05 and _diff(book, single) == [N], [m0, p, _diff(book, single)])
	var v := []
	for on in [true, false]:
		XTianqiCombat.FLAT_HEAL = on
		var logic := _arena(_gear("armor", 1832))
		XTusu._act = {"book_heming": 1.3}
		v.append(XTusu.book_heal(float(XDamage.calculate(single, logic.actors[0], logic.actors[1], {"variance": false, "vars": logic.vars(), "tianqi_logic": logic}).value)))
		XTusu._act = {}
	XTianqiCombat.FLAT_HEAL = true
	_check("caster.book", v[1] < -m0 * 1.2 and absf(v[1] - v[0] - N) <= 1.0, v)


## 启封全部会回血的招：公式回复、效果回复、放完自回、动作脚本回血、能复活
static func _heals(rec: Dictionary) -> bool:
	return int(rec.get("damage", {}).get("type", 0)) == 3 or XTianqiSkills.spec(int(rec.id)).has("self_heal") \
		or rec.get("effects", []).any(func(e): return int(e.code) == 11 or (int(e.code) == 22 and int(e.dataId) == 1)) \
		or RegEx.create_from_string("(?im)^\\s*HP\\s*[+＋]").search(str(rec.get("note", ""))) != null


## 逐招真放一次。目标都带重伤（受疗打折），生命上限垫高 50 倍，免得回满把固定值截掉；看每个目标实际多回了多少
func _measure(rec: Dictionary, caster: int) -> Dictionary:
	var hp := []
	var ai := []
	var rate := 0.0
	var foe := XBattleEval.for_opponent(rec)
	var dead := XBattleEval.for_dead_friend(rec)
	for on in [true, false]:
		XTianqiCombat.FLAT_HEAL = on
		healer = caster
		var book := _gear("armor", 1832)
		book.traits = (book.traits as Array) + [{"code": 21, "dataId": 0, "value": 50.0}]
		var logic := _arena(book, func(l):
			l.actors[1].keep_unequippable = true
			l.actors[1].equips[l.actors[1].equip_slots().find(int(book.etypeId))] = book.duplicate(true)
			for m in l.actors:
				m.param_mark_dirty()
				m.hp = 1
				m.add_state(53))
		healer = HEALER
		var a: XActor = logic.actors[0]
		var b: XActor = a if XBattleEval.for_user(rec) else logic.actors[1]
		rate = b.rec
		if XBattleEval.for_friend(rec) and not dead:
			ai.append(XSmartAI.new(logic, a).healing_amount(b, rec, false, false))
		if dead:
			b.hp = 0
			b.add_state(1)
		var settled := 0.0
		if foe:
			logic.act(a, rec, logic.enemies[0])  # 伤害招：整个行动走完，放完自回、动作脚本回血都在里面
		else:
			if int(rec.damage.type) == 3:
				settled = -float(XDamage.calculate(rec, a, b, {"variance": false, "vars": logic.vars(), "tianqi_logic": logic}).value)
			var r := logic.apply(a, rec, b)  # 只结算这一招本身：跟着再放的招各有自己一行
			if int(rec.damage.type) != 3:
				settled = -float(r.get("hp", 0.0))
		hp.append([b.hp, logic.actors.reduce(func(acc, m): return acc + m.hp, 0.0), b.mhp, settled])
	XTianqiCombat.FLAT_HEAL = true
	var full: bool = hp[1][0] >= hp[1][2]  # 一口就回满的几招：改看截断前的结算值
	return {"plus": hp[0][3] - hp[1][3] if full else hp[0][0] - hp[1][0], "team": hp[0][1] - hp[1][1], "healed": hp[1][0] - 1.0, "want": N * rate, "rate": rate, "full": full, "ai": ai[0] - ai[1] if ai.size() == 2 else 0.0}


func _table() -> void:
	var rows := {}
	s.flags["guyu_relic_granted"] = true
	for r in JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/xiyou_t1034_heal_skills.json")):
		rows[int(r[0])] = r
	var dump := OS.get_cmdline_user_args().has("--dump-table")
	var missing := []
	var wrong := []
	var ai_wrong := []
	var added := 0
	var seen := 0
	for raw in XDB.table("Skills"):
		if not raw is Dictionary:
			continue
		var rec := XDB.rec("Skills", int(raw.id))
		if not _heals(rec):
			continue
		seen += 1
		var row: Array = rows.get(int(rec.id), [])
		var m := _measure(rec, int(row[5]) if row.size() > 5 else (175 if int(rec.id) == 10288 else HEALER))
		if dump:
			print("ROW|%d|%s|%d|%s" % [int(rec.id), rec.name, int(rec.get("scope", 0)), JSON.stringify(m)])
			continue
		if row.is_empty():
			missing.append(int(rec.id))
			continue
		var want: float = m.want if bool(row[3]) else 0.0
		added += int(want > 0.0)
		if absf(m.plus - want) > 1.0 or (want > 0.0 and m.healed <= 0.0) or (want == 0.0 and not m.full and m.team != 0.0):
			wrong.append([int(rec.id), rec.name, m])
		if absf(m.ai - want) > 1.0:
			ai_wrong.append([int(rec.id), rec.name, m])
	_check("table.complete", missing.is_empty() and seen == rows.size(), [seen, rows.size(), missing])
	_check("table.cast", wrong.is_empty() and added > 60, [added, wrong])
	_check("table.ai", ai_wrong.is_empty(), ai_wrong)


## 穿两件、换人穿、存读档后再放
func _swap_and_save(kit, single: Dictionary) -> void:
	s = _new_game()
	var logic := _arena(_gear("armor", 1832))
	var a: XActor = logic.actors[0]
	var b: XActor = logic.actors[1]
	a.keep_unequippable = true
	b.keep_unequippable = true
	var plus := func(l: XBattleLogic, u: XActor) -> float:
		var v := []
		for on in [true, false]:
			XTianqiCombat.FLAT_HEAL = on
			v.append(float(XDamage.calculate(single, u, l.actors[2], {"variance": false, "vars": l.vars(), "tianqi_logic": l}).value))
		XTianqiCombat.FLAT_HEAL = true
		return v[1] - v[0]
	var ring := _gear("armor", 3995)
	var spare: int = a.equip_slots().find(int(ring.etypeId))
	a.equips[spare] = ring
	a.param_mark_dirty()
	_check("two_pieces", plus.call(logic, a) == N + 1000.0, plus.call(logic, a))
	a.equips[spare] = null
	b.equips[spare] = ring
	for m in [a, b]:
		m.param_mark_dirty()
	_check("move_to_other", [plus.call(logic, a), plus.call(logic, b)] == [N, 1000.0], [plus.call(logic, a), plus.call(logic, b)])
	_check("status_page", XStatusPage._resist_ops(b).any(func(o): return str(o[1]) == "每次主动治疗 +1000") and not XStatusPage._resist_ops(logic.actors[2]).any(func(o): return str(o[1]).begins_with("每次主动治疗")))
	var back: XState = kit.roundtrip()
	var old := XState.current
	XState.current = back
	var l2 := XBattleLogic.new()
	l2.setup(194, back, XBattleRandom.create("0000000000001034"))
	_check("save.recast", [plus.call(l2, l2.actors[0]), plus.call(l2, l2.actors[1])] == [N, 1000.0], [plus.call(l2, l2.actors[0]), plus.call(l2, l2.actors[1])])
	XState.current = old


func _run() -> void:
	var kit := Kit.new("xiyou_t1034_flat_heal")
	XMessageBox.auto = true
	s = _new_game()
	var book := _gear("armor", 1832)
	var single := XDB.rec("Skills", SINGLE)
	var group := XDB.rec("Skills", GROUP)

	_check("single.plus_n", _diff(book, single) == [N], _diff(book, single))
	_check("bare.zero", _diff({}, single) == [0.0], _diff({}, single))
	var g := _diff(book, group)
	_check("group.each_full", g == [N, N, N], g)
	var fo := _diff(book, single, Callable(), 1, 1123)  # 学了「生命之泉」后跟着再放的那次全体治疗，也算一次
	_check("follow.each_full", fo == [N, N, N], fo)
	for x in [["armor", 1832, 750], ["armor", 2675, 1250], ["armor", 3995, 1000], ["armor", 3996, 1000], ["armor", 3998, 1500], ["weapon", 1058, 750], ["weapon", 1118, 1750], ["weapon", 1681, 4500]]:
		var d := _diff(_gear(x[0], x[1]), single)
		_check("gear.%s.%d" % [x[0], x[1]], d == [float(x[2])], d)
		var nums: Array = XTianqiGearCard.build(_gear(x[0], x[1])).nums.map(func(m): return str(m.num) + str(m.name))
		_check("card.%s.%d" % [x[0], x[1]], nums.has("+%s每次主动治疗" % XTianqiGearCard.group_nums(str(x[2]))), nums)

	# 全部装备：实战读到的固定治疗值＝卡面写的（启封改写掉的，如三件「心澜」，两边都没有）
	var wearer: XActor = _arena({}).actors[0]
	var off := []
	var seen := 0
	for t in [["weapon", "Weapons"], ["armor", "Armors"]]:
		for r in XDB.table(t[1]):
			if not r is Dictionary or str(r.get("name", "")) == "" or not str(r.get("note", "")).contains("治疗"):
				continue
			var it := _gear(t[0], int(r.id))
			wearer.equips[0] = it
			wearer.param_mark_dirty()
			wearer.refresh_passive()
			var n := XDamage._sum_yep(wearer, "elementAmplifyN", 10, XDamage._yep_objects(wearer))
			var shown := 0.0
			for m in XTianqiGearCard.build(it).nums:
				if str(m.name) == "每次主动治疗":
					shown = float(str(m.num).replace(",", ""))
			seen += int(n > 0.0)
			if n != shown:
				off.append([t[0], int(r.id), r.name, n, shown])
	_check("card_equals_battle", seen > 40 and off.is_empty(), [seen, off])

	_ratio(single)
	_caster_side(single)
	_table()

	# 不加的
	var item := XDB.rec("Items", 392)
	_check("item.none", not _cast(book, item, true).is_empty() and _diff(book, item).max() == 0.0, [_cast(book, item, true), _diff(book, item)])
	for case in ["hot", "drain", "revive"]:
		var r := []
		for on in [true, false]:
			XTianqiCombat.FLAT_HEAL = on
			var logic := _arena(book)
			var a: XActor = logic.actors[0]
			var b: XActor = logic.actors[1]
			if case == "hot":
				a.equips[a.equip_slots().find(2)].traits = (a.equips[a.equip_slots().find(2)].traits as Array) + [{"code": 22, "dataId": 7, "value": 0.1}]
				a.param_mark_dirty()
				logic._regenerate(a, [])
				r.append(a.hp)
			elif case == "drain":
				logic._action_resources = logic._new_lifecycle_resources()
				logic.execute_hp_damage(a, logic.enemies[0], 1000.0, true)
				r.append(a.hp)
			else:
				b.hp = 0
				b.add_state(1)
				var rv: Dictionary = XDB.table("Items").filter(func(i): return i is Dictionary and int(i.get("scope", 0)) == 9 and i.effects.any(func(e): return int(e.code) == 11))[0]
				logic.act(a, rv, b)
				r.append(b.hp)
		XTianqiCombat.FLAT_HEAL = true
		_check("none.%s" % case, r[0] == r[1] and r[0] > 1.0, r)
	var foe := _arena(book)
	_check("enemy.none", XTianqiCombat.flat_heal(single, foe.enemies[0], s) == 0.0)

	# 估治疗量（自动战斗）和正式结算同一个数
	var ai := []
	for on in [true, false]:
		XTianqiCombat.FLAT_HEAL = on
		var logic := _arena(book)
		var brain := XSmartAI.new(logic, logic.actors[0])
		ai.append(brain.healing_amount(logic.actors[1], single, false, false))
	XTianqiCombat.FLAT_HEAL = true
	_check("ai.plus_n", ai[0] - ai[1] == N, ai)

	# 中间夹普攻、连放两次：每次都是一份；满血时溢出照记
	var l2 := _arena(book)
	var seq := []
	for sk in [single, XDB.rec("Skills", 1), single]:
		XTianqiCombat.FLAT_HEAL = true
		if int(sk.id) == 1:
			l2.act(l2.actors[0], sk, l2.enemies[0])
			continue
		var on_v := float(XDamage.calculate(sk, l2.actors[0], l2.actors[1], {"variance": false, "vars": l2.vars(), "tianqi_logic": l2}).value)
		XTianqiCombat.FLAT_HEAL = false
		seq.append(float(XDamage.calculate(sk, l2.actors[0], l2.actors[1], {"variance": false, "vars": l2.vars(), "tianqi_logic": l2}).value) - on_v)
	XTianqiCombat.FLAT_HEAL = true
	_check("repeat.each", seq == [N, N], seq)
	_swap_and_save(kit, single)

	# 西游档：同一人同一件，开关都一样，也不读
	var west := XState.new_game(3, HEALER, [2, 13])
	XState.current = west
	s = west
	_check("west.same", _diff(_gear("weapon", 1118), single) == [0.0], _diff(_gear("weapon", 1118), single))
	var arena := _arena(_gear("weapon", 1118))
	var bad := []
	var n := 0
	for r in XDB.table("Skills") + XDB.table("Items"):  # 全部治疗招：开关两边逐位相同
		if not r is Dictionary or not r.get("damage") is Dictionary or int(r.damage.type) != 3:
			continue
		n += 1
		var v := []
		for on in [true, false]:
			XTianqiCombat.FLAT_HEAL = on
			v.append(XDamage.calculate(r, arena.actors[0], arena.actors[1], {"variance": false, "vars": arena.vars(), "tianqi_logic": arena, "rawValue": -1234.5}).value)
		if v[0] != v[1]:
			bad.append(int(r.id))
	XTianqiCombat.FLAT_HEAL = true
	_check("west.all_heals", n > 100 and bad.is_empty(), [n, bad])
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t1034_flat_heal", "passed": passed, "total": checks}))
	get_tree().quit.call_deferred(0 if passed == checks else 1)
