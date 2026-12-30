extends Node
## 【cc·T607（E1）】敌人数值统一线基建（XTianqiEnemyLine，影子模式）。
## 一、五个手算例（设计稿 v0.2.2 §2.6.7）逐一对上，外加 2.6.1 的 U 两条分支、2.6.2 小o 反例、2.7 防。
## 二、生成器零件：最大余数守恒、x 是满足 ≥ 的最小整数、爆发超上限封招再重解、随从切分、召唤预留、认档优先级。
## 三、影子模式：开关关着 last_report 不写、敌人八维和开着时逐只相等（影子只读）；西游档开着也不跑；
##     开着在 22、29 层守层者那场与罕见混编场出新旧对照和待判清单（基准线用 §2.6.7 的示意值，**不是实量**）。
## 四、R1 返修（小o 复核 P1×2、P2×3、P3×1）：真实 troop 458／465 页走分支（四选一各 ¼、8111 单独、首回合 842 互斥、领域过滤、血线页 853）、
##     整回合用封招后倍率＋解出的 m＋逐回合持续伤害、组与全场按回合相加（两成员同回合叠伤）、组级机制 80%、
##     非艰险读本档参考队＋直接实量分支不要 R、个体组组级修饰、33 层同槽变身（T879 起出新值）、魔法／幸运列。
## 环境变量 T607_REPORT 给了路径时把对照表写进那个文件（交付单附件用）。

const L := preload("res://modes/xiyou/core/tianqi_enemy_line.gd")
var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


static func _near(a, b, tol := 0.5) -> bool:
	return a != null and b != null and absf(float(a) - float(b)) <= tol


# §2.6.7 示意参考队：强A 9000、强B 10000、强C 11000、弱 10000；物防魔防都 3000，承伤、命中 100%
static func _team() -> Array:
	var t: Array = []
	for m in [9000, 10000, 11000, 10000]:
		t.append({"mhp": m, "def": 3000, "mdf": 3000, "take_phys": 100, "take_mag": 100, "take_certain": 100, "hit": 100})
	t[3]["weak"] = true
	return t


static func _fixture() -> Dictionary:
	return {"H": 1000, "E": 40000, "G": {"2": 150, "3": 180, "4": 200, "5": 220}, "A": {"atk": 2000, "mat": 2000}, "S": 300, "L": 100, "team": _team(), "_note": "示意值（§2.6.7），不是实量"}


# ---------------- 一、手算例 ----------------
func _examples() -> void:
	var u := L.unit_out(40000, 100, 125, 8)
	_check("u.jianxian_6250", _near(u, 6250.0, 1e-6), u)
	# 2.6.1 两条分支：段 R＝200 → 35000/3；直接实量 82,000 → 35875/3；E本档上再乘 R 会错成约 23,333
	_check("u.seg_r_branch", _near(L.unit_out(40000, 200, 175, 12), 35000.0 / 3.0, 1e-6), L.unit_out(40000, 200, 175, 12))
	_check("u.direct_branch", _near(L.unit_out_direct(82000, 175, 12), 35875.0 / 3.0, 1e-6), L.unit_out_direct(82000, 175, 12))

	# 例 1 三只杂兵（同形状）
	var b1 := L.group_hp(1000, 100, 100, 180)
	var o1 := L.group_out(u, 30)
	var s1 := L.split_group(b1, o1, [{}, {}, {}])
	_check("ex1.b_hp_1800", b1 == 1800, b1)
	_check("ex1.b_out_1875", o1 == 1875, o1)
	_check("ex1.split", s1.hp == [600, 600, 600] and s1.out == [625, 625, 625], s1)

	# 例 2 稀有＋三杂兵（肉盾 形状血 150、攻 67）
	var rh := L.group_hp(1000, 100, 200)
	var ro := L.group_out(u, 50)
	_check("ex2.rare_2000_3125", rh == 2000 and ro == 3125, [rh, ro])
	var s2 := L.split_group(1800, 1875, [{"hp": 150, "atk": 67}, {}, {}])
	_check("ex2.minion_hp_772_514_514", s2.hp == [772, 514, 514] and s2.pool == 1800, s2.hp)
	_check("ex2.minion_out_471_702_702", s2.out == [471, 702, 702] and s2.out_total == 1875, s2.out)
	_check("ex2.round_out_5000", rh + s2.pool == 3800 and ro + s2.out_total == 5000, [rh + s2.pool, ro + s2.out_total])

	# 例 3 异化混编（稀有 侵染 125；杂兵里一只蚀骨 150；第一轮只加生命）
	var s3r := L.split_group(2000, 3125, [{"mod_hp": 125, "mod_out": 100}])
	_check("ex3.rare_2500_3125", s3r.hp == [2500] and s3r.out == [3125], s3r)
	var s3m := L.split_group(1800, 1875, [{}, {}, {"mod_hp": 150}])
	_check("ex3.minion_600_600_900", s3m.hp == [600, 600, 900] and s3m.pool == 2100, s3m.hp)
	# 2.6.2 小o 反例：形状血 150／67、原池 1,800 → 1,244／556；第一只异化 150 → 1,866，第二只逐位不变
	var c0 := L.split_group(1800, 0, [{"hp": 150}, {"hp": 67}])
	var c1 := L.split_group(1800, 0, [{"hp": 150, "mod_hp": 150}, {"hp": 67}])
	_check("ex3.counter_1244_556", c0.hp == [1244, 556], c0.hp)
	_check("ex3.counter_member_only_1866_556_2422", c1.hp == [1866, 556] and c1.pool == 2422, c1.hp)

	# 例 4 22 层三眼娃（守层者单打）
	var pool4 := L.group_hp(1000, 100, 800)
	_check("ex4.pool_8000", pool4 == 8000, pool4)
	var dur := L.durability({"dr": [50], "pool_add": [80, 5]})
	_check("ex4.dur_370", _near(dur, 370.0, 1e-6), dur)
	var mh := L.max_hp_of(pool4, dur)
	_check("ex4.max_hp_2162", int(mh.mhp) == 2162 and mh.flags.is_empty(), mh)
	var tr := _traj22()
	var p177: Array = []
	var p91: Array = []
	for i in 4:
		p177.append([])
		p91.append([])
		for t in 8:
			p177[i].append(1.0 / 3.0)
			p91[i].append(1.0 / 12.0)
	var m177 := L.mech_dot(15, tr.team, p177, 8)
	var m91 := L.mech_dot(13, tr.team, p91, 8)
	var mfoc := L.mech_focus_reserve(9000.0, 8.0 / 3.0 + 1.0, 8)
	var mech := m177 + m91 + mfoc
	_check("ex4.m177_4559", _near(m177, 4559.0, 1.0), m177)
	_check("ex4.m91_1614", _near(m91, 1614.0, 1.0), m91)
	_check("ex4.focus_1650", _near(mfoc, 1650.0, 1e-6), mfoc)
	_check("ex4.m_7823_over_80pct", _near(mech, 7823.0, 1.5) and mech >= 6250.0 * 0.8, mech)
	# T889 起通过率＝基准÷(基准＋抗性)：22 层基准 5300、抗性 3000 → 0.63855，跟怪的攻击无关；下面几个数按它手算重写
	_check("ex4.base_22", XTianqiResist.base_of(22) == 5300.0 and _near(L.pass_rate(3000.0, 22), 5300.0 / 8300.0, 1e-9), XTianqiResist.base_of(22))
	var xm := L.x_min_of(tr)
	_check("ex4.xmin_skill_1835", str(xm.skill) == "1835", xm)
	# T889 返工：附伤的攻、魔也各过抗性。x＝89：攻 29、魔 59 → 0.63855×(0.9×59＋29＋59)＝90.10，刚过 90；x＝88 少一点魔，88.89
	_check("ex4.xmin_89", int(xm.x) == 89, xm)
	var st := L.stats_of(89, 33)
	_check("ex4.x89_atk29_mat59", st.atk == 29 and st.mat == 59, st)
	var h88 := L.hit_damage(tr, tr.skills["1835"], 88, tr.team[0])
	var h89 := L.hit_damage(tr, tr.skills["1835"], 89, tr.team[0])
	_check("ex4.single_hit_88.9_90.1", h88 < 90.0 and _near(h89, 5300.0 / 8300.0 * (0.9 * 59 + 88), 0.01) and h89 >= 90.0, [h88, h89])
	var d89 := L.direct_of(tr, 89)
	_check("ex4.direct_223", _near(d89, 222.65, 0.1), d89)
	var sm := L.solve_member(tr, 6250.0, mech, [50, 30], [])
	_check("ex4.solve_at_xmin_and_flag", int(sm.x) == 89 and _has(sm.flags, "机制超预算") and _has(sm.flags, "直伤取下限"), sm)
	var fm: Dictionary = sm.get("focus_3560", {})
	_check("ex4.focus_addon_169", _near(fm.get("addon", 0.0), 3 * 88 * 5300.0 / 8300.0, 1e-6), fm)
	_check("ex4.focus_m_9109", int(fm.get("m", 0)) == 9109 and _has(fm.flags, "超出终结档"), fm)
	_check("ex4.total_8046", _near(mech + d89, 8045.7, 2.0), mech + d89)

	# 例 5 33 层三管血：三管合计＝一份守层者组（H×800%），各管比例照原数据，最大余数取整
	var bars := L.largest_remainder(8000, [3, 2, 2])
	_check("ex5.three_bars", bars == [3428, 2286, 2286] and bars[0] + bars[1] + bars[2] == 8000, bars)
	var eq := L.largest_remainder(8000, [1, 1, 1])
	_check("ex5.equal_bars", eq == [2667, 2667, 2666], eq)


func _has(flags: Array, word: String) -> bool:
	for f in flags:
		if str(f).find(word) >= 0:
			return true
	return false


## 4.6 三眼娃艰险 8 回合轨迹（§2.6.7 例 4 的写法）：常规三招各 ⅓；第 4 回合血线强制三眼神光；第 3、6 回合天道四选一；
## 成长期望：第 3 回合后 ¼ 层、第 6 回合后 ½ 层（每层 +12%）
static func _traj22() -> Dictionary:
	var third := 1.0 / 3.0
	var reg := func(): return [third, third, third, third, third, third, third, third]
	var mult := [100, 100, 100, 103, 103, 103, 106, 106]
	var foc: Array = reg.call()
	foc[3] += 1.0
	var four := [0.0, 0.0, 0.25, 0.0, 0.0, 0.25, 0.0, 0.0]
	return {
		"turns": 8, "floor": 22, "phi_atk": 33, "A": 2000, "focus_idx": 0, "team": _team(), "addon": {"atk": 100, "mat": 100},
		"skills": {
			"1835": {"power": 90, "stat": "mat", "hit": "mag", "segments": 1, "conc": 1},
			"919": {"power": 150, "stat": "atk", "hit": "phys", "segments": 1, "conc": 1},
			"3560": {"power": 0, "stat": "mat", "hit": "mag", "segments": 3, "focus": true, "conc": 1},
			"6101": {"power": 150, "stat": "atk", "hit": "certain", "segments": 3, "conc": 2},
			"6102": {"power": 90, "stat": "mat", "hit": "certain", "segments": 1, "conc": 1},
			"6103": {"power": 90, "stat": "mat", "hit": "certain", "segments": 1, "conc": 1},
		},
		"uses": [
			{"skill": "1835", "per_turn": reg.call(), "sel": [1.0, 1.0, 1.0, 1.0], "mult": mult},
			{"skill": "919", "per_turn": reg.call(), "sel": [0.25, 0.25, 0.25, 0.25], "mult": mult},
			{"skill": "3560", "per_turn": foc, "sel": [1.0, 0.0, 0.0, 0.0], "mult": mult},
			{"skill": "6101", "per_turn": four.duplicate(), "sel": [0.5, 0.5, 0.5, 0.5], "mult": mult},
			{"skill": "6102", "per_turn": four.duplicate(), "sel": [1.0, 1.0, 1.0, 1.0], "mult": mult},
			{"skill": "6103", "per_turn": four.duplicate(), "sel": [1.0, 1.0, 1.0, 1.0], "mult": mult},
		],
	}


# ---------------- 二、生成器零件 ----------------
func _parts() -> void:
	# 最大余数：任意权重合计逐位守恒
	var ok := true
	var rng := RandomNumberGenerator.new()
	rng.seed = 607
	for _i in 200:
		var n := rng.randi_range(1, 8)
		var ws: Array = []
		for _j in n:
			ws.append(rng.randi_range(1, 300))
		var tot := rng.randi_range(0, 100000)
		var r := L.largest_remainder(tot, ws)
		var s := 0
		for v in r:
			s += int(v)
		ok = ok and s == tot
	_check("parts.largest_remainder_conserves", ok)
	# 两列各自守恒（任意形状）
	var sp := L.split_group(12345, 6789, [{"w": 200, "hp": 150, "atk": 67}, {"hp": 80, "atk": 120}, {"w": 100, "hp": 67, "atk": 150}])
	_check("parts.split_two_columns_conserve", sp.pool == 12345 and sp.out_total == 6789, sp)
	# x 是满足 ≥ 的最小整数
	var tr := _traj22()
	var tgt := 3000.0
	var sx := L.solve_x(tr, tgt, 66)
	_check("parts.solve_x_lower_bound", int(sx.x) > 66 and L.direct_of(tr, int(sx.x)) >= tgt and L.direct_of(tr, int(sx.x) - 1) < tgt, sx)
	var sx2 := L.solve_x(tr, 100.0, 66)
	_check("parts.solve_x_below_min_takes_min", int(sx2.x) == 66 and bool(sx2.at_min), sx2)
	# 直伤与 x 无关（全真伤常数 → 这里用无招轨迹）
	var flat := {"turns": 8, "phi_atk": 50, "A": 100, "focus_idx": 0, "team": _team(), "addon": {}, "skills": {}, "uses": []}
	var xmf := L.x_min_of(flat)
	_check("parts.no_direct_skill_xmin_A1pct", int(xmf.x) == 1 and _has(xmf.flags, "无直伤招"), xmf)
	var sxf := L.solve_x(flat, 0.0, 1)
	_check("parts.flat_independent_of_x", _has(sxf.flags, "直伤与 x 无关"), sxf)
	# 单次封顶优先：整招上限 20%，一招 400% 单体（施放很少）打穿 → 攻停在不超的最大处，再高 1 就超；招不动，缺口记进 short
	var bt := {"turns": 1, "phi_atk": 100, "A": 100, "focus_idx": 0, "team": _team(), "addon": {},
		"skills": {"9": {"power": 400, "stat": "atk", "hit": "certain", "segments": 1, "conc": 1}, "1": {"power": 100, "stat": "atk", "hit": "certain", "segments": 1, "conc": 1}},
		"uses": [{"skill": "9", "per_turn": [0.01], "sel": [0.25, 0.25, 0.25, 0.25]}, {"skill": "1", "per_turn": [0.99], "sel": [0.25, 0.25, 0.25, 0.25]}]}
	var free := L.solve_x(bt, 1500.0, 1)
	var b0 := L.burst_of(bt, "9", int(free.x))
	var bm := L.solve_member(bt, 1500.0, 0.0, [20, 100], [])
	var b1 := L.burst_of(bt, "9", int(bm.x))
	_check("parts.burst_over_before", b0 > 20.0, b0)
	_check("parts.burst_cap_first", int(bm.x) < int(free.x) and b1 <= 20.0 + 1e-9 and L.burst_of(bt, "9", int(bm.x) + 1) > 20.0, [bm, b1])
	_check("parts.burst_short_recorded", bm.short.get("skills", []) == ["9"] and float(bm.short.direct) < 1500.0 and _near(bm.short.target, 1500.0, 1e-9) and _near(bm.short.direct, L.direct_of(bt, int(bm.x)), 1e-9) and _has(bm.flags, "做不满"), bm)
	var bf := L.solve_member(bt, 1500.0, 0.0, [100, 100], [])
	_check("parts.burst_under_cap_untouched", int(bf.x) == int(free.x) and bf.short.is_empty() and not _has(bf.flags, "做不满"), bf)
	# 随从：从守层者组切、上限 30%
	var rc := L.retinue_cut(8000, 6250, 4000, 3000, 30)
	_check("parts.retinue_cap_30", rc.ret_hp == 2400 and rc.ret_out == 1875 and rc.guard_hp == 5600 and rc.guard_out == 4375 and rc.capped, rc)
	# 召唤预留：每只 10%，生命 n×hp_s 从召唤者扣，出伤 Σout_s×a_k÷目标回合
	var su := L.summon_reserve(2000, 1000, [4, 2], 8, 10)
	_check("parts.summon_reserve", su.hp_s == 200 and su.out_s == 100 and su.hp_reserve == 400 and su.hp_left == 1600 and _near(su.out_reserve, 75.0, 1e-9), su)
	# 耐久：机制超预算只标不压；比例扣血 ≥50% 单列；≥100% 无解
	var low := L.max_hp_of(1000, 2000.0)
	_check("parts.mech_overbudget_flag_not_clamped", int(low.mhp) == 50 and _has(low.flags, "机制超预算"), low)
	var nl := L.max_hp_of(800, 100.0, 0.4)
	_check("parts.nonlinear_anchor_1333", int(nl.mhp) == 1333 and nl.flags.is_empty(), nl)
	_check("parts.nonlinear_50_flag", _has(L.max_hp_of(800, 100.0, 0.5).flags, "50%"))
	_check("parts.nonlinear_100_no_solution", int(L.max_hp_of(800, 100.0, 1.0).mhp) == -1)
	# 防：T889 起按本层基准定。22 层基准 5300、r_t 55 → 5300×45÷55≈4336；拿这个抗性去打，通过率正好回到 55%
	_check("parts.def_r55", L.defense(22, 55) == 4336 and _near(L.pass_rate(4336.0, 22), 0.55, 1e-4), L.defense(22, 55))
	# T889（D511）：必中招按归的类型取抗性和承伤率；真实不看抗性
	var tt := {"def": 5300, "mdf": 0, "take_phys": 50, "take_mag": 80, "take_certain": 80, "hit": 100}
	var one := {"floor": 22, "phi_atk": 100, "skills": {}, "uses": []}
	_check("parts.res_physical_certain", _near(L.hit_damage(one, {"power": 100, "stat": "atk", "hit": "certain", "res": "physical", "segments": 1}, 1000, tt), 250.0, 1e-6))
	_check("parts.res_magical_by_atk", _near(L.hit_damage(one, {"power": 100, "stat": "atk", "hit": "mag", "res": "magical", "segments": 1}, 1000, tt), 800.0, 1e-6))
	_check("parts.res_true", _near(L.hit_damage(one, {"power": 100, "stat": "atk", "hit": "phys", "res": "true", "segments": 1}, 1000, tt), 1000.0, 1e-6))
	_check("parts.r_floor", L.r_floor(1) == 90 and L.r_floor(30) == 60 and L.r_floor(31) == 60 and L.r_floor(15) == 76, [L.r_floor(1), L.r_floor(15), L.r_floor(30), L.r_floor(31)])
	_check("parts.r_tier_offset", L.r_tier(30, -5) == 55, L.r_tier(30, -5))
	# 认档：多前缀按优先级；十分罕见＝罕见＋修饰；认不出按杂兵报警；无前缀但在首领表 → 首领
	var a := L.tier_of_name("【稀有】【首领】恶魔城主")
	var b := L.tier_of_name("【十分罕见】鱼人智者")
	var c := L.tier_of_name("【DOTABOSS】某某")
	var d := L.tier_of_name("哥布林")
	var e := L.tier_of_name("某首领", true)
	_check("parts.tier_priority", a.tier == "boss", a)
	_check("parts.tier_modifier", b.tier == "uncommon" and "very_uncommon" in b.mods, b)
	_check("parts.tier_unknown_warn", c.tier == "minion" and _has(c.flags, "认不出档"), c)
	_check("parts.tier_plain_minion", d.tier == "minion" and d.flags.is_empty(), d)
	_check("parts.tier_boss_id", e.tier == "boss", e)
	# 读的是 tianqi_data/enemy_line.json（按文件名写在这里，改表时选测才会选中本专项）
	_check("parts.table_is_enemy_line_json", L.PATH.ends_with("/enemy_line.json") and str(L.table().get("mode", "")) == "shadow", L.PATH)
	# 覆盖顺序：① 敌人号 ② 战斗档 ③ 默认 ④ 没有
	_check("parts.override_levels", int(L.override_of(525, "guardian", 1835).level) == 1 and int(L.override_of(1, "minion", 1).level) == 3
		and int(L.override_of(1, "minion", 999999).level) == 4, [L.override_of(525, "guardian", 1835).level, L.override_of(1, "minion", 1).level])


# ---------------- 三、影子模式 ----------------
func _state(tianqi: bool) -> XState:
	var lineup := [1, 2, 8, 9, 10]
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "jianxian", lineup)
		XTianqi.take_pending()
		for id in lineup:
			XTianqi._joining = true
			s.add_actor(int(id))
			XTianqi._joining = false
	else:
		s = XState.new_game(3, 1, [8, 9, 10])
	var legacy := XTianqi.legacy_of("jianxian") if tianqi else 3
	for i in range(1, 9):
		s.flags["DCultyL%d" % i] = i == legacy
	s.map_id = 4
	s.random_master = "6070000000000001"  # T821 P3-3：固定主随机种子，避免按段异化随机触发导致 t879.floor.line_death_ 时红时绿
	XState.current = s
	return s


## 开一场，返回 [八维逐只, last_report]
func _battle(s: XState, troop: int, on: bool) -> Array:
	XState.current = s
	L.ENABLED = on
	L.last_report = {}
	seed(607)
	var lg := XBattleLogic.new()
	lg.level_roll = 0.0  # 等级浮动固定（不固定时同一场两次开战的八维会差 1.5 倍）
	lg.setup(troop, s)
	var ps: Array = []
	for e in lg.enemies:
		var row: Array = []
		for p in 8:
			row.append(e.param(p))
		row.append(e.hp)
		ps.append(row)
	L.ENABLED = false
	return [ps, L.last_report.duplicate(true)]


func _shadow(reps: Array) -> void:
	var fx := {}
	for f in range(1, 37):
		fx[str(f)] = {"jianxian": _fixture()}
	var st := _state(true)
	# 1. 关着：不出报告；开着：八维逐只相等（影子只读）
	for troop in [458, 465]:
		var off := _battle(st, troop, false)
		L.BASE_OVERRIDE = fx
		var on := _battle(st, troop, true)
		L.BASE_OVERRIDE = {}
		var off2 := _battle(st, troop, false)
		_check("shadow.%d.off_no_report" % troop, (off[1] as Dictionary).is_empty() and (off2[1] as Dictionary).is_empty())
		_check("shadow.%d.on_report" % troop, not (on[1] as Dictionary).is_empty() and (on[1] as Dictionary).has("enemies"), on[1].keys() if on[1] is Dictionary else on[1])
		_check("shadow.%d.on_eq_off_params" % troop, off[0] == on[0] and off[0] == off2[0], [off[0], on[0]])
		reps.append(on[1])
	# 2. 22 层守层者：认档、新值都出、机制超预算进待判
	var r22: Dictionary = reps[0]
	var g22: Dictionary = r22.enemies[0] if not r22.enemies.is_empty() else {}
	_check("shadow.22.guardian_tier", r22.floor == 22 and str(g22.get("tier", "")) == "guardian", [r22.floor, g22.get("tier")])
	_check("shadow.22.new_values", g22.get("new") is Dictionary and int(g22.new.mhp) > 0 and g22.new.atk != null, g22.get("new"))
	_check("shadow.22.pending_mech_over", _pend_has(r22, "机制超预算"), r22.pending)
	_check("shadow.22.pending_d298", _pend_has(r22, "D298"), r22.pending)
	var r29: Dictionary = reps[1]
	var g29: Dictionary = r29.enemies[0] if not r29.enemies.is_empty() else {}
	_check("shadow.29.guardian_new", r29.floor == 29 and str(g29.get("tier", "")) == "guardian" and g29.get("new") is Dictionary and int(g29.new.mhp) > 0, g29)
	_check("shadow.29.focus_m", not g29.get("focus", {}).is_empty(), g29.get("focus"))
	# 3. 缺基准线：不出新值、报「基准线未量」
	L.BASE_OVERRIDE = {}
	var nb := _battle(st, 458, true)
	_check("shadow.no_base_pending", _pend_has(nb[1], "基准线未量") and nb[1].enemies[0].new == null, nb[1].get("pending"))
	# 4. 罕见混编（非试点层，关 PILOT_ONLY 才跑）：分组、头目权重 200、十分罕见组修饰
	L.BASE_OVERRIDE = fx
	st.set_variable(20, 23)  # 修行进度：已过 22 层（非守层者场按修行进度层认层）
	st.set_variable(20, 12)  # 11 层：不是试点层
	var skip := _battle(st, 14, true)
	st.set_variable(20, 23)
	_check("shadow.pilot_only_skips", str(skip[1].get("skipped", "")) == "非试点层", skip[1].get("skipped"))
	L.PILOT_ONLY = false
	for troop in [10, 14]:
		var mx := _battle(st, troop, true)
		reps.append(mx[1])
		var gs: Array = mx[1].get("groups", [])
		var mg: Dictionary = gs[0] if gs.size() == 1 else {}
		_check("shadow.mix%d.one_minion_group_uncommon" % troop, str(mg.get("kind", "")) == "minion" and str(mg.get("tier", "")) == "uncommon" and mg.members.size() == 3, gs)
		if troop == 14:
			_check("shadow.mix14.very_uncommon_group_mod", "very_uncommon" in mg.get("group_mods", []) and int(mg.split.b_hp) == roundi(float(mg.b_hp) * 1.25), mg)
		var sp: Dictionary = mg.get("split", {})
		_check("shadow.mix%d.conserve" % troop, int(sp.get("pool", -1)) == int(sp.get("b_hp", -2)) and int(sp.get("out_total", -1)) == int(sp.get("b_out", -2)), sp)
	L.PILOT_ONLY = true
	L.BASE_OVERRIDE = {}
	# 5. 西游档：开关开着也不跑、八维与关着逐只相等（西游漩涡异化 XRiftAlien 用自己的随机流掷 ×1.5，与本卡无关，比对时先关掉）
	var was_rift := XRiftAlien.ENABLED
	XRiftAlien.ENABLED = false
	var xs := _state(false)
	L.BASE_OVERRIDE = fx
	var xoff := _battle(_state(false), 4, false)
	var xoff2 := _battle(_state(false), 4, false)
	var xon := _battle(_state(false), 4, true)
	L.BASE_OVERRIDE = {}
	_check("xiyou.on_no_report", (xon[1] as Dictionary).is_empty(), xon[1])
	_check("xiyou.control_off_eq_off", xoff[0] == xoff2[0], [xoff[0], xoff2[0]])
	_check("xiyou.on_eq_off_params", xoff[0] == xon[0], [xoff[0], xon[0]])
	_check("xiyou.troop458_on_eq_off", _battle(xs, 458, false)[0] == _battle(xs, 458, true)[0])
	XRiftAlien.ENABLED = was_rift


func _pend_has(rep: Dictionary, word: String) -> bool:
	for p in rep.get("pending", []):
		if str(p.what).find(word) >= 0:
			return true
	return false


# ---------------- 四、R1 返修 ----------------
static func _approx_casts(c: Dictionary, want: Dictionary) -> bool:
	if c.size() != want.size():
		return false
	for k in want:
		if not c.has(k) or absf(float(c[k]) - float(want[k])) > 1e-9:
			return false
	return true


func _setup_only(s: XState, troop: int) -> XBattleLogic:
	XState.current = s
	L.ENABLED = false
	seed(607)
	var lg := XBattleLogic.new()
	lg.level_roll = 0.0
	lg.setup(troop, s)
	return lg


func _r1(reps: Array) -> void:
	var T := func(id: int) -> Dictionary: return XDB.rec("Troops", id)
	var st := _state(true)
	# P1-1 ① 周期页：变量 844 随机 1～4 四选一，各 ¼；顶层 8111 单独 1 次（两场同构）
	for troop in [458, 465]:
		var w0 := L.walk_page(T.call(troop).pages[0].list, 0, st, true)
		_check("r1.p1.%d.page1_four_choose_one" % troop, _approx_casts(w0.casts, {6101: 0.25, 6102: 0.25, 6103: 0.25, 6104: 0.25, 8111: 1.0}) and w0.block.is_empty(), w0.casts)
	# ② 首回合页：变量 842 if／else 互斥（读开战时存档值），领域招照 DOMAIN_OFF 过滤
	st.set_variable(842, 0)
	var a0 := L.walk_page(T.call(458).pages[1].list, 0, st, true)
	var a1 := L.walk_page(T.call(465).pages[1].list, 0, st, true)
	st.set_variable(842, 1)
	var b0 := L.walk_page(T.call(458).pages[1].list, 0, st, true)
	var b1 := L.walk_page(T.call(465).pages[1].list, 0, st, true)
	var bon := L.walk_page(T.call(458).pages[1].list, 0, st, false)
	st.set_variable(842, 0)
	_check("r1.p1.458.turn1_if_side", _approx_casts(a0.casts, {8111: 1.0}) and 6070 in a0.filtered and not 6071 in a0.filtered and absf(float(a0.heal) - 1.0) < 1e-9, a0)
	_check("r1.p1.465.turn1_if_side", _approx_casts(a1.casts, {6105: 1.0, 6107: 1.0, 8111: 1.0}) and 6070 in a1.filtered, a1)
	_check("r1.p1.458.turn1_else_side_exclusive", b0.casts.is_empty() and 6071 in b0.filtered and not 6070 in b0.filtered, b0)
	_check("r1.p1.465.turn1_else_side_exclusive", b1.casts.is_empty() and 6071 in b1.filtered, b1)
	_check("r1.p1.domain_on_not_filtered", _approx_casts(bon.casts, {6071: 1.0}) and bon.filtered.is_empty(), bon)
	# ③ 22 层血线页：变量 853＝1 才走（回满＋三眼神光＋回归＋8111），＝0 整页不放
	st.set_variable(853, 1)
	var h1 := L.walk_page(T.call(458).pages[2].list, 0, st, true)
	st.set_variable(853, 0)
	var h0 := L.walk_page(T.call(458).pages[2].list, 0, st, true)
	_check("r1.p1.458.hp_page_853_on", _approx_casts(h1.casts, {6105: 1.0, 3560: 1.0, 8111: 1.0}) and absf(float(h1.heal) - 1.0) < 1e-9, h1)
	_check("r1.p1.458.hp_page_853_off", h0.casts.is_empty() and float(h0.heal) == 0.0, h0)
	# ④ 真实场轨迹：第 3、6 回合每种天道招 ¼（不是 1），8111 第 1、3、6 回合各 1
	var fx := {}
	for f in range(1, 37):
		fx[str(f)] = {"jianxian": _fixture()}
	for troop in [458, 465]:
		var lg := _setup_only(st, troop)
		var f := 22 if troop == 458 else 29
		var tb := L.build_traj(lg, lg.enemies[0], 0, "guardian", f, "jianxian", _fixture(), 8, 8000)
		var pt := {}
		for u in tb.traj.uses:
			pt[str(u.skill)] = u.per_turn
		var ok := true
		for k in ["6101", "6102", "6103"]:
			if pt.has(k):
				ok = ok and _near(pt[k][2], 0.25, 1e-9) and _near(pt[k][5], 0.25, 1e-9) and _near(pt[k][0], 0.0, 1e-9)
			else:
				ok = false
		_check("r1.p1.%d.traj_quarter_per_kind" % troop, ok and tb.block.is_empty(), [pt, tb.block])
	# R2（T996 新口径）：1460 已从 enemy_line.json 的 addon_states／dr_states 清空，不再重复算附伤与减伤；
	# 同时用合成 addon 轨迹保留对 turn_burst／direct_of 按 addon_w 分回合开关附伤的检验
	var mech_tab: Dictionary = L.table().get("mechanics", {})
	_check("r2.t996_1460_cleared", not (mech_tab.get("addon_states", {}) as Dictionary).has("1460")
		and not (mech_tab.get("dr_states", {}) as Dictionary).has("1460"),
		[mech_tab.get("addon_states"), mech_tab.get("dr_states")])
	for troop in [458, 465]:
		var f2 := 22 if troop == 458 else 29
		st.set_variable(842, 1)
		st.set_variable(853, 0)
		var lg1 := _setup_only(st, troop)
		var tb1 := L.build_traj(lg1, lg1.enemies[0], 0, "guardian", f2, "jianxian", _fixture(), 8, 8000)
		st.set_variable(842, 0)
		var lg0 := _setup_only(st, troop)
		var tb0 := L.build_traj(lg0, lg0.enemies[0], 0, "guardian", f2, "jianxian", _fixture(), 8, 8000)
		var tr1: Dictionary = tb1.traj
		# 新口径：8111 不再对应任何 addon_states／dr_states，真实轨迹无 1460 附伤与减伤
		var aw1: Array = tr1.get("addon_w", [])
		var aw0: Array = tb0.traj.get("addon_w", [])
		_check("r2.%d.842on_no_1460_addon_or_dr" % troop, aw1.is_empty() and (tr1.get("addon", {}) as Dictionary).is_empty() and (tb1.lin.get("dr", []) as Array).is_empty(), [aw1, tr1.get("addon"), tb1.lin.get("dr")])
		_check("r2.%d.842off_no_1460_addon_or_dr" % troop, aw0.is_empty() and (tb0.traj.get("addon", {}) as Dictionary).is_empty() and (tb0.lin.get("dr", []) as Array).is_empty(), [aw0, tb0.traj.get("addon"), tb0.lin.get("dr")])
		# 同一 x、无机制：真实轨迹各回合已不含 1460 附伤；另用合成 addon_w=[0,0,1..1] 验证 turn_burst／direct_of 仍按回合权生效
		var bare := tr1.duplicate(true)
		bare.addon = {}
		var x := 89
		var on1 := L.turn_burst(tr1, x, [], 40000.0)
		var off1 := L.turn_burst(bare, x, [], 40000.0)
		_check("r2.%d.real_traj_no_1460_addon" % troop, _near(float(on1.per_turn[0]), float(off1.per_turn[0]), 1e-6)
			and _near(float(on1.per_turn[2]), float(off1.per_turn[2]), 1e-6) and float(on1.per_turn[0]) > 0.0, [on1.per_turn, off1.per_turn])
		var syn := tr1.duplicate(true)
		syn.addon = {"atk": 100, "mat": 100}
		syn.addon_w = [0.0, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
		var syn_b := L.turn_burst(syn, x, [], 40000.0)
		_check("r2.%d.syn_addon_turn1_off_turn3_on" % troop, _near(float(syn_b.per_turn[0]), float(off1.per_turn[0]), 1e-6)
			and float(syn_b.per_turn[2]) > float(off1.per_turn[2]) + 1.0, [syn_b.per_turn, off1.per_turn])
		# 首回合直伤（平均直伤里首回合那份）不含第 3 回合起生效的附伤：只留首回合时 direct_of 与去附伤一致
		var one := syn.duplicate(true)
		for u in one.uses:
			var pt0: Array = (u.per_turn as Array).duplicate()
			for t in range(1, pt0.size()):
				pt0[t] = 0.0
			u.per_turn = pt0
		var one_bare := one.duplicate(true)
		one_bare.addon = {}
		_check("r2.%d.direct_turn1_no_addon" % troop, _near(L.direct_of(one, x), L.direct_of(one_bare, x), 1e-6), [L.direct_of(one, x), L.direct_of(one_bare, x)])
	st.set_variable(842, 0)
	# P1-2 ① 两成员同回合各扣 3,000、E＝40,000：各 7.5% ＜ 8%，组、全场 15% 都要报超额
	var rows := [
		{"idx": 0, "mech": 0.0, "out": 3000, "turn_detail": [3000.0, 0.0], "direct": 3000.0, "target": 3000.0, "at_min": false},
		{"idx": 1, "mech": 0.0, "out": 3000, "turn_detail": [3000.0, 0.0], "direct": 3000.0, "target": 3000.0, "at_min": false}]
	var rep := {"enemies": rows}
	var pend: Array = []
	L._aggregate(rep, rows, [{"kind": "minion", "tier": "minion", "members": [0, 1]}], 2, 40000.0, pend)
	_check("r1.p2.stack_group_15pct", _pend_has({"pending": pend}, "组「minion」最重一回合（第 1 回合）15.0%"), pend)
	_check("r1.p2.stack_field_15pct", _near(rep.field.pct, 15.0, 1e-6) and int(rep.field.cap) == 8 and _pend_has({"pending": pend}, "超额：全场"), rep.field)
	# ② 机制 80% 组级判：两成员各 M 70%、30% → 组 ΣM 50% 不报；改成 90%／80% → 组报一次
	var rows2 := [
		{"idx": 0, "mech": 700.0, "out": 1000, "turn_detail": [100.0], "direct": 400.0, "target": 300.0, "at_min": true},
		{"idx": 1, "mech": 300.0, "out": 1000, "turn_detail": [100.0], "direct": 700.0, "target": 700.0, "at_min": false}]
	var p2: Array = []
	L._aggregate({"enemies": rows2}, rows2, [{"kind": "minion", "tier": "minion", "members": [0, 1]}], 1, 1e9, p2)
	_check("r1.p2.mech_group_level_not_member", not _pend_has({"pending": p2}, "机制超预算") and _pend_has({"pending": p2}, "直伤取下限 x_min，超出 100"), p2)
	rows2[0].mech = 900.0
	rows2[1].mech = 800.0
	var p3: Array = []
	L._aggregate({"enemies": rows2}, rows2, [{"kind": "minion", "tier": "minion", "members": [0, 1]}], 1, 1e9, p3)
	_check("r1.p2.mech_group_over", _pend_has({"pending": p3}, "机制超预算（组「minion」）"), p3)
	# ③ 有成员没出明细 → 组、全场只报不全
	var rows3 := [{"idx": 0, "mech": 0.0, "out": 1, "turn_detail": [1.0]}, {"idx": 1}]
	var p4: Array = []
	var rep3 := {"enemies": rows3}
	L._aggregate(rep3, rows3, [{"kind": "minion", "tier": "minion", "members": [0, 1]}], 1, 100.0, p4)
	_check("r1.p2.incomplete_not_judged", bool(rep3.field.get("incomplete", false)) and _pend_has({"pending": p4}, "合计不全"), [rep3, p4])
	# ④ 22 层真实场：整回合明细含持续伤害（逐回合不降）、用解出的 m；单组时全场＝组
	var r22: Dictionary = reps[0]
	var g22: Dictionary = r22.groups[-1] if not r22.groups.is_empty() else {}
	var e22: Dictionary = r22.enemies[0]
	var td: Array = e22.get("turn_detail", [])
	_check("r1.p2.22.detail_has_dot", td.size() == 8 and g22.has("turn_burst") and r22.has("field") and _near(r22.field.pct, g22.turn_burst.pct, 1e-6), [td, g22.get("turn_burst"), r22.get("field")])
	var lg22 := _setup_only(st, 458)
	var tb22 := L.build_traj(lg22, lg22.enemies[0], 0, "guardian", 22, "jianxian", _fixture(), 8, 8000)
	var mono := true
	for t in range(1, 8):
		mono = mono and float(tb22.mech_turn[t]) >= float(tb22.mech_turn[t - 1]) - 1e-9
	var m_ok := true
	for t in 8:
		m_ok = m_ok and td.size() == 8 and float(td[t]) >= float(tb22.mech_turn[t]) - 1e-6
	_check("r1.p2.22.mech_turn_dot", float(tb22.mech_turn[7]) > 0.0 and mono and m_ok and _near(L.mech_dot(15, _team(), [[1.0], [1.0], [1.0], [1.0]], 1), 6000.0, 1e-6), tb22.mech_turn)
	var foc_on := L.turn_burst(_traj22(), 66, [], 40000.0, {"3560": 12119})
	var foc_off := L.turn_burst(_traj22(), 66, [], 40000.0)
	# 第 4 回合集火 4/3 次（常规 ⅓＋血线强制 1）、成长 103%：解出的 m 让每次实扣 40%×9000＝3600（含附伤 195），比只算附伤多 (3600−195)×4/3×1.03（T889 新公式的 x、m）
	_check("r1.p2.focus_uses_solved_m", _near(float(foc_on.per_turn[3]) - float(foc_off.per_turn[3]), (3600.0 - 195.0) * 4.0 / 3.0 * 1.03, 1.0), [foc_on.per_turn[3], foc_off.per_turn[3]])
	# P2-2 非艰险：本档参考队、S、L 读本档；直接实量分支不要 R
	var tbl: Dictionary = L.table()
	var keep := [tbl.difficulty.Q.duplicate(true), tbl.difficulty.floor_overrides.duplicate(true)]
	tbl.difficulty.Q["lianyu"] = [150, 150, 150, 150, 150, 150]
	tbl.difficulty.floor_overrides["22"] = {"lianyu": {"E_direct": 82000}}
	var lian := _fixture()
	lian.S = 777
	lian.L = 333
	lian.team = _team()
	for m in lian.team:
		m.mhp = int(m.mhp) * 2
	var fx2 := {}
	for f in range(1, 37):
		fx2[str(f)] = {"jianxian": _fixture(), "lianyu": lian}
	L.BASE_OVERRIDE = fx2
	var sl := _state_d(true, "lianyu")
	var on2 := _battle(sl, 458, true)
	var r2: Dictionary = on2[1]
	var n2 = r2.get("enemies", [{}])[0].get("new", null)
	_check("r1.p22.direct_branch_no_R", str(r2.get("branch", "")) == "direct" and _near(r2.get("U", 0.0), 82000.0 * 175.0 / 100.0 / 12.0, 1e-6) and _near(r2.get("E_now", 0.0), 82000.0, 1e-6), [r2.get("branch"), r2.get("U"), r2.get("pending")])
	_check("r1.p22.reads_this_diff_base", n2 is Dictionary and int(n2.agi) == 777 and int(n2.luk) == 333, n2)
	tbl.difficulty.floor_overrides["22"] = {}
	var on3 := _battle(sl, 458, true)
	_check("r1.p22.seg_branch_needs_R", _pend_has(on3[1], "难度系数未量") and on3[1].enemies[0].new == null, on3[1].get("pending"))
	tbl.difficulty.Q = keep[0]
	tbl.difficulty.floor_overrides = keep[1]
	L.BASE_OVERRIDE = {}
	# P2-1 组级修饰个体组也收、成员级不收；33 层 469 同槽变身
	_check("r1.p21.group_mods_individual", L._group_mods([{"mods": ["eternal"]}]) == ["eternal"] and L._group_mods([{"mods": ["alien"]}]).is_empty())
	_check("r1.p21.not_alien_empty", L.alien_mod(lg22, lg22.enemies[0]).is_empty())
	L.BASE_OVERRIDE = fx
	L.PILOT_ONLY = false
	var on33 := _battle(st, 469, true)
	L.PILOT_ONLY = true
	L.BASE_OVERRIDE = {}
	# 【T879】同槽变身已支持：33 层出得来血、攻，两段同一个最大生命
	var e33: Dictionary = on33[1].enemies[0]
	_check("t879.33_transform_solved", int(on33[1].get("floor", 0)) == 33 and _pend_has(on33[1], "变身成敌人 930") and e33.new is Dictionary and int(e33.new.mhp) > 0 and e33.new.atk != null and not bool(on33[1].get("field", {}).get("incomplete", false)), [e33.new, e33.flags])
	_check("t879.33_two_phases", e33.get("phases", []).size() == 2 and int(e33.phases[1].id) == 930 and int(e33.phases[1].mhp) == int(e33.phases[0].mhp), e33.get("phases"))
	# P3-1 魔法、幸运列
	var md := L.report_markdown([reps[0]])
	var e0: Dictionary = reps[0].enemies[0]
	_check("r1.p31.columns", md.find("新 魔法（待判）") >= 0 and md.find("新 幸运") >= 0 and e0.new is Dictionary and int(e0.new.mmp) >= int(e0.old.mmp) and str(e0.get("mmp_status", "")).begins_with("待判"), md.left(400))


func _state_d(tianqi: bool, dk: String) -> XState:
	var lineup := [1, 2, 8, 9, 10]
	var s := XTianqi.start_new_game(3, dk, lineup)
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	var legacy := XTianqi.legacy_of(dk)
	for i in range(1, 9):
		s.flags["DCultyL%d" % i] = i == legacy
	s.map_id = 4
	s.random_master = "6070000000000001"  # T821 P3-3：固定主随机种子，避免按段异化随机触发导致 t879.floor.line_death_ 时红时绿
	XState.current = s
	return s


func _run() -> void:
	XMessageBox.auto = true
	MVInterpreter.fixed_random = 0.5
	XEnemy.force_roll = 100.0
	var was := [L.ENABLED, L.PILOT_ONLY]
	_examples()
	_parts()
	var reps: Array = []
	_shadow(reps)
	_r1(reps)
	_t879()
	_floor_by()
	L.ENABLED = was[0]
	L.PILOT_ONLY = was[1]
	XEnemy.force_roll = -1.0
	var out := OS.get_environment("T607_REPORT")
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f != null:
			f.store_string("# T607 影子模式新旧对照（基准线为 §2.6.7 示意值，不是实量；新值不当通过）\n\n" + L.report_markdown(reps))
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", r.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


# ---------------- T879：多阶段、按回合回满、无关分支、再动、待判招拆招、不打人的 ----------------

func _t879() -> void:
	var a := L.timeline_of(8, [], [])
	_check("t879.line.plain", _near(a.pool, 100.0, 1e-9) and _near(a.start[4].hp, 50.0, 1e-9) and a.phases.size() == 1, a)
	var b := L.timeline_of(8, [], [{"hp": 20, "heal": 1.0, "to": 0, "key": 2}])
	_check("t879.line.heal_at_20", _near(b.pool, 180.0, 1e-9) and int(b.line_turn[2]) == 4, b)
	var c := L.timeline_of(8, [], [{"hp": 10, "heal": 1.0, "to": 930, "key": 3}, {"hp": 30, "heal": 1.0, "to": 0, "key": 2}])
	_check("t879.line.heal_then_transform", _near(c.pool, 260.0, 1e-9) and int(c.line_turn[2]) == 3 and int(c.line_turn[3]) == 5 and c.phases.size() == 2 and int(c.start[5].phase) == 1, c)
	var c2 := L.timeline_of(8, [], [{"hp": 10, "heal": 0.0, "to": 930, "key": 3}], 2.0)
	_check("t879.line.transform_no_heal_keeps_blood", _near(c2.pool, 100.0, 1e-9), c2)   # 90 ＋ 剩的 10，不凭空多血
	var d := L.timeline_of(8, [{"t": 1, "heal": 1.0, "to": 0}, {"t": 2, "heal": 1.0, "to": 0}, {"t": 3, "heal": 1.0, "to": 0}, {"t": 4, "heal": 1.0, "to": 175}], [])
	_check("t879.line.turn_heals_last_leg", _near(d.pool, 160.0, 1e-9) and int(d.start[3].phase) == 1 and _near(d.start[7].hp, 20.0, 1e-9), d)
	var g := L.timeline_of(8, [{"t": 4, "heal": 1.0, "to": 0}, {"t": 6, "heal": 1.0, "to": 0}], [])
	_check("t879.line.turn_heals_longest_leg", _near(g.pool, 800.0 / 3.0, 1e-9), g)
	# 1 层嘤嘤怪：四页都是「某人在队就给他上状态」，不碰战斗账 → 不挡；有出伤指令的认不出条件照旧挡
	var st := _state(true)
	for pi in range(1, 5):
		var w := L.walk_page(XDB.rec("Troops", 1).pages[pi].list, 0, st, true)
		_check("t879.walk.t1_page%d_skipped" % (pi + 1), w.block.is_empty() and w.casts.is_empty(), w.block)
	var bad := [{"code": 111, "indent": 0, "parameters": [4, 4, 0]}, {"code": 339, "indent": 1, "parameters": [0, 0, 1, -2]}, {"code": 0, "indent": 1, "parameters": []}, {"code": 412, "indent": 0, "parameters": []}]
	_check("t879.walk.touching_branch_still_blocks", not L.walk_page(bad, 0, st, true).block.is_empty())
	# 真实敌群：两段、再动、待判招、不打人的都出得来
	var fx := _fixture()
	for q in [[165, 16, "boss", 2], [466, 30, "guardian", 2], [467, 31, "guardian", 2], [468, 32, "guardian", 2], [469, 33, "guardian", 2], [818, 31, "boss", 2], [2004, 28, "boss", 1], [2019, 31, "boss", 1], [2025, 26, "boss", 1], [823, 17, "boss", 1], [662, 1, "boss", 1]]:
		var lg := _setup_only(st, int(q[0]))
		var tb := L.build_traj(lg, lg.enemies[0], 0, str(q[2]), int(q[1]), "jianxian", fx, 8, 8000)
		_check("t879.traj.%d_no_block" % int(q[0]), tb.block.is_empty() and tb.phases.size() == int(q[3]) and tb.unresolved.is_empty(), [tb.block, tb.phases, tb.unresolved])
		if int(q[0]) == 662:
			var nd := L._no_direct(tb, 1000.0, 0.0)
			_check("t879.no_direct_one_pct", tb.traj.uses.is_empty() and int(nd.x) == maxi(1, roundi(float(tb.traj.A) / 100.0)) and nd.atk != null, nd)
		else:
			_check("t879.traj.%d_has_hits" % int(q[0]), not tb.traj.uses.is_empty() and L.xmin_skill(tb.traj) != "", tb.traj.uses.size())
	var lg33 := _setup_only(st, 469)
	_check("t879.extra_actions_33", _near(L.extra_actions(lg33.enemies[0], 537), 2.25, 1e-6) and _near(L.extra_actions(null, 930), 1.5, 1e-6), [L.extra_actions(lg33.enemies[0], 537), L.extra_actions(null, 930)])
	var lg823 := _setup_only(st, 823)
	var tb8 := L.build_traj(lg823, lg823.enemies[0], 0, "boss", 17, "jianxian", fx, 8, 3000)
	# 雷霆万钧、以炁化实各半，非第 3、6 回合每招全队只扣一次 10%：6/8 × 10% × 全队生命
	var e_tot := 0.0
	for m in fx.team:
		e_tot += float(m.mhp)
	_check("t879.823_hp_pct_once", _near(tb8.mech, e_tot * 0.1 * 6.0 / 8.0, 1.0), [tb8.mech, e_tot])
	# T994 返修1（P2-1／P1-1／P2-3）：验证生成器读 conditional_extra_segments（总段数反解）、mixed_tail_scope（余波份额）与 8084 圣之制裁
	# T825（E935 圣劫使 8084）：E935 固定 2 动（code=61 +1），每动全队只扣一次 10% → 每回合机制扣血 2×10%×e_tot（非原版 20%×2）
	var lg825 := _setup_only(st, 825)
	var tb825 := L.build_traj(lg825, lg825.enemies[0], 0, "boss", 34, "jianxian", fx, 8, 3000)
	_check("t994.825_8084_hp_once_10pct", tb825.unresolved.is_empty() and _near(tb825.mech, e_tot * 0.2, 1.0) and tb825.traj.skills.has("8084"), [tb825.unresolved, tb825.mech, tb825.traj.skills.keys()])
	# T695（E814 恶·如来 4332）：随机 2 人不重复 + 全体余波只打一次 → 4 人队每人 sel=0.75，conc=1，segments=2
	var lg695 := _setup_only(st, 695)
	var tb695 := L.build_traj(lg695, lg695.enemies[0], 0, "boss", 28, "jianxian", fx, 8, 8000)
	var u4332: Array = (tb695.traj.uses as Array).filter(func(u): return str(u.skill) == "4332")
	_check("t994.4332_tail_sel_075_conc_1", not u4332.is_empty() and _near(float(u4332[0].sel[0]), 0.75, 1e-6)
		and int(tb695.traj.skills["4332"].conc) == 1 and int(tb695.traj.skills["4332"].segments) == 2, [u4332, tb695.traj.skills.get("4332")])
	# T447（E517 佛门大修 263）：单体 + 全体余波只打一次 → 4 人队每人 sel=0.625，conc=1，segments=2
	var lg447 := _setup_only(st, 447)
	var tb447 := L.build_traj(lg447, lg447.enemies[0], 0, "elite", 18, "jianxian", fx, 8, 8000)
	var u263: Array = (tb447.traj.uses as Array).filter(func(u): return str(u.skill) == "263")
	_check("t994.263_tail_sel_0625_conc_1", not u263.is_empty() and _near(float(u263[0].sel[0]), 0.625, 1e-6)
		and int(tb447.traj.skills["263"].conc) == 1 and int(tb447.traj.skills["263"].segments) == 2, [u263, tb447.traj.skills.get("263")])
	# 验证 mixed_tail_scope 真实影响反解攻击力（有余波 sel=0.625 比仅单体 sel=0.25 期望直伤高 2.5 倍 → 反解 x 显著更低）
	var t_tail: Dictionary = tb447.traj.duplicate(true)
	var t_notail: Dictionary = tb447.traj.duplicate(true)
	for uu in t_notail.uses:
		if str(uu.skill) == "263":
			uu.sel = [0.25, 0.25, 0.25, 0.25]
	var x_tail := int(L.solve_x(t_tail, 2000.0, 1).x)
	var x_notail := int(L.solve_x(t_notail, 2000.0, 1).x)
	_check("t994.263_tail_lowers_solved_x", x_tail > 0 and x_notail > x_tail, [x_tail, x_notail])
	# T840（E974 酒吞童子之影 2121）与条件段 754（E115）：conditional_extra_segments 按 max_total_count=3 计入 segments
	var lg840 := _setup_only(st, 840)
	var tb840 := L.build_traj(lg840, lg840.enemies[0], 0, "abyss", 30, "jianxian", fx, 8, 8000)
	_check("t994.2121_cond_max_total_3", tb840.traj.skills.has("2121") and int(tb840.traj.skills["2121"].segments) == 3, tb840.traj.skills.get("2121"))
	var lg112 := _setup_only(st, 112)
	var tb112 := L.build_traj(lg112, lg112.enemies[0], 0, "minion", 10, "jianxian", fx, 8, 8000)
	_check("t994.754_cond_max_total_3", tb112.traj.skills.has("754") and int(tb112.traj.skills["754"].segments) == 3, tb112.traj.skills.get("754"))
	XZhenqi.battle = {}


# ---------------- T879：按哪层算（D505、D506，enemy_line.json 的 floor_by） ----------------

func _floor_by() -> void:
	var st := _state(true)
	st.set_variable(20, 13)   # 打过 12 层
	# [敌群, 地图, 层, 档, 按哪条, 名]
	for q in [[466, 4, 30, "", "guardian", "守层者在大厅开也按本层"], [661, 82, 16, "boss", "troop", "主席在勇者之塔"], [661, 5, 16, "boss", "troop", "主席在 1 层，不随图变"],
			[823, 5, 17, "boss", "level", "小明 45 级，在 1 层点"], [823, 4, 17, "boss", "level", "小明 45 级，在大厅点"], [2028, 4, 19, "boss", "level", "夏娜 50 级"],
			[825, 146, 34, "boss", "level", "小明 80 级，在 30 层点；打完 33 层才开 80 级"],
			[901, 4, 17, "boss", "level", "张三丰突破：901 不是闭关开的"], [903, 4, 12, "guardian", "trial", "神兵跟修行进度"],
			[291, 83, 16, "", "map", "勇者之塔二层不当 2 层"], [30, 186, 30, "", "map", "神魔战场写死"], [30, 87, 31, "", "map", "毒蛇沼泽"], [30, 106, 14, "", "map", "演武遗迹"], [30, 189, 16, "", "map", "城隍庙以后加怪也按 16"], [30, 13, 6, "", "map_name", "地图写着层号"], [30, 4, 12, "", "progress", "大厅没层，按进度"]]:
		st.map_id = int(q[1])
		var fi := L.floor_info(_setup_only(st, int(q[0])), st)
		_check("t879.floor.%d@%d %s" % [int(q[0]), int(q[1]), q[5]], int(fi.floor) == int(q[2]) and str(fi.tier) == str(q[3]) and str(fi.src) == str(q[4]) and str(fi.excluded) == "", fi)
	# 骑士线剧情战：死亡线两场单独写层，不跟勇者之塔变 16；别的线照地图。同一个敌群平常打还是 16
	var lw = st.flags.tianqi.get("line", "")
	var seg_was := XTianqiSegAlien.ENABLED
	XTianqiSegAlien.ENABLED = false  # 隔离按段异化随机（orb_seed 不定），此处只验骑士线预设异化与楼层归属
	for q in [["death", "omen", 291, 82, 5, "preset"], ["death", "spread", 294, 84, 5, "preset"], ["death", "", 291, 82, 16, "map"], ["war", "omen", 30, 13, 6, "map_name"], ["plague", "spread", 248, 61, 7, "map_name"]]:
		st.random_master = "6070000000000001"
		st.battle_serial = 0
		st.flags.tianqi["line"] = q[0]
		st.map_id = int(q[3])
		if q[1] != "":
			(XTianqiDeathAlien if q[0] == "death" else XTianqiWarAlien if q[0] == "war" else XTianqiPlagueAlien).prepare(q[1], st)
		var lp := _setup_only(st, int(q[2]))
		var fp := L.floor_info(lp, st)
		_check("t879.floor.line_%s_%s" % [q[0], q[1]], lp.has_meta(L.LINE_ALIEN[q[0]]) == (q[1] != "") and int(fp.floor) == int(q[4]) and str(fp.src) == str(q[5]), [lp.has_meta(L.LINE_ALIEN[q[0]]), fp])
	XTianqiSegAlien.ENABLED = seg_was
	st.flags.tianqi["line"] = lw
	# 七印第三场借的是守层者的敌群号，层照揭印层、首领用天外首领；七印书卷只借规则，层不变
	st.map_id = 54
	var line_was = st.flags.tianqi.get("line", "")
	st.flags.tianqi["line"] = "war"   # 没选线的档七印不开
	XTianqiQiyinRule.prepare("bai", true, {})
	var lq := _setup_only(st, 52)
	var qi := L.floor_info(lq, st)
	_check("t879.floor.seal_boss", int(qi.floor) == 31 and str(qi.src) == "seal" and XGuardianRework.troop_floor(lq) == 7, qi)
	L.PILOT_ONLY = false
	var qr: Array = L.shadow_report(lq, st).get("enemies", [])
	L.PILOT_ONLY = true
	_check("t879.floor.seal_tiers", qr.filter(func(x): return str(x.tier) == "outer").size() == 1 and qr.all(func(x): return str(x.tier) in ["outer", "elite"]), qr.map(func(x): return x.tier))
	lq.get_meta(XTianqiQiyinRule.META)["enemy_only"] = true
	_check("t879.floor.seal_scroll", int(L.floor_info(lq, st).floor) == 7, L.floor_info(lq, st))
	st.flags.tianqi["line"] = line_was
	st.map_id = 5
	_check("t879.floor.ma_excluded", str(L.floor_info(_setup_only(st, 662), st).excluded) != "")
	_check("t879.floor.ma_no_values", str(L.shadow_report(_setup_only(st, 662), st).get("skipped", "")).contains("D506"))
	# 小明 60、75 级同一敌群：取本人够得着的最高一级，没到 60 也按 60
	XTianqi._joining = true
	st.add_actor(99)
	XTianqi._joining = false
	st.actor_max_level = 99
	for lv in [[45, 23], [60, 23], [74, 23], [75, 29], [81, 29]]:
		st.actor(99).change_level_mv(lv[0])
		_check("t879.floor.824_lv%d" % lv[0], int(L.floor_info(_setup_only(st, 824), st).floor) == lv[1], [st.actor(99).level, L.floor_info(_setup_only(st, 824), st)])
	_check("t879.floor.level_rows", L.level_floor(10) == 1 and L.level_floor(46) == 18 and L.level_floor(99) == 36, [L.level_floor(10), L.level_floor(46), L.level_floor(99)])
	XZhenqi.battle = {}
