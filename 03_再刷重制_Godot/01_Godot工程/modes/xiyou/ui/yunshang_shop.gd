class_name XYunshangShop
extends Control
## 【cc·白龙_11·未经审查】云裳的天衣铺（installNativeYunshangRuntime.js 第 519～533、554 行 Scene_Yunshang；公共事件 9011 Y.openCrafting）。
## 只用一个居中的 XYunChoicesWindow（原版 Window_YunChoices）换着列各页，打开时光标在第一项：
## - 首页：说明 4 行（「天衣铺　云裳 N级　进阶x/2　不朽天丝 n」、订单「制作中：名字　n/10回合」或「当前没有制作订单」、两行规则）＋
##   制作天衣（35 级起、没订单时能选）、领取（满 10 格能选）、角色进阶（没进阶满、等级够时能选：开进阶页，关掉回首页）、配置天衣神纹、返回；
##   取消＝返回。制作、领取出错时提示原因、回首页。订单与进阶在 XYunshangOrders（账本文件）。
##   账本不可用（文件坏了、本档的记录缺失）时首页换成兜底页（第 585 行）：「制作记录暂不可用，请恢复配套记录后重试」（灰）与返回，确定、取消都关页。
## - 配置天衣神纹：先选穿天衣的队员（「名字｜天衣名」），再按天衣——空袖藏星选 3 个借用技能（队员会的可借技能「主人：技能」，
##   说明「选择借用技能 n/3（首个为常驻）」，选过的不再列）、九曲回针选针眼、七曜流霞选 3 个元素（首个为当前元素）；
##   别的天衣提示「这件天衣无需战前配置」。中途取消一律回首页、什么都不改。设置写进 XYunshang.setting（按天衣进存档）。
signal closed

var win: XYunChoicesWindow
var _ok: Callable
var _cancel: Callable


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	home()


## choose(scene, rows, ok, cancel, info)：换一页
func choose(rows: Array, ok: Callable, cancel: Callable, info := []) -> void:
	if win and is_instance_valid(win):
		win.queue_free()
	win = XYunChoicesWindow.for_rows(self, rows, info)
	_ok = ok
	_cancel = cancel
	var w := win
	w.chosen.connect(func(i): if w == win: _ok.call(w.entries[i]))
	w.cancelled.connect(func(): if w == win: _cancel.call())


func home() -> void:
	var s := XState.current
	var a := s.actor(XYunshang.ACTOR)
	XYunshangOrders.migrate_tianqi_ledger(s)  # T827 R1（P2-1）：确保未迁移旧订单在展示前已锁定进账本，铺面与领取一致
	var p = XYunshangOrders.profile(s)
	if p == null:
		choose([{"text": "制作记录暂不可用，请恢复配套记录后重试", "enabled": false}, {"text": "返回"}], func(_r): _close(), _close)
		return
	var order = p.order
	var st := XYunshang.stage(a)
	var rule_line := XTianqiAffixText.shop_rule_line(s)
	var tier_suffix := XTianqiAffixText.order_tier_suffix(order, s) if order != null else ""
	var info := ["天衣铺　云裳 %d级　进阶%d/2　不朽天丝 %d" % [int(a.level), st, s.item_count(XYunshangOrders.SILK)],
		"制作中：%s　%d/10回合%s" % [str(order.spec.name), int(order.progress), tier_suffix] if order != null else "当前没有制作订单",
		"制作池按等级与进阶开放（35级起可制作）",
		rule_line if rule_line != "" else "属性与词条开工时确定，领取或读档不重抽"]
	var rows := [{"text": "制作天衣　不朽天丝×15", "run": func(): return XYunshangOrders.submit(s), "enabled": a.level >= 35 and order == null},
		{"text": "领取已完成的天衣", "run": func(): return XYunshangOrders.claim(s), "enabled": order != null and int(order.progress) >= XYunshangOrders.PROGRESS},
		{"text": "角色进阶", "run": advance, "enabled": st < 2 and a.level >= int(XYunshangOrders.ADVANCE[mini(st, 1)].level)},
		{"text": "配置天衣神纹", "run": config_actor}, {"text": "返回", "run": _close}]
	choose(rows, func(r):
		var why = r.run.call()
		if why is String:
			if why != "":
				XToast.show_text(why, true)
			home(), _close, info)


## 角色进阶：SceneManager.push(Scene_ActorAdvanced)；回来时原版重建本页（create→home）
func advance() -> void:
	if win and is_instance_valid(win):
		win.queue_free()
	win = null
	var page := XActorAdvancedScene.new()
	page.allow_trial = false  # 天启篇五条悟试炼：这里关页后没人接着开战
	add_child(page)
	await page.closed
	page.queue_free()
	home()


func _close() -> void:
	closed.emit()


## configActor：穿天衣的队员（全部队员，含待机）
func config_actor() -> void:
	var rows := XState.current.members().filter(func(m): return not XYunshang.robe(m).is_empty()).map(func(m):
		var r := XYunshang.robe(m)
		return {"text": "%s｜%s" % [m.display_name(), str(r.get("name", XDB.rec("Armors", int(r.get("base", 0))).get("name", "")))], "actor": m})
	choose(rows, func(r): configure(r.actor), home)


func configure(a: XActor) -> void:
	var k := XYunshang.key(a)
	var conf := XYunshang.setting(a)
	if k == 6:
		_borrow(conf, borrow_pool(a, XState.current.members()), [])
		return
	if k == 7:
		# 原版条件里的 s.cooldown 是 YEP_X_SkillCooldowns 给每个技能都建的 {}，恒真，没有冷却的技能也列出；O-141 默认只列有冷却的（XYunshang.eye_candidate）
		var re := RegEx.create_from_string("唤醒|复活|制作|进阶")
		var rows := a.skills().filter(func(sk): return int(sk.id) < XYunshang.MOUNTAIN and int(sk.get("occasion", 0)) != 3 and re.search(str(sk.name)) == null \
			and XYunshang.eye_candidate(sk)) \
			.map(func(sk): return {"text": str(sk.name), "skill": int(sk.id)})
		choose(rows, func(r):
			conf.eye = r.skill
			home(), home)
		return
	if k == 14:
		_elements(conf, [])
		return
	XToast.show_text("这件天衣无需战前配置", true)
	home()


## 空袖藏星的可借技能（队员会的、可借的，「主人：技能」）。优化 O-191（ui11）：原版不看穿天衣的人的武器，借来的技能
## 多半因武器类型不符用不了（白龙_11）；开着时云裳（穿的人）当前武器用不了的行灰掉、选不了，行尾写缺什么武器。
## 借来技能本身的武器要求不改。BORROW_WTYPE_FILTER = false 回到原版（全列、都能选）。
static var BORROW_WTYPE_FILTER := true


static func borrow_pool(wearer: XActor, members: Array) -> Array:
	var pool := []
	for owner in members:
		for sk in owner.skills():
			if not XYunshang.borrowable(sk):
				continue
			var row := {"text": "%s：%s" % [owner.display_name(), str(sk.name)], "owner": int(owner.actor_id), "skill": int(sk.id)}
			if BORROW_WTYPE_FILTER and not XBattleLogic.wtype_ok(wearer, sk):
				row.enabled = false
				row.text += "（需装备%s）" % missing_wtypes(sk)
			pool.append(row)
	return pool


## 技能要求的武器类型名（requiredWtypeId1／2，「或」的关系，用「／」连）
static func missing_wtypes(sk: Dictionary) -> String:
	var names: Array = XDB.system().get("weaponTypes", [])
	var out := []
	for k in ["requiredWtypeId1", "requiredWtypeId2"]:
		var w := int(sk.get(k, 0))
		if w > 0 and w < names.size() and str(names[w]) != "":
			out.append(str(names[w]))
	return "／".join(out)


func _borrow(conf: Dictionary, pool: Array, chosen: Array) -> void:
	var rows := pool.filter(func(r): return not chosen.any(func(c): return c.skill == r.skill))
	choose(rows, func(r):
		chosen.append({"owner": r.owner, "skill": r.skill})
		if chosen.size() == 3:
			conf.borrow = chosen
			home()
		else:
			_borrow(conf, pool, chosen), home, ["选择借用技能 %d/3（首个为常驻）" % chosen.size()])


func _elements(conf: Dictionary, chosen: Array) -> void:
	var names: Array = XDB.system().get("elements", [])
	var rows := []
	for i in names.size():
		if i >= 2 and i != 10 and str(names[i]) != "" and not chosen.has(i):
			rows.append({"text": str(names[i]), "id": i})
	choose(rows, func(r):
		chosen.append(r.id)
		if chosen.size() == 3:
			conf.elements = chosen
			conf.element = chosen[0]
			home()
		else:
			_elements(conf, chosen), home)
