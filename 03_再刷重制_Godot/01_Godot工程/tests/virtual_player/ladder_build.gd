extends RefCounted
## 【cc·T992】进度标尺正式建档器（ladder_v0.3：v0.2＋T1017 站到真实那层、逐人配装）：1～36 层 × 五档、下沿（队不变、换低一档练度）、四弱者。只造存档，不改数值。
## 给 base_line_mode、t438_d271_benchmark、xinmo_probe、tune_field 共用。
## 依据：T991 清账 4.2 表（冲突时以它为准）、进度标尺 v0.2 第二～四节、D291（31 层不发神话七印）、D282（秘籍格随难度）。
## 「养成线 × 五档折算值」的来源表在 00_项目管理/交付/luiluu_t992.md；标「我取的」的几条（浸染每段到几阶、道法选哪个……）改这里的常量即可。
##
## 折算：每条线取「本层可达上限 × p」，向下取整；32～36 层证道照 4.2 表「全线 95%+ 拉满」向上取整（up）。
## 攻速、回响没有单独的线：攻速是游戏从敏捷和装备算的，回响是武器词条（recast，表里有哪种变体就按物理／魔法选），合进来自动生效。

const RF := preload("res://tests/virtual_player/real_floor.gd")
const NEED := preload("res://tests/virtual_player/kit_need.gd")
const OLD := preload("res://tests/virtual_player/t438_d271_benchmark.gd")
const TB := preload("res://tests/virtual_player/team_builder.gd")
const K := preload("res://tests/virtual_player/k_calibrate.gd")
const AFF := preload("res://modes/xiyou/core/tianqi_affix_table.gd")

const KIT := "ladder_v0.3"
const DIFFS := ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"]
## 难度 → [超强者, 强者, 弱者, 助力位档位, 沉淀%, 目标回合]（4.2 表）
const LINEUP := {"xunchang": [0, 2, 2, "weak", 40, 6], "jianxian": [0, 3, 1, "strong", 55, 8], "jiusi": [0, 4, 0, "strong", 70, 10],
	"lianyu": [2, 2, 0, "strong", 80, 12], "zhengdao": [2, 2, 0, "super", 95, 15]}
const HELPER_TIER := {"weak": XTier.WEAK, "strong": XTier.STRONG, "super": XTier.SUPER}
const SEALS_AT := {32: ["bai", "hong"], 33: ["bai", "hong", "hei"], 34: ["bai", "hong", "hei", "hui"], 35: ["bai", "hong", "hei", "hui", "xun"],
	36: ["bai", "hong", "hei", "hui", "xun", "zhen", "mo"]}   # tianqi_qiyin.gd 头注：打过 31 层揭白、红，32 黑，33 灰，34 殉，35 震，前六印都打过开默印
const SEAL_PREF := {"输出": ["zhen", "hui", "hei", "hong"], "坦克": ["xun", "hei", "hong"], "辅助": ["mo", "bai", "hei"]}   # 我取的
## 号卷全队累计（炼狱照标尺 4.2「晚一段」，证道照 3.7 可得表；31 层照 4.2 表 5／6；32 层起炼狱 5～6，我取 34 层起 6）
const SCROLLS := {"lianyu": [[1, 0], [17, 2], [19, 3], [22, 4], [26, 5], [34, 6]], "zhengdao": [[1, 0], [13, 2], [17, 3], [19, 4], [22, 5], [26, 6]]}
const SCROLL_SEG_FLOOR := [0, 13, 17, 19, 22, 26]   # 第几段的号卷最早哪层掉（标尺 3.7）
const SCROLL_PREF := {"输出": [2, 1, 3, 5, 6, 7, 4], "坦克": [1, 3, 5, 4, 6, 7, 2], "辅助": [3, 1, 5, 7, 4, 6, 2]}   # 头几个同 t438，其余我取的
const JINRAN_TIER := [[1, 1], [6, 2], [16, 3], [26, 4]]   # 各层能浸到几阶：没有交表，我取的（入队就是一阶，三种起步价 10／20／40 异源）
const JINRAN_SLOTS := {"输出": ["suiji", "suihen", "manying"], "坦克": ["dangzai", "canguang", "juyi"], "辅助": ["buzhu", "tunyan", "juyi"]}   # T606／T687 混配
const ORB_SET := {"坦克": "kunyue", "春": "chunsheng", "辅助": "hanyuan", "物": "jianpo", "魔": "fenlei"}   # XTianqiOrbSets.SETS 的键，不认显示名（T966 改过名）；T674／T687 职责选法，不会治疗的辅助给寒渊是我取的
## 符文之语 职责 → 三档各一条（三档照 T687，前两档按同类数段挑，我取的）
const RUNES := {"输出": [3, 65, 119], "坦克": [21, 26, 187], "奶": [151, 128, 169], "辅助": [44, 83, 163]}
const RUNE_LATE := {108: 100, 179: 100, 180: 100, 171: 15}   # T687：这几人三档换大招／普攻条
const BRANCH := {"输出": ["yingyuan", "fenggu", "jisha", "huaren", "jieyin", "wentian"], "其它": ["dichen", "jingu", "huilan", "dingxing", "yingfeng", "wentian"]}   # T681／T687
const DAOFA := {"输出": "benming", "坦克": "hufa", "辅助": "huichun", "3": ["pojia", "lianji"], "5": "fenshen"}   # T681 选法；第 3 境按角色号单双
const SCHOOLS := {"输出": ["liemo", "jiuyang", "jiuyin", "gudu", "shenzhao"], "其它": ["yijin_xisui", "yijin_miao", "xuantian", "jiuyang", "jiuyin"]}   # 顺序我取的
const MYTH_DEEP := [24, 25, 26, 28, 29]   # 成长角色计份数的五个深渊（标尺第三节第 6 条）

## T608 符文之语对照模式："ladder"＝现行进度标尺默认（take 折算）、"off"＝全员不穿、"full"＝按本层已解锁最高档全员穿齐
static var runeword_mode := "ladder"

static var _books := {}


# ---------------- 口径 ----------------

static func step(rows: Array, f: int) -> int:
	var v := 0
	for r in rows:
		if f >= int(r[0]):
			v = int(r[1])
	return v


## 打第 f 层守层者时的等级上限（26 层打完开 70、28 层打完开 75、33 层 80、35 层 81）
static func cap_level(f: int) -> int:
	return step(XTianqiEnemyLine.table().floor_by.level_floor, f)


## 能穿的装备等级上界 L_eff；31 层起就是等级上限
static func gear_level(f: int) -> int:
	return cap_level(f) if f > 30 else mini(XTianqiDrop.level_of(f), cap_level(f))


static func pct(prac: String) -> int:
	return int(LINEUP[prac][4])


static func target_turns(diff: String) -> int:
	return int(LINEUP[diff][5])


## 低一档练度（下沿用）；寻常没有
static func lower(diff: String) -> String:
	var i := DIFFS.find(diff)
	return DIFFS[i - 1] if i > 0 else ""


static func rounds_up(f: int, prac: String) -> bool:
	return f >= 32 and prac == "zhengdao"


## 上限 × p：向下取整，up 时向上（全程整数，不受浮点误差影响）
static func take(cap: int, prac: String, f: int) -> int:
	var v := cap * pct(prac)
	return (v + 99) / 100 if rounds_up(f, prac) else v / 100


static func scroll_total(f: int, prac: String) -> int:
	return step(SCROLLS[prac], f) if SCROLLS.has(prac) else 0


static func scrolls_out(f: int) -> Array:
	return XTianqiTrumpet.scrolls().filter(func(sc): return f >= int(SCROLL_SEG_FLOOR[clampi(int(sc.segment), 0, 5)])).map(func(sc): return int(sc.n))


# ---------------- 选队 ----------------

## 照 4.2 表人数、职责合配队器模板之一。weak4＝四弱者哨兵（4 弱＋弱助力）。抽不出返回 {}
static func pick_team(diff: String, seed_val: int, weak4 := false) -> Dictionary:
	var spec: Array = [0, 0, 4, "weak"] if weak4 else LINEUP[diff]
	var pool := XTianqi.pool(diff)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var bags := {}
	for t in pool:
		var b: Array = (pool[t] as Array).duplicate()
		b.sort()
		bags[t] = b
	for _try in 4000:
		var left := {}
		for t in bags:
			left[t] = (bags[t] as Array).duplicate()
		var team := []
		for p in [[XTier.SUPER, spec[0]], [XTier.STRONG, spec[1]], [XTier.WEAK, spec[2]]]:
			for _i in int(p[1]):
				if (left[p[0]] as Array).is_empty():
					return {}
				team.append(int(left[p[0]].pop_at(rng.randi_range(0, left[p[0]].size() - 1))))
		var ht = HELPER_TIER[spec[3]]
		if (left[ht] as Array).is_empty():
			return {}
		var helper := int(left[ht][rng.randi_range(0, left[ht].size() - 1)])
		var roles := {}
		for id in team:
			var ro := TB.role_of(int(id))
			roles[ro] = int(roles.get(ro, 0)) + 1
		if TB.legal(team, diff) and TB.TEMPLATES.values().any(func(t): return t == roles):
			return {"team": team, "helper": helper}
	return {}


# ---------------- 建档 ----------------

## diff＝游戏难度（敌人、秘籍格），prac＝练度那一档（上沿同 diff，下沿低一档）。返回 {state, report}；report 只有数字和英文键
static func build(f: int, diff: String, prac: String, team: Array, helper: int, seed_val: int, line := "war") -> Dictionary:
	var ids := team.duplicate()
	if helper > 0:
		ids.append(helper)
	var lv := cap_level(f)
	var s := XState.new_game(XTianqi.legacy_of(diff), int(team[0]), team.slice(1))
	s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": diff, "lineup": ids.duplicate(), "line": line}
	for k in range(1, 9):   # 开局公共事件 714 置的难度怪物属性，游戏里一直有
		s.flags["DCultyL%d" % k] = k == XTianqi.legacy_of(diff)
	s.random_master = XRandomStream.hex64(seed_val)
	s.orb_seed = seed_val
	seed(seed_val)
	s.set_variable(20, f)
	s.actor_max_level = lv
	XState._become_current(s)
	if ids.has(95):
		s.set_variable(1490, 10)   # 三笠按成长完成的超强者算（同 c_tier.JOIN_ALL）
	NEED.join(s, ids)
	s._ensure_slots()
	for i in ids.size():
		if not s.party.has(int(ids[i])):
			XTianqi._joining = true
			s.add_actor(int(ids[i]))
			XTianqi._joining = false
		s.set_battle_slot(i, int(ids[i]))
	s.gain_gold(999999999)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 31337
	var qs := XRandomStream.create(XRandomStream.hex64(seed_val + 99991), "rule")
	var rep := {"floor": f, "diff": diff, "prac": prac, "level": lv, "gear_level": gear_level(f), "actors": [], "fallback": 0, "empty": 0, "sealed": 0, "missing": names_bad()}
	_training(s, f, prac, rep)
	for id in ids:
		var a := s.actor(int(id))
		a.change_level_mv(lv)
		_advance(s, a, f, prac)
		NEED.learn(s, a, f)
	var given := _scrolls(s, team, f, prac)
	rep["scrolls"] = given.values().reduce(func(t, x): return t + x.size(), 0)
	for id in ids:
		var a := s.actor(int(id))
		var role := TB.role_of(int(id))
		var row := {"id": int(id), "scrolls": given.get(int(id), [])}
		_secrets(a, role, f, row)
		_dress(s, a, role, f, diff, prac, rng, qs, row, rep)
		_fabao(s, a, role, f, prac, row, rep)
		NEED.wear(s, a)
		_mount(a, f, prac)
		_artifact(a, role, f, prac, row)
		_runeword(a, role, f, prac, row, rep)
		_orbs(s, a, role, f, prac, row)
		_brand(a, role, f, prac, row)
		_race(s, a, f, prac, row)
		_growth_actor(s, a, f, prac)
		_levels(a, f, prac, row)
		a.param_mark_dirty()
		a.param_refresh()
		a.refresh_passive()
		rep.missing.append_array(effects_bad(a, row))
		a.recover_all()
		row["mhp"] = int(a.mhp)
		row["atk"] = roundi(a.param(2))
		row["mat"] = roundi(a.param(4))
		rep.actors.append(row)
	var goods := ["wine", "oil"] if prac in ["lianyu", "zhengdao"] else ["wine"]   # 同 t438
	XTianqiMoney.money(s)["scale"] = {"floor": f, "goods": goods, "buys": goods.size()}
	var rev := OLD._get_revive_item_id()
	if rev > 0:
		s.gain_item(rev, 5 if prac == "zhengdao" else 3)   # 同 t438
	XState._become_current(s)
	RF.enter(s, f, f, 0, {"line": line, "goods": goods, "squad": "first"})
	NEED.finish(s, f)
	return {"state": s, "report": rep}


static func _training(s: XState, f: int, prac: String, rep: Dictionary) -> void:
	var lv := take(XTianqiMoney.training_open(s), prac, f) if XTianqiMoney.training_on(s) else 0
	var t := {}
	for i in 8:
		t[str(i)] = lv
	XTianqiMoney.money(s)["training"] = t
	rep["training"] = lv


static func _advance(s: XState, a: XActor, f: int, prac: String) -> void:
	var total := XAdvance.rows().filter(func(r): return int(r.actor) == int(a.actor_id) and int(r.level) <= int(a.level)).size()
	if XGarou.own(a):
		s.gain_item(XGarou.CATALYST, 1)
		s.garou["breakthroughs"] = 999
	for _n in take(total, prac, f):
		var r = XAdvance.row(s, int(a.actor_id))
		if r == null:
			break
		for p in r.items:
			s.gain_item(int(p[0]), int(p[1]))
		if not XAdvance.advance(s, a):
			break
	a.refresh_passive()


## 号卷：每卷全队只有一份。先超强者各 1 卷，再强者输出，再强者其余，最后弱者；没发完再从头补一轮
static func _scrolls(s: XState, team: Array, f: int, prac: String) -> Dictionary:
	var out := {}
	var left := scrolls_out(f)
	var n := mini(scroll_total(f, prac), left.size())
	var rank := func(id):
		var t := XTianqiSkills.tier_of(int(id), true)
		return 0 if t == XTier.SUPER else (3 if t == XTier.WEAK else (1 if TB.role_of(int(id)) == "输出" else 2))
	var order := team.duplicate()
	order.sort_custom(func(x, y): return rank.call(x) < rank.call(y) if rank.call(x) != rank.call(y) else team.find(x) < team.find(y))
	for _round in 3:
		for id in order:
			var a := s.actor(int(id))
			if n <= 0 or (out.get(int(id), []) as Array).size() >= XTianqiTrumpet.limit(a):
				continue
			for num in SCROLL_PREF[TB.role_of(int(id))]:
				if left.has(int(num)):
					var sk := int(XTianqiTrumpet.scroll(int(num)).skill)
					a.learn_skill(sk)
					if a.skill_ids.has(sk):
						left.erase(int(num))
						n -= 1
						out[int(id)] = out.get(int(id), []) + [int(num)]
						break
	return out


## 秘籍格开满：本系功法、对口输出功法、深渊六式被动、其余功法，按这一层买得到的最高篇放满（标尺第三节第 4 条：格数五档都全开）
static func _secrets(a: XActor, role: String, f: int, row: Dictionary) -> void:
	if not XTianqiSecrets.on():
		row["books"] = 0
		return
	var tier := 3 if f >= 21 else (2 if f >= 13 else 1)   # 人族首领货架 min_floor 1／13／21
	var keys := ["phys", "fire", "ice", "earth", "thunder", "nature", "arcane", "holy", "dark"]
	var elem := dominant_elem(a)
	var schools := [keys[elem - 1]] if role == "输出" else []
	schools.append_array(SCHOOLS["输出" if role == "输出" else "其它"])
	var want := []
	for k in schools:
		var ts: Dictionary = XTianqiSecrets.data().get("schools", {}).get(k, {}).get("tiers", {})
		for t in range(tier, 0, -1):
			if ts.has(str(t)):
				want.append(int(ts[str(t)][0]))
				break
	if role == "输出":   # 深渊六式：最高的那一本本侧主动书和它的两本被动
		var phys := is_phys(a)
		var arts: Array = XTianqiAbyssSix.data().get("arts", []).duplicate()
		arts.reverse()
		for art in arts:
			var sp := XTianqiGeneralBooks.spec(int(art.book[1]))
			if f >= int(art.floor) and (sp.get("damage", {}).get("stats", {}) as Dictionary).has("atk") == phys:
				a.learn_skill(int(art.book[1]))
				row["six"] = int(art.book[1])
				want.insert(1, int(art.boost[1]))
				want.insert(2, int(art.attach[1]))
				break
	if _books.is_empty():
		for k in XTianqiSecrets.data().get("schools", {}):
			_books[k] = XTianqiSecrets.data().schools[k].get("tiers", {})
	for k in _books:   # 还空着的格用别系功法填（占满，不留空）
		if str(k).begins_with("banned") or schools.has(k):
			continue
		if str(k).begins_with("inherit"):
			continue   # 传承突破要对应传承，不当通用书发
		for t in range(tier, 0, -1):
			if (_books[k] as Dictionary).has(str(t)):
				want.append(int(_books[k][str(t)][0]))
				break
	for sid in want:
		if XTianqiSecrets.used_slots(a) >= XTianqiSecrets.limit(a):
			break
		a.learn_skill(sid)
	row["books"] = XTianqiSecrets.used_slots(a)
	row["book_cap"] = XTianqiSecrets.limit(a)


# ---------------- 装备与词条 ----------------

static func is_phys(a: XActor) -> bool:
	var w := K.main_weights(a)
	return float(w.get("atk", 0.0)) >= float(w.get("mat", 0.0))


static func dominant_elem(a: XActor) -> int:
	return preload("res://tests/virtual_player/t694_suit_matrix_bench.gd")._dominant_elem(a)


## 这一件要的 [品质, 最低 req, 取最高 req 吗]。t＝这栏的次序（见 _dress 的 rank）
static func gear_want(f: int, prac: String, et: int) -> Array:
	var gl := gear_level(f)
	if f == 31 and prac in ["jiusi", "lianyu", "zhengdao"]:   # D291：一身不朽池最高。T830 把 75 级不朽（掉率低于千分之二）移出了通用池，现在池最高是 70 级
		return [5, 0, true]
	var g := XTianqiDrop.gate_grade(mini(f, 30)) if f <= 31 else 5
	match prac:
		"xunchang":
			return [maxi(0, g - 1) if et in [8, 10] else g, maxi(1, gl - 15), false]   # 混低一档 2 件（腰带、戒指），我取的
		"jianxian":
			return [g, gl - 10, false]
		"jiusi":
			return [g + 1 if et in [1, 4, 9] else g, gl - 5, false]
		"lianyu":
			return [g + 1 if et in [1, 2, 3, 4, 9, 10] else g, gl - 5, et == 1]
	return [g + 2 if et in [1, 9] else g + 1, 0, true]   # 证道取「全身池最高」，没有等级窗口：池里最高的那件就是达标，不算回退


static var _pools := {}
static var _picks := {}

static func clear_cache() -> void:
	_pools.clear()
	_picks.clear()


## 通用池里这一栏这一品质的全部件 [[kind, id, req]…]；神话不进标尺
static func pool_of(grade: int, et: int) -> Array:
	var key := grade * 100 + et
	if not _pools.has(key):
		_pools[key] = [] if grade > 5 or grade < 0 else XTianqiDrop.pool(grade).filter(func(r): return XTianqiDrop._slot_of(r) == et)
	return _pools[key]


## 标尺 4.2 的四步回退：窗口空→本品质最高的；整栏空→高档按门槛档、再往低一档，低档也没有的拿门槛档；都没有→留空。返回 [物品, 回退了没有]
static func pick_gear(a: XActor, et: int, role: String, f: int, prac: String) -> Array:
	var want := gear_want(f, prac, et)
	var gl := gear_level(f)
	var w := K.main_weights(a)
	var wt: Dictionary = OLD._skill_wtype_counts(a) if et == 1 else {}
	var key := "%d|%d|%d|%d|%s|%s|%s|%s" % [f, a.actor_id, et, a.level, prac, OLD._weights_key(w), OLD._equip_capability_key(a, et), JSON.stringify(wt)]
	if not _picks.has(key):
		var got := []
		var order := range(mini(int(want[0]), 5), -1, -1)
		var gate := XTianqiDrop.gate_grade(mini(f, 30)) if f <= 31 else 5
		if not order.has(gate):   # 寻常混低一档的戒指：低档池里还没有这一栏，就拿门槛档，不空着
			order.append(gate)
		for g in order:
			var rows := []
			for r in pool_of(g, et):
				if int(r[2]) > gl:
					continue
				var it := XGear.template("weapon" if int(r[0]) == 2 else "armor", int(r[1]))
				if a.can_equip(it) and XTianqiGear.applies(it):
					rows.append([int(r[2]), int(wt.get(int(it.get("wtypeId", 0)), 0)), OLD._role_gear_score(XTianqiGear.effective_params(it), role, w, et), int(r[0]), int(r[1])])
			if rows.is_empty():
				continue
			var win := rows.filter(func(x): return x[0] >= int(want[1]))
			var fell: bool = win.is_empty() or g != int(want[0])
			var top: int = rows.map(func(x): return x[0]).max()
			if win.is_empty() or bool(want[2]):
				win = rows.filter(func(x): return x[0] == top)
			if et == 1:   # T990：先保证主力招放得出来
				var best: int = win.map(func(x): return x[1]).max()
				win = win.filter(func(x): return x[1] == best)
			win.sort_custom(func(x, y): return x[2] < y[2] if x[2] != y[2] else x[4] < y[4])
			var at: int = win.size() - 1 if bool(want[2]) else (win.size() - 1) * pct(prac) / 100   # 按分位向高处靠：分位就取沉淀度
			got = [win[at][3], win[at][4], fell]
			break
		_picks[key] = got
	var p: Array = _picks[key]
	return [{}, true] if p.is_empty() else [XGear.template("weapon" if p[0] == 2 else "armor", p[1]), p[2]]


static func seal_for(f: int, role: String) -> String:
	var open: Array = SEALS_AT.get(mini(f, 36), [])
	for k in SEAL_PREF[role]:
		if open.has(k):
			return k
	return str(open[0]) if not open.is_empty() else ""


## 七印件（32 层起，九死普通、炼狱普通／34 层起头甲项真印、证道全真印）；只用已揭的印
static func _qiyin(a: XActor, et: int, role: String, f: int, diff: String, prac: String, rng: RandomNumberGenerator, qs) -> Dictionary:
	if f < 32 or prac in ["xunchang", "jianxian"]:
		return {}
	var lv := 75 if f <= 33 else 80
	var grades: Array = XTianqiQiyinDrop._roll_grades(false, qs) if prac == "jiusi" else (["shangpin", "shangpin", "putong"] if prac == "lianyu" else ["ji", "ji", "ji"])
	var part := OLD._qiyin_part_of(et)
	if part != "":
		if prac == "jiusi" and not et in [3, 4, 5, 7]:
			return {}
		return XTianqiQiyinEquip.make({"kind": "set", "seal": seal_for(f, role), "part": part, "true_seal": prac == "zhengdao" or (prac == "lianyu" and f >= 34 and et in [3, 4, 5]), "level": lv, "grades": grades}, diff, qs)
	if et != 1 or prac == "jiusi":
		return {}
	var allow := a.traits_set(51)
	var need: Dictionary = OLD._skill_wtype_counts(a)
	var best := {}
	for t in XTianqiQiyinGear.weapon_types():
		var wid := int(t.get("wtype_id", -1))
		if not allow.has(wid):
			continue
		var rec := XTianqiQiyinGear.weapon_of_type(str(t.name))
		if rec.is_empty() or not (SEALS_AT.get(mini(f, 36), []) as Array).has(str(rec.seal)):
			continue
		var score := int(need.get(wid, 0)) * 2 + int((str(t.key) in ["staff", "book"]) != is_phys(a))
		if best.is_empty() or score > int(best.score):
			best = {"score": score, "wid": wid, "name": str(t.name), "seal": str(rec.seal)}
	if best.is_empty() or int(need.get(best.wid, 0)) < int(need.values().max() if not need.is_empty() else 0):
		return {}   # 揭开的印里没有主力招能用的武器：拿常规武器，别把重招锁死（T990）
	var it := XTianqiQiyinEquip.make({"kind": "weapon", "seal": best.seal, "wtype": best.name, "true_seal": prac == "zhengdao" or f >= 36, "level": lv, "grades": grades}, diff, qs)
	return it if not it.is_empty() and a.can_equip(it) else {}


static func _dress(s: XState, a: XActor, role: String, f: int, diff: String, prac: String, rng: RandomNumberGenerator, qs, row: Dictionary, rep: Dictionary) -> void:
	var slots := a.equip_slots()
	var worn := []
	var fell := 0
	row["qiyin"] = 0
	row["myth"] = 0
	row["empty_slots"] = []
	row["fell_slots"] = []   # [栏, 想要的品质, 实得品质, 实得需求等级]
	for i in slots.size():
		var et := int(slots[i])
		if et in [13, 16, 17] or not XTianqiGear.open_type(et):
			continue
		var it := _qiyin(a, et, role, f, diff, prac, rng, qs)
		if it.is_empty() and f >= 32 and prac in ["jiusi", "lianyu", "zhengdao"]:   # 毕业装：req ≥ 70，含常规神话（4.2 表）
			it = OLD._pick_db_item(a, et, role, K.main_weights(a), 70, gear_level(f), 5, 6, "")
		var fall := false
		if it.is_empty():
			var got := pick_gear(a, et, role, f, prac)
			it = got[0]
			fall = got[1]
		if it.is_empty():
			if a.traits_set(54).has(et):   # 双手武器封了副手：游戏规则，不算没挑到
				rep.sealed += 1
				continue
			rep.empty += 1
			row.empty_slots.append(et)
			continue
		if fall:
			fell += 1
			row.fell_slots.append([et, int(gear_want(f, prac, et)[0]), XQuality.grade(it), int(str(it.get("meta", {}).get("req_level", "0")).strip_edges())])
		it["instanceId"] = "lb_%d_%d" % [a.actor_id, i]
		row.qiyin += int(it.has("qiyin"))
		row.myth += int(XQuality.grade(it) >= 6)
		a.equips[i] = it
		worn.append(it)
	rep.fallback += fell
	row["fallback"] = fell
	row["req"] = worn.map(func(x): return int(str(x.get("meta", {}).get("req_level", "0")).strip_edges()))
	row["grade"] = worn.map(func(x): return XQuality.grade(x))
	_affixes(s, a, role, f, diff, prac, worn, rng, row)


## 词条。31 层及以下：全身词条槽 × p 条，按职责从好到次放、天成色，其余槽空着（线性地「从 0 到满取 p%」）；
## 32 层起照 4.2 表：寻常、艰险、九死随机掷，炼狱每件 2 条优选（玄）其余掷，证道全优选（天）
static func _affixes(s: XState, a: XActor, role: String, f: int, diff: String, prac: String, worn: Array, rng: RandomNumberGenerator, row: Dictionary) -> void:
	var rand := func(): return rng.randf()
	var plan := {}
	var total := 0
	for it in worn:
		total += AFF.slot_count(XTianqiAffixRoll.quality_key(it))
	if f <= 31:
		var left := take(total, prac, f)
		var going := true
		while left > 0 and going:   # 一件一条轮着放，不把好的都堆在前几件上
			going = false
			for i in worn.size():
				if left > 0 and int(plan.get(i, 0)) < AFF.slot_count(XTianqiAffixRoll.quality_key(worn[i])):
					plan[i] = int(plan.get(i, 0)) + 1
					left -= 1
					going = true
	var used := 0
	var levels := take(3, prac, f) if f >= 32 and prac in ["lianyu", "zhengdao"] and XTianqiSkillAffix.on(s) else 0   # 4.2／T991：32 层起这两档按阶含 11～13 级
	row["lv_affix"] = 0
	for i in worn.size():
		var it: Dictionary = worn[i]
		var cap := AFF.slot_count(XTianqiAffixRoll.quality_key(it))
		var list := []
		if f > 31 and prac in ["xunchang", "jianxian", "jiusi"]:
			if not it.has("qiyin"):
				XTianqiAffixRoll.apply(it, s, rand)
			used += cap
			continue
		var n := int(plan.get(i, 0)) if f <= 31 else (mini(2, cap) if prac == "lianyu" else cap)
		var slot := XTianqiAffixRoll.slot_key(it)
		if levels > 0 and slot in ["weapon", "offhand", "necklace", "ring"] and XTianqiAffixRoll.tier_of(it) >= 3 and cap > 0:
			var root := main_root(a)
			if root > 0:
				list.append({"key": "skill_level", "tier": XTianqiAffixRoll.tier_of(it), "grade": "normal", "extra": {"actor": int(a.actor_id), "skill": root}})
				levels -= 1
				row.lv_affix += 1
		_curate(a, it, role, list, n, "perfect" if f <= 31 or prac == "zhengdao" else "fine")
		if f > 31 and list.size() < cap:
			for e in XTianqiAffixRoll.roll(it, slot, diff, rand, 0, s):
				if list.size() < cap and _fits(it, list, str(e.key)):
					list.append(e)
		used += list.size()
		if it.has("qiyin"):
			it.qiyin["affixes"] = list
		else:
			XTianqiAffixRoll.set_affixes(it, list)
	row["affix"] = used
	row["affix_cap"] = total


static func _fits(it: Dictionary, list: Array, key: String) -> bool:
	if list.any(func(x): return str(x.key) == key):
		return false
	if key == "skill_level":
		return false
	var qk := XTianqiAffixRoll.quality_key(it)
	var ly := str(AFF.affix(key).get("layer", ""))
	var top := AFF.per_item_max(ly, qk)
	return top < 0 or list.filter(func(x): return str(x.key) != "skill_level" and str(AFF.affix(str(x.key)).get("layer", "")) == ly).size() < top


static func affix_pref(a: XActor, role: String, slot: String) -> Array:
	var atk := "atk" if is_phys(a) else "mat"
	if role == "输出":
		var out := ["headhunter", "recast", "combo", "final_damage", "crit_damage", "skill_damage", "cri", "element_damage", "expose", atk, "hit", "agi", "luk", "mhp"]
		if slot == "necklace":
			out.push_front("aura_fervor" if atk == "atk" else "aura_arcane")
		return out + ["bulwark", "damage_reduction", "def", "mdf", "opening_shield", "element_resist"]
	if role == "坦克":
		return ["aura_shelter", "bulwark", "damage_reduction", "tenacity", "opening_shield", "heal_received", "element_resist", "mhp", "def", "mdf", "hrg", "agi", "mmp", atk, "final_damage", "cri"]
	return ["aura_recovery", "rejuvenate", "heal_dealt", "skill_cost", "bulwark", "damage_reduction", "opening_shield", "mhp", "mdf", "def", "agi", "mrg", "mmp", atk, "cri", "final_damage"]


## 往 list 里补优选词条，补到 n 条；阶、品质、栏位能不能出都问游戏的表
static func _curate(a: XActor, it: Dictionary, role: String, list: Array, n: int, grade: String) -> void:
	var slot := XTianqiAffixRoll.slot_key(it)
	var qk := XTianqiAffixRoll.quality_key(it)
	var tier := XTianqiAffixRoll.tier_of(it)
	var group := AFF.slot_group(slot)
	var pref := affix_pref(a, role, slot)
	for k in AFF.candidates("base", group):
		if not pref.has(k):
			pref.append(k)
	for key in pref:
		if list.size() >= n:
			return
		var af := AFF.affix(str(key))
		if af.is_empty():
			continue
		var ly := str(af.layer)
		if (slot != "necklace" if ly == "aura" else not AFF.quality_layers(qk).has(ly)) or not AFF.candidates(ly, group).has(key) or not AFF.available_for(str(key), tier, slot, qk) or not _fits(it, list, str(key)):
			continue
		var ex := {}
		if bool(af.get("random_element", false)):
			var els: Array = AFF.data().get("elements", [])
			var el := dominant_elem(a) - 1
			if el <= 0 or el >= els.size():
				continue   # 物理没有对应的元素增伤
			ex["element"] = str(els[el].key)
		var vs: Array = af.get("variants", [])
		if vs.is_empty() and af.has("variants") and af.variants != null:
			continue
		if not vs.is_empty():
			var want := "zhan" if is_phys(a) else "mo"
			ex["variant"] = want if vs.any(func(v): return str(v.key) == want) else str(vs[0].key)
		list.append({"key": str(key), "tier": tier, "grade": grade, "extra": ex})


# ---------------- 别的养成线 ----------------

## 身上全部招的编号：学会的＋特性给的（诛仙的本家招全在特性里，skill_ids 里没有）
static func skill_list(a: XActor) -> Array:
	return a.skills().map(func(x): return int(x.id))


## 主力招（按满级系数最高）的根号。一招有系数的都没有（谷雨、露茜这类功能辅助）：取技能等级词条那张招池里权重最高的已学招
static func main_root(a: XActor) -> int:
	var best := 0.0
	var out := 0
	var have := skill_list(a)
	for sid in have:
		if XSkillMastery.note_max(sid) <= 0 or XTianqiSkillLevel.fixed(a, sid):
			continue
		var v := K.eff_full(int(a.actor_id), sid, a)
		if v > best:
			best = v
			out = XTianqiSkillLevel.root(a, sid)
	if out == 0:
		var top := 0
		for p in XTianqiSkillAffix.pool(int(a.actor_id)):
			if int(p[0]) != XTianqiSkillLevel.ATTACK and int(p[1]) > top and have.any(func(x): return XTianqiSkillLevel.root(a, x) == int(p[0])):
				top = int(p[1])
				out = int(p[0])
	return out


## 技能等级：上限（游戏按层查表）× p，不低于「新人起步＝上限 −3」（D498，游戏里到不了更低）
static func _levels(a: XActor, f: int, prac: String, row: Dictionary) -> void:
	var top := 0
	for sid in skill_list(a):
		if XTianqiSkillLevel.fixed(a, int(sid)):
			continue
		var mx := mini(XSkillMastery.note_max(int(sid)), XTianqiSkillLevel.cap())
		if mx > 0:
			var lv := maxi(XTianqiSkillLevel.start_level(int(sid)), take(mx, prac, f))
			XSkillMastery.set_level(a, int(sid), lv)
			top = maxi(top, lv)
	row["skill_lv"] = top
	var root := main_root(a)
	row["main_lv"] = XSkillMastery.actual(a, root) if root > 0 else 0


static func _fabao(s: XState, a: XActor, role: String, f: int, prac: String, row: Dictionary, rep: Dictionary) -> void:
	var slot := a.equip_slots().find(13)
	if slot < 0:
		return
	var J := XTianqiJinran
	var bases: Array = J.legal_bases(a.actor_id) if J.on(s) else []
	var own := not bases.is_empty()
	var fid := int(bases[0]) if own else (3557 if is_phys(a) else 3556)
	var it := XGear.template("armor", fid)
	if it.is_empty() or not a.can_equip(it):
		rep.missing.append("fabao:%d" % a.actor_id)
		return
	it["instanceId"] = "lb_fb_%d" % a.actor_id
	it.level = float(mini(maxi(1, take(mini(XMagicWeapon.CAP_TOP, 9 + 3 * f), prac, f)), int(XMagicWeapon.max_level(it))))
	it.exp = 0.0
	row["fabao_lv"] = int(it.level)
	row["jinran"] = 0
	if own:
		var t := maxi(1, take(step(JINRAN_TIER, f), prac, f))
		it[J.FIELD] = {"tier": t, "slots": (JINRAN_SLOTS[role] as Array).slice(0, J.slot_count(t)).map(func(k): return {"key": k, "tone": "dan"})}
		(J.book(s).bound as Dictionary)[str(a.actor_id)] = it.instanceId
		row.jinran = t
	a.equips[slot] = it


static func _mount(a: XActor, f: int, prac: String) -> void:
	var slot := a.equip_slots().find(16)
	if slot < 0:
		return
	for id in ([OLD.MOUNT_HIGH, OLD.MOUNT_MID] if not prac in ["xunchang", "jianxian"] else [OLD.MOUNT_MID]):   # 同 t438：艰险白马、九死起嘶风；等级不够穿不上
		var it := XGear.template("armor", id)
		if int(str(it.get("meta", {}).get("req_level", "0")).strip_edges()) <= gear_level(f) and a.can_equip(it):
			it["instanceId"] = "lb_mt_%d" % a.actor_id
			a.equips[slot] = it
			return


## 成长神器：只有 32 层起的证道带（4.2 表只在这一格写了魔冠），上限读 artifact_cap，表里没有就报错，不回退旧 300%
static func _artifact(a: XActor, role: String, f: int, prac: String, row: Dictionary) -> void:
	row["crown"] = 0
	var slot := a.equip_slots().find(17)
	if slot < 0 or f < 32 or prac != "zhengdao":
		return
	var cap: Dictionary = XTianqiGear.table().get("artifact_cap", {})
	if not cap.has("crown_bonus_pct"):
		push_error("LADDER: gear_table.json 没有 artifact_cap.crown_bonus_pct")
		return
	var it: Dictionary
	if role == "输出":
		it = XGear.template("armor", XDemonCrown.ARMOR)
		it[XDemonCrown.BONUS] = float(cap.crown_bonus_pct)
		XDemonCrown.describe(it)
		row.crown = int(cap.crown_bonus_pct)
	else:
		it = XGear.template("armor", XHeartsteel.LEVIATHAN)
		it[XHeartsteel.STACKS] = XHeartsteel.stage_need(int(cap.heartsteel_stage))
	it["instanceId"] = "lb_art_%d" % a.actor_id
	if a.can_equip(it):
		a.equips[slot] = it


static func _has_heal(a: XActor) -> bool:
	return a.skill_ids.any(func(id): return int((XDB.rec("Skills", int(id)).get("damage", {}) as Dictionary).get("type", 0)) == 3)


static func _runeword(a: XActor, role: String, f: int, prac: String, row: Dictionary, rep: Dictionary) -> void:
	row["rune"] = 0
	if runeword_mode == "off":
		return
	var open := [1, 2, 3].filter(func(t): return f >= XTianqiRunewords.unlock_floor(t)).size() if XTianqiRunewords.on() else 0
	var t := open if runeword_mode == "full" else take(open, prac, f)
	if t <= 0:
		return
	var id := int(RUNES["奶" if role == "辅助" and _has_heal(a) else role][t - 1])
	if t == 3 and RUNE_LATE.has(int(a.actor_id)):
		id = int(RUNE_LATE[int(a.actor_id)])
	var rec := XTianqiRunewords.recipe_by_id(id)
	for i in a.equips.size():
		var eq = a.equips[i]
		if eq is Dictionary and not eq.is_empty() and XTianqiRunewords._valid_gear_for_slot(eq, str(rec.slot)):
			eq["runewords"] = [id]
			eq["runewordName"] = str(rec.name)
			eq["_rw_clean"] = true
			a.param_mark_dirty()
			a.refresh_passive()
			if int(XTianqiRunewords.active_of(a).get("id", 0)) == id:
				row.rune = t
			else:
				rep.missing.append("rune:%d:%d" % [a.actor_id, id])
			return
	rep.missing.append("rune_no_gear:%d:%d" % [a.actor_id, id])


## 宝珠：武器 3 孔、防具饰品 2 孔开满（生成表的最大孔数），孔数 × p 颗，阶取本层可达最高；先凑职责那套共鸣，再本系，再套里剩下的
static func _orbs(s: XState, a: XActor, role: String, f: int, prac: String, row: Dictionary) -> void:
	var rank := XTianqiDrop.orb_max_rank(mini(f, 30))
	var cfg := XOrbs.config()
	var total := 0
	var armor := 0
	var eqs := []
	for eq in a.equips:
		if not eq is Dictionary or eq.is_empty() or eq.has("level") and XMagicWeapon.is_magic(eq) or int(eq.get("etypeId", 0)) in [13, 16, 17]:
			continue
		var ty: String = XOrbs.socket_type(eq)
		XOrbs.ensure(eq)
		var top: int = ((cfg.sockets.weapon if ty == XOrbs.WEAPON_TYPE else cfg.sockets.armor) as Array).size() - 1
		var have: Array = XOrbs.slots(eq)
		while have.filter(func(x): return str(x) == ty).size() < top:
			have.append(ty)
			eq.augmentSlotEnable.append(true)
			eq.augmentSlotItems.append(XOrbs.NONE)
		if ty == XOrbs.WEAPON_TYPE:
			total += top
		else:
			armor += top
		eqs.append(eq)
	# 防具宝珠一共只有几族、同族只算 3 颗：再多的孔镶了也不算数，不进上限
	total += mini(armor, int(cfg.familyCap) * (cfg.families as Array).filter(func(x): return str(x.slot) != XOrbs.WEAPON_TYPE).size())
	var key: String = ORB_SET["坦克"] if role == "坦克" else (ORB_SET["春" if _has_heal(a) else "辅助"] if role == "辅助" else ORB_SET["物" if is_phys(a) else "魔"])
	var target := XTianqiOrbSets.SETS.find_custom(func(x): return x.key == key)
	var fams := families(cfg, target)
	var main := dominant_elem(a) - 1
	var queue := fams.duplicate()
	for _i in 3:
		queue.append(main)
	for _i in 2:
		queue.append_array(fams)
	for x in [10, 11, 13, 12, 14, 15]:   # 同族只算最高 3 颗，剩的孔拿生存、暴击族填
		for _i in 3:
			queue.append(x)
	var want := take(total, prac, f)
	var put := 0
	var cnt := {}
	for fam in queue:
		if put >= want or rank <= 0:
			break
		if int(cnt.get(fam, 0)) >= int(cfg.familyCap):
			continue
		if range(target).any(func(i): return families(cfg, i).has(fam) and families(cfg, i).all(func(x): return x == fam or cnt.has(x))):
			continue   # 填孔的宝珠别凑出另一套：同阶同件数时编号靠前的那套会顶掉职责这套
		var gem := XDB.rec("Items", int(cfg.families[fam].ids[rank - 1]))
		var done := false
		for eq in eqs:
			for i in XOrbs.slots(eq).size():
				if XOrbs.gem_in_slot(eq, i).is_empty() and XOrbs.can_attach(eq, gem, i):
					s.gain_item(int(gem.id), 1)
					done = XOrbs.apply(eq, gem, i, s) == ""
					if done:
						break
			if done:
				break
		if done:
			put += 1
			cnt[fam] = int(cnt.get(fam, 0)) + 1
	a.param_mark_dirty()
	row["orbs"] = put
	row["orb_cap"] = total
	row["orb_rank"] = rank
	var live := XTianqiOrbSets.active_of(a)
	row["orb_set"] = int(live.get("pieces", 0))
	row["orb_key"] = str(live.get("key", ""))
	row["orb_need"] = [key, mini(3, want) if rank > 0 and want >= 2 and XTianqiOrbSets.on(s) else 0]


static func families(cfg: Dictionary, index: int) -> Array:
	return (cfg.sets[index].families as Array).map(func(x): return int(x))


## 真气：烙印值＝已通层线 × p（不刻印的坦辅封 40%），境＝这个值越过了几个节点、不超过「每通 5 层放一境」；到了境就有境支和道法
static func _brand(a: XActor, role: String, f: int, prac: String, row: Dictionary) -> void:
	var out := role == "输出"
	var unit := XTianqiBrand.scale()
	var line := 100 * unit if f > 36 else XTianqiBrand.line_at(f - 1)
	if not out:
		line = mini(line, 40 * unit)
	var v := take(line, prac, f)
	var caps: Array = XTianqiBrand.data().nodes.caps
	var realm := 0
	while realm < mini(caps.size() - 1, (f - 1) / 5) and v >= int(caps[realm]) * unit and (out or realm < 2):
		realm += 1
	v = mini(v, int(caps[realm]) * unit)
	XZhenqi.data(a)
	var z: Dictionary = a.zhenqi
	z["brand_carved"] = 1 if out and realm >= 2 else 0
	z["brand_realm"] = realm
	z["brand"] = v
	var bb := {}
	for r in range(1, realm + 1):
		bb[str(r)] = BRANCH["输出" if out else "其它"][r - 1]
	z[XTianqiBrandRealm.KEY] = bb
	z["daofa"] = {}
	z["daofaStages"] = {}
	z["spec"] = {}
	var plan := [[1, DAOFA[role]], [3, DAOFA["3"][int(a.actor_id) % 2]], [5, DAOFA["5"]]]
	if XTianqiBrandRealm.daofa_on():
		for p in plan:
			if realm < int(p[0]):
				continue
			var wt := 0
			for e in a.equips:
				if e is Dictionary and str(e.get("kind", "")) == "weapon":
					wt = int(e.get("wtypeId", 0))
					break
			var special: bool = p[1] == "benming"
			z.daofa[p[1]] = 1
			z.daofaStages[p[1]] = int(p[0])
			if special:
				z.spec[p[1]] = wt
			var sk := "daofa:" + str(p[1]) + (":%d" % wt if special else "")
			if XZhenqi.skill_key(sk) > 0:
				XZhenqi.learn_key(a, sk)
	row["brand"] = v / unit
	row["realm"] = realm
	row["daofa"] = (z.daofa as Dictionary).size()


static func _race(s: XState, a: XActor, f: int, prac: String, row: Dictionary) -> void:
	row["race"] = 0
	var cfg := XRace.config()
	if cfg.is_empty():
		return
	var cap := 1 + (cfg.bands as Array).filter(func(b): return f - 1 >= int(b[0])).size()   # 第 k 段的石头打到那一段才有
	var want := maxi(1, take(cap, prac, f))
	var d := XRace.data(s, a)
	if int(d.race) < 0:
		XRace.set_default(s, 0)
		d = XRace.data(s, a)
	while int(d.rank) < want:
		var nxt := int(d.rank) + 1
		s.gain_item(int(cfg.stones[nxt - 2]), 1)
		if not bool(XRace.upgrade(s, a, nxt).get("ok", false)):
			break
	row.race = int(d.rank)


## 渡鸦、奈叶、流萤：游戏里基础段和份数是同一个计数，超过基础段的部分才成层。
## 基础段 × p 按层摊，打 24 层（第一个计数的深渊）时摊完，这是我取的；份数 23 层及以前 0，24 层起每过一个计数的深渊加一份 × p。
## 两段直接相加：基础段没攒满的人，份数先补基础段。32 层起证道全线拉满，基础段按满算
static func growth_count(key: String, f: int, prac: String) -> float:
	var g := XTianqiGrowth.actor_row(key)
	var shares := take(MYTH_DEEP.filter(func(x): return f >= x).size(), prac, f)
	return (int(g.base) if rounds_up(f, prac) else take(int(g.base), prac, f)) * minf(1.0, (f - 1) / 23.0) + float(g.share) * shares


static func _growth_actor(s: XState, a: XActor, f: int, prac: String) -> void:
	var key: String = {108: "nanoha", 167: "raven", 179: "liuying"}.get(int(a.actor_id), "")
	if key == "":
		return
	var g := XTianqiGrowth.actor_row(key)
	var n := growth_count(key, f, prac)
	match key:
		"nanoha":
			var book: Dictionary = s.flags.get(XNanoha.ADAPT_FLAG, {})
			book[str(a.actor_id)] = n
			s.flags[XNanoha.ADAPT_FLAG] = book
		"raven":
			s.raven["soul"] = n
		"liuying":
			a.state_data["_codexLbEmberWins"] = n
			a.state_data["_codexLbEmber"] = minf(float(g.ember_cap), n * float(g.ember_cap) / float(g.base))
	a.param_mark_dirty()


# ---------------- 自检 ----------------

## 上面写死的键在游戏表里还查不查得到。改名、下架了就报出来，不许悄悄少一块（T992 返修：共鸣套按旧名找，全员落空）
static func names_bad() -> Array:
	var out := []
	var need := func(found: bool, what: String): if not found: out.append("name:" + what)
	for k in ORB_SET.values():
		need.call(XTianqiOrbSets.SETS.any(func(x): return x.key == k), "orb:" + k)
	for r in JINRAN_SLOTS:
		for k in JINRAN_SLOTS[r]:
			need.call((XTianqiJinran.data().get("affixes", {}) as Dictionary).has(k), "jinran:" + k)
		for k in SEAL_PREF[r]:
			need.call(XTianqiQiyinGear.seal_keys().has(k), "seal:" + k)
		need.call(not XTianqiBrandRealm.daofa_def(DAOFA[r]).is_empty(), "daofa:" + DAOFA[r])
	for k in DAOFA["3"] + [DAOFA["5"]]:
		need.call(not XTianqiBrandRealm.daofa_def(k).is_empty(), "daofa:" + k)
	for id in RUNES.values().reduce(func(t, x): return t + x, []) + RUNE_LATE.values():
		need.call(not XTianqiRunewords.recipe_by_id(int(id)).is_empty(), "rune:%d" % id)
	for r in BRANCH:
		for i in BRANCH[r].size():
			need.call(not XTianqiBrandRealm._find(i + 1, BRANCH[r][i]).is_empty(), "branch:" + BRANCH[r][i])
	for r in SCHOOLS:
		for k in SCHOOLS[r]:
			need.call((XTianqiSecrets.data().get("schools", {}) as Dictionary).has(k), "school:" + k)
	return out


## 装上去的东西在游戏里真生效了没有：共鸣、七印套装、原版套装、词条、境支、道法（符文之语在 _runeword 里核）
static func effects_bad(a: XActor, row: Dictionary) -> Array:
	var out := []
	var orb := XTianqiOrbSets.active_of(a)
	if int(row.orb_need[1]) > 0 and (str(orb.get("key", "")) != row.orb_need[0] or int(orb.get("pieces", 0)) < int(row.orb_need[1])):
		out.append("orb_set:%d:%s:%d" % [a.actor_id, row.orb_need[0], int(orb.get("pieces", 0))])
	var live := XTianqiSuits.live(a)
	var seals := {}
	var want := 0
	for e in a.equips:
		if not e is Dictionary or e.is_empty():
			continue
		if e.get("qiyin") is Dictionary and str(e.qiyin.get("kind", "")) == "set":
			seals[str(e.qiyin.seal)] = int(seals.get(str(e.qiyin.seal), 0)) + 1
		var own: Array = e.qiyin.get("affixes", []) if e.has("qiyin") else e.get("tianqi_affixes", [])
		want += own.size()
		for x in own:
			if AFF.affix(str(x.key)).is_empty():
				out.append("affix:%d:%s" % [a.actor_id, x.key])
	if want < int(row.affix):
		out.append("affix_lost:%d:%d/%d" % [a.actor_id, want, row.affix])
	for k in seals:
		if int(seals[k]) >= XTianqiSuits.QIYIN_MIN and not (live.get("seals", []) as Array).has(k):
			out.append("seal_set:%d:%s" % [a.actor_id, k])
	for sid in live.get("suits", []):
		if XEquipSuits.suit_bonuses(a, int(sid), int(XEquipSuits.counts(a)[sid]), XDB.table("EquipSuits")).is_empty():
			out.append("suit:%d:%d" % [a.actor_id, sid])
	for r in range(1, int(row.realm) + 1):
		var b: String = BRANCH["输出" if TB.role_of(int(a.actor_id)) == "输出" else "其它"][r - 1]
		if not XTianqiBrandRealm.has_branch(a, b):
			out.append("branch:%d:%s" % [a.actor_id, b])
	if XTianqiBrandRealm.daofa_learned_count(a) < int(row.daofa):
		out.append("daofa:%d:%d/%d" % [a.actor_id, XTianqiBrandRealm.daofa_learned_count(a), row.daofa])
	return out
