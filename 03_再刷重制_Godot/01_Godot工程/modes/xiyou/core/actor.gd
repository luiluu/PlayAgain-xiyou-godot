class_name XActor
extends XBattler
## 角色：MV Game_Actor ＋ dsPassiveSkill 的被动规则（按标签本意实现，不复制正式版的重复累加问题）。
## 装备是实例：{"kind": "weapon"/"armor", "base": 基础ID, "params": [...], "traits": [...], "note", "meta", "yep"}。

var actor_id := 0
var class_id := 0
var _lv := 1
var exp_total := 0
var nickname := ""
## 读档时存档里本来就有 nickname 键（T562 R3）：再存时照写，哪怕等于当前档默认，做到存什么写回什么
var nickname_saved := false
var skill_ids: Array[int] = []
var equips: Array = []      # 每个装备槽一个实例或 null
var last_command := ""
var last_battle_skill := 0
var _passive_cache := {}    # 由 refresh_passive() 生成；能力值/技能变化后需刷新
## 真气（CodexZhenqi，actor._codexZhenqi；见 XZhenqi.data）：{qi, firsts, realm, pending, daofa, spec}，随存档
var zhenqi := {}
## 事件「更改名字」320、「更改角色图像」322 改过的字段（name／characterName／characterIndex／faceName／faceIndex／battlerName），
## 空＝数据库原样；data() 把它盖在数据库记录上（MV Game_Actor._name、_characterName 等），随存档（looks）
var looks := {}
## MV Game_Actor._exp 里别的职业的经验（「更改职业」321 不保留经验时，换回原职业取回原经验）；当前职业的经验在 exp_total
var class_exp := {}
var _looks_src = null
var _looks_out := {}


func setup(id: int) -> XActor:
	actor_id = id
	var d := data()
	class_id = int(d.classId)
	_lv = int(d.initialLevel)
	nickname = str(d.get("nickname", ""))
	exp_total = exp_for_level(_lv)
	for l in learnings():
		if int(l.level) <= _lv:
			learn_skill(int(l.skillId))
	init_equips(d.get("equips", []))
	_fix_strong_classification()
	if is_absorb_actor(id):  # installIntegratedV029Runtime setup 包装：开放专武的所属角色开局学「专武·特效吸取」
		learn_skill(AFFIX_ABSORB_SKILL)
	recover_all()
	XActorModules.setup(self)  # 专属角色模块的 Game_Actor.setup 包装（饿狼同步形态等）
	XTianqiFukong.sync_skills(self)  # T647：芙空／咩咩子按 1.3 习得等级表同步（仅天启篇）
	XTianqiGear.on_setup(self)  # 天启篇：删除栏位的软绑定改成角色自己的技能（茉蕾强化·嘤嘤嘤、鼬通灵·乌鸦）
	return self


## 专武·特效吸取（CodexV029.absorb）：技能页用它打开吸取页（XSkillScene.open_absorb → XMerchant29Page absorb 模式，XAffixAbsorb）。
const AFFIX_ABSORB_SKILL := 10455
static var _absorb_src = null
static var _absorb_sig := -1
static var _absorb_probe: Array = []
static var _absorb_owners := {}  # 武器号 → 所属角色号
static var _absorb_ids := {}

static func _absorb_cache_sig(tq: bool) -> int:
	return (1 if tq else 0) \
		| (2 if XImportedBalance.RELEASE_CANGLONG else 0) \
		| (4 if XImportedBalance.RELEASE_XUFENG else 0) \
		| (8 if XImportedBalance.RELEASE_RIMURU else 0) \
		| (16 if XImportedBalance.RIMURU_TIANQI else 0)

## CodexAbyssMerchant.absorbOwners：武器（有名字、非 <CodexHiddenEquipment>；CodexV029.hiddenGear 恒假）备注 <req_actors: …> 里
## 有名字、不在隐藏／禁用名单的角色（CodexV029.hiddenActors 都在 XImportedBalance 禁用名单里）
## T779（R1 P2-2／P3）：缓存键随档位与解放开关刷新纳入 XAffixAbsorb.SYNC_ON_LOAD 总回退；
## 关掉时回到改前仅按 Weapons 表引用缓存的口径。tq_override 为 bool 时按目标档位判定（不读当前档 tq_on()）。
static func absorb_owners(weapon_id: int, tq_override = null) -> Array:
	if _absorb_retired(tq_override):
		return []
	var weapons = XDB.table("Weapons")
	if not XAffixAbsorb.SYNC_ON_LOAD:
		if not is_same(weapons, _absorb_src):
			_absorb_src = weapons
			_absorb_sig = -1
			_absorb_probe = []
			_absorb_owners = {}
			_absorb_ids = {}
			_rebuild_absorb_owners(weapons, null)
		return _absorb_owners.get(weapon_id, [])
	var tq: bool = tq_override if tq_override is bool else XTextFix.tq_on()
	var sig := _absorb_cache_sig(tq)
	var probe_diff := (not _absorb_probe.is_empty() or not XImportedBalance.probe_enabled.is_empty()) and _absorb_probe != XImportedBalance.probe_enabled
	if not is_same(weapons, _absorb_src) or sig != _absorb_sig or probe_diff:
		_absorb_src = weapons
		_absorb_sig = sig
		_absorb_probe = XImportedBalance.probe_enabled.duplicate()
		_absorb_owners = {}
		_absorb_ids = {}
		_rebuild_absorb_owners(weapons, tq)
	return _absorb_owners.get(weapon_id, [])

## T771 启封撤专武：天启篇没有开放专武，旧吸取（技能 10455）整条停用
static func _absorb_retired(tq_override = null) -> bool:
	return XTianqiWeaponRework.RETIRE_EXCLUSIVE_WEAPONS and (bool(tq_override) if tq_override is bool else XTextFix.tq_on())

static func _rebuild_absorb_owners(weapons, tq_override) -> void:
	var re := RegEx.create_from_string("(?i)<req_actors\\s*:\\s*([^>]+)>")
	var num := RegEx.create_from_string("\\d+")
	for w in (weapons if weapons is Array else []):
		if not (w is Dictionary) or str(w.get("name", "")).is_empty():
			continue
		var note := str(w.get("note", ""))
		if note.to_lower().contains("<codexhiddenequipment>"):
			continue
		var m := re.search(note)
		if m == null:
			continue
		var ids := []
		for n in num.search_all(m.get_string(1)):
			var aid := int(n.get_string())
			if not str(XDB.rec("Actors", aid).get("name", "")).is_empty() and not XImportedBalance.is_disabled_actor(aid, null, tq_override):
				ids.append(aid)
				_absorb_ids[aid] = true
		if not ids.is_empty():
			_absorb_owners[int(w.id)] = ids

## CodexAbyssMerchant.isAbsorbActor（tq_override 为 bool 时按目标档位判定）
static func is_absorb_actor(id: int, tq_override = null) -> bool:
	if _absorb_retired(tq_override):
		return false
	absorb_owners(0, tq_override)
	return _absorb_ids.has(id)

## CodexBalance41.hasWeapon：背包武器或任一角色身上的武器里有这个角色的开放专武
## T574（O-682）：先看有没有哪把开放专武写了本人（没有就一定是假），再逐处找、不把背包和各人身上的装备拼成一张新表。
## 结果同下面的整段找法（只读、不分先后）；技能 id 表每建一次都要问一遍，背包装备多时一次 0.2～0.4 ms。回退：ABSORB_SCAN_FAST = false
static var ABSORB_SCAN_FAST := true
func has_absorb_weapon() -> bool:
	if _absorb_retired():
		return false
	if ABSORB_SCAN_FAST:
		absorb_owners(0)
		if not _absorb_ids.has(actor_id):
			return false
		if _absorb_in(raw_equip_list()):
			return true
		var cur = XState.current
		if cur != null:
			if _absorb_in(cur.gear):
				return true
			for other in cur.actors.values():
				if other != self and other is XActor and _absorb_in(other.raw_equip_list()):
					return true
		return false
	var list: Array = raw_equip_list()  # 只看 kind／base，不需要吸取视图（核查 P3，11-15）
	var s = XState.current
	if s != null:
		list = list + s.gear
		for other in s.actors.values():
			if other != self and other is XActor:
				list = list + other.raw_equip_list()
	for e in list:
		if e is Dictionary and e.get("kind") == "weapon" and absorb_owners(int(e.get("base", e.get("id", 0)))).has(actor_id):
			return true
	return false


func _absorb_in(list: Array) -> bool:
	for e in list:
		if e is Dictionary and e.get("kind") == "weapon" and absorb_owners(int(e.get("base", e.get("id", 0)))).has(actor_id):
			return true
	return false


## installNativeMiraRuntime 的 fixStrongClassification（Game_Actor.setup 之后）：141～172 号角色一律算强者——
## 忘弱者压制 6235、学强者压制 6216、旧档 5970 换 5971，去掉 1035／1276／1277。强弱分档系数本身属五乘区，按数值平衡不移植。
func _fix_strong_classification() -> void:
	if actor_id < 141 or actor_id > 172:
		return
	forget_skill(6235)
	learn_skill(6216)
	if skill_ids.has(5970):
		forget_skill(5970)
		learn_skill(5971)
	for sid in [1035, 1276, 1277]:
		if state_ids.has(sid):
			remove_state(sid)


func data() -> Dictionary:
	var rec := XDB.rec("Actors", actor_id)
	if looks.is_empty():
		return rec
	if not is_same(_looks_src, rec) or _looks_out.is_empty():
		_looks_out = rec.duplicate()
		_looks_out.merge(looks, true)
		if looks.has("name"):
			_looks_out.name = XTextFix.saved_actor_name(actor_id, str(looks.name))
		_looks_src = rec
	return _looks_out

## 320／322：改名字或图像（Game_Actor.setName／setCharacterImage／setFaceImage／setBattlerImage）
func set_looks(fields: Dictionary) -> void:
	looks.merge(fields, true)
	_looks_out = {}

## Game_Actor.changeClass（321）：保留经验时新职业取当前经验，否则取新职业记下的经验（没有为 0），再按 changeExp 升降级；
## 降级不忘技能（MV levelDown 只减等级）
func change_class(id: int, keep_exp: bool) -> void:
	if XDB.rec("Classes", id).is_empty():
		return
	class_exp[class_id] = exp_total
	if keep_exp:
		class_exp[id] = exp_total
	class_id = id
	exp_total = maxi(int(class_exp.get(id, 0)), 0)
	while _lv < max_level() and exp_total >= exp_for_level(_lv + 1):
		_level_up()
	while _lv > 1 and exp_total < exp_for_level(_lv):
		_lv -= 1
		hold_touch()  # T576
	refresh_passive()
	refresh_resources()

func class_data() -> Dictionary:
	return XDB.rec("Classes", class_id)

func is_actor() -> bool:
	return true

func display_name() -> String:
	return str(data().get("name", ""))


func display_nickname() -> String:
	return XTextFix.actor_nickname(actor_id, nickname)

func _level() -> int:
	return _lv


# ---- 装备 ----
## 西游正式版每位角色 19 个槽，对应 System.equipTypes 1..19；双持时第 2 格（副手）改为武器（YEP_EquipCore equipSlots）。
func equip_slots() -> Array:
	var out := []
	for i in range(1, XDB.system().equipTypes.size()):
		out.append(i)
	if out.size() >= 2 and is_dual_wield():
		out[1] = 1
	return XCat.equip_slots(self, out)  # 178 哈基米去掉副手

## MV Game_BattlerBase.slotType／isDualWield：特性 55 的最大值，1 为双持（职业、角色、装备、状态都可给，如刘备的专属剑 2005）
func slot_type() -> int:
	var types := traits_set(55)
	var type: int = types.max() if not types.is_empty() else 0
	return 1 if type == 0 and XTianqiWeaponRework.innate_dual(self) else type  # T771：刘备、张三丰的双持改成自带

func is_dual_wield() -> bool:
	return slot_type() == 1 and not XCat.own(self)

## 初始装备（YEP_ItemCore initIndependentEquips）：convertInitEquips 第 1 项与双持时的第 2 项查武器表、其余查防具表（编号 ≤0 跳过）；
## 槽位类型在开头取一次，逐槽 grabInitEquips（武器槽取表里第一把武器，其余取同装备类型的第一件），能装备才装；
## 最后 releaseUnequippableItems(true)：装上后槽位类型变了（如装了带双持的武器）而不合的直接丢掉，不进背包。
func init_equips(ids: Array) -> void:
	refresh_passive()   # 可装备判断要用已学技能的被动（passiveEWPN）
	var dual := is_dual_wield()
	var items := []
	for i in range(ids.size()):
		var id := int(ids[i]) if ids[i] != null else 0
		if id <= 0:
			continue
		var weapon := i == 0 or (i == 1 and dual)
		if weapon:
			id = XTianqiWeaponRework.start_weapon(id)  # T771 启封撤专武
		var base := XDB.rec("Weapons" if weapon else "Armors", id)
		items.append(make_equip("weapon" if weapon else "armor", id) if not base.is_empty() else null)
	var slots := equip_slots()
	equips.clear()
	equips.resize(slots.size())
	for i in range(slots.size()):
		var picked := -1
		for j in range(items.size()):
			var e = items[j]
			if e != null and ((int(slots[i]) == 1 and e.kind == "weapon") or int(e.etypeId) == int(slots[i])):
				picked = j
				break
		if picked < 0:
			continue
		var item: Dictionary = items[picked]
		items[picked] = null
		if can_equip(item):
			equips[i] = item
			read_touch()
			refresh_passive()
	release_unequippable()
	refresh_passive()

## 职业技能表；天启篇技能重构的补招按角色加在后面（XTianqiSkills.learnings）
func learnings() -> Array:
	return XTianqiSkills.learnings(self, class_data().get("learnings", []))


static func make_equip(kind: String, base_id: int) -> Dictionary:
	return XGear.template(kind,base_id)

## MV Game_Actor.canEquip：武器/防具类型由特性 51/52（及被动 passiveEWPN/EARM）放行，特性 54 封印装备类型；
## zbxz 插件的 <req_level:N> 等级需求。天启篇另按 XTianqiGear：删除栏位的装备不能穿、神器只认白名单、坐骑不受难度适应封印。
func can_equip(item: Dictionary) -> bool:
	if item.is_empty():
		return false
	if XAlienHide.blocks_gear(item):
		return false  # installAlienationHide 包 canEquip：隐藏生效时残响装不上（O-283）
	if not XXmasGear.wear_allowed(item):
		return false  # 圣诞活动件（T798）：只在西游档能穿（启封、空档不能；读档期按目标档）
	if traits_set(54).has(int(item.etypeId)) and not XTianqiGear.seal_ignored(int(item.etypeId)) \
			and not XXmasGear.seal_ok(self, int(item.etypeId), item):  # D370：之影、五坐骑只豁免 1691 难度适应的封印
		return false
	if not XTianqiGear.allows(item):  # 天启篇：删除的栏位、神器白名单
		return false
	var req := int(item.get("meta", {}).get("req_level", 0))
	if req > _lv:
		return false
	var required: Array = item.get("equipment",{}).get("requirements",{}).get("actors",[]).map(func(v):return int(v))
	if not required.is_empty() and not required.has(actor_id):return false
	if XXmasGear.any_class(item):
		return true  # 圣诞活动件全职业（T798）：只绕特性 51／52 类型门槛，等级、槽型、双持照旧
	if item.kind == "weapon":
		var wt := int(item.wtypeId)
		return traits_set(51).has(wt) or not passive_values("passiveEWPN%02d" % wt).is_empty()
	if XTianqiQiyinEquip.any_class(item):
		return true  # 天启篇七印套装件不分甲种（七印祭坛方案 v0.4 第 4.1 节）
	if XTianqiRunewordSigs.allows_armor(self, item):
		return true  # T680（2N 机械之心）：能穿非本职业防具类型（西游档／关开关恒 false）
	var at := int(item.atypeId)
	return traits_set(52).has(at) or not passive_values("passiveEARM%02d" % at).is_empty()

static var RELEASE_WINDOW := true

## 槽位类型不符或不能装备的卸下（MV releaseUnequippableItems，反复直到稳定）。返回卸下的件（换装时退回背包）。
func release_unequippable() -> Array:
	var removed := []
	var changed := true
	# O-394：逐件判断能不能穿是一串只读的读取（特性、被动标签），包进一个只读窗口（O-348 的机制）：
	# 技能表、特性表整轮只算一次；真卸下一件时当场作废（下面的 read_touch）。RELEASE_WINDOW = false 照原来各算各的。
	# 整批加减状态（STATE_BATCH）：上次判完一件都不用卸，之后技能表、等级、装备没变，加减过的状态也不带装备类特性
	# （51 武器类型、52 防具类型、53 固定装备、54 封印装备、55 栏位类型）就不用再判
	var slot = _carry_slot()
	var rel_key := "rel1" if _cat_bare else "rel0"
	if slot != null and slot.tr.has(rel_key):
		if not READ_VERIFY:
			return []
		slot.tr.erase(rel_key)
		if not release_unequippable().is_empty():
			push_error("保留的「一件都不用卸」不成立：角色 %d" % actor_id)
			if READ_VERIFY_FATAL:
				OS.crash("保留的「一件都不用卸」不成立（XIYOU_READ_VERIFY=1）：角色 %d" % actor_id)
		return []
	var window := RELEASE_WINDOW
	if window:
		read_begin()
	while changed:
		changed = false
		var slots := equip_slots()   # 每轮重取：卸下带双持的武器后第 2 格变回副手
		for i in range(equips.size()):
			var e = equips[i]
			if e != null and not e.is_empty() and (int(e.etypeId) != int(slots[i]) or not can_equip(e)):
				removed.append(e)
				equips[i] = null
				read_touch()
				changed = true
	if window:
		read_end()
	removed.append_array(XEquipment.release_dual_exclusive(self))  # 双持专武只留一把（installDualExclusiveRuntime）
	removed.append_array(XXmasGear.release_conflict(self))  # 圣诞两把活动武器互斥（T798）：双持也只留前一把
	if slot != null and removed.is_empty() and is_same(slot, _carry_slot()):
		slot.tr[rel_key] = [CARRY_EQUIP_CODES, true]
	return removed

## Game_Actor.refresh 开头 releaseUnequippableItems(false)：不能再装的卸下、退回队伍背包，之后不自动穿回。
## 难度 2～4 的被动 5980「难度适应」开战附加 Permanent 状态 1691（封印宝宝／坐骑／圣器／形态 18／16／15／19），首战就把这几格卸进背包，
## 战后状态不解除、仍不能装（技能说明写明「无法装备宝宝，坐骑，圣器，形态」，属原版设计）。加减状态内部的 refresh 同样会卸。
## 只有队伍里的本体才把卸下的件放回背包；战力预览等克隆只卸不入包。
## 只给参照对照夹具用：同 custom_params_probe 在实例上停掉 releaseUnequippableItems（直接装上别的角色专属的件）
var keep_unequippable := false

## O-399：拿掉状态时原版判两遍卸装——removeState 里的 refresh 开头一遍，Game_Actor.removeState 末尾又一遍。
## 第一遍之后只剩 refresh 的后半（抹免疫状态、夹资源、同步阵亡）和状态自带的拿掉效果；这两段什么都没改
## （状态、陈旧状态、层数、HP／MP／TP、等级、技能数、每格装备都和第一遍判完时一样，且该状态不是 STATE_HARD：没有拿掉／到期效果、不加技能、不是阵亡）时，
## 第二遍的输入和第一遍判完时相同，必然一件不卸，跳过。RELEASE_ONCE = false 照原来判两遍。
## XIYOU_READ_VERIFY=1 时照判第二遍，卸下了东西当场崩。
static var RELEASE_ONCE := true
var _release_mark: Array = []

func _release_repeat(id: int) -> bool:
	if not RELEASE_ONCE or _release_mark.is_empty() or keep_unequippable or XBattler.state_class(id) == XBattler.STATE_HARD:
		_release_mark = []
		return false
	var m := _release_mark
	_release_mark = []
	if m[0] != state_ids or m[1] != stale_state_ids or m[2] != state_floors or m[3] != hp or m[4] != mp or m[5] != tp or m[6] != _lv or m[7] != skill_ids.size():
		return false
	var eq: Array = m[8]
	if eq.size() != equips.size():
		return false
	for i in eq.size():
		if not is_same(eq[i], equips[i]):
			return false
	if READ_VERIFY and not release_unequippable().is_empty():
		push_error("重复的卸装判断不该卸下东西：角色 %d" % actor_id)
		if READ_VERIFY_FATAL:
			OS.crash("重复的卸装判断卸下了东西（XIYOU_READ_VERIFY=1）：角色 %d" % actor_id)
	return true

func release_to_party() -> void:
	if keep_unequippable:
		return
	var removed := release_unequippable()
	if RELEASE_ONCE:
		_release_mark = [state_ids.duplicate(), stale_state_ids.duplicate(), state_floors.duplicate(), hp, mp, tp, _lv, skill_ids.size(), equips.duplicate()]
	if removed.is_empty():
		return
	refresh_passive()
	var s := XState.current
	if s != null and s.actors.get(actor_id) == self:
		s.gear.append_array(removed)
	read_touch()  # 卸了装备、重建了被动缓存：外层只读窗口（XResourceContext.REFRESH_WINDOW）里记的值作废

func add_state(id: int, random: XRandomStream = null) -> void:
	# 异化疫囊 addProtected：受保护状态直接走 Game_Battler.addState，绕过角色侧的拦截
	if not XAlienBattle.pest_state(self, id) and (XQiyu.blocks_state(actor_id, id) or (STRONG_WEAK_STATES.has(id) and is_strong_classified())):
		return
	if XMira.resists(self, id):
		return  # 米拉终焉 isStateResist／addState 包装：黑龙形态挡名单状态
	if XToji.blocks_state(self, id):
		return  # 甚尔 addState 包装：暴君挡负面状态
	if XTianqiMiemiezi.blocks_state(self, id):
		return  # 天启篇咩咩子（T650）：棘王咆哮 2 回合免疫控制
	if XTianqiFukong.blocks_state(self, id):
		return  # 天启篇芙空异化路（T649）：异常转化每回合免第一次负面状态
	if XYunshang.ghost_death(self, id):
		return  # 云裳不渡黄泉 addState／die 包装：首次倒下留衣魂，衣魂期间不阵亡
	var fresh := not state_ids.has(id)
	super(id, random)
	XYunshang.state_added(self, id, not fresh)  # 云裳 stateAdded 包装：百厄成锦收录减益
	if fresh and state_ids.has(id) and lifecycle_context.get("resources") == null:
		release_to_party()
	if not _adding_state:
		_tq_clamp_after_add()  # T584 R1：天启篇补夹上限放在全部结算之后（百厄成锦醒着当场去掉降上限减益后不能少血）

func remove_state(id: int) -> void:
	var had := state_ids.has(id)
	_release_mark = []
	super(id)
	if had and not _release_repeat(id):
		release_to_party()
	XToji.revived(self, id, had)  # 甚尔 removeState 包装：战斗中复活且没有形态时回游云
	XTianqiReid.revived(self, id, had)  # 天启篇轮回者·里德（T915）：被救起时补回当前这一道的图标

func refresh_resources(random: XRandomStream = null) -> void:
	super(random)

## T785（玩家反馈 0.05.01「进战斗、放技能前卡一会儿」）：0.05.01 起热路径上每次都现算的西游档模块门（利姆露 W93 每件装备一次、
## 状态表缓存键四次 XTianqi.active、利姆露能力值／被动钩子不先看是不是利姆露）让 equip_list 慢到 3.3 倍、states 1.7 倍、
## 加减状态与读能力值整体慢一到三成，手机上放大成开战、出招前的停顿。改成：一次调用只判一次门、先比角色号再查存档档位，结果逐项相同。
## 同一开关还管 XDB 取记录快路上麒麟星／利姆露两层 touches() 按号只算一次（见 XDB._new_touch）。
## 优化 O-724。false＝回到 0.05.01 写法（每件装备、每个钩子、每次取记录各判一次）。
static var GATE_HOIST := true

## 身上的装备；吸取过特效的开放专武换成效果视图（XAffixAbsorb.view，原版 Game_Actor.equips 包装）。改装备本身用 raw_equip_list
func equip_list() -> Array:
	var out := []
	# T785：W93 排除只对 <75 级、西游档成立，一次调用判一次（同 XRimuru.is_suppressed_w93 的前两项），不成立就不逐件调
	var w93 := not GATE_HOIST or (int(level) < XRimuru.WPN_REQ_LEVEL and XRimuru.xiyou_save_on())
	for i in range(1 if _cat_bare else 0, equips.size()):  # 一次行动里调几千次：不走 slice＋filter 回调，结果一样
		var e = equips[i]
		if e != null and not e.is_empty():
			if w93 and XRimuru.is_suppressed_w93(self, e):
				continue  # T708（R2 P2-4）：旧档 <75 级未合法卸下的 W93 在战斗有效装备视图排除全部贡献，保留实例与异化账本
			out.append(XAffixAbsorb.view(e, null, self) if e.has(XAffixAbsorb.KEY) else e)  # 传自己：红袜子按穿戴者等级开格（T803）
	return out


## 身上的装备本体（不换吸取视图）：登记、镶嵌、熔炼、按引用找装备时用
func raw_equip_list() -> Array:
	var out := []
	for i in range(1 if _cat_bare else 0, equips.size()):
		var e = equips[i]
		if e != null and not e.is_empty():
			out.append(e)
	return out


## 算能力值／特性／被动缓存用的装备：178 持剑时武器槽换成剑的翻倍视图（XCat.sword_view），其余同 equip_list
var _cat_bare := false
func stat_equips() -> Array:
	var list := equip_list()
	if XCat.enabled_sword(self):
		list[0] = XCat.sword_view(XAffixAbsorb.view(equips[0], null, self))
	return XTianqiGear.stat_list(list)  # 天启篇：普通坐骑原来的特性不算（只给表里的敏捷、先制）


## Game_Actor.weapons()[0]
func first_weapon() -> Dictionary:
	for e in equip_list():
		if e.get("kind", "") == "weapon":
			return e
	return {}


## Game_Actor.attackElements（rpg_οbjects.js:3970）：没装武器时另加空手属性物理(1)，
## 所以带攻击属性特性的角色（154 火、158 雷）空手普攻是「本属性＋物理」。
func attack_elements() -> Array:
	var es := super()
	if first_weapon().is_empty() and not es.has(1):
		es.append(1)
	return es


## YEP_ItemCore hasWeapon/hasArmor → hasBaseItem：已装备的独立装备按基础编号比较
func has_base_equip(kind: String, base_id: int) -> bool:
	return equip_list().any(func(e): return e.get("kind", "") == kind and int(e.get("base", 0)) == base_id)


## 普通攻击的动作与武器挥动图（MV Game_Actor.performAttack＋YEP_WeaponAnimation）：
## 先找 <Weapon Image: n>（状态→装备→职业→角色），动作取 attackMotions[n]（超出则 swing）；
## 否则按第一把武器的武器类型取系统攻击动作（0 突刺 1 挥舞 2 射击）。返回 {motion, image}。
func attack_visual() -> Dictionary:
	var names := ["thrust", "swing", "missile"]
	var motions: Array = XDB.system().get("attackMotions", [])
	var sources: Array = states() + equip_list() + [class_data(), data()]
	for o in sources:
		var img := str(o.get("meta", {}).get("Weapon Image", "")).strip_edges()
		if img.is_valid_int() and int(img) > 0:
			var n := int(img)
			var m = motions[n] if n < motions.size() else null
			return {"motion": names[clampi(int(m.type), 0, 2)] if m is Dictionary else "swing", "image": n}
	var wtype := 0
	for e in equip_list():
		if e.get("kind", "") == "weapon":
			wtype = int(e.get("wtypeId", 0))
			break
	var am = motions[wtype] if wtype < motions.size() else null
	if am is Dictionary:
		return {"motion": names[clampi(int(am.type), 0, 2)], "image": int(am.weaponImageId)}
	return {"motion": "thrust", "image": 0}


# ---- 等级与经验（MV Game_Actor.expForLevel）----
func exp_for_level(lv: int) -> int:
	var p: Array = class_data().expParams
	var basis := float(p[0])
	var extra := float(p[1])
	var acc_a := float(p[2])
	var acc_b := float(p[3])
	return int(roundf(basis * pow(lv - 1, 0.9 + acc_a / 250.0) * lv * (lv + 1) / (6.0 + pow(lv, 2) / 50.0 / acc_b) + (lv - 1) * extra))

## YEP_CoreEngine：每次换场景把 $dataActors[i].maxLevel 写成 $gameParty.ActorMaxLevel，实际上限就是队伍的那一个（XState.max_level）
func max_level() -> int:
	return XState.current.max_level() if XState.current else int(data().get("maxLevel", 99))

func max_tp() -> float:
	if READ_MEMO and _read_depth > 0:
		var m := _read_memo()
		var key := "mtp1" if _cat_bare else "mtp0"
		if m.has(key):
			if READ_VERIFY:
				_read_verify(key, m[key], _max_tp_now())
			return m[key]
		var gen := _read_gen
		var fresh := _max_tp_now()
		if gen == _read_gen:  # 算的过程里有写入就不记
			m[key] = fresh
		return fresh
	read_begin()
	var v := _max_tp_now()
	read_end()
	return v

func _max_tp_now() -> float:
	var value := super.max_tp()
	for extra in passive_values("passiveEXTTP"):
		value += _num(extra)
	return value

## Game_Actor.levelUp：等级 +1，学会该等级的职业技能；PKD_SimpleSkillsTree 给备注 pSkillPointsVarId 指定的变量加技能点（每级 1）
func _level_up() -> void:
	# O-177 回退支：照原版，战斗中 krz 能力值缓存还是升级前的上限，回满只回到旧上限
	var stale := [] if FIX_BATTLE_LEVELUP_MAX or not XBinding.in_battle() else [mhp, mmp]
	_lv += 1
	hold_touch()  # T576：屠苏／璇看本体等级解锁别人身上的专属技能
	for l in learnings():
		if int(l.level) == _lv:
			learn_skill(int(l.skillId))
	_level_up_recover(stale)
	var var_id := str(data().get("meta", {}).get("pSkillPointsVarId", "")).strip_edges()
	if var_id.is_valid_int() and int(var_id) > 0 and XState.current:
		var points := str(XDB.plugin("PKD_SimpleSkillsTree").get("skillPointsPerLevelUpGain:i", "1"))
		XState.current.set_variable(int(var_id), XState.current.variable(int(var_id)) + (int(points) if points.is_valid_int() else 1))
	XActorModules.level_up(self)  # 专属角色模块的 levelUp 包装
	XTianqiFukong.sync_skills(self)  # T647：芙空／咩咩子按 1.3 习得等级表同步（仅天启篇）

## Olivia_AntiPlayerStress.levelUpRecover：每升一级（levelUp 包装，在基础 levelUp 之后）HP／MP 回满（西游参数 Recover Full HP／MP 都是 true），再 refresh。
## 这里不调 refresh_passive：回满直接取当时的 mhp／mmp，之后只 refresh_resources 夹值（events5c 交付单曾写「先 refresh_passive 再回满」，与代码不符，审查 43 P3-3 订正；实机 566/566、806/806 一致）。
## 事件对照 events5c 的 HP／MP 观察面咬出：公共事件 231「升级药」原版升到 10 级 HP＝mhp，重制此前只夹不回
## 原版战斗中（$gameParty.inBattle()，含胜利结算 gainExp）krz_state_re 的 Game_Actor.param 走 _ParamCache2，levelUp 不标 need_refresh，
## 读到的 mhp／mmp 还是升级前的值：回满只回到旧上限，战斗结束后上限变新，HP／MP 差一级的成长（渡鸦 60→61 级 MP 1193／1208，events6 量）。
## O-177：重制按新上限回满；stale 非空（回退支，见 FIX_BATTLE_LEVELUP_MAX）时回到传入的旧上限 [mhp, mmp]。
func _level_up_recover(stale: Array = []) -> void:
	var p := XDB.plugin("Olivia_AntiPlayerStress")
	if str(p.get("Recover Full HP", "true")) == "true":
		hp = float(stale[0]) if stale.size() == 2 else mhp
	if str(p.get("Recover Full MP", "true")) == "true":
		mp = float(stale[1]) if stale.size() == 2 else mmp
	refresh_resources()


## Game_Actor.changeLevel（事件「增减等级」316）：夹在 1～上限，按 changeExp 逐级升降（降级不忘技能、不扣技能点），
## 返回新学会的技能 ID（displayLevelUp 用）
func change_level_mv(lv: int) -> Array:
	var before := skill_ids.duplicate()
	lv = clampi(lv, 1, max_level())
	exp_total = exp_for_level(lv)
	while _lv < lv:
		_level_up()
	while _lv > lv:
		_lv -= 1
		hold_touch()  # T576
		XActorModules.level_down(self)  # 专属角色模块的 levelDown 包装
		XTianqiFukong.sync_skills(self)  # T647：芙空／咩咩子按 1.3 习得等级表同步（仅天启篇）
	XLiuying.sync(self)  # 流萤 changeLevel 包装：同级也整理一次（原版 changeLevel 之后 L.sync）
	refresh_passive()
	refresh_resources()  # Game_Actor.changeExp 最后 refresh，降级后夹回新 HP/MP 上限。
	return skill_ids.filter(func(id): return not before.has(id))

## 直接设定等级（读档、测试夹具用）：只按数据库上限夹，不看队伍上限，不加技能点
func change_level(lv: int) -> void:
	var before := _lv
	_lv = clampi(lv, 1, int(data().get("maxLevel", 99)))
	hold_touch()  # T576
	exp_total = exp_for_level(_lv)
	for l in learnings():
		if int(l.level) <= _lv:
			learn_skill(int(l.skillId))
	XActorModules.level_changed(self, before)  # 直接改等级：按升／降调专属角色模块的 levelUp／levelDown 包装
	XTianqiFukong.sync_skills(self)  # T647：芙空／咩咩子按 1.3 习得等级表同步（仅天启篇）
	refresh_passive()

## 获得经验，返回升了几级。
## YEP_CoreEngine：已到等级上限不再获得经验。rate 为 MV finalExpRate 里的出战/后备系数。
func gain_exp(amount: int, rate := 1.0, random: XRandomStream = null) -> int:
	var before := _lv
	if _lv >= max_level():
		return 0
	exp_total += int(roundf(amount * exr * rate))
	while _lv < max_level() and exp_total >= exp_for_level(_lv + 1):
		_level_up()
	if _lv != before:
		refresh_passive()
		refresh_resources(random)
	return _lv - before


# ---- 技能 ----
## installStrongActorClassificationRuntime：167～174、<GuyuActor>、<CodexSuperStrong> 的角色学弱者分档技能时改学强者那档，且不挂弱者状态
const STRONG_SKILL_REPLACE := {5968: 5969, 5970: 5971, 5972: 5973, 6235: 6216}
const STRONG_WEAK_STATES := [1035, 1273, 1274, 1276, 1277, 1279, 1280]

func is_strong_classified() -> bool:
	if XTier.tagged():
		return XTier.is_non_weak(self)  # v0.44：CodexTier.isNonWeak（超强者和强者都用强者版技能）
	var note := str(data().get("note", ""))
	return (actor_id >= 167 and actor_id <= 174) or note.contains("<GuyuActor>") or note.contains("<CodexSuperStrong>")

## 读档修复（extractSaveContents 里 repair）：弱者分档技能换成强者那档，去掉弱者状态
func repair_strong_classified() -> void:
	if not is_strong_classified():
		return
	for weak in STRONG_SKILL_REPLACE:
		if skill_ids.has(weak):
			forget_skill(weak)
			learn_skill(weak)
	for st in STRONG_WEAK_STATES:
		if state_ids.has(st):
			state_ids.erase(st)
			state_turns.erase(st)
	refresh_passive()

func learn_skill(id: int) -> void:
	read_touch()
	if XRace.learn(XState.current, self, id):  # installNativeRaceRuntime learnSkill 包装：种族技能改种族数据再 sync
		return
	if STRONG_SKILL_REPLACE.has(id) and is_strong_classified():
		id = STRONG_SKILL_REPLACE[id]
	if XTianqiNoDiffPassive.blocks_learn(id):  # 天启篇开局不发难度被动（普通难度、难度适应、天道诅咒；O-421）
		return
	if XTianqiOldSkills.blocks_learn(id):  # 天启篇不学裴钱「天道注视」（T862）
		return
	if not XWeakChallenge.can_learn(self, id):  # 弱者挑战 learnSkill 包装：10357 只给本局已通关的弱者
		return
	if not XActorModules.can_learn(self, id) or (XPowerBooks.is_power(id) and not XPowerBooks.learn_reason(self, id).is_empty()):
		return
	if XTianqiSecrets.blocks_learn(self, id):
		return
	var fresh := not skill_ids.has(id)  # 本来就会、又学一遍的不算新学会
	if fresh and not XDB.rec("Skills", id).is_empty():
		skill_ids.append(id)
		skill_ids.sort()
	XToji.learned(self, id)  # 甚尔 learnSkill 包装：学暴君时清负面状态与弱化
	XTianqiGear.learned(self, id)  # 天启篇：茉蕾觉醒时学嘤雄
	XLiuying.learned_skill(self, id)  # 流萤 learnSkill 包装：学 10628 连带学梦应
	XTianqiElements.learned_skill(self, id)  # 天启篇元素重做：元素转换书技能互斥遗忘
	XTianqiSecrets.learned_skill(self, id)  # 天启篇功法重标（T443）：同门后重顶替前重，只占 1 格
	XTianqiOldSkills.learned(self, id)  # 天启篇老招改写（T850）：斯盖天龙帝爪接过龙魂强击的熟练度
	if fresh:
		XTianqiSkillLevel.learned(self, id)  # 天启篇：新学会的招从当前上限 −3 起步（T887）
		if skill_ids.has(id):
			XTianqiSkills.sync_learn(self)  # 天启篇：学会某招就连带补的（一护半完全状态→真月牙天冲），当场就有（T1025）

func forget_skill(id: int) -> void:
	read_touch()
	if XPowerBooks.protected_forget(self, id):
		return
	skill_ids.erase(id)

## 不含异化改动的技能 id（A.nativeSkills 截的是异化各包装之前的 skills）
func native_skill_ids() -> Array[int]:
	var ids: Array[int] = skill_ids.duplicate()
	for t in all_traits():
		if int(t.code) == TRAIT_SKILL_ADD and not ids.has(int(t.dataId)):
			ids.append(int(t.dataId))
	for id in XTianqiSuitFixed.merge_ids(self, "skills", XEquipSuits.ids(self,"skills")):
		if not ids.has(id):ids.append(id)
	for id in XMagicWeapon.skills(equips):  # CP_X_MagicWeaponLearnSkill：法宝按等级学的技能；O-099 去重（原版 concat 不去重）
		if not ids.has(id):ids.append(id)
	return ids

func native_skills() -> Array:
	return _skill_records(native_skill_ids())

## user.weapons()[0].wtypeId；没武器时 0
func first_weapon_type() -> int:
	for e in equip_list():
		if e != null and e.get("kind") == "weapon":
			return int(e.get("wtypeId", 0))
	return 0


func skills() -> Array:
	if READ_MEMO and _read_depth > 0:
		var m := _read_memo()
		var key := "sk1" if _cat_bare else "sk0"
		if m.has(key):
			if READ_VERIFY:
				_read_verify("skills", m[key], _skills_now())
			return (m[key] as Array).duplicate()
		var gen := _read_gen
		var fresh: Array = _carry_fetch(key, _skills_now)
		if gen == _read_gen:  # 算的过程里有写入就不记
			m[key] = fresh
		return fresh.duplicate()
	if _batch_depth > 0:
		return (_carry_fetch("sk1" if _cat_bare else "sk0", _skills_now) as Array).duplicate()
	return _skills_now()

func _skills_now() -> Array:
	if not SKILLS_XCALL:
		return _skill_records(_skill_ids_now())
	return (_skills_entry().recs as Array).duplicate()

## 技能表的 id 部分（各 skills 包装都在这里）：跨调用缓存也每次现算，读别的角色、背包、战斗中与否、异化记录的都在这一段，所以这些变了不用挂作废
func _skill_ids_now() -> Array[int]:
	skill_ids_builds += 1
	var ids: Array[int] = native_skill_ids()
	ids.assign(XHeartsteel.skill_ids(self, ids))  # 心钢 skills 包装（第 15 个，在云裳、异化之内）：穿着时换成对应的巨人吞噬
	XYunshang.skill_ids(self, ids)  # 云裳 skills 包装（在异化之内）：天衣给的赠行／收存余光
	ids.assign(XAlienBattle.skill_ids(self, ids))  # 异化百相、无面 skills 包装（Affixes:21）：拿掉被替换的，加借来的、仿形与切换
	if XSkillProgression.managed(self):
		ids.assign(ids.filter(func(id): return XSkillProgression.unlocked(self, id)))  # 渡鸦／米拉 skills 包装：没解锁的专属技能不列（同步之外直接 learn_skill 的）
	ids.assign(XGuyu.skill_ids(self, ids))  # 谷雨 skills 包装：先许一枝开 10 级起、绽放不列、其余按解锁
	ids.assign(XTusuXuan.skill_ids(self, ids))  # 屠苏／璇 bindGrowth skills 包装：专属技能按本体等级解锁
	if XAlienBattle.devours(self):  # 异化饕餮 skills 包装（Adv:86）：战斗中多吞噬技能（原版 push 不去重）
		ids.append(XAlienBattle.devour_id())
	if ids.has(AFFIX_ABSORB_SKILL) and not has_absorb_weapon():
		ids.erase(AFFIX_ABSORB_SKILL)  # installBalanceShopV041Runtime skills 包装：背包和全体角色身上都没有本人开放专武时不列
	if not ids.has(AFFIX_ABSORB_SKILL) and XAffixAbsorb.wears_stocking(self):
		ids.append(AFFIX_ABSORB_SKILL)  # 圣诞 H（T803）：穿着红袜子（西游档）就列「专武·特效吸取」当袜中藏珍入口，没学 10455 也行
	for gsid in XTianqiGearBookFx.equip_granted_skills(self):  # T962：装备临时给技能（如 472 乱披风给 2260 狂风斧法），不动存档 skill_ids
		if not ids.has(gsid):
			ids.append(gsid)
	return XTianqiSkills.halo_top(ids)  # T952 补 1：同类光环只留最高一档（西游档原样）


# ---- 技能表跨调用缓存（O-677，T546；接 O-348 只读窗口）----
## 一张技能表＝id 表（各 skills 包装，便宜：400 个被动约 0.8 ms）＋逐条建记录（XDB.rec、秘籍封印、真气／天启篇装备／弱者词条三层视图，
## 贵：400 个被动约 7 ms）。读一次能力值要建两三遍（param_base 的 passive_values 两次……），只读窗口外每次都从头建。
## 这里按角色记住上一次建好的记录：id 表每次现算、跟上次逐项相同，且「记录这一步的全部输入」(_skills_key) 也相同，就直接用上次的。
## 记录这一步的输入（逐个对过 XDB.rec 的各层改写和三层视图，T546 交付单有清单）：
##   当前存档（对象）、天启篇档（rules）、_cat_bare、真气道法缩放（XZhenqi.daofa_scale）、秘籍原始封印表（XTianqiSecrets.sealed_raw）、
##   弱者词条投影规格（XTianqiWeakAffix.view_sig）、各层改写的回退开关（_skills_switches）、底表 Skills 的引用（XDB._tables 整张换过就作废）；
##   天启篇各模块的数据表（tianqi_data/*.json）重载走各自 reload_table，里面调 skills_touch；其余靠 _skills_epoch：
##   read_touch／state_touch／passive_touch／read_reset／batch_begin（已有的全部写入点）和 skills_touch()（测试切开关、重载数据后调）都换代。
## 按标签取的被动值（passive_values 去掉 passiveELUP 的天启篇补充那段）跟着同一份记录记住。
## 返回的是浅复制（记录对象本来就是共享的，同原来每次现算拿到的是同一批对象）。
## 回退：SKILLS_XCALL = false（每次现算，同原来）。XIYOU_READ_VERIFY=1：每次命中都现算比对，不一样当场崩。
static var SKILLS_XCALL := true
static var _skills_epoch := 0
## 角色实例号 → 缓存项（不挂在角色身上：公式预览的影子克隆照抄全部字段，见 _memo_store）
static var _skc_store := {}
## _skc_store 里各项建时用的底表 Skills（XDB._tables 的那一份）。底表整张换过（erase 重载：苍龙、贝吉特、文字修正切开关）就整个 _skc_store 作废。
## 只记一份、不挂在各项上：各项各攥一份旧表的话，频繁重载时最多 64 份整张技能表留在内存里（T546 R1 云端第 8 片 team_builder 撑到 8.6 GB）
static var _skc_tbl = null
static var skills_xcall_hits := 0
static var skills_xcall_builds := 0

## 测试切了影响技能记录的回退开关、重载了数据表之后调：所有角色的技能表缓存作废
static func skills_touch() -> void:
	_skills_epoch += 1
	_skill_replace_key = []
	_hold_gen += 1

func _skills_key() -> Array:
	var cur := XState.current
	return [_skills_epoch, cur.get_instance_id() if cur != null else 0, XTianqi.active(cur), _cat_bare,
		XZhenqi.daofa_scale(self), XTianqiBrandRealm.daofa_view_sig(self), XTianqiSecrets.sealed_raw(self), XTianqiWeakAffix.view_sig(self), _skills_switches()]

## XDB.rec 技能各层改写、三层视图用到的回退开关（切了自动作废，测试切开关不用记得调 skills_touch）。
## 新加一层改写／视图带了新开关的，加进这里
static func _skills_switches() -> int:
	var bits := 0
	for v in [XTianqi.RELEASE_OPEN, XTianqiSkills.ENABLED, XTianqiSkills.CARDS, XTianqiBase.PHASE4, XTianqiBase.REALM_OFF,
			XTianqiSect.YI, XTianqiTrumpet.ENABLED, XTianqiGeneralBooks.ENABLED, XTianqiGearBookFx.ENABLED, XGuardianRework.GROWTH_NERF, XXufeng.REWORK, XXufeng.LOCK_FIX, XXufeng.JIAN9, XRimuru.REWORK,
			XXiyouNerf.ENABLED, XQilinxing.ENABLED, XTianqiElements.ENABLED, XTianqiElements.SKILL_SHIFTS, XTianqiSecrets.ENABLED,
			XTianqiSecrets.GONGFA_REWORK, XFestRoad.ENABLED, XFest.ENABLED, XTianqiGear.ENABLED, XTianqiWeakAffix.ENABLED,
			XMagicWeapon.SCALE_99_TO_888, XTianqiElements.PHYSICAL_DUAL_KEEP_NEUTRAL, XTianqiBrand.ENABLED, XTianqiLedger.NINE_OFF, XTianqiBrandRealm.ENABLED, XTianqiBrandRealm.LINKS_ENABLED, XTianqiBrandRealm.DAOFA_ENABLED,
			ReleaseEntry.is_release()]:  # T681 R1 补烙印／NINE_OFF／境支／道法开关；后三个 T546 R1：徐凤年 9998 系数、自然物攻单／双属性、发行（天启篇各层 on() 认 RELEASE_OPEN or not is_release）
		bits = bits * 2 + (1 if v else 0)
	return bits

## 技能号 → 它换上的普攻（没有是 0）。T863 道法连击的说明每次重建技能表都要问一遍，逐条取天启篇记录一条约 0.08 ms，所以记下来；
## 存档、底表、回退开关变了或 skills_touch() 就整张丢
static var _skill_replace := {}
static var _skill_replace_key: Array = []
static func skill_replace_ids(ids: Array) -> int:
	var tbl = XDB._tables.get("Skills")
	var key := [XState.current.get_instance_id() if XState.current != null else 0, _skills_switches()]
	if _skill_replace_key.size() != 3 or _skill_replace_key[0] != key[0] or _skill_replace_key[1] != key[1] or not is_same(_skill_replace_key[2], tbl):
		_skill_replace = {}
		_skill_replace_key = key + [tbl]
	for sid in ids:
		var hit = _skill_replace.get(sid)
		if hit == null:
			hit = XBattler.replace_attack_of(XDB.rec("Skills", sid))
			_skill_replace[sid] = hit
		if hit > 0:
			return hit
	return 0


## T576 西游档卡顿（O-684）：技能 id 表在战斗里跨「轻写入」保留。
## 一次给全队回 HP／MP／TP 的行动（朵莉亚「逐浪·再释放」8153：10 人 × 三项）每写一次资源，只读窗口就作废，接着读生命／魔法上限
## 要整套重算能力值，每次都现算一遍 id 表（各 skills 包装，玩家档一次约 0.2 ms）；那一次行动现算 455 次，长帧 350 ms。
## id 表不读 HP／MP／TP、被动缓存、不带技能的状态，所以这些写入（资源写入、gain 末尾标脏、refresh 末尾 passive_touch、
## 非 STATE_HARD 的状态增减）之后照用上一次的 id 表；记录那一步跟着同一份缓存项（_skills_entry 的键，见 _skills_key）。
## 保留只在战斗里（每次行动开头 read_reset 打开，end_battle 关掉），遇到以下任何一样就作废重算：
##   - 全体：read_touch（学／忘技能、换装、HP 以外的全部已知写入）、read_reset（行动开头）、batch_begin、skills_touch、STATE_HARD 状态增减；
##   - 本人（取用时逐项比）：等级、职业、身上每格装备（按对象）、状态表、陈旧状态表、学会的技能、背包装备件数（专武吸取看背包）、
##     异化借装备的三个标记（xalien_ghosts／received／possession）。
## id 表里会在战斗中变、又没有已知写入的输入不保留（每次现算，同原来）：谷雨（花期阶段）、穿空袖藏星天衣的（借用随队友与醒取）、
##   异化词条角色（借用、仿形、夺舍、饕餮）。逐处清单见 T576 交付单。
## 回退：SKILLS_HOLD = false（每次现算 id 表；加减状态、被动缓存换新、gain 标脏照旧让技能表换代，同 T574）。
## XIYOU_READ_VERIFY=1：每次命中都现算比对，不一样当场崩。
static var SKILLS_HOLD := true
static var _hold_on := false
static var _hold_gen := 0
## 角色实例号 → [_cat_bare 为假的项, 为真的项]（不挂在角色身上：影子克隆照抄全部字段）
static var _hold_store := {}
static var skills_hold_hits := 0

## end_battle、开战：关掉保留（战斗外的写入大多不报，不跨出战斗）
## 战斗里会改 id 表、又不走 read_touch 的写入（等级升降：渡鸦／米拉、屠苏／璇按等级解锁；法宝升级：按等级学的技能）调这个
static func hold_touch() -> void:
	_hold_gen += 1

static func hold_off() -> void:
	_hold_on = false
	_hold_gen += 1
	_hold_store = {}

func _ids_held() -> Array[int]:
	if not (SKILLS_HOLD and _hold_on):
		return _skill_ids_now()
	var slot := 1 if _cat_bare else 0
	var pair = _hold_store.get(get_instance_id())
	var c = pair[slot] if pair != null else null
	if c != null and _hold_same(c):
		skills_hold_hits += 1
		if READ_VERIFY:
			verify_memo("skills_hold", self, c.ids, _skill_ids_now())
		return (c.ids as Array[int]).duplicate()
	var gen := _hold_gen
	var fp := _hold_fp()
	var ids := _skill_ids_now()
	if gen == _hold_gen and _hold_same(fp) and not _hold_volatile():
		fp.ids = ids.duplicate()
		if pair == null:
			if _hold_store.size() >= 64:
				_hold_store = {}  # 影子克隆留下的项：攒多了整表丢
			pair = [null, null]
			_hold_store[get_instance_id()] = pair
		pair[slot] = fp
	return ids

func _hold_fp() -> Dictionary:
	var cur = XState.current
	return {"gen": _hold_gen, "lv": _lv, "cls": class_id, "eq": equips.duplicate(), "st": state_ids.duplicate(),
		"stale": stale_state_ids.duplicate(), "sk": skill_ids.duplicate(), "gear": cur.gear.size() if cur != null else -1,
		"alien": has_meta("xalien_ghosts") or has_meta("xalien_received") or has_meta("xalien_possession")}

func _hold_same(c: Dictionary) -> bool:
	if c.gen != _hold_gen or c.lv != _lv or c.cls != class_id or c.st != state_ids or c.stale != stale_state_ids or c.sk != skill_ids:
		return false
	var cur = XState.current
	if c.gear != (cur.gear.size() if cur != null else -1):
		return false
	if c.alien != (has_meta("xalien_ghosts") or has_meta("xalien_received") or has_meta("xalien_possession")):
		return false
	var eq: Array = c.eq
	if eq.size() != equips.size():
		return false
	for i in eq.size():
		if not is_same(eq[i], equips[i]):  # 装备按对象比
			return false
	return true

## id 表里有战斗中会变、又没有已知写入的输入：不保留
func _hold_volatile() -> bool:
	return XGuyu.own(self) or XYunshang.key(self) == XYunshang.BORROW_KEY or not XAlienation.for_actor(self).is_empty() \
		or XAlienBattle.devours(self) or has_meta("xalien_ghosts") or has_meta("xalien_received") or has_meta("xalien_possession")

func _skills_entry() -> Dictionary:
	var ids := _ids_held()
	var key := _skills_key()
	var me := get_instance_id()
	if not is_same(_skc_tbl, XDB._tables.get("Skills")):  # 底表整张换过：全部作废（is_same 只比引用）
		_skc_store = {}
		_skc_tbl = null
	var c = _skc_store.get(me)
	if c != null and c.ids == ids and c.key == key:
		skills_xcall_hits += 1
		if READ_VERIFY:
			_read_verify("skills_xcall", c.recs, _skill_records(ids))
		return c
	var epoch := _skills_epoch
	var recs := _skill_records(ids)
	c = {"ids": ids, "key": key, "recs": recs, "pv": {}}
	skills_xcall_builds += 1
	var tbl = XDB._tables.get("Skills")  # 建完后取（建的过程里会载入）
	if not is_same(_skc_tbl, tbl):
		_skc_store = {}
		_skc_tbl = tbl
	if epoch == _skills_epoch:  # 建的过程里换了代就不留
		if _skc_store.size() >= 64:
			_skc_store = {}  # 旧存档、影子克隆留下的项：攒多了整表丢
		_skc_store[me] = c
	return c

## T572 西游档卡顿（O-679）：passive_values 走跨调用缓存（O-677）后，每次都要现算一遍 id 表（各 skills 包装）来比对，
## 绕过了只读窗口与跨步保留（O-348／状态批量）——原来走 skills() 时窗口里同一角色只建一次。玩家存档 40 次行动 id 表现算 5557→36501 次。
## 这里把缓存项本身也按 skills() 的规矩记进只读窗口（窗口里没有写入）和跨步保留（同 skills() 的 "sk0"/"sk1" 作废时机）。
## 回退：SKILLS_ENTRY_HELD = false（每次 _skills_entry 现算 id 表，同 O-677 原样）
static var SKILLS_ENTRY_HELD := true
## 专项量数：id 表现算了几次（_skill_ids_now）
static var skill_ids_builds := 0

func _skills_entry_held() -> Dictionary:
	if not SKILLS_ENTRY_HELD:
		return _skills_entry()
	if READ_MEMO and _read_depth > 0:
		var m := _read_memo()
		var key := "ske1" if _cat_bare else "ske0"
		if m.has(key):
			if READ_VERIFY:
				_read_verify("skills_entry", m[key].recs, _skill_records(_skill_ids_now()))
			return m[key]
		var gen := _read_gen
		var fresh := _skills_entry_carried(key)
		if gen == _read_gen:
			m[key] = fresh
		return fresh
	if _batch_depth > 0:
		return _skills_entry_carried("ske1" if _cat_bare else "ske0")
	return _skills_entry()

## 跨步保留（同 _carry_fetch 的 codes＝0 一组）：命中时 READ_VERIFY 只比 id 表与记录——缓存项的键里带 _skills_epoch，
## 批内挂只带特性的状态会换代，但保留槽的指纹（_carry_fp）没变，记录本身不受影响（同 skills() 的 "sk0"）
func _skills_entry_carried(key: String) -> Dictionary:
	var c = _carry_slot()
	if c == null:
		return _skills_entry()
	if c.has(key):
		carry_hits += 1
		var hit: Dictionary = c[key]
		if READ_VERIFY:
			var ids := _skill_ids_now()
			verify_memo("carry " + key, self, [hit.ids, hit.recs], [ids, _skill_records(ids)])
		return hit
	var wgen := _write_gen
	var fresh := _skills_entry()
	if wgen == _write_gen and is_same(c, _carry_slot()):
		c[key] = fresh
	return fresh

func _skill_records(ids: Array[int]) -> Array:
	var out := []
	for id in ids:
		if XTianqiSecrets.is_sealed(self, id):
			continue
		var s := XDB.rec("Skills", id)
		if not s.is_empty():
			out.append(XTianqiWeakAffix.skill_view(XTianqiGear.skill_view(XZhenqi.skill_view(s, self)), self))  # 道法按境界缩放（CodexZhenqi.skillView）；天启篇软绑定被动生效；弱者专属词条本人投影
	return out


# ---- 特性对象 ----
## 宝珠：同类新宝珠的标记特性只算阶位最高 3 件装备（installNativeOrbRuntime capDrops，见 XOrbs）
func all_traits() -> Array:
	if READ_MEMO and _read_depth > 0:
		var m := _read_memo()
		var key := "tr1" if _cat_bare else "tr0"
		if m.has(key):
			if READ_VERIFY:
				_read_verify("all_traits", m[key], _all_traits_now())
			return (m[key] as Array).duplicate()
		var gen := _read_gen
		var fresh: Array = _carry_fetch(key, _all_traits_now, CARRY_ALL_CODES)
		if gen == _read_gen:  # 算的过程里有写入就不记
			m[key] = fresh
		return fresh.duplicate()
	if _batch_depth > 0:
		return (_carry_fetch("tr1" if _cat_bare else "tr0", _all_traits_now, CARRY_ALL_CODES) as Array).duplicate()
	return _all_traits_now()

func _all_traits_now() -> Array:
	return XOrbs.filter_traits(super.all_traits(), equips)

## 只读窗口里按（特性码, 编号）分好组，同一窗口里第二次起直接取
func traits_with_id(code: int, id: int) -> Array:
	if not (READ_MEMO and _read_depth > 0):
		return super.traits_with_id(code, id)
	var m := _read_memo()
	var key := "ti1" if _cat_bare else "ti0"
	var index: Dictionary
	if m.has(key):
		index = m[key]
	else:
		var gen := _read_gen
		for t in all_traits():
			var k := int(t.code) * 100000 + int(t.dataId)
			if index.has(k):
				index[k].append(t)
			else:
				index[k] = [t]
		if gen == _read_gen:
			m[key] = index
	var out: Array = index.get(code * 100000 + id, [])
	if READ_VERIFY:
		_read_verify("traits_with_id", out, super.traits_with_id(code, id))
	return out.duplicate()


# ---- 只读窗口缓存（O-348，安卓战斗提速）----
## 一次行动结算里角色的技能表 skills() 要重算一两百次（每读一项能力值 3 次以上：被动 passivePBST／PBSTEX、装备被动……），
## 每次都走心钢、云裳、异化、谷雨等整条包装链；手机上一次行动因此停 0.3～0.5 秒。
## 「只读窗口」＝一段只读不写的计算（读一项能力值、拍一次画面快照、列能用的技能）：窗口里同一名角色的技能表、特性表、
## 按标签取的被动值只算一次，窗口一关就作废，不跨到下一次读取；窗口里一旦有已知的写入（加减状态、换装、学技能、刷新被动）
## 也当场作废（read_touch）。所以读到的值和每次重算完全一样。
## 回退：READ_MEMO = false（每次重算，同原来）。READ_VERIFY＝测试用：每次命中都重算一遍比对，不一样就记进 read_mismatches。
static var READ_MEMO := true
static var READ_VERIFY := OS.get_environment("XIYOU_READ_VERIFY") == "1"
## 环境变量 XIYOU_READ_VERIFY=1（整轮测试带上它跑）：全程比对，一次不一致就当场崩掉，那个测试必挂
static var READ_VERIFY_FATAL := OS.get_environment("XIYOU_READ_VERIFY") == "1"
static var read_mismatches: Array = []
static var read_hits := 0
static var _read_depth := 0
static var _read_gen := 0
## 缓存不放在角色身上（公式预览的影子克隆照抄角色的全部字段，不能把缓存也抄走），按角色对象另存一张表，换代就整表丢掉
static var _memo_store := {}
static var _memo_store_gen := -1

static func read_begin() -> void:
	if _read_depth == 0:
		_read_gen += 1
	_read_depth += 1

static func read_end() -> void:
	_read_depth -= 1
	if _read_depth == 0:
		_memo_store = {}  # 窗口一关就丢，不留着角色（含影子克隆）的引用
		_memo_store_gen = -1

## 行动开始：不该有没关的窗口（窗口只包同步的只读计算）；万一有就关掉并报错，不让缓存跨到写入之后
static func read_reset() -> void:
	if _read_depth != 0:
		push_error("只读窗口没有关：depth=%d" % _read_depth)
		_read_depth = 0
	_read_gen += 1
	_write_gen += 1
	_skills_epoch += 1
	_hold_gen += 1
	_hold_on = true  # T576：行动开头起保留 id 表（end_battle 关）
	batch_reset()

## 已知的写入：作废所有角色的窗口缓存
static func read_touch() -> void:
	_read_gen += 1
	_write_gen += 1
	_skills_epoch += 1
	_hold_gen += 1


# ---- 整批加减状态（O-398，进出战斗卡顿 C 车道）----
## 开战每人挂二十来个状态、收场逐个拿掉，每加减一个都整套 refresh（卸装判断、夹三项资源、同步阵亡、重建被动缓存）。
## refresh 的次数、先后、每一步做的事都照原版不变，这里只省掉重复的计算（批＝XBattleLogic 里开战挂状态、开战与收场拿战斗状态的那几段）：
## - 表跨步保留：批里加减状态按类别（XBattler.state_class）只作废会变的表——没有特性的状态不动技能表、特性表；有特性但不加技能的
##   不动技能表，特性这一组里只丢用到它那几个特性码的项（特性表整张丢；按码取的集合、「一件都不用卸」的结论只在码相交时丢）。
##   留下的表按角色存到下一步用；只读窗口照旧每次新开，能力值、三项上限每步照算（能力值链上的模块会读状态，不留）。
##   别的已知写入（read_touch、HP／MP／TP 写入、跑状态效果）照旧全部作废。每代首次取用先比指纹：会改技能表的状态、陈旧状态、
##   层数、学会的技能、等级、职业、破甲倍率、每格装备对不上就全丢；带特性的状态有出入，就按有出入的那几个状态的特性码丢。
## - 被动缓存延后：批里的 refresh_passive 只记「欠着」，读的时候（passive_cache）、跑状态效果之前、批结束时再建；
##   中间没人读的重建本来就会被下一次重建盖掉。
## 回退：STATE_BATCH = false（同原来：每步全部作废、每步重建）。XIYOU_READ_VERIFY=1：保留的表每次取用都重算比对、
## 欠着的被动缓存当场也建一份、补建时比对，不一样当场崩。
static var STATE_BATCH := true
static var _batch_depth := 0
static var _write_gen := 0
static var _carry := {}
static var _passive_owed: Array = []
static var carry_hits := 0

static func batch_begin() -> void:
	_skills_epoch += 1
	_hold_gen += 1
	if _batch_depth == 0:
		_write_gen += 1
	_batch_depth += 1

static func batch_end() -> void:
	_batch_depth -= 1
	if _batch_depth <= 0:
		_batch_depth = 0
		passive_flush_all()
		_carry = {}

## 行动开始、开战、收场开头：不该有没关的批（中途出错跳出就会留下）；万一有就关掉并报错，把欠着的被动缓存建好
static var batch_leaks := 0
static var batch_leak_quiet := false  # 测试故意留一个没关的批时不报错
static func batch_reset() -> void:
	if _batch_depth != 0:
		batch_leaks += 1
		if not batch_leak_quiet:
			push_error("整批加减状态没有关：depth=%d" % _batch_depth)
		_batch_depth = 0
	passive_flush_all()
	_carry = {}

## 加减状态：批里不是 STATE_HARD 的只换代（只读窗口作废；跨步保留的表下次取用时按指纹的出入丢该丢的）；其余同 read_touch
static func state_touch(id: int) -> void:
	var hard := XBattler.state_class(id) == XBattler.STATE_HARD
	if hard or not SKILLS_HOLD:
		_skills_epoch += 1  # 技能表跨调用缓存（T546）：加减状态换代（T576 起只有 STATE_HARD 换代：别的状态不改 id 表、不改记录）
	if STATE_BATCH and _batch_depth > 0 and not hard:
		_read_gen += 1
	elif SKILLS_HOLD and not hard:
		_read_gen += 1  # T576：批外不带技能的状态——只读窗口、跨步保留作废，技能表（id 表保留、记录）不动
		_write_gen += 1
	else:
		read_touch()

## 被动缓存换新：它不是技能表、特性表的输入，批里只作废只读窗口
static func passive_touch() -> void:
	if not SKILLS_HOLD:
		_skills_epoch += 1  # T576 起不换代：被动缓存不是技能表的输入
	if STATE_BATCH and _batch_depth > 0:
		_read_gen += 1
	elif SKILLS_HOLD:
		_read_gen += 1
		_write_gen += 1
	else:
		read_touch()

static func passive_flush_all() -> void:
	while not _passive_owed.is_empty():
		var a: XActor = _passive_owed.pop_front()
		a._passive_flush()

func _passive_flush() -> void:
	if not _passive_pending:
		return
	_passive_pending = false
	_refresh_passive_now()
	if READ_VERIFY:
		verify_memo("passive_owed", self, _passive_cache, _passive_expect)
		_passive_expect = {}

var _passive_pending := false
var _passive_expect := {}

func _carry_fp() -> Array:
	var hard: Array[int] = []
	var traited: Array[int] = []
	for id in state_ids:
		var cls := XBattler.state_class(id)
		if cls == XBattler.STATE_HARD or XTianqiSkills.is_passive_elup_state(id):
			hard.append(id)
		elif cls == XBattler.STATE_TRAITS:
			traited.append(id)
	return [hard, stale_state_ids.duplicate(), state_floors.duplicate(), skill_ids.duplicate(), _lv, class_id, zq_pojia_rate, equips.duplicate(), traited]

static func _carry_fp_same(a: Array, b: Array) -> bool:
	for i in 7:
		if a[i] != b[i]:
			return false
	var ea: Array = a[7]
	var eb: Array = b[7]
	if ea.size() != eb.size():
		return false
	for i in ea.size():
		if not is_same(ea[i], eb[i]):  # 装备按对象比（不逐字段比）
			return false
	return true

## 本角色跨步保留的表；不在批里、或三处重入护栏开着时没有。"tr" 里是特性这一组：键 → [用到的特性码（按位）, 值]
const CARRY_ALL_CODES := -1
const CARRY_EQUIP_CODES := (1 << 51) | (1 << 52) | (1 << 53) | (1 << 54) | (1 << 55)
func _carry_slot():
	if _batch_depth <= 0 or not STATE_BATCH or XYunshang._pair_guard or XXuanBattle._param_guard or XTusu._param_guard:
		return null
	var c = _carry.get(self)
	if c == null or c.wgen != _write_gen or c.rgen != _read_gen:
		var fp := _carry_fp()
		if c == null or c.wgen != _write_gen or not _carry_fp_same(c.fp, fp):
			c = {"wgen": _write_gen, "fp": fp, "tr": {}}
			_carry[self] = c
		elif c.fp[8] != fp[8]:
			var changed := 0
			for id in c.fp[8]:
				if not fp[8].has(id):
					changed |= XBattler.state_trait_mask(id)
			for id in fp[8]:
				if not c.fp[8].has(id):
					changed |= XBattler.state_trait_mask(id)
			if changed == 0:
				changed = CARRY_ALL_CODES  # 成员没变、次序变了：特性的先后跟着变，这组全丢
			var tr: Dictionary = c.tr
			for key in tr.keys():
				if int(tr[key][0]) & changed != 0:
					tr.erase(key)
			c.fp = fp
		c.rgen = _read_gen
	return c

## 取一张保留的表（不要改它；要改先复制）。codes＝0：只跟技能表走的那组；非 0：特性这一组，值用到的特性码。
## 没有就现算，算的过程里没有写入才留下
func _carry_fetch(key: String, compute: Callable, codes := 0):
	var c = _carry_slot()
	if c == null:
		return compute.call()
	var store: Dictionary = c if codes == 0 else c.tr
	if store.has(key):
		carry_hits += 1
		var hit = store[key] if codes == 0 else store[key][1]
		if READ_VERIFY:
			verify_memo("carry " + key, self, hit, compute.call())
		return hit
	var wgen := _write_gen
	var rgen := _read_gen
	var fresh = compute.call()
	if wgen == _write_gen and is_same(c, _carry_slot()):
		if codes == 0:
			c[key] = fresh
		elif rgen == _read_gen or _read_depth == 0:  # 特性这组：算的过程里换过代（状态有出入）就不留；窗口外开窗换的代不算
			c.tr[key] = [codes, fresh]
	return fresh

func _read_memo() -> Dictionary:
	if _memo_store_gen != _read_gen:
		_memo_store_gen = _read_gen
		_memo_store = {}
	# 三处「取对方那一项时不再套自己」的重入护栏（万法同裳物攻／魔攻取高、璇共宿、屠苏盾相补底）开着时算出的值与平时不同，各存各的
	var ctx := (1 if XYunshang._pair_guard else 0) | (2 if XXuanBattle._param_guard else 0) | (4 if XTusu._param_guard else 0)
	var store: Dictionary = _memo_store
	if ctx != 0:
		store = _memo_store.get_or_add(ctx, {})
	var m = store.get(self)
	if m == null:
		m = {}
		store[self] = m
	return m

## 记忆命中时的比对（O-390 等，同 _read_verify 的规矩）：不一样就记下、报错，XIYOU_READ_VERIFY=1 时当场崩
static func verify_memo(what: String, b, cached, fresh) -> void:
	read_hits += 1
	if cached != fresh:
		var who := int(b.actor_id) if b is XActor else -1
		if read_mismatches.size() < 50:
			read_mismatches.append([what, who, str(cached).left(300), str(fresh).left(300)])
		push_error("记忆不一致：%s 角色 %d" % [what, who])
		if READ_VERIFY_FATAL:
			OS.crash("记忆不一致（XIYOU_READ_VERIFY=1）：%s 角色 %d" % [what, who])

func _read_verify(what: String, cached, fresh) -> void:
	read_hits += 1
	if cached is float and fresh is float and is_nan(cached) and is_nan(fresh):
		return
	if cached != fresh:
		if read_mismatches.size() < 50:
			read_mismatches.append([what, actor_id, str(cached).left(300), str(fresh).left(300)])
		push_error("只读窗口缓存不一致：%s 角色 %d：%s ≠ %s" % [what, actor_id, str(cached).left(200), str(fresh).left(200)])
		if READ_VERIFY_FATAL:
			OS.crash("只读窗口缓存不一致（XIYOU_READ_VERIFY=1）：%s 角色 %d" % [what, actor_id])

## 渡鸦黑暗侵蚀的状态缓存时序（见 raven.gd on_tp_refresh）：tp_refreshed＝本次 apply 里伤害充 TP 已 refresh；
## stale_state_ids＝已在身上但特性缓存还没重建、特性暂读不到的状态（krz 状态缓存时序）
var rv_tp_refreshed := false
var stale_state_ids: Array = []

func trait_objects() -> Array:
	var out := [XTianqiSkills.actor_trait_obj(self, data()), class_data()]
	out.append_array(stat_equips())
	if not stale_state_ids.is_empty():
		for st in states():
			if not stale_state_ids.has(int(st.get("id", 0))):
				out.append(st)
	else:
		out.append_array(states())
	if stale_state_ids.is_empty() or not XBattleLogic.STALE_TIMING:
		out.append_array(floor_states())  # CP_StateFloor traitObjects 包装：隐月多出的层
	else:
		# fix6（审查 46 P3-1）：本体还陈旧时多出的层也一起不算（原版隐月恒 1 层、量不到；O-178 叠层跟本体同进缓存，见 raven_reflect_probe reffloor.*）
		for st in floor_states():
			if not stale_state_ids.has(int(st.get("id", 0))):
				out.append(st)
	out.append_array(XMagicWeapon.trait_objects(equips))  # CP_MagicWeapon：升级特性对象按法宝等级重复
	out.append_array(XThreeGrowth.recruit_dup_objects(self))  # O-137：开关关时重现原版招募后百谷生倍率重复
	var resistance := []
	for id in XTianqiSuitFixed.merge_ids(self, "statesResist", XEquipSuits.ids(self,"statesResist")):
		resistance.append({"code":TRAIT_STATE_RESIST,"dataId":id,"value":1})
	if not resistance.is_empty():out.append({"traits":resistance})
	out.append_array(XAlienBattle.gear_effects(self))  # 异化吞器、献器 traitObjects 包装（Adv:81-85）：借用／收到的登记效果
	return out


func states() -> Array:
	if not STATES_MEMO:
		return _actor_states_now()
	return _actor_states_memo().duplicate()

## O-390：本体状态表没重算（_states_ver 没变）、套装给的状态也一样时直接用上次排好的表（不给副本，调用方自己复制）
func _actor_states_memo() -> Array:
	var base := _states_memo_list()
	var suit_ids := XTianqiSuitFixed.merge_ids(self, "states", XEquipSuits.ids(self, "states"))
	if _actor_states_ver == _states_ver and _actor_states_suits == suit_ids:
		if READ_VERIFY:
			verify_memo("actor_states", self, _actor_states_list, _actor_states_now())
		return _actor_states_list
	var result := base.duplicate()
	for id in suit_ids:
		var state := XDB.rec("States",id)
		if not state.is_empty() and not result.has(state):result.append(state)
	_actor_states_list = _sort_by_priority(result)
	_actor_states_ver = _states_ver
	_actor_states_suits = suit_ids
	_actor_states_gen += 1
	return _actor_states_list

## 状态表的版本号：表重算一次加一（只在 STATES_MEMO 开时有意义）；侧栏格子按它记忆（XSideStatus.CELL_MEMO）
func states_stamp() -> int:
	_actor_states_memo()
	return _actor_states_gen

var _actor_states_gen := 0
var _actor_states_ver := -1
var _actor_states_suits: Array = []
var _actor_states_list: Array = []

func _actor_states_now() -> Array:
	var result := _states_now()
	for id in XTianqiSuitFixed.merge_ids(self, "states", XEquipSuits.ids(self,"states")):
		var state := XDB.rec("States",id)
		if not state.is_empty() and not result.has(state):result.append(state)
	return _sort_by_priority(result)

## GT_EquipSuitCore.sortEquipSuitBonusStates：接上套装状态后整表按优先级降序再排（V8 稳定排序，同优先级保持原先后），
## 所以优先级 50 的套装状态排在优先级更低的普通状态前面，不是一律接在末尾。
## 原版 YEP_AutoPassiveStates 在 plugins.js 里停用（v0.28、v0.62.12 都是），没有被动状态这一段。
static func _sort_by_priority(rows: Array) -> Array:
	var sorted := true
	for i in range(1, rows.size()):
		if int(rows[i].get("priority", 0)) > int(rows[i - 1].get("priority", 0)):
			sorted = false
			break
	if sorted:
		return rows
	var keyed := []
	for i in rows.size():
		keyed.append([-int(rows[i].get("priority", 0)), i, rows[i]])
	keyed.sort_custom(func(x, y): return x[0] < y[0] or (x[0] == y[0] and x[1] < y[1]))
	return keyed.map(func(k): return k[2])

func param_rate(i: int) -> float:
	var suit := XEquipSuits.value(self,"param",i,true)
	var base := XTianqiBase.class_rate_strip(self, i, super.param_rate(i)) + (XTianqiSuitFixed.param_rate(self, i) - 1.0)  # 天启篇期四：职业属性倍率不算（CLASS_RATE_OFF）；2E 单件套属性倍率归固定词条（T672）
	return base * suit * XTianqiLedger.param_cap(self, i, base, suit) * (1.0 + XPowerBooks.param_rate_bonus(self, i) / 100.0) * XActorModules.param_rate(self, i) * XTianqiQiyinEffects.param_rate(self, i) * XTianqiQiyinDragonRun.param_rate(self, i) * XTianqiAffixBattle.param_rate(self, i) * XTianqiSkills.param_rate(self, i) * XTianqiBrand.def_rate(self, i) * XTianqiBrandRealm.param_rate(self, i) * XTianqiFukong.param_rate(self, i) * XTianqiRunewordSigs.param_rate(self, i) * XTianqiOrbSets.param_rate(self, i) * XTianqiBreaker.param_rate(self, i) * XTianqiAbyssWeapons.param_rate(self, i) * XTianqiSuits.param_rate(self, i)  # T778（2D 龙人传说双攻叠层）；T932 粉碎；T773 C2（破印兵器属性倍率）；T764（宝珠共鸣曜岳／寒渊）；T680（2M 十字军／修罗斩）；天启篇境底＋境支属性（T514）；天启篇芙空彗尾喷射（T647）；天启篇烙印皮薄（物防、魔防）；伤害加成总账期三：九线属性封顶（param_cap，天启篇才不为 1）；天启篇技能重构：击杀成长；天启篇殉印 2 件最大生命、七首之龙龙血全属性、天启篇词条属性%；专属角色模块的 paramRate 包装（饿狼形态倍率）

# ---- dsPassiveSkill：被动标签只从已有技能读取 ----
func passive_values(tag: String) -> Array:
	if READ_MEMO and _read_depth > 0:
		var m := _read_memo()
		var key := ("pv1:" if _cat_bare else "pv0:") + tag
		if m.has(key):
			if READ_VERIFY:
				_read_verify("passive_values " + tag, m[key], _passive_values_now(tag))
			return (m[key] as Array).duplicate()
		var gen := _read_gen
		var fresh: Array = _carry_fetch(key, _passive_values_now.bind(tag))
		if gen == _read_gen:  # 算的过程里有写入就不记
			m[key] = fresh
		return fresh.duplicate()
	if _batch_depth > 0:
		return (_carry_fetch(("pv1:" if _cat_bare else "pv0:") + tag, _passive_values_now.bind(tag)) as Array).duplicate()
	return _passive_values_now(tag)

func _passive_values_now(tag: String) -> Array:
	var out := []
	if SKILLS_XCALL and get_script() == XActor:  # 测试里改写了 skills() 的子类照旧走 skills()
		var e := _skills_entry_held()
		var pv: Dictionary = e.pv
		if not pv.has(tag):
			var vals := []
			for s in e.recs:
				var m: Dictionary = s.get("meta", {})
				if m.has(tag):
					vals.append(m[tag])
			pv[tag] = vals
		out = (pv[tag] as Array).duplicate()
	else:
		for s in skills():
			var m: Dictionary = s.get("meta", {})
			if m.has(tag):
				out.append(m[tag])
	if tag.begins_with("passiveELUP"):  # T451（T449 核 P2-1）：天启篇 skill_rework 改写装备／状态的 note_add passiveELUP
		out.append_array(XTianqiSkills.passive_elup_extra(self, tag))
	return out

## T766：天启篇 replace_attack_objects 读取经 XTianqiSkills.gear_view 改写后的装备备注（让戮仙剑 78／轩辕剑 92 的
## <Replace Attack: 10753> 等改写真正生效，不再把 10 段 9926 当普攻）；西游档零改动；false＝回退到未过 gear_view 的旧行为
static var REPLACE_ATTACK_TIANQI_VIEW := true


## Game_Actor.replaceAttackSkillId：状态 → 装备（按槽序）→ 技能 → 职业 → 角色
func replace_attack_objects() -> Array:
	var out := replace_attack_worn()
	out.append_array(skills())
	out.append(class_data())
	out.append(data())
	return out

## 排在技能前面的那几样：状态、装备、自带。不读技能表（道法连击的说明在建技能表时算，XTianqiAttackLine.replaced_id 要用）
func replace_attack_worn() -> Array:
	var out := super.replace_attack_objects()
	if REPLACE_ATTACK_TIANQI_VIEW and XTianqiSkills.cards_on():
		for e in equip_list():
			out.append(XTianqiSkills.gear_view(e))
	else:
		out.append_array(equip_list())
	var own := XTianqiWeaponRework.innate_attack(self)  # T771：专武给的招牌普攻改成自带，排在装备之后
	if own > 0:
		out.append({"note": "<Replace Attack: %d>" % own})
	return out

## Game_Actor.weaponUnleashes：状态 → 装备（按槽序）→ 职业 → 角色
func weapon_unleash_objects() -> Array:
	var out := super.weapon_unleash_objects()
	if REPLACE_ATTACK_TIANQI_VIEW and XTianqiSkills.cards_on():  # T874：武器触发同样读改写后的备注（至臻霸王丸改成替换普攻后不再触发）
		for e in equip_list():
			out.append(XTianqiSkills.gear_view(e))
	else:
		out.append_array(equip_list())
	out.append(class_data())
	out.append(data())
	return out

const TOJI := 171
const TOJI_MAIN := [10216, 10217, 10218, 10219]
const TOJI_SHAPES := [2630, 2631, 2632, 2633]

## T1018 回退：false＝普攻被换成技能的人，被封战技／封魔法时连攻击都放不出
static var SEALED_ATTACK_BACK := true

## T1018：启封里普攻被换成技能、那招又正被封着放不出时，退回普通「攻击」；封印一解除就恢复。手动指令、自动战斗、is_attack 都读这里
func attack_skill_id() -> int:
	var id := _own_attack_id()
	return ATTACK_SKILL_ID if id != ATTACK_SKILL_ID and SEALED_ATTACK_BACK and not state_ids.is_empty() and _attack_sealed(id) else id


## 封印的判法同 XBattleLogic.can_use 的两条（技能类型、单个技能）；屠苏武具态的「归形」不算普攻，不管
func _attack_sealed(id: int) -> bool:
	if not XTianqiSkills.cards_on() or XTusu.bound_tusu(self):
		return false
	if traits_set(XBattler.TRAIT_SKILL_SEAL).has(id):
		return true
	var rec := XDB.rec("Skills", id)
	var stype := int(rec.get("stypeId", 0))
	return stype > 0 and traits_set(XBattler.TRAIT_STYPE_SEAL).has(stype) and not XAlienBattle.silence_bypass(self, rec)


## 甚尔（installNativeTojiRuntime）：普攻是当前形态的主技能（没有形态状态算第一形态）；宿傩（installNativeSukunaRuntime）恒为 10238
func _own_attack_id() -> int:
	if actor_id == TOJI:
		for i in TOJI_SHAPES.size():
			if is_state_affected(TOJI_SHAPES[i]):
				return TOJI_MAIN[i]
		return TOJI_MAIN[0]
	if actor_id == XSukuna.ACTOR:
		return 10238
	if actor_id == XTusu.ACTOR:
		return XTusu.attack_id(self, super.attack_skill_id())  # 屠苏 attackSkillId 包装：武具态恒为归形
	return XTianqiFukong.attack_id(self, super.attack_skill_id())  # T647：芙空／咩咩子按形态替换普攻（仅天启篇）

func attack_skill() -> Dictionary:
	return XTianqiAttackLine.typed(self, super.attack_skill())  # T881：魔攻高的人 1 号普攻改法术招

## 指令窗「攻击」那一项的名字：YEP_WeaponUnleash addAttackCommand 取技能的 commandAttackText（备注 <Command Text: x>／<Attack Text: x>，
## 同义 Name，后写的盖前面；没有就技能名）；甚尔（installNativeTojiRuntime）直接用技能名
func attack_command_text() -> String:
	var skill := attack_skill()
	if actor_id == TOJI:
		return str(skill.get("name", ""))
	var text := str(skill.get("name", ""))
	for line in str(skill.get("note", "")).split("\n"):
		var m := _command_text_line.search(line)
		if m:
			text = m.get_string(2)
	return text

static var _command_text_line := RegEx.create_from_string("(?i)<(COMMAND NAME|COMMAND TEXT|ATTACK NAME|ATTACK TEXT):[ ](.*)>")

## 道法（XZhenqi）：连击普攻次数＋1、分神必定再动＋1
## 天启篇九线来源停用（XTianqiLedger.NINE_OFF，总账期三补）：九线装备／套装状态／宝珠的特性 34、61，秘籍书与套装技能的 passiveAPLUS，道法连击、分神都不算
func attack_times_add() -> float:
	if XTianqiLedger.active():
		return float(XTianqiLedger.own_attack_times(self))  # T977：启封只剩自带的；道法、装备给的攻击速度在 XTianqiAttackLine.speed 里算
	var nine := XTianqiLedger.nine_off(self)
	var tq := XTianqi.active(XState.current)
	var base := XTianqiLedger.nine_attack_times(self) if nine else super.attack_times_add()
	return base + (1.0 if XZhenqi.has_daofa(self, "lianji") and not nine and not tq else 0.0) + XTianqiAffixBattle.attack_times(self)  # 天启篇词条「连击」；T681 R1（P2-3）天启篇不走原版道法连击

func action_plus_set() -> Array:
	var nine := XTianqiLedger.nine_off(self)
	var tq := XTianqi.active(XState.current)
	var out := XTianqiLedger.nine_action_plus(self) if nine else super.action_plus_set()
	# dsPassiveSkill Game_Actor.actionPlusSet：每个 <passiveAPLUS:N%> 被动加一项追加行动几率（取第一个整数 ×0.01）
	for m in (XTianqiLedger.nine_aplus_values(self) if nine else passive_values("passiveAPLUS")):
		var found := RegEx.create_from_string("(\\d+)").search(str(m))
		if found:
			out.append(float(found.get_string(1)) * 0.01)
	if XZhenqi.has_daofa(self, "fenshen") and not nine and not tq:  # T681 R1（P2-3）天启篇不走原版道法分神
		out.append(1.0)
	XActorModules.action_plus_set(self, out)  # 专属角色模块的 actionPlusSet 包装（黄泉 10175）
	XQilinxing.action_plus_set(self, out)  # T702（B10）：西游档 142 踏水无痕 10104 补回被重复标签覆盖的 35% 再动
	XTianqiAffixBattle.action_plus_set(self, out)  # 天启篇词条「再动」
	return out

## dsPassiveSkill <SvPngFd: N>（防具 2937 巨人指环等、状态 1120 人鱼化身）：战斗里角色立绘（Sprite_Actor 主图）放大 N 倍。
## 解析顺序 装备→技能→状态，后面的盖前面的；缓存在开战时刷新（战斗中途换装不更新，scan2_probe svpng），所以只在建立立绘时取一次。
func sv_png_scale() -> float:
	return XSvPngFd.scale(self)  # 与白龙 visual1 重复实现，统一到 XSvPngFd

## dsPassiveSkill passiveGUARD（技能 10089 苍龙*破晓）：Game_Actor.isGuard 恒真，不看能不能行动；受伤按 ÷(2×grd)、战斗里一直摆防御姿势（passive_probe guard）
func is_guard() -> bool:
	return super.is_guard() or not passive_values("passiveGUARD").is_empty()

## dsPassiveSkill：passiveSUBS 掩护、passivePRETP 保留 TP（灵台、护法等技能）
func is_substitute() -> bool:
	return super.is_substitute() or not passive_values("passiveSUBS").is_empty()

func is_preserve_tp() -> bool:
	return super.is_preserve_tp() or not passive_values("passivePRETP").is_empty()

## dsPassiveSkill：<passiveATKST状态编号:付与率%> 加进攻击附加状态，付与率按 % 加到 attackStatesRate（如破甲 2705:100%）
func attack_states() -> Array:
	var out := super.attack_states()
	for s in skills():
		for k in s.get("meta", {}):
			if str(k).begins_with("passiveATKST") and str(k).substr(12).is_valid_int() and not out.has(int(str(k).substr(12))):
				out.append(int(str(k).substr(12)))
	return out

func attack_states_rate(id: int) -> float:
	var v := super.attack_states_rate(id)
	for m in passive_values("passiveATKST%04d" % id):
		v += _num(m) * 0.01
	return v

## dsPassiveSkill：<passiveSTREG状态编号> 状态无效化（Game_Actor.stateResistSet 追加；编号位数不定，007／0007／00010 都按数值）。
## 只认技能（含特性 43 加的、状态给的）上的标签，防具 4088 阎罗兜帽备注里的同名标签原版不读（参照 passive_probe streg）。
## 原版 stateResistSet 跟着角色 refresh 才重算；这里随技能表即时读，时序同其它被动标签与特性 14。
func traits_set(code: int) -> Array:
	if STATE_BATCH and _batch_depth > 0:
		return (_carry_fetch(("ts1:" if _cat_bare else "ts0:") + str(code), _traits_set_now.bind(code), CARRY_ALL_CODES if code < 0 or code > 62 else 1 << code) as Array).duplicate()
	return _traits_set_now(code)

func _traits_set_now(code: int) -> Array:
	var out := super.traits_set(code)
	if code == TRAIT_STATE_RESIST:
		for id in passive_state_resists():
			if not out.has(id):
				out.append(id)
		for id in XTianqiBuffType.resists(self):  # T1029：启封按类型免疫（<ImmunityBuff>）
			if not out.has(id):
				out.append(id)
	return out

func passive_state_resists() -> Array:
	var out := []
	for s in skills():
		for k in s.get("meta", {}):
			var key := str(k)
			if key.begins_with("passiveSTREG") and key.substr(12).is_valid_int() and not out.has(int(key.substr(12))):
				out.append(int(key.substr(12)))
	return out

static func _num(v) -> float:
	var r := RegEx.create_from_string("[-+]?\\d*\\.?\\d+")
	var m := r.search(str(v))
	return float(m.get_string()) if m else 0.0

static func _param_boost(base: float, meta) -> float:
	var s := str(meta)
	return floorf(base * _num(s) * 0.01) if s.contains("%") else _num(s)

func _condition(cond: String, value: float) -> bool:
	match cond:
		"HPUP": return hp_rate() >= value * 0.01
		"HPLW": return hp_rate() <= value * 0.01
		"MPUP": return mp / maxf(mmp, 1.0) >= value * 0.01
		"MPLW": return mp / maxf(mmp, 1.0) <= value * 0.01
		"TPUP": return tp / maxf(max_tp(), 1.0) >= value * 0.01  # Game_Actor.evaluateCondition 也有 TPUP／TPLW（3219、4924、4925 的 passivePBSTEX2 用 TPUP）
		"TPLW": return tp / maxf(max_tp(), 1.0) <= value * 0.01
	return false

## 被动标签的编号只取一位（原插件 ('0'+id).slice(-1)）
func _tag(prefix: String, i: int) -> String:
	return prefix + str(i % 10)

func param_base_direct(i: int) -> float:
	var tq := XTianqiBase.param_base(self, i)  # 天启篇期四（总开关关着为 NAN）：本体读标准线＋职责模板，不读职业曲线
	if not is_nan(tq):
		return tq
	var params: Array = class_data().params
	return float(params[i][_lv])

## 不含修炼的基础值（本体＋passivePBST／passivePBSTEX）
func _param_base_core(i: int) -> float:
	var base := param_base_direct(i)
	var v := base
	for m in passive_values(_tag("passivePBST", i)):
		v += _param_boost(base, m)
	for m in passive_values(_tag("passivePBSTEX", i)):
		var parts := str(m).split(",")
		if parts.size() >= 3 and _condition(parts[1].strip_edges(), float(parts[2])):
			v += _param_boost(base, parts[0])
	return v

## 天启篇白板合计（T531，预算稿 v0.16 九.4／D290）：不含修炼的基础值（含 XActorModules.param_base）＋装备／加值白板 param_plus
func param_whiteboard(i: int) -> float:
	return XActorModules.param_base(self, i, _param_base_core(i)) + param_plus(i)

func param_base(i: int) -> float:
	var v := _param_base_core(i)
	if XTianqiMoney.training_whiteboard_on():
		# 天启篇白板修炼（T531）：先经 XActorModules.param_base（镜流星魂等）再叠修炼，避免装备白板修炼被翻倍；西游档或回退关时走下方原路径
		return XActorModules.param_base(self, i, v) + XTraining.param_bonus(self, i)
	v += XTraining.param_bonus(self, i)
	return XActorModules.param_base(self, i, v)  # 专属角色模块的 paramBase 包装（镜流星魂）

## 装备属性；被动 passiveWPNMxx / passiveARMMxx 按武器/防具类型放大该装备的正值属性。
## 178 持剑：全量＋(全量−去掉武器槽)，即剑的整份贡献再算一遍（CodexCat paramPlus 包装）
func param_plus(i: int) -> float:
	var full := _param_plus(i)
	if not XCat.enabled_sword(self):
		return full + XRaceBattle.param_plus(self, i)
	_cat_bare = true
	var bare := _param_plus(i)
	_cat_bare = false
	return full + (full - bare) + XRaceBattle.param_plus(self, i)  # 种族灵族：武器本体 ×q/2（包在小猫剑圣外层）

func _param_plus(i: int) -> float:
	var v := XParamPlus.bonus(self, i) + XTianqiSuitFixed.merge_value(self,"param",i,false, XEquipSuits.value(self,"param",i,false))
	var half := XTianqiSkills.offhand_half()  # 天启篇卡：双持时副手武器只算一半属性
	var weapons := 0
	for e in XTianqiGear.stat_list(equip_list()):  # 天启篇：普通坐骑原来的属性不算
		var w := 0.0
		var p := XTianqiGear.param_of(e, i)  # 期四装备八项（T104）：关着同 float(e.params[i])
		w += p
		if p > 0.0:
			var tag := ("passiveWPNM%02d" % int(e.wtypeId)) if e.kind == "weapon" else ("passiveARMM%02d" % int(e.atypeId))
			for m in passive_values(tag):
				w += _param_boost(p, m)
		w += magic_param(e, i)
		w += custom_param(e, i)
		if e.kind == "weapon":
			weapons += 1
			if half and weapons == 2:
				w *= 0.5
		v += w
	return XHeartsteel.param_plus(self, i, XActorModules.param_plus(self, i, v))  # 专属角色模块的 paramPlus 包装（黄泉 10176／10177／10182）；心钢旧版累计生命

## YEP_EquipCore evalParamPlus：<Custom Parameters> 由转换器解析成每项能力的 常数 + 等级系数 × 等级 + Σ 变量系数 × v[编号]，
## 每次按当前等级与变量求值；不受 passiveWPNM／ARMM 放大（那只看 item.params）。原件按数据库基础编号取（实例复制原件的 parameterEval）。
static var _custom_param_cache := {}
## T790（D347）：启封下 EV054 7 把角色专武不再叠加原版 <Custom Parameters> 等级成长（避免双吃底子；T768 撤除专武时整体替换）。false＝回退。西游档恒不生效。
static var EV054_NO_CUSTOM_PARAM := true
const EV054_CUSTOM_PARAM_WEAPONS := [2021, 2022, 2019, 2020, 78, 2023, 92]

func custom_param(e: Dictionary, i: int) -> float:
	var kind := str(e.get("kind", ""))
	var base := int(e.get("base", e.get("id", 0)))
	if EV054_NO_CUSTOM_PARAM and kind == "weapon" and EV054_CUSTOM_PARAM_WEAPONS.has(base) and XTianqi.active(XState.current):
		return 0.0
	var is_rm := kind == "weapon" and base == XRimuru.WPN_ETERNAL
	var key := ("%s:%d:rm" if (is_rm and XRimuru.xiyou_save_on()) else ("%s:%d:xy" if (not is_rm and XXufeng.xiyou_save_on()) else "%s:%d")) % [kind, base]
	if not _custom_param_cache.has(key):
		var rec := XDB.rec("Weapons" if kind == "weapon" else "Armors", base)
		var cp: Dictionary = (rec if not rec.is_empty() else e).get("customParams", {})
		_custom_param_cache[key] = [cp.get("params", []), float(cp.get("levelCap", 0))]
	var terms: Array = _custom_param_cache[key][0]
	if terms.is_empty():
		return 0.0
	var cap: float = _custom_param_cache[key][1]
	var t: Dictionary = terms[i]
	var v: float = float(t.k) + float(t.level) * (minf(_lv, cap) if cap > 0.0 else float(_lv))  # levelCap：重制写的成长封顶（冠军戒指·欢庆 60 级），原版数据没有这个键
	for vid in t.vars:
		v += float(t.vars[vid]) * (XState.current.variable(int(vid)) if XState.current else 0.0)
	return v

## CP_MagicWeapon paramPlus：法宝加 等级 × 每级成长（西游档启用 XMagicWeapon.SCALE_99_TO_888 时按 99→888 线性折算，老存档 >99 级防爆封顶）；
## 成长在载入时从数据库原件备注解析一次（实例复制原件的 paramPlusPerLevel），不受 passiveWPNM／ARMM 放大。等级取 XEquipmentView.level（实例 level，缺省 <Init Level>）。
static var _magic_growth_cache := {}


## 只读查询法宝 8 项原始每级成长（未折算；三法宝按当前进化状态取，普通法宝按数据库原件备注缓存；不改写原件）
static func magic_per_level(e: Dictionary) -> Array:
	if not XMagicWeapon.is_magic(e):
		return [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var grown := XThreeGrowth.growth_of(e)
	if not grown.is_empty():
		return grown
	var kind := str(e.get("kind", ""))
	if kind == "":
		kind = "weapon" if e.has("wtypeId") else "armor"
	var base := int(e.get("base", e.get("id", 0)))
	var is_rm := kind == "armor" and base == XRimuru.ARM_FABAO
	var key := ("%s:%d:rm" if (is_rm and XRimuru.xiyou_save_on()) else ("%s:%d:xy" if (not is_rm and XXufeng.xiyou_save_on()) else "%s:%d")) % [kind, base]
	if not _magic_growth_cache.has(key):
		var rec := XDB.rec("Weapons" if kind == "weapon" else "Armors", base)
		_magic_growth_cache[key] = XPower.magic_growth(rec if not rec.is_empty() else e)
	return _magic_growth_cache[key]


static func magic_param(e: Dictionary, i: int) -> float:
	var lv := XMagicWeapon.effective_level(e)
	if lv < 0.0:
		return 0.0
	if XTianqiGear.fabao_applies(e):  # T163：天启篇期四法宝读表（半件同级装备），关着照原版每级成长
		return XTianqiGear.fabao_param(e, i)
	var grown := XThreeGrowth.sync_item(e) if e.has("kind") else XThreeGrowth.growth_of(e)  # 三法宝成长 magicWeaponCustomParam 包装：所属人物 60 级进化，每级成长翻倍
	if not grown.is_empty():
		return XMagicWeapon.scaled_growth(e, float(grown[i]), lv)
	var per := magic_per_level(e)
	return XMagicWeapon.scaled_growth(e, float(per[i]), lv)

## YEP_CoreEngine 角色上限：Actor MaxHP／MaxMP／Parameter 都是 99999999，由 G_StateParam 的 param 在这一层夹住（外层包装另算）；
## 饿狼 173 的 paramMax 包装（installNativeGarouRuntime）放到 999999999999。参照 battle_gaps_probe（cap.*）
const PARAM_MAX := 99999999.0
const GAROU_PARAM_MAX := 999999999999.0
## 测试用：流程测试拿装备把队伍属性堆到 1e13 以上好一回合打完守层者，原版上限会压回 99999999；只在测试里设（大于 0 时代替上限）
static var test_param_max := 0.0
func param_max(_i: int) -> float:
	if test_param_max > 0.0:
		return test_param_max
	return GAROU_PARAM_MAX if actor_id == XGarou.ACTOR else PARAM_MAX

## 178 哈基米的 param 包装（速度 ×1.88、抱剑喵铃 ×1.6），在 G_StateParam 之外
func param(i: int) -> float:
	if READ_MEMO and _read_depth > 0:
		var m := _read_memo()
		var key := ("pa1:" if _cat_bare else "pa0:") + str(i)
		if m.has(key):
			if READ_VERIFY:
				_read_verify(key, m[key], _param_now(i))
			return m[key]
		var gen := _read_gen
		var fresh := _param_now(i)
		if gen == _read_gen:  # 算的过程里有写入就不记
			m[key] = fresh
		return fresh
	read_begin()
	var v := _param_now(i)
	read_end()
	return v

func _param_now(i: int) -> float:
	var before_race := XTusu.param(self, i, XXuanBattle.param(self, i, XGuyu.param(self, i, XAlienBattle.param(self, i, XLiuying.param(self, i, XTianqiFamineAlien.actor_param(self, i, XTianqiPlagueAlien.actor_param(self, i, XTianqiRewards.actor_param(self, i, XTianqiHorsemen.actor_param(self, i, param_before_alien(i))))))))))
	return XXufeng.lijie_param(self, i, XHubris.formula_param(self, i, XTianqiGrowth.unrace(self, i, before_race, XRaceBattle.param(self, i, before_race))))  # T586 R2：剑九力竭最外层 ×50%； 天启篇饥荒线异化：终焉枯竭者降 MP 上限； 狂妄 evalDamageFormula 包装换掉目标的 param（最外层）：公式里物防按穿透打折；按原版安装先后由内到外：天启四骑士（疫病、病弱、识破、破产、碎甲，重制新加，最内层）→专属角色模块（米拉 2、宿傩 18）→小猫剑圣（20）→云裳（31）→流萤（新源 34，在云裳夹值之外）→异化逆骨（33）→谷雨储备（38）→璇共宿（41）→屠苏盾相补底（42）→种族祝福（53）；序号按冻结 v0.28 modules.json 从 1 数

## 异化包装之内的取值（逆骨的物攻改读物防取这一层，原版 old.call(this, 3)）
func param_before_alien(i: int) -> float:
	# 原版安装先后由内到外：专属角色模块（米拉、黄泉、甚尔、宿傩，modules.json 第 2～18 个）→小猫剑圣（installImportedBalanceRuntime，第 20 个）
	# →云裳（第 31 个，同样从 1 数：云裳自身倍率、战斗内层六衡／万法／御风，最后夹值）。审查第 17 期 P3：原来夹值写在小猫剑圣里面，次序反了
	# （XCat 只管 178、云裳倍率只管 174，结果一样；战斗内层对别的角色生效时才有差）。
	var v := XNanoha.param_mean(self, i, param_stack(i))
	return final_clamp(i, XYunshang.battle_param(self, i, XYunshang.param(self, i, v)) + XTianqiGrowth.param_flat(self, i) + XNanoha.param_flat(self, i))  # 天启篇无限成长平加（T256，稿 3.5）：层数给的实数，不吃以上各层百分比；种族祝福的放大在 _param_now 里由 unrace 退掉

## 异化包装之内、夹值和平加之前的取值
func param_stack(i: int) -> float:
	return XTianqiGear.param(self, i, XCat.param(self, i, XHubris.param(self, i, XHeartsteel.param(self, i, XActorModules.param(self, i, XPercentPills.param(self, i, super.param(i)))))))  # 天启篇坐骑敏捷％在最外（云裳夹值之前）；淬元丹（插件 Codex_PercentPills，在运行时包装之前装）紧贴插件层；心钢（第 15 个）、狂妄（第 17 个）夹在专属模块与小猫剑圣之间（宿傩第 18 个只管 172，次序差只在取整）

## O-177：战斗中升级按新上限回满 HP／MP（原版 krz 能力值缓存让它回到升级前的上限）。false＝照原版
static var FIX_BATTLE_LEVELUP_MAX := true

## 云裳 installNativeYunshangRuntime 的 Game_Actor.param 包装（modules.json 第 31 个，在米拉、黄泉、甚尔、宿傩、饿狼之后，异化、种族之前）：
## 对所有角色最后 round(max(HP?1:0, min(paramMax, v)))，专属倍率乘过上限的压回上限（八戒 toji2；参照 param_max_probe）。
## 设 false 回到没有这一层（专属模块乘完不夹）
static var FINAL_CLAMP := true
func final_clamp(i: int, v: float) -> float:
	return roundf(maxf(1.0 if i == 0 else 0.0, minf(param_max(i), v))) if FINAL_CLAMP else v

## 专属角色模块之内的原值（甚尔天与咒缚读原 MP／魔攻：原版 oldParam.call(this, 1／4)）
func param_native(i: int) -> float:
	return super.param(i)

## 永久写能力属于当前真实实例；影子克隆虽保留actor_id，也不能借它写真实账本。
func can_add_param() -> bool:
	if XState.current == null or XState.current.actors.get(actor_id) != self:
		return false
	var resources: XResourceContext = lifecycle_context.get("resources")
	return bool(lifecycle_context.get("execute", true)) and not bool(lifecycle_context.get("preview", false)) and (resources == null or not resources.preview)

## 永久 addParam 复用事件 317 的同一存档字段，每次调用按原版单独刷新。
func add_param(i: int, value: float) -> void:
	if can_add_param():
		XParamPlus.add(XState.current, actor_id, i, value)


## 天启篇：天道诅咒 995 的敏捷 ×0.8 改读数值表，战斗中加算进能力倍率（XTianqiNoDiffPassive，O-421）
func traits_pi(code: int, id: int) -> float:
	return XTianqiNoDiffPassive.traits_pi(self, code, id, super.traits_pi(code, id))


## Star_PetSystem 在 traitsSum 层相加，先于被动／套装倍率与命中保底。
func traits_sum(code: int, id: int) -> float:
	var v := super.traits_sum(code, id)
	if code == TRAIT_XPARAM and XState.current != null:
		v += XPets.war_xparam_plus(XState.current, id)
	return v


## 正式版运行时对角色命中率保底 0.9（命中 = xparam 0）。
func xparam(i: int) -> float:
	if READ_MEMO and _read_depth > 0:
		var m := _read_memo()
		var key := ("xp1:" if _cat_bare else "xp0:") + str(i)
		if m.has(key):
			if READ_VERIFY:
				_read_verify(key, m[key], _xparam_now(i))
			return m[key]
		var gen := _read_gen
		var fresh := _xparam_now(i)
		if gen == _read_gen:  # 算的过程里有写入就不记
			m[key] = fresh
		return fresh
	read_begin()
	var v := _xparam_now(i)
	read_end()
	return v

func _xparam_now(i: int) -> float:
	var v := super.xparam(i)
	if i == 0:
		v += XTianqiCombat.actor_base_hit_fix(self)  # T783（D344）：启封修复 91/103/142 裸基础命中至 95%（置于 0.9 保底之前）
	for m in passive_values(_tag("passiveXPBST", i)):
		v += _num(m) * 0.01
	v += XTianqiNoDiffPassive.xparam_add(self, i)  # 天启篇：天道诅咒的暴击率 +50% 改读数值表（O-421）
	# passiveXPBSTEX（968 暴击率、3886 TP 回复率）：<…EXn:上升量,条件,判定值>，条件满足才加（passive_probe xpbstex）
	for m in passive_values(_tag("passiveXPBSTEX", i)):
		var parts := str(m).split(",")
		if parts.size() >= 3 and _condition(parts[1].strip_edges(), float(parts[2])):
			v += _num(parts[0]) * 0.01
	v = (v + XTianqiSuitFixed.merge_value(self,"xparam",i,false, XEquipSuits.value(self,"xparam",i,false))/100) * XTianqiSuitFixed.merge_value(self,"xparam",i,true, XEquipSuits.value(self,"xparam",i,true))
	v = XActorModules.xparam(self, i, v)  # 专属角色模块的 Game_Actor.xparam 包装（米拉／渡鸦面板暴击）
	v = XTianqiAffixBattle.xparam(self, i, v)  # 天启篇词条：命中、闪避、暴击率、每回合回复（含光环）
	v += XTianqiOrbSets.xparam_add(self, i)  # T764（宝珠共鸣夜行）：行动后物闪／魔闪提高至下次行动前（西游档／关开关恒 0）
	return maxf(0.9, v) if i == 0 else v

func sparam(i: int) -> float:
	if READ_MEMO and _read_depth > 0:
		var m := _read_memo()
		var key := ("sp1:" if _cat_bare else "sp0:") + str(i)
		if m.has(key):
			if READ_VERIFY:
				_read_verify(key, m[key], _sparam_now(i))
			return m[key]
		var gen := _read_gen
		var fresh := _sparam_now(i)
		if gen == _read_gen:  # 算的过程里有写入就不记
			m[key] = fresh
		return fresh
	read_begin()
	var v := _sparam_now(i)
	read_end()
	return v

func _sparam_now(i: int) -> float:
	var v := traits_pi(TRAIT_SPARAM, i)
	for m in passive_values(_tag("passiveSPBST", i)):
		v += _num(m) * 0.01
	v += XTianqiGearCard.state_spbst(self, i, XState.current)  # T952：状态上的减伤（西游档恒 0）
	v = (v + XTianqiSuitFixed.merge_value(self,"sparam",i,false, XEquipSuits.value(self,"sparam",i,false))/100) * XTianqiSuitFixed.merge_value(self,"sparam",i,true, XEquipSuits.value(self,"sparam",i,true))
	if i == 6 or i == 7:
		return XWeakChallenge.sparam(self, i, XCat.sparam(self, i, additive_rate(TRAIT_SPARAM, i, v, [])))  # 弱者挑战 sparam 包装：10357 承伤 ×0.5
	if i == 0:
		v *= XTianqiAffixBattle.target_rate(self)  # 天启篇词条「引敌／避敌」
		v = XTianqiWeakB3A.aggro(self, v)  # 弱者专属词条 马宝国「接化发」（T905）：去掉自带的受击率加成
	if i == 2:
		v = XTianqiCombat.rec_value(self, v * XTianqiBreaker.heal_taken_mult(self))  # T773 C2（穿云弩受疗 +10%，西游档恒 1）；T963：受疗 ×0 真归零
	return v

func passive_element_values(e: int) -> Array:
	return passive_values("passiveELEM%02d" % e).map(func(m): return _num(m) / 100.0)


# ---- 伤害结算用的被动缓存（dsPassiveSkill refreshPassiveCache，单次汇总）----
## O-396 的开关与上次的输入、结果（模块追加之前的那份）。false＝每次重建（同原来）
static var PASSIVE_MEMO := true
var _pm_base := {}
var _pm_notes: Array = []
var _pm_meta := PackedInt64Array()
var _pm_fix := true
var _pm_book := []  # T1018：建表时「转换书优先」开没开、是不是启封

## T774（奈叶进阶开场卡，仅西游档生效）：不带任何被动备注或被动 meta 的状态（如领域 1792～1799、1769～1778 等）
## 对 _refresh_passive_now 基础表贡献恒为 0，在 PASSIVE_MEMO 中跳过以免每次加减状态整表重扫。false 回退。
static var PASSIVE_SKIP_EMPTY_STATE := true
static var _state_passive_cache := {}
static var _state_passive_table = null

static func _state_has_passive(st: Dictionary) -> bool:
	var table = XDB._tables.get("States")
	if not is_same(table, _state_passive_table):
		_state_passive_table = table
		_state_passive_cache = {}
	var sid := int(st.get("id", 0))
	var key := "%d|%d" % [sid, 1 if FIX_CRIT_PUSH else 0]
	var hit = _state_passive_cache.get(key)
	if hit != null:
		return bool(hit)
	var has := false
	var note := str(st.get("note", ""))
	if note != "":
		var sc := _note_scans(note)
		for i in sc.size():
			if not (sc[i] as Array).is_empty():
				has = true
				break
	if not has:
		var meta: Dictionary = st.get("meta", {})
		for k in meta:
			var ks := str(k)
			if ks.begins_with("SkillPass") or ks.begins_with("SkillCertainHit") or ks == "DamageElements" or ks == "passiveIRUP" or ks.begins_with("ConsumeReduce"):
				has = true
				break
	_state_passive_cache[key] = has
	return has

func refresh_passive() -> void:
	# 整批加减状态里先欠着（见 STATE_BATCH）：读的时候、跑状态效果之前、批结束时再建
	if STATE_BATCH and _batch_depth > 0:
		if READ_VERIFY:
			_refresh_passive_now()
			_passive_expect = _passive_cache.duplicate(true)
		if not _passive_pending:
			_passive_pending = true
			_passive_owed.append(self)
		return
	_passive_pending = false
	_refresh_passive_now()

## T1018 回退：false＝后读到的属性转换盖掉先读到的（原样）
static var BOOK_ELEMENT_FIRST := true

func _refresh_passive_now() -> void:
	var c := {"harmRe": {}, "penetrateFixed": {}, "penetratePercent": {}, "skillPass": {}, "skillTypeDvup": {},
		"SkETypeHarmRi": {}, "globalHarmRi": 0.0, "critHarmRi": 0.0, "itemRateUp": 0.0,
		"certainHit": {"global": false, "bySkill": {}}, "damageElement": 0,
		"consumeReduce": {"bySkill": {}, "byType": {"Zj": 0, "Mf": 0}, "all": 0},
		"recPushStates": [], "pushStates": [], "pushSelfStates": [],
		"critPush": {"bySkill": {}, "byType": {"Zj": 0.0, "Mf": 0.0}, "all": 0.0}}
	var st_list := states()
	if PASSIVE_SKIP_EMPTY_STATE and not XTianqi.active(XState.current) and not XTianqiLedger.bucketing():
		st_list = st_list.filter(func(st): return _state_has_passive(st))
	var objs := stat_equips() + skills() + st_list
	var by_book := false
	# O-396：装备、技能、状态的备注与标签和上次一模一样时，直接用上次算好的表（给副本）。
	# 备注逐段全文比对，标签表比哈希（标签是从备注解析出来的；就地改过的装备哈希会变）。
	var sig_notes := []
	var sig_meta := PackedInt64Array()
	if PASSIVE_MEMO:
		for o in objs:
			sig_notes.append(str(o.get("note", "")))
			sig_meta.append((o.get("meta", {}) as Dictionary).hash())
			# T532（小o 核 P1-3）：镶嵌、防具元素封顶开关只改 yep／upgrades，不改备注；
			# R2：账本逐孔行记装备实例／底板／栏位，同底板同镶嵌的两件换装也要失效
			sig_meta.append(hash([o.get("yep", {}), o.get("upgrades", []), o.get("instanceId", ""), o.get("base", o.get("id", 0)), o.get("etypeId", 0)]))
		sig_meta.append(XTianqiLedger.state_origin_sig(self).hash())  # T530 P2-6：状态施加者变了不能用旧分桶
		if not _pm_base.is_empty() and _pm_fix == FIX_CRIT_PUSH and _pm_book == [BOOK_ELEMENT_FIRST, XTianqiSkills.cards_on()] and _pm_meta == sig_meta and _pm_notes == sig_notes and _pm_base.has("bySource") == XTianqiLedger.bucketing():
			var memo: Dictionary = _pm_base.duplicate(true)
			if READ_VERIFY:
				PASSIVE_MEMO = false
				var keep := _passive_cache
				_refresh_passive_now()
				PASSIVE_MEMO = true
				var fresh := _passive_cache
				_passive_cache = keep
				var again := memo.duplicate(true)
				XActorModules.passive_cache(self, again)
				verify_memo("refresh_passive", self, again, fresh)
			XActorModules.passive_cache(self, memo)
			_passive_cache = memo
			_passive_states_sig = _passive_states_signature()
			return
	for o in objs:
		var note := str(o.get("note", ""))
		var meta: Dictionary = o.get("meta", {})
		var sc := _note_scans(note)
		for m in sc[0]:
			c.harmRe[int(m[0])] = c.harmRe.get(int(m[0]), 0.0) + float(m[1])
		# v0.62 parseDepassiveHarmRe：带正负号；同一对象内完全相同的标签只计一次
		var pen_seen := {}
		for m in sc[1]:
			var pen_key := "%d|%s" % [int(m[0]), m[1]]
			if pen_seen.has(pen_key):
				continue
			pen_seen[pen_key] = true
			var key := "penetratePercent" if m[1].contains("%") else "penetrateFixed"
			c[key][int(m[0])] = c[key].get(int(m[0]), 0.0) + _num(m[1])
		for k in meta:
			if str(k).begins_with("SkillPass"):
				var sid := int(str(k).substr(9))
				var row: Dictionary = c.skillPass.get(sid, {"rate": 0.0, "flat": 0.0})
				if str(meta[k]).contains("%"):
					row.rate += _num(meta[k]) / 100.0
				else:
					row.flat += _num(meta[k])
				c.skillPass[sid] = row
		for m in XTianqiTierDvup.split(sc[2], o):  # T939
			c.skillTypeDvup[m[0]] = c.skillTypeDvup.get(m[0], 0.0) + _num(m[1]) / 100.0
		for m in sc[3]:
			if m[1][0] in "+-" and not XTianqiSkills.cards_on():
				continue  # 原版只认没有正负号的（西游档 4691／4692 照旧不读），启封的减伤书要读（T943）
			c.SkETypeHarmRi[int(m[0])] = c.SkETypeHarmRi.get(int(m[0]), 0.0) + _num(m[1]) / 100.0
		for m in sc[4]:
			c.globalHarmRi += float(m[0]) / 100.0
		for m in sc[5]:
			c.critHarmRi += float(m[0]) / 100.0
		# 必中：<SkillCertainHitss> 全部技能，<SkillCertainHitN: 技能ID> 指定技能（命中率 1，且不会被反击/反射）
		if meta.has("SkillCertainHitss"):
			c.certainHit.global = true
		for k in meta:
			if str(k).begins_with("SkillCertainHit") and str(meta[k]).strip_edges().is_valid_int():
				c.certainHit.bySkill[int(str(meta[k]).strip_edges())] = true
			elif str(k) == "SkillCertainHit" and str(meta[k]).contains(",") and XTianqiSkills.cards_on():  # T941：只在启封，几个招写在一条里（重名标签 meta 只留最后一条）；原表没有逗号写法
				for one in str(meta[k]).split(","):
					if one.strip_edges().is_valid_int():
						c.certainHit.bySkill[int(one.strip_edges())] = true
		# dsPassiveSkill <DamageElements: N>：覆盖所有伤害技能的属性（摇光的圣光体：任何伤害都转神圣）；后读到的覆盖先读到的
		# T1018：启封里学了元素转换书的以书为准，圣光体、星鹫赤羽、阿莫斯之弓这类自带的转换盖不掉它
		if meta.has("DamageElements") and str(meta.DamageElements).strip_edges().is_valid_int():
			var from_book: bool = BOOK_ELEMENT_FIRST and o.has("stypeId") and XTianqiElements.CONVERSION_SKILLS.has(int(o.get("id", 0))) and XTianqiSkills.cards_on()
			if from_book or not by_book:
				c.damageElement = int(str(meta.DamageElements).strip_edges())
			by_book = by_book or from_book
		if meta.has("passiveIRUP"):
			c.itemRateUp += _num(meta.passiveIRUP)
		# 伤害／治疗时挂状态（dsPassiveSkill 7～9 节）：状态号 parseInt、% 可省、概率只认整数（<PushsubState0742: 0.2%> 认不出）
		for pi in PASSIVE_PUSH_PAIRS.size():
			var pair: Array = PASSIVE_PUSH_PAIRS[pi]
			for m in sc[6 + pi]:
				c[pair[1]].append({"stateId": int(m[0]), "probability": float(m[1])})
		# 暴击率增加 <SkillCriPushZj／Mf／All／技能号: n%>（itemCri 里加到攻击方暴击率上，见 XBattleLogic.item_cri）
		for m in sc[9 if FIX_CRIT_PUSH else 10]:
			if m[0] in ["Zj", "Mf"]:
				c.critPush.byType[m[0]] += float(m[1])
			elif m[0] == "All":
				c.critPush.all += float(m[1])
			elif m[0].is_valid_int():
				c.critPush.bySkill[int(m[0])] = c.critPush.bySkill.get(int(m[0]), 0.0) + float(m[1])
		# dsPassiveSkill读取meta（重复同名标签取最后一条），parseInt按首个有符号整数解析。
		for key in meta:
			var tag := str(key)
			if not tag.begins_with("ConsumeReduce"):
				continue
			var number := RegEx.create_from_string("^\\s*([+-]?\\d+)").search(str(meta[key]))
			if number == null:
				push_error("ConsumeReduce标签不是整数：" + tag + ":" + str(meta[key]))
				continue
			var value := int(number.get_string(1))
			var suffix := tag.substr(13)
			if suffix == "All":
				c.consumeReduce.all += value
			elif suffix in ["Zj", "Mf"]:
				c.consumeReduce.byType[suffix] += value
			elif suffix.is_valid_int():
				var id := int(suffix)
				c.consumeReduce.bySkill[id] = c.consumeReduce.bySkill.get(id, 0) + value
	if XTianqiLedger.bucketing():  # 伤害加成总账：求和处并排存一份按来源分桶的数（原合计字段不动；西游档不建）
		c["bySource"] = XTianqiLedger.passive_buckets(self, objs)
	if PASSIVE_MEMO:
		_pm_base = c.duplicate(true)
		_pm_notes = sig_notes
		_pm_meta = sig_meta
		_pm_fix = FIX_CRIT_PUSH
		_pm_book = [BOOK_ELEMENT_FIRST, XTianqiSkills.cards_on()]
	XActorModules.passive_cache(self, c)  # 专属角色模块的 initPassiveCache 包装（渡鸦魂海刻度的暴伤／终伤池）
	_passive_cache = c
	_passive_states_sig = _passive_states_signature()

## O-231·暴击率增加（rules-gaps1）：原版 refreshPassiveCache 用 /<SkillCriPush(\w+):\s*(\d+)>/ 读，数据里 80 条全写成「n%」，
## 数字后面跟着 % 一条都对不上，critPush 恒 0（passive_probe cripush 实测；按 meta 读、认技能号的那版被注释掉了）。
## 默认修好：% 可写可不写、带正负号，技能号后缀也认（注释掉那版的意思）；FIX_CRIT_PUSH = false 回到原版（恒 0）。
static var FIX_CRIT_PUSH := true
const CRIT_PUSH_ORIGINAL := "<SkillCriPush(\\w+):\\s*(\\d+)>"
const CRIT_PUSH_FIXED := "<SkillCriPush(\\w+):\\s*([+-]?\\d+)\\s*%?\\s*>"

## dsPassiveSkill itemCri 的 critPush：指定技能＋按技能类型（1 战技 Zj、2 魔法 Mf）＋全局，百分数折成小数
func crit_push(skill: Dictionary) -> float:
	var c: Dictionary = passive_cache().get("critPush", {})
	if c.is_empty():
		return 0.0
	var n := float(c.bySkill.get(int(skill.get("id", 0)), 0.0))
	match int(skill.get("stypeId", 0)):
		1: n += float(c.byType.Zj)
		2: n += float(c.byType.Mf)
	return (n + float(c.all)) / 100.0

## v0.62 dsPassiveSkill 被动缓存生命周期（v0.51 起）：addState／removeState／eraseState／clearStates 置脏，下一次 refresh 前
## 按签名（状态、技能、装备）重建；角色只在开战构建阶段（Scene_Battle.start 里 okadd 置真之前）不重建，随后统一 refresh。
## 技能、装备变化这边各处本来就直接 refresh_passive；这里补状态：读缓存时比状态列表，变了就重建（同敌人，rules-newsrc3）。
var _passive_states_sig := ""
## 测试用：false＝不按状态重建，模拟原版开战构建阶段（okadd 假）。state_effects 探针只 BattleManager.setup、不跑
## Scene_Battle.start，角色 okadd 一直假，战斗中挂的状态不进缓存；正式游戏开战后 okadd 为真，照常重建
static var passive_state_rebuild := true

func _passive_states_signature() -> String:
	var sig := ",".join(state_ids.map(func(x): return str(x)))
	if not state_origins.is_empty():
		var o := XTianqiLedger.state_origin_sig(self)  # T530 P2-6：状态施加者（本人／别人）分桶，换了施加者要重建
		if o != "":
			sig += "|" + o
	return sig

func passive_cache() -> Dictionary:
	if _passive_pending:
		_passive_flush()
	if passive_state_rebuild and _passive_states_sig != _passive_states_signature():
		refresh_passive()
	return _passive_cache

## O-393：备注扫描记住结果。被动缓存 refresh_passive 对每件装备、每个技能、每个状态的备注各跑十来条正则，
## 每次还现编译正则；穿满装备的角色一次约 6 毫秒，而每加减一个状态就 refresh 一次（开战状态一场一百多个），
## 开战、收场各卡一两秒。同一段备注、同一条正则的结果不会变：按（正则，备注）记下，给出去的是副本。
## false＝每次现编译现扫（同原来）。每条正则最多记 SCAN_MEMO_MAX 段备注，满了清空重记。
static var SCAN_MEMO := true
const SCAN_MEMO_MAX := 8192
static var _scan_memo := {}

## refresh_passive 对一段备注要跑的十一条正则（次序固定，refresh_passive 按下标取）
const PASSIVE_PUSH_PAIRS := [["RecPushState", "recPushStates"], ["PushState", "pushStates"], ["PushsubState", "pushSelfStates"]]
const PASSIVE_SCAN_PATTERNS := [
	"<passiveHarmRe(\\d+):\\s*([\\d.]+)>",
	"<DepassiveHarmRe(\\d+):\\s*([+-]?[\\d.]+%?)>",
	"<SkillTypesDvup([A-Za-z]+):\\s*([\\d.]+%?)>",
	"<SkETypeHarmRi(\\d+):\\s*([+-]?[\\d.]+%?)>",
	"(?i)<passiveHarmRi:([-]?\\d+(?:\\.\\d+)?)(%?)>",
	"(?i)<passiveCrHarmRi:([-]?\\d+(?:\\.\\d+)?)(%?)>",
	"<RecPushState(\\d+):\\s*(\\d+)%?>",
	"<PushState(\\d+):\\s*(\\d+)%?>",
	"<PushsubState(\\d+):\\s*(\\d+)%?>",
	CRIT_PUSH_FIXED,
	CRIT_PUSH_ORIGINAL,
]
static var _note_scan_memo := {}

## 一段备注的十一条扫描结果（只读，别改）；SCAN_MEMO 开着时按备注记一份，一件装备／一个技能只查一次表
static func _note_scans(note: String) -> Array:
	if SCAN_MEMO:
		var hit = _note_scan_memo.get(note)
		if hit != null:
			return hit
	var out := []
	for p in PASSIVE_SCAN_PATTERNS:
		out.append(_scan_now(note, p))
	if SCAN_MEMO:
		if _note_scan_memo.size() >= SCAN_MEMO_MAX:
			_note_scan_memo.clear()
		_note_scan_memo[note] = out
	return out

static func _scan(text: String, pattern: String) -> Array:
	if not SCAN_MEMO:
		return _scan_now(text, pattern)
	var by_text = _scan_memo.get(pattern)
	if by_text == null:
		by_text = {}
		_scan_memo[pattern] = by_text
	var hit = by_text.get(text)
	if hit == null:
		if by_text.size() >= SCAN_MEMO_MAX:
			by_text.clear()
		hit = _scan_now(text, pattern)
		by_text[text] = hit
	return (hit as Array).duplicate(true) if not (hit as Array).is_empty() else []

static func _scan_now(text: String, pattern: String) -> Array:
	var out := []
	for m in RegEx.create_from_string(pattern).search_all(text):
		var g := []
		for i in range(1, m.get_group_count() + 1):
			g.append(m.get_string(i))
		out.append(g)
	return out


## 战斗开始的加状态标签（dsPassiveSkill Scene_Battle.start）：装备与技能上「前缀＋状态 ID: 概率%」。
## 返回 [[前缀, 状态 ID, 概率], ...]，按前缀分组的顺序（与原版逐个前缀遍历一致）。
const START_STATE_TAGS := ["StartPushState", "StartRomActPushState", "StartRomEmePushState", "StartRomPushState", "StartAEPushState", "StartWTPushState"]

func battle_start_state_tags() -> Array:
	var out := []
	var objs := XTianqiGear.stat_list(equip_list()) + skills()  # 天启篇：普通坐骑原来的开战状态不算
	for prefix in START_STATE_TAGS:
		for o in objs:
			if o.has("stypeId") and XTianqiLedger.skips_passive(int(o.get("id", 0))):
				continue  # 伤害加成总账期二：万灵增元丹类被动（5974～5977）天启篇不生效
			if XTianqiLedger.nine_off_suit_skill(self, o):
				continue  # T082（T137 核 P2）：原版套装给的技能开战挂的状态（套装 164／186 的 3609、3863 → 524「攻击次数 +1」）同九线停用
			for k in o.get("meta", {}):
				var key := str(k)
				if key.begins_with(prefix) and key.substr(prefix.length()).is_valid_int():
					var sid := int(key.substr(prefix.length()))
					if XTianqiSkills.start_off(self, sid):
						continue  # T848 R1：小明混搭时开场光环只认主派
					out.append([prefix, sid, _num(o.meta[k])])
	return out
