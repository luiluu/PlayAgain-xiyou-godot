class_name XTianqiSkills
extends RefCounted
## 【cc·天启篇·未经审查】天启篇全角色技能重构（设计仓库《天启篇_全角色技能重构_v0.1》，Kyo 11-12 全部确认）。只对天启篇存档（XTianqi.active）生效，原版档不变。
## 数据：modes/xiyou/tianqi_data/skill_rework.json（只读）。分期补卡（第一期是全局规则、档位名单、狗逍遥与绿司机两张卡、共用的超越极限 I～IV；之后各期已补到表里全部角色，以 skill_rework.json 为准）。
##
## 怎么接：
## - 技能记录：XDB.rec("Skills", id) 遇到表里有的技能、且当前是天启篇存档时，换成改写后的副本（rec）。改写只动表里写的字段：
##   伤害换成模块公式（damage.formulaProgram.module＝"tianqi_skill"，XFormulaExecution 分派到 formula）、TP、MP（按最大魔法比例写成
##   <MP Cost: x%>）、冷却（<Cooldown: n>）、效果（按 code＋dataId 改值）、被动标签（note_remove／note_add），再按新备注重建 meta、
##   改写说明行（desc／header）。被动、领袖、费用、冷却都照原来读备注的路子生效，不用另接。
## - 伤害：Σ(权重×己方属性)×满级系数×等级缩放×条件；等级缩放 1 级是满级的一半、99 级满（rules.level1_ratio、level_max），敌人用这些技能按满级。
##   不留固定底数，熟练度不再乘进公式（formula 里的 skillMasteryLevel 读 0，见 XFormulaExecution）。
## - 熟练度：每级 +3%、上限 10 级（XSkillMastery.damage／max_level 读 mastery_bonus／mastery_cap）。
## - 再动、追加行动：角色每回合最多多 1 次（XBattleLogic.make_action_times 读 cap_actions）。
## - 档位：天启篇按 tiers 名单（超强者 18、强者 52、其余有名字的弱者，不开放的不进候选池）；三笠跟锻炼和进阶、饿狼跟形态升档，
##   只影响战斗里的档位加成和弱者协力（battle_tier），抽阵容、超强者上限按名单（tier_of）。
## 开关：ENABLED＝false 整套回原版（O-361）；角色卡已随 XTianqiBase.PHASE4 := true 开启（T220/dev.744，经 cards_flag()），CARDS 保持 false 仅供专项隔离；MASTERY（O-362）、ACTION_CAP（O-363）、TIERS（O-364）均默认开。

const PATH := "res://modes/xiyou/tianqi_data/skill_rework.json"
const MODULE := "tianqi_skill"
const HIDDEN := "不开放"
const STATS := ["mhp", "mmp", "atk", "def", "mat", "mdf", "agi", "luk"]

static var ENABLED := true
## 角色卡隔离测试钩子（技能表改写：伤害、费用、被动、状态、追加、变招、击杀成长）。运行期角色卡已于 T220（dev.744）随 XTianqiBase.PHASE4 := true 开启，
## 所有生产路径走 cards_flag()（CARDS or XTianqiBase.PHASE4）；本变量保持 false 仅供专项在 PHASE4=false 下单独隔离角色卡，不改默认值。
static var CARDS := false
## T220（T012-c）：和总开关一起默认开（稿第七节第 2 条，可单关；false＝回退）
static var MASTERY := true
## T163（D189，Kyo 11-18）：标定后逐个调角色——skill_rework.json 的 tune.D189 覆盖在 skills／actors 上（字典逐层合并、数组整段换，卡面 desc 一起换）。
## T191（D200）：tune.D200 把原卡剩下的小数系数全表取整，叠在 D189 之后；回退 `XTianqiBase.TUNE_D200 = false` 后 reload()。
## 回退：`XTianqiBase.TUNE_D189 = false` 后 reload()（照覆盖前的卡；开关放在 XTianqiBase：放这里时 reload() 后读到的总是默认值，原因没查清）。
static var ACTION_CAP := true
static var TIERS := true

static var _data: Dictionary = {}
static var _skills: Dictionary = {}  # int 技能号 → 改写规格
static var _states: Dictionary = {}  # int 状态号 → 改写规格
static var _recs: Dictionary = {}  # int 技能号 → 改写后的记录（按原记录缓存）
static var _state_recs: Dictionary = {}
static var _tier: Dictionary = {}  # int 角色号 → 名单档位（含「不开放」）
static var _gear: Dictionary = {}  # "armor:底号"／"weapon:底号" → 专属装备改写规格
static var _gear_cache: Dictionary = {}
static var _need_gear: Dictionary = {}  # T579：条件「要有」的 "e底号" → "weapon:底号"／"armor:底号"（gear 表里只有一种时）；两种都有或都没有为 ""
static var _actor_trait_cache: Dictionary = {}  # int 角色号 → [原 data 引用, 过滤 traits_remove 后的副本]
## T411：天启篇状态命中追加伤害（hit_extra_pct，徐凤年剑一～剑八）与角色本体 traits_remove 开关；false＝回退
static var HIT_EXTRA_ON := true
## T862：状态命中追加的「每 N 段引爆一次」（千刃乱雨 1642）；false＝只有每段的固定追加。状态副本有缓存，改完要重建卡
static var HIT_EXTRA_BURST := true
static var ACTOR_TRAITS_STRIP := true
## T451/T564：gear_view、rec_state 与 build（仅天启篇）按改写后 note 重算 yep（清 60 件专武/防具＋36 个状态残留原版 elementAmplify，以及技能改写后 3857/3892 与 7006/7007/7327/7472/7473 残留 yep）；false＝回退
static var YEP_RECOMPUTE := true
## T451（T449 核 P2-1）：修通 skill_rework.json 6 装备（armor:4995/4519、weapon:2023/1698~1700）＋2 状态（state:173/2733）的 note_add passiveELUP 读取；false＝回退
static var PASSIVE_ELUP_EXT := true
## T641（T628 K-A，Kyo 12-01 事项 125 第 2 件）：单段有效系数 eff 只乘技能行 conds 与带 skills 过滤、点到本招的角色行 conds；
## 不带 skills 过滤的角色行 conds 是伤池，只乘伤害 v、不乘 eff。false＝回退到旧耦合口径
static var CAP_DECOUPLE_POOL := true
static var _again: Dictionary = {}  # again_sources：读再释放的改写技能号（int）／装备键 → true（空表＝还没建）
static var _passive_elup: Dictionary = {}  # passive_elup_sources：note_add 写了 passiveELUP 的装备键／"state:号" → true
static var _elem_name_ids: Dictionary = {}  # 元素名（大写）→ 元素号（parse_yep 用）
static var _counter_ids: Array = []  # 技能行带 counter／counter_next／guard 的技能号（data() 读表时列出）
static var _counter_next_ids: Array = []
static var _guard_ids: Array = []  # 同上键 → [原备注, 原特性数组, 新备注, 新 meta, 新特性]


## 读表失败过（发行包排除了 tianqi_data/，见 07_开发环境/发行内容审计.py）：记下来不再重读、不再报错。
## XGojo.patch_skills 每次建技能表都要问 has()，不记的话发行包里一场挂机战斗就要重试开文件、报错几千次。
static var _load_failed := false


static func data() -> Dictionary:
	if _data.is_empty():
		if _load_failed or XDataFile.missing(PATH):  # 发行包里没有（没发行的内容，见 发行内容审计.py）
			return {}
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f == null:
			_load_failed = true
			push_error("XTianqiSkills: 读不到 " + PATH)
			return {}
		var parsed = JSON.parse_string(f.get_as_text())
		if not parsed is Dictionary:
			_load_failed = true
			push_error("XTianqiSkills: JSON 解析失败 " + PATH)
			return {}
		XTextFix.expand_actor_refs(parsed)  # T568：{角色号} → actor_names.json 的名字；只在首次读表时做一次
		_data = parsed
		for key in ["D189", "D200", "D198", "D208", "D209", "D287", "T644", "T643", "T645", "T783", "T771", "T838A", "T838B", "T863", "T874", "T865", "T870", "T870F", "T871", "T899", "T935", "T941", "T952", "T1021", "T1023", "T1030", "T1022", "T1032", "T1035", "T1018", "T1029"]:  # T191：D200 叠在 D189 之后；T192：D198；T204：D208、D209；T496：D287；T644：K-D 四处改型；T643：K-C 13 人落表；T645：K-E 辅助出伤档；T783：必中稀有化；T771：启封撤专武；T838A／B：复量收高／生命算伤，各自开关；T863：马宝国 3896；T874：替换普攻的装备；T865：实放和卡面对平；T870：副属性折算压系数，T870F：祈求者连放（都要排在 T865 后）；T871：八人补强；T899：漏删的旧增益；T941：装备上写了没生效的；T952：状态上写了没生效的；T1021：四个角色的接线毛病；T1023：卡面没写的旧加成；T1030：术式精研；T1022：专属法宝特效卡面；T1032、T1035：装备卡面写了、没标签的补上；T1018：梦魇麻痹到期与转换书说明；T1029：按类型净化免疫与迪昂击倒再放
			if not {"D189": XTianqiBase.TUNE_D189, "D200": XTianqiBase.TUNE_D200, "D198": XTianqiBase.TUNE_D198, "D208": XTianqiBase.TUNE_D208, "D209": XTianqiBase.TUNE_D209, "D287": XTianqiBase.TUNE_D287, "T644": XTianqiBase.TUNE_T644, "T643": XTianqiBase.TUNE_T643, "T645": XTianqiBase.TUNE_T645, "T783": XTianqiBase.TUNE_T783, "T771": XTianqiWeaponRework.RETIRE_EXCLUSIVE_WEAPONS, "T838A": XTianqiBase.TUNE_T838A, "T838B": XTianqiBase.TUNE_T838B, "T863": XTianqiBase.TUNE_T863, "T874": XTianqiBase.TUNE_T874, "T865": XTianqiBase.TUNE_T865, "T870": XTianqiBase.STAT_FOLD, "T870F": XTianqiBase.STAT_FOLD and XTianqiBase.TUNE_T870F, "T871": XTianqiBase.TUNE_T871, "T899": XTianqiBase.TUNE_T899, "T935": XTianqiBase.TUNE_T935, "T941": XTianqiBase.TUNE_T941, "T952": XTianqiBase.TUNE_T952, "T1021": XTianqiBase.TUNE_T1021, "T1023": XTianqiBase.TUNE_T1023, "T1030": XTianqiBase.TUNE_T1030, "T1022": XTianqiBase.TUNE_T1022, "T1032": XTianqiBase.TUNE_T1032, "T1035": XTianqiBase.TUNE_T1035, "T1018": XTianqiBase.TUNE_T1018, "T1029": XTianqiBase.TUNE_T1029}[key]:
				continue
			var tune: Dictionary = _data.get("tune", {}).get(key, {})
			for sec in ["skills", "states", "actors", "gear", "attack_line"]:  # gear：T209＋D213 改百谷生卡面
				for k in tune.get(sec, {}):
					if str(k).begins_with("_"):
						continue
					var cur = _data.get(sec, {}).get(k)
					_data[sec][k] = tune_merge(cur if cur is Dictionary else {}, tune[sec][k])
					if key == "T645" and sec == "skills":
						# 已按辅助档拆好的招退出 T641 临时上限。覆盖关闭时保留底表待拆项。
						_data.get("rules", {}).get("single_hit_cap_pending", {}).erase(k)
			if key == "T643":  # T643 R1（P2-1）：只在 TUNE_T643 开着时清 K-C 17 条待拆；关掉保留底表 23 条供完整回退至 T644
				var pend = _data.get("rules", {}).get("single_hit_cap_pending")
				if pend is Dictionary:
					for sid in ["5696", "5703", "5704", "5705", "6027", "10126", "10140", "10142", "10148", "10150", "10173", "10230", "10232", "10233", "10256", "10257", "10639"]:
						pend.erase(sid)
		_skills = {}
		for k in _data.get("skills", {}):
			_skills[int(k)] = _data.skills[k]
		_states = {}
		for k in _data.get("states", {}):
			if str(k).is_valid_int():
				_states[int(k)] = _data.states[k]
		_counter_ids = []
		_counter_next_ids = []
		_guard_ids = []
		for id in _skills:
			if _skills[id] is Dictionary:
				if _skills[id].has("counter"):
					_counter_ids.append(id)
				if _skills[id].has("counter_next"):
					_counter_next_ids.append(id)
				if _skills[id].has("guard"):
					_guard_ids.append(id)
		_gear = {}
		for k in _data.get("gear", {}):
			if str(k).contains(":"):
				_gear[str(k)] = _data.gear[k]
		_need_gear = {}
		for k in _gear:
			var e := "e" + str(k).get_slice(":", 1)
			_need_gear[e] = k if not _need_gear.has(e) else ""  # 同底号武器、法宝都在表里：要写明 "weapon:底号"／"armor:底号"
		_tier = {}
		for t in _data.get("tiers", {}):
			if _data.tiers[t] is Array:
				for id in _data.tiers[t]:
					_tier[int(id)] = str(t)
	return _data


## tune 覆盖：字典逐层合并，其余（数、数组、字符串）整段换；_ 开头的说明键不进
static func tune_merge(base: Dictionary, patch: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	for k in patch:
		if str(k).begins_with("_"):
			continue
		if patch[k] is Dictionary and out.get(k) is Dictionary:
			out[k] = tune_merge(out[k], patch[k])
		else:
			out[k] = patch[k]
	return out


## 测试用：清掉缓存，下次重新读文件
static func reload_table() -> void:
	XActor.skills_touch()  # T546 R1 P3-1：技能记录读这张表，重载后角色技能表缓存作废
	XBattler.forget_states()  # T899：状态的固定加减、类别按状态号记着，跟着表作废
	XTianqiBuffType.clear_cache()  # T1029
	XTianqiFukong.clear_cache()  # D469：咩咩子破棘灭尽旋的倍率卡随开关回读
	_data = {}
	_skills = {}
	_states = {}
	_recs = {}
	_state_recs = {}
	_tier = {}
	_gear = {}
	_gear_cache = {}
	_need_gear = {}
	_actor_trait_cache = {}
	_again = {}
	_passive_elup = {}
	_new_recs = {}
	_new_state_recs = {}
	_counter_ids = []
	_counter_next_ids = []
	_guard_ids = []
	_gear_if = {}


static func rules() -> Dictionary:
	return data().get("rules", {})


static func on(s = null) -> bool:
	if not ENABLED:
		return false
	if s == null:
		s = XState.current
	return XTianqi.active(s)


# ---- 技能记录 ----

## 表里有没有这个技能（XDB.rec 的快路径，先查这个再查存档）
static func has(id: int) -> bool:
	data()
	return _skills.has(id)


static func spec(id: int) -> Dictionary:
	data()
	var v = _skills.get(id)
	return v if v is Dictionary else {}


## T052：天启篇技能列表收起空壳——改写稿 desc 每行都是「已并入…」「原…已移除」的技能（效果挪去别处，本身没东西可看）。
## 只管菜单列表显示（skill_scene.entries）；存档里的 skill_ids、战斗指令、AI、装备效果照旧能读到，不动可用性。关掉回到全列出。
static var HIDE_SHELLS := true
static var _shell_re: RegEx = null


static func is_shell(id: int) -> bool:
	if not HIDE_SHELLS or not cards_on():
		return false
	var d = spec(id).get("desc")
	if not d is Array or (d as Array).is_empty():
		return false
	if _shell_re == null:
		_shell_re = RegEx.create_from_string("^效果：(已并入.*|原.*已移除)$")
	for line in d:
		if _shell_re.search(str(line)) == null:
			return false
	return true


## T783（D344 方式 β）：启封白名单必中判定——技能保持物理（1）／魔法（2）身份，由 skill_rework.json 的 certain_hit=true 赋予真必中。
## 仅天启篇存档、角色卡与 TUNE_T783 开启且施放者为我方角色（非物品）时生效；西游档恒 false。
static func is_certain_hit(u, skill: Dictionary) -> bool:
	if not XTianqiBase.TUNE_T783 or not cards_on() or not (u is XActor) or skill.is_empty() or XBattleLogic.is_item(skill):
		return false
	return bool(spec(int(skill.get("id", 0))).get("certain_hit", false))


## T783（D344 Q4）：8 名角色代码常驻 sure() 在启封下按配额收紧（由独立开关 XTianqiBase.CODE_SURE_T783 控制，西游档恒 false）。
static func code_sure_tighten() -> bool:
	return XTianqiBase.CODE_SURE_T783 and cards_on()


static var _hit_hdr_re: RegEx = null


## T783：同步技能备注里的 `<pos=APs text=命中类型:...>` 头部行（保留“；”之后的附加条件如“；识破目标时必中”）。
static func sync_hit_type_header(note: String, hit_type: int, certain: bool) -> String:
	if hit_type != 1 and hit_type != 2:
		return note
	if _hit_hdr_re == null:
		_hit_hdr_re = RegEx.create_from_string("(<pos=APs text=命中类型[：:])[^；;\\s>]+")
	var label := ("物理" if hit_type == 1 else "魔法") + ("（必中）" if certain else "")
	return _hit_hdr_re.sub(note, "$1" + label, true)


## 技能行 cooldown_share [技能号…]：放完把这几招也设成同样的剩余冷却（非天万剑灭、麒麟湮灭斩共用冷却）。只天启篇卡开着、角色放的
static func share_cooldown(u, id: int) -> void:
	if not (u is XActor) or not cards_on():
		return
	for other in spec(id).get("cooldown_share", []):
		if u.skill_ids.has(int(other)):
			u.cooldowns[int(other)] = maxf(float(u.cooldowns.get(int(other), 0)), float(u.cooldowns.get(id, 0)))


## XDB.rec 包装：天启篇存档里换成改写后的记录
static func cards_on(s = null) -> bool:
	return cards_flag() and on(s)


## 角色卡开没开（不看存档）：期四总开关 XTianqiBase.PHASE4 开着就开。CARDS 只留给专项单独隔离卡用，产品代码不许改它（T081）
static func cards_flag() -> bool:
	return CARDS or XTianqiBase.PHASE4


## T549 R1 P1-1：敌方视角（XDB.foe_skill／skill_for 设）。开着时 actor_only 的改写行（装备招，T549）不套，返回原记录；
## 敌方选招、可用性、强制行动都走敌方视角。false＝回退到敌我同读改写记录（ACTOR_ONLY 关掉同效）
static var foe_view := false
static var ACTOR_ONLY := true


static func actor_only(id: int) -> bool:
	return ACTOR_ONLY and bool(spec(id).get("actor_only", false))


## base._tq_always（五条悟这类天启篇专属、底表只放底子的招）：卡总开关关着也套卡；整条链只在这里 build 一次（T209 R1 P1-1：原来 gojo.gd 底表先 build 一次、这里再 build 一次，split_effects 叠乘）
static func rec(id: int, base: Dictionary) -> Dictionary:
	if base.is_empty() or not has(id) or not (cards_on() or bool(base.get("_tq_always", false))):
		return base
	if foe_view and actor_only(id):
		return base  # T549 R1 P1-1：装备招改写只给我方装备来源，敌方共用招（捕猎冲锋、炎鬼等 42 个敌人）照原记录
	var hit = _recs.get(id)
	if hit is Array and is_same(hit[0], base) and bool(hit[1]) == YEP_RECOMPUTE and hit.size() >= 4 and bool(hit[3]) == XTianqiGearBookFx.ENABLED:
		return hit[2]
	var out := build(id, base)
	_recs[id] = [base, YEP_RECOMPUTE, out, XTianqiGearBookFx.ENABLED]
	return out


## 一条规格给玩家看的说明行：表里的 desc，伤害吃敏捷、幸运、双攻的直接把折算倍数乘进伤害行（T892 DEL-00；自己拼卡面的地方也走这里，如 XLiuyingHelp）
static func desc_lines(sp: Dictionary) -> Array:
	var out: Array = (sp.get("desc", []) as Array).duplicate()
	if sp.get("damage") is Dictionary:
		out = XTianqiBase.fold_desc_rows(out, sp.damage.get("stats", {}), sp.damage.get("max_of", []))
	return out


## 按规格改写一条技能记录（不改原记录）
static func build(id: int, base: Dictionary) -> Dictionary:
	var sp := spec(id)
	var r: Dictionary = base.duplicate(true)
	var note := str(r.get("note", ""))
	note = _note_edit(note, sp)
	if GUARD:
		note = _note_edit(note, {"note_remove": sp.get("guard_note_remove", [])})
	if sp.has("tp"):
		r.tpCost = int(sp.tp)
	if sp.has("tp_gain"):
		r.tpGain = int(sp.tp_gain)
		note = RegEx.create_from_string("(?i)<TP COST:[^>]*>").sub(note, "", true)
	if bool(sp.get("tp_once", false)):
		r.tpOnce = true  # T1021：tpGain 一次出手只回一次（BattleLogic._user_tp_gain）
	if sp.has("mp_pct"):
		r.mpCost = 0
		note = RegEx.create_from_string("(?i)<MP COST:[^>]*>").sub(note, "", true)
		note += "\n<MP Cost: %s%%>" % _num(float(sp.mp_pct))
	elif sp.has("mp"):
		r.mpCost = int(sp.mp)
		note = RegEx.create_from_string("(?i)<MP COST:[^>]*>").sub(note, "", true)
	if sp.has("cooldown"):
		note = RegEx.create_from_string("(?i)<COOLDOWN:[^>]*>").sub(note, "", true)
		note += "\n<Cooldown: %d>" % int(sp.cooldown)
	note += str(sp.get("note_add", ""))
	if sp.has("desc") and sp.get("damage") is Dictionary:  # T870＋T892：副属性折算直接乘进伤害行倍数，不再单挂「折算：」行
		sp = sp.duplicate()
		sp.desc = desc_lines(sp)
	note = _rewrite_desc(note, sp)
	if sp.has("hit_type"):
		r.hitType = int(sp.hit_type)
	if XTianqiBase.TUNE_T783 or sp.has("hit_type") or sp.has("certain_hit"):
		note = sync_hit_type_header(note, int(r.get("hitType", 0)), bool(sp.get("certain_hit", false)))
	r.note = note
	r.meta = parse_meta(note)
	if YEP_RECOMPUTE and (XTianqi.active(XState.current) or bool(base.get("_tq_always", false))):
		var ny := parse_yep(note)
		if ny.is_empty():
			r.erase("yep")
		else:
			r.yep = ny
	if sp.has("damage") or sp.has("heal"):
		var dmg: Dictionary = r.get("damage", {}).duplicate(true)
		dmg.formula = "XTianqiSkills.formula(a,b,%d)" % id
		dmg.formulaGd = dmg.formula
		dmg.formulaProgram = {"version": 1, "status": "module", "module": MODULE}
		if sp.has("element"):
			dmg.elementId = int(sp.element)
		if sp.has("dmg_type"):
			dmg.type = int(sp.dmg_type)
		if sp.has("variance"):
			dmg.variance = int(sp.variance)
		if sp.has("critical"):
			dmg.critical = bool(sp.critical)
		r.damage = dmg
	r.note = XTianqiResist.sync_type_header(note, r, actor_only(id))  # T889（D511）：表头写明按物理／魔法／真实结算；要等伤害类型改完再读
	r.meta = parse_meta(r.note)
	if sp.has("seq") and r.get("yepSeq") is Dictionary:
		var before := _seq_effect_count(r.yepSeq)
		for ph in ["target", "whole"]:
			if r.yepSeq.get(ph) is Array:
				r.yepSeq[ph] = _seq_edit(r.yepSeq[ph], sp.seq)
		# 智能 AI 估段数用的 yepEffects 按编辑前后 whole＋target 段数的差值重算（drop_if／if_keep／keep_effects／split_effects 都会改段数；
		# 原来只有 split_effects 乘 n，2058 删条件块后没减，核查 R2 P3）。口径同转换器 yep_action_effects：大小写不分、条件里的都算
		if r.has("yepEffects"):
			r.yepEffects = maxi(1, int(r.yepEffects) + _seq_effect_count(r.yepSeq) - before)
	XTianqiGearBookFx.patch_skill_seq(id, r)  # T960：启封装备配角色招／替换普攻加段（西游档／关开关不动）
	# T878：开头、收尾几段各用自己的键改（seq 只动 whole、target，原版在 setup 段挂的状态要写 setup_seq 才删得掉；名字同 general_books.json）。
	# 这几段不算段数，不重算 yepEffects
	for ph in ["setup", "follow", "finish"]:
		if sp.has(ph + "_seq") and r.get("yepSeq") is Dictionary and r.yepSeq.get(ph) is Array:
			r.yepSeq[ph] = _seq_edit(r.yepSeq[ph], sp[ph + "_seq"])
	for k in sp.get("fields", {}):  # 记录上的其他字段直接改（奈叶自定义魔法消耗 mpCostCurrentRate／postDamageCostRepeat 关掉）
		r[k] = sp.fields[k]
	if sp.has("repeats"):
		r.repeats = int(sp.repeats)
	if sp.has("scope"):
		r.scope = int(sp.scope)
	for e in sp.get("effects_remove", []):
		r.effects = (r.get("effects", []) as Array).filter(func(row): return not (int(row.get("code", -1)) == int(e[0]) and int(row.get("dataId", -1)) == int(e[1])))
	for e in sp.get("effects_add", []):
		r.effects.append((e as Dictionary).duplicate())
	for e in sp.get("effects", []):
		for row in r.get("effects", []):
			if int(row.get("code", -1)) == int(e.code) and int(row.get("dataId", -1)) == int(e.get("dataId", 0)):
				for k in ["value1", "value2"]:
					if e.has(k):
						row[k] = e[k]
	return r


static func _seq_effect_count(seq: Dictionary) -> int:
	var n := 0
	for ph in ["whole", "target"]:
		for c in seq.get(ph, []):
			if c is Array and not c.is_empty() and str(c[0]).strip_edges().to_upper() == "ACTION EFFECT":
				n += 1
	return n


static var _gear_if := {}  # 技能号 → [记录, [[种类, 底号, 段数]…]]，记录换了就重算

## T928：「穿着某件才多打几段」的条件段里，这个人没穿、打不出来的段数。yepEffects 把条件段全算上，
## 按段数估值或均摊的地方（战力、熟手均摊、XBattleEval）要减掉；西游档恒 0
static func gear_if_off(a, rec: Dictionary) -> int:
	if not (a is XActor) or not XTianqi.active(XState.current) or not rec.get("yepSeq") is Dictionary:
		return 0
	var id := int(rec.get("id", 0))
	var hit = _gear_if.get(id)
	if hit == null or not is_same(hit[0], rec.yepSeq):
		var list := []
		var re := RegEx.create_from_string("^if user\\.has(Weapon|Armor)\\(\\$data(?:Weapons|Armors)\\[(\\d+)\\]\\)$")
		for ph in ["whole", "target"]:
			var cur = null
			for c in rec.yepSeq.get(ph, []):
				if not c is Array or c.is_empty():
					continue
				var name := str(c[0]).strip_edges()
				if name.begins_with("if "):
					var m := re.search(name)
					cur = [m.get_string(1).to_lower(), int(m.get_string(2)), 0] if m != null else null
					if cur != null:
						list.append(cur)
				elif name.begins_with("else") or name == "end":
					cur = null
				elif cur != null and name.to_upper() == "ACTION EFFECT":
					cur[2] += 1
		hit = [rec.yepSeq, list]
		_gear_if[id] = hit
	var n := 0
	for r in hit[1]:
		if not a.has_base_equip(r[0], r[1]):
			n += int(r[2])
	return n


## 行动序列（yepSeq，转换器预编译）：段数在这里。drop_if 删掉条件段（match 是条件里的子串，空＝所有条件段）、if_keep 条件段只留前 n 段（cmd 换成别的命令前缀，如 "Add State"）、replace_cmd 整条换命令名、
## if_to_effects 把条件段换成固定 n 段、add_effects 在最后一段后面再加 n 段、clear_effect_args 把「action effect: enemies」改成只打目标、
## keep_effects 加 "skip_if": true 只管条件段外面的；split_effects 每一段原地拆成 n 段（单段上限拆段用，卡上系数同时除以 n）
static func _seq_edit(cmds: Array, ops: Array) -> Array:
	var out: Array = cmds.duplicate(true)
	for op in ops:
		match str(op.get("op", "")):
			"drop_if", "if_to_effects":
				var res := []
				var i := 0
				while i < out.size():
					var name := str(out[i][0])
					var mt := str(op.get("match", ""))
					if name.begins_with("if ") and (mt == "" or name.contains(mt)):  # Godot 的 contains("") 为假：空 match 要单独判（T081 发现 2058 的 drop_if "" 一直没生效）
						var depth := 1
						i += 1
						while i < out.size() and depth > 0:
							var n2 := str(out[i][0])
							if n2.begins_with("if "):
								depth += 1
							elif n2 == "end":
								depth -= 1
							i += 1
						if str(op.op) == "if_to_effects":
							for k in int(op.get("n", 1)):
								res.append(["action effect", []])
						continue
					res.append(out[i])
					i += 1
				out = res
			"if_keep":  # 条件段留着（运行时照判），段里只留前 n 段（天蓬银河钉锤：净世诀额外 3 段 → 1 段）
				var res2 := []
				var i2 := 0
				while i2 < out.size():
					var nm := str(out[i2][0])
					res2.append(out[i2])
					i2 += 1
					var mt2 := str(op.get("match", ""))
					if nm.begins_with("if ") and (mt2 == "" or nm.contains(mt2)):  # 同 drop_if：Godot 的 contains("") 为假，空 match 认所有条件段
						var kept := 0
						while i2 < out.size() and str(out[i2][0]) != "end":
							if str(out[i2][0]).to_lower().begins_with(str(op.get("cmd", "action effect")).to_lower()):
								if kept < int(op.get("n", 1)):
									res2.append(out[i2])
								kept += 1
							else:
								res2.append(out[i2])
							i2 += 1
				out = res2
			"replace_cmd":  # 命令名整条替换（曹操枭雄霸气 Hp -3% → Hp -1%）
				for c in out:
					if str(c[0]) == str(op.get("match", "")):
						c[0] = str(op.get("to", ""))
			"hit_only":  # 命令参数末尾加 hit：上一段 ACTION EFFECT 命中了才执行（T549 R1：汲血斩 Hp +7% 只在命中时回，XActionSequence 认）
				for c in out:
					if str(c[0]) == str(op.get("match", "")) and c.size() > 1 and c[1] is Array and not (c[1] as Array).has("hit"):
						(c[1] as Array).append("hit")
			"drop_area_effects":  # 删掉带参数（action effect: enemies 这类打全体）的段（莉娜炎帝：全体那段改成另放一招）
				out = out.filter(func(c): return not (str(c[0]) == "action effect" and not (c[1] as Array).is_empty()))
			"drop_cmd":  # 删掉某条命令（劲夫乱打开头的 Add State 942：印记要先挂上才引爆）
				out = out.filter(func(c): return str(c[0]) != str(op.get("match", "")))
			"move_last":  # 某条命令挪到整条序列最后（小青圣灵剑法：先打完再挂灼伤，免得第一下就吃到自己挂的加伤）
				var moved := out.filter(func(c): return str(c[0]) == str(op.get("match", "")))
				out = out.filter(func(c): return str(c[0]) != str(op.get("match", ""))) + moved
			"keep_effects":  # 整条序列只留前 n 段（迪昂普攻版狂乱·灭：一段）
				var kept2 := 0
				var res3 := []
				var in_if := 0  # skip_if（T928）：条件段里的不数也不删，留给穿着那件装备才多打的几段
				for c in out:
					if bool(op.get("skip_if", false)):
						in_if += 1 if str(c[0]).begins_with("if ") else -1 if str(c[0]) == "end" else 0
					if str(c[0]) == "action effect" and in_if <= 0:
						kept2 += 1
						if kept2 > int(op.get("n", 1)):
							continue
					res3.append(c)
				out = res3
			"add_effects":
				var last := -1
				for i in out.size():
					if str(out[i][0]) == "action effect":
						last = i
				if last < 0:  # 这一段（多半是默认 whole）没有小写段：不加（以前会插到开头，多打一段）
					continue
				for k in int(op.get("n", 1)):
					out.insert(last + 1, ["action effect", []])
			"insert_effect":  # 在 after 命令最后一次出现的后面补一段（致死原招没有命中段，T865）；没有这条命令的序列不动
				for i in range(out.size() - 1, -1, -1):
					if str(out[i][0]) == str(op.get("after", "")):
						out.insert(i + 1, ["action effect", []])
						break
			"clear_effect_args":
				for c in out:
					if str(c[0]) == "action effect":
						c[1] = []
			"split_effects":  # 每一段（大小写 action effect 都算，条件块里的也算）原地拆成 n 段、参数照抄；系数在卡上除以 n，合计不变（T081 单段上限拆段）
				var n3 := int(op.get("n", 1))
				var res4 := []
				for c in out:
					if str(c[0]).to_lower() != "action effect":
						res4.append(c)
						continue
					for k in n3:
						if k > 0 and str(c[0]) == "action effect":
							res4.append(["wait", ["6"]])
						res4.append((c as Array).duplicate(true))  # 默认序列的大写段可能只有名字一项（["ACTION EFFECT"]）
				out = res4
	return out


## 备注：note_remove 删标签（名字是正则）、note_sub [[正则, 换成]] 逐条替换（动作序列里的条件段数之类）
static func _note_edit(note: String, sp: Dictionary) -> String:
	for tag in sp.get("note_remove", []):
		note = RegEx.create_from_string("<\\s*(?:%s)\\s*(?::[^>]*)?>" % str(tag)).sub(note, "", true)
	for pair in sp.get("note_sub", []):
		note = RegEx.create_from_string("(?s)" + str(pair[0])).sub(note, str(pair[1]), true)
	return note


# ---- 补招（第四节第 5、9 条：四小强 30 级爆发技、克莱德单体治疗、玛莎全体风技、维利百式观音挪到 30 级）----
## learn 的条目 [等级, 技能号]，或 ["s技能号", 技能号]：学了那个技能（进阶给的被动）后开战时补学。
## new_skills {新号: {from: 底号}}：表里没有的技能号，XDB.rec 时按底号复制一条（换 id、名字），再照常走 rec 改写；号段 10701 起，
## 不往 Skills 表里插（遍历全表的原版对照不受影响）。learn {角色号: [[等级, 技能号]…]}：天启篇卡开着时多学的技能（按角色，不按职业）。
static var _new_recs: Dictionary = {}


static func has_new(id: int) -> bool:
	return data().get("new_skills", {}).has(str(id))


## new_states {新号: {from: 底号}}：卡里要的新状态（签弟忏悔的长恨、流离这类原版没有状态的），号段 10801 起，同 new_skills 不插表；
## 改写规格照常写在 states 表里
static var _new_state_recs: Dictionary = {}


static func has_new_state(id: int) -> bool:
	return data().get("new_states", {}).has(str(id))


static func new_state_rec(id: int, t: Array) -> Dictionary:
	if not _new_state_recs.has(id):
		var from := int(data().get("new_states", {}).get(str(id), {}).get("from", 0))
		if from <= 0 or from >= t.size() or not t[from] is Dictionary:
			return {}
		var r: Dictionary = t[from].duplicate(true)
		r.id = id
		r.name = str(_states.get(id, {}).get("name", r.get("name", "")))
		r.erase("dot")
		_new_state_recs[id] = r
	return rec_state(id, _new_state_recs[id])


static func new_rec(id: int, t: Array) -> Dictionary:
	if _new_recs.has(id):
		return rec(id, _new_recs[id])
	var ns: Dictionary = data().get("new_skills", {}).get(str(id), {})
	var from := int(ns.get("from", 0))
	if from <= 0 or from >= t.size() or not t[from] is Dictionary:
		return {}
	var r: Dictionary = t[from].duplicate(true)
	r.id = id
	r.name = str(spec(id).get("name", r.get("name", "")))
	r.description = ""
	r["_tianqi_new"] = true
	_new_recs[id] = r
	return rec(id, r)


## XActor 的职业技能表（升级、改等级、新建时学技能）：天启篇卡开着时加上 learn 里这名角色的
static func learnings(a, list: Array) -> Array:
	if not cards_flag() or not (a is XActor) or not cards_on():
		return list
	var extra = data().get("learn", {}).get(str(int(a.actor_id)), [])
	if not extra is Array or extra.is_empty():
		return list
	var out := list.duplicate()
	for e in extra:
		if not e[0] is String:  # "s技能号" 的条目按已学技能补（sync_learn），不进等级表
			out.append({"level": int(e[0]), "skillId": int(e[1]), "note": ""})
	return out


## 按 learn 表补学：等级早过了的、触发技能已经会的。学会新招、读档后、整队点完成、开战都跑一遍，幂等；西游档不动（T1025）
const SYNC_GROWN := {3768: [3769, 3777]}  # 维利挥拳：练出后面几段时忘掉的第一段，手里有 3769～3777 任何一段就不再补回来


static func sync_learn(a) -> void:
	if not cards_flag() or not (a is XActor) or not cards_on():
		return
	for e in data().get("learn", {}).get(str(int(a.actor_id)), []):
		var ok: bool = a.skill_ids.has(int(str(e[0]).substr(1))) if e[0] is String else int(a.level) >= int(e[0])
		var grown: Array = SYNC_GROWN.get(int(e[1]), [])
		if ok and not grown.is_empty() and a.skill_ids.any(func(i): return i >= grown[0] and i <= grown[1]):
			continue
		if ok and not a.skill_ids.has(int(e[1])):  # "s技能号"：学了那个技能（进阶给的被动）就补学（小青剑破万光）
			a.learn_skill(int(e[1]))


## 天启篇再释放（T063，Kyo D124=B「写着再释放却不生效」→接通）：这个角色出这招时，改写说明写了再释放的改写来源上的 AgainUse 几率合计
## （键法同 XBattleLogic.again_in；读改写后记录的元数据）。名单＝改写稿 note_add 写了 AgainUse 的 22 处（20 个技能＋armor:3670、weapon:2021）
## ＋AGAIN_KEEP（改写说明写着「战技 10% 再次释放」、标签沿用原版的 2071 战神、2356 强攻战法，设计稿 v0.2 同样保留）。
## 名单外的不读：原版留下的再释放（没改写的 7190、8039、8053 等，状态、原版装备）、改写说明没写的遗留标签（7457 精灵至血 32%，
## 设计稿已去掉、改写表漏了 note_remove；3232／4701 Boss 血脉）、atkk。改写稿是天启篇自己定的数，不按九线来源停
## （同 XTianqiLedger.nine_off_skill 放过改写技能）。技能卡没开（cards_on）时改写稿整份不生效，返回 0。
const AGAIN_KEEP: Array[int] = []  # T826（D463）：2071 战神、2356 强攻战法已移除再释放并换成等价终伤


static func again_use(a, item: Dictionary) -> int:
	if not cards_on() or not (a is XActor):
		return 0
	var tab := again_sources()
	var total := 0
	for sk in a.skills():
		if sk is Dictionary and tab.has(int(sk.get("id", 0))):
			total += XBattleLogic.again_in(sk.get("meta", {}), item)
	for e in a.equip_list():
		var key := gear_key(e)
		if key != "" and tab.has(key):
			var v = gear_view(e)
			total += XBattleLogic.again_in(v.get("meta", {}) if v is Dictionary else {}, item)
	return total


static var _again_uncap := false

## 读再释放的改写来源：技能号（int）／装备键（"armor:底号"）→ true
static func again_sources() -> Dictionary:
	var uncap := XTianqiLedger.uncap_actions_on()
	if _again.is_empty() or _again_uncap != uncap:
		data()
		_again_uncap = uncap
		var out := {}
		for id in _skills:
			if _skills[id] is Dictionary and str(_skills[id].get("note_add", "")).contains("AgainUse"):
				out[int(id)] = true
		if not uncap:
			for id in AGAIN_KEEP:
				if _skills.has(id):
					out[int(id)] = true
		for key in _gear:
			if _gear[key] is Dictionary and str(_gear[key].get("note_add", "")).contains("AgainUse"):
				out[str(key)] = true
		for key in XTianqiAbyss.again_keys():  # T928：深渊装备覆盖层写的（奔走之友）
			out[key] = true
		_again = out
	return _again


## T451（T449 核 P2-1）：skill_rework.json 里 note_add 写了 passiveELUP 的装备键（"armor:底号"／"weapon:底号"）与状态键（"state:号"）→ true。
## 只读名单内的装备与状态，不激活原版未改写装备／状态上的遗留 passiveELUP 废标签（如 armor:124/125、state:1149 等）。
static func passive_elup_sources() -> Dictionary:
	if _passive_elup.is_empty():
		data()
		var out := {}
		for key in _gear:
			if _gear[key] is Dictionary and str(_gear[key].get("note_add", "")).contains("passiveELUP"):
				out[str(key)] = true
		for sid in _states:
			if _states[sid] is Dictionary and str(_states[sid].get("note_add", "")).contains("passiveELUP"):
				out["state:%d" % int(sid)] = true
		_passive_elup = out
	return _passive_elup


static func is_passive_elup_state(id: int) -> bool:
	if not PASSIVE_ELUP_EXT or not cards_flag() or not cards_on():
		return false
	return passive_elup_sources().has("state:%d" % id)


static func is_passive_elup_obj(o: Dictionary) -> bool:
	if not PASSIVE_ELUP_EXT or not cards_flag() or not cards_on() or o.is_empty():
		return false
	var tab := passive_elup_sources()
	if o.has("kind") and str(o.kind) in ["weapon", "armor"]:
		return tab.has(gear_key(o))
	if not o.has("stypeId") and o.has("id") and o.has("autoRemovalTiming"):
		return tab.has("state:%d" % int(o.get("id", 0)))
	return false


static func passive_elup_extra(a, tag: String) -> Array:
	if not PASSIVE_ELUP_EXT or not cards_flag() or not cards_on() or not (a is XActor) or not tag.begins_with("passiveELUP"):
		return []
	var tab := passive_elup_sources()
	if tab.is_empty():
		return []
	var out := []
	for e in a.stat_equips():
		var key := gear_key(e)
		if key != "" and tab.has(key):
			var m: Dictionary = e.get("meta", {})
			if m.has(tag):
				out.append(m[tag])
	for st in a.states():
		if st is Dictionary and tab.has("state:%d" % int(st.get("id", 0))):
			var m: Dictionary = st.get("meta", {})
			if m.has(tag):
				out.append(m[tag])
	return out


# ---- 专属装备（法宝、武器）：按底号换成改写视图（第二期之二）----
## 表 gear 的键是「armor:底号」或「weapon:底号」，规格：note_remove／note_sub／note_add 改备注（独有技能增伤、承伤、开战状态等标签），
## traits_remove [[code, dataId]…]、traits_set [{code, dataId, value}…]（有就改值、没有就加）改特性，desc 换「\\c[1]」效果行。
## 实例上的成长（等级、经验、法宝升级特性）不动：XMagicWeapon 读原实例。接在 XTianqiGear.stat_list（能力值、特性、被动缓存、开战状态）
## 和物品说明（XHelpCard._content）上；原版档、卡没开时原样返回。
static func gear_key(item) -> String:
	if not (item is Dictionary) or item.is_empty():
		return ""
	return "%s:%d" % [str(item.get("kind", "")), int(item.get("base", item.get("id", 0)))]


## 改写稿给这件专属装备定的特性（traits_set）；卡没开、不在表里为空。九线来源停用放过它们（T130，期四开卡前口子：
## 卡改写的专属武器攻击次数 +1 是卡定的数，同 XTianqiLedger.nine_off_skill 放过改写技能）
static func gear_set_traits(item) -> Array:
	if not cards_flag() or not cards_on() or not (item is Dictionary):
		return []
	data()
	var sp = _gear.get(gear_key(item), {})
	return (sp.get("traits_set", []) as Array) if sp is Dictionary else []


static func gear_view(item):
	if not cards_flag() or not (item is Dictionary) or item.is_empty() or not cards_on():
		return item
	data()
	var key := gear_key(item)
	if not _gear.has(key) or XTianqiGear.borrowed_base(item):  # 七印装备只借底号（T794）
		return item
	var src_note := str(item.get("note", ""))
	var src_traits = item.get("traits", [])
	var c = _gear_cache.get(key)
	if not (c is Array and is_same(c[1], src_traits) and c[0] == src_note):
		var sp: Dictionary = _gear[key]
		var note := _note_edit(src_note, sp) + str(sp.get("note_add", ""))
		note = _rewrite_desc(note, sp)
		var traits: Array = (src_traits as Array).duplicate(true) if src_traits is Array else []
		for e in sp.get("traits_remove", []):
			traits = traits.filter(func(t): return not (int(t.get("code", -1)) == int(e[0]) and int(t.get("dataId", -1)) == int(e[1])))
		for e in sp.get("traits_set", []):
			var hit := false
			for t in traits:
				if int(t.get("code", -1)) == int(e.code) and int(t.get("dataId", -1)) == int(e.dataId):
					t.value = float(e.value)
					hit = true
			if not hit:
				traits.append({"code": int(e.code), "dataId": int(e.dataId), "value": float(e.value)})
		c = [src_note, src_traits, note, parse_meta(note), traits, parse_yep(src_note), parse_yep(note)]
		_gear_cache[key] = c
	var v: Dictionary = item.duplicate(false)
	v.note = c[2]
	v.meta = c[3]
	v.traits = c[4]
	if YEP_RECOMPUTE:
		v.yep = _merge_yep(item.get("yep", {}), c[5], c[6])
	return v


## 条件里的「要有」：数字是学会的技能号，"e底号" 是身上装着这件（法宝、武器），"weapon:底号"／"armor:底号" 写明类别。
## T579：武器、防具各是一张表，底号会撞（斩月 67 与同底号的鞋、布袋、护手、盾）："e底号" 按 gear 表里这个底号登记的类别比，
## 只认那一类；表里两类都有或都没有（发行包没表）时退回只比底号（数据校验要求两类都有的写明类别）
static func owns(u, key) -> bool:
	if not (u is XActor):
		return false
	if key is String and key.begins_with("e"):
		if _need_gear.is_empty():
			data()
		var gk := str(_need_gear.get(key, ""))
		if gk != "":
			return u.equip_list().any(func(e): return gear_key(e) == gk)
		var base := int(key.substr(1))
		return u.equip_list().any(func(e): return int(e.get("base", e.get("id", 0))) == base)
	if key is String and (key.begins_with("weapon:") or key.begins_with("armor:")):
		return u.equip_list().any(func(e): return gear_key(e) == key)
	return u.skill_ids.has(int(key))


## rate_with {要有: 几率} 取最大、rate_add_with {要有: 加} 累加
static func _rate(u, r: Dictionary) -> float:
	var rate := float(r.get("rate", 0.0))
	for k in r.get("rate_with", {}):
		if owns(u, k):
			rate = maxf(rate, float(r.rate_with[k]))
	for k in r.get("rate_add_with", {}):
		if owns(u, k):
			rate += float(r.rate_add_with[k])
	return rate


# ---- 状态记录 ----

static func has_state(id: int) -> bool:
	data()
	return _states.has(id)


## XDB.rec("States") 包装：天启篇存档里换成改写后的状态（减益、领域按比例写）
static func rec_state(id: int, base: Dictionary) -> Dictionary:
	if base.is_empty() or not has_state(id) or not cards_on():
		return base
	var hit = _state_recs.get(id)
	if hit is Array and is_same(hit[0], base) and bool(hit[1]) == YEP_RECOMPUTE:
		return hit[2]
	var sp: Dictionary = _states[id]
	var r: Dictionary = base.duplicate(true)
	if sp.has("name"):  # T566：改写表的名字进运行时记录（原版名带旧数值、带 BOM 或为空，空名在状态窗整条被滤掉）
		r.name = str(sp.name)
	if sp.has("icon"):  # T925：状态图标号（六道神环图标）
		r.iconIndex = int(sp.icon)
	if sp.has("state_kind"):  # T566：状态窗页签按改写表显式指定（持续火伤、承伤上升、输出下降进「异常」），见 XSideStatus.state_kind
		r.tianqiKind = str(sp.state_kind)
	var note := _note_edit(str(r.get("note", "")), sp)
	note += str(sp.get("note_add", ""))
	if sp.has("state_note") and sp.get("dot") is Dictionary:  # T870＋T892：持续伤害副属性折算直接乘进状态说明系数
		var folded_sn := XTianqiBase.fold_dot_note(str(sp.state_note), str(sp.dot.get("stat", "atk")))
		if folded_sn != str(sp.state_note):
			sp = sp.duplicate()
			sp.state_note = folded_sn
	if sp.has("state_note"):
		var sn_re := RegEx.create_from_string("(?s)<StateNote>.*?</StateNote>")
		if sp.get("state_note_append", true) and str(sp.state_note) != "" and sn_re.search(note) == null:  # T566：原记录没有 <StateNote> 的补一段，否则说明进不了运行时记录（默认补；写 state_note_append: false 才不补）
			note += "\n<StateNote>\n%s\n</StateNote>" % str(sp.state_note)
		else:
			note = sn_re.sub(note, "<StateNote>\n%s\n</StateNote>" % str(sp.state_note))
	r.note = note
	r.meta = parse_meta(note)
	if YEP_RECOMPUTE:
		var ny := parse_yep(note)
		if ny.is_empty():
			r.erase("yep")
		else:
			r.yep = ny
	if sp.has("traits"):
		r.traits = (sp.traits as Array).duplicate(true)
	for t in sp.get("traits_add", []):
		r.traits.append((t as Dictionary).duplicate())
	if sp.has("turns"):
		r.minTurns = int(sp.turns)
		r.maxTurns = int(sp.turns)
	if sp.has("auto"):  # 解除时机（0 不自动、1 行动结束、2 回合结束）：原版「整场」的状态改成按回合
		r.autoRemovalTiming = int(sp.auto)
	if sp.has("restriction"):  # 行动限制（0 无；T849 剑*坏原版带强制普攻，改成只压回复）
		r.restriction = int(sp.restriction)
	if sp.has("restrict_remove"):  # T644（小A 核 P2-4）：受控（眩晕、混乱等 restriction>0）时去掉（removeByRestriction，蓄焰这类准备状态被打断）
		r.removeByRestriction = bool(sp.restrict_remove)
	if sp.has("battle_end"):  # 战斗结束是否移除（T263 R1：命运-火5 1485 原版跨战残留，天启篇改成战斗结束移除）
		r.removeAtBattleEnd = bool(sp.battle_end)
	if sp.get("dot_remove", false):  # 固定量的持续伤害／回复改成按比例（traits 里的再生率），原来的公式去掉
		r.erase("dot")
	var er = sp.get("effects_remove", false)
	if er is Array:  # T528（沿用 T524 方案）：只去掉这些阶段（如 ["confirm"]：贝吉特超赛去掉确认阶段 ×k，换装外观、移除效果照留）
		if r.get("effects") is Array:
			r.effects = (r.effects as Array).filter(func(e): return not (e is Dictionary and str(e.get("phase", "")) in er))
	elif er:  # 状态脚本（Custom Apply／Regenerate…）整段去掉，改用下面的 dot（曹操霸道真气）
		r.erase("effects")
	if bool(sp.get("end_down", false)) and r.get("effects") is Array:  # T908：移除脚本里的「加阵亡」去掉（还原外观照留），改到战斗结束时结算
		for e in r.effects:
			if e is Dictionary and str(e.get("phase", "")) == "remove" and int(e.get("addState", 0)) == 1:
				e.erase("addState")
	if sp.has("revive") and r.get("effects") is Array:  # 自动复活（rules3 的 revive 块）：rate 回血比例（不再回满魔法、TP）、chance 几率、once 复活后自己去掉（每场一次）
		var rv: Dictionary = sp.revive
		for e in r.effects:
			if not (e is Dictionary) or str(e.get("op", "")) != "revive":
				continue
			var steps: Array = []
			var removed := false
			for st in e.steps:
				if str(st.get("do", "")) == "gain" and str(st.get("resource", "")) in ["mp", "tp"] and rv.has("rate"):
					continue
				if str(st.get("do", "")) == "gain" and str(st.get("resource", "")) == "hp" and rv.has("rate") and not st.has("amount"):
					st.rate = float(rv.rate)
					st.round = "floor"
				removed = removed or str(st.get("do", "")) == "remove_self"
				steps.append(st)
			if bool(rv.get("once", false)) and not removed:
				steps.push_front({"do": "remove_self"})
			if rv.has("add_state"):  # T848：复活后再给自己挂状态 {state, need}（小明佛门法宝：涅槃后 2 回合伤害 +20%）
				steps.append({"do": "add_state", "id": int(rv.add_state.state), "need": rv.add_state.need})
			e.steps = steps
			if rv.has("chance"):
				if str(e.cond.get("kind", "")) == "down_each" and REVIVE_SINGLE_ROLL:  # T570：原版倒下时 hp≤0、isDead 各掷一次，30% 实为约 51%；天启篇改成每次倒下掷一次
					e.cond = {"kind": "down", "below": float(rv.chance), "once_per_fall": true, "state": id}
				elif str(e.cond.get("kind", "")) == "down_each":
					e.cond.above = 1.0 - float(rv.chance)
				elif str(e.cond.get("kind", "")) == "down":
					e.cond.below = float(rv.chance)
	if sp.has("effect_nums") and r.get("effects") is Array and EFFECT_NUMS:  # T570：预编译效果里的数改成设计值（note_sub 只改备注，不进结算）
		for pair in sp.effect_nums:
			_effect_num(r.effects, float(pair[0]), float(pair[1]))
	if sp.get("effect_floor_hp_gain", false) and r.get("effects") is Array and EFFECT_NUMS:  # T570：按比例回血向下取整（2554 mhp×0.3）
		_floor_hp_gain(r.effects)
	if sp.has("dot"):  # 层数持续伤害：XExtDot 遇到 kind＝tianqi 时读 dot_value
		var d: Dictionary = (sp.dot as Dictionary).duplicate(true)
		d.kind = "tianqi"
		d.state = id
		r.dot = d
	if sp.has("hit_extra_pct"):  # T411：攻击命中时按本次实际 HP 伤害整数 % 追加扣血（走 establish 阶段与 r.extra／r.hit_extra；原版 2530～2537 闭合标签笔误导致 effects 为空）
		var effs: Array = (r.get("effects", []) as Array).duplicate(true) if r.get("effects") is Array else []
		var ex := {"phase": "establish", "op": "hit_extra_pct", "pct": int(sp.hit_extra_pct)}
		if HIT_EXTRA_BURST and int(sp.get("hit_extra_every", 0)) > 0:  # T862：同一目标每吃满 every 段，这一段再追加 burst%
			ex.every = int(sp.hit_extra_every)
			ex.burst = int(sp.get("hit_extra_burst", 0))
			ex.state = id
		effs.append(ex)
		r.effects = effs
	_state_recs[id] = [base, YEP_RECOMPUTE, r]
	return r


## T570 回退开关：false 回到 T570 之前（down_each 两次掷骰约 51%；effect_nums／effect_floor_hp_gain 不改预编译效果）
static var REVIVE_SINGLE_ROLL := true
static var EFFECT_NUMS := true
## T570 R1 回退开关：false＝绯红之夜只在开战（Battle 阶段）发次数，施法挂上／续上不补发
static var CAST_GRANT := true


## T570 R1：状态表 cast_grant＝true——这条状态在行动里被挂上（含已有时续上）就把它 Battle 阶段 set_variable 的那个变量至少置成该值。
## 2560 绯红之夜：次数存在变量里（新源 1597），原版只在 Battle 阶段（开战）初始化，普通闪躲当场施放给不了保护、用完同场续施也补不回。
static func state_cast(id: int, source) -> void:
	if source == null or not CAST_GRANT or XState.current == null or not has_state(id) or not cards_on():
		return
	if not (_states[id] is Dictionary and bool((_states[id] as Dictionary).get("cast_grant", false))):
		return
	var effs = XDB.rec("States", id).get("effects")
	if not effs is Array:
		return
	for e in effs:
		if e is Dictionary and str(e.get("phase", "")) == "battle" and str(e.get("op", "")) == "set_variable" and XStateEffects._variable_writable(int(e.id)):
			XState.current.set_variable(int(e.id), maxf(XState.current.variable(int(e.id)), float(e.value)))


## effects 里（含 fixed／fixed2 各份程序）值等于 old 的数字字面量换成 new；顶层 op（set_variable 之类）的 value 同理
static func _effect_num(node, old: float, new: float) -> void:
	if node is Dictionary:
		if node.has("value") and (node.value is float or node.value is int) and is_equal_approx(float(node.value), old) \
				and (str(node.get("op", "")) == "literal" or node.has("phase")):
			node.value = new
		for k in node:
			if node[k] is Dictionary or node[k] is Array:
				_effect_num(node[k], old, new)
	elif node is Array:
		for x in node:
			_effect_num(x, old, new)


## 效果程序里 gain hp 的数额包一层 Math.floor（已包的不重复包）
static func _floor_hp_gain(node) -> void:
	if node is Dictionary:
		if str(node.get("op", "")) == "gain" and str(node.get("resource", "")) == "hp" and node.get("amount") is Dictionary \
				and not (str(node.amount.get("op", "")) == "math" and str(node.amount.get("name", "")) == "floor"):
			node.amount = {"op": "math", "pos": int(node.amount.get("pos", 0)), "name": "floor", "args": [node.amount]}
		for k in node:
			if node[k] is Dictionary or node[k] is Array:
				_floor_hp_gain(node[k])
	elif node is Array:
		for x in node:
			_floor_hp_gain(x)


## T838 R1（P2-1）：状态页「掌握」、新旧人物图鉴列的武器／防具类型。启封档在职业特性后面并上角色本体视图里职业没有的（五条悟的法杖），
## 跟 XActor.can_equip 看的来源一致；base＝职业特性，西游档原样返回（首句 return base 供发行空壳规则 2 照搬）
static func mastery_traits(a, base: Array) -> Array:
	if not XTextFix.tq_on():
		return base
	var out := base.duplicate()
	for t in actor_trait_obj(a, a.data()).get("traits", []):
		if int(t.code) in [51, 52] and not out.any(func(x): return int(x.code) == int(t.code) and int(x.dataId) == int(t.dataId)):
			out.append(t)
	return out


## 图鉴没有现成角色对象，按号拿一个只用来看特性的
static func book_mastery_traits(id: int, class_id: int, base: Array) -> Array:
	if not XTextFix.tq_on():
		return base
	var probe := XActor.new()
	probe.actor_id = id
	probe.class_id = class_id
	return mastery_traits(probe, base)


## T411：角色本体（Actors.json）特性清理——actors.<id>.traits_remove [[code, dataId]…] 只在天启篇卡开着时生效，西游档原样返回 base（首句 return base 供发行空壳规则 2 照搬）
static var _novice_cache := []


static func _novice_base(base: Dictionary, add: Array) -> Dictionary:
	if _novice_cache.size() != 2 or not is_same(_novice_cache[0], base):
		var out := base.duplicate(false)
		out.traits = (base.get("traits", []) as Array) + add
		_novice_cache = [base, out]
	return _novice_cache[1]


static func actor_trait_obj(a, base: Dictionary) -> Dictionary:
	if not (a is XActor) or base.is_empty():
		return base
	var id := int(a.actor_id)
	var staff: bool = id == XGojo.ACTOR and a.class_id == XGojo.CLASS and XGojo.ENABLED and XGojo.STAFF and XTextFix.tq_on()
	var row = data().get("actors", {}).get(str(id), {}) if ACTOR_TRAITS_STRIP and cards_on() else {}
	var rem = row.get("traits_remove", []) if row is Dictionary else []
	var tset = row.get("traits_set", []) if row is Dictionary else []  # T838：[[code, dataId, 新值]]，把本体这一条特性的值换掉（诛仙物攻 ×3→×1.6）
	var tadd = row.get("traits_add", []) if row is Dictionary else []  # T871：[[code, dataId, 值]]，本体没有就补一条（天海麒麟星能拿法杖）
	var novice := XTianqiReid.novice_traits(a)  # T915 初心：能拿任何类型的武器
	if not novice.is_empty():
		base = _novice_base(base, novice)
	if not staff and (not rem is Array or (rem as Array).is_empty()) and (not tset is Array or (tset as Array).is_empty()) and (not tadd is Array or (tadd as Array).is_empty()):
		return base
	var hit = _actor_trait_cache.get(id)
	if hit is Array and is_same(hit[0], base) and bool(hit[2]) == staff:
		return hit[1]
	var out: Dictionary = base.duplicate(false)
	var traits: Array = (base.get("traits", []) as Array).duplicate(true) if base.get("traits") is Array else []
	for e in (rem if rem is Array else []):
		traits = traits.filter(func(t): return not (int(t.get("code", -1)) == int(e[0]) and int(t.get("dataId", -1)) == int(e[1])))
	for e in (tset if tset is Array else []):
		for t in traits:
			if int(t.get("code", -1)) == int(e[0]) and int(t.get("dataId", -1)) == int(e[1]):
				t.value = float(e[2])
	for e in (tadd if tadd is Array else []):
		if not traits.any(func(t): return int(t.get("code", -1)) == int(e[0]) and int(t.get("dataId", -1)) == int(e[1])):
			traits.append({"code": int(e[0]), "dataId": int(e[1]), "value": float(e[2])})
	if staff:
		traits.append(XGojo.STAFF_TRAIT)  # D471：装备、商店预览、发装统一读武器类型特性
	out.traits = traits
	_actor_trait_cache[id] = [base, out, staff]
	return out


## 状态缓存的键：被改写的状态在天启篇存档里用负号，免得和原版档的缓存混用
static func state_key(id: int) -> int:
	return -id if (has_state(id) and cards_on()) or (XTianqiGeneralBooks.has_state(id) and XTianqiGeneralBooks.on()) else id


## 说明行：desc 换掉全部「\c[1]」开头的效果行，header 改表头（冷却时间、对象…）的值；样式照原来第一行
static func _rewrite_desc(note: String, sp: Dictionary) -> String:
	var style := " size=18 color=rgba(255,255,255,1) line=false align=0"
	var m := RegEx.create_from_string("<pos=APs text=[^>]*?( size=[^>]*)>").search(note)
	if m != null:
		style = m.get_string(1)
	for key in sp.get("header", {}):
		var hits := RegEx.create_from_string("<pos=APs text=%s([：:])[^>]*?( size=[^>]*)>" % str(key)).search_all(note)  # T658：原备注多是全角冒号，半角、全角都认，原样保留
		for k in range(hits.size() - 1, -1, -1):  # 从后往前换，位置不乱；不用 $1 写回（$1 后面跟数字会被当成第 N 组）
			var h := hits[k]
			note = note.substr(0, h.get_start()) + "<pos=APs text=%s%s%s%s>" % [key, h.get_string(1), sp.header[key], h.get_string(2)] + note.substr(h.get_end())
	if sp.has("desc"):
		note = RegEx.create_from_string("<pos=APs text=\\\\c\\[1\\][^>]*>").sub(note, "", true)
		for line in sp.desc:
			note += "\n<pos=APs text=\\c[1]%s%s>" % [str(line), style]
	return note


## MV DataManager.extractMetadata：<键:值> → 值，<键> → true
static func parse_meta(note: String) -> Dictionary:
	var out := {}
	for m in RegEx.create_from_string("<([^<>:]+)(:?)([^>]*)>").search_all(note):
		out[m.get_string(1)] = m.get_string(3) if m.get_string(2) == ":" else true
	return out


static var _yep_c1 := RegEx.create_from_string("(?i)<ELEMENT AMPLIFY (\\d+): ([+\\-]\\d+(?:\\.\\d+)?)[%％]>")
static var _yep_c2 := RegEx.create_from_string("(?i)<ELEMENT AMPLIFY ([^:>]+): ([+\\-]\\d+(?:\\.\\d+)?)[%％]>")
static var _yep_cn1 := RegEx.create_from_string("(?i)<ELEMENT AMPLIFY (\\d+): ([+\\-]\\d+(?:\\.\\d+)?)>")
static var _yep_cn2 := RegEx.create_from_string("(?i)<ELEMENT AMPLIFY ([^:>]+): ([+\\-]\\d+(?:\\.\\d+)?)>")
static var _yep_c3 := RegEx.create_from_string("(?i)<ELEMENT MAGNIFY (\\d+): ([+\\-]\\d+(?:\\.\\d+)?)[%％]>")
static var _yep_c4 := RegEx.create_from_string("(?i)<ELEMENT MAGNIFY ([^:>]+): ([+\\-]\\d+(?:\\.\\d+)?)[%％]>")
static var _yep_rf1 := RegEx.create_from_string("(?i)<ELEMENT REFLECT (\\d+): ([+\\-]\\d+(?:\\.\\d+)?)[%％]>")
static var _yep_rf2 := RegEx.create_from_string("(?i)<ELEMENT REFLECT ([^:>]+): ([+\\-]\\d+(?:\\.\\d+)?)[%％]>")
static var _yep_crit := RegEx.create_from_string("(?i)<CRITICAL MULTIPLIER: ([+\\-]\\d+)[%％]>")
static var _yep_m1 := RegEx.create_from_string("(?i)<MULTIPLE ELEMENTS:[ ]*(\\d+(?:\\s*,\\s*\\d+)*)>")
static var _yep_m2 := RegEx.create_from_string("(?i)<MULTIPLE ELEMENTS: (\\d+) (?:THROUGH|to) (\\d+)>")
static var _yep_digits := RegEx.create_from_string("\\d+")


static func _elem_id_of(name: String) -> int:
	if _elem_name_ids.is_empty():
		var els = XDB.system().get("elements", [])
		if els is Array:
			for i in range(1, els.size()):
				var s := str(els[i]).to_upper().strip_edges()
				if s != "":
					_elem_name_ids[s] = i
	return int(_elem_name_ids.get(name.to_upper().strip_edges(), 0))


## T952：改写表把几个 <Element Amplify> 写在同一行，按行只认得到第一个（18 个状态只加了物理或火焰）。true＝每个标签单独读；false＝回到只认第一个
static var YEP_ALL_TAGS := true


## T451：解析 YEP_ElementCore / YEP_X_CriticalControl 备注标签（单个标签的写法与 xiyou_export.py parse_yep 同口径；原表没有一行写几个的）
static func parse_yep(note: String) -> Dictionary:
	var amp := {}
	var ampn := {}
	var mag := {}
	var reflect := {}
	var crit := 0.0
	var multi := []
	for raw_line in (note.replace("<", "\n<") if YEP_ALL_TAGS else note).split("\n"):
		var line := raw_line.strip_edges(false, true)
		var m := _yep_c1.search(line)
		if m != null:
			var k := m.get_string(1)
			amp[k] = float(amp.get(k, 0.0)) + float(m.get_string(2)) * 0.01
		else:
			m = _yep_c2.search(line)
			if m != null:
				var eid := _elem_id_of(m.get_string(1))
				if eid > 0:
					var k := str(eid)
					amp[k] = float(amp.get(k, 0.0)) + float(m.get_string(2)) * 0.01
			else:
				m = _yep_cn1.search(line)
				if m != null:
					var k := m.get_string(1)
					ampn[k] = float(ampn.get(k, 0.0)) + float(m.get_string(2))
				else:
					m = _yep_cn2.search(line)
					if m != null:
						var eid := _elem_id_of(m.get_string(1))
						if eid > 0:
							var k := str(eid)
							ampn[k] = float(ampn.get(k, 0.0)) + float(m.get_string(2))
					else:
						m = _yep_c3.search(line)
						if m != null:
							mag[m.get_string(1)] = float(m.get_string(2)) * 0.01
						else:
							m = _yep_c4.search(line)
							if m != null:
								var eid := _elem_id_of(m.get_string(1))
								if eid > 0:
									mag[str(eid)] = float(m.get_string(2)) * 0.01
		m = _yep_rf1.search(line)
		if m != null:
			reflect[m.get_string(1)] = float(m.get_string(2)) * 0.01
		else:
			m = _yep_rf2.search(line)
			if m != null:
				var eid := _elem_id_of(m.get_string(1))
				if eid > 0:
					reflect[str(eid)] = float(m.get_string(2)) * 0.01
		m = _yep_crit.search(line)
		if m != null:
			crit = float(m.get_string(1)) * 0.01
		m = _yep_m2.search(line)
		if m != null:
			for x in range(int(m.get_string(1)), int(m.get_string(2)) + 1):
				multi.append(x)
		else:
			m = _yep_m1.search(line)
			if m != null:
				for dm in _yep_digits.search_all(m.get_string(1)):
					multi.append(int(dm.get_string(0)))
	var out := {}
	if not amp.is_empty():
		out["elementAmplify"] = amp
	if not ampn.is_empty():
		out["elementAmplifyN"] = ampn
	if not mag.is_empty():
		out["elementMagnify"] = mag
	if not reflect.is_empty():
		out["elementReflect"] = reflect
	if crit != 0.0:
		out["critMultBonus"] = crit
	if not multi.is_empty():
		out["multipleElements"] = multi
	return out


## gear_view 合并 yep：只把装备自身 note 变更导致的差值套到 item.yep 上，完整保留宝珠／强化等实例增量
static func _merge_yep(src_yep, raw_yep: Dictionary, new_yep: Dictionary) -> Dictionary:
	var out: Dictionary = (src_yep as Dictionary).duplicate(true) if src_yep is Dictionary else {}
	for field in ["elementAmplify", "elementAmplifyN"]:
		var cur: Dictionary = out.get(field, {}) if out.get(field) is Dictionary else {}
		var raw_m: Dictionary = raw_yep.get(field, {}) if raw_yep.get(field) is Dictionary else {}
		var new_m: Dictionary = new_yep.get(field, {}) if new_yep.get(field) is Dictionary else {}
		if cur.is_empty() and raw_m.is_empty() and new_m.is_empty():
			continue
		var keys := {}
		for k in cur: keys[str(k)] = true
		for k in raw_m: keys[str(k)] = true
		for k in new_m: keys[str(k)] = true
		var merged := {}
		for k in keys:
			var extra := float(cur.get(k, 0.0)) - float(raw_m.get(k, 0.0))
			var val := float(new_m.get(k, 0.0)) + extra
			if absf(val) >= 1e-9:
				merged[k] = val
		if merged.is_empty():
			out.erase(field)
		else:
			out[field] = merged
	for field in ["elementMagnify", "elementReflect", "critMultBonus", "multipleElements"]:
		if raw_yep.get(field) != new_yep.get(field):
			if new_yep.has(field):
				out[field] = new_yep[field].duplicate(true) if (new_yep[field] is Dictionary or new_yep[field] is Array) else new_yep[field]
			else:
				out.erase(field)
	return out


static func _num(v: float) -> String:
	return str(int(v)) if v == floorf(v) else str(v)


# ---- 伤害公式 ----

static var _cur_skill := 0  # 正在算的技能号（条件里的 skills 过滤用）

## 等级缩放：1 级 level1_ratio，满级 1；角色以外按满级
static func level_scale(a) -> float:
	if not a is XActor:
		return 1.0
	var r := rules()
	var top := float(r.get("level_max", 99))
	var lo := float(r.get("level1_ratio", 0.5))
	var t := clampf((float(a.level) - 1.0) / maxf(1.0, top - 1.0), 0.0, 1.0)
	return lo + (1.0 - lo) * t


## T549 R2 P2-6：改写行 damage.flat（固定真实伤害）——结算出口直接定成这个数，不吃属性、防御、暴击、状态与词条倍率。
## 只认天启篇改写后的记录（公式是本模块的）；敌人拿的原记录（XDB.foe_skill）、西游档都不动。FLAT_FINAL 关掉回到只在公式里给固定值。
static var FLAT_FINAL := true


static func flat_final(skill: Dictionary, value: float) -> float:
	if not FLAT_FINAL or not str(skill.get("damage", {}).get("formula", "")).begins_with("XTianqiSkills.formula("):
		return value
	var d: Dictionary = spec(int(skill.get("id", 0))).get("damage", {})
	if not d.has("flat"):
		return value
	return -float(d.flat) if value < 0.0 else float(d.flat)


## 模块公式（XFormulaExecution 分派）：伤害为正，回复为负
static func formula(a, b, item: Dictionary) -> float:
	var prev := _cur_skill  # 求完复原（T281 核查 P3-2）：AI 选招试算几百招，不能把「正在算的技能号」留给后面的条件判断
	var v := _formula(a, b, item)
	_cur_skill = prev
	return v


## T553（事项82 甲，Kyo 11-26）：天启篇我方 1 号普攻＝物攻 ×1 × 等级缩放（同改写表里「普攻 1.0」的口径，稿 v0.2 第 29 行），
## 走同一条 _formula（角色条件、单段上限、弱者词条一起吃）。敌人、心魔复制（影·原招换了号）、疫囊扩散不是角色或不是 1 号，照原版 a.atk*4。
## 不写进 skill_rework.json：1 号敌我共用，按号改写记录会连敌人一起改（T552 报告第二节 5）。表里将来有了 "1" 就让表接管。
## 回退：ATTACK1 = false（我方普攻回原版 a.atk*4）。
static var ATTACK1 := true
const ATTACK1_SPEC := {"kind": "普攻", "damage": {"coef": 1.0, "stats": {"atk": 1}}}
const ATTACK1_MAG_SPEC := {"kind": "普攻", "damage": {"coef": 1.0, "stats": {"mat": 1}}}  # T881：魔攻高的人，XTianqiAttackLine.typed


## T565（T553 核查 P2-2）：只认技能记录（带 stypeId）；同号 1 的道具（小治疗药水）照原版公式。
static func attack1_applies(item: Dictionary, a) -> bool:
	return bool(item.get("_t863_dawn", false)) and a is XActor and cards_on() or ATTACK1 and int(item.get("id", 0)) == 1 and item.has("stypeId") and a is XActor and cards_on() and not has(1)


static func attack1_formula(a, b, item: Dictionary) -> float:
	var prev := _cur_skill
	var v := _formula(a, b, item, XTianqiAttackLine.DAWN_SPEC if item.has("_t863_dawn") else ATTACK1_MAG_SPEC if item.has(XTianqiAttackLine.MAG_KEY) else attack1_spec(a))
	_cur_skill = prev
	return v


## T644（T628 K-D）：角色行 attack1 给这名角色单独的 1 号普攻规格（徐凤年普攻进常规档）；没写的照 ATTACK1_SPEC。
## 只在 attack1_applies（cards_on）之后读；表里的 attack1 只写在 tune.T644 里，关 XTianqiBase.TUNE_T644＋reload_table() 回物攻×1
static func attack1_spec(a) -> Dictionary:
	if a is XActor:
		var ov = data().get("actors", {}).get(str(int(a.actor_id)), {}).get("attack1")
		if ov is Dictionary and not (ov as Dictionary).is_empty():
			return ov
	return ATTACK1_SPEC


## 1 号普攻（或被破晓压成一段的替换普攻，T863）按哪几项属性算，主属性判定用
static func attack1_damage(item: Dictionary) -> Dictionary:
	return XTianqiAttackLine.DAWN_SPEC.damage if item.has("_t863_dawn") else ATTACK1_MAG_SPEC.damage if item.has(XTianqiAttackLine.MAG_KEY) else ATTACK1_SPEC.damage


static func _formula(a, b, item: Dictionary, sp_override: Dictionary = {}) -> float:
	var sp := sp_override if not sp_override.is_empty() else XTianqiWeakB1C.spec_of(a, item)  # 弱者专属词条卡 1C（T857）：换了形态的招用换过的系数，其余就是 spec(id)
	var kind := int(item.get("damage", {}).get("type", 1))
	if sp.has("heal"):
		var h: Dictionary = sp.heal
		if item.get(XTianqiWeakAffix.SHAPE, {}).has("heal_pct"):  # 弱者专属词条 虎姐「返场」（T911）：这一次说唱回最大生命的整数百分比
			h = {"mhp_pct": int(item[XTianqiWeakAffix.SHAPE].heal_pct) / 100.0}
		var pct := float(h.get("mhp_pct", 0.0))
		for k in h.get("mhp_pct_with", {}):  # T941：带着这件治疗比例提到这个数（小白龙鸣贝：生命之水全体那一次 5% → 10%）
			if owns(a, k):
				pct = maxf(pct, float(h.mhp_pct_with[k]))
		var v := float(b.mhp) * pct + float(b.mmp) * float(h.get("mmp_pct", 0.0))
		return -v if kind in [3, 4] else v
	var d: Dictionary = sp.get("damage", {})
	_cur_skill = int(item.get("id", 0))
	if d.has("flat"):  # T549 R2 P2-6：固定伤害（凌厉长鞭打队友 100 点），不吃属性、等级、条件倍率；行上另写不暴击、无波动、无属性、必中
		return -float(d.flat) if kind in [3, 4] else float(d.flat)
	var base := 0.0
	var stats: Dictionary = d.get("stats", {"atk": 1})
	var wp := XTianqiWeakAffix.proj_of(a, _cur_skill)  # 天启篇弱者专属词条批 1：本人投影（玛莎换属性、克洛什单体倍率）
	if wp.has("stat_swap"):
		stats = XTianqiWeakAffix.swap_stats(stats, wp.stat_swap)
	var shape: Dictionary = item.get(XTianqiWeakAffix.SHAPE, {})  # 天启篇弱者专属词条卡 1B（T856）：这一份招被专属改过形态
	stats = shape.get("stats", stats)
	if XTianqiBase.fold_on(a):
		stats = XTianqiBase.fold_stats(stats)  # T870：敏捷、幸运、对半双攻先折成攻击
	for k in stats:
		base += float(stats[k]) * float(a.param(STATS.find(str(k))))
	if d.has("max_of"):  # 取几项里最高的那项（露丝：物攻、魔攻取高）
		var hi := 0.0
		for k in d.max_of:
			hi = maxf(hi, float(a.param(STATS.find(str(k)))) * XTianqiBase.fold_solo(a, str(k)))  # T870：敏捷、幸运先折成攻击再比高低（疾风丸 1232）
		base += hi
	var coef := float(d.get("coef", 0.0))
	if d.has("sub_coef") and _is_sub(a, b, item):
		coef = float(d.sub_coef)  # T642：全体招主副分算，这一位不是主目标，吃副系数（单段上限按副系数算）
	if wp.has("coef"):
		coef = float(wp.coef)  # 弱者专属词条（T883）：整条系数换成表里的整数（斯盖龙炎 3→2）
	if shape.has("stats"):
		coef = 1.0  # 换掉整条系数：权重直接写在 stats 里
	var shape_mult := int(shape.get("pct", 100)) / 100.0 * float(shape.get("mult", 1.0)) * (XTianqiWeakC2B.weak_mult(shape, b) if shape.has("weak_pct") else 1.0)  # wp.pct 已在 proj_mult 里乘过，这里不再乘
	var v := base * coef * level_scale(a) * follow_scale * XTianqiWeakAffix.proj_mult(wp)
	if NATIVE_COUNTER and a is XActor and a.has_meta("xtq_cnext_on") and follow_scale == 1.0:
		v *= float(a.get_meta("xtq_cnext_on"))  # 牛马之魂：反击后下一招（不含追加、反击本身）
	var hit_cap := XTianqiBase.single_hit_cap(a, _cur_skill)  # 期四：单段有效系数上限（总开关关着 0，不封；T641 传 _cur_skill 过渡识别待拆名单）
	var eff := coef * (hit_weight(d) if hit_cap > 0.0 else 1.0) * XTianqiWeakAffix.proj_mult(wp)  # 口径同 天启篇数据校验.py single_hit_effective（专属倍率也算进单段上限）
	v *= shape_mult
	eff *= shape_mult
	for c in d.get("conds", []):
		if XTianqiWeakAffix.drops_cond(wp, c):
			continue  # 弱者专属词条（T855）拿走的加成：签弟的忏悔次数
		var m := _cond(c, a, b) if shape.is_empty() else XTianqiWeakAffix.shaped_cond(shape, c, a, b)
		v *= m
		eff *= m
	if a is XActor:
		for c in data().get("actors", {}).get(str(int(a.actor_id)), {}).get("conds", []):
			if XTianqiWeakAffix.drops_cond(wp, c) or XTianqiWeakAffix.drops_cond(shape, c):
				continue  # 同上：布兰博的群山崩殒、娜莎的神雷落九天（T882）
			var m2 := _cond(c, a, b)
			v *= m2
			if not CAP_DECOUPLE_POOL or c.has("skills"):  # T641（T628 K-A）：伤池（无 skills 过滤）只乘伤害 v、不乘 eff
				eff *= m2
	var hits_cap := cap_hits(d, item)
	if hit_cap > 0.0 and eff > hit_cap * hits_cap:  # T192：卡上写合计、模块再按段分的（cap_hits），按每段封；T502 R2：屠苏分段技按实际段数封
		v *= hit_cap * hits_cap / eff  # 卡面系数×条件全中后超过上限：压回上限（数据校验已按上限拆段，这里只兜底）
	var wpct := XTianqiWeakAffix.dmg_pct(a, _cur_skill)  # 天启篇弱者专属词条批 2：波风水门第一次飞雷神这一根 −30%（整数百分比）
	if wpct != 100:
		v *= wpct / 100.0
	if not _force_cut.is_empty() and is_same(_force_cut.user, a) and int(_force_cut.skill) == _cur_skill:
		v *= int(_force_cut.pct) / 100.0  # T870：连放牌带出来的这一招打折（整数百分比）
	v *= XTianqiGearBookFx.recast_formula_mult(item)  # T962：装备／被动再释放副本倍率（仅副本生效）
	v = maxf(0.0, v)
	return -v if kind in [3, 4] else v


# ---- 连放牌打折（T870，祈求者民工三连、钢琴卡）----
## 技能行 force_cut {ce, pct}：这张牌预约的公共事件 ce 里，339 强制放出来的招伤害 ×pct%。只认本人、只认正在放的那一招；
## 手动放同一招、别的公共事件和暴击追加排进来的强制行动都不进。XBattleLogic._force_action 前后各调一次
static var _force_cut := {}


static func force_cut_begin(logic, u, skill_id: int) -> void:
	_force_cut = {}
	if not (u is XActor) or logic._runner == null or not logic._runner.has_meta("common_event") or not cards_on():
		return
	var ce := int(logic._runner.get_meta("common_event"))
	for k in data().get("tune", {}).get("T870F", {}).get("skills", {}):
		var sp := spec(int(k))  # 开关关着时叠层没进表，这里没有 force_cut
		if sp.has("force_cut") and int(sp.force_cut.ce) == ce and int(sp.get("actor", 0)) == int(u.actor_id):
			_force_cut = {"user": u, "skill": skill_id, "pct": int(sp.force_cut.pct)}
			return


## T871：这招被强制带出来时不扣魔法（一株莲 7303 倒下自动放）；手动放照扣。回退：TUNE_T871
static func forced_free(logic, skill: Dictionary) -> bool:
	return XTianqiBase.TUNE_T871 and XTianqi.active(logic.state) and bool(spec(int(skill.get("id", 0))).get("forced_free", false))


static func force_cut_end() -> void:
	_force_cut = {}


# ---- 全体招主副分算（T642：T628 v1.1 第一节 1.2「全体招两种写法」、第六节第 8 件 (a)，Kyo 12-01 全按推荐）----
## 技能行 damage.sub_coef：对全体敌人（scope 2）的招，coef 只给主目标，其余每个敌人按 sub_coef 算（属性、条件、等级缩放、单段上限同一口径，
## 只换系数）。没写 sub_coef 的全体招照旧每个敌人同一系数、不选主目标。
## 主目标怎么定（main_of）：
## - 玩家手动：BattleScene._pick_target 点一名敌人（闪红，同妖族猎物），点的那位作为行动目标（chosen）传进 execute；
## - 我方智能 AI：XSmartAI.score_candidate 按「这一位吃主伤比吃副伤多出来的收益」挑最大的，同样作 chosen；
## - 敌人：照单体招的点名（XBattleLogic._random_target：嘲讽率、烙印仇恨、战商权重都算）；
## - 我方没有指定的（挂机预定、强制行动、追加释放）：main_default（首领优先，再挑主伤预演最高、并列取靠前，同妖族猎物）。
## execute 定好后记在 _mains，act 收尾（clear_main）清掉；没记的（AI 预演、伤害预览）一律按主目标系数算。
## 只在天启篇角色卡开着时生效（cards_on），西游档不进。开关 MAIN_SUB：false 回到旧样（全体同系数＝coef、不选主目标）
static var MAIN_SUB := true
static var _mains := {}  # 行动者 → {技能号: 主目标}
static var _force_sub := false  # sub_ratio 试算副目标用
static var _ignore_mains := false  # sub_ratio／main_default 试算主目标时屏蔽已有 _mains 查表（T643 修 T642 P2-1）


## 这一招（按此刻的记录：scope 已经过投影）要不要分主副
static func splits(skill) -> bool:
	if not MAIN_SUB or not (skill is Dictionary) or not skill.has("stypeId") or int(skill.get("scope", 0)) != 2 or not cards_on():
		return false
	if XTianqiFukong.splits(skill):  # T662：芙空／咩咩子全体大招同走主副分算与选主目标
		return true
	if not str(skill.get("damage", {}).get("formula", "")).begins_with("XTianqiSkills.formula("):
		return false  # T643 修 T642 P2-2：屏蔽同号道具与敌方 foe_skill(actor_only) 原记录
	var d = spec(int(skill.get("id", 0))).get("damage", {})
	return d is Dictionary and d.has("sub_coef") and not d.has("flat")


## 供表外角色模块（XTianqiFukong 等）复用的主副判定
static func is_sub_target(a, b, item: Dictionary) -> bool:
	return _is_sub(a, b, item)


static func _is_sub(a, b, item: Dictionary) -> bool:
	if not MAIN_SUB or int(item.get("scope", 0)) != 2:
		return false
	if _force_sub:
		return true
	if _ignore_mains or a == null:
		return false
	var m = _mains.get(a)
	if m == null:
		var outer = XTusu.outer_subject(a, item)  # T643（T642 P3）：屠苏持武者换人后回溯持武者的 _mains
		if outer != null and not is_same(outer, a):
			m = _mains.get(outer)
	if not (m is Dictionary):
		return false
	var id := int(item.get("id", 0))
	return m.has(id) and not is_same(m[id], b)


## execute 选完目标后调：分主副的招定主目标并记下；返回主目标（不分的返回 null）
static func set_main(logic, u, skill, chosen, targets: Array):
	if u == null or not splits(skill):
		return null
	var t = main_of(logic, u, skill, chosen, targets)
	if t != null:
		if not _mains.has(u):
			_mains[u] = {}
		_mains[u][int(skill.get("id", 0))] = t
	return t


## 主目标：指定的还在目标里就是它；只有一个目标就是它；敌人照单体招点名；我方没指定的按 main_default
static func main_of(logic, u, skill: Dictionary, chosen, targets: Array):
	var list := []
	for t in targets:
		if t is XBattler and t.is_alive() and not list.has(t):
			list.append(t)
	if list.is_empty():
		return null
	if chosen != null and list.has(chosen):
		return chosen
	if list.size() == 1:
		return list[0]
	if not (u is XActor) and logic is XBattleLogic:
		return logic._random_target(list, u, skill)
	return main_default(logic, u, skill, list)


## 我方没指定主目标时：有首领只在首领里挑；再按主目标系数预演伤害取最高、并列取靠前（不取随机数）
static func main_default(logic, u, skill: Dictionary, list: Array):
	var pool := list.filter(func(t): return t is XEnemy and XTianqiCombat.boss_or(t, XZhenqi.is_boss_enemy(t)))
	if pool.is_empty():
		pool = list
	var best = pool[0]
	var score := -INF
	var prev_ign := _ignore_mains
	var prev_f := _force_sub
	_ignore_mains = true
	_force_sub = false
	for t in pool:
		var v := float(XDamage.calculate(skill, u, t, {"preview": true, "vars": logic.vars() if logic is XBattleLogic else []}).get("value", 0.0))
		if v > score:
			best = t
			score = v
	_ignore_mains = prev_ign
	_force_sub = prev_f
	return best


## 已定的主目标（没有＝null；专项、画面读）
static func main_target(u, skill_id: int):
	if u == null or not _mains.has(u):
		return null
	return (_mains[u] as Dictionary).get(skill_id)


## 追加释放（_cast）的全体招也分主副：同一次行动定过主目标且还在目标里就沿用，否则按 main_of 重定
## 返回复原快照，供 _cast_run 收尾还原本次写入的 _mains（T643 修 T642 P2-1）
static func _cast_main(logic, u, cast: Dictionary, targets: Array) -> Dictionary:
	if u == null or not splits(cast):
		return {}
	var cid := int(cast.get("id", 0))
	var had_u := _mains.has(u)
	var had_id := had_u and (_mains[u] as Dictionary).has(cid)
	var prev = (_mains[u] as Dictionary).get(cid) if had_id else null
	var keep = null
	if had_u:
		for t in (_mains[u] as Dictionary).values():
			if targets.has(t) and t is XBattler and t.is_alive():
				keep = t
				break
	if set_main(logic, u, cast, keep, targets) == null:
		return {}
	return {"u": u, "id": cid, "had_u": had_u, "had_id": had_id, "prev": prev}


static func _cast_main_restore(snap: Dictionary) -> void:
	if snap.is_empty():
		return
	var u = snap.u
	var cid := int(snap.id)
	if not _mains.has(u):
		return
	var m: Dictionary = _mains[u]
	if bool(snap.had_id):
		m[cid] = snap.prev
	else:
		m.erase(cid)
		if not bool(snap.had_u) and m.is_empty():
			_mains.erase(u)


## act／_forced_run 收尾（追加释放之后）清掉这位行动者记的主目标
static func clear_main(u) -> void:
	_mains.erase(u)


## 副目标伤害 ÷ 主目标伤害（只算模块公式这一层；其余乘区对两者一样）。AI 估分用；不分主副的招为 1
static func sub_ratio(a, b, skill: Dictionary) -> float:
	if not splits(skill):
		return 1.0
	var is_fk := XTianqiFukong.splits(skill)
	var prev := _cur_skill
	var prev_ign := _ignore_mains
	var prev_f := _force_sub
	_ignore_mains = true
	_force_sub = false
	var main_v := absf(XTianqiFukong.formula(a, b, skill) if is_fk else _formula(a, b, skill))
	_force_sub = true
	var sub_v := absf(XTianqiFukong.formula(a, b, skill) if is_fk else _formula(a, b, skill))
	_force_sub = prev_f
	_ignore_mains = prev_ign
	_cur_skill = prev
	if main_v <= 0.0:
		if is_fk:
			return XTianqiFukong.sub_ratio(int(skill.get("id", 0)))
		var d: Dictionary = spec(int(skill.get("id", 0))).get("damage", {})
		return float(d.get("sub_coef", 0.0)) / maxf(0.000001, float(d.get("coef", 1.0)))
	return sub_v / main_v


## T192（D198 A，协调 11-18）：卡上系数是「N 段合计」、由模块代码按段分的技能（流萤天火 5、完全燃烧 9、屠苏贯日 3），damage.cap_hits 写段数，
## 单段上限按「合计÷实际段数」封（formula、K 探针共用这一个；天启篇数据校验.py cap_hits 同口径）。
## T502 R2（修小o 核 P1-1）：屠苏分段武装技仅 60 级起且装备止戈环才拆段，传入技能记录 item 时按 XTusu.segments(item) 实际段数封顶，
## 未满 60 级或未装备止戈环时按 1 段封顶（不放宽到三段额度）。没写的为 1，照旧。
static func cap_hits(d: Dictionary, item: Dictionary = {}) -> float:
	var n := maxf(1.0, float(d.get("cap_hits", 1)))
	if n > 1.0 and not item.is_empty():
		var tkey := XTusu.key_of(item)
		if XTusu.SEGMENTS.has(tkey):
			n = minf(n, float(maxi(1, XTusu.segments(item))))
	return n


## 单段有效系数里的属性权重合计（同 天启篇数据校验.py skill_weight）：生命、魔法上限按标准线折成攻击的 hp_mult／mp_mult 倍；max_of 再加 1
static func hit_weight(d: Dictionary) -> float:
	var l: Dictionary = XTianqiBase.line_data().get("line", {})
	var w := 0.0
	var stats: Dictionary = d.get("stats", {"atk": 1})
	for k in stats:
		var m := 1.0
		if str(k) == "mhp":
			m = float(l.get("hp_mult", 25))
		elif str(k) == "mmp":
			m = float(l.get("mp_mult", 25))
		w += float(stats[k]) * m
	if d.has("max_of"):
		w += 1.0
	return w


## 一条伤害条件成立时的倍率，不成立为 1。
## 累计类（加成按量、有封顶）：var_bonus 变量×per 封顶 cap；target_states 目标异常状态数×per；self_mp_lost 已耗魔法比例×per；self_mp_rate 当前魔法比例×per
static func _cond(c: Dictionary, a, b) -> float:
	if c.has("need_skill") and not owns(a, c.need_skill):
		return 1.0
	if c.has("need") and not owns(a, c.need):
		return 1.0
	if c.has("skills") and not (c.skills as Array).has(float(_cur_skill)) and not (c.skills as Array).has(_cur_skill):
		return 1.0
	var cap := float(c.get("cap", 0.0))
	var per := float(c.get("per", 0.0))
	for k in c.get("cap_with", {}):  # 专属法宝提高封顶（玛莎风息）
		if owns(a, k):
			cap = maxf(cap, float(c.cap_with[k]))
	for k in c.get("per_with", {}):  # 专属法宝提高每层（维利魂骨）
		if owns(a, k):
			per = maxf(per, float(c.per_with[k]))
	match str(c.get("if", "")):
		"reid_samsara":  # T915 轮回者·里德：轮回每层六道 +10%
			return XTianqiReid.samsara_mult(a, _cur_skill)
		"var_bonus":
			var s := XState.current
			var v := float(s.variable(int(c["var"]))) if s != null else 0.0
			v += float(c.get("offset", 0.0))  # offset：变量的起点挪一挪（町甄纯真值原版开局就有 6 点，按稿子从 2 点算）
			for k in c.get("offset_with", {}):  # 带着这件再加（阿语寰怨：开局就有 2 滴仪式之血）
				if owns(a, k):
					v += float(c.offset_with[k])
			return 1.0 + clampf(v * per, 0.0, cap)
		"var_sum":  # 几个变量按权重相加（vars {变量号: 权重}）×per（非天吞剑：十把剑各一个变量）
			var s2 := XState.current
			var v2 := 0.0
			if s2 != null:
				for k in c.get("vars", {}):
					v2 += float(s2.variable(int(k))) * float(c.vars[k])
			return 1.0 + clampf(v2 * per, 0.0, cap)
		"target_hp_lost":  # 目标已损生命比例×per（渡鸦黑翼裁决：最多 +50%）
			return 1.0 + clampf((1.0 - float(b.hp) / maxf(1.0, float(b.mhp))) * per, 0.0, cap)
		"raven_soul":  # 渡鸦灵魂进度（满 15 万为 1）×cap
			return 1.0 + (cap * XRaven.progress(a) + 0.05 * XRaven.tq_over(a)) if XRaven.own(a) else 1.0
		"stat_ratio":  # 自己两项属性之比（num／den）到了 steps [[比, 倍率]…] 里的线取最高一档（黄泉幸运加段：幸运达到物攻一半、等于物攻）
			var r := float(a.param(STATS.find(str(c.num)))) / maxf(1.0, float(a.param(STATS.find(str(c.den)))))
			var m := 1.0
			for st in c.get("steps", []):
				if r >= float(st[0]):
					m = maxf(m, float(st[1]))
			return m
		"stat_floor":  # T268 命运编织者：副属性高于标准线时抬伤害下限（上限不动），这里乘新区间中点÷原中点；浮动在 seg_view 里收窄（见 _floor_lift）
			return float(_floor_lift(a, c, _cur_skill)[0])
		"battle_turn":  # 本场已过的回合数×per（拳一无限超越：每回合 +3%，最多 10 回合；offset_with 带着这件开局就算几层）
			var nt := maxi(0, int(a.get_meta("xtq_turn", 0)) - 1) if a is Object else 0
			for k in c.get("offset_with", {}):
				if owns(a, k):
					nt += int(c.offset_with[k])
			return 1.0 + clampf(nt * per, 0.0, cap)
		"target_states":
			var n := 0
			for id in b.state_ids:
				if XSmartAI.harmful_state(int(id)):
					n += 1
			return 1.0 + clampf(n * per, 0.0, cap)
		"self_mp_lost":
			return 1.0 + clampf((1.0 - float(a.mp) / maxf(1.0, float(a.mmp))) * per, 0.0, cap)
		"self_mp_frac":  # 当前魔法占上限的比例本身当倍率（封顶 cap，缺省 1）：奈叶厄临星爆，配 mp_drain 放完耗光
			return clampf(float(a.mp) / maxf(1.0, float(a.mmp)), 0.0, float(c.get("cap", 1.0)))
		"self_hp_lost":  # 已损生命比例×per（牢大死亡坠机：每 10% +5%，最多 +30%）
			return 1.0 + clampf((1.0 - float(a.hp) / maxf(1.0, float(a.mhp))) * per, 0.0, cap)
		"target_hp_rate":  # 目标当前生命比例×per（南宫恨武痴执念：满血 +20%，随血量线性降到 0）
			return 1.0 + clampf(float(b.hp) / maxf(1.0, float(b.mhp)) * per, 0.0, cap)
		"self_shield":  # 护盾占「满盾」（自身生命上限×full）的比例×cap（钟离岩脊、立希震鼓：护盾满时 +30%）
			return 1.0 + cap * clampf(float(a.shield) / maxf(1.0, float(a.mhp) * float(c.get("full", 0.2))), 0.0, 1.0)
		"self_mp_rate":
			return 1.0 + clampf(float(a.mp) / maxf(1.0, float(a.mmp)) * per, 0.0, cap)
		"skills_learned":  # 学会了列表里的几个技能，每个 +per
			var n := 0
			if a is XActor:
				for id in c.ids:
					if a.skill_ids.has(int(id)):
						n += 1
			return 1.0 + clampf(n * per, 0.0, cap)
		"target_states_in":  # 目标身上有列表里的几种状态，每种 +per（艾瑞塔毁灭弹数诅咒）
			var n := 0
			for id in c.states:
				if b.is_state_affected(int(id)):
					n += 1
			return 1.0 + clampf(n * per, 0.0, cap)
		"target_stack":  # 目标身上某状态的层数（on_hit stack 记的）×per（白晶晶毒爆：每层骨毒 +1.2／3.6）
			var n := int(b.state_data.get("_tq_stack_%d" % int(c.state), 0)) if b.is_state_affected(int(c.state)) else 0
			return 1.0 + clampf(n * per, 0.0, cap)
		"self_states":  # 自己身上状态数（增益减益都算），每个 +per（迪昂狂乱·灭）
			return 1.0 + clampf(float(a.state_ids.size()) * per, 0.0, cap)
		"self_cri_over":  # 暴击率超过 from（缺省 100%）的部分×per（紫霞剑气：每超 10% +3%，最多 +30%）
			return 1.0 + clampf((float(a.cri) - float(c.get("from", 1.0))) * per, 0.0, cap)
		"self_tp":  # 当前 TP×per（天蓬神霄净世诀：每 10 点 +3%，最多 +30%；配 tp_drain 放完耗光）
			return 1.0 + clampf(float(a.tp) * per, 0.0, cap)
		"cast_count":  # 本场放过列表里的技能几次（begin_action 记、开战清零），每次 +per：签弟的忏悔
			var n := 0
			if a is Object and a.has_meta("xtq_casts"):
				var m: Dictionary = a.get_meta("xtq_casts")
				for id in c.of:
					n += int(m.get(int(id), 0))
			for k in c.get("offset_with", {}):  # 带着这件开局就有几层（十三娘心绕：缠意 2 层）
				if owns(a, k):
					n += int(c.offset_with[k])
			return 1.0 + clampf(n * per, 0.0, cap)
		"allies":  # 上场的这些角色（不算自己）每人 +per
			var s := XState.current
			var n := 0
			if s != null and a is XActor:
				for i in mini(XTianqi.FIGHTERS, s.battle_slots.size()):
					var id := int(s.battle_slots[i])
					if id != int(a.actor_id) and (c.ids as Array).has(float(id)):
						n += 1
			return 1.0 + clampf(n * per, 0.0, cap)
	var ok := false
	match str(c.get("if", "")):
		"always":
			ok = true
		"var_at_least":  # 变量（按 cap 封顶）至少 n（白起断天休：杀气 6 点时变大招）
			var vs := XState.current
			ok = vs != null and mini(int(c.get("cap", 999999)), int(vs.variable(int(c["var"])))) >= int(c.n)
		"agi_below_target":
			ok = float(a.agi) < float(b.agi)
		"agi_above_target":
			ok = float(a.agi) > float(b.agi)
		"atk_above_target":  # 大羿大力出奇迹：自己物攻（scale_with {要有: 倍数} 判定时放大，追星 1.3）高于目标物攻
			var k := 1.0
			for key in c.get("scale_with", {}):
				if owns(a, key):
					k = maxf(k, float(c.scale_with[key]))
			ok = float(a.atk) * k > float(b.atk)
		"target_state":
			ok = b.is_state_affected(int(c.state))
		"self_state_any":
			ok = (c.states as Array).any(func(id): return a.is_state_affected(int(id)))
		"target_state_any":
			ok = (c.states as Array).any(func(id): return b.is_state_affected(int(id)))
		"target_hp_above":
			ok = float(b.hp) >= float(b.mhp) * float(c.get("rate", 1.0))
		"target_hp_below":  # rate_with／rate_add_with {要有: 线}：专属物提高残血线（病娇巴雷特 25% → 35%）
			ok = float(b.hp) < float(b.mhp) * _rate(a, c)
		"self_hp_above":  # 自己生命不低于 rate（玉面狐狸朔月依依）
			ok = float(a.hp) >= float(a.mhp) * float(c.get("rate", 1.0))
		"self_hp_below":
			ok = float(a.hp) < float(a.mhp) * float(c.get("rate", 0.0))
		"target_full_hp":
			ok = float(b.hp) >= float(b.mhp)
		"raven_myth":  # 渡鸦神话形态里
			ok = XRaven.own(a) and XRaven.is_myth(a)
	return float(c.get("mult", 1.0)) if ok else 1.0


# ---- T268 命运编织者 94：副属性抬下限、终极逐段属性、命运骰子重掷 ----

## 条件 stat_floor {stat 副属性, from, full, to, hits}（稿 94 节：副属性高于标准线时该命运的下限提高，最多到 3.0）。
## 卡面合计 coef×属性权重和×hits，浮动 variance%，原区间 [合计×(1−浮动), 合计×(1+浮动)]；副属性÷标准线（XTianqiBase.line，按自己等级）
## 从 from 到 full 线性把下限抬到 to（合计口径，同卡面「合计约3.6」），上限不动。返回 [伤害倍率（新中点÷原中点）, 新浮动%]；没抬时 [1, 原浮动]
static func _floor_lift(a, c: Dictionary, sid: int) -> Array:
	var sp := spec(sid)
	var var0 := int(sp.get("variance", 0))
	if not (a is XBattler):
		return [1.0, var0]
	var d: Dictionary = sp.get("damage", {})
	var w := 0.0
	for k in d.get("stats", {}):
		w += float(d.stats[k])
	var total := float(d.get("coef", 0.0)) * w * float(c.get("hits", 1))  # 合计按属性均值口径：物攻、魔攻各×60%＝两项平均×1.2，三段 3.6（同稿「平均 3.6」）
	var lo := total * (1.0 - var0 / 100.0)
	var hi := total * (1.0 + var0 / 100.0)
	var st := str(c.get("stat", ""))
	var lv := float(a.level) if a is XActor else float(rules().get("level_max", 99))
	var r := float(a.param(STATS.find(st))) / maxf(1.0, XTianqiBase.line(lv, st))
	var from := float(c.get("from", 1))
	var t := clampf((r - from) / maxf(0.0001, float(c.get("full", 2)) - from), 0.0, 1.0)
	var lo2 := lerpf(lo, maxf(lo, float(c.get("to", 0))), t)
	if total <= 0.0 or lo2 <= lo:
		return [1.0, var0]
	return [(lo2 + hi) / (lo + hi), roundi((hi - lo2) / (hi + lo2) * 100.0)]


## 行动序列每条 ACTION EFFECT 前问一次：这一招要不要换「这一段」的记录（只天启篇卡开着、角色放的、卡上带 seg_elements_of 或 stat_floor 的招）
static func seg_on(u, skill: Dictionary) -> bool:
	if not (u is XActor) or not cards_flag():
		return false
	var sid := int(skill.get("id", 0))
	if not has(sid) or not cards_on():
		return false
	var sp := spec(sid)
	return sp.has("seg_elements_of") or not _floor_cond(sp).is_empty()


static func _floor_cond(sp: Dictionary) -> Dictionary:
	for c in sp.get("damage", {}).get("conds", []):
		if str(c.get("if", "")) == "stat_floor":
			return c
	return {}


## 第 seg 段（本段 ACTION EFFECT 是第几条，0 起）的记录视图：seg_elements_of [技能号…] 逐段借那招此刻的属性
## （XDB.rec 之后，天启篇元素重做转过的也认）；stat_floor 收窄浮动。只浅拷贝记录、damage 另拷，不改原记录
static func seg_view(u, skill: Dictionary, seg: int) -> Dictionary:
	var sid := int(skill.get("id", 0))
	var sp := spec(sid)
	var dmg: Dictionary = (skill.get("damage", {}) as Dictionary).duplicate()
	var els: Array = sp.get("seg_elements_of", [])
	if not els.is_empty():
		var src := XDB.rec("Skills", int(els[seg % els.size()]))
		dmg.elementId = int(src.get("damage", {}).get("elementId", dmg.get("elementId", 0)))
	var fc := _floor_cond(sp)
	if not fc.is_empty():
		dmg.variance = int(_floor_lift(u, fc, sid)[1])
	var out := skill.duplicate()
	out.damage = dmg
	return out


## 命运骰子：每场第一次抽到「本轮已集过（开关 2261～2266 开着）、又不接连锁（跟上一发不同）」的命运时自动重掷一次（重掷结果为准）。
## 稿是玩家手选，这里改成自动规则（协调 T268 批 A）；false＝不重掷。只天启篇、只战斗中、只 94 装着骰子
static var FATE_REROLL := true
const FATE_VAR := 1281
const FATE_SWITCH0 := 2260  # 命运 v（1 火…6 混沌）集过的开关是 2260＋v
const FATE_DICE := ["e4521", "e4520"]  # 稿：半成品与正式并成一件，两件都给重掷


## mv_event_core 122（变量 1281 随机赋值）后调；interp 是战斗里的事件游标（有 logic），roll 再掷一次的 Callable
static func fate_roll(interp, value: float, roll: Callable) -> float:
	if not FATE_REROLL or not cards_flag():
		return value
	var logic = interp.get("logic")
	if logic == null or not (logic is XBattleLogic) or logic.has_meta("xtq_fate_reroll") or not cards_on(logic.state):
		return value
	var a = logic.state.actor(94)
	if a == null or not logic.actors.has(a) or not FATE_DICE.any(func(k): return owns(a, k)):
		return value
	var v := int(value)
	if v < 1 or v > 6 or not logic.state.switch(FATE_SWITCH0 + v) or int(logic.state.variable(FATE_VAR)) == v:
		return value
	logic.set_meta("xtq_fate_reroll", v)  # 每场一次：记在本场的战斗逻辑上，下一场新对象自然清零
	return float(roll.call())


# ---- 熟练度 ----

static func mastery_on(s = null) -> bool:
	return MASTERY and on(s)


static func mastery_cap() -> int:
	return int(rules().get("mastery_cap", 10))


## 熟练度伤害：每级 +3%，最多算到上限级
static func mastery_damage(initial: float, level: int) -> float:
	return initial * (1.0 + float(rules().get("mastery_per_level", 0.03)) * float(clampi(level, 0, mastery_cap())))


# ---- 再动、追加行动 ----

## 角色每回合的行动次数封顶：T826 拆全局上限后仅夹在单人技术熔断阈值（20）；回退关时回到 1＋max_extra_actions
static func cap_actions(b, n: int) -> int:
	if not ACTION_CAP or not b is XActor or not on():
		return n
	if XTianqiLedger.uncap_actions_on():
		return mini(n, XTianqiLedger.ACTION_CB_ACTOR)
	return mini(n, 1 + int(rules().get("max_extra_actions", 1)))


# ---- 档位 ----

static func tiers_on(s = null) -> bool:
	return TIERS and on(s)


## 名单档位（抽阵容、超强者上限读这个）；不开放的角色返回空串。force：不看当前存档（开新档、抽阵容时当前存档还不是天启篇）
static func tier_of(actor_or_id, force := false) -> String:
	var id := int(actor_or_id.actor_id) if actor_or_id is Object else int(actor_or_id)
	if not (TIERS and ENABLED and (force or on())):
		return XTier.tier_of(id)
	data()
	if id == XGojo.ACTOR and XGojo.locked(id):
		return ""  # 五条悟没解锁最强之名
	if XTianqiFukong.owns_actor(id):
		# T647：芙空／咩咩子仅在天启篇且开放时算超强者；force（开新局、自选弹窗、读档途中）只看开放了没有（T937）
		return XTier.SUPER if (XTianqiPlaceholders.unlocked(id) if force else not XTianqiPlaceholders.hidden(id)) else ""
	if id == XTianqiReid.ACTOR:
		return "" if XTianqiReid.locked(id) else XTier.SUPER  # T915：轮回者·里德只看开放了没有（开新局时当前存档还不是天启篇）
	if XTier.tier_of(id) == "" and id != XGojo.ACTOR:  # XTier 在原版档不算五条悟，天启篇名单照表
		return ""
	var t := str(_tier.get(id, XTier.WEAK))
	return "" if t == HIDDEN else t


static func is_super(x, force := false) -> bool: return tier_of(x, force) == XTier.SUPER
static func is_weak(x, force := false) -> bool: return tier_of(x, force) == XTier.WEAK


## 名单里某一档的角色号（升序）；天启篇以外照 XTier
static func ids(tier: String, force := false) -> Array:
	if not (TIERS and ENABLED and (force or on())):
		return XTier.ids(tier)
	var out := []
	for t in [XTier.WEAK, XTier.STRONG, XTier.SUPER]:
		for id in XTier.ids(t):
			if tier_of(id, true) == tier:
				out.append(int(id))
	if XGojo.ENABLED and not out.has(XGojo.ACTOR) and tier_of(XGojo.ACTOR, true) == tier:
		out.append(XGojo.ACTOR)  # 五条悟：XTier 在当前不是天启篇存档时不列他（开新局抽阵容时）
	for id in XTianqiPlaceholders.ids():  # T922：芙空、咩咩子在名单里（_tier），正式开放了才列；本机自选放开的不算
		if str(_tier.get(id, "")) == tier and XTianqiPlaceholders.formally_unlocked(id) and tier_of(id, true) == tier:
			out.append(id)
	if tier == XTier.SUPER and not XTianqiReid.pool_locked():
		out.append(XTianqiReid.ACTOR)  # T915：开放了才进超强者名单
	out.sort()
	return out


## 战斗里的档位（档位加成、弱者协力读这个）：成长型角色按当前进度，其余同名单
static func battle_tier(actor_or_id, s = null) -> String:
	var id := int(actor_or_id.actor_id) if actor_or_id is Object else int(actor_or_id)
	if s == null:
		s = XState.current
	if not tiers_on(s):
		return XTier.tier_of(id)
	var g = data().get("tiers", {}).get("growth", {}).get(str(id))
	if not g is Dictionary:
		return tier_of(id)
	var rank := XAdvance.rank(s, id)
	if g.has("training_var"):
		if float(s.variable(int(g.training_var))) < float(g.training_strong):
			return XTier.WEAK
		return XTier.SUPER if rank >= int(g.advance_super) else XTier.STRONG
	if rank >= int(g.get("super_from", 99)):
		return XTier.SUPER
	return XTier.STRONG if rank >= int(g.get("strong_from", 99)) else XTier.WEAK


# ---- 追加释放（技能放完按几率追加另一招或再放一次）----
## 规格：技能行 follow [{cast 追加的技能号（缺省＝本招）, rate 几率, need_skill 学了才有, rate_with {技能号: 学了它时的几率}, scale 伤害倍率（暂不用）}]；
## 角色行 follow 同上，另有 on [技能号…]（缺省＝任意非普攻的伤害技）。
## 每名角色每回合最多追加 1 次（第一节第 6 条），追加出来的那次不再触发追加；目标是这次行动打到的、还活着的目标。

static func _fstore(logic) -> Dictionary:
	if not logic.has_meta("xtqs"):
		logic.set_meta("xtqs", {"act": {}, "depth": 0, "used": {}})
	return logic.get_meta("xtqs")


static func begin_action(logic, u, skill) -> void:
	if not (logic.has_meta("xtqs") and int(_fstore(logic).depth) > 0):
		_act_skill = int(skill.get("id", 0)) if u is XActor and skill is Dictionary else 0
		if cards_on() and logic is Object:
			var gs := _fstore(logic)
			gs.seq = int(gs.get("seq", 0)) + 1  # 第几次行动（反击「同一次敌人行动最多反一次」认这个）
			gs.guard_hit = []  # 这次行动有效命中过的我方（护短）
			if u is XActor and u.has_meta("xtq_cnext") and _deals_damage(logic, skill):
				u.set_meta("xtq_cnext_on", float(u.get_meta("xtq_cnext")))  # 牛马之魂：反击后下一次造成伤害的行动（防御、物品、不造成伤害的技能不消耗）
				u.remove_meta("xtq_cnext")
	if not cards_on() or not (u is XActor) or not (skill is Dictionary):
		return
	var st := _fstore(logic)
	if int(st.depth) > 0:
		return
	st.kpend = []  # T232 R1：上一次行动没收尾留下的待定击倒不带进来
	st.act = {"u": u, "skill": skill, "targets": []}
	var cp: Dictionary = spec(int(skill.get("id", 0))).get("cast_pick", {})
	if not cp.is_empty() and logic is XBattleLogic and logic._float("tianqi_cast_pick") < float(cp.get("rate", 100)) / 100.0:
		# T268 技能行 cast_pick {rate 整数百分比, pick [{foe 状态}／{self 状态}…]}：每次施放掷一次、几率中了再从 pick 里随机挑一项，
		# 命中时挂（after_apply）。命运·雷 10% 麻痹按整招掷一次；命运·混沌五选一（敌方灼烧／麻痹／减速、自己风／地增益）
		var pk: Array = cp.get("pick", [])
		if not pk.is_empty():
			st.act.pick = pk[mini(pk.size() - 1, int(logic._float("tianqi_cast_pick") * pk.size()))]
			u.set_meta("xtq_cast_pick", [int(skill.get("id", 0)), st.act.pick])  # 最近一次挑中的项（行动帧会被下一个人的 end_action 清掉，专项读这个）
	var casts: Dictionary = u.get_meta("xtq_casts") if u.has_meta("xtq_casts") else {}
	casts[int(skill.get("id", 0))] = int(casts.get(int(skill.get("id", 0)), 0)) + 1
	u.set_meta("xtq_casts", casts)
	u.set_meta("xtq_turn", int(logic.get("turn")) if logic is Object and logic.get("turn") != null else 0)  # 本场第几回合（battle_turn 条件）


## 开关 MAIN_TARGETS_ONLY（T018 P2-1，O-602）：false 回到旧样（这次行动里同一角色放的所有招、含七印派生打到的目标都记进追加目标）
static var MAIN_TARGETS_ONLY := true


static func after_apply(logic, u, skill, t, r := {}) -> void:
	_reflect(u, t, r)
	if t == null or not logic.has_meta("xtqs") or XTianqiLedger.is_recast(logic):
		return
	if GUARD and counter_depth == 0 and t is XActor and not (u is XActor) and float(r.get("hp", 0.0)) > 0.0 and not bool(r.get("missed", false)) and not bool(r.get("evaded", false)) \
			and int(_fstore(logic).depth) == 0 and not bool(r.get("counter", false)):
		var gh: Array = _fstore(logic).get("guard_hit", [])
		if not gh.has(t):
			gh.append(t)
		_fstore(logic).guard_hit = gh
	var f: Dictionary = _fstore(logic).act
	# 只记主招本身打到的目标（T018 P2-1）：七印派生（连斩、横扫、再射、放两次）和别的模块收尾时另放的招也走这里，
	# 记进来会让追加释放（克洛什精准击中 189／190）在主目标倒下后追打派生打到的旁人
	if not f.is_empty() and is_same(f.u, u) and not f.targets.has(t) and (not MAIN_TARGETS_ONLY or (skill is Dictionary and int(skill.get("id", 0)) == int(f.skill.get("id", 0)) and not XTianqiQiyinEffects.in_derived(logic))):
		f.targets.append(t)
	var tail := XTianqiAttackLine.is_tail(logic)  # T977：尾击只认击倒
	if not tail and not f.is_empty() and is_same(f.u, u) and bool(r.get("critical", false)):
		f.crit = true  # 这次行动打出过暴击（charge.gain_crit）
	# T264：公共事件强制放的技能（命运之手 1213 → 6863／6864）不走 end_action，技能行带 self_states_on_hit 的在命中时给自己挂（只天启篇、只带这个标记的行）。
	# T268（T264 核 P2-1）：每次行动只挂一次（三段不再挂三遍）；end_action 跳过带这个标记的行，普通行动放出来也不会再挂第二遍
	var own := not f.is_empty() and is_same(f.u, u) and skill is Dictionary and int(skill.get("id", 0)) == int(f.skill.get("id", 0))
	if not tail and cards_on() and u is XActor and skill is Dictionary and u.is_alive():
		var ssp := spec(int(skill.get("id", 0)))
		if bool(ssp.get("self_states_on_hit", false)) and not (own and bool(f.get("self_on_hit_done", false))):
			if own:
				f.self_on_hit_done = true
			for sid in ssp.get("self_states", []):
				put_own_state(u, u, int(sid), func(): u.add_state(int(sid)))
		if own and f.has("pick") and logic is XBattleLogic:  # T268 cast_pick：挑中的那项，敌方的每个打到的目标挂一次、自己的挂一次
			var pk: Dictionary = f.pick
			if pk.has("foe") and t is XBattler and not is_same(t, u) and t.is_alive():
				var pd: Array = f.get("pick_done", [])
				if not pd.has(t):
					pd.append(t)
					f.pick_done = pd
					if XTianqiElementEffects.old_state_lands(logic, u, t, skill, int(pk.foe), r.get("best_row", {})) and XTianqiCombat.foe_lands(logic, u, t, int(pk.foe)):  # T891：看该系抗性；T1020 返修 1：再看状态抗性、免疫
						logic.sequence_add_state(t, int(pk.foe))
			if pk.has("self") and not bool(f.get("pick_self_done", false)):
				f.pick_self_done = true
				logic.sequence_add_state(u, int(pk.self))
	_kill_grow(logic, u, skill, t)
	_kill_tp(logic, u, skill, t, f)
	if tail:
		return
	_on_hit(logic, u, skill, t, f)
	if own and cards_on() and not XTianqiQiyinEffects.in_derived(logic):
		XTianqiWeaponRework.note_splash(u, skill, t, r, f)  # T771 紫霞剑气溅射


## 状态行 reflect 比例：带这个状态的角色受到敌人伤害时反弹这么多（首领减半；云霄阵眼不灭、张楚岚进阶、南宫恨五绝神功）。
## 原版这类状态是 React 脚本按（伤害＋属性）×几十倍反弹，天启篇改成比例（effects_remove 去掉原脚本）
static func _reflect(u, t, r: Dictionary) -> void:
	if not cards_flag() or not (t is XActor) or u == null or u is XActor or not u.is_alive() or not cards_on():
		return
	var dmg := float(r.get("hp", 0.0))
	if dmg <= 0.0 or bool(r.get("missed", false)) or bool(r.get("evaded", false)):
		return
	var pct := 0.0
	for id in t.state_ids:
		var sp: Dictionary = _states.get(int(id), {})
		if sp.has("reflect"):
			var v := float(sp.reflect)
			for k in sp.get("reflect_with", {}):  # 带着这件反弹更多（张楚岚雷符：金光在时 30%）
				if owns(t, k):
					v = maxf(v, float(sp.reflect_with[k]))
			if sp.has("reflect_var") and XState.current != null:  # 按变量加成（马宝国肝帝积分：每 10 分 +1%，最多 +30%）
				var rv: Dictionary = sp.reflect_var
				v *= 1.0 + minf(float(rv.get("cap", 0.0)), maxf(0.0, float(XState.current.variable(int(rv.var)))) * float(rv.get("per", 0.0)))
			pct = maxf(pct, v)
	if pct <= 0.0:
		return
	if u is XEnemy and XTianqiCombat.boss_or(u, u.boss_difficulty_boss):  # 首领
		pct *= 0.5
	var back := floorf(XTianqiNoX6.scale_direct(t, u, floorf(dmg * pct), false))
	u.hp = maxf(0.0, float(u.hp) - XTianqiHorsemen.extra_loss(XAlienBattle.active_logic(), u, back))  # 去全队 ×6：敌人伤害没缩、敌人血量缩了，反弹跟着缩（O-470）；反弹的是敌人的攻击，不乘期四 K
	if u.hp <= 0.0:
		u.add_state(1)


## 首领减半（稿子第一节「控制 1～2 回合，对首领减半或无效」；各期待办里的通用项）：卡开着时，角色给首领（XTianqiCombat.boss_or）挂的
## 控制状态（XEnemy.boss_control_state）回合数减半、向下取整，1 回合的控制无效；其余减益（XBossStatus.kind_of＝Debuff：属性降低、持续伤害等）
## 回合数减半、向上取整、至少 1 回合。整场的状态（autoRemovalTiming 0）、敌人自己挂的不动。
## 技能行 boss {"状态号": "immune"／"half"／"ceil"／"full"／换成的状态号} 按招覆盖默认（申公豹神来之笔、碧霄伏龙击的眩晕在首领身上换成伤害 −30%）。
## 接在 XEnemy.add_state（无效、替换）和 XEnemy.reset_state_counts（回合数）
static var BOSS_RULE := true
static var _act_skill := 0  # 角色正在放的技能号（begin_action 记、end_action 清）


static func boss_rule(e, id: int):
	if not BOSS_RULE or not cards_flag() or not (e is XEnemy) or not cards_on() or not XTianqiCombat.boss_or(e, e.boss_difficulty_boss):
		return ""
	if XImportedBalance.acting_battler() is XEnemy:
		return ""
	if _act_skill > 0:
		var o = spec(_act_skill).get("boss", {}).get(str(id))
		if o != null:
			return o if o is String else int(o)
	var st := XDB.rec("States", id)
	if st.is_empty() or int(st.get("autoRemovalTiming", 0)) == 0:
		return ""
	if XEnemy.boss_control_state(id):
		var u = XImportedBalance.acting_battler()
		var need = data().get("actors", {}).get(str(int(u.actor_id)), {}).get("boss_control", "") if u is XActor else ""
		return "ceil" if need != "" and owns(u, need) else "half"  # 角色行 boss_control：带着这件时控制按向上取整减半（唐三昊天锤：1 回合的也有效）
	var dot = st.get("dot")
	if (XSideStatus.debuff_tab(st) if XSideStatus.unified() else XBossStatus.kind_of(st) == "Debuff") or (dot is Dictionary and not bool(dot.get("healing", false))):  # 持续伤害（卡里的 dot 状态没有减益标记）
		return "ceil"
	return ""


## 双持副手只算一半属性（稿子町甄悬胆、紫霞紫青缠绕、张三丰太极剑、艾琳幽璇、三笠红色围巾、夜隐重霞等，统一做）：
## 卡开着时，XActor._param_plus 里第二把武器的属性（含武器类型放大、法宝成长、自定义属性）×0.5；特性、被动照算
static var OFFHAND_HALF := true


static func offhand_half() -> bool:
	return OFFHAND_HALF and cards_flag() and cards_on()


## 开关（T944）：true＝启封里「按生命扣血、首领无效」的招（枭雄霸气、过饱和心意注射、唐三寄生、灰镰处决）认首领与每回合 5% 封顶同一口径
## （XTianqiCombat.is_boss）。原来只认 boss_difficulty_boss，漏四骑士、双首领的第二只、工会首领等。
## false＝只认 boss_difficulty_boss。西游档一律走原判定。控制减半、反弹减半等别的首领规则看 XTianqiCombat.BOSS_UNIFIED
static var PCT_BOSS_WIDE := true


static func pct_boss(t) -> bool:
	return t is XEnemy and (t.boss_difficulty_boss or (PCT_BOSS_WIDE and XTianqiCombat.on() and XTianqiCombat.is_boss(t)))


## 百分比生命伤害对首领无效（第一节）：表里的技能在行动序列里按目标生命上限比例扣血（Hp -n%）时，首领不扣
static func boss_pct_immune(u, t, skill_id: int) -> bool:
	return BOSS_RULE and cards_flag() and u is XActor and pct_boss(t) and has(skill_id) and cards_on()


## add_state 之前：返回 -1 不挂、0 照常、>0 换成这个状态
static func boss_add(e, id: int) -> int:
	var r = boss_rule(e, id)
	if r is int:
		return r
	if r == "immune" or (r == "half" and int(XDB.rec("States", id).get("maxTurns", 1)) <= 1):
		return -1
	return 0


static func boss_turns(e, id: int, n: int) -> int:
	match boss_rule(e, id):
		"half":
			return maxi(1, n / 2)
		"ceil":
			return maxi(1, ceili(n / 2.0))
	return n


## ---- T952「下一击」：状态行 next_strike ----
## "crit"＝下一招伤害招整招必暴；"use"＝加成照状态自己的数据算，只管用掉。挂上的那次行动不算用掉；轮到自己主动放伤害招才吃，那次行动收尾去掉
## （防御、道具、不造成伤害的招不吃也不耗，同牛马之魂）。必暴的范围照匿影术：追加、再次释放跟着主招；反击、强制行动、专属派生不吃也不耗。
## 数据回退：XTianqiBase.TUNE_T952＝false
const NEXT_META := "xtq_next"


static func next_strike_of(id) -> String:
	return str(_states.get(int(id), {}).get("next_strike", ""))


## 状态每挂上（含刷新）一次记一个流水号（XBattler._add_state），行动帧记开始时的号：号更大的就是这次行动里挂上或刷新的
const PUT_META := "xtq_put"
static var _put_no := 0


static func note_put(b, id: int) -> void:
	if not XTianqiBase.TUNE_T952 or not cards_flag() or not cards_on():
		return
	_put_no += 1
	var d: Dictionary = b.get_meta(PUT_META, {})
	d[id] = _put_no
	b.set_meta(PUT_META, d)


## 开一次行动帧（XBattleLogic._act_body、强制行动）：at＝开始时的挂状态流水号，ids＝这次要用掉的。强制行动传空招，只开帧不用掉。返回外层那帧，给 next_end 还原
static func next_begin(logic, u, skill) -> Dictionary:
	var prev: Dictionary = logic.get_meta(NEXT_META, {})
	if not cards_flag() or not cards_on():
		return prev
	var ids := []
	if skill is Dictionary and not skill.is_empty() and _deals_damage(logic, skill):
		if prev.is_empty():
			ids = u.state_ids.filter(func(id): return next_strike_of(id) != "")
		elif is_same(prev.u, u):  # 行动里再套的一招（再次释放、派生副击）：跟着主招，这根里刚挂上的不吃
			ids = prev.ids
	logic.set_meta(NEXT_META, {"u": u, "at": _put_no, "ids": ids})
	return prev


static func next_end(logic, u, prev: Dictionary, acted: bool) -> void:
	if not logic.has_meta(NEXT_META):
		return
	var f: Dictionary = logic.get_meta(NEXT_META)
	if acted and prev.is_empty():  # 只有最外层用掉
		for id in f.get("ids", []):
			if u.state_ids.has(id) and not XTianqiQiyinRule.keeps_state(logic, int(id), u):
				logic._state_remove(u, int(id), true)
	if prev.is_empty():
		logic.remove_meta(NEXT_META)
	else:
		logic.set_meta(NEXT_META, prev)


## 这一下能吃哪几个「下一击」状态。反击、强制行动、专属派生和破印派生、别人的行动里：一个都不吃；没人在行动（选招估伤）按下一招就用掉算
static func next_ids(logic, u) -> Array:
	if counter_depth > 0 or XTianqiBreaker.deriving > 0 or XTianqiWeakAffix.in_derived(logic):
		return []
	var f: Dictionary = logic.get_meta(NEXT_META, {})
	if f.is_empty():
		return u.state_ids
	return f.ids if is_same(f.u, u) else []


## XBattleLogic.item_cri：1＝必暴，0＝不管
static func next_crit(logic, u) -> int:
	if u == null or not cards_flag() or not cards_on():
		return 0
	return 1 if next_ids(logic, u).any(func(id): return next_strike_of(id) == "crit") else 0


## 算伤害前后（XBattleLogic._calculate_damage）："use" 的加成写在状态自己身上，不该吃的时候先拿开，算完放回原位。只动编号表，不走加减状态的流程
## 返回被拿开的 [[id, 原下标], ...]；放回时只把拿开的插回（不整份覆写 u.state_ids，免得算伤期间增删的其它状态被抹掉；T952 复核 P2-7）。
static func next_mute(logic, u) -> Array:
	if u == null or not XTianqiBase.TUNE_T952 or not cards_flag() or not cards_on():
		return []
	var held: Array = u.state_ids.filter(func(id): return next_strike_of(id) == "use")
	if held.is_empty():
		return []
	var ok := next_ids(logic, u)
	held = held.filter(func(id): return not ok.has(id))
	if held.is_empty():
		return []
	var taken := []
	for i in range(u.state_ids.size()):
		if held.has(u.state_ids[i]):
			taken.append([u.state_ids[i], i])
	for id in held:
		u.state_ids.erase(id)
	u.param_mark_dirty()
	return taken


static func next_unmute(u, taken: Array) -> void:
	if taken.is_empty() or u == null or u.is_dead():
		return
	var changed := false
	for pair in taken:
		var id: int = int(pair[0])
		var idx: int = int(pair[1])
		if not u.state_ids.has(id):
			u.state_ids.insert(mini(idx, u.state_ids.size()), id)
			changed = true
	if changed:
		u.param_mark_dirty()


## XBattleLogic._tick_states 行动收尾：自己在这次行动里给自己挂的或刷新的、只管一次行动的状态，这次收尾不算（君岑 812 的防守原来当场就没）
static func fresh_self_state(logic, b, id: int) -> bool:
	if not XTianqiBase.TUNE_T952 or not cards_flag() or not cards_on():
		return false
	var f: Dictionary = logic.get_meta(NEXT_META, {})
	return not f.is_empty() and is_same(f.u, b) and int((b.get_meta(PUT_META, {}) as Dictionary).get(id, 0)) > int(f.at) and int(XDB.rec("States", id).get("maxTurns", 0)) == 1 and not XTianqiLedger.state_by_other(b, id)


## ---- T1012（D575）自己放招换来的控制：镇定不减、任何净化去不掉；敌人给的照旧 ----
## 按来源记，不按状态号：b.self_costs[状态] ＝ 代价那一份还剩几回合。同一个状态敌人又挂长了，净化只清多出来的那几回合。
static var _payer: Array = []


## 不能行动、混乱类、封技（和镇定认的控制同一口径）
static func control_state(id: int) -> bool:
	var rec := XDB.rec("States", id)
	return id > 1 and (int(rec.get("restriction", 0)) > 0 or rec.get("traits", []).any(func(tr): return int(tr.get("code", 0)) == 42))


## 出招者自己挂状态的三条路（技能行 self_states、行动序列 ADD STATE: user、招里的公共事件 313）都从这里挂
static func put_own_state(u, t, id: int, put: Callable) -> void:
	var prev := _payer
	_payer = [t, id] if u is XActor and is_same(u, t) and cards_on() and control_state(id) else []
	put.call()
	_payer = prev


## 行动序列的对象写明挂给出招者自己（USER／SUBJECT／ACTOR…）；写 TARGET 的不算，哪怕打到自己
static func seq_names_user(spec: String) -> bool:
	var s := spec.to_upper()
	return s.contains("USER") or s.contains("SUBJECT") or s.contains("ACTOR")


## 正在挂的这个状态是不是 b 自己放招的代价
static func paying(b, id: int) -> bool:
	return not _payer.is_empty() and is_same(_payer[0], b) and int(_payer[1]) == id


## XBattler._add_state：回合数定完后记账。敌人后来又挂同一个状态，回合数不短于代价那一份
static func self_cost_on_add(b, id: int, fresh: bool) -> void:
	if paying(b, id):
		b.self_costs[id] = int(b.state_turns.get(id, 0))
	elif fresh:
		b.self_costs.erase(id)  # 倒下、清状态时没逐个擦，重新挂上的不沿用旧账
	elif b.self_costs.has(id):
		b.state_turns[id] = maxi(int(b.state_turns.get(id, 0)), int(b.self_costs[id]))


## XBattleLogic._tick_states：代价那一份跟着状态一起减
static func self_cost_tick(b, id: int) -> void:
	if b.self_costs.has(id):
		b.self_costs[id] = int(b.self_costs[id]) - 1
		if int(b.self_costs[id]) <= 0:
			b.self_costs.erase(id)


## 身上这个状态只剩自己的代价，没有敌人多给的回合：挑净化对象时跳过（XTianqiWeakB3A.keeps）
static func self_cost_only(b, id: int) -> bool:
	return b.self_costs.has(id) and int(b.state_turns.get(id, 0)) <= int(b.self_costs[id])


## XBattler.remove_state：不是到期的移除一律拦下，只把敌人多给的回合清掉。囚厄替人接走的（natural_removal）照旧
static func self_cost_holds(b, id: int) -> bool:
	if not b.self_costs.has(id) or not b.state_ids.has(id) or XAlienBattle.natural_removal:
		return false
	b.state_turns[id] = mini(int(b.state_turns.get(id, 0)), int(b.self_costs[id]))
	return true


## 开战、战斗结束清状态之前：账先清掉，状态才去得掉
static func clear_self_costs(logic) -> void:
	for b in logic.actors + (logic.state.members() if logic.state != null else []):
		b.self_costs.clear()


## ---- T963 返修 1 重伤：会加深的减疗（状态行 heal_cut = {base, decay, step, cap}） ----
## 首回合 −base%，下回合（按回合减时间的那一刻）回落 decay%；带着再中刷新回合并加重 step%，同回合最多加重一次，上限 cap%。
## 加深层数和「本回合已加重」两个记号进 FIGHT_MARKS，到期、净化、倒下、清状态、开战、战后都清。
const WOUND_STACK_META := "xtq_wound_stack"
const WOUND_TURN_META := "xtq_wound_turn"
const WOUND_FULL_META := "xtq_wound_full"  # 这次挂上实际给了几回合（首领减半后比表里少，T1020 返修 1）；没记的按表


static func heal_cut_cfg(id: int) -> Dictionary:
	if not cards_flag() or not cards_on():
		return {}
	var hc = _states.get(id, {}).get("heal_cut")
	return hc if hc is Dictionary else {}


## XBattler._add_state：刚挂上记 0 层与当前回合；带着再中若本回合未加重过则 +1 层（封顶到 cap），同回合再中只刷新不加重
static func heal_cut_on_add(b, id: int, fresh: bool) -> void:
	var hc := heal_cut_cfg(id)
	if hc.is_empty() or b == null or not XTianqiCombat.on():
		return
	var turn := int(XStateEffects.battle_turn)
	var stacks: Dictionary = (b.get_meta(WOUND_STACK_META) as Dictionary) if b.has_meta(WOUND_STACK_META) else {}
	var turns: Dictionary = (b.get_meta(WOUND_TURN_META) as Dictionary) if b.has_meta(WOUND_TURN_META) else {}
	if fresh or not stacks.has(id):
		stacks[id] = 0
		turns[id] = turn
	elif int(turns.get(id, -999999)) != turn:
		var base := int(hc.get("base", 40))
		var step := int(hc.get("step", 10))
		var cap := int(hc.get("cap", 60))
		var cur := int(stacks.get(id, 0))
		if step > 0 and base + cur * step < cap:
			stacks[id] = cur + 1
		turns[id] = turn
	b.set_meta(WOUND_STACK_META, stacks)
	b.set_meta(WOUND_TURN_META, turns)
	if b is XEnemy:
		var full: Dictionary = b.get_meta(WOUND_FULL_META, {})
		full[id] = int(b.state_turns.get(id, 1))
		b.set_meta(WOUND_FULL_META, full)
	XActor.read_touch()


## XBattler.remove_state / add_new_state(1) / clear_states：到期、净化、倒下、清状态一并清掉加深层数与回合记号
static func heal_cut_on_clear(b, id: int) -> void:
	if b == null:
		return
	var touched := false
	if b.has_meta(WOUND_STACK_META):
		var stacks: Dictionary = b.get_meta(WOUND_STACK_META)
		if stacks.has(id):
			stacks.erase(id)
			touched = true
		if stacks.is_empty():
			b.remove_meta(WOUND_STACK_META)
		else:
			b.set_meta(WOUND_STACK_META, stacks)
	if b.has_meta(WOUND_TURN_META):
		var turns: Dictionary = b.get_meta(WOUND_TURN_META)
		if turns.has(id):
			turns.erase(id)
			touched = true
		if turns.is_empty():
			b.remove_meta(WOUND_TURN_META)
		else:
			b.set_meta(WOUND_TURN_META, turns)
	if touched:
		XActor.read_touch()


## 某战斗者身上某状态此刻的减疗百分比整数（0～cap；没带或关开关为 0）
static func heal_cut_pct(b, id: int) -> int:
	if b == null or not b.state_ids.has(id) or not XTianqiCombat.HEAL_REC_UNIFY or not XTianqiCombat.on():
		return 0
	var hc := heal_cut_cfg(id)
	if hc.is_empty():
		return 0
	var base := int(hc.get("base", 40))
	var decay := int(hc.get("decay", 10))
	var step := int(hc.get("step", 10))
	var cap := int(hc.get("cap", 60))
	var stacks: Dictionary = (b.get_meta(WOUND_STACK_META) as Dictionary) if b.has_meta(WOUND_STACK_META) else {}
	var stack := maxi(0, int(stacks.get(id, 0)))
	var peak := mini(cap, base + stack * step)
	var max_t := maxi(1, int(XDB.rec("States", id).get("maxTurns", 2)))
	if b.has_meta(WOUND_FULL_META):
		max_t = maxi(1, int((b.get_meta(WOUND_FULL_META) as Dictionary).get(id, max_t)))
	var cur_t := int(b.state_turns.get(id, max_t))
	var elapsed := maxi(0, max_t - cur_t)
	return clampi(peak - elapsed * decay, 0, cap)


## 这份重伤挂上时就只给了 1 回合（首领减半）：回合末必掉，不会跨回合加深
static func heal_cut_one_turn(b, id: int) -> bool:
	return b != null and b.has_meta(WOUND_FULL_META) and int((b.get_meta(WOUND_FULL_META) as Dictionary).get(id, 0)) == 1


## 身上所有 heal_cut 状态的末段受疗乘区（乘在受疗装之后）
static func heal_cut_mult(b) -> float:
	if b == null or not XTianqiCombat.HEAL_REC_UNIFY or not XTianqiCombat.on():
		return 1.0
	var mult := 1.0
	for id in b.state_ids:
		var pct := heal_cut_pct(b, int(id))
		if pct > 0:
			mult *= maxf(0.0, float(100 - pct) / 100.0)
	return mult


## 存档同步（不改存档结构，仅在身上带着 heal_cut 状态时借 stateData._xtqWound 存取，普通战外存档不写任何额外字段）
static func heal_cut_pack(b) -> Dictionary:
	if b == null or not b.has_meta(WOUND_STACK_META):
		return {}
	var stacks: Dictionary = b.get_meta(WOUND_STACK_META)
	var turns: Dictionary = (b.get_meta(WOUND_TURN_META) as Dictionary) if b.has_meta(WOUND_TURN_META) else {}
	var out := {}
	for k in stacks:
		var id := int(k)
		if b.state_ids.has(id):
			# 读档会清全局战斗回合。记相对回合，0 表示保存时本回合已判过。
			out[str(id)] = [int(stacks[k]), int(turns.get(id, XStateEffects.battle_turn)) - XStateEffects.battle_turn]
	return out


static func heal_cut_unpack(b, raw) -> void:
	if b == null or not (raw is Dictionary) or raw.is_empty():
		return
	var stacks := {}
	var turns := {}
	for k in raw:
		var id := int(k)
		if b.state_ids.has(id) and raw[k] is Array and (raw[k] as Array).size() >= 2:
			stacks[id] = int(raw[k][0])
			turns[id] = XStateEffects.battle_turn + int(raw[k][1])
	if not stacks.is_empty():
		b.set_meta(WOUND_STACK_META, stacks)
		b.set_meta(WOUND_TURN_META, turns)


## ---- T952 补 1 麒麟啸风甲的光环 ----
## 133、7989 给 10616 麒麟光环，134 给 4892 御天光环；原表写的 7435、7434 是空技能（西游档由 XQilinxing 换号，启封存的装备实例仍是旧号，读的时候换）
const HALO_FROM := {7435: 10616, 7434: 4892}
## 同类光环从低到高，身上有几个只算最高的
const HALO_RANK := [10616, 10617, 10618, 10619, 4892]


static func halo_note(note: String) -> String:
	if not XTianqiBase.TUNE_T952 or not cards_on() or not note.contains("Skill:743"):
		return note
	for k in HALO_FROM:
		note = note.replace("Skill:%d>" % k, "Skill:%d>" % HALO_FROM[k])
	return note


static func halo_top(ids: Array[int]) -> Array[int]:
	if not XTianqiBase.TUNE_T952 or not XTianqi.active(XState.current):
		return ids
	var top := -1
	for i in HALO_RANK.size():
		if ids.has(HALO_RANK[i]):
			top = i
	if top > 0:
		for i in top:
			ids.erase(HALO_RANK[i])
	return ids


## 状态行 end_on_act：带着它的人正常行动一次就解除（反击、强制放招不算），回合数照旧当上限（炭治郎潮压：首领先出手的回合挂上，也能管到它下一次行动）
static func act_spent(logic, u) -> void:
	if not cards_flag() or not cards_on():
		return
	for id in u.state_ids.duplicate():
		if bool(_states.get(int(id), {}).get("end_on_act", false)) and not XTianqiQiyinRule.keeps_state(logic, int(id), u):
			logic._state_remove(u, int(id), true)


## 技能行 shield {pct, self}：放这招时给目标（self：给自己）加施放者生命上限这个比例的护盾（钟离、立希、云霄；只在正式结算时加）
static func after_formula(a, b, item: Dictionary) -> void:
	if not cards_flag() or not cards_on():
		return
	var sh: Dictionary = spec(int(item.get("id", 0))).get("shield", {})
	if sh.is_empty() or a == null:
		return
	var t = a if bool(sh.get("self", false)) or b == null else b
	var pct := float(sh.get("pct", 0.0)) * XTianqiSkillPeak.shield_mult(a, int(item.id))  # T887：护盾招 11 级起盾量随等级
	var base_sh := floorf(float(a.mhp) * pct)
	var mult := XTianqiRunewords.battle_shield_mult(a)  # T720：2K 护盾量实战接线（技能卡重构护盾，受 WIRE_DEBUFF_SHIELD／STANDALONE／XTianqi.active 守卫；西游档恒 1.0）
	var final_sh := floorf(float(a.mhp) * pct * mult) if mult != 1.0 else base_sh
	if mult != 1.0:
		XTianqiRunewords.record_shield_wire(base_sh, final_sh)
	XTianqiRunewordSigs.set_shield_caster(a)  # T680 R1（P2-1）：2M 坚不可摧给盾来源追踪
	t.add_shield(final_sh)
	XTianqiRunewordSigs.set_shield_caster(null)


# ---- 序列招上的击倒（T232 R1，小A 核 P1-1）----
## 击杀成长（kill_grow）、击杀回 TP（kill_tp）原来在 after_apply 当场看 t.is_alive()。动作序列招（转换后所有技能都带 yepSeq，
## 16 张带这两项的卡全在内）打的过程中目标挂 IMMORTAL，0 血不倒、序列收尾才倒，当场永远认不到。
## 改成：挂 IMMORTAL 被打到 0 血的先记待定（kpend），序列收尾以后（end_action 开头、追加释放 _cast 跑完序列后）按此刻倒没倒再认；
## 不死、序列里被救回的不算。同七印、词条斩获的 SEQ_KILLS 办法，单独开关（O-612）：false＝回到旧行为（序列招认不到）
static var SEQ_KILLS := true


static func _seq_pend(logic, kind: String, u, skill, t) -> void:
	if not SEQ_KILLS or not t.immortal or t.hp > 0.0:
		return
	var st := _fstore(logic)
	var pend: Array = st.get("kpend", [])
	for e in pend:
		if e[0] == kind and is_same(e[1], u) and is_same(e[3], t):
			return
	pend.append([kind, u, skill, t])
	st.kpend = pend


## 认待定击倒：此刻已倒下的照原来当场认的办法再走一遍（kill_tp 认当前行动帧，追加释放里帧已清、跟以前一样不回 TP）
static func _confirm_kills(logic) -> void:
	if not logic.has_meta("xtqs"):
		return
	var st := _fstore(logic)
	var pend: Array = st.get("kpend", [])
	if pend.is_empty():
		return
	st.kpend = []
	for e in pend:
		if e[3].is_alive():
			continue
		if e[0] == "grow":
			_kill_grow(logic, e[1], e[2], e[3])
		else:
			_kill_tp(logic, e[1], e[2], e[3], st.act)


## 技能行 kill_tp {tp, need_skill}：这招打倒敌人时回 TP（孙权气吞万里），每次行动一次
static func _kill_tp(logic, u, skill, t, f: Dictionary) -> void:
	if not (u is XActor) or not (skill is Dictionary) or t.is_actor() or not cards_on():
		return
	var k: Dictionary = spec(int(skill.get("id", 0))).get("kill_tp", {})
	if k.is_empty() or (k.has("need_skill") and not owns(u, k.need_skill)) or f.is_empty() or f.get("kill_tp_done", false):
		return
	if t.is_alive():
		_seq_pend(logic, "tp", u, skill, t)
		return
	f.kill_tp_done = true
	u.tp = float(u.tp) + float(k.get("tp", 0.0))


## 角色行 on_hit [{skills, need, extend [状态], turns, state, rate, pick [状态…], tp}]：放表里的技能打中目标时（专属法宝效果）——
## extend：目标身上刚挂上（剩余回合等于状态原回合）的这些状态多持续 turns 回合；state＋rate：按几率给目标挂状态；pick：随机挂其中一个；tp：每段回 TP；tp_once：每次行动每个目标回一次。
## extend、state 每次行动每个目标只算一次
static func _on_hit(logic, u, skill, t, f: Dictionary) -> void:
	if not (u is XActor) or not (skill is Dictionary) or not cards_on():
		return
	var rows = data().get("actors", {}).get(str(int(u.actor_id)), {}).get("on_hit", [])
	if not rows is Array or rows.is_empty():
		return
	var sid := int(skill.get("id", 0))
	var done: Array = f.get("on_hit_done", []) if not f.is_empty() else []
	for i in rows.size():
		var r: Dictionary = rows[i]
		var list: Array = r.get("skills", [])
		if not (list.has(float(sid)) or list.has(sid)) or (r.has("need") and not owns(u, r.need)):
			continue
		if r.has("tp"):
			u.tp = float(u.tp) + float(r.tp)
		if XTianqiWeakB5B.skips_mark(logic, u, sid, r, t):
			continue  # 弱者专属词条 尤妮娅「猎杀名单」（T906）：箭雨只给一人上猎人印记
		var tag := [i, t]
		if done.any(func(x): return x[0] == i and is_same(x[1], t)):
			continue
		done.append(tag)
		if r.has("tp_once"):  # 每次行动每个目标回一次 TP（花木兰战场经验：用大厅战技后回 TP）
			u.tp = float(u.tp) + float(r.tp_once)
		for st in r.get("extend", []):
			var id := int(st)
			var base := int(XDB.rec("States", id).get("maxTurns", 0))
			if t.is_state_affected(id) and int(t.state_turns.get(id, 0)) == base:
				t.state_turns[id] = base + int(r.get("turns", 1))
		if r.has("state") and t.is_alive() and XTianqiCombat.foe_lands(logic, u, t, int(r.state), float(r.get("rate", 0.0)), skill, {}, logic._float("tianqi_skill_on_hit")):  # T1020 返修 1：和技能效果同一条判定
			t.add_state(int(r.state))
		if r.has("stack") and t.is_alive() and XTianqiCombat.foe_lands(logic, u, t, int(r.stack.state), float(r.stack.get("rate", 1.0)), skill, {}, logic._float("tianqi_skill_on_hit") if r.stack.has("rate") else -1.0):  # 叠层（曹操霸道真气）：层数记在目标 state_data，封顶 cap（cap_with 专属物提高）；rate 按几率多叠（白晶晶毒吻）
			var sk: Dictionary = r.stack
			var cap := int(sk.get("cap", 1))
			for k in sk.get("cap_with", {}):
				if owns(u, k):
					cap = maxi(cap, int(sk.cap_with[k]))
			var key := "_tq_stack_%d" % int(sk.state)
			if not t.is_state_affected(int(sk.state)):
				t.state_data[key] = 0
			t.state_data[key] = mini(cap, int(t.state_data.get(key, 0)) + int(sk.get("add", 1)))
			t.add_state(int(sk.state))
		if r.has("pick") and t.is_alive() and not (r.pick as Array).is_empty() and (XTianqiCombat.foe_debuff(logic, u, t) or logic._float("tianqi_skill_on_hit") < float(r.get("rate", 1.0))):
			var pick: Array = r.pick  # 从几个状态里随机挂一个（晴明尸鬼尽封随机封一项属性）
			var got := int(pick[mini(pick.size() - 1, int(logic._float("tianqi_skill_on_hit") * pick.size()))])
			if not XTianqiCombat.foe_debuff(logic, u, t) or XTianqiCombat.foe_lands(logic, u, t, got, float(r.get("rate", 1.0)), skill):
				t.add_state(got)
	if not f.is_empty():
		f.on_hit_done = done


## 层数持续伤害（XExtDot kind＝tianqi）：施加者 stat×per×层数×等级缩放，层数是 on_hit stack 记的
static func dot_value(a, b, d: Dictionary) -> float:
	var n := int(b.state_data.get("_tq_stack_%d" % int(d.get("state", 0)), 1))
	if d.has("stats"):  # T941：两项能力值各乘各的系数再相加（丧尸毒牙：物攻＋幸运）。这里的系数就是最后的比例，敏捷、幸运不再乘 T870 的折算倍数，状态说明也照写
		var sum := 0.0
		for k in d.stats:
			sum += float(a.param(STATS.find(str(k)))) * float(d.stats[k])
		return sum * float(maxi(1, n)) * level_scale(a)
	var stat := STATS.find(str(d.get("stat", "atk")))
	var fold := XTianqiBase.fold_rate(str(d.get("stat", "atk"))) if XTianqiBase.fold_on(a) else 1.0  # T870：白晶晶骨毒吃幸运，同一口径
	return float(a.param(stat)) * fold * float(d.get("per", 0.0)) * float(maxi(1, n)) * level_scale(a)


## 角色行 start_main {tiers [技能号十位段，高段在前], states {状态: 门派号}}：这些开场光环只有主派的才挂（T848 R1 小明混搭九派）。
## 主派＝学到的最高一段里那一派（技能号个位）；一段都没学时照旧不拦。XActor.battle_start_state_tags 用
static func start_off(a, state_id: int) -> bool:
	if not (a is XActor) or not cards_on():
		return false
	var m: Dictionary = data().get("actors", {}).get(str(int(a.actor_id)), {}).get("start_main", {})
	if not m.get("states", {}).has(str(state_id)):
		return false
	for t in m.tiers:
		for g in range(1, 10):
			if a.skill_ids.has(int(t) * 10 + g):
				return g != int(m.states[str(state_id)])
	return false


## 开战状态挂完之后（XBattleLogic._battle_start_states）：角色行 start_turns [{need, state, turns}] 改这件专属物开局状态的回合数，
## start_tp [{need, tp}] 开场 TP 至少这么多，foe_turns [{need, state, turns}] 改开局挂给敌人的状态的回合数
## （状态本身还被技能用，不改状态记录）
static func start_turns(list: Array, foes: Array = []) -> void:
	clear_marks(list)  # 开战清掉上一场残留的反击后加成（不看卡开没开）
	_mains.clear()  # T643（T642 P3）：开战清掉可能残留的主目标记录
	if not cards_flag() or not cards_on():
		return
	for a in list:
		if not (a is XActor):
			continue
		for r in data().get("actors", {}).get(str(int(a.actor_id)), {}).get("foe_turns", []):  # 开局挂给敌人的状态的回合数（拉尔垂恤：安抚多 1 回合）
			if not r.has("need") or owns(a, r.need):
				for e in foes:
					if e.is_state_affected(int(r.state)):
						e.state_turns[int(r.state)] = int(r.turns)
		var ch: Dictionary = data().get("actors", {}).get(str(int(a.actor_id)), {}).get("charge", {})
		if not ch.is_empty() and XState.current != null:  # 积攒点数开战归零（白起杀气不跨战斗累计），专属物给起始点数
			var n0 := 0
			for r in ch.get("start", []):
				if owns(a, r.need):
					n0 = maxi(n0, int(r.n))
			XState.current.set_variable(int(ch["var"]), n0)
			a.set_meta("xtq_charge_again", false)
		a.set_meta("xtq_casts", {})  # 本场放技能次数（cast_count 条件）
		XTianqiModules.battle_start(a, list, foes)  # 专属模块角色的天启篇开战处理（第七期）
		a.set_meta("xtq_turn", 0)
		sync_learn(a)
		for r in data().get("actors", {}).get(str(int(a.actor_id)), {}).get("start_tp", []):  # 开场 TP（天蓬吞云）
			if not r.has("need") or owns(a, r.need):
				a.tp = maxf(float(a.tp), float(r.tp))
		for r in data().get("actors", {}).get(str(int(a.actor_id)), {}).get("start_recover", []):  # 开场回复（T912 荒天弟第三至尊术、艾琳幽冥剑护：原版挂的 294 是加上限）
			if owns(a, r.need) and a.hp > 0:
				var hp_add := XTianqiCombat.heal_amount(a, floorf(a.mhp * float(r.hp)), "other")
				a.hp = minf(a.mhp, a.hp + hp_add)
				a.mp = minf(a.mmp, a.mp + floorf(a.mmp * float(r.mp)))
				a.tp = minf(a.max_tp(), float(a.tp) + float(r.tp))
		for r in data().get("actors", {}).get(str(int(a.actor_id)), {}).get("start_turns", []):
			if not r.has("need") or owns(a, r.need):
				for x in (list if r.get("party", false) else [a]):  # party：开局挂给全队的状态（花木兰念乡：振奋多 1 回合）
					if x is XBattler and x.is_state_affected(int(r.state)):
						x.state_turns[int(r.state)] = int(r.turns)


## 专属角色模块（渡鸦、米拉、黄泉、镜流、甚尔、宿傩、饿狼、云裳、璇、屠苏、流萤等）的伤害帧操作收口（第六期）：天启篇卡开着时，
## 模块自己的增伤乘区（终伤／技能／结算倍率 >1、终伤／普通／元素／暴击加成 >0）去掉，增伤改由卡里的被动和条件按预算给；
## 无视双防最多 30%（防御率乘数不低于 0.7），抗性穿透最多 10%；承伤、治疗、伤害种类这些照旧。原版档、卡没开原样返回。
## 伤害加成总账期一（MODULE_CAP_ALL）：卡开着就默认拦——普攻、防御、没改写的技能、模块派生（借普攻号或表外号）一样拦；
## 要保留的写进 damage_ledger.json 的 module_whitelist（模块、技能号、字段），期初为空。false＝回到只拦表里改写过的技能。
static var MODULE_CAP := true
static var MODULE_CAP_ALL := true


static func module_ops(item: Dictionary, a, ops: Array, module := "") -> Array:
	if not MODULE_CAP or not (a is XActor) or not cards_on():
		return ops
	var id := int(item.get("id", 0))
	if not MODULE_CAP_ALL and not has(id):
		return ops
	var out := []
	for o in ops:
		var f := str(o.get("field", ""))
		var kind := str(o.get("op", ""))
		var boost := (kind == "mul" and f in ["finalMultiplier", "skillMultiplier", "settlementMultiplier"] and float(o.get("value", 1.0)) > 1.0) \
			or (kind == "add" and f in ["finalAdd", "normalAdd", "elementAdd", "criticalAdd"] and float(o.get("value", 0.0)) > 0.0)
		if boost and not (MODULE_CAP_ALL and module != "" and XTianqiLedger.whitelisted(module, id, f)):
			continue
		if kind == "mul" and f in ["magicalDefenseRate", "physicalDefenseRate"]:
			o = o.duplicate()
			o.value = maxf(float(o.value), 0.7)
		elif kind == "add" and f == "resistancePierce":
			o = o.duplicate()
			o.value = minf(float(o.value), 0.1)
		out.append(o)
	return out


## 伤害钩子（XActorDamageHooks.capture）：技能行 pierce {rate, need} 无视目标一部分双防；角色行 heal_mult [{need, mult}] 治疗量
static func damage_ops(item: Dictionary, a, b) -> Array:
	if not cards_flag() or not cards_on():
		return []
	var ops := []
	var id := int(item.get("id", 0))
	if has(id):
		var dm := str(spec(id).get("mode", ""))
		if dm in ["physical", "magical", "mixed"]:
			ops.append({"op": "set", "field": "mode", "value": dm})
		var p: Dictionary = spec(id).get("pierce", {})
		var prev := _cur_skill  # _when→_cond 读「正在算的技能号」：formula 算完已复原（T282），这里自己设、判完复原（T282 核查 P3-3）
		_cur_skill = id
		var on := not p.is_empty() and (not p.has("need") or owns(a, p.need)) and (not p.has("when") or _when(p.when, a, b))
		_cur_skill = prev
		if on and XTianqiBase.TUNE_T935 and XSukuna.replaced(a):
			on = false  # T935：解、捌换成终式时只按终式自己的 50% 算，不再叠原招的 20%／30%
		if on:
			var keep := 1.0 - float(p.get("rate", 0.0))
			ops.append({"op": "mul", "field": "physicalDefenseRate", "value": keep})
			ops.append({"op": "mul", "field": "magicalDefenseRate", "value": keep})
	if a is XActor and int(item.get("damage", {}).get("type", 0)) in [3, 4]:
		for h in data().get("actors", {}).get(str(int(a.actor_id)), {}).get("heal_mult", []):
			if not h.has("need") or owns(a, h.need):
				ops.append({"op": "mul", "field": "healingMultiplier", "value": float(h.mult)})
	return ops


## 一条伤害条件当开关用：成立为真（pierce.when：三笠后颈斩目标生命低于 30% 才无视物防）
static func _when(c: Dictionary, a, b) -> bool:
	var probe := c.duplicate()
	probe.mult = 2.0
	return _cond(probe, a, b) > 1.0


## itemCri 包装：技能行 crit_if（一条伤害条件，成立时必暴：小痔坐忘痔霄①）
static func item_cri(u, skill: Dictionary, t, cri: float) -> float:
	if not cards_flag() or not has(int(skill.get("id", 0))) or not cards_on():
		return cri
	cri += float(spec(int(skill.id)).get("crit_add", 0.0))  # T899：技能行 crit_add：只给本招加暴击率（雪清寒疾风杀意剑 +20%）
	var c: Dictionary = spec(int(skill.id)).get("crit_if", {})
	if c.is_empty():
		return cri
	var probe := c.duplicate()
	probe.mult = 2.0
	var prev := _cur_skill
	_cur_skill = int(skill.id)
	var sure := _cond(probe, u, t) > 1.0
	_cur_skill = prev  # 同 formula：判完复原（T282）
	return 1.0 if sure else cri


## 技能行 hp_free_with 技能号：学了它这招不扣生命（晴明两仪四象②尸鬼尽封）
static func hp_free(u, skill: Dictionary) -> bool:
	if not cards_flag() or not has(int(skill.get("id", 0))) or not cards_on():
		return false
	var k = spec(int(skill.id)).get("hp_free_with")
	return k != null and owns(u, int(k))


## 放了这招给变量加数（var_add {var, add, need_skill}：曼德斯给白起加杀气）
static func _var_add(u, skill: Dictionary, logic = null) -> void:
	var va: Dictionary = spec(int(skill.get("id", 0))).get("var_add", {})
	if va.is_empty() or not (u is XActor) or (va.has("need_skill") and not owns(u, va.need_skill)):
		return
	var s := XState.current
	if s != null:
		s.set_variable(int(va["var"]), float(s.variable(int(va["var"]))) + float(XTianqiWeakB1C.repay_var(logic, int(va["var"]), int(va.add))))  # T857：白起欠着杀气时先还债


## 技能行 hp_equalize 加成比例：放完把己方活着的人生命比例拉平到平均值再加这么多（孙权制衡；原版 Before/After Eval 没移植）
static func _hp_equalize(logic, u, skill: Dictionary) -> void:
	var sp := spec(int(skill.get("id", 0)))
	if not sp.has("hp_equalize") or not u.is_alive():
		return
	var mates: Array = logic.alive(logic.actors) if u.is_actor() else logic.alive(logic.enemies)
	if mates.is_empty():
		return
	var plain := XTianqiWeakB5A.equalize_begin(logic, u, skill, mates)  # 弱者专属词条 孙权「制衡分气」（T885）：不多回，记放之前的生命
	var avg := 0.0
	for m in mates:
		avg += float(m.hp) / maxf(1.0, float(m.mhp))
	avg = minf(1.0, avg / mates.size() + (0.0 if plain else float(sp.hp_equalize)))
	for m in mates:
		var to := float(clampi(floori(avg * float(m.mhp)), 1, int(m.mhp)))
		var delta := XTianqiAbyssWeapons.heal_value(logic, u, to - float(m.hp))  # T932 默风再动那次：回上来的减半，拉下去的照旧
		if delta > 0.0:
			delta = XTianqiCombat.heal_amount(m, delta, "other", logic.state)  # T963：制衡拉平血量不是治疗，不吃受疗
		m.hp = float(m.hp) + delta
	if plain:
		XTianqiWeakB5A.equalize_end(logic)


## 技能行 self_hp_to：放完自己的生命降到这个数（诛仙舍身剑·燃血降到 1 点，T881）。返回会掉多少，智能选招拿它当生命代价算
static func self_hp_loss(u, skill: Dictionary) -> float:
	if not (u is XActor) or not cards_flag() or not cards_on():
		return 0.0
	var to := int(spec(int(skill.get("id", 0))).get("self_hp_to", 0))
	return maxf(0.0, float(u.hp) - float(to)) if to > 0 and not XBattleLogic.is_item(skill) and u.is_alive() else 0.0


## 状态行 hp_cost_floor：这条状态的脚本扣我方生命时最低留几点（T908 爱莉律者核心 1306：代价照收，不把队友扣到倒下）。amount 是带负号的扣血量；没写原样返回
static func state_cost(id: int, b, amount: float) -> float:
	if amount >= 0.0 or not (b is XActor) or not has_state(id) or not cards_on():
		return amount
	var r = _states[id]
	if not (r is Dictionary and r.has("hp_cost_floor")):
		return amount
	return minf(0.0, maxf(amount, float(r.hp_cost_floor) - float(b.hp)))


## 状态行 end_down：战斗结束时身上还带着它就倒下，中途被解除不倒（T908 贝吉特超蓝 2774；原版写在移除脚本里，一移除就倒）
static func end_down(id: int) -> bool:
	return has_state(id) and cards_on() and _states[id] is Dictionary and bool(_states[id].get("end_down", false))


## 状态行 taken_pct：带着它受到的直接伤害 +N%（物理、魔法、必中都算；T881 诛仙舍身剑·燃血）。XDamage 的天启篇乘区里乘
static func state_taken_mult(b) -> float:
	if not cards_on():
		return 1.0
	data()  # 表还没读过时先读（T881 复核 P3-3）
	var add := 0.0
	for id in b.state_ids:
		var r = _states.get(int(id))
		if r is Dictionary and r.has("taken_pct"):
			add += float(r.taken_pct) / 100.0
	return 1.0 + add


## 技能行 self_heal {pct, need_skill, pct_with {要有: 比例}}：放完自己回生命上限的这个比例（陈醉拳打完回 10%，酒仙 20%）
## self_mp {pct, need_skill}：同上，回最大魔法的这个比例（T935 白昼·㐅，学了通灵·奥术回 30%）
static func _self_heal(u, skill: Dictionary, logic = null) -> void:
	var g: Dictionary = spec(int(skill.get("id", 0))).get("self_mp", {})
	if not g.is_empty() and u.is_alive() and (not g.has("need_skill") or owns(u, g.need_skill)):
		u.mp = minf(float(u.mmp), float(u.mp) + floorf(float(u.mmp) * float(g.get("pct", 0.0))))
	var h: Dictionary = spec(int(skill.get("id", 0))).get("self_heal", {})
	if h.is_empty() or not u.is_alive() or (h.has("need_skill") and not owns(u, h.need_skill)):
		return
	var pct := float(h.get("pct", 0.0))
	for k in h.get("pct_with", {}):
		if owns(u, k):
			pct = maxf(pct, float(h.pct_with[k]))
	var heal := XTianqiCombat.heal_amount(u, XTianqiAbyssWeapons.heal_value(logic, u, floorf(float(u.mhp) * pct)), "self_cast", logic.state if logic != null else null)  # T932 默风再动那次减半；T963：吃受疗
	if heal > 0.0:
		u.hp = minf(float(u.mhp), float(u.hp) + heal)


## 技能行 consume [状态…]：放完把打到的目标身上这些状态去掉（劲夫乱打引爆怒拳）；consume_keep_with {要有: 几率} 有几率不去
## T899：主动放完结算一次的几个技能行键（追加、公共事件放的不算）：
## - consume_self [状态…]：去掉自己身上这些状态（陈醉拳用掉凝神；伤害已经算完，这一招照吃 +30%）
## - extend_self [{state, turns, need}]：打到目标、自己带着这个状态时多 turns 回合（巨剑术延长酒神，三剑只算主招这一次）
## - end_states [{state, need, to}]：放完挂状态，to＝target 挂给打到的目标（复活招要等人站起来才挂得上），不写挂自己
## - cast_grow 键：成长次数 +1，同一套 grow 规则（希格雯每 every 次涨 per）
static func _end_self(logic, u, f: Dictionary) -> void:
	var sp := spec(int(f.skill.get("id", 0)))
	for id in sp.get("consume_self", []):
		if u.is_state_affected(int(id)):
			u.remove_state(int(id))
	if not (f.targets as Array).is_empty():
		for r in sp.get("extend_self", []):
			var sid := int(r.state)
			if u.is_state_affected(sid) and (not r.has("need") or owns(u, r.need)):
				u.state_turns[sid] = int(u.state_turns.get(sid, 0)) + int(r.get("turns", 1))
	for r in sp.get("end_states", []):
		if r.has("need") and not owns(u, r.need):
			continue
		for t in (f.targets if str(r.get("to", "")) == "target" else [u]):
			if t.is_alive() and XTianqiCombat.foe_lands(logic, u, t, int(r.state)):  # 挂给打到的敌人时看抗性、免疫（T1020 返修 1）；自己和队友照挂
				t.add_state(int(r.state))
	if sp.has("cast_grow") and u is XActor:
		_grow_add(u, str(sp.cast_grow))


## 角色行 charge（白起杀气，第四期待办）：{var, cap, gain {技能号: 点}, gain_crit {need, n}, spend {技能号: [低档, 高档]}, refund_kill {need, rate}, start [{need, n}], full_again 技能号}。
## 卡开着时原版的凝聚／释放公共事件（422／423）从技能上去掉，由这里接管：放 gain 里的招得点（这次行动暴击过、学了 gain_crit.need 再多 n），封顶 cap；
## spend 里的招够高档耗高档、不然耗低档（不够低档不能放，技能行 need_var，见 meets）；这招打倒了目标、学了 refund_kill.need 时返还耗掉的 rate；
## 开战点数归零，专属物 start 给起始点数；学了 full_again 的，点数第一次攒满 cap 的那次行动之后本回合再动一次（每场一次）。伤害的高档加成写在技能的 var_at_least 条件里
static func _charge(logic, u, f: Dictionary) -> void:
	if not (u is XActor) or XState.current == null:
		return
	var ch: Dictionary = data().get("actors", {}).get(str(int(u.actor_id)), {}).get("charge", {})
	if ch.is_empty():
		return
	var s := XState.current
	var vid := int(ch["var"])
	var cap := int(ch.get("cap", 6))
	var sid := str(int(f.skill.get("id", 0)))
	var v := mini(cap, int(s.variable(vid)))
	var before := v
	if ch.get("gain", {}).has(sid):
		var got := int(ch.gain[sid])
		var gc: Dictionary = ch.get("gain_crit", {})
		if bool(f.get("crit", false)) and not gc.is_empty() and owns(u, gc.need):
			got += int(gc.get("n", 1))
		v += XTianqiWeakB1C.repay(logic, u, got)  # 弱者专属词条 白起「长平先赊刀」（T857）：先还债
	if ch.get("spend", {}).has(sid):
		var tiers: Array = ch.spend[sid]
		var cost := int(tiers[1]) if tiers.size() > 1 and v >= int(tiers[1]) else int(tiers[0])
		cost = mini(cost, v)
		if XTianqiWeakB1C.is_loan(logic, u, f.skill):  # T857：赊刀——手上的全付掉，欠的点数见 borrow（最多 owe 点）
			cost = v
			XTianqiWeakB1C.borrow(logic, u, cap - cost)
		v -= cost
		var rk: Dictionary = ch.get("refund_kill", {})
		if not rk.is_empty() and owns(u, rk.need) and (f.targets as Array).any(func(t): return t is XBattler and not t.is_alive()):
			v += XTianqiWeakB1C.repay(logic, u, int(floorf(cost * float(rk.get("rate", 0.5)))))  # T857：返还的也先还债
	v = clampi(v, 0, cap)
	s.set_variable(vid, v)
	if ch.has("full_again") and v >= cap and before < cap and owns(u, ch.full_again) and not bool(u.get_meta("xtq_charge_again", false)) and u.is_alive():
		u.set_meta("xtq_charge_again", true)  # 每场一次：第一次攒满就算用掉，预算不给也不留到下次
		if XTianqiLedger.take_extra(logic, u, "card.full_again"):  # 回合预算（总账期三补）：再动一次是追加行动，和别的共用每回合多 1 次
			logic.current_order.append(u)


## 技能行 ally_state {need, state}：学了 need 时，放完再给生命比例最低的一个队友挂这个状态（诸葛逆天改命：七星续命给队友）
static func _ally_state(logic, u, skill: Dictionary) -> void:
	var r: Dictionary = spec(int(skill.get("id", 0))).get("ally_state", {})
	if r.is_empty() or not (u is XActor) or not owns(u, r.need) or XState.current == null:
		return
	var best = null
	for x in XTianqiBrand.filter_team(logic, u, XState.current.battle_members()):  # T902 不合群：自动挑人，过线的跳过往下挑
		if x != u and x is XActor and x.is_alive() and not x.is_state_affected(int(r.state)) and (best == null or float(x.hp) / maxf(1.0, float(x.mhp)) < float(best.hp) / maxf(1.0, float(best.mhp))):
			best = x
	if best != null:
		best.add_state(int(r.state))


## 技能行 foe_drain：放完敌人全体各掉当前生命的这个比例（首领无效；唐三寄生 0.03）
static func _foe_drain(logic, u, skill: Dictionary) -> void:
	var pct := float(spec(int(skill.get("id", 0))).get("foe_drain", 0.0))
	if pct <= 0.0 or not (u is XActor):
		return
	for e in logic.enemies:
		if e is XEnemy and e.is_alive() and not e.hidden and not (BOSS_RULE and pct_boss(e)):
			e.hp = maxf(1.0, float(e.hp) - floorf(float(e.hp) * pct))


## BattleLogic.battle_skills：角色行 battle_extra [{need, skill}]：带着这件时战斗技能列表多出这一招（诸葛命星：战斗中的五行移位）
static func battle_extra(a) -> Array:
	if not cards_flag() or not (a is XActor) or not cards_on():
		return []
	var out := []
	for r in data().get("actors", {}).get(str(int(a.actor_id)), {}).get("battle_extra", []):
		if owns(a, r.need):
			var rec := XDB.rec("Skills", int(r.skill))
			if not rec.is_empty():
				out.append(rec)
	return out


## BattleLogic.can_use：技能行 need_var {var, min}：变量不够不能放（白起断天休要 3 点杀气）
static func meets(a, skill: Dictionary) -> bool:
	if not (a is XActor) or not cards_flag():
		return true
	var nv: Dictionary = spec(int(skill.get("id", 0))).get("need_var", {})
	if nv.is_empty() or not cards_on() or XState.current == null:
		return true
	return int(XState.current.variable(int(nv["var"]))) >= int(nv.get("min", 0))


static func _consume(logic, u, f: Dictionary) -> void:
	var sp := spec(int(f.skill.get("id", 0)))
	if not sp.has("consume"):
		return
	var keep := 0.0
	for k in sp.get("consume_keep_with", {}):
		if owns(u, k):
			keep = maxf(keep, float(sp.consume_keep_with[k]))
	for t in f.targets:
		for id in sp.consume:
			if t.is_state_affected(int(id)) and not (keep > 0.0 and logic._float("tianqi_skill_on_hit") < keep):
				t.remove_state(int(id))


## 技能行 foe_states [{state, rate}]：对己方放的技能顺带给所有活着的敌人挂状态（签弟忏悔的流离）
static func _foe_states(logic, u, skill: Dictionary) -> void:
	if not (u is XActor) or not u.is_alive():
		return
	for r in spec(int(skill.get("id", 0))).get("foe_states", []):
		for e in logic.alive(logic.enemies):
			if XTianqiCombat.foe_lands(logic, u, e, int(r.state), float(r.get("rate", 1.0)), skill, {}, logic._float("tianqi_skill_on_hit")):  # T1020 返修 1
				e.add_state(int(r.state))


## 上场（出战栏前 4 格）的某名角色学了某技能
static func _ally_has(actor_id: int, skill_id: int) -> bool:
	var s := XState.current
	if s == null:
		return false
	for i in mini(XTianqi.FIGHTERS, s.battle_slots.size()):
		if int(s.battle_slots[i]) == actor_id and s.party.has(actor_id):
			return s.actor(actor_id).skill_ids.has(skill_id)
	return false


# ---- 击杀成长（关羽物攻、张飞生命：每次击杀 +per，封顶 cap；存档 flags.tianqi.skill_grow）----
## 技能行 kill_grow＝成长键；角色行 grow {key, param 能力号, per, cap, need_skill}

static func grow_count(key: String, s = null) -> int:
	if s == null:
		s = XState.current
	var grow = XTianqiSave.peek(s, "skill_grow")
	return int(grow.get(key, 0)) if grow is Dictionary else 0


static func _kill_grow(logic, u, skill, t) -> void:
	if not (u is XActor) or not (skill is Dictionary) or t.is_actor() or not cards_on():
		return
	var key := str(spec(int(skill.get("id", 0))).get("kill_grow", ""))
	var g: Dictionary = data().get("actors", {}).get(str(int(u.actor_id)), {}).get("grow", {})
	if key == "" or str(g.get("key", "")) != key:
		return
	if t.is_alive():
		_seq_pend(logic, "grow", u, skill, t)
		return
	var st := _fstore(logic)
	var seen: Array = st.get("killed", [])
	if seen.has(t):
		return
	seen.append(t)
	st.killed = seen
	_grow_add(u, key)


## 成长次数 +1，封顶 cap÷per（×every）；grow.every＝每多少次才涨一档（T899 希格雯 100）
static func _grow_add(u, key: String) -> void:
	var g: Dictionary = data().get("actors", {}).get(str(int(u.actor_id)), {}).get("grow", {})
	if str(g.get("key", "")) != key or (g.has("need_skill") and not u.skill_ids.has(int(g.need_skill))):
		return
	var cap := roundi(_grow_cap(g, u) / maxf(0.0001, float(g.get("per", 0.01)))) * int(g.get("every", 1))
	var grow: Dictionary = XTianqiSave.section(XState.current, "skill_grow")
	grow[key] = mini(cap, int(grow.get(key, 0)) + 1)
	u.param_mark_dirty()


## XActor.param_rate 包装：击杀成长的能力比率
static func param_rate(a, i: int) -> float:
	if not ENABLED:
		return 1.0
	var g = data().get("actors", {}).get(str(int(a.actor_id)), {}).get("grow")
	if not g is Dictionary or not (g.get("params", [g.get("param", -1)]) as Array).any(func(x): return int(x) == i) or not cards_on():  # params：一次涨几项（白晶晶敏捷、幸运）
		return 1.0
	if g.has("need_skill") and not a.skill_ids.has(int(g.need_skill)):
		return 1.0
	return 1.0 + minf(_grow_cap(g, a), floorf(float(grow_count(str(g.key))) / float(g.get("every", 1))) * float(g.per))


## 成长封顶：cap_with {要有: 封顶} 取最大（齐格鲁德平波 +20% → +30%）
static func _grow_cap(g: Dictionary, a) -> float:
	var cap := float(g.get("cap", 0.0))
	for k in g.get("cap_with", {}):
		if owns(a, k):
			cap = maxf(cap, float(g.cap_with[k]))
	return cap


## 这次行动可以追加的候选：[[技能记录, 几率, 伤害倍率]…]，按表里顺序逐个掷，第一个掷中的追加
static func _follow_of(u: XActor, skill: Dictionary) -> Array:
	if bool(skill.get("_tq_no_follow", false)):
		return []
	var rows: Array = spec(int(skill.get("id", 0))).get("follow", []).duplicate()
	var arow: Dictionary = data().get("actors", {}).get(str(int(u.actor_id)), {})
	for r in arow.get("follow", []):
		var ons: Array = r.get("on", [])
		if ons.is_empty() and (u.is_attack(skill) or not int(skill.get("damage", {}).get("type", 0)) in [1, 5]):
			continue
		if not ons.is_empty() and not ons.has(float(skill.get("id", 0))) and not ons.has(int(skill.get("id", 0))):
			continue
		rows.append(r)
	var out := []
	for r in rows:
		if r.has("need_skill") and not owns(u, r.need_skill):
			continue
		if r.has("need_ally_skill") and not _ally_has(int(r.need_ally_skill[0]), int(r.need_ally_skill[1])):
			continue
		var rate := _rate(u, r)
		if rate <= 0.0:
			continue
		var cast := XTianqiWeakAffix.skill_view(XDB.rec("Skills", int(r.get("cast", skill.get("id", 0)))), u)  # 弱者专属词条：追加招也按本人投影（克洛什极、破改单体）
		if not cast.is_empty():
			out.append([cast, rate, float(r.get("scale", 1.0)), r.get("then", {}), r.get("chain", []), bool(r.get("on_kill", false))])
	return out


## 追加出来的那次伤害倍率（formula 读）
static var follow_scale := 1.0

## 追加打满整招（T016，O-521）：追加出来的技能照正常行动走行动序列（yepSeq）或重复次数，打满全部段数（天罡五雷五段、凌空三式每个敌人三段、
## 霸者连环斩随机三段）；表里追加招的系数都是按「每段」填的。false 回到只 apply 一次（每个目标一段，只打出三分之一到五分之一）
static var FOLLOW_FULL := true

## 给己方放的招后面接的单体攻击打敌人（T855，O-754）：目标原来一律取「这次行动碰过的第一个人」，主招是给自己、队友放的时就打到自己人身上
## （町甄 瑞克五代三招→半伤芝士雪豹、沙和尚 流沙护体→流沙乱舞）。81 号的口含先天序列自己打全体敌人，改不改都一样。主招本来打敌人的（含混乱打到队友）不动。false 回到旧选法
static var FOLLOW_FOE := true


## 先用这次行动里打过、还活着的敌人；没有就照正常行动挑一名（嘲讽、挑衅照认）
static func _follow_foes(logic, u, cast: Dictionary, touched: Array) -> Array:
	var foes := touched.filter(func(t): return t.is_actor() != u.is_actor())
	return [foes[0]] if not foes.is_empty() else logic.targets_for(u, cast)


## 追加释放挂的状态也记施加者（T884）：追加排在主行动收尾之后，那时「当前出手者」已经清掉，挂上的持续伤害找不到施加者，
## 就拿中招的人自己的能力算（曹操霸者连环斩叠的霸道真气每跳只有 1 点）。false 回到不记
static var FOLLOW_ACTING := true


## 放一次追加（或 then 接的招）：画面一条 action，再按 FOLLOW_FULL 打满或只打一段
static func _cast(logic, u, cast: Dictionary, targets: Array) -> Array:
	var before := XTianqiQiyinEffects.fu_snap(logic, u)  # T240：追加释放打倒的记进七印的追加击倒窗口（窗口只在行动者自己的 act 收尾开着）
	XTianqiOrbSets.begin_exec(logic, u)  # T764 R1（P3-1）：追加物理释放共享本帧剑魄并在追加结束消耗，不白吃
	var acting := XImportedBalance.acting_battler()
	if FOLLOW_ACTING:
		XImportedBalance.set_acting(u)
	var logs := _cast_run(logic, u, cast, targets)
	XImportedBalance.set_acting(acting)
	XTianqiOrbSets.end_exec(logic, u)
	XTianqiQiyinEffects.fu_note(logic, u, before)
	return logs


static func _cast_run(logic, u, cast: Dictionary, targets: Array) -> Array:
	var main_snap := _cast_main(logic, u, cast, targets)  # T642：追加的全体招也分主副；T643（P2-1）收尾复原本次写入
	var logs := [{"type": "action", "user": u, "skill": cast, "views": logic.views()}]
	if not FOLLOW_FULL:
		for t in targets:
			logs.append_array(logic.mark_views([logic.apply(u, cast, t)]))  # 打完当场取画面快照（评审 v0.1 第 8 条）
	elif XActionSequence.has_sequence(cast):
		logs.append_array(XActionSequence.create(logic, u, cast, targets).run())  # 同 XBattleLogic.execute 的序列路：段数在序列里
		_confirm_kills(logic)  # T232 R1：序列跑完、IMMORTAL 已解除，认这一招打倒的
	else:
		for t in targets:
			for i in range(maxi(1, int(cast.get("repeats", 1)))):
				if not t.is_alive() or not u.is_alive():
					break
				logs.append_array(logic.mark_views([logic.apply(u, cast, t)]))
		for t in targets:
			t.param_refresh()
			logic.stale_refreshed(t)
	_cast_main_restore(main_snap)
	return logs


static func end_action(logic, u, skill) -> Array:
	var logs := []
	if not logic.has_meta("xtqs"):
		return logs
	_confirm_kills(logic)  # T232 R1：主行动的序列已收尾，认待定击倒（行动帧还在，kill_tp 认得到）
	if u is XActor and u.has_meta("xtq_cnext_on") and int(_fstore(logic).depth) == 0:
		u.remove_meta("xtq_cnext_on")
		u.set_meta("xtq_cnext_turn", int(logic.turn))
	logs.append_array(_guard(logic, u))
	var st := _fstore(logic)
	var f: Dictionary = st.act
	st.act = {}
	if int(st.depth) == 0:
		_act_skill = 0
	if int(st.depth) == 0 and not f.is_empty() and is_same(f.u, u):
		logs.append_array(XTianqiWeaponRework.splash(logic, f))  # T771 紫霞剑气溅射
		_var_add(u, f.skill, logic)
		_foe_states(logic, u, f.skill)
		if bool(spec(int(f.skill.get("id", 0))).get("tp_drain", false)):
			XTianqiWeakB1C.note_drain(logic, u, f.skill, float(u.tp))  # 弱者专属词条 天蓬「天蓬神力」（T857）：耗掉的 TP 一半存成余气
			u.tp = 0.0  # 技能行 tp_drain：放完耗光 TP（天蓬神霄净世诀）
		_consume(logic, u, f)
		_end_self(logic, u, f)
		_charge(logic, u, f)
		_ally_state(logic, u, f.skill)
		_foe_drain(logic, u, f.skill)
		if bool(spec(int(f.skill.get("id", 0))).get("free_action", false)) and u.is_alive():
			# 回合预算（伤害加成总账期三）：不造成伤害的不占预算（记 free），造成伤害的占（"card.free_action"）
			var dmg := int(f.skill.get("damage", {}).get("type", 0)) in [1, 2, 5, 6]
			if not dmg:
				XTianqiLedger.note_free(logic, u)
			if not dmg or XTianqiLedger.take_extra(logic, u, "card.free_action"):
				logic.current_order.push_front(u)  # 技能行 free_action：不占行动，放完马上再动一次（诸葛命星：战斗中切五行）
		_hp_equalize(logic, u, f.skill)
		u.hp = float(u.hp) - self_hp_loss(u, f.skill)
		_self_heal(u, f.skill, logic)
		var tp_act := float(spec(int(f.skill.get("id", 0))).get("tp_act", 0))
		for k in spec(int(f.skill.get("id", 0))).get("tp_act_with", {}):  # {要有: 多回的 TP}
			if owns(u, k):
				tp_act += float(spec(int(f.skill.id)).tp_act_with[k])
		if tp_act > 0.0 and u.is_alive():  # T848 R1：技能行 tp_act：放完一次回一次 TP，不随段数、目标数翻倍，打空也回（小明常规招）
			u.tp = float(u.tp) + XTianqiFamineAlien.tp_gain(logic, u, tp_act)
		if u.is_alive() and not bool(spec(int(f.skill.get("id", 0))).get("self_states_on_hit", false)):  # T268：带 self_states_on_hit 的已在命中时挂过
			for sid in spec(int(f.skill.get("id", 0))).get("self_states", []):  # 技能行 self_states：放完给自己挂状态（高松灯碧天独行：之后 2 回合暴击 +20%、承伤 +20%）
				put_own_state(u, u, int(sid), func(): u.add_state(int(sid)))
		if spec(int(f.skill.get("id", 0))).has("nanoha"):  # 技能行 nanoha：奈叶的姿态和穹极（T912）
			XNanoha.stance(logic, u, f.skill)
		if spec(int(f.skill.get("id", 0))).has("mp_drain"):  # 技能行 mp_drain：放完扣掉当前魔法的这个比例（莉娜炎帝 0.5）
			u.mp = float(u.mp) * (1.0 - float(spec(int(f.skill.id)).mp_drain))
		var back: Dictionary = spec(int(f.skill.get("id", 0))).get("mp_back", {})  # T941 技能行 mp_back {need, rate}：放完（扣完 mp_drain 后）回最大魔法的这个比例（莉娜离火：炎帝 20%）
		if not back.is_empty() and u.is_alive() and owns(u, back.need):
			u.mp = minf(float(u.mmp), float(u.mp) + float(u.mmp) * float(back.rate))
	if int(st.depth) > 0 or f.is_empty() or not is_same(f.u, u) or not (u is XActor) or not u.is_alive() or not cards_on():
		return logs
	var cands := _follow_of(u, f.skill)
	var used := int(st.used.get(u, -1)) == int(logic.turn)
	# 天启篇弱者专属词条批 2 魔雷老人「蓄雷」：五雷不再掷，按格落（落雷仍是原生追加，占本回合的追加次数）
	var wb := XTianqiWeakB2.thunder(logic, u, cands, used)
	logs.append_array(wb.logs)
	# 弱者专属词条：批 1A（T855）改成攒着放的那一份原生追加不掷；卡 1B（T856）雪清寒「踏雪」冰锥雨不再追加落雪剑
	cands = XTianqiWeakB1B.drop_follow(logic, u, f.skill, XTianqiWeakStock.mask(logic, u, wb.cands))
	cands = XTianqiWeakB3B.follow(logic, u, f.skill, cands)  # 卡 3B（T911）：沙和尚护体后不接乱舞
	cands = XTianqiWeakB5A.follow(logic, u, f.skill, cands)  # 卡 5A（T885）：雷加尔兽魂按出招定、花木兰不追天崩击、小痔追加不带冰冷
	cands = cands.filter(func(c): return not XTianqiWeakC2B.drops_follow(logic, u, c[0]))  # 卡 2B（T883）孙悟空：小元气弹没有余波
	if not (wb.fall as Array).is_empty():
		st.used[u] = int(logic.turn)
		st.depth = int(st.depth) + 1
		follow_scale = float(wb.fall[1]) / 100.0 * float(wb.fall[3])
		logs.append_array(_cast(logic, u, wb.fall[0], [wb.fall[2]]))
		follow_scale = 1.0
		st.depth = int(st.depth) - 1
		return logs
	if used:
		return logs
	var alive: Array = f.targets.filter(func(t): return t.is_alive())
	cands = cands.filter(func(c): return c.size() < 6 or not c[5] or alive.size() < f.targets.size())  # 追加行 on_kill：这次行动打倒过目标才追（T1029）
	var hit := []
	for c in cands:
		if logic._float("tianqi_skill_follow") < float(c[1]):
			hit = c
			break
	if hit.is_empty():
		return logs
	var cast: Dictionary = XTianqiWeakB2A.follow_form(logic, u, hit[0])  # 弱者专属词条 吕布（T882）：灭爸再放鬼神连环击照首放每段的打法
	# 追加的是全体技（敌方全体 2、我方全体 8）时打全场（单体治疗后接全体治疗、炎帝打倒目标后的余焰）；否则打这次行动打到、还活着的目标
	var targets: Array = alive if alive.size() <= 1 else [alive[0]]
	match int(cast.get("scope", 1)):
		2:
			targets = logic.alive(logic.enemies)
		8:
			targets = XTianqiBrand.filter_team(logic, u, logic.alive(logic.actors))  # T902 不合群：追加的全体治疗同一道
	if FOLLOW_FULL and int(cast.get("scope", 1)) in [3, 4, 5, 6]:
		targets = logic.targets_for(u, cast, alive[0] if not alive.is_empty() else null)  # 随机几段（霸者连环斩、一石三鸟）照正常行动随机挑敌人
	if FOLLOW_FOE and int(cast.get("scope", 1)) == 1 and int(f.skill.get("scope", 1)) in [7, 8, 9, 10, 11]:
		targets = _follow_foes(logic, u, cast, alive)
	if hit.size() > 5 and hit[5] and int(cast.get("scope", 1)) == 1:
		targets = _follow_foes(logic, u, cast, alive)  # on_kill：原来那个倒了，换一个还站着的
	if targets.is_empty():
		return logs
	st.used[u] = int(logic.turn)
	# 天启篇弱者专属词条批 2 艾坤「一坤年之威」：球来已过全部检查、即将结算——取消，改成传球库存补到 3（复用这一次抽样）
	var wp := XTianqiWeakB2.intercept_pass(logic, u, cast)
	if not wp.is_empty():
		logs.append_array(wp)
		return logs
	st.depth = int(st.depth) + 1
	follow_scale = float(hit[2])
	XTianqiWeakB5A.casting(logic, u, cast)  # T885 雷加尔：记图腾
	logs.append_array(_cast(logic, u, cast, targets))
	XTianqiWeakB5A.casted(logic, u, cast, targets)
	# 追加行 chain [技能号…]：同一次追加里依次接着放（非天剑*唯一 → 三尊封神剑火、冰、神圣），都打当时还活着的全体敌人，只占一次追加
	for cid in (hit[4] if hit.size() > 4 else []):
		var foes: Array = logic.alive(logic.enemies)
		var link := XDB.rec("Skills", int(cid))
		if foes.is_empty() or link.is_empty() or not u.is_alive():
			break
		logs.append_array(_cast(logic, u, link, foes))
	follow_scale = 1.0
	# 追加之后再接一招（then：{cast, rate, need_skill}，比如兽魂之力后心无旁羁的苍龙之力）
	var then: Dictionary = hit[3] if hit[3] is Dictionary else {}
	var on_kill := bool(then.get("on_kill", false))  # then.on_kill：这次行动打倒过目标才接（莉娜最后的丸子），目标改成还活着的敌人
	if on_kill and not (f.targets as Array).any(func(t): return not t.is_alive()):
		then = {}
	if not then.is_empty() and (not then.has("need_skill") or owns(u, then.need_skill)) and u.is_alive():
		var nxt := XDB.rec("Skills", int(then.get("cast", 0)))
		var left: Array = logic.alive(logic.enemies) if on_kill else targets.filter(func(t): return t.is_alive())
		if not nxt.is_empty() and not left.is_empty() and logic._float("tianqi_skill_follow") < float(then.get("rate", 0.0)):
			logs.append_array(_cast(logic, u, nxt, [left[0]]))
	st.depth = int(st.depth) - 1
	return logs



# ---- 原生反击（T016 欠账 2：布兰德瓦登）----
## 技能行 counter {cast 反击招, scale 伤害倍率}：学了这招的角色被物理攻击、照原生反击率（cnt）掷中时，这一段先正常挨打、再用 cast 反击出手者
## （不吞掉这一下；招照正常结算，凌空斩回 10 TP 照给）；同一个敌人的一次行动只掷一次（打到他的第一段时掷，没中这次行动就不再反；
## COUNTER_ONCE，项目经理cc 11-16 定，理由：每段掷到中为止时五段怪约 83% 必反，和护短一次行动掷一次不一致；false 回到每段都掷）。
## 技能行 counter_next 倍率：反击后自己下一次造成伤害的行动 ×倍率（牛马之魂 1.2，用掉就清、不叠加、每回合最多挂 1 次；防御、物品、
## 不造成伤害的技能不消耗，项目经理cc 11-16 定）。开战和战斗结束清掉（clear_marks）。
## 开关 NATIVE_COUNTER、COUNTER_ONCE（O-522）：false 回到原版（反击代替挨打、全伤普攻）
static var NATIVE_COUNTER := true
static var COUNTER_ONCE := true


## 这名角色的重构反击规格（没有＝null，走原版反击）
static func counter_rule(t):
	if not NATIVE_COUNTER or not (t is XActor) or not cards_on():
		return null
	data()
	for id in _counter_ids:
		if owns(t, id):
			return spec(id).counter
	return null


static func invoke_counter(logic, u, skill: Dictionary, t, cnt: float) -> Array:
	var st := _fstore(logic)
	var once: Dictionary = st.get("countered", {})
	if COUNTER_ONCE and once.get(t, -1) == int(st.get("seq", 0)):
		return logic._invoke_normal(u, skill, t)  # 这次行动已经掷过：不再掷
	once[t] = int(st.get("seq", 0))
	st.countered = once
	if logic._float("counter") >= cnt:
		return logic._invoke_normal(u, skill, t)
	var rule: Dictionary = counter_rule(t)
	var hit: Array = logic._invoke_normal(u, skill, t)
	if is_same(logic._last_receiver, t) and t.is_alive() and logic.can_move(t) and u.is_alive():
		var cast := XDB.rec("Skills", int(rule.get("cast", 0)))
		var c: Array = logic._counter_attack(u, t, cast, float(rule.get("scale", 1.0)))
		c[0].after_hit = true  # 画面：同一次 invokeAction（同敌人挨打后反击）
		hit.append_array(c)
		_arm_next(logic, t)
	return hit


## T941：装备行 counter {cast 反击招, rate 几率, scale 伤害倍率}（沙和尚含责：被打时 20% 反击一次怒击）。敌人的招打中掉血、
## 自己还活着能行动才掷；敌人一次行动只掷一次（同 COUNTER_ONCE），反击、反射里再挨打不掷。原生反击走另一条路，两边不会同一段都出。
static func gear_counter(logic, u, t, logs: Array) -> Array:
	if not (t is XActor) or u is XActor or counter_depth > 0 or not cards_flag() or not cards_on() or XHangUpHeartsteel.suppress_party_offense(logic):  # 挂机心钢时我方不反击、不反射，同 _invoke_core
		return []
	data()
	var rule := {}
	for e in t.equip_list():
		var sp = _gear.get(gear_key(e), {})
		if sp is Dictionary and sp.has("counter"):
			rule = sp.counter
			break
	if rule.is_empty() or not is_same(logic._last_receiver, t) or not t.is_alive() or not logic.can_move(t) or not u.is_alive():
		return []
	if not logs.any(func(r): return r is Dictionary and str(r.get("type", "")) == "hit" and is_same(r.get("target"), t) and float(r.get("hp", 0.0)) > 0.0):
		return []
	var st := _fstore(logic)
	var once: Dictionary = st.get("gear_countered", {})
	if once.get(t, -1) == int(st.get("seq", 0)):
		return []
	once[t] = int(st.get("seq", 0))
	st.gear_countered = once
	if logic._float("counter") >= float(rule.rate) * XTianqiHorsemen.counter_mult(logic, t):
		return []
	var c: Array = logic._counter_attack(u, t, XDB.rec("Skills", int(rule.cast)), float(rule.get("scale", 1.0)))
	if not c.is_empty():
		c[0].after_hit = true
	return c


static func _arm_next(logic, t: XActor) -> void:
	data()
	for id in _counter_next_ids:
		if owns(t, id) and int(t.get_meta("xtq_cnext_turn", -1)) != int(logic.turn):
			t.set_meta("xtq_cnext", float(spec(id).counter_next))
			return


static var counter_depth := 0  # 正在结算原生反击（XBattleLogic._counter_attack 加减）


## 这次行动造成伤害吗（牛马之魂只给造成伤害的行动）：技能（不是物品、不是防御），伤害类型 HP／MP 伤害或吸收
static func _deals_damage(logic, skill) -> bool:
	if not (skill is Dictionary) or skill.is_empty() or XBattleLogic.is_item(skill):
		return false
	if int(skill.get("id", 0)) == XBattleLogic.GUARD_SKILL:
		return false
	return int(skill.get("damage", {}).get("type", 0)) in [1, 2, 5, 6]


## 本场标记（牛马之魂反击后加成）：开战（start_turns）和战斗结束（XBattleLogic.end_battle）清
const MARKS := ["xtq_cnext", "xtq_cnext_on", "xtq_cnext_turn"]
## 只在开战、战斗结束清的（换下换上不清）：重伤加深层数与本回合已加重记号、挂状态流水号
const FIGHT_MARKS := [WOUND_STACK_META, WOUND_TURN_META, WOUND_FULL_META, PUT_META]


## 开战（XBattleLogic._start_battle_effects）和战斗结束：全队（含助力位、替补）和敌人一起清
static func clear_fight(logic) -> void:
	XTianqiOldSkills.zhang_clear(logic)
	var all: Array = logic.actors + logic.enemies
	if logic.state != null:
		all = all + logic.state.members()
	clear_marks(all)
	for b in all:
		if b is Object:
			for k in FIGHT_MARKS:
				if b.has_meta(k):
					b.remove_meta(k)


static func clear_marks(list: Array) -> void:
	for a in list:
		if a is Object:
			for k in MARKS:
				if a.has_meta(k):
					a.remove_meta(k)
			for k in a.get_meta_list():  # T644（小A 核 P2-4）：准备回合记号 xtq_prep_turn_<技能号> 开战／战后一并清
				if str(k).begins_with(PREP_META):
					a.remove_meta(k)


static func finish(logic) -> void:
	clear_fight(logic)
	counter_depth = 0
	_mains.clear()


# ---- 护短（T016 欠账 3：张三丰）----
## 技能行 guard {cast, rate, scale, per_turn}：学了这招的角色，敌人一次行动全部结算完、这次行动有效命中过（扣了血）他以外的队友时，
## 掷一次 rate，中了对出手的敌人放 cast（伤害 × scale，打满段数；不触发太极再释放：去掉效果 44），每回合最多 per_turn 次；
## 他活着、能行动、出手的敌人活着才掷，不满足不扣次数。技能行 guard_note_remove：重构护短开着时从这些技能备注里去掉的标签
## （5859／5861 开局给全队挂 2007 太极反击，原版护短走它预约公共事件 1605）。开关 GUARD（O-523）：false 回到原版护短
static var GUARD := true


static func _guard(logic, u) -> Array:
	var logs := []
	if not GUARD or u is XActor or u == null or not cards_on():
		return logs
	var st := _fstore(logic)
	if int(st.depth) > 0:
		return logs
	var hit: Array = st.get("guard_hit", [])
	st.guard_hit = []
	data()
	if hit.is_empty() or not u.is_alive():
		return logs
	for z in logic.actors:
		var g := {}
		for id in _guard_ids:
			if owns(z, id):
				g = spec(id).guard
				break
		if g.is_empty() or not z.is_alive() or not logic.can_move(z) or not u.is_alive():
			continue
		if XTianqiWeakB2.masks_guard(logic, z):
			continue  # 弱者专属词条批 2B 张三丰「太极宗师」戴着：原生护短整个关（太极宗师在敌人这一根收尾时另算）
		if not hit.any(func(x): return not is_same(x, z)):
			continue
		var used: Dictionary = st.get("guard_used", {})
		var key := "%d:%d" % [z.get_instance_id(), int(logic.turn)]
		if int(used.get(key, 0)) >= int(g.get("per_turn", 2)):
			continue
		if logic._float("tianqi_skill_guard") >= float(g.get("rate", 0.0)) * XTianqiHorsemen.counter_mult(logic, z):
			continue
		used[key] = int(used.get(key, 0)) + 1
		st.guard_used = used
		var cast: Dictionary = XDB.rec("Skills", int(g.cast)).duplicate(true)
		cast.effects = (cast.get("effects", []) as Array).filter(func(e): return int(e.get("code", 0)) != 44)
		st.depth = int(st.depth) + 1
		var prev := follow_scale
		follow_scale = float(g.get("scale", 1.0))
		XTianqiWeakAffix.push_kind(logic, XTianqiWeakAffix.COUNTER)  # 弱者专属词条（T035）：护短是队友对敌人这次行动的反应，同原生反击记 COUNTER，打混子不记「不服」
		var part := _cast(logic, z, cast, [u])
		XTianqiWeakAffix.pop_kind(logic)
		follow_scale = prev
		st.depth = int(st.depth) - 1
		if not part.is_empty():
			part[0].guard = true
		logs.append_array(part)
	return logs


# ---- 变招（替换这次放的技能：克比六式这类按几率换招；原版的 ChangeTo 在表里删掉时用）----
## 技能行 variants [{cast, rate, need_skill, rate_with}]：按顺序逐个掷，第一个掷中的换掉
## T644（T628 v1.1 §1.2「准备」、§6 第 3 件 A；小o 核 P1-1）：技能行 prep {state, cast}＝每次施放前紧挨着准备 1 回合。
## 身上没有准备状态（或是本回合才挂上的）→ 这次行动换成准备招 cast（不出伤、不付本招消耗与冷却，放完挂 state，见 cast 行 self_states）；
## 有、且是之前回合挂上的 → 照常放本招并去掉准备状态。准备状态 2 回合、回合末减，下一回合不放就过期。表里 prep 只写在 tune.T644（米拉黑日焚界），
## 关 XTianqiBase.TUNE_T644＋reload_table() 就没有这一步。返回 null＝不换
const PREP_META := "xtq_prep_turn_"


## 准备阶段（只读，智能 AI 用；判法同 _prep_change）：""＝没有 prep 或卡没开；"ready"＝上一回合已准备、这次放出；
## "same"＝本回合刚准备过（同回合再选仍只准备）；"prep"＝这次只会准备
static func prep_phase(logic, u, rec: Dictionary) -> String:
	if not (u is XActor) or not cards_on():
		return ""
	var pr = spec(int(rec.get("id", 0))).get("prep")
	if not (pr is Dictionary) or (pr as Dictionary).is_empty():
		return ""
	var st := int(pr.get("state", 0))
	var turn := int(logic.turn) if logic != null else 0
	var key := PREP_META + str(int(rec.get("id", 0)))
	if st > 0 and u.is_state_affected(st):
		return "ready" if int(u.get_meta(key, turn)) < turn else "same"
	return "prep"


## 离场（天启篇助力位换人）：去掉身上的准备状态和准备记号，换回来要重新准备（小A 核 P2-4）
static func prep_leave(logic, u) -> void:
	if not (u is Object):
		return
	for k in u.get_meta_list():
		if not str(k).begins_with(PREP_META):
			continue
		var pr = spec(int(str(k).substr(PREP_META.length()))).get("prep")
		var st := int(pr.get("state", 0)) if pr is Dictionary else 0
		if st > 0 and u.is_state_affected(st):
			if logic != null:
				logic._state_remove(u, st)
			else:
				u.remove_state(st)
		u.remove_meta(k)


static func _prep_change(logic, u, skill: Dictionary):
	var pr = spec(int(skill.get("id", 0))).get("prep")
	if not (pr is Dictionary) or (pr as Dictionary).is_empty():
		return null
	var st := int(pr.get("state", 0))
	var key := PREP_META + str(int(skill.get("id", 0)))
	var turn := int(logic.turn) if logic != null else 0
	if st > 0 and u.is_state_affected(st) and int(u.get_meta(key, turn)) < turn:
		u.remove_state(st)
		u.remove_meta(key)
		return null
	var cast := XDB.rec("Skills", int(pr.get("cast", 0)))
	if cast.is_empty():
		return null
	u.set_meta(key, turn)
	return cast


static func change_to(logic, u, skill):
	if not (skill is Dictionary) or skill.is_empty() or not (u is XActor) or not cards_on():
		return skill
	var prepped = _prep_change(logic, u, skill)
	if prepped != null:
		return prepped
	var rows: Array = spec(int(skill.get("id", 0))).get("variants", [])
	for r in rows:
		if r.has("need_skill") and not owns(u, r.need_skill):
			continue
		var rate := _rate(u, r)
		if rate > 0.0 and logic._float("tianqi_skill_variant") < rate:
			var cast := XDB.rec("Skills", int(r.cast))
			if not cast.is_empty():
				return XTianqiWeakStock.star_form(logic, u, skill, cast)  # 弱者专属词条 智甚（T855）：多出的星先存着
	return XTianqiWeakStock.star_form(logic, u, skill, skill)
