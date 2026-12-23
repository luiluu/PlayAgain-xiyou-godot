extends Node
## T873 量数：用真结算的收入核「一招凑 +3 要几场」（方案 v0.3 3.4；艰险约 405、证道约 290）。不打架，只走真的发奖、掷词条、重铸函数。
## 一、28 层两位首领（王者档）各开若干场，读 rewards() 的钱和掉落，装备按真卖价折钱，记成「场钱」；
## 二、按这些场的真样本一场一场抽：四个部位的不朽件走 XTianqiAffixRoll.roll，带技能等级词条的留下，其余卖掉；
##    钱的三分之二（方案假设：约 3 场钱拿 2 场）或全部拿去洗，每次洗最便宜的一件（真 reforge），三个不同部位都点到目标主力招为止。
## 参数（-- 之后）：--seed=1 --fights=150 --runs=60 --diffs=jianxian,zhengdao --bonus=133 --top=28 --out=路径.json

const SLOTS := ["weapon", "offhand", "necklace", "ring"]
const MAIN := ["爆发", "大招", "普攻", "治疗", "复活"]
const WEAR := 0.83  # 指定的人能穿的比例，同方案
var opt := {"seed": "1", "fights": "150", "runs": "60", "diffs": "jianxian,zhengdao", "bonus": "133", "top": "28", "out": ""}
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	_run.call_deferred()


func _r() -> float:
	return rng.randf()


func _state(lineup: Array, diff: String) -> XState:
	var s := XTianqi.start_new_game(3, diff, lineup)
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	XState._become_current(s)
	s.map_id = 208
	s.set_variable(20, int(opt.top))
	s.set_variable(XDungeon.VAR_INSIDE, 1)
	s.set_variable(XDungeon.VAR_TIER, 4)
	for id in lineup:
		s.actor(id).change_level_mv(75)
	for i in s.battle_slots.size():
		s.battle_slots[i] = int(lineup[i]) if i < lineup.size() else 0
	return s


func _fights(diff: String) -> Dictionary:
	var ids := XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id)).slice(0, 5)
	var s := _state(ids, diff)
	s.orb_seed = 873000 + int(opt.seed)
	var a := s.actor(ids[0])
	a.keep_unequippable = true
	a.equips[1] = {"kind": "armor", "name": "典型队掉率", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3,
		"tianqi_affixes": [{"key": "drop_rate", "tier": 4, "grade": "normal", "extra": {}, "value": float(opt.bonus)}]}
	var unit := XTianqiMoney.field_money(s)
	var out := {"rows": [], "unit": unit, "bonus": XTianqiDrop.party_bonus(s)}
	for i in int(opt.fights):
		s.map_id = 208 + i % 2
		var lg := XBattleLogic.new()
		lg.setup([695, 706][i % 2], s)
		var r := lg.rewards()
		var row := {"gold": float(r.gold) / unit, "sell": 0.0, "gear": 0, "keep": []}
		for d in r.drops:
			if int(d.kind) < 2:
				continue
			var kind := "weapon" if int(d.kind) == 2 else "armor"
			var tpl := XGear.template(kind, int(d.id))
			if tpl.is_empty():
				continue
			row.gear += 1
			var p := maxi(0, XTianqiMoney.sell_price(tpl, s)) / unit
			var slot := XTianqiAffixRoll.slot_key(tpl)
			if XQuality.grade(tpl) == 5 and slot in SLOTS and XTianqiAffixRoll.tier_of(tpl) >= 3:
				row.keep.append([kind, int(d.id), slot, p])
			else:
				row.sell += p
		lg.end_battle(-1)
		out.rows.append(row)
	return out


## 凑一次：返回 {fights, washes, spent, ok}
func _chase(diff: String, rows: Array, share: float, pool_ids: Array) -> Dictionary:
	var ids := []
	while ids.size() < 5:
		var id: int = pool_ids[rng.randi_range(0, pool_ids.size() - 1)]
		if not ids.has(id):
			ids.append(id)
	var s := _state(ids, diff)
	s.orb_seed = rng.randi()
	var me: int = ids[0]
	var types := {1: "普攻"}
	for g in XTianqiSkillLevel.actor_groups(me):
		types[int(g.root)] = str(g.type)
	var mains := XTianqiSkillAffix.pool(me).filter(func(r): return MAIN.has(types.get(int(r[0]), "")))
	var goal := int(mains[rng.randi_range(0, mains.size() - 1)][0])
	var unit := XTianqiMoney.field_money(s)
	var hit := func(e): return int(e.extra.actor) == me and int(e.extra.skill) == goal
	var done := {}
	var have := []
	var purse := 0.0
	var spent := 0.0
	var washes := 0
	var f := 0
	while done.size() < 3 and f < 6000:
		var row: Dictionary = rows[rng.randi_range(0, rows.size() - 1)]
		f += 1
		var money := float(row.gold) + float(row.sell)
		for k in row.keep:
			var tpl := XGear.template(k[0], k[1])
			var list := XTianqiAffixRoll.roll(tpl, k[2], diff, _r, 0, s)
			if _r() >= WEAR or done.has(k[2]) or not list.any(func(e): return XTianqiSkillAffix.is_entry(e)):
				money += float(k[3])
				continue
			var it: Dictionary = tpl.duplicate(true)
			it.instanceId = "t873_%d_%d" % [f, have.size()]
			XTianqiAffixRoll.set_affixes(it, list)
			if hit.call(XTianqiSkillAffix.entry_of(it)):
				done[k[2]] = true
			else:
				have.append([it, k[2]])
		purse += money * share
		while done.size() < 3:
			have = have.filter(func(h): return not done.has(h[1]))
			var best = null
			var low := INF
			for h in have:
				var n := (h[0].tianqi_affixes as Array).find_custom(func(e): return XTianqiSkillAffix.is_entry(e))
				var p := XTianqiMoney.reforge_price(s, h[0], h[0].tianqi_affixes[n]) / unit
				if p < low:
					low = p
					best = [h, n]
			if best == null or low > purse:
				break
			purse -= low
			spent += low
			washes += 1
			s.gear = [best[0][0]]
			s.gold = 2000000000
			var res := XTianqiReforge.reforge(s, best[0][0], best[1], _r)
			if res.has("error"):
				push_error("重铸失败 " + str(res))
				return {"fights": f, "washes": washes, "spent": spent, "ok": false}
			if hit.call(res.ok):
				done[best[0][1]] = true
	return {"fights": f, "washes": washes, "spent": spent, "ok": done.size() >= 3}


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			opt[kv[0]] = kv[1]
	XTestMode.unlock_override = "user://t873_none"
	XTestMode.state_override = "user://t873_none2"
	XTestMode._on_loaded_from = "<unloaded>"
	XConfig.path_override = ProjectSettings.globalize_path("user://t873_config.json")
	XConfig._loaded_path = "<unloaded>"
	XMessageBox.auto = true
	rng.seed = 87300 + int(opt.seed)
	XTianqiSkillAffix.ENABLED = true
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(XTianqiSkillLevel.PATH))
	var pool_ids: Array = d.actors.keys().map(func(k): return int(k)).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XDB.rec("Actors", id).is_empty())
	var out := {"opt": opt, "by": {}}
	for diff in str(opt.diffs).split(","):
		var t := Time.get_ticks_msec()
		var got := _fights(diff)
		var rows: Array = got.rows
		var n := float(rows.size())
		var res := {"bonus": got.bonus, "gold": rows.reduce(func(a, r): return a + r.gold, 0.0) / n, "sell": rows.reduce(func(a, r): return a + r.sell, 0.0) / n,
			"sell_keep": rows.reduce(func(a, r): return a + r.keep.reduce(func(x, k): return x + k[3], 0.0), 0.0) / n,
			"gear": rows.reduce(func(a, r): return a + r.gear, 0.0) / n, "keep": rows.reduce(func(a, r): return a + r.keep.size(), 0.0) / n, "ms_fights": Time.get_ticks_msec() - t}
		for share in [0.6667, 1.0]:
			t = Time.get_ticks_msec()
			var runs := []
			for i in int(opt.runs):
				runs.append(_chase(diff, rows, share, pool_ids))
			var fs := runs.map(func(r): return r.fights)
			fs.sort()
			res["share_%d" % roundi(share * 100)] = {"n": runs.size(), "mean": fs.reduce(func(a, x): return a + x, 0.0) / runs.size(), "p50": fs[fs.size() / 2], "p90": fs[mini(fs.size() - 1, fs.size() * 9 / 10)],
				"washes": runs.reduce(func(a, r): return a + r.washes, 0.0) / runs.size(), "spent": runs.reduce(func(a, r): return a + r.spent, 0.0) / runs.size(), "bad": runs.filter(func(r): return not r.ok).size(), "ms": Time.get_ticks_msec() - t}
		out.by[diff] = res
		print("T873 ", diff, " ", JSON.stringify(res))
	if str(opt.out) != "":
		var file := FileAccess.open(str(opt.out), FileAccess.WRITE)
		file.store_string(JSON.stringify(out))
		file.close()
	print("T873_DONE")
	get_tree().quit.call_deferred(0)
