extends RefCounted
## T893 面板对账：新面板伤害行写的倍率、段数、主次目标，跟木桩上实放的每一段比，差 3% 以上就红。
## 面板写法（一项一行）：[主目标 |其余 |起手 |随机一名敌人 ][每段 ]<公式>[ · N 段][ · 浮动 ±N%]；其余还可写「各吃 N%」「每段 N% · N 段」「一半」「按扩散结算」。
const TOL := 0.03
const STAT := {"最大生命": 0, "最大魔法": 1, "物攻": 2, "物抗": 3, "魔攻": 4, "魔抗": 5, "行动速度": 6, "幸运": 7}
const NAME := "(最大生命|最大魔法|物攻|物抗|魔攻|魔抗|行动速度|幸运|双抗)"

static var _line := RegEx.create_from_string("^(主目标 |其余 |起手 |随机一名敌人 )?(每段 )?(.*?)(?: · (\\d+) 段)?(?: · 浮动 ±[\\d.]+%)?$")
static var _term := RegEx.create_from_string("^" + NAME + "(各)?(?:×([\\d.]+)|([\\d.]+)%)?(?:×耗掉的魔法比例)?$")
static var _top := RegEx.create_from_string("^(.+)取高×([\\d.]+)$")
static var _step := RegEx.create_from_string("(×[\\d.]+)(?:／[\\d.]+)+")  # 「×1／2／3」分档写的：台上按最低一档搭场面，对第一个数
static var _pct := RegEx.create_from_string("^(?:各吃)?([\\d.]+)%$")


## 一行 → {who 主目标/其余/起手/空, each 写了每段, n 段数（没写为 1）, v 每段公式值, rate 其余按主目标几成, free 写明按别处结算, ok 读得懂}
static func read(line: String, params: Array) -> Dictionary:
	var m := _line.search(line)
	var out := {"who": m.get_string(1).strip_edges(), "each": m.get_string(2) != "", "n": maxi(1, int(m.get_string(4))), "seg": m.get_string(4) != "", "v": 0.0, "rate": 0.0, "free": false, "ok": true}
	var body := _step.sub(m.get_string(3).replace(" ", ""), "$1", true)
	var p := _pct.search(body)
	if out.who == "其余" and p != null:
		out.rate = p.get_string(1).to_float() / 100.0
	elif out.who == "其余" and body == "一半":
		out.rate = 0.5
	elif out.who == "其余" and body == "按扩散结算":
		out.free = true
	else:
		var v := value(body, params)
		out.ok = v > 0.0
		out.v = v
	return out


## 公式值；读不懂返回 0
static func value(body: String, params: Array) -> float:
	var v := 0.0
	for t in body.split("＋"):
		var h := _top.search(t)
		if h != null:
			var best := 0.0
			for s in h.get_string(1).split("、"):
				best = maxf(best, value(s, params))
			if best <= 0.0:
				return 0.0
			v += best * h.get_string(2).to_float()
			continue
		var m := _term.search(t)
		if m == null:
			return 0.0
		var k := m.get_string(3).to_float() if m.get_string(3) != "" else m.get_string(4).to_float() / 100.0 if m.get_string(4) != "" else 1.0
		for i in [3, 5] if m.get_string(1) == "双抗" else [int(STAT[m.get_string(1)])]:
			v += k * float(params[i])
	return v


## 一招的出入，没有就空。row：{panel, own [[技能号, 第几个敌人, 打出的数, 公式值]…], params, scope, spec}
static func judge(row: Dictionary) -> Array:
	var bad := []
	var own: Array = (row.own as Array).filter(func(h): return int(h[1]) >= 0)
	if own.is_empty():
		return ["放出来没有伤害"]
	if (row.panel as Array).is_empty():
		return ["面板没有伤害行"]
	var main := {}
	var rest := {}
	for l in row.panel:
		var r := read(str(l), row.params)
		if not r.ok:
			return ["伤害行读不懂：%s" % l]
		if r.each != r.seg:
			bad.append("「每段」和「· N 段」没有同时写")
		if r.who == "其余":
			rest = r
		elif main.is_empty():
			main = r
		else:
			bad.append("多出一行伤害")
	if main.is_empty():
		return ["没有主目标那一行"]
	var tag := str(row.get("tag_target", ""))
	var random: bool = int(row.scope) in [3, 4, 5, 6]
	var all: bool = int(row.scope) == 2 or tag.contains("全体") and not tag.contains("＋")  # 标签写了全体：没有「其余」行就是每个敌人都照主行挨
	var by := [[], [], []]
	for h in own:
		by[0 if random else int(h[1])].append(h)
	# 模块自己把合计平分到各段的（cap_hits），分摊已在终态乘区里除掉，量到的一段就是合计
	var split := 1.0
	if row.spec.get("damage") is Dictionary and main.n > 1:
		split = maxf(1.0, float(row.spec.damage.get("cap_hits", 1)))
	_seg(bad, "", by[0], main.n, main.v * split)
	for at in [1, 2]:
		if random:
			break
		if rest.is_empty():
			if all:
				_seg(bad, "其余", by[at], main.n, main.v * split)
			elif tag.contains("随机"):  # 随机几名不同的敌人，每名照主行挨
				if not by[at].is_empty():
					_seg(bad, "其余", by[at], main.n, main.v * split)
			elif not by[at].is_empty():
				bad.append("其余敌人也挨了 %d 段，面板没写" % by[at].size())
		elif rest.free:
			if by[at].is_empty():
				bad.append("写了其余，实际没打到")
		elif rest.rate > 0.0:
			var a := 0.0
			var b := 0.0
			for h in by[0]:
				a += float(h[2])
			for h in by[at]:
				b += float(h[2])
			var c: float = b / a / rest.rate * (float(main.n) / float(rest.n) if rest.seg else 1.0) if a > 0.0 else 0.0
			if rest.seg and by[at].size() != rest.n:
				bad.append("其余写 %d 段，实际 %d 段" % [rest.n, by[at].size()])
			if absf(c - 1.0) > TOL:
				bad.append("其余倍率和实际差 ×%.2f" % c)
		else:
			_seg(bad, "其余", by[at], rest.n, rest.v * split, by[0])
	var once := []
	for b in bad:
		if not once.has(b):
			once.append(b)
	return once


static func _seg(bad: Array, who: String, hs: Array, n: int, want: float, main := []) -> void:
	if hs.size() != n:
		bad.append("%s写 %d 段，实际 %d 段" % [who, n, hs.size()])
	for h in hs:
		var k := float(h[3]) / want
		if k <= 0.0:
			bad.append("%s有一段没有结算明细" % who)
		elif absf(k - 1.0) > TOL:
			bad.append("%s倍率和实际差 ×%.2f" % [who, k])
