extends Node
## T922 二期：启封档里已经有芙空 181、咩咩子 182、轮回者·里德 183，而这台机器没解锁（或自选闸门关着）时读档，照五条悟：
## 人挪进角色仓库，等级、装备、进阶、法宝、技能等级全留着；仓库里列着、灰的、取不出；存盘再读还在；解锁回来原样取出。
## 冷读、热读、存盘再读、换装后读、进阶后读，各按「记录丢了」「自选闸门关了」跑一遍；另查队伍挪空、四骑士、西游档、没解锁期间不外露。

const TestEnv := preload("res://tests/xiyou_test_env.gd")
const THREE := [181, 182, 183]
const KNIGHTS := [184, 185, 186, 187]
const KEYS := ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"]
const SLOT := 3
const SWORD := 1  # 换装用：背包里给一把普通武器

var passed := 0
var total := 0
var flag := ""
var weak: Array = []
var by_gate := false  # 真：本机自选闸门放开／关上；假：跨存档记录有／没有


func _ready() -> void:
	_run.call_deferred()


func check(label: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", label, " ", JSON.stringify(detail).left(1500))


## 解锁／锁上。里德没有正式解锁途径，记录那一轮用 unlock_override 代替
func _open(on: bool) -> void:
	XConfig._values["codexTianqiUnlocks"] = ["fukong", "miemiezi"] if on and not by_gate else []
	XTianqiPlaceholders.unlock_override = {183: true} if on and not by_gate else {}
	if FileAccess.file_exists(flag):
		DirAccess.remove_absolute(flag)
	if on and by_gate:
		var f := FileAccess.open(flag, FileAccess.WRITE)
		f.store_string("1")
		f.close()


func _run() -> void:
	var dir := TestEnv.isolate("xiyou_tianqi_t922_parked")
	flag = dir.path_join("free_pick_parked")
	XConfig.ensure_loaded()
	XTianqi.local_free_pick_override = flag
	XState.current = null
	_open(false)
	weak = XTianqi.pool("lianyu")[XTier.WEAK].filter(func(id): return not XActorModules.IDS.has(id))
	for gate in [false, true]:
		by_gate = gate
		var t := "闸门" if gate else "记录"
		for kind in ["冷读", "热读", "换装后读", "进阶后读"]:
			_round(t + "." + kind, kind)
	by_gate = false
	_drawn()
	_emptied()
	_others()
	_open(false)
	XTianqi.local_free_pick_override = ""
	XState.current = null
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)


## 三人同队的启封档；picked＝false 时开局阵容里没有他们（后来抽到的）
func _state(picked := true) -> XState:
	_open(true)
	var ids: Array = [181, 182, weak[0], weak[1], 183]
	var s := XTianqi.start_new_game(SLOT, "zhengdao", ids if picked else weak.slice(0, 5))
	XTianqi.take_pending()
	XState.current = s
	XTianqi._joining = true
	for id in ids:
		s.add_actor(id)
	XTianqi._joining = false
	s.battle_slots = ids.duplicate()
	s.map_id = 4
	for id in THREE:
		var a := s.actor(id)
		a.change_level(60 + id - 181)
		a.recover_all()
		a.learn_skill(2747)
		a.mastery_levels[a.skill_ids[0]] = 3
		a.mastery_uses[a.skill_ids[0]] = 7
		for e in a.raw_equip_list():  # 法宝喂过级
			if e is Dictionary and str(e.get("kind", "")) == "armor":
				e["t922_mark"] = "id%d" % id
		XRace.data(s, a)
	return s


func _rows(s: XState) -> Dictionary:
	var d := s.to_dict()
	var out := {}
	for id in THREE:
		out[id] = JSON.stringify([d.actors.get(str(id)), d.race.get("actors", {}).get(str(id)), d.actorAdvance.get(str(id), d.actorAdvance.get(id)), d.mvParamPlus.get(str(id))], "", true)
	return out


func _advanced(s: XState) -> bool:
	return XTianqiFukong.form_of(s.actor(181)) == "fukong_red" and XTianqiMiemiezi.form_of(s.actor(182)) == "miemiezi_king" and int(s.actor_advance.get(183, 0)) == 2


func _load(cold := true) -> XState:
	if cold:
		XState.current = null
	return XState.current if XSave.load_slot(SLOT) else null


## 没解锁的那段：人在仓库、灰的、取不出，别处都看不到
func _parked(tag: String, t: XState, want: Dictionary) -> void:
	check(tag + ".party", THREE.all(func(id): return not t.party.has(id) and not t.battle_slots.has(id)) and t.party == [weak[0], weak[1]], [t.party, t.battle_slots])
	check(tag + ".stored", THREE.all(func(id): return t.saved_actors.count(id) == 1), t.saved_actors)
	var got := _rows(t)
	for id in THREE:
		check("%s.kept.%d" % [tag, id], got[id] == want[id], [want[id], got[id]])
	var shown := XActorWarehouse.list(t, false)
	check(tag + ".listed_grey", THREE.all(func(id): return shown.has(id) and not XActorWarehouse.enabled(id)), shown)
	check(tag + ".no_withdraw", THREE.all(func(id): return XActorWarehouse.withdraw(t, shown.find(id)) == "disabled") and THREE.all(func(id): return not t.party.has(id) and t.saved_actors.has(id)))
	check(tag + ".not_unlocked", THREE.all(func(id): return XTianqiPlaceholders.hidden(id, t) and not XTianqiPlaceholders.unlocked(id) and XTianqiPlaceholders.book_silhouette(id, t)))
	check(tag + ".not_drawn", KEYS.all(func(k): return XTianqi.pool(k).values().all(func(l): return not THREE.any(func(id): return l.has(id))))
		and not THREE.any(func(id): return XTianqi.draw_pool(t, [XTier.WEAK, XTier.STRONG, XTier.SUPER]).has(id)))


func _round(tag: String, kind: String) -> void:
	var s := _state()
	match kind:
		"换装后读":
			for id in THREE:
				var a := s.actor(id)
				s.gain_gear("weapon", SWORD, 1)
				var w = s.gear.pop_back()
				w["t922_mark"] = "sword%d" % id
				a.equips[0] = w
				a.set_looks({"characterName": "Actor1", "characterIndex": 2})
				a.refresh_passive()
			check(tag + ".setup", THREE.all(func(id): return s.actor(id).equips[0] is Dictionary and str(s.actor(id).equips[0].get("t922_mark", "")) == "sword%d" % id))
		"进阶后读":
			# 芙空在铁匠装零件选路（换龙核样子、学新招），咩咩子用荒魂进阶成棘王，里德没有进阶、只记一个次数
			s.gold = 99999999
			s.gain_item(int(XTianqiFukongParts.PART_OF_ROUTE["red"]), 1)
			s.gain_item(XTianqiMiemieziSoul.SOUL, 1)
			var up := XTianqiFukongForge.upgrade(s, "red")
			var king := XAdvance.advance(s, s.actor(182))
			s.actor_advance[183] = 2
			check(tag + ".setup", up.has("ok") and king and _advanced(s), [up.get("error", ""), king])
	check(tag + ".save", XSave.save(SLOT))
	var u := _load()  # 解锁着读一遍作基准：读档本身会补的都补过
	check(tag + ".open_party", u != null and u.party == s.party and THREE.all(func(id): return not u.saved_actors.has(id)))
	if u == null:
		return
	var want := _rows(u)
	check(tag + ".base", THREE.all(func(id): return u.actor(id).level == 60 + id - 181 and want[id].contains("id%d" % id) and u.actor(id).mastery_levels.values().has(3)), want)
	if kind == "进阶后读":
		check(tag + ".advance_base", _advanced(u))
	check(tag + ".save2", XSave.save(SLOT))
	_open(false)
	var t := _load(kind != "热读")
	check(tag + ".load", t != null)
	if t == null:
		return
	_parked(tag, t, want)
	check(tag + ".resave", XSave.save(SLOT))
	t = _load(kind != "热读")
	_parked(tag + "再读", t, want)
	if kind == "进阶后读":
		check(tag + ".advance_kept", _advanced(t))
	XSave.save(SLOT)
	# 解锁回来：仓库里取出，跟原来一样
	_open(true)
	t = _load()
	check(tag + ".back_not_auto", THREE.all(func(id): return not t.party.has(id) and t.saved_actors.has(id)))
	for id in THREE:
		check("%s.withdraw.%d" % [tag, id], XActorWarehouse.withdraw(t, XActorWarehouse.list(t, false).find(id)) == "ok" and t.party.has(id) and not t.saved_actors.has(id)
			and not XImportedBalance.is_disabled_actor(id, t))
	var got := _rows(t)
	for id in THREE:
		check("%s.same.%d" % [tag, id], got[id] == want[id], [want[id], got[id]])
	XSave.save(SLOT)
	t = _load()
	check(tag + ".final", THREE.all(func(id): return t.party.has(id)) and _rows(t) == want and (kind != "进阶后读" or _advanced(t)))


## 开局阵容里没有、后来抽到的：同样留着；里德的木剑脱在背包里，记录还在；没解锁期间全员学技不漏掉他们
func _drawn() -> void:
	var s := _state(false)
	var a := s.actor(183)
	var slot := a.equips.find_custom(func(e): return e is Dictionary and int(e.get("base", 0)) == XTianqiReid.ARMOR)
	check("drawn.sword", slot >= 0)
	if slot >= 0:
		s.gear.append(a.equips[slot])
		a.equips[slot] = null
	XSave.save(SLOT)
	var want := _rows(_load())
	XSave.save(SLOT)
	_open(false)
	var t := _load()
	_parked("drawn", t, want)
	check("drawn.sword_rec", str(XDB.rec("Armors", XTianqiReid.ARMOR).get("name", "")) != "" and t.gear.any(func(e): return int(e.get("base", 0)) == XTianqiReid.ARMOR))
	t.add_actor_op({"op": "learn", "skill": 2750})
	check("drawn.op_learned", THREE.all(func(id): return t.actor(id).skill_ids.has(2750)))
	var l := XBattleLogic.new()
	l.elite_roll = 100.0
	l.setup(2, t)
	XBattleEventRunner.new(l, XDB.rec("CommonEvents", 17).list).advance()
	check("drawn.no_create", not KNIGHTS.any(func(id): return t.actors.has(id)))
	# 自选闸门开着、没有正式记录：档里已经有的能用，没有的不放出来
	by_gate = true
	_open(true)
	t = _load()
	check("drawn.gate", t.party.has(181) and THREE.all(func(id): return not XTianqiPlaceholders.hidden(id, t)))
	by_gate = false


## 出战的人全被挪走：照五条悟现有的兜底补人
func _emptied() -> void:
	for kept in [[], [weak[2]]]:
		var reps := []
		for who in [THREE, [XGojo.ACTOR]]:
			var gojo_was := XGojo.unlock_override
			XGojo.unlock_override = 1
			var s := _state()
			for id in who:
				if not s.party.has(id):
					XTianqi._joining = true
					s.add_actor(id)
					XTianqi._joining = false
			s.party.assign(who)
			s.battle_slots = who.duplicate()
			s._ensure_slots()
			s.saved_actors.assign(kept)
			for id in kept:
				s.actor(id)
			XSave.save(SLOT)
			_open(false)
			XGojo.unlock_override = 0
			var t := _load()
			check("empty.%s.%d.fallback" % [kept, who.size()], t != null and t.party.size() == 1 and t.members().size() == 1 and t.battle_members().size() == 1 and t.battle_slots[0] == t.party[0]
				and who.all(func(id): return t.saved_actors.has(id) and t.actors.has(id)), [t.party, t.battle_slots, t.saved_actors])
			reps.append(t.party.duplicate())
			XGojo.unlock_override = gojo_was
		check("empty.%s.same_as_gojo" % [kept], reps[0] == reps[1] and (kept.is_empty() or reps[0] == kept), reps)


## 四骑士照旧丢弃；西游档读到这些号照旧丢弃、仓库不列
func _others() -> void:
	var s := _state()
	var d: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	for id in KNIGHTS:
		d.actors[str(id)] = d.actors[str(weak[0])].duplicate(true)
		d.race.actors[str(id)] = {"race": -1, "rank": 1, "free": true, "blood": false, "legacy": []}
	XState.current = null
	var t := XState.from_dict(d.duplicate(true))
	check("knights.dropped", not KNIGHTS.any(func(id): return t.actors.has(id) or t.race.actors.has(str(id)) or t.to_dict().actors.has(str(id))) and THREE.all(func(id): return t.actors.has(id)))
	var x := XState.new_game(SLOT, 23, [8, 9, 10])
	XState.current = x
	var xd: Dictionary = JSON.parse_string(JSON.stringify(x.to_dict()))
	for id in THREE:
		xd.actors[str(id)] = d.actors[str(id)].duplicate(true)
		xd.party.append(id)
	for on in [false, true]:
		_open(on)
		XState.current = null
		t = XState.from_dict(xd.duplicate(true))
		check("xiyou.dropped.%s" % on, not THREE.any(func(id): return t.actors.has(id) or t.party.has(id) or t.to_dict().actors.has(str(id)) or XActorWarehouse.list(t, false).has(id)), [t.party, t.saved_actors])
	XState.current = null
