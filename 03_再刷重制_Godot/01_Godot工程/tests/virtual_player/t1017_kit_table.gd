extends "res://tests/virtual_player/t445_book_probe.gd"
## 【cc·T1017】配装表：开放的 156 人逐人在每个建档器里建一遍，核 kit_need.gd 要的都配上没有，并导出实际的招、法宝、衣服、武器。
## 参数：--out=<jsonl>  --ids=1,99  --ladder=5,10,16,20,28,36（进度标尺那几层）  --neg（反例：故意拿掉一样，核自检抓不抓得到）
##   --hard＝不放行，反例那条真停进程（退出码非 0）
## 输出 KIT|角色|台子|OK 或缺的；末行 KIT_BAD <条数>

const TB := preload("res://tests/virtual_player/team_builder.gd")
const LB := preload("res://tests/virtual_player/ladder_build.gd")


func _arg(k: String, d: String) -> String:
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--%s=" % k):
			return x.substr(k.length() + 3)
	return d


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t1017kit_%d" % OS.get_process_id(), false)
	var args := OS.get_cmdline_user_args()
	XTianqiFukong.test_free_route = true
	XGojo.unlock_override = 1
	XTianqiPlaceholders.unlock_override = {181: true, 182: true, 183: true}
	level = D271.floor_level_cap(LIANYU_FLOOR)
	gear_level = level - 1
	fabao_level = FABAO
	brand_pct = 75.0
	book_build = LIANYU
	force_all = true
	tier_arg = "all"
	NEED.soft = not args.has("--hard")
	var ids: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/virtual_player/t984_roster.json")).keys().map(func(x): return int(x))
	ids.sort()
	if _arg("ids", "") != "":
		ids = Array(_arg("ids", "").split(",")).map(func(x): return int(x))
	var fh := FileAccess.open(_arg("out", "user://t1017_kit.jsonl"), FileAccess.WRITE)
	var bad := 0
	var pre := D271.new()
	pre.verbose = false
	if args.has("--neg"):
		bad = _neg()
		ids = []
	for id in ids:
		var field := [id]
		for m in [102, 13, 120, 12]:
			if m != id and field.size() < 4:
				field.append(m)
		var roles := field.map(func(x): return TB.role_of(int(x)))
		var tries := {"A36": func(): return _lianyu_state(id), "B28": func(): return pre._build_d271_state("C", "lianyu", {"field": field, "roles": roles, "helper": 6 if id != 6 else 71}, 28, D271.floor_level_cap(28), "war", 1017, {}).state}
		for f in _arg("ladder", "5,10,16,20,28,36").split(","):
			tries["L" + f] = func(): return LB.build(int(f), "lianyu", "lianyu", field, 6 if id != 6 else 71, 1017).state
		for k in tries:
			var s: XState = tries[k].call()
			var a := s.actor(id)
			print("KIT|%d|%s|%s" % [id, k, "OK" if NEED.last_errors.is_empty() else " ".join(NEED.last_errors)])
			bad += 0 if NEED.last_errors.is_empty() else 1
			fh.store_line(JSON.stringify({"id": id, "b": k, "lv": int(a.level), "mhp": roundi(a.mhp), "atk": roundi(a.param(2)), "mat": roundi(a.param(4)), "skills": a.skill_ids, "bad": NEED.last_errors, "shared": XSkillShare.shared_ids(XPartySkills.records(s)),
				"eq": range(a.equips.size()).filter(func(i): return a.equips[i] is Dictionary and not a.equips[i].is_empty()).map(func(i): return [int(a.equip_slots()[i]), int(a.equips[i].get("base", a.equips[i].get("id", 0))), str(a.equips[i].get("name", ""))])}))
			fh.flush()
	pre.free()
	print("KIT_BAD %d" % bad)
	get_tree().quit(0 if bad == 0 else 1)


## 每条：建一个配全的档，拿掉一样，自检必须报出那一样
func _neg() -> int:
	var cases := [
		[99, func(s, a): a.forget_skill(8014), "skill:99:8014"], [181, func(s, _a): XTianqiFukong.set_fukong_route(s.actor(181), "base"), "route:181"],
		[182, func(s, _a): XTianqiFukong.set_miemiezi_king(s.actor(182), false), "route:182"], [1, func(s, _a): s.gain_item(915, -99), "item:1:915"],
		[174, func(_s, a): a.equips[a.equip_slots().find(4)] = null, "robe:174"], [96, func(_s, a): a.equips[a.equip_slots().find(13)] = null, "fabao:96"],
		[22, func(s, _a): s.set_variable(316, 0), "var:22:316"], [12, func(_s, a): a.learn_skill(318), "old_skill:12:318"],
		[3, func(s, _a): s.party_skills = {}, "share"],
		[2, func(s, _a): XLeadActor.refresh(s, XPartySkills.records(s)), "lead"],   # 2 号有领袖技，单人台不许带
		[1, func(_s, _a): XTianqiBase.line_data().placeholders.erase("182"), "role:182"],   # 改的是全局表，放最后
	]
	var missed := 0
	for c in cases:
		var s := _lianyu_state(int(c[0]))
		if not NEED.last_errors.is_empty():
			print("NEG|%d|建出来就不对 %s" % [c[0], NEED.last_errors])
			missed += 1
		c[1].call(s, s.actor(int(c[0])))
		NEED.guard(s, LIANYU_FLOOR)
		var hit := NEED.last_errors.any(func(x): return str(x).begins_with(c[2]))
		print("NEG|%d|%s|%s|%s" % [c[0], c[2], "抓到" if hit else "漏了", NEED.last_errors])
		missed += 0 if hit else 1
	return missed
