class_name XStarWarehouse
extends RefCounted
## 星级仓库（Star_Warehouse 的通用仓库）：Map041 黄金大厅 EV1「存放／取出」＝SceneManager.push(Scene_StarSaveWarehouse／Scene_StarWarehouse)。
## 跨存档：原版放在 ConfigManager.GetEq／GetPet（save/config.rpgsave）；这里是 <存档目录>/star_warehouse.json，不读 MV 文件。
##   格式 {version, mode, gear: [装备实例…], pets: [宠物…]}：装备实例就是 XState.gear 里的字典，宠物是 XPets 的字典，都存整份。
## 只收背包里的装备（不列身上穿着的）和宠物；没有容量上限。参照 mv_oracle/star_warehouse_probe.cjs（tests/xiyou_star_warehouse）。
## - 存入装备：<PushDct> 不收（「不可存放」）；锁定、异化装备照原版能存。取出：去掉原实例编号，按本档重编号
##   （原版取出时 id = $dataWeapons.length 重分配；两档各有 xg:1 时不重编号会撞号，gear_query 按编号去重会漏件）。
## - 存入宠物：出战宠物不收（原版点了没反应，只有确定音）；其余走 XPets.release 的序号修正。取出追加在末尾。
## - 原版缺陷的处理（优化登记，见各开关）：O-124 立即写盘、O-126 跨档异化装备清配置换 uid、O-127 挡下供体与待选重抽。
## 复制问题照原版不防（存放后不存档读旧档，旧档里那件还在；用户默认甲）。

const PUSH_DCT := "PushDct"
const WELCOME_GIFT_BLOCKED := "见面礼装备不可存入星级仓库"
const STOCKING_LEDGER_BLOCKED := "红袜子账本异常，暂时不可存放"

## O-124（优化登记）：原版仓库画面不写配置，要等下一次配置写盘（关设置页等）东西才落盘，期间退出就丢。
## true＝每次存取立即写盘；false＝照原版，只改内存，等 XConfig 下一次写盘时一起写（flush_pending）
static var o_save_now := true
## O-126：异化装备的配置（actorId／partnerId／skillId／donorId）指向本档的角色和装备实例，搬到别的档就错位（原版同样带走）。
## true＝存入时清掉配置、取出时按本档账本换 uid，到工坊重配；false＝照原版原样带走
static var o_alien_reset := true
## O-127：原版存放直接 delete，不经 loseItem，吞器占用的供体、待选重抽中的异化装备也能存走（吞器开战即卸下、待选永远落空）。
## true＝这两种挡下（「不可存放」）；false＝照原版放行
static var o_block_bound := true

## O-222·仓库取出事务（Codex 审查报告第 1 项）：原来取出时先从仓库删掉并写盘，角色档要等玩家存档才有这件，
## 中途退出就两边都没有、永久丢了。true＝取出先记成「取出中」（带 whToken 记在仓库文件的 pending 里），
## 玩家存档（手动／自动，XSave.save／save_auto）成功才算取走；没存就退出、读别的档、开新局，下次打开仓库或读档时退回仓库。
## 存档写好后仓库没来得及记（进程被杀），按存档文件里有没有这个 whToken 补记取走。false＝照旧，取出即从仓库删掉。
static var o_withdraw_txn := true

## 测试改路径；空则跟 XSave.dir()
static var path_override := ""
static var _loaded_path := "<unloaded>"
static var _gear: Array = []
static var _pets: Array = []
static var _dirty := false
## 取出中的记录：[{token, kind: "gear"|"pet", index: 原位置, rec: 取出前的整份}]；随仓库文件写盘
static var _pending: Array = []
## token → WeakRef(取出时的 XState)：本进程里还是那一局就不退回
static var _owners := {}
## 最近一次存取失败的原因（写盘失败时画面提示用）；成功为空
static var last_error := ""
const WRITE_FAILED := "仓库写盘失败，这次没有存取"
## 仓库文件校验失败（XSaveSeal，D28）：不读、不覆盖，存取都不做
static var seal_failed := false
const SEAL_FAILED := "仓库文件" + XSaveSeal.FAIL_TEXT + "，暂时不能存取。" + XSaveSeal.FAIL_HINT


static func path() -> String:
	return XSaveSeal.resolve(path_override if path_override != "" else XSave.dir().path_join("star_warehouse.json"))  # 封存时 .ksv


static func ensure_loaded() -> void:
	var p := path()
	if p == _loaded_path:
		return
	_loaded_path = p
	_gear = []
	_pets = []
	_pending = []
	_dirty = false
	seal_failed = false
	if not FileAccess.file_exists(p):
		return
	var r := XSaveSeal.read(p)
	if str(r.status) == "failed":
		seal_failed = true
		push_warning("XStarWarehouse: " + SEAL_FAILED + " " + p)
		return
	var json := JSON.new()  # 不用 parse_string：损坏时不往日志打错误
	var d = json.data if json.parse(str(r.text)) == OK else null
	if not d is Dictionary:
		return  # 损坏的文件按空处理；下次存取时整份重写
	for e in (d.get("gear") if d.get("gear") is Array else []):
		if e is Dictionary and e.has("kind") and e.has("base"):
			_gear.append(e)
	for e in (d.get("pets") if d.get("pets") is Array else []):
		if e is Dictionary and e.has("enemy"):
			_pets.append(e)
	for e in (d.get("pending") if d.get("pending") is Array else []):
		if e is Dictionary and str(e.get("token", "")) != "" and e.get("rec") is Dictionary and str(e.get("kind")) in ["gear", "pet"]:
			_pending.append(e)
	resolve_pending()


## 取出列表（原版 ConfigManager.GetEq／GetPet，按存入先后）
static func gear() -> Array:
	ensure_loaded()
	return _gear


## T838：启封档里，仓库中的止戈、斩风、钝锋说明按当前开关就地重写（西游档不动），下次写盘随仓库落盘
static func _refresh_text(s: XState, list: Array) -> void:
	if s == null or not XTianqi.active(s):
		return
	for e in list:
		XTianqiQiyinEquip.refresh_item(e)
		XTianqiBreaker.refresh_item(e)


## 取出画面列的装备：异化隐藏生效时不列残响（O-283；仓库跨存档，读档迁移管不到，原版没管，重制补）。
## T784 R1 P2-1：当前是西游档时，列表里的装备按底子与全部词条最高档就地升品质（只升不降，同读档迁移；天启篇档不动），下次写盘随仓库落盘
static func withdrawable_gear() -> Array:
	var list := XAlienHide.filter_gear(gear().duplicate())
	list = list.filter(func(e): return not _retired_gear(XState.current, e) and not _xmas_blocked(XState.current, e) and not XTianqiAffixRoll.star_robe_blocked(XState.current, e) and not XTianqiBreaker.star_refined_blocked(XState.current, e))  # T771／T809／T827／T881：启封停产专武、西游圣诞装备、跨模式天衣、西游档的精铸旧兵不列出，原物留仓库
	_refresh_text(XState.current, list)
	for e in list:
		XGear.upgrade_for_state(XState.current, e)
		XXmasGear.sync_gear_for_state(XState.current, e, false)  # T844 R1（P2-3）：列表预览只同步展示面板，不写当前档级备份；确认取出分配新号后再记备份
	return list


## T771 R1 P2-1：这件是不是启封档停产的专武（星级仓库跨档共用，西游档存入的专武启封档不能取出）
static func _retired_gear(s: XState, rec: Dictionary) -> bool:
	return XTianqiWeaponRework.blocks_gear(s, str(rec.get("kind", "")), int(rec.get("base", 0)))


## T809：圣诞活动装备只在西游档存取（启封档、空档不列、不取、不存，天启篇零影响）
static func _xmas_blocked(s: XState, rec: Dictionary) -> bool:
	return XXmasGear.blocks_gain(s, str(rec.get("kind", "")), int(rec.get("base", 0)))


static func pets() -> Array:
	ensure_loaded()
	return _pets


## 取出列表的宠物名：原版仓库里的宠物不在 $gameParty.Pets，Game_Enemy.name 不去稀有度标签（Star_PetSystem 1172）。
## 原版捕获来的还带 Capture 标记、名字后加「宝宝」，重制宠物不记这个标记，不加（交付单已知差异）
static func stored_pet_name(pet: Dictionary) -> String:
	return (XEnemy.elite_title() if bool(pet.get("elite", false)) else "") + str(XDB.rec("Enemies", int(pet.get("enemy", 0))).get("name", "")) + str(pet.get("letter", ""))


## 存放列表（原版 $gameParty.armors().concat(weapons())：防具在前，各按本体、编号）；启封不列净印、遗物（T988），法宝浸染开时不列本命
static func carried_gear() -> Array:
	var list := (XItemScene.bag_gear("armor") + XItemScene.bag_gear("weapon")).filter(func(e): return not XGearSpend.is_reward(XState.current, e))
	if XState.current != null and XTianqiJinran.on(XState.current):
		return list.filter(func(e): return not XTianqiJinran.is_benming(XState.current, e))
	return list


static func _carried_gear_for(s: XState) -> Array:
	if s == null:
		return []
	var list: Array = (s.gear.filter(func(e): return str(e.get("kind", "")) == "armor") \
		+ s.gear.filter(func(e): return str(e.get("kind", "")) == "weapon")).filter(func(e): return not XGearSpend.is_reward(s, e))
	if XTianqiJinran.on(s):
		return list.filter(func(e): return not XTianqiJinran.is_benming(s, e))
	return list


static func push_dct(rec: Dictionary) -> bool:
	if XXmasGear.ENABLED and XXmas.is_xmas_gear(rec):
		return false  # T809：圣诞活动装备放开存星级仓库（兼容旧档实例上残留的 PushDct；见面礼由 deposit_block_reason 另拦）
	return rec.get("meta", {}).has(PUSH_DCT) if rec.get("meta") is Dictionary else str(rec.get("note", "")).contains("<" + PUSH_DCT + ">")


## 装备能否存入星级仓库的共用判定：空串＝可存，非空＝不可存提示文字（单存、可存列表、界面与批量存取共用）
static func deposit_block_reason(s: XState, rec: Dictionary) -> String:
	if s == null or not (rec is Dictionary) or rec.is_empty():
		return "不可存放"
	if XXmasGear.is_welcome_gift(rec):
		return WELCOME_GIFT_BLOCKED
	if _xmas_blocked(s, rec):
		return "不可存放"
	if push_dct(rec) or XGearSpend.is_reward(s, rec) or XTianqiJinran.is_benming(s, rec) or (o_block_bound and (XAlienation.reserved(s, rec) or XAlienation.is_pending(s, rec))):
		return "不可存放"
	return ""


## 当前背包里真正可存入星级仓库的装备列表（走 deposit_block_reason 共用判定，供界面筛选与批量存取复用）
static func depositable_gear(s: XState = null) -> Array:
	var st := s if s != null else XState.current
	if st == null:
		return []
	var list: Array = carried_gear() if is_same(st, XState.current) else _carried_gear_for(st)
	return list.filter(func(e): return deposit_block_reason(st, e) == "")


## 存入一件；返回 "" 成功，否则返回提示文字（「不可存放」等），东西不动
static func deposit_gear(s: XState, rec: Dictionary) -> String:
	last_error = ""
	var i := s.gear.find_custom(func(e): return is_same(e, rec))
	if i < 0:
		return "不可存放"
	var block := deposit_block_reason(s, rec)
	if block != "":
		return block
	ensure_loaded()
	# Codex 审查第 4 项：先写盘、写好了才从背包拿掉；写盘失败什么都不动（异化配置也还原），把原因交给画面
	var config = XAlienation.mark(rec).get("config") if not XAlienation.mark(rec).is_empty() else null
	if o_alien_reset and not XAlienation.mark(rec).is_empty():
		XAlienation.mark(rec).config = {}
	var token := str(rec.get("whToken", ""))
	var undo := _take_pending(token)   # 取出还没存档又存回来：取消那笔取出
	rec.erase("whToken")
	var pre_sync = rec.duplicate(true) if (XXufeng.is_tracked_gear(rec) or XXiyouNerf.is_tracked_gear(rec) or XQilinxing.is_tracked_gear(rec) or XRimuru.is_tracked_gear(rec) or XXmasGear.is_xmas(rec)) else null
	XXufeng.sync_gear_for_state(s, rec)  # 西游档徐凤年重做（T440）：存入星级仓库前按当前开关与存档模式同步 76/129/143
	XXiyouNerf.sync_gear_for_state(s, rec)  # 西游档离群削弱（T465）：存入星级仓库前同步 Weapon 87
	XQilinxing.sync_gear_for_state(s, rec)  # 西游档 142 天海麒麟星（T702）：存入星级仓库前同步专武 73/74/75 与战甲 133/134/135/7989
	XRimuru.sync_gear_for_state(s, rec)  # 西游档利姆露重做（T708）：存入星级仓库前同步 Weapon 93 / Armor 127（已纳入 pre_sync 失败回滚快照）
	XXmasGear.sync_gear_for_state(s, rec)  # T844（D477）：西游档圣诞装备存入前同步面板（已纳入 pre_sync 失败回滚快照）
	var jinran_wh := XTianqiJinran.before_star_deposit(s, rec, undo)  # 天启篇法宝浸染（T598／T640）：关开关存本档本命时签发一次性存仓凭条，取消未存档取出时从事务快照恢复原凭条（西游档／干净档空操作）
	var crown_wh := XDemonCrown.before_star_deposit(s, rec, undo)  # T745（D326 方案 B，仅西游档）：存入星级仓库前记来源档 profile；取消未存档的跨档取出时按快照放回原 UID、层数与来源（R1 P2-1）
	var robe_star_state := XTianqiAffixRoll.on_star_deposit(s, rec)  # T827（D460）& R1（P2-3）：天启档打模式标记、西游档清理互穿残留天启词条（普通西游天衣零改动），写盘失败完整回滚
	var xmas_wh := XXmasClock.before_star_deposit(s, rec, undo)  # T809 防复制（仅西游档红袜子）：离档前在账本记下已离档，写盘失败回滚
	if not bool(xmas_wh.get("ok", true)):
		XTianqiAffixRoll.rollback_star_deposit(rec, robe_star_state)
		XDemonCrown.rollback_star_deposit(rec, crown_wh)
		XTianqiJinran.rollback_star_deposit(rec, jinran_wh)
		if pre_sync != null:
			rec.clear()
			rec.merge(pre_sync, true)
		_restore_pending(undo, rec, token)
		if config != null:
			XAlienation.mark(rec).config = config
		last_error = str(xmas_wh.get("error", STOCKING_LEDGER_BLOCKED))
		return last_error
	_gear.append(rec)
	if not _changed():
		_gear.pop_back()
		XXmasClock.rollback_star_deposit(s, xmas_wh)
		XTianqiAffixRoll.rollback_star_deposit(rec, robe_star_state)
		XDemonCrown.rollback_star_deposit(rec, crown_wh)
		XTianqiJinran.rollback_star_deposit(rec, jinran_wh)
		if pre_sync != null:
			rec.clear()
			rec.merge(pre_sync, true)
		_restore_pending(undo, rec, token)
		if config != null:
			XAlienation.mark(rec).config = config
		last_error = SEAL_FAILED if seal_failed else WRITE_FAILED
		return last_error
	s.lose_gear(rec, false)  # 原版直接改 $gameParty._armors，不经 gainItem，不记云裳账本
	XTianqiJinran.commit_star_deposit(s, jinran_wh)
	return ""


## 取出一件：按本档重编号（O-126 开时异化装备另换 uid），放回背包。写盘失败返回 false、仓库与背包都不动（last_error 说明）
static func withdraw_gear(s: XState, rec: Dictionary) -> bool:
	last_error = ""
	ensure_loaded()
	var i := _gear.find_custom(func(e): return is_same(e, rec))
	if i < 0 or XAlienHide.blocks_gear(rec) or _retired_gear(s, rec) or _xmas_blocked(s, rec) or XTianqiAffixRoll.star_robe_blocked(s, rec) or XTianqiBreaker.star_refined_blocked(s, rec):
		return false  # T771／T809／T827／T881：停产专武、西游圣诞装备、跨模式天衣、西游档的精铸旧兵不能取，原物仍在仓库
	var crown_block := XDemonCrown.star_withdraw_blocked(s, rec)  # T745 R1（P1-3）：头顶账本读不了时分不清本档跨档，原件先留在仓库
	if crown_block != "":
		last_error = crown_block
		return false
	var token := _begin_withdraw("gear", i, rec)
	_gear.remove_at(i)
	if not _changed():
		_gear.insert(i, rec)
		_take_pending(token)
		last_error = SEAL_FAILED if seal_failed else WRITE_FAILED
		return false
	XTianqiRandom.before_renumber(s, rec)  # 天启篇装备随机身份：没号的老件趁旧 instanceId 还在补号，与取出顺序无关
	rec.erase("instanceId")
	s.register_gear(rec)
	XXmasGear.sync_gear_for_state(s, rec)  # T844（D477）：西游档圣诞装备从星级仓库取出时同步面板
	XTianqiAffixRoll.on_star_withdraw(s, rec)  # T827（D460）：天启档取出旧天启天衣时若还没走新规则重出，按 _yunUid 确定性补全
	XYunshangOrders.ensure_unique_uid(s, rec)  # T829：若本档已有同 _yunUid 的天衣，刚取出的这件自动分派独立新 _yunUid，防后续卖一件少两件
	XTianqiJinran.after_star_withdraw(s, rec)  # 天启篇法宝浸染（T598）：核验一次性存仓凭条，仅本档亲手存入的原件记新实例号，外档件只清凭条不认领
	XDemonCrown.after_star_withdraw(s, rec)  # T745（D326 方案 B，仅西游档）：本档取回保留原 UID 与层数，跨档取出层数归 0 并清旧 UID（后续重签本档 UID）
	if XAlienHide.active():
		XAlienHide.restore(rec)  # 异化隐藏生效：取出的异化装备还原成普通装备（同读档迁移）
	XXufeng.sync_gear_for_state(s, rec)  # 西游档徐凤年重做（T440）：从星级仓库取出时按本档模式与 REWORK 开关同步 76/129/143，取出即穿正确数值
	XXiyouNerf.sync_gear_for_state(s, rec)  # 西游档离群削弱（T465）：从星级仓库取出时同步 Weapon 87
	XQilinxing.sync_gear_for_state(s, rec)  # 西游档 142 天海麒麟星（T702）：从星级仓库取出时同步专武 73/74/75 与战甲 133/134/135/7989
	XRimuru.sync_gear_for_state(s, rec)  # 西游档利姆露重做（T708）：从星级仓库取出时按本档模式同步 Weapon 93 / Armor 127
	XMagicWeapon.migrate_item(rec, s)  # T476：西游档从跨存档仓库取出老 >99 级法宝时同样按 888→99 折算等级
	XGear.upgrade_for_state(s, rec)  # T784 R1 P2-1：西游档从跨存档仓库取出时品质按底子与全部词条最高档（只升不降；天启篇档不动）
	if o_alien_reset and not XAlienation.mark(rec).is_empty():
		var led := XAlienation.ledger(s)
		led.sequence = int(led.sequence) + 1
		XAlienation.mark(rec).uid = "alien-%d" % int(led.sequence)
	_own(token, s, rec)
	s.gear.append(rec)
	return true


## 存入一只宠物（序号）；出战宠物返回 false、不动
static func deposit_pet(s: XState, index: int) -> bool:
	last_error = ""
	var list := XPets.list(s)
	if index < 0 or index >= list.size() or index == XPets.war_index(s):
		return false
	var pet: Dictionary = list[index]
	ensure_loaded()
	var token := str(pet.get("whToken", ""))
	var undo := _take_pending(token)
	pet.erase("whToken")
	_pets.append(pet)
	if not _changed():
		_pets.pop_back()
		_restore_pending(undo, pet, token)
		last_error = SEAL_FAILED if seal_failed else WRITE_FAILED
		return false
	XPets.release(s, index)
	return true


static func withdraw_pet(s: XState, pet: Dictionary) -> bool:
	last_error = ""
	ensure_loaded()
	var i := _pets.find_custom(func(e): return is_same(e, pet))
	if i < 0:
		return false
	var token := _begin_withdraw("pet", i, pet)
	_pets.remove_at(i)
	if not _changed():
		_pets.insert(i, pet)
		_take_pending(token)
		last_error = SEAL_FAILED if seal_failed else WRITE_FAILED
		return false
	_own(token, s, pet)
	XPets.list(s).append(pet)
	return true


## 写盘成功（或 o_save_now 关时记脏、等 XConfig 写盘）返回 true；写盘失败返回 false，脏标记不清
static func _changed() -> bool:
	if seal_failed:
		return false
	if o_save_now:
		return _save()
	_dirty = true
	return true


# ---- 取出事务（o_withdraw_txn）----
static func _begin_withdraw(kind: String, index: int, rec: Dictionary) -> String:
	if not o_withdraw_txn:
		return ""
	var token := "wh-%d-%d" % [Time.get_unix_time_from_system(), randi()]
	_pending.append({"token": token, "kind": kind, "index": index, "rec": rec.duplicate(true)})
	return token


static func _own(token: String, s: XState, rec: Dictionary) -> void:
	if token == "":
		return
	rec["whToken"] = token
	_owners[token] = weakref(s)


static func _take_pending(token: String) -> Dictionary:
	if token == "":
		return {}
	var i := _pending.find_custom(func(e): return str(e.token) == token)
	if i < 0:
		return {}
	var e: Dictionary = _pending[i]
	_pending.remove_at(i)
	return e


static func _restore_pending(entry: Dictionary, rec: Dictionary, token: String) -> void:
	if entry.is_empty():
		return
	_pending.append(entry)
	rec["whToken"] = token


static func _owned_by(token: String, s) -> bool:
	var w = _owners.get(token)
	return s != null and w is WeakRef and is_same(w.get_ref(), s)


## 存档写好之后（XSave.save／save_auto）：这一局取出的都算取走（还在身上的、已经卖掉用掉的都是），记进仓库文件；
## 写盘失败就留着，下次按存档文件里的 whToken 补记
static func after_save(s: XState) -> void:
	ensure_loaded()
	if _pending.is_empty():
		return
	var before := _pending.size()
	_pending = _pending.filter(func(e): return not _owned_by(str(e.token), s))
	if _pending.size() != before:
		_strip_tokens(s)
		_changed()


## 读档之后（XSave._load_data）：存档里带着的 whToken 都算取走（存档写好、仓库没来得及记的那种），去掉标记；
## 其余不属于当前这一局的取出按存档文件补记或退回仓库
static func after_load(s: XState, text: String) -> void:
	ensure_loaded()
	var before := _pending.size()
	_pending = _pending.filter(func(e): return not text.contains(str(e.token)))
	_strip_tokens(s)
	var changed := _pending.size() != before
	if resolve_pending(false) or changed:
		_changed()
	_refresh_text(s, _gear)


## 取出中、又不属于当前这一局的：哪个存档文件里有这个 whToken 就算取走，都没有就退回仓库原位。返回有没有变化（write 真时顺手写盘）
static func resolve_pending(write := true) -> bool:
	var loose := _pending.filter(func(e): return not _owned_by(str(e.token), XState.current))
	if loose.is_empty():
		return false
	var texts := []
	for slot in range(1, XSave.SLOTS + 1):
		if XSave.exists(slot):
			texts.append(XSaveSeal.read_text(XSave.path(slot)))
	if XSave.exists_auto():
		texts.append(XSaveSeal.read_text(XSave.auto_path()))
	for e in loose:
		_pending.erase(e)
		var token := str(e.token)
		if texts.any(func(t): return t.contains(token)):
			continue   # 存档里有：取走
		var into: Array = _gear if e.kind == "gear" else _pets
		into.insert(clampi(int(e.get("index", into.size())), 0, into.size()), e.rec)
	if write:
		_changed()
	return true


static func _strip_tokens(s: XState) -> void:
	var all: Array = s.gear.duplicate()
	for a in s.actors.values():
		all.append_array(a.raw_equip_list())
	all.append_array(XPets.list(s))
	for e in all:
		if e is Dictionary and e.has("whToken") and not _pending.any(func(p): return str(p.token) == str(e.whToken)):
			e.erase("whToken")


## XConfig 写盘时一起写（o_save_now 关时照原版的落盘时机）；写盘失败返回 false、脏标记留着
static func flush_pending() -> bool:
	if _dirty:
		return _save()
	return true


## 同 XGlobalVars：先写临时文件再替换。写盘失败返回 false，脏标记不清（Codex 审查第 4 项：原来写盘前就清了）
static func _save() -> bool:
	var p := path()
	if seal_failed:
		last_error = SEAL_FAILED
		return false
	if DirAccess.make_dir_recursive_absolute(p.get_base_dir()) != OK:
		return false
	if BATCH_SAVE_JSON_CACHE and _batch_save_depth > 0 and _can_use_batch_json_cache(p):
		var cached_text := _batch_json_text(p)
		if not XSaveSeal.write_file(p, cached_text):  # 仍逐件先写临时文件 → 读回核对 → 改名，绝不减写盘次数或改落盘顺序
			return false
		if XSaveSlim.STAR_WAREHOUSE:
			XSaveSlim._slim_files[p] = XSaveSlim._stamp(p) + [1]
		_dirty = false
		return true
	var full := {"version": 1, "mode": "xiyou", "gear": _gear, "pets": _pets}
	if not _pending.is_empty():
		full["pending"] = _pending
	# 装备的词缀选项表不进文件（XSaveSlim.STAR_WAREHOUSE；只改写出去的那份，覆盖没瘦过的旧文件前先备份）
	var data := XSaveSlim.for_warehouse(full, p)
	var text := JSON.stringify(data)
	if not XSaveSeal.write_file(p, text):  # 临时文件 → 读回核对 → 改名（.ksv 封存、.json 明文）
		return false
	XSaveSlim.written(full, p, text)
	_dirty = false
	return true


# ---- T810：西游档星级仓库筛选、排序、搜索与批量存取（纯追加，不改上方已有函数行为）----

const SORT_MODES := ["order", "quality", "level", "name"]
const PET_SORT_MODES := ["order", "name"]
const SORT_LABELS := {
	"order": "存入先后",
	"quality": "品质",
	"level": "需求等级",
	"name": "名称",
}
const BAG_FULL := "背包已满"
const WRITE_FAILED_BATCH := "仓库保存失败"
const REASON_CANNOT_WITHDRAW := "不可取出"
const REASON_WAR_PET := "出战宠物不可存放"

## 装备背包容量上限（0＝不限；测试模拟「中途背包满」或后续设上限时生效）
static var bag_gear_limit := 0
## T810 批量写盘 JSON 片段复用开关（默认开；false 回退至每件全量 XSaveSlim + JSON.stringify；不减少写盘次数、不改先落盘顺序）
static var BATCH_SAVE_JSON_CACHE := true
static var _batch_save_depth := 0
static var _batch_save_path := ""
static var _batch_gear_cache: Array = []   # [[Dictionary ref, json_str], ...]
static var _batch_pet_cache: Array = []    # [[Dictionary ref, json_str], ...]
static var _batch_pending_cache := {}      # token -> json_str
static var _req_lv_re: RegEx = null


## 批量存取期间开启单件 JSON 片段缓存（可嵌套，成对调用）
static func begin_batch_save_cache() -> void:
	_batch_save_depth += 1
	if _batch_save_depth == 1:
		_clear_batch_save_cache()


static func end_batch_save_cache() -> void:
	_batch_save_depth = maxi(0, _batch_save_depth - 1)
	if _batch_save_depth == 0:
		_clear_batch_save_cache()


static func _clear_batch_save_cache() -> void:
	_batch_save_path = ""
	_batch_gear_cache = []
	_batch_pet_cache = []
	_batch_pending_cache = {}


static func _can_use_batch_json_cache(p: String) -> bool:
	if not XSaveSlim.STAR_WAREHOUSE:
		return true
	return FileAccess.file_exists(p) and XSaveSlim._file_level(p) >= 1


static func _slim_gear_for_json(rec: Dictionary) -> Dictionary:
	if not XSaveSlim.STAR_WAREHOUSE or not XSaveSlim.is_gear(rec):
		return rec
	var eq = rec.get("equipment")
	if not (eq is Dictionary) or not (eq as Dictionary).has("affixes"):
		return rec
	var item := rec.duplicate(false)
	var eq_copy := (eq as Dictionary).duplicate(false)
	eq_copy.erase("affixes")
	item["equipment"] = eq_copy
	return item


static func _encode_gear_json(rec: Dictionary) -> String:
	return JSON.stringify(_slim_gear_for_json(rec))


static func _encode_pet_json(pet: Dictionary) -> String:
	return JSON.stringify(pet)


static func _encode_pending_json(entry: Dictionary) -> String:
	var rec = entry.get("rec")
	if rec is Dictionary:
		var slim_rec := _slim_gear_for_json(rec)
		if not is_same(slim_rec, rec):
			var e_copy := entry.duplicate(false)
			e_copy["rec"] = slim_rec
			return JSON.stringify(e_copy)
	return JSON.stringify(entry)


## 双指针引用同步数组 JSON 缓存：未改动元素零拷贝复用，增删任意位置均精确同步
static func _sync_array_json_cache(arr: Array, cache: Array, encoder: Callable) -> Array:
	var new_cache := []
	var parts := PackedStringArray()
	parts.resize(arr.size())
	var j := 0
	var c_len := cache.size()
	for k in range(arr.size()):
		var item = arr[k]
		var hit := ""
		if j < c_len and is_same(cache[j][0], item):
			hit = str(cache[j][1])
			j += 1
		elif j + 1 < c_len and is_same(cache[j + 1][0], item):
			hit = str(cache[j + 1][1])
			j += 2
		else:
			var scan := j
			var limit := mini(c_len, j + 16)
			while scan < limit:
				if is_same(cache[scan][0], item):
					hit = str(cache[scan][1])
					j = scan + 1
					break
				scan += 1
		if hit == "":
			hit = str(encoder.call(item))
		parts[k] = hit
		new_cache.append([item, hit])
	return [new_cache, ",".join(parts)]


static func _batch_json_text(p: String) -> String:
	if _batch_save_path != p:
		_clear_batch_save_cache()
		_batch_save_path = p
	var g_res := _sync_array_json_cache(_gear, _batch_gear_cache, _encode_gear_json)
	_batch_gear_cache = g_res[0]
	var gear_json: String = g_res[1]

	var p_res := _sync_array_json_cache(_pets, _batch_pet_cache, _encode_pet_json)
	_batch_pet_cache = p_res[0]
	var pet_json: String = p_res[1]

	var fields := PackedStringArray([
		"\"gear\":[" + gear_json + "]",
		"\"mode\":\"xiyou\"",
	])
	if not _pending.is_empty():
		var pend_parts := PackedStringArray()
		pend_parts.resize(_pending.size())
		var next_pend := {}
		for i in range(_pending.size()):
			var entry: Dictionary = _pending[i]
			var tok := str(entry.get("token", ""))
			var pj: String = str(_batch_pending_cache.get(tok, ""))
			if pj == "":
				pj = _encode_pending_json(entry)
			pend_parts[i] = pj
			if tok != "":
				next_pend[tok] = pj
		_batch_pending_cache = next_pend
		fields.append("\"pending\":[" + ",".join(pend_parts) + "]")
	else:
		_batch_pending_cache = {}
	fields.append("\"pets\":[" + pet_json + "]")
	if XSaveSlim.STAR_WAREHOUSE:
		fields.append("\"saveSlim\":1")
	fields.append("\"version\":1")
	return "{" + ",".join(fields) + "}"


## 装备部位编号：武器固定 1，防具取 etypeId
static func slot_id(rec: Dictionary) -> int:
	if str(rec.get("kind", "")) == "weapon":
		return 1
	return int(rec.get("etypeId", 0))


## 装备部位名称
static func slot_name(etype_id: int) -> String:
	if etype_id <= 0:
		return "全部部位"
	var sys := XDB.system()
	var types = sys.get("equipTypes", [])
	if types is Array and etype_id < types.size() and str(types[etype_id]) != "":
		return str(types[etype_id])
	return "武器" if etype_id == 1 else "装备"


## 部位筛选选项：[[0, "全部部位"], [etypeId, 部位名], ...]（仅列当前列表中存在的部位及已选部位）
static func slot_options(list: Array, current_slot := 0) -> Array:
	var seen := {}
	if current_slot > 0:
		seen[current_slot] = true
	for e in list:
		if e is Dictionary:
			var sid := slot_id(e)
			if sid > 0:
				seen[sid] = true
	var ids: Array = seen.keys()
	ids.sort()
	var out := [[0, "全部部位"]]
	for sid in ids:
		out.append([int(sid), slot_name(int(sid))])
	return out


## 七档品质筛选选项：[[-1, "全部品质"], [0, "普通"], ..., [6, "神话"]]
static func quality_options() -> Array:
	var out := [[-1, "全部品质"]]
	var names: Array = XQuality.config().get("names", [])
	for i in range(names.size()):
		out.append([i, str(names[i])])
	return out


## 装备需求等级（读 meta.req_level，兜底解析 note 中的 <req_level:N>；无则 0）
static func req_level(rec: Dictionary) -> int:
	var meta = rec.get("meta")
	if meta is Dictionary and meta.has("req_level"):
		var s := str(meta.get("req_level", "")).strip_edges()
		if s.is_valid_int():
			return maxi(0, int(s))
	var note := str(rec.get("note", ""))
	if note != "":
		if _req_lv_re == null:
			_req_lv_re = RegEx.create_from_string("(?i)<req_level\\s*:\\s*(\\d+)>")
		var m := _req_lv_re.search(note)
		if m != null:
			return maxi(0, int(m.get_string(1)))
	return 0


## 用于排序和搜索的纯装备名（去转义与 [锁定] 标记）
static func gear_sort_name(rec: Dictionary) -> String:
	return XGearQuery.text(str(rec.get("name", "")).replace(XItemMarks.LOCK, ""))


static func _search_tokens(query: String) -> Array:
	var cleaned := query.strip_edges().to_lower()
	if cleaned == "":
		return []
	var parts := cleaned.replace("　", " ").split(" ", false)
	var out := []
	for p in parts:
		var t := str(p).strip_edges()
		if t != "":
			out.append(t)
	return out


## 装备是否匹配部位、品质与名称搜索条件（可叠加）
static func matches_gear(rec: Dictionary, slot := 0, quality_grade := -1, query := "") -> bool:
	if slot > 0 and slot_id(rec) != slot:
		return false
	if quality_grade >= 0 and XQuality.grade(rec) != quality_grade:
		return false
	var tokens := _search_tokens(query)
	if not tokens.is_empty():
		var hay := (XQuality.list_name(rec) + " " + gear_sort_name(rec)).to_lower()
		for tok in tokens:
			if not hay.contains(tok):
				return false
	return true


## 宠物是否匹配名称搜索条件
static func matches_pet(label: String, query := "") -> bool:
	var tokens := _search_tokens(query)
	if tokens.is_empty():
		return true
	var hay := (label + " " + XGearQuery.text(label)).to_lower()
	for tok in tokens:
		if not hay.contains(tok):
			return false
	return true


## 装备筛选与稳定排序（保留原实例引用，不复制元素）
static func filter_and_sort_gear(list: Array, slot := 0, quality_grade := -1, query := "", sort_mode := "order") -> Array:
	var keyed := []
	for i in range(list.size()):
		var rec: Dictionary = list[i]
		if matches_gear(rec, slot, quality_grade, query):
			keyed.append([rec, i, XGearQuery.rank(XGearQuery.quality(rec)), req_level(rec), gear_sort_name(rec)])
	if sort_mode == "order" or sort_mode not in SORT_MODES:
		return keyed.map(func(x): return x[0])
	keyed.sort_custom(func(a, b):
		match sort_mode:
			"quality":
				if a[2] != b[2]:
					return a[2] > b[2]
				if a[3] != b[3]:
					return a[3] > b[3]
				var nc := XZhCollation.compare(str(a[4]), str(b[4]))
				if nc != 0:
					return nc < 0
				return a[1] < b[1]
			"level":
				if a[3] != b[3]:
					return a[3] > b[3]
				if a[2] != b[2]:
					return a[2] > b[2]
				var nc := XZhCollation.compare(str(a[4]), str(b[4]))
				if nc != 0:
					return nc < 0
				return a[1] < b[1]
			"name":
				var nc := XZhCollation.compare(str(a[4]), str(b[4]))
				if nc != 0:
					return nc < 0
				if a[2] != b[2]:
					return a[2] > b[2]
				return a[1] < b[1]
		return a[1] < b[1]
	)
	return keyed.map(func(x): return x[0])


## 宠物搜索与稳定排序（支持存入先后、名称）
static func filter_and_sort_pets(list: Array, label_fn: Callable, query := "", sort_mode := "order") -> Array:
	var keyed := []
	for i in range(list.size()):
		var pet: Dictionary = list[i]
		var lbl := str(label_fn.call(pet))
		if matches_pet(lbl, query):
			keyed.append([pet, i, XGearQuery.text(lbl)])
	if sort_mode != "name":
		return keyed.map(func(x): return x[0])
	keyed.sort_custom(func(a, b):
		var nc := XZhCollation.compare(str(a[2]), str(b[2]))
		return nc < 0 if nc != 0 else a[1] < b[1]
	)
	return keyed.map(func(x): return x[0])


## 预判装备能否存入（与 deposit_gear 规则一致；锁定照旧可存，已穿戴/见面礼/PushDct/本命/供体/待选不可存）
static func can_deposit_gear(s: XState, rec: Dictionary) -> bool:
	if s == null or rec.is_empty():
		return false
	if s.gear.find_custom(func(e): return is_same(e, rec)) < 0:
		return false
	return deposit_block_reason(s, rec) == ""


## 预判装备能否取出（与 withdraw_gear 规则一致）
static func can_withdraw_gear(s: XState, rec: Dictionary) -> bool:
	if s == null or rec.is_empty():
		return false
	ensure_loaded()
	if _gear.find_custom(func(e): return is_same(e, rec)) < 0:
		return false
	if XAlienHide.blocks_gear(rec) or _retired_gear(s, rec) or _xmas_blocked(s, rec) or XTianqiAffixRoll.star_robe_blocked(s, rec) or XTianqiBreaker.star_refined_blocked(s, rec):
		return false
	if XDemonCrown.star_withdraw_blocked(s, rec) != "":
		return false
	return true


## 预判宠物能否存入（必须在队中且非出战宠物）
static func can_deposit_pet(s: XState, pet: Dictionary) -> bool:
	if s == null or pet.is_empty():
		return false
	var list := XPets.list(s)
	var idx := list.find_custom(func(p): return is_same(p, pet))
	return idx >= 0 and idx != XPets.war_index(s)


## 预判宠物能否取出（必须在仓库中）
static func can_withdraw_pet(pet: Dictionary) -> bool:
	if pet.is_empty():
		return false
	ensure_loaded()
	return _pets.find_custom(func(p): return is_same(p, pet)) >= 0


## 按实例引用去重，保持顺序
static func _dedup_instances(items: Array) -> Array:
	var out := []
	for item in items:
		if not (item is Dictionary):
			continue
		if not out.any(func(e): return is_same(e, item)):
			out.append(item)
	return out


## 批量结果提示语
static func batch_summary(save_mode: bool, is_pet: bool, ok_count: int, fail_count: int, reason := "") -> String:
	var verb := "存入" if save_mode else "取出"
	var unit := "只" if is_pet else "件"
	var noun := "宠物" if is_pet else "装备"
	if fail_count <= 0:
		return "已%s %d %s%s" % [verb, ok_count, unit, noun]
	var shown_reason := WRITE_FAILED_BATCH if (ok_count > 0 and reason == WRITE_FAILED) else reason
	var detail := "（%s）" % shown_reason if shown_reason != "" else ""
	if ok_count <= 0:
		return "未能%s，%d %s未成功%s" % [verb, fail_count, unit, detail]
	return "已%s %d %s，%d %s未成功%s" % [verb, ok_count, unit, fail_count, unit, detail]


## 批量存入装备：逐件走 deposit_gear，沿用现有写盘与回滚机制；
## 中途单件不可存放跳过继续，写盘/校验失败立即停止后续并将剩余件留在原处
static func deposit_gear_batch(s: XState, items: Array) -> Dictionary:
	var unique := _dedup_instances(items)
	var succeeded := []
	var failed := []
	var first_reason := ""
	var abort_reason := ""
	begin_batch_save_cache()
	for i in range(unique.size()):
		var rec: Dictionary = unique[i]
		if abort_reason != "":
			failed.append({"item": rec, "reason": abort_reason})
			continue
		var err := deposit_gear(s, rec)
		if err == "":
			succeeded.append(rec)
		else:
			if first_reason == "":
				first_reason = err
			failed.append({"item": rec, "reason": err})
			if seal_failed or err == WRITE_FAILED or err == SEAL_FAILED:
				abort_reason = err
	end_batch_save_cache()
	var summary := batch_summary(true, false, succeeded.size(), failed.size(), first_reason)
	return {
		"ok": succeeded.size(),
		"fail": failed.size(),
		"succeeded": succeeded,
		"failed": failed,
		"reason": first_reason,
		"summary": summary,
	}


## 批量取出装备：逐件走 withdraw_gear，沿用现有 pending 令牌与写盘机制；
## 中途背包满、写盘失败或校验失败时停止后续并将剩余件留在仓库原处
static func withdraw_gear_batch(s: XState, items: Array) -> Dictionary:
	var unique := _dedup_instances(items)
	var succeeded := []
	var failed := []
	var first_reason := ""
	var abort_reason := ""
	begin_batch_save_cache()
	for i in range(unique.size()):
		var rec: Dictionary = unique[i]
		if abort_reason != "":
			failed.append({"item": rec, "reason": abort_reason})
			continue
		if bag_gear_limit > 0 and s.gear.size() >= bag_gear_limit:
			abort_reason = BAG_FULL
			if first_reason == "":
				first_reason = BAG_FULL
			failed.append({"item": rec, "reason": BAG_FULL})
			continue
		if withdraw_gear(s, rec):
			succeeded.append(rec)
		else:
			var err := last_error if last_error != "" else REASON_CANNOT_WITHDRAW
			if first_reason == "":
				first_reason = err
			failed.append({"item": rec, "reason": err})
			if seal_failed or err == WRITE_FAILED or err == SEAL_FAILED:
				abort_reason = err
	end_batch_save_cache()
	var summary := batch_summary(false, false, succeeded.size(), failed.size(), first_reason)
	return {
		"ok": succeeded.size(),
		"fail": failed.size(),
		"succeeded": succeeded,
		"failed": failed,
		"reason": first_reason,
		"summary": summary,
	}


## 批量存入宠物：按实例引用实时定位索引并逐只走 deposit_pet（跳过出战宠物）
static func deposit_pet_batch(s: XState, items: Array) -> Dictionary:
	var unique := _dedup_instances(items)
	var succeeded := []
	var failed := []
	var first_reason := ""
	var abort_reason := ""
	begin_batch_save_cache()
	for i in range(unique.size()):
		var pet: Dictionary = unique[i]
		if abort_reason != "":
			failed.append({"item": pet, "reason": abort_reason})
			continue
		var idx := XPets.list(s).find_custom(func(p): return is_same(p, pet))
		if idx < 0:
			var r := "不可存放"
			if first_reason == "":
				first_reason = r
			failed.append({"item": pet, "reason": r})
			continue
		if idx == XPets.war_index(s):
			if first_reason == "":
				first_reason = REASON_WAR_PET
			failed.append({"item": pet, "reason": REASON_WAR_PET})
			continue
		if deposit_pet(s, idx):
			succeeded.append(pet)
		else:
			var err := last_error if last_error != "" else "不可存放"
			if first_reason == "":
				first_reason = err
			failed.append({"item": pet, "reason": err})
			if seal_failed or err == WRITE_FAILED or err == SEAL_FAILED:
				abort_reason = err
	end_batch_save_cache()
	var summary := batch_summary(true, true, succeeded.size(), failed.size(), first_reason)
	return {
		"ok": succeeded.size(),
		"fail": failed.size(),
		"succeeded": succeeded,
		"failed": failed,
		"reason": first_reason,
		"summary": summary,
	}


## 批量取出宠物：按实例引用逐只走 withdraw_pet，沿用现有 pending 令牌与写盘机制
static func withdraw_pet_batch(s: XState, items: Array) -> Dictionary:
	var unique := _dedup_instances(items)
	var succeeded := []
	var failed := []
	var first_reason := ""
	var abort_reason := ""
	begin_batch_save_cache()
	for i in range(unique.size()):
		var pet: Dictionary = unique[i]
		if abort_reason != "":
			failed.append({"item": pet, "reason": abort_reason})
			continue
		if withdraw_pet(s, pet):
			succeeded.append(pet)
		else:
			var err := last_error if last_error != "" else REASON_CANNOT_WITHDRAW
			if first_reason == "":
				first_reason = err
			failed.append({"item": pet, "reason": err})
			if seal_failed or err == WRITE_FAILED or err == SEAL_FAILED:
				abort_reason = err
	end_batch_save_cache()
	var summary := batch_summary(false, true, succeeded.size(), failed.size(), first_reason)
	return {
		"ok": succeeded.size(),
		"fail": failed.size(),
		"succeeded": succeeded,
		"failed": failed,
		"reason": first_reason,
		"summary": summary,
	}
