class_name XTianqiOpeningFold
extends RefCounted
## 【小A·T996】启封去掉开场压制类 buff，折进怪物属性（D569）。
## 只对天启篇（XTianqi.active）生效，西游档零改动；270 秃头男（D436）与 826 木桩豁免。
## 敌人统一线（T993/T994）写过最终值的怪（e.foe_line 非空或 meta tq_enemy_line_final）不许再乘本表，也不再按 dr_states/addon_states 算 1460。

const PATH := "res://modes/xiyou/tianqi_data/opening_fold_table.json"
const EXEMPT_TROOPS := [270, 826]
const META_UNIFIED_FINAL := "tq_enemy_line_final"

## 独立可回退开关（一类一个开关；false＝回退为原版开场 buff 且不乘折算表）
static var E1_1460_OFF := true
static var A5_DOMAIN_OFF := true
static var A3_REVELATION_OFF := true
static var A4_MIASMA_OFF := true
static var E2_POZHEN_NORMAL_OFF := true
static var E3_POZHEN_SHELL_OFF := true
static var E4_ETERNAL_OFF := true
static var E5_NO_WAREHOUSE := true

const A5_DOMAIN_EVENTS := [1396, 1397, 1398, 1399, 1400, 1404]
const A5_FAVOR_SKILLS := [3789, 3794, 3778, 3795]  # 天道*祝福（686＋1104）、天道*眷顾（691＋1103）、压我方的天道*终焉（698）、天道*灭绝（696）：599 蛮荒圣人、739 嘤族之光绕开公共事件直接放
const A5_DOMAIN_SKILLS := [6067, 6068, 6069, 6070, 6071]
const A3_REVELATION_SKILLS := [3812, 3813, 3814]
const A3_REVELATION_STATES := [692, 693]
const A4_MIASMA_STATE := 186
const E2_POZHEN_NORMAL_STATE := 1053
const E3_POZHEN_SHELL_STATES := [1047, 1048]
const E4_ETERNAL_STATE := 1115

static var _cache: Dictionary = {}
static var _by_key: Dictionary = {}


static func clear_cache() -> void:
	_cache.clear()
	_by_key.clear()


static func data() -> Dictionary:
	if _cache.is_empty():
		if XDataFile.missing(PATH):
			return {}
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f == null:
			push_error("XTianqiOpeningFold: 读不到 " + PATH)
			return {}
		var parsed = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			_cache = parsed
			for row in _cache.get("entries", []):
				if row is Dictionary:
					var ref := str(row.get("ref", ""))
					_by_key["%d:%d%s" % [int(row.get("troop_id", 0)), int(row.get("enemy_id", 0)), ":" + ref if ref != "" else ""]] = row
	return _cache


static func _enabled_part(key: String) -> bool:
	match key:
		"E1": return E1_1460_OFF
		"A5": return A5_DOMAIN_OFF
		"A3": return A3_REVELATION_OFF
		"A4": return A4_MIASMA_OFF
		"E2": return E2_POZHEN_NORMAL_OFF
		"E4": return E4_ETERNAL_OFF
	return false


static func _is_unified_final(e: XEnemy) -> bool:
	if e == null:
		return false
	if e.has_meta(META_UNIFIED_FINAL):
		return true
	var fl = e.get("foe_line")
	return fl is Dictionary and not (fl as Dictionary).is_empty()


static func a5_domain_off(logic) -> bool:
	return A5_DOMAIN_OFF and logic != null and logic.state != null and XTianqi.active(logic.state) and not EXEMPT_TROOPS.has(int(logic.troop_id))


## T996 E5：启封拆掉仓库难度倍率 DCultyL3 ×2（双承伤 2→1、受疗/正再生回到 1 倍、六围 ×2 写入最终值、最大生命同步 ÷2）。西游档恒 false
static func no_warehouse(s = null) -> bool:
	if not E5_NO_WAREHOUSE:
		return false
	if s == null:
		s = XState.current
	return s != null and XTianqi.active(s)


## 启封拆仓库倍率前原本吃到的 Star_Warehouse 倍率（开局 DCultyL3 为 2.0）；供六围写入最终值用，关开关或西游档恒 1.0
static func folded_warehouse_rate(s = null) -> float:
	if not no_warehouse(s):
		return 1.0
	var st: XState = s if s != null else XState.current
	for k in range(1, 6):
		if bool(st.flags.get("DCultyL%d" % k, false)):
			return float(str(XDB.plugin("Star_Warehouse").get("DCL%d" % k, "1")))
	return 1.0


## 启封拆仓库倍率后，敌人最大生命相对原含仓库 ×2 口径的缩放（0.5）；关开关或西游档恒 1.0
static func warehouse_hp_mult(s = null) -> float:
	var w := folded_warehouse_rate(s)
	return 1.0 / w if w > 0.0 else 1.0


## 折算表的键「敌群:敌人」。horseman 这个口子是共用的（XEnemy.data 读它的合成记录）：鸿钧、七印里副本也借它，它们基线同样挂「轮回困难」，
## 另列一行（键尾带 :hongjun／:qiyin，系数单独量）；真骑士、援军、心魔、七首之龙、五条悟影子基线没有这些减益，返回空＝不折
static func row_key(tid: int, e: XEnemy) -> String:
	var k := "%d:%d" % [tid, int(e.enemy_id)]
	if e.horseman.is_empty():
		return k
	var ref := str(e.horseman.get("rec", {}).get("_ref", ""))
	return "%s:%s" % [k, ref] if ref in ["hongjun", "qiyin"] else ""


static func apply_troop(logic) -> void:
	if logic == null or logic.state == null or not XTianqi.active(logic.state):
		return
	var tid := int(logic.troop_id)
	if EXEMPT_TROOPS.has(tid):
		return
	data()
	for e in logic.enemies:
		if not (e is XEnemy) or _is_unified_final(e):
			continue
		var key = row_key(tid, e)
		var row = _by_key.get(key) if key != "" else null
		if row is Dictionary and row.get("parts") is Dictionary:
			e.opening_fold = (row.parts as Dictionary).duplicate(true)
			e.param_mark_dirty()
			e.recover_all()


static func param_mult(e: XEnemy, i: int) -> float:
	# 统一线算敌人回血时要读写数之前的攻、魔攻（legacy_view），那时照样乘
	if e == null or e.opening_fold.is_empty() or (_is_unified_final(e) and not (XTianqiEnemyLine.legacy_view and i != 0)):
		return 1.0
	if XState.current == null or not XTianqi.active(XState.current):
		return 1.0
	var field := ""
	match i:
		0: field = "hp"
		2, 4: field = "atk"
		3, 5: field = "def"
		6: field = "agi"
		_: return 1.0
	var m := 1.0
	for k in e.opening_fold:
		if _enabled_part(str(k)):
			var part: Dictionary = e.opening_fold[k]
			var alt := {4: "mat", 5: "mdf"}.get(i, "") as String  # 魔攻、魔防跟物攻、物防不一样的才另写
			m *= float(part.get(alt, part.get(field, 1.0)))
			if field == "def" and part.has("layer") and e.buffs[i] != 0:  # T996 返修2：表里的双防是 0 层时量的，有增减层就把「+1 层」那一截按当下层数重算
				var step := e.param_layer_step(i)
				var keep := e.buffs[i]
				e.buffs[i] = 0
				m *= step / e.param_layer_step(i)
				e.buffs[i] = keep
	return m


## 双防被减到负数时要乘的（XEnemy.param_unclamped）：领域的「攻防敏 +35%／+40%」原来按减完防的数加、减到负就不加，只剩「+1 层」那一截
static func negative_mult(e: XEnemy, i: int) -> float:
	if not i in [3, 5] or param_mult(e, i) == 1.0:
		return 1.0
	var a = e.opening_fold.get("A5", {})
	return e.param_layer_step(i) if _enabled_part("A5") and a.has("layer") else 1.0


## 单招出伤倍率（表里 out：键 "*"＝整只，技能号＝那一招；乘在 XEnemy.skill_scale 上）。只有两种招才写：伤害是固定数、加攻击补不回附伤的；
## 公式读自己生命、血折大后跟着放大的
static func out_mult(e: XEnemy, skill_id: int) -> float:
	if e == null or e.opening_fold.is_empty() or _is_unified_final(e):
		return 1.0
	if XState.current == null or not XTianqi.active(XState.current):
		return 1.0
	var m := 1.0
	for k in e.opening_fold:
		if _enabled_part(str(k)):
			var o = (e.opening_fold[k] as Dictionary).get("out")
			if o is Dictionary:
				m *= float(o.get(str(skill_id), o.get("*", 1.0)))
	return m


## 单招固定附伤（表里 flat：技能号→数）：招式公式读我方装备、怪没有装备直伤恒为 0，原来全靠减益附伤打人的招，倍率乘不出来，按实测的附伤数补回。
static func flat_add(e: XEnemy, skill_id: int) -> float:
	if e == null or e.opening_fold.is_empty() or _is_unified_final(e):
		return 0.0
	if XState.current == null or not XTianqi.active(XState.current):
		return 0.0
	var m := 0.0
	for k in e.opening_fold:
		if _enabled_part(str(k)):
			var o = (e.opening_fold[k] as Dictionary).get("flat")
			if o is Dictionary:
				m += float(o.get(str(skill_id), 0.0))
	return m


## 【唯一口子】这只怪的生命因为拆减益多折了几倍（表里各分量的 hp_dr；没折、统一线写过最终值、西游档＝1）。
## 减益拆掉以后，我方打出的数大了这么多倍、怪血也大了这么多倍。凡是跟怪的血量打交道的入口都从这里按目标那只怪取倍率：
## - 走 XDamage 的伤害：什么都不用乘（原来被减益挡掉的那截现在打出来了）；
## - 不走 React、按面板／固定数直接扣怪的血（XTianqiNoX6.scale_direct／actor_direct_mult／program_hp、蚩尤反伤、单下上限）：× 本倍率；
## - 按打出的伤害给我方回血（steal_mult／dealt_scale／actor_dmg_heal_mult）：÷ 本倍率；
## - 怪自己的绝对值回血、吸血（heal_scale）：× 本倍率；怪打怪（XDamage.finish）原来先过 React，不乘。
## 按生命百分比的（斩杀线、百分比扣血）跟着血条走，不用管。A5 的「全属性 +1」原来也加了生命，不算进 hp_dr。
static func hp_dr_mult(e: XEnemy) -> float:
	if e == null or e.opening_fold.is_empty() or _is_unified_final(e):
		return 1.0
	if XState.current == null or not XTianqi.active(XState.current):
		return 1.0
	var m := 1.0
	for k in e.opening_fold:
		if _enabled_part(str(k)):
			m *= float((e.opening_fold[k] as Dictionary).get("hp_dr", 1.0))
	return m


## 折血之前这只怪的生命（读到的生命或生命上限 v ÷ 上面那个倍率；不是怪、没折的原样）。拿怪的生命当底数算伤害、而结果又不是「直接扣它自己百分之几」的地方读它：
## - 打它的伤害公式、固定吸取底数读它的生命（原来要过减伤，现在没有减伤，照折后的血算就多一个倍率）；
## - 它自己的生命拿去打我方（吞云 566／577 等状态脚本的 origin.mhp），或再经 heal_scale 回它自己（那里已经乘过倍率）；
## - 拿它的生命跟别人比大小定倍率（雷道之威 2583）。
static func unfolded_life(x, v: float) -> float:
	return v / hp_dr_mult(x) if x is XEnemy else v


## 战斗事件拦截（XBattleEventRunner._execute）：返回 true 表示跳过本条指令，返回 null 表示照常执行
static func intercept(logic, c: Dictionary):
	if logic == null or logic.state == null or not XTianqi.active(logic.state):
		return null
	if EXEMPT_TROOPS.has(int(logic.troop_id)):
		return null
	var code := int(c.get("code", 0))
	var p: Array = c.get("parameters", [])
	if E1_1460_OFF:
		if code == 339 and p.size() >= 3 and int(p[0]) == 0 and int(p[2]) == 8111:
			return true
		if code == 333 and p.size() >= 3 and int(p[1]) == 0 and int(p[2]) == 1460:
			return true
	if A5_DOMAIN_OFF:
		if code == 339 and p.size() >= 3 and int(p[0]) == 0 and (A5_DOMAIN_SKILLS.has(int(p[2])) or A5_FAVOR_SKILLS.has(int(p[2]))):
			return true
	if A3_REVELATION_OFF:
		if code == 339 and p.size() >= 3 and int(p[0]) == 0 and A3_REVELATION_SKILLS.has(int(p[2])):
			return true
		if code == 313 and p.size() >= 4 and int(p[2]) == 0 and A3_REVELATION_STATES.has(int(p[3])):
			return true
	if A4_MIASMA_OFF:
		if code == 313 and p.size() >= 4 and int(p[2]) == 0 and int(p[3]) == A4_MIASMA_STATE:
			return true
	if E2_POZHEN_NORMAL_OFF:
		if code == 333 and p.size() >= 3 and int(p[1]) == 0 and int(p[2]) == E2_POZHEN_NORMAL_STATE:
			return true
	if E3_POZHEN_SHELL_OFF and XTianqiElements.POZHEN_OFF and not XTianqiElements.POZHEN_BY_TYPE:
		if code == 333 and p.size() >= 3 and int(p[1]) == 0 and E3_POZHEN_SHELL_STATES.has(int(p[2])):
			return true
	if E4_ETERNAL_OFF:
		if code == 333 and p.size() >= 3 and int(p[1]) == 0 and int(p[2]) == E4_ETERNAL_STATE:
			return true
	return null
