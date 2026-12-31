class_name XTianqiEnemyLine
extends RefCounted
## 【cc·T607（E1）】只管天启篇（启封）：敌人数值统一线基建——读表＋生成器，**影子模式**。
## 依据：设计稿 天启篇_敌人数值统一线_v0.2.2（分支 luiluu/enemy-line）第二节 2.1～2.9、第三节、第八节 E1；D297（第十节一致项照推荐）、D298（22 层 D257 调低数待测）、D299（吸血按每回合最大生命%）。
## 设计稿暂名 XEnemyLine；这里叫 XTianqiEnemyLine，按惯例带 XTianqi 前缀，发行空壳（07_开发环境/发行空壳.py）自动换空壳。
##
## 影子模式：XTianqiEnemyLine.ENABLED（默认关）＋ XTianqi.active 才跑；跑了也**一个敌人数值都不改**，只把新旧对照和待判清单
## 写进 last_report（以及 REPORT_PATH 非空时追加一行 JSON）。关着时 shadow_of 第一句就返回，游戏行为与现行逐字一致；西游档恒不跑。
## 影子估值不当通过（第八节）：数要 E2 量基准、E5 试点验场后才算数。
##
## 生成器（纯函数，五个手算例由 tests/xiyou_t607_enemy_line.gd 逐一对上）：
##   分组预算  group_hp／group_out／unit_out（2.6.1，整数%每乘一个除 100，难度只换算一次）
##   组内分配  split_group（2.6.2 三步：组级修饰→按未修饰权重×形状分、两列各自最大余数守恒→成员修饰只乘本人）
##   只入一次  retinue_cut（守层者随从从守层者组切、上限 30%）、summon_reserve（召唤物生命、出伤预留，出伤计入 M）
##   耐久修正  durability（线性项）＋ max_hp_of（非线性项按 T538 解锚 ÷(1−比例扣血)，机制超预算／50% 待判只标不压）
##   出伤      mech_dot／mech_focus_reserve（机制额度 M）→ x_min_of（直伤下限）→ solve_x（固定轨迹反解，lower bound）→ focus_m（D248 集火系数，不回头改 x）
##   爆发      solve_member（2.6.6：单次封顶优先：攻停在没有一招整招集中打一人超上限的最大处，招不动，差的份额记 short、标「做不满」）
##   整回合    turn_burst 逐回合明细（直伤＋解出的集火 m＋逐回合持续伤害）→ _aggregate 组、全场按回合相加判线；机制 80% 组级判（R1 P1-2）
## 影子构建（shadow_of）：按认档（3.4）分组，从 Enemies 行动表、troop 强制页（walk_page 按分支走，R1 P1-1）、skill_overrides.json（T609）拼固定轨迹；
## Q／R 换算读艰险 H／E，逐人参考队、A、G、S、L 读本档（R1 P2-2）；认不出、表里缺、语义没核的一律进待判清单，不猜；
## 轨迹里有没支持的分支（循环、认不出又会影响出伤的条件）这只暂不出新值。
## 【T879】多阶段：同槽变身（336）、按回合回满、血线回满按「事件时间线」逐回合走（timeline_of），两段一份预算、同一个最大生命（T317）；
##   和战斗账无关的条件分支（只给我方上状态、播动画）整段跳过；再动（特性 61）进常规行动次数；覆盖表待判的招按 mechanics.traj_rows 的拆招暂算；
##   没有出伤招的（只奶、只送血）按 2.6.5 取主攻参照 1%；吸血比例没定（D299）的另报「按档位上限计」时的血量，不进目标值。

static var ENABLED := false        # 影子模式总开关（默认关；关时不读表、不建对象）
static var PILOT_ONLY := true      # 只在 pilot_floors（22、29）跑；关掉则 1～36 层都出影子
static var REPORT_PATH := ""       # 非空：每场影子结果追加一行 JSON（user:// 或绝对路径）
static var BASE_OVERRIDE := {}     # 测试／报告用：{层号字符串: {难度键: 基准}}，非空时盖过表里的 base_line（示意值必须自己标明）
static var last_report := {}       # 最近一场的影子结果

const PATH := "res://modes/xiyou/tianqi_data/enemy_line.json"
const OVR_PATH := "res://modes/xiyou/tianqi_data/skill_overrides.json"
const PARAM_KEYS := ["mhp", "mmp", "atk", "def", "mat", "mdf", "agi", "luk"]

static var _tbl = null
static var _ovr = null
static var _tag_re: RegEx = null


# ======================= 读表 =======================

static func table() -> Dictionary:
	if _tbl == null:
		_tbl = _load(PATH)
	return _tbl


static func overrides() -> Dictionary:
	if _ovr == null:
		_ovr = _load(OVR_PATH)
	return _ovr


static func reload() -> void:
	_tbl = null
	_ovr = null


static func _load(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


static func rule(key: String, def = null):
	return table().get("rules", {}).get(key, def)


# ======================= 基准与系数（2.2～2.4） =======================

## 目标通过率 r(f)：锚点间线性插值取整；超出最后一个锚点用 after
static func r_floor(f: int) -> int:
	var rt: Dictionary = table().get("r_by_floor", {})
	var an: Dictionary = rt.get("anchors", {})
	var ks: Array = an.keys().map(func(k): return int(k))
	ks.sort()
	if ks.is_empty():
		return 60
	if f <= ks[0]:
		return int(an[str(ks[0])])
	for i in range(ks.size() - 1):
		var a: int = ks[i]
		var b: int = ks[i + 1]
		if f <= b:
			var va := float(an[str(a)])
			var vb := float(an[str(b)])
			return roundi(va + (vb - va) * float(f - a) / float(b - a))
	return int(rt.get("after", an[str(ks[-1])]))


## 档位目标通过率 r_t ＝ clamp(r(f)＋偏移, 20, 95)（偏移是百分点）
static func r_tier(f: int, offset: int) -> int:
	var c: Array = table().get("r_by_floor", {}).get("clamp", [20, 95])
	return clampi(r_floor(f) + offset, int(c[0]), int(c[1]))


## 防 ＝ 本层基准 × (100 − r_t) ÷ r_t，先算（不取整）→ 乘形状 → 最后取整一次（2.7）。
## T889（D508）：防御只看抗性，基准读游戏里那张表（XTianqiResist），不再用参考队的攻击
static func defense(f: int, r_t: int, shape := 100) -> int:
	if r_t <= 0:
		return 0
	return roundi(XTianqiResist.resist_for(float(r_t), XTianqiResist.base_of(f)) * float(shape) / 100.0)


static func seg_index(f: int) -> int:
	var segs: Array = table().get("difficulty", {}).get("segments", [])
	for i in segs.size():
		if f >= int(segs[i][0]) and f <= int(segs[i][1]):
			return i
	return -1


## Q／R：逐层覆盖优先，再按段；缺返回 -1（影子报「未量」）
static func coef(col: String, dkey: String, f: int) -> int:
	var d: Dictionary = table().get("difficulty", {})
	var ov = d.get("floor_overrides", {}).get(str(f), {}).get(dkey, {})
	if ov is Dictionary and ov.has(col):
		return int(ov[col])
	var row = d.get(col, {}).get(dkey, null)
	var g := seg_index(f)
	if row is Array and g >= 0 and g < row.size() and row[g] != null:
		return int(row[g])
	return -1


static func w_of(dkey: String) -> int:
	return int(table().get("difficulty", {}).get("W", {}).get(dkey, 0))


static func n_of(dkey: String) -> int:
	return int(table().get("difficulty", {}).get("N", {}).get(dkey, 0))


## 本档守层者每回合出伤 U（段 R 分支）＝ E艰 × R × W ÷ 100² ÷ N（2.6.1；难度只换算一次）
static func unit_out(e_jian: float, r: int, w: int, n: int) -> float:
	return e_jian * float(r) * float(w) / 10000.0 / float(n) if n > 0 else 0.0


## 直接实量分支：U ＝ E本档实量 × W ÷ 100 ÷ N，不再乘 R
static func unit_out_direct(e_now: float, w: int, n: int) -> float:
	return e_now * float(w) / 100.0 / float(n) if n > 0 else 0.0


## 档位的生命回合（整数%回合）；守层者随难度、天外首领＝守层者 × 125%
static func hp_turns(tier: String, dkey: String) -> int:
	var t: Dictionary = table().get("tiers", {}).get(tier, {})
	if tier == "outer":
		return roundi(float(hp_turns("guardian", dkey)) * float(t.get("hp_pct_of_guardian", 125)) / 100.0)
	var v = t.get("hp_turns", 0)
	return int(v.get(dkey, 0)) if v is Dictionary else int(v)


static func out_share(tier: String, dungeon := false) -> int:
	var t: Dictionary = table().get("tiers", {}).get(tier, {})
	return int(t.get("out_share_dungeon", t.get("out_share", 0))) if dungeon else int(t.get("out_share", 0))


# ======================= 分组预算（2.6.1） =======================

## 生命预算：个体／守层者 H×Q×T÷100²；杂兵组再乘 G，÷100³
static func group_hp(h: float, q: int, t: int, g := -1) -> int:
	var v := h * float(q) * float(t) / 10000.0
	if g >= 0:
		v = v * float(g) / 100.0
	return roundi(v)


## 出伤预算（每回合）：U × P ÷ 100
static func group_out(u: float, p: int) -> int:
	return roundi(u * float(p) / 100.0)


## 最大余数法：先全部向下取整，差的单位按小数部分从大到小各补 1（同小数取序号小的），合计逐位等于 total
static func largest_remainder(total: int, weights: Array) -> Array:
	var sw := 0.0
	for w in weights:
		sw += float(w)
	var out: Array = []
	if weights.is_empty():
		return out
	if sw <= 0.0:
		for _i in weights.size():
			out.append(0)
		return out
	var fr: Array = []
	var got := 0
	for i in weights.size():
		var exact := float(total) * float(weights[i]) / sw
		var fl := floori(exact + 1e-9)
		out.append(fl)
		got += fl
		fr.append([exact - float(fl), i])
	fr.sort_custom(func(a, b): return a[0] > b[0] + 1e-12 or (absf(a[0] - b[0]) <= 1e-12 and a[1] < b[1]))
	var k := 0
	while got < total and k < fr.size():
		out[fr[k][1]] += 1
		got += 1
		k += 1
	return out


## 组内分（2.6.2 三步）。members: [{w, hp(形状血%), atk(形状攻%), mod_hp, mod_out}]，缺省 100。
## ① 组级修饰先乘组预算 ② 按未修饰的 w×形状 分，两列各自最大余数守恒 ③ 成员修饰只乘本人，各自四舍五入
static func split_group(b_hp: int, b_out: int, members: Array, g_hp := 100, g_out := 100) -> Dictionary:
	var bh := roundi(float(b_hp) * float(g_hp) / 100.0)
	var bo := roundi(float(b_out) * float(g_out) / 100.0)
	var wh: Array = []
	var wo: Array = []
	for m in members:
		var w := float(m.get("w", 100))
		wh.append(w * float(m.get("hp", 100)))
		wo.append(w * float(m.get("atk", 100)))
	var hp0 := largest_remainder(bh, wh)
	var out0 := largest_remainder(bo, wo)
	var hp: Array = []
	var out: Array = []
	var sh := 0
	var so := 0
	for i in members.size():
		var a := roundi(float(hp0[i]) * float(members[i].get("mod_hp", 100)) / 100.0)
		var b := roundi(float(out0[i]) * float(members[i].get("mod_out", 100)) / 100.0)
		hp.append(a)
		out.append(b)
		sh += a
		so += b
	return {"b_hp": bh, "b_out": bo, "hp0": hp0, "out0": out0, "hp": hp, "out": out, "pool": sh, "out_total": so}


## 守层者随从：按随从自己的档算出的量，合计封顶守层者组的 cap%，从守层者组里切（整场合计不变）
static func retinue_cut(guard_hp: int, guard_out: int, ret_hp: int, ret_out: int, cap_pct := 30) -> Dictionary:
	var ch := floori(float(guard_hp) * float(cap_pct) / 100.0)
	var co := floori(float(guard_out) * float(cap_pct) / 100.0)
	var rh := mini(ret_hp, ch)
	var ro := mini(ret_out, co)
	return {"guard_hp": guard_hp - rh, "guard_out": guard_out - ro, "ret_hp": rh, "ret_out": ro, "capped": rh < ret_hp or ro < ret_out}


## 召唤预留（2.6.3）：每只 hp_s／out_s ＝ 召唤者份额 × pct%；生命预留 n×hp_s 从召唤者池扣；
## 出伤预留 Σ out_s × a_k ÷ 目标回合，计入召唤者 M(e)（只扣这一次）
static func summon_reserve(hp_pool: int, out: int, alive_turns: Array, target_turns: int, pct := 10) -> Dictionary:
	var hp_s := roundi(float(hp_pool) * float(pct) / 100.0)
	var out_s := roundi(float(out) * float(pct) / 100.0)
	var n := alive_turns.size()
	var sum_a := 0
	for a in alive_turns:
		sum_a += mini(int(a), target_turns)
	var out_res := float(out_s) * float(sum_a) / float(maxi(1, target_turns))
	return {"hp_s": hp_s, "out_s": out_s, "hp_reserve": n * hp_s, "out_reserve": out_res, "hp_left": hp_pool - n * hp_s}


# ======================= 耐久修正（2.6.4） =======================

## 线性项合成耐久修正（整数%，100＝没有，结果保留小数）：
##   dr: [免伤%...]（÷(1−免伤)）、eva: 闪避期望%、pool_add: [回满补回%、按最大生命%回血的期望%...]（池倍数相加）、control: 我方被控少打%
static func durability(lin: Dictionary) -> float:
	var d := 100.0
	for p in lin.get("dr", []):
		d *= 100.0 / maxf(1e-9, 100.0 - float(p))
	d *= 100.0 / maxf(1e-9, 100.0 - float(lin.get("eva", 0)))
	var pool := 100.0
	for p in lin.get("pool_add", []):
		pool += float(p)
	d *= pool / 100.0
	d *= 100.0 / maxf(1e-9, 100.0 - float(lin.get("control", 0)))
	return d


## 最大生命 ＝ 生命池 × 100 ÷ 耐久修正，再按非线性比例扣血解锚 ÷(1 − k)（T538 口径，k＝整场按开场血比例扣的合计，小数）。
## 不压数，只标：<池×10% 机制超预算；k ≥ 50% 单列；k ≥ 1 无解（返回 mhp −1）
static func max_hp_of(pool: int, dur: float, k_prop := 0.0) -> Dictionary:
	var flags: Array = []
	var lin := float(pool) * 100.0 / maxf(1e-9, dur)
	if k_prop >= 1.0:
		return {"mhp": -1, "flags": ["无解：比例扣血合计 ≥100%"]}
	if k_prop * 100.0 >= float(rule("nonlinear_report_pct", 50)):
		flags.append("比例扣血合计 ≥50%：单列（50% 待判）")
	var mhp := roundi(lin / (1.0 - k_prop))
	if float(mhp) < float(pool) * float(rule("hp_floor_pool_pct", 10)) / 100.0:
		flags.append("机制超预算：最大生命 < 生命池 10%")
	return {"mhp": mhp, "flags": flags}


# ======================= 出伤（2.6.5） =======================
## 轨迹 traj（固定，和 x 无关）：
##   turns: 目标回合 N；phi_atk: 物攻占比%（魔攻 100−phi）；A: 主攻参照（x_hi 起点）；focus_idx: 集火／爆发参照目标
##   team: [{mhp, def, mdf, take_phys, take_mag, take_certain, hit}]（参考队逐人，整数%）
##   addon: {atk%, mat%}（每命中一段附加的攻击、魔攻，各过各的抗性，随 x 线性；8111 轮回困难＝{100,100}），没有给 {}
##   addon_w: [第 t 回合附伤已上身概率]（R2：按施放附伤招的真实回合入账，1−Π(1−p)；缺＝全程已上身，手搭轨迹照旧）
##   skills: {键: {power(每选中整招%), stat("atk"/"mat"), hit("phys"/"mag"/"certain"/"true"), segments, focus(bool), conc(集中点名次数)}}
##   uses: [{skill, per_turn: [每回合期望施放次数（长 N）], sel: [每次施放各人期望被选中次数], mult: [每回合成长倍率%（可缺，缺＝100）]}]

## 敌人打我方一个人的通过率：直接用游戏里的公式（T889），只看那个人的抗性和层数，保底也照它的。
## 不含开场的出伤找平（XTianqiResist.FOE_LEVEL）：那是给没调过的怪用的，照这张表铺过数的怪要关掉找平
static func pass_rate(d: float, f: int) -> float:
	return XTianqiResist.pass_rate(d, XTianqiResist.base_of(f))


static func stats_of(x: int, phi_atk: int) -> Dictionary:
	return {"atk": floori(float(x) * float(phi_atk) / 100.0), "mat": floori(float(x) * float(100 - phi_atk) / 100.0)}


## 第 t 回合（0 起）附伤已上身的概率；t<0 或轨迹没给 addon_w 按已上身
static func _addon_w(traj: Dictionary, t: int) -> float:
	var w = traj.get("addon_w", null)
	if t < 0 or not (w is Array):
		return 1.0
	return float(w[t]) if t < w.size() else (float(w[-1]) if not w.is_empty() else 1.0)


## T889 返工（D511⑥）：附伤的攻击、魔攻两份各过各的抗性，和结算（damage_kinds.json 的 param:atk／param:mat）一致
static func _addon(traj: Dictionary, st: Dictionary, t := -1, tgt := {}) -> float:
	var ad: Dictionary = traj.get("addon", {})
	if ad.is_empty():
		return 0.0
	var f := int(traj.get("floor", 1))
	return (float(st.atk) * float(ad.get("atk", 0)) / 100.0 * pass_rate(float(tgt.get("def", 0)), f) + float(st.mat) * float(ad.get("mat", 0)) / 100.0 * pass_rate(float(tgt.get("mdf", 0)), f)) * _addon_w(traj, t)


## 某招最早施放的回合（0 起）；没施放返回 -1。附伤上身概率不降，最早回合就是附伤最少的一次
static func _first_use(traj: Dictionary, skill: String) -> int:
	var first := -1
	for u in traj.get("uses", []):
		if str(u.skill) != skill:
			continue
		var pt: Array = u.get("per_turn", [])
		for t in pt.size():
			if float(pt[t]) > 0.0:
				if first < 0 or t < first:
					first = t
				break
	return first


## 一次选中（整招对这一人，所有段）的期望实扣：招直伤 ＋ 附伤（t＝第几回合，0 起；附伤按那回合已上身概率，t<0 按已上身）
## D437（Kyo 12-16）：轮回困难附伤不改，维持按每命中一段触发（撤掉 cast_target 新机制提案）；双攻 stat=="atk_mat" 按物魔比拆成两部分各过对应防。
static func hit_damage(traj: Dictionary, sk: Dictionary, x: int, tgt: Dictionary, power_override := -1, t := -1) -> float:
	var st := stats_of(x, int(traj.get("phi_atk", 50)))
	var stat_name := str(sk.get("stat", "atk"))
	var hit := str(sk.get("hit", "phys"))
	# T889（D511）：抗性和承伤率都按这招归的类型取（res：physical／magical／mixed／true），必中只管躲不掉；没给 res 的手搭轨迹按命中、再按主属性
	var res := str(sk.get("res", "true" if hit == "true" else ("mixed" if stat_name == "atk_mat" else str({"phys": "physical", "mag": "magical"}.get(hit, "magical" if stat_name == "mat" else "physical")))))
	var f := int(traj.get("floor", 1))
	var tp := float(tgt.get("take_phys", 100)) / 100.0
	var tm := float(tgt.get("take_mag", 100)) / 100.0
	var power := float(power_override if power_override >= 0 else int(sk.get("power", 0)))
	var hitp := float(tgt.get("hit", 100)) / 100.0
	var main := 0.0
	if stat_name == "atk_mat":
		var phi := float(traj.get("phi_atk", 50)) / 100.0
		var a1 := float(st.get("atk", 0))
		var a2 := float(st.get("mat", 0))
		var k1 := "mdf" if res == "magical" else "def"
		var k2 := "def" if res == "physical" else "mdf"
		var pr1 := 1.0 if res == "true" else pass_rate(float(tgt.get(k1, 0)), f) * ((tm if hit == "mag" else tp) if res == "mixed" else (tm if res == "magical" else tp))
		var pr2 := 1.0 if res == "true" else pass_rate(float(tgt.get(k2, 0)), f) * ((tp if hit == "phys" else tm) if res == "mixed" else (tm if res == "magical" else tp))
		main = power / 100.0 * (phi * a1 * pr1 + (1.0 - phi) * a2 * pr2)
	else:
		var a := float(st.get(stat_name, 0))
		var mag := res == "magical" or (res == "mixed" and stat_name == "mat")
		var pr := 1.0 if res == "true" else pass_rate(float(tgt.get("mdf" if mag else "def", 0)), f) * (tm if mag else tp)
		main = power / 100.0 * a * pr
	return (main + float(sk.get("segments", 1)) * _addon(traj, st, t, tgt)) * hitp


static func _mult(u: Dictionary, t: int) -> float:
	var m = u.get("mult", null)
	return float(m[t]) / 100.0 if m is Array and t < m.size() else 1.0


## 每回合期望直伤（集火招整招不进，2.6.5 第 3 步）
static func direct_of(traj: Dictionary, x: int) -> float:
	var tot := 0.0
	var team: Array = traj.get("team", [])
	for u in traj.get("uses", []):
		var sk: Dictionary = traj.skills.get(str(u.skill), {})
		if sk.is_empty() or bool(sk.get("focus", false)):
			continue
		var pt: Array = u.get("per_turn", [])
		for t in pt.size():
			var c := float(pt[t])
			if c == 0.0:
				continue
			var s := 0.0
			for i in team.size():
				s += float(u.sel[i]) * hit_damage(traj, sk, x, team[i], -1, t)
			tot += c * _mult(u, t) * s
	return tot / float(maxi(1, int(traj.get("turns", 1))))


## 直伤下限招：轨迹里可达的非集火直伤招，施放频率最高；同频取档值低，再同取招号小
static func xmin_skill(traj: Dictionary) -> String:
	var freq := {}
	for u in traj.get("uses", []):
		var sk: Dictionary = traj.skills.get(str(u.skill), {})
		if sk.is_empty() or bool(sk.get("focus", false)) or int(sk.get("power", 0)) <= 0:
			continue
		var f := 0.0
		for c in u.get("per_turn", []):
			f += float(c)
		freq[str(u.skill)] = float(freq.get(str(u.skill), 0.0)) + f
	var best := ""
	for k in freq:
		if best == "":
			best = k
			continue
		var fa := float(freq[k])
		var fb := float(freq[best])
		var pa := int(traj.skills[k].power)
		var pb := int(traj.skills[best].power)
		if fa > fb + 1e-9 or (absf(fa - fb) <= 1e-9 and (pa < pb or (pa == pb and int(k) < int(best)))):
			best = k
	return best


## x_min：直伤下限招对参照目标单下 ≥ 目标最大生命 1% 的最小整数 x；没有直伤招取 A 的 1%（至少 1）
static func x_min_of(traj: Dictionary) -> Dictionary:
	var k := xmin_skill(traj)
	var idx := int(traj.get("focus_idx", 0))
	var tgt: Dictionary = traj.team[idx]
	if k == "":
		return {"x": maxi(1, roundi(float(traj.get("A", 0)) * float(rule("xmin_pct", 1)) / 100.0)), "skill": "", "flags": ["无直伤招"]}
	var need := float(tgt.mhp) * float(rule("xmin_pct", 1)) / 100.0
	var sk: Dictionary = traj.skills[k]
	var t0 := _first_use(traj, k)
	var f := func(x: int) -> float: return hit_damage(traj, sk, x, tgt, -1, t0)
	var r := _lower_bound(f, need, 1, maxi(1, int(traj.get("A", 1))))
	if r < 0:
		return {"x": -1, "skill": k, "flags": ["无解：直伤下限招到 2^31 也不够 1%"]}
	return {"x": r, "skill": k, "flags": []}


## 单调不降函数 f 的 lower bound：f(x) ≥ need 的最小整数 x（x ≥ lo）；hi 从 start 起翻倍，到 2^31 还不够返回 -1
static func _lower_bound(f: Callable, need: float, lo: int, start: int) -> int:
	if float(f.call(lo)) >= need:
		return lo
	var cap := int(rule("x_hi_cap", 2147483648))
	var hi := maxi(lo + 1, start)
	while float(f.call(hi)) < need:
		if hi >= cap:
			return -1
		hi = mini(cap, hi * 2)
	var a := lo
	var b := hi
	while b - a > 1:
		var m := a + (b - a) / 2
		if float(f.call(m)) >= need:
			b = m
		else:
			a = m
	return b


## 反解 x（2.6.5 第 3 步）：直伤(x) ≥ 目标 的最小整数 x；目标 ≤ 直伤(x_min) 取 x_min；误差超 1% 只标不改
static func solve_x(traj: Dictionary, target: float, x_min: int) -> Dictionary:
	var flags: Array = []
	var f := func(x: int) -> float: return direct_of(traj, x)
	var d_min := float(f.call(x_min))
	if target <= d_min:
		var big := float(f.call(maxi(x_min * 2, x_min + 1000)))
		if absf(big - d_min) <= 1e-9:
			flags.append("直伤与 x 无关")
		return {"x": x_min, "direct": d_min, "err_pct": 0.0 if target <= 0.0 else (d_min - target) / target * 100.0, "flags": flags, "at_min": true}
	var x := _lower_bound(f, target, x_min, maxi(x_min, int(traj.get("A", x_min))))
	if x < 0:
		return {"x": -1, "direct": -1.0, "err_pct": 0.0, "flags": ["无解：x 翻到 2^31 直伤仍不够"], "at_min": false}
	var d := float(f.call(x))
	var err := (d - target) / target * 100.0
	if err > float(rule("x_err_pct", 1)):
		flags.append("误差：%.2f%%（整数台阶）" % err)
	return {"x": x, "direct": d, "err_pct": err, "flags": flags, "at_min": false}


## 机制额度·持续伤害（已是生命%）：pct% × Σ各人最大生命 × 平均已上身概率。
## p_turn[i][t]：第 t 回合第 i 人被挂上的概率（永久状态），已上身概率 1−Π(1−p)；每回合末扣一次
static func mech_dot(pct: int, team: Array, p_turn: Array, turns: int) -> float:
	var tot := 0.0
	for v in mech_dot_turns(pct, team, p_turn, turns):
		tot += float(v)
	return tot / float(maxi(1, turns))


## 逐回合：第 t 回合末这一项持续伤害对全队的期望实扣（R1 P1-2 整回合明细用；mech_dot＝它的回合平均）
static func mech_dot_turns(pct: int, team: Array, p_turn: Array, turns: int) -> Array:
	var per := _zeros(turns)
	for i in team.size():
		var miss := 1.0
		for t in turns:
			var p := float(p_turn[i][t]) if t < p_turn[i].size() else 0.0
			miss *= 1.0 - clampf(p, 0.0, 1.0)
			per[t] += float(pct) / 100.0 * float(team[i].mhp) * (1.0 - miss)
	return per


## 机制额度·D248 集火预留：每次实扣 40% 目标最大生命（定值，和 x 无关）× 整场期望次数 ÷ 目标回合
static func mech_focus_reserve(target_mhp: float, casts: float, turns: int, pct := -1) -> float:
	var p := float(pct if pct >= 0 else int(rule("focus_pct", 40)))
	return p / 100.0 * target_mhp * casts / float(maxi(1, turns))


## E4（D299）：吸血按施放者每回合最大生命百分比封顶（纯函数；具体比例未定时返回 -1 表示待定）
static func lifesteal_turn_cap(caster_mhp: float, cap_pct) -> float:
	if cap_pct == null or not (cap_pct is int or cap_pct is float):
		return -1.0
	return floorf(maxf(0.0, caster_mhp) * clampf(float(cap_pct), 0.0, 100.0) / 100.0)


## E4（§4.4）：生命% 机制招单次施放对全队期望实扣占单人生命的等效系数（一次施放对同一目标封顶 cap_pct%）
## 返回按每名目标的期望实扣百分比（小数，如 0.20）；随机多目标可重复点名时严格不超过「至少被选中一次概率 × cap_pct%」。
static func mech_hp_target_pct(rate_pct: int, cap_pct: int, scope: int, nt: int) -> float:
	if nt <= 0 or rate_pct <= 0 or cap_pct <= 0:
		return 0.0
	var r := float(mini(rate_pct, cap_pct)) / 100.0
	var c := float(cap_pct) / 100.0
	match scope:
		1:
			return r / float(nt)
		2:
			return r
		3, 4, 5, 6:
			var k := scope - 2
			var p_hit_once := 1.0 - pow(1.0 - 1.0 / float(nt), float(k))
			return minf(float(k) / float(nt) * r, p_hit_once * c)
		_:
			return 0.0


## D248 集火系数 m（2.6.5 第 4 步）：x 定了以后，最小整数% m 使「招直伤(m, x)＋同招附伤(x)」对目标实扣 ≥ 40% 最大生命；附伤已够取 1 标超额
static func focus_m(traj: Dictionary, skill: String, x: int, pct := -1) -> Dictionary:
	var sk: Dictionary = traj.skills[skill]
	var tgt: Dictionary = traj.team[int(traj.get("focus_idx", 0))]
	var need := float(pct if pct >= 0 else int(rule("focus_pct", 40))) / 100.0 * float(tgt.mhp)
	var t0 := _first_use(traj, skill)   # R2：每次集火都要够 40%，按附伤最少（最早）的那次算
	var add := hit_damage(traj, sk, x, tgt, 0, t0)
	if add >= need:
		return {"m": 1, "addon": add, "flags": ["超额：同招附伤一项已 ≥40%"]}
	var unit := hit_damage(traj, sk, x, tgt, 100, t0) - add   # m＝100% 时的招直伤
	if unit <= 0.0:
		return {"m": -1, "addon": add, "flags": ["无解：集火招直伤恒 0"]}
	var m := ceili((need - add) / unit * 100.0 - 1e-6)
	var flags: Array = []
	var fin := int(table().get("skill_grades", {}).get("finisher", 400))
	if m > fin:
		flags.append("集火系数 %d%% 超出终结档 %d 的 %d 倍" % [m, fin, m / fin])
	return {"m": m, "addon": add, "flags": flags}


## 整招集中打一人占目标最大生命%（2.6.6；随机目标按全部点到同一人）
static func burst_of(traj: Dictionary, skill: String, x: int) -> float:
	var sk: Dictionary = traj.skills[skill]
	var tgt: Dictionary = traj.team[int(traj.get("focus_idx", 0))]
	var best := -1.0
	for u in traj.get("uses", []):
		if str(u.skill) == skill:
			var pt: Array = u.get("per_turn", [])
			for t in pt.size():
				if float(pt[t]) > 0.0:
					best = maxf(best, hit_damage(traj, sk, x, tgt, -1, t) * _mult(u, t))
	if best < 0.0:
		best = hit_damage(traj, sk, x, tgt)
	return float(sk.get("conc", 1)) * best / float(tgt.mhp) * 100.0


## 攻取 x 时哪些招整招集中打一人超过单次封顶（集火招另按 40% 解、不算）
static func _over_cap(traj: Dictionary, x: int, cap: float, exempt: Array) -> Array:
	return traj.skills.keys().filter(func(k):
		var sk: Dictionary = traj.skills[k]
		return not bool(sk.get("focus", false)) and not k in exempt and int(sk.get("power", 0)) > 0 and burst_of(traj, k, x) > cap + 1e-9)


## 整回合（R1 P1-2）：逐回合伤害明细＝直伤＋D248 集火（用解出的 m，整招只打集火目标）＋机制 mech_turn[t]；
## 返回最重那一回合 ÷ E 和逐回合明细 per_turn（组、全场按回合相加用）
static func turn_burst(traj: Dictionary, x: int, mech_turn := [], e_total := -1.0, focus_ms := {}) -> Dictionary:
	var team: Array = traj.get("team", [])
	var e := e_total
	if e <= 0.0:
		e = 0.0
		for m in team:
			e += float(m.mhp)
	var n := int(traj.get("turns", 1))
	var per: Array = []
	for t in n:
		per.append(float(mech_turn[t]) if t < mech_turn.size() else 0.0)
	var fi := int(traj.get("focus_idx", 0))
	for u in traj.get("uses", []):
		var sk: Dictionary = traj.skills.get(str(u.skill), {})
		if sk.is_empty():
			continue
		var pt: Array = u.get("per_turn", [])
		for t in mini(n, pt.size()):
			if float(pt[t]) == 0.0:
				continue
			var s := 0.0
			if bool(sk.get("focus", false)):
				s = hit_damage(traj, sk, x, team[fi], int(focus_ms.get(str(u.skill), 0)), t)
			else:
				for i in team.size():
					s += float(u.sel[i]) * hit_damage(traj, sk, x, team[i], -1, t)
			per[t] += float(pt[t]) * _mult(u, t) * s
	var best := 0
	for t in n:
		if per[t] > per[best]:
			best = t
	return {"turn": best + 1, "pct": per[best] / maxf(1e-9, e) * 100.0 if n > 0 else 0.0, "per_turn": per}


## 一名成员的出伤全流程（2.6.5 第 2～4 步＋2.6.6）：
##   out: 这名成员每回合出伤份额；mech: 每回合机制额度 M(e)（已含召唤出伤预留）；caps: [整招上限%, 整回合上限%]
## 返回 x、物攻魔攻、集火系数、被单次封顶卡住的缺口 short（空＝做满了）、各种标记
## group_mode（影子按组解时传 true）：机制 80% 与整回合上限改由组级判（2.6.5 第 2 步 2.／4.），成员只出逐回合明细
static func solve_member(traj: Dictionary, out: float, mech: float, caps: Array, exempt := [], mech_turn := [], e_total := -1.0, group_mode := false) -> Dictionary:
	var flags: Array = []
	var xm := x_min_of(traj)
	flags.append_array(xm.flags)
	if int(xm.x) < 0:
		return {"x": -1, "flags": flags}
	var target := out - mech
	if not group_mode and out > 0.0 and mech >= out * float(rule("mech_over_pct", 80)) / 100.0:
		flags.append("机制超预算：M %.0f ≥ 出伤 %.0f 的 %d%%" % [mech, out, int(rule("mech_over_pct", 80))])
	var sx := solve_x(traj, target, int(xm.x))
	if bool(sx.get("at_min", false)) and target <= float(sx.get("direct", 0.0)):
		flags.append("直伤取下限 x_min")
	# 单次封顶优先（2026-12-23 定，取代 2.6.6 的「压倍率、抬攻、迭代」）：攻停在没有一招单次超封顶的最大处，招不动；差的份额记进 short，逐只补出手
	var cap1 := float(caps[0]) if caps.size() > 0 else 1e9
	var short := {}
	var top := int(sx.x) if int(sx.x) > 0 else int(rule("x_hi_cap", 2147483648))
	var over := _over_cap(traj, top, cap1, exempt)
	if not over.is_empty():
		var x := int(xm.x)
		var still := _over_cap(traj, x, cap1, exempt)
		if still.is_empty():
			var hi := top
			while hi - x > 1:
				var mid := x + (hi - x) / 2
				var ov := _over_cap(traj, mid, cap1, exempt)
				if ov.is_empty():
					x = mid
				else:
					hi = mid
					over = ov
		else:
			flags.append("超额：攻取下限 x_min，整招集中 %s 仍超 %d%%" % [str(still), int(cap1)])
		var d := direct_of(traj, x)
		sx = {"x": x, "direct": d, "err_pct": (d - target) / target * 100.0 if target > 0.0 else 0.0, "flags": [], "at_min": x == int(xm.x)}
		if d < target:
			short = {"skills": over, "direct": d, "target": target, "out": out}
			flags.append("做不满：单次封顶 %d%% 卡住 %s，直伤只到要的 %.0f%%" % [int(cap1), str(over), d / target * 100.0])
	flags.append_array(sx.flags)
	var res := {"x": sx.x, "x_min": xm.x, "x_min_skill": xm.skill, "direct": sx.get("direct", 0.0), "target": target, "mech": mech,
		"err_pct": sx.get("err_pct", 0.0), "short": short, "flags": flags, "at_min": bool(sx.get("at_min", false))}
	if int(sx.x) > 0:
		var st := stats_of(int(sx.x), int(traj.get("phi_atk", 50)))
		res["atk"] = st.atk
		res["mat"] = st.mat
		var ms := {}
		for k in traj.skills:
			if bool(traj.skills[k].get("focus", false)):
				var fm := focus_m(traj, k, int(sx.x))
				res["focus_" + k] = fm
				flags.append_array(fm.flags)
				ms[k] = maxi(0, int(fm.m))
		var tb := turn_burst(traj, int(sx.x), mech_turn, e_total, ms)
		res["turn_burst"] = tb.pct
		res["turn_detail"] = tb.per_turn
		if not group_mode and caps.size() > 1 and tb.pct > float(caps[1]) + 1e-9:
			flags.append("超额：最重一回合（第 %d 回合）%.1f%% E ＞ %d%%" % [tb.turn, tb.pct, int(caps[1])])
	return res


# ======================= 认档（3.4） =======================

static func _tags(name: String) -> Array:
	if _tag_re == null:
		_tag_re = RegEx.create_from_string("【([^】]+)】")
	var out: Array = []
	for m in _tag_re.search_all(name):
		out.append(m.get_string(1))
	return out


## 名字前缀 → 战斗档（多个按优先级取一个）、修饰、标记
static func tier_of_name(name: String, is_boss_id := false) -> Dictionary:
	var pre: Dictionary = table().get("prefixes", {})
	var pri: Array = table().get("priority", [])
	var pm: Dictionary = table().get("prefix_modifiers", {})
	var unchecked: Array = table().get("prefix_unchecked", [])
	var best := ""
	var mods: Array = []
	var flags: Array = []
	var unknown: Array = []
	for tag in _tags(name):
		if pm.has(tag):
			mods.append(str(pm[tag]))
		if tag in unchecked:
			flags.append("前缀「%s」入口启封守卫没核" % tag)
		if not pre.has(tag):
			unknown.append(tag)
			continue
		var t := str(pre[tag])
		if best == "" or pri.find(t) < pri.find(best):
			best = t
	if best == "" and is_boss_id:
		best = "boss"
	if best == "":
		if not unknown.is_empty():
			flags.append("认不出档：前缀 %s，按杂兵算" % str(unknown))
		best = "minion"
	return {"tier": best, "mods": mods, "flags": flags}


# ======================= 影子（BattleLogic.setup 末尾调） =======================

## 影子模式入口：关着、或不是启封档就第一句返回（西游档、发行空壳都走这里）
static func shadow_of(logic, s: XState) -> void:
	if not ENABLED or not XTianqi.active(s):
		return
	var rep := shadow_report(logic, s)
	last_report = rep
	if REPORT_PATH != "":
		var f := FileAccess.open(REPORT_PATH, FileAccess.READ_WRITE if FileAccess.file_exists(REPORT_PATH) else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			f.store_line(JSON.stringify(rep))


static func _floor_of(logic, s: XState) -> int:
	return int(floor_info(logic, s).floor)


const LINE_ALIEN := {"war": XTianqiWarAlien.META, "famine": XTianqiFamineAlien.META, "plague": XTianqiPlagueAlien.META, "death": XTianqiDeathAlien.META}


## 这场按哪一层、哪一档算（D505、D506、D509）：读 enemy_line.json 的 floor_by，先后见表里 _note。
## 返回 {floor, tier（"" ＝照名字认档）, src（按哪条定的）, excluded（非空＝不铺数的原因）}
static func floor_info(logic, s: XState) -> Dictionary:
	var fb: Dictionary = table().get("floor_by", {})
	var troop := int(logic.troop_id)
	var out := {"floor": 0, "tier": "", "src": "", "excluded": ""}
	var ex: Dictionary = fb.get("excluded", {})
	if (ex.get("troops", []) as Array).any(func(t): return int(t) == troop):
		out.excluded = "%s：%s" % [str(ex.get("ref", "")), str(ex.get("reason", ""))]
	# 七印要先认：第三场借的就是守层者的敌群号。七印书卷（enemy_only）只是借规则，场子还是原来那场，不算七印
	var qf := XTianqiQiyinRule.fight(logic)
	var seal := str(qf.get("seal", ""))
	if fb.get("seals", {}).has(seal) and not bool(qf.get("enemy_only", false)):
		return out.merged({"floor": int(fb.seals[seal]), "src": "seal"}, true)
	var g := XGuardianRework.troop_floor(logic)
	if g > 0:
		return out.merged({"floor": g, "src": "guardian"}, true)
	if XGuardianRework.xinmo_on(logic):   # 闭关心魔跟参照的守层者；901 也是张三丰的突破战，靠这一句分开
		for e in logic.enemies:
			var xf := XGuardianRework.xinmo_floor(e)
			if xf > 0:
				return out.merged({"floor": xf, "tier": "guardian", "src": "xinmo"}, true)
	var tr: Dictionary = fb.get("troops", {}).get(str(troop), {})
	if not tr.is_empty():
		return out.merged({"floor": int(tr.floor), "tier": str(tr.get("tier", "")), "src": "troop"}, true)
	var br: Dictionary = fb.get("breaks", {}).get(str(troop), {})
	if not br.is_empty():
		# 同一敌群有几个等级的挑战：取本人等级够得着的最高一级；没有本人（单测、量数）取最低一级
		var lv := int(br.levels[0])
		var aid := int(br.get("actor", 0))
		if aid > 0 and s.actors.has(aid):
			for v in br.levels:
				if int(v) <= int(s.actors[aid].level):
					lv = maxi(lv, int(v))
		return out.merged({"floor": level_floor(lv), "tier": str(br.get("tier", "")), "src": "level"}, true)
	var tt: Dictionary = fb.get("trial_troops", {})
	if (tt.get("troops", []) as Array).any(func(t): return int(t) == troop):
		return out.merged({"floor": clampi(XTianqi.cleared_floors(s), 1, 36), "tier": str(tt.get("tier", "")), "src": "trial"}, true)
	var pm: Dictionary = {}   # 骑士线剧情战单独写层，不跟着借来的地图变
	for k in LINE_ALIEN:
		if logic.has_meta(LINE_ALIEN[k]):
			pm = fb.get("presets", {}).get(k, {}).get(str(logic.get_meta(LINE_ALIEN[k]).get("preset", "")), {})
	if not pm.is_empty():
		return out.merged({"floor": int(pm.floor), "src": "preset"}, true)
	var mp: Dictionary = fb.get("maps", {}).get(str(int(s.map_id)), {})
	if not mp.is_empty():
		return out.merged({"floor": int(mp.floor), "src": "map"}, true)
	return out.merged({"floor": XTianqiSegAlien.floor_of(s), "src": "map_name" if XDungeon.map_floor(int(s.map_id)) > 0 else "progress"}, true)


## T928（D509，Kyo 12-23 点过的表）：floor_by.maps 里的图在启封按固定层算，血量、元素、掉落、金钱、异化、成长都从 XDungeon.map_floor
## 取这一处。原来这些图沿地图树找不到层号，落到爬塔进度；勇者之塔三张名字带「一层」「二层」「三层」，被当成塔的 1～3 层。
## 西游档、不在表里的图返回 0
static func fixed_floor(map_id: int) -> int:
	if not XTianqi.active(XState.current):
		return 0
	return int(table().get("floor_by", {}).get("maps", {}).get(str(map_id), {}).get("floor", 0))


## 正在打的这一场单独定的层 {map, floor}；空＝跟地图
static var _fight := {}
## 刚打完的那一场单独定的层（fight_end 留下，下一场开战清掉）：全灭画面在收场之后才画，问它（XSkin2C.gameover_summary）
static var _last_fight := {}


## BattleLogic.setup 里（各线预设异化认完之后、按段异化之前）：固定层表的图上，D505／D506 另定了层的场次记下那一层
static func fight_begin(logic, s: XState) -> void:
	_fight = {}
	_last_fight = {}
	if s == null or not XTianqi.active(s):
		return
	var top := XTianqiSummit.battle_floor(logic, s)  # T1016：鸿钧、影子、决战、生存战按这一场是谁定层，不看人在哪张图
	if top > 0:
		_fight = {"map": int(s.map_id), "floor": top}
		return
	if fixed_floor(int(s.map_id)) <= 0:
		return
	var fi := floor_info(logic, s)
	if str(fi.src) in ["troop", "level", "trial", "preset", "seal", "xinmo"] and int(fi.floor) > 0:
		_fight = {"map": int(s.map_id), "floor": int(fi.floor)}


static func fight_end() -> void:
	if not _fight.is_empty():  # 收场可能跑两遍，第二遍不冲掉
		_last_fight = _fight
	_fight = {}


## 刚打完的那一场单独定的层；没单独定、人换了图给 0
static func last_floor(map_id: int) -> int:
	return int(_last_fight.floor) if not _last_fight.is_empty() and int(_last_fight.map) == map_id else 0


static func fight_floor(map_id: int) -> int:
	return int(_fight.floor) if not _fight.is_empty() and int(_fight.map) == map_id else 0


## 角色等级 → 等级上限第一次够得着它的那层
static func level_floor(lv: int) -> int:
	var rows: Array = table().get("floor_by", {}).get("level_floor", [])
	for r in rows:
		if int(r[1]) >= lv:
			return int(r[0])
	return int(rows[-1][0]) if not rows.is_empty() else 0


static func base_of(f: int, dkey: String) -> Dictionary:
	var src: Dictionary = BASE_OVERRIDE if not BASE_OVERRIDE.is_empty() else table().get("base_line", {})
	var b = src.get(str(f), {}).get(dkey, {})
	return b if b is Dictionary else {}


## 七印首领的敌人号（不是七印首领战 -1）
static func _seal_boss(logic, fi: Dictionary) -> int:
	if str(fi.src) != "seal":
		return -1
	var qf := XTianqiQiyinRule.fight(logic)
	return int(XTianqiQiyin.seal_info(str(qf.seal)).get("boss", {}).get("enemy", -1)) if bool(qf.get("boss", false)) else -1


## 这只算哪一档 {tier, mods, flags}（影子和生效层同一份）。seal：[七印首领号]，用天外首领档，同场其余一律精英，同名的只认第一只（认过改成 -1）
static func tier_of(e: XEnemy, fi: Dictionary, seal: Array) -> Dictionary:
	var td := tier_of_name(str(e.data().get("name", "")), XTianqiCombat.boss_or(e, XEnemy.boss_id(e.enemy_id)))
	if str(fi.tier) != "":
		td = {"tier": str(fi.tier), "mods": td.mods, "flags": td.flags}
	if str(fi.src) == "seal":
		td = {"tier": "outer" if e.enemy_id == int(seal[0]) else "elite", "mods": td.mods, "flags": td.flags}
		if e.enemy_id == int(seal[0]):
			seal[0] = -1
	var ee_tab: Dictionary = table().get("mechanics", {}).get("easter_egg_excluded", {})
	if ee_tab.has(str(e.enemy_id)):
		var ee_info: Dictionary = ee_tab[str(e.enemy_id)]
		return {"tier": "horseman", "mods": [], "flags": ["彩蛋首领排除统一线（%s：%s）" % [str(ee_info.get("ref", "D436")), str(ee_info.get("reason", "彩蛋不改"))]]}
	if not e.horseman.is_empty() and str(fi.src) != "seal":   # 七印首领也用这个字段记换算，但它要按揭印层出数（D505）
		return {"tier": "horseman", "mods": [], "flags": ["特殊战（骑士／鸿钧／影子等）第一轮不进线"]}
	return td


## 只读：算这一场的新旧对照与待判清单（不改任何敌人）
static func shadow_report(logic, s: XState) -> Dictionary:
	var fi := floor_info(logic, s)
	var f := int(fi.floor)
	var dkey := str(s.flags.get("tianqi", {}).get("difficulty", ""))
	var rep := {"troop": int(logic.troop_id), "floor": f, "difficulty": dkey, "enemies": [], "groups": [], "pending": []}
	var pend: Array = rep.pending
	rep["floor_src"] = str(fi.src)
	if str(fi.excluded) != "":
		rep["skipped"] = str(fi.excluded)
		return rep
	if f <= 0:
		pend.append({"idx": -1, "what": "认不出这场所在层（地图层与修行进度层都是 0），不出新值"})
		return rep
	if PILOT_ONLY and not (f in table().get("pilot_floors", []).map(func(v): return int(v))):
		rep["skipped"] = "非试点层"
		return rep
	# 旧值（现行全部重标之后的实际数值）＋认档
	var rows: Array = []
	var guard_troop := str(fi.src) == "guardian"
	var seal := [_seal_boss(logic, fi)]
	for i in logic.enemies.size():
		var e: XEnemy = logic.enemies[i]
		var old := {}
		for p in 8:
			old[PARAM_KEYS[p]] = roundi(e.param(p))
		var nm := str(e.data().get("name", ""))
		var td := tier_of(e, fi, seal)
		var row := {"idx": i, "id": e.enemy_id, "name": nm, "hidden": e.hidden, "tier": td.tier, "mods": td.mods, "old": old, "new": null, "flags": td.flags.duplicate()}
		for fl in td.flags:
			pend.append({"idx": i, "what": fl})
		rows.append(row)
	rep.enemies = rows
	# R1 P2-2：Q／R 换算用艰险 H／E 起点；逐人参考队、A、G、S、L 用本档实量（2.2「五档都实量」、2.6.1）
	var base_j := base_of(f, "jianxian")
	var base := base_of(f, dkey)
	var q := coef("Q", dkey, f)
	var r := coef("R", dkey, f)
	var w := w_of(dkey)
	var n := n_of(dkey)
	if base_j.is_empty():
		pend.append({"idx": -1, "what": "基准线未量（E2）：%d 层艰险 base_line 缺，新值不出" % f})
		return rep
	if base.is_empty():
		pend.append({"idx": -1, "what": "基准线未量（E2）：%d 层本档（%s）base_line 缺，新值不出" % [f, dkey]})
		return rep
	var direct_e = table().get("difficulty", {}).get("floor_overrides", {}).get(str(f), {}).get(dkey, {}).get("E_direct", null)
	if direct_e != null and not ((direct_e is int or direct_e is float) and float(direct_e) > 0.0):
		pend.append({"idx": -1, "what": "直接实量 E_direct＝%s 无效（要正整数），新值不出" % str(direct_e)})
		return rep
	if q < 0 or (direct_e == null and r < 0) or w <= 0 or n <= 0:
		pend.append({"idx": -1, "what": "难度系数未量（E2）：%s Q=%d R=%d W=%d N=%d" % [dkey, q, r, w, n]})
		return rep
	var h := float(base_j.get("H", 0))
	var e_j := float(base_j.get("E", 0))
	var u: float
	var e_now: float
	if direct_e != null:
		# 直接实量分支：U ＝ E本档实量 × W ÷ 100 ÷ N，不要 R
		u = unit_out_direct(float(direct_e), w, n)
		e_now = float(direct_e)
		rep["branch"] = "direct"
	else:
		u = unit_out(e_j, r, w, n)
		e_now = e_j * float(r) / 100.0
		rep["branch"] = "seg_r"
	rep["U"] = u
	rep["E_now"] = e_now
	# 分组
	var groups := _make_groups(rows, guard_troop, dkey, f, base, h, q, u, pend)
	rep.groups = groups
	# 组内分、耐久、出伤
	for g in groups:
		_solve_group(logic, g, rows, f, dkey, base, n, pend, e_now)
	_aggregate(rep, rows, groups, n, e_now, pend)
	return rep


## R1 P1-2：组、全场按回合归并（2.6.5 第 2 步 2.／3.／4.、2.6.6）。
## 组 ΣM ≥ Σout×80% → 整组「机制超预算」；成员取 x_min 的超出量记进组；组的最重一回合照本组档的整回合上限判；
## 全场最重一回合 ÷ E本档，超过在场最高档的整回合上限记「超额」。有成员没出明细的组／全场只报「合计不全」，不判。
static func _aggregate(rep: Dictionary, rows: Array, groups: Array, n: int, e_now: float, pend: Array) -> void:
	var field := _zeros(n)
	var field_ok := true
	var top_cap := -1
	var top_rank := 999
	var pri: Array = table().get("priority", [])
	for g in groups:
		var tk := _tier_key(str(g.tier))
		var caps: Array = table().get("tiers", {}).get(tk, {}).get("burst", [100, 100])
		var rank := pri.find(tk)
		if rank >= 0 and rank < top_rank:
			top_rank = rank
			top_cap = int(caps[1])
		var per := _zeros(n)
		var ok := true
		var sm := 0.0
		var so := 0.0
		var over := 0.0
		var at_min: Array = []
		for i in g.members:
			var row: Dictionary = rows[i]
			if not row.has("turn_detail"):
				ok = false
				continue
			sm += float(row.mech)
			so += float(row.out)
			if bool(row.get("at_min", false)):
				at_min.append(i)
				over += maxf(0.0, float(row.direct) - float(row.target))
			for t in n:
				per[t] += float(row.turn_detail[t]) if t < row.turn_detail.size() else 0.0
		g["mech_sum"] = sm
		g["out_sum"] = so
		g["xmin_over"] = over
		if not ok:
			field_ok = false
			pend.append({"idx": -1, "what": "组「%s」有成员没出新值，组整回合与机制额度合计不全，不判" % str(g.tier)})
			continue
		var mech_over := so > 0.0 and sm >= so * float(rule("mech_over_pct", 80)) / 100.0
		g["mech_over"] = mech_over
		if mech_over:
			pend.append({"idx": -1, "what": "机制超预算（组「%s」）：ΣM %.0f ≥ Σ出伤 %.0f 的 %d%%；成员取下限超出 %.0f" % [str(g.tier), sm, so, int(rule("mech_over_pct", 80)), over]})
		elif not at_min.is_empty():
			pend.append({"idx": -1, "what": "组「%s」没超预算但成员 %s 直伤取下限 x_min，超出 %.0f" % [str(g.tier), str(at_min), over]})
		var best := 0
		for t in n:
			if per[t] > per[best]:
				best = t
		var pct: float = float(per[best]) / maxf(1e-9, e_now) * 100.0 if n > 0 else 0.0
		g["turn_detail"] = per
		g["turn_burst"] = {"turn": best + 1, "pct": pct, "cap": int(caps[1])}
		if pct > float(caps[1]) + 1e-9:
			pend.append({"idx": -1, "what": "超额：组「%s」最重一回合（第 %d 回合）%.1f%% E本档 ＞ %d%%" % [str(g.tier), best + 1, pct, int(caps[1])]})
		for t in n:
			field[t] += per[t]
	if groups.is_empty():
		return
	if not field_ok:
		rep["field"] = {"incomplete": true}
		pend.append({"idx": -1, "what": "全场整回合合计不全（有组没出明细），不判"})
		return
	var fb := 0
	for t in n:
		if field[t] > field[fb]:
			fb = t
	var fpct: float = float(field[fb]) / maxf(1e-9, e_now) * 100.0 if n > 0 else 0.0
	rep["field"] = {"turn": fb + 1, "pct": fpct, "cap": top_cap, "per_turn": field}
	if top_cap > 0 and fpct > float(top_cap) + 1e-9:
		pend.append({"idx": -1, "what": "超额：全场最重一回合（第 %d 回合）%.1f%% E本档 ＞ 在场最高档上限 %d%%" % [fb + 1, fpct, top_cap]})


static func _tier_key(t: String) -> String:
	return "elite" if t == "retinue" else t


static func _make_groups(rows: Array, guard_troop: bool, dkey: String, f: int, base: Dictionary, h: float, q: int, u: float, pend: Array) -> Array:
	var groups: Array = []
	var minion: Array = []
	var minion_tier := "minion"
	var guard_idx := -1
	var retinue: Array = []
	for row in rows:
		var t := str(row.tier)
		if t == "horseman":
			continue
		if t == "guardian" and guard_troop and guard_idx < 0:
			guard_idx = int(row.idx)
		elif guard_troop:
			retinue.append(int(row.idx))
		elif t == "minion" or t == "uncommon":
			minion.append(int(row.idx))
			if t == "uncommon":
				minion_tier = "uncommon"
		else:
			# R1 P2-1：组级修饰（亘古未有等）个体组也收
			groups.append({"kind": "individual", "tier": t, "members": [int(row.idx)], "group_mods": _group_mods([row]),
				"b_hp": group_hp(h, q, hp_turns(t, dkey)), "b_out": group_out(u, out_share(t))})
	if not minion.is_empty():
		var nn := mini(minion.size(), 5)
		var gv := 100 if nn <= 1 else int(base.get("G", {}).get(str(nn), -1))
		if gv < 0:
			pend.append({"idx": -1, "what": "群效率 G(%d,%d) 未量（E2）" % [f, nn]})
			gv = 100
		var gmods := _group_mods(minion.map(func(i): return rows[i]))
		groups.append({"kind": "minion", "tier": minion_tier, "members": minion, "group_mods": gmods,
			"b_hp": group_hp(h, q, hp_turns(minion_tier, dkey), gv), "b_out": group_out(u, out_share(minion_tier))})
	if guard_idx >= 0:
		var gh := group_hp(h, q, hp_turns("guardian", dkey))
		var go := group_out(u, out_share("guardian"))
		if not retinue.is_empty():
			var rh := 0
			var ro := 0
			for i in retinue:
				var t2 := str(rows[i].tier)
				if t2 == "guardian":
					t2 = "elite"
				rh += group_hp(h, q, hp_turns(t2, dkey))
				ro += group_out(u, out_share(t2))
			var cut := retinue_cut(gh, go, rh, ro, int(rule("retinue_cap_pct", 30)))
			gh = cut.guard_hp
			go = cut.guard_out
			groups.append({"kind": "retinue", "tier": "retinue", "members": retinue, "group_mods": _group_mods(retinue.map(func(i): return rows[i])), "b_hp": cut.ret_hp, "b_out": cut.ret_out, "capped": cut.capped})
		groups.append({"kind": "guardian", "tier": "guardian", "members": [guard_idx], "group_mods": _group_mods([rows[guard_idx]]), "b_hp": gh, "b_out": go})
	elif guard_troop and not retinue.is_empty():
		pend.append({"idx": -1, "what": "守层者那场认不出守层者本体"})
	return groups


## 行上的组级修饰（modifiers.level＝group 的才收；成员级不在这里）
static func _group_mods(rs: Array) -> Array:
	var out: Array = []
	var md: Dictionary = table().get("modifiers", {})
	for row in rs:
		for m in row.get("mods", []):
			if str(md.get(str(m), {}).get("level", "")) == "group" and not m in out:
				out.append(m)
	return out


## R1 P2-1：启封异化的成员级修饰（2.6.2 第③步、3.3）：第一轮只换生命＝各线现行加血等价整数%，出伤 100。
## 只读四线的 unit／tier_info；没认出加血倍率、或这一线还改了别的能力（狂暴全能力、瘟疫攻防、死亡借属性）的照旧报待判。
static func alien_mod(logic, e) -> Dictionary:
	var lines := [["war", XTianqiWarAlien], ["famine", XTianqiFamineAlien], ["plague", XTianqiPlagueAlien], ["death", XTianqiDeathAlien]]
	for ln in lines:
		var mod = ln[1]
		if not mod.active(logic) or not mod.is_alien(logic, e):
			continue
		var u: Dictionary = mod.unit(logic, e)
		var ti: Dictionary = mod.tier_info(str(u.get("tier", "")))
		var hp = ti.get("hp", null)
		var flags: Array = []
		if not (hp is float or hp is int) or float(hp) <= 0.0:
			return {"line": ln[0], "hp": -1, "out": 100, "flags": ["异化（%s 线 %s）加血倍率没认出，新值不出" % [ln[0], str(u.get("tier", ""))]], "block": true}
		var m := float(hp)
		var kind := str(u.get("kind", ""))
		if ln[0] == "war" and kind == "berserk":
			var ki: Dictionary = mod.kind_info(kind)
			m *= float(ki.get("mult", [1.0])[int(u.get("idx", 0))])
			flags.append("异化狂暴还乘全能力（出伤侧照旧，十.8 候选另拍板）")
		elif ln[0] == "plague":
			flags.append("瘟疫异化另改攻防（机制照旧，待验场）")
		elif ln[0] == "death":
			flags.append("死亡异化可能借属性（生命修饰按现行倍率、借来的基础待验场）")
		return {"line": ln[0], "hp": roundi(m * 100.0), "out": 100, "flags": flags, "block": false}
	return {}


static func _solve_group(logic, g: Dictionary, rows: Array, f: int, dkey: String, base: Dictionary, n: int, pend: Array, e_now := -1.0) -> void:
	var ms: Array = []
	var shapes: Dictionary = table().get("shapes", {})
	var gm_hp := 100
	var gm_out := 100
	for m in g.get("group_mods", []):
		var md: Dictionary = table().get("modifiers", {}).get(str(m), {})
		gm_hp = roundi(float(gm_hp) * float(md.get("hp", 100)) / 100.0)
		gm_out = roundi(float(gm_out) * float(md.get("out", 100)) / 100.0)
	var alien_block := {}
	for i in g.members:
		var sh: Dictionary = shapes.get(str(rows[i].id), {})
		var wdef := int(rule("head_weight", 200)) if str(rows[i].tier) == "uncommon" and str(g.kind) == "minion" else 100
		var mem := {"w": int(sh.get("weight", wdef)), "hp": int(sh.get("hp", 100)), "atk": int(sh.get("atk", 100))}
		var am := alien_mod(logic, logic.enemies[i])
		if not am.is_empty():
			rows[i]["alien"] = am
			for fl in am.flags:
				rows[i].flags.append(fl)
				pend.append({"idx": i, "what": fl})
			if bool(am.block):
				alien_block[i] = true
			else:
				mem["mod_hp"] = int(am.hp)
				mem["mod_out"] = int(am.out)
		ms.append(mem)
	var sp := split_group(int(g.b_hp), int(g.b_out), ms, gm_hp, gm_out)
	g["split"] = sp
	var team: Array = base.get("team", [])
	if team.is_empty():
		pend.append({"idx": -1, "what": "参考队逐人值未量（E2）"})
		return
	var tier_key := _tier_key(str(g.tier))
	var tdef: Dictionary = table().get("tiers", {}).get(tier_key, {})
	var caps: Array = tdef.get("burst", [100, 100])
	var e_tot := e_now
	if e_tot <= 0.0:
		e_tot = 0.0
		for m in team:
			e_tot += float(m.mhp)
	for j in g.members.size():
		var i: int = g.members[j]
		var row: Dictionary = rows[i]
		var e: XEnemy = logic.enemies[i]
		var tb := build_traj(logic, e, i, str(row.tier), f, dkey, base, n, int(sp.hp[j]))
		for fl in tb.flags:
			row.flags.append(fl)
			pend.append({"idx": i, "what": fl})
		row["pool"] = sp.hp[j]
		row["out"] = sp.out[j]
		row["e_total"] = e_tot
		row["mech_compare"] = tb.get("mech_compare", [])
		var block: Array = tb.get("block", [])
		if alien_block.has(i):
			block = block + ["异化成员修饰未认出"]
		if not block.is_empty():
			# 轨迹里有没支持的分支／阶段：不拿半条轨迹出数，这只暂不出新值（组、全场合计随之报不全）
			for why in block:
				row.flags.append(why)
				pend.append({"idx": i, "what": "待判（暂不出新值）：" + str(why)})
			continue
		var dur := durability(tb.lin)
		var mh := max_hp_of(int(sp.hp[j]), dur, float(tb.get("k_prop", 0.0)))
		var mech := float(tb.mech)
		var res := solve_member(tb.traj, float(sp.out[j]), mech, [caps[0]], [], tb.mech_turn, e_tot, true) if not tb.traj.uses.is_empty() else _no_direct(tb, float(sp.out[j]), mech)
		for fl in mh.flags + res.flags:
			row.flags.append(fl)
			pend.append({"idx": i, "what": fl})
		var r_t := r_tier(f, int(tdef.get("pass_offset", 0)))
		var sh: Dictionary = shapes.get(str(row.id), {})
		# 魔法（2.7）：不进预算、给足＝max(现值, 轨迹期望耗蓝)，状态待判
		var mmp_new := maxi(int(row.old.mmp), ceili(float(tb.get("mp_need", 0.0)) - 1e-9))
		row["new"] = {
			"mhp": mh.mhp, "mmp": mmp_new, "atk": res.get("atk", null), "mat": res.get("mat", null),
			"def": defense(f, r_t, int(sh.get("def", 100))),
			"mdf": defense(f, r_t, int(sh.get("mdf", 100))),
			"agi": roundi(float(base.get("S", 0)) * float(sh.get("speed", 100)) / 100.0),
			"luk": roundi(float(base.get("L", 0))),
		}
		row["mmp_status"] = "待判：给足（现值与轨迹期望耗蓝 %.0f 取大）" % float(tb.get("mp_need", 0.0))
		row["dur"] = dur
		row["mech"] = mech
		row["cast_sum"] = {}   # 招号 → [整场期望放几次, 每选中整招%, 每次选中几人次]（查「招太软」用）
		for us in tb.traj.uses:
			row.cast_sum[str(us.skill)] = [us.per_turn.reduce(func(acc, v): return acc + float(v), 0.0), int(tb.traj.skills[us.skill].power), us.sel.reduce(func(acc, v): return acc + float(v), 0.0)]
		row["x"] = res.get("x", -1)
		row["short"] = res.get("short", {})   # 单次封顶卡住、每回合份额做不满：{skills 卡住的招, direct 做到的直伤, target 要的直伤, out 这只的份额（含机制扣血）}
		if float(tb.get("ls_ref_pool", 0.0)) > 0.0:
			var lin2: Dictionary = tb.lin.duplicate(true)
			lin2.pool_add.append(float(tb.ls_ref_pool))
			row["mhp_if_ls_cap"] = max_hp_of(int(sp.hp[j]), durability(lin2), float(tb.get("k_prop", 0.0))).mhp
		if tb.phases.size() > 1:
			row["phases"] = []
			for q in tb.phases.size():
				row.phases.append({"id": int(tb.phase_ids[q]), "turn": int(tb.phases[q].turn), "at_pct": float(tb.phases[q].at), "mhp": roundi(float(mh.mhp) * pow(float(tb.ratio), float(q)))})
		row["focus"] = {}
		for k in res:
			if str(k).begins_with("focus_"):
				row.focus[str(k).substr(6)] = res[k].m
		row["turn_burst"] = res.get("turn_burst", null)
		if res.has("turn_detail"):
			row["turn_detail"] = res.turn_detail
			row["direct"] = float(res.get("direct", 0.0))
			row["target"] = float(res.get("target", 0.0))
			row["at_min"] = bool(res.get("at_min", false))


## 【T879】轨迹里没有出伤招：招都认得、就是不打人的（只奶队友、只给我方回满），照 2.6.5 取主攻参照 A 的 1%；
## 有招没认出来的不猜，攻不出新值
static func _no_direct(tb: Dictionary, out: float, mech: float) -> Dictionary:
	if not tb.unresolved.is_empty():
		return {"x": -1, "flags": ["轨迹空：招 %s 还没定档，攻暂不出新值" % str(tb.unresolved)]}
	var x := maxi(1, roundi(float(tb.traj.get("A", 0)) * float(rule("xmin_pct", 1)) / 100.0))
	var st := stats_of(x, int(tb.traj.get("phi_atk", 50)))
	return {"x": x, "x_min": x, "atk": st.atk, "mat": st.mat, "direct": 0.0, "target": out - mech, "at_min": true, "turn_detail": tb.mech_turn.duplicate(),
		"flags": ["无直伤招：这只不打人，攻取主攻参照的 %d%%" % int(rule("xmin_pct", 1))]}


## 覆盖表查招（4.3 覆盖顺序 ① 敌人号＋招 ② 战斗档＋招 ③ 招默认 ④ 没有）
static func override_of(enemy_id: int, tier: String, skill_id: int) -> Dictionary:
	var o := overrides()
	var a = o.get("by_enemy", {}).get(str(enemy_id), {}).get(str(skill_id), null)
	if a is Dictionary:
		return {"row": a, "level": 1}
	var grade: String = {"minion": "minion", "uncommon": "uncommon", "rare": "rare", "elite": "rare", "boss": "boss", "unseen": "unseen", "abyss": "unseen", "guardian": "guardian", "outer": "boss"}.get(tier, "minion")
	var b = o.get("by_battle_grade", {}).get(grade, {}).get(str(skill_id), null)
	if b is Dictionary:
		return {"row": b, "level": 2}
	var c = o.get("default", {}).get(str(skill_id), null)
	if c is Dictionary:
		return {"row": c, "level": 3}
	return {"row": {}, "level": 4}


## MV 回合条件：a＋b×X（b＝0 只第 a 回合）
static func _turn_ok(t: int, a: int, b: int) -> bool:
	if b == 0:
		return t == a
	return t >= a and (t - a) % b == 0


## 【R1 P1-1】事件页走查：照 MV 解释器语义走一页指令（111 条件分支／411 否则／412 结束、122 变量赋值、115 中止），
## 页内随机赋值（122 操作数 2）按等概率拆成几个「世界」各走一遍，概率相乘；页内没赋值的变量、开关读开战时存档值（只读＝现行那条路）。
## 339 强制行动按走到的概率记期望次数（四选一各 ¼、顶层 8111 单独 1 次、if／else 两侧互斥）；领域关着（XGuardianRework.domain_off）
## 照 battle_event_runner._domain_off 过滤 DOMAIN_SKILLS，公共事件照 domain_keep 只留顶层 334。
## 认不出的条件类型、循环／标签跳转、变身（336）不猜：记进 block，这只敌人暂不出新值。
## 返回 {casts: {招号: 期望次数}, heal: 期望回满比例（0～1，按公共事件顶层 334 计）, ces: [{id, p}], block: [原因], notes: [原因], filtered: [招号]}
## 【T879】carry：前面的回合页写下的变量（跨页计数用，如 16 层的回满次数）；返回里 vars 是走完后的变量（几个「世界」不一致的记 null），
## transform 是同槽变身 {to}，变身之前的回满作废（heal 只留变身后的）；条件认不出但两边都不碰战斗账的分支整段跳过
static func walk_page(list: Array, idx: int, s: XState, domain_off := false, carry := {}) -> Dictionary:
	var ctx := {"casts": {}, "heal": 0.0, "ces": [], "block": [], "notes": [], "filtered": [], "read": {}, "idx": idx, "s": s, "domain_off": domain_off, "worlds": 0, "vars": {}, "transform": {}}
	_walk(list, 0, 1.0, carry.duplicate(), {}, ctx)
	ctx.heal = minf(1.0, float(ctx.heal))  # 同一页回满两次还是满
	for id in ctx.read:
		ctx.notes.append("条件读开战时%s（只读，现行那条路）" % str(ctx.read[id]))
	return ctx


const WALK_MAX_WORLDS := 256


static func _skip_branch(list: Array, i: int) -> int:
	var ind := int(list[i].get("indent", 0))
	var j := i + 1
	while j < list.size() and int(list[j].get("indent", 0)) > ind:
		j += 1
	return j


## 会影响出伤或血量的指令：分支里一条都没有，条件认不出也不影响这只敌人的账
const WALK_CODES := [112, 113, 115, 117, 118, 119, 331, 334, 335, 336, 339, 340, 342]


## 条件分支整块（含否则）的结尾（412 或下一条同级指令）
static func _branch_end(list: Array, i: int) -> int:
	var ind := int(list[i].get("indent", 0))
	var j := i + 1
	while j < list.size() and (int(list[j].get("indent", 0)) > ind or int(list[j].get("code", 0)) == 411):
		j += 1
	return j


static func _walk_done(vars: Dictionary, ctx: Dictionary) -> void:
	for id in vars:
		ctx.vars[id] = vars[id] if not ctx.vars.has(id) or ctx.vars[id] == vars[id] else null


static func _walk(list: Array, i: int, p: float, vars: Dictionary, br: Dictionary, ctx: Dictionary) -> void:
	while i < list.size():
		var c: Dictionary = list[i]
		var code := int(c.get("code", 0))
		var ind := int(c.get("indent", 0))
		var pa: Array = c.get("parameters", [])
		match code:
			111:
				var r = _walk_cond(pa, vars, ctx)
				if r == null:
					var j := _branch_end(list, i)
					var touch := false
					for q in range(i + 1, j):
						touch = touch or int(list[q].get("code", 0)) in WALK_CODES
					if not touch:
						for q in range(i + 1, j):
							if int(list[q].get("code", 0)) == 122:
								for id in range(int(list[q].parameters[0]), int(list[q].parameters[1]) + 1):
									vars[id] = null  # 走没走进去不知道，之后读到它的条件不猜
						i = j
						continue
					_block(ctx, "条件分支类型 %d（%s）没支持" % [int(pa[0]) if not pa.is_empty() else -1, str(pa)])
					return
				br[ind] = bool(r)
				if not bool(r):
					i = _skip_branch(list, i)
					continue
			411:
				if bool(br.get(ind, true)):
					i = _skip_branch(list, i)
					continue
			122:
				var lo_id := int(pa[0])
				var hi_id := int(pa[1])
				var op := int(pa[2])
				match int(pa[3]):
					2:
						var lo := int(pa[4])
						var hi := int(pa[5])
						var cnt := hi - lo + 1
						ctx.worlds = int(ctx.worlds) + cnt
						if cnt <= 0 or int(ctx.worlds) > WALK_MAX_WORLDS:
							_block(ctx, "随机赋值 [%d,%d] 分支过多" % [lo, hi])
							return
						for v in range(lo, hi + 1):
							var v2 := vars.duplicate()
							for id in range(lo_id, hi_id + 1):
								v2[id] = _var_op(op, _walk_var(id, v2, ctx, false), float(v))
							_walk(list, i + 1, p / float(cnt), v2, br.duplicate(), ctx)
						return
					0, 1:
						var val: Variant = float(pa[4]) if int(pa[3]) == 0 else _walk_var(int(pa[4]), vars, ctx, true)
						for id in range(lo_id, hi_id + 1):
							vars[id] = null if val == null else _var_op(op, _walk_var(id, vars, ctx, false), float(val))
					_:
						for id in range(lo_id, hi_id + 1):
							vars[id] = null  # 游戏数据／脚本赋值：之后读到这个变量的条件不猜
			339:
				if int(pa[0]) == 0 and (int(pa[1]) == int(ctx.idx) or int(pa[1]) < 0):
					var sid := int(pa[2])
					if bool(ctx.domain_off) and XGuardianRework.DOMAIN_SKILLS.has(sid):
						if not sid in ctx.filtered:
							ctx.filtered.append(sid)
					else:
						ctx.casts[sid] = float(ctx.casts.get(sid, 0.0)) + p
			117:
				_walk_ce(int(pa[0]), p, ctx)
			334:
				if int(pa[0]) < 0 or int(pa[0]) == int(ctx.idx):
					ctx.heal = float(ctx.heal) + p
			336:
				if int(pa[0]) == int(ctx.idx):
					if p < 1.0 - 1e-9 or not ctx.transform.is_empty():
						_block(ctx, "同槽变身（336 → 敌人 %d）带随机条件或一页变两次没支持" % int(pa[1]))
					else:
						ctx.transform = {"to": int(pa[1])}
						ctx.heal = 0.0
			115:
				_walk_done(vars, ctx)
				return
			112, 113, 118, 119:
				_block(ctx, "循环／标签跳转（指令 %d）没支持" % code)
				return
		i += 1
	_walk_done(vars, ctx)


static func _block(ctx: Dictionary, why: String) -> void:
	if not why in ctx.block:
		ctx.block.append(why)


static func _var_op(op: int, old: Variant, v: float) -> Variant:
	if old == null:
		return null if op != 0 else v
	var o := float(old)
	match op:
		0: return v
		1: return o + v
		2: return o - v
		3: return o * v
		4: return o / v if v != 0.0 else o
		5: return fmod(o, v) if v != 0.0 else o
	return null


## 页内变量优先；页内没赋值的读开战时存档（record＝记进「读了哪些现行值」）
static func _walk_var(id: int, vars: Dictionary, ctx: Dictionary, record := true) -> Variant:
	if vars.has(id):
		return vars[id]
	var s: XState = ctx.s
	var v := s.variable(id) if s != null else 0.0
	if record:
		ctx.read["v%d" % id] = "变量 %d＝%s" % [id, str(v)]
	return v


static func _walk_cond(pa: Array, vars: Dictionary, ctx: Dictionary) -> Variant:
	if pa.is_empty():
		return null
	match int(pa[0]):
		0:
			var s: XState = ctx.s
			var on := s.switch(int(pa[1])) if s != null else false
			ctx.read["s%d" % int(pa[1])] = "开关 %d＝%s" % [int(pa[1]), "开" if on else "关"]
			return on == (int(pa[2]) == 0)
		1:
			var v1 = _walk_var(int(pa[1]), vars, ctx)
			var v2 = float(pa[3]) if int(pa[2]) == 0 else _walk_var(int(pa[3]), vars, ctx)
			if v1 == null or v2 == null:
				return null
			var a := float(v1)
			var b := float(v2)
			match int(pa[4]):
				0: return a == b
				1: return a >= b
				2: return a <= b
				3: return a > b
				4: return a < b
				5: return a != b
	return null


## 页里调的公共事件：领域关着时照 domain_keep 只留顶层 334；顶层 334（全体或本人）记回满期望，
## 公共事件里还有条件／强制／变身的不猜（进 block），别的只记一条「不进轨迹」
static func _walk_ce(ce_id: int, p: float, ctx: Dictionary) -> void:
	var lst: Array = XDB.rec("CommonEvents", ce_id).get("list", [])
	if bool(ctx.domain_off) and XGuardianRework.DOMAIN_EVENTS.has(ce_id):
		lst = XGuardianRework.domain_keep(lst)
	var heal := false
	for c in lst:
		var code := int(c.get("code", 0))
		var ind := int(c.get("indent", 0))
		var pa: Array = c.get("parameters", [])
		if code == 334 and (pa.is_empty() or int(pa[0]) < 0 or int(pa[0]) == int(ctx.idx)):
			if ind == 0:
				heal = true
			else:
				_block(ctx, "公共事件 %d 里条件回满没支持" % ce_id)
		elif code == 339 and int(pa[0]) == 0 or code == 336:
			_block(ctx, "公共事件 %d 里有强制行动／变身没支持" % ce_id)
	if heal:
		ctx.heal = float(ctx.heal) + p
	ctx.ces.append({"id": ce_id, "p": p, "heal": heal})


## 【T879】事件时间线：一只敌人整场要打掉多少血（以变身前最大生命为 100%）、哪一回合到哪条血线、每回合开头剩多少血、处在哪个阶段。
## turn_ev: [{t, heal(0～1), to(变身成谁，0＝不变)}]（回合开头）；line_ev: [{hp(%), heal, to, key}]；ratio: 变身后最大生命 ÷ 变身前（T317 开着＝1）。
## 按回合回满把战斗切成几段，每段都要在下次回满前打不死、最后一段打死：每回合要打的份额＝各段「满血 ÷ 段长」里最小的（＝在最长那段打死）。
## 返回 {pool: 整场要打的%, per: 每回合%, start: [每回合开头 {hp, phase}], line_turn: {key: 第几回合}, phases: [{to, turn, at}]}
static func timeline_of(n: int, turn_ev: Array, line_ev: Array, ratio := 1.0) -> Dictionary:
	var lines := line_ev.duplicate()
	lines.sort_custom(func(a, b): return float(a.hp) > float(b.hp) if float(a.hp) != float(b.hp) else str(a.key) < str(b.key))
	var evs := turn_ev.filter(func(e): return int(e.t) >= 1 and int(e.t) <= n)
	evs.sort_custom(func(a, b): return int(a.t) < int(b.t))
	# 血线回满／变身一共多打多少
	var pool := 0.0
	var cur := 100.0
	var mul := 1.0
	for l in lines:
		if float(l.hp) >= cur:
			continue
		pool += (cur - float(l.hp)) * mul
		cur = float(l.hp)
		if int(l.get("to", 0)) > 0:
			cur = minf(100.0, cur * mul / (mul * ratio))
			mul *= ratio
		cur += float(l.get("heal", 0.0)) * (100.0 - cur)
	pool += cur * mul
	# 按回合回满：几段里取「满血 ÷ 段长」最小的
	var prev := 1
	var m := 1.0
	var per := INF
	for e in evs:
		var full := float(e.get("heal", 0.0)) >= 1.0 - 1e-9
		if full:
			if int(e.t) > prev:
				per = minf(per, 100.0 * m / float(int(e.t) - prev))
			prev = int(e.t)
		if int(e.get("to", 0)) > 0:
			m *= ratio
	per = minf(per, 100.0 * m / float(maxi(1, n - prev + 1)))
	pool *= per * float(n) / 100.0
	per = pool / float(maxi(1, n))
	# 逐回合走一遍
	var out := {"pool": pool, "per": per, "start": [], "line_turn": {}, "phases": [{"to": 0, "turn": 1, "at": 100.0}]}
	var hp := 100.0
	var mult := 1.0
	var k := 0
	for t in range(1, n + 1):
		for e in evs:
			if int(e.t) != t:
				continue
			if int(e.get("to", 0)) > 0:
				out.phases.append({"to": int(e.to), "turn": t, "at": hp})
				hp = minf(100.0, hp / ratio)
				mult *= ratio
			hp += float(e.get("heal", 0.0)) * (100.0 - hp)
		out.start.append({"hp": hp, "phase": out.phases.size() - 1})
		var left := per
		while k < lines.size():
			var l: Dictionary = lines[k]
			var need := (hp - float(l.hp)) * mult
			if need > left + 1e-9:
				break
			left = maxf(0.0, left - maxf(0.0, need))
			hp = minf(hp, float(l.hp))
			out.line_turn[l.key] = t
			if int(l.get("to", 0)) > 0:
				out.phases.append({"to": int(l.to), "turn": t, "at": hp})
				hp = minf(100.0, hp / ratio)
				mult *= ratio
			hp += float(l.get("heal", 0.0)) * (100.0 - hp)
			k += 1
		hp = maxf(0.0, hp - left / mult)
	return out


## 追加行动（特性 61 号 0）：每回合平均多动几次（MV makeActionTimes：每条各掷一次、最多 +1）
static func extra_actions(e: XEnemy, enemy_id: int) -> float:
	var tot := 0.0
	if e != null and e.enemy_id == enemy_id:
		for v in e.action_plus_set():
			tot += clampf(float(v), 0.0, 1.0)
		return tot
	for t in XDB.rec("Enemies", enemy_id).get("traits", []):
		if int(t.code) == 61 and int(t.dataId) == 0:
			tot += clampf(float(t.value), 0.0, 1.0)
	return tot


## 从数据拼固定轨迹（只读）。常规行动：Enemies 行动表（评分窗口 max−3、权重 评分−(max−3)；条件只认 无条件／回合／血线，其余进待判）；
## 强制行动：troop 页按 walk_page 走分支（回合条件精确、血线条件按耐久账线性计划估回合）；公共事件只认顶层回满，其余进待判
static func build_traj(logic, e: XEnemy, idx: int, tier: String, f: int, dkey: String, base: Dictionary, n: int, pool: int) -> Dictionary:
	var flags: Array = []
	var block: Array = []
	var s: XState = logic.state
	var dom_off := XGuardianRework.domain_off(logic)
	var team: Array = []
	for m in base.get("team", []):
		team.append(m)
	var focus_idx := 0
	var best := INF
	for i in team.size():
		if bool(team[i].get("weak", false)):
			continue
		if float(team[i].mhp) < best:
			best = float(team[i].mhp)
			focus_idx = i
	var nt := team.size()
	var traj := {"turns": n, "floor": f, "team": team, "focus_idx": focus_idx, "A": maxi(int(base.get("A", {}).get("atk", 1)), int(base.get("A", {}).get("mat", 1))), "addon": {}, "skills": {}, "uses": []}
	var lin := {"dr": [], "pool_add": []}
	var casts := {}   # 招号 → per_turn
	var mech_items: Array = []
	# 线性血量计划（耐久账）：先看有没有血线页的回满，再按池倍数算每回合掉多少
	var troop := XDB.rec("Troops", int(logic.troop_id))
	# 每页先走一遍分支（和回合、血量无关），血线页的回满按走到的概率进池倍数
	var fires: Array = []     # [{key, t, wk}] 按回合（同回合照页序）
	var line_ev: Array = []
	var turn_ev: Array = []
	var line_wk := {}
	var said := {}
	var carry := {}
	var note := func(page_name: String, wk: Dictionary) -> void:
		for why in wk.block:
			if not said.has(page_name + why):
				said[page_name + why] = true
				block.append("%s：%s" % [page_name, why])
		for nt0 in wk.notes:
			if not said.has(page_name + nt0):
				said[page_name + nt0] = true
				flags.append("%s %s" % [page_name, nt0])
		for sid in wk.filtered:
			if not said.has(page_name + str(sid)):
				said[page_name + str(sid)] = true
				flags.append("%s 强制 %d 照现行领域守卫过滤（DOMAIN_OFF）" % [page_name, int(sid)])
	var idle := func(wk: Dictionary) -> bool: return wk.block.is_empty() and wk.casts.is_empty() and float(wk.heal) <= 0.0 and wk.transform.is_empty()
	var pages: Array = troop.get("pages", [])
	var odd := func(c: Dictionary) -> bool: return bool(c.get("actorValid", false)) or bool(c.get("switchValid", false)) or bool(c.get("turnEnding", false))
	for pi in pages.size():
		var c: Dictionary = pages[pi].get("conditions", {})
		if odd.call(c):
			var wk := walk_page(pages[pi].get("list", []), idx, s, dom_off)
			if not wk.casts.is_empty() or float(wk.heal) > 0.0 or not wk.transform.is_empty():
				block.append("troop 页 %d条件（角色／开关／回合末）没核，强制 %s 不进轨迹" % [pi + 1, str(wk.casts.keys())])
	# 回合页：按回合、页序走，写下的变量带给后面的页
	for t in range(1, n + 1):
		for pi in pages.size():
			var p: Dictionary = pages[pi]
			var c: Dictionary = p.get("conditions", {})
			if odd.call(c) or bool(c.get("enemyValid", false)) or not bool(c.get("turnValid", false)) or not _turn_ok(t, int(c.get("turnA", 0)), int(c.get("turnB", 0))):
				continue
			if int(p.get("span", 0)) == 0 and fires.any(func(x): return int(x.page) == pi):
				continue
			var wk := walk_page(p.get("list", []), idx, s, dom_off, carry)
			for id in wk.vars:
				carry[id] = wk.vars[id]
			fires.append({"page": pi, "t": t, "wk": wk})
			if idle.call(wk):
				continue
			note.call("troop 页 %d" % (pi + 1), wk)
			if float(wk.heal) > 0.0 or not wk.transform.is_empty():
				if float(wk.heal) > 0.0 and float(wk.heal) < 1.0 - 1e-9:
					block.append("troop 页 %d 第 %d 回合按几率回满没支持" % [pi + 1, t])
				turn_ev.append({"t": t, "heal": float(wk.heal), "to": int(wk.transform.get("to", 0))})
				if t == 1 and wk.transform.is_empty():
					flags.append("troop 页 %d 第 1 回合回满（满血，无效）" % (pi + 1))
	# 血线页
	for pi in pages.size():
		var c: Dictionary = pages[pi].get("conditions", {})
		if odd.call(c) or not bool(c.get("enemyValid", false)) or int(c.get("enemyIndex", -1)) != idx:
			continue
		var wk := walk_page(pages[pi].get("list", []), idx, s, dom_off, carry)
		if idle.call(wk):
			continue
		note.call("troop 页 %d" % (pi + 1), wk)
		line_wk[pi] = wk
		line_ev.append({"hp": int(c.enemyHp), "heal": float(wk.heal), "to": int(wk.transform.get("to", 0)), "key": pi})
		if float(wk.heal) > 0.0 and wk.transform.is_empty():
			flags.append("血线 %d%% 页回满（期望 %.2f 次）按池 +%.0f%% 估（待验场）" % [int(c.enemyHp), float(wk.heal), float(wk.heal) * float(100 - int(c.enemyHp))])
	# T317：变身后最大生命、攻防不跳（和变身前一样）；关着时按原数据两段生命之比
	var ratio := 1.0
	for ev in turn_ev + line_ev:
		if int(ev.to) > 0 and not XGuardianRework.TRANSFORM_ANCHOR:
			ratio = float(XDB.rec("Enemies", int(ev.to)).get("params", [1])[0]) / maxf(1.0, float(e.data().get("params", [1])[0]))
	var tl := timeline_of(n, turn_ev, line_ev, ratio)
	var pool_mult := float(tl.pool)
	if absf(pool_mult - 100.0) > 1e-9:
		lin.pool_add.append(pool_mult - 100.0)
	if turn_ev.any(func(x): return int(x.t) > 1 and float(x.heal) > 0.0):
		flags.append("第 %s 回合开头回满：按最长一段内打死，整场要打 %.0f%% 最大生命（待验场）" % [str(turn_ev.filter(func(x): return int(x.t) > 1 and float(x.heal) > 0.0).map(func(x): return int(x.t))), pool_mult])
	var phase_ids: Array = []
	for ph in tl.phases:
		phase_ids.append(e.enemy_id if int(ph.to) == 0 else int(ph.to))
		if int(ph.to) > 0:
			flags.append("第 %d 回合剩血 %.0f%% 变身成敌人 %d：同一份预算、同一个强度，变身后最大生命＝变身前 × %.0f%%（待验场）" % [int(ph.turn), float(ph.at), int(ph.to), ratio * 100.0])
	var owner := {}   # 招号 → 哪个阶段的敌人先用（查覆盖表的第 ① 级用）
	# 常规行动
	var flagged_cond := {}
	var more_said := {}
	for t in range(1, n + 1):
		var ok: Array = []
		var plan_hp := float(tl.start[t - 1].hp)
		var who := int(phase_ids[int(tl.start[t - 1].phase)])
		var data: Dictionary = e.data() if who == e.enemy_id else XDB.rec("Enemies", who)
		var acts: Array = data.get("actions", [])
		var more := extra_actions(e, who)
		if more > 0.0 and not more_said.has(who):
			more_said[who] = true
			flags.append("敌人 %d 每回合平均多动 %.2f 次（追加行动），常规招按 ×%.2f 计" % [who, more, 1.0 + more])
		for a in acts:
			var ct := int(a.get("conditionType", 0))
			var p1 := int(a.get("conditionParam1", 0))
			var p2 := int(a.get("conditionParam2", 0))
			var good := true
			match ct:
				0: good = true
				1: good = _turn_ok(t, p1, p2)
				2: good = plan_hp >= float(p1) * 100.0 and plan_hp <= float(p2) * 100.0 if p1 <= 1 and p2 <= 1 else plan_hp >= float(p1) and plan_hp <= float(p2)
				4:
					good = false
					if p1 != 1 and not flagged_cond.has("st%d" % int(a.skillId)):
						flagged_cond["st%d" % int(a.skillId)] = true
						flags.append("行动 %d 状态条件 %d 没核，按不满足" % [int(a.skillId), p1])
				3, 5: good = true
				_:
					good = false
					if not flagged_cond.has("c%d" % int(a.skillId)):
						flagged_cond["c%d" % int(a.skillId)] = true
						flags.append("行动 %d 条件类型 %d 没核，按不满足" % [int(a.skillId), ct])
			if good:
				ok.append(a)
		if ok.is_empty():
			continue
		var rmax := 0
		for a in ok:
			rmax = maxi(rmax, int(a.rating))
		var zero := rmax - 3
		var wsum := 0.0
		for a in ok:
			if int(a.rating) > zero:
				wsum += float(int(a.rating) - zero)
		for a in ok:
			if int(a.rating) > zero:
				var k := str(int(a.skillId))
				if not casts.has(k):
					casts[k] = _zeros(n)
				casts[k][t - 1] += float(int(a.rating) - zero) / wsum * (1.0 + more)
				if not owner.has(k):
					owner[k] = who
	# 强制行动（troop 页，按 walk_page 走到的期望次数）
	for pi in line_wk:
		if tl.line_turn.has(pi):
			fires.append({"page": pi, "t": int(tl.line_turn[pi]), "wk": line_wk[pi]})
	for fr in fires:
		for sid in fr.wk.casts:
			var k2 := str(sid)
			if not casts.has(k2):
				casts[k2] = _zeros(n)
			casts[k2][int(fr.t) - 1] += float(fr.wk.casts[sid])
			if not owner.has(k2):
				owner[k2] = int(fr.wk.transform.get("to", 0)) if not fr.wk.transform.is_empty() else int(phase_ids[int(tl.start[int(fr.t) - 1].phase)])
	# 招 → 轨迹技能
	var mech_state: Dictionary = table().get("mechanics", {})
	var growth_tab: Dictionary = mech_state.get("growth_skills", {})
	var ls_cfg: Dictionary = mech_state.get("lifesteal", {})
	var ls_tier_caps: Dictionary = ls_cfg.get("tier_heal_cap_pct", {})
	var mech_compare: Array = []
	# E4 R1（P2-1，§2.8）：按 affects 分项记成长招——
	# - 含 atk／mat 的成长招（6106／6056）才进逐回合出伤倍率 growth_mult；6104 只加最大生命，不乘出伤
	# - 含 mhp 的三招（6104／6106／6056）最大生命层数（封顶 max_layers）与回血一并进耐久账 lin.pool_add
	var growth_mult: Array = []
	var has_off_growth := false
	for t in n:
		growth_mult.append(100.0)
	var off_cum := 0.0
	var off_layer_pct := 12.0
	var off_max_layers := 3.0
	var mhp_cum_tot := 0.0
	var mhp_layer_pct := 12.0
	var mhp_max_layers := 3.0
	for t in n:
		var t_off_add := 0.0
		for gk in growth_tab:
			if casts.has(str(gk)):
				var c_t := float(casts[str(gk)][t])
				if c_t > 0.0:
					var ginfo: Dictionary = growth_tab[gk]
					var aff: Array = ginfo.get("affects", [])
					var lp := float(ginfo.get("layer_pct", 12))
					var ml := float(ginfo.get("max_layers", 3))
					if aff.has("atk") or aff.has("mat"):
						has_off_growth = true
						off_layer_pct = lp
						off_max_layers = ml
						t_off_add += c_t
					if aff.has("mhp"):
						mhp_layer_pct = lp
						mhp_max_layers = ml
						mhp_cum_tot += c_t
		# 施放后的下一回合起生效
		growth_mult[t] = 100.0 + minf(off_max_layers, off_cum) * off_layer_pct
		off_cum += t_off_add
	if mhp_cum_tot > 0.0:
		var mhp_layer_add := minf(mhp_max_layers, mhp_cum_tot) * mhp_layer_pct
		lin.pool_add.append(mhp_layer_add)
	for gk in growth_tab:
		if casts.has(str(gk)):
			var tot_g := 0.0
			for c_t in casts[str(gk)]:
				tot_g += float(c_t)
			if tot_g > 0.0:
				var ginfo: Dictionary = growth_tab[gk]
				var aff: Array = ginfo.get("affects", [])
				var lp_i := int(ginfo.get("layer_pct", 12))
				var ml_i := int(ginfo.get("max_layers", 3))
				var hp_add := tot_g * float(ginfo.get("heal_pct", 10))
				lin.pool_add.append(hp_add)
				var own_mhp_add := minf(float(ml_i), tot_g) * float(lp_i) if aff.has("mhp") else 0.0
				var boosts_off: bool = aff.has("atk") or aff.has("mat")
				mech_compare.append({
					"skill": int(gk), "name": str(XDB.rec("Skills", int(gk)).get("name", "")),
					"old": "原成长每层+25%%/封顶4层/回血35%%~40%%",
					"new": ("GROWTH_NERF 逐回合记账：攻魔每层+%d%%(上限%d层)进出伤，最大生命层+%.1f%%与回血+%.1f%%进耐久账" % [lp_i, ml_i, own_mhp_add, hp_add]) if boosts_off else ("GROWTH_NERF 耐久记账：仅加最大生命每层+%d%%(上限%d层，出伤不乘)，最大生命层+%.1f%%与回血+%.1f%%进耐久账" % [lp_i, ml_i, own_mhp_add, hp_add]),
					"status": "已按2.8记账(出伤+耐久)" if boosts_off else "已按2.8记账(仅耐久)"
				})
	var n_atk := 0.0
	var n_mat := 0.0
	var gp4 = XTianqiBalance.data().get("guardian_phase4", {})
	var dot_tab = gp4.get("dot_pct", {}).get(str(f), {}) if tier == "guardian" and gp4 is Dictionary else {}
	var p_dot := {}  # 状态号 → [人][回合] 被挂上概率
	var dot_policy := {}
	var traj_rows: Dictionary = mech_state.get("traj_rows", {}).get("rows", {})
	var unresolved: Array = []       # 没进轨迹的伤害招（覆盖表没有／待判、也没有拆招）
	var ls_ref_sum: Array = _zeros(n)  # 吸血比例没定时，按档位每回合回血上限算的参考量（不进目标值）
	var mech_hp_entries: Array = []  # E4：mechanic_hp 逐招进机制额度 M 与逐回合明细
	var ls_turn_cap_sum: Array = _zeros(n)  # E4（D299）：每回合吸血按施放者最大生命%封顶的期望回血%（同回合多招合并封顶）
	var ls_turn_max_pct := 0.0
	for k in casts:
		var sid := int(k)
		var pt: Array = casts[k]
		var total := 0.0
		for c in pt:
			total += float(c)
		if total <= 0.0:
			continue
		for st in mech_state.get("addon_states", {}):
			var ad: Dictionary = mech_state.addon_states[st]
			if int(ad.get("skill", 0)) == sid:
				traj.addon = {"atk": int(ad.get("atk", 0)), "mat": int(ad.get("mat", 0))}
				# R2：附伤状态由这招自身附加，按它真实施放的回合入账（842＝1 时首回合不放 8111，第 3 回合周期页才上身）
				var aw: Array = []
				var miss := 1.0
				var sum_w := 0.0
				for c in pt:
					miss *= 1.0 - clampf(float(c), 0.0, 1.0)
					var w_t := 1.0 - miss
					aw.append(w_t)
					sum_w += w_t
				traj.addon_w = aw
				var avg_w := sum_w / float(maxi(1, n))
				var dr = mech_state.get("dr_states", {}).get(str(st), null)
				if dr != null:
					# E4：1460 免伤按真实上身回合权重折算（842＝0 首回合上身 avg_w＝1.0 仍为 50%；842＝1 第 3 回合上身折算）
					var eff_dr := float(dr) * avg_w
					if eff_dr > 0.0:
						lin.dr.append(eff_dr)
				mech_compare.append({
					"skill": sid, "name": str(XDB.rec("Skills", sid).get("name", "")),
					"old": "ST%s 每段附伤(atk+mat)，免伤%s%%" % [str(st), str(dr)],
					"new": "ST%s 维持按段附伤(D437不改引擎，多段招在覆盖表调低)，有效免伤%.1f%%（上身权重%.2f）" % [str(st), float(dr) * avg_w if dr != null else 0.0, avg_w],
					"status": "已定(D437维持按段)"
				})
		if sid in XGuardianRework.GROWTH_SKILLS and not growth_tab.has(str(sid)):
			flags.append("成长招 %d 未登记在 mechanics.growth_skills，不进轨迹" % sid)
		var ov := override_of(int(owner.get(k, e.enemy_id)), tier, sid)
		var row: Dictionary = ov.row
		var kind := str(row.get("kind", ""))
		var sup: Dictionary = traj_rows.get(k, {})
		if (int(ov.level) == 4 or kind == "pending") and not sup.is_empty():
			flags.append("招 %d 覆盖表%s，轨迹先按实际序列拆：%s（待抽核）" % [sid, "没有" if int(ov.level) == 4 else "待判（%s）" % str(row.get("reason", "")), str(sup.get("basis", ""))])
			row = sup
			kind = str(sup.get("kind", ""))
			ov = {"row": row, "level": 5}
		if int(ov.level) == 4:
			flags.append("招 %d 覆盖表没有（命中④），照原式、不进轨迹" % sid)
			unresolved.append(sid)
			continue
		if kind == "pending":
			flags.append("招 %d 覆盖表待判（%s），不进轨迹" % [sid, str(row.get("reason", ""))])
			unresolved.append(sid)
			mech_compare.append({
				"skill": sid, "name": str(XDB.rec("Skills", sid).get("name", "")),
				"old": str(XDB.rec("Skills", sid).get("damage", {}).get("formula", "")).left(60),
				"new": "待定（%s）" % str(row.get("reason", "")),
				"status": "待定"
			})
			continue
		var sk_rec := XDB.rec("Skills", sid)
		if kind == "mechanic_hp":
			var hp_d: Dictionary = row.get("hp", {})
			var basis := str(hp_d.get("basis", "target_max_hp"))
			var rate_pct := int(hp_d.get("rate_pct", 0))
			var cap_pct := int(hp_d.get("cap_per_target_cast_pct", rate_pct))
			var mscope := int(row.get("target", {}).get("scope", sk_rec.get("scope", 1)))
			mech_hp_entries.append({"sid": sid, "basis": basis, "rate_pct": rate_pct, "cap_pct": cap_pct, "scope": mscope, "pt": pt})
			var b_label := "当前生命" if basis == "target_current_hp" else "最大生命"
			var nl_label := "不致死" if bool(hp_d.get("nonlethal", false)) else "可致死"
			mech_compare.append({
				"skill": sid, "name": str(sk_rec.get("name", "")),
				"old": str(sk_rec.get("damage", {}).get("formula", "")).left(60),
				"new": "生命%%%s %d%%（单目标整招封顶%d%%，%s）" % [b_label, rate_pct, cap_pct, nl_label],
				"status": "已按4.4改写"
			})
			if basis == "target_current_hp":
				flags.append("招 %d 当前生命%%机制按满血上界计入机制额度（不致死，封顶 %d%%）" % [sid, cap_pct])
			var rdr = row.get("side_effects", {}).get("resource_drain_review", null)
			if rdr != null:
				flags.append("招 %d %s" % [sid, str(rdr)])
			var rd = row.get("side_effects", {}).get("resource_drain", null)
			if rd is Dictionary:
				flags.append("招 %d 资源扣除已按 %s 改写：目标最大MP -%d%%、最大TP -%d%%" % [sid, str(rd.get("decision_ref", "D439")), int(rd.get("mp_max_pct", 0)), int(rd.get("tp_max_pct", 0))])
			var idr = row.get("side_effects", {}).get("instant_death_review", null)
			if idr != null:
				flags.append("招 %d %s" % [sid, str(idr)])
			continue
		if kind == "mechanic_resource":
			var res_d: Dictionary = row.get("resource", {})
			var mp_p := int(res_d.get("mp_max_pct", 0))
			var tp_p := int(res_d.get("tp_max_pct", 0))
			var dref := str(row.get("decision_ref", "D439"))
			flags.append("招 %d 资源扣除已按 %s 改写：扣目标最大MP %d%%（TP %d%%）" % [sid, dref, mp_p, tp_p])
			mech_compare.append({
				"skill": sid, "name": str(sk_rec.get("name", "")),
				"old": str(sk_rec.get("damage", {}).get("formula", "")).left(60),
				"new": "%s 资源扣除：扣目标最大MP %d%%、最大TP %d%%" % [dref, mp_p, tp_p],
				"status": "已按%s改写" % dref
			})
			continue
		if kind == "keep":
			var ew_tab: Dictionary = mech_state.get("enrage_warnings", {})
			if ew_tab.has(str(sid)) or row.has("enrage_warning"):
				var ew: Dictionary = ew_tab.get(str(sid), row.get("enrage_warning", {}))
				var ew_mode := str(ew.get("mode", ""))
				var dref := str(ew.get("ref", row.get("decision_ref", "D436")))
				if ew_mode == "live_warning" or ew_mode == "shadow_config":
					var wt := int(ew.get("warn_turn", 0))
					var tt := int(ew.get("trigger_turn", 0))
					var live_str := "战前醒目警告" if ew_mode == "live_warning" else "影子醒目警告"
					flags.append("招 %d（%s）保留到点秒杀：第 %d 回合%s（第 %d 回合触发，一场一次）" % [sid, dref, wt, live_str, tt])
					mech_compare.append({
						"skill": sid, "name": str(sk_rec.get("name", "")),
						"old": "原到点秒杀无警告（第%d回合触发）" % tt,
						"new": "%s 保留到点秒杀＋第%d回合%s（%s）" % [dref, wt, live_str, str(ew.get("warning_text", ""))],
						"status": "已定(%s保留+%s)" % [dref, live_str]
					})
				elif ew_mode == "original_opening_hint":
					flags.append("招 %d（%s）照原版保留（已有开场三段削蓝提示）" % [sid, dref])
					mech_compare.append({
						"skill": sid, "name": str(sk_rec.get("name", "")),
						"old": "原即死机制（MP>=80%+开场三段提示）",
						"new": "%s 照原版保留开场提示与机制" % dref,
						"status": "已定(%s照原版保留)" % dref
					})
			continue
		if kind == "mechanic_heal":
			var h_d: Dictionary = row.get("heal", {})
			var h_pct = h_d.get("pct", null)
			var tier_cap := int(ls_tier_caps.get(tier, 0))
			if h_pct != null and (h_pct is int or h_pct is float):
				var h_add := total * float(h_pct)
				lin.pool_add.append(h_add)
				mech_compare.append({
					"skill": sid, "name": str(sk_rec.get("name", "")),
					"old": str(sk_rec.get("damage", {}).get("formula", "")).left(60),
					"new": "§4.4 回复→自身最大生命%d%%（期望回血+%.1f%%进耐久账）" % [int(h_pct), h_add],
					"status": "已按4.4回复记账"
				})
			else:
				flags.append("招 %d 回复按自身最大生命%%（§4.4）数未定，影子不计（3.2 档位回血上限参考 ≤%d%%/回合）" % [sid, tier_cap])
				mech_compare.append({
					"skill": sid, "name": str(sk_rec.get("name", "")),
					"old": str(sk_rec.get("damage", {}).get("formula", "")).left(60),
					"new": "§4.4 回复→自身最大生命%%（具体%%待定，3.2 档位上限参考 ≤%d%%/回合）" % tier_cap,
					"status": "待定(4.4回复)"
				})
			continue
		if kind != "direct":
			continue
		var hp_part: Dictionary = row.get("hp", {})
		if not hp_part.is_empty():
			# 直伤之外序列里还按最大生命%扣血（只有拆招行有）：照 4.4 一次施放对同一人封顶
			var raw_pct := int(hp_part.get("rate_pct", 0))
			var tier_hp_cap := int(mech_state.get("target_hp_caps_pct", {}).get("max_hp_by_tier", {}).get(tier, 0))
			var hp_scope := int(hp_part.get("scope", 2))
			if tier_hp_cap > 0:
				mech_hp_entries.append({"sid": sid, "basis": "target_max_hp", "rate_pct": raw_pct, "cap_pct": tier_hp_cap, "scope": hp_scope, "pt": pt})
			flags.append("招 %d 一次施放每人另扣最大生命 %d%%，按 4.4 本档封顶 %d%% 计入机制额度" % [sid, raw_pct, mini(raw_pct, tier_hp_cap)])
		var scope := int(row.get("target", {}).get("scope", sk_rec.get("scope", 1)))
		var gp := int(row.get("target", {}).get("group_pct", 100))
		var rep_ok := bool(row.get("target", {}).get("random_can_repeat", false))
		var tail_scope := int(row.get("target", {}).get("mixed_tail_scope", 0))
		var tail_once := bool(row.get("target", {}).get("mixed_tail_once_per_cast", true))
		var seg_d: Dictionary = row.get("segments", {})
		var seg = seg_d.get("count", null)
		# T994 返修1（P2-1）：条件追加段按总段数 max_total_count 计（每段＝倍率÷总段数，条件不满足少打几段，永不超单次封顶）
		var ces = seg_d.get("conditional_extra_segments", null)
		var eff_seg := int(seg) if seg != null else 1
		if ces is Dictionary and int(ces.get("max_total_count", 0)) > eff_seg:
			eff_seg = int(ces.get("max_total_count", eff_seg))
		var sel: Array = []
		var conc := 1
		match scope:
			1: for i in nt: sel.append(1.0 / float(nt))
			2: for i in nt: sel.append(1.0)
			3, 4, 5, 6:
				var kk := scope - 2
				var eff_k := float(kk) if rep_ok else minf(float(kk), float(nt))
				for i in nt: sel.append(eff_k / float(nt))
				conc = kk if rep_ok else 1
			_:
				continue
		# T994 返修1（P2-1／P1-1）：尾段全体余波（mixed_tail_scope==2，余波整招只打一次）并入每人期望份额 sel；
		# 被选中主目标吃满 eff_seg 段（1.0 整招），未选中者吃 1 段余波（1/eff_seg 整招），单人集中仍最多 1 整招（conc=1）
		if tail_scope == 2 and eff_seg >= 2:
			var main_w := float(eff_seg - 1)
			var tail_w := 1.0 if tail_once else (float(scope - 2) if scope in [3, 4, 5, 6] else 1.0)
			for i in nt:
				sel[i] = (float(sel[i]) * main_w + tail_w) / float(eff_seg)
			if not rep_ok and tail_once:
				conc = 1
		var focus := str(row.get("role", "")) == "focus"
		var power := 0 if focus else roundi(float(row.get("power_pct", 0) if row.get("power_pct") != null else 0) * float(gp) / 100.0)
		var hit_type := int(sk_rec.get("hitType", 1))
		var stat := str(row.get("stat", "atk"))
		if stat != "atk" and stat != "mat" and stat != "atk_mat":
			flags.append("招 %d 主属性 %s 不是攻／魔攻，按攻" % [sid, stat])
			stat = "atk"
		var res_t := XTianqiResist.type_of(sk_rec)
		traj.skills[k] = {"power": power, "stat": stat, "res": res_t if res_t != "" else ("magical" if stat == "mat" else "physical"), "hit": ["certain", "phys", "mag"][clampi(hit_type, 0, 2)], "segments": eff_seg, "focus": focus, "conc": conc}
		if seg == null:
			flags.append("招 %d 段数按原序列未定，按 1 段" % sid)
		var use_row := {"skill": k, "per_turn": pt, "sel": sel}
		if has_off_growth:
			use_row["mult"] = growth_mult
		traj.uses.append(use_row)
		if stat == "atk":
			n_atk += total
		elif stat == "mat":
			n_mat += total
		else:
			n_atk += total * 0.5
			n_mat += total * 0.5
		var ts := str(row.get("tuning_status", ""))
		if not ts.is_empty():
			var dref_t := str(row.get("decision_ref", "D437"))
			flags.append("招 %d（%s）倍率%s（只降倍率压不住按段附伤，具体数等 T687 复量和定 K 后 E5 连段数或攻击强度一起量；动段数先问 Kyo）" % [sid, dref_t, ts])
		if row.has("removed_formula_inputs") or focus or bool(row.get("design_change", false)) or not ts.is_empty():
			var is_dc := bool(row.get("design_change", false))
			if is_dc:
				flags.append("招 %d 属设计改动（%s），非削弱封顶" % [sid, str(row.get("live_tianqi_ref", "启封现行实扣 0→直伤"))])
			var mc_st := "设计改动（现行实扣0→直伤）" if is_dc else ("%s(%s)" % [ts, str(row.get("decision_ref", "D437"))] if not ts.is_empty() else "已按4.4改写")
			var mc_new := "集火D248(%d段，%s)" % [int(seg), ts] if (focus and not ts.is_empty()) else ("集火D248(%d段)" % int(seg) if focus else "直伤%s %d%%(%s/%d段，%s)" % [str(row.get("role", "")), power, stat, int(seg) if seg != null else 1, ts if not ts.is_empty() else "移去%s" % str(row.get("removed_formula_inputs", []))])
			mech_compare.append({
				"skill": sid, "name": str(sk_rec.get("name", "")),
				"old": str(sk_rec.get("damage", {}).get("formula", "")).left(60),
				"new": mc_new,
				"status": mc_st
			})
		if focus:
			mech_items.append({"kind": "focus", "casts": total})
		var dot = row.get("side_effects", {}).get("dot", null)
		if dot is Dictionary:
			var stid := str(int(dot.get("state_id", 0)))
			var pct = dot_tab.get(stid, null) if dot_tab is Dictionary else null
			if pct == null:
				flags.append("招 %d 持续伤害状态 %s 没有现行比例，不进机制额度" % [sid, stid])
			else:
				if not p_dot.has(stid):
					p_dot[stid] = []
					for i in nt:
						p_dot[stid].append(_zeros(n))
				for i in nt:
					for t in n:
						var pp: float = float(pt[t]) * float(sel[i])
						p_dot[stid][i][t] = 1.0 - (1.0 - float(p_dot[stid][i][t])) * (1.0 - clampf(pp, 0.0, 1.0))
				dot_policy[stid] = [int(pct), str(dot.get("policy", ""))]
		if row.get("side_effects", {}).has("lifesteal_cap"):
			var ls_row: Dictionary = row.side_effects.lifesteal_cap
			var eff_ls_pct = ls_row.get("pct", null)
			if eff_ls_pct == null:
				eff_ls_pct = ls_cfg.get("pct", null)
			var tier_cap := int(ls_tier_caps.get(tier, 0))
			if eff_ls_pct != null and (eff_ls_pct is int or eff_ls_pct is float):
				var p_ls := float(eff_ls_pct)
				ls_turn_max_pct = maxf(ls_turn_max_pct, p_ls)
				for t in mini(n, pt.size()):
					ls_turn_cap_sum[t] = minf(ls_turn_max_pct, float(ls_turn_cap_sum[t]) + float(pt[t]) * p_ls)
				mech_compare.append({
					"skill": sid, "name": str(sk_rec.get("name", "")),
					"old": "原吸血按实扣单击比例",
					"new": "D299 每回合最大生命%d%%封顶" % int(eff_ls_pct),
					"status": "已按D299记账"
				})
			else:
				for t in mini(n, pt.size()):
					ls_ref_sum[t] = minf(float(tier_cap), float(ls_ref_sum[t]) + float(pt[t]) * float(tier_cap))
				flags.append("招 %d 吸血按每回合最大生命%%（D299）数未定，影子不计（3.2 档位回血上限参考 ≤%d%%/回合）" % [sid, tier_cap])
				mech_compare.append({
					"skill": sid, "name": str(sk_rec.get("name", "")),
					"old": "原吸血按实扣单击比例",
					"new": "D299 每回合最大生命%%封顶（具体%%待定，3.2 档位上限参考 ≤%d%%/回合）" % tier_cap,
					"status": "待定(D299)"
				})
	var ls_pool_tot := 0.0
	for v in ls_turn_cap_sum:
		ls_pool_tot += float(v)
	if ls_pool_tot > 0.0:
		lin.pool_add.append(ls_pool_tot)
	var ls_ref_tot := 0.0
	for v in ls_ref_sum:
		ls_ref_tot += float(v)
	var phi := 50
	if n_atk + n_mat > 0.0:
		phi = roundi(n_atk / (n_atk + n_mat) * 100.0)
	var sh: Dictionary = table().get("shapes", {}).get(str(e.enemy_id), {})
	traj.phi_atk = int(sh.get("phi_atk", phi))
	# 机制额度 M（整场每回合平均）＋逐回合机制明细 mech_turn（R1 P1-2：持续伤害按已上身概率逐回合；集火在 turn_burst 里按解出的 m 算，不在这里）
	var mech := 0.0
	var mech_turn := _zeros(n)
	for stid in p_dot:
		var pv: Array = dot_policy[stid]
		var mt := mech_dot_turns(int(pv[0]), team, p_dot[stid], n)
		for t in n:
			mech_turn[t] += float(mt[t])
		mech += mech_dot(int(pv[0]), team, p_dot[stid], n)
		if str(pv[1]) == "d298_test_lower":
			flags.append("持续伤害 %s 现行 %d%%（D298 调低数待测）按现值计" % [stid, int(pv[0])])
	for mh_it in mech_hp_entries:
		var per_target_pct := mech_hp_target_pct(int(mh_it.rate_pct), int(mh_it.cap_pct), int(mh_it.scope), nt)
		var sum_hp_dmg := 0.0
		for m in team:
			var hitp := float(m.get("hit", 100)) / 100.0
			sum_hp_dmg += float(m.mhp) * per_target_pct * hitp
		var pt_m: Array = mh_it.pt
		var tot_mh := 0.0
		for t in mini(n, pt_m.size()):
			var turn_dmg := float(pt_m[t]) * sum_hp_dmg
			mech_turn[t] += turn_dmg
			tot_mh += turn_dmg
		mech += tot_mh / float(maxi(1, n))
	for it in mech_items:
		if str(it.kind) == "focus":
			mech += mech_focus_reserve(float(team[focus_idx].mhp), float(it.casts), n)
	# 魔法（2.7 不进预算、给足）：轨迹上全部施放的期望耗蓝合计，报出待判
	var mp_need := 0.0
	for k in casts:
		var tot_c := 0.0
		for c in casts[k]:
			tot_c += float(c)
		mp_need += tot_c * float(XDB.rec("Skills", int(k)).get("mpCost", 0))
	return {"traj": traj, "lin": lin, "mech": mech, "mech_turn": mech_turn, "flags": flags, "block": block, "k_prop": 0.0, "mp_need": mp_need, "mech_compare": mech_compare,
		"phases": tl.phases, "phase_ids": phase_ids, "ratio": ratio, "unresolved": unresolved, "ls_ref_pool": ls_ref_tot, "pool_mult": pool_mult}


static func _zeros(n: int) -> Array:
	var a: Array = []
	a.resize(n)
	a.fill(0.0)
	return a


# ======================= 报告 =======================

## E4（T610）只读静态机制新旧对照：查覆盖表与原始 Skills 记录，返回原式与新机制口径对照（不改任何状态）
static func shadow_mech_compare(enemy_id: int, tier: String, skill_id: int) -> Dictionary:
	var sk := XDB.rec("Skills", skill_id)
	var ov := override_of(enemy_id, tier, skill_id)
	var row: Dictionary = ov.row
	var old_f := str(sk.get("damage", {}).get("formula", ""))
	var kind := str(row.get("kind", "miss"))
	var out := {
		"enemy_id": enemy_id, "tier": tier, "skill_id": skill_id,
		"name": str(sk.get("name", "")), "level": int(ov.level),
		"old_formula": old_f, "kind": kind, "role": row.get("role", null),
		"side_effects_preserved": bool(row.get("side_effects", {}).get("preserve_original", false)),
	}
	if kind == "direct":
		out["power_pct"] = row.get("power_pct", null)
		out["stat"] = str(row.get("stat", ""))
		out["segments"] = row.get("segments", {}).get("count", null)
		if row.get("segments", {}).has("conditional_extra_segments"):
			out["conditional_extra_segments"] = row.segments.conditional_extra_segments
		if row.has("modifier"):
			out["modifier"] = row.modifier
		if row.has("hp"):
			out["hp"] = row.hp
		if row.has("removed_formula_inputs"):
			out["removed_formula_inputs"] = row.removed_formula_inputs
	elif kind == "mechanic_hp":
		out["hp"] = row.get("hp", {})
		if row.has("removed_formula_inputs"):
			out["removed_formula_inputs"] = row.removed_formula_inputs
	elif kind == "mechanic_heal":
		out["heal"] = row.get("heal", {})
	elif kind == "mechanic_resource":
		out["resource"] = row.get("resource", {})
	elif kind == "pending":
		out["reason"] = str(row.get("reason", ""))
	elif kind == "keep":
		out["reason"] = str(row.get("reason", ""))
		if row.has("enrage_warning"):
			out["enrage_warning"] = row.enrage_warning
	if row.has("pending_fields"):
		out["pending_fields"] = row.pending_fields
	if row.has("cost_override"):
		out["cost_override"] = row.cost_override
	var tgt_d: Dictionary = row.get("target", {})
	if tgt_d.has("mixed_tail_scope"):
		out["mixed_tail_scope"] = int(tgt_d.mixed_tail_scope)
	if tgt_d.has("mixed_tail_once_per_cast"):
		out["mixed_tail_once_per_cast"] = bool(tgt_d.mixed_tail_once_per_cast)
	if tgt_d.has("random_can_repeat"):
		out["random_can_repeat"] = bool(tgt_d.random_can_repeat)
	if tgt_d.has("seq_enemies_as"):
		out["seq_enemies_as"] = str(tgt_d.seq_enemies_as)
	if row.has("decision_ref"):
		out["decision_ref"] = str(row.get("decision_ref", ""))
	if row.has("tuning_status"):
		out["tuning_status"] = str(row.get("tuning_status", ""))
	if row.get("side_effects", {}).has("resource_drain"):
		out["resource_drain"] = row.side_effects.resource_drain
	if row.has("design_change"):
		out["design_change"] = bool(row.get("design_change", false))
	if row.has("live_tianqi_ref"):
		out["live_tianqi_ref"] = str(row.get("live_tianqi_ref", ""))
	if row.get("side_effects", {}).has("lifesteal_cap"):
		out["lifesteal_cap"] = row.side_effects.lifesteal_cap
	return out


## 新旧对照表（Markdown）＋待判清单＋机制覆写新旧对照
static func report_markdown(reps: Array) -> String:
	var lines: Array = []
	for rep in reps:
		lines.append("### troop %d（%d 层，%s）" % [int(rep.troop), int(rep.floor), str(rep.difficulty)])
		if rep.has("skipped"):
			lines.append("跳过：" + str(rep.skipped))
			continue
		if rep.has("U"):
			lines.append("U（本档守层者每回合出伤）＝ %.1f" % float(rep.U))
		if rep.has("E_now"):
			lines.append("E本档（%s 分支）＝ %.0f" % [str(rep.get("branch", "")), float(rep.E_now)])
		lines.append("")
		lines.append("| # | 敌人 | 战斗档 | 生命池 | 出伤份额 | 耐久修正 | 机制 M | x | 旧 生命 | 新 生命 | 旧 魔法 | 新 魔法（待判） | 旧 攻 | 新 攻 | 旧 魔攻 | 新 魔攻 | 旧 防 | 新 防 | 旧 魔防 | 新 魔防 | 旧 敏捷 | 新 敏捷 | 旧 幸运 | 新 幸运 | 集火系数 |")
		lines.append("|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|")
		for row in rep.enemies:
			var nw = row.get("new", null)
			var g := func(k): return "—" if nw == null or nw.get(k) == null else str(nw[k])
			lines.append("| %d | %s | %s | %s | %s | %s | %s | %s | %d | %s | %d | %s | %d | %s | %d | %s | %d | %s | %d | %s | %d | %s | %d | %s | %s |" % [
				int(row.idx), str(row.name), str(row.tier), str(row.get("pool", "—")), str(row.get("out", "—")),
				"%.0f" % float(row.dur) if row.has("dur") else "—", "%.0f" % float(row.mech) if row.has("mech") else "—", str(row.get("x", "—")),
				int(row.old.mhp), g.call("mhp"), int(row.old.mmp), g.call("mmp"), int(row.old.atk), g.call("atk"), int(row.old.mat), g.call("mat"),
				int(row.old.def), g.call("def"), int(row.old.mdf), g.call("mdf"), int(row.old.agi), g.call("agi"), int(row.old.luk), g.call("luk"),
				str(row.get("focus", {})) if not row.get("focus", {}).is_empty() else "—"])
		var gl: Array = []
		for gg in rep.get("groups", []):
			if gg.has("turn_burst"):
				gl.append("- 组「%s」：ΣM %.0f／Σ出伤 %.0f%s；最重一回合 第 %d 回合 %.1f%% E本档（上限 %d%%）" % [str(gg.tier), float(gg.mech_sum), float(gg.out_sum),
					"（机制超预算）" if bool(gg.get("mech_over", false)) else "", int(gg.turn_burst.turn), float(gg.turn_burst.pct), int(gg.turn_burst.cap)])
		var fd: Dictionary = rep.get("field", {})
		if fd.has("pct"):
			gl.append("- 全场：最重一回合 第 %d 回合 %.1f%% E本档（在场最高档上限 %d%%）" % [int(fd.turn), float(fd.pct), int(fd.cap)])
		elif bool(fd.get("incomplete", false)):
			gl.append("- 全场：合计不全（有成员暂不出新值），不判")
		if not gl.is_empty():
			lines.append("")
			lines.append("整回合（组、全场按回合相加；直伤用封招后倍率，集火用解出的 m，持续伤害逐回合）：")
			lines.append_array(gl)
		lines.append("")
		var mcs: Array = []
		for row in rep.enemies:
			for mc in row.get("mech_compare", []):
				mcs.append("| #%d | S%d %s | %s | %s | %s |" % [int(row.idx), int(mc.skill), str(mc.name), str(mc.old).replace("|", "\\|"), str(mc.new).replace("|", "\\|"), str(mc.status)])
		if not mcs.is_empty():
			lines.append("机制覆写新旧对照（E4 影子）：")
			lines.append("| # | 招式 | 旧机制／原式 | 新机制／覆盖 | 状态 |")
			lines.append("|---|---|---|---|---|")
			lines.append_array(mcs)
			lines.append("")
		lines.append("待判（%d 条）：" % rep.pending.size())
		for p in rep.pending:
			lines.append("- [%s] %s" % ["全场" if int(p.idx) < 0 else "#%d" % int(p.idx), str(p.what)])
		lines.append("")
	return "\n".join(lines)

# ======================= 生效层（T993，默认关） =======================
## 按 enemy_line.json 的 targets 把血、攻、防直接写成最终值（不当底数塞进旧链路），写过的怪带上 XEnemy.foe_line 这个单怪标记：
## 难度×副本×去×6、守层者重算、统一 ×N%、按段异化加血、出伤找平（XTianqiResist.FOE_LEVEL）都跳过它；没写的怪照旧。
## 长期规则照走：成长、变身身份、清双闪、关领域、负再生封顶、闪暴反上限、首领每个上阵超强者 +20% 与双数回合霸体、骑士元素。
## 表：targets[难度键][层号][敌群号]["第几只(0 起):敌人号"] ＝ {mhp, atk, mat, def, mdf, agi（可不写）}，整数，队里没有超强者时的数。
## 变身后的样子也在同一个敌群下写一行「第几只:变身后敌人号」；没写就沿用变身前那一行（同一份预算，T317）。
## 随机异化不进表：血开场照 alien_mod 的整数% 乘进写入值（D297 十.8）；攻、防、速是四线异化自己加减的那部分按比例叠在写入值上
## （挑衅者、号令官、战狂、收尸人），收回多少就回去多少。比例由 XEnemy.add_param 当场按那时的底数记（added_rate），这里不再回头找底数。

static var APPLY_ENABLED := false     # 生效层总开关（默认关；关时不读 targets、不标记任何怪）
static var last_apply := {}           # 最近一场写数的结果：{floor, difficulty, written: [...], missed: [...]}
static var pending_reads := {}        # 本场读到「还没定」的招 → 次数（照原式打）
static var legacy_view := false       # 只在算敌人回血公式时为真：除生命外读旧能力值（见 heal_view）
const LINE_KEYS := {"mhp": 0, "atk": 2, "def": 3, "mat": 4, "mdf": 5, "agi": 6}
const LINE_NEED := ["mhp", "atk", "mat", "def", "mdf"]


static func apply_on(s) -> bool:
	return APPLY_ENABLED and s != null and XTianqi.active(s)


static func applied(e) -> bool:
	return e is XEnemy and not (e as XEnemy).foe_line.is_empty()


## BattleLogic.setup：所有旧重标之后、XTianqiResist.setup 之前。隐藏的（援军、召唤位）一起写
static func apply_battle(logic, s: XState) -> void:
	last_apply = {}
	pending_reads = {}
	if not apply_on(s):
		return
	var fi := floor_info(logic, s)
	last_apply = {"floor": int(fi.floor), "difficulty": _dkey(s), "written": [], "missed": []}
	if str(fi.excluded) != "" or int(fi.floor) <= 0:
		return
	logic.set_meta("tq_enemy_line", fi)
	var seal := [_seal_boss(logic, fi)]
	for i in logic.enemies.size():
		var e: XEnemy = logic.enemies[i]
		var tier := line_tier(e, fi, seal)
		if tier == "horseman":
			continue  # 骑士、援军、五条悟影子、彩蛋不进线
		var row := target_row(_dkey(s), int(fi.floor), int(logic.troop_id), i, e.enemy_id)
		if row.is_empty():
			last_apply.missed.append([i, e.enemy_id])
			continue
		_write(logic, e, row, tier, false)
		last_apply.written.append([i, e.enemy_id])


## BattleLogic.enemy_transform 换号之前、之后各调一次。没有新一行时沿用变身前那一行；原来没写、新号有一行的照样写。
## 换号前血在战斗里又长了几倍，要带过去；攻防速的比例记在 XEnemy.added_rate，不随换号变
static func transform_growth(e: XEnemy) -> float:
	return line_growth(e, 0) if applied(e) else 1.0


static func apply_transform(logic, e: XEnemy, growth: float) -> void:
	if not apply_on(logic.state) or not logic.has_meta("tq_enemy_line"):
		return
	var fi: Dictionary = logic.get_meta("tq_enemy_line")
	var row := target_row(_dkey(logic.state), int(fi.floor), int(logic.troop_id), logic.enemies.find(e), e.enemy_id)
	if row.is_empty():
		if not applied(e):
			return
		row = e.foe_line.src
	var tier := str(e.foe_line.tier) if applied(e) else line_tier(e, fi, [-1])
	_write(logic, e, row, tier, true, growth)


## 进线按哪一档。心魔、鸿钧换了合成记录（rec._ref），影子的 tier_of 一律当特殊战；它们进线，档位照这一场定的，没定就看名字
static func line_tier(e: XEnemy, fi: Dictionary, seal: Array) -> String:
	var t := str(tier_of(e, fi, seal).tier)
	if t != "horseman" or not e.horseman.get("rec", {}).has("_ref"):
		return t
	return str(fi.tier) if str(fi.tier) != "" else str(tier_of_name(str(e.data().get("name", "")), XTianqiCombat.boss_or(e, XEnemy.boss_id(e.enemy_id))).tier)


static func _dkey(s: XState) -> String:
	return str(s.flags.get("tianqi", {}).get("difficulty", ""))


## 查一行；缺一项必填的按没写
static func target_row(dkey: String, f: int, troop: int, idx: int, enemy_id: int) -> Dictionary:
	var row = table().get("targets", {}).get(dkey, {}).get(str(f), {}).get(str(troop), {}).get("%d:%d" % [idx, enemy_id], {})
	if not row is Dictionary or row.is_empty():
		return {}
	for k in LINE_NEED:
		if not row.has(k):
			push_warning("XTianqiEnemyLine: targets %s/%d/%d/%d:%d 缺 %s，这只照旧" % [dkey, f, troop, idx, enemy_id, k])
			return {}
	return row


static func _write(logic, e: XEnemy, row: Dictionary, tier: String, form: bool, growth := 1.0) -> void:
	var was := applied(e)
	var rate := e.hp / maxf(1.0, e.mhp)
	var hp_abs := e.hp
	var alien := alien_mod(logic, e) if logic != null else {}
	var hp_pct := int(alien.get("hp", 100))
	var vals := {}
	for k in LINE_KEYS:
		if row.has(k):
			vals[int(LINE_KEYS[k])] = float(row[k])
	if hp_pct > 0 and hp_pct != 100:
		vals[0] = maxf(1.0, floorf(vals[0] * hp_pct / 100.0))
	e.foe_line = {}
	if form:
		e.drop_swap()
	var hp0: float = e.line_chain(0) / (growth if growth > 0.0 else 1.0)
	var own := range(8).map(func(i): return _own_rate(e, i))
	# 敌人按绝对值算的回血：回掉的比例和写数之前一样（T991 1.2 第 2 层）。原血、原来的缩放都照这一刻没标记时的读：
	# 去 ×6、统一折算、守层者重标、T996 折掉的仓库倍率（folded_warehouse_rate）和开场减益都在 heal_scale 里，各算一次
	var shrink := XTianqiNoX6.heal_scale(e, true)
	var raw_hp: float = hp0 * float(own[0]) * e.warehouse_rate() * XTianqiBase.enemy_hp_mult() * XTianqiOpeningFold.param_mult(e, 0) / shrink if shrink > 0.0 else 0.0
	e.foe_line = {"src": row, "vals": vals, "tier": tier, "hp0": hp0, "own": own, "heal_k": float(vals[0]) / raw_hp if raw_hp > 0.0 else 1.0,
		"rows": {}, "acts": {}, "cast": {}, "steal": {"turn": -1, "used": 0.0}}
	e.refresh_passive()  # 出伤倍率、伤害抵抗跟着标记换
	e.param_mark_dirty()
	e.param_refresh()  # 战斗中写的（变身后才有表）：能力值缓存当场换，下面按新上限定血
	if form and was:
		e.hp = minf(hp_abs, e.mhp)  # 变身按原版留绝对血量
	else:
		e.hp = e.mhp if rate >= 1.0 else floorf(e.mhp * rate)


## 敌人数据自带的能力值特性（码 21）：表里写的已经是最终值，不再乘
static func _own_rate(e: XEnemy, i: int) -> float:
	var r := 1.0
	for t in e.data().get("traits", []):
		if int(t.code) == XBattler.TRAIT_PARAM and int(t.dataId) == i:
			r *= float(t.value)
	return r


## 叠在写入值上的倍数，没加减过正好是 1。血：写数之后旧链路又长了多少倍（开场异化已乘进写入值）；其余：从开场起加减了几成
static func line_growth(e: XEnemy, i: int) -> float:
	if i != 0:
		return 1.0 + float(e.added_rate.get(i, 0.0))
	var b := float(e.foe_line.hp0)
	return e.line_chain(0) / b if b > 0.0 else 1.0


static func line_has(e: XEnemy, i: int) -> bool:
	return not e.foe_line.is_empty() and e.foe_line.vals.has(i) and not (legacy_view and i != 0)


## XEnemy.param_now／param_unclamped 用：表值 × 战斗里的变化（状态、强化层、加值）
static func line_value(e: XEnemy, i: int) -> float:
	var v0 := float(e.foe_line.vals[i]) * line_growth(e, i)
	var own := float(e.foe_line.own[i])
	var v := v0 * ((e.param_rate(i) / own if own != 0.0 else e.param_rate(i)) * e.param_buff_rate(i))
	return v + e.param_state(i, v, v0)


## 图鉴：战斗里照场上那只（异化、号令官、变身都算进去，状态和强化层不算）；大厅目录没有「这一场」，取这只怪在本档表里最低层那一行
static func book_line(e: XEnemy, live = null) -> void:
	var s := XState.current
	if not apply_on(s):
		return
	if live != null:
		if applied(live):
			e.boss_difficulty_boss = live.boss_difficulty_boss
			e.boss_strong_count = live.boss_strong_count
			_write(null, e, live.foe_line.src, str(live.foe_line.tier), false)
			for i in live.foe_line.vals:
				e.foe_line.vals[i] = float(live.foe_line.vals[i]) * line_growth(live, i)
			e.param_mark_dirty()
			e.param_refresh()
			e.hp = e.mhp
		return
	var row := {}
	var floors: Dictionary = table().get("targets", {}).get(_dkey(s), {})
	var keys := floors.keys()
	keys.sort_custom(func(a, b): return int(a) < int(b))
	for f in keys:
		for troop in floors[f]:
			for k in floors[f][troop]:
				if row.is_empty() and str(k).get_slice(":", 1) == str(e.enemy_id):
					row = floors[f][troop][k]
	if not row.is_empty():
		_write(null, e, row, "minion", false)


# ---- 改招（skill_overrides.json） ----

## 这只敌人放这招用哪一行：① 敌人号＋招 ② 战斗档＋招 ③ 招默认 ④ 没有。没写过数的怪、道具、④、整行待定的都返回空（照原式）；
## 命中的那一行待定时不往下一级找，照表里 fallback.on_pending 留原招。
## 行里 pending_fields 列出的字段沿用原招（见 field），其余字段照常生效；读到就记一次
static func skill_row(a, item: Dictionary) -> Dictionary:
	if not a is XEnemy or a.foe_line.is_empty() or not item.has("stypeId"):
		return {}
	var id := int(item.get("id", 0))
	var key := "%d:%d" % [a.enemy_id, id]
	if not a.foe_line.rows.has(key):
		a.foe_line.rows[key] = override_of(a.enemy_id, str(a.foe_line.tier), id).row
	var row: Dictionary = a.foe_line.rows[key]
	var whole := str(row.get("kind", "")) == "pending"
	if whole or not row.get("pending_fields", []).is_empty():
		pending_reads[key] = int(pending_reads.get(key, 0)) + 1
	return {} if whole else row


## 取一格（path 用点连，如 "side_effects.lifesteal_cap.pct"）。没写、空着、或列在 pending_fields 里（写全路径、上级或那一格的名字都认）＝ null
static func field(row: Dictionary, path: String) -> Variant:
	var parts := path.split(".")
	for f in row.get("pending_fields", []):
		if str(f) == path or path.begins_with(str(f) + ".") or parts.has(str(f)):
			return null
	var v: Variant = row
	for k in parts:
		v = v.get(k) if v is Dictionary else null
	return v


const MAIN_FIELD := {"direct": "power_pct", "mechanic_hp": "hp.rate_pct", "mechanic_resource": "resource.mp_max_pct", "mechanic_heal": "heal.pct"}


## 这招的伤害、回复公式换不换：主要那个数定了才换，返回那一行；不换（keep、没定、没有）返回空
static func formula_row(a, item: Dictionary) -> Dictionary:
	var row := skill_row(a, item)
	var main := str(MAIN_FIELD.get(str(row.get("kind", "")), ""))
	return row if main != "" and field(row, main) != null else {}


## 伤害公式（XFormulaExecution.run_item、XDamage.eval_formula、XBattleEval.raw_value 三处同一份）：null＝照原式。
## execute：正式结算，才记「一次施放对同一人」的账、才扣资源
static func formula(item: Dictionary, a, b, execute := false, rc: XResourceContext = null) -> Variant:
	var row := formula_row(a, item)
	if row.is_empty():
		return null
	match str(row.kind):
		"direct":
			var power := float(row.power_pct)
			var mod: Dictionary = row.get("modifier", {})
			if mod.has("target_hp_lte_pct") and b.hp * 100.0 <= b.mhp * float(mod.target_hp_lte_pct):
				power = float(mod.power_pct)
			var base: float = a.atk
			match str(row.get("stat", "atk")):
				"mat":
					base = a.mat
				"atk_mat":
					var phi := _phi(a)
					base = a.atk * phi + a.mat * (1.0 - phi)
			# 每段＝整招倍率 ÷ 总段数；有条件多打的按条件满足时的总数除，不满足就少打几段。从简：按实数平分，要显示每段整数倍率（83／83／84）时再按段号分
			var seg = field(row, "segments.conditional_extra_segments.max_total_count")
			if seg == null:
				seg = field(row, "segments.count")
			var group = field(row, "target.group_pct")
			return base * power * float(group if group != null else 100) / 10000.0 / maxf(1.0, float(seg if seg != null else 1))
		"mechanic_hp":
			var hp: Dictionary = row.hp
			var used_key := "hp:%d" % b.get_instance_id()
			var left := float(hp.get("cap_per_target_cast_pct", hp.rate_pct)) - float(a.foe_line.cast.get(used_key, 0.0))
			var pct := clampf(float(hp.rate_pct), 0.0, maxf(0.0, left))
			var v := floorf((b.hp if str(hp.basis) == "target_current_hp" else b.mhp) * pct / 100.0)
			if execute:
				a.foe_line.cast[used_key] = float(a.foe_line.cast.get(used_key, 0.0)) + pct
				if _first(a, b, "drain"):
					_drain(row.get("side_effects", {}).get("resource_drain", {}), b, rc)
			return _nonlethal(row, b, v)
		"mechanic_resource":
			if execute and not _first(a, b, "mp"):
				return 0.0  # 4012 随机可重复：整招对同一人只扣一次（D439）
			return floorf(b.mmp * float(row.resource.get("mp_max_pct", 0)) / 100.0)  # 六招都是扣魔（伤害类型 6），体力都写 0
		"mechanic_heal":
			return -floorf(a.mhp * float(row.heal.pct) / 100.0)
	return null


## 这次施放里头一回对这个人结算这一项（记一次）
static func _first(a: XEnemy, b, what: String) -> bool:
	var key := "%s:%d" % [what, b.get_instance_id()]
	if a.foe_line.cast.has(key):
		return false
	a.foe_line.cast[key] = true
	return true


static func _drain(rd: Dictionary, b, rc: XResourceContext) -> void:
	if rd.is_empty() or rc == null:
		return
	rc.gain(b, "mp", -floorf(b.mmp * float(rd.get("mp_max_pct", 0)) / 100.0))
	rc.gain(b, "tp", -floorf(b.max_tp() * float(rd.get("tp_max_pct", 0)) / 100.0))


static func _nonlethal(row: Dictionary, b, v: float) -> float:
	return minf(v, maxf(0.0, b.hp - 1.0)) if bool(row.get("hp", {}).get("nonlethal", false)) else v


## 物魔双吃的招：物攻占几成。表里攻＝总量×占比、魔攻＝总量×（1－占比），由两个数反推
static func _phi(a: XEnemy) -> float:
	var x := float(a.foe_line.vals[2]) + float(a.foe_line.vals[4])
	return float(a.foe_line.vals[2]) / x if x > 0.0 else 0.5


## 混合招的物理、魔法占比（XDamage._mixed_weights）；空＝照旧求导
static func mixed_weights(item: Dictionary, a) -> Array:
	var row := formula_row(a, item)
	if str(row.get("kind", "")) != "direct":
		return []
	match str(row.get("stat", "atk")):
		"mat":
			return [0.0, 1.0]
		"atk_mat":
			return [_phi(a), 1.0 - _phi(a)]
	return [1.0, 0.0]


## 按生命、魔法百分比扣的招直接照数结算，不过抗性、元素、暴击、浮动
static func settled(item: Dictionary, a) -> bool:
	return str(formula_row(a, item).get("kind", "")) in ["mechanic_hp", "mechanic_resource"]


## 状态把伤害放大之后还要守住「不致死」（XDamage.finish 末尾）
static func cap_out(item: Dictionary, a, b, out: float) -> float:
	var row := formula_row(a, item)
	return _nonlethal(row, b, out) if str(row.get("kind", "")) == "mechanic_hp" else out


## 一次施放开始（XBattleLogic._execute_body）：清「对同一人只算一次」的账；范围有改写的换成改写的
static func cast_view(u, skill: Dictionary) -> Dictionary:
	if not applied(u):
		return skill
	u.foe_line.cast = {}
	var row := skill_row(u, skill)
	var scope = field(row, "target.scope")
	if str(field(row, "target.mode")) != "override" or scope == null:
		return skill
	var no_repeat: bool = int(scope) in [3, 4, 5, 6] and field(row, "target.random_can_repeat") == false
	if int(scope) == int(skill.get("scope", 0)) and not no_repeat:
		return skill
	var out := skill.duplicate()
	out["scope"] = int(scope)
	if no_repeat:
		out[NO_REPEAT] = true  # 随机几人不重复选中同一人（XBattleLogic._targets_for）
	return out


## 消耗改写（cost_override {tp, mp}）：选招判够不够、付费同一份（XBattleLogic.skill_cost）
static func cost(a, skill: Dictionary, c: Dictionary) -> Dictionary:
	var ov = field(skill_row(a, skill), "cost_override")
	return c.merged(ov, true) if ov is Dictionary else c


static func side(a, item: Dictionary, key: String) -> bool:
	return field(skill_row(a, item), "side_effects." + key) == true


const NO_REPEAT := "_line_no_repeat"
const ENEMY_SPECS := ["ENEMIES", "EXISTING ENEMIES", "ALIVE ENEMIES"]


## 原序列误写成对 enemies（敌方自己）的那几条改对谁：结算和动画读同一份（XActionSequence.make_targets／visual_targets）
static func seq_spec(a, item: Dictionary, spec: String) -> String:
	if not applied(a) or not spec.strip_edges().to_upper() in ENEMY_SPECS:
		return spec
	var as_who = field(skill_row(a, item), "target.seq_enemies_as")
	return str(as_who) if as_who != null else spec


## 打我方全体的余波整招只打一次（mixed_tail_once_per_cast；4332 原来每选中一人就重复一遍）：true＝这次施放已经打过
static func tail_done(a, item: Dictionary, spec: String) -> bool:
	if not applied(a) or seq_spec(a, item, spec).to_lower() != "actors" or field(skill_row(a, item), "target.mixed_tail_once_per_cast") != true:
		return false
	var was: bool = a.foe_line.cast.has("tail")
	a.foe_line.cast["tail"] = true
	return was


## 序列里按目标最大生命%扣血的那一条（雷劫 8079／8080）：返回这一下扣几%；-1＝照原样，0＝这次施放已经扣过
static func seq_hp_pct(a, item: Dictionary, t) -> int:
	var row := skill_row(a, item)
	var rate = field(row, "hp.rate_pct")
	if rate == null or field(row, "hp.once_per_cast") != true:
		return -1
	var key := "seq:%d" % t.get_instance_id()
	if a.foe_line.cast.has(key):
		return 0
	a.foe_line.cast[key] = true
	return int(rate)


## 吸血按施放者每回合最大生命%封顶（D299）；比例没定时照原招
static func steal_limit(a, item: Dictionary, turn: int, amount: float) -> float:
	var cap = field(skill_row(a, item), "side_effects.lifesteal_cap.pct")
	if cap == null or amount <= 0.0:
		return amount
	var st: Dictionary = a.foe_line.steal
	if int(st.turn) != turn:
		st.turn = turn
		st.used = 0.0
	var got := minf(amount, maxf(0.0, lifesteal_turn_cap(a.mhp, cap) - float(st.used)))
	st.used = float(st.used) + got
	return got


## 敌人回血公式读的是攻、魔攻时按旧能力值求，再由 XTianqiNoX6 乘 heal_k，回掉的比例和写数之前一样
static func heal_view(item: Dictionary, a, b) -> bool:
	if not applied(a) or not int(item.get("damage", {}).get("type", 0)) in [3, 4] or not formula_row(a, item).is_empty():
		return false
	return XTianqiNoX6.enemy_heal(item, a, b) != 1.0


## 状态脚本（XTianqiNoX6.PROGRAM_ABS）给写过数的敌人回血时乘的数：脚本已经读了新能力值，这里换回写数之前的比例。
## 吞云 566、577 按生命上限算，新血自己带着比例；附骨之疽三条按魔攻算，要除掉魔攻变了多少
static func script_heal(e: XEnemy, state_id: int) -> float:
	if state_id in [566, 577]:
		return XTianqiNoX6.enemy_unit() * float(e.get_meta(XTianqiNoX6.META_HP_K, 1.0))
	if state_id in [224, 260, 1006] and e.mat > 0.0:
		var now := e.mat
		legacy_view = true
		var old := e.mat
		legacy_view = false
		return float(e.foe_line.heal_k) * old / now
	return float(e.foe_line.heal_k)


## 行动表：选招评分的改写（action_overrides）；没有改写原样返回同一个数组
static func actions(e: XEnemy) -> Array:
	var list: Array = e.data().get("actions", [])
	if e.foe_line.is_empty():
		return list
	var key := str(e.enemy_id)
	var ov: Dictionary = overrides().get("action_overrides", {}).get(key, {})
	if ov.is_empty():
		return list
	if not ov.get("pending_fields", []).is_empty():
		pending_reads["act:" + key] = int(pending_reads.get("act:" + key, 0)) + 1
	if not e.foe_line.acts.has(key):
		e.foe_line.acts[key] = list.map(func(a):
			var r = field(ov, "ratings.%d" % int(a.skillId))
			return a.merged({"rating": int(r.new_rating)}, true) if r is Dictionary and int(r.orig_rating) == int(a.rating) else a)
	return e.foe_line.acts[key]
