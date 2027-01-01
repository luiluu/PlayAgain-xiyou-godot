extends "res://tests/virtual_player/t867_peak_probe.gd"
## 【小A·T984】全员重量 · 组 A 台子（全员单招峰值＋主动普攻整套＋T924 芙空咩咩子＋炭治郎双呼＋奈叶 2×2＋T898 属性乘属性＋半步圣人 5777）。
## 复用 t867_peak_probe / t687_peak_probe / t918_wear / t760_tanjiro 口径，不改游戏逻辑。
## 参数：
##   --sub=roster|tanjiro|fukong|nanoha2x2|t898|realm5777（逗号分隔，默认 roster）
##   --names-out=<json>（只导出全员名单和档位，不量；存成 t984_roster.json，清单和汇总都只读它）
##   --part=k-n（按 roster 分片） --allow-pre-merge（未合 T977/T978/T718 时允许跑基线，缺字段记 null 不按 0 算）
##   其余参数与 t867_peak_probe 相同（--tier=all --actors=... --seed=1 --book-build=lianyu --noisy --force-all-tiers --raw-fallback --out=...）

const PF := preload("res://tests/virtual_player/t984_preflight.gd")
const WEAR := preload("res://tests/virtual_player/t918_wear.gd")
const SUN_SKILLS := [7113, 7097, 7098, 7099, 7100, 7101, 7102, 7103, 7104, 7105, 7106, 7107, 7108, 7110]
const WATER_SKILLS := [7112, 7115, 7116, 7117, 7118, 7119, 7120, 7121, 7122, 7123, 7124, 7125, 7126, 7127, 7128, 7129]
## T898 属性乘属性 14 个直接出伤招：每招由会这招的角色放（5692 小魔炮为奈叶六选一入口技，实伤落在 5703/5704/5705）
const T898_PLAYABLE_MUL := [
	[3684, 1], [3688, 1], [3689, 1], [3695, 1], [3696, 1],
	[5703, 108], [5704, 108], [5705, 108],
	[5724, 127], [5758, 115], [5888, 88], [5889, 88], [5890, 88], [7007, 92],
]
## 半步圣人 5777 三位持有者（117 绯红蔷薇、127 小铃兰、128 张楚岚）
const REALM_5777_ACTORS := [117, 127, 128]
## REALM_OFF 是 8 条境界被动的总开关；这三人还会 5707 圣者境界、5714 雷劫淬炼，单看 5777 要两侧都去掉（返修 2，P2-9）
const REALM_OTHERS := [5707, 5714]
## 云端收数会删掉带中文的值，档位一律写英文键（返修 2，P1-6）
const TIER_EN := {XTier.SUPER: "super", XTier.STRONG: "strong", XTier.WEAK: "weak"}

## 全员名单和档位的唯一来源是下面的 _roster_tiers()：导出成这个文件给 重量台子.py 列清单；全员每条开跑前先和它逐人对，名单变了当场停，不等跑完才发现
const ROSTER_FILE := "res://tests/virtual_player/t984_roster.json"

var subs := ["roster"]
var names_out := ""
var allow_pre_merge := false
var part := [0, 1]
var seed_num := 1
var _pf_info := {}
var _extra_by_actor := {}  # actor_id -> {attack_skill, attack_peak, attack_segs, attack_speed_pct, echo_phys_pct, echo_magic_pct}
var _force_nanoha_phoenix := false


func _lianyu_battle(s: XState, a: XActor, battle_seed: int) -> XBattleLogic:
	var lg := super._lianyu_battle(s, a, battle_seed)
	if _force_nanoha_phoenix and int(a.actor_id) == 108:
		a.add_state(XNanoha.PHOENIX)
		a.param_mark_dirty()
		a.refresh_passive()
		a.mp = a.mmp
	return lg


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sub="):
			subs = Array(a.substr(6).split(",", false))
		elif a == "--allow-pre-merge":
			allow_pre_merge = true
		elif a.begins_with("--part="):
			part = Array(a.substr(7).split("-")).map(func(x): return int(x))
		elif a.begins_with("--names-out="):
			names_out = a.substr(12)
		elif a.begins_with("--seed="):
			seed_num = int(a.substr(7))
	XTianqiLedger.CAP_NINE = false
	super._ready()
	if fukong_route == "both":
		fukong_route = "alien"   # 同 kit_need.gd：基线只走异化那条路


## 伤害招只吃魔攻的人发法杖／书，只吃物攻的发物攻武器（返修 5）。父类按穿装备前的物攻、魔攻哪个高选，云霄、小毒、诸葛孔明这些吃魔攻的都拿了剑，峰值少两成到六成。
## 两种招都有的人照父类挑：小明、甘雨换成法杖反而低；只有 85 号实测拿法杖更高，点名。
func _weapon_for(a: XActor) -> String:
	var id := int(a.actor_id)
	var picked := "staff" if id == 85 else super._weapon_for(a)
	if LIANYU_WEAPONS.has(id):
		return picked
	var lean: int = D271.attack_lean(id)
	var mat := lean > 0
	if lean == 0 or mat == (picked in ["staff", "book"]):
		return picked
	var wtypes := a.traits_set(51)
	for t in XTianqiQiyinGear.weapon_types():
		if wtypes.has(int(t.get("wtype_id", -1))) and mat == (str(t.key) in ["staff", "book"]):
			return str(t.key)
	return picked


## 补测主动普攻整套（吃 T977 攻速整套＋尾击；必暴单次施放，不取 20 次最大）与回响字段读取（读不到写 null，绝不按 0 算）
func _measure_attack_and_echo(s: XState, a: XActor) -> Dictionary:
	var id := int(a.actor_id)
	var snap := s.to_dict().duplicate(true)
	var s2 := XState.from_dict(snap)
	XState._become_current(s2)
	var u := s2.actor(id)
	var battle_seed := 20261229 + id + seed_off
	var lg := _lianyu_battle(s2, u, battle_seed)
	var e = lg.enemies[0]
	e.hp = e.mhp
	var atk_sk: Dictionary = u.attack_skill()
	var spd = PF.read_attack_speed_pct(u, atk_sk)
	var echo := PF.read_echo_pct(u)
	XStateEffects.clear_queues()
	XStateEffects.force_critical = true
	var segs := []
	_hits_skill(lg.act(u, atk_sk, e), e, segs)
	XStateEffects.force_critical = false
	lg.end_battle()
	XState._become_current(s)
	var total := 0.0
	for x in segs:
		total += float(x[1])
	return {
		"attack_skill": int(atk_sk.get("id", 1)),
		"attack_peak": roundi(total),
		"attack_segs": segs.size(),
		"attack_speed_pct": spd,
		"echo_phys_pct": echo.phys,
		"echo_magic_pct": echo.magic,
		"atk": a.atk, "mat": a.mat,
	}


## 「整次」（T1017）：一次出手＝招本身＋自动追加的（词条再释放、技能卡追加、角色模块收尾、预约的公共事件），另记一个数；原来的单招峰值只算招本身，照旧不变
func _cast_whole(logic, u, sk: Dictionary, e, facs: Dictionary, input_landing := false) -> Dictionary:
	var was := act_tail
	_can = true
	act_tail = true
	XStateEffects.clear_queues()
	var out := super._cast_whole(logic, u, sk, e, facs, input_landing)
	act_tail = was
	var sum := 0.0
	for v in out.segs:
		sum += float(v)
	for x in _event_rows(logic, e):
		sum += float(x[1])
	out["whole"] = roundi(sum)
	if not was:
		out.segs = (out.segs as Array).slice(0, int(out.main_n))
	return out


## 每招每次采样的整次伤害：[自然放, 强制放] 各一本 {招: [每次多少]}；放出来没打着算 0，放不出来的不记
var _log := [{}, {}]


func _note(sk: Dictionary, r: Dictionary, forced: bool, can := true) -> Dictionary:
	if can:
		var book: Dictionary = _log[int(forced)]
		var sid := int(sk.id)
		book[sid] = book.get(sid, []) + [int(r.get("whole", r.get("peak", 0)))]
	return r


func _sample_lianyu(snapshot: Dictionary, id: int, sk: Dictionary, sample_seed: int, forced: bool) -> Dictionary:
	_can = forced
	var r := super._sample_lianyu(snapshot, id, sk, sample_seed, forced)
	return _note(sk, r, forced, _can or not r.is_empty())


var _can := false   # 刚才那次采样真的出手了没有（_cast_whole 里置真）


## 屠苏、璇、芙空、咩咩子各有自己的量法，形态和资源是直接摆上去的：算硬放，只进理论上限（返修3）
func _sample_tusu_duo(snapshot: Dictionary, sk: Dictionary, sample_seed: int, mode: String, w: String) -> Dictionary:
	return _note(sk, super._sample_tusu_duo(snapshot, sk, sample_seed, mode, w), true)


func _sample_xuan_liexing(snapshot: Dictionary, sk: Dictionary, sample_seed: int) -> Dictionary:
	return _note(sk, super._sample_xuan_liexing(snapshot, sk, sample_seed), true)


func _sample_fukong_pair(snapshot: Dictionary, id: int, form: String, sk: Dictionary, sample_seed: int) -> Dictionary:
	return _note(sk, super._sample_fukong_pair(snapshot, id, form, sk, sample_seed), true)


const FORMS := [XTusu.ACTOR, XXuanBattle.XUAN, XTianqiFukong.ACTOR_FUKONG, XTianqiFukong.ACTOR_MIEMIEZI, XGuyu.ACTOR]
## 要先摆形态的人怎么自己走过去：一回合一招，招名写模块里的键，后面是对谁放（host＝编组里的宿主，self＝自己）。空的＝开场直接放。谷雨三次治疗攒满储备再开花
const WALKS := {
	XTusu.ACTOR: [[], [["huawu.sword", "host"]], [["huawu.hammer", "host"]]],
	XXuanBattle.XUAN: [[], [["jixing", "host"]], [["jixing", "host"], ["liexing", "self"]]],
	XGuyu.ACTOR: [[], [["open", "self"]], [["heal", "self"], ["heal", "self"], ["heal", "self"], ["open", "self"]]],
}


static func _walk_id(id: int, key: String) -> int:
	return int(XGuyu.SKILL.get(key, 0)) if id == XGuyu.ACTOR else XTusuXuan.skill_id(id, key)


const WALK_WAIT := 6   # 走完了招还在冷却、预热，最多再等几回合


## 真走一遍：每一招都要他自己学会了、当时点得出来，照正式战斗付代价、过回合；走不到就空着。不补蓝、不摆状态、不替宿主放招（那是宿主的伤害）
func _sample_walk(snapshot: Dictionary, id: int, sk: Dictionary, sample_seed: int, steps: Array) -> Dictionary:
	var s := XState.from_dict(snapshot.duplicate(true))
	XState._become_current(s)
	var logic := _lianyu_battle_group(s, sample_seed)
	var a := s.actor(id)
	var e = logic.enemies[0]
	var ok := true
	if not steps.is_empty():
		logic.start_turn()
	for st in steps:
		var pre := XDB.rec("Skills", _walk_id(id, st[0]))
		ok = ok and a.skill_ids.has(int(pre.get("id", 0))) and _wait_ready(logic, a, pre)
		if ok:
			logic.act(a, pre, s.actor(BIND_HOST_ID) if st[1] == "host" else a)
			logic.end_turn()
			logic.start_turn()
	var row := {}
	if ok and a.skill_ids.has(int(sk.id)) and (logic.can_use(a, sk) if steps.is_empty() else _wait_ready(logic, a, sk)):
		e.hp = e.mhp * _target_hp_rate(a, sk)
		var stats := {"atk": a.atk, "mat": a.mat, "mhp": a.mhp}
		var whole := _cast_whole(logic, a, sk, e, {}, true)
		if not whole.segs.is_empty():
			var total: float = whole.segs.reduce(func(x, y): return x + float(y), 0.0)
			row = {"actor": id, "input_skill": int(sk.id), "input_name": str(sk.name), "skill": int(sk.id), "skill_name": str(sk.name),
				"segments": whole.segs, "peak": roundi(total), "peak_single": roundi(float(whole.segs.max())), "variance": int(sk.get("damage", {}).get("variance", 0)),
				"walk": steps.map(func(x): return _walk_id(id, x[0])), "whole": whole.whole}.merged(stats)
	logic.end_battle()
	return row


func _wait_ready(logic, a: XActor, sk: Dictionary) -> bool:
	for _i in WALK_WAIT:
		if logic.can_use(a, sk) and logic.can_move(a):
			return true
		logic.end_turn()
		logic.start_turn()
	return false


## 摆形态的人自己放得出来的招：每招挑平均最高的一种走法，这种走法的全部采样进 _log[0]
func _form_peaks(a: XActor) -> Array:
	var id := int(a.actor_id)
	var s := XState.current
	var snapshot := s.to_dict().duplicate(true)
	var bseed := 20261117 + id + seed_off
	var out := []
	for sid in a.skill_ids.duplicate():
		var sk := XDB.rec("Skills", int(sid))
		if sk.is_empty() or int(sk.get("damage", {}).get("type", 0)) != 1 or not XSmartAI.for_opponent(sk):
			continue
		var best := {}
		var most := -1.0
		for steps in WALKS.get(id, [[]]):
			var got := []
			for n in hits:
				var r := {}
				if WALKS.has(id):
					r = _sample_walk(snapshot, id, sk, bseed + n, steps)
				else:
					fukong_natural = true
					r = super._sample_fukong_pair(snapshot, id, XTianqiFukong.form_of(a), sk, bseed + n)
					fukong_natural = false
				if not r.is_empty():
					got.append(r)
			var each := got.map(func(r): return int(r.get("whole", r.peak)))
			var mean: float = each.reduce(func(x, y): return x + y, 0.0) / maxf(1.0, each.size())
			if not got.is_empty() and mean > most:
				most = mean
				best = got.reduce(func(m, r): return r if int(r.peak) > int(m.peak) else m)
				_log[0][int(sid)] = each
		if not best.is_empty():
			out.append(best)
		XState._become_current(s)
	return out


## 基线＝学会了、这套配装自己放得出来的招里最高的；不管学没学、放不放得出硬量的那些另记「理论上限」（cap_*），不进判线。
## base_from：natural 开场就放得出｜form 自己一招招走到形态再放（walk 写先放了哪几招，屠苏、璇、谷雨有）｜none 一招都放不出：没有基线，不拿硬放的顶替，汇总写「无可用基线」
## 硬放的（forced_main：直接摆状态、列星、开刃、龙气，谷雨白送六十次治疗攒满的储备终结）一律只进上限（返修3，小o P2-2）
func _base_and_cap(row: Dictionary, a: XActor) -> void:
	var ly: Dictionary = row.get("lianyu", {"cast_peaks": [], "forced_main": []})   # 没有这一栏＝一招伤害招都没有，退回去硬量的普攻（117）
	row["lower_bound"] = int(a.actor_id) in FORMS   # 只照固定次序试过几招，不敢说是他最高的：汇总写「至少这么多」，不据此判低。开场那一下反而最高的（屠苏）也算
	if row.lower_bound:
		ly.cast_peaks = _form_peaks(a)
	var pool: Array = ly.cast_peaks
	var all: Array = pool + ly.forced_main
	var top := func(m, r): return r if m.is_empty() or int(r.peak) > int(m.peak) else m
	var cap: Dictionary = all.reduce(top, {})
	if cap.is_empty():
		cap = row
	row["cap_peak"] = int(cap.peak)
	row["cap_skill"] = int(cap.input_skill)
	row["cap_learned"] = a.skill_ids.has(int(cap.input_skill))
	if pool.is_empty():
		row.erase("peak_with_echo")
		for k in ["peak", "skill", "input_skill", "whole_skill", "whole_avg", "whole_max"]:
			row[k] = null
		row.merge({"base_from": "none", "whole_by": {}, "whole_wins": {}}, true)
		return
	var base: Dictionary = pool.reduce(top, {})
	for r in all:   # 原来那行可能是硬放的，它的栏一个不留（177 硬放和走到的一样高时，留过 forced）
		for k in r:
			row.erase(k)
	row.merge(base, true)
	var sid := int(row.input_skill)
	ly["mastery"] = XSkillMastery.level(a, sid)
	ly["mastery_cap"] = XSkillMastery.max_level(sid)
	ly["skill_learned"] = a.skill_ids.has(sid)
	row["base_from"] = "natural" if row.get("walk", []).is_empty() else "form"
	if row.base_from == "natural":
		row.erase("walk")
	_whole_put(row, pool.map(func(r): return int(r.input_skill)), _log[0])


## 整次：基线那几招里平均最高的一招，全部样本都存着（whole_by），均值、最高、招名都从这一招的样本来；whole_wins＝每次采样各招谁最高
static func _whole_put(row: Dictionary, ids: Array, book: Dictionary) -> void:
	var by := {}
	for sid in ids:
		by[str(sid)] = book.get(int(sid), [int(row.peak)] if int(sid) == int(row.input_skill) else [])
	var mean := func(v: Array) -> float: return 0.0 if v.is_empty() else v.reduce(func(x, y): return x + y, 0) / float(v.size())
	var win := str(row.input_skill)
	var wins := {}
	for k in by:
		if mean.call(by[k]) > mean.call(by[win]):
			win = k
	for n in by.values().map(func(v): return v.size()).max():
		var best := ""
		for k in by:
			if n < by[k].size() and (best == "" or by[k][n] > by[best][n]):
				best = k
		wins[best] = int(wins.get(best, 0)) + 1
	row["whole_by"] = by
	row["whole_wins"] = wins
	row["whole_skill"] = int(win)
	row["whole_name"] = str(XDB.rec("Skills", int(win)).get("name", ""))
	row["whole_avg"] = roundi(mean.call(by[win]))
	row["whole_max"] = by[win].max()


func _measure(id: int, tier: String) -> Dictionary:
	_log = [{}, {}]
	var row := super._measure(id, tier)
	if id in [XTusu.ACTOR, XXuanBattle.XUAN] and not row.is_empty():   # 编组量法不经过 _measure_lianyu
		_base_and_cap(row, XState.current.actor(id))
		row.erase("whole")
	row.merge(RF.row(), true)   # 这个人自己打的那几场
	return row


func _measure_lianyu(s: XState, a: XActor, tier: String) -> Dictionary:
	_log = [{}, {}]
	var best := super._measure_lianyu(s, a, tier)
	if not best.is_empty():
		_base_and_cap(best, a)
		best.erase("whole")
	var id := int(a.actor_id)
	var extra := _measure_attack_and_echo(s, a)
	_extra_by_actor[id] = extra
	if not best.is_empty():
		_add_extra(best, extra)
	return best


## 普攻、攻速、回响并进这一行，再算带回响的峰值。atk、mat 行里已有就留着：那是出招当时的
func _add_extra(row: Dictionary, extra: Dictionary) -> void:
	for k in extra:
		if not (k in ["atk", "mat"] and row.has(k)):
			row[k] = extra[k]
	var kind := PF.echo_kind_of({} if row.get("base_from") == "none" else XDB.rec("Skills", int(row.get("input_skill", row.get("skill", 0)))))
	var ep = extra.echo_phys_pct if kind == "zhan" else (extra.echo_magic_pct if kind == "mo" else null)
	row["peak_with_echo"] = roundi(float(row.get("peak", 0)) * (1.0 + float(ep) / 100.0)) if ep != null and row.get("peak") != null else null


func _roster_all() -> Array:
	var out := []
	for tier in [XTier.WEAK, XTier.STRONG, XTier.SUPER]:
		for id in XTianqiSkills.ids(tier, true):
			if not XTianqi._disabled(int(id)) and not out.has(int(id)):
				out.append(int(id))
	out.sort()
	return out


## {角色号: super／strong／weak}
func _roster_tiers() -> Dictionary:
	var out := {}
	for id in _roster_all():
		out[str(id)] = TIER_EN.get(XTianqiSkills.tier_of(id, true), "")
	return out


func _write_json(path: String, data) -> void:
	if path == "":
		return
	var dir := path.get_base_dir()
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, " "))
		f.close()


## 路线对照的几组自己挑路线、法宝，先不照 kit_need.gd 配（不然水之呼吸那组会带着日之呼吸，通用法宝那组会变成本命）
func _bare_kit(id: int) -> XState:
	var was: bool = NEED.legacy
	NEED.legacy = true
	var s := _lianyu_state(id)
	NEED.legacy = was
	return s


func _run_tanjiro() -> Array:
	var out := []
	for br in ["sun", "water"]:
		var s := _bare_kit(93)
		var a := s.actor(93)
		var allow: Array = SUN_SKILLS if br == "sun" else WATER_SKILLS
		for sid in allow:
			if not a.skill_ids.has(int(sid)):
				a.learn_skill(int(sid))
		a.param_mark_dirty()
		a.refresh_passive()
		a.recover_all()
		var snap := s.to_dict().duplicate(true)
		var bseed := 20261117 + 93 + seed_off
		var best := {}
		for sid in allow:
			var sk := XDB.rec("Skills", int(sid))
			if sk.is_empty() or not XSmartAI.for_opponent(sk) or not int(sk.get("damage", {}).get("type", 0)) in [1, 5]:
				continue
			for row in _lianyu_cast_peaks(snap, 93, sk, bseed, false).values():
				if best.is_empty() or int(row.peak) > int(best.peak):
					best = row
		var extra := _measure_attack_and_echo(s, a)
		out.append({"actor": 93, "branch": br, "seed": seed_num, "peak": int(best.get("peak", 0)), "skill": int(best.get("input_skill", 0)), "attack_peak": extra.attack_peak, "attack_speed_pct": extra.attack_speed_pct, "atk": extra.atk, "mat": extra.mat, "aborted": "", "err": ""}.merged(RF.row()))
	return out


func _run_fukong() -> Array:
	var out := []
	var arms := ["relic", "plain", "generic", "none"]
	for id in [181, 182]:
		var s := _bare_kit(id)
		var base := s.to_dict().duplicate(true)
		for form in WEAR.FORMS[id]:
			for arm in arms:
				var t := XState.from_dict(base.duplicate(true))
				XState._become_current(t)
				var ok := WEAR.apply(t, id, form, arm)
				var snap := t.to_dict().duplicate(true)
				var best := {}
				if ok:
					for sid in XTianqiFukong.active_skill_ids(t.actor(id)):
						var sk := XDB.rec("Skills", int(sid))
						if sk.is_empty() or int(sk.get("damage", {}).get("type", 0)) != 1:
							continue
						for n in mini(3, hits):
							var r := _sample_fukong_pair(snap, id, form, sk, 20261117 + id + seed_off + n)
							if not r.is_empty() and (best.is_empty() or int(r.peak) > int(best.peak)):
								best = r
				var extra := _measure_attack_and_echo(t, t.actor(id)) if ok else {"attack_peak": 0, "attack_speed_pct": null, "atk": 0, "mat": 0}
				out.append({"actor": id, "form": form, "arm": arm, "seed": seed_num, "peak": int(best.get("peak", 0)), "skill": int(best.get("input_skill", 0)), "attack_peak": extra.attack_peak, "attack_speed_pct": extra.attack_speed_pct, "atk": extra.atk, "mat": extra.mat, "aborted": "" if ok else "wear_failed", "err": "" if ok else "wear_failed"}.merged(RF.row()))
		XState._become_current(s)
	return out


func _run_nanoha2x2() -> Array:
	var out := []
	var gdata: Dictionary = XTianqiGrowth.data()
	var nflat: Dictionary = gdata.actors.nanoha.flat
	var saved_hp = nflat["0"]
	var saved_mp = nflat["1"]
	var saved_ph := XNanoha.PHOENIX_RATE
	for grow in [[1400, 500], [900, 300]]:
		for ph in [0.10, 0.05]:
			nflat["1"] = grow[0]
			nflat["0"] = grow[1]
			XNanoha.PHOENIX_RATE = ph
			var s := _lianyu_state(108)
			XState._become_current(s)
			var a := s.actor(108)
			_set_layers(s, a, 24)
			a.add_state(XNanoha.PHOENIX)
			a.param_mark_dirty()
			a.refresh_passive()
			a.recover_all()
			_force_nanoha_phoenix = true
			var best := _measure_lianyu(s, a, XTier.SUPER)
			_force_nanoha_phoenix = false
			out.append({"actor": 108, "grow_mp": grow[0], "grow_hp": grow[1], "phoenix_pct": roundi(ph * 100.0), "seed": seed_num, "peak": int(best.get("peak", 0)), "skill": int(best.get("input_skill", 0)), "mmp": roundi(a.mmp), "atk": a.atk, "mat": a.mat, "aborted": "", "err": ""}.merged(RF.row()))
	nflat["0"] = saved_hp
	nflat["1"] = saved_mp
	XNanoha.PHOENIX_RATE = saved_ph
	return out


func _run_t898() -> Array:
	# 玩家可学（通用书／专属招）里原公式含属性×属性的 15 招，全部由会这招的角色本人施放（P2-5）
	var out := []
	var by_actor := {}
	for pair in T898_PLAYABLE_MUL:
		var sid := int(pair[0])
		var aid := int(pair[1])
		if not by_actor.has(aid):
			by_actor[aid] = []
		by_actor[aid].append(sid)
	var bseed := 20261229 + seed_off
	for aid in by_actor:
		var s := _lianyu_state(int(aid))
		XState._become_current(s)
		var a := s.actor(int(aid))
		if int(aid) == 108:
			_set_layers(s, a, 24)
		for sid in by_actor[aid]:
			if not a.skill_ids.has(int(sid)):
				a.learn_skill(int(sid))
		a.param_mark_dirty()
		a.refresh_passive()
		a.recover_all()
		var snap := s.to_dict().duplicate(true)
		for sid in by_actor[aid]:
			var sk := XDB.rec("Skills", int(sid))
			var best := {}
			for row in _lianyu_cast_peaks(snap, int(aid), sk, bseed + int(aid), false).values():
				if best.is_empty() or int(row.peak) > int(best.peak):
					best = row
			if not best.is_empty():
				out.append({"actor": int(aid), "skill": int(sid), "seed": seed_num, "peak": int(best.peak), "atk": a.atk, "mat": a.mat, "aborted": "", "err": ""}.merged(RF.row()))
			else:
				out.append({"actor": int(aid), "skill": int(sid), "seed": seed_num, "peak": 0, "atk": a.atk, "mat": a.mat, "aborted": "", "err": "no_cast_peak"}.merged(RF.row()))
	return out


## 半步圣人 5777 装和不装同种子配对对照（P2-4）：对 117/127/128，分别在 REALM_OFF=true（现状拦截）与 false（生效原效果）下量峰值
func _run_realm5777() -> Array:
	var out := []
	var saved_off := XTianqiBase.REALM_OFF
	for aid in REALM_5777_ACTORS:
		var tier := XTianqiSkills.tier_of(int(aid), true)
		var pair_res := {}
		var has_natural := false
		for on in [false, true]:
			XTianqiBase.REALM_OFF = not on
			XTianqiBase._realm_recs.clear()
			XActor.skills_touch()
			var s := _lianyu_state(int(aid))
			XState._become_current(s)
			var a := s.actor(int(aid))
			if not on:
				has_natural = a.skill_ids.has(5777)
			if not a.skill_ids.has(5777):
				a.learn_skill(5777)
			for other in REALM_OTHERS:
				if a.skill_ids.has(other):
					a.forget_skill(other)
			a.param_mark_dirty()
			a.refresh_passive()
			a.recover_all()
			var best := _measure_lianyu(s, a, tier)
			pair_res[on] = {
				# 自己一招都放不出的人（117）没有基线：这里只比同一招开和关差几倍，两边都用硬量的那招
				"peak": int(best.cap_peak if best.base_from == "none" else best.peak),
				"skill": int(best.cap_skill if best.base_from == "none" else best.input_skill),
				"attack_peak": int(best.get("attack_peak", 0)),
				"atk": a.atk, "mat": a.mat,
			}
		var on_pk := float(pair_res[true].peak)
		var off_pk := float(pair_res[false].peak)
		out.append({
			"actor": int(aid), "tier": TIER_EN.get(tier, ""), "seed": seed_num, "has_5777_natural": has_natural,
			"off_peak": roundi(off_pk), "on_peak": roundi(on_pk),
			"ratio": snappedf(on_pk / maxf(1.0, off_pk), 0.001),
			"off_skill": int(pair_res[false].skill), "on_skill": int(pair_res[true].skill),
			"off_attack_peak": int(pair_res[false].attack_peak), "on_attack_peak": int(pair_res[true].attack_peak),
			"atk": pair_res[false].atk, "mat": pair_res[false].mat,
			"aborted": "", "err": "",
		}.merged(RF.row()))

	XTianqiBase.REALM_OFF = saved_off
	XTianqiBase._realm_recs.clear()
	XActor.skills_touch()
	return out


func _run() -> void:
	XGojo.unlock_override = 1
	XTianqiPlaceholders.unlock_override = {181: true, 182: true, 183: true}
	var probe_s := _lianyu_state(1)
	XState._become_current(probe_s)
	_pf_info = PF.enforce(probe_s, allow_pre_merge, "group_a")
	var roster := _roster_tiers()
	if names_out != "":
		_write_json(names_out, roster)
		print("T984_A_NAMES|%d" % roster.size())
		get_tree().quit.call_deferred(0)
		return
	var stop := ""
	if not bool(_pf_info.ok) and not allow_pre_merge:
		stop = "preflight_failed"
	elif subs.has("roster") and JSON.parse_string(FileAccess.get_file_as_string(ROSTER_FILE)) != roster:
		stop = "roster_changed"
		push_error("T984_A_ROSTER: 全员名单和 t984_roster.json 对不上，先跑 重量台子.py names 重新导出、提交，再量")
	if stop != "":
		_write_json(out_path, {"group": "A", "seed": seed_num, "preflight": _pf_info, "rows": [], "err": stop})
		get_tree().quit.call_deferred(2)
		return
	level = D271.floor_level_cap(LIANYU_FLOOR)
	gear_level = level - 1
	fabao_level = FABAO
	brand_pct = 75.0
	if subs.has("roster"):
		var pool: Array = only if not only.is_empty() else _roster_all()  # 点了名也照样切片：补种子一次几十人会拆成几条，不切就每条都全量重跑（返修 4）
		only = range(pool.size()).filter(func(i): return i % int(part[1]) == int(part[0])).map(func(i): return pool[i])
		super._run()
		for row in report.get("rows", []):
			var id := int(row.get("actor", 0))
			if not _extra_by_actor.has(id):  # 屠苏、璇走编组量法，不经过 _measure_lianyu：普攻和回响单人另量（返修 5，原来这两人缺五个字段，正式汇总必退 1）
				var solo := _lianyu_state(id)
				_extra_by_actor[id] = _measure_attack_and_echo(solo, solo.actor(id))
				row["stands"] = row.get("stands", []) + [RF.row().stand]
			_add_extra(row, _extra_by_actor[id])
			row["seed"] = seed_num
			row["tier"] = TIER_EN.get(XTianqiSkills.tier_of(id, true), "")
			row["aborted"] = ""
			row["err"] = ""
	else:
		report = {}  # 不写空的 rows：云端收数见到空 rows 就判这条没出结果（返修 2，P1-7）
	report["group"] = "A"
	report["seed"] = seed_num
	report["subs"] = subs
	report["preflight"] = _pf_info
	report["pre_merge_missing"] = _pf_info.get("missing", [])
	if subs.has("roster"):
		report["roster"] = roster  # 汇总拿它和清单再逐人对一次
	if subs.has("tanjiro"):
		report["tanjiro_forms"] = _run_tanjiro()
	if subs.has("fukong"):
		report["fukong_t924"] = _run_fukong()
	if subs.has("nanoha2x2"):
		report["nanoha_2x2"] = _run_nanoha2x2()
	if subs.has("t898"):
		report["t898_mul_skills"] = _run_t898()
	if subs.has("realm5777"):
		report["realm_5777"] = _run_realm5777()
	_write_json(out_path, report)
	print("T984_A_DONE|seed=%d|rows=%d|missing=%d" % [seed_num, report.get("rows", []).size(), _pf_info.get("missing", []).size()])
	get_tree().quit.call_deferred(0)
