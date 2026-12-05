class_name XTianqiBrandRealm
extends RefCounted
## 【cc·T514·未经审查】天启篇七境的境底＋境支（T013 3A；设计仓库《原版养成线重做方案 v0.3》第三节第 5 条、第五节第 1～3 条甲；
## 《天启篇_烙印 v0.6》第四节第 5 条：D129 迎劫境底攻换生命、九条带攻境支去攻、D145 四条换伤支）。数在 brand.json 的 realm 段。
## 【小A·T676·未经审查】T013 3B 真气 18 条标池＋境底联动：
## - 18 条通用境支（不染～逆命各 3 支，第 19 条逆命本线支 benxian 保持 hidden 不动）在 brand.json 逐条标池，增量记境支（owner=brand_branch），
##   参数一律整数百分数（附则 E 零小数）。独立回退开关 LINKS_ENABLED（false＝退回 T514 3A，只留境底与境支属性、换伤支）。
## - 本单实装接线 7 条：直接改承伤 3 条（不移 −8%、定形 −6%、迎锋 −6%，记生存额度与境底 −10% 同组相加；迎锋＋境底 ＝ −16% 进不死队）、
##   直接改出伤 1 条（劫火 HP<30% 伤害 +10% 进终伤池 finalAdd，增量记境支不被旧九线顶吞）、已合放大线 3 条（金骨套装多算 1 件、化刃宝珠高一阶、开印七印 2 件档 ×1.5）。
## - 其余 11 条（锋骨／问天／清心、髓火、照形、劫印、涤尘／映元／回澜／积沙／逆鳞）在本模块提供标准接口，留给 3C／3D／2K 逐条接入（清单见交付单）。
## 只在天启篇、烙印开着（XTianqiBrand.on）时算；西游档、开关关着每个入口都是「没有」（倍率 1、加 0）。
## 境按立到的境（XTianqiBrand.realm，打赢心魔才升）算，不按烙印值；境支每境（不染～逆命）一条，存在 zhenqi.brand_branch {"境号": 支 key}。
## 没选过的境按第一条算（老档口径：默认第一支），第一次选免费；之后换支花钱、一次换一境，只在方桌大厅（不在副本、里副本里；can_change）。
##
## | 入口 | 干什么 | 谁调 |
## |---|---|---|
## | param_rate(角色, i) | 境底主属性、生命＋境支两项属性，同一条线里相加：1 ＋ Σ% | XActor.param_rate |
## | dealt_mult(角色) | 换伤支伤害那一半：1 ＋ 3% × 选了几条（和烙印并在 K 那一项） | XTianqiBase.k_actor_mult |
## | taken_add(角色, 攻击方, logic) | 承伤池：铸骨 −5%、真形再 −5%、换伤支每条 +3%、3B 条件承伤（不移 −8%、定形 −6%、迎锋 −6%），和破防同池相加 | XTianqiBrand.taken_mult |
## | final_add(攻方, 受方, dmg_type) | 3B 劫火：生命低于 30% 时伤害 +10%（进终伤池 finalAdd，增量记境支） | XDamage._calculate |
## | suit_piece_bonus(角色) | 3B 金骨：原版模板套装件数 +1（最多 5 件档；七印、招牌套不算） | XTianqiSuits.bonuses_of |
## | orb_rank_bonus(角色) | 3B 化刃：镶嵌宝珠高一阶（五阶不再升） | XTianqiOrbs.views |
## | qiyin_set2_amp_pct(角色) | 3B 开印：七印套装 2 件档效果 +50%（×1.5，整数截断） | XTianqiQiyinEffects.gear_effects／param_rate |
## | state_rate(角色, 状态)／debuff_rate(角色) | 不染：被上有害状态、能力减益 10% 不中（和异常抵抗相乘） | BattleLogic.state_rate／add_debuff_effect、XTianqiElementEffects |
## | heal(角色, 量) | 砥柱：战斗里生命低于一半时受到的回复 +15%（各线削减之后） | XTianqiBrand.heal |
## | big_hit(角色, 伤害) | 迎劫：一下超过最大生命一半的部分少受三成 | BattleLogic.execute_hp_damage（各保命之前） |
## | note_hit／after_hit | 逆命：每场一次，挨打真掉了血、掉到三成以下还活着，这一击结算完后独立回复最大生命 20% | execute_hp_damage 记；apply、horseman_strike 末尾结算 |

## O-671（T514）：false＝回退：境底、境支一律不算，闭关菜单不出「分支」
static var ENABLED := true
## O-706（T676 3B）：false＝回退到 T514 3A 状态：18 条境支联动全部不算，境底与境支属性、换伤支照旧
static var LINKS_ENABLED := true

static var _boss_re_c: RegEx

const PARAM := {"mhp": 0, "mmp": 1, "atk": 2, "def": 3, "mat": 4, "mdf": 5, "agi": 6, "luk": 7}
const PARAM_CN := ["生命", "魔法", "物攻", "物防", "魔攻", "魔防", "敏捷", "幸运"]
const KEY := "brand_branch"
const RALLY := "realm_rally"
const RALLY_HIT := "realm_rally_hit"
## 玩家可见文字（已过小A 文字审，T514 核报告第四节定稿）。D174：不用「境」作总称，说七段原名＋「分支」
const TEXT_MENU := "加深分支（已选 %d/%d）"
const TEXT_HEAD := ["\\C[6]%s\\C[0] 的加深分支", "每段可选一条分支，属性即刻生效；首次免费，改选消耗%s。"]
const TEXT_PICK_HEAD := "\\C[6]%s\\C[0]「%s」分支：现为「%s」%s"
const TEXT_UNPICKED := "（未选，默认首项）"
const TEXT_COST_FREE := "本次选择免费。"
const TEXT_COST_PAID := "改选需消耗 %d %s。"
const TEXT_DONE := "%s 的「%s」分支已定为「%s」。"
const TEXT_POOR := "%s不足（需要 %d）。"
const TEXT_TRADE := "伤害 +%d%%、承伤 +%d%%"
const TEXT_PARAM := "%s +%d%%"
const TEXT_HALL_ONLY := "仅限在大厅闭关处更换分支。"


static func on(s = null) -> bool:
	return ENABLED and XTianqiBrand.on(s)


static func links_on(s = null) -> bool:
	return LINKS_ENABLED and on(s)


static func data() -> Dictionary:
	var d = XTianqiBrand.data().get("realm", {})
	return d if d is Dictionary else {}


static func _base(r: int) -> Dictionary:
	var b: Array = data().get("base", [])
	return b[r] if r >= 0 and r < b.size() and b[r] is Dictionary else {}


## 第 r 境（1 不染～6 逆命）的全部支（含 hidden）
static func all_branches(r: int) -> Array:
	var name := XTianqiBrand.stage_name(r)
	for row in data().get("branches", []):
		if str(row.get("realm", "")) == name and r > 0:
			return row.get("list", [])
	return []


## 摆出来能选的支（hidden 的本线支 3B 保持 hidden 不摆）
static func branches(r: int) -> Array:
	return all_branches(r).filter(func(b): return not bool(b.get("hidden", false)))


static func _find(r: int, key: String) -> Dictionary:
	for b in all_branches(r):
		if str(b.get("key", "")) == key:
			return b
	return {}


static func _store(a) -> Dictionary:
	var v = a.zhenqi.get(KEY) if a is XActor else null
	return v if v is Dictionary else {}


## 这一境选过没有（没选过的第一次选免费）
static func picked(a, r: int) -> bool:
	return _store(a).has(str(r)) and not _find(r, str(_store(a)[str(r)])).is_empty()


## 这一境生效的支：选过的；没选过按第一条
static func branch_of(a, r: int) -> Dictionary:
	if picked(a, r):
		return _find(r, str(_store(a)[str(r)]))
	var list := branches(r)
	return list[0] if not list.is_empty() else {}


## 立到的各境生效的支（不染起）
static func active_branches(a) -> Array:
	var out := []
	for r in range(1, XTianqiBrand.realm(a) + 1):
		var b := branch_of(a, r)
		if not b.is_empty():
			out.append(b)
	return out


## 角色当前生效的某条指定境支字典（LINKS_ENABLED 或 on 关闭时返回空）
static func active_branch(a, key: String, s = null) -> Dictionary:
	if not links_on(s) or not a is XActor:
		return {}
	for b in active_branches(a):
		if str(b.get("key", "")) == key:
			return b
	return {}


static func has_branch(a, key: String, s = null) -> bool:
	return not active_branch(a, key, s).is_empty()


static func branch_effect(a, key: String, s = null) -> Dictionary:
	var b := active_branch(a, key, s)
	var ef = b.get("effect", {})
	return ef if ef is Dictionary else {}


## 18 条通用境支的标池总表（逐条增量归属、池分类与全整数参数）
static func pool_specs() -> Array:
	var out := []
	for r in range(1, 7):
		var rname := XTianqiBrand.stage_name(r)
		for b in branches(r):
			out.append({
				"realm": rname,
				"realm_index": r,
				"key": str(b.get("key", "")),
				"name": str(b.get("name", "")),
				"pool_group": str(b.get("pool_group", "")),
				"pool": str(b.get("pool", "")),
				"target": str(b.get("target", "")),
				"owner": str(b.get("owner", "")),
				"effect": (b.get("effect", {}) as Dictionary).duplicate(true),
			})
	return out


# ---- 属性 ----

## 境底＋境支给第 i 项属性的倍率（这条线里相加）
static func param_rate(a, i: int) -> float:
	if not a is XActor or i < 0 or i > 7 or not on():
		return 1.0
	var pct := 0
	var r := XTianqiBrand.realm(a)
	for k in range(0, r + 1):
		var p = _base(k).get("params", {})
		if p is Dictionary:
			for key in p:
				if int(PARAM.get(str(key), -1)) == i:
					pct += int(p[key])
	var each := int(data().get("branch_pct", 3))
	for b in active_branches(a):
		for key in b.get("params", []):
			if int(PARAM.get(str(key), -1)) == i:
				pct += each
	return 1.0 + pct / 100.0


static func _trade_row(name: String) -> Dictionary:
	for t in XTianqiBrand.data().get("trade", {}).get("branches", []):
		if str(t.get("key", "")) == name:
			return t
	return {}


## 选了的换伤支（trade）的行
static func trades(a) -> Array:
	var out := []
	for b in active_branches(a):
		if bool(b.get("trade", false)):
			var t := _trade_row(str(b.get("name", "")))
			if not t.is_empty():
				out.append(t)
	return out


## 伤害那一半：1 ＋ Σ damage（并进 K 那一项）
static func dealt_mult(a, s = null) -> float:
	if not a is XActor or not on(s) or is_same(a, XTianqiBrand._plain_hit):  # 抽自己、六亲不认那一下：同烙印加成按 1（T514 核 P3-1）
		return 1.0
	var m := 1.0
	for t in trades(a):
		m += float(t.get("damage", 0.0))
	return m


# ---- 3B 条件判定：不移（掩护／嘲讽）、定形（化形及以上异化怪）、迎锋（首领／使徒／骑士） ----

static func _boss_re() -> RegEx:
	if _boss_re_c == null:
		var prefixes: Array = []
		for p in XTianqiBrand.data().get("boss", {}).get("prefixes", []):
			var ps := str(p)
			if ps != "" and not prefixes.has(ps):
				prefixes.append(ps)
		for p in XTianqiBrand.data().get("sear", {}).get("as_finale", []):
			var ps := str(p)
			if ps != "" and not prefixes.has(ps):
				prefixes.append(ps)
		_boss_re_c = RegEx.create_from_string("【(" + "|".join(prefixes) + ")】")
	return _boss_re_c


## 攻击方是否属于首领、使徒或骑士（迎锋 −6% 条件；援军／小怪／排除表 745/752/893 不算）
static func is_boss_attacker(attacker, logic = null) -> bool:
	if not attacker is XEnemy:
		return false
	var e: XEnemy = attacker
	if not e.horseman.is_empty():
		if bool(e.horseman.get("knight", false)):
			return true
		var rec: Dictionary = e.horseman.get("rec", {})
		if str(rec.get("_ref", "")) == "hongjun" or bool(rec.get("_qiyin_boss", false)):
			return true
	var excl: Array = XTianqiBrand.data().get("boss", {}).get("exclude_enemy_ids", [])
	for id in excl:
		if int(id) == int(e.enemy_id):
			return false
	var nm := str(e.data().get("name", ""))
	if _boss_re().search(nm) != null:
		return true
	if logic != null:
		for m in XTianqiBrand._ALIEN_METAS:
			if not logic.has_meta(m):
				continue
			var f = logic.get_meta(m)
			if f is Dictionary and str(f.get("preset", "")).begins_with("apostle") and f.get("units", {}).has(e):
				return true
		var fight_key := str(XTianqiBrand.fight(logic).get("key", ""))
		if fight_key == "qiyin_dragon" and not logic.enemies.is_empty() and is_same(e, logic.enemies[0]):
			return true
	return false


## 攻击方是否是「化形级以上的异化怪」（定形 −6% 条件；只认挂了异化模块的化形／终焉／使徒异化怪，不把普通首领混算进异化）
static func is_huaxing_plus_alien(attacker, logic = null) -> bool:
	if not attacker is XEnemy or logic == null:
		return false
	for m in XTianqiBrand._ALIEN_METAS:
		if not logic.has_meta(m):
			continue
		var f = logic.get_meta(m)
		if not f is Dictionary or not f.get("units", {}).has(attacker):
			continue
		if str(f.get("preset", "")).begins_with("apostle"):
			return true
		var tier := str(f.units[attacker].get("tier", ""))
		if tier in ["huaxing", "zhongyan", "化形", "终焉"]:
			return true
	return false


## 受方是否正处于掩护或嘲讽期间（不移 −8% 条件；普通防御指令不算）
static func is_guarding_or_taunting(a, attacker = null, logic = null) -> bool:
	if not a is XActor:
		return false
	if a.is_substitute():
		return true
	var lg = logic if logic != null else XTianqiBrand._fighting(a)
	if lg != null:
		if attacker is XEnemy and is_same(XTianqiRewards.taunter(lg, attacker, [a]), a):
			return true
		if XTianqiQiyinEffects.effects(lg, a).has("guard_lowest_ally"):
			return true
	return false


## 承伤池各分量明细（境底、换伤支、3B 三条条件承伤支），便于不死队与测试对账
static func taken_parts(a, attacker = null, logic = null) -> Dictionary:
	var out := {"base": 0.0, "trade": 0.0, "buyi": 0.0, "dingxing": 0.0, "yingfeng": 0.0, "total": 0.0}
	if not a is XActor or not on():
		return out
	for k in range(0, XTianqiBrand.realm(a) + 1):
		out.base += int(_base(k).get("taken", 0)) / 100.0
	for t in trades(a):
		out.trade += float(t.get("taken", 0.0))
	if links_on():
		var lg = logic if logic != null else XTianqiBrand._fighting(a)
		var ef_buyi := branch_effect(a, "buyi")
		if not ef_buyi.is_empty() and is_guarding_or_taunting(a, attacker, lg):
			out.buyi = int(ef_buyi.get("taken", -8)) / 100.0
		if attacker != null:
			var ef_dx := branch_effect(a, "dingxing")
			if not ef_dx.is_empty() and is_huaxing_plus_alien(attacker, lg):
				out.dingxing = int(ef_dx.get("taken", -6)) / 100.0
			var ef_yf := branch_effect(a, "yingfeng")
			if not ef_yf.is_empty() and is_boss_attacker(attacker, lg):
				out.yingfeng = int(ef_yf.get("taken", -6)) / 100.0
	out.total = out.base + out.trade + out.buyi + out.dingxing + out.yingfeng
	return out


## 承伤池加项：境底 taken（−10%）＋ 换伤支 taken ＋ 3B 条件承伤（不移 −8%／定形 −6%／迎锋 −6%，与境底同组相加；迎锋＋境底＝−16%）
static func taken_add(a, attacker = null, logic = null) -> float:
	if not a is XActor or not on():
		return 0.0
	return float(taken_parts(a, attacker, logic).total)


# ---- 3B 直接改出伤：劫火（进终伤池 finalAdd，增量记境支） ----

## 劫火：生命低于 30% 时伤害 +10%（XDamage._calculate 在 apply_nine_cap 之后加到 frame.finalAdd；西游档／关开关恒 0.0）
static func final_add(a, b, dmg_type: int = 1) -> float:
	if not links_on() or not a is XActor or not b is XEnemy or not dmg_type in [1, 5] or is_same(a, XTianqiBrand._plain_hit):
		return 0.0
	var ef := branch_effect(a, "jiehuo")
	if ef.is_empty() or a.mhp <= 0.0:
		return 0.0
	if a.hp * 100.0 < a.mhp * float(ef.get("hp_below_pct", 30)):
		return float(int(ef.get("final_add_pct", 10))) / 100.0
	return 0.0


# ---- 3B 放大别的线（已合线本单直接接线：金骨／化刃／开印；未合线留标准接口） ----

## 纯整数按百分数放大（向零截断，零小数）：例 scale_int_pct(15, 50) == 22，scale_int_pct(20, 50) == 30，scale_int_pct(-15, 50) == -22
static func scale_int_pct(val: int, amp_pct: int) -> int:
	if amp_pct <= 0:
		return val
	return int(val * (100 + amp_pct) / 100)


## 金骨（已接 XTianqiSuits.bonuses_of）：原版模板套装件数 +1（最多 5 件档；七印、招牌套不算）
static func suit_piece_bonus(a) -> int:
	if not links_on() or not a is XActor:
		return 0
	return int(branch_effect(a, "jingu").get("piece_plus", 0))


static func suit_max_step(a) -> int:
	if not links_on() or not a is XActor:
		return 5
	return int(branch_effect(a, "jingu").get("max_step", 5))


## 化刃（已接 XTianqiOrbs.views）：镶嵌宝珠按高一阶算（五阶不再升）
static func orb_rank_bonus(a) -> int:
	if not links_on() or not a is XActor:
		return 0
	return int(branch_effect(a, "huaren").get("rank_plus", 0))


static func orb_max_rank(a) -> int:
	if not links_on() or not a is XActor:
		return 5
	return int(branch_effect(a, "huaren").get("max_rank", 5))


## 开印（已接 XTianqiQiyinEffects.gear_effects／param_rate）：七印套装 2 件档效果 +50%（×1.5）
static func qiyin_set2_amp_pct(a) -> int:
	if not links_on() or not a is XActor:
		return 0
	return int(branch_effect(a, "kaiyin").get("amp_pct", 0))


# ---- 3B 留给 3C／3D／2K 与功能类接入的标准接口（11 条） ----

## 锋骨（留 3C zhenqi.gd）：道法「本命兵」加成 +50%（×1.5）
static func daofa_benming_amp_pct(a) -> int:
	if not links_on() or not a is XActor:
		return 0
	return int(branch_effect(a, "fenggu").get("amp_pct", 0))


## 问天（留 3C zhenqi.gd）：三个道法的效果 +30%
static func daofa_all_amp_pct(a) -> int:
	if not links_on() or not a is XActor:
		return 0
	return int(branch_effect(a, "wentian").get("amp_pct", 0))


## 清心（留 3C zhenqi.gd）：悟道法候选从 3 变 5
static func daofa_choice_count(a, base_choices: int = 3) -> int:
	if not links_on() or not a is XActor:
		return base_choices
	var ef := branch_effect(a, "qingxin")
	return int(ef.get("choices", base_choices)) if not ef.is_empty() else base_choices


## 髓火（留 3D T677 race.gd／race_battle.gd）：种族祝福高一阶（满 7 阶封顶 7 阶，不扩第 8 阶；也不超本段阶上限 +1）。
## 本模块不自己读种族阶：
## - 3D 在 XRace.effective_rank(a) 内调用 race_effective_rank(a, raw_rank, seg_cap)（或 race_rank_bonus(a)）即可一步叠髓火并封顶 7 阶；
## - race_rank_via_xrace(a) 用 Script.has_method("effective_rank") 动态调用 XRace.effective_rank(a)（T677 未合前安全返回 0，合后直接转发并守 ≤7 阶）。
static func race_rank_bonus(a, s = null) -> int:
	if not links_on(s) or not a is XActor:
		return 0
	return int(branch_effect(a, "suihuo", s).get("rank_plus", 0))


static func race_effective_rank(a, cur_rank: int, seg_cap: int = 7, s = null) -> int:
	if cur_rank <= 0:
		return cur_rank
	if not links_on(s) or not a is XActor:
		return mini(cur_rank, 7)
	var ef := branch_effect(a, "suihuo", s)
	if ef.is_empty():
		return mini(cur_rank, 7)
	var max_r := mini(int(ef.get("max_rank", 7)), 7)
	return mini(cur_rank + int(ef.get("rank_plus", 1)), mini(seg_cap + 1, max_r))


## 动态调用 T677 提供的 XRace.effective_rank(a, s)（不自己读种族阶；T677 未合前安全返回 0，满 7 阶封顶 7 阶不扩第 8 阶）
static func race_rank_via_xrace(a, s = null) -> int:
	if not on(s) or not a is XActor:
		return 0
	var race_cls: Object = XRace
	if not race_cls.has_method("effective_rank"):
		return 0
	return clampi(int(race_cls.call("effective_rank", a, s)), 0, 7)


## 照形（留 3C tianqi_alien_affix.gd／alien_battle.gd）：异化词条效果 +20%（终焉词条不算）
static func alien_affix_amp_pct(a, is_finale: bool = false) -> int:
	if not links_on() or not a is XActor:
		return 0
	var ef := branch_effect(a, "zhaoxing")
	if ef.is_empty() or (is_finale and bool(ef.get("exclude_finale", true))):
		return 0
	return int(ef.get("amp_pct", 0))


## 劫印（留 2K runewords.gd）：生效符文之语「数」段加成 +50%（×1.5，例 +15% → +22%）
static func runeword_num_amp_pct(a) -> int:
	if not links_on() or not a is XActor:
		return 0
	return int(branch_effect(a, "jieyin").get("amp_pct", 0))


static func runeword_num_scaled_pct(a, base_pct: int) -> int:
	if not links_on() or not a is XActor:
		return base_pct
	return scale_int_pct(base_pct, runeword_num_amp_pct(a))


## 涤尘（留 3C battle_logic.gd 回合末）：回合结束 15% 几率自身去 1 个可清除减益
static func turn_end_cleanse_pct(a) -> int:
	if not links_on() or not a is XActor:
		return 0
	return int(branch_effect(a, "dichen").get("chance_pct", 0))


## 映元（留 3C battle_logic.gd／tianqi_elements.gd）：打中本层弱点系回复自己最大魔法 3%
static func weak_hit_mp_pct(a) -> int:
	if not links_on() or not a is XActor:
		return 0
	return int(branch_effect(a, "yingyuan").get("mmp_pct", 0))


## 回澜（留 3C damage.gd／battler.gd）：自己给出的治疗、护盾 +6%
static func heal_shield_out_pct(a) -> int:
	if not links_on() or not a is XActor:
		return 0
	return int(branch_effect(a, "huilan").get("out_pct", 0))


## 积沙（留 3C battler.gd／tianqi_affix_battle.gd）：技能消耗 −6%
static func skill_cost_pct(a) -> int:
	if not links_on() or not a is XActor:
		return 0
	return int(branch_effect(a, "jisha").get("cost_pct", 0))


## 逆鳞（留 3C tianqi_rewards.gd）：骑士遗物的代价减三成（−30%）
static func relic_cost_reduce_pct(a) -> int:
	if not links_on() or not a is XActor:
		return 0
	return int(branch_effect(a, "nilin").get("cost_reduce_pct", 0))


## 第 k 境的境底某一条效果（立到 k 才有）；没有返回空
static func _effect(a, key: String) -> Dictionary:
	if not a is XActor or not on():
		return {}
	for k in range(0, XTianqiBrand.realm(a) + 1):
		var b := _base(k)
		if b.has(key):
			return {"value": b[key], "realm": k}
	return {}


## 不染：被上有害状态（不含战斗不能）的几率乘数
static func state_rate(b, id: int) -> float:
	if id == 1 or not XSmartAI.harmful_state(id):
		return 1.0
	return debuff_rate(b)


## 不染：减益不中的那一份（能力减益直接用；有害状态经 state_rate）
static func debuff_rate(b) -> float:
	var e := _effect(b, "debuff_resist")
	return 1.0 - int(e.value) / 100.0 if not e.is_empty() else 1.0


## 砥柱：战斗里生命低于 below% 时受到的生命回复 ×(1＋up%)（XTianqiBrand.heal 在各线削减、虚不受补之后调）
static func heal(b, amount: float) -> float:
	if amount <= 0.0:
		return amount
	var e := _effect(b, "low_heal")
	if e.is_empty():
		return amount
	if b.hp * 100.0 < b.mhp * float(e.value.get("below", 50)):
		return floorf(amount * (100.0 + float(e.value.get("up", 15))) / 100.0)
	return amount


## 迎劫：一下打来的生命伤害超过最大生命 over% 的部分少受 cut%（只在战斗里、打到我方角色）
static func big_hit(logic, t, value: float) -> float:
	if value <= 0.0 or XTianqiBrand.fight(logic).is_empty():
		return value
	var e := _effect(t, "big_hit")
	if e.is_empty():
		return value
	var line: float = t.mhp * float(e.value.get("over", 50)) / 100.0
	if value <= line:
		return value
	return value - floorf((value - line) * float(e.value.get("cut", 30)) / 100.0)


## 逆命（T514 核 P1-1 返修）：分两步。execute_hp_damage 里只记「这一下真的掉了血」（note_hit：伤害为正、生命确实减少）；
## 这一击结算完、弹字和扣血统计都定了之后（apply 末尾、horseman_strike 末尾），after_hit 再判：每场一次，
## 人还活着、生命在三成以下，就用独立的回复（logic.gain_hp，走资源回复、照吃各线削减和砥柱）回最大生命 heal%。
## 治疗、护盾全挡、没掉血的一下不记，不会误耗掉这一次；不留那 1 点血。
static func note_hit(logic, t, value: float, hp_before: float) -> void:
	if value <= 0.0 or not t is XActor or float(t.hp) >= hp_before:
		return
	var c := XTianqiBrand.fight(logic)
	if c.is_empty() or _effect(t, "rally").is_empty():
		return
	if not c.has(RALLY_HIT):
		c[RALLY_HIT] = []
	if not c[RALLY_HIT].has(t):
		c[RALLY_HIT].append(t)


static func after_hit(logic) -> void:
	var c := XTianqiBrand.fight(logic)
	if c.is_empty() or c.get(RALLY_HIT, []).is_empty():
		return
	var hit: Array = c[RALLY_HIT]
	c[RALLY_HIT] = []
	if not c.has(RALLY):
		c[RALLY] = {}
	for t in hit:
		var e := _effect(t, "rally")
		if e.is_empty() or c[RALLY].has(t) or not logic.actors.has(t) or not t.is_alive() or t.hp <= 0.0:
			continue
		if t.hp * 100.0 >= t.mhp * float(e.value.get("below", 30)):
			continue
		c[RALLY][t] = true
		logic.gain_hp(t, floorf(t.mhp * float(e.value.get("heal", 20)) / 100.0))


# ---- 换支（闭关菜单）----

## 换支的价：没选过免费；否则 swap_price_units 场钱（跟最高到达层走）
static func price(s: XState, a, r: int) -> int:
	if not picked(a, r):
		return 0
	return XTianqiMoney.price(s, float(data().get("swap_price_units", 10)))


## 能不能在这里改分支：稿「在大厅闭关处花钱换……战斗里、里副本里不能换」（养成线 v0.3 第三节第 5 条）。
## 主菜单「真气」在塔层、副本、里副本也能打开，所以按地点拦：只在方桌大厅、不在副本里（T514 核 P1-2）。
## 只拦「换」：这一段还没选过的第一次选是「破境时当场选」（稿同条），心魔可能在别处打，照放
static func may_choose(s: XState, a, r: int) -> bool:
	return not picked(a, r) or can_change(s)



static func can_change(s: XState) -> bool:
	return s != null and int(s.map_id) == XTianqi.HALL_MAP and not XDungeon.inside(s)


## 选／换：成功返回 ""，否则返回提示
static func choose(s: XState, a, r: int, key: String) -> String:
	if not on(s) or not a is XActor or r < 1 or r > XTianqiBrand.realm(a):
		return "—"
	if not may_choose(s, a, r):
		return TEXT_HALL_ONLY
	var b := _find(r, key)
	if b.is_empty() or bool(b.get("hidden", false)):
		return "—"
	if picked(a, r) and str(_store(a)[str(r)]) == key:
		return ""
	var cost := price(s, a, r)
	if cost > 0 and int(s.gold) < cost:
		return TEXT_POOR % [_unit(), cost]
	if cost > 0:
		s.gain_gold(-cost)
	var d := XZhenqi.data(a)
	if not d.get(KEY) is Dictionary:
		d[KEY] = {}
	d[KEY][str(r)] = key
	a.param_mark_dirty()
	XZhenqi.refresh_rewards(a)
	return ""


static func _unit() -> String:
	return str(XDB.system().get("currencyUnit", ""))


## 一支的属性说明：「魔防+3%、生命+3%」／换伤支「伤害+3%、承伤+3%」
static func describe(b: Dictionary) -> String:
	if bool(b.get("trade", false)):
		var t := _trade_row(str(b.get("name", "")))
		return TEXT_TRADE % [roundi(float(t.get("damage", 0)) * 100), roundi(float(t.get("taken", 0)) * 100)]
	var each := int(data().get("branch_pct", 3))
	return "、".join(Array(b.get("params", [])).map(func(k): return TEXT_PARAM % [PARAM_CN[int(PARAM.get(str(k), 0))], each]))


static func picked_count(a) -> int:
	var n := 0
	for r in range(1, XTianqiBrand.realm(a) + 1):
		if picked(a, r):
			n += 1
	return n


## 闭关菜单：这个人各段的分支一览（立到哪段列到哪段）
static func page(s: XState, a) -> Dictionary:
	var opts := []
	for r in range(1, XTianqiBrand.realm(a) + 1):
		var b := branch_of(a, r)
		opts.append({"label": "「%s」%s%s" % [XTianqiBrand.stage_name(r), str(b.get("name", "")), "" if picked(a, r) else TEXT_UNPICKED],
			"next": {"page": "branch_pick", "id": a.actor_id, "r": r}})
	opts.append({"label": "返回", "next": {"page": "actor", "id": a.actor_id}})
	return {"lines": [TEXT_HEAD[0] % a.display_name(), TEXT_HEAD[1] % _unit()], "options": opts}


## 闭关菜单：某一段的几支（选了就回到一览）
static func pick_page(s: XState, a, r: int) -> Dictionary:
	if not on(s) or r < 1 or r > XTianqiBrand.realm(a):
		return page(s, a)
	var cur := branch_of(a, r)
	var cost := price(s, a, r)
	var opts := []
	var ok := may_choose(s, a, r)
	for b in branches(r):
		var mine := str(b.get("key", "")) == str(cur.get("key", "")) and picked(a, r)
		# 不在大厅：照样列出几支看属性，点了回到本页（不落到 branch_set）
		var nxt := {"page": "branch_set", "id": a.actor_id, "r": r, "k": str(b.get("key", ""))} if ok else {"page": "branch_pick", "id": a.actor_id, "r": r}
		opts.append({"label": "%s：%s%s" % [str(b.get("name", "")), describe(b), "（当前）" if mine else ""], "next": nxt})
	opts.append({"label": "返回", "next": {"page": "branch", "id": a.actor_id}})
	var tail := TEXT_HALL_ONLY if not ok else (TEXT_COST_PAID % [cost, _unit()] if cost > 0 else TEXT_COST_FREE)
	return {"lines": [TEXT_PICK_HEAD % [a.display_name(), XTianqiBrand.stage_name(r), str(cur.get("name", "")), "" if picked(a, r) else TEXT_UNPICKED], tail], "options": opts}


static func set_page(s: XState, a, r: int, key: String) -> Dictionary:
	var msg := choose(s, a, r, key)
	if msg == "":
		return {"lines": [TEXT_DONE % [a.display_name(), XTianqiBrand.stage_name(r), str(_find(r, key).get("name", ""))]], "options": [], "next": {"page": "branch", "id": a.actor_id}}
	return {"lines": [msg], "options": [], "next": {"page": "branch_pick", "id": a.actor_id, "r": r}}
