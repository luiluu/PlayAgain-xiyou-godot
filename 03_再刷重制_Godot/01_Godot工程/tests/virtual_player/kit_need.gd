extends RefCounted
## 【cc·T1017】量数台子的配装：角色玩法靠门派、路线、专属法宝、专属衣服、随身道具、剧情招撑着的，在这里统一补上。所有台子共用，不各写各的。
## 用法：写完启封标记和种子先调 join（开局阵容重新入队）；升完级、进阶完调 learn（选武器、挑装备要看招，得在穿装备之前）；专属法宝穿完调 wear；建完档调 finish（刷光环共享、羁绊、领袖，再自检），没配全打印原因、停进程，不出数。
##
## 口径（协调 2026-12-31 定）：
## - 只给启封里真拿得到的；拿不到的在 GAPS 里列着，那是游戏里的缺口。
## - 28 层以上的毕业队都给；低层：剧情招过了那一层才给，练出来的按层数比例涨。
## - 招算学会；能叠层、练等级的照养成比例（炼狱 80%、证道 95%，标尺 LINEUP 的第五格），不拉满。三笠的锻炼是定档位用的（满 10 次才算超强者），照旧满。
## - 路线只取一条进基线，另外的在 ROUTES 里列着，以后单独量。
## - 专属武器跟真印武器抢一格，照拿真印，在 WEAPONS 里列着；专属心法占秘籍格，不配（狗逍遥只给万剑归二一招）。

const J := preload("res://modes/xiyou/core/tianqi_jinran.gd")
const L := preload("res://modes/xiyou/core/tianqi_fukong_relic.gd")
const ROLES := ["输出", "坦克", "辅助", "均衡"]
const OPEN_EXTRA := [180, 181, 182, 183]   # 要解锁的人，解锁了也得能量

## 过了这一层才有的剧情招：角色 → [[层, 学会的招, 忘掉的招, 换完的旁证]]（层＝变量 20 至少多少，即前一层已经打过）。
## 有第四格的是拿旧招换的（_swapped）：没换之前看旧招真在不在身上；换完旧招没了，看新招在、旁证也在。狗逍遥的心法邪练（公共事件 1053）拿第四阶给的 3632 去换，旁证 3520 是同一阶给的、换完还在
const STORY := {
	1: [[10, [4752], [3632], [3520]], [26, [6214], []]], 7: [[26, [6215], []]],
	12: [[8, [2839, 2840], [318]]],
	45: [[16, [6162], []]], 58: [[16, [6140, 6132], []]], 73: [[16, [6142, 6154], []]],
	41: [[16, [2845], []], [21, [2846], []], [26, [2847], []]], 42: [[16, [2845], []], [21, [2846], []], [26, [2847], []]],
	43: [[16, [2845], []], [21, [2846], []], [26, [2847], []]], 44: [[16, [2845], []], [21, [2846], []], [26, [2847], []]],
	104: [[20, [7490, 7491, 7492, 7493, 7494, 7495, 7496, 7497, 7498, 7499, 7500, 7501, 7502, 7520], []]],
	147: [[14, [10484, 10546], []], [21, [10481, 10482], []], [23, [10547, 10548], []], [27, [10489, 7506], []],   # 13、20、22、26 层各两位剑修
		[29, [10494, 7505, 10485, 10486, 10487, 10488], [10481, 10484, 10489, 10483]]],   # 28 层两位；赢了学会 10494，放出来（公共事件 9026）才换成三尊
	148: [[16, [10532, 10529], []], [19, [10533], []], [21, [10534], []], [24, [10535], []], [28, [10537, 10528], []]],
	163: [[5, [10615], []]],
	164: [[20, [10566, 10568], [9943, 10562, 10563, 10564, 10565, 10567]]],
}
## 到了等级就能学的：角色 → [[等级, 学会, 忘掉]]
const BY_LEVEL := {
	41: [[35, [3700, 3705, 2843], []]], 42: [[35, [3700, 2841], []]], 43: [[35, [3700, 3704], []]], 44: [[35, [3700, 3701], []]],
	71: [[10, [2498, 2511, 2518], [2524, 2525]], [30, [2528], [2526]], [40, [2535, 2534], [2527]]],
	87: [[45, [5843], [5844]]],   # 突破要生命上限 10 万，启封 45 级早过了
	88: [[10, [5911], []], [15, [5920], []], [30, [5893], []], [45, [5903], []], [50, [5907], []], [60, [5892, 5914, 5923, 5925], []]],   # 老版本复制流：四个普通拷贝挑物攻系伤害高的；进阶四学完次数不加，剩下的四招能一直选
	91: [[40, [7481, 7471, 7476, 7478], []]],
	93: [[1, [7113], []], [15, [7097], []], [20, [7098], []], [25, [7099, 7100], []], [30, [7101], []], [35, [7102], []], [45, [7103], []],
		[50, [7104, 7105, 7106], []], [60, [7107, 7108], []], [75, [7110], []]],
	103: [[55, [7088, 7091], []]],
	99: [[2, [8071], [8061]], [15, [8004, 8014], [8062]], [30, [8024], [8063]], [45, [8034], [8064]], [60, [8044], [8065]], [75, [8054], [8066]]],
	149: [[35, [10604], []], [50, [10606], []], [70, [10609], []], [80, [10611], []], [81, [10612], [10604, 10605, 10606, 10607, 10608, 10609, 10610, 10611]]],
}
## 练出来的：总级数、满级要多少次的那个变量和每级门槛。招号＝first＋级数−1（中间有跳号的写 ids）
## lv＝入门那招几级才学会，没到就没得练
const TRAIN := {
	3: {"ids": [[4397], [4398], [4399], [4400], [4401], [4402], [4403], [4404], [4405], [4406], [4407], [4408]], "note": "十二信徒"},
	22: {"ids": [[3769, 3780], [3770, 3781], [3771, 3782], [3772, 3783], [3773, 3784], [3774, 3785], [3775, 3786], [3776, 3787], [3777, 3788]],
		"drop0": [3768, 3779], "lv": 30, "vars": [316], "need": [500, 1500, 3000, 5000, 7500, 10500, 14000, 18000, 22500], "note": "挥拳"},
	58: {"levels": 20, "vars": [375], "steps": [[5, 6128], [10, 6129], [15, 6130], [20, 6131]], "note": "六灭秘本"},   # steps：练到第几级顺带学会（公共事件 1314）
	79: {"ids": [[4415], [4416], [4417], [4418], [4419], [4420], [4421], [4422], [4423], [4424]], "vars": [366, 367],
		"need": [200, 500, 1000, 2000, 5000, 10000, 15000, 20000, 25000, 30000], "keep": [4375, 4376, 4377, 4378, 4379], "note": "练武、练气"},
	142: {"ids": [[10579], [10580], [10581], [10582], [10583], [10585], [10586], [10587], [10588], [10589, 10590]], "drop0": [10113], "lv": 35, "note": "神农琉璃功"},
}
const TRAIN_FULL_FLOOR := 28   # 这一层起按养成比例给足，之前按层数折
const SWORDS := {14: [1584, 1585], 21: [1580, 1581], 23: [1586, 1587], 27: [1588, 1589], 29: [1582, 1583]}   # 狂千年争锋赢下的剑，照地图事件在哪一层
## 招式要消耗的道具。只有萝卜能随时花钱买（公共事件 682，5 万精魂 10 根，15 级学会买）；酒、野钢草、两种茶都靠低概率掉落，备不备得够说不准，
## 基线一律不给，要看「一直够用」的上限就带 --supply 另跑一栏（结果行 supply＝free），两种不混
const BUY := {77: [1722, 15]}
const BUY_N := 10   # 28 层以前按买一次算，之后给足
const ITEMS := {1: [915], 74: [514], 77: [1722], 109: [2892, 2893]}
const ITEM_N := 99
const KING_FLOOR := 20   # 咩咩子成王要 19 层古龙祭坛的魂
## 九选一、十二选一的专属法宝拿哪件（没写的照台子原来那件）
const PICK := {99: 4994}
const ROBE_LEVEL := 35
const ROBE_SLOT := 4

## 不进基线的另一条路线，以后单独量
const ROUTES := {
	99: "唐门以外八派（8001～8009，T848 有整套量法）", 181: "本体、赤形态", 182: "本体（没成王）", 93: "水之呼吸", 164: "真·自在极意功", 174: "其余十四件天衣",
	71: "水、土、木、金四系阵法", 79: "凌霄志（要忘掉酒泪祭）；问剑那一套", 82: "春风以外三种", 2: "戴帽", 56: "作战模式", 74: "玄牛气劲、金钟罩", 86: "太极拳", 149: "每级另一个天赋（只在 80 级前有差）", 159: "炮、斧换着用",
	3: "另外十一件袖声系列", 105: "海神三叉戟", 88: "全新遁术流派（和复制流二选一）、复制流另外六个普通拷贝",
}
## 启封里拿不到的（游戏缺口，另外修）：[角色, 招, 为什么]
const GAPS := []
## 专属武器让给了真印武器的（「可以晚点」的对照组）：会给招、改打法的在 WEAPON_ACTIVE
const WEAPON_ACTIVE := [148, 152, 154, 179, 104, 165]

static var legacy := OS.get_cmdline_user_args().has("--legacy-kit")   # 对照用：照 T1017 之前的配法
static var supply := OS.get_cmdline_user_args().has("--supply")   # 无限补给那一栏
static var soft := false
static var last_errors := []


static func stage(n: int, f: int, pct: int) -> int:
	return floori(n * pct * mini(f, TRAIN_FULL_FLOOR) / (100.0 * TRAIN_FULL_FLOOR))


## 开局阵容照真玩家重新入队：台子拿 new_game 建档时启封标记还没写，前四个人没走号角入队，少了入队给的招和东西（助力位是后加的，一直是对的）。
## 写完 flags.tianqi、种子、进度之后，升级之前调；已经入过队的不动
static func join(s: XState, ids: Array) -> void:
	if legacy:
		return
	s.party.clear()
	s.battle_slots = [0, 0, 0, 0, 0]
	XTianqi._joining = true
	for id in ids:
		s.actors.erase(int(id))
		s.add_actor(int(id))
	XTianqi._joining = false


## 入队该给的招（号角公共事件里的）。进阶、剧情会拿走的不算少
static func _join_bad(s: XState, a: XActor, w: Dictionary) -> Array:
	var id := int(a.actor_id)
	var g := XTianqi.horn_gifts(id)
	var bad := []
	if (XTianqi._MODULE_JOIN.has(id) or not g.gear.is_empty() or not g.skills.is_empty()) and not (s.flags.tianqi.get(XTianqi.JOIN_GIFTS_KEY, []) as Array).has(id):
		bad.append("join:%d" % id)
	var lost: Array = w.forget.duplicate()
	for r in XAdvance.rows().filter(func(r): return int(r.actor) == id):
		lost.append_array(r.forget)
	for sid in g.skills:
		if not a.skill_ids.has(int(sid)) and not lost.has(int(sid)):
			bad.append("join_skill:%d:%d" % [id, sid])
	return bad


## 拿旧招换新招的那一格成不成立：换之前要旧招全在身上，只有旁证不算；换完要新招和旁证都在
static func _swapped(r: Array, has: Array) -> bool:
	var all := func(ids): return ids.all(func(x): return has.has(x))
	return all.call(r[2]) or all.call(r[1]) and all.call(r[3])


## 这个人在这一层、这个养成比例该有的：{learn, forget, vars, items}。has＝他现在会的招，认要先会的那一格
static func want(id: int, f: int, lv: int, pct: int, has: Array) -> Dictionary:
	var learn := []
	var forget := []
	var vars := {}
	for r in STORY.get(id, []).filter(func(r): return f >= int(r[0]) and (r.size() < 4 or _swapped(r, has))) + BY_LEVEL.get(id, []).filter(func(r): return lv >= int(r[0])):
		forget.append_array(r[2])
		learn = learn.filter(func(x): return not (r[2] as Array).has(x))
		learn.append_array(r[1])
	if TRAIN.has(id) and (id != 58 or f >= 16) and lv >= int(TRAIN[id].get("lv", 0)):
		var t: Dictionary = TRAIN[id]
		var n := stage(int(t.get("levels", (t.get("ids", []) as Array).size())), f, pct)
		if n > 0 and t.has("ids"):
			learn.append_array(t.ids[n - 1])
			forget.append_array(t.get("drop0", []))
			for i in (t.ids as Array).size():
				if i != n - 1:
					forget.append_array(t.ids[i])
			learn.append_array((t.get("keep", []) as Array).slice(0, n))
		for st in t.get("steps", []):
			if n >= int(st[0]):
				learn.append(st[1])
		for v in t.get("vars", []):
			if n > 0:
				vars[v] = int(t.need[n - 1]) if t.has("need") else n
	if id == 147:
		for k in SWORDS:
			if f >= int(k):
				for v in SWORDS[k]:
					vars[v] = 1
	return {"learn": learn, "forget": forget, "vars": vars, "items": goods(id, f, lv)}


## 备多少道具：[[道具, 个数]]
static func goods(id: int, f: int, lv: int) -> Array:
	if supply:
		return ITEMS.get(id, []).map(func(it): return [it, ITEM_N])
	if BUY.has(id) and lv >= int(BUY[id][1]):
		return [[BUY[id][0], ITEM_N if f >= TRAIN_FULL_FLOOR else BUY_N]]
	return []


## 芙空的异化要 35 级，咩咩子成王要 50 级、打过 19 层；没到就是本来的样子
static func route_of(id: int, f: int, lv: int) -> String:
	if id == XTianqiFukong.ACTOR_FUKONG:
		return "fukong_alien" if lv >= 35 else "fukong_base"
	return "miemiezi_king" if lv >= XTianqiMiemiezi.KING_LEVEL and f >= KING_FLOOR else "miemiezi_base"


static func pct_of(s: XState) -> int:
	return load("res://tests/virtual_player/ladder_build.gd").pct(str(s.flags.tianqi.difficulty))


static func learn(s: XState, a: XActor, f: int) -> void:
	if legacy:
		return
	var id := int(a.actor_id)
	var w := want(id, f, int(a.level), pct_of(s), a.skill_ids)
	for sid in w.forget:
		if a.skill_ids.has(int(sid)):
			a.forget_skill(int(sid))
	for sid in w.learn:
		a.learn_skill(int(sid))
	for v in w.vars:
		s.set_variable(int(v), w.vars[v])
	for it in w.items:
		s.gain_item(int(it[0]), int(it[1]))
	if id == XTianqiFukong.ACTOR_FUKONG:
		XTianqiFukong.test_free_route = true   # 选路锁死后，测试反复切路线的口子
		XTianqiFukong.set_fukong_route(a, route_of(id, f, int(a.level)).trim_prefix("fukong_"))
	elif id == XTianqiFukong.ACTOR_MIEMIEZI:
		XTianqiFukong.set_miemiezi_king(a, route_of(id, f, int(a.level)) == "miemiezi_king")
	a.refresh_passive()


static func _worn(a: XActor) -> Dictionary:
	var slot := a.equip_slots().find(13)
	var it = a.equips[slot] if slot >= 0 else null
	return it if it is Dictionary else {}


## 本命法宝、天衣。法宝等级、浸染照台子原来那件搬过来
static func wear(s: XState, a: XActor) -> void:
	if legacy:
		return
	var id := int(a.actor_id)
	var slot := a.equip_slots().find(13)
	var old := _worn(a)
	var legal: Array = J.legal_bases(id)
	var base := int(PICK.get(id, 0))
	if base == 0 and not legal.has(int(old.get("base", old.get("id", 0)))) and not legal.is_empty():
		base = int(legal[0])
	if slot >= 0 and not old.is_empty() and base > 0 and base != int(old.get("base", old.get("id", 0))):
		var it := XGear.template("armor", base)
		it.level = float(mini(int(old.get("level", 1)), int(XMagicWeapon.max_level(it))))
		it.exp = 0.0
		it["instanceId"] = str(old.get("instanceId", "kit_fb_%d" % id))
		if old.has(J.FIELD):
			it[J.FIELD] = old[J.FIELD]
		a.equips[slot] = it
	if id in XTianqiFukong.ACTORS and slot >= 0 and a.equips[slot] is Dictionary:
		if str(a.equips[slot].get("instanceId", "")) == "":
			a.equips[slot]["instanceId"] = "kit_fb_%d" % id
		(J.book(s).bound as Dictionary)[str(id)] = a.equips[slot].instanceId
		if id == XTianqiFukong.ACTOR_FUKONG:
			L.set_form(a.equips[slot], XTianqiFukong.route_of(s))
		else:
			L.sync_skull(s)
	if id == XYunshang.ACTOR and int(a.level) >= ROBE_LEVEL:
		s.gain_gear("armor", XYunshang.ROBE_FIRST, 1)
		XEquipment.change(s, a, a.equip_slots().find(ROBE_SLOT), s.gear[s.gear.size() - 1])
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()


## 开放的角色有没有没登记定位的
static func roles_bad() -> Array:
	var TB: GDScript = load("res://tests/virtual_player/team_builder.gd")
	var out := []
	for tier in [XTier.WEAK, XTier.STRONG, XTier.SUPER]:
		for id in XTianqiSkills.ids(tier, true) + OPEN_EXTRA:
			var bad := "role:%d" % int(id)
			if not XTianqi._disabled(int(id)) and not ROLES.has(TB.raw_role(int(id))) and not out.has(bad):
				out.append(bad)
	return out


## 建完的档逐人核一遍，返回没配上的（空＝全配上）
static func check(s: XState, f: int) -> Array:
	var bad := roles_bad()
	if XPartySkills.records(s).get("share", {}).get("members", []) != XSkillShare.slots(s):
		bad.append("share：没刷光环共享")
	if solo(s) and not XLeadActor.ranks(XPartySkills.records(s)).is_empty():
		bad.append("lead：单人台带着领袖技")
	for a in s.battle_members():
		var id := int(a.actor_id)
		var w := want(id, f, int(a.level), pct_of(s), a.skill_ids)
		bad.append_array(_join_bad(s, a, w))
		for sid in w.learn:
			if not a.skill_ids.has(int(sid)):
				bad.append("skill:%d:%d" % [id, sid])
		for sid in w.forget:
			if a.skill_ids.has(int(sid)) and not w.learn.has(sid):
				bad.append("old_skill:%d:%d" % [id, sid])
		for v in w.vars:
			if int(s.variable(int(v))) != int(w.vars[v]):
				bad.append("var:%d:%d" % [id, v])
		for it in w.items:
			if s.item_count(int(it[0])) < int(it[1]):
				bad.append("item:%d:%d" % [id, it[0]])
		for it in ITEMS.get(id, []):
			if s.item_count(int(it)) > 0 and not w.items.any(func(x): return int(x[0]) == int(it)):
				bad.append("item_extra:%d:%d" % [id, it])
		var fb := _worn(a)
		var legal: Array = J.legal_bases(id)
		if a.equip_slots().has(13) and not legal.is_empty() and not legal.has(int(fb.get("base", fb.get("id", 0)))):
			bad.append("fabao:%d:%s" % [id, fb.get("base", "空")])
		if PICK.has(id) and int(fb.get("base", fb.get("id", 0))) != int(PICK[id]):
			bad.append("pick:%d" % id)
		if id in XTianqiFukong.ACTORS:
			var form := XTianqiFukong.form_of(a)
			var saved: bool = XTianqiFukong.route_of(s) == "alien" if id == XTianqiFukong.ACTOR_FUKONG else XTianqiMiemiezi.is_king_saved(s)
			if form != route_of(id, f, int(a.level)) or saved != (form in ["fukong_alien", "miemiezi_king"]):
				bad.append("route:%d:%s" % [id, form])
			if id == XTianqiFukong.ACTOR_FUKONG and int(fb.get("base", 0)) != int(L.FORM_OF_ROUTE[XTianqiFukong.route_of(s)]):
				bad.append("route:181:法宝 %s" % fb.get("base", 0))
		if id == XYunshang.ACTOR and int(a.level) >= ROBE_LEVEL and not a.equip_list().any(func(e): return XYunshang.is_robe(e)):
			bad.append("robe:174")
	return bad


## 单人台：出战栏只站一个人。人和人比的时候领袖技不算——一队只有第一位能带，单人台里却人人都是第一位，会让带领袖技的约 30 人虚高 3%～5%
static func solo(s: XState) -> bool:
	return XSkillShare.slots(s).filter(func(x): return int(x) > 0).size() <= 1


## 单人台要真的清掉了才写 off；组队看现在的第一位，不看换人前留下的旧记录
static func lead_of(s: XState) -> String:
	var ranks := XLeadActor.ranks(XPartySkills.records(s))
	if solo(s) and not legacy and ranks.is_empty():
		return "off"
	var slots := XSkillShare.slots(s)
	return "on" if not slots.is_empty() and XLeadActor.skill_of(int(slots[0])) > 0 and not ranks.is_empty() else "none"


## 建档最后一步：照玩家在整队页点「完成」刷一遍队伍技能（光环共享、羁绊、领袖），再核配全没有。以前所有台子都没跑过这一步，自己带的全队光环没算进去
static func finish(s: XState, f: int) -> void:
	if not legacy:
		XPartySkills.finish(s)
		if solo(s):
			var rec: Dictionary = XPartySkills.records(s).get("lead", {})
			for id in rec.get("learners", []):
				s.actor(int(id)).forget_skill(XLeadActor.ranks(XPartySkills.records(s))[1])   # 只忘领袖技这一步学会的，本来就会的不动
			rec.clear()
		for a in s.battle_members():
			a.param_mark_dirty()
			a.refresh_passive()
			a.recover_all()
	guard(s, f)


## 开战前：装备换过的话再刷一次（游戏里 BattleManager.startBattle 前也跑）
static func battle_start(s: XState) -> void:
	if not legacy:
		XPartySkills.battle_start(s)


## 建完档调。没配全就打印原因、当场停掉进程（退出码非 0），后面一条数都不会出
static func guard(s: XState, f: int) -> void:
	last_errors = [] if legacy else check(s, f)
	if last_errors.is_empty() or soft:
		return
	printerr("KIT_ERROR 第 %d 层没配全：%s" % [f, " | ".join(last_errors)])
	OS.kill(OS.get_process_id())
