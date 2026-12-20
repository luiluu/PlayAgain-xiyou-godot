class_name XTianqiJinranForge
extends RefCounted
## 【cc·天启篇·未经审查】本命铁匠升阶（T839，D472；启封掉率 v0.3：奈叶 30 层后铁匠升阶，材料走养成线）。表 jinran.json 的 forge 段。
## 奈叶入队只给基础件 旭日之心 4572，强化件 4574 全库没有来源；这里在兑换大厅 Map132 铁匠（EV12）开口时多一层选单：
## 「看看法宝」（铁匠原来的店）／「旭日之心升阶」／「离开」。强化件不上架。
## 升阶＝一次提交：查条件（启封且浸染开着、打过 floor 层、本命是 from 底本且在身上或背包、异源够）→ 按来源键生成 to →
## 法宝等级与经验照抄 → XTianqiJinran.move_to 整份搬本命（品阶、残留、词条、待选、洗痕都在 jinran 里一起搬）→ 原来穿着就换上新件 →
## 扣异源并拿掉旧件。西游档、开关关时 intercepts 为假，铁匠照原样。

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
	return map_id == MAP and event_id == EVENT_ID and s is XState and not offers(s).is_empty()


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


## 升阶（一次提交）。返回 {ok: 新件} 或 {error}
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
		s.lose_gear(neu, false)
		return moved
	s.gain_item(XTianqiJinran.material_id(), -int(r.cost))
	s.lose_gear(old, false)
	XActor.read_touch()
	a.refresh_passive()
	return {"ok": neu}


## 铁匠开口：先选；选店照原页跑
static func run(host, s: XState, e) -> void:
	var ids := offers(s)
	var labels: Array = [SHOP]
	for id in ids:
		labels.append(label(id))
	labels.append(LEAVE)
	var i: int = await host.show_text_with_choices(str(FACE[0]), int(FACE[1]), ["\\n<%s>要买法宝，还是给本命法宝升阶？" % WHO], labels, labels.size() - 1)
	if i == 0:
		await XTianqiHall._run_list(host, EVENT_ID, e.command_list())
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
	var ask := "\\n<%s>花 %d 个异源，升成%s。\\n品阶、词条和法宝等级都留着。" % [WHO, int(r.cost), to_name]
	var yes: int = await host.show_text_with_choices(str(FACE[0]), int(FACE[1]), [ask], ["升阶", "算了"], 1)
	if yes != 0:
		return
	var res := upgrade(s, id)
	var line := "\\n<%s>%s" % [WHO, ("成了，拿好。" if res.has("ok") else str(res.get("error", "")) + "。")]
	await host.show_text(str(FACE[0]), int(FACE[1]), [line])
