class_name XTianqiBase
extends RefCounted
## 【cc·T081·未经审查】天启篇基础数值重构期四暗装接线（设计仓库《天启篇_基础数值重构_v0.4》第七节第 2 条、第十节 T012-b）。
## 一个总开关 PHASE4（默认关，T012-c 翻），下面这些只认它（关着＝现在的行为，逐字节不变）：
##
## | 行 | 开着 | 关着 | 接在哪 |
## |---|---|---|---|
## | 角色卡 | 开 | 关（XTianqiSkills.CARDS 只剩测试隔离用） | XTianqiSkills.cards_on |
## | 角色本体 | 读标准线（base_line.json） | 原版职业曲线 | XActor.param_base_direct → param_base |
## | 原版境界被动 | 数值标签全拦（REALM_OFF；圣者境界／雷劫淬炼／半步圣人 8 个号） | 照原版 | XDB.rec → realm_rec |
## | 职业属性倍率 | 不算（职业特性 21：惠惠魔攻 ×3、蕾姆生命 ×2.5 等；CLASS_RATE_OFF） | 照算 | XActor.param_rate → class_rate_strip |
## | 装备八项 | gear_base.json 新底子＋换算后的词缀、镶嵌、宝珠 | 实例 params | XTianqiGear.effective_params（T104；读八项的地方都走它，清单在交付单） |
## | K（天启注视） | combat_rules.base_damage × 每人乘数口子 | 1 | XTianqiCombat.dealt_parts |
## | 守层者三张表 | balance_table.guardian_phase4（T012-c 量；缺就退回旧表并警告一次） | 代码里的旧表 | XGuardianRework |
## | 治疗 ×5 | 不乘 | 照乘 | XTianqiNoDiffPassive.confirm_rows（skipTypesAny 放 3、4，不论目标；T214） |
## | 绝对值清单 | abs_rescale.json 换算后的数 | 原数 | abs_value（各结算处） |
## | 状态 <G_ShuXing> 固定加减（T228，ABS_SHUXING 可单独关） | 持有者该项 × abs_rescale.json state_shuxing 的整数 % | 原数 | XBattler.param_state → shuxing_value |
## | 公式型状态持续伤害的固定底数（T246，ABS_DOT_FORMULA 可单独关） | 持有者生命上限 × abs_rescale.json state_dot 的整数 %（只换底数，a.atk×7 等照旧，算完 max 0） | 原公式 | XExtDot._one → dot_program |
## | 技能固定回复、固定吸取的底数（T243，ABS_SKILL 可单独关） | 对象生命／魔法上限 × abs_rescale.json skill_fixed_heal／skill_fixed_drain 的整数 %（只换底数，a.mat×N 等照旧） | 原公式 | XFormulaExecution.run_item → skill_formula |
## | 首领生命临时折算 U（整数百分比） | combat_rules.boss_hp_temp_unit | 100 | XTianqiHorsemen |
## | 单段上限、九线爆伤、秘籍格 | skill_rework.rules.single_hit_cap、damage_ledger.phase4 | 现在的键 | XTianqiSkills.formula、XTianqiLedger.apply_nine_cap |
##
## 全部只在代码和表里，不写存档；西游档（XTianqi.active 为假）一律走「关着」那一套。
## 熟练度（XTianqiSkills.MASTERY）照稿单独一个开关，翻开关那张卡（T012-c）和总开关一起改默认值。

const LINE_PATH := "res://modes/xiyou/tianqi_data/base_line.json"
const ABS_PATH := "res://modes/xiyou/tianqi_data/abs_rescale.json"
const STATS := ["mhp", "mmp", "atk", "def", "mat", "mdf", "agi", "luk"]
## 面板、伤害详情里 K 那一行（T996：base_damage=1.0 时隐藏，仅回退 K!=1 时显示）
const GAZE_NAME := "天启注视"

## 总开关（暂名，稿第七节第 2 条）。只在代码里改；T220（T012-c）翻成 true，false＝回退到期四前。
static var PHASE4 := true
## 【cc·T082】职业上的属性倍率（特性 21）在期四里不算：本体已经是「标准线×职责模板」，职业曲线不读（稿第四节），
## 职业特性里的倍率是同一份差异的另一半（惠惠魔攻 ×3、蕾姆生命 ×2.5、绯红蔷薇双攻 ×2、钟离生命 ×1.5、西西卡双攻 ×1.2、病娇幸运 ×5、嫦娥魔法 ×5）。
## 角色卡都没写保留它们；T082 第 1 步量出惠惠强者 585 万＞超强者，查出是这一条。false＝照算（回退）
static var CLASS_RATE_OFF := true
## 【cc·T082】原版通用境界被动（圣者境界 5707/5778/8083/9976、雷劫淬炼 5714/9982、半步圣人 5777/10018，22 人 81 级会学）不在角色卡里，
## 期四开着时数值标签按角色卡同一张 note_remove 表全拦（协调 11-17 同意：Kyo 已定天启篇境界整套重做、原版这几招不沿用、不参与标定）。
## T082 量 K：拳一 163 靠 9976＋10018 爆伤 +200%、终伤 +200%，峰值是第二名超强者的 5 倍。false＝照原版（回退）
static var REALM_OFF := true
## T163（D189，Kyo 11-18）：标定后逐个调角色的覆盖层（skill_rework.json、base_line.json 的 tune.D189）；false＋XTianqiSkills.reload_table() 照覆盖前
static var TUNE_D189 := true
## T191（D200 A，Kyo 11-18）：原卡小数系数全表取整的覆盖层（skill_rework.json 的 tune.D200，叠在 D189 之后）；false＋XTianqiSkills.reload_table() 照取整前
static var TUNE_D200 := true
## T192（D198 A，Kyo 11-18）：偏弱超强者 9 人往上调的覆盖层（skill_rework.json 的 tune.D198，叠在 D200 之后；含 cap_hits）；false＋XTianqiSkills.reload_table() 照调前
static var TUNE_D198 := true
## T204（D208 A，Kyo 11-18）：宿傩终式按段打、每段不超单段上限的覆盖层（skill_rework.json 的 tune.D208，叠在 D198 之后；10245 的 terminal_hits）；false＋XTianqiSkills.reload_table() 照一段
static var TUNE_D208 := true
## T204＋T209（D209 ABA，Kyo 11-18）：超强者按 Kyo 名次重排的覆盖层（skill_rework.json 的 tune.D209，叠在 D208 之后；可往下调）；false＋XTianqiSkills.reload_table() 照 D208
static var TUNE_D209 := true
## T496（D287 路线一，Kyo 11-25 事项 55）：档位倍率 1.0/1.5/2.5 不动，把超强者主招等效总系数按炼狱 80% 实测收拢（8～11 只是起点，实落约 2～13）、五人离群一起修的覆盖层（skill_rework.json 的 tune.D287，叠在 D209 之后）；false＋XTianqiSkills.reload_table() 照 D209
static var TUNE_D287 := true
## T644（T628 v1.1 K-D，Kyo 12-01 事项 125 第六节第 3、4、5、7 件）：剑九可重复（冷却 6）、徐凤年普攻进常规档、甚尔释魂刀归爆发（冷却 3、两段）、米拉黑日焚界准备 1 回合、拳一每拳物攻 2 的覆盖层
## （skill_rework.json 的 tune.T644，叠在 D287 之后；同开关管 XToji 天启篇释魂刀两段、XTianqiSkills.attack1_formula 读 actors.<id>.attack1）；false＋XTianqiSkills.reload_table() 照 D287
static var TUNE_T644 := true
## T643（T628 v1.1 K-C，Kyo 12-01 事项 125 全按推荐，第 9 件选 A）：13 名输出型超强者（渡鸦、米拉、拳一、饿狼、宿傩、五条悟、徐凤年、奈叶、三笠、甚尔、狂刀、黄泉、流萤）
## 新口径落表＋全体招主副分算（sub_coef）＋渡鸦／三笠／流萤伤池压至 ≤×1.3；false＋XTianqiSkills.reload_table() 回退至 T644
static var TUNE_T643 := true
## T645（D304 K-E）：辅助出伤档。关后 reload_table() 回到 D287 的辅助招和单段待拆名单。
static var TUNE_T645 := true
## T783（D344，Kyo 12-09）：启封必中稀有化覆盖层（skill_rework.json 的 tune.T783：对敌主动技归位物/魔 hit_type=1/2、
## 按档白名单 certain_hit=true 走 XBattleLogic.certain_hit、21 个必中被动改命中 +15%～25%、卡面同步）。false＋XTianqiSkills.reload_table() 回退。
static var TUNE_T783 := true
## T838（D469，Kyo 12-17 事项 73）：启封复量收高覆盖层（skill_rework.json 的 tune.T838A：诛仙本体物攻倍率 ×3→×1.6（traits_set）、
## 惠惠三招、希格雯、桑克莱、涅斐莉、窃格瓦拉主招系数；咩咩子破棘灭尽旋 ×0.7 在 XTianqiMiemiezi 读同一开关）。false＋XTianqiSkills.reload_table() 回退
static var TUNE_T838A := true
## T838（D470）：钟离（天星·陨、地心·岩脊）、谷雨按生命算的伤害压到 225 万以下的覆盖层（tune.T838B；护盾、治疗、储备上限不动）。false＋reload_table() 回退
static var TUNE_T838B := true
## T863：马宝国 3896 六段都打所选敌人（原版后 4 段写成我方全体）的覆盖层（tune.T863）。false＋XTianqiSkills.reload_table() 回退
static var TUNE_T863 := true
## T874：替换普攻的四件装备（tune.T874：蛇发女妖之弓改回全体、至臻霸王丸改走替换普攻、卡面）。false＋XTianqiSkills.reload_table() 回退
static var TUNE_T874 := true
## T899：动作脚本、公共事件里漏删的旧增益按设计稿删掉或改数的覆盖层（skill_rework.json 的 tune.T899，叠在最后；公共事件那半在 XTianqiOldSkills.DROP）。false＋XTianqiSkills.reload_table() 回退
static var TUNE_T899 := true
## T935：代码和设计稿对不上的招照设计稿改：解、捌、释魂刀无视物抗只减一次（XSukuna／XToji／XTianqiSkills.damage_ops），碎月穿霜扩散 50%（XYomiJingliu），
## 山河击蓄势按启封缩放（XYunshang），其余在 skill_rework.json 的 tune.T935（叠在最后）。false＋XTianqiSkills.reload_table() 回退
static var TUNE_T935 := true
## T941：装备上写了没生效的接上（tune.T941，叠在最后）：承伤、回复改成特性，冒号后多空格、写错号、重名必中标签，离火回蓝、鸣贝群疗、含责反击怒击。
## false＋XTianqiSkills.reload_table() 回退
static var TUNE_T941 := true
## T952：状态上写了效果、实战没生效的接上（tune.T952，叠在最后）：<G_ShuXing> 多空格、没写进标签，重伤 53 禁疗，下一击类（next_strike），说明写错的改对。
## false＋XTianqiSkills.reload_table() 回退
static var TUNE_T952 := true
## T1021：朵莉亚、雷加尔、刘备、爽世的接线毛病（tune.T1021，叠在最后；逐浪先开泳池那半在 XTianqiOldSkills）。
## false＋XTianqiSkills.reload_table() 回退
static var TUNE_T1021 := true
## T1022（D577，T1027 实装第一批）：专属法宝特效（XTianqiRelicFx）和卡面（tune.T1022）。false＋XTianqiSkills.reload_table() 回退
static var TUNE_T1022 := true
## T1023（tune.T1023）：卡面没写还在生效的、和卡面相反的——2184 坐骑、雷降三招删隐藏加成，803 碎情、625 八门金锁、261 怨毒改回卡面写的符号，
## 极光剑一两个增益改挂自己，地域烙印删开场给敌人的必中，五本血脉换效果，33 条无视抗性旧句换成无视双抗，坐骑卡写出教的招。
## false＋XTianqiSkills.reload_table() 回退；血脉兑换道具卡的文字在 text_fix/rules.json，不随本开关回退
static var TUNE_T1023 := true
## T1030（tune.T1030）：术式精研三本每本让宿傩攻击招伤害 +5%（原版抬的术式威力启封不读），空间斩、次元斩卡面照实际写。false＋XTianqiSkills.reload_table() 回退
static var TUNE_T1030 := true
## T1018：梦魇 272、麻痹 274 原来挂上就整场不掉，改成按回合到期；圣光体、星鹫赤羽、阿莫斯之弓的说明补「学了转换书以书为准」（tune.T1018，叠在最后）。
## false＋XTianqiSkills.reload_table() 回退
static var TUNE_T1018 := true
## T1029：卡面写了没生效的：按类型净化和免疫（XTianqiBuffType）、迪昂「乘胜追击」击倒后再放一次（tune.T1029）。false＋reload_table() 回退
static var TUNE_T1029 := true
## T1032：卡面写了数、实战没有的装备补标签（承伤、爆伤、伤害、治疗值、两件元素伤），坐骑删元素伤害句；数值和卡面一起退。回退：false＋XTianqiSkills.reload_table()
static var TUNE_T1032 := true
## T1035：接着 T1032，又认出来的 11 件（10 件补标签，退役专武 92 删掉那句）；数值和卡面一起退。回退：false＋XTianqiSkills.reload_table()
static var TUNE_T1035 := true
## T865：启封技能实放和卡面对平的覆盖层（skill_rework.json 的 tune.T865，叠在最后）：动作里多打出来的段、单体招误打全体改回设计，其余只改卡面。false＋XTianqiSkills.reload_table() 回退
static var TUNE_T865 := true
## T870（D502，Kyo 12-23「改公式，保留敏捷流幸运流」）：吃敏捷、幸运、双攻的招不再扣两道。开着时我方角色卡招：敏捷、幸运、对半的双攻先按 base_line.json 的
## stat_fold 折成攻击再算伤害（fold_stats）；防御通过率拿权重最大的那项主属性算（XDamage.main_stat_value 的 B 口径）；叠 skill_rework.json 的 tune.T870（几名会冲出上沿的人压系数）。
## 只在启封档、期四、出手的是我方角色时生效。回退：false＋XTianqiSkills.reload_table()
static var STAT_FOLD := true
## T870 收口：祈求者（149）一张牌连放好几招的，连放出来的每招伤害打折（tune.T870F 的 force_cut：民工三连 60%、钢琴卡 28%），手动放同一招不变。
## 折算以后他这两张牌单次 308 万、731 万，远过上沿 225 万。跟着 STAT_FOLD 走；单独回退：false＋XTianqiSkills.reload_table()
static var TUNE_T870F := true
## T871（D502 第三批）：八人补到本档（拳一、渡鸦、金狐、诸葛孔明、玛莎、酒剑仙、命运编织者、天海麒麟星放开法杖），叠 skill_rework.json 的 tune.T871，排在最后。
## 回退：false＋XTianqiSkills.reload_table()。胡桃血梅香（10069／状态 2559）写在基础表里，不归这个开关
static var TUNE_T871 := true
## T783（D344，Kyo 12-09）：8 名角色代码常驻 sure()（拳一、渡鸦、米拉、黄泉、镜流、云裳、谷雨对敌招、流萤）在启封按配额收紧，
## 保留谷雨治疗必中与不暴击、米拉/渡鸦暴击与伤钩、五条悟领域、哈基米必中剑段；false＝回退到原版代码常驻必中。
static var CODE_SURE_T783 := true
## T228（协调 11-19 定 A）：状态备注 <G_ShuXing> 写死的八项加减换成「持有者自身该项的整数百分比」（abs_rescale.json 的 state_shuxing 行）。
## 只在总开关开着时生效；false＝照原数加减（回退）。原版量级的 ±500～±30000 在期四本体（81 级攻击约 3766，原量级主攻中位 1854）上的分量对不上
static var ABS_SHUXING := true
## T242（D226 甲，Kyo 11-19）：备注数字本来就是作者写的百分比的五个状态（1079 敏捷−25%、1080 敏捷−35%、1086 生命−30%、1664 六项−30%、2719 攻击+200% 其余+30%），
## 表里标 new.note_pct＝true、pct 直接取原数，按持有者自身该项的百分比生效。false＝这五个照原数当固定数加减（回退，只影响这五个）；总开关、ABS_SHUXING 关着时本开关不起作用
static var SHUXING_NOTE_PCT := true
## T946：六维（攻、抗、魔攻、魔抗、敏捷、幸运）换算统一一把尺子（abs_rescale.json 的 base.shuxing_rule）：都除以同一个参考值，过了 knee 往上压、封在 cap，
## 不到 min 的抬到 min；这类状态加起来最多把双抗、敏捷压到原值的 keep%。false＝回到 T228 各项除各项中位（shuxing_ref），没有下限。
## 生命、魔法两项和 note_pct、exempt 的行不受影响
static var TUNE_T946 := true
## T243：技能公式里写死的固定回复底数（skill_fixed_heal，如「200 + a.mat」的 200、屏障术 1301 的 3000000）和固定吸取量（skill_fixed_drain）
## 换成「对象该项上限的整数百分比」（abs_rescale.json）。只在总开关开着、天启篇存档时生效；false＝照原公式（回退）
static var ABS_SKILL := true
## T243 R1：敌人给敌人（含自疗）的技能固定回复，换算后的百分比统一封顶（整数 %，100＝不封顶，表里各行 pct 照旧可改）。
## T247（D229 乙）：定为 100＝不封顶；16 招敌人自疗的表值已按原版占比填好（占比＝原数÷用这招的首领原版生命上限的中位数）。0＝敌人自疗的底数不回，可作回退
static var ENEMY_HEAL_CAP := 100
## T246：公式型状态持续伤害（43 猛击之伤、643 奇怪的治疗、644 奇怪的复活）公式最前面写死的底数 1025 换成「持有者生命上限 × 表里整数 %」，
## 公式其余部分照旧。只在总开关开着、天启篇存档时生效；false＝照原公式（回退，常数持续伤害不受它管）
static var ABS_DOT_FORMULA := true
## T641（T628 K-A，Kyo 12-01 事项 125 第 1、2 件）：rules.single_hit_cap_incl_tier 列出的档位（超强者）单段上限按含档口径记整数 11，
## 运行时除以该档位出伤倍率（balance_table.tiers.超强者.damage_dealt + 1 = 2.5）得游戏表单段上限 4.4；false＝回退照旧 11
static var CAP_SUPER_INCL_TIER := true
const REALM_IDS := [5707, 5714, 5777, 5778, 8083, 9976, 9982, 10018]
const REALM_NOTE_REMOVE := ["passivePBST\\d", "passiveXPBST\\d", "passiveELUP\\d+", "passiveEWPN\\d+", "passiveHarmRi", "passiveCrHarmRi", "passiveHarmRe\\d+",
	"SkillPass\\d+", "passiveAPLUS", "AgainUseAll", "passiveIRUP", "passiveGRUP", "passiveSPBST\\d", "ConsumeReduce\\w+", "passiveEXTTP", "DepassiveHarmRe\\d+",
	"Element Amplify \\d+", "StartPushState\\d+", "StartWTPushState\\d+", "StartAEPushState\\d+", "RecPushState\\d+", "PushState\\d+", "passiveELEM\\d+", "SkETypeHarmRi\\d+"]
static var _realm_recs := {}

static var _line: Dictionary = {}
static var _abs: Dictionary = {}
static var _abs_index: Dictionary = {}
static var _shuxing_ref: Array = []
static var _warned: Dictionary = {}


## 总开关开着、而且是天启篇存档
static func on(s = null) -> bool:
	if not PHASE4:
		return false
	if s == null:
		s = XState.current
	return XTianqi.active(s)


## 测试用：清缓存
static func clear_cache() -> void:
	_line = {}
	_abs = {}
	_abs_index = {}
	_shuxing_ref = []
	_warned = {}


static func _read(path: String) -> Dictionary:
	if XDataFile.missing(path):  # 发行包里没有（tianqi_data 不发行）
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("XTianqiBase: 读不到 " + path)
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	if not parsed is Dictionary:
		push_error("XTianqiBase: JSON 解析失败 " + path)
		return {}
	return parsed


## 同一件事只警告一次（守层者新表缺省等）
static func warn_once(key: String, msg: String) -> void:
	if _warned.has(key):
		return
	_warned[key] = true
	push_warning("XTianqiBase: " + msg)


# ---- 角色本体：标准线＋职责模板（稿第四节）----

static func line_data() -> Dictionary:
	if _line.is_empty():
		_line = _read(LINE_PATH)
	return _line


## 标准线：攻击类六项＝A0＋A1×等级；生命再 ×hp_mult，魔法再 ×mp_mult。stat 用 STATS 里的名字
static func line(level: float, stat: String) -> float:
	var l: Dictionary = line_data().get("line", {})
	var v := float(l.get("A0", 20)) + float(l.get("A1", 20)) * level
	if stat == "mhp":
		v *= float(l.get("hp_mult", 25))
	elif stat == "mmp":
		v *= float(l.get("mp_mult", 25))
	return v


# ---- 副属性折算（T870）----

## a 这次出手要不要折算。敌人（含心魔复制）面板比例不同，不折
static func fold_on(a) -> bool:
	return STAT_FOLD and a is XActor and on()


## 某一项的折算倍数：agi／luk／pair；没写的是 1
static func fold_rate(key: String) -> float:
	return int(line_data().get("stat_fold", {}).get("pct", {}).get(key, 100)) / 100.0


## 单看一项属性的折算倍数（max_of、持续伤害用）：a 不折算时恒 1
static func fold_solo(a, key: String) -> float:
	return fold_rate(key) if key in ["agi", "luk"] and fold_on(a) else 1.0


## 一招里物攻、魔攻权重相同才算双攻对半
static func fold_pair(stats: Dictionary) -> bool:
	return float(stats.get("atk", 0)) > 0.0 and is_equal_approx(float(stats.get("atk", 0)), float(stats.get("mat", 0)))


## 折算后的属性权重；没有要折的原样返回。只给算伤害用，单段上限、预算仍按卡面权重（hit_weight）
static func fold_stats(stats: Dictionary) -> Dictionary:
	var pair := fold_pair(stats)
	if not pair and not stats.has("agi") and not stats.has("luk"):
		return stats
	var out := stats.duplicate()
	for k in out:
		if str(k) in ["agi", "luk"]:
			out[k] = float(out[k]) * fold_rate(str(k))
		elif pair and str(k) in ["atk", "mat"]:
			out[k] = float(out[k]) * fold_rate("pair")
	return out


## 副属性折算系数表：{stat_key: rate}；不用折算返回空字典
static func fold_rates(stats: Dictionary, max_of := []) -> Dictionary:
	if not STAT_FOLD or not PHASE4:
		return {}
	var out := {}
	if fold_pair(stats):
		out["atk"] = fold_rate("pair")
		out["mat"] = fold_rate("pair")
	for k in ["agi", "luk"]:
		if float(stats.get(k, 0)) > 0.0 or k in max_of:
			out[k] = fold_rate(k)
	return out


const _FOLD_NAME_KEY := {
	"物理攻击": "atk", "物攻": "atk", "魔法攻击": "mat", "魔攻": "mat",
	"物理防御": "def", "物防": "def", "魔法防御": "mdf", "魔防": "mdf",
	"物理抗性": "def", "物抗": "def", "魔法抗性": "mdf", "魔抗": "mdf",
	"敏捷": "agi", "行动速度": "agi", "幸运": "luk", "生命上限": "mhp", "最大生命": "mhp", "魔法上限": "mmp", "最大MP": "mmp",
}
const _FOLD_NPAT := "(?:物理攻击|物攻|魔法攻击|魔攻|物理防御|物防|物理抗性|物抗|魔法防御|魔防|魔法抗性|魔抗|敏捷|行动速度|幸运|生命上限|最大生命|魔法上限|最大MP)"


static func _fold_fmt(v: float) -> String:
	var ri := roundf(v)
	if absf(v - ri) < 0.0001:
		return str(int(ri))
	var s2 := String.num(v, 2).rstrip("0").rstrip(".")
	if v > 0.0 and absf(s2.to_float() - v) / v <= 0.008:
		return s2
	return String.num(v, 3).rstrip("0").rstrip(".")


## 把折算倍数直接乘进卡面伤害行，去掉单独的「折算：」行（T892 DEL-00）
static func fold_desc_line(ln: String, rates: Dictionary, stats := {}, max_of := []) -> String:
	if rates.is_empty():
		return ln
	var re_name := RegEx.create_from_string(_FOLD_NPAT)
	# A. 取高（如 物攻、敏捷取高×1.2 → 物攻、敏捷×2.4取高×1.2）
	var re_max := RegEx.create_from_string("(%s(?:、%s)+)\\s*取高" % [_FOLD_NPAT, _FOLD_NPAT])
	var mm := re_max.search(ln)
	if mm != null:
		var parts := []
		var hit_any := false
		for nm_m in re_name.search_all(mm.get_string(1)):
			var nm := nm_m.get_string(0)
			var k := str(_FOLD_NAME_KEY.get(nm, ""))
			if rates.has(k):
				parts.append("%s×%s" % [nm, _fold_fmt(float(rates[k]))])
				hit_any = true
			else:
				parts.append(nm)
		if hit_any:
			return ln.substr(0, mm.get_start()) + "、".join(parts) + "取高" + ln.substr(mm.get_end())
	var out := ln
	var old_sum := 0.0
	var new_sum := 0.0
	var changed := false
	# F. 全属性平均×M
	var re_all := RegEx.create_from_string("全属性平均×(\\d+(?:\\.\\d+)?)(%?)")
	var ma := re_all.search(out)
	if ma != null:
		var M := ma.get_string(1).to_float()
		var suf := ma.get_string(2)
		var sw_atk := float(stats.get("atk", 1.0 / 6.0))
		var sw_def := float(stats.get("def", 1.0 / 6.0))
		var sw_agi := float(stats.get("agi", 1.0 / 6.0))
		var sw_luk := float(stats.get("luk", 1.0 / 6.0))
		var s_tot := sw_atk * 2.0 + sw_def * 2.0 + sw_agi + sw_luk
		if s_tot <= 0.0:
			s_tot = 1.0
		var c_pair := M * (sw_atk / s_tot) * float(rates.get("atk", 1.0))
		var c_def := M * (sw_def / s_tot)
		var c_agi := M * (sw_agi / s_tot) * float(rates.get("agi", 1.0))
		var c_luk := M * (sw_luk / s_tot) * float(rates.get("luk", 1.0))
		old_sum += M / (100.0 if suf == "%" else 1.0)
		new_sum += (c_pair * 2.0 + c_def * 2.0 + c_agi + c_luk) / (100.0 if suf == "%" else 1.0)
		var rep := "双攻各×%s%s＋双抗各×%s%s＋行动速度×%s%s＋幸运×%s%s" % [
			_fold_fmt(c_pair), suf, _fold_fmt(c_def), suf, _fold_fmt(c_agi), suf, _fold_fmt(c_luk), suf]
		out = out.substr(0, ma.get_start()) + rep + out.substr(ma.get_end())
		changed = true
	# E. A、B[、C](平均|合计)×M（各占...）
	var re_avg := RegEx.create_from_string("(" + _FOLD_NPAT + "(?:、" + _FOLD_NPAT + ")+)(?:平均|合计)×(\\d+(?:\\.\\d+)?)(%?)(?:（各占[^）]*）)?")
	var me_all := re_avg.search_all(out)
	if not me_all.is_empty():
		var buf := ""
		var pos := 0
		for me in me_all:
			buf += out.substr(pos, me.get_start() - pos)
			var nms := re_name.search_all(me.get_string(1)).map(func(x): return x.get_string(0))
			var M := me.get_string(2).to_float()
			var suf := me.get_string(3)
			var n := float(maxi(1, nms.size()))
			var parts := []
			for nm in nms:
				var k := str(_FOLD_NAME_KEY.get(nm, ""))
				var c0 := M / n
				var c1 := c0 * float(rates.get(k, 1.0))
				old_sum += c0 / (100.0 if suf == "%" else 1.0)
				new_sum += c1 / (100.0 if suf == "%" else 1.0)
				parts.append("%s×%s%s" % [nm, _fold_fmt(c1), suf])
			buf += "＋".join(parts)
			pos = me.get_end()
			changed = true
		out = buf + out.substr(pos)
	# D. A、B各×M(%)
	var re_each := RegEx.create_from_string("(" + _FOLD_NPAT + "(?:、" + _FOLD_NPAT + ")+)各\\s*×(\\d+(?:\\.\\d+)?)(%?)")
	var md_all := re_each.search_all(out)
	if not md_all.is_empty():
		var buf := ""
		var pos := 0
		for md in md_all:
			buf += out.substr(pos, md.get_start() - pos)
			var nms := re_name.search_all(md.get_string(1)).map(func(x): return x.get_string(0))
			var M := md.get_string(2).to_float()
			var suf := md.get_string(3)
			var rs := nms.map(func(nm): return float(rates.get(str(_FOLD_NAME_KEY.get(nm, "")), 1.0)))
			var any_f := rs.any(func(r): return not is_equal_approx(r, 1.0))
			if not any_f:
				buf += md.get_string(0)
			else:
				var same := rs.all(func(r): return is_equal_approx(r, float(rs[0])))
				old_sum += M * nms.size() / (100.0 if suf == "%" else 1.0)
				if same:
					var c := M * float(rs[0])
					new_sum += c * nms.size() / (100.0 if suf == "%" else 1.0)
					buf += "%s各×%s%s" % [md.get_string(1), _fold_fmt(c), suf]
				else:
					var parts := []
					for i in nms.size():
						var c := M * float(rs[i])
						new_sum += c / (100.0 if suf == "%" else 1.0)
						parts.append("%s×%s%s" % [nms[i], _fold_fmt(c), suf])
					buf += "＋".join(parts)
				changed = true
			pos = md.get_end()
		out = buf + out.substr(pos)
	# B & C. (A×a＋B×b...)[÷D][×M...]
	var term_p := _FOLD_NPAT + "(?:×\\d+(?:\\.\\d+)?%?)?"
	var re_par := RegEx.create_from_string("[（(](" + term_p + "(?:[＋+]" + term_p + ")+)[）)](?:÷(\\d+))?((?:×\\d+(?:\\.\\d+)?%?)*)")
	var mp_all := re_par.search_all(out)
	if not mp_all.is_empty():
		var re_it := RegEx.create_from_string("(" + _FOLD_NPAT + ")(?:×(\\d+(?:\\.\\d+)?)(%?))?")
		var re_mul := RegEx.create_from_string("×(\\d+(?:\\.\\d+)?)(%?)")
		var buf := ""
		var pos := 0
		for mp in mp_all:
			buf += out.substr(pos, mp.get_start() - pos)
			var items := re_it.search_all(mp.get_string(1))
			var hit_f := false
			for it in items:
				if rates.has(str(_FOLD_NAME_KEY.get(it.get_string(1), ""))):
					hit_f = true
					break
			if not hit_f:
				buf += mp.get_string(0)
			else:
				var div := mp.get_string(2).to_float() if mp.get_string(2) != "" else 1.0
				var M := 1.0
				for mf in re_mul.search_all(mp.get_string(3)):
					var fv := mf.get_string(1).to_float()
					M *= (fv / 100.0) if mf.get_string(2) == "%" else fv
				var parts := []
				for it in items:
					var nm := it.get_string(1)
					var a := it.get_string(2).to_float() if it.get_string(2) != "" else 1.0
					var is_pct := it.get_string(3) == "%"
					var c0 := a * M / div
					var c1 := c0 * float(rates.get(str(_FOLD_NAME_KEY.get(nm, "")), 1.0))
					old_sum += c0 / (100.0 if is_pct else 1.0)
					new_sum += c1 / (100.0 if is_pct else 1.0)
					parts.append("%s×%s%s" % [nm, _fold_fmt(c1), "%" if is_pct else ""])
				buf += "＋".join(parts)
				changed = true
			pos = mp.get_end()
		out = buf + out.substr(pos)
	# G. 独立 属性×M(%)
	if not changed:
		var re_s := RegEx.create_from_string("(" + _FOLD_NPAT + ")\\s*×(\\d+(?:\\.\\d+)?)(%?)")
		var ms_all := re_s.search_all(out)
		if not ms_all.is_empty():
			var buf := ""
			var pos := 0
			for ms in ms_all:
				buf += out.substr(pos, ms.get_start() - pos)
				var nm := ms.get_string(1)
				var M := ms.get_string(2).to_float()
				var suf := ms.get_string(3)
				var r := float(rates.get(str(_FOLD_NAME_KEY.get(nm, "")), 1.0))
				old_sum += M / (100.0 if suf == "%" else 1.0)
				var c := M * r
				new_sum += c / (100.0 if suf == "%" else 1.0)
				if is_equal_approx(r, 1.0):
					buf += ms.get_string(0)
				else:
					buf += "%s×%s%s" % [nm, _fold_fmt(c), suf]
					changed = true
				pos = ms.get_end()
			out = buf + out.substr(pos)
	# H. 同步括号内的合计值（或无属性名的纯合计行如 189 绿矢*极）
	if changed and old_sum > 0.0 and absf(new_sum - old_sum) > 0.00001:
		var ratio := new_sum / old_sum
		var re_tot := RegEx.create_from_string("(（[^）]*?合计(?:平均|约)?)(\\d+(?:\\.\\d+)?)(?:(～)(\\d+(?:\\.\\d+)?))?")
		var mt := re_tot.search(out)
		if mt != null:
			var s1 := _fold_fmt(mt.get_string(2).to_float() * ratio)
			var rep := mt.get_string(1) + s1 + (mt.get_string(3) + _fold_fmt(mt.get_string(4).to_float() * ratio) if mt.get_string(4) != "" else "")
			out = out.substr(0, mt.get_start()) + rep + out.substr(mt.get_end())
	elif not changed and not stats.is_empty():
		var s_raw := 0.0
		var s_fold := 0.0
		for k in stats:
			s_raw += float(stats[k])
			s_fold += float(stats[k]) * float(rates.get(str(k), 1.0))
		if s_raw > 0.0 and absf(s_fold - s_raw) > 0.00001:
			var re_x := RegEx.create_from_string("×(\\d+(?:\\.\\d+)?)")
			var mx := re_x.search(out)
			if mx != null:
				out = out.substr(0, mx.get_start()) + "×" + _fold_fmt(mx.get_string(1).to_float() * (s_fold / s_raw)) + out.substr(mx.get_end())
	if changed:  # 折算过的项拼出来不带空格，同一行里没折算的项跟着去掉「×」前的空格
		out = out.replace(" ×", "×")
	return out


## 对 desc 数组里的伤害行乘入折算倍数（不追加「折算：」行）
static func fold_desc_rows(desc: Array, stats: Dictionary, max_of := []) -> Array:
	var rates := fold_rates(stats, max_of)
	if rates.is_empty():
		return desc
	var out := []
	for ln in desc:
		var s := str(ln)
		out.append(fold_desc_line(s, rates, stats, max_of) if s.begins_with("伤害：") else s)
	return out


## 持续伤害状态说明（如白晶晶骨毒）：直接把折算倍数乘进系数，不拼「先乘」
static func fold_dot_note(sn: String, stat_key: String) -> String:
	if not STAT_FOLD or not PHASE4 or not (stat_key in ["agi", "luk"]):
		return sn
	var r := fold_rate(stat_key)
	var nm := "(?:敏捷|行动速度)" if stat_key == "agi" else "幸运"
	var re := RegEx.create_from_string("(" + nm + "×)(\\d+(?:\\.\\d+)?)(%?)")
	var m := re.search(sn)
	if m == null:
		return sn
	return sn.substr(0, m.get_start()) + m.get_string(1) + _fold_fmt(m.get_string(2).to_float() * r) + m.get_string(3) + sn.substr(m.get_end())


## 表里有没有这个人（不开放的 12 人、敌人、表外角色没有：照原版职业曲线；芙空／咩咩子 T647 读 placeholders 段）
static func _actor_row(actor_id: int) -> Dictionary:
	var d := line_data()
	var k := str(actor_id)
	var row = d.get("actors", {}).get(k, {})
	if row is Dictionary and not row.is_empty():
		return row
	if (XTianqiFukong.owns_actor(actor_id) or XTianqiReid.owns_actor(actor_id)) and on():
		var ph = d.get("placeholders", {}).get(k, {})
		if ph is Dictionary and not ph.is_empty():
			return ph
	return {}


static func has_actor(actor_id: int) -> bool:
	return not _actor_row(actor_id).is_empty()


## 这一项的职责×速度档×个人微调
static func actor_mult(actor_id: int, stat: String) -> float:
	var d := line_data()
	var row := _actor_row(actor_id)
	if row.is_empty():
		return 1.0
	var role: Dictionary = d.get("roles", {}).get(str(row.get("role", "均衡")), {})
	var m := 1.0
	if stat == "mhp":
		m = float(role.get("hp", 1.0))
	elif stat == "def" or stat == "mdf":
		m = float(role.get("def", 1.0))
	elif stat == "agi":
		m = float(d.get("speed", {}).get(str(row.get("speed", "中")), 1.0))
	var tw := float(row.get("tweak", {}).get(stat, 1.0))
	if TUNE_D189:  # T163（D189）：逐个调角色的本体成长（base_line.json 的 tune.D189.actors.<id>.tweak），回退同 XTianqiBase.TUNE_D189
		tw = float(d.get("tune", {}).get("D189", {}).get("actors", {}).get(str(actor_id), {}).get("tweak", {}).get(stat, tw))
	return m * tw


## XActor.param_base_direct 的替身：开着、表里有这个人时返回标准线本体；否则 NAN（调用方照原版职业曲线）
static func param_base(a, i: int) -> float:
	if i < 0 or i >= STATS.size() or not a is XActor or not on():
		return NAN
	var id := int((a as XActor).actor_id)
	if not has_actor(id):
		return NAN
	return floorf(line(float((a as XActor).level), STATS[i]) * actor_mult(id, STATS[i]))


## XActor.param_rate 里不含套装的特性倍率 base（加算：1＋Σ(v−1)）扣掉职业那几条的 (v−1)；关着、西游档原样返回
static func class_rate_strip(a, i: int, base: float) -> float:
	if not CLASS_RATE_OFF or not a is XActor or not on() or not has_actor(int((a as XActor).actor_id)):
		return base
	var cut := 0.0
	for t in ((a as XActor).class_data().get("traits", []) as Array):
		if int(t.get("code", 0)) == XBattler.TRAIT_PARAM and int(t.get("dataId", -1)) == i:
			cut += float(t.get("value", 1.0)) - 1.0
	return maxf(0.0, base - cut) if cut != 0.0 else base


## XDB.rec 的 Skills 分支：这个号要不要换成拦掉数值的境界被动
static func realm_touches(id: int) -> bool:
	return REALM_OFF and REALM_IDS.has(id) and on()


static func realm_rec(id: int, base: Dictionary) -> Dictionary:
	var hit = _realm_recs.get(id)
	if hit is Array and is_same(hit[0], base):
		return hit[1]
	var r: Dictionary = base.duplicate(true)
	var note := XTianqiSkills._note_edit(str(r.get("note", "")), {"note_remove": REALM_NOTE_REMOVE})
	r.note = note
	r.meta = XTianqiSkills.parse_meta(note)
	r.description = "天启篇中不生效"
	_realm_recs[id] = [base, r]
	return r


# ---- K：天启注视（稿第三节第 2、10 条）----

## 表里的 K（combat_rules.base_damage）；关着 1
static func k_base(s = null) -> float:
	if not on(s):
		return 1.0
	return float(XTianqiBalance.data().get("combat_rules", {}).get("base_damage", 1.0))


## 按角色取的乘数口子（D139：和烙印联动）：烙印的伤害乘数 XTianqiBrand.mult（T073-b；烙印开关关着、西游档恒 1）
static func k_actor_mult(a, s = null) -> float:
	return XTianqiBrand.mult(a, s) * XTianqiBrandRealm.dealt_mult(a, s)  # 换伤支伤害那一半并在同一项（T514，烙印稿第三节第 3 条）


## 这个角色打出伤害要乘的 K × 烙印（dealt_parts、scale_direct 用）。总开关关着 K 按 1，烙印开关各管各的；两个都关着恒 1
static func k_for(a, s = null) -> float:
	if not on(s) and not XTianqiBrand.on(s):
		return 1.0
	return k_base(s) * k_actor_mult(a, s)


## 面板一行：base_damage=1.0 或关着时返回空数组（T996 去掉天启注视行，不留空行）；仅回退到 K!=1 时显示
static func gaze_row(s = null) -> Array:
	if not on(s):
		return []
	var k := k_base(s)
	if is_equal_approx(k, 1.0):
		return []
	if k < 1.0:
		return [GAZE_NAME, "伤害压制 %d%%" % int(roundf((1.0 - k) * 100.0))]
	return [GAZE_NAME, "伤害 ×" + _k_text(k)]


# ---- 敌人生命统一折算（T501 R2，Kyo 11-25「K 0.5，敌人血量统一 ×0.4」）----

## O-670 开关：true＝天启篇全部敌人（守层者、骑士、首领、召唤物、楼层敌群）最大生命 ×enemy_hp_pct%；false＝不折（K 0.5 时敌人会硬 2.5 倍）
static var ENEMY_HP_SCALE := true


## 表里的整数百分比（combat_rules.enemy_hp_pct，附则 E）；总开关或本开关关着 100
static func enemy_hp_pct(s = null) -> int:
	if not ENEMY_HP_SCALE or not on(s):
		return 100
	return int(XTianqiBalance.data().get("combat_rules", {}).get("enemy_hp_pct", 100))


## 小数形式（XTianqiNoX6 的等价换算用）
static func enemy_hp_mult(s = null) -> float:
	return float(enemy_hp_pct(s)) / 100.0


## XEnemy.param(0) 最外层调：最大生命按整数百分比折，向下取整、至少 1；100 原样返回（西游档逐字节不变）
static func scale_enemy_mhp(v: float) -> float:
	var pct := enemy_hp_pct()
	if pct == 100:
		return v
	return maxf(1.0, floorf(v * float(pct) / 100.0))


static func _k_text(k: float) -> String:
	var t := "%.3f" % k
	while t.ends_with("0") and not t.ends_with(".0"):
		t = t.substr(0, t.length() - 1)
	return t


# ---- 首领生命临时折算 U（稿第三节第 7 条（2）、D137）----

## 整数百分比（D222 丙、附则 E）：100＝不打折，6＝6%。M5 实机标定骑士血量后删掉这一节。crit_immune：这个首领免不免暴击（免暴击的读 no_crit）。关着 100
static func boss_hp_unit(crit_immune := false, s = null) -> int:
	if not on(s):
		return 100
	var u = XTianqiBalance.data().get("combat_rules", {}).get("boss_hp_temp_unit", {})
	if not u is Dictionary:
		return 100
	return int(u.get("no_crit" if crit_immune else "crit", 100))


## 血量 × U ÷ 100，向零取整（整数运算）
static func apply_hp_unit(hp: float, u: int) -> float:
	if u == 100:
		return hp
	return float(int(hp) * u / 100)


# ---- 守层者三张表（稿第七节第 2 条；新表 T012-c 实机量）----

## name：atk_scale／hp_base／resist。开着而且 balance_table.guardian_phase4 有这张表：返回 {层: 数}；否则返回 old（开着却缺表时警告一次）
static func guardian_table(name: String, old: Dictionary) -> Dictionary:
	if not on():
		return old
	var g = XTianqiBalance.data().get("guardian_phase4", {})
	var t = g.get(name) if g is Dictionary else null
	if not t is Dictionary or t.is_empty():
		warn_once("guardian:" + name, "总开关开着，但 balance_table.guardian_phase4.%s 还没有（T012-c 实机量），退回旧表" % name)
		return old
	var out := {}
	for k in t:
		if str(k).is_valid_int():
			out[int(k)] = float(t[k])
	return out


# ---- 治疗 ×5（稿第七节第 2 条）----

## 难度被动等价行（XTianqiNoDiffPassive.confirm_rows）要多跳过的伤害类型：开着时 HP、MP 回复（3、4）不再 ×5
static func heal_skip_types() -> Array:
	return [3, 4] if on() else []


## T214（O-589）：上面这两类放进合成行的 skipTypesAny——不管目标是谁都跳过。原来并进 skipTypes，
## 而 XStateEffects._active 认 skipTypes 只在目标是敌人时跳过，治疗打的是自己人，期四开着我方回复照样 ×5（T204 谷雨 85042→425210）。
## false＝照原来并进 skipTypes（回退：我方回复照乘 ×5）
static var HEAL_SKIP_ALLY := true


# ---- 单段有效系数上限（skill_rework.rules.single_hit_cap，按名单档位）----

## 这个角色单段有效系数（卡面系数×技能条件）的游戏表上限；关着、敌人、没档位为 0（不封）。
## T641（T628 K-A）：rules.single_hit_cap_incl_tier 里的档位（超强者）表里记含档整数 11，这里除以档位出伤倍率（2.5）折成游戏表上限 4.4；
## 传入 sid 且该招仍在 rules.single_hit_cap_pending（待 K-C/K-E 拆段的现表超强者招）时暂沿用拆段前上限 11，避免拆段落地前把未拆招硬截 37%（pending 清空后自动失效）
static func single_hit_cap(a, sid := 0) -> float:
	if not a is XActor or not on():
		return 0.0
	var rules = XTianqiSkills.data().get("rules", {})
	var caps = rules.get("single_hit_cap", {})
	if not caps is Dictionary:
		return 0.0
	var tier := XTianqiSkills.tier_of(a)
	if tier == "":
		tier = XTier.WEAK
	var cap := float(caps.get(tier, 0.0))
	if CAP_SUPER_INCL_TIER and cap > 0.0:
		var incl = rules.get("single_hit_cap_incl_tier", [])
		var pending = rules.get("single_hit_cap_pending", {})
		var is_pending: bool = sid > 0 and pending is Dictionary and pending.has(str(sid))
		if incl is Array and incl.has(tier) and not is_pending:
			cap /= maxf(1.0, XTianqiBalance.tier_damage_mult(tier))
	return cap


# ---- 九线爆伤封顶、秘籍格（damage_ledger.phase4）----

static func ledger_phase4() -> Dictionary:
	var p = XTianqiLedger.data().get("phase4", {})
	return p if p is Dictionary else {}


## 九线爆伤合计封顶；关着 −1（不封，现在 nine_caps 没有这一项）
static func nine_crit_cap() -> float:
	if not on():
		return -1.0
	return float(ledger_phase4().get("nine_crit_dmg_cap", -1.0))


## 秘籍每格：开着读 phase4.secret_slot，关着返回 old（nine_caps.secret_slot）
static func secret_slot(old: float) -> float:
	if not on():
		return old
	return float(ledger_phase4().get("secret_slot", old))


# ---- 绝对值清单（abs_rescale.json，稿第七节第 4 条）----

static func abs_data() -> Dictionary:
	if _abs.is_empty():
		_abs = _read(ABS_PATH)
		_abs_index = {}
		for e in _abs.get("entries", []):
			if e is Dictionary:
				var eid = e.get("id", "")
				var key := str(e.get("kind", "")) + ":" + (str(int(eid)) if eid is float else str(eid))  # JSON 数字读成浮点，str(1.0) 是 "1.0"
				var st := str(e.get("stat", "")) if e.get("stat") != null else ""
				_abs_index[key + (":" + st if st != "" else "")] = e  # 双回复药（28、51、140…）同一个 id 有 mhp、mmp 两行，按 stat 分开，不互相覆盖
	return _abs


## 这一条有没有结构化的换算（new 是字典）。T246 起表里全部是字典：mode＝raw 的行（护盾、吸血倍率、随属性走的公式等）也会返回，调用方自己认 raw；
## 表里没有这一行返回空
## stat：这一行管的是哪项（药品 mhp／mmp，对应效果 11／12）；表里不分 stat 的类别传空
static func abs_entry(kind: String, id: int, stat := "") -> Dictionary:
	abs_data()
	var e = _abs_index.get(kind + ":" + str(id) + (":" + stat if stat != "" else ""))
	if not e is Dictionary or not e.get("new") is Dictionary:
		return {}
	return e


## 一条绝对值换算：开着、表里有这一行时返回 ⌊对象(pct_of 那一项上限) × pct%⌋（保留原数的正负）；关着或没有这一行返回 old。
## target：按谁的上限算（药品＝用在谁身上，持续伤害＝持有者）
static func abs_value(kind: String, id: int, old: float, target, stat := "") -> float:
	if old == 0.0 or target == null or not on():
		return old
	var e := abs_entry(kind, id, stat)
	if e.is_empty():
		return old
	var n: Dictionary = e.new
	if str(n.get("mode", "")) == "raw" or n.has("base"):
		return old  # T246：raw 照原数；带 base 的是公式底数（dot_program 算之前换），不能整条换
	var cap := float(target.mmp) if str(n.get("pct_of", "mhp")) == "mmp" else float(target.mhp)
	var v := floorf(cap * float(n.get("pct", 0.0)) / 100.0)
	return -v if old < 0.0 else v


## T246：状态持续伤害公式算完（XExtDot._one，正数）以后换算：常数的（T081）整条换成持有者生命上限 × pct%（abs_value）；
## 带 base 的公式型在算之前已由 dot_program 换掉底数，这里原样返回。b：持有者
static func dot_value(id: int, value: float, b, _program: Dictionary) -> float:
	if b == null or is_nan(value) or not on():
		return value
	var e := abs_entry("state_dot", id)
	if e.is_empty() or e.new.has("base"):
		return value
	return abs_value("state_dot", id, value, b)


## T246 R1：表里带 base 的公式型持续伤害（43、643、644），算之前把程序最左边的底数字面量（new.base）换成 ⌊持有者生命上限 × pct%⌋，
## 其余部分照旧，再由 XFormulaProgram.evaluate 统一 max(0, 式)（P1-1：不在已截断成 0 的结果上减底数，不会翻号回血、不丢负差值）。
## 返回换好的副本；开关关（ABS_DOT_FORMULA）、西游档、raw、表里没有这行时原样返回同一个程序。
## 程序 sha256 跟表里 new.sha256 对不上（天启篇改写过）、最左边不是这个底数的，照原程序并警告一次。b：持有者
static func dot_program(id: int, program: Dictionary, b) -> Dictionary:
	if b == null or not ABS_DOT_FORMULA or not on():
		return program
	var e := abs_entry("state_dot", id)
	if e.is_empty() or str(e.new.get("mode", "")) == "raw" or not e.new.has("base"):
		return program
	var n: Dictionary = e.new
	if str(program.get("source", {}).get("sha256", "")) != str(n.get("sha256", "")):
		warn_once("dot:%d" % id, "状态 %d 的持续伤害公式跟 abs_rescale.json 对不上（天启篇改写过？），照原公式" % id)
		return program
	var p := program.duplicate(true)
	var steps: Array = p.get("steps", [])
	var node = steps[0].get("value") if steps.size() == 1 and steps[0] is Dictionary else null
	while node is Dictionary and str(node.get("op", "")) == "binary":
		node = node.get("left")
	if not node is Dictionary or str(node.get("op", "")) != "literal" or float(node.get("value", 0.0)) != float(n.get("base", 0.0)):
		warn_once("dot:%d" % id, "状态 %d 的持续伤害公式最左边不是底数 %s，照原公式" % [id, str(n.get("base"))])
		return program
	node["value"] = floorf(float(b.mhp) * float(n.get("pct", 0.0)) / 100.0)
	return p


## T243：技能公式算完（XFormulaExecution.run_item，带正负：回复为负）以后，把表里那一行的固定底数 new.base 换成 ⌊对象 new.pct_of 上限 × new.pct%⌋，
## 公式其余部分（a.mat×N、v[364] 等）照旧：|值| − base + 新底数，不低于 0，正负照伤害类型（3、4 回复为负）。
## 只认技能（有 stypeId；物品同号不算）；mode＝raw 的行、表里没有的技能照原值。公式被改写、跟表里 orig 对不上（天启篇技能卡等）的照原值并警告一次。
## a：出手的人（敌人给敌人回复时套 ENEMY_HEAL_CAP）；b：公式里的 b（回复＝被治疗的人，吸取＝被吸的人）
static func skill_formula(item: Dictionary, a, b, value: float) -> float:
	if not ABS_SKILL or b == null or is_nan(value) or not on():
		return value
	var nb := skill_abs_part(item, a, b)
	if nb < 0.0:
		return value
	var dmg: Dictionary = item.get("damage", {})
	var mag := maxf(0.0, absf(value) - float(_skill_entry(item).new.base) + nb)
	return -mag if int(dmg.get("type", 0)) in [3, 4] else mag


## T243：这条技能换上去的新底数 ⌊对象上限 × pct%⌋（正数）；不换（开关关、西游档、raw、对不上 orig、不是技能）返回 -1。
## XDamage._healing 用它把「新底数」从「原公式剩余项」里分出来：新底数已按对象生命上限（含 1/6、守层者 k）算，不能再乘 XTianqiNoX6.enemy_heal（R1 P1-1）
static func skill_abs_part(item: Dictionary, a, b) -> float:
	if not ABS_SKILL or b == null or not on():
		return -1.0
	var e := _skill_entry(item)
	if e.is_empty():
		return -1.0
	var pct := float(e.new.get("pct", 0))
	if str(e.kind) == "skill_fixed_heal" and a is XEnemy and b is XEnemy:
		pct = minf(pct, float(ENEMY_HEAL_CAP))
	var cap := float(b.mmp) if str(e.new.get("pct_of", "mhp")) == "mmp" else float(b.mhp)
	if str(e.kind) == "skill_fixed_drain" and str(e.new.get("pct_of", "mhp")) == "mhp":
		cap = XTianqiOpeningFold.unfolded_life(b, cap)  # T996 返修2：吸取要过伤害结算，照折血前的算
	return floorf(cap * pct / 100.0)


## 表里这条技能的换算行（结构化、不是 raw、公式对得上 orig）；不是就返回空
static func _skill_entry(item: Dictionary) -> Dictionary:
	if not item.has("stypeId"):
		return {}
	var id := int(item.get("id", 0))
	var e := abs_entry("skill_fixed_heal", id)
	if e.is_empty():
		e = abs_entry("skill_fixed_drain", id)
	if e.is_empty() or str(e.new.get("mode", "")) == "raw" or not e.new.has("base"):
		return {}
	var dmg: Dictionary = item.get("damage", {})
	var f := str(dmg.get("formulaGd", ""))
	if f == "":
		f = str(dmg.get("formula", ""))  # R1 P3-2：同生成脚本 formulaGd or formula
	if f != str(e.get("orig", "")):
		warn_once("skill:%d" % id, "技能 %d 的公式跟 abs_rescale.json 对不上（天启篇改写过？），照原公式" % id)
		return {}
	return e


## T228：<G_ShuXing> 换算开着没有（总开关开、ABS_SHUXING 开、天启篇存档）。param_state 每次先问一次，关着整段不碰表
static func shuxing_on() -> bool:
	return ABS_SHUXING and on()


## T228：一个状态在第 i 项上的 <G_ShuXing> 加减（连层数）。raw＝备注原数（一层）；pre＝持有者这一项在加状态固定值之前的数（(基础＋加值)×比率×强化率）；
## ceng＝层数（_stateCounter，没有按 1）。返回 pre × pct% × 层数，最后向零取整一次（R1 P2-1：不先取单层再乘层数）。
## pct 读 abs_rescale.json 的 state_shuxing 行；new.mode＝raw 的计数器状态（R1 P1-1：<G_ShuXing> 写 ±1 当单位，真加值在层数里）照 raw × 层数。
## 百分比见 shuxing_pct；参考值缺（发行包没有 tianqi_data）就照原数
## 关着（发行包、西游档、开关关）原样返回 raw（一层）：param_state 关着不调这里，自己乘层数
static func shuxing_value(state_id: int, i: int, raw: float, pre: float, ceng := 1.0) -> float:
	if raw == 0.0 or not shuxing_on():
		return raw
	if i < 0 or i >= 8:
		return raw * ceng
	var pct := 0.0
	var e := abs_entry("state_shuxing", state_id)
	if not e.is_empty() and str(e.new.get("mode", "")) == "raw":
		return raw * ceng
	if not e.is_empty() and e.new.get("note_pct", false) and not SHUXING_NOTE_PCT:
		return raw * ceng  # T242 回退：备注百分比的五个状态当固定数
	pct = shuxing_pct(state_id, i, raw)
	if pct == 0.0:  # 没有参考值
		return raw * ceng
	if pre <= 0.0:
		return 0.0
	var x := pre * pct * ceng / 100.0  # T228 复核 P3-3：先乘后除（29×1%×100 不再因 0.29×100 差一点取成 28）
	return signf(x) * floorf(absf(x))


## 一层换算成百分之几（带正负号；结算和状态说明都读这一个）。表里有、原数对得上读表；对不上的按尺子现算并警告一次；没有参考值返回 0。
## T946 关着时六维按 T228 的各项参考值现算（和当时表里的数一样）
static func shuxing_pct(state_id: int, i: int, raw: float) -> float:
	var e := abs_entry("state_shuxing", state_id)
	var n: Dictionary = e.new if not e.is_empty() else {}
	var orig = e.get("orig")
	var pa = n.get("pct")
	var hit: bool = orig is Array and orig.size() == 8 and pa is Array and pa.size() == 8 and float(orig[i]) == raw
	if hit and (TUNE_T946 or i < 2 or n.get("note_pct", false) or n.has("exempt")):
		return float(pa[i])
	var pct := shuxing_calc(i, raw, not n.get("food", false))
	if not hit and pct != 0.0:
		warn_once("shuxing:%d" % state_id, "状态 %d 的 <G_ShuXing> 原数跟 abs_rescale.json 对不上（天启篇改写过？），按参考值现算 %d%%" % [state_id, int(pct)])
	return pct


static func shuxing_rule() -> Dictionary:
	return abs_data().get("base", {}).get("shuxing_rule", {}) if TUNE_T946 else {}


## 尺子（同 天启篇期四填表生成.py shuxing_rule_pct）。lift＝不到 min% 抬到 min%；食物、果汁、合剂（new.food）能一直叠，不抬，最少 1%
static func shuxing_calc(i: int, raw: float, lift := true) -> float:
	var ref := shuxing_ref()
	if raw == 0.0 or ref.size() != 8 or float(ref[i]) <= 0.0:
		return 0.0
	var r := shuxing_rule()
	if i < 2 or r.is_empty():
		return maxf(1.0, floorf(absf(raw) / float(ref[i]) * 100.0 + 0.5)) * signf(raw)
	var q := absf(raw) / float(r.ref) * 100.0
	if q > float(r.knee):
		q = minf(float(r.cap), float(r.knee) + (q - float(r.knee)) * (float(r.cap) - float(r.knee)) / (float(r.full) / float(r.ref) * 100.0 - float(r.knee)))
	return maxf(float(r.min) if lift else 1.0, floorf(q + 0.5)) * signf(raw)


## 叠加下限（T946）：v＝这类状态在第 i 项上加起来的数，pre＝加之前，orig＝基础＋加值（没乘任何比率）。只管物抗、魔抗、敏捷的净减少：
## 加完不低于 pre、orig 里较大那个的 keep%；别的来源已经压到这以下的，这类状态不再往下加
static func shuxing_floor(i: int, v: float, pre: float, orig: float) -> float:
	if v >= 0.0 or not i in [3, 5, 6]:
		return v
	var keep := float(shuxing_rule().get("keep", 0.0))
	if keep <= 0.0:
		return v
	return maxf(v, minf(0.0, ceilf(maxf(pre, orig) * keep / 100.0 - pre)))


## 参考值八格（base.shuxing_ref，按 STATS 顺序）
static func shuxing_ref() -> Array:
	if _shuxing_ref.is_empty():
		var r = abs_data().get("base", {}).get("shuxing_ref", {})
		if r is Dictionary and not r.is_empty():
			_shuxing_ref = STATS.map(func(k): return float(r.get(k, 0.0)))
	return _shuxing_ref


# ---- 一致性（稿第七节第 2 条：上表任何一行和总开关不一致就失败）----

## 每一行现在的状态（开着＝读期四那一套）。专项断言：PHASE4 开、关两种情形下每一行都等于 on()
static func rows_state() -> Dictionary:
	var o := on()
	return {
		"cards": XTianqiSkills.cards_on(),
		"base": o and has_actor(1),
		"k": k_base() != 1.0 or o,
		"guardian": o,
		"heal_x5_off": not heal_skip_types().is_empty(),
		"abs": o,
		"boss_u": o,
		"phase4_ledger": nine_crit_cap() >= 0.0,
		"gear": XTianqiGear.applies({"kind": "weapon", "etypeId": 1, "meta": {"req_level": "1", "quality": "1"}}),
		"shuxing": shuxing_on(),  # T228 R1 P3-2
	}
