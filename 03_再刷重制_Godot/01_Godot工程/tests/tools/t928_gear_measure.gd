extends Node
## T928 第 8、7、12 条量数（不是测试）：
## 1) DUMP：每件武器、防具在启封里的卡面文字、元素标签、品质、战力，给「文字元素和标签元素不一致」扫描用；
## 2) HIT：每件特效的戴和不戴，真打（XBattleLogic.act，带暴击、浮动、新防御公式、每段触发），同一场里打 SEEDS 次取平均（同位件 30 次）；
##    同一栏的同层件同一套装束各量一次，算中位数。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const SEEDS := 120
## [特效件, 技能, 主攻, 层, 等级, 同层同部位的别的件, 另要穿着的]
const ROWS := [
	["weapon:1108", 793, "atk", 15, 40, [], []],
	["weapon:1045", 463, "atk", 13, 35, [], []],
	["armor:2534", 1956, "atk", 20, 55, [], []],
	["armor:4141", 3890, "atk", 28, 70, [], ["weapon:1684"]],
	["armor:3750", 282, "mat", 20, 55, [], []],
	["armor:3746", 282, "mat", 20, 55, [], []],
	["armor:3750", 288, "mat", 20, 55, [], ["armor:3746"]],
	["armor:1600", 949, "mat", 18, 50, [], []],
	["armor:1578", 939, "mat", 15, 40, [], []],
	["armor:4110", 793, "atk", 28, 70, [], []],
	["armor:2580", 793, "atk", 17, 45, [], []],
]


func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


## like：对比件借这件的武器／护甲类型，免得这个人穿不上被卸掉（只借类型，数值不动）
static func item_of(k: String, like := "") -> Dictionary:
	var it := XGear.template(k.get_slice(":", 0), int(k.get_slice(":", 1)))
	if like != "":
		var src := item_of(like)
		if int(src.etypeId) == int(it.etypeId):
			for f in ["wtypeId", "atypeId"]:
				if src.has(f):
					it[f] = src[f]
	it["id"] = 900000 + int(k.get_slice(":", 1)) + (100000 if k.begins_with("weapon") else 0)
	return it


static func shelf_level(k: String) -> int:
	return int(item_of(k).get("meta", {}).get("req_level", 0))


## 全部深渊货架里等级差 5 以内、同栏位、不朽以上的件；武器只比主攻同类（物攻对物攻、魔攻对魔攻）
static func peers(k: String, main: String) -> Array:
	var me := item_of(k)
	var hi := 2 if main == "atk" else 4
	var out := {}
	for m in XAbyssMerchant.config().get("routes", {}):
		for d in XAbyssMerchant.route(int(m)).get("pool", []):
			var o := "%s:%d" % ["weapon" if d.db == "Weapons" else "armor", int(d.id)]
			var it := item_of(o)
			if o != k and int(it.etypeId) == int(me.etypeId) and absi(shelf_level(o) - shelf_level(k)) <= 5 and XQuality.grade(it) >= 5 and (not o.begins_with("weapon") or (float(it.params[hi]) > 0.0 and float(it.params[hi]) >= float(it.params[6 - hi]))):
				out[o] = true
	return out.keys()


var _keep := {}


## 把这一招的「戴着才多打」拿掉（条件段全删、按装备的倍率清空）或还原
func plain(sid: int, on: bool) -> void:
	var tab: Dictionary = XTianqiGeneralBooks.data().skills if XTianqiGeneralBooks.has(sid) else XTianqiSkills.data().skills
	var k: Variant = str(sid) if tab.has(str(sid)) else sid
	if on:
		_keep = (tab[k] as Dictionary).duplicate(true)
		tab[k].damage.erase("conds")
		tab[k].seq = [{"op": "drop_if"}, {"op": "clear_effect_args"}] + ([] if sid in [288, 3890] else [{"op": "keep_effects", "n": 1}])
	else:
		for f in ["damage", "seq"]:
			tab[k][f] = _keep[f]
	XTianqiGeneralBooks._recs.clear()
	XTianqiSkills._recs.clear()
	XActor.skills_touch()


func dps(s: XState, a: XActor, gear: Array, row: Array, seeds := SEEDS) -> Array:
	var slots := []
	for k in gear:
		slots.append(item_of(k, str(row[0])))
	for i in a.equips.size():
		a.equips[i] = null
	for it in slots:
		var names := a.equip_slots()
		for i in names.size():
			if int(names[i]) == int(it.etypeId) and a.equips[i] == null:
				a.equips[i] = it
				break
	a.param_mark_dirty()
	a.refresh_passive()
	for it in slots:
		if not a.equips.any(func(e): return e is Dictionary and int(e.get("id", 0)) == int(it.id)):
			print("WARN 没穿上 ", it.name, " ", a.actor_name if "actor_name" in a else a.actor_id)
	var total := 0.0
	var n := 0
	var own := 0.0  # 只算这一招自己的段；别的是角色自带的附加出手
	var flat := 0.0  # 其中没暴击的段
	var nf := 0
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[int(row[3])]), s, XBattleRandom.create("0000000000000928"))
	for i in seeds:
		a.recover_all()
		a.tp = 100
		a.cooldowns.clear()
		var t = lg.enemies.filter(func(e): return not e.hidden)[0]
		t.hp = t.mhp
		for r in lg.act(a, XDB.rec("Skills", int(row[1])), t):
			if r is Dictionary and r.get("type") == "hit" and r.get("target") != a:
				total += maxf(0.0, float(r.get("hp", 0.0)))
				if int((r.get("skill", {}) as Dictionary).get("id", 0)) == int(row[1]):
					n += 1
					own += maxf(0.0, float(r.get("hp", 0.0)))
					if not r.get("critical", r.get("crit", false)):
						flat += maxf(0.0, float(r.get("hp", 0.0)))
						nf += 1
	lg.end_battle(1)
	return [total / seeds, float(n) / seeds, own / seeds, flat / maxi(nf, 1)]


## 能穿这件（和要一起穿的）的人：159 个角色里第一个
func wearer(s: XState, row: Array) -> XActor:
	var need: Array = [row[0]] + row[6]
	for i in range(1, XDB.table("Actors").size()):
		if XDB.rec("Actors", i).is_empty() or XImportedBalance.is_disabled_actor(i) or XTier.ids(XTier.WEAK).find(i) < 0:
			continue
		var a: XActor = s.actor(i)
		if a == null:
			continue
		a.change_level(int(row[4]))
		if need.all(func(k): return a.can_equip(item_of(k))):
			if not s.battle_slots.has(i):
				XTianqi._joining = true
				s.add_actor(i)
				XTianqi._joining = false
				s.battle_slots[0] = i
			return a
	print("WARN 没人能穿 ", row[0])
	return s.actor(int(s.battle_slots[0]))


func _run() -> void:
	if OS.get_environment("XIYOU_MEASURE") == "":  # 量数脚本不是专项：全量和云端扫到时直接退，要量先设 XIYOU_MEASURE=1
		print('TEST_RESULT={"passed":1,"total":1,"note":"量数脚本，没设 XIYOU_MEASURE，没有量"}')
		get_tree().quit.call_deferred(0)
		return
	var kit := Kit.new("t928_gear_measure")
	var s := Kit.new_game()
	s.map_id = 4
	var part := OS.get_environment("T928_PART")
	for kind in (["weapon", "armor"] if part in ["", "dump"] else []):
		var arr: Array = XDB.table("Weapons" if kind == "weapon" else "Armors")
		for id in range(1, arr.size()):
			if arr[id] == null or str(arr[id].get("name", "")) == "":
				continue
			var it := XGear.template(kind, id)
			if it.is_empty():
				continue
			var v: Dictionary = XHelpCard.gear_note_views(it)
			var lines := []
			for m in RegEx.create_from_string("text=([^>]*?)\\s*size=").search_all(str(v.note)):
				lines.append(m.get_string(1))
			var pen := []
			for m in RegEx.create_from_string("DepassiveHarmRe(\\d+)").search_all(str(v.note)):
				pen.append(int(m.get_string(1)))
			var pow := 0.0
			if kind == "armor" and int(it.get("etypeId", 0)) == 10 and str(it.meta.get("req_level", "")) == "70":
				pow = float(XPower.equipment(v).total)
			print("DUMP=" + JSON.stringify({"k": "%s:%d" % [kind, id], "name": v.name, "lines": lines, "amp": v.get("yep", {}).get("elementAmplify", {}), "pen": pen, "q": it.meta.get("quality", ""), "lv": it.meta.get("req_level", ""), "power": pow, "etype": it.get("etypeId", 0), "deleted": kind == "armor" and XTianqiGear.deleted_armor(id)}))
	if part == "ring":
		for id in [4115, 4120, 4117]:
			var it := XGear.template("armor", id)
			var p := XPower.equipment(XHelpCard.gear_note_views(it))
			print("RING=", it.name, " ", p.total, " ", XTianqiGear.effective_params(it), " ", p.rows.map(func(r): return "%s %d" % [r.label, r.value]))
		kit.teardown()
		get_tree().quit.call_deferred(0)
		return
	for m in XAbyssMerchant.config().get("routes", {}):
		print("SHELF=" + JSON.stringify([m, XAbyssMerchant.route(int(m)).get("pool", [])]))
	print("POOL=" + JSON.stringify(XTianqiGear.drop_pool()))
	if part != "dump":
		var only := OS.get_environment("T928_ROWS")  # "0,1,2"：只量这几行
		for ri in ROWS.size():
			if only != "" and not only.split(",").has(str(ri)):
				continue
			var row: Array = ROWS[ri]
			var a: XActor = wearer(s, row)
			a.change_level(int(row[4]))
			if not a.skill_ids.has(int(row[1])) and int(row[1]) != 463:
				a.learn_skill(int(row[1]))
			var with := dps(s, a, row[6] + [row[0]], row)
			var bare := dps(s, a, row[6], row)
			plain(int(row[1]), true)  # 同一件、特效拿掉
			var off := dps(s, a, row[6] + [row[0]], row)
			plain(int(row[1]), false)
			var list := {}
			for p in ([] if part == "own" else peers(str(row[0]), str(row[2]))):
				list[p] = dps(s, a, row[6] + [p], row, 30)[0]
			print("HIT=" + JSON.stringify({"gear": row[0], "skill": row[1], "with": with, "off": off, "bare": bare, "peers": list}))
	kit.teardown()
	print('TEST_RESULT={"passed":1,"total":1,"note":"量完"}')
	get_tree().quit.call_deferred(0)
