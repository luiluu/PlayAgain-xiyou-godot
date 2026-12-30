extends Node
## 【cc·T992】进度标尺建档器专项：1～36 层五档的人数、装备等级、七印、号卷、养成线折算照 4.2 表。不打仗。
## --dump=<json>：把每格的建档报告写出来（填交付单那张表用）；--floors=… 只查几层

const LB := preload("res://tests/virtual_player/ladder_build.gd")

var ok := 0
var bad := 0


func _ready() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t992_%d" % OS.get_process_id())
	_run.call_deferred()


func _c(cond: bool, what: String) -> void:
	if cond:
		ok += 1
	else:
		bad += 1
		print("  ✗ ", what)


func _run() -> void:
	XMessageBox.auto = true
	var floors: Array = [1, 11, 22, 31, 32, 36]   # 其余层用 --floors 上云端分片跑
	var dump := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dump="):
			dump = a.substr(7)
		elif a.begins_with("--floors="):
			floors = Array(a.substr(9).split(",")).map(func(x): return int(x))
	var reps := []
	for f in floors:
		for d in LB.DIFFS:
			var t := LB.pick_team(d, 7)
			_c(not t.is_empty(), "%s 抽得出队" % d)
			if t.is_empty():
				continue
			var tiers := t.team.map(func(x): return XTianqiSkills.tier_of(int(x), true)) as Array
			var spec: Array = LB.LINEUP[d]
			_c(tiers.count(XTier.SUPER) == spec[0] and tiers.count(XTier.STRONG) == spec[1] and tiers.count(XTier.WEAK) == spec[2] and XTianqiSkills.tier_of(t.helper, true) == LB.HELPER_TIER[spec[3]], "%s 人数" % d)
			var t0 := Time.get_ticks_msec()
			var b := LB.build(f, d, d, t.team, t.helper, 7)
			print("T992_CELL %d %s fb=%d empty=%d sealed=%d ms=%d" % [f, d, b.report.fallback, b.report.empty, b.report.sealed, Time.get_ticks_msec() - t0])
			_check(b, f, d, d)
			reps.append(b.report)
	_c(LB.names_bad().is_empty(), "写死的键都查得到：" + str(LB.names_bad()))
	for key in ["raven", "nanoha", "liuying"]:   # 成长三人：层数往上、练度往上都不许倒退，跨 24 层不许跳
		for i in LB.DIFFS.size():
			for f in range(1, 37):
				var v := LB.growth_count(key, f, LB.DIFFS[i])
				_c(f == 1 or v >= LB.growth_count(key, f - 1, LB.DIFFS[i]), "%s %d层 %s 比上一层低" % [key, f, LB.DIFFS[i]])
				_c(i == 0 or v >= LB.growth_count(key, f, LB.DIFFS[i - 1]), "%s %d层 %s 比低一档低" % [key, f, LB.DIFFS[i]])
				_c(f == 1 or f == 32 or v - LB.growth_count(key, f - 1, LB.DIFFS[i]) <= 0.2 * float(XTianqiGrowth.actor_row(key).base), "%s %d层 %s 单层跳太多" % [key, f, LB.DIFFS[i]])
		_c(LB.growth_count(key, 28, "xunchang") < LB.growth_count(key, 24, "zhengdao"), key + " 28 层寻常不该高过 24 层证道")
	for p in [[25, 65], [26, 65], [27, 70], [28, 70], [29, 75], [33, 75], [34, 80], [36, 81]]:   # 26 层（敌群 462）打完开 70；31～33 层被 XTianqiSummit.clamp 截在 75
		_c(LB.cap_level(p[0]) == p[1] and preload("res://tests/virtual_player/baseline_dps.gd").level_cap(p[0]) == p[1], "%d 层等级上限 %d" % p)
	# 下沿：队不变、练度低一档
	var t2 := LB.pick_team("zhengdao", 3)
	var hi: Dictionary = LB.build(30, "zhengdao", "zhengdao", t2.team, t2.helper, 3).report
	var lo: Dictionary = LB.build(30, "zhengdao", LB.lower("zhengdao"), t2.team, t2.helper, 3).report
	_c(lo.actors.map(func(x): return x.id) == hi.actors.map(func(x): return x.id) and lo.prac == "lianyu" and lo.diff == "zhengdao", "下沿同队换练度")
	_c(lo.scrolls == 5 and hi.scrolls == 6, "下沿号卷 5、上沿 6：%d %d" % [lo.scrolls, hi.scrolls])
	_c(lo.actors[0].book_cap == hi.actors[0].book_cap, "秘籍格跟难度不跟练度")
	_c(lo.actors.all(func(x): return x.affix < x.affix_cap), "下沿词条没拉满")
	var w := LB.pick_team("zhengdao", 5, true)
	_c(w.team.all(func(x): return XTianqiSkills.tier_of(int(x), true) == XTier.WEAK), "四弱者全是弱者")
	var same := LB.build(22, "lianyu", "lianyu", t2.team, t2.helper, 9)
	LB.clear_cache()
	_c(JSON.stringify(same.report) == JSON.stringify(LB.build(22, "lianyu", "lianyu", t2.team, t2.helper, 9).report), "同种子逐位相同")
	# 自检真会报：拔光一个人的宝珠、把七印套装的印记改成不认识的，都要报出来
	var st: XState = LB.build(36, "zhengdao", "zhengdao", t2.team, t2.helper, 9).state
	var vic: XActor = st.battle_members()[0]
	var vr: Dictionary = LB.build(36, "zhengdao", "zhengdao", t2.team, t2.helper, 9).report.actors[0]
	XState._become_current(st)
	_c(LB.effects_bad(vic, vr).is_empty(), "没动过的人自检干净：" + str(LB.effects_bad(vic, vr)))
	for e in vic.equips:
		if e is Dictionary and e.has("augmentSlotItems"):
			e.augmentSlotItems = e.augmentSlotItems.map(func(_x): return XOrbs.NONE)
		if e is Dictionary and e.get("qiyin") is Dictionary and str(e.qiyin.get("kind", "")) == "set":
			e.qiyin.seal = "gone"
	vic.param_mark_dirty()
	vic.refresh_passive()
	var hit := LB.effects_bad(vic, vr)
	_c(hit.any(func(x): return x.begins_with("orb_set:")) and hit.any(func(x): return x.begins_with("seal_set:")), "共鸣、七印没生效要报：" + str(hit))
	if dump != "":
		var fh := FileAccess.open(dump, FileAccess.WRITE)
		fh.store_string(JSON.stringify(reps))
		fh.close()
	print("TEST_RESULT=" + JSON.stringify({"passed": ok, "total": ok + bad}))
	get_tree().quit(1 if bad else 0)


func _check(b: Dictionary, f: int, d: String, prac: String) -> void:
	var s: XState = b.state
	var rep: Dictionary = b.report
	var tag := "%d层 %s" % [f, d]
	var p := LB.pct(prac)
	_c(s.battle_members().size() == 4 and s.helper() != null, tag + " 4 人＋助力位")
	_c(rep.missing.is_empty(), tag + " 缺：" + str(rep.missing))
	_c(rep.empty == 0 or f < 11, tag + " 有栏没挑到：" + str(rep.actors.map(func(r): return r.empty_slots)))   # 双手武器封的副手另记 sealed
	var seen := {}
	var dup := false
	for a in s.battle_members():
		var got := XTianqiTrumpet.learned(a)
		_c(got.size() <= XTianqiTrumpet.limit(a), tag + " 号卷不超个人上限")
		for n in got:
			dup = dup or seen.has(n)
			seen[n] = true
	_c(not dup, tag + " 号卷全队不重复")
	_c(seen.size() == LB.scroll_total(f, prac), "%s 号卷 %d 卷，应 %d" % [tag, seen.size(), LB.scroll_total(f, prac)])
	for r in rep.actors:
		var at := "%s #%d" % [tag, r.id]
		_c(r.req.all(func(x): return x <= LB.gear_level(f)), at + " 装备等级不越级")
		if f <= 31:
			_c(r.qiyin == 0 and r.myth == 0, at + " 31 层及以下没有七印、神话")
			_c(r.affix == r.affix_cap * p / 100, "%s 词条 %d/%d" % [at, r.affix, r.affix_cap])
		if f == 31 and d in ["jiusi", "lianyu", "zhengdao"]:
			_c(r.req.min() >= 70 and r.grade.min() == 5 and r.fallback == 0, "%s 一身不朽池最高：%s %s" % [at, r.req, r.grade])
		_c(r.main_lv > 0, at + " 主力招有等级")
		if f >= 32 and prac in ["lianyu", "zhengdao"]:
			_c(r.qiyin >= 5, "%s 七印成套 %d" % [at, r.qiyin])
			_c(r.main_lv >= (13 if prac == "zhengdao" else 10), "%s 主力招 %d 级" % [at, r.main_lv])
		if f >= 32 and prac in ["xunchang", "jianxian"]:
			_c(r.qiyin == 0 and r.myth == 0, at + " 寻常、艰险没有七印神话")
		_c(r.books == r.book_cap, "%s 秘籍格 %d/%d" % [at, r.books, r.book_cap])
		_c(r.orbs == LB.take(r.orb_cap, prac, f), "%s 宝珠 %d/%d" % [at, r.orbs, r.orb_cap])
		if f >= 11:
			_c(r.orb_set == 3 and r.orb_key == r.orb_need[0], "%s 职责共鸣 3 件：要 %s，实得 %s %d 件" % [at, r.orb_need[0], r.orb_key, r.orb_set])
		_c(r.crown in [0, int(XTianqiGear.table().artifact_cap.crown_bonus_pct)], at + " 魔冠读表")
		_c(r.skill_lv >= mini(XTianqiSkillLevel.cap(s), LB.take(XTianqiSkillLevel.cap(s), prac, f)), at + " 技能等级")
	# 量基准每打一遍都从存档字典复制一份：存读一次，能力值和招式等级不许变
	var back := XState.from_dict(s.to_dict().duplicate(true))
	XState._become_current(back)
	for i in 4:
		var x: XActor = s.battle_members()[i]
		var y: XActor = back.battle_members()[i]
		y.recover_all()
		var pa := range(8).map(func(k): return roundi(y.param(k)))
		XState._become_current(s)
		_c(pa == range(8).map(func(k): return roundi(x.param(k))), "%s #%d 存读后能力值不变" % [tag, x.actor_id])
		_c(LB.skill_list(x) == LB.skill_list(y), "%s #%d 存读后招式不变" % [tag, x.actor_id])
		XState._become_current(back)
	XState._become_current(s)
	_c(rep.training == LB.take(mini(10, f / 3), prac, f), tag + " 修炼")
