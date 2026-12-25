class_name XTianqiFukongForge
extends RefCounted
## 【cc·天启篇·T920·未经审查】芙空的天赫龙核在铁匠处升阶：选路、条件、一次结算，和进阶页的指路。
## 依据：私密仓《天启篇_芙空与咩咩子_进阶与解锁_v0.2》2.2、第五节、第六节卡三；文字照《T930_新稿文字统一》第三节。
## - 入口在兑换大厅 Map132 铁匠（XTianqiJinranForge.run 的选单里多一项）；奈叶那条不动。选过路就不再出现。
## - 结算 upgrade 是一次提交：先查全部条件，再扣零件 → 写路线（换整套技能）→ 龙核原地换形态。中间没有等待，不会只做一半；
##   实例号、等级、经验、品阶、词条、宝珠、锁定都不动，穿着的照样穿着。第二次调用因为已选路被拒，不会再扣。
## - 龙核穿在身上或在背包都能升；在方桌仓库里要先取出来。零件只认背包里的，仓库里的同样要先取出来。
## - 界面（确认框、演出）是 XTianqiAwakenPage：先结算、先存，再演，跳过或中途关掉都不影响结果。

const LEVEL := 35
const LABEL := "天赫龙核升阶"
const BACK := "返回"
const WARN := "这一锤落下便不可逆转，可想好了？"
const ROUTES := ["red", "alien"]
const ROUTE_NAME := {"red": "红光", "alien": "异化"}
const GUIDE := "前往兑换大厅炼器师处为「天赫龙核」升阶"


static func _core_name() -> String:
	return str(XTianqiFukongRelic.NAMES[XTianqiFukongRelic.CORE])


static func part_name(route: String) -> String:
	return str(XTianqiFukongParts.ITEMS[XTianqiFukongParts.PART_OF_ROUTE[route]].name)


static func on(s) -> bool:
	return s is XState and XTianqiFukongRelic.on(s) and XTianqiFukongParts.ENABLED and XTianqiJinran.on(s) \
		and not XTianqiPlaceholders.hidden(XTianqiFukong.ACTOR_FUKONG, s)


## 铁匠列不列这一项：没选过路，且芙空在队或本档已有她的龙核（离队时也列，点了会说原因）
static func offered(s) -> bool:
	return on(s) and XTianqiFukong.route_of(s) == "base" \
		and (s.party.has(XTianqiFukong.ACTOR_FUKONG) or _core(s) != null)


## 本命龙核，不管在身上、背包还是仓库；没有返回 null
static func _core(s: XState) -> Variant:
	var it = XTianqiJinran._bound_source(s, XTianqiFukong.ACTOR_FUKONG)
	return it if it is Dictionary and XTianqiFukongRelic.CORES.has(int(it.get("base", 0))) else null


## 选零件之前就能判的条件；能做返回 ""
static func reason(s) -> String:
	if not on(s) or XTianqiFukong.route_of(s) != "base":
		return "现在不能升阶"
	if not s.party.has(XTianqiFukong.ACTOR_FUKONG):
		return "芙空不在队伍中"
	var a: XActor = s.actor(XTianqiFukong.ACTOR_FUKONG)
	if a.level < LEVEL:
		return "芙空 %d 级以后再来" % LEVEL
	if not a.is_alive():
		return "芙空已倒下，恢复后再来"
	if XTianqiJinran.bound_item(s, XTianqiFukong.ACTOR_FUKONG) == null:
		return "先把「%s」从仓库取出来" % _core_name() if _core(s) != null else "没有找到「%s」" % _core_name()
	if _core(s) == null:
		return "没有找到「%s」" % _core_name()
	return ""


## 加上这条路的零件；能做返回 ""
static func reason_for(s, route: String) -> String:
	if not ROUTES.has(route):
		return "现在不能升阶"
	var why := reason(s)
	if why != "":
		return why
	if XTianqiFukongParts.held_part(s, route):
		return ""
	if XTianqiFukongParts.owned(s, int(XTianqiFukongParts.PART_OF_ROUTE[route])) > 0:
		return "先把「%s」从仓库取出来" % part_name(route)
	return "未持有「%s」，可在工坊「打造」中制作" % part_name(route)


static func route_label(s: XState, route: String) -> String:
	var t := "%s（%s）" % [part_name(route), ROUTE_NAME[route]]
	return t if XTianqiFukongParts.owned(s, int(XTianqiFukongParts.PART_OF_ROUTE[route])) > 0 else t + "（未持有）"


## 升阶（一次提交）。返回 {ok: 龙核, learned: 新技能号} 或 {error}；失败时什么都不动
static func upgrade(s: XState, route: String) -> Dictionary:
	var why := reason_for(s, route)
	if why != "":
		return {"error": why}
	if not is_same(s, XState.current):
		return {"error": "现在不能升阶"}
	var a := s.actor(XTianqiFukong.ACTOR_FUKONG)
	var core: Dictionary = _core(s)
	var had: Array = a.skill_ids.duplicate()
	if not XTianqiFukong.set_fukong_route(a, route):
		return {"error": "现在不能升阶"}
	s.gain_item(int(XTianqiFukongParts.PART_OF_ROUTE[route]), -1)
	XTianqiFukongRelic.set_form(core, route)
	a.refresh_passive()
	return {"ok": core, "learned": new_skills(a, had)}


## 按习得表的次序列出刚学会的（had＝之前会的）
static func new_skills(a: XActor, had: Array) -> Array:
	return XTianqiFukong.learn_table_for(XTianqiFukong.form_of(a)).map(func(r): return int(r.skillId)) \
		.filter(func(id): return a.skill_ids.has(id) and not had.has(id))


## 确认框（T930 第三节）：危险操作，默认停在最后一枚「取消」
static func confirm(route: String) -> Dictionary:
	return {"title": "为「%s」装入%s？" % [_core_name(), part_name(route)],
		"body": "选定后不可更换。\n%s（红光）：升空俯冲，攒满龙气后一击倾泻。\n%s（异化）：施加「侵蚀」，引爆后可再次行动。\n装入后，芙空将切换为%s路线技能，法宝等级与词条保留。" \
			% [part_name("red"), part_name("alien"), ROUTE_NAME[route]],
		"buttons": ["确认", "取消"], "danger": true}


# ---- 铁匠对话 ----

static func run(host, s: XState) -> void:
	var face := str(XTianqiJinranForge.FACE[0])
	var idx := int(XTianqiJinranForge.FACE[1])
	var why := reason(s)
	if why == "":
		var labels: Array = ROUTES.map(func(r): return route_label(s, r)) + [BACK]
		var i: int = await host.show_text_with_choices(face, idx, ["\\n<%s>%s" % [XTianqiJinranForge.WHO, WARN]], labels, labels.size() - 1)
		if i < 0 or i >= ROUTES.size():
			return
		why = reason_for(s, ROUTES[i])
		if why == "":
			await XTianqiAwakenPage.run(host, s, str(ROUTES[i]))
			return
	await host.show_text(face, idx, ["\\n<%s>%s。" % [XTianqiJinranForge.WHO, why]])


# ---- 奉神老妪「进阶」页（ui/actor_advanced.gd） ----

static func guides(s, a) -> bool:
	return on(s) and XTianqiFukong.own_fukong(a)


static func roster_tag(s) -> String:
	return str(ROUTE_NAME.get(XTianqiFukong.route_of(s), "待升阶"))


## 右牌：[{text 左, right, ok}] 和一句指路／已选定
static func guide_lines(s: XState, a: XActor) -> Array:
	if XTianqiFukong.route_of(s) != "base":
		return []
	var out := [{"text": "等级", "right": "Lv %d / %d" % [a.level, LEVEL], "ok": a.level >= LEVEL}]
	out.append({"text": _core_name(), "right": "已持有" if XTianqiJinran.bound_item(s, a.actor_id) != null else ("在仓库中" if _core(s) != null else "未持有"),
		"ok": XTianqiJinran.bound_item(s, a.actor_id) != null})
	var any := ROUTES.any(func(r): return XTianqiFukongParts.held_part(s, r))
	for r in ROUTES:
		var id := int(XTianqiFukongParts.PART_OF_ROUTE[r])
		var got := s.item_count(id) > 0
		out.append({"text": part_name(r), "right": "已持有" if got else ("在仓库中" if XTianqiFukongParts.owned(s, id) > 0 else "未持有"), "ok": got, "spare": any and not got})
	return out


static func guide_text(s) -> String:
	var route := XTianqiFukong.route_of(s)
	return GUIDE if route == "base" else "已选定%s路线" % ROUTE_NAME[route]


## 「还差」：等级、龙核、零件（两块有一块就行）
static func guide_lack(s: XState, a: XActor) -> Array:
	if XTianqiFukong.route_of(s) != "base":
		return []
	var out := []
	if a.level < LEVEL:
		out.append("等级%d/%d" % [a.level, LEVEL])
	if XTianqiJinran.bound_item(s, a.actor_id) == null:
		out.append(_core_name())
	if not ROUTES.any(func(r): return XTianqiFukongParts.held_part(s, r)):
		out.append("%s或%s" % [part_name("red"), part_name("alien")])
	return out
