extends Node
## 【cc·T082】期四实机标定 K（基础数值重构 v0.4 第九节第 1～3 步）：总开关开着，每人单独对木桩打自己「条件全中后最大的一段」，取暴击里最大的一个伤害数字。
## 不是专项（不在 tests/ 顶层，检查.sh 不跑）；单独跑：
##   godot --headless --audio-driver Dummy --path 01_Godot工程 -s res://tests/test_main_loop.gd res://tests/virtual_player/k_calibrate.tscn -- \
##     [--tier=super|strong|weak|all] [--k=<K，缺省读表>] [--hits=20] [--out=<json>] [--actors=1,2] [--single] [--brand=<0～100，缺省 100>]
##
## 口径（稿第三节第 3 条，能做到的）：
## - 81 级；每栏从原版装备里挑主属性最高的一件（不限品质、不要专属），实例改成 80 级神话（meta req_level 80、quality 14）→ 新底子按表算；
##   本人专属法宝（没有就破攻／尊魔）99 级；技能熟练度拿满（MASTERY 开）；喝天平酒、助力位空、只上这一个人。
## - 木桩：这一场第一个敌人，物防魔防都改成 8200，每下之前回满；强制暴击（XStateEffects.force_critical）。
## - D195（Kyo 11-18，T175）：口径＝一次施放的总伤害（每段先封单段上限再相加）＝下面的峰值单段 × 整次施放实测的「各段合计÷最大一段」（_cast_ratio，每遍新开一场，3 遍取中位；--single 回到旧口径）。
## - 「这一下」：卡上每个伤害技能各打 hits 次，取最大的一个数；条件全中靠换算——同一下里卡面公式值 v0（XTianqiSkills.formula，含当下的条件）
##   和条件全中的值 v_full（卡面系数×Σ权重×各条件最大倍率，封到档位上限，口径同 天启篇数据校验.py single_hit_effective）都是线性乘在后面所有乘区前面的，
##   所以 峰值 ＝ 量到的数 × v_full ÷ v0。
## - 没做到的（报告里列着，交付单写差多少）：词条掷满挑最大、黑印满配攒五层、真印无视防御、秘籍格、号卷——这几样都进伤害池。
## - 烙印（T220，T073-e 翻开关后）：XTianqiBrand 开着、每人刻印、立到逆命、烙印 --brand（缺省 100%）真打进去（K 那一项按角色取的乘数）；
##   --brand=0 回到 T082～T205 的口径（烙印 0，报告里 max_brand 照 ×(1＋max_bonus) 换算）。只调 execute／apply，不走 start_turn，发作不会出现。
## 输出：每人一行（技能、量到的最大数、v0、v_full、峰值），再按档位取最大、中位。
## T258（无限成长③，稿 天启篇_无限成长_v0.4 第四节「定装量法」）：
##   --layers=0,12,24,30  直接给层数（不用真去攒）：0 层那一次按老办法挑整套装备和词条（定装），之后每层原样套回，不重挑；
##                        渡鸦灌满魂（soul＝表里 base＝20 万再加层数的计数）、奈叶先走满 2000 次基础段再给超出的计数、流萤余烬 3000＋胜场超出的计数。
##   --reconfig=24,30     这几层在定装量完以后再「放开重挑」量一次（重配上界），D148 按定装和重配里高的那个判。
##   --exact／--noisy     浮动关成 0 再乘 (1＋浮动%)（掷满的上限），数每次一样；T222 起缺省一律开，--noisy 回「取 hits 次里最大」。
##   --set-flat=167:4:110,108:1:2000,108:0:700  临时改表里每层平加（只改内存，标定用；定下的数再写进 growth.json）。
##   输出 K_LAYER 行：actor、layers、mode(fixed/reconfig)、peak（含烙印）、no_brand（÷烙印乘数）、mat、mhp、mmp。

const RF := preload("res://tests/virtual_player/real_floor.gd")
const NEED := preload("res://tests/virtual_player/kit_need.gd")
const LEVEL := 81
const FABAO := 99
## --level=<L>（T163 量成长曲线）：角色 L 级，装备按 min(80, L−1) 级神话，法宝按 99×L÷81 级；缺省 81／80／99（甲档口径）
static var level := LEVEL
static var gear_level := 80
static var fabao_level := FABAO
const GENERAL_ATK := 3557
const GENERAL_MAT := 3556
const TROOP := 4  # 缺省敌群；_measure 里会往后找第一个「不是守层者、不是首领」的敌人（天启篇元素牌对它恒中性）
const DEF := 8200.0
const MYTH_QUALITY := "14"

static var hold_states: Array = []
static var nanoha_new := false  # --nanoha=old|new（T927）：old＝魔法过半不算、凤霞不吃魔力强化；new＝开打先按当前魔法对齐一次魔法领域（这台子不走 start_turn）
var tier_arg := "super"
var k_arg := -1.0
var hits := 20
var out_path := ""
var only: Array = []
var debug := false
var no_advance := false  # --no-advance：不进阶（T163 前的口径，对照用）
var single := false  # --single：D195 前的口径（一次施放里跳出来最大的一个数），对照用
const CAST_RUNS := 3  # D195：每招整次施放几遍，取段数比（合计÷最大段）的中位
var per_skill := false  # --per-skill：每招打印一行（T163 查模块角色的大招有没有量到）
var mastery_seen := 0
var no_mastery := false
var no_fabao := false
var bare := false  # --bare：不补甲档五样（回到 v3 口径，对照用）
var trumpet_n := 2  # 号卷：七卷里打单体加伤害的只有二号血海（目标生命低于 33% +50%）；条件全中＝木桩生命压到 30%
var report := {}
static var add_rework := true  # T295 起默认开；--no-rework 回旧口径（只量 skill_ids）。T280 --add-rework（仍认，无效果）：技能表里有伤害的技能不在 skill_ids 里（五行／形态切换类，如 71 诸葛孔明）时也补进要量的名单
var surv_mode := false  # --survive（T280）：标准敌人每回合物理＋魔法各打一下（固定攻击），角色自动战斗带自己的护盾／回复／减伤／复活技能，记撑过的回合数
var surv_atk := 15000.0  # --surv-atk=N：标准敌人攻击（技能 3／1 的伤害＝攻击×4）
const SURV_TURNS := 60
var surv_pure_auto := false  # --surv-pure-auto：生存实测只用游戏自带自动战斗选招（默认再加「保命技先放」规则，见 _protect_cmd）
var stats_mode := false  # --stats（T280）：不量伤害，只按同一套标准养成（81 级、进阶满、同一套装备）打印每人面板，给六维生存／速度排名用
## T204＋T209：停用中但要进量表的超强者（152 徐凤年）
const PROBE_ENABLE := [152]
## T209（协调 11-18）：成长型角色按标定点的成长量量，不是 0 也不是无穷——108 奈叶适应击杀次数（--nanoha-kills=N，缺省 2000＝软上限起点）、
## 179 流萤余烬（天启篇封顶 3000，--ember=N）；167 渡鸦灵魂在条件里按满算（cond_max），天启篇封顶 15 万／20 万
var nanoha_kills := 2000
var ember := 3000.0
## T220：烙印（百分数）；-1＝缺省（开关开着时 100）
var brand_pct := -1.0
## T258：--layers 的层数列表（空＝老口径）、--reconfig 的层数列表、层数模式下 K_LAYER 行收集
var layer_list: Array = []
var reconfig_list: Array = []
var set_flat: Array = []
var noisy := false
var relic := ""  # --relic=famine：多穿一件骑士遗物（不占栏，追加在装备表末尾）、开战后资历叠到 --relic-stacks（缺省 30，满）：量饥荒遗物放大层数那一截（T258 验收 5）
var relic_stacks := 30
var soul_arg := -1.0  # --soul=N：渡鸦灵魂（缺省：--layers 时灌满 20 万，否则不动）
var seed_off := 0  # --seed=N：随机流偏移（--noisy 重复量偏差用）
var exact := false  # --exact：浮动关掉、乘上限（T258；T222 起缺省开，--noisy 关）


## 人和人比，天平货一律不算（T1017）
func _init() -> void:
	RF.goods = false


func _ready() -> void:
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "k_calibrate"):  # T689：量数一律关测试模式，关不掉就拒跑
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tier="):
			tier_arg = a.substr(7)
		elif a.begins_with("--k="):
			k_arg = float(a.substr(4))
		elif a.begins_with("--hits="):
			hits = int(a.substr(7))
		elif a.begins_with("--out="):
			out_path = a.substr(6)
		elif a == "--no-fabao":
			no_fabao = true
		elif a == "--no-fabao-table":  # T163：法宝不读表（XTianqiGear.FABAO_TABLE 关，对照用）
			XTianqiGear.FABAO_TABLE = false
		elif a == "--no-mastery":
			no_mastery = true
		elif a == "--bare":
			bare = true
		elif a == "--no-advance":
			no_advance = true
		elif a.begins_with("--level="):
			level = clampi(int(a.substr(8)), 1, LEVEL)
			gear_level = mini(80, maxi(1, level - 1))
			fabao_level = mini(FABAO, roundi(FABAO * level / float(LEVEL)))
		elif a == "--no-tune":  # T163：D189 逐个调角色的覆盖层关掉（改前对照、量成长曲线用）
			XTianqiBase.TUNE_D189 = false
		elif a == "--no-d198":  # T192：只关 D198（偏弱超强者调高）覆盖层，改前对照用
			XTianqiBase.TUNE_D198 = false
		elif a == "--no-d208":  # T204：只关 D208（宿傩终式按段）覆盖层，改前对照用
			XTianqiBase.TUNE_D208 = false
		elif a == "--no-d209":  # T204＋T209：只关 D209（超强者按名次重排）覆盖层，改前对照用
			XTianqiBase.TUNE_D209 = false
		elif a.begins_with("--nanoha-kills="):
			nanoha_kills = maxi(0, int(a.substr(15)))
		elif a.begins_with("--brand="):
			brand_pct = clampf(float(a.substr(8)), 0.0, 100.0)
		elif a.begins_with("--ember="):
			ember = maxf(0.0, float(a.substr(8)))
		elif a == "--exact":
			exact = true
		elif a.begins_with("--seed="):
			seed_off = int(a.substr(7)) * 1000
		elif a.begins_with("--soul="):
			soul_arg = float(a.substr(7))
		elif a.begins_with("--relic="):
			relic = a.substr(8)
		elif a.begins_with("--relic-stacks="):
			relic_stacks = int(a.substr(15))
		elif a == "--noisy":
			noisy = true
		elif a.begins_with("--hold="):  # T912：开打后一直带着的状态（奈叶凤霞姿态 1769：标定层数魔法时要算进魔攻）
			hold_states = Array(a.substr(7).split(",", false)).map(func(x): return int(x))
		elif a == "--nanoha=old":
			XNanoha.PHOENIX_RATE /= XNanoha.POWER_PHOENIX
		elif a == "--nanoha=new":
			nanoha_new = true
		elif a.begins_with("--layers="):
			layer_list = Array(a.substr(9).split(",")).map(func(x): return int(x))
		elif a.begins_with("--reconfig="):
			reconfig_list = Array(a.substr(11).split(",")).map(func(x): return int(x))
		elif a.begins_with("--set-flat="):
			for it in a.substr(11).split(","):
				var q := it.split(":")
				if q.size() == 3:
					set_flat.append([int(q[0]), str(q[1]), int(q[2])])
		elif a == "--single":
			single = true
		elif a == "--debug-cast":
			_debug_cast = true
		elif a == "--old-cast":  # T558：回到「apply 单下×段数比（中位）」旧口径对照
			old_cast = true
		elif a == "--add-rework":
			add_rework = true
		elif a == "--survive":
			surv_mode = true
		elif a == "--surv-pure-auto":
			surv_pure_auto = true
		elif a.begins_with("--surv-atk="):
			surv_atk = float(a.substr(11))
		elif a == "--no-rework":
			add_rework = false
		elif a == "--stats":
			stats_mode = true
		elif a == "--per-skill":
			per_skill = true
		elif a == "--debug":
			debug = true
		elif a.begins_with("--actors="):
			only = Array(a.substr(9).split(",")).map(func(x): return int(x))
	_run.call_deferred()


func _run() -> void:
	XMessageBox.auto = true
	var was := [XTianqiBase.PHASE4, XTianqiSkills.MASTERY, XTianqiBrand.ENABLED]
	XTianqiBase.PHASE4 = true
	XTianqiSkills.MASTERY = true
	if brand_pct < 0.0:
		brand_pct = 100.0 if XTianqiBrand.ENABLED else 0.0
	XTianqiBrand.ENABLED = brand_pct > 0.0
	XTianqiSkills.reload_table()
	XTianqiBase.clear_cache()
	XTianqiGear.clear_effective_cache()
	_apply_set_flat()
	if not noisy:  # T222：缺省一律确定值口径（浮动关掉、乘「取 20 次最大」的期望）；--noisy 才回抽样取最大
		exact = true
	var rules: Dictionary = XTianqiBalance.data().get("combat_rules", {})
	if k_arg > 0.0:
		rules["base_damage"] = k_arg
	report = {"k": float(rules.get("base_damage", 1.0)), "hits": hits, "tune_d189": XTianqiBase.TUNE_D189, "tune_d198": XTianqiBase.TUNE_D198, "tune_d208": XTianqiBase.TUNE_D208, "tune_d209": XTianqiBase.TUNE_D209, "level": level, "gear_level": gear_level, "fabao_level": fabao_level, "def": DEF, "rows": [], "tiers": {},
		"brand_max_bonus": float(XTianqiBrand.data().get("power", {}).get("max_bonus", 0.5)),
		"caps": _runtime_caps(),  # T643 R1（验收 11）：改读运行时 XTianqiBase.single_hit_cap(a)（超强者含档折算为 4.4）
		"build": "bare" if bare else "full", "metric": "single" if single else "cast_total",
		"brand_pct": brand_pct,
		"missing": (["词条掷满挑最大", "黑印满配攒五层", "真印无视防御", "秘籍格", "号卷"] if bare else []) + ([] if brand_pct > 0.0 else ["烙印（--brand=0＝烙印 0；锚临时取 200 万＝300 万÷1.50，稿第九节第 3 条）"])}
	var tiers := [XTier.SUPER, XTier.STRONG, XTier.WEAK] if tier_arg == "all" else [{"super": XTier.SUPER, "strong": XTier.STRONG, "weak": XTier.WEAK}[tier_arg]]
	# T204＋T209（协调 11-18）：超强者 18 人都要进量表——152 徐凤年（停用中）走 probe_enabled、180 五条悟（天启篇专属、要解锁最强之名）临时当已解锁；量完还原
	# T662：显式 --actors 包含 181 芙空／182 咩咩子时临时放开占位 unlock_override，量完还原，不波及未传 --actors 的旧跑法
	var probe_was: Array = XImportedBalance.probe_enabled.duplicate()
	var gojo_was := XGojo.unlock_override
	var ph_was: Dictionary = XTianqiPlaceholders.unlock_override.duplicate()
	XImportedBalance.probe_enabled = probe_was + PROBE_ENABLE
	XGojo.unlock_override = 1
	for fid in XTianqiFukong.ACTORS:
		if only.has(int(fid)):
			XTianqiPlaceholders.unlock_override[int(fid)] = true
	for tier in tiers:
		var peaks := []
		var tier_ids: Array = XTianqiSkills.ids(tier, true).duplicate()
		if tier == XTier.SUPER:
			for fid in XTianqiFukong.ACTORS:
				if only.has(int(fid)) and not tier_ids.has(int(fid)):
					tier_ids.append(int(fid))
		for id in tier_ids:
			if not only.is_empty() and not only.has(int(id)):
				continue
			if XImportedBalance.is_disabled_actor(int(id)) and int(id) != XGojo.ACTOR and not XTianqiFukong.owns_actor(int(id)):  # 五条悟／芙空／咩咩子的 hidden 看「当前存档」，_state 之前可能还不是天启篇档
				print("K_SKIP %d disabled" % int(id))
				continue
			if surv_mode:
				_emit_surv(int(id), tier)
				continue
			if stats_mode:
				_emit_stat(int(id), tier)
				continue
			if not layer_list.is_empty():
				_measure_layers(int(id), tier)
				continue
			var row := _measure(int(id), tier)
			if row.is_empty():
				print("K_SKIP %d no_damage_row" % int(id))  # 量不出伤害（如 175 谷雨全是治疗）
				continue
			row["tier"] = tier
			report.rows.append(row)
			if row.peak != null:   # 没有基线的（T984 A 组「无可用基线」）不进中位
				peaks.append(float(row.peak))
			print("K_ROW %s" % JSON.stringify(row))
		peaks.sort()
		if not peaks.is_empty():
			report.tiers[tier] = {"n": peaks.size(), "max": peaks[-1], "median": peaks[peaks.size() / 2],
				"max_brand": peaks[-1] * (1.0 + float(report.brand_max_bonus)) if brand_pct <= 0.0 else peaks[-1]}
	XImportedBalance.probe_enabled = probe_was
	XGojo.unlock_override = gojo_was
	XTianqiPlaceholders.unlock_override = ph_was
	XTianqiBase.PHASE4 = was[0]
	XTianqiSkills.MASTERY = was[1]
	XTianqiBrand.ENABLED = was[2]
	report["mastery_max_level_seen"] = mastery_seen
	print("K_REPORT " + JSON.stringify(report.tiers) + " mastery=" + str(mastery_seen))
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)  # 相对路径按 Godot 的工作目录算，写不出时报错（T204：用绝对路径）
		if f == null:
			push_error("K 探针写不出 %s（%s）；--out 用绝对路径" % [out_path, FileAccess.get_open_error()])
		else:
			f.store_string(JSON.stringify(report, " "))
	get_tree().quit.call_deferred(0)


## T643 R1（验收 11）：按三档代表角色实时读 XTianqiBase.single_hit_cap(a)，反映运行时含档折算后的实际封顶
func _runtime_caps() -> Dictionary:
	var prev := XState.current
	var reps := {XTier.WEAK: 3, XTier.STRONG: 1, XTier.SUPER: 167}
	var s := XTianqi.start_new_game(3, "lianyu", reps.values())
	XTianqi.take_pending()
	XState.current = s
	var out := {}
	for t in reps:
		out[t] = XTianqiBase.single_hit_cap(s.actor(int(reps[t])))
	XState.current = prev
	return out


## T280：生存实测（K_SURV 行）。单人对木桩敌人，敌人每回合固定打两下——物理（技能 3，hitType 1）和魔法（技能 1，hitType 2），伤害基数＝敌人攻击×4，
## 防御、魔防、承伤率、档位承伤、护盾、减伤状态、复活全走游戏自己的结算；角色自动战斗（带自己的护盾／回复／减伤／复活技能正常放，魔法、TP 照耗）。
## 记：撑过的回合数（倒下那一回合算撑到上一回合；撑满 SURV_TURNS 记满）、死时（或打满时）的总承伤、期间总回复量
func _emit_surv(id: int, tier: String) -> void:
	var s := _state(id)
	var a := s.actor(id)
	var logic := XBattleLogic.new()
	RF.open_dummy(logic, _troop(s), s, XBattleRandom.create(str(s.random_master)))
	logic.auto = true
	var foes: Array = logic.alive(logic.enemies)
	if foes.is_empty():
		return
	for m in logic.actors:
		if m is XActor and int(m.actor_id) == id:
			a = m  # 开战后站场的是 logic.actors 里的（不一定是 s.actor 同一个对象）
	var e = foes[0]
	e.add_param(0, 1.0e9)
	e.add_param(2, surv_atk - e.param(2))
	e.param_mark_dirty()
	var sk_p: Dictionary = XDB.rec("Skills", 3)
	var sk_m: Dictionary = XDB.rec("Skills", 1)
	var taken := 0.0
	var healed := 0.0
	var rounds := 0
	var prot := 0
	var died := false
	for r in SURV_TURNS:
		logic.start_turn()
		logic.take_turn_start_logs()
		var guard := 0
		while guard < 60:
			guard += 1
			var u := logic.next_subject()
			if u == null or logic.is_over():
				break
			var hp0 := float(a.hp)
			if u is XEnemy:
				var lg := logic.act(u, sk_p, null)
				if debug and r < 2:
					for q in lg:
						if q is Dictionary:
							var qq: Dictionary = q.duplicate()
							qq.erase("skill")
							print("K_DEBUG surv log %s" % str(qq).left(300))
				var hp1 := float(a.hp)
				if not a.is_dead() and not logic.is_over():
					logic.act(u, sk_m, null)
				var hp2 := float(a.hp)
				taken += maxf(0.0, hp0 - hp2)
				if debug and r < 3:
					print("K_DEBUG surv r=%d hp %s -> %s -> %s ; actors0=%s same=%s mhp=%s" % [r, hp0, hp1, hp2, logic.actors[0].hp, logic.actors[0] == a, a.mhp])
			else:
				var cmd := [] if surv_pure_auto else _protect_cmd(logic, u)
				if cmd.is_empty():
					cmd = logic.decide(u)
				else:
					prot += 1
				logic.act(u, cmd[0], cmd[1])
				e.recover_all()  # 木桩每下之后回满，角色打不死它、战斗不会提前结束
				var d := float(a.hp) - hp0
				if d > 0.0:
					healed += d
			if logic.is_over():
				break
		if logic.is_lost() or a.is_dead():
			died = true
			break
		logic.end_turn()
		rounds = r + 1
	var row := {"actor": id, "tier": tier, "rounds": rounds, "died": died, "taken": roundi(taken), "healed": roundi(healed), "hp_left": roundi(a.hp), "mhp": roundi(a.mhp), "atk": surv_atk, "protect_casts": prot, "secrets": a.get_meta("k_secrets", [])}
	print("K_SURV %s" % JSON.stringify(row))
	logic.end_battle(0)


## T280：保命技先放——自动战斗的默认选招可能一直不放护盾、回复、减伤，生存实测按「玩家会放自己的保命技」补一条：
## 技能表（skill_rework）里不带伤害、类别是护盾／治疗／复活，或描述含自盾／减伤／免死／回血的技能，能用就放（护盾、减伤类每回合都可放，回复类血量不到 90% 才放），否则交回自动战斗。
const PROT_KINDS := ["护盾", "治疗", "单体治疗", "全体治疗", "复活", "复活全体", "光环", "全体增益", "支援"]
func _protect_cmd(logic, u) -> Array:
	if not (u is XActor):
		return []
	var rx := RegEx.create_from_string("护盾|承受伤害 ?[−-]|受到.*伤害 ?[−-]|减伤|免疫死亡|无敌|回复.*生命|恢复.*生命")
	for sid in u.skill_ids:
		var spec: Dictionary = XTianqiSkills.spec(int(sid))
		if spec.is_empty() or spec.has("damage") or str(spec.get("kind", "")) == "被动":
			continue
		var kind := str(spec.get("kind", ""))
		var text := " ".join((spec.get("desc", []) as Array).map(func(x): return str(x)))
		var heal_like := text.contains("回复") or text.contains("恢复") or kind.contains("治疗")
		if not (PROT_KINDS.has(kind) or rx.search(text) != null):
			continue
		if heal_like and not text.contains("护盾") and not text.contains("承受伤害") and u.hp_rate() >= 0.9:
			continue
		if kind.contains("复活") and logic.actors.filter(func(m): return m.is_dead()).is_empty():
			continue
		var rec: Dictionary = XDB.rec("Skills", int(sid))
		if not rec.is_empty() and logic.can_use(u, rec):
			return [rec, null]
	return []


## T280：标准养成下的面板（K_STAT 行）：生命魔法、六项属性、追加行动几率、攻击次数加成、sparam／xparam 全表（伤害率、闪避等）
func _emit_stat(id: int, tier: String) -> void:
	var s := _state(id)
	var a := s.actor(id)
	var ap := 0.0
	for r in a.action_plus_set():
		ap += float(r)
	var sp := []
	var xp := []
	for i in 10:
		sp.append(snappedf(a.sparam(i), 0.0001))
		xp.append(snappedf(a.xparam(i), 0.0001))
	var row := {"actor": id, "tier": tier, "mhp": roundi(a.mhp), "mmp": roundi(a.mmp), "atk": roundi(a.param(2)), "def": roundi(a.param(3)), "mat": roundi(a.param(4)),
		"mdf": roundi(a.param(5)), "agi": roundi(a.param(6)), "luk": roundi(a.param(7)), "action_plus": snappedf(ap, 0.0001), "attack_times": snappedf(a.attack_times_add(), 0.0001),
		"sparam": sp, "xparam": xp}
	print("K_STAT %s" % JSON.stringify(row))


## T209：成长型角色的标定点成长量（见 nanoha_kills、ember）
func _growth(s: XState, a) -> void:
	if int(a.actor_id) == 108:
		for i in nanoha_kills:
			XNanoha.adapt(a)
		report["nanoha_kills"] = nanoha_kills
	elif int(a.actor_id) == 167 and (not layer_list.is_empty() or soul_arg >= 0.0):  # T258：渡鸦灌满魂（基础段 20 万；--soul=N 指定，0＝T220 原口径没灌）
		s.raven["soul"] = soul_arg if soul_arg >= 0.0 else float(XTianqiGrowth.actor_row(XTianqiGrowth.RAVEN).get("base", 200000))
	elif XLiuying.own(a):
		a.state_data["_codexLbEmber"] = ember
		a.state_data["_codexLbEmberWins"] = 0.0
		report["ember"] = ember
	a.param_mark_dirty()


## 条件「成立到最大」的倍率（同 天启篇数据校验.py cond_max）
static func cond_max(c: Dictionary) -> float:
	var i := str(c.get("if", ""))
	if i == "self_mp_frac":
		return minf(1.0, float(c.get("cap", 1.0)))
	var m := 1.0
	if c.has("steps"):
		for st in c.steps:
			m = maxf(m, float(st[1]))
	elif c.has("mult"):
		m = float(c.mult)
	elif c.has("cap"):
		var cap := float(c.cap)
		for v in c.get("cap_with", {}).values():
			cap = maxf(cap, float(v))
		m = 1.0 + cap
	return maxf(1.0, m)


## 条件全中的单段有效系数（不封）
## T558 R4（修小o 核 P1-1）：「条件全中」＝实战同一合法配装、同一时刻能同时成立的最大组合，不再逐条取上限相乘：
## ① 条件里要装着的专属物（need、cap_with、per_with、scale_with、rate_with、rate_add_with 的 "e底号"）按装备栏分组，
##    一栏只能装一件（双持武器栏两件；a 给了就按 a.equip_slots() 数栏），各栏挑乘积最大的那套（天虎令三把千古啸只取一把、黑崎一护五把斩月只取一把）；
## ② 同一个量上互斥的条件（自己生命、自己魔法、目标生命各一个比例，敏捷高于／低于目标）按同一取值联合取最大；
## ③ fixed_states：这些状态号上的目标状态条件不取上限、按当下（a、e 此刻）算——行动收尾的追加段用（主招 consume 已消费的印记，见 t445_book_probe）。
static func eff_full(actor_id: int, sid: int, a = null, e = null, fixed_states: Array = []) -> float:
	var d: Dictionary = XTianqiSkills.spec(sid).get("damage", {})
	return float(d.get("coef", 0.0)) * XTianqiSkills.hit_weight(d) * cond_full_mult(actor_id, sid, a, e, fixed_states)


## 本招适用的全部条件（卡面 conds＋角色行 conds 里 skills 含本招或不限招的）
static func conds_of(actor_id: int, sid: int) -> Array:
	var out: Array = (XTianqiSkills.spec(sid).get("damage", {}).get("conds", []) as Array).duplicate()
	for c in XTianqiSkills.data().get("actors", {}).get(str(actor_id), {}).get("conds", []):
		if c.has("skills") and not (c.skills as Array).any(func(x): return int(x) == sid):
			continue
		out.append(c)
	return out


## T641（T628 K-A）：把本招条件拆成「技能条件（进单段上限）」与「伤池（角色行无 skills 过滤，只乘伤害不进单段上限）」
static func conds_split(actor_id: int, sid: int) -> Dictionary:
	var sk_c: Array = (XTianqiSkills.spec(sid).get("damage", {}).get("conds", []) as Array).duplicate()
	var pool_c: Array = []
	for c in XTianqiSkills.data().get("actors", {}).get(str(actor_id), {}).get("conds", []):
		if c.has("skills"):
			if (c.skills as Array).any(func(x): return int(x) == sid):
				sk_c.append(c)
		elif XTianqiSkills.CAP_DECOUPLE_POOL:
			pool_c.append(c)
		else:
			sk_c.append(c)
	return {"skill": sk_c, "pool": pool_c}


## T641：只含技能条件（不含伤池）的满条件单段有效系数，与 single_hit_effective 同口径
static func eff_full_skill(actor_id: int, sid: int, a = null, e = null, fixed_states: Array = []) -> float:
	if not XTianqiSkills.CAP_DECOUPLE_POOL:
		return eff_full(actor_id, sid, a, e, fixed_states)
	var d: Dictionary = XTianqiSkills.spec(sid).get("damage", {})
	var sk_c: Array = conds_split(actor_id, sid).skill
	var keys := {}
	for c in sk_c:
		var need = c.get("need", null)
		if need is String and need.begins_with("e"):
			keys[need] = true
		for f in _EQUIP_KEYS:
			for k in c.get(f, {}):
				if str(k).begins_with("e"):
					keys[str(k)] = true
	var best := -1.0
	for own in _loadouts(keys.keys(), a):
		best = maxf(best, _joint(sk_c, own, sid, a, e, fixed_states))
	return float(d.get("coef", 0.0)) * XTianqiSkills.hit_weight(d) * best


## T641（T628 K-A）：条件全中并按单段上限封顶后的等效总系数（技能条件封到 cap_lim，伤池另乘不封顶；CAP_DECOUPLE_POOL 关时回旧耦合口径）
static func eff_full_capped(actor_id: int, sid: int, cap_lim: float, a = null, e = null, fixed_states: Array = [], reduce_skill := 1.0, reduce_pool := 1.0) -> float:
	if not XTianqiSkills.CAP_DECOUPLE_POOL or cap_lim <= 0.0:
		var raw := eff_full(actor_id, sid, a, e, fixed_states) * reduce_skill * reduce_pool
		return minf(raw, cap_lim) if cap_lim > 0.0 else raw
	var d: Dictionary = XTianqiSkills.spec(sid).get("damage", {})
	var base_eff := float(d.get("coef", 0.0)) * XTianqiSkills.hit_weight(d)
	var sp := conds_split(actor_id, sid)
	var sk_c: Array = sp.skill
	var pool_c: Array = sp.pool
	var all_c: Array = sk_c + pool_c
	var keys := {}
	for c in all_c:
		var need = c.get("need", null)
		if need is String and need.begins_with("e"):
			keys[need] = true
		for f in _EQUIP_KEYS:
			for k in c.get(f, {}):
				if str(k).begins_with("e"):
					keys[str(k)] = true
	var best := -1.0
	for own in _loadouts(keys.keys(), a):
		best = maxf(best, _joint_capped(base_eff, cap_lim, sk_c, pool_c, own, sid, a, e, fixed_states, reduce_skill, reduce_pool))
	return best


static func _joint_capped(base_eff: float, cap_lim: float, sk_c: Array, pool_c: Array, own: Dictionary, sid: int, a, e, fixed_states: Array, reduce_skill: float, reduce_pool: float) -> float:
	var ms := reduce_skill
	var mp := reduce_pool
	var dims_s := {}
	var dims_p := {}
	for pair in [[sk_c, true], [pool_c, false]]:
		var is_s: bool = pair[1]
		for c in pair[0]:
			var need = c.get("need", null)
			if need is String and need.begins_with("e") and not _has_eq(own, need):
				continue
			var iff := str(c.get("if", ""))
			if not fixed_states.is_empty() and iff in _STATE_IFS and _hits_states(c, fixed_states) and a != null and e != null:
				XTianqiSkills._cur_skill = sid
				var mv := XTianqiSkills._cond(c, a, e)
				if is_s:
					ms *= mv
				else:
					mp *= mv
				continue
			if _DIM_OF.has(iff):
				var dk: String = _DIM_OF[iff]
				var bucket: Dictionary = dims_s if is_s else dims_p
				if not bucket.has(dk):
					bucket[dk] = []
				bucket[dk].append(c)
				continue
			var mx := _cond_max_own(c, own)
			if is_s:
				ms *= mx
			else:
				mp *= mx
	var shared := []
	for dk in dims_s:
		if dims_p.has(dk):
			shared.append(dk)
		else:
			ms *= _dim_best(dk, dims_s[dk], own)
	for dk in dims_p:
		if not dims_s.has(dk):
			mp *= _dim_best(dk, dims_p[dk], own)
	if shared.is_empty():
		return minf(base_eff * ms, cap_lim) * mp
	return _shared_dim_best(shared, 0, base_eff, cap_lim, ms, mp, dims_s, dims_p, own)


static func _shared_dim_best(shared: Array, idx: int, base_eff: float, cap_lim: float, ms: float, mp: float, dims_s: Dictionary, dims_p: Dictionary, own: Dictionary) -> float:
	if idx >= shared.size():
		return minf(base_eff * ms, cap_lim) * mp
	var dk: String = shared[idx]
	var vals := []
	if dk == "g":
		vals = [-1.0, 1.0]
	else:
		for i in 101:
			vals.append(i / 100.0)
		for c in dims_s[dk] + dims_p[dk]:
			if c.has("rate") or c.has("rate_with") or c.has("rate_add_with"):
				var r := _rate_own(c, own)
				vals.append(r)
				vals.append(maxf(0.0, r - 0.000001))
	var best := -1.0
	for v in vals:
		var ps := 1.0
		for c in dims_s[dk]:
			ps *= _dim_val(c, float(v), own)
		var pp := 1.0
		for c in dims_p[dk]:
			pp *= _dim_val(c, float(v), own)
		best = maxf(best, _shared_dim_best(shared, idx + 1, base_eff, cap_lim, ms * ps, mp * pp, dims_s, dims_p, own))
	return best


const _EQUIP_KEYS := ["cap_with", "per_with", "scale_with", "rate_with", "rate_add_with"]  # offset_with 只挪起点、条件照样封到 cap，不影响上限
const _DIM_OF := {"self_hp_lost": "h", "self_hp_below": "h", "self_hp_above": "h",
	"self_mp_lost": "m", "self_mp_rate": "m", "self_mp_frac": "m",
	"target_hp_lost": "t", "target_hp_below": "t", "target_hp_above": "t", "target_hp_rate": "t", "target_full_hp": "t",
	"agi_below_target": "g", "agi_above_target": "g"}
const _STATE_IFS := ["target_state", "target_state_any", "target_stack", "target_states_in"]


## 条件全中的条件部分倍率（见 eff_full）
static func cond_full_mult(actor_id: int, sid: int, a = null, e = null, fixed_states: Array = []) -> float:
	var conds := conds_of(actor_id, sid)
	var keys := {}
	for c in conds:
		var need = c.get("need", null)
		if need is String and need.begins_with("e"):
			keys[need] = true
		for f in _EQUIP_KEYS:
			for k in c.get(f, {}):
				if str(k).begins_with("e"):
					keys[str(k)] = true
	var best := -1.0
	for own in _loadouts(keys.keys(), a):
		best = maxf(best, _joint(conds, own, sid, a, e, fixed_states))
	return best


## 专属物 "e底号" 占哪一栏（装备类型号）：防具表里是法宝（13）就是法宝；否则武器表有像样武器（武器类＞0）是武器栏；否则照防具表
## （底号在武器、防具两表撞号时：13 大罗剑胎、49 般若、77 逐暗者、124 一拳、136 纯阳破军按卡面注释都是法宝）
static func equip_etype(key: String) -> int:
	var base := int(key.substr(1))
	var arm := XDB.rec("Armors", base)
	if not arm.is_empty() and int(arm.get("etypeId", 0)) == 13:
		return 13
	var wp := XDB.rec("Weapons", base)
	if not wp.is_empty() and int(wp.get("wtypeId", 0)) > 0 and str(wp.get("name", "")) != "":
		return 1
	return int(arm.get("etypeId", 1)) if not arm.is_empty() else 1


## 合法配装：每栏最多装栏数那么多件（a 给了按 equip_slots 数；没给按每类 1 栏），返回 [{key: true}…]
static func _loadouts(keys: Array, a = null) -> Array:
	var groups := {}
	for k in keys:
		var et := equip_etype(str(k))
		if not groups.has(et):
			groups[et] = []
		groups[et].append(k)
	var slots := {}
	if a is XActor:
		for et in a.equip_slots():
			slots[int(et)] = int(slots.get(int(et), 0)) + 1
	var out := [{}]
	for et in groups:
		var n := int(slots.get(et, 1)) if a is XActor else 1
		var picks := _subsets(groups[et], n)
		if a is XActor and n >= 2:
			picks = picks.filter(func(p): return _legal_pick(a, int(et), p))  # T558 R4 热修（小o R4 复核 P1）：双持栏照实机换装规则判专武互斥
		var nxt := []
		for o in out:
			for p in picks:
				var m: Dictionary = o.duplicate()
				for k in p:
					m[k] = true
				nxt.append(m)
		out = nxt
	return out


## 一栏多格（双持武器栏）时，这几件能不能同时穿：照实机换装 XEquipment.change 的双持专武判定（dual_blocked：另一武器栏已有专武就不让换，
## 白晶晶等 DUAL_EXCLUSIVE_EXEMPT 例外），在角色的克隆上按栏逐件放，两种换装顺序都试，有一种能全放下就算合法。
## 只判专武互斥这一条；能不能穿（fits／can_equip）不在这里拦，原来各件单穿都按能穿算，口径不变。
static func _legal_pick(a: XActor, et: int, pick: Array) -> bool:
	if pick.size() < 2:
		return true
	var idx := []
	var slots := a.equip_slots()
	for i in slots.size():
		if int(slots[i]) == et:
			idx.append(i)
	if idx.size() < pick.size():
		return false
	var rev := pick.duplicate()
	rev.reverse()
	for order in [pick, rev]:
		var b := XEquipment.clone(a)
		for i in idx:
			b.equips[i] = null
		var ok := true
		for j in order.size():
			var item := XActor.make_equip("weapon" if et == 1 else "armor", int(str(order[j]).substr(1)))
			if item.is_empty() or XEquipment.dual_blocked(b, int(idx[j]), item):
				ok = false
				break
			b.equips[int(idx[j])] = item
		if ok:
			return true
	return false


## 至多 n 个元素的全部子集（含空集）
static func _subsets(arr: Array, n: int) -> Array:
	var out := [[]]
	for x in arr:
		var add := []
		for s in out:
			if (s as Array).size() < n:
				add.append((s as Array) + [x])
		out.append_array(add)
	return out


static func _has_eq(own: Dictionary, k) -> bool:
	return own.has(str(k))


## 一个配装下的条件部分倍率：不依赖共享量的条件各取上限，共享量（h、m、t、g）上的条件按同一取值取乘积最大
static func _joint(conds: Array, own: Dictionary, sid: int, a, e, fixed_states: Array) -> float:
	var m := 1.0
	var dims := {}
	for c in conds:
		var need = c.get("need", null)
		if need is String and need.begins_with("e") and not _has_eq(own, need):
			continue  # 没装这件：不成立
		var iff := str(c.get("if", ""))
		if not fixed_states.is_empty() and iff in _STATE_IFS and _hits_states(c, fixed_states) and a != null and e != null:
			XTianqiSkills._cur_skill = sid
			m *= XTianqiSkills._cond(c, a, e)  # 收尾已消费的印记：按此刻成立与否（当下也同样算，比值约掉）
			continue
		if _DIM_OF.has(iff):
			var dk: String = _DIM_OF[iff]
			if not dims.has(dk):
				dims[dk] = []
			dims[dk].append(c)
			continue
		m *= _cond_max_own(c, own)
	for dk in dims:
		m *= _dim_best(dk, dims[dk], own)
	return m


static func _hits_states(c: Dictionary, fixed_states: Array) -> bool:
	var ids := []
	if c.has("state"):
		ids.append(int(c.state))
	for x in c.get("states", []):
		ids.append(int(x))
	return ids.any(func(x): return fixed_states.has(x))


## 单条成立到最大（同 cond_max，但 cap_with／per_with 只认这套配装里有的）
static func _cond_max_own(c: Dictionary, own: Dictionary) -> float:
	var m := 1.0
	if c.has("steps"):
		for st in c.steps:
			m = maxf(m, float(st[1]))
	elif c.has("mult"):
		m = float(c.mult)
	elif c.has("cap"):
		var cap := float(c.cap)
		for k in c.get("cap_with", {}):
			if _has_eq(own, k):
				cap = maxf(cap, float(c.cap_with[k]))
		m = 1.0 + cap
	return maxf(1.0, m)


static func _cap_own(c: Dictionary, own: Dictionary) -> float:
	var cap := float(c.get("cap", 0.0))
	for k in c.get("cap_with", {}):
		if _has_eq(own, k):
			cap = maxf(cap, float(c.cap_with[k]))
	return cap


static func _per_own(c: Dictionary, own: Dictionary) -> float:
	var per := float(c.get("per", 0.0))
	for k in c.get("per_with", {}):
		if _has_eq(own, k):
			per = maxf(per, float(c.per_with[k]))
	return per


## 共享量上一组条件的乘积，在该量的候选取值里取最大（比例量取 0～1 每 0.01 一格（取到 0 是极限，同旧 cond_max 的上限），加各条件的门槛与门槛下一点）
static func _dim_best(dk: String, conds: Array, own: Dictionary) -> float:
	var vals := []
	if dk == "g":
		vals = [-1.0, 1.0]
	else:
		for i in 101:
			vals.append(i / 100.0)
		for c in conds:
			if c.has("rate") or c.has("rate_with") or c.has("rate_add_with"):
				var r := _rate_own(c, own)
				vals.append(r)
				vals.append(maxf(0.0, r - 0.000001))
	var best := -1.0
	for v in vals:
		var p := 1.0
		for c in conds:
			p *= _dim_val(c, float(v), own)
		best = maxf(best, p)
	return best


static func _rate_own(c: Dictionary, own: Dictionary) -> float:
	var rate := float(c.get("rate", 0.0))
	for k in c.get("rate_with", {}):
		if _has_eq(own, k):
			rate = maxf(rate, float(c.rate_with[k]))
	for k in c.get("rate_add_with", {}):
		if _has_eq(own, k):
			rate += float(c.rate_add_with[k])
	return rate


## 同 XTianqiSkills._cond 对应分支，只是量取 v（h／m／t 是比例，g＜0 为敏捷低于目标）
static func _dim_val(c: Dictionary, v: float, own: Dictionary) -> float:
	var cap := _cap_own(c, own)
	var per := _per_own(c, own)
	var mult := float(c.get("mult", 1.0))
	match str(c.get("if", "")):
		"self_hp_lost", "self_mp_lost", "target_hp_lost":
			return 1.0 + clampf((1.0 - v) * per, 0.0, cap)
		"self_mp_rate", "target_hp_rate":
			return 1.0 + clampf(v * per, 0.0, cap)
		"self_mp_frac":
			return clampf(v, 0.0, float(c.get("cap", 1.0)))
		"self_hp_below", "target_hp_below":
			return mult if v < _rate_own(c, own) else 1.0
		"self_hp_above", "target_hp_above":
			return mult if v >= float(c.get("rate", 1.0)) else 1.0
		"target_full_hp":
			return mult if v >= 1.0 else 1.0
		"agi_below_target":
			return mult if v < 0.0 else 1.0
		"agi_above_target":
			return mult if v > 0.0 else 1.0
	return 1.0


func _state(id: int) -> XState:
	var s := XState.new_game(XTianqi.legacy_of("zhengdao"), id, [])
	s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": "zhengdao", "lineup": [id]}
	s.random_master = XRandomStream.hex64(20261117 + id + seed_off)
	seed(20261117 + id + seed_off)
	s.set_variable(20, 36)
	s.actor_max_level = level
	XTianqiSkills.MASTERY = true  # 翻开关后熟练度和总开关一起开（稿第七节第 2 条）；开局流程会把它拨回默认值，这里再置一次
	XState.current = s  # 熟练度上限（XTianqiSkills.mastery_on）、装备读表都看当前存档
	if not s.party.has(id):
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
	for i in 5:
		s.set_battle_slot(i, id if i == 0 else 0)
	var a := s.actor(id)
	a.change_level_mv(level)
	if not no_advance:
		_advance_max(s, a)
	NEED.learn(s, a, 36)
	_dress(a)
	_growth(s, a)
	if brand_pct > 0.0:  # T220：刻印、立到逆命（节点 100%），烙印照 --brand 写；mult 只读烙印值
		XZhenqi.data(a)  # 先建全键（daofa 等），不然只写三个键的字典让 has_daofa 读空
		a.zhenqi["brand_carved"] = 1
		a.zhenqi["brand_realm"] = XTianqiBrand.last_realm()
		a.zhenqi["brand"] = roundi(brand_pct * XTianqiBrand.scale())
	if relic != "":
		a.keep_unequippable = true
		var rit := XTianqiRewards.make_item("relic", relic, 0, false)
		a.equips.append(rit)
	var fid := _own_fabao(id)
	if fid == 0:
		var mw := main_weights(a)
		fid = GENERAL_ATK if float(mw.get("atk", 0.0)) >= float(mw.get("mat", 0.0)) else GENERAL_MAT
	var item := XGear.template("armor", fid)
	item.level = float(mini(fabao_level, int(XMagicWeapon.max_level(item))))
	var slot := a.equip_slots().find(int(item.etypeId))
	if slot >= 0 and not no_fabao:
		a.equips[slot] = item
		NEED.wear(s, a)
	if not bare:
		_qiyin(a)
		_trumpet(a)  # 号卷先学：号卷和权能书共用 XPowerBooks 的上限，秘籍先学满会把号卷挤掉
		_secrets(a)
	for sid in (a.skill_ids if not no_mastery else []):
		XSkillMastery.set_level(a, int(sid), XSkillMastery.max_level(int(sid)))
	if debug:
		print("K_DEBUG mastery_on=%s M=%s on=%s active=%s max=%d" % [XTianqiSkills.mastery_on(), XTianqiSkills.MASTERY, XTianqiSkills.on(), XTianqi.active(s), XSkillMastery.max_level(5703)])
	if debug:
		for q in a.equips.size():
			var it = a.equips[q]
			if it is Dictionary and not it.is_empty():
				print("K_DEBUG equip %d %s %s lv=%s q=%s eff=%s" % [q, it.get("id"), it.get("name"), it.get("level", ""), it.get("meta", {}).get("quality", ""), XTianqiGear.effective_params(it) if XTianqiGear.applies(it) else it.get("params")])
		a.param_mark_dirty()
		print("K_DEBUG layers native=%s rate=%s buff=%s plus=%s before_alien=%s gear_in=%s" % [a.param_native(4), a.param_rate(4), a.param_buff_rate(4), a.param_plus(4), a.param_before_alien(4), XActorModules.param(a, 4, XPercentPills.param(a, 4, a.param_native(4)))])
		for o in a.trait_objects():
			for t in (o.get("traits", []) if o is Dictionary else []):
				if int(t.get("code", 0)) == 21 and int(t.get("dataId", -1)) == 4 and float(t.get("value", 1.0)) != 1.0:
					print("K_DEBUG mat-rate %s %s %s" % [o.get("id"), o.get("name"), t.value])
		print("K_DEBUG params %s base=%s" % [[a.param(0), a.param(2), a.param(4)], [a.param_base(2) if a.has_method("param_base") else "", a.param_base(4) if a.has_method("param_base") else ""]])
	if per_skill:
		print("K_ADV %d rank=%d skills=%s" % [id, XAdvance.rank(s, id), a.skill_ids])
	mastery_seen = maxi(mastery_seen, XSkillMastery.max_level(int(a.skill_ids[0])) if not a.skill_ids.is_empty() else 0)
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	XState.current = s
	RF.enter(s, 36)
	if not (bare or no_fabao or no_advance):
		NEED.finish(s, 36)
	return s


## T163：进阶拉满（「养满」包括进阶：进阶会学招、开形态——饿狼形态、渡鸦、甚尔、谷雨等都挂在进阶后面；T082 v1～v7 都没进阶）。
## 钱、物品、饿狼累计突破和神之触媒都给够，走游戏自己的 XAdvance.advance（含各模块的进阶包装）
static func _advance_max(s: XState, a: XActor) -> void:
	s.gain_gold(999999999)
	if XGarou.own(a):
		s.gain_item(XGarou.CATALYST, 1)
	for _n in 12:
		if XGarou.own(a):
			s.garou["breakthroughs"] = 999  # 每次进阶后 XGarou.sync 会把累计突破夹到当前门槛，下一阶要重新给够（不然停在 2 阶）
		var r = XAdvance.row(s, int(a.actor_id))
		if r != null:
			for p in r.items:
				s.gain_item(int(p[0]), int(p[1]))
		if not XAdvance.advance(s, a):
			break
	a.refresh_passive()


static var _own := {}
static func _own_fabao(actor_id: int) -> int:
	if _own.is_empty():
		for r in XDB.table("Armors"):
			if r is Dictionary and r.get("meta", {}).has("Magic Weapon") and r.meta.has("req_actors"):
				for x in str(r.meta.req_actors).split(","):
					if str(x).strip_edges().is_valid_int() and not _own.has(int(str(x).strip_edges())):
						_own[int(str(x).strip_edges())] = int(r.id)
		_own[-1] = 0
	return int(_own.get(actor_id, 0))


## 每栏挑原版主属性最高的一件（不限品质、不要专属、不要法宝），改成 80 级神话
static var _pool := {}
const PKEYS := ["mhp", "mmp", "atk", "def", "mat", "mdf", "agi", "luk"]
## 本人条件全中后最大那一招的属性权重（折到标准角色前的原始权重）：挑装备、法宝按它（v4 按物攻魔攻谁高，主招吃魔攻的 108 挑错）
static func main_weights(a: XActor) -> Dictionary:
	var best := -1.0
	var w := {}
	for sid in a.skill_ids:
		var sp := XTianqiSkills.spec(int(sid))
		if not sp.has("damage") or sp.has("heal"):
			continue
		var v := eff_full(int(a.actor_id), int(sid), a)
		if v > best:
			best = v
			w = sp.damage.get("stats", {})
	return w if not w.is_empty() else ({"atk": 1.0} if a.param(2) >= a.param(4) else {"mat": 1.0})


static func _wscore(p: Array, w: Dictionary) -> float:
	var v := float(p[0]) / 1000.0
	for k in w:
		var i := PKEYS.find(str(k))
		if i >= 0:
			v += float(w[k]) * float(p[i])
	return v


static func _dress(a: XActor) -> void:
	var slots := a.equip_slots()
	var w := main_weights(a)
	for i in slots.size():
		var et := int(slots[i])
		if et == 13 or not XTianqiGear.open_type(et):
			continue
		if not _pool.has(et):
			var list := []
			for rec in XDB.table("Weapons" if et == 1 else "Armors"):
				if not rec is Dictionary or str(rec.get("name", "")) == "" or (et != 1 and int(rec.get("etypeId", 0)) != et):
					continue
				var m: Dictionary = rec.get("meta", {})
				if m.has("Magic Weapon") or m.has("req_actors") or not str(m.get("quality", "")).strip_edges().is_valid_int():
					continue
				list.append(rec)
			_pool[et] = list
		var best := {}
		var best_score := -1.0
		for rec in _pool[et]:
			var item := XGear.template("weapon" if et == 1 else "armor", int(rec.id))
			item.meta = (item.get("meta", {}) as Dictionary).duplicate()
			item.meta["req_level"] = str(gear_level)
			item.meta["quality"] = MYTH_QUALITY
			if not a.can_equip(item) or not XTianqiGear.applies(item):
				continue
			var p := XTianqiGear.effective_params(item)
			var score := _wscore(p, w)
			if score > best_score:
				best_score = score
				best = item
		if not best.is_empty():
			best["instanceId"] = "k_%d_%d" % [int(a.actor_id), i]
			a.equips[i] = best


func _measure(id: int, tier: String) -> Dictionary:
	var s := _state(id)
	var a := s.actor(id)
	return _measure_in(s, a, tier, true)


## T258：--set-flat 改表里每层平加（内存里改、不写盘）
func _apply_set_flat() -> void:
	for it in set_flat:
		var key := ""
		for k in XTianqiGrowth.data().get("actors", {}):
			if int(XTianqiGrowth.data().actors[k].get("actor", 0)) == int(it[0]):
				key = str(k)
		if key != "":
			XTianqiGrowth.data().actors[key].flat[str(it[1])] = int(it[2])
			print("K_SETFLAT %s %s=%d" % [key, str(it[1]), int(it[2])])


## T258：把某人的计数调到「刚好 L 层」。渡鸦灵魂＝base＋累计份×一份；奈叶适应次数同理（基础段的 +10／+30 已在 _growth 里走满）；流萤胜场同理
func _set_layers(s: XState, a, n: int) -> void:
	var G := XTianqiGrowth
	var id := int(a.actor_id)
	for key in [G.RAVEN, G.NANOHA, G.LIUYING]:
		var r := G.actor_row(key)
		if int(r.get("actor", 0)) != id:
			continue
		var count := float(r.get("base", 0)) + G.cumulative(n) * float(r.get("share", 0))
		match key:
			G.RAVEN:
				s.raven["soul"] = count
			G.NANOHA:
				var book: Dictionary = s.flags.get(G.NANOHA_FLAG, {})
				book[str(id)] = count
				s.flags[G.NANOHA_FLAG] = book
			G.LIUYING:
				a.state_data[G.LIUYING_WINS] = count
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()


## T258：定装量法。先 0 层按老办法挑整套（词条贪心），之后 --layers 里每层原样套回再量；--reconfig 的层数最后放开重挑再量一次
func _measure_layers(id: int, tier: String) -> void:
	var s := _state(id)
	var a := s.actor(id)
	var G := XTianqiGrowth
	var order := layer_list.duplicate()
	order.sort()
	var first := true
	for n in order:
		_set_layers(s, a, int(n))
		var row := _measure_in(s, a, tier, first)
		first = false
		_emit_layer(a, int(n), "fixed", row)
	for n in reconfig_list:
		# 重配上界＝玩家照新属性重新配装：新开一份状态（同样的 0 层底子装备）、先把层数给到 n、再整套重挑词条（K 的老办法）
		var s2 := _state(id)
		var a2 := s2.actor(id)
		_set_layers(s2, a2, int(n))
		var row2 := _measure_in(s2, a2, tier, true)
		a = a2
		_emit_layer(a, int(n), "reconfig", row2)


func _emit_layer(a, n: int, mode: String, row: Dictionary) -> void:
	if row.is_empty():
		print("K_LAYER_SKIP %d %d %s" % [int(a.actor_id), n, mode])
		return
	var bm := maxf(1e-9, float(row.get("brand_mult", 1.0)))
	var out := {"actor": int(a.actor_id), "layers": n, "mode": mode, "skill": row.skill, "peak": int(row.peak), "brand_mult": bm,
		"no_brand": roundi(float(row.peak) / bm), "mat": roundi(float(row.mat)), "mhp": roundi(float(row.mhp)), "mmp": roundi(float(a.mmp)),
		"pl": XTianqiGrowth.layers_of(_key_of(a), a)}
	report.rows.append(out)
	print("K_LAYER %s" % JSON.stringify(out))


static func _key_of(a) -> String:
	for k in XTianqiGrowth.data().get("actors", {}):
		if int(XTianqiGrowth.data().actors[k].get("actor", 0)) == int(a.actor_id):
			return str(k)
	return ""


func _measure_in(s: XState, a, tier: String, greedy: bool) -> Dictionary:
	var id := int(a.actor_id)
	var cap := XTianqiBase.single_hit_cap(a)
	var logic := XBattleLogic.new()
	RF.open_dummy(logic, _troop(s), s, XBattleRandom.create(str(s.random_master)))
	for st in hold_states:
		a.add_state(int(st))
	if nanoha_new:
		XNanoha.turn_begin(logic)
	var foes: Array = logic.alive(logic.enemies)
	if foes.is_empty():
		return {}
	if relic != "":
		for m in logic.actors:  # 开战时 XTianqiRewards.setup 把资历记成 0 层，这里直接叠满
			if m is XActor and m.has_meta(XTianqiRewards.META):
				m.get_meta(XTianqiRewards.META).stacks = relic_stacks
				m.param_mark_dirty()
	var e = foes[0]
	e.add_param(0, 1.0e9)
	e.param_mark_dirty()
	if XTianqiElements.enemy_profile(e, logic, s).get("source", "") != "":
		push_error("K 木桩 %d 不是元素中性（%s）" % [int(e.enemy_id), XTianqiElements.enemy_profile(e, logic, s)])
	if XGuyu.own(a):
		var g := _measure_guyu(s, a, logic, e)
		logic.end_battle(0)
		return g
	var sids := _scan_ids(a)
	var best := _scan(a, e, logic, sids, cap)
	if not bare and not best.is_empty() and greedy:
		best["affixes"] = _affix_greedy(a, e, logic, int(best.skill))  # 词条按「这一下最大」挑、掷满（极、四阶），挑完全部技能重量一遍
		var again := _scan(a, e, logic, sids, cap)
		if not again.is_empty():
			again["affixes"] = best.affixes
			best = again
		best["build"] = _build_desc(a)
	logic.end_battle(0)
	# D195（Kyo 11-18）：口径＝一次施放的总伤害（每段先封单段上限再相加）。上面量的峰值单段已是「条件全中、封到上限」；
	# 每招另开一场新战斗整次施放（不让前一招的施放留下的状态、蓄力串到后一招），量「各段合计÷最大一段」（每段在结算里已各自封顶），乘到峰值上。--single 回到旧口径
	if not single and not best.is_empty():
		var affixes = best.get("affixes")
		var build = best.get("build")
		best = {}
		for sid in _rows:
			var row: Dictionary = _rows[sid]
			var cr := _cast_ratio(s, a, XDB.rec("Skills", int(sid)))
			row["segs"] = cr
			if old_cast:
				row["peak"] = roundf(float(row.peak_single) * float(cr.ratio))
			else:
				# T558（T569 ①②，Kyo D292 补）：整次施放各段直接相加（落地招自己的段、按 execute 结算），再乘「条件全中÷当下条件×浮动掷满」
				# （＝这一招峰值单段÷同一下实际 apply 出来的数）。旧口径「apply 单下×段数比」在落地招≠被量的招（4759→4760）、
				# 模块把一下拆段（屠苏 10315）、随机变身（4752→4753）时拼错；--old-cast 回旧口径对照
				var fac := float(row.peak_single) / maxf(1.0, float(row.dealt))
				row["cast_fac"] = snappedf(fac, 0.0001)
				row["peak"] = roundf(float(cr.total) * fac)
				if not (cr.landing as Array).is_empty() and (cr.landing as Array) != [int(sid)]:
					print("K_WARN %d %d landing=%s（落地招不是被量的招；按整次施放合计算，条件倍率仍按被量的招）" % [id, int(sid), cr.landing])
			if per_skill:
				print("K_CAST %d %d single=%d ratio=%s total=%d landing=%s" % [id, int(sid), row.peak_single, cr.ratio, row.peak, cr.get("landing", [])])
			if best.is_empty() or float(row.peak) > float(best.peak):
				best = row
		if affixes != null:
			best["affixes"] = affixes
		if build != null:
			best["build"] = build
	if XGarou.own(a) and not best.is_empty():
		best["form"] = XGarou.FORM_NAMES[XGarou.stage(a)]  # T209：饿狼按星空形态量（进阶满＝形态 6）
	if not best.is_empty():
		best["brand_mult"] = XTianqiBrand.mult(a, s)  # T220：K 那一项按角色取的烙印乘数（100%＝1.5）
	return best


## T209（Kyo 11-18「谷雨走A」）：175 谷雨的伤害是多回合叠生命储备再爆发——峰值＝储备叠满后花期里「终结」那一下（同别人「条件全中的一次施放」）。
## 单人木桩：开战（百谷生 60 级自带 30%）后每回合给自己治疗一次（治疗量全记储备，生未央不在花期再 +20%），数到储备到上限要几回合；
## 然后开花期、终结（威力＝全部储备×1.0，减木桩魔防一半；不会心）。词条按终结那一下贪心挑。报告记 rounds（治疗回合数，另加开花期、终结各 1 回合）、cap、reserve。
func _measure_guyu(s: XState, a, logic, e) -> Dictionary:
	if XGuyu.reserve(a) <= 0.0:
		XGuyu.tq_battle_start(a)  # 开战没走 XTianqiModules.battle_start 时补（百谷生 60 级自带 30%）
	var cap := XGuyu.cap(a)
	var r0 := XGuyu.reserve(a)
	var heal := XDB.rec("Skills", int(XGuyu.SKILL.heal))
	var heals := 0
	while XGuyu.reserve(a) < cap and heals < 60:
		heals += 1
		XGuyu.start_turn(heals)
		a.mp = a.mmp
		var r_before := XGuyu.reserve(a)
		var mhp_before: float = a.mhp
		var calc := XDamage.calculate(heal, a, a, {})
		print("K_GUYU_HEAL_CALC value %s breakdown %s confirm %s finish %s" % [str(calc.get("value")), str(calc.get("breakdown")),
			str(XDamage.apply_state_effects(calc.value, heal, a, a, [], "confirm", false, false, {})), str(XDamage.finish(calc, heal, a, a, false))])
		if heals == 1:  # 逐个状态看确认阶段把治疗乘了多少
			print("K_GUYU_PHASE4 on %s skip %s current_is_s %s" % [str(XTianqiBase.on()), str(XTianqiBase.heal_skip_types()), str(XState.current == s)])
			var rows: Array = a.effect_states("confirm", false)
			rows = XTianqiNoDiffPassive.confirm_rows(a, rows)
			rows = XTianqiLedger.suit_confirm_rows(a, rows)
			rows = XTianqiLedger.live_confirm_rows(a, rows)
			var v := float(calc.value)
			for st in rows:
				var nv := XStateEffects.run_one("confirm", a, st, {"attacker": a, "defender": a, "item": heal, "untranslated": [], "execute": false, "critical": false, "value": v})
				if nv != v:
					print("K_GUYU_CONFIRM_STATE %s %s %d→%d" % [str(st.get("id")), str(st.get("name")), v, nv])
				v = nv
		var heal_logs: Array = logic.execute(a, heal, a, true)
		var healed := 0.0
		for l in heal_logs:
			if l is Dictionary and l.get("target") == a:
				healed += -float(l.get("hp", 0.0))
				print("K_GUYU_HEAL_LOG hp %d type %s elements %s bonus %s" % [-float(l.get("hp", 0.0)), str(l.get("type", "")), str(XDamage.original_elements(heal, a)),
					str(XDamage.original_elements(heal, a).map(func(x): return XDamage.element_bonus(a, int(x))))])
		# T209 第 4 条（核实叠满回合数）：每次治疗记下储备、最大生命（含储备）、治疗比例、这次的回血量
		print("K_GUYU_HEAL %d reserve %d→%d mhp %d base %d heal_ratio %.3f healed %d cap %d rec %.3f" % [heals, r_before, XGuyu.reserve(a), mhp_before, XGuyu.base_mhp(a), XGuyu.heal_ratio(a), healed, cap, a.rec])
		XGuyu.end_round()
	var reserve := XGuyu.reserve(a)
	var fin := XDB.rec("Skills", int(XGuyu.SKILL.finish))
	var opn := XDB.rec("Skills", int(XGuyu.SKILL.open))
	if not bare:
		XGuyu._finish_power = reserve  # 贪心挑词条只算结算（calculating，不减魔防），先把威力摆上
		var affixes := _affix_greedy(a, e, logic, int(fin.id))
		XGuyu._finish_power = 0.0
		report["guyu_affixes"] = affixes
	var segs := []
	XGuyu.start_turn(heals + 1)
	a.mp = a.mmp
	_pin_def(e)
	e.hp = e.mhp
	logic.execute(a, opn, e, true)
	XGuyu.end_round()
	XGuyu.start_turn(heals + 2)
	XGuyu.reserves[a.actor_id] = reserve  # 开花期那回合的绽放付掉的补回来（峰值按叠满算）
	a.mp = a.mmp
	_pin_def(e)
	e.hp = e.mhp
	XStateEffects.force_critical = true
	var logs: Array = logic.execute(a, fin, e, true)
	XStateEffects.force_critical = false
	_collect_hits(logs, e, segs)
	var dealt := 0.0
	for v in segs:
		dealt += float(v)
	if dealt <= 0.0:
		return {}
	return {"actor": int(a.actor_id), "skill": int(fin.id), "peak": roundf(dealt), "peak_single": roundf(dealt), "dealt": dealt, "segs": {"n": segs.size(), "ratio": 1.0, "segs": segs},
		"guyu": {"heal_rounds": heals, "rounds_total": heals + 2, "cap": cap, "cap_rate": XGuyu.tq_cap_rate(a), "reserve_start": r0, "reserve": reserve, "relic": XGuyu.has_relic(a), "base_mhp": XGuyu.base_mhp(a)},
		"atk": a.param(2), "mat": a.param(4), "mhp": a.mhp, "build": _build_desc(a)}


## 要量的技能：自己学会的；176 屠苏另加武装技能（持武者施放，XTusu.apply_subject 让整次结算以屠苏为出手者、按屠苏的属性，
## 卡面写「屠苏属性」——是屠苏的输出，单人木桩上没有持武者，直接让屠苏打，T163）
static func _scan_ids(a) -> Array:
	var ids: Array = a.skill_ids.duplicate()
	if add_rework:
		for k in XTianqiSkills.data().get("skills", {}):
			var rec: Dictionary = XTianqiSkills.data().skills[k]
			if int(rec.get("actor", -1)) == int(a.actor_id) and rec.has("damage") and not ids.has(int(k)):
				ids.append(int(k))
	if XTusu.is_tusu(a):
		for w in XTusu.ARM_OF:
			for k in XTusu.ARM_OF[w]:
				var sid := XTusu.skill_id(str(k))
				if sid > 0 and not ids.has(sid):
					ids.append(sid)
	return ids


## 172 宿傩终式：主技能（解／捌／伏魔御厨子）打看破三层的目标时转空间斩 9.0／次元斩 10.8（XSukuna.tq_ops 乘在 finalMultiplier 上，
## 不经过 formula 的单段上限）。木桩挂满三层、按游戏的 _new_cast 建施放帧；返回终式对卡面系数的倍数（没转 1.0）
static func _sukuna_terminal(logic, a, e, sid: int) -> float:
	XSukuna.cast = {}
	if not XSukuna.own(a) or not XSukuna.PRIMARY.has(sid):
		return 1.0
	XSukuna._layers(logic, e, 3)
	XSukuna.cast = XSukuna._new_cast(a, sid, e)
	var t := int(XSukuna.cast.get("terminal", 0))
	if t == 0:
		XSukuna.cast = {}
		return 1.0
	# T204（D208）：终式按段打时单打取最大那段（term_seg 指过去，tq_ops 按它取倍率）；合计在 _cast_ratio 的整次施放里收
	var h := XSukuna.tq_terminal_hits(t)
	XSukuna.term_seg = h.find(h.max())
	return float(h.max()) / maxf(0.01, float(XTianqiSkills.spec(sid).get("damage", {}).get("coef", 1.0)))


## 一组技能各打 hits 次，取峰值最大的那一行（每招的那一行另记在 _rows，D195 换算整次施放用）
var _rows := {}
func _scan(a, e, logic, sids: Array, cap: float) -> Dictionary:
	var id := int(a.actor_id)
	var best := {}
	_rows = {}
	for sid in sids:
		var sp := XTianqiSkills.spec(int(sid))
		var gojo_pairs := sp.has("gojo_pairs")  # T209：五条悟茈卡上没 damage、按苍赫印对数取 gojo_pairs（XGojo.formula），木桩前印满 3 对（_prime）
		if (not sp.has("damage") and not gojo_pairs) or sp.has("heal"):
			continue
		var sk := XDB.rec("Skills", int(sid))
		if sk.is_empty() or not XSmartAI.for_opponent(sk):
			if per_skill:
				print("K_SKILL %d %d skip=not_for_opponent" % [id, int(sid)])
			continue
		var vmax := 1.0
		if exact and sk.get("damage") is Dictionary:
			# T258：浮动是三角分布（±variance%），「取 20 次里最大」的数噪声约 ±3%，比 ±0.7% 的标定容差还大；
			# exact＝浮动关成 0、最后乘 (1＋variance%)（浮动掷满的上限），同一份状态每次量都一样
			sk = sk.duplicate(true)
			vmax = 1.0 + float(int(sk.damage.get("variance", 0))) / 100.0 * emax(EXACT_N)
			sk.damage["variance"] = 0
		var d: Dictionary = sp.get("damage", {})
		# D195：「一直生效」的减成条件（如 3922 三连击时每段 ×1/3、4848 每段 ×0.6）是拿段数换的，按总伤算时要算进去，
		# 不然「峰值单段（不含减成）× 段数」会多算 3 倍（T175 v12：9、10、19）。--single 照旧口径不算
		var cap_sk := XTianqiBase.single_hit_cap(a, int(sid)) if cap > 0.0 else 0.0
		var ar := [1.0, 1.0] if (single or gojo_pairs) else _always_reduce_pair(a, e, d, id, int(sid))
		var full := (minf(float((sp.gojo_pairs as Array).max()), cap_sk * XTianqiSkills.cap_hits(d, sk)) if cap_sk > 0.0 else float((sp.gojo_pairs as Array).max())) if gojo_pairs else eff_full_capped(id, int(sid), cap_sk * XTianqiSkills.cap_hits(d, sk) if cap_sk > 0.0 else 0.0, a, e, [], float(ar[0]), float(ar[1]))  # T192：cap_hits 按每段封；T502 R2：传 sk 按实际段数封；T641：伤池不进单段封顶
		var w := XTianqiSkills.hit_weight(d)
		var sk_best := {}
		for n in hits:
			_pin_def(e)
			e.hp = e.mhp * _target_hp_rate(a, sk)  # 二号血海（<33%）／斩杀条件（target_hp_below，T411 剑九压到 30% 以下）
			a.hp = a.mhp
			a.mp = a.mmp
			a.tp = a.max_tp()
			_prime(logic, a, e, sk)
			var term := _sukuna_terminal(logic, a, e, int(sid))
			XStateEffects.force_critical = true
			var v0 := absf(XGojo.formula(a, e, sk) if gojo_pairs else XTianqiSkills.formula(a, e, sk))
			if debug and n == 0:
				print("K_DEBUG foe def=%s mdf=%s pdr=%s mdr=%s el=%s" % [e.def, e.mdf, e.pdr, e.mdr, [e.element_rate(1), e.element_rate(2), e.element_rate(3), e.element_rate(4)]])
				print("K_DEBUG qiyin fx=%s ops=%s act_w=%s" % [XTianqiQiyinEffects.effects(logic, a).keys(), XTianqiQiyinEffects.damage_ops(sk, a, e), XTianqiQiyinEffects._store(logic).act.get("weight")])
				var calc: Dictionary = logic._calculate_damage(a, sk, e, true)
				print("K_DEBUG %d %s" % [int(sid), JSON.stringify({"value": calc.get("value"), "row": calc.get("breakdown", {}).get("row", {})})])
				var bs: Dictionary = a.passive_cache().get("bySource", {})
				for o in a.stat_equips() + a.skills() + a.states():
					var sc := XActor._note_scans(str(o.get("note", "")))
					if not (sc[4] as Array).is_empty() or not (sc[5] as Array).is_empty():
						print("K_DEBUG obj %s %s fin=%s crit=%s bucket=%s new=%s" % [o.get("id"), o.get("name"), sc[4], sc[5], XTianqiLedger.bucket_of(o, a), o.get("_tianqi_new")])
				print("K_DEBUG elem amp=%s elup=%s by=%s / %s" % [a.passive_cache().get("elementAmplify"), a.passive_cache().get("passiveELUP"), bs.get("elementAmplify"), bs.get("passiveELUP")])
				print("K_DEBUG passive crit=%s fin=%s bySource crit=%s fin=%s" % [a.passive_cache().get("critHarmRi"), a.passive_cache().get("globalHarmRi"), bs.get("critHarmRi"), bs.get("globalHarmRi")])
				for t in calc.get("moduleTrace", []):
					var ops := (t.get("ops", []) as Array).filter(func(o): return o is Dictionary and str(o.get("field", "")) in ["criticalAdd", "finalAdd", "normalAdd", "finalMultiplier", "skillMultiplier", "elementAdd", "elementMultiplier"])
					if not ops.is_empty():
						print("K_DEBUG trace %s %s" % [t.get("module", t.get("id", "?")), JSON.stringify(ops)])
			var r: Dictionary = logic.apply(a, sk, e)
			var dealt := float(r.get("shown", {}).get("hp", r.get("hp", 0.0))) + float(r.get("hit_extra", 0.0))  # 跳出来的那一个数＋T411 命中追加伤害（hit_extra，不影响奈叶／空间空蚀）
			XStateEffects.force_critical = false
			XSukuna.cast = {}
			XSukuna.term_seg = 0
			if term != 1.0 and cap_sk > 0.0:
				# 终式倍数乘在单段上限后面：按「技能条件全中×终式」再封一次上限折回（T641：不含伤池）
				var ef := eff_full_skill(id, int(sid), a)
				dealt *= minf(ef * term, cap_sk * XTianqiSkills.cap_hits(d, sk)) / (minf(ef, cap_sk * XTianqiSkills.cap_hits(d, sk)) * term)
			if v0 <= 0.0 or dealt <= 0.0:
				if per_skill and n == 0:
					print("K_SKILL %d %d skip=zero v0=%s dealt=%s" % [id, int(sid), v0, dealt])
				continue
			# v_full：同一个基数（Σ属性×权重 × 等级缩放）乘「条件全中、封到上限」的系数 full÷w
			var base_lv := v0 / maxf(1e-9, _coef_now(a, e, d, int(sid)))
			var v_full := v0 if gojo_pairs else base_lv * full / maxf(1e-9, w)  # 茈：印已按满 3 对摆好，量到的就是条件全中
			var peak := dealt * vmax * v_full / v0
			if per_skill:
				print("K_HIT %d %d n=%d dealt=%d v0=%d v_full=%d peak=%d" % [id, int(sid), n, dealt, v0, v_full, peak])
			if per_skill and n == hits - 1:
				print("K_SKILL %d %d peak=%d dealt=%d eff=%s" % [id, int(sid), roundf(peak), dealt, eff_full(id, int(sid), a)])
			if sk_best.is_empty() or peak > float(sk_best.peak):
				sk_best = {"actor": id, "skill": int(sid), "dealt": dealt, "v0": v0, "v_full": v_full, "eff_full": eff_full(id, int(sid), a),
					"cap": cap, "peak": roundf(peak), "terminal": term, "formula": str(sk.get("damage", {}).get("formula", "")).left(60), "repeats": int(sk.get("repeats", 1)), "atk": a.param(2), "mat": a.param(4), "mhp": a.mhp}
		if sk_best.is_empty():
			continue
		sk_best["peak_single"] = sk_best.peak
		_rows[int(sid)] = sk_best
		if best.is_empty() or float(sk_best.peak) > float(best.peak):
			best = sk_best
	return best


## D195：整次施放（logic.execute，强制暴击、木桩回满），收这一次打在木桩上的每一段（type hit、target＝木桩、shown.hp＞0），
## 段数比＝合计÷最大一段；跑 CAST_RUNS 遍取中位（随机加段的角色不取最大）。打不到木桩（全随机目标打到别人）按 1
func _cast_ratio(s: XState, a, sk: Dictionary) -> Dictionary:
	if exact and sk.get("damage") is Dictionary:  # T258：段数比也去掉浮动（带浮动时每段掷的点数让比值随层数乱跳 ±3%）
		sk = sk.duplicate(true)
		sk.damage["variance"] = 0
	var runs := []
	for n in CAST_RUNS:
		var logic := XBattleLogic.new()
		RF.open_dummy(logic, _troop(s), s, XBattleRandom.create(str(s.random_master) + str(n)))
		for st in hold_states:
			a.add_state(int(st))
		if nanoha_new:
			XNanoha.turn_begin(logic)
		var foes: Array = logic.alive(logic.enemies)
		if foes.is_empty():
			break
		var e = foes[0]
		# 场上只留木桩：全体技能的 target 阶段每个目标跑一遍、里面的「action effect: enemies」又打全体，3 个敌人时木桩挨 3 遍（T175 v12 91 号 5 段量成 13 段）
		logic.enemies = [e]
		e.add_param(0, 1.0e9)
		e.param_mark_dirty()
		_pin_def(e)
		e.hp = e.mhp * _target_hp_rate(a, sk)
		a.hp = a.mhp
		a.mp = a.mmp
		a.tp = a.max_tp()
		_prime(logic, a, e, sk)
		if XSukuna.own(a) and XSukuna.PRIMARY.has(int(sk.get("id", 0))):
			XSukuna._layers(logic, e, 3)  # T204：整次施放同单打口径（看破三层转终式），终式按段打的合计在这里收（T192 前这里没挂层，量的是捌冲击＋斩击两段）
		XStateEffects.force_critical = true
		var logs: Array = logic.execute(a, sk, e, true)
		XStateEffects.force_critical = false
		XSukuna.cast = {}
		var segs := []
		_collect_hits(logs, e, segs)
		var landing := []
		_collect_landing(logs, e, landing)
		logic.end_battle(0)
		var mx := 0.0
		var sum := 0.0
		for v in segs:
			mx = maxf(mx, v)
			sum += v
		runs.append({"n": segs.size(), "ratio": sum / mx if mx > 0.0 else 1.0, "total": sum, "segs": segs.map(func(v): return roundi(v)), "landing": landing})
	if runs.is_empty():
		return {"ratio": 1.0, "n": 0, "segs": [], "ratios": [], "total": 0.0, "landing": []}
	var ratios: Array = runs.map(func(r): return snappedf(float(r.ratio), 0.001))
	var pick: Dictionary
	if old_cast:
		runs.sort_custom(func(x, y): return float(x.ratio) < float(y.ratio))
		pick = runs[runs.size() / 2]
	else:
		# T558：随机变身／随机再放取段数最少的那几次里合计最大的（同 t445 peak_base），不取中位
		runs.sort_custom(func(x, y): return int(x.n) < int(y.n) or (int(x.n) == int(y.n) and float(x.total) > float(y.total)))
		pick = runs[0]
	# yep_effects：数据里的段数（yepEffects×repeats，智能 AI 估段数同口径），和实测 n 对照（卡面写的段数对不上时看这个）
	return {"ratio": snappedf(float(pick.ratio), 0.001), "n": pick.n, "segs": pick.segs, "ratios": ratios, "total": float(pick.total), "landing": pick.landing,
		"yep_effects": int(sk.get("yepEffects", 1)) * maxi(1, int(sk.get("repeats", 1)))}


## T558：整次施放里落到木桩上的各段是哪一招（去重、按出现顺序）
static func _collect_landing(logs, e, out: Array) -> void:
	for x in logs:
		if x is Array:
			_collect_landing(x, e, out)
		elif x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("target"), e) and not bool(x.get("reflected", false)):
			var v := float(x.get("shown", {}).get("hp", 0.0)) + float(x.get("hit_extra", 0.0))
			var sid := int(x.get("skill", {}).get("id", 0)) if x.get("skill") is Dictionary else 0
			if v > 0.0 and not out.has(sid):
				out.append(sid)


static var _debug_cast := false
var old_cast := false
static func _collect_hits(logs, e, out: Array) -> void:
	for x in logs:
		if x is Array:
			_collect_hits(x, e, out)
		elif x is Dictionary:
			if str(x.get("type", "")) == "hit" and is_same(x.get("target"), e) and not bool(x.get("reflected", false)):
				var v := float(x.get("shown", {}).get("hp", 0.0)) + float(x.get("hit_extra", 0.0))
				if v > 0.0:
					out.append(v)
					if _debug_cast:
						print("K_SEG skill=%s v=%d" % [x.get("skill", {}).get("id"), v])


## T258：浮动是三角分布（两个 0～amp 的整数随机数相加减 amp），取 n 次里最大的期望＝amp×(1−∫F^n)，F 是它的分布函数。n＝20（T220 以来 hits 的缺省）约 0.725、100 约 0.875。
## exact 用 n＝EXACT_N 的期望：跟 T220 起「取 20 次里最大」同一把尺，只是去掉抽样噪声
const EXACT_N := 20
static func emax(n: int) -> float:
	var steps := 20000
	var s := 0.0
	for i in steps:
		var x := -1.0 + 2.0 * (float(i) + 0.5) / steps
		var f := (1.0 + x) * (1.0 + x) / 2.0 if x < 0.0 else 1.0 - (1.0 - x) * (1.0 - x) / 2.0
		s += pow(f, n) * 2.0 / steps
	return 1.0 - s


## 木桩物防魔防钉到 DEF：敌人的防御要乘难度、首领、天启篇楼层等倍率（还会在第一下时才挂上开战状态），
## 所以每一下之前按「当前值÷加值前」反推加值，迭代到差 <1。v1 只在开场加一次差值：第一招打的是防御 46，后面是 1.2～1.5 万（T082 v1 的 153、163 两例）。
static func _pin_def(e) -> void:
	for i in [3, 5]:
		for _n in 6:
			e.param_mark_dirty()
			e.param_refresh()  # 战斗中读的是能力值缓存格，标脏后要 refresh 才清
			var cur := float(e.param(i))
			if absf(cur - DEF) < 1.0:
				break
			var plus := float(e.added_params.get(i, 0.0))
			var raw := float(e.param_base_unscaled(i)) + plus
			var f := cur / raw if raw > 0.0 and cur > 0.0 else 1.0
			e.add_param(i, (DEF - cur) / maxf(1e-6, f))
	e.param_mark_dirty()
	e.param_refresh()


## 木桩敌群：从 TROOP 往后找第一个首个敌人不是守层者、不是首领的（元素牌对它恒中性，稿第九节第 1 条「元素中性」）
static var _troop_id := 0
static func _troop(s) -> int:
	if _troop_id > 0:
		return _troop_id
	for t in range(TROOP, TROOP + 400):
		var tr := XDB.rec("Troops", t)
		if tr.is_empty() or (tr.get("members", []) as Array).is_empty():
			continue
		var eid := int(tr.members[0].get("enemyId", 0))
		if eid <= 0 or XGuardianRework.floor_of(eid) > 0 or XEnemy.boss_id(eid):
			continue
		_troop_id = t
		return t
	return TROOP


## D195：卡上和角色行里 if＝always、倍率＜1 的条件（学会某招后每段打折、换更多段），按当下是否成立取实际倍率
static func _always_reduce(a, e, d: Dictionary, id: int, sid: int) -> float:
	var p := _always_reduce_pair(a, e, d, id, sid)
	return float(p[0]) * float(p[1])


## T641：把 always 减成拆成 [技能条件侧, 伤池侧]
static func _always_reduce_pair(a, e, d: Dictionary, id: int, sid: int) -> Array:
	var ms := 1.0
	var mp := 1.0
	XTianqiSkills._cur_skill = sid
	for c in d.get("conds", []):
		if str(c.get("if", "")) == "always" and float(c.get("mult", 1.0)) < 1.0:
			ms *= minf(1.0, XTianqiSkills._cond(c, a, e))
	for c in XTianqiSkills.data().get("actors", {}).get(str(id), {}).get("conds", []):
		if c.has("skills") and not (c.skills as Array).any(func(x): return int(x) == sid):
			continue
		if str(c.get("if", "")) == "always" and float(c.get("mult", 1.0)) < 1.0:
			var mv := minf(1.0, XTianqiSkills._cond(c, a, e))
			if not XTianqiSkills.CAP_DECOUPLE_POOL or c.has("skills"):
				ms *= mv
			else:
				mp *= mv
	return [ms, mp]


## 这一下卡面系数×当下条件（不含属性基数和等级缩放）：formula 的 v0 ÷ 它 ＝ 基数×等级缩放
func _coef_now(a, e, d: Dictionary, sid: int) -> float:
	var m_skill := float(d.get("coef", 0.0))
	var m_pool := 1.0
	XTianqiSkills._cur_skill = sid
	for c in d.get("conds", []):
		m_skill *= XTianqiSkills._cond(c, a, e)
	for c in XTianqiSkills.data().get("actors", {}).get(str(int(a.actor_id)), {}).get("conds", []):
		var m2 := XTianqiSkills._cond(c, a, e)
		if not XTianqiSkills.CAP_DECOUPLE_POOL or c.has("skills"):
			m_skill *= m2
		else:
			m_pool *= m2
	var cap := XTianqiBase.single_hit_cap(a, sid)
	var w := XTianqiSkills.hit_weight(d)
	var sk_rec := XDB.rec("Skills", sid)
	if cap > 0.0 and m_skill * w > cap * XTianqiSkills.cap_hits(d, sk_rec):  # T192：cap_hits 按每段封（同 XTianqiSkills.formula）；T502 R2：传技能记录按实际段数封；T641：伤池不封顶
		m_skill = cap * XTianqiSkills.cap_hits(d, sk_rec) / w
	return m_skill * m_pool


# ---- 甲档补齐（稿第三节第 3 条「养成」；T082 第三会话） ----

## 黑印满配：六个防具栏换黑印套装件（五件档：砝码攒满五层必暴、爆伤 +50%；三件档：每层伤害 +15%），
## 武器换真印「一力降十会」（黑印流派：只出手一次 +50%；真印追加：无视目标 33% 防御；独有：上一回合防御再 +50%）。
## 毕业武器按武器类限人（拳套），稿子口径是「人人黑印满配、真印无视防御」，所以这里不看 can_equip 直接穿（交付单写明）。
const QIYIN_SEAL := "hei"
const QIYIN_WTYPE_KEY := "fist"
func _qiyin(a: XActor) -> void:
	var rng := XRandomStream.create(XRandomStream.hex64(7700 + int(a.actor_id)), "rule")
	var slots := a.equip_slots()
	var parts := {}
	for p in XTianqiQiyinGear.parts():
		parts[int(p.etype)] = str(p.key)
	var grades := ["perfect", "perfect", "perfect"]
	for i in slots.size():
		var et := int(slots[i])
		var item := {}
		if et == 1:
			var wname := ""
			for t in XTianqiQiyinGear.weapon_types():
				if str(t.key) == QIYIN_WTYPE_KEY:
					wname = str(t.name)
			item = XTianqiQiyinEquip.make({"kind": "weapon", "seal": QIYIN_SEAL, "wtype": wname, "true_seal": true, "grades": grades, "affixes": []}, "zhengdao", rng)
			if not item.is_empty() and not a.can_equip(item):
				# T163：拳套用不了的人（v5～v8 有 69/134 人）穿上后会被 release_unequippable 卸掉，等于没武器。黑印另一类是枪械，能用就换枪械；
				# 都用不了就把这把黑印武器的武器类改成本人能用的第一类（口径照旧「人人黑印满配」，武器类只影响能不能穿）
				var ok := false
				for t in XTianqiQiyinGear.weapon_types():
					if str(t.key) == "gun" and a.traits_set(51).has(int(t.wtype_id)):
						var g := XTianqiQiyinEquip.make({"kind": "weapon", "seal": QIYIN_SEAL, "wtype": str(t.name), "true_seal": true, "grades": grades, "affixes": []}, "zhengdao", rng)
						if not g.is_empty() and a.can_equip(g):
							item = g
							ok = true
				if not ok:
					for wt in a.traits_set(51):
						item.wtypeId = int(wt)
						if a.can_equip(item):
							ok = true
							break
				if not ok:
					push_error("K 黑印武器 %d 穿不上" % int(a.actor_id))
		elif parts.has(et):
			item = XTianqiQiyinEquip.make({"kind": "set", "seal": QIYIN_SEAL, "part": parts[et], "true_seal": true, "grades": grades, "affixes": []}, "zhengdao", rng)
		else:
			continue
		if item.is_empty():
			push_error("K 七印装备造不出来：栏 %d" % et)
			continue
		item["instanceId"] = "kq_%d_%d" % [int(a.actor_id), i]
		_set_aff(item, [])
		a.equips[i] = item


## 秘籍拿满：先把全部秘籍书的技能都学上，按游戏自己的取舍（XTianqiLedger.secret_kept：档位格数、每本各池封 8% 后按贡献排）
## 取前几本，其余忘掉（只留生效的那几本，免得没生效的书的属性、特性也算进来）
static var _secret_ids: Array = []
func _secrets(a: XActor) -> void:
	if _secret_ids.is_empty():
		# T280（人审 P1-1）：天启篇号卷「retired」的三本权能书（命运指引、生命之火、阴阳合一·阳）不掉，不能学给角色——
		# 不剔的话秘籍格多的弱者会拿 0 分的 7242 生命之火当填充（生命 +100%、每回合回 15%），生存实测全被弱者占满
		var retired_names := []
		for it in XTianqiTrumpet.data().get("retired", {}).get("items", []):
			var nm := str(XDB.rec("Items", int(it)).get("name", "")).replace("权能书：", "")
			retired_names.append("权能·" + nm)
		for sk in XDB.table("Skills"):
			if sk is Dictionary and int(sk.get("id", 0)) > 0 and str(sk.get("name", "")) != "" \
					and not retired_names.has(str(sk.get("name", ""))) \
					and XTianqiLedger.is_secret_skill(int(sk.id), int(sk.get("stypeId", 0))):
				_secret_ids.append(int(sk.id))
	var had := a.skill_ids.duplicate()
	for sid in _secret_ids:
		if not had.has(sid):
			a.learn_skill(sid)
	a.param_mark_dirty()
	a.refresh_passive()
	var by: Dictionary = a.passive_cache().get("bySource", {})
	var kept: Array = XTianqiLedger.secret_kept(a, by).map(func(b): return int(str(b).substr(1)))
	for sid in _secret_ids:
		if not had.has(sid) and not kept.has(sid):
			a.forget_skill(sid)
	a.set_meta("k_secrets", kept)
	a.param_mark_dirty()
	a.refresh_passive()


## 号卷：只学二号血海（打单体加伤害的只有它；超强者 1 卷，强者、弱者多出来的是保命卷，不进这一下）
func _trumpet(a: XActor) -> void:
	var sc := XTianqiTrumpet.scroll(trumpet_n)
	if not sc.is_empty() and XTianqiTrumpet.limit(a) > 0:
		a.learn_skill(int(sc.skill))
	if debug:
		print("K_DEBUG trumpet on=%s limit=%d sc=%s has=%s" % [XTianqiTrumpet.on(), XTianqiTrumpet.limit(a), sc.get("skill"), XTianqiTrumpet.has(a, trumpet_n)])


func _has_trumpet(a) -> bool:
	return not bare and XTianqiTrumpet.has(a, trumpet_n)


## T411：木桩起始生命比例——有二号血海压到 30%；仅 152 徐凤年剑九（9995，Kyo 11-23 事项 34 定按 30% 以下斩杀翻倍标定）压到阈值以下（29%），不波及其他已标定角色
func _target_hp_rate(a, sk: Dictionary) -> float:
	var rate := 0.3 if _has_trumpet(a) else 1.0
	if int(a.actor_id) != 152 or int(sk.get("id", 0)) != 9995:
		return rate
	var sp := XTianqiSkills.spec(9995)
	for c in sp.get("damage", {}).get("conds", []):
		if str(c.get("if", "")) == "target_hp_below":
			var th := XTianqiSkills._rate(a, c)
			if th > 0.0:
				rate = minf(rate, maxf(0.01, th - 0.01))
	return rate


## 每一下之前：行动帧（XBattleLogic 出手时才建，探针直接 apply 要自己建）。砝码攒满 5 层、上一回合防御过、本回合第一次出手；词条先声每下都算第一下
func _prime(logic, a, e, sk: Dictionary) -> void:
	var sid := int(sk.get("id", 0))
	if XGojo.own(a) and sid in [XGojo.PURPLE_IN, XGojo.PURPLE_OUT]:  # T209：茈条件全中＝苍印、赫印各 3（上限），形状对上
		var t := XGojo.temp(a)
		t.blue = XGojo.MARK_CAP
		t.red = XGojo.MARK_CAP
		t.last = "blue" if sid == XGojo.PURPLE_IN else "red"
		XGojo.cast = {"skill": sid, "pairs": XGojo.MARK_CAP}
	if bare:
		return
	var un := XTianqiQiyinEffects._unit(logic, a)
	un.weights = 5
	un.idle = true
	un.acted = 0
	XTianqiQiyinEffects.begin_action(logic, a, sk)
	var au := XTianqiAffixBattle._unit(logic, a)
	if not au.is_empty():
		au.first_turn = -1
	XTianqiAffixBattle.begin_action(logic, a, sk)


func _set_aff(item: Dictionary, list: Array) -> void:
	if item.has("qiyin"):
		item.qiyin["affixes"] = list
	else:
		XTianqiAffixRoll.set_affixes(item, list)


## 这一下的确定值（强制暴击；波动关掉）：贪心挑词条的比较用
func _probe_value(a, e, logic, sk: Dictionary) -> float:
	var st := XTianqiAffixBattle._store(logic)
	if not st.is_empty():
		st.views.erase(a)
	a.param_mark_dirty()
	a.refresh_passive()
	_pin_def(e)
	e.hp = e.mhp * _target_hp_rate(a, sk)
	a.hp = a.mhp  # T258（稿第四节第 4 条）：试词条前回满生命、魔法、TP（试「最大魔法 +12%」时上限变大而当前魔法没跟上，大招按耗掉的比例算会被错扣，魔法词条被低估）
	a.mp = a.mmp
	a.tp = a.max_tp()
	_prime(logic, a, e, sk)
	XStateEffects.force_critical = true
	# T220：比较用的这一下去掉浮动（variance 0）。带浮动时候选之间的差被 ±浮动淹没，挑法随随机流变（T175 核 P3「词条贪心」）：
	# 同一角色烙印 0／100% 挑出的词条不同，峰值比从 1.5 偏到 0.96～2.9；量峰值那一步照旧带浮动、取最大
	var flat := sk.duplicate(true)
	if flat.get("damage") is Dictionary:
		flat.damage["variance"] = 0
	var calc: Dictionary = logic._calculate_damage(a, flat, e, true)
	XStateEffects.force_critical = false
	return absf(float(calc.get("value", 0.0)))


## 词条：每件三槽（神话：特效最多 2、传说最多 1，同件不重名），极、四阶；逐件逐槽在候选里挑让这一下最大的（元素增伤按每一系各试一次）
const DMG_POOLS := ["stat", "crit_multiplier", "final_damage", "skill_damage", "element_damage"]
const AFF := preload("res://modes/xiyou/core/tianqi_affix_table.gd")
func _affix_greedy(a, e, logic, sid: int) -> Array:
	var sk := XDB.rec("Skills", sid)
	var out := []
	var els: Array = AFF.data().get("elements", []).filter(func(x): return str(x.key) != "physical").map(func(x): return str(x.key))
	for i in a.equips.size():
		var item = a.equips[i]
		if not item is Dictionary or item.is_empty():
			continue
		var slot := XTianqiAffixRoll.slot_key(item)
		var group := AFF.slot_group(slot) if slot != "" else ""
		if group == "" or group == "fabao" or group == "zuoqi":
			continue
		var cands := []
		for layer in ["base", "special", "legendary"]:
			for k in AFF.candidates(layer, group):
				if not AFF.available(str(k), 4):
					continue
				var af := AFF.affix(str(k))
				if not str(af.get("pool", "")) in DMG_POOLS:
					continue  # 只挑进这一下的池（属性、暴击倍率、伤害加成、技能伤、元素增伤）；比较值有约千分之几的噪声，不过滤会挑进掉率之类
				if bool(af.get("random_element", false)):
					for el in els:
						cands.append({"key": str(k), "tier": 4, "grade": "perfect", "extra": {"element": el}})
				else:
					var ex := {}
					if not (af.get("variants", []) as Array).is_empty():
						ex.variant = str(af.variants[0].key)
					cands.append({"key": str(k), "tier": 4, "grade": "perfect", "extra": ex})
		var list := []
		for _slot in 3:
			var best_v := _probe_value(a, e, logic, sk)
			var best_c = null
			var count := {}
			for x in list:
				var ly := str(AFF.affix(str(x.key)).get("layer", ""))
				count[ly] = int(count.get(ly, 0)) + 1
			for c in cands:
				var ly := str(AFF.affix(str(c.key)).get("layer", ""))
				var capn = AFF.layer(ly).get("per_item_max")
				if capn != null and int(count.get(ly, 0)) >= int(capn):
					continue
				if list.any(func(x): return str(x.key) == str(c.key)):
					continue
				_set_aff(item, list + [c])
				var v := _probe_value(a, e, logic, sk)
				if v > best_v * 1.005:
					best_v = v
					best_c = c
			if best_c == null:
				break
			list.append(best_c)
			_set_aff(item, list)
		_set_aff(item, list)
		out.append({"slot": i, "name": str(item.get("name", "")), "affixes": list.map(func(x): return x.key + ("/" + str(x.extra.element) if x.extra.has("element") else ""))})
	_probe_value(a, e, logic, sk)
	return out


func _build_desc(a) -> Dictionary:
	return {"secrets": a.get_meta("k_secrets", []), "trumpet": XTianqiTrumpet.learned(a),
		"equips": a.equips.map(func(it): return str(it.get("name", "")) if it is Dictionary else "")}
