class_name XTianqiBuffType
extends RefCounted
## 【cc·T1029·未经审查】启封：Star_StateBook 按状态类型（备注 <BuffType: 毒>）写的两条规则，卡面写了、原来没人读：
## - 技能 <Remove BuffType>：命中后把目标身上这些类型的状态全部解除（圣光净化 2318、心灵之火 2693、解毒术 1821）。只管我方出手，敌人的招照旧不动。
## - 会的技能 <ImmunityBuff>：这些类型的状态挂不上（诅咒帷幕 2026、九天玄女 3853、肝胆如铁 4453）。
##   装备上的（圣祷 2939、沙尘护手 2940）启封装备卡没写，不接，列在 04_验证/T1029_名单.md。
## 两条都只认状态栏「减益」页签里的（XSideStatus.debuff_tab，T1020 的同一份分类）：常驻、不可净化的机制状态和增益，不洗也不免疫。
## 开关 XTianqiBase.TUNE_T1029；西游档不走这里。

static var _types := {}  # 备注全文 → 类型数组
static var _ids := {}  # 类型 → 状态号数组


static func on() -> bool:
	return XTianqiBase.TUNE_T1029 and XTianqiSkills.cards_on()


static func types(note: String, tag: String) -> Array:
	if not note.contains("<" + tag + ">"):
		return []
	var key := tag + note
	if not _types.has(key):
		_types[key] = Array(note.get_slice("<" + tag + ">", 1).get_slice("</", 0).split("\n", false)).map(func(x): return x.strip_edges()).filter(func(x): return x != "")
	return _types[key]


static func type_of(id: int) -> String:
	return str(XDB.rec("States", id).get("meta", {}).get("BuffType", "")).strip_edges()


## 这一招能从 t 身上解除的状态号
static func cleansable(skill: Dictionary, t) -> Array:
	if not on():
		return []
	var ts := types(str(skill.get("note", "")), "Remove BuffType")
	return [] if ts.is_empty() else t.state_ids.filter(func(id): return ts.has(type_of(int(id))) and XSideStatus.debuff_tab(XDB.rec("States", int(id))) \
			and not t.self_costs.has(int(id)) and not XAlienBattle.blocks_removal(t, int(id), false))  # 自己放招的代价（T1012）、异化不可驱散的：洗不掉，不算分，也不让疫源传染


## 技能命中之后。疫源压净化和效果 22 同一条
static func cleanse(logic, u, skill: Dictionary, t) -> void:
	if not (u is XActor):
		return
	for id in cleansable(skill, t):
		if not XTianqiPlagueAlien.purge_blocked(logic, u, t, int(id)):
			logic._state_remove(t, int(id))


## XActor.traits_set(14)：按类型免疫的状态号
static func resists(a) -> Array:
	var out := []
	if not on():
		return out
	for o in a.skills():
		for k in types(str(o.get("note", "")), "ImmunityBuff"):
			out.append_array(ids(k))
	return out


static func clear_cache() -> void:
	_types = {}
	_ids = {}


static func ids(type: String) -> Array:
	if not _ids.has(type):
		_ids[type] = XDB.table("States").filter(func(s): return s != null and str(s.get("meta", {}).get("BuffType", "")).strip_edges() == type and XSideStatus.debuff_tab(s)).map(func(s): return int(s.id))
	return _ids[type]
