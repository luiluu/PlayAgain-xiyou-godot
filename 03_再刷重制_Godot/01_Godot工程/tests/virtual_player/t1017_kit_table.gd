extends "res://tests/virtual_player/t445_book_probe.gd"
## 【cc·T1017】配装表：开放的 156 人逐人在每个建档器里建一遍，核 kit_need.gd 要的都配上没有，并导出实际的招、法宝、衣服、武器。
## 参数：--out=<jsonl>  --ids=1,99  --boss=28（首领实战那支队建哪几层，正式量 28,31,36）  --ladder=5,10,16,20,28,36（进度标尺那几层）  --neg（反例：故意拿掉一样，核自检抓不抓得到）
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
	var boss: Node = load("res://tests/virtual_player/t984_group_b_boss.gd").new()   # B28 用首领实战台子自己的建档函数，跟正式量的是同一支队
	boss.use_ladder = true
	if args.has("--neg"):
		bad = _neg()
		ids = []
	for id in ids if not args.has("--no-ab") else []:
		bad += _dump(fh, _lianyu_state(id), [id], "A36")
		var mates: Array = boss.MATES.map(func(m): return m if m != id else 12)
		for f in Array(_arg("boss", "28").split(",")).map(func(x): return int(x)):
			bad += _dump(fh, boss._build_state("C", "lianyu", {"field": [id] + mates, "roles": boss.ROLES, "helper": boss.HELPER if id != boss.HELPER else 12}, f, D271.floor_level_cap(f), "war", 20261229 + f * 1000 + 1).state, [id], "B%d" % f)
	for f in Array(_arg("ladder", "5,10,16,20,28,36").split(",")).filter(func(x): return x != ""):   # 五个人一队，一次核五个
		for i in range(0, ids.size(), 5):
			var team: Array = ids.slice(i, i + 5)
			for m in [102, 13, 120, 12, 6]:
				if team.size() < 5 and not team.has(m):
					team.append(m)
			bad += _dump(fh, LB.build(int(f), "lianyu", "lianyu", team.slice(0, 4), team[4], 1017).state, ids.slice(i, i + 5), "L" + f)
	boss.free()
	print("KIT_BAD %d" % bad)
	get_tree().quit(0 if bad == 0 else 1)


func _dump(fh: FileAccess, s: XState, who: Array, k: String) -> int:
	var bad := 0
	for id in who:
		var a := s.actor(int(id))
		var mine := NEED.last_errors.filter(func(x): var p := str(x).split(":"); return p.size() < 2 or not p[1].is_valid_int() or int(p[1]) == int(id))
		print("KIT|%d|%s|%s" % [id, k, "OK" if mine.is_empty() else " ".join(mine)])
		bad += 0 if mine.is_empty() else 1
		fh.store_line(JSON.stringify({"id": id, "b": k, "lv": int(a.level), "rank": XAdvance.rank(s, id), "mhp": roundi(a.mhp), "atk": roundi(a.param(2)), "mat": roundi(a.param(4)), "skills": a.skill_ids, "items": NEED.ITEMS.get(id, []).filter(func(i): return s.item_count(int(i)) > 0).map(func(i): return [i, s.item_count(int(i))]), "form": XTianqiFukong.form_of(a), "bad": mine, "shared": XSkillShare.shared_ids(XPartySkills.records(s)),
			"eq": range(a.equips.size()).filter(func(i): return a.equips[i] is Dictionary and not a.equips[i].is_empty()).map(func(i): return [int(a.equip_slots()[i]), int(a.equips[i].get("base", a.equips[i].get("id", 0))), str(a.equips[i].get("name", ""))])}))
	fh.flush()
	return bad


## 每条：建一个配全的档，拿掉一样，自检必须报出那一样
func _neg() -> int:
	var cases := [
		[99, func(s, a): a.forget_skill(8014), "skill:99:8014"], [181, func(s, _a): XTianqiFukong.set_fukong_route(s.actor(181), "base"), "route:181"],
		[182, func(s, _a): XTianqiFukong.set_miemiezi_king(s.actor(182), false), "route:182"], [77, func(s, _a): s.gain_item(1722, -99), "item:77:1722"],
		[1, func(s, _a): s.gain_item(915, 99), "item_extra:1:915"], [1, func(_s, a): a.learn_skill(3632), "old_skill:1:3632"], [153, func(_s, a): a.forget_skill(1242), "join_skill:153:1242"], [153, func(s, _a): s.flags.tianqi.join_gifts = [], "join:153"], [58, func(_s, a): a.forget_skill(6129), "skill:58:6129"], [147, func(s, _a): s.set_variable(1583, 0), "var:147:1583"],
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
	# 狗逍遥拿 3632 换 4752（返修3，小o P3-2）：[身上的招, 给不给]。只有旁证 3520 不算
	for x in [[[3520], false], [[3520, 3632], true], [[3520, 4752], true], [[4752], false], [[], false]]:
		var give: bool = NEED.want(1, 28, 70, 80, x[0]).learn.has(4752)
		print("NEG|换招|身上 %s|%s" % [x[0], "抓到" if give == x[1] else "漏了"])
		missed += int(give != x[1])
	return missed
