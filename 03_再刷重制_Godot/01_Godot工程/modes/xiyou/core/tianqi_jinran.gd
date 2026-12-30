class_name XTianqiJinran
extends RefCounted
## 【cc·天启篇·未经审查】法宝浸染规则核心（事项 96，设计稿 天启篇_法宝浸染_v0.5 第三、十节；T597 J1）。表 tianqi_data/jinran.json。
## 只管启封（天启篇存档，XTianqi.active）；西游档一律不碰、不写。本文件只有规则，不接线：入队绑定的调用点、fabao_param 取系数、
## 喂入／卖／丢拦本命、本命表、旧档迁移归 J2；器灵词条怎么生效归 J3；异源物品和发放归 J4；界面归 J5。
##
## 存档：
## - 本命实例（装备字典）上 jinran = {tier 1～4, slots [{key, tone} 或 null]×3, sleeping, res {"2","3","4": 次数}, pending,
##   deck {"格号": {left 本轮还剩几次, cards 叠, seen 本轮出过的}}, wash_marks 洗痕, n 操作序号}。登记在 XTianqiSave.GEAR_KEYS（copy＝false）。
##   deck.seen 是稿上没写的一个字段：合法池中途变了时要知道「新变合法的这一轮出没出过」（3.6），只加不改。
## - flags.tianqi.jinran（XTianqiSave 分区，登记了、没接迁移）= {bound {"角色号": instanceId}, got [首胜键…]}；got 归 J4。
##   稿第十节的 ver 用门面的分区版本（flags.tianqi.v.jinran）代替，不另存。
##
## 事务（3.3）：再浸一次、洗一条都在一次调用里改完：查条件 → 扣异源 → 掷 → 改品阶／残留／词条／待选／洗牌堆／洗痕 → n+1，然后才返回给
## 界面放演出。演出跳不跳、窗口关不关都不再动存档；待选（pending）在、就先弹待选，其余操作一律拒绝；choose 只结算一次。
## 随机（3.3 第 8 条）：XTianqiRandom.save_stream(s, "jinran|角色号|n|子键")，子键 ok／key／tone／deck。只看存档种子、角色号和这件的 n，
## 所以没存档就重开、再做一次，掷出同样的结果；存了档读回来做，也同样。
##
## 开关（O-705，总装合并时换号）：ENABLED＝false 时 on() 为假：不能浸染、不能再浸、不能洗，
## is_benming 为假（本命锁解除，玩家自己的出售锁不归这里管），jinran 字段留着不读不删。
## T839（D472，Kyo 12-17 事项 73：按稳档打开）起默认 true；只在启封生效，西游档仍一律不碰。

static var ENABLED := true
## 测试用：异源物品号（>0 时代替 jinran.json 的 material_item；J4 建物品前表里是 0）
static var material_override := 0
## 测试用：成功判定的掷数磁带（0～99，非空时先取它，代替存档派生流；只用来摆出「这一步成功／失败」的场面）
static var ok_tape: Array = []
## 测试用：材料掉落千分掷数磁带（0～999，非空时先取它，用于验证普通战斗与副本首领千分边界）
static var drop_roll_tape: Array = []

const PATH := "res://modes/xiyou/tianqi_data/jinran.json"
const SECTION := "jinran"
const FIELD := "jinran"
const WH_KEY := "tq_jinran_wh"
const MAX_TIER := 4
const SLOTS := 3
const SLEEP_SLOT := 2  # 只有第 2 格会沉睡（3.6）
const MATERIAL_TEMPLATE := 2873  # 借「异化石」作表外材料物品底模（普通非消耗、price=0 不可买卖）
const MATERIAL_NAME := "异源"
const MATERIAL_DESC := "可在异源池浸染本命法宝，提升品阶。法宝达到异构后，可用于重洗器灵词条。不可买卖。"
static var _data: Dictionary = {}
static var _material_rec: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		if XDataFile.missing(PATH):  # 发行包里没有（没发行的内容，见 发行内容审计.py）
			return {}
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = parsed if parsed is Dictionary else {}
	return _data


static func on(s: XState) -> bool:
	return ENABLED and s != null and XTianqi.active(s)


# ---- 表 ----

static func material_id() -> int:
	return material_override if material_override > 0 else int(data().get("material_item", 0))


static func material_count(s: XState) -> int:
	var id := material_id()
	return s.item_count(id) if id > 0 else 0


static func tier_name(tier: int) -> String:
	var names: Array = data().get("tier_names", [])
	return str(names[tier - 1]) if tier >= 1 and tier <= names.size() else ""


## 这一品阶有几格词条（异痕 1、蚀纹 2、异态 2、异构 3）
static func slot_count(tier: int) -> int:
	var a: Array = data().get("slots_by_tier", [1, 2, 2, 3])
	return int(a[clampi(tier, 1, a.size()) - 1])


static func _step(to_tier: int) -> Dictionary:
	var v = data().get("steps", {}).get(str(to_tier))
	return v if v is Dictionary else {}


## 冲到 to_tier 每次要的异源
static func step_cost(to_tier: int) -> int:
	return int(_step(to_tier).get("cost", 0))


static func wash_cfg(k: String, dflt: int) -> int:
	return int(data().get("wash", {}).get(k, dflt))


## 全部词条键（固定次序：按键名排序，不受表里写的次序影响）
static func all_keys() -> Array:
	var ks: Array = data().get("affixes", {}).keys()
	ks.sort()
	return ks


static func affix(key: String) -> Dictionary:
	var v = data().get("affixes", {}).get(key)
	return v if v is Dictionary else {}


static func hit_cap_pct(key: String) -> int:
	return int(affix(key).get("hit_cap_pct", data().get("hit_cap_pct", 300)))


## 第 slot 格本身能出的词条（不看别格）：第 1 格只出行为类（3.6），第 2、3 格十条都可出
static func base_pool(slot: int) -> Array:
	if slot != 1:
		return all_keys()
	var kinds: Array = data().get("slot1_kinds", [])
	var extra: Array = data().get("slot1_extra", [])
	return all_keys().filter(func(k): return kinds.has(str(affix(k).get("kind", ""))) or extra.has(k))


## 是否是放大器词条（4.3 放大池里的满盈／聚异／无定，表里 kind=="fabao"）：放大器不放大放大器
static func is_amplifier(key: String) -> bool:
	return str(affix(key).get("kind", "")) == "fabao"


## 词条四档基础幅度（未进放大池、未乘浓；4.3、5.2）。J3 结算合并多个放大来源时从这里取基础值
static func base_amp(key: String, tier: int) -> int:
	var a: Array = affix(key).get("amp", [])
	if a.is_empty():
		return 0
	return int(a[clampi(tier, 1, a.size()) - 1])


## 放大池一次取整（4.3）：把浓(+25)／满盈／聚异／无定等放大百分数相加并封顶 amp_cap_pct(+50)，再 base × (100+合计) ÷ 100 向下取整
static func pool_amp(base: int, bonus_pct: int) -> int:
	var cap := int(data().get("amp_cap_pct", 50))
	var add := clampi(bonus_pct, 0, cap) if cap > 0 else maxi(0, bonus_pct)
	return base * (100 + add) / 100


## 词条幅度（4.3、5.2、9.2）：
## - 放大器词条（满盈／聚异／无定）按 4.3「放大器不放大放大器」直接返回基础档位值，不乘浓也不叠加额外放大；
## - 吞咽（tunyan）的 amp 实为每场触发次数，按 4.3「只放大『幅度』字段，不改触发次数」同样返回基础档位值；
## - 其余非放大器词条：2 参调用仅作单条无其他放大器的预览（浓按 +25 进放大池）；
##   J3 结算叠加满盈／聚异／无定时，传 extra_bonus_pct 或从 base_amp 合并放大池后调 pool_amp，封顶 amp_cap_pct 后一次向下取整。
static func amp(entry, tier: int, extra_bonus_pct := 0) -> int:
	if not entry is Dictionary:
		return 0
	var key := str(entry.get("key", ""))
	var v := base_amp(key, tier)
	if v <= 0 or is_amplifier(key) or key == "tunyan":
		return v
	var bonus := extra_bonus_pct
	if str(entry.get("tone", "")) == "nong":
		bonus += maxi(0, int(data().get("tone", {}).get("nong_amp_pct", 125)) - 100)
	return pool_amp(v, bonus)


## 品阶系数（4.1 C 案）：原品质百分数 × 品阶倍率 ÷100，向下取整；coef_cap_pct>0 时封顶。J2 在 fabao_param 里用
static func coef_pct(orig_pct: int, tier: int) -> int:
	var m: Array = data().get("tier_mult_pct", [100, 115, 130, 150])
	var v := orig_pct * int(m[clampi(tier, 1, m.size()) - 1]) / 100
	var cap := int(data().get("coef_cap_pct", 0))
	return mini(v, cap) if cap > 0 else v


# ---- 存档 ----

## flags.tianqi.jinran（门面分区）；开关关或西游档返回不落盘的空表
static func book(s: XState) -> Dictionary:
	if not on(s):
		return {"bound": {}, "got": []}
	var d: Dictionary = XTianqiSave.section(s, SECTION)
	if not d.get("bound") is Dictionary:
		d["bound"] = {}
	if not d.get("got") is Array:
		d["got"] = []
	return d


static func state_of(item) -> Dictionary:
	if ENABLED and item is Dictionary and item.get(FIELD) is Dictionary:
		return item[FIELD]
	return {}


## 身上和背包里的装备（本命只认这两处，3.2）
static func _owned(s: XState) -> Array:
	var out: Array = s.gear.filter(func(e): return e is Dictionary)
	var ids := s.actors.keys()
	ids.sort()
	for id in ids:
		for e in s.actors[id].raw_equip_list():
			if e is Dictionary:
				out.append(e)
	return out


static func _find_owned_by_iid(s: XState, iid: String) -> Variant:
	if iid == "":
		return null
	for e in _owned(s):
		if str(e.get("instanceId", "")) == iid and e.get(FIELD) is Dictionary:
			return e
	return null


## 普通方桌仓库里按实例号找带 jinran 的本命原件（固定顺序：仓库名排序、类别按 XWarehouse.CATEGORIES）
static func _find_warehouse_by_iid(s: XState, iid: String) -> Variant:
	if iid == "":
		return null
	var titles := s.warehouses.keys()
	titles.sort()
	for title in titles:
		var w = s.warehouses[title]
		if not w is Dictionary or not w.get("items") is Dictionary:
			continue
		for cat in XWarehouse.CATEGORIES:
			for e in w.items.get(cat, []):
				if e is Dictionary and str(e.get("instanceId", "")) == iid and e.get(FIELD) is Dictionary:
					return e
	return null


## 装备的同档持久身份（tq_seed_id：跨星级仓库重编号不改，复制时 strip_on_copy 剥离）
static func _item_seed(s: XState, item: Dictionary) -> String:
	if not item is Dictionary:
		return ""
	if XTianqiRandom.has_seed_id(item):
		return str(item.get("tq_seed_id", ""))
	return XTianqiRandom.seed_id(s, item)


static func _record_seed(s: XState, actor_id: int, item: Dictionary) -> void:
	var sid := _item_seed(s, item)
	if sid == "":
		return
	var d := book(s)
	if not d.get("bound_seeds") is Dictionary:
		d["bound_seeds"] = {}
	d.bound_seeds[str(actor_id)] = sid


static func _clear_wh_track(b: Dictionary, aid: String) -> void:
	for map_key in ["wh_receipts", "wh_rebound"]:
		var m = b.get(map_key)
		if m is Dictionary:
			m.erase(aid)
			if (m as Dictionary).is_empty():
				b.erase(map_key)


## 星级仓库存入前（关开关存本档已绑本命时签发一次性随机凭条；取消未存档取出时从仓库事务快照恢复原凭条，外档仅随实物退回不改外档记录；写盘失败调 rollback 撤销，成功调 commit 落盘；西游档／干净启封档空操作）
static func before_star_deposit(s: XState, rec: Dictionary, undo: Dictionary = {}) -> String:
	if not rec.get(FIELD) is Dictionary:
		return ""
	var undo_rec = undo.get("rec") if not undo.is_empty() else null
	var undo_token := str(undo_rec.get(WH_KEY, "")) if undo_rec is Dictionary else ""
	var aid := ""
	if s != null and XTianqi.active(s):
		var b = XTianqiSave.peek(s, SECTION)
		var iid := str(rec.get("instanceId", ""))
		if b is Dictionary and iid != "":
			for map_key in ["bound", "wh_rebound"]:
				var m = b.get(map_key)
				if m is Dictionary:
					for k in m:
						if str(m[k]) == iid:
							aid = str(k)
							break
				if aid != "":
					break
	if undo_token != "":
		rec[WH_KEY] = undo_token
		return "%s|%s" % [aid, undo_token]  # aid 非空＝本档取消，commit 恢复本档 wh_receipts 并清 wh_rebound；aid 空＝外档取消，仅退回原凭条
	if aid == "":
		return ""
	var token := Crypto.new().generate_random_bytes(16).hex_encode()
	rec[WH_KEY] = token
	return "%s|%s" % [aid, token]


static func rollback_star_deposit(rec: Dictionary, tag: String) -> void:
	if tag == "" or not rec is Dictionary:
		return
	rec.erase(WH_KEY)


static func commit_star_deposit(s: XState, tag: String) -> void:
	if tag == "" or s == null or not XTianqi.active(s):
		return
	var b = XTianqiSave.peek(s, SECTION)
	if not b is Dictionary:
		return
	var parts := tag.split("|")
	if parts.size() != 2 or parts[0] == "" or parts[1] == "":
		return
	if not b.get("wh_receipts") is Dictionary:
		b["wh_receipts"] = {}
	b.wh_receipts[parts[0]] = parts[1]
	if b.get("wh_rebound") is Dictionary:
		b.wh_rebound.erase(parts[0])
		if (b.wh_rebound as Dictionary).is_empty():
			b.erase("wh_rebound")


## 星级仓库取出并重编号后：核验一次性随机凭条；仅与本档存入凭条匹配（且同档种子与底本合法）才登记 wh_rebound，同源分档／外档件只清凭条绝不认领
static func after_star_withdraw(s: XState, rec: Dictionary) -> void:
	if not rec is Dictionary:
		return
	var token := str(rec.get(WH_KEY, ""))
	rec.erase(WH_KEY)
	if token == "" or s == null or not XTianqi.active(s) or not rec.get(FIELD) is Dictionary:
		return
	var b = XTianqiSave.peek(s, SECTION)
	if not b is Dictionary or not b.get("wh_receipts") is Dictionary:
		return
	var receipts: Dictionary = b.wh_receipts
	var aid := ""
	for k in receipts:
		if str(receipts[k]) == token:
			aid = str(k)
			break
	if aid == "":
		return
	var new_iid := str(rec.get("instanceId", ""))
	if new_iid == "":
		return
	var actor_id := int(aid)
	var sid := str(b.get("bound_seeds", {}).get(aid, "")) if b.get("bound_seeds") is Dictionary else ""
	if sid != "" and str(rec.get("tq_seed_id", "")) != sid:
		return
	if not benming_row(actor_id).is_empty() and not _is_legal(actor_id, rec):
		return
	var orig_iid := str(b.get("bound", {}).get(aid, "")) if b.get("bound") is Dictionary else ""
	if _find_owned_by_iid(s, orig_iid) != null or _find_warehouse_by_iid(s, orig_iid) != null:
		return
	if on(s):
		if not b.get("bound") is Dictionary:
			b["bound"] = {}
		b.bound[aid] = new_iid
		_record_seed(s, actor_id, rec)
		if b.get("wh_rebound") is Dictionary:
			b.wh_rebound.erase(aid)
			if (b.wh_rebound as Dictionary).is_empty():
				b.erase("wh_rebound")
	else:
		if not b.get("wh_rebound") is Dictionary:
			b["wh_rebound"] = {}
		b.wh_rebound[aid] = new_iid
	receipts.erase(aid)
	if receipts.is_empty():
		b.erase("wh_receipts")


static func _has_wh_receipt(s: XState, actor_id: int) -> bool:
	var b = XTianqiSave.peek(s, SECTION)
	return b is Dictionary and b.get("wh_receipts") is Dictionary \
		and str((b.wh_receipts as Dictionary).get(str(actor_id), "")) != ""


## 核验经本档一次性存仓凭条登记的重编号实例（不再仅凭 tq_seed_id 扫描背包，彻底防同源复制／分档认领外档件）
static func _valid_wh_rebound_item(s: XState, actor_id: int, item, b: Dictionary) -> bool:
	if not item is Dictionary or not item.get(FIELD) is Dictionary:
		return false
	var aid := str(actor_id)
	var iid := str(item.get("instanceId", ""))
	if iid == "":
		return false
	if b.get("bound") is Dictionary:
		for k in b.bound:
			if str(k) != aid and str(b.bound[k]) == iid:
				return false
	var sid := str(b.get("bound_seeds", {}).get(aid, "")) if b.get("bound_seeds") is Dictionary else ""
	if sid != "" and str(item.get("tq_seed_id", "")) != sid:
		return false
	if not benming_row(actor_id).is_empty() and not _is_legal(actor_id, item):
		return false
	return true


static func _find_wh_rebound(s: XState, actor_id: int, include_warehouse: bool) -> Variant:
	var b = XTianqiSave.peek(s, SECTION)
	if not b is Dictionary or not b.get("wh_rebound") is Dictionary:
		return null
	var rid := str(b.wh_rebound.get(str(actor_id), ""))
	if rid == "":
		return null
	var it = _find_owned_by_iid(s, rid)
	if it == null and include_warehouse:
		it = _find_warehouse_by_iid(s, rid)
	return it if _valid_wh_rebound_item(s, actor_id, it, b) else null


## 修复该角色绑定：原实例仍在则补齐缺失的 bound_seeds；原实例失联则仅认经本档存仓凭条核验通过的 wh_rebound 新实例号
static func _recover_bound_for(s: XState, actor_id: int) -> void:
	if not on(s):
		return
	var b = XTianqiSave.peek(s, SECTION)
	if not b is Dictionary:
		return
	var aid := str(actor_id)
	var iid := str(b.get("bound", {}).get(aid, "")) if b.get("bound") is Dictionary else ""
	var cur = _find_owned_by_iid(s, iid)
	if cur == null:
		cur = _find_warehouse_by_iid(s, iid)
	if cur is Dictionary:
		var seeds = b.get("bound_seeds")
		if not (seeds is Dictionary and str(seeds.get(aid, "")) != ""):
			_record_seed(s, actor_id, cur)
		if b.get("wh_rebound") is Dictionary and (b.wh_rebound as Dictionary).has(aid):
			b.wh_rebound.erase(aid)
			if (b.wh_rebound as Dictionary).is_empty():
				b.erase("wh_rebound")
		return
	var found = _find_wh_rebound(s, actor_id, true)
	if found is Dictionary:
		var d := book(s)
		d.bound[aid] = str(found.get("instanceId", ""))
		_record_seed(s, actor_id, found)
		if d.get("wh_rebound") is Dictionary:
			d.wh_rebound.erase(aid)
			if (d.wh_rebound as Dictionary).is_empty():
				d.erase("wh_rebound")
	elif b.get("wh_rebound") is Dictionary and (b.wh_rebound as Dictionary).has(aid):
		b.wh_rebound.erase(aid)
		if (b.wh_rebound as Dictionary).is_empty():
			b.erase("wh_rebound")


static func _reconcile_bounds(s: XState) -> void:
	if not on(s):
		return
	var b = XTianqiSave.peek(s, SECTION)
	if not b is Dictionary:
		return
	var aids := []
	for map_key in ["bound", "wh_rebound"]:
		var m = b.get(map_key)
		if m is Dictionary:
			for k in m:
				var id := int(k)
				if not aids.has(id):
					aids.append(id)
	aids.sort()
	for id in aids:
		_recover_bound_for(s, id)


## 这个角色的本命实例；没有（开关关、西游档、还没绑、实例已不在身上和背包里）返回 null
static func bound_item(s: XState, actor_id: int) -> Variant:
	if not on(s):
		return null
	var b = XTianqiSave.peek(s, SECTION)
	if not b is Dictionary:
		return null
	var aid := str(actor_id)
	var iid := str(b.get("bound", {}).get(aid, "")) if b.get("bound") is Dictionary else ""
	var it = _find_owned_by_iid(s, iid)
	if it != null:
		return it
	if _find_warehouse_by_iid(s, iid) != null:
		return null  # 原本命仍在普通方桌仓库里，不跨回退
	return _find_wh_rebound(s, actor_id, false)


## 搬迁／查重用本命原件：先查身上与背包，再查普通方桌仓库（支持基础件存于方桌仓库时穿强化件直接搬迁）
static func _bound_source(s: XState, actor_id: int) -> Variant:
	if not on(s):
		return null
	var it = bound_item(s, actor_id)
	if it != null:
		return it
	var b = XTianqiSave.peek(s, SECTION)
	if not b is Dictionary:
		return null
	var aid := str(actor_id)
	var iid := str(b.get("bound", {}).get(aid, "")) if b.get("bound") is Dictionary else ""
	var wh = _find_warehouse_by_iid(s, iid)
	if wh != null:
		return wh
	return _find_wh_rebound(s, actor_id, true)


## 这件是不是谁的本命（本命锁：不能卖、丢、喂入；J2 在各处调）。开关关着＝锁解除
static func is_benming(s: XState, item) -> bool:
	if not on(s) or not item is Dictionary or not item.get(FIELD) is Dictionary:
		return false
	var b = XTianqiSave.peek(s, SECTION)
	if not b is Dictionary:
		return false
	var iid := str(item.get("instanceId", ""))
	if iid != "" and b.get("bound") is Dictionary and (b.bound as Dictionary).values().any(func(v): return str(v) == iid):
		return true
	if iid != "" and b.get("wh_rebound") is Dictionary:
		for k in b.wh_rebound:
			if str(b.wh_rebound[k]) != iid:
				continue
			var aid := int(k)
			var orig_iid := str(b.get("bound", {}).get(str(k), "")) if b.get("bound") is Dictionary else ""
			if _find_owned_by_iid(s, orig_iid) != null or _find_warehouse_by_iid(s, orig_iid) != null:
				continue  # 原绑定实例仍在，不认副本
			if _valid_wh_rebound_item(s, aid, item, b):
				return true
	return false


static func _blank() -> Dictionary:
	return {"tier": 1, "slots": [null, null, null], "sleeping": null, "res": {"2": 0, "3": 0, "4": 0},
		"pending": null, "deck": {}, "wash_marks": 0, "n": 0}


## 缺键补默认（老形或 JSON 读回来的都过一遍；只补不改）
static func _norm(j: Dictionary) -> Dictionary:
	var b := _blank()
	for k in b:
		if not j.has(k):
			j[k] = b[k]
	if not j.slots is Array:
		j.slots = [null, null, null]
	while (j.slots as Array).size() < SLOTS:
		j.slots.append(null)
	if not j.res is Dictionary:
		j.res = {}
	for t in ["2", "3", "4"]:
		if not j.res.has(t):
			j.res[t] = 0
	if not j.deck is Dictionary:
		j.deck = {}
	return j


# ---- 随机 ----

static func _stream(s: XState, actor_id: int, n: int, sub: String) -> XRandomStream:
	return XTianqiRandom.save_stream(s, "jinran|%d|%d|%s" % [actor_id, n, sub])


static func _pick(pool: Array, st: XRandomStream) -> String:
	var total := 0
	for k in pool:
		total += maxi(0, int(affix(k).get("weight", 1)))
	if total <= 0:
		return str(pool[st.next_index_mod(pool.size(), "jinran_key")]) if not pool.is_empty() else ""
	var r := st.next_index_mod(total, "jinran_key")
	for k in pool:
		r -= maxi(0, int(affix(k).get("weight", 1)))
		if r < 0:
			return str(k)
	return str(pool[-1])


static func _tone(st: XRandomStream) -> String:
	return "nong" if st.next_index_mod(100, "jinran_tone") < int(data().get("tone", {}).get("nong_pct", 25)) else "dan"


static func _shuffle(a: Array, st: XRandomStream) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := st.next_index_mod(i + 1, "jinran_deck")
		var t = a[i]
		a[i] = a[j]
		a[j] = t


## 第 slot 格当前的合法候选：本格能出的，去掉本件别的格（含沉睡格）已有的名字；可以和本格现有的同名（那就是重掷成色）
static func legal_pool(j: Dictionary, slot: int) -> Array:
	var taken := []
	for i in SLOTS:
		if i + 1 != slot and j.slots[i] is Dictionary:
			taken.append(str(j.slots[i].key))
	if slot != SLEEP_SLOT and j.get("sleeping") is Dictionary:
		taken.append(str(j.sleeping.key))
	return base_pool(slot).filter(func(k): return not taken.has(k))


## 给第 slot 格掷一条新词条（升阶给新格、首次浸染）
static func _roll_entry(s: XState, actor_id: int, j: Dictionary, slot: int) -> Dictionary:
	var pool := legal_pool(j, slot)
	var key := _pick(pool, _stream(s, actor_id, int(j.n), "key"))
	return {"key": key, "tone": _tone(_stream(s, actor_id, int(j.n), "tone"))}


# ---- 操作 ----

## 首次浸染（3.2 第 2、3 步的「写上 jinran」那一下）：把 item 激活成 actor_id 的本命，品阶异痕、掷第 1 格，记进 bound。
## 不花材料、必成。选哪件当本命、穿不穿、何时调，归 J2 的 ensure_bound。返回 {ok: jinran} 或 {error}
static func activate(s: XState, actor_id: int, item: Dictionary) -> Dictionary:
	if not on(s):
		return {"error": "不可浸染"}
	if _bound_source(s, actor_id) != null or _has_wh_receipt(s, actor_id):
		return {"error": "已有本命"}
	if item.get(FIELD) is Dictionary:
		return {"error": "此法宝已浸染"}
	var iid := str(item.get("instanceId", ""))
	if iid == "":
		return {"error": "不可浸染"}
	var j := _blank()
	j.slots[0] = _roll_entry(s, actor_id, j, 1)
	j.n = 1
	item[FIELD] = j
	var d := book(s)
	d.bound[str(actor_id)] = iid
	_clear_wh_track(d, str(actor_id))
	_record_seed(s, actor_id, item)
	return {"ok": j}


## 强化换件（3.2 唯一例外）：本命的整份 jinran 搬到 new_item、bound 改指新实例，旧件的 jinran 清掉（含旧件存于普通方桌仓库）。J2 在原机制换件的同一次提交里调
static func move_to(s: XState, actor_id: int, new_item: Dictionary) -> Dictionary:
	if not on(s):
		return {"error": "不可转移"}
	var old = _bound_source(s, actor_id)
	if old == null:
		return {"error": "无本命法宝"}
	var iid := str(new_item.get("instanceId", ""))
	var b = XTianqiSave.peek(s, SECTION)
	var bound_used: bool = b is Dictionary and b.get("bound") is Dictionary and (b.bound as Dictionary).values().any(func(v): return str(v) == iid)
	if iid == "" or is_same(old, new_item) or iid == str(old.get("instanceId", "")) \
			or new_item.get(FIELD) is Dictionary or is_benming(s, new_item) or bound_used:
		return {"error": "目标法宝不符"}
	new_item[FIELD] = old[FIELD]
	old.erase(FIELD)
	var d := book(s)
	d.bound[str(actor_id)] = iid
	_clear_wh_track(d, str(actor_id))
	_record_seed(s, actor_id, new_item)
	return {"ok": new_item[FIELD]}


## 待选（打开异源池先弹它）：null 或 {kind "pick"/"wash", slot, old, cands}
static func pending(s: XState, actor_id: int) -> Variant:
	var it = bound_item(s, actor_id)
	return state_of(it).get("pending") if it != null else null


## 本步成功率（3.4）：{rate 合计, base, bonus 残留加成}
static func rate_of(j: Dictionary, to_tier: int) -> Dictionary:
	var st := _step(to_tier)
	var base := int(st.get("base", 0))
	var bonus := int(j.res.get(str(to_tier), 0)) * int(st.get("per_fail", 0))
	return {"rate": mini(100, base + bonus), "base": base, "bonus": bonus}


## 界面用（9.2）：下一步要多少、成功率、失败退到哪、哪格会沉睡；不改存档
static func preview(s: XState, actor_id: int) -> Dictionary:
	var it = bound_item(s, actor_id)
	if not on(s) or it == null:
		return {}
	var j := _norm(it[FIELD])
	var tier := int(j.tier)
	var out := {"tier": tier, "material": material_count(s), "pending": j.pending, "wash_marks": int(j.wash_marks)}
	if tier >= MAX_TIER:
		out["wash_cost"] = wash_cfg("cost", 40)
		return out
	var r := rate_of(j, tier + 1)
	out.merge({"next": tier + 1, "cost": step_cost(tier + 1), "rate": r.rate, "base": r.base, "bonus": r.bonus,
		"fail_to": maxi(1, tier - 1), "sleeps": SLEEP_SLOT if tier == 2 else 0})
	return out


static func _check_common(s: XState, actor_id: int) -> Variant:
	if not on(s):
		return {"error": "不可浸染"}
	var it = bound_item(s, actor_id)
	if it == null:
		return {"error": "无本命法宝"}
	var j := _norm(it[FIELD])
	if j.pending != null:
		return {"error": "请先处理待选词条"}
	return it


## 再浸一次（3.3）：一个事务提交。返回 {ok 成功与否, from, to, rate, cost, pending} 或 {error}
static func advance(s: XState, actor_id: int) -> Dictionary:
	var it = _check_common(s, actor_id)
	if it is Dictionary and it.has("error"):
		return it
	var j: Dictionary = it[FIELD]
	var tier := int(j.tier)
	if tier >= MAX_TIER:
		return {"error": "已达最高品阶"}
	var to := tier + 1
	var cost := step_cost(to)
	if material_id() <= 0 or material_count(s) < cost:
		return {"error": "异源不足（需 %d）" % cost}
	var rate := int(rate_of(j, to).rate)
	var n := int(j.n)
	s.gain_item(material_id(), -cost)
	var roll := int(ok_tape.pop_front()) if not ok_tape.is_empty() else _stream(s, actor_id, n, "ok").next_index_mod(100, "jinran_ok")
	var ok := roll < rate
	if ok:
		j.tier = to
		j.res[str(to)] = 0
		if slot_count(to) > slot_count(tier):
			var slot := slot_count(to)
			var e := _roll_entry(s, actor_id, j, slot)
			if slot == SLEEP_SLOT and j.sleeping is Dictionary:
				j.pending = {"kind": "pick", "slot": slot, "old": j.sleeping, "cands": [e]}
				j.sleeping = null
			else:
				j.slots[slot - 1] = e
	else:
		j.res[str(to)] = int(j.res.get(str(to), 0)) + 1
		if tier > 1:
			j.tier = tier - 1
			if tier == SLEEP_SLOT:  # 蚀纹退到异痕：第 2 格（当时最终选定的那条）沉睡
				j.sleeping = j.slots[SLEEP_SLOT - 1]
				j.slots[SLEEP_SLOT - 1] = null
	j.n = n + 1
	return {"ok": ok, "from": tier, "to": int(j.tier), "rate": rate, "cost": cost, "pending": j.pending}


## 洗一条（3.6）：异构后，选一格，花异源，按这一格这一轮的洗牌堆出候选，写进待选；洗痕 +1。返回 {ok: pending} 或 {error}
static func wash(s: XState, actor_id: int, slot: int) -> Dictionary:
	var it = _check_common(s, actor_id)
	if it is Dictionary and it.has("error"):
		return it
	var j: Dictionary = it[FIELD]
	if int(j.tier) < MAX_TIER:
		return {"error": "异构后可重洗"}
	if slot < 1 or slot > SLOTS or not j.slots[slot - 1] is Dictionary:
		return {"error": "词条格不存在"}
	var cost := wash_cfg("cost", 40)
	if material_id() <= 0 or material_count(s) < cost:
		return {"error": "异源不足（需 %d）" % cost}
	var n := int(j.n)
	s.gain_item(material_id(), -cost)
	var cands := _draw(s, actor_id, j, slot)
	var tst := _stream(s, actor_id, n, "tone")
	var entries := []
	for k in cands:
		entries.append({"key": k, "tone": _tone(tst)})
	j.pending = {"kind": "wash", "slot": slot, "old": j.slots[slot - 1], "cands": entries}
	j.wash_marks = int(j.wash_marks) + 1
	j.n = n + 1
	return {"ok": j.pending}


## 从第 slot 格的洗牌堆抽这一次的候选（3.6）：
## - 轮开始（没有堆或本轮次数用完）：把这一格当时的合法池洗成一叠，本轮次数＝per_round；
## - 轮中：叠里删掉已经不合法的；新变合法、本轮还没出过的洗乱后，仅在不超过本轮剩余槽位（left×cands）的前提下随机插进剩下的叠里，
##   确保不把「整轮从头到尾都合法」的旧牌挤出本轮，塞不下的留待下一轮；
## - 先按叠的次序抽，叠空了从合法池里随便补；同一次的候选不重复。抽到的记进本轮 seen，本轮次数 -1。
## 各格的堆各走各的：洗这一格不碰别格的堆。
static func _draw(s: XState, actor_id: int, j: Dictionary, slot: int) -> Array:
	var n := int(j.n)
	var dst := _stream(s, actor_id, n, "deck")
	var kst := _stream(s, actor_id, n, "key")
	var pool := legal_pool(j, slot)
	var want := wash_cfg("cands", 3)
	var d = j.deck.get(str(slot))
	if not d is Dictionary or int(d.get("left", 0)) <= 0:
		var cards := pool.duplicate()
		_shuffle(cards, dst)
		d = {"left": wash_cfg("per_round", 3), "cards": cards, "seen": []}
		j.deck[str(slot)] = d
	else:
		var raw_cards: Array = d.get("cards") if d.get("cards") is Array else []
		var cards: Array = raw_cards.filter(func(k): return pool.has(k))
		if not d.get("seen") is Array:
			d["seen"] = []
		var seen: Array = d.seen
		var cap := int(d.get("left", 0)) * want
		var added := []
		for k in pool:
			if not cards.has(k) and not seen.has(k):
				added.append(k)
		_shuffle(added, dst)
		var room := maxi(0, cap - cards.size())
		for i in mini(room, added.size()):
			cards.insert(dst.next_index_mod(cards.size() + 1, "jinran_deck"), added[i])
		d.cards = cards
	var out := []
	while out.size() < want and not (d.cards as Array).is_empty():
		var k = d.cards.pop_front()
		if not out.has(k):
			out.append(k)
	while out.size() < want:
		var rest := pool.filter(func(k): return not out.has(k))
		if rest.is_empty():
			break
		out.append(_pick(rest, kst))
	for k in out:
		if not d.seen.has(k):
			d.seen.append(k)
	d.left = int(d.left) - 1
	return out


## 结算待选：index 0＝留旧的（二选一里是沉睡那条；洗一条里是本格原来那条），1… ＝第几个新候选。只结算一次。返回 {ok: 选中的} 或 {error}
static func choose(s: XState, actor_id: int, index: int) -> Dictionary:
	if not on(s):
		return {"error": "不可浸染"}
	var it = bound_item(s, actor_id)
	if it == null:
		return {"error": "无本命法宝"}
	var j := _norm(it[FIELD])
	var p = j.pending
	if not p is Dictionary:
		return {"error": "无待选词条"}
	var opts := [p.get("old")] + (p.get("cands", []) as Array)
	if index < 0 or index >= opts.size() or not opts[index] is Dictionary:
		return {"error": "选项无效"}
	j.slots[int(p.slot) - 1] = opts[index]
	j.pending = null
	return {"ok": opts[index]}


## 洗痕攒满：把这件任意一格从淡改浓（同名不换），洗痕清零（3.6）
static func spend_marks(s: XState, actor_id: int, slot: int) -> Dictionary:
	var it = _check_common(s, actor_id)
	if it is Dictionary and it.has("error"):
		return it
	var j: Dictionary = it[FIELD]
	if int(j.wash_marks) < wash_cfg("marks_need", 6):
		return {"error": "强化进度不足"}
	if slot < 1 or slot > SLOTS or not j.slots[slot - 1] is Dictionary:
		return {"error": "词条格不存在"}
	if str(j.slots[slot - 1].get("tone", "")) == "nong":
		return {"error": "已达上限"}
	j.slots[slot - 1].tone = "nong"
	j.wash_marks = 0
	return {"ok": j.slots[slot - 1]}


## 这一格这一轮还剩几次（界面「这一轮还剩 X 次」；没开过轮或本轮用完＝一整轮）
static func round_left(s: XState, actor_id: int, slot: int) -> int:
	var it = bound_item(s, actor_id)
	var d = state_of(it).get("deck", {}).get(str(slot)) if it != null else null
	var left := int(d.get("left", 0)) if d is Dictionary else 0
	return left if left > 0 else wash_cfg("per_round", 3)


# ---- J2 接线（T598；稿 3.2、4.1、4.5、4.6、第十节）----
# 调用点：XState.add_actor 末尾 after_join（新入队的人；XTianqi._gifting 时只记稍后绑）、XTianqi.on_join 末尾 bind_later、
# XTianqi.wear_left 末尾 retry_wear、XTianqiSave.after_load 里 after_load（队里每人 at_join＝false，只激活不换装）。
# 本命表在 jinran.json 的 benming：角色号 → {base 底本, up [强化件], forms [原地形态], pick [自选候选], side [副件]}。

## 稍后绑（模块 recruit() 里内层 add_actor 时记下，on_join 末尾绑）；只在内存，不存档（稿第十节）
static var _later: Array = []
## 要穿没穿上的（角色号 → [实例号]）：wear_left 按实例号重试；不存档
static var _retry: Dictionary = {}


## 本命表这一行；没有返回 {}
static func benming_row(actor_id: int) -> Dictionary:
	var t = data().get("benming", {})
	var r = t.get(str(actor_id)) if t is Dictionary else null
	return r if r is Dictionary else {}


## 这个人的合法本命底本（含强化件、原地形态、自选候选；副件不算）
static func legal_bases(actor_id: int) -> Array:
	var r := benming_row(actor_id)
	var out := []
	if r.has("base"):
		out.append(int(r.base))
	for k in ["up", "forms", "pick"]:
		for b in r.get(k, []):
			if not out.has(int(b)):
				out.append(int(b))
	return out


static func _is_legal(actor_id: int, item) -> bool:
	return item is Dictionary and str(item.get("kind", "")) == "armor" and legal_bases(actor_id).has(int(item.get("base", 0)))


static func _iid_num(item: Dictionary) -> int:
	var t := str(item.get("instanceId", ""))
	return int(t.get_slice(":", 1)) if t.contains(":") else int(t)


## 背包里的合法件，等级高的先、同级实例号小的先（3.2 第 2 步②）；已带 jinran 的（别人的或残留）不要
static func _bag_legal(s: XState, actor_id: int, bases: Array = []) -> Array:
	var use := bases if not bases.is_empty() else legal_bases(actor_id)
	var out: Array = s.gear.filter(func(e): return e is Dictionary and str(e.get("kind", "")) == "armor" \
		and use.has(int(e.get("base", 0))) and not e.get(FIELD) is Dictionary and str(e.get("instanceId", "")) != "")
	out.sort_custom(func(a, b):
		var la := XMagicWeapon.level_of(a)
		var lb := XMagicWeapon.level_of(b)
		return la > lb if la != lb else _iid_num(a) < _iid_num(b))
	return out


static func _worn_legal(s: XState, actor_id: int, bases: Array = []) -> Variant:
	var use := bases if not bases.is_empty() else legal_bases(actor_id)
	for e in s.actor(actor_id).raw_equip_list():
		if e is Dictionary and str(e.get("kind", "")) == "armor" and use.has(int(e.get("base", 0))) \
				and not e.get(FIELD) is Dictionary and str(e.get("instanceId", "")) != "":
			return e
	return null


static func _is_worn(s: XState, actor_id: int, item) -> bool:
	return s.actor(actor_id).raw_equip_list().any(func(e): return is_same(e, item))


static func _has_armor_base(s: XState, base: int) -> bool:
	for e in _owned(s):
		if str(e.get("kind", "")) == "armor" and int(e.get("base", 0)) == base:
			return true
	for w in s.warehouses.values():
		if not w is Dictionary or not w.get("items") is Dictionary:
			continue
		for e in w.items.get("armor", []):
			if e is Dictionary and str(e.get("kind", "")) == "armor" and int(e.get("base", 0)) == base:
				return true
	return false


## 记过的本命实例还在不在：先按持久身份恢复重编号绑定；在背包、身上（含离队的人）返回那件；存进普通方桌仓库或带本档星级仓库凭条的返回 true（还算有，不另绑）；没了返回 null
static func _bound_alive(s: XState, actor_id: int) -> Variant:
	_recover_bound_for(s, actor_id)
	var it = bound_item(s, actor_id)
	if it != null:
		return it
	var b = XTianqiSave.peek(s, SECTION)
	var iid := str(b.get("bound", {}).get(str(actor_id), "")) if b is Dictionary and b.get("bound") is Dictionary else ""
	if _find_warehouse_by_iid(s, iid) != null or _has_wh_receipt(s, actor_id):
		return true
	return null


## 穿上（背包里的 item）；穿不上登记重试，返回穿没穿上
static func _wear(s: XState, actor_id: int, item: Dictionary) -> bool:
	if _is_worn(s, actor_id, item):
		return true
	if s.gear.any(func(e): return is_same(e, item)) and XTianqi._wear_items(s, s.actor(actor_id), [item]).is_empty():
		_retry_drop(actor_id, str(item.get("instanceId", "")))
		return true
	var l: Array = _retry.get(actor_id, [])
	if not l.has(str(item.get("instanceId", ""))):
		l.append(str(item.get("instanceId", "")))
	_retry[actor_id] = l
	return false


static func _retry_drop(actor_id: int, iid: String) -> void:
	var l: Array = _retry.get(actor_id, [])
	l.erase(iid)
	if l.is_empty():
		_retry.erase(actor_id)
	else:
		_retry[actor_id] = l


## 给铁匠升阶（XTianqiJinranForge，T839）用：按来源键生成一件本命表里的底本，返回新实例（失败为空表）
static func make_for(s: XState, actor_id: int, base: int, key: String) -> Dictionary:
	return _make(s, actor_id, base, key)


## 按本命表生成一件（来源键 jinran|角色号，存档派生、读档不变；副件 jinran|角色号|底本），返回新实例
static func _make(s: XState, actor_id: int, base: int, key := "") -> Dictionary:
	var before := s.gear.size()
	s.gain_gear("armor", base, 1, key if key != "" else "jinran|%d" % actor_id)
	for i in range(s.gear.size() - 1, before - 1, -1):
		var e = s.gear[i]
		if e is Dictionary and str(e.get("kind", "")) == "armor" and int(e.get("base", 0)) == base:
			return e
	return {}


## 要不要让玩家自选（表里是 pick 且还没有本命；无论身上或背包已有合法旧件，首次都先等玩家选）；返回候选底本，不要返回 []（D300：艾坤 12 选 1、小明 9 选 1）
static func pick_options(s: XState, actor_id: int) -> Array:
	if not on(s) or not s.party.has(actor_id):
		return []
	var r := benming_row(actor_id)
	if not r.has("pick") or _bound_alive(s, actor_id) != null:
		return []
	return (r.pick as Array).map(func(b): return int(b))


## 自选定本命（J5 界面调）：优先原地绑定身上已穿的所选底本实例，再查所选底本的背包候选，没有才生成；激活后穿上（已穿则不动，穿不上登记重试）
static func pick(s: XState, actor_id: int, base: int) -> Dictionary:
	if not pick_options(s, actor_id).has(base):
		return {"error": "不可选择"}
	var worn = _worn_legal(s, actor_id, [base])
	var item: Dictionary
	if worn is Dictionary:
		item = worn
	else:
		var have := _bag_legal(s, actor_id, [base])
		item = have[0] if not have.is_empty() else _make(s, actor_id, base)
	if item.is_empty():
		return {"error": "生成失败"}
	var r := activate(s, actor_id, item)
	if r.has("error"):
		return r
	_wear(s, actor_id, item)
	return {"ok": item}


## 唯一入口（3.2）：幂等。返回 {state: off／bound／pick／none, item}
static func ensure_bound(s: XState, actor_id: int, at_join: bool) -> Dictionary:
	if not on(s) or benming_row(actor_id).is_empty():
		return {"state": "off" if not on(s) else "none"}
	var row := benming_row(actor_id)
	# 1. 已有本命
	var alive = _bound_alive(s, actor_id)
	if alive is Dictionary:
		_sync_up(s, actor_id)
		alive = bound_item(s, actor_id)
		if at_join and not _is_worn(s, actor_id, alive):
			_wear(s, actor_id, alive)
		_ensure_side(s, actor_id, at_join)
		return {"state": "bound", "item": alive}
	if alive != null:
		_sync_up(s, actor_id)
		var moved = bound_item(s, actor_id)
		_ensure_side(s, actor_id, at_join)
		return {"state": "bound", "item": moved}  # 存在仓库里：身上穿着强化件时已搬过去；否则仍算有，不另绑
	# 2. 自选角色未绑定：无论合法旧件穿在身上还是在背包，首次都先进入待选（D300／J0）
	if row.has("pick"):
		_ensure_side(s, actor_id, at_join)
		return {"state": "pick", "item": null}
	# 3. 已有实例原地激活：① 身上穿着的合法件 ② 背包里的（等级高先、同级实例号小先）
	var item = _worn_legal(s, actor_id)
	if item == null:
		var bag := _bag_legal(s, actor_id)
		item = bag[0] if not bag.is_empty() else null
	# 4. 一件都没有：照表生成
	if item == null:
		item = _make(s, actor_id, int(row.get("base", 0)))
		if item.is_empty():
			return {"state": "none"}
	var r := activate(s, actor_id, item)
	if r.has("error"):
		return {"state": "none", "error": r.error}
	if at_join:
		_wear(s, actor_id, item)
	_ensure_side(s, actor_id, at_join)
	return {"state": "bound", "item": item}


## 副件一次性发放（D300 西西卡：带土的面具不是本命；独立于本命是否刚生成，记在 flags.tianqi.jinran.side_got）：
## - 已记过发放（含卖出、重入队）不再发；
## - 已有普通副件（身上／背包／仓库）直接复用并记发放，不重复生成；
## - 都没有时生成一件并记发放：at_join（正常首招）并穿，迁移（at_join＝false）补进背包、保留玩家旧装备。
static func _ensure_side(s: XState, actor_id: int, at_join: bool) -> void:
	var sides: Array = benming_row(actor_id).get("side", [])
	if sides.is_empty():
		return
	var d := book(s)
	if not d.get("side_got") is Array:
		d["side_got"] = []
	var got: Array = d.side_got
	var a := s.actor(actor_id)
	for b in sides:
		var base := int(b)
		var key := "%d:%d" % [actor_id, base]
		if got.has(key):
			continue
		if a.raw_equip_list().any(func(e): return str(e.get("kind", "")) == "armor" and int(e.get("base", 0)) == base):
			got.append(key)
			continue
		var have := s.gear.filter(func(e): return e is Dictionary and str(e.get("kind", "")) == "armor" and int(e.get("base", 0)) == base)
		if not have.is_empty():
			have.sort_custom(func(x, y):
				var lx := XMagicWeapon.level_of(x)
				var ly := XMagicWeapon.level_of(y)
				return lx > ly if lx != ly else _iid_num(x) < _iid_num(y))
			got.append(key)
			if at_join:
				_wear(s, actor_id, have[0])
			continue
		if _has_armor_base(s, base):
			got.append(key)
			continue
		var it := _make(s, actor_id, base, "jinran|%d|%d" % [actor_id, base])
		if not it.is_empty():
			got.append(key)
			if at_join:
				_wear(s, actor_id, it)


## 换装完成钩子（XEquipment.change 末尾）：四组表内的基础件→对应强化件，成功换上当场整份搬本命（move_to；支持基础件在普通方桌仓库）
static func on_equip_changed(s: XState, a: XActor, slot: int) -> void:
	if not on(s) or a == null or slot < 0 or slot >= a.equips.size():
		return
	var worn = a.equips[slot]
	if not worn is Dictionary or str(worn.get("kind", "")) != "armor" or worn.get(FIELD) is Dictionary:
		return
	var row := benming_row(a.actor_id)
	var up: Array = (row.get("up", []) as Array).map(func(b): return int(b))
	if up.is_empty() or not up.has(int(worn.get("base", 0))):
		return
	var cur = _bound_source(s, a.actor_id)
	if cur == null or int(cur.get("base", 0)) != int(row.get("base", 0)):
		return
	if move_to(s, a.actor_id, worn).has("ok"):
		XActor.read_touch()


## 强化换件恢复路径（旧档读档／重入队兜底）：本命是表内基础件（含存于普通方桌仓库）、身上穿着对应强化件（up）时整份搬过去（move_to）
static func _sync_up(s: XState, actor_id: int) -> void:
	var row := benming_row(actor_id)
	var up: Array = (row.get("up", []) as Array).map(func(b): return int(b))  # 表读回来是浮点，Array.has 分类型
	var cur = _bound_source(s, actor_id)
	if up.is_empty() or cur == null or int(cur.get("base", 0)) != int(row.get("base", 0)):
		return
	for e in s.actor(actor_id).raw_equip_list():
		if str(e.get("kind", "")) == "armor" and up.has(int(e.get("base", 0))) and not e.get(FIELD) is Dictionary:
			if move_to(s, actor_id, e).has("ok"):
				XActor.read_touch()
			return


## XState.add_actor 末尾（新入队的人）：模块 recruit() 里的内层入队（XTianqi._gifting）只记下，等 on_join 发完货再绑
static func after_join(s: XState, actor_id: int) -> void:
	if not on(s):
		return
	if XTianqi._gifting:
		if not _later.has(actor_id):
			_later.append(actor_id)
		return
	ensure_bound(s, actor_id, true)


## XTianqi.on_join 末尾：稍后绑名单里的人现在绑
static func bind_later(s: XState) -> void:
	var l := _later.duplicate()
	_later.clear()
	for id in l:
		if s.party.has(int(id)):
			ensure_bound(s, int(id), true)


## XTianqi.wear_left 末尾：按 bound 实例号重试穿本命（和副件）
static func retry_wear(s: XState, actor_id: int) -> void:
	var l: Array = _retry.get(actor_id, [])
	if l.is_empty() or not on(s) or not s.party.has(actor_id):
		return
	for iid in l.duplicate():
		var it = null
		for e in s.gear:
			if e is Dictionary and str(e.get("instanceId", "")) == str(iid):
				it = e
				break
		if it == null:
			_retry_drop(actor_id, str(iid))
		else:
			_wear(s, actor_id, it)


## XTianqiSave.after_load：旧档、开关关→开，先按持久身份修复所有已绑角色的失联绑定，再对队里每人只激活不换装（at_join＝false），幂等
static func after_load(s: XState) -> void:
	_later.clear()
	_retry.clear()
	if not on(s):
		return
	_reconcile_bounds(s)
	for id in s.party:
		ensure_bound(s, int(id), false)


## fabao_param 用（4.1 C 案）：本命按品阶在原品质百分数上乘倍率；不是本命、开关关返回原值
static func item_coef_pct(item: Dictionary, orig_pct: int, s: XState = null) -> int:
	if not is_benming(s if s != null else XState.current, item):
		return orig_pct
	return coef_pct(orig_pct, clampi(int(item[FIELD].get("tier", 1)), 1, MAX_TIER))


## 门面 _fill（XTianqiSave）：flags.tianqi.jinran 缺键补默认，只补不改
static func fill(d) -> void:
	if not d is Dictionary:
		return
	if not d.get("bound") is Dictionary:
		d["bound"] = {}
	if not d.get("got") is Array:
		d["got"] = []


# ---- J4：异源物品与材料发放（定稿 8.1／J0 第五节；只管启封档，西游档零改动） ----

## XDB.rec 表外物品：仅天启篇存档（XTianqi.active）可见，西游档返回 false
static func has_new(table_name: String, id: int) -> bool:
	if table_name != "Items" or id <= 0:
		return false
	var mid := int(data().get("material_item", 0))
	return mid > 0 and id == mid and XState.current != null and XTianqi.active(XState.current)


## 表外物品「异源」（3401）：price=0 不可买卖、非消耗、不可在物品页直接使用
static func new_rec(id: int, base_table: Array) -> Dictionary:
	if not has_new("Items", id):
		return {}
	if not _material_rec.is_empty() and int(_material_rec.get("id", 0)) == id:
		return _material_rec
	var tpl: Dictionary = base_table[MATERIAL_TEMPLATE] if MATERIAL_TEMPLATE < base_table.size() and base_table[MATERIAL_TEMPLATE] is Dictionary else {}
	var out: Dictionary = tpl.duplicate(true)
	out["id"] = id
	out["name"] = MATERIAL_NAME
	out["description"] = MATERIAL_DESC
	out["price"] = 0
	out["itypeId"] = 1
	out["consumable"] = false
	out["occasion"] = 3
	out["note"] = "<Not Independent Item>\n<quality:4>\n<ici:4>"
	out["meta"] = {"Not Independent Item": true, "quality": "4", "ici": "4"}
	_material_rec = out
	return out


static func _sources() -> Dictionary:
	var v = data().get("sources")
	return v if v is Dictionary else {}


## 按层取普通战斗每场异源掉落千分数（1～10／11～20／21 及以上；<=0 为 0）
static func battle_permille(floor_no: int) -> int:
	if floor_no <= 0:
		return 0
	var arr: Array = _sources().get("battle_permille", [8, 21, 42])
	if arr.size() < 3:
		return 0
	if floor_no <= 10:
		return int(arr[0])
	if floor_no <= 20:
		return int(arr[1])
	return int(arr[2])


## 副本首领每趟异源千分期望：同层普通战斗 × 副本档位倍数（1 普通／2 冒险／3 勇士／4 王者）
static func dungeon_permille(floor_no: int, tier: int) -> int:
	var base := battle_permille(floor_no)
	if base <= 0:
		return 0
	var mults: Array = _sources().get("dungeon_mult", [4, 6, 8, 10])
	if mults.is_empty():
		return 0
	var idx := clampi(tier - 1, 0, mults.size() - 1)
	return base * int(mults[idx])


## 1～30 层守层者（含替身 STAND_IN_GUARDIANS）层号；不是或 31+ 返回 0
static func guardian_floor_1_30(troop_id: int) -> int:
	if troop_id <= 0:
		return 0
	var f := int(XZhenqi.GUARDIANS.get(troop_id, 0))
	if f == 0:
		f = int(XZhenqi.STAND_IN_GUARDIANS.get(troop_id, 0))
	return f if f >= 1 and f <= 30 else 0


## 31～33 层守层者层号（467／468／469）；不是返回 0
static func guardian_floor_31_33(troop_id: int) -> int:
	var f := int(XZhenqi.GUARDIANS.get(troop_id, 0))
	return f if f >= 31 and f <= 33 else 0


## 1～30 层守层者首胜应发量（含 10／20／30 节点另给）
static func guardian_first_amount(floor_no: int) -> int:
	if floor_no < 1 or floor_no > 30:
		return 0
	var arr: Array = _sources().get("guardian_first", [2, 4, 6])
	if arr.size() < 3:
		return 0
	var base := int(arr[0]) if floor_no <= 10 else (int(arr[1]) if floor_no <= 20 else int(arr[2]))
	var ms = _sources().get("guardian_milestones", {})
	var extra := int((ms as Dictionary).get(str(floor_no), 0)) if ms is Dictionary else 0
	return base + extra


## 只读查首胜去重表（走 peek，不新建 flags.tianqi.jinran 分区）
static func has_got(s: XState, key: String) -> bool:
	if s == null or not XTianqi.active(s) or key == "":
		return false
	var b = XTianqiSave.peek(s, SECTION)
	if not b is Dictionary or not b.get("got") is Array:
		return false
	return (b.got as Array).has(key)


static func _mark_got(s: XState, key: String) -> void:
	if key == "" or not on(s):
		return
	var d := book(s)
	if not (d.got as Array).has(key):
		d.got.append(key)


static func _roll_permille(permille: int, next_fn: Callable) -> int:
	if permille <= 0:
		return 0
	var base := permille / 1000
	var rem := permille % 1000
	if rem == 0:
		return base
	var r := int(drop_roll_tape.pop_front()) if not drop_roll_tape.is_empty() else int(next_fn.call())
	return base + (1 if r < rem else 0)


## XBattleLogic.rewards 调（一场缓存一次，不落盘，仅胜利 grant 时实发并 commit_battle）：
## - 1～30 层守层者（含替身）：同时校验持久 got（g:层）与 var20 <= 层；再战（含牢妲 EV062）不发首胜量、也不落回普通战斗；
## - 31～33 层守层者与 34～36 层（鸿钧／影子／骑士）：留给 XTianqiRewards 结算，不在这里重复掷；
## - 副本首领战（副本内且敌群含 Boss）：留给 XDungeon.boss_reward 结算，不在这里重复掷；
## - 其余普通战斗（挂机与手打一致）：按 XTianqiDrop.floor_of(s) 取层，不吃难度倍率与掉率加成、不被屏蔽。
static func battle_drops(logic) -> Array:
	if logic == null or not on(logic.state):
		return []
	var mid := material_id()
	if mid <= 0:
		return []
	if logic.has_meta("tianqi_jinran_drops"):
		var cached = logic.get_meta("tianqi_jinran_drops")
		if cached is Dictionary and int(cached.get("troop", -1)) == int(logic.troop_id) and cached.get("rng") == logic.random:
			return (cached.drops as Array).duplicate(true)
	var out := []
	var s: XState = logic.state
	var trial: bool = logic.enemies.any(func(e): return e.zq_trial_loot) or XTianqiGojoTrial.no_rewards(logic)
	var has_visible: bool = logic.enemies.any(func(e): return not e.hidden)
	var summit_fight: bool = XTianqiSummit.last_was_hongjun() or logic.enemies.any(func(e): return not e.horseman.is_empty())
	if not trial and has_visible and not summit_fight and guardian_floor_31_33(int(logic.troop_id)) == 0:
		var gf := guardian_floor_1_30(int(logic.troop_id))
		if gf > 0:
			var key := "g:%d" % gf
			if not has_got(s, key) and int(s.variable(20)) <= gf:
				var amt := guardian_first_amount(gf)
				for i in amt:
					var row := {"kind": 1, "id": mid, "jinran": true}
					if i == 0:
						row["jinran_got"] = key
					out.append(row)
		elif not (XDungeon.inside(s) and logic.enemies.any(func(e): return XTianqiCombat.boss_or(e, XEnemy.boss_id(int(e.enemy_id))))):
			var floor_no := XTianqiDrop.floor_of(s)
			var pm := battle_permille(floor_no)
			var cnt := _roll_permille(pm, func():
				var st: XRandomStream = logic.random.reward_for("tianqi_jinran") if logic.random != null else \
					XTianqiRandom.save_stream(s, "jinran|battle|" + XTianqiRandom.battle_key(s, int(logic.troop_id)))
				return st.next_index_mod(1000, "jinran_battle"))
			for i in cnt:
				out.append({"kind": 1, "id": mid, "jinran": true})
	logic.set_meta("tianqi_jinran_drops", {"troop": int(logic.troop_id), "rng": logic.random, "drops": out})
	return out.duplicate(true)


## XBattleLogic.grant 调（只在胜利结算提交一次）：把本场首胜去重键写进 flags.tianqi.jinran.got
static func commit_battle(logic, rewards: Dictionary) -> void:
	if logic == null or not on(logic.state):
		return
	for d in rewards.get("drops", []):
		if d is Dictionary and str(d.get("jinran_got", "")) != "":
			_mark_got(logic.state, str(d.jinran_got))


## XDungeon.boss_reward 调（每场胜限一次）：按副本楼层与所选档位（1～4）掷异源，不吃难度倍率与掉率加成
static func grant_dungeon_boss(s: XState, floor_no: int, tier: int, troop_id := 0, mastery_n := 0) -> int:
	if not on(s):
		return 0
	var mid := material_id()
	if mid <= 0:
		return 0
	var pm := dungeon_permille(floor_no, tier)
	var cnt := _roll_permille(pm, func():
		return XTianqiRandom.save_stream(s, "jinran|dungeon|%d|%d" % [troop_id, mastery_n]).next_index_mod(1000, "jinran_dungeon") \
			if troop_id > 0 else s.world_random().next_index_mod(1000, "jinran_dungeon"))
	if cnt > 0:
		s.gain_item(mid, cnt)
	return cnt


## XTianqiRewards.after_map_battle 调（仅胜利）：31～33 层守层者首胜（排除 34 层鸿钧借 469），持久 got 与 var20 双检
static func grant_guardian_31_33(s: XState, troop_id: int) -> int:
	if not on(s) or XTianqiSummit.last_was_hongjun():
		return 0
	var f := guardian_floor_31_33(troop_id)
	if f == 0:
		return 0
	var key := "g:%d" % f
	if has_got(s, key) or int(s.variable(20)) > f:
		return 0
	var mid := material_id()
	var amt := int(_sources().get("guardian_31_33", 8))
	if mid <= 0 or amt <= 0:
		return 0
	_mark_got(s, key)
	s.gain_item(mid, amt)
	return amt


## XTianqiRewards.after_hongjun／after_shadow／after_final 调（仅胜利）：
## 34～36 层首胜每层 10（来源键 jinran|summit|层，只一次）；大厅再挑战每场 6
static func grant_summit(s: XState, floor_no: int, rechallenge: bool) -> int:
	if not on(s) or floor_no < 34 or floor_no > 36:
		return 0
	var mid := material_id()
	if mid <= 0:
		return 0
	if rechallenge:
		var rep := int(_sources().get("summit_repeat", 6))
		if rep > 0:
			s.gain_item(mid, rep)
		return rep
	var key := "jinran|summit|%d" % floor_no
	if has_got(s, key):
		return 0
	var first := int(_sources().get("summit_first", 10))
	if first <= 0:
		return 0
	_mark_got(s, key)
	s.gain_item(mid, first)
	return first


## XTreasureMap._dig 调：启封且浸染开启时返回异源物品号（加入物品候选池），否则 0（西游档零改动）
static func treasure_item_id(s: XState) -> int:
	if not on(s):
		return 0
	return material_id()


## XTreasureMap._dig 调：宝点掷中异源时按 v 确定 1～3 个（无额外随机，读档一致）
static func treasure_amount(s: XState, v: int) -> int:
	if not on(s):
		return 0
	var r: Array = _sources().get("treasure_range", [1, 3])
	if r.size() < 2:
		return 1
	var lo := maxi(1, int(r[0]))
	var hi := maxi(lo, int(r[1]))
	return lo + (absi(int(v / 80)) % (hi - lo + 1))
