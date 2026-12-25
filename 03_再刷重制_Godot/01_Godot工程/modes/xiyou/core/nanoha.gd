class_name XNanoha
extends RefCounted
## 【cc·悟空·未经审查】108 奈叶共享击杀（js/codex/runtime/installNanohaSharedKillRuntime.js）：
## - Game_Action.apply 包装：行动者是出战队伍里别的角色、奈叶学会并肩适应 10168 与适应 5683 且活着、也在出战队伍里时，
##   打中（isHit）一个 apply 前还活着的敌人，就记进本次行动的目标表（同一目标只记一次）；
## - BattleManager.endAction 包装（原 endAction 之后）：目标表里每个已死的敌人给奈叶 CodexNanohaAdapt(nanoha, 0.5)（v0.62.03 起；v0.28 是 addParam(0,10)、addParam(1,30)）。
## 奈叶自己的击杀不走这里（actorId===108 排除），由状态 1768 Conclude 给。
## 目标表挂在本次行动的 Game_Action 上：追击、反击等另建的行动不算；重制只在 act／强制行动的 execute 期间开表（begin／end_execute）。
## 读档补学 10168（ensureLearned）是给旧存档的，重制不迁移 MV 旧存档、新局按职业 1 级习得，不移植。
## 参照：mv_oracle/nanoha_kill_probe.cjs（tests/fixtures/nanoha_kill_oracle.json），专项 tests/xiyou_nanoha.gd。

const ACTOR := 108
const SHARED := 10168
const ADAPT := 5683
## 魔法领域（技能 5682 的 StartPushState1774）：状态 1774 的 <Custom Battle Effect> 预约公共事件 2478（全队按奈叶等级加 1792～1799）
const DOMAIN_STATE := 1774
## O-183（Kyo 11-05「死内容做活」）：原版 dsPassiveSkill 在 startBattle 跑完开战效果之后才加被动状态，领域的开战块从不触发，
## 说明写的全员加成玩家永远拿不到。重制在开战被动状态加完后补跑一次领域的开战块，预约的 2478 排在 1320 之后跑（不顶掉 1320）。
## false 回到原版（不补跑）。
static var DOMAIN_LIVE := true
## T774（奈叶三阶进阶开场卡）：三阶「魔力运用」5700 开战挂状态 1771 已预约 CE2479（奈叶领域刷新 → 调 CE2478），
## 不再经 battle_ce_after 重复排第二遍 CE2478（省掉一整遍全队 40 次状态移除＋重挂）。仅西游档生效，false 回退。
static var DOMAIN_DEDUP := true
const DOMAIN_CE := 2478
const DOMAIN_REFRESH_CE := 2479


## eligibleNanoha(subject)：在战斗中、行动者是出战的别的角色时返回奈叶，否则 null
static func eligible(subject) -> XActor:
	if not subject is XActor or subject.actor_id == ACTOR or XState.current == null:
		return null
	var n: XActor = XState.current.actors.get(ACTOR)
	if n == null or not n.skill_ids.has(SHARED) or not n.skill_ids.has(ADAPT) or not n.is_alive():
		return null
	var members: Array = XState.current.battle_members()
	return n if members.has(n) and members.has(subject) else null


## 【cc·哪吒·未经审查】newsrc3：window.CodexNanohaAdapt(a, share)（v0.62.03 适应成长软上限，状态 1768 Conclude 调用）。
## 累计次数 n 前 2000 次每次 +10 生命、+30 魔法；之后乘 2000/n；队友击杀 share＝0.5。
## 次数第一次用时按已得魔法加值（_paramPlus[1]）÷30 取整估算，存档 flags["codexNanohaAdapt"]{"角色ID": n}（原版挂在 Game_Actor._codexNanohaAdapt）。
const ADAPT_FLAG := "codexNanohaAdapt"

static func adapt(a: XActor, share: float = 1.0) -> void:
	var s := XState.current
	if a == null or s == null:
		return
	if share == 0.0:
		share = 1.0  # 原版 Number(share)||1
	var book: Dictionary = s.flags.get(ADAPT_FLAG, {})
	var key := str(a.actor_id)
	if not book.has(key):
		book[key] = maxf(0.0, floorf(XParamPlus.bonus(a, 1) / 30.0))
	var n := maxf(0.0, float(book[key]))
	if _growth(s, a):
		book[key] = n + growth_add(s, a, n, share)
		s.flags[ADAPT_FLAG] = book
		a.param_mark_dirty()  # 层数的生命魔法由 XTianqiGrowth.param_flat 现算，改了次数要自己刷新面板
		return
	var f := (1.0 if n < 2000.0 else 2000.0 / n) * share
	a.add_param(0, 10.0 * f)
	a.add_param(1, 30.0 * f)
	book[key] = n + share
	s.flags[ADAPT_FLAG] = book


## ---- 天启篇无限成长（T257，稿 天启篇_无限成长_v0.4 3.2、第八节卡②第 1、4 条；Kyo D216 Q6 乙）----
## 只在天启篇、XTianqiGrowth 开着、是表里那一位（108）时走；关掉回原版逐次公式。
## - 基础段（表里 base＝2000 次）以内照原版每次 +10 生命、+30 魔法（走 add_param 的旧口子）。
## - 过了基础段不再调 add_param：层数给的最大生命、最大魔法由 XTianqiGrowth.param_flat 平加（接在 actor.gd，不碰 actor_modules.gd）。
##   超出的次数过 floor_ok，不过就不记。
## - 跨 base 的那一下拆开：比如 1999.5 次时亲手打倒一个，前半次照旧补满基础段（+5 生命、+15 魔法），后半次过 floor_ok 才记。
## 地雷（稿 3.2 第 6 条）：被动「凤霞」（魔法上限一成算进魔攻）现在没实装；它读面板最大魔法，平加挡不住，实装时表里的 Y 要重标。
static func _growth(s: XState, a: XActor) -> bool:
	return XTianqiGrowth.on(s) and int(a.actor_id) == int(XTianqiGrowth.actor_row(XTianqiGrowth.NANOHA).get("actor", ACTOR))


## 这一次（share 次）实际记进次数多少；基础段内的部分顺手照原版加生命魔法
static func growth_add(s: XState, a: XActor, n: float, share: float) -> float:
	var base := float(XTianqiGrowth.actor_row(XTianqiGrowth.NANOHA).get("base", 2000))
	var free := clampf(base - n, 0.0, share)
	if free > 0.0:
		a.add_param(0, 10.0 * free)
		a.add_param(1, 30.0 * free)
	if free >= share or XTianqiGrowth.floor_ok(s, XRaceBattle.active_logic()):
		return share
	return free


## 本次行动开表（startAction 之后的 execute 之前）
static func begin(logic) -> void:
	logic.nanoha_frame = {"open": true, "targets": []}


## execute 结束：之后的追击、反击、追加段另建 Game_Action，不再记
static func end_execute(logic) -> void:
	logic.nanoha_frame.open = false


## apply 包装：live 是 apply 前目标是不是活着的敌人
static func applied(logic, u, t, live: bool, r: Dictionary) -> void:
	var f: Dictionary = logic.nanoha_frame
	if not live or not bool(f.get("open", false)) or eligible(u) == null:
		return
	if bool(r.get("missed", false)) or bool(r.get("evaded", false)):
		return
	if not f.targets.has(t):
		f.targets.append(t)


## ADAPT_V062＝true（默认，O-287）：跟 v0.62.03 起的 CodexNanohaAdapt(nanoha, 0.5)，队友击杀给一半、计入适应软上限与累计次数；
## false 回到 v0.28 的固定 +10 最大生命／+30 最大魔法（不计次数）。
static var ADAPT_V062 := true


## endAction 包装（原 endAction 之后）：subject 是 BattleManager._subject
static func finish(logic, subject) -> void:
	var f: Dictionary = logic.nanoha_frame
	logic.nanoha_frame = {}
	if f.is_empty() or f.targets.is_empty():
		return
	var n := eligible(subject)
	if n == null:
		return
	for e in f.targets:
		if e != null and e.is_dead():
			if ADAPT_V062:
				adapt(n, 0.5)  # v0.62.03 起 CodexNanohaAdapt(nanoha, 0.5)：队友击杀给一半、计入同一软上限（newsrc4）
			else:
				n.add_param(0, 10.0)  # v0.28：固定 +10／+30
				n.add_param(1, 30.0)


## ---- 二期①：大招 5703～5709 的自定义 MP 消耗与伤害后多段（参照 mv_oracle/nanoha3_probe.cjs，tests/fixtures/nanoha3_oracle.json）----
## 转换器把 <Custom MP Cost> 翻成 mpCostCurrentRate／costHitPer、<Post-Damage Eval> 翻成 postDamageCostRepeat（只认完整形状）。
## 费用本身在 battle_logic._skill_cost；这里管 _costmp（原版挂在行动者上，付费那次 skillMpCost 按付前 MP 写）与补段。
## Bailong_NaiyeACS_FastSettlement：总段数超 512 时只留 96 段（桌面）逐段 gainHp＋弹字，其余同值尾段合成一次扣血（不走 gainHp 包装），伤害记录按 ⌊每段⌋×段数补。
const ACS_EXACT := 512
const ACS_VISIBLE := 96


## paySkillCost 里那次 skillMpCost：_costmp＝⌊付前 MP×比例/每段⌋
static func note_cost(u, skill: Dictionary) -> void:
	if skill.has("mpCostCurrentRate") and u is Object:
		u.set_meta("costmp", floori(u.mp * float(skill.mpCostCurrentRate) / float(skill.get("costHitPer", 2000))))


## applyPostDamageEval：_costmp>0 时再 target.gainHp(-value)＋弹字 _costmp-1 次；value 是进 executeHpDamage 之前的值（Boss 输出等包装在里层，不乘）
static func post_damage(logic, u, t: XBattler, skill: Dictionary, value: float, r: Dictionary) -> void:
	if not bool(skill.get("postDamageCostRepeat", false)):
		return
	var hits := int(u.get_meta("costmp", 0))
	if hits <= 1:
		return
	var extra := hits - 1
	var fast := hits > ACS_EXACT and t is XEnemy and value > 0.0 and value == floorf(value)
	var shown := mini(extra, ACS_VISIBLE - 1) if fast else extra
	var popups: Array = r.get("extra", []).duplicate()
	var ctx: XResourceContext = logic._action_resources
	var xiyou_only: bool = logic.state != null and not XTianqi.active(logic.state)
	var was_light := ctx.light
	if xiyou_only:
		ctx.light = LIGHT_EXTRA  # T730 A1：补段不拍快照（只做西游档）
	var extra_cap := popup_extra_cap(logic.state)
	var cap := extra_cap if extra_cap >= 0 else popups.size() + shown  # T730 B1（D319）：西游档每目标连首段最多 96 个数字（首段 1＋extra 95，与后置附伤共用上限）
	var left := shown
	while left > 0:
		var plan := _batch_plan(logic, ctx, t, value, left)
		var k: int = plan[0]
		if k >= 2:
			# T730 A3：k 下同值补段合成一次扣血；中间没有任何一下会改变护盾、死活或包装的取值，逐段与合批按位结果相同
			ctx.gain(t, "hp", -float(plan[1]))
			ctx.result(t).hpDamage = value  # 结果槽照逐段时最后一下写的值（gain 写的是 -shown = +value）
			for i in mini(k, maxi(0, cap - popups.size())):
				popups.append(value)
			var rec := float(r.get("record_hp", 0.0))
			var per := floorf(value)
			for _i in k:
				rec += per  # 按逐段顺序累加，保证高值浮点舍入与逐段逐位一致
			r.record_hp = rec
			left -= k
			continue
		var amount := t.absorb_shield(value)  # ShieldSystem gainHp 包装：护盾先吸收、击穿后减半
		ctx.gain(t, "hp", -amount)
		if popups.size() < cap:
			popups.append(amount)
		r.record_hp = float(r.get("record_hp", 0.0)) + floorf(maxf(0.0, amount))
		left -= 1
	if fast and extra > shown:
		var tail := extra - shown
		ctx.gain(t, "hp", -value * tail)
		r.record_hp = float(r.get("record_hp", 0.0)) + floorf(value) * tail
	ctx.light = was_light
	r.extra = popups


## ---- T730（Kyo 12-06「奈叶技能段数太多了会导致游戏卡顿」）：补段合批、补段不拍快照、补段弹字限量 ----
## 西游档奈叶按付前 MP 每个目标补到 511 段时，全体 8 敌约 4000 下 gainHp 挤在一帧里算（本机 0.8 秒），之后数字一帧一个排约 8 秒。
## BATCH_EXTRA（A3）：下面守卫全过时，连续 k 下补段合成一次 gain(−合计扣血)；任一条不满足就照旧一下一下走。
##   守卫保证逐段时每一下进 gainHp 链都原样通过（没有护盾、护盾账本、谷雨临时事件、异化敌人／生命关系／阻断、Boss 输出放大、天启篇包装），
##   且这 k 下里目标不会倒下：活着时只合到打不死的那一下之前（倒下那一下单独走，死亡、复活照原样结算）；
##   已倒下（阵亡、生命 0）之后的补段每一下都只是把生命压到负数再夹回 0，合成一次结果相同。
##   对超 2^53 大血量怪物（西游后期 Boss／木桩 1e16～1e20），验证同一二进制指数区间内单步浮点舍入步长不变，按实际单步步长×k 合并，
##   保证与逐段减法按位一致。对照专项 tests/xiyou_nanoha_batch.gd 锁逐段与合批一致。
## LIGHT_EXTRA（A1）：补段那几下结算日志不拍 before／after 快照（XResourceContext.light）。
## POPUP_CAP（B1，Kyo D319）：每个目标连首段最多显示 96 个数字（首段 1＋补段 95，跟原版超 512 段的 ACS 一样），超出的照扣不弹。
## 三个都是 false＝回到逐段、带快照、全弹。
static var BATCH_EXTRA := true
static var LIGHT_EXTRA := true
static var POPUP_CAP := true


## T730 B1（D319）：西游档单次命中每目标的 r.extra 显示上限（首段 1＋extra 95＝96 个 HP 数字）；
## 非西游档或 POPUP_CAP 关闭时返回 -1（不限）。奈叶补段与后置附加伤害（轮回困难 user_param_damage、智识 1450 等）共用同一上限。
static func popup_extra_cap(state: XState = null) -> int:
	var s: XState = state if state != null else XState.current
	if POPUP_CAP and s != null and not XTianqi.active(s):
		return ACS_VISIBLE - 1
	return -1


static func append_extra_popup(r: Dictionary, amount: float, state: XState = null) -> void:
	var popups: Array = r.get("extra", []).duplicate()
	var cap := popup_extra_cap(state)
	if cap >= 0 and popups.size() >= cap:
		return
	popups.append(amount)
	r.extra = popups


## 这一步可以合成一次的 [段数 k, 合计扣血值]（k==0 表示这一下照旧逐段）
static func _batch_plan(logic, ctx: XResourceContext, t: XBattler, value: float, left: int) -> Array:
	if not BATCH_EXTRA or left < 2 or not t is XEnemy or value <= 0.0 or value != floorf(value):
		return [0, 0.0]
	if logic.state == null or XTianqi.active(logic.state):
		return [0, 0.0]  # 只做西游档（天启篇补段已关）
	if ctx.preview or not ctx.error.is_empty() or not ctx.supported(t).is_empty():
		return [0, 0.0]
	if t.shield > 0.0 or not XShieldLedger._list(t).is_empty():
		return [0, 0.0]  # 护盾、护盾账本每一下都会变
	var enemy := t as XEnemy
	if XGuyu.would_isolate() or not enemy.alien.is_empty() or t.has_meta("xalien_life") or t.has_meta("xalien_protector") or XAlienBattle.frame_blocks_hp(t):
		return [0, 0.0]  # 谷雨代命临时事件、异化敌人（镜骸记账／蜕壳等）或异化生命关系／阻断都逐段走
	if XAlienBattle.frame_outgoing(value) != value or ctx.boss_output.loss_value(t, "hp", value) != value:
		return [0, 0.0]  # 异化／Boss 输出放大带取整，逐段与合批不等
	if t.state_ids.has(1) and t.hp == 0.0 and not enemy.hidden:
		var dead_total := value * left
		if not is_finite(dead_total) or XAlienBattle.frame_outgoing(dead_total) != dead_total or ctx.boss_output.loss_value(t, "hp", dead_total) != dead_total:
			return [0, 0.0]
		return [left, dead_total]  # 已挂阵亡、生命 0：之后每一下都夹回 0
	if not t.is_alive() or t.hp <= 0.0 or t.hp > t.mhp:
		return [0, 0.0]  # 超上限时首下会夹回 mhp，逐段走
	var hp0 := t.hp
	if hp0 <= 9007199254740991.0 and hp0 != floorf(hp0):
		return [0, 0.0]  # 小数生命逐段走，防浮点尾数舍入差异
	var hp1 := hp0 - value
	var step := hp0 - hp1
	if step == 0.0:
		return [left, value]  # 极大血量下每步都被浮点吞掉（不扣血、不 refresh），调一次 -value 即等价
	var hp2 := hp1 - value
	if hp1 - hp2 != step:
		return [0, 0.0]  # 处于半 ULP 奇偶交替或跨 2^n 边界，逐段走一步即过边界
	var k := mini(left, int(ceilf(hp0 / step)) - 1)  # 打不死的最多下数：step×k < 当前生命
	while k > 0 and step * k >= hp0:
		k -= 1  # 除法舍入兜底
	while k >= 2:
		var dmg := step * k
		var hp_end := hp0 - dmg
		var same_ulp := hp0 <= 9007199254740991.0 or (hp_end - (hp_end - value) == step and (hp_end - value) - ((hp_end - value) - value) == step)
		if is_finite(dmg) and hp_end > 0.0 and hp0 - hp_end == dmg and same_ulp \
				and XAlienBattle.frame_outgoing(dmg) == dmg and ctx.boss_output.loss_value(t, "hp", dmg) == dmg:
			return [k, dmg]
		k /= 2  # 若跨越 2^n 指数边界，折半先合批边界前的段，边界那下逐段过后再合批余段
	return [0, 0.0]


# ---- 魔法领域做活（O-183） ----
## XBattleLogic._start_battle_effects 里、_battle_start_states 之后（资源上下文还在）：出战成员身上有领域 1774 的，补跑它的开战块；
## 预约的公共事件先记在 logic 上，等 setup 末尾预约完 1320 再排到它后面（domain_queue）
static func domain_start(logic, resources: XResourceContext) -> void:
	if logic.has_meta("nanoha_domain_ce"):
		logic.remove_meta("nanoha_domain_ce")
	if not DOMAIN_LIVE or resources == null or logic.state == null:
		return
	var before := XStateEffects.take_reserves()  # 别的开战预约已由调用方取走；保险起见先取出、跑完再放回
	for b in logic.state.members():
		for st in b.states():
			if int(st.id) == DOMAIN_STATE:
				var ctx := resources.state_context(b)
				ctx.execute = XStateEffects._execution_requested(b, ctx)
				XStateEffects.run_one("battle", b, st, ctx)
	var ids := XStateEffects.take_reserves()
	XStateEffects._reserves.append_array(before)
	if DOMAIN_DEDUP and not XTianqi.active(logic.state) and (before.has(DOMAIN_REFRESH_CE) or before.has(DOMAIN_CE)):
		ids = ids.filter(func(cid): return int(cid) != DOMAIN_CE)
	if not ids.is_empty():
		logic.set_meta("nanoha_domain_ce", ids)

## setup 末尾、预约 1320 之后：领域预约的公共事件排进「当前预约跑完再跑」的队列
static func domain_queue(logic) -> void:
	if not logic.has_meta("nanoha_domain_ce"):
		return
	for id in logic.get_meta("nanoha_domain_ce"):
		XBattleCommonEvent.reserve_after(logic, int(id))
	logic.remove_meta("nanoha_domain_ce")


# ---- 自动战斗／挂机放小魔炮（玩家 11-16 报：挂机按顺序放技能时奈叶放不出小魔炮） ----
## O-545（优化登记）：小魔炮 5692 本身只预约公共事件 2483 弹「魔炮选择」六选一（凰霞风暴／厄临星爆 × 30／60／90%）。
## 原版智能 AI 关着、挂机顺序表排了 5692 时照表放（XdRs_HangUp makeAction），挂机中也弹六选一等玩家点，人不在就停在选单上。
## true＝自动行动（挂机、自动战斗按钮）不放 5692 本身，直接放一档：凰霞风暴 30%（5703，全体、只花当前魔法三成，留蓝给下一轮）；
## 放不了（天启篇冷却、魔法不够）退到厄临星爆 30%（5706）；都放不了按挂机原规则普通攻击，不卡选单。
## 智能 AI 开着时不走这里（原版 Codex_SmartBattleAI 就在六档里按估分挑，见 XSmartAI.cannon_options）。手动放 5692 照旧弹六选一。
## false＝照原版放 5692（挂机里弹选单）
static var AUTO_CANNON := true
const AUTO_TIERS := [5703, 5706]


## 自动行动要放 5692 时换成的那一档；都放不了返回空
static func auto_tier(logic, a: XActor) -> Dictionary:
	for id in AUTO_TIERS:
		var sk := XDB.rec("Skills", id)
		if not sk.is_empty() and logic.can_use(a, sk):
			return sk
	return {}


# ---- 启封姿态（T912，设计稿 天启篇_全角色技能重构_v0.3 108 号） ----
## 技能行 nanoha：star＝星煌（最大生命 −30%，全队魔法领域六维 +5%→+10%）、phoenix＝凤霞·解放（魔法上限的一成算进魔攻），两个姿态只能开一个；
## clear＝穹极（瞬发，不占姿态）：清自身减益，缺了魔法领域的队友补回来。
## 原版三招走计数器状态 1769／1772／1775／1776 和公共事件 2478／2482（备注「每层 +1」、层数按面板算），启封一律不挂不跑。
const STAR := 1776  # 姿态标记，不带属性；全队（含奈叶）的六维 +10% 是 DOMAIN_STAR（T927 起魔法过半也用这一条）
const STAR_COST := 1789  # 最大生命 −30%；「全力全開」5699 免疫这一条
const PHOENIX := 1769
const DOMAIN_TQ := 10818
const DOMAIN_STAR := 10882
static var PHOENIX_RATE := 0.1  # 10% 还是 5% 待全员重量定（T890），量数台直接改这里
## T927 设计稿补两条：
## 当前魔法高于 50% 时领域也是 +10%。和星煌任一满足就用 DOMAIN_STAR，都满足也只有这一条；每回合开始判一次，放姿态、穹极和换人时重判。
static var DOMAIN_MP := 0.5  # 量数台改成 2.0＝这条不生效
## 魔力强化 5702：凤霞效果 ×1.2（乘在 PHOENIX_RATE 上，底数另定时跟着变）；穹极再给其他在场队友各清 1 个减益。
const POWER := 5702
const POWER_PHOENIX := 1.2


static func phoenix_rate(a) -> float:
	return PHOENIX_RATE * (POWER_PHOENIX if a.skill_ids.has(POWER) else 1.0)


## 领域现在该不该是 +10%
static func domain_high(u: XActor) -> bool:
	return u.state_ids.has(STAR) or u.mp > u.mmp * DOMAIN_MP


static func stance(logic, u, skill: Dictionary) -> void:
	if not (u is XActor) or not u.is_alive():
		return
	match str(XTianqiSkills.spec(int(skill.get("id", 0))).get("nanoha", "")):
		"star":
			u.remove_state(PHOENIX)
			u.add_state(STAR)  # 只是姿态标记；六维 +10% 全在 DOMAIN_STAR 上，没学魔法领域就没有
			if not XTianqiSkills.owns(u, 5699):  # 「全力全開」：星煌不扣生命（add_state 不看免疫，自己判）
				u.add_state(STAR_COST)
		"phoenix":
			u.remove_state(STAR)
			u.remove_state(STAR_COST)
			u.add_state(PHOENIX)
		"clear":
			for i in u.state_ids.size():  # 最多清「现在身上有几个状态」次：移除时又挂回来的也不会转不出来
				if XTianqiSuits.cleanse_one_debuff(logic, u) <= 0:
					break
			if u.skill_ids.has(POWER):
				for m in XTianqiBrand.filter_team(logic, u, logic.actors):  # 不合群（T902）：超线队友不清。每人只试一次：移不掉的、常驻的由 cleanse_one_debuff 跳过
					if m != u and m.is_alive():
						XTianqiSuits.cleanse_one_debuff(logic, m)
		_:
			return
	domain_sync(logic, u)


## 按奈叶现在开没开星煌、当前魔法过没过一半，把在场的人的魔法领域换成对应的一条；没学魔法领域的不给。
## 领域带 <Permanent>，倒下也留着，所以倒下的人身上有领域的一样要换，不然复活后带着旧的一条；倒下又没有领域的不补。
## 不合群（T902）：超线队友升不到 +10%（星煌、魔法过半都一样）、穹极也补不到，只留身上原有的那份 +5%（10818）；
## 升到 10882 之后才超线的，下一次重判（每回合开始、放姿态、换人）撤掉 10882 并退回 10818。
## give＝false：只换已有的，不给没有的人补（换人、回合开始用）
static func domain_sync(logic, u: XActor, give := true) -> void:
	var want := 0
	if u.skill_ids.has(5682):
		want = DOMAIN_STAR if domain_high(u) else DOMAIN_TQ
	var allow := XTianqiBrand.filter_team(logic, u, logic.actors)
	for m in logic.actors:
		var ok := allow.has(m)
		var mine := DOMAIN_TQ if want == DOMAIN_STAR and not ok else want
		var had := false
		for id in [DOMAIN_TQ, DOMAIN_STAR]:
			if m.state_ids.has(id):
				had = true
				if id != mine:
					m.remove_state(id)
		if mine > 0 and not m.state_ids.has(mine) and (had or give and ok and m.is_alive()):
			m.add_state(mine)


## 战斗中换人之后：换上来的人可能带着离场前的旧领域；奈叶自己换上来时，开战标签会再给全队挂一次普通领域，和星煌那条叠在一起
static func on_swap(logic) -> void:
	domain_resync(logic)


## 每回合开始、排行动顺序之前：魔法过没过一半重判一次，只换已有的领域
static func turn_begin(logic) -> void:
	domain_resync(logic)


static func domain_resync(logic) -> void:
	if not XTianqiSkills.cards_on() or not XTianqiSkills.spec(5694).has("nanoha"):
		return
	for m in logic.state.members():
		if m.actor_id == ACTOR:
			domain_sync(logic, m, false)


## 魔攻平加：凤霞姿态下面板最大魔法的一成，学了魔力强化再 ×1.2（XActor.param_before_alien 夹值之前加；种族祝福的放大由 XTianqiGrowth.unrace 退掉）
static func param_flat(a, i: int) -> float:
	if i != 4 or int(a.actor_id) != ACTOR or not a.state_ids.has(PHOENIX) or not XTianqiSkills.cards_on() or not XTianqiSkills.spec(5689).has("nanoha"):
		return 0.0
	return floorf(a.param(1) * phoenix_rate(a))


## 身经百战 5685（设计稿：保留为被动，魔攻和魔防各取两者的平均）：原版每次行动把双防之和的一半加进双攻、双攻之和的一半加进双防。
## 接在 XActor.param_before_alien 各层百分比之后、平加之前；凤霞的一成魔法不参加平均
static func param_mean(a, i: int, v: float) -> float:
	if (i != 4 and i != 5) or int(a.actor_id) != ACTOR or not a.skill_ids.has(5685) or not XTianqiSkills.cards_on() \
			or not XTianqiSkills.spec(5685).has("nanoha"):
		return v
	return (v + a.param_stack(9 - i)) / 2.0


## 智能选招：已经开着一个姿态就不再切（两招估分一样，会每回合来回换）。穹极没有估分，智能选招不会主动放
static func ai_skip(a, skill: Dictionary) -> bool:
	if not (a is XActor) or int(a.actor_id) != ACTOR or not XTianqiSkills.cards_on():
		return false
	match str(XTianqiSkills.spec(int(skill.get("id", 0))).get("nanoha", "")):
		"star", "phoenix":
			return a.state_ids.has(STAR) or a.state_ids.has(PHOENIX)
	return false
