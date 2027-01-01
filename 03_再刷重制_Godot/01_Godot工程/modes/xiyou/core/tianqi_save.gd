class_name XTianqiSave
extends RefCounted
## 【cc·未经审查】天启篇存档门面（架构二第五节「存档门面」；方案见 cc/save-rng-facade 交付单）。flags.tianqi 的分区登记、默认值、版本与迁移。
##
## 规矩（车道须知短表「存档字段写哪」的目标写法）：
## - 新存档字段放 flags.tianqi.<分区> 一个字典里，先在下面 SECTIONS 登记一行（版本、归谁）；根上的散键只认 ROOT_KEYS，
##   计数类认 COUNTER_KEYS；flags 顶层归天启篇的认 OUTSIDE_KEYS。没登记的键 07_开发环境/天启篇存档登记.py 会报。
## - 取分区一律 section(s, 名)：缺了按默认建、记现行版本；缺键按默认补（_fill，逐行直呼各模块的补法）。
##   只想看「有没有」（有没有账就是判断条件的，如招牌掉落「没账不新建」）用 peek(s, 名)，不建。
## - 分区不在读档时一次建全：用到时才建（lazy）。读档只给已经存在的分区跑迁移。
## - 版本：一般分区记在 flags.tianqi.v[名]；登记了 vkey 的分区（五条悟 gojo_adv_v、难度被动 no_diff_passive）沿用模块原来的
##   标记键存版本，门面只是统一读写和一处看全（versions）——不搬标记，开关回退时模块旧写法照样认。
## - 读档后入口：after_load(s)，挂在 XState.from_dict 末尾（to_dict→from_dict 的测试也走得到）。按 SECTIONS 次序，
##   对已存在的分区「档里版本 < 现行版本」就跑迁移，跑完记现行版本；关了开关的模块跑它的反迁移（revert）。幂等，读两次和读一次一样。
##   难度被动的剥／补仍在 XState.sync_difficulty_after_load（要在角色能力刷新之前），门面只登记它的版本。
##   要存档原文或存档位的（五条悟试炼现场还原、星辰仓库取出事务）留在 XSave._load_data。
## - 装备上的键登记在 GEAR_KEYS：copy＝false 的在复制装备（魔冠重发、云裳发货、仓库原版复制）时由 strip_on_copy 去掉。
## 开关（O-452）：ENABLED＝false 时 after_load 不跑迁移、section 不记版本（各模块取分区时照旧就地补，结果相同）。

static var ENABLED := true

const VKEY := "v"

## 分区登记：名 → {v 现行版本, owner 归谁, vkey 版本存在哪个键（缺省记在 v[名]）, keys 归这个分区的根上散键（老键，不搬）}
## 次序就是 after_load 的迁移次序。迁移 v0→v1 一律就是「缺键按默认补」，结果与各模块原来的就地补逐键相同。
const SECTIONS := {
	"war": {"v": 1, "owner": "XTianqiLine"},
	"famine": {"v": 1, "owner": "XTianqiLine"},
	"plague": {"v": 1, "owner": "XTianqiLine"},
	"death": {"v": 1, "owner": "XTianqiLine"},
	"famine_prologue": {"v": 1, "owner": "XTianqiFamineLine", "array": true},
	"summit": {"v": 1, "owner": "XTianqiSummit"},
	"weak_clear": {"v": 1, "owner": "XTianqiWeakClear"},
	"rewards": {"v": 1, "owner": "XTianqiRewards"},
	"qiyin": {"v": 1, "owner": "XTianqiQiyin"},
	"drop": {"v": 1, "owner": "XTianqiDrop"},
	"elements": {"v": 1, "owner": "XTianqiElements"},
	"money": {"v": 1, "owner": "XTianqiMoney"},
	"trumpet": {"v": 1, "owner": "XTianqiTrumpet"},
	"skill_grow": {"v": 1, "owner": "XTianqiSkills"},
	"no_diff_passive": {"v": 1, "owner": "XTianqiNoDiffPassive", "vkey": "no_diff_passive"},
	"gojo": {"v": 3, "owner": "XTianqiGojoTrial", "vkey": "gojo_adv_v", "keys": ["gojo_trials"]},
	"sect_bing": {"v": 1, "owner": "XTianqiSect"},  # 教派包丙（总装合并时补登记）
	"fetters": {"v": 1, "owner": "XTianqiSect", "array": true},  # 教派包乙小小鱼破枷锁：发过的重数
	"sect_xin": {"v": 1, "owner": "XTianqiSect"},  # 教派包辛：31～33 层首杀（kills）、19／25／27 层升华（sublimed），键是层号
	"brand": {"v": 1, "owner": "XTianqiBrand"},  # 烙印首胜表 firsts（稿里叫 brand_firsts）：战斗键 → 打赢时的最高档位（T117）
	"secrets": {"v": 1, "owner": "XTianqiSecrets"},  # 秘籍格已封列表与老存档免费自选（T446 / T013-1b，D274②）
	"jinran": {"v": 1, "owner": "XTianqiJinran"},  # 法宝浸染（T597 J1）：bound 角色号→本命实例号、got 异源首胜键；T598 J2 进 WIRED，读档后 XTianqiJinran.after_load 补绑
	"fukong": {"v": 1, "owner": "XTianqiFukong"},  # 芙空 35 级觉醒路线（T648，T647 核 P3④）：route＝"base"｜"red"｜"alien"，缺键当 "base"；prog／runs＝进阶稀有料攒的点、算过的趟数（T919，XTianqiFukongParts），缺当 0
	"miemiezi": {"v": 1, "owner": "XTianqiMiemiezi"},  # T650 咩咩子：king＝已进阶棘王（T647 核 P3④，原为对象 meta 不进存档）；老档缺当 false
	"welfare": {"v": 1, "owner": "XTianqiWelfare"},
	"workshop": {"v": 1, "owner": "XTianqiWorkshop"},  # T969：黑作坊改投料加工工位槽 slots（Unix 时间戳，换层/存读/重开照走）
	"reid": {"v": 1, "owner": "XTianqiReid"},  # T915 轮回者·里德：start＝起手道 0～5（人道起）
	"skill_affix": {"v": 1, "owner": "XTianqiSkillAffix"},  # T873 技能等级词条：上一场够格的仗打完时的队伍（roster 上场＋助力位、bench 其余入队的），角色号；开关关着不写
	"crown": {"v": 1, "owner": "XDemonCrown"},  # T901 启封头顶本地进度：seq 遭遇序号、drop_seq 掉落序号（不走外部账本；启封没有保底）
	"yunshang": {"v": 1, "owner": "XYunshangOrders"},  # T903 启封云裳订单本地账本：订单、流水、进阶、不朽天丝与已领记录（不走外部账本）
	"weak_affix": {"v": 1, "owner": "XTianqiWeakAffix"},  # T958 D548 弱者专属掉落记录：obtained 是否得过专属、first_pity_given 首杀保底是否已发、guardian_cleared 已首杀守层层号
}
## 已接进门面（section／after_load 管迁移）的分区（no_diff_passive 是 vkey 标记，由 sync_difficulty_after_load 在能力刷新前跑）
const WIRED := [
	"war", "famine", "plague", "death",
	"famine_prologue", "summit", "weak_clear", "rewards",
	"qiyin", "drop", "elements", "money", "trumpet", "skill_grow",
	"gojo", "sect_bing", "fetters", "sect_xin", "brand", "secrets", "jinran", "fukong", "welfare", "workshop", "reid", "skill_affix", "crown", "yunshang", "weak_affix",
]
## 根上的散键（开局写一次或单值）：rules 规则版本、difficulty、lineup、line、draws／offer 抽角色、reincarnate、
## join_gifts 入队赠品已给过的角色号（XTianqi.on_join，T398；老档缺当空）
const ROOT_KEYS := ["rules", "difficulty", "lineup", "line", "draws", "offer", "reincarnate", "join_gifts", VKEY]
## 根上的随机计数（随机门面 XTianqi.save_stream 一族，cc/tianqi-seed-fix）：不搬位置，老档缺当 0。
## rng：门面新开的域的计数（R3 起：rng["battle|敌群号"]＝本档打这个敌群几次，XTianqiRandom.battle_key／note_battle），老档缺当空
const COUNTER_KEYS := ["affix_roll_n", "affix_src_n", "src_n", "rng"]
## flags 顶层归天启篇的键（不在 tianqi 区里）：_gojoTrial 进行中的五条悟试炼
const OUTSIDE_KEYS := ["_gojoTrial"]

## 装备字典上的天启篇键：键 → {owner 归谁, copy 复制装备时带不带走}
const GEAR_KEYS := {
	"tianqi_affixes": {"owner": "XTianqiAffixRoll", "copy": true},
	"tianqi_exclusive": {"owner": "XTianqiWeakAffix", "copy": true},  # T958：弱者专属词条 {key}，随装备复制／存读档保留
	"tianqi_prefix": {"owner": "XTianqiAffixRoll", "copy": true},
	"tianqi_desc_base": {"owner": "XTianqiAffixRoll", "copy": true},
	"qiyin": {"owner": "XTianqiQiyinEquip", "copy": true},
	"tq_reward": {"owner": "XTianqiRewards", "copy": true},
	"tq_reforges": {"owner": "XTianqiMoney", "copy": true},
	"tq_bought": {"owner": "XTianqiDrop", "copy": true},
	"tq_buy_price": {"owner": "XTianqiDrop", "copy": true},
	"tq_seed_id": {"owner": "XTianqi", "copy": false},  # 随机身份（cc/tianqi-seed-fix）：复制品另拿新号
	"tq_rng_n": {"owner": "XTianqi", "copy": false},  # 装备上的随机计数：复制品从 0 起
	"jinran": {"owner": "XTianqiJinran", "copy": false},  # 法宝浸染（T597 J1）：本命一人一件，复制品不带品阶和词条
	"tq_jinran_wh": {"owner": "XTianqiJinran", "copy": false},  # 法宝浸染（T598 R4）：关开关星级仓库一次性存仓凭条，取出即删、复制不带走
	"tq_robe_affix_v": {"owner": "XTianqiAffixRoll", "copy": true},  # T827（D460）：云裳天衣随机词条迁移版本号（只重出一次，复制／发货带走）
	"tq_robe_star_tq": {"owner": "XTianqiAffixRoll", "copy": true},  # T827（D460）：天启篇天衣存入星级仓库的模式隔离标记（西游档不可见）
	"tq_affix_v": {"owner": "XTianqiAffixRoll", "copy": true},  # T826（D463）：旧存档再动／再释放词条一次性迁移版本号（只换一次，复制带走）
	"tq_affix_bak": {"owner": "XTianqiAffixRoll", "copy": true},  # T826 R1：旧存档再动／再释放词条迁移前原始条目与阶位备份（关开关可完整回退还原）
	"tq_crown_star_tq": {"owner": "XDemonCrown", "copy": true},  # T901：启封头顶存入星级仓库的模式归属标记（与西游档隔离）
	"tq_crown_star_src": {"owner": "XDemonCrown", "copy": false},  # T901：启封头顶存入星级仓库的来源档 orb_seed（取出即删、复制不带走）
}


static func registered(name: String) -> bool:
	return SECTIONS.has(name)


static func wired(name: String) -> bool:
	return ENABLED and WIRED.has(name)


## 这一档算不算天启篇档：门面所有入口统一只认 XTianqi.active（flags.tianqi 是字典且 rules≥1）。
## 西游档里残留的空 tianqi 表（或没有 rules 的）一律当没有，门面不往里写（小A 甲档 P2-1）
static func live(s: XState) -> bool:
	return s != null and XTianqi.active(s)


## 分区是不是数组形（登记了 array: true，如 famine_prologue）
static func is_array(name: String) -> bool:
	return bool(SECTIONS.get(name, {}).get("array", false))


## 分区的空形：数组形分区是 []，其余是 {}
static func _blank(name: String):
	return [] if is_array(name) else {}


## 档里这个值是不是该分区的形状
static func _shaped(name: String, v) -> bool:
	return v is Array if is_array(name) else v is Dictionary


## 天启篇区：天启篇档（XTianqi.active）返回 flags.tianqi 本体；否则返回不落盘的空表
static func root(s: XState) -> Dictionary:
	if live(s):
		return s.flags.tianqi
	return {}


## 只看不建：分区不存在返回 null
static func peek(s: XState, name: String):
	if not live(s):
		return null
	var v = s.flags.tianqi.get(name)
	return v if _shaped(name, v) else null


## 取分区：缺了按默认建并记现行版本，缺键按默认补。返回字典；登记了 array: true 的分区返回数组。
## 非天启篇档（不是 XTianqi.active，含西游档残留的空 tianqi 表）返回不落盘的空分区
static func section(s: XState, name: String):
	assert(SECTIONS.has(name), "XTianqiSave: 未登记的分区 " + name)
	if not live(s):
		var tmp = _blank(name)
		_fill(s, name, tmp, true)
		return tmp
	var tq: Dictionary = s.flags.tianqi
	var made := false
	if not _shaped(name, tq.get(name)):
		tq[name] = _blank(name)
		made = true
	var d = tq[name]
	_fill(s, name, d, made)
	if made and ENABLED and not SECTIONS[name].has("vkey"):
		set_version(s, name, int(SECTIONS[name].v))
	return d


## 档里这个分区的版本（没有记录＝0）
static func version(s: XState, name: String) -> int:
	if not live(s):
		return 0
	var tq: Dictionary = s.flags.tianqi
	var row: Dictionary = SECTIONS.get(name, {})
	if row.has("vkey"):
		return int(tq.get(str(row.vkey), 0))
	var vs = tq.get(VKEY)
	return int(vs.get(name, 0)) if vs is Dictionary else 0


static func set_version(s: XState, name: String, v: int) -> void:
	if not live(s):
		return
	var tq: Dictionary = s.flags.tianqi
	var row: Dictionary = SECTIONS.get(name, {})
	if row.has("vkey"):
		tq[str(row.vkey)] = v
		return
	if not tq.get(VKEY) is Dictionary:
		tq[VKEY] = {}
	tq[VKEY][name] = v


## 一处看全：本档各分区 → 版本（只列存在的分区和有标记的）
static func versions(s: XState) -> Dictionary:
	var out := {}
	if not live(s):
		return out
	var tq: Dictionary = s.flags.tianqi
	for name in SECTIONS:
		var row: Dictionary = SECTIONS[name]
		if tq.has(name) or (row.has("vkey") and tq.has(str(row.vkey))):
			out[name] = version(s, name)
	return out


## 唯一的读档后入口（XState.from_dict 末尾）。幂等。先分区迁移，再随机门面补老件随机身份（后者不受 ENABLED 影响，只认 XTianqi.SEED_FROM_SAVE），
## 最后渡鸦灵魂压回（T269：没学 10136 的旧档超 15 万的读档即压回，不等下一次 sync；只认 XTianqiGrowth.on，西游档不动）
static func after_load(s: XState) -> void:
	_migrate(s)
	XTianqiRandom.after_load(s)
	XTianqiGear.sync_element_fabaos(s)
	XTianqiSecrets.migrate_after_load(s)
	XTianqiJinran.after_load(s)  # 法宝浸染（T598 J2）：旧档、开关关→开，队里每人补绑本命（只激活不换装），幂等；开关关着不动
	XTianqiAffixRoll.backfill_yunshang_robes(s)  # T827（D460）：天启档老天衣按 _yunUid 确定性重出词条一次（西游档／关开关不动）
	XTianqiAffixRoll.migrate_legacy_action_affixes(s)  # T826（D463）：旧档再动／再释放词条一次性迁移（合规留新值、不合规同层替换；西游档不动）
	XTianqiQiyinEquip.refresh_zhige(s)  # T838：止戈说明按开关重写（西游档不动，幂等）
	XTianqiBreaker.refresh_desc(s)  # T838：斩风、钝锋说明按开关重写（西游档不动，幂等）
	XTianqiOldSkills.after_load(s)  # T850：已觉醒的鼬补回被原事件忘掉的两招，幂等
	for a in s.actors.values():
		XTianqiSkills.sync_learn(a)  # T1025：等级早过了、触发技能早会了的，读档就补上，不等开战，幂等
	_raven_clamp(s)
	XTianqiSkillLevel.settle(s)  # T887：开关关着时抬过层的，读档补升存满的招，幂等


## 本档手上的全部装备：背包、各人身上、普通仓库（PH_Warehouse）。T838 刷新说明用
static func held_gear(s: XState) -> Array:
	var out: Array = s.gear.duplicate()
	for id in s.actors:
		out.append_array(s.actors[id].raw_equip_list())
	for w in s.warehouses.values():
		var items = w.get("items") if w is Dictionary else null
		if items is Dictionary:
			for list in items.values():
				if list is Array:
					out.append_array(list)
	return out.filter(func(e): return e is Dictionary)


## growth_clamp 读写的是 XState.current（from_dict 在 _become_current 之后才调这里），不是当前档就不动
static func _raven_clamp(s: XState) -> void:
	if s != null and s == XState.current and s.actors.has(XRaven.ACTOR):
		XRaven.growth_clamp(s.actors[XRaven.ACTOR])


static func _migrate(s: XState) -> void:
	if not ENABLED or not live(s):
		return
	var tq: Dictionary = s.flags.tianqi
	for name in SECTIONS:
		if not WIRED.has(name):
			continue
		match name:
			"gojo":
				XTianqiGojoTrial.migrate(s)  # 自带版本（vkey）、档型判断和关开关反迁移；以前在 XSave._load_data
			"jinran":
				if XTianqiJinran.on(s) and _shaped(name, tq.get(name)) and version(s, name) < int(SECTIONS[name].v):
					_fill(s, name, tq[name], false)
					set_version(s, name, int(SECTIONS[name].v))
			_:
				if _shaped(name, tq.get(name)) and version(s, name) < int(SECTIONS[name].v):
					_fill(s, name, tq[name], false)
					set_version(s, name, int(SECTIONS[name].v))


## 缺键按默认补（逐行直呼各模块；结果与模块原来的就地补逐键相同）。made＝这个分区是刚建的空表
static func _fill(s: XState, name: String, d, made: bool) -> void:
	match name:
		"war", "famine", "plague", "death":
			XTianqiLine.fill(d)
		"rewards":
			XTianqiRewards.fill(d)
		"qiyin":
			XTianqiQiyin.fill(s, d)
		"drop":
			XTianqiDrop.fill(s, d, made)
		"elements":
			XTianqiElements.fill(s, d, made)
		"trumpet":
			XTianqiTrumpet.fill(d)
		"secrets":
			XTianqiSecrets.fill(d)
		"jinran":
			XTianqiJinran.fill(d)
		"fukong":
			XTianqiFukong.fill(d)
		"welfare":
			XTianqiWelfare.fill(d)
		"workshop":
			XTianqiWorkshop.fill(d)
		"reid":
			XTianqiReid.fill(d)
		"skill_affix":
			XTianqiSkillAffix.fill(d)
		"crown":
			XDemonCrown.fill_tq_section(d)
		"yunshang":
			XYunshangOrders.fill_tq_section(s, d)
		"weak_affix":
			XTianqiWeakAffix.fill(d)


## 复制装备时去掉 copy＝false 的键（复制品另拿随机身份）
static func strip_on_copy(item) -> void:
	if not item is Dictionary:
		return
	for k in GEAR_KEYS:
		if not bool(GEAR_KEYS[k].copy):
			item.erase(k)


## 切档／回标题统一清理天启篇一侧的派生缓存与运行态（由 XState.reset_save_caches 调用，T948）。
## 只清内存派生表与暂存状态，不重解析静态 JSON，耗时 < 0.2ms；发行包经 发行空壳.py 自动变为 pass。
static func reset_runtime_caches() -> void:
	# 技能／状态／装备／功法／掉落派生视图缓存
	XTianqiSkills._recs.clear()
	XTianqiSkills._state_recs.clear()
	XTianqiSkills._gear_cache.clear()
	XTianqiSkills._actor_trait_cache.clear()
	XTianqiSkills._new_recs.clear()
	XTianqiSkills._new_state_recs.clear()
	XTianqiSkills._novice_cache.clear()
	XTianqiSkills._gear_if.clear()
	XTianqiSkills._force_cut.clear()
	XTianqiSkills._mains.clear()
	XTianqiSkills._cur_skill = 0
	XTianqiSkills.foe_view = false
	XTianqiSkills.counter_depth = 0
	XTianqiSecrets._view_cache.clear()
	XTianqiDrop._pool.clear()
	XTianqiDrop._pool_common.clear()
	XTianqiDrop._pool_v10.clear()
	XTianqiDrop._slot_cache.clear()
	XTianqiDrop._best_rate.clear()
	XTianqiDrop._best_non_sure_rate.clear()
	XTianqiGear._drop_pool.clear()
	XTianqiGear._eff_cache.clear()
	XTianqiGear._views.clear()
	XTianqiGear._efabao_recs.clear()
	XTianqiGear._efabao_views.clear()
	XTianqiGear._elem_amp_views.clear()
	XTianqiGear._xiandao_armor_rec.clear()
	XTianqiGear._xiandao_state_rec.clear()
	XTianqiGear._xiandao_views.clear()
	XTianqiAttackLine._mag.clear()
	XTianqiAttackLine._elem.clear()
	XTianqiStateTip.clear_cache()
	XTianqiBuffType.clear_cache()
	XTianqiFukong.clear_cache()
	XTianqiFukong._temp.clear()
	XTianqiFukong._pending_counters.clear()
	XTianqiFukong._opened.clear()
	XTianqiReid._d.clear()
	XTianqiReid._class_cache.clear()
	XTianqiReid._actor_cache.clear()
	XTianqiReid._armor_cache.clear()
	XTianqiSuitFixed._state_648_cache.clear()
	XTianqiElements._recs.clear()
	XTianqiElements._synthetic.clear()
	XTianqiGeneralBooks._recs.clear()
	XTianqiGeneralBooks._state_recs.clear()
	XTianqiAbyssSix._recs.clear()
	XTianqiCombat._boss_troop_ids.clear()
	XTianqiCombat._boss_memo.clear()
	XTianqiGearCard._state_text_memo.clear()
	XTianqiGearCard._spbst_memo.clear()
	# 选招缓存与跨档运行态／待结标记
	XTianqiEnemyAI.note_decision(null, null, [])
	XTianqiMaSpar.running = false
	XTianqiQiyin.set_current("")
	XTianqiBrand.pending_event = {}
	XTianqi._pending = []
	XTianqiEnemyLine.fight_end()
	XTianqiEnemyLine._last_fight = {}
	XTianqiGojoTrial._pending = 0
	XTianqiHorsemen._pending = ""
	XTianqiHorsemen._pending_mode = "body"
	XTianqiWarAlien._pending = ""
	XTianqiFamineAlien._pending = ""
	XTianqiPlagueAlien._pending = ""
	XTianqiDeathAlien._pending = ""
	XTianqiQiyinRule._pending = {}
	XTianqiQiyinDragonRun._pending = {}
	XTianqiSummit.reset()
	XTianqiUnlock.fight = {}
	XTianqiZhengdaoWipe._pending = {}
	XTianqiWeakClear._tracking = false
	XTianqiWeakClear._seen = {}
	XTianqiWeakClear._state = null
	XTianqiSkillText._risen = []
	XTianqiTitles.clear_pending()
	XTianqiWorkshop.reset_clock()


## 战斗中插播回放（XBattleReplay.replay）前后快照／还原天启篇侧活跃战斗上下文（T948 P3-2；发行空壳返回 {}／pass）。
static func snapshot_battle_context() -> Dictionary:
	return {
		"cur_skill": XTianqiSkills._cur_skill,
		"foe_view": XTianqiSkills.foe_view,
		"counter_depth": XTianqiSkills.counter_depth,
		"ai_user": XTianqiEnemyAI._decided_user,
		"ai_skill": XTianqiEnemyAI._decided_skill_id,
		"enemy_line": XTianqiEnemyLine._fight.duplicate(true),
		"enemy_line_last": XTianqiEnemyLine._last_fight.duplicate(true),
		"summit": [XTianqiSummit._at, XTianqiSummit._pending, XTianqiSummit._rechallenge, XTianqiSummit._last],
		"unlock_fight": XTianqiUnlock.fight.duplicate(true),
		"weak_tracking": XTianqiWeakClear._tracking,
		"weak_seen": XTianqiWeakClear._seen.duplicate(),
		"weak_state": XTianqiWeakClear._state,
		"brand_pending": XTianqiBrand.pending_event.duplicate(true),
		"fukong_temp": XTianqiFukong._temp.duplicate(),
		"fukong_counters": XTianqiFukong._pending_counters.duplicate(),
		"fukong_opened": XTianqiFukong._opened.duplicate(),
		"qiyin": XTianqiQiyin.current(),
		"ma_spar": XTianqiMaSpar.running,
		"titles_pending": XTianqiTitles._pending.duplicate(),
		"skill_risen": XTianqiSkillText._risen.duplicate(true),
	}


static func restore_battle_context(ctx: Dictionary) -> void:
	if ctx.is_empty():
		return
	XTianqiSkills._cur_skill = int(ctx.get("cur_skill", 0))
	XTianqiSkills.foe_view = bool(ctx.get("foe_view", false))
	XTianqiSkills.counter_depth = int(ctx.get("counter_depth", 0))
	XTianqiEnemyAI._decided_user = ctx.get("ai_user")
	XTianqiEnemyAI._decided_skill_id = int(ctx.get("ai_skill", -1))
	XTianqiEnemyLine._fight = ctx.get("enemy_line", {})
	XTianqiEnemyLine._last_fight = ctx.get("enemy_line_last", {})
	var sm: Array = ctx.get("summit", [0, "", 0, ""])
	XTianqiSummit.enter(int(sm[0]))
	XTianqiSummit._pending = str(sm[1])
	XTianqiSummit._rechallenge = int(sm[2])
	XTianqiSummit._last = str(sm[3])
	XTianqiUnlock.fight = ctx.get("unlock_fight", {})
	XTianqiWeakClear._tracking = bool(ctx.get("weak_tracking", false))
	XTianqiWeakClear._seen = ctx.get("weak_seen", {})
	XTianqiWeakClear._state = ctx.get("weak_state")
	XTianqiBrand.pending_event = ctx.get("brand_pending", {})
	XTianqiFukong._temp = ctx.get("fukong_temp", {})
	XTianqiFukong._pending_counters = ctx.get("fukong_counters", [])
	XTianqiFukong._opened = ctx.get("fukong_opened", {})
	XTianqiQiyin.set_current(str(ctx.get("qiyin", "")))
	XTianqiMaSpar.running = bool(ctx.get("ma_spar", false))
	XTianqiTitles._pending = (ctx.get("titles_pending", []) as Array).duplicate()
	XTianqiSkillText._risen = (ctx.get("skill_risen", []) as Array).duplicate(true)
