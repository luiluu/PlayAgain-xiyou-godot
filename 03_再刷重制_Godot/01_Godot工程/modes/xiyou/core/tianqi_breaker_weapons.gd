class_name XTianqiBreaker
extends RefCounted
## 【cc／小A·天启篇·未经审查】破印兵器（T773 C1+C2，设计稿 天启篇_专武撤除与替代武器_v0.2 第三节、8.1、卡 C；D339／D352）。
## 只管启封，西游档每个入口第一行就返回。
## 数据 tianqi_data/breaker_weapons.json：24 把＝6 方向 × 12 类各 2 把（同类两把方向互异）。
##
## 装备实例带 breaker: {key, stage}（随实例存档），stage：trial 试锋胚（65 级传说，5 词条／1 槽吸取）／seal 破印阶（75 级不朽，6 词条／2 槽吸取）。
## 底子照 gear_base.json 的等级×品质公式（XTianqiGear.new_base），随机词条、吸取、重铸、宝珠、异化走现成那几套，这里不另做。
##
## 固有特效 code（同一把重复穿两件只按 key 算一份；两阶一样）：
##   attack_times {value}                         装备攻次，不自己加：XTianqiLedger.equip_attack_times 汇总封顶
##   turn_hits_skill_dmg {hits, value}            本回合主动命中满 hits 段 → 本次余段或下次主动技能 ＋value% 进①技能池，不跨回合
##   dart_followup {pct, per_turn}                主动普攻或单体技命中后，随机追加 1 枚暗镖（本次直接伤 pct%，每回合限 per_turn 次，不触发再释放）
##   shadow_stack {agi_pct, dmg_pct, max}         主动命中叠 1 层急影（敏捷 +agi_pct%、伤害 +dmg_pct% 进③池，上限 max 层，至下回合末）
##   ally_bolt {pct, per_turn}                    队友施放单体攻击技后，自动向同目标补射冷箭（普攻 pct%，每回合限 per_turn 次，不占黑印 5 招、不触发再释放）
##   poise_strike {dmg_pct, tp}                   首回合或上回合防御／未攻击时，本回合首次主动技能伤害 +dmg_pct%（①池）并回 tp TP
##   heavy_cost {mp_pct, tp_cost, def_ignore, dmg_pct}  消耗 ≥mp_pct% 当前魔法或 ≥tp_cost TP 的技能：无视 def_ignore% 防御（计入总上限）＋伤害 +dmg_pct%（①池）
##   odd_thunder {dmg_pct, splash_pct}            奇数回合首次主动伤害技伤害 +dmg_pct%（①池）并溅射随机 1 名其他敌人 splash_pct%；上回合未放伤害技顺延
##   pierce_peak {dmg_pct, def_ignore}            单段命中或蓄势后首次主动出手：伤害 +dmg_pct%（③池）＋无视 def_ignore% 防御（计入总上限）
##   no_crit                                      不暴击（XBattleLogic.item_cri_raw／必爆／黑闪／云裳）
##   sure_hit                                     伤害招打敌人必中（只管命中，不免反击反射）
##   crit_to_dmg {per_crit, value, max}           面板暴击率每 per_crit% → ＋value% 进③池，封顶 max%
##   execute_dmg {below_pct, value}               目标生命低于 below_pct% 时伤害 +value%（③池）
##   kill_restore {mp_pct, tp, per_turn}          击倒敌人回复 mp_pct% 最大魔法与 tp TP（每回合限 per_turn 次）
##   low_hp_def_ignore {below_pct, def_ignore}    目标生命低于 below_pct% 时额外无视 def_ignore% 防御（计入总上限）
##   missing_hp_dmg {step_pct, value, max}        目标每损失 step_pct% 生命，伤害 +value%（③池），封顶 max%
##   kill_next_def_ignore {def_ignore}            单次攻击击倒敌人后，下回合首次主动攻击无视 def_ignore% 防御（计入总上限）
##   ailment_res_down {value, turns}              施加元素异常或持续伤害时，目标对应系抗性 −value%（持续 turns 回合，不叠加，不穿免疫）
##   dot_dmg_bonus {value}                        自身持续伤害 +value%
##   elem_switch_bonus {dmg_pct, refund_pct}      施放与上回合不同系的技能时，伤害 +dmg_pct%（①池）并返还 refund_pct% 消耗
##   fire_ice_dual {weak_dmg_pct, status_chance, status_turns}  攻击自带火／冰双系取优判定，命中弱点系伤害 +weak_dmg_pct%（①池）；命中 status_chance% 附加 status_turns 回合灼烧或冻伤
##   debuff_count_dmg {per_debuff, max}           目标每有 1 种减益或持续伤害，伤害 +per_debuff%（③池），封顶 max%
##   extend_debuff {turns, per_target_turn}       技能命中时随机延长目标 1 个非永久减益 turns 回合（每目标每回合限 per_target_turn 次）
##   attack_as_skill                              主动普攻视为凡技：吃技能、凡技伤加成
##   attack_restore {tp, mp_pct}                  主动普攻命中回 TP、最大魔法百分比，每次出手一次
##   attack_line_hit {value}                      只给主动普攻的攻击次数，和装备攻次共用一格（XTianqiAttackLine.zhihu_adds，T863）
##   warm {pct, max}                              热手：主动普攻命中后本场普攻伤害 +pct%（③池），每次出手一层，封顶 max%（T863）
##   star_mark {turns, hit_pct, crit_dmg_pct}     主动命中挂星标（turns 回合不叠加）：全队打带标目标命中 +hit_pct%、暴伤 +crit_dmg_pct%（④池）
##   silent_aid {hp_pct, tp}                      处于沉默或执行普攻／防御时，为生命最低的 1 名队友回复 hp_pct% 最大生命与 tp TP
##   attack_mp_restore {mp_pct}                   主动普攻命中回复自身 mp_pct% 最大魔法，每次出手一次
##   attack_cleanse {chance}                      主动普攻命中时 chance% 概率驱散自身或随机 1 名带减益队友 1 个可驱散减益
##   support_mp_refund {mp_pct}                   施放治疗／辅助技后返还 mp_pct% 魔法消耗
##   stat_rate {param, value}                     基础属性 param 倍率 +value%（XActor.param_rate）
##   periodic_shield {every_turns, hp_pct}        开战及每 every_turns 回合开始获得 hp_pct% 最大生命护盾
##   shielded_dmg {value}                         持盾时造成伤害 +value%（③池）
##   heal_shield_taken {value}                    自身受疗与护盾效果 +value%
##   shield_bonus_dmg {shield_pct, atk_cap_pct}   主动命中附加当前护盾 shield_pct% 的稳定伤害（上限自身主攻 atk_cap_pct%，同乘天启档位出伤倍率）
##   party_loss_shield {hp_pct, cooldown}         全队承受群体掉血或机制扣血后，为全体队友施加自身 hp_pct% 最大生命护盾（每 cooldown 回合限 1 次）
##   hp_counter {min_hp_pct, pct, heal_pct, per_turn}  受敌直接攻击时若生命高于 min_hp_pct%，自动反击（普攻 pct% 伤害并回自身 heal_pct% 最大生命，每回合限 per_turn 次，不触发再释放）

## 开关：false＝特效全不生效、不能铸造/升阶、不掉落（做好的武器照旧能穿）
static var ENABLED := true

const PATH := "res://modes/xiyou/tianqi_data/breaker_weapons.json"
const FIELD := "breaker"
const META := "tq_breaker"
const TRIAL := "trial"
const SEAL := "seal"
const IRON_TEMPLATE := 2873  # 借异化石作表外材料底模（非消耗、price=0 不可买卖）
const IRON_NAME := "破印铁"
const IRON_DESC := "取自三十层及以上强敌的玄铁残片，可在大厅铸兵台将试锋胚锻升为破印阶。不可买卖。"
const ST_FROSTBITE := 10961  # 燃霜表外冰系持续伤害状态「冻伤」（仅启封）
const ELEM_FIRE := 2
const ELEM_ICE := 3

static var _data: Dictionary = {}
static var _by_key: Dictionary = {}
static var _iron_rec: Dictionary = {}
static var _frost_rec: Dictionary = {}
## 派生攻击重入守卫（>0 表示正处于破印兵器派生结算中，严禁再触发任何破印特效／再释放／直接命中）
static var deriving := 0
## 测试用：掉落掷数磁带（[0.0, 1.0)）；空时走本场确定性随机流
static var drop_roll_tape: Array = []
## T835（掉率重设计 v1.0 卡 4，D464～D467；优化号 O-748）：四个可反复入口不乘难度倍率、只吃全队加成，五档各有基础率和硬顶，
## 递增概率＋每个入口连空 19 次后第 20 次必出（存档 flags.tianqi.drop.breaker_pity：{入口: [连空次数, 掷过次数]}）；
## 28～30 层守层者（含替身）首杀必给一把，每层只一次（breaker_guardian_got 层号数组），旧档已过的层算领过。
## 关掉回到 基础率 × 全队 × 难度倍率、不保底、守层者 35%。XTianqiDrop.REDESIGN_V10 关掉时一起关
static var DROP_V10 := true


static func data() -> Dictionary:
	if _data.is_empty():
		if XDataFile.missing(PATH):  # 发行包里没有（没发行的内容，见 发行内容审计.py）
			return {}
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = d if d is Dictionary else {}
		_by_key = {}
		for w in _data.get("weapons", []):
			_by_key[str(w.key)] = w
	return _data


static func reload_table() -> void:
	_data = {}
	_by_key = {}
	_iron_rec = {}
	_frost_rec = {}


static func on(s = null) -> bool:
	return ENABLED and XTianqi.active(s if s != null else XState.current)


static func iron_id() -> int:
	return int(data().get("iron_item", 3411))


# ---- 表外记录：破印铁（Items:3411）与冻伤（States:10961），仅启封档可见 ----

static func has_new(table_name: String, id: int) -> bool:
	if id <= 0 or not on(XState.current):
		return false
	if table_name == "Items":
		var iid := iron_id()
		return iid > 0 and id == iid
	if table_name == "States":
		return id == ST_FROSTBITE
	return false


static func new_rec(table_name: String, id: int, base_table: Array) -> Dictionary:
	if not has_new(table_name, id):
		return {}
	if table_name == "Items":
		if not _iron_rec.is_empty() and int(_iron_rec.get("id", 0)) == id:
			return _iron_rec
		var tpl: Dictionary = base_table[IRON_TEMPLATE] if IRON_TEMPLATE < base_table.size() and base_table[IRON_TEMPLATE] is Dictionary else {}
		var out: Dictionary = tpl.duplicate(true)
		out["id"] = id
		out["name"] = IRON_NAME
		out["description"] = IRON_DESC
		out["price"] = 0
		out["itypeId"] = 1
		out["consumable"] = false
		out["occasion"] = 3
		out["note"] = "<Not Independent Item>\n<quality:5>\n<ici:5>"
		out["meta"] = {"Not Independent Item": true, "quality": "5", "ici": "5"}
		_iron_rec = out
		return out
	if table_name == "States" and id == ST_FROSTBITE:
		if not _frost_rec.is_empty():
			return _frost_rec
		var desc := "回合结束受到寒冰持续伤害，敏捷 −5%"
		var note := "<BuffType:减益>\n<StateNote>\n%s\n</StateNote>" % desc
		_frost_rec = {
			"id": ST_FROSTBITE, "name": "冻伤", "iconIndex": 1168, "note": note,
			"traits": [{"code": 21, "dataId": 6, "value": 0.95}],
			"restriction": 0, "autoRemovalTiming": 2, "minTurns": 2, "maxTurns": 2, "priority": 60,
			"removeAtBattleEnd": true, "removeByDamage": false, "removeByRestriction": false, "removeByWalking": false,
			"chanceByDamage": 100, "stepsToRemove": 100, "motion": 0, "overlay": 0, "messageType": 1,
			"message1": "", "message2": "", "message3": "", "message4": "", "effects": [],
			"meta": {"BuffType": "减益", "StateNote": true, "/StateNote": true, "TianqiBreakerFrost": true}
		}
		return _frost_rec
	return {}


# ---- 认装备 ----

static func weapon(key: String) -> Dictionary:
	data()
	return _by_key.get(key, {})


static func all_weapons() -> Array:
	return data().get("weapons", [])


static func weapons_by_direction(dir_id: int) -> Array:
	return all_weapons().filter(func(w): return int(w.get("direction", 0)) == dir_id)


static func direction_name(dir_id: int) -> String:
	return str(data().get("directions", {}).get(str(dir_id), "方向 %d" % dir_id))


static func mark_of(e) -> Dictionary:
	var m = e.get(FIELD) if e is Dictionary else null
	return m if m is Dictionary else {}


static func stage_of(e) -> String:
	return str(mark_of(e).get("stage", ""))


## 身上某个固有特效的参数（第一条）；没有为空。光着手的 178 第 0 格不算（同 XActor.equip_list）
static func fx(a, code: String) -> Dictionary:
	var list := fx_all(a, code)
	return list[0] if not list.is_empty() else {}


## 身上某 code 的全部固有特效（同把重复穿两件按 key 去重只算一份）
static func fx_all(a, code: String) -> Array:
	if not a is XActor or not on():
		return []
	var out := []
	var seen_keys := {}
	var equips: Array = a.equips
	for i in range(1 if a._cat_bare else 0, equips.size()):
		var e = equips[i]
		if e is Dictionary and e.has(FIELD):
			var k := str(mark_of(e).get("key", ""))
			if k == "" or seen_keys.has(k):
				continue
			seen_keys[k] = true
			for f in weapon(k).get("effects", []):
				if str(f.code) == code:
					out.append(_t838_fx(k, f))
	return out


## T838（D469，Kyo 12-17 事项 73；T687 二次复量第 7 件）：斩风「攻击次数 +1」多打的那一下只打一半（damage_ops 2b）；
## 钝锋暴击率转增伤上限 +25% → +15%（灰印下压低输出）。其余破印兵器不动（沉铁剑同名效果照旧 25）。
## false＝回退（说明读档时按开关重写，refresh_desc）
static var ZHANFENG_HALF_HIT := true
static var DUNFENG_CRIT_CAP := true
const T838_FX := {"dunfeng": {"crit_to_dmg": {"max": 15}}}
const T838_HALF := 0.5
const T838_DESC := {
	"zhanfeng": ["攻击次数 +1（装备攻次合计上限 +1）", "攻击次数 +1，多打的这一下伤害减半（装备攻次合计上限 +1）"],
	"dunfeng": ["每 10% 暴击率转为 3% 伤害，上限 +25%", "每 10% 暴击率转为 3% 伤害，上限 +15%"],
	"zhihu": XTianqiAttackLine.ZHIHU_DESC,  # T863
}


static func _t838_fx(k: String, f: Dictionary) -> Dictionary:
	if not DUNFENG_CRIT_CAP or not T838_FX.has(k) or not (T838_FX[k] as Dictionary).has(str(f.code)):
		return f
	var d := f.duplicate(true)
	d.merge(T838_FX[k][str(f.code)], true)
	return d


## 兵器说明（固有特效那几行）：按 T838 开关换掉斩风、钝锋那一句
static func desc_of(w: Dictionary) -> String:
	var d := str(w.get("desc", ""))
	var row = T838_DESC.get(str(w.get("key", "")))
	return d.replace(str(row[0]), str(row[1])) if row is Array and _retuned(str(w.key)) else d


static func _retuned(k: String) -> bool:
	return XTianqiAttackLine.ZHIHU if k == "zhihu" else ZHANFENG_HALF_HIT if k == "zhanfeng" else DUNFENG_CRIT_CAP


## T838：读档后（XTianqiSave.after_load）把背包里、身上、普通仓库里的斩风、钝锋说明里那一句按开关换成当前的（词条行不动）；只启封档，幂等。返回改了几件
static func refresh_desc(s: XState) -> int:
	if s == null or not on(s):
		return 0
	return XTianqiSave.held_gear(s).filter(func(e): return refresh_item(e)).size()


## 一件的说明按开关换（星级仓库也用），改了返回 true
static func refresh_item(e: Dictionary) -> bool:
	if not e.has(FIELD):
		return false
	var key := str(mark_of(e).get("key", ""))
	var row = T838_DESC.get(key)
	if not row is Array:
		return false
	var from := str(row[0]) if _retuned(key) else str(row[1])
	var to := str(row[1]) if _retuned(key) else str(row[0])
	var hit := false
	for k in ["description", "tianqi_desc_base"]:
		if e.has(k) and str(e[k]).contains(from):
			e[k] = str(e[k]).replace(from, to)
			hit = true
	return hit


## 斩风的「攻击次数 +1」这会儿真加上了（装备攻次合计上限没被别的占满）
static func _zhanfeng_adds(a) -> bool:
	if not XTianqiLedger.equip_hits_on() or int(fx(a, "attack_times").get("value", 0)) <= 0:
		return false
	var gear := float(XTianqiLedger._attack_times_split(a)[0])
	var without := clampi(floori(gear + XTianqiAffixBattle.attack_times(a)), 0, XTianqiLedger.EQUIP_EXTRA_HITS_CAP)
	return XTianqiLedger._cap_equip_hits(a, gear) > without


## T838 R1：普攻这类「段数里含装备攻次」的招，每个目标的 times 段里有几段是斩风多打的（排在该目标那几段的最后）。
## 出手处（XBattleLogic._execute_body、XActionSequence._action_effect、XToji.effects）按目标逐段标 logic._extra_seg，不看全场总段数：
## 前面目标提前倒下、落空、再释放多出的段都不影响别的目标。云裳双针并行整串 ×2，多打的也是 2 段。不掷随机数
static func extra_segs(a, skill: Dictionary, times: int) -> int:
	if times <= 1 or not zhanfeng_half(a) or XBattleLogic.is_item(skill) or not XTianqiLedger._counts_attack_times(a, skill):
		return 0
	return clampi(XYunshang.repeats(a, skill, 1), 0, times - 1)


## 斩风这会儿真多给了一次攻击次数、且多打的那下要减半
static func zhanfeng_half(a) -> bool:
	return ZHANFENG_HALF_HIT and a is XActor and on() and _zhanfeng_adds(a)


## XBattleLogic.apply 开头：这一次结算是不是出手处标了的那一段，直接打在它的目标上（溅射、反击、派生、命中后引出的结算都不是）。
## 返回 {u, t, id} 或空；prev_hit＝外层 apply 的 _hit_direct（非 null 说明嵌在别的结算里）
static func extra_hit(logic, u, skill: Dictionary, t, prev_hit) -> Dictionary:
	if int(logic._extra_seg) <= 0 or int(logic._extra_seg) != int(skill.get("id", 0)) or prev_hit != null or not (u is XActor) or not is_same(t, logic._direct_target) \
			or deriving > 0 or XLiuying.sub or XTianqiSkills.counter_depth > 0 or XTianqiQiyinEffects.in_derived(logic) or XTianqiWeaponRework.deriving:
		return {}
	return {"u": u, "t": t, "id": int(skill.get("id", 0)), "rate": float(logic._extra_rate)}


static func is_extra_hit(logic, a, item: Dictionary, b) -> bool:
	var h: Dictionary = logic._extra_hit
	return not h.is_empty() and is_same(h.u, a) and is_same(h.t, b) and int(h.id) == int(item.get("id", 0))


static func has(a, code: String) -> bool:
	return not fx(a, code).is_empty()


# ---- 做一把、铸造试锋胚、原地升阶 ----

## 做一把（没进背包）。rng 给词条用，缺省走 XTianqiAffixRoll 的存档派生流
static func make(key: String, stage: String, s: XState, rng := Callable()) -> Dictionary:
	var w := weapon(key)
	if w.is_empty() or not on(s) or not data().get("stages", {}).has(stage):
		return {}
	var item := XGear.template("weapon", int(w.base_id))
	if item.is_empty():
		return {}
	item.params = [0, 0, 0, 0, 0, 0, 0, 0]
	item.traits = [{"code": XBattler.TRAIT_ATTACK_ELEMENT, "dataId": int(w.get("element", 1)), "value": 0}]
	item.note = ""
	item.price = 0
	item.erase("yep")
	var eq: Dictionary = item.get("equipment", {}).duplicate(true)
	eq["affixes"] = []
	eq["suits"] = []
	eq["requirements"] = {}
	item["equipment"] = eq
	item.wtypeId = int(w.wtype)
	item.etypeId = 1
	item.meta = {}
	item[FIELD] = {"key": key, "stage": stage}
	_dress(item, w, stage)
	item.baseName = str(item.name)
	XTianqiAffixRoll.apply(item, s, rng)
	return item


static func _stage_name(w: Dictionary, stage: String) -> String:
	return str(data().stages[stage].get("prefix", "")) + str(w.name)


## 按阶写等级、品质、名字、固有特效说明（词条行由 XTianqiAffixRoll.set_affixes 拼在后面）
static func _dress(item: Dictionary, w: Dictionary, stage: String) -> void:
	var st: Dictionary = data().stages[stage]
	item.meta["req_level"] = str(int(st.level))
	item.meta["quality"] = str(int(st.quality))
	item.name = _stage_name(w, stage)
	item.description = desc_of(w)
	if item.has("tianqi_desc_base"):
		item["tianqi_desc_base"] = item.description


## 身上穿着它的人；没人穿为 null
static func wearer(s: XState, item: Dictionary):
	for a in s.members():
		if a.raw_equip_list().any(func(e): return is_same(e, item)):
			return a
	return null


static func craft_trial_price() -> Dictionary:
	return data().get("craft_trial", {})


static func upgrade_price() -> Dictionary:
	return data().get("upgrade", {})


static func _price_error(s: XState, price: Dictionary) -> String:
	if int(s.gold) < int(price.get("gold", 0)):
		return "%s不足（需 %d）" % [str(XDB.system().get("currencyUnit", "精魂")), int(price.gold)]
	for m in price.get("items", []):
		var mid := int(m.id)
		var need := int(m.count)
		if s.item_count(mid) < need:
			var nm := str(XDB.rec("Items", mid).get("name", "材料"))
			return "%s不足（需 %d，当前 %d）" % [nm, need, s.item_count(mid)]
	return ""


static func _pay_price(s: XState, price: Dictionary) -> void:
	var g := int(price.get("gold", 0))
	if g > 0:
		s.gain_gold(-g)
	for m in price.get("items", []):
		s.gain_item(int(m.id), -int(m.count))


## 大厅 EV054 铸兵台：定向兑换试锋胚校验；能＝""
static func craft_trial_error(s: XState, key: String) -> String:
	if not on(s):
		return "当前无法铸造破印兵器"
	var w := weapon(key)
	if w.is_empty():
		return "未知的破印兵器"
	var price := craft_trial_price()
	var mf := int(price.get("min_floor", 21))
	if maxi(1, int(s.variable(20))) < mf:
		return "抵达神魔之塔第 %d 层后方可铸造" % mf
	return _price_error(s, price)


## 大厅 EV054 铸兵台：以人道意志碎片定向兑换一把 65 级试锋胚（事务校验，失败不扣材料）
static func craft_trial(s: XState, key: String, rng := Callable()) -> Dictionary:
	var err := craft_trial_error(s, key)
	if err != "":
		return {"error": err}
	var item := make(key, TRIAL, s, rng)
	if item.is_empty():
		return {"error": "铸造失败，材料未消耗"}
	_pay_price(s, craft_trial_price())
	s.register_gear(item)
	s.gear.append(item)
	return {"ok": item}


## 背包与队员装备栏里所有可升阶试锋胚 [{item, wearer}]
static func upgrade_candidates(s: XState) -> Array:
	if not on(s):
		return []
	var out := []
	var seen := []
	for a in s.members():
		for e in a.raw_equip_list():
			if e is Dictionary and stage_of(e) == TRIAL and not seen.any(func(x): return is_same(x, e)):
				seen.append(e)
				out.append({"item": e, "wearer": a})
	for e in s.gear:
		if e is Dictionary and stage_of(e) == TRIAL and not seen.any(func(x): return is_same(x, e)):
			seen.append(e)
			out.append({"item": e, "wearer": null})
	return out


## 现在能不能升阶；能＝""
static func upgrade_error(s: XState, item: Dictionary) -> String:
	if not on(s):
		return "当前无法升阶"
	var w := weapon(str(mark_of(item).get("key", "")))
	if w.is_empty() or stage_of(item) != TRIAL:
		return "仅试锋胚可锻升为破印阶"
	var who = wearer(s, item)
	if who == null and not XAlienation._has(s.gear, item):
		return "未持有该件试锋胚"
	if who != null and int(who.level) < int(data().stages[SEAL].level):
		return "佩戴者尚未达到 %d 级，请先卸下" % int(data().stages[SEAL].level)
	return _price_error(s, upgrade_price())


## 试锋胚 → 破印阶，原地升：同一个实例，已有词条（含吸取的）、宝珠、镶嵌、异化都不动，等级品质换成破印阶，词条补到破印阶的条数。
## 失败事务回滚不吞材料。返回 {ok: 新补的词条列表} 或 {error}
static func upgrade(s: XState, item: Dictionary, rng := Callable()) -> Dictionary:
	var err := upgrade_error(s, item)
	if err != "":
		return {"error": err}
	if not rng.is_valid():
		rng = XTianqiRandom.item_roll(s, item, "breaker_up")
	var w := weapon(str(item[FIELD].key))
	var old := _stage_name(w, TRIAL)
	var shown := str(item.name)
	var snap_stage := str(item[FIELD]["stage"])
	var snap_meta: Dictionary = (item.get("meta", {}) as Dictionary).duplicate(true)
	var snap_name := shown
	var snap_base_name := str(item.get("baseName", ""))
	var snap_desc := str(item.get("description", ""))
	var snap_desc_base := str(item.get("tianqi_desc_base", ""))
	var had_desc_base := item.has("tianqi_desc_base")
	var snap_affixes: Array = (item.get("tianqi_affixes", []) as Array).duplicate(true)
	item[FIELD]["stage"] = SEAL
	_dress(item, w, SEAL)
	if shown != old and shown.contains(old):  # 名字上挂着的异化前缀、强化后缀留着
		item.name = shown.replace(old, _stage_name(w, SEAL))
	item.baseName = snap_base_name.replace(old, _stage_name(w, SEAL))
	var list: Array = snap_affixes.duplicate(true)
	var added := XTianqiAffixRoll.fill(item, list, XTianqiAffixRoll._difficulty(s), rng, s)
	if list.size() <= snap_affixes.size() and added.is_empty():
		# 异常回滚：绝不扣材料
		item[FIELD]["stage"] = snap_stage
		item.meta = snap_meta
		item.name = snap_name
		item.baseName = snap_base_name
		item.description = snap_desc
		if had_desc_base:
			item["tianqi_desc_base"] = snap_desc_base
		return {"error": "升阶失败，材料未消耗"}
	_pay_price(s, upgrade_price())
	XTianqiAffixRoll.set_affixes(item, list)
	for a in s.members():
		a.param_mark_dirty()
		a.refresh_passive()
	return {"ok": added}


# ---- 旧兵精铸（T874）：优雅提琴、修补能量锤的后期升阶 ----

## 铸兵台「旧兵精铸」；false＝没有这一项（精铸过的照旧能用）
static var REFINE := true


static func refine_price() -> Dictionary:
	return data().get("refine", {})


## 这一件的精铸价：表里 prices.<武器号> 有单写的用它，没有用统一价
static func refine_cost(item: Dictionary) -> Dictionary:
	var r := refine_price()
	return r.get("prices", {}).get(str(int(item.get("base", 0))), r)


## 能精铸的：表里的旧兵，等级还没到精铸那一档（精铸只改等级、品质，不另记标记）
static func refinable(item) -> bool:
	var r := refine_price()
	return item is Dictionary and str(item.get("kind", "")) == "weapon" and not XTianqiGear.borrowed_base(item) and not r.is_empty() \
		and r.weapons.any(func(x): return int(x) == int(item.get("base", 0))) and int(item.get("meta", {}).get("req_level", 0)) < int(r.level)


## 精铸过的旧兵：名单里的武器，等级已到精铸那一档、原表没到（精铸不另记标记）。不看 REFINE，关了开关也认得出
static func is_refined(item) -> bool:
	var r := refine_price()
	if not (item is Dictionary) or r.is_empty() or str(item.get("kind", "")) != "weapon" or not r.weapons.any(func(x): return int(x) == int(item.get("base", 0))):
		return false
	return int(item.get("meta", {}).get("req_level", 0)) >= int(r.level) and int(XDB.rec("Weapons", int(item.base)).get("meta", {}).get("req_level", 0)) < int(r.level)


## 精铸后面板主涨哪一项（2＝物攻，4＝魔攻，-1＝照原表）：变招实际吃的那一种（refine.main.<武器号>）。原表是照物攻、魔攻哪列高分的，
## 红丸只写了物攻、变招却吃魔攻，至臻霸王丸两列一样、变招只吃物攻。REFINE_MAIN＝false 退回照原表
static var REFINE_MAIN := true
static func refine_main(item) -> int:
	if not REFINE_MAIN or not (item is Dictionary) or str(item.get("kind", "")) != "weapon":
		return -1
	var m := str(refine_price().get("main", {}).get(str(int(item.get("base", 0))), ""))
	return -1 if m == "" or not is_refined(item) else (4 if m == "mat" else 2)


## 星级仓库：精铸过的旧兵西游档不列、不能取（名字、等级、词条在那边都不对），原物留在仓库；启封档之间照常互通
static func star_refined_blocked(s: XState, item) -> bool:
	return is_refined(item) and not (s != null and XTianqi.active(s))


static func refine_candidates(s: XState) -> Array:
	if not REFINE or not on(s):
		return []
	var out := []
	for a in s.members():
		for e in a.raw_equip_list():
			if refinable(e):
				out.append({"item": e, "wearer": a})
	for e in s.gear:
		if refinable(e) and not out.any(func(c): return is_same(c.item, e)):
			out.append({"item": e, "wearer": null})
	return out


## 现在能不能精铸；能＝""
static func refine_error(s: XState, item: Dictionary) -> String:
	if not REFINE or not on(s) or not refinable(item):
		return "这件不能精铸"
	var r := refine_price()
	if maxi(1, int(s.variable(20))) < int(r.min_floor):
		return "抵达神魔之塔第 %d 层后方可精铸" % int(r.min_floor)
	var who = wearer(s, item)
	if who == null and not XAlienation._has(s.gear, item):
		return "未持有这件兵器"
	if who != null and int(who.level) < int(r.level):
		return "佩戴者尚未达到 %d 级，请先卸下" % int(r.level)
	return _price_error(s, refine_cost(item))


## 原地精铸：同一个实例，词条、宝珠、镶嵌都不动，等级品质换档，词条补满条数。返回 {ok: 新补的词条} 或 {error}，失败不动材料
static func refine(s: XState, item: Dictionary, rng := Callable()) -> Dictionary:
	var err := refine_error(s, item)
	if err != "":
		return {"error": err}
	if not rng.is_valid():
		rng = XTianqiRandom.item_roll(s, item, "refine")
	var r := refine_price()
	var base := str(XDB.rec("Weapons", int(item.base)).name)
	var meta: Dictionary = (item.get("meta", {}) as Dictionary).duplicate(true)
	meta["req_level"] = str(int(r.level))
	var note := str(item.get("note", ""))
	note = RegEx.create_from_string("<req_level:\\s*\\d+>").sub(note, "<req_level:%d>" % int(r.level), true)
	note = RegEx.create_from_string("等级需求:\\s*\\d+").sub(note, "等级需求:%d" % int(r.level), true)
	for k in ["quality", "ici"]:  # 备注和 meta 都要改：改写过卡面的装备（XTianqiSkills.gear_view）从备注重读 meta
		if int(meta.get(k, 0)) < int(r.quality):
			meta[k] = str(int(r.quality))
			note = RegEx.create_from_string("<%s:\\s*\\d+>" % k).sub(note, "<%s:%d>" % [k, int(r.quality)], true)
	item.meta = meta
	item.note = note
	for k in ["name", "baseName"]:
		if item.has(k) and not str(item[k]).contains(str(r.prefix)):
			item[k] = str(item[k]).replace(base, str(r.prefix) + base)
	var list: Array = (item.get("tianqi_affixes", []) as Array).duplicate(true)
	var added := XTianqiAffixRoll.fill(item, list, XTianqiAffixRoll._difficulty(s), rng, s)  # T908：漏传存档，技能词条打开时精铸会崩
	XTianqiAffixRoll.set_affixes(item, list)
	_pay_price(s, refine_cost(item))
	for a in s.members():
		a.param_mark_dirty()
		a.refresh_passive()
	return {"ok": added}


# ---- 22～31 层掉落与破印铁投放（读取 drop_table.json breaker_drop） ----

static func _drop_cfg() -> Dictionary:
	var v = XTianqiDrop.table().get("breaker_drop", {})
	return v if v is Dictionary else {}


## 战斗所在楼层：优先守层者／31层守护者敌群，其次深渊地图表，最后地图父链
static func drop_floor(s: XState, troop_id: int) -> int:
	if s == null:
		return 0
	var gf := int(XZhenqi.GUARDIANS.get(troop_id, 0))
	if gf == 0:
		gf = int(XZhenqi.STAND_IN_GUARDIANS.get(troop_id, 0))
	if gf > 0:
		return gf
	var f31: Dictionary = _drop_cfg().get("seal", {}).get("floor31_troops", {})
	if f31.has(str(troop_id)):
		return 31
	var lay = XAbyssMerchant.LAYERS.get(int(s.map_id), "")
	if str(lay).is_valid_int():
		return int(lay)
	var mf := XDungeon.fight_floor(int(s.map_id))
	return mf


static func _is_abyss_or_elite(logic, s: XState) -> bool:
	if XAbyssMerchant.LAYERS.has(int(s.map_id)):
		return true
	for e in logic.enemies:
		if e.hidden:
			continue
		var cls := XTianqiSegAlien.class_of(e)
		if cls in ["abyss", "very_rare", "rare", "guardian"]:
			return true
		if XTianqiCombat.boss_or(e, XZhenqi.is_boss_enemy(e) or XBossStatus.is_boss(e)):  # 结算时敌人已倒下，XBossStatus.is_boss 只认活着的
			return true
	return false


static func _is_dungeon_boss(logic, s: XState) -> bool:
	var in_dun := int(s.variable(XDungeon.VAR_INSIDE)) > 0
	for e in logic.enemies:
		if not e.hidden and XTianqiCombat.boss_or(e, XZhenqi.is_boss_enemy(e) or XBossStatus.is_boss(e)):
			return in_dun or not XAbyssMerchant.LAYERS.has(int(s.map_id))
	return false


static func _dirs_for_band(bands: Array, floor_no: int) -> Array:
	for b in bands:
		if b is Dictionary and floor_no >= int(b.get("from", 0)) and floor_no <= int(b.get("to", 0)):
			return (b.get("directions", []) as Array).map(func(x): return int(x))
	return []


static func _pool_for_dirs(dirs: Array) -> Array:
	if dirs.is_empty():
		return []
	return all_weapons().filter(func(w): return dirs.has(int(w.get("direction", 0))))


static func _next_drop_f(sub) -> float:
	if not drop_roll_tape.is_empty():
		return float(drop_roll_tape.pop_front())
	return sub.next_float("tianqi_breaker_drop", "0") if sub != null else randf()  # 随机守卫：无战斗随机流（sub 为空）时的兜底，仅试算调用


## 试算一场战斗的破印兵器掉落规格：{stage, rate, dirs, floor, entry}（空字典＝无资格）；entry 是 v10.entries 的键，守层者是 "guardian"
static func drop_spec(logic) -> Dictionary:
	if logic == null or not on(logic.state):
		return {}
	var s: XState = logic.state
	var cfg := _drop_cfg()
	if cfg.is_empty():
		return {}
	var tid := int(logic.troop_id)
	var fl := drop_floor(s, tid)
	if fl <= 0:
		return {}
	# 1) 28～31 层破印阶
	var seal_cfg: Dictionary = cfg.get("seal", {})
	var sfl: Array = seal_cfg.get("floors", [28, 31])
	var f31: Dictionary = seal_cfg.get("floor31_troops", {})
	if f31.has(str(tid)):
		var dirs := (f31[str(tid)] as Array).map(func(x): return int(x))
		return {"stage": SEAL, "rate": float(seal_cfg.get("floor31_rate", 0.30)), "dirs": dirs, "floor": 31, "entry": "f31"}
	if sfl.size() >= 2 and fl >= int(sfl[0]) and fl <= int(sfl[1]):
		var is_g := int(XZhenqi.GUARDIANS.get(tid, 0)) == fl or int(XZhenqi.STAND_IN_GUARDIANS.get(tid, 0)) == fl
		if is_g or _is_abyss_or_elite(logic, s):
			var dirs := _dirs_for_band(seal_cfg.get("bands", []), fl)
			if dirs.is_empty() and fl == 31:
				dirs = [1, 2, 3, 4, 5, 6]
			if not dirs.is_empty():
				var rate := float(seal_cfg.get("guardian_rate", 0.35)) if is_g else float(seal_cfg.get("elite_rate", 0.22))
				return {"stage": SEAL, "rate": rate, "dirs": dirs, "floor": fl, "entry": "guardian" if is_g else "abyss_elite"}
	# 2) 22～27 层试锋胚
	var tr_cfg: Dictionary = cfg.get("trial", {})
	var tfl: Array = tr_cfg.get("floors", [22, 27])
	if tfl.size() >= 2 and fl >= int(tfl[0]) and fl <= int(tfl[1]):
		var is_boss := _is_dungeon_boss(logic, s)
		var is_el := _is_abyss_or_elite(logic, s)
		if is_boss or is_el:
			var dirs := _dirs_for_band(tr_cfg.get("bands", []), fl)
			if not dirs.is_empty():
				var rate := float(tr_cfg.get("boss_rate", 0.25)) if is_boss else float(tr_cfg.get("elite_rate", 0.18))
				return {"stage": TRIAL, "rate": rate, "dirs": dirs, "floor": fl, "entry": "trial_boss" if is_boss else "trial_elite"}
	return {}


static func _v10_cfg() -> Dictionary:
	var v = _drop_cfg().get("v10")
	return v if v is Dictionary else {}


## T835 新规则开着没有
static func drop_v10_on(s = null) -> bool:
	return DROP_V10 and XTianqiDrop.REDESIGN_V10 and on(s) and not _v10_cfg().is_empty()


## 这一层守层者的首杀破印兵器领过没有：有记录，或旧档已经过了这一层（变量 20 大于层号，口径同守层者首杀装备和神秘珠）。只读，不建分区
static func guardian_claimed(s: XState, floor_no: int) -> bool:
	if s == null or int(s.variable(20)) > floor_no:
		return true
	var acct = XTianqiSave.peek(s, "drop")
	var got = acct.get("breaker_guardian_got") if acct is Dictionary else null
	return got is Array and (got as Array).any(func(v): return int(v) == floor_no)  # 读档回来是小数，按整数比


## 这一场归哪个入口："guardian_first"＝守层者首杀必给；领过之后 T466 走 f31，其余走深渊精英。大厅牢妲的再挑战不看领没领过，一律 f31：首杀那把留给正式的 30 层
static func v10_entry(s: XState, sp: Dictionary, troop_id: int) -> String:
	var entry := str(sp.get("entry", ""))
	if entry != "guardian":
		return entry
	var cfg := _v10_cfg()
	var again := (cfg.get("rechallenge_troops", []) as Array).any(func(v): return int(v) == troop_id)
	if bool(cfg.get("guardian_first_sure", true)) and not guardian_claimed(s, int(sp.floor)) and not (again and int(s.map_id) == XTianqiTrim.HALL_MAP):
		return "guardian_first"
	return "f31" if again else "abyss_elite"


## 可反复入口的面板概率：基础率 × mult（全队加成 × 荒年），再夹硬顶；不乘难度倍率
static func v10_rate(s: XState, entry: String, mult: float) -> float:
	var row: Dictionary = _v10_cfg().get("entries", {}).get(entry, {})
	var diff := str(s.flags.tianqi.get("difficulty", ""))
	var rates: Dictionary = row.get("rate", {})
	if not rates.has(diff):
		diff = "xunchang"
	return clampf(float(rates.get(diff, 0.0)) * mult, 0.0, float(row.get("cap", {}).get(diff, 1.0)))


## 掷一次可反复入口并记账。随机数由存档种子和这个入口掷过的次数算出（同招牌掉落），读档重打结果一样
static func v10_roll(s: XState, entry: String, p: float) -> bool:
	if p <= 0.0:
		return false
	var d := XTianqiDrop.store(s)
	var row = d.breaker_pity.get(entry)
	var fails := int(row[0]) if row is Array and row.size() >= 2 else 0
	var total := int(row[1]) if row is Array and row.size() >= 2 else 0
	var r := float(drop_roll_tape.pop_front()) if not drop_roll_tape.is_empty() else XTianqiRandom.drop_hash(int(d.get("seed", 0)), "breaker:" + entry, total)
	var hit := fails + 1 >= int(_v10_cfg().get("pity", 20)) or r < XTianqiDrop.signature_chance(p, fails)
	d.breaker_pity[entry] = [0 if hit else fails + 1, total + 1]
	return hit


static func _mark_guardian(s: XState, floor_no: int) -> void:
	var got: Array = XTianqiDrop.store(s).breaker_guardian_got
	if not got.any(func(v): return int(v) == floor_no):
		got.append(floor_no)


## XBattleLogic.grant 调：胜利后结算 22～31 层破印兵器与 30/31 层破印铁掉落
static func grant_battle(logic) -> Array:
	if logic == null or not on(logic.state):
		return []
	var s: XState = logic.state
	if logic.enemies.any(func(e): return e.zq_trial_loot) or XTianqiGojoTrial.no_rewards(logic):
		return []
	if not logic.enemies.any(func(e): return not e.hidden):
		return []
	var sub = logic.random.reward_for("tianqi_breaker") if logic.random != null else null
	var rng := func(): return _next_drop_f(sub)
	var got := []
	# 1) 破印兵器（试锋胚／破印阶）
	var sp := drop_spec(logic)
	if not sp.is_empty():
		var party := XTianqiDrop.party_mult(s, XTianqiDrop._members(logic))
		var famine := XTianqiFamineAlien.drop_mult(logic)
		var entry := v10_entry(s, sp, int(logic.troop_id)) if drop_v10_on(s) else ""
		var hit := false
		if entry == "guardian_first":
			hit = true
		elif entry != "":
			hit = v10_roll(s, entry, v10_rate(s, entry, party * famine))
		else:
			hit = float(rng.call()) < minf(1.0, float(sp.rate) * (party * XTianqiDrop.difficulty_mult(s) * famine))
		if hit:
			var pool := _pool_for_dirs(sp.dirs)
			if not pool.is_empty():
				var w: Dictionary = pool[clampi(floori(float(rng.call()) * pool.size()), 0, pool.size() - 1)]
				var item := make(str(w.key), str(sp.stage), s, rng)
				if not item.is_empty():
					s.register_gear(item)
					var wk := XTianqiWeakAffix.try_drop(item, s)  # T958：破印阶不朽武器掉落同样按规则掷弱者专属
					s.gear.append(item)
					if entry == "guardian_first":
						_mark_guardian(s, int(sp.floor))
					got.append({"type": "weapon", "item": item})
					var wt := XTianqiWeakCard.short_tag(item, s) if wk != "" else ""
					logic.victory_texts.append("获得 " + str(item.name) + (" · " + wt if wt != "" else ""))
	# 2) 30/31 层精英与强敌掉落破印铁
	var iron_cfg: Dictionary = _drop_cfg().get("iron", {})
	var ifl: Array = iron_cfg.get("floors", [30, 31])
	var tid := int(logic.troop_id)
	var fl := drop_floor(s, tid)
	var f31: Dictionary = _drop_cfg().get("seal", {}).get("floor31_troops", {})
	if ifl.size() >= 2 and fl >= int(ifl[0]) and fl <= int(ifl[1]):
		var ok_elite: bool = f31.has(str(tid)) or int(XZhenqi.GUARDIANS.get(tid, 0)) == fl or int(XZhenqi.STAND_IN_GUARDIANS.get(tid, 0)) == fl or _is_abyss_or_elite(logic, s)
		if ok_elite and float(rng.call()) < float(iron_cfg.get("rate", 1.0)):
			var rng_arr: Array = iron_cfg.get("f31_count" if fl >= 31 else "f30_count", [1, 2])
			var lo := int(rng_arr[0]) if rng_arr.size() >= 1 else 1
			var hi := int(rng_arr[1]) if rng_arr.size() >= 2 else lo
			var cnt := lo if hi <= lo else lo + clampi(floori(float(rng.call()) * float(hi - lo + 1)), 0, hi - lo)
			var iid := int(iron_cfg.get("item_id", iron_id()))
			if cnt > 0 and iid > 0:
				s.gain_item(iid, cnt)
				got.append({"type": "iron", "id": iid, "count": cnt})
				logic.victory_texts.append("获得 %s ×%d" % [IRON_NAME, cnt])
	return got


# ---- 战斗：本场数据（挂在 logic 上，收场清）----

static func _store(logic) -> Dictionary:
	if not logic.has_meta(META):
		logic.set_meta(META, {"units": {}, "frames": [], "marks": {}, "res_down": {}, "frost_dot": {}, "extend_turn": 0, "extend_targets": {}})
	return logic.get_meta(META)


## 每名角色本场与本回合状态；跨回合时只重置 per-turn 计数，保留持久叠层／顺延／上回合记忆
static func _unit(logic, a) -> Dictionary:
	var units: Dictionary = _store(logic).units
	var u: Dictionary = units.get(a, {})
	if u.is_empty():
		u = {
			"turn": int(logic.turn),
			"hits": 0, "armed": false, "spent": false,
			"dart_used": 0, "bolt_used": 0, "kill_restore_used": 0, "counter_used": 0,
			"acted_skill": false, "acted_attack": false, "guarded": false,
			"last_guarded": false, "last_attacked": false, "last_elem": 0, "this_elem": 0,
			"shadow_stacks": 0, "shadow_until": 0,
			"thunder_ready": int(logic.turn) % 2 == 1,
			"next_pen_turn": 0, "next_pen_val": 0, "next_pen_used": false,
			"extend_targets": {},
			"party_shield_turn": 0,
		}
		units[a] = u
	elif int(u.turn) != int(logic.turn):
		u.turn = int(logic.turn)
		u.hits = 0
		u.armed = false
		u.spent = false
		u.dart_used = 0
		u.bolt_used = 0
		u.kill_restore_used = 0
		u.counter_used = 0
		u.acted_skill = false
		u.acted_attack = false
		u.guarded = false
		u.this_elem = 0
		u.extend_targets = {}
	return u


## 开战（XBattleLogic.setup）：建本场数据、压阵枪开战护盾
static func start_battle(logic) -> void:
	if logic == null:
		return
	if logic.has_meta(META):
		logic.remove_meta(META)
	if not on(logic.state):
		return
	_store(logic)
	for a in logic.actors:
		if not a.is_alive():
			continue
		var ps := fx(a, "periodic_shield")
		if not ps.is_empty():
			var sh := floorf(float(a.mhp) * float(ps.hp_pct) / 100.0)
			if sh > 0.0:
				a.add_shield(sh)


## 回合开始（XBattleLogic._start_turn_body 末尾，turn 已 +1）：压阵枪每 3 回合护盾、轰雷筒奇数回合充能
static func start_turn(logic) -> void:
	if logic == null or not on(logic.state):
		return
	var st := _store(logic)
	var t := int(logic.turn)
	if int(st.get("extend_turn", 0)) != t:
		st["extend_turn"] = t
		st["extend_targets"] = {}
	for a in logic.actors:
		if not a.is_alive():
			continue
		var un := _unit(logic, a)
		var ps := fx(a, "periodic_shield")
		if not ps.is_empty():
			var every := int(ps.every_turns)
			if every > 0 and t >= every and t % every == 0:
				var sh := floorf(float(a.mhp) * float(ps.hp_pct) / 100.0)
				if sh > 0.0:
					a.add_shield(sh)
		if has(a, "odd_thunder") and t % 2 == 1:
			un.thunder_ready = true


## 回合结束（XBattleLogic.end_turn）：滚存上回合记录、急影过期、星标与余烬枝减抗递减（白印不愈不减）
static func end_turn(logic) -> void:
	if logic == null or not on(logic.state) or not logic.has_meta(META):
		return
	var st := _store(logic)
	var t := int(logic.turn)
	var no_cure := XTianqiQiyinRule.active(logic) and XTianqiQiyinRule.rule_of(logic) == "no_cure"
	for a in logic.actors:
		if not st.units.has(a):
			continue
		var un: Dictionary = st.units[a]
		if int(un.turn) != t:
			un.last_guarded = false
			un.last_attacked = false
			un.last_elem = 0
			un.this_elem = 0
		else:
			un.last_guarded = bool(un.guarded)
			un.last_attacked = bool(un.acted_attack)
			un.last_elem = int(un.this_elem)
			un.this_elem = 0
		# 轰雷筒：上回合未放伤害技则顺延至下次出手
		if has(a, "odd_thunder") and not (int(un.turn) == t and bool(un.acted_skill)):
			un.thunder_ready = true
		# 掠影刃急影：持续至下回合结束
		if int(un.shadow_stacks) > 0 and t >= int(un.shadow_until):
			un.shadow_stacks = 0
			un.shadow_until = 0
			a.param_mark_dirty()
	# 星标递减
	for target in (st.marks as Dictionary).keys().duplicate():
		if not is_instance_valid(target) or not target.is_alive():
			st.marks.erase(target)
			continue
		if no_cure and XTianqiQiyinRule._hits(logic, target):
			continue
		var mk: Dictionary = st.marks[target]
		mk.turns = int(mk.turns) - 1
		if int(mk.turns) <= 0:
			st.marks.erase(target)
	# 余烬枝减抗递减
	for target in (st.res_down as Dictionary).keys().duplicate():
		if not is_instance_valid(target) or not target.is_alive():
			st.res_down.erase(target)
			continue
		if no_cure and XTianqiQiyinRule._hits(logic, target):
			continue
		var emap: Dictionary = st.res_down[target]
		for ek in emap.keys().duplicate():
			emap[ek].turns = int(emap[ek].turns) - 1
			if int(emap[ek].turns) <= 0:
				emap.erase(ek)
		if emap.is_empty():
			st.res_down.erase(target)


## 镇海杵：全队承受机制扣血（震印星坠、殉印献祭）或敌方群体掉血后触发全队护盾（须我方实际掉血 > 0）
static func on_party_mechanic_loss(logic, actor_hp_lost := 1.0) -> Array:
	if logic == null or not on(logic.state) or actor_hp_lost <= 0.0:
		return []
	var logs := []
	var t := int(logic.turn)
	for h in logic.actors:
		if not h.is_alive():
			continue
		var f := fx(h, "party_loss_shield")
		if f.is_empty():
			continue
		var un := _unit(logic, h)
		var last := int(un.party_shield_turn)
		if last > 0 and t - last < int(f.cooldown):
			continue
		un.party_shield_turn = t
		var sh := floorf(float(h.mhp) * float(f.hp_pct) / 100.0)
		if sh <= 0.0:
			continue
		for ally in logic.actors:
			if ally.is_alive():
				ally.add_shield(sh)
		logs.append({"type": "battle_text", "text": "%s 镇海杵护持全队，施加护盾。" % h.display_name()})
	return logs


## act 开头：记下主动出手的这一招（同 XTianqiQiling 的 main：反击、派生、再释放、追加释放都不是主动出手）
static func act_begin(logic, u, skill) -> void:
	if not on(logic.state):
		return
	var is_it: bool = skill is Dictionary and XBattleLogic.is_item(skill)
	var planned := _planned_hits(u, skill) if u is XActor and skill is Dictionary and not is_it else 1
	var sk_elem := _skill_main_element(u, skill) if u is XActor and skill is Dictionary and not is_it else 0
	var is_dmg := skill is Dictionary and int(skill.get("damage", {}).get("type", 0)) in [1, 5]
	var poise := false
	var last_elem_snap := 0
	var thunder := false
	var next_pen := false
	if u is XActor and skill is Dictionary and not is_it:
		var un := _unit(logic, u)
		XTianqiAttackLine.guard_end(logic, u)
		last_elem_snap = int(un.last_elem)
		poise = _poise_ready(logic, u)
		thunder = is_dmg and is_skill(u, skill) and has(u, "odd_thunder") and bool(un.thunder_ready)
		next_pen = is_dmg and int(un.next_pen_turn) == int(logic.turn) and not bool(un.next_pen_used) and int(un.next_pen_val) > 0
	_store(logic).frames.append({
		"u": u, "skill": skill, "main": true, "restored": false, "boosted": false,
		"direct_dmg": 0.0, "direct_elem": sk_elem, "settled_elem": 0, "has_settled_elem": false,
		"last_elem_snap": last_elem_snap, "direct_targets": [], "resolved_targets": [], "cast_targets": [], "pending_kills": [],
		"enemy_hit_actors": [], "enemy_direct_actors": [], "extra_logs": [],
		"planned_hits": planned, "hit_count": 0, "shield_bonus_done": false,
		"cleanse_done": false, "ranshuang_done": false, "mp_restored": false,
		"poise_armed": poise, "poise_done": false, "heavy_cost": false,
		"paid_mp": 0.0, "paid_tp": 0.0, "thunder": thunder,
		"next_pen": next_pen, "refunded": false, "guarded": false,
	})


## T874：普攻变招（最后的牌、霸王连斩、红丸）后，主动帧改记变出来的那一招，否则连击、热手对不上帧里的技能号
static func note_form(logic, u, from: Dictionary, skill: Dictionary) -> void:
	if int(from.get("id", 0)) == int(skill.get("id", 0)) or not XTianqiAttackLine.is_form(u, int(skill.get("id", 0))):
		return
	var f := _main_frame(logic, u, from)
	if not f.is_empty():
		f.skill = skill


## _execute_body 确定最终执行段数与目标后调用：
## 1) 同步贯岳真实直接段数（含 AgainUse、七印攻次与角色段数包装）
## 2) 登记连珠弩单体技能出手目标（即使后续未命中/被闪避也可补射）
## 3) 消费开膛斧下回合首次攻击穿防（出手即消费，不留给后续攻击重复领）
static func note_exec(logic, u, skill: Dictionary, exec_repeats: int, targets: Array, is_seq := false) -> void:
	if logic == null or not on(logic.state) or not (u is XActor) or not logic.has_meta(META):
		return
	var frames: Array = _store(logic).frames
	if frames.is_empty():
		return
	var f: Dictionary = frames[-1]
	if not bool(f.main) or not is_same(f.u, u) or deriving > 0 or XTianqiQiyinEffects.in_derived(logic) or XTianqiWeaponRework.deriving:
		return
	if XBattleLogic.is_item(skill):
		return
	var is_dmg := int(skill.get("damage", {}).get("type", 0)) in [1, 5]
	# 1) 贯岳：同步真实直接段数（序列 ACTION EFFECT、AgainUse、七印攻次、角色段数包装）
	f.planned_hits = _actual_exec_hits(u, skill, exec_repeats, targets, is_seq)
	# 2) 连珠弩／万象残页：按实际出手顺序记录非普攻伤害技的敌方目标（仅跳过连续重复，兼顾首目标与末目标口径；连珠弩在 act_end 仍限 scope==1）
	if is_dmg and not u.is_attack(skill):
		var ctgts: Array = f.cast_targets
		for t in targets:
			if t is XEnemy and (ctgts.is_empty() or not is_same(ctgts[-1], t)):
				ctgts.append(t)
	# 3) 开膛斧（P1-6）：下回合首次主动攻击仅在确认进入真正出手（有目标、未被封印/禁用取消）时消费穿防
	if is_dmg and bool(f.next_pen) and not targets.is_empty():
		_unit(logic, u).next_pen_used = true


static func note_guard(logic, u) -> void:
	if not on(logic.state) or not (u is XActor):
		return
	_unit(logic, u).guarded = true
	var frames: Array = _store(logic).frames
	if not frames.is_empty() and is_same(frames[-1].u, u):
		frames[-1].guarded = true


## pay_skill_cost 处记下实付 MP/TP 与付前 MP（供破城、万象残页、清净杖）
static func note_paid_cost(logic, u, skill: Dictionary, mp_before: float, mp_paid: float, tp_paid: float) -> void:
	if not on(logic.state) or not (u is XActor) or not logic.has_meta(META):
		return
	var f := _main_frame(logic, u, skill)
	if f.is_empty():
		return
	f.paid_mp = maxf(0.0, mp_paid)
	f.paid_tp = maxf(0.0, tp_paid)
	var hc := fx(u, "heavy_cost")
	if not hc.is_empty() and not u.is_attack(skill):
		var mp_ok := mp_paid > 0.0 and mp_before > 0.0 and mp_paid >= mp_before * float(hc.mp_pct) / 100.0
		var tp_ok := tp_paid >= float(hc.tp_cost)
		if mp_ok or tp_ok:
			f.heavy_cost = true


## 主动那一招执行完：之后的派生、追加不算主动
static func main_end(logic) -> void:
	if not logic.has_meta(META):
		return
	var frames: Array = _store(logic).frames
	if not frames.is_empty():
		frames[-1].main = false


## 行动收尾（兼容旧的无参调法 act_end(lg) 与新调用 act_end(lg, started, skipped)）
static func act_end(logic, started := true, skipped := false) -> Array:
	if not logic.has_meta(META) or _store(logic).frames.is_empty():
		return []
	var f: Dictionary = _store(logic).frames.pop_back()
	var u = f.u
	var skill = f.skill
	var logs := []
	if not on(logic.state):
		return logs
	logs.append_array(f.get("extra_logs", []))
	if u is XActor:
		var un := _unit(logic, u)
		if bool(f.boosted):
			un.spent = true
		var is_it: bool = skill is Dictionary and XBattleLogic.is_item(skill)
		var is_dmg := skill is Dictionary and int(skill.get("damage", {}).get("type", 0)) in [1, 5]
		var is_atk: bool = skill is Dictionary and not is_it and u.is_attack(skill)
		var is_guard := bool(f.guarded) or (skill is Dictionary and not is_it and int(skill.get("id", 0)) == XBattleLogic.GUARD_SKILL)
		if started and not skipped and skill is Dictionary and not is_it:
			var eff_elem := 0
			if is_dmg:
				un.acted_attack = true
				if is_skill(u, skill):
					un.acted_skill = true
				# 万象残页（P1-3）：增伤与返耗共用同一实际伤害赢家元素；仅由非普攻主动伤害技写入本回合有效系，普攻不覆写
				if not is_atk:
					eff_elem = _resolved_skill_elem(logic, u, skill, f)
					un.this_elem = eff_elem
				if bool(f.thunder):
					un.thunder_ready = false
			# 1) 裂山槌：蓄势主动技能回 15 TP
			var ps := fx(u, "poise_strike")
			if not ps.is_empty() and bool(f.poise_armed) and is_dmg and is_skill(u, skill) and not bool(f.poise_done):
				f.poise_done = true
				u.tp = minf(u.max_tp(), u.tp + float(ps.tp))
			# 2) 万象残页（P1-3）：与实际伤害赢家元素共用口径（无属性或同系不返耗）
			var esw := fx(u, "elem_switch_bonus")
			if not esw.is_empty() and not is_atk and is_dmg and not bool(f.refunded):
				var esw_ok := int(f.last_elem_snap) > 0 and eff_elem > 0 and eff_elem != int(f.last_elem_snap)
				if esw_ok:
					f.refunded = true
					var pct := float(esw.refund_pct) / 100.0
					if float(f.paid_mp) > 0.0:
						u.mp = minf(u.mmp, u.mp + floorf(float(f.paid_mp) * pct))
					if float(f.paid_tp) > 0.0:
						u.tp = minf(u.max_tp(), u.tp + floorf(float(f.paid_tp) * pct))
			# 3) 清净杖：治疗或辅助技返还 12% 蓝耗
			var sref := fx(u, "support_mp_refund")
			if not sref.is_empty() and not is_atk and not is_guard and not is_dmg and float(f.paid_mp) > 0.0 and not bool(f.refunded):
				f.refunded = true
				u.mp = minf(u.mmp, u.mp + floorf(float(f.paid_mp) * float(sref.mp_pct) / 100.0))
			# 4) 无声录：沉默态或普攻／防御时援护生命最低的 1 名队友
			var sa := fx(u, "silent_aid")
			if not sa.is_empty() and (_is_silenced(logic, u) or is_atk or is_guard):
				var ally = _lowest_hp_ally(logic)
				if ally != null:
					var heal := XTianqiCombat.heal_amount(ally, floorf(float(ally.mhp) * float(sa.hp_pct) / 100.0), "ally_heal", logic.state)
					if heal > 0.0:
						ally.hp = minf(float(ally.mhp), ally.hp + heal)
						ally.refresh_resources()
					ally.tp = minf(ally.max_tp(), ally.tp + float(sa.tp))
			# 5) 确认击倒（序列 IMMORTAL 已解除）：断息回蓝回 TP、开膛斧下回合穿防
			var killed := false
			for e in f.pending_kills:
				if is_instance_valid(e) and e.is_dead():
					killed = true
					break
			if killed:
				var kr := fx(u, "kill_restore")
				if not kr.is_empty() and int(un.kill_restore_used) < int(kr.per_turn):
					un.kill_restore_used = int(un.kill_restore_used) + 1
					u.mp = minf(u.mmp, u.mp + floorf(float(u.mmp) * float(kr.mp_pct) / 100.0))
					u.tp = minf(u.max_tp(), u.tp + float(kr.tp))
				var kp := fx(u, "kill_next_def_ignore")
				if not kp.is_empty():
					un.next_pen_turn = int(logic.turn) + 1
					un.next_pen_val = int(kp.def_ignore)
					un.next_pen_used = false
			# 6) 飞蝗暗镖追击（不触发再释放、不自触发）
			var dart := fx(u, "dart_followup")
			if not dart.is_empty() and float(f.direct_dmg) > 0.0 and (is_atk or int(skill.get("scope", 0)) == 1) and is_dmg and int(un.dart_used) < int(dart.per_turn) and u.is_alive():
				var alive_es: Array = logic.enemies.filter(func(e): return e.is_alive())
				if not alive_es.is_empty():
					un.dart_used = int(un.dart_used) + 1
					var pick_e = alive_es[int(logic._int(0, alive_es.size() - 1, "breaker_dart"))]
					var dmg := maxf(1.0, floorf(float(f.direct_dmg) * float(dart.pct) / 100.0))
					logs.append_array(_derived_fixed(logic, u, pick_e, dmg, "飞蝗暗镖"))
			# 7) 轰雷筒溅射随机 1 名其他敌人（不触发再释放）
			var th := fx(u, "odd_thunder")
			if not th.is_empty() and bool(f.thunder) and float(f.direct_dmg) > 0.0 and u.is_alive():
				var others: Array = logic.enemies.filter(func(e): return e.is_alive() and not (f.direct_targets as Array).any(func(dt): return is_same(dt, e)))
				if not others.is_empty():
					var pick_o = others[int(logic._int(0, others.size() - 1, "breaker_thunder"))]
					var sdmg := maxf(1.0, floorf(float(f.direct_dmg) * float(th.splash_pct) / 100.0))
					logs.append_array(_derived_fixed(logic, u, pick_o, sdmg, "轰雷溅射"))
			# 8) 连珠弩（P1-2）：队友施放单体攻击技后（含掩护后未命中/闪避，排除普攻与道具），对实际承接者补射冷箭（不占黑印 5 招、不触发再释放）
			if not is_atk and is_dmg and int(skill.get("scope", 0)) == 1:
				var bolt_tgts: Array = f.direct_targets if not (f.direct_targets as Array).is_empty() else (f.resolved_targets if not (f.resolved_targets as Array).is_empty() else f.cast_targets)
				if not bolt_tgts.is_empty():
					var tgt = bolt_tgts[0]
					if is_instance_valid(tgt) and tgt is XEnemy and tgt.is_alive():
						for h in logic.actors:
							if is_same(h, u) or not h.is_alive() or not logic.can_move(h):
								continue
							var bolt := fx(h, "ally_bolt")
							if bolt.is_empty():
								continue
							var hun := _unit(logic, h)
							if int(hun.bolt_used) >= int(bolt.per_turn):
								continue
							if not tgt.is_alive():
								break
							hun.bolt_used = int(hun.bolt_used) + 1
							logs.append_array(_derived_attack_scaled(logic, h, tgt, float(bolt.pct) / 100.0, "连珠冷箭"))
	elif u is XEnemy and started and not skipped:
		# 9) 镇海杵：敌方群体攻击对我方 ≥2 人造成实际掉血 → 全队护盾
		if (f.enemy_hit_actors as Array).size() >= 2:
			logs.append_array(on_party_mechanic_loss(logic))
		# 10) 铁壁护腕：受敌直接攻击且生命高于 50% 时自动反击并回血（不触发再释放、不受沉默限制）
		if u.is_alive():
			for t in f.enemy_direct_actors:
				if not u.is_alive():
					break
				if not is_instance_valid(t) or not (t is XActor) or not t.is_alive():
					continue
				var hc := fx(t, "hp_counter")
				if hc.is_empty():
					continue
				if float(t.hp) <= float(t.mhp) * float(hc.min_hp_pct) / 100.0:
					continue
				var tun := _unit(logic, t)
				if int(tun.counter_used) >= int(hc.per_turn):
					continue
				tun.counter_used = int(tun.counter_used) + 1
				logs.append_array(_derived_attack_scaled(logic, t, u, float(hc.pct) / 100.0, "铁壁反击"))
				var heal := XTianqiCombat.heal_amount(t, floorf(float(t.mhp) * float(hc.heal_pct) / 100.0), "self_cast", logic.state)
				if heal > 0.0 and t.is_alive():
					t.hp = minf(float(t.mhp), t.hp + heal)
					t.refresh_resources()
	return logs


static func finish(logic) -> void:
	if logic != null and logic.has_meta(META):
		logic.remove_meta(META)


## 派生固定伤害（飞蝗暗镖、轰雷溅射）：走 horseman_strike（过护盾、段底、保命与弹窗），带 deriving 守卫，不触发再释放与自触发
static func _derived_fixed(logic, u, t, amount: float, label := "") -> Array:
	if amount <= 0.0 or t == null or not t.is_alive():
		return []
	deriving += 1
	var sk := {"id": 0, "name": label, "animationId": 0, "damage": {"type": 1, "elementId": 0}}
	var r: Dictionary = logic.horseman_strike(u, t, sk, amount, false)
	deriving = maxi(0, deriving - 1)
	r["breaker_derived"] = true
	r["breaker_label"] = label
	var out := [r]
	if t.is_dead() and not bool(r.get("died", false)):
		out.append({"type": "collapse", "target": t, "views": logic.views([t])})
	return out


## 精确按比例 scale 结算派生普攻（连珠弩 70%／铁壁护腕 80%）：复用 XDamage.calculate 乘区，走 horseman_strike，不占黑印 5 招、不触发再释放
static func _derived_attack_scaled(logic, u: XActor, t, scale: float, label := "") -> Array:
	if u == null or t == null or not u.is_alive() or not t.is_alive():
		return []
	var atk := u.attack_skill()
	deriving += 1
	var prev_direct = logic._hit_direct
	logic._hit_direct = false
	var cri: bool = false if no_crit(logic, u) else (logic._float("breaker_derived_cri") < logic.item_cri(u, atk, t))
	var off := XTianqiSkills.next_mute(logic, u)  # T952 返修 1
	var calc := XDamage.calculate(atk, u, t, {"tianqi_logic": logic, "critical": cri, "variance": false})
	XTianqiSkills.next_unmute(u, off)
	var raw := maxf(1.0, floorf(float(calc.get("value", 0.0)) * scale))
	var hit: Dictionary = logic.horseman_strike(u, t, atk, raw, cri)
	logic._hit_direct = prev_direct
	deriving = maxi(0, deriving - 1)
	hit["breaker_derived"] = true
	hit["breaker_label"] = label
	var out := [{"type": "action", "user": u, "skill": atk, "breaker_derived": true, "views": logic.views()}, hit]
	if t.is_dead() and not bool(hit.get("died", false)):
		out.append({"type": "collapse", "target": t, "views": logic.views([t])})
	return out


## 这一段是不是 u 主动出手的那一招；是返回行动帧，不是返回空
static func _main_frame(logic, u, skill: Dictionary) -> Dictionary:
	if not logic.has_meta(META) or deriving > 0:
		return {}
	var frames: Array = _store(logic).frames
	if frames.is_empty():
		return {}
	var f: Dictionary = frames[-1]
	if not bool(f.main) or not is_same(f.u, u) or not f.skill is Dictionary or XTianqiQiyinEffects.in_derived(logic) or XTianqiWeaponRework.deriving:
		return {}
	if XBattleLogic.is_item(f.skill) != XBattleLogic.is_item(skill):
		return {}
	return f if int(f.skill.get("id", -1)) == int(skill.get("id", 0)) else {}


## XBattleLogic.apply 开头：这一次结算是不是主动那一招直接打在目标上的。溅射、扩散、再释放、反击、派生都不是；
## 指虎的「普攻视为凡技」和斩风的攒段、增伤等都认它。null＝不归这里管（西游档、开关关着）
static func hit_direct(logic, u, skill: Dictionary, t):
	if not on(logic.state):
		return null
	return deriving == 0 and logic._hit_direct == null and is_same(t, logic._direct_target) and not XLiuying.sub and XTianqiSkills.counter_depth == 0 \
		and not XTianqiWeakAffix.in_derived(logic) and not _main_frame(logic, u, skill).is_empty()


## 这一下是不是 a 主动出手：结算里看直接命中；不在结算里、也没人在行动＝估伤预演，按他下一招算
static func own_strike(a, item: Dictionary) -> bool:
	if deriving > 0:
		return false
	var logic = XAlienBattle.active_logic()
	if logic == null:
		return true
	if logic._hit_direct != null:
		return logic._hit_direct
	return not logic.has_meta(META) or _store(logic).frames.is_empty() or not _main_frame(logic, a, item).is_empty()


## 这一下普攻视为凡技（赤铜指虎、清净杖；只认主动出手）
static func attack_as_skill(a, item: Dictionary) -> bool:
	return has(a, "attack_as_skill") and own_strike(a, item)


## 这招算不算「技能」：普攻不算，attack_as_skill 的算
static func is_skill(a, item: Dictionary) -> bool:
	return not a.is_attack(item) or attack_as_skill(a, item)


## 「普攻视为凡技」的三件（T939）：指虎、清净杖只认主动出手，无字印是所有普攻。装备的技能增伤、词条技能伤害、号角、七印技能伤都问这一处
static func attack_as_fanji(a, item: Dictionary) -> bool:
	return a is XActor and a.is_attack(item) and (attack_as_skill(a, item) or XTianqiQiyinEffects.on() and XTianqiQiyinEffects._has(XAlienBattle.active_logic(), a, "normal_attack_as_skill"))


## 吃不吃词条、号角、七印的「技能伤害」（T939 的开关关着时无字印不算进词条和号角，同改前）
static func eats_skill_dmg(a, item: Dictionary) -> bool:
	return not a.is_attack(item) or (attack_as_fanji(a, item) if XTianqiTierDvup.ENABLED else attack_as_skill(a, item))


# ---- 辅助判定 ----

static func _poise_ready(logic, a) -> bool:
	if logic == null or not (a is XActor):
		return false
	var un := _unit(logic, a)
	if bool(un.acted_skill) or bool(un.acted_attack):
		return false
	return int(logic.turn) <= 1 or bool(un.last_guarded) or not bool(un.last_attacked)


static func _seq_action_effects(skill: Dictionary) -> int:
	var seq = skill.get("yepSeq")
	if seq is Dictionary:
		var cnt := 0
		for phase in ["setup", "whole", "target", "follow", "finish"]:
			for entry in seq.get(phase, []):
				if entry is Array and not entry.is_empty() and str(entry[0]).to_upper() == "ACTION EFFECT":
					cnt += 1
		return maxi(1, cnt)
	if seq is String and seq != "":
		var cnt := 0
		for l in seq.split("\n"):
			if l.to_upper().contains("ACTION EFFECT"):
				cnt += 1
		return maxi(1, cnt)
	return 1


static func _wrap_hits_mult(a: XActor, skill: Dictionary) -> int:
	var tusu := XTusu.segments(skill)
	if tusu > 1:
		return tusu
	if XSukuna.wraps(a, skill):
		var id := int(skill.get("id", 0))
		if not XSukuna.cast.is_empty() and int(XSukuna.cast.get("terminal", 0)) != 0:
			return maxi(1, XSukuna.tq_terminal_hits(int(XSukuna.cast.terminal)).size())
		if id == 10230:
			return 2
	return 1


static func _actual_exec_hits(a: XActor, skill: Dictionary, exec_repeats: int, targets: Array, is_seq: bool) -> int:
	if XToji.own(a) and XToji.is_main(int(skill.get("id", 0))) and XToji.action.has("count"):
		return maxi(1, XToji._count(a, int(skill.get("id", 0))))
	if XCat.casts(a, skill):
		return 2
	var target_hits := 0
	for t in targets:
		if t is XEnemy and t.is_alive():
			target_hits += 1
	var base := maxi(1, exec_repeats)
	if is_seq:
		base *= _seq_action_effects(skill)
	return maxi(1, target_hits) * base * _wrap_hits_mult(a, skill)


static func _planned_hits(a: XActor, skill: Dictionary) -> int:
	if XCat.casts(a, skill):
		return 2
	var rep := maxi(1, int(skill.get("repeats", 1)))
	var scope := int(skill.get("scope", 0))
	var rand_hits := (scope - 2) if scope in [4, 5, 6] else 1
	var per := _seq_action_effects(skill)
	var extra := maxi(0, floori(XTianqiAttackLine.attack_add(a, skill))) if a.is_attack(skill) else 0
	var whole := XTianqiAttackLine.set_hits(a, skill)
	if whole > 1:
		return (1 + extra) * whole * rand_hits * per * _wrap_hits_mult(a, skill)
	return (rep + extra) * rand_hits * per * _wrap_hits_mult(a, skill)


static func _skill_effective_elements(a: XActor, skill: Dictionary) -> Array:
	if skill == null or skill.is_empty() or XBattleLogic.is_item(skill) or not skill.has("damage"):  # 合批 qifeng-1215a 手改：防御等无 damage 键的技能不取元素（XDamage.action_elements 会崩）
		return []
	var es := XDamage.action_elements(skill, a)
	var out := []
	for e in es:
		var ei := int(e)
		if ei > 0 and not out.has(ei):
			out.append(ei)
	return out


static func _skill_main_element(a: XActor, skill: Dictionary) -> int:
	var es := _skill_effective_elements(a, skill)
	return int(es[0]) if not es.is_empty() else 0


static func _resolved_skill_elem(logic, u: XActor, skill: Dictionary, f: Dictionary) -> int:
	if bool(f.get("has_settled_elem", false)):
		return int(f.get("settled_elem", 0))
	var es := _skill_effective_elements(u, skill)
	if es.is_empty():
		return 0
	var tgts: Array = f.get("resolved_targets", [])
	if tgts.is_empty():
		tgts = f.get("cast_targets", [])
	if es.size() == 1 and tgts.is_empty():
		return int(es[0])
	var opts := {"tianqi_logic": logic, "battleRound": maxi(1, int(logic.turn))}
	if logic.has_method("vars"):
		opts["vars"] = logic.vars()
	# 与 after_apply 逐段覆盖 settled_elem（取最后一条有效实伤行）严格同口径：逆序取最后一条带有效预估行的承接目标
	for i in range(tgts.size() - 1, -1, -1):
		var t = tgts[i]
		if is_instance_valid(t) and t is XEnemy:
			var prev := XDamage.preview_detail(skill, u, t, opts)
			if bool(prev.get("hasRow", false)):
				return int(prev.get("element", 0))
	return int(es[0])


## XDamage._calculate：万象残页（P1-3）按实际伤害赢家元素判定换系 +15%（进①技能／全伤池），与返耗 100% 共用同一结算元素
static func elem_switch_add(a, b, item: Dictionary, win_elem: int, options := {}) -> float:
	if win_elem <= 0 or not (a is XActor) or not (b is XEnemy) or not on():
		return 0.0
	if not int(item.get("damage", {}).get("type", 0)) in [1, 5]:
		return 0.0
	if XBattleLogic.is_item(item) or a.is_attack(item) or not own_strike(a, item):
		return 0.0
	var esw := fx(a, "elem_switch_bonus")
	if esw.is_empty():
		return 0.0
	var logic = options.get("tianqi_logic", XAlienBattle.active_logic())
	if logic == null or not logic.has_meta(META):
		return 0.0
	var f := _main_frame(logic, a, item)
	var last_elem := 0
	if not f.is_empty():
		last_elem = int(f.get("last_elem_snap", 0))
	elif _store(logic).units.has(a):
		last_elem = int(_store(logic).units[a].get("last_elem", 0))
	if last_elem <= 0 or win_elem == last_elem:
		return 0.0
	return float(esw.dmg_pct) / 100.0


static func _is_silenced(logic, u) -> bool:
	if XTianqiQiyinRule.active(logic) and bool(XTianqiQiyinRule.fight(logic).get("silent", false)) and XTianqiQiyinRule._hits(logic, u):
		return true
	if XTianqiQiyinEffects.silenced(logic, u):
		return true
	return not u.traits_set(XBattler.TRAIT_STYPE_SEAL).is_empty()


static func _lowest_hp_ally(logic):
	var best = null
	var best_r := INF
	for a in logic.actors:
		if a.is_alive() and float(a.mhp) > 0.0:
			var rt := float(a.hp) / float(a.mhp)
			if rt < best_r:
				best_r = rt
				best = a
	return best


static func _debuff_count(logic, b) -> int:
	if b == null:
		return 0
	var kinds := {}
	for sid in b.state_ids:
		var id := int(sid)
		if id == 1:
			continue
		if XTianqiQiyinRule.debuff_state(id) or id == XTianqiElementEffects.ST_BURN or id == XTianqiElementEffects.ST_PARASITE or id == ST_FROSTBITE:
			kinds["st:%d" % id] = true
	for i in range(b.buffs.size()):
		if int(b.buffs[i]) < 0:
			kinds["bf:%d" % i] = true
	if logic != null and logic.has_meta(META):
		var st := _store(logic)
		if st.marks.has(b):
			kinds["breaker:star"] = true
		for ek in (st.res_down.get(b, {}) as Dictionary).keys():
			kinds["breaker:res:%s" % str(ek)] = true
	if logic != null and XTianqiQiyinEffects.on(logic.state) and int(XTianqiQiyinEffects._unit(logic, b).get("plague", 0)) > 0:
		kinds["qiyin:plague"] = true
	return kinds.size()


# ---- 战斗：属性／受疗／护盾／命中／暴击／无视防／元素／持续伤挂点 ----

## XActor.param_rate：压阵枪／镇海杵最大生命 +10%、铁壁护腕双防 +10%、掠影刃急影敏捷 +3%/层
static func param_rate(a, i: int) -> float:
	if not (a is XActor) or not on():
		return 1.0
	var mult := 1.0
	for f in fx_all(a, "stat_rate"):
		if int(f.param) == i:
			mult *= 1.0 + float(f.value) / 100.0
	if i == 6:
		var sf := fx(a, "shadow_stack")
		if not sf.is_empty():
			var logic = XAlienBattle.active_logic()
			if logic != null and logic.has_meta(META) and _store(logic).units.has(a):
				var stacks := int(_store(logic).units[a].get("shadow_stacks", 0))
				if stacks > 0:
					mult *= 1.0 + float(stacks * int(sf.agi_pct)) / 100.0
	return mult


## XActor._sparam_now(2)：穿云弩受疗 +10%
static func heal_taken_mult(a) -> float:
	if not (a is XActor) or not on():
		return 1.0
	var f := fx(a, "heal_shield_taken")
	return 1.0 + float(f.value) / 100.0 if not f.is_empty() else 1.0


## XBattler.shield_effect_bonus：穿云弩护盾效果 +10%
static func shield_effect_bonus(a) -> float:
	if not (a is XActor) or not on():
		return 0.0
	var f := fx(a, "heal_shield_taken")
	return float(f.value) / 100.0 if not f.is_empty() else 0.0


## XBattleLogic.item_cri_raw／必爆／黑闪／云裳：带禁暴的人不暴击（钝锋、沉铁剑）
static func no_crit(logic, u) -> bool:
	return on(logic.state if logic != null else null) and has(u, "no_crit")


## XBattleLogic.item_hit／item_eva：伤害招打敌人必中（钝锋）
static func sure_hit(logic, u, skill: Dictionary, t) -> bool:
	return u is XActor and t is XEnemy and on(logic.state) and int(skill.get("damage", {}).get("type", 0)) in [1, 2, 5, 6] and has(u, "sure_hit")


## XBattleLogic.item_hit：点星铳星标全队命中 +10%
static func target_hit_add(logic, u, t) -> float:
	if not (u is XActor) or not (t is XEnemy) or logic == null or not on(logic.state) or not logic.has_meta(META):
		return 0.0
	var mk: Dictionary = _store(logic).marks.get(t, {})
	return float(mk.get("hit_pct", 0)) / 100.0 if not mk.is_empty() else 0.0


## XDamage._calculate：点星铳星标全队暴伤 +15%（进④爆伤池）
static func target_crit_dmg_add(a, b, options := {}) -> float:
	if not (a is XActor) or not (b is XEnemy) or not on():
		return 0.0
	var logic = options.get("tianqi_logic", XAlienBattle.active_logic())
	if logic == null or not logic.has_meta(META):
		return 0.0
	var mk: Dictionary = _store(logic).marks.get(b, {})
	return float(mk.get("crit_dmg_pct", 0)) / 100.0 if not mk.is_empty() else 0.0


## XDamage._calculate：燃霜火／冰双系取优判定（不改主技能原属性，尊重 frame.noElement，仅允许属性的直击追加火2、冰3候选）
static func extra_elements(a, b, item: Dictionary, es: Array, no_element := false) -> Array:
	if no_element or not (a is XActor) or not (b is XEnemy) or not on() or not own_strike(a, item) or not int(item.get("damage", {}).get("type", 0)) in [1, 5]:
		return es
	if not has(a, "fire_ice_dual"):
		return es
	var out := es.duplicate()
	for eid in [ELEM_FIRE, ELEM_ICE]:
		if not out.has(eid):
			out.append(eid)
	return out


## XDamage._calculate：余烬枝元素异常减抗 −10%（不穿免疫／吸收）
static func apply_elem_res_down(b, elem: int, resistance: float, options := {}) -> float:
	if not (b is XEnemy) or elem <= 0 or resistance <= 0.0 or not on():
		return resistance
	var logic = options.get("tianqi_logic", XAlienBattle.active_logic())
	if logic == null or not logic.has_meta(META):
		return resistance
	var emap: Dictionary = _store(logic).res_down.get(b, {})
	var rec: Dictionary = emap.get(elem, {})
	if rec.is_empty():
		return resistance
	return resistance + float(rec.get("value", 0)) / 100.0


## XDamage._calculate：燃霜命中火或冰弱点系本次伤害 +15%（进①技能／全伤池；非火冰弱点不加）
static func weak_hit_add(a, b, elem: int, tq_kind: String, resistance: float, options := {}, item := {}) -> float:
	if not (a is XActor) or not (b is XEnemy) or not on():
		return 0.0
	if elem != ELEM_FIRE and elem != ELEM_ICE:
		return 0.0
	if not item.is_empty() and not own_strike(a, item):
		return 0.0
	if tq_kind == "immune" or resistance <= 0.0:
		return 0.0
	var f := fx(a, "fire_ice_dual")
	if f.is_empty():
		return 0.0
	if tq_kind == "weak" or (tq_kind == "" and resistance > 1.0):
		return float(f.weak_dmg_pct) / 100.0
	return 0.0


## XTianqiLedger.def_ignore_summary：破城／贯岳／沉铁剑／开膛斧无视防御（计入总上限 40%/45%）
static func def_ignore_rate(a, b, item: Dictionary = {}, options := {}) -> float:
	if not (a is XActor) or not (b is XEnemy) or not on() or not int(item.get("damage", {}).get("type", 0)) in [1, 5]:
		return 0.0
	var logic = options.get("tianqi_logic", XAlienBattle.active_logic())
	var f := _main_frame(logic, a, item) if logic != null else {}
	var total := 0.0
	# 1) 破城：高耗技无视 12%
	var hc := fx(a, "heavy_cost")
	if not hc.is_empty() and own_strike(a, item) and not XBattleLogic.is_item(item) and not a.is_attack(item):
		var ok := bool(f.get("heavy_cost", false))
		if f.is_empty() and logic != null:
			var c: Dictionary = logic.skill_cost(a, item)
			ok = (float(c.mp) > 0.0 and float(a.mp) > 0.0 and float(c.mp) >= float(a.mp) * float(hc.mp_pct) / 100.0) or float(c.tp) >= float(hc.tp_cost)
		if ok:
			total += float(hc.def_ignore) / 100.0
	# 2) 贯岳：单段或蓄势首招无视 12%
	var pp := fx(a, "pierce_peak")
	if not pp.is_empty() and own_strike(a, item) and _pierce_peak_ok(logic, a, item, f):
		total += float(pp.def_ignore) / 100.0
	# 3) 沉铁剑：目标血量低于 40% 额外无视 10%
	var lh := fx(a, "low_hp_def_ignore")
	if not lh.is_empty() and float(b.mhp) > 0.0 and float(b.hp) / float(b.mhp) < float(lh.below_pct) / 100.0:
		total += float(lh.def_ignore) / 100.0
	# 4) 开膛斧：上回合击倒敌人后下回合首次主动攻击无视 15%
	var kp := fx(a, "kill_next_def_ignore")
	if not kp.is_empty() and own_strike(a, item) and not XBattleLogic.is_item(item) and logic != null and logic.has_meta(META):
		var ok_kp := bool(f.get("next_pen", false))
		if f.is_empty() and _store(logic).units.has(a):
			var un: Dictionary = _store(logic).units[a]
			ok_kp = int(un.next_pen_turn) == int(logic.turn) and not bool(un.next_pen_used) and int(un.next_pen_val) > 0
		if ok_kp:
			total += float(kp.def_ignore) / 100.0
	return total


static func _pierce_peak_ok(logic, a: XActor, item: Dictionary, f: Dictionary) -> bool:
	if XBattleLogic.is_item(item):
		return false
	if not f.is_empty():
		return bool(f.poise_armed) or (int(f.planned_hits) <= 1 and int(f.hit_count) == 0)
	return (logic != null and _poise_ready(logic, a)) or _planned_hits(a, item) <= 1


## 余烬枝：施加元素异常或持续伤害时，目标对应系抗性 −10%（2 回合不叠加）
static func on_ailment_applied(logic, src, t, elem: int) -> void:
	if logic == null or not (src is XActor) or not (t is XEnemy) or elem <= 0 or not on(logic.state):
		return
	var f := fx(src, "ailment_res_down")
	if f.is_empty():
		return
	var st := _store(logic)
	if not st.res_down.has(t):
		st.res_down[t] = {}
	st.res_down[t][elem] = {"value": int(f.value), "turns": int(f.turns)}


## 余烬枝：持续伤害 +15%
static func dot_bonus_pct(src) -> float:
	if not (src is XActor) or not on():
		return 0.0
	var f := fx(src, "dot_dmg_bonus")
	return float(f.value) if not f.is_empty() else 0.0


static func dot_mult(src) -> float:
	return 1.0 + dot_bonus_pct(src) / 100.0


## 回合末持续伤害（XTianqiElementEffects.tick_dot 末尾调用）：结算燃霜「冻伤」持续冰伤
static func tick_dot(logic, b, logs: Array) -> void:
	if logic == null or b == null or not b.is_alive() or not on(logic.state) or not logic.has_meta(META):
		return
	if not b.state_ids.has(ST_FROSTBITE):
		return
	var st := _store(logic)
	var d: Dictionary = st.frost_dot.get(b, {})
	if d.is_empty():
		return
	var n := float(d.get("tick", 0.0))
	if n <= 0.0:
		return
	var before: float = b.hp
	var v: float = float(b.absorb_shield(n))
	b.hp = maxf(0.0, b.hp - v)
	b.refresh_resources()
	var lost: float = before - b.hp
	logs.append({"type": "regen", "target": b, "hp": lost, "views": logic.views([b])})
	if b.is_dead():
		logic._die(b)
		logs.append({"type": "collapse", "target": b, "views": logic.views([b])})


## 禁暴换来的伤害（0.25＝+25%），没有为 0
static func crit_bonus(a) -> float:
	var f := fx(a, "crit_to_dmg")
	if f.is_empty():
		return 0.0
	return minf(float(f.max), maxf(0.0, float(a.cri)) * 100.0 / float(f.per_crit) * float(f.value)) / 100.0


## 伤害钩子（XActorDamageHooks.module_parts）：全部进既有五池（①技能池 normalAdd / ③伤害加成池 finalAdd），不开新乘区
static func damage_ops(item: Dictionary, a, b) -> Array:
	if not (a is XActor) or not (b is XEnemy) or not on() or not int(item.get("damage", {}).get("type", 0)) in [1, 5]:
		return []
	var ops := []
	var logic = XAlienBattle.active_logic()
	var f := _main_frame(logic, a, item) if logic != null else {}
	var own := own_strike(a, item)
	# 1) 钝锋／沉铁剑：暴击率转稳定增伤 → ③池
	var add := crit_bonus(a)
	if add > 0.0:
		ops.append({"op": "add", "field": "finalAdd", "value": add})
	# 2) 斩风：本回合满 6 段 → ①技能池
	var combo := fx(a, "turn_hits_skill_dmg")
	if not combo.is_empty() and _boosts(a, item):
		ops.append({"op": "add", "field": "normalAdd", "value": float(combo.value) / 100.0})
	# 2b) T838／T863：多打的那一下按它的比例打（斩风一半；哪一段、多少由出手处标，见 XTianqiAttackLine.plan）
	if logic != null and is_extra_hit(logic, a, item, b) and float(logic._extra_hit.rate) != 1.0:
		ops.append({"op": "mul", "field": "finalMultiplier", "value": float(logic._extra_hit.rate), "src": "breaker.zhanfeng"})
	# 3) 掠影刃：急影层数 → ③池
	var sf := fx(a, "shadow_stack")
	if not sf.is_empty() and logic != null and logic.has_meta(META) and _store(logic).units.has(a):
		var stacks := int(_store(logic).units[a].get("shadow_stacks", 0))
		if stacks > 0:
			ops.append({"op": "add", "field": "finalAdd", "value": float(stacks * int(sf.dmg_pct)) / 100.0})
	# 4) 裂山槌：蓄势首招技能伤 +20% → ①技能池
	var ps := fx(a, "poise_strike")
	if not ps.is_empty() and own and is_skill(a, item):
		var ok_ps := bool(f.get("poise_armed", false)) if not f.is_empty() else _poise_ready(logic, a)
		if ok_ps:
			ops.append({"op": "add", "field": "normalAdd", "value": float(ps.dmg_pct) / 100.0})
	# 5) 破城：高耗技 +15% → ①技能池
	var hc := fx(a, "heavy_cost")
	if not hc.is_empty() and own and not a.is_attack(item):
		var ok_hc := bool(f.get("heavy_cost", false))
		if f.is_empty() and logic != null:
			var c: Dictionary = logic.skill_cost(a, item)
			ok_hc = (float(c.mp) > 0.0 and float(a.mp) > 0.0 and float(c.mp) >= float(a.mp) * float(hc.mp_pct) / 100.0) or float(c.tp) >= float(hc.tp_cost)
		if ok_hc:
			ops.append({"op": "add", "field": "normalAdd", "value": float(hc.dmg_pct) / 100.0})
	# 6) 轰雷筒：奇数回合／顺延首招伤害技 +18% → ①技能池
	var th := fx(a, "odd_thunder")
	if not th.is_empty() and own and is_skill(a, item) and logic != null:
		var ok_th := bool(f.get("thunder", false)) if not f.is_empty() else bool(_unit(logic, a).thunder_ready)
		if ok_th:
			ops.append({"op": "add", "field": "normalAdd", "value": float(th.dmg_pct) / 100.0})
	# 7) 贯岳：单段或蓄势首招 +18% → ③池
	var pp := fx(a, "pierce_peak")
	if not pp.is_empty() and own and _pierce_peak_ok(logic, a, item, f):
		ops.append({"op": "add", "field": "finalAdd", "value": float(pp.dmg_pct) / 100.0})
	# 8) 断息：残血 <35% +20% → ③池
	var ex := fx(a, "execute_dmg")
	if not ex.is_empty() and float(b.mhp) > 0.0 and float(b.hp) / float(b.mhp) < float(ex.below_pct) / 100.0:
		ops.append({"op": "add", "field": "finalAdd", "value": float(ex.value) / 100.0})
	# 9) 开膛斧（P1-6）：目标每损 15% 生命 +4%，封顶 +20% → ③池（整数比例／误差安全比较，消除 55% 浮点精度少算一档）
	var mh := fx(a, "missing_hp_dmg")
	if not mh.is_empty() and float(b.mhp) > 0.0:
		var steps := _missing_hp_steps(float(b.hp), float(b.mhp), maxi(1, int(mh.step_pct)))
		if steps > 0:
			ops.append({"op": "add", "field": "finalAdd", "value": minf(float(mh.max), float(steps) * float(mh.value)) / 100.0})
	# 10) 万象残页（P1-3）：改在 XDamage._calculate 决出实际伤害赢家后经 elem_switch_add 进①池，与返耗共用同一赢家元素
	# 11) 千针匣：目标每有 1 种减益／持续伤 +5%，封顶 +20% → ③池
	var dc := fx(a, "debuff_count_dmg")
	if not dc.is_empty():
		var cnt := _debuff_count(logic, b)
		if cnt > 0:
			ops.append({"op": "add", "field": "finalAdd", "value": minf(float(dc.max), float(cnt) * float(dc.per_debuff)) / 100.0})
	# 12) 压阵枪：持盾 +12% → ③池
	var shd := fx(a, "shielded_dmg")
	if not shd.is_empty() and float(a.shield) > 0.0:
		ops.append({"op": "add", "field": "finalAdd", "value": float(shd.value) / 100.0})
	return ops


## 攒满了、没用掉，这一段又是主动的技能（不在行动里＝估伤预演，按下一招算）
static func _boosts(a, item: Dictionary) -> bool:
	var logic = XAlienBattle.active_logic()
	if logic == null or not logic.has_meta(META):
		return false
	var un := _unit(logic, a)
	if not bool(un.armed) or bool(un.spent) or not is_skill(a, item):
		return false
	return own_strike(a, item)


static func _missing_hp_steps(hp: float, mhp: float, step_pct: int) -> int:
	if mhp <= 0.0 or step_pct <= 0:
		return 0
	var clamped_hp := clampf(hp, 0.0, mhp)
	var steps := 0
	var mhp_i := roundi(mhp)
	var hp_i := clampi(roundi(clamped_hp), 0, mhp_i)
	if mhp_i > 0 and mhp <= 1e15 and float(mhp_i) == mhp and float(hp_i) == clamped_hp:
		var lost_i := mhp_i - hp_i
		var k := 1
		while step_pct * k <= 100 and lost_i * 100 >= step_pct * k * mhp_i:
			steps = k
			k += 1
		return steps
	var lost_f := clampf(mhp - clamped_hp, 0.0, mhp)
	var kf := 1
	while step_pct * kf <= 100 and lost_f * 100.0 >= float(step_pct * kf) * mhp:
		steps = kf
		kf += 1
	return steps


## XBattleLogic.apply 收尾：一段打完
static func after_apply(logic, u, skill: Dictionary, t, r: Dictionary) -> void:
	if not on(logic.state) or deriving > 0 or XTianqiLedger.is_recast(logic):
		return
	var is_dmg := int(skill.get("damage", {}).get("type", 0)) in [1, 5]
	if not is_dmg:
		return
	# 连珠弩（P1-2）／万象残页（P1-3）：未命中／被闪避前按实际结算顺序记录非普攻伤害技的实际承接者（掩护生效时为掩护者，仅跳过连续重复，优先于原指令目标 cast_targets）
	if u is XActor and t is XEnemy and logic._hit_direct != false and not XBattleLogic.is_item(skill) and not u.is_attack(skill):
		var cf := _main_frame(logic, u, skill)
		if not cf.is_empty():
			var rtgts: Array = cf.resolved_targets
			if rtgts.is_empty() or not is_same(rtgts[-1], t):
				rtgts.append(t)
	if bool(r.get("missed", false)) or bool(r.get("evaded", false)):
		return
	# 敌方打我方：记录镇海杵群体实际掉血（hp_loss > 0）与铁壁护腕直接受击
	if u is XEnemy and t is XActor:
		var ef := _main_frame(logic, u, skill)
		if not ef.is_empty():
			var actual_loss := float(r.get("hp_loss", r.get("hp", 0.0)))
			if actual_loss > 0.0 and not (ef.enemy_hit_actors as Array).any(func(x): return is_same(x, t)):
				(ef.enemy_hit_actors as Array).append(t)
			if logic._hit_direct != false and not (ef.enemy_direct_actors as Array).any(func(x): return is_same(x, t)):
				(ef.enemy_direct_actors as Array).append(t)
		return
	if not (u is XActor) or not (t is XEnemy) or logic._hit_direct == false:
		return
	var f := _main_frame(logic, u, skill)
	if f.is_empty():
		return
	f.hit_count = int(f.hit_count) + 1
	var hp_dealt := maxf(0.0, float(r.get("hp", 0.0)))
	var hp_loss := maxf(0.0, float(r.get("hp_loss", hp_dealt)))
	f.direct_dmg = float(f.direct_dmg) + hp_dealt
	if not (f.direct_targets as Array).any(func(x): return is_same(x, t)):
		(f.direct_targets as Array).append(t)
	# 万象残页（P1-3）：记录主动非普攻技能的实际伤害结算元素（含属性转换与无属性）
	if not u.is_attack(skill) and not XBattleLogic.is_item(skill):
		var best_row: Dictionary = r.get("best_row", {})
		if not best_row.is_empty():
			f.settled_elem = int(best_row.get("element", 0))
			f.has_settled_elem = true
	if (t.is_dead() or (t.immortal and t.hp <= 0.0)) and not (f.pending_kills as Array).any(func(x): return is_same(x, t)):
		(f.pending_kills as Array).append(t)
	# 1) 斩风：攒段与消费标记
	var combo := fx(u, "turn_hits_skill_dmg")
	if not combo.is_empty():
		var un := _unit(logic, u)
		if bool(un.armed):
			if is_skill(u, skill):
				f.boosted = true
		else:
			un.hits = int(un.hits) + 1
			un.armed = int(un.hits) >= int(combo.hits)
	# 2) 掠影刃：每次主动命中叠 1 层急影（持续至下回合末）
	var sf := fx(u, "shadow_stack")
	if not sf.is_empty():
		var un := _unit(logic, u)
		var prev_s := int(un.shadow_stacks)
		un.shadow_stacks = mini(int(sf.max), prev_s + 1)
		un.shadow_until = int(logic.turn) + 1
		if int(un.shadow_stacks) != prev_s:
			u.param_mark_dirty()
	# 3) 赤铜指虎：主动普攻回 TP 与 MP（每次出手一次）；T863 热手
	XTianqiAttackLine.note_hit(logic, u, skill, f)
	if not bool(f.restored):
		var rs := fx(u, "attack_restore")
		if not rs.is_empty() and u.is_attack(skill):
			f.restored = true
			u.tp = minf(u.max_tp(), u.tp + float(rs.tp))
			u.mp = minf(u.mmp, u.mp + floorf(u.mmp * float(rs.mp_pct) / 100.0))
	# 4) 无声录：主动普攻命中回自身 10% MP（每次出手一次）
	if not bool(f.mp_restored):
		var amr := fx(u, "attack_mp_restore")
		if not amr.is_empty() and u.is_attack(skill):
			f.mp_restored = true
			u.mp = minf(u.mmp, u.mp + floorf(u.mmp * float(amr.mp_pct) / 100.0))
	# 5) 点星铳：挂星标（2 回合不叠加）
	var sm := fx(u, "star_mark")
	if not sm.is_empty() and t.is_alive():
		_store(logic).marks[t] = {"turns": int(sm.turns), "hit_pct": int(sm.hit_pct), "crit_dmg_pct": int(sm.crit_dmg_pct)}
	# 6) 清净杖：主动普攻命中 50% 驱散自身或随机 1 名带减益队友 1 个可驱散减益（每次出手一次）
	if not bool(f.cleanse_done) and u.is_attack(skill):
		var cl := fx(u, "attack_cleanse")
		if not cl.is_empty():
			f.cleanse_done = true
			if logic._float("breaker_cleanse") * 100.0 < float(cl.chance):
				_cleanse_one_ally(logic)
	# 7) 千针匣（P1-5）：主动技能命中时随机延长目标 1 个非永久减益 1 回合（战斗级按目标每回合限 1 次）
	var ext := fx(u, "extend_debuff")
	if not ext.is_empty() and not XBattleLogic.is_item(skill) and not u.is_attack(skill) and t.is_alive():
		var st_ext := _store(logic)
		var cur_t := int(logic.turn)
		if int(st_ext.get("extend_turn", 0)) != cur_t:
			st_ext["extend_turn"] = cur_t
			st_ext["extend_targets"] = {}
		var ext_map: Dictionary = st_ext.extend_targets
		var used_t := int(ext_map.get(t, 0))
		if used_t < int(ext.per_target_turn):
			if _extend_one_debuff(t, int(ext.turns)):
				ext_map[t] = used_t + 1
	# 8) 燃霜（P1-4）：35% 概率严格按实际伤害结算赢家为火或冰时附加 2 回合灼烧或冻伤（非火冰胜出不重挑；走元素免疫门禁，零掉血不触发）
	if not bool(f.ranshuang_done) and t.is_alive() and hp_loss > 0.0 and hp_dealt > 0.0:
		var fi := fx(u, "fire_ice_dual")
		if not fi.is_empty():
			var best_fi: Dictionary = r.get("best_row", {})
			var chosen_elem := _pick_fire_or_ice_elem(logic, t, best_fi)
			if chosen_elem > 0:
				f.ranshuang_done = true
				# T891（D510）：灼烧／冻伤是元素特效，几率同样乘这一下的元素通过率
				var res_fi := float(best_fi.resistance) if best_fi.has("resistance") else float(_elem_effective_rate(logic, t, chosen_elem)[0])
				if logic._float("breaker_ranshuang") * 100.0 < float(fi.status_chance) * XTianqiElementEffects.resist_through(res_fi):
					_apply_fire_or_ice(logic, u, t, int(fi.status_turns), hp_loss, chosen_elem)
	# 9) 穿云弩（P2-6）：主动命中附加当前护盾 25% 稳定伤害（按派生来源记账，补齐 animationId，避免 died=true 与独立 collapse 双倒地）
	if not bool(f.shield_bonus_done) and float(u.shield) > 0.0 and t.is_alive():
		var sb := fx(u, "shield_bonus_dmg")
		if not sb.is_empty():
			f.shield_bonus_done = true
			var cap_atk := floorf(maxf(float(u.atk), float(u.mat)) * float(sb.atk_cap_pct) / 100.0)
			var raw_add := minf(floorf(float(u.shield) * float(sb.shield_pct) / 100.0), cap_atk)
			var k_mult := XTianqiCombat.damage_mult(u, t)
			var final_add := floorf(raw_add * k_mult * XTianqiResist.mech_rate(logic, u, t, "breaker:shield_bonus"))  # T889（D511）：按护盾和攻击算的过抗性
			if raw_add > 0.0:
				final_add = maxf(1.0, final_add)
				deriving += 1
				var prev_direct = logic._hit_direct
				logic._hit_direct = false
				XTianqiWeakAffix.push_kind(logic, XTianqiWeakAffix.DERIVED)
				var sh_sk := {"id": 0, "name": "穿云附伤", "animationId": 0, "damage": {"type": 1, "elementId": 0}}
				var sh_r: Dictionary = logic.horseman_strike(u, t, sh_sk, final_add, false)
				XTianqiWeakAffix.pop_kind(logic)
				logic._hit_direct = prev_direct
				deriving = maxi(0, deriving - 1)
				sh_r["breaker_derived"] = true
				sh_r["breaker_label"] = "穿云附伤"
				(f.extra_logs as Array).append(sh_r)
				if t.is_dead() and not bool(sh_r.get("died", false)):
					(f.extra_logs as Array).append({"type": "collapse", "target": t, "views": logic.views([t])})
				var extra_dealt := float(sh_r.get("hp", 0.0))
				if extra_dealt > 0.0:
					r["breaker_shield_dmg"] = extra_dealt
					f.direct_dmg = float(f.direct_dmg) + extra_dealt


static func _cleanse_one_ally(logic) -> bool:
	var cands := []
	for a in logic.actors:
		if not a.is_alive():
			continue
		var bad_states := _cleanseable_states(a)
		var bad_buffs := _cleanseable_buffs(a)
		if not bad_states.is_empty() or not bad_buffs.is_empty():
			cands.append({"a": a, "states": bad_states, "buffs": bad_buffs})
	if cands.is_empty():
		return false
	var pick: Dictionary = cands[int(logic._int(0, cands.size() - 1, "breaker_cleanse_ally"))]
	var who: XActor = pick.a
	if not (pick.states as Array).is_empty():
		var sid: int = pick.states[int(logic._int(0, (pick.states as Array).size() - 1, "breaker_cleanse_st"))]
		who.remove_state(sid)
		return true
	var bi: int = pick.buffs[int(logic._int(0, (pick.buffs as Array).size() - 1, "breaker_cleanse_bf"))]
	who.buffs[bi] = 0
	who.buff_turns[bi] = 0
	who.param_mark_dirty()
	return true


static func _cleanseable_states(a) -> Array:
	var out := []
	for sid in a.state_ids:
		var id := int(sid)
		if id == 1:
			continue
		var rec := XDB.rec("States", id)
		var bt := str(rec.get("meta", {}).get("BuffType", ""))
		if bt == "不可驱散" or rec.get("meta", {}).has("NoDispel") or XTianqiWeakB3A.keeps(a, id):  # T905：替身的转化不洗
			continue
		if XTianqiQiyinRule.debuff_state(id) or id == XTianqiElementEffects.ST_BURN or id == XTianqiElementEffects.ST_PARASITE or id == ST_FROSTBITE:
			out.append(id)
	return out


static func _cleanseable_buffs(a) -> Array:
	var out := []
	for i in range(a.buffs.size()):
		if int(a.buffs[i]) < 0:
			out.append(i)
	return out


static func _extend_one_debuff(t, delta: int) -> bool:
	var cands := []
	for sid in t.state_ids:
		var id := int(sid)
		if id == 1:
			continue
		if not (XTianqiQiyinRule.debuff_state(id) or id == XTianqiElementEffects.ST_BURN or id == XTianqiElementEffects.ST_PARASITE or id == ST_FROSTBITE):
			continue
		var rec := XDB.rec("States", id)
		if not int(rec.get("autoRemovalTiming", 0)) in [1, 2]:
			continue  # 严格排除永久状态（autoRemovalTiming == 0 等无自动倒计时减益）
		if int(t.state_turns.get(id, 0)) > 0:
			cands.append(["state", id])
	for i in range(t.buffs.size()):
		if int(t.buffs[i]) < 0 and int(t.buff_turns[i]) > 0:
			cands.append(["buff", i])
	if cands.is_empty():
		return false
	var pick: Array = cands[0]
	if cands.size() > 1:
		var logic = XAlienBattle.active_logic()
		if logic != null:
			pick = cands[int(logic._int(0, cands.size() - 1, "breaker_extend"))]
	if str(pick[0]) == "state":
		var id := int(pick[1])
		t.state_turns[id] = int(t.state_turns.get(id, 0)) + delta
		return true
	var idx := int(pick[1])
	t.buff_turns[idx] = int(t.buff_turns[idx]) + delta
	return true


## 燃霜（P1-4）：检查目标对火/冰的元素抗性是否非免疫（返回 [rate, is_immune]）
static func _elem_effective_rate(logic, t: XEnemy, elem: int) -> Array:
	if XTianqiElements.deck_on():
		var er: Dictionary = XTianqiElements.element_rate_for(t, elem, false, logic)
		var rate := float(er.get("rate", 1.0))
		var imm := str(er.get("kind", "")) == "immune" or rate <= 0.0
		return [0.0 if imm else rate, imm]
	var r := float(t.element_rate(elem))
	return [r, r <= 0.0]


## 燃霜（P1-4）：严格要求实际伤害结算赢家本身就是火或冰（0＝非火冰胜出或双免疫）；仅 best_row 为空（直调）时按火/冰抗性取优兜底
static func _pick_fire_or_ice_elem(logic, t: XEnemy, best_row: Dictionary) -> int:
	if not best_row.is_empty():
		var win_elem := int(best_row.get("element", 0))
		var win_res := float(best_row.get("resistance", 1.0))
		var win_kind := str(best_row.get("tianqiKind", ""))
		if win_elem == ELEM_FIRE or win_elem == ELEM_ICE:
			return win_elem if (win_res > 0.0 and win_kind != "immune") else 0
		return 0  # 非火/冰赢家（如虚空、雷、无属性等）胜出时，绝不从落选火/冰候选重挑
	# 无 best_row 的直调兜底：按元素抗性取优并拒绝双免疫
	var f_info := _elem_effective_rate(logic, t, ELEM_FIRE)
	var i_info := _elem_effective_rate(logic, t, ELEM_ICE)
	var f_ok := not bool(f_info[1]) and float(f_info[0]) > 0.0
	var i_ok := not bool(i_info[1]) and float(i_info[0]) > 0.0
	if not f_ok and not i_ok:
		return 0
	if f_ok and not i_ok:
		return ELEM_FIRE
	if i_ok and not f_ok:
		return ELEM_ICE
	return ELEM_ICE if float(i_info[0]) > float(f_info[0]) else ELEM_FIRE


static func _apply_fire_or_ice(logic, u: XActor, t: XEnemy, turns: int, base_hp: float, win_elem := 0) -> void:
	if base_hp <= 0.0 or t == null or not t.is_alive():
		return
	var elem := win_elem
	if elem != ELEM_FIRE and elem != ELEM_ICE:
		elem = _pick_fire_or_ice_elem(logic, t, {})
	if elem != ELEM_FIRE and elem != ELEM_ICE:
		return
	# 统一元素免疫门禁：元素伤害免疫 + 体质/种族免疫 + 状态硬免疫
	var er_info := _elem_effective_rate(logic, t, elem)
	if bool(er_info[1]) or float(er_info[0]) <= 0.0:
		return
	if XTianqiElementEffects.on(logic) and XTianqiElementEffects._immune(t, elem):
		return
	var base_tick := maxf(1.0, floorf(base_hp * 0.25))
	var frost_raw := maxf(1.0, floorf(base_tick * dot_mult(u)))
	var cap := maxf(1.0, floorf(float(t.mhp) * 0.05))
	var frost_tick := minf(frost_raw, cap)
	if elem == ELEM_ICE:
		var ice_borrow := int(XTianqiElementEffects._spec(ELEM_ICE).get("borrow", 0)) if XTianqiElementEffects.on(logic) else 0
		if XTianqiElementEffects._hard_blocked(logic, t, ST_FROSTBITE, ice_borrow):
			return
		# 寒冰赢家 → 挂冻伤（10961）
		t.add_state(ST_FROSTBITE)
		if t.state_ids.has(ST_FROSTBITE):
			t.state_turns[ST_FROSTBITE] = maxi(turns, int(t.state_turns.get(ST_FROSTBITE, 0)))
			_store(logic).frost_dot[t] = {"tick": frost_tick, "src": u, "elem": ELEM_ICE}
			on_ailment_applied(logic, u, t, ELEM_ICE)
	else:
		var sid := XTianqiElementEffects.ST_BURN
		var fire_borrow := int(XTianqiElementEffects._spec(ELEM_FIRE).get("borrow", 0)) if XTianqiElementEffects.on(logic) else 0
		if XTianqiElementEffects._hard_blocked(logic, t, sid, fire_borrow):
			return
		# 火焰赢家 → 挂灼烧（10940）
		t.add_state(sid)
		if t.state_ids.has(sid):
			t.state_turns[sid] = maxi(turns, int(t.state_turns.get(sid, 0)))
			var fx_st: Dictionary = XTianqiElementEffects._fx(logic)
			if not fx_st.is_empty():
				var un: Dictionary = XTianqiElementEffects._unit(fx_st, t)
				un.active["burn"] = sid
				un.dot["burn"] = XTianqiElementEffects.dot_record(t, base_tick, u, ELEM_FIRE)
			on_ailment_applied(logic, u, t, ELEM_FIRE)
