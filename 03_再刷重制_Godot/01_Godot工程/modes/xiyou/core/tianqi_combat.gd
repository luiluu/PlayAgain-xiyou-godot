class_name XTianqiCombat
extends RefCounted
## 【cc·天启篇·未经审查】天启篇第三批：把五档难度与档位数值表（XTianqiBalance）接进战斗。只对天启篇存档（XTianqi.active）生效，原版档不变。
##
## 怎么接（数值重构方案第三～六节、天启篇数值测算）：
## - 基准：五档在数值上都按「艰险」跑，艰险借原版「普通」难度（Vitsuno 难度 3：敌人能力倍率、普通难度被动、难度适应），
##   开局见 XTianqi.opening_commands（XTianqi.UNIFIED_LEGACY）。原版各难度自带的倍率（敌人血量 ×75～×750、结算伤害 ×3／×1.5、难度适应 ×5）
##   彼此差得太远，不叠在新表上。
## - 敌人：在基准倍率上再乘表里本档的敌人血量（mhp）、敌人攻击（atk、mat）；其余能力照基准。
## - 我方出伤：档位出伤（读攻击者档位）、本档我方伤害系数、上场弱者协力、助力位光环，四项各成一个乘区，只乘一次；只算角色打出的伤害。
## - 我方承伤：档位承伤（读目标档位）、上场弱者协力承伤，只算打到角色身上的伤害。
## - 治疗、吸收不乘。
## 开关（O-278）：ENABLED＝false 回到第二批的做法（五档各借一档原版难度、伤害不读档位表）。

static var ENABLED := true


## 这份存档按天启篇数值跑
static func on(s = null) -> bool:
	if s == null:
		s = XState.current
	return ENABLED and XTianqi.active(s)


## 天启篇常驻战斗规则（balance_table.json 的 combat_rules：暴击率 ＋50%、战斗中敏捷 ×0.8，伤害加成总账期二从「难度被动等价」挪来，数不变）
static func combat_rule(key: String, fallback := 0.0) -> float:
	var t = XTianqiBalance.data().get("combat_rules", {})
	return float(t.get(key, fallback)) if t is Dictionary else fallback


## 本档数值行（XTianqiBalance.difficulty 拍平的一行）；不是天启篇存档为空
static func row(s = null) -> Dictionary:
	if s == null:
		s = XState.current
	if not on(s):
		return {}
	return XTianqiBalance.difficulty(str(s.flags.tianqi.get("difficulty", "")))


# ---- 敌人 ----

## 敌人倍率的基准难度号：本档开局借的原版难度（XTianqi.legacy_of）
static func base_legacy(s = null) -> int:
	if s == null:
		s = XState.current
	return XTianqi.legacy_of(str(s.flags.tianqi.get("difficulty", "")))

## 敌人八项能力倍率（mhp, mmp, atk, def, mat, mdf, agi, luk）。天启篇：基准难度的倍率，mhp 乘敌人血量，atk、mat 乘敌人攻击；否则照原版传进来的难度。
## 基准难度跟本档开局借的原版难度走（XTianqi.legacy_of）：UNIFIED_LEGACY 开着时五档都是普通，关掉时各档借各自的原版难度，
## 和开局一致，两个开关能各自回退（审查 79 P3-1）。
static func enemy_rates(difficulty: int, s = null) -> Array:
	if s == null:
		s = XState.current
	var r := row(s)
	if r.is_empty():
		return XEnemy.difficulty_rates(difficulty)
	var out := XEnemy.difficulty_rates(base_legacy(s))
	var dt := dungeon_tier(s)
	out[0] = float(out[0]) * float(r.enemy_hp) * float(dt.get("enemy_hp", 1.0)) * XTianqiNoX6.hp_unit(s)  # 去全队 ×6：敌人生命同缩 1/6（O-470）
	out[2] = float(out[2]) * float(r.enemy_atk) * float(dt.get("enemy_atk", 1.0))
	out[4] = float(out[4]) * float(r.enemy_atk) * float(dt.get("enemy_atk", 1.0))
	var fw := XTianqiOpeningFold.folded_warehouse_rate(s)
	if fw != 1.0:  # T996 E5：六围（及 MP）把原仓库倍率 ×2 直接写入最终值，不再现场乘；生命不乘（随双承伤 2→1 同步 ÷2）
		for i in range(1, 8):
			out[i] = float(out[i]) * fw
	return out


## 开关（O-411，Kyo 11-13「副本档位也跟着变强」）：true＝副本里敌人血量、攻击再乘副本档系数（balance_table 的 dungeon_tiers，draft）；
## false＝副本里和塔里一样只看本档难度
static var DUNGEON_TIER := true


## 在副本里时本副本所选档（变量 450）的系数 {enemy_hp, enemy_atk}；不在副本、开关关着为空
static func dungeon_tier(s: XState) -> Dictionary:
	if not DUNGEON_TIER or s == null or not XDungeon.inside(s):
		return {}
	return XTianqiBalance.dungeon_tier(int(s.variable(XDungeon.VAR_TIER)))


# ---- 我方 ----

## 出战栏上场格（前 4 格）里的弱者人数。直接读出战栏，不走 battle_members（那里每次都整理队伍，伤害结算里调太重）。
static func field_weak_count(s: XState) -> int:
	var n := 0
	for i in mini(XTianqi.FIGHTERS, s.battle_slots.size()):
		var id := int(s.battle_slots[i])
		if id > 0 and s.party.has(id) and XTianqiSkills.is_weak(id, true):  # 弱者协力按名单（成长型角色按名单档算）
			n += 1
	return n


static func has_helper(s: XState) -> bool:
	return s.battle_slots.size() > XTianqi.HELPER_SLOT and int(s.battle_slots[XTianqi.HELPER_SLOT]) > 0 \
		and s.party.has(int(s.battle_slots[XTianqi.HELPER_SLOT]))


static func _is_party_actor(x, s: XState) -> bool:
	return x != null and x.is_actor() and x is XActor and s.party.has(int((x as XActor).actor_id))


## 角色打出的伤害要乘的倍率（档位出伤 × 我方伤害 × 弱者协力 × 助力位光环）；返回 {mult, tier, party, assist, aura}
static func dealt_parts(a, s = null) -> Dictionary:
	if s == null:
		s = XState.current
	var r := row(s)
	if r.is_empty() or not _is_party_actor(a, s):
		return {"mult": 1.0}
	var tier := XTianqiBalance.tier_damage_mult(XTianqiSkills.battle_tier(a, s))
	var party := float(r.party_damage)
	var assist := 1.0 + float(XTianqiBalance.assist_bonus(field_weak_count(s)).damage_dealt)
	var aura := 1.0 + (XTianqiBalance.assist_slot_aura() if has_helper(s) else 0.0)
	var scale := XTianqiMoney.scale_dealt_mult(s)  # 天平「酒」
	var k := XTianqiBase.k_for(a, s)  # 期四 K「天启注视」（总开关关着 1）
	return {"mult": tier * party * assist * aura * scale * k, "tier": tier, "party": party, "assist": assist, "aura": aura, "scale": scale, "k": k}


## 打到角色身上的伤害要乘的倍率（档位承伤 × 弱者协力承伤）
static func taken_parts(b, s = null) -> Dictionary:
	if s == null:
		s = XState.current
	if row(s).is_empty() or not _is_party_actor(b, s):
		return {"mult": 1.0}
	var tier := XTianqiBalance.tier_taken_mult(XTianqiSkills.battle_tier(b, s))
	var assist := 1.0 + float(XTianqiBalance.assist_bonus(field_weak_count(s)).damage_taken)
	var scale := XTianqiMoney.scale_taken_mult(s)  # 天平「油」
	return {"mult": maxf(0.0, tier * assist * scale), "tier": tier, "assist": assist, "scale": scale}


## 伤害结算用：攻击者 a 打目标 b 的天启篇倍率（出伤 × 承伤）。不是天启篇存档恒 1。
static func damage_mult(a, b) -> float:
	var s := XState.current
	if not on(s):
		return 1.0
	var ff := XTianqiNoX6.actor_dmg_heal_mult(a, b) if (a is XActor and b is XActor) else 1.0  # T996：混乱/误伤我方时我方血量没翻倍，折回原倍率
	return float(dealt_parts(a, s).mult) * float(taken_parts(b, s).mult) * XTianqiHorsemen.taken_mult(b) * ff  # 天启四骑士：混子减伤、嘲讽削伤


# ---- 敌人暴击闪避（T285，D237 丙：首领暴击闪避评估 v0.2 第二节丙、第五节草稿卡） ----
## 开关：true＝天启篇敌人闪避、暴击、暴击闪避、魔法闪避（xparam 1～4）里，表上有上限（≥0）的项拆成「底子」和「我方减益」两块，
## 都不再乘仓库倍率（天启篇开局 DCultyL3 的 ×2，D237 丙「去 ×2」）：底子（数据特性＋敌人身上的正值状态特性）按 balance_table 的
## combat_rules.enemy_xparam_cap 夹上限（暴击闪避按层段×难度查表），原值低于上限的照原值；我方减益（负值状态特性）加在夹完的底子上；
## 再扣词条「压制」；最后不低于 0（闪避、暴击、魔法闪避底子本身为负的不抬，留不乘 ×2 的原值）。上限填 -1 的项一律照原路，逐字节不变（r2 P1-1）。
## T397（D242，Kyo 11-22「按难度来调整」）：闪避、暴击、魔法闪避上限按天启篇五档难度各一个整数（表里写成按难度键的整数表）。
## false＝照旧：底子＋减益一起乘仓库倍率，不封顶、不夹 0。西游存档不走这里。
static var ENEMY_XPARAM_CAP := true
## T783（D344，Kyo 12-09）：启封敌人魔法反射 mrf（xparam 5，五档 10/15/20/25/30%）与物理反击 cnt（xparam 6，五档 15/20/25/30/35%）封顶，
## 走与 ENEMY_XPARAM_CAP 相同的去仓库 ×2＋底子封顶链，独立开关；false＝照原路不封顶。西游存档不走这里。
static var ENEMY_CNT_MRF_CAP := true
## T783（D344，Kyo 12-09）：启封敌人对同一次我方行动最多反击 1 次（多段物理招／全体物理招不再被连环反击致死）；false＝回退不限次。西游存档不走这里。
static var COUNTER_ONCE_PER_ACTION := true
## T783（D344，Kyo 12-09）：启封修复 91 一打七（原 0%）、103 黄闪（原 0%）、142 半边天（原 50%）裸基础命中至 95%，
## 避免命中词条与被动加成被 XActor._xparam_now(0) 末尾 0.9 保底吞掉；false＝回退原职业基础命中。西游存档不走这里。
static var ACTOR_BASE_HIT_FIX := true
const BASE_HIT_FIX := {91: 0.95, 103: 0.95, 142: 0.45}
const _CNT_META := "t783_cnt_frame"
## 开关：true＝天启篇里我方打敌人的暴击率改成减法（面板暴击＋critPush − 有效暴击闪避，夹 0～1，对齐指引「暴击率还要减去敌人的暴击闪避」）；
## false＝退回原版乘法 暴击×(1−暴击闪避)。只管目标是敌人的；敌人打我方、我方打我方照旧乘法。
static var SUBTRACTIVE_CEV := true


static func cap_on() -> bool:
	return ENEMY_XPARAM_CAP and on()


## XEnemy.xparam(i) 拦截判据：1～4 归 ENEMY_XPARAM_CAP，5～6（mrf／cnt，T783）归 ENEMY_CNT_MRF_CAP，彼此独立可回退。
static func xparam_capped(e, i: int) -> bool:
	if i >= 1 and i <= 4:
		return cap_on() and xparam_cap_pct(e, i) >= 0
	if i == 5 or i == 6:
		return ENEMY_CNT_MRF_CAP and on() and xparam_cap_pct(e, i) >= 0
	return false


## T783（D344）：启封修复 91／103／142 裸基础命中至 95% 的差值补偿（接在 XActor._xparam_now(0) maxf(0.9, v) 之前）。
static func actor_base_hit_fix(a) -> float:
	if not ACTOR_BASE_HIT_FIX or not on() or not (a is XActor):
		return 0.0
	return float(BASE_HIT_FIX.get(int(a.actor_id), 0.0))


## T783（D344）：一次我方行动最多被敌人反击 1 次——execute 头尾维护行动帧深（嵌套 execute 复用外层帧，不重置已反击标记）。
static func begin_action(battle, u) -> void:
	if battle == null:
		return
	var f = battle.get_meta(_CNT_META) if battle.has_meta(_CNT_META) else null
	if f is Dictionary and int(f.get("depth", 0)) > 0:
		f["depth"] = int(f["depth"]) + 1
	else:
		battle.set_meta(_CNT_META, {"depth": 1, "actor_root": u != null and u.is_actor(), "countered": false})


static func end_action(battle) -> void:
	if battle == null or not battle.has_meta(_CNT_META):
		return
	var f = battle.get_meta(_CNT_META)
	if not (f is Dictionary):
		battle.remove_meta(_CNT_META)
		return
	var d := int(f.get("depth", 0)) - 1
	if d <= 0:
		battle.remove_meta(_CNT_META)
	else:
		f["depth"] = d


## T826 R2（D344）：这次行动到此刻被敌人反击过没有（行动帧开着时读，首放收尾记进再放计划）
static func was_countered(battle) -> bool:
	var f = battle.get_meta(_CNT_META) if battle != null and battle.has_meta(_CNT_META) else null
	return f is Dictionary and bool(f.get("countered", false))


## T826 R2（D344）：再放和首放算同一次行动——开帧时接上首放的「已反击」标记；收尾照常 end_action
static func begin_recast(battle, u, countered: bool) -> void:
	begin_action(battle, u)
	if countered and battle != null and battle.has_meta(_CNT_META):
		battle.get_meta(_CNT_META)["countered"] = true


static func enemy_counter_blocked(battle, u, t) -> bool:
	if not COUNTER_ONCE_PER_ACTION or not on() or battle == null or u == null or t == null:
		return false
	if not u.is_actor() or t.is_actor() or not battle.has_meta(_CNT_META):
		return false
	var f = battle.get_meta(_CNT_META)
	return f is Dictionary and int(f.get("depth", 0)) > 0 and bool(f.get("countered", false))


static func mark_enemy_countered(battle, u, t) -> void:
	if not COUNTER_ONCE_PER_ACTION or not on() or battle == null or u == null or t == null:
		return
	if not u.is_actor() or t.is_actor() or not battle.has_meta(_CNT_META):
		return
	var f = battle.get_meta(_CNT_META)
	if f is Dictionary and int(f.get("depth", 0)) > 0:
		f["countered"] = true


## 开关（T332，D249 乙）：true＝天启篇敌人回合末 HP 再生合计为负（灼伤等百分比掉血）时，hrg 与恢复效果率 rec 都不乘仓库倍率
## （天启篇开局 DCultyL3 的 ×2；原版两处各乘一次，floor(mhp×hrg×rec) 叠成 ×4，灼伤 V −5% 变 −20%，T327）。
## 只改 BattleLogic._regenerate 的负再生这一路：正再生、pdr／mdr、恢复效果对治疗的倍率、面板读的 hrg／rec 都照旧。
## false＝照原版 ×4。西游存档不走这里。
static var DOT_NO_WAREHOUSE := true


static func regen_unscaled() -> bool:
	return DOT_NO_WAREHOUSE and on()


## 开关（T405，D273，Kyo 11-23）：true＝天启篇守层者与首领（普通小怪不封）回合末负 HP 再生（灼伤、中毒、湮灭等）
## 合计每回合最多扣 balance_table.combat_rules.boss_neg_hrg_cap_pct% 最大生命（整数 5＝−5%）；正再生照旧。
## 再生这一路随 T332 正负拆算（regen_unscaled，即 DOT_NO_WAREHOUSE）生效——关 T332 会连带关掉再生封顶（T405 核 P3-2）；T453 的 XExtDot 一路不依赖 T332。false＝都不封顶。西游存档不走这里。
static var BOSS_NEG_HRG_CAP := true


## 【T944】启封唯一的「这只敌人算不算首领」。以后要判首领都调它，别再各自查 boss_difficulty_boss、XEnemy.boss_id（原版血条表只录双首领的第一只）。
## 名单不写死敌人号，从现成数据汇总，任一条成立就算：
## 1. 开战标记：boss_difficulty_boss、四骑士本体／五条悟影子（knight）、鸿钧、七首之龙、七印首领；
## 2. 守层者：楼层表、残血变身后、心魔对齐、马老师切磋（XGuardianRework.guardian_floor）；守层战、替身守层战那场的全部成员（XGuardianRework.TROOPS、XZhenqi.STAND_IN_GUARDIANS，五层狼母）；
## 3. 原版血条表、<boss> 备注、名字前缀（XZhenqi.is_boss_enemy，副本、深渊、工会首领都在这里）；
## 4. enemy_line.json：前缀归在首领以上档的（求道者、剑道争锋、死神觉醒……），floor_by 里写明首领档的敌群（突破战、神兵试炼、副本协会主席）。
## 新加首领没被认到：tests/xiyou_t944_boss_list 会红。只给启封用，调用方自己先判档（on()）
const BOSS_TIERS := ["boss", "unseen", "abyss", "guardian", "outer"]
const BOSS_TAGS := ["远古首领", "DOTABOSS"]  # 肉山：前缀表没收，名字里写明首领（启封改名前后两种写法）
static var _boss_troop_ids := {}
static var _boss_memo := {}


static func is_boss(e) -> bool:
	if not (e is XEnemy):
		return false
	var en := e as XEnemy
	if en.boss_difficulty_boss or bool(en.horseman.get("knight", false)):
		return true
	var rec: Dictionary = en.horseman.get("rec", {})
	if str(rec.get("_ref", "")) in ["hongjun", "dragon"] or bool(rec.get("_qiyin_boss", false)):
		return true
	if not en.horseman.is_empty():
		# 合成怪（骑士援军、心魔、七印……）的敌人号只是借来的外观壳，不拿它查守层表、血条表、敌群表；只看层标记和自己的名字（T945）
		return en.spar_floor > 0 or XGuardianRework.xinmo_floor(en) > 0 or XGuardianRework.transform_floor(en) > 0 or _boss_name(str(rec.get("name", "")))
	if XGuardianRework.guardian_floor(en) > 0:
		return true
	var key := "%d|%s" % [en.enemy_id, str(en.data().get("name", ""))]
	if not _boss_memo.has(key):
		_boss_memo[key] = _boss_by_data(en)
	return _boss_memo[key]


## 开关（T945）：true＝启封里各条首领规则（控制和减益减半、反弹减半、猎首、灰镰加伤、弱抗牌组、自动选靶……）都问 is_boss；
## false＝各处回到自己原来的判定。霸体周期、首领强化仍只认 boss_difficulty_boss，不看这里。西游档一律走原判定
static var BOSS_UNIFIED := true


## 各条首领规则的统一入口：启封档问 is_boss，西游档（或开关关）用调用方原来的判定 legacy
static func boss_or(e, legacy: bool) -> bool:
	return is_boss(e) if BOSS_UNIFIED and e is XEnemy and on() else legacy


## 只看敌人号和名字的那几条（记住结果，回合里会反复问）
static func _boss_by_data(en: XEnemy) -> bool:
	if XEnemy.boss_id(en.enemy_id) or (int(en.data().get("id", 0)) > 0 and XZhenqi.is_boss_enemy(en)):
		return true
	return _boss_name(str(en.data().get("name", ""))) or boss_troop_ids().has(en.enemy_id)


static func _boss_name(name: String) -> bool:
	var prefixes: Dictionary = XTianqiEnemyLine.table().get("prefixes", {})
	for tag in XTianqiEnemyLine._tags(name):
		if BOSS_TAGS.has(tag) or XZhenqi.BOSS_TAGS.has(tag) or str(prefixes.get(tag, "")) in BOSS_TIERS:
			return true
	return false


## 整场都算首领的敌群 → 成员敌人号
static func boss_troop_ids() -> Dictionary:
	if _boss_troop_ids.is_empty():
		var troops: Array = XZhenqi.STAND_IN_GUARDIANS.keys() + XGuardianRework.TROOPS.values()  # 守层战同场的都算：必须一起打死才过关（五层狼母）
		var fb: Dictionary = XTianqiEnemyLine.table().get("floor_by", {})
		for k in ["troops", "breaks"]:
			var rows: Dictionary = fb.get(k, {})
			for t in rows:
				if str(rows[t].get("tier", "")) in BOSS_TIERS:
					troops.append(int(t))
		var trial: Dictionary = fb.get("trial_troops", {})
		if str(trial.get("tier", "")) in BOSS_TIERS:
			troops.append_array(trial.get("troops", []))
		var all: Array = XDB.table("Troops")
		for t in troops:
			if int(t) < all.size() and all[int(t)] is Dictionary:
				for m in all[int(t)].get("members", []):
					_boss_troop_ids[int(m.enemyId)] = true
	return _boss_troop_ids


## 这只敌人吃不吃回合末负 HP 再生封顶：首领吃，普通小怪不吃
static func is_neg_hrg_boss(e) -> bool:
	return is_boss(e)


## 守层者／首领回合末负 HP 再生率上限百分比整数（如 5；不封顶返回 0）。供卡面与状态弹窗同源读取。
static func boss_dot_cap_pct() -> int:
	if not BOSS_NEG_HRG_CAP or not on():
		return 0
	var cr = XTianqiBalance.data().get("combat_rules", {})
	var pct := int(cr.get("boss_neg_hrg_cap_pct", 0)) if cr is Dictionary else 0
	return pct if pct > 0 else 0


## 该状态是否真受首领每回合 5% 持续扣血封顶（与 XEnemy.cap_neg_hrg 和 XExtDot.life_share 同源，不点名状态号）：
## 1) 负 HP 再生（Trait 22, dataId 7 合计 < 0，扣满血的也算）；
## 2) XExtDot 含持有者生命的持续伤害（abs_rescale state_dot 换算为 mhp 百分比，或公式读 b.hp／b.mhp／b.hp_rate）。
## 面板型／叠层毒／元素灼烧／骨毒（a.mhp）均返回 false。
static func state_boss_dot_capped(st: Dictionary) -> bool:
	if st.is_empty() or boss_dot_cap_pct() <= 0:
		return false
	var hrg := 0.0
	for tr in st.get("traits", []):
		if tr is Dictionary and int(tr.get("code", 0)) == 22 and int(tr.get("dataId", 0)) == 7:
			hrg += float(tr.get("value", 0.0))
	if hrg < -1e-9:  # 战斗（XEnemy.cap_neg_hrg）不管多大都夹，扣满血的（1705 伪死亡）也算
		return true
	var d = st.get("dot")
	if d is Dictionary and not bool(d.get("healing", false)):
		var kind := str(d.get("kind", ""))
		if kind not in ["unresolved", "tianqi", "damagedot"]:
			var id := int(st.get("id", 0))
			if XTianqiBase.on():
				var e := XTianqiBase.abs_entry("state_dot", id)
				if not e.is_empty() and str(e.new.get("mode", "")) != "raw" and str(e.new.get("pct_of", "mhp")) == "mhp":
					return true
			if XExtDot._reads_life(d.get("program", {}), false):
				return true
	return false


## T1034：装备的「每次主动治疗 +N」（<Element Amplify 10: +N>）接进启封治疗结算；false＝退回不读。只管启封，西游档恒不读（原版现行版本也不读）。
static var FLAT_HEAL := true


## 这一招给 b 加的固定治疗值（正数；不加时 0）。口径照旧插件 YEP_ElementCore：每段、每个目标各一整份，不吃治疗加成和浮动。
## 只认我方放的 HP 回复招（道具不算）；目标受疗合计低于 100% 时按比例减，高于 100% 不放大。
## 骑士战疫病、盛宴代价这类在扣血回血那一步整笔乘的，这里不重复算。
static func flat_heal(item: Dictionary, a, b, s) -> float:
	if not FLAT_HEAL or not a is XActor or item.has("itypeId") or int(item.get("damage", {}).get("type", 0)) != 3 or not on(s):
		return 0.0
	var n := XDamage._sum_yep(a, "elementAmplifyN", 10, XDamage._yep_objects(a))
	return n * minf(1.0, _heal_taken(item, a, b)) if n > 0.0 else 0.0


## 目标受疗合计：受疗率（含重伤）× 七印代价与满疫 × 三号卷 × 词条受疗 × 异化「节俭」
static func _heal_taken(item: Dictionary, a, b) -> float:
	var m := maxf(0.0, float(b.rec))
	var logic = XAlienBattle.active_logic()
	if XTianqiQiyinEffects._active(logic):
		m *= XTianqiQiyinEffects.heal_taken_mult(logic, b)
	if b is XActor and XTianqiAffixBattle._active(logic):
		m *= 1.0 + XTianqiAffixBattle._pv(b, "heal_received") / 100.0
	for op in XTianqiTrumpet.damage_ops(item, a, b) + XTianqiAlienAffix.damage_ops(item, a, b):  # 这两处对治疗只给目标的受疗倍率
		m *= float(op.value)
	return maxf(0.0, m)


## T952 返修 1＋T963 返修 1：启封里灼烧、中毒这类持续扣血一律按 1 倍算，跟受疗高低脱开（首领每回合 5% 上限用同一个数）。
## 关 HEAL_REC_UNIFY 退回 T952 写法（仅 rec <= 0 按 1 倍）；关 TUNE_T952 或西游档恒原样返回。
static func loss_rec(rec: float) -> float:
	if HEAL_REC_UNIFY and on():
		return 1.0
	return 1.0 if rec <= 0.0 and XTianqiBase.TUNE_T952 and on() else rec


## T963：启封统一回血吃不吃受疗（总开关，只管启封，西游档恒原样返回）。
## true＝按类别统一结算受疗、重伤减疗和正负再生；false＝关闭这些新增结算。重伤的旧状态规则和特性已移除。
static var HEAL_REC_UNIFY := true

## 吃受疗（true）：
## - ally_heal：给别人的治疗（春生、无字、圣咏木槌「三祷」、无声录、里德全队回复）
## - regen_end：回合末或状态结束时回复（心之钢、米拉不灭龙血、月魄剑匣、杰诺「领袖精神」、ExtDot 持续回复、四骑士证道回合末回复）
## - self_cast：放招／反击时自己回（self_heal 五招、咩咩子「破棘灭尽旋·极」、动作脚本 HP +N、铁壁护腕、流萤完全燃烧）
## 不吃受疗（false，原样返回）：
## - drain：吸血、吸取、寄生回血（YEP 吸血、吸取 type 5、词条吸血、里德饿鬼道、咩咩子吸血、芙空异化吸血、元素寄生）
## - kill：击杀回血（词条斩获、死亡线收尸人吸收阵亡者）
## - lethal_save：挡致命／低血保命／复活／反转（苍穹不灭护佑、烙印逆命、芙空异化不死鸟、死亡线替身、五条悟自动反转／怀玉领悟反转）
## - other：非治疗回血（孙权制衡拉平血量、开场 start_recover）
const HEAL_REC_KINDS := {
	"ally_heal": true,
	"regen_end": true,
	"self_cast": true,
	"drain": false,
	"kill": false,
	"lethal_save": false,
	"other": false,
}


## T963 共用回血受疗结算：谁回（target）、回多少（amount）、归哪类（kind）。
## 已经乘过受疗的通路（type 3、效果 11、原生 hrg、催花、嫦娥月华、鬼族残响）各自保留原受疗来源。
## 骑士战的疫病在取整前乘。西游档、扣血及非治疗类别原样返回。
## P1-1：目标是敌人时除掉 warehouse_rate（启封开局 DCultyL3 仓库倍率 ×2 已乘进敌人最大生命，受疗不再叠乘）。
static func heal_amount(target, amount: float, kind: String, s = null) -> float:
	if amount <= 0.0 or target == null or not on(s):
		return amount
	if not bool(HEAL_REC_KINDS.get(kind, false)):
		return amount
	var logic = XTianqiHorsemen.active_logic()
	var plague := XTianqiHorsemen.heal_mult(logic, target) if logic != null and is_same(logic.state, s if s != null else XState.current) else 1.0
	if not HEAL_REC_UNIFY:
		return floorf(amount * plague) if plague != 1.0 else amount
	var rec := maxf(0.0, float(target.rec)) * plague
	if target is XEnemy:
		var w := float((target as XEnemy).warehouse_rate())
		if w > 0.0:
			rec /= w
	return maxf(1.0, floorf(amount * rec + 1e-9)) if rec > 0.0 else 0.0


## T963＋返修 1：启封受疗收口——
## 1) 身上带有受疗 ×0 特性（1385 绝对死亡、1723、1729 等）时真归零，不被受疗装加回正数（traits_pi 是相加的）；
## 2) 否则把会加深的减疗（重伤 53：首回合 −40%、下回合 −30%，再中每次 +10% 封顶 −60%）乘在最后（受疗装加完再乘 1 − 减疗）。
static func rec_value(b, v: float) -> float:
	if not HEAL_REC_UNIFY or not on() or b == null:
		return v
	if b.traits_with_id(XBattler.TRAIT_SPARAM, 2).any(func(t): return float(t.value) <= 0.0):
		return 0.0
	return v * XTianqiSkills.heal_cut_mult(b)


## 守层者／首领回合末负 HP 再生率上限（负数，如 -0.05；不封顶返回 0.0）。
static func boss_neg_hrg_cap(e) -> float:
	if not BOSS_NEG_HRG_CAP or not on() or not is_neg_hrg_boss(e):
		return 0.0
	var pct := boss_dot_cap_pct()
	return -float(pct) / 100.0 if pct > 0 else 0.0


## 这只敌人本回合持续伤害预算（正整数，⌊最大生命×cap%⌋）；不封顶（西游档、开关关、小怪）返回 -1。
static func boss_dot_budget(e) -> float:
	var cap := boss_neg_hrg_cap(e)
	if cap >= 0.0:
		return -1.0
	return floorf(float(e.mhp) * -cap)


const META_DOT_USED := "t453_dot_used"


## 本回合 XExtDot 已花掉的持续伤害预算（正数，HP 值）；未记账或非敌人返回 0.0（供 XEnemy.cap_neg_hrg 前置扣减，T456）。
static func dot_budget_used(e) -> float:
	if not (e is XEnemy) or not e.has_meta(META_DOT_USED):
		return 0.0
	return float(e.get_meta(META_DOT_USED, 0.0))


## T453（D273，Kyo 11-24 事项 45）＋T456＋T944：守层者／首领身上的 XExtDot 持续伤害，按持有者生命算的那一份也算进同一个每回合封顶预算。
## 不靠点名：life（0～1）由 XExtDot.life_share 从换算表和公式认出来，只夹 |value|×life 这一份并记账，其余（按施加者面板算的）照常。
## 分配顺序：同一回合先按 states() 顺序逐条花 XExtDot（谁先跳谁先花，花完为止，后面的这一份扣 0），剩下的才给负再生（XEnemy.cap_neg_hrg）。
## 元素灼烧、寄生、燃霜、灼瞳、裂伤、疫、层数持续伤害（kind＝tianqi）不走这里，不花预算。开关就是 BOSS_NEG_HRG_CAP（不依赖 T332 的 DOT_NO_WAREHOUSE）。
## value：扣血为负；返回夹后的值（≤0）。life 为 0、不是封顶对象原样返回。
static func cap_extdot(e, value: float, life: float) -> float:
	if value >= 0.0 or life <= 0.0 or not (e is XEnemy):
		return value
	var budget := boss_dot_budget(e)
	if budget < 0.0:
		return value
	var used := float(e.get_meta(META_DOT_USED, 0.0))
	var part := minf(-value, ceilf(-value * life - 1e-6))  # 按生命算的那一份（取整数，零头算进来）
	var take := minf(part, maxf(0.0, budget - used))
	e.set_meta(META_DOT_USED, used + take)
	return value + part - take


## 回合末 HP 再生算出 dh 后调：清掉本回合 XExtDot 已用预算账（每回合只用一次）。
## T456：主体预算扣减已前置到 XEnemy.cap_neg_hrg（避免负再生吃掉正再生）；此处仅在 T332 拆算开启（regen_unscaled）且 dh 为负时兜底，
## 关 T332（DOT_NO_WAREHOUSE=false）时按注释只清账、不夹再生。
static func cap_regen_after_dots(e, dh: float) -> float:
	if not (e is XEnemy) or not e.has_meta(META_DOT_USED):
		return dh
	var used := float(e.get_meta(META_DOT_USED, 0.0))
	e.remove_meta(META_DOT_USED)
	if not regen_unscaled():
		return dh
	var budget := boss_dot_budget(e)
	if dh >= 0.0 or budget < 0.0:
		return dh
	return maxf(dh, -maxf(0.0, budget - used))


## 回合初（XExtDot.tick 开头）清账。
static func reset_dot_budget(e) -> void:
	if e is XEnemy and e.has_meta(META_DOT_USED):
		e.remove_meta(META_DOT_USED)


## combat_rules.enemy_xparam_cap 整张表（读不到为空）
static func xparam_cap_table() -> Dictionary:
	var t = XTianqiBalance.data().get("combat_rules", {})
	var c = t.get("enemy_xparam_cap", {}) if t is Dictionary else {}
	return c if c is Dictionary else {}


## 敌人所在层：守层者按敌群定层（鸿钧 34）；骑士、援军、七印里副本、七首之龙 0；别的敌人取楼层缩放时记下的层，再不行取当前地图的层
static func enemy_floor(e) -> int:
	if e is XEnemy and e.spar_floor > 0:  # T880 切磋里的马老师照这一层守层者
		return e.spar_floor
	var f := XGuardianRework.params_floor(e)
	if f > 0 or not e.horseman.is_empty():
		return f
	f = int(e.get_meta(META_KEEP_FLOOR, 0))  # 守层者变身前记下的层（keep_floor）
	if f > 0:
		return f
	f = int(e.get_meta(XGuardianRework.META_FLOOR, 0))
	if f > 0:
		return f
	var s := XState.current
	return XDungeon.fight_floor(s.map_id) if s != null else 0


const META_KEEP_FLOOR := "t285_floor"


## BattleLogic.enemy_transform 换身份前调：守层者（按敌群定层）变成别的敌人号后记住原层（只记一次；不用 XGuardianRework.META_FLOOR，免得动到守层者出伤、减伤那几张表）
static func keep_floor(e) -> void:
	if not cap_on() or e.has_meta(META_KEEP_FLOOR) or not e.horseman.is_empty():
		return
	var f := XGuardianRework.params_floor(e)
	if f > 0:
		e.set_meta(META_KEEP_FLOOR, f)


## 第 i 项底子上限（整数百分比，-1＝不封顶）。暴击闪避：cev_tiers 第一行 max_floor ≥ 所在层的那行，按本档难度取；
## 层数 0（骑士、七印、七首之龙等）按第一行；超过最后一行按最后一行
static func xparam_cap_pct(e, i: int) -> int:
	var t := xparam_cap_table()
	match i:
		1:
			return _diff_cap(t.get("eva", -1))
		2:
			return _diff_cap(t.get("cri", -1))
		4:
			return _diff_cap(t.get("mev", -1))
		5:
			return _diff_cap(t.get("mrf", -1))
		6:
			return _diff_cap(t.get("cnt", -1))
		3:
			var tiers: Array = t.get("cev_tiers", [])
			if tiers.is_empty():
				return -1
			var f := enemy_floor(e)
			var row: Dictionary = tiers[tiers.size() - 1]
			for r in tiers:
				if f <= int(r.get("max_floor", 0)):
					row = r
					break
			return _diff_cap(row.get("cap", -1))
	return -1


## 上限格：整数＝五档一样；按难度键的整数表＝取本档（T397，D242 按难度；缺本档的键取表里最小的）
static func _diff_cap(caps) -> int:
	if caps is Dictionary:
		var s := XState.current
		var key := str(s.flags.tianqi.get("difficulty", "")) if s != null and s.flags.get("tianqi") is Dictionary else ""
		return int(caps.get(key, caps.values().min() if not caps.is_empty() else -1))
	return int(caps)


## 免暴击标记（T285 r3）：敌人身上 set_meta(META_CRIT_IMMUNE, true) 就免暴击。和死亡骑士 crit_immune、七印魔塔 no_crit 一样
## 在 battle_logic.item_cri 最前面拦，不经暴击闪避，所以不受底子封顶（ENEMY_XPARAM_CAP）、减法（SUBTRACTIVE_CEV）影响。
## 用暴击闪避特性（如 +1000%）做免暴击在天启篇不再成立：那是底子，会按层段封顶（D237 丙）。现在只有木桩标尺（c_tier）挂它。
const META_CRIT_IMMUNE := "t285_crit_immune"


static func crit_immune(dt) -> bool:
	return dt != null and dt.has_meta(META_CRIT_IMMUNE) and bool(dt.get_meta(META_CRIT_IMMUNE))


## 天启篇敌人 xparam 1～4（cap_on 时 XEnemy.xparam 调）。base_pct：底子夹完上限后再乘的整数百分比（甚尔五感 50，平时 100）
static func enemy_xparam(e, i: int, base_pct := 100) -> float:
	var parts: Array = e.xparam_parts(i)
	var base: float = float(parts[0])  # 去仓库 ×2（D237 丙，r2 P1-2）：原值低于上限的照原值
	var cap := xparam_cap_pct(e, i)
	if cap >= 0:
		base = minf(base, float(cap) / 100.0)
	if base_pct != 100:
		base = base * float(base_pct) / 100.0
	var v := XTianqiAffixBattle.enemy_xparam(e, i, base + float(parts[1]))  # 天启篇词条「压制」
	return maxf(minf(0.0, base) if i != 3 else 0.0, v)  # 下限 0；闪避、暴击、魔法闪避底子本来就是负的（如 1～9 层小怪闪避 −20%）留原值（不再 ×2），不抬成 0（T397）


## itemCri 里「暴击率 × 目标暴击闪避」那一步（battle_logic.item_cri 调）。rate：攻击方暴击＋critPush。
## 不是天启篇存档（或两个开关都关）时照原版：max(rate,0)×(1−暴击闪避×甚尔系数)
static func crit_after_cev(rate: float, u, skill: Dictionary, dt) -> float:
	var k := XToji.cev_rate(u, skill)
	if not (ENEMY_XPARAM_CAP or SUBTRACTIVE_CEV) or not on():
		return maxf(rate, 0.0) * (1.0 - dt.cev * k)
	var cev: float
	if k < 1.0 and XToji.TIANQI_CEV_HALF and dt is XEnemy and cap_on() and xparam_cap_pct(dt, 3) >= 0:
		cev = (dt as XEnemy).cev_for_toji(int(xparam_cap_table().get("toji_cev_pct", 50)))  # 甚尔五感：底子减半，再扣队友的降暴击闪避
	else:
		cev = dt.cev * k
	if SUBTRACTIVE_CEV and dt is XEnemy:
		return maxf(rate - cev, 0.0) if rate > 0.0 else 0.0  # 攻击方这一项 ≤0 时按 0 算、不再减（installCritFloor 口径，同乘法 0×任何数＝0）：封顶关着时负暴击闪避也不负负得正（r2 P3-1）
	return maxf(rate, 0.0) * (1.0 - cev)


# ---- 附加状态、能力下降几率里的幸运（T1020）----

## 开关：true＝启封里给自己人、自己挂的不看幸运；敌我互挂的，写「必定」或 100% 的不看幸运（只看抗性、免疫、首领减半），写明几率的按「标准幸运」比。
## false＝照原版 1＋幸运差×0.001：20 层起首领幸运几千到上千万，我方减益全归零，敌人的减益乘上几百倍。西游档一律原版
static var DEBUFF_LUCK := true


static func debuff_luck_on(logic) -> bool:
	return DEBUFF_LUCK and on(logic.state)


## 启封里敌我互挂
static func foe_debuff(logic, u, t) -> bool:
	return (u is XActor) != (t is XActor) and debuff_luck_on(logic)


## 一个状态挂到对手身上的总几率（T1020 返修 1）：rate（1＝必定）× 状态有效度 × 幸运倍数，写明几率的再乘该系元素通过率（T891）；免疫为 0。
## 技能效果 21 有自己的一份（还带符文之语的命中加成）；命中被动、行动收尾、装备「命中时」、开场状态、动作序列 ADD STATE 这些直接挂的都问这里。
## 西游档、开关关、自己人之间、没有出手方：原样返回 rate。阵亡不归这里（各条即死自己判）
static func foe_rate(logic, u, t, id: int, rate := 1.0, skill := {}, row := {}) -> float:
	if id == XBattleLogic.DEATH_STATE or u == null or t == null or not foe_debuff(logic, u, t) or XAlienBattle.forced_state(t, id):
		return rate
	if (t.traits_set(XBattler.TRAIT_STATE_RESIST).has(id) or XTianqiRunewordSigs.blocks_state(t, id) or XTianqiSuits.blocks_state(t, id)) and not XTianqiPlagueAlien.forced_state(t, id):
		return 0.0
	var p: float = rate * logic.state_rate(t, id) * debuff_luck(logic, u, t, rate >= 1.0)
	if rate < 1.0 and p > 0.0 and not XBattleLogic.is_item(skill):
		p *= XTianqiElementEffects.old_state_through(logic, u, t, skill, id, row)
	return p


## 同上，直接问挂不挂得上。roll＝调用处已经掷好的 0～1（只用于写明几率的）；不给就在需要时掷一次，必定且没被抗性扣的不掷
static func foe_lands(logic, u, t, id: int, rate := 1.0, skill := {}, row := {}, roll := -1.0) -> bool:
	var p := foe_rate(logic, u, t, id, rate, skill, row)
	if p >= 1.0:
		return true
	if p <= 0.0:
		return false
	return (roll if roll >= 0.0 and rate < 1.0 else logic._float("foe_state")) < p


## 能力下降直接挂到对手身上（不走 add_debuff_effect 的几处）
static func foe_debuff_lands(logic, u, t, pid: int) -> bool:
	if u == null or not foe_debuff(logic, u, t):
		return true
	var p: float = logic.debuff_chance(u, t, pid)
	return p >= 1.0 or (p > 0.0 and logic._float("foe_debuff") < p)


## 写明几率的倍数＝1＋(出手方−目标)÷标准幸运×swing，限在 1±swing。敌人的幸运一律当成这一层的标准幸运，不读面板
static func debuff_luck(logic, u, t, certain: bool) -> float:
	if certain or (u is XActor) == (t is XActor):
		return 1.0
	var std := std_luck(logic)
	var swing := float(_debuff_luck_rule().get("swing_pct", 25)) / 100.0
	var ul: float = u.luk if u is XActor else std
	var tl: float = t.luk if t is XActor else std
	return clampf(1.0 + (ul - tl) / std * swing, 1.0 - swing, 1.0 + swing)


static func _debuff_luck_rule() -> Dictionary:
	return XTianqiBalance.data().get("combat_rules", {}).get("debuff_luck", {})


## 这一场所在层的标准角色幸运：表里只量了几层，中间按直线连，两头取端点。每场算一次
static func std_luck(logic) -> float:
	if logic.has_meta("tq_std_luck") and int(logic.get_meta("tq_std_luck")[0]) == int(logic.troop_id):
		return float(logic.get_meta("tq_std_luck")[1])
	var f := int(XTianqiEnemyLine.floor_info(logic, logic.state).floor)
	var v := std_luck_at(f)
	logic.set_meta("tq_std_luck", [int(logic.troop_id), v])
	return v


static func std_luck_at(f: int) -> float:
	var rows: Array = _debuff_luck_rule().get("std", [])
	var prev: Array = rows[0]
	for r in rows:
		if f <= int(r[0]):
			return float(r[1]) if int(r[0]) == int(prev[0]) else lerpf(float(prev[1]), float(r[1]), float(f - int(prev[0])) / float(int(r[0]) - int(prev[0])))
		prev = r
	return float(prev[1])
