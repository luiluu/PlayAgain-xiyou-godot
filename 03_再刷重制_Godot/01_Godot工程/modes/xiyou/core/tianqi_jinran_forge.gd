class_name XTianqiJinranForge
extends RefCounted
## 【cc·天启篇·未经审查】本命铁匠升阶（T839，D472；启封掉率 v0.3：奈叶 30 层后铁匠升阶，材料走养成线）。表 jinran.json 的 forge 段。
## 奈叶入队只给基础件 旭日之心 4572，强化件 4574 全库没有来源；这里在兑换大厅 Map132 铁匠（EV12）开口时多一层选单：
## 「看看法宝」（铁匠原来的店）／「旭日之心升阶」／「离开」。强化件不上架。
## 升阶＝一次提交：查条件（启封且浸染开着、打过 floor 层、本命是 from 底本且在身上或背包、异源够）→ 按来源键生成 to →
## 法宝等级与经验照抄、宝珠按原孔位镶到新件、出售锁定照旧 → XTianqiJinran.move_to 整份搬本命（品阶、残留、词条、待选、洗痕都在 jinran 里一起搬）→ 原来穿着就换上新件 →
## 扣异源并拿掉旧件。孔数取旧件和新件里多的那个（不超过部位上限），宝珠正常都跟得过去；旧件孔数超过上限这类异常档，多出来的宝珠退回背包。西游档、开关关时 intercepts 为假，铁匠照原样。

const MAP := 132
const EVENT_ID := 12
const FACE := ["Package2", 1]
const WHO := "炼器师"
const SHOP := "看看法宝"
const LEAVE := "离开"


static func rows() -> Dictionary:
	var f = XTianqiJinran.data().get("forge", {})
	return f if f is Dictionary else {}


static func row(actor_id: int) -> Dictionary:
	var r = rows().get(str(actor_id))
	return r if r is Dictionary else {}


## 这个人能不能在铁匠这儿看到升阶项（本命是基础件就列；能不能做由 check 说）
static func offers(s: XState) -> Array:
	var out := []
	if not XTianqiJinran.on(s):
		return out
	var ids := rows().keys().filter(func(k): return not str(k).begins_with("_"))
	ids.sort_custom(func(a, b): return int(a) < int(b))
	for k in ids:
		var it = XTianqiJinran._bound_source(s, int(k))
		if it is Dictionary and int(it.get("base", 0)) == int(row(int(k)).get("from", 0)):
			out.append(int(k))
	return out


static func intercepts(s, map_id: int, event_id: int) -> bool:
	return map_id == MAP and event_id == EVENT_ID and s is XState and (not offers(s).is_empty() or XTianqiFukongForge.offered(s))


## 启封铁匠的所有旧商店页也走此过滤，包括旧档已开启高难度商店页或升阶后没有选单时。
static func shop_goods(s, map_id: int, event_id: int, goods: Array) -> Array:
	if map_id != MAP or event_id != EVENT_ID or not XTianqiJinran.on(s):
		return goods
	var forge_only := rows().values().map(func(r): return int(r.to))
	return goods.filter(func(g): return int(g[0]) != 2 or not forge_only.has(int(g[1])))


static func label(actor_id: int) -> String:
	var a := XDB.rec("Armors", int(row(actor_id).get("from", 0)))
	return "%s升阶" % str(a.get("name", "本命法宝"))


static func _can_replace(s: XState, a: XActor, slot: int, item: Dictionary) -> bool:
	return XEquipment.can_change(a, slot) and XEquipment.fits(a, slot, item) \
		and XAlienation.can_change(s, a, slot, item) and not XEquipment.dual_blocked(a, slot, item)


## 能做返回 {}；不能做返回 {error}
static func check(s: XState, actor_id: int) -> Dictionary:
	var r := row(actor_id)
	if not XTianqiJinran.on(s) or r.is_empty() or not s.party.has(actor_id):
		return {"error": "现在不能升阶"}
	var it = XTianqiJinran._bound_source(s, actor_id)
	if not it is Dictionary or int(it.get("base", 0)) != int(r.from):
		return {"error": "没有可升阶的本命法宝"}
	if XTianqiJinran.bound_item(s, actor_id) == null:
		return {"error": "先把法宝从仓库取出来"}
	if XTianqi.cleared_floors(s) < int(r.floor):
		return {"error": "打过 %d 层再来" % int(r.floor)}
	var a := s.actor(actor_id)
	var template := XGear.template("armor", int(r.to))
	var level := int(template.get("meta", {}).get("req_level", 0))
	if a.level < level:
		return {"error": "%d 级以后再来" % level}
	var slot := a.equips.find_custom(func(e): return is_same(e, it))
	if slot >= 0 and not _can_replace(s, a, slot, template):
		return {"error": "当前不能换下这件法宝"}
	if XTianqiJinran.material_id() <= 0 or XTianqiJinran.material_count(s) < int(r.cost):
		return {"error": "异源不足（要 %d）" % int(r.cost)}
	return {}


## 新件的孔比旧件少时照旧件补齐，不超过这个部位的上限
static func _carry_slots(old: Dictionary, neu: Dictionary) -> void:
	XOrbs.ensure(neu)
	var had := XOrbs.slots(old)
	for i in range(XOrbs.slots(neu).size(), mini(had.size(), XOrbs.max_sockets(neu))):
		neu.augmentSlots.append(had[i])
	XOrbs.ensure(neu)


## 旧件的宝珠按原孔位镶到新件（孔还在、孔型相同、能镶），返回装不下的宝珠 {物品号: 件数}。只写新件，旧件和背包都不动，升阶失败时丢掉新件即可
static func _carry_gems(old: Dictionary, neu: Dictionary) -> Dictionary:
	var back := {}
	for i in (old.get("augmentSlotItems", []) as Array).size():
		var gem := XOrbs.gem_in_slot(old, i)
		if gem.is_empty():
			continue
		if XOrbs.valid_slot(neu, i) and _slot_type(neu, i) == _slot_type(old, i) and XOrbs.can_attach(neu, gem, i):
			XOrbs.install_to_slot(neu, gem, i)
		else:
			back[int(gem.id)] = int(back.get(int(gem.id), 0)) + 1
	return back


static func _slot_type(item: Dictionary, i: int) -> String:
	var list := XOrbs.slots(item)
	return str(list[i]).to_upper().strip_edges() if i < list.size() else ""


## 升阶（一次提交）。返回 {ok: 新件, gems_back: 退回背包的宝珠件数} 或 {error}；失败时材料、旧件、宝珠都不动
static func upgrade(s: XState, actor_id: int) -> Dictionary:
	var bad := check(s, actor_id)
	if not bad.is_empty():
		return bad
	var r := row(actor_id)
	var old: Dictionary = XTianqiJinran.bound_item(s, actor_id)
	var neu := XTianqiJinran.make_for(s, actor_id, int(r.to), "jinran|%d|forge" % actor_id)
	if neu.is_empty():
		return {"error": "打造失败"}
	for k in ["level", "exp"]:
		if old.has(k):
			neu[k] = old[k]
	# 宝珠先镶好再换装：换上时生命、法力上限不会先掉一截
	_carry_slots(old, neu)
	var back := _carry_gems(old, neu)
	if not XGearSpend.room_for(s, back):
		s.lose_gear(neu, false)
		return {"error": "背包放不下拆下来的宝珠"}
	if XItemMarks.is_locked(s, old) and not XItemMarks.is_locked(s, neu):
		XItemMarks.toggle_lock(s, neu)
	var a := s.actor(actor_id)
	var slot := a.equips.find_custom(func(e): return is_same(e, old))
	# 身上换装走现有强化换件钩子。背包件直接搬本命，不更改穿着。
	var moved: Dictionary
	if slot >= 0:
		if not XEquipment.change(s, a, slot, neu):
			s.lose_gear(neu, false)
			return {"error": "当前不能换下这件法宝"}
		moved = {"ok": neu} if is_same(XTianqiJinran.bound_item(s, actor_id), neu) else XTianqiJinran.move_to(s, actor_id, neu)
	else:
		moved = XTianqiJinran.move_to(s, actor_id, neu)
	if moved.has("error"):
		if slot >= 0:
			XEquipment.change(s, a, slot, old)
		s.lose_gear(neu, false)
		return moved
	var gems_back := XGearSpend.give_back(s, back)
	s.gain_item(XTianqiJinran.material_id(), -int(r.cost))
	s.lose_gear(old, false)
	XActor.read_touch()
	a.refresh_passive()
	return {"ok": neu, "gems_back": gems_back}


## 铁匠开口：先选；选店照原页跑
static func run(host, s: XState, e) -> void:
	var ids := offers(s)
	var labels: Array = [SHOP]
	for id in ids:
		labels.append(label(id))
	var core := XTianqiFukongForge.offered(s)  # T920 芙空的天赫龙核：选路升阶，另走一套
	if core:
		labels.append(XTianqiFukongForge.LABEL)
	labels.append(LEAVE)
	var i: int = await host.show_text_with_choices(str(FACE[0]), int(FACE[1]), ["\\n<%s>要买法宝，还是给本命法宝升阶？" % WHO], labels, labels.size() - 1)
	if i == 0:
		await XTianqiHall._run_list(host, EVENT_ID, e.command_list())
		return
	if core and i == ids.size() + 1:
		await XTianqiFukongForge.run(host, s)
		return
	if i < 1 or i > ids.size():
		return
	var id: int = ids[i - 1]
	var r := row(id)
	var to_name := str(XDB.rec("Armors", int(r.to)).get("name", ""))
	var bad := check(s, id)
	if not bad.is_empty():
		await host.show_text(str(FACE[0]), int(FACE[1]), ["\\n<%s>%s。" % [WHO, str(bad.error)]])
		return
	var ask := ["\\n<%s>花 %d 个异源，升成%s。" % [WHO, int(r.cost), to_name], "品阶、词条、法宝等级和锁定都留着。", "宝珠孔不会变少，宝珠跟着换过去。"]
	var yes: int = await host.show_text_with_choices(str(FACE[0]), int(FACE[1]), ask, ["升阶", "算了"], 1)
	if yes != 0:
		return
	var res := upgrade(s, id)
	var said := ["\\n<%s>%s" % [WHO, ("成了，拿好。" if res.has("ok") else str(res.get("error", "")) + "。")]]
	if int(res.get("gems_back", 0)) > 0:
		said.append("新法宝装不下的 %d 颗宝珠，退回背包了。" % int(res.gems_back))
	await host.show_text(str(FACE[0]), int(FACE[1]), said)
