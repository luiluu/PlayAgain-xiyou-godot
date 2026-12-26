class_name XAffixAbsorb
extends RefCounted
## 【cc·未经审查】专武·特效吸取（正式西游 v0.30 起 installAbyssMerchantRuntime 的 M.absorbCapacity／absorptions／absorbView／
## extraAffixes／absorb，v0.36 起多槽；技能 10455 在技能页用 → CodexAbyssMerchant.openAbsorb → Scene_Merchant29 的 absorb 模式）。
## - 开放专武＝武器备注 <req_actors: …> 里有可用角色的（XActor.absorb_owners）；槽位按所属角色里最高等级开放：1 级一条、35 级两条、60 级三条。
## - 吸取记在专武实例的 _codexAbsorbed29（数组，每格 {db, id} 或 null；旧单条描述照认），随存档保存。
## - 效果视图（absorbView）：开放槽位里的特效按 DreamX 前缀合并（XGear.combine）进专武的复制品；角色 equip_list 返回视图
##   （原版 Game_Actor.equips 包装），算能力值、特性、备注都用它；改装备本身（镶嵌、升级、登记、锁定、熔炼）的地方用 XActor.raw_equip_list／real。
## - 额外特效（extraAffixes）：商人抽出的装备只认抽到的那条（_codexExtraAffix29）；其它装备认备注里含有某条商人特效的全部
##   「Mod特效／神话特效」行的那些特效（按 params、traits、note 去重）。
## - 吸取：材料须在背包、没装备、名字不带 [锁定]；扣掉材料，选定槽位写入（替换只影响该槽）。出错照原版文字，失败不扣材料。
## 与原版的差别：原版视图合并后再跑一遍 processYanflyTags（备注重新解析）；重制的词缀合并已经合并解析好的 meta／yep，不再重解析。
##
## 【cc·未经审查】圣诞 H 卡（T803，D373／D374；依据私密设计仓 重制设定/圣诞活动_v0.6_整理稿.md 第三节、接口审 3.3 与第六节 H 行）：
## - 袜中藏珍：圣诞老人的红袜子（XXmas.ARMOR_STOCKING，神武栏）也是吸取目标，只在西游档。槽位按「当前穿戴者」等级开（1／35／60 → 1／2／3 格）；
##   没穿的袜子开 0 格（只展示已存内容、不能吸）。换成低级穿戴者时高格只停用不清，换回恢复。XActor.equip_list 把自己作为穿戴者传进 view()，
##   说明卡等不带穿戴者的调用按实例引用在本档全部角色身上反查。入口：穿着红袜子的角色技能表里列出 10455（XActor._skill_ids_now），技能页照旧打开本页。
## - 红袜子三格不能存同一条特效（db＋id）；圣冬雪夜灵影（T803）与圣诞老人的红袜子（T808）均不能当吸取材料（对所有目标，不受 STOCKING 开关影响）。
## - 穿戴者含替补（不在出战位）：wearer／capacity／targets／absorb 同一口径，替补穿着也能吸，吸后刷新替补被动（R1 P2-1）。
## - D373 混沌限一：要写入的特效是混沌神话（XAbyssMerchant 配置 affixes.chaos，按 db＋id 认）时，除目标格以外的已存槽（含未开放的格）里
##   不能再有混沌神话；1→1 替换可以，原槽同条照常。专武和红袜子都管。
## - D374 老档：已吸多条混沌的旧专武照旧全生效、照常读档存档（view 不截、读档不清），只拦新吸；非混沌照常换格。
## - 规则都在写入前判（slot_error），被拒时不扣材料、不改槽。成功后通知 listeners（I 卡成就用）。
## 回退：STOCKING＝false（红袜子不当目标、不给入口）；CHAOS_LIMIT＝false（不限混沌，回到改前）。

const KEY := "_codexAbsorbed29"
const VIEW_FLAG := "_codexAbsorbView29"
const EXTRA_KEY := "_codexExtraAffix29"
## 西游档读档／入队补学 10455「专武·特效吸取」（补齐 installIntegratedV029Runtime.js U.sync 的 extractSaveContents 钩子，T779）。
## 老西游档里在角色解放前（如 T411 前的 152 徐凤年、T708 前的 166 利姆露）或 fdde72b1b 前已建档的角色，
## XState.from_dict 用 row.skills 覆盖 skill_ids 后会缺 10455；仅西游档补学，天启篇零变化。
## 回退（T779 R1 P2-2 总回退）：SYNC_ON_LOAD = false（回到改前：仅 setup 时学 10455、读档／入队不补，且 XActor.absorb_owners 退回仅按 Weapons 表引用缓存）。
static var SYNC_ON_LOAD := true

## 圣诞 H（T803）回退开关，见文件头
static var STOCKING := true
static var CHAOS_LIMIT := true
## 吸取成功后依次调用 Callable(s: XState, target: Dictionary, slot: int, d: Dictionary)（I 卡成就「满袜」等）
static var listeners: Array = []
static var _chaos_src = null
static var _chaos := {}

## 吸取后加一（让视图缓存全部重建）
static var revision := 0
## instanceId → {src, view, 以及判断是否过期用的字段}
static var _views := {}
static var _affix_lines_src = null
static var _affix_lines := []   # [{d, lines, sig}]


## M.real：视图换回专武本体；不是视图原样返回
static func real(e):
	if e is Dictionary and e.has(VIEW_FLAG):
		var c = _views.get(str(e.get("instanceId", "")))
		if c != null:
			return c.src
	return e


## M.absorbOwners：只认武器
static func owners(e: Dictionary) -> Array:
	e = real(e)
	if str(e.get("kind", "")) != "weapon":
		return []
	return XActor.absorb_owners(int(e.get("base", e.get("id", 0))))


## 红袜子（T803）：只看底号；开关关了一律不是
static func is_stocking(e) -> bool:
	return STOCKING and e is Dictionary and XXmas.is_stocking(real(e))


## 红袜子能不能在这个档用：显式给了档就看它，否则看数据库边界（读档期按目标档）
static func _stocking_mode_ok(s) -> bool:
	return XXmas.is_xiyou_save(s) if s != null else XXmas.db_xiyou_allowed()


## 红袜子当前穿戴者：按实例引用在本档全部角色身上找（不止队员）；没穿返回 null
static func wearer(e: Dictionary, s: XState = null) -> XActor:
	e = real(e)
	if s == null:
		s = XState.current
	if s == null:
		return null
	for a in s.actors.values():
		if a is XActor and (a as XActor).raw_equip_list().any(func(x): return is_same(x, e)):
			return a
	return null


## 角色身上穿着红袜子（西游档）：技能表列出 10455 当入口
static func wears_stocking(a: XActor) -> bool:
	if not STOCKING or a == null or not XXmas.db_xiyou_allowed():
		return false
	for e in a.raw_equip_list():
		if XXmas.is_stocking(e):
			return true
	return false


static func can_absorb(e: Dictionary, s: XState = null) -> bool:
	if is_stocking(e):
		return _stocking_mode_ok(s if s != null else XState.current)
	return not owners(e).is_empty()


static func _cap_of(lv: int) -> int:
	return 3 if lv >= 60 else (2 if lv >= 35 else 1)


## M.absorbCapacity：所属角色（已建档的）里最高等级 ≥60 三条、≥35 两条，否则一条。
## 红袜子（T803）：按当前穿戴者（who，缺省反查）等级；没穿或不是西游档为 0
static func capacity(e: Dictionary, s: XState = null, who: XActor = null) -> int:
	if is_stocking(e):
		if not _stocking_mode_ok(s):
			return 0
		if who == null:
			who = wearer(e, s)
		return _cap_of(int(who.level)) if who != null else 0
	if s == null:
		s = XState.current
	var lv := 1
	if s != null:
		for id in owners(e):
			var a = s.actors.get(int(id))
			if a != null:
				lv = maxi(lv, int(a.level))
	return _cap_of(lv)


## 混沌神话（深渊商人配置 affixes.chaos，按 db＋id 认；不看底件品质和显示文字）
static func is_chaos(d) -> bool:
	if not (d is Dictionary) or not d.has("id"):
		return false
	var cfg = XAbyssMerchant.config()
	if not is_same(cfg, _chaos_src):
		_chaos_src = cfg
		_chaos = {}
		var aff = cfg.get("affixes", {}) if cfg is Dictionary else {}
		for a in (aff.get("chaos", []) if aff is Dictionary else []):
			if a is Dictionary:
				_chaos["%s:%d" % [str(a.get("db", "Armors")), int(a.get("id", 0))]] = true
	return _chaos.has("%s:%d" % [str(d.get("db", "Armors")), int(d.id)])


static func _same(a, b) -> bool:
	return a is Dictionary and b is Dictionary and str(a.get("db", "")) == str(b.get("db", "")) and int(a.get("id", 0)) == int(b.get("id", 0))


## 写入 d 到 slot 前的槽规则（T803）：红袜子不能重复、混沌限一（D373）。可以返回 ""
static func slot_error(target: Dictionary, d: Dictionary, slot: int) -> String:
	target = real(target)
	var stored := absorptions(target)
	var same_slot := slot >= 0 and slot < stored.size() and _same(stored[slot], d)
	if is_stocking(target):
		for i in stored.size():
			if i != slot and _same(stored[i], d):
				return "红袜子不可重复吸取同一条特效。"
	if CHAOS_LIMIT and not same_slot and is_chaos(d):
		for i in stored.size():
			if i != slot and stored[i] != null and is_chaos(stored[i]):
				return "混沌神话特效最多吸取 1 条，请先替换原有混沌神话特效。"
	return ""


## M.absorptions：每格描述或 null；旧单条（字典）当一格
static func absorptions(e: Dictionary) -> Array:
	e = real(e)
	var d = e.get(KEY)
	if d is Array:
		return d
	if d is Dictionary:
		return [d]
	return []


static func record(d) -> Dictionary:
	if not (d is Dictionary) or not d.has("db") or not d.has("id"):
		return {}
	return XDB.rec(str(d.db), int(d.id))


## M.absorbView：有吸取就返回合并了开放槽位特效的复制品（缓存，按本体的会变字段判断过期）；没有或解析不了返回本体
## who：穿戴者（XActor.equip_list 传自己；红袜子按他开格，专武不看）
static func view(e: Dictionary, s: XState = null, who: XActor = null) -> Dictionary:
	if not e.has(KEY) or e.has(VIEW_FLAG):
		return e
	var id := str(e.get("instanceId", ""))
	var cap := capacity(e, s, who)
	var c = _views.get(id) if id != "" else null
	if c != null and _fresh(c, e, cap):
		return c.view
	var active := []
	for d in absorptions(e).slice(0, cap):
		if d != null:
			active.append(d)
	if active.is_empty() or active.any(func(d): return record(d).is_empty()):
		return e
	var v: Dictionary = e.duplicate(true)
	v.erase(KEY)
	for d in active:
		XGear.combine(v, record(d), "prefix")
	v[VIEW_FLAG] = true
	if id != "":
		while _views.size() > 64:
			_views.erase(_views.keys()[0])  # 只丢最早的一条，不整表清空：外面还拿着旧视图时 real() 才不至于全部回退成视图本身（核查 P3，11-15）
		var p: Array = e.get("params", [])
		_views[id] = {"src": e, "view": v, "cap": cap, "rev": revision, "abs": e.get(KEY), "note": str(e.get("note", "")),
			"name": str(e.get("name", "")), "traits": e.get("traits"), "tn": (e.get("traits", []) as Array).size(), "pref": p,
			"params": p.duplicate(), "upgrades": e.get("upgrades"), "un": (e.get("upgrades", []) as Array).size(),
			"yep": e.get("yep"), "orb": e.get("_codexOrb"), "level": e.get("level"), "meta": e.get("meta")}
	return v


static func _fresh(c: Dictionary, e: Dictionary, cap: int) -> bool:
	if c.cap != cap or c.rev != revision or not is_same(c.abs, e.get(KEY)) or not is_same(c.src, e):
		return false
	if not is_same(c.traits, e.get("traits")) or c.tn != (e.traits as Array).size():
		return false
	if not is_same(c.upgrades, e.get("upgrades")) or c.un != (e.get("upgrades", []) as Array).size():
		return false
	if not is_same(c.yep, e.get("yep")) or not is_same(c.orb, e.get("_codexOrb")) or not is_same(c.meta, e.get("meta")):
		return false
	if c.level != e.get("level") or c.name != str(e.get("name", "")) or c.note != str(e.get("note", "")):
		return false
	var p: Array = e.get("params", [])
	if not is_same(c.pref, p) or p.size() != (c.params as Array).size():
		return false
	for k in p.size():
		if p[k] != c.params[k]:
			return false
	return true


## affixLabel：特效物品备注 text=… size= 那段去掉 \c[n]；没有写「额外特效」
static func label(d) -> String:
	var t := record(d)
	var m := RegEx.create_from_string("text=(.*?) size=").search(str(t.get("note", "")))
	if m == null:
		return "额外特效"
	return RegEx.create_from_string("\\\\c\\[\\d+\\]").sub(XTianqiTierDvup.line(m.get_string(1), str(t.get("note", ""))), "", true)  # T939


static func _lines() -> Array:
	var cfg = XDB.table("CodexMerchants")
	if is_same(cfg, _affix_lines_src):
		return _affix_lines
	_affix_lines_src = cfg
	_affix_lines = []
	var re := RegEx.create_from_string("(?i)(?:mod|神话)特效\\s*[:：]")
	var affixes: Dictionary = cfg.get("affixes", {}) if cfg is Dictionary else {}
	for cat in affixes:
		for d in affixes[cat]:
			var t := record(d)
			var lines := []
			for line in str(t.get("note", "")).split("\n"):
				line = line.trim_suffix("\r")
				if re.search(line) != null:
					lines.append(line)
			if not lines.is_empty():
				_affix_lines.append({"d": {"db": str(d.db), "id": int(d.id)}, "lines": lines,
					"sig": JSON.stringify([t.get("params"), t.get("traits"), t.get("note")])})
	return _affix_lines


## M.extraAffixes：材料能给出的额外特效描述
static func extra_affixes(material: Dictionary) -> Array:
	material = real(material)
	if material.is_empty():
		return []
	var x = material.get(EXTRA_KEY)
	if x is Dictionary:
		return [{"db": str(x.db), "id": int(x.id)}]
	var note := str(material.get("note", ""))
	var out := []
	var seen := {}
	for a in _lines():
		if seen.has(a.sig):
			continue
		if (a.lines as Array).all(func(line): return note.contains(line)):
			seen[a.sig] = true
			out.append((a.d as Dictionary).duplicate())
	return out


static func locked(e: Dictionary) -> bool:
	return str(e.get("name", "")).contains("[锁定]")


static func _in_bag(s: XState, e: Dictionary) -> bool:
	return s.gear.any(func(x): return is_same(x, e))


static func _worn(s: XState, e: Dictionary) -> bool:
	return s.members().any(func(a): return a.raw_equip_list().any(func(x): return is_same(x, e)))


static func _target_kind(e) -> bool:
	return e is Dictionary and (str(e.get("kind", "")) == "weapon" or is_stocking(e))


## absorbHome29 的目标：背包武器＋队员身上装备里的开放专武（去重）；红袜子（T803，西游档）背包里的、队员身上的也列；
## XGearQuery.WORN_FIRST 开着时当前角色(actor_id)穿着的排最前，其次队里其他人穿着的，最后背包。
static func targets(s: XState, actor_id := 0) -> Array:
	var all: Array = []
	if XGearQuery.WORN_FIRST:
		if actor_id > 0 and s.actors.has(actor_id):
			all.append_array((s.actors[actor_id] as XActor).raw_equip_list())
		for a in s.members():
			if a.actor_id != actor_id:
				all.append_array(a.raw_equip_list())
		all.append_array(s.gear.filter(func(e): return _target_kind(e)))
	else:
		all = s.gear.filter(func(e): return _target_kind(e))
		for a in s.members():
			all.append_array(a.raw_equip_list())
	var out := []
	for e in all:
		if can_absorb(e, s) and not out.any(func(x): return is_same(x, e)):
			out.append(e)
	return out


## materials29：背包武器、防具里不是目标、没锁定、有额外特效的；圣冬雪夜灵影（T803）与红袜子（T808）不能当材料
static func materials(s: XState, target: Dictionary) -> Array:
	target = real(target)
	var list: Array = s.gear.filter(func(e): return str(e.get("kind", "")) == "weapon") + s.gear.filter(func(e): return str(e.get("kind", "")) == "armor")
	return list.filter(func(e): return not is_same(e, target) and not locked(e) and XGearSpend.kept(s, e) == "" and not _spirit_blocked(e) and not _stocking_material_blocked(e) and not extra_affixes(e).is_empty())


## 灵影禁当材料与红袜子开关无关（T803 R1 P2-2）：STOCKING 只回退红袜子目标与入口，不放开灵影
static func _spirit_blocked(e) -> bool:
	return XXmas.is_spirit_mount(real(e))


## 红袜子禁当吸取材料（T808）：防止被别的专武吃掉，与 STOCKING 回退开关无关
static func _stocking_material_blocked(e) -> bool:
	return XXmas.is_stocking(real(e))


## M.absorb：成功返回 ""，否则返回原版的错误文字（不扣材料、不改专武）
static func absorb(s: XState, target: Dictionary, material: Dictionary, d: Dictionary, slot := 0) -> String:
	target = real(target)
	material = real(material)
	var sock := is_stocking(target)
	if sock and not XXmas.is_xiyou_save(s):
		return "当前存档无法为红袜子吸取特效。"  # 启封／空档旁路（第五节）
	# 红袜子按 wearer() 认持有（含替补穿着，T803 R1 P2-1），与 capacity／targets／slot_rows 同一口径
	if target.is_empty() or not (sock or str(target.get("kind", "")) == "weapon") or not can_absorb(target, s) \
			or not (_in_bag(s, target) or _worn(s, target) or (sock and wearer(target, s) != null)):
		return "请先持有当前开放的专武。"
	if material.is_empty() or is_same(material, target) or not _in_bag(s, material) or locked(material):
		return "请选择背包中未锁定、未装备的材料。"
	if XGearSpend.refuse(s, material) != "":
		return XGearSpend.refuse(s, material) + "。"
	if _worn(s, material):
		return "材料正在装备中，请先卸下。"
	if _spirit_blocked(material):
		return "「圣冬雪夜灵影」不可作为吸取材料。"
	if _stocking_material_blocked(material):
		return "此物不可作为材料。"
	if not extra_affixes(material).any(func(x): return str(x.db) == str(d.get("db", "")) and int(x.id) == int(d.get("id", 0))):
		return "材料不包含所选额外特效。"
	var who := wearer(target, s) if sock else null
	if sock and who == null:
		return "请先穿戴「圣诞老人的红袜子」。"
	var cap := capacity(target, s, who)
	if slot < 0 or slot >= cap:
		return "所选吸取槽位尚未开放。"
	var rule := slot_error(target, d, slot)
	if rule != "":
		return rule
	var had := target.has(KEY)
	var old = target.get(KEY)
	var next := absorptions(target).duplicate(true)
	while next.size() < slot:
		next.append(null)
	if next.size() == slot:
		next.append(null)
	next[slot] = {"db": str(d.db), "id": int(d.id)}
	target[KEY] = next
	revision += 1
	var err := ""
	if is_same(view(target, s), target):
		err = "特效解析失败。"
	elif not XGearSpend.take(s, [material]) or _in_bag(s, material):
		err = "材料消耗失败。"
	if err != "":
		if had:
			target[KEY] = old
		else:
			target.erase(KEY)
		revision += 1
		return err
	for a in s.members():
		a.refresh_passive()  # CodexV029.refresh
	if who != null and not s.members().has(who):
		who.refresh_passive()  # 红袜子穿在替补身上
	if sock:
		XXmasAchievements.on_absorbed(s, target)  # 圣诞 I 卡「满袜」（xmas-integ 接线：三格吸满）
	for f in listeners:
		if f is Callable and (f as Callable).is_valid():
			(f as Callable).call(s, target, slot, {"db": str(d.db), "id": int(d.id)})
	return ""


## 西游档单角色补学 10455（开放专武所属角色若未学 10455 则补学并刷新被动）；天启篇恒返回 false。
## T779 R1 P3：把目标档位（st != null 时必为西游档 false，否则沿用当前档 tq_on()）显式传给 is_absorb_actor，不误读当前档。
static func sync_actor(a: XActor, s: XState = null) -> bool:
	if not SYNC_ON_LOAD or a == null:
		return false
	var st := s if s != null else XState.current
	if st != null and XTianqi.active(st):
		return false
	var target_tq := false if st != null else XTextFix.tq_on()
	if XActor.is_absorb_actor(a.actor_id, target_tq) and not a.skill_ids.has(XActor.AFFIX_ABSORB_SKILL):
		a.learn_skill(XActor.AFFIX_ABSORB_SKILL)
		a.refresh_passive()
		return true
	return false


## XState.from_dict 末尾调用（对照原版 installIntegratedV029Runtime.js U.sync）：
## 仅西游档遍历存档内已建角色，给当前开放专武所属但缺 10455 的角色补学；天启篇直接返回 0
static func after_load(s: XState) -> int:
	if not SYNC_ON_LOAD or s == null or XTianqi.active(s):
		return 0
	var changed := 0
	for a in s.actors.values():
		if a is XActor and sync_actor(a, s):
			changed += 1
	return changed
