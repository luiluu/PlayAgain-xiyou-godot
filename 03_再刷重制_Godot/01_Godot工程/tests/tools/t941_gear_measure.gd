extends "res://tests/tools/t928_gear_measure.gd"
## T941 量数（不是测试）：接上写了没生效的效果，单人伤害改前改后。同一个人、同一场，每回合放一次普攻（武器换的普攻照换）再过回合末
## （持续伤害算进去），共 TURNS 回合（同件各 20 回合）；改前＝TUNE_T941 关，改后＝开；同件＝启封掉得到的同栏同类型、等级差 5 以内的中位。
## 种子 T941_SEEDS="0941,0942,0943"；T941_ONLY="weapon:1504" 只量这几件；T941_DOT 见 _dot()。

const TURNS := 60
const GEAR := ["armor:3670", "armor:3681", "armor:3785", "armor:4369", "armor:4242", "weapon:1539", "weapon:1760", "weapon:1504", "weapon:1731", "weapon:1889",
	"weapon:1581", "weapon:1751", "weapon:1826", "weapon:1838", "weapon:1842", "weapon:1847", "weapon:1858", "armor:3778", "armor:4389", "armor:4331", "weapon:1852", "armor:4316", "weapon:1828", "weapon:1840"]
## 只加魔攻的武器用普攻（吃物攻）量不出来，本件和同类都改放这一招（单体魔攻招）
const CAST := {"weapon:1828": 282}
var _cast := 0
## 拆项（T941_SPLIT="weapon:1826"）：每次只拿掉一项再量，看高在哪；另列同件各自的数
const SPLIT := {"原样": "", "去终伤": "<passiveHarmRi:[^>]*>", "去爆伤": "<passiveCrHarmRi:[^>]*>", "去开场状态": "<StartPushState\\d+:[^>]*>", "去暴击": "traits"}
var _strip := ""


func _tune(on: bool, dot := "") -> void:
	XTianqiBase.TUNE_T941 = on
	XTianqiSkills.reload_table()
	if dot == "x80":
		XTianqiSkills.data()
		XTianqiSkills._states[831] = {"effect_nums": [[20.0, 80.0]]}
	elif dot.begins_with("r"):  # r0.5：每层敏捷 ×0.5
		XTianqiSkills.data()
		XTianqiSkills._states[831] = {"effect_nums": [[20.0, float(dot.substr(1))]]}
	elif dot.begins_with("s"):  # s0.3：丧尸每回合（物攻＋幸运）×0.3，按物攻、幸运各一条近似
		XTianqiSkills.data()
		XTianqiSkills._states[933] = {"dot": {"stats": {"atk": float(dot.substr(1)), "luk": float(dot.substr(1))}, "healing": false, "variance": 0, "element": 0}}
	XTianqiSkills._state_recs.clear()
	XTianqiSkills._gear_cache.clear()
	XActor.skills_touch()


func turns(s: XState, a: XActor, k: String, seed_s: String, rounds := TURNS) -> Array:
	var it := item_of(k)
	if _strip == "traits":
		it.traits = it.traits.filter(func(x): return int(x.code) != 22 or int(x.dataId) != 2)
	elif _strip != "":  # 物伤加成和物攻底数按号查表，拿掉标签不起作用，不在这里拆
		it.note = RegEx.create_from_string(_strip).sub(str(it.note), "", true)
		it.meta = XTianqiSkills.parse_meta(it.note)
	for i in a.equips.size():
		a.equips[i] = null
	var names := a.equip_slots()
	for i in names.size():
		if int(names[i]) == int(it.etypeId):
			a.equips[i] = it
			break
	a.param_mark_dirty()
	a.refresh_passive()
	var skill: Dictionary = XDB.rec("Skills", _cast) if _cast > 0 else a.attack_skill()
	a.mastery_levels = {int(skill.id): XTianqiSkills.mastery_cap()}  # 熟练度固定满级：不固定的话越打越高（每级 +3%），先量的件吃亏
	a.mastery_uses = {}
	var hit := 0.0
	var dot := 0.0
	for g in maxi(1, rounds / 10):  # 十回合一场：每场照常开战（开局状态重挂），叠层毒从零叠起
		for x in a.state_ids.duplicate():
			a.remove_state(x)
		var lg := XBattleLogic.new()
		lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create("0000000000%02d" % g + seed_s))
		lg._battle_start_states()
		var t = lg.enemies.filter(func(x): return not x.hidden)[0]
		for i in mini(10, rounds):
			a.hp = a.mhp
			a.mp = a.mmp
			t.hp = t.mhp
			a.cooldowns.clear()
			for r in lg.act(a, XDB.rec("Skills", _cast) if _cast > 0 else a.attack_skill(), t):
				if r is Dictionary and r.get("type") == "hit" and r.get("target") == t:
					hit += maxf(0.0, float(r.get("hp", 0.0)))
			t.hp = t.mhp
			for r in lg.end_turn():
				if r is Dictionary and r.get("type") == "regen" and r.get("target") == t:
					dot += maxf(0.0, float(r.get("hp", 0.0)))
		lg.end_battle(1)
	return [hit / rounds, dot / rounds]


func _run() -> void:
	if OS.get_environment("XIYOU_MEASURE") == "":  # 量数脚本不是专项
		print('TEST_RESULT={"passed":1,"total":1,"note":"量数脚本，没设 XIYOU_MEASURE，没有量"}')
		get_tree().quit.call_deferred(0)
		return
	var kit := Kit.new("t941_gear_measure")
	var s := Kit.new_game()
	s.map_id = 4
	var a: XActor = s.actor(int(s.party[0]))
	a.keep_unequippable = true
	var only := OS.get_environment("T941_ONLY")
	var pool := XTianqiGear.drop_pool()
	for k in GEAR:
		if only != "" and not only.split(",").has(k):
			continue
		var me := item_of(k)
		_cast = CAST.get(k, 0)
		var lv := maxi(1, shelf_level(k))
		a.change_level(lv)
		var kinds := ["off", "on"] + (["x80", "r1", "r0.5"] if k == "armor:4242" else []) + (["s2.5", "s0.3", "s0.1"] if k == "weapon:1760" else [])
		var peers_of := []
		for r in pool:
			var o := "%s:%d" % ["weapon" if int(r[0]) == 2 else "armor", int(r[1])]
			if o == k or not k.begins_with(o.get_slice(":", 0)):
				continue
			var it := item_of(o)
			if int(it.etypeId) == int(me.etypeId) and absi(shelf_level(o) - lv) <= 5 and (not k.begins_with("weapon") or int(it.wtypeId) == int(me.wtypeId)):
				peers_of.append(o)
		if OS.get_environment("T941_SPLIT") == k:
			_split(s, a, k, peers_of)
			continue
		turns(s, a, k, "0941", 5)  # 头一场先空跑，免得第一个种子吃亏
		while peers_of.size() > 11:  # 同件太多的隔一件抽一件
			peers_of = range(0, peers_of.size(), 2).map(func(i): return peers_of[i])
		for sd in (OS.get_environment("T941_SEEDS") if OS.get_environment("T941_SEEDS") != "" else "0941,0942,0943").split(","):
			var row := {"k": k, "name": me.name, "lv": lv, "seed": sd, "dead": k.begins_with("armor") and XTianqiGear.deleted_armor(int(k.get_slice(":", 1))), "atk": 0}
			for m in kinds:
				_tune(m != "off", m)
				row[m] = turns(s, a, k, sd).map(func(x): return roundi(x))
			row.atk = [a.param(2), a.param(4), a.param(6), a.param(7)]
			_tune(true)
			var v := peers_of.map(func(o): var p := turns(s, a, o, sd, 20); return p[0] + p[1])
			v.sort()
			row.peers = v.size()
			row.median = roundi(v[v.size() / 2]) if not v.is_empty() else 0
			print("G941=", JSON.stringify(row))
	kit.teardown()
	print('TEST_RESULT={"passed":1,"total":1,"note":"量完"}')
	get_tree().quit.call_deferred(0)


func _split(s: XState, a: XActor, k: String, peers_of: Array) -> void:
	_tune(true)
	for sd in ["0941", "0942", "0943"]:
		for n in SPLIT:
			_strip = SPLIT[n]
			var v := turns(s, a, k, sd)
			var c = a.passive_cache()
			print("S941=", JSON.stringify({"seed": sd, "cut": n, "dmg": roundi(v[0] + v[1]), "atk": a.param(2), "harm": c.globalHarmRi, "crit_harm": c.critHarmRi, "cri": a.xparam(2)}))
		_strip = ""
	var n := {"单物攻": 0, "双攻": 0}  # 同等级差 5 以内、不分武器类型：只加物攻的和物攻魔攻都加的各看一组
	for r in XTianqiGear.drop_pool():
		var o := "weapon:%d" % int(r[1])
		if int(r[0]) != 2 or o == k or absi(shelf_level(o) - shelf_level(k)) > 5 or float(item_of(o).params[2]) <= 0.0:
			continue
		var kind := "单物攻" if float(item_of(o).params[4]) <= 1.0 else "双攻"
		if n[kind] >= 20 and not peers_of.has(o):
			continue
		n[kind] += 1
		var v := turns(s, a, o, "0941", 20)
		var c = a.passive_cache()
		print("P941=", JSON.stringify({"k": o, "kind": kind, "same_type": peers_of.has(o), "name": item_of(o).name, "dmg": roundi(v[0] + v[1]), "atk": a.param(2), "mat": a.param(4), "harm": c.globalHarmRi, "crit_harm": c.critHarmRi, "attack": a.attack_skill_id()}))
