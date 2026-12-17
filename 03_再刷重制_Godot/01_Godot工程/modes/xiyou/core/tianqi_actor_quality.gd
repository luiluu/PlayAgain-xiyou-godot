class_name XTianqiActorQuality
extends RefCounted
## 【小A·T825·未经审查】天启篇角色品质按强度重排（D454／D455，方案 A）：
## - 仅对天启篇存档（XTianqi.active）生效，发行构建另认 XTianqi.RELEASE_OPEN；西游档零改动。
## - 方案 A（严格一对一）：弱者→史诗（3，紫）、强者→不朽（5，金）、超强者→神话（6，红）。
##   成长型角色（95 三笠、173 饿狼）一律按名单档（XTianqiSkills.tier_of＝超强者）定为神话，不随局内形态／锻炼跳动。
## - 人物图鉴与更衣衣橱在天启篇隐藏不开放／停用角色（110～114、121、141、143～145、157、160、161、166），
##   占位角色 181～187 仍按 XTianqiPlaceholders 剪影／解锁规则；180 五条悟天启图鉴与衣橱恒可见并定神话。
## - 天启篇衣橱分类收束为 4 球：史诗／不朽／神话／典藏（西游档保持原 8 档）。
## - 开局随机阵容、本机开发自选、旧回退页的卡片边框与档位标签色同步对齐品质色，标签文字保持「超强者／强者／弱者」。
## - 角色品质不写入存档（纯只读视图派生），老存档读档不丢人、不降养成；开关 ENABLED＝false 一键回退至原版 <Actorquality: N>。

static var ENABLED := true

const GRADE_EPIC := 3      # 弱者 → 史诗（紫）
const GRADE_IMMORTAL := 5  # 强者 → 不朽（金）
const GRADE_MYTHIC := 6    # 超强者 → 神话（红）

const TIER_GRADES := {
	XTier.WEAK: GRADE_EPIC,
	XTier.STRONG: GRADE_IMMORTAL,
	XTier.SUPER: GRADE_MYTHIC,
}

const WARDROBE_GRADES := [GRADE_EPIC, GRADE_IMMORTAL, GRADE_MYTHIC]
const WARDROBE_CATEGORIES := ["史诗", "不朽", "神话", "典藏"]


## 守卫：仅天启篇存档（且发行门放行）启用；force＝true 仅给尚未建档的天启专属开局页（随机阵容／自选／旧回退页）用
static func on(s: XState = null, force := false) -> bool:
	if not ENABLED:
		return false
	if force:
		return XTianqi.RELEASE_OPEN or not ReleaseEntry.is_release()
	if s == null:
		s = XState.current
	return XTianqi.active(s) and (XTianqi.RELEASE_OPEN or not ReleaseEntry.is_release())


## 档位名 → 方案 A 七档品质编号（弱 3 / 强 5 / 超 6；其余 -1）
static func tier_grade(tier: String) -> int:
	return int(TIER_GRADES.get(tier, -1))


## 取角色在天启篇里的名单档位（供品质推导用）：
## - 180 五条悟：未解锁最强之名时图鉴／衣橱仍可见，直接认超强者；
## - 181～187 占位角色：认 XTianqiPlaceholders.tier_of（181/182/183 超强者，184～187 待定→空）；
## - 其余角色：认 XTianqiSkills.tier_of(id, true)（名单档，三笠／饿狼固定超强者，不开放返回空）。
static func _tier_for_quality(id: int) -> String:
	if id <= 0:
		return ""
	if id == XGojo.ACTOR and XGojo.ENABLED:
		return XTier.SUPER
	if XTianqiPlaceholders.is_placeholder(id):
		return XTianqiPlaceholders.tier_of(id)
	return XTianqiSkills.tier_of(id, true)


## 单一品质覆盖入口：西游档或回退关闭时原样返回 fallback（发行空壳自动保留 return fallback）
static func grade_override(id: int, fallback: int, s: XState = null, force := false) -> int:
	if not on(s, force):
		return fallback
	var g := tier_grade(_tier_for_quality(id))
	return g if g >= 0 else fallback


## 天启篇图鉴目录是否隐藏该角色（不开放／停用／隐藏；181～187 占位交 XTianqiPlaceholders.in_book 走剪影，180 五条悟不隐藏）
static func hide_in_book(id: int, s: XState = null) -> bool:
	if not on(s):
		return false
	if id <= 0 or XTianqiPlaceholders.is_placeholder(id):
		return false
	if id == XGojo.ACTOR:
		return XGojo.hidden(id)
	if XImportedBalance.is_hidden_actor(id, s) or XImportedBalance.is_disabled_actor(id, s):
		return true
	return XTianqiSkills.tier_of(id, true) == ""


## 天启篇衣橱是否隐藏该角色（同图鉴，另含未开放占位角色）
static func hide_in_wardrobe(id: int, s: XState = null) -> bool:
	if not on(s):
		return false
	if id <= 0:
		return false
	if XTianqiPlaceholders.is_placeholder(id):
		return XTianqiPlaceholders.hidden(id, s)
	return hide_in_book(id, s)


## 天启篇衣橱分类名：收成 4 球（史诗／不朽／神话／典藏）；西游档原样返回 fallback
static func wardrobe_categories(fallback: Array, s: XState = null) -> Array:
	if not on(s):
		return fallback
	return WARDROBE_CATEGORIES.duplicate()


## 天启篇衣橱第 category 档对应的七档品质编号（0→3 史诗、1→5 不朽、2→6 神话、3→-1 典藏）；西游档原样返回 fallback
static func wardrobe_grade_of(category: int, fallback: int, s: XState = null) -> int:
	if not on(s):
		return fallback
	return int(WARDROBE_GRADES[category]) if category >= 0 and category < WARDROBE_GRADES.size() else -1


## 天启篇衣橱第 category 档是否列典藏换装表（第 3 档）；西游档原样返回 fallback
static func wardrobe_has_entries(category: int, fallback: bool, s: XState = null) -> bool:
	if not on(s):
		return fallback
	return category == WARDROBE_GRADES.size()


## 开局随机阵容／本机自选新皮肤品质色（按强度档）；关闭或发行空壳返回 fallback
static func skin_color_for_tier(tier: String, fallback: Color, force := true) -> Color:
	if not on(null, force):
		return fallback
	var g := tier_grade(tier)
	return XUiSkin.quality_color(g) if g >= 0 else fallback


## 旧回退开局页（entry.gd）品质色（按强度档）；关闭或发行空壳返回 fallback
static func legacy_color_for_tier(tier: String, fallback: Color, force := true) -> Color:
	if not on(null, force):
		return fallback
	var g := tier_grade(tier)
	return XQuality.parse_rgba(str(XQuality.config().colors[g])) if g >= 0 else fallback
