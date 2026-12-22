extends "res://tests/virtual_player/t527_trade_probe.gd"
## 【cc·T687】二次复量：全角色峰值。沿用 T527／T501 炼狱探针口径（t445 --book-build=lianyu --noisy），只多一个
## 试验开关 --cap-nine=0|1：在本进程内存里设 XTianqiLedger.CAP_NINE（N07 九线合用旧顶），代码默认值不动。
## 同一角色、同一种子跑 0 和 1 两遍，r_cap ＝ 峰值(0) ÷ 峰值(1)；不传时与 T527 探针逐字相同。
## 不是专项（不在 tests/ 顶层）。用法同 t527_trade_probe，多 --cap-nine=0|1；全库量要加 --force-all-tiers：
##   godot --headless --audio-driver Dummy --path <工程> -s res://tests/test_main_loop.gd \
##     res://tests/virtual_player/t687_peak_probe.tscn -- --tier=all --actors=... --book-build=lianyu --noisy --seed=1 --cap-nine=0 --out=<json>

var cap_nine_arg := -1


## T838 改前对照：--t838=0 时在本进程内存里关掉 T838 全部开关（装备元素顶、防具终态、收高、生命算伤、止戈、斩风钝锋、五条悟法杖），代码默认值不动
static func t838_off_from_args() -> void:
	if not OS.get_cmdline_user_args().has("--t838=0"):
		return
	XTianqiBase.TUNE_T838A = false
	XTianqiBase.TUNE_T838B = false
	XTianqiLedger.EQUIP_ELEM_CAP = false
	XTianqiGear.ARMOR_FINAL = false
	XTianqiBreaker.ZHANFENG_HALF_HIT = false
	XTianqiBreaker.DUNFENG_CRIT_CAP = false
	XTianqiQiyinEffects.ZHIGE_T838 = false
	XGojo.STAFF = false
	XTianqiSkills.reload_table()
	print("T838|off")


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cap-nine="):
			cap_nine_arg = int(a.substr(11))
	if cap_nine_arg >= 0:
		XTianqiLedger.CAP_NINE = cap_nine_arg != 0
	t838_off_from_args()
	print("T687_PEAK|cap_nine=%s" % str(XTianqiLedger.CAP_NINE))
	super._ready()


func _run() -> void:
	super._run()
	report["cap_nine"] = XTianqiLedger.CAP_NINE
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(report, " "))


## 补量：没有任何改写伤害招的人（93 炭治郎、117 绯红蔷薇、146 苍龙破晓）T527 口径直接跳过（K_SKIP no_damage_row）。
## --raw-fallback 时，按他们战斗里真能放的敌方招（含普攻，原公式）各量一遍取最大；别的人不受影响。
func _measure_lianyu(s: XState, a: XActor, tier: String) -> Dictionary:
	var best := super._measure_lianyu(s, a, tier)
	if not best.is_empty() or not OS.get_cmdline_user_args().has("--raw-fallback"):
		return best
	var id := int(a.actor_id)
	var snapshot := s.to_dict().duplicate(true)
	var battle_seed := 20261117 + id + seed_off
	var logic := _lianyu_battle(s, a, battle_seed)
	var skills: Array = logic.battle_skills(a).duplicate()
	logic.end_battle()
	if not skills.any(func(x): return int(x.id) == 1):
		skills.append(XDB.rec("Skills", 1))
	for sk in skills:
		if not XSmartAI.for_opponent(sk) or not int(sk.get("damage", {}).get("type", 0)) in [1, 2, 5, 6]:
			continue
		for row in _lianyu_cast_peaks(snapshot, id, sk, battle_seed, false).values():
			print("T687_RAW|%d|%d %s|%d" % [id, int(sk.id), str(sk.get("name", "")), int(row.peak)])
			if best.is_empty() or int(row.peak) > int(best.peak):
				best = row
	if not best.is_empty():
		best["raw_fallback"] = true
	return best



## T687 R1 两个补量参数（缺省都不生效，原量数逐字不变）：
## --mat-weapon：能拿法杖／书的人一律发法杖（没有法杖发书）。原来的挑法按「穿装备前物攻、魔攻哪个高」选，有些人主招吃魔攻却被发了物攻武器。
## --staff-180：只在本进程内存里让 180 五条悟的职业能拿法杖（职业照 172 宿傩复制，武器类只有匕首、太刀）。
func _weapon_for(a: XActor) -> String:
	var args := OS.get_cmdline_user_args()
	if int(a.actor_id) == XGojo.ACTOR and args.has("--staff-180"):
		var c: Dictionary = XDB.rec("Classes", XGojo.CLASS)
		if not c.traits.any(func(x): return int(x.code) == 51 and int(x.dataId) == 6):
			c.traits.append({"code": 51, "dataId": 6, "value": 0})
			a.param_mark_dirty()
	if args.has("--mat-weapon"):
		var wt := a.traits_set(51)
		for k in ["staff", "book"]:
			for x in XTianqiQiyinGear.weapon_types():
				if str(x.get("key", "")) == k and wt.has(int(x.get("wtype_id", -1))):
					return k
	return super._weapon_for(a)
