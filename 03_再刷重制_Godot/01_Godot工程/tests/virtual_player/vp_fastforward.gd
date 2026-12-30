extends RefCounted
## 虚拟玩家快进（T238，Kyo 11-19 D225 丙A「他不用真的去一把把刷」）：挂机练级、刷副本首领不开战斗画面，按游戏自己的结算函数直接发奖。
## 只在测试侧，游戏本体不改。
##
## - 一场战斗的结算（settle）：照这场的敌群建 XBattleLogic（同正式战斗的 setup），不打，直接调 rewards() → grant() → end_battle(0)。
##   经验、金钱、掉落（含天启篇通用掉落、挂机屏蔽掉落）、法宝经验、真气／烙印、阅历和号卷的金钱修正都走这一套，跟带画面打赢一场发的一样；
##   不一样的只有：敌人倒下的顺序和本场掷的随机数（掉落按游戏自己的随机流掷，不是复制实打那一场的结果）、我方不掉血、不耗道具。
## - 胜负闸（sample）：结算之前先用无画面的战斗逻辑把这一敌群真打一场（自动战斗，40 回合，打在存档的复制品上、不动真存档）。
##   打不赢就不结算——跟实打一样「这层刷不动」。同一队伍强度对同一敌群只量一次（缓存键：敌群、出战的人和等级、装备件数）。
## - 挂机练级（grind）：照这张楼层图的遇敌表按权重抽敌群，挂机开着结算（挂机屏蔽掉落照游戏的设定），一场一场发。
## - 副本首领（dungeon）：用游戏自己的事件解释器（MVInterpreter，宿主是测试替身）真跑副本入口那一页（扣符文、选档、进门变量）、
##   首领那一页（开战 → 本模块的 settle 判胜 → 档位开关、肝帝积分、CE1439 抽奖券与熟练度、神秘珠、种族补给）、
##   领奖那一页（宝箱 CE849～851 等、按变量 94 的档、传回楼层、重置副本）。和实打差的只有路上的小怪（不打、不发它们的掉落）。

const VPLogic := preload("res://tests/virtual_player/vp_battle_logic.gd")
const EventCompare := preload("res://tests/xiyou_event_compare.gd")
const TIER_SWITCHES := [1561, 1676]   # 26～29 层的副本用 1661～1676（T272 补：原来只到 1660，26 层起找不到首领）
const SAMPLE_TURNS := 40
const BAG_SOFT := 300

var bot: Node                      # 虚拟玩家（拿它的随机数、日志、往树上挂替身）
var rng: RandomNumberGenerator
var sample_cache := {}             # 缓存键 → 量出来赢没赢
var sample_detail := {}            # 缓存键 → 那一场的明细
var sample_skills := {}            # 缓存键 → {actor_id: [本场真实释放的技能号…]}（快进结算同步累计技能熟练度，不凭空升级）
var last_sample := {}              # 最近一次样本：{troop, won, turns, dealt_pct, peak_pct, turn_peak_pct, dead, cached}
var early_outs := 0                # 样本提前判负的场数
var sold := 0                      # 自动出售卖掉的装备件数
var samples := 0                   # 量了几场（实际无画面真打）
var sample_real_runs := 0          # 实际无画面真打的样本场数（与 sample_cache_hits 分开记，T995 P1-2）
var sample_cache_hits := 0         # 命中试打缓存的次数
var sample_losses := 0
static var _abyss_doors_cache := {}  # 深渊图号 → [{from_map, event_id, cond, has_switch}]（仅测侧缓存一次，T995 P3-2）
var settled := 0                   # 快进结算了几场（练级＋副本首领）
var grind_battles := 0
var dungeon_runs := 0
var dungeon_kings := 0             # 其中选到「王者难度」的几次
var forced_resets := 0             # 重置不认、手动清变量后再挑战的次数（T272）
var mobs := 0                      # 为了让首领页出来先清掉的挡路小怪事件（照快进结算）
var log_lines: Array = []
var msec := 0                      # 快进一共花了多少毫秒（墙钟）
var prof := {}                     # 分项计时：项 → [毫秒, 次数]（T238 第三棒：先量后改）


func _tick(k: String, t0: int) -> int:
	var now := Time.get_ticks_usec()
	var row: Array = prof.get(k, [0, 0])
	row[0] += now - t0
	row[1] += 1
	prof[k] = row
	return now


## 分项计时一行一项：项 合计秒 次数 每次毫秒，按合计从大到小
func prof_lines() -> Array:
	var keys := prof.keys()
	keys.sort_custom(func(a, b): return int(prof[a][0]) > int(prof[b][0]))
	var out := []
	for k in keys:
		out.append("%s %.1f 秒 %d 次 每次 %.1f 毫秒" % [k, prof[k][0] / 1e6, prof[k][1], prof[k][0] / 1e3 / maxf(1, prof[k][1])])
	return out


func _init(owner: Node, r: RandomNumberGenerator) -> void:
	bot = owner
	rng = r


func _note(msg: String) -> void:
	log_lines.append(msg)
	if bot != null and bot.has_method("_log"):
		bot._log("快进：" + msg)


# ---------------------------------------------------------------- 结算一场

## 一场按打赢结算（同 XBattleScene._victory 的 rewards → grant → end_battle(0)）。返回 {exp, gold, drops}
func settle(st: XState, troop: int) -> Dictionary:
	var t := Time.get_ticks_usec()
	var logic := XBattleLogic.new()
	logic.setup(troop, st)
	t = _tick("结算.setup", t)
	# T995：按该敌群真实样本战里各角色实际放出的技能，走正式 XSkillMastery.record + all_actions_end 累计技能升级次数
	var skey := _sample_key(st, troop)
	var used_map: Dictionary = sample_skills.get(skey, {})
	if not used_map.is_empty():
		for a in logic.actors:
			if not (a is XActor):
				continue
			for sid in used_map.get(int(a.actor_id), []):
				var sk := XDB.rec("Skills", int(sid))
				if not sk.is_empty():
					XSkillMastery.record(a, sk)
					XSkillMastery.all_actions_end(a)
	var r := logic.rewards()
	t = _tick("结算.rewards", t)
	logic.grant(r)
	t = _tick("结算.grant", t)
	logic.end_battle(0)
	t = _tick("结算.end_battle", t)
	XHangUp.after_battle(st)
	t = _tick("结算.挂机after_battle", t)
	settled += 1
	return {"exp": int(r.exp), "gold": int(r.gold), "drops": (r.drops as Array).size()}


## 胜负闸：在存档的复制品上用无画面战斗逻辑把这一敌群自动打一场，赢了返回 true
func sample(st: XState, troop: int) -> bool:
	var key := _sample_key(st, troop)
	if sample_cache.has(key):
		sample_cache_hits += 1
		var prev: Dictionary = sample_detail.get(key, {}).duplicate(true)
		prev["cached"] = true
		last_sample = prev
		_note("样本(读缓存) 敌群 %d：%s（%d 回合，回合末净打掉 %d%%，累计最多 %d%%，单回合最多 %d%%，我方倒 %d）" % [
			troop, "赢" if bool(sample_cache[key]) else "没打赢", int(last_sample.get("turns", 0)),
			int(last_sample.get("dealt_pct", 0)), int(last_sample.get("peak_pct", 0)),
			int(last_sample.get("turn_peak_pct", 0)), int(last_sample.get("dead", 0))])
		return bool(sample_cache[key])
	var t := Time.get_ticks_usec()
	var copy := XState.from_dict(st.to_dict())
	t = _tick("样本.复制存档", t)
	XState._become_current(copy)
	for a in copy.members():
		a.recover_all()
	var won := false
	var peak := 0.0                    # 多回合累计最多打掉的比例（回血前量，T995 P2-2 明确为累计值）
	var turn_peak := 0.0               # 单回合净打掉的最大比例（本回合开始到回血前，真正单回合值）
	var used_skills := {}              # actor_id → [本场真实释放的技能号…]
	var logic: XBattleLogic = VPLogic.new()   # T328：虚拟玩家的出手层（有人倒下先复活，VPLogic.REVIVE 关掉＝原自动战斗）
	logic.setup(troop, copy)
	logic.auto = true
	_drain(logic, logic.troop_events())
	for r in SAMPLE_TURNS:
		var dealt_before := _dealt(logic)
		logic.start_turn()
		logic.take_turn_start_logs()
		var count := 0
		var first := true
		while count < 120:
			var u := logic.next_subject()
			_drain(logic, logic.troop_events(u if first else null))
			first = false
			if u == null or logic.is_over():
				break
			count += 1
			var cmd := logic.decide(u)
			if u is XActor and cmd[0] is Dictionary and cmd[0].has("stypeId"):
				var sid := int(cmd[0].get("id", 0))
				if sid > 0:
					if not used_skills.has(int(u.actor_id)):
						used_skills[int(u.actor_id)] = []
					(used_skills[int(u.actor_id)] as Array).append(sid)
			logic.act(u, cmd[0], cmd[1])
			if logic.is_over():
				break
		var dealt_now := _dealt(logic)
		peak = maxf(peak, dealt_now)
		turn_peak = maxf(turn_peak, maxf(0.0, dealt_now - dealt_before))
		if logic.is_over():
			break
		logic.end_turn()
		_drain(logic, logic.troop_events(null, true))
		if logic.is_over():
			break
		# 提前收场：打满 5 回合起，照已打掉的比例推，40 回合内打不完就判没打赢（高层一场无画面 40 回合要一两分钟，输的样本多半一眼看得出）
		if r >= 4 and _dealt(logic) * float(SAMPLE_TURNS) / float(r + 1) < 0.9:
			early_outs += 1
			break
	won = logic.is_won() and not logic.is_lost()
	t = _tick("样本.打", t)
	var hp0 := 0.0
	var left := 0.0
	for e in logic.enemies:
		hp0 += float(e.mhp)
		left += maxf(0.0, float(e.hp))
	last_sample = {"troop": troop, "won": won, "turns": int(logic.turn),
		"dealt_pct": int(100.0 * (1.0 - left / maxf(1.0, hp0))),
		"dead": logic.actors.filter(func(a): return a.is_dead()).size(),
		"peak_pct": int(100.0 * peak),
		"turn_peak_pct": int(100.0 * turn_peak),
		"regen": snappedf(float(logic.enemies[0].xparam(7)) if not logic.enemies.is_empty() else 0.0, 0.01),
		"cached": false}
	logic.end_battle(0 if won else 2)
	XState._become_current(st)
	samples += 1
	sample_real_runs += 1
	if not won:
		sample_losses += 1
	sample_cache[key] = won
	sample_detail[key] = last_sample.duplicate(true)
	if won:
		sample_skills[key] = used_skills
	_note("样本(真打) 敌群 %d：%s（%d 回合，回合末净打掉 %d%%，累计最多 %d%%，单回合最多 %d%%，我方倒 %d）" % [
		troop, "赢" if won else "没打赢", int(last_sample.turns), int(last_sample.dealt_pct),
		int(last_sample.peak_pct), int(last_sample.turn_peak_pct), int(last_sample.dead)])
	return won


static func _dealt(logic: XBattleLogic) -> float:
	var hp0 := 0.0
	var left := 0.0
	for e in logic.enemies:
		if e.hidden:
			continue
		hp0 += float(e.mhp)
		left += maxf(0.0, float(e.hp))
	return 1.0 - left / maxf(1.0, hp0)


func _sample_key(st: XState, troop: int) -> String:
	# T995 P1-2：缓存键反映真实强弱（装备实例与强化/符文/宝珠/浸染、核心能力值、技能等级、养成进度），任一变化即重打
	var train_sum := 0
	if XTianqiMoney.training_on(st):
		for p in 8:
			train_sum += XTianqiMoney.training_level(st, p)
	var parts := [str(troop), str(int(st.variable(20))), "tr:%d" % train_sum]
	var squad := st.battle_members()
	var helper: XActor = st.helper()
	if helper != null:
		squad.append(helper)
	for a in squad:
		var eq_sig := []
		for eq in a.equips:
			if eq is Dictionary and not eq.is_empty():
				var orb_ids := []
				var os_cnt := XOrbs.slots(eq).size()
				for si in os_cnt:
					var gem: Dictionary = XOrbs.gem_in_slot(eq, si)
					orb_ids.append(str(int(gem.get("id", 0))) if not gem.is_empty() else "0")
				var jr: Dictionary = XTianqiJinran.state_of(eq) if XTianqiJinran.on(st) else {}
				eq_sig.append("%s:%d:%d:%s:%d" % [
					str(eq.get("instanceId", eq.get("baseId", ""))),
					(eq.get("upgrades", []) as Array).size(),
					(eq.get("runewords", []) as Array).size(),
					"+".join(orb_ids),
					int(jr.get("tier", 0)) * 100 + int(jr.get("level", 0)),
				])
			else:
				eq_sig.append("-")
		var sk_sum := 0
		for v in a.mastery_levels.values():
			sk_sum += int(v)
		for v in a.mastery_group.values():
			if v is Array and not v.is_empty():
				sk_sum += int(v[0])
		var zq: Dictionary = a.zhenqi if a.zhenqi is Dictionary else {}
		var df_keys := []
		if zq.get("daofa") is Dictionary:
			var dfd: Dictionary = zq.daofa
			for dk in dfd.keys():
				if int(dfd[dk]) != 0:
					df_keys.append(str(dk))
			df_keys.sort()
		var sp_keys := []
		if zq.get("spec") is Dictionary:
			var spd: Dictionary = zq.spec
			for sk in spd.keys():
				sp_keys.append("%s=%d" % [str(sk), int(spd[sk])])
			sp_keys.sort()
		var bb_keys := []
		if zq.get(XTianqiBrandRealm.KEY) is Dictionary:
			var bbd: Dictionary = zq[XTianqiBrandRealm.KEY]
			for bk in bbd.keys():
				bb_keys.append("%s=%s" % [str(bk), str(bbd[bk])])
			bb_keys.sort()
		parts.append("%d:%d:%d:%d:%d:%d:%d:%d:%d:%d:%d:%s:%s:%s:%d:%d:%d:[%s]" % [
			a.actor_id, a.level,
			int(a.mhp), int(a.atk), int(a.mat), int(a.def), int(a.mdf), int(a.agi),
			sk_sum,
			int(zq.get("realm", 0)), int(zq.get("brand_realm", 0)),
			"+".join(df_keys), "+".join(sp_keys), "+".join(bb_keys),
			int(zq.get(XTianqiRunewords.ZHENQI_SLOT_KEY, -1)),
			XTianqiSecrets.used_slots(a, st),
			XTianqiTrumpet.learned(a).size(),
			"|".join(eq_sig),
		])
	return ",".join(parts)


static func _drain(logic: XBattleLogic, logs: Array) -> void:
	var guard := 0
	while logic.is_event_waiting() and guard < 50:
		guard += 1
		var last: Dictionary = logs[-1] if not logs.is_empty() and logs[-1] is Dictionary else {}
		logs = logic.resume_event(int(last.get("token", 0)), 0)


# ---------------------------------------------------------------- 挂机练级

## 这张图的遇敌表（[{troopId, weight}]）
static func encounters(map_id: int) -> Array:
	var out := []
	for e in XDB.map(map_id).get("encounterList", []):
		if e is Dictionary and int(e.get("troopId", 0)) > 0 and int(e.get("weight", 0)) > 0:
			out.append({"troop": int(e.troopId), "weight": int(e.weight)})
	return out


func _pick(list: Array) -> int:
	var total := 0
	for e in list:
		total += int(e.weight)
	var r := rng.randi_range(1, maxi(1, total))
	for e in list:
		r -= int(e.weight)
		if r <= 0:
			return int(e.troop)
	return int(list[-1].troop)


## 挂机练级快进：最多 n 场；until_cap＝出战的人都到等级上限就停。返回 {battles, stop, exp, gold, drops}
func grind(st: XState, map_id: int, n: int, until_cap: bool) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var list := encounters(map_id)
	var out := {"battles": 0, "stop": "", "exp": 0, "gold": 0, "drops": 0}
	if list.is_empty():
		out.stop = "地图 %d 没有遇敌" % map_id
		return out
	# 挂机开着结算：挂机屏蔽掉落、挂机里的规则照游戏（结算完还原）
	var was := [st.hang_up_active, st.hang_up_origin]
	st.hang_up_active = true
	if st.hang_up_origin.x < 0:
		st.hang_up_origin = Vector2i(st.x, st.y)
	for i in n:
		if until_cap and st.battle_members().all(func(a): return a.level >= a.max_level()):
			out.stop = "出战的人都到等级上限"
			break
		var troop := _pick(list)
		if not sample(st, troop):
			out.stop = "敌群 %d 样本没打赢" % troop
			break
		var r := settle(st, troop)
		var t := Time.get_ticks_usec()
		if i % 10 == 9:
			autosell_setup(st)            # 背包涨过 BAG_SOFT 就把同档也开上
			t = _tick("练级.autosell_setup", t)
		sold += maxi(0, XHangUpAuto.after_battle_sell(st))   # 同挂机打完一场：按挂机设置里开着的品质自动卖（map_scene 战后那一步）
		t = _tick("练级.after_battle_sell", t)
		out.battles += 1
		out.exp += int(r.exp)
		out.gold += int(r.gold)
		out.drops += int(r.drops)
	st.hang_up_active = was[0]
	st.hang_up_origin = was[1]
	grind_battles += int(out.battles)
	msec += Time.get_ticks_msec() - t0
	_note("挂机练级 %d 场（%s）经验 %d 金钱 %d 掉落 %d 件" % [out.battles, out.stop if out.stop != "" else "练满", out.exp, out.gold, out.drops])
	return out


# ---------------------------------------------------------------- 副本首领

## 测试替身宿主：选项按关键词选（要重置先「重置副本」，再「挑战副本」，选档选最高的），战斗交给快进结算
class FFHost:
	extends EventCompare.EventHost
	var ff = null
	var st: XState = null
	var want := "挑战副本"
	var tier_cap := 3
	var picked_tier := -1
	var battles: Array = []
	var toasts: Array = []

	func show_message(msg: Dictionary) -> int:
		if not msg.has("choices"):
			return super.show_message(msg)
		var ch: Array = msg.choices
		var tiers := []
		for i in ch.size():
			if str(ch[i]).ends_with("难度"):
				tiers.append(i)
		var pick := -1
		if not tiers.is_empty():
			pick = tiers[mini(tiers.size() - 1, tier_cap)]
			picked_tier = tiers.find(pick)
			if str(ch[pick]).begins_with("王者"):
				picked_tier = 3
		else:
			for w in [want, "领取", "确定", "是"]:
				for i in ch.size():
					if pick < 0 and str(ch[i]).contains(w):
						pick = i
		if pick < 0:
			pick = int(msg.get("default", 0)) if int(msg.get("default", -1)) >= 0 else 0
		trace.append({"t": "msg", "choices": ch, "pick": pick})
		return pick

	func toast(text: String) -> void:
		toasts.append(text)

	func start_battle(troop_id: int, _can_escape: bool, _can_lose: bool) -> int:
		battles.append(troop_id)
		ff.settle(st, troop_id)
		return 0


## 地图上某个事件的当前页（照 MVEvent._find_page，不建节点）
static func page_index_of(map_id: int, ev: Dictionary) -> int:
	var e := MVEvent.new()
	e.map_id = map_id
	e.event_id = int(ev.id)
	e.data = ev
	var i := e._find_page()
	e.free()
	return i


static func page_of(map_id: int, ev: Dictionary) -> Dictionary:
	var i := page_index_of(map_id, ev)
	return ev.pages[i] if i >= 0 else {}


## 入口页里「重置副本」那一支要做的收拾（T298）：返回 {vars: {变量号: 值}, switches: {开关号: 开着吗}}。
## 只收「设为固定值」的变量（122，操作 0＝设置、操作数＝常量）和开关（121，参数 2：0 开、1 关），不碰 5／6／21／450（这几个由调用处另管）。
static func reset_effects(list: Array) -> Dictionary:
	var out := {"vars": {}, "switches": {}}
	var on := false
	for c in list:
		var code := int(c.code)
		if code == 402:
			on = str(c.parameters[1]).contains("重置副本")
			continue
		if not on:
			continue
		var p: Array = c.parameters
		if code == 121:
			for sw in range(int(p[0]), int(p[1]) + 1):
				out.switches[sw] = int(p[2]) == 0
		elif code == 122 and int(p[3]) == 0 and int(p[2]) == 0 and not int(p[0]) in [5, 6, 21, 450]:
			for v in range(int(p[0]), int(p[1]) + 1):
				out.vars[v] = int(p[4])
	return out


## 楼层的副本入口：这张图或隔一道门的图上的入口事件 [地图号, 事件]；没有返回 []
static func find_entry(map_id: int) -> Array:
	var maps := [map_id]
	for ev in XDB.map(map_id).get("events", []):
		if ev is Dictionary:
			for pg in ev.get("pages", []):
				for c in pg.get("list", []):
					if int(c.get("code", 0)) == 201 and int(c.parameters[0]) == 0 and not maps.has(int(c.parameters[1])):
						maps.append(int(c.parameters[1]))
	for m in maps:
		if not FileAccess.file_exists(XDB.BASE + "maps/Map%03d.json" % int(m)):
			continue
		for ev in XDB.map(int(m)).get("events", []):
			if ev is Dictionary:
				for pg in ev.get("pages", []):
					if not XDungeon.entry_spec(pg.get("list", [])).is_empty():
						return [int(m), ev]
	return []


## 副本首领：从副本入口传进去的那张图起，沿「换图」往里找（最多 6 张），按副本档位开关分页并会开战的事件 → [地图号, 事件, 敌群]
static func find_boss(entry_map: int, entry_ev: Dictionary) -> Array:
	var queue := []
	for pg in entry_ev.get("pages", []):
		for t in XDungeon.entry_spec(pg.get("list", [])).get("transfers", []):
			if not queue.has(int(t[0])):
				queue.append(int(t[0]))
	var seen := {entry_map: true}
	var i := 0
	while i < queue.size() and i < 6:
		var m := int(queue[i])
		i += 1
		if seen.has(m) or not FileAccess.file_exists(XDB.BASE + "maps/Map%03d.json" % m):
			continue
		seen[m] = true
		for ev in XDB.map(m).get("events", []):
			if not ev is Dictionary:
				continue
			for pg in ev.get("pages", []):
				var troop := _boss_troop(pg)
				if troop > 0:
					return [m, ev, troop]
		for ev in XDB.map(m).get("events", []):
			if ev is Dictionary:
				for pg in ev.get("pages", []):
					for c in pg.get("list", []):
						if int(c.get("code", 0)) == 201 and int(c.parameters[0]) == 0 and not seen.has(int(c.parameters[1])) and not queue.has(int(c.parameters[1])):
							queue.append(int(c.parameters[1]))
	return []


## 同 virtual_player._dungeon_boss_troop：页条件里有副本档位开关、并且会开战（敌群写死）
static func _boss_troop(pg: Dictionary) -> int:
	var cond: Dictionary = pg.get("conditions", {})
	var tiered := false
	for k in ["switch1", "switch2"]:
		if bool(cond.get(k + "Valid", false)) and int(cond.get(k + "Id", 0)) >= TIER_SWITCHES[0] and int(cond.get(k + "Id", 0)) <= TIER_SWITCHES[1]:
			tiered = true
	if not tiered:
		return 0
	for c in pg.get("list", []):
		if int(c.get("code", 0)) == 301 and int(c.parameters[0]) == 0:
			return int(c.parameters[1])
	return 0


## 跑一页事件（宿主是替身）
func _run_page(host: FFHost, map_id: int, ev: Dictionary) -> bool:
	var pg := page_of(map_id, ev)
	if pg.is_empty():
		return false
	var interp := MVInterpreter.new(host, map_id, int(ev.id), (pg.get("list", []) as Array).duplicate(true))
	await interp.run()
	return true


## 刷一次副本首领（真跑入口页 → 首领页 → 领奖页）。返回 {ok, why, tier, troop, tickets, points}
func dungeon_once(st: XState, floor_map: int, buy_rune: Callable) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var out := {"ok": false, "why": "", "tier": -1, "troop": 0}
	var ent := find_entry(floor_map)
	if ent.is_empty():
		out.why = "地图 %d 一带没有副本入口" % floor_map
		return out
	var boss := find_boss(int(ent[0]), ent[1])
	if boss.is_empty():
		out.why = "副本（入口在地图 %d）里找不到首领" % int(ent[0])
		return out
	out.troop = int(boss[2])
	if not sample(st, int(boss[2])):
		out.why = "副本首领（敌群 %d）样本没打赢" % int(boss[2])
		msec += Time.get_ticks_msec() - t0
		return out
	var spec := {}
	var epg := page_of(int(ent[0]), ent[1])
	spec = XDungeon.entry_spec(epg.get("list", []))
	if spec.is_empty():
		out.why = "副本入口当前页不是入口"
		return out
	if st.item_count(int(spec.rune)) <= 0 and not bool(buy_rune.call(st, int(spec.rune), 5)):
		out.why = "买不起副本符文"
		return out
	var keep := [st.map_id, st.x, st.y, st.direction]
	var tickets0 := st.item_count(XDungeon.TICKET)
	var points0 := int(st.variable(XCasinoBatch.VAR_POINTS))
	var host := FFHost.new()
	host.ff = self
	host.st = st
	bot.add_child(host)
	# 上一次没重置：先「重置副本」
	if int(st.variable(XDungeon.VAR_SEALED)) != 0:
		host.want = "重置副本"
		await _run_page(host, int(ent[0]), ent[1])
	host.want = "挑战副本"
	await _run_page(host, int(ent[0]), ent[1])
	if not XDungeon.inside(st) and str(host.trace).contains("请重置副本"):
		# 游戏说要先重置（上一次没走到领奖页之类）：照它说的先「重置副本」再「挑战副本」
		host.want = "重置副本"
		await _run_page(host, int(ent[0]), ent[1])
		host.want = "挑战副本"
		await _run_page(host, int(ent[0]), ent[1])
	if not XDungeon.inside(st) and str(host.trace).contains("请重置副本"):
		# 重置也不认（T272：上一层最后一次副本首领后变量 5＝1、6＝35 没清，下一层入口要 6 到 36 才让重置，两头都卡死）：
		# 照这个入口自己的「重置副本」那一支做收拾（T298：每个副本清的变量和关的开关不同——普通副本 118／119＋开关 101～105，
		# 26 层 356＋136～138，27 层 359＋149～153；重置是把这些开关「关」掉、不是打开），再挑战一次
		st.set_variable(XDungeon.VAR_SEALED, 0)
		st.set_variable(XDungeon.VAR_ID, 0)
		var fx := reset_effects(page_of(int(ent[0]), ent[1]).get("list", []))
		for v in fx.vars:
			st.set_variable(int(v), int(fx.vars[v]))
		for sw in fx.switches:
			st.set_switch(int(sw), bool(fx.switches[sw]))
		host.want = "挑战副本"
		await _run_page(host, int(ent[0]), ent[1])
		forced_resets += 1
	if not XDungeon.inside(st):
		out.why = "入口没进去（%s）" % str(host.trace.slice(-3))
	else:
		out.tier = host.picked_tier
		# 首领那一页（开战→结算）；打完首领事件换到领奖页（宝箱、传回楼层、重置）
		var bmap := int(boss[0])
		st.map_id = bmap
		# 首领页要先清挡路的小怪（如 3 层伐木办公室：变量 288 到 4 才出首领页）：把这张图上会开战的别的事件按顺序跑一遍（战斗照快进结算、发它们的奖励），直到首领那一页出来
		var cleared := {}
		for guard in 12:
			if _boss_troop(page_of(bmap, boss[1])) > 0:
				break
			var next = null
			for ev in XDB.map(bmap).get("events", []):
				if ev is Dictionary and int(ev.id) != int(boss[1].id) and not cleared.has(int(ev.id)):
					var pg := page_of(bmap, ev)
					if (pg.get("list", []) as Array).any(func(c): return int(c.get("code", 0)) == 301):
						next = ev
						break
			if next == null:
				break
			cleared[int(next.id)] = true
			mobs += 1
			await _run_page(host, bmap, next)
		await _run_page(host, bmap, boss[1])
		if host.battles.is_empty():
			out.why = "首领页没开战（%s）" % str(host.trace.slice(-3))
		else:
			await _run_page(host, bmap, boss[1])
			out.ok = true
		if XDungeon.inside(st):
			# 没走到领奖页的传回：照「逃离」收拾（变量 21／5／6／450、难度、挂机开关），免得卡在副本里
			XDungeon.leave(st)
			st.set_variable(XDungeon.VAR_INSIDE, 0)
			out.why += "；收尾时还在副本里，按逃离收拾"
	st.map_id = int(keep[0])
	st.x = int(keep[1])
	st.y = int(keep[2])
	st.direction = int(keep[3])
	host.queue_free()
	out["tickets"] = st.item_count(XDungeon.TICKET) - tickets0
	out["points"] = int(st.variable(XCasinoBatch.VAR_POINTS)) - points0
	if out.ok:
		dungeon_runs += 1
		if int(out.tier) == 3:
			dungeon_kings += 1
	msec += Time.get_ticks_msec() - t0
	_note("副本首领（敌群 %d，档 %d）：%s 抽奖券 %+d 积分 %+d" % [int(out.troop), int(out.tier), "打倒" if out.ok else out.why, int(out.tickets), int(out.points)])
	return out



# ---------------------------------------------------------------- 自动出售（挂机设置）

## 照真人挂机的设置：比出战的人身上武器防具最低的那一档还低的品质，开「战后自动卖出」、每场都卖（同挂机设置页背后的 toggle_grade、SellQuality）。
## 返回开着卖的七档（0 普通 … 6 神话）
static func autosell_setup(st: XState) -> Array:
	var low := 6
	var any := false
	for a in st.battle_members():
		for g in a.equips:
			if g is Dictionary and not g.is_empty() and str(g.get("kind", "")) in ["weapon", "armor"]:
				low = mini(low, XQuality.grade(g))
				any = true
	# 背包里没穿的装备超过 BAG_SOFT 件：跟身上最差那档同一品质的也卖（快进一局结算上千场，不卖到 10 层还有一千五百件，每量一次样本都要整份复制存档）
	var want := range(low + (1 if st.gear.size() > BAG_SOFT else 0)) if any else []
	for g in 7:
		var on := XHangUpAuto.grade_state(st, g) != "none"
		if on != want.has(g):
			XHangUpAuto.toggle_grade(st, g)
	XHangUpAuto.sell_config(st).SellQuality = 1 if not want.is_empty() else 0
	return want


## 现在就按挂机设置卖一次（副本快进打完、回大厅前）
func sell_now(st: XState) -> int:
	XHangUpAuto.better_frequency = 0
	var n := maxi(0, XHangUpAuto.after_battle_sell(st))
	sold += n
	return n


## 检查目标深渊图的传送入口页是否已解锁（T995 P3-2：走 MVEvent._meets 核验入口事件页的真实开关/条件，门没开不进）
static func abyss_door_open(st: XState, target_map: int) -> bool:
	if st == null or not XAbyssMerchant.LAYERS.has(target_map):
		return false
	if _abyss_doors_cache.is_empty():
		var targets := {}
		for mid in XAbyssMerchant.LAYERS:
			if not XAbyssMerchant.is_unknown(int(mid)):
				targets[int(mid)] = true
		var infos: Array = XDB.table("MapInfos")
		for info in infos:
			if not (info is Dictionary):
				continue
			var m_id := int(info.get("id", 0))
			if m_id <= 0 or not FileAccess.file_exists(XDB.BASE + "maps/Map%03d.json" % m_id):
				continue
			var md := XDB.map(m_id)
			for ev in md.get("events", []):
				if not (ev is Dictionary):
					continue
				var eid := int(ev.get("id", 0))
				for pg in ev.get("pages", []):
					if not (pg is Dictionary):
						continue
					var cond: Dictionary = pg.get("conditions", {})
					var has_sw := bool(cond.get("switch1Valid", false)) or bool(cond.get("switch2Valid", false)) or bool(cond.get("variableValid", false))
					var seen_dst := {}
					for cmd in pg.get("list", []):
						if cmd is Dictionary and int(cmd.get("code", 0)) == 201:
							var params: Array = cmd.get("parameters", [])
							if params.size() >= 2 and targets.has(int(params[1])):
								var dst := int(params[1])
								if seen_dst.has(dst):
									continue
								seen_dst[dst] = true
								if not _abyss_doors_cache.has(dst):
									_abyss_doors_cache[dst] = []
								(_abyss_doors_cache[dst] as Array).append({"from_map": m_id, "event_id": eid, "cond": cond, "has_switch": has_sw})
	var doors: Array = _abyss_doors_cache.get(target_map, [])
	if doors.is_empty():
		return false
	var gated := doors.filter(func(d): return bool(d.has_switch))
	var check_list: Array = gated if not gated.is_empty() else doors
	var prev_st := XState.current
	XState.current = st
	var e := MVEvent.new()
	var ok := false
	for d in check_list:
		e.map_id = int(d.from_map)
		e.event_id = int(d.event_id)
		if e._meets(d.cond):
			ok = true
			break
	e.free()
	XState.current = prev_st
	return ok


## 深渊快进一次（T995，13 层起卡关时）：先核验深渊入口门已开，再在所属深渊路线图挑打得过的深渊敌群走正式 XAbyssMerchant 流程；
## 商人现身时由调用方紧接调 Growth.abyss(st) 扣点抽装。返回 {ok, map, troop, merchant, points}
func abyss_once(st: XState, floor_no: int) -> Dictionary:
	var out := {"ok": false, "map": 0, "troop": 0, "merchant": false, "points": 0}
	if not XTianqiMerchant.on(st):
		return out
	var maps := []
	for mid in XAbyssMerchant.LAYERS:
		if str(XAbyssMerchant.LAYERS[mid]) == str(floor_no) and not XAbyssMerchant.is_unknown(int(mid)) and abyss_door_open(st, int(mid)):
			maps.append(int(mid))
	maps.sort()
	if maps.is_empty():
		return out
	var keep_map := int(st.map_id)
	var keep_run = st.flags.get(XAbyssMerchant.RUN_FLAG)
	for mid in maps:
		var r := XAbyssMerchant.route(mid)
		var troops: Array = r.get("troops", [])
		for raw_t in troops:
			var troop := int(raw_t)
			if troop <= 0 or not sample(st, troop):
				continue
			st.map_id = mid
			XAbyssMerchant.on_map_setup(st, keep_map, mid)
			XAbyssMerchant.battle_started(st, troop)
			settle(st, troop)
			XAbyssMerchant.battle_ended(0)
			await XAbyssMerchant.complete(st, null)
			out.ok = true
			out.map = mid
			out.troop = troop
			out.merchant = XAbyssMerchant.has_merchant(st)
			var cur = XAbyssMerchant.run(st)
			if cur is Dictionary and cur.has("identity"):
				out.points = XAbyssMerchant.balance(st, str(cur.identity.key))
			if out.merchant:
				return out  # 保持当前深渊图与商人状态，交调用方立刻调 Growth.abyss(st) 后还原
			st.map_id = keep_map
			if keep_run != null:
				st.flags[XAbyssMerchant.RUN_FLAG] = keep_run
			else:
				st.flags.erase(XAbyssMerchant.RUN_FLAG)
			return out
	return out
