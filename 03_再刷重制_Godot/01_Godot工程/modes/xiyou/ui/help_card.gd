class_name XHelpCard
extends Control
## 物品/装备/技能说明卡，照正式版 HelpExtend（Sprite_ItemHelp）＋ItemQuality＋Codex 运行模块复现，
## 并按用户方向「根据原版说明卡去优化」做了可回退的优化（优化登记 O-007、O-008）。
##
## 内容（content()，与 tests/xiyou_help_card 对 generated/oracle/help_cards.json 逐行核对）：
## 1. HelpExtend getDescParams：名字（20 号、品质色、居中）、描述（10 号、品质色）；物品「消耗品」、
##    装备 8 项能力（12 号、各自颜色，最后一项后分隔）、技能 MP/TP 消耗（12 号）；买卖价格（12 号、黄）。
## 2. 备注 <pos=位置 text=… size=… color=… line=… align=…> 逐条插入（位置 AN/AD/AP/APs/AC；同位置后插的在前）；
##    ItemQuality 在描述后插「品质：名称」（18 号、品质色）。CodexDisplay.text：全伤→全属性伤害。
## 3. installDamageElementRuntime（setItem 外层）：装备文字的元素别名（阴阳/奥数/暗黑），去掉备注里的「伤害属性」行，
##    在名字后插入：技能「伤害属性：元素」（伤害类型 1/2/5/6）、装备的元素增伤/追加/承伤/减伤穿透与「攻击属性」（14 号）。
## 4. installDisplayPreferencesRuntime genericHelpView（普通技能）：改名合并（对象→目标、命中类型＋能否暴击 → 命中；暴击、
##    MP/TP 消耗 → 消耗：nTP），分成 抬头／公式（\c[5]）／基本信息（\c[0]，按 伤害属性→目标→…排序）／效果（\c[1]）／
##    成长（\c[3]）／价格 六组，组间分隔；正文统一为最常见字号。
## 5. installCombatPowerRuntime（setItem 最外层）：装备在名字后插「装备战力：N」（18 号、rgba(255,211,115,1)、align 0），
##    N 是与穿戴者无关的装备评分 XPower.equipment；设置页关掉「战力显示与估算」时不插。
##    专属角色技能（ID 10122～10299）改走 characterHelpView（XCharacterHelp，ui/character_help.gd）。
## 6. installThreeGrowthRelicRuntime R.syncItem：三法宝（谷雨百谷生／万象长春盏）先按所属人物等级改写名字、说明与备注里的条目（XThreeGrowth.view）。
## 7. 心钢／利维坦／狂妄／无我：H/U.helpView（XGrowthHelp，ui/growth_help.gd）按层数／盛名重写成长行、同色行归组。
##
## 版面（layout()）：宽 400、内边距 4；每行按 RJO.SW 逐字排版：可用宽 392−x，放不下换行；行高 = 该行最大字号 + 8；
## 居中/靠右的行只算第一行；有分隔的行之后加 3；卡高 = 8 + Σ行高 + 3×分隔数。\i[n] 占 36、画在 (x+2, y−3)；
## \{ \} 字号 ±6；\C[2000+e] 为元素颜色。
## 外观：四层品质窗口（Window{品质}.png，不透明度 60）套在卡外 10px，卡内实心 #161c25（Codex 覆盖）。

const WIDTH := 400.0
const PAD := 4.0
const SEP := 3.0
const NAME_SIZE := 20
const DESC_SIZE := 10
const OTHER_SIZE := 12
const CONSUMABLE_COLOR := "rgba(255,128,128,1)"
const PRICE_COLOR := "rgba(255,255,0,1)"
const MP_COLOR := "rgba(128,128,255,1)"
const TP_COLOR := "rgba(128,255,128,1)"
const PARAM_COLORS := ["rgba(255,128,128,1)", "rgba(76,76,255,1)", "rgba(255,76,76,1)", "rgba(128,128,128,1)",
	"rgba(255,76,255,1)", "rgba(76,255,255,1)", "rgba(128,255,128,1)", "rgba(255,255,128,1)"]
const VIEW_COLOR := "rgba(235,240,247,1)"
const POWER_PREFIX := "装备战力："
const POWER_COLOR := "rgba(255,211,115,1)"
const ELEMENT_ROW_COLOR := "rgba(170,215,245,1)"
const ELEMENT_COLORS := ["#c1c9d5", "#d5dce6", "#ff846b", "#9be4ff", "#d8ac74", "#f7db62", "#83d784", "#a99bff",
	"#fff0b0", "#bd8bc9", "#6fe4c0", "#b59cf0", "#f497c8", "#7eb8ff", "#65ccef", "#bce986"]
const BACK := Color8(0x16, 0x1c, 0x25)
## 优化 O-007：说明卡最小字号（原版描述 10、能力/价格 12、元素行 14，在 1280×720 上难以看清）。设 0 恢复原版。
static var MIN_FONT := 16
## 优化 O-008：true 贴着选中行（place_near）；false 照原版位置公式（place_original）。
static var PLACE_NEAR := true
## 优化 O-251（白龙 ui-pixel1）：O-008 贴行放时，卡片本体不高于 near_min_y（由页面设成右侧信息窗／状态窗首行之下）。
## 物品页、商店选第一行时，O-008 把卡贴到行顶 y≈186，盖住信息窗的名字行、商店状态窗的「持有数」；原版卡在首行之下（本体 y 236／237）。
## false 回到不限（卡贴行顶）。
static var NEAR_BELOW_HEADER := true
## 贴行放（O-008）时卡片本体的最高位置（0＝不限）；只在 NEAR_BELOW_HEADER 为真时生效
var near_min_y := 0.0
## 技能书附卡之间的间距：原版 10（品质框外扩 10，相邻卡的框会叠在一起）；O-008 留出两边的框再加 4。
const EXTRA_GAP_ORIGINAL := 10.0
const EXTRA_GAP_NEAR := 24.0
## 优化 O-049：「出售价格」写实际卖出价（XItemMarks.selling_price：<Sell Price> 优先，否则半价向下取整，与商店付的钱一致）；
## false 照原版 HelpExtend 写 Math.round(价格/2)，奇数价格比实卖多 1。
static var REAL_SELL_PRICE := true
## 冻结后跟进 v0.36（CodexDisplay D.equipmentRows）：装备说明里的白字属性行排在第一条蓝字「特效／效果／成长：」之前。
## false＝v0.28 的排法（白字按备注原位）；换源（v0.62.12）集成分支已翻成 true（O-205，回退＝改回 false）。
static var WHITE_STATS_FIRST := true
## 跟到 v0.62.12 的说明卡排版（installPanelLayoutV043Runtime，v0.43 起 D.readableView＝P.view）：品质与类别合成一行（17 号）、
## 白字属性两列（\col[50]）、施放信息两列（17 号 #e3eaf3）、正文（18 号；技能按 伤害→效果→条件→成长）、装备条件两列、
## 背景说明挪到最后（15 号 #a9b4c2）、价格两列（15 号）；块间 4 号空行；除居中标题外每行加 \lock[1]（之后忽略 \c[n]）。
## 原版 tidy 去掉「防御按攻防比例结算」、DROP 去掉「纯粹伤害：否」「武器／装备限制：无」：是原版有意不画，不是漏。
## 只改显示副本。默认开（O-253）；关＝v0.28 排法。
static var LAYOUT_V043 := true
## O-242：v0.43 排版里分组之间的空行（文字「 」、字号 4）照原版只占 4+8＝12；最小字号 MIN_FONT 把它也提到 16，一条空行变 24，
## 技能卡实测比原版高 38。设 false 回到「空行也按最小字号」。
static var KEEP_GAP_ROWS := true
## 打开说明卡的那一页的角色（Scene_Skill._actor／战斗技能窗的角色）；黑闪、甚尔说明卡用，别的页留空
static var scene_actor = null
## T590：说明卡上的消耗按谁算（XSkillHelpFix）；只在技能页、战斗、遗忘页出卡时设，别处为 null（scene_actor 离开场景不清，不能直接用）
static var cost_actor = null
var _title_prefix := ""   # T886：看着的人这个技能到了 13 级，牌名前的「极限·」
var _tag_actor = null     # T893：技能合成标签（类别·范围·伤害·元素）所用的角色上下文
## T590：战斗里出卡时的当前战斗（本场的消耗加费只认这个实例）；战斗外为 null
static var cost_logic: XBattleLogic = null
## characterHelpView 的 listCosts（chars-gaps2）：原版 SceneManager._scene 是 Scene_Battle 或 Scene_Skill 时为真，技能列表里已经显示消耗，
## 说明卡就不再列消耗行。重制由 show_for 按卡片所在场景（祖先是 XBattleScene／XSkillScene）在出卡时设上，出完卡还原；静态调用 content 时为假。
static var list_costs := false

var rows: Array = []          # content() 的结果
var quality := 0
var robe_card := false      # 云裳天衣：窗口皮换成粉色
var min_font := MIN_FONT
## 卡宽（Sprite_ItemHelp 构造参数；人物图鉴技能详情为 727，其余 400）
var card_width := WIDTH
## 是否画四层品质外框：怪物图鉴掉落入口为 false（AB_EnemyBook updateHelp 设好卡后 HEw.hide() 移除发光窗口与附卡，再只把卡设可见）
var show_frame := true
## 人物图鉴技能详情：内容按技能浅拷贝取（见 content 的 skill_copy）
var skill_copy := false
var _lines: Array = []        # layout() 的结果：[{glyphs, y, h, line}]
var canvas: XMVCanvas
var frame: Control
## RJO.HE.updateExtraHelpWindows：物品带「学会技能」效果（code 43）时，所学技能各一张附卡
var extras: Array = []
var _anchor := Rect2()            # place_near 的选中行（附卡避开它）
## 品质框样式要一直引用到下一次重画：局部变量释放后皮肤贴图的 RID 失效，什么也画不出来
var _frame_style: XWindowStyle
## T288 卡 S：新界面下长说明卡分节画（XSkinCard，SECTIONS 开时）；_obj 是这张卡的条目（show_text 的假物品为空，照旧画）
var skin_card: XSkinCard
var _obj := {}


# ======================================================================
# 内容
# ======================================================================

## obj：数据库条目或装备实例；kind：item / weapon / armor / skill（省略时自动判断）
## skill_copy：人物图鉴技能详情（Codex_ActorBookSkillDetails）传的是技能的浅拷贝，DataManager.isSkill 为假——
## installDamageElementRuntime 只删备注里的「伤害属性」行，不插技能的伤害属性
static func content(obj: Dictionary, kind := "", skill_copy := false, width := -1.0) -> Array:
	var rows := _content(obj, kind, skill_copy)
	if LAYOUT_V043 and not rows.is_empty():
		rows = panel_view(obj, rows, width if width > 0 else note_width(obj) - PAD * 2)
	if not rows.is_empty():
		rows.append_array(XTianqiSkillText.card_rows(cost_actor, obj))  # T886：技能等级一节（天启篇、等级重做开着、正看着某个人的技能时才有）
		rows.append_array(XTianqiOrbSets.card_rows(obj, scene_actor))  # T764：宝珠共鸣说明卡显示当前生效套名与效果（西游档／关开关为空）
		rows.append_array(XTianqiJinranText.card_rows(obj))  # T603：本命法宝的品阶和器灵词条（西游档／关开关为空）
		rows.append_array(XTianqiWeakCard.card_rows(obj))  # T855：弱者专属词条，放最后（西游档／条目关着为空）
	return rows


## 装备页／物品页右侧详情（installEquipmentDetailV041 Detail.rows41 被 installPanelLayoutV043 改写后）：
## RJO.HE.getDescParams＋首行换成星级名，再 P.view 排版。
## 详情不经 Sprite_ItemHelp.setItem，所以没有那一层加的行：「装备战力：」（installCombatPowerRuntime）、攻击属性／元素增伤
## （installDamageElementRuntime 包的也是 setItem；云端专项 rows_* 对原版读数核过）。特效排序、◆唯一 包在 getDescParams 上，照样有。
static func detail_rows(obj: Dictionary, width: float) -> Array:
	obj = XTextFix.gear_actor_view(obj)  # T562 P2-3：旧天启档装备实例的原文模板行按新名显示
	obj = XStateEffects.mystery_armor_view(obj)  # T714：西游档 4977 神秘的构史模板与实例按开关在显示层取诡秘说明
	obj = XTianqiGear.element_fabao_view(obj)  # 天启篇系别法宝（T442/T790）：老档实例名字与说明按新视图显示
	obj = XTianqiGear.xiandao_view(obj)  # 天启篇仙道模式 5198 破虚（T790）
	obj = XTianqiGear.elem_amp_view(obj)  # T451：通用武器与普通防具元素/物理增幅分档重调视图
	obj = XTianqiOrbs.card_view(obj)  # T518：宝珠新表（元素增伤行、战力按新表读）
	var rows := _content(obj, "", false, false, false, true)
	if rows.is_empty():
		return rows
	rows[0][0] = XGearSearch.star_name(obj)
	# 独立装备登记时 CodexElements.normalizeGear 已把备注、说明里作元素用的别名改掉（暗黑→黑暗等），详情读的是改过的实例
	var kind := kind_of(obj)
	if kind == "weapon" or kind == "armor":
		for r in rows:
			r[0] = gear_text(str(r[0]))
	return panel_view(obj, rows, width) + XTianqiGemPower.detail_rows(obj) + XTianqiOrbSets.card_rows(obj, scene_actor) + XTianqiJinranText.card_rows(obj) + XTianqiWeakCard.card_rows(obj)  # T164 光耀度；T603 本命品阶词条；T764 宝珠共鸣；T855 弱者专属（放最后）（西游档／关开关为空）


## 装备说明的改写视图链（_content 在拆出单件套 note_view 之前依次套的这几层；note_view 也拿它改写成员原件备注再比对）
static func gear_note_views(obj: Dictionary) -> Dictionary:
	obj = XTextFix.gear_actor_view(obj)  # T562 P2-3：旧天启档装备实例的原文模板行按新名显示
	obj = XStateEffects.mystery_armor_view(obj)  # T714：西游档 4977 神秘的构史模板与实例按开关在显示层取诡秘说明
	obj = XTianqiSkills.gear_view(obj)  # 天启篇技能重构：专属法宝、武器的说明按改写后的备注
	obj = XTianqiGear.element_fabao_view(obj)  # 天启篇系别法宝（T442/T790）：老档实例说明卡按改写视图显示
	obj = XTianqiGear.xiandao_view(obj)  # 天启篇仙道模式 5198 破虚（T790）
	obj = XTianqiGear.elem_amp_view(obj)  # T451：通用武器与普通防具元素/物理增幅分档重调视图
	obj = XTianqiOrbs.card_view(obj)  # T518：宝珠新表（元素增伤行、战力按新表读）
	return obj


static func _content(obj: Dictionary, kind := "", skill_copy := false, power := true, elements := true, for_detail := false) -> Array:
	if obj.is_empty():
		return []
	obj = XTianqiCardVariance.view(obj)  # T590：天启篇改写过的招，伤害浮动幅度写成「浮动±N%」（只改显示）
	if kind == "":
		kind = kind_of(obj)
	# 装备的说明视图只给装备：按编号认的几层会把同号的技能认成法宝。西游档 4047、4048 两招也有这毛病，那边这回不动，照旧
	if kind != "skill" or not XTianqi.active(XState.current):
		obj = gear_note_views(obj)
		# T717 R1：拆出单件套的固有特效（改名、D308 压线、双计去重）接到说明卡与装备页／物品页详情；
		# R3：成员原件备注也走同一条视图链（gear_note_views）再定位成员行，元素／技能重构改写过的旧掉率行照样认得出
		obj = XTianqiSuitFixed.note_view(obj, gear_note_views)
		obj = XTianqiSuits.signature_note_view(obj, gear_note_views)  # T778（2D 十二套招牌套）：替换原版旧套装备注为正式简练文案（西游档／关开关原样）
		obj = XXmasRewards.suit_note_view(obj)  # T800 R1：圣诞老人套装 2／4／6 件效果（掉落效果不在套装表里；启封档、非套装件原样）
		obj = XTianqiCardFix.gear_view(obj)  # T865：等级需求按实际、套装名用正式名（西游档／关开关原样）
		obj = XThreeGrowth.view(obj)  # 三法宝成长 R.syncItem：法宝说明条目（relicLines）、名字、说明
	obj = XLiuyingHelp.view(obj)  # 流萤 Sprite_ItemHelp.setItem 包装：10622／10623 说明按流萤当前进阶重写（L.refreshText）
	var type: int = {"item": 0, "weapon": 1, "armor": 2, "skill": 3}.get(kind, 0)
	if type == 3:
		obj = XSkillHelpFix.view(obj, cost_actor, cost_logic)  # T590：随机倍率写成实际区间、消耗按实扣链（只改显示）
	# 心钢／狂妄：H/U.helpView（XGrowthHelp）；原版里它重算 descParams，外层元素与战力包装的改动被冲掉（O-151 HELP_FIX 关时照原版）
	var growth := type == 2 and XGrowthHelp.target(obj)
	var rows := XGrowthHelp.rows(obj, type) if growth else desc_params(obj, type)
	# 屠苏／璇的技能：bindGrowth 的 setItem 包装（最外层）把技能换成浅拷贝再往里传，元素包装看 isSkill 为假，同 skill_copy
	var binding_copy := type == 3 and int(XTusuXuan.owner_of(int(obj.get("id", 0)))[0]) != 0
	# 心钢技能卡 H.skillHelpView 传的是深拷贝（XGrowthHelp.skill_view 标 skill_copy），同上
	binding_copy = binding_copy or bool(obj.get("skill_copy", false))
	# 流萤 10622／10623：原版流萤的 setItem 包装在元素包装之内，拿到的是元素包装的代理（不是 $dataSkills 本身），
	# 就把 descParams 换回 refreshText 重算的那份，元素包装删插的「伤害属性」行被冲掉（照原版：卡上留备注里的写法）
	var liuying := type == 3 and XLiuying.lb_skill(int(obj.get("id", 0)))
	if (not growth or XGrowthHelp.HELP_FIX) and not liuying:
		if elements:
			rows = _element_wrapper(obj, 0 if skill_copy or binding_copy else type, rows)
		if power and (type == 1 or type == 2) and XPower.ui_enabled():
			rows.insert(1, [POWER_PREFIX + XPower.format(XPower.equipment(obj).total), 18, POWER_COLOR, false, 0])
		# v0.41 特效排序在 RJO.HE.getDescParams 的 D 包装里，元素／穿透行（内层包装）已经插好；◆唯一 标记（v0.56，最外层）在排序之后
		if EFFECT_SORT_V041 and (type == 1 or type == 2) and not growth:
			sort_effects(obj, rows)
	if type != 3 and XCharacterHelp.target(obj):
		rows = XCharacterHelp.view(obj, rows, list_costs)  # 小猫一族的物品、法宝（认 <CodexCat:）与专属装备（4001、4577～4581、破限之心、云裳天衣）：characterHelpTarget 走 characterHelpView
		if type == 1 or type == 2:
			# characterHelpView 最外层（terminologyView 之后）：每行 D.text，再 D.equipmentRows 一次——白字属性前移、v0.41 特效按品质排序、◆唯一
			# （所以「效果：」行会排到「专属：」等作者行前面；chars-gaps1 照 character_gear_help_probe 补）
			for r in rows:
				r[0] = _terms(str(r[0]))
			if WHITE_STATS_FIRST:
				rows = equipment_rows(rows)
			if EFFECT_SORT_V041:
				sort_effects(obj, rows)
			unique_mark(obj, rows)
	if type == 3:
		rows = XYomiJingliu.help_rows(obj, rows)  # 镜流 Sprite_ItemHelp.setItem 包装：10194 卡尾的星魂行
		rows.append_array(XToji.help_rows(obj, scene_actor))  # 甚尔 Sprite_ItemHelp.setItem 包装：主技能卡尾两行熟练度（先并入，characterHelpView 再分组）
		# 专属角色技能（10122～10299）走 characterHelpView（XCharacterHelp），其余技能走 genericHelpView
		var keep_cost_for_cat := XTianqiSkillCategory.on() and not XTianqiSkillCategory.tag_parts(cost_actor if cost_actor != null else scene_actor, obj).is_empty()
		rows = XCharacterHelp.view(obj, rows, false if keep_cost_for_cat else list_costs) if XCharacterHelp.target(obj) else XCharacterHelp.now_growth(obj, _generic_view(obj, rows))
		rows.append_array(XBlackFlash.help_rows(obj, scene_actor))  # 黑闪 Sprite_ItemHelp.setItem 包装（在 characterHelpView 之内）：卡尾两行现况
		if not skill_copy:
			rows.append_array(XTianqiGrowth.help_rows(obj, scene_actor))
		XTianqiSkillText.scale_rows(cost_actor, obj, rows)  # T886：倍率写成当前等级算好的
	for r in rows:
		r[0] = _terms(str(r[0]))
	rows = XTianqiTierDvup.rows(rows, str(obj.get("note", "")))  # T939：启封的技能增伤写成凡技／玄技／天技
	# v0.18 starredHead：名字行（第一行、名字字号）前加星级，只给武器/防具
	var star := XQuality.stars(obj, kind)
	if star != "" and not rows.is_empty() and int(rows[0][1]) == NAME_SIZE and not str(rows[0][0]).begins_with(star):
		rows[0][0] = star + str(rows[0][0])
	if not for_detail and (type == 1 or type == 2) and XTianqiAffixText.robe_split_affixes(obj):
		var arows := XTianqiAffixText.help_card_affix_rows(obj)
		if not arows.is_empty():
			if not rows.is_empty():
				var last: Array = rows[rows.size() - 1].duplicate()
				last[3] = true
				rows[rows.size() - 1] = last
			rows.append_array(arows)
	return rows


static func kind_of(obj: Dictionary) -> String:
	if obj.has("kind"):
		return str(obj.kind)
	if obj.has("stypeId"):
		return "skill"
	if obj.has("wtypeId"):
		return "weapon"
	if obj.has("atypeId"):
		return "armor"
	return "item"


static func _quality(obj: Dictionary) -> int:
	var q = obj.get("meta", {}).get("quality", 0)
	return int(str(q).strip_edges()) if str(q).strip_edges().is_valid_int() else 0


## ItemQuality 的 normalcolor/namecolor：QualitiesColor[旧档]，西游 v0.15 起整表换成七档颜色（XQuality）
static func quality_color_text(obj: Dictionary) -> String:
	return XQuality.color_text(obj)


static func _num(v) -> String:
	var f := float(v)
	if is_equal_approx(f, roundf(f)):
		return str(int(roundf(f)))
	return str(f)


## RJO.HE.getDescParams（＋ItemQuality 品质行、备注插入行）
static func desc_params(obj: Dictionary, type: int) -> Array:
	var normal := quality_color_text(obj)
	var orb_color := XOrbs.orb_name_color(obj) if type == 0 else Color.TRANSPARENT
	var orb_rank := 0
	if orb_color.a > 0.0:
		orb_rank = int(XOrbs.spec_of(obj).rank)
	var name := str(obj.get("name", ""))
	var desc := XTianqiAffixText.desc_base_of(obj) if (type == 1 or type == 2) else str(obj.get("description", ""))
	if obj.has("_tq_note_says_all"):  # T949 深渊六式的书：逐行说明已经写全，description 那句是给货架和背包的，这里不重复
		desc = ""
	var rows := []
	var pos := [1, 2, 2, 2, 2]
	var name_color := "#" + orb_color.to_html(false) if orb_rank > 0 else normal
	rows.append([name, NAME_SIZE, name_color, name != "", 1])
	rows.append([desc, DESC_SIZE, normal, desc != "", null])
	var terms: Dictionary = XDB.system().get("terms", {})
	match type:
		0:
			if bool(obj.get("consumable", false)):
				rows.append(["消耗品", OTHER_SIZE, CONSUMABLE_COLOR, false, null])
			_prices(obj, rows)
			pos[2] = rows.size()
		1, 2:
			var params: Array = XTianqiGear.effective_params(obj) if not XYunshang.relic_item(obj) else XYunshang.relic_params(obj)  # 期四装备八项（T104）：关着同 obj.params
			if _fabao_merged(obj):
				params = _fabao_merged_params(obj, params)
			for i in range(params.size()):
				if params[i] != null and float(params[i]) != 0.0:
					var value := XXiyouNumber.large(float(params[i]))
					rows.append([str(XTianqiGearCard.param_names()[i]) + ":" + (_num(params[i]) if value == "" else value), OTHER_SIZE, PARAM_COLORS[i], false, null])
			rows[rows.size() - 1][3] = true
			pos[3] = rows.size()
			_prices(obj, rows)
			pos[2] = rows.size()
		3:
			var basic: Array = terms.get("basic", [])
			if int(obj.get("mpCost", 0)) > 0:
				rows.append([str(basic[4]) + "消耗：" + str(int(obj.mpCost)), OTHER_SIZE, MP_COLOR, false, null])
			if int(obj.get("tpCost", 0)) > 0:
				rows.append([str(basic[6]) + "消耗：" + str(int(obj.tpCost)), OTHER_SIZE, TP_COLOR, false, null])
			pos[4] = rows.size()
	for line in str(obj.get("note", "")).split("\n"):
		_extra_row(rows, pos, line.strip_edges(false, true), normal)
	if type == 2:  # 饿狼 G.describeRelic（getDescParams 包装）：备注末尾的 <CodexGarouHelp> 十行
		for line in XGarou.relic_help_lines(obj):
			_extra_row(rows, pos, line, normal)
	if type == 2 and XYunshang.relic_item(obj):
		_relic_rows(obj, rows, pos)
	if (type == 1 or type == 2) and XMagicWeapon.scale_active(obj):
		_apply_fabao_scale_rows(obj, rows)
	if FABAO_FEED_GRADE_T588 and (type == 1 or type == 2):
		_fabao_feed_row(obj, rows)
	# ItemQuality：<pos=AD text=品质：名称 size=18 color=normalcolor line=false align=0>
	_extra_row(rows, pos, "<pos=AD text=品质：%s size=18 color=normalcolor line=false align=0>" % XQuality.grade_name(obj), normal)
	# 西游 v0.15 Q.labelRows：所有「品质：」行换成七档名称，装备带标签（品质：不朽（传家宝））
	var label := "品质：" + XQuality.label(obj, ["item", "weapon", "armor", "skill"][type])
	if orb_rank > 0:
		label = "品阶：" + XOrbs.tier_name(orb_rank)
	elif type == 3:
		label = XWeakChallenge.quality_label(obj, label)  # 弱者挑战 getItemExtraDescParams2 包装：10357 写「品质：神话」
	var color_code := RegEx.create_from_string("(?i)\\\\c\\[\\d+\\]")
	for r in rows:
		var plain := color_code.sub(str(r[0]), "", true)
		if plain.begins_with("品质：") or plain.begins_with("品质:"):
			r[0] = label
			if orb_rank > 0:
				r[2] = name_color
	for r in rows:
		r[0] = _terms(str(r[0]))
	if WHITE_STATS_FIRST and (type == 1 or type == 2):
		rows = equipment_rows(rows)
	if type == 1 or type == 2:
		unique_mark(obj, rows)  # 跟到 v0.62.12：installUniqueEffectMarkRuntime（v0.56）getDescParams 包装，只改显示文字
	if XDemonCrown.is_gear(obj):  # 魔冠的 getDescParams 包装：小数取整（describe 在发放／重放时已做）
		XDemonCrown.desc_rows(obj, rows)
	return rows


# ---- installPanelLayoutV043Runtime（P.view） ----
const P43_SIZE := {"head": 17, "body": 18, "meta": 17, "small": 15, "gap": 4}
const P43_META_COLOR := "#e3eaf3"
const P43_TAG_COLOR := "#9fb3c8"
const P43_FLAVOR_COLOR := "#a9b4c2"
const P43_META := ["^(?:伤害属性|攻击属性)[：:]", "^(?:目标|对象)[：:]", "^(?:命中类型|命中)[：:]", "^(?:能否暴击|暴击)[：:]",
	"^(?:攻击次数|段数)[：:]", "^(?:冷却时间|冷却|准备时间)[：:]", "^(?:消耗|.{1,4}消耗)[：:]", "^(?:武器限制)[：:]",
	"^(?:纯粹伤害)[：:]", "^分类[：:]"]
const P43_COND := "^(?:装备类型|武器类型|防具类型|装备位置|装备限制|等级需求|专属角色|使用角色|武器限制)[：:]"
const P43_DROP := "^(?:纯粹伤害[：:]否|(?:武器|装备)限制[：:]无)$"
const P43_ESC := "(?i)(?:\\\\|\u001b)c\\[\\d+\\]"


static func _p43_plain(t) -> String:
	return _js_trim(_rx(P43_ESC).sub(str(t) if t != null else "", "", true))


## String.prototype.trim：连全角空格 U+3000、不换行空格等一起去掉
static func _js_trim(t: String) -> String:
	return _rx("^[\\s\u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]+|[\\s\u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]+$").sub(t, "", true)


static func _p43_lead(t: String) -> String:
	var m := _rx("(?i)^(?:(?:\\\\|\u001b)c\\[\\d+\\])+").search(t)
	return m.get_string() if m != null else ""


static func _p43_rgb(c) -> int:
	var s := str(c if c != null else "").replace(" ", "")
	var m := RegEx.create_from_string("(?i)^rgba?\\((\\d+),(\\d+),(\\d+)").search(s)
	if m != null:
		return (int(m.get_string(1)) << 16) + (int(m.get_string(2)) << 8) + int(m.get_string(3))
	m = RegEx.create_from_string("(?i)^#([0-9a-f]{3}|[0-9a-f]{6})$").search(s)
	if m == null:
		return 0xffffff
	var h := m.get_string(1)
	if h.length() == 3:
		h = h[0] + h[0] + h[1] + h[1] + h[2] + h[2]
	return h.hex_to_int()


## tidy：去掉通用的「防御按攻防比例结算」，行首标签的半角冒号换全角
static func _p43_tidy(t) -> String:
	var s := _rx("[；;，,]?\\s*防御按攻防比例结算").sub(str(t) if t != null else "", "", true)
	return _rx("^((?:(?:\\\\|\u001b)c\\[\\d+\\])*[^：:\\s\\\\\u001b]{1,8}):").sub(s, "$1：")


## units：全角（码位 > 0x2e80）算 1，其余 0.56
static func _p43_units(t: String) -> float:
	var s := _rx("(?i)(?:\\\\|\u001b)(?:col|rgb|lock)\\[\\d+\\]").sub(_p43_plain(t), "", true)
	var n := 0.0
	for i in s.length():
		n += 1.0 if s.unicode_at(i) > 0x2e80 else 0.56
	return n


static func _p43_row(text: String, size: int, color, align := 0) -> Array:
	return [text, size, color if color != null and str(color) != "" else "#ffffff", false, align]


static func _p43_pairs(fields: Array, size: int, color: String, width: float) -> Array:
	var mx := floorf((width / 2.0 - 10.0) / size)
	var out := []
	var i := 0
	while i < fields.size():
		var a: String = fields[i]
		if i + 1 < fields.size() and _p43_units(a) <= mx and _p43_units(fields[i + 1]) <= mx:
			out.append(_p43_row(a + "\\col[50]" + str(fields[i + 1]), size, color))
			i += 2
		else:
			out.append(_p43_row(a, size, color))
			i += 1
	return out


static func _p43_meta_rank(t: String) -> int:
	if XTianqiResist.kinds_on() and _re("^伤害类型[：:]", t):  # T889 给启封卡表头加的一行，跟在「目标」后面自己占一格；西游档有两招原文带这行，照旧不认
		return 1
	for i in P43_META.size():
		if _rx(P43_META[i]).search(t) != null:
			return i
	return -1


static func _p43_body_rank(t: String) -> int:
	if _re("^(?:基础)?伤害[：:]", t) or (_legacy_note_fix_on() and _re("^伤害公式[：:]", t)):
		return 0
	if _re("^(?:条件|限制|代价|时点)[：:]", t):
		return 2
	if _re("^成长[：:]", t):
		return 3
	return 1


## P.view(item, width)：rows 是已经过各层包装的说明行（相当于 characterHelpView 之后的 descParams）
static func panel_view(obj: Dictionary, rows: Array, width: float) -> Array:
	var kind := kind_of(obj)
	var gear := kind == "weapon" or kind == "armor"
	width = maxf(200.0, width)
	var names: Array = XTianqiGearCard.param_names()
	var title = null
	var quality = null
	var tags := []
	var params := []
	var meta := []
	var body := []
	var cond := []
	var flavor := []
	var price := []
	var desc := XTianqiAffixText.desc_base_of(obj) if gear else str(obj.get("description", ""))
	var esc_re := _rx(P43_ESC)
	for index in rows.size():
		var src = rows[index]
		if not src is Array:
			continue
		var raw := _p43_tidy(src[0])
		var t := _p43_plain(raw)
		if index == 0:
			title = _p43_row(str(src[0]) if src[0] != null else "", NAME_SIZE, src[2], 1)
			continue
		if t == "":
			continue
		if str(src[0]) == desc or (index == 1 and src[1] != null and int(src[1]) == DESC_SIZE):
			var lines := Array(str(src[0]).replace("\r\n", "\n").split("\n")).map(func(x): return _js_trim(str(x))).filter(func(x): return x != "")
			if lines.size() > 1 and str(lines[0]).length() <= 8 and _rx("[。，！？,.!?：:]").search(lines[0]) == null:
				tags.append(lines.pop_front())
			if not lines.is_empty():
				flavor.append(_p43_row("\n".join(lines), P43_SIZE.small, P43_FLAVOR_COLOR))
			continue
		if _re("^(?:品质|品阶)[：:]", t):
			quality = src
			continue
		if _re("^(?:购买价格|出售价格|无法出售)", t):
			price.append(t)
			continue
		if t == "消耗品":
			tags.append(t)
			continue
		if _re(P43_DROP, t):
			continue
		if gear:
			var p := _rx("^(.+?)[：:]\\s*(-?\\d+(?:\\.\\d+)?)$").search(t)
			if p != null and _p43_lead(str(src[0])) == "" and names.has(p.get_string(1)) and src[1] != null and int(src[1]) <= OTHER_SIZE:
				params.append({"name": p.get_string(1), "value": p.get_string(2), "color": src[2]})
				continue
			if _re(P43_COND, t):
				cond.append(t)
				continue
		else:
			var parts: Array = Array(RegEx.create_from_string("[；;](?=[^；;]{1,6}[：:])").sub(t, "\u0001", true).split("\u0001"))
			var ranks := parts.map(func(x): return _p43_meta_rank(x))
			if ranks.all(func(r): return r >= 0):
				for k in parts.size():
					meta.append({"text": parts[k], "rank": ranks[k], "at": index * 10 + k})
				continue
		var head := _p43_lead(raw)
		var single := head + esc_re.sub(raw.substr(head.length()), "", true)
		body.append({"row": _p43_row(single, P43_SIZE.body, src[2], int(src[4]) if src[4] != null else 0), "rank": 1 if gear else _p43_body_rank(t), "at": index, "text": t})
	if meta.any(func(m): return _re("^消耗[：:]", m.text)):
		meta = meta.filter(func(m): return not _re("^.{1,4}消耗[：:]\\s*\\d+$", m.text) or _re("^消耗", m.text))
	if not params.is_empty():
		body = body.filter(func(b): return not _re("^基础[：:]", b.text))
	var by := func(a, b): return a.rank < b.rank or (a.rank == b.rank and a.at < b.at)
	meta.sort_custom(by)
	if kind == "skill" and XTianqiSkillCategory.on():
		meta = XTianqiSkillCategory.compress_skill_meta(meta, obj, cost_actor if cost_actor != null else scene_actor)
	body.sort_custom(by)
	var blocks := []
	var head_block := []
	if title != null:
		head_block.append(title)
	if quality != null or not tags.is_empty():
		var label := (_p43_plain(quality[0]) if quality != null else "") + (("　" if quality != null else "") + "·".join(tags) if not tags.is_empty() else "")
		head_block.append(_p43_row(label, P43_SIZE.head, quality[2] if quality != null else P43_TAG_COLOR))
	blocks.append(head_block)
	var grid := []
	var cell := func(p): return "\\rgb[%d]%s：%s" % [_p43_rgb(p.color), p.name, p.value]
	for i in range(0, params.size(), 2):
		grid.append(_p43_row(cell.call(params[i]) + ("\\col[50]" + cell.call(params[i + 1]) if i + 1 < params.size() else ""), P43_SIZE.body, params[i].color))
	blocks.append(grid)
	blocks.append(_p43_pairs(meta.map(func(m): return m.text), P43_SIZE.meta, P43_META_COLOR, width))
	blocks.append(body.map(func(b): return b.row))
	blocks.append(_p43_pairs(cond, P43_SIZE.meta, P43_META_COLOR, width))
	blocks.append(flavor)
	blocks.append(_p43_pairs(price, P43_SIZE.small, PRICE_COLOR, width) if not price.is_empty() else [])
	var out := []
	for b in blocks:
		if b.is_empty():
			continue
		if not out.is_empty():
			out.append([" ", P43_SIZE.gap, "#000000", false, 0])
		out.append_array(b)
	for r in out:
		if str(r[0]) != " " and int(r[4]) == 0:
			var h := _p43_lead(str(r[0]))
			r[0] = h + "\\lock[1]" + str(r[0]).substr(h.length())
	return out


# ---- installUniqueEffectMarkRuntime（v0.56，CodexUnique）：备注 <KyoUnique: 特效名> 的特效行前加「◆唯一 」 ----
const UNIQUE_MARK := "◆唯一 "
static var _unique_global = null
## 算 _unique_global 时的武器、防具表；换档（西游档／天启篇）重读表后对象变了就重算（T562 P2-2：天启篇的标签取新名）
static var _unique_src := []


static func _unique_tags(note: String) -> Array:
	var out := []
	for m in RegEx.create_from_string("(?i)<KyoUnique\\s*:\\s*([^>\\r\\n]+)>").search_all(note):
		var k := m.get_string(1).strip_edges()
		if k != "" and not out.has(k):
			out.append(k)
	return out


## U.globalKeys：只取数据库原型（武器、防具）的标签，长的在前
static func unique_global_keys() -> Array:
	var src := [XDB.table("Weapons"), XDB.table("Armors")]
	if _unique_global == null or _unique_src.size() != 2 or not is_same(_unique_src[0], src[0]) or not is_same(_unique_src[1], src[1]):
		_unique_src = src
		var keys := []
		for t in ["Weapons", "Armors"]:
			for d in XDB.table(t):
				if d is Dictionary:
					for k in _unique_tags(str(d.get("note", ""))):
						if not keys.has(k):
							keys.append(k)
		keys.sort_custom(func(a, b): return a.length() > b.length())
		_unique_global = keys
	return _unique_global


static func _unique_canon(t: String) -> String:
	return _rx("全伤(?:害)?").sub(t, "全属性伤害", true)


## U.keysOf：本件备注＋原型备注的标签；独立实例另认备注里出现的全局键；数据库已撤的不算
static func unique_keys(obj: Dictionary) -> Array:
	var keys := _unique_tags(str(obj.get("note", "")))
	var base_id := int(obj.get("base", 0))
	if base_id > 0:
		var base := XDB.rec("Weapons" if kind_of(obj) == "weapon" else "Armors", base_id)
		if base != obj:
			for k in _unique_tags(str(base.get("note", ""))):
				if not keys.has(k):
					keys.append(k)
		var note := _unique_canon(str(obj.get("note", "")))
		for k in unique_global_keys():
			if note.contains(_unique_canon(k)) and not keys.has(k):
				keys.append(k)
	var live := unique_global_keys()
	return keys.filter(func(k): return live.has(k))


static func unique_mark(obj: Dictionary, rows: Array) -> void:
	var keys := unique_keys(obj)
	if keys.is_empty():
		return
	var color := _rx("^(?:(?:\\\\|\u001b)c\\[\\d+\\])+")
	var effect := _rx("^(?:混沌神话特效|神话特效|太古特效|mod特效|Mod特效|特效|效果|光环|连击|符石|被动|技能|套装(?:\\(\\d+\\))?)(?:[:：]|[（(])")
	for r in rows:
		var text := str(r[0]) if r[0] != null else ""
		if text == "" or text.contains(UNIQUE_MARK) or text == str(obj.get("name", "")) or text == str(obj.get("description", "")):
			continue
		var stripped := text.lstrip(" \t")
		var cm := color.search(stripped)
		var head := cm.get_string() if cm != null else ""
		if effect.search(stripped.substr(head.length()).strip_edges()) == null:
			continue
		for k in keys:
			if _unique_canon(text).contains(_unique_canon(k)):
				var lead := text.substr(0, text.length() - stripped.length())
				var body := _rx("^([^：:\\s\\\\\u001b]{1,8}):").sub(stripped.substr(head.length()), "$1：")
				r[0] = lead + head + UNIQUE_MARK + body
				break


static var _white_stat_re: RegEx
static var _blue_head_re: RegEx
static var _color_code_re: RegEx

## v0.36 D.equipmentRows：白字属性（行内没有 \c[1-9]、行颜色空或纯白，名字是基础属性类）按原顺序提到
## 第一条以 \c[1] 开头的「特效／效果／成长：」前面；没有蓝字特效或没有白字属性就原样。只动顺序，不增删行。
static func equipment_rows(rows: Array) -> Array:
	if _white_stat_re == null:
		_white_stat_re = RegEx.create_from_string("^(?:最大生命值|最大魔法值|生命值|魔法值|物理攻击力?|魔法攻击力?|攻击力|防御力|魔法防御|敏捷|幸运|命中率?|暴击(?:率|伤害)?|反击率?|闪避率?|魔法闪避率?|攻击速度|全属性(?:伤害)?|全闪避|暴击闪避率?|魔法反射率?|魔法反击率?|物理魔法闪避|爆闪|爆伤|攻击次数|(?:物|魔|火|冰|雷|暗|光|水|土|风|毒)伤|每级全属性|进化后每级全属性)[：:＋+－\\-\\d、， ,/]")
		_blue_head_re = RegEx.create_from_string("(?i)^\\\\c\\[1\\](?:特效|效果|成长)[：:]")
		_color_code_re = RegEx.create_from_string("(?i)\\\\c\\[\\d+\\]")
	var any_color := _rx("(?i)\\\\c\\[[1-9]\\d*\\]")
	var stats := []
	var kept := []
	var first := -1
	for r in rows:
		var raw := str(r[0])
		var plain := _color_code_re.sub(raw, "", true)
		var color := str(r[2]).replace(" ", "").replace("\t", "").to_lower() if r.size() > 2 and r[2] != null else ""
		var white := any_color.search(raw) == null and (color == "" or color in ["#fff", "#ffffff", "white", "rgba(255,255,255)", "rgba(255,255,255,1)", "rgb(255,255,255)", "rgb(255,255,255,1)"])  # 原版正则 rgba?\(255,255,255(?:,1)?\) 也认 rgb(…,1)（审查 50 乙档注）
		if white and _white_stat_re.search(plain) != null:
			stats.append(r)
			continue
		if first < 0 and _blue_head_re.search(raw) != null:
			first = kept.size()
		kept.append(r)
	if first < 0 or stats.is_empty():
		return rows
	var out := kept.slice(0, first)
	out.append_array(stats)
	out.append_array(kept.slice(first))
	return out


## installEquipmentDetailV041Runtime 的 CodexDisplay.equipmentRows 包装（跟到 v0.62.12）：装备的特效行按品质从高到低排，
## 只换特效所在的那几个位置（名字、基础属性、条件、价格不动）。特效行＝去色码、空白与冒号后以「混沌神话／混沌／神话／太古／mod特效」
## 或「特效／效果／成长」开头，或行内有 \c[1-9]。品质：备注里这一行（<pos=… text=…>）前最近的 <quality:N> 的 rank（XSafeSell.rank），
## 不是备注带来的行按模板（originalBaseItemId／baseItemId／id）的品质；混沌（神话）特效 111、神话特效 110、mod特效 93、太古特效 91。
## 同品质照原顺序。另去掉 v0.41 旧存档里留的「效果：持有…时，造成的技能伤害＋」「效果：持武增伤作用于」说明行。
static var EFFECT_SORT_V041 := true


static func _plain41(t) -> String:
	var t2 := _rx("(?i)(?:\\\\|\u001b)c\\[\\d+\\]").sub(_terms(str(t)), "", true)
	return _rx("[\\s:：]").sub(t2, "", true)


## 云裳天衣（7920～7935）：setItem 前原版 refreshYunshangText 把备注里的 <pos=APs …> 行挪到末尾（其余行在前，<quality:N> 也就在说明行之前），
## 所以 v0.41 排序给说明行查到的是天衣自身品质、与模板同档，「效果：」行不前移（chars-gaps1，character_gear_help_probe 7935 对出）。
## 重制天衣实例照模板建、不另刷说明，只在排序取品质时照这个顺序读。
static func _sort_note(obj: Dictionary) -> String:
	var note := str(obj.get("note", ""))
	var id := int(obj.get("base", obj.get("id", 0)))
	if not (obj.has("atypeId") or str(obj.get("kind", "")) == "armor") or id < 7920 or id > 7935:
		return note
	var lines := Array(note.replace("\r\n", "\n").split("\n"))
	var aps := lines.filter(func(x): return str(x).begins_with("<pos=APs "))
	return "\n".join(lines.filter(func(x): return not str(x).begins_with("<pos=APs ")) + aps)


static func sort_effects(obj: Dictionary, rows: Array) -> void:
	var drop := RegEx.create_from_string("^效果：(?:持有.+时，造成的技能伤害[＋+]|持武增伤作用于)")
	for i in range(rows.size() - 1, -1, -1):
		if drop.search(str(rows[i][0])) != null:
			rows.remove_at(i)
	var source := {}
	var q := 0
	var re := _rx("(?i)<quality:\\s*(\\d+)>|<pos=\\S+\\s+text=([\\s\\S]*?)\\s+size=")
	for m in re.search_all(_sort_note(obj)):
		if m.get_string(1) != "":
			q = int(m.get_string(1))
		else:
			source[_plain41(m.get_string(2))] = XSafeSell.rank(q)
	var table := "Weapons" if obj.has("wtypeId") else "Armors"
	var base_id := int(obj.get("originalBaseItemId", obj.get("baseItemId", obj.get("base", obj.get("id", 0)))))
	var b := XDB.rec(table, base_id)
	var base_rank := XSafeSell.rank(XQuality.legacy(b)) if not b.is_empty() else 0
	var kind_re := _rx("(?i)^(?:混沌神话|混沌|神话|太古|mod)特效|^(?:特效|效果|成长)")
	var blue_re := _rx("(?i)(?:\\\\|\u001b)c\\[[1-9]\\d*\\]")
	var at := []
	var effects := []
	for n in rows.size():
		var text := _plain41(str(rows[n][0]).replace(UNIQUE_MARK, ""))
		if kind_re.search(text) == null and blue_re.search(str(rows[n][0])) == null:
			continue
		var rank: int = source.get(text, base_rank)
		if RegEx.create_from_string("^混沌(?:神话)?特效").search(text) != null:
			rank = 111
		elif text.begins_with("神话特效"):
			rank = 110
		elif RegEx.create_from_string("(?i)^mod特效").search(text) != null:
			rank = 93
		elif text.begins_with("太古特效"):
			rank = 91
		at.append(n)
		effects.append([rows[n], rank, n])
	effects.sort_custom(func(x, y): return x[1] > y[1] or (x[1] == y[1] and x[2] < y[2]))
	for k in at.size():
		rows[at[k]] = effects[k][0]


## 云裳 getDescParams 包装：织神天梭在「等级需求：1」后面（没有就在 APs 位置）插等级与法宝经验两行
static func _relic_rows(obj: Dictionary, rows: Array, pos: Array) -> void:
	var raw_lv := int(XMagicWeapon.level_of(obj))
	var eff_lv := int(XMagicWeapon.effective_level(obj))
	var top := int(XMagicWeapon.max_level(obj))
	var xp := int(XMagicWeapon.exp_of(obj))
	var at := rows.find_custom(func(r): return str(r[0]) == "等级需求：1")
	at = at + 1 if at >= 0 else int(pos[3])
	var keep_tag := "（保留%d级）" % mini(raw_lv, int(XMagicWeapon.top_level(obj))) if XMagicWeapon.scale_active(obj) and raw_lv > eff_lv else ""
	var lines := ["当前等级：%d / %d%s" % [eff_lv, top, keep_tag], "法宝经验：%d" % xp + ("（已满级）" if raw_lv >= top else " / %d" % int(XMagicWeapon.next_level_exp(obj)))]
	var brief := FABAO_BRIEF_T588 and XMagicWeapon.scale_active(obj)
	if brief and raw_lv >= top:
		lines[1] = "法宝经验：%d" % xp
	for i in lines.size():
		rows.insert(at + i, [lines[i], OTHER_SIZE, "rgba(255,255,255,1)", false, 0])
	if brief:
		rows[at] = _fabao_level_row(obj)


const FABAO_STAT_NAMES := ["生命", "魔法", "物攻", "物防", "魔攻", "魔防", "敏捷", "幸运"]
static var _fabao_stale_re: RegEx
static var _fabao_kirin_re: RegEx


static func _fabao_signed(v: float) -> String:
	return ("+" if v >= 0 else "") + XXiyouNumber.integer(v)


static func _fabao_format_stats(vals: Array) -> String:
	var ints := []
	for i in range(8):
		ints.append(XXiyouNumber.display_int(roundf(float(vals[i]))))
	var groups := {}
	var order := []
	var nonzero := 0
	for i in range(8):
		var v: float = ints[i]
		if v == 0:
			continue
		nonzero += 1
		if not groups.has(v):
			groups[v] = []
			order.append(v)
		groups[v].append(i)
	if nonzero == 0:
		return ""
	if nonzero == 8 and order.size() == 1:
		return "全属性" + _fabao_signed(float(order[0]))
	if nonzero == 8:
		var common_v := 0.0
		var common_n := 0
		for v in order:
			if (groups[v] as Array).size() > common_n:
				common_n = (groups[v] as Array).size()
				common_v = float(v)
		if common_n >= 5:
			var parts := []
			for v in order:
				if float(v) == common_v:
					continue
				var names := (groups[v] as Array).map(func(idx): return FABAO_STAT_NAMES[int(idx)])
				parts.append("/".join(PackedStringArray(names)) + _fabao_signed(float(v)))
			parts.append("其余全属性" + _fabao_signed(common_v))
			return "；".join(PackedStringArray(parts))
	var parts := []
	for v in order:
		var names := (groups[v] as Array).map(func(idx): return FABAO_STAT_NAMES[int(idx)])
		parts.append("/".join(PackedStringArray(names)) + _fabao_signed(float(v)))
	return "；".join(PackedStringArray(parts))


## T588（Kyo 11-28「没必要写满级的信息，只需要写法宝等级: a/b，属性也不要重复写」）：西游档法宝说明卡
## - 原来的两行绿字（法宝当前累计／满级累计）换成一行绿字「法宝等级：当前/本层上限」＋一行当前加成（白字，T595 起默认不写）；
## - 织神天梭顶部八项已含成长，不再另写加成行；它和破限之心原有的「当前等级」行换成同一行写法，不另加；
## - 「等级上限：99」「（已满级）」「（保留 N 级）」「（60级进化后加成翻倍）」不再显示。
## 只动西游档（这几处都在 scale_active／not XTianqi.active 之内）。回退 FABAO_BRIEF_T588 = false。
static var FABAO_BRIEF_T588 := true
## T588 追加（Kyo「吞噬升级的时候，显示最低要求装备品级」）：西游档法宝卡写当前这一级吞噬升级的最低装备品级，
## 门槛读喂入判定用的 XFabaoFeed.min_grade，名字、颜色用游戏现有七档品质；到本层上限时不写。回退 FABAO_FEED_GRADE_T588 = false。
static var FABAO_FEED_GRADE_T588 := true
## T595（Kyo 11-28 事项 101「也去掉」）：西游档法宝卡不再写「法宝加成：当前值」行。回退 FABAO_NO_BONUS_ROW_T595 = false。
static var FABAO_NO_BONUS_ROW_T595 := true
const FABAO_LEVEL_HEAD := "法宝等级："
const FABAO_LEVEL_COLOR := "rgba(128,255,28,1)"  # 绿；不用 \c 码，免得被 sort_effects 当特效行挪走、和加成行拆开
const FABAO_FEED_HEAD := "吞噬升级最低装备品级："
const FABAO_OVER_CAP_HINT := "超出本层上限的等级会在推进楼层后恢复生效"


## 法宝实例自带平加（补天石等强化、原件基础属性）时，成长并进顶部八项、不另写「法宝加成」，同一项只出现一次（核查 P2-1）。
## 没有平加的法宝顶部不并成长（「法宝加成」行见 FABAO_NO_BONUS_ROW_T595）。织神天梭本来就走 relic_params，不在这里。
static func _fabao_merged(obj: Dictionary) -> bool:
	if not FABAO_BRIEF_T588 or XYunshang.relic_item(obj) or not XMagicWeapon.scale_active(obj):
		return false
	var nonzero := func(v): return v != null and float(v) != 0.0
	return (obj.get("params", []) as Array).any(nonzero) and XActor.magic_per_level(obj).any(nonzero)


static func _fabao_merged_params(obj: Dictionary, params: Array) -> Array:
	var out := []
	for i in params.size():
		out.append((float(params[i]) if params[i] != null else 0.0) + roundf(XActor.magic_param(obj, i)))
	return out


## 存档里的等级被本层上限压住时写一句（核查 P3-2）；顶到数据上限（99）的不写
static func _fabao_over_cap(obj: Dictionary) -> bool:
	return XMagicWeapon.level_of(obj) > XMagicWeapon.effective_level(obj) and XMagicWeapon.max_level(obj) < XMagicWeapon.top_level(obj)


## 「法宝等级」行连同后面的加成、经验行之后的位置；没有等级行返回 -1
static func _fabao_block_end(rows: Array) -> int:
	for i in rows.size():
		if not plain(str(rows[i][0])).begins_with(FABAO_LEVEL_HEAD):
			continue
		var at := i + 1
		while at < rows.size():
			var p := str(plain(str(rows[at][0])))
			if not (p.begins_with("法宝加成：") or p.begins_with("法宝经验：") or p.begins_with("经验：")):
				break
			at += 1
		return at
	return -1


static func _fabao_level_row(obj: Dictionary) -> Array:
	return ["%s%d/%d" % [FABAO_LEVEL_HEAD, int(XMagicWeapon.effective_level(obj)), int(XMagicWeapon.max_level(obj))], 18, FABAO_LEVEL_COLOR, false, 0]


## 物品页打开法宝操作菜单（「喂入」那几行在这里）时右侧信息窗底部写的两行：法宝等级与吞噬升级最低品级。不写的情形同说明卡，返回空
static func fabao_feed_lines(obj: Dictionary) -> Array:
	if not FABAO_FEED_GRADE_T588:
		return []
	var only := []
	_fabao_feed_row(obj, only)
	if only.is_empty():
		return []
	return ([_fabao_level_row(obj)] if FABAO_BRIEF_T588 else []) + only


## 紧跟在「法宝等级」行（及其加成行）后面；没有等级行的法宝插在价格行前
static func _fabao_feed_row(obj: Dictionary, rows: Array) -> void:
	var s := XState.current
	if s == null or XTianqi.active(s) or not XFabaoFeed.ENABLED or not XMagicWeapon.is_magic(obj):
		return
	if XMagicWeapon.level_of(obj) >= XMagicWeapon.max_level(obj):
		return
	var grade := XFabaoFeed.min_grade(XMagicWeapon.level_of(obj))
	var cfg := XQuality.config()
	var at := _fabao_block_end(rows)
	if at < 0:
		at = rows.size()
		for i in range(2, rows.size()):
			if _re("^(?:购买价格|出售价格|无法出售)", plain(str(rows[i][0]))):
				at = i
				break
	rows.insert(at, [FABAO_FEED_HEAD + str(cfg.names[grade]), 18, str(cfg.colors[grade]), false, 0])


## 西游档法宝 99→888 折算（T468，仅显示层、不改写装备实例备注）：
## 隐藏备注／模块中未折算的静态每级成长误导行，按 XActor.magic_param 实算插入「当前法宝加成」与「满级（99级）总加成」。
static func _apply_fabao_scale_rows(obj: Dictionary, rows: Array) -> void:
	var per := XActor.magic_per_level(obj)
	var has_growth := false
	for v in per:
		if float(v) != 0.0:
			has_growth = true
			break
	if not has_growth:
		return
	if _fabao_stale_re == null:
		_fabao_stale_re = RegEx.create_from_string("^(?:(?:特效|效果)[：:]\\s*法宝每(?:级|升一级)|法宝每级(?:提上|[：:])|每级(?:成长|全属性)?[：:＋+]|进化后每级全属性)")
		_fabao_kirin_re = RegEx.create_from_string("^麒麟\\(可如法宝一样升级，每级.*\\)$")
	var raw_lv := int(XMagicWeapon.level_of(obj))
	var eff_lv := int(XMagicWeapon.effective_level(obj))
	var cap_lv := int(XMagicWeapon.max_level(obj))
	var top_lv := int(XMagicWeapon.top_level(obj))
	var insert_at := -1
	var kept := []
	var level_end := -1
	var has_level_row := FABAO_BRIEF_T588 and XYunshang.relic_item(obj)  # 织神天梭的等级行由 _relic_rows 写，顶部八项已含成长
	for idx in rows.size():
		var r: Array = rows[idx]
		if idx < 2:
			kept.append(r)
			continue
		var p := plain(str(r[0])).strip_edges()
		if p.contains("法宝形态：") and p.contains("等级上限：888"):
			var nr := r.duplicate()
			nr[0] = str(r[0]).replace("等级上限：888", "等级上限：%d" % top_lv)
			if FABAO_BRIEF_T588:
				nr[0] = str(r[0]).replace("；等级上限：888", "")
			kept.append(nr)
			continue
		if p.begins_with("当前等级：") and p.contains(" / 888；经验："):
			var nr := r.duplicate()
			var src := str(r[0])
			var tail := src.substr(src.find("；经验："))
			var keep_tag := "（保留%d级）" % mini(raw_lv, top_lv) if raw_lv > eff_lv else ""
			nr[0] = "当前等级：%d / %d%s%s" % [eff_lv, cap_lv, keep_tag, tail]
			if FABAO_BRIEF_T588:
				kept.append(_fabao_level_row(obj))
				nr[0] = tail.trim_prefix("；")  # 经验照旧单独一行
				has_level_row = true
			kept.append(nr)
			if has_level_row:
				level_end = kept.size()  # 加成行跟在经验行后面
			continue
		if FABAO_BRIEF_T588 and p.begins_with("进化：") and not XThreeGrowth.spec_of(obj).is_empty() and p.contains("级时进化为"):
			var nr := r.duplicate()
			nr[0] = str(r[0]).replace("，获得", "，每级成长翻倍，并获得")  # 只改显示，不改实例备注（核查 P3-1）
			kept.append(nr)
			continue
		if _fabao_kirin_re.search(p) != null:
			var nr := r.duplicate()
			nr[0] = "\\c[1]麒麟（可如法宝一样升级）"
			kept.append(nr)
			if insert_at < 0:
				insert_at = kept.size()
			continue
		if _fabao_stale_re.search(p) != null:
			if insert_at < 0:
				insert_at = kept.size()
			continue
		kept.append(r)
	if level_end >= 0:
		insert_at = level_end
	if insert_at < 0:
		insert_at = kept.size()
		for idx in range(2, kept.size()):
			var p := plain(str(kept[idx][0])).strip_edges()
			if p.begins_with("购买价格：") or p.begins_with("出售价格：") or p.begins_with("无法出售"):
				insert_at = idx
				break
	var cur_vals := []
	var full_vals := []
	for i in range(8):
		cur_vals.append(XActor.magic_param(obj, i))
		full_vals.append(XMagicWeapon.scaled_growth(obj, float(per[i]), float(top_lv)))
	var cur_text := _fabao_format_stats(cur_vals)
	var full_text := _fabao_format_stats(full_vals)
	var is_three := not XThreeGrowth.spec_of(obj).is_empty() and (not obj.has("kind") or str(obj.get("kind", "")) == "armor")
	var evo_hint := "（60级进化后加成翻倍）" if is_three and not XThreeGrowth.is_evolved(obj) else ""
	var add := []
	if FABAO_BRIEF_T588:
		if not XYunshang.relic_item(obj):
			var brief_rows := []
			if not has_level_row:
				brief_rows.append(_fabao_level_row(obj))
			if not FABAO_NO_BONUS_ROW_T595 and cur_text != "" and not _fabao_merged(obj):
				brief_rows.append(["法宝加成：" + cur_text, 18, "rgba(255,255,255,1)", false, 0])
			for k in brief_rows.size():
				kept.insert(insert_at + k, brief_rows[k])
	elif eff_lv < top_lv:
		var lv_txt := ""
		if cap_lv > 0 and cap_lv < top_lv:
			lv_txt = "Lv.%d/本层上限%d" % [eff_lv, cap_lv] if raw_lv <= cap_lv else "Lv.%d/本层上限%d，保留%d级" % [eff_lv, cap_lv, mini(raw_lv, top_lv)]
		else:
			lv_txt = "Lv.%d/%d" % [eff_lv, top_lv]
		if cur_text != "":
			add.append("\\c[3]加成：法宝当前（%s）累计 %s" % [lv_txt, cur_text])
		if full_text != "":
			add.append("\\c[3]满级（%d级）累计 %s%s" % [top_lv, full_text, evo_hint])
	else:
		if cur_text != "":
			add.append("\\c[3]加成：法宝满级（Lv.%d/%d）累计 %s%s" % [eff_lv, top_lv, cur_text, evo_hint])
	for k in add.size():
		kept.insert(insert_at + k, [add[k], 18, "rgba(255,255,255,1)", false, 0])
	if FABAO_BRIEF_T588 and _fabao_over_cap(obj):
		var end := _fabao_block_end(kept)
		if end >= 0:
			kept.insert(end, [FABAO_OVER_CAP_HINT, 18, "rgba(255,255,255,1)", false, 0])
	rows.clear()
	rows.append_array(kept)


static func _prices(obj: Dictionary, rows: Array) -> void:
	if XXmasGear.sell_allowed(obj):
		rows.append(["出售价格：锻造锤×%d" % XXmasGear.sell_hammers(obj), OTHER_SIZE, PRICE_COLOR, false, null])
		return
	var price := float(obj.get("price", 0))
	if price > 0:
		if XFleeSpirit.hide_buy_price(obj):
			rows.append(["出售价格：" + XXiyouNumber.integer(XItemMarks.selling_price(obj)), OTHER_SIZE, PRICE_COLOR, false, null])  # T787：买不到，不显示购买价
			return
		rows.append(["购买价格：" + XXiyouNumber.integer(int(roundf(price))), OTHER_SIZE, PRICE_COLOR, false, null])
		var sell := XItemMarks.selling_price(obj) if REAL_SELL_PRICE else int(roundf(price / 2.0))
		rows.append(["出售价格：" + XXiyouNumber.integer(sell), OTHER_SIZE, PRICE_COLOR, false, null])
	else:
		rows.append(["无法出售给普通商店", OTHER_SIZE, PRICE_COLOR, false, null])


static var _pos_re: RegEx
static var _pos_no_size_re: RegEx
## T770：容错原版 <pos=...> 备注行漏写 size=（如西游档五河琴里 10056 聚合炮），并把「伤害公式：」归入公式组（如西游档 7327）。
## 仅在非天启篇生效（not XTianqi.active），天启篇说明卡零改动。回退：LEGACY_NOTE_FIX = false。
static var LEGACY_NOTE_FIX := true


static func _legacy_note_fix_on() -> bool:
	return LEGACY_NOTE_FIX and not XTianqi.active(XState.current)


## RJO.HE.processExtraDescParams：插在当时的位置（位置数组不随插入更新，所以同位置后插的在前）
static func _extra_row(rows: Array, pos: Array, line: String, normal: String) -> void:
	if _pos_re == null:
		_pos_re = RegEx.create_from_string("(?i)<pos=(.+) text=(.+) size=(.+) color=(.+) line=(true|false) align=(0|1|2)>")
	var m := _pos_re.search(line)
	var size := ""
	var color := ""
	var line_flag := ""
	var align_str := ""
	if m != null:
		size = m.get_string(3)
		color = m.get_string(4)
		line_flag = m.get_string(5)
		align_str = m.get_string(6)
	elif _legacy_note_fix_on():
		if _pos_no_size_re == null:
			_pos_no_size_re = RegEx.create_from_string("(?i)<pos=(.+) text=(.+) color=(.+) line=(true|false) align=(0|1|2)>")
		m = _pos_no_size_re.search(line)
		if m == null or m.get_string(2).to_lower().contains("size="):
			return
		size = "18"
		color = m.get_string(3)
		line_flag = m.get_string(4)
		align_str = m.get_string(5)
	else:
		return
	var text := m.get_string(2)
	if text.contains("DreamX_bonus"):
		return
	var p := m.get_string(1)
	var at: int = {"AN": pos[0], "AD": pos[1], "AP": pos[2], "APs": pos[3], "AC": pos[4]}.get(p, -1)
	if at == -1:
		at = int(p) if p.is_valid_int() else 0
	var row := [text, OTHER_SIZE if size == "normalsize" else int(float(size)), normal if color == "normalcolor" else color,
		line_flag.to_lower() == "true", int(align_str)]
	rows.insert(clampi(at, 0, rows.size()), row)


## CodexDisplay.text；跟到 v0.62.12 另套 installEquipmentDetailV041Runtime（v0.43）：「（全）武器伤（害）＋N%」写成「装备武器时，技能伤害＋N%」
static func _terms(text: String) -> String:
	text = _rx("全伤(?:害)?").sub(text, "全属性伤害", true)
	return _rx("(?:全)?武器伤(?:害)?(?=[＋+]\\s*[\\d.]+%)").sub(text, "装备武器时，技能伤害", true)


# ---- installDamageElementRuntime ----
## O-341：原先每张说明卡（每个元素名）都把约 1 MB 的 CodexDamageElements.json 整份重读重解析一遍，
## 商店、背包、战斗技能列表每移一行要 40～100 ms（玩家反馈 v0.01「NPC 买东西轻微卡顿」）。改走 XDB.table 缓存（damage.gd 本来就这样读），只读不改。
## 回退 ELEMENT_DATA_CACHE = false。
static var ELEMENT_DATA_CACHE := true


static func _element_data() -> Dictionary:
	var d = XDB.table("CodexDamageElements") if ELEMENT_DATA_CACHE else XDB.load_json("db/CodexDamageElements.json")
	return d if d is Dictionary else {}


static func element_name(e: int) -> String:
	var names: Array = _element_data().get("names", [])
	return str(names[e]) if e >= 0 and e < names.size() and str(names[e]) != "" else "无属性"


static func rich(ids: Array) -> String:
	if ids.is_empty():
		return "无属性"
	return "／".join(ids.map(func(e): return "\\C[%d]%s\\C[0]" % [2000 + int(e), element_name(int(e))]))


## 装备文字的元素别名（阴阳→虚空、奥数→奥术、暗黑→黑暗），只在作为元素用时替换（照 gearText）
static func gear_text(text: String) -> String:
	var aliases := {"阴阳": "虚空", "奥数": "奥术", "暗黑": "黑暗"}
	var tail := RegEx.create_from_string("^(?:\\s|[、，,／/·（(]|物理|火焰|寒冰|冰|火|大地|雷电|雷|自然|奥术|奥数|神圣|黑暗|暗黑|阴阳|虚空|混沌|空间|水|风)*(?:伤害|伤|增伤|抗性|穿透|承伤|属性)")
	var direct := RegEx.create_from_string("^(?:伤害|伤|增伤|抗性|穿透|承伤|属性)")
	var before_sep := RegEx.create_from_string("[\\s、，,／/·（(：:]$")
	var attr_before := RegEx.create_from_string("(?:伤害属性|攻击属性|元素)\\s*[:：][^:：\\n]*$")
	var attr_after := RegEx.create_from_string("^(?:$|[\\s、，,／/·）)])")
	var out := ""
	var i := 0
	while i < text.length():
		var hit := ""
		for k in aliases:
			if text.substr(i, k.length()) == k:
				hit = k
				break
		if hit == "":
			out += text[i]
			i += 1
			continue
		var before := text.substr(0, i)
		var after := text.substr(i + hit.length())
		var ok := direct.search(after) != null
		ok = ok or ((i == 0 or before_sep.search(before) != null) and tail.search(after) != null)
		ok = ok or (attr_before.search(before) != null and attr_after.search(after) != null)
		out += aliases[hit] if ok else hit
		i += hit.length()
	return out


static func _element_wrapper(obj: Dictionary, type: int, rows: Array) -> Array:
	if type == 1 or type == 2:
		for r in rows:
			r[0] = _terms(gear_text(str(r[0])))
	var dmg_attr := RegEx.create_from_string("(?i)^(?:\\\\c\\[\\d+\\])?伤害属性\\s*[:：]")
	rows = rows.filter(func(r): return dmg_attr.search(str(r[0])) == null)
	var lines := []
	var data := _element_data()
	var active: Array = data.get("activeElements", [])
	if type == 3:
		var d: Dictionary = obj.get("damage", {})
		if [1, 2, 5, 6].has(int(d.get("type", 0))):
			var eid := _migrated_element(obj)
			var es := [eid]
			es.append_array(obj.get("yep", {}).get("multipleElements", []))
			es = es.map(func(e): return XTianqiElements.map_element_id(int(e))).filter(func(e): return e > 0)
			var uniq := []
			for e in es:
				if not uniq.has(e):
					uniq.append(e)
			var text := "伤害属性：" + (rich(uniq) if not uniq.is_empty() else ("随武器属性" if eid < 0 else "无属性"))
			if es.size() > 1:
				text += "（均分伤害）"
			lines.append(text)
	var trig = obj.get("meta", {}).get("CodexTriggeredElement")
	if trig != null:
		lines.append("触发攻击属性：" + rich([int(str(trig).strip_edges())]) + "（真实伤害）")
	if type == 1 or type == 2:
		var yep: Dictionary = obj.get("yep", {})
		_group(lines, active, _int_keys(yep.get("elementAmplify", {})), "增伤", _percent, 0.0)
		_group(lines, active, _int_keys(_note_rates(str(obj.get("note", "")), "Element Magnify")), "增伤", _percent, 0.0)
		_group(lines, active, _int_keys(yep.get("elementAmplifyN", {})), "追加", _num, 0.0)
		var resist := {}
		for t in obj.get("traits", []):
			if int(t.code) == 11 and active.has(int(t.dataId)):
				var e := int(t.dataId)
				if resist.get(e, -1.0) == 0.0:
					continue
				resist[e] = 0.0 if float(t.value) == 0.0 else float(resist.get(e, 1.0)) + float(t.value) - 1.0
		_group(lines, active, resist, "承伤", _percent, 1.0)
		_pierce_lines(lines, str(obj.get("note", "")))
		var attack := []
		for t in obj.get("traits", []):
			if int(t.code) == 31 and not attack.has(int(t.dataId)):
				attack.append(int(t.dataId))
		if not attack.is_empty():
			lines.append("攻击属性：" + rich(attack))
	for i in range(lines.size() - 1, -1, -1):
		rows.insert(1, [lines[i], 14, ELEMENT_ROW_COLOR, false, 0])
	return rows


## v0.51／v0.57 installDamageElementRuntime 说明卡穿透段（同被动缓存口径）：只认带元素号的 <DepassiveHarmReNN: ±X[%]>，
## 同一对象里元素号＋值写法完全相同的只计一次，可负；百分比一组「X穿透 N%」、固定一组「X固定减伤穿透 N」，每行三个元素，
## 全部元素（1～15 去掉 10 与无名元素）同值写「全部穿透 N%」；两位小数；有百分比穿透时末尾提示破免疫门槛（rules-newsrc4）
static func _pierce_lines(lines: Array, note: String) -> void:
	var all := []
	var names: Array = XDB.system().get("elements", [])
	for i in range(1, names.size() if not names.is_empty() else 16):
		if i == 10 or (not names.is_empty() and str(names[i]) == ""):
			continue
		all.append(i)
	if all.is_empty():
		all = [1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12, 13, 14, 15]
	var pct := {}
	var fixed := {}
	var seen := {}
	for m in RegEx.create_from_string("(?i)<DepassiveHarmRe(\\d+)\\s*:\\s*([+-]?[\\d.]+%?)>").search_all(note):
		var e := int(m.get_string(1))
		var key := "%d|%s" % [e, m.get_string(2)]
		if seen.has(key):
			continue
		seen[key] = true
		var text := m.get_string(2)
		var v := float(text.trim_suffix("%"))
		var pool: Dictionary = pct if text.contains("%") else fixed
		pool[e] = float(pool.get(e, 0.0)) + v
	var fmt := func(v: float) -> String:  # JS Math.round(v*100)/100 转字符串（整数不带 .0）
		var r := floorf(v * 100.0 + 0.5) / 100.0
		return str(int(r)) if r == floorf(r) else String.num(r)
	var tq_pen := XTianqiLedger.no_enemy_flat_mit_on()
	for pair in [[pct, "穿透", "%"], [fixed, "固定减伤穿透（天启篇对敌无效）" if tq_pen else "固定减伤穿透", ""]]:
		var map: Dictionary = pair[0]
		var ids := all.filter(func(e): return map.has(e))
		if ids.is_empty():
			continue
		if ids.size() == all.size() and ids.all(func(e): return map[e] == map[ids[0]]):
			lines.append("全部" + pair[1] + " " + fmt.call(map[ids[0]]) + pair[2])
			continue
		var i := 0
		while i < ids.size():
			lines.append(" · ".join(ids.slice(i, i + 3).map(func(e): return rich([e]) + pair[1] + " " + fmt.call(map[e]) + pair[2])))
			i += 3
	if not pct.is_empty():
		lines.append("牌局开启时，对敌人的旧百分比穿透每 4% 折为 1% 无视防御，换算部分最多 15%。" if tq_pen and XTianqiElements.deck_on() else "穿透合计≥100%才能击破完全免疫")


static func _migrated_element(skill: Dictionary) -> int:
	var eid := int(skill.get("damage", {}).get("elementId", 0))
	for m in _element_data().get("elementMigrations", []):
		if int(m.get("id", 0)) == int(skill.get("id", 0)) and int(m.get("from", -99)) == eid:
			return int(m.to)
	return eid


static func _int_keys(d) -> Dictionary:
	var out := {}
	if d is Dictionary:
		for k in d:
			out[int(k)] = d[k]
	return out


static func _note_rates(note: String, tag: String) -> Dictionary:
	var out := {}
	for m in RegEx.create_from_string("(?i)<" + tag + " (\\d+):\\s*([+-]?[\\d.]+)%\\s*>").search_all(note):
		out[int(m.get_string(1))] = float(out.get(int(m.get_string(1)), 0.0)) + float(m.get_string(2)) / 100.0
	return out


static func _percent(v) -> String:
	return _num(roundf(float(v) * 10000.0) / 100.0) + "%"


static func _group(lines: Array, active: Array, values: Dictionary, label: String, fmt: Callable, neutral) -> void:
	var es := active.filter(func(e): return values.has(int(e)) and values[int(e)] != null and str(values[int(e)]) != str(neutral) and not (values[int(e)] is float and is_equal_approx(float(values[int(e)]), float(neutral))))
	if es.is_empty():
		return
	if es.size() == active.size() and es.all(func(e): return str(values[int(e)]) == str(values[int(es[0])])):
		lines.append("全部元素" + label + " " + fmt.call(values[int(es[0])]))
		return
	var i := 0
	while i < es.size():
		var chunk := es.slice(i, i + 3)
		lines.append(" · ".join(chunk.map(func(e): return rich([int(e)]) + label + " " + fmt.call(values[int(e)]))))
		i += 3


# ---- genericHelpView ----
static func plain(text: String) -> String:
	return RegEx.create_from_string("(?i)(?:\\\\|\u001b)c\\[\\d+\\]").sub(text, "", true)


static func _compact(text: String) -> String:
	var t := plain(text)
	var reps := [["^([^:：]{1,18}):", "$1："], ["^命中类型：", "命中："], ["^能否暴击：是$", "暴击：可"], ["^能否暴击：否$", "暴击：不可"],
		["^(?:攻击次数|实际段数)：", "段数："], ["^特效：", "效果："], ["^(?:熟练成长|技能熟练|成长规则|成长说明|节点)[：:]", "成长："],
		["^伤害受技能等级加成。$", "成长：伤害随技能等级提高"], ["^目标：(?:单个敌人|单体敌人|敌人单体)$", "目标：敌方单体"],
		["^目标：(?:所有敌人|全体敌人|敌人全体)$", "目标：敌方全体"], ["^能否暴击：能$", "暴击：可"], ["^能否暴击：不能$", "暴击：不可"],
		["^等级成长[：:]", "成长："], ["；实际消耗以技能列表为准", ""], ["；无(?:MP、TP|魔法、TP)消耗", ""],
		["^生效条件：(.+?)(?:且|、)已(?:学会|习得)本被动$", "生效条件：$1"]]
	for r in reps:
		t = _rx(r[0]).sub(t, r[1], true)
	return t


## 正则只编一次（T907）：排一张卡要用上百次，原来每次现编，占了排牌大半时间
static var _res := {}
static func _rx(p: String) -> RegEx:
	if not _res.has(p):
		_res[p] = RegEx.create_from_string(p)
	return _res[p]


static func _re(p: String, t: String) -> bool:
	return _rx(p).search(t) != null


static func _is_info(t: String) -> bool:
	return _re("^(?:类型|元素|武器限制|专属|(?:生效|完成|制作|双重集真赤)?条件|装备限制|使用限制|限制|(?:(?:基础)?(?:MP|TP)?)?消耗|代价|制作材料|材料|目标|伤害类型|伤害属性|命中(?:类型)?|能否暴击|暴击|攻击次数|实际段数|段数|冷却(?:时间)?|准备时间|可用场合|使用方式|施放前|时点|来源|当前等级|当前经验|法宝经验|等级需求|等级上限|法宝形态|咒具熟练|进阶继承|储存上限)[：:]", t) or _re("^(?:当前咒具|切换至此咒具)", t)


static func _is_growth(t: String) -> bool:
	return _re("^(?:成长|熟练成长|技能熟练|每级|法宝每级|星魂预览|节点|升级)", t) or _re("(?:随等级|按等级|每级|平滑|线性|成长|熟练度提高|实际成长上限)", t)


static func _is_formula(t: String) -> bool:
	if _legacy_note_fix_on() and _re("^伤害公式[：:=＝]", t):
		return true
	return _re("^(?:基础治疗|基础护盾|伤害|真实伤害|斩击|体术|自动斩击|每段(?:基础)?|基础伤害|基式|有效魔攻|有效双防|蓄势附加伤害|阶位系数|魄倍率|冠冕倍率|形态系数|防御系数|速度加成|倍率|术式威力|生命增量|魔法增量|魔攻增量)[：:=＝]", t) or _re("^[＋+×－−-]", t)


static func _generic_view(obj: Dictionary, rows: Array) -> Array:
	var header := []
	var formula := []
	var info := []
	var effects := []
	var growth := []
	var footer := []
	var element_rows := []
	var seen := {}
	var name := str(obj.get("name", ""))
	var desc := str(obj.get("description", ""))
	var unlock := RegEx.create_from_string("^(?:人物等级解锁|解锁等级|解锁(?:条件)?)[：:]\\s*(?:[\\x{4e00}-\\x{9fff}]{0,4})?\\d+级?\\s*$")
	for row in rows:
		var raw := str(row[0])
		var p := plain(raw)
		if p.strip_edges() == "":
			continue
		if raw == name or raw == desc or _re("^品质[：:]", p) or _re("^(?:战技|魔法|被动|呼吸法|其他|功法|鬼灭呼吸法)$", p):
			header.append(row)
			continue
		if _re("^(?:购买价格|出售价格|无法出售)", p):
			footer.append(row)
			continue
		if _re("^(?:伤害属性|攻击属性|触发攻击属性)[：:]", p):
			var er: Array = row.duplicate()
			er[0] = "\\c[0]" + RegEx.create_from_string("(?i)^(?:\\\\c\\[\\d+\\])+").sub(raw, "")
			er[2] = VIEW_COLOR
			er[3] = false
			er[4] = 0
			element_rows.append(er)
			continue
		var t := RegEx.create_from_string("^对象[：:]").sub(p, "目标：")
		t = RegEx.create_from_string("^(MP|TP)消耗[：:]\\s*(\\d+)\\s*$").sub(t, "消耗：$2$1")
		t = _compact(t)
		t = RegEx.create_from_string("^冷却时间：").sub(t, "冷却：")
		t = RegEx.create_from_string("^特性：").sub(t, "效果：")
		t = RegEx.create_from_string("[-－]\\s*\\[敌·(?:物抗|魔抗|物防|魔防)\\s*[*×]\\s*[\\d.]+\\](?:\\s*[*×]\\s*\\[[^\\]]*\\])*").sub(t, "", true)
		t = RegEx.create_from_string("[-－]\\s*敌·(?:物抗|魔抗|物防|魔防)(?:\\s*[*×]\\s*[\\d.]+)?").sub(t, "", true)
		t = RegEx.create_from_string("\\(\\s*\\)").sub(t, "", true)
		if unlock.search(t) != null or _re("^(?:装备限制|冷却)[：:]无$", t) or seen.has(t):
			continue
		seen[t] = true
		var s: Array = row.duplicate()
		s[2] = VIEW_COLOR
		s[3] = false
		s[4] = 0
		if _is_info(t):
			s[0] = "\\c[0]" + RegEx.create_from_string("([\\x{4e00}-\\x{9fff}])[:]").sub(t, "$1：", true)
			info.append(s)
		elif _is_formula(t):
			s[0] = "\\c[5]" + t
			formula.append(s)
		elif _is_growth(t):
			s[0] = "\\c[3]" + t
			growth.append(s)
		else:
			s[0] = "\\c[1]" + t
			effects.append(s)
	var priority := ["伤害属性", "目标", "伤害类型", "命中", "暴击", "段数", "冷却", "准备时间"]
	var basic := []
	var other := []
	for row in element_rows + info:
		var label := plain(str(row[0])).split("：")[0]
		var rank := priority.find(label)
		if rank < 0:
			other.append(row)
		else:
			basic.append([rank, basic.size(), row])
	basic.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	info = basic.map(func(x): return x[2]) + other
	var body := formula + info + effects + growth
	var sizes := {}
	var order := []
	for r in body:
		if not sizes.has(r[1]):
			order.append(r[1])
		sizes[r[1]] = int(sizes.get(r[1], 0)) + 1
	if not order.is_empty():
		var common = order[0]
		for k in order:
			if sizes[k] > sizes[common] or (sizes[k] == sizes[common] and _js_key_before(k, common)):
				common = k
		for r in body:
			r[1] = common
	var compact := []
	for row in info:
		var last = compact.back() if not compact.is_empty() else null
		var left := plain(str(last[0])) if last != null else ""
		var right := plain(str(row[0]))
		var pair := last != null and ((_re("^命中[：:]", left) and _re("^暴击[：:]", right)) or (_re("^(?:暴击|段数)[：:]", left) and _re("^(?:段数|冷却)[：:]", right)))
		if pair and left.length() + right.length() <= 28 and last[1] == row[1]:
			last[0] = str(last[0]) + "；" + RegEx.create_from_string("^\\\\c\\[0\\]").sub(str(row[0]), "")
		else:
			compact.append(row.duplicate())
	info = compact
	var groups := [header, formula, info, effects, growth, footer].filter(func(g): return not g.is_empty())
	for i in range(groups.size() - 1):
		var g: Array = groups[i]
		var last: Array = g.back().duplicate()
		last[3] = true
		g[g.size() - 1] = last
	var out := []
	for g in groups:
		out.append_array(g)
	return out


## JS Object.keys 对整数键按数值升序；sort 不稳定时的并列按此顺序（近似 V8 稳定排序的结果）
static func _js_key_before(a, b) -> bool:
	return int(a) < int(b)


# ======================================================================
# 版面
# ======================================================================

## 按 RJO.SW 排版，返回 {height, lines:[{glyphs, y, h, line}]}；min_size>0 时把小字号提到该值（优化 O-007）。
## measure(text, size) -> 宽度；省略时用游戏字体（测试用参照引擎的「字数×字号×0.6」核对算法）。
static func layout(rows: Array, min_size := 0, width := WIDTH, measure := Callable()) -> Dictionary:
	if not measure.is_valid():
		var font := XUI.font()
		measure = func(t: String, s: int) -> float: return font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	var cw := width - PAD * 2
	var y := PAD
	var height := PAD * 2
	var lines := []
	for r in rows:
		var size := maxi(int(r[1]), min_size)
		if KEEP_GAP_ROWS and str(r[0]) == " " and int(r[1]) <= P43_SIZE.gap:
			size = int(r[1])
		var align := int(r[4]) if r[4] != null else 0
		var color := _css(str(r[2]))
		var text := _escapes(str(r[0]))
		var glyphs := []
		var heights := []
		var x := PAD
		var line_y := y
		var cur := size
		var line_max := size
		var i := 0
		var locked := false
		if text == "":
			# RJO.SW.setupTextState：空文字不排版，行高 0（分隔照加，如分组占位装备「------」的空描述）
			lines.append({"glyphs": glyphs, "y": y, "h": 0.0, "line": bool(r[3])})
			if bool(r[3]):
				y += SEP
				height += SEP
			continue
		if align != 0:
			# 居中/靠右：整行一次画（RJO.SW.drawText，行高 36）
			var w: float = measure.call(text, size)
			var gx := PAD + ((cw - w) / 2.0 if align == 1 else cw - w)
			glyphs.append({"t": text, "x": gx, "y": y, "size": size, "color": color, "lh": 36.0, "w": w})
			var th := float(_first_line_height(text, size))
			lines.append({"glyphs": glyphs, "y": y, "h": th, "line": bool(r[3])})
			y += th
			height += th
			if bool(r[3]):
				y += SEP
				height += SEP
			continue
		var line_h := float(_first_line_height(text, size))
		while i < text.length():
			var c := text[i]
			if c == "\n":
				heights.append(line_max + 8)
				x = PAD
				line_y += line_h
				# RJO.SW.processNewLine：此时位置还在换行符上，算出的行高就是当前字号 + 8
				line_h = cur + 8.0
				line_max = cur
				i += 1
				continue
			if c == "\u001b":
				var m := RegEx.create_from_string("^\u001b([A-Za-z]+)(?:\\[(\\d+)\\])?|^\u001b([{}])").search(text.substr(i))
				if m == null:
					i += 1
					continue
				var code := m.get_string(1).to_upper()
				var param := int(m.get_string(2)) if m.get_string(2) != "" else 0
				if m.get_string(3) == "{":
					if cur <= 96:
						cur += 6
					line_max = maxi(line_max, cur)
				elif m.get_string(3) == "}":
					if cur >= 24:
						cur -= 6
				elif code == "C":
					if not locked:  # v0.43 \lock[1]：之后本行忽略 \c[n]
						color = Color(ELEMENT_COLORS[param - 2000]) if param >= 2000 and param <= 2015 else XUI.text_color(param)
				elif code == "LOCK":
					locked = true
				elif code == "COL":  # v0.43 \col[N]：跳到本行 N% 处，至少前进 12
					x = maxf(PAD + cw * param / 100.0, x + 12.0)
				elif code == "RGB":  # v0.43 \rgb[N]：十进制 RRGGBB
					color = Color.hex(param * 256 + 255)
				elif code == "I":
					glyphs.append({"icon": param, "x": x + 2, "y": line_y - 3})
					x += 36
				i += m.get_string(0).length()
				continue
			var gw: float = measure.call(c, cur)
			if cw - x < gw:
				heights.append(line_max + 8)
				x = PAD
				line_y += line_h
				line_h = cur + 8.0
				line_max = cur
				continue
			glyphs.append({"t": c, "x": x, "y": line_y, "size": cur, "color": color, "lh": line_h, "w": gw})
			x += gw
			i += 1
		heights.append(line_max + 8)
		var th := 0.0
		for hh in heights:
			th += hh
		lines.append({"glyphs": glyphs, "y": y, "h": th, "line": bool(r[3])})
		y += th
		height += th
		if bool(r[3]):
			y += SEP
			height += SEP
	return {"height": height, "lines": lines}


## RJO.SW.calcTextHeight(textState, false)：本行（到换行符为止）最大字号 + 8
static func _first_line_height(text: String, size: int) -> int:
	var nl := text.find("\n")
	var line := text if nl < 0 else text.substr(0, nl)
	var cur := size
	var mx := size
	var i := line.find("\u001b")
	while i >= 0 and i + 1 < line.length():
		if line[i + 1] == "{":
			if cur <= 96:
				cur += 6
		elif line[i + 1] == "}":
			if cur >= 24:
				cur -= 6
		mx = maxi(mx, cur)
		i = line.find("\u001b", i + 1)
	return mx + 8


## RJO.SW.convertEscapeCharacters（\\ → ESC，变量/角色名/货币）
static func _escapes(text: String) -> String:
	return XMVText.convert_escapes(text)


## 颜色分组键（groupHelpRows 借 style.color 归一：rgb／rgba／#hex 同色算一组，其余按原字串）
static func css_key(text: String) -> String:
	return _css(text).to_html() if text.begins_with("#") or text.begins_with("rgb") else text


static func _css(text: String) -> Color:
	var m := RegEx.create_from_string("rgba?\\(\\s*([\\d.]+)\\s*,\\s*([\\d.]+)\\s*,\\s*([\\d.]+)(?:\\s*,\\s*([\\d.]+))?\\s*\\)").search(text)
	if m:
		return Color8(int(m.get_string(1)), int(m.get_string(2)), int(m.get_string(3)), int(float(m.get_string(4)) * 255) if m.get_string(4) != "" else 255)
	if text.begins_with("#"):
		return Color(text)
	return XUI.TEXT


# ======================================================================
# 显示
# ======================================================================

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame = Control.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.draw.connect(_draw_frame)
	add_child(frame)
	canvas = XMVCanvas.new()
	canvas.clip_contents = false
	canvas.painter = _paint
	add_child(canvas)
	visible = false


## HelpExtend setItem：备注 <HelpWidth: N> 把卡宽改成 N（专属角色技能多为 520）；没有时用 fallback。
## 原版改的是同一个 Sprite 的宽，之后没有标签的卡也沿用 N；重制每张卡按自己的备注取，不沿用。
static func note_width(obj: Dictionary, fallback := WIDTH) -> float:
	var m := RegEx.create_from_string("(?i)<HelpWidth:\\s*(\\d+)>").search(str(obj.get("note", "")))
	return float(m.get_string(1)) if m != null else fallback


## 显示 obj 的说明卡（obj 为空时隐藏）；with_extras：技能书同时显示所学技能的附卡
func show_for(obj, kind := "", with_extras := true) -> void:
	if not (obj is Dictionary) or obj.is_empty():
		visible = false
		_set_extras({})
		return
	if obj.has(XAffixAbsorb.KEY):
		obj = XAffixAbsorb.view(obj)  # Sprite_ItemHelp.setItem 包装：吸取过特效的专武显示效果视图
	list_costs = _list_costs_scene()
	_obj = obj
	cost_actor = scene_actor if list_costs else null
	var battle := _battle_scene()
	cost_logic = battle.logic if battle != null else null
	rows = content(obj, kind, skill_copy, note_width(obj, card_width) - PAD * 2)
	_title_prefix = XTianqiSkillText.prefix(cost_actor, int(obj.get("id", 0)), str(obj.get("name", ""))) if obj.has("stypeId") else ""   # T886
	_tag_actor = cost_actor if cost_actor != null else scene_actor   # T893
	if _title_prefix != "" and not sectioned() and not rows.is_empty():
		rows[0][0] = _title_prefix + str(rows[0][0])
	cost_actor = null
	cost_logic = null
	quality = _quality(obj)
	if quality > 0:
		quality = XQuality.show_legacy(obj)  # T112：天启篇低档稀有坐骑边框跟显示品质
	robe_card = XYunshang.is_robe(obj)
	_apply(note_width(obj, card_width))
	_set_extras(obj if with_extras and visible else {})  # 附卡与主卡同一场景
	list_costs = false


## T164：在已显示的卡末尾追加几行（镶嵌预览），空数组不动
func append_rows(extra: Array) -> void:
	if extra.is_empty() or not visible:
		return
	rows = rows + extra
	_apply(size.x)


## Sprite_ItemHelp.setText：假物品，内容只一行 [文字, ItemDescOtherSize 12, 白, 不分隔, 靠左]，品质 0、没有附卡
## （选敌时种族毒鸡汤说明用：「敌人名\n毒鸡汤（回合末） …」）
## 字号压到 n 以下再排版（锻造选原件的原件卡：descParams 每行 min(字号, 14)）
func cap_size(n: int) -> void:
	for r in rows:
		r[1] = mini(int(r[1]), n)
	_apply(size.x)


func _battle_scene() -> XBattleScene:
	var n := get_parent()
	while n != null:
		if n is XBattleScene:
			return n
		n = n.get_parent()
	return null


func _list_costs_scene() -> bool:
	var n := get_parent()
	while n != null:
		if n is XBattleScene or n is XSkillScene:
			return true
		n = n.get_parent()
	return false


func show_text(text: String) -> void:
	_obj = {}
	rows = [[text, OTHER_SIZE, "#ffffff", false, 0]]
	quality = 0
	robe_card = false
	_apply(card_width)
	_set_extras({})


func _apply(w: float) -> void:
	if sectioned():
		_apply_sections(w)
		return
	if skin_card != null:
		skin_card.visible = false
	var lay := layout(rows, min_font, w)
	_lines = lay.lines
	size = Vector2(w, lay.height)
	frame.position = Vector2(-10, -10)
	frame.size = size + Vector2(20, 20)
	frame.visible = show_frame
	canvas.position = Vector2.ZERO
	canvas.size = size
	canvas.visible = true
	visible = lay.height > PAD * 2
	frame.queue_redraw()
	canvas.queue_redraw()


func _set_extras(obj: Dictionary) -> void:
	for c in extras:
		remove_child(c)
		c.queue_free()
	extras = []
	for ef in obj.get("effects", []):
		if int(ef.get("code", 0)) != 43:
			continue
		var c := XHelpCard.new()
		c.min_font = min_font
		add_child(c)
		c.show_for(XDB.rec("Skills", int(ef.get("dataId", 0))), "skill", false)
		if c.visible:
			extras.append(c)
		else:
			remove_child(c)
			c.queue_free()
	_layout_extras()


## 附卡并排：主卡左边放得下就放左边，否则右边，再否则在主卡下方竖排（原版判断用整个画面，O-008 用留边后的范围）。
func _layout_extras() -> void:
	if extras.is_empty():
		return
	var gap := EXTRA_GAP_NEAR if PLACE_NEAR else EXTRA_GAP_ORIGINAL
	var lo := 22.0 if PLACE_NEAR else 0.0
	var vw := get_viewport_rect().size.x if (skinned() and is_inside_tree()) else 1280.0
	var hi := (vw - lo) if PLACE_NEAR else vw
	var total := -gap
	for c in extras:
		total += c.size.x + gap
	var x := 0.0
	if position.x - gap - total >= lo:
		x = -gap - total
	elif position.x + size.x + gap + total <= hi:
		x = size.x + gap
	else:
		var y := size.y + gap
		for c in extras:
			c.position = Vector2(0, y)
			y += c.size.y + gap
		return
	for c in extras:
		c.position = Vector2(x, 0)
		x += c.size.x + gap
	if not PLACE_NEAR or _anchor.size == Vector2.ZERO:
		return
	# O-008：附卡压到选中行时，整排挪到选中行下方或上方（都放不下时取压得少的一边，贴画面边）
	var h := 0.0
	var hit := false
	for c in extras:
		h = maxf(h, c.size.y)
		hit = hit or Rect2(position + c.position, c.size).grow(10).intersects(_anchor)
	if not hit:
		return
	var below := minf(_anchor.end.y + 14.0, 698.0 - h)
	var above := maxf(_anchor.position.y - 14.0 - h, 22.0)
	var cover_below := maxf(0.0, _anchor.end.y + 14.0 - below)
	var cover_above := maxf(0.0, above + h + 14.0 - _anchor.position.y)
	var top := below if cover_below <= cover_above else above
	for c in extras:
		c.position.y = top - position.y


## 列表选中行变化时调用（Window_*.updateHelp）：anchor 为选中行在 1280×720 画布上的矩形（横向取整个列表窗口）；
## battle：战斗中（卡在列表左侧）。
func place_for_row(anchor: Rect2, battle := false) -> void:
	if PLACE_NEAR:
		place_near(anchor, "left" if battle else "right")
	else:
		place_original(anchor, battle)


## 原版位置：Sprite_ItemHelp.updatePos（战斗：行左 −宽−80、行底 −4；其他：行右 −4、行底 −4；超出画面时贴边留 4），
## 再经 setItem 的修正（x<900 右移 52，否则左移 10；y<220 下移 32；y>400 上移 100，仍>500 再上移 250；超出右/下边时留 30）。
## 差别：原版 updatePos 用「窗口位置＋内容区里的行矩形」（不含内边距）且用上一张卡的高度，这里用选中行的画布矩形与本卡高度。
func place_original(anchor: Rect2, battle := false) -> void:
	var w := size.x
	var h := size.y
	var p := Vector2(anchor.position.x - w - 80, anchor.end.y - 4) if battle else Vector2(anchor.end.x - 4, anchor.end.y - 4)
	if p.x < 0:
		p.x = 4
	if p.x + w > 1280:
		p.x = 1280 - w - 4
	if p.y + h > 720:
		p.y = 720 - h - 4
	p.x += 52 if p.x < 900 else -10
	if p.y < 220:
		p.y += 32
	if p.y > 400:
		p.y -= 100
	if p.y > 500:
		p.y -= 250
	if p.x + w > 1280:
		p.x = 1280 - w - 30
	if p.y + h > 720:
		p.y = 720 - h - 30
	position = p.round()
	_layout_extras()


## 优化 O-008：贴着选中行放，不盖住选中行，选中行上下移动时卡片跟着平移而不跳动。
## side：left（战斗，列表左侧）、right、below（列表内，选中行下方/上方）。
## anchor 为选中行在画布上的矩形；area 为卡片本体的可用范围（默认整个画面去掉品质框外扩 10、再留 12）。
func place_near(anchor: Rect2, side := "right", area := Rect2(22, 22, 1236, 676)) -> void:
	if skinned() and area == Rect2(22, 22, 1236, 676) and is_inside_tree():
		var vs := get_viewport_rect().size
		if vs.x > 1280.0:
			var m := XSkinLayout.margin_for(vs.x)
			area = Rect2(m, 22, vs.x - m * 2.0, vs.y - 44.0)
	_anchor = anchor
	var w := size.x
	var h := size.y
	var p := Vector2.ZERO
	var gap := 14.0   # 品质框外扩 10，再留 4
	match side:
		"left":
			p = Vector2(anchor.position.x - gap - w, anchor.position.y)
			if p.x < area.position.x:
				p.x = anchor.end.x + gap
		"below":
			p = Vector2(anchor.end.x - w, anchor.end.y + gap)
			if p.y + h > area.end.y:
				p.y = anchor.position.y - gap - h
		_:
			p = Vector2(anchor.end.x + gap, anchor.position.y)
			if p.x + w > area.end.x:
				p.x = anchor.position.x - gap - w
	p.x = clampf(p.x, area.position.x, area.end.x - w)
	var top := maxf(area.position.y, near_min_y) if NEAR_BELOW_HEADER else area.position.y
	p.y = clampf(p.y, minf(top, area.end.y - h), area.end.y - h)
	position = p.round()
	_layout_extras()


## 新界面（天启篇，XUiSkin.on() 时）：黑面板＋细线、品质色 1px 描边、清字无 MV 描边、暗底可读配色
func skinned() -> bool:
	return XUiSkin.on()


static func _skin_color(col: Color) -> Color:
	if is_equal_approx(col.r, 1.0) and is_equal_approx(col.g, 1.0) and is_equal_approx(col.b, 1.0):
		return XUiSkin.TEXT
	if is_equal_approx(col.r, 1.0) and is_equal_approx(col.g, 1.0) and col.b < 0.05:
		return XUiSkin.GOLD_LIGHT
	if col.b > 0.85 and col.r < 0.35 and col.g < 0.35:
		return XUiSkin.MP_TEXT
	if col.r > 0.85 and col.g < 0.35 and col.b < 0.35:
		return XUiSkin.SEL_LINE
	if is_equal_approx(col.r, 0.5) and is_equal_approx(col.g, 0.5) and col.b > 0.9:
		return XUiSkin.MP_TEXT
	if col.g > 0.9 and col.r < 0.6 and col.b < 0.6:
		return XUiSkin.UP
	return col


func _draw_frame() -> void:
	if skinned():
		var ci := frame.get_canvas_item()
		var r := Rect2(Vector2(4, 4), frame.size - Vector2(8, 8))
		if XUiSkin.detail_on():
			XSkinCard.draw_float_s3(ci, r)   # T360 F-11：说明卡浮层底＝S3 暖炭（94%），不再用烟底／亮边的玻璃高光
		else:
			XUiSkin.shadow_style().draw(ci, r)
			XUiSkin.draw_panel(ci, r)
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		if robe_card:
			sb.border_color = Color(XUiSkin.ROBE, 0.6)
		elif quality > 0:
			sb.border_color = Color(XUiSkin.quality_color(clampi(XQuality.grade_of(quality), 0, 6)), 0.58)
		else:
			sb.border_color = Color(XUiSkin.LINE, 0.38)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(XUiSkin.RADIUS)
		sb.draw(ci, r)
		return
	# ItemQuality：四层 Window{品质}.png 窗口（西游 v0.15 起按七档取代表图）（不透明度、背景都是 60），覆盖卡外 10px
	var skin_path := XDB.img_path("system", "Window%d" % XQuality.window_skin(quality))
	_frame_style = XUI.panel(60)
	if skin_path != "":
		# 云裳 Sprite_ItemHelp.drawBackground 包装：天衣的说明卡用改成粉色的 Window12
		_frame_style.skin = XYunshang.robe_skin(XDB.img_path("system", "Window12")) if robe_card else load(skin_path)
	_frame_style.back_opacity = 60.0 / 255.0
	for i in range(4):
		frame.draw_style_box(_frame_style, Rect2(Vector2.ZERO, frame.size))


func _paint(c: XMVCanvas) -> void:
	var on := skinned()
	if on:
		c.font = XUiSkin.font("body")
		c.clean_text = true
	else:
		c.font = XUI.font()
		c.clean_text = false
		c.draw_rect(Rect2(1, 1, size.x - 2, size.y - 2), BACK)
	for l in _lines:
		for g in l.glyphs:
			if g.has("icon"):
				c.icon(int(g.icon), g.x, g.y)
			else:
				var col: Color = _skin_color(g.color) if on else g.color
				c.text(g.t, g.x, g.y, g.w * 2.0 if g.lh != 36.0 else g.w + 2, "left", col, g.size, g.lh)
		if on and bool(l.get("line", false)):
			c.draw_line(Vector2(PAD + 4.0, l.y + l.h + 1.0), Vector2(size.x - PAD - 4.0, l.y + l.h + 1.0), Color(XUiSkin.LINE, 0.22), 1.0)


# ======================================================================
# T288 卡 S：长说明卡分节（新界面）
# ======================================================================

## 开关：新界面（XUiSkin.on()）下说明卡按节画——牌头（图标、名字、品质小字、描述）＋带小标题的节（基本信息／伤害怎么算／成长／效果／这一场…），
## 放不下时牌底渐隐＋「看完整说明」，按 Y 或点一下展开（XSkinCard.fold）。content() 的行、次序、代入的数都不动，只是每行多算一个节标记（section_tags）。
## false＝回到旧画法（MV 排版换皮肤色）；皮肤关时本来就是旧画法。
static var SECTIONS := true
## 节的显示次序（同样稿：基本信息→伤害怎么算→成长→效果；装备 自带→成长→这一场→词条）。行在各自节里保持 content() 给的先后
const SECTION_ORDER := ["head", "desc", "level", "base", "info", "formula", "growth", "now", "effect", "affix", "price"]
## 合法的节标记（gap＝分组空行，不画）
const SECTION_TAGS := ["head", "desc", "level", "info", "base", "formula", "growth", "now", "effect", "affix", "price", "gap"]
const SECTION_TITLES := {"level": "技能等级", "info": "基本信息", "base": "自带", "formula": "伤害怎么算", "growth": "成长", "now": "这一场", "effect": "效果", "affix": "词条", "price": ""}
## 节里不再重复的字头（小标题已经说了）：效果节的「效果：」、成长节的「成长：」、伤害怎么算的「伤害：」
const SECTION_LABELS := {"effect": "^效果[：:]\\s*", "growth": "^成长[：:]\\s*", "formula": "^伤害[：:]\\s*"}
const _SEC_ESC := "(?i)(?:\\\\|\u001b)(?:[a-z]+\\[\\d*\\]|[{}])"


## 小标题。启封档里「伤害怎么算→伤害」「自带→基础」「这一场→本场」（T886／T892），西游档照旧
static func section_title(tag: String) -> String:
	if XTianqi.active(XState.current):
		match tag:
			"formula":
				return "伤害"
			"base":
				return "基础"
			"now":
				return "本场"
	return str(SECTION_TITLES.get(tag, ""))


static func _gap_row(r: Array) -> bool:
	return str(r[0]) == " " and r[1] != null and int(r[1]) <= P43_SIZE.gap


## 每行属于哪一节（与 rows 等长，取值见 SECTION_TAGS）。rows 是 content()／detail_rows() 的结果，obj 是那张卡的条目。
## 认法：v0.43 排版的块（名字＋品质块、白字属性 \rgb、施放信息 #e3eaf3、正文、条件、背景说明 #a9b4c2、价格）；
## 正文按分组颜色码（XCharacterHelp.SECTION_BY_CODE，genericHelpView 同码）、成长装备的行（XGrowthHelp.section_of）分。
static func section_tags(rows: Array, obj := {}) -> Array:
	var kind := kind_of(obj) if not obj.is_empty() else ""
	var gear := kind == "weapon" or kind == "armor"
	var growth_gear := gear and XGrowthHelp.target(obj)
	var esc := _rx(_SEC_ESC)
	var code_re := RegEx.create_from_string("(?i)^(?:\\\\|\u001b)c\\[(\\d+)\\]")
	var gaps := rows.any(func(r): return r is Array and _gap_row(r))
	var block := 0
	var out := []
	var weak := false
	for i in rows.size():
		var r: Array = rows[i]
		var raw := str(r[0])
		weak = weak or (gear and i > 0 and XTianqiWeakCard.is_head(raw))
		if weak:   # T855：弱者专属词条是卡尾连着的几行，整段进「词条」，不逐句猜
			out.append("affix")
			continue
		var t := _js_trim(esc.sub(raw, "", true))
		var tag := ""
		if _gap_row(r):
			tag = "gap"
			block += 1
		elif XTianqiSkillText.is_row(r):
			tag = "level"
		elif i == 0 or (gaps and block == 0) or _re("^(?:品质|品阶)[：:]", t):
			tag = "head"
		elif not gaps and i == 1 and r[1] != null and int(r[1]) == DESC_SIZE:
			tag = "desc"   # 旧排法（LAYOUT_V043 关）的描述行
		elif _re("^(?:购买价格|出售价格|无法出售)", t):
			tag = "price"
		elif str(r[2]) == P43_FLAVOR_COLOR:
			tag = "desc"
		elif raw.contains("rgb[") or (gear and not gaps and r[1] != null and int(r[1]) <= OTHER_SIZE and _re("^[^：:]+[：:]\\s*-?\\d", t)):
			tag = "base"
		elif str(r[2]) == P43_META_COLOR:
			tag = "info"
		else:
			if growth_gear or _re(XGrowthHelp.SECTION_NOW, t):
				tag = XGrowthHelp.section_of(t)
			if tag == "":
				var m := code_re.search(raw)
				var code := int(m.get_string(1)) if m != null else -1
				if gear:
					tag = "info" if _re("^(?:攻击属性|伤害属性)[：:]", t) else "affix"
				elif XCharacterHelp.SECTION_BY_CODE.has(code):
					tag = XCharacterHelp.SECTION_BY_CODE[code]
				elif _re("^(?:基础)?伤害[：:]", t) or (_legacy_note_fix_on() and _re("^伤害公式[：:]", t)) or _re("^[＋+×]", t):
					tag = "formula"
				elif _re("^成长[：:]", t):
					tag = "growth"
				else:
					tag = "effect"
		out.append(tag)
	return out


## 说明行 → XSkinCard 的牌（title／title_color／icon／subtitle／desc／sections）。
## 名字行进牌名；品质等抬头行进小字；背景说明进描述；基本信息、自带拆成两列「名 值」格子（cells）；其余各节一行一条。
static func skin_card_data(rows: Array, obj := {}, tag_actor = null) -> Dictionary:
	var tags := section_tags(rows, obj)
	var esc := RegEx.create_from_string("(?i)(?:\\\\|\u001b)(?:[a-z]+\\[[^\\]]*\\]|[{}.|!><^$])")
	var col := RegEx.create_from_string("(?i)(?:\\\\|\u001b)col\\[\\d+\\]")
	var head := []
	var desc := []
	var buckets := {}
	var title := ""
	for i in rows.size():
		var tag: String = tags[i]
		if tag == "gap":
			continue
		var conv := XMVText.convert_escapes(str(rows[i][0]))
		if i == 0:
			title = _js_trim(esc.sub(conv, "", true))
			continue
		var cells := []
		for part in col.sub(conv, "\u0001", true).split("\u0001"):
			var c := _js_trim(esc.sub(part, "", true))
			if c != "":
				cells.append(c)
		if cells.is_empty():
			continue
		var text := "　　".join(cells)
		match tag:
			"head":
				head.append(text)
			"desc":
				for ln in text.split("\n", false):
					if _js_trim(ln) != "":
						desc.append(_js_trim(ln))
			"info", "base":
				if not buckets.has(tag):
					buckets[tag] = []
				var tq_card := XTianqi.active(XState.current)
				for c in cells:
					for ln in str(c).split("\n", false):
						var cell := _cell(_js_trim(ln))
						if tq_card and tag == "info" and cell[0] == "暴击":
							if cell[1] == "可":
								continue
							if cell[1] == "不可":
								cell = ["不可暴击", ""]
						buckets[tag].append(cell)
			_:
				if not buckets.has(tag):
					buckets[tag] = []
				for ln in text.split("\n", false):
					var lt := _js_trim(ln)
					if lt == "":
						continue
					if SECTION_LABELS.has(tag):
						var label_re: String = "^伤害(?:公式)?[：:]\\s*" if (tag == "formula" and (_legacy_note_fix_on() or XTianqi.active(XState.current))) else str(SECTION_LABELS[tag])
						lt = RegEx.create_from_string(label_re).sub(lt, "")
					buckets[tag].append({"text": lt, "color": _section_color(tag, _css(str(rows[i][2]))),
						"dim": tag == "effect" and _re(XLiuyingHelp.LOCKED_ROW, _js_trim(ln))})
					if tag == "level" and rows[i].size() > 5:
						buckets[tag][-1]["spans"] = rows[i][5]  # T886：装备加的等级单独上色
	var sections := []
	for tag in SECTION_ORDER:
		if not buckets.has(tag) or (buckets[tag] as Array).is_empty():
			continue
		var sec := {"title": section_title(tag), "size": XUiSkin.FS_AUX_MAX, "tag": tag}
		sec["cells" if tag in ["info", "base"] else "rows"] = buckets[tag]
		sections.append(sec)
	var icon_index := int(obj.get("iconIndex", 0)) if not obj.is_empty() else 0
	var card := {"title": title, "title_color": XQuality.list_color(obj) if not obj.is_empty() else XUiSkin.TEXT,
		"icon": XUiSkin.icon(icon_index) if icon_index > 0 else null, "subtitle": " · ".join(head),
		"desc": "\n".join(desc), "sections": sections}
	var overlay := XTianqiJinranArt.overlay(obj, XState.current)
	if overlay != null:
		card.icon_overlay = overlay
	if not obj.is_empty() and XTianqiStateTip.on():
		var sh := XTianqiStateTip.extract_hints(obj)
		if not sh.is_empty():
			card["state_hints"] = sh
	if not obj.is_empty() and kind_of(obj) == "skill" and XTianqiSkillCategory.on():
		var ta = tag_actor if tag_actor != null else (cost_actor if cost_actor != null else scene_actor)
		var cat_tag := XTianqiSkillCategory.tag_parts(ta, obj)
		if not cat_tag.is_empty():
			card["category_tag"] = cat_tag
		if XTianqiSkillCategory.panel_v2_on():
			XTianqiSkillCategory.build_skill_card(card, buckets, obj, ta)
	if XTianqiGearCard.applies(obj):  # T907：启封装备卡照技能面板排
		XTianqiGearCard.dress(card, obj, tag_actor if tag_actor != null else scene_actor)
	return card


## 「名：值」拆成 [名, 值]（没有冒号整格当名）
static func _cell(t: String) -> Array:
	var m := RegEx.create_from_string("^([^：:]{1,12})[：:]\\s*(.*)$").search(t)
	return [m.get_string(1), m.get_string(2)] if m != null else [t, ""]


## 各节的字色：成长 UP 绿；这一场、价格 淡金（正在发生的事、货币）；词条照旧颜色对照表；其余正文
static func _section_color(tag: String, c: Color) -> Color:
	match tag:
		"growth":
			return XUiSkin.UP
		"level":
			return c
		"now", "price":
			return XUiSkin.GOLD_LIGHT
		"affix":
			return XUiSkin.legacy_color(c)
	return XUiSkin.TEXT


## 这张卡现在按节画吗（show_text 的假物品没有条目，照旧画）
func sectioned() -> bool:
	return SECTIONS and skinned() and not _obj.is_empty()


func _in_battle() -> bool:
	var n := get_parent()
	while n != null:
		if n is XBattleScene:
			return true
		n = n.get_parent()
	return false


## 卡能占的最高（画布坐标）：战斗里卡底不低于行动顺序条（XSkinBattle.help_card_pos），别处是整个画面上下各留 22
func _bounds() -> Vector2:
	var vh := get_viewport_rect().size.y if is_inside_tree() else 720.0
	if _in_battle():
		return Vector2(8.0, XSkinOTBBar.POS.y - 12.0)
	return Vector2(22.0, vh - 22.0)


func _apply_sections(w: float) -> void:
	if skin_card == null:
		skin_card = XSkinCard.new()
		skin_card.mouse_filter = Control.MOUSE_FILTER_PASS
		skin_card.fold = true
		skin_card.floating_s3 = true   # T360 F-11 返修：真实说明卡走这里画，浮层底改 S3 实底（detail_on() 关时照旧）
		add_child(skin_card)
	var d := skin_card_data(rows, _obj, _tag_actor)
	d.merge({"notice": "", "buttons": [], "button_index": -1, "reserve_bottom": 0.0, "title_prefix": _title_prefix}, true)
	var bc := Color(XUiSkin.LINE, 0.38)
	if robe_card:
		bc = Color(XUiSkin.ROBE, 0.6)
	elif quality > 0:
		bc = Color(XUiSkin.quality_color(clampi(XQuality.grade_of(quality), 0, 6)), 0.58)
	d["border_color"] = bc
	var b := _bounds()
	d["expand_bounds"] = b
	d["expand_wide"] = not _in_battle()   # 战斗里只往上下长、不加宽，不盖住战技列表和角色（小A核 P2-1）
	if not visible:
		skin_card.set_expanded(false)
	skin_card.setup(d)
	var h := minf(skin_card.natural_height(w), b.y - b.x)
	size = Vector2(w, h)
	skin_card.position = Vector2.ZERO
	skin_card.size = size
	skin_card.visible = true
	frame.visible = false
	canvas.visible = false
	canvas.clean_text = true   # 同旧皮肤路径（_paint 开皮肤时设上）：新界面下画布一律清字
	visible = true
