extends "res://tests/virtual_player/t687_weapon_bench.gd"
## 【cc·T687】全角色单人木桩：养成叠满（套装＋符文之语＋宝珠＋3C，配法借 t687_recount_bench 的 _overlay，一律按输出配），同种子只切旧合用顶 CAP_NINE。
## 峰值探针的配装不带套装／宝珠／符文之语，碰不到旧顶，量不出拆顶涨多少，所以补这一台。木桩、装备口径同武器台（证道、75 级、31 层、12 回合）。
## --ids=<号,…> --seeds=3 --turns=12 --out=<json>
## --eq-elem-cap=<百分数>：假设给「原版装备」线补元素分线额度（只在本进程改内存里的 split_caps，不动游戏），只跑拆顶一种，结果记在 eqcap
const RB := preload("res://tests/virtual_player/t687_recount_bench.gd")
var ids := []
var out_file := ""
var eq_elem_cap := -1
var full := false
var rb


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ids="):
			ids = Array(a.substr(6).split(",")).map(func(x): return int(x))
		elif a.begins_with("--out="):
			out_file = a.substr(6)
		elif a.begins_with("--eq-elem-cap="):
			eq_elem_cap = int(a.substr(14))
	super()


func _weapon(_which: String, _key: String, s: XState, _sd: int) -> Dictionary:
	var a: XActor = s.battle_members()[0]
	rb._build_3c(s, "full_uncap")
	last_overlay = rb._overlay(s)
	return a.equips[0] if a.equips[0] is Dictionary else {}

var last_overlay := []


func _run() -> void:
	XMessageBox.auto = true
	CT.JOIN_ALL = true
	XGojo.unlock_override = 1  # 没解锁的三人也量（只在本进程，同 k_calibrate）
	for id in [181, 182]:
		XTianqiPlaceholders.unlock_override[id] = true
	rb = RB.new()
	XTianqiBrandRealm.ENABLED = true
	XTianqiBrandRealm.DAOFA_ENABLED = true
	XTianqiBrandRealm.LINKS_ENABLED = true
	XTianqiRunewords.ENABLED = true
	XTianqiRunewords.STANDALONE = true
	XTianqiSuits.TEMPLATE = true
	XTianqiSuits.PER_TIER = true
	XTianqiSuits.ATTACK_STANDALONE = true
	XTianqiOrbs.TABLE = true
	XTianqiOrbs.SMALL_ON = true
	XTianqiOrbs.ATTR_CAP = true
	XTianqiLedger.POOL_ORB = true
	XTianqiLedger.SPLIT_CAPS = true
	if eq_elem_cap >= 0:
		XTianqiLedger.split_caps().lines.equip["element_pct"] = eq_elem_cap
	var rows := []
	for id in ids:
		var gear: Dictionary = CT.floor_gears([id], [30], 3, 6, 20261210, func(_f): return 75, "zhengdao").get(30, {})
		if not gear.has(id):
			print("T687FULL_SKIP|%d" % id)
			continue
		for r in gear[id]:
			r.slot = int(r.slot)
		var row := {"actor": id, "uncap": [], "cap": [], "acts": []}
		if eq_elem_cap >= 0:
			row = {"actor": id, "eqcap": [], "eq_elem_cap": eq_elem_cap}
		for i in seeds:
			for on in ([false] if eq_elem_cap >= 0 else [false, true]):
				XTianqiLedger.CAP_NINE = on
				XTianqiOrbs.clear_cache()
				var o := _one(int(id), gear, "zhanfeng", "full", "", 7730 + i * 101)
				if eq_elem_cap >= 0:
					row.eqcap.append(o.dpt)
					continue
				row["cap" if on else "uncap"].append(o.dpt)
				if not on:
					row.acts.append(o.acts)
		row["overlay"] = last_overlay
		rows.append(row)
		if eq_elem_cap >= 0:
			print("T687FULL_EQ|%d|eqcap=%s" % [id, str(row.eqcap)])
		else:
			print("T687FULL|%d|uncap=%s|cap=%s|acts=%s" % [id, str(row.uncap), str(row.cap), str(row.acts)])
		var f := FileAccess.open(out_file, FileAccess.WRITE)
		f.store_string(JSON.stringify(rows))
		f.close()
	XTianqiLedger.CAP_NINE = false
	rb.free()
	print("T687FULL_DONE")
	get_tree().quit()
