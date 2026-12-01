class_name XTianqiDuo
extends RefCounted
## 【cc·未经审查】天启篇新角色 181 芙空、182 咩咩子 K1 骨架（T631；设计：私密仓 重制设定/天启篇_新角色_芙空与咩咩子_设定_v1.8.md
## 1.3 习得等级表、3.8／4.6 进阶、第七节 K1）。在启封占位（XTianqiPlaceholders，事项 116）的基础上补齐，不另建号：
## - 角色记录：占位记录（底子 11 里德）改挂自己的职业 179／180，芙空备注带 <Replace Attack: 银翼突刺>；
##   仍是占位角色（_tq_placeholder），隐藏、不建不存、读档丢弃都照 XTianqiPlaceholders（没开放＝看不到；开放只在天启篇，解锁归 K4）。
## - 职业 179 芙空、180 咩咩子：底子 170 宿傩（主属性物攻），learnings 照 1.3 表里不分方向的那些；66 级以后没有新内容（65 封顶）。
## - 技能 10660～10694：只挂表（名字、目标、图标），不接效果（伤害类型 0、没有 effects），机制归 K2／K3、文字归 K7。
## - 芙空 35 级觉醒二选一、65 级终段跟方向走（BRANCH），不进职业 learnings；方向键和对齐函数归 K2，这里只给 branch_skills() 查表。
## - 进阶（Star_ActorAdvanced「Advanced 511～519」）：两人都是 30／40／55／60（芙空第四次 60 级 Kyo 已定 A18），每次学超越极限 I～IV＋本阶被动；
##   咩咩子第五次 65 级只给歼世资格（学「碎棘成钢」，不给超越极限），资格字段＝进阶次数 ≥5（annihilation_ready）；触发验收在 K3。
##   材料照五条悟四阶那份（狗逍遥花费，现有进阶系统），天启篇金钱走 XTianqiMoney.advance_gold；第五次材料同第四次。
## - 超强者名单：skill_rework.json tiers 超强者加 181、182（17→19；设计稿口径 18→20 含另做的轮回者·里德）。
##   没解锁（XTianqiPlaceholders.unlocked）时 XTianqiSkills.tier_of 返回空、不进候选池，同五条悟没解锁最强之名。
## 开关：ENABLED＝false 回到占位（记录照占位、不补职业技能进阶行、不进名单）。

static var ENABLED := true

const FUKONG := 181
const MIEMIEZI := 182
const IDS := [FUKONG, MIEMIEZI]
const CLASS := {FUKONG: 179, MIEMIEZI: 180}
const TEMPLATE_CLASS := 170  # 宿傩：物攻曲线
const TEMPLATE_SKILL := 10229  # 宿傩「解」（同 XGojo）
const TEMPLATE_PASSIVE := 10242  # 「黑闪觉醒：宿傩」（同 XGojo）
const FIRST_SKILL := 10660
const LAST_SKILL := 10694
const ADVANCE_ROW := 511  # 芙空 511～514、咩咩子 515～519（XGojo 501～504 之后的空行）
const BEYOND := [1240, 1241, 1242, 1244]  # 通用超越极限 I～IV
const ADVANCE_LEVELS := [30, 40, 55, 60]
const ANNIHILATION_LEVEL := 65
const ANNIHILATION_RANK := 5
const LEVEL_CAP := 65

# 芙空
const SILVER_THRUST := 10660  # 银翼突刺（替普攻）
const TWIN_WING := 10661
const SONIC_DASH := 10662
const BREATH_SHOT := 10663
const SONIC_STAR := 10664  # 音爆红光坠星（大招）
const CHEST_VALVE := 10665
const SONIC_FIRST := 10666
const SILVER_BREATH := 10667
const RED_OVERLOAD := 10668
const SONIC_RING := 10669
const RED_CANNON := 10670
const DARK_GOLD := 10671
const RUNE_ARMOR := 10672
const WING_PIERCE := 10673
const STEADY_BREATH := 10674
const FULL_BREATH := 10675  # 50 级大招质变
const BURNOUT := 10676  # 65 赤耀终段
const ERODE := 10677  # 65 暗金刻纹终段
const FUKONG_ADV := [10678, 10679, 10680, 10681]
# 咩咩子
const GROUND_PALM := 10682
const TAIL_SWEEP := 10683
const HORN_RAM := 10684
const THORN_DROP := 10685  # 破棘千钧坠（大招）
const STEEL_TRANSFORM := 10686  # 碎棘成钢（第五次进阶）
const HUNT_SCENT := 10687
const REGEN_THORN := 10688
const STEEL_SPROUT := 10689
const THORN_HARDEN := 10690  # 50 级大招质变
const MIEMIEZI_ADV := [10691, 10692, 10693, 10694]

## 职业 learnings（1.3 表里不分方向的）：[等级, 技能号]
const LEARN := {
	FUKONG: [[1, SILVER_THRUST], [1, TWIN_WING], [1, SONIC_FIRST], [1, SILVER_BREATH], [5, SONIC_DASH], [10, BREATH_SHOT],
		[20, SONIC_STAR], [20, CHEST_VALVE], [50, FULL_BREATH]],
	MIEMIEZI: [[1, GROUND_PALM], [1, HUNT_SCENT], [1, REGEN_THORN], [10, TAIL_SWEEP], [15, HORN_RAM], [25, THORN_DROP],
		[35, STEEL_SPROUT], [50, THORN_HARDEN]],
}

## 芙空觉醒方向（1.3：35 级二选一、65 级终段跟方向）：方向 → [[等级, [学的], [替换掉的]]]；方向键与对齐归 K2
const BRANCH := {
	"chiyao": [[35, [RED_OVERLOAD, SONIC_RING, RED_CANNON], [SONIC_DASH]], [65, [BURNOUT], []]],
	"kewen": [[35, [DARK_GOLD, RUNE_ARMOR, WING_PIERCE, STEADY_BREATH], [SONIC_DASH, CHEST_VALVE]], [65, [ERODE], []]],
}

## 技能壳：号 → [名字, 主动？, 范围（1 敌单体、2 敌全体、11 自己）]
const SKILLS := {
	SILVER_THRUST: ["银翼突刺", true, 1], TWIN_WING: ["双翼重击", true, 1], SONIC_DASH: ["音速突进", true, 1],
	BREATH_SHOT: ["炽息星弹", true, 2], SONIC_STAR: ["音爆红光坠星", true, 1], CHEST_VALVE: ["胸阀蓄压", true, 11],
	SONIC_FIRST: ["音速先至", false, 11], SILVER_BREATH: ["银翼炽息", false, 11],
	RED_OVERLOAD: ["赤耀过载", false, 11], SONIC_RING: ["音爆环", false, 11], RED_CANNON: ["赤翼光炮", true, 1],
	DARK_GOLD: ["暗金刻纹", false, 11], RUNE_ARMOR: ["纹甲", false, 11], WING_PIERCE: ["瞬翼连刺", true, 1], STEADY_BREATH: ["稳压沉息", true, 11],
	FULL_BREATH: ["炽息全开", false, 11], BURNOUT: ["燃尽", false, 11], ERODE: ["蚀纹", false, 11],
	FUKONG_ADV[0]: ["进阶·翼枪穿甲", false, 11], FUKONG_ADV[1]: ["进阶·顺风入阵", false, 11],
	FUKONG_ADV[2]: ["进阶·余焰回收", false, 11], FUKONG_ADV[3]: ["进阶·稳压护膛", false, 11],
	GROUND_PALM: ["裂地重掌", true, 1], TAIL_SWEEP: ["棘尾横扫", true, 2], HORN_RAM: ["蛮角崩撞", true, 1],
	THORN_DROP: ["破棘千钧坠", true, 1], STEEL_TRANSFORM: ["碎棘成钢", true, 2],
	HUNT_SCENT: ["猎息追踪", false, 11], REGEN_THORN: ["再生棘骨", false, 11], STEEL_SPROUT: ["钢棘初生", false, 11], THORN_HARDEN: ["棘刺硬化", false, 11],
	MIEMIEZI_ADV[0]: ["进阶·强敌噬战", false, 11], MIEMIEZI_ADV[1]: ["进阶·碎棘清创", false, 11],
	MIEMIEZI_ADV[2]: ["进阶·濒死狂棘", false, 11], MIEMIEZI_ADV[3]: ["进阶·破甲重坠", false, 11],
}

## 进阶材料（照 XGojo 四阶；第五次同第四次）、金钱（天启篇由 XTianqiMoney.advance_gold 改写）
const ADV_COST := [[100000, "[[186,1]]"], [500000, "[[186,2],[180,15]]"], [100000, "[[186,3],[180,30]]"], [100000, "[[186,6],[180,30]]"]]
const ADV_NAMES := {FUKONG: ["一阶·翼枪穿甲", "二阶·顺风入阵", "三阶·余焰回收", "四阶·稳压护膛"],
	MIEMIEZI: ["一阶·强敌噬战", "二阶·碎棘清创", "三阶·濒死狂棘", "四阶·破甲重坠", "歼世"]}


static func on() -> bool:
	return ENABLED and XTianqiPlaceholders.ENABLED


static func own(id: int) -> bool:
	return on() and IDS.has(id)


## 咩咩子歼世资格（第五次进阶做完）；触发与变身在 K3
static func annihilation_ready(s: XState) -> bool:
	return on() and s != null and XAdvance.rank(s, MIEMIEZI) >= ANNIHILATION_RANK


## 芙空某方向到某等级该会的方向技能（学的减去被同方向替换掉的不算，替换掉的另给）：{learn: [...], replace: [...]}；方向空或不认识返回空
static func branch_skills(direction: String, level: int) -> Dictionary:
	var out := {"learn": [], "replace": []}
	for row in BRANCH.get(direction, []):
		if level >= int(row[0]):
			out.learn.append_array(row[1])
			out.replace.append_array(row[2])
	return out


# ---- 数据（XDB.table 打开表时补；占位记录之后） ----

static func _free(t: Array, id: int, what: String) -> bool:
	while t.size() <= id:
		t.append(null)
	if t[id] is Dictionary and str(t[id].get("name", "")) != "" and not bool(t[id].get("_tq_duo", false)):
		push_error("XTianqiDuo: %s %d 已被占用，芙空／咩咩子没有补进去（要整体挪号）" % [what, id])
		return false
	return true


static func patch_actors(t: Array) -> void:
	if not on():
		return
	for id in IDS:
		if id >= t.size() or not t[id] is Dictionary or not bool(t[id].get("_tq_placeholder", false)):
			continue  # 占位没补进来（发行包没有天启篇数据、号被占）：不动
		var r: Dictionary = t[id]
		r._tq_duo = true
		r.classId = CLASS[id]
		r.initialLevel = 1
		r.maxLevel = maxi(int(r.get("maxLevel", 99)), LEVEL_CAP)
		r.note = "<Replace Attack: %d>" % SILVER_THRUST if id == FUKONG else ""  # 档位不写 <KyoTier>（XTier 不认占位号），天启篇名单照 skill_rework tiers
		r.meta = XTianqiSkills.parse_meta(r.note)


static func patch_classes(t: Array) -> void:
	if not on() or t.size() <= TEMPLATE_CLASS or not t[TEMPLATE_CLASS] is Dictionary:
		return
	for id in IDS:
		var cid: int = CLASS[id]
		if not _free(t, cid, "职业"):
			continue
		var r: Dictionary = (t[TEMPLATE_CLASS] as Dictionary).duplicate(true)
		r.id = cid
		r._tq_duo = true
		r.name = ["天彗", "灭尽"][IDS.find(id)]
		r.learnings = []
		for row in LEARN[id]:
			r.learnings.append({"level": int(row[0]), "skillId": int(row[1]), "note": ""})
		t[cid] = r


## 技能壳：主动照宿傩「解」、被动照「黑闪觉醒：宿傩」建底子，伤害类型 0、没有效果（K2／K3 接）
static func patch_skills(t: Array) -> void:
	if not on() or t.size() <= TEMPLATE_PASSIVE:
		return
	for id in range(FIRST_SKILL, LAST_SKILL + 1):
		if not _free(t, id, "技能"):
			return
	for id in SKILLS:
		var d: Array = SKILLS[id]
		var active: bool = d[1]
		var r: Dictionary = (t[TEMPLATE_SKILL if active else TEMPLATE_PASSIVE] as Dictionary).duplicate(true)
		r.id = id
		r._tq_duo = true
		r.name = d[0]
		r.description = ""
		r.effects = []
		if active:
			r.scope = d[2]
			r.tpCost = 0
			r.mpCost = 0
			r.stypeId = 1
			r.damage.type = 0
			r.damage.elementId = 0
			r.damage.critical = false
			r.damage.formula = "0"
			r.damage.formulaGd = "0"
			r.damage.erase("formulaIssue")
			r.damage.erase("formulaProgram")
			r.note = "<quality:13>\n<HelpWidth: 520>"
		else:
			r.note = "<quality:13>\n<Hide in Battle>\n<Max Mastery Level: 0>\n<No Damage Mastery Effect>\n<HelpWidth: 520>"
		r.meta = XTianqiSkills.parse_meta(r.note)
		t[id] = r


## 进阶行（Star_ActorAdvanced「Advanced 511～519」）
static func patch_plugins(p: Dictionary) -> void:
	if not on() or not p.get("Star_ActorAdvanced") is Dictionary:
		return
	var adv: Dictionary = p.Star_ActorAdvanced
	var key := ADVANCE_ROW
	for id in IDS:
		var names: Array = ADV_NAMES[id]
		var own_adv: Array = FUKONG_ADV if id == FUKONG else MIEMIEZI_ADV
		for i in names.size():
			var k := "Advanced %d" % key
			key += 1
			if str(adv.get(k, "")).strip_edges() != "":
				push_error("XTianqiDuo: 进阶行 %s 已被占用" % k)
				return
			var fifth := i >= ADVANCE_LEVELS.size()
			var cost: Array = ADV_COST[mini(i, ADV_COST.size() - 1)]
			var learn := "[%d]" % STEEL_TRANSFORM if fifth else "[%d,%d]" % [BEYOND[i], own_adv[i]]
			adv[k] = JSON.stringify({"AdvancedName": XTianqiPlaceholders.name_of(id) + names[i], "AdvancedActNum": str(i), "AdvancedActNumMaX": str(names.size()),
				"AdvancedActId": str(id), "AdvancedActLevel": str(ANNIHILATION_LEVEL if fifth else ADVANCE_LEVELS[i]), "AdvancedGold": str(cost[0]),
				"AdvancedItem": cost[1], "AdvancedSkiId": learn, "AdvancedForId": "[]", "AdvancedNote": "\"\""})
