class_name XXiyouNerf
extends RefCounted
## 西游档角色平衡：五河琴里、天剑·非天削弱（T465，D283／D286），马宝国「混元大成」调整（T563，D293）。
## 仅在已载入西游档（XState.current != null 且非天启篇）时经 XDB.rec 返回副本，
## 不修改 XDB.table 共享原表，天启篇（XTianqi.active）与无存档静态表校验零改动。
## 读档（XState.from_dict → after_load）与跨档星级仓库存取（sync_gear_for_state）按当前开关双向同步
## 既有 Weapon 87 实例，保留随机浮动 params、强化、宝珠、符文之语与词缀叠加。
## 回退：ENABLED = false 后 clear_cache() 还原原版；原版参照测试由 XCanglong.original_data() 一并关闭。

static var ENABLED := true

# ---- 五河琴里（159）定稿参数（全部整数）----
const KOTORI_ACTOR := 159
const KOTORI_SKILLS := [10055, 10056, 10057, 10058]
const KOTORI_BASE_DMG := 5000          # 固定底数：原 100000 → 5000
const KOTORI_FIRE_MUL := 2             # T465 火力值系数：原 10055(*8)/10056(*10)/10057(*10)/10058(*5) → 统一 *2（T624 关时用）
const KOTORI_WPN := 87                 # 天外天·灼烂歼鬼
# T465 专武值（T624 关时用）：物/火增幅 +1200%→+200%，专属技能伤 +1500%→+200%，终伤 passiveHarmRi +600→+150
const KOTORI_WPN_T465 := {"el1": 200, "el2": 200, "sp": 200, "hm": 150}
const KOTORI_WPN_ORIG := {"el1": 1200, "el2": 1200, "sp": 1500, "hm": 600}

# ---- T624（D303 Kyo 11-28「五河伤害期望 0.8 狂刀」「火力值不永久保留，每次战斗重新积累」，事项 112 改法 A、50/70 级一起压平）----
# 回退：KOTORI_T624 = false 回到 T465 定稿（火力项 *2、专武 200/200/150）；FIRE_RESET = false 回到火力值跨战斗永久累积。
static var KOTORI_T624 := true
static var FIRE_RESET := true
const FIRE_VAR := 1510                 # 火力值（全局变量）
const FIRE_STEP := 100                 # 每命中一个目标 +100，500 封顶 → 5 档
# 改法 A：火力项 (1+v[1510]*K) → (1+v[1510]/100*N)，炮（10055/10056）、斧（10057/10058）分开
static var KOTORI_FIRE_N_GUN := 1
static var KOTORI_FIRE_N_AXE := 8
# 聚合炮 10056：火力 500 时打一发、扣回 0 重新爬坡（还要先放一次蓄力），原攻击系数 300 时这一轮比一直连珠炮少约三成；
# 攻击系数加到这个数，让「蓄满放聚合炮」和「一直连珠炮」差不多（不超过后者）
static var KOTORI_JUHE_ATK := 500
# 专武 87 重配（低档无专武时靠火力项压平，75/80 级的强度挪到专武上）
static var KOTORI_WPN_T624 := {"el1": 300, "el2": 1800, "sp": 3000, "hm": 150}  # el1 物理（斧）、el2 火焰（炮）
# 开战清零时一并收回的「火力 500」技能与状态（同公共事件 1712／1709 在火力 0 时的处理）
const FIRE_SKILLS := [10056, 10057, 10559, 10561]
const FIRE_STATES := [2765, 2769]

# ---- 天剑·非天（147）D286 再平衡参数（全部整数）----
const FEITIAN_ACTOR := 147
const FEITIAN_SKILL_COEF := {
	10072: [33000, 6000],              # 基础 剑*非天
	10485: [43300, 1200],              # 进化 剑*唯一（13段纯粹）
	10481: [43300, 3000],              # 进化 麒麟湮灭斩
	10483: [43300, 3000],              # 进化 剑*非天
	10484: [43300, 3000],              # 进化 万剑灭
	10486: [43300, 3000],              # 进化 三尊·灵宝镇山河
	10487: [43300, 3000],              # 进化 三尊·元始炼阴阳
	10488: [43300, 3000],              # 进化 三尊·道德漫天下
	10489: [43300, 3000],              # 进化 万古一人行
}
const FEITIAN_CRI_CAP := 5             # 暴击率进公式封顶 500%
const FEITIAN_ST_2739 := 2739          # 极光剑一*破：原代码 *2.5 → 按卡面修回 *1.5
const FEITIAN_ST_2739_PCT := 150

# ---- 马宝国「混元大成」（60，技能 5115／状态 908）D293 丙（Kyo 11-27 事项 86：「丙：×300＋积分×5000（线性）」）----
# 原版：(受到伤害*90+物攻*90+自身最大生命*90)*(1+肝帝积分/100)
# 丙：  (受到伤害*300+物攻*300+自身最大生命*300)+肝帝积分*5000
# 三项系数 90→300，积分不再整体乘，改成单独加一项（线性、不封顶）；
# 触发规则（每段、伤害值≥0 即反）与最大生命 +10000 不变。
const HUNYUAN_SKILL := 5115
const HUNYUAN_STATE := 908
const HUNYUAN_ORIG_K := 90             # 原版三项系数（只用来认原表达式）
const HUNYUAN_K := 300                 # 丙：三项系数
const HUNYUAN_POINTS_K := 5000         # 丙：每 1 点肝帝积分加的反伤
const HUNYUAN_OLD_TEXT := "反弹(受到伤害*90+物攻*90+自身最大生命*90)*(1+肝帝积分/100)"
const HUNYUAN_NEW_TEXT := "反弹(受到伤害*300+物攻*300+自身最大生命*300+肝帝积分*5000)"
const HUNYUAN_OLD_JS := "user.gainHp(((-1 * damage1-damage2-damage3) * 90) * (1 + v[206]*0.01));"
const HUNYUAN_NEW_JS := "user.gainHp(-1 * ((damage1 * 300 + damage3 * 300) + damage2 * 300 + v[206] * 5000));"

static var _rec_cache := {}            # "Table:id" -> [base_ref, copy_dict]
static var _gear_tpl_cache := {}       # "weapon:87" -> [orig_ref, nerfed_copy]


static func on() -> bool:
	return ENABLED


static func xiyou_save_on() -> bool:
	return ENABLED and XState.current != null and not XTianqi.active(XState.current)


static func original_data() -> void:
	ENABLED = false
	clear_cache()


static func clear_cache() -> void:
	_rec_cache.clear()
	_gear_tpl_cache.clear()
	XActor.read_touch()


static func touches(table_name: String, id: int) -> bool:
	match table_name:
		"Skills":
			return KOTORI_SKILLS.has(id) or FEITIAN_SKILL_COEF.has(id) or id == HUNYUAN_SKILL
		"Weapons":
			return id == KOTORI_WPN
		"States":
			return id == FEITIAN_ST_2739 or id == HUNYUAN_STATE
	return false


static func rec(table_name: String, id: int, base: Dictionary) -> Dictionary:
	if not ENABLED or base.is_empty():
		return base
	var key := "%s:%d" % [table_name, id]
	var cached = _rec_cache.get(key)
	if cached is Array and cached.size() == 2 and is_same(cached[0], base):
		return cached[1]
	var r: Dictionary = base.duplicate(true)
	match table_name:
		"Skills":
			if KOTORI_SKILLS.has(id):
				_patch_kotori_skill(r, id)
			elif FEITIAN_SKILL_COEF.has(id):
				var pair: Array = FEITIAN_SKILL_COEF[id]
				_patch_feitian_skill(r, int(pair[0]), int(pair[1]))
			elif id == HUNYUAN_SKILL:
				_patch_hunyuan_skill(r)
		"Weapons":
			if id == KOTORI_WPN:
				_patch_kotori_wpn87(r)
		"States":
			if id == FEITIAN_ST_2739:
				_patch_feitian_st2739(r)
			elif id == HUNYUAN_STATE:
				_patch_hunyuan_state(r)
	_rec_cache[key] = [base, r]
	return r


# ---- 五河琴里补丁 ----

static func _orig_fire_mul(id: int) -> int:
	return 8 if id == 10055 else (10 if id in [10056, 10057] else 5)


## 当前生效的火力项系数：T624 开时为每 100 火力值的 N；关时为 T465 的每 1 火力值 *2
static func fire_n(id: int) -> int:
	if not KOTORI_T624:
		return KOTORI_FIRE_MUL
	return KOTORI_FIRE_N_GUN if id in [10055, 10056] else KOTORI_FIRE_N_AXE


## 卡面火力项（不含开头的「[1+」）：N 为 1 时写「火力值/100]」
static func fire_card(id: int) -> String:
	if not KOTORI_T624:
		return "火力值*%d]" % KOTORI_FIRE_MUL
	return ("火力值/%d]" % FIRE_STEP) if fire_n(id) == 1 else ("火力值/%d*%d]" % [FIRE_STEP, fire_n(id)])


static func _fire_expr(id: int) -> String:
	return ("v[1510]/%d*%d" % [FIRE_STEP, fire_n(id)]) if KOTORI_T624 else ("v[1510]*%d" % KOTORI_FIRE_MUL)


static func _patch_kotori_skill(sk: Dictionary, id: int) -> void:
	var old_mul := _orig_fire_mul(id)
	var dmg: Dictionary = sk.get("damage", {})
	if dmg is Dictionary:
		var f := str(dmg.get("formula", ""))
		f = f.replace("100000+", "%d+" % KOTORI_BASE_DMG)
		f = f.replace("v[1510]*%d" % old_mul, _fire_expr(id))
		if _juhe_on(id):
			f = f.replace("a.atk*300", "a.atk*%d" % KOTORI_JUHE_ATK)
		dmg.formula = f
		if dmg.get("formulaGd") is String:
			var fg := str(dmg.formulaGd)
			fg = fg.replace("100000+", "%d+" % KOTORI_BASE_DMG)
			fg = fg.replace("v[1510]*%d" % old_mul, _fire_expr(id))
			if _juhe_on(id):
				fg = fg.replace("a.atk*300", "a.atk*%d" % KOTORI_JUHE_ATK)
			dmg.formulaGd = fg
		if dmg.get("formulaProgram") is Dictionary:
			_walk_kotori_ast(dmg.formulaProgram.get("steps", []), id)
	# 卡面文案同步（10058 原卡面写错为 火力值*8，一并统一为实际系数）
	var fire_txt := fire_card(id)
	_replace_note_meta(sk, "[100000+", "[%d+" % KOTORI_BASE_DMG)
	if _juhe_on(id):
		_replace_note_meta(sk, "己·物理攻击*300]", "己·物理攻击*%d]" % KOTORI_JUHE_ATK)
	for m in [10, 8, 5]:
		_replace_note_meta(sk, "火力值*%d]" % m, fire_txt)


static func _juhe_on(id: int) -> bool:
	return KOTORI_T624 and id == 10056


static func _walk_kotori_ast(node, id: int) -> void:
	if node is Dictionary:
		var op := str(node.get("op", ""))
		if op == "literal" and is_equal_approx(float(node.get("value", 0.0)), 100000.0):
			node.value = float(KOTORI_BASE_DMG)
		elif op == "binary" and str(node.get("operator", "")) == "*":
			var l = node.get("left")
			var r = node.get("right")
			if _juhe_on(id) and l is Dictionary and str(l.get("op", "")) == "property" and str(l.get("name", "")) == "atk" \
					and r is Dictionary and str(r.get("op", "")) == "literal" and is_equal_approx(float(r.get("value", 0.0)), 300.0):
				r.value = float(KOTORI_JUHE_ATK)
			if l is Dictionary and str(l.get("op", "")) == "lookup" and str(l.get("pool", "")) == "v":
				var idx = l.get("index")
				if idx is Dictionary and int(idx.get("value", 0)) == FIRE_VAR and r is Dictionary and str(r.get("op", "")) == "literal":
					r.value = float(fire_n(id))
					if KOTORI_T624:  # v[1510] → v[1510]/100
						node.left = {"op": "binary", "pos": int(l.get("pos", 0)), "operator": "/", "left": l,
							"right": {"op": "literal", "pos": int(l.get("pos", 0)), "value": float(FIRE_STEP)}}
					return
		for k in node.keys():
			_walk_kotori_ast(node[k], id)
	elif node is Array:
		for x in node:
			_walk_kotori_ast(x, id)


## 当前生效的专武 87 数值（el 物/火增幅%、sp 专属技能伤%、hm 终伤）
static func wpn87_values() -> Dictionary:
	return KOTORI_WPN_T624 if KOTORI_T624 else KOTORI_WPN_T465


## T624：每场战斗开始火力值清零（XBattleLogic.setup 调用）。只管西游档；天启篇与回退开关关时不动。
## 同公共事件 1712／1709 在火力 0 时：收回 10056／10057／10559／10561，去掉 2765／2769。
static func battle_setup(s) -> void:
	if not (ENABLED and FIRE_RESET) or s == null or XTianqi.active(s):
		return
	if float(s.variable(FIRE_VAR)) != 0.0:
		s.set_variable(FIRE_VAR, 0)
	if s.actors.has(KOTORI_ACTOR):
		var a = s.actors[KOTORI_ACTOR]
		for id in FIRE_SKILLS:
			if a.skill_ids.has(id):
				a.forget_skill(id)
		for id in FIRE_STATES:
			if a.state_ids.has(id):
				a.remove_state(id)


## 卡面「火焰/物理伤害+X%」：两系同值时照原版一行写，分开时写成「火焰伤害+A%，物理伤害+B%」
static func _el_text(v: Dictionary) -> String:
	if int(v.el1) == int(v.el2):
		return "火焰/物理伤害+%d%%" % int(v.el1)
	return "火焰伤害+%d%%，物理伤害+%d%%" % [int(v.el2), int(v.el1)]


static func _patch_kotori_wpn87(w: Dictionary) -> void:
	var v := wpn87_values()
	for el in [1, 2]:
		_replace_tag(w, "Element Amplify %d" % el, " +%d%%" % int(v["el%d" % el]))
	if w.get("yep") is Dictionary and w.yep.get("elementAmplify") is Dictionary:
		var ea: Dictionary = w.yep.elementAmplify
		for ek in ["1", "2"]:
			if ea.has(ek):
				ea[ek] = float(v["el" + ek]) / 100.0
	_replace_tag(w, "passiveHarmRi", str(int(v.hm)))
	for sid in KOTORI_SKILLS:
		_replace_tag(w, "SkillPass%d" % sid, " %d%%" % int(v.sp))
	_replace_note_meta(w, "神兵(最终伤害+600%)", "神兵(最终伤害+%d%%)" % int(v.hm))
	_replace_note_meta(w, "神兵(伤害+600%)", "神兵(伤害+%d%%)" % int(v.hm))
	_replace_note_meta(w, "火焰/物理伤害+1200%", _el_text(v))
	_replace_note_meta(w, "专属技能伤害+1500%", "专属技能伤害+%d%%" % int(v.sp))


# ---- 天剑·非天补丁 ----

static func _patch_feitian_skill(sk: Dictionary, old_coef: int, new_coef: int) -> void:
	var dmg: Dictionary = sk.get("damage", {})
	if dmg is Dictionary:
		var f := str(dmg.get("formula", ""))
		f = f.replace("* %d *" % old_coef, "* %d *" % new_coef)
		f = f.replace("user.cri", "Math.min(user.cri,%d)" % FEITIAN_CRI_CAP)
		f = f.replace("a.cri", "Math.min(a.cri,%d)" % FEITIAN_CRI_CAP)
		dmg.formula = f
		if dmg.get("formulaGd") is String:
			var fg := str(dmg.formulaGd)
			fg = fg.replace("* %d *" % old_coef, "* %d *" % new_coef)
			fg = fg.replace("a.cri", "minf(a.cri,%d.0)" % FEITIAN_CRI_CAP)
			dmg.formulaGd = fg
		if dmg.get("formulaProgram") is Dictionary:
			_walk_feitian_ast(dmg.formulaProgram.get("steps", []), float(old_coef), float(new_coef))
	# 卡面文案同步标明暴击率计入上限。
	var cap_txt := "暴击率(上限%d%%)" % (FEITIAN_CRI_CAP * 100)
	if str(sk.get("note", "")).contains("暴击率") and not str(sk.get("note", "")).contains("上限%d%%" % (FEITIAN_CRI_CAP * 100)):
		_replace_note_meta(sk, "暴击率", cap_txt)
	elif str(sk.get("note", "")).contains("暴击*2") and not str(sk.get("note", "")).contains("上限%d%%" % (FEITIAN_CRI_CAP * 100)):
		_replace_note_meta(sk, "暴击*2", "暴击(上限%d%%)*2" % (FEITIAN_CRI_CAP * 100))


static func _walk_feitian_ast(node, old_coef: float, new_coef: float) -> Variant:
	if node is Dictionary:
		var op := str(node.get("op", ""))
		if op == "literal" and is_equal_approx(float(node.get("value", 0.0)), old_coef):
			node.value = new_coef
			return node
		if op == "property" and str(node.get("receiver", "")) == "a" and str(node.get("name", "")) == "cri":
			return {"op": "math", "pos": int(node.get("pos", 0)), "name": "min", "args": [node, {"op": "literal", "pos": 0, "value": float(FEITIAN_CRI_CAP)}]}
		for k in node.keys():
			node[k] = _walk_feitian_ast(node[k], old_coef, new_coef)
		return node
	if node is Array:
		for i in range(node.size()):
			node[i] = _walk_feitian_ast(node[i], old_coef, new_coef)
	return node


static func _patch_feitian_st2739(st: Dictionary) -> void:
	var k := float(FEITIAN_ST_2739_PCT) / 100.0
	for e in st.get("effects", []):
		if e is Dictionary and str(e.get("op", "")) == "mul" and is_equal_approx(float(e.get("k", 0.0)), 2.5):
			e.k = k
	st.note = str(st.get("note", "")).replace("value * 2.5", "value * %.1f" % k)


static func _patch_hunyuan_skill(sk: Dictionary) -> void:
	# 卡面效果行换成丙的式子；描述「我再让你500招」与最大生命 +10000 行不动。
	_replace_note_meta(sk, HUNYUAN_OLD_TEXT, HUNYUAN_NEW_TEXT)


static func _hy_lit(v: float) -> Dictionary:
	return {"op": "literal", "pos": 0, "value": v}


static func _hy_bin(o: String, l: Dictionary, r: Dictionary) -> Dictionary:
	return {"op": "binary", "pos": 0, "operator": o, "left": l, "right": r}


static func _hy_local(n: String) -> Dictionary:
	return {"op": "local", "pos": 0, "name": n}


static func _patch_hunyuan_state(st: Dictionary) -> void:
	# 只换 gainHp 的数值表达式（damage1＝ceil(受到伤害)、damage2＝最大生命、damage3＝物攻）：
	# ((-1*D - H - A) * 90) * (1 + v[206]*0.01) → -1 * ((D * 300 + A * 300) + H * 300 + v[206] * 5000)。
	# 「value >= 0」门槛、React 顺序与扣血结算仍走原状态脚本。
	for effect in st.get("effects", []):
		if not effect is Dictionary or effect.get("phase") != "react" or effect.get("op") != "effect_program":
			continue
		for branch in effect.program.get("steps", []):
			if branch.get("op") != "if":
				continue
			for step in branch.yes.get("steps", []):
				var v: Dictionary = step.get("value", {}) if step.get("op") == "expr" else {}
				if v.get("op") != "gain" or v.get("resource") != "hp":
					continue
				var amount: Dictionary = v.amount
				var coef: Dictionary = amount.get("left", {}).get("right", {})
				var points: Dictionary = amount.get("right", {}).get("right", {})
				var pool: Dictionary = points.get("left", {})
				if not (is_equal_approx(float(coef.get("value", 0.0)), float(HUNYUAN_ORIG_K)) and points.get("operator") == "*"
						and is_equal_approx(float(points.get("right", {}).get("value", 0.0)), 0.01)
						and pool.get("op") == "lookup" and pool.get("pool") == "v"):
					push_error("T563 混元状态 908 的反伤表达式与预期不符，未改动")
					continue
				var k := float(HUNYUAN_K)
				var inner := _hy_bin("+",
					_hy_bin("+", _hy_bin("*", _hy_local("damage1"), _hy_lit(k)), _hy_bin("*", _hy_local("damage3"), _hy_lit(k))),
					_hy_bin("*", _hy_local("damage2"), _hy_lit(k)))
				v.amount = _hy_bin("*", _hy_lit(-1.0), _hy_bin("+", inner, _hy_bin("*", pool, _hy_lit(float(HUNYUAN_POINTS_K)))))
	st.note = str(st.get("note", "")).replace(HUNYUAN_OLD_JS, HUNYUAN_NEW_JS)


# ---- 既有 Weapon 87 实例双向同步（读档／星级仓库存取）----

static func is_tracked_gear(item: Dictionary) -> bool:
	return str(item.get("kind", "")) == "weapon" and int(item.get("base", item.get("id", 0))) == KOTORI_WPN


static func after_load(s: XState) -> int:
	if s == null:
		return 0
	var want_nerf := ENABLED and not XTianqi.active(s)
	var all := s.gear.duplicate()
	for a in s.actors.values():
		all.append_array(a.raw_equip_list())
	for w in s.warehouses.values():
		for list in w.get("items", {}).values():
			for v in list:
				if v is Dictionary:
					all.append(v)
	var seen := []
	var changed := 0
	for item in all:
		if not (item is Dictionary) or seen.any(func(x): return is_same(x, item)):
			continue
		seen.append(item)
		if sync_gear_item(item, want_nerf):
			changed += 1
	if changed > 0:
		for a in s.actors.values():
			a.refresh_passive()
	return changed


static func sync_gear_for_state(s: XState, item: Dictionary) -> bool:
	var want_nerf := ENABLED and s != null and not XTianqi.active(s)
	return sync_gear_item(item, want_nerf)


static func _wpn87_pair() -> Array:
	var arr = XDB.table("Weapons")
	if not (arr is Array) or KOTORI_WPN >= arr.size() or not (arr[KOTORI_WPN] is Dictionary):
		return []
	var orig: Dictionary = arr[KOTORI_WPN]
	var cached = _gear_tpl_cache.get("weapon:87")
	if cached is Array and cached.size() == 2 and is_same(cached[0], orig):
		return cached
	var nw: Dictionary = orig.duplicate(true)
	_patch_kotori_wpn87(nw)
	var pair := [orig, nw]
	_gear_tpl_cache["weapon:87"] = pair
	return pair


static func sync_gear_item(item: Dictionary, want_nerf: bool) -> bool:
	if not is_tracked_gear(item):
		return false
	var own_note := str(item.get("note", ""))
	if own_note.is_empty():
		return false
	# 目标值：西游档取当前生效值（T624／T465），否则还原原版；来源可能是原版、T465 或 T624 任一版（T624：旧档已是 T465 值）
	var to_v: Dictionary = wpn87_values() if want_nerf else KOTORI_WPN_ORIG
	# 武器原备注以自定义参数段结束，后面是实例追加的词缀、符文之语、宝珠。
	var end_tag := "</Custom Parameters>"
	var end_pos := own_note.find(end_tag)
	var base_end := end_pos + end_tag.length() if end_pos >= 0 else own_note.length()
	var old_base := own_note.left(base_end)
	var extra_note := own_note.substr(base_end)
	for from_v in [KOTORI_WPN_ORIG, KOTORI_WPN_T465, KOTORI_WPN_T624]:
		# 认版本靠专属技能伤（三版 1500／200／3000 各不相同；别的项有同值，比如 T465 与 T624 终伤都是 150，不能拿来认）
		if from_v == to_v or not old_base.contains("<SkillPass10055: %d%%>" % int(from_v.sp)):
			continue
		if _sync_wpn87_from(item, old_base, extra_note, from_v, to_v):
			return true
	return false


static func _sync_wpn87_from(item: Dictionary, old_base: String, extra_note: String, from_v: Dictionary, to_v: Dictionary) -> bool:
	var from_sp := int(from_v.sp)
	var to_sp := int(to_v.sp)
	var from_hm := int(from_v.hm)
	var to_hm := int(to_v.hm)
	var new_base := old_base
	for el in [1, 2]:
		new_base = new_base.replace("<Element Amplify %d: +%d%%>" % [el, int(from_v["el%d" % el])], "<Element Amplify %d: +%d%%>" % [el, int(to_v["el%d" % el])])
	new_base = new_base.replace("<passiveHarmRi:%d>" % from_hm, "<passiveHarmRi:%d>" % to_hm)
	for sid in KOTORI_SKILLS:
		new_base = new_base.replace("<SkillPass%d: %d%%>" % [sid, from_sp], "<SkillPass%d: %d%%>" % [sid, to_sp])
	new_base = new_base.replace("神兵(最终伤害+%d%%)" % from_hm, "神兵(最终伤害+%d%%)" % to_hm)
	new_base = new_base.replace("神兵(伤害+%d%%)" % from_hm, "神兵(伤害+%d%%)" % to_hm)
	new_base = new_base.replace(_el_text(from_v), _el_text(to_v))
	new_base = new_base.replace("专属技能伤害+%d%%" % from_sp, "专属技能伤害+%d%%" % to_sp)
	if new_base == old_base:
		return false
	item.note = new_base + extra_note
	var old_meta := XZhenqi.extract_meta(old_base)
	var new_meta := XZhenqi.extract_meta(new_base)
	if item.get("meta") is Dictionary:
		_sync_wpn87_meta(item.meta, old_meta, new_meta, XZhenqi.extract_meta(extra_note))
	# yep.elementAmplify 按基值差值同步（保留宝珠／词缀／强化／符文之语叠加）
	if item.get("yep") is Dictionary and item.yep.get("elementAmplify") is Dictionary:
		var ea: Dictionary = item.yep.elementAmplify
		for ek in ["1", "2"]:
			var tag := "Element Amplify %s" % ek
			var delta := float(int(to_v["el" + ek]) - int(from_v["el" + ek])) / 100.0
			if ea.has(ek) and old_meta.get(tag) != new_meta.get(tag):
				ea[ek] = snappedf(float(ea[ek]) + delta, 0.0001)
	return true


static func _sync_wpn87_meta(meta: Dictionary, before: Dictionary, after: Dictionary, extra: Dictionary) -> void:
	var numeric := RegEx.create_from_string("^\\s*(-?\\d+(?:\\.\\d+)?)\\s*(%?)\\s*$")
	for key in before:
		if not after.has(key) or before[key] == after[key] or not meta.has(key):
			continue
		var own = meta[key]
		# 追加备注覆盖该键时保留覆盖值。例：诛魔的「+50%」按 XRunewords.check 语义是覆盖。
		if extra.get(key) == own:
			continue
		if own == before[key]:
			meta[key] = after[key]
			continue
		var old_num := numeric.search(str(before[key]))
		var new_num := numeric.search(str(after[key]))
		var add_num := numeric.search(str(extra.get(key, "")))
		if old_num == null or new_num == null or add_num == null:
			continue
		# 验证实例值确实来自原基值与追加值相加，再迁移这部分基值。
		var add := float(add_num.get_string(1))
		var suffix := old_num.get_string(2) if old_num.get_string(2) != "" else add_num.get_string(2)
		if own == " " + str(float(old_num.get_string(1)) + add) + suffix:
			meta[key] = " " + str(float(new_num.get_string(1)) + add) + suffix


# ---- 通用替换工具 ----

static func _replace_tag(rec_d: Dictionary, tag: String, new_val: String) -> void:
	var re := RegEx.create_from_string("<" + _re_escape(tag) + ":[^>]*>")
	var note := str(rec_d.get("note", ""))
	if re.search(note) != null:
		rec_d.note = re.sub(note, "<%s:%s>" % [tag, new_val], true)
	var meta = rec_d.get("meta", {})
	if meta is Dictionary and meta.has(tag):
		meta[tag] = new_val


static func _replace_note_meta(rec_d: Dictionary, old: String, rep: String) -> void:
	var note := str(rec_d.get("note", ""))
	if note.contains(old):
		rec_d.note = note.replace(old, rep)
	var meta = rec_d.get("meta", {})
	if meta is Dictionary:
		var updated := {}
		var changed := false
		for k in meta.keys():
			var ks := str(k)
			var nk: Variant = ks.replace(old, rep) if ks.contains(old) else k
			var v = meta[k]
			var nv: Variant = str(v).replace(old, rep) if (v is String and str(v).contains(old)) else v
			if nk != k or nv != v:
				changed = true
			updated[nk] = nv
		if changed:
			rec_d.meta = updated


static func _re_escape(s: String) -> String:
	var out := ""
	for ch in s:
		out += ("\\" + ch) if "\\^$.|?*+()[]{}".contains(ch) else ch
	return out
