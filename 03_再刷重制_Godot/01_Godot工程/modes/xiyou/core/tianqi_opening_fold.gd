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
					_by_key["%d:%d" % [int(row.get("troop_id", 0)), int(row.get("enemy_id", 0))]] = row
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


static func apply_troop(logic) -> void:
	if logic == null or logic.state == null or not XTianqi.active(logic.state):
		return
	var tid := int(logic.troop_id)
	if EXEMPT_TROOPS.has(tid):
		return
	data()
	for e in logic.enemies:
		if not (e is XEnemy) or not e.horseman.is_empty() or _is_unified_final(e):
			continue
		var row = _by_key.get("%d:%d" % [tid, int(e.enemy_id)])
		if row is Dictionary and row.get("parts") is Dictionary:
			e.opening_fold = (row.parts as Dictionary).duplicate(true)
			e.param_mark_dirty()
			e.recover_all()


static func param_mult(e: XEnemy, i: int) -> float:
	if e == null or e.opening_fold.is_empty() or _is_unified_final(e):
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
			m *= float((e.opening_fold[k] as Dictionary).get(field, 1.0))
	return m


## 仅因减伤状态拆除而折进生命的倍率（供敌人绝对回血按血条比例同缩，不含进攻/增伤折算）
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
		if code == 339 and p.size() >= 3 and int(p[0]) == 0 and A5_DOMAIN_SKILLS.has(int(p[2])):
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
