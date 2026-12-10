extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【T790 R1·P3-2】交付单「数值报告」三组战斗的可执行复跑入口（不是专项，不在 tests/ 顶层，检查.sh 不跑）。
## 继承 T438 D271 标尺的组队、养成、配装、战斗循环；只覆写「抽队」「法宝/神器配装」「跑战」三处。
## 单进程无声跑（务必 --audio-driver Dummy；本机 --jobs 2＝同时最多开两个进程，分 --group 或分 --tiers 跑）：
##   03_再刷重制_Godot/07_开发环境/godot --headless --audio-driver Dummy --path 03_再刷重制_Godot/01_Godot工程 \
##     -s res://tests/test_main_loop.gd res://tests/virtual_player/t790_gear_bench.tscn -- \
##     --group=1|2|3 [--seeds=1,2,3] [--tiers=A,B,C,D（仅 group 3）] [--modes=a,b（缺省全跑该组）] [--out=<json>]
## 口径（三组共用）：
## - 种子 --seeds（缺省 1,2,3，全部计入、不剔除）；配装种子 base_seed(20261123)＋模板偏移＋层×1000＋队序×100＋种子，同一 (模板, 队, 种子) 各配装档重建出的队伍完全一样（控制变量，只换被测法宝／神器）。
## - AI：游戏自带自动战斗（logic.auto＝true、decide 选招），无人为选招；敌人浮动 XEnemy.force_roll＝100；天启篇守层事件照 T438 口径跑（run_events）。
## - 提前终止：满 6 个整回合即停（不打到死）；某一方提前全灭也停，取停时已累计的有效伤害（不含破盾量，只算生命）。
## - 数据：有效伤害＝每次行动前后敌人总生命的净下降量累加（回血／召唤不倒扣）；倍数＝该档中位数 ÷ 该组 none/基线档中位数（逐种子也会列），中位数取 3 个种子里排序后第 2 个。
## 三组：
## - group 1：F13 Lv35 单人，lianyu（模板 C）敌群 Troop 111（圣骑士·瑟伦），法宝 48 级。配装档：physical 122＝none／3557／4575／4544；fire 48＝none／3556／4544／4545（常规／方案 A 带 fine 光环；4575 不朽专属 1.8×）。
## - group 2：F33 Lv80 单人，lianyu（模板 C）敌群 Troop 469（守层者），法宝 99 级。physical 122 穿 4543(99)＋none／5198 破虚；火法 48 穿 4544(99)＋none／5198。另有 5198_raw_off（关 XIANDAO_POXU 的原版回退对照）。
## - group 3：F33 Lv75 四人队（守层 469，t438 口径 A 艰险／B 九死／C 炼狱／D 证道）：A [93,20,39,117]、B [118,99,102,130]、C/D 纯净队 [122,48,39,117]（模板 C、D）；
##   第 5 位助力：A→118、B→93、C/D→118（助力位法宝照 T438 默认，不换被测物）。配装档：fabao_none／常规基线／4543_planC_1pc（主 C 122 单穿，限购 1 把）／other11_planA（每个非助力成员按顺序轮换 4544…8102 的 11 把方案 A，带 fine 光环；轮换口径是本复跑入口的简化，原测的逐人选法没存档）／5198_pouxu_1pc（主 C 单穿，栏位 17）／art_cap（成长神器 cap 对照）。

const GM := ["none", "base", "3557_aura", "3556_aura", "4575_own", "4544_planA", "4545_planA", "4543_planC_1pc", "other11_planA", "fabao_only", "5198_pouxu_1pc", "5198_raw_off", "art_cap"]
const OTHER_11 := [4544, 4545, 4546, 4547, 4548, 4549, 4550, 4551, 4552, 8101, 8102]
var group := 3
var tiers: Array = ["A", "B", "C", "D"]
var mode_filter: Array = []
var gear_mode := "base"
var fb_level_override := -1
var cur_case := {}
var _case_actor_idx := 0


func _ready() -> void:
	seeds = [1, 2, 3]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--group="):
			group = int(a.substr(8))
		elif a.begins_with("--tiers="):
			tiers = Array(a.substr(8).split(","))
		elif a.begins_with("--modes="):
			mode_filter = Array(a.substr(8).split(","))
	super._ready()


func _run() -> void:
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	max_turns = 6
	var tmp_crown := OS.get_cache_dir().path_join("t790_crown_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_msec()])
	var prev_crown_path := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	clear_pick_cache()
	var rows := []
	for c in _cases():
		var modes: Array = c.modes if mode_filter.is_empty() else (c.modes as Array).filter(func(m): return mode_filter.has(m))
		for gm in modes:
			var vals := []
			for sd in seeds:
				_reset_crown_file(tmp_crown)
				var r := _one(c, str(gm), int(sd))
				vals.append(r)
				print("T790_ROW group=%d case=%s mode=%s seed=%d dmg=%d turns=%d won=%s atk=%d mat=%d mhp=%d" % [group, c.name, gm, int(sd), int(r.dmg), int(r.turns), str(r.won), int(r.atk), int(r.mat), int(r.mhp)])
			rows.append({"case": c.name, "mode": gm, "runs": vals})
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({"group": group, "seeds": seeds, "rows": rows}, "\t"))
	_cleanup_crown(tmp_crown, prev_crown_path)
	get_tree().quit(0)


func _cases() -> Array:
	match group:
		1:
			return [
				{"name": "F13_Lv35_physical122", "tpl": "C", "floor": 13, "lv": 35, "troop": 111, "solo": 122, "fb": 48, "team": [122, 20, 39, 117], "helper": 118,
					"modes": ["none", "3557_aura", "4575_own", "4544_planA"]},
				{"name": "F13_Lv35_fire48", "tpl": "C", "floor": 13, "lv": 35, "troop": 111, "solo": 48, "fb": 48, "team": [48, 20, 39, 117], "helper": 118,
					"modes": ["none", "3556_aura", "4544_planA", "4545_planA"]},
			]
		2:
			return [
				{"name": "F33_Lv80_physical122", "tpl": "C", "floor": 33, "lv": 80, "troop": 469, "solo": 122, "fb": 99, "fb_tid": 4543, "team": [122, 20, 39, 117], "helper": 118,
					"modes": ["fabao_only", "5198_pouxu_1pc", "5198_raw_off"]},
				{"name": "F33_Lv80_fire48", "tpl": "C", "floor": 33, "lv": 80, "troop": 469, "solo": 48, "fb": 99, "fb_tid": 4544, "team": [48, 20, 39, 117], "helper": 118,
					"modes": ["fabao_only", "5198_pouxu_1pc", "5198_raw_off"]},
			]
	var all := {
		"A": {"name": "A_jianxian", "tpl": "A", "team": [93, 20, 39, 117], "helper": 118},
		"B": {"name": "B_jiusi", "tpl": "B", "team": [118, 99, 102, 130], "helper": 93},
		"C": {"name": "C_lianyu_pure", "tpl": "C", "team": [122, 48, 39, 117], "helper": 118},
		"D": {"name": "D_zhengdao_pure", "tpl": "D", "team": [122, 48, 39, 117], "helper": 118},
	}
	var out := []
	for t in tiers:
		var c: Dictionary = (all[str(t)] as Dictionary).duplicate()
		c.floor = 33
		c.lv = 75
		c.troop = 469
		c.solo = 0
		c.fb = 99
		c.modes = ["none", "base", "4543_planC_1pc", "other11_planA", "5198_pouxu_1pc", "art_cap"]
		out.append(c)
	return out


func _one(c: Dictionary, gm: String, sd: int) -> Dictionary:
	gear_mode = gm
	cur_case = c
	fb_level_override = int(c.fb)
	artifact_mode = "cap" if gm == "art_cap" else "none"
	XTianqiGear.XIANDAO_POXU = gm != "5198_raw_off"
	XTianqiGear.clear_effective_cache()
	var tpl := str(c.tpl)
	var roles := []
	for id in c.team:
		var r := TB.role_of(int(id))
		roles.append("输出" if r == "" or r == "均衡" else r)
	var tinfo := {"field": (c.team as Array).duplicate(), "helper": int(c.helper), "roles": roles + [TB.role_of(int(c.helper))]}
	var f := int(c.floor)
	var build_seed := base_seed + _tpl_offset(tpl) + f * 1000 + sd
	var built := _build_state(tpl, template_diff(tpl), tinfo, f, int(c.lv), "war", build_seed)
	var s: XState = built.state
	if int(c.solo) > 0:
		for i in range(1, 5):
			s.set_battle_slot(i, 0)
	var members := []
	for i in 5:
		var id := int(s.battle_slots[i]) if i < s.battle_slots.size() else 0
		if id > 0:
			members.append(s.actor(id))
	XState._become_current(s)
	var logic := VPLogic.new()
	var rec := _run_fight(s, int(c.troop), build_seed, logic)
	var n := float(maxi(1, members.size()))
	var atk := 0.0
	var mat := 0.0
	var mhp := 0.0
	for a in members:
		atk += a.param(2)
		mat += a.param(4)
		mhp += a.mhp
	XTianqiGear.XIANDAO_POXU = true
	XTianqiGear.clear_effective_cache()
	rec["atk"] = atk / n
	rec["mat"] = mat / n
	rec["mhp"] = mhp / n
	return rec


func _run_fight(s: XState, troop: int, sd: int, logic: XBattleLogic) -> Dictionary:
	seed(sd + 55555)
	logic.setup(troop, s, XBattleRandom.create(str(s.random_master)))
	logic.auto = true
	_drain(logic, logic.troop_events())
	var hp0 := 0.0
	for e in logic.enemies:
		if e.is_alive():
			hp0 += float(e.mhp)
	var done := 0
	var dealt := 0.0  # 累计有效伤害：每次行动／回合边界敌人总生命的净下降量（回血、召唤、护盾再生不倒扣）
	var prev_hp := hp0
	for _r in max_turns:
		if logic.is_over():
			break
		logic.start_turn()
		logic.take_turn_start_logs()
		var count := 0
		var first := true
		while count < 120:
			var u := logic.next_subject()
			_drain(logic, logic.troop_events(u if first else null))
			first = false
			if logic.is_over():
				break
			if u == null:
				break
			count += 1
			var cmd := [null, null] if logic.take_cleared(u) else logic.decide(u)
			logic.act(u, cmd[0], cmd[1])
			var cur := _enemy_hp(logic)
			dealt += maxf(0.0, prev_hp - cur)
			prev_hp = cur
			if logic.is_over():
				break
		if not logic.is_over():
			logic.end_turn()
			_drain(logic, logic.troop_events(null, true))
			prev_hp = _enemy_hp(logic)
		done += 1
	var won := logic.is_won()
	logic.end_battle(0 if won else 2)
	return {"dmg": dealt, "turns": done, "won": won}


static func _enemy_hp(logic: XBattleLogic) -> float:
	var t := 0.0
	for e in logic.enemies:
		if e.is_alive():
			t += maxf(0.0, float(e.hp))
	return t


## 被测法宝／神器：先走 T438 的默认配装（常规通用法宝＋词条、坐骑、成长神器 --artifact），再按 gear_mode 改栏位 13／17
func _equip_fabao_mount_artifact(s: XState, a: XActor, tpl: String, role: String, idx: int, is_helper: bool, rng: RandomNumberGenerator) -> String:
	var desc := super._equip_fabao_mount_artifact(s, a, tpl, role, idx, is_helper, rng)
	if is_helper:
		return desc
	var fslot := a.equip_slots().find(13)
	var aslot := a.equip_slots().find(17)
	var base_item = a.equips[fslot] if fslot >= 0 else null
	var is_main := idx == 0
	var lvl := fb_level_override
	match gear_mode:
		"none":
			if fslot >= 0:
				a.equips[fslot] = null
		"3557_aura", "3556_aura":
			_swap_fabao(a, fslot, 3557 if gear_mode == "3557_aura" else 3556, lvl, true)
		"base", "art_cap", "fabao_only", "5198_pouxu_1pc", "5198_raw_off":
			if cur_case.has("fb_tid"):
				_swap_fabao(a, fslot, int(cur_case.fb_tid), lvl, false)  # group 2：99 级 4543／4544 先穿上，再看 5198
			elif fslot >= 0 and base_item is Dictionary:
				_set_level(base_item, lvl)
			if gear_mode in ["5198_pouxu_1pc", "5198_raw_off"] and is_main and aslot >= 0:
				a.equips[aslot] = XGear.template("armor", 5198)
		"4575_own":
			_swap_fabao(a, fslot, 4575, lvl, false)
		"4544_planA", "4545_planA":
			_swap_fabao(a, fslot, 4544 if gear_mode == "4544_planA" else 4545, lvl, true)
		"4543_planC_1pc":
			if is_main:
				_swap_fabao(a, fslot, 4543, lvl, false)
			elif fslot >= 0 and base_item is Dictionary:
				_set_level(base_item, lvl)
		"other11_planA":
			_swap_fabao(a, fslot, int(OTHER_11[idx % OTHER_11.size()]), lvl, true)
	a.param_mark_dirty()
	return desc


static func _set_level(item: Dictionary, lvl: int) -> void:
	item.level = float(mini(lvl, int(XMagicWeapon.max_level(item))))
	item.exp = 0.0


func _swap_fabao(a: XActor, fslot: int, tid: int, lvl: int, with_aura: bool) -> void:
	if fslot < 0:
		return
	var it := XGear.template("armor", tid)
	_set_level(it, lvl)
	if with_aura:
		XTianqiAffixRoll.set_affixes(it, [{"key": "aura_fury", "tier": 4, "grade": "fine", "extra": {}, "growth": true}])
	a.equips[fslot] = it
