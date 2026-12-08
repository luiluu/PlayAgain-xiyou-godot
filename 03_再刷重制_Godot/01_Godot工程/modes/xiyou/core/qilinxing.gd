class_name XQilinxing
extends RefCounted
## 西游档 142 天海麒麟星移植漏项与原版坏点修复（T702，依据 T698 盘点、T698_cc核与 Kyo 12-05 事项 131 定案）。
## 仅在已载入西游档（XState.current != null 且非天启篇）时经 XDB.rec／_rec_xiyou 返回副本，
## 不修改 XDB.table 共享原表，天启篇（XTianqi.active）与无存档静态表校验零改动。
## 同时完整移植原版 installTransplantGapBackfillRuntime.js（A2，仅西游档读档补发小爱莉与 12 角色补齐）。
## 回退：ENABLED = false、GAP_BACKFILL = false、XSmartAI.FIX_IMPORTED_AI_BALANCE = false 并 clear_cache() 还原原版；
## 原版参照测试由 XCanglong.original_data() 一并关闭。

static var ENABLED := true
static var GAP_BACKFILL := true
## T711（Kyo 12-05 D309，事项 131 小改）：三誓人剑／地剑／天剑伤害系数统一 ×0.96，按 Boss 实战 50 级 F19＋洪荒 F21 两档对狂刀定锚 1.2×；
## false＝回 T702 修后原版系数（魔攻 15/25/45、除魔值×0.1），需 clear_cache()
static var ANCHOR_T711 := true

const ACTOR := 142
const SKILL_REN := 10098
const SKILL_DI := 10099
const SKILL_TIAN := 10100
## T711 定锚系数（附则 E 全整数）：魔攻系数、除魔值千分比（原版 15/25/45、100‰）
const ANCHOR_MAT := {10098: 14, 10099: 24, 10100: 43}
const ANCHOR_MAT_ORIG := {10098: 15, 10099: 25, 10100: 45}
const ANCHOR_DEMON_PERMILLE := 96
const SKILL_LEAD_DISPLAY := 10101
const SKILL_DARK_JUSTICE := 10102
const SKILL_TASHUI := 10104
const SKILL_CHAOS_CIRCLE := 10105
const SKILL_TIANZHU := 10107
const SKILL_SANSHI := 10108
const SKILL_RUFENG := 10111
const SKILL_SHENNONG_9 := 10588
const SKILL_SHENNONG_10 := 10589
const SKILL_WANXIANG := 10590
const SKILL_SHENNONG_11 := 10591
const SKILL_SHENGJIAN := 10592
const SKILL_YUTIAN_AURA := 4892
const ADVANCE_AURAS := {10616: 7429, 10617: 7430, 10618: 7431, 10619: 7432}

# 西游档表外号段（仅西游档经 XDB.rec 返回，不动共享原表、天启篇不可见）
const SKILL_LEAD_DARK_JUSTICE := 19601  # B9 142 首位专属领袖效果技（克隆自 10101，挂开战状态 19601）
const STATE_LEAD_DARK_JUSTICE := 19601  # B9 142 首位专属领袖状态（仅战斗生效，8 维 ×1.05、爆伤 +25%）
const LEAD_FLAVOR := "黑暗之中的正义，罪业吾负，只为天下靖平。"
const LEAD_EFFECT_TEXT := "天海麒麟星位于出战首位时，出战成员爆伤 +25%、全属性 +5%，仅在战斗中生效。"
const ITEM_BP_W74 := 3501               # B3 方案 A：配方:麒麟对剑*极（E584 0.5% 掉，调 CE 1298 学配方 466／T757 关时回 463）
const ITEM_BP_W75 := 3502               # B3 方案 A：配方:麒麟对剑*星（E601 0.5% 掉，调 CE 1299 学配方 467／T757 关时回 464）
const ENEMY_BP_DROPS := {584: ITEM_BP_W74, 601: ITEM_BP_W75}

const STATE_YUTIAN := 2291
const STATE_BORUO := 2498
const STATE_SANJIAO_REN := 2733
const STATE_RENWEN := 2734
const STATE_SANJIAO_DI := 2735
const STATE_DIWEN := 2736
const STATE_SANJIAO_TIAN := 2737
const YUTIAN_ELEMENTS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12, 13, 14, 15]

const WPN_HOLY_AMP := {73: 150, 74: 200, 75: 250}
const ARMOR_BORUO := 49
const ARMOR_SHARE_MAP := {133: [7435, 10616], 7989: [7435, 10616], 134: [7434, 4892]}
const ARMOR_BAD_SUIT := [133, 134, 135, 7989]
const TRACKED_ARMORS := [49, 133, 134, 135, 7989]
const BAD_SUIT_ID := 201
const DEAD_SHARE_SKILLS := [7400, 7403, 7429, 7430, 7431, 7432, 7434, 7435]

const CE_BP_W74 := 1298
const CE_BP_W75 := 1299
const CE_ABYSS_ARMOR := 1438
const CE_SHENNONG := 2500
const CE_DEMON_VALUE := 9039

const RECIPE_YUTIAN := 460
const RECIPE_MINGDI := 462
const RECIPE_W74 := 466  # T757 开启时迁至无冲突表外号段（463 归还 Item 3045 光明独角兽）
const RECIPE_W75 := 467  # T757 开启时迁至无冲突表外号段
const RECIPE_W74_LEGACY := 463  # T702 原表外号（XXiyouForgeBooks.ENABLED = false 回退时恢复）
const RECIPE_W75_LEGACY := 464  # T702 原表外号（XXiyouForgeBooks.ENABLED = false 回退时恢复）

# ---- A2：原版 installTransplantGapBackfillRuntime.js（64 行）常量 ----
const BACKFILL_FLAG := "_transplantGapBackfill"
const BACKFILL_REVISION := 1
const GIFT_ACTORS := [150, 151, 153, 154, 155, 156, 158, 159, 162, 163, 164, 165]
const GIFT_SKILLS := [1240, 1241, 1242, 1244]
const BACKFILL_GEAR := [[151, "weapon", 4000], [154, "weapon", 83], [159, "armor", 128]]
const ELI_ARMORS := [135, 134]
const QINLI_ACTOR := 159
const CAT_FLURRY := 10439
const QINLI_FLURRY := 10621

static var _rec_cache := {}  # "Table:id" -> [base_ref, patched_copy]
static var _out_cache := {}  # "Table:id" -> [tpl_ref, out_copy]
static var _extra_recipes_cache: Array = []
static var _extra_recipes_fb_on := false


static func xiyou_save_on() -> bool:
	return ENABLED and XState.current != null and not XTianqi.active(XState.current)


static func original_data() -> void:
	ENABLED = false
	GAP_BACKFILL = false
	ANCHOR_T711 = false
	XSmartAI.FIX_IMPORTED_AI_BALANCE = false
	clear_cache()


static func clear_cache() -> void:
	_rec_cache.clear()
	_out_cache.clear()
	_extra_recipes_cache.clear()
	XActor.read_touch()


static func has_out_rec(table_name: String, id: int) -> bool:
	match table_name:
		"Skills":
			return id == SKILL_LEAD_DARK_JUSTICE
		"States":
			return id == STATE_LEAD_DARK_JUSTICE
		"Items":
			return id == ITEM_BP_W74 or id == ITEM_BP_W75
	return false


static func out_rec(table_name: String, id: int, base_table: Array) -> Dictionary:
	if not ENABLED or not has_out_rec(table_name, id):
		return {}
	var key := "%s:%d" % [table_name, id]
	var tpl_id := 0
	match table_name:
		"Skills":
			tpl_id = SKILL_LEAD_DISPLAY
		"States":
			tpl_id = 2584
		"Items":
			tpl_id = 1055 if id == ITEM_BP_W74 else 1056
	if tpl_id <= 0 or tpl_id >= base_table.size() or not (base_table[tpl_id] is Dictionary):
		return {}
	var tpl: Dictionary = base_table[tpl_id]
	var cached = _out_cache.get(key)
	if cached is Array and cached.size() == 2 and is_same(cached[0], tpl):
		return cached[1]
	var r: Dictionary = tpl.duplicate(true)
	r.id = id
	match table_name:
		"Skills":
			_patch_lead_display(r)
			var note := str(r.get("note", ""))
			var push_tag := "<StartPushState%d: 100%%>" % STATE_LEAD_DARK_JUSTICE
			if not note.contains(push_tag):
				note = note + "\n" + push_tag
			r.note = note
			r.meta = XZhenqi.extract_meta(note)
		"States":
			r.name = "领袖技能；黑暗正义"
			r.autoRemovalTiming = 0
			r.removeAtBattleEnd = true
			var traits := []
			for pid in range(8):
				traits.append({"code": 21, "dataId": pid, "value": 1.05})
			r.traits = traits
			var note := "<passiveCrHarmRi:25>\n<Cannot Remove>"
			r.note = note
			r.meta = XZhenqi.extract_meta(note)
		"Items":
			var is_74 := (id == ITEM_BP_W74)
			r.name = "配方:麒麟对剑*极" if is_74 else "配方:麒麟对剑*星"
			r.price = 0
			r.consumable = true
			r.occasion = 2
			r.scope = 0
			r.itypeId = 1
			r.effects = [{"code": 44, "dataId": CE_BP_W74 if is_74 else CE_BP_W75, "value1": 1, "value2": 0}]
			var q := "8" if is_74 else "10"
			var ici := "9" if is_74 else "10"
			var note := "<quality:%s>\n<ici:%s>\n<pos=APs text=学习需求:打造等级1 size=18 color=rgba(255,255,255,1) line=false align=0>" % [q, ici]
			r.note = note
			r.meta = XZhenqi.extract_meta(note)
	_out_cache[key] = [tpl, r]
	return r


## 麒麟对剑专武当前生效配方号：受 XXiyouForgeBooks.ENABLED 同开关控制（开：466/467；关：回退 T702 原 463/464）
static func recipe_w74_id() -> int:
	return RECIPE_W74 if XXiyouForgeBooks.ENABLED else RECIPE_W74_LEGACY


static func recipe_w75_id() -> int:
	return RECIPE_W75 if XXiyouForgeBooks.ENABLED else RECIPE_W75_LEGACY


## B3/B5 方案 A（Kyo 12-05 定案，仅西游档经 XCrafting 暴露）：战甲 460/462（珠宝）与专武（打造，T757 开时 466/467、关时回 463/464）
static func extra_recipes() -> Array:
	if not ENABLED:
		return []
	var fb_on := XXiyouForgeBooks.ENABLED
	if _extra_recipes_cache.is_empty() or _extra_recipes_fb_on != fb_on:
		_extra_recipes_fb_on = fb_on
		_extra_recipes_cache = [
			_make_recipe(RECIPE_YUTIAN, "armor", 134, [
				{"type": "armor", "id": 7989, "amount": 1, "cons": false},
				{"type": "item", "id": 2530, "amount": 200, "cons": false},
				{"type": "item", "id": 2867, "amount": 5, "cons": false},
			], "珠宝"),
			_make_recipe(RECIPE_MINGDI, "armor", 135, [
				{"type": "armor", "id": 7989, "amount": 1, "cons": false},
				{"type": "item", "id": 2530, "amount": 200, "cons": false},
				{"type": "item", "id": 2867, "amount": 5, "cons": false},
			], "珠宝"),
			_make_recipe(recipe_w74_id(), "weapon", 74, [
				{"type": "weapon", "id": 73, "amount": 1, "cons": false},
				{"type": "item", "id": 236, "amount": 50, "cons": false},
			], "打造"),
			_make_recipe(recipe_w75_id(), "weapon", 75, [
				{"type": "weapon", "id": 74, "amount": 1, "cons": false},
				{"type": "item", "id": 640, "amount": 50, "cons": false},
			], "打造"),
		]
	return _extra_recipes_cache


static func extra_recipe(id: int) -> Dictionary:
	for r in extra_recipes():
		if int(r.id) == id:
			return r
	return {}


static func _make_recipe(id: int, res_type: String, res_id: int, materials: Array, category: String) -> Dictionary:
	return {
		"id": id,
		"result": {"type": res_type, "id": res_id, "amount": 1},
		"materials": materials,
		"goldCost": 0,
		"success": 100,
		"successGain": 0,
		"level": 1,
		"category": category,
		"xp": 10,
		"xpDeprac": 0,
		"craftLevel": 1,
		"pxp": 0,
		"craftMultiple": true,
		"known": false,
	}


static func touches(table_name: String, id: int) -> bool:
	match table_name:
		"Skills":
			return id in [SKILL_REN, SKILL_DI, SKILL_TIAN, SKILL_LEAD_DISPLAY, SKILL_DARK_JUSTICE, SKILL_CHAOS_CIRCLE,
				SKILL_TIANZHU, SKILL_SHENNONG_10, SKILL_YUTIAN_AURA] or ADVANCE_AURAS.has(id)
		"States":
			return id in [STATE_YUTIAN, STATE_BORUO, STATE_SANJIAO_REN, STATE_RENWEN, STATE_SANJIAO_DI, STATE_DIWEN, STATE_SANJIAO_TIAN]
		"Weapons":
			return WPN_HOLY_AMP.has(id)
		"Armors":
			return id in TRACKED_ARMORS
		"Enemies":
			return ENEMY_BP_DROPS.has(id)
		"CommonEvents":
			return id in [CE_BP_W74, CE_BP_W75, CE_ABYSS_ARMOR, CE_SHENNONG, CE_DEMON_VALUE]
	return false


static func rec(table_name: String, id: int, base: Dictionary) -> Dictionary:
	if not ENABLED or base.is_empty():
		return base
	var key := "%s:%d" % [table_name, id]
	if table_name == "CommonEvents" and (id == CE_BP_W74 or id == CE_BP_W75):
		key += ":fb1" if XXiyouForgeBooks.ENABLED else ":fb0"
	var cached = _rec_cache.get(key)
	if cached is Array and cached.size() == 2 and is_same(cached[0], base):
		return cached[1]
	var r: Dictionary = base.duplicate(true)
	match table_name:
		"Skills":
			_patch_skill(r, id)
		"States":
			_patch_state(r, id)
		"Weapons":
			_patch_weapon(r, id)
		"Armors":
			_patch_armor(r, id)
		"Enemies":
			_patch_enemy(r, id)
		"CommonEvents":
			_patch_common_event(r, id)
	_rec_cache[key] = [base, r]
	return r


# ---- B1/B2/B6/B7：技能覆写 ----

static func _patch_skill(s: Dictionary, id: int) -> void:
	match id:
		SKILL_REN:
			_patch_sanshi_seq(s, 2486, STATE_SANJIAO_REN, 2499, STATE_RENWEN)
			_patch_anchor(s, id)
		SKILL_DI:
			_patch_sanshi_seq(s, 2487, STATE_SANJIAO_DI, 2500, STATE_DIWEN)
			_patch_anchor(s, id)
		SKILL_TIAN:
			_patch_sanshi_seq(s, 2488, STATE_SANJIAO_TIAN, 0, 0)
			_patch_anchor(s, id)
		SKILL_LEAD_DISPLAY:
			_patch_lead_display(s)
		SKILL_DARK_JUSTICE:
			_replace_share_skill(s, 7400, SKILL_DARK_JUSTICE)
		SKILL_CHAOS_CIRCLE:
			_replace_share_skill(s, 7403, SKILL_CHAOS_CIRCLE)
		SKILL_TIANZHU:
			_patch_10107(s)
		SKILL_SHENNONG_10:
			s.occasion = 2
		SKILL_YUTIAN_AURA:
			_patch_4892(s)
		_:
			if ADVANCE_AURAS.has(id):
				_replace_share_skill(s, int(ADVANCE_AURAS[id]), id)


static func _patch_sanshi_seq(s: Dictionary, old_sanjiao: int, new_sanjiao: int, old_wen: int, new_wen: int) -> void:
	var cond_92 := "if user.hasArmor($dataArmors[135]) || user._skills.includes(10592)"
	var note := str(s.get("note", ""))
	note = note.replace("if user.hasSkill(7409)", "if user.hasSkill(10111)")
	note = note.replace("Add State %d: user" % old_sanjiao, "Add State %d: user" % new_sanjiao)
	if old_wen > 0:
		note = note.replace("if user._skills.includes(7406)", "if user._skills.includes(10108)")
		note = note.replace("Add State %d: target" % old_wen, "Add State %d: target" % new_wen)
	note = note.replace("if user._skills.includes(7394) ", cond_92)
	note = note.replace("if user._skills.includes(7394)", cond_92)
	s.note = note
	if s.get("yepSeq") is Dictionary and s.yepSeq.get("target") is Array:
		var target: Array = s.yepSeq.target
		for i in target.size():
			var entry = target[i]
			if not (entry is Array) or entry.is_empty():
				continue
			var cmd := str(entry[0])
			if cmd == "if user.hasSkill(7409)":
				entry[0] = "if user.hasSkill(10111)"
			elif cmd == "Add State %d" % old_sanjiao:
				entry[0] = "Add State %d" % new_sanjiao
			elif old_wen > 0 and cmd == "if user._skills.includes(7406)":
				entry[0] = "if user._skills.includes(10108)"
			elif old_wen > 0 and cmd == "Add State %d" % old_wen:
				entry[0] = "Add State %d" % new_wen
			elif cmd == "if user._skills.includes(7394)":
				entry[0] = cond_92


## T711：三誓伤害公式与卡面「基础伤害」行改成定锚系数（ANCHOR_T711 关时不动）
static func anchor_formula(id: int) -> String:
	return " (a.mat*%d+a.mmp*(1+user.skillMasteryLevel(item.id))*v[1540]*%d/1000-(0*2))" % [int(ANCHOR_MAT[id]), ANCHOR_DEMON_PERMILLE]


static func anchor_card_line(id: int) -> String:
	return "基础伤害：魔攻*%d+最大魔法值*(1+技能等级)*除魔值*%d/1000；防御按攻防比例结算" % [int(ANCHOR_MAT[id]), ANCHOR_DEMON_PERMILLE]


static func _patch_anchor(s: Dictionary, id: int) -> void:
	if not ANCHOR_T711 or not ANCHOR_MAT.has(id):
		return
	var dmg: Dictionary = s.damage
	dmg.formula = anchor_formula(id)
	if dmg.get("formulaGd") is String:
		dmg.formulaGd = anchor_formula(id).strip_edges().replace("user.skillMasteryLevel(item.id)", "a.skillMasteryLevel(%d)" % id)
	if dmg.get("formulaProgram") is Dictionary:
		for step in dmg.formulaProgram.get("steps", []):
			_walk_anchor_ast(step, id)
	var lines := str(s.get("note", "")).split("\n")
	for i in lines.size():
		if lines[i].begins_with("<pos=APs text=\\c[1]基础伤害："):
			var tail := lines[i].substr(lines[i].find(" size="))
			lines[i] = "<pos=APs text=\\c[1]" + anchor_card_line(id) + tail
	s.note = "\n".join(lines)


## 预编译公式（formulaProgram）同步：魔攻字面系数换 ANCHOR_MAT，「v[1540]*0.1」换成「v[1540]*96/1000」
static func _walk_anchor_ast(node, id: int) -> void:
	if node is Dictionary:
		if str(node.get("op", "")) == "binary" and str(node.get("operator", "")) == "*":
			var l = node.get("left")
			var r = node.get("right")
			if l is Dictionary and r is Dictionary and str(r.get("op", "")) == "literal":
				if str(l.get("op", "")) == "property" and str(l.get("name", "")) == "mat" \
						and is_equal_approx(float(r.get("value", 0.0)), float(ANCHOR_MAT_ORIG[id])):
					r.value = float(ANCHOR_MAT[id])
					return
				if str(l.get("op", "")) == "lookup" and str(l.get("pool", "")) == "v" and is_equal_approx(float(r.get("value", 0.0)), 0.1):
					var pos = node.get("pos", 0)
					node.operator = "/"
					node.left = {"op": "binary", "pos": pos, "operator": "*", "left": l, "right": {"op": "literal", "pos": pos, "value": float(ANCHOR_DEMON_PERMILLE)}}
					node.right = {"op": "literal", "pos": pos, "value": 1000.0}
					return
		for k in node:
			_walk_anchor_ast(node[k], id)
	elif node is Array:
		for x in node:
			_walk_anchor_ast(x, id)


static func _patch_lead_display(s: Dictionary) -> void:
	s.description = LEAD_FLAVOR
	var kept := PackedStringArray()
	for line in str(s.get("note", "")).split("\n"):
		if line.begins_with("<pos=APs "):
			continue
		kept.append(line)
	kept.append("<pos=APs text=\\c[1]效果：%s size=18 color=rgba(255,255,255,1) line=false align=0>" % LEAD_EFFECT_TEXT)
	s.note = "\n".join(kept)
	s.meta = XZhenqi.extract_meta(str(s.note))


static func _replace_share_skill(s: Dictionary, old_id: int, new_id: int) -> void:
	var note := str(s.get("note", ""))
	s.note = note.replace("<ShareSkill:%d>" % old_id, "<ShareSkill:%d>" % new_id)
	if s.get("meta") is Dictionary:
		s.meta["ShareSkill"] = str(new_id)


static func _patch_10107(s: Dictionary) -> void:
	var note := str(s.get("note", ""))
	if note.contains("align=0\n\n<StartPushState2587: 100%>"):
		s.note = note.replace("align=0\n\n<StartPushState2587: 100%>", "align=0>\n\n<StartPushState2587: 100%>")
	elif note.contains("align=0\n<StartPushState2587: 100%>"):
		s.note = note.replace("align=0\n<StartPushState2587: 100%>", "align=0>\n<StartPushState2587: 100%>")
	s.meta = XZhenqi.extract_meta(str(s.note))


static func _patch_4892(s: Dictionary) -> void:
	var note := str(s.get("note", ""))
	note = note.replace("<passivePBST6:500>", "<passivePBST6:1700>")
	var extra := "\n<ShareSkill:4892>\n<passivePBST0:500>\n<passivePBST1:500>\n<passiveAPLUS:10%>\n<AgainUseAll:10%>\n<SkillPass10098: 15%>\n<SkillPass10099: 15%>\n<SkillPass10100: 15%>"
	if not note.contains("<ShareSkill:4892>"):
		note += extra
	s.note = note
	s.meta = XZhenqi.extract_meta(note)


# ---- B1/B2/B4：状态覆写 ----

static func _patch_state(st: Dictionary, id: int) -> void:
	match id:
		STATE_YUTIAN:
			st.name = "御天光环"
			st.autoRemovalTiming = 0
			st.removeAtBattleEnd = true
			st.traits = [
				{"code": 22, "dataId": 7, "value": 0.5},
				{"code": 22, "dataId": 8, "value": 0.5},
				{"code": 22, "dataId": 9, "value": 0.5},
			]
			var lines := PackedStringArray()
			for e in YUTIAN_ELEMENTS:
				lines.append("<passiveHarmRe%02d:18000>" % e)
			st.note = "\n".join(lines)
			st.meta = XZhenqi.extract_meta(str(st.note))
		STATE_BORUO:
			st.name = "般若"
			var traits := []
			for pid in range(8):
				traits.append({"code": 21, "dataId": pid, "value": 1.2})
			st.traits = traits
		STATE_SANJIAO_REN, STATE_SANJIAO_DI, STATE_SANJIAO_TIAN:
			# 原版 2733/2735/2737 把元素伤 +50%、魔攻 ×105%、双防 +20% 错写成状态里的 passiveELUP/passivePBST（XActor 不从状态读）
			st.traits = [
				{"code": 21, "dataId": 4, "value": 1.05},
				{"code": 21, "dataId": 3, "value": 1.2},
				{"code": 21, "dataId": 5, "value": 1.2},
			]
			var note := str(st.get("note", ""))
			var amp := {}
			var add_lines := PackedStringArray()
			for e in range(1, 10):
				amp[str(e)] = 0.5
				add_lines.append("<Element Amplify %d: +50%%>" % e)
			add_lines.append("<Cannot Remove>")
			note = note + "\n" + "\n".join(add_lines)
			st.note = note
			st.meta = XZhenqi.extract_meta(note)
			if not (st.get("yep") is Dictionary):
				st["yep"] = {}
			st.yep["elementAmplify"] = amp
		STATE_RENWEN, STATE_DIWEN:
			var note := str(st.get("note", ""))
			if not note.contains("<Cannot Remove>"):
				note = note + "\n<Cannot Remove>"
				st.note = note
				st.meta = XZhenqi.extract_meta(note)


# ---- B3：专武覆写（R1 P1-1：保留 W73 原版 MMP×0.5，只补漏写的神圣增伤） ----

static func _patch_weapon(w: Dictionary, id: int) -> void:
	var pct := int(WPN_HOLY_AMP.get(id, 0))
	if pct > 0:
		var tag := "<Element Amplify 8: +%d%%>" % pct
		var note := str(w.get("note", ""))
		var anchor := "<SkillPass10100:"
		var pos := note.find(anchor)
		if pos >= 0:
			var nl := note.find("\n", pos)
			var base_part := note.left(nl if nl >= 0 else note.length())
			if not note.left(note.find("</Custom Parameters>") if note.contains("</Custom Parameters>") else note.length()).contains(tag):
				w.note = (base_part + "\n" + tag + note.substr(nl)) if nl >= 0 else (note + "\n" + tag)
		elif not note.contains(tag):
			w.note = note + "\n" + tag
		if w.get("meta") is Dictionary:
			w.meta["Element Amplify 8"] = " +%d%%" % pct
		if not (w.get("yep") is Dictionary):
			w["yep"] = {}
		if not (w.yep.get("elementAmplify") is Dictionary):
			w.yep["elementAmplify"] = {}
		w.yep.elementAmplify["8"] = float(pct) / 100.0


# ---- B2/B4/B5：防具覆写 ----

static func _patch_armor(a: Dictionary, id: int) -> void:
	if id == ARMOR_BORUO:
		# XActor 不解析装备的 <Passive State>，参照全库法宝（A77～A140 等）直接写入 8 维 code=21×1.2，
		# 并移除 <Passive State: 2498> 避免 XPower 战力评分与 State 2498 双算
		var traits: Array = a.get("traits", [])
		for pid in range(8):
			if not traits.any(func(t): return t is Dictionary and int(t.get("code", 0)) == 21 and int(t.get("dataId", -1)) == pid and is_equal_approx(float(t.get("value", 1.0)), 1.2)):
				traits.append({"code": 21, "dataId": pid, "value": 1.2})
		a.traits = traits
		a.note = str(a.get("note", "")).replace("<Passive State: 2498>\n", "").replace("<Passive State: 2498>", "")
		if a.get("meta") is Dictionary:
			a.meta.erase("Passive State")
		return
	if ARMOR_SHARE_MAP.has(id):
		var pair: Array = ARMOR_SHARE_MAP[id]
		var old_s := int(pair[0])
		var new_s := int(pair[1])
		var note := str(a.get("note", ""))
		note = note.replace("<ShareLearnSkill:%d>" % old_s, "<ShareLearnSkill:%d>" % new_s)
		note = note.replace("<ShareSkill:%d>" % old_s, "<ShareSkill:%d>" % new_s)
		a.note = note
		if a.get("meta") is Dictionary:
			if a.meta.has("ShareLearnSkill"):
				a.meta["ShareLearnSkill"] = str(new_s)
			if a.meta.has("ShareSkill"):
				a.meta["ShareSkill"] = str(new_s)
	if id in ARMOR_BAD_SUIT:
		a.note = _strip_bad_suit_note(str(a.get("note", "")))
		if a.get("meta") is Dictionary:
			a.meta.erase("Equip Suit")
		if a.get("equipment") is Dictionary and a.equipment.get("suits") is Array:
			a.equipment.suits = (a.equipment.suits as Array).filter(func(v): return int(v) != BAD_SUIT_ID)


static func _strip_bad_suit_note(note: String) -> String:
	return note.replace("<Equip Suit: 201>\n", "").replace("<Equip Suit: 201>", "")


# ---- B3 方案 A：E584/E601 补 0.5% 专武升级图纸掉落 ----

static func _patch_enemy(e: Dictionary, id: int) -> void:
	var item_id := int(ENEMY_BP_DROPS.get(id, 0))
	if item_id <= 0:
		return
	var line := "Item %d: 0.5%%" % item_id
	var note := str(e.get("note", ""))
	if note.contains("Item %d:" % item_id):
		return
	if note.contains("</Enemy Drops>"):
		e.note = note.replace("</Enemy Drops>", line + "\n</Enemy Drops>")
	else:
		e.note = note + "\n<Enemy Drops>\n" + line + "\n</Enemy Drops>"


# ---- B3/B7/B11/B13：公共事件覆写 ----

static func _patch_common_event(ce: Dictionary, id: int) -> void:
	match id:
		CE_BP_W74:
			_replace_crafting_learn(ce, 456, recipe_w74_id())
		CE_BP_W75:
			_replace_crafting_learn(ce, 457, recipe_w75_id())
		CE_ABYSS_ARMOR:
			if ce.get("list") is Array:
				for cmd in ce.list:
					if cmd is Dictionary and int(cmd.get("code", 0)) == 355 and cmd.get("parameters") is Array and not cmd.parameters.is_empty():
						var s := str(cmd.parameters[0])
						if s.contains("$gameVariables.value(7989)"):
							cmd.parameters[0] = "$.toaster({ message : '获得了麒麟啸风甲！'});"
		CE_SHENNONG:
			_patch_ce_2500(ce)
		CE_DEMON_VALUE:
			_patch_ce_9039(ce)


static func _replace_crafting_learn(ce: Dictionary, old_recipe: int, new_recipe: int) -> void:
	if not (ce.get("list") is Array):
		return
	var from_cmd := "crafting learn %d" % old_recipe
	var to_cmd := "crafting learn %d" % new_recipe
	for cmd in ce.list:
		if cmd is Dictionary and int(cmd.get("code", 0)) == 356 and cmd.get("parameters") is Array and not cmd.parameters.is_empty():
			if str(cmd.parameters[0]).strip_edges() == from_cmd:
				cmd.parameters[0] = to_cmd


static func _cmd(code: int, indent: int, params := []) -> Dictionary:
	return {"code": code, "indent": indent, "parameters": params}


static func _patch_ce_2500(ce: Dictionary) -> void:
	if not (ce.get("list") is Array):
		return
	var orig: Array = ce.list
	# L0..L130（1～8 层判断与升级）保持原样；从 L131（if 学会 10588，indent=8）起替换为无锁死、无少扣、无双叠结构
	var cut := -1
	for i in orig.size():
		var c = orig[i]
		if c is Dictionary and int(c.get("code", 0)) == 111:
			var p = c.get("parameters", [])
			if p is Array and p.size() >= 4 and int(p[0]) == 4 and int(p[1]) == ACTOR and int(p[2]) == 3 and int(p[3]) == SKILL_SHENNONG_9:
				cut = i
				break
	if cut < 0:
		return
	var out: Array = orig.slice(0, cut)
	# indent 8: if 142 学会 10588（9层）
	out.append(_cmd(111, 8, [4, 142, 3, SKILL_SHENNONG_9]))
	# indent 9: if v[752] >= 100（≥3000 积分）
	out.append(_cmd(111, 9, [1, 752, 0, 100, 1]))
	out.append(_cmd(122, 10, [206, 206, 2, 0, 3000]))
	out.append(_cmd(111, 10, [1, 206, 0, 0, 4]))
	out.append(_cmd(122, 11, [206, 206, 0, 0, 0]))
	out.append(_cmd(0, 11, []))
	out.append(_cmd(412, 10, []))
	out.append(_cmd(318, 10, [0, 142, 0, SKILL_SHENNONG_10]))
	out.append(_cmd(318, 10, [0, 142, 0, SKILL_WANXIANG]))
	out.append(_cmd(318, 10, [0, 142, 1, SKILL_SHENNONG_9]))
	out.append(_cmd(355, 10, ["$.toaster({ message : '学习成功！'});"]))
	# 扣完 3000 积分后重算心法碎片 v[752] = floor(v[206]/30)，避免 15000..17999 少收 3000
	out.append(_cmd(122, 10, [752, 752, 0, 1, 206]))
	out.append(_cmd(122, 10, [752, 752, 4, 0, 30]))
	# 若剩余碎片仍 >= 500（总计 >= 18000 积分），顺接连升大圆满 10591 并遗忘 10589（不双叠）
	out.append(_cmd(111, 10, [1, 752, 0, 500, 1]))
	out.append(_cmd(122, 11, [206, 206, 2, 0, 15000]))
	out.append(_cmd(111, 11, [1, 206, 0, 0, 4]))
	out.append(_cmd(122, 12, [206, 206, 0, 0, 0]))
	out.append(_cmd(0, 12, []))
	out.append(_cmd(412, 11, []))
	out.append(_cmd(318, 11, [0, 142, 0, SKILL_SHENNONG_11]))
	out.append(_cmd(318, 11, [0, 142, 1, SKILL_SHENNONG_10]))
	out.append(_cmd(355, 11, ["$.toaster({ message : '学习成功！'});"]))
	out.append(_cmd(0, 11, []))
	out.append(_cmd(412, 10, []))
	out.append(_cmd(0, 10, []))
	out.append(_cmd(411, 9, []))
	out.append(_cmd(355, 10, ["$.toaster({ message : '学习失败！'});"]))
	out.append(_cmd(0, 10, []))
	out.append(_cmd(412, 9, []))
	out.append(_cmd(0, 9, []))
	# else（未学 10588）：支持停在 10 层 10589 的玩家与老档独立升 11 层 10591
	out.append(_cmd(411, 8, []))
	out.append(_cmd(111, 9, [4, 142, 3, SKILL_SHENNONG_10]))
	out.append(_cmd(111, 10, [1, 752, 0, 500, 1]))
	out.append(_cmd(122, 11, [206, 206, 2, 0, 15000]))
	out.append(_cmd(111, 11, [1, 206, 0, 0, 4]))
	out.append(_cmd(122, 12, [206, 206, 0, 0, 0]))
	out.append(_cmd(0, 12, []))
	out.append(_cmd(412, 11, []))
	out.append(_cmd(318, 11, [0, 142, 0, SKILL_SHENNONG_11]))
	out.append(_cmd(318, 11, [0, 142, 0, SKILL_WANXIANG]))
	out.append(_cmd(318, 11, [0, 142, 1, SKILL_SHENNONG_10]))
	out.append(_cmd(355, 11, ["$.toaster({ message : '学习成功！'});"]))
	out.append(_cmd(0, 11, []))
	out.append(_cmd(411, 10, []))
	out.append(_cmd(355, 11, ["$.toaster({ message : '学习失败！'});"]))
	out.append(_cmd(0, 11, []))
	out.append(_cmd(412, 10, []))
	out.append(_cmd(0, 10, []))
	out.append(_cmd(411, 9, []))
	out.append(_cmd(355, 10, ["$.toaster({ message : '学习失败！'});"]))
	out.append(_cmd(0, 10, []))
	out.append(_cmd(412, 9, []))
	out.append(_cmd(0, 9, []))
	out.append(_cmd(412, 8, []))
	# 闭合外层 indent 7..0（与原版 L165..L179 对齐）
	for ind in [7, 6, 5, 4, 3, 2, 1, 0]:
		out.append(_cmd(0, ind + 1, []))
		out.append(_cmd(412, ind, []))
	out.append(_cmd(0, 0, []))
	ce.list = out


static func _patch_ce_9039(ce: Dictionary) -> void:
	# B11：142 必须在队、上限严格 < 120 / 240 / 290（op=4）、三段互斥一次只涨 +1 与当前档一套属性
	var out: Array = []
	out.append(_cmd(111, 0, [4, 142, 0]))  # 142 在队
	# 档 1：v[1540] < 120 且学会 10110
	out.append(_cmd(111, 1, [1, 1540, 0, 120, 4]))
	out.append(_cmd(111, 2, [4, 142, 3, 10110]))
	_append_demon_gain(out, 3, [100, 100, 10, 100, 10, 100, 10, 10])
	out.append(_cmd(0, 3, []))
	out.append(_cmd(412, 2, []))
	out.append(_cmd(0, 2, []))
	# else: 档 2：v[1540] < 240 且学会 10590
	out.append(_cmd(411, 1, []))
	out.append(_cmd(111, 2, [1, 1540, 0, 240, 4]))
	out.append(_cmd(111, 3, [4, 142, 3, SKILL_WANXIANG]))
	_append_demon_gain(out, 4, [200, 100, 20, 200, 20, 200, 20, 20])
	out.append(_cmd(0, 4, []))
	out.append(_cmd(412, 3, []))
	out.append(_cmd(0, 3, []))
	# else: 档 3：v[1540] < 290 且拥有 10592（含 Armor 135 特性 43）
	out.append(_cmd(411, 2, []))
	out.append(_cmd(111, 3, [1, 1540, 0, 290, 4]))
	out.append(_cmd(111, 4, [4, 142, 3, SKILL_SHENGJIAN]))
	_append_demon_gain(out, 5, [100, 500, 20, 200, 200, 200, 20, 20])
	out.append(_cmd(0, 5, []))
	out.append(_cmd(412, 4, []))
	out.append(_cmd(0, 4, []))
	out.append(_cmd(412, 3, []))
	out.append(_cmd(0, 3, []))
	out.append(_cmd(412, 2, []))
	out.append(_cmd(0, 2, []))
	out.append(_cmd(412, 1, []))
	out.append(_cmd(0, 1, []))
	out.append(_cmd(412, 0, []))
	out.append(_cmd(0, 0, []))
	ce.list = out


static func _append_demon_gain(out: Array, indent: int, deltas: Array) -> void:
	out.append(_cmd(122, indent, [1540, 1540, 1, 0, 1]))
	for pid in range(8):
		out.append(_cmd(317, indent, [0, 142, pid, 0, 0, int(deltas[pid])]))
	out.append(_cmd(355, indent, ["$.toaster({ message : '天海麒麟当前除魔值为 '+$gameVariables.value(1540)});"]))


# ---- B1 天剑对携带人问目标 +50% 伤 / B9 领袖技能 / B10 踏水无痕 35% 再动 ----

static func damage_ops(item: Dictionary, a: XBattler, b: XBattler) -> Array:
	if not xiyou_save_on():
		return []
	if not (a is XActor) or int((a as XActor).actor_id) != ACTOR or int(item.get("id", 0)) != SKILL_TIAN:
		return []
	if not (a as XActor).skill_ids.has(SKILL_SANSHI) or b == null:
		return []
	# 地问 2736 本身已带 code=11 dataId=8 value=1.5（神圣易伤 ×1.5）；仅带人问 2734 不带地问时补 ×1.5，避免叠加成 ×2.25
	if b.is_state_affected(STATE_RENWEN) and not b.is_state_affected(STATE_DIWEN):
		return [{"op": "mul", "field": "finalMultiplier", "value": 1.5}]
	return []


static func lead_skill_of(actor_id: int) -> int:
	return SKILL_LEAD_DARK_JUSTICE if actor_id == ACTOR and xiyou_save_on() else 0


## R2 P2-6：西游档 142 自身已有展示技 10101 且居首位领到效果技 19601 时，技能页只保留一条「领袖技能；黑暗正义」
static func hide_in_skill_list(a: XActor, s: Dictionary) -> bool:
	if not xiyou_save_on() or a == null:
		return false
	return int(s.get("id", 0)) == SKILL_LEAD_DARK_JUSTICE and a.skill_ids.has(SKILL_LEAD_DISPLAY)


static func action_plus_set(a: XActor, out: Array) -> void:
	if not xiyou_save_on() or a == null or int(a.actor_id) != ACTOR:
		return
	if a.skill_ids.has(SKILL_TASHUI):
		out.append(0.35)


# ---- A2 新开档与读档补发 + B7 老档自愈 + 既有装备实例双向同步 ----

static func on_new_game(s: XState) -> void:
	if s == null or not GAP_BACKFILL or XTianqi.active(s):
		return
	s.flags[BACKFILL_FLAG] = BACKFILL_REVISION


static func backfill(s: XState) -> int:
	if s == null or not GAP_BACKFILL or XTianqi.active(s):
		return 0
	var n := 0
	if s.actors.has(QINLI_ACTOR):
		var q: XActor = s.actors[QINLI_ACTOR]
		if q.skill_ids.has(CAT_FLURRY):
			q.forget_skill(CAT_FLURRY)
			q.learn_skill(QINLI_FLURRY)
			n += 1
	for aid in GIFT_ACTORS:
		if not _is_recruited(s, int(aid)):
			continue
		var a := s.actor(int(aid))
		for sid in GIFT_SKILLS:
			if not a.skill_ids.has(int(sid)):
				a.learn_skill(int(sid))
				n += 1
	if int(s.flags.get(BACKFILL_FLAG, 0)) < BACKFILL_REVISION:
		var touched_gear := false
		for g in BACKFILL_GEAR:
			if _is_recruited(s, int(g[0])):
				touched_gear = true
				n += _give_if_missing(s, str(g[1]), int(g[2]))
		if s.self_switch(4, 11, "A"):
			touched_gear = true
			for aid in ELI_ARMORS:
				n += _give_if_missing(s, "armor", int(aid))
		if touched_gear:
			s.flags[BACKFILL_FLAG] = BACKFILL_REVISION
	return n


static func _is_recruited(s: XState, actor_id: int) -> bool:
	return s.party.has(actor_id) or s.saved_actors.has(actor_id)


static func owns_base_gear(s: XState, kind: String, base_id: int) -> bool:
	return _owns_base_gear(s, kind, base_id)


static func _owns_base_gear(s: XState, kind: String, base_id: int) -> bool:
	for e in s.gear:
		if e is Dictionary and str(e.get("kind", "")) == kind and int(e.get("base", e.get("id", 0))) == base_id:
			return true
	var ids: Array = s.party.duplicate()
	for id in s.saved_actors:
		if not ids.has(id):
			ids.append(id)
	for aid in s.actors:
		if not ids.has(int(aid)):
			ids.append(int(aid))
	for aid in ids:
		if not s.actors.has(int(aid)):
			continue
		for e in (s.actors[int(aid)] as XActor).raw_equip_list():
			if e is Dictionary and str(e.get("kind", "")) == kind and int(e.get("base", e.get("id", 0))) == base_id:
				return true
	# 普通仓库（PH_Warehouse）
	for w in s.warehouses.values():
		if not (w is Dictionary):
			continue
		var items = w.get("items", {})
		if items is Dictionary:
			for list in items.values():
				if not (list is Array):
					continue
				for e in list:
					if e is Dictionary and str(e.get("kind", "")) == kind and int(e.get("base", e.get("id", 0))) == base_id:
						return true
	# 星级仓库（Star_Warehouse）
	for e in XStarWarehouse.gear():
		if e is Dictionary and str(e.get("kind", "")) == kind and int(e.get("base", e.get("id", 0))) == base_id:
			return true
	return false


static func _give_if_missing(s: XState, kind: String, base_id: int) -> int:
	if _owns_base_gear(s, kind, base_id):
		return 0
	var table_name := "Weapons" if kind == "weapon" else "Armors"
	if XDB.rec(table_name, base_id).is_empty():
		return 0
	s.gain_gear(kind, base_id, 1)
	return 1


static func is_tracked_gear(item: Dictionary) -> bool:
	var kind := str(item.get("kind", ""))
	var base := int(item.get("base", item.get("id", 0)))
	if kind == "weapon":
		return WPN_HOLY_AMP.has(base)
	if kind == "armor":
		return base in TRACKED_ARMORS
	return false


static func after_load(s: XState) -> int:
	if s == null:
		return 0
	var changed := 0
	var is_xiyou := not XTianqi.active(s)
	if is_xiyou and GAP_BACKFILL:
		changed += backfill(s)
	if is_xiyou and ENABLED:
		changed += _heal_old_save(s)
	var want_fix := ENABLED and is_xiyou
	if not want_fix:
		for a in s.actors.values():
			if (a as XActor).skill_ids.has(SKILL_LEAD_DARK_JUSTICE):
				(a as XActor).forget_skill(SKILL_LEAD_DARK_JUSTICE)
				changed += 1
	var all := s.gear.duplicate()
	for a in s.actors.values():
		all.append_array((a as XActor).raw_equip_list())
	for w in s.warehouses.values():
		for list in w.get("items", {}).values():
			for v in list:
				if v is Dictionary:
					all.append(v)
	var seen := []
	for item in all:
		if not (item is Dictionary) or seen.any(func(x): return is_same(x, item)):
			continue
		seen.append(item)
		if sync_gear_item(item, want_fix):
			changed += 1
	if changed > 0:
		for a in s.actors.values():
			(a as XActor).refresh_passive()
	return changed


static func _heal_old_save(s: XState) -> int:
	var n := 0
	if s.actors.has(ACTOR):
		var a: XActor = s.actors[ACTOR]
		# B7 老档自愈：双持 10589+10591 时遗忘 10589（解除 +650% 双叠）；缺 10590 时补齐
		if a.skill_ids.has(SKILL_SHENNONG_10) and a.skill_ids.has(SKILL_SHENNONG_11):
			a.forget_skill(SKILL_SHENNONG_10)
			n += 1
		if (a.skill_ids.has(SKILL_SHENNONG_10) or a.skill_ids.has(SKILL_SHENNONG_11)) and not a.skill_ids.has(SKILL_WANXIANG):
			a.learn_skill(SKILL_WANXIANG)
			n += 1
	# 清理旧档因空号共享残留在角色身上的无效空技
	for a in s.actors.values():
		for dead in DEAD_SHARE_SKILLS:
			if (a as XActor).skill_ids.has(int(dead)):
				(a as XActor).forget_skill(int(dead))
				n += 1
	return n


static func sync_gear_for_state(s: XState, item: Dictionary) -> bool:
	var want_fix := ENABLED and s != null and not XTianqi.active(s)
	return sync_gear_item(item, want_fix)


static func sync_gear_item(item: Dictionary, want_fix: bool) -> bool:
	if not is_tracked_gear(item):
		return false
	var kind := str(item.get("kind", ""))
	var base := int(item.get("base", item.get("id", 0)))
	if kind == "weapon":
		return _sync_weapon_item(item, base, want_fix)
	return _sync_armor_item(item, base, want_fix)


static func _sync_weapon_item(item: Dictionary, base: int, want_fix: bool) -> bool:
	var changed := false
	var pct := int(WPN_HOLY_AMP.get(base, 0))
	if pct > 0:
		var tag := "<Element Amplify 8: +%d%%>" % pct
		var note := str(item.get("note", ""))
		# 仅在专武基础备注段（</Custom Parameters> 之前）检查与增删，避免干扰后追加的宝珠／词缀／符文之语
		var end_tag := "</Custom Parameters>"
		var end_pos := note.rfind(end_tag)
		var base_end := end_pos + end_tag.length() if end_pos >= 0 else note.length()
		var old_base := note.left(base_end)
		var extra_note := note.substr(base_end)
		var has_tag := old_base.contains(tag)
		var delta := float(pct) / 100.0
		if want_fix and not has_tag:
			var anchor := "<SkillPass10100:"
			var pos := old_base.find(anchor)
			var new_base := old_base
			if pos >= 0:
				var nl := old_base.find("\n", pos)
				new_base = (old_base.left(nl) + "\n" + tag + old_base.substr(nl)) if nl >= 0 else (old_base + "\n" + tag)
			else:
				new_base = old_base + "\n" + tag
			item.note = new_base + extra_note
			if item.get("meta") is Dictionary and not XZhenqi.extract_meta(extra_note).has("Element Amplify 8"):
				item.meta["Element Amplify 8"] = " +%d%%" % pct
			if not (item.get("yep") is Dictionary):
				item["yep"] = {}
			if not (item.yep.get("elementAmplify") is Dictionary):
				item.yep["elementAmplify"] = {}
			item.yep.elementAmplify["8"] = snappedf(float(item.yep.elementAmplify.get("8", 0.0)) + delta, 0.0001)
			changed = true
		elif not want_fix and has_tag:
			var new_base := old_base.replace("\n" + tag, "").replace(tag, "")
			item.note = new_base + extra_note
			if item.get("meta") is Dictionary and str(item.meta.get("Element Amplify 8", "")) == " +%d%%" % pct and not XZhenqi.extract_meta(extra_note).has("Element Amplify 8"):
				item.meta.erase("Element Amplify 8")
			if item.get("yep") is Dictionary and item.yep.get("elementAmplify") is Dictionary and item.yep.elementAmplify.has("8"):
				var nv := snappedf(float(item.yep.elementAmplify["8"]) - delta, 0.0001)
				if is_zero_approx(nv):
					item.yep.elementAmplify.erase("8")
				else:
					item.yep.elementAmplify["8"] = nv
			changed = true
	return changed


static func _sync_armor_item(item: Dictionary, base: int, want_fix: bool) -> bool:
	var changed := false
	if base == ARMOR_BORUO:
		var traits: Array = item.get("traits", [])
		var has_12 := traits.any(func(t): return t is Dictionary and int(t.get("code", 0)) == 21 and int(t.get("dataId", -1)) == 0 and is_equal_approx(float(t.get("value", 1.0)), 1.2))
		if want_fix:
			if not has_12:
				var cp := traits.duplicate(true)
				for pid in range(8):
					cp.append({"code": 21, "dataId": pid, "value": 1.2})
				item.traits = cp
				changed = true
			var note := str(item.get("note", ""))
			if note.contains("<Passive State: 2498>"):
				item.note = note.replace("<Passive State: 2498>\n", "").replace("<Passive State: 2498>", "")
				changed = true
			if item.get("meta") is Dictionary and item.meta.has("Passive State"):
				item.meta.erase("Passive State")
				changed = true
		else:
			if has_12:
				item.traits = traits.filter(func(t): return not (t is Dictionary and int(t.get("code", 0)) == 21 and int(t.get("dataId", -1)) >= 0 and int(t.get("dataId", -1)) <= 7 and is_equal_approx(float(t.get("value", 1.0)), 1.2)))
				changed = true
			var note := str(item.get("note", ""))
			if not note.contains("<Passive State: 2498>"):
				item.note = note + "\n<Passive State: 2498>"
				changed = true
			if item.get("meta") is Dictionary and not item.meta.has("Passive State"):
				item.meta["Passive State"] = " 2498"
				changed = true
		return changed
	if ARMOR_SHARE_MAP.has(base):
		var pair: Array = ARMOR_SHARE_MAP[base]
		var from_s := int(pair[0]) if want_fix else int(pair[1])
		var to_s := int(pair[1]) if want_fix else int(pair[0])
		var note := str(item.get("note", ""))
		var old_note := note
		note = note.replace("<ShareLearnSkill:%d>" % from_s, "<ShareLearnSkill:%d>" % to_s)
		note = note.replace("<ShareSkill:%d>" % from_s, "<ShareSkill:%d>" % to_s)
		if note != old_note:
			item.note = note
			if item.get("meta") is Dictionary:
				if str(item.meta.get("ShareLearnSkill", "")) == str(from_s):
					item.meta["ShareLearnSkill"] = str(to_s)
				if str(item.meta.get("ShareSkill", "")) == str(from_s):
					item.meta["ShareSkill"] = str(to_s)
			changed = true
	if base in ARMOR_BAD_SUIT:
		var note := str(item.get("note", ""))
		var has_suit_tag := note.contains("<Equip Suit: 201>")
		if want_fix:
			if has_suit_tag:
				item.note = _strip_bad_suit_note(note)
				changed = true
			if item.get("meta") is Dictionary and item.meta.has("Equip Suit") and str(item.meta["Equip Suit"]).strip_edges() == "201":
				item.meta.erase("Equip Suit")
				changed = true
			if item.get("equipment") is Dictionary and item.equipment.get("suits") is Array:
				var suits: Array = item.equipment.suits
				if suits.any(func(v): return int(v) == BAD_SUIT_ID):
					item.equipment.suits = suits.filter(func(v): return int(v) != BAD_SUIT_ID)
					changed = true
		else:
			if not has_suit_tag:
				item.note = note + "\n<Equip Suit: 201>"
				changed = true
			if item.get("meta") is Dictionary and not item.meta.has("Equip Suit"):
				item.meta["Equip Suit"] = " 201"
				changed = true
			if item.get("equipment") is Dictionary and item.equipment.get("suits") is Array:
				var suits: Array = item.equipment.suits
				if not suits.any(func(v): return int(v) == BAD_SUIT_ID):
					suits.append(BAD_SUIT_ID)
					changed = true
	return changed
