extends "res://tests/virtual_player/k_calibrate.gd"
## T445：沿用 K 探针的养成与木桩，显式装书；--t444 重跑第二批之前的狗逍遥核算。
## godot --headless --audio-driver Dummy --path <工程> res://tests/virtual_player/t445_book_probe.tscn --
##   --tier=all --actors=95,122,163,167,1,2,22,3,12,18 --book-build=normal --noisy --seed=1
## --book-build=normal|empty|balanced|extreme|lianyu|zhengdao；T444 单段重量用 --t444 --single --actors=1。
## lianyu：D281，T438 炼狱 C 模板的单人输出配法，只装有效秘籍格内的书（D282 8/6/5）。
## zhengdao：T488，T438 证道 D 模板满配（Lv81、100% 熟练度/烙印、3 槽极品词条、D282 9/7/6 秘籍格、0 抽奖书），与 lianyu 同口径。
## --t488-proposal：T488 开关式试改（默认关闭，仅内存覆写，不改正式数据表；供 Kyo 拍板前量数验证）。
## --noisy --seed=101/202/303 为随机样本；不带 --noisy 跑确定值。JSON 输出可加 --out=<路径>。
## T645：--team-contribution [--difficulty=<单档>] [--out=<路径>] 走 T502 编组的 D271 对照；--no-t645 可量覆盖前。

const D271 := preload("res://tests/virtual_player/t438_d271_benchmark.gd")
const LIANYU := "lianyu"
const ZHENGDAO := "zhengdao"
const LIANYU_FLOOR := 36
const DAMAGE_ROLE := "输出"
# T502：绑定型超强者（176 屠苏、177 璇）编组探针：
# - 176 屠苏：2 人编组（屠苏＋标准强者 1 狗逍遥，化武绑定＋开刃＋锁定／和鸣，持武者放武装技）
# - 177 璇：天启篇标准 4 人场（璇＋主宿主 1 狗逍遥＋2 星影 22 维利／2 绿司机，手动列星 2 星影棱光）；
#   另监控 2 人编组（璇＋1 狗逍遥）星契自律＋同调的峰值确认不越 3.5×。
const BIND_HOST_ID := 1
const XUAN_SHADOW_IDS := [22, 2]

const EXTREME := [6308, 6328, 6530, 6652, 6307, 6327, 6529, 6660, 6316, 6315, 6528, 6616, 6661,
	6312, 6653, 6662, 6610, 6311, 6658, 6672, 10436, 6651, 6606, 6618, 6509]
const BALANCED_UTILITY := [6504, 6613, 6625, 10432, 6508, 6304, 6563, 6336, 6332, 6664]
# T445 的固定清单，供旧探针对照。
const NORMAL_SECRETS := {
	95: [2471, 2480, 488, 6159], 122: [2472, 2480, 489], 163: [2471, 2480, 488], 167: [2478, 2480, 489],
	1: [2471, 2480, 6159, 488], 2: [2471, 2480, 489, 6159, 488, 6139], 22: [2471, 2480, 488, 6139, 489, 6159],
	3: [2471, 2480, 488, 489, 6139, 6159],
	12: [2472, 2480, 488, 489, 6139, 6159],
	18: [2472, 2480, 488, 489, 6139, 6159],
}
const LIANYU_SLOTS := {XTier.SUPER: 5, XTier.STRONG: 6, XTier.WEAK: 8}
const ZHENGDAO_SLOTS := {XTier.SUPER: 6, XTier.STRONG: 7, XTier.WEAK: 9}
# D282：先装本角色主系、通用增伤，再以体能和资源类补足。每本都经运行时占格校验。
# T488（修 T471 R2 P2-4）：对齐 5 名角色主系元素秘籍（122 巨龙物理、167 黑龙黑暗、
# 2 绿司机因 2476 风龙原表误写 passiveELUP05 雷电，改用自然秘籍 2780 《御风决·真》、
# 3 艾坤恶龙大地、18 雪清寒九头龙寒冰；12 斯盖主系物理前置）。
const LIANYU_SECRETS := {
	95: [2471, 2480, 6139, 6159, 488], 122: [2471, 2480, 6139, 6159, 489],
	163: [2471, 2480, 6139, 6159, 488], 167: [2479, 2480, 6139, 6159, 489],
	1: [2471, 2480, 6139, 6159, 488, 489], 2: [2780, 2480, 6139, 6159, 488, 489],
	22: [2471, 2480, 6139, 6159, 488, 489],
	# T496：其余 14 名超强者按自然体质（actor_nature.json）配主系书，无属性者走 2471 物理（与 95/163 同口径）；
	# 奥术 2477 原表误标雷电，奈叶改用 2782 《虚空经·真》（与绿司机 2780 同类）。
	168: [2472, 2480, 6139, 6159, 488], 173: [2471, 2480, 6139, 6159, 488],
	172: [2471, 2480, 6139, 6159, 488], 11: [2471, 2480, 6139, 6159, 488],
	180: [2471, 2480, 6139, 6159, 489], 152: [2471, 2480, 6139, 6159, 488],
	175: [2780, 2480, 6139, 6159, 489], 108: [2782, 2480, 6139, 6159, 489],
	171: [2471, 2480, 6139, 6159, 488], 176: [2471, 2480, 6139, 6159, 488],
	177: [2471, 2480, 6139, 6159, 489], 169: [2475, 2480, 6139, 6159, 488],
	107: [2471, 2480, 6139, 6159, 488], 179: [2472, 2480, 6139, 6159, 488],
	# T662：181 芙空（空间＋物理，物攻超强者 5 格）、182 咩咩子（无属性物理，物攻超强者 5 格），与 95/163/173/172/152/171 同口径
	181: [2471, 2480, 6139, 6159, 488], 182: [2471, 2480, 6139, 6159, 488],
	3: [2474, 2480, 6139, 6159, 488, 489, 490, 2471],
	12: [2471, 2480, 6139, 6159, 488, 489, 490, 2472],
	18: [2473, 2480, 6139, 6159, 488, 489, 490, 2471],
}
# D282 证道比炼狱三档各多 1 格（6/7/9），追加通用增伤秘籍 2756 苍天在上（爆伤+7%、终伤+7%）。
const ZHENGDAO_EXTRA_SECRET := 2756
# 依角色主招要求或招牌武器选类。无武器要求的纯法系走法杖。
const LIANYU_WEAPONS := {
	99: "dagger",   # 小明进基线的是唐门（kit_need.gd），本门武器匕首
	95: "katana", 122: "katana", 163: "fist", 167: "staff",
	1: "sword", 2: "staff", 22: "fist", 3: "staff", 12: "sword", 18: "sword",
	# T496：其余超强者；里德招式限斧/矛、黄泉限太刀、流萤限剑，其余按主属性（魔攻走法杖）。
	168: "sword", 173: "fist", 172: "katana", 11: "axe", 180: "staff", 152: "sword", 175: "sword",
	108: "staff", 171: "sword", 176: "sword", 177: "staff", 169: "katana", 107: "spear", 179: "sword",
}
# 同一木桩下强制量这些核查点，只用于定位；正常样本通过出招菜单触发变招。
const VARIANT_DIAGNOSTICS := {1: [4749], 2: [4759, 4760], 22: [3776]}
# T488 方案 A（维持 Kyo 原定档位倍率 1.0/1.5/2.5，收拢三档主招总系数范围与同档离群；全整数系数）。
# 仅在显式传入 --t488-proposal 时于内存覆写，不写入正式表，待 Kyo 拍板后再另开实现卡。
const T488_PROPOSAL_SKILLS := {
	# 超强者（等效总系数收拢至 8～11，含血量折算与常态余响；D209 次序：渡鸦第 1 > 拳一第 3 > 三笠第 11 > 狂刀第 15）
	9938: {"damage": {"stats": {"atk": 2, "mhp": 0.01}, "coef": 1}},
	9939: {"seq": [{"op": "keep_effects", "n": 4}]},
	10731: {"damage": {"stats": {"atk": 2, "mat": 1, "mhp": 0.01}, "coef": 1}},
	10729: {"damage": {"stats": {"atk": 1}, "coef": 2}},
	6026: {"damage": {"stats": {"atk": 4, "mhp": 0}, "coef": 1}},
	6027: {"damage": {"stats": {"atk": 1}, "coef": 5}},
	10125: {"damage": {"stats": {"mat": 1, "mhp": 0.01}, "coef": 1}, "seq": [{"op": "split_effects", "n": 4}]},
	# 强者（输出 9～12、辅助 8～9；维利九段拆每段 1，绿司机升档去小数 0.63，狗逍遥破魂对齐 12）
	4749: {"damage": {"stats": {"atk": 1}, "coef": 6}},
	3768: {"damage": {"stats": {"atk": 1}, "coef": 10}},
	3769: {"damage": {"stats": {"atk": 1}, "coef": 5}},
	3770: {"damage": {"stats": {"atk": 1}, "coef": 3}},
	3771: {"damage": {"stats": {"atk": 1}, "coef": 2}},
	3772: {"damage": {"stats": {"atk": 1}, "coef": 2}},
	3773: {"damage": {"stats": {"atk": 1}, "coef": 2}},
	3774: {"damage": {"stats": {"atk": 1}, "coef": 1}},
	3775: {"damage": {"stats": {"atk": 1}, "coef": 1}},
	3776: {"damage": {"stats": {"atk": 1}, "coef": 1}},
	3777: {"damage": {"stats": {"atk": 1}, "coef": 1}},
	504: {"damage": {"stats": {"mat": 1}, "coef": 9}},
	4755: {"damage": {"stats": {"mat": 1}, "coef": 9}},
	4757: {"damage": {"stats": {"mat": 1}, "coef": 9}},
	4759: {"damage": {"stats": {"mat": 1}, "coef": 9}},
	4756: {"damage": {"stats": {"mat": 1, "mmp": 0}, "coef": 1}},
	4758: {"damage": {"stats": {"mat": 1}, "coef": 1}},
	4760: {"damage": {"stats": {"mat": 1}, "coef": 1}},
	# 弱者（8～10：艾坤大灌篮 3×2=6 → 3×3=9 拉齐同档）
	506: {"damage": {"stats": {"mat": 1}, "coef": 3}},
}

var book_build := "normal"
var historical := false
var t488_proposal := false
var _t488_applied := false
var invalid := false
var _prime_forced := false
var k_scan := false  # T496：--k-scan 炼狱/证道配装不变，改用 K 探针 _measure_in（D209 量法：公式条件全中＋整次施放段数比）对照
var force_all := false  # T558（Kyo D292 补 11-27 事项 83 第 2 条）：--force-all-tiers 强者、弱者也像超强者一样强制量本角色全部改写伤害招（条件全中），六维输出用；缺省只超强者（平衡探针口径不变）
var cond_full := false  # T558 R3（Kyo 11-27 事项 83：「条件全中」要乘卡面条件倍率 → 乘）：--cond-full 强制量时整次施放合计再乘落地招卡面 conds「条件全中÷当下条件」（同 k_calibrate eff_full／_coef_now），且自然放得出的招也强制量；缺省关（平衡探针口径不变）
var act_tail := false  # T558 R4（修小o 核 P1-2）：--act-tail 每次施放 execute 之后再走 XBattleLogic.act 收尾的词条再释放、技能卡追加释放（battle_logic.gd 1457～1461），段数计进这次施放；缺省关（平衡探针口径不变）
var module_tail := true  # T580（Kyo 11-27 事项 83「算，另开小卡补」）：--act-tail 时再收 XBattleLogic.act 收尾里的角色模块追加（渡鸦收割／回响、饿狼追击、宿傩追斩、镜流追加段、屠苏剑气、云裳复演等），次序照 act()；--no-module-tail 回 T558 R4 口径
var race_tail := false  # T580 对照：--race-tail 再收种族收尾（XRaceBattle.finish：毒鸡汤、残响、反攻）；缺省不收（不是角色模块），只供交付单「若收会怎样」
var weak_tail := false  # T580 对照：--weak-tail 开根（root_begin）并收弱者专属词条派生（XTianqiWeakAffix.root_end：反击、追击）；缺省不收，同上
var module_prime := true  # T580（协调 11-27 选 A）：强制量条件全中时把模块收尾的触发状态按实战上限摆满（_prime_module）；--no-module-prime 关（对照用，分出摆状态带来的主招增量）
const MODULE_SUSPECT_X := 10.0  # T580 保险（协调 11-27）：模块段单段超过被量主招单段 10 倍的单列 tail_suspect，不计入
var bind_probe := true  # T502：炼狱/证道下对 176 屠苏（2 人化武）、177 璇（4 人列星＋2 人自律同调监控）启用编组探针；--no-bind-probe 回退单人对照
var mira_sovereignty := false  # T643 R1（验收 12）：--mira-sovereignty 给米拉木桩预挂 2593 物防崩解＋2594 魔防崩解＋敏捷下降，实测满终焉王权（+15%）口径；默认关
var fukong_route := "both"  # T662：--fukong-route=both|red|alien 量 181 芙空形态（默认两路都量）
var fukong_overload := false  # T662 R1：默认不预挂过载增伤（靠自身系数落位）；--fukong-overload 开（诊断对照用）
var miemiezi_base := false  # T662：--miemiezi-base 量 182 咩咩子 1～49 级基础态（默认 Lv81 棘王态）


func _is_d271_build() -> bool:
	return book_build in [LIANYU, ZHENGDAO]


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--team-contribution"):
		add_child(preload("res://tests/virtual_player/t645_team_contribution.gd").new())
		return
	# T580（T591 a2ad33fc9）起本探针自己关测试模式；T689 统一改走 vp_test_mode_guard（关不掉就拒跑），基类 k_calibrate 也会再核一次
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "t445_book_probe"):
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--book-build="):
			book_build = arg.trim_prefix("--book-build=")
		elif arg == "--t444":
			historical = true
		elif arg == "--t488-proposal":
			t488_proposal = true
		elif arg == "--k-scan":
			k_scan = true
		elif arg == "--force-all-tiers":
			force_all = true
		elif arg == "--cond-full":
			cond_full = true
		elif arg == "--act-tail":
			act_tail = true
		elif arg == "--no-module-tail":
			module_tail = false
		elif arg == "--no-module-prime":
			module_prime = false
		elif arg == "--race-tail":
			race_tail = true
		elif arg == "--weak-tail":
			weak_tail = true
		elif arg == "--no-bind-probe":
			bind_probe = false
		elif arg == "--no-t645":
			XTianqiBase.TUNE_T645 = false
			XTianqiSkills.reload_table()
		elif arg == "--no-d287":  # T496：关掉 D287 收拢覆盖层（改前对照）；k_calibrate 也会读到同一开关
			XTianqiBase.TUNE_D287 = false
			XTianqiBase.TUNE_T645 = false  # D287 前的 T502 木桩对照也关掉更新的辅助层
			XTianqiSkills.reload_table()
		elif arg == "--no-t643":  # T643：关掉 K-C 13 人落表覆盖层（改前对照）
			XTianqiBase.TUNE_T643 = false
			XTianqiSkills.reload_table()
		elif arg == "--mira-sovereignty":  # T643 R1（验收 12）：米拉满终焉王权三减益实测口径
			mira_sovereignty = true
		elif arg.begins_with("--fukong-route="):
			fukong_route = arg.trim_prefix("--fukong-route=")
		elif arg == "--fukong-overload":
			fukong_overload = true
		elif arg == "--no-fukong-overload":
			fukong_overload = false
		elif arg == "--miemiezi-base":
			miemiezi_base = true
	if book_build not in ["normal", "empty", "balanced", "extreme", LIANYU, ZHENGDAO]:
		push_error("未知量数配法：" + book_build)
		get_tree().quit(2)
		return
	if _is_d271_build() and (historical or not OS.get_cmdline_user_args().has("--noisy") or OS.get_cmdline_user_args().has("--single")):
		push_error("炼狱/证道实战档使用 --noisy 实测整次施放")
		get_tree().quit(2)
		return
	super._ready()


func _ensure_t488_proposal() -> void:
	if not t488_proposal or _t488_applied:
		return
	var data := XTianqiSkills.data()
	var skills_map: Dictionary = data.get("skills", {})
	for sid in T488_PROPOSAL_SKILLS:
		var k := str(sid)
		var cur = XTianqiSkills._skills.get(int(sid), {})
		var merged := XTianqiSkills.tune_merge(cur if cur is Dictionary else {}, T488_PROPOSAL_SKILLS[sid])
		XTianqiSkills._skills[int(sid)] = merged
		skills_map[k] = merged
	XTianqiSkills._recs.clear()
	_t488_applied = true


func _run() -> void:
	XTianqiFukong.test_free_route = true  # T920 选路锁死后，测试反复切路线的口子
	XTianqiLedger.violations.clear()
	_t488_applied = false
	if _is_d271_build():
		level = D271.floor_level_cap(LIANYU_FLOOR)
		gear_level = level - 1
		fabao_level = FABAO
		brand_pct = 100.0 if book_build == ZHENGDAO else 75.0
		if only.is_empty():
			only = NORMAL_SECRETS.keys()
			tier_arg = "all"
	if historical:
		XTianqiGeneralBooks.data()
		for sid in XTianqiGeneralBooks.data().get("groups", {}).get("remaining_books", []):
			XTianqiGeneralBooks._skills.erase(int(sid))
	super._run()
	report["t488_proposal"] = t488_proposal
	print("BOOK_PROBE " + JSON.stringify({"build": book_build, "historical": historical, "t488_proposal": t488_proposal,
		"violations": XTianqiLedger.violations.size(), "invalid": invalid, "rows": report.rows.size()}))
	if invalid or not XTianqiLedger.violations.is_empty() or (not only.is_empty() and report.rows.size() != only.size()):
		get_tree().quit.call_deferred(1)


func _secret_loadout(actor_id: int) -> Array:
	if book_build == LIANYU:
		return LIANYU_SECRETS.get(actor_id, []).duplicate()
	if book_build == ZHENGDAO:
		var list: Array = LIANYU_SECRETS.get(actor_id, []).duplicate()
		list.append(ZHENGDAO_EXTRA_SECRET)
		return list
	return NORMAL_SECRETS.get(actor_id, []).duplicate()


## T558：LIANYU_SECRETS 里没列的角色（六维全库量）按 T496 同口径自动配：自然体质主系书（actor_nature.json 第一个元素；没有或不在下表走 2471 物理）、
## 2480、6139、6159，再按格数补 488／489（主属性魔攻高先 489）、490、第二本主系书（2471，主系已是 2471 时取 2472）。证道另加 ZHENGDAO_EXTRA_SECRET。
const NATURE_BOOK := {1: 2471, 2: 2472, 3: 2473, 4: 2474, 5: 2475, 6: 2780, 7: 2782, 8: 2478, 9: 2479}
func _auto_loadout(a: XActor) -> Array:
	var nat: Array = XTianqiNature.natures_of_actor_id(int(a.actor_id))
	var main := int(NATURE_BOOK.get(int(nat[0]), 2471)) if not nat.is_empty() else 2471
	var magic := a.param(4) > a.param(2)
	var order := [main, 2480, 6139, 6159, 489 if magic else 488, 488 if magic else 489, 490, 2472 if main == 2471 else 2471]
	var n := XTianqiSecrets.limit(a) - (1 if book_build == ZHENGDAO else 0)
	var list := order.slice(0, clampi(n, 0, order.size()))
	if book_build == ZHENGDAO:
		list.append(ZHENGDAO_EXTRA_SECRET)
	return list


func _secrets(a: XActor) -> void:
	if historical:
		super._secrets(a)
		return
	var loadout := _secret_loadout(a.actor_id)
	if _is_d271_build() and (not LIANYU_SECRETS.has(int(a.actor_id)) or (force_all and loadout.size() < XTianqiSecrets.limit(a))):
		loadout = _auto_loadout(a)  # T558：没列的；或六维全库量（--force-all-tiers）时表里书数少于现在的格数（11 里德已降弱者，表里还是超强者 5 本）
	for sid in loadout:
		a.learn_skill(int(sid))
	var slots := XTianqiSecrets.active_ids(a)
	var limit := XTianqiSecrets.limit(a)
	if slots.size() != loadout.size() or slots.size() > limit or not loadout.all(func(sid): return slots.has(sid)):
		invalid = true
		push_error("实战配置秘籍异常：%d %s / %s，上限 %d" % [a.actor_id, slots, loadout, limit])
	a.set_meta("k_secrets", slots)


func _lianyu_state(id: int) -> XState:
	var diff := ZHENGDAO if book_build == ZHENGDAO else LIANYU
	var tpl := "D" if book_build == ZHENGDAO else "C"
	var s := XState.new_game(XTianqi.legacy_of(diff), id, [])
	s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": diff, "lineup": [id]}
	var battle_seed := 20261117 + id + seed_off
	s.random_master = XRandomStream.hex64(battle_seed)
	s.orb_seed = battle_seed   # 器灵、装备底子按存档种子派生；漏设时每次开进程都是另一把，普攻量不稳（T1012 核查第二节第 5 条）
	seed(battle_seed)
	s.set_variable(20, LIANYU_FLOOR)
	# T488 R2（修 P2-4）：按 skill_rework.json tiers.growth["95"]（锻炼 var 1490=10 且 4 阶进阶完成 → 超强者），
	# 炼狱 80% / 证道满配统一按已完成自身超强者成长态测算（与 --t488-proposal 无关，基线与改后同口径）。
	if id == 95:
		s.set_variable(1490, 10)
	s.actor_max_level = level
	XState._become_current(s)
	XTianqiSkills.MASTERY = true
	NEED.join(s, [id])
	if not s.party.has(id):
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
	for i in 5:
		s.set_battle_slot(i, id if i == 0 else 0)
	var a := s.actor(id)
	a.change_level_mv(level)
	D271._apply_advance(s, a, tpl)
	NEED.learn(s, a, LIANYU_FLOOR)
	var rng := RandomNumberGenerator.new()
	rng.seed = battle_seed + 31337
	var qstream := XRandomStream.create(XRandomStream.hex64(battle_seed + 99991), "rule")
	var preset := D271.new()
	var weapon_type := _weapon_for(a)
	var gear := preset._equip_actor(s, a, tpl, diff, DAMAGE_ROLE, LIANYU_FLOOR, level, rng, qstream, weapon_type)
	preset._equip_fabao_mount_artifact(s, a, tpl, DAMAGE_ROLE, 0, false, rng)
	NEED.wear(s, a)
	_secrets(a)
	preset._apply_growth(s, a, tpl, DAMAGE_ROLE, false)
	preset.free()
	if gear.is_empty() or not gear.all(func(it): return it.req_level >= 70 and it.req_level <= level and it.grade >= 5):
		invalid = true
		push_error("炼狱/证道档常规装备不符合毕业要求：%d %s" % [id, gear])
	var weapon := XTianqiQiyinGear.weapon_of_type(weapon_type)
	var true_weapons := 0
	for eq in a.equip_list():
		var mark := XTianqiQiyinEffects.mark_of(eq)
		if mark.get("kind") == "weapon" and bool(mark.get("true_seal", false)):
			true_weapons += 1
		if D271._changes_dummy_defense(eq) or (mark.get("kind") == "weapon" and mark.get("key") != weapon.get("key")):
			invalid = true
			push_error("炼狱/证道档装备不符合木桩配置：%d %s" % [id, eq.get("name", "")])
	if weapon.is_empty() or true_weapons != 1:
		invalid = true
		push_error("炼狱/证道档应恰有一件合法的真印武器：%d %s" % [id, weapon_type])
	a.set_meta("lianyu_gear", gear)
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	RF.enter(s, LIANYU_FLOOR, LIANYU_FLOOR, 0, {"squad": "first"})
	NEED.finish(s, LIANYU_FLOOR)
	return s


## T496：首选 LIANYU_WEAPONS；角色装不了这类（职业 51 号特性）时，按主属性取第一种能装的（魔攻高走法杖／书）。
func _weapon_for(a: XActor) -> String:
	var want := str(LIANYU_WEAPONS.get(int(a.actor_id), ""))
	var wtypes := a.traits_set(51)
	var keys := []
	for t in XTianqiQiyinGear.weapon_types():
		if wtypes.has(int(t.get("wtype_id", -1))):
			keys.append(str(t.get("key", "")))
	if keys.has(want):
		return want
	if keys.is_empty():  # T558：没列（六维全库量）、职业又没写武器类的，按主属性取（法杖／剑），同 T496 的「无武器要求的纯法系走法杖」
		return want if want != "" else ("staff" if a.param(4) > a.param(2) else "sword")
	var magic := a.param(4) > a.param(2)
	for k in keys:
		if magic == (k in ["staff", "book"]):
			return k
	return str(keys[0])


func _lianyu_battle(s: XState, a: XActor, sample_seed: int) -> XBattleLogic:
	seed(sample_seed)
	var logic := XBattleLogic.new()
	RF.open_dummy(logic, _troop(s), s, XBattleRandom.create(XRandomStream.hex64(sample_seed)))
	var e = logic.alive(logic.enemies)[0]
	logic.enemies = [e]
	e.add_param(0, 1.0e9)
	e.param_mark_dirty()
	_pin_def(e)
	# T488 R2（修 P2-2）：对称屏蔽全部武器流派效果（mark:/true:/unique:，涵盖红印连击递增与追段、
	# 黑印单动+50%与无视防御、震印落星/陨月、灰印斩杀等），只保留武器白字面板与词条，确保四类武器单次木桩同起跑线。
	var qfx := XTianqiQiyinEffects.effects(logic, a)
	for k in qfx.keys():
		var fx = qfx[k]
		var src := str(fx.get("src", "")) if fx is Dictionary else ""
		if src.begins_with("mark:") or src.begins_with("true:") or src.begins_with("unique:"):
			qfx.erase(k)
	# T488 R2（修 P2-5）：单人木桩无队友导致 122 狂刀 6040 孤世独行（开战状态 1834）必然触发，
	# 而 4 人实战基本不触发；改在探针里移除状态 1834（基线与方案 A 同口径），不动正式表被动。
	if a.state_ids.has(1834):
		a.remove_state(1834)
	a.hp = a.mhp
	a.mp = a.mmp
	a.tp = a.max_tp()
	return logic


## T558 R3：落地招 sid 的卡面条件倍率「条件全中÷当下条件」（同 k_calibrate：全中＝eff_full×一直生效的减成，按单段上限封；当下＝_coef_now×hit_weight，已封）。
## 五条悟茈（gojo_pairs）印已按满摆好记 1；没有卡面系数的记 1。施放前算（当下条件＝施放前的状态）。
func _cond_fac(a, e, sid: int, fixed_states: Array = []) -> float:
	var sp: Dictionary = XTianqiSkills.spec(sid)
	var d: Dictionary = sp.get("damage", {})
	if sp.has("gojo_pairs") or float(d.get("coef", 0.0)) <= 0.0:
		return 1.0
	var prev := XTianqiSkills._cur_skill
	var id := int(a.actor_id)
	var sk := XDB.rec("Skills", sid)
	var cap := XTianqiBase.single_hit_cap(a, sid)
	var ar := _always_reduce_pair(a, e, d, id, sid)
	var full := eff_full_capped(id, sid, cap * XTianqiSkills.cap_hits(d, sk) if cap > 0.0 else 0.0, a, e, fixed_states, float(ar[0]), float(ar[1]))  # R4：合法配装＋同一状态联合取最大；T641：伤池不进单段封顶
	var now := XTianqiSkills.hit_weight(d) * _coef_now(a, e, d, sid)
	XTianqiSkills._cur_skill = prev
	if now <= 0.0:
		return 1.0
	var f := full / now
	if f < 0.999:
		print("T558_COND_LOW %d %d full=%s now=%s（当下条件高于卡面全中，按 1 记）" % [id, sid, full, now])
	return maxf(1.0, f)


## 施放前把被量的招、它的变招、本角色全部改写招的条件倍率先算好（落地招施放后才知道，状态那时已变：
## 如绿司机 4755「必定变成」4756 走原版 ChangeTo 不在 variants 里，施放后敌人已愤怒，再算就成 1）
func _cond_facs(a, e, sk: Dictionary) -> Dictionary:
	var out := {}
	var sid := int(sk.get("id", 0))
	out[sid] = _cond_fac(a, e, sid)
	for r in XTianqiSkills.spec(sid).get("variants", []):
		out[int(r.cast)] = _cond_fac(a, e, int(r.cast))
	var aid := int(a.actor_id)
	for k in XTianqiSkills.data().get("skills", {}):
		var rec = XTianqiSkills.data().skills[k]
		if rec is Dictionary and int(rec.get("actor", -1)) == aid and rec.has("damage") and not out.has(int(k)):
			out[int(k)] = _cond_fac(a, e, int(k))
	return out


## 整次施放各段乘落地招的条件倍率（没预先算到的落地招：施放后补算并打 T558_COND_LATE）
func _apply_cond(segs: Array, facs: Dictionary, a, e, landing: int) -> float:
	if not facs.has(landing):
		facs[landing] = _cond_fac(a, e, landing)
		print("T558_COND_LATE %d %d fac=%s" % [int(a.actor_id), landing, facs[landing]])
	var f := float(facs[landing])
	for i in segs.size():
		segs[i] = float(segs[i]) * f
	return f


## T558 R4：一次施放的全部段：execute 主段（乘施放前算好的 facs[落地招]）＋（--act-tail）行动收尾同根的随机再放。
## 收尾照 XBattleLogic.act（battle_logic.gd 1424、1457～1461）的次序：标原生追加 → 词条再释放（XTianqiAffixBattle.end_action，在技能卡消费印记之前）
## → 技能卡追加释放（XTianqiSkills.end_action：先 _consume 消费印记、再掷追加，含魔雷蓄雷落雷）。
## 条件倍率：再释放段按再释放前（主段之后）的状态算「全中÷当下」；追加段按收尾结算后的状态算，且主招 consume 掉的印记上的条件不取全中、按结算时成立与否
## （劲夫开招前有怒拳，追加的乱打·再释放结算时怒拳已消费，不再乘 ×1.8）。
## 收尾落地招不在改写表、又不是被量的那招的（原版变体，如魔雷 5157／5158），那几段剔除并记 tail_dropped。
## 七印武器流派的收尾（放两次、再射等）照 _lianyu_battle 已屏蔽，不跑；击倒结算（followup_settle）木桩不倒，不跑。
## T580 起各角色模块的收尾追加（渡鸦收割／回响、饿狼追击、宿傩追斩、镜流追加段、屠苏剑气、云裳复演等）也收，在词条再释放之前（_module_tail，照 act() 次序）；--no-module-tail 回 R4。
func _cast_whole(logic, u, sk: Dictionary, e, facs: Dictionary, input_landing := false) -> Dictionary:
	XStateEffects.force_critical = true
	if act_tail and weak_tail:
		XTianqiWeakAffix.root_begin(logic, u, sk)  # T580 对照：照 act() 开根，root_end 才有派生
	var logs: Array = logic.execute(u, sk, e, true)
	var segs := []
	_collect_hits(logs, e, segs)
	var landing_skill: Dictionary = sk
	if not input_landing:  # 屠苏、璇编组量法照 R3 按被量的招算倍率
		for log in logs:
			if log is Dictionary and log.get("type") == "action" and is_same(log.get("user"), u):
				landing_skill = log.skill
				break
	var landing := int(landing_skill.id)
	var cf := 1.0
	if not facs.is_empty() and not segs.is_empty():
		cf = _apply_cond(segs, facs, u, e, landing)
	var out := {"segs": segs, "landing": landing, "landing_skill": landing_skill, "cf": cf, "tail": [], "tail_dropped": [], "tail_suspect": [], "main_n": segs.size()}
	if act_tail:
		var main_single := 0.0
		for v in segs:
			main_single = maxf(main_single, float(v))
		if module_tail:
			_module_add(out, _module_tail(logic, u, sk), e, facs, main_single, "module", landing)
		if race_tail:
			var race_logs := []
			XRaceBattle.finish(logic, race_logs)
			_module_add(out, race_logs, e, facs, main_single, "race")
		var cond := not facs.is_empty()
		XTianqiWeakAffix.set_kind(logic, XTianqiWeakAffix.FOLLOW)
		var rfac := _cond_fac(u, e, int(sk.id)) if cond else 1.0
		XTianqiWeakAffix.push_kind(logic, XTianqiWeakAffix.RECAST)
		var rlogs: Array = XTianqiAffixBattle.end_action(logic, u, sk)
		XTianqiWeakAffix.pop_kind(logic)
		var consumed := []
		if logic.has_meta("xtqs"):
			var f: Dictionary = logic.get_meta("xtqs").get("act", {})
			if not f.is_empty():
				for x in XTianqiSkills.spec(int(f.skill.get("id", 0))).get("consume", []):
					consumed.append(int(x))
		var flogs: Array = XTianqiSkills.end_action(logic, u, sk)
		_tail_add(out, rlogs, e, u, sk, "recast", {int(sk.id): rfac}, cond, [])
		_tail_add(out, flogs, e, u, sk, "follow", {}, cond, consumed)
		if weak_tail:
			_module_add(out, XTianqiWeakAffix.root_end(logic, u), e, facs, main_single, "weak")
	XStateEffects.force_critical = false
	XSukuna.cast = {}
	return out


## T580（协调 11-27 选 A：条件全中＝打满状态，同米拉黑龙／宿傩看破／五条悟苍赫印，不超过实战上限）：
## 模块收尾有状态门槛的，强制量前摆满。渡鸦：残响 3（_add_residue 上限 3）、狩猎（残响满 3 且学会 10133 时才成立，同 _add_residue）、
## 神话形态 3 回合（变身时原版就是置 3，要学会 10170／神话技才有回响）；饿狼：目标解析 3 层（add_analysis 上限 3，追击要 ==3）。
## 其余模块（宿傩追斩、镜流追加段、云裳复演、屠苏剑气）不靠攒出的状态，不摆。饿狼进化层（evolution）不是收尾门槛，照开场 0（交付单没核）。
func _prime_module(a, e) -> void:
	if XRaven.own(a):
		var st := XRaven._store()
		if XRaven.has(a, XRaven.RESIDUE):
			st["residue"] = 3
			if XRaven.has(a, XRaven.HUNTER):
				st["hunter"] = true
		if XRaven.has(a, XRaven.MYTH) and not XRaven.is_myth(a):
			st["myth"] = 3
	if XGarou.own(a) and XGarou.passives(a).analysis:
		XGarou.analysis[e] = 3


## T580：XBattleLogic.act（battle_logic.gd 1424～1446）收尾里的角色模块，次序照 act()，在词条再释放、技能卡追加之前。
## 不收：镜流 queue_extra、五条悟 queue_again（追加行动＝另一次施放，归速度）；七印武器流派、击倒结算（照 R4 屏蔽）；
## 钥匙串追加普攻（奖励道具）；异化镜骸（敌方）；种族收尾、弱者专属词条派生（只在 --race-tail／--weak-tail 对照里收）。
func _module_tail(logic, u, sk: Dictionary) -> Array:
	var logs := []
	logs.append_array(XTusu.end_action(logic, u, sk))  # 屠苏：持武者剑气／镇魂
	logs.append_array(XXuanBattle.end_action(logic, u, sk))  # 璇：宿主攻击后棱光
	XGuyu.end_action()
	XGuyu.take_visuals()
	XHubris.end_action(logic, u, false)
	XHeartsteel.end_action(u, false)
	logs.append_array(XGarou.finish(logic, u, sk))  # 饿狼：进化、解析、追击
	logs.append_array(XSukuna.finish(logic, u, sk))  # 宿傩：追斩、看破
	logs.append_array(XGojo.finish(logic, u, sk))  # 五条悟：加印、茈清印
	XBlackFlash.finish(logic, u, sk)
	logs.append_array(XYomiJingliu.j_finish(logic, u, sk))  # 镜流：追加段
	XToji.finish(logic, u, sk)
	logs.append_array(XRaven.finish(logic, u, sk))  # 渡鸦：冥界收割、回响
	logs.append_array(XYunshang.finish(logic, u, sk))  # 云裳：一身两世复演
	XCat.end_action(logic, u, sk)
	XLiuying.end_action(logic, u, sk)
	return logs


## T580：模块（及对照的种族、弱者词条）收尾段全收、不按技能号剔；条件倍率：挂在已算过倍率的招（被量的招、它的变招、本角色改写招）上的照那招，其余记 1。
## 单段超过主招单段 MODULE_SUSPECT_X 倍的单列 tail_suspect、不计入（防原版公式大数混进来）。
## 不走 hit 日志的模块伤害（各模块日志类型全查过：只有这两种）：渡鸦收割／回响走 XRaven._direct（type regen 带 raven 键，基数是主招打出的伤害，记在主招上）；
## 云裳派生（一身两世复演等）走 XYunshang.derived（type yunshang_derived，记在它带的技能号上）。
## 对照（race／weak）：种族残响走 settled_damage（type regen 不带键），任何打到木桩的 regen 都记在主招上。
static func _raven_direct(logs, e, out: Array, sid_main: int, any_regen := false) -> void:
	for x in logs:
		if x is Array:
			_raven_direct(x, e, out, sid_main, any_regen)
		elif x is Dictionary and is_same(x.get("target"), e) and float(x.get("hp", 0.0)) > 0.0:
			var ty := str(x.get("type", ""))
			if ty == "regen" and (x.has("raven") or any_regen):
				out.append([sid_main, float(x.hp)])
			elif ty == "yunshang_derived":
				var ys = x.get("skill", {})
				out.append([int(ys.get("id", sid_main)) if ys is Dictionary and not ys.is_empty() else sid_main, float(x.hp)])


func _module_add(out: Dictionary, logs: Array, e, facs: Dictionary, main_single: float, kind: String, sid_main := 0) -> void:
	var rows := []
	_hits_skill(logs, e, rows)
	_raven_direct(logs, e, rows, sid_main, kind != "module")
	var sums := {}
	for r in rows:
		var sid := int(r[0])
		var f := float(facs.get(sid, 1.0))
		var v := float(r[1]) * f
		if main_single > 0.0 and v > main_single * MODULE_SUSPECT_X:
			out.tail_suspect.append({"kind": kind, "skill": sid, "hit": roundi(v), "main_single": roundi(main_single)})
			continue
		out.segs.append(v)
		var key := "%d|%s" % [sid, f]
		if not sums.has(key):
			sums[key] = [sid, f, 0.0]
		sums[key][2] = float(sums[key][2]) + v
	for key in sums:
		out.tail.append({"kind": kind, "skill": int(sums[key][0]), "sum": roundi(float(sums[key][2])), "fac": snappedf(float(sums[key][1]), 0.0001)})


## 收尾日志里打到木桩的段（按段上的技能号分），乘条件倍率后追加进 out.segs
## facs：已算好的倍率（再释放＝{被量的招: 再释放前算的}）；cond 为真时没算过的按此刻状态、consumed 上的印记条件按当下补算（追加段）
func _tail_add(out: Dictionary, logs: Array, e, u, sk: Dictionary, kind: String, facs: Dictionary, cond: bool, consumed: Array) -> void:
	var rows := []
	_hits_skill(logs, e, rows)
	var sums := {}
	for r in rows:
		var sid := int(r[0])
		if sid != int(sk.id) and XTianqiSkills.spec(sid).is_empty():
			out.tail_dropped.append(sid)
			continue
		if not facs.has(sid):
			facs[sid] = _cond_fac(u, e, sid, consumed) if cond else 1.0
		var v := float(r[1]) * float(facs[sid])
		out.segs.append(v)
		sums[sid] = float(sums.get(sid, 0.0)) + v
	for sid in sums:
		out.tail.append({"kind": kind, "skill": sid, "sum": roundi(float(sums[sid])), "fac": snappedf(float(facs[sid]), 0.0001)})


## 同 _collect_hits，另记每段的技能号 [[技能号, 数]…]
static func _hits_skill(logs, e, out: Array, cur := 0) -> int:
	for x in logs:
		if x is Array:
			cur = _hits_skill(x, e, out, cur)
		elif x is Dictionary:
			if str(x.get("type", "")) == "action" and x.get("skill") is Dictionary:
				cur = int(x.skill.get("id", 0))
			elif str(x.get("type", "")) == "hit" and is_same(x.get("target"), e) and not bool(x.get("reflected", false)):
				var v := float(x.get("shown", {}).get("hp", 0.0)) + float(x.get("hit_extra", 0.0))
				if v > 0.0:
					var hs = x.get("skill", {})
					out.append([int(hs.get("id", cur)) if hs is Dictionary and not hs.is_empty() else cur, v])
	return cur


func _sample_lianyu(snapshot: Dictionary, id: int, sk: Dictionary, sample_seed: int, forced: bool) -> Dictionary:
	# 每次采样都从战前快照还原角色，木桩、状态、熟练度、冷却和战斗随机流逐次隔离。
	var s := XState.from_dict(snapshot.duplicate(true))
	XState._become_current(s)
	var a := s.actor(id)
	var logic := _lianyu_battle(s, a, sample_seed)
	var e = logic.enemies[0]
	var row := {}
	if forced or logic.can_use(a, sk):
		e.hp = e.mhp * _target_hp_rate(a, sk)
		if forced and _prime_forced:
			# T496：超强者改写招强制量＝条件全中（五条悟苍赫印满 3 对；宿傩看破三层转终式），与 K 探针 _prime 同口径
			_prime(logic, a, e, sk)
			if XMira.own(a) and int(sk.get("id", 0)) >= 10148 and int(sk.get("id", 0)) <= 10152 and not a.state_ids.has(2592):
				a.add_state(2592)  # 米拉黑龙技要黑龙形态（XMira：重制以状态 2592 代替）
			if mira_sovereignty and XMira.own(a):  # T643 R1（验收 12）：挂 2593 物防崩解、2594 魔防崩解与敏捷降低（终焉王权 3 种减益 +15%）
				if not e.state_ids.has(XMira.DEBUFF_PDEF):
					e.add_state(XMira.DEBUFF_PDEF)
				if not e.state_ids.has(XMira.DEBUFF_MDEF):
					e.add_state(XMira.DEBUFF_MDEF)
				if e.buffs.size() > XMira.DEBUFF_AGI_PARAM:
					e.buffs[XMira.DEBUFF_AGI_PARAM] = -1
				if e.buff_turns.size() > XMira.DEBUFF_AGI_PARAM:
					e.buff_turns[XMira.DEBUFF_AGI_PARAM] = 3
				e.param_mark_dirty()
			if XSukuna.own(a) and XSukuna.PRIMARY.has(int(sk.get("id", 0))):
				XSukuna._layers(logic, e, 3)
			var pr = XTianqiSkills.spec(int(sk.get("id", 0))).get("prep")
			if pr is Dictionary and int(pr.get("state", 0)) > 0:  # T643（适配 T644 prep）：强制量条件全中时置已准备状态（如 10151 黑日焚界）
				var st_id := int(pr.state)
				if not a.state_ids.has(st_id):
					a.add_state(st_id)
				a.set_meta(XTianqiSkills.PREP_META + str(int(sk.get("id", 0))), logic.turn - 1)
			if act_tail and module_tail and module_prime and cond_full:
				_prime_module(a, e)
		var facs := _cond_facs(a, e, sk) if forced and _prime_forced and cond_full else {}
		var stats := {"atk": a.atk, "mat": a.mat, "mhp": a.mhp}
		var whole := _cast_whole(logic, a, sk, e, facs)
		var segs: Array = whole.segs
		if not segs.is_empty():
			var action_skill: Dictionary = whole.landing_skill
			var cf := float(whole.cf)
			var total := 0.0
			for damage in segs:
				total += float(damage)
			row = {"actor": id, "input_skill": int(sk.id), "input_name": str(sk.name),
				"skill": int(action_skill.id), "skill_name": str(action_skill.name),
				"segments": segs, "peak": roundi(total), "peak_single": roundi(float(segs.max())),
				"variance": int(action_skill.get("damage", {}).get("variance", 0)),
				"atk": stats.atk, "mat": stats.mat, "mhp": stats.mhp, "cond_fac": snappedf(cf, 0.0001)}
			if act_tail:
				row["tail"] = whole.tail
				row["tail_dropped"] = whole.tail_dropped
				row["tail_suspect"] = whole.tail_suspect
			if whole.has("whole"):   # 整次：连同自动追加的招（T1017，A 组台子给）
				row["whole"] = whole.whole
	logic.end_battle()
	return row


func _lianyu_cast_peaks(snapshot: Dictionary, id: int, sk: Dictionary, battle_seed: int, forced: bool) -> Dictionary:
	var peaks := {}
	var got := {}
	var base := {}  # T496：每个落地招「段数最少的那几次」里的最大值＝不含随机再放（如流萤天火 10% 再放）的一次施放（T488 预算口径不含随机再放）
	for n in hits:
		var row := _sample_lianyu(snapshot, id, sk, battle_seed + n, forced)
		if row.is_empty():
			continue
		var landing: int = row.skill
		got[landing] = got.get(landing, []) + [row]
		if not peaks.has(landing) or row.peak > peaks[landing].peak:
			peaks[landing] = row
		var nseg: int = (row.segments as Array).size()
		if not base.has(landing) or nseg < int(base[landing].n) or (nseg == int(base[landing].n) and int(row.peak) > int(base[landing].peak)):
			base[landing] = {"n": nseg, "peak": int(row.peak)}
	for landing in peaks:
		peaks[landing]["peak_base"] = int(base[landing].peak)
		peaks[landing]["segs_base"] = int(base[landing].n)
		_whole_stat(peaks[landing], got[landing])
	return peaks


## 整次两个数（T1017，A 组台子才有 whole）：whole_max＝采样里最高的一次；whole_avg＝期望，不含随机追加的一次（peak_base）＋每次采样里多出来的那些伤害的平均，
## 三成几率的追加就按三成算，不拿抽中的那次当常规。多出来的＝超过最少段数的段，加上招式之外自动追加的。要在 peak_base、segs_base 写好之后调
static func _whole_stat(best: Dictionary, rows: Array) -> void:
	if best.is_empty() or not best.has("whole"):
		return
	var top := 0
	var more := 0.0
	for r in rows:
		top = maxi(top, int(r.whole))
		more += float(r.whole)
		for v in (r.segments as Array).slice(0, int(best.segs_base)):
			more -= float(v)
	best["whole_max"] = top
	best["whole_avg"] = roundi(float(best.peak_base) + more / rows.size())


func _measure_lianyu(s: XState, a: XActor, tier: String) -> Dictionary:
	if XTianqiFukong.own(a):
		return _measure_lianyu_fukong_pair(s, a, tier)
	var id := int(a.actor_id)
	var active := XTianqiSecrets.active_ids(a, s)
	var limit := XTianqiSecrets.limit(a, s)
	var learned := a.skill_ids.filter(func(sid): return XTianqiSecrets.occupies_slot(int(sid)))
	var expected_slots: Dictionary = ZHENGDAO_SLOTS if book_build == ZHENGDAO else LIANYU_SLOTS
	if limit != expected_slots[tier] or active.size() != limit or active.size() != learned.size():
		invalid = true
		push_error("D282 %s 秘籍格不符：%d %s，生效 %d，已学 %d，上限 %d" % [book_build, id, tier, active.size(), learned.size(), limit])
	var snapshot := s.to_dict().duplicate(true)
	var battle_seed := 20261117 + id + seed_off
	var logic := _lianyu_battle(s, a, battle_seed)
	var skills := logic.battle_skills(a)
	logic.end_battle()
	var best := {}
	var actual_peaks := []
	for sk in skills:
		var spec := XTianqiSkills.spec(int(sk.id))
		if not XSmartAI.for_opponent(sk) or (not spec.has("damage") and not spec.has("variants")) or spec.has("heal"):
			continue
		var peaks := _lianyu_cast_peaks(snapshot, id, sk, battle_seed, false)
		for row in peaks.values():
			actual_peaks.append(row)
			if best.is_empty() or int(row.peak) > int(best.peak):
				best = row
	# T496：超强者另把本角色全部改写伤害招（含屠苏武器招、五条悟茈）强制各量一遍（条件全中），量「主招」在炼狱 80% 的峰值，
	# 补上单人木桩开场放不出来的形态／资源招；记 forced_main，与自然出招的 best 取大作为该角色峰值。谷雨走储备终结（K 探针同口径）。
	var forced_main := []
	if tier == XTier.SUPER or force_all:
		if XGuyu.own(a):
			var gs := XState.from_dict(snapshot.duplicate(true))
			XState._become_current(gs)
			var ga := gs.actor(id)
			var glogic := _lianyu_battle(gs, ga, battle_seed)
			var g := _measure_guyu(gs, ga, glogic, glogic.enemies[0])
			glogic.end_battle()
			if not g.is_empty():
				var grow := {"actor": id, "input_skill": int(g.skill), "input_name": "储备终结", "skill": int(g.skill),
					"skill_name": "储备终结", "segments": [g.peak], "peak": int(g.peak), "peak_single": int(g.peak), "variance": 0,
					"atk": ga.atk, "mat": ga.mat, "mhp": ga.mhp, "forced": true}
				forced_main.append(grow)
		var natural := actual_peaks.map(func(x): return int(x.input_skill))  # 自然出招量到了的才跳过（放不出来的照样强制量）
		var ids := []
		for k in XTianqiSkills.data().get("skills", {}):
			var rec = XTianqiSkills.data().skills[k]
			if rec is Dictionary and int(rec.get("actor", -1)) == id and (rec.has("damage") or rec.has("gojo_pairs")) and not rec.has("heal"):
				ids.append(int(k))
		if XTusu.is_tusu(a):
			for w in XTusu.ARM_OF:
				for k in XTusu.ARM_OF[w]:
					var tsid := XTusu.skill_id(str(k))
					if tsid > 0 and not ids.has(tsid):
						ids.append(tsid)
		_prime_forced = true
		for sid in ids:
			if natural.has(sid) and not cond_full and not (XSukuna.own(a) and XSukuna.PRIMARY.has(sid)):  # --cond-full：自然放得出的也强制量（要乘条件倍率）  # 宿傩主招另挂看破三层再量一遍（终式）
				continue
			var rec := XDB.rec("Skills", sid)
			if rec.is_empty() or not XSmartAI.for_opponent(rec):
				print("T496_FORCED_SKIP %d %d empty=%s" % [id, sid, rec.is_empty()])
				continue
			var fpeaks := _lianyu_cast_peaks(snapshot, id, rec, battle_seed, true)
			if fpeaks.is_empty():
				print("T496_FORCED_NOHIT %d %d" % [id, sid])
			for prow in fpeaks.values():
				prow["forced"] = true
				forced_main.append(prow)
		_prime_forced = false
		for prow in forced_main:
			if best.is_empty() or int(prow.peak) > int(best.peak):
				best = prow
	if best.is_empty():
		return best
	var diagnostic := []
	for sid in VARIANT_DIAGNOSTICS.get(id, []):
		diagnostic.append_array(_lianyu_cast_peaks(snapshot, id, XDB.rec("Skills", sid), battle_seed, true).values())
	XState._become_current(s)
	var row := best.duplicate()
	row["build"] = _build_desc(a)
	row["brand_mult"] = XTianqiBrand.mult(a, s)
	row["battle_tier"] = XTianqiSkills.battle_tier(a, s)
	var mastery := XSkillMastery.level(a, int(row.input_skill))
	mastery_seen = maxi(mastery_seen, mastery)
	row["lianyu"] = {"gear": a.get_meta("lianyu_gear"), "race_rank": int(XRace.data(s, a).rank),
		"mastery": mastery, "mastery_cap": XSkillMastery.max_level(int(row.input_skill)),
		"skill_learned": a.skill_ids.has(int(row.input_skill)), "secret_limit": limit,
		"cast_peaks": actual_peaks, "forced_diagnostics": diagnostic, "forced_main": forced_main}
	return row


func _measure(id: int, tier: String) -> Dictionary:
	_ensure_t488_proposal()
	var d271 := _is_d271_build()
	if d271 and not k_scan and bind_probe and id in [XTusu.ACTOR, XXuanBattle.XUAN]:
		var brow := _measure_lianyu_tusu(tier) if id == XTusu.ACTOR else _measure_lianyu_xuan(tier)
		if not brow.is_empty():
			brow["lottery_count"] = 0
			brow["ledger_violations"] = XTianqiLedger.violations.size()
		return brow
	var s := _lianyu_state(id) if d271 else _state(id)
	var actor := s.actor(id)
	var lottery: Array = []
	if book_build in ["normal", "balanced"]:
		lottery = EXTREME.slice(0, 15) + BALANCED_UTILITY
	elif book_build == "extreme":
		lottery = EXTREME
	for sid in lottery:
		actor.learn_skill(int(sid))
	if not lottery.all(func(sid): return actor.skill_ids.has(sid)):
		invalid = true
		push_error("抽奖被动未全部学会：%d" % id)
	actor.param_mark_dirty()
	actor.refresh_passive()
	var row := {}
	if d271 and k_scan:
		var ka := s.actor(int(actor.actor_id))
		ka.hp = ka.mhp
		row = _measure_in(s, ka, tier, false)
		if not row.is_empty():
			row["k_scan"] = true
	else:
		row = _measure_lianyu(s, actor, tier) if d271 else _measure_in(s, actor, tier, true)
	if row.is_empty():
		return row
	row["lottery_count"] = lottery.size()
	row["ledger_violations"] = XTianqiLedger.violations.size()
	return row


# ---- T502：绑定型超强者（176 屠苏、177 璇）编组探针 ----

func _lianyu_state_group(ids: Array) -> XState:
	var diff := ZHENGDAO if book_build == ZHENGDAO else LIANYU
	var tpl := "D" if book_build == ZHENGDAO else "C"
	var lead := int(ids[0])
	var s := XState.new_game(XTianqi.legacy_of(diff), lead, [])
	s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": diff, "lineup": ids.duplicate()}
	var lead_seed := 20261117 + lead + seed_off
	s.random_master = XRandomStream.hex64(lead_seed)
	s.orb_seed = lead_seed
	s.set_variable(20, LIANYU_FLOOR)
	s.actor_max_level = level
	XState._become_current(s)
	XTianqiSkills.MASTERY = true
	NEED.join(s, ids)
	for aid_v in ids:
		var aid := int(aid_v)
		if not s.party.has(aid):
			XTianqi._joining = true
			s.add_actor(aid)
			XTianqi._joining = false
	for i in 5:
		s.set_battle_slot(i, int(ids[i]) if i < ids.size() else 0)
	var preset := D271.new()
	for idx in ids.size():
		var aid := int(ids[idx])
		var a := s.actor(aid)
		var aseed := 20261117 + aid + seed_off
		seed(aseed)
		a.change_level_mv(level)
		D271._apply_advance(s, a, tpl)
		NEED.learn(s, a, LIANYU_FLOOR)
		if idx == 0:
			# 主测角色（176 屠苏／177 璇）按完整炼狱／证道 C/D 模板配置，与单人木桩逐位一致。
			var rng := RandomNumberGenerator.new()
			rng.seed = aseed + 31337
			var qstream := XRandomStream.create(XRandomStream.hex64(aseed + 99991), "rule")
			var weapon_type := _weapon_for(a)
			var gear := preset._equip_actor(s, a, tpl, diff, DAMAGE_ROLE, LIANYU_FLOOR, level, rng, qstream, weapon_type)
			preset._equip_fabao_mount_artifact(s, a, tpl, DAMAGE_ROLE, 0, false, rng)
			NEED.wear(s, a)
			_secrets(a)
			preset._apply_growth(s, a, tpl, DAMAGE_ROLE, false)
			if gear.is_empty() or not gear.all(func(it): return it.req_level >= 70 and it.req_level <= level and it.grade >= 5):
				invalid = true
				push_error("炼狱/证道编组常规装备不符合毕业要求：%d %s" % [aid, gear])
			var weapon := XTianqiQiyinGear.weapon_of_type(weapon_type)
			var true_weapons := 0
			for eq in a.equip_list():
				var mark := XTianqiQiyinEffects.mark_of(eq)
				if mark.get("kind") == "weapon" and bool(mark.get("true_seal", false)):
					true_weapons += 1
				if D271._changes_dummy_defense(eq) or (mark.get("kind") == "weapon" and mark.get("key") != weapon.get("key")):
					invalid = true
					push_error("炼狱/证道编组装备不符合木桩配置：%d %s" % [aid, eq.get("name", "")])
			if weapon.is_empty() or true_weapons != 1:
				invalid = true
				push_error("炼狱/证道编组应恰有一件合法的真印武器：%d %s" % [aid, weapon_type])
			a.set_meta("lianyu_gear", gear)
		# 绑定队友（标准强者宿主／星影载体）不穿带全队光环／开局随机队友状态的不朽装（如双鱼念气瓶、破阵装），
		# 避免外部光环污染主测角色面板与乘区，保持与 T496 其余 15 名超强者同一把尺。
		a.param_mark_dirty()
		a.refresh_passive()
		a.recover_all()
	preset.free()
	RF.enter(s, LIANYU_FLOOR, LIANYU_FLOOR, 0, {"squad": "first"})
	NEED.finish(s, LIANYU_FLOOR)
	return s


func _lianyu_battle_group(s: XState, sample_seed: int) -> XBattleLogic:
	seed(sample_seed)
	var logic := XBattleLogic.new()
	RF.open_dummy(logic, _troop(s), s, XBattleRandom.create(XRandomStream.hex64(sample_seed)))
	var e = logic.alive(logic.enemies)[0]
	logic.enemies = [e]
	e.add_param(0, 1.0e9)
	e.param_mark_dirty()
	_pin_def(e)
	for m in logic.actors:
		if not m is XActor:
			continue
		var qfx := XTianqiQiyinEffects.effects(logic, m)
		for k in qfx.keys():
			var fx = qfx[k]
			var src := str(fx.get("src", "")) if fx is Dictionary else ""
			if src.begins_with("mark:") or src.begins_with("true:") or src.begins_with("unique:"):
				qfx.erase(k)
		if m.state_ids.has(1834):
			m.remove_state(1834)
		m.hp = m.mhp
		m.mp = m.mmp
		m.tp = m.max_tp()
	return logic


func _check_d282_slots(s: XState, a: XActor, tier: String) -> int:
	var active := XTianqiSecrets.active_ids(a, s)
	var limit := XTianqiSecrets.limit(a, s)
	var learned := a.skill_ids.filter(func(sid): return XTianqiSecrets.occupies_slot(int(sid)))
	var expected_slots: Dictionary = ZHENGDAO_SLOTS if book_build == ZHENGDAO else LIANYU_SLOTS
	if limit != expected_slots[tier] or active.size() != limit or active.size() != learned.size():
		invalid = true
		push_error("D282 %s 秘籍格不符：%d %s，生效 %d，已学 %d，上限 %d" % [book_build, int(a.actor_id), tier, active.size(), learned.size(), limit])
	return limit


func _tusu_arm_weapon(sid: int) -> String:
	for w in XTusu.ARM_OF:
		for k in XTusu.ARM_OF[w]:
			if XTusu.skill_id(str(k)) == sid:
				return str(w)
	return ""


func _sample_tusu_duo(snapshot: Dictionary, sk: Dictionary, sample_seed: int, mode: String, w: String) -> Dictionary:
	var s := XState.from_dict(snapshot.duplicate(true))
	XState._become_current(s)
	if w != "":
		s.gain_item(XTusu.REFORGE_ITEM, 30)
		var k := XTusu.kairen(s)
		if not k.has(w):
			XTusu.set_kairen(s, 0, w)
	var logic := _lianyu_battle_group(s, sample_seed)
	var tusu: XActor = s.actor(XTusu.ACTOR)
	var host: XActor = s.actor(BIND_HOST_ID)
	var e = logic.enemies[0]
	var caster: XActor = tusu
	if mode == "arm" or mode == "support":
		XTusu._d = XTusu._fresh()
		XTusu._d.pending = w
		if not XBinding.bind(tusu, host, "huawu") or XTusu.weapon(tusu) != w or not is_same(XTusu.holder(tusu), host):
			invalid = true
			push_error("T502 屠苏化武绑定失败：w=%s" % w)
			logic.end_battle()
			return {}
		if not XTusu.has_kairen(w):
			invalid = true
			push_error("T502 屠苏开刃未生效：w=%s" % w)
			logic.end_battle()
			return {}
		if mode == "arm":
			caster = host
			if not logic.can_use(host, sk):
				invalid = true
				push_error("T502 持武者无法施放武装技：%d w=%s" % [int(sk.id), w])
				logic.end_battle()
				return {}
			var kname := XTusu.key_of(sk)
			if kname == "arm.guanri":
				XTusu._locks[host] = e
				logic._state_add(host, XTusu.state_id("lock"))
			elif kname == "arm.chiling":
				logic._state_add(host, XTusu.state_id("heming"))
	e.hp = e.mhp * _target_hp_rate(tusu, sk)
	_prime(logic, tusu, e, sk)
	if caster != tusu:
		_prime(logic, caster, e, sk)
	var facs := _cond_facs(caster, e, sk) if cond_full else {}
	var stats := {"atk": tusu.atk, "mat": tusu.mat, "mhp": tusu.mhp}
	var whole := _cast_whole(logic, caster, sk, e, facs, true)
	var segs: Array = whole.segs
	var row := {}
	var cf := float(whole.cf)
	if not segs.is_empty():
		var total := 0.0
		for damage in segs:
			total += float(damage)
		row = {"actor": XTusu.ACTOR, "input_skill": int(sk.id), "input_name": str(sk.name),
			"skill": int(sk.id), "skill_name": str(sk.name),
			"segments": segs, "peak": roundi(total), "peak_single": roundi(float(segs.max())),
			"variance": int(sk.get("damage", {}).get("variance", 0)),
			"atk": stats.atk, "mat": stats.mat, "mhp": stats.mhp, "forced": true,
			"bind_mode": mode, "weapon_phase": w, "cond_fac": snappedf(cf, 0.0001), "tail": whole.tail, "tail_dropped": whole.tail_dropped, "tail_suspect": whole.tail_suspect}
		if whole.has("whole"):
			row["whole"] = whole.whole
	logic.end_battle()
	return row


func _tusu_duo_peaks(snapshot: Dictionary, sk: Dictionary, battle_seed: int, mode: String, w: String) -> Dictionary:
	var best := {}
	var base := {}
	var got := []
	for n in hits:
		var row := _sample_tusu_duo(snapshot, sk, battle_seed + n, mode, w)
		if row.is_empty():
			continue
		got.append(row)
		if best.is_empty() or int(row.peak) > int(best.peak):
			best = row
		var nseg: int = (row.segments as Array).size()
		if base.is_empty() or nseg < int(base.n) or (nseg == int(base.n) and int(row.peak) > int(base.peak)):
			base = {"n": nseg, "peak": int(row.peak)}
	if not best.is_empty():
		best["peak_base"] = int(base.peak)
		best["segs_base"] = int(base.n)
		_whole_stat(best, got)
	return best


func _measure_lianyu_tusu(tier: String) -> Dictionary:
	var party := [XTusu.ACTOR, BIND_HOST_ID]
	var s := _lianyu_state_group(party)
	var tusu := s.actor(XTusu.ACTOR)
	var limit := _check_d282_slots(s, tusu, tier)
	var snapshot := s.to_dict().duplicate(true)
	var battle_seed := 20261117 + XTusu.ACTOR + seed_off
	var cases := []
	# 武装技能（持武者施放，开刃＋锁定／和鸣）
	for w in ["bow", "sword", "book", "hammer"]:
		for k in XTusu.ARM_OF.get(w, []):
			var sid := XTusu.skill_id(str(k))
			if sid > 0:
				cases.append({"sid": sid, "mode": "arm", "w": w})
	# 武具支援（剑气纵横／镇魂重击）与人形本体技
	cases.append({"sid": XTusu.skill_id("support.jianqi"), "mode": "support", "w": "sword"})
	cases.append({"sid": XTusu.skill_id("support.zhenhun"), "mode": "support", "w": "hammer"})
	cases.append({"sid": XTusu.skill_id("body.phys"), "mode": "body", "w": ""})
	cases.append({"sid": XTusu.skill_id("body.mag"), "mode": "body", "w": ""})
	var best := {}
	var all_rows := []
	for c in cases:
		var sid := int(c.sid)
		if sid <= 0:
			continue
		var sk := XDB.rec("Skills", sid)
		if sk.is_empty() or not XSmartAI.for_opponent(sk):
			continue
		var r := _tusu_duo_peaks(snapshot, sk, battle_seed, str(c.mode), str(c.w))
		if r.is_empty():
			continue
		all_rows.append(r)
		if best.is_empty() or int(r.peak) > int(best.peak):
			best = r
	if best.is_empty():
		return {}
	XState._become_current(s)
	var row := best.duplicate()
	row["build"] = _build_desc(tusu)
	row["brand_mult"] = XTianqiBrand.mult(tusu, s)
	row["battle_tier"] = XTianqiSkills.battle_tier(tusu, s)
	var mastery := XSkillMastery.level(tusu, int(row.input_skill))
	mastery_seen = maxi(mastery_seen, mastery)
	row["bind_probe"] = {"mode": "tusu_duo", "party": party, "host": BIND_HOST_ID,
		"kairen": true, "lock_or_heming": true}
	row["lianyu"] = {"gear": tusu.get_meta("lianyu_gear"), "race_rank": int(XRace.data(s, tusu).rank),
		"mastery": mastery, "mastery_cap": XSkillMastery.max_level(int(row.input_skill)),
		"skill_learned": tusu.skill_ids.has(int(row.input_skill)), "secret_limit": limit,
		"cast_peaks": [], "forced_diagnostics": [], "forced_main": all_rows}
	return row


func _sample_xuan_liexing(snapshot: Dictionary, sk: Dictionary, sample_seed: int) -> Dictionary:
	var s := XState.from_dict(snapshot.duplicate(true))
	XState._become_current(s)
	var logic := _lianyu_battle_group(s, sample_seed)
	var xuan: XActor = s.actor(XXuanBattle.XUAN)
	var host: XActor = s.actor(BIND_HOST_ID)
	var e = logic.enemies[0]
	if XXuanBattle.auto_enabled():
		invalid = true
		push_error("T502 璇手动列星探针不应处于星契自律模式")
		logic.end_battle()
		return {}
	if not XBinding.bind(xuan, host, "jixing"):
		invalid = true
		push_error("T502 璇寄星绑定失败")
		logic.end_battle()
		return {}
	# 与 T496 米拉黑龙／宿傩看破／五条悟苍赫印同口径：直接置列星态，避免先执行一次技能触发装备行动后状态
	XXuanBattle._liexing(logic, xuan)
	var cover: Array = XXuanBattle.beneficiaries(xuan).list
	var shadow_n: int = cover.filter(func(t): return t != host).size()
	if shadow_n != XUAN_SHADOW_IDS.size():
		invalid = true
		push_error("T502 璇列星星影数不符：实得 %d，期望 %d" % [shadow_n, XUAN_SHADOW_IDS.size()])
		logic.end_battle()
		return {}
	_pin_def(e)
	e.hp = e.mhp * _target_hp_rate(xuan, sk)
	xuan.hp = xuan.mhp
	xuan.mp = xuan.mmp
	xuan.tp = xuan.max_tp()
	_prime(logic, xuan, e, sk)
	var facs := _cond_facs(xuan, e, sk) if cond_full else {}
	var stats := {"atk": xuan.atk, "mat": xuan.mat, "mhp": xuan.mhp}
	var whole := _cast_whole(logic, xuan, sk, e, facs, true)
	var segs: Array = whole.segs
	var row := {}
	var cf := float(whole.cf)
	if not segs.is_empty():
		var total := 0.0
		for damage in segs:
			total += float(damage)
		row = {"actor": XXuanBattle.XUAN, "input_skill": int(sk.id), "input_name": str(sk.name),
			"skill": int(sk.id), "skill_name": str(sk.name),
			"segments": segs, "peak": roundi(total), "peak_single": roundi(float(segs.max())),
			"variance": int(sk.get("damage", {}).get("variance", 0)),
			"atk": stats.atk, "mat": stats.mat, "mhp": stats.mhp, "forced": true,
			"shadows": shadow_n, "cond_fac": snappedf(cf, 0.0001), "tail": whole.tail, "tail_dropped": whole.tail_dropped, "tail_suspect": whole.tail_suspect}
		if whole.has("whole"):
			row["whole"] = whole.whole
	logic.end_battle()
	return row


func _sample_xuan_auto_tongdiao(snapshot: Dictionary, sample_seed: int, elem_id: int) -> Dictionary:
	var s := XState.from_dict(snapshot.duplicate(true))
	XState._become_current(s)
	var xuan_pre: XActor = s.actor(XXuanBattle.XUAN)
	var c := XXuanChart.chart(s)
	c.sand = 200
	if elem_id > 0:
		# 同调 1 级＋星谱指定元素（验证元素增伤池上限）
		XXuanChart.equip(s, xuan_pre, "tongdiao")
		XXuanChart.set_element(s, elem_id)
	else:
		# 同调 2 级＋跟随宿主攻击元素（1 狗逍遥 3632 万剑归一，物理 elementId=1）
		XXuanChart.learn(s, xuan_pre, "tongdiao")
		XXuanChart.equip(s, xuan_pre, "tongdiao")
	if not XXuanChart.set_control(s, xuan_pre, "auto"):
		invalid = true
		push_error("T502 璇星契自律开启失败")
		return {}
	var logic := _lianyu_battle_group(s, sample_seed)
	var xuan: XActor = s.actor(XXuanBattle.XUAN)
	var host: XActor = s.actor(BIND_HOST_ID)
	var e = logic.enemies[0]
	if not XXuanBattle.auto_enabled() or not XBinding.bind(xuan, host, "jixing"):
		invalid = true
		push_error("T502 璇自律寄星失败")
		logic.end_battle()
		return {}
	XBinding.gain(xuan, 2)
	var sk_lg := XDB.rec("Skills", XTusuXuan.skill_id(XXuanBattle.XUAN, "lengguang"))
	var sk_host := XDB.rec("Skills", 3632) if elem_id == 0 else {"id": 999999, "scope": 1, "damage": {"type": 1, "elementId": 0}}
	_pin_def(e)
	e.hp = e.mhp * _target_hp_rate(xuan, sk_lg)
	_prime(logic, xuan, e, sk_lg)
	XXuanBattle.note_target(e)
	XStateEffects.force_critical = true
	var logs := XXuanBattle.end_action(logic, host, sk_host)
	XStateEffects.force_critical = false
	var segs := []
	_collect_hits(logs, e, segs)
	logic.end_battle()
	var total := 0.0
	for damage in segs:
		total += float(damage)
	return {"peak": roundi(total), "segments": segs}


func _measure_lianyu_xuan(tier: String) -> Dictionary:
	var party := [XXuanBattle.XUAN, BIND_HOST_ID] + XUAN_SHADOW_IDS
	var s := _lianyu_state_group(party)
	var xuan := s.actor(XXuanBattle.XUAN)
	var limit := _check_d282_slots(s, xuan, tier)
	var snapshot := s.to_dict().duplicate(true)
	var battle_seed := 20261117 + XXuanBattle.XUAN + seed_off
	var sk_lg := XDB.rec("Skills", XTusuXuan.skill_id(XXuanBattle.XUAN, "lengguang"))
	var best := {}
	var base := {}
	var got := []
	for n in hits:
		var r := _sample_xuan_liexing(snapshot, sk_lg, battle_seed + n)
		if r.is_empty():
			continue
		got.append(r)
		if best.is_empty() or int(r.peak) > int(best.peak):
			best = r
		var nseg: int = (r.segments as Array).size()
		if base.is_empty() or nseg < int(base.n) or (nseg == int(base.n) and int(r.peak) > int(base.peak)):
			base = {"n": nseg, "peak": int(r.peak)}
	if best.is_empty():
		return {}
	best["peak_base"] = int(base.peak)
	best["segs_base"] = int(base.n)
	_whole_stat(best, got)
	# 附带监控：2 人编组（璇＋1 狗逍遥）星契自律＋同调（验证不越 3.5×）
	var duo_s := _lianyu_state_group([XXuanBattle.XUAN, BIND_HOST_ID])
	var duo_snap := duo_s.to_dict().duplicate(true)
	var auto_host_peak := 0
	var auto_host_segs := []
	var auto_elem_peak := 0
	var auto_elem_segs := []
	for n in hits:
		var ah := _sample_xuan_auto_tongdiao(duo_snap, battle_seed + n, 0)
		if int(ah.peak) > auto_host_peak:
			auto_host_peak = int(ah.peak)
			auto_host_segs = ah.segments
		var ae := _sample_xuan_auto_tongdiao(duo_snap, battle_seed + n, 2)
		if int(ae.peak) > auto_elem_peak:
			auto_elem_peak = int(ae.peak)
			auto_elem_segs = ae.segments
	XState._become_current(s)
	var row := best.duplicate()
	row["build"] = _build_desc(xuan)
	row["brand_mult"] = XTianqiBrand.mult(xuan, s)
	row["battle_tier"] = XTianqiSkills.battle_tier(xuan, s)
	var mastery := XSkillMastery.level(xuan, int(row.input_skill))
	mastery_seen = maxi(mastery_seen, mastery)
	row["bind_probe"] = {
		"mode": "xuan_liexing_4p",
		"party": party,
		"host": BIND_HOST_ID,
		"shadows": XUAN_SHADOW_IDS,
		"auto_tongdiao_duo": {
			"party": [XXuanBattle.XUAN, BIND_HOST_ID],
			"host_phys_peak": auto_host_peak,
			"host_phys_segs": auto_host_segs,
			"elem_fire_peak": auto_elem_peak,
			"elem_fire_segs": auto_elem_segs,
		},
	}
	row["lianyu"] = {"gear": xuan.get_meta("lianyu_gear"), "race_rank": int(XRace.data(s, xuan).rank),
		"mastery": mastery, "mastery_cap": XSkillMastery.max_level(int(row.input_skill)),
		"skill_learned": xuan.skill_ids.has(int(row.input_skill)), "secret_limit": limit,
		"cast_peaks": [], "forced_diagnostics": [], "forced_main": [best]}
	return row


# ---- T662：181 芙空（红光路／异化路）与 182 咩咩子（棘王／基础）炼狱量数 ----

func _sync_fukong_mastery(a: XActor) -> void:
	var ratio := 1.0 if book_build == ZHENGDAO else 0.8
	for sid in a.skill_ids:
		var mx := XSkillMastery.max_level(int(sid))
		if mx > 0:
			XSkillMastery.set_level(a, int(sid), maxi(1, floori(float(mx) * ratio)))


func _prime_fukong_form(logic: XBattleLogic, a: XActor, e, form: String, sk: Dictionary) -> void:
	if form == "fukong_red":
		XTianqiFukong.set_qi(logic, a, XTianqiFukong.QI_MAX)  # 满 3 层龙气 → 红光活性
		XTianqiFukongRed.enter_airborne(logic, a)             # 滞空（俯冲条件、暴伤 +30%）
		if fukong_overload and int(sk.get("id", 0)) in XTianqiFukongRed.DAMAGE_ACTIVES:
			logic._state_add(a, XTianqiFukongRed.ST_OVERLOAD)
	elif form == "fukong_alien":
		XTianqiFukongAlien.add_erosion(logic, e, XTianqiFukongAlien.EROSION_MAX, a)
		var d := XTianqiFukongAlien._d(a)
		d.pulse_until = int(logic.turn) + XTianqiFukongAlien.PULSE_TURNS
		d.pulse_cdmg = XTianqiFukongAlien.SYMBIOSIS_CDMG_PER * float(XTianqiFukongAlien.EROSION_MAX)  # 单体木桩实战吸满 5 层
		if not a.state_ids.has(XTianqiFukongAlien.ST_PULSE):
			logic._state_add(a, XTianqiFukongAlien.ST_PULSE)
	elif form == "miemiezi_king":
		XTianqiMiemiezi.set_diamond(logic, a, XTianqiMiemiezi.SPIKE_MAX)
		XTianqiMiemiezi.add_lacer(logic, e, XTianqiMiemiezi.LACER_MAX)
	elif form == "miemiezi_base":
		XTianqiMiemiezi.set_spikes(logic, a, XTianqiMiemiezi.SPIKE_MAX)
	a.param_mark_dirty()
	a.param_refresh()


var fukong_natural := false   # 真：不预置龙气、棘、侵蚀，开场点不出来的就不量（T1017 返修3，A 组基线用）


func _sample_fukong_pair(snapshot: Dictionary, id: int, form: String, sk: Dictionary, sample_seed: int) -> Dictionary:
	var s := XState.from_dict(snapshot.duplicate(true))
	XState._become_current(s)
	var a := s.actor(id)
	if id == XTianqiFukong.ACTOR_FUKONG:
		var rt := "red" if form == "fukong_red" else ("alien" if form == "fukong_alien" else "base")
		XTianqiFukong.set_fukong_route(a, rt)
	elif id == XTianqiFukong.ACTOR_MIEMIEZI:
		XTianqiFukong.set_miemiezi_king(a, form == "miemiezi_king")
	_sync_fukong_mastery(a)
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	var logic := _lianyu_battle(s, a, sample_seed)
	var e = logic.enemies[0]
	e.hp = e.mhp * _target_hp_rate(a, sk)
	if not fukong_natural:
		_prime_fukong_form(logic, a, e, form, sk)
	elif not logic.can_use(a, sk):
		logic.end_battle()
		return {}
	var stats := {"atk": a.atk, "mat": a.mat, "mhp": a.mhp, "cri": a.cri}
	XStateEffects.force_critical = true
	var logs: Array = logic.execute(a, sk, e, true)
	var main_segs := []
	_collect_hits(logs, e, main_segs)
	# 结算本招自带的派生段（飞刺、剥落飞刺、引爆、回旋斩、终焉爆炸、余震等；不走 queue_again 再动）
	var flogs: Array = XTianqiFukong.finish(logic, a, sk)
	var fin_segs := []
	_collect_hits(flogs, e, fin_segs)
	XStateEffects.force_critical = false
	logic.end_battle()
	var all_segs := main_segs + fin_segs
	if all_segs.is_empty():
		return {}
	var main_sum := 0.0
	for v in main_segs:
		main_sum += float(v)
	var total := main_sum
	for v in fin_segs:
		total += float(v)
	return {
		"actor": id, "form": form,
		"input_skill": int(sk.id), "input_name": str(sk.name),
		"skill": int(sk.id), "skill_name": str(sk.name),
		"segments": all_segs, "main_segments": main_segs, "finish_segments": fin_segs,
		"peak": roundi(total), "peak_execute_only": roundi(main_sum),
		"peak_single": roundi(float(all_segs.max())),
		"variance": int(sk.get("damage", {}).get("variance", 0)),
		"atk": stats.atk, "mat": stats.mat, "mhp": stats.mhp, "cri": snappedf(float(stats.cri), 0.001),
		"forced": not fukong_natural,
	}


func _measure_lianyu_fukong_pair(s: XState, a: XActor, tier: String) -> Dictionary:
	var id := int(a.actor_id)
	var limit := _check_d282_slots(s, a, tier)
	var snapshot := s.to_dict().duplicate(true)
	var battle_seed := 20261117 + id + seed_off
	var forms := []
	if id == XTianqiFukong.ACTOR_FUKONG:
		if fukong_route == "red":
			forms = ["fukong_red"]
		elif fukong_route == "alien":
			forms = ["fukong_alien"]
		else:
			forms = ["fukong_red", "fukong_alien"]
	else:
		forms = ["miemiezi_base"] if miemiezi_base else ["miemiezi_king"]
	var best := {}
	var all_rows := []
	var by_form := {}
	for form in forms:
		var probe_s := XState.from_dict(snapshot.duplicate(true))
		XState._become_current(probe_s)
		var pa := probe_s.actor(id)
		if id == XTianqiFukong.ACTOR_FUKONG:
			XTianqiFukong.set_fukong_route(pa, "red" if form == "fukong_red" else "alien")
		else:
			XTianqiFukong.set_miemiezi_king(pa, form == "miemiezi_king")
		var active_ids := XTianqiFukong.active_skill_ids(pa)
		var form_best := {}
		for sid in active_ids:
			var sk := XDB.rec("Skills", int(sid))
			if sk.is_empty() or int(sk.get("damage", {}).get("type", 0)) != 1:
				continue
			var sk_best := {}
			for n in hits:
				var r := _sample_fukong_pair(snapshot, id, form, sk, battle_seed + n)
				if r.is_empty():
					continue
				if sk_best.is_empty() or int(r.peak) > int(sk_best.peak):
					sk_best = r
			if not sk_best.is_empty():
				all_rows.append(sk_best)
				if form_best.is_empty() or int(sk_best.peak) > int(form_best.peak):
					form_best = sk_best
				if best.is_empty() or int(sk_best.peak) > int(best.peak):
					best = sk_best
		if not form_best.is_empty():
			by_form[form] = {
				"skill": int(form_best.skill), "skill_name": str(form_best.skill_name),
				"peak": int(form_best.peak), "peak_execute_only": int(form_best.peak_execute_only),
				"peak_single": int(form_best.peak_single),
			}
	if best.is_empty():
		return {}
	XState._become_current(s)
	var row := best.duplicate()
	row["build"] = _build_desc(a)
	row["brand_mult"] = XTianqiBrand.mult(a, s)
	row["battle_tier"] = XTianqiSkills.battle_tier(a, s)
	row["forms"] = by_form
	var mastery := maxi(1, floori(float(XSkillMastery.max_level(int(row.input_skill))) * (1.0 if book_build == ZHENGDAO else 0.8)))
	mastery_seen = maxi(mastery_seen, mastery)
	row["lianyu"] = {"gear": a.get_meta("lianyu_gear"), "race_rank": int(XRace.data(s, a).rank),
		"mastery": mastery, "mastery_cap": XSkillMastery.max_level(int(row.input_skill)),
		"skill_learned": true, "secret_limit": limit,
		"cast_peaks": [], "forced_diagnostics": [], "forced_main": all_rows}
	return row
