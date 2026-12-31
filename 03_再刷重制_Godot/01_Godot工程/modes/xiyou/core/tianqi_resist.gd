class_name XTianqiResist
extends RefCounted
## 【cc·T889·未经审查】启封防御公式：只看抗性（D508，Kyo 12-23「直接改，全员重新量」）。
##
## 通过率 ＝ 基准 ÷（基准 ＋ 抗性）。物理看物理抗性，魔法看魔法抗性，混合招两份各算各的，真实伤害不看。
## 基准只跟这场战斗算第几层有关（resist_base.json 的 base），攻击方的任何属性都不进来：攻击、敏捷、幸运、生命、防御只决定「打出多少」。
## 抗性被减到负数：通过率 ＝ 2 － 基准 ÷（基准 － 抗性），最高不到 2 倍。最低保底 5%。
##
## 顺序固定（跟英雄联盟一样），改顺序要先问：
## | 步 | 做什么 | 现有的哪些归这里 |
## |---|---|---|
## | 1 减抗·固定 | 直接改目标的抗性，谁打都吃到 | addParam 类的固定加减（XBattler.param_plus：太极破坏、碎甲、骑士援军等） |
## | 2 减抗·百分比 | 接着乘在第 1 步上 | 特性「物防／魔防 ×N%」（破甲、破胆等状态）、强化弱化层、<G_ShuXing>（启封已换成本项百分比）、真气破甲 2705、烙印「皮薄」 |
## | 3 无视·百分比 | 只对这一下，乘在剩下的正抗性上 | 帧里的 physicalDefenseRate／magicalDefenseRate：种族、狂妄、杰作无我、裂魔刃宝珠共鸣、破印兵器、旧百分比穿透 4:1 折算（这几样合计封顶 40%，穿杰作无我 45%，见 XTianqiLedger.def_ignore_summary）；技能、角色模块自带的每条最多 30%（XTianqiSkills.module_ops） |
## | 4 穿透·固定 | 再减一个固定数，最多减到 0 | 现在没有来源，留着口子 |
## 第 1、2 步是 XBattler.param 里本来的次序，能把抗性减到负数；第 3、4 步只啃正的部分，抗性已经是 0 或负数时不起作用。
##
## 我方挨打用同一张基准表。敌人的攻击比我方高出或低出几十倍（出伤另有 output_scale 找平），通过率一换口径会整体漂，
## 所以开场按「这只怪打本层标准抗性的人，伤害和旧公式一样」给每只怪定一个出伤找平数（foe_out），只定一次，场上加攻减攻不再影响通过率。
## 按新公式铺过数的怪不能再找平：写进 resist_base.json 的 foe_set（敌人号 → 按哪几层铺过，空数组＝哪层都算），逐只排除，新旧怪可以并存。
## 调怪（T612）全层铺完后，找平和 foe_set 整个删掉。
##
## 回退：ON = false，启封逐点回到旧公式（攻 ÷（攻＋防）、T533 主属性、T870 取高）。西游档恒不进。

static var ON := true
## 敌人出伤找平（见上）。false＝不找平，敌人出伤随公式漂
static var FOE_LEVEL := true

## 结算归类（D511，Kyo 12-23「都照建议」）：伤害只有物理、魔法、真实三种，见 type_of 与 damage_kinds.json。false＝只换公式，招的归类照旧
static var KINDS := true

const KIND_PATH := "res://modes/xiyou/tianqi_data/damage_kinds.json"
const PATH := "res://modes/xiyou/tianqi_data/resist_base.json"
const FLOOR_MAX := 36
const PASS_MIN := 0.05
const META_FLOOR := "tq_resist_floor"
const META_OUT := "tq_resist_out"

static var _data := {}
static var _kinds := {}


static func data() -> Dictionary:
	if _data.is_empty():
		if XDataFile.missing(PATH):  # 发行包里没有（tianqi_data 不发行）
			return {}
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if not d is Dictionary:
			push_error("XTianqiResist: JSON 解析失败 " + PATH)
			return {}
		_data = d
	return _data


static func kinds() -> Dictionary:
	if _kinds.is_empty():
		if XDataFile.missing(KIND_PATH):
			return {}
		var d = JSON.parse_string(FileAccess.get_file_as_string(KIND_PATH))
		if not d is Dictionary:
			push_error("XTianqiResist: JSON 解析失败 " + KIND_PATH)
			return {}
		_kinds = d
	return _kinds


static func reload() -> void:
	_kinds = {}
	_data = {}


static func on(s = null) -> bool:
	if not ON:
		return false
	if s == null:
		s = XState.current
	return s != null and XTianqi.active(s) and not data().is_empty()


# ---- 结算归类（D511）：只有物理、魔法、真实 ----

static func kinds_on(s = null) -> bool:
	return KINDS and on(s) and not kinds().is_empty()


## 这一招（或道具）按哪种结算："physical"／"magical"／"mixed"（物魔两份各过各的抗性）／"true"（不看物抗、魔抗、元素抗性）；
## 不是伤害（恢复、无伤害）返回 ""。结算、智能战斗估值、说明卡都读这一个。
## 先认 damage_kinds.json 的 skills（跟原表不一样的才写），其余照原表 mode；必中只表示躲不掉，不影响归类。没开归类时＝原表
static func type_of(item: Dictionary, s = null, worn := false) -> String:
	if not int(item.get("damage", {}).get("type", 0)) in [1, 2, 5, 6]:
		return ""
	if kinds_on(s) and item.has("stypeId"):
		var row = kinds().get("skills", {}).get(str(int(item.get("id", 0))))
		if row is Dictionary and not (row.get("foe", false) and (worn or _worn_rewrite(item))):
			return str(row.type)
	return XDamage.item_mode(item, kinds_on(s))


## 敌我共用一个号、我方装备另有改写的招（T549，例：魔力居合斩）：敌人招的归类只管敌人那份原记录，我方照自己的卡面
static func _worn_rewrite(item: Dictionary) -> bool:
	return XTianqiSkills.actor_only(int(item.get("id", 0))) and str(item.get("damage", {}).get("formula", "")).begins_with("XTianqiSkills.formula(")


## 只问物理／魔法／混合的地方用（套装、破阵、归类）：真实和非伤害照原表
static func mode_of(item: Dictionary, s = null) -> String:
	var t := type_of(item, s)
	return t if t in ["physical", "magical", "mixed"] else XDamage.item_mode(item, true)


## T986：启封里「是不是物理／魔法招」统一走 type_of（D511 抗性归类），取代零散的 hitType==1／2；
## 宝珠兜底、流萤赤染之茧、种族、屠苏、秘术绸缎共用这一个回退开关；false＝整批退回旧判定（西游档恒走旧判定，零变化）。
static var KIND_MATCH := true


static func kind_match_on(s = null) -> bool:
	return KIND_MATCH and kinds_on(s)


## 启封走 type_of 归类（with_mixed=true 时混合招也算）；西游档或 KIND_MATCH=false 走原表 hitType（legacy_mixed=true 时另认原表 mode=="mixed"）
static func match_phys(item: Dictionary, with_mixed := false, legacy_mixed := false, s = null) -> bool:
	if kind_match_on(s):
		var t := type_of(item, s)
		return t == "physical" or (with_mixed and t == "mixed")
	return XDamage.is_physical(item) or (legacy_mixed and str(XDamage.elements_data().skills.get(str(int(item.get("id", 0))), {}).get("mode", "")) == "mixed")


static func match_mag(item: Dictionary, with_mixed := false, legacy_mixed := false, s = null) -> bool:
	if kind_match_on(s):
		var t := type_of(item, s)
		return t == "magical" or (with_mixed and t == "mixed")
	return XDamage.is_magical(item) or (legacy_mixed and str(XDamage.elements_data().skills.get(str(int(item.get("id", 0))), {}).get("mode", "")) == "mixed")


## 说明卡、战报用的短名（玩家可见，待小A 审）
static func type_name(t: String) -> String:
	return {"physical": "物理", "magical": "魔法", "mixed": "物理＋魔法", "true": "真实"}.get(t, "")


static var _hdr_re: RegEx = null


## 说明卡表头补一行「伤害类型：物理／魔法／物理＋魔法／真实」，插在「命中类型」后面（XTianqiSkills 改写卡面时调；没有命中类型行的卡不加）
static func sync_type_header(note: String, r: Dictionary, worn := false) -> String:
	if not kinds_on():
		return note
	var n := type_name(type_of(r, null, worn))
	if n == "" or note.contains("<pos=APs text=伤害类型"):
		return note
	if _hdr_re == null:
		_hdr_re = RegEx.create_from_string("<pos=APs text=命中类型[：:][^>]*?( size=[^>]*)>")
	var m := _hdr_re.search(note)
	if m == null:
		return note
	return note.substr(0, m.get_end()) + "\n<pos=APs text=伤害类型：%s%s>" % [n, m.get_string(1)] + note.substr(m.get_end())


## 原表记成固定数、百分比的（fixed、percent）：归类开着时照物理／魔法过抗性，除了 keep 里那几个按生命百分比扣血的首领机制
static func kind_of(item: Dictionary, kind: String, s = null) -> String:
	if not kinds_on(s) or not int(item.get("damage", {}).get("type", 0)) in [1, 2, 5, 6]:
		return kind
	if kind in ["normal", "fixed", "percent"] and type_of(item, s) == "true":
		return "true"
	if kind in ["fixed", "percent"] and not (item.has("stypeId") and kinds().get("keep", {}).has(str(int(item.get("id", 0))))):
		return "normal"
	return kind


## 不走技能结算的伤害（持续伤害、器灵、七印、附伤…）归哪种。main＝施放者物攻、魔攻哪项高
static func mech_type(key: String, src = null) -> String:
	var t := str(kinds().get("mechs", {}).get(key, {}).get("type", ""))
	if t == "main":
		return "magical" if src != null and src.mat > src.atk else "physical"
	return t


## 这类伤害还要不要过一次抗性：只有按面板算出来的（from＝stat）才过；从实际扣血折出来的已经减过一次，返回 1。
## 敌人打我方照 fixed_out 找平：这些原来都不过抗性，打本层标准抗性的人还是原来那么多，抗性高的少挨、低的多挨。
## 新写一处「自己算数直接扣血」的，要在 damage_kinds.json 的 mechs 加一条并乘这个数，再登记进 03_转换工具/启封扣血登记.json（天启篇数据校验会查漏）
static func mech_rate(logic, src, t, key: String, type := "") -> float:
	var s = logic.state if logic != null else XState.current
	if t == null or not kinds_on(s) or str(kinds().get("mechs", {}).get(key, {}).get("from", "")) != "stat":
		return 1.0
	var i := 5 if (type if type != "" else mech_type(key, src)) == "magical" else 3
	return pass_rate(resist_of(t, i), base_of(current_floor(logic, s))) * float(fixed_out(logic, src, t)[0] if src is XBattler else 1.0)


# ---- 公式 ----

static func pass_rate(resist: float, base: float) -> float:
	if resist < 0.0:
		return 2.0 - base / (base - resist)
	return maxf(PASS_MIN, base / (base + resist))


## 第 3、4 步：无视（剩下的比例 keep）、固定穿透，只啃正的抗性
static func after_pen(resist: float, keep: float, flat_pen := 0.0) -> float:
	if resist <= 0.0:
		return resist
	return maxf(0.0, resist * maxf(0.0, keep) - maxf(0.0, flat_pen))


## 第 1、2 步之后的抗性（i＝3 物理抗性、5 魔法抗性）。能力值最低夹到 0，夹到底时再问一遍没夹之前是多少，减过头的留负数
static func resist_of(b: XBattler, i: int) -> float:
	var v := b.param(i)
	return v if v > 0.0 else minf(0.0, b.param_unclamped(i))


## 这一层的基准
static func base_of(floor_no: int) -> float:
	return _row("base", floor_no)


## 这一层标准线角色的抗性（敌人出伤找平用）
static func std_resist(floor_no: int) -> float:
	return _row("std_resist", floor_no)


static func _row(key: String, floor_no: int) -> float:
	return float(data().get(key, {}).get(str(clampi(floor_no, 1, FLOOR_MAX)), 1.0))


## 要让通过率正好是 pass_pct（整数%）得有多少抗性（影子出表用，pass_rate 的反函数）
static func resist_for(pass_pct: float, base: float) -> float:
	return base * (100.0 - pass_pct) / pass_pct if pass_pct > 0.0 else 0.0


## 给界面：抗性 resist 在这一层挡掉百分之几（负数＝多挨百分之几）。floor_no 不传＝现在所在的层（战斗里是这场的层）
static func reduction_pct(resist: float, floor_no := 0) -> float:
	var f := floor_no if floor_no > 0 else current_floor()
	return (1.0 - pass_rate(resist, base_of(f))) * 100.0


# ---- 这场算第几层（D505、D506）----

## 正在打的那场；不在战斗里按所在地图、进度
static func current_floor(logic = null, s = null) -> int:
	if s == null:
		s = XState.current
	if logic == null:
		logic = XAlienBattle.active_logic()
	if logic != null and logic.has_meta(META_FLOOR) and is_same(logic.state, s):
		return int(logic.get_meta(META_FLOOR))
	return place_floor(s)


## 不在战斗里：图表（enemy_line.json 的 floor_by.maps，D509 定稿）→ 地图写的层 → 修行进度层
static func place_floor(s) -> int:
	if s == null:
		return 1
	var mp: Dictionary = XTianqiEnemyLine.table().get("floor_by", {}).get("maps", {}).get(str(int(s.map_id)), {})
	return clampi(int(mp.floor) if not mp.is_empty() else XTianqiSegAlien.floor_of(s), 1, FLOOR_MAX)


## XBattleLogic.setup 末尾（所有重标之后）调：定层数、给每只敌人定出伤找平数
static func setup(logic, s: XState) -> void:
	if logic.has_meta(META_FLOOR):
		logic.remove_meta(META_FLOOR)
	if not on(s):
		return
	logic.set_meta(META_FLOOR, battle_floor(logic, s))
	for e in logic.enemies:
		level_foe(logic, e)


## 四骑士三种场次各按几层（resist_base.json 的 horsemen）
static func horseman_floor(mode: String) -> int:
	return int(data().get("horsemen", {}).get(mode, FLOOR_MAX))


## 这场算第几层。和调怪（T879）同一份口径：XTianqiEnemyLine.floor_info（七印、守层者、心魔、敌群、角色挑战、神兵试炼、剧情战、地图）。
## 它不管的三种先认：四骑士三种场次、小猫试炼的龙按 36 层，马老师切磋按切磋对手的层，五条悟试炼按他的等级
static func battle_floor(logic, s: XState) -> int:
	if XTianqiHorsemen.active(logic):
		return horseman_floor(XTianqiHorsemen.mode_of(logic))
	for e in logic.enemies:
		if str(e.horseman.get("rec", {}).get("_ref", "")) == "dragon":
			return FLOOR_MAX
	var fi := XTianqiEnemyLine.floor_info(logic, s)
	if str(fi.src) in ["map", "map_name", "progress"]:
		var f := 0
		for e in logic.enemies:  # 马老师切磋（T880 的 spar_floor 走这里）
			f = maxi(f, XGuardianRework.guardian_floor(e))
		if f > 0:
			return f
		if XTianqiGojoTrial.active(logic):
			var a = s.actors.get(180)
			return XTianqiEnemyLine.level_floor(int(a.level) if a != null else int(s.actor_max_level))
	return clampi(int(fi.floor), 1, FLOOR_MAX)


# ---- 伤害结算（XDamage._calc_defense 调）----

## 这一下的通过率 [物理, 魔法]；keep＝无视之后剩下的比例
static func rates(b: XBattler, keep_p: float, keep_m: float, base: float) -> Array:
	return [pass_rate(after_pen(resist_of(b, 3), keep_p), base), pass_rate(after_pen(resist_of(b, 5), keep_m), base)]


## 这只怪要不要找平：总开关开着、是敌人、没按新公式铺过数（foe_set）
static func needs_level(logic, a) -> bool:
	if not FOE_LEVEL or not a is XEnemy or XTianqiEnemyLine.applied(a):  # T993：按新表写过数的怪免找平
		return false
	var fl = data().get("foe_set", {}).get(str(int((a as XEnemy).enemy_id)))
	if not fl is Array:
		return true
	return not fl.is_empty() and not fl.any(func(v): return int(v) == current_floor(logic))


## 敌人打我方：乘在通过率外面的出伤找平数 [物理, 魔法]；别的情况 [1, 1]
static func foe_out(logic, a: XBattler, b: XBattler) -> Array:
	if not b is XActor or not needs_level(logic, a):
		return [1.0, 1.0]
	var r = a.get_meta(META_OUT) if a.has_meta(META_OUT) else null
	if not r is Array or int(r[2]) != int((a as XEnemy).enemy_id):  # 变身、半路换记录的按新样子重定
		r = level_foe(logic, a)
	return r


## 敌人原来写死的数（fixed）归进物理／魔法后：打本层标准抗性的人时和原来一样多，抗性高的少挨、低的多挨
static func fixed_out(logic, a: XBattler, b: XBattler) -> Array:
	if not b is XActor or not needs_level(logic, a):
		return [1.0, 1.0]
	var f := current_floor(logic)
	var v := 1.0 / pass_rate(std_resist(f), base_of(f))
	return [v, v]


## 不走 XDamage 的敌人直伤（四骑士、烟火师终焉的旧口径）用：这一下的通过率（含找平）；0＝没开，按旧公式
static func strike_rate(logic, u, t, magical: bool) -> float:
	if not on(logic.state):
		return 0.0
	var i := 1 if magical else 0
	return pass_rate(resist_of(t, 5 if magical else 3), base_of(current_floor(logic))) * float(foe_out(logic, u, t)[i])


## 找平数 ＝ 旧公式打本层标准抗性的通过率 ÷ 新公式的。只看这只怪开场自己的攻击，不含状态和强化层
static func level_foe(logic, e: XEnemy) -> Array:
	var f := current_floor(logic)
	var std := [std_resist(f), std_resist(f)]
	if XTianqiGojoTrial.active(logic) and logic.get_meta(XTianqiGojoTrial.META).has("base"):  # 五条悟试炼的影子按他本人的抗性标的（def_nominal）
		var b: Dictionary = logic.get_meta(XTianqiGojoTrial.META).base
		std = [float(b.def), float(b.mdf)]
	var k: float = e.warehouse_rate() * e.boss_attribute_rate()
	var r := [1.0, 1.0, int(e.enemy_id)]
	for i in range(2):
		r[i] = XDamage.defense_rate(e.param_base([2, 4][i]) * k, std[i]) / pass_rate(std[i], base_of(f))
	e.set_meta(META_OUT, r)
	return r
