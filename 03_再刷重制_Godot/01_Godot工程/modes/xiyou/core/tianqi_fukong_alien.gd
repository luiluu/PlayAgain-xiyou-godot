class_name XTianqiFukongAlien
extends RefCounted
## 【小A·天启篇·T649·未经审查】芙空 K3 异化路（35 级觉醒，副物理）战斗逻辑。
## 依据：私密仓《重制设定/天启篇_新角色_芙空与咩咩子_设定_v2.3.md》3.3、4.3（含 1.4 通用词、5.3 挂点 1／2／7／10）。
## 边界：
## - 只管天启篇：全部入口都经 XTianqiFukong（ENABLED 与 XTianqi.active 守卫）转发进来，西游档走不到；角色本身仍按 XTianqiPlaceholders 隐藏。
## - 觉醒入口未接（Kyo 12-01：进阶条件还没设计）：不做 35 级自动觉醒，路线只经 XTianqiFukong.set_fukong_route 设（存档字段 flags.tianqi.fukong.route＝"alien"）。
## - 号段（12-01 与 T648／T650 约定）：状态 11530～11539（实际用 11530～11535）、内部隐藏技能 11570～11579（实际用 11570～11573）。
## - 战斗对象引用严格用弱引用 _logic_ref＋_cur_logic()，所有战斗内临时字典按 instance id 建键，不持有战斗对象强引用。
## - T662 数值与 MP 消耗已按 T628 档上限与 D209 第 11 名收口定值（见 NUMBERS_T662）；暴击溢出转化走 item_cri_raw 同一套。
## - 开关：ENABLED＝false（或 XTianqiFukong.ENABLED＝false）时异化路逻辑停用，只剩 K1 骨架。

static var ENABLED := true

# ---- 状态号（11530～11539） ----
const ST_EROSION_1 := 11530      # 侵蚀·一
const ST_EROSION_2 := 11531      # 侵蚀·二
const ST_EROSION_3 := 11532      # 侵蚀·三
const ST_EROSION_4 := 11533      # 侵蚀·四
const ST_EROSION_5 := 11534      # 侵蚀·五
const ST_PULSE := 11535          # 脉动（行动速度 +30%，持续 3 回合：进入那回合算第 1 回合）
const STATE_IDS := [ST_EROSION_1, ST_EROSION_2, ST_EROSION_3, ST_EROSION_4, ST_EROSION_5, ST_PULSE]
const CN_NUM := ["", "一", "二", "三", "四", "五"]

# ---- 内部隐藏技能号（11570～11579，不入技能栏） ----
const SK_SPIN_SLASH := 11570     # 翼刃回旋斩（血色逆喷射对带侵蚀目标追加，物理，攻击×2，不连锁）
const SK_EROSION_TICK := 11571   # 侵蚀·掉血（敌方行动前每层受芙空攻击力 30% 物理伤害，必中）
const SK_EROSION_DETONATE := 11572  # 侵蚀·引爆（横扫引爆每个目标最多 2 层，每层 30% 物理伤害，必中）
const SK_FINALE_EXPLODE := 11573 # 彗星终焉·爆炸（奥义按全场侵蚀每 2 层追加 1 次，物理全体，攻击×1，最多 5 次）
const HIDDEN_SKILLS := [SK_SPIN_SLASH, SK_EROSION_TICK, SK_EROSION_DETONATE, SK_FINALE_EXPLODE]

# ---- 异化路 6 主动 7 被动（K1 定的号位） ----
const THRUSTS := XTianqiFukong.FK_ALIEN_THRUSTS          # 11518 翼刃连刺（替代普攻）
const BLOOD_JET := XTianqiFukong.FK_ALIEN_BLOOD_JET      # 11519 血色逆喷射
const PULSE_SWEEP := XTianqiFukong.FK_ALIEN_PULSE_SWEEP  # 11520 脉动爆发·横扫
const SYMBIOSIS := XTianqiFukong.FK_ALIEN_SYMBIOSIS      # 11521 共生吸气
const PHANTOM := XTianqiFukong.FK_ALIEN_PHANTOM          # 11522 残影乱舞·绝
const FINALE := XTianqiFukong.FK_ALIEN_FINALE            # 11523 奥义·彗星终焉
const P_PULSE := XTianqiFukong.FK_ALIEN_PULSE            # 11524 脉动
const P_SPREAD := XTianqiFukong.FK_ALIEN_SPREAD          # 11525 侵蚀蔓延
const P_BLOODFEED := XTianqiFukong.FK_ALIEN_BLOODFEED    # 11526 以战养血
const P_ENGINE := XTianqiFukong.FK_ALIEN_ENGINE          # 11527 超高速引擎
const P_CONVERT := XTianqiFukong.FK_ALIEN_CONVERT        # 11528 异常转化
const P_CRIT_OVER := XTianqiFukong.FK_ALIEN_CRIT_OVER    # 11529 暴击溢出转化
const P_PHOENIX := XTianqiFukong.FK_ALIEN_PHOENIX        # 11530 异化不死鸟

const ACTIVES := [THRUSTS, BLOOD_JET, PULSE_SWEEP, SYMBIOSIS, PHANTOM, FINALE]
const MULTI_HIT_SKILLS := [THRUSTS, PULSE_SWEEP, PHANTOM]

# ---- 数值（T662 实测定值，全整数／整数百分比，守 T628 档上限与单段≤11） ----
const COEF_THRUSTS := 0.8           # 翼刃连刺：3 段（脉动中 5 段）每段攻击力 80%（满条件 5×0.8×2.5＝10 ≤ 11）
const THRUSTS_HITS := 3
const THRUSTS_PULSE_EXTRA := 2      # 脉动中连刺 5 段（+2）
const THRUSTS_EROSION := 2          # 合计挂 2 层（已含命中自带 1 层）
const COEF_BLOOD_JET := 2.0         # 血色逆喷射：2 段每段攻击×2（合计 4，单段含档 5.0 ≤ 11）
const BLOOD_JET_HITS := 2
const BLOOD_JET_HP_COST := 0.10     # 代价：当前生命 10%（至少留 1 点）
const COEF_SPIN_SLASH := 2.0        # 翼刃回旋斩：攻击×2（与主段合计含档 15.0 ≤ 20 爆发上限）
const COEF_SWEEP := 1.0             # 脉动爆发·横扫：3 段每段攻击×1（含档 7.5 ≤ 10.0 全体爆发上限）
const SWEEP_HITS := 3
const SWEEP_DETONATE_CAP := 2       # 引爆每个目标最多 2 层
const SWEEP_EXTRA_MIN := 2          # 合计引爆 2 层以上且本回合没再动过，再动 1 次
const SYMBIOSIS_MIN_EROSION := 3    # 条件：全场侵蚀合计 ≥ 3 层
const SYMBIOSIS_MAX_LAYERS := 10    # 最多算 10 层
const SYMBIOSIS_SHIELD_PER := 0.03  # 每层给最大生命 3% 护盾
const SYMBIOSIS_CDMG_PER := 0.05    # 每层暴击伤害 +5%（随脉动结束）
const PULSE_TURNS := 3              # 脉动持续 3 回合（进入那回合算第 1 回合）
const PULSE_AGI_RATE := 1.30        # 脉动：速度 +30%
const PULSE_IGNORE_DEF := 0.15      # 脉动中多段招每段无视 15% 防御
const IGNORE_DEF_CAP := 0.50        # 1.4：全稿无视防御合计上限
const COEF_PHANTOM := 1.4           # 残影乱舞·绝：随机 8 段每段攻击力 140%（合计 11.2，含档 28.0 ≤ 30，单段 3.5 ≤ 11）
const PHANTOM_HITS := 8
const PHANTOM_DRAIN := 0.15         # 造成伤害的 15% 回复生命
const PHANTOM_KILL_CD_CUT := 2      # 击败敌人时冷却 −2 回合（每次施放 1 次）
const COEF_FINALE := 2.0            # 奥义·彗星终焉主目标：3 段每段攻击×2（本体 15.0＋满 5 爆 12.5＝27.5 ∈ 24～30，单段 5.0 ≤ 11）
const SUB_COEF_FINALE := 0.4        # 奥义·彗星终焉副目标：3 段每段攻击力 40%（本体 3.0＋满 5 爆 12.5＝15.5 ≤ 16）
const FINALE_HITS := 3
const COEF_FINALE_EXPLODE := 1.0    # 彗星终焉·爆炸：每次攻击×1（最多 5 次含档 12.5；主 27.5、副 15.5）
const FINALE_LAYERS_PER_BLAST := 2  # 每 2 层追加 1 次爆炸
const FINALE_MAX_BLASTS := 5        # 最多 5 次
const EROSION_MAX := 5              # 侵蚀上限 5 层
const EROSION_TURNS := 3            # 持续 3 回合
const EROSION_COEF := 0.30          # 每层受芙空攻击力 30% 物理伤害（引爆同此口径）
const EROSION_DMG_PER := 0.03       # 每层受芙空伤害 +3%
const EROSION_CRI_PER := 0.06       # 每层芙空对它暴击率 +6%
const BLOODFEED_HP_COST := 0.03     # 每次行动后失去最大生命 3%（至少留 1 点）
const BLOODFEED_DRAIN := 0.15       # 场上有带侵蚀的敌人时，造成伤害的 15% 回复生命
const CONVERT_CDMG_PER := 0.10      # 异常转化：每次免除暴击伤害 +10%
const CONVERT_MAX_STACKS := 3       # 最多 +30%（3 次）
const CRIT_OVER_RATIO := 2.0        # 暴击率超 100% 每 1% → 暴伤 +2%
const CRIT_OVER_CAP := 0.30         # 最多 +30%
const PHOENIX_HEAL_PER := 0.03      # 异化不死鸟：每层侵蚀回复最大生命 3%
const PHOENIX_HEAL_CAP := 0.30      # 最多 30%

## T662 异化路定值清单（已收口）
const NUMBERS_T662 := {
	"status": "T662已定值",
	"source": "T662（设定 v2.3 3.3＋T628 档上限＋D209 第 11 名）",
	"thrusts": {"skill_id": THRUSTS, "coef": COEF_THRUSTS, "hits": [THRUSTS_HITS, THRUSTS_HITS + THRUSTS_PULSE_EXTRA], "mp_pct": 0},
	"blood_jet": {"skill_id": BLOOD_JET, "coef": COEF_BLOOD_JET, "hits": BLOOD_JET_HITS, "mp_pct": 10},
	"spin_slash": {"skill_id": SK_SPIN_SLASH, "coef": COEF_SPIN_SLASH, "hits": 1},
	"pulse_sweep": {"skill_id": PULSE_SWEEP, "coef": COEF_SWEEP, "hits": SWEEP_HITS, "mp_pct": 10},
	"symbiosis": {"skill_id": SYMBIOSIS, "mp_pct": 20},
	"phantom": {"skill_id": PHANTOM, "coef": COEF_PHANTOM, "hits": PHANTOM_HITS, "mp_pct": 20},
	"finale": {"skill_id": FINALE, "coef": COEF_FINALE, "sub_coef": SUB_COEF_FINALE, "hits": FINALE_HITS, "mp_pct": 20},
	"finale_explode": {"skill_id": SK_FINALE_EXPLODE, "coef": COEF_FINALE_EXPLODE, "max_blasts": FINALE_MAX_BLASTS},
	"erosion": {"tick_id": SK_EROSION_TICK, "detonate_id": SK_EROSION_DETONATE, "coef_per_layer": EROSION_COEF},
}

# ---- 战斗内临时数据（开战清、战末清；弱引用存 logic、按 iid 存状态，不强引用战斗对象；不写存档） ----
static var _logic_ref: WeakRef = null
## 芙空 iid → {pulse_until, pulse_cdmg, convert_turn, convert_stacks, phoenix_used, engine_extra_turn, pending_heal, ctx}
static var _t := {}
## 敌人 iid → {n, until, owner_iid}
static var _erosion := {}
## 派生结算参数：{coef, kind}
static var _derived := {}
static var _depth := 0
static var _busy := false
static var _pending_logs := []


static func _cur_logic():
	return _logic_ref.get_ref() if _logic_ref != null else null


static func _on(s = null) -> bool:
	return ENABLED and XTianqiFukong._on(s)


static func is_alien(a) -> bool:
	return ENABLED and XTianqiFukong.own_fukong(a) and XTianqiFukong.form_of(a) == "fukong_alien"


static func _knows(a, sid: int) -> bool:
	return XTianqiFukong.knows(a, sid)


static func _d(a) -> Dictionary:
	var k: int = a.get_instance_id()
	if not _t.has(k):
		_t[k] = {
			"pulse_until": -1,
			"pulse_cdmg": 0.0,
			"convert_turn": -1,
			"convert_stacks": 0,
			"phoenix_used": false,
			"engine_extra_turn": -1,
			"pending_heal": 0.0,
			"ctx": {},
		}
	return _t[k]


static func _text(t: String) -> Dictionary:
	return XTianqiFukong._text(t)


static func _refresh(a) -> void:
	if a != null:
		a.param_mark_dirty()
		a.param_refresh()


# ---- 状态与计数查询 ----

static func is_pulse(a) -> bool:
	return is_alien(a) and a.is_alive() and a.state_ids.has(ST_PULSE)


static func pulse_cdmg(a) -> float:
	if not is_pulse(a):
		return 0.0
	return float(_d(a).pulse_cdmg)


static func convert_stacks(a) -> int:
	return int(_d(a).convert_stacks) if is_alien(a) else 0


static func phoenix_used(a) -> bool:
	return bool(_d(a).phoenix_used) if is_alien(a) else false


static func erosion(b) -> int:
	if b == null:
		return 0
	var row = _erosion.get(b.get_instance_id())
	return int(row.n) if row is Dictionary else 0


static func total_erosion(logic) -> int:
	if logic == null:
		return 0
	var n := 0
	for e in logic.enemies:
		if e != null and e.is_alive():
			n += erosion(e)
	return n


static func has_any_erosion(logic) -> bool:
	return total_erosion(logic) > 0


static func add_erosion(logic, b, delta: int, owner = null) -> void:
	if delta <= 0 or logic == null or b == null or not b.is_alive() or b.is_actor():
		return
	var k: int = b.get_instance_id()
	var prev = _erosion.get(k, {})
	var cur := int(prev.get("n", 0)) if prev is Dictionary else 0
	var oid: int = int(owner.get_instance_id()) if owner != null else (int(prev.get("owner_iid", 0)) if prev is Dictionary else 0)
	_erosion[k] = {"n": mini(EROSION_MAX, cur + delta), "until": int(logic.turn) + EROSION_TURNS, "owner_iid": oid}
	_sync_erosion_state(logic, b)


static func set_erosion(logic, b, value: int, owner = null) -> void:
	if logic == null or b == null:
		return
	var k: int = b.get_instance_id()
	if value <= 0:
		_erosion.erase(k)
	else:
		var prev = _erosion.get(k, {})
		var oid: int = int(owner.get_instance_id()) if owner != null else (int(prev.get("owner_iid", 0)) if prev is Dictionary else 0)
		var until := int(prev.get("until", int(logic.turn) + EROSION_TURNS)) if prev is Dictionary else int(logic.turn) + EROSION_TURNS
		_erosion[k] = {"n": mini(EROSION_MAX, value), "until": until, "owner_iid": oid}
	_sync_erosion_state(logic, b)


static func clear_all_erosion(logic) -> int:
	if logic == null:
		_erosion.clear()
		return 0
	var total := 0
	for e in logic.enemies:
		if e == null:
			continue
		if e.is_alive():
			total += erosion(e)
		var k: int = e.get_instance_id()
		if _erosion.has(k):
			_erosion.erase(k)
		_sync_erosion_state(logic, e)
	_erosion.clear()
	return total


static func _sync_erosion_state(logic, b) -> void:
	if logic == null or b == null:
		return
	var n := erosion(b) if b.is_alive() else 0
	var want := (ST_EROSION_1 + n - 1) if n > 0 else 0
	for sid in range(ST_EROSION_1, ST_EROSION_1 + EROSION_MAX):
		if sid != want and b.state_ids.has(sid):
			logic._state_remove(b, sid)
	if want > 0 and not b.state_ids.has(want):
		logic._state_add(b, want)


static func _end_pulse(logic, a) -> void:
	if a == null:
		return
	var d := _d(a)
	d.pulse_until = -1
	d.pulse_cdmg = 0.0
	if logic != null and a.state_ids.has(ST_PULSE):
		logic._state_remove(a, ST_PULSE)
	_refresh(a)


static func _find_actor_by_iid(logic, iid: int):
	if logic == null or iid == 0:
		return null
	for a in logic.actors:
		if a != null and a.get_instance_id() == iid:
			return a
	return null


static func _find_enemy_by_iid(logic, iid: int):
	if logic == null or iid == 0:
		return null
	for e in logic.enemies:
		if e != null and e.get_instance_id() == iid:
			return e
	return null


static func _find_alien_owner(logic, preferred_iid := 0):
	if logic == null:
		return null
	var pref = _find_actor_by_iid(logic, preferred_iid)
	if pref != null and is_alien(pref) and pref.is_alive():
		return pref
	for a in logic.actors:
		if is_alien(a) and a.is_alive():
			return a
	return null


# ---- 数据库视图（XTianqiFukong.has_skill／skill_rec／has_state／state_rec 转发） ----

static func hidden_specs() -> Dictionary:
	if not ENABLED:
		return {}
	return {
		SK_SPIN_SLASH: ["翼刃回旋斩", true, 1, 1, 1, XTianqiFukong.ELEM_NONE, 0, 64, 120, ["目标：敌方单体", "伤害：物理，攻击×2"]],
		SK_EROSION_TICK: ["侵蚀", true, 1, 0, 1, XTianqiFukong.ELEM_NONE, 0, 706, 0, ["目标：敌方单体", "伤害：物理，每层侵蚀芙空物攻 ×30%"]],
		SK_EROSION_DETONATE: ["侵蚀·引爆", true, 1, 0, 1, XTianqiFukong.ELEM_NONE, 0, 706, 120, ["目标：敌方单体", "伤害：物理，引爆每层芙空物攻 ×30%"]],
		SK_FINALE_EXPLODE: ["彗星终焉·爆炸", true, 2, 1, 1, XTianqiFukong.ELEM_NONE, 0, 467, 784, ["目标：敌方全体", "伤害：物理，攻击×1"]],
	}


static func owns_state(id: int) -> bool:
	return ENABLED and STATE_IDS.has(id)


## XTianqiFukong.skill_rec 落缓存前：多段招段数与去 yepSeq、残影乱舞随机目标、隐藏内部技能标记
static func patch_skill(id: int, r: Dictionary) -> void:
	if not ENABLED:
		return
	match id:
		THRUSTS:
			r.repeats = THRUSTS_HITS
			r.erase("yepSeq")
		BLOOD_JET:
			r.repeats = BLOOD_JET_HITS
			r.erase("yepSeq")
		PULSE_SWEEP:
			r.repeats = SWEEP_HITS
			r.erase("yepSeq")
		PHANTOM:
			r.scope = 3  # 敌方随机（每段由 retarget_segment 独立随机选存活敌人，共 8 段）
			r.repeats = PHANTOM_HITS
			r.erase("yepSeq")
		FINALE:
			r.repeats = FINALE_HITS
			r.erase("yepSeq")
	if HIDDEN_SKILLS.has(id):
		r.erase("yepSeq")
		r._tq_fukong_alien_hidden = true
		if not str(r.note).contains("<Hide in Battle>"):
			r.note = "<Hide in Battle>\n" + str(r.note)
			r.meta = XTianqiSkills.parse_meta(r.note)


static func state_rec(id: int, base_table: Array) -> Dictionary:
	var tmpl := XTianqiFukong.TEMPLATE_STATE
	if not owns_state(id) or base_table.size() <= tmpl or not (base_table[tmpl] is Dictionary):
		return {}
	var r: Dictionary = (base_table[tmpl] as Dictionary).duplicate(true)
	r.id = id
	r._tq_fukong_k3 = true
	r.removeAtBattleEnd = true
	r.restriction = 0
	r.traits = []
	r.autoRemovalTiming = 0
	r.minTurns = 0
	r.maxTurns = 0
	var buff_type := "祝福"
	var desc := ""
	if id >= ST_EROSION_1 and id < ST_EROSION_1 + EROSION_MAX:
		var n := id - ST_EROSION_1 + 1
		r.name = "侵蚀·" + CN_NUM[n]
		r.iconIndex = 706
		buff_type = "减益"
		desc = "侵蚀（芙空，%d/5层）：持续3回合；行动前每层受芙空物攻 ×30%%物理伤害，可暴击；每层受芙空伤害+3%%、芙空对其暴击率+6%%；行动后侵蚀+1。" % n
	elif id == ST_PULSE:
		r.name = "脉动"
		r.iconIndex = 615
		buff_type = "祝福"
		r.traits = [{"code": XBattler.TRAIT_PARAM, "dataId": 6, "value": PULSE_AGI_RATE}]
		desc = "行动速度 +30%；多段技能每段无视 15% 物抗；「翼刃连刺」变为 5 段；「共生吸气」所获暴击伤害加成随脉动结束。持续 3 回合（含进入当回合）。"
	r.note = "<BuffType:%s>\n<StateNote>%s</StateNote>" % [buff_type, desc]
	r.meta = XTianqiSkills.parse_meta(r.note)
	r.erase("yep")
	return r


# ---- 公式、段数、随机目标、可用条件 ----

static func owns_formula(id: int) -> bool:
	return ENABLED and (ACTIVES.has(id) or HIDDEN_SKILLS.has(id))


static func sub_coef_of(id: int) -> float:
	return SUB_COEF_FINALE if ENABLED and id == FINALE else 0.0


static func main_coef_of(id: int) -> float:
	return COEF_FINALE if ENABLED and id == FINALE else 0.0


static func formula(a, b, item: Dictionary) -> float:
	var id := int(item.get("id", 0))
	var scale := XTianqiSkills.level_scale(a)
	var atk := float(a.atk) if a != null else 0.0
	var coef := 0.0
	match id:
		THRUSTS: coef = COEF_THRUSTS
		BLOOD_JET: coef = COEF_BLOOD_JET
		PULSE_SWEEP: coef = COEF_SWEEP
		PHANTOM: coef = COEF_PHANTOM
		FINALE: coef = SUB_COEF_FINALE if XTianqiSkills.is_sub_target(a, b, item) else COEF_FINALE
		SK_SPIN_SLASH: coef = COEF_SPIN_SLASH
		SK_FINALE_EXPLODE: coef = COEF_FINALE_EXPLODE
		SK_EROSION_TICK, SK_EROSION_DETONATE:
			coef = float(_derived.get("coef", 0.0))
	return maxf(0.0, atk * coef * scale)


static func meets(a, id: int) -> bool:
	if not is_alien(a):
		return true
	match id:
		SYMBIOSIS:
			return total_erosion(_cur_logic()) >= SYMBIOSIS_MIN_EROSION
		FINALE:
			return is_pulse(a)
	return true


## 翼刃连刺：脉动中连刺 5 段（平时 3 段，+2）
static func repeats(u, skill: Dictionary, n: int) -> int:
	if not _on() or not is_alien(u) or XBattleLogic.is_item(skill):
		return n
	if int(skill.get("id", 0)) == THRUSTS and is_pulse(u):
		return n + THRUSTS_PULSE_EXTRA
	return n


## 残影乱舞·绝：每段独立随机抽取一名存活敌人（遵守嘲讽／引导过滤，不打尸体）
static func retarget_segment(logic, u, skill: Dictionary, seg, seg_idx: int, pool: Array):
	if logic == null or not _on(logic.state) or not is_alien(u) or XBattleLogic.is_item(skill):
		return seg
	if int(skill.get("id", 0)) != PHANTOM:
		return seg
	if seg_idx == 0 and seg != null and seg.is_alive():
		return seg
	var cand: Array = []
	if bool(logic.guide_layers_changed):
		cand = pool.filter(func(e): return e != null and e.is_alive())
	if cand.is_empty():
		cand = logic.alive(logic.enemies)
	if cand.is_empty():
		return null
	return logic._random_target(cand, u, skill)


## 侵蚀蔓延：带侵蚀的目标，每层芙空对它暴击率 +6%（battle_logic.item_cri 经 XTianqiFukong.cri_bonus 转发）
static func cri_bonus(u, dt) -> float:
	if not _on() or not is_alien(u) or dt == null or not _knows(u, P_SPREAD):
		return 0.0
	var n := erosion(dt)
	return EROSION_CRI_PER * float(n) if n > 0 else 0.0


# ---- 伤害钩子（XTianqiFukong.damage_ops 转发；已过 dtype∈{1,5} 筛） ----

static func damage_ops(item: Dictionary, a, b) -> Array:
	if not _on() or a == null or b == null or not is_alien(a) or is_same(a, b):
		return []
	var ops := []
	var id := int(item.get("id", 0))
	# 1. 侵蚀蔓延：每层受芙空伤害 +3%
	var er := erosion(b)
	if er > 0 and _knows(a, P_SPREAD):
		ops.append({"op": "mul", "field": "finalMultiplier", "value": 1.0 + EROSION_DMG_PER * float(er)})
	# 2. 脉动中多段招每段无视 15% 防御（合计封顶 50%）
	if is_pulse(a) and _knows(a, P_PULSE) and MULTI_HIT_SKILLS.has(id):
		var ign := minf(IGNORE_DEF_CAP, PULSE_IGNORE_DEF)
		ops.append({"op": "mul", "field": "physicalDefenseRate", "value": 1.0 - ign})
		ops.append({"op": "mul", "field": "magicalDefenseRate", "value": 1.0 - ign})
	# 3. 暴击伤害：共生吸气（随脉动结束）＋异常转化（每免 1 次 +10%，封顶 +30%）＋暴击溢出转化（超 100% 每 1%→+2%，封顶 +30%）
	var cdmg := 0.0
	if is_pulse(a):
		cdmg += pulse_cdmg(a)
	if _knows(a, P_CONVERT):
		cdmg += CONVERT_CDMG_PER * float(convert_stacks(a))
	if _knows(a, P_CRIT_OVER):
		var raw_cri := _effective_cri(item, a, b)
		if raw_cri > 1.0:
			cdmg += minf(CRIT_OVER_CAP, (raw_cri - 1.0) * CRIT_OVER_RATIO)
	if cdmg > 0.0:
		ops.append({"op": "add", "field": "criticalAdd", "value": cdmg})
	return ops


## T662（T649 P3-2）：暴击溢出转化共用 XBattleLogic.item_cri_raw 同一套（含免暴击、XNumberBoost、crit_after_cev 等）
static func _effective_cri(item: Dictionary, a, b) -> float:
	var logic = _cur_logic()
	if logic != null:
		return logic.item_cri_raw(a, item, b)
	if XTianqiHorsemen.crit_immune(b) or XTianqiCombat.crit_immune(b) or XGuyu.sure(item):
		return 0.0
	var dmg = item.get("damage", {})
	var can_crit := dmg is Dictionary and bool(dmg.get("critical", false))
	var cri := XNumberBoost.item_cri(item, a, b, func():
		var rate := float(a.cri) + ((a as XActor).crit_push(item) if a is XActor else 0.0) + XTianqiFukong.cri_bonus(a, b)
		return XTianqiCombat.crit_after_cev(rate, a, item, b) if can_crit else 0.0)
	cri = XYunshang.cri(a, item, cri)
	cri = XTianqiSkills.item_cri(a, item, b, cri)
	cri *= XTianqiRewards.cri_mult(a)
	cri = XTianqiTrumpet.cri(a, cri)
	return maxf(0.0, cri)


# ---- 战斗生命周期 ----

static func start_battle(logic) -> void:
	_t.clear()
	_erosion.clear()
	_derived = {}
	_depth = 0
	_busy = false
	_pending_logs.clear()
	_logic_ref = null
	if logic == null or not _on(logic.state):
		return
	_logic_ref = weakref(logic)
	for a in logic.actors:
		if is_alien(a):
			clear_unit(logic, a)


static func end_battle(logic) -> void:
	if logic != null:
		for a in logic.actors:
			if XTianqiFukong.own_fukong(a):
				clear_unit(logic, a)
		for e in logic.enemies:
			if e != null:
				for sid in range(ST_EROSION_1, ST_EROSION_1 + EROSION_MAX):
					if e.state_ids.has(sid):
						logic._state_remove(e, sid)
	_t.clear()
	_erosion.clear()
	_derived = {}
	_depth = 0
	_busy = false
	_pending_logs.clear()
	_logic_ref = null


static func clear_unit(logic, a) -> void:
	if a == null:
		return
	_t.erase(a.get_instance_id())
	if logic != null and a.state_ids.has(ST_PULSE):
		logic._state_remove(a, ST_PULSE)
	_refresh(a)


static func on_death(b) -> void:
	if b == null:
		return
	var k: int = b.get_instance_id()
	if _erosion.has(k):
		_erosion.erase(k)
	if _t.has(k):
		var d: Dictionary = _t[k]
		d.ctx = {}
		d.pulse_until = -1
		d.pulse_cdmg = 0.0
		d.pending_heal = 0.0


## 每回合开始（XTianqiFukong.start_turn 转发）：脉动 3 回合到期、侵蚀 3 回合到期
static func start_turn(logic) -> void:
	if logic == null or not _on(logic.state):
		return
	var t := int(logic.turn)
	for a in logic.actors:
		if not is_alien(a) or not a.is_alive():
			continue
		var d := _d(a)
		if int(d.pulse_until) >= 0 and t >= int(d.pulse_until):
			_end_pulse(logic, a)
	for e in logic.enemies:
		if e == null:
			continue
		var k: int = e.get_instance_id()
		if not _erosion.has(k):
			continue
		if not e.is_alive() or t >= int(_erosion[k].until):
			_erosion.erase(k)
			_sync_erosion_state(logic, e)


# ---- 敌方行动前（5.3 #7 统一入口，XTianqiFukong.before_action 转发，在 skipped 判定之后）：侵蚀每层 30% 掉血 ----

static func before_action(logic, u) -> Array:
	if logic == null or u == null or not _on(logic.state) or u.is_actor() or not u.is_alive() or _depth > 0:
		return []
	var n := erosion(u)
	if n <= 0:
		return []
	var row: Dictionary = _erosion.get(u.get_instance_id(), {})
	var src = _find_alien_owner(logic, int(row.get("owner_iid", 0)))
	if src == null or not _knows(src, P_SPREAD):
		return []
	var logs := [_text("%s受到侵蚀伤害！" % u.display_name())]
	logs.append_array(_derived_hit(logic, src, SK_EROSION_TICK, u, EROSION_COEF * float(n), "erosion_tick", "module.fukong.erosion_tick"))
	return logs


# ---- 异常转化（45 级被动：每回合首次免除控制／减速／负面状态，暴伤 +10% 封顶 +30%，施加者侵蚀 +1） ----

static func _is_convertible_state(b, id: int) -> bool:
	if id == 1 or id == ST_PULSE or id == XTianqiElementEffects.ST_HOLY:
		return false
	if XResourceContext.permanent(id):
		return false
	if b.traits_set(XBattler.TRAIT_STATE_RESIST).has(id):
		return false
	return XTianqiFukong._is_negative_state(id) or XTianqiElementEffects.removable_debuff(id)


static func _resolve_source(logic, target):
	if logic != null:
		var fx := XTianqiElementEffects._fx(logic)
		if not fx.is_empty():
			var add_src = fx.get("_add_src", null)
			if add_src != null:
				return add_src
			var frames: Array = fx.get("frames", [])
			if not frames.is_empty() and frames.back() is Dictionary:
				var fsrc = frames.back().get("src", null)
				if fsrc != null:
					return fsrc
	var acting = XImportedBalance.acting_battler()
	if acting != null and not is_same(acting, target):
		return acting
	return null


static func _trigger_convert(logic, fk, src, label: String) -> bool:
	var d := _d(fk)
	if int(d.convert_turn) == int(logic.turn):
		return false
	if src != null and src.is_actor() == fk.is_actor():
		return false  # 自己或队友上的不触发异常转化
	d.convert_turn = int(logic.turn)
	d.convert_stacks = mini(CONVERT_MAX_STACKS, int(d.convert_stacks) + 1)
	if src != null and not is_same(src, fk) and src.is_actor() != fk.is_actor() and src.is_alive():
		add_erosion(logic, src, 1, fk)
	_pending_logs.append(_text("%s触发异常转化，免除了%s！" % [fk.display_name(), label]))
	return true


## XActor.add_state 拦截（XTianqiFukong.blocks_state 转发）
static func blocks_state(b, id: int) -> bool:
	if not _on() or not is_alien(b) or not b.is_alive() or not _knows(b, P_CONVERT):
		return false
	if b._adding_state:
		return false
	var logic = _cur_logic()
	if logic == null:
		return false
	if not _is_convertible_state(b, id):
		return false
	var src = _resolve_source(logic, b)
	var st := XDB.rec("States", id)
	var label := str(st.get("name", "减益")) if not st.is_empty() else "减益"
	return _trigger_convert(logic, b, src, label)


## battle_logic.add_debuff_effect 拦截（XTianqiFukong.blocks_debuff 转发，涵盖能力值减速等减益）
static func blocks_debuff(logic, u, t, _pid: int) -> bool:
	if logic == null or not _on(logic.state) or not is_alien(t) or not t.is_alive() or not _knows(t, P_CONVERT):
		return false
	return _trigger_convert(logic, t, u, "能力减益")


# ---- 异化不死鸟（65 级被动：每场 1 次，致命伤留 1 点生命、冷却清零、清全场侵蚀每层回 3% 最多 30%） ----

static func hp_damage(logic, _u, t, value: float) -> float:
	if logic == null or not _on(logic.state) or not is_alien(t) or not t.is_alive() or not _knows(t, P_PHOENIX):
		return value
	if XTianqiQiyinEffects.doom_kill or XTianqiDeathAlien.breaks_saves(logic):
		return value
	var d := _d(t)
	if bool(d.phoenix_used):
		return value
	var total_hp := float(t.hp) + float(t.shield) + XGuyu.shield_of(t)
	if value < total_hp:
		return value
	d.phoenix_used = true
	t.cooldowns.clear()
	var cleared := clear_all_erosion(logic)
	var heal := floorf(float(t.mhp) * minf(PHOENIX_HEAL_CAP, PHOENIX_HEAL_PER * float(cleared))) if cleared > 0 else 0.0
	d.pending_heal = heal
	_pending_logs.append(_text("%s触发异化不死鸟，保留1点生命并重置了所有技能冷却！" % t.display_name()))
	return maxf(0.0, total_hp - 1.0)


static func _settle_pending_heal(logic, a) -> void:
	if logic == null or a == null or not a.is_alive():
		return
	var d := _d(a)
	var heal := XTianqiCombat.heal_amount(a, float(d.pending_heal), "lethal_save", logic.state)
	if heal > 0.0:
		d.pending_heal = 0.0
		logic.gain_hp(a, heal)


# ---- 出招与结算 ----

static func begin(logic, u, skill: Dictionary) -> void:
	if logic == null or _depth > 0 or not _on(logic.state) or not is_alien(u) or XBattleLogic.is_item(skill):
		return
	var id := int(skill.get("id", 0))
	if not ACTIVES.has(id):
		return
	var snap := {}
	for e in logic.enemies:
		if e != null and e.is_alive():
			snap[e.get_instance_id()] = erosion(e)
	if id == BLOOD_JET:
		var cost := floorf(float(u.hp) * BLOOD_JET_HP_COST)
		u.hp = maxf(1.0, float(u.hp) - cost)
	_d(u).ctx = {
		"id": id,
		"eroded": {},
		"killed": false,
		"hit_any": false,
		"main_iid": 0,
		"main_hit": false,
		"snap": snap,
		"peak": snap.duplicate(),
	}


static func after_apply(logic, u, skill: Dictionary, t, r: Dictionary) -> void:
	if logic == null or not _on(logic.state) or XBattleLogic.is_item(skill) or skill.is_empty() or t == null:
		return
	# 异化不死鸟在扣血至 1 点后当段立即补回血，避免被满血上限吞掉或连段第 2 段直接打死
	if is_alien(t) and t.is_alive():
		_settle_pending_heal(logic, t)
	if not is_alien(u) or t.is_actor():
		return
	var hit := not bool(r.get("missed", false)) and not bool(r.get("evaded", false))
	var id := int(skill.get("id", 0))
	var t_iid: int = t.get_instance_id()
	var had_er_before := erosion(t) > 0
	var any_er_before := has_any_erosion(logic)
	if _depth == 0:
		var ctx: Dictionary = _d(u).ctx
		if not ctx.is_empty() and int(ctx.get("id", 0)) == id:
			if int(ctx.main_iid) == 0:
				ctx.main_iid = t_iid
			if hit:
				ctx.hit_any = true
				if int(ctx.main_iid) == t_iid:
					ctx.main_hit = true
				# 第一段命中时挂侵蚀（每招每目标只挂 1 次，翼刃连刺合计 +2）；后续段马上吃暴击与吸血
				var eroded: Dictionary = ctx.eroded
				if not XTianqiAttackLine.is_tail(logic) and not eroded.has(t_iid) and t.is_alive() and (_knows(u, P_SPREAD) or id == THRUSTS):
					eroded[t_iid] = true
					var add_n := THRUSTS_EROSION if id == THRUSTS else 1
					add_erosion(logic, t, add_n, u)
					var peak: Dictionary = ctx.peak
					peak[t_iid] = maxi(int(peak.get(t_iid, 0)), erosion(t))
				if t.is_dead() or bool(r.get("died", false)) or float(t.hp) <= 0.0:
					ctx.killed = true
	if hit and u.is_alive():
		var dmg := float(r.get("hp", 0.0))
		if dmg > 0.0:
			var rate := 0.0
			if _knows(u, P_BLOODFEED) and (has_any_erosion(logic) or had_er_before or any_er_before):
				rate += BLOODFEED_DRAIN
			if id == PHANTOM:
				rate += PHANTOM_DRAIN
			if rate > 0.0:
				var drain_v := XTianqiCombat.heal_amount(u, dmg * rate * XTianqiNoX6.actor_dmg_heal_mult(u, t), "drain", logic.state)  # T996：去天启注视折回原回复量
				if drain_v > 0.0:
					logic.gain_hp(u, drain_v)


static func finish(logic, u, skill) -> Array:
	var logs := []
	if logic == null or not _on(logic.state) or _depth > 0 or u == null:
		return logs
	# 带侵蚀的敌人行动后侵蚀 +1（0 层不涨；被控跳过不进 finish）
	if not u.is_actor() and u.is_alive():
		if erosion(u) > 0:
			var row: Dictionary = _erosion.get(u.get_instance_id(), {})
			var owner = _find_alien_owner(logic, int(row.get("owner_iid", 0)))
			if owner != null and _knows(owner, P_SPREAD):
				add_erosion(logic, u, 1, owner)
		return logs
	if not is_alien(u) or not u.is_alive():
		return logs
	var is_skill: bool = skill is Dictionary and not skill.is_empty() and not XBattleLogic.is_item(skill)
	var id := int(skill.get("id", 0)) if is_skill else 0
	var d := _d(u)
	var ctx: Dictionary = d.ctx
	d.ctx = {}
	if ACTIVES.has(id) and not ctx.is_empty() and int(ctx.get("id", 0)) == id:
		match id:
			BLOOD_JET:
				var main_iid := int(ctx.get("main_iid", 0))
				var snap: Dictionary = ctx.get("snap", {})
				if bool(ctx.get("main_hit", false)) and int(snap.get(main_iid, 0)) > 0:
					var main = _find_enemy_by_iid(logic, main_iid)
					if main != null and main.is_alive():
						logs.append(_text("%s顺势追加翼刃回旋斩！" % u.display_name()))
						logs.append_array(_derived_hit(logic, u, SK_SPIN_SLASH, main, COEF_SPIN_SLASH, "spin_slash", "module.fukong.spin_slash"))
			PULSE_SWEEP:
				var detonated := 0
				var blown := []
				for e in logic.alive(logic.enemies).duplicate():
					if not u.is_alive():
						break
					var n := mini(SWEEP_DETONATE_CAP, erosion(e))
					if n > 0:
						logs.append_array(_detonate(logic, u, e, n))
						detonated += n
						blown.append([e, n])
				logs.append_array(XTianqiFukongRelic.after_detonate(logic, u, blown))  # T918 天赫龙核·黑脉
				if detonated >= SWEEP_EXTRA_MIN and u.is_alive():
					XTianqiFukong.queue_extra(logic, u, "fukong.sweep")
			SYMBIOSIS:
				var total := clear_all_erosion(logic)
				var absorbed := mini(SYMBIOSIS_MAX_LAYERS, total)
				if absorbed > 0:
					u.add_shield(floorf(float(u.mhp) * SYMBIOSIS_SHIELD_PER * float(absorbed) * XTianqiSkillPeak.shield_mult(u, id)))
				d.pulse_until = int(logic.turn) + PULSE_TURNS
				d.pulse_cdmg = SYMBIOSIS_CDMG_PER * float(absorbed)
				if not u.state_ids.has(ST_PULSE):
					logic._state_add(u, ST_PULSE)
				_refresh(u)
				if _knows(u, P_PULSE):
					for cd_id in u.cooldowns.keys():
						if int(cd_id) == SYMBIOSIS:
							continue
						var left := float(u.cooldowns.get(cd_id, 0.0)) - 1.0
						if left <= 0.0:
							u.cooldowns.erase(cd_id)
						else:
							u.cooldowns[cd_id] = left
				XTianqiFukong.queue_extra(logic, u, "fukong.symbiosis")
				logs.append(_text("%s吸收了%d层侵蚀，进入脉动状态！" % [u.display_name(), absorbed]))
			PHANTOM:
				if bool(ctx.get("killed", false)) and u.cooldowns.has(PHANTOM):
					var left := float(u.cooldowns.get(PHANTOM, 0.0)) - float(PHANTOM_KILL_CD_CUT)
					if left <= 0.0:
						u.cooldowns.erase(PHANTOM)
					else:
						u.cooldowns[PHANTOM] = left
			FINALE:
				var peak: Dictionary = ctx.get("peak", {})
				var total := 0
				for e in logic.enemies:
					if e == null:
						continue
					var eid: int = e.get_instance_id()
					total += maxi(erosion(e) if e.is_alive() else 0, int(peak.get(eid, 0)))
				var blasts := mini(FINALE_MAX_BLASTS, int(total / FINALE_LAYERS_PER_BLAST))
				if blasts > 0:
					logs.append(_text("%s引动全场%d层侵蚀，引发%d次终焉爆炸！" % [u.display_name(), total, blasts]))
					for _i in range(blasts):
						var foes: Array = logic.alive(logic.enemies)
						if foes.is_empty() or not u.is_alive():
							break
						logs.append_array(_derived_hit(logic, u, SK_FINALE_EXPLODE, foes[0], COEF_FINALE_EXPLODE, "finale_explode", "module.fukong.finale_explode"))
				clear_all_erosion(logic)
				_end_pulse(logic, u)
		# 超高速引擎：打出 3 段以上的招后，下回合最先出手；脉动中每回合首次且本回合没再动过，再动 1 次
		if _knows(u, P_ENGINE) and MULTI_HIT_SKILLS.has(id) and u.is_alive():
			XTianqiFukong.mark_next_turn_first(logic, u)
			if is_pulse(u) and int(d.engine_extra_turn) != int(logic.turn) and int(XTianqiFukong.temp(u).extra_turn) != int(logic.turn):
				d.engine_extra_turn = int(logic.turn)
				XTianqiFukong.queue_extra(logic, u, "fukong.engine")
	# 以战养血代价：每次行动后失去最大生命 3%（至少留 1 点）
	if skill is Dictionary and not skill.is_empty() and _knows(u, P_BLOODFEED) and u.is_alive():
		var hp_cost := floorf(float(u.mhp) * BLOODFEED_HP_COST)
		u.hp = maxf(1.0, float(u.hp) - hp_cost)
	return logs


static func _detonate(logic, u, e, n: int) -> Array:
	n = mini(n, erosion(e))
	if n <= 0 or e == null or not e.is_alive() or u == null or not u.is_alive():
		return []
	# 1.4／3.3：先按每层原伤害 30% 结算，再移除被引爆的层数
	var logs := _derived_hit(logic, u, SK_EROSION_DETONATE, e, EROSION_COEF * float(n), "detonate", "module.fukong.erosion_detonate")
	if _erosion.has(e.get_instance_id()):
		set_erosion(logic, e, erosion(e) - n, u)
	return logs


## 派生出手（5.3 #10）：走 take_module_derived，不占再动名额
static func _derived_hit(logic, u, sid: int, target, coef: float, kind: String, source: String) -> Array:
	if target == null or not target.is_alive() or u == null or not u.is_alive():
		return []
	if not XTianqiLedger.take_module_derived(logic, u, source):
		return []
	var sk := XDB.rec("Skills", sid)
	if sk.is_empty():
		return []
	var prev_d := _derived
	_derived = {"coef": coef, "kind": kind}
	_depth += 1
	var logs: Array = logic.execute(u, sk, target, true)
	_depth -= 1
	_derived = prev_d
	XTianqiLedger.derived_close(logic)
	return logs


## 每次行动收尾兜底（XTianqiFukong.flush_counters 转发）：吐日志、补结算非标准伤害的异化不死鸟回血
static func flush(logic) -> Array:
	var logs := []
	if logic == null or _busy or _depth > 0 or not _on(logic.state):
		return logs
	_busy = true
	logs.append_array(_pending_logs)
	_pending_logs.clear()
	for a in logic.actors:
		if is_alien(a) and a.is_alive():
			_settle_pending_heal(logic, a)
	_busy = false
	return logs
