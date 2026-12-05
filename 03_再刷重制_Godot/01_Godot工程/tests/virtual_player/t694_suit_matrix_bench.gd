extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【小A·T694】套装 2C 续（每档一类＋全量 101 套）D271 五档基准队套装矩阵量数脚手架。
## 在 T438 D271 脚手架上跑，继承 T689 VP_TEST_MODE 护栏（日志必打 VP_TEST_MODE 关闭标记）。
## 只测不改游戏本体与数值表；不是专项（不在 tests/ 顶层，检查.sh 不跑）；单独跑务必带 --audio-driver Dummy 与临时 HOME。
##
## 附加参数：
##   --suit-mode=none|base|atk_final_52|atk_elem_52|def_pair|mixed_tier
##     none         默认：不改 D271 配装，用于 TEMPLATE=on/off 开关回归对照
##     base         无套装基线：清全队原版套装与七印套装计数（保留全部随机词条与白板）
##     atk_final_52 攻·伤害 5+2 上沿：184 剑心（5 件 3/4/5/6/7）＋36 王权（2 件 8/9），四阶 ×1.20
##     atk_elem_52  攻·本系 5+2 上沿：按各角色主输出属性配真实不冲突 5+2 对口套（物理 167+211、火 173+202、冰 174+203、地 175+205、雷 176+206、自然 177+222、奥术 178+207、神圣 179+209、暗 180+36），四阶上沿 ×1.26
##     def_pair     守·减承伤同穿封顶：104 庇护灵阵（3 件 5/7/8）＋183 律法（3 件 3/4/6），−19.0%（×0.81）
##     mixed_tier   每档一类混合套实测：输出位 183 律法（5 件：3 件 −10% 守＋5 件 +15% 攻）＋36 王权（2 件 +5% 攻），坦辅位 181 玄女（5 件：3 件异常抵抗 10%＋5 件生命回复 5%）
##   --tpl-on=0|1       XTianqiSuits.TEMPLATE 开关（默认 1）
##   --brand-links=0|1  XTianqiBrandRealm.LINKS_ENABLED 开关（默认 1，匹配 main 现网 dev.1020；1=含 3B 金骨 2→3 件取数，0=关 3B 联动纯 2C 2 件取数）

var suit_mode := "none"
var tpl_on := 1
var brand_links := 1
var _cur_tpl := ""

const ELEM_PAIRS := {
	1: [167, 211],  # 物理：北斗神拳 5 + 斩沉 2（纯 2C ×1.26；含金骨 ×1.32）
	2: [173, 202],  # 火焰：炎炎 5 + 火语 2（纯 2C ×1.26；含金骨 ×1.32）
	3: [174, 203],  # 寒冰：冰川 5 + 落冰 2（纯 2C ×1.26；含金骨 ×1.32 + 消耗 10%）
	4: [175, 205],  # 大地：地心 5 + 地鸣 2（纯 2C ×1.26；含金骨 ×1.32）
	5: [176, 206],  # 雷电：雷吟 5 + 雷扬 2（纯 2C ×1.26；含金骨 ×1.32）
	6: [177, 222],  # 自然：树界 5 + 嘤嘤怪的传承 2（纯 2C ×1.18；含金骨 ×1.24 + 消耗 15%）
	7: [178, 207],  # 奥术：绮丽 5 + 星辰 2（纯 2C ×1.18；含金骨 ×1.24 + 消耗 15%）
	8: [179, 209],  # 神圣：信仰 5 + 流光 2（纯 2C ×1.18；含金骨 ×1.24 + 消耗 15%）
	9: [180, 36],   # 黑暗：湮灭 5 + 王权 2（混穿纯 2C ×1.25；含金骨 ×1.30）
}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--suit-mode="):
			suit_mode = a.substr(12)
		elif a.begins_with("--tpl-on="):
			tpl_on = int(a.substr(9))
		elif a.begins_with("--brand-links="):
			brand_links = int(a.substr(14))
	XTianqiSuits.TEMPLATE = (tpl_on != 0)
	XTianqiSuits.PER_TIER = true
	XTianqiSuits.ATTACK_STANDALONE = true
	XTianqiBrandRealm.LINKS_ENABLED = (brand_links != 0)
	print("T694_BENCH|suit_mode=%s|tpl_on=%d|brand_links=%d|per_tier=1" % [suit_mode, tpl_on, brand_links])
	super._ready()


func _build_state(tpl: String, diff: String, tinfo: Dictionary, f: int, lv: int, ln: String, sd: int) -> Dictionary:
	_cur_tpl = tpl
	return super._build_state(tpl, diff, tinfo, f, lv, ln, sd)


func _fight_floor(s: XState, f: int, ln: String, sd: int) -> Dictionary:
	XState._become_current(s)
	var suit_log := []
	if suit_mode != "none":
		var probe_enemy := XEnemy.new()
		for a in s.battle_members():
			var dom := _dominant_elem(a)
			_inject_suits(a, dom)
			var p := XTianqiAffixBattle.personal(a)
			var am := XTianqiSuits.attack_mult(a, probe_enemy, dom)
			var dr := float(p.get("damage_reduction", 1.0))
			var hrg := float(p.get("hrg", 0.0))
			var sr := float(p.get("state_resist", 1.0))
			var jg := XTianqiBrandRealm.suit_piece_bonus(a)
			var tpls := XEquipSuits.active(a).filter(func(b): return b.has("tqTemplate")).map(func(b): return "%d:%s:%d" % [int(b.tqTemplate.suit), str(b.tqTemplate.kind), int(b.tqTemplate.step)])
			suit_log.append({"actor": int(a.actor_id), "dom": dom, "jingu": jg, "am": snappedf(am, 0.0001), "dr": snappedf(dr, 0.0001), "hrg": snappedf(hrg, 0.01), "sr": snappedf(sr, 0.0001), "tpls": tpls})
			print("T694_SUIT|%s|%s|%d|%d|%d|e%d|jg=%d|am=%.4f|dr=%.4f|hrg=%.1f|sr=%.4f|%s" % [
				suit_mode, _cur_tpl, f, sd, int(a.actor_id), dom, jg, am, dr, hrg, sr, ",".join(tpls)])
	var rec := super._fight_floor(s, f, ln, sd)
	rec["suit_mode"] = suit_mode
	rec["tpl_on"] = tpl_on
	rec["brand_links"] = brand_links
	if not suit_log.is_empty():
		rec["suit_snapshot"] = suit_log
	return rec


static func _dominant_elem(a: XActor) -> int:
	var counts := {}
	for sid in a.skill_ids:
		var sk := XDB.rec("Skills", int(sid))
		if sk.is_empty():
			continue
		var dmg: Dictionary = sk.get("damage", {})
		if not int(dmg.get("type", 0)) in [1, 5]:
			continue
		var eid := int(dmg.get("elementId", 0))
		if eid >= 1 and eid <= 9:
			counts[eid] = int(counts.get(eid, 0)) + 1
	var best := 1
	var best_n := 0
	for k in counts:
		if int(counts[k]) > best_n:
			best_n = int(counts[k])
			best = int(k)
	return best


func _inject_suits(a: XActor, dom_elem: int) -> void:
	# 先剥离已有原版套装与七印套装计数（把七印装备上的随机词条迁入 tianqi_affixes，不丢词条与白板）
	var by_et := {}
	for i in a.equips.size():
		var e = a.equips[i]
		if not (e is Dictionary) or e.is_empty():
			continue
		var c: Dictionary = e.duplicate(true)
		var eq: Dictionary = c.get("equipment", {}).duplicate(true) if c.get("equipment") is Dictionary else {}
		eq["suits"] = []
		c["equipment"] = eq
		if c.get("qiyin") is Dictionary and str(c.qiyin.get("kind", "")) == "set":
			var qa: Array = c.qiyin.get("affixes", []) if c.qiyin.get("affixes") is Array else []
			var ta: Array = c.get("tianqi_affixes", []) if c.get("tianqi_affixes") is Array else []
			for x in qa:
				if x is Dictionary:
					var xd: Dictionary = x.duplicate(true)
					if not xd.has("tier"):
						xd["tier"] = 4
					ta.append(xd)
			c["tianqi_affixes"] = ta
			c.erase("qiyin")
		a.equips[i] = c
		var et := int(c.get("etypeId", 0))
		if et > 0 and not by_et.has(et):
			by_et[et] = i

	var role := TB.role_of(int(a.actor_id))
	match suit_mode:
		"base":
			pass
		"atk_final_52":
			_tag_slots(a, by_et, [3, 4, 5, 6, 7], 184)
			_tag_slots(a, by_et, [8, 9], 36)
		"atk_elem_52":
			var pair: Array = ELEM_PAIRS.get(dom_elem, [167, 211])
			_tag_slots(a, by_et, [3, 4, 5, 6, 7], int(pair[0]))
			var s2_slots := [8, 9] if int(pair[1]) == 36 else [9, 10]
			_tag_slots(a, by_et, s2_slots, int(pair[1]))
		"def_pair":
			_tag_slots(a, by_et, [5, 7, 8], 104)
			_tag_slots(a, by_et, [3, 4, 6], 183)
		"mixed_tier":
			if role in ["坦克", "辅助"]:
				_tag_slots(a, by_et, [3, 4, 5, 6, 7], 181)
			else:
				_tag_slots(a, by_et, [3, 4, 5, 6, 7], 183)
				_tag_slots(a, by_et, [8, 9], 36)

	a.param_mark_dirty()
	a.param_refresh()
	a.refresh_passive()
	a.recover_all()


static func _tag_slots(a: XActor, by_et: Dictionary, etypes: Array, suit_id: int) -> void:
	for et in etypes:
		if not by_et.has(int(et)):
			continue
		var idx := int(by_et[int(et)])
		var c: Dictionary = a.equips[idx]
		var eq: Dictionary = c.get("equipment", {})
		var arr: Array = eq.get("suits", [])
		if not arr.has(suit_id):
			arr.append(suit_id)
		eq["suits"] = arr
		c["equipment"] = eq
		var meta: Dictionary = c.get("meta", {}) if c.get("meta") is Dictionary else {}
		if int(str(meta.get("req_level", "0"))) < 70:
			meta["req_level"] = "70"
		c["meta"] = meta
		a.equips[idx] = c
