class_name XTianqiAffixRoll
extends RefCounted
## 【cc·天启篇·未经审查】天启篇普通装备获得时掷天启篇词条（天启篇词条重构设计稿 v0.3 第 3.2～3.6、7、11 节；表 tianqi_data/affix_table.json）。
## XGear.roll_item 末尾调 apply：天启篇存档里新生成的武器、防具（掉落、商店、事件、深渊商人都经 XGear.create／roll_item）。
## - 原版随机词缀行在天启篇里不掷（设计稿 11 节：affix_rate 不再调用），必出的行（几率合计 ≥100）照原版合进装备，属于装备固有效果。
##   跳过的行不取预掷随机数，所以天启篇存档的装备随机流和原版对不上，原版档不受影响。
## - 槽数按品质（普通 1 到神话 7，每档 +1，D339；每件的特效／传说上限也按品质），阶按装备等级需求（<req_level>：1～29 一阶…70 以上四阶）。
## - 栏位组：武器、副手→兵器；头、甲、护手、腰带、裤、鞋→防具；项链、戒指→饰品。坐骑、神器栏不掷。
## - 通用法宝（没有角色限定、不是独特物件；cc/tianqi-artifact-aura）：50% 带一条光环（记 growth: true），阶按法宝等级／满级
##   （不到 1/3 二阶、不到 2/3 三阶、再往上四阶），XMagicWeapon.level_up 升级时 refresh_growth 重定阶、重写说明。专属法宝不掷。
## - 项链先掷一次「是否光环」（二阶起 15%，占一个普通槽）。其余每槽按难度的层几率掷层，层不够格或到每件上限就往低层退（XTianqiAffixTable.layer_tries）；
##   在「这一层 ∩ 本组标签 ∩ 这件还没有 ∩ 这一阶能出」里按权重抽（稀有词条权重低）；成色先掷极 3%，再按品质掷上品，其余普通。
## - 记在装备实例的 tianqi_affixes = [{key, tier, grade, extra}]（XTianqiAffixBattle 认这个键算效果），说明末尾加上每条一行（XTianqiAffixText）。
## 已经带天启篇词条或七印标记、净印／遗物的装备不掷。只认天启篇存档（XTianqiAffixBattle.on）。
##
## 开关（O-347）：false＝天启篇存档的装备照原版掷词缀，不掷天启篇词条

## 开关：false＝回到原版词缀
static var ENABLED := true
## 开关（O-409）：true＝必出行里整行都是神话／混沌神话的也跳过；false＝必出行一律照合
static var SKIP_HIGH_ROWS := true
## 开关（O-450）：true＝天启篇存档新装备掷天启篇词条的随机由存档派生（存档种子 orb_seed＋本档计数 flags.tianqi.affix_roll_n，
## 每掷一件 +1、随存档），先存档、打出掉落、读档再打同一场，词条一样；false＝照旧走运行时装备流（XGear.roll，读档会换）。
## 只管天启篇存档、只管 apply 不传 rng 时；测试磁带（XGear.roll_seq／force_roll）、深渊商人的本轮种子（XGear.roll_fn）照旧优先。
static var SEED_FROM_SAVE := true
## 正在生成的装备的来源键（XState.gain_gear 生成前设、生成后清；见 XTianqiRandom.on_register）：有来源键时词条流按「来源键＋本档该来源第几件」
## 派生（计数 flags.tianqi.affix_src_n），先拿别的来源的装备不影响它；没有时照 affix_roll_n 全档计数
static var source_hint := ""
## T827（D460）：云裳天衣（7920～7934）接入随机词条——沿用品质表（神话 7 槽、特≤3、传≤2），开工按 max(req_level, 云裳等级) 定阶并锁定，
## 按 _yunUid 确定性派生防 SL；天启老档所有旧天衣按 _yunUid 统一重出一次并记 tq_robe_affix_v；星级仓库按模式隔离。false＝回退旧行为
static var YUNSHANG_ROBE_V1 := true
const ROBE_AFFIX_VER := 1
const ROBE_VER_KEY := "tq_robe_affix_v"
const ROBE_STAR_TQ_KEY := "tq_robe_star_tq"
const ROBE_STAR_DOMAIN := "yunshang_star_robe"
const ROBE_STAR_SEED := "tianqi_star_robe_v1"
const ROBE_STAR_DIFFICULTY := "jianxian"
## 西游档存含天启残留的天衣进星级仓库时一并剥离的天启键（普通西游天衣不含这些键，零改动）
const ROBE_STRIP_KEYS := ["tianqi_affixes", "tianqi_desc_base", "tianqi_prefix", "tq_robe_affix_v", "tq_robe_star_tq", "tq_seed_id", "tq_rng_n", "tq_reforges", "tq_affix_v", "tq_affix_bak"]
## T826（D463）：深渊商人抽装期间置 true，屏蔽再动／再释放词条（用完立刻还原）
static var forbid_action_rare := false
## T826 R1：独立旧档再动／再释放词条迁移开关（与 XTianqiLedger.UNCAP_ACTIONS 任一关闭时均不迁移，且自动按备份回退已迁移装备）
static var MIGRATE_ACTION_AFFIXES := true
## T826（D463）：旧存档再动／再释放词条一次性迁移版本号与可恢复原条备份键
const ACTION_AFFIX_VER := 1
const ACTION_AFFIX_VER_KEY := "tq_affix_v"
const ACTION_AFFIX_BAK_KEY := "tq_affix_bak"


static func action_affix_migration_on() -> bool:
	return ENABLED and MIGRATE_ACTION_AFFIXES and XTianqiLedger.UNCAP_ACTIONS

const T := preload("res://modes/xiyou/core/tianqi_affix_table.gd")
const QUALITY_KEYS := ["putong", "youxiu", "jingliang", "shishi", "chuanshuo", "buxiu", "shenhua"]
## 装备类型号 → 栏位键（表里 slots 的键）；没有的不掷
const SLOT_OF_ETYPE := {1: "weapon", 2: "offhand", 3: "head", 4: "body", 6: "hands", 8: "waist", 5: "legs", 7: "feet", 9: "necklace", 10: "ring"}


static func on(s: XState = null) -> bool:
	if s == null:
		s = XState.current
	return ENABLED and s != null and XTianqiAffixBattle.on(s)


## 原版的这一行词缀在天启篇里跳过：几率合计不到 100 的随机行；SKIP_HIGH_ROWS 开着时，必出行里整行都是神话／混沌神话的
## （XAffixRate.line_tier，落芸之力等）也跳过（Kyo 11-13「不留」：混沌神话词条已定删除，留着等于后门）。table 是 Weapons／Armors
static func skips_row(row: Dictionary, s: XState, table := "") -> bool:
	if not on(s):
		return false
	var total := 0
	for c in row.get("choices", []):
		total += int(c.get("chance", 0))
	if total < 100:
		return true
	return SKIP_HIGH_ROWS and table != "" and XAffixRate.line_tier(row.get("choices", []), table) > 0


static func slot_key(item: Dictionary) -> String:
	var et := 1 if str(item.get("kind", "")) == "weapon" else int(item.get("etypeId", 0))
	return str(SLOT_OF_ETYPE.get(et, ""))


static func quality_key(item: Dictionary) -> String:
	return str(QUALITY_KEYS[clampi(XQuality.grade(item), 0, QUALITY_KEYS.size() - 1)])


static func tier_of(item: Dictionary) -> int:
	if YUNSHANG_ROBE_V1 and XYunshang.is_robe(item):
		var list = item.get("tianqi_affixes", null)
		if list is Array and not (list as Array).is_empty() and list[0] is Dictionary:
			var t := int(list[0].get("tier", 0))
			if t >= 1 and t <= T.MAX_TIER:
				return t
	return T.tier_of_level(maxi(1, int(str(item.get("meta", {}).get("req_level", "1")))))


## T827（D460）：天衣开工／重出时的定阶——按 max(天衣需求等级, 云裳当前等级) 走 tier_of_level，裁成锁定不随升级涨
static func robe_tier_of(item: Dictionary, s: XState = null) -> int:
	var req := maxi(1, int(str(item.get("meta", {}).get("req_level", "1"))))
	if s == null:
		s = XState.current
	var lv := req
	if s != null and s.actors.has(XYunshang.ACTOR):
		lv = maxi(req, int(s.actors[XYunshang.ACTOR].level))
	return T.tier_of_level(lv)


## T827（D460）：给单件天衣按确定性种子流（_yunUid 优先，退回 tq_seed_id）掷随机词条并记版本号
static func roll_yunshang_robe(item: Dictionary, s: XState, rng := Callable(), domain := "yunshang_robe_roll") -> bool:
	if item.is_empty() or not YUNSHANG_ROBE_V1 or not on(s) or not XYunshang.is_robe(item):
		return false
	var slot := slot_key(item)
	if slot == "":
		return false
	if not rng.is_valid():
		if not XGear.roll_seq.is_empty() or XGear.force_roll >= 0 or s == null or not s.flags.get("tianqi") is Dictionary:
			rng = func(): return XGear.roll(s)
		else:
			var uid := str(item.get("_yunUid", ""))
			if uid == "":
				uid = XTianqiRandom.seed_id(s, item)
			var key := "%s|%s" % [domain, uid]
			var st := XTianqiRandom.save_stream(s, key)
			rng = func(): return st.next_float(key)
	var list := roll(item, slot, _difficulty(s), rng, robe_tier_of(item, s))
	if list.is_empty():
		return false
	set_affixes(item, list)
	item[ROBE_VER_KEY] = ROBE_AFFIX_VER
	return true


## T827（D460）：天启档老天衣统一重出一次（背包、全员身上、全方桌仓库）；按 _yunUid 确定性派生、幂等，不动锁定与重铸之外的字段
static func backfill_yunshang_robes(s: XState) -> Dictionary:
	var stat := {"total": 0, "migrated": 0, "skipped": 0, "uids": []}
	if s == null or not YUNSHANG_ROBE_V1 or not on(s):
		return stat
	var worn_actors := []
	var seen := []
	for e in XTianqiRandom.all_gear(s):
		if not XYunshang.is_robe(e) or seen.any(func(x): return is_same(x, e)):
			continue
		seen.append(e)
		stat.total += 1
		if int(e.get(ROBE_VER_KEY, 0)) >= ROBE_AFFIX_VER:
			stat.skipped += 1
			continue
		e.erase("tq_reforges")  # 统一重出新词条后重置重铸涨价次数，锁定、镶嵌、宝珠、_yunUid、instanceId、alien 等均不动
		if roll_yunshang_robe(e, s):
			stat.migrated += 1
			stat.uids.append(str(e.get("_yunUid", e.get("instanceId", ""))))
			for a in s.actors.values():
				if a.raw_equip_list().any(func(eq): return is_same(eq, e)) and not worn_actors.has(a):
					worn_actors.append(a)
	for a in worn_actors:
		a.refresh_passive()
	return stat


## T827 R1（P2-2）：星级仓库旧天衣的跨存档稳定标识（优先 _yunUid，缺时按装备固有标量哈希，绝不依赖取件档的 orb_seed／instanceId／tq_seed_id／现排孔位）
static func _star_robe_key(item: Dictionary) -> String:
	var uid := str(item.get("_yunUid", ""))
	if uid != "":
		return "uid|" + uid
	var iparams := []
	for p in (item.get("params", []) if item.get("params") is Array else []):
		iparams.append(int(p))
	var req := int(str(item.get("meta", {}).get("req_level", "1"))) if item.get("meta") is Dictionary else 1
	var stable := [
		int(item.get("base", 0)),
		str(item.get("baseName", item.get("name", ""))),
		iparams,
		req,
		int(item.get("_yunRobeKey", -1)),
	]
	return "anon|" + JSON.stringify(stable).sha256_text().substr(0, 16)


## T827 R1（P2-2）：星级仓库旧天衣按装备自身确定性重出——种子、阶位、难度均只看装备自身，换任意存档取出词条完全一致，挑档无利可图
static func roll_star_yunshang_robe(item: Dictionary, s: XState = null, rng := Callable()) -> bool:
	if item.is_empty() or not YUNSHANG_ROBE_V1 or not on(s) or not XYunshang.is_robe(item):
		return false
	var slot := slot_key(item)
	if slot == "":
		return false
	var tier := tier_of(item)  # 只看装备自身（旧词条阶或 meta.req_level），不看取件档云裳等级
	if not rng.is_valid():
		if not XGear.roll_seq.is_empty() or XGear.force_roll >= 0:
			rng = func(): return XGear.roll(s)
		else:
			var key := "%s|%s" % [ROBE_STAR_DOMAIN, _star_robe_key(item)]
			var st := XRandomStream.create(XRandomStream.derive(ROBE_STAR_SEED, key), "tianqi_star_robe")
			rng = func(): return st.next_float(key)
	var list := roll(item, slot, ROBE_STAR_DIFFICULTY, rng, tier)
	if list.is_empty():
		return false
	set_affixes(item, list)
	item[ROBE_VER_KEY] = ROBE_AFFIX_VER
	return true


## T827（D460）& R1（P2-3）：这件天衣是否属于天启篇（星级仓库跨模式隔离用）
## - 有显式 ROBE_STAR_TQ_KEY 时直接认它；
## - 没有归属标记的老件：带 tianqi_affixes／tq_robe_affix_v／tq_seed_id／tq_rng_n／tq_reforges 算天启件（天启旧版无词条天衣登记时必带 tq_seed_id），其余算西游件，确定唯一归属
static func is_tianqi_robe(rec) -> bool:
	if not (rec is Dictionary) or not XYunshang.is_robe(rec):
		return false
	if rec.has(ROBE_STAR_TQ_KEY):
		return bool(rec.get(ROBE_STAR_TQ_KEY, false))
	return rec.has("tianqi_affixes") or int(rec.get(ROBE_VER_KEY, 0)) > 0 \
		or XTianqiRandom.has_seed_id(rec) or rec.has("tq_rng_n") or rec.has("tq_reforges")


## T827（D460）：星级仓库是否屏蔽这件天衣（西游档不列不取天启天衣，天启档不列不取西游天衣；非天衣／关开关恒 false）
static func star_robe_blocked(s: XState, rec) -> bool:
	if not YUNSHANG_ROBE_V1 or not (rec is Dictionary) or not XYunshang.is_robe(rec):
		return false
	var is_tq_save := s != null and XTianqi.active(s)
	return is_tq_save != is_tianqi_robe(rec)


## 剥离残留天启词条行（兜底：连 tianqi_desc_base 也没有时按条目原文剔除行）
static func _strip_affix_lines(desc: String, list: Array) -> String:
	if desc == "" or list.is_empty():
		return desc
	var bad := {}
	for a in list:
		if a is Dictionary:
			var ln := XTianqiAffixText.entry_line(a, int(a.get("tier", 1)))
			if ln != "":
				bad[ln] = true
	if bad.is_empty():
		return desc
	var kept := PackedStringArray()
	for part in desc.split("\n"):
		if not bad.has(part):
			kept.append(part)
	return "\n".join(kept)


## T827（D460）& R1（P2-3）：存天衣进星级仓库前记清归属；返回回滚状态字典（写盘失败由 rollback_star_deposit 完整还原）
## - 天启档：打 tq_robe_star_tq = true；
## - 西游档：普通西游天衣零改动（返回 {}）；若带历史互穿残留的天启词条／天启键，顺手剥离干净并还原原说明，西游档可正常取回且不带天启词条
static func on_star_deposit(s: XState, rec: Dictionary) -> Dictionary:
	if not YUNSHANG_ROBE_V1 or s == null or not XYunshang.is_robe(rec):
		return {}
	if XTianqi.active(s):
		if rec.has(ROBE_STAR_TQ_KEY) and bool(rec.get(ROBE_STAR_TQ_KEY, false)):
			return {}
		var st := {"mode": "mark", "had": rec.has(ROBE_STAR_TQ_KEY), "prev": rec.get(ROBE_STAR_TQ_KEY)}
		rec[ROBE_STAR_TQ_KEY] = true
		return st
	if not ROBE_STRIP_KEYS.any(func(k): return rec.has(k)):
		return {}
	var snap := rec.duplicate(true)
	if rec.has("tianqi_desc_base"):
		rec["description"] = str(rec.get("tianqi_desc_base", ""))
	elif rec.get("tianqi_affixes") is Array:
		rec["description"] = _strip_affix_lines(str(rec.get("description", "")), rec.get("tianqi_affixes", []))
	for k in ROBE_STRIP_KEYS:
		rec.erase(k)
	return {"mode": "strip", "snap": snap}


static func rollback_star_deposit(rec: Dictionary, state: Dictionary) -> void:
	if state.is_empty():
		return
	var mode := str(state.get("mode", ""))
	if mode == "mark":
		if bool(state.get("had", false)):
			rec[ROBE_STAR_TQ_KEY] = state.get("prev")
		else:
			rec.erase(ROBE_STAR_TQ_KEY)
	elif mode == "strip" and state.get("snap") is Dictionary:
		rec.clear()
		rec.merge(state.snap, true)


## T827（D460）& R1（P2-2）：天启档从星级仓库取出天衣后，若还没走新规则重出（旧天启件）按装备自身确定性重出一次（不依赖取件档）
static func on_star_withdraw(s: XState, rec: Dictionary) -> void:
	if not YUNSHANG_ROBE_V1 or not on(s) or not XYunshang.is_robe(rec):
		return
	if int(rec.get(ROBE_VER_KEY, 0)) < ROBE_AFFIX_VER:
		rec.erase("tq_reforges")
		roll_star_yunshang_robe(rec, s)


## apply 没给 rng 时用的流（见 SEED_FROM_SAVE）
static func _default_rng(s: XState) -> Callable:
	if not SEED_FROM_SAVE or (XGear.roll_fn.is_valid() and not XTianqiRandom.gear_binding) or not XGear.roll_seq.is_empty() or XGear.force_roll >= 0 \
			or s == null or not s.flags.get("tianqi") is Dictionary:
		return func(): return XGear.roll(s)
	var tq: Dictionary = s.flags.tianqi
	var key := ""
	if source_hint != "":
		if not tq.get("affix_src_n") is Dictionary:
			tq["affix_src_n"] = {}
		var m := int(tq.affix_src_n.get(source_hint, 0))
		tq.affix_src_n[source_hint] = m + 1
		key = "affix_src|%s|%d" % [source_hint, m]
	else:
		var n := int(tq.get("affix_roll_n", 0))
		tq["affix_roll_n"] = n + 1
		key = "affix_roll|%d" % n
	var st := XTianqiRandom.save_stream(s, key)
	return func(): return st.next_float(key)


## XGear.roll_item 末尾：天启篇存档的新装备掷天启篇词条（rng 返回 [0,1)，缺省 XGear.roll）
static func apply(item: Dictionary, s: XState, rng := Callable()) -> void:
	if item.is_empty() or not on(s) or item.has("qiyin") or item.has("tq_reward"):
		return
	if YUNSHANG_ROBE_V1 and XYunshang.is_robe(item):
		if int(item.get(ROBE_VER_KEY, 0)) < ROBE_AFFIX_VER:
			var robe_rng := rng
			if not robe_rng.is_valid() and str(item.get("_yunUid", "")) == "":
				robe_rng = _default_rng(s)  # T827 R1（P3-1）：不经天衣铺直接发的天衣无 _yunUid，走 _default_rng，不在登记前偷写 tq_seed_id
			roll_yunshang_robe(item, s, robe_rng)
		return
	if item.has("tianqi_affixes"):
		return
	if not rng.is_valid():
		rng = _default_rng(s)
	if general_artifact(item):  # 通用法宝：50% 带一条光环，阶随养成（词条稿第 7 节）
		var aura := roll_artifact(item, rng)
		if not aura.is_empty():
			set_affixes(item, [aura])
		return
	var slot := slot_key(item)
	if slot == "":
		return
	var list := roll(item, slot, _difficulty(s), rng, 0, s)
	if list.is_empty():
		return
	set_affixes(item, list)


## 通用法宝：CP_MagicWeapon 的法宝、没有角色限定（<req_actors>）、不是独特物件（<KyoUnique>）；T790 方案 C 排除勇者神剑 4543
static func general_artifact(item: Dictionary) -> bool:
	if not XMagicWeapon.is_magic(item) or int(item.get("etypeId", 0)) != 13:
		return false
	if XTianqiGear.no_aura_fabao(item):
		return false
	var note := str(item.get("note", ""))
	return not note.contains("<req_actors") and not note.contains("<KyoUnique") and not XEquipment.is_exclusive(item)


## 法宝的阶：法宝等级／满级（不到 1/3 二阶，不到 2/3 三阶，再往上四阶）
static func artifact_tier_of(item: Dictionary) -> int:
	var mx := maxf(1.0, XMagicWeapon.top_level(item))  # 满级按封顶 99 算，不跟楼层上限（O-388）
	return T.artifact_tier(clampf(XMagicWeapon.level_of(item) / mx, 0.0, 1.0))


## 法宝的光环：chance（50%）带一条，空字典＝没带
static func roll_artifact(item: Dictionary, rng: Callable) -> Dictionary:
	var aa: Dictionary = T.data().get("artifact_aura", {})
	if float(rng.call()) >= float(aa.get("chance", 0.0)):
		return {}
	var tier := artifact_tier_of(item)
	var key := _pick(T.candidates("aura", "fabao").filter(func(a): return T.available(a, tier)), rng)
	if key == "":
		return {}
	var e := _entry(key, tier, quality_key(item), rng)
	e["growth"] = true
	return e


## 法宝升级后：随养成的光环按新等级重定阶、重写说明（XMagicWeapon.level_up 调）
static func refresh_growth(item: Dictionary) -> void:
	var list = item.get("tianqi_affixes", null)
	if not list is Array or not (list as Array).any(func(a): return bool(a.get("growth", false))):
		return
	var tier := artifact_tier_of(item)
	var changed := false
	for a in list:
		if bool(a.get("growth", false)) and int(a.tier) != tier:
			a.tier = tier
			changed = true
	if changed:
		set_affixes(item, list)


## 换一件的天启篇词条并重写说明（原说明记在 tianqi_desc_base，词条行每次重拼）
static func set_affixes(item: Dictionary, list: Array) -> void:
	if not item.has("tianqi_desc_base"):
		item["tianqi_desc_base"] = str(item.get("description", ""))
	item["tianqi_affixes"] = list
	var lines := PackedStringArray()
	for a in list:
		var t := XTianqiAffixText.entry_line(a, int(a.tier), false)
		if t != "":
			lines.append(t)
	var d := str(item.tianqi_desc_base)
	item.description = d if lines.is_empty() else (d + "\n" if d != "" else "") + "\n".join(lines)


## 这件能出的某层词条（本组标签、这一阶能出、品质与栏位够格）
static func layer_candidates(item: Dictionary, layer: String) -> Array:
	var slot := slot_key(item)
	var q := quality_key(item)
	if slot == "" or not T.quality_layers(q).has(layer):
		return []
	var tier := tier_of(item)
	return T.candidates(layer, T.slot_group(slot)).filter(func(a):
		return T.available_for(a, tier, slot, q) and (not forbid_action_rare or not T.is_action_rare(a)))


## 保证这件带一条 key（已带就不动）：同层到每件上限的换掉那一层最后一条，否则有空槽就加，没有就换掉最后一条基础词条
static func ensure_affix(item: Dictionary, key: String, rng: Callable) -> bool:
	if not layer_candidates(item, str(T.affix(key).get("layer", ""))).has(key):
		return false
	var list: Array = (item.get("tianqi_affixes", []) as Array).duplicate(true)
	if list.any(func(a): return str(a.key) == key):
		return true
	var layer := str(T.affix(key).get("layer", ""))
	var e := _entry(key, tier_of(item), quality_key(item), rng)
	var same := -1
	var cap := T.per_item_max(layer, quality_key(item))
	if cap >= 0 and list.filter(func(a): return str(T.affix(str(a.key)).get("layer", "")) == layer).size() >= cap:
		for i in list.size():
			if str(T.affix(str(list[i].key)).get("layer", "")) == layer:
				same = i
	if same >= 0:
		list[same] = e
	elif list.size() < T.slot_count(quality_key(item)):
		list.append(e)
	else:
		var base := -1
		for i in list.size():
			if str(T.affix(str(list[i].key)).get("layer", "")) == "base":
				base = i
		list[base if base >= 0 else list.size() - 1] = e
	set_affixes(item, list)
	return true


static func _difficulty(s: XState) -> String:
	var t = s.flags.get("tianqi", {})
	return str(t.get("difficulty", "jianxian")) if t is Dictionary else "jianxian"


## 掷一件的词条（纯逻辑）：[{key, tier, grade, extra}]；tier_override > 0 时按指定阶位（天衣开工按 max(req_level, 云裳等级) 定阶）
static func roll(item: Dictionary, slot: String, difficulty: String, rng: Callable, tier_override := 0, s: XState = null) -> Array:
	var group := T.slot_group(slot)
	var q := quality_key(item)
	var n := T.slot_count(q)
	var tier := tier_override if tier_override > 0 else tier_of(item)
	var allowed: Array = T.quality_layers(q)
	if group == "" or n <= 0 or group == "fabao" or group == "zuoqi":
		return []
	var odds := T.layer_odds(difficulty)
	if odds.is_empty():
		odds = T.layer_odds("jianxian")
	odds = XTianqiSkillAffix.odds(s, difficulty, group, tier, odds)  # 技能等级词条（T873）
	var picked := []
	var count := {}
	var out := []
	var na: Dictionary = T.data().get("necklace_aura", {})
	if T.slot_has_aura(slot) and slot == "necklace" and tier >= int(na.get("min_tier", 2)) and float(rng.call()) < float(na.get("chance", 0.0)):
		var key := _pick(T.candidates("aura", group).filter(func(a): return T.available(a, tier)), rng)
		if key != "":
			picked.append(key)
			out.append(_entry(key, tier, q, rng))
			n -= 1
	for _i in n:
		var r := float(rng.call())
		var layer := "base"
		var acc := 0.0
		for k in ["base", "special", "legendary"]:
			acc += float(odds.get(k, 0.0))
			if r < acc:
				layer = k
				break
		var key := ""
		var cands := []
		for k in T.layer_tries(layer, odds):
			if not allowed.has(k):
				continue
			var cap := T.per_item_max(k, q)
			if cap >= 0 and int(count.get(k, 0)) >= cap:
				continue
			cands = T.candidates(k, group).filter(func(a):
				return not picked.has(a) and T.available_for(a, tier, slot, q) and (not forbid_action_rare or not T.is_action_rare(a)))
			if not picked.has(XTianqiSkillAffix.KEY):
				cands = XTianqiSkillAffix.extend(cands, s, k, tier, slot, q)
			key = _pick(cands, rng)
			if key != "":
				count[k] = int(count.get(k, 0)) + 1
				break
		if key == "":
			continue
		var e := XTianqiSkillAffix.make(key, cands, tier, q, rng, s)
		if e.is_empty():
			continue
		picked.append(str(e.key))
		out.append(e)
	return out


## 把一件已有的词条 list 补到这个品质的条数（T773 破印兵器升阶）：按难度的层几率掷层，不和已有的同名，不超每件层上限。就地改 list，返回新补的
static func fill(item: Dictionary, list: Array, difficulty: String, rng: Callable, s: XState = null) -> Array:
	var q := quality_key(item)
	var slot := slot_key(item)
	var group := T.slot_group(slot)
	var tier := tier_of(item)
	var odds := T.layer_odds(difficulty)
	if odds.is_empty():
		odds = T.layer_odds("jianxian")
	odds = XTianqiSkillAffix.odds(s, difficulty, group, tier, odds)
	var added := []
	var exc := 1 if XTianqiWeakAffix.item_key(item) != "" else 0  # T958：弱者专属占 1 格总槽位与 1 格传说词条上限
	while list.size() + exc < T.slot_count(q):
		var r := float(rng.call())
		var layer := "base"
		var acc := 0.0
		for k in ["base", "special", "legendary"]:
			acc += float(odds.get(k, 0.0))
			if r < acc:
				layer = k
				break
		var key := ""
		var cands := []
		for k in T.layer_tries(layer, odds):
			var cap := T.per_item_max(k, q)
			var used_k: int = list.filter(func(a): return str(T.affix(str(a.key)).get("layer", "")) == k).size() + (exc if k == "legendary" else 0)
			if not T.quality_layers(q).has(k) or (cap >= 0 and used_k >= cap):
				continue
			cands = T.candidates(k, group).filter(func(a):
				return T.available_for(a, tier, slot, q) and (not forbid_action_rare or not T.is_action_rare(a)) and not list.any(func(x): return str(x.key) == a))
			if not list.any(func(x): return XTianqiSkillAffix.is_entry(x)):
				cands = XTianqiSkillAffix.extend(cands, s, k, tier, slot, q)
			key = _pick(cands, rng)
			if key != "":
				break
		if key == "":
			break
		var e := XTianqiSkillAffix.make(key, cands, tier, q, rng, s)
		if e.is_empty():
			break
		list.append(e)
		added.append(e)
	return added


static func _pick(cands: Array, rng: Callable) -> String:
	if cands.is_empty():
		return ""
	var total := 0.0
	for a in cands:
		total += float(T.affix(a).get("weight", 1))
	var x := float(rng.call()) * total
	for a in cands:
		x -= float(T.affix(a).get("weight", 1))
		if x < 0:
			return str(a)
	return str(cands[-1])


## 一条：成色先掷极，再按品质掷上品；随机系掷系，有变体掷变体
static func _entry(key: String, tier: int, q: String, rng: Callable) -> Dictionary:
	var grade := "normal"
	if float(rng.call()) < T.perfect_chance():
		grade = "perfect"
	elif float(rng.call()) < T.fine_chance(q):
		grade = "fine"
	var extra := {}
	var a := T.affix(key)
	if bool(a.get("random_element", false)):
		var els: Array = T.data().get("elements", []).filter(func(e): return str(e.key) != "physical")
		if not els.is_empty():
			extra.element = str(els[mini(floori(float(rng.call()) * els.size()), els.size() - 1)].key)
	var variants: Array = a.get("variants", [])
	if not variants.is_empty():
		extra.variant = str(variants[mini(floori(float(rng.call()) * variants.size()), variants.size() - 1)].key)
	return {"key": key, "tier": tier, "grade": grade, "extra": extra}


## T826（D463）／R1：旧存档已有再动（reaction）／再释放（recast）词条一次性可回退迁移（不丢装备、不报错、幂等、西游档零改动）：
## - 仅在 action_affix_migration_on()（ENABLED & MIGRATE_ACTION_AFFIXES & UNCAP_ACTIONS）为真时迁移：
##   - 迁移时把受影响槽位的原条目和迁移后的条目一起记进 tq_affix_bak（{old, new}）；
##   - 合规部位＋神话品质（reaction 在项链／戒指、recast 在武器／副手）：保留词条与原成色，阶位不足 4 阶的升到 4 阶（按新表取 5/10/15%）；
##   - 不合规部位或非神话品质：换成同层（或品质允许的同层／降一层，不含稀有与已有词条）其它词条，以装备实例编号＋槽位定种子，只换一次；
##   - 若某个非法条目找不到可用候选，原样保留该条目且不推进 tq_affix_v 完成版本（待词条池可用后重试，不丢装备不报错）。
## - 任一开关关闭时：首次载入零改动；对已迁移并保存过的装备，现在仍等于迁移产物的格子按 tq_affix_bak 还原原条与原阶位，重铸过的不动，并清掉 tq_affix_v／tq_affix_bak。
static func migrate_legacy_action_affixes(s: XState) -> Dictionary:
	var stat := {"checked": 0, "kept": 0, "replaced": 0, "skipped": 0, "unresolved": 0, "restored": 0}
	if s == null or not XTianqi.active(s):
		return stat
	if not action_affix_migration_on():
		return _rollback_legacy_action_affixes(s, stat)
	var worn_actors := []
	var seen := []
	for e in XTianqiRandom.all_gear(s):
		if not (e is Dictionary) or seen.any(func(x): return is_same(x, e)):
			continue
		seen.append(e)
		var is_qy := e.get("qiyin", null) is Dictionary
		var raw_list = e.qiyin.get("affixes", null) if is_qy else e.get("tianqi_affixes", null)
		if not (raw_list is Array) or (raw_list as Array).is_empty():
			continue
		if int(e.get(ACTION_AFFIX_VER_KEY, 0)) >= ACTION_AFFIX_VER:
			stat.skipped += 1
			continue
		var has_target := false
		for x in raw_list:
			if x is Dictionary and T.is_action_rare(str(x.get("key", ""))):
				has_target = true
				break
		if not has_target:
			continue
		stat.checked += 1
		var slot := slot_key(e)
		var q := "shenhua" if is_qy else quality_key(e)
		var group := T.slot_group(slot)
		var item_tier := 4 if is_qy else tier_of(e)
		var list: Array = (raw_list as Array).duplicate(true)
		var bak: Dictionary = (e.get(ACTION_AFFIX_BAK_KEY, {}) as Dictionary).duplicate(true) if e.get(ACTION_AFFIX_BAK_KEY) is Dictionary else {}
		var changed := false
		var unresolved := 0
		var inst_id := str(e.get("instanceId", e.get("_yunUid", e.get("tq_seed_id", str(e.get("base", 0))))))
		for i in list.size():
			if not (list[i] is Dictionary):
				continue
			var entry: Dictionary = list[i]
			var k := str(entry.get("key", ""))
			if not T.is_action_rare(k):
				continue
			var slot_k := str(i)
			var grade := str(entry.get("grade", "normal"))
			if T.available_for(k, 4, slot, q):
				# 合规部位＋神话品质：备份原条目后保留词条与成色，阶位按新表定到 4 阶（数值自动取 5/10/15%）
				var old := entry.duplicate(true)
				if int(entry.get("tier", 0)) != 4:
					entry["tier"] = 4
				if not bak.has(slot_k):
					bak[slot_k] = {"old": old, "new": entry.duplicate(true)}
				changed = true  # 同步重写装备说明以对齐新表数值（如旧 20% → 新 15%）
				stat.kept += 1
				continue
			# 不合规部位或非神话品质：换成同层其它非稀有词条，用实例编号定种子、只换一次
			var old_tier := clampi(int(entry.get("tier", item_tier)), 1, T.MAX_TIER)
			var orig_layer := "legendary" if k == "reaction" else ("legendary" if T.quality_layers(q).has("legendary") else "special")
			var others := []
			for j in list.size():
				if j != i and list[j] is Dictionary:
					others.append(str(list[j].get("key", "")))
			var try_layers := [orig_layer, "special", "base"] if orig_layer == "legendary" else ["special", "base"]
			var chosen_key := ""
			var chosen_tier := old_tier
			var seed_key := "t826_affix_mig|%s|%d|%s" % [inst_id, i, k]
			var st := XRandomStream.create(XRandomStream.derive("t826_affix_mig_v1", seed_key), "t826_affix_mig")
			var rng := func(): return st.next_float(seed_key)
			for lay in try_layers:
				if not T.quality_layers(q).has(lay):
					continue
				var t_use := maxi(old_tier, int(T.layer(lay).get("tier_start", 1)))
				if t_use > item_tier and not is_qy:
					t_use = item_tier
				var cands := T.candidates(lay, group).filter(func(ck):
					return not others.has(ck) and not bool(T.affix(ck).get("rare", false)) and T.available_for(ck, t_use, slot, q))
				if not cands.is_empty():
					chosen_key = _pick(cands, rng)
					chosen_tier = t_use
					break
			if chosen_key != "":
				var extra := {}
				var adef := T.affix(chosen_key)
				if bool(adef.get("random_element", false)):
					var els: Array = T.data().get("elements", []).filter(func(el): return str(el.key) != "physical")
					if not els.is_empty():
						extra["element"] = str(els[mini(floori(float(rng.call()) * els.size()), els.size() - 1)].key)
				var variants: Array = adef.get("variants", [])
				if not variants.is_empty():
					extra["variant"] = str(variants[mini(floori(float(rng.call()) * variants.size()), variants.size() - 1)].key)
				var repl := {"key": chosen_key, "tier": chosen_tier, "grade": grade, "extra": extra}
				if bool(entry.get("absorbed", false)):
					repl["absorbed"] = true
				if not bak.has(slot_k):
					bak[slot_k] = {"old": entry.duplicate(true), "new": repl.duplicate(true)}
				list[i] = repl
				changed = true
				stat.replaced += 1
			else:
				unresolved += 1
				stat.unresolved += 1
		if changed:
			if not bak.is_empty():
				e[ACTION_AFFIX_BAK_KEY] = bak
			if is_qy:
				e.qiyin.affixes = list
				XTianqiQiyinEquip.describe(e)
			else:
				set_affixes(e, list)
			for a in s.actors.values():
				if a.raw_equip_list().any(func(eq): return is_same(eq, e)) and not worn_actors.has(a):
					worn_actors.append(a)
		if unresolved == 0:
			e[ACTION_AFFIX_VER_KEY] = ACTION_AFFIX_VER
	for a in worn_actors:
		a.refresh_passive()
	return stat


## T826 R2：这一格现在是不是还等于迁移产物（玩家重铸过就不等）。读档后数字都是浮点，过一遍 JSON 再比
static func _same_entry(now, made) -> bool:
	if not (now is Dictionary) or not (made is Dictionary):
		return false
	var norm := func(e: Dictionary): return JSON.stringify(JSON.parse_string(JSON.stringify(
		[str(e.get("key", "")), float(e.get("tier", 0)), str(e.get("grade", "normal")), e.get("extra", {})], "", true)), "", true)
	return norm.call(now) == norm.call(made)


## 关开关回退：只还原现在仍等于迁移产物的格子，玩家后来重铸过的不动（T826 R2）
static func _rollback_legacy_action_affixes(s: XState, stat: Dictionary) -> Dictionary:
	var worn_actors := []
	var seen := []
	for e in XTianqiRandom.all_gear(s):
		if not (e is Dictionary) or seen.any(func(x): return is_same(x, e)):
			continue
		seen.append(e)
		if not e.get(ACTION_AFFIX_BAK_KEY) is Dictionary:
			continue
		var is_qy := e.get("qiyin", null) is Dictionary
		var raw_list = e.qiyin.get("affixes", null) if is_qy else e.get("tianqi_affixes", null)
		var changed := false
		if raw_list is Array:
			var list: Array = (raw_list as Array).duplicate(true)
			var bak: Dictionary = e[ACTION_AFFIX_BAK_KEY]
			for slot_k in bak:
				var idx := int(str(slot_k))
				var row = bak[slot_k]
				if idx >= 0 and idx < list.size() and row is Dictionary and row.get("old") is Dictionary and _same_entry(list[idx], row.get("new")):
					list[idx] = (row.old as Dictionary).duplicate(true)
					changed = true
					stat.restored += 1
			if changed:
				if is_qy:
					e.qiyin.affixes = list
					XTianqiQiyinEquip.describe(e)
				else:
					set_affixes(e, list)
				for a in s.actors.values():
					if a.raw_equip_list().any(func(eq): return is_same(eq, e)) and not worn_actors.has(a):
						worn_actors.append(a)
		e.erase(ACTION_AFFIX_BAK_KEY)
		e.erase(ACTION_AFFIX_VER_KEY)
	for a in worn_actors:
		a.refresh_passive()
	return stat
