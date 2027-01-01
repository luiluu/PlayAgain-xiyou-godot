extends RefCounted
## 【cc·T1017】量数台子开战前站到真实的那张图、那一层，开战后逐项自检。所有台子共用这一份，不各写各的。
## 用法：建档时 RF.enter(s, 层, 进度, 图, {line, goods, squad})；logic.setup 前一行 RF.arm(s, 敌群)，之后 RF.guard(logic, s)，返回非空就不许出数。
## 该有的值（层、线、敌群、牌、货、队型）都从建档和开打时的请求来，开战后读到的只拿去比；不给线、货、队型的老调用方照建完档那一刻的存档记。
## 队型 squad：first 首次到这一层（进度＝这一层）｜grad 照 36 层上限建的毕业队回头打｜heart 过了这一层来打心魔（进度多一层）｜fixed 装备对照的固定队｜field 分栏里进度另定的场
## 以前台子开战时地图是 0，层号落到「变量 20 减 1」，普遍少一层；天平买的货只在买的那层的地图里生效，也从来没起作用。

const KEY := "real_floor"
const KEY_MAP := "real_floor_map"   # 建档时要站的图、模板买了哪些货：开战后拿它们比，中途被改掉、清掉都算错
const KEY_GOODS := "real_floor_goods"
const KEY_LINE := "real_floor_line"
const KEY_SQUAD := "real_floor_squad"
const KEY_GIVEN := "real_floor_given"   # 图是台子点名给的（深渊、七印、大厅闭关），不是这一层守层者那张
## 1～33 层守层者那场所在的地图，照大厅的门真送到的那张（12、13 层有两张图放着同一个守层者，门送到 65、64；real_floor_table.gd 跑门的事件核对）
const MAPS := {1: 5, 2: 3, 3: 6, 4: 7, 5: 10, 6: 13, 7: 61, 8: 12, 9: 15, 10: 17, 11: 20, 12: 65, 13: 64, 14: 30, 15: 32, 16: 33, 17: 45, 18: 46, 19: 47, 20: 116,
	21: 117, 22: 119, 23: 118, 24: 120, 25: 147, 26: 155, 27: 182, 28: 145, 29: 144, 30: 146, 31: 148, 32: 156, 33: 157}
const HALL := 4
const LINE_FLOOR := 6   # 从这一层起门要先选线、打完开场（XTianqiLine.door_blocked）


## 天平货算不算（协调 2026-12-31 定）：定怪的数（验场、elastic、量基准、T438、心魔）照真实生效；人和人比的重量台子写 false，一律不算，和旧数同口径
static var goods := true
## 装备对照拿守层者当中性靶：异化、弱抗免都是台子有意关掉的，只有它写 true
static var neutral := false
## 只给测试台：true＝自检不对只记进 last_errors、不停进程
static var soft := false
static var last_errors := []
## 对照用：命令行带 --legacy-stand ＝照 T1017 之前的站法（图 0 或 4、层落到变量 20 减 1），同一份代码跑两边看差多少。结果行写 legacy，汇总拒收
static var legacy := OS.get_cmdline_user_args().has("--legacy-stand")
static var _row := {}
static var _seen := []    # 上次交行之后开过的场里，站位跟最后一场不一样的
static var _ask := {}     # 这一场要的敌群、层、线（arm／expect 写，开完战就清）
static var _fresh := {}   # 牌组种子 → 33 层该发的牌


## 打第 f 层的怪、人是更后面的进度：进度不往回拨
static func stand(s: XState, f: int, map := 0) -> void:
	var prog := maxi(f, int(s.variable(20)))
	enter(s, f, prog, map, {"squad": "grad"} if not neutral and prog > f or str(s.flags.get(KEY_SQUAD, "")) == "grad" else {})


static func map_of(f: int) -> int:
	return int(MAPS[f]) if MAPS.has(f) else int(XTianqiSummit.data().get("floors", {}).get(str(f), {}).get("map", 0))


## 站到第 f 层，建档最后一步调（XState._become_current 之后）。progress＝变量 20，不给就是正在打这一层（＝f）；map 不给就用守层者那张
## req＝作业要的 {line, goods, squad}；同一份档再站一次时没写的沿用上一次的
static func enter(s: XState, f: int, progress := 0, map := 0, req := {}) -> void:
	if legacy:
		return
	s.map_id = map if map > 0 else map_of(f)
	s.set_variable(20, progress if progress > 0 else f)
	s.flags[KEY_MAP] = int(s.map_id)
	var line_was = s.flags.get(KEY_LINE)
	var goods_was = s.flags.get(KEY_GOODS)
	s.flags[KEY_GOODS] = []
	var prog_now := int(s.variable(20))
	s.flags[KEY_SQUAD] = str(req.get("squad", "fixed" if neutral else "heart" if map == HALL else "first" if prog_now == f else "field"))
	s.flags[KEY_GIVEN] = map > 0
	s.flags[KEY] = f   # 写在存档里，复制存档（to_dict／from_dict）也带着
	summit_enter(f if map == 0 else 0)
	if not s.flags.get("tianqi") is Dictionary:
		return
	if f >= 34 and XTianqi.line_of(s) == "":
		s.flags.tianqi["line"] = str(req.get("line", "war"))   # 真玩家走到 34 层以上一定选过线；没有线游戏不认这几层的入口
	s.flags[KEY_LINE] = str(req.get("line", line_was if line_was != null and line_was != "" else XTianqi.line_of(s)))
	if f >= LINE_FLOOR and XTianqiLine.current(s) != "":   # 6 层的门要打完本线开场才放人，真玩家到这儿一定打过
		var lp: Dictionary = XTianqiLine.progress(XTianqi.line_of(s), s)
		lp["stage"] = maxi(int(lp.get("stage", 0)), XTianqiLine.stage_done(XTianqi.line_of(s)))
	var sc = XTianqiMoney.money(s).get("scale")
	if sc is Dictionary:
		if goods:
			sc["floor"] = XTianqiMoney.scale_floor_now(s)   # 模板写了买货：就当在站的这一层买的
			s.flags[KEY_GOODS] = (req.get("goods", goods_was if goods_was != null else sc.get("goods", [])) as Array).duplicate()
		else:
			XTianqiMoney.money(s).erase("scale")


## 34～36 层借的图不看名字，只认 XTianqiSummit.enter 记下的层（T1016）。它是静态的，1～33 层也要写回 0。
## T1016 没合进来的底上没有这个函数：1～33 层照走，34～36 层由自检拦住，不出数
static func summit_enter(f: int) -> void:
	var sm: GDScript = load("res://modes/xiyou/core/tianqi_summit.gd")
	if sm.get_script_method_list().any(func(m): return str(m.name) == "enter"):
		sm.call("enter", f if f >= 34 else 0)


## setup 前一行调：开新档（XTianqi.start_new_game）会把在跑的层清零，建完 36 层的档又建过别的档就丢了，照存档里记的层再报一次
static func arm(s: XState, troop := 0) -> void:
	_row = {}
	_ask["troop"] = troop
	var f := int(s.flags.get(KEY, 0))
	load("res://tests/virtual_player/kit_need.gd").battle_start(s)
	if not legacy and f > 0:
		summit_enter(f if int(s.map_id) == map_of(f) else 0)
		if apostle(s) != "":   # 同 XTianqiLine.before_battle：10、20、30 层守层者变使徒
			XTianqiLine.alien_prepare(XTianqi.line_of(s), apostle(s), s)


## 打首领实战的台子在 arm 之前说一声这一场要打第几层、哪条线，跟档里的对不上就不出数
static func expect(f: int, line: String) -> void:
	_ask = {"f": f, "line": line}


## 这一场该是哪一层的牌：照存档的牌组种子从头发一遍，不看存档里已经发好的那份
static func dealt(s: XState, src: String, e, f: int, phase: int) -> Dictionary:
	var st := XTianqiElements.store(s)
	if st.is_empty():
		return {"weak": [], "resist": [], "immune": []}
	var sd := XTianqiRandom.elements_seed(s)
	if src in ["guardian", "alien"]:
		if not _fresh.has(sd):
			_fresh[sd] = XTianqiElements._generate_floor_deck(sd)
		return _fresh[sd].get(str(f), {"weak": [], "resist": [], "immune": []})
	var qiyin := str(e.horseman.get("rec", {}).get("_ref", "")) == "qiyin"
	var kept = [st.seed, st.fixed]
	st.seed = sd
	st.fixed = {}
	var d: Dictionary = XTianqiElements.fixed_deal(s, ("dungeon_boss:qiyin_%d" if qiyin else "dungeon_boss:%d") % int(e.enemy_id) if src == "dungeon_boss" else src, maxi(1, phase)).duplicate(true)
	st.seed = kept[0]
	st.fixed = kept[1]
	return d


## 这一层的守层者是不是本线使徒：是就返回预设名
static func apostle(s: XState) -> String:
	var f := int(s.flags.get(KEY, 0))
	var name := "apostle%d" % f
	var key := XTianqiLine.current(s)
	return name if not neutral and key != "" and int(s.map_id) == map_of(f) and not XTianqiLine.alien_preset(key, name).is_empty() else ""


## 复制出来的存档：图和进度照原档再写一遍
static func carry(src: XState, dst: XState) -> void:
	dst.map_id = src.map_id
	dst.set_variable(20, src.variable(20))


## 开战后实际读到的层和跟层走的规则
static func facts(logic, s: XState) -> Dictionary:
	var deck := []
	for e in logic.enemies:
		if not e.hidden:
			var p: Dictionary = XTianqiElements.enemy_profile(e, logic, s)
			deck.append([int(e.enemy_id), str(p.source), p.weak, p.resist, p.immune])
	return {"map": int(s.map_id), "floor": XTianqiSegAlien.floor_of(s), "rift": XRiftAlien.floor_of(s), "boss": XDungeon.boss_floor(s.map_id), "resist": XTianqiResist.current_floor(logic, s),
		"base": XTianqiResist.base_of(XTianqiResist.current_floor(logic, s)), "alien": XTianqiAlienGear.alien_units(logic).map(func(r): return [int(r.enemy.enemy_id), str(r.level)]),
		"deck": deck, "grow": XTianqiGrowth.floor_ok(s, logic), "goods": ["wine", "oil", "wheat"].filter(func(g): return XTianqiMoney.has_good(s, g))}


## 实际值和这一层该有的逐项比，返回不对的（空＝全对）。该有的只从要的层、线、敌群和数据表算；游戏开关关了、记录被清了，该有的不会跟着变没
static func check(logic, s: XState) -> Array:
	if not s.flags.has(KEY):
		return ["no_floor：建档没调 RF.enter"]
	var f := int(s.flags[KEY])
	var bad := []
	var r := facts(logic, s)
	var want := func(k: String, got, exp) -> void:
		if str(got) != str(exp):
			bad.append("%s=%s want %s" % [k, got, exp])
	want.call("map", r.map, int(s.flags.get(KEY_MAP, 0)))
	if int(_ask.get("troop", 0)) > 0:
		want.call("troop", int(logic.troop_id), int(_ask.troop))
	if _ask.has("f"):
		want.call("ask_floor", f, int(_ask.f))
		want.call("ask_line", str(s.flags.get(KEY_LINE, "没写")), str(_ask.line))
	if s.flags.get("tianqi") is Dictionary:
		want.call("line", XTianqi.line_of(s), str(s.flags.get(KEY_LINE, "没写")))
	if int(r.map) != HALL and int(s.flags.get(KEY_MAP, 0)) <= 0:
		bad.append("map=0")
	var pf := place(logic, s, f)
	want.call("floor", r.floor, pf)
	want.call("boss", r.boss, pf)
	want.call("rift", r.rift, clampi(pf, 1, int(XRiftAlien.data().get("floor_max", 30))))
	var dragon: bool = logic.enemies.any(func(e): return str(e.horseman.get("rec", {}).get("_ref", "")) == "dragon")   # 小猫试炼的龙一律按 36 层
	want.call("resist", r.resist, 36 if dragon else f)
	want.call("base", r.base, float(XTianqiResist.data().base[str(36 if dragon else f)]))
	want.call("grow", r.grow, _grow_want(s, pf, logic))
	if not goods:
		want.call("goods", r.goods, [])
	else:
		var shop := XDungeon.map_floor(int(s.map_id))   # 货只在买的那层图里管用：守层者那张图要认得是这一层；点名的图（七印借 7 层的图）认得是哪层都行，认不出的买不了
		want.call("goods", r.goods, ["wine", "oil", "wheat"].filter(func(g): return (s.flags.get(KEY_GOODS, []) as Array).has(g)) if shop == f or shop > 0 and bool(s.flags.get(KEY_GIVEN, false)) else [])
	bad.append_array(_alien_bad(logic, s, pf))
	bad.append_array(_deck_bad(logic, s, f))
	for e in logic.enemies:
		if e.hidden or neutral:   # 装备对照把弱抗免清空了，不比牌
			continue
		var p: Dictionary = XTianqiElements.enemy_profile(e, logic, s)
		var d := dealt(s, str(p.source), e, f, int(p.phase))
		if str(p.source) in ["guardian", "hongjun", "yingzi", "knight", "dungeon_boss"]:
			want.call("deck%d" % e.enemy_id, [p.weak, p.resist, p.immune], [d.weak, d.resist, d.immune])
		elif str(p.source) == "alien":
			want.call("immune%d" % e.enemy_id, p.immune, d.immune)
			if not (p.weak as Array).is_empty() or not (p.resist as Array).is_empty():   # 异化的守层者留不留弱抗由游戏定（T1016 在改），留了就得是这一层的牌
				want.call("deck%d" % e.enemy_id, [p.weak, p.resist], [d.weak, d.resist])
	return bad


## 这个敌群按层该发哪一种牌（空＝不是守层那场，只看首领有没有牌）
static func deck_kind(troop: int, s: XState, f: int) -> String:
	if int(XGuardianRework.TROOPS.get(f, 0)) == troop:
		return "guardian"
	if f == 34 and troop == int(XTianqiSummit.data().hongjun.troop):
		return "hongjun"
	if f >= 35 and troop == int(XTianqiLine.data(XTianqi.line_of(s)).get("shell_troop", -1)):
		return "yingzi" if f == 35 else "knight"
	return ""


## 该有牌的有没有、是不是 2 弱 2 抗 1 免且互不重复（34 层鸿钧照 T1016 定稿）。守层者低层本来就少几项，只要求和这一层的牌一样（下面比）
static func _deck_bad(logic, s: XState, f: int) -> Array:
	if neutral:
		return []
	var bad := []
	var kind := deck_kind(int(_ask.troop) if int(_ask.get("troop", 0)) > 0 else int(logic.troop_id), s, f)
	var seen := []
	for e in logic.enemies:
		if e.hidden:
			continue
		var p: Dictionary = XTianqiElements.enemy_profile(e, logic, s)
		var src := str(p.source)
		seen.append(src)
		if src == "" and (XEnemy.boss_id(e.enemy_id) or XGuardianRework.floor_of(e.enemy_id) > 0 and e.horseman.is_empty()):
			bad.append("deck%d=none want boss" % e.enemy_id)
		if src in ["hongjun", "yingzi", "knight", "dungeon_boss"]:
			var all: Array = p.weak + p.resist + p.immune
			if [p.weak.size(), p.resist.size(), p.immune.size()] != [2, 2, 1] or all.any(func(x): return all.count(x) > 1 or not XTianqiElements.BASE_ELEMENTS.has(int(x))):
				bad.append("deck%d=%s want 2/2/1" % [e.enemy_id, [p.weak, p.resist, p.immune]])
		elif src == "guardian" and (p.weak as Array).is_empty():
			bad.append("deck%d=empty want guardian" % e.enemy_id)
	if kind != "" and not seen.has(kind):
		bad.append("deck=%s want %s" % [seen, kind])
	return bad


## 借别的层的图打的场（七印、角色挑战、按敌群写死层的副本协会主席）：抗性按这一场的层，异化、成长游戏里还是按图写的层（XTianqiEnemyLine.fight_begin 只管固定层表里的图）
static func place(logic, s: XState, f: int) -> int:
	var own := XDungeon.map_floor(int(s.map_id))
	var src := str(XTianqiEnemyLine.floor_info(logic, s).src)
	return own if own > 0 and src in ["seal", "level", "troop"] and XTianqiEnemyLine.fixed_floor(int(s.map_id)) <= 0 else f


static func _grow_want(s: XState, f: int, logic) -> bool:
	if f >= 34 or not XTianqiQiyinRule.fight(logic).is_empty():
		return true
	return (0 if int(s.map_id) == HALL else f) >= mini(int(s.variable(20)) - 1, 33) - 5   # 进度封顶 33 层； 修行进度往下 5 层内才涨；心魔在大厅打，大厅没有层号，通过 6 层以后都不涨


static func _alien_bad(logic, s: XState, f: int) -> Array:
	var A := XTianqiSegAlien
	var got: Array = XTianqiAlienGear.alien_units(logic)
	if XTianqiHorsemen.active(logic) or f <= 5 or neutral or XTianqiLine.current(s) == "":
		return [] if got.is_empty() else ["alien=%d want none" % got.size()]
	if apostle(s) != "" and int(logic.troop_id) == int(XTianqiLine.alien_preset(XTianqi.line_of(s), apostle(s)).troop):
		var set_by := XTianqiEnemyLine.LINE_ALIEN.values().filter(func(m): return logic.has_meta(m)).map(func(m): return str(logic.get_meta(m).get("preset", "")))
		return [] if set_by.has(apostle(s)) and not got.is_empty() else ["alien=%s want %s" % [set_by, apostle(s)]]
	for ln in XTianqiEnemyLine.LINE_ALIEN.values():
		if logic.has_meta(ln) and str(logic.get_meta(ln).get("preset", "")) != "":
			return []   # 骑士线剧情战自带的异化，不按层
	var diff := str(s.flags.tianqi.get("difficulty", ""))
	var bad := []
	var must := false
	for e in logic.enemies:
		var cls := A.class_of(e)
		if not e.hidden and cls != "" and float(A.rule(cls, f, diff).get("rate", 0)) >= 100.0 and not A.kinds_for(XTianqiLine.current(s), f, cls).is_empty():
			must = true
	if must and got.is_empty():
		bad.append("alien=none want one")
	for u in got:
		var ru: Dictionary = A.rule(A.class_of(u.enemy), f, diff)
		if not [str(ru.get("tier", "")), str(ru.get("up", ""))].has(str(u.level)) or str(u.level) == "":
			bad.append("alien%d=%s want %s|%s" % [int(u.enemy.enemy_id), u.level, ru.get("tier", ""), ru.get("up", "")])
	return bad


## 每场 logic.setup 之后调一次。不对就打印原因、当场停掉进程（退出码非 0）：后面一条数都不会出
static func guard(logic, s: XState) -> void:
	if legacy:
		_row = {"legacy": true}
		return
	last_errors = check(logic, s) + level_bad(s)
	_ask = {}
	var r := facts(logic, s)
	_row = {"f": int(s.flags.get(KEY, 0)), "line": str(s.flags.get(KEY_LINE, "")), "troop": int(logic.troop_id), "who": s.battle_members().map(func(a): return int(a.actor_id)), "place": r.floor, "map": r.map, "given": bool(s.flags.get(KEY_GIVEN, false)), "resist": r.resist, "alien": r.alien, "grow": r.grow, "goods": ("on" if not r.goods.is_empty() else "none") if goods else "off",
		"lead": load("res://tests/virtual_player/kit_need.gd").lead_of(s), "supply": "free" if load("res://tests/virtual_player/kit_need.gd").supply else "none"}
	_row.merge(levels(s))
	var h := _row.duplicate(true)
	if not _seen.any(func(x): return x.hash() == h.hash()):
		_seen.append(h)
	if last_errors.is_empty() or soft:
		return
	printerr("REAL_FLOOR_ERROR 要的层=%s 敌群=%d %s 实际=%s" % [s.flags.get(KEY, "没写"), int(logic.troop_id), " | ".join(last_errors), JSON.stringify(r)])
	OS.kill(OS.get_process_id())


## 队型允许的上限照哪一层算：毕业队照 36 层建，别的照自己的进度
static func cap_floor(s: XState) -> int:
	return 36 if str(s.flags.get(KEY_SQUAD, "")) == "grad" else int(s.variable(20))


## 等级、身上装备最高的需求等级、进度、队型，和这种队型允许的上限（lv_cap、gear_cap）
static func levels(s: XState) -> Dictionary:
	var lv := 0
	var gear := 0
	for a in s.battle_members():
		lv = maxi(lv, int(a.level))
		for it in a.equips:
			if it is Dictionary and not it.is_empty() and not int(it.get("etypeId", 0)) in [13, 16, 17]:
				gear = maxi(gear, int(str(it.get("meta", {}).get("req_level", "0")).strip_edges()))
	var LB: GDScript = load("res://tests/virtual_player/ladder_build.gd")
	return {"lv": lv, "gear_lv": gear, "prog": int(s.variable(20)), "squad": str(s.flags.get(KEY_SQUAD, "没写")), "lv_cap": int(LB.cap_level(cap_floor(s))), "gear_cap": int(LB.gear_level(cap_floor(s)))}


## 进度要合队型，等级、装备不许超过这种队型的上限。装备对照（neutral）不看：它的人是固定的
static func level_bad(s: XState) -> Array:
	if neutral or not s.flags.get("tianqi") is Dictionary:
		return []
	var x := levels(s)
	var f := int(s.flags.get(KEY, 0))
	var bad := []
	if not {"first": x.prog == f, "grad": x.prog >= f, "heart": x.prog == f + 1, "field": true}.get(x.squad, false):
		bad.append("squad=%s prog=%d floor=%d" % [x.squad, x.prog, f])
	if x.lv > x.lv_cap:
		bad.append("lv=%d want<=%d" % [x.lv, x.lv_cap])
	if x.gear_lv > x.gear_cap:
		bad.append("gear_lv=%d want<=%d" % [x.gear_lv, x.gear_cap])
	return bad


## 木桩战用它开：站的还是真实那层（抗性基准、货、成长照走），但木桩不当成「这层的小怪」——不然会套上本层守层者的固定减伤和血量（XGuardianRework._world），一下只掉 1 点血
static func open_dummy(logic, troop: int, s: XState, rng) -> void:
	arm(s, troop)
	XGuardianRework.WORLD = false
	logic.setup(troop, s, rng)
	XGuardianRework.WORLD = true
	guard(logic, s)


## 写进结果行的一栏：最近一场实际站的层、图、抗性层、异化、成长、货（on 生效／none 这里买不了或模板没写／off 本台不算）、
## 领袖技（on 第一位带全队的领袖技／none 第一位没有领袖技／off 单人台不算）
## 一行里打了几场（戴和不戴、一敌和三敌）的，跟最后一场不一样的另放 stands，收表那边逐个核
static func row() -> Dictionary:
	var out := {"stand": _row.duplicate(true)}
	var rest := _seen.filter(func(x): return x.hash() != _row.hash())
	_seen = []
	if not rest.is_empty():
		out["stands"] = rest
	return out
