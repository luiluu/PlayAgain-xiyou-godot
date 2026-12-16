class_name XFormulaContext
extends RefCounted
## Trusted adapter: expressions only see detached dictionaries, never battler methods.
const PROPERTIES := "hp mp tp mhp mmp atk def mat mdf agi luk level hit eva cri cev mev mrf cnt hrg mrg trg tgr grd rec pha mcr tcr pdr mdr fdr exr shield"

static var _plans := {}

static func row(b: XBattler, skill_id := 0, requirements := {}) -> Dictionary:
	var p := {}
	var names: Array = requirements.get("properties", {}).keys() if requirements.has("bounded") else Array(PROPERTIES.split(" "))
	var methods: Dictionary = requirements.get("methods", {})
	for name in names:
		p[name] = b.get(name)
	var elements := {}
	for i in (range(XDB.system().get("elements", []).size()) if not requirements.has("bounded") or methods.has("element") else []):
		elements[str(i)] = b.element_rate(i)
	var gear := []
	if b is XActor and (not requirements.has("bounded") or methods.has("equipment_level")):
		for item in b.equip_list():
			gear.append({"kind": str(item.get("kind", "")), "baseItemId": int(item.get("base", item.get("id", 0))),
				"instanceLevel": XMagicWeapon.combat_level(item)})
	return {"properties": p, "elements": elements, "mastery": {str(skill_id): b.skillMasteryLevel(skill_id)} if not requirements.has("bounded") or methods.has("mastery") else {},
		"stateIds": b.state_ids.duplicate() if not requirements.has("bounded") or methods.has("has_state") else [], "states": b.states().map(func(s): return s.id) if not requirements.has("bounded") or methods.has("states_count") else [], "equipment": gear,
		"maxTp": b.max_tp() if not requirements.has("bounded") or methods.has("max_tp") else 200.0, "actorId": b.actor_id if b is XActor else null,
		"param": range(8).map(func(i): return b.param(i)) if not requirements.has("bounded") or methods.has("param") else [], "xparam": range(10).map(func(i): return b.xparam(i)) if not requirements.has("bounded") or methods.has("xparam") else [],
		"sparam": range(10).map(func(i): return b.sparam(i)) if not requirements.has("bounded") or methods.has("sparam") else []}

static func _collect(node, plan: Dictionary) -> void:
	if node is Dictionary:
		var op := str(node.get("op", ""))
		if op in ["property", "read"]:
			var req: Dictionary = plan[str(node.receiver)]
			if op == "property":
				req.properties[str(node.name)] = true
			else:
				req.methods[str(node.name)] = true
				if node.name in ["hp_rate", "mp_rate"]:
					for field in (["hp", "mhp"] if node.name == "hp_rate" else ["mp", "mmp"]):
						req.properties[field] = true
		for key in node:
			_collect(node[key], plan)
	elif node is Array:
		for child in node:
			_collect(child, plan)

static func capture(a: XBattler, b: XBattler, variables, switches := {}, skill_id := 0, program := {}) -> Dictionary:
	var req := {}
	if not program.is_empty():
		var key: String = program.source.sha256
		if not _plans.has(key):
			var plan := {"a": {"bounded": true, "properties": {}, "methods": {}}, "b": {"bounded": true, "properties": {}, "methods": {}}}
			_collect(program.steps, plan)
			_plans[key] = plan
		req = _plans[key]
	var first := row(a, skill_id, req.get("a", {}))
	var second := row(b, skill_id, req.get("b", {}))
	if a == b:
		first.properties.merge(second.properties)
		first.elements.merge(second.elements)
		for field in ["param", "xparam", "sparam"]:
			if first[field].is_empty():
				first[field] = second[field]
		second = first
	return {"a": first, "b": second, "v": variables, "s": switches}

## T811（挂机叠钢卡顿，O-待定）：影子不抄状态表记忆键 XBattler._states_key。键里第 5 项是数据库整张 States 表的引用
## （判表换没换用 is_same），深拷贝要把整张表抄一遍并逐层查 _detached，一次约 70 毫秒；抄出来的副本跟原表不是同一个对象，
## 影子第一次读状态表照样重算，所以抄了也白抄。不抄后影子从空键起算，读到的状态表与原来逐项相同。
## 叠钢 AI 每回合给每个佩戴者对每个敌人估伤（预览走影子），带「附加伤害」一类确认阶段小程序的状态时每次估伤要克隆两个影子。
## 回退：CLONE_SKIP_STATES_KEY = false（照旧整份深拷贝）。
static var CLONE_SKIP_STATES_KEY := true

static func clone_battler(b: XBattler) -> XBattler:
	# GDScript variables have SCRIPT_VARIABLE but no STORAGE bit. Derived parameter
	# getters share that flag, so exclude the read-only parameter facade explicitly.
	var out: XBattler = b.get_script().new()
	for property in b.get_property_list():
		if int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and (not str(property.name) in PROPERTIES.split(" ") or str(property.name) in ["hp", "mp", "tp", "shield"]):
			if CLONE_SKIP_STATES_KEY and str(property.name) == "_states_key":
				continue
			if str(property.name) in ["state_origins", "lifecycle_context"]:
				# Runtime capabilities belong to the live operation. A shadow starts
				# without origins/resources/party/RNG; never deep-copy their references
				# or weaken the generic detached-data guard for other properties.
				continue
			var value = b.get(property.name)
			if not XFormulaProgram._detached(value):
				return null
			out.set(property.name, value.duplicate(true) if value is Array or value is Dictionary else value)
	for key in b.get_meta_list():
		var value = b.get_meta(key)
		if not XFormulaProgram._detached(value):
			return null
		out.set_meta(key, value.duplicate(true) if value is Array or value is Dictionary else value)
	return out
