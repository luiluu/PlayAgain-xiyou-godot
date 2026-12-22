extends "res://tests/virtual_player/t527_trade_probe.gd"
## T848：小明（99 号）九派逐派复量。口径完全沿用 T527／T445 炼狱探针（36 层单木桩、毕业装、换伤支），只补一件事：
## 小明的招要读门派记忆才有，所以建档选武器那一步按 --sect= 把这一派的前世今生和二～六阶学上，拿本门武器、配本门元素的秘籍。
## 一个进程里按 --sect= × --seeds= 逐个量：
##   godot --headless --audio-driver Dummy --path <工程> -s res://tests/test_main_loop.gd res://tests/virtual_player/t848_sect_probe.tscn -- \
##     --tier=all --actors=99 --book-build=lianyu --noisy --trade=all --force-all-tiers --sect=1,2,9 --seeds=10 --out=<json>
const NAMES := ["", "佛门", "蜀山", "绿帽", "唐门", "斧头", "玄心", "混元", "圣光", "龙虎"]
const WEAPON := ["", "blunt", "sword", "bow", "dagger", "axe", "staff", "fist", "staff", "book"]
const ELEM := [1, 8, 1, 6, 9, 1, 7, 1, 8, 5]

var sect := 1
var sects: Array = [1, 2, 3, 4, 5, 6, 7, 8, 9]
var seeds := 10
var fabao := 0  # --fabao=4992：换一件专属法宝（混搭量数），0＝本门那件
static var mix := ""  # --mix=99577：二～六阶各读哪一派（混搭量数）；武器、秘籍、法宝按 --sect=


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sect="):
			sects = Array(arg.trim_prefix("--sect=").split(",")).map(func(x): return int(x))
		elif arg.begins_with("--seeds="):
			seeds = int(arg.trim_prefix("--seeds="))
		elif arg.begins_with("--mix="):
			mix = arg.trim_prefix("--mix=")
		elif arg.begins_with("--fabao="):
			fabao = int(arg.trim_prefix("--fabao="))
	super._ready()


static func learn_sect(a: XActor, g: int) -> void:
	if mix.length() == 5:
		a.learn_skill(8071)
		for t in 5:
			for sid in [8000 + int(mix[t]), 8011 + t * 10 + int(mix[t]) - 1] + ([8085] if mix[t] == "2" else []):
				a.learn_skill(int(sid))
		return
	for sid in [8071, 8000 + g, 8010 + g, 8020 + g, 8030 + g, 8040 + g, 8050 + g] + ([8085] if g == 2 else []):
		a.learn_skill(int(sid))


func _weapon_for(a: XActor) -> String:
	if int(a.actor_id) != 99:
		return super._weapon_for(a)
	learn_sect(a, sect)
	_own_fabao(99)
	_own[99] = fabao if fabao > 0 else 4990 + sect  # 九件专属法宝都写着小明，默认只会取到佛门那件；这里换成本门的
	return WEAPON[sect]


func _auto_loadout(a: XActor) -> Array:
	var list := super._auto_loadout(a)
	if int(a.actor_id) != 99:
		return list
	var main := int(NATURE_BOOK[ELEM[sect]])
	list = list.filter(func(x): return int(x) != main and int(x) != int(NATURE_BOOK[7]))
	list.push_front(main)
	for x in [490, 2471, 2472]:
		if list.size() < XTianqiSecrets.limit(a) and not list.has(x):
			list.append(x)
	return list.slice(0, XTianqiSecrets.limit(a))


## 强制量只量这一派学到的招（全表里还有另外八派的，配装不对、量了也没意义）
func _lianyu_cast_peaks(snapshot: Dictionary, id: int, sk: Dictionary, battle_seed: int, forced: bool) -> Dictionary:
	var sid := int(sk.id)
	if id == 99 and forced and sid / 10 >= 800 and sid / 10 <= 805 and sid % 10 != sect and mix == "":
		return {}
	return super._lianyu_cast_peaks(snapshot, id, sk, battle_seed, forced)


func _measure(id: int, tier: String) -> Dictionary:
	if id != 99:
		return super._measure(id, tier)
	var out := {}
	var keep := {}
	for g in sects:
		sect = int(g)
		var per := {}  # 招 → 各种子的整次施放合计
		var best := []
		for n in range(1, seeds + 1):
			seed_off = n
			var row := super._measure(id, tier)
			if row.is_empty():
				continue
			keep = row
			best.append(int(row.peak))
			var one := {}
			for r in row.lianyu.cast_peaks + row.lianyu.forced_main:
				var k := "%d %s" % [int(r.input_skill), str(r.input_name)]
				one[k] = maxi(int(one.get(k, 0)), int(r.peak))
			for k in one:
				per[k] = per.get(k, []) + [one[k]]
		var res := {"best": _stat(best), "skills": {}}
		for k in per:
			res.skills[k] = _stat(per[k])
		out[NAMES[sect]] = res
		print("T848 %s 等效万 主招 %s ｜ %s" % [NAMES[sect], _show(res.best), ", ".join(res.skills.keys().map(func(k): return "%s %s" % [k, _show(res.skills[k])]))])
	report["sects"] = out
	return keep


static func _stat(v: Array) -> Dictionary:
	if v.is_empty():
		return {}
	var s := v.duplicate()
	s.sort()
	var m := s.size() / 2
	return {"n": s.size(), "min": s[0], "med": s[m] if s.size() % 2 else (s[m - 1] + s[m]) / 2, "max": s[-1]}


## 等效＝显示伤害÷0.4（D148／T822 同一口径），单位万
static func _show(d: Dictionary) -> String:
	return "%.1f（%.1f～%.1f）" % [d.med / 4000.0, d.min / 4000.0, d.max / 4000.0] if not d.is_empty() else "没量到"
