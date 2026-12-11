class_name XTianqiJinranText
extends RefCounted
## 【cc·天启篇·未经审查】法宝浸染的显示文字（T603 J5）：词条说明、说明卡行、失败后果。只管启封；数字全从 tianqi_data/jinran.json 现读，
## 幅度走 XTianqiJinran.amp（浓的 25% 已算进去），再照实际结算的封顶（单下 hit_cap_pct、挡灾 cap_pct）压一次，写出来的就是打出来的。

## 词条说明模板：{a} 幅度、{t} 次数／回合、其余是 jinran.json 里同名字段
const DESC := {
	"suiji": "每回合首次出手命中后，器灵追击一次，造成攻击 {a}% 的伤害。",
	"suihen": "命中时在敌人身上留下一道裂痕，积满 {need} 道便会崩碎，造成攻击 {a}% 的伤害。每回合至多 {per_turn} 次。",
	"yishi": "击倒敌人时，溢出伤害的 {a}% 袭向另一名敌人。每回合至多 {per_turn} 次。",
	"canguang": "倒下后器灵不散，每回合末攻击一名敌人，造成攻击 {a}% 的伤害，持续 {t} 回合，复活时消散。每场 {per_battle} 次。",
	"tunyan": "每场战斗，器灵吞下敌人最先施加的 {a} 个减益。",
	"dangzai": "队友单次所受伤害超过生命上限 {line_pct}% 时，替其挡下 {a}%。每场 {t} 次，全队至多 {team} 次。",
	"buzhu": "自身行动前，战技值低于 {below} 则恢复 {a} 点。",
	"manying": "法宝达到当前等级上限时，其余词条效果提升 {a}%。",
	"juyi": "每有一名出战队友穿戴本命法宝，其余词条效果提升 {a}%，至多计 {max} 名。",
	"wuding": "每场战斗随机显现一条出手或护主词条，其效果提升 {a}%。",
}
## 幅度是「攻击的百分之几」的词条：单下伤害封顶 hit_cap_pct
const HIT_KEYS := ["suiji", "suihen", "canguang"]
const SLOT_MARK := ["①", "②", "③"]
## 品阶色：异痕、蚀纹、异态、异构
const TIER_COLORS := [Color("a9b6c5"), Color("76c8df"), Color("e8ab61"), Color("e7afe8")]
const CARD_TEXT := "#e6e6e6"
const CARD_DIM := "#8c8c8c"


static func tier_color(tier: int) -> Color:
	return TIER_COLORS[clampi(tier, 1, TIER_COLORS.size()) - 1]


## 词条名，浓的带标记：「随击（浓）」
static func entry_name(e) -> String:
	if not e is Dictionary:
		return ""
	return str(XTianqiJinran.affix(str(e.get("key", ""))).get("name", "")) + ("＋" if str(e.get("tone", "")) == "nong" else "")


## 这条在这一品阶显示的幅度（封顶后）
static func shown_amp(e, tier: int) -> int:
	if not e is Dictionary:
		return 0
	var key := str(e.get("key", ""))
	var v := XTianqiJinran.amp(e, tier)
	var d := XTianqiJinran.data()
	if HIT_KEYS.has(key) and int(d.get("hit_cap_pct", 0)) > 0:
		v = mini(v, int(d.hit_cap_pct))
	var cap := int(XTianqiJinran.affix(key).get("cap_pct", 0))
	return mini(v, cap) if cap > 0 else v


static func _at(v, tier: int) -> int:
	if v is Array:
		return int(v[clampi(tier, 1, v.size()) - 1]) if not v.is_empty() else 0
	return int(v)


static func entry_desc(e, tier: int) -> String:
	if not e is Dictionary:
		return ""
	var key := str(e.get("key", ""))
	var row := XTianqiJinran.affix(key)
	var args := {"a": shown_amp(e, tier), "team": int(XTianqiJinran.data().get("dangzai_team_cap", 0))}
	for k in row:
		if row[k] is float or row[k] is int:
			args[k] = int(row[k])
	for k in ["turns", "times"]:
		if row.has(k):
			args["t"] = _at(row[k], tier)
	return str(DESC.get(key, "")).format(args)


## 第几格到哪一阶开
static func unlock_tier(slot: int) -> int:
	for t in range(1, XTianqiJinran.MAX_TIER + 1):
		if XTianqiJinran.slot_count(t) >= slot:
			return t
	return XTianqiJinran.MAX_TIER


## 三格各是什么：[{slot, state: on／sleep／pending／empty／lock, entry}]（窗口、说明卡同一份）
static func slots(j: Dictionary) -> Array:
	var out := []
	var tier := int(j.get("tier", 1))
	var arr: Array = j.get("slots") if j.get("slots") is Array else []
	var p = j.get("pending")
	for i in XTianqiJinran.SLOTS:
		var e = arr[i] if i < arr.size() else null
		var row := {"slot": i + 1, "state": "empty", "entry": e}
		if p is Dictionary and int(p.get("slot", 0)) == i + 1 and str(p.get("kind", "")) == "pick":
			row.state = "pending"
		elif e is Dictionary:
			row.state = "on"
		elif i + 1 == XTianqiJinran.SLEEP_SLOT and j.get("sleeping") is Dictionary:
			row.state = "sleep"
			row.entry = j.sleeping
		elif XTianqiJinran.slot_count(tier) < i + 1:
			row.state = "lock"
		out.append(row)
	return out


## 一格写成一句
static func slot_line(row: Dictionary, tier: int) -> String:
	var mark := str(SLOT_MARK[int(row.slot) - 1])
	match str(row.state):
		"on":
			return "%s %s　%s" % [mark, entry_name(row.entry), entry_desc(row.entry, tier)]
		"sleep":
			return "%s %s　沉睡 · 升至%s苏醒" % [mark, entry_name(row.entry), XTianqiJinran.tier_name(unlock_tier(int(row.slot)))]
		"pending":
			return "%s 尚未选择" % mark
		"lock":
			return "%s %s解锁" % [mark, XTianqiJinran.tier_name(unlock_tier(int(row.slot)))]
	return "%s ——" % mark


## 这一步失败会怎样（p：XTianqiJinran.preview 的结果，j：本命的 jinran）
static func fail_text(p: Dictionary, j: Dictionary) -> String:
	if int(p.rate) >= 100:
		return "必定成功"
	if int(p.fail_to) == int(p.tier):
		return "失败：品阶不变"
	var t := "失败：退回%s" % XTianqiJinran.tier_name(int(p.fail_to))
	var sl := int(p.get("sleeps", 0))
	if sl > 0 and j.slots[sl - 1] is Dictionary:
		t += "，「%s」沉睡" % entry_name(j.slots[sl - 1])
	return t


## 说明卡（XHelpCard.content／detail_rows 末尾接）：本命的品阶和词条行；不是本命、开关关、西游档为空。
## 行首的 ◆ 让新界面的详情牌把它们归进「词条」一节（XSkinTemplatePage.help_sections）
static func card_rows(obj: Dictionary, size := 18) -> Array:
	var s := XState.current
	if not XTianqiJinran.on(s) or not XTianqiJinran.is_benming(s, obj):
		return []
	var j := XTianqiJinran.state_of(obj)
	var tier := int(j.get("tier", 1))
	var out := [["◆品阶：%s" % XTianqiJinran.tier_name(tier), size, tier_color(tier).to_html(false).insert(0, "#"), false, 0]]
	for row in slots(j):
		if str(row.state) == "lock" or str(row.state) == "empty":
			continue
		out.append(["◆器灵" + slot_line(row, tier), size, CARD_TEXT if str(row.state) == "on" else CARD_DIM, false, 0])
	return out
