extends Node
## T873 技能等级词条（XTianqiSkillAffix）：掷、叠、随机重铸，总开关默认关。
## 一、招池常驻检查：每个角色都有招可掷，不涨级、借源、单独追加的招不进；二、掷人各 20%、主力三倍，缩队伍、存角色仓库都不改几率；
## 三、携带率与层几率，防具和低阶不变；四、队伍快照只在够格的胜仗更新（低层首领不算）、进存档；五、重铸只在本类换、不会洗出原样、计价；
## 六、一件最多一条（掷、补条、吸取、重铸）；七、等级叠加、13 封顶、换人穿不算、宿傩、饿狼、异化、共用追加；八、文字；九、关着和西游档不动。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const T := preload("res://modes/xiyou/core/tianqi_affix_table.gd")
const DIFFS := ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"]
## 一件不朽四阶带这条的几率（方案 3.4 的抽样模拟，艰险、证道）
const CARRY := {"weapon": {"xunchang": 0.204, "jianxian": 0.343, "jiusi": 0.446, "lianyu": 0.541, "zhengdao": 0.61}}
const LINEUP := [2, 3, 4, 19, 55, 66, 12]
var results: Array = []
var kit
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _r() -> float:
	return rng.randf()


func _state(lineup: Array, up := 5, floor_no := 28) -> XState:
	var s := XTianqi.start_new_game(3, "jianxian", lineup.slice(0, 5))
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	XState._become_current(s)
	s.map_id = 0
	s.set_variable(20, floor_no)
	_seat(s, lineup.slice(0, up))
	return s


func _seat(s: XState, ids: Array) -> void:
	for i in s.battle_slots.size():
		s.battle_slots[i] = int(ids[i]) if i < ids.size() else 0


func _find(kind: String, grade: int, tier: int, slot: String) -> int:
	for r in XDB.table("Weapons" if kind == "weapon" else "Armors"):
		if r is Dictionary and str(r.get("name", "")) != "":
			var t := XGear.template(kind, int(r.id))
			if XQuality.grade(t) == grade and XTianqiAffixRoll.tier_of(t) == tier and XTianqiAffixRoll.slot_key(t) == slot and not XEquipment.is_exclusive(t):
				return int(r.id)
	return 0


func _entry(actor: int, skill: int, tier := 4) -> Dictionary:
	return {"key": "skill_level", "tier": tier, "grade": "normal", "extra": {"actor": actor, "skill": skill}}


func _gear(s: XState, kind: String, id: int, list: Array) -> Dictionary:
	var it := XGear.create(kind, id, s)
	XTianqiAffixRoll.set_affixes(it, list)
	s.register_gear(it)
	s.gear.append(it)
	return it


func _wear(a: XActor, lists: Array) -> void:
	a.keep_unequippable = true
	for i in a.equips.size():
		a.equips[i] = null
	for i in lists.size():
		a.equips[i + 1] = {"kind": "armor", "name": "测试", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3, "tianqi_affixes": lists[i]}
	a.param_mark_dirty()


func _run() -> void:
	kit = Kit.new("xiyou_tianqi_skill_affix")
	rng.seed = 873
	_check("default_on", XTianqiSkillAffix.ENABLED)
	XTianqiSkillAffix.ENABLED = false  # T900 起默认开；下面先关掉走回退那一段，再打开走正文
	XTianqiSkillLevel.ENABLED = false  # 这里只测词条自己；和等级一起开的在 _levels
	XTianqiSkillPeak.ENABLED = false
	_off()
	XTianqiSkillAffix.ENABLED = true
	_pools()
	_people()
	_carry()
	_snapshot()
	_few_people()
	_reforge()
	_single()
	_levels()
	_text()
	_west()
	XTianqiSkillAffix.ENABLED = false
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_tianqi_skill_affix", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 关着：掷不出、重铸候选没有、价钱是普通价、等级不加、不写存档
func _off() -> void:
	var s := _state(LINEUP)
	var wid := _find("weapon", 5, 4, "weapon")
	var tpl := XGear.template("weapon", wid)
	var got := false
	for i in 300:
		got = got or XTianqiAffixRoll.roll(tpl, "weapon", "zhengdao", _r, 0, s).any(func(e): return XTianqiSkillAffix.is_entry(e))
	_check("off_never_rolls", wid > 0 and not got)
	var base := {"base": 0.5, "special": 0.38, "legendary": 0.12}
	_check("off_odds", is_same(XTianqiSkillAffix.odds(s, "zhengdao", "bingqi", 4, base), base))
	var it := _gear(s, "weapon", wid, [_entry(2, 504, 3), {"key": "cri", "tier": 3, "grade": "normal", "extra": {}}])
	_check("off_reforge", XTianqiReforge.choices(it, 0).is_empty() and not XTianqiReforge.choices(it, 1).has("skill_level"))
	_check("off_price", XTianqiMoney.reforge_price(s, it, it.tianqi_affixes[1]) == XTianqiMoney.price(s, 9.0), XTianqiMoney.reforge_price(s, it, it.tianqi_affixes[1]))
	var a := s.actor(2)
	_wear(a, [[_entry(2, 504)]])
	_check("off_level", a.skillMasteryLevel(504) == XSkillMastery.effective(a, 504))
	_check("off_no_save", XTianqiSave.peek(s, "skill_affix") == null)


## 常驻：招池里不许有不涨级、借源、单独追加的招；没学会的也占位
func _pools() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(XTianqiSkillLevel.PATH))
	var bad := []
	var empty := []
	for k in d.actors:
		var id := int(k)
		var p := XTianqiSkillAffix.pool(id)
		if p.is_empty():
			empty.append(id)
		var rows := {}
		for g in d.actors[k].groups:
			rows[int(g.root)] = g
		var seen := {}
		for r in p:
			var root := int(r[0])
			if seen.has(root) or XSkillMastery.note_max(root) <= 0:
				bad.append([id, root])
			seen[root] = true
			if root == 1:
				continue
			var g: Dictionary = rows.get(root, {})
			if g.is_empty() or g.get("only_sub", false) or g.has("source") or g.has("forced") or root >= 10127 and root <= 10139 or id == 172 and XSukuna.MASTERY_SOURCE.has(root):
				bad.append([id, root])
			if int(r[1]) != (3 if str(g.type) in ["爆发", "大招", "普攻", "治疗", "复活"] else 1):
				bad.append([id, root, r[1]])
	_check("pool_clean", bad.is_empty(), bad.slice(0, 8))
	_check("pool_nonempty", empty.is_empty() and d.actors.size() >= 150, empty)
	# 爱莉「万古青天一株莲」只在倒下时由状态 1301 放出来，谁也学不到：不许掷中；同样会被强制放、但琼霄天生就会的断魂照掷
	var elysia: Array = XTianqiSkillAffix.pool(85).map(func(r): return r[0])
	_check("pool_lotus_out", not elysia.has(7303) and elysia.size() >= 3 and not XTianqiSkillLevel.actor_groups(85).filter(func(g): return int(g.root) == 7303).is_empty(), elysia)
	_check("pool_forced_but_learned", XTianqiSkillAffix.pool(101).any(func(r): return r[0] == 5576))
	_check("pool_raven", XTianqiSkillAffix.pool(167).map(func(r): return r[0]) == [1, 10122, 10123, 10124, 10125, 10126], XTianqiSkillAffix.pool(167))
	_check("pool_sukuna", XTianqiSkillAffix.pool(172).map(func(r): return r[0]) == [10229, 10230, 10231, 10232], XTianqiSkillAffix.pool(172))
	_check("pool_toji", XTianqiSkillAffix.pool(171).map(func(r): return r[0]) == [10216, 10217, 10218, 10219], XTianqiSkillAffix.pool(171))
	_check("pool_raven_max", XSkillMastery.note_max(10127) == 0)
	_check("pool_free_action_out",
		not XTianqiSkillAffix.pool(82).any(func(r): return int(r[0]) == 11715)
		and not XTianqiSkillAffix.pool(71).any(func(r): return int(r[0]) == 10755)
		and not XTianqiSkillAffix.pool(183).any(func(r): return int(r[0]) in [11708, 11709]),
		[XTianqiSkillAffix.pool(82), XTianqiSkillAffix.pool(71), XTianqiSkillAffix.pool(183)])


## 每人 20%、主力三倍；只带一人、三人、满队，同一招几率不变；不满五人时补不上的那份抽空
func _people() -> void:
	var s := _state(LINEUP)
	var n := 60000
	var rate := {}
	for up in [1, 3, 5]:
		_seat(s, LINEUP.slice(0, up))
		XTianqiSkillAffix._keep(s)
		var c := {}
		var burst := 0
		var normal := 0
		for i in n:
			var h := XTianqiSkillAffix.pick(s, _r)
			c[h.actor] = int(c.get(h.actor, 0)) + 1
			if h.actor == 2 and h.skill == 504:
				burst += 1
			elif h.actor == 2 and h.skill == 102:
				normal += 1
		rate[up] = float(burst) / n
		_check("one_fifth_%d" % up, absf(float(c.get(2, 0)) / n - 0.2) < 0.007, c)
		_check("main_x3_%d" % up, absf(float(burst) / normal - 3.0) < 0.3, [burst, normal])
	_check("same_odds_any_size", absf(rate[1] - rate[5]) < 0.005 and absf(rate[3] - rate[5]) < 0.005, rate)
	# 低级角色只会一招也不缩池：学没学会不影响
	_check("unlearned_counts", XTianqiSkillAffix.pool(2).size() == 5 and s.actor(2).skill_ids.filter(func(x): return x in [102, 161, 313, 504]).size() < 4, s.actor(2).skill_ids)
	var small := _state([2, 3], 2)
	XTianqiSkillAffix._keep(small)
	var none := 0
	for i in 20000:
		if XTianqiSkillAffix.pick(small, _r).is_empty():
			none += 1
	_check("short_party", absf(none / 20000.0 - 0.6) < 0.02, none)
	var e := XTianqiSkillAffix.make("skill_level", ["cri", "skill_level"], 4, "buxiu", func(): return 0.99, small)
	_check("short_party_other_special", str(e.key) == "cri", e)
	var again := 0
	for i in 2000:
		if XTianqiSkillAffix.pick(small, _r, _entry(2, 504)).is_empty():
			again += 1
	_check("short_party_reforge_always", again == 0, again)


func _carry() -> void:
	var s := _state(LINEUP)
	var n := 2500
	var wid := _find("weapon", 5, 4, "weapon")
	var tpl := XGear.template("weapon", wid)
	for diff in ["jianxian", "zhengdao"]:
		var hit := 0
		var legend := 0
		for i in n:
			var l := XTianqiAffixRoll.roll(tpl, "weapon", diff, _r, 0, s)
			hit += l.filter(func(e): return XTianqiSkillAffix.is_entry(e)).size()
			legend += l.filter(func(e): return str(T.affix(str(e.key)).layer) == "legendary").size()
		_check("carry_%s" % diff, absf(float(hit) / n - CARRY.weapon[diff]) < 0.035, [float(hit) / n, float(legend) / n])
	var bad := []
	for diff in DIFFS:
		var b := T.layer_odds(diff)
		for g in ["bingqi", "shipin"]:
			var o := XTianqiSkillAffix.odds(s, diff, g, 4, b)
			if o.legendary != b.legendary or o.special <= b.special or absf(o.base + o.special + o.legendary - 1.0) > 0.000001:
				bad.append([diff, g, o])
			if not is_same(XTianqiSkillAffix.odds(s, diff, g, 2, b), b):
				bad.append([diff, g, "low"])
		if not is_same(XTianqiSkillAffix.odds(s, diff, "fangju", 4, b), b):
			bad.append([diff, "fangju"])
	_check("odds_table", bad.is_empty(), bad)
	var other := []
	for spec in [["armor", 5, 4, "body"], ["weapon", 5, 2, "weapon"], ["weapon", 2, 4, "weapon"]]:
		var id := _find(spec[0], spec[1], spec[2], spec[3])
		if id == 0:
			continue
		for i in 300:
			if XTianqiAffixRoll.roll(XGear.template(spec[0], id), spec[3], "zhengdao", _r, 0, s).any(func(e): return XTianqiSkillAffix.is_entry(e)):
				other.append(spec)
				break
	_check("never_elsewhere", other.is_empty(), other)
	var qiyin := T.candidates("special", "bingqi") + T.candidates("special", "shipin") + XTianqiAffixRoll.layer_candidates(tpl, "special")
	_check("no_pick_entrance", not qiyin.has("skill_level") and T.affixes().size() == 51, T.affixes().size())


func _battle(s: XState, troop: int, map_id: int) -> XBattleLogic:
	s.map_id = map_id
	var lg := XBattleLogic.new()
	lg.setup(troop, s)
	return lg


func _map_of(floor_no: int) -> int:
	for m in range(1, 1200):
		if XDungeon.map_floor(m) == floor_no:
			return m
	return 0


## 怪物表里这只怪的装备最高几阶（只看表，给上面挑样本用）
func _boss_tier(id: int) -> int:
	var best := 0
	for d in XDB.rec("Enemies", id).get("dropItems", []):
		if int(d.kind) >= 2 and float(d.denominator) == 1.0:
			best = maxi(best, XTianqiAffixRoll.tier_of(XGear.template("weapon" if int(d.kind) == 2 else "armor", int(d.dataId))))
	return best


## 快照：低层小怪和首领、打输逃跑不更新，高层胜仗才更新；读档后换队伍再洗结果不变
func _snapshot() -> void:
	var s := _state(LINEUP)
	_check("none_yet", XTianqiSkillAffix.roster(s).roster.is_empty() and XTianqiSave.peek(s, "skill_affix") == null)
	XTianqiSkillAffix._keep(s)
	var kept: Array = (XTianqiSave.peek(s, "skill_affix").roster as Array).duplicate()
	_check("first_kept", kept == LINEUP.slice(0, 5), kept)
	var low := _map_of(1)
	var high := _map_of(28)
	_check("maps", low > 0 and high > 0, [low, high])
	_seat(s, [66, 12])
	var lg := _battle(s, 2, low)
	var boss := lg.enemies.any(func(e): return XEnemy.boss_id(e.enemy_id))
	_check("low_fight_not_counted", not boss and not XTianqiSkillAffix.counts(lg), boss)
	lg.grant({"exp": 0, "gold": 0, "drops": []})
	lg.end_battle(0)
	_check("low_win_keeps", XTianqiSave.peek(s, "skill_affix").roster == kept)
	var lg2 := _battle(s, 2, high)
	_check("high_fight_counted", XTianqiSkillAffix.counts(lg2))
	lg2.end_battle(1)
	_check("escape_keeps", XTianqiSave.peek(s, "skill_affix").roster == kept)
	var lg3 := _battle(s, 2, high)
	lg3.grant({"exp": 0, "gold": 0, "drops": []})
	lg3.end_battle(0)
	XAlienBattle._logic_ref = null
	var now = XTianqiSave.peek(s, "skill_affix")
	_check("high_win_updates", now.roster == [66, 12] and (now.bench as Array).size() == 5, now)
	# 首领战：低层守层者、低层首领不算；高层照算；低层首领自己掉三阶以上装备的照旧算
	var lg4 := _battle(s, 4, low)
	_check("low_guardian_not_counted", int(XZhenqi.GUARDIANS.get(4, 0)) == 1 and not XTianqiSkillAffix.counts(lg4))
	lg4.grant({"exp": 0, "gold": 0, "drops": []})
	lg4.end_battle(0)
	XAlienBattle._logic_ref = null
	_check("low_guardian_keeps", XTianqiSave.peek(s, "skill_affix").roster == now.roster)
	var plain := 0  # 首领，但自己不掉三阶以上装备
	var rich := 0
	for t in XDB.table("Troops"):
		if not t is Dictionary or (plain > 0 and rich > 0):
			continue
		var es: Array = t.get("members", [])
		if es.size() != 1 or not XEnemy.boss_id(int(es[0].enemyId)):
			continue
		if _boss_tier(int(es[0].enemyId)) >= 3:
			rich = rich if rich > 0 else int(t.id)
		elif plain == 0 and int(t.id) != 4:
			plain = int(t.id)
	_check("boss_samples", plain > 0 and rich > 0, [plain, rich])
	_check("low_boss_not_counted", not XTianqiSkillAffix.counts(_battle(s, plain, low)), plain)
	_check("high_boss_counted", XTianqiSkillAffix.counts(_battle(s, plain, high)), plain)
	_check("low_rich_boss_counted", XTianqiSkillAffix.counts(_battle(s, rich, low)), rich)
	var edge := range(1, 34).filter(func(f): return T.tier_of_level(XTianqiDrop.level_of(f)) >= 3)
	var fm := func(f): return XTianqiSkillAffix.counts(_battle(s, plain, _map_of(f)))
	_check("floor_edge", not fm.call(int(edge[0]) - 1) and fm.call(int(edge[0])), edge[0])
	XAlienBattle._logic_ref = null
	# 存 → 读 → 换队伍再洗：结果一样；老档没有这一节照读
	s.map_id = 4
	s.gold = 1000000000
	var wid := _find("weapon", 5, 4, "weapon")
	var it := _gear(s, "weapon", wid, [_entry(2, 504)])
	var uid := str(it.instanceId)
	kit.save()
	var outs := []
	for seats in [[2, 3, 4, 19, 55], [66], [12, 55, 2]]:
		var b: XState = kit.reload()
		_seat(b, seats)
		var hit: Dictionary = b.gear.filter(func(g): return str(g.instanceId) == uid)[0]
		outs.append(JSON.stringify(XTianqiReforge.reforge(b, hit, 0)))
	_check("reload_swap_same", outs[0] == outs[1] and outs[1] == outs[2] and outs[0].contains("ok"), outs)
	kit.legacy(["skill_affix"])
	var old: XState = kit.reload()
	_check("legacy_loads", old != null and XTianqiSave.peek(old, "skill_affix") == null)
	_check("legacy_gear_kept", str(old.gear.filter(func(g): return str(g.instanceId) == uid)[0].tianqi_affixes[0].key) == "skill_level")


## 高层打赢一场，记下名单
func _win(s: XState) -> void:
	var lg := _battle(s, 2, _map_of(28))
	lg.grant({"exp": 0, "gold": 0, "drops": []})
	lg.end_battle(0)
	XAlienBattle._logic_ref = null
	s.map_id = 4


## 真重铸 n 次：[占比最高的人的占比, 2 号的占比, 2 号绿光普照的占比, 没留在本类的次数]
func _wash(s: XState, n: int) -> Array:
	var it := _gear(s, "weapon", _find("weapon", 5, 4, "weapon"), [_entry(66, 1)])
	var c := {}
	var main := 0
	var lost := 0
	for i in n:
		s.gold = 1000000000
		XTianqiReforge.reforge(s, it, 0, _r)
		var e: Dictionary = it.tianqi_affixes[0]
		if not XTianqiSkillAffix.is_entry(e):
			lost += 1
			it.tianqi_affixes = [_entry(66, 1)]
			continue
		c[int(e.extra.actor)] = int(c.get(int(e.extra.actor), 0)) + 1
		main += int(int(e.extra.actor) == 2 and int(e.extra.skill) == 504)
	return [float(c.values().max()) / n, float(c.get(2, 0)) / n, float(main) / n, lost]


## 存掉队友、只招一两个人，都不能把某个人的机会抬过 20%（小A 复核 P1-1）；没有快照时读档换队结果不变（P2-1）
func _few_people() -> void:
	var out := {}
	for k in ["满队", "留 1 人", "留 2 人", "全存仓库", "只有 1 人"]:
		var ids: Array = {"只有 1 人": [2], "全存仓库": LINEUP}.get(k, LINEUP.slice(0, 5))
		var s := _state(ids)
		var left: int = {"留 1 人": 1, "留 2 人": 2, "全存仓库": 1, "只有 1 人": 1}.get(k, 5)
		while s.party.size() > left:  # 走游戏里的角色仓库
			if XActorWarehouse.deposit(s, s.party.size() - 1) != "ok":
				break
		_win(s)
		out[k] = _wash(s, 2000) + [s.party.size(), s.saved_actors.size(), XTianqiSave.peek(s, "skill_affix")]
	for k in out:
		var v: Array = out[k]
		_check("few_%s" % k, v[0] < 0.23 and absf(v[1] - 0.2) < 0.03 and absf(v[2] - out["满队"][2]) < 0.02 and v[3] == 0, v)
	_check("few_setup", [out["留 1 人"].slice(4, 6), out["留 2 人"].slice(4, 6), out["全存仓库"].slice(4, 6), out["只有 1 人"].slice(4, 6)] == [[1, 4], [2, 3], [1, 6], [1, 0]])
	# 没快照：洗 2000 次没有谁超过 20%；存 → 读 → 换不相交的队伍，同一件连洗 20 次逐次一样，也不写快照
	var n := _state(LINEUP)
	var v := _wash(n, 2000)
	_check("no_snapshot_share", v[0] < 0.23 and v[3] == 0, v)
	n.map_id = 4
	n.gold = 1000000000
	var it := _gear(n, "weapon", _find("weapon", 5, 4, "weapon"), [_entry(2, 504)])
	var uid := str(it.instanceId)
	kit.save()
	var runs := []
	for seats in [[2, 3, 4, 19, 55], [66, 12], [12]]:
		var b: XState = kit.reload()
		_seat(b, seats)
		if seats.size() == 1:
			while b.party.size() > 1 and XActorWarehouse.deposit(b, b.party.size() - 1) == "ok":
				pass
		var hit: Dictionary = b.gear.filter(func(g): return str(g.instanceId) == uid)[0]
		var got := []
		for i in 20:
			b.gold = 1000000000
			got.append(XTianqiReforge.reforge(b, hit, 0).get("ok", {}).get("extra"))
		runs.append(JSON.stringify(got))
		_check("no_snapshot_kept_none_%d" % seats.size(), XTianqiSave.peek(b, "skill_affix") == null)
	_check("no_snapshot_reload_same", runs[0] == runs[1] and runs[1] == runs[2] and not runs[0].contains("null"), runs)
	# 候选认传进来的存档，不认当前存档
	var west := XState.new()
	XState._become_current(west)
	_check("choices_reads_given_state", XTianqiReforge.choices(it, 0, n) == ["skill_level"] and XTianqiReforge.choices(it, 0, west).is_empty(), XTianqiReforge.choices(it, 0, n))
	XState._become_current(n)


func _reforge() -> void:
	var s := _state(LINEUP)
	var wid := _find("weapon", 5, 4, "weapon")
	var w3 := _find("weapon", 5, 3, "weapon")
	var it := _gear(s, "weapon", wid, [_entry(2, 504), {"key": "atk", "tier": 4, "grade": "normal", "extra": {}}, {"key": "cri", "tier": 4, "grade": "normal", "extra": {}}])
	var bad := []
	var same := 0
	for i in 3000:
		s.gold = 1000000000
		var was := JSON.stringify(it.tianqi_affixes[0].extra)
		XTianqiReforge.reforge(s, it, 0, _r)
		if not XTianqiSkillAffix.is_entry(it.tianqi_affixes[0]) or str(it.tianqi_affixes[1].key) != "atk":
			bad.append(it.tianqi_affixes[0])
		if JSON.stringify(it.tianqi_affixes[0].extra) == was:
			same += 1
	_check("stays_in_class", bad.is_empty(), bad.slice(0, 3))
	_check("never_same", same == 0, same)
	_check("counted", int(it.tq_reforges) == 3000)
	s.gold = 1000000000
	XTianqiReforge.reforge_locked(s, it, 1, _r)
	_check("lock_in_class", XTianqiSkillAffix.is_entry(it.tianqi_affixes[0]) and str(it.tianqi_affixes[1].key) == "atk" and str(it.tianqi_affixes[2].key) != "skill_level", it.tianqi_affixes)
	# 别的特效有机会洗出来，已经有一条的不会
	var free := _gear(s, "weapon", wid, [{"key": "cri", "tier": 4, "grade": "normal", "extra": {}}])
	_check("other_can_become", XTianqiReforge.choices(free, 0).has("skill_level") and not XTianqiReforge.choices(it, 2).has("skill_level"))
	_check("base_never", not XTianqiReforge.choices(it, 1).has("skill_level"))
	# 计价：带这条的三阶武器哪一条都按四阶；洗它自己难度倍数封顶 0.8；锁一条洗其余同一口径
	var g3 := _gear(s, "weapon", w3, [_entry(2, 504, 3), {"key": "cri", "tier": 3, "grade": "normal", "extra": {}}])
	var p3 := _gear(s, "weapon", w3, [{"key": "cri", "tier": 3, "grade": "normal", "extra": {}}, {"key": "atk", "tier": 3, "grade": "normal", "extra": {}}])
	var prices := {}
	for diff in DIFFS:
		s.flags.tianqi.difficulty = diff
		var f := XTianqiMoney.field_money(s)
		var m := XTianqiMoney.price_mult(s)
		prices[diff] = [XTianqiReforge.price_of(s, g3, 0) == XTianqiMoney.nice(15.0 * minf(m, 0.8) * f), XTianqiReforge.price_of(s, g3, 1) == XTianqiMoney.nice(15.0 * m * f),
			XTianqiReforge.price_of(s, p3, 0) == XTianqiMoney.nice(9.0 * m * f), XTianqiMoney.lock_price(s, g3, 1) == XTianqiMoney.nice(45.0 * minf(m, 0.8) * f)]
	_check("prices", prices.values().all(func(v): return v == [true, true, true, true]), prices)
	s.flags.tianqi.difficulty = "jianxian"
	# 全队只有一个人一招可换时不扣钱
	s.gold = 100
	_check("poor", XTianqiReforge.reforge(s, it, 0, _r).has("error") and s.gold == 100)


## 一件最多一条：掷、升阶补条、吸取
func _single() -> void:
	var s := _state(LINEUP)
	var wid := _find("weapon", 6, 4, "weapon")
	var tpl := XGear.template("weapon", wid)
	var most := 0
	var filled := 0
	for i in 800:
		var l := XTianqiAffixRoll.roll(tpl, "weapon", "zhengdao", _r, 0, s)
		most = maxi(most, l.filter(func(e): return XTianqiSkillAffix.is_entry(e)).size())
		var part := [_entry(2, 504)]
		XTianqiAffixRoll.fill(tpl, part, "zhengdao", _r, s)
		filled = maxi(filled, part.filter(func(e): return XTianqiSkillAffix.is_entry(e)).size())
	_check("one_per_item", most == 1 and filled == 1, [most, filled])
	var fresh := []
	for i in 400:
		XTianqiAffixRoll.fill(tpl, fresh, "zhengdao", _r, s)
		if fresh.any(func(e): return XTianqiSkillAffix.is_entry(e)):
			break
		fresh = []
	_check("fill_can_roll", not fresh.is_empty())
	s.gold = 1000000000
	var a := _gear(s, "weapon", wid, [_entry(2, 504), {"key": "atk", "tier": 4, "grade": "normal", "extra": {}}])
	var m := _gear(s, "weapon", wid, [_entry(3, 506)])
	_check("absorb_no_second", XTianqiWeaponAbsorb.error_of(s, a, 1, m, 0) != "" and XTianqiWeaponAbsorb.error_of(s, a, 0, m, 0) == "", XTianqiWeaponAbsorb.error_of(s, a, 0, m, 0))
	var r := XTianqiWeaponAbsorb.absorb(s, a, 0, m, 0)
	_check("absorb_keeps_who", r.has("ok") and int(a.tianqi_affixes[0].extra.actor) == 3 and bool(a.tianqi_affixes[0].absorbed), r)


func _levels() -> void:
	var s := _state([2, 3, 172, 26, 167])
	var a := s.actor(2)
	a.learn_skill(504)
	a.mastery_levels[504] = 6
	_wear(a, [[_entry(2, 504)], [_entry(2, 504)], [_entry(3, 506)], [_entry(2, 1)]])
	_check("stack", a.skillMasteryLevel(504) == 8 and XSkillMastery.effective(a, 504) == 6 and a.skillMasteryLevel(1) == XSkillMastery.effective(a, 1) + 1, [a.skillMasteryLevel(504), a.skillMasteryLevel(1)])
	_check("other_skill_untouched", a.skillMasteryLevel(102) == XSkillMastery.effective(a, 102))
	_check("evolved_id_same", a.skillMasteryLevel(4755) == XSkillMastery.effective(a, 4755) + 2)
	a.mastery_levels[504] = 10
	_check("ten_plus_two", a.skillMasteryLevel(504) == 12)
	_wear(a, [[_entry(2, 504)], [_entry(2, 504)], [_entry(2, 504)], [_entry(2, 504)]])
	_check("cap_13", a.skillMasteryLevel(504) == 13, a.skillMasteryLevel(504))
	var c := XEquipment.clone(a)
	_check("clone_same", c.skillMasteryLevel(504) == 13)
	XSkillMastery.record(a, XDB.rec("Skills", 504))
	XSkillMastery.all_actions_end(a)
	_check("training_ignores_gear", int(a.mastery_levels[504]) == 10)
	_wear(a, [])
	_check("off_gear_gone", a.skillMasteryLevel(504) == 10 and int(a.mastery_levels[504]) == 10)
	var b := s.actor(3)
	_wear(b, [[_entry(2, 504)]])
	_check("other_wearer", XTianqiSkillAffix.levels(b).is_empty())
	XTianqiSkillAffix.EFFECT = false
	_wear(a, [[_entry(2, 504)]])
	_check("effect_switch", a.skillMasteryLevel(504) == 10)
	XTianqiSkillAffix.EFFECT = true
	_check("fight_same", _in_battle(s, a) == [11, 11], _in_battle(s, a))
	var su := s.actor(172)
	su.mastery_levels[10229] = 5
	_wear(su, [[_entry(172, 10229)]])
	_check("sukuna_source", su.skillMasteryLevel(10229) == 6 and su.skillMasteryLevel(10238) == 6, [su.skillMasteryLevel(10229), su.skillMasteryLevel(10238)])
	var ma := s.actor(26)
	XTianqiSkillLevel.START = false  # 起步等级在 xiyou_tianqi_skill_uses 里测；要在学招之前关，不然学会就先给起步等级
	for id in [377, 378, 379, 5142]:
		ma.learn_skill(id)
	XTianqiSkillLevel.ENABLED = true
	ma.mastery_levels[377] = 4
	ma.mastery_levels[378] = 5
	_wear(ma, [[_entry(26, 377)], [_entry(26, 377)]])
	_check("shared_sub_best_parent", ma.skillMasteryLevel(5142) == 6, ma.skillMasteryLevel(5142))
	# 追加招没学在身上＝内部结算，不加；学了就跟本招
	b.learn_skill(506)
	b.mastery_levels[506] = 5
	b.forget_skill(4370)
	_wear(b, [[_entry(3, 506)]])
	_check("internal_sub_none", b.skillMasteryLevel(506) == 6 and b.skillMasteryLevel(4370) == 0, [b.skillMasteryLevel(506), b.skillMasteryLevel(4370)])
	b.learn_skill(4370)
	_check("learned_sub_follows", b.skillMasteryLevel(4370) == 6, b.skillMasteryLevel(4370))
	XTianqiSkillLevel.ENABLED = false
	XTianqiSkillLevel.START = true
	_check("groups_off_shared_sub", ma.skillMasteryLevel(5142) == XSkillMastery.effective(ma, 5142) + 2, ma.skillMasteryLevel(5142))


func _in_battle(s: XState, a: XActor) -> Array:
	var lg := _battle(s, 2, _map_of(28))
	XTianqiAffixBattle.start(lg)
	XAlienBattle._logic_ref = weakref(lg)
	var out := [a.skillMasteryLevel(504), a.skillMasteryLevel(504)]
	XTianqiAffixBattle.finish(lg)
	XAlienBattle._logic_ref = null
	return out


func _text() -> void:
	var s := _state(LINEUP)
	var line := XTianqiAffixText.entry_line(_entry(2, 504), 4, false)
	_check("line", line == "绿司机·绿光普照 等级 +1", line)
	_check("line_attack", XTianqiAffixText.entry_line(_entry(2, 1), 4) == "绿司机·普通攻击 等级 +1", XTianqiAffixText.entry_line(_entry(2, 1), 4))
	var braces := []
	for k in [[147, 10481], [115, 5757], [127, 5737], [169, 10174]]:
		var t := XTianqiAffixText.entry_line(_entry(k[0], k[1]), 4, false)
		if t == "" or t.contains("{"):
			braces.append(t)
	_check("no_braces", braces.is_empty(), braces)
	var a := s.actor(2)
	a.forget_skill(504)
	var it := _gear(s, "weapon", _find("weapon", 5, 4, "weapon"), [_entry(2, 504)])
	_check("saved_text_plain", str(it.description).contains(line) and not str(it.description).contains("学会"), it.description)
	_check("card_says_unlearned", XTianqiAffixText.desc_base_of(it).contains(line + "（习得后生效）"))
	a.learn_skill(504)
	_check("card_after_learning", XTianqiAffixText.desc_base_of(it) == str(it.description))
	var full := XTianqiAffixText.detail("skill_level", 4, "normal", {"actor": 2, "skill": 504})
	_check("detail", full.contains("13") and not full.contains("{"), full)


## 西游档：开着也不动
func _west() -> void:
	var s := XState.new()
	s.add_actor(2)
	XState._become_current(s)
	var a := s.actor(2)
	_wear(a, [[_entry(2, 504)]])
	_check("west_none", not XTianqiSkillAffix.on(s) and a.skillMasteryLevel(504) == XSkillMastery.effective(a, 504) and not s.flags.has("tianqi"))
	var it := {"kind": "weapon", "description": "绿司机·绿光普照 等级 +1", "tianqi_affixes": [_entry(2, 504)]}
	a.forget_skill(504)
	_check("west_text", XTianqiAffixText.desc_base_of(it) == str(it.description), XTianqiAffixText.desc_base_of(it))
