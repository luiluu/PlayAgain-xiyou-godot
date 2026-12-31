class_name XTianqiWeakAffix
extends RefCounted
## 【cc·未经审查】天启篇弱者专属词条：批 0A 规则地基（私密仓 重制设定/天启篇_弱者专属词条设计_v0.3 第二节第 1、2、4（一句）、5、6 条
## ＋ v0.3.1 第二节四条；Kyo D65～D72，D72：先做批 0A，具体词条等基础数值定了再做）。这里只有地基，**一条具体词条都没有**：
## 表 tianqi_data/weak_affix_table.json 的 entries 一律默认关（批 1 起有条目），「可引导」名单是空的，所以开着时战斗结果和没有本模块逐字节一样。
##
## 一、装备与作用域（第 5 条）
##   装备实例上 tianqi_exclusive: {key}；只认武器、副手两格（rules.slots），两格同一条只算一条。
##   生效＝模块开（ENABLED，O-524）＋天启篇档＋（发行另要 XTianqi.RELEASE_OPEN）＋这条开着（entries[key].enabled；T900 起其余词条打开，T910 重做 w48「燃血」后全表打开）＋
##   装的人是本人（entries[key].actor）＋他在场上（logic.actors；助力位没上场不生效）＋活着。
##   每人的库存、格数、标签放在本场 unit 里，换装、离场、倒下、战斗结束都清（unit 每次取都对一遍签名，变了就从零起）。
## 二、根与五类事件（第 2 条）
##   act／_forced_run 各开一根（root_begin／root_end，进出配对，中途没收尾的下一根开始时报警清掉）；根里按阶段记事件类型：
##   主动根 ROOT → 行动执行完后的各种追加 FOLLOW（再释放 RECAST）；行动里的原生反击、反射 COUNTER；本模块代出的专属派生 DERIVED。
##   只有 ROOT 里、根的出手者用根的那一招造成的直接有效命中才记进 hits（四骑士主动技经 horseman_strike 同样记；回合末死期、
##   灼烧、疫病不经这两处，所以不记）；专属派生打到混子不记「这人打过混子」（XTianqiHorsemen.hp_damage 看 in_derived）。
##   次数：每根（take_root）、每自然回合（take_turn，只在回合开始、回合结束清；多动、强制行动、追加都不清）。
## 三、最终受击者（第 1 条＋v0.3.1 第二节第 1 条）
##   只在 execute 的选目标之后、排在四骑士嘲讽、瘟疫挑衅、混子之盾三层之后（三层改过目标就不动）；强制行动、混乱不引导；
##   技能要在「可引导」名单里且是单体对敌（scope 1）。成功后记 guide{guider, orig}：原生掩护对引导者跳过，反射、反击按引导者判（目标就是他）。
##   每一段生效前复查（segment_target，两种多段都经这里）：引导者合法照打；不合法（倒下，或挂着暂不倒下而生命到 0）回原目标并摘标签，
##   原目标也不合法就跳过这一段；不重掷、不改找别人。回原目标时原目标记进收尾结算（finish_targets）。多个引导者取出战栏靠前的。
## 四、首领（第 4 条那一句）：boss_turns（控制向下取半、普通减益向上取半至少 1；幅度不砍）。
## 五、看得见（v0.3.1 第二节第 4 条）：badges（角标文字）、say（战斗日志一行）只留出口，图标和文案交小A。
## 六、掉落（第 5 条末句、D65）：drop_candidates／roll_drop 只给接口，**还没接进掉落**（条目为空时池恒空，接了也不改任何结果）；
##   开第一条时连同可获得兵器交集表、深渊商人指定、重铸保护一起接。
## 七、本人投影（批 1，T018）：表 entries[键].proj 按技能号写换属性、整数倍率、新范围和说明替换；skill_view 给本人复制一份改过的技能，
##   formula 按出手者 proj_of 换属性、乘倍率。批 1：w21 玛莎「御风术」、w17 克洛什「精准击中」，默认关。
## 八、批 2 前四人（T230）：w31 露茜、w23 魔雷老人、w103 波风水门、w3 艾坤的规则在 XTianqiWeakB2（tianqi_weak_b2.gd），start 时 install；
##   这里另给 main_target（这一根的主目标，guide_targets 记）、cut／dmg_pct（这一根伤害整数百分比，formula 读）、处理对象的 root_skill 钩子。
## 具体词条以 register(key, 处理对象) 挂进来：处理对象可有 root_end(logic, frame) -> Array（这一根结算完后出专属派生，派生用 derived_invoke）、
## root_skill(logic, frame, skill)（execute 付费后这一根的那一招）、turn_begin(logic)、turn_end(logic)、badge(logic, b) -> String。

## 开关（O-524）：false＝专属词条在战斗里完全不生效（不引导、不记事件、不派生），装备上的专属只显示灰字
static var ENABLED := true
## T958 掉落开关：false＝新掉落武器不改出弱者专属（已有专属照旧生效和显示）
static var DROP_ENABLED := true

const PATH := "res://modes/xiyou/tianqi_data/weak_affix_table.json"
const ITEM_KEY := "tianqi_exclusive"
const META := "tq_weak_affix"

## 事件类型（v0.3 第二节第 2 条那张表）
const ROOT := "root"
const FOLLOW := "native_follow"
const RECAST := "native_recast"
const COUNTER := "native_counter"
const DERIVED := "derived"

static var _data := {}
static var _load_failed := false
## 具体词条的处理对象：键 → Object（register）
static var _handlers := {}
## 测试注入：在表之外临时加条目、加可引导技能（正式数据只走表）
static var test_entries := {}
static var test_guidable := []


static func data() -> Dictionary:
	if _data.is_empty() and not _load_failed:
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		_data = d if d is Dictionary else {}
		_load_failed = _data.is_empty()
	return _data


static func reload_table(d := {}) -> void:
	XActor.skills_touch()  # T546 R1 P3-1：技能记录读这张表，重载后角色技能表缓存作废
	_data = d
	_load_failed = false


static func rules() -> Dictionary:
	var r = data().get("rules", {})
	return r if r is Dictionary else {}


static func on(s = null) -> bool:
	if not ENABLED:
		return false
	if s == null:
		s = XState.current
	return s != null and XTianqi.active(s) and (XTianqi.RELEASE_OPEN or not ReleaseEntry.is_release())


static func _active(logic) -> bool:
	return logic != null and logic.state != null and on(logic.state)


# ---- 条目、开关 ----

static func entry(key: String) -> Dictionary:
	if test_entries.has(key):
		return test_entries[key]
	var e = data().get("entries", {}).get(key, {})
	return e if e is Dictionary else {}


## 这一条开着没有（按条开关；T900 起除 w48 都开着）
static func enabled(key: String) -> bool:
	var e := entry(key)
	return not e.is_empty() and bool(e.get("enabled", false)) and (WEAK_EXTRA_COST or not e.has("extra_cost"))


static func register(key: String, handler: Object) -> void:
	if handler == null:
		_handlers.erase(key)
	else:
		_handlers[key] = handler


static func guidable(skill) -> bool:
	if not (skill is Dictionary) or int(skill.get("scope", 0)) != 1:
		return false
	if skill.has("tianqi_horseman"):
		return horsemen_permit(skill.tianqi_horseman, "guide")  # 批 0B-3：骑士问登记表
	var id := int(skill.get("id", 0))
	var list: Array = data().get("guidable_skills", [])
	return test_guidable.has(id) or list.has(id) or list.has(float(id))  # JSON 读进来是浮点（T231：Array.has 分 int／float）


# ---- 装备 ----

static func item_key(e) -> String:
	if not (e is Dictionary):
		return ""
	var x = e.get(ITEM_KEY, null)
	return str(x.get("key", "")) if x is Dictionary else ""


## 身上武器、副手的专属键（去重：武器副手带同一条只算一条）
static func keys_of(a) -> Array:
	var out := []
	if not (a is XActor):
		return out
	for i in rules().get("slots", [0, 1]):
		var slot := int(i)
		if slot < a.equips.size():
			var k := item_key(a.equips[slot])
			if k != "" and not out.has(k):
				out.append(k)
	return out


## 这件装备上的专属对这个人生效吗（不看在不在场）：{ok, gray, reason}。说明文字变灰用（D67：只本人生效、文字变灰）
static func text_state(item, a, s = null) -> Dictionary:
	var k := item_key(item)
	if k == "":
		return {"ok": false, "gray": false, "reason": ""}
	var e := entry(k)
	if e.is_empty():
		return {"ok": false, "gray": true, "reason": "unknown"}
	if not on(s) or not enabled(k):
		return {"ok": false, "gray": true, "reason": "off"}
	if not (a is XActor) or int(a.actor_id) != int(e.get("actor", 0)):
		return {"ok": false, "gray": true, "reason": "not_owner"}
	return {"ok": true, "gray": false, "reason": ""}


## 战斗里这个人此刻生效的专属键（本人、在场、活着、开关开着）
static func active_keys(logic, a) -> Array:
	if not _active(logic) or not (a is XActor) or not logic.actors.has(a) or a.is_dead():
		return []
	return keys_of(a).filter(func(k): return enabled(k) and int(entry(k).get("actor", 0)) == int(a.actor_id))


# ---- 本场数据 ----

static func _store(logic) -> Dictionary:
	if not logic.has_meta(META):
		logic.set_meta(META, {"frames": [], "roots": 0, "turn_used": {}, "marks": {}, "units": {}})
	return logic.get_meta(META)


## BattleLogic.setup 末尾：本场数据从零起
static func start(logic) -> void:
	if logic.has_meta(META):
		logic.remove_meta(META)
	cut = {}
	_live = weakref(logic) if _active(logic) else null  # 倒下快照（批 0B-2）认这一场
	XTianqiWeakB2.install()  # 批 2 前四人（T230）的处理对象
	XTianqiWeakStock.install()  # 批 1A 攒放六人（T855）的处理对象
	XTianqiWeakB1B.install()  # 卡 1B 五人（T856）的处理对象
	XTianqiWeakB1C.install()  # 卡 1C 四人（T857）的处理对象
	XTianqiWeakB5A.install()  # 卡 5A 七人（T885）的处理对象
	XTianqiWeakB5B.install()  # 卡 5B 三人（T906）的处理对象
	XTianqiWeakB3B.install()  # 卡 3B 六人（T911）的处理对象
	XTianqiWeakC2B.install()  # 卡 2B 八人（T883）的处理对象
	XTianqiWeakB2A.install()  # 卡 2A 七人（T882）的处理对象
	XTianqiWeakB3A.install()  # 卡 3A 六人（T905）的处理对象
	if _active(logic):
		_store(logic)
	XTianqiWeakB1C.battle_start(logic)  # 至尊宝开战定持印人；要写库存，排在 _store 之后
	XTianqiWeakC2B.battle_start(logic)  # 孙悟空开场元气（T883）
	XTianqiWeakB5A.battle_start(logic)  # 花木兰定打法、小痔痔群归一人（T885）


## BattleLogic.end_battle：库存、格数、标签全清（战斗结束、逃跑都走这里）
static func finish(logic) -> void:
	cut = {}
	_live = null
	XTianqiWeakB1C.battle_end()  # T857
	if logic != null and logic.has_meta(META):
		logic.remove_meta(META)


## 这个人这一场的专属数据（库存、格数、标签放 stock[键] 里）。换装、离场、倒下：签名对不上就从零起
static func unit(logic, a) -> Dictionary:
	if not _active(logic) or not (a is XActor):
		return {}
	var units: Dictionary = _store(logic).units
	var sig := ",".join(active_keys(logic, a))
	if sig != "":
		for i in rules().get("slots", [0, 1]):
			var slot := int(i)
			sig += "|%d" % (hash(a.equips[slot]) if slot < a.equips.size() and a.equips[slot] is Dictionary else 0)  # 换了别的一件也算换装
	var u = units.get(a)
	if not (u is Dictionary) or str(u.sig) != sig:
		for k in (u.stock.keys() if u is Dictionary else []):  # T857：旧库存作废前告诉处理对象（白起倒下，杀气一起清）
			var h = _handlers.get(k)
			if h != null and h.has_method("dropped"):
				h.dropped(logic, a)
		u = {"sig": sig, "stock": {}}
		units[a] = u
	return u


static func stock(logic, a, key: String) -> Dictionary:
	var u := unit(logic, a)
	if u.is_empty():
		return {}
	if not u.stock.has(key):
		u.stock[key] = {}
	return u.stock[key]


# ---- 根与事件 ----

static func _frame(logic) -> Dictionary:
	if not logic.has_meta(META):
		return {}
	var frames: Array = logic.get_meta(META).frames
	return frames.back() if not frames.is_empty() else {}


## act／_forced_run 开头：开一根
static func root_begin(logic, u, skill) -> void:
	if not _active(logic):
		return
	var st := _store(logic)
	for a in st.units.keys():
		unit(logic, a)  # 根与根之间换过装、离过场、倒下过的：在这里对签名，变了从零起
	st.roots = int(st.roots) + 1
	st.frames.append({"id": int(st.roots), "user": u, "skill": _skill_key(skill), "cmd": _skill_key(skill), "forced": false,  # cmd：选的那一招，变招后也不变（T905）
		"scope": int(skill.get("scope", 0)) if skill is Dictionary else 0,  # 这一根是单体还是全体（T855 龙马：只认单体招打中）
		"kinds": [ROOT], "used": {}, "hits": [], "guide": {}, "finish": []})


## 这一根的一招（execute 付费之后的投影）：记下来认直接命中用
static func root_skill(logic, skill) -> void:
	var f := _frame(logic)
	if not f.is_empty() and _kind(f) == ROOT:
		f.skill = _skill_key(skill)
		f.scope = int(skill.get("scope", 0)) if skill is Dictionary else 0
		for k in _live_keys(logic):
			var h = _handlers.get(k)
			if h != null and h.has_method("root_skill"):
				h.root_skill(logic, f, skill)


## 招式拷贝里记专属改写的键（T856）：{pct 整数百分比, mult 倍率, stats 换掉属性权重和系数, skip／force [条件名]：这些条件不算／一律当满足}
const SHAPE := "_tq_weak"


## execute 选完目标后（主动根的那一招）：出手者的专属可以换形态、换目标（T856）。处理对象 reshape(logic, frame, u, skill, targets)
## → {} 不改，或 {skill, targets, logs}。返回同样三项。再次释放重放的是换过的这一份
static func reshape(logic, u, skill, targets: Array) -> Dictionary:
	if not _active(logic) or not (u is XActor) or not (skill is Dictionary) or not XTianqiSkills.cards_on(logic.state):
		return {}
	var f := _frame(logic)
	if f.is_empty() or _kind(f) != ROOT or not is_same(u, f.user) or _skill_key(skill) != str(f.skill):
		return {}
	for k in active_keys(logic, u):
		var h = _handlers.get(k)
		if h != null and h.has_method("reshape"):
			var r: Dictionary = h.reshape(logic, f, u, skill, targets)
			if not r.is_empty():
				return r
	return {}


## 改写过的招里一条卡上条件的倍率
static func shaped_cond(sh: Dictionary, c: Dictionary, a, b) -> float:
	var name := str(c.get("if", ""))
	if (sh.get("skip", []) as Array).has(name):
		return 1.0
	if (sh.get("force", []) as Array).has(name):
		return float(c.get("mult", 1.0))
	if name == "target_stack" and sh.has("stack_pct"):  # T906 白晶晶「感染骨毒」：每层加成换成这个整数百分比，封顶的层数不变
		var c2 := c.duplicate(true)
		var k := int(sh.stack_pct) / 100.0 / float(c.per)
		c2.per = float(c.per) * k
		c2.cap = float(c.get("cap", 0.0)) * k
		for w in c2.get("cap_with", {}):
			c2.cap_with[w] = float(c2.cap_with[w]) * k
		return XTianqiSkills._cond(c2, a, b)
	return XTianqiSkills._cond(c, a, b)


## 这一根定的主目标（execute 选目标、专属引导之后的第一个；全体技取它排第一的那个）。没有＝null
static func main_target(logic):
	var f := _frame(logic)
	return f.get("main") if not f.is_empty() else null


## 这一根伤害的整数百分比（批 2 波风水门第一次飞雷神 −30%）：{user, skill, pct}，root_skill 里由词条设、root_end 清
static var cut := {}


static func dmg_pct(a, skill_id: int) -> int:
	if cut.is_empty() or not is_same(cut.get("user"), a) or int(cut.get("skill", 0)) != skill_id:
		return 100
	return int(cut.get("pct", 100))


## act／_forced_run 末尾：这一根结算完——各条专属按 hits 出派生，然后收根
static func root_end(logic, _u = null) -> Array:
	if not _active(logic):
		return []
	var st := _store(logic)
	if st.frames.is_empty():
		return []
	var f: Dictionary = st.frames.back()
	cut = {}
	f.kinds = [DERIVED]  # 派生不能自称主动根
	_drop_dead_guiders(st)
	var logs := _settle_fallen(logic, st)  # 自动复活都判过了：真倒下的在这里结算（批 0B-2）
	for k in ([] if bool(f.get("skipped", false)) else _live_keys(logic)):  # 付不起被跳过的不触发收尾（批 0B-1）
		var h = _handlers.get(k)
		if h != null and h.has_method("root_end"):
			logs.append_array(h.root_end(logic, f))
	st.frames.pop_back()
	return logs


## 行动执行完以后（追加、再释放阶段）
static func set_kind(logic, kind: String) -> void:
	var f := _frame(logic)
	if not f.is_empty():
		f.kinds[f.kinds.size() - 1] = kind if _kind(f) != DERIVED else DERIVED


static func push_kind(logic, kind: String) -> void:
	var f := _frame(logic)
	if not f.is_empty():
		f.kinds.append(DERIVED if _kind(f) == DERIVED else kind)  # 派生里的反击仍算派生，不连锁


static func pop_kind(logic) -> void:
	var f := _frame(logic)
	if not f.is_empty() and f.kinds.size() > 1:
		f.kinds.pop_back()


static func _kind(f: Dictionary) -> String:
	return str(f.kinds.back()) if not f.is_empty() and not f.kinds.is_empty() else ""


static func kind(logic) -> String:
	return _kind(_frame(logic)) if logic != null else ""


static func in_derived(logic) -> bool:
	return logic != null and kind(logic) == DERIVED


## 原生反击、反射打混子不记「打过混子」（O-525，v0.3.1 第二节第 3 条「顺手对齐」）；false＝回到旧行为：原生反击照记
static var COUNTER_NO_HUNZI_MARK := true


## 这一击不是出手者自己的行动：专属派生；原生反击、反射（COUNTER_NO_HUNZI_MARK 开着时）
static func not_own_action(logic) -> bool:
	if logic == null:
		return false
	var k := kind(logic)
	return k == DERIVED or (COUNTER_NO_HUNZI_MARK and k == COUNTER)


static func _skill_key(skill) -> String:
	if not (skill is Dictionary):
		return ""
	if skill.has("tianqi_horseman"):
		return "h:" + str(skill.tianqi_horseman) + ":" + str(skill.get("key", skill.get("name", "")))
	return str(int(skill.get("id", 0)))


## BattleLogic.apply／horseman_strike 之后：主动根里出手者用根的那一招直接有效命中对面的人，记一笔
static func note_hit(logic, u, skill, t, r) -> void:
	if not _active(logic) or not (r is Dictionary):
		return
	var f := _frame(logic)
	if f.is_empty() or _kind(f) != ROOT or not is_same(u, f.user) or u == null or t == null:
		return
	if str(r.get("type", "")) != "hit" or bool(r.get("missed", false)) or bool(r.get("evaded", false)) or bool(r.get("reflected", false)):
		return
	if u.is_actor() == t.is_actor() or _skill_key(skill) != str(f.skill):
		return
	f.hits.append({"user": u, "target": t, "hp": float(r.get("hp", 0.0)), "added": r.get("added", [])})  # added：这一段新挂上的状态（T882）
	XTianqiWeakB5A.hit(logic, f, t)  # 卡 5A（T885）：小痔冻疮、花木兰重兵逐段削防


## 这一根里直接有效命中过 t 的次数（多段算多次；专属自己决定「只算一次」）
static func hits_on(frame: Dictionary, t) -> int:
	return frame.get("hits", []).filter(func(h): return is_same(h.target, t)).size()


## 专属派生：以 u 的名义对 t 打一下 skill（照原生的反射、反击走，但都算派生，不再触发任何专属、不记直接命中）
static func derived_invoke(logic, u, skill: Dictionary, t) -> Array:
	if not _active(logic):
		return []
	push_kind(logic, DERIVED)
	var out: Array = logic.mark_views(logic._invoke(u, skill, t))
	pop_kind(logic)
	return out


# ---- 次数 ----

## 每根一次：这一根里第一次返回 true（全体、多段都是一根）
static func take_root(logic, owner, key: String) -> bool:
	var f := _frame(logic)
	if f.is_empty():
		return false
	var k := "%d|%s" % [owner.get_instance_id() if owner != null else 0, key]
	if f.used.has(k):
		return false
	f.used[k] = true
	return true


static func turn_count(logic, owner, key: String) -> int:
	if not _active(logic):
		return 0
	return int(_store(logic).turn_used.get("%d|%s" % [owner.get_instance_id() if owner != null else 0, key], 0))


## 每自然回合最多 cap 次：没到上限就记一次、返回 true
static func take_turn(logic, owner, key: String, cap := 1) -> bool:
	if not _active(logic):
		return false
	var n := turn_count(logic, owner, key)
	if n >= cap:
		return false
	_store(logic).turn_used["%d|%s" % [owner.get_instance_id() if owner != null else 0, key]] = n + 1
	return true


## BattleLogic.start_turn 开头：自然回合开始
static func turn_begin(logic) -> void:
	if not _active(logic):
		return
	var st := _store(logic)
	if not st.frames.is_empty():
		push_warning("天启篇专属词条：上一根没有收尾（%d 层），开新回合时清掉" % st.frames.size())
		st.frames.clear()
		cut = {}  # 没收尾那一根的伤害百分比一起清
	st.turn_used.clear()
	for k in _live_keys(logic):
		var h = _handlers.get(k)
		if h != null and h.has_method("turn_begin"):
			h.turn_begin(logic)


## BattleLogic.end_turn 里状态减回合之前（T1029）：还占本回合那一次的收尾，只有虎姐补唱用
static func turn_last(logic) -> void:
	if not _active(logic):
		return
	for k in _live_keys(logic):
		var h = _handlers.get(k)
		if h != null and h.has_method("turn_last"):
			h.turn_last(logic)


## BattleLogic.end_turn：自然回合结束——次数清零，「到本自然回合结束」的标签（受邀）摘掉
static func turn_end(logic) -> void:
	if not _active(logic):
		return
	var st := _store(logic)
	for l in _settle_fallen(logic, st):  # 回合末持续伤害打倒的
		XTianqiWeakB2._queue(logic, l)
	st.turn_used.clear()
	st.marks.clear()
	for k in _live_keys(logic):
		var h = _handlers.get(k)
		if h != null and h.has_method("turn_end"):
			h.turn_end(logic)


static func _live_keys(logic) -> Array:
	var out := []
	for a in logic.actors:
		for k in active_keys(logic, a):
			if not out.has(k):
				out.append(k)
	return out


# ---- 最终受击者：专属引导 ----

## 敌人 foe 这一回合的可引导根行动改打 guider（到本自然回合结束；同一个引导者重复标只留一份）
static func mark_guide(logic, foe, guider, key := "") -> void:
	if not _active(logic) or foe == null or guider == null:
		return
	var marks: Dictionary = _store(logic).marks
	if not marks.has(foe):
		marks[foe] = {}
	marks[foe][guider] = key


static func unmark_guide(logic, foe, guider = null) -> void:
	if not _active(logic):
		return
	var marks: Dictionary = _store(logic).marks
	if guider == null:
		marks.erase(foe)
	elif marks.has(foe):
		marks[foe].erase(guider)


## 引导者倒下：他挂出去的引导全部作废（同回合被拉起来，旧的也不再生效）。倒下的人没有生效键、处理对象收不到，所以在这里扫
static func _drop_dead_guiders(st: Dictionary) -> void:
	for foe in st.marks.keys():
		var m: Dictionary = st.marks[foe]
		for g in m.keys():
			if g == null or not is_instance_valid(g) or g.is_dead():
				m.erase(g)
		if m.is_empty():
			st.marks.erase(foe)


static func guiders_of(logic, foe) -> Array:
	if not _active(logic):
		return []
	return _store(logic).marks.get(foe, {}).keys()


## 合法：活着（挂着暂不倒下而生命到 0 不算）、在场、没隐身
static func legal(logic, b) -> bool:
	if b == null or b.is_dead() or (b.immortal and b.hp <= 0.0):
		return false
	if b is XEnemy:
		return logic.enemies.has(b) and not b.hidden
	return logic.actors.has(b)


## execute 选完目标：可引导技能改打引导者（layers_changed＝四骑士、瘟疫、混子之盾三层改过目标，不再动）
static func guide_targets(logic, u, skill, list: Array, layers_changed := false, forcing := false) -> Array:
	var out := _guide_targets(logic, u, skill, list, layers_changed, forcing)
	var f := _frame(logic)
	if not f.is_empty() and _kind(f) == ROOT and is_same(u, f.user) and not f.has("main"):
		f.main = out[0] if not out.is_empty() else null  # 这一根的主目标（批 2：艾坤传球、魔雷老人落雷打它）
	return out


static func _guide_targets(logic, u, skill, list: Array, layers_changed := false, forcing := false) -> Array:
	if not _active(logic) or forcing or layers_changed or list.size() != 1 or not guidable(skill):
		return list
	var f := _frame(logic)
	if f.is_empty() or _kind(f) != ROOT or not is_same(u, f.user) or XConfusion.confused(u):
		return list
	var orig = list[0]
	if orig == null or orig.is_actor() == u.is_actor():
		return list
	var side: Array = logic.actors if orig.is_actor() else logic.enemies
	XTianqiWeakB3A.before_guide(logic, u)  # 卡 3A（T905）：杰诺、替身、荒天弟此刻在不在引导
	var best = null
	for g in guiders_of(logic, u):
		if g == null or g.is_actor() != orig.is_actor() or not legal(logic, g):
			continue
		if best == null or side.find(g) < side.find(best):
			best = g  # 同时有多个引导者：取出战栏靠前的
	if best == null:
		return [XTianqiWeakB3A.divert(logic, u, skill, orig)]  # 卡 3A（T905）：没人引导——别选曼德斯、马宝国接第一记
	if is_same(best, orig):
		return list
	f.guide = {"guider": best, "orig": orig, "active": true, "reverted": false}
	return [best]


## 掩护（substitute_for）：被专属引导成功的那一个目标，原生掩护不再换人
static func guided(logic, t) -> bool:
	if not _active(logic):
		return false
	var g: Dictionary = _frame(logic).get("guide", {})
	return not g.is_empty() and bool(g.active) and is_same(t, g.guider)


## 每一段生效前（execute 的逐段循环、行动序列的 ACTION EFFECT）：返回这一段实际要打的人；null＝这一段跳过
static func segment_target(logic, _u, _skill, t):
	if not _active(logic):
		return t
	var f := _frame(logic)
	if _kind(f) != ROOT:
		return t  # 只管主动根本身的段（T035）：根执行完的追加（FOLLOW_FULL 打满整招）、再释放、反击、派生不复用这一根的引导
	var g: Dictionary = f.get("guide", {})
	if g.is_empty() or not is_same(t, g.guider):
		return t
	if bool(g.active) and legal(logic, t):
		return t
	if bool(g.active):
		g.active = false  # 摘掉「已引导」：之后的段按没被引导处理，原生掩护照常
		g.reverted = true
		var fin: Array = f.finish
		if not fin.has(g.orig):
			fin.append(g.orig)
	return g.orig if legal(logic, g.orig) else null


## execute 收尾（逐个 refresh 倒下结算）要加上的人：引导失效后回去打的原目标
static func finish_targets(logic) -> Array:
	if not _active(logic):
		return []
	return _frame(logic).get("finish", [])


# ---- 首领（第 4 条，0A 只这一句） ----

## 专属上的减益挂到首领身上的回合数：控制向下取半（0＝不挂），普通减益向上取半、至少 1 回合；不是首领原样
static func boss_turns(e, state_id: int, n: int) -> int:
	if not (e is XEnemy) or n <= 0 or not XTianqiCombat.boss_or(e, e.boss_difficulty_boss):
		return n
	if XEnemy.boss_control_state(state_id):
		return n / 2
	return maxi(1, ceili(n / 2.0))


# ---- 看得见（出口；图标和文案交小A） ----

## 角色或敌人身上的文字角标（蓄雷格数、传球库存、被护者、受邀者……由各条专属给）
static func badges(logic, b) -> Array:
	var out := []
	if not _active(logic) or not logic.has_meta(META):
		return out  # 只读：战斗结束（finish 已清本场数据）后胜利镜头、结算期间不重建，角标跟着消失
	for k in _live_keys(logic):
		var h = _handlers.get(k)
		if h != null and h.has_method("badge"):
			var s = h.badge(logic, b)
			if s is String and s != "":
				out.append(s)
	return out


## 战斗日志一行
static func say(text: String) -> Dictionary:
	return {"type": "battle_text", "text": text}


# ---- 本人投影（批 1：纯数据样板，v0.3 第三节＋v0.3.1 第三节 21、17） ----
## 表 entries[键].proj：{技能号: {stat_swap {原属性: 新属性}, mult 整数倍率, mult_pct 整数百分比（卡面「×数」自动跟着乘）, pct 整数百分比（卡面用 text 自己写）、drop_if／drop_need 拿走的条件加成（T855）, scope 新范围, header {表头: 值}, text {原词: 新词}}}。
## 只改本人看到的那一份技能（skill_view 复制一份改，不碰共享的改写表、XDB 记录）：技能页、帮助卡、战斗技能表、自动战斗、追加招都读这一份；
## 伤害（stat_swap、proj_mult）在 XTianqiSkills.formula 里按出手者 proj_of 算。要角色卡开着（cards_on）：卡关着时技能不走模块公式，投影整个不做。

const VIEW_MARK := "_tq_weak_proj"
const STAT_NAMES := {"atk": "物理攻击", "def": "物理抗性", "mat": "魔法攻击", "mdf": "魔法抗性", "agi": "行动速度", "luk": "幸运", "mhp": "最大生命", "mmp": "最大魔法"}
static var _views := {}  # 技能号 → [原记录, 签名, 投影后的记录]


## 开着的条目里有投影的技能号（快速排除：没有就不看装备）
static func _proj_ids() -> Dictionary:
	proj_ids_builds += 1
	var out := {}
	if not ENABLED:
		return out
	var keys: Array = data().get("entries", {}).keys() + test_entries.keys()
	for k in keys:
		if enabled(k):
			for id in entry(k).get("proj", {}):
				out[int(id)] = true
	return out


## T572 西游档卡顿（O-678）：先判天启篇档（on），不是就不建投影号表。原来先建 _proj_ids 再判档，西游档每建一条技能记录
## （XActor._skill_records）都要把全部条目过一遍，技能表重建贵了约 9 倍（玩家存档 40 次行动 0.6→5.4 秒）。几项都是只读判断，换序结果不变。
## 回退：XIYOU_SKIP = false（先建投影号表再判档，同原来）
static var XIYOU_SKIP := true
## 专项量数：投影号表建了几次
static var proj_ids_builds := 0


## 这个人放 skill_id 时的投影规格（没有＝{}）：本人装着、条目开着、天启篇档、角色卡开着
## T900：只读窗口里同一个人同一招只查一次（选招一次几十段伤害，每段问两遍）；窗口里有写入照样作废（同 O-348）。返回的字典只读，不许改
static func proj_of(a, skill_id: int, s = null) -> Dictionary:
	if XIYOU_SKIP and not on(s):
		return {}
	if s != null or not (a is XActor and XActor.READ_MEMO and XActor._read_depth > 0):
		return _proj_of_now(a, skill_id, s)
	var m: Dictionary = (a as XActor)._read_memo()
	var key := "pj%d" % skill_id
	if m.has(key):
		if XActor.READ_VERIFY:
			(a as XActor)._read_verify(key, m[key], _proj_of_now(a, skill_id))
		return m[key]
	var gen := XActor._read_gen
	var fresh := _proj_of_now(a, skill_id)
	if gen == XActor._read_gen:
		m[key] = fresh
	return fresh


static func _proj_of_now(a, skill_id: int, s = null) -> Dictionary:
	if XIYOU_SKIP and not on(s):
		return {}
	if not (a is XActor) or not _proj_ids().has(skill_id) or not on(s) or not XTianqiSkills.cards_on(s):
		return {}
	for k in keys_of(a):
		var e := entry(k)
		if enabled(k) and int(e.get("actor", 0)) == int(a.actor_id) and prereq(a, e):
			var p = e.get("proj", {}).get(str(skill_id), null)
			if p is Dictionary:
				var out: Dictionary = p.duplicate()
				out["key"] = k
				return out
	return {}


## 条目的前置（T855）：need 列的技能都要学了、ban 列的一个都不能有；不满足整条不生效。没写＝满足
static func prereq(a, e: Dictionary) -> bool:
	for id in e.get("need", []):
		if not XTianqiSkills.owns(a, int(id)):
			return false
	for id in e.get("ban", []):
		if XTianqiSkills.owns(a, int(id)):
			return false
	return true


## 投影的伤害倍率（全文件只此一份，T858 F3＋T855）：mult 整数倍 × mult_pct、pct 整数百分比；没写＝1。XTianqiSkills._formula 只乘这一次，别处不再单乘 pct
static func proj_mult(p: Dictionary) -> float:
	return float(p.get("mult", 1)) * (int(p.get("mult_pct", 100)) / 100.0) * (int(p.get("pct", 100)) / 100.0)


## 卡面伤害行「×数」自动乘的那部分：不含 pct，带 pct 的条目都用 text 写好了新数，再乘就减两次
static func _line_mult(p: Dictionary) -> float:
	return float(p.get("mult", 1)) * (int(p.get("mult_pct", 100)) / 100.0)


## 投影拿走这条条件加成吗（T855）：drop_if 按条件名、drop_need 按条件要的技能号
static func drops_cond(p: Dictionary, c: Dictionary) -> bool:
	if p.is_empty():
		return false
	var need = c.get("need_skill", 0)
	return (p.get("drop_if", []) as Array).has(str(c.get("if", ""))) or ((p.get("drop_need", []) as Array).has(float(need)) or (p.get("drop_need", []) as Array).has(int(need)))


## 属性换算：stats {属性: 权重} 按 swap {原: 新} 换键，系数不变
static func swap_stats(stats: Dictionary, swap: Dictionary) -> Dictionary:
	var out := {}
	for k in stats:
		var nk := str(swap.get(str(k), str(k)))
		out[nk] = float(out.get(nk, 0.0)) + float(stats[k])
	return out


## 技能表跨调用缓存（XActor.SKILLS_XCALL，T546）的键：skill_view 对这个人可能用到的全部投影规格（proj_of 的输入）。proj_of 改读别的东西时这里一起改
static func view_sig(a) -> Array:
	if not (a is XActor) or not ENABLED or not on() or not XTianqiSkills.cards_on():
		return []
	var out := []
	for k in keys_of(a):
		var e := entry(k)
		if enabled(k) and int(e.get("actor", 0)) == int(a.actor_id):
			out.append([k, prereq(a, e), (e.get("proj", {}) as Dictionary).duplicate(true) if e.get("proj", {}) is Dictionary else e.get("proj")])
	return out


## 本人看到的技能记录（XActor._skill_records、XTianqiSkills._follow_of、XBattleLogic.act 都过这里）：没有投影原样返回；已经投影过的不再投影
static func skill_view(sk: Dictionary, a) -> Dictionary:
	if sk.is_empty() or sk.has(VIEW_MARK):
		return sk
	var id := int(sk.get("id", 0))
	var p := proj_of(a, id)
	if p.is_empty():
		return sk
	var fold_r := {}
	if p.has("stat_swap"):  # T870＋T892：换成敏捷、幸运后把折算直接乘进伤害行（玛莎御风术）
		fold_r = XTianqiBase.fold_rates(swap_stats(XTianqiSkills.spec(id).get("damage", {}).get("stats", {}), p.stat_swap))
	var sig := JSON.stringify(p) + JSON.stringify(fold_r)
	var hit = _views.get(id)
	if hit is Array and is_same(hit[0], sk) and str(hit[1]) == sig:
		return hit[2]
	var v: Dictionary = sk.duplicate(true)
	v[VIEW_MARK] = str(p.key)
	if p.has("scope"):
		v.scope = int(p.scope)
	if p.has("tp_gain"):
		v.tpGain = int(p.tp_gain)  # T883：命中回的 TP（小青剑气）
	v.note = _proj_note(str(v.get("note", "")), p, fold_r)
	for w in p.get("sub", {}):  # T856：说明里整句换掉（冰锥雨那句「之后追加……」）
		v.note = str(v.note).replace(str(w), str(p.sub[w]))
	v.meta = XTianqiSkills.parse_meta(v.note)
	_views[id] = [sk, sig, v]
	return v


## 说明跟着变（v0.3.1 第二节第 4 条）：表头（对象）、「伤害」行里的属性名和 × 后面的系数、指定的词；末尾加一行专属说明
static func _proj_note(note: String, p: Dictionary, fold_r := {}) -> String:
	var style := " size=18 color=rgba(255,255,255,1) line=false align=0"
	var m := RegEx.create_from_string("<pos=APs text=[^>]*?( size=[^>]*)>").search(note)
	if m != null:
		style = m.get_string(1)
	for key in p.get("header", {}):
		note = RegEx.create_from_string("<pos=APs text=%s:[^>]*?( size=[^>]*)>" % str(key)).sub(note, "<pos=APs text=%s:%s$1>" % [key, p.header[key]], true)
	var rx := RegEx.create_from_string("<pos=APs text=\\\\c\\[1\\]伤害[：:][^>]*?(?= size=)")
	var mult := _line_mult(p)
	var out := ""
	var pos := 0
	for hit in rx.search_all(note):
		out += note.substr(pos, hit.get_start() - pos)
		var line := hit.get_string()
		for k in p.get("stat_swap", {}):
			line = line.replace(str(STAT_NAMES.get(str(k), k)), str(STAT_NAMES.get(str(p.stat_swap[k]), p.stat_swap[k])))
		for w in p.get("text", {}):
			line = line.replace(str(w), str(p.text[w]))
		if mult != 1.0:
			line = _mult_line(line, mult)
		if not fold_r.is_empty():
			line = XTianqiBase.fold_desc_line(line, fold_r)
		out += line
		pos = hit.get_end()
	note = out + note.substr(pos)
	var extra := str(p.get("line", ""))
	if extra != "":
		note += "\n<pos=APs text=\\c[1]%s%s>" % [extra, style]
	return note


## 「×数」乘倍率（×40% 乘 1.1 → ×44%，最多两位小数）；「+1%」这类加成不动
static func _mult_line(line: String, mult: float) -> String:
	var rx := RegEx.create_from_string("×(\\d+(?:\\.\\d+)?)")
	var out := ""
	var pos := 0
	for hit in rx.search_all(line):
		out += line.substr(pos, hit.get_start() - pos)
		var n := float(hit.get_string(1)) * mult
		out += "×" + (str(int(n)) if n == floorf(n) else str(snappedf(n, 0.01)))
		pos = hit.get_end()
	return out + line.substr(pos)


# ---- 掉落（T958 接进掉落与深渊商人珍藏） ----

## 队里（上场 4 格＋助力位第 5 格；不含后备栏和角色仓库）的角色号
static func party_ids(s: XState) -> Array:
	var out := []
	if s == null:
		return out
	s._ensure_slots()
	for i in range(mini(XTianqi.HELPER_SLOT + 1, s.battle_slots.size())):
		var id := int(s.battle_slots[i])
		if id > 0 and s.party.has(id) and not out.has(id):
			out.append(id)
	return out


## 掉落／珍藏候选：这名角色按武器类型和角色限定能不能装这件武器（不卡当前等级 req_level，也不受双手临时封副手影响）
static func actor_can_wear_weapon(a: XActor, item: Dictionary) -> bool:
	if a == null or item.is_empty() or str(item.get("kind", "")) != "weapon":
		return false
	if XAlienHide.blocks_gear(item) or not XXmasGear.wear_allowed(item) or not XTianqiGear.allows(item):
		return false
	var required: Array = item.get("equipment", {}).get("requirements", {}).get("actors", []).map(func(v): return int(v))
	if not required.is_empty() and not required.has(int(a.actor_id)):
		return false
	if XXmasGear.any_class(item):
		return true
	var wt := int(item.get("wtypeId", 0))
	return a.traits_set(51).has(wt) or not a.passive_values("passiveEWPN%02d" % wt).is_empty()


## 这件武器能出哪些专属：开着的条目里，本人在队（含助力位）、是弱者、按武器类型和角色限定能装这件
static func drop_candidates(item: Dictionary, s: XState) -> Array:
	var out := []
	if not on(s) or item.is_empty() or str(item.get("kind", "")) != "weapon":
		return out
	var in_party := party_ids(s)
	if in_party.is_empty():
		return out
	var keys: Array = data().get("entries", {}).keys() + test_entries.keys()
	keys.sort()
	for k in keys:
		if out.has(k) or not enabled(k):
			continue
		var id := int(entry(k).get("actor", 0))
		if id <= 0 or not in_party.has(id) or not can_drop_for(id, s):
			continue
		var a: XActor = s.actor(id)
		if a != null and actor_can_wear_weapon(a, item):
			out.append(k)
	return out


## 专属只给启封档位里的弱者（T853：原来认西游名单，2 绿司机、22 维利在启封已是强者），停用、隐藏的不给
static func can_drop_for(id: int, s: XState = null) -> bool:
	return XTianqiSkills.is_weak(id, true) and not XImportedBalance.is_disabled_actor(id, s) and not XImportedBalance.is_hidden_actor(id, s)


## 这件武器上已掷出的传说词条的最后一个索引；没有返回 -1
static func legendary_slot_index(item: Dictionary) -> int:
	var list = item.get("tianqi_affixes", null)
	if not (list is Array):
		return -1
	for i in range(list.size() - 1, -1, -1):
		var a = list[i]
		if a is Dictionary and str(XTianqiAffixTable.affix(str(a.get("key", ""))).get("layer", "")) == "legendary":
			return i
	return -1


## 存档分区 weak_affix 缺键补齐（XTianqiSave._fill 调）
static func fill(d: Dictionary) -> void:
	if not d.has("obtained"):
		d["obtained"] = false
	if not d.has("first_pity_given"):
		d["first_pity_given"] = false
	if not (d.get("guardian_cleared") is Array):
		d["guardian_cleared"] = []


static func _state_sec(s: XState) -> Dictionary:
	return XTianqiSave.section(s, "weak_affix")


static func has_obtained(s: XState) -> bool:
	if s == null or not on(s):
		return false
	var peek = XTianqiSave.peek(s, "weak_affix")
	if peek is Dictionary and (bool(peek.get("obtained", false)) or bool(peek.get("first_pity_given", false))):
		return true
	for e in XTianqiRandom.all_gear(s):
		if item_key(e) != "":
			return true
	return false


static func mark_obtained(s: XState) -> void:
	if s == null or not on(s):
		return
	var sec := _state_sec(s)
	sec["obtained"] = true


static func first_pity_floor() -> int:
	return int(rules().get("first_pity_floor", 12))


## 这把武器对这位弱者是否能正常发挥专属（花木兰 w69 另需 6 类可定式兵器；其余 59 人只要能穿即完整生效）
static func actor_weapon_transforms(a: XActor, item: Dictionary, key: String) -> bool:
	if not actor_can_wear_weapon(a, item):
		return false
	if key == "w69":
		var b5a: Dictionary = entry("w69").get("b5a", {})
		var wt := int(item.get("wtypeId", 0))
		for grp in ["blade", "long", "heavy"]:
			if (b5a.get(grp, []) as Array).any(func(x): return int(x) == wt):
				return true
		return false
	return true


## 门槛检查：启封档、武器、阶与品质达表内门槛（D548 默认 1 阶起、传说及以上）、非七印／非固定奖励、尚未带专属
static func drop_eligible(item: Dictionary, s: XState) -> bool:
	if not DROP_ENABLED or not on(s) or item.is_empty() or str(item.get("kind", "")) != "weapon":
		return false
	if item.has("qiyin") or item.has("tq_reward") or item_key(item) != "":
		return false
	var min_tier := int(rules().get("drop_min_tier", 1))
	if XTianqiAffixRoll.tier_of(item) < min_tier:
		return false
	var min_q_key := str(rules().get("drop_min_quality", "chuanshuo"))
	var min_q_idx := XTianqiAffixRoll.QUALITY_KEYS.find(min_q_key)
	var q_idx := XTianqiAffixRoll.QUALITY_KEYS.find(XTianqiAffixRoll.quality_key(item))
	if min_q_idx >= 0 and q_idx < min_q_idx:
		return false
	return true


## 掷专属：池空不掷（不动任何随机）、返回 ""；否则按 tq_seed_id 单独派生一次随机流（不推进 tq_rng_n，读档不变、不挪动工坊计数与后续抽样）
static func roll_drop(item: Dictionary, s: XState) -> String:
	var pool := drop_candidates(item, s)
	if pool.is_empty():
		return ""
	var r := XTianqiRandom.item_once_roll(s, item, "weak_exclusive")
	if float(r.call()) >= float(rules().get("drop_rate", 0.105)):  # D548 标定单件基础率（不再乘难度，靠掉落件数吃难度倍率）
		return ""
	var k: String = pool[mini(pool.size() - 1, int(float(r.call()) * pool.size()))]
	item[ITEM_KEY] = {"key": k}
	mark_obtained(s)
	return k


## 掉落总入口（装备 register_gear 分好 tq_seed_id 后调）：达品质与阶数门槛时按表内几率改出专属；
## 命中时若已有普通传说词条则替掉其中 1 条（神话双传说也只换 1 条），否则满槽时替掉最后 1 条基础词条使总槽数守恒
static func try_drop(item: Dictionary, s: XState) -> String:
	if not drop_eligible(item, s):
		return ""
	var k := roll_drop(item, s)
	if k == "":
		return ""
	var list: Array = (item.get("tianqi_affixes", []) as Array).duplicate(true)
	var leg_idx := legendary_slot_index(item)
	if leg_idx >= 0 and leg_idx < list.size():
		list.remove_at(leg_idx)
	else:
		var max_slots := XTianqiAffixTable.slot_count(XTianqiAffixRoll.quality_key(item))
		if max_slots > 0 and list.size() >= max_slots:
			var base_idx := -1
			for i in list.size():
				if str(XTianqiAffixTable.affix(str(list[i].get("key", ""))).get("layer", "")) == "base":
					base_idx = i
			list.remove_at(base_idx if base_idx >= 0 else list.size() - 1)
	XTianqiAffixRoll.set_affixes(item, list)
	return k


## 保证这件武器带指定弱者专属 key（深渊商人「珍藏」／首杀保底用）：占 1 格；若已有普通传说则替掉 1 条传说，否则槽满时替掉最后一条基础词条
static func ensure_exclusive(item: Dictionary, key: String, s: XState = null) -> bool:
	if item.is_empty() or str(item.get("kind", "")) != "weapon" or not enabled(key):
		return false
	var list: Array = (item.get("tianqi_affixes", []) as Array).duplicate(true)
	var leg_idx := legendary_slot_index(item)
	if leg_idx >= 0 and leg_idx < list.size():
		list.remove_at(leg_idx)
	else:
		var max_slots := XTianqiAffixTable.slot_count(XTianqiAffixRoll.quality_key(item))
		if max_slots > 0 and list.size() >= max_slots:
			var base_idx := -1
			for i in list.size():
				if str(XTianqiAffixTable.affix(str(list[i].get("key", ""))).get("layer", "")) == "base":
					base_idx = i
			list.remove_at(base_idx if base_idx >= 0 else list.size() - 1)
	item[ITEM_KEY] = {"key": key}
	XTianqiAffixRoll.set_affixes(item, list)
	var st: XState = s if s != null else XState.current
	if st != null and on(st):
		mark_obtained(st)
	return true


## D548 守层者首杀保底（BattleLogic.grant 常规掉落之后调，一档一次）：
## 第一次打败 ≥ first_pity_floor（12 层）守层者时，若本档还没得过专属且队里（含助力位）有可出专属的弱者，
## 按这一层正常传说武器生成 1 把该弱者能穿、能变招的传说武器并必中其专属（走奖励随机流，读档重打不变）。
## 若打 12 层时队里没有弱者，记录 12 层已首杀但不发，之后带弱者首次打败更高层守层者时补上，仍只一次。
static func grant_guardian_first_pity(logic, _r := {}) -> Dictionary:
	if not DROP_ENABLED or logic == null or logic.state == null or not on(logic.state):
		return {}
	if logic.enemies.any(func(e): return e.zq_trial_loot) or XTianqiGojoTrial.no_rewards(logic):
		return {}  # T958 P3-2：与破印同口径，试炼与不给奖励的战斗不发保底
	if not logic.enemies.any(func(e): return not e.hidden):
		return {}
	var s: XState = logic.state
	var tid := int(logic.troop_id)
	var fl := int(XZhenqi.GUARDIANS.get(tid, int(XZhenqi.STAND_IN_GUARDIANS.get(tid, 0))))
	if fl < first_pity_floor() or fl > 30:
		return {}
	var sec := _state_sec(s)
	var cleared: Array = sec.guardian_cleared
	# 必须为本层首次击败（变量 20 未超本层，且本层未记过首杀）
	if int(s.variable(20)) > fl or cleared.has(fl) or cleared.has(float(fl)):
		return {}
	cleared.append(fl)
	if bool(sec.get("first_pity_given", false)) or has_obtained(s):
		return {}
	# 找出队里（含助力位）所有开启了专属条目的弱者
	var in_party := party_ids(s)
	var keys: Array = data().get("entries", {}).keys() + test_entries.keys()
	keys.sort()
	var weak_choices := []  # [{key, actor}]
	for k in keys:
		if not enabled(k):
			continue
		var aid := int(entry(k).get("actor", 0))
		if aid <= 0 or not in_party.has(aid) or not can_drop_for(aid, s):
			continue
		var a: XActor = s.actor(aid)
		if a != null and not weak_choices.any(func(x): return str(x.key) == k):
			weak_choices.append({"key": k, "actor": a})
	if weak_choices.is_empty():
		return {}
	# 奖励随机流（读档重打一致）
	var sub: XRandomStream = logic.random.reward_for("weak_first_pity") if logic.random != null else null
	var next_f := func() -> float:
		if sub != null:
			return sub.next_float("weak_first_pity", str(fl))
		var st_r := XTianqiRandom.save_stream(s, "weak_first_pity|%d" % fl)
		return st_r.next_float("weak_first_pity")
	# 筛出在传说武器池里有「能穿且能变招」武器的弱者
	var sc4 := XTianqiDrop.slot_candidates(fl, 4)
	var tier_weps: Array = (sc4.cands.get(1, []) as Array).duplicate()
	var fl_lv := XTianqiDrop.level_of(fl)
	var pool4_lv := XTianqiDrop.pool(4).filter(func(x): return int(x[0]) == 2 and int(x[2]) <= fl_lv)
	var pool4_all := XTianqiDrop.pool(4).filter(func(x): return int(x[0]) == 2)
	var valid_weaks := []
	for wc in weak_choices:
		var a: XActor = wc.actor
		var wk := str(wc.key)
		var cands := tier_weps.filter(func(x): return actor_weapon_transforms(a, XGear.template("weapon", int(x[1])), wk))
		if cands.is_empty():
			cands = pool4_lv.filter(func(x): return actor_weapon_transforms(a, XGear.template("weapon", int(x[1])), wk))
		if cands.is_empty():
			cands = pool4_all.filter(func(x): return actor_weapon_transforms(a, XGear.template("weapon", int(x[1])), wk))
		if not cands.is_empty():
			valid_weaks.append({"key": wk, "actor": a, "cands": cands})
	if valid_weaks.is_empty():
		return {}
	var chosen: Dictionary = valid_weaks[mini(valid_weaks.size() - 1, floori(float(next_f.call()) * valid_weaks.size()))]
	var cands: Array = chosen.cands
	var pick_row: Array = cands[mini(cands.size() - 1, floori(float(next_f.call()) * cands.size()))]
	var wid := int(pick_row[1])
	var wk := str(chosen.key)
	var src := "b|%s|weak_pity" % str(logic.random.battle_key) if (logic.random != null and logic.random.pinned()) else "weak_pity|%d" % fl
	var item := XTianqiRandom.create_gear(s, "weapon", wid, src)
	if item.is_empty():
		return {}
	s.register_gear(item, src)
	ensure_exclusive(item, wk, s)
	sec["first_pity_given"] = true
	sec["obtained"] = true
	s.gear.append(item)
	XDropFx.on_state_gear_gain(s, item)
	var wt := XTianqiWeakCard.short_tag(item, s)
	logic.victory_texts.append("获得 " + str(item.name) + (" · " + wt if wt != "" else ""))  # T958 P3-3：与破印一致，只写胜利文字，不同时塞进 r.drops 避免列两次
	return item



# ---- 批 0B-1 额外费用（T858，v0.6 第四节） ----
## 表 entries[键].extra_cost：{skills [技能号], kind "hp"|"soul", pct（hp：最大生命的整数百分比）或 amount（soul：精魂数）, replace_mp, fallback "normal"|"block"}。
## 处理对象可有 extra_cost_on(logic, a, skill, target) -> bool（此刻收不收：余烬在不在、对自己放、点没点「加钱」）、
## extra_amount(logic, a, skill) -> int（按当前层定价）。
## 只在主动根付一次；六号全免、异化沉默、屠苏代付已经免掉或换掉费用的，本条不收，按没戴词条的形态放。

## false＝带 extra_cost 的条目整条不生效（enabled 里判；不许变成免费）
static var WEAK_EXTRA_COST := true
const SKIP_TEXT := "生命不足，未能施展"


## 只读：这个人此刻放这招要付的额外费用 {key, kind, amount, replace_mp, fallback, affordable}；{}＝没有。界面、自动战斗、can_use 都问它
static func extra_cost_of(logic, a, skill, target = null) -> Dictionary:
	if not WEAK_EXTRA_COST or not (skill is Dictionary) or skill.is_empty() or not _active(logic) or XBattleLogic.is_item(skill):
		return {}
	var id := int(skill.get("id", 0))
	for k in active_keys(logic, a):
		var c = entry(k).get("extra_cost", null)
		if not (c is Dictionary) or not (c.get("skills", []) as Array).any(func(x): return int(x) == id):
			continue
		var h = _handlers.get(k)
		if h != null and h.has_method("extra_cost_on") and not h.extra_cost_on(logic, a, skill, target):
			continue
		if XTianqiTrumpet.free_all(a) or XAlienBattle.silence_skill(a, skill) or XTusu.can_pay(a, skill, 0.0) != null:
			return {}
		var swap := bool(c.get("replace_mp", false))
		if swap and int(logic.skill_cost(a, skill).mp) <= 0:
			return {}  # 魔法本来就免了：不再收血
		var out := {"key": k, "kind": str(c.get("kind", "")), "replace_mp": swap, "fallback": str(c.get("fallback", "block"))}
		if out.kind == "soul":
			if turn_count(logic, a, "extra:" + k) > 0:
				return {}  # 每自然回合 1 次，再动不能多买
			out.amount = int(h.extra_amount(logic, a, skill)) if h != null and h.has_method("extra_amount") else int(c.get("amount", 0))
			out.affordable = out.amount > 0 and int(logic.state.gold) >= out.amount
		else:
			out.amount = maxi(1, floori(float(a.mhp) * int(c.get("pct", 0)) / 100.0))
			out.affordable = float(a.hp) - out.amount - XBattleLogic.skill_hp_cost(a, skill) >= 1.0  # 付完（连招式自己的血费）至少剩 1
		return out
	return {}


## can_use 用：额外费用付不付得起决定能不能选。常规费用 c 由调用方算好
static func extra_can_use(ex: Dictionary, mp_ok: bool, tp_ok: bool) -> bool:
	if not tp_ok:
		return false
	if bool(ex.affordable):
		return mp_ok or bool(ex.replace_mp)
	return mp_ok and str(ex.fallback) == "normal"


## 出手付费前调一次（BattleLogic._execute_body，pay_skill_cost 之前）："paid" 已付／"normal" 照常规费用／"skip" 这次行动跳过
static func pay_extra(logic, a, skill, target = null) -> String:
	var ex := extra_cost_of(logic, a, skill, target)
	if ex.is_empty():
		return "normal"
	var f := _frame(logic)
	if f.is_empty() or _kind(f) != ROOT or not is_same(a, f.user) or not take_root(logic, a, "extra_cost"):
		return "normal"  # 再次释放、追加、反击、专属派生不付
	if not bool(ex.affordable):
		if str(ex.fallback) == "normal" and (not bool(ex.replace_mp) or logic.can_pay_mp_tp(a, skill)):
			return "normal"
		f.skipped = true
		return "skip"
	if ex.kind == "soul":
		take_turn(logic, a, "extra:" + str(ex.key))
		logic.state.gain_gold(-int(ex.amount))
	else:
		a.hp -= float(ex.amount)  # 同 YEP paySkillHpCost：直接减本人生命，不过护盾、不转给别人、不算受伤
	f.extra = ex
	f.waive_mp = bool(ex.replace_mp)
	return "paid"


## pay_skill_cost 扣魔法前取一次：这一次的魔法换成额外费用了吗（取完即清）
static func take_mp_waiver(logic, a) -> bool:
	if not _active(logic):
		return false
	var f := _frame(logic)
	if f.is_empty() or not is_same(a, f.user) or not bool(f.get("waive_mp", false)):
		return false
	f.waive_mp = false
	return true


## 这一根付过的额外费用（没付＝{}）：各条专属据此换形态；再次释放还在同一根里，沿用首放的结果
static func extra_paid(logic) -> Dictionary:
	return _frame(logic).get("extra", {}) if _active(logic) else {}


## 这一根被跳过（付不起）：不触发收尾
static func root_skipped(logic) -> bool:
	return _active(logic) and bool(_frame(logic).get("skipped", false))


# ---- 批 0B-2 状态的跳、续、转（T858，v0.6 第四节） ----
## 倒下快照：XBattler.add_new_state 挂阵亡、清状态之前 note_dying 拍；等自动复活判定过了（root_end、回合边界）还倒着，
## 才交给处理对象的 on_fallen(logic, b, snap) -> Array；活回来了就丢掉。
## opts：allow [状态号]（必填，各人自己的清单）、turns 改剩余回合、add_stacks 叠到目标已有的层数上（骨毒）、stacks 只搬几层、cap 层数上限、
##   hop 受「同一状态每回合对同一目标只跳一次、跳过去的不再引发跳」限制（no_rehop：不只本回合，跳过去的永远不再引发）、
##   snap 用倒下快照里的那一条（from 已经倒下、身上没有了）。

static var WEAK_STATE_MOVE := true
## 阿语「转化」标着异常，其实是免死：搬走等于偷走队友的免死。写死不可搬、不可存、不可净化
const STATE_BANNED := [1, 969]
const STACK_KEY := "_tq_stack_%d"
static var _live: WeakRef = null


static func state_banned(id: int) -> bool:
	return STATE_BANNED.has(id)


static func snapshot_states(b) -> Array:
	var out := []
	if b == null:
		return out
	var logic = _live.get_ref() if _live != null else null
	for id in b.state_ids:
		if state_banned(int(id)):
			continue
		var e := {"id": int(id), "turns": int(b.state_turns.get(id, 0)), "origin": b.state_origins.get(id), "boss": _boss(b),
			"stack": b.state_data.get(STACK_KEY % int(id)), "counter": b.state_data.get("_stateCounter", {}).get(str(id)), "hopped": 0, "peak": XTianqiSkillPeak.state_level(logic, b, int(id)),
			"ours": b.foe_states_ours.has(int(id)) if b is XEnemy else XImportedBalance.origin(b, int(id)) is XActor}  # T943：是不是我方挂的，搬过去照旧
		if logic != null and logic.has_meta(META):
			e.hopped = int(_store(logic).get("hopped", {}).get(b, {}).get(int(id), 0))
		out.append(e)
	return out


static func _boss(b) -> bool:
	return b is XEnemy and XTianqiCombat.boss_or(b, b.boss_difficulty_boss)


## XBattler.add_new_state(1) 清状态之前
static func note_dying(b) -> void:
	if not WEAK_STATE_MOVE or _live == null:
		return
	var logic = _live.get_ref()
	if not _active(logic) or not logic.has_meta(META) or not (logic.actors.has(b) or logic.enemies.has(b)):
		return
	if not _live_keys(logic).any(func(k): return _handlers.get(k) != null and _handlers[k].has_method("on_fallen")):
		return
	var st := _store(logic)
	if not st.has("dying"):
		st.dying = {}
	st.dying[b] = snapshot_states(b)


static func _settle_fallen(logic, st: Dictionary) -> Array:
	var logs := []
	var dying: Dictionary = st.get("dying", {})
	if dying.is_empty():
		return logs
	st.dying = {}
	for b in dying:
		if not is_instance_valid(b) or not b.is_dead():
			continue  # 自动复活了：快照作废
		for k in _live_keys(logic):
			var h = _handlers.get(k)
			if h != null and h.has_method("on_fallen"):
				logs.append_array(h.on_fallen(logic, b, dying[b]))
	return logs


## 别处正常给 b 挂上 id：不再算「跳过去的」
static func note_state_added(logic, b, id: int) -> void:
	if _active(logic) and logic.has_meta(META):
		_store(logic).get("hopped", {}).get(b, {}).erase(id)


static func _no(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}


static func move_state(logic, from, to, id: int, opts := {}) -> Dictionary:
	return _transfer(logic, from, to, id, opts, false)


## 抄一份（原件留着）
static func copy_state(logic, from, to, id: int, opts := {}) -> Dictionary:
	return _transfer(logic, from, to, id, opts, true)


static func _transfer(logic, from, to, id: int, opts: Dictionary, keep: bool) -> Dictionary:
	if not WEAK_STATE_MOVE or not _active(logic):
		return _no("off")
	if state_banned(id):
		return _no("banned")
	if not (opts.get("allow", []) as Array).any(func(x): return int(x) == id):
		return _no("not_allowed")
	if to == null or is_same(from, to) or not legal(logic, to):
		return _no("target")
	var e: Dictionary = opts.get("snap", {})
	if e.is_empty():
		if from == null or not from.state_ids.has(id):
			return _no("missing")
		for x in snapshot_states(from):
			if x.id == id:
				e = x
		if not keep and (XAlienBattle.blocks_removal(from, id, false) or XLiuying.mark_locked(from, id) or XTianqiWeakB3A.keeps(from, id)):
			return _no("locked")  # 原件去不掉就不搬，免得变两份
	elif int(e.id) != id:
		return _no("missing")
	var st := _store(logic)
	var hop_key := "hop:%d" % id
	if bool(opts.get("hop", false)):
		if int(e.hopped) == int(logic.turn) + 1 or (bool(opts.get("no_rehop", false)) and int(e.hopped) > 0):
			return _no("hopped")
		if turn_count(logic, to, hop_key) > 0:
			return _no("hop_limit")
	var timed := int(XDB.rec("States", id).get("autoRemovalTiming", 0)) != 0
	var turns := int(opts.get("turns", e.turns))
	if timed and _boss(to) and not bool(e.boss):
		turns = boss_turns(to, id, turns)  # 普通 → 首领只折这一次；首领 → 别人不再折、也不还原
	if timed and turns <= 0:
		return _no("boss" if _boss(to) else "expired")
	var had: bool = to.state_ids.has(id)
	var before := int(to.state_turns.get(id, 0))
	if not had:
		if logic.state_rate(to, id) <= 0.0:
			return _no("immune")
		var acting = XImportedBalance.acting_battler()
		XImportedBalance.set_acting(e.origin.get_ref() if e.origin is WeakRef else null)
		if not (to is XEnemy and _boss_refuses(to, id)):
			logic._state_add(to, id)  # 正常上状态的那条路：免疫、霸体、骑士规则都在里面
		XImportedBalance.set_acting(acting)
		if not to.state_ids.has(id):
			return _no("immune")
	if not had or (timed and turns > before):  # 同名取剩余回合较长的一边，归属跟着那一边走
		to.state_turns[id] = turns  # 覆盖刚掷的回合：不重掷、不吃时长加成、不再折
		if e.origin is WeakRef:
			to.state_origins[id] = e.origin  # 施放者倒下、离场照样记他，伤害归属不变
		else:
			to.state_origins.erase(id)
		if bool(e.get("ours", false)):  # T943：归属跟着留下的那一份走
			to.foe_states_ours[id] = true
		else:
			to.foe_states_ours.erase(id)
		XTianqiSkillPeak.put_state(logic, to, id, e.get("peak"))  # T884：几级挂的跟着施加者走
	_carry_stacks(to, id, e, opts, had)
	if bool(opts.get("hop", false)):
		take_turn(logic, to, hop_key)
		if not st.has("hopped"):
			st.hopped = {}
		if not st.hopped.has(to):
			st.hopped[to] = {}
		st.hopped[to][id] = int(logic.turn) + 1
	if not keep and from != null and from.state_ids.has(id):
		logic._state_remove(from, id)
		from.state_data.erase(STACK_KEY % id)
	return {"ok": true, "reason": "", "turns": int(to.state_turns.get(id, 0))}


## 首领不收的几种：霸体挡控制；1 回合的控制无效、按招换成别的状态（换了就不是搬），见 XTianqiSkills.boss_add
static func _boss_refuses(e: XEnemy, id: int) -> bool:
	return (e.boss_hyper_armor and e.boss_difficulty_boss and XEnemy.boss_control_state(id)) or XTianqiSkills.boss_add(e, id) != 0


## 层数：启封的 _tq_stack_N 和状态脚本的 _stateCounter 都带走；已有同名取较多的一边（add_stacks 则相加），不超过 cap
static func _carry_stacks(to, id: int, e: Dictionary, opts: Dictionary, had: bool) -> void:
	var cap := int(opts.get("cap", 0))
	var n = e.stack
	if n != null or opts.has("stacks"):
		var give := int(opts.get("stacks", n if n != null else 1))
		var old := maxi(1, int(to.state_data.get(STACK_KEY % id, 1))) if had else 0
		var v := old + give if bool(opts.get("add_stacks", false)) else maxi(old, give)
		if cap > 0:
			v = maxi(old, mini(v, cap))  # 目标自己已经超过这个上限（法宝加高）的不往下砍
		to.state_data[STACK_KEY % id] = v
	if e.counter != null:
		var c: Dictionary = to.state_data.get("_stateCounter", {})
		var v2 := maxf(float(e.counter), float(c.get(str(id), 0.0)) if had else 0.0)
		c[str(id)] = minf(v2, cap) if cap > 0 else v2
		to.state_data["_stateCounter"] = c
	to.param_mark_dirty()


## 续 n 回合（没有回合数的状态不用续）
static func extend_state(logic, b, id: int, n: int) -> Dictionary:
	if not WEAK_STATE_MOVE or not _active(logic):
		return _no("off")
	if state_banned(id):
		return _no("banned")
	if b == null or n <= 0 or not legal(logic, b) or not b.state_ids.has(id):
		return _no("missing")
	if int(XDB.rec("States", id).get("autoRemovalTiming", 0)) == 0:
		return _no("untimed")
	n = boss_turns(b, id, n)
	if n <= 0:
		return _no("boss")
	b.state_turns[id] = int(b.state_turns.get(id, 0)) + n
	return {"ok": true, "reason": "", "turns": int(b.state_turns[id])}


# ---- 批 0B-3 骑士登记表（T858，v0.6 第四节）：表在 XTianqiHorsemen.SKILL_PERMIT／MARK_PERMIT ----

static var WEAK_HORSEMEN_PERMIT := true


## 骑士的技能、标记准不准 action（guide 引导、move 转移、bear 代受、purge 净化）；没登记、不是字符串（援军记录里的 true）＝否
static func horsemen_permit(k, action: String) -> bool:
	return WEAK_HORSEMEN_PERMIT and k is String and XTianqiHorsemen.permits(k, action)
