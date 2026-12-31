class_name XTianqiRunewords
extends RefCounted
## 【小A·T675·未经审查】天启篇符文之语核心（养成线二期 2K；私密设计仓《天启篇_原版养成线重做方案_v0.3》第三节第 2 条、
## 《天启篇_全局数值预算_v0.16》六.3／六.5／九.6 甲＋D290）。
## - 36 条配方表（tianqi_data/runewords.json）：三档 3/5/6 颗（6/16/26 层起），每条＝数段（整数百分数）＋招牌代号（招牌战斗逻辑留 T680 2L～2O）。
## - 九.6 甲单乘：攻类数段在 XDamage._calculate 单独相乘（不进技能伤／终伤词条池），治疗／掩护亦独立乘算。
## - 一人只生效一条：默认栏位最靠前的一条生效，留选条接口（set_active_slot／active_slot／active_of），不改装备页 UI。
## - 原版其余 192 条配方照旧可镶成改名，仅留外观、不带原版模板属性／特性／备注。
## - 符石过渡（STONE_TRANSITION）：符石 280～305 仅作配方材料，新镶嵌去固定属性与 xparam，老存档读时去固定属性与原版符文模板特效、不退符石、不改存档原件。
## - 全程 XTianqi.active 守卫；西游档、开关关时原样。

## 回退开关（O-707，T675）：false＝天启篇符文之语核心整体关闭，回退原版符文之语与符石行为
static var ENABLED := true
## 回退开关（O-707，同号）：false＝九.6 甲单乘关闭，attack_mult／heal_mult／guard_mult 恒返回 1.0
static var STANDALONE := true
## 回退开关（O-707，同号）：false＝符石 280～305 恢复写入与读取固定属性
static var STONE_TRANSITION := true
## 回退开关（O-714，T720）：false＝撤回 2K 减益命中（debuff_rate_add）与技能卡护盾量（shield_mult）两处实战接线，回到 2K 仅保留静态接口的已合状态
static var WIRE_DEBUFF_SHIELD := true

const DATA_PATH := "res://modes/xiyou/tianqi_data/runewords.json"
const ZHENQI_SLOT_KEY := "runeword_slot"
const BOOK_NOTE := "每人同时仅生效一条符文之语，取最靠前栏位；符石单镶无属性；神文单镶自带属性。"

static var _data := {}
static var _load_failed := false
static var _by_id := {}
static var _by_name := {}
static var _by_slot := {"weapon": [], "armor": []}
static var _armor_etypes := [2, 3, 4, 5, 6, 7, 8, 9, 10]
static var _stone_min := 280
static var _stone_max := 305


static func on(s: XState = null) -> bool:
	if not ENABLED:
		return false
	if s == null:
		s = XState.current
	return XTianqi.active(s)


static func stone_transition_on(s: XState = null) -> bool:
	if not STONE_TRANSITION or not on(s):
		return false
	return true


static func table() -> Dictionary:
	if _data.is_empty() and not _load_failed:
		if FileAccess.file_exists(DATA_PATH):
			var d = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
			if d is Dictionary:
				_set_table(d)
			else:
				_load_failed = true
		else:
			_load_failed = true
	return _data


static func _set_table(d: Dictionary) -> void:
	_data = d
	_by_id.clear()
	_by_name.clear()
	_by_slot = {"weapon": [], "armor": []}
	var rng = d.get("stone_item_range", [280, 305])
	if rng is Array and rng.size() >= 2:
		_stone_min = int(rng[0])
		_stone_max = int(rng[1])
	var ets = d.get("armor_etypes", [2, 3, 4, 5, 6, 7, 8, 9, 10])
	if ets is Array and not ets.is_empty():
		_armor_etypes = []
		for v in ets:
			_armor_etypes.append(int(v))
	for raw in d.get("recipes", []):
		if not raw is Dictionary:
			continue
		var rid := int(raw.get("id", 0))
		var nm := str(raw.get("name", ""))
		var sl := str(raw.get("slot", ""))
		if rid <= 0 or nm == "" or not (sl in ["weapon", "armor"]):
			continue
		var rec: Dictionary = (raw as Dictionary).duplicate(true)
		rec["id"] = rid
		rec["tier"] = int(raw.get("tier", 1))
		rec["pct"] = int(raw.get("pct", 0))
		var mats := []
		for m in raw.get("materials", []):
			mats.append(int(m))
		rec["materials"] = mats
		rec["_rw_active"] = true
		_by_id[rid] = rec
		_by_name[nm] = rec
		(_by_slot[sl] as Array).append(rec)


## 测试用：换表（传空字典＝下次重读磁盘）
static func reload_table(d := {}) -> void:
	_data = {}
	_load_failed = false
	_by_id.clear()
	_by_name.clear()
	_by_slot = {"weapon": [], "armor": []}
	if not d.is_empty():
		_set_table(d)


static func is_rune_stone(item_id: int) -> bool:
	if item_id <= 0:
		return false
	table()
	return item_id >= _stone_min and item_id <= _stone_max


## XGearUpgrade.apply_effects 钩子：天启篇镶嵌符石只记入 upgrades 与耗孔，不写入固定属性／xparam（西游档恒 false）
static func skip_stone_effects(item_id: int, owner: XState = null) -> bool:
	if not STONE_TRANSITION or not on(owner):
		return false
	return is_rune_stone(item_id)


static func recipe_by_id(id: int) -> Dictionary:
	table()
	var r = _by_id.get(id)
	return r if r is Dictionary else {}


static func recipe_by_name(name: String) -> Dictionary:
	table()
	var r = _by_name.get(name)
	return r if r is Dictionary else {}


static func all_recipes() -> Array:
	table()
	return (_by_slot["weapon"] as Array) + (_by_slot["armor"] as Array)


## 镶嵌图鉴用（T1010）：直接读启封实际生效的 36 条配方（[武器 21 条, 防具 15 条]），不另抄表
static func book_recipes() -> Array:
	if not on():
		return [[], []]
	table()
	return [(_by_slot["weapon"] as Array).duplicate(), (_by_slot["armor"] as Array).duplicate()]


## 镶嵌图鉴用：可镶嵌部位文字（与 _valid_gear_for_slot 同一真源：武器不限小类，防具读 armor_etypes）
static func slot_types(rec: Dictionary) -> Array:
	if not on():
		return []
	table()
	if str(rec.get("slot", "")) == "weapon":
		return ["任意武器"]
	var names: Array = XDB.system().get("equipTypes", [])
	var out := []
	for et in _armor_etypes:
		if et >= 0 and et < names.size() and str(names[et]) != "":
			out.append(str(names[et]))
	return out


## 镶嵌图鉴用：档位与颗数标签（与 tiers 配置同一真源）
static func tier_label(rec: Dictionary) -> String:
	if not on():
		return ""
	var tr := int(rec.get("tier", 1))
	return "第 %d 层起 · %d 颗" % [unlock_floor(tr), (rec.get("materials", []) as Array).size()]


## 镶嵌图鉴用：数段文字（与 attack_mult／heal_mult／guard_mult／shield_mult／debuff_rate_add 同一真源）
static func stat_line(rec: Dictionary) -> String:
	if not on():
		return ""
	var sk := str(rec.get("stat_kind", "none"))
	var pct := int(rec.get("pct", 0))
	if sk == "" or sk == "none" or pct <= 0:
		return ""
	var kdef = table().get("stat_kinds", {}).get(sk, {})
	var mode := str(kdef.get("mode", "")) if kdef is Dictionary else ""
	var nm := stat_kind_name(sk)
	if nm == "":
		return ""
	if mode == "guard":
		return "%s −%d%%" % [nm, pct]
	if mode == "damage":
		return ("%s +%d%%" if nm.ends_with("伤害") else "%s伤害 +%d%%") % [nm, pct]
	return "%s +%d%%" % [nm, pct]


## 镶嵌图鉴用：完整效果行（数段＋招牌＋全队同名不叠）
static func effect_lines(rec: Dictionary) -> Array:
	if not on():
		return []
	var out := []
	var sl := stat_line(rec)
	if sl != "":
		out.append(sl)
	var sname := str(rec.get("signature_name", ""))
	var sdesc := str(rec.get("signature_desc", ""))
	if sname != "" or sdesc != "":
		out.append("招牌·%s：%s" % [sname, sdesc] if sname != "" else sdesc)
	if bool(rec.get("team_unique", false)):
		out.append("全队同名不叠。")
	return out


static func unlock_floor(tier: int) -> int:
	var tiers = table().get("tiers", {})
	if tiers is Dictionary and tiers.has(str(tier)):
		return int((tiers[str(tier)] as Dictionary).get("unlock_floor", 6))
	return 6


## 当前存档最高到达层（变量 20，至少 1；与 XTianqiMoney.top_floor／XTianqiSecrets.ev54_top_floor 同口径）
static func top_floor(s: XState = null) -> int:
	if s == null:
		s = XState.current
	return maxi(1, int(s.variable(20))) if s != null else 1


static func tier_unlocked(tier: int, s: XState = null) -> bool:
	return top_floor(s) >= unlock_floor(tier)


## 镶嵌预检（T1010 P2-2）：向 gear 镶入 item_id 后，若恰好凑成一条当前最高到达层尚未解锁的 36 条启封符文之语
## （装备尚无符文之语、部位符合、层数未达 unlock_floor、且结尾拼出该配方），返回该配方字典；否则返回 {}。
static func locked_recipe_if_inlay(gear: Dictionary, item_id: int, s: XState = null) -> Dictionary:
	if not on(s) or gear.is_empty() or item_id <= 0:
		return {}
	if not (gear.get("runewords", []) as Array).is_empty():
		return {}
	var kind := str(gear.get("kind", ""))
	if not (kind in ["weapon", "armor"]) or not _valid_gear_for_slot(gear, kind):
		return {}
	table()
	var mats: Array = (gear.get("upgrades", []) as Array).map(func(u): return int(u.get("item", 0)) if u is Dictionary else 0)
	mats.append(item_id)
	var cur_floor := top_floor(s)
	var best := {}
	for r in _by_slot[kind]:
		var tr := int(r.get("tier", 1))
		if cur_floor >= unlock_floor(tr):
			continue
		var ids: Array = r.get("materials", [])
		if ids.is_empty() or ids.size() > mats.size():
			continue
		if mats.slice(mats.size() - ids.size()) != ids:
			continue
		if best.is_empty() or ids.size() > (best.get("materials", []) as Array).size():
			best = r
	return best


static func _valid_gear_for_slot(gear: Dictionary, slot: String) -> bool:
	var kind := str(gear.get("kind", ""))
	if slot == "weapon":
		return kind == "weapon"
	if slot == "armor":
		if kind != "armor" or int(gear.get("atypeId", 0)) <= 0:
			return false
		table()
		return _armor_etypes.has(int(gear.get("etypeId", 0)))
	return false


## XRunewords._recipes 钩子：天启篇返回当前最高到达层已开放档位的有效配方（6／16／26 层解锁，不限武器小类，老档已做成不收回）＋ 其余 192 条原版外观配方
static func recipes_for(gear: Dictionary, s: XState = null) -> Array:
	if not on(s):
		return []
	table()
	var out := []
	var cur_floor := top_floor(s)
	var kind := str(gear.get("kind", ""))
	if kind in ["weapon", "armor"] and _valid_gear_for_slot(gear, kind):
		for r in _by_slot[kind]:
			if cur_floor >= unlock_floor(int(r.get("tier", 1))):
				out.append(r)
	var db = XDB.table("Runewords")
	if db is Array:
		for raw in db:
			if not raw is Dictionary or (raw.get("materials", []) as Array).is_empty():
				continue
			var rid := int(raw.get("id", 0))
			if _by_id.has(rid):
				continue
			if XRunewords.template_id(raw, gear) == 0:
				continue
			var c: Dictionary = (raw as Dictionary).duplicate(false)
			c["_rw_cosmetic"] = true
			out.append(c)
	return out


## XRunewords.match_recipe 钩子：天启篇优先匹配 36 条有效配方（最长优先），未命中再匹配 192 条外观配方
static func match_recipe(gear: Dictionary, materials: Array) -> Dictionary:
	if not on():
		return {}
	var best_active := {}
	var best_cosmetic := {}
	for recipe in recipes_for(gear):
		var ids: Array = (recipe.materials as Array).map(func(v): return int(v))
		if ids.size() > materials.size():
			continue
		if materials.slice(materials.size() - ids.size()) != ids:
			continue
		if bool(recipe.get("_rw_active", false)):
			if best_active.is_empty() or ids.size() > (best_active.materials as Array).size():
				best_active = recipe
		else:
			if best_cosmetic.is_empty() or ids.size() > (best_cosmetic.materials as Array).size():
				best_cosmetic = recipe
	return best_active if not best_active.is_empty() else best_cosmetic


## XRunewords.can_grow 钩子：36 条有效配方已匹配时，只看能否继续长成更长的 36 条有效配方，不被 192 条外观配方截留
static func can_grow(gear: Dictionary, materials: Array, start: int, length: int, only_active: bool) -> bool:
	if not on():
		return false
	var left := maxi(0, int(gear.get("upgradeSlots", 0)))
	if left == 0:
		return false
	var k := materials.size() - start
	var head := materials.slice(start)
	for r in recipes_for(gear):
		if only_active and not bool(r.get("_rw_active", false)):
			continue
		var z: Array = (r.materials as Array).map(func(v): return int(v))
		if z.size() > maxi(k, length) and z.size() - k <= left and z.slice(0, k) == head:
			return true
	return false


## XRunewords.check 钩子：天启篇做成符文之语只写名字与 runewords 编号（36 条读新表，192 条纯外观），不合并原版模板属性／特性／备注
static func apply_crafted(gear: Dictionary, recipe: Dictionary) -> bool:
	if not on():
		return false
	if recipe.is_empty():
		return false
	var rname := str(recipe.get("name", ""))
	if rname == "":
		var tid := XRunewords.template_id(recipe, gear)
		if tid > 0:
			var tpl := XDB.rec("Weapons" if str(gear.get("kind", "")) == "weapon" else "Armors", tid)
			rname = str(tpl.get("name", ""))
	if rname == "":
		return false
	gear["runewordName"] = rname
	gear["runewords"] = [int(recipe.get("id", 0))]
	gear["_rw_clean"] = true
	gear["name"] = rname + str(gear.get("baseName", gear.get("name", ""))) + (" (+%d)" % int(gear.get("boostCount", 0)) if int(gear.get("boostCount", 0)) > 0 else "")
	return true


## 这件装备对应的 36 条有效配方（不在 36 条内或无符文返回 {}）
static func recipe_of_gear(eq) -> Dictionary:
	if not eq is Dictionary:
		return {}
	table()
	var rws = eq.get("runewords", [])
	if rws is Array and not (rws as Array).is_empty():
		var by_id := recipe_by_id(int(rws[0]))
		if not by_id.is_empty():
			return by_id
	var rname := str(eq.get("runewordName", ""))
	if rname != "":
		var by_nm := recipe_by_name(rname)
		if not by_nm.is_empty():
			return by_nm
	return {}


## 角色身上所有带 36 条有效符文之语的装备（按 equips 栏位顺序）：[{slot, gear, recipe}]
static func equipped_runewords(a) -> Array:
	var out := []
	if not (a is XActor):
		return out
	var actor := a as XActor
	for i in actor.equips.size():
		var eq = actor.equips[i]
		if not eq is Dictionary:
			continue
		var rec := recipe_of_gear(eq)
		if not rec.is_empty():
			out.append({"slot": i, "gear": eq, "recipe": rec})
	return out


## 选条接口（装备页 UI 后续接）：指定角色生效哪个装备栏的符文之语；slot_idx < 0 表示恢复默认（最靠前一条）
static func set_active_slot(a, slot_idx: int, s: XState = null) -> bool:
	if not on(s) or not (a is XActor):
		return false
	var actor := a as XActor
	if slot_idx < 0:
		if not actor.zhenqi.is_empty():
			actor.zhenqi.erase(ZHENQI_SLOT_KEY)
		actor.refresh_passive()
		return true
	if slot_idx >= actor.equips.size() or not (actor.equips[slot_idx] is Dictionary):
		return false
	if recipe_of_gear(actor.equips[slot_idx]).is_empty():
		return false
	XZhenqi.data(actor)[ZHENQI_SLOT_KEY] = slot_idx
	actor.refresh_passive()
	return true


## 当前生效的装备栏位号；没有有效符文之语返回 -1
static func active_slot(a, s: XState = null) -> int:
	if not on(s) or not (a is XActor):
		return -1
	var list := equipped_runewords(a)
	if list.is_empty():
		return -1
	var chosen := int((a as XActor).zhenqi.get(ZHENQI_SLOT_KEY, -1))
	if chosen >= 0:
		for e in list:
			if int(e.slot) == chosen:
				return chosen
	return int(list[0].slot)


## 当前对角色生效的那一条符文之语（一人只生效一条）；返回配方字典（含 slot 键）或 {}
static func active_of(a, s: XState = null) -> Dictionary:
	if not on(s) or not (a is XActor):
		return {}
	var sl := active_slot(a, s)
	if sl < 0:
		return {}
	var eq = (a as XActor).equips[sl]
	var rec := recipe_of_gear(eq)
	if rec.is_empty():
		return {}
	var out := rec.duplicate(false)
	out["slot"] = sl
	return out


## 给 XTianqiRingStyle.runeword_hook 用：角色身上是否有一条生效的 36 条符文之语
static func has_active(a) -> bool:
	if not on():
		return false
	return not active_of(a).is_empty()


## 全队同名不叠查询（供 T680 2L～2O 招牌使用）：返回 {signature: 生效角色 actor_id}，靠前出战位优先
static func team_active_signatures(s: XState = null) -> Dictionary:
	if not on(s):
		return {}
	if s == null:
		s = XState.current
	var out := {}
	if s == null:
		return out
	for m in s.battle_members():
		var rec := active_of(m)
		if rec.is_empty():
			continue
		var sig := str(rec.get("signature", ""))
		if sig == "":
			continue
		if bool(rec.get("team_unique", false)):
			if not out.has(sig):
				out[sig] = int(m.actor_id)
		else:
			out[sig + "#" + str(int(m.actor_id))] = int(m.actor_id)
	return out


# ---- 招式类别匹配与九.6 甲单乘 ----

static func matches_skill(stat_kind: String, item: Dictionary, actor = null) -> bool:
	if stat_kind == "" or stat_kind == "none" or item.is_empty():
		return false
	# T675（核查 P3-2）：只认技能（带 stypeId），道具（含回血／回蓝药及与技能同号道具）一律不吃数段
	if not item.has("stypeId"):
		return false
	var sid := int(item.get("id", 0))
	var sp := XTianqiSkills.spec(sid)
	var kd := str(sp.get("kind", ""))
	var tags: Array = sp.get("tags", [])
	var scope := int(item.get("scope", 0))
	var dmg = item.get("damage", {})
	var dmg_type := int((dmg as Dictionary).get("type", 0)) if dmg is Dictionary else 0
	var is_dmg := dmg_type in [1, 2, 5, 6]
	# T893／T897（D512／D516）：启封下双轴判类统一读 XTianqiSkillCategory（档次 tier_of × 用途 role_of）
	# 写「伤害」的数段（normal／ult）只认伤害招（role == "damage"），带少量伤害的辅助招不吃凡／玄／天伤害数段；
	# 治疗（heal）改问用途 role_of == "heal"。
	var use_cat := XTianqiSkillCategory.on()
	var tier := XTianqiSkillCategory.tier_of(actor, sid) if use_cat else ""
	var role := XTianqiSkillCategory.role_of(actor, sid) if use_cat else ""
	var is_sub := XTianqiSkillCategory.is_followup_sub(actor, sid) if use_cat else false
	match stat_kind:
		"basic":
			if use_cat and tier != "":
				return tier == "basic"
			return sid == 1 or kd == "普攻" or kd.begins_with("普攻")
		"normal":
			if use_cat and tier != "":
				return not is_sub and not kd.begins_with("终式") and role == "damage" and tier in ["fanji", "xuanji"]
			# T675（v0.16 六.5 第一步放宽对口）：补齐原表遗漏的「爆发／变招」类，使常规／爆发轮转招统一归口，保持九.6 甲 ×1.15 不抬数
			return kd.begins_with("常规") or kd.begins_with("爆发") or kd.begins_with("变招")
		"ult":
			if use_cat and tier != "":
				return not is_sub and ((tier == "tianji" and role == "damage") or kd.begins_with("终式"))
			return kd.begins_with("大招") or kd.begins_with("终式")
		"followup":
			return kd.begins_with("追加") or kd.begins_with("追击")
		"aoe":
			if use_cat:
				if not is_dmg or role != "damage":
					return false
				# 定案：「单体＋全体」的 16 招（主目标多段＋其余波及）按单体算，不归 aoe
				if XTianqiSkillCategory.scope_key(item, actor) == "single_and_all":
					return false
				var eff_sc := XTianqiSkillCategory.actual_scope(item, actor)
				return eff_sc in [2, 3, 4, 5, 6] or kd.contains("全体") or kd.contains("随机")
			return is_dmg and (scope in [2, 3, 4, 5, 6] or kd.contains("全体") or kd.contains("随机"))
		"single":
			if use_cat:
				if not is_dmg or role != "damage" or sid == 1:
					return false
				# 定案：「单体＋全体」的 16 招在符文之语中按单体技结算
				if XTianqiSkillCategory.scope_key(item, actor) == "single_and_all":
					return true
				var eff_sc := XTianqiSkillCategory.actual_scope(item, actor)
				return eff_sc == 1 and not kd.contains("全体") and not kd.contains("随机")
			return is_dmg and sid != 1 and scope == 1 and not kd.contains("全体") and not kd.contains("随机")
		"dot":
			return tags.has("持续伤害")
		"debuff":
			return tags.has("减益")
		"heal":
			if use_cat and role != "":
				return role == "heal"
			# T675（核查 P3-2）：只认 HP 治疗（dmg_type==3 或卡类含治疗且非回蓝），回蓝（dmg_type==4）不算治疗
			return dmg_type == 3 or (dmg_type != 4 and kd.contains("治疗"))
		"shield":
			return kd == "护盾" or sp.has("shield")
		_:
			return false


## T897（D516）：写「施放玄技后」「施放天技后」而不提伤害的效果（如卓越·余威 afterglow）——
## 按档次判，不限用途，治疗／复活／辅助天技与玄技也算；不占行动（free_action）的招不算（如诸葛切五行 10755）；
## 关开关或西游档回退旧口径。
static func matches_cast_tier(tier_key: String, item: Dictionary, actor = null) -> bool:
	if tier_key == "" or item.is_empty() or not item.has("stypeId"):
		return false
	var sid := int(item.get("id", 0))
	var sp := XTianqiSkills.spec(sid)
	if bool(sp.get("free_action", false)):
		return false
	var kd := str(sp.get("kind", ""))
	if XTianqiSkillCategory.on():
		if XTianqiSkillCategory.is_followup_sub(actor, sid):
			return false
		var tier := XTianqiSkillCategory.tier_of(actor, sid)
		if tier_key == "tianji":
			return tier == "tianji" or kd.begins_with("终式")
		return tier == tier_key
	if tier_key == "tianji":
		return matches_skill("ult", item, actor)
	if tier_key == "basic":
		return matches_skill("basic", item, actor)
	return false


## 符文之语数段类别的玩家显示名（启封下从 XTianqiSkillCategory 读，不写死旧叫法）
static func stat_kind_name(stat_kind: String) -> String:
	if XTianqiSkillCategory.on():
		var mapped := XTianqiSkillCategory.runeword_kind_name(stat_kind)
		if mapped != "":
			return mapped
		if stat_kind == "heal":
			return XTianqiSkillCategory.display_name("heal") + "量"
	var kdef = table().get("stat_kinds", {}).get(stat_kind, {})
	return str(kdef.get("name", "")) if kdef is Dictionary else ""


## T681（3C 补接 2K 劫印）：生效符文之语「数」段按境支劫印整数放大 ×1.5（西游档／关开关恒原值）
static func _effective_pct(a, rec: Dictionary) -> int:
	var base := int(rec.get("pct", 0))
	return XTianqiBrandRealm.runeword_num_scaled_pct(a, base) if base > 0 else base


## XDamage._calculate 候选循环用（九.6 甲）：对口攻类招式独立相乘，不进技能伤／终伤词条池。
## 只对天启篇我方打敌人且 STANDALONE 与 ENABLED 开着时生效；西游档、开关关恒返回 1.0（发行空壳照首句生成 return 1.0）。
static func attack_mult(a, b, item: Dictionary) -> float:
	if not STANDALONE or not on() or not (a is XActor) or b is XActor:
		return 1.0
	var rec := active_of(a)
	if rec.is_empty():
		return 1.0
	var pct := _effective_pct(a, rec)
	if pct <= 0:
		return 1.0
	var sk := str(rec.get("stat_kind", ""))
	# T1010 P2-1：持续伤害数段（入殓师 +10%／致残之毒 +15%）作用于持续伤害每一跳（dot_bonus_pct／dot_mult），
	# 不乘直击，避免直击与由直击派生的元素灼烧／寄生／冻伤重复乘算。
	if sk == "dot":
		return 1.0
	var kdef = table().get("stat_kinds", {}).get(sk, {})
	if not (kdef is Dictionary) or str(kdef.get("mode", "")) != "damage":
		return 1.0
	if not matches_skill(sk, item, a):
		return 1.0
	return 1.0 + float(pct) / 100.0


## T1010 P2-1：持续伤害数段加成百分点（入殓师 +10、致残之毒 +15，含 3C 劫印放大）；
## 与七印白印 dot_dealt_pct、破局武器余烬枝 dot_bonus_pct 同池相加；西游档／关开关恒返回 0.0（发行空壳照首句生成 return 0.0）。
static func dot_bonus_pct(a) -> float:
	if not STANDALONE or not on() or not (a is XActor):
		return 0.0
	var rec := active_of(a)
	if rec.is_empty() or str(rec.get("stat_kind", "")) != "dot":
		return 0.0
	return float(maxi(0, _effective_pct(a, rec)))


## T1010 P2-1：持续伤害每跳独立倍率（XExtDot／XStateEffects／负再生持续伤害用）；西游档／关开关恒返回 1.0（发行空壳照首句生成 return 1.0）。
static func dot_mult(a) -> float:
	if not STANDALONE or not on() or not (a is XActor):
		return 1.0
	var pct := dot_bonus_pct(a)
	return 1.0 + pct / 100.0 if pct > 0.0 else 1.0


## XDamage._healing 用：治疗量数段独立相乘；西游档、开关关恒返回 1.0（发行空壳照首句生成 return 1.0）。
static func heal_mult(a, item: Dictionary) -> float:
	if not STANDALONE or not on() or not (a is XActor):
		return 1.0
	var rec := active_of(a)
	if rec.is_empty() or str(rec.get("stat_kind", "")) != "heal":
		return 1.0
	var pct := _effective_pct(a, rec)
	if pct <= 0 or not matches_skill("heal", item, a):
		return 1.0
	return 1.0 + float(pct) / 100.0


## 掩护／防御时承伤降低乘区（XDamage._calculate 用，防御状态 is_guard 与替队友挡 substitute_for 两者都算）；西游档、开关关恒返回 1.0。
static func guard_mult(b, options: Dictionary = {}) -> float:
	if not STANDALONE or not on() or not (b is XActor):
		return 1.0
	var guarding := (b as XBattler).is_guard() or bool(options.get("substituted", false))
	if not guarding:
		var lg = options.get("tianqi_logic")
		if lg is XBattleLogic and (lg as XBattleLogic).is_substituting(b):
			guarding = true
	if not guarding:
		return 1.0
	var rec := active_of(b)
	if rec.is_empty() or str(rec.get("stat_kind", "")) != "guard":
		return 1.0
	var pct := _effective_pct(b, rec)
	if pct <= 0:
		return 1.0
	return maxf(0.0, 1.0 - float(pct) / 100.0)


## 护盾量倍率接口（T675 2K；T720 经 battle_shield_mult 接进 XTianqiSkills.after_formula 技能卡重构护盾）
static func shield_mult(a) -> float:
	if not STANDALONE or not on() or not (a is XActor):
		return 1.0
	var rec := active_of(a)
	if rec.is_empty() or str(rec.get("stat_kind", "")) != "shield":
		return 1.0
	var pct := _effective_pct(a, rec)
	return 1.0 + float(maxi(0, pct)) / 100.0


## 减益命中附加值接口（0～1 小数；T675 2K；T720 经 battle_debuff_rate_add 接进 XBattleLogic 减益结算）
static func debuff_rate_add(a, item: Dictionary) -> float:
	if not on() or not (a is XActor):
		return 0.0
	var rec := active_of(a)
	if rec.is_empty() or str(rec.get("stat_kind", "")) != "debuff":
		return 0.0
	var pct := _effective_pct(a, rec)
	if pct <= 0 or not matches_skill("debuff", item):
		return 0.0
	return float(pct) / 100.0


## T720 战斗实战入口：技能卡护盾量倍率（受 WIRE_DEBUFF_SHIELD、STANDALONE 与 XTianqi.active 守卫；西游档／关开关恒返回 1.0）
static func battle_shield_mult(a) -> float:
	if not WIRE_DEBUFF_SHIELD or not STANDALONE or not on() or not (a is XActor):
		return 1.0
	return shield_mult(a)


## T720 战斗实战入口：减益命中附加值（受 WIRE_DEBUFF_SHIELD 与 XTianqi.active 守卫；西游档／关开关恒返回 0.0）
static func battle_debuff_rate_add(a, item: Dictionary) -> float:
	if not WIRE_DEBUFF_SHIELD or not on() or not (a is XActor):
		return 0.0
	return debuff_rate_add(a, item)


static var _re_deb_buff_tag := RegEx.create_from_string("(?i)<BuffType\\s*:\\s*([^>]+)>")
static var _re_deb_good_tag := RegEx.create_from_string("(?i)(增益|强化|祝福|buff)")
static var _re_deb_g_shuxing := RegEx.create_from_string("(?is)<G_ShuXing>(.*?)</G_ShuXing>")
static var _re_deb_neg_attr := RegEx.create_from_string("=\\s*-\\s*[1-9]\\d*")


## T720 R1（P2-1）：天启篇 2K 减益命中专用的减益状态判定（不改 XBattleEval.harmful_state，西游档零改动）。
## 在 XBattleEval.harmful_state 基础上补齐天启篇显式「异常」标、元素易伤（code 11 > 1.0）、特殊能力值减益（code 23：
## 受治疗 rec / 防御 grd / 药理 pha / 充能 tcr < 1.0，耗蓝 mcr / 承伤 pdr/mdr/fdr > 1.0，如坏死 10806／鹿 911）、
## 封印技能特性（code 42/44，如封脉 1829）与 <G_ShuXing> 负属性（如冰冷III 24）；排除死亡与增益状态。
static func is_debuff_state(id: int) -> bool:
	if id <= 1:
		return false
	var st := XDB.rec("States", id)
	if st.is_empty():
		return false
	if XSideStatus.unified():
		return XSideStatus.debuff_tab(st)  # T1020 返修 1
	var tk := str(st.get("tianqiKind", ""))
	if tk == "异常":
		return true
	if tk == "增益":
		return false
	if XBattleEval.harmful_state(id):
		return true
	var note := str(st.get("note", ""))
	var tag := _re_deb_buff_tag.search(note)
	if tag != null and _re_deb_good_tag.search(tag.get_string(1)) != null:
		return false
	for t in st.get("traits", []):
		var code := int(t.get("code", 0))
		var did := int(t.get("dataId", -1))
		var val := float(t.get("value", 0.0))
		if code == XBattler.TRAIT_ELEMENT_RATE and val > 1.0:
			return true
		if code == XBattler.TRAIT_SPARAM and ((did in [1, 2, 3, 5] and val < 1.0) or (did in [4, 6, 7, 8] and val > 1.0)):
			return true
		if code in [42, 44]:
			return true
	var gs := _re_deb_g_shuxing.search(note)
	if gs != null and _re_deb_neg_attr.search(gs.get_string(1)) != null:
		return true
	return false


# ---- T720 实战接线触发计数（默认关闭，仅消融与专项探针显式开启，零常态开销） ----
static var _wire_audit_active := false
static var _wire_audit := {}
static var _wire_expect_target = null
static var _wire_landed := false


static func begin_wire_audit() -> void:
	if not on():
		return
	_wire_audit_active = true
	_wire_expect_target = null
	_wire_landed = false
	_wire_audit = {
		"debuff_state_eval": 0, "debuff_state_resisted": 0, "debuff_state_applied": 0, "debuff_state_flipped": 0,
		"debuff_param_eval": 0, "debuff_param_applied": 0, "debuff_param_flipped": 0,
		"shield_eval": 0, "shield_base_total": 0.0, "shield_final_total": 0.0, "shield_bonus_total": 0.0,
	}


static func end_wire_audit() -> Dictionary:
	_wire_expect_target = null
	_wire_landed = false
	if not _wire_audit_active:
		return {}
	_wire_audit_active = false
	var snap := _wire_audit.duplicate(true)
	_wire_audit = {}
	return snap


## T720 R1（P2-2）：在 _state_add / sequence_buff 前武装目标，仅当状态／能力弱化真正通过全部拦截上身后才置 landed。
static func arm_wire_land(target) -> void:
	if not _wire_audit_active:
		return
	_wire_expect_target = target
	_wire_landed = false


static func note_wire_landed(target) -> void:
	if not _wire_audit_active or _wire_expect_target == null:
		return
	if is_same(target, _wire_expect_target):
		_wire_landed = true


static func take_wire_land() -> bool:
	var ok := _wire_landed
	_wire_expect_target = null
	_wire_landed = false
	return ok


static func record_debuff_wire(kind: String, base_chance: float, final_chance: float, roll: float, applied: bool, resisted := false) -> void:
	if not _wire_audit_active:
		return
	var pfx := "debuff_%s_" % kind
	_wire_audit[pfx + "eval"] = int(_wire_audit.get(pfx + "eval", 0)) + 1
	if resisted and kind == "state":
		_wire_audit["debuff_state_resisted"] = int(_wire_audit.get("debuff_state_resisted", 0)) + 1
	if applied:
		_wire_audit[pfx + "applied"] = int(_wire_audit.get(pfx + "applied", 0)) + 1
	if applied and roll >= base_chance and roll < final_chance:
		_wire_audit[pfx + "flipped"] = int(_wire_audit.get(pfx + "flipped", 0)) + 1


static func record_shield_wire(base_sh: float, final_sh: float) -> void:
	if not _wire_audit_active:
		return
	_wire_audit["shield_eval"] = int(_wire_audit.get("shield_eval", 0)) + 1
	_wire_audit["shield_base_total"] = float(_wire_audit.get("shield_base_total", 0.0)) + base_sh
	_wire_audit["shield_final_total"] = float(_wire_audit.get("shield_final_total", 0.0)) + final_sh
	_wire_audit["shield_bonus_total"] = float(_wire_audit.get("shield_bonus_total", 0.0)) + maxf(0.0, final_sh - base_sh)


# ---- 老存档读时过渡视图（XTianqiGear.stat_list 调，不改原装备实例） ----

## 查找老装备原版符文之语模板记录（Weapons／Armors）；干净新件或无符文返回 {}
static func legacy_template(eq: Dictionary) -> Dictionary:
	if bool(eq.get("_rw_clean", false)):
		return {}
	var rws = eq.get("runewords", [])
	var rname := str(eq.get("runewordName", ""))
	if (not rws is Array or (rws as Array).is_empty()) and rname == "":
		return {}
	var kind := str(eq.get("kind", ""))
	if kind == "":
		kind = "weapon" if eq.has("wtypeId") else "armor"
	var probe := eq
	if str(eq.get("kind", "")) != kind:
		probe = eq.duplicate(false)
		probe["kind"] = kind
	var tbl := "Weapons" if kind == "weapon" else "Armors"
	var db = XDB.table("Runewords")
	if not db is Array:
		return {}
	for r in db:
		if not r is Dictionary:
			continue
		var rid := int(r.get("id", -1))
		var tid := XRunewords.template_id(r, probe)
		if tid <= 0:
			continue
		if rws is Array and not (rws as Array).is_empty() and int(rws[0]) == rid:
			return XDB.rec(tbl, tid)
		if (not rws is Array or (rws as Array).is_empty()) and rname != "":
			var cand := XDB.rec(tbl, tid)
			if str(cand.get("name", "")) == rname:
				return cand
	return {}


## 老装备原版符文之语曾写入 params 的八项（XTianqiGear._compute_core 算残差时扣除，防通过 resid 漏出）
static func legacy_params(eq: Dictionary) -> Array:
	if eq.has("_rw_legacy_params") and eq._rw_legacy_params is Array:
		return eq._rw_legacy_params
	var tpl := legacy_template(eq)
	return tpl.get("params", []) if not tpl.is_empty() else []


static func _old_297_count(eq: Dictionary) -> int:
	if not STONE_TRANSITION or str(eq.get("kind", "")) != "weapon":
		return 0
	var cnt := 0
	for u in eq.get("upgrades", []):
		if u is Dictionary and int(u.get("item", 0)) == 297 and not bool(u.get("no_stat", false)):
			cnt += 1
	return cnt


static func _has_runeword_mark(eq: Dictionary) -> bool:
	var rws = eq.get("runewords", [])
	return (rws is Array and not (rws as Array).is_empty()) or str(eq.get("runewordName", "")) != ""


## XTianqiGear.stat_list 钩子：
## 1) 老存档已镶 297 符石:精准 的武器视图扣去其 +1% 命中特性；
## 2) 带符文之语的装备视图剥离原版符文模板特性／备注／元素增幅，并去掉视图上的 runewords／runewordName 标记，
##    让 tianqi_ledger 按底装备原桶记账（避免把未写入的新件误当老件倒扣），原实例与存档一字不动。
static func views(list: Array) -> Array:
	if not on():
		return list
	var out := []
	for e in list:
		if not e is Dictionary:
			out.append(e)
			continue
		var has_rw := _has_runeword_mark(e)
		var c297 := _old_297_count(e)
		if not has_rw and c297 <= 0:
			out.append(e)
			continue
		var v: Dictionary = e.duplicate(false)
		var smult := XTianqiOrbs.sword_mult(e)
		if c297 > 0:
			var ts: Array = (e.get("traits", []) as Array).duplicate(true)
			var rem := 0.01 * float(c297) * smult
			for i in range(ts.size() - 1, -1, -1):
				var t = ts[i]
				if t is Dictionary and int(t.get("code", -1)) == 22 and int(t.get("dataId", -1)) == 0 and not t.has("_codexOrb"):
					var nv := float(t.get("value", 0.0)) - rem
					if absf(nv) < 1e-6:
						ts.remove_at(i)
					else:
						t["value"] = nv
					break
			v["traits"] = ts
		if has_rw:
			var tpl := legacy_template(e)
			if not tpl.is_empty():
				v["_rw_legacy_params"] = (tpl.get("params", []) as Array).duplicate()
				# 剥离原版模板 traits（按 code/dataId/value 一对一删，兼容小猫持剑翻倍，不动本体和宝珠）
				var t_tpl: Array = tpl.get("traits", [])
				if not t_tpl.is_empty():
					var cur_t: Array = (v.get("traits", []) as Array).duplicate(true)
					for rt in t_tpl:
						if not rt is Dictionary:
							continue
						var rc := int(rt.get("code", -1))
						var rd := int(rt.get("dataId", -1))
						var rv := float(rt.get("value", 0.0))
						var rv_scaled := (1.0 + (rv - 1.0) * smult) if rc == 21 else (rv * smult if rc == 22 else rv)
						for i in range(cur_t.size() - 1, -1, -1):
							var ct = cur_t[i]
							if ct is Dictionary and not ct.has("_codexOrb") and int(ct.get("code", -1)) == rc and int(ct.get("dataId", -1)) == rd and (absf(float(ct.get("value", 0.0)) - rv_scaled) < 1e-6 or absf(float(ct.get("value", 0.0)) - rv) < 1e-6):
								cur_t.remove_at(i)
								break
					v["traits"] = cur_t
				# 剥离原版模板 note 后缀
				var tnote := str(tpl.get("note", ""))
				if tnote != "":
					var cur_n := str(v.get("note", ""))
					var suf := "\n" + tnote
					var pos := cur_n.rfind(suf)
					if pos >= 0:
						v["note"] = cur_n.substr(0, pos) + cur_n.substr(pos + suf.length())
					elif cur_n.contains(tnote):
						v["note"] = cur_n.replace(tnote, "")
				# 剥离原版模板 yep 元素增幅（小猫持剑视图按 smult 同倍扣）
				var tyep = tpl.get("yep", {})
				if tyep is Dictionary and not (tyep as Dictionary).is_empty():
					var vyep: Dictionary = (v.get("yep", {}) as Dictionary).duplicate(true)
					for pool_k in ["elementAmplify", "elementAmplifyN"]:
						var tp = tyep.get(pool_k, {})
						if tp is Dictionary and vyep.get(pool_k) is Dictionary:
							var vp: Dictionary = vyep[pool_k]
							for ek in tp:
								var ks := str(ek)
								if vp.has(ks):
									var nv := float(vp[ks]) - float(tp[ek]) * smult
									if absf(nv) < 1e-6:
										vp.erase(ks)
									else:
										vp[ks] = nv
							vyep[pool_k] = vp
					v["yep"] = vyep
			v.erase("runewords")
			v.erase("runewordName")
		out.append(v)
	return out
