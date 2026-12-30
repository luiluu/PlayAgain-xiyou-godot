extends RefCounted
## 虚拟玩家的养成里「直接调游戏逻辑」的部分（Kyo 2026-11-13：养成不要求逐键操作）。
## 每个函数做的都是菜单里玩家点得到的操作，调的是菜单背后的同一个函数（XOrbs／XRace），不改数值、不跳过条件：
## 材料不够、条件不满足时游戏逻辑自己会拒绝。返回这次做了什么（给报告用的一行行文字）。
## 走路、对话、战斗、换装仍由 virtual_player.gd 按键完成；抽奖是走到希禾面前选「自定义单抽」，只有数量框用 XCasinoBatch.begin 代填。


## 宝珠坊：领暂存和退回的宝珠 → 残片换神秘珠 → 鉴定 → 镶嵌或用高阶替换低阶（按角色定位与同族 3 颗上限） → 分解多余低阶珠再换
static func _orb_score(a: XActor, id: int, fam_used: Dictionary) -> float:
	var sp := XOrbs.spec(id)
	if sp.is_empty():
		return 0.5
	var fi := int(sp.get("family", -1))
	var rank := int(sp.get("rank", 1))
	var cfg := XOrbs.config()
	var cap := int(cfg.get("familyCap", 3))
	if cap > 0 and int(fam_used.get(fi, 0)) >= cap:
		return -1.0  # 同族已达全身上限，不再浪费孔位
	var role := actor_role(a)
	var fam: Dictionary = cfg.families[fi] if fi >= 0 and fi < (cfg.get("families", []) as Array).size() else {}
	var key := str(fam.get("key", ""))
	var bonus := 0.0
	if role == "坦克":
		if key in ["guard", "life", "mind"]:
			bonus = 0.6
	elif role == "辅助":
		if key in ["heal", "mana", "speed", "life", "guard"]:
			bonus = 0.5
	else:
		if key in ["edge", "fire", "ice", "earth", "lightning", "nature", "arcane", "holy", "dark", "water", "wind", "aim", "speed"]:
			bonus = 0.5
	return float(rank) * 10.0 + bonus


static func _orb_identify_round(st: XState, out: Array) -> void:
	var band_now := XOrbs.progress_band(st)
	var price := XOrbs.pearl_price(band_now) if not band_now.is_empty() else 0
	if price > 0:
		var can: int = st.item_count(int(XOrbs.config().get("fragment", 0))) / price
		if can > 0:
			var bought: Dictionary = XOrbs.buy_pearl(st, can)
			if bool(bought.get("ok", false)):
				out.append("宝珠残片换 %s×%d" % [XOrbs.item_name(int(band_now.itemId)), can])
	for b in XOrbs.config().get("bands", []):
		var id := int(b.itemId)
		var n := XOrbs.max_identify(st, id)
		if n <= 0:
			continue
		var res := XOrbs.identify(st, id, n)
		if bool(res.get("ok", false)):
			out.append("鉴定 %s×%d：%s" % [XOrbs.item_name(id), n,
				"、".join(res.outputs.map(func(o): return "%s×%d" % [XOrbs.item_name(int(o.id)), int(o.quantity)]))])
		else:
			out.append("鉴定 %s 没成：%s" % [XOrbs.item_name(id), str(res.get("reason", ""))])


static func orbs(st: XState) -> Array:
	var out := []
	if XOrbs.config().is_empty():
		return out
	var claimed := XOrbs.claim_drops(st)
	if claimed > 0:
		out.append("宝珠坊领回暂存的神秘珠 %d 枚" % claimed)
	var ret := XOrbs.claim_returns(st)
	if ret > 0:
		out.append("宝珠坊领回退回宝珠 %d 颗" % ret)
	_orb_identify_round(st, out)
	var min_worn_rank := 5
	var worn_any := false
	for a in st.battle_members():
		var fam_used := {}
		for eq in a.equips:
			if not (eq is Dictionary) or eq.is_empty():
				continue
			for slot in XOrbs.slots(eq).size():
				var cur := XOrbs.gem_in_slot(eq, slot)
				if not cur.is_empty():
					var csp := XOrbs.spec_of(cur)
					if not csp.is_empty():
						fam_used[int(csp.family)] = int(fam_used.get(int(csp.family), 0)) + 1
						min_worn_rank = mini(min_worn_rank, int(csp.rank))
						worn_any = true
		for eq in a.equips:
			if not (eq is Dictionary) or eq.is_empty() or XOrbs.slots(eq).is_empty():
				continue
			XOrbs.ensure(eq)
			for slot in XOrbs.slots(eq).size():
				if not XOrbs.valid_slot(eq, slot):
					continue
				var cur := XOrbs.gem_in_slot(eq, slot)
				var cur_sp := XOrbs.spec_of(cur) if not cur.is_empty() else {}
				var cur_rank := int(cur_sp.get("rank", 0)) if not cur.is_empty() else -1
				var cur_fam := int(cur_sp.get("family", -1))
				var best := {}
				var best_sc := (float(cur_rank) * 10.0 + 0.01) if cur_rank >= 0 else 0.0
				for row in XOrbs.list(eq, slot, st):
					if row.rec.is_empty() or not bool(row.enabled):
						continue
					var rid := int(row.rec.id)
					var rsp := XOrbs.spec(rid)
					var r_rank := int(rsp.get("rank", 0))
					if cur_rank >= 0 and r_rank <= cur_rank:
						continue
					var adj_used := fam_used.duplicate()
					if cur_fam >= 0:
						adj_used[cur_fam] = maxi(0, int(adj_used.get(cur_fam, 0)) - 1)
					var sc := _orb_score(a, rid, adj_used)
					if sc > best_sc:
						best_sc = sc
						best = row.rec
				if not best.is_empty() and XOrbs.apply(eq, best, slot, st) == "":
					if cur_fam >= 0:
						fam_used[cur_fam] = maxi(0, int(fam_used.get(cur_fam, 0)) - 1)
					var bsp := XOrbs.spec(int(best.id))
					if not bsp.is_empty():
						fam_used[int(bsp.family)] = int(fam_used.get(int(bsp.family), 0)) + 1
						min_worn_rank = mini(min_worn_rank, int(bsp.rank))
						worn_any = true
					out.append("给 %s 的 %s %s %s" % [a.display_name(), str(eq.get("name", "")), "换镶" if cur_rank >= 0 else "镶上", str(best.get("name", ""))])
	# 分解背包里多余低阶宝珠（只分低于已镶最低阶位、或同种留超 4 颗的多余件），换残片再鉴一轮
	var band_now := XOrbs.progress_band(st)
	var min_band_rank := 1
	if not band_now.is_empty():
		var ws: Array = band_now.get("weights", [])
		for ri in ws.size():
			if int(ws[ri]) > 0:
				min_band_rank = ri + 1
				break
	var cut_rank := mini(min_worn_rank if worn_any else min_band_rank, min_band_rank)
	var dis_cnt := 0
	var ids := st.items.keys()
	ids.sort()
	for raw_id in ids:
		var id := int(raw_id)
		var qty := st.item_count(id)
		if qty <= 0:
			continue
		var sp := XOrbs.spec(id)
		if sp.is_empty():
			continue
		var r := int(sp.get("rank", 1))
		var drop_n := qty if r < cut_rank else maxi(0, qty - 4)
		if drop_n > 0:
			var dr := XOrbs.dismantle(st, id, drop_n)
			if bool(dr.get("ok", false)):
				dis_cnt += drop_n
	if dis_cnt > 0:
		out.append("分解多余低阶宝珠 %d 颗" % dis_cnt)
		_orb_identify_round(st, out)
	if not out.is_empty():
		clear_equip_cache()
	return out


## 种族祝福：领暂存的进阶石 → 有下一阶的进阶石就给出战的人逐阶进阶（先出战的，再其余队员）
static func race(st: XState) -> Array:
	var out := []
	if XRace.config().is_empty():
		return out
	XRace.claim_inbox(st)
	var order: Array = st.battle_members()
	for a in st.members():
		if not order.has(a):
			order.append(a)
	for a in order:
		var d := XRace.data(st, a)
		while int(d.race) >= 0 and int(d.rank) < 7:
			var res := XRace.upgrade(st, a, int(d.rank) + 1)
			if not bool(res.get("ok", false)):
				break
			out.append("%s 的%s族祝福进到第 %d 阶" % [a.display_name(), XRace.race_name(int(d.race)), int(d.rank)])
	return out


## 养成材料的现状（给报告用）：神秘珠、宝珠残片、各阶进阶石、每人的种族阶位、已镶的宝珠数
static func materials(st: XState) -> Dictionary:
	var out := {"pearls": 0, "fragments": 0, "stones": [], "race_ranks": [], "gems": 0}
	if not XOrbs.config().is_empty():
		for b in XOrbs.config().get("bands", []):
			out.pearls += st.item_count(int(b.itemId))
		out.fragments = st.item_count(int(XOrbs.config().get("fragment", 0)))
		for a in st.battle_members():
			for eq in a.equips:
				if eq is Dictionary and not eq.is_empty():
					for slot in XOrbs.slots(eq).size():
						if not XOrbs.gem_in_slot(eq, slot).is_empty():
							out.gems += 1
	if not XRace.config().is_empty():
		out.stones = XRace.config().get("stones", []).map(func(id): return st.item_count(int(id)))
		out.race_ranks = st.members().map(func(a): return int(XRace.data(st, a).rank))
	return out


# ---------------------------------------------------------------- 花钱（Kyo 2026-11-13：按法宝与积分重构后的规则）

const VPLogic := preload("res://tests/virtual_player/vp_battle_logic.gd")
## T328：上场没人会复活技能时，逛店把复活道具凑到几个（0＝不买）
static var REVIVE_ITEM_KEEP := 3
const W8 := [1.0, 0.3, 1.5, 1.0, 1.5, 1.0, 0.5, 0.2]   # 八项能力的权重（和换装比较用的同一组）
static var _exp_pill_cache := {}


## 法宝经验丹（效果里的公共事件调 MagicWeapon…GainExp）：重构后下架，法宝改靠打怪经验和吃装备升级，机器人不买
static func is_fabao_exp_pill(item: Dictionary) -> bool:
	var id := int(item.get("id", 0))
	if not _exp_pill_cache.has(id):
		var hit := false
		for e in item.get("effects", []):
			if int(e.code) != 44:
				continue
			for c in XDB.rec("CommonEvents", int(e.dataId)).get("list", []):
				if int(c.code) == 356 and str(c.parameters[0]).contains("MagicWeapon") and str(c.parameters[0]).contains("Exp"):
					hit = true
		_exp_pill_cache[id] = hit
	return bool(_exp_pill_cache[id])


## 开关（--vp-plain-score 关掉）：换装比较除了八项能力，还看暴击率、爆伤、终伤和天启篇词条里的伤害加成。
## false＝回到只比八项能力（第五轮及以前的比法）。
static var full_score := true


## 角色职责（输出／坦克／辅助）：读天启篇名单表，无记录按输出算
static func actor_role(a: XActor) -> String:
	if a == null:
		return "输出"
	var r := str(XTianqiBase.line_data().get("actors", {}).get(str(a.actor_id), {}).get("role", ""))
	if r in ["输出", "坦克", "辅助"]:
		return r
	return "输出"


static func _role_weights(role: String) -> Array:
	if role == "坦克":
		return [2.2, 0.2, 0.9, 2.0, 0.9, 2.0, 0.4, 0.2]
	if role == "辅助":
		return [1.5, 0.5, 1.1, 1.2, 1.4, 1.2, 0.9, 0.2]
	return [0.9, 0.2, 1.6, 0.8, 1.6, 0.8, 0.6, 0.2]


## 按角色职责加权官方 XPower.equipment 评分（输出／生存／辅助三部分），不看装备品质
static func _power_equip_score(rec: Dictionary, role: String) -> float:
	if rec.is_empty():
		return 0.0
	var pw := XPower.equipment(rec)
	var parts: Array = pw.get("parts", [0.0, 0.0, 0.0])
	if parts.size() < 3:
		return float(pw.get("total", 0.0))
	if role == "坦克":
		return float(parts[1]) * 1.5 + float(parts[0]) * 0.35 + float(parts[2]) * 0.4
	if role == "辅助":
		return float(parts[2]) * 1.4 + float(parts[1]) * 0.8 + float(parts[0]) * 0.5
	return float(parts[0]) * 1.5 + float(parts[1]) * 0.3 + float(parts[2]) * 0.2


## 一个人的「出手」估值：物攻、魔攻里高的那项 ×（1＋暴击率×暴击多出来的倍数）×（1＋终伤＋词条伤＋元素增幅＋符文之语＋技能等级词条）。
## 只用来比较同一个人换装前后，不是伤害公式。
static func offense(a: XActor) -> float:
	var pc: Dictionary = a.passive_cache()
	var crit_extra := 0.5 + float(pc.get("critHarmRi", 0.0))
	var dmg := float(pc.get("globalHarmRi", 0.0))
	if XTianqiAffixBattle.on():
		var v: Dictionary = XTianqiAffixBattle.view(a)
		if not v.is_empty():
			crit_extra += float(v.d.crit_add) / 100.0
			for k in v.p:
				var pool := str(XTianqiAffixTable.affix(str(k).get_slice(":", 0)).get("pool", ""))
				if pool == "final_damage" or pool == "skill_damage":
					dmg += float(v.p[k]) / 100.0
				elif pool == "element":
					dmg += float(v.p[k]) / 250.0  # 元素词条折半估算泛用收益
		var sk_lvs := XTianqiAffixBattle.skill_levels(a)
		if not sk_lvs.is_empty():
			var sum_lv := 0
			for lv in sk_lvs.values():
				sum_lv += int(lv)
			dmg += float(sum_lv) * 0.06  # 每级技能等级词条估 +6% 实战增伤
	var rw := XTianqiRunewords.active_of(a)
	if not rw.is_empty():
		dmg += float(int(rw.get("pct", 0))) / 100.0
	return maxf(float(a.atk), float(a.mat)) * (1.0 + clampf(float(a.cri), 0.0, 1.0) * maxf(crit_extra, 0.0)) * maxf(1.0 + dmg, 0.1)


## 换装前（now）后（then）的涨幅，加权相对值。full_score 关着时只比八项能力（同装备页「属性对比」）
static func gain_score(now: XActor, then: XActor) -> float:
	var w := _role_weights(actor_role(now)) if full_score else W8
	var a := [now.mhp, now.mmp, now.atk, now.def, now.mat, now.mdf, now.agi, now.luk]
	var b := [then.mhp, then.mmp, then.atk, then.def, then.mat, then.mdf, then.agi, then.luk]
	var score := 0.0
	for k in 8:
		if full_score and (k == 2 or k == 4):
			continue                     # 物攻、魔攻并进「出手」估值里算
		score += float(w[k]) * (float(b[k]) - float(a[k])) / maxf(absf(float(a[k])), 1.0)
	if full_score:
		score += (float(w[2]) + float(w[4])) * (offense(then) - offense(now)) / maxf(absf(offense(now)), 1.0)
	return score


## 智能换装综合评分：以穿戴预览 gain_score 为主，叠加官方 XPower.equipment 角色向评分差（兼顾特殊被动/七印/特效装），不按品质硬选
static func smart_equip_score(st: XState, a: XActor, slot: int, rec: Dictionary) -> float:
	var cur = a.equips[slot] if slot >= 0 and slot < a.equips.size() else null
	# 保护已绑定且穿在身上的本命法宝：绝不脱下来换成普通法宝（强化件换件由 XTianqiJinran.on_equip_changed 搬本命）
	if cur is Dictionary and not cur.is_empty() and XTianqiJinran.is_benming(st, cur):
		var up: Array = (XTianqiJinran.benming_row(a.actor_id).get("up", []) as Array).map(func(x): return int(x))
		if not up.has(int(rec.get("base", 0))):
			return -999.0
	var t := XEquipment.preview(a, slot, rec)
	if t == null:
		return -999.0
	var score := gain_score(a, t)
	if full_score:
		var role := actor_role(a)
		var p_now := _power_equip_score(cur if cur is Dictionary else {}, role)
		var p_new := _power_equip_score(rec, role)
		score += 0.35 * (p_new - p_now) / maxf(maxf(p_now, p_new), 500.0)
		# 七印套装/武器/神器带特殊机制（XPower 不全认），在面板不降前提下给适量机制分
		if XTianqiQiyinEquip.is_qiyin(rec) and not (cur is Dictionary and XTianqiQiyinEquip.is_qiyin(cur)):
			score += 0.12
	return score


## 这件装备给谁、换到哪一格涨得最多：返回 {score, actor, slot}（没人用得上 score＝0）。算法同装备页的「属性对比」＋智能评分
static func gear_gain(st: XState, item: Dictionary, taken: Dictionary) -> Dictionary:
	var best := {"score": 0.0, "actor": 0, "slot": -1}
	for a in st.battle_members():
		for slot in a.equip_slots().size():
			if taken.has("%d:%d" % [a.actor_id, slot]) or not XEquipment.can_change(a, slot) or not XEquipment.fits(a, slot, item) or XEquipment.dual_blocked(a, slot, item):
				continue
			var score := smart_equip_score(st, a, slot, item)
			# 法宝：这一格还空着就值得买（一级法宝属性不多，靠喂装备升上去）；本人专属的排在通用的前面
			if XMagicWeapon.is_magic(item) and not (a.equips[slot] is Dictionary and not a.equips[slot].is_empty()):
				score = maxf(score, 0.06) + (1.0 if str(item.get("note", "")).contains("req_actors") else 0.0)
			if score > float(best.score):
				best = {"score": score, "actor": a.actor_id, "slot": slot}
	return best


## 这本书（效果「学会技能」）出战的人里谁该学：还没学会；主动技能要有这个技能类型、身上武器对得上；洪荒权能照游戏的学习条件
static func book_learners(st: XState, item: Dictionary) -> Array:
	var out := []
	for e in item.get("effects", []):
		if int(e.code) != 43:
			continue
		var sid := int(e.dataId)
		var skill := XDB.rec("Skills", sid)
		if skill.is_empty():
			continue
		for a in st.battle_members():
			if out.has(a.actor_id) or a.skill_ids.has(sid):
				continue
			if XPowerBooks.is_power(sid):
				if not XPowerBooks.can_learn(a, sid):
					continue
			elif int(skill.get("stypeId", 0)) in [1, 2, 3]:
				if not a.traits_set(41).has(int(skill.stypeId)) or not XBattleLogic.wtype_ok(a, skill):
					continue
			out.append(a.actor_id)
	return out


## 在开着的商店里买一样（走商店页自己的数量确认 _trade：扣钱、扣别的货币、扣库存都照游戏的）。返回买到几件
static func _buy(shop: XShop, index: int, n: int) -> int:
	var d := shop._buy_data()
	if index < 0 or index >= d.size() or not shop._buy_enabled(d[index]):
		return 0
	n = mini(n, shop._max_buy(d[index]))
	if n < 1:
		return 0
	shop._buy_index = index
	shop._number_from = "buy"
	shop._number = n
	shop._mode = "number"
	shop._trade()
	return n


## 逛一家开着的店：先买有人换上能变强的装备（含法宝），再买出战的人能学的书（贵的先买），最后买永久加属性的丹药。
## 返回 {lines: 给报告的文字, uses: [{id, actor, n}] 买完要用掉的, bought: 件数}。法宝经验丹不买。
static func shop(shop_page: XShop, st: XState, wanted: Dictionary = {}) -> Dictionary:
	var out := {"lines": [], "uses": [], "bought": 0}
	var d := shop_page._buy_data()
	# 点名要的物品（如角色进阶缺的魂灯）：{物品号: 还差几个}，先买这些
	for i in d.size():
		var e0: Dictionary = d[i]
		if int(e0.kind) != 0 or not wanted.has(int(e0.gid)) or not shop_page._buy_enabled(e0):
			continue
		var cost0 := _wallet(st)
		var got := _buy(shop_page, i, int(wanted[int(e0.gid)]))
		if got > 0:
			out.bought += got
			out.lines.append("买 %s×%d %s" % [str(e0.rec.get("name", "")), got, _spent(st, cost0)])
	# T328：上场的人没有会复活技能的，买复活道具备着（背包凑到 REVIVE_ITEM_KEEP 个，最多花手里金币一成）；出手时由 vp_battle_logic 用
	if REVIVE_ITEM_KEEP > 0 and not st.battle_members().any(func(a): return not VPLogic.free_revive_skills(a).is_empty()):
		for i in d.size():
			var er: Dictionary = d[i]
			# 只买战斗层会用的那几种（消耗品、战斗能用；137 回魂秘药只能菜单用、787 无尽回魂秘药不是消耗品都不买），标价 0（别的货币）的不买
			if int(er.kind) != 0 or not VPLogic.revive_items_all().has(int(er.gid)) or int(er.get("price", 0)) <= 0 or not shop_page._buy_enabled(er):
				continue
			var nr := mini(REVIVE_ITEM_KEEP - st.item_count(int(er.gid)), int(st.gold) / 10 / maxi(1, int(er.get("price", 1))))
			if nr <= 0:
				continue
			var costr := _wallet(st)
			var gotr := _buy(shop_page, i, nr)
			if gotr > 0:
				out.bought += gotr
				out.lines.append("买复活道具 %s×%d %s" % [str(er.rec.get("name", "")), gotr, _spent(st, costr)])
	# 种族祝福进阶石（13 层起打赢的守层者卖，七族通用）：出战的人和助力位里谁正好差这一阶，就按人数买
	var stone_need := stone_needs(st)
	for i in d.size():
		var e1: Dictionary = d[i]
		var rank := stone_rank(e1.item) if int(e1.kind) == 0 else 0
		if rank <= 0 or int(stone_need.get(rank, 0)) <= 0 or not shop_page._buy_enabled(e1):
			continue
		var cost1 := _wallet(st)
		var got1 := _buy(shop_page, i, int(stone_need[rank]))
		if got1 > 0:
			stone_need[rank] = int(stone_need[rank]) - got1
			out.bought += got1
			out.lines.append("买 %s×%d %s" % [str(e1.rec.get("name", "")), got1, _spent(st, cost1)])
	var gears := []
	var books := []
	var pills := []
	for i in d.size():
		var e: Dictionary = d[i]
		if not shop_page._buy_enabled(e):
			continue
		if int(e.kind) != 0:
			gears.append(i)
		elif is_fabao_exp_pill(e.item):
			continue
		elif e.item.get("effects", []).any(func(x): return int(x.code) == 43):
			books.append(i)
		elif e.item.get("effects", []).any(func(x): return int(x.code) == 42) and int(e.item.get("scope", 0)) == 7:
			pills.append(i)
	var taken := {}
	var scored := []
	for i in gears:
		var g := gear_gain(st, d[i].item, taken)
		if float(g.score) > 0.05:
			scored.append([float(g.score), i])
	scored.sort_custom(func(x, y): return x[0] > y[0])
	for row in scored:
		var i: int = row[1]
		var g := gear_gain(st, d[i].item, taken)   # 前面买的占了格子：重算这件还有没有人要
		if float(g.score) <= 0.05:
			continue
		var cost := _wallet(st)
		if _buy(shop_page, i, 1) > 0:
			taken["%d:%d" % [int(g.actor), int(g.slot)]] = true
			if XMagicWeapon.is_magic(d[i].item):
				# 法宝买来直接戴上（同装备页的更换）：一级法宝属性涨得少，换装比较不一定挑它
				var mine: Array = st.gear.filter(func(x): return XMagicWeapon.is_magic(x) and str(x.get("name", "")) == str(d[i].item.get("name", "")))
				if not mine.is_empty():
					XEquipment.change(st, st.actor(int(g.actor)), int(g.slot), mine[-1])
			out.bought += 1
			out.lines.append("买装备 %s（给 %d 号，预计涨 %d%%）%s" % [str(d[i].rec.get("name", "")), int(g.actor), int(float(g.score) * 100), _spent(st, cost)])
	books.sort_custom(func(x, y): return int(d[x].price) > int(d[y].price))
	for i in books:
		var who := book_learners(st, d[i].item)
		if who.is_empty():
			continue
		var cost := _wallet(st)
		var n := _buy(shop_page, i, who.size())
		if n > 0:
			out.bought += n
			out.lines.append("买书 %s×%d %s" % [str(d[i].rec.get("name", "")), n, _spent(st, cost)])
			for k in n:
				out.uses.append({"id": int(d[i].gid), "actor": int(who[k]), "n": 1})
	var team: Array = st.battle_members()
	for i in pills:
		if team.is_empty():
			break
		var cost := _wallet(st)
		var n := _buy(shop_page, i, 9999)
		if n > 0:
			out.bought += n
			out.lines.append("买丹药 %s×%d %s" % [str(d[i].rec.get("name", "")), n, _spent(st, cost)])
			for k in team.size():   # 平分给出战的人，零头给排前面的
				var share := n / team.size() + (1 if k < n % team.size() else 0)
				if share > 0:
					out.uses.append({"id": int(d[i].gid), "actor": int(team[k].actor_id), "n": share})
	# 强化石（T238）：身上装备还有空升级槽就买，最多花掉手里金币的三成（书和丹药先买）；买回来由 upgrade_gear 用掉
	var budget := int(st.gold) * 3 / 10
	var spent := 0
	for i in d.size():
		var e2: Dictionary = d[i]
		if int(e2.kind) != 0 or not is_upgrade_stone(e2.item) or not shop_page._buy_enabled(e2):
			continue
		# 不占升级槽的（庚金这类炼化法宝的材料，Slots: 0）不买：用多少块都不减槽，按槽算的「还能用几块」永远不减，每趟都会再买。掉落捡到的照用
		if int(XGearUpgrade.rule(e2.item).get("cost", 1)) <= 0:
			continue
		var room := upgrade_room(st, e2.item) - st.item_count(int(e2.gid))
		var price := maxi(1, int(e2.get("price", 1)))
		var n2 := mini(room, (budget - spent) / price)
		if n2 <= 0:
			continue
		var cost2 := _wallet(st)
		var got2 := _buy(shop_page, i, n2)
		if got2 > 0:
			spent += int(cost2[0]) - int(st.gold)
			out.bought += got2
			out.lines.append("买强化石 %s×%d %s" % [str(e2.rec.get("name", "")), got2, _spent(st, cost2)])
	shop_page._mode = "command"
	shop_page._drop_cache()
	if shop_page.cmd_win != null:   # 直接买（T272）用的是没挂上树的商店页：没有窗口，不重画
		shop_page._refresh()
	return out


static func _wallet(st: XState) -> Array:
	return [int(st.gold), int(st.variable(XCasinoBatch.VAR_POINTS))]


static func _spent(st: XState, before: Array) -> String:
	var parts := []
	if int(before[0]) != int(st.gold):
		parts.append("金币 %d" % (int(before[0]) - int(st.gold)))
	if int(before[1]) != int(st.variable(XCasinoBatch.VAR_POINTS)):
		parts.append("积分 %d" % (int(before[1]) - int(st.variable(XCasinoBatch.VAR_POINTS))))
	return "花 " + "、".join(parts) if not parts.is_empty() else "（别的货币）"


## 对某个队员用掉背包里的物品：临时开一个物品页（不显示），走它自己的「使用」（_use：目标有效性、消耗、效果、公共事件预约都照游戏的；
## 支持批量服用的丹药走数量窗 _bulk_ok）。返回用掉几个。效果里带公共事件的会预约到地图上跑，调用方等它跑完再用下一个。
static func use_item(host: Node, st: XState, id: int, a: XActor, n: int) -> int:
	var idx: int = st.members().find(a)
	var before := st.item_count(id)
	if idx < 0 or before <= 0:
		return 0
	var page := XItemScene.new()
	page.visible = false
	host.add_child(page)
	page.set_process_unhandled_input(false)
	page.set_process_input(false)
	page._item = XDB.rec("Items", id)
	page._actor = idx
	if page._usable(page._item):
		page._use()
		if not page._bulk.is_empty():
			page._bulk.number = clampi(n, 1, int(page._bulk.available))
			await page._bulk_ok()
	page.queue_free()
	return before - st.item_count(id)


## 出战的人里有没有人法宝格还空着
static func lacks_fabao(st: XState) -> bool:
	for a in st.battle_members():
		if not a.equips.any(func(e): return XMagicWeapon.is_magic(e)):
			return true
	return false


## 法宝现状（给报告用）：当前存档的等级上限（0＝不限）和出战的人身上每件法宝的等级
static func fabao(st: XState) -> Dictionary:
	var out := {"cap": XMagicWeapon.level_cap(st), "items": []}
	for a in st.battle_members():
		for eq in a.equips:
			if XMagicWeapon.is_magic(eq):
				out.items.append({"actor": a.actor_id, "name": str(eq.get("name", "")), "level": int(XMagicWeapon.level_of(eq)), "max": int(XMagicWeapon.max_level(eq))})
	return out


## 「喂装备给法宝」的脚本（XFabaoFeed，法宝落地车道做的）；这个类还没合进来时返回 null，机器人就不喂
static func feed_script():
	for c in ProjectSettings.get_global_class_list():
		if str(c.get("class", "")) == "XFabaoFeed":
			return load(str(c.path))
	return null


## 把背包里的装备喂给出战的人身上没到当层上限的法宝（换装之后做：留在背包里的就是没人穿的）。
## 品质低的先喂，到上限就停；能不能喂、给多少经验都由 XFabaoFeed 自己判。
static func feed_fabao(st: XState) -> Array:
	var out := []
	var feed = feed_script()
	if feed == null or not bool(feed.ENABLED):
		return out
	for a in st.battle_members():
		for eq in a.equips:
			if not XMagicWeapon.is_magic(eq) or XMagicWeapon.level_of(eq) >= XMagicWeapon.max_level(eq):
				continue
			var food: Array = st.gear.filter(func(g): return str(feed.reason(st, eq, g)) == "")
			if food.is_empty():
				continue
			food.sort_custom(func(x, y): return int(feed.exp_of(x)) < int(feed.exp_of(y)))
			var res: Dictionary = feed.feed(st, eq, food, a)
			if int(res.used) > 0:
				out.append("给 %s 的法宝 %s 喂了 %d 件装备：%d 级 → %d 级%s" % [a.display_name(), str(eq.get("name", "")), int(res.used), int(res.from), int(res.to), "（到当层上限）" if bool(res.capped) else ""])
	return out


# ---------------------------------------------------------------- 第六轮（Kyo 2026-11-13「盘点所有变强途径，教会虚拟玩家」）第一批

## 出战的人按「出手」估值从高到低排（一本书只有一个人能学时先给主力）
static func fighters_by_offense(st: XState) -> Array:
	var team: Array = st.battle_members()
	team.sort_custom(func(x, y): return offense(x) > offense(y))
	return team


## 背包里捡到的、还没用的东西（抽奖出的被动书、副本首领掉的专属书和流派书、装备盒、精魂补给包）：返回 [{id, actor, n}]。
## 书：效果只有「学会技能」的物品，出战的人里谁还没学会、学得了就给谁（主力优先，一人一本）；
## 盒子：说明以「宝箱」开头的装备盒和名字带「补给包」的，每样每层试一次（没到开启条件的游戏自己会拒绝）。
## tried 记用过没成的（"物品号:角色号"），不再重复试；boxes 记这一层试过的盒子。
static func bag_uses(st: XState, tried: Dictionary, boxes: Dictionary) -> Array:
	var out := []
	var floor_now := int(st.variable(20))
	var ids: Array = st.items.keys()
	ids.sort()
	for id in ids:
		var n := int(st.items[id])
		if n <= 0:
			continue
		var item: Dictionary = XDB.rec("Items", int(id))
		if item.is_empty() or not [0, 2].has(int(item.get("occasion", 0))):
			continue
		var effects: Array = item.get("effects", [])
		var name := str(item.get("name", ""))
		if XTianqiTrumpet.on(st) and XTianqiTrumpet.of_item(int(id)) > 0:
			continue  # 号卷由专用 trumpet() 互斥分配，不走普通学书
		if XTianqiSecrets.on(st) and XTianqiSecrets.item_effective(st.battle_members()[0] if not st.battle_members().is_empty() else null, item, st) >= 0:
			continue  # 占格秘籍由专用 secrets() 管（含满格封印替换）
		if not effects.is_empty() and effects.all(func(x): return int(x.code) == 43) and int(item.get("scope", 0)) == 7 and not name.begins_with("错误数据"):
			var who := book_learners(st, item)
			var order: Array = fighters_by_offense(st).map(func(a): return a.actor_id)
			who.sort_custom(func(x, y): return order.find(x) < order.find(y))
			for aid in who:
				if n <= 0:
					break
				if tried.has("%d:%d" % [int(id), int(aid)]):
					continue
				out.append({"id": int(id), "actor": int(aid), "n": 1, "kind": "book"})
				n -= 1
		elif (str(item.get("description", "")).strip_edges().begins_with("宝箱") or name.contains("补给包")) and effects.any(func(x): return int(x.code) == 44):
			if int(boxes.get(int(id), -1)) == floor_now or st.battle_members().is_empty():
				continue
			out.append({"id": int(id), "actor": int(st.battle_members()[0].actor_id), "n": 1, "kind": "box"})
	return out


## 角色进阶（兑换大厅奉神老妪「进阶」页背后的同一个函数）：出战的人和助力位，条件够（等级、金币、材料）就一阶阶进。
## 返回这次做了什么。条件由 XAdvance.missing 判，扣金币和材料照游戏的。
static func advance(st: XState) -> Array:
	var out := []
	var team: Array = st.battle_members()
	if st.helper() != null:
		team.append(st.helper())
	for a in team:
		var guard := 0
		while guard < 8 and XAdvance.missing(st, a).is_empty():
			guard += 1
			var before := XAdvance.rank(st, a.actor_id)
			if not XAdvance.advance(st, a) or XAdvance.rank(st, a.actor_id) == before:
				break
			out.append("%s 进阶到第 %d 阶" % [a.display_name(), XAdvance.rank(st, a.actor_id)])
	return out


## 进阶只差材料的：{物品号: 一共还差几个}（等级、金币都够，只缺物品的那些人）。用来决定要不要去兑换大厅买魂灯
static func advance_needs(st: XState) -> Dictionary:
	var need := {}
	var have := {}
	for a in st.battle_members():
		var r = XAdvance.row(st, a.actor_id)
		if r == null or XGarou.own(a) or a.level < int(r.level) or st.gold < int(r.gold):
			continue
		for p in r.items:
			var id := int(p[0])
			if not have.has(id):
				have[id] = st.item_count(id)
			var lack: int = int(p[1]) - int(have[id])
			have[id] = maxi(int(have[id]) - int(p[1]), 0)
			if lack > 0:
				need[id] = int(need.get(id, 0)) + lack
	return need


## 每人的进阶次数（给报告用）
static func advance_ranks(st: XState) -> Array:
	return st.battle_members().map(func(a): return XAdvance.rank(st, a.actor_id))


# ---------------------------------------------------------------- 第二批：整队、通关抽角色

const TIER_RANK := {"弱者": 0, "强者": 1, "超强者": 2}
const SWAP_MARGIN := 1.15          # 板凳上的人比场上最弱的强这么多才换（免得来回倒）


static func tier_rank(id: int) -> int:
	return int(TIER_RANK.get(XTianqiSkills.tier_of(id, true), 0))


## 上场价值（只用来排队）：出手估值 × 生命的平方根 × 档位（强者 ×1.3、超强者 ×1.6）
static func field_value(a: XActor) -> float:
	return offense(a) * sqrt(maxf(float(a.mhp), 1.0)) * (1.0 + 0.3 * tier_rank(a.actor_id))


## 整队（同菜单「整队」改出战栏再点「完成」）：上场 4 人里最弱的，板凳上有明显更强的就换下去（超强者不超过本档上限）；
## 有领袖技能的人放 1 号位；助力位放剩下的人里档位最高、等级最高的（助力位拿满经验；只有证道的助力位能放超强者，D57）。换下场的人身上的装备卸回背包给别人用。
## 返回这次改了什么；没改返回空。
static func formation(st: XState) -> Array:
	var out := []
	if not XTianqi.active(st) or st.party.size() <= 1:
		return out
	var before: Array = st.battle_slots.duplicate()
	var cap := XTianqi.super_cap(st)
	var diff_key := str(st.flags.tianqi.get("difficulty", ""))
	var fighters: Array = st.battle_members()
	# 先校验当前上场是否已超标（例如外部或旧档塞了超强者）：踢回板凳再重排，严格守本档 super_cap
	if cap >= 0:
		var kept := []
		var super_n := 0
		for a in fighters:
			if tier_rank(a.actor_id) == 2:
				if super_n >= cap:
					continue
				super_n += 1
			kept.append(a)
		fighters = kept
	var bench: Array = st.members().filter(func(a): return a != null and not fighters.has(a))
	bench.sort_custom(func(x, y): return field_value(x) > field_value(y))
	for cand in bench:
		if fighters.size() < XTianqi.FIGHTERS:
			if tier_rank(cand.actor_id) == 2 and cap >= 0 and fighters.filter(func(a): return tier_rank(a.actor_id) == 2).size() >= cap:
				continue
			fighters.append(cand)
			continue
		var weakest: XActor = fighters[0]
		for a in fighters:
			if field_value(a) < field_value(weakest):
				weakest = a
		if field_value(cand) <= field_value(weakest) * SWAP_MARGIN:
			continue
		var supers: int = fighters.filter(func(a): return tier_rank(a.actor_id) == 2).size()
		if tier_rank(cand.actor_id) == 2 and tier_rank(weakest.actor_id) != 2 and cap >= 0 and supers >= cap:
			continue
		fighters[fighters.find(weakest)] = cand
	# 领袖：有领袖技能的放 1 号位
	for i in fighters.size():
		if XLeadActor.skill_of(int(fighters[i].actor_id)) > 0:
			var lead: XActor = fighters[i]
			fighters.remove_at(i)
			fighters.push_front(lead)
			break
	var rest: Array = st.members().filter(func(a): return a != null and not fighters.has(a))
	rest.sort_custom(func(x, y):
		if tier_rank(x.actor_id) != tier_rank(y.actor_id):
			return tier_rank(x.actor_id) > tier_rank(y.actor_id)
		return int(x.level) > int(y.level))
	var slots := []
	for a in fighters:
		slots.append(int(a.actor_id))
	while slots.size() < XTianqi.FIGHTERS:
		slots.append(0)
	if not XTianqi.helper_super_ok(st):
		rest = rest.filter(func(a): return tier_rank(a.actor_id) != 2)  # D57：本档助力位不许超强者（只有证道能放）
	slots.append(int(rest[0].actor_id) if not rest.is_empty() else 0)
	while slots.size() < XState.MAX_BATTLE_MEMBERS:
		slots.append(0)
	# 最终走游戏正式 lineup_ok 守卫：绝不写出不合规阵容
	if diff_key != "" and not XTianqi.lineup_ok(diff_key, slots.slice(0, 5)):
		return out
	if slots == before:
		return out
	st.battle_slots = slots
	st.rearrange_actors()
	XPartySkills.finish(st)
	out.append("整队：出战栏 %s → %s" % [str(before), str(st.battle_slots)])
	# 不在出战栏里的人：装备卸回背包
	for a in st.members():
		if a == null or st.battle_slots.has(int(a.actor_id)):
			continue
		var n := 0
		for slot in a.equip_slots().size():
			if a.equips[slot] is Dictionary and not a.equips[slot].is_empty() and XEquipment.can_change(a, slot) and XEquipment.change(st, a, slot, null):
				n += 1
		if n > 0:
			out.append("%s 下场，卸下 %d 件装备" % [a.display_name(), n])
	return out


## 通关抽角色的选项里挑哪个：候选带【档位】的挑合法最高档位（本档不许超强者或已达上限时不选超强者）；自选同理。不是抽角色的选项返回 -1
static func draw_choice(choices: Array) -> int:
	if choices.size() < 2 or not (str(choices[-1]) in ["稍后再选", "返回"]):
		return -1
	var allow_super := true
	var st := XState.current
	if st != null and XTianqi.active(st):
		var cap := XTianqi.super_cap(st)
		var max_sup := XTianqi.lineup_super_max(str(st.flags.tianqi.get("difficulty", "")))
		var have_sup := st.members().filter(func(a): return tier_rank(a.actor_id) == 2).size()
		if cap == 0 or (max_sup >= 0 and have_sup >= max_sup):
			allow_super = false
	var best := -1
	var best_score := -10
	for i in choices.size() - 1:
		var t := str(choices[i])
		var rank := -1
		if TIER_RANK.has(t):
			rank = int(TIER_RANK[t])
		else:
			for k in TIER_RANK:
				if t.ends_with("【%s】" % k):
					rank = int(TIER_RANK[k])
		if rank < 0:
			return -1
		var sc := -1 if (rank == 2 and not allow_super) else rank
		if sc > best_score:
			best_score = sc
			best = i
	return best


# ---------------------------------------------------------------- 第三批：种族祝福石（打赢的守层者卖）

const ROMAN := {"Ⅱ": 2, "Ⅲ": 3, "Ⅳ": 4, "Ⅴ": 5, "Ⅵ": 6, "Ⅶ": 7}


## 这件物品是第几阶的祝福进阶石（不是返回 0）
static func stone_rank(item: Dictionary) -> int:
	var name := str(item.get("name", ""))
	if not name.begins_with("祝福进阶石·"):
		return 0
	for k in ROMAN:
		if name.contains(k + "阶"):
			return int(ROMAN[k])
	return 0


## 各阶进阶石还差几块：{阶: 块数}。出战的人和助力位里现在是第 r 阶的，要一块第 r＋1 阶的；手里已有的先抵掉
static func stone_needs(st: XState) -> Dictionary:
	var need := {}
	if XRace.config().is_empty():
		return need
	var team: Array = st.battle_members()
	if st.helper() != null:
		team.append(st.helper())
	for a in team:
		var d := XRace.data(st, a)
		if int(d.race) >= 0 and int(d.rank) >= 1 and int(d.rank) < 7:
			need[int(d.rank) + 1] = int(need.get(int(d.rank) + 1, 0)) + 1
	var stones: Array = XRace.config().get("stones", [])
	for rank in need.keys():
		if rank - 2 < stones.size():
			need[rank] = maxi(0, int(need[rank]) - st.item_count(int(stones[rank - 2])))
	return need


# ---------------------------------------------------------------- 第四批：血脉（兑换大厅嫦娥，用副本首领的头颅换）

## 背包里一共有多少个头颅（名字以「头颅：」开头的物品）
static func heads(st: XState) -> int:
	var n := 0
	for id in st.items:
		if int(st.items[id]) > 0 and str(XDB.rec("Items", int(id)).get("name", "")).begins_with("头颅"):
			n += int(st.items[id])
	return n


## 直接换装（T238 快进局用；同装备页确定换装那一步 XEquipment.change，比较口径同按键换装的 _best_candidate）：
## 出战的人和助力位逐个栏位看背包里装得进的，涨幅超过 2% 的挑最高那件换上。返回做了什么（每件一行）
## 换装缓存（T238 第三棒）：「人:格」→ {sig, ids}。--vp-no-equip-cache 关掉（每次整包重比）
static var _equip_seen := {}
static var equip_cache := true


static func clear_equip_cache() -> void:
	_equip_seen.clear()


static func _gear_key(rec: Dictionary):
	return rec.get("instanceId", rec.get("id", 0))


static func equip_direct(st: XState) -> Array:
	var out := []
	var who: Array = st.battle_members().duplicate()
	var helper = st.helper()
	if helper != null and not who.has(helper):
		who.append(helper)
	# 背包只取一次（原来每人每格各取两遍，一次 1700 件要筛、排序）
	var bag: Array = XItemScene.bag_gear("weapon") + XItemScene.bag_gear("armor")
	for a in who:
		for slot in XTianqiGear.view(a):
			if not XEquipment.can_change(a, slot):
				continue
			# 比过的不再比（T238 第三棒量到：背包 1700 件时整队比一遍要 301 秒，快进一轮要比两遍）：
			# 每人每格记「比过哪些件」，这个人等级、这一格身上那件都没变就只比新进背包的；变了整格重比
			var cur = a.equips[slot] if slot < a.equips.size() else null
			var sig := "%d|%d|%s" % [a.level, slot, str(_gear_key(cur)) if cur is Dictionary and not cur.is_empty() else "-"]
			var ck := "%d:%d" % [a.actor_id, slot]
			var seen: Dictionary = _equip_seen.get(ck, {})
			if str(seen.get("sig", "")) != sig:
				seen = {"sig": sig, "ids": {}}
				_equip_seen[ck] = seen
			var ids: Dictionary = seen.ids
			var best := {}
			var best_score := 0.02
			for rec in bag:
				var key = _gear_key(rec)
				if equip_cache and ids.has(key):
					continue
				ids[key] = true
				if not XEquipment.fits(a, slot, rec) or XEquipment.dual_blocked(a, slot, rec):
					continue
				var score: float = smart_equip_score(st, a, slot, rec)
				if score > best_score:
					best_score = score
					best = rec
			if best.is_empty():
				continue
			bag.erase(best)
			var hp_rate: float = a.hp / maxf(1.0, a.mhp)
			var mp_rate: float = a.mp / maxf(1.0, a.mmp)
			XEquipment.change(st, a, slot, best)
			a.hp = maxf(0.0 if a.is_dead() else 1.0, floorf(a.mhp * hp_rate))
			a.mp = floorf(a.mmp * mp_rate)
			out.append("%s 换上 %s（涨 %d%%）" % [a.display_name(), str(best.get("name", "")), int(best_score * 100)])
	return out


# ---------------------------------------------------------------- 强化石（T238，变强途径清单 11）

## 是不是能用在武器／防具升级槽上的强化材料（磨刀石、魔力晶片、护甲片、精华液这类；YEP 升级插槽，规则在物品的 upgrade 里）。
## 只认全是加数值的（不认会拆槽、改元素这种：它挑不来）
static func is_upgrade_stone(item: Dictionary) -> bool:
	var data := XGearUpgrade.rule(item)
	if data.is_empty() or not data.get("issues", []).is_empty():
		return false
	for kind in ["weapon", "armor"]:
		for eff in data.get(kind, []):
			if str(eff.get("op", "")) != "param" or float(eff.get("value", 0)) < 0.0:
				return false
	return not (data.get("weapon", []).is_empty() and data.get("armor", []).is_empty())


## 出战的人身上的武器和防具（助力位也算：它的装备效果照算）
static func _worn(st: XState) -> Array:
	var out := []
	for a in st.battle_members() + ([st.helper()] if st.helper() != null else []):
		for g in a.equips:
			if g is Dictionary and not g.is_empty() and str(g.get("kind", "")) in ["weapon", "armor"] and not out.has(g):
				out.append(g)
	return out


## 装备稳定身份键（T995 返修2 P2-3）：绝不用装备字典本身当键（强化会改字典内容导致哈希变化），改按实例号记
static func _gear_reserve_key(eq: Dictionary) -> String:
	var iid := str(eq.get("instanceId", ""))
	if iid != "":
		return iid
	return "%s:%d:%s" % [str(eq.get("kind", "")), int(eq.get("baseId", eq.get("id", 0))), str(eq.get("baseName", eq.get("name", "")))]


## 符文之语留孔（T995 P2-3）：天启篇下，为每位尚无有效符文之语的出战成员，挑身上 1 件可用武器／防具保留空孔（6～15 层留 3 孔，16+ 层原 ≥5 孔留 5 孔）
static func _runeword_slot_reserves(st: XState) -> Dictionary:
	var res := {}
	if st == null or not XTianqiRunewords.on(st):
		return res
	var fl := int(st.variable(20))
	for a in st.battle_members():
		if not XTianqiRunewords.active_of(a, st).is_empty():
			continue
		var best: Dictionary = {}
		var best_score := -1
		for slot in a.equips.size():
			var eq = a.equips[slot]
			if not (eq is Dictionary) or eq.is_empty():
				continue
			if not (str(eq.get("kind", "")) in ["weapon", "armor"]):
				continue
			if not (eq.get("runewords", []) as Array).is_empty():
				continue
			var left := int(eq.get("upgradeSlots", 6))
			if left < 3:
				continue
			var sc := left * 10 + (50 if str(eq.get("kind", "")) == "weapon" else 0)
			if sc > best_score:
				best_score = sc
				best = eq
		if not best.is_empty():
			var want := 5 if (fl >= 16 and int(best.get("originalUpgradeSlots", 6)) >= 5 and int(best.get("upgradeSlots", 6)) >= 5) else 3
			res[_gear_reserve_key(best)] = want
	return res


static var _rw_mat_ids := {}

static func _is_rw_material(item_id: int) -> bool:
	if XTianqiRunewords.is_rune_stone(item_id):
		return true
	if _rw_mat_ids.is_empty():
		for rec in XTianqiRunewords.all_recipes():
			for mid in rec.get("materials", []):
				_rw_mat_ids[int(mid)] = true
	return _rw_mat_ids.has(item_id)


## 这种强化石还能往身上装备里用几块（每件按剩的升级槽÷每块的花费算；天启篇符石／配方材料留给符文之语，且不占预留孔）
static func upgrade_room(st: XState, item: Dictionary) -> int:
	if XTianqiRunewords.on(st) and _is_rw_material(int(item.get("id", 0))):
		return 0
	var cost := maxi(1, int(XGearUpgrade.rule(item).get("cost", 1)))
	var reserves := _runeword_slot_reserves(st)
	var n := 0
	for g in _worn(st):
		if XGearUpgrade.reason(g, item, 1) == "":
			var avail := maxi(0, int(g.get("upgradeSlots", 6)) - int(reserves.get(_gear_reserve_key(g), 0)))
			n += avail / cost
	return n


## 背包里的强化石用到身上装备的空升级槽里（T995 P2-3：天启篇跳过符文之语配方材料并为符文之语留孔）。返回给报告的文字
static func upgrade_gear(st: XState) -> Array:
	var lines := []
	var used := {}
	var tq_rw := XTianqiRunewords.on(st)
	var reserves := _runeword_slot_reserves(st)
	for id in st.items.keys():
		if tq_rw and _is_rw_material(int(id)):
			continue
		var item := XDB.rec("Items", int(id))
		if item.is_empty() or not is_upgrade_stone(item):
			continue
		var cost := maxi(1, int(XGearUpgrade.rule(item).get("cost", 1)))
		for g in _worn(st):
			var keep := int(reserves.get(_gear_reserve_key(g), 0))
			while st.item_count(int(id)) > 0 and int(g.get("upgradeSlots", 6)) - cost >= keep and XGearUpgrade.reason(g, item, st.item_count(int(id))) == "":
				if not XGearUpgrade.apply(st, g, int(id)):
					break
				var k := "%s→%s" % [str(item.get("name", id)), str(g.get("name", ""))]
				used[k] = int(used.get(k, 0)) + 1
	for k in used.keys():
		lines.append("强化 %s ×%d" % [k, int(used[k])])
	return lines


# ---------------------------------------------------------------- T995 十条自动养成线（全走玩家正式接口，真扣材料）

## 1. 技能升级：结算存满次数的技能升级（XTianqiSkillLevel.settle）＋使用背包里 5★ 精通书（走正式 use_item，真扣书本）
static func upgrade_skills(st: XState, host: Node = null) -> Array:
	var out := []
	if st == null:
		return out
	# 先结算已存满的招式熟练度（抬层数后立刻进级）
	if XTianqiSkillLevel.uses_on(st):
		var before := {}
		for a in st.battle_members():
			for r in a.mastery_group.keys():
				before["%d:%d" % [a.actor_id, int(r)]] = int(a.mastery_group[r][0])
		XTianqiSkillLevel.settle(st)
		for a in st.battle_members():
			for r in a.mastery_group.keys():
				var k := "%d:%d" % [a.actor_id, int(r)]
				var after := int(a.mastery_group[r][0])
				if after > int(before.get(k, 0)):
					out.append("%s 技能 %d 结算升至 Lv.%d" % [a.display_name(), int(r), after])
	# 背包里的 5★ 精通书（CE 升级技能星级）：有主机节点时走 XItemScene 正式使用，消耗物品
	if host != null and XTianqiSecrets.on(st):
		XTianqiSecrets._ensure_index()
		var ids := st.items.keys()
		ids.sort()
		for raw_id in ids:
			var iid := int(raw_id)
			if st.item_count(iid) <= 0:
				continue
			var info = XTianqiSecrets._ce_item_info.get(iid)
			if not (info is Dictionary) or int(info.get("mastery_max", 0)) <= 0:
				continue
			var item := XDB.rec("Items", iid)
			for a in fighters_by_offense(st):
				if st.item_count(iid) <= 0:
					break
				if not XTianqiSecrets.item_learn_reason(a, item, st).is_empty():
					continue
				var used := await use_item(host, st, iid, a, 1)
				if used > 0:
					out.append("%s 用精通书 %s×%d" % [a.display_name(), str(item.get("name", iid)), used])
	return out


## 2. 修炼：天启篇全队八项强化（每 3 层开 1 级，花精魂），走正式 XTraining.confirm → XTianqiMoney.train
static func train(st: XState, reserve_ratio := 0.1) -> Array:
	var out := []
	if st == null or not XTianqiMoney.training_on(st) or st.battle_members().is_empty():
		return out
	var open_lv := XTianqiMoney.training_open(st)
	if open_lv <= 0:
		return out
	var order := [2, 4, 0, 3, 5, 6, 1, 7]  # 物攻/魔攻/生命/物防/魔防/敏捷/魔法/幸运
	var aid := int(st.battle_members()[0].actor_id)
	var changed := true
	var guard := 0
	while changed and guard < 80:
		changed = false
		guard += 1
		for p in order:
			var lv := XTianqiMoney.training_level(st, p)
			if lv >= open_lv or lv >= XTianqiMoney.training_levels():
				continue
			var cost := XTianqiMoney.training_price(st, lv + 1)
			var keep := int(floorf(float(st.gold) * reserve_ratio)) if reserve_ratio > 0.0 else 0
			if cost <= 0 or int(st.gold) - cost < keep:
				continue
			var msg := XTraining.confirm(st, aid, p)
			if msg == "强化成功" or msg == "修炼成功":
				out.append("修炼 %s Lv.%d→%d（-%d 精魂）" % [XTraining.PARAM_NAMES[p], lv, lv + 1, cost])
				changed = true
	return out


## 3. 法宝浸染：绑定／自选本命 → 结算待选词条 → 花异源浸染升阶（XTianqiJinran.advance）→ 30+ 层铁匠升阶（XTianqiJinranForge.upgrade）
static func _jinran_pick_best(cands: Array, old_entry) -> int:
	# 0＝留旧，1..N＝新候选；优先选浓音或输出/暴击/终伤向词条
	var opts := [old_entry] + cands
	var best_i := 0
	var best_sc := -1.0
	for i in opts.size():
		if not (opts[i] is Dictionary):
			continue
		var k := str(opts[i].get("key", ""))
		var tone := str(opts[i].get("tone", ""))
		var sc := 2.0 if tone == "nong" else 1.0
		if k in ["lieguang", "pojun", "fenghuo", "juyi", "manying"]:
			sc += 1.5
		if sc > best_sc:
			best_sc = sc
			best_i = i
	return best_i


static func jinran(st: XState) -> Array:
	var out := []
	if st == null or not XTianqiJinran.on(st):
		return out
	var changed := false
	for a in fighters_by_offense(st):
		var aid := int(a.actor_id)
		var bres := XTianqiJinran.ensure_bound(st, aid, false)
		if str(bres.get("state", "")) == "pick":
			var opts := XTianqiJinran.pick_options(st, aid)
			if not opts.is_empty():
				var pres := XTianqiJinran.pick(st, aid, int(opts[0]))
				if pres.has("ok"):
					out.append("%s 自选本命法宝 %d" % [a.display_name(), int(opts[0])])
					changed = true
		# 结算待选词条
		var pend = XTianqiJinran.pending(st, aid)
		if pend is Dictionary:
			var idx := _jinran_pick_best(pend.get("cands", []), pend.get("old"))
			var cres := XTianqiJinran.choose(st, aid, idx)
			if cres.has("ok"):
				out.append("%s 本命待选定为 %s" % [a.display_name(), str(cres.ok.get("key", ""))])
				changed = true
		# 铁匠升阶（30+ 层如奈叶旭日之心，材料异源够才升）
		if XTianqiJinranForge.check(st, aid).is_empty():
			var fres := XTianqiJinranForge.upgrade(st, aid)
			if fres.has("ok"):
				out.append("%s 本命铁匠升阶为 %s" % [a.display_name(), str(fres.ok.get("name", ""))])
				changed = true
		# 浸染升阶（每轮每名出战角色在异源够时尝试升阶，最多 4 次防无限退阶消耗）
		var tries := 0
		while tries < 4:
			tries += 1
			var pv := XTianqiJinran.preview(st, aid)
			if pv.is_empty() or int(pv.get("tier", 4)) >= XTianqiJinran.MAX_TIER or pv.get("pending") != null:
				break
			var cost := int(pv.get("cost", 0))
			if cost <= 0 or XTianqiJinran.material_count(st) < cost:
				break
			var ares := XTianqiJinran.advance(st, aid)
			if ares.has("error"):
				break
			changed = true
			out.append("%s 本命浸染 %s（%d→%d 阶，-%d 异源）" % [a.display_name(), "成功" if bool(ares.ok) else "失败", int(ares.from), int(ares.to), int(ares.cost)])
			if ares.get("pending") is Dictionary:
				var pidx := _jinran_pick_best(ares.pending.get("cands", []), ares.pending.get("old"))
				XTianqiJinran.choose(st, aid, pidx)
			if not bool(ares.ok):
				break
	if changed:
		clear_equip_cache()
	return out


## 4. 符文之语：给身上尚无有效符文之语的武器／防具，预检背包符石与升级槽全齐后，逐颗走 XGearUpgrade.apply 合成天启 36 条有效配方
static func runewords(st: XState) -> Array:
	var out := []
	if st == null or not XTianqiRunewords.on(st):
		return out
	var changed := false
	for a in fighters_by_offense(st):
		if not XTianqiRunewords.active_of(a, st).is_empty():
			continue  # 一人只生效一条，已有有效符文之语就不再做
		var role := actor_role(a)
		var crafted := false
		for slot in a.equips.size():
			if crafted:
				break
			var eq = a.equips[slot]
			if not (eq is Dictionary) or eq.is_empty() or not (eq.get("runewords", []) as Array).is_empty():
				continue
			var slots_left := int(eq.get("upgradeSlots", 6))
			if slots_left < 3:
				continue
			var cands := XTianqiRunewords.recipes_for(eq, st).filter(func(r): return bool(r.get("_rw_active", false)))
			if cands.is_empty():
				continue
			# 按档位高优先、角色定位契合排序
			cands.sort_custom(func(x, y):
				var sx := int(x.get("tier", 1)) * 100 + int(x.get("pct", 0))
				var sy := int(y.get("tier", 1)) * 100 + int(y.get("pct", 0))
				if role == "坦克" and str(x.get("stat_kind", "")) == "guard":
					sx += 40
				if role == "坦克" and str(y.get("stat_kind", "")) == "guard":
					sy += 40
				if role == "辅助" and str(x.get("stat_kind", "")) == "heal":
					sx += 40
				if role == "辅助" and str(y.get("stat_kind", "")) == "heal":
					sy += 40
				return sx > sy)
			for rec in cands:
				var mats: Array = (rec.get("materials", []) as Array).map(func(v): return int(v))
				if mats.is_empty() or mats.size() > slots_left:
					continue
				# 汇总需求数量，避免重复符石误判
				var need := {}
				for mid in mats:
					need[mid] = int(need.get(mid, 0)) + 1
				var ok := true
				for mid in need:
					if st.item_count(int(mid)) < int(need[mid]):
						ok = false
						break
					var irec := XDB.rec("Items", int(mid))
					if XGearUpgrade.reason(eq, irec, st.item_count(int(mid))) != "":
						ok = false
						break
				if not ok:
					continue
				# 确认镶完后立刻结算（不被更长配方挂起）；若会挂起且孔位还有余，先跳过改选不挂起的，实在没有再镶
				var sim: Dictionary = (eq as Dictionary).duplicate(true)
				sim["upgradeSlots"] = slots_left - mats.size()
				var hist: Array = sim.get("upgrades", []).map(func(u): return int(u.item)) + mats
				if XRunewords.PENDING_V062 and XTianqiRunewords.can_grow(sim, hist, hist.size() - mats.size(), mats.size(), true):
					continue
				for mid in mats:
					XGearUpgrade.apply(st, eq, int(mid))
				if not XTianqiRunewords.recipe_of_gear(eq).is_empty():
					XTianqiRunewords.set_active_slot(a, slot)
					out.append("%s 的 %s 镶成符文之语「%s」（-%d 符石）" % [a.display_name(), str(eq.get("baseName", eq.get("name", ""))), str(rec.get("name", "")), mats.size()])
					crafted = true
					changed = true
					break
	if changed:
		clear_equip_cache()
	return out


## 6. 七印揭印换装：31+ 层同步首杀与印钥 → 印屑够时兑换封件 → 全部解封进背包 → 领神器 → 智能评分换装
static func qiyin(st: XState) -> Array:
	var out := []
	if st == null or not XTianqiQiyin.allowed(st):
		return out
	var seals := XTianqiQiyin.unlocked_seals(st)
	if seals.is_empty():
		return out
	var changed := false
	var notes := XTianqiQiyin.sync(st)
	if not notes.is_empty():
		out.append("七印祭坛同步首杀/印钥 %d 项" % notes.size())
		changed = true
	# 印屑够时兑换封件（优先换套装件，再换武器；每次最多换 3 件）
	var ex_cfg: Dictionary = XTianqiQiyinDrop.data().get("exchange", {})
	var set_cost := int(ex_cfg.get("set", 0))
	var wpn_cost := int(ex_cfg.get("weapon", 0))
	var ex_guard := 0
	while ex_guard < 3 and set_cost > 0 and XTianqiQiyin.shards(st) >= set_cost:
		ex_guard += 1
		var seal := str(seals[(ex_guard - 1) % seals.size()])
		var kind := XTianqiQiyinDrop.KIND_WEAPON if (wpn_cost > 0 and ex_guard == 1 and XTianqiQiyin.shards(st) >= wpn_cost and XTianqiQiyinEquip.in_bag(st, "weapon").is_empty()) else XTianqiQiyinDrop.KIND_SET
		var r := XTianqiQiyinEquip.exchange(st, kind, seal, XTianqiQiyin._rng(st))
		if not bool(r.get("ok", false)):
			break
		out.append("七印印屑兑换 %s（-%d 印屑）" % [XTianqiQiyin.sealed_label(r.item), int(r.cost)])
		changed = true
	# 把印库中所有未解封件解封生成装备进背包
	var bag: Array = XTianqiQiyin.progress(st).bag
	var rev_cnt := 0
	for i in bag.size():
		if not bool(bag[i].get("revealed", false)):
			XTianqiQiyin.reveal(st, i)
			rev_cnt += 1
	if rev_cnt > 0:
		out.append("七印解封 %d 件装备" % rev_cnt)
		changed = true
	var arts := XTianqiQiyin.claim(st)
	if not arts.is_empty():
		out.append("七印领取神器 %d 件" % arts.size())
		changed = true
	if changed:
		clear_equip_cache()
		equip_direct(st)
	return out


## 7. 号卷：背包里有号卷时，按「全队不重复学同一卷＋角色档位上限」挑出战成员，走正式 use_item 学习并扣物品
static func trumpet(st: XState, host: Node) -> Array:
	var out := []
	if st == null or host == null or not XTianqiTrumpet.on(st):
		return out
	var team: Array = st.battle_members()
	if team.is_empty():
		return out
	for sc in XTianqiTrumpet.scrolls():
		var n := int(sc.n)
		var iid := int(sc.item)
		var sid := int(sc.skill)
		if st.item_count(iid) <= 0:
			continue
		# 已有人学过这一卷：为了凑七号齐鸣，全队不重复学同一卷
		if team.any(func(a): return XTianqiTrumpet.has(a, n)):
			continue
		var best: XActor = null
		var best_room := -1
		for a in team:
			if not XPowerBooks.can_learn(a, sid):
				continue
			var room := XPowerBooks.limit(a) - XPowerBooks.learned(a).size()
			if room > best_room:
				best_room = room
				best = a
		if best == null:
			continue
		var used := await use_item(host, st, iid, best, 1)
		if used > 0:
			out.append("%s 学会号卷「%s」（-1 卷）" % [best.display_name(), str(sc.name)])
	return out


## 8. 秘籍格：有空位先启封已封秘籍 → 背包占格秘籍按价值学习；满格且背包新书更强且精魂够封印费时，先 XTianqiSecrets.seal 封印最弱的再学
static func _secret_skill_score(sid: int) -> float:
	XTianqiSecrets._ensure_index()
	var sp = XTianqiSecrets._gongfa_by_skill.get(sid)
	if sp is Dictionary:
		return float(int(sp.get("tier", 1))) * 30.0 + float(int(sp.get("damage_pct", 0))) + 10.0
	var sk := XDB.rec("Skills", sid)
	return float(int(sk.get("meta", {}).get("quality", 1))) * 5.0 + (20.0 if XTianqiSecrets.is_conversion_skill(sid) else 0.0)


static func secrets(st: XState, host: Node) -> Array:
	var out := []
	if st == null or host == null or not XTianqiSecrets.on(st):
		return out
	XTianqiSecrets._ensure_index()
	var team := fighters_by_offense(st)
	# (1) 有空位时优先启封已封秘籍
	for a in team:
		var cap := XTianqiSecrets.limit(a, st)
		while XTianqiSecrets.used_slots(a, st) < cap:
			var sealed := XTianqiSecrets.sealed_ids(a, st)
			if sealed.is_empty():
				break
			sealed.sort_custom(func(x, y): return _secret_skill_score(int(x)) > _secret_skill_score(int(y)))
			var ures := XTianqiSecrets.unseal(st, a, int(sealed[0]))
			if not bool(ures.get("ok", false)):
				break
			out.append("%s 启封秘籍 %s" % [a.display_name(), str(XDB.rec("Skills", int(sealed[0])).get("name", sealed[0]))])
	# (2) 扫背包里占格的直接技能书（code 43）
	var books := []
	var ids := st.items.keys()
	ids.sort()
	for raw_id in ids:
		var iid := int(raw_id)
		if st.item_count(iid) <= 0:
			continue
		var item := XDB.rec("Items", iid)
		if item.is_empty() or not [0, 2].has(int(item.get("occasion", 0))):
			continue
		if XTianqiTrumpet.of_item(iid) > 0:
			continue
		var sids := []
		for e in item.get("effects", []):
			if int(e.get("code", 0)) == 43 and XTianqiSecrets.occupies_slot(int(e.get("dataId", 0))):
				sids.append(int(e.get("dataId", 0)))
		if sids.size() != 1:
			continue
		var sid := int(sids[0])
		books.append({"id": iid, "sid": sid, "item": item, "score": _secret_skill_score(sid)})
	books.sort_custom(func(x, y): return float(x.score) > float(y.score))
	for bk in books:
		var iid := int(bk.id)
		var item: Dictionary = bk.item
		for a in team:
			if st.item_count(iid) <= 0:
				break
			var reason := XTianqiSecrets.item_learn_reason(a, item, st)
			if reason == "":
				var used := await use_item(host, st, iid, a, 1)
				if used > 0:
					out.append("%s 习得秘籍「%s」（格 %d/%d）" % [a.display_name(), str(item.get("name", iid)), XTianqiSecrets.used_slots(a, st), XTianqiSecrets.limit(a, st)])
			elif reason.contains("须先封印"):
				# 满格：找身上已生效的最弱占格秘籍，若新书明显更强且精魂够封印费则先封印再学
				var act := XTianqiSecrets.active_ids(a, st)
				if act.is_empty():
					continue
				act.sort_custom(func(x, y): return _secret_skill_score(int(x)) < _secret_skill_score(int(y)))
				var weak_sid := int(act[0])
				if float(bk.score) <= _secret_skill_score(weak_sid) + 5.0:
					continue
				var cost := XTianqiSecrets.seal_cost(st, a)
				if int(st.gold) < cost:
					continue
				var sres := XTianqiSecrets.seal(st, a, weak_sid)
				if bool(sres.get("ok", false)):
					out.append("%s 封印旧秘籍 %d（-%d 精魂）" % [a.display_name(), weak_sid, int(sres.get("cost", 0))])
					if XTianqiSecrets.item_learn_reason(a, item, st) == "":
						var used2 := await use_item(host, st, iid, a, 1)
						if used2 > 0:
							out.append("%s 习得更强秘籍「%s」" % [a.display_name(), str(item.get("name", iid))])
	return out


## 9. 道法（天启篇烙印七境分支＋三槽悟道法，走 XTianqiBrandRealm.choose / daofa_roll / choose_daofa）
static func _pick_branch_key(a: XActor, r: int) -> String:
	var list := XTianqiBrandRealm.branches(r)
	if list.is_empty():
		return ""
	var role := actor_role(a)
	var prefer: Array = ["buyi", "dingxing", "yingfeng", "jingu", "huilan", "dichen"] if role in ["坦克", "辅助"] else ["jiehuo", "huaren", "fenggu", "wentian", "kaiyin", "jieyin", "nilin", "jisha"]
	for k in prefer:
		for b in list:
			if str(b.get("key", "")) == k:
				return k
	return str(list[0].get("key", ""))


static func _pick_daofa_key(a: XActor, choices: Array) -> String:
	var role := actor_role(a)
	var prefer: Array = ["hufa", "jinshen", "huichun", "fenshen", "lingtai", "pojia", "benming", "linggen", "lianji"] if role in ["坦克", "辅助"] else ["pojia", "benming", "lianji", "linggen", "lingtai", "hufa", "fenshen", "jinshen", "huichun"]
	for k in prefer:
		if choices.has(k):
			return k
	return str(choices[0]) if not choices.is_empty() else ""


static func daofa(st: XState) -> Array:
	var out := []
	if st == null or not XTianqiBrandRealm.on(st):
		return out
	for a in st.battle_members():
		var realm := XTianqiBrand.realm(a)
		for r in range(1, realm + 1):
			if XTianqiBrandRealm.picked(a, r):
				continue
			var bkey := _pick_branch_key(a, r)
			if bkey != "" and XTianqiBrandRealm.choose(st, a, r, bkey) == "":
				out.append("%s 选择 %s 分支「%s」" % [a.display_name(), XTianqiBrand.stage_name(r), bkey])
		if XTianqiBrandRealm.daofa_on(st):
			for slot_r in XTianqiBrandRealm.pending_daofa_slots(a, st):
				var roll := XTianqiBrandRealm.daofa_roll(st, a, int(slot_r))
				var choices: Array = roll.get("choices", [])
				if choices.is_empty():
					continue
				var dkey := _pick_daofa_key(a, choices)
				var spec_val := 0
				var dmode := ""
				if dkey == "benming" or dkey == "linggen":
					var known := XZhenqi.known_specs(st, dkey)
					if dkey == "benming":
						for eq in a.equip_list():
							if str(eq.get("kind", "")) == "weapon" and known.has(int(eq.get("wtypeId", 0))):
								spec_val = int(eq.get("wtypeId", 0))
								dmode = "choose"
								break
					if dmode == "":
						dmode = "random"
						spec_val = int(roll.get("random_spec", {}).get(dkey, 0))
				if XTianqiBrandRealm.choose_daofa(st, a, int(slot_r), dkey, spec_val, dmode) == "":
					out.append("%s 领悟道法「%s」" % [a.display_name(), str(XZhenqi.DAOFA_NAME.get(dkey, dkey))])
	return out


## 10. 深渊：深渊商人现身且本层战利品点足够时，走正式 XTianqiMerchant.draw 抽珍藏／寻宝并换装
static func abyss(st: XState) -> Array:
	var out := []
	if st == null or not XTianqiMerchant.on(st) or not XAbyssMerchant.has_merchant(st):
		return out
	var cur = XAbyssMerchant.run(st)
	if cur == null or not cur.has("identity"):
		return out
	var key := str(cur.identity.key)
	var limit := int(XAbyssMerchant.config().get("visitLimit", 3))
	var groups := ["武器", "防具", "饰品"]
	var changed := false
	while int(cur.used) < limit:
		var bal := XAbyssMerchant.balance(st, key)
		var drew := false
		# 优先尝试「珍藏」（60 点，选非稀有传说词条）
		for g in groups:
			var choices := XTianqiMerchant.collection_choices(st, g).filter(func(c): return not bool(c.get("rare", false)) and int(c.get("cost", 999)) <= bal)
			if choices.is_empty():
				continue
			var pick: Dictionary = choices[0]
			var res = XTianqiMerchant.draw(st, "collection", g, str(pick.key))
			if res is Dictionary:
				out.append("深渊商人珍藏 %s：%s（-%d 点）" % [g, str(res.get("name", "")), int(pick.cost)])
				drew = true
				changed = true
				break
		if drew:
			continue
		# 再尝试「寻宝」（10 点）
		var tcost := XTianqiMerchant.cost("treasure")
		if tcost <= 0 or bal < tcost:
			break
		for g in groups:
			if XTianqiMerchant.bodies(st, g, "treasure").is_empty():
				continue
			var res = XTianqiMerchant.draw(st, "treasure", g)
			if res is Dictionary:
				out.append("深渊商人寻宝 %s：%s（-%d 点）" % [g, str(res.get("name", "")), tcost])
				drew = true
				changed = true
				break
		if not drew:
			break
	if changed:
		clear_equip_cache()
		equip_direct(st)
	return out
